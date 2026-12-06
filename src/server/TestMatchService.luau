--!strict

--[[
	The Test Match, a Studio-only auto-start for Wall Defense Arena Matches
	without the Lobby or the queue. When WallDefenseConfig.TestMatch.Players
	Players (2 to 8) are in Solo Practice and the Arena is free, it takes them
	out of practice and starts the Arena Mode named by TestMatch.Mode through
	ArenaService, which runs the Countdown, the Results and the Lobby return
	(see Modes/WallDefense for the rules). When the Match ends it puts those
	Players back into Solo Practice, which pairs them again for a rematch.

	The Players stay out of the Queue throughout, so the Mode Vote never takes
	them. It does nothing outside Studio, or unless WallDefenseConfig.TestMatch
	and Practice are both enabled, so the Lobby, Free Battle and Arena behave
	as before.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local ArenaService = require(script.Parent.ArenaService)
local CourtBallService = require(script.Parent.CourtBallService)
local CourtRegistry = require(script.Parent.CourtRegistry)
local PlayerService = require(script.Parent.PlayerService)
local PracticeService = require(script.Parent.PracticeService)
local SessionService = require(script.Parent.SessionService)

local Module = {}

local isEnabled = false
-- The Players of the Test Match running now, returned to practice when it ends
local matchPlayers: { Player } = {}

local function tryPair()
	local count = WallDefenseConfig.TestMatch.Players
	if not isEnabled or not ArenaService.isVenueFree() then
		return
	end

	local group: { Player } = {}
	for _, player in Players:GetPlayers() do
		if PracticeService.isPracticing(player) then
			table.insert(group, player)
			if #group == count then
				break
			end
		end
	end
	if #group < count then
		return
	end

	-- Released Players stay blocked from the Queue until practice begins again
	for _, player in group do
		PracticeService.release(player)
	end
	matchPlayers = group
	if not ArenaService.startMatch(WallDefenseConfig.ArenaModes[WallDefenseConfig.TestMatch.Mode], group) then
		warn("TestMatchService: ArenaService refused the Test Match")
		matchPlayers = {}
		for _, player in group do
			PracticeService.begin(player)
		end
		return
	end

	if count == 2 and WallDefenseConfig.TestMatch.StrikeOverlapPractice then
		local session = ArenaService.getMatchSession()
		local court = if session then CourtRegistry.get(session) else nil
		if court then
			require(script.Parent.StrikeReproHarness).prepareCourt(court)
			for _, player in group do
				CourtBallService.resync(player)
			end
		end
	end
end

local function returnToPractice(returning: { Player })
	for _, player in returning do
		if PlayerService.getRecord(player) ~= nil and SessionService.getSessionOf(player) == nil then
			PracticeService.begin(player)
			-- InCourt may go false and true again in one frame, so the client
			-- would not ask for the new Court itself
			CourtBallService.resync(player)
		end
	end
	tryPair()
end

local function onVenueFreed()
	local returning = matchPlayers
	matchPlayers = {}
	-- Deferred: a Player leaving the game can end the Match from inside
	-- PlayerLeaving, while their record still exists, and must not be sent
	-- back to practice
	task.defer(returnToPractice, returning)
end

function Module.init() end

function Module.start()
	if not (RunService:IsStudio() and WallDefenseConfig.TestMatch.Enabled and WallDefenseConfig.Practice.Enabled) then
		return
	end
	isEnabled = true

	-- Deferred: Solo Practice starts in its own PlayerJoined handler, and a
	-- Player is paired only once they are in it
	PlayerService.PlayerJoined:Connect(function()
		task.defer(tryPair)
	end)
	ArenaService.VenueFreed:Connect(onVenueFreed)
	task.defer(tryPair)
end

return Module
