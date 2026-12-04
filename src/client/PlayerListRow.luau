--!strict

--[[
	One Player's row in the player list: their name area, then one column per
	Stat. Titles, badges or a custom nameplate belong in the name area, which
	lays its children out left to right, so adding them never moves the Stat
	columns.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local PlayerListTheme = require(script.Parent.PlayerListTheme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

export type Props = {
	DisplayName: string,
	-- The equipped Title, shown before the name, or nil for none
	Title: Fusion.UsedAs<string?>,
	IsLocalPlayer: boolean,
	-- One value per Stat column, in column order
	StatTexts: { Fusion.UsedAs<string> },
	LayoutOrder: Fusion.UsedAs<number>,
	-- Receives the row, so a menu can open beside it
	OnActivated: (row: TextButton) -> (),
}

local Module = {}

local function createStatLabel(scope: Fusion.Scope<typeof(Fusion)>, text: Fusion.UsedAs<string>, order: number)
	return scope:New("TextLabel")({
		LayoutOrder = order,
		Size = UDim2.new(0, PlayerListTheme.ColumnWidth, 1, 0),
		BackgroundTransparency = 1,
		Text = text,
		TextSize = PlayerListTheme.TextSize,
		TextColor3 = PlayerListTheme.TextColor,
		TextXAlignment = Enum.TextXAlignment.Right,
		FontFace = PlayerListTheme.Font,
	})
end

function Module.new(scope: Fusion.Scope<typeof(Fusion)>, props: Props): TextButton
	local statLabels = {}
	for index, text in props.StatTexts do
		table.insert(statLabels, createStatLabel(scope, text, index + 1))
	end
	local statsWidth = #props.StatTexts * PlayerListTheme.ColumnWidth

	local row: TextButton
	row = scope:New("TextButton")({
		Name = props.DisplayName,
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.new(1, 0, 0, PlayerListTheme.RowHeight),
		BackgroundColor3 = PlayerListTheme.HighlightColor,
		BackgroundTransparency = if props.IsLocalPlayer then 0.4 else 1,
		Text = "",
		AutoButtonColor = false,

		[OnEvent("Activated")] = function()
			props.OnActivated(row)
		end,

		[Children] = {
			scope:New("UIPadding")({
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			}),
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
			scope:New("Frame")({
				Name = "NameArea",
				LayoutOrder = 1,
				Size = UDim2.new(1, -statsWidth, 1, 0),
				BackgroundTransparency = 1,

				[Children] = {
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						SortOrder = Enum.SortOrder.LayoutOrder,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 4),
					}),
					scope:New("TextLabel")({
						Name = "Title",
						LayoutOrder = 1,
						Size = UDim2.fromScale(0, 1),
						AutomaticSize = Enum.AutomaticSize.X,
						BackgroundTransparency = 1,
						Text = scope:Computed(function(use)
							return use(props.Title) or ""
						end),
						Visible = scope:Computed(function(use)
							return use(props.Title) ~= nil
						end),
						TextSize = PlayerListTheme.TitleTextSize,
						TextColor3 = PlayerListTheme.TitleColor,
						FontFace = PlayerListTheme.HeaderFont,
					}),
					scope:New("TextLabel")({
						Name = "DisplayName",
						LayoutOrder = 2,
						Size = UDim2.fromScale(0, 1),
						BackgroundTransparency = 1,
						Text = props.DisplayName,
						TextSize = PlayerListTheme.TextSize,
						TextColor3 = PlayerListTheme.TextColor,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
						FontFace = PlayerListTheme.Font,

						-- Takes the width the Title leaves, and truncates within it
						[Children] = scope:New("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }),
					}),
				},
			}),
			statLabels,
		},
	}) :: TextButton
	return row
end

return Module
