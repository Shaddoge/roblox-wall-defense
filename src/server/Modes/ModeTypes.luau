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
	-- The Players the Match started with, in seat order. The rules are built
	-- before anyone joins the Session, and some join late or not at all.
	Players: { Player },
	TokenArea: BasePart?,
	GetTeam: (player: Player) -> number?,
	-- Ends the Match with its Outcome: the winning Team, or nil for a Draw.
	-- ArenaService announces it, adding detail after the winners' names, such
	-- as "(5 points)", and grants the Rewards.
	FinishMatch: (winningTeam: number?, detail: string?) -> (),
	-- Ends the current round, when the mode has rounds
	EndRound: (leftPlayer: Player?) -> (),
	-- Eliminates a Participant, crediting the killer and assists (see
	-- ArenaService.eliminate). False when they are not in the Match.
	Eliminate: (player: Player, killer: Player?, assists: { Player }?) -> boolean,
}

export type ModeRules = {
	-- Each round or Match's active play begins and ends. OnActiveEnd can run
	-- more than once, and without OnActiveStart, so it must be idempotent;
	-- anything that must outlast the Results is cleaned up on Session.Destroyed.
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
	-- Moves the Participant's freshly loaded character to where the mode wants
	-- it. False, or a mode without it, uses the Venue's spawns.
	PlaceCharacter: ((player: Player, character: Model) -> boolean)?,
	-- A round just ended because outPlayer left it, or ended another way (nil),
	-- and the Participants still in the Match are the survivors. The mode
	-- rebuilds whatever the next round needs. It runs again, without a new
	-- intermission, for a Participant who leaves during the intermission. Needs
	-- RoundConfig.ResetCharacters = false: the survivors are placed again, not
	-- respawned.
	OnRoundEnd: ((outPlayer: Player?) -> ())?,
	-- The Mode's SpeedUpSeconds checkpoint number `level` has passed (1 for
	-- the first; each round starts again below it, see OnActiveStart). A mode
	-- with this replaces ArenaService's walk-speed reaction, which would make
	-- Participants' movement differ.
	OnSpeedUp: ((level: number) -> ())?,
}

export type RulesFactory = (context: MatchContext) -> ModeRules

return {}
