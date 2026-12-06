--!strict

--[[
	Announces Arena eliminations to every client for the Goal feed. Which Goals
	exist is up to the mode: it credits a killer through ArenaService.eliminate.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local ArenaService = require(script.Parent.ArenaService)

local GoalFeed = ReplicatedStorage.Shared.Remotes.GoalFeed :: RemoteEvent

local function onParticipantEliminated(victim: Player, killer: Player?, killerGoals: number)
	local killerName = if killer ~= nil then killer.DisplayName else nil
	local killerUserId = if killer ~= nil then killer.UserId else nil
	-- Each name is shown in its Player's Match color, when the mode gave one
	local victimColor = victim:GetAttribute(PlayerAttributes.MatchColor)
	local killerColor = if killer ~= nil then killer:GetAttribute(PlayerAttributes.MatchColor) else nil
	GoalFeed:FireAllClients(victim.DisplayName, killerName, killerUserId, killerGoals, victimColor, killerColor)
end

local Module = {}

--[[
	Adds a row to the Goal feed outside the Arena: `victim` was knocked out by
	`killer` (nil for self-damage or no credit, shown as "is out"). With
	`recipients` only those Players see it, so a Match's feed stays in the Match;
	without, everyone does. Rows show no Goal count.
]]
function Module.announce(victim: Player, killer: Player?, recipients: { Player }?)
	local killerName = if killer ~= nil then killer.DisplayName else nil
	local killerUserId = if killer ~= nil then killer.UserId else nil
	if recipients == nil then
		GoalFeed:FireAllClients(victim.DisplayName, killerName, killerUserId, 0)
		return
	end

	for _, recipient in recipients do
		GoalFeed:FireClient(recipient, victim.DisplayName, killerName, killerUserId, 0)
	end
end

function Module.init() end

function Module.start()
	ArenaService.ParticipantEliminated:Connect(onParticipantEliminated)
end

return Module
