--!strict

-- How queued Players become an Arena Match.

export type DevAutoStart = {
	-- The Arena Mode to play, an Id from ArenaModes
	ModeId: string,
	-- Queued Players needed before the Match starts. Defaults to the mode's
	-- MinPlayers, and 1 lets a single Player test the mode alone.
	MinPlayers: number?,
}

local Module = {
	-- Set this to start the Match as soon as enough Players are queued and the
	-- Venue is free, with no Mode Vote, reservation countdown or cancel. The
	-- Match itself (countdown, rounds, results, rewards) runs as usual. Leave it
	-- nil for the full queue flow. Use it to prototype a mode without the
	-- matchmaking in the way.
	DevAutoStart = nil :: DevAutoStart?,
}

return Module
