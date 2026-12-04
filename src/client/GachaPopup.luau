--!strict

--[[
	The popup above a Gacha station: the Pack's name, a grid with one tile
	per item (its preview, name and chance, tinted by Rarity, most likely
	first), and the price and a status line below. Packs with more than three
	rows of items scroll by drag or mouse wheel, so the popup lives in
	PlayerGui, where a BillboardGui can take input, drawn over the station
	through its Adornee.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local CosmeticCatalog = require(ReplicatedStorage.Shared.CosmeticCatalog)
local GachaConfig = require(ReplicatedStorage.Shared.GachaConfig)
local LobbyTheme = require(script.Parent.LobbyTheme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

-- Sizes in studs
local POPUP_WIDTH = 7
local TITLE_HEIGHT = 0.9
local PRICE_HEIGHT = 0.7
local STATUS_HEIGHT = 0.55
local COLUMNS = 4
-- Rows shown before the grid scrolls
local VISIBLE_ROWS = 3
-- Between the grid's border and its tiles
local GRID_INSET = 0.2
local TILE_GAP = 0.35
local SCROLL_BAR_WIDTH = 0.08

-- Derived so the gaps are equal both ways and VISIBLE_ROWS rows fit exactly
local GRID_INNER_WIDTH = POPUP_WIDTH - 2 * GRID_INSET
local TILE_SIZE = (GRID_INNER_WIDTH - (COLUMNS - 1) * TILE_GAP) / COLUMNS
local GRID_INNER_HEIGHT = VISIBLE_ROWS * TILE_SIZE + (VISIBLE_ROWS - 1) * TILE_GAP
local GRID_HEIGHT = GRID_INNER_HEIGHT + 2 * GRID_INSET
-- How much of each tile's Rarity color shows through the dark tile
local TILE_TINT = 0.55
local TILE_BASE_COLOR = Color3.fromRGB(20, 20, 24)

type Scope = Fusion.Scope<typeof(Fusion)>

export type Props = {
	Pack: GachaConfig.Pack,
	Adornee: BasePart,
	-- Text under the price, such as "Opening..." or what was won
	Status: Fusion.UsedAs<string>,
	-- The popup shows only while this is true. It is the caller's to decide
	-- from the Player's distance, because a BillboardGui's own MaxDistance
	-- measures from the camera, not from the character
	IsVisible: Fusion.UsedAs<boolean>,
	-- PlayerGui, so the grid can be scrolled
	Parent: Instance,
}

local Module = {}

local function formatChance(chance: number): string
	if chance % 1 == 0 then
		return `{chance}%`
	elseif chance >= 1 then
		return `{string.format("%.1f", chance)}%`
	end
	return `{string.format("%.2f", chance)}%`
end

local function getRarityColor(rarityId: CosmeticCatalog.Rarity): Color3
	for _, rarity in CosmeticCatalog.Rarities do
		if rarity.Id == rarityId then
			return rarity.Color
		end
	end
	return LobbyTheme.TextColor
end

-- "Rainbow Trail" becomes "RT" and "Galaxy" becomes "G"
local function getInitials(name: string): string
	local initials = ""
	for word in string.gmatch(name, "%a+") do
		initials ..= string.upper(string.sub(word, 1, 1))
		if #initials == 2 then
			break
		end
	end
	return initials
end

-- Every item in the Pack, most likely first, rarest Rarity first on ties
local function getSortedItems(pack: GachaConfig.Pack): { GachaConfig.ItemChance }
	local items: { GachaConfig.ItemChance } = {}
	for _, group in GachaConfig.getRarityGroups(pack) do
		for _, item in group.Items do
			table.insert(items, item)
		end
	end
	local orders: { [GachaConfig.ItemChance]: number } = {}
	for index, item in items do
		orders[item] = index
	end
	table.sort(items, function(a: GachaConfig.ItemChance, b: GachaConfig.ItemChance)
		if a.Chance ~= b.Chance then
			return a.Chance > b.Chance
		end
		return orders[a] < orders[b]
	end)
	return items
end

local function createTile(scope: Scope, item: GachaConfig.ItemChance, order: number)
	local cosmetic = item.Cosmetic
	local rarityColor = getRarityColor(cosmetic.Rarity)
	local art = if cosmetic.Image ~= nil
		then scope:New("ImageLabel")({
			Name = "Preview",
			Size = UDim2.fromScale(0.8, 0.8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			BackgroundTransparency = 1,
			Image = cosmetic.Image,
			ScaleType = Enum.ScaleType.Fit,
		})
		else scope:New("TextLabel")({
			Name = "Preview",
			Size = UDim2.fromScale(0.7, 0.55),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			BackgroundTransparency = 1,
			Text = getInitials(cosmetic.DisplayName),
			TextScaled = true,
			TextColor3 = rarityColor,
			TextTransparency = 0.2,
			FontFace = LobbyTheme.BoldFont,
		})

	return scope:New("Frame")({
		Name = cosmetic.Id,
		LayoutOrder = order,
		BackgroundColor3 = TILE_BASE_COLOR:Lerp(rarityColor, TILE_TINT),

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0.1, 0) }),
			scope:New("UIStroke")({
				Color = rarityColor,
				Thickness = 2,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				-- Inside the tile, so the grid's clipping never cuts it off
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			}),
			scope:New("UIGradient")({
				Rotation = 90,
				Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150)),
			}),
			art,
			scope:New("TextLabel")({
				Name = "Chance",
				Size = UDim2.fromScale(0.55, 0.2),
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(0.96, 0.03),
				BackgroundTransparency = 1,
				Text = formatChance(item.Chance),
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = LobbyTheme.TextColor,
				TextStrokeTransparency = 0.3,
				FontFace = LobbyTheme.BoldFont,
			}),
			scope:New("TextLabel")({
				Name = "DisplayName",
				Size = UDim2.fromScale(0.94, 0.26),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 0.97),
				BackgroundTransparency = 1,
				Text = cosmetic.DisplayName,
				TextScaled = true,
				TextColor3 = LobbyTheme.TextColor,
				TextStrokeTransparency = 0.2,
				FontFace = LobbyTheme.BoldFont,
			}),
		},
	})
end

local function createCaption(
	scope: Scope,
	order: number,
	heightScale: number,
	text: Fusion.UsedAs<string>,
	options: { Color: Color3?, IsBold: boolean? }
)
	return scope:New("TextLabel")({
		Size = UDim2.fromScale(1, heightScale),
		LayoutOrder = order,
		BackgroundTransparency = 1,
		Text = text,
		TextScaled = true,
		TextColor3 = options.Color or LobbyTheme.TextColor,
		TextStrokeTransparency = 0,
		FontFace = if options.IsBold then LobbyTheme.BoldFont else LobbyTheme.Font,
	})
end

--[[
	The scrolling tile grid, filling its parent. Built from a clipped Frame
	rather than a ScrollingFrame, whose built-in keyboard and gamepad
	scrolling moved the grid while the Player walked with W and S. The
	content moves only by mouse wheel and by mouse or touch drag.
]]
local function createGrid(scope: Scope, items: { GachaConfig.ItemChance }, adornee: BasePart): { Instance }
	local rows = math.ceil(#items / COLUMNS)
	local contentHeight = math.max(rows * TILE_SIZE + (rows - 1) * TILE_GAP, 0)
	local maxScroll = math.max(contentHeight - GRID_INNER_HEIGHT, 0)

	local tiles: { Instance } = {
		scope:New("UIGridLayout")({
			SortOrder = Enum.SortOrder.LayoutOrder,
			-- Scale is measured against the content, which is sized in studs
			-- below, so tiles stay square and the gaps equal both ways
			CellSize = UDim2.fromScale(TILE_SIZE / GRID_INNER_WIDTH, TILE_SIZE / contentHeight),
			CellPadding = UDim2.fromScale(TILE_GAP / GRID_INNER_WIDTH, TILE_GAP / contentHeight),
		}),
	}
	for index, item in items do
		table.insert(tiles, createTile(scope, item, index))
	end

	local content = scope:New("Frame")({
		Name = "Content",
		Size = UDim2.fromScale(1, contentHeight / GRID_INNER_HEIGHT),
		BackgroundTransparency = 1,

		[Children] = tiles,
	}) :: Frame
	-- In the right inset, beside the tiles
	local scrollBarX = 1 + GRID_INSET / 2 / GRID_INNER_WIDTH
	local scrollBar = scope:New("Frame")({
		Name = "ScrollBar",
		Visible = maxScroll > 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(SCROLL_BAR_WIDTH / GRID_INNER_WIDTH, GRID_INNER_HEIGHT / contentHeight),
		Position = UDim2.fromScale(scrollBarX, 0),
		BackgroundColor3 = LobbyTheme.MutedTextColor,

		[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
	}) :: Frame

	-- Studs scrolled from the top. A plain number, not a Fusion Value: Fusion
	-- 0.3's types make use() and peek() on a Value<number> fail to type check
	local scroll = 0

	local function scrollTo(studs: number)
		scroll = math.clamp(studs, 0, maxScroll)
		content.Position = UDim2.fromScale(0, -scroll / GRID_INNER_HEIGHT)
		scrollBar.Position = UDim2.fromScale(scrollBarX, scroll / contentHeight)
	end

	local dragInput: InputObject? = nil
	local dragStartY = 0
	local dragStartScroll = 0

	-- Covers the tiles so it receives every press over the grid
	local hitArea = scope:New("Frame")({
		Name = "HitArea",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		BackgroundTransparency = 1,
		Active = true,

		[OnEvent("InputBegan")] = function(input: InputObject)
			local isPress = input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			if isPress and maxScroll > 0 and dragInput == nil then
				dragInput = input
				dragStartY = input.Position.Y
				dragStartScroll = scroll
			end
		end,
		[OnEvent("MouseWheelForward")] = function()
			scrollTo(scroll - (TILE_SIZE + TILE_GAP))
		end,
		[OnEvent("MouseWheelBackward")] = function()
			scrollTo(scroll + (TILE_SIZE + TILE_GAP))
		end,
	}) :: Frame

	-- A drag that leaves the grid keeps scrolling until it is released
	table.insert(
		scope,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if dragInput == nil then
				return
			end
			-- A held mouse button reports its movement on a separate input
			local isMouseMove = dragInput.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			local camera = workspace.CurrentCamera
			if not (input == dragInput or isMouseMove) or camera == nil then
				return
			end
			-- AbsoluteSize in a BillboardGui is in its own canvas pixels, not
			-- the screen's, so the on-screen size of a stud is projected instead
			local origin = adornee.Position
			local near = camera:WorldToViewportPoint(origin)
			local far = camera:WorldToViewportPoint(origin + camera.CFrame.UpVector)
			local pixelsPerStud = (Vector2.new(far.X, far.Y) - Vector2.new(near.X, near.Y)).Magnitude
			if pixelsPerStud > 0 then
				scrollTo(dragStartScroll - (input.Position.Y - dragStartY) / pixelsPerStud)
			end
		end)
	)
	table.insert(
		scope,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if dragInput ~= nil and input.UserInputType == dragInput.UserInputType then
				dragInput = nil
			end
		end)
	)

	return {
		scope:New("Frame")({
			Name = "Viewport",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,

			[Children] = content,
		}),
		hitArea,
		scrollBar,
	}
end

function Module.new(scope: Scope, props: Props): BillboardGui
	local pack = props.Pack
	local totalHeight = TITLE_HEIGHT + GRID_HEIGHT + PRICE_HEIGHT + STATUS_HEIGHT

	local gridChildren = createGrid(scope, getSortedItems(pack), props.Adornee)
	table.insert(gridChildren, scope:New("UICorner")({ CornerRadius = UDim.new(0.04, 0) }))
	table.insert(
		gridChildren,
		scope:New("UIStroke")({
			Color = Color3.new(0, 0, 0),
			Thickness = 3,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		})
	)
	table.insert(
		gridChildren,
		scope:New("UIPadding")({
			PaddingTop = UDim.new(GRID_INSET / GRID_HEIGHT, 0),
			PaddingBottom = UDim.new(GRID_INSET / GRID_HEIGHT, 0),
			PaddingLeft = UDim.new(GRID_INSET / POPUP_WIDTH, 0),
			PaddingRight = UDim.new(GRID_INSET / POPUP_WIDTH, 0),
		})
	)

	return scope:New("BillboardGui")({
		Name = `GachaPopup_{pack.Id}`,
		Adornee = props.Adornee,
		Size = UDim2.fromScale(POPUP_WIDTH, totalHeight),
		-- Sits on top of the Adornee, whatever its size
		ExtentsOffsetWorldSpace = Vector3.new(0, 1, 0),
		SizeOffset = Vector2.new(0, 0.5),
		StudsOffset = Vector3.new(0, 0.3, 0),
		Enabled = props.IsVisible,
		LightInfluence = 0,
		Active = true,
		ResetOnSpawn = false,
		Parent = props.Parent,

		[Children] = {
			scope:New("UIListLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			createCaption(scope, 1, TITLE_HEIGHT / totalHeight, pack.DisplayName, { IsBold = true }),
			scope:New("Frame")({
				Name = "GridBox",
				LayoutOrder = 2,
				Size = UDim2.fromScale(1, GRID_HEIGHT / totalHeight),
				BackgroundColor3 = LobbyTheme.WindowColor,
				BackgroundTransparency = 0.1,

				[Children] = gridChildren,
			}),
			createCaption(scope, 3, PRICE_HEIGHT / totalHeight, `{pack.Price} Coins`, {
				Color = Color3.fromRGB(255, 210, 70),
				IsBold = true,
			}),
			createCaption(scope, 4, STATUS_HEIGHT / totalHeight, props.Status, {}),
		},
	}) :: BillboardGui
end

return Module
