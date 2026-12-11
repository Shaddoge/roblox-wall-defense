--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local Court = require(script.Parent.Court)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local PowerBurstEnergy = require(script.Parent.PowerBurstEnergy)
local Session = require(script.Parent.Session)
local StrikeReproHarness = require(script.Parent.StrikeReproHarness)
local StrikeService = require(script.Parent.StrikeService)

-- What the client does at the click, for a moving-Ball trial: a Normal Strike,
-- a capture, or a capture followed by its release
export type MovingAction = "Strike" | "Capture" | "Release"

export type MovingOptions = {
	Action: MovingAction,
	-- Whether the Ball is closing on the Player at the click (default) or
	-- has passed them and is leaving
	Approach: boolean?,
	-- Studs per second; defaults to a Normal Strike's speed
	Speed: number?,
	-- Studs between the Player and the Ball at the click; defaults to 3
	ClickDistance: number?,
	-- Seconds from the capture click to the release click; defaults to 0.8
	ReleaseDelaySeconds: number?,
	-- Seconds from the seed to the click; must exceed the one-way delay so the
	-- Sync arrives first, and the flight must fit the Court (defaults to 0.5)
	FlightSeconds: number?,
}

export type MovingPlan = {
	-- Server times of the seed, the first click and the release click, if any
	SeedAt: number,
	ClickAt: number,
	ReleaseAt: number?,
	-- Server time after which the next trial can start
	EndAt: number,
}

-- Default seconds the Ball flies from the seed to the click, short enough to fit
-- the Practice Court at a Normal Strike's speed
local DEFAULT_FLIGHT_SECONDS = 0.5
-- Seconds from planning to the seed, so the fixture attributes reach a delayed client
local LEAD_SECONDS = 1.5
-- Seconds after the last click for the answers to arrive and the hold to expire
local SETTLE_SECONDS = 1.6
local LOOKAHEAD_STEP_SECONDS = 1 / 240
local DIRECTION_COUNT = 16
local DEFAULT_CLICK_DISTANCE_STUDS = 3
local DEFAULT_RELEASE_DELAY_SECONDS = 0.8

local Module = {}

-- The Ball starts on a line through the Player and flies along it, so it is
-- at ClickDistance from them FlightSeconds later, before them or past them.
-- Tries each direction until the Court's own walls leave that flight clear.
-- Returns the start's offset from the Player and the velocity.
local function findMovingTrajectory(
	court: Court.Court,
	playerPosition: Vector2,
	options: MovingOptions
): { Offset: Vector2, Velocity: Vector2 }?
	local polygon = court:GetBallSnapshot().Polygon
	local speed = options.Speed or WallDefenseConfig.Ball.Speed * WallDefenseConfig.Ball.StrikeSpeedMultiplier
	local clickDistance = options.ClickDistance or DEFAULT_CLICK_DISTANCE_STUDS
	local flightSeconds = options.FlightSeconds or DEFAULT_FLIGHT_SECONDS
	local startDistance = if options.Approach == false
		then speed * flightSeconds - clickDistance
		else clickDistance + speed * flightSeconds
	local clearance = WallDefenseConfig.Ball.Radius + 0.5

	for index = 0, DIRECTION_COUNT - 1 do
		local angle = index * 2 * math.pi / DIRECTION_COUNT
		local direction = Vector2.new(math.cos(angle), math.sin(angle))
		local offset = direction * startDistance
		local state = { Position = playerPosition + offset, Velocity = -direction * speed }
		local isClear = true
		for _, segment in polygon do
			isClear = isClear and (state.Position - segment.Start):Dot(segment.Normal) >= clearance
		end
		local elapsed = 0
		while isClear and elapsed < flightSeconds do
			isClear = #BallSimulation.step(state, LOOKAHEAD_STEP_SECONDS, polygon, WallDefenseConfig.Ball) == 0
			elapsed += LOOKAHEAD_STEP_SECONDS
		end
		if isClear then
			return { Offset = offset, Velocity = -direction * speed }
		end
	end
	return nil
end

-- Uses private state only to seed a repeatable Studio trial, never for live admission.
function Module.prepare(player: Player)
	assert(RunService:IsStudio() and RunService:IsServer(), "Power Burst fixtures require a Studio server")
	local court = assert(CourtActionGuard.getCourt(player), "Wait for the Player's active Court")
	assert(court._Connection ~= nil, "Wait for active play")
	court:Stop()
	StrikeReproHarness.seed(player, Vector2.zero, Vector2.new(0.01, 0))
	local energy = assert(court.PowerBurstEnergy, "The Court has no Energy ledger")
	energy:FillFixture(player)
end

--[[
	Studio only. Plans one moving-Ball trial for a Player who stands still:
	the Ball is seeded on a clear straight flight and the client is scheduled,
	through its fixture attributes, to press at the server time the Ball is
	ClickDistance away. A Release also presses Strike ReleaseDelaySeconds later.
	The clicks are planned from the seed time, so the distance actually
	reached is what the trace records, not what is asked for here.
]]
function Module.prepareMoving(player: Player, options: MovingOptions): MovingPlan
	assert(RunService:IsStudio() and RunService:IsServer(), "Power Burst fixtures require a Studio server")
	local court = assert(CourtActionGuard.getCourt(player), "Wait for the Player's active Court")
	local root = assert(CourtActionGuard.getAliveRoot(player), "Wait for the Player's living character")
	assert(court._Connection ~= nil, "Wait for active play")
	local trajectory = assert(
		findMovingTrajectory(court, court:ToCourtPosition(root.Position), options),
		"No clear straight flight here: move the Player away from the walls"
	)
	if options.Action ~= "Strike" then
		local energy = assert(court.PowerBurstEnergy, "The Court has no Energy ledger")
		energy:FillFixture(player)
	end

	court:Stop()
	local seedAt = workspace:GetServerTimeNow() + LEAD_SECONDS
	local clickAt = seedAt + (options.FlightSeconds or DEFAULT_FLIGHT_SECONDS)
	local releaseAt = if options.Action == "Release"
		then clickAt + (options.ReleaseDelaySeconds or DEFAULT_RELEASE_DELAY_SECONDS)
		else nil
	player:SetAttribute("StrikeFixtureHoldSeconds", nil)
	if options.Action == "Strike" then
		player:SetAttribute("StrikeFixtureSwingAt", clickAt)
	else
		player:SetAttribute("PowerBurstFixtureCaptureAt", clickAt)
		if releaseAt ~= nil then
			player:SetAttribute("StrikeFixtureSwingAt", releaseAt)
		end
	end
	task.delay(seedAt - workspace:GetServerTimeNow(), function()
		if not court:IsDestroyed() and CourtActionGuard.getCourt(player) == court then
			StrikeReproHarness.seed(player, trajectory.Offset, trajectory.Velocity)
		end
	end)
	return { SeedAt = seedAt, ClickAt = clickAt, ReleaseAt = releaseAt, EndAt = (releaseAt or clickAt) + SETTLE_SECONDS }
end

--[[
	Studio only. Runs count moving-Ball trials one after another, with the
	StrikeTrace on, and prints the server's reason for every request the Player
	made, in order. Yields. Read the numbers from the trace, not from here.
]]
function Module.runMovingTrialsAsync(player: Player, options: MovingOptions, count: number): { string }
	workspace:SetAttribute("StrikeTrace", true)
	local reasons: { string } = {}
	local connection = StrikeService.StrikeDecided:Connect(
		function(decidedPlayer: Player, _requestId: number, reason: string)
			if decidedPlayer == player then
				table.insert(reasons, reason)
			end
		end
	)
	for trial = 1, count do
		local plan = Module.prepareMoving(player, options)
		print(
			`[BurstFixture] trial {trial}/{count} action={options.Action} clickAt={plan.ClickAt} releaseAt={plan.ReleaseAt}`
		)
		task.wait(plan.EndAt - workspace:GetServerTimeNow())
	end
	connection:Disconnect()
	print(`[BurstFixture] reasons {table.concat(reasons, ",")}`)
	return reasons
end

function Module.checkRules(): { string }
	assert(RunService:IsStudio() and RunService:IsServer(), "Power Burst fixtures require a Studio server")
	local players = Players:GetPlayers()
	assert(#players >= 2, "Run the rules fixture with two living clients")
	local owner, opponent = players[1], players[2]
	local layout = ArenaLayout.generate(WallDefenseConfig.Arena.Layouts[1])
	local model = ArenaBuilder.build(layout, CFrame.new(0, -1000, 0), workspace)
	local court = Court.fromLayout(model, layout)
	court:AssignTerritory(owner, "Territory1")
	court:AssignTerritory(opponent, "Territory2")
	court:Start()
	assert(court._Connection, "Fixture Court did not start"):Disconnect()
	local passed: { string } = {}
	local function check(condition: boolean, name: string)
		assert(condition, name)
		table.insert(passed, name)
	end
	local function seed()
		court:Stop()
		court._Ball = { Position = Vector2.zero, Velocity = Vector2.new(40, 0) }
		court._RelaunchAt = nil
		court._LastStrikeClock = nil
		-- A capture is refused for a click before a clock reset an earlier case made
		court._LastClockResetAt = nil
		court._LastStriker = opponent
		court._ClockOrigin = workspace:GetServerTimeNow() - court._Clock
		court:_Record(court._Clock, court._Ball.Position, court._Ball.Velocity)
	end
	local spent = 0
	local function spend(): boolean
		spent += 1
		return true
	end
	local function current(): boolean
		return true
	end
	local function capture(): number
		check(
			court:TryCapture(owner, Vector2.zero, court:GetCourseId(), 0, workspace:GetServerTimeNow(), spend, current)
				== "Captured",
			"capture succeeds"
		)
		return assert(court:GetCapture()).Id
	end
	local function strike(player: Player, id: number?, time: number?): Court.StrikeResult
		return court:TryStrike(
			player,
			Vector2.zero,
			Vector2.new(0, -1),
			0,
			nil,
			nil,
			time or workspace:GetServerTimeNow(),
			id
		)
	end
	local ok, failure = pcall(function()
		seed()
		check(court:TryCapture(owner, Vector2.zero, court:GetCourseId(), 0, workspace:GetServerTimeNow(), function()
			return false
		end, current) == "NoEnergy", "empty meter changes no Ball state")
		check(court._Ball.Velocity.Magnitude == 40, "refused capture preserves velocity")
		check(
			court:TryCapture(
				owner,
				Vector2.new(100, 100),
				court:GetCourseId(),
				0,
				workspace:GetServerTimeNow(),
				spend,
				current
			) == "OutOfRange",
			"capture checks range"
		)
		check(
			court:TryCapture(
				owner,
				Vector2.zero,
				court:GetCourseId() - 1,
				0,
				workspace:GetServerTimeNow(),
				spend,
				current
			) == "StaleContext",
			"capture checks course"
		)
		check(spent == 0, "refusals spend no Energy")
		local before = workspace:GetServerTimeNow() - 0.01
		local id = capture()
		check(
			court:TryStrike(
				owner,
				Vector2.new(100, 100),
				Vector2.new(1, 0),
				0,
				nil,
				nil,
				workspace:GetServerTimeNow(),
				id
			)
					== "OutOfRange"
				and court:GetCapture() ~= nil,
			"out-of-range release keeps hold"
		)
		check(
			court:TryStrike(owner, Vector2.zero, Vector2.zero, 0, nil, nil, workspace:GetServerTimeNow(), id)
					== "InvalidAim"
				and court:GetCapture() ~= nil,
			"invalid aim keeps hold"
		)
		check(court._Ball.Velocity == Vector2.zero and spent == 1, "capture freezes and spends once")
		check(court:GetBallSnapshot().Capture ~= nil, "Sync snapshot identifies hold")
		check(
			court:TryCapture(
				opponent,
				Vector2.zero,
				court:GetCourseId(),
				0,
				workspace:GetServerTimeNow(),
				spend,
				current
			)
					== "BallHeld"
				and spent == 1,
			"second contender cannot spend"
		)
		check(strike(opponent, id) == "StaleCapture", "opponent cannot release")
		check(strike(owner, nil, before) == "CaptureBoundary", "old normal input cannot cross capture")
		check(strike(owner, nil) == "BallHeld", "ordinary input cannot release")
		check(strike(owner, id + 1) == "StaleCapture", "release checks capture id")
		court:SetSpeedTier(4)
		check(
			strike(owner, id) == "Struck" and court._Ball.Velocity.Magnitude == 120,
			"release uses current Tier and ceiling"
		)
		check(court:GetLastStriker() == owner, "release updates credit")
		check(strike(owner, id) == "StaleCapture", "duplicate release cannot become normal")
		check(strike(owner, nil, before) == "CaptureBoundary", "old input remains blocked after release")
		check(
			strike(opponent, nil) == "Struck" and math.abs(court._Ball.Velocity.Magnitude - 84) < 0.001,
			"Normal return drops Power speed"
		)

		-- The hold is stepped without real time passing, so the clicked moment
		-- and the receipt moment are a known number of steps apart
		local function releaseAfter(
			steps: number
		): { Result: Court.StrikeResult, StateTime: number?, ClickedAt: number }
			seed()
			local heldId = capture()
			local clickedAt = assert(court._Capture, "capture missing").StartedAt + 0.01
			for _ = 1, steps do
				court:_Step(1 / 60)
			end
			local stateTime: number? = nil
			local connection = court.BallStruck:Connect(function(_position, _velocity, _stamp, _origin, time)
				stateTime = time
			end)
			local result = strike(owner, heldId, clickedAt)
			connection:Disconnect()
			return { Result = result, StateTime = stateTime, ClickedAt = clickedAt }
		end
		local function carriedStuds(): number
			return court._Ball.Position.Magnitude
		end

		-- Tier 0 keeps the carried flight short enough to stay clear of the walls
		court:SetSpeedTier(0)
		local late = releaseAfter(9)
		check(late.Result == "Struck", "late release accepted")
		check(
			late.StateTime ~= nil and math.abs(late.StateTime - late.ClickedAt) < 0.0001,
			"release starts at its click, not at receipt"
		)
		local lateStart = assert(court._LastStrikeClock, "release set no strike clock")
		check(
			lateStart < court._Clock
				and math.abs(carriedStuds() - court._Ball.Velocity.Magnitude * (court._Clock - lateStart)) < 0.001,
			"release is carried forward from the held position to now"
		)

		local old = releaseAfter(30)
		local rewind = WallDefenseConfig.Strike.MaxRewindSeconds
		check(old.Result == "Struck", "old release accepted")
		check(
			math.abs(assert(court._LastStrikeClock, "release set no strike clock") - (court._Clock - rewind)) < 0.0001
				and math.abs(carriedStuds() - court._Ball.Velocity.Magnitude * rewind) < 0.001,
			"release start is clamped to the rewind limit"
		)

		-- The seeded flight is stepped without real time passing, then captured
		-- as if clicked ageSeconds before the Court clock
		local stepSeconds = WallDefenseConfig.Simulation.StepSeconds
		local function captureClickedAgo(steps: number, ageSeconds: number, claim: Vector2): Court.StrikeResult
			for _ = 1, steps do
				court:_Step(stepSeconds)
			end
			local clickTime = court._ClockOrigin + court._Clock - ageSeconds
			return court:TryCapture(owner, claim, court:GetCourseId(), ageSeconds, clickTime, spend, current)
		end

		-- Clicked 0.1 s ago, 9 studs behind the Ball then and 13 behind it now
		seed()
		court._Accumulator = 0
		local clickPosition = Vector2.new(40 * (12 * stepSeconds - 0.1), 0)
		check(
			captureClickedAgo(12, 0.1, clickPosition - Vector2.new(9, 0)) == "Captured",
			"leaving capture judged at its click"
		)
		local held = assert(court._Capture, "click-time capture missing")
		check(
			(court._Ball.Position - clickPosition).Magnitude < 0.001 and court._Ball.Velocity == Vector2.zero,
			"capture holds the Ball where it was at the click"
		)
		check(
			math.abs(held.HoldClock - (court._Clock - 0.1)) < 0.0001
				and math.abs(held.StartedAt - (court._ClockOrigin + held.HoldClock)) < 0.0001
				and held.IncomingVelocity == Vector2.new(40, 0),
			"capture starts at its click"
		)
		local holdLeft = held.ExpiresAt - workspace:GetServerTimeNow()
		check(
			holdLeft <= WallDefenseConfig.PowerBurst.HoldSeconds
				and holdLeft > WallDefenseConfig.PowerBurst.HoldSeconds - 0.1,
			"hold counts from acceptance"
		)

		seed()
		court._Accumulator = 0
		local limitPosition = Vector2.new(40 * (18 * stepSeconds - rewind), 0)
		check(captureClickedAgo(18, 0.3, limitPosition) == "Captured", "old capture accepted at the limit")
		check(
			math.abs(assert(court._Capture).HoldClock - (court._Clock - rewind)) < 0.0001
				and (court._Ball.Position - limitPosition).Magnitude < 0.001,
			"capture sample is clamped to the rewind limit"
		)

		local spentBefore = spent
		seed()
		court._Accumulator = 0
		court._CaptureBoundaryAt = court._ClockOrigin + court._Clock + 6 * stepSeconds
		check(captureClickedAgo(6, 0.05, Vector2.zero) == "CaptureBoundary", "capture cannot cross a boundary")
		seed()
		court._Accumulator = 0
		court._MissClock = court._Clock + 6 * stepSeconds
		check(captureClickedAgo(6, 0.05, Vector2.zero) == "Missed", "capture never saves a pending miss")
		seed()
		court._Accumulator = 0
		court._LastStrikeClock = court._Clock + 6 * stepSeconds
		check(captureClickedAgo(6, 0.05, Vector2.zero) == "Stale", "capture cannot precede the last strike")
		check(spent == spentBefore and court:GetCapture() == nil, "refused captures spend no Energy")

		seed()
		court._Accumulator = 0
		for _ = 1, 12 do
			court:_Step(stepSeconds)
		end
		table.insert(
			court._PendingHits,
			{ Clock = court._Clock - 0.15, TerritoryId = "Territory1", Panel = 1, Striker = opponent }
		)
		table.insert(
			court._PendingHits,
			{ Clock = court._Clock - 0.02, TerritoryId = "Territory1", Panel = 2, Striker = opponent }
		)
		check(
			captureClickedAgo(0, 0.1, Vector2.new(40 * (12 * stepSeconds - 0.1), 0)) == "Captured",
			"capture before a hit"
		)
		check(
			#court._PendingHits == 1 and court._PendingHits[1].Panel == 1,
			"capture discards Wall hits after its click and keeps earlier ones"
		)

		seed()
		id = capture()
		assert(court._Capture).ExpiresAt = workspace:GetServerTimeNow()
		check(strike(owner, id) == "StaleCapture", "expiry wins at the deadline")
		check(
			court._Ball.Velocity == Vector2.new(40, 0) and court:GetLastStriker() == opponent,
			"expiry restores incoming velocity and credit"
		)
		local course = court:GetCourseId()
		court:_UpdateCapture()
		check(court:GetCourseId() == course, "expiry resumes only once")

		seed()
		capture()
		assert(court._Capture).IsOwnerCurrent = function()
			return false
		end
		court:_UpdateCapture()
		check(court:GetCapture() == nil and court._Ball.Velocity.Magnitude == 40, "owner departure resumes")

		seed()
		local committed = 0
		court.WallHitCommitted:Connect(function()
			committed += 1
		end)
		table.insert(
			court._PendingHits,
			{ Clock = court._Clock - 1, TerritoryId = "Territory1", Panel = 1, Striker = opponent }
		)
		capture()
		court:_Step(WallDefenseConfig.Simulation.StepSeconds)
		check(committed == 1 and court:GetCapture() ~= nil, "pending damage commits during hold")
		court:_Step(WallDefenseConfig.Simulation.StepSeconds)
		check(committed == 1, "pending damage commits once")
		court:BreakPanel("Territory1", 1)
		check(
			court:GetCapture() ~= nil and court:GetBallSnapshot().Velocity == Vector2.zero,
			"Panel change preserves hold"
		)
		court:Stop()
		check(court:GetCapture() == nil and court._Ball.Velocity == Vector2.zero, "Stop discards capture")
		seed()
		capture()
		assert(court._Capture).Character = assert(opponent.Character, "The opponent lost their character")
		court:_UpdateCapture()
		check(court:GetCapture() == nil and court._Ball.Velocity.Magnitude == 40, "character replacement resumes")
		seed()
		capture()
		court:_OnHeartbeat(workspace:GetServerTimeNow() + 1)
		check(court:GetCapture() == nil and court._Ball.Velocity.Magnitude == 40, "clock discontinuity cancels hold")
		seed()
		capture()
		court:Destroy()
		check(court:GetCapture() == nil, "Destroy discards capture")
	end)
	court:Destroy()
	model:Destroy()
	assert(ok, tostring(failure))
	return passed
end

function Module.checkEnergy(): { string }
	assert(RunService:IsStudio() and RunService:IsServer(), "Energy fixtures require a Studio server")
	local players = Players:GetPlayers()
	assert(#players >= 2, "Run the Energy fixture with two living clients")
	local owner, outsider = players[1], players[2]
	local originalAttribute = owner:GetAttribute("PowerBurstEnergy")
	-- These isolated Sessions never replace the Players' real Session membership.
	local session = Session.new(-1, { Capacity = 2 })
	session:_AddParticipant(owner)
	local energy = PowerBurstEnergy.new(session)
	local layout = ArenaLayout.generate(WallDefenseConfig.Arena.Layouts[1])
	local model = ArenaBuilder.build(layout, CFrame.new(0, -1000, 0), workspace)
	local court = Court.fromLayout(model, layout)
	court.PowerBurstEnergy = energy
	court:Start()
	assert(court._Connection, "Fixture Court did not start"):Disconnect()
	local passed: { string } = {}
	local function check(condition: boolean, name: string)
		assert(condition, name)
		table.insert(passed, name)
	end
	local function seed()
		court:Stop()
		court._Ball = { Position = Vector2.zero, Velocity = Vector2.new(40, 0) }
		court._RelaunchAt = nil
		court._LastStrikeClock = nil
		court._ClockOrigin = workspace:GetServerTimeNow() - court._Clock
		court:_Record(court._Clock, court._Ball.Position, court._Ball.Velocity)
	end
	local ok, failure = pcall(function()
		check(energy:Get(owner) == 0, "Session starts empty")
		seed()
		check(
			court:TryStrike(owner, Vector2.new(100, 100), Vector2.new(1, 0), 0) == "OutOfRange"
				and energy:Get(owner) == 0,
			"miss grants no Energy"
		)
		for index = 1, 5 do
			seed()
			check(court:TryStrike(owner, Vector2.zero, Vector2.new(1, 0), 0) == "Struck", "Normal Strike accepted")
			check(energy:Get(owner) == math.min(index * 25, 100), "Normal Strike earns 25 up to 100")
		end
		energy:AwardNormalStrike(outsider)
		check(energy:Get(outsider) == 0 and not energy:TrySpend(outsider), "outsider cannot earn or spend")
		check(
			court:TryCapture(
				owner,
				Vector2.new(100, 100),
				court:GetCourseId(),
				0,
				workspace:GetServerTimeNow(),
				function()
					return energy:TrySpend(owner)
				end,
				function()
					return true
				end
			)
					== "OutOfRange"
				and energy:Get(owner) == 100,
			"failed capture keeps full meter"
		)
		check(court:TryCapture(owner, Vector2.zero, court:GetCourseId(), 0, workspace:GetServerTimeNow(), function()
			return energy:TrySpend(owner)
		end, function()
			return true
		end) == "Captured" and energy:Get(owner) == 0, "earned Energy funds capture once")
		local capture = assert(court:GetCapture(), "Fixture capture missing")
		check(
			court:TryStrike(
				owner,
				Vector2.zero,
				Vector2.new(1, 0),
				0,
				nil,
				nil,
				workspace:GetServerTimeNow(),
				capture.Id
			)
					== "Struck"
				and energy:Get(owner) == 0,
			"Power release grants no Energy"
		)
		check(not energy:TrySpend(owner), "empty meter cannot spend again")
		energy:AwardNormalStrike(owner)
		energy:AwardNormalStrike(owner)
		court:Destroy()
		court = Court.fromLayout(model, layout)
		court.PowerBurstEnergy = energy
		check(court.PowerBurstEnergy:Get(owner) == 50, "replacement Court retains Energy")
		session:_RemoveParticipant(owner)
		check(energy:Get(owner) == 0, "leaving clears Energy")
		energy:AwardNormalStrike(owner)
		check(not energy:TrySpend(owner), "removed Participant cannot earn or spend")
		session:_AddParticipant(owner)
		check(energy:Get(owner) == 0, "rejoining starts empty")
		energy:AwardNormalStrike(owner)
		session:Destroy()
		energy:Destroy()
		check(energy:Get(owner) == 0 and next(energy._Values) == nil, "Session destruction clears ledger idempotently")
		energy:AwardNormalStrike(owner)
		check(not energy:TrySpend(owner), "destroyed ledger cannot earn or spend")
		check(
			owner:GetAttribute("PowerBurstEnergy") == originalAttribute,
			"isolated Session cannot overwrite live meter"
		)
	end)
	energy:Destroy()
	session:Destroy()
	court:Destroy()
	model:Destroy()
	assert(ok, tostring(failure))
	return passed
end

return Module
