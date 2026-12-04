--!strict

--[[
	Ranks Players across all servers by each Stat, all-time and for the week,
	and replicates the top rows to every client through the LeaderboardState
	Replica. Boards are never updated per frame: a slow loop reads each board
	from LeaderboardStore, a faster one merges this server's live values over
	those rows and sends only the boards that changed.

	Each server writes its own Players' scores, batched, because the store
	limits how often it can be written. A Player's changed Stats are marked
	dirty and written on a timer, when the Player leaves, when the server shuts
	down, and just before the weekly reset so the week's last changes count.
	Writes wait while the request budget is low and are retried at the next
	pass.

	A Player with none of a Stat (zero) is not ranked on it. A tie goes to the
	Player who reached the tied value first (the profile's StatTimes), then to
	the lower UserId so the order never flickers between refreshes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ReplicaServer = require(ServerScriptService.ReplicaServer)

local LeaderboardState = require(ReplicatedStorage.Shared.LeaderboardState)
local LeaderboardStore = require(script.Parent.LeaderboardStore)
local ProfileService = require(script.Parent.ProfileService)
local SeasonConfig = require(ReplicatedStorage.Shared.SeasonConfig)

-- Seconds between reads of the boards from the store
local READ_SECONDS = 60
-- Seconds between writes of changed scores
local WRITE_SECONDS = 60
-- How long before the weekly reset the last write of the week runs
local FINAL_WRITE_LEAD_SECONDS = 2
-- How long shutdown waits for writes in flight
local SHUTDOWN_WAIT_SECONDS = 25
local UNKNOWN_NAME = "Unknown"

type Candidate = {
	Row: LeaderboardState.Row,
	ReachedAt: number,
}

type RemoteBoard = {
	Week: number,
	Candidates: { Candidate },
}

type PendingWrite = {
	Board: string,
	Score: number,
}

local Module = {}

local replica: ReplicaServer.Replica
-- The latest rows read from the store, by board key
local remoteBoards: { [string]: RemoteBoard } = {}
local names: { [number]: string } = {}
-- Stats changed since they were last written, per Player
local dirty: { [Player]: { [LeaderboardState.Stat]: boolean }? } = {}
local writesInFlight = 0
-- Studio testing only: how many made-up Players every board also ranks
local fakeRowCount = 0

local function isBefore(a: Candidate, b: Candidate): boolean
	if a.Row.Value ~= b.Row.Value then
		return a.Row.Value > b.Row.Value
	elseif a.ReachedAt ~= b.ReachedAt then
		return a.ReachedAt < b.ReachedAt
	end
	return a.Row.UserId < b.Row.UserId
end

local function areRowsEqual(a: { LeaderboardState.Row }, b: { LeaderboardState.Row }): boolean
	if #a ~= #b then
		return false
	end
	for index, row in a do
		local other = b[index]
		if row.UserId ~= other.UserId or row.Name ~= other.Name or row.Value ~= other.Value then
			return false
		end
	end
	return true
end

local function getNameAsync(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player ~= nil then
		return player.DisplayName
	end

	local cached = names[userId]
	if cached ~= nil then
		return cached
	end
	local isSuccess, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if isSuccess then
		names[userId] = name
		return name
	end
	return UNKNOWN_NAME
end

local function readBoardAsync(stat: LeaderboardState.Stat, period: LeaderboardState.Period)
	local week = SeasonConfig.getWeekNumber()
	local boardName = LeaderboardStore.getBoardName(stat, period, week)
	local entries = LeaderboardStore.getTopAsync(boardName, LeaderboardState.MaxRows)
	if entries == nil then
		return
	end

	local candidates: { Candidate } = {}
	for _, entry in entries do
		local value, reachedAt = LeaderboardStore.unpackScore(entry.Score)
		if value > 0 then
			table.insert(candidates, {
				Row = { UserId = entry.UserId, Name = getNameAsync(entry.UserId), Value = value },
				ReachedAt = reachedAt,
			})
		end
	end
	remoteBoards[LeaderboardState.getKey(stat, period)] = { Week = week, Candidates = candidates }
end

-- The best rows first, at most LeaderboardState.MaxRows
local function collectRows(stat: LeaderboardState.Stat, period: LeaderboardState.Period): { LeaderboardState.Row }
	local byUser: { [number]: Candidate } = {}

	-- Weekly rows read before the reset belong to the week that just ended
	local remote = remoteBoards[LeaderboardState.getKey(stat, period)]
	if remote ~= nil and (period == "AllTime" or remote.Week == SeasonConfig.getWeekNumber()) then
		for _, candidate in remote.Candidates do
			byUser[candidate.Row.UserId] = candidate
		end
	end

	-- This server's Players are newer than the store, so they replace their rows
	for _, player in Players:GetPlayers() do
		local value = ProfileService.getStat(player, stat, period)
		if value ~= nil then
			byUser[player.UserId] = if value > 0
				then {
					Row = { UserId = player.UserId, Name = player.DisplayName, Value = value },
					ReachedAt = ProfileService.getStatTime(player, stat) or 0,
				}
				else nil
		end
	end

	local candidates: { Candidate } = {}
	for _, candidate in byUser do
		table.insert(candidates, candidate)
	end
	for index = 1, fakeRowCount do
		table.insert(candidates, {
			Row = { UserId = -index, Name = `Test Player {index}`, Value = index * 3 },
			ReachedAt = 0,
		})
	end
	table.sort(candidates, isBefore)

	local rows: { LeaderboardState.Row } = {}
	for index = 1, math.min(#candidates, LeaderboardState.MaxRows) do
		table.insert(rows, candidates[index].Row)
	end
	return rows
end

local function refresh()
	for _, stat in LeaderboardState.Stats do
		for _, period in LeaderboardState.Periods do
			local key = LeaderboardState.getKey(stat.Id, period.Id)
			local rows = collectRows(stat.Id, period.Id)
			if not areRowsEqual(rows, replica.Data[key]) then
				replica:Set({ key }, rows)
			end
		end
	end
end

local function markDirty(player: Player, stat: LeaderboardState.Stat)
	local stats = dirty[player] or {}
	dirty[player] = stats
	stats[stat] = true
end

-- Reads the scores now, because the Player may be gone before the write runs
local function collectWrites(player: Player, stats: { [LeaderboardState.Stat]: boolean }): { PendingWrite }
	local writes: { PendingWrite } = {}
	local week = SeasonConfig.getWeekNumber()
	for stat in stats do
		local reachedAt = ProfileService.getStatTime(player, stat)
		for _, period in LeaderboardState.Periods do
			local value = ProfileService.getStat(player, stat, period.Id)
			if value ~= nil and reachedAt ~= nil then
				table.insert(writes, {
					Board = LeaderboardStore.getBoardName(stat, period.Id, week),
					Score = LeaderboardStore.packScore(value, reachedAt),
				})
			end
		end
	end
	return writes
end

-- Writes this Player's changed Stats in the background. When a write fails
-- and the Player stays, they are marked dirty again for the next pass.
local function flushPlayer(player: Player, isFinal: boolean)
	local stats = dirty[player]
	if stats == nil then
		return
	end
	dirty[player] = nil

	local writes = collectWrites(player, stats)
	writesInFlight += 1
	task.spawn(function()
		local isSuccess = true
		for _, write in writes do
			if not LeaderboardStore.setScoreAsync(write.Board, player.UserId, write.Score) then
				isSuccess = false
			end
		end
		if not isSuccess and not isFinal then
			for stat in stats do
				markDirty(player, stat)
			end
		end
		writesInFlight -= 1
	end)
end

local function flushDirty()
	for player, stats in dirty do
		local statCount = 0
		for _ in stats do
			statCount += 1
		end
		-- One write per period for each Stat
		if not LeaderboardStore.hasWriteBudgetFor(statCount * #LeaderboardState.Periods) then
			return
		end
		flushPlayer(player, false)
	end
end

local function getWriteWaitSeconds(): number
	local untilReset = SeasonConfig.getWeekStartTime(SeasonConfig.getWeekNumber() + 1) - os.time()
	return math.clamp(untilReset - FINAL_WRITE_LEAD_SECONDS, 1, WRITE_SECONDS)
end

local function onProfileLoaded(player: Player)
	-- A Stat that has not changed this session may never have been written
	-- (data from before Leaderboards, or a failed write), so any Stat the
	-- Player has is written once
	for _, stat in LeaderboardState.Stats do
		local allTime = ProfileService.getStat(player, stat.Id, "AllTime") or 0
		local weekly = ProfileService.getStat(player, stat.Id, "Weekly") or 0
		if allTime > 0 or weekly > 0 then
			markDirty(player, stat.Id)
		end
	end
end

local function onStatChanged(player: Player, stat: ProfileService.StatName)
	markDirty(player, stat)
end

local function onShutdown()
	for player in dirty do
		flushPlayer(player, true)
	end
	local startedAt = os.clock()
	while writesInFlight > 0 and os.clock() - startedAt < SHUTDOWN_WAIT_SECONDS do
		task.wait(0.1)
	end
end

--[[
	Studio testing only: ranks this many made-up Players on every board, so a
	board can be scrolled without a full server. Zero removes them. They show
	up at the next refresh.
]]
function Module.setFakeRowCount(count: number)
	fakeRowCount = math.clamp(math.floor(count), 0, LeaderboardState.MaxRows)
end

--[[
	Studio testing only: writes every changed score to the store now instead
	of at the next timer.
]]
function Module.writeNowForTesting()
	for player in dirty do
		flushPlayer(player, false)
	end
end

function Module.init()
	local initialData: LeaderboardState.Data = {}
	for _, stat in LeaderboardState.Stats do
		for _, period in LeaderboardState.Periods do
			initialData[LeaderboardState.getKey(stat.Id, period.Id)] = {}
		end
	end

	replica = ReplicaServer.New({
		Token = ReplicaServer.Token(LeaderboardState.Token),
		Data = initialData,
	})
	replica:Replicate()
end

function Module.start()
	ProfileService.ProfileLoaded:Connect(onProfileLoaded)
	ProfileService.StatChanged:Connect(onStatChanged)
	Players.PlayerRemoving:Connect(function(player)
		flushPlayer(player, true)
	end)
	game:BindToClose(onShutdown)

	task.spawn(function()
		while true do
			refresh()
			task.wait(LeaderboardState.RefreshSeconds)
		end
	end)

	task.spawn(function()
		while true do
			for _, stat in LeaderboardState.Stats do
				for _, period in LeaderboardState.Periods do
					readBoardAsync(stat.Id, period.Id)
				end
			end
			task.wait(READ_SECONDS)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(getWriteWaitSeconds())
			flushDirty()
		end
	end)
end

return Module
