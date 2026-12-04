--!strict

--[[
	Earns and spends Free Spins. Each Player's timer runs on the server from
	the moment their profile loads, in every Activity, and is never saved.
	Each full interval earns one spin, until they hold the maximum; the timer
	then waits and starts a fresh interval when a spin is used.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local FreeSpinConfig = require(ReplicatedStorage.Shared.FreeSpinConfig)
local FreeSpinWheel = require(ReplicatedStorage.Shared.FreeSpinWheel)
local LobbyResults = require(ReplicatedStorage.Shared.LobbyResults)
local Odds = require(ReplicatedStorage.Shared.Odds)
local PlayerDataStore = require(script.Parent.PlayerDataStore)
local PlayerService = require(script.Parent.PlayerService)
local ProfileService = require(script.Parent.ProfileService)

local UseFreeSpin = ReplicatedStorage.Shared.Remotes.UseFreeSpin :: RemoteFunction

local REQUEST_COOLDOWN_SECONDS = 1
-- How often timers are checked; a spin arrives at most this late
local CHECK_INTERVAL_SECONDS = 1
-- Reach beyond the prompt's distance, for the Player's movement and latency
-- between pressing it and the request arriving
local WHEEL_DISTANCE_SLACK = 6

local FAILED: LobbyResults.SpinResult = { Success = false }

local Module = {}

-- Server time each Player's next spin is earned; nil while they hold the
-- maximum or their profile is not loaded
local nextSpinTimes: { [Player]: number? } = {}
local cooldowns: { [Player]: Cooldown.Cooldown? } = {}
local random = Random.new()

local function setNextSpinAt(player: Player, time: number?)
	nextSpinTimes[player] = time
	PlayerDataStore.setNextFreeSpinAt(player, time)
end

local function getFreeSpins(player: Player): number
	local data = ProfileService.getData(player)
	return if data ~= nil then data.FreeSpins else 0
end

-- Starts a full interval unless one is already running or spins are full
local function startTimer(player: Player)
	if nextSpinTimes[player] == nil and getFreeSpins(player) < FreeSpinConfig.MaxSpins then
		setNextSpinAt(player, workspace:GetServerTimeNow() + FreeSpinConfig.IntervalSeconds)
	end
end

local function checkTimers()
	local now = workspace:GetServerTimeNow()
	for player, spinAt in nextSpinTimes do
		if spinAt == nil or now < spinAt then
			continue
		end

		ProfileService.tryAddFreeSpin(player, FreeSpinConfig.MaxSpins)
		-- The next interval counts from when this one ended, not from now
		local nextAt = if getFreeSpins(player) < FreeSpinConfig.MaxSpins
			then spinAt + FreeSpinConfig.IntervalSeconds
			else nil
		setNextSpinAt(player, nextAt)
	end
end

--[[
	Uses one of the Player's spins and grants a Prize from the configured
	pool. Returns the Prize, or a failure with nothing changed when they have
	no spins.
]]
function Module.spin(player: Player): LobbyResults.SpinResult
	if not ProfileService.tryUseFreeSpin(player) then
		return FAILED
	end
	startTimer(player)

	local prize = Odds.pick(FreeSpinConfig.Prizes, random)
	ProfileService.addCoins(player, prize.Amount)
	return {
		Success = true,
		Kind = prize.Kind,
		Amount = prize.Amount,
		PrizeIndex = table.find(FreeSpinConfig.Prizes, prize) :: number,
	}
end

local function isNearWheel(player: Player): boolean
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return false
	end

	local maxDistance = FreeSpinWheel.PromptDistance + WHEEL_DISTANCE_SLACK
	for _, wheel in CollectionService:GetTagged(FreeSpinWheel.Tag) do
		local base = wheel:FindFirstChild("Base")
		if base ~= nil and base:IsA("BasePart") and (base.Position - root.Position).Magnitude <= maxDistance then
			return true
		end
	end
	return false
end

local function onSpinRequested(player: Player): LobbyResults.SpinResult
	local cooldown = cooldowns[player] or Cooldown.new(REQUEST_COOLDOWN_SECONDS)
	cooldowns[player] = cooldown
	if not cooldown:TryUse() or not isNearWheel(player) then
		return FAILED
	end
	return Module.spin(player)
end

local function onPlayerLeaving(player: Player)
	nextSpinTimes[player] = nil
	cooldowns[player] = nil
end

function Module.init() end

function Module.start()
	UseFreeSpin.OnServerInvoke = onSpinRequested
	ProfileService.ProfileLoaded:Connect(startTimer)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)

	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL_SECONDS)
			checkTimers()
		end
	end)
end

return Module
