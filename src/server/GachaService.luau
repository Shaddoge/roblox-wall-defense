--!strict

--[[
	Runs Gacha draws, entirely on the server. A draw takes the Pack's price,
	picks a Rarity with the Pack's odds and then one of its items of that
	Rarity by Weight, and grants it, or refunds the Rarity's duplicate Coins
	when the Player already owns it. Every step runs without yielding, so a
	draw is one step that another request can never interleave with.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local GachaConfig = require(ReplicatedStorage.Shared.GachaConfig)
local GachaStation = require(ReplicatedStorage.Shared.GachaStation)
local LobbyResults = require(ReplicatedStorage.Shared.LobbyResults)
local Odds = require(ReplicatedStorage.Shared.Odds)
local PlayerService = require(script.Parent.PlayerService)
local ProfileService = require(script.Parent.ProfileService)

local DrawGacha = ReplicatedStorage.Shared.Remotes.DrawGacha :: RemoteFunction

local REQUEST_COOLDOWN_SECONDS = 1
-- Reach beyond the prompt's distance, for the Player's movement and latency
-- between pressing it and the request arriving
local STATION_DISTANCE_SLACK = 6

local FAILED: LobbyResults.DrawResult = { Success = false }

local Module = {}

local cooldowns: { [Player]: Cooldown.Cooldown? } = {}
local random = Random.new()

--[[
	Draws once from the Pack for the Player. Returns what they received, or a
	failure with nothing changed when they cannot afford it or their profile
	is not loaded.
]]
function Module.draw(player: Player, pack: GachaConfig.Pack): LobbyResults.DrawResult
	if not ProfileService.trySpendCoins(player, pack.Price) then
		return FAILED
	end

	local odds = Odds.pick(pack.Rarities, random)
	local item = Odds.pickByWeight(GachaConfig.getItemsByRarity(pack, odds.Rarity), random)

	if ProfileService.ownsCosmetic(player, item.CosmeticId) then
		if odds.DuplicateRefund > 0 then
			ProfileService.addCoins(player, odds.DuplicateRefund)
		end
		return { Success = true, CosmeticId = item.CosmeticId, IsDuplicate = true, Refund = odds.DuplicateRefund }
	end

	if not ProfileService.grantCosmetic(player, item.CosmeticId) then
		-- The grant failed after the Coins were taken, so return them
		ProfileService.addCoins(player, pack.Price)
		return FAILED
	end
	return { Success = true, CosmeticId = item.CosmeticId, IsDuplicate = false, Refund = 0 }
end

local function isNearStation(player: Player, packId: string): boolean
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return false
	end

	local maxDistance = GachaStation.PromptDistance + STATION_DISTANCE_SLACK
	for _, station in CollectionService:GetTagged(GachaStation.Tag) do
		local base = station:FindFirstChild("Base")
		if
			station:GetAttribute(GachaStation.PackAttribute) == packId
			and base ~= nil
			and base:IsA("BasePart")
			and (base.Position - root.Position).Magnitude <= maxDistance
		then
			return true
		end
	end
	return false
end

local function onDrawRequested(player: Player, packId: unknown): LobbyResults.DrawResult
	local cooldown = cooldowns[player] or Cooldown.new(REQUEST_COOLDOWN_SECONDS)
	cooldowns[player] = cooldown
	if not cooldown:TryUse() or typeof(packId) ~= "string" then
		return FAILED
	end

	local pack = GachaConfig.get(packId)
	if pack == nil or not isNearStation(player, packId) then
		return FAILED
	end
	return Module.draw(player, pack)
end

local function onPlayerLeaving(player: Player)
	cooldowns[player] = nil
end

function Module.init() end

function Module.start()
	DrawGacha.OnServerInvoke = onDrawRequested
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
