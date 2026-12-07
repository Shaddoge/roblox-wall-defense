--!strict

-- Player attributes the server sets and clients only read.
local Module = {
	InFreeBattle = "InFreeBattle",
	AutoRejoin = "AutoRejoin",
	Queued = "Queued",
	LeaveQueue = "LeaveQueue",
	-- Out of the Queue for being idle; shown above the head
	Afk = "Afk",
	-- Team number within the current Arena Match
	Team = "Team",
	-- The Player's color for the Arena Match they are in (a Color3), kept
	-- until the Match's Session ends so the Goal feed can still color an
	-- eliminated Player; their Wall and name in the Match use it too
	MatchColor = "MatchColor",
	-- True while the Player's Session has a Court, so the client binds the
	-- strike and dash controls only then
	InCourt = "InCourt",
	PowerBurstEnergy = "PowerBurstEnergy",
	-- Saved Stats for the player list and profile window; Wins is Solo and
	-- Team Wins combined
	Wins = "Wins",
	SoloWins = "SoloWins",
	TeamWins = "TeamWins",
	WinStreak = "WinStreak",
	Goals = "Goals",
	-- True once the Player's saved data has loaded; until then they can be
	-- queued but not vote or play a Match
	DataLoaded = "DataLoaded",
	-- The equipped Title's id, or nil, for the player list name area
	EquippedTitle = "EquippedTitle",
}

-- Each Cosmetic Slot has its own attribute holding the equipped Cosmetic's
-- id, or nil, so modes can show other Players' Cosmetics
function Module.getEquippedCosmetic(slot: string): string
	return `Equipped{slot}`
end

return Module
