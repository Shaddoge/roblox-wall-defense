--!strict

--[[
	The profile window: a centered panel with a Player's headshot, names and
	saved Stats, opened from the player list. It follows their Stats live and
	closes when they leave the server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local PlayerListTheme = require(script.Parent.PlayerListTheme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent
local peek = Fusion.peek

local STAT_CELL_HEIGHT = 56
local CLOSE_BUTTON_SIZE = 36
local MISSING_STAT_TEXT = "-"

type StatCell = {
	Label: string,
	Attribute: string,
}

-- In display order, two per line
local STAT_CELLS: { StatCell } = {
	{ Label = "Solo Wins", Attribute = PlayerAttributes.SoloWins },
	{ Label = "Team Wins", Attribute = PlayerAttributes.TeamWins },
	{ Label = "Win Streak", Attribute = PlayerAttributes.WinStreak },
	{ Label = "Goals", Attribute = PlayerAttributes.Goals },
}

local Module = {}

-- Set once the window is built; until then open() only remembers the Player
local showPlayer: ((Player?) -> ())? = nil
local pendingPlayer: Player? = nil

local function createStatCell(
	scope: Fusion.Scope<typeof(Fusion)>,
	cell: StatCell,
	text: Fusion.Value<string>,
	order: number
)
	return scope:New("Frame")({
		LayoutOrder = order,
		BackgroundColor3 = PlayerListTheme.MenuButtonColor,

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			scope:New("TextLabel")({
				Name = "Value",
				Size = UDim2.fromScale(1, 0.6),
				BackgroundTransparency = 1,
				Text = text,
				TextSize = PlayerListTheme.TextSize + 4,
				TextColor3 = PlayerListTheme.TextColor,
				FontFace = PlayerListTheme.HeaderFont,
			}),
			scope:New("TextLabel")({
				Name = "Label",
				Position = UDim2.fromScale(0, 0.55),
				Size = UDim2.fromScale(1, 0.4),
				BackgroundTransparency = 1,
				Text = cell.Label,
				TextSize = PlayerListTheme.TextSize - 4,
				TextColor3 = PlayerListTheme.MutedTextColor,
				FontFace = PlayerListTheme.Font,
			}),
		},
	})
end

local function buildWindowAsync()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local scope = Fusion.scoped(Fusion)
	local shownPlayer: Fusion.Value<Player?> = scope:Value(nil)

	local statTexts: { Fusion.Value<string> } = {}
	for _ in STAT_CELLS do
		table.insert(statTexts, scope:Value(MISSING_STAT_TEXT))
	end

	local function refreshStats()
		local player = peek(shownPlayer)
		for index, cell in STAT_CELLS do
			local value = if player ~= nil then player:GetAttribute(cell.Attribute) else nil
			statTexts[index]:set(if typeof(value) == "number" then tostring(value) else MISSING_STAT_TEXT)
		end
	end

	local attributeConnection: RBXScriptConnection? = nil
	local function show(player: Player?)
		if attributeConnection ~= nil then
			attributeConnection:Disconnect()
			attributeConnection = nil
		end
		shownPlayer:set(player)
		if player ~= nil then
			attributeConnection = player.AttributeChanged:Connect(refreshStats)
		end
		refreshStats()
	end
	table.insert(scope, function()
		show(nil)
	end)

	table.insert(
		scope,
		Players.PlayerRemoving:Connect(function(player)
			if peek(shownPlayer) == player then
				show(nil)
			end
		end)
	)

	local statCells = {}
	for index, cell in STAT_CELLS do
		table.insert(statCells, createStatCell(scope, cell, statTexts[index], index))
	end

	local headshotSize = PlayerListTheme.ProfileHeadshotSize

	scope:New("ScreenGui")({
		Name = "ProfileWindow",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		-- Above the HUD and the player list
		DisplayOrder = 10,
		Enabled = scope:Computed(function(use)
			return use(shownPlayer) ~= nil
		end),
		Parent = playerGui,

		[Children] = scope:New("Frame")({
			Name = "Panel",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(PlayerListTheme.ProfileWidth, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = PlayerListTheme.PanelColor,
			BackgroundTransparency = 0.05,

			[Children] = {
				scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				scope:New("UIPadding")({
					PaddingTop = UDim.new(0, 16),
					PaddingBottom = UDim.new(0, 16),
					PaddingLeft = UDim.new(0, 16),
					PaddingRight = UDim.new(0, 16),
				}),
				-- Beside the content frame rather than in its list, so it stays
				-- pinned to the corner
				scope:New("TextButton")({
					Name = "Close",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromOffset(CLOSE_BUTTON_SIZE, CLOSE_BUTTON_SIZE),
					BackgroundColor3 = PlayerListTheme.MenuButtonColor,
					Text = "X",
					TextSize = PlayerListTheme.TextSize,
					TextColor3 = PlayerListTheme.TextColor,
					FontFace = PlayerListTheme.HeaderFont,
					ZIndex = 2,

					[OnEvent("Activated")] = function()
						show(nil)
					end,

					[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
				}),
				scope:New("Frame")({
					Name = "Content",
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,

					[Children] = {
						scope:New("UIListLayout")({
							FillDirection = Enum.FillDirection.Vertical,
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 8),
						}),
						scope:New("ImageLabel")({
							Name = "Headshot",
							LayoutOrder = 1,
							Size = UDim2.fromOffset(headshotSize, headshotSize),
							BackgroundColor3 = PlayerListTheme.MenuButtonColor,
							Image = scope:Computed(function(use)
								local player = use(shownPlayer)
								return if player ~= nil
									then `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`
									else ""
							end),

							[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
						}),
						scope:New("TextLabel")({
							Name = "DisplayName",
							LayoutOrder = 2,
							Size = UDim2.new(1, 0, 0, 26),
							BackgroundTransparency = 1,
							Text = scope:Computed(function(use)
								local player = use(shownPlayer)
								return if player ~= nil then player.DisplayName else ""
							end),
							TextSize = PlayerListTheme.TextSize + 4,
							TextColor3 = PlayerListTheme.TextColor,
							TextTruncate = Enum.TextTruncate.AtEnd,
							FontFace = PlayerListTheme.HeaderFont,
						}),
						scope:New("TextLabel")({
							Name = "Username",
							LayoutOrder = 3,
							Size = UDim2.new(1, 0, 0, 20),
							BackgroundTransparency = 1,
							Text = scope:Computed(function(use)
								local player = use(shownPlayer)
								return if player ~= nil then `@{player.Name}` else ""
							end),
							TextSize = PlayerListTheme.TextSize - 2,
							TextColor3 = PlayerListTheme.MutedTextColor,
							TextTruncate = Enum.TextTruncate.AtEnd,
							FontFace = PlayerListTheme.Font,
						}),
						scope:New("Frame")({
							Name = "Stats",
							LayoutOrder = 4,
							Size = UDim2.fromScale(1, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
							BackgroundTransparency = 1,

							[Children] = {
								scope:New("UIGridLayout")({
									CellSize = UDim2.new(0.5, -4, 0, STAT_CELL_HEIGHT),
									CellPadding = UDim2.fromOffset(8, 8),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								statCells,
							},
						}),
					},
				}),
			},
		}),
	})

	showPlayer = show
	show(pendingPlayer)
	pendingPlayer = nil
end

--[[
	Opens the window on a Player's profile, replacing any profile already
	shown. Passing nil closes it.
]]
function Module.open(player: Player?)
	local open = showPlayer
	if open ~= nil then
		open(player)
	else
		pendingPlayer = player
	end
end

function Module.init() end

function Module.start()
	task.spawn(buildWindowAsync)
end

return Module
