--!strict

--[[
	The ranked Stats, the periods a board shows, and the shape of the rankings
	the server replicates to every client through Replica. Shared so both
	sides agree on the token, the keys and how many rows a board shows.

	Boards rank Players across all servers. Clients read only these rows, so
	where the server gets them from never reaches a board.
]]

export type Stat = "SoloWins" | "TeamWins" | "WinStreak" | "Goals"

export type Period = "AllTime" | "Weekly"

export type StatInfo = {
	Id: Stat,
	DisplayName: string,
	-- What the weekly Title for this Stat is called, such as "Champion" in
	-- "S1 Champion #1"; a placeholder for each game to rename
	TitleName: string,
}

export type PeriodInfo = {
	Id: Period,
	DisplayName: string,
}

export type Row = {
	UserId: number,
	Name: string,
	Value: number,
}

-- Rows by Module.getKey(stat, period), best first
export type Data = { [string]: { Row } }

-- In display order
local STATS: { StatInfo } = {
	{ Id = "SoloWins", DisplayName = "Solo Wins", TitleName = "Champion" },
	{ Id = "TeamWins", DisplayName = "Team Wins", TitleName = "Team Champion" },
	{ Id = "WinStreak", DisplayName = "Win Streak", TitleName = "Streak Master" },
	{ Id = "Goals", DisplayName = "Goals", TitleName = "Breaker" },
}

-- The first is what a board shows until the Player clicks the other tab
local PERIODS: { PeriodInfo } = {
	{ Id = "AllTime", DisplayName = "All-Time" },
	{ Id = "Weekly", DisplayName = "Weekly" },
}

local Module = {
	Token = "LeaderboardState",
	Stats = STATS,
	Periods = PERIODS,
	-- Rows the server keeps per board; the board scrolls through them
	MaxRows = 50,
	-- Rows in view at once. The half row under the last whole one shows the
	-- list goes on
	VisibleRows = 10.5,
	-- Seconds between the server's checks for new rankings
	RefreshSeconds = 5,
}

function Module.getKey(stat: Stat, period: Period): string
	return `{stat}.{period}`
end

function Module.isStat(id: unknown): boolean
	for _, stat in STATS do
		if stat.Id == id then
			return true
		end
	end
	return false
end

return Module
