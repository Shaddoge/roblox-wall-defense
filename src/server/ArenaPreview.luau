--!strict

--[[
	Studio-only preview of every Arena Layout, built side by side in one folder
	of the Workspace, so each can be inspected without the matching number of
	clients: Walls and neutral walls with their ids, inward normals, Territory
	boundaries, spawns with their facing, and the center. To look, run the
	playtest in Run mode (F8) and fly the camera, or Play and fly up.

	Does nothing outside Studio or when WallDefenseConfig.LayoutPreview.Enabled
	is false. Owns no gameplay: nothing reads these parts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local ArenaBuilder = require(script.Parent.ArenaBuilder)

type Layout = ArenaLayout.Layout

local FOLDER_NAME = "LayoutPreview"
-- High above the other Courts and the Lobby so nothing overlaps; the Layouts
-- stand along +X from here
local ORIGIN = Vector3.new(0, 800, 0)
local GAP_STUDS = 40
local ANNOTATION_HEIGHT_STUDS = 0.1
local NORMAL_LENGTH_STUDS = 6
local NORMAL_THICKNESS_STUDS = 0.4
local SPAWN_MARKER_STUDS = 2
local LABEL_HEIGHT_STUDS = 4

local Module = {}

local function newMarker(name: string, parent: Instance, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Parent = parent
	return part
end

local function addLabel(part: BasePart, text: string, color: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 28)
	gui.AlwaysOnTop = true
	gui.Adornee = part
	gui.Parent = part

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.Parent = gui
end

-- A thin bar between two Court-space points, flat on the floor plane
local function addLine(
	parent: Instance,
	origin: CFrame,
	name: string,
	from: Vector2,
	to: Vector2,
	color: Color3,
	thickness: number,
	transparency: number
)
	local along = to - from
	local bar = newMarker(name, parent, color)
	bar.Size = Vector3.new(along.Magnitude + thickness, thickness / 2, thickness)
	bar.Transparency = transparency
	bar.CFrame = origin * ArenaBuilder.frameAlong((from + to) / 2, ANNOTATION_HEIGHT_STUDS, along.Unit)
end

local function annotate(layout: Layout, model: Model, origin: CFrame)
	local boundary = WallDefenseConfig.Feedback.AreaBoundary
	local notes = Instance.new("Folder")
	notes.Name = "Annotations"
	notes.Parent = model

	local center = newMarker("Center", notes, Color3.new(1, 1, 1))
	center.Shape = Enum.PartType.Cylinder
	center.Size = Vector3.new(0.4, 3, 3)
	center.CFrame = origin * CFrame.new(0, ANNOTATION_HEIGHT_STUDS, 0) * CFrame.Angles(0, 0, math.pi / 2)
	addLabel(
		center,
		`{layout.Participants} Participants, {layout.Shape}, {layout.SideCount} sides`,
		Color3.new(1, 1, 1)
	)

	for _, side in layout.Sides do
		-- Label above the wall, and an arrow from the wall into the Arena
		local anchor = newMarker(`{side.Id}Label`, notes, Color3.new(1, 1, 1))
		anchor.Transparency = 1
		anchor.Size = Vector3.one
		local labelHeight = WallDefenseConfig.Arena.WallHeightStuds + LABEL_HEIGHT_STUDS
		anchor.CFrame = origin * CFrame.new(side.Center.X, labelHeight, side.Center.Y)
		addLabel(anchor, side.Id, Color3.new(1, 1, 1))

		local arrowEnd = side.Center + side.Normal * NORMAL_LENGTH_STUDS
		addLine(notes, origin, `{side.Id}Normal`, side.Center, arrowEnd, Color3.new(1, 1, 1), NORMAL_THICKNESS_STUDS, 0)
	end

	for _, territory in layout.Territories do
		local color = ArenaBuilder.seatColor(territory.Seat)
		local corners = territory.Corners
		for index, corner in corners do
			local nextCorner = corners[index % #corners + 1]
			addLine(
				notes,
				origin,
				`{territory.Id}Edge{index}`,
				corner,
				nextCorner,
				color,
				boundary.ThicknessStuds,
				boundary.Transparency
			)
		end

		local marker = newMarker(`{territory.Id}Spawn`, notes, color)
		marker.Size = Vector3.new(SPAWN_MARKER_STUDS, 0.4, SPAWN_MARKER_STUDS)
		marker.CFrame = origin * CFrame.new(territory.Spawn.X, ANNOTATION_HEIGHT_STUDS, territory.Spawn.Y)
		addLabel(marker, `Seat {territory.Seat}`, color)
		-- A line from the spawn along the way the Participant faces
		local faceEnd = territory.Spawn + territory.Facing * NORMAL_LENGTH_STUDS
		addLine(notes, origin, `{territory.Id}Facing`, territory.Spawn, faceEnd, color, NORMAL_THICKNESS_STUDS, 0)
	end
end

function Module.init() end

function Module.start()
	if not (RunService:IsStudio() and WallDefenseConfig.LayoutPreview.Enabled) then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = workspace

	local cursor = ORIGIN.X
	for _, layoutConfig in WallDefenseConfig.Arena.Layouts do
		local layout = ArenaLayout.generate(layoutConfig)
		-- Lined up by each Layout's widest extent along X, plus a gap
		local halfWidth = WallDefenseConfig.Arena.WallThicknessStuds
		for _, side in layout.Sides do
			halfWidth = math.max(halfWidth, math.abs(side.Start.X) + WallDefenseConfig.Arena.WallThicknessStuds)
		end
		local origin = CFrame.new(cursor + halfWidth, ORIGIN.Y, ORIGIN.Z)
		local model = ArenaBuilder.build(layout, origin, folder)
		annotate(layout, model, origin)
		cursor += halfWidth * 2 + GAP_STUDS
	end
end

return Module
