--!strict

-- The Arena Modes players can vote for. Shared so the client can draw the
-- vote panel from the same list the server validates against.

-- LastStanding: deaths eliminate, and the Match ends when one Team is left.
-- Score: deaths respawn on the Venue, and the most Points wins at the timeout.
export type EndCondition = "LastStanding" | "Score"

-- Optional rounds, for modes where an elimination gives everyone a breather.
-- Each elimination ends the round: the survivors are reset on fresh characters
-- and held in place for the intermission, then the next round starts. The mode
-- decides when eliminations happen. The Match ends when one Team is left, and
-- MatchSeconds caps it, so the match and round timers are independent.
export type RoundConfig = {
	-- A round that runs this long ends as a draw and the survivors reset. Leave
	-- it out for rounds that only end by elimination.
	RoundSeconds: number?,
	IntermissionSeconds: number,
	-- Seconds after the round ends before its survivors are reset (and a mode
	-- rebuilds its Arena), counted within the intermission, which it caps. For
	-- effects that need the old Arena standing. Defaults to 0.
	ResetDelaySeconds: number?,
	-- False keeps each survivor's living character through the intermission and
	-- places it again through the mode's PlaceCharacter, instead of respawning
	-- it. Defaults to true.
	ResetCharacters: boolean?,
}

export type ArenaMode = {
	Id: string,
	DisplayName: string,
	MinPlayers: number,
	MaxPlayers: number,
	-- Players per Team; 1 means everyone plays alone (free-for-all)
	TeamSize: number,
	EndCondition: EndCondition,
	-- The rules factory ArenaService builds the Match from, for a mode whose
	-- rules add to its end condition's; leave it out to use EndCondition
	RulesId: string?,
	-- Longest the whole Match can run before it ends in a timeout
	MatchSeconds: number,
	-- Seconds into active play at which the mode speeds up, in ascending order
	SpeedUpSeconds: { number },
	-- False eliminates a Participant without defeating their character: they
	-- leave the Match and are moved to the Lobby alive. Defaults to true.
	EliminationKillsCharacter: boolean?,
	-- Rounds need an elimination condition to end them, so they require LastStanding
	Rounds: RoundConfig?,
}

local modes: { ArenaMode } = {
	{
		Id = "Solo",
		DisplayName = "Solo",
		MinPlayers = 2,
		MaxPlayers = 8,
		TeamSize = 1,
		EndCondition = "LastStanding",
		MatchSeconds = 300,
		SpeedUpSeconds = { 20, 40 },
		Rounds = { IntermissionSeconds = 5 },
	},
	{
		Id = "Duos",
		DisplayName = "Duos",
		MinPlayers = 4,
		MaxPlayers = 8,
		TeamSize = 2,
		EndCondition = "LastStanding",
		MatchSeconds = 300,
		SpeedUpSeconds = { 20, 40 },
		Rounds = { IntermissionSeconds = 5 },
	},
}

for _, mode in modes do
	if mode.Rounds ~= nil and mode.EndCondition ~= "LastStanding" then
		error(`Arena Mode "{mode.Id}" has Rounds, which need the LastStanding end condition`)
	end
end

local Module = {
	Modes = modes,
}

function Module.get(id: string): ArenaMode?
	for _, mode in modes do
		if mode.Id == id then
			return mode
		end
	end
	return nil
end

--[[
	The fewest queued Players any mode needs, which is when a vote can open.
]]
function Module.getSmallestMinPlayers(): number
	local smallest = math.huge
	for _, mode in modes do
		smallest = math.min(smallest, mode.MinPlayers)
	end
	return smallest
end

return Module
