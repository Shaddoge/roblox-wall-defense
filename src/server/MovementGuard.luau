--!strict

--[[
	Checks where each client moves its own character while it is in a Court,
	and moves it back when it breaks the rules. The client simulates its own
	character (and runs its own dash, see DashController), so the server cannot
	stop a move, only notice it afterwards. Each position the server sees is
	charged against a movement budget (see MovementBudget) and checked against
	the Court's walls; on a violation the character goes back to the last
	position that broke no rule. Ordinary replication delay must never cause a
	correction, so every limit carries slack (WallDefenseConfig.Movement).

	It also checks the positions clients report with their strikes: each one
	must be passed by the server's copy of the character soon after (see
	ClaimCheck), or ClaimFailed fires.

	A character is tracked from the first time it is seen inside its Court, or
	from rebase, which server code that moves a tracked character must call.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Packages.signal)

local DashMotion = require(ReplicatedStorage.Shared.DashMotion)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local ClaimCheck = require(script.Parent.ClaimCheck)
local Court = require(script.Parent.Court)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local MovementBudget = require(script.Parent.MovementBudget)
local PlayerService = require(script.Parent.PlayerService)

export type CorrectionReason = "Speed" | "OutOfBounds"

type Tracker = {
	Court: Court.Court,
	Root: BasePart,
	Humanoid: Humanoid,
	Budget: MovementBudget.Budget,
	LastSamplePosition: Vector3,
	-- Where the character last stood with a full walking reserve, which a
	-- correction puts it back to. A sample that merely broke no rule would keep
	-- the part of a refused dash the reserve happened to cover.
	LastValidPosition: Vector3,
	-- Set while positions the client sent before a server move may still arrive
	SettleStartedAt: number?,
	-- Strike positions waiting for the server's copy to pass them
	Claims: ClaimCheck.Claims,
}

local MOVEMENT = WallDefenseConfig.Movement
local STRIKE = WallDefenseConfig.Strike
-- The strike cooldown allows about two within ClaimCheckSeconds
local MAX_PENDING_CLAIMS = 4
-- Also the deepest overdraft allowed: the movement that can run ahead of its
-- request is at most one dash
local DASH_STUDS = DashMotion.getDistance(WallDefenseConfig.Dash) * (1 + MOVEMENT.SpeedTolerance)
local BUDGET_RULES: MovementBudget.Rules = {
	GraceSeconds = MOVEMENT.ReplicationGraceSeconds,
	MaxOverdraftStuds = DASH_STUDS,
}

local Module = {
	-- Fires after the server has put a Player's character back
	Corrected = Signal.new() :: Signal.Signal<Player, CorrectionReason>,
	-- Fires when the server's copy of a Player never passed a position they
	-- reported with a strike
	ClaimFailed = Signal.new() :: Signal.Signal<Player>,
}

local trackers: { [Player]: Tracker? } = {}

local function getWalkRate(tracker: Tracker): number
	return tracker.Humanoid.WalkSpeed * (1 + MOVEMENT.SpeedTolerance)
end

local function getAliveParts(player: Player): (Court.Court?, BasePart?, Humanoid?)
	local court = CourtActionGuard.getCourt(player)
	local root = if court then CourtActionGuard.getAliveRoot(player) else nil
	local character = if root then root.Parent else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if court == nil or root == nil or humanoid == nil then
		return nil, nil, nil
	end
	return court, root, humanoid
end

local function startTracking(player: Player, court: Court.Court, root: BasePart, humanoid: Humanoid): Tracker
	local tracker: Tracker = {
		Court = court,
		Root = root,
		Humanoid = humanoid,
		Budget = MovementBudget.new(0),
		LastSamplePosition = root.Position,
		LastValidPosition = root.Position,
		SettleStartedAt = nil,
		Claims = ClaimCheck.new(),
	}
	tracker.Budget.Studs = getWalkRate(tracker) * MOVEMENT.BurstSeconds
	trackers[player] = tracker
	return tracker
end

-- Takes LastValidPosition as the new start, and ignores positions until the
-- client has had time to see where the server put its character. Pending
-- claims are dropped undecided, since the server's move breaks the path they
-- are judged against.
local function beginSettle(tracker: Tracker, now: number)
	tracker.Budget = MovementBudget.new(0)
	tracker.LastSamplePosition = tracker.LastValidPosition
	tracker.SettleStartedAt = now
	ClaimCheck.clear(tracker.Claims)
end

local function correct(player: Player, tracker: Tracker, reason: CorrectionReason, now: number)
	local root = tracker.Root
	root.CFrame = CFrame.new(tracker.LastValidPosition) * root.CFrame.Rotation
	root.AssemblyLinearVelocity = Vector3.zero
	beginSettle(tracker, now)
	if RunService:IsStudio() then
		warn(`MovementGuard: put {player.Name} back ({reason})`)
	end
	Module.Corrected:Fire(player, reason)
end

local function step(player: Player, tracker: Tracker, now: number, deltaSeconds: number)
	local walkRate = getWalkRate(tracker)
	local reserveStuds = walkRate * MOVEMENT.BurstSeconds
	local settleStartedAt = tracker.SettleStartedAt
	if settleStartedAt ~= nil then
		local settled = now - settleStartedAt
		if settled < MOVEMENT.SettleSeconds then
			return
		end
		-- One grant for the whole wait, past the usual reserve, since the Player
		-- kept walking while their positions were ignored
		tracker.SettleStartedAt = nil
		tracker.Budget.Studs += walkRate * settled
	else
		MovementBudget.refill(tracker.Budget, walkRate * deltaSeconds, reserveStuds)
	end

	local court = tracker.Court
	local previous = tracker.LastSamplePosition
	-- The previous sample is inside the Court, or it would have been corrected
	if tracker.Budget.Studs >= reserveStuds then
		tracker.LastValidPosition = previous
	end

	local worldPosition = tracker.Root.Position
	local moved = (court:ToCourtPosition(worldPosition) - court:ToCourtPosition(previous)).Magnitude
	tracker.LastSamplePosition = worldPosition

	if not court:ContainsPositionFor(player, worldPosition, MOVEMENT.BoundsMarginStuds) then
		correct(player, tracker, "OutOfBounds", now)
	elseif MovementBudget.spend(tracker.Budget, BUDGET_RULES, now, moved) == "Exceeded" then
		correct(player, tracker, "Speed", now)
	elseif #tracker.Claims > 0 then
		local from = court:ToCourtPosition(previous)
		local to = court:ToCourtPosition(worldPosition)
		ClaimCheck.observe(tracker.Claims, from, to, now, STRIKE.ClaimMatchStuds, function(claim, verdict)
			if StrikeTrace.isEnabled() then
				StrikeTrace.log(
					"S",
					"claim",
					"player",
					player.UserId,
					"request",
					claim.RequestId,
					"verdict",
					verdict,
					"after",
					now - claim.ReceivedAt,
					"pos",
					claim.Position
				)
			end
			if verdict == "Failed" then
				if RunService:IsStudio() then
					warn(`MovementGuard: {player.Name} reported a strike position they never reached`)
				end
				Module.ClaimFailed:Fire(player)
			end
		end)
	end
end

local function onHeartbeat(deltaSeconds: number)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local court, root, humanoid = getAliveParts(player)
		local tracker = trackers[player]
		if tracker ~= nil and (tracker.Court ~= court or tracker.Root ~= root) then
			trackers[player] = nil
			tracker = nil
		end

		if tracker ~= nil then
			step(player, tracker, now, deltaSeconds)
		elseif
			court ~= nil
			and root ~= nil
			and humanoid ~= nil
			and court:ContainsPositionFor(player, root.Position, 0)
		then
			-- A new character is placed by the server, so it is judged only once
			-- it stands in its Court
			startTracking(player, court, root, humanoid)
		end
	end
end

local function onPlayerLeaving(player: Player)
	trackers[player] = nil
end

--[[
	Accepts the character's current position and ignores the client's
	positions for Movement.SettleSeconds. Call it after the server moves a
	character in a Court, or the client's older positions arriving afterwards
	would look like a violation.
]]
function Module.rebase(player: Player)
	local court, root, humanoid = getAliveParts(player)
	if court == nil or root == nil or humanoid == nil then
		trackers[player] = nil
		return
	end
	beginSettle(startTracking(player, court, root, humanoid), os.clock())
end

--[[
	How far, in studs, a position a Player reports with a strike may be from
	the server's copy of their character: ClaimWalkSeconds of walking, plus the
	distance of any accepted dash the server has not seen yet. Zero without a
	living character in a Court.
]]
function Module.getClaimAllowance(player: Player): number
	local _, root, humanoid = getAliveParts(player)
	if root == nil or humanoid == nil then
		return 0
	end

	local walkingStuds = humanoid.WalkSpeed * (1 + MOVEMENT.SpeedTolerance) * STRIKE.ClaimWalkSeconds
	local tracker = trackers[player]
	if tracker == nil or tracker.Root ~= root then
		return walkingStuds
	end
	local budget = tracker.Budget
	local dashStuds = if os.clock() <= budget.DashExpiresAt then budget.DashStuds else 0
	return walkingStuds + dashStuds
end

--[[
	Waits up to ClaimCheckSeconds for the server's copy of the Player to pass
	within ClaimMatchStuds of a position they reported with a strike (Court
	space), and fires ClaimFailed if it does not. Does nothing for a character
	that is not tracked, or while the server ignores its positions after moving
	it.
]]
function Module.expectClaim(
	player: Player,
	courtPosition: Vector2,
	requestId: number?
): "Scheduled" | "NoTracker" | "Settling"
	local tracker = trackers[player]
	if tracker == nil then
		return "NoTracker"
	end
	if tracker.SettleStartedAt ~= nil then
		return "Settling"
	end

	local now = os.clock()
	ClaimCheck.add(tracker.Claims, {
		RequestId = requestId,
		Position = courtPosition,
		ReceivedAt = now,
		Deadline = now + STRIKE.ClaimCheckSeconds,
	}, MAX_PENDING_CLAIMS)
	return "Scheduled"
end

-- Allows one dash's distance on top of walking, for a dash the server accepted
-- just now. Does nothing for a character that is not tracked.
function Module.authorizeDash(player: Player)
	local tracker = trackers[player]
	if tracker == nil then
		return
	end

	local now = os.clock()
	local expiresAt = now + WallDefenseConfig.Dash.DurationSeconds + MOVEMENT.ReplicationGraceSeconds
	local settleStartedAt = tracker.SettleStartedAt
	if settleStartedAt ~= nil then
		-- Nothing is measured until the wait ends, so the distance must last
		-- until then
		expiresAt = math.max(expiresAt, settleStartedAt + MOVEMENT.SettleSeconds + MOVEMENT.ReplicationGraceSeconds)
	end
	MovementBudget.grantDash(tracker.Budget, DASH_STUDS, expiresAt)
end

function Module.init()
	local walkRate = StarterPlayer.CharacterWalkSpeed * (1 + MOVEMENT.SpeedTolerance)
	local unguardedStuds = walkRate * (MOVEMENT.BurstSeconds + WallDefenseConfig.Dash.DurationSeconds)
	local dashDistance = DashMotion.getDistance(WallDefenseConfig.Dash)
	if unguardedStuds >= dashDistance then
		warn(
			`MovementGuard: the walking reserve allows {unguardedStuds} studs during a dash, not less than a`
				.. ` dash's {dashDistance}, so a refused dash is not corrected. Lower Movement.BurstSeconds.`
		)
	end
end

function Module.start()
	RunService.Heartbeat:Connect(onHeartbeat)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
