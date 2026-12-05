--!strict

local ArenaPreview = require(script.ArenaPreview)
local ArenaService = require(script.ArenaService)
local CourtBallService = require(script.CourtBallService)
local DashService = require(script.DashService)
local DebugService = require(script.DebugService)
local FreeBattleService = require(script.FreeBattleService)
local FreeSpinService = require(script.FreeSpinService)
local GachaService = require(script.GachaService)
local InventoryService = require(script.InventoryService)
local GoalFeedService = require(script.GoalFeedService)
local LeaderboardService = require(script.LeaderboardService)
local MatchmakingService = require(script.MatchmakingService)
local MovementGuard = require(script.MovementGuard)
local PlayerDataStore = require(script.PlayerDataStore)
local PlayerService = require(script.PlayerService)
local PracticeService = require(script.PracticeService)
local ProfileService = require(script.ProfileService)
local QueueService = require(script.QueueService)
local SeasonService = require(script.SeasonService)
local SessionService = require(script.SessionService)
local StrikeService = require(script.StrikeService)
local TestMatchService = require(script.TestMatchService)

--[[
	init sets up the service's own state and must not use other services.
	start connects events and may use other services. Neither may yield.
	Both are required, even when empty: optional fields would make a
	service's module table incompatible with this type under the old solver.
]]
type Service = {
	init: () -> (),
	start: () -> (),
}

-- Every service finishes init before any service starts, in this order.
local services: { Service } = {
	PlayerService,
	ProfileService,
	PlayerDataStore,
	InventoryService,
	GachaService,
	FreeSpinService,
	SessionService,
	-- Before QueueService, so its PlayerJoined handler holds a Player out of the
	-- Queue before the Queue considers them
	PracticeService,
	-- After PracticeService, whose Solo Practice it pairs from
	TestMatchService,
	StrikeService,
	MovementGuard,
	DashService,
	CourtBallService,
	QueueService,
	FreeBattleService,
	ArenaService,
	ArenaPreview,
	MatchmakingService,
	GoalFeedService,
	LeaderboardService,
	SeasonService,
	DebugService,
}

for _, service in services do
	service.init()
end

for _, service in services do
	service.start()
end

if game:GetService("RunService"):IsStudio() then
	require(script.StrikeReproHarness).start()
end
