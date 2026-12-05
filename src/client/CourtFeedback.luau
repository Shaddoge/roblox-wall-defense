--!strict

--[[
	What a Court's participant sees of Classic Defense and Breakthrough besides
	the Panels themselves (whose height shows their hits left, see
	Court:SetPanelHeight): the owner's name above each end, a marker on each
	Panel that flashes when the ball hits it, one Danger Zone strip behind each
	end that lights up once any of its Panels breaks, the
	outline of each Territory on the floor, and a banner telling a Player who
	scored on them. The strip and outline take the color of their Wall, so a
	Territory reads as one color. It reads the Court model's attributes (see
	CourtAttributes) and decides nothing. A Court with no owner attributes (Solo
	Practice) shows nothing, and one that syncs late draws the current state,
	since the attributes replicate with the model and the Bounds it is given
	already hold the broken Panels.

	One per view of a Court; Destroy removes everything it made.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Trove = require(ReplicatedStorage.Packages.trove)

local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local CourtAttributes = require(ReplicatedStorage.Shared.CourtAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

type WallId = "Near" | "Far"

type PanelView = {
	-- The part whose face the marker covers: the Panel's own, else the Wall's
	Part: BasePart?,
	Marker: Part,
	IsBroken: boolean,
	-- The fade of the marker still running, if any
	FlashTween: Tween?,
}

type WallView = {
	Name: TextLabel,
	-- The one Danger Zone strip behind the whole end
	Zone: Part,
	ZoneTween: Tween?,
	-- From the smallest X, matching the Panels of the Bounds
	Panels: { PanelView },
}

local Module = {}
Module.__index = Module

export type CourtFeedback = typeof(setmetatable(
	{} :: {
		_Model: Model,
		_Frame: CFrame,
		_FloorTop: number,
		_Bounds: BallSimulation.Bounds,
		_Parent: Instance,
		_Walls: { [WallId]: WallView? },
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

local WALL_IDS: { WallId } = { "Near", "Far" }
-- How far the marker sits in front of the Wall, so it does not fight the Wall's face
local MARKER_INSET_STUDS = 0.15
local MARKER_THICKNESS_STUDS = 0.2
-- Used only for a model with no wall part of that name
local FALLBACK_MARKER_HEIGHT_STUDS = 12
-- Used only for a Wall whose model has no part to take a color from
local FALLBACK_WALL_COLOR = Color3.fromRGB(200, 200, 200)
-- The strip and outline lie this far above the floor so they do not fight it
local FLOOR_LIFT_STUDS = 0.05
local ZONE_THICKNESS_STUDS = 0.2
-- Above a full-height Wall, so the name does not move as the Wall is lowered
local NAME_HEIGHT_STUDS = 14
-- In pixels so the name stays readable at any distance, on a phone too
local NAME_SIZE = UDim2.fromOffset(220, 20)
local NAME_TEXT_SIZE = 14
local OWN_COLOR = Color3.fromRGB(90, 220, 130)
local OPPONENT_COLOR = Color3.fromRGB(255, 110, 110)
local BANNER_TEXT_SIZE = 40
local BANNER_COLOR = Color3.fromRGB(255, 110, 110)
local BANNER_START_SCALE = 0.7
local BANNER_END_SCALE = 0.9
local BANNER_IN_INFO = TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local BANNER_OUT_INFO = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local player = Players.LocalPlayer

local function getWallZ(bounds: BallSimulation.Bounds, wall: WallId): number
	return if wall == "Far" then bounds.Far.Inner else bounds.Near.Inner
end

local function getEndPanels(bounds: BallSimulation.Bounds, wall: WallId): { BallSimulation.Panel }
	return BallSimulation.getSide(bounds, wall).Panels
end

-- The Panel a ball with its center at this X meets; an edge takes the first, as the rule does
local function getPanelIndexAt(panels: { BallSimulation.Panel }, x: number): number
	for index, panel in panels do
		if x <= panel.Max then
			return index
		end
	end
	return #panels
end

local function getTerritoryChild(model: Model, wall: WallId, name: string): Instance?
	local territories = model:FindFirstChild("Territories")
	local territory = if territories then territories:FindFirstChild(wall) else nil
	return if territory then territory:FindFirstChild(name) else nil
end

-- The Wall's Panel parts from the smallest X, or empty if the model has none
local function findPanelParts(self: CourtFeedback, wall: WallId): { BasePart }
	local parts: { BasePart } = {}
	local folder = getTerritoryChild(self._Model, wall, "Panels")
	if folder == nil then
		return parts
	end

	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end
	local frame = self._Frame
	table.sort(parts, function(a: BasePart, b: BasePart)
		return frame:PointToObjectSpace(a.Position).X < frame:PointToObjectSpace(b.Position).X
	end)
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
local function fitMarker(self: CourtFeedback, panelView: PanelView, wall: WallId, panelIndex: number)
	local bounds = self._Bounds
	local panel = getEndPanels(bounds, wall)[panelIndex]
	local z = getWallZ(bounds, wall) + (if wall == "Far" then MARKER_INSET_STUDS else -MARKER_INSET_STUDS)
	local height = FALLBACK_MARKER_HEIGHT_STUDS
	local centerY = self._FloorTop + height / 2
	local part = panelView.Part
	if part ~= nil then
		height = part.Size.Y
		centerY = self._Frame:PointToObjectSpace(part.Position).Y
	end

	panelView.Marker.Size = Vector3.new(panel.Max - panel.Min, height, MARKER_THICKNESS_STUDS)
	panelView.Marker.CFrame = self._Frame * CFrame.new((panel.Min + panel.Max) / 2, centerY, z)
end

-- Lit once any of the end's Panels is broken, since a ball can then go behind the wall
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

-- The strip behind the end wall, across the whole width of the Court
local function createZone(self: CourtFeedback, wall: WallId, color: Color3): Part
	local depth = WallDefenseConfig.Feedback.DangerZone.DepthStuds
	-- Starts at the Wall's back face, where a ball is behind it
	local startZ = if wall == "Far" then self._Bounds.Far.Back else self._Bounds.Near.Back
	-- Behind a Wall is away from the Court's middle
	local centerZ = startZ + (if wall == "Far" then -depth / 2 else depth / 2)

	local bounds = self._Bounds
	local zone = createPart(`{wall}DangerZone`, color, 1)
	zone.Size = Vector3.new(bounds.Right.Inner - bounds.Left.Inner, ZONE_THICKNESS_STUDS, depth)
	zone.CFrame = self._Frame
		* CFrame.new((bounds.Left.Inner + bounds.Right.Inner) / 2, self._FloorTop + FLOOR_LIFT_STUDS, centerZ)
	zone.Parent = self._Parent
	return zone
end

-- The outline of the Territory's Area, just inside its edge; none without an Area part
local function createBoundary(self: CourtFeedback, wall: WallId, color: Color3)
	local area = getTerritoryChild(self._Model, wall, "Area")
	if area == nil or not area:IsA("BasePart") then
		return
	end

	local config = WallDefenseConfig.Feedback.AreaBoundary
	local thickness = config.ThicknessStuds
	local center = self._Frame:PointToObjectSpace(area.Position)
	local halfX = area.Size.X / 2
	local halfZ = area.Size.Z / 2
	local y = self._FloorTop + FLOOR_LIFT_STUDS

	-- Two edges along X, then two along Z between them so no corner is drawn twice
	local edges = {
		{ x = center.X, z = center.Z - halfZ + thickness / 2, sizeX = halfX * 2, sizeZ = thickness },
		{ x = center.X, z = center.Z + halfZ - thickness / 2, sizeX = halfX * 2, sizeZ = thickness },
		{ x = center.X - halfX + thickness / 2, z = center.Z, sizeX = thickness, sizeZ = halfZ * 2 - thickness * 2 },
		{ x = center.X + halfX - thickness / 2, z = center.Z, sizeX = thickness, sizeZ = halfZ * 2 - thickness * 2 },
	}
	for _, edge in edges do
		local strip = createPart(`{wall}AreaBoundary`, color, config.Transparency)
		strip.Size = Vector3.new(edge.sizeX, ZONE_THICKNESS_STUDS, edge.sizeZ)
		strip.CFrame = self._Frame * CFrame.new(edge.x, y, edge.z)
		strip.Parent = self._Parent
	end
end

local function createWall(self: CourtFeedback, wall: WallId): WallView
	local bounds = self._Bounds
	local panels = getEndPanels(bounds, wall)
	local parts = findPanelParts(self, wall)
	local wallPart = self._Model:FindFirstChild(`{wall}Wall`)
	local fallbackPart = if wallPart ~= nil and wallPart:IsA("BasePart") then wallPart else nil
	-- Panel parts that do not match the rule's Panels are not trusted one by one
	local hasPanelParts = #parts == #panels
	local colorPart = if hasPanelParts then parts[1] else fallbackPart
	local color = if colorPart then colorPart.Color else FALLBACK_WALL_COLOR

	local panelViews: { PanelView } = {}
	for index, panel in panels do
		local marker = createPart(`{wall}PanelMarker{index}`, WallDefenseConfig.Feedback.HitFlash.Color, 1)
		marker.Parent = self._Parent
		local panelView: PanelView = {
			Part = if hasPanelParts then parts[index] else fallbackPart,
			Marker = marker,
			IsBroken = panel.Behavior == "Miss",
			FlashTween = nil,
		}
		fitMarker(self, panelView, wall, index)
		table.insert(panelViews, panelView)
	end
	createBoundary(self, wall, color)

	local anchor = Instance.new("Part")
	anchor.Name = `{wall}NameAnchor`
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = self._Frame
		* CFrame.new(
			(bounds.Left.Inner + bounds.Right.Inner) / 2,
			self._FloorTop + NAME_HEIGHT_STUDS,
			getWallZ(bounds, wall)
		)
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
		Zone = createZone(self, wall, color),
		ZoneTween = nil,
		Panels = panelViews,
	}
	applyZone(wallView, false)
	return wallView
end

local function updateWall(self: CourtFeedback, wall: WallId, owner: number)
	local wallView = self._Walls[wall]
	if wallView == nil then
		wallView = createWall(self, wall)
		self._Walls[wall] = wallView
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

local function updateBanner(self: CourtFeedback)
	-- Only the Player who was scored on sees it; the Goal feed tells everyone else
	local scorerId: unknown = nil
	for _, wall in WALL_IDS do
		if self._Model:GetAttribute(CourtAttributes.owner(wall)) == player.UserId then
			scorerId = self._Model:GetAttribute(CourtAttributes.scorer(wall))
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
		self._Banner.Text = `{if scorer then scorer.DisplayName else "OPPONENT"} SCORED ON YOU`
	end
	if not self._BannerShown then
		playBanner(self, true, nil)
	end
end

local function refresh(self: CourtFeedback)
	for _, wall in WALL_IDS do
		local owner = self._Model:GetAttribute(CourtAttributes.owner(wall))
		if typeof(owner) == "number" then
			updateWall(self, wall, owner)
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
	model's attributes and the Bounds, whose Panels it copies so it can follow
	their breaking on its own (see SetPanelBroken). Yields until the PlayerGui
	exists, which it does by the time a Court is in play.
]]
function Module.new(
	parent: Instance,
	model: Model,
	frame: CFrame,
	floorTop: number,
	bounds: BallSimulation.Bounds
): CourtFeedback
	local trove = Trove.new()
	local bannerGui, banner, bannerScale = createBanner()
	local self = setmetatable({
		_Model = model,
		_Frame = frame,
		_FloorTop = floorTop,
		-- A deep copy: the Panels' behaviors change while the Court is played
		_Bounds = BallSimulation.copyBounds(bounds),
		_Parent = parent,
		_Walls = {},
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
	Flashes the Panel a ball at a Court position hits: the nearer end, and the
	Panel its X falls in. Does nothing for a Court with no owners, which has no
	markers, or for a broken Panel, which reflects nothing.
]]
function Module.FlashWallAt(self: CourtFeedback, position: Vector2)
	local bounds = self._Bounds
	local wall: WallId = if math.abs(position.Y - bounds.Far.Inner) < math.abs(position.Y - bounds.Near.Inner)
		then "Far"
		else "Near"
	local wallView = self._Walls[wall]
	if wallView == nil then
		return
	end

	local panelIndex = getPanelIndexAt(getEndPanels(bounds, wall), position.X)
	local panelView = wallView.Panels[panelIndex]
	if panelView == nil or panelView.IsBroken then
		return
	end

	local flash = WallDefenseConfig.Feedback.HitFlash
	local marker = panelView.Marker
	-- The Panel may be lower than when the marker was made
	fitMarker(self, panelView, wall, panelIndex)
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
	A Panel broke: its marker goes and the end's Danger Zone strip lights up. Safe
	for a Court with no owners yet, whose walls are drawn from the Bounds this
	has already updated, and for a Panel it does not have.
]]
function Module.SetPanelBroken(self: CourtFeedback, wall: WallId, panelIndex: number)
	if not BallSimulation.setPanelBehavior(self._Bounds, wall, panelIndex, "Miss") then
		return
	end

	local wallView = self._Walls[wall]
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
