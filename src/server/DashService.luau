--!strict

--[[
	Handles a Player's request to dash. The client sends only a direction in the
	world; the server checks it, that the Player is a Participant of a Session
	with a Court and alive, and the cooldown, then moves the character itself.
	A dash is movement only: it never strikes the ball.

	The move is a LinearVelocity constraint on the character's root, which
	replicates to the client that simulates the character, so the dash neither
	waits on the client nor lets it choose how far it goes. Gravity and the
	Court's walls still apply.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local PlayerService = require(script.Parent.PlayerService)

type Dash = {
	Attachment: Attachment,
	Constraint: LinearVelocity,
}

local RequestDash = ReplicatedStorage.Shared.Remotes.RequestDash :: RemoteEvent

-- Shortest flat direction accepted, so a vertical or zero request is rejected
-- before it is normalized
local MIN_DIRECTION_LENGTH = 1e-3
-- The constraint holds the character still this long when the dash ends. Freed
-- at once, the character slides on at dash speed and overshoots the distance.
local BRAKE_SECONDS = 0.08

local Module = {}

local cooldowns: { [Player]: Cooldown.Cooldown? } = {}
local activeDashes: { [Player]: Dash? } = {}

-- Safe to call more than once, and after the character is gone
local function stopDash(player: Player, dash: Dash)
	if activeDashes[player] == dash then
		activeDashes[player] = nil
	end
	dash.Constraint:Destroy()
	dash.Attachment:Destroy()
end

local function brakeDash(player: Player, dash: Dash)
	dash.Constraint.VectorVelocity = Vector3.zero
	task.delay(BRAKE_SECONDS, stopDash, player, dash)
end

local function startDash(player: Player, root: BasePart, direction: Vector3)
	local attachment = Instance.new("Attachment")
	attachment.Name = "DashAttachment"

	local constraint = Instance.new("LinearVelocity")
	constraint.Name = "DashVelocity"
	constraint.Attachment0 = attachment
	constraint.RelativeTo = Enum.ActuatorRelativeTo.World
	constraint.VectorVelocity = direction * WallDefenseConfig.Dash.Speed
	-- Unlimited force on the floor plane and none vertically, so gravity and
	-- steps still act on the character
	constraint.ForceLimitsEnabled = true
	constraint.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	constraint.MaxAxesForce = Vector3.new(math.huge, 0, math.huge)

	local dash: Dash = { Attachment = attachment, Constraint = constraint }
	activeDashes[player] = dash

	attachment.Parent = root
	constraint.Parent = root

	local duration = WallDefenseConfig.Dash.Distance / WallDefenseConfig.Dash.Speed
	task.delay(duration, brakeDash, player, dash)
end

local function onDashRequested(player: Player, direction: unknown)
	if typeof(direction) ~= "Vector3" then
		return
	end
	local requested = direction :: Vector3
	if not CourtActionGuard.isFiniteVector(requested) then
		return
	end

	-- The client's vertical component is ignored: a dash stays on the floor
	local flat = Vector3.new(requested.X, 0, requested.Z)
	local length = flat.Magnitude
	-- Written as not (<) so a NaN or infinite length is rejected too
	if not (length >= MIN_DIRECTION_LENGTH and length < math.huge) then
		return
	end

	local court = CourtActionGuard.getCourt(player)
	local root = CourtActionGuard.getAliveRoot(player)
	if court == nil or root == nil then
		return
	end

	-- Created only for a Participant with a Court, so a stranger's requests
	-- cost nothing to keep
	local cooldown = cooldowns[player] or Cooldown.new(WallDefenseConfig.Dash.CooldownSeconds)
	cooldowns[player] = cooldown
	if not cooldown:TryUse() then
		return
	end

	startDash(player, root, flat / length)
end

local function onPlayerLeaving(player: Player)
	cooldowns[player] = nil
	local dash = activeDashes[player]
	if dash ~= nil then
		stopDash(player, dash)
	end
end

function Module.init() end

function Module.start()
	RequestDash.OnServerEvent:Connect(onDashRequested)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
