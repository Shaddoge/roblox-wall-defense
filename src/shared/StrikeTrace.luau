--!strict

--[[
	Studio-only diagnostics for strike synchronization. When enabled, the
	server and the client each print one line per strike event, prefixed
	"[StrikeTrace]", as key=value pairs. Join input, decision and published
	state on player and request. Click time is evidence for timing only.

	Enabled by Diagnostics.StrikeTrace in WallDefenseConfig, or during a
	playtest by setting the StrikeTrace attribute on Workspace to true from the
	server (it replicates). Never outside Studio.
]]

local RunService = game:GetService("RunService")

local WallDefenseConfig = require(script.Parent.WallDefenseConfig)

-- Bounds the Output even if something sends far more requests than a Player can
local MAX_LINES_PER_SECOND = 20
local SUMMARY_EVERY = 20
local MAX_REQUEST_ID = 2 ^ 31 - 1

export type Side = "S" | "C"

export type Origin = {
	UserId: number,
	RequestId: number,
}

-- Copied alongside the state when it is produced. These clocks are for
-- observation only. The client still uses the message's send time for play.
export type StateStamp = {
	Epoch: number,
	GeometryVersion: number,
	StateClock: number,
	ReferenceClock: number,
	ReferenceServerTime: number,
	DroppedSeconds: number,
}

-- What Court:TryStrike knew when it judged a strike, filled in only when traced
export type CourtTrace = {
	RequestedRewind: number?,
	UsedRewind: number?,
	Clock: number?,
	Accumulator: number?,
	DroppedSeconds: number?,
	-- The Court clock asked for, and the one the strike was judged at; a later
	-- StrikeClock means the history did not reach back or the ball was stopped
	SampleClock: number?,
	StrikeClock: number?,
	SampledPosition: Vector2?,
	SampledVelocity: Vector2?,
	CurrentPosition: Vector2?,
	Distance: number?,
	Threshold: number?,
}

local Module = {}

local isStudio = RunService:IsStudio()
local windowStart = 0
local linesInWindow = 0
local droppedLines = 0
local counts: { [string]: number } = {}
local countedTotal = 0

local function format(value: unknown): string
	if typeof(value) == "number" then
		return string.format("%.3f", value)
	elseif typeof(value) == "Vector2" then
		return string.format("%.2f,%.2f", value.X, value.Y)
	elseif value == nil then
		return "-"
	end
	return tostring(value)
end

function Module.isEnabled(): boolean
	return isStudio and (WallDefenseConfig.Diagnostics.StrikeTrace or workspace:GetAttribute("StrikeTrace") == true)
end

function Module.nextRequestId(previous: number): number
	return previous % MAX_REQUEST_ID + 1
end

function Module.getRequestId(value: unknown): number?
	if typeof(value) == "number" and value >= 1 and value <= MAX_REQUEST_ID and value == math.floor(value) then
		return value
	end
	return nil
end

--[[
	Prints one line: the side, the kind of record, then alternating keys and
	values. Values may be nil. Call only after isEnabled, so a disabled trace
	builds no arguments.
]]
function Module.log(side: Side, kind: string, ...: any)
	local now = os.clock()
	if now - windowStart >= 1 then
		windowStart = now
		linesInWindow = 0
	end
	if linesInWindow >= MAX_LINES_PER_SECOND then
		droppedLines += 1
		return
	end
	linesInWindow += 1

	local parts = { "[StrikeTrace]", side, kind }
	local count = select("#", ...)
	for index = 1, count, 2 do
		local key = select(index, ...)
		local value = if index + 1 <= count then select(index + 1, ...) else nil
		table.insert(parts, `{key}={format(value)}`)
	end
	if droppedLines > 0 then
		table.insert(parts, `dropped={droppedLines}`)
		droppedLines = 0
	end
	print(table.concat(parts, " "))
end

-- Counts a decision's reason, and prints the totals every few decisions
function Module.count(side: Side, reason: string)
	counts[reason] = (counts[reason] or 0) + 1
	countedTotal += 1
	if countedTotal % SUMMARY_EVERY ~= 0 then
		return
	end

	local parts = {}
	for name, total in counts do
		table.insert(parts, `{name}={total}`)
	end
	table.sort(parts)
	print(`[StrikeTrace] {side} summary total={countedTotal} {table.concat(parts, " ")}`)
end

return Module
