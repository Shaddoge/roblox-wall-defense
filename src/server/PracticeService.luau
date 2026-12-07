--!strict

--[[
	Solo Practice, a Studio-only harness for building Wall Defense without the
	Lobby, queue or an Arena Match. Each Player who joins gets their own
	Session, a copy of the Solo Court and a ball, and spawns on the Court. It
	grants no Rewards, Stats or Points, and does nothing outside Studio or when
	WallDefenseConfig.Practice.Enabled is false, so the Lobby, Free Battle and
	Arena behave as before.

	The Court itself knows nothing of this service (see Court), so the same
	Court can run under an Arena Match later.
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
local CourtRegistry = require(script.Parent.CourtRegistry)
local MovementGuard = require(script.Parent.MovementGuard)
local PlayerService = require(script.Parent.PlayerService)
local PowerBurstEnergy = require(script.Parent.PowerBurstEnergy)
local QueueService = require(script.Parent.QueueService)
local Session = require(script.Parent.Session)
local SessionService = require(script.Parent.SessionService)

type Session = Session.Session

type Practice = {
	Session: Session,
	Court: Court.Court,
	Slot: number,
	Trove: Trove.Trove,
}

local COURT_VENUE_ID = "SoloCourt"
-- Each Session's Court copy sits this far along X from the template, so
-- Players practicing at once do not share a floor
local COURT_SPACING_STUDS = 100
local SPAWN_HEIGHT = 3
local CHARACTER_LOAD_TIMEOUT_SECONDS = 10

local Module = {}

local template: Model? = nil
local practices: { [Player]: Practice? } = {}
local usedSlots: { [number]: true? } = {}

local function findTemplate(): Model?
	for _, venue in CollectionService:GetTagged("Venue") do
		if venue:IsA("Model") and venue:GetAttribute("VenueId") == COURT_VENUE_ID then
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

local function placeCharacterAsync(player: Player, practice: Practice)
	local character = player.Character
	if character == nil then
		return
	end

	local root = character:WaitForChild("HumanoidRootPart", CHARACTER_LOAD_TIMEOUT_SECONDS)
	-- Checked after the wait: the Player may have left, or practice ended
	if root == nil or player.Character ~= character or practices[player] ~= practice then
		return
	end

	practice.Court:PrepareCharacter(character)
	character:PivotTo(practice.Court:GetPlayerSpawn(player) + Vector3.new(0, SPAWN_HEIGHT, 0))
	MovementGuard.rebase(player)
end

local function endPractice(player: Player, keepBlocked: boolean?)
	local practice = practices[player]
	if practice == nil then
		return
	end

	practices[player] = nil
	usedSlots[practice.Slot] = nil
	practice.Trove:Destroy()
	-- Destroying the Session removes the Player from it, which calls back here
	-- and returns early
	SessionService.destroySession(practice.Session)

	if keepBlocked then
		return
	end

	-- Deferred so a Player who is leaving is not queued for an instant: the
	-- Queue refuses anyone without a PlayerService record once they are gone
	task.defer(QueueService.setBlocked, player, false)
end

local function startPractice(player: Player, courtTemplate: Model)
	if practices[player] ~= nil then
		return
	end

	-- Out of the Queue before the Session exists, so a Mode Vote cannot take
	-- them while they practice
	QueueService.setBlocked(player, true)

	local session = SessionService.createSession({ Capacity = 1 })
	local joinResult = SessionService.join(player, session)
	if not joinResult.Success then
		warn(`PracticeService: {player.Name} could not join Solo Practice ({joinResult.Reason})`)
		SessionService.destroySession(session)
		QueueService.setBlocked(player, false)
		return
	end

	local slot = claimSlot()
	local trove = Trove.new()

	local courtModel = trove:Add(courtTemplate:Clone())
	courtModel:PivotTo(courtTemplate:GetPivot() + Vector3.new(slot * COURT_SPACING_STUDS, 0, 0))
	courtModel.Parent = workspace

	local court = trove:Add(Court.new(courtModel))
	court.PowerBurstEnergy = trove:Add(PowerBurstEnergy.new(session))
	local practice: Practice = {
		Session = session,
		Court = court,
		Slot = slot,
		Trove = trove,
	}
	practices[player] = practice
	CourtRegistry.register(session, court)
	trove:Add(function()
		CourtRegistry.unregister(session)
	end)
	player:SetAttribute(PlayerAttributes.InCourt, true)
	trove:Add(function()
		player:SetAttribute(PlayerAttributes.InCourt, nil)
	end)

	-- Anything that removes the Player from the Session ends practice: leaving
	-- the game, or an Arena Match taking them
	trove:Connect(session.ParticipantRemoved, function(removed: Player)
		if removed == player then
			endPractice(player)
		end
	end)

	court:Start()
	task.spawn(placeCharacterAsync, player, practice)
end

local function onPlayerJoined(player: Player)
	local courtTemplate = template
	if courtTemplate == nil then
		return
	end
	startPractice(player, courtTemplate)
end

local function onCharacterSpawned(player: Player, _character: Model)
	local practice = practices[player]
	if practice ~= nil then
		task.spawn(placeCharacterAsync, player, practice)
	end
end

--[[
	For the Test Match harness. Whether the Player is in Solo Practice now.
]]
function Module.isPracticing(player: Player): boolean
	return practices[player] ~= nil
end

--[[
	Ends the Player's Solo Practice and leaves them out of the Queue and in no
	Session, for a caller that is taking them somewhere else and now owns the
	Queue block. Does nothing if they were not practicing.
]]
function Module.release(player: Player)
	endPractice(player, true)
end

--[[
	Starts Solo Practice for the Player, as when they join. Does nothing when
	practice is off or they are already practicing.
]]
function Module.begin(player: Player)
	onPlayerJoined(player)
end

function Module.init() end

function Module.start()
	local courtTemplate = findTemplate()
	if courtTemplate == nil then
		warn(`PracticeService: no Venue tagged with VenueId "{COURT_VENUE_ID}", so Solo Practice is disabled`)
		return
	end

	-- Hidden even when practice is off, so the placeholder Court is never
	-- left standing in the live world
	courtTemplate.Parent = ServerStorage

	if not (RunService:IsStudio() and WallDefenseConfig.Practice.Enabled) then
		return
	end
	template = courtTemplate

	PlayerService.PlayerJoined:Connect(onPlayerJoined)
	PlayerService.PlayerLeaving:Connect(endPractice)
	PlayerService.CharacterSpawned:Connect(onCharacterSpawned)

	-- PlayerService already admitted anyone who joined before this service
	-- started, so their PlayerJoined fired before the connection above.
	for _, player in Players:GetPlayers() do
		onPlayerJoined(player)
	end
end

return Module
