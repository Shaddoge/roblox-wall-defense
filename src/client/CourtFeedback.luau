--!strict

--[[
	What a Court's participant sees of Classic Defense and Breakthrough besides
	the Panels themselves (whose height shows their hits left, see
	Court:SetPanelHeight): the owner's name above each owned Wall, a marker on
	each Panel that flashes when the ball hits it, one Danger Zone strip behind
	each Wall that lights up once any of its Panels breaks, the outline of each
	Territory on the floor, an arrow on the floor showing where the ball will
	launch while it rests before a launch, and a banner telling a Player who
	scored on them.
	The strip and outline take the color of their Wall, so a Territory reads as
	one color. It reads the Court model's attributes (see CourtAttributes) and
	decides nothing. A Court with no Territories (Solo Practice) shows nothing,
	and one that syncs late draws the current state, since the attributes
	replicate with the model and the Polygon it is given already holds the
	broken Panels.

	One per view of a Court; Destroy removes everything it made.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Trove = require(ReplicatedStorage.Packages.trove)

local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local CourtAttributes = require(ReplicatedStorage.Shared.CourtAttributes)
local CourtBallMessage = require(ReplicatedStorage.Shared.CourtBallMessage)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

type PanelView = {
	-- The part whose face the marker covers, if the model has it
	Part: BasePart?,
	Marker: Part,
	IsBroken: boolean,
	-- The fade of the marker still running, if any
	FlashTween: Tween?,
}

type WallView = {
	Name: TextLabel,
	-- The one Danger Zone strip behind the whole Wall
	Zone: Part,
	ZoneTween: Tween?,
	-- From the side's Start, matching the Panels of the Polygon
	Panels: { PanelView },
}

local Module = {}
Module.__index = Module

export type CourtFeedback = typeof(setmetatable(
	{} :: {
		_Model: Model,
		_Frame: CFrame,
		_FloorTop: number,
		_Polygon: BallSimulation.Polygon,
		_Territories: { CourtBallMessage.Territory },
		_Parent: Instance,
		-- Keyed by the Wall's side index; made once its owner is known
		_Walls: { [number]: WallView? },
		-- The launch arrow; parented only while a launch is pending
		_ArrowShaft: Part,
		_ArrowHead: Part,
		_BannerGui: ScreenGui,
		_Banner: TextLabel,
		_BannerScale: UIScale,
		_BannerShown: boolean,
		-- The tweens of the banner's current appear or disappear
		_BannerTweens: { Tween },
		_Trove: Trove.Trove,
	},
	Module
))

-- How far the marker sits in front of the Wall, so it does not fight the Wall's face
local MARKER_INSET_STUDS = 0.15
local MARKER_THICKNESS_STUDS = 0.2
-- Used only for a Panel whose part the model does not have
local FALLBACK_MARKER_HEIGHT_STUDS = 12
-- Used only for a Wall whose model has no part to take a color from
local FALLBACK_WALL_COLOR = Color3.fromRGB(200, 200, 200)
-- The strip and outline lie this far above the floor so they do not fight it
local FLOOR_LIFT_STUDS = 0.05
-- Overlapping outline edges each sit this much higher than the last, so their
-- faces do not flicker against each other
local OUTLINE_STACK_STUDS = 0.002
local ZONE_THICKNESS_STUDS = 0.2
-- Above a full-height Wall, so the name does not move as the Wall is lowered
local NAME_HEIGHT_STUDS = 14
-- In pixels so the name stays readable at any distance, on a phone too
local NAME_SIZE = UDim2.fromOffset(220, 20)
local NAME_TEXT_SIZE = 14
local OWN_COLOR = Color3.fromRGB(90, 220, 130)
local OPPONENT_COLOR = Color3.fromRGB(255, 110, 110)
-- The launch arrow starts this far from the ball, and its shaft is this long
local ARROW_GAP_STUDS = 3
local ARROW_SHAFT_LENGTH_STUDS = 12
local ARROW_WIDTH_STUDS = 1.4
local ARROW_THICKNESS_STUDS = 0.1
-- A square turned 45 degrees at the tip, so its corner points along the shaft
local ARROW_HEAD_STUDS = 4
local ARROW_COLOR = Color3.fromRGB(255, 220, 80)
local ARROW_TRANSPARENCY = 0.15
local BANNER_TEXT_SIZE = 40
local BANNER_COLOR = Color3.fromRGB(255, 110, 110)
local BANNER_START_SCALE = 0.7
local BANNER_END_SCALE = 0.9
local BANNER_IN_INFO = TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local BANNER_OUT_INFO = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local player = Players.LocalPlayer

-- A Court-space frame with its X axis along `along`, `height` above the Court's origin
local function frameAlong(point: Vector2, height: number, along: Vector2): CFrame
	return CFrame.fromMatrix(Vector3.new(point.X, height, point.Y), Vector3.new(along.X, 0, along.Y), Vector3.yAxis)
end

-- The Wall's Panel parts from the side's Start, or empty if the model lacks them
local function findPanelParts(self: CourtFeedback, territory: CourtBallMessage.Territory): { BasePart }
	local walls = self._Model:FindFirstChild("Walls")
	local wall = if walls then walls:FindFirstChild(territory.Wall) else nil
	if wall == nil then
		return {}
	end
	if wall:IsA("BasePart") then
		return { wall }
	end

	local parts: { BasePart } = {}
	for index = 1, #wall:GetChildren() do
		local part = wall:FindFirstChild(`Panel{index}`)
		if part == nil or not part:IsA("BasePart") then
			return {}
		end
		table.insert(parts, part)
	end
	return parts
end

local function createPart(name: string, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	return part
end

-- Sizes and places the marker over the Panel part's face as it is now
local function fitMarker(self: CourtFeedback, panelView: PanelView, side: number, panelIndex: number)
	local segment = self._Polygon[side]
	local panel = segment.Panels[panelIndex]
	local height = FALLBACK_MARKER_HEIGHT_STUDS
	local centerY = self._FloorTop + height / 2
	local part = panelView.Part
	if part ~= nil then
		height = part.Size.Y
		centerY = self._Frame:PointToObjectSpace(part.Position).Y
	end

	local center = segment.Start + segment.Tangent * ((panel.Min + panel.Max) / 2) + segment.Normal * MARKER_INSET_STUDS
	panelView.Marker.Size = Vector3.new(panel.Max - panel.Min, height, MARKER_THICKNESS_STUDS)
	panelView.Marker.CFrame = self._Frame * frameAlong(center, centerY, segment.Tangent)
end

-- Lit once any of the Wall's Panels is broken, since a ball can then go behind it
local function applyZone(wallView: WallView, isAnimated: boolean)
	local isOpen = false
	for _, panelView in wallView.Panels do
		if panelView.IsBroken then
			isOpen = true
		end
	end

	local zone = WallDefenseConfig.Feedback.DangerZone
	local transparency = if isOpen then zone.OpenTransparency else zone.StandingTransparency
	if wallView.ZoneTween ~= nil then
		wallView.ZoneTween:Cancel()
		wallView.ZoneTween = nil
	end

	if isAnimated then
		local tween =
			TweenService:Create(wallView.Zone, TweenInfo.new(zone.OpenSeconds), { Transparency = transparency })
		wallView.ZoneTween = tween
		tween:Play()
	else
		wallView.Zone.Transparency = transparency
	end
end

-- The strip behind the Wall, along its whole length, from the wall's back face out
local function createZone(self: CourtFeedback, territory: CourtBallMessage.Territory, color: Color3): Part
	local segment = self._Polygon[territory.Side]
	local depth = WallDefenseConfig.Feedback.DangerZone.DepthStuds
	local center = segment.Start + segment.Tangent * (segment.Length / 2) - segment.Normal * (segment.Depth + depth / 2)

	local zone = createPart(`{territory.Id}DangerZone`, color, 1)
	zone.Size = Vector3.new(segment.Length, ZONE_THICKNESS_STUDS, depth)
	zone.CFrame = self._Frame * frameAlong(center, self._FloorTop + FLOOR_LIFT_STUDS, segment.Tangent)
	zone.Parent = self._Parent
	return zone
end

-- The outline of the Territory, just inside its edges
local function createOutline(self: CourtFeedback, territory: CourtBallMessage.Territory, color: Color3)
	local config = WallDefenseConfig.Feedback.AreaBoundary
	local thickness = config.ThicknessStuds
	local corners = territory.Corners
	for index, corner in corners do
		local along = corners[index % #corners + 1] - corner
		local tangent = along.Unit
		-- Corners run clockwise, so inside is to the right of travel
		local inward = Vector2.new(-tangent.Y, tangent.X)
		local center = corner + along / 2 + inward * (thickness / 2)
		local height = self._FloorTop + FLOOR_LIFT_STUDS + index * OUTLINE_STACK_STUDS

		local strip = createPart(`{territory.Id}AreaBoundary`, color, config.Transparency)
		strip.Size = Vector3.new(along.Magnitude, ZONE_THICKNESS_STUDS, thickness)
		strip.CFrame = self._Frame * frameAlong(center, height, tangent)
		strip.Parent = self._Parent
	end
end

local function createWall(self: CourtFeedback, territory: CourtBallMessage.Territory): WallView
	local segment = self._Polygon[territory.Side]
	local panels = segment.Panels
	local parts = findPanelParts(self, territory)
	-- Panel parts that do not match the rule's Panels are not trusted one by one
	local hasPanelParts = #parts == #panels
	local color = if parts[1] then parts[1].Color else FALLBACK_WALL_COLOR

	local panelViews: { PanelView } = {}
	for index, panel in panels do
		local marker = createPart(`{territory.Id}PanelMarker{index}`, WallDefenseConfig.Feedback.HitFlash.Color, 1)
		marker.Parent = self._Parent
		local panelView: PanelView = {
			Part = if hasPanelParts then parts[index] else nil,
			Marker = marker,
			IsBroken = panel.Behavior == "Miss",
			FlashTween = nil,
		}
		fitMarker(self, panelView, territory.Side, index)
		table.insert(panelViews, panelView)
	end
	createOutline(self, territory, color)

	local anchor = Instance.new("Part")
	anchor.Name = `{territory.Id}NameAnchor`
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	local wallCenter = segment.Start + segment.Tangent * (segment.Length / 2)
	anchor.CFrame = self._Frame * CFrame.new(wallCenter.X, self._FloorTop + NAME_HEIGHT_STUDS, wallCenter.Y)
	anchor.Parent = self._Parent

	local gui = Instance.new("BillboardGui")
	gui.Name = "Owner"
	gui.Adornee = anchor
	gui.Size = NAME_SIZE
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor

	local name = Instance.new("TextLabel")
	name.Size = UDim2.fromScale(1, 1)
	name.BackgroundTransparency = 1
	name.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	name.TextSize = NAME_TEXT_SIZE
	name.TextStrokeTransparency = 0.3
	name.Parent = gui

	local wallView: WallView = {
		Name = name,
		Zone = createZone(self, territory, color),
		ZoneTween = nil,
		Panels = panelViews,
	}
	applyZone(wallView, false)
	return wallView
end

local function updateWall(self: CourtFeedback, territory: CourtBallMessage.Territory, owner: number)
	local wallView = self._Walls[territory.Side]
	if wallView == nil then
		wallView = createWall(self, territory)
		self._Walls[territory.Side] = wallView
	end
	local shown = wallView :: WallView

	local isOwn = owner == player.UserId
	local owningPlayer = Players:GetPlayerByUserId(owner)
	shown.Name.Text = if isOwn then "YOU" elseif owningPlayer then owningPlayer.DisplayName else "OPPONENT"
	shown.Name.TextColor3 = if isOwn then OWN_COLOR else OPPONENT_COLOR
end

local function cancelBannerTweens(self: CourtFeedback)
	for _, tween in self._BannerTweens do
		tween:Cancel()
	end
	table.clear(self._BannerTweens)
end

-- Eases the banner's scale and opacity in or out; `onHidden` runs once it is gone
local function playBanner(self: CourtFeedback, isShown: boolean, onHidden: (() -> ())?)
	cancelBannerTweens(self)
	self._BannerShown = isShown
	local label = self._Banner
	local scale = self._BannerScale

	if isShown then
		label.Visible = true
		scale.Scale = BANNER_START_SCALE
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
	end

	local info = if isShown then BANNER_IN_INFO else BANNER_OUT_INFO
	local opacity = if isShown then 0 else 1
	local labelTween = TweenService:Create(label, info, {
		TextTransparency = opacity,
		TextStrokeTransparency = opacity,
	})
	local scaleTween = TweenService:Create(scale, info, { Scale = if isShown then 1 else BANNER_END_SCALE })
	self._BannerTweens = { labelTween, scaleTween }

	labelTween.Completed:Connect(function(state: Enum.PlaybackState)
		if state ~= Enum.PlaybackState.Completed or isShown then
			return
		end
		label.Visible = false
		if onHidden ~= nil then
			onHidden()
		end
	end)
	labelTween:Play()
	scaleTween:Play()
end

-- A name goes into rich text, where its own markup characters must not count
local function escapeRichText(text: string): string
	local escaped = text:gsub("[&<>\"']", {
		["&"] = "&amp;",
		["<"] = "&lt;",
		[">"] = "&gt;",
		['"'] = "&quot;",
		["'"] = "&apos;",
	})
	return escaped
end

local function updateBanner(self: CourtFeedback)
	-- Only the Player who was scored on sees it; the Goal feed tells everyone else
	local scorerId: unknown = nil
	for _, territory in self._Territories do
		if self._Model:GetAttribute(CourtAttributes.owner(territory.Id)) == player.UserId then
			scorerId = self._Model:GetAttribute(CourtAttributes.scorer(territory.Id))
		end
	end
	if typeof(scorerId) ~= "number" then
		if self._BannerShown then
			playBanner(self, false, nil)
		end
		return
	end

	local scorer = Players:GetPlayerByUserId(scorerId)
	-- 0 means nobody is credited
	if scorerId == player.UserId or scorerId == 0 then
		self._Banner.Text = "SELF GOAL"
	else
		local name = if scorer then scorer.DisplayName else "OPPONENT"
		local color = if scorer then scorer:GetAttribute(PlayerAttributes.MatchColor) else nil
		if typeof(color) == "Color3" then
			self._Banner.Text = `<font color="#{color:ToHex()}">{escapeRichText(name)}</font> SCORED ON YOU`
		else
			self._Banner.Text = `{escapeRichText(name)} SCORED ON YOU`
		end
	end
	if not self._BannerShown then
		playBanner(self, true, nil)
	end
end

-- Shows the arrow while the model says a launch is pending, else removes it
local function updateArrow(self: CourtFeedback)
	local model = self._Model
	local from = model:GetAttribute(CourtAttributes.LaunchFrom)
	local direction = model:GetAttribute(CourtAttributes.LaunchDirection)
	local shaft = self._ArrowShaft
	local head = self._ArrowHead
	if typeof(from) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		shaft.Parent = nil
		head.Parent = nil
		return
	end

	local origin = from + Vector3.new(0, FLOOR_LIFT_STUDS, 0) + direction * ARROW_GAP_STUDS
	local shaftCenter = origin + direction * (ARROW_SHAFT_LENGTH_STUDS / 2)
	shaft.CFrame = CFrame.lookAt(shaftCenter, shaftCenter + direction)
	local tip = origin + direction * ARROW_SHAFT_LENGTH_STUDS
	head.CFrame = CFrame.lookAt(tip, tip + direction) * CFrame.Angles(0, math.rad(45), 0)
	shaft.Parent = self._Parent
	head.Parent = self._Parent
end

local function refresh(self: CourtFeedback)
	updateArrow(self)
	for _, territory in self._Territories do
		local owner = self._Model:GetAttribute(CourtAttributes.owner(territory.Id))
		if typeof(owner) == "number" then
			updateWall(self, territory, owner)
		end
	end
	updateBanner(self)
end

local function createBanner(): (ScreenGui, TextLabel, UIScale)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CourtResult"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10

	local banner = Instance.new("TextLabel")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.25)
	banner.Size = UDim2.fromScale(0.6, 0.08)
	banner.BackgroundTransparency = 1
	banner.FontFace = Font.fromEnum(Enum.Font.GothamBlack)
	banner.TextSize = BANNER_TEXT_SIZE
	banner.TextScaled = true
	banner.RichText = true
	banner.TextColor3 = BANNER_COLOR
	banner.TextStrokeTransparency = 0
	banner.Visible = false
	banner.Parent = gui

	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = BANNER_TEXT_SIZE
	limit.Parent = banner

	local scale = Instance.new("UIScale")
	scale.Parent = banner

	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, banner, scale
end

--[[
	Draws the Court's state into `parent`, a folder the caller owns, from the
	model's attributes and the Sync's geometry, whose Panels it copies so it
	can follow their breaking on its own (see SetPanelBroken). Yields until the
	PlayerGui exists, which it does by the time a Court is in play.
]]
function Module.new(parent: Instance, model: Model, sync: CourtBallMessage.Sync): CourtFeedback
	local trove = Trove.new()
	local bannerGui, banner, bannerScale = createBanner()
	local arrowShaft = trove:Add(createPart("LaunchArrowShaft", ARROW_COLOR, ARROW_TRANSPARENCY))
	arrowShaft.Size = Vector3.new(ARROW_WIDTH_STUDS, ARROW_THICKNESS_STUDS, ARROW_SHAFT_LENGTH_STUDS)
	local arrowHead = trove:Add(createPart("LaunchArrowHead", ARROW_COLOR, ARROW_TRANSPARENCY))
	arrowHead.Size = Vector3.new(ARROW_HEAD_STUDS, ARROW_THICKNESS_STUDS, ARROW_HEAD_STUDS)
	local self = setmetatable({
		_Model = model,
		_Frame = sync.Frame,
		_FloorTop = sync.FloorTop,
		-- A deep copy: the Panels' behaviors change while the Court is played
		_Polygon = BallSimulation.copyPolygon(sync.Polygon),
		_Territories = sync.Territories,
		_Parent = parent,
		_Walls = {},
		_ArrowShaft = arrowShaft,
		_ArrowHead = arrowHead,
		_BannerGui = bannerGui,
		_Banner = banner,
		_BannerScale = bannerScale,
		_BannerShown = false,
		_BannerTweens = {},
		_Trove = trove,
	}, Module)

	trove:Connect(model.AttributeChanged, function()
		refresh(self)
	end)
	refresh(self)
	return self
end

--[[
	Flashes the marker of a Panel the ball hit, by the side's index in the
	Polygon and the Panel counted from its Start. Does nothing for a Wall with
	no owner yet, which has no markers, or for a broken Panel, which reflects
	nothing.
]]
function Module.FlashPanel(self: CourtFeedback, side: number, panelIndex: number)
	local wallView = self._Walls[side]
	local panelView = if wallView then wallView.Panels[panelIndex] else nil
	if panelView == nil or panelView.IsBroken then
		return
	end

	local flash = WallDefenseConfig.Feedback.HitFlash
	local marker = panelView.Marker
	-- The Panel may be lower than when the marker was made
	fitMarker(self, panelView, side, panelIndex)
	-- A new hit replaces the fade still running
	if panelView.FlashTween ~= nil then
		panelView.FlashTween:Cancel()
	end
	marker.Transparency = flash.StartTransparency
	local tween = TweenService:Create(marker, TweenInfo.new(flash.DurationSeconds), { Transparency = 1 })
	panelView.FlashTween = tween
	tween:Play()
end

--[[
	A Panel broke: its marker goes and the Wall's Danger Zone strip lights up.
	Safe for a Wall with no owner yet, which is drawn from the Polygon this has
	already updated, and for a Panel it does not have.
]]
function Module.SetPanelBroken(self: CourtFeedback, side: number, panelIndex: number)
	if not BallSimulation.setPanelBehavior(self._Polygon, side, panelIndex, "Miss") then
		return
	end

	local wallView = self._Walls[side]
	local panelView = if wallView then wallView.Panels[panelIndex] else nil
	if panelView == nil then
		return
	end

	panelView.IsBroken = true
	if panelView.FlashTween ~= nil then
		panelView.FlashTween:Cancel()
		panelView.FlashTween = nil
	end
	panelView.Marker.Transparency = 1
	applyZone(wallView :: WallView, true)
end

function Module.Destroy(self: CourtFeedback)
	for _, wallView in self._Walls do
		for _, panelView in wallView.Panels do
			if panelView.FlashTween ~= nil then
				panelView.FlashTween:Cancel()
			end
		end
		if wallView.ZoneTween ~= nil then
			wallView.ZoneTween:Cancel()
		end
	end
	self._Trove:Destroy()

	-- Outlives the rest so the banner can ease out instead of vanishing
	local gui = self._BannerGui
	if self._BannerShown then
		playBanner(self, false, function()
			gui:Destroy()
		end)
	else
		cancelBannerTweens(self)
		gui:Destroy()
	end
end

return Module
