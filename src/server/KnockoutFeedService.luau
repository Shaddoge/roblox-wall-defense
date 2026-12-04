--!strict

--[[
	Announces Arena eliminations to every client for the KO feed. Which KOs
	exist is up to the mode: it credits a killer through ArenaService.eliminate.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaService = require(script.Parent.ArenaService)

local KnockoutFeed = ReplicatedStorage.Shared.Remotes.KnockoutFeed :: RemoteEvent

local function onParticipantEliminated(victim: Player, killer: Player?, killerKos: number)
	local killerName = if killer ~= nil then killer.DisplayName else nil
	local killerUserId = if killer ~= nil then killer.UserId else nil
	KnockoutFeed:FireAllClients(victim.DisplayName, killerName, killerUserId, killerKos)
end

local Module = {}

function Module.init() end

function Module.start()
	ArenaService.ParticipantEliminated:Connect(onParticipantEliminated)
end

return Module
