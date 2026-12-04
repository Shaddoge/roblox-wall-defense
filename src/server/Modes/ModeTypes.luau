--!strict

--[[
	The boundary between the Match lifecycle (ArenaService) and a mode's rules.
	ArenaService owns phases, timers, teams, placement and results. A mode owns
	what happens inside active play and who wins, and never touches timers,
	phases or the Venue. Each Match builds one set of rules from its mode's
	factory, so a mode keeps its state in that closure and nothing is shared
	between Matches.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaModes = require(ReplicatedStorage.Shared.ArenaModes)
local SessionModule = require(script.Parent.Parent.Session)

export type MatchContext = {
	Session: SessionModule.Session,
	Mode: ArenaModes.ArenaMode,
	TokenArea: BasePart?,
	GetTeam: (player: Player) -> number?,
	-- Ends the Match with its Outcome: the winning Team, or nil for a Draw.
	-- ArenaService announces it, adding detail after the winners' names, such
	-- as "(5 points)", and grants the Rewards.
	FinishMatch: (winningTeam: number?, detail: string?) -> (),
	-- Ends the current round, when the mode has rounds
	EndRound: (leftPlayer: Player?) -> (),
}

export type ModeRules = {
	-- Each round or Match's active play begins and ends
	OnActiveStart: () -> (),
	OnActiveEnd: () -> (),
	-- True when the death eliminates the Participant, who then leaves the Match.
	-- False keeps them in, and they respawn on the Venue.
	OnParticipantDied: (player: Player) -> boolean,
	-- Membership changed, or active play just began (leftPlayer is nil): decide
	-- the Match or the round if the mode's end condition is met
	Evaluate: (leftPlayer: Player?) -> (),
	-- The Match reached its longest length: announce its outcome
	OnTimeout: () -> (),
}

export type RulesFactory = (context: MatchContext) -> ModeRules

return {}
