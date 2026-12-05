--!strict

--[[
	The shape of a dash as pure math, so every caller measures it the same way.
	The dash speed starts at PeakSpeed and falls to zero over DurationSeconds,
	as PeakSpeed * (1 - progress) ^ CurveExponent. Everything is a function of
	elapsed time, never of frame count, so the distance does not depend on frame
	rate. Elapsed times outside the dash are clamped to its ends.

	This is only the push along the dash direction. Held move input is blended in
	by the caller with getWalkWeight, so the dash ends at walking speed instead of
	stopping first.
]]

-- The speed asked of one interval may exceed the curve's speed by this factor to
-- make up for a long frame. Tied to the curve, not the peak, so a late catch-up
-- cannot lurch while the dash is meant to be slowing.
local MAX_CATCH_UP_FACTOR = 1.5

-- The tunables the curve needs, the shape of WallDefenseConfig.Dash
export type Rules = {
	DurationSeconds: number,
	PeakSpeed: number,
	CurveExponent: number,
	WalkHandoffStart: number,
}

local Module = {}

local function getProgress(rules: Rules, elapsed: number): number
	return math.clamp(elapsed / rules.DurationSeconds, 0, 1)
end

-- Total distance of a dash that nothing blocks
function Module.getDistance(rules: Rules): number
	return rules.PeakSpeed * rules.DurationSeconds / (rules.CurveExponent + 1)
end

-- Speed along the dash direction, in studs per second
function Module.getSpeedAt(rules: Rules, elapsed: number): number
	return rules.PeakSpeed * (1 - getProgress(rules, elapsed)) ^ rules.CurveExponent
end

-- Distance covered along the dash direction since it began; the integral of getSpeedAt
function Module.getDisplacementAt(rules: Rules, elapsed: number): number
	local remaining = 1 - getProgress(rules, elapsed)
	return Module.getDistance(rules) * (1 - remaining ^ (rules.CurveExponent + 1))
end

--[[
	How much of the player's held move input to add to the dash: 0 until
	WalkHandoffStart, then eased up to 1 at the end so the push never kinks.
]]
function Module.getWalkWeight(rules: Rules, elapsed: number): number
	local progress = getProgress(rules, elapsed)
	if progress <= rules.WalkHandoffStart then
		return 0
	end

	local blend = (progress - rules.WalkHandoffStart) / (1 - rules.WalkHandoffStart)
	return blend * blend * (3 - 2 * blend)
end

--[[
	The dash speed to hold for the next interval, so the distance covered along
	the dash direction lands on getDisplacementAt where the interval ends.
	traveled is the distance the character has really covered so far, which makes
	up for a frame that came early or late and for any lag between a command and
	its effect. The interval is cut off at the end of the dash, so the last
	partial one asks only for what is left.
]]
function Module.getCommandSpeed(rules: Rules, elapsed: number, traveled: number, interval: number): number
	local intervalEnd = math.min(elapsed + interval, rules.DurationSeconds)
	local length = intervalEnd - elapsed
	-- Written as not (>) so a NaN interval asks for nothing
	if not (length > 0) then
		return 0
	end

	local speed = (Module.getDisplacementAt(rules, intervalEnd) - traveled) / length
	return math.clamp(speed, 0, Module.getSpeedAt(rules, elapsed) * MAX_CATCH_UP_FACTOR)
end

return Module
