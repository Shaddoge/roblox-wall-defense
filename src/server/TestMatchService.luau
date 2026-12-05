--!strict

--[[
	The Test Match, a Studio-only harness for building Classic Defense and
	Breakthrough without the Lobby, queue or an Arena Match. It groups
	WallDefenseConfig.TestMatch.Players (2 to 4) Players who are in Solo
	Practice, gives them their own Session and a copy of a Court, and runs
	rounds: a Countdown, the rules (see DefenseRules), a Result, then a rematch
	on a fresh Court. Two Players use the Court of TestMatch.Mode; three or four
	use the FFA Court, where a side with no Player is neutral from the start and
	an eliminated Player stands on the spectator spot. It grants no Rewards,
	Stats or Points. A Player leaving, or being removed from the Session, ends
	the Match and the others return to Solo Practice.

	It does nothing outside Studio, or unless WallDefenseConfig.TestMatch and
	Practice are both enabled, so the Lobby, Free Battle and Arena behave as
	before. Courts and DefenseRules know nothing of this service.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Trove = require(ReplicatedStorage.Packages.trove)

local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local Court = require(script.Parent.Court)
local CourtBallService = require(script.Parent.CourtBallService)
local CourtRegistry = require(script.Parent.CourtRegistry)
local DefenseRules = require(script.Parent.DefenseRules)
local GoalFeedService = require(script.Parent.GoalFeedService)
local MovementGuard = require(script.Parent.MovementGuard)
local PlayerService = require(script.Parent.PlayerService)
local PracticeService = require(script.Parent.PracticeService)
local Session = require(script.Parent.Session)
local SessionService = require(script.Parent.SessionService)

type Session = Session.Session

-- One round on one Court. A rematch is a new Round, never a reset one.
type Round = {
	Court: Court.Court,
	Model: Model,
	Trove: Trove.Trove,
}

type Match = {
	Session: Session,
	Players: { Player },
	Slot: number,
	RoundNumber: number,
	Round: Round?,
	IsEnded: boolean,
	Trove: Trove.Trove,
}

-- What each mode plays on: the Court's VenueId and the hits each Panel takes. A
-- Classic Defense Wall is one Panel whose hits are its Lives.
local MODES: { [WallDefenseConfig.TestMatchMode]: { VenueId: string, HitsPerPanel: () -> number } } = {
	ClassicDefense = {
		VenueId = "DuelCourt",
		HitsPerPanel = function()
			return WallDefenseConfig.ClassicDefense.Lives
		end,
	},
	Breakthrough = {
		VenueId = "BreakthroughCourt",
		HitsPerPanel = function()
			return WallDefenseConfig.Breakthrough.HitsPerPanel
		end,
	},
}
-- The Court of a Match with more than two Players, for both modes
local FFA_VENUE_ID = "FfaCourt"
-- Each Match's Court copy sits this far along X from the template, so Matches
-- running at once do not share a floor
local COURT_SPACING_STUDS = 100
local SPAWN_HEIGHT = 3
local CHARACTER_LOAD_TIMEOUT_SECONDS = 10

local Module = {}

local template: Model? = nil
local matches: { [Player]: Match? } = {}
local usedSlots: { [number]: true? } = {}

local function getVenueId(): string
	if WallDefenseConfig.TestMatch.Players == 2 then
		return MODES[WallDefenseConfig.TestMatch.Mode].VenueId
	end
	return FFA_VENUE_ID
end

local function findTemplate(venueId: string): Model?
	for _, venue in CollectionService:GetTagged("Venue") do
		if venue:IsA("Model") and venue:GetAttribute("VenueId") == venueId then
			return venue
		end
	end
	return nil
end

local function claimSlot(): number
	local slot = 0
	while usedSlots[slot] do
		slot += 1
	end
	usedSlots[slot] = true
	return slot
end

local function placeCharacterAsync(player: Player, match: Match, round: Round)
	local character = player.Character
	if character == nil then
		return
	end

	local root = character:WaitForChild("HumanoidRootPart", CHARACTER_LOAD_TIMEOUT_SECONDS)
	-- Checked after the wait: the Player may have left, or the round ended
	if root == nil or player.Character ~= character or match.Round ~= round or match.IsEnded then
		return
	end

	round.Court:PrepareCharacter(character)
	character:PivotTo(round.Court:GetPlayerSpawn(player) + Vector3.new(0, SPAWN_HEIGHT, 0))
	MovementGuard.rebase(player)
end

local function onRoundFinished(match: Match, round: Round, winner: Player?)
	if match.Round ~= round then
		return
	end

	print(`Test Match {match.Session.Id}: {if winner then winner.Name else "nobody"} wins`)
	-- Deferred so the round is not torn down from inside this thread, which is
	-- the thread its own trove would cancel
	round.Trove:Add(task.delay(WallDefenseConfig.TestMatch.ResultSeconds, function()
		task.defer(Module._StartRound, match)
	end))
end

function Module._StartRound(match: Match)
	local courtTemplate = template
	if match.IsEnded or courtTemplate == nil then
		return
	end

	local previous = match.Round
	if previous ~= nil then
		match.Round = nil
		match.Trove:Remove(previous.Trove)
	end

	match.RoundNumber += 1
	local trove = match.Trove:Extend()
	-- A fresh copy each round, since a broken Wall hides its part
	local model = trove:Add(courtTemplate:Clone())
	model:PivotTo(courtTemplate:GetPivot() + Vector3.new(match.Slot * COURT_SPACING_STUDS, 0, 0))
	model.Parent = workspace
	-- Classic Defense is one Wall per side on the FFA Court's three Panels
	local court = trove:Add(Court.new(model, { MergePanels = WallDefenseConfig.TestMatch.Mode == "ClassicDefense" }))
	local round: Round = { Court = court, Model = model, Trove = trove }
	match.Round = round

	-- In the order of GetTerritoryIds; each Player keeps their Territory for the
	-- whole Match
	local territoryIds = court:GetTerritoryIds()
	for index, player in match.Players do
		local id = territoryIds[index]
		if id == nil or not court:AssignTerritory(player, id) then
			error(`Test Match: the Court has no Territory for {player.Name}`)
		end
	end
	-- A side nobody owns is a neutral wall from the start
	for index = #match.Players + 1, #territoryIds do
		court:CloseTerritory(territoryIds[index])
	end

	CourtRegistry.register(match.Session, court)
	trove:Add(function()
		CourtRegistry.unregister(match.Session)
	end)

	local rules = trove:Add(DefenseRules.new(court, match.Players, {
		HitsPerPanel = MODES[WallDefenseConfig.TestMatch.Mode].HitsPerPanel(),
	}))
	trove:Connect(rules.PanelHit, function(player: Player, panel: number, hitsLeft: number)
		print(`Test Match {match.Session.Id}: {player.Name}'s Panel {panel} has {hitsLeft} hits left`)
	end)
	trove:Connect(rules.PanelBroken, function(player: Player, panel: number)
		print(`Test Match {match.Session.Id}: {player.Name}'s Panel {panel} is broken`)
	end)
	-- A goal is a Goal for whoever DefenseRules credits; a self goal has none
	trove:Connect(rules.Eliminated, function(victim: Player, credited: Player?)
		GoalFeedService.announce(victim, credited, match.Players)
		-- Court:GetPlayerSpawn gives an eliminated Player the spectator spot
		task.spawn(placeCharacterAsync, victim, match, round)
	end)
	trove:Connect(rules.Finished, function(winner: Player?)
		onRoundFinished(match, round, winner)
	end)

	for _, player in match.Players do
		CourtBallService.resync(player)
		task.spawn(placeCharacterAsync, player, match, round)
	end

	-- The first launch alternates between rounds, toward each Player in turn
	local launchToward = territoryIds[(match.RoundNumber - 1) % #match.Players + 1]
	trove:Add(task.delay(WallDefenseConfig.TestMatch.CountdownSeconds, function()
		court:Start(launchToward)
	end))
end

-- `removed` is a Player already out of the Session: they are not sent back
function Module._EndMatch(match: Match, removed: Player?)
	if match.IsEnded then
		return
	end

	match.IsEnded = true
	match.Round = nil
	for _, player in match.Players do
		matches[player] = nil
	end
	usedSlots[match.Slot] = nil
	match.Trove:Destroy()

	for _, player in match.Players do
		if player ~= removed and PlayerService.getRecord(player) ~= nil then
			PracticeService.begin(player)
			-- InCourt went false and true again in one frame, so the client may
			-- never see it change and ask for the new Court itself
			CourtBallService.resync(player)
		end
	end
	task.defer(Module._TryPair)
end

function Module._StartMatch(players: { Player })
	for _, player in players do
		PracticeService.release(player)
	end

	local session = SessionService.createSession({ Capacity = #players })
	for _, player in players do
		local joinResult = SessionService.join(player, session)
		if not joinResult.Success then
			warn(`TestMatchService: {player.Name} could not join the Match ({joinResult.Reason})`)
			SessionService.destroySession(session)
			for _, practicer in players do
				PracticeService.begin(practicer)
			end
			return
		end
	end

	local slot = claimSlot()
	local trove = Trove.new()

	local match: Match = {
		Session = session,
		Players = players,
		Slot = slot,
		RoundNumber = 0,
		Round = nil,
		IsEnded = false,
		Trove = trove,
	}
	for _, player in players do
		matches[player] = match
		player:SetAttribute(PlayerAttributes.InCourt, true)
	end
	trove:Add(function()
		for _, player in players do
			player:SetAttribute(PlayerAttributes.InCourt, nil)
		end
	end)
	-- Anything that removes a Player from the Session ends the Match: leaving
	-- the game, or an Arena Match taking them
	trove:Connect(session.ParticipantRemoved, function(removed: Player)
		Module._EndMatch(match, removed)
	end)
	trove:Add(function()
		SessionService.destroySession(session)
	end)

	Module._StartRound(match)
end

function Module._TryPair()
	local courtTemplate = template
	if courtTemplate == nil then
		return
	end

	local waiting: { Player } = {}
	for _, player in Players:GetPlayers() do
		if PracticeService.isPracticing(player) then
			table.insert(waiting, player)
		end
	end

	local count = WallDefenseConfig.TestMatch.Players
	while #waiting >= count do
		local group: { Player } = {}
		for _ = 1, count do
			table.insert(group, table.remove(waiting, 1) :: Player)
		end
		Module._StartMatch(group)
	end
end

local function onCharacterSpawned(player: Player, _character: Model)
	local match = matches[player]
	local round = if match then match.Round else nil
	if match ~= nil and round ~= nil then
		task.spawn(placeCharacterAsync, player, match, round)
	end
end

function Module.init() end

function Module.start()
	-- Every mode's Court is hidden even when the Test Match is off, so a
	-- placeholder Court is never left standing in the live world
	local venueIds = { FFA_VENUE_ID }
	for _, mode in MODES do
		table.insert(venueIds, mode.VenueId)
	end
	for _, id in venueIds do
		local modelTemplate = findTemplate(id)
		if modelTemplate ~= nil then
			modelTemplate.Parent = ServerStorage
		end
	end

	local venueId = getVenueId()
	local courtTemplate = findTemplate(venueId)
	if courtTemplate == nil then
		warn(`TestMatchService: no Venue tagged with VenueId "{venueId}", so the Test Match is disabled`)
		return
	end

	if not (RunService:IsStudio() and WallDefenseConfig.TestMatch.Enabled and WallDefenseConfig.Practice.Enabled) then
		return
	end
	template = courtTemplate

	-- Deferred: Solo Practice starts in its own PlayerJoined handler, and a
	-- Player is paired only once they are in it
	PlayerService.PlayerJoined:Connect(function()
		task.defer(Module._TryPair)
	end)
	PlayerService.CharacterSpawned:Connect(onCharacterSpawned)
	task.defer(Module._TryPair)
end

return Module
