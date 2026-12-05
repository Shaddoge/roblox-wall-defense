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

--[[
	Adds a row to the KO feed outside the Arena: `victim` was knocked out by
	`killer` (nil for self-damage or no credit, shown as "is out"). With
	`recipients` only those Players see it, so a Match's feed stays in the Match;
	without, everyone does. Rows show no KO count.
]]
function Module.announce(victim: Player, killer: Player?, recipients: { Player }?)
	local killerName = if killer ~= nil then killer.DisplayName else nil
	local killerUserId = if killer ~= nil then killer.UserId else nil
	if recipients == nil then
		KnockoutFeed:FireAllClients(victim.DisplayName, killerName, killerUserId, 0)
		return
	end

	for _, recipient in recipients do
		KnockoutFeed:FireClient(recipient, victim.DisplayName, killerName, killerUserId, 0)
	end
end

function Module.init() end

function Module.start()
	ArenaService.ParticipantEliminated:Connect(onParticipantEliminated)
end

return Module
