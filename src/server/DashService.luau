--!strict

--[[
	Handles a Player's request to dash. The client moves its own character at
	once (see DashController) and only tells the server which way, with a
	RequestId it counts up. This checks the request and keeps the cooldown, and
	never moves the character, so a dash is not applied twice. A dash is
	movement only: it never strikes the ball.

	An accepted dash adds its distance to what MovementGuard lets the character
	move. A refused one is answered with Rejected and its RequestId, so the
	client stops that dash; whatever it already moved is judged by MovementGuard
	like any other movement. When MovementGuard puts the character back, the
	client is told with Corrected and the newest RequestId seen (see
	DashMessage).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DashMessage = require(ReplicatedStorage.Shared.DashMessage)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local MovementGuard = require(script.Parent.MovementGuard)
local PlayerService = require(script.Parent.PlayerService)

local RequestDash = ReplicatedStorage.Shared.Remotes.RequestDash :: RemoteEvent
local DashResolved = ReplicatedStorage.Shared.Remotes.DashResolved :: RemoteEvent

-- Shortest flat direction accepted, so a vertical or zero request is rejected
-- before it is normalized
local MIN_DIRECTION_LENGTH = 1e-3

local Module = {}

local lastRequestIds: { [Player]: number? } = {}
-- When each Player's last accepted dash counts as having happened, for the
-- cooldown. Never earlier than the one before it plus a full cooldown, so the
-- slack cannot add up over several dashes.
local lastDashTimes: { [Player]: number? } = {}

local function resolve(player: Player, resolution: DashMessage.Resolution, requestId: number)
	DashResolved:FireClient(player, resolution, requestId)
end

local function isNewRequestId(player: Player, requestId: number): boolean
	-- requestId == math.floor(requestId) also rejects NaN, which equals nothing
	return requestId == math.floor(requestId)
		and requestId >= 1
		and requestId <= DashMessage.MaxRequestId
		and requestId > (lastRequestIds[player] or 0)
end

local function isValidDirection(direction: unknown): boolean
	if typeof(direction) ~= "Vector3" then
		return false
	end
	local requested = direction :: Vector3
	if not CourtActionGuard.isFiniteVector(requested) then
		return false
	end
	local length = Vector3.new(requested.X, 0, requested.Z).Magnitude
	-- Written as not (<) so a NaN or infinite length is rejected too
	return length >= MIN_DIRECTION_LENGTH and length < math.huge
end

-- Uses the cooldown if it is ready, and returns whether it was
local function tryUseCooldown(player: Player): boolean
	local rules = WallDefenseConfig.Dash
	local now = os.clock()
	local lastDashTime = lastDashTimes[player]
	if lastDashTime == nil then
		lastDashTimes[player] = now
		return true
	end

	local nominalTime = lastDashTime + rules.CooldownSeconds
	if now < nominalTime - rules.ServerCooldownSlackSeconds then
		return false
	end
	lastDashTimes[player] = math.max(now, nominalTime)
	return true
end

local function onDashRequested(player: Player, requestId: unknown, direction: unknown)
	-- A request with no usable RequestId cannot be answered, since the client
	-- could not tell which dash the answer is about
	if typeof(requestId) ~= "number" then
		return
	end
	local id = requestId :: number
	if not isNewRequestId(player, id) then
		return
	end
	lastRequestIds[player] = id

	-- Checked after the arguments, so only a Participant with a Court is ever
	-- recorded for the cooldown
	local court = CourtActionGuard.getCourt(player)
	local isAllowed = isValidDirection(direction)
		and court ~= nil
		and not court:IsEliminated(player)
		and CourtActionGuard.getAliveRoot(player) ~= nil
		and tryUseCooldown(player)
	if isAllowed then
		MovementGuard.authorizeDash(player)
	else
		resolve(player, "Rejected", id)
	end
end

local function onCorrected(player: Player)
	resolve(player, "Corrected", lastRequestIds[player] or 0)
end

local function onPlayerLeaving(player: Player)
	lastRequestIds[player] = nil
	lastDashTimes[player] = nil
end

function Module.init() end

function Module.start()
	RequestDash.OnServerEvent:Connect(onDashRequested)
	MovementGuard.Corrected:Connect(onCorrected)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
