--!strict

--[[
	What the server sends a client so it can draw a Court's ball (see
	CourtBallService). A Sync gives the Court's geometry and the ball's current
	state, and every later message is one change of the ball's course. Positions
	and velocities are in Court space, as BallSimulation uses. StateTime is
	the server time represented by the Ball state. SentTime is sampled for
	each dispatch. Time aliases SentTime for older clients.

	Every Sync and Event names its Court and the Ball's generation (see
	Court:GetGeneration), which a Strike request sends back so the server can
	refuse a click made for a Ball that has since been replaced. It also names
	the course id (see Court:GetCourseId), so a client knows which course an
	event continues, and the geometry version (see Court:GetGeometryVersion),
	so a client that missed a Panel change can ask for a Sync.
]]

local BallSimulation = require(script.Parent.BallSimulation)
local StrikeAim = require(script.Parent.StrikeAim)
local StrikeTrace = require(script.Parent.StrikeTrace)

-- Correct is the ball's state after the server refused a strike, so a client that
-- predicted it can put the ball back. WallHit is a bounce off an owned wall. Stop is
-- the Court ending the ball for good (a finished Match): unlike a Miss, no strike can
-- save it. WallBroken opens a Goal Area: Side and Panel name the place in the
-- Wall, and the client switches that Panel to a Miss in its own simulation.
export type EventKind =
	"Launch"
	| "Bounce"
	| "WallHit"
	| "Strike"
	| "Miss"
	| "Correct"
	| "Stop"
	| "WallBroken"
	| "Capture"
	| "Resume"

export type Capture = { Id: number, OwnerUserId: number, ExpiresAt: number }

export type Origin = { UserId: number, RequestId: number }
-- The Court, Ball generation and server course a client is drawing, which
-- its Strike requests name
export type Context = { CourtId: number, Generation: number, CourseId: number, CaptureId: number? }
export type StrikeResult = { Kind: "StrikeResult", Origin: Origin, Reason: string }

export type Event = {
	Capture: Capture?,
	PowerStrikeTier: number?,
	Kind: EventKind,
	CourtId: number,
	Generation: number,
	-- A Correct names the current course without starting one
	CourseId: number,
	-- A WallBroken names the version after its change
	GeometryVersion: number,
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
	-- Accepted Strike or rejected Correct.
	Origin: Origin?,
	Reason: string?,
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
	Capture: Capture?,
	Kind: "Sync",
	CourtId: number,
	Generation: number,
	CourseId: number,
	GeometryVersion: number,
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

export type Message = Event | Sync | StrikeResult

return {}
