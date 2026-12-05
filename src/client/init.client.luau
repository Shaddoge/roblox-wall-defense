--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ReplicaClient = require(ReplicatedStorage.ReplicaClient)

local AfkIndicatorController = require(script.AfkIndicatorController)
local AutoQueueController = require(script.AutoQueueController)
local CourtBallController = require(script.CourtBallController)
local CourtInputController = require(script.CourtInputController)
local DashController = require(script.DashController)
local FreeBattleController = require(script.FreeBattleController)
local FreeSpinWheelController = require(script.FreeSpinWheelController)
local GachaStationController = require(script.GachaStationController)
local IdleController = require(script.IdleController)
local KnockoutFeedController = require(script.KnockoutFeedController)
local LeaderboardBoardController = require(script.LeaderboardBoardController)
local LobbyController = require(script.LobbyController)
local MatchmakingController = require(script.MatchmakingController)
local PlayerDataController = require(script.PlayerDataController)
local PlayerListController = require(script.PlayerListController)
local ProfileWindowController = require(script.ProfileWindowController)

-- Same contract as the server's services: init sets up own state, start
-- connects events and may use other controllers. Neither may yield.
type Controller = {
	init: () -> (),
	start: () -> (),
}

-- Every controller finishes init before any controller starts, in this order.
local controllers: { Controller } = {
	FreeBattleController,
	IdleController,
	ProfileWindowController,
	PlayerListController,
	KnockoutFeedController,
	AutoQueueController,
	PlayerDataController,
	LobbyController,
	FreeSpinWheelController,
	GachaStationController,
	LeaderboardBoardController,
	MatchmakingController,
	AfkIndicatorController,
	DashController,
	CourtInputController,
	CourtBallController,
}

for _, controller in controllers do
	controller.init()
end

for _, controller in controllers do
	controller.start()
end

-- The server sends this client no Replica data until it asks, once
ReplicaClient.RequestData()
