--!strict

--[[
	What a Court's participant sees of Classic Defense besides the Walls
	themselves (whose height shows their Lives, see Court:SetWallHeight): the
	owner's name above each Wall, a marker on the Wall that flashes when the
	ball hits it, and a banner telling a Player who scored on them. It reads
	the Court model's attributes (see CourtAttributes) and decides nothing. A Court with no owner
	attributes (Solo Practice) shows nothing, and one that syncs late draws the
	current state, since the attributes replicate with the model.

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

type Panel = {
	Marker: Part,
	Name: TextLabel,
	-- The fade of the marker still running, if any
	FlashTween: Tween?,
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
		_Panels: { [WallId]: Panel? },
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
	return if wall == "Far" then bounds.FarZ else bounds.NearZ
end

-- Sizes and places the marker over the Wall part's face as it is now
local function fitMarker(self: CourtFeedback, marker: Part, wall: WallId)
	local bounds = self._Bounds
	local z = getWallZ(bounds, wall) + (if wall == "Far" then MARKER_INSET_STUDS else -MARKER_INSET_STUDS)
	local wallPart = self._Model:FindFirstChild(`{wall}Wall`)
	local height = FALLBACK_MARKER_HEIGHT_STUDS
	local centerY = self._FloorTop + height / 2
	if wallPart ~= nil and wallPart:IsA("BasePart") then
		height = wallPart.Size.Y
		centerY = self._Frame:PointToObjectSpace(wallPart.Position).Y
	end

	marker.Size = Vector3.new(bounds.MaxX - bounds.MinX, height, MARKER_THICKNESS_STUDS)
	marker.CFrame = self._Frame * CFrame.new((bounds.MinX + bounds.MaxX) / 2, centerY, z)
end

local function createPanel(self: CourtFeedback, wall: WallId): Panel
	local marker = Instance.new("Part")
	marker.Name = `{wall}WallMarker`
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.CastShadow = false
	marker.Material = Enum.Material.Neon
	marker.Color = WallDefenseConfig.Feedback.HitFlash.Color
	marker.Transparency = 1
	fitMarker(self, marker, wall)
	marker.Parent = self._Parent

	local anchor = Instance.new("Part")
	anchor.Name = `{wall}NameAnchor`
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	local bounds = self._Bounds
	anchor.CFrame = self._Frame
		* CFrame.new((bounds.MinX + bounds.MaxX) / 2, self._FloorTop + NAME_HEIGHT_STUDS, getWallZ(bounds, wall))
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

	return { Marker = marker, Name = name, FlashTween = nil }
end

local function updatePanel(self: CourtFeedback, wall: WallId, owner: number)
	local panel = self._Panels[wall]
	if panel == nil then
		panel = createPanel(self, wall)
		self._Panels[wall] = panel
	end
	local shown = panel :: Panel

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
			updatePanel(self, wall, owner)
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
	model's attributes. Yields until the PlayerGui exists, which it does by
	the time a Court is in play.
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
		-- Copied: the wall behaviors change while the Court is played, the lines do not
		_Bounds = table.clone(bounds),
		_Parent = parent,
		_Panels = {},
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
	Flashes the Wall nearer to a Court position, for a wall hit there. Does
	nothing for a Court with no owners, which has no markers.
]]
function Module.FlashWallAt(self: CourtFeedback, position: Vector2)
	local bounds = self._Bounds
	local wall: WallId = if math.abs(position.Y - bounds.FarZ) < math.abs(position.Y - bounds.NearZ)
		then "Far"
		else "Near"
	local panel = self._Panels[wall]
	if panel == nil then
		return
	end

	local flash = WallDefenseConfig.Feedback.HitFlash
	local marker = panel.Marker
	-- The Wall may be lower than when the marker was made
	fitMarker(self, marker, wall)
	-- A new hit replaces the fade still running
	if panel.FlashTween ~= nil then
		panel.FlashTween:Cancel()
	end
	marker.Transparency = flash.StartTransparency
	local tween = TweenService:Create(marker, TweenInfo.new(flash.DurationSeconds), { Transparency = 1 })
	panel.FlashTween = tween
	tween:Play()
end

function Module.Destroy(self: CourtFeedback)
	for _, panel in self._Panels do
		if panel.FlashTween ~= nil then
			panel.FlashTween:Cancel()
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
