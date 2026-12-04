--!strict

--[[
	How code finds and reaches a Leaderboard board in the world. Shared so the
	client's boards agree.

	A board is any Model with this tag, a LeaderboardStat attribute naming a
	Stat in LeaderboardState, and a BasePart child named Screen. The client
	draws the ranking, with its All-Time and Weekly tabs, on the Screen's Front
	face, whatever the Model looks like.
]]

local Module = {
	Tag = "LeaderboardBoard",
	StatAttribute = "LeaderboardStat",
}

return Module
