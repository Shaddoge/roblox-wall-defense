--!strict

--[[
	The Leaderboard boards in the Lobby. Each board gets, on this client only,
	its ranking drawn on the Screen (LeaderboardScreen) from the rows the
	server replicates. Clicking its All-Time or Weekly tab switches the
	local Player's own view, so nothing is sent to the server for it.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)
local ReplicaClient = require(ReplicatedStorage.ReplicaClient)

local LeaderboardBoard = require(ReplicatedStorage.Shared.LeaderboardBoard)
local LeaderboardScreen = require(script.Parent.LeaderboardScreen)
local LeaderboardState = require(ReplicatedStorage.Shared.LeaderboardState)

type Scope = Fusion.Scope<typeof(Fusion)>

local Module = {}

local moduleScope = Fusion.scoped(Fusion)
-- Replica updates one table in place; setting it again still notifies,
-- because Fusion treats every plain table as changed
local rankings = moduleScope:Value(nil) :: Fusion.Value<LeaderboardState.Data?>

-- Cleans up each set-up board's face and connections
local boardScopes: { [Instance]: Scope } = {}

local function findStat(id: unknown): LeaderboardState.StatInfo?
	for _, stat in LeaderboardState.Stats do
		if stat.Id == id then
			return stat
		end
	end
	return nil
end

local function setUpBoardAsync(board: Instance)
	local screen = board:WaitForChild("Screen") :: BasePart
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	if board.Parent == nil then
		return
	end

	local stat = findStat(board:GetAttribute(LeaderboardBoard.StatAttribute))
	if stat == nil then
		warn(`Leaderboard board {board:GetFullName()} names no Stat in LeaderboardState`)
		return
	end

	local scope = Fusion.scoped(Fusion)
	boardScopes[board] = scope
	local period = scope:Value(LeaderboardState.Periods[1].Id) :: Fusion.Value<LeaderboardState.Period>

	LeaderboardScreen.new(scope, {
		Stat = stat,
		Screen = screen,
		Period = period,
		OnSelectPeriod = function(selected)
			period:set(selected)
		end,
		Parent = playerGui,
		Rows = scope:Computed(function(use): { LeaderboardState.Row }
			local data = use(rankings)
			if data == nil then
				return {}
			end
			return data[LeaderboardState.getKey(stat.Id, use(period))] or {}
		end),
	})
end

local function onBoardAdded(board: Instance)
	if boardScopes[board] == nil then
		task.spawn(setUpBoardAsync, board)
	end
end

-- Also runs when a board streams out; it is set up again when it streams in
local function onBoardRemoved(board: Instance)
	local scope = boardScopes[board]
	if scope ~= nil then
		boardScopes[board] = nil
		Fusion.doCleanup(scope)
	end
end

function Module.init() end

function Module.start()
	ReplicaClient.OnNew(LeaderboardState.Token, function(replica)
		local data = replica.Data :: LeaderboardState.Data
		rankings:set(data)
		replica:OnChange(function()
			rankings:set(data)
		end)
	end)

	CollectionService:GetInstanceAddedSignal(LeaderboardBoard.Tag):Connect(onBoardAdded)
	CollectionService:GetInstanceRemovedSignal(LeaderboardBoard.Tag):Connect(onBoardRemoved)
	for _, board in CollectionService:GetTagged(LeaderboardBoard.Tag) do
		onBoardAdded(board)
	end
end

return Module
