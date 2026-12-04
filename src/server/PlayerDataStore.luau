--!strict

--[[
	The one writer of each Player's private replicated data. It mirrors their
	profile into a Replica that only they receive, and updates it whenever
	ProfileService reports a change. Clients only read it.

	The Replica is created once the profile loads and sent once the client has
	asked Replica for its data, whichever comes last.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ReplicaServer = require(ServerScriptService.ReplicaServer)

local PlayerDataState = require(ReplicatedStorage.Shared.PlayerDataState)
local PlayerService = require(script.Parent.PlayerService)
local ProfileService = require(script.Parent.ProfileService)

local token = ReplicaServer.Token(PlayerDataState.Token)

local Module = {}

local replicas: { [Player]: ReplicaServer.Replica? } = {}
-- Kept apart from the Replica so FreeSpinService can set it before the
-- Replica exists
local nextFreeSpinTimes: { [Player]: number? } = {}

-- Copies, never the profile's own tables, so later profile changes are only
-- seen when they are replicated
local function buildData(player: Player): PlayerDataState.Data?
	local data = ProfileService.getData(player)
	if data == nil then
		return nil
	end
	return {
		Coins = data.Coins,
		FreeSpins = data.FreeSpins,
		NextFreeSpinAt = nextFreeSpinTimes[player],
		OwnedCosmetics = table.clone(data.Cosmetics.Owned),
		EquippedCosmetics = table.clone(data.Cosmetics.Equipped),
		Titles = table.clone(data.Titles),
		EquippedTitle = data.EquippedTitle,
	}
end

-- The replicated tables are flat, so comparing one level is enough
local function isShallowEqual(a: { [string]: unknown }, b: { [string]: unknown }): boolean
	for key, value in a do
		if b[key] ~= value then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function setIfChanged(replica: ReplicaServer.Replica, key: PlayerDataState.Key, value: unknown)
	local current = replica.Data[key]
	local isUnchanged = if type(value) == "table" and type(current) == "table"
		then isShallowEqual(current, value :: { [string]: unknown })
		else current == value
	if not isUnchanged then
		replica:Set({ key }, value)
	end
end

local function trySubscribe(player: Player)
	local replica = replicas[player]
	if replica ~= nil and ReplicaServer.ReadyPlayers[player] == true then
		replica:Subscribe(player)
	end
end

local function onProfileLoaded(player: Player)
	local data = buildData(player)
	if data == nil or replicas[player] ~= nil then
		return
	end
	replicas[player] = ReplicaServer.New({
		Token = token,
		Data = data,
	})
	trySubscribe(player)
end

-- Sends only what changed; the tables are small, so a changed one is sent
-- whole
local function onDataChanged(player: Player)
	local replica = replicas[player]
	local data = buildData(player)
	if replica == nil or data == nil then
		return
	end

	setIfChanged(replica, "Coins", data.Coins)
	setIfChanged(replica, "FreeSpins", data.FreeSpins)
	setIfChanged(replica, "EquippedTitle", data.EquippedTitle)
	setIfChanged(replica, "OwnedCosmetics", data.OwnedCosmetics)
	setIfChanged(replica, "EquippedCosmetics", data.EquippedCosmetics)
	setIfChanged(replica, "Titles", data.Titles)
end

local function onPlayerLeaving(player: Player)
	nextFreeSpinTimes[player] = nil
	local replica = replicas[player]
	replicas[player] = nil
	if replica ~= nil then
		replica:Destroy()
	end
end

--[[
	Sets when the Player's next Free Spin is earned, in server time, or nil
	while they hold the maximum.
]]
function Module.setNextFreeSpinAt(player: Player, time: number?)
	nextFreeSpinTimes[player] = time
	local replica = replicas[player]
	if replica ~= nil and replica.Data.NextFreeSpinAt ~= time then
		replica:Set({ "NextFreeSpinAt" }, time)
	end
end

function Module.init() end

function Module.start()
	ProfileService.ProfileLoaded:Connect(onProfileLoaded)
	ProfileService.DataChanged:Connect(onDataChanged)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
	ReplicaServer.NewReadyPlayer:Connect(trySubscribe)
end

return Module
