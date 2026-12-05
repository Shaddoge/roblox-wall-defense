--!strict

--[[
	What the server sends a client so it can draw a Court's ball (see
	CourtBallService). A Sync gives the Court's geometry and the ball's current
	state, and every later message is one change of the ball's course. Positions
	and velocities are in Court space, as BallSimulation uses. StateTime is
	the server time represented by the Ball state. SentTime is sampled for
	each dispatch. Time aliases SentTime for the existing client extrapolator.
]]

local BallSimulation = require(script.Parent.BallSimulation)
local StrikeAim = require(script.Parent.StrikeAim)
local StrikeTrace = require(script.Parent.StrikeTrace)

-- Correct is the ball's state after the server refused a strike, so a client that
-- predicted it can put the ball back. WallHit is a bounce off an owned wall. Stop is
-- the Court ending the ball for good (a finished Match): unlike a Miss, no strike can
-- save it. WallBroken opens a Goal Area: Side and Panel name the place in the
-- Wall, and the client switches that Panel to a Miss in its own simulation.
export type EventKind = "Launch" | "Bounce" | "WallHit" | "Strike" | "Miss" | "Correct" | "Stop" | "WallBroken"

export type Event = {
	Kind: EventKind,
	-- Only for WallHit and WallBroken: the side's index in the Sync's Polygon
	Side: number?,
	-- Only for WallHit and WallBroken: counting from 1 at the side's Start
	Panel: number?,
	Position: Vector2,
	-- After the event; zero for a Miss
	Velocity: Vector2,
	-- Absent on WallBroken, which changes only geometry.
	StateTime: number?,
	SentTime: number,
	Time: number,
	-- Studio diagnostics. Origin is present only for a correlated Strike or Correct.
	Origin: StrikeTrace.Origin?,
	TraceStamp: StrikeTrace.StateStamp?,
}

-- A Territory as the client draws it; its owner is a model attribute (see CourtAttributes)
export type Territory = {
	Id: string,
	-- The index in the Polygon of the Wall it defends
	Side: number,
	-- The name, under the model's Walls folder, of that Wall's part or of the
	-- Folder of its Panel parts (see ArenaBuilder)
	Wall: string,
	-- Court space, clockwise; the first two are the Wall's ends
	Corners: { Vector2 },
}

export type Sync = {
	Kind: "Sync",
	Frame: CFrame,
	-- The Court's model, whose attributes carry the owners and the result (see
	-- CourtAttributes). Nil if it had not replicated when the Sync arrived.
	Model: Model?,
	-- How this Player's strikes are limited in this Court; nil for no limit (see
	-- Court:GetAimRule). A new Court sends a new Sync, so it follows layout changes.
	Aim: StrikeAim.AimRule?,
	-- Of the floor in Court space, which the ball's height is measured from
	FloorTop: number,
	-- With the Panels broken so far
	Polygon: BallSimulation.Polygon,
	-- In seat order; empty for the Solo Court
	Territories: { Territory },
	Position: Vector2,
	-- Zero while the ball waits to relaunch
	Velocity: Vector2,
	StateTime: number,
	SentTime: number,
	Time: number,
	TraceStamp: StrikeTrace.StateStamp?,
}

export type Message = Event | Sync

return {}
