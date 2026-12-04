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

-- Correct is the ball's state after the server refused a strike, so a client that
-- predicted it can put the ball back
export type EventKind = "Launch" | "Bounce" | "Strike" | "Miss" | "Correct"

export type Event = {
	Kind: EventKind,
	Position: Vector2,
	-- After the event; zero for a Miss
	Velocity: Vector2,
	Time: number,
}

export type Sync = {
	Kind: "Sync",
	Frame: CFrame,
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
