--!strict

--[[
	Shakes the local camera for a moment. Each shake starts at its profile's
	Magnitude and fades out; overlapping shakes do not add up, the strongest
	one at each moment wins, so a flurry of hits cannot throw the camera far.

	It moves Humanoid.CameraOffset, which the camera scripts apply on top of
	their own placement, so it never fights them over the camera's CFrame or
	rotation. Only sideways and vertical, never toward or away from the view.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

type Shake = {
	Magnitude: number,
	DurationSeconds: number,
	StartedAt: number,
}

local Module = {}

local player = Players.LocalPlayer
local shakes: { Shake } = {}
local connection: RBXScriptConnection? = nil
local shakenHumanoid: Humanoid? = nil

local function getHumanoid(): Humanoid?
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return humanoid
end

local function resetOffset()
	local humanoid = shakenHumanoid
	shakenHumanoid = nil
	if humanoid ~= nil then
		humanoid.CameraOffset = Vector3.zero
	end
end

local function stop()
	local current = connection
	connection = nil
	if current ~= nil then
		current:Disconnect()
	end
	table.clear(shakes)
	resetOffset()
end

local function onRenderStepped()
	local now = os.clock()
	local strongest = 0
	for index = #shakes, 1, -1 do
		local shake = shakes[index]
		local remaining = 1 - (now - shake.StartedAt) / shake.DurationSeconds
		if remaining <= 0 then
			table.remove(shakes, index)
		else
			-- Squared, so the shake dies away fast instead of lingering
			strongest = math.max(strongest, shake.Magnitude * remaining * remaining)
		end
	end

	local humanoid = getHumanoid()
	if #shakes == 0 or humanoid == nil then
		stop()
		return
	end

	if shakenHumanoid ~= humanoid then
		resetOffset()
		shakenHumanoid = humanoid
	end

	-- math.noise returns about -0.5 to 0.5, so doubling it spans the magnitude
	local time = now * WallDefenseConfig.Feedback.CameraShake.Frequency
	humanoid.CameraOffset = Vector3.new(math.noise(time, 0.3) * 2, math.noise(0.7, time) * 2, 0) * strongest
end

-- Starts a shake. Does nothing for a Magnitude of 0 or while the character is dead.
function Module.add(profile: WallDefenseConfig.CameraShakeProfile)
	if profile.Magnitude <= 0 or getHumanoid() == nil then
		return
	end

	table.insert(shakes, {
		Magnitude = profile.Magnitude,
		DurationSeconds = profile.DurationSeconds,
		StartedAt = os.clock(),
	})
	if connection == nil then
		connection = RunService.RenderStepped:Connect(onRenderStepped)
	end
end

-- Ends every shake at once and puts the camera back
function Module.clear()
	stop()
end

return Module
