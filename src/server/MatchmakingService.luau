--!strict

--[[
	Turns queued Players into an Arena Match: a Mode Vote, a reservation, the
	"Arena starting in" countdown, and canceling the start when too many drop
	out. Every phase is published through MatchmakingStateStore so clients can
	draw it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaModes = require(ReplicatedStorage.Shared.ArenaModes)
local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local MatchmakingConfig = require(ReplicatedStorage.Shared.MatchmakingConfig)
local ArenaService = require(script.Parent.ArenaService)
local MatchmakingStateStore = require(script.Parent.MatchmakingStateStore)
local PlayerService = require(script.Parent.PlayerService)
local ProfileService = require(script.Parent.ProfileService)
local QueueService = require(script.Parent.QueueService)

local CastModeVote = ReplicatedStorage.Shared.Remotes.CastModeVote :: RemoteEvent

local VOTE_SECONDS = 10
local STARTING_SECONDS = 5
local CANCELED_SECONDS = 3
-- A breather between one Match ending and the next vote opening
local RESTING_SECONDS = 5
local REQUEST_COOLDOWN_SECONDS = 0.25

type ArenaMode = ArenaModes.ArenaMode
export type Phase = "Idle" | "Voting" | "Starting" | "Canceled" | "InMatch" | "Resting"

local Module = {}

local phase: Phase = "Idle"
local phaseThread: thread? = nil
local votes: { [Player]: string? } = {}
local chosenMode: ArenaMode? = nil
-- In queue order, so a canceled start can return them to their places
local reservedPlayers: { Player } = {}
local spawnedPlayers: { [Player]: true? } = {}
local voteCooldowns: { [Player]: Cooldown.Cooldown? } = {}
local random = Random.new()

-- Only Players whose character has spawned can vote or be reserved, and only
-- once their saved data has loaded, so a Match result is never lost
local function isReady(player: Player): boolean
	local hasSpawned = spawnedPlayers[player] == true or player.Character ~= nil
	return hasSpawned and ProfileService.isLoaded(player)
end

local function getEligibleQueuedPlayers(): { Player }
	local eligible = {}
	for _, player in QueueService.getQueuedPlayers() do
		if isReady(player) then
			table.insert(eligible, player)
		end
	end
	return eligible
end

local function getAvailableModes(playerCount: number): { ArenaMode }
	local available = {}
	for _, mode in ArenaModes.Modes do
		if playerCount >= mode.MinPlayers then
			table.insert(available, mode)
		end
	end
	return available
end

local function countVotes(): { [string]: number }
	local counts = {}
	for _, modeId in votes do
		counts[modeId] = (counts[modeId] or 0) + 1
	end
	return counts
end

--[[
	Drops votes for modes that became locked, then publishes vote counts and
	which modes are locked.
]]
local function refreshVotes()
	local playerCount = #getEligibleQueuedPlayers()
	for player, modeId in votes do
		local mode = ArenaModes.get(modeId)
		if mode == nil or playerCount < mode.MinPlayers then
			votes[player] = nil
		end
	end

	local counts = countVotes()
	local modeVotes: { [string]: number } = {}
	local lockedModes: { [string]: boolean } = {}
	for _, mode in ArenaModes.Modes do
		modeVotes[mode.Id] = counts[mode.Id] or 0
		lockedModes[mode.Id] = playerCount < mode.MinPlayers
	end
	MatchmakingStateStore.set("Votes", modeVotes)
	MatchmakingStateStore.set("Locked", lockedModes)
end

local function setPhase(newPhase: Phase, duration: number?, onEnded: (() -> ())?)
	local thread = phaseThread
	if thread ~= nil then
		task.cancel(thread)
		phaseThread = nil
	end

	phase = newPhase
	MatchmakingStateStore.set("Phase", newPhase)
	MatchmakingStateStore.set("PhaseEndsAt", if duration then workspace:GetServerTimeNow() + duration else nil)
	MatchmakingStateStore.set("ChosenMode", if chosenMode then chosenMode.Id else nil)

	if duration ~= nil and onEnded ~= nil then
		phaseThread = task.delay(duration, function()
			phaseThread = nil
			onEnded()
		end)
	end
end

-- Assigned below; the phase handlers and this opener call each other.
local tryOpenVote: () -> ()

local function backToIdle()
	setPhase("Idle")
	tryOpenVote()
end

local function cancelStart()
	local releasedPlayers = reservedPlayers
	reservedPlayers = {}
	chosenMode = nil
	setPhase("Canceled", CANCELED_SECONDS, backToIdle)
	-- Released last: requeueing fires PlayerQueued at once, and while the
	-- phase was still Starting that handler reserved the Player again.
	QueueService.release(releasedPlayers)
end

local function pickMode(available: { ArenaMode }): ArenaMode
	local counts = countVotes()
	local leaders: { ArenaMode } = {}
	local leadingCount = -1
	for _, mode in available do
		local count = counts[mode.Id] or 0
		if count > leadingCount then
			leaders = { mode }
			leadingCount = count
		elseif count == leadingCount then
			table.insert(leaders, mode)
		end
	end
	-- Breaks ties, and picks among every available mode when nobody voted
	return leaders[random:NextInteger(1, #leaders)]
end

local function onStartingEnded()
	local mode = chosenMode
	local players = reservedPlayers
	reservedPlayers = {}
	chosenMode = nil

	if mode == nil or not ArenaService.startMatch(mode, players) then
		QueueService.release(players)
		backToIdle()
		return
	end

	-- startMatch ends the Match at once if every Player left meanwhile
	if ArenaService.getMatchSession() == nil then
		backToIdle()
	else
		setPhase("InMatch")
	end
end

local function onVoteEnded()
	local eligible = getEligibleQueuedPlayers()
	local available = getAvailableModes(#eligible)
	if #available == 0 or not ArenaService.isVenueFree() then
		votes = {}
		cancelStart()
		return
	end

	local mode = pickMode(available)
	votes = {}
	chosenMode = mode
	for _, player in eligible do
		if #reservedPlayers >= mode.MaxPlayers then
			break
		end
		if QueueService.reserve(player) then
			table.insert(reservedPlayers, player)
		end
	end

	if #reservedPlayers < mode.MinPlayers then
		cancelStart()
		return
	end
	setPhase("Starting", STARTING_SECONDS, onStartingEnded)
end

--[[
	Starts the configured mode at once with the queued Players, skipping the
	vote and the "Arena starting" countdown.
]]
local function startDevMatch(devAutoStart: MatchmakingConfig.DevAutoStart)
	local mode = ArenaModes.get(devAutoStart.ModeId)
	if mode == nil then
		error(`MatchmakingConfig.DevAutoStart names an unknown Arena Mode "{devAutoStart.ModeId}"`)
	end

	local eligible = getEligibleQueuedPlayers()
	if #eligible < math.max(1, devAutoStart.MinPlayers or mode.MinPlayers) then
		return
	end

	chosenMode = mode
	reservedPlayers = {}
	for _, player in eligible do
		if #reservedPlayers >= mode.MaxPlayers then
			break
		end
		if QueueService.reserve(player) then
			table.insert(reservedPlayers, player)
		end
	end
	onStartingEnded()
end

tryOpenVote = function()
	if phase ~= "Idle" or not ArenaService.isVenueFree() then
		return
	end

	local devAutoStart = MatchmakingConfig.DevAutoStart
	if devAutoStart ~= nil then
		startDevMatch(devAutoStart)
		return
	end
	if #getEligibleQueuedPlayers() < ArenaModes.getSmallestMinPlayers() then
		return
	end

	votes = {}
	setPhase("Voting", VOTE_SECONDS, onVoteEnded)
	refreshVotes()
end

local function tryReserveLatePlayer(player: Player)
	local mode = chosenMode
	if phase ~= "Starting" or mode == nil or #reservedPlayers >= mode.MaxPlayers then
		return
	end
	if isReady(player) and QueueService.reserve(player) then
		table.insert(reservedPlayers, player)
	end
end

--[[
	Something about the queued Players changed: open a vote, update the
	running one, or add a late joiner to a starting Match.
]]
local function onQueueChanged(player: Player)
	if phase == "Idle" then
		tryOpenVote()
	elseif phase == "Voting" then
		refreshVotes()
	elseif phase == "Starting" and QueueService.isQueued(player) then
		tryReserveLatePlayer(player)
	end
end

local function onPlayerUnqueued(player: Player)
	votes[player] = nil
	if phase == "Voting" then
		refreshVotes()
	end
end

local function onReservationDropped(player: Player)
	local index = table.find(reservedPlayers, player)
	if index == nil then
		return
	end

	table.remove(reservedPlayers, index)
	local mode = chosenMode
	if phase == "Starting" and mode ~= nil and #reservedPlayers < mode.MinPlayers then
		cancelStart()
	end
end

local function onCharacterSpawned(player: Player, _character: Model)
	spawnedPlayers[player] = true
	onQueueChanged(player)
end

local function onPlayerLeaving(player: Player)
	spawnedPlayers[player] = nil
	voteCooldowns[player] = nil
	votes[player] = nil
end

local function onVenueFreed()
	if phase == "InMatch" then
		setPhase("Resting", RESTING_SECONDS, backToIdle)
	end
end

local function onCastModeVoteRequested(player: Player, modeId: unknown)
	if typeof(modeId) ~= "string" or phase ~= "Voting" then
		return
	end

	local cooldown = voteCooldowns[player] or Cooldown.new(REQUEST_COOLDOWN_SECONDS)
	voteCooldowns[player] = cooldown
	if not cooldown:TryUse() then
		return
	end

	if not QueueService.isQueued(player) or not isReady(player) then
		return
	end
	local mode = ArenaModes.get(modeId)
	if mode == nil or #getEligibleQueuedPlayers() < mode.MinPlayers then
		return
	end

	votes[player] = modeId
	refreshVotes()
end

function Module.getPhase(): Phase
	return phase
end

function Module.getReservedPlayers(): { Player }
	return table.clone(reservedPlayers)
end

function Module.init()
	MatchmakingStateStore.set("Phase", phase)
end

function Module.start()
	QueueService.PlayerQueued:Connect(onQueueChanged)
	QueueService.PlayerUnqueued:Connect(onPlayerUnqueued)
	QueueService.ReservationDropped:Connect(onReservationDropped)
	PlayerService.CharacterSpawned:Connect(onCharacterSpawned)
	-- Becoming ready can open a vote or join a starting Match, like spawning
	ProfileService.ProfileLoaded:Connect(onQueueChanged)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
	ArenaService.VenueFreed:Connect(onVenueFreed)
	CastModeVote.OnServerEvent:Connect(onCastModeVoteRequested)

	tryOpenVote()
end

return Module
