--!strict

--[[
	A countdown that can be paused and resumed, calling onExpired when it runs
	out. Times are server time, so an end time can be sent to clients and
	compared with their own workspace:GetServerTimeNow().
]]

local Module = {}
Module.__index = Module

export type CycleTimer = typeof(setmetatable(
	{} :: {
		Duration: number,
		_OnExpired: () -> (),
		_Remaining: number,
		_EndsAt: number?,
		_Thread: thread?,
		_IsDestroyed: boolean,
	},
	Module
))

--[[
	Creates a paused timer holding the full duration, in seconds.
]]
function Module.new(duration: number, onExpired: () -> ()): CycleTimer
	-- duration ~= duration catches NaN, which passes every range check
	if duration ~= duration or duration <= 0 or duration == math.huge then
		error(`Timer duration must be a positive finite number, got {duration}`)
	end

	local self = {
		Duration = duration,
		_OnExpired = onExpired,
		_Remaining = duration,
		_EndsAt = nil :: number?,
		_Thread = nil :: thread?,
		_IsDestroyed = false,
	}
	return setmetatable(self, Module)
end

function Module.IsRunning(self: CycleTimer): boolean
	return self._EndsAt ~= nil
end

function Module.GetRemaining(self: CycleTimer): number
	local endsAt = self._EndsAt
	if endsAt ~= nil then
		return math.max(0, endsAt - workspace:GetServerTimeNow())
	end
	return self._Remaining
end

--[[
	The server time the timer runs out at, or nil while paused.
]]
function Module.GetEndsAt(self: CycleTimer): number?
	return self._EndsAt
end

function Module.Resume(self: CycleTimer)
	if self._IsDestroyed or self._EndsAt ~= nil then
		return
	end

	local remaining = self._Remaining
	self._EndsAt = workspace:GetServerTimeNow() + remaining
	self._Thread = task.delay(remaining, function()
		self._Thread = nil
		self._EndsAt = nil
		self._Remaining = 0
		self._OnExpired()
	end)
end

function Module.Pause(self: CycleTimer)
	if self._EndsAt == nil then
		return
	end

	self._Remaining = self:GetRemaining()
	self._EndsAt = nil
	local thread = self._Thread
	if thread ~= nil then
		task.cancel(thread)
		self._Thread = nil
	end
end

--[[
	Stops the timer and refills it to the full duration. It stays paused until
	Resume is called.
]]
function Module.Restart(self: CycleTimer)
	self:Pause()
	self._Remaining = self.Duration
end

function Module.Destroy(self: CycleTimer)
	self:Pause()
	self._IsDestroyed = true
end

return Module
