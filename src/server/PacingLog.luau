--!strict

--[[
	Studio-only pacing record for one Wall Defense Match, timed from its first
	launch to the end of its last Round (the Countdown and Results are not
	counted). It prints a "[Pacing]" line when each Round ends and a summary when the Match ends, so
	the pacing targets in gameplay-rules.md can be read off the Output instead of
	timed by hand: Round and Match durations, time between damaging hits,
	Strikes per Player, the Speed Tier reached and the time spent in transitions.

	Enabled by Diagnostics.PacingLog in WallDefenseConfig, or during a playtest
	by setting the PacingLog attribute on Workspace to true from the server. Never
	outside Studio. It only observes: nothing in the Match reads it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

export type PacingLog = {
	RoundStarted: (self: PacingLog, playerCount: number) -> (),
	TierReached: (self: PacingLog, tier: number) -> (),
	Struck: (self: PacingLog, striker: Player?) -> (),
	PanelHit: (self: PacingLog, victim: Player) -> (),
	RoundEnded: (self: PacingLog, outPlayer: Player?) -> (),
	Finished: (self: PacingLog) -> (),
}

local Module = {}

local PacingLog = {}
PacingLog.__index = PacingLog

function Module.isEnabled(): boolean
	return RunService:IsStudio()
		and (WallDefenseConfig.Diagnostics.PacingLog or workspace:GetAttribute("PacingLog") == true)
end

--[[
	Returns the recorder for a Match, or nil when diagnostics are off, so a
	disabled log costs one nil check at each call.
]]
function Module.new(label: string): PacingLog?
	if not Module.isEnabled() then
		return nil
	end

	return setmetatable({
		_Label = label,
		_MatchStart = nil :: number?,
		_MatchEnd = nil :: number?,
		_RoundNumber = 0,
		_RoundStart = nil :: number?,
		_RoundEnd = nil :: number?,
		_PlayerCount = 0,
		_Tier = 0,
		_RoundStrikes = 0,
		_RoundHits = 0,
		_LastHitClock = nil :: number?,
		_TotalStrikes = 0,
		_StrikesByPlayer = {} :: { [string]: number },
		_HitGaps = {} :: { number },
		_RoundSeconds = {} :: { number },
		_TransitionSeconds = {} :: { number },
		_FirstEliminationSeconds = nil :: number?,
		_HighestTier = 0,
	}, PacingLog) :: any
end

function PacingLog.RoundStarted(self: any, playerCount: number)
	local now = os.clock()
	if self._MatchStart == nil then
		self._MatchStart = now
	end
	local roundEnd = self._RoundEnd
	if roundEnd ~= nil then
		table.insert(self._TransitionSeconds, now - roundEnd)
	end

	self._RoundNumber += 1
	self._RoundStart = now
	self._RoundEnd = nil
	self._PlayerCount = playerCount
	self._Tier = 0
	self._RoundStrikes = 0
	self._RoundHits = 0
end

function PacingLog.TierReached(self: any, tier: number)
	self._Tier = tier
	self._HighestTier = math.max(self._HighestTier, tier)
end

function PacingLog.Struck(self: any, striker: Player?)
	self._RoundStrikes += 1
	self._TotalStrikes += 1
	local name = if striker ~= nil then striker.Name else "?"
	self._StrikesByPlayer[name] = (self._StrikesByPlayer[name] or 0) + 1
end

function PacingLog.PanelHit(self: any, victim: Player)
	local now = os.clock()
	local previous = self._LastHitClock
	local gap = if previous ~= nil then now - previous else nil
	if gap ~= nil then
		table.insert(self._HitGaps, gap)
	end
	self._LastHitClock = now
	self._RoundHits += 1

	local roundStart = self._RoundStart
	local sinceStart = if roundStart ~= nil then now - roundStart else 0
	print(
		string.format(
			"[Pacing] %s round=%d hit on=%s at=%.1fs gap=%s tier=%d",
			self._Label,
			self._RoundNumber,
			victim.Name,
			sinceStart,
			if gap ~= nil then string.format("%.1fs", gap) else "-",
			self._Tier
		)
	)
end

function PacingLog.RoundEnded(self: any, outPlayer: Player?)
	local roundStart = self._RoundStart
	if roundStart == nil then
		return
	end

	local now = os.clock()
	local seconds = now - roundStart
	self._RoundEnd = now
	self._MatchEnd = now
	self._RoundStart = nil
	table.insert(self._RoundSeconds, seconds)
	if self._FirstEliminationSeconds == nil and outPlayer ~= nil then
		self._FirstEliminationSeconds = now - self._MatchStart
	end

	print(
		string.format(
			"[Pacing] %s round=%d players=%d seconds=%.1f out=%s hits=%d strikes=%d tier=%d",
			self._Label,
			self._RoundNumber,
			self._PlayerCount,
			seconds,
			if outPlayer ~= nil then outPlayer.Name else "-",
			self._RoundHits,
			self._RoundStrikes,
			self._Tier
		)
	)
end

local function average(values: { number }): string
	if #values == 0 then
		return "-"
	end

	local total = 0
	for _, value in values do
		total += value
	end
	return string.format("%.1fs", total / #values)
end

function PacingLog.Finished(self: any)
	-- A Round still running when the Match ends (a win or a draw) counts too
	if self._RoundStart ~= nil then
		self:RoundEnded(nil)
	end

	local byPlayer = {}
	for name, count in self._StrikesByPlayer do
		table.insert(byPlayer, `{name}={count}`)
	end
	table.sort(byPlayer)

	local matchStart = self._MatchStart
	local matchEnd = self._MatchEnd
	if matchStart == nil or matchEnd == nil then
		return
	end

	local firstOut = self._FirstEliminationSeconds
	print(
		string.format(
			"[Pacing] %s match seconds=%.1f rounds=%d firstOut=%s avgRound=%s avgHitGap=%s "
				.. "avgTransition=%s highestTier=%d strikes=%d (%s)",
			self._Label,
			matchEnd - matchStart,
			self._RoundNumber,
			if firstOut ~= nil then string.format("%.1fs", firstOut) else "-",
			average(self._RoundSeconds),
			average(self._HitGaps),
			average(self._TransitionSeconds),
			self._HighestTier,
			self._TotalStrikes,
			table.concat(byPlayer, " ")
		)
	)
end

return Module
