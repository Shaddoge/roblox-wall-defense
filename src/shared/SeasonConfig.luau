--!strict

--[[
	The calendar behind weekly Leaderboards and Seasons. Days change at 4:00 AM
	Philippine Time and weeks start on Monday at that hour. A Season is a whole
	number of weeks, and the week and Season are always worked out from the
	clock, so no counter is stored that could drift between servers.
]]

local SECONDS_PER_DAY = 86400
-- 4:00 AM Philippine Time (UTC+8) is 20:00 UTC; shifting by 4 hours moves that
-- boundary to midnight UTC
local DAY_START_OFFSET_SECONDS = 4 * 3600
-- Day 4 is Monday, January 5, 1970
local FIRST_MONDAY_DAY_NUMBER = 4
local DAYS_PER_WEEK = 7

local Module = {
	WeeksPerSeason = 4,
	-- The week number (see getWeekNumber) that Season 1 starts on
	FirstSeasonWeek = 2969,
}

function Module.getDayNumber(): number
	return (os.time() + DAY_START_OFFSET_SECONDS) // SECONDS_PER_DAY
end

function Module.getWeekNumber(): number
	return (Module.getDayNumber() - FIRST_MONDAY_DAY_NUMBER) // DAYS_PER_WEEK
end

-- The os.time at which a week begins, which is when the week before it ends
function Module.getWeekStartTime(week: number): number
	return (FIRST_MONDAY_DAY_NUMBER + week * DAYS_PER_WEEK) * SECONDS_PER_DAY - DAY_START_OFFSET_SECONDS
end

-- Weeks before the first Season count as Season 1
function Module.getSeason(week: number): number
	return math.max(week - Module.FirstSeasonWeek, 0) // Module.WeeksPerSeason + 1
end

return Module
