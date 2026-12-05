--!strict

--[[
	Builds the graybox Instances of an Arena Layout: a floor, a solid wall on
	every side and a spawn marker in each Territory. The geometry comes from
	ArenaLayout alone, so a Court built from this model and the Studio preview
	show the same Arena.

	The model's `Origin` part (its PrimaryPart) sits at the Layout's center on the
	floor's top face, and its axes are the Layout's: Court space is Origin's
	local space, with the Layout's Z as the Vector2's Y.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

type Layout = ArenaLayout.Layout

local FLOOR_THICKNESS_STUDS = 2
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

--[[
	Builds the Layout under `parent`, with the Origin at `origin`, and returns the
	Model. The parts are anchored and static; nothing here is a Venue, so no
	other service picks the model up.
]]
function Module.build(layout: Layout, origin: CFrame, parent: Instance): Model
	local config = WallDefenseConfig.Arena
	local model = Instance.new("Model")
	model.Name = `Arena{layout.Participants}`
	model:SetAttribute("Participants", layout.Participants)
	model:SetAttribute("Shape", layout.Shape)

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

		local footprintCenter, footprintLength = ArenaLayout.wallFootprint(layout, index, config.WallThicknessStuds)
		local wall = newPart(side.Id, walls)
		wall.Size = Vector3.new(footprintLength, config.WallHeightStuds, config.WallThicknessStuds)
		wall.Color = if side.Seat then Module.seatColor(side.Seat) else NEUTRAL_WALL_COLOR
		wall.CFrame = origin * Module.frameAlong(footprintCenter, config.WallHeightStuds / 2, side.Tangent)
	end

	for _, territory in layout.Territories do
		local folder = Instance.new("Folder")
		folder.Name = territory.Id
		folder:SetAttribute("Seat", territory.Seat)
		folder.Parent = territories

		-- Rotated so the spawn's front (-Z) is the way the Participant faces
		local spawn = newPart("Spawn", folder)
		spawn.Size = SPAWN_SIZE
		spawn.Transparency = 1
		spawn.CanCollide = false
		spawn.CanQuery = false
		spawn.CanTouch = false
		local position = toLocal(territory.Spawn, SPAWN_SIZE.Y / 2)
		local facing = Vector3.new(territory.Facing.X, 0, territory.Facing.Y)
		spawn.CFrame = origin * CFrame.lookAt(position, position + facing)
	end

	model.Parent = parent
	return model
end

return Module
