--!strict

--[[
	Loads each Player's saved data with ProfileStore when they join and ends
	the session when they leave. Live Session state (Points, Teams, queue
	membership) never goes here; only what must survive between visits.

	A Player whose profile cannot load, or whose session another server takes
	over, is kicked, so no one plays with data that will not save.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.ServerPackages.profilestore)
local Signal = require(ReplicatedStorage.Packages.signal)

local CosmeticCatalog = require(ReplicatedStorage.Shared.CosmeticCatalog)
local LeaderboardState = require(ReplicatedStorage.Shared.LeaderboardState)
local LoginMilestones = require(ReplicatedStorage.Shared.LoginMilestones)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local PlayerService = require(script.Parent.PlayerService)
local SeasonConfig = require(ReplicatedStorage.Shared.SeasonConfig)
local Titles = require(ReplicatedStorage.Shared.Titles)

local STORE_NAME = "PlayerData"
-- Studio playtests use a mock store that is never saved, so testing can
-- never change a real Player's data even when the place has API access
local USE_MOCK_IN_STUDIO = true

export type Stats = {
	SoloWins: number,
	TeamWins: number,
	WinStreak: number,
	Goals: number,
}

export type StatName = "SoloWins" | "TeamWins" | "WinStreak" | "Goals"

export type ProfileData = {
	Stats: Stats,
	-- The same Stats counted only since the week started; the Win Streak
	-- here is the separate weekly tracker
	Weekly: {
		-- The week number these Stats belong to, see SeasonConfig.getWeekNumber
		Week: number,
		Stats: Stats,
	},
	-- The os.time each Stat last changed, 0 if never. It breaks ties on a
	-- Leaderboard, so the Player who got there first ranks higher
	StatTimes: Stats,
	-- The last week whose Leaderboard Prizes were granted to this Player; 0
	-- until they are first checked
	PrizedWeek: number,
	Coins: number,
	-- Earned and not yet used
	FreeSpins: number,
	-- Title identifiers (Season, Stat and tier, or a milestone), never
	-- display text, so renaming a Stat never changes what Players own
	Titles: { [string]: boolean },
	-- "" when no Title is equipped; ProfileStore cannot keep a nil default
	EquippedTitle: string,
	LoginDays: number,
	-- The day number of the last counted login, see getDayNumber
	LastLoginDay: number,
	Cosmetics: {
		Owned: { [string]: boolean },
		-- Cosmetic Slot name to the equipped Cosmetic's identifier
		Equipped: { [string]: string },
	},
}

local EMPTY_STATS: Stats = {
	SoloWins = 0,
	TeamWins = 0,
	WinStreak = 0,
	Goals = 0,
}

local TEMPLATE: ProfileData = {
	Stats = table.clone(EMPTY_STATS),
	Weekly = {
		Week = 0,
		Stats = table.clone(EMPTY_STATS),
	},
	StatTimes = table.clone(EMPTY_STATS),
	PrizedWeek = 0,
	Coins = 0,
	FreeSpins = 0,
	Titles = {},
	EquippedTitle = "",
	LoginDays = 0,
	LastLoginDay = 0,
	Cosmetics = {
		Owned = {},
		Equipped = {},
	},
}

local Module = {
	-- After the Player's data is ready and their Stats are published
	ProfileLoaded = Signal.new() :: Signal.Signal<Player>,
	-- After any change to a loaded Player's data, so it can be sent to them
	DataChanged = Signal.new() :: Signal.Signal<Player>,
	-- After a Stat's value changes, so rankings can order ties by who got there
	-- first
	StatChanged = Signal.new() :: Signal.Signal<Player, StatName>,
}

local playerStore = ProfileStore.New(STORE_NAME, TEMPLATE)
local store = if USE_MOCK_IN_STUDIO and RunService:IsStudio() then playerStore.Mock else playerStore

local profiles: { [Player]: ProfileStore.Profile<ProfileData>? } = {}

-- Weekly Stats belong to the week they were earned in, so a profile from an
-- earlier week starts this one from zero
local function refreshWeek(data: ProfileData)
	local week = SeasonConfig.getWeekNumber()
	if data.Weekly.Week ~= week then
		data.Weekly.Week = week
		data.Weekly.Stats = table.clone(EMPTY_STATS)
	end
end

local function validateAmount(amount: number, name: string)
	if amount <= 0 or amount % 1 ~= 0 or amount == math.huge then
		error(`{name} must be a positive whole number, got {amount}`)
	end
end

-- Every client reads these for the player list and profile window, like
-- leaderstats
local function publishStats(player: Player, stats: Stats)
	player:SetAttribute(PlayerAttributes.Wins, stats.SoloWins + stats.TeamWins)
	player:SetAttribute(PlayerAttributes.SoloWins, stats.SoloWins)
	player:SetAttribute(PlayerAttributes.TeamWins, stats.TeamWins)
	player:SetAttribute(PlayerAttributes.WinStreak, stats.WinStreak)
	player:SetAttribute(PlayerAttributes.Goals, stats.Goals)
end

-- What other Players see of each other's equipment; nil when nothing is
-- equipped
local function publishEquipped(player: Player, data: ProfileData)
	local title = data.EquippedTitle
	player:SetAttribute(PlayerAttributes.EquippedTitle, if title ~= "" then title else nil)
	for _, slot in CosmeticCatalog.Slots do
		player:SetAttribute(PlayerAttributes.getEquippedCosmetic(slot.Id), data.Cosmetics.Equipped[slot.Id])
	end
end

local function countLogin(data: ProfileData)
	local today = SeasonConfig.getDayNumber()
	if data.LastLoginDay ~= today then
		data.LastLoginDay = today
		data.LoginDays += 1
	end

	-- Checked on every login, so a milestone added later reaches Players who
	-- already passed it
	for _, milestone in LoginMilestones.Milestones do
		if data.LoginDays >= milestone.Days then
			data.Titles[Titles.getLoginId(milestone.Days)] = true
		end
	end
end

local function loadProfileAsync(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		-- Canceled because they left, or the DataStore kept failing
		if player.Parent == Players then
			player:Kick("Your data could not be loaded. Please rejoin.")
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()

	profile.OnSessionEnd:Connect(function()
		-- Still registered means this server did not end it: another server
		-- took the session over
		if profiles[player] == profile then
			profiles[player] = nil
			player:Kick("Your data was loaded on another server. Please rejoin.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	countLogin(profile.Data)
	refreshWeek(profile.Data)
	publishStats(player, profile.Data.Stats)
	publishEquipped(player, profile.Data)
	-- The loading screen waits for this
	player:SetAttribute(PlayerAttributes.DataLoaded, true)
	Module.ProfileLoaded:Fire(player)
end

local function onPlayerJoined(player: Player)
	task.spawn(loadProfileAsync, player)
end

local function onPlayerLeaving(player: Player)
	-- Deferred so other services' PlayerLeaving handlers, such as a mid-Match
	-- streak reset, still write to the profile before its last save
	task.defer(function()
		local profile = profiles[player]
		if profile ~= nil then
			profiles[player] = nil
			profile:EndSession()
		end
	end)
end

function Module.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

--[[
	The Player's saved data, or nil until it loads. Read it only; changes go
	through this module's functions so every write is server-validated.
]]
function Module.getData(player: Player): ProfileData?
	local profile = profiles[player]
	return if profile ~= nil then profile.Data else nil
end

--[[
	Adds a whole, positive amount to one of the Player's Stats, all-time and
	weekly. Returns false and changes nothing when their profile is not
	loaded.
]]
function Module.addStat(player: Player, stat: StatName, amount: number): boolean
	validateAmount(amount, "Stat amount")
	local data = Module.getData(player)
	if data == nil then
		return false
	end

	refreshWeek(data)
	data.Stats[stat] += amount
	data.Weekly.Stats[stat] += amount
	data.StatTimes[stat] = os.time()
	publishStats(player, data.Stats)
	Module.StatChanged:Fire(player, stat)
	Module.DataChanged:Fire(player)
	return true
end

--[[
	Sets one of the Player's Stats back to zero, all-time and weekly, such as
	Win Streak after a loss. Returns false when their profile is not loaded.
]]
function Module.resetStat(player: Player, stat: StatName): boolean
	local data = Module.getData(player)
	if data == nil then
		return false
	end

	refreshWeek(data)
	data.Stats[stat] = 0
	data.Weekly.Stats[stat] = 0
	data.StatTimes[stat] = os.time()
	publishStats(player, data.Stats)
	Module.StatChanged:Fire(player, stat)
	Module.DataChanged:Fire(player)
	return true
end

--[[
	One of the Player's Stats, all-time or for the current week, or nil until
	their profile loads. Rolls their weekly Stats over first if a new week has
	started since they were last touched.
]]
function Module.getStat(player: Player, stat: StatName, period: LeaderboardState.Period): number?
	local data = Module.getData(player)
	if data == nil then
		return nil
	end

	refreshWeek(data)
	return if period == "Weekly" then data.Weekly.Stats[stat] else data.Stats[stat]
end

--[[
	The os.time one of the Player's Stats last changed, or nil until their
	profile loads. Ranks a tie: the earlier time wins.
]]
function Module.getStatTime(player: Player, stat: StatName): number?
	local data = Module.getData(player)
	return if data ~= nil then data.StatTimes[stat] else nil
end

-- The last week whose Leaderboard Prizes the Player was granted, or nil until
-- their profile loads
function Module.getPrizedWeek(player: Player): number?
	local data = Module.getData(player)
	return if data ~= nil then data.PrizedWeek else nil
end

--[[
	Records that the Player has been granted the Leaderboard Prizes through
	this week. It never moves back, so a Prize cannot be granted twice.
]]
function Module.setPrizedWeek(player: Player, week: number): boolean
	local data = Module.getData(player)
	if data == nil or week <= data.PrizedWeek then
		return false
	end

	data.PrizedWeek = week
	return true
end

--[[
	Adds a whole, positive number of Coins. Returns false when the Player's
	profile is not loaded.
]]
function Module.addCoins(player: Player, amount: number): boolean
	validateAmount(amount, "Coin amount")
	local data = Module.getData(player)
	if data == nil then
		return false
	end

	data.Coins += amount
	Module.DataChanged:Fire(player)
	return true
end

--[[
	Takes Coins only if the Player has enough. Returns whether it took them.
]]
function Module.trySpendCoins(player: Player, amount: number): boolean
	validateAmount(amount, "Coin amount")
	local data = Module.getData(player)
	if data == nil or data.Coins < amount then
		return false
	end

	data.Coins -= amount
	Module.DataChanged:Fire(player)
	return true
end

--[[
	Adds one Free Spin unless the Player already holds maxSpins. Returns
	whether it added one.
]]
function Module.tryAddFreeSpin(player: Player, maxSpins: number): boolean
	local data = Module.getData(player)
	if data == nil or data.FreeSpins >= maxSpins then
		return false
	end

	data.FreeSpins += 1
	Module.DataChanged:Fire(player)
	return true
end

--[[
	Uses up one Free Spin if the Player has any. Returns whether it did.
]]
function Module.tryUseFreeSpin(player: Player): boolean
	local data = Module.getData(player)
	if data == nil or data.FreeSpins <= 0 then
		return false
	end

	data.FreeSpins -= 1
	Module.DataChanged:Fire(player)
	return true
end

function Module.ownsCosmetic(player: Player, cosmeticId: string): boolean
	local data = Module.getData(player)
	return data ~= nil and data.Cosmetics.Owned[cosmeticId] == true
end

--[[
	Gives the Player a Cosmetic from the catalog. Returns false when they
	already own it or their profile is not loaded.
]]
function Module.grantCosmetic(player: Player, cosmeticId: string): boolean
	if CosmeticCatalog.get(cosmeticId) == nil then
		error(`Unknown Cosmetic "{cosmeticId}"`)
	end
	local data = Module.getData(player)
	if data == nil or data.Cosmetics.Owned[cosmeticId] then
		return false
	end

	data.Cosmetics.Owned[cosmeticId] = true
	Module.DataChanged:Fire(player)
	return true
end

--[[
	Equips an owned Cosmetic in its own Slot, replacing whatever was there.
	Returns false when the Cosmetic is unknown or not owned.
]]
function Module.equipCosmetic(player: Player, cosmeticId: string): boolean
	local cosmetic = CosmeticCatalog.get(cosmeticId)
	local data = Module.getData(player)
	if cosmetic == nil or data == nil or not data.Cosmetics.Owned[cosmeticId] then
		return false
	end

	data.Cosmetics.Equipped[cosmetic.Slot] = cosmeticId
	publishEquipped(player, data)
	Module.DataChanged:Fire(player)
	return true
end

--[[
	Empties one Cosmetic Slot. Returns false when the Slot is unknown or the
	profile is not loaded.
]]
function Module.unequipCosmetic(player: Player, slot: string): boolean
	local data = Module.getData(player)
	if data == nil or not CosmeticCatalog.isSlot(slot) then
		return false
	end

	data.Cosmetics.Equipped[slot] = nil
	publishEquipped(player, data)
	Module.DataChanged:Fire(player)
	return true
end

function Module.ownsTitle(player: Player, titleId: string): boolean
	local data = Module.getData(player)
	return data ~= nil and data.Titles[titleId] == true
end

--[[
	Gives the Player a Title. A Player holds each Title once, so this returns
	false when they already hold it or their profile is not loaded.
]]
function Module.grantTitle(player: Player, titleId: string): boolean
	if titleId == "" then
		error("Title id cannot be empty")
	end
	local data = Module.getData(player)
	if data == nil or data.Titles[titleId] then
		return false
	end

	data.Titles[titleId] = true
	Module.DataChanged:Fire(player)
	return true
end

--[[
	Equips an owned Title, or unequips with nil. Returns false when the Title
	is not owned or the profile is not loaded.
]]
function Module.equipTitle(player: Player, titleId: string?): boolean
	local data = Module.getData(player)
	if data == nil or (titleId ~= nil and not data.Titles[titleId]) then
		return false
	end

	data.EquippedTitle = titleId or ""
	publishEquipped(player, data)
	Module.DataChanged:Fire(player)
	return true
end

function Module.init() end

function Module.start()
	PlayerService.PlayerJoined:Connect(onPlayerJoined)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)

	-- PlayerService already admitted anyone who joined before this service
	-- started, so their PlayerJoined fired before the connection above.
	for _, player in Players:GetPlayers() do
		if PlayerService.getRecord(player) ~= nil then
			onPlayerJoined(player)
		end
	end
end

return Module
