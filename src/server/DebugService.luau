--!strict

--[[
	Studio-only test hooks. The command bar gets its own copy of every module,
	so it cannot reach the running services directly. A BindableEvent is shared,
	so firing one reaches the live server instead:

		game.ServerScriptService.DebugEliminate:Fire("VictimName", "KillerName")
		game.ServerScriptService.DebugGrantFreeSpin:Fire("PlayerName", 3)
		game.ServerScriptService.DebugFillLeaderboard:Fire(25)
		game.ServerScriptService.DebugSettleWeek:Fire()

	DebugSettleWeek ends the current week now: it writes the changed scores
	and grants the weekly Title Prizes from the weekly rankings.

	The killer is optional. The spin count defaults to 1, and spins stop at
	FreeSpinConfig.MaxSpins. The leaderboard count is how many made-up Players
	every board ranks; 0 removes them.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ArenaService = require(script.Parent.ArenaService)
local FreeSpinConfig = require(ReplicatedStorage.Shared.FreeSpinConfig)
local LeaderboardService = require(script.Parent.LeaderboardService)
local ProfileService = require(script.Parent.ProfileService)
local SeasonService = require(script.Parent.SeasonService)

local function findPlayer(name: unknown): Player?
	if typeof(name) ~= "string" then
		return nil
	end

	local found = Players:FindFirstChild(name)
	if found ~= nil and found:IsA("Player") then
		return found
	end
	return nil
end

local function onEliminateRequested(victimName: unknown, killerName: unknown)
	local victim = findPlayer(victimName)
	if victim == nil then
		warn(`DebugEliminate: no Player named {victimName}`)
		return
	end

	local killer = findPlayer(killerName)
	print(`DebugEliminate: {victim.Name} eliminated = {ArenaService.eliminate(victim, killer)}`)
end

local function onGrantFreeSpinRequested(playerName: unknown, count: unknown)
	local player = findPlayer(playerName)
	if player == nil then
		warn(`DebugGrantFreeSpin: no Player named {playerName}`)
		return
	end

	local requested = if typeof(count) == "number" and count >= 1 then math.floor(count) else 1
	local granted = 0
	for _ = 1, math.min(requested, FreeSpinConfig.MaxSpins) do
		if not ProfileService.tryAddFreeSpin(player, FreeSpinConfig.MaxSpins) then
			break
		end
		granted += 1
	end
	print(`DebugGrantFreeSpin: granted {player.Name} {granted} of {requested} spins`)
end

local function onFillLeaderboardRequested(count: unknown)
	local requested = if typeof(count) == "number" and count == count then count else 0
	LeaderboardService.setFakeRowCount(requested)
	print(`DebugFillLeaderboard: boards rank {requested} made-up Players from the next refresh`)
end

local function onSettleWeekRequested()
	LeaderboardService.writeNowForTesting()
	SeasonService.settleCurrentWeekForTesting()
	print("DebugSettleWeek: the week's Prizes are granted from the current weekly rankings")
end

local function createHook(name: string, handler: (...unknown) -> ())
	local event = Instance.new("BindableEvent")
	event.Name = name
	event.Event:Connect(handler)
	event.Parent = ServerScriptService
end

local Module = {}

function Module.init() end

function Module.start()
	if not RunService:IsStudio() then
		return
	end

	createHook("DebugEliminate", onEliminateRequested)
	createHook("DebugGrantFreeSpin", onGrantFreeSpinRequested)
	createHook("DebugFillLeaderboard", onFillLeaderboardRequested)
	createHook("DebugSettleWeek", onSettleWeekRequested)
end

return Module
