--!strict

--[[
	Handles Players' requests to equip and unequip Cosmetics and Titles. The
	ownership and Slot checks live in ProfileService; this service validates
	what the client sent and how often.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local PlayerService = require(script.Parent.PlayerService)
local ProfileService = require(script.Parent.ProfileService)

local Remotes = ReplicatedStorage.Shared.Remotes
local EquipCosmetic = Remotes.EquipCosmetic :: RemoteEvent
local UnequipCosmetic = Remotes.UnequipCosmetic :: RemoteEvent
local EquipTitle = Remotes.EquipTitle :: RemoteEvent

local REQUEST_COOLDOWN_SECONDS = 0.25
-- Longer than any id this template uses; stops oversized strings early
local MAX_ID_LENGTH = 100

local Module = {}

local cooldowns: { [Player]: Cooldown.Cooldown? } = {}

local function canRequest(player: Player): boolean
	local cooldown = cooldowns[player] or Cooldown.new(REQUEST_COOLDOWN_SECONDS)
	cooldowns[player] = cooldown
	return cooldown:TryUse()
end

local function isId(value: unknown): boolean
	return typeof(value) == "string" and #value > 0 and #value <= MAX_ID_LENGTH
end

local function onEquipCosmeticRequested(player: Player, cosmeticId: unknown)
	if not isId(cosmeticId) or not canRequest(player) then
		return
	end
	ProfileService.equipCosmetic(player, cosmeticId :: string)
end

local function onUnequipCosmeticRequested(player: Player, slot: unknown)
	if not isId(slot) or not canRequest(player) then
		return
	end
	ProfileService.unequipCosmetic(player, slot :: string)
end

-- An empty id unequips the Title
local function onEquipTitleRequested(player: Player, titleId: unknown)
	if typeof(titleId) ~= "string" or #titleId > MAX_ID_LENGTH or not canRequest(player) then
		return
	end
	ProfileService.equipTitle(player, if titleId == "" then nil else titleId)
end

local function onPlayerLeaving(player: Player)
	cooldowns[player] = nil
end

function Module.init() end

function Module.start()
	EquipCosmetic.OnServerEvent:Connect(onEquipCosmeticRequested)
	UnequipCosmetic.OnServerEvent:Connect(onUnequipCosmeticRequested)
	EquipTitle.OnServerEvent:Connect(onEquipTitleRequested)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
