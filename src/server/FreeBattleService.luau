--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trove = require(ReplicatedStorage.Packages.trove)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local CycleTimer = require(script.Parent.CycleTimer)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)

local Remotes = ReplicatedStorage.Shared.Remotes
local RequestLeaveFreeBattle = Remotes.RequestLeaveFreeBattle :: RemoteEvent
local SetAutoRejoin = Remotes.SetAutoRejoin :: RemoteEvent

local VENUE_ID = "FreeBattle"
local ENTRY_TARGET = "FreeBattle"
local ENTRY_COOLDOWN_SECONDS = 1
local REQUEST_COOLDOWN_SECONDS = 0.25
-- Studs above a spawn marker, so the character drops onto the venue instead
-- of appearing inside it
local SPAWN_HEIGHT = 3
local CHARACTER_LOAD_TIMEOUT_SECONDS = 5
local MAP_CYCLE_SECONDS = 180

local SessionModule = require(script.Parent.Session)
type Session = SessionModule.Session
type JoinResult = SessionService.JoinResult

type FreeBattleMap = {
	Venue: Instance,
	SpawnPoints: { BasePart },
}

local Module = {}

local session: Session? = nil
local maps: { FreeBattleMap } = {}
local currentMapIndex = 1
local mapCycleTimer: CycleTimer.CycleTimer? = nil
local lobbySpawn: BasePart? = nil
local random = Random.new()
local entryCooldowns: { [Player]: Cooldown.Cooldown? } = {}
local leaveCooldowns: { [Player]: Cooldown.Cooldown? } = {}
local autoRejoinCooldowns: { [Player]: Cooldown.Cooldown? } = {}
local participationTroves: { [Player]: Trove.Trove? } = {}
local autoRejoinPlayers: { [Player]: true? } = {}
local pendingRejoins: { [Player]: true? } = {}

--[[
	Every Venue tagged with VenueId "FreeBattle" is one map. Maps rotate in
	name order, so a game controls the order by naming its venues.
]]
local function findVenues(): { Instance }
	local venues: { Instance } = {}
	for _, venue in CollectionService:GetTagged("Venue") do
		if venue:GetAttribute("VenueId") == VENUE_ID then
			table.insert(venues, venue)
		end
	end
	table.sort(venues, function(a: Instance, b: Instance)
		return a.Name < b.Name
	end)
	return venues
end

local function collectSpawnPoints(venue: Instance): { BasePart }
	local points = {}
	for _, descendant in venue:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:HasTag("VenueSpawn") then
			table.insert(points, descendant)
		end
	end
	return points
end

local function buildMaps(): { FreeBattleMap }
	local builtMaps = {}
	for _, venue in findVenues() do
		local spawnPoints = collectSpawnPoints(venue)
		if #spawnPoints == 0 then
			warn(`FreeBattleService: Venue "{venue.Name}" has no VenueSpawn parts, so it is skipped`)
			continue
		end

		table.insert(builtMaps, {
			Venue = venue,
			SpawnPoints = spawnPoints,
		})
	end
	return builtMaps
end

local function findLobbySpawn(): BasePart?
	for _, lobby in CollectionService:GetTagged("Lobby") do
		local spawnLocation = lobby:FindFirstChildWhichIsA("SpawnLocation", true)
		if spawnLocation ~= nil then
			return spawnLocation
		end
	end
	return nil
end

local function tryUseCooldown(cooldowns: { [Player]: Cooldown.Cooldown? }, player: Player, seconds: number): boolean
	local cooldown = cooldowns[player] or Cooldown.new(seconds)
	cooldowns[player] = cooldown
	return cooldown:TryUse()
end

local function moveToLobby(player: Player)
	local character = player.Character
	local spawnLocation = lobbySpawn
	if character == nil or spawnLocation == nil then
		return
	end
	character:PivotTo(spawnLocation.CFrame + Vector3.new(0, SPAWN_HEIGHT, 0))
end

local function moveToVenueAsync(player: Player)
	local character = player.Character
	if character == nil then
		return
	end

	local root = character:WaitForChild("HumanoidRootPart", CHARACTER_LOAD_TIMEOUT_SECONDS)
	local currentSession = session
	if
		root == nil
		or player.Character ~= character
		or currentSession == nil
		or not currentSession:HasParticipant(player)
	then
		return
	end

	-- Read the map after the wait, so a cycle that ended meanwhile sends the
	-- character to the new map
	local spawnPoints = maps[currentMapIndex].SpawnPoints
	local spawnPoint = spawnPoints[random:NextInteger(1, #spawnPoints)]
	character:PivotTo(spawnPoint.CFrame + Vector3.new(0, SPAWN_HEIGHT, 0))
end

local function onMapCycleExpired()
	local freeBattle = session
	local timer = mapCycleTimer
	if freeBattle == nil or timer == nil then
		return
	end

	freeBattle:ResetPoints()
	currentMapIndex = currentMapIndex % #maps + 1
	for _, player in freeBattle:GetParticipants() do
		task.spawn(moveToVenueAsync, player)
	end

	timer:Restart()
	if freeBattle:GetParticipantCount() > 0 then
		timer:Resume()
	end
end

local function onParticipantDied(player: Player)
	if autoRejoinPlayers[player] then
		pendingRejoins[player] = true
	end
	SessionService.leave(player)
end

local function onParticipantAdded(player: Player)
	player:SetAttribute(PlayerAttributes.InFreeBattle, true)

	local timer = mapCycleTimer
	if timer ~= nil then
		timer:Resume()
	end

	local trove = Trove.new()
	participationTroves[player] = trove

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		trove:Connect(humanoid.Died, function()
			onParticipantDied(player)
		end)
	end
end

local function onParticipantRemoved(player: Player)
	player:SetAttribute(PlayerAttributes.InFreeBattle, nil)

	local trove = participationTroves[player]
	if trove ~= nil then
		trove:Destroy()
		participationTroves[player] = nil
	end

	local freeBattle = session
	local timer = mapCycleTimer
	if freeBattle ~= nil and timer ~= nil and freeBattle:GetParticipantCount() == 0 then
		timer:Pause()
	end
end

local function onEntryTouched(hit: BasePart)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = if character then Players:GetPlayerFromCharacter(character) else nil
	if player == nil or character == nil then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end

	-- Touched fires for every limb on every contact, so one step would
	-- otherwise send several join requests.
	if not tryUseCooldown(entryCooldowns, player, ENTRY_COOLDOWN_SECONDS) then
		return
	end

	Module.admit(player)
end

local function onLeaveRequested(player: Player)
	if not tryUseCooldown(leaveCooldowns, player, REQUEST_COOLDOWN_SECONDS) then
		return
	end

	local currentSession = session
	if currentSession == nil or not currentSession:HasParticipant(player) then
		return
	end

	SessionService.leave(player)
	moveToLobby(player)
end

local function onSetAutoRejoinRequested(player: Player, isEnabled: unknown)
	if typeof(isEnabled) ~= "boolean" then
		return
	end
	if not tryUseCooldown(autoRejoinCooldowns, player, REQUEST_COOLDOWN_SECONDS) then
		return
	end

	Module.setAutoRejoin(player, isEnabled)
end

local function onCharacterSpawned(player: Player, _character: Model)
	if not pendingRejoins[player] then
		return
	end

	pendingRejoins[player] = nil
	if autoRejoinPlayers[player] then
		Module.admit(player)
	end
end

local function onPlayerLeaving(player: Player)
	entryCooldowns[player] = nil
	leaveCooldowns[player] = nil
	autoRejoinCooldowns[player] = nil
	autoRejoinPlayers[player] = nil
	pendingRejoins[player] = nil
end

--[[
	Admits the Player to Free Battle and moves their character to a venue
	spawn. Fails with SessionEnded when the place has no Free Battle venue.
]]
function Module.admit(player: Player): JoinResult
	local currentSession = session
	if currentSession == nil then
		return { Success = false, Reason = "SessionEnded" }
	end

	-- Only from the Lobby: a Player pulled into an Arena Match while dead
	-- must not be pulled back here by Auto Rejoin when they respawn.
	local otherSession = SessionService.getSessionOf(player)
	if otherSession ~= nil and otherSession ~= currentSession then
		return { Success = false, Reason = "NotEligible" }
	end

	local result = SessionService.join(player, currentSession)
	if result.Success then
		task.spawn(moveToVenueAsync, player)
	end
	return result
end

function Module.setAutoRejoin(player: Player, isEnabled: boolean)
	if isEnabled then
		autoRejoinPlayers[player] = true
	else
		autoRejoinPlayers[player] = nil
		pendingRejoins[player] = nil
	end
	player:SetAttribute(PlayerAttributes.AutoRejoin, if isEnabled then true else nil)
end

function Module.isAutoRejoinEnabled(player: Player): boolean
	return autoRejoinPlayers[player] == true
end

function Module.getSession(): Session?
	return session
end

function Module.getMapCycleTimer(): CycleTimer.CycleTimer?
	return mapCycleTimer
end

function Module.getCurrentVenue(): Instance?
	local map = maps[currentMapIndex]
	return if map then map.Venue else nil
end

function Module.init() end

function Module.start()
	maps = buildMaps()
	if #maps == 0 then
		warn(`FreeBattleService: no usable Venue tagged with VenueId "{VENUE_ID}", so Free Battle is disabled`)
		return
	end

	lobbySpawn = findLobbySpawn()
	if lobbySpawn == nil then
		warn("FreeBattleService: no SpawnLocation inside a model tagged Lobby, so the exit button cannot move players")
	end

	local freeBattle = SessionService.createSession({})
	freeBattle.ParticipantAdded:Connect(onParticipantAdded)
	freeBattle.ParticipantRemoved:Connect(onParticipantRemoved)
	session = freeBattle

	mapCycleTimer = CycleTimer.new(MAP_CYCLE_SECONDS, onMapCycleExpired)

	for _, platform in CollectionService:GetTagged("EntryPlatform") do
		if platform:IsA("BasePart") and platform:GetAttribute("Target") == ENTRY_TARGET then
			platform.Touched:Connect(onEntryTouched)
		end
	end

	PlayerService.CharacterSpawned:Connect(onCharacterSpawned)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
	RequestLeaveFreeBattle.OnServerEvent:Connect(onLeaveRequested)
	SetAutoRejoin.OnServerEvent:Connect(onSetAutoRejoinRequested)
end

return Module
