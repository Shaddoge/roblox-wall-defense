--!strict

-- The shape of the matchmaking and Match state the server replicates to every
-- client through Replica. Shared so both sides agree on the token and keys.

local Module = {
	Token = "MatchmakingState",
}

export type Data = {
	-- Matchmaking: the Mode Vote and the start of an Arena Match
	Phase: string?,
	PhaseEndsAt: number?,
	ChosenMode: string?,
	-- Keyed by Arena Mode Id
	Votes: { [string]: number },
	Locked: { [string]: boolean },

	-- The running Arena Match; all nil between Matches
	MatchPhase: string?,
	MatchPhaseEndsAt: number?,
	MatchResult: string?,
	Round: number?,
	-- Rich text: a Player's name may be in their Match color
	RoundResult: string?,
	SpeedLevel: number?,
	SpeedUpAt: number?,
}

export type Key =
	"Phase"
	| "PhaseEndsAt"
	| "ChosenMode"
	| "Votes"
	| "Locked"
	| "MatchPhase"
	| "MatchPhaseEndsAt"
	| "MatchResult"
	| "Round"
	| "RoundResult"
	| "SpeedLevel"
	| "SpeedUpAt"

return Module
