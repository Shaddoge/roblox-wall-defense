--!strict

--[[
	Wall Defense rules (Classic Defense and Breakthrough, picked by the mode's
	Id) for an Arena Match. They build an Arena from the Layout for the
	starting Player count, seat each Player in a Territory in seat order, and
	play a Court under DefenseRules. A goal eliminates its victim through
	ArenaService, which ends the Round; the Arena then contracts to the Layout
	for the Participants left (see contract), and the next Round launches in
	it. Who wins is decided as in LastStanding. A Match that reaches
	MatchSeconds is a Draw.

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
local PacingLog = require(script.Parent.Parent.PacingLog)
local PowerBurstEnergy = require(script.Parent.Parent.PowerBurstEnergy)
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

	local session = context.Session
	local lastStanding = LastStanding.new(context)
	local trove = Trove.new()
	local energy = trove:Add(PowerBurstEnergy.new(session))
	local random = Random.new()
	-- Nil unless Studio diagnostics are on
	local pacing = PacingLog.new(`Match {session.Id}`)

	-- The Participants in clockwise seat order, seat 1 first. Each Round's
	-- Layout seats the survivors in this order.
	local seats = table.clone(context.Players)
	-- Each Participant's color for the whole Match, by their starting seat, so
	-- the survivors keep theirs as the Layout changes
	local colors: { [Player]: Color3 } = {}
	for index, player in seats do
		local color = ArenaBuilder.seatColor(index)
		colors[player] = color
		player:SetAttribute(PlayerAttributes.MatchColor, color)
	end
	-- The model and Court of the Layout in play, replaced as the Arena contracts
	local arenaTrove: Trove.Trove? = nil
	-- Credited with the last goal: the next Round's ball is launched toward them
	local lastCredited: Player? = nil

	local function destroyArena()
		local arena = arenaTrove
		if arena ~= nil then
			arenaTrove = nil
			arena:Destroy()
		end
	end
	trove:Add(function()
		CourtRegistry.unregister(session)
		destroyArena()
		for player in colors do
			player:SetAttribute(PlayerAttributes.MatchColor, nil)
		end
	end)

	local function buildArena(seatOrder: { Player }): Court.Court
		local layoutConfig = WallDefenseConfig.Arena.Layouts[#seatOrder - 1]
		if layoutConfig == nil then
			error(`Wall Defense has no Arena Layout for {#seatOrder} Players`)
		end

		local layout = ArenaLayout.generate(layoutConfig)
		local arena = Trove.new()
		local seatColors: { [number]: Color3 } = {}
		for index, player in seatOrder do
			seatColors[index] = colors[player]
		end
		local model = arena:Add(ArenaBuilder.build(layout, ARENA_ORIGIN, workspace, {
			PanelsPerWall = variant.PanelsPerWall(),
			SeatColors = seatColors,
		}))
		local newCourt = arena:Add(Court.fromLayout(model, layout))
		newCourt.PowerBurstEnergy = energy
		arenaTrove = arena
		if pacing ~= nil then
			arena:Connect(newCourt.BallStruck, function()
				pacing:Struck(newCourt:GetLastStriker())
			end)
		end

		local territoryIds = newCourt:GetTerritoryIds()
		for index, player in seatOrder do
			local id = territoryIds[index]
			if id == nil or not newCourt:AssignTerritory(player, id) then
				error(`Wall Defense: the Court has no Territory for {player.Name}`)
			end
		end
		return newCourt
	end

	local court = buildArena(seats)
	CourtRegistry.register(session, court)

	local rules = trove:Add(DefenseRules.new(court, seats, {
		HitsPerPanel = variant.HitsPerPanel(),
	}))
	trove:Connect(rules.PanelHit, function(player: Player, panel: number, hitsLeft: number)
		print(`Wall Defense Match {session.Id}: {player.Name}'s Panel {panel} has {hitsLeft} hits left`)
		if pacing ~= nil then
			pacing:PanelHit(player)
		end
	end)
	trove:Connect(rules.PanelBroken, function(player: Player, panel: number)
		print(`Wall Defense Match {session.Id}: {player.Name}'s Panel {panel} is broken`)
	end)
	-- ArenaService announces the Goal and decides the Match once the victim
	-- leaves it
	trove:Connect(rules.Eliminated, function(victim: Player, credited: Player?)
		lastCredited = credited
		if pacing ~= nil then
			pacing:RoundEnded(victim)
		end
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
		if pacing ~= nil then
			pacing:Finished()
		end
		trove:Destroy()
	end)

	local function placeCharacter(player: Player, character: Model): boolean
		if court:IsDestroyed() or court:GetTerritoryOf(player) == nil then
			return false
		end

		court:PrepareCharacter(character)
		character:PivotTo(court:GetPlayerSpawn(player) + Vector3.new(0, SPAWN_HEIGHT, 0))
		MovementGuard.rebase(player)
		return true
	end

	--[[
		The Participants still in the Match, clockwise, starting with the one
		after the seat of outPlayer (seat 1 when there is none), so the
		neighbor who was next to the loser is the first to be moved up.
	]]
	local function orderSurvivors(outPlayer: Player?): { Player }
		local seatCount = #seats
		local outIndex = if outPlayer ~= nil then table.find(seats, outPlayer) else nil
		local first = if outIndex ~= nil then outIndex + 1 else 1

		local survivors: { Player } = {}
		for offset = 0, seatCount - 1 do
			local player = seats[(first - 1 + offset) % seatCount + 1]
			if session:HasParticipant(player) then
				table.insert(survivors, player)
			end
		end
		return survivors
	end

	--[[
		Replaces the Arena with the Layout for the Participants who remain, seats
		them clockwise from the one after outPlayer's seat, and hands their Wall
		hits to the new Court. The old Court's id is gone from the registry, so
		strikes, dashes and Ball messages made for it are refused or ignored, and
		each survivor's client is sent the new geometry before the next launch.
		Does nothing with fewer than two, as the Match is over then.
	]]
	local function contract(outPlayer: Player?)
		local survivors = orderSurvivors(outPlayer)
		if #survivors < 2 then
			return
		end

		seats = survivors
		-- Built after the old one is gone, as both stand at the same place
		destroyArena()
		court = buildArena(seats)
		CourtRegistry.register(session, court)
		rules:Rebind(court, seats)
		for _, player in seats do
			CourtBallService.resync(player)
		end
	end

	return {
		OnActiveStart = function()
			-- A Participant who left before the launch, with no round to end
			if session:GetParticipantCount() ~= #seats then
				contract(nil)
				for _, player in session:GetParticipants() do
					local character = player.Character
					if character ~= nil then
						placeCharacter(player, character)
					end
				end
			end

			local credited = lastCredited
			lastCredited = nil
			local target = if credited ~= nil and table.find(seats, credited) ~= nil
				then credited
				else seats[random:NextInteger(1, #seats)]
			-- Each Round starts again at Tier 0, before the first launch
			court:SetSpeedTier(0)
			if pacing ~= nil then
				pacing:RoundStarted(#seats)
			end
			court:Start(court:GetTerritoryOf(target))
		end,

		OnSpeedUp = function(level: number)
			court:SetSpeedTier(level)
			if pacing ~= nil then
				pacing:TierReached(level)
			end
		end,

		OnActiveEnd = function()
			-- Ends a Round no goal ended (a draw); a goal has already ended its own
			if pacing ~= nil then
				pacing:RoundEnded(nil)
			end
			court:Stop()
		end,

		OnParticipantDied = lastStanding.OnParticipantDied,

		Evaluate = lastStanding.Evaluate,

		OnTimeout = function()
			context.FinishMatch(nil)
		end,

		PlaceCharacter = placeCharacter,

		OnRoundEnd = contract,
	}
end

return Module
