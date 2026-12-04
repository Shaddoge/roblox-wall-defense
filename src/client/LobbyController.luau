--!strict

--[[
	The Lobby panel: a Coins counter and the Inventory button in the
	left-edge column, above the Auto Queue toggle. It shows only in the
	Lobby, where the Free Battle buttons that share the column are hidden,
	and entering Free Battle or a Match closes any open window.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local InventoryWindow = require(script.Parent.InventoryWindow)
local LobbyTheme = require(script.Parent.LobbyTheme)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local PlayerDataController = require(script.Parent.PlayerDataController)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent
local peek = Fusion.peek

-- Keep in sync with BUTTON_SPACING in FreeBattleController
local BUTTON_SPACING = 8
-- Above the HUD and player list, below the profile window
local WINDOW_DISPLAY_ORDER = 8

type WindowName = "Inventory"

local Module = {}

local player = Players.LocalPlayer

local function isInLobby(): boolean
	return player:GetAttribute(PlayerAttributes.InFreeBattle) ~= true
		and player:GetAttribute(PlayerAttributes.Team) == nil
end

local function createColumnButton(
	scope: Fusion.Scope<typeof(Fusion)>,
	text: string,
	order: number,
	onActivated: () -> ()
)
	return scope:New("TextButton")({
		Name = text,
		Size = LobbyTheme.ColumnButtonSize,
		LayoutOrder = order,
		BackgroundColor3 = LobbyTheme.ColumnButtonColor,
		Text = text,
		TextColor3 = LobbyTheme.TextColor,
		TextSize = LobbyTheme.ColumnTextSize,
		FontFace = LobbyTheme.BoldFont,
		AutoButtonColor = true,

		[OnEvent("Activated")] = onActivated,

		[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
	}) :: TextButton
end

local function buildPanelAsync()
	local playerGui = player:WaitForChild("PlayerGui")

	local scope = Fusion.scoped(Fusion)
	local isVisible: Fusion.Value<boolean> = scope:Value(isInLobby())
	local openWindow: Fusion.Value<WindowName?> = scope:Value(nil :: WindowName?)

	local function refreshVisible()
		local inLobby = isInLobby()
		isVisible:set(inLobby)
		if not inLobby then
			openWindow:set(nil)
		end
	end
	table.insert(scope, player:GetAttributeChangedSignal(PlayerAttributes.InFreeBattle):Connect(refreshVisible))
	table.insert(scope, player:GetAttributeChangedSignal(PlayerAttributes.Team):Connect(refreshVisible))

	-- A second press on the open window's button closes it
	local function toggleWindow(name: WindowName)
		openWindow:set(if peek(openWindow) == name then nil else name)
	end
	local function closeWindow()
		openWindow:set(nil)
	end

	scope:New("ScreenGui")({
		Name = "LobbyPanel",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = isVisible,
		Parent = playerGui,

		[Children] = scope:New("Frame")({
			Name = "Column",
			-- Bottom edge just above the Auto Queue toggle, which starts at
			-- middle height in the same column
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 0.5, -BUTTON_SPACING),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,

			[Children] = {
				scope:New("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, BUTTON_SPACING),
				}),
				scope:New("TextLabel")({
					Name = "Coins",
					Size = LobbyTheme.ColumnButtonSize,
					LayoutOrder = 1,
					BackgroundColor3 = LobbyTheme.WindowColor,
					BackgroundTransparency = 0.3,
					Text = scope:Computed(function(use)
						local coins = use(PlayerDataController.DisplayedCoins)
						return if coins ~= nil then `Coins: {coins}` else "Coins: -"
					end),
					TextColor3 = LobbyTheme.TextColor,
					TextSize = LobbyTheme.ColumnTextSize,
					FontFace = LobbyTheme.BoldFont,

					[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				}),
				createColumnButton(scope, "Inventory", 2, function()
					toggleWindow("Inventory")
				end),
			},
		}),
	})

	scope:New("ScreenGui")({
		Name = "LobbyWindows",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		DisplayOrder = WINDOW_DISPLAY_ORDER,
		Enabled = scope:Computed(function(use)
			return use(openWindow) ~= nil
		end),
		Parent = playerGui,

		[Children] = {
			InventoryWindow.new(scope, {
				Data = PlayerDataController.Data,
				IsOpen = scope:Computed(function(use)
					return use(openWindow) == "Inventory"
				end),
				OnClose = closeWindow,
			}),
		},
	})
end

function Module.init() end

function Module.start()
	task.spawn(buildPanelAsync)
end

return Module
