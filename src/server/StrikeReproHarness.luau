--!strict

--[[
	Studio-only helpers that put a Player's Court ball into a known state, so
	strike synchronization cases can be repeated (see StrikeTrace and
	docs/playtest-log.md). The server owns the fixture so it uses the live
	Court registry. In a solo playtest's server Command Bar, run:

		workspace:SetAttribute("StrikeFixtureDistance", 7.25)

	The stale-context acceptance test runs the same way, with StrikeTrace off:

		workspace:SetAttribute("StrikeFixtureStaleContext", true)

	The rebuild test runs the same way, in Solo Practice:

		workspace:SetAttribute("StrikeFixtureRebuild", true)

	The closed-Territory check runs in a Test Match with two or more Players:

		workspace:SetAttribute("StrikeFixtureClosedTerritory", true)

	It reaches into the Court's private state on purpose; it is a test tool,
	not an API.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local Court = require(script.Parent.Court)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local CourtBallService = require(script.Parent.CourtBallService)
local MovementGuard = require(script.Parent.MovementGuard)
local PracticeService = require(script.Parent.PracticeService)
local StrikeService = require(script.Parent.StrikeService)

-- Read as the decision fires, since a later request can be judged in the same
-- frame, before the trial's wait resumes
type Decision = {
	Reason: string,
	At: number,
	-- The observed Court's accepted Strikes and Misses so far, and its Ball
	Strikes: number,
	Missed: boolean,
	Ball: Court.BallSnapshot?,
	Generation: number?,
}

-- Slow enough to stay put, fast enough that the Court counts the ball as moving
local PINNED_SPEED = 0.01
local EDGE_REQUEST_ATTRIBUTE = "StrikeFixtureDistance"
local OVERLAP_REQUEST_ATTRIBUTE = "StrikeFixtureOverlap"
local STALE_CONTEXT_REQUEST_ATTRIBUTE = "StrikeFixtureStaleContext"
local CLOSED_TERRITORY_REQUEST_ATTRIBUTE = "StrikeFixtureClosedTerritory"
-- Long enough for a launch to cross the Court and bounce off the closed side
local CLOSED_TERRITORY_WATCH_SECONDS = 3
local SWING_AT_ATTRIBUTE = "StrikeFixtureSwingAt"
-- Read by the client's fixture swing: how long to hold its request before sending
local HOLD_ATTRIBUTE = "StrikeFixtureHoldSeconds"
-- Longer than a respawn or a Court switch takes, and longer than the client's
-- own strike cooldown, so the fresh click can follow the held one at once
local STALE_HOLD_SECONDS = 2.5
-- After the held request: well inside the server's strike cooldown, so a
-- cooldown the held request used would refuse the fresh click
local FRESH_AFTER_HOLD_SECONDS = 0.1
-- Wide enough for the client's estimate of server time to be a little off
local SAVE_CLICK_BEFORE_MISS_SECONDS = 0.04
-- How long after the Miss the save should arrive. The client holds it for
-- whatever latency does not cover, keeping its age inside Strike.MaxRewindSeconds.
local SAVE_ARRIVE_AFTER_MISS_SECONDS = 0.03
local SAVE_LEAD_SECONDS = 0.7
local SAVE_STANDOFF_STUDS = 2
local BESIDE_STUDS = 2
local REBUILD_REQUEST_ATTRIBUTE = "StrikeFixtureRebuild"
-- Long enough to inject the Strike before the held request arrives
local REBUILD_HOLD_SECONDS = 0.5
-- The injected Strike is made this long after the click, and judged this far
-- back, so it begins before the click by the difference
local REBUILD_INJECT_AFTER_CLICK_SECONDS = 0.05
local REBUILD_EARLY_REWIND_SECONDS = 0.1
-- Time for a Sync or an attribute to reach the client in a local playtest
local SYNC_SETTLE_SECONDS = 0.3
-- Longer than an attribute takes to reach the client, which ignores a past swing time
local SCHEDULE_LEAD_SECONDS = 0.4

if not RunService:IsStudio() then
	error("StrikeReproHarness is for Studio only")
end

local Module = {}

local pinConnection: RBXScriptConnection? = nil
local struckConnection: { Disconnect: (any) -> () }? = nil
local eventConnection: { Disconnect: (any) -> () }? = nil
local stats = { Struck = 0, Bounce = 0, Miss = 0 }
-- The running stale-context test's Player's decisions, oldest first
local decisions: { Decision } = {}
-- The Court a trial is watching (see observe)
local observedCourt: Court.Court? = nil
local observedStrikes = 0
local observedMissed = false
local observedConnections: { { Disconnect: (any) -> () } } = {}

local function getCourtAndRoot(player: Player)
	local court = CourtActionGuard.getCourt(player)
	if court == nil then
		error(`{player.Name} has no registered Court yet`)
	end
	local root = CourtActionGuard.getAliveRoot(player)
	if root == nil then
		error(`{player.Name} has no living character root yet`)
	end
	return court, root
end

local function setBall(court: any, position: Vector2, velocity: Vector2)
	court._Ball = { Position = position, Velocity = velocity }
	court._BallClock = court._Clock
	court._MissClock = nil
	court._RelaunchAt = nil
	table.clear(court._History)
	court:_AdvanceGeneration()
	court:_Record(court._Clock, position, velocity)
end

-- Like setBall, but on the same generation, so a stale-context trial isolates
-- the change it tests
local function placeBall(court: any, position: Vector2, velocity: Vector2)
	court._Ball = { Position = position, Velocity = velocity }
	court._BallClock = court._Clock
	court._MissClock = nil
	court._RelaunchAt = nil
	court._PendingGoal = nil
	table.clear(court._PendingHits)
	court:_Record(court._Clock, position, velocity)
end

-- The offset at that distance, in one of eight directions, farthest from every wall
local function findClearOffset(court: Court.Court, position: Vector2, distance: number): Vector2?
	local polygon = court:GetBallSnapshot().Polygon
	local bestOffset: Vector2? = nil
	local bestClearance = WallDefenseConfig.Ball.Radius + 0.5
	for index = 0, 7 do
		local angle = index * math.pi / 4
		local offset = Vector2.new(math.cos(angle), math.sin(angle)) * distance
		local clearance = math.huge
		for _, segment in polygon do
			clearance = math.min(clearance, (position + offset - segment.Start):Dot(segment.Normal))
		end
		if clearance > bestClearance then
			bestOffset, bestClearance = offset, clearance
		end
	end
	return bestOffset
end

local function disconnectAll()
	if pinConnection ~= nil then
		pinConnection:Disconnect()
		pinConnection = nil
	end
	if struckConnection ~= nil then
		struckConnection:Disconnect()
		struckConnection = nil
	end
	if eventConnection ~= nil then
		eventConnection:Disconnect()
		eventConnection = nil
	end
end

local function watch(court: any)
	stats = { Struck = 0, Bounce = 0, Miss = 0 }
	struckConnection = court.BallStruck:Connect(function()
		stats.Struck += 1
	end)
	eventConnection = court.BallEvent:Connect(function(event)
		stats[event.Kind] = (stats[event.Kind] or 0) + 1
	end)
end

-- Seed one trial and sync every Player on the Court so real input sees the
-- same starting course as the server. In a live rally velocity is in Court space.
function Module.seed(player: Player, offset: Vector2, velocity: Vector2)
	disconnectAll()
	local court, root = getCourtAndRoot(player)
	court._LastStrikeClock = nil
	court._LastStriker = nil
	setBall(court, court:ToCourtPosition(root.Position) + offset, velocity)
	watch(court)
	for _, viewer in Players:GetPlayers() do
		if CourtActionGuard.getCourt(viewer) == court then
			CourtBallService.resync(viewer)
		end
	end
end

-- A one-player Command Bar fixture. Wait for Practice to finish placing the
-- Player, then put the Ball at the requested distance in a clear direction.
function Module.edge(distance: number)
	assert(RunService:IsServer(), "The edge fixture runs on the Studio server")
	assert(distance > 0 and distance < math.huge, "Give edge() a finite positive distance in studs")

	local deadline = os.clock() + 10
	repeat
		local viewers = Players:GetPlayers()
		assert(#viewers <= 1, "Run edge() in a one-player Solo Practice playtest")
		local player = viewers[1]
		local court = if player then CourtActionGuard.getCourt(player) else nil
		local root = if player then CourtActionGuard.getAliveRoot(player) else nil
		if player and court and root and court:ContainsPositionFor(player, root.Position, 0) then
			local bestOffset = findClearOffset(court, court:ToCourtPosition(root.Position), distance)
			assert(bestOffset ~= nil, "Move away from the Court walls and try edge() again")
			workspace:SetAttribute("StrikeTrace", true)
			Module.seed(player, bestOffset, Vector2.new(0, -PINNED_SPEED))
			print(`[StrikeFixture] Ready at {distance} studs. Switch to Client and strike once without moving.`)
			return
		end
		task.wait(0.1)
	until os.clock() >= deadline
	error("Solo Practice did not place a living Player inside a Court within 10 seconds")
end

function Module.prepareCourt(court: Court.Court)
	court._UseSharedBounds = true
	local territories = court.Model:FindFirstChild("Territories")
	if territories then
		for _, territory in territories:GetChildren() do
			for _, part in territory:GetChildren() do
				if part:IsA("BasePart") and part.Name:match("^Barrier%d+$") then
					part.CanCollide = false
				end
			end
		end
	end
	court:_ChangeGeometry()
	for _, side in court._Polygon do
		for _, panel in side.Panels do
			panel.Behavior = "Reflect"
		end
	end
	table.clear(court._PendingHits)
	court._PendingGoal = nil
end

-- Places two opponents within reach of one Ball and schedules their normal
-- client inputs close together on the shared server clock.
local function overlap()
	local players = Players:GetPlayers()
	assert(#players == 2, "Run the overlap fixture in a two-client Test Match")
	table.sort(players, function(a, b)
		return a.Name < b.Name
	end)
	local first, second = players[1], players[2]
	local court, firstRoot = getCourtAndRoot(first)
	local otherCourt, secondRoot = getCourtAndRoot(second)
	assert(court == otherCourt, "Wait until both Players are in the same Court")
	assert(not court:IsEliminated(first) and not court:IsEliminated(second), "Run during a live two-player round")
	local snapshot = court:GetBallSnapshot()
	assert(snapshot.Velocity ~= Vector2.zero, "Wait until a live rally starts")

	local frame = snapshot.Frame
	local firstSpawn = court:ToCourtPosition(court:GetPlayerSpawn(first).Position)
	local secondSpawn = court:ToCourtPosition(court:GetPlayerSpawn(second).Position)
	local center = (firstSpawn + secondSpawn) / 2
	local axis = (secondSpawn - firstSpawn).Unit
	local offset = axis * 2.5
	local firstPosition = frame:PointToWorldSpace(Vector3.new(center.X - offset.X, 0, center.Y - offset.Y))
	local secondPosition = frame:PointToWorldSpace(Vector3.new(center.X + offset.X, 0, center.Y + offset.Y))
	assert(
		court:ContainsPosition(firstPosition, 0) and court:ContainsPosition(secondPosition, 0),
		"Could not place both Players within reach of midcourt"
	)
	Module.prepareCourt(court)

	local function place(player: Player, root: BasePart, position: Vector3, toward: Vector3)
		local character = assert(player.Character, "The Player lost their character during setup")
		local destination = Vector3.new(position.X, root.Position.Y, position.Z)
		local facing = Vector3.new(toward.X, destination.Y, toward.Z)
		character:PivotTo(CFrame.lookAt(destination, facing) * root.CFrame:ToObjectSpace(character:GetPivot()))
		root.AssemblyLinearVelocity = Vector3.zero
		MovementGuard.rebase(player)
	end
	place(first, firstRoot, firstPosition, secondPosition)
	place(second, secondRoot, secondPosition, firstPosition)

	workspace:SetAttribute("StrikeTrace", true)
	Module.seed(first, center - court:ToCourtPosition(firstRoot.Position), axis * PINNED_SPEED)
	local firstSwingAt = workspace:GetServerTimeNow() + 1.5
	first:SetAttribute(SWING_AT_ATTRIBUTE, firstSwingAt)
	second:SetAttribute(SWING_AT_ATTRIBUTE, firstSwingAt + 0.08)
	print("[StrikeFixture] Overlap scheduled. Walls reflect for this round. Leave both clients idle.")
end

local function countMissPanels(court: any): number
	local count = 0
	for _, side in court._Polygon do
		for _, panel in side.Panels do
			if panel.Behavior == "Miss" then
				count += 1
			end
		end
	end
	return count
end

--[[
	Breaks every Panel of the last open Territory, closes it, then launches
	the Ball at that side with no Sync of its own, so the clients' walls come
	only from the Sync that closing sends. The Ball must bounce on the server,
	and each client must draw the bounce without a correction.
]]
local function closedTerritoryAsync()
	local players = Players:GetPlayers()
	assert(#players >= 2, "Run the closed-Territory fixture in a Test Match with two or more Players")
	local court = CourtActionGuard.getCourt(players[1]) :: any
	assert(court ~= nil, "Wait until the Test Match has placed its Players in a Court")
	local territory = nil
	for _, candidate in court._Territories do
		if not candidate.IsClosed then
			territory = candidate
		end
	end
	assert(territory ~= nil, "The Court has no open Territory left to close")

	disconnectAll()
	workspace:SetAttribute("StrikeTrace", true)
	for panel in court._Polygon[territory.Side].Panels do
		court:BreakPanel(territory.Id, panel)
	end
	task.wait(SYNC_SETTLE_SECONDS)
	court:CloseTerritory(territory.Id)
	print(
		`[StrikeFixture] Closed Territory {territory.Id} (side {territory.Side}). Each client's Sync should log`
			.. ` geometry={court:GetGeometryVersion()} missPanels={countMissPanels(court)}. Leave both clients idle.`
	)
	task.wait(SYNC_SETTLE_SECONDS)

	-- Only the first contact with the closed side counts: later flight can
	-- reach other Walls, whose events this check is not about
	local contact: string? = nil
	local connection = court.BallEvent:Connect(function(event)
		if contact == nil and event.Side == territory.Side then
			contact = event.Kind
		end
	end)
	court:_Launch(territory.Id)
	local deadline = os.clock() + CLOSED_TERRITORY_WATCH_SECONDS
	while contact == nil and os.clock() < deadline do
		task.wait()
	end
	connection:Disconnect()
	local verdict = if contact == "Bounce" then "PASS" else "FAIL"
	print(
		`[StrikeFixture] Closed Territory {verdict} on the server: first contact with side {territory.Side}`
			.. ` was {contact or "none"}. On each client, that Bounce should log blended=true and an error`
			.. " like the later Bounces'; walls missing the change would show about twice the travel during"
			.. " the message's age, unblended."
			.. " Restart the Test Match after."
	)
end

local function resyncViewers(court: Court.Court)
	for _, viewer in Players:GetPlayers() do
		if CourtActionGuard.getCourt(viewer) == court then
			CourtBallService.resync(viewer)
		end
	end
end

local function waitUntil(serverTime: number)
	local delay = serverTime - workspace:GetServerTimeNow()
	if delay > 0 then
		task.wait(delay)
	end
end

-- Starts counting the Court's Strikes and Misses from zero; nil stops watching
local function observe(court: Court.Court?)
	for _, connection in observedConnections do
		connection:Disconnect()
	end
	table.clear(observedConnections)
	observedCourt = court
	observedStrikes = 0
	observedMissed = false
	if court == nil then
		return
	end
	table.insert(
		observedConnections,
		court.BallStruck:Connect(function()
			observedStrikes += 1
		end)
	)
	table.insert(
		observedConnections,
		court.BallEvent:Connect(function(event)
			if event.Kind == "Miss" then
				observedMissed = true
			end
		end)
	)
end

local function recordDecision(reason: string)
	local court = observedCourt
	table.insert(decisions, {
		Reason = reason,
		At = workspace:GetServerTimeNow(),
		Strikes = observedStrikes,
		Missed = observedMissed,
		Ball = if court then court:GetBallSnapshot() else nil,
		Generation = if court then court:GetGeneration() else nil,
	})
end

local function awaitDecisionAsync(timeoutSeconds: number): Decision?
	local deadline = os.clock() + timeoutSeconds
	while #decisions == 0 and os.clock() < deadline do
		task.wait()
	end
	return table.remove(decisions, 1)
end

-- Waits until the Player has a Court and a living character placed inside it,
-- both different from the ones given
local function awaitPlacedAsync(player: Player, oldCharacter: Model?, oldCourt: Court.Court?): (Court.Court, BasePart)
	local deadline = os.clock() + 10
	repeat
		local court = CourtActionGuard.getCourt(player)
		local root = CourtActionGuard.getAliveRoot(player)
		if
			court
			and root
			and court ~= oldCourt
			and player.Character ~= oldCharacter
			and court:ContainsPositionFor(player, root.Position, 0)
		then
			return court, root
		end
		task.wait(0.1)
	until os.clock() >= deadline
	error("The Player was not placed in a Court within 10 seconds")
end

local function placeBallBeside(court: Court.Court, root: BasePart)
	local position = court:ToCourtPosition(root.Position)
	local offset = findClearOffset(court, position, BESIDE_STUDS)
	if offset == nil then
		error("No clear place beside the Player for the Ball")
	end
	placeBall(court, position + offset, Vector2.new(0, -PINNED_SPEED))
	resyncViewers(court)
end

--[[
	One stale-context trial. The client clicks with the Ball beside it and holds
	the request; replace then changes what the click was made for and returns the
	character and Court that must no longer be current. The held request must be
	refused without effect, and a fresh click right after it must be struck,
	which shows the refused one used no cooldown.
]]
local function runStaleTrialAsync(player: Player, replace: (Court.Court) -> (Model?, Court.Court?)): string?
	local court, root = awaitPlacedAsync(player)
	placeBallBeside(court, root)
	task.wait(SYNC_SETTLE_SECONDS)

	table.clear(decisions)
	local clickAt = workspace:GetServerTimeNow() + SCHEDULE_LEAD_SECONDS
	player:SetAttribute(HOLD_ATTRIBUTE, STALE_HOLD_SECONDS)
	player:SetAttribute(SWING_AT_ATTRIBUTE, clickAt)
	waitUntil(clickAt + SCHEDULE_LEAD_SECONDS)
	player:SetAttribute(HOLD_ATTRIBUTE, nil)

	local oldCharacter, oldCourt = replace(court)
	local current, currentRoot = awaitPlacedAsync(player, oldCharacter, oldCourt)
	placeBallBeside(current, currentRoot)
	-- Scheduled now, since an attribute set after the held request arrives would
	-- reach the client too late to follow it inside the cooldown
	local freshAt = clickAt + STALE_HOLD_SECONDS + FRESH_AFTER_HOLD_SECONDS
	if #decisions > 0 or freshAt < workspace:GetServerTimeNow() + SCHEDULE_LEAD_SECONDS then
		return "the replacement took too long for the hold; raise STALE_HOLD_SECONDS"
	end
	player:SetAttribute(SWING_AT_ATTRIBUTE, freshAt)

	observe(current)
	local before = current:GetBallSnapshot()
	local generation = current:GetGeneration()
	local stale = awaitDecisionAsync(clickAt + STALE_HOLD_SECONDS + 2 - workspace:GetServerTimeNow())
	local fresh = awaitDecisionAsync(2)
	observe(nil)

	local serverCooldown = WallDefenseConfig.Strike.CooldownSeconds
		- WallDefenseConfig.Strike.ServerCooldownSlackSeconds
	local after = if stale then stale.Ball else nil
	if stale == nil or after == nil then
		return "the held request never arrived"
	elseif stale.Reason ~= "StaleContext" then
		return `the held request returned {stale.Reason}, expected StaleContext`
	elseif stale.Strikes > 0 then
		return "the held request struck the Ball"
	elseif after.Velocity ~= before.Velocity or (after.Position - before.Position).Magnitude > 0.05 then
		return "the held request moved the Ball"
	elseif stale.Generation ~= generation then
		return "the Ball's generation changed while the held request was judged"
	elseif fresh == nil then
		return "the fresh click never arrived"
	elseif fresh.Reason ~= "Struck" then
		return `the fresh click returned {fresh.Reason}, expected Struck`
	elseif fresh.At - stale.At >= serverCooldown then
		return `inconclusive: the fresh click came {fresh.At - stale.At} s later, past the cooldown`
	end
	return nil
end

--[[
	The save trial. The Ball runs into the Solo Court's Miss wall past the
	Player; the click lands just before the Miss and its request arrives just
	after it, still within the rewind. It must save the Ball on the same
	generation and cancel the relaunch.
]]
local function runSaveTrialAsync(player: Player): string?
	local court, root = awaitPlacedAsync(player)
	local missSide = court:GetBallSnapshot().Polygon[1]
	if missSide.Panels[1].Behavior ~= "Miss" then
		return "run this in Solo Practice, whose side 1 is a Miss wall"
	end

	local position = court:ToCourtPosition(root.Position)
	local foot = missSide.Start + missSide.Tangent * (position - missSide.Start):Dot(missSide.Tangent)
	local standAt = foot + missSide.Normal * SAVE_STANDOFF_STUDS
	local character = assert(player.Character, "The Player lost their character")
	local frame = court:GetBallSnapshot().Frame
	local destination =
		frame:PointToWorldSpace(Vector3.new(standAt.X, frame:PointToObjectSpace(root.Position).Y, standAt.Y))
	character:PivotTo(CFrame.new(destination) * root.CFrame.Rotation * root.CFrame:ToObjectSpace(character:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	MovementGuard.rebase(player)
	task.wait(SYNC_SETTLE_SECONDS)

	local speed = WallDefenseConfig.Ball.Speed
	local start = standAt + missSide.Normal * speed * SAVE_LEAD_SECONDS
	for _, segment in court:GetBallSnapshot().Polygon do
		if (start - segment.Start):Dot(segment.Normal) <= WallDefenseConfig.Ball.Radius then
			return "the Court is too short for SAVE_LEAD_SECONDS"
		end
	end
	local probe: BallSimulation.State = { Position = start, Velocity = -missSide.Normal * speed }
	local missDelay: number? = nil
	for _, event in BallSimulation.step(probe, 2, court:GetBallSnapshot().Polygon, WallDefenseConfig.Ball) do
		if event.Kind == "Miss" then
			missDelay = event.Time
			break
		end
	end
	if missDelay == nil then
		return "the seeded Ball would not miss"
	end
	local atClick: BallSimulation.State = { Position = start, Velocity = -missSide.Normal * speed }
	BallSimulation.step(
		atClick,
		missDelay - SAVE_CLICK_BEFORE_MISS_SECONDS,
		court:GetBallSnapshot().Polygon,
		WallDefenseConfig.Ball
	)
	if (atClick.Position - standAt).Magnitude > WallDefenseConfig.Strike.Radius - 1 then
		return "the Ball would be out of reach at the click; lower SAVE_STANDOFF_STUDS"
	end

	table.clear(decisions)
	observe(court)
	setBall(court, start, -missSide.Normal * speed)
	resyncViewers(court)
	local generation = court:GetGeneration()
	-- From the seeded state's own time: the Court clock can trail now by a frame
	local seededAt = court:GetBallSnapshot().StateTime
	local clickAt = seededAt + missDelay - SAVE_CLICK_BEFORE_MISS_SECONDS
	local hold = math.max(SAVE_CLICK_BEFORE_MISS_SECONDS + SAVE_ARRIVE_AFTER_MISS_SECONDS - player:GetNetworkPing(), 0)
	player:SetAttribute(HOLD_ATTRIBUTE, hold)
	player:SetAttribute(SWING_AT_ATTRIBUTE, clickAt)
	local decision = awaitDecisionAsync(missDelay + 2)
	player:SetAttribute(HOLD_ATTRIBUTE, nil)
	observe(nil)

	if decision == nil then
		return "the click never arrived"
	elseif not decision.Missed then
		return "inconclusive: the request arrived before the Miss"
	elseif decision.Reason ~= "Struck" then
		return `the save returned {decision.Reason}, expected Struck (held {hold} s; enable StrikeTrace for its age)`
	elseif decision.Generation ~= generation then
		return "the Miss or the save changed the Ball's generation"
	elseif court._RelaunchAt ~= nil then
		return "the save left the relaunch waiting"
	end
	return nil
end

--[[
	The acceptance test for refusing a Strike made for an earlier context, in a
	one-player Solo Practice with StrikeTrace off. Prints PASS or FAIL per trial.
]]
local function runStaleContextAsync()
	local players = Players:GetPlayers()
	if #players ~= 1 or not PracticeService.isPracticing(players[1]) then
		error("Run the stale-context test in a one-player Solo Practice playtest")
	end
	local player = players[1]
	table.clear(decisions)
	local decidedConnection = StrikeService.StrikeDecided:Connect(function(decided, _requestId, reason)
		if decided == player then
			recordDecision(reason)
		end
	end)

	local trials: { { Name: string, Run: () -> string? } } = {
		{
			Name = "Relaunch",
			Run = function()
				return runStaleTrialAsync(player, function(court)
					court:_Launch()
					return nil, nil
				end)
			end,
		},
		{
			Name = "Respawn",
			Run = function()
				return runStaleTrialAsync(player, function()
					local character = player.Character
					player:LoadCharacter()
					return character, nil
				end)
			end,
		},
		{
			Name = "CourtSwitch",
			Run = function()
				return runStaleTrialAsync(player, function(court)
					PracticeService.release(player)
					PracticeService.begin(player)
					CourtBallService.resync(player)
					return nil, court
				end)
			end,
		},
		{
			Name = "SaveBeforeMiss",
			Run = function()
				return runSaveTrialAsync(player)
			end,
		},
	}

	local passed = 0
	for _, trial in trials do
		local ok, failure = pcall(trial.Run)
		player:SetAttribute(HOLD_ATTRIBUTE, nil)
		observe(nil)
		if ok and failure == nil then
			passed += 1
			print(`[StrikeFixture] PASS {trial.Name}`)
		else
			warn(`[StrikeFixture] FAIL {trial.Name}: {failure}`)
		end
		-- Every trial ends with an accepted Strike, so let both cooldowns run out
		task.wait(WallDefenseConfig.Strike.CooldownSeconds + 0.1)
	end
	decidedConnection:Disconnect()
	print(`[StrikeFixture] Stale context: {passed}/{#trials} passed`)
end

--[[
	One rebuild trial. The client clicks with the Ball beside it and holds its
	request. Meanwhile the server strikes the Ball itself, which the client
	sees as another Player's Strike, judged rewindSeconds before it is made.
	The client's own request then arrives and must get expectedReason: Struck
	when the injected Strike began before the click (the client replays the
	click on it), Stale when it began after.
]]
local function runRebuildTrialAsync(player: Player, rewindSeconds: number, expectedReason: string): string?
	local court, root = awaitPlacedAsync(player)
	placeBallBeside(court, root)
	task.wait(SYNC_SETTLE_SECONDS)

	table.clear(decisions)
	local clickAt = workspace:GetServerTimeNow() + SCHEDULE_LEAD_SECONDS
	player:SetAttribute(HOLD_ATTRIBUTE, REBUILD_HOLD_SECONDS)
	player:SetAttribute(SWING_AT_ATTRIBUTE, clickAt)
	waitUntil(clickAt + REBUILD_INJECT_AFTER_CLICK_SECONDS)

	local ball = court:GetBallSnapshot().Position
	local playerPosition = court:ToCourtPosition(root.Position)
	local injected = court:TryStrike(player, ball, ball - playerPosition, rewindSeconds)
	if injected ~= "Struck" then
		player:SetAttribute(HOLD_ATTRIBUTE, nil)
		return `the injected Strike returned {injected}, expected Struck`
	end

	local decision = awaitDecisionAsync(REBUILD_HOLD_SECONDS + 2)
	player:SetAttribute(HOLD_ATTRIBUTE, nil)
	if decision == nil then
		return "the held request never arrived"
	elseif decision.Reason ~= expectedReason then
		return `the request returned {decision.Reason}, expected {expectedReason}`
	end
	return nil
end

--[[
	The acceptance test for rebuilding pending Strikes, in a one-player Solo
	Practice, with network emulation on for the real check. Prints PASS or FAIL
	per trial for the server's side. The clients' rebuild and message lines
	(StrikeTrace is turned on) show the rest: the first trial's rebuild line
	logs predicted=true and its Strike answer a small error; the second logs
	reason=BeforeCourse.
]]
local function runRebuildAsync()
	local players = Players:GetPlayers()
	if #players ~= 1 or not PracticeService.isPracticing(players[1]) then
		error("Run the rebuild test in a one-player Solo Practice playtest")
	end
	local player = players[1]
	workspace:SetAttribute("StrikeTrace", true)
	table.clear(decisions)
	local decidedConnection = StrikeService.StrikeDecided:Connect(function(decided, _requestId, reason)
		if decided == player then
			recordDecision(reason)
		end
	end)

	local trials: { { Name: string, Rewind: number, Expected: string } } = {
		{ Name = "ClickAfterStrike", Rewind = REBUILD_EARLY_REWIND_SECONDS, Expected = "Struck" },
		{ Name = "ClickBeforeStrike", Rewind = 0, Expected = "Stale" },
	}
	local passed = 0
	for _, trial in trials do
		local ok, failure = pcall(runRebuildTrialAsync, player, trial.Rewind, trial.Expected)
		player:SetAttribute(HOLD_ATTRIBUTE, nil)
		if ok and failure == nil then
			passed += 1
			print(`[StrikeFixture] PASS {trial.Name}`)
		else
			warn(`[StrikeFixture] FAIL {trial.Name}: {failure}`)
		end
		task.wait(WallDefenseConfig.Strike.CooldownSeconds + 0.1)
	end
	decidedConnection:Disconnect()
	print(`[StrikeFixture] Rebuild: {passed}/{#trials} passed on the server. Check the client's rebuild lines.`)
end

function Module.start()
	local isRebuildRunning = false
	workspace:GetAttributeChangedSignal(REBUILD_REQUEST_ATTRIBUTE):Connect(function()
		if workspace:GetAttribute(REBUILD_REQUEST_ATTRIBUTE) ~= true then
			return
		end
		workspace:SetAttribute(REBUILD_REQUEST_ATTRIBUTE, nil)
		if isRebuildRunning then
			warn("[StrikeFixture] The rebuild test is already running.")
			return
		end
		isRebuildRunning = true
		task.spawn(function()
			local ok, message = pcall(runRebuildAsync)
			isRebuildRunning = false
			if not ok then
				warn(`[StrikeFixture] {message}`)
			end
		end)
	end)
	local isStaleContextRunning = false
	workspace:GetAttributeChangedSignal(STALE_CONTEXT_REQUEST_ATTRIBUTE):Connect(function()
		if workspace:GetAttribute(STALE_CONTEXT_REQUEST_ATTRIBUTE) ~= true then
			return
		end
		workspace:SetAttribute(STALE_CONTEXT_REQUEST_ATTRIBUTE, nil)
		if isStaleContextRunning then
			warn("[StrikeFixture] The stale-context test is already running.")
			return
		end
		isStaleContextRunning = true
		task.spawn(function()
			local ok, message = pcall(runStaleContextAsync)
			isStaleContextRunning = false
			if not ok then
				warn(`[StrikeFixture] {message}`)
			end
		end)
	end)
	workspace:GetAttributeChangedSignal(CLOSED_TERRITORY_REQUEST_ATTRIBUTE):Connect(function()
		if workspace:GetAttribute(CLOSED_TERRITORY_REQUEST_ATTRIBUTE) ~= true then
			return
		end
		workspace:SetAttribute(CLOSED_TERRITORY_REQUEST_ATTRIBUTE, nil)
		task.spawn(function()
			local ok, message = pcall(closedTerritoryAsync)
			if not ok then
				warn(`[StrikeFixture] {message}`)
			end
		end)
	end)
	workspace:GetAttributeChangedSignal(OVERLAP_REQUEST_ATTRIBUTE):Connect(function()
		if workspace:GetAttribute(OVERLAP_REQUEST_ATTRIBUTE) ~= true then
			return
		end
		workspace:SetAttribute(OVERLAP_REQUEST_ATTRIBUTE, nil)
		local ok, message = pcall(overlap)
		if not ok then
			warn(`[StrikeFixture] {message}`)
		end
	end)
	local busy = false
	workspace:GetAttributeChangedSignal(EDGE_REQUEST_ATTRIBUTE):Connect(function()
		local distance = workspace:GetAttribute(EDGE_REQUEST_ATTRIBUTE)
		if distance == nil then
			return
		end
		workspace:SetAttribute(EDGE_REQUEST_ATTRIBUTE, nil)
		if typeof(distance) ~= "number" or not (distance > 0 and distance < math.huge) then
			warn("[StrikeFixture] Set StrikeFixtureDistance to a finite positive distance in studs.")
			return
		end
		if busy then
			warn("[StrikeFixture] A setup is already in progress.")
			return
		end
		busy = true
		local ok, message = pcall(Module.edge, distance)
		busy = false
		if not ok then
			warn(`[StrikeFixture] {message}`)
		end
	end)
end

--[[
	Holds the ball, nearly still, at offset (Court space) from the Player's
	server position, until released. After each accepted strike it is put back,
	so repeated requests meet the same ball.
]]
function Module.pin(player: Player, offset: Vector2)
	disconnectAll()
	local court, root = getCourtAndRoot(player)
	local pinned = court:ToCourtPosition(root.Position) + offset
	local velocity = Vector2.new(0, -PINNED_SPEED)
	setBall(court, pinned, velocity)
	watch(court)

	pinConnection = RunService.Heartbeat:Connect(function()
		if court._Ball.Velocity.Magnitude > 1 then
			-- Struck: put the ball back once the strike has been sent
			setBall(court, pinned, velocity)
		else
			court._Ball.Position = pinned
		end
	end)
end

--[[
	Sends the ball at full speed toward the near wall along the Player's Court
	X, timed to miss secondsToMiss from now, for strikes just before or after
	a miss is committed.
]]
function Module.nearMiss(player: Player, secondsToMiss: number)
	disconnectAll()
	local court, root = getCourtAndRoot(player)
	local playerPosition = court:ToCourtPosition(root.Position)
	local config = WallDefenseConfig.Ball
	-- The Solo Court's side 1 is its near wall, a line of constant Z
	local nearZ = court._Polygon[1].Start.Y - config.Radius
	local start = Vector2.new(playerPosition.X, nearZ - config.Speed * secondsToMiss)
	setBall(court, start, Vector2.new(0, config.Speed))
	watch(court)
end

-- Stops any pin and relaunches the ball normally
function Module.release(player: Player)
	disconnectAll()
	local court = getCourtAndRoot(player)
	court:_Launch()
end

-- Strikes and ball events counted since the last pin or nearMiss
function Module.stats(): { [string]: number }
	return table.clone(stats)
end

return Module
