--!strict

--[[
	Cross-server storage for Leaderboards: one OrderedDataStore per ranked
	board, and a plain DataStore holding each ended week's final ranking (the
	snapshot that weekly Prizes are granted from). Studio playtests use an
	in-memory copy that is never saved, so testing cannot touch real rankings.

	An OrderedDataStore holds one whole number per key and cannot record who
	reached a value first. A score packs both: the value in the high bits and
	the time the Player reached it, inverted so that an earlier time sorts
	higher, in the low bits. Sorting scores therefore sorts by value and then
	by who got there first, on every server. The packing caps a value at
	MAX_VALUE and the time at about 34 years after TIME_EPOCH.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LeaderboardState = require(ReplicatedStorage.Shared.LeaderboardState)

local SNAPSHOT_STORE_NAME = "LeaderboardSnapshots"
local BOARD_PREFIX = "Leaderboard_"
-- Studio playtests use an in-memory store that is never saved
local USE_MOCK_IN_STUDIO = true
local ATTEMPTS = 3
local RETRY_SECONDS = 2
-- Requests left unused so other systems' sorted writes are not starved
local RESERVED_BUDGET = 10
-- 2026-01-01 UTC, in os.time seconds
local TIME_EPOCH = 1767225600
local TIME_RANGE = 2 ^ 30
local MAX_VALUE = 2 ^ 23 - 1

export type Entry = {
	UserId: number,
	Score: number,
}

-- The Players who ranked in a week, best first, per Stat id
export type Snapshot = {
	Week: number,
	Ranks: { [string]: { number } },
}

local Module = {}

local isMock = USE_MOCK_IN_STUDIO and RunService:IsStudio()
local mockBoards: { [string]: { [number]: number } } = {}
local mockSnapshots: { [number]: Snapshot } = {}
local orderedStores: { [string]: OrderedDataStore } = {}
local snapshotStore: DataStore? = nil

local function getOrderedStore(boardName: string): OrderedDataStore
	local store = orderedStores[boardName]
	if store == nil then
		store = DataStoreService:GetOrderedDataStore(boardName)
		orderedStores[boardName] = store
	end
	return store :: OrderedDataStore
end

local function getSnapshotStore(): DataStore
	if snapshotStore == nil then
		snapshotStore = DataStoreService:GetDataStore(SNAPSHOT_STORE_NAME)
	end
	return snapshotStore :: DataStore
end

local function getSnapshotKey(week: number): string
	return `Week_{week}`
end

-- Calls callback until it stops erroring; returns whether it did, and its result
local function tryAsync(callback: () -> unknown): (boolean, unknown)
	for attempt = 1, ATTEMPTS do
		local isSuccess, result = pcall(callback)
		if isSuccess then
			return true, result
		end
		warn(`LeaderboardStore request failed (attempt {attempt} of {ATTEMPTS}): {result}`)
		if attempt < ATTEMPTS then
			task.wait(RETRY_SECONDS)
		end
	end
	return false, nil
end

function Module.getBoardName(stat: LeaderboardState.Stat, period: LeaderboardState.Period, week: number): string
	return if period == "Weekly" then `{BOARD_PREFIX}Week{week}_{stat}` else `{BOARD_PREFIX}AllTime_{stat}`
end

--[[
	Packs a Stat's value and the os.time it was reached into one score. The
	value is clamped to MAX_VALUE.
]]
function Module.packScore(value: number, reachedAt: number): number
	local elapsed = math.clamp(math.floor(reachedAt) - TIME_EPOCH, 0, TIME_RANGE - 2)
	return math.clamp(math.floor(value), 0, MAX_VALUE) * TIME_RANGE + (TIME_RANGE - 1 - elapsed)
end

function Module.unpackScore(score: number): (number, number)
	local value = score // TIME_RANGE
	local elapsed = TIME_RANGE - 1 - score % TIME_RANGE
	return value, TIME_EPOCH + elapsed
end

-- Whether the sorted-write budget covers this many requests
function Module.hasWriteBudgetFor(requests: number): boolean
	if isMock then
		return true
	end
	local budget = DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.SetIncrementSortedAsync)
	return budget >= requests + RESERVED_BUDGET
end

-- Returns whether the score was saved
function Module.setScoreAsync(boardName: string, userId: number, score: number): boolean
	if isMock then
		local board = mockBoards[boardName] or {}
		mockBoards[boardName] = board
		board[userId] = score
		return true
	end

	local isSuccess = tryAsync(function()
		getOrderedStore(boardName):SetAsync(tostring(userId), score)
		return true
	end)
	return isSuccess
end

--[[
	The best scores on a board, best first, at most count (up to 100). Returns
	nil when the store could not be read, so a caller keeps what it had.
]]
function Module.getTopAsync(boardName: string, count: number): { Entry }?
	local entries: { Entry } = {}
	if isMock then
		for userId, score in mockBoards[boardName] or {} do
			table.insert(entries, { UserId = userId, Score = score })
		end
		table.sort(entries, function(a, b)
			return a.Score > b.Score
		end)
		return table.move(entries, 1, math.min(#entries, count), 1, {})
	end

	local isSuccess, page = tryAsync(function()
		return getOrderedStore(boardName):GetSortedAsync(false, count):GetCurrentPage()
	end)
	if not isSuccess then
		return nil
	end
	for _, item in page :: { { key: string, value: number } } do
		local userId = tonumber(item.key)
		if userId ~= nil then
			table.insert(entries, { UserId = userId, Score = item.value })
		end
	end
	return entries
end

--[[
	Returns whether the store answered, and the week's snapshot or nil if none
	has been saved yet.
]]
function Module.getSnapshotAsync(week: number): (boolean, Snapshot?)
	if isMock then
		return true, mockSnapshots[week]
	end

	local isSuccess, snapshot = tryAsync(function()
		return getSnapshotStore():GetAsync(getSnapshotKey(week))
	end)
	return isSuccess, snapshot :: Snapshot?
end

--[[
	Saves a week's snapshot unless one already exists, so the first server to
	finish a week decides it and later servers change nothing. Returns the
	snapshot that stands afterwards, or nil if the store could not be reached.
]]
function Module.saveSnapshotAsync(week: number, snapshot: Snapshot): Snapshot?
	if isMock then
		mockSnapshots[week] = mockSnapshots[week] or snapshot
		return mockSnapshots[week]
	end

	local isSaved = tryAsync(function()
		getSnapshotStore():UpdateAsync(getSnapshotKey(week), function(existing)
			-- Returning nil cancels the update and keeps what is stored
			return if existing == nil then snapshot else nil
		end)
		return true
	end)
	if not isSaved then
		return nil
	end

	local isRead, stored = Module.getSnapshotAsync(week)
	return if isRead then stored else nil
end

return Module
