--!strict

--[[
	Moves the local character through a dash the moment the Player asks, without
	waiting for the server (see CourtInputController, which decides when and which
	way). The character is simulated by this client, so a LinearVelocity created
	here takes effect at once and the server sees only where the character goes.

	Each frame the velocity is set from DashMotion's curve: the locked dash
	direction at the curve's speed, plus the Player's held move input blended in
	toward the end. At the end the sum is the Humanoid's own walking velocity, so
	the character neither stops nor lurches when the Humanoid takes over again.
	The dash is canceled on death, a new character, leaving the Court, and a
	server answer that covers its RequestId (see DashMessage).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DashMessage = require(ReplicatedStorage.Shared.DashMessage)
local DashMotion = require(ReplicatedStorage.Shared.DashMotion)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

type Dash = {
	RequestId: number,
	Attachment: Attachment,
	Constraint: LinearVelocity,
	Root: BasePart,
	Humanoid: Humanoid,
	-- Flat unit vector, fixed when the dash began
	Direction: Vector3,
	StartPosition: Vector3,
	-- Set at the first PreSimulation after begin: no physics step has run since
	-- the constraint was made, so the curve's clock starts there
	StartedAt: number?,
	LastTickAt: number,
	-- Held move input's speed along Direction since LastTickAt
	WalkAlongSpeed: number,
	-- Distance along Direction the blended move input has carried the character
	WalkTraveled: number,
	Connection: RBXScriptConnection,
	DiedConnection: RBXScriptConnection,
}

-- Sizes the first interval, before a real frame time is known
local FIRST_INTERVAL_SECONDS = 1 / 60
-- Bounds on the frame time used to size the next interval
local MIN_INTERVAL_SECONDS = 1 / 240
local MAX_INTERVAL_SECONDS = 0.1
local CHARACTER_LOAD_TIMEOUT_SECONDS = 10

local Module = {}

local player = Players.LocalPlayer
local activeDash: Dash? = nil
local lastRequestId = 0

-- Safe to call more than once, and after the character is gone
local function stopDash(dash: Dash)
	if activeDash == dash then
		activeDash = nil
	end
	dash.Connection:Disconnect()
	dash.DiedConnection:Disconnect()
	dash.Constraint:Destroy()
	dash.Attachment:Destroy()
end

-- Holds the dash speed plus the blended move input, and notes how fast the
-- move input goes along the dash
local function applyVelocity(dash: Dash, elapsed: number, speed: number)
	local walk = Vector3.zero
	local weight = DashMotion.getWalkWeight(WallDefenseConfig.Dash, elapsed)
	if weight > 0 then
		local humanoid = dash.Humanoid
		local move = humanoid.MoveDirection
		walk = Vector3.new(move.X, 0, move.Z) * humanoid.WalkSpeed * weight
	end
	dash.WalkAlongSpeed = walk:Dot(dash.Direction)
	dash.Constraint.VectorVelocity = dash.Direction * speed + walk
end

local function onPreSimulation(dash: Dash, deltaSeconds: number)
	if dash.Root.Parent == nil or dash.Humanoid.Health <= 0 then
		stopDash(dash)
		return
	end

	local now = os.clock()
	local rules = WallDefenseConfig.Dash
	local startedAt = dash.StartedAt or now
	dash.StartedAt = startedAt
	local elapsed = now - startedAt
	-- The step since the last tick ran at the move input's speed noted then
	dash.WalkTraveled += dash.WalkAlongSpeed * (now - dash.LastTickAt)
	dash.LastTickAt = now

	if elapsed >= rules.DurationSeconds then
		stopDash(dash)
		return
	end

	-- Measured at this tick, after every earlier step and before the next, so it
	-- includes everything already commanded. The move input's share is taken off
	-- so the curve is followed by the dash alone.
	local traveled = (dash.Root.Position - dash.StartPosition):Dot(dash.Direction) - dash.WalkTraveled
	local interval = math.clamp(deltaSeconds, MIN_INTERVAL_SECONDS, MAX_INTERVAL_SECONDS)
	applyVelocity(dash, elapsed, DashMotion.getCommandSpeed(rules, elapsed, traveled, interval))
end

--[[
	No knockdown in a Court: a dash into a wall would otherwise throw the
	character to the floor, and it would stay down after the dash ends. Set on
	the client because it simulates the character.
]]
local function updateKnockdown(character: Model?)
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		humanoid:SetStateEnabled(
			Enum.HumanoidStateType.FallingDown,
			player:GetAttribute(PlayerAttributes.InCourt) ~= true
		)
	end
end

local function onCharacterAdded(character: Model)
	-- The Humanoid can arrive a moment after the character does
	character:WaitForChild("Humanoid", CHARACTER_LOAD_TIMEOUT_SECONDS)
	updateKnockdown(character)
end

local function onDashResolved(resolution: DashMessage.Resolution, requestId: number)
	local dash = activeDash
	if dash == nil then
		return
	end

	-- A Correction covers every request the server had seen when it moved the
	-- character; a newer dash started from wherever the character stood
	local isCovered = if resolution == "Rejected" then dash.RequestId == requestId else dash.RequestId <= requestId
	if isCovered then
		stopDash(dash)
	end
end

local function listenForResolutionsAsync()
	local remote = ReplicatedStorage.Shared:WaitForChild("Remotes"):WaitForChild("DashResolved") :: RemoteEvent
	remote.OnClientEvent:Connect(onDashResolved)
end

function Module.isActive(): boolean
	return activeDash ~= nil
end

--[[
	Starts a dash along a flat unit direction and returns the RequestId to send
	the server with it, or nil if it did not begin. Does nothing without a
	living character or while another dash is running. The caller owns
	eligibility and the cooldown.
]]
function Module.begin(direction: Vector3): number?
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if activeDash ~= nil or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	-- Each id is used once, even by a dash the server never answers
	lastRequestId += 1

	local attachment = Instance.new("Attachment")
	attachment.Name = "DashAttachment"

	local constraint = Instance.new("LinearVelocity")
	constraint.Name = "DashVelocity"
	constraint.Attachment0 = attachment
	constraint.RelativeTo = Enum.ActuatorRelativeTo.World
	-- Force on the floor plane only, so gravity and steps still act on the
	-- character. Limited by mass: unlimited force against a wall throws the
	-- character into the air.
	local maxForce = root.AssemblyMass * WallDefenseConfig.Dash.MaxAcceleration
	constraint.ForceLimitsEnabled = true
	constraint.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	constraint.MaxAxesForce = Vector3.new(maxForce, 0, maxForce)

	constraint.VectorVelocity = direction
		* DashMotion.getCommandSpeed(WallDefenseConfig.Dash, 0, 0, FIRST_INTERVAL_SECONDS)

	local dash: Dash = {
		RequestId = lastRequestId,
		Attachment = attachment,
		Constraint = constraint,
		Root = root,
		Humanoid = humanoid,
		Direction = direction,
		StartPosition = root.Position,
		StartedAt = nil,
		LastTickAt = os.clock(),
		WalkAlongSpeed = 0,
		WalkTraveled = 0,
		Connection = RunService.PreSimulation:Connect(function(deltaSeconds: number)
			-- The dash is assigned below, before the first frame can run
			local current = activeDash
			if current ~= nil then
				onPreSimulation(current, deltaSeconds)
			end
		end),
		DiedConnection = humanoid.Died:Connect(function()
			local current = activeDash
			if current ~= nil then
				stopDash(current)
			end
		end),
	}
	activeDash = dash

	attachment.Parent = root
	constraint.Parent = root
	return lastRequestId
end

-- Ends the dash at once, wherever it is. Safe to call with none running.
function Module.cancel()
	local dash = activeDash
	if dash ~= nil then
		stopDash(dash)
	end
end

function Module.init() end

function Module.start()
	player.CharacterRemoving:Connect(Module.cancel)
	player.CharacterAdded:Connect(function(character: Model)
		task.spawn(onCharacterAdded, character)
	end)
	player:GetAttributeChangedSignal(PlayerAttributes.InCourt):Connect(function()
		if player:GetAttribute(PlayerAttributes.InCourt) ~= true then
			Module.cancel()
		end
		updateKnockdown(player.Character)
	end)
	updateKnockdown(player.Character)
	task.spawn(listenForResolutionsAsync)
end

return Module
