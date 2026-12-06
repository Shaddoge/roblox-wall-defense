--!strict

--[[
	Builds the graybox Instances of an Arena Layout: a floor, a wall on every
	side (a Wall split into its Panels), and in each Territory a spawn marker
	and invisible barriers on all its edges. The geometry comes from
	ArenaLayout alone, so a Court built from this model (see Court.fromLayout)
	and the Studio preview show the same Arena.

	The model's `Origin` part (its PrimaryPart) sits at the Layout's center on the
	floor's top face, and its axes are the Layout's: Court space is Origin's
	local space, with the Layout's Z as the Vector2's Y.

	The barriers keep characters, a Dash included, inside their Territory by
	physics, with nothing to correct afterwards. The walls themselves neither
	collide nor take raycasts, because the default camera zooms in front of
	any opaque part a raycast hits, and fully transparent barriers never make
	it zoom. The ball has no Instance, so none of these change its course.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

type Layout = ArenaLayout.Layout

export type BuildOptions = {
	-- Panels side by side across each Wall; default 1
	PanelsPerWall: number?,
	-- The color of each Wall and its Territory, by seat; a seat with none takes
	-- seatColor(seat)
	SeatColors: { [number]: Color3 }?,
}

local FLOOR_THICKNESS_STUDS = 2
local BARRIER_THICKNESS_STUDS = 1
-- Taller than any character, whatever the walls' height, since nothing else
-- holds a character in
local BARRIER_HEIGHT_STUDS = 12
-- Neighboring floor slabs overlap, so each sits a hair higher than the last to
-- keep their top faces from flickering against each other
local FLOOR_STACK_STUDS = 0.002
local SPAWN_SIZE = Vector3.new(4, 1, 4)
local FLOOR_COLOR = Color3.fromRGB(153, 158, 166)
local NEUTRAL_WALL_COLOR = Color3.fromRGB(217, 217, 224)
-- Wall colors by seat; the Wall's color is also its Territory's
local SEAT_COLORS = {
	Color3.fromRGB(230, 77, 77),
	Color3.fromRGB(64, 128, 230),
	Color3.fromRGB(242, 191, 51),
	Color3.fromRGB(77, 191, 102),
	Color3.fromRGB(179, 102, 217),
	Color3.fromRGB(242, 140, 51),
	Color3.fromRGB(64, 204, 204),
	Color3.fromRGB(230, 128, 179),
}

local Module = {}

function Module.seatColor(seat: number): Color3
	return SEAT_COLORS[(seat - 1) % #SEAT_COLORS + 1]
end

-- A Court-space point on the floor plane, in the Origin's frame
local function toLocal(point: Vector2, height: number): Vector3
	return Vector3.new(point.X, height, point.Y)
end

local function newPart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

--[[
	A frame whose X axis runs along `along` (a Court-space direction) with its
	middle at `center` and `height` above the floor plane, relative to Origin.
]]
function Module.frameAlong(center: Vector2, height: number, along: Vector2): CFrame
	return CFrame.fromMatrix(toLocal(center, height), Vector3.new(along.X, 0, along.Y), Vector3.yAxis)
end

local function newWallPart(name: string, parent: Instance): Part
	local part = newPart(name, parent)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

local function newInvisiblePart(name: string, parent: Instance): Part
	local part = newPart(name, parent)
	part.Transparency = 1
	part.CastShadow = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

--[[
	A Wall as one part named for its side, or with several Panels a Folder named
	for its side holding Panel1, Panel2, ... in order from the side's Start. The
	first and last Panel take the footprint's corner extensions.
]]
local function buildWall(
	layout: Layout,
	sideIndex: number,
	panelCount: number,
	seatColors: { [number]: Color3 }?,
	parent: Instance,
	origin: CFrame
)
	local config = WallDefenseConfig.Arena
	local thickness = config.WallThicknessStuds
	local side = layout.Sides[sideIndex]
	local footprintCenter, footprintLength = ArenaLayout.wallFootprint(layout, sideIndex, thickness)
	local seat = side.Seat
	local color = NEUTRAL_WALL_COLOR
	if seat ~= nil then
		color = (if seatColors then seatColors[seat] else nil) or Module.seatColor(seat)
	end

	if panelCount == 1 then
		local wall = newWallPart(side.Id, parent)
		wall.Size = Vector3.new(footprintLength, config.WallHeightStuds, thickness)
		wall.Color = color
		wall.CFrame = origin * Module.frameAlong(footprintCenter, config.WallHeightStuds / 2, side.Tangent)
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = side.Id
	folder.Parent = parent
	-- The footprint along the side, measured from its Start
	local footprintMiddle = (footprintCenter + side.Normal * (thickness / 2) - side.Start):Dot(side.Tangent)
	local edges = ArenaLayout.panelEdges(side, panelCount)
	edges[1] = footprintMiddle - footprintLength / 2
	edges[#edges] = footprintMiddle + footprintLength / 2
	for index = 1, panelCount do
		local low = edges[index]
		local high = edges[index + 1]
		local center = side.Start + side.Tangent * ((low + high) / 2) - side.Normal * (thickness / 2)
		local panel = newWallPart(`Panel{index}`, folder)
		panel.Size = Vector3.new(high - low, config.WallHeightStuds, thickness)
		panel.Color = color
		panel.CFrame = origin * Module.frameAlong(center, config.WallHeightStuds / 2, side.Tangent)
	end
end

-- A barrier just outside each Territory edge, so the Territory keeps its full
-- size; each runs past its corners to close them. Edge 1's barrier, along the
-- Wall, stands inside the Wall's thickness.
local function buildBarriers(territory: ArenaLayout.Territory, parent: Instance, origin: CFrame)
	local height = BARRIER_HEIGHT_STUDS
	local corners = territory.Corners
	for index = 1, #corners do
		local from = corners[index]
		local to = corners[index % #corners + 1]
		local along = to - from
		local tangent = along.Unit
		-- Corners run clockwise, so inside is to the right of travel, as ArenaLayout
		local inward = Vector2.new(-tangent.Y, tangent.X)
		local center = (from + to) / 2 - inward * (BARRIER_THICKNESS_STUDS / 2)
		local barrier = newInvisiblePart(`Barrier{index}`, parent)
		barrier.Size = Vector3.new(along.Magnitude + BARRIER_THICKNESS_STUDS * 2, height, BARRIER_THICKNESS_STUDS)
		barrier.CFrame = origin * Module.frameAlong(center, height / 2, tangent)
	end
end

--[[
	Builds the Layout under `parent`, with the Origin at `origin`, and returns the
	Model. The parts are anchored and static; nothing here is a Venue, so no
	other service picks the model up.
]]
function Module.build(layout: Layout, origin: CFrame, parent: Instance, options: BuildOptions?): Model
	local panelCount = if options then options.PanelsPerWall or 1 else 1
	local seatColors = if options then options.SeatColors else nil
	local model = Instance.new("Model")
	model.Name = `Arena{layout.Participants}`
	model:SetAttribute("Participants", layout.Participants)
	model:SetAttribute("Shape", layout.Shape)
	-- A client drawing the Court's feedback reads its Wall parts as soon as it has the model
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local originPart = newPart("Origin", model)
	originPart.Size = Vector3.one
	originPart.Transparency = 1
	originPart.CanCollide = false
	originPart.CanQuery = false
	originPart.CanTouch = false
	originPart.CFrame = origin
	model.PrimaryPart = originPart

	local floor = Instance.new("Folder")
	floor.Name = "Floor"
	floor.Parent = model
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = model
	local territories = Instance.new("Folder")
	territories.Name = "Territories"
	territories.Parent = model

	for index, side in layout.Sides do
		-- A slab from the side to the center. Each is no wider than its side, and
		-- the corners of its far edge are the Layout's own corners, so together
		-- they cover the Arena without reaching past the walls
		local reach = (layout.Center - side.Center):Dot(side.Normal)
		local slab = newPart(`Floor{index}`, floor)
		slab.Size = Vector3.new(side.Length, FLOOR_THICKNESS_STUDS, reach)
		slab.Color = FLOOR_COLOR
		local slabCenter = side.Center + side.Normal * (reach / 2)
		local slabHeight = -FLOOR_THICKNESS_STUDS / 2 + index * FLOOR_STACK_STUDS
		slab.CFrame = origin * Module.frameAlong(slabCenter, slabHeight, side.Tangent)

		buildWall(layout, index, if side.Kind == "Wall" then panelCount else 1, seatColors, walls, origin)
	end

	for _, territory in layout.Territories do
		local folder = Instance.new("Folder")
		folder.Name = territory.Id
		folder:SetAttribute("Seat", territory.Seat)
		folder.Parent = territories

		-- Rotated so the spawn's front (-Z) is the way the Participant faces
		local spawn = newInvisiblePart("Spawn", folder)
		spawn.Size = SPAWN_SIZE
		spawn.CanCollide = false
		local position = toLocal(territory.Spawn, SPAWN_SIZE.Y / 2)
		local facing = Vector3.new(territory.Facing.X, 0, territory.Facing.Y)
		spawn.CFrame = origin * CFrame.lookAt(position, position + facing)

		buildBarriers(territory, folder, origin)
	end

	model.Parent = parent
	return model
end

return Module
