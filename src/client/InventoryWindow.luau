--!strict

--[[
	The Inventory window: a Cosmetics tab with one section per Slot, and a
	Titles tab. Each lists what the Player owns plus None; picking one asks the
	server to equip it, and the outline follows once the server confirms
	through the PlayerData Replica.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local CosmeticCatalog = require(ReplicatedStorage.Shared.CosmeticCatalog)
local LobbyTheme = require(script.Parent.LobbyTheme)
local LobbyUi = require(script.Parent.LobbyUi)
local PlayerDataState = require(ReplicatedStorage.Shared.PlayerDataState)
local Titles = require(ReplicatedStorage.Shared.Titles)

local Children = Fusion.Children

-- Keep in sync with REQUEST_COOLDOWN_SECONDS in InventoryService, so the
-- client never sends a request the server would drop
local REQUEST_COOLDOWN_SECONDS = 0.25
local TAB_WIDTH = 140

type Scope = Fusion.Scope<typeof(Fusion)>
type Tab = "Cosmetics" | "Titles"

export type Props = {
	Data: Fusion.StateObject<PlayerDataState.Data?>,
	IsOpen: Fusion.UsedAs<boolean>,
	OnClose: () -> (),
}

local Module = {}

local rarityColors: { [string]: Color3 } = {}
local rarityNames: { [string]: string } = {}
for _, rarity in CosmeticCatalog.Rarities do
	rarityColors[rarity.Id] = rarity.Color
	rarityNames[rarity.Id] = rarity.DisplayName
end

-- Two items per line, so phones still fit the names
local function createItemGrid(scope: Scope, layoutOrder: number, items: Fusion.Child)
	return scope:New("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = layoutOrder,
		BackgroundTransparency = 1,

		[Children] = {
			scope:New("UIGridLayout")({
				CellSize = UDim2.new(0.5, -4, 0, LobbyTheme.ItemHeight),
				CellPadding = UDim2.fromOffset(8, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			items,
		},
	})
end

function Module.new(scope: Scope, props: Props): Frame
	local remotes = ReplicatedStorage.Shared:WaitForChild("Remotes")
	local equipCosmetic = remotes:WaitForChild("EquipCosmetic") :: RemoteEvent
	local unequipCosmetic = remotes:WaitForChild("UnequipCosmetic") :: RemoteEvent
	local equipTitle = remotes:WaitForChild("EquipTitle") :: RemoteEvent

	local tab: Fusion.Value<Tab> = scope:Value("Cosmetics" :: Tab)
	local requestCooldown = Cooldown.new(REQUEST_COOLDOWN_SECONDS)

	local function send(remote: RemoteEvent, value: string)
		if requestCooldown:TryUse() then
			remote:FireServer(value)
		end
	end

	local function createTabButton(name: Tab, order: number)
		return LobbyUi.button(scope, {
			Text = name,
			Size = UDim2.fromOffset(TAB_WIDTH, LobbyTheme.ItemHeight),
			LayoutOrder = order,
			Color = scope:Computed(function(use)
				return if use(tab) == name then LobbyTheme.SelectedColor else LobbyTheme.ItemColor
			end),
			IsSelected = scope:Computed(function(use)
				return use(tab) == name
			end),
			OnActivated = function()
				tab:set(name)
			end,
		})
	end

	local slotSections = {}
	for index, slot in CosmeticCatalog.Slots do
		local items = scope:Computed(function(use, itemScope: Scope)
			local data = use(props.Data)
			local equipped = if data ~= nil then data.EquippedCosmetics[slot.Id] else nil
			local buttons = {
				LobbyUi.button(itemScope, {
					Text = "None",
					LayoutOrder = 0,
					IsSelected = equipped == nil,
					OnActivated = function()
						send(unequipCosmetic, slot.Id)
					end,
				}),
			}
			for order, cosmetic in CosmeticCatalog.Cosmetics do
				if cosmetic.Slot ~= slot.Id or data == nil or not data.OwnedCosmetics[cosmetic.Id] then
					continue
				end
				local button = LobbyUi.button(itemScope, {
					Text = `{cosmetic.DisplayName} ({rarityNames[cosmetic.Rarity]})`,
					LayoutOrder = order,
					IsSelected = equipped == cosmetic.Id,
					OnActivated = function()
						send(equipCosmetic, cosmetic.Id)
					end,
				})
				button.TextColor3 = rarityColors[cosmetic.Rarity]
				table.insert(buttons, button)
			end
			return buttons
		end)
		table.insert(slotSections, LobbyUi.section(scope, slot.DisplayName, index, createItemGrid(scope, 1, items)))
	end

	local titleItems = scope:Computed(function(use, itemScope: Scope)
		local data = use(props.Data)
		local equipped = if data ~= nil then data.EquippedTitle else ""
		local buttons = {
			LobbyUi.button(itemScope, {
				Text = "None",
				LayoutOrder = 0,
				IsSelected = equipped == "",
				OnActivated = function()
					send(equipTitle, "")
				end,
			}),
		}
		if data ~= nil then
			local titleIds = {}
			for titleId in data.Titles do
				table.insert(titleIds, titleId)
			end
			table.sort(titleIds)
			for order, titleId in titleIds do
				table.insert(
					buttons,
					LobbyUi.button(itemScope, {
						Text = Titles.getDisplayName(titleId),
						LayoutOrder = order,
						IsSelected = equipped == titleId,
						OnActivated = function()
							send(equipTitle, titleId)
						end,
					})
				)
			end
		end
		return buttons
	end)

	local cosmeticsTab = scope:New("Frame")({
		Name = "CosmeticsTab",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Visible = scope:Computed(function(use)
			return use(tab) == "Cosmetics"
		end),

		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 10),
			}),
			slotSections,
		},
	})

	local titlesTab = scope:New("Frame")({
		Name = "TitlesTab",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		Visible = scope:Computed(function(use)
			return use(tab) == "Titles"
		end),

		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 10),
			}),
			LobbyUi.section(scope, "Titles", 1, createItemGrid(scope, 1, titleItems)),
			LobbyUi.label(scope, {
				Text = "Earn Titles from the weekly Leaderboards and Login Days.",
				Color = LobbyTheme.MutedTextColor,
				LayoutOrder = 2,
			}),
		},
	})

	return LobbyUi.window(scope, {
		Name = "InventoryWindow",
		Title = "Inventory",
		IsOpen = props.IsOpen,
		OnClose = props.OnClose,
		Content = {
			scope:New("Frame")({
				Name = "Tabs",
				Size = UDim2.new(1, 0, 0, LobbyTheme.ItemHeight),
				LayoutOrder = 1,
				BackgroundTransparency = 1,

				[Children] = {
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					}),
					createTabButton("Cosmetics", 1),
					createTabButton("Titles", 2),
				},
			}),
			cosmeticsTab,
			titlesTab,
		},
	})
end

return Module
