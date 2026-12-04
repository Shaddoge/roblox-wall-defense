--!strict

local Module = {}
Module.__index = Module

export type Cooldown = typeof(setmetatable(
	{} :: {
		Duration: number,
		_LastUsed: number?,
	},
	Module
))

function Module.new(duration: number): Cooldown
	if duration <= 0 then
		error(`Duration cannot be <= 0`)
	end
	local self = {
		Duration = duration,
		_LastUsed = nil :: number?,
	}
	return setmetatable(self, Module)
end

function Module.IsReady(self: Cooldown): boolean
	local isReady = self._LastUsed == nil or os.clock() - self._LastUsed >= self.Duration
	return isReady
end

function Module.TryUse(self: Cooldown): boolean
	if self:GetRemaining() <= 0 then
		self._LastUsed = os.clock()
		return true
	end

	return false
end

function Module.GetRemaining(self: Cooldown): number
	if self._LastUsed == nil or self:IsReady() then
		return 0
	end
	local remainingCooldown = math.max(0, self.Duration - (os.clock() - self._LastUsed))
	return remainingCooldown
end

return Module
