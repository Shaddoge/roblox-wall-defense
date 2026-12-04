--!strict

--[[
	The checks every Court action request (strike, dash) shares: finite
	arguments, that the Player's Session has a Court, and that their character
	is alive. Cooldowns stay with each action, since each has its own.
]]

local Court = require(script.Parent.Court)
local CourtRegistry = require(script.Parent.CourtRegistry)
local SessionService = require(script.Parent.SessionService)

local Module = {}

local function isFinite(number: number): boolean
	-- number ~= number catches NaN, which passes every range check
	return number == number and number ~= math.huge and number ~= -math.huge
end

function Module.isFiniteVector(value: Vector3): boolean
	return isFinite(value.X) and isFinite(value.Y) and isFinite(value.Z)
end

-- Nil if the Player is not in a Session, or the Session has no live Court
function Module.getCourt(player: Player): Court.Court?
	local session = SessionService.getSessionOf(player)
	return if session then CourtRegistry.get(session) else nil
end

function Module.getAliveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

return Module
