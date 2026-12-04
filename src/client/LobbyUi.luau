--!strict

--[[
	Small builders shared by the Lobby windows: the window frame, buttons,
	labels and sections, all styled from LobbyTheme.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local LobbyTheme = require(script.Parent.LobbyTheme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

type Scope = Fusion.Scope<typeof(Fusion)>

export type WindowProps = {
	Name: string,
	Title: string,
	IsOpen: Fusion.UsedAs<boolean>,
	OnClose: () -> (),
	-- Laid out top to bottom in a scrolling area, by LayoutOrder
	Content: Fusion.Child,
}

export type ButtonProps = {
	Text: Fusion.UsedAs<string>,
	OnActivated: () -> (),
	Color: Fusion.UsedAs<Color3>?,
	-- Outlined, such as an equipped item or the open tab
	IsSelected: Fusion.UsedAs<boolean>?,
	Size: UDim2?,
	LayoutOrder: number?,
}

export type LabelProps = {
	Text: Fusion.UsedAs<string>,
	Color: Fusion.UsedAs<Color3>?,
	TextSize: number?,
	IsBold: boolean?,
	XAlignment: Enum.TextXAlignment?,
	LayoutOrder: number?,
}

local CLOSE_BUTTON_SIZE = 40
local PADDING = 12

local Module = {}

local function createPadding(scope: Scope, pixels: number)
	return scope:New("UIPadding")({
		PaddingTop = UDim.new(0, pixels),
		PaddingBottom = UDim.new(0, pixels),
		PaddingLeft = UDim.new(0, pixels),
		PaddingRight = UDim.new(0, pixels),
	})
end

function Module.button(scope: Scope, props: ButtonProps): TextButton
	return scope:New("TextButton")({
		Size = props.Size or UDim2.new(1, 0, 0, LobbyTheme.ItemHeight),
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundColor3 = props.Color or LobbyTheme.ItemColor,
		Text = props.Text,
		TextColor3 = LobbyTheme.TextColor,
		TextSize = LobbyTheme.TextSize,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = LobbyTheme.BoldFont,
		AutoButtonColor = true,

		[OnEvent("Activated")] = props.OnActivated,

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			scope:New("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = LobbyTheme.SelectedBorderColor,
				Thickness = 2,
				Enabled = props.IsSelected or false,
			}),
		},
	}) :: TextButton
end

function Module.label(scope: Scope, props: LabelProps): TextLabel
	local textSize = props.TextSize or LobbyTheme.TextSize
	return scope:New("TextLabel")({
		Size = UDim2.new(1, 0, 0, textSize + 8),
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundTransparency = 1,
		Text = props.Text,
		TextColor3 = props.Color or LobbyTheme.TextColor,
		TextSize = textSize,
		TextWrapped = true,
		TextXAlignment = props.XAlignment or Enum.TextXAlignment.Left,
		FontFace = if props.IsBold then LobbyTheme.BoldFont else LobbyTheme.Font,
		AutomaticSize = Enum.AutomaticSize.Y,
	}) :: TextLabel
end

--[[
	A titled block whose children stack top to bottom by LayoutOrder.
]]
function Module.section(scope: Scope, title: string, layoutOrder: number, content: Fusion.Child): Frame
	return scope:New("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = layoutOrder,
		BackgroundColor3 = LobbyTheme.SectionColor,

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			createPadding(scope, 10),
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			}),
			Module.label(scope, { Text = title, IsBold = true, LayoutOrder = 0 }),
			content,
		},
	}) :: Frame
end

--[[
	A centered window with a title, a close button and a scrolling content
	area. It fills most of a small screen and stops growing at
	LobbyTheme.WindowMaxSize.
]]
function Module.window(scope: Scope, props: WindowProps): Frame
	local closeButton = Module.button(scope, {
		Text = "X",
		OnActivated = props.OnClose,
		Size = UDim2.fromOffset(CLOSE_BUTTON_SIZE, CLOSE_BUTTON_SIZE),
	})
	closeButton.Name = "Close"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)

	return scope:New("Frame")({
		Name = props.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.85),
		BackgroundColor3 = LobbyTheme.WindowColor,
		BackgroundTransparency = LobbyTheme.WindowTransparency,
		Visible = props.IsOpen,

		[Children] = {
			scope:New("UISizeConstraint")({ MaxSize = LobbyTheme.WindowMaxSize }),
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 12) }),
			createPadding(scope, PADDING),
			scope:New("TextLabel")({
				Name = "Title",
				Size = UDim2.new(1, -CLOSE_BUTTON_SIZE, 0, CLOSE_BUTTON_SIZE),
				BackgroundTransparency = 1,
				Text = props.Title,
				TextColor3 = LobbyTheme.TextColor,
				TextSize = LobbyTheme.TitleTextSize,
				TextXAlignment = Enum.TextXAlignment.Left,
				FontFace = LobbyTheme.BoldFont,
			}),
			closeButton,
			scope:New("ScrollingFrame")({
				Name = "Content",
				Position = UDim2.fromOffset(0, CLOSE_BUTTON_SIZE + 8),
				Size = UDim2.new(1, 0, 1, -(CLOSE_BUTTON_SIZE + 8)),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				CanvasSize = UDim2.new(),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarThickness = 6,

				[Children] = {
					-- Clear of the scroll bar on the right, and room on the other
					-- sides for selection outlines, which the frame would clip
					scope:New("UIPadding")({
						PaddingTop = UDim.new(0, 2),
						PaddingBottom = UDim.new(0, 2),
						PaddingLeft = UDim.new(0, 2),
						PaddingRight = UDim.new(0, 10),
					}),
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 10),
					}),
					props.Content,
				},
			}),
		},
	}) :: Frame
end

return Module
