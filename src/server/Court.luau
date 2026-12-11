--!strict

--[[
	One Court's ball: the server simulates it in the Court's local space with
	BallSimulation at a fixed step, and relaunches it after a miss. A Court is
	built from an Arena Layout's model (see fromLayout) or the authored Solo
	Court (see new), is created for one Session, and owns only what it creates
	(its connection and its signals). It never destroys the model, and reads no
	queue, Lobby, profile or Rewards state, so the same Court runs under Solo
	Practice and under an Arena Match.

	The Court is a convex Polygon of sides (see BallSimulation). A Territory is
	the area behind one Wall side, owned by one Player.

	The ball has no Instance: clients draw it from the events this Court fires
	(see CourtBallService).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Signal = require(ReplicatedStorage.Packages.signal)
local Trove = require(ReplicatedStorage.Packages.trove)

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local BallSpeedTiers = require(ReplicatedStorage.Shared.BallSpeedTiers)
local CourtAttributes = require(ReplicatedStorage.Shared.CourtAttributes)
local CourtBallMessage = require(ReplicatedStorage.Shared.CourtBallMessage)
local StrikeAim = require(ReplicatedStorage.Shared.StrikeAim)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local PowerBurstEnergy = require(script.Parent.PowerBurstEnergy)

local Module = {}
Module.__index = Module

local lastTraceEpoch = 0
local lastCourtId = 0

local function nextTraceEpoch(): number
	lastTraceEpoch += 1
	return lastTraceEpoch
end

-- The Layout's id for the Territory: "Territory1", "Territory2", ...
export type TerritoryId = string

type Territory = {
	Id: TerritoryId,
	-- The index in the Polygon of the Wall it defends
	Side: number,
	-- The Layout's id for that side, which names its parts in the model
	WallId: string,
	-- Court space, clockwise, convex; the first two are the Wall's ends
	Corners: { Vector2 },
	Spawn: BasePart,
	-- Closed by CloseTerritory: the side is a neutral reflecting wall
	IsClosed: boolean,
}

-- A Panel part's look and place before it was first lowered
type PanelBase = {
	Size: Vector3,
	CFrame: CFrame,
	Transparency: number,
	CanCollide: boolean,
}

-- What the two constructors read from their models
type Geometry = {
	Frame: CFrame,
	FloorTop: number,
	Polygon: BallSimulation.Polygon,
	-- Per Wall side, its Panels from the side's Start, each with its parts
	PanelParts: { [number]: { { BasePart } }? },
	-- In seat order
	Territories: { Territory },
	LaunchPosition: Vector2,
	PlayerSpawn: BasePart?,
}

-- Rounding room when checking that the launch position is clear of the walls
local CONTAINMENT_SLACK_STUDS = 0.01
-- A broken Panel sinks to this height before it is hidden; a part cannot have zero size
local MIN_PANEL_HEIGHT_STUDS = 0.05

--[[
	Missed: the ball had already missed at the strike's moment and waits to
	relaunch. Stale: the strike would be judged before another accepted strike
	on the same ball, so it could erase that strike. NotLaunched: no ball is
	moving (before the first launch, or the Court is destroyed). NoHistory: no
	course reaches the strike's moment.
]]
export type StrikeResult =
	"Struck"
	| "OutOfRange"
	| "Missed"
	| "Stale"
	| "NotLaunched"
	| "NoHistory"
	| "ClockDiscontinuity"
	| "InvalidAim"
	| "Eliminated"
	| "Captured"
	| "StaleCapture"
	| "BallHeld"
	| "CaptureBoundary"
	| "NoEnergy"
	| "StaleContext"
	| "Dead"

type CaptureState = {
	Id: number,
	Owner: Player,
	Character: Model,
	-- Server time of the moment the capture was judged at, near its click; a
	-- release clicked before it is refused
	StartedAt: number,
	-- The Court clock the Ball was held at, the earliest a release can start
	HoldClock: number,
	-- Counted from the server's acceptance, so latency never shortens the hold
	ExpiresAt: number,
	IncomingVelocity: Vector2,
	IsOwnerCurrent: () -> boolean,
}

-- A Wall hit (or Goal Area entry) that can still be canceled by a strike clicked before it
type PendingHit = {
	-- On the Court's simulation clock
	Clock: number,
	TerritoryId: TerritoryId,
	-- Which Panel of that side, counting from 1 at the side's Start
	Panel: number,
	-- Whoever struck the ball last when it hit, if anyone
	Striker: Player?,
}

-- Where the ball was and which way it went when its course last changed. Between
-- two courses the ball moves in straight lines, so this is all a rewind needs.
type Course = {
	-- On the Court's simulation clock
	Clock: number,
	-- The Court's course id when it was recorded (see GetCourseId)
	CourseId: number,
	Position: Vector2,
	-- Zero while the ball is stopped
	Velocity: Vector2,
}

-- Everything a client needs to draw the ball, copied so it cannot change the Court
export type BallSnapshot = {
	Capture: CourtBallMessage.Capture?,
	StateTime: number,
	Frame: CFrame,
	FloorTop: number,
	Polygon: BallSimulation.Polygon,
	Territories: { CourtBallMessage.Territory },
	-- Court space; a Velocity of zero means the ball is waiting to relaunch
	Position: Vector2,
	Velocity: Vector2,
}

export type Court = typeof(setmetatable(
	{} :: {
		Model: Model,
		PowerBurstEnergy: PowerBurstEnergy.PowerBurstEnergy?,
		-- Unique on this server, so a request made for a replaced Court is recognized
		Id: number,
		-- Position and velocity, in Court space, of each launch
		BallLaunched: Signal.Signal<Vector2, Vector2, StrikeTrace.StateStamp?, number>,
		-- Position and new velocity, in Court space, of each accepted strike at its own moment
		BallStruck: Signal.Signal<Vector2, Vector2, StrikeTrace.StateStamp?, CourtBallMessage.Origin?, number, number?>,
		CaptureChanged: Signal.Signal<
			string,
			Vector2,
			Vector2,
			StrikeTrace.StateStamp?,
			number,
			CourtBallMessage.Capture?,
			CourtBallMessage.Origin?
		>,
		BallEvent: Signal.Signal<BallSimulation.Event, StrikeTrace.StateStamp?, number>,
		-- Where the ball came to rest because the Court was stopped (see Stop)
		BallStopped: Signal.Signal<Vector2, StrikeTrace.StateStamp?, number>,
		ClockReset: Signal.Signal<>,
		-- A Wall hit that no strike can cancel any more: the Territory and Panel
		-- hit and the last striker, who is the Wall's owner for a self-hit
		WallHitCommitted: Signal.Signal<TerritoryId, number, Player?>,
		-- A Panel has been broken: that place in the side now has no Wall and its
		-- Goal Area is open. The side's index in the Polygon and the Panel
		WallBroken: Signal.Signal<number, number>,
		-- A Territory has been closed (see CloseTerritory)
		TerritoryClosed: Signal.Signal<TerritoryId>,
		-- The ball reached a Goal Area and no strike can save it any more: the
		-- Territory and the broken Panel it came through, and the last striker
		GoalCommitted: Signal.Signal<TerritoryId, number, Player?>,
		_Polygon: BallSimulation.Polygon,
		-- The Polygon's corners: the whole Court
		_Corners: { Vector2 },
		_UseSharedBounds: boolean,
		_PanelParts: { [number]: { { BasePart } }? },
		_PanelBase: { [BasePart]: PanelBase? },
		-- The lowering still running, if any
		_PanelTweens: { [BasePart]: Tween? },
		-- A ball that reached an open Goal Area, until the save window passes
		_PendingGoal: PendingHit?,
		_Frame: CFrame,
		_FloorTop: number,
		_LaunchPosition: Vector2,
		-- The Solo Court only; a Court with Territories spawns from them
		_PlayerSpawn: BasePart?,
		-- In seat order
		_Territories: { Territory },
		_TerritoryById: { [TerritoryId]: Territory? },
		_TerritoryBySide: { [number]: Territory? },
		_Owners: { [Player]: TerritoryId? },
		_Ball: BallSimulation.State,
		-- Oldest first, covering at least the longest rewind
		_History: { Course },
		_Random: Random,
		_Clock: number,
		-- The Ball can still be on the previous tick inside a WallHitCommitted listener.
		_BallClock: number,
		-- Server time corresponding to Court clock zero on the current continuous timeline.
		_ClockOrigin: number,
		_LastClockResetAt: number?,
		_Accumulator: number,
		-- Real time the simulation skipped because a frame was too long to catch up
		_DroppedSeconds: number,
		-- Advances whenever the Ball's timeline is replaced (see _AdvanceGeneration)
		_Generation: number,
		-- The Court clock when the current generation began; no rewind reaches before it
		_GenerationClock: number,
		_TraceEpoch: number,
		-- Advances whenever a Panel's behavior changes (see _ChangeGeometry)
		_GeometryVersion: number,
		-- The Court clock from which the current geometry applies; no rewind reaches before it
		_GeometryClock: number,
		-- Advances with each course the server announces (see GetCourseId)
		_CourseId: number,
		_Capture: CaptureState?,
		_LastCaptureId: number,
		_CaptureBoundaryAt: number?,
		-- Oldest first
		_PendingHits: { PendingHit },
		_LastStriker: Player?,
		-- Where the last accepted strike was judged; nil before the first strike
		_LastStrikeClock: number?,
		-- When the waiting ball missed, so a strike clicked before then can save it
		_MissClock: number?,
		_RelaunchAt: number?,
		-- The Territory the pending relaunch goes toward; nil is the default
		_RelaunchToward: TerritoryId?,
		-- Applies from the next launch or Strike (see SetSpeedTier)
		_SpeedTier: number,
		-- The direction chosen for the pending launch, shown to clients before it
		-- happens; nil when the launch has not been planned (see _ScheduleLaunch)
		_PlannedDirection: Vector2?,
		_Connection: RBXScriptConnection?,
		_IsDestroyed: boolean,
		_Trove: Trove.Trove,
	},
	Module
))

local function getPart(parent: Instance, name: string, modelName: string): BasePart
	local part = parent:FindFirstChild(name)
	if not part or not part:IsA("BasePart") then
		error(`Court "{modelName}" needs a BasePart named {name}`)
	end
	return part
end

--[[
	Whether the point lies inside the convex corners (clockwise, as ArenaLayout
	gives them), widened by marginStuds on every edge.
]]
local function containsPoint(corners: { Vector2 }, point: Vector2, marginStuds: number): boolean
	for index, corner in corners do
		local tangent = (corners[index % #corners + 1] - corner).Unit
		-- Clockwise, so inside is to the right of travel
		local inward = Vector2.new(-tangent.Y, tangent.X)
		-- Written as not (>=) so a NaN position is outside
		if not ((point - corner):Dot(inward) >= -marginStuds) then
			return false
		end
	end
	return true
end

local function getCorners(polygon: BallSimulation.Polygon): { Vector2 }
	local corners = table.create(#polygon)
	for _, segment in polygon do
		table.insert(corners, segment.Start)
	end
	return corners
end

--[[
	A Wall's parts from the Layout model: one part named for the side, or a
	Folder named for it holding Panel1, Panel2, ... (see ArenaBuilder).
]]
local function readWallParts(model: Model, side: ArenaLayout.Side): { BasePart }
	local walls = model:FindFirstChild("Walls")
	local wall = if walls then walls:FindFirstChild(side.Id) else nil
	if wall ~= nil and wall:IsA("BasePart") then
		return { wall }
	end
	if wall == nil or not wall:IsA("Folder") then
		error(`Court "{model.Name}" needs Walls.{side.Id}, a BasePart or a Folder of Panel parts`)
	end

	local parts: { BasePart } = {}
	for index = 1, #wall:GetChildren() do
		table.insert(parts, getPart(wall, `Panel{index}`, model.Name))
	end
	if #parts == 0 then
		error(`Court "{model.Name}" Walls.{side.Id} needs at least one Panel part`)
	end
	return parts
end

local function newCourt(model: Model, geometry: Geometry): Court
	local radius = WallDefenseConfig.Ball.Radius
	BallSimulation.validatePolygon(geometry.Polygon, radius)
	for _, segment in geometry.Polygon do
		local height = (geometry.LaunchPosition - segment.Start):Dot(segment.Normal)
		if height < radius - CONTAINMENT_SLACK_STUDS then
			error(`Court "{model.Name}" must launch the ball inside the walls, clear of its radius`)
		end
	end

	local territoryById: { [TerritoryId]: Territory? } = {}
	local territoryBySide: { [number]: Territory? } = {}
	for _, territory in geometry.Territories do
		territoryById[territory.Id] = territory
		territoryBySide[territory.Side] = territory
	end

	local trove = Trove.new()
	lastCourtId += 1

	return setmetatable({
		Model = model,
		Id = lastCourtId,
		BallLaunched = trove:Add(Signal.new() :: Signal.Signal<Vector2, Vector2, StrikeTrace.StateStamp?, number>),
		BallStruck = trove:Add(
			Signal.new() :: Signal.Signal<Vector2, Vector2, StrikeTrace.StateStamp?, CourtBallMessage.Origin?, number, number?>
		),
		CaptureChanged = trove:Add(
			Signal.new() :: Signal.Signal<
				string,
				Vector2,
				Vector2,
				StrikeTrace.StateStamp?,
				number,
				CourtBallMessage.Capture?,
				CourtBallMessage.Origin?
			>
		),
		BallEvent = trove:Add(Signal.new() :: Signal.Signal<BallSimulation.Event, StrikeTrace.StateStamp?, number>),
		BallStopped = trove:Add(Signal.new() :: Signal.Signal<Vector2, StrikeTrace.StateStamp?, number>),
		ClockReset = trove:Add(Signal.new() :: Signal.Signal<>),
		WallHitCommitted = trove:Add(Signal.new() :: Signal.Signal<TerritoryId, number, Player?>),
		WallBroken = trove:Add(Signal.new() :: Signal.Signal<number, number>),
		TerritoryClosed = trove:Add(Signal.new() :: Signal.Signal<TerritoryId>),
		GoalCommitted = trove:Add(Signal.new() :: Signal.Signal<TerritoryId, number, Player?>),
		_Polygon = geometry.Polygon,
		_Corners = getCorners(geometry.Polygon),
		_UseSharedBounds = false,
		_PanelParts = geometry.PanelParts,
		_PanelBase = {},
		_PanelTweens = {},
		_PendingGoal = nil,
		_Frame = geometry.Frame,
		_FloorTop = geometry.FloorTop,
		_LaunchPosition = geometry.LaunchPosition,
		_PlayerSpawn = geometry.PlayerSpawn,
		_Territories = geometry.Territories,
		_TerritoryById = territoryById,
		_TerritoryBySide = territoryBySide,
		_Owners = {},
		-- At rest until Start launches it
		_Ball = { Position = geometry.LaunchPosition, Velocity = Vector2.zero },
		_History = {},
		_Random = Random.new(),
		_Clock = 0,
		_BallClock = 0,
		_ClockOrigin = workspace:GetServerTimeNow(),
		_LastClockResetAt = nil,
		_Accumulator = 0,
		_DroppedSeconds = 0,
		_Generation = 1,
		_GenerationClock = 0,
		_TraceEpoch = nextTraceEpoch(),
		_GeometryVersion = 0,
		_GeometryClock = 0,
		_CourseId = 0,
		_Capture = nil,
		_LastCaptureId = 0,
		_CaptureBoundaryAt = nil,
		_PendingHits = {},
		_LastStriker = nil,
		_LastStrikeClock = nil,
		_MissClock = nil,
		_RelaunchAt = nil,
		_RelaunchToward = nil,
		_SpeedTier = 0,
		_PlannedDirection = nil,
		_Connection = nil,
		_IsDestroyed = false,
		_Trove = trove,
	}, Module)
end

--[[
	A Court on the authored Solo Court (see docs/world-models.md): Floor sets
	the Court's frame, and each of LeftWall, RightWall, FarWall and NearWall
	sets its side by its inner face and its Depth by its thickness; the walls
	must be axis-aligned with the Floor. The near wall is a Miss and the others
	reflect. The sides run clockwise from the near one (+Z), as an Arena
	Layout's do from seat 1, so the default launch goes toward the Player.
]]
function Module.new(model: Model): Court
	local floor = getPart(model, "Floor", model.Name)
	local frame = floor.CFrame
	local function localPart(name: string): (Vector3, Vector3)
		local part = getPart(model, name, model.Name)
		return frame:PointToObjectSpace(part.Position), part.Size
	end

	local leftPosition, leftSize = localPart("LeftWall")
	local rightPosition, rightSize = localPart("RightWall")
	local farPosition, farSize = localPart("FarWall")
	local nearPosition, nearSize = localPart("NearWall")
	local minX = leftPosition.X + leftSize.X / 2
	local maxX = rightPosition.X - rightSize.X / 2
	local farZ = farPosition.Z + farSize.Z / 2
	local nearZ = nearPosition.Z - nearSize.Z / 2

	local function side(start: Vector2, finish: Vector2, depth: number, behavior: BallSimulation.PanelBehavior)
		local length = (finish - start).Magnitude
		return BallSimulation.newSegment(start, finish, depth, BallSimulation.fullWidthPanels(0, length, behavior))
	end
	local nearRight = Vector2.new(maxX, nearZ)
	local nearLeft = Vector2.new(minX, nearZ)
	local farLeft = Vector2.new(minX, farZ)
	local farRight = Vector2.new(maxX, farZ)
	local polygon: BallSimulation.Polygon = {
		side(nearRight, nearLeft, nearSize.Z, "Miss"),
		side(nearLeft, farLeft, leftSize.X, "Reflect"),
		side(farLeft, farRight, farSize.Z, "Reflect"),
		side(farRight, nearRight, rightSize.X, "Reflect"),
	}

	local ballSpawn = frame:PointToObjectSpace(getPart(model, "BallSpawn", model.Name).Position)
	return newCourt(model, {
		Frame = frame,
		FloorTop = floor.Size.Y / 2,
		Polygon = polygon,
		PanelParts = {},
		Territories = {},
		LaunchPosition = Vector2.new(ballSpawn.X, ballSpawn.Z),
		PlayerSpawn = getPart(model, "PlayerSpawn", model.Name),
	})
end

--[[
	A Court on a model ArenaBuilder built from the same Layout. Court space is
	the Origin part's, whose position is the floor's top at the center, where
	each Round's ball launches. Each Wall is a Wall side whose Panels are its
	parts in order from the side's Start, splitting it at
	ArenaLayout.panelEdges; each neutral wall is one reflecting Panel; every
	side's Depth is Arena.WallThicknessStuds. Each Territory's Spawn part is its
	Player's spawn.
]]
function Module.fromLayout(model: Model, layout: ArenaLayout.Layout): Court
	local origin = getPart(model, "Origin", model.Name)
	local depth = WallDefenseConfig.Arena.WallThicknessStuds

	local polygon: BallSimulation.Polygon = table.create(layout.SideCount)
	local panelParts: { [number]: { { BasePart } }? } = {}
	for index, side in layout.Sides do
		if side.Kind == "Wall" then
			local parts = readWallParts(model, side)
			local edges = ArenaLayout.panelEdges(side, #parts)
			local panels: { BallSimulation.Panel } = {}
			local partsByPanel: { { BasePart } } = {}
			for panel, part in parts do
				table.insert(panels, { Min = edges[panel], Max = edges[panel + 1], Behavior = "Wall" })
				table.insert(partsByPanel, { part })
			end
			panelParts[index] = partsByPanel
			polygon[index] = BallSimulation.newSegment(side.Start, side.End, depth, panels)
		else
			local panels = BallSimulation.fullWidthPanels(0, side.Length, "Reflect")
			polygon[index] = BallSimulation.newSegment(side.Start, side.End, depth, panels)
		end
	end

	local territoriesFolder = model:FindFirstChild("Territories")
	if territoriesFolder == nil then
		error(`Court "{model.Name}" needs a Territories folder`)
	end
	local territories: { Territory } = {}
	for _, territory in layout.Territories do
		local folder = territoriesFolder:FindFirstChild(territory.Id)
		if folder == nil then
			error(`Court "{model.Name}" needs Territories.{territory.Id}`)
		end
		table.insert(territories, {
			Id = territory.Id,
			Side = territory.Side.Index,
			WallId = territory.Side.Id,
			Corners = table.clone(territory.Corners),
			Spawn = getPart(folder, "Spawn", model.Name),
			IsClosed = false,
		})
	end

	return newCourt(model, {
		Frame = origin.CFrame,
		FloorTop = 0,
		Polygon = polygon,
		PanelParts = panelParts,
		Territories = territories,
		LaunchPosition = layout.Center,
		PlayerSpawn = nil,
	})
end

--[[
	The Territories this Court has, closed ones included, in seat order; empty
	for the Solo Court.
]]
function Module.GetTerritoryIds(self: Court): { TerritoryId }
	local ids: { TerritoryId } = {}
	for _, territory in self._Territories do
		table.insert(ids, territory.Id)
	end
	return ids
end

--[[
	Gives the Territory to the Player. Returns false and changes nothing if the
	Court has no such Territory, it is closed, or another Player owns it. A
	Player owns one Territory, so a second call moves them.
]]
function Module.AssignTerritory(self: Court, player: Player, id: TerritoryId): boolean
	local territory = self._TerritoryById[id]
	if territory == nil or territory.IsClosed then
		return false
	end
	for owner, ownedId in self._Owners do
		if ownedId == id and owner ~= player then
			return false
		end
	end

	self._Owners[player] = id
	return true
end

function Module.ReleaseTerritory(self: Court, player: Player)
	self._Owners[player] = nil
end

function Module.GetTerritoryOf(self: Court, player: Player): TerritoryId?
	return self._Owners[player]
end

-- Whether the Territory was closed; false for a Territory the Court lacks
function Module.IsTerritoryClosed(self: Court, id: TerritoryId): boolean
	local territory = self._TerritoryById[id]
	return territory ~= nil and territory.IsClosed
end

--[[
	Whether the Player owns a Territory that has been closed: they are out of
	the Match, may not strike and are no longer held to their Territory.
]]
function Module.IsEliminated(self: Court, player: Player): boolean
	local id = self._Owners[player]
	return id ~= nil and self:IsTerritoryClosed(id)
end

-- How many Panels the Territory's Wall has, 0 for a Territory the Court lacks
function Module.GetPanelCount(self: Court, id: TerritoryId): number
	local territory = self._TerritoryById[id]
	local parts = if territory then self._PanelParts[territory.Side] else nil
	return if parts then #parts else 0
end

--[[
	Sets the Speed Tier, held within the table's Tiers. A Ball in flight keeps
	its speed: the Tier is read at the next launch and the next Strike accepted.
	Clients are told through the model, which replicates to a late joiner too.
]]
function Module.SetSpeedTier(self: Court, tier: number)
	local tiers = WallDefenseConfig.SpeedTiers
	self._SpeedTier = math.clamp(math.floor(tier), 0, BallSpeedTiers.maxTier(tiers))
	self.Model:SetAttribute(CourtAttributes.SpeedTier, self._SpeedTier)
end

function Module.GetSpeeds(self: Court): BallSpeedTiers.Speeds
	return BallSpeedTiers.speeds(WallDefenseConfig.Ball, WallDefenseConfig.SpeedTiers, self._SpeedTier)
end

-- Who struck the ball last on its current course, or nil before any strike
function Module.GetLastStriker(self: Court): Player?
	return self._LastStriker
end

--[[
	How the Player's strikes are limited, or nil for none: in a Court with
	exactly two Territories (a 1v1) a strike must keep part of its speed toward
	the opposing Territory (see StrikeAim and Strike.DuelAimHalfAngleDegrees).
	Nil for the Solo Court, a Player with no Territory, and Courts with more
	Territories. Clients are sent the same rule in the Sync.
]]
function Module.GetAimRule(self: Court, player: Player): StrikeAim.AimRule?
	local id = self._Owners[player]
	local territory = if id then self._TerritoryById[id] else nil
	if territory == nil or #self._Territories ~= 2 then
		return nil
	end

	-- In a 1v1 the opposing Wall faces this one across the Court
	local forward = self._Polygon[territory.Side].Normal
	return StrikeAim.newRule(forward, WallDefenseConfig.Strike.DuelAimHalfAngleDegrees)
end

--[[
	Where the Player's character goes: their Territory's Spawn, closed or not,
	else the Solo Court's PlayerSpawn. Errors if a Court with Territories is
	asked for a Player who owns none, since no spawn is theirs.
]]
function Module.GetPlayerSpawn(self: Court, player: Player?): CFrame
	local id = if player then self._Owners[player] else nil
	local territory = if id then self._TerritoryById[id] else nil
	if territory ~= nil then
		return territory.Spawn.CFrame
	end

	local spawn = self._PlayerSpawn
	if spawn == nil then
		error(`Court "{self.Model.Name}" has Territories, so a spawn needs a Player who owns one`)
	end
	return spawn.CFrame
end

function Module.IsDestroyed(self: Court): boolean
	return self._IsDestroyed
end

function Module.GetTraceStamp(self: Court, stateClock: number?): StrikeTrace.StateStamp?
	if not StrikeTrace.isEnabled() then
		return nil
	end
	local referenceClock = self._Clock + self._Accumulator
	return {
		Epoch = self._TraceEpoch,
		GeometryVersion = self._GeometryVersion,
		StateClock = stateClock or self._BallClock,
		ReferenceClock = referenceClock,
		ReferenceServerTime = self._ClockOrigin + referenceClock,
		DroppedSeconds = self._DroppedSeconds,
	}
end

--[[
	The Ball's generation. A Strike request names the generation it was made
	in, and one made for an earlier generation is refused before it can use
	the cooldown or rewind into the Ball that replaced the one the Player saw.
	It stays the same through Bounces, Strikes and a pending Miss, so a save
	clicked just before a Miss still counts.
]]
function Module.GetGeneration(self: Court): number
	return self._Generation
end

--[[
	Starts a new generation for a state change outside the current Ball's
	timeline: a launch, a Stop, a clock reset, or a test fixture reseeding the
	Ball. Call it before announcing the new state, so the message carries it.
]]
function Module._AdvanceGeneration(self: Court)
	self._Capture = nil
	self._CaptureBoundaryAt = nil
	self._Generation += 1
	self._GenerationClock = self._Clock
	self._CourseId += 1
	self._TraceEpoch = nextTraceEpoch()
end

--[[
	The id of the Ball's current course. It advances on a launch, an accepted
	Strike and a Stop, the changes a client cannot simulate for itself, and
	stays the same through Bounces, WallHits and a Miss. Every message names
	it, so a client can tell which course an event continues.
]]
function Module.GetCourseId(self: Court): number
	return self._CourseId
end

--[[
	Advances whenever a Panel starts or stops reflecting. Every message names
	it, so a client that missed a change can ask for a Sync.
]]
function Module.GetGeometryVersion(self: Court): number
	return self._GeometryVersion
end

--[[
	Call before changing a Panel's behavior. The Ball's next step already uses
	the new geometry, so its state is recorded as a rewind baseline: no rewind
	replays earlier flight against walls that were not there yet.
]]
function Module._ChangeGeometry(self: Court)
	self._GeometryVersion += 1
	self._GeometryClock = self._BallClock
	self:_Record(self._BallClock, self._Ball.Position, self._Ball.Velocity)
end

function Module.GetBallSnapshot(self: Court): BallSnapshot
	local territories: { CourtBallMessage.Territory } = {}
	for _, territory in self._Territories do
		table.insert(territories, {
			Id = territory.Id,
			Side = territory.Side,
			Wall = territory.WallId,
			Corners = table.clone(territory.Corners),
		})
	end

	return {
		Capture = self:GetCapture(),
		StateTime = self._ClockOrigin + self._BallClock,
		Frame = self._Frame,
		FloorTop = self._FloorTop,
		Polygon = BallSimulation.copyPolygon(self._Polygon),
		Territories = territories,
		Position = self._Ball.Position,
		Velocity = self._Ball.Velocity,
	}
end

--[[
	Applies the Court's rules to a Player's character. Call it on every spawn:
	a new character starts with the default Humanoid values. The Court allows
	no jumping, set here on the server so a client cannot opt out.
]]
function Module.PrepareCharacter(_self: Court, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end

	-- R15 reads JumpHeight and R6 reads JumpPower, depending on UseJumpPower
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
end

-- Court space is X and Z of the Court's frame, as BallSimulation uses
function Module.ToCourtPosition(self: Court, worldPosition: Vector3): Vector2
	local position = self._Frame:PointToObjectSpace(worldPosition)
	return Vector2.new(position.X, position.Z)
end

function Module.ToCourtDirection(self: Court, worldDirection: Vector3): Vector2
	local direction = self._Frame:VectorToObjectSpace(worldDirection)
	return Vector2.new(direction.X, direction.Z)
end

-- Whether a world position lies inside the walls' inner faces, widened by
-- marginStuds on every side. Height is not checked.
function Module.ContainsPosition(self: Court, worldPosition: Vector3, marginStuds: number): boolean
	return containsPoint(self._Corners, self:ToCourtPosition(worldPosition), marginStuds)
end

--[[
	Like ContainsPosition, but a Player who owns a Territory must stay in it.
	Anyone else is held to the whole Court. An eliminated Player is held to
	nothing; their speed is still checked.
]]
function Module.ContainsPositionFor(self: Court, player: Player, worldPosition: Vector3, marginStuds: number): boolean
	if self:IsEliminated(player) then
		return true
	end

	local id = self._Owners[player]
	local territory = if id then self._TerritoryById[id] else nil
	local corners = if territory and not self._UseSharedBounds then territory.Corners else self._Corners
	return containsPoint(corners, self:ToCourtPosition(worldPosition), marginStuds)
end

function Module.GetCapture(self: Court): CourtBallMessage.Capture?
	local capture = self._Capture
	return if capture
		then { Id = capture.Id, OwnerUserId = capture.Owner.UserId, ExpiresAt = capture.ExpiresAt }
		else nil
end

-- recordClock is when the new course begins, the Court clock by default
function Module._CaptureBoundary(self: Court, recordClock: number?)
	self._CaptureBoundaryAt = workspace:GetServerTimeNow()
	self._CourseId += 1
	self._BallClock = self._Clock
	table.clear(self._History)
	self:_Record(recordClock or self._Clock, self._Ball.Position, self._Ball.Velocity)
end

--[[
	The Court clock a request clicked rewindSeconds ago is judged at: no more
	than Strike.MaxRewindSeconds back, and never before the current generation
	began or the last Panel change. Also returns the rewind used and the clock
	asked for before those floors. Strikes and captures share it.
]]
function Module._GetSampleClock(self: Court, rewindSeconds: number): (number, number, number)
	-- A NaN fails the test and counts as no rewind
	local rewind = if rewindSeconds >= 0 then math.min(rewindSeconds, WallDefenseConfig.Strike.MaxRewindSeconds) else 0
	-- The ball was last simulated at the Clock, up to a step before real time
	local requestedClock = math.min(self._Clock, self._Clock + self._Accumulator - rewind)
	local sampleClock = math.max(requestedClock, self._GenerationClock, self._GeometryClock)
	return sampleClock, rewind, requestedClock
end

function Module._ResumeCapture(self: Court)
	local capture = self._Capture
	if capture == nil then
		return
	end
	self._Capture = nil
	self._Ball.Velocity = capture.IncomingVelocity
	self:_CaptureBoundary()
	self.CaptureChanged:Fire(
		"Resume",
		self._Ball.Position,
		self._Ball.Velocity,
		self:GetTraceStamp(),
		self._ClockOrigin + self._BallClock
	)
end

function Module._UpdateCapture(self: Court)
	local capture = self._Capture
	if capture == nil then
		return
	end
	local humanoid = capture.Character:FindFirstChildOfClass("Humanoid")
	if
		workspace:GetServerTimeNow() >= capture.ExpiresAt
		or capture.Owner.Character ~= capture.Character
		or humanoid == nil
		or humanoid.Health <= 0
		or not capture.IsOwnerCurrent()
		or self:IsEliminated(capture.Owner)
	then
		self:_ResumeCapture()
	end
end

--[[
	Studio diagnostics only (see StrikeTrace). Fills in where the ball is now
	and where TryCapture judges it, as of the click, so the distance at receipt
	can be compared with the one admission used. Changes nothing. Call before
	TryCapture, which clears the history this reads.
]]
function Module.TraceCaptureSample(
	self: Court,
	trace: StrikeTrace.CourtTrace,
	playerPosition: Vector2,
	rewindSeconds: number
)
	local sampleClock, rewind, requestedClock = self:_GetSampleClock(rewindSeconds)
	local threshold = WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ServerToleranceStuds

	trace.RequestedRewind = rewindSeconds
	trace.UsedRewind = rewind
	trace.Clock = self._Clock
	trace.Accumulator = self._Accumulator
	trace.DroppedSeconds = self._DroppedSeconds
	trace.CurrentPosition = self._Ball.Position
	trace.ReceiptDistance = (self._Ball.Position - playerPosition).Magnitude
	trace.Threshold = threshold
	trace.SampleClock = sampleClock
	trace.CurrentCourseId = self._CourseId
	if sampleClock > requestedClock then
		trace.SampleFloor = if sampleClock == self._GeometryClock then "Geometry" else "Generation"
	end

	local ball, strikeClock, sampledCourseId = self:_GetBallAt(sampleClock)
	if ball ~= nil then
		trace.StrikeClock = strikeClock
		trace.SampledPosition = ball.Position
		trace.SampledVelocity = ball.Velocity
		trace.SampledCourseId = sampledCourseId
		trace.Distance = (ball.Position - playerPosition).Magnitude
	end
end

--[[
	Holds the Ball for the owner if it was within reach of their claimed Court
	position when they clicked, rewindSeconds ago. The capture is judged at
	that moment like a strike (see TryStrike and _GetSampleClock): the Ball is
	held where it was then, and the course and Wall hits after it are
	discarded. Unlike a strike, a capture never saves a miss or goal already
	pending. The hold lasts PowerBurst.HoldSeconds from now, so latency never
	shortens it. Energy is spent only when every check passes.
]]
function Module.TryCapture(
	self: Court,
	owner: Player,
	position: Vector2,
	courseId: number,
	rewindSeconds: number,
	clickTime: number,
	spendEnergy: () -> boolean,
	isOwnerCurrent: () -> boolean,
	origin: CourtBallMessage.Origin?
): StrikeResult
	if self._IsDestroyed or self._Connection == nil then
		return "NotLaunched"
	end
	self:_UpdateCapture()
	if self._Capture ~= nil then
		return "BallHeld"
	end
	if courseId ~= self._CourseId then
		return "StaleContext"
	end
	if self:IsEliminated(owner) then
		return "Eliminated"
	end
	local now = workspace:GetServerTimeNow()
	-- Tested before the age is clamped, as for a strike
	if self._LastClockResetAt and clickTime < self._LastClockResetAt then
		return "ClockDiscontinuity"
	end
	if (now - self._ClockOrigin) - self._Clock > WallDefenseConfig.Simulation.MaxCatchUpSeconds then
		return "ClockDiscontinuity"
	end
	if self._CaptureBoundaryAt ~= nil and clickTime < self._CaptureBoundaryAt then
		return "CaptureBoundary"
	end
	if self._MissClock ~= nil or self._PendingGoal ~= nil then
		return "Missed"
	end
	if self._RelaunchAt ~= nil or self._Ball.Velocity == Vector2.zero then
		return "NotLaunched"
	end
	local character = owner.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil or humanoid.Health <= 0 or not isOwnerCurrent() then
		return "Dead"
	end

	local sampleClock = self:_GetSampleClock(rewindSeconds)
	local lastStrikeClock = self._LastStrikeClock
	if lastStrikeClock ~= nil and sampleClock < lastStrikeClock then
		return "Stale"
	end
	local ball, holdClock = self:_GetBallAt(sampleClock)
	if ball == nil then
		return "NoHistory"
	end
	local reach = WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ServerToleranceStuds
	-- Written as not (<=) so a NaN distance is out of range
	if not ((position - ball.Position).Magnitude <= reach) then
		return "OutOfRange"
	end
	if not spendEnergy() then
		return "NoEnergy"
	end

	-- A Wall hit after the hold belongs to a course that never happened
	local pendingHits = self._PendingHits
	while #pendingHits > 0 and pendingHits[#pendingHits].Clock > holdClock do
		table.remove(pendingHits)
	end
	self._LastCaptureId += 1
	self._Capture = {
		Id = self._LastCaptureId,
		Owner = owner,
		Character = character,
		StartedAt = self._ClockOrigin + holdClock,
		HoldClock = holdClock,
		ExpiresAt = now + WallDefenseConfig.PowerBurst.HoldSeconds,
		IncomingVelocity = ball.Velocity,
		IsOwnerCurrent = isOwnerCurrent,
	}
	self._Ball = { Position = ball.Position, Velocity = Vector2.zero }
	self:_CaptureBoundary(holdClock)
	self.CaptureChanged:Fire(
		"Capture",
		self._Ball.Position,
		Vector2.zero,
		self:GetTraceStamp(holdClock),
		self._ClockOrigin + holdClock,
		self:GetCapture(),
		origin
	)
	return "Captured"
end

--[[
	Launches the held Ball along the aim as a Power Strike. It starts at the
	latest of the click, the moment the Ball was held, the rewind limit and the
	last Panel change, from the held position, and is carried forward to now,
	so the release counts where the Player saw the Ball. A Wall hit or Miss on
	the way is handled as for a Strike. The Tier is the one in force now.
]]
function Module._ReleaseCapture(
	self: Court,
	striker: Player,
	position: Vector2,
	aim: Vector2,
	captureId: number,
	clickTime: number,
	origin: CourtBallMessage.Origin?,
	trace: StrikeTrace.CourtTrace?
): StrikeResult
	self:_UpdateCapture()
	local capture = self._Capture
	if capture == nil or capture.Id ~= captureId or capture.Owner ~= striker or clickTime < capture.StartedAt then
		return "StaleCapture"
	end
	local reach = WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ServerToleranceStuds
	if not ((position - self._Ball.Position).Magnitude <= reach) then
		return "OutOfRange"
	end
	local direction = StrikeAim.resolve(aim, self:GetAimRule(striker))
	local speeds = self:GetSpeeds()
	if direction == nil or not BallSimulation.redirect(self._Ball, direction, speeds.PowerStrike, speeds.Max) then
		return "InvalidAim"
	end
	-- Written as not (<=) so a NaN click counts as no rewind
	local clickClock = clickTime - self._ClockOrigin
	if not (clickClock <= self._Clock) then
		clickClock = self._Clock
	end
	local releaseClock = math.max(
		clickClock,
		capture.HoldClock,
		self._Clock + self._Accumulator - WallDefenseConfig.Strike.MaxRewindSeconds,
		self._GeometryClock
	)
	if trace ~= nil then
		-- The rewind a Strike would have used, so rewindClamped reads the same
		local requested = trace.RequestedRewind or 0
		trace.UsedRewind = if requested >= 0 then math.min(requested, WallDefenseConfig.Strike.MaxRewindSeconds) else 0
		trace.SampleClock = releaseClock
		trace.StrikeClock = releaseClock
	end

	self._Capture = nil
	-- A Strike clicked before the release was sent never saw this course
	self._CaptureBoundaryAt = workspace:GetServerTimeNow()
	self._CourseId += 1
	table.clear(self._History)
	self:_Record(releaseClock, self._Ball.Position, self._Ball.Velocity)
	self._LastStriker = striker
	self._LastStrikeClock = releaseClock

	-- What clients simulate forward from
	local struckPosition = self._Ball.Position
	local struckVelocity = self._Ball.Velocity
	local events = BallSimulation.step(self._Ball, self._Clock - releaseClock, self._Polygon, WallDefenseConfig.Ball)
	local missEvent: BallSimulation.Event? = nil
	for _, event in events do
		self:_Record(releaseClock + event.Time, event.Position, event.Velocity)
		self:_HoldWallHit(releaseClock + event.Time, event)
		if event.Kind == "Miss" then
			missEvent = event
			self:_OnMiss(releaseClock + event.Time, releaseClock + event.Time, event)
		end
	end
	self._BallClock = self._Clock

	self.BallStruck:Fire(
		struckPosition,
		struckVelocity,
		self:GetTraceStamp(releaseClock),
		origin,
		self._ClockOrigin + releaseClock,
		self._SpeedTier
	)
	if missEvent ~= nil and not self._IsDestroyed then
		local contactClock = releaseClock + missEvent.Time
		self.BallEvent:Fire(missEvent, self:GetTraceStamp(contactClock), self._ClockOrigin + contactClock)
	end
	return "Struck"
end

--[[
	Sends the ball along the aim (any length above zero, in Court space) if it
	is in play and within the strike radius of the Player's Court position.
	Anything else returns the reason and leaves the ball unchanged. The caller
	owns who may strike and how often.

	The strike is judged as of rewindSeconds ago (clamped to
	Strike.MaxRewindSeconds), when the Player pressed the button and saw the
	ball where it was then: the range is checked against the ball's position at
	that moment, the ball is redirected from there, and the new course is
	carried forward to now. A ball that was stopped at that moment is struck as
	it starts moving. The rewind never reaches back before the current
	generation began or the last Panel change. BallStruck fires with the
	ball's state just after the strike, at the strike's own moment, on a new
	course id.

	A strike clicked before a miss saves the ball even when it arrives after
	the miss: the relaunch is canceled and clients, already sent the Miss, are
	sent the Strike. Likewise a strike clicked before a Wall hit cancels the
	hit, which is held for Strike.MaxRewindSeconds before WallHitCommitted
	fires. A strike clicked after the hit is an ordinary strike on the
	rebounding ball and leaves the hit standing.

	A strike judged earlier than the last accepted strike is refused as Stale,
	so a Player with more latency cannot erase another's strike. The Player
	becomes the last striker, who is blamed for any Wall hit that follows.

	A trace table, if given, is filled with what the judgment used (Studio
	diagnostics only; see StrikeTrace).
]]
function Module.TryStrike(
	self: Court,
	striker: Player,
	playerPosition: Vector2,
	aim: Vector2,
	rewindSeconds: number,
	trace: StrikeTrace.CourtTrace?,
	origin: CourtBallMessage.Origin?,
	clickTime: number?,
	captureId: number?
): StrikeResult
	if trace ~= nil then
		trace.RequestedRewind = rewindSeconds
		trace.Clock = self._Clock
		trace.Accumulator = self._Accumulator
		trace.DroppedSeconds = self._DroppedSeconds
		trace.CurrentPosition = self._Ball.Position
	end

	if self._IsDestroyed then
		return "NotLaunched"
	end
	if self:IsEliminated(striker) then
		return "Eliminated"
	end
	-- Test the original click before clamping its age. An old click must not
	-- become eligible again just because the rewind window has moved on.
	local now = workspace:GetServerTimeNow()
	if self._LastClockResetAt and (clickTime or now - rewindSeconds) < self._LastClockResetAt then
		return "ClockDiscontinuity"
	end
	-- A remote can also run before the Heartbeat that observes a stall.
	if
		self._Connection
		and (now - self._ClockOrigin) - self._Clock > WallDefenseConfig.Simulation.MaxCatchUpSeconds
	then
		return "ClockDiscontinuity"
	end

	if trace ~= nil and captureId ~= nil then
		-- Read before _UpdateCapture, so a hold past its deadline still reports
		-- how late the request was
		local held = self._Capture
		if held ~= nil then
			trace.HoldAge = now - held.StartedAt
			trace.HoldRemaining = held.ExpiresAt - now
			trace.ClickAfterCapture = (clickTime or now - rewindSeconds) - held.StartedAt
			trace.ReceiptDistance = (self._Ball.Position - playerPosition).Magnitude
		end
	end
	self:_UpdateCapture()
	if captureId ~= nil then
		return self:_ReleaseCapture(
			striker,
			playerPosition,
			aim,
			captureId,
			clickTime or now - rewindSeconds,
			origin,
			trace
		)
	end
	if self._CaptureBoundaryAt ~= nil and (clickTime or now - rewindSeconds) < self._CaptureBoundaryAt then
		return "CaptureBoundary"
	end
	if self._Capture ~= nil then
		return "BallHeld"
	end

	local sampleClock, rewind = self:_GetSampleClock(rewindSeconds)
	if trace ~= nil then
		trace.UsedRewind = rewind
		trace.SampleClock = sampleClock
	end

	local missClock = self._MissClock
	if missClock ~= nil then
		if not (sampleClock < missClock) then
			return "Missed"
		end
	elseif self._Ball.Velocity == Vector2.zero then
		return "NotLaunched"
	end

	local lastStrikeClock = self._LastStrikeClock
	if lastStrikeClock ~= nil and sampleClock < lastStrikeClock then
		return "Stale"
	end
	local ball, strikeClock, sampledCourseId = self:_GetBallAt(sampleClock)
	-- The tolerance keeps a hit the client drew at the ring's edge from being
	-- lost to rounding or a few milliseconds of clock error
	local threshold = WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ServerToleranceStuds
	if trace ~= nil then
		trace.Threshold = threshold
		trace.SampledCourseId = sampledCourseId
		trace.CurrentCourseId = self._CourseId
		if ball ~= nil then
			trace.StrikeClock = strikeClock
			trace.SampledPosition = ball.Position
			trace.SampledVelocity = ball.Velocity
			trace.Distance = (ball.Position - playerPosition).Magnitude
		end
	end
	if ball == nil then
		return "NoHistory"
	end

	-- Written as not (<=) so a NaN distance is out of range
	local distance = (ball.Position - playerPosition).Magnitude
	if not (distance <= threshold) then
		return "OutOfRange"
	end

	-- A 1v1 strike is resolved into the Player's cone before it moves the ball
	local direction = StrikeAim.resolve(aim, self:GetAimRule(striker))
	local speeds = self:GetSpeeds()
	if direction == nil or not BallSimulation.redirect(ball, direction, speeds.Strike, speeds.Max) then
		return "InvalidAim"
	end

	self._CourseId += 1
	-- The history after the strike belongs to a course that never happened
	local history = self._History
	while #history > 0 and history[#history].Clock > strikeClock do
		table.remove(history)
	end
	self:_Record(strikeClock, ball.Position, ball.Velocity)
	-- A saved miss or Wall hit is part of the discarded course
	local pendingHits = self._PendingHits
	while #pendingHits > 0 and pendingHits[#pendingHits].Clock > strikeClock do
		table.remove(pendingHits)
	end
	-- A saved goal entry is part of the discarded course too
	local pendingGoal = self._PendingGoal
	if pendingGoal ~= nil and pendingGoal.Clock > strikeClock then
		self._PendingGoal = nil
	end
	self._MissClock = nil
	self._RelaunchAt = nil
	self._LastStriker = striker
	self._LastStrikeClock = strikeClock

	-- What clients simulate forward from, so a Player's own later click can
	-- be replayed on this course
	local struckPosition = ball.Position
	local struckVelocity = ball.Velocity
	local events = BallSimulation.step(ball, self._Clock - strikeClock, self._Polygon, WallDefenseConfig.Ball)
	local missEvent: BallSimulation.Event? = nil
	for _, event in events do
		self:_Record(strikeClock + event.Time, event.Position, event.Velocity)
		self:_HoldWallHit(strikeClock + event.Time, event)
		if event.Kind == "Miss" then
			missEvent = event
			self:_OnMiss(strikeClock + event.Time, strikeClock + event.Time, event)
		end
	end

	self._Ball = ball
	self._BallClock = self._Clock
	local energy = self.PowerBurstEnergy
	if energy ~= nil then
		energy:AwardNormalStrike(striker)
	end
	-- Clients are sent the ball just after the strike and simulate it forward,
	-- so the bounces inside the window need no message of their own
	self.BallStruck:Fire(
		struckPosition,
		struckVelocity,
		self:GetTraceStamp(strikeClock),
		origin,
		self._ClockOrigin + strikeClock
	)
	if missEvent ~= nil and not self._IsDestroyed then
		local contactClock = strikeClock + missEvent.Time
		self.BallEvent:Fire(missEvent, self:GetTraceStamp(contactClock), self._ClockOrigin + contactClock)
	end
	return "Struck"
end

--[[
	Starts the simulation and launches the first ball after
	Ball.LaunchTelegraphSeconds, toward the Territory given (default the first
	side's, which is seat 1's Wall, or the Solo Court's near wall). Until then
	the ball rests, clients are shown an arrow (see CourtAttributes) and strikes
	are refused as NotLaunched. Does nothing if the Court is already running or
	destroyed.
]]
function Module.Start(self: Court, launchToward: TerritoryId?)
	if self._IsDestroyed or self._Connection ~= nil then
		return
	end

	self._ClockOrigin = workspace:GetServerTimeNow()
	self._Connection = self._Trove:Connect(RunService.Heartbeat, function()
		self:_OnHeartbeat(workspace:GetServerTimeNow())
	end)
	self:_ScheduleLaunch(launchToward, WallDefenseConfig.Ball.LaunchTelegraphSeconds)
end

--[[
	Stops the ball where it is, with no relaunch, and drops the held Wall hits.
	Clients are sent a Stop, which ends their ball for good even while a
	strike of theirs is unanswered, and a late Sync shows it at rest. Strikes are refused as NotLaunched from then on.
]]
function Module.Stop(self: Court)
	if self._IsDestroyed then
		return
	end

	self._Capture = nil
	local position = self._Ball.Position
	self._Ball = { Position = position, Velocity = Vector2.zero }
	self._BallClock = self._Clock
	self._MissClock = nil
	self._RelaunchAt = nil
	self._RelaunchToward = nil
	self:_ClearLaunchPlan()
	table.clear(self._PendingHits)
	self._PendingGoal = nil
	self:_AdvanceGeneration()
	self:_Record(self._Clock, position, Vector2.zero)
	self.BallStopped:Fire(position, self:GetTraceStamp(), self._ClockOrigin + self._BallClock)
end

--[[
	Relaunches the ball from the launch position toward the Territory's Wall
	after Ball.RelaunchDelaySeconds, from now. For a ball that came to rest
	behind a wall that no strike can save any more, such as after a goal in a
	Match that goes on; strikes are refused as Missed until it launches. Does
	nothing if the Court is not running or is destroyed, or if a relaunch is
	already waiting.
]]
function Module.Relaunch(self: Court, launchToward: TerritoryId)
	if self._IsDestroyed or self._Connection == nil or self._RelaunchAt ~= nil then
		return
	end

	self:_ScheduleLaunch(launchToward, WallDefenseConfig.Ball.RelaunchDelaySeconds)
end

--[[
	Breaks a Panel of the Territory's Wall (counting from 1 at the side's
	Start): that place in the side stops reflecting and its Goal Area is open,
	so a ball that reaches it is a Miss, held for Strike.GoalSaveSeconds before
	GoalCommitted, while the other Panels keep reflecting. The Panel's parts
	stop colliding at once, sink to the ground over
	ClassicDefense.WallLowerSeconds, then are hidden (the model belongs to the
	caller, who restores it by building a fresh one). Does nothing for a
	Territory or Panel the Court does not have, a closed Territory, or a Panel
	that is already broken.
]]
function Module.BreakPanel(self: Court, id: TerritoryId, panel: number)
	local territory = self._TerritoryById[id]
	local sideParts = if territory then self._PanelParts[territory.Side] else nil
	local parts = if sideParts then sideParts[panel] else nil
	if self._IsDestroyed or territory == nil or territory.IsClosed or parts == nil then
		return
	end

	if self._Polygon[territory.Side].Panels[panel].Behavior == "Miss" then
		return
	end
	self:_ChangeGeometry()
	BallSimulation.setPanelBehavior(self._Polygon, territory.Side, panel, "Miss")

	for _, part in parts do
		-- Taken first, since the base remembers whether the part collided
		self:_GetPanelBase(part)
		-- Off at once, so nobody is blocked by a Panel that is sinking
		part.CanCollide = false
	end
	self.WallBroken:Fire(territory.Side, panel)

	for _, part in parts do
		local tween = self:_PlayPanelTween(
			part,
			TweenInfo.new(
				WallDefenseConfig.ClassicDefense.WallLowerSeconds,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			),
			self:_GetLoweredGoal(self:_GetPanelBase(part), MIN_PANEL_HEIGHT_STUDS)
		)
		tween.Completed:Connect(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				part.Transparency = 1
			end
		end)
	end
end

--[[
	Closes the Territory: its Wall becomes a neutral reflecting wall, as for an
	eliminated Player. Every Panel reflects again, broken ones included, and its
	parts stand back up to their full height and collide. Held Wall hits on the
	side are dropped, since a neutral wall costs nobody anything. Fires
	TerritoryClosed. Does nothing for a Territory the Court does not have or
	one already closed. The Territory keeps its owner and its place in the
	Court's list.
]]
function Module.CloseTerritory(self: Court, id: TerritoryId)
	local territory = self._TerritoryById[id]
	if self._IsDestroyed or territory == nil or territory.IsClosed then
		return
	end

	territory.IsClosed = true
	self:_ChangeGeometry()
	local pendingHits = self._PendingHits
	for index = #pendingHits, 1, -1 do
		if pendingHits[index].TerritoryId == id then
			table.remove(pendingHits, index)
		end
	end

	local sideParts = self._PanelParts[territory.Side]
	if sideParts ~= nil then
		for panel, parts in sideParts do
			BallSimulation.setPanelBehavior(self._Polygon, territory.Side, panel, "Reflect")
			for _, part in parts do
				self:_RaisePanel(part)
			end
		end
	end
	self.TerritoryClosed:Fire(id)
end

--[[
	Lowers a Panel to a share of its original height over `seconds`, keeping
	its bottom in place, so a Panel that has taken hits looks lower. The ball's
	rule does not read the part, so only the part itself changes. The share is measured from the model's own height, so repeated
	calls never compound. Does nothing for a Territory or Panel the Court does
	not have, a closed Territory, or a Panel that is broken.
]]
function Module.SetPanelHeight(self: Court, id: TerritoryId, panel: number, fraction: number, seconds: number)
	local territory = self._TerritoryById[id]
	local sideParts = if territory then self._PanelParts[territory.Side] else nil
	local parts = if sideParts then sideParts[panel] else nil
	if self._IsDestroyed or territory == nil or territory.IsClosed or parts == nil then
		return
	end
	-- A broken Panel is a Miss to the ball; its parts' collision says nothing,
	-- since a generated Arena's walls never collide
	if self._Polygon[territory.Side].Panels[panel].Behavior == "Miss" then
		return
	end

	for _, part in parts do
		local base = self:_GetPanelBase(part)
		local height = base.Size.Y * math.clamp(fraction, 0, 1)
		self:_PlayPanelTween(
			part,
			TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			self:_GetLoweredGoal(base, height)
		)
	end
end

--[[
	Disconnects the simulation and the signals. Leaves the model alone. Safe to
	call more than once.
]]
function Module.Destroy(self: Court)
	if self._IsDestroyed then
		return
	end

	self._IsDestroyed = true
	self.PowerBurstEnergy = nil
	self._Capture = nil
	for _, tween in self._PanelTweens do
		tween:Cancel()
	end
	table.clear(self._PanelTweens)
	table.clear(self._Owners)
	self._PendingGoal = nil
	table.clear(self._PendingHits)
	self._LastStriker = nil
	self._Trove:Destroy()
end

-- Toward the Territory's Wall (default the first side's), off to one side by a
-- random share up to Ball.LaunchSpread
function Module._PickDirection(self: Court, launchToward: TerritoryId?): Vector2
	local config = WallDefenseConfig.Ball
	local sideways = self._Random:NextNumber(-config.LaunchSpread, config.LaunchSpread)
	local territory = if launchToward then self._TerritoryById[launchToward] else nil
	local outward = -self._Polygon[if territory then territory.Side else 1].Normal
	-- The spread is across the direction of the launch
	return outward + Vector2.new(-outward.Y, outward.X) * sideways
end

--[[
	Holds the ball at rest and launches it after delaySeconds, in a direction
	chosen now so clients can be shown it. Strikes are refused until then.
]]
function Module._ScheduleLaunch(self: Court, launchToward: TerritoryId?, delaySeconds: number)
	self._RelaunchToward = launchToward
	self._RelaunchAt = self._Clock + delaySeconds
	self._PlannedDirection = self:_PickDirection(launchToward)
	self:_PublishLaunchPlan()
end

-- Sets the attributes clients draw the launch arrow from (see CourtAttributes)
function Module._PublishLaunchPlan(self: Court)
	local direction = self._PlannedDirection
	local launchAt = self._RelaunchAt
	if direction == nil or launchAt == nil then
		return
	end

	local model = self.Model
	local from =
		self._Frame:PointToWorldSpace(Vector3.new(self._LaunchPosition.X, self._FloorTop, self._LaunchPosition.Y))
	local worldDirection = self._Frame:VectorToWorldSpace(Vector3.new(direction.X, 0, direction.Y))
	model:SetAttribute(CourtAttributes.LaunchFrom, from)
	model:SetAttribute(CourtAttributes.LaunchDirection, worldDirection.Unit)
	model:SetAttribute(CourtAttributes.LaunchAt, self._ClockOrigin + launchAt)
end

function Module._ClearLaunchPlan(self: Court)
	self._PlannedDirection = nil
	local model = self.Model
	model:SetAttribute(CourtAttributes.LaunchAt, nil)
	model:SetAttribute(CourtAttributes.LaunchFrom, nil)
	model:SetAttribute(CourtAttributes.LaunchDirection, nil)
end

function Module._Launch(self: Court, launchToward: TerritoryId?)
	local direction = self._PlannedDirection or self:_PickDirection(launchToward)
	self:_ClearLaunchPlan()

	self._Ball = BallSimulation.new(self._LaunchPosition, direction, self:GetSpeeds().Launch)
	self._BallClock = self._Clock
	self._MissClock = nil
	self._RelaunchAt = nil
	self._RelaunchToward = nil
	self._PendingGoal = nil
	-- A new ball has no striker, and no strike on it can come before the launch
	self._LastStriker = nil
	self._LastStrikeClock = nil
	self:_AdvanceGeneration()
	self:_Record(self._Clock, self._Ball.Position, self._Ball.Velocity)
	self.BallLaunched:Fire(
		self._Ball.Position,
		self._Ball.Velocity,
		self:GetTraceStamp(),
		self._ClockOrigin + self._BallClock
	)
end

-- Notes a change of the ball's course for rewinding, and forgets what no rewind can reach
function Module._Record(self: Court, clock: number, position: Vector2, velocity: Vector2)
	local history = self._History
	table.insert(history, { Clock = clock, CourseId = self._CourseId, Position = position, Velocity = velocity })

	-- The oldest course stays as the base for a rewind that lands just after the cutoff
	local cutoff = self._Clock - WallDefenseConfig.Strike.MaxRewindSeconds - WallDefenseConfig.Simulation.StepSeconds
	while #history >= 2 and history[2].Clock <= cutoff do
		table.remove(history, 1)
	end
end

-- A part's look and place from before its first lowering, so a later share never compounds
function Module._GetPanelBase(self: Court, part: BasePart): PanelBase
	local base = self._PanelBase[part]
	if base == nil then
		base = {
			Size = part.Size,
			CFrame = part.CFrame,
			Transparency = part.Transparency,
			CanCollide = part.CanCollide,
		}
		self._PanelBase[part] = base
	end
	return base
end

-- Stands a lowered or broken part back up as it was; one never lowered is still standing
function Module._RaisePanel(self: Court, part: BasePart)
	local base = self._PanelBase[part]
	if base == nil then
		return
	end

	part.CanCollide = base.CanCollide
	part.Transparency = base.Transparency
	self:_PlayPanelTween(
		part,
		TweenInfo.new(
			WallDefenseConfig.ClassicDefense.WallLowerSeconds,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		),
		self:_GetLoweredGoal(base, base.Size.Y)
	)
end

-- Tween goal for a part of the given height with its bottom fixed
function Module._GetLoweredGoal(_self: Court, base: PanelBase, height: number): { Size: Vector3, CFrame: CFrame }
	return {
		Size = Vector3.new(base.Size.X, height, base.Size.Z),
		-- The bottom stays put, so the center drops by half the lost height
		CFrame = base.CFrame * CFrame.new(0, (height - base.Size.Y) / 2, 0),
	}
end

-- Plays the tween on the part, replacing a lowering still running on it
function Module._PlayPanelTween(
	self: Court,
	part: BasePart,
	info: TweenInfo,
	goal: { Size: Vector3, CFrame: CFrame }
): Tween
	local previous = self._PanelTweens[part]
	if previous ~= nil then
		previous:Cancel()
	end

	local tween = TweenService:Create(part, info, goal)
	self._PanelTweens[part] = tween
	tween:Play()
	return tween
end

-- Holds a Wall hit back until no strike can reach before it (see _CommitHits)
function Module._HoldWallHit(self: Court, clock: number, event: BallSimulation.Event)
	local territory = self._TerritoryBySide[event.Side]
	if event.Kind ~= "WallHit" or territory == nil then
		return
	end

	table.insert(
		self._PendingHits,
		{ Clock = clock, TerritoryId = territory.Id, Panel = event.Panel, Striker = self._LastStriker }
	)
end

--[[
	Commits each held Wall hit once the Court clock is Strike.MaxRewindSeconds
	past it. A strike judged at the earliest possible moment from then on is
	not before the hit, so none can cancel it.
]]
function Module._CommitHits(self: Court)
	local pendingHits = self._PendingHits
	local delay = WallDefenseConfig.Strike.MaxRewindSeconds
	-- A WallHitCommitted listener may destroy the Court
	while #pendingHits > 0 and pendingHits[1].Clock + delay <= self._Clock and not self._IsDestroyed do
		local hit = table.remove(pendingHits, 1) :: PendingHit
		self.WallHitCommitted:Fire(hit.TerritoryId, hit.Panel, hit.Striker)
	end

	local goal = self._PendingGoal
	local saveSeconds = WallDefenseConfig.Strike.GoalSaveSeconds
	if goal ~= nil and goal.Clock + saveSeconds <= self._Clock and not self._IsDestroyed then
		self._PendingGoal = nil
		self.GoalCommitted:Fire(goal.TerritoryId, goal.Panel, goal.Striker)
	end
end

--[[
	A miss ends the rally. At a Territory's Wall it is a Goal Area entry, held
	for Strike.GoalSaveSeconds (see _CommitHits) and never relaunched, since it
	can only happen once the Wall is gone. Anywhere else the ball relaunches
	after a delay from relaunchFrom.
]]
function Module._OnMiss(self: Court, missClock: number, relaunchFrom: number, event: BallSimulation.Event)
	self._MissClock = missClock
	local territory = self._TerritoryBySide[event.Side]
	if territory ~= nil then
		self._PendingGoal =
			{ Clock = missClock, TerritoryId = territory.Id, Panel = event.Panel, Striker = self._LastStriker }
	else
		self._RelaunchAt = relaunchFrom + WallDefenseConfig.Ball.RelaunchDelaySeconds
	end
end

--[[
	The ball as it was at the Court clock time, and the time it is for: later
	than asked if the ball was stopped then (it is taken as it starts moving
	again) or the history does not reach back that far. Nil if it never moved.
]]
function Module._GetBallAt(self: Court, clock: number): (BallSimulation.State?, number, number?)
	local history = self._History
	local index = 1
	for candidate = #history, 1, -1 do
		if history[candidate].Clock <= clock then
			index = candidate
			break
		end
	end

	local course = history[index]
	if course ~= nil and course.Velocity == Vector2.zero then
		course = history[index + 1]
	end
	if course == nil then
		return nil, clock, nil
	end

	local atClock = math.max(course.Clock, clock)
	local state: BallSimulation.State = { Position = course.Position, Velocity = course.Velocity }
	BallSimulation.step(state, atClock - course.Clock, self._Polygon, WallDefenseConfig.Ball)
	return state, atClock, course.CourseId
end

function Module._OnHeartbeat(self: Court, serverTime: number)
	local stepSeconds = WallDefenseConfig.Simulation.StepSeconds
	local maxCatchUp = WallDefenseConfig.Simulation.MaxCatchUpSeconds
	-- The horizon measured from the last completed tick already includes the
	-- previous fraction of a step. This also excludes time spent waiting to Start.
	local elapsed = (serverTime - self._ClockOrigin) - self._Clock
	local dropped = elapsed - maxCatchUp
	self._Accumulator = math.clamp(elapsed, 0, maxCatchUp)

	while self._Accumulator >= stepSeconds and not self._IsDestroyed do
		self._Accumulator -= stepSeconds
		self:_Step(stepSeconds)
	end
	if dropped > 0 and not self._IsDestroyed then
		self:_ResumeCapture()
		-- Contacts from the retained steps have already left on the old mapping.
		-- The baseline starts a new mapping at the end of the skipped interval.
		self._ClockOrigin = serverTime - (self._Clock + self._Accumulator)
		self._LastClockResetAt = serverTime
		self:_PublishLaunchPlan()
		self._DroppedSeconds += dropped
		table.clear(self._History)
		self:_AdvanceGeneration()
		self:_Record(self._Clock, self._Ball.Position, self._Ball.Velocity)
		if StrikeTrace.isEnabled() then
			StrikeTrace.log(
				"S",
				"clockReset",
				"court",
				self.Model.Name,
				"droppedSeconds",
				dropped,
				"stateTime",
				self._ClockOrigin + self._BallClock
			)
		end
		self.ClockReset:Fire()
	end
end

function Module._Step(self: Court, stepSeconds: number)
	self._Clock += stepSeconds
	self:_CommitHits()
	if self._IsDestroyed then
		return
	end

	self._BallClock = self._Clock
	local wasCaptured = self._Capture ~= nil
	self:_UpdateCapture()
	if wasCaptured then
		return
	end
	local relaunchAt = self._RelaunchAt
	if relaunchAt ~= nil then
		if self._Clock >= relaunchAt then
			self:_Launch(self._RelaunchToward)
		end
		return
	end

	local events = BallSimulation.step(self._Ball, stepSeconds, self._Polygon, WallDefenseConfig.Ball)
	for _, event in events do
		-- A BallEvent listener may destroy the Court
		if self._IsDestroyed then
			return
		end
		local eventClock = self._Clock - stepSeconds + event.Time
		self:_Record(eventClock, event.Position, event.Velocity)
		self:_HoldWallHit(eventClock, event)
		if event.Kind == "Miss" then
			self:_OnMiss(eventClock, self._Clock, event)
		end
		self.BallEvent:Fire(event, self:GetTraceStamp(eventClock), self._ClockOrigin + eventClock)
	end
end

return Module
