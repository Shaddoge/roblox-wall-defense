--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.signal)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local PlayerService = require(script.Parent.PlayerService)

local Remotes = ReplicatedStorage.Shared.Remotes
local SetLeaveQueue = Remotes.SetLeaveQueue :: RemoteEvent
local ReportIdle = Remotes.ReportIdle :: RemoteEvent

local REQUEST_COOLDOWN_SECONDS = 0.25

local Module = {
	PlayerQueued = Signal.new() :: Signal.Signal<Player>,
	PlayerUnqueued = Signal.new() :: Signal.Signal<Player>,
	ReservationDropped = Signal.new() :: Signal.Signal<Player>,
}

-- In the order Players joined, so a canceled vote can keep their place
local queueOrder: { Player } = {}
local reservedPlayers: { [Player]: true? } = {}
-- Two independent ways out of the Queue: the Player switched Auto Queue off,
-- or they stopped giving input. They are queued only when neither applies.
local leaveQueuePlayers: { [Player]: true? } = {}
local idlePlayers: { [Player]: true? } = {}
-- In an Arena Match, between endReservation and requeue
local playingPlayers: { [Player]: true? } = {}
-- Held out by another activity (Solo Practice). Only server code sets this, so
-- the client's Auto Queue toggle cannot put the Player back in the Queue.
local blockedPlayers: { [Player]: true? } = {}
local leaveQueueCooldowns: { [Player]: Cooldown.Cooldown? } = {}
local idleCooldowns: { [Player]: Cooldown.Cooldown? } = {}

local function canQueue(player: Player): boolean
	return not leaveQueuePlayers[player]
		and not idlePlayers[player]
		and not playingPlayers[player]
		and not blockedPlayers[player]
		and PlayerService.getRecord(player) ~= nil
end

local function addToQueue(player: Player)
	if table.find(queueOrder, player) ~= nil or reservedPlayers[player] or not canQueue(player) then
		return
	end

	table.insert(queueOrder, player)
	player:SetAttribute(PlayerAttributes.Queued, true)
	Module.PlayerQueued:Fire(player)
end

local function removeFromQueue(player: Player)
	local index = table.find(queueOrder, player)
	if index == nil then
		return
	end

	table.remove(queueOrder, index)
	player:SetAttribute(PlayerAttributes.Queued, nil)
	Module.PlayerUnqueued:Fire(player)
end

local function tryUseCooldown(cooldowns: { [Player]: Cooldown.Cooldown? }, player: Player): boolean
	local cooldown = cooldowns[player] or Cooldown.new(REQUEST_COOLDOWN_SECONDS)
	cooldowns[player] = cooldown
	return cooldown:TryUse()
end

local function onSetLeaveQueueRequested(player: Player, isEnabled: unknown)
	if typeof(isEnabled) ~= "boolean" or not tryUseCooldown(leaveQueueCooldowns, player) then
		return
	end
	Module.setLeaveQueue(player, isEnabled)
end

local function onReportIdleRequested(player: Player, isIdle: unknown)
	if typeof(isIdle) ~= "boolean" or not tryUseCooldown(idleCooldowns, player) then
		return
	end
	Module.setIdle(player, isIdle)
end

local function dropReservation(player: Player)
	if reservedPlayers[player] then
		reservedPlayers[player] = nil
		Module.ReservationDropped:Fire(player)
	end
end

local function onPlayerLeaving(player: Player)
	removeFromQueue(player)
	dropReservation(player)
	leaveQueuePlayers[player] = nil
	idlePlayers[player] = nil
	playingPlayers[player] = nil
	blockedPlayers[player] = nil
	leaveQueueCooldowns[player] = nil
	idleCooldowns[player] = nil
end

function Module.isQueued(player: Player): boolean
	return table.find(queueOrder, player) ~= nil
end

--[[
	The queued Players in the order they joined the Queue.
]]
function Module.getQueuedPlayers(): { Player }
	return table.clone(queueOrder)
end

function Module.isReserved(player: Player): boolean
	return reservedPlayers[player] == true
end

--[[
	Moves a queued Player to reserved for a starting Match. Returns false if
	they were not queued.
]]
function Module.reserve(player: Player): boolean
	if table.find(queueOrder, player) == nil then
		return false
	end

	removeFromQueue(player)
	reservedPlayers[player] = true
	return true
end

--[[
	Returns reserved Players to the front of the Queue in the order given,
	after a canceled start. Players who opted out or went idle meanwhile stay
	out.
]]
function Module.release(players: { Player })
	for index = #players, 1, -1 do
		local player = players[index]
		if reservedPlayers[player] then
			reservedPlayers[player] = nil
			if canQueue(player) then
				table.insert(queueOrder, 1, player)
				player:SetAttribute(PlayerAttributes.Queued, true)
				Module.PlayerQueued:Fire(player)
			end
		end
	end
end

--[[
	Clears a reservation once the Player has entered their Match. They are
	not queued while playing, and requeue returns them afterwards.
]]
function Module.endReservation(player: Player)
	reservedPlayers[player] = nil
	playingPlayers[player] = true
end

local function leaveQueue(player: Player)
	removeFromQueue(player)
	dropReservation(player)
end

--[[
	The opt-out behind the Auto Queue toggle. Switching it on takes the Player
	out of the Queue and keeps them out, whatever their input, until they
	switch it off again.
]]
function Module.setLeaveQueue(player: Player, isEnabled: boolean)
	leaveQueuePlayers[player] = if isEnabled then true else nil
	player:SetAttribute(PlayerAttributes.LeaveQueue, if isEnabled then true else nil)
	if isEnabled then
		leaveQueue(player)
	else
		addToQueue(player)
	end
end

--[[
	An idle Player shows AFK and leaves the Queue, whatever their Auto Queue
	setting. Input clears it and queues them again if Auto Queue is on.
]]
function Module.setIdle(player: Player, isIdle: boolean)
	idlePlayers[player] = if isIdle then true else nil
	player:SetAttribute(PlayerAttributes.Afk, if isIdle then true else nil)
	if isIdle then
		leaveQueue(player)
	else
		addToQueue(player)
	end
end

--[[
	Takes the Player out of the Queue and keeps them out, whatever their Auto
	Queue setting or input, until it is cleared. Clearing queues them again
	unless another reason still applies.
]]
function Module.setBlocked(player: Player, isBlocked: boolean)
	blockedPlayers[player] = if isBlocked then true else nil
	if isBlocked then
		leaveQueue(player)
	else
		addToQueue(player)
	end
end

--[[
	Called when the Player leaves their Match. Queues them again, unless they
	switched Auto Queue off or are idle.
]]
function Module.requeue(player: Player)
	playingPlayers[player] = nil
	addToQueue(player)
end

function Module.init() end

function Module.start()
	PlayerService.PlayerJoined:Connect(addToQueue)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
	SetLeaveQueue.OnServerEvent:Connect(onSetLeaveQueueRequested)
	ReportIdle.OnServerEvent:Connect(onReportIdleRequested)

	-- PlayerService already admitted anyone who joined before this service
	-- started, so their PlayerJoined fired before the connection above.
	for _, player in Players:GetPlayers() do
		addToQueue(player)
	end
end

return Module
