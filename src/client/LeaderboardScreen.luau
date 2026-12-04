--!strict

--[[
	The face of one Leaderboard board: the Stat's name, an All-Time and Weekly
	tab pair that the Player clicks to switch, and the ranked rows, VisibleRows
	of them in view. The list scrolls by mouse wheel or by dragging, so the
	face lives in PlayerGui, where a SurfaceGui can take input, drawn on the
	board through its Adornee.

	The list is a clipped frame moved only by the wheel and by drags, not a
	ScrollingFrame, whose built-in keyboard and gamepad scrolling would move
	it while the Player walks (see GachaPopup).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local LeaderboardState = require(ReplicatedStorage.Shared.LeaderboardState)
local LobbyTheme = require(script.Parent.LobbyTheme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent
local peek = Fusion.peek

-- Layout as shares of the board's width and height
local SIDE_MARGIN = 0.05
local TITLE_Y = 0.015
local TITLE_HEIGHT = 0.08
local TABS_Y = 0.105
local TABS_HEIGHT = 0.055
local LIST_Y = 0.185
local LIST_HEIGHT = 0.78
local SCROLL_BAR_WIDTH = 0.012
-- Resolution of the face; the layout above is in shares, so only text
-- sharpness depends on it
local PIXELS_PER_STUD = 50
local BOARD_COLOR = Color3.fromRGB(14, 14, 18)
local ROW_COLORS = { Color3.fromRGB(30, 30, 36), Color3.fromRGB(38, 38, 46) }
local OWN_ROW_COLOR = Color3.fromRGB(40, 90, 60)
local RANK_COLORS = {
	Color3.fromRGB(255, 200, 60),
	Color3.fromRGB(200, 205, 215),
	Color3.fromRGB(205, 130, 70),
}

type Scope = Fusion.Scope<typeof(Fusion)>

type Entry = {
	Rank: number,
	-- Rows on the board, so each row is 1 / Count of the list's content
	Count: number,
	Row: LeaderboardState.Row,
}

-- The local Player's own row, repeated at the edge of the list it scrolled
-- out of
type Pin = {
	Side: "Top" | "Bottom",
	Entry: Entry,
}

export type Props = {
	Stat: LeaderboardState.StatInfo,
	Screen: BasePart,
	Period: Fusion.UsedAs<LeaderboardState.Period>,
	-- Called with the period of the tab the Player clicked
	OnSelectPeriod: (LeaderboardState.Period) -> (),
	-- Best first
	Rows: Fusion.UsedAs<{ LeaderboardState.Row }>,
	-- PlayerGui, so the list can be scrolled
	Parent: Instance,
}

local Module = {}

local function createRow(scope: Scope, entry: Entry, size: UDim2)
	local row = entry.Row
	local isOwn = row.UserId == Players.LocalPlayer.UserId
	local rankColor = RANK_COLORS[entry.Rank] or LobbyTheme.TextColor

	return scope:New("Frame")({
		Name = `Row{entry.Rank}`,
		LayoutOrder = entry.Rank,
		Size = size,
		BackgroundColor3 = if isOwn then OWN_ROW_COLOR else ROW_COLORS[entry.Rank % 2 + 1],
		BorderSizePixel = 0,

		[Children] = {
			scope:New("TextLabel")({
				Name = "Rank",
				Size = UDim2.fromScale(0.14, 0.8),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0.02, 0.5),
				BackgroundTransparency = 1,
				Text = `#{entry.Rank}`,
				TextScaled = true,
				TextColor3 = rankColor,
				FontFace = LobbyTheme.BoldFont,
			}),
			scope:New("TextLabel")({
				Name = "Name",
				Size = UDim2.fromScale(0.56, 0.8),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0.18, 0.5),
				BackgroundTransparency = 1,
				Text = row.Name,
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = LobbyTheme.TextColor,
				FontFace = LobbyTheme.Font,
			}),
			scope:New("TextLabel")({
				Name = "Value",
				Size = UDim2.fromScale(0.2, 0.8),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(0.98, 0.5),
				BackgroundTransparency = 1,
				Text = tostring(row.Value),
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = LobbyTheme.TextColor,
				FontFace = LobbyTheme.BoldFont,
			}),
		},
	})
end

local function createTabs(
	scope: Scope,
	period: Fusion.UsedAs<LeaderboardState.Period>,
	onSelect: (LeaderboardState.Period) -> ()
)
	local tabs: { Instance } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0.02, 0),
		}),
	}
	for index, info in LeaderboardState.Periods do
		table.insert(
			tabs,
			scope:New("TextButton")({
				Name = info.Id,
				LayoutOrder = index,
				Size = UDim2.fromScale(0.49, 1),
				-- The colors below show which tab is selected
				AutoButtonColor = false,
				BackgroundColor3 = scope:Computed(function(use)
					return if use(period) == info.Id then LobbyTheme.SelectedColor else LobbyTheme.ItemColor
				end),
				Text = info.DisplayName,
				TextScaled = true,
				TextColor3 = scope:Computed(function(use)
					return if use(period) == info.Id then LobbyTheme.TextColor else LobbyTheme.MutedTextColor
				end),
				FontFace = LobbyTheme.BoldFont,

				[OnEvent("Activated")] = function()
					onSelect(info.Id)
				end,

				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0.2, 0) }),
					scope:New("UIPadding")({
						PaddingTop = UDim.new(0.12, 0),
						PaddingBottom = UDim.new(0.12, 0),
					}),
				},
			})
		)
	end
	return tabs
end

--[[
	The scrolling list, as instances to put on the board. Scroll is counted in
	list heights from the top, so it does not depend on the board's size.
]]
local function createList(scope: Scope, screen: BasePart, entries: Fusion.Computed<{ Entry }>): { Instance }
	local rowFrames = scope:ForValues(entries, function(_, innerScope, entry: Entry)
		return createRow(innerScope, entry, UDim2.fromScale(1, 1 / entry.Count))
	end)

	-- Set by applyScroll; nil while the Player's row is in view or unranked
	local pin = scope:Value(nil) :: Fusion.Value<Pin?>
	local pinKey = ""
	local pinFrame = scope:New("Frame")({
		Name = "Pinned",
		Size = UDim2.fromScale(1, 1 / LeaderboardState.VisibleRows),
		Position = scope:Computed(function(use)
			local current = use(pin)
			return UDim2.fromScale(
				0,
				if current ~= nil and current.Side == "Bottom" then 1 - 1 / LeaderboardState.VisibleRows else 0
			)
		end),
		Visible = scope:Computed(function(use)
			return use(pin) ~= nil
		end),
		-- Over the rows it hides
		ZIndex = 2,
		BackgroundTransparency = 1,

		[Children] = {
			scope:New("UIStroke")({
				Color = LobbyTheme.SelectedBorderColor,
				Thickness = 2,
				-- Inside the frame, so the list's clipping never cuts it
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			}),
			scope:Computed(function(use, innerScope): Frame?
				local current = use(pin)
				if current == nil then
					return nil
				end
				return createRow(innerScope, current.Entry, UDim2.fromScale(1, 1))
			end),
		},
	})

	local content = scope:New("Frame")({
		Name = "Content",
		Size = scope:Computed(function(use)
			return UDim2.fromScale(1, #use(entries) / LeaderboardState.VisibleRows)
		end),
		BackgroundTransparency = 1,

		[Children] = {
			scope:New("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
			rowFrames,
		},
	}) :: Frame
	local scrollBar = scope:New("Frame")({
		Name = "ScrollBar",
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = LobbyTheme.MutedTextColor,

		[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
	}) :: Frame

	-- Heights of the list scrolled from the top. A plain number, not a Fusion
	-- Value: Fusion 0.3's types make peek() on a Value<number> fail to type
	-- check
	local scroll = 0

	-- Shows the Player's own row at the edge of the list when it has scrolled
	-- out of view
	local function updatePin()
		local own: Entry? = nil
		for _, entry in peek(entries) do
			if entry.Row.UserId == Players.LocalPlayer.UserId then
				own = entry
				break
			end
		end

		local side: ("Top" | "Bottom")? = nil
		if own ~= nil then
			local rowTop = (own.Rank - 1) / LeaderboardState.VisibleRows - scroll
			local rowBottom = own.Rank / LeaderboardState.VisibleRows - scroll
			if rowBottom <= 0 then
				side = "Top"
			elseif rowTop >= 1 then
				side = "Bottom"
			end
		end

		-- A new table each scroll tick would rebuild the pinned row every tick
		local key = if own ~= nil and side ~= nil then `{side}:{own.Rank}:{own.Row.Value}:{own.Row.Name}` else ""
		if key ~= pinKey then
			pinKey = key
			pin:set(if own ~= nil and side ~= nil then { Side = side, Entry = own } else nil)
		end
	end

	local function applyScroll(newScroll: number)
		local contentRatio = #peek(entries) / LeaderboardState.VisibleRows
		scroll = math.clamp(newScroll, 0, math.max(contentRatio - 1, 0))
		content.Position = UDim2.fromScale(0, -scroll)

		local trackRatio = math.max(contentRatio, 1)
		scrollBar.Visible = contentRatio > 1
		scrollBar.Size = UDim2.fromScale(SCROLL_BAR_WIDTH, LIST_HEIGHT / trackRatio)
		scrollBar.Position = UDim2.fromScale(1 - SIDE_MARGIN / 2, LIST_Y + LIST_HEIGHT * scroll / trackRatio)
		updatePin()
	end

	-- New rankings can shorten the list under the current position
	table.insert(
		scope,
		scope:Observer(entries):onChange(function()
			applyScroll(scroll)
		end)
	)

	local dragInput: InputObject? = nil
	local dragStartY = 0
	local dragStartScroll = 0

	-- Covers the rows so it receives every press over the list
	local hitArea = scope:New("Frame")({
		Name = "HitArea",
		Size = UDim2.fromScale(1 - 2 * SIDE_MARGIN, LIST_HEIGHT),
		Position = UDim2.fromScale(SIDE_MARGIN, LIST_Y),
		ZIndex = 2,
		BackgroundTransparency = 1,
		Active = true,

		[OnEvent("InputBegan")] = function(input: InputObject)
			local isPress = input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			if isPress and dragInput == nil then
				dragInput = input
				dragStartY = input.Position.Y
				dragStartScroll = scroll
			end
		end,
		[OnEvent("MouseWheelForward")] = function()
			applyScroll(scroll - 1 / LeaderboardState.VisibleRows)
		end,
		[OnEvent("MouseWheelBackward")] = function()
			applyScroll(scroll + 1 / LeaderboardState.VisibleRows)
		end,
	}) :: Frame

	-- A drag that leaves the list keeps scrolling until it is released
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
			-- Sizes in a SurfaceGui are in its own canvas pixels, not the
			-- screen's, so the on-screen size of a stud is projected instead
			local origin = screen.Position
			local near = camera:WorldToViewportPoint(origin)
			local far = camera:WorldToViewportPoint(origin + screen.CFrame.UpVector)
			local pixelsPerStud = (Vector2.new(far.X, far.Y) - Vector2.new(near.X, near.Y)).Magnitude
			local listPixels = pixelsPerStud * screen.Size.Y * LIST_HEIGHT
			if listPixels > 0 then
				applyScroll(dragStartScroll - (input.Position.Y - dragStartY) / listPixels)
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

	applyScroll(0)

	return {
		scope:New("Frame")({
			Name = "Viewport",
			Size = UDim2.fromScale(1 - 2 * SIDE_MARGIN, LIST_HEIGHT),
			Position = UDim2.fromScale(SIDE_MARGIN, LIST_Y),
			BackgroundTransparency = 1,
			ClipsDescendants = true,

			[Children] = { content, pinFrame },
		}),
		hitArea,
		scrollBar,
	}
end

function Module.new(scope: Scope, props: Props): SurfaceGui
	local entries = scope:Computed(function(use): { Entry }
		local rows = use(props.Rows)
		local list: { Entry } = {}
		for rank, row in rows do
			table.insert(list, { Rank = rank, Count = #rows, Row = row })
		end
		return list
	end)

	local boardChildren: { Instance } = {
		scope:New("TextLabel")({
			Name = "Title",
			Size = UDim2.fromScale(1 - 2 * SIDE_MARGIN, TITLE_HEIGHT),
			Position = UDim2.fromScale(SIDE_MARGIN, TITLE_Y),
			BackgroundTransparency = 1,
			Text = props.Stat.DisplayName,
			TextScaled = true,
			TextColor3 = LobbyTheme.TextColor,
			FontFace = LobbyTheme.BoldFont,
		}),
		scope:New("Frame")({
			Name = "Tabs",
			Size = UDim2.fromScale(1 - 2 * SIDE_MARGIN, TABS_HEIGHT),
			Position = UDim2.fromScale(SIDE_MARGIN, TABS_Y),
			BackgroundTransparency = 1,

			[Children] = createTabs(scope, props.Period, props.OnSelectPeriod),
		}),
		scope:New("TextLabel")({
			Name = "Empty",
			Size = UDim2.fromScale(1 - 2 * SIDE_MARGIN, 0.08),
			Position = UDim2.fromScale(SIDE_MARGIN, LIST_Y),
			BackgroundTransparency = 1,
			Visible = scope:Computed(function(use)
				return #use(entries) == 0
			end),
			Text = "No rankings yet",
			TextScaled = true,
			TextColor3 = LobbyTheme.MutedTextColor,
			FontFace = LobbyTheme.Font,
		}),
	}
	for _, instance in createList(scope, props.Screen, entries) do
		table.insert(boardChildren, instance)
	end

	return scope:New("SurfaceGui")({
		Name = `Leaderboard_{props.Stat.Id}`,
		Adornee = props.Screen,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = PIXELS_PER_STUD,
		LightInfluence = 0,
		Active = true,
		ResetOnSpawn = false,
		Parent = props.Parent,

		[Children] = scope:New("Frame")({
			Name = "Board",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = BOARD_COLOR,
			BorderSizePixel = 0,

			[Children] = boardChildren,
		}),
	}) :: SurfaceGui
end

return Module
