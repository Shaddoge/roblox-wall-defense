--!strict

--[[
	Grants the weekly Leaderboard Prizes. Once a week has ended, the first
	server to notice records its final ranking per Stat as a snapshot in
	LeaderboardStore, and every Player is granted the Title for their tier from
	it. Later servers find the snapshot and change nothing.

	A Player who was offline at the reset is granted the Prizes of every
	finished week they missed (up to MAX_BACKFILL_WEEKS) when their profile
	loads. Their profile keeps the last week it was granted, so a week is never
	granted twice, and a week whose snapshot is not saved yet is retried.

	A week is settled a few minutes after it ends, so the last scores written
	by servers that were still flushing are in the snapshot.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LeaderboardPrizes = require(ReplicatedStorage.Shared.LeaderboardPrizes)
local LeaderboardState = require(ReplicatedStorage.Shared.LeaderboardState)
local LeaderboardStore = require(script.Parent.LeaderboardStore)
local ProfileService = require(script.Parent.ProfileService)
local SeasonConfig = require(ReplicatedStorage.Shared.SeasonConfig)
local Titles = require(ReplicatedStorage.Shared.Titles)

-- How long after a week ends before its ranking is recorded
local SETTLE_DELAY_SECONDS = 300
local CHECK_SECONDS = 60
-- How many finished weeks a returning Player can still be granted
local MAX_BACKFILL_WEEKS = 8

local Module = {}

local snapshots: { [number]: LeaderboardStore.Snapshot } = {}
-- Studio testing only: lets the current week count as finished
local extraSettledWeeks = 0

-- The latest week that is over and old enough to be settled
local function getSettledWeek(): number
	local week = SeasonConfig.getWeekNumber() - 1
	if os.time() < SeasonConfig.getWeekStartTime(week + 1) + SETTLE_DELAY_SECONDS then
		week -= 1
	end
	return week + extraSettledWeeks
end

local function buildSnapshotAsync(week: number): LeaderboardStore.Snapshot?
	local ranks: { [string]: { number } } = {}
	for _, stat in LeaderboardState.Stats do
		local boardName = LeaderboardStore.getBoardName(stat.Id, "Weekly", week)
		local entries = LeaderboardStore.getTopAsync(boardName, LeaderboardPrizes.MaxRank)
		if entries == nil then
			return nil
		end

		local userIds: { number } = {}
		for _, entry in entries do
			if LeaderboardStore.unpackScore(entry.Score) > 0 then
				table.insert(userIds, entry.UserId)
			end
		end
		ranks[stat.Id] = userIds
	end
	return { Week = week, Ranks = ranks }
end

local function ensureSnapshotAsync(week: number)
	if snapshots[week] ~= nil then
		return
	end

	local isRead, stored = LeaderboardStore.getSnapshotAsync(week)
	if not isRead then
		return
	end
	if stored == nil then
		local built = buildSnapshotAsync(week)
		if built == nil then
			return
		end
		stored = LeaderboardStore.saveSnapshotAsync(week, built)
	end
	snapshots[week] = stored
end

local function grantWeek(player: Player, week: number, snapshot: LeaderboardStore.Snapshot)
	local season = SeasonConfig.getSeason(week)
	for _, stat in LeaderboardState.Stats do
		local rank = table.find(snapshot.Ranks[stat.Id] or {}, player.UserId)
		local tier = if rank ~= nil then LeaderboardPrizes.getTier(rank) else nil
		if tier ~= nil then
			ProfileService.grantTitle(player, Titles.getPrizeId(season, stat.Id, tier.Id))
		end
	end
end

--[[
	Grants every finished week the Player has not been granted yet, oldest
	first, stopping at a week whose snapshot is not known yet.
]]
local function claimPrizes(player: Player)
	local prizedWeek = ProfileService.getPrizedWeek(player)
	if prizedWeek == nil then
		return
	end

	local settledWeek = getSettledWeek()
	-- A profile never checked before has nothing from earlier weeks to claim
	local firstWeek = if prizedWeek == 0 then settledWeek + 1 else prizedWeek + 1
	firstWeek = math.max(firstWeek, settledWeek - MAX_BACKFILL_WEEKS + 1, SeasonConfig.FirstSeasonWeek)

	for week = firstWeek, settledWeek do
		local snapshot = snapshots[week]
		if snapshot == nil then
			return
		end
		grantWeek(player, week, snapshot)
		ProfileService.setPrizedWeek(player, week)
	end
	ProfileService.setPrizedWeek(player, settledWeek)
end

local function settleAsync()
	local settledWeek = getSettledWeek()
	local firstWeek = math.max(settledWeek - MAX_BACKFILL_WEEKS + 1, SeasonConfig.FirstSeasonWeek)
	for week = firstWeek, settledWeek do
		ensureSnapshotAsync(week)
	end
	for _, player in Players:GetPlayers() do
		claimPrizes(player)
	end
end

--[[
	Studio testing only: settles the current week as if it had just ended, so
	the Players ranked so far are granted its Prizes right away. It can be
	repeated; a Title is held once.
]]
function Module.settleCurrentWeekForTesting()
	if not RunService:IsStudio() then
		return
	end
	extraSettledWeeks = 1
	task.spawn(settleAsync)
end

function Module.init() end

function Module.start()
	ProfileService.ProfileLoaded:Connect(claimPrizes)

	task.spawn(function()
		while true do
			settleAsync()
			task.wait(CHECK_SECONDS)
		end
	end)
end

return Module
