--!strict

--[[
	Replaces Roblox's player list with one that shows saved Wins and Goals. It
	sits in the top right like the default. A player icon button in the top
	bar, or Tab, shows and hides the whole list, and it starts hidden on touch
	devices as Roblox's does. The Goal feed reads its height to sit just below
	it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage.Packages.fusion)
local Signal = require(ReplicatedStorage.Packages.signal)

local PlayerActionMenu = require(script.Parent.PlayerActionMenu)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local PlayerListRow = require(script.Parent.PlayerListRow)
local PlayerListTheme = require(script.Parent.PlayerListTheme)
local PlayerListToggleButton = require(script.Parent.PlayerListToggleButton)
local ProfileWindowController = require(script.Parent.ProfileWindowController)
local Titles = require(ReplicatedStorage.Shared.Titles)

local Children = Fusion.Children
local peek = Fusion.peek

local EDGE_OFFSET = 12
local MENU_GAP = 8
-- Shown while a Player's profile has not loaded yet
local MISSING_STAT_TEXT = "-"

type Column = {
	Label: string,
	Attribute: string,
}

-- In display order; rows sort by the first column, then the next
local COLUMNS: { Column } = {
	{ Label = "Wins", Attribute = PlayerAttributes.Wins },
	{ Label = "Goals", Attribute = PlayerAttributes.Goals },
}

local Module = {
	HeightChanged = Signal.new() :: Signal.Signal<number>,
}

local localPlayer = Players.LocalPlayer
local height = 0

local function readStat(player: Player, column: Column): number?
	local value = player:GetAttribute(column.Attribute)
	return if typeof(value) == "number" then value else nil
end

local function comesBefore(a: Player, b: Player): boolean
	for _, column in COLUMNS do
		local aValue = readStat(a, column) or -1
		local bValue = readStat(b, column) or -1
		if aValue ~= bValue then
			return aValue > bValue
		end
	end
	return a.DisplayName:lower() < b.DisplayName:lower()
end

-- Roblox's friends and block lists can fail to load; either then reads as no
local function isFriendAsync(player: Player): boolean
	local success, isFriend = pcall(function()
		return localPlayer:IsFriendsWith(player.UserId)
	end)
	return success and isFriend == true
end

local function isBlocked(player: Player): boolean
	-- Guests, such as Studio test Players, have no block list, and Roblox logs
	-- an error for asking even inside pcall
	if localPlayer.UserId <= 0 then
		return false
	end
	-- Errors until the core scripts have registered the callback
	local success, blockedUserIds = pcall(function()
		return StarterGui:GetCore("GetBlockedUserIds")
	end)
	return success and typeof(blockedUserIds) == "table" and table.find(blockedUserIds, player.UserId) ~= nil
end

local function promptCoreAction(prompt: string, player: Player)
	-- SetCore errors if the prompt is not registered yet, such as just after
	-- joining; the Player can simply try again
	local success, message = pcall(function()
		StarterGui:SetCore(prompt, player)
	end)
	if not success then
		warn(`{prompt} failed: {message}`)
	end
end

local function createHeaderLabel(scope: Fusion.Scope<typeof(Fusion)>, text: string, order: number, width: UDim)
	return scope:New("TextLabel")({
		LayoutOrder = order,
		Size = UDim2.new(width, UDim.new(1, 0)),
		BackgroundTransparency = 1,
		Text = text,
		TextSize = PlayerListTheme.TextSize,
		TextColor3 = if order == 1 then PlayerListTheme.TextColor else PlayerListTheme.MutedTextColor,
		TextXAlignment = if order == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
		FontFace = PlayerListTheme.HeaderFont,
	})
end

local function buildListAsync()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local scope = Fusion.scoped(Fusion)
	local isShown: Fusion.Value<boolean> = scope:Value(UserInputService.PreferredInput ~= Enum.PreferredInput.Touch)
	local players: Fusion.Value<{ Player }> = scope:Value(Players:GetPlayers())
	local ranks: Fusion.Value<{ [Player]: number }> = scope:Value({})
	-- The Player whose row was clicked, while their action menu is open
	local selected: Fusion.Value<Player?> = scope:Value(nil)
	local isSelectedFriend: Fusion.Value<boolean> = scope:Value(false)
	local isSelectedBlocked: Fusion.Value<boolean> = scope:Value(false)
	local menuTop: Fusion.Value<number> = scope:Value(EDGE_OFFSET)

	local function refreshRanks()
		local sorted = Players:GetPlayers()
		table.sort(sorted, comesBefore)
		local newRanks = {}
		for index, player in sorted do
			newRanks[player] = index
		end
		ranks:set(newRanks)
	end

	local function refreshPlayers()
		players:set(Players:GetPlayers())
		refreshRanks()
	end

	-- Assigned once the panel exists
	local reportHeight: () -> () = function() end

	local function closeMenu()
		selected:set(nil)
	end

	local function toggle()
		isShown:set(not peek(isShown))
		closeMenu()
		reportHeight()
	end

	-- Assigned once the panel exists, since the menu lines up with it
	local selectRow: (player: Player, row: TextButton) -> () = function() end

	local function onMenuAction(action: PlayerActionMenu.Action)
		local player = peek(selected)
		closeMenu()
		if player == nil then
			return
		end

		if action == "ViewProfile" then
			ProfileWindowController.open(player)
		elseif action == "Friend" then
			promptCoreAction(if peek(isSelectedFriend) then "PromptUnfriend" else "PromptSendFriendRequest", player)
		elseif action == "Block" then
			promptCoreAction(if peek(isSelectedBlocked) then "PromptUnblockPlayer" else "PromptBlockPlayer", player)
		end
	end

	table.insert(scope, Players.PlayerAdded:Connect(refreshPlayers))
	table.insert(
		scope,
		Players.PlayerRemoving:Connect(function(player)
			if peek(selected) == player then
				closeMenu()
			end
			-- Still in GetPlayers while PlayerRemoving runs
			task.defer(refreshPlayers)
		end)
	)
	table.insert(
		scope,
		UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
			-- Typing Tab in chat or a text box must not toggle the list, and a
			-- click on any button, the menu's included, must not close the menu
			if gameProcessedEvent then
				return
			end
			if input.KeyCode == Enum.KeyCode.Tab then
				toggle()
			elseif
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				closeMenu()
			end
		end)
	)

	local function createRow(_use: Fusion.Use, rowScope: Fusion.Scope<typeof(Fusion)>, player: Player)
		local statTexts = {}
		for _, column in COLUMNS do
			local text: Fusion.Value<string> = rowScope:Value("")
			local function refresh()
				local value = readStat(player, column)
				text:set(if value ~= nil then tostring(value) else MISSING_STAT_TEXT)
			end
			refresh()
			table.insert(
				rowScope,
				player:GetAttributeChangedSignal(column.Attribute):Connect(function()
					refresh()
					refreshRanks()
				end)
			)
			table.insert(statTexts, text)
		end

		local function readTitle(): string?
			local titleId = player:GetAttribute(PlayerAttributes.EquippedTitle)
			return if typeof(titleId) == "string" then Titles.getDisplayName(titleId) else nil
		end
		local title: Fusion.Value<string?> = rowScope:Value(readTitle())
		table.insert(
			rowScope,
			player:GetAttributeChangedSignal(PlayerAttributes.EquippedTitle):Connect(function()
				title:set(readTitle())
			end)
		)

		return PlayerListRow.new(rowScope, {
			DisplayName = player.DisplayName,
			Title = title,
			IsLocalPlayer = player == localPlayer,
			StatTexts = statTexts,
			LayoutOrder = rowScope:Computed(function(innerUse)
				return innerUse(ranks)[player] or 0
			end),
			OnActivated = function(row)
				selectRow(player, row)
			end,
		})
	end

	local headerLabels = {
		createHeaderLabel(scope, "Players", 1, UDim.new(1, -#COLUMNS * PlayerListTheme.ColumnWidth)),
	}
	for index, column in COLUMNS do
		table.insert(
			headerLabels,
			createHeaderLabel(scope, column.Label, index + 1, UDim.new(0, PlayerListTheme.ColumnWidth))
		)
	end

	local panel = scope:New("Frame")({
		Name = "Panel",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -EDGE_OFFSET, 0, EDGE_OFFSET),
		Size = UDim2.fromOffset(PlayerListTheme.Width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = PlayerListTheme.PanelColor,
		BackgroundTransparency = PlayerListTheme.PanelTransparency,
		Visible = isShown,

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			scope:New("Frame")({
				Name = "Header",
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, PlayerListTheme.RowHeight),
				BackgroundColor3 = PlayerListTheme.HeaderColor,
				BackgroundTransparency = 0.2,

				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) }),
					scope:New("UIPadding")({
						PaddingLeft = UDim.new(0, 8),
						PaddingRight = UDim.new(0, 8),
					}),
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						SortOrder = Enum.SortOrder.LayoutOrder,
						VerticalAlignment = Enum.VerticalAlignment.Center,
					}),
					headerLabels,
				},
			}),
			scope:New("Frame")({
				Name = "Rows",
				LayoutOrder = 2,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,

				[Children] = {
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					scope:ForValues(players, createRow),
				},
			}),
		},
	}) :: Frame

	scope:New("ScreenGui")({
		Name = "PlayerList",
		ResetOnSpawn = false,
		-- Above the HUD, whose ScreenGuis keep the default 0, so the action
		-- menu is never drawn under voting or queue panels; below the profile
		-- window
		DisplayOrder = 5,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = playerGui,

		[Children] = {
			panel,
			-- To the left of the list, level with the selected row
			PlayerActionMenu.new(scope, {
				Target = selected,
				IsFriend = isSelectedFriend,
				IsBlocked = isSelectedBlocked,
				Top = menuTop,
				RightOffset = EDGE_OFFSET + PlayerListTheme.Width + MENU_GAP,
				OnAction = onMenuAction,
			}),
		},
	})

	selectRow = function(player, row)
		-- Clicking the open row again closes its menu, like Roblox's list
		if peek(selected) == player then
			closeMenu()
			return
		end

		menuTop:set(row.AbsolutePosition.Y - panel.AbsolutePosition.Y + EDGE_OFFSET)
		isSelectedFriend:set(false)
		isSelectedBlocked:set(isBlocked(player))
		selected:set(player)

		if player ~= localPlayer then
			task.spawn(function()
				local isFriend = isFriendAsync(player)
				-- The menu may have closed or moved to another Player meanwhile
				if peek(selected) == player then
					isSelectedFriend:set(isFriend)
				end
			end)
		end
	end

	-- In the top bar beside Roblox's own buttons, so it stays reachable while
	-- the list is hidden
	scope:New("ScreenGui")({
		Name = "PlayerListToggle",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets,
		Parent = playerGui,

		[Children] = PlayerListToggleButton.new(scope, {
			IsSelected = isShown,
			OnActivated = toggle,
		}),
	})

	reportHeight = function()
		height = if peek(isShown) then panel.AbsoluteSize.Y else 0
		Module.HeightChanged:Fire(height)
	end
	table.insert(scope, panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(reportHeight))
	refreshRanks()
	reportHeight()
end

--[[
	The list's current height in pixels, from the top of its panel, so other
	top-right UI can sit below it.
]]
function Module.getHeight(): number
	return height
end

function Module.init()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end

function Module.start()
	task.spawn(buildListAsync)
end

return Module
