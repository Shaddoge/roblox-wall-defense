--!strict

--[[
	What the server sends a client so it can draw a Court's ball (see
	CourtBallService). A Sync gives the Court's geometry and the ball's current
	state, and every later message is one change of the ball's course. Positions
	and velocities are in Court space, as BallSimulation uses. Time is
	workspace:GetServerTimeNow() when the server sent the message, so the client
	can move the ball forward by the time the message spent in flight.
]]

local BallSimulation = require(script.Parent.BallSimulation)
local StrikeAim = require(script.Parent.StrikeAim)

-- Correct is the ball's state after the server refused a strike, so a client that
-- predicted it can put the ball back. WallHit is a bounce off an owned wall. Stop is
-- the Court ending the ball for good (a finished Match): unlike a Miss, no strike can
-- save it. WallBroken opens a Goal Area: Wall and Panel name the place in the
-- end, and the client switches that Panel to a Miss in its own simulation.
export type EventKind = "Launch" | "Bounce" | "WallHit" | "Strike" | "Miss" | "Correct" | "Stop" | "WallBroken"

export type Event = {
	Kind: EventKind,
	-- Only for WallBroken
	Wall: BallSimulation.Wall?,
	-- Only for WallBroken: counting from 1 at the smallest X, as BallSimulation.Event
	Panel: number?,
	Position: Vector2,
	-- After the event; zero for a Miss
	Velocity: Vector2,
	Time: number,
}

export type Sync = {
	Kind: "Sync",
	Frame: CFrame,
	-- The Court's model, whose attributes carry Lives and the result (see
	-- CourtAttributes). Nil if it had not replicated when the Sync arrived.
	Model: Model?,
	-- How this Player's strikes are limited in this Court; nil for no limit (see
	-- Court:GetAimRule). A new Court sends a new Sync, so it follows layout changes.
	Aim: StrikeAim.AimRule?,
	-- Of the Floor in Court space, which the ball's height is measured from
	FloorTop: number,
	Bounds: BallSimulation.Bounds,
	Position: Vector2,
	-- Zero while the ball waits to relaunch
	Velocity: Vector2,
	Time: number,
}

export type Message = Event | Sync

return {}
