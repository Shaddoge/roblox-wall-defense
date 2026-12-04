--!strict

--[[
	The Gacha stations in the Lobby. Each station gets, on this client only,
	a popup (GachaPopup) with its Pack's items and their chances, shown while
	the Player is near, and a prompt to buy. The server decides the draw and
	checks the Player stands at a station for that Pack; the popup then names
	what was won or the Coins refunded.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local CosmeticCatalog = require(ReplicatedStorage.Shared.CosmeticCatalog)
local GachaConfig = require(ReplicatedStorage.Shared.GachaConfig)
local GachaPopup = require(script.Parent.GachaPopup)
local GachaStation = require(ReplicatedStorage.Shared.GachaStation)
local LobbyResults = require(ReplicatedStorage.Shared.LobbyResults)
local PlayerDataController = require(script.Parent.PlayerDataController)

local OnEvent = Fusion.OnEvent
local peek = Fusion.peek

-- Keep in sync with REQUEST_COOLDOWN_SECONDS in GachaService
local REQUEST_COOLDOWN_SECONDS = 1
-- The shortest "Opening..." moment before the result shows
local REVEAL_SECONDS = 1.5
local RESULT_SECONDS = 4

type Scope = Fusion.Scope<typeof(Fusion)>

local Module = {}

-- Cleans up each set-up station's popup, prompt and connections
local stationScopes: { [Instance]: Scope } = {}

local function describeDraw(result: LobbyResults.DrawResult): string
	if not result.Success then
		return "The draw did not go through. Try again."
	end
	local cosmetic = CosmeticCatalog.get(result.CosmeticId)
	local name = if cosmetic ~= nil then cosmetic.DisplayName else result.CosmeticId
	local rarity = if cosmetic ~= nil then cosmetic.Rarity else ""
	if result.IsDuplicate then
		return `Duplicate {name} ({rarity}): +{result.Refund} Coins`
	end
	return `You got {name} ({rarity})!`
end

local function setUpStationAsync(station: Instance)
	local base = station:WaitForChild("Base") :: BasePart
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	if station.Parent == nil then
		return
	end

	local packId = station:GetAttribute(GachaStation.PackAttribute)
	local pack = if typeof(packId) == "string" then GachaConfig.get(packId) else nil
	if pack == nil then
		warn(`Gacha station {station:GetFullName()} names no Pack in GachaConfig: {packId}`)
		return
	end

	local drawGacha = ReplicatedStorage.Shared:WaitForChild("Remotes"):WaitForChild("DrawGacha") :: RemoteFunction
	local requestCooldown = Cooldown.new(REQUEST_COOLDOWN_SECONDS)

	local scope = Fusion.scoped(Fusion)
	stationScopes[station] = scope
	local isOpening: Fusion.Value<boolean> = scope:Value(false)
	-- Shown in the status line in place of the usual text until it expires
	local message: Fusion.Value<string?> = scope:Value(nil :: string?)
	local messageToken = 0

	local function showMessage(text: string)
		messageToken += 1
		local token = messageToken
		message:set(text)
		task.delay(RESULT_SECONDS, function()
			if token == messageToken and stationScopes[station] == scope then
				message:set(nil)
			end
		end)
	end

	local canAfford = scope:Computed(function(use)
		local data = use(PlayerDataController.Data)
		return data ~= nil and data.Coins >= pack.Price
	end)

	local function drawAsync()
		isOpening:set(true)
		local releaseCoins = PlayerDataController.holdCoins()
		local startedAt = os.clock()
		local success, response = pcall(function()
			return drawGacha:InvokeServer(pack.Id)
		end)
		local remaining = REVEAL_SECONDS - (os.clock() - startedAt)
		if remaining > 0 then
			task.wait(remaining)
		end

		if stationScopes[station] == scope then
			local result = (if success then response else { Success = false }) :: LobbyResults.DrawResult
			showMessage(describeDraw(result))
			isOpening:set(false)
		end
		releaseCoins()
	end

	local function onTriggered()
		if peek(isOpening) or not requestCooldown:TryUse() then
			return
		end
		if peek(canAfford) then
			task.spawn(drawAsync)
		else
			local data = peek(PlayerDataController.Data)
			local missing = pack.Price - (if data ~= nil then data.Coins else 0)
			showMessage(`You need {missing} more Coins`)
		end
	end

	local isNear: Fusion.Value<boolean> = scope:Value(false)
	table.insert(
		scope,
		RunService.Heartbeat:Connect(function()
			local character = Players.LocalPlayer.Character
			local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
			isNear:set(
				root ~= nil
					and root:IsA("BasePart")
					and (root.Position - base.Position).Magnitude <= GachaStation.PopupDistance
			)
		end)
	)

	GachaPopup.new(scope, {
		Pack = pack,
		Adornee = base,
		IsVisible = isNear,
		Parent = playerGui,
		Status = scope:Computed(function(use)
			local data = use(PlayerDataController.Data)
			if data == nil then
				return ""
			elseif use(isOpening) then
				return "Opening..."
			end
			local text = use(message)
			if text ~= nil then
				return text
			end
			return if use(canAfford) then "Duplicates refund Coins" else "Not enough Coins"
		end),
	})

	scope:New("ProximityPrompt")({
		ObjectText = pack.DisplayName,
		ActionText = scope:Computed(function(use)
			return if use(canAfford) then `Buy ({pack.Price} Coins)` else `Need {pack.Price} Coins`
		end),
		HoldDuration = 0,
		MaxActivationDistance = GachaStation.PromptDistance,
		RequiresLineOfSight = false,
		Enabled = scope:Computed(function(use)
			return use(PlayerDataController.Data) ~= nil and not use(isOpening)
		end),
		Parent = base,

		[OnEvent("Triggered")] = onTriggered,
	})
end

local function onStationAdded(station: Instance)
	if stationScopes[station] == nil then
		task.spawn(setUpStationAsync, station)
	end
end

-- Also runs when a station streams out; it is set up again when it streams in
local function onStationRemoved(station: Instance)
	local scope = stationScopes[station]
	if scope ~= nil then
		stationScopes[station] = nil
		Fusion.doCleanup(scope)
	end
end

function Module.init() end

function Module.start()
	CollectionService:GetInstanceAddedSignal(GachaStation.Tag):Connect(onStationAdded)
	CollectionService:GetInstanceRemovedSignal(GachaStation.Tag):Connect(onStationRemoved)
	for _, station in CollectionService:GetTagged(GachaStation.Tag) do
		onStationAdded(station)
	end
end

return Module
