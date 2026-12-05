--!strict

--[[
	What shows the Player where to strike: a flat outline of a circle on the
	Court floor under them, as wide as the strike range, and an arrow just
	outside its edge that points at the ball. Both change color while the ball is inside the range,
	and the ring flashes when a strike is requested. Display only: the server
	decides every strike (see Court:TryStrike).
]]

local IDLE_COLOR = Color3.fromRGB(120, 200, 255)
local IN_RANGE_COLOR = Color3.fromRGB(255, 230, 120)
local FLASH_COLOR = Color3.new(1, 1, 1)
local IDLE_TRANSPARENCY = 0.5
local IN_RANGE_TRANSPARENCY = 0.15
local FLASH_TRANSPARENCY = 0
-- Apart from the ring's colors so the arrow stays visible on top of the ring
local ARROW_IDLE_COLOR = Color3.new(1, 1, 1)
local ARROW_IN_RANGE_COLOR = Color3.fromRGB(255, 120, 40)
local ARROW_IDLE_TRANSPARENCY = 0.25
local ARROW_IN_RANGE_TRANSPARENCY = 0
local FLASH_SECONDS = 0.15
local THICKNESS = 0.1
-- Width of the ring's line, measured inward from the strike range
local RING_WIDTH_STUDS = 1.0
local RING_CANVAS_PIXELS = 512
-- Above the floor so the ring never z-fights with it
local FLOOR_OFFSET = 0.05
-- The glyph fills well under half of its Part
local ARROW_SIZE_STUDS = 7
local ARROW_CANVAS_PIXELS = 100
-- How far past the ring's line the arrow's center sits
local ARROW_OUTSIDE_STUDS = 2

local Module = {}
Module.__index = Module

export type StrikeRangeIndicator = typeof(setmetatable(
	{} :: {
		_Ring: Part,
		_RingStroke: UIStroke,
		_Arrow: Part,
		_ArrowLabel: TextLabel,
		_Radius: number,
		_FlashUntil: number,
	},
	Module
))

local function createFloorPart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Parent = parent
	return part
end

-- The arrow is a glyph on a see-through Part lying flat, so it needs no asset
local function createArrow(parent: Instance): (Part, TextLabel)
	local part = createFloorPart("BallArrow", parent)
	part.Size = Vector3.new(ARROW_SIZE_STUDS, THICKNESS, ARROW_SIZE_STUDS)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	-- Scaled text stops growing at 100 pixels, so a larger canvas leaves a speck
	gui.CanvasSize = Vector2.new(ARROW_CANVAS_PIXELS, ARROW_CANVAS_PIXELS)
	gui.Parent = part

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "▲"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = ARROW_IDLE_COLOR
	label.TextTransparency = 1
	label.Parent = gui
	return part, label
end

-- The ring is the outline of a round frame on a see-through Part lying flat,
-- so the middle stays empty
local function createRing(parent: Instance, radius: number): (Part, UIStroke)
	local part = createFloorPart("StrikeRange", parent)
	part.Size = Vector3.new(radius * 2, THICKNESS, radius * 2)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.CanvasSize = Vector2.new(RING_CANVAS_PIXELS, RING_CANVAS_PIXELS)
	gui.Parent = part

	local strokePixels = RING_WIDTH_STUDS / (radius * 2) * RING_CANVAS_PIXELS
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	-- Held in by the line's width so its outer edge lies on the strike range
	frame.Size = UDim2.new(1, -strokePixels * 2, 1, -strokePixels * 2)
	frame.BackgroundTransparency = 1
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = strokePixels
	stroke.Parent = frame
	return part, stroke
end

-- The Parts are the caller's to destroy, by destroying their parent
function Module.new(parent: Instance, radius: number): StrikeRangeIndicator
	local ring, ringStroke = createRing(parent, radius)
	local arrow, arrowLabel = createArrow(parent)

	return setmetatable({
		_Ring = ring,
		_RingStroke = ringStroke,
		_Arrow = arrow,
		_ArrowLabel = arrowLabel,
		_Radius = radius,
		_FlashUntil = 0,
	}, Module)
end

function Module.Flash(self: StrikeRangeIndicator)
	self._FlashUntil = os.clock() + FLASH_SECONDS
end

--[[
	Moves the indicator to the floor point under the Player, as a CFrame in the
	Court's orientation, or hides it for nil (no living character).
	ballDirection is the Court-space direction from the Player to the ball, a
	unit vector, or nil to hide the arrow (no ball in play).
]]
function Module.Update(
	self: StrikeRangeIndicator,
	floorCFrame: CFrame?,
	ballDirection: Vector2?,
	isBallInRange: boolean
)
	local ringStroke = self._RingStroke
	if floorCFrame == nil then
		ringStroke.Transparency = 1
		self._ArrowLabel.TextTransparency = 1
		return
	end

	self._Ring.CFrame = floorCFrame * CFrame.new(0, FLOOR_OFFSET + THICKNESS / 2, 0)

	if os.clock() < self._FlashUntil then
		ringStroke.Color = FLASH_COLOR
		ringStroke.Transparency = FLASH_TRANSPARENCY
	elseif isBallInRange then
		ringStroke.Color = IN_RANGE_COLOR
		ringStroke.Transparency = IN_RANGE_TRANSPARENCY
	else
		ringStroke.Color = IDLE_COLOR
		ringStroke.Transparency = IDLE_TRANSPARENCY
	end

	local label = self._ArrowLabel
	if ballDirection == nil then
		label.TextTransparency = 1
		return
	end

	local direction = Vector3.new(ballDirection.X, 0, ballDirection.Y)
	local position = direction * (self._Radius + ARROW_OUTSIDE_STUDS) + Vector3.new(0, FLOOR_OFFSET + THICKNESS, 0)
	-- A glyph's top edge faces the Part's -X on its Top face, so the Part is
	-- turned a quarter to put that edge where the ball is
	self._Arrow.CFrame = floorCFrame
		* CFrame.lookAt(position, position + direction)
		* CFrame.Angles(0, math.rad(-90), 0)
	label.TextColor3 = if isBallInRange then ARROW_IN_RANGE_COLOR else ARROW_IDLE_COLOR
	label.TextTransparency = if isBallInRange then ARROW_IN_RANGE_TRANSPARENCY else ARROW_IDLE_TRANSPARENCY
end

return Module
