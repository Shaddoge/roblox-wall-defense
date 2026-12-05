--!strict

--[[
	One Court's ball: the server simulates it in the Court's local space with
	BallSimulation at a fixed step, and relaunches it after a miss. A Court is
	built from a model that follows the contract in docs/world-models.md, is
	created for one Session, and owns only what it creates (its connection and
	its signals). It never destroys the model, and reads no queue, Lobby,
	profile or Rewards state, so the same Court runs under Solo Practice and
	under an Arena Match.

	The ball has no Instance: clients draw it from the events this Court fires
	(see CourtBallService).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Signal = require(ReplicatedStorage.Packages.signal)
local Trove = require(ReplicatedStorage.Packages.trove)

local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local StrikeAim = require(ReplicatedStorage.Shared.StrikeAim)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

local Module = {}
Module.__index = Module

-- A Territory is named for the side of the Court it owns
export type TerritoryId = BallSimulation.Wall

-- A rectangle in Court space, with the same edges as BallSimulation.Bounds
export type Area = {
	MinX: number,
	MaxX: number,
	FarZ: number,
	NearZ: number,
}

type Territory = {
	Area: Area,
	Spawn: BasePart,
	-- The parts of a Panels folder from the smallest coordinate along the side;
	-- nil when the Territory has none and its wall part is the one Panel
	PanelParts: { BasePart }?,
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

export type CourtOptions = {
	-- Default: Wall when the model has the side's Territory, else Reflect (Miss
	-- on the near side of a Solo Court, which has no Territories)
	FarBehavior: BallSimulation.PanelBehavior?,
	NearBehavior: BallSimulation.PanelBehavior?,
	-- Makes each Territory's Panels folder one Panel across the whole side, so a
	-- Wall with Lives and a row of one-hit Panels can share a model
	MergePanels: boolean?,
}

-- The order Territories are handed out in
local TERRITORY_IDS: { TerritoryId } = { "Near", "Far", "Left", "Right" }
-- Which way each side faces away from the Court, in Court space (X, Z)
local OUTWARD_DIRECTIONS: { [TerritoryId]: Vector2 } = {
	Near = Vector2.new(0, 1),
	Far = Vector2.new(0, -1),
	Left = Vector2.new(-1, 0),
	Right = Vector2.new(1, 0),
}
-- Rounding room when checking that one part lies inside another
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
	| "InvalidAim"
	| "Eliminated"

-- A Wall hit (or Goal Area entry) that can still be canceled by a strike clicked before it
type PendingHit = {
	-- On the Court's simulation clock
	Clock: number,
	TerritoryId: TerritoryId,
	-- Which Panel of that side, counting from 1 at the smallest coordinate along it
	Panel: number,
	-- Whoever struck the ball last when it hit, if anyone
	Striker: Player?,
}

-- Where the ball was and which way it went when its course last changed. Between
-- two courses the ball moves in straight lines, so this is all a rewind needs.
type Course = {
	-- On the Court's simulation clock
	Clock: number,
	Position: Vector2,
	-- Zero while the ball is stopped
	Velocity: Vector2,
}

-- Everything a client needs to draw the ball, copied so it cannot change the Court
export type BallSnapshot = {
	Frame: CFrame,
	FloorTop: number,
	Bounds: BallSimulation.Bounds,
	-- Court space; a Velocity of zero means the ball is waiting to relaunch
	Position: Vector2,
	Velocity: Vector2,
}

export type Court = typeof(setmetatable(
	{} :: {
		Model: Model,
		-- Position and velocity, in Court space, of each launch
		BallLaunched: Signal.Signal<Vector2, Vector2>,
		-- Position and new velocity, in Court space, of each accepted strike
		BallStruck: Signal.Signal<Vector2, Vector2>,
		BallEvent: Signal.Signal<BallSimulation.Event>,
		-- Where the ball came to rest because the Court was stopped (see Stop)
		BallStopped: Signal.Signal<Vector2>,
		-- A Wall hit that no strike can cancel any more: the Territory and Panel
		-- hit and the last striker, who is the Wall's owner for a self-hit
		WallHitCommitted: Signal.Signal<TerritoryId, number, Player?>,
		-- A Panel has been broken: that place in the side now has no Wall and its
		-- Goal Area is open. The Territory and the Panel
		WallBroken: Signal.Signal<TerritoryId, number>,
		-- A Territory has been closed (see CloseTerritory)
		TerritoryClosed: Signal.Signal<TerritoryId>,
		-- The ball reached a Goal Area and no strike can save it any more: the
		-- Territory and the broken Panel it came through, and the last striker
		GoalCommitted: Signal.Signal<TerritoryId, number, Player?>,
		_Bounds: BallSimulation.Bounds,
		-- The walls' inner faces as a rectangle: the whole Court
		_Area: Area,
		-- Each side's Panels from the smallest coordinate, matching the Panels in
		-- _Bounds, each with the parts that stand for it (one, unless MergePanels)
		_PanelParts: { [TerritoryId]: { { BasePart } } },
		_PanelBase: { [BasePart]: PanelBase? },
		-- The lowering still running, if any
		_PanelTweens: { [BasePart]: Tween? },
		-- A ball that reached an open Goal Area, until the save window passes
		_PendingGoal: PendingHit?,
		_Frame: CFrame,
		_FloorTop: number,
		_LaunchPosition: Vector2,
		-- Solo Courts only; a Court with Territories spawns from them
		_PlayerSpawn: BasePart?,
		-- Where a Player whose Territory is closed stands; nil if the model has none
		_SpectatorSpawn: BasePart?,
		_Territories: { [TerritoryId]: Territory? },
		_Owners: { [Player]: TerritoryId? },
		_Ball: BallSimulation.State,
		-- Oldest first, covering at least the longest rewind
		_History: { Course },
		_Random: Random,
		_Clock: number,
		_Accumulator: number,
		-- Real time the simulation skipped because a frame was too long to catch up
		_DroppedSeconds: number,
		-- Oldest first
		_PendingHits: { PendingHit },
		_LastStriker: Player?,
		-- Where the last accepted strike was judged; nil before the first strike
		_LastStrikeClock: number?,
		-- When the waiting ball missed, so a strike clicked before then can save it
		_MissClock: number?,
		_RelaunchAt: number?,
		-- The side the pending relaunch goes toward; nil is the default (Near)
		_RelaunchToward: TerritoryId?,
		_Connection: RBXScriptConnection?,
		_IsDestroyed: boolean,
		_Trove: Trove.Trove,
	},
	Module
))

local function getPart(model: Model, name: string): BasePart
	local part = model:FindFirstChild(name)
	if not part or not part:IsA("BasePart") then
		error(`Court "{model.Name}" needs a BasePart named {name}`)
	end
	return part
end

local function containsPoint(area: Area, position: Vector2, marginStuds: number): boolean
	return position.X >= area.MinX - marginStuds
		and position.X <= area.MaxX + marginStuds
		and position.Y >= area.FarZ - marginStuds
		and position.Y <= area.NearZ + marginStuds
end

local function isInside(inner: Area, outer: Area): boolean
	local slack = CONTAINMENT_SLACK_STUDS
	return inner.MinX >= outer.MinX - slack
		and inner.MaxX <= outer.MaxX + slack
		and inner.FarZ >= outer.FarZ - slack
		and inner.NearZ <= outer.NearZ + slack
end

-- Court-space position along the side: X for Far and Near, Z for Left and Right
local function getAlongSide(position: Vector3, id: TerritoryId): number
	return if id == "Far" or id == "Near" then position.X else position.Z
end

-- Court-space range of a part along its side, assuming it is axis-aligned with the Floor
local function getPanelPlacement(part: BasePart, frame: CFrame, id: TerritoryId): (number, number)
	local center = getAlongSide(frame:PointToObjectSpace(part.Position), id)
	local size = getAlongSide(part.Size, id)
	return center - size / 2, center + size / 2
end

-- The parts of the Territory's Panels folder from the smallest coordinate along its side; nil if it has none
local function readPanelParts(model: Model, territoryFolder: Instance, frame: CFrame, id: TerritoryId): { BasePart }?
	local folder = territoryFolder:FindFirstChild("Panels")
	if folder == nil then
		return nil
	end

	local parts: { BasePart } = {}
	for _, child in folder:GetChildren() do
		if not child:IsA("BasePart") then
			error(`Court "{model.Name}" Territory {id} Panels may hold only BaseParts, found {child.Name}`)
		end
		table.insert(parts, child)
	end
	if #parts == 0 then
		error(`Court "{model.Name}" Territory {id} Panels needs at least one BasePart`)
	end

	table.sort(parts, function(a: BasePart, b: BasePart)
		return getAlongSide(frame:PointToObjectSpace(a.Position), id)
			< getAlongSide(frame:PointToObjectSpace(b.Position), id)
	end)
	return parts
end

-- Nil if the model has no Territories folder (a Solo Court)
local function readTerritories(model: Model, frame: CFrame, courtArea: Area): { [TerritoryId]: Territory? }?
	local folder = model:FindFirstChild("Territories")
	if folder == nil then
		return nil
	end

	-- A misspelled side would otherwise be ignored and its wall left neutral
	for _, child in folder:GetChildren() do
		if OUTWARD_DIRECTIONS[child.Name :: TerritoryId] == nil then
			error(`Court "{model.Name}" Territories may hold only children named for a side, found {child.Name}`)
		end
	end

	local territories: { [TerritoryId]: Territory? } = {}
	local count = 0
	for _, id in TERRITORY_IDS do
		local territoryFolder = folder:FindFirstChild(id)
		if territoryFolder == nil then
			continue
		end
		count += 1

		local areaPart = territoryFolder:FindFirstChild("Area")
		local spawn = territoryFolder:FindFirstChild("Spawn")
		if not (areaPart and areaPart:IsA("BasePart") and spawn and spawn:IsA("BasePart")) then
			error(`Court "{model.Name}" Territory {id} needs BaseParts named Area and Spawn`)
		end

		local center = frame:PointToObjectSpace(areaPart.Position)
		local area: Area = {
			MinX = center.X - areaPart.Size.X / 2,
			MaxX = center.X + areaPart.Size.X / 2,
			FarZ = center.Z - areaPart.Size.Z / 2,
			NearZ = center.Z + areaPart.Size.Z / 2,
		}
		if not isInside(area, courtArea) then
			error(`Court "{model.Name}" Territory {id} Area must lie inside the walls`)
		end

		local spawnPosition = frame:PointToObjectSpace(spawn.Position)
		if not containsPoint(area, Vector2.new(spawnPosition.X, spawnPosition.Z), 0) then
			error(`Court "{model.Name}" Territory {id} Spawn must lie inside its Area`)
		end

		territories[id] = {
			Area = area,
			Spawn = spawn,
			PanelParts = readPanelParts(model, territoryFolder, frame, id),
			IsClosed = false,
		}
	end

	if count < 2 then
		error(`Court "{model.Name}" Territories needs at least two children named for a side`)
	end
	return territories
end

--[[
	Reads the contract from the model: Floor sets the Court's frame, each wall
	sets its side of the bounds by its inner face, and the walls must be
	axis-aligned with the Floor. A side with a Territory is a Wall by default;
	one without is a Reflect wall, apart from the near wall of a Court with no
	Territories at all, the solo rally, which is a Miss. The options override
	the far and near sides.

	A Territories folder, if present, holds at least two children named for the
	sides they own (Near, Far, Left, Right), each with an Area part (its extent,
	axis-aligned with the Floor, inside the walls) and a Spawn part (inside the
	Area, whose rotation is the facing). It may also hold a Panels folder of
	BaseParts, axis-aligned with the Floor, that are that side's Panels: they
	must touch and together span the side, and the Panel number is their order
	from the smallest coordinate along it (X for Far and Near, Z for Left and
	Right). Without one, the side's wall part is the Territory's one Panel.
]]
function Module.new(model: Model, options: CourtOptions?): Court
	local floor = getPart(model, "Floor")
	local frame = floor.CFrame
	local ballSpawn = getPart(model, "BallSpawn")

	local function localPosition(part: BasePart): Vector3
		return frame:PointToObjectSpace(part.Position)
	end

	local leftWall = getPart(model, "LeftWall")
	local rightWall = getPart(model, "RightWall")
	local farWall = getPart(model, "FarWall")
	local nearWall = getPart(model, "NearWall")
	local farInner = localPosition(farWall).Z + farWall.Size.Z / 2
	local nearInner = localPosition(nearWall).Z - nearWall.Size.Z / 2
	local leftInner = localPosition(leftWall).X + leftWall.Size.X / 2
	local rightInner = localPosition(rightWall).X - rightWall.Size.X / 2
	local bounds: BallSimulation.Bounds = {
		-- The Panels are filled in below, once the Territories say what each side does
		Far = { Inner = farInner, Back = localPosition(farWall).Z - farWall.Size.Z / 2, Panels = {} },
		Near = { Inner = nearInner, Back = localPosition(nearWall).Z + nearWall.Size.Z / 2, Panels = {} },
		Left = { Inner = leftInner, Back = localPosition(leftWall).X - leftWall.Size.X / 2, Panels = {} },
		Right = { Inner = rightInner, Back = localPosition(rightWall).X + rightWall.Size.X / 2, Panels = {} },
	}
	local courtArea: Area = { MinX = leftInner, MaxX = rightInner, FarZ = farInner, NearZ = nearInner }

	local config = WallDefenseConfig.Ball
	local spawn = localPosition(ballSpawn)
	local launchPosition = Vector2.new(spawn.X, spawn.Z)
	local isInsideX = launchPosition.X >= leftInner + config.Radius and launchPosition.X <= rightInner - config.Radius
	local isInsideZ = launchPosition.Y >= farInner + config.Radius and launchPosition.Y <= nearInner - config.Radius
	if not (isInsideX and isInsideZ) then
		error(`Court "{model.Name}" BallSpawn must lie inside the walls, clear of the ball's radius`)
	end

	local territories = readTerritories(model, frame, courtArea)
	local spectatorSpawn = model:FindFirstChild("SpectatorSpawn")
	if spectatorSpawn ~= nil and not spectatorSpawn:IsA("BasePart") then
		error(`Court "{model.Name}" SpectatorSpawn must be a BasePart`)
	end
	local overrides: { [TerritoryId]: BallSimulation.PanelBehavior? } = {}
	if options then
		overrides.Far = options.FarBehavior
		overrides.Near = options.NearBehavior
	end
	local function getBehavior(id: TerritoryId): BallSimulation.PanelBehavior
		local override = overrides[id]
		if override ~= nil then
			return override
		end
		if territories == nil then
			-- The solo rally: the Player stands at the near wall, which is a Miss
			return if id == "Near" then "Miss" else "Reflect"
		end
		return if territories[id] ~= nil then "Wall" else "Reflect"
	end

	-- A side is one Panel along its whole length unless its Territory has a Panels folder
	local wallParts: { [TerritoryId]: BasePart } =
		{ Far = farWall, Near = nearWall, Left = leftWall, Right = rightWall }
	local panelParts: { [TerritoryId]: { { BasePart } } } = {}
	local function buildPanels(id: TerritoryId): { BallSimulation.Panel }
		local behavior = getBehavior(id)
		local territory = if territories then territories[id] else nil
		local parts = if territory then territory.PanelParts else nil
		if parts == nil then
			panelParts[id] = { { wallParts[id] } }
			if id == "Far" or id == "Near" then
				return BallSimulation.fullWidthPanels(leftInner, rightInner, behavior)
			end
			return BallSimulation.fullWidthPanels(farInner, nearInner, behavior)
		end

		local panels: { BallSimulation.Panel } = {}
		panelParts[id] = {}
		for _, part in parts do
			local min, max = getPanelPlacement(part, frame, id)
			table.insert(panels, { Min = min, Max = max, Behavior = behavior })
			table.insert(panelParts[id], { part })
		end

		if options and options.MergePanels then
			-- The first Panel starts the side and the last ends it
			panels = BallSimulation.fullWidthPanels(panels[1].Min, panels[#panels].Max, behavior)
			panelParts[id] = { parts }
		end
		return panels
	end
	for _, id in TERRITORY_IDS do
		BallSimulation.getSide(bounds, id).Panels = buildPanels(id)
	end
	BallSimulation.validateBounds(bounds, config.Radius)

	local trove = Trove.new()

	local self = setmetatable({
		Model = model,
		BallLaunched = trove:Add(Signal.new() :: Signal.Signal<Vector2, Vector2>),
		BallStruck = trove:Add(Signal.new() :: Signal.Signal<Vector2, Vector2>),
		BallEvent = trove:Add(Signal.new() :: Signal.Signal<BallSimulation.Event>),
		BallStopped = trove:Add(Signal.new() :: Signal.Signal<Vector2>),
		WallHitCommitted = trove:Add(Signal.new() :: Signal.Signal<TerritoryId, number, Player?>),
		WallBroken = trove:Add(Signal.new() :: Signal.Signal<TerritoryId, number>),
		TerritoryClosed = trove:Add(Signal.new() :: Signal.Signal<TerritoryId>),
		GoalCommitted = trove:Add(Signal.new() :: Signal.Signal<TerritoryId, number, Player?>),
		_Bounds = bounds,
		_Area = courtArea,
		_PanelParts = panelParts,
		_PanelBase = {},
		_PanelTweens = {},
		_PendingGoal = nil,
		_Frame = frame,
		_FloorTop = floor.Size.Y / 2,
		_LaunchPosition = launchPosition,
		_PlayerSpawn = if territories then nil else getPart(model, "PlayerSpawn"),
		_SpectatorSpawn = spectatorSpawn,
		_Territories = territories or {},
		_Owners = {},
		-- At rest until Start launches it
		_Ball = { Position = launchPosition, Velocity = Vector2.zero },
		_History = {},
		_Random = Random.new(),
		_Clock = 0,
		_Accumulator = 0,
		_DroppedSeconds = 0,
		_PendingHits = {},
		_LastStriker = nil,
		_LastStrikeClock = nil,
		_MissClock = nil,
		_RelaunchAt = nil,
		_RelaunchToward = nil,
		_Connection = nil,
		_IsDestroyed = false,
		_Trove = trove,
	}, Module)

	return self
end

--[[
	The Territories this Court has, closed ones included, in the order Near,
	Far, Left, Right; empty for a Solo Court.
]]
function Module.GetTerritoryIds(self: Court): { TerritoryId }
	local ids: { TerritoryId } = {}
	for _, id in TERRITORY_IDS do
		if self._Territories[id] ~= nil then
			table.insert(ids, id)
		end
	end
	return ids
end

--[[
	Gives the Territory to the Player. Returns false and changes nothing if the
	Court has no such Territory, it is closed, or another Player owns it. A
	Player owns one Territory, so a second call moves them.
]]
function Module.AssignTerritory(self: Court, player: Player, id: TerritoryId): boolean
	local territory = self._Territories[id]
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
	local territory = self._Territories[id]
	return territory ~= nil and territory.IsClosed
end

--[[
	Whether the Player owns a Territory that has been closed: they are out of
	the Match, may not strike and are no longer held to an Area.
]]
function Module.IsEliminated(self: Court, player: Player): boolean
	local id = self._Owners[player]
	return id ~= nil and self:IsTerritoryClosed(id)
end

-- How many Panels the Territory's side has, 0 for a Territory the Court lacks
function Module.GetPanelCount(self: Court, id: TerritoryId): number
	if self._Territories[id] == nil then
		return 0
	end
	return #self._PanelParts[id]
end

--[[
	How the Player's strikes are limited, or nil for none: in a Court with
	exactly two Territories (a 1v1) a strike must keep part of its speed toward
	the opposing Territory (see StrikeAim and Strike.DuelAimHalfAngleDegrees).
	Closed Territories still count, so a Match that shrank to two Players on a
	larger Court keeps no limit. Nil for a Solo Court, a Player with no
	Territory, and Courts with more Territories. Clients are sent the same rule
	in the Sync.
]]
function Module.GetAimRule(self: Court, player: Player): StrikeAim.AimRule?
	local id = self._Owners[player]
	if id == nil or #self:GetTerritoryIds() ~= 2 then
		return nil
	end

	-- Toward the opposing Territory, which in a 1v1 is across the Court
	return StrikeAim.newRule(-OUTWARD_DIRECTIONS[id], WallDefenseConfig.Strike.DuelAimHalfAngleDegrees)
end

--[[
	Where the Player's character goes: their Territory's Spawn (the model's
	SpectatorSpawn, if it has one, once the Territory is closed), else the Solo
	Court's PlayerSpawn. Errors if a Court with Territories is asked for a
	Player who owns none, since no spawn is theirs.
]]
function Module.GetPlayerSpawn(self: Court, player: Player?): CFrame
	local id = if player then self._Owners[player] else nil
	local territory = if id then self._Territories[id] else nil
	if territory ~= nil then
		local spectatorSpawn = self._SpectatorSpawn
		if territory.IsClosed and spectatorSpawn ~= nil then
			return spectatorSpawn.CFrame
		end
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

function Module.GetBallSnapshot(self: Court): BallSnapshot
	return {
		Frame = self._Frame,
		FloorTop = self._FloorTop,
		Bounds = BallSimulation.copyBounds(self._Bounds),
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

-- Court space is X and Z of the Floor's frame, as BallSimulation uses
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
	return containsPoint(self._Area, self:ToCourtPosition(worldPosition), marginStuds)
end

--[[
	Like ContainsPosition, but a Player who owns a Territory must stay in its
	Area (the midline is the edge between two Areas). Anyone else is held to
	the whole Court. An eliminated Player is held to nothing, since they stand
	outside the Court (see GetPlayerSpawn); their speed is still checked.
]]
function Module.ContainsPositionFor(self: Court, player: Player, worldPosition: Vector3, marginStuds: number): boolean
	if self:IsEliminated(player) then
		return true
	end

	local id = self._Owners[player]
	local territory = if id then self._Territories[id] else nil
	local area = if territory then territory.Area else self._Area
	return containsPoint(area, self:ToCourtPosition(worldPosition), marginStuds)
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
	it starts moving. BallStruck fires with the ball's state now.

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
	trace: StrikeTrace.CourtTrace?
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

	-- Written as not (>=) so a NaN counts as no rewind
	local rewind = if rewindSeconds >= 0 then math.min(rewindSeconds, WallDefenseConfig.Strike.MaxRewindSeconds) else 0
	-- The ball was last simulated at the Clock, up to a step before real time
	local sampleClock = math.min(self._Clock, self._Clock + self._Accumulator - rewind)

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
	local ball, strikeClock = self:_GetBallAt(sampleClock)
	-- The tolerance keeps a hit the client drew at the ring's edge from being
	-- lost to rounding or a few milliseconds of clock error
	local threshold = WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ServerToleranceStuds
	if trace ~= nil then
		trace.UsedRewind = rewind
		trace.SampleClock = sampleClock
		trace.StrikeClock = strikeClock
		trace.Threshold = threshold
		if ball ~= nil then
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
	local strikeSpeed = BallSimulation.strikeSpeed(WallDefenseConfig.Ball)
	if
		direction == nil or not BallSimulation.redirect(ball, direction, strikeSpeed, WallDefenseConfig.Ball.MaxSpeed)
	then
		return "InvalidAim"
	end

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

	local events = BallSimulation.step(ball, self._Clock - strikeClock, self._Bounds, WallDefenseConfig.Ball)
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
	-- Bounces inside the window are already in the ball's state, so clients
	-- are sent only where the ball is now
	self.BallStruck:Fire(ball.Position, ball.Velocity)
	if missEvent ~= nil and not self._IsDestroyed then
		self.BallEvent:Fire(missEvent)
	end
	return "Struck"
end

--[[
	Starts the simulation and launches the first ball, toward the Territory
	given (default Near). Does nothing if the Court is already running or
	destroyed.
]]
function Module.Start(self: Court, launchToward: TerritoryId?)
	if self._IsDestroyed or self._Connection ~= nil then
		return
	end

	self._Connection = self._Trove:Connect(RunService.Heartbeat, function(dt: number)
		self:_OnHeartbeat(dt)
	end)
	self:_Launch(launchToward)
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

	local position = self._Ball.Position
	self._Ball = { Position = position, Velocity = Vector2.zero }
	self._MissClock = nil
	self._RelaunchAt = nil
	self._RelaunchToward = nil
	table.clear(self._PendingHits)
	self._PendingGoal = nil
	self:_Record(self._Clock, position, Vector2.zero)
	self.BallStopped:Fire(position)
end

--[[
	Relaunches the ball from the launch position toward the Territory's side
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

	self._RelaunchToward = launchToward
	self._RelaunchAt = self._Clock + WallDefenseConfig.Ball.RelaunchDelaySeconds
end

--[[
	Breaks a Panel of the Territory's side (counting from 1 at the smallest
	coordinate along it): that place in the side stops reflecting and its Goal
	Area is open, so a ball that reaches it is a Miss, held for
	Strike.GoalSaveSeconds before GoalCommitted, while the other Panels keep
	reflecting. The Panel's parts stop colliding at once, sink to the ground
	over ClassicDefense.WallLowerSeconds, then are hidden (the model belongs to
	the caller, who restores it by using a fresh copy). Does nothing for a
	Territory or Panel the Court does not have, a closed Territory, or a Panel
	that is already broken.
]]
function Module.BreakPanel(self: Court, id: TerritoryId, panel: number)
	local territory = self._Territories[id]
	local parts = self._PanelParts[id][panel]
	if self._IsDestroyed or territory == nil or territory.IsClosed or parts == nil then
		return
	end

	if BallSimulation.getSide(self._Bounds, id).Panels[panel].Behavior == "Miss" then
		return
	end
	BallSimulation.setPanelBehavior(self._Bounds, id, panel, "Miss")

	for _, part in parts do
		-- Taken first, since the base remembers whether the part collided
		self:_GetPanelBase(part)
		-- Off at once, so nobody is blocked by a Panel that is sinking
		part.CanCollide = false
	end
	self.WallBroken:Fire(id, panel)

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
	Closes the Territory: its side becomes a neutral reflecting wall, as for an
	eliminated Player. Every Panel reflects again, broken ones included, and its
	parts stand back up to their full height and collide. Held Wall hits on the
	side are dropped, since a neutral wall costs nobody anything. Fires
	TerritoryClosed. Does nothing for a Territory the Court does not have or
	one already closed. The Territory keeps its owner and its place in the
	Court's list, so a Match that shrinks keeps the same layout.
]]
function Module.CloseTerritory(self: Court, id: TerritoryId)
	local territory = self._Territories[id]
	if self._IsDestroyed or territory == nil or territory.IsClosed then
		return
	end

	territory.IsClosed = true
	local pendingHits = self._PendingHits
	for index = #pendingHits, 1, -1 do
		if pendingHits[index].TerritoryId == id then
			table.remove(pendingHits, index)
		end
	end

	for panel, parts in self._PanelParts[id] do
		BallSimulation.setPanelBehavior(self._Bounds, id, panel, "Reflect")
		for _, part in parts do
			self:_RaisePanel(part)
		end
	end
	self.TerritoryClosed:Fire(id)
end

--[[
	Lowers a Panel to a share of its original height over `seconds`, keeping
	its bottom in place, so a Panel that has taken hits looks lower. The ball's
	rule does not read the part, so only the look and the avatars' collision
	change. The share is measured from the model's own height, so repeated
	calls never compound. Does nothing for a Territory or Panel the Court does
	not have, a closed Territory, or a Panel that is broken.
]]
function Module.SetPanelHeight(self: Court, id: TerritoryId, panel: number, fraction: number, seconds: number)
	local territory = self._Territories[id]
	local parts = self._PanelParts[id][panel]
	if self._IsDestroyed or territory == nil or territory.IsClosed or parts == nil or not parts[1].CanCollide then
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

function Module._Launch(self: Court, launchToward: TerritoryId?)
	local config = WallDefenseConfig.Ball
	local sideways = self._Random:NextNumber(-config.LaunchSpread, config.LaunchSpread)
	-- Default toward the near wall, where a solo Player stands
	local outward = OUTWARD_DIRECTIONS[launchToward or "Near"]
	-- The spread is across the direction of the launch
	local direction = outward + Vector2.new(outward.Y, outward.X) * sideways

	self._Ball = BallSimulation.new(self._LaunchPosition, direction, config.Speed)
	self._MissClock = nil
	self._RelaunchAt = nil
	self._RelaunchToward = nil
	self._PendingGoal = nil
	-- A new ball has no striker, and no strike on it can come before the launch
	self._LastStriker = nil
	self._LastStrikeClock = nil
	self:_Record(self._Clock, self._Ball.Position, self._Ball.Velocity)
	self.BallLaunched:Fire(self._Ball.Position, self._Ball.Velocity)
end

-- Notes a change of the ball's course for rewinding, and forgets what no rewind can reach
function Module._Record(self: Court, clock: number, position: Vector2, velocity: Vector2)
	local history = self._History
	table.insert(history, { Clock = clock, Position = position, Velocity = velocity })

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
	if event.Kind ~= "WallHit" then
		return
	end

	table.insert(
		self._PendingHits,
		{ Clock = clock, TerritoryId = event.Wall, Panel = event.Panel, Striker = self._LastStriker }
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
	A miss ends the rally. At a Territory's side it is a Goal Area entry,
	held for Strike.GoalSaveSeconds (see _CommitHits) and never relaunched, since
	it can only happen once the Wall is gone. Anywhere else the ball relaunches
	after a delay from relaunchFrom.
]]
function Module._OnMiss(self: Court, missClock: number, relaunchFrom: number, event: BallSimulation.Event)
	self._MissClock = missClock
	local wall = event.Wall
	if self._Territories[wall] ~= nil then
		self._PendingGoal = { Clock = missClock, TerritoryId = wall, Panel = event.Panel, Striker = self._LastStriker }
	else
		self._RelaunchAt = relaunchFrom + WallDefenseConfig.Ball.RelaunchDelaySeconds
	end
end

--[[
	The ball as it was at the Court clock time, and the time it is for: later
	than asked if the ball was stopped then (it is taken as it starts moving
	again) or the history does not reach back that far. Nil if it never moved.
]]
function Module._GetBallAt(self: Court, clock: number): (BallSimulation.State?, number)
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
		return nil, clock
	end

	local atClock = math.max(course.Clock, clock)
	local state: BallSimulation.State = { Position = course.Position, Velocity = course.Velocity }
	BallSimulation.step(state, atClock - course.Clock, self._Bounds, WallDefenseConfig.Ball)
	return state, atClock
end

function Module._OnHeartbeat(self: Court, dt: number)
	local stepSeconds = WallDefenseConfig.Simulation.StepSeconds
	local maxCatchUp = WallDefenseConfig.Simulation.MaxCatchUpSeconds
	self._DroppedSeconds += math.max(self._Accumulator + dt - maxCatchUp, 0)
	self._Accumulator = math.min(self._Accumulator + dt, maxCatchUp)

	while self._Accumulator >= stepSeconds and not self._IsDestroyed do
		self._Accumulator -= stepSeconds
		self:_Step(stepSeconds)
	end
end

function Module._Step(self: Court, stepSeconds: number)
	self._Clock += stepSeconds
	self:_CommitHits()
	if self._IsDestroyed then
		return
	end

	local relaunchAt = self._RelaunchAt
	if relaunchAt ~= nil then
		if self._Clock >= relaunchAt then
			self:_Launch(self._RelaunchToward)
		end
		return
	end

	local events = BallSimulation.step(self._Ball, stepSeconds, self._Bounds, WallDefenseConfig.Ball)
	for _, event in events do
		-- A BallEvent listener may destroy the Court
		if self._IsDestroyed then
			return
		end
		self:_Record(self._Clock - stepSeconds + event.Time, event.Position, event.Velocity)
		self:_HoldWallHit(self._Clock - stepSeconds + event.Time, event)
		if event.Kind == "Miss" then
			self:_OnMiss(self._Clock - stepSeconds + event.Time, self._Clock, event)
		end
		self.BallEvent:Fire(event)
	end
end

return Module
