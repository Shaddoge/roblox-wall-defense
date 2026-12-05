--!strict

--[[
	Wall Defense rules (Classic Defense and Breakthrough, picked by the mode's
	Id) for an Arena Match. They build an Arena from the Layout for the
	starting Player count, seat each Player in a Territory in seat order, and
	play one Court under DefenseRules. A goal eliminates its victim through
	ArenaService, and who wins is decided as in LastStanding. A Match that
	reaches MatchSeconds is a Draw.

	The Arena stays standing through the Results, so nobody falls while they
	are shown, and is destroyed with the Match's Session.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trove = require(ReplicatedStorage.Packages.trove)

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local ArenaBuilder = require(script.Parent.Parent.ArenaBuilder)
local Court = require(script.Parent.Parent.Court)
local CourtBallService = require(script.Parent.Parent.CourtBallService)
local CourtRegistry = require(script.Parent.Parent.CourtRegistry)
local DefenseRules = require(script.Parent.Parent.DefenseRules)
local MovementGuard = require(script.Parent.Parent.MovementGuard)
local LastStanding = require(script.Parent.LastStanding)
local ModeTypes = require(script.Parent.ModeTypes)

type Variant = {
	PanelsPerWall: () -> number,
	HitsPerPanel: () -> number,
}

-- Per mode Id: the Panels per Wall and the hits each Panel takes. A Classic
-- Defense Wall is one Panel whose hits are its Lives.
local VARIANTS: { [string]: Variant? } = {
	ClassicDefense = {
		PanelsPerWall = function()
			return 1
		end,
		HitsPerPanel = function()
			return WallDefenseConfig.ClassicDefense.Lives
		end,
	},
	Breakthrough = {
		PanelsPerWall = function()
			return WallDefenseConfig.Breakthrough.PanelsPerWall
		end,
		HitsPerPanel = function()
			return WallDefenseConfig.Breakthrough.HitsPerPanel
		end,
	},
}
-- Clear of the Solo Courts at Z 500 and of the Layout preview. ArenaService
-- runs one Match at a time, so one place is enough.
local ARENA_ORIGIN = CFrame.new(0, 100, 2000)
local SPAWN_HEIGHT = 3

local Module = {}

function Module.new(context: ModeTypes.MatchContext): ModeTypes.ModeRules
	local mode = context.Mode
	local variant = VARIANTS[mode.Id]
	if variant == nil then
		error(`Wall Defense rules have no variant for Arena Mode "{mode.Id}"`)
	end
	local players = context.Players
	local layoutConfig = WallDefenseConfig.Arena.Layouts[#players - 1]
	if layoutConfig == nil then
		error(`Wall Defense has no Arena Layout for {#players} Players`)
	end

	local session = context.Session
	local lastStanding = LastStanding.new(context)
	local trove = Trove.new()
	local random = Random.new()

	local layout = ArenaLayout.generate(layoutConfig)
	local model = trove:Add(ArenaBuilder.build(layout, ARENA_ORIGIN, workspace, {
		PanelsPerWall = variant.PanelsPerWall(),
	}))
	local court = trove:Add(Court.fromLayout(model, layout))

	-- Each Player keeps their seat for the whole Match
	local territoryIds = court:GetTerritoryIds()
	for index, player in players do
		local id = territoryIds[index]
		if id == nil or not court:AssignTerritory(player, id) then
			error(`Wall Defense: the Court has no Territory for {player.Name}`)
		end
	end

	CourtRegistry.register(session, court)
	trove:Add(function()
		CourtRegistry.unregister(session)
	end)

	local rules = trove:Add(DefenseRules.new(court, players, {
		HitsPerPanel = variant.HitsPerPanel(),
	}))
	trove:Connect(rules.PanelHit, function(player: Player, panel: number, hitsLeft: number)
		print(`Wall Defense Match {session.Id}: {player.Name}'s Panel {panel} has {hitsLeft} hits left`)
	end)
	trove:Connect(rules.PanelBroken, function(player: Player, panel: number)
		print(`Wall Defense Match {session.Id}: {player.Name}'s Panel {panel} is broken`)
	end)
	-- ArenaService announces the Goal and decides the Match once the victim
	-- leaves it
	trove:Connect(rules.Eliminated, function(victim: Player, credited: Player?)
		context.Eliminate(victim, credited)
	end)

	-- Resynced because InCourt may stay true across Courts in one frame, and
	-- the client would not ask for the new one
	trove:Connect(session.ParticipantAdded, function(player: Player)
		player:SetAttribute(PlayerAttributes.InCourt, true)
		CourtBallService.resync(player)
	end)
	trove:Connect(session.ParticipantRemoved, function(player: Player)
		player:SetAttribute(PlayerAttributes.InCourt, nil)
		CourtBallService.resync(player)
	end)
	trove:Connect(session.Destroyed, function()
		trove:Destroy()
	end)

	return {
		OnActiveStart = function()
			court:Start(territoryIds[random:NextInteger(1, #players)])
		end,

		OnActiveEnd = function()
			court:Stop()
		end,

		OnParticipantDied = lastStanding.OnParticipantDied,

		Evaluate = lastStanding.Evaluate,

		OnTimeout = function()
			context.FinishMatch(nil)
		end,

		PlaceCharacter = function(player: Player, character: Model)
			if court:IsDestroyed() or court:GetTerritoryOf(player) == nil then
				return false
			end

			court:PrepareCharacter(character)
			character:PivotTo(court:GetPlayerSpawn(player) + Vector3.new(0, SPAWN_HEIGHT, 0))
			MovementGuard.rebase(player)
			return true
		end,
	}
end

return Module
