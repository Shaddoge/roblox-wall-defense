--!strict

--[[
	Runs Arena Matches on the Arena Venue. Who plays is decided elsewhere
	(MatchmakingService); this service owns the Session once it starts.

	A Match runs Countdown (Participants held in place), Active (until the
	timer runs out or one Team is left) and Results. Then everyone returns to
	the Lobby, is queued again and the Venue frees up. The phase is published
	through MatchmakingStateStore so clients can show it.

	What happens inside active play and who wins belongs to the mode's rules
	(see Modes/ModeTypes). This service only asks them: whether a death
	eliminates the Participant, whether the Match is decided, and the outcome
	at the timeout. An eliminated Participant leaves the Match, respawns in the
	Lobby and is queued again. With Rounds, an elimination that leaves several
	Teams starts a new round: the survivors are reset and held in place for an
	intermission.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Packages.signal)
local Trove = require(ReplicatedStorage.Packages.trove)

local ArenaModes = require(ReplicatedStorage.Shared.ArenaModes)
local ArenaRewards = require(ReplicatedStorage.Shared.ArenaRewards)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local MatchmakingStateStore = require(script.Parent.MatchmakingStateStore)
local PlayerService = require(script.Parent.PlayerService)
local ProfileService = require(script.Parent.ProfileService)
local QueueService = require(script.Parent.QueueService)
local SessionService = require(script.Parent.SessionService)
local LastStandingRules = require(script.Parent.Modes.LastStanding)
local ModeTypes = require(script.Parent.Modes.ModeTypes)
local ScoreRules = require(script.Parent.Modes.Score)
local WallDefenseRules = require(script.Parent.Modes.WallDefense)

local VENUE_ID = "Arena"
-- Studs above a spawn marker, so the character drops onto the venue instead
-- of appearing inside it
local SPAWN_HEIGHT = 3
local CHARACTER_LOAD_TIMEOUT_SECONDS = 5
local COUNTDOWN_SECONDS = 3
local RESULTS_SECONDS = 10
-- Placeholder reaction to a speed-up: Participants run faster
local BASE_WALK_SPEED = 16
local WALK_SPEED_PER_LEVEL = 4

local SessionModule = require(script.Parent.Session)
type Session = SessionModule.Session
type ArenaMode = ArenaModes.ArenaMode
export type MatchPhase = "Countdown" | "Active" | "Intermission" | "Results"

-- The rules a mode plays by, picked by its RulesId, else its EndCondition
local rulesFactories: { [string]: ModeTypes.RulesFactory? } = {
	LastStanding = LastStandingRules.new,
	Score = ScoreRules.new,
	WallDefense = WallDefenseRules.new,
}

local Module = {
	VenueFreed = Signal.new() :: Signal.Signal<>,
	-- Fires with the new speed level at each of the mode's speed-up checkpoints
	SpeedUp = Signal.new() :: Signal.Signal<number>,
	-- Fires when a Participant is eliminated, with the Participant who credited
	-- the Goal (if any) and how many Goals that Participant has this Match
	ParticipantEliminated = Signal.new() :: Signal.Signal<Player, Player?, number>,
}

local spawnPoints: { BasePart } = {}
local tokenArea: BasePart? = nil
local matchRules: ModeTypes.ModeRules? = nil
local matchSession: Session? = nil
local matchMode: ArenaMode? = nil
local matchTrove: Trove.Trove? = nil
local participantTroves: { [Player]: Trove.Trove? } = {}
local teams: { [Player]: number? } = {}
-- Every Participant's Team as the Match started, kept when they leave, so an
-- eliminated teammate still shares the Win
local startingTeams: { [Player]: number } = {}
-- Display names per Team, kept from the start so the Results can name members who already died
local teamNames: { [number]: { string } } = {}
local matchPhase: MatchPhase? = nil
local phaseThread: thread? = nil
local speedUpThreads: { thread } = {}
local speedLevel = 0
local matchTimeoutThread: thread? = nil
-- A round's pending reset of its survivors, while the goal plays out
local resetThread: thread? = nil
local roundNumber = 0
-- Goals credited this Match, and the credited killer for a death already in progress
local goalCounts: { [Player]: number? } = {}
local pendingKillers: { [Player]: Player? } = {}
local pendingAssists: { [Player]: { Player }? } = {}
-- Participants being eliminated without dying, until they leave the Match
local pendingEliminations: { [Player]: true? } = {}
-- Eliminated without dying: out of the Match, but still standing in the Arena
-- until the Arena changes or the Match ends
local awaitingLobby: { [Player]: true? } = {}
-- Set once the Outcome Rewards are granted, so a Match never pays out twice
local hasGrantedOutcome = false
local frozenRoots: { [Player]: BasePart? } = {}
local lobbySpawn: BasePart? = nil
local placedCount = 0
local random = Random.new()

--[[
	Splits the Players into Teams of the mode's size in a random order. The
	last Team may be short, so an odd count still lets everyone play.
]]
local function assignTeams(players: { Player }, teamSize: number): { [Player]: number? }
	local shuffled = table.clone(players)
	random:Shuffle(shuffled)

	local assigned: { [Player]: number? } = {}
	for index, player in shuffled do
		assigned[player] = math.ceil(index / teamSize)
	end
	return assigned
end

local function findSpawnPoints(): { BasePart }
	for _, venue in CollectionService:GetTagged("Venue") do
		if venue:GetAttribute("VenueId") == VENUE_ID then
			local points = {}
			for _, descendant in venue:GetDescendants() do
				if descendant:IsA("BasePart") and descendant:HasTag("VenueSpawn") then
					table.insert(points, descendant)
				end
			end
			return points
		end
	end
	return {}
end

local function findTokenArea(): BasePart?
	for _, venue in CollectionService:GetTagged("Venue") do
		if venue:GetAttribute("VenueId") == VENUE_ID then
			for _, descendant in venue:GetDescendants() do
				if descendant:IsA("BasePart") and descendant:HasTag("TokenArea") then
					return descendant
				end
			end
		end
	end
	return nil
end

local function findLobbySpawn(): BasePart?
	for _, lobby in CollectionService:GetTagged("Lobby") do
		local spawnLocation = lobby:FindFirstChildWhichIsA("SpawnLocation", true)
		if spawnLocation ~= nil then
			return spawnLocation
		end
	end
	return nil
end

-- A mode may have taken away jumping (see Court:PrepareCharacter), so the
-- Lobby gets the place's own values back
local function restoreJumping(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.UseJumpPower = StarterPlayer.CharacterUseJumpPower
		humanoid.JumpHeight = StarterPlayer.CharacterJumpHeight
		humanoid.JumpPower = StarterPlayer.CharacterJumpPower
	end
end

local function moveToLobby(player: Player)
	local character = player.Character
	local spawnLocation = lobbySpawn
	if character ~= nil then
		restoreJumping(character)
		if spawnLocation ~= nil then
			character:PivotTo(spawnLocation.CFrame + Vector3.new(0, SPAWN_HEIGHT, 0))
		end
	end
end

local function setMatchPhase(newPhase: MatchPhase?, duration: number?, onEnded: (() -> ())?)
	local thread = phaseThread
	if thread ~= nil then
		task.cancel(thread)
		phaseThread = nil
	end

	matchPhase = newPhase
	MatchmakingStateStore.set("MatchPhase", newPhase)
	MatchmakingStateStore.set("MatchPhaseEndsAt", if duration then workspace:GetServerTimeNow() + duration else nil)
	if newPhase == nil then
		MatchmakingStateStore.set("MatchResult", nil)
		MatchmakingStateStore.set("SpeedLevel", nil)
		MatchmakingStateStore.set("SpeedUpAt", nil)
		MatchmakingStateStore.set("Round", nil)
		MatchmakingStateStore.set("RoundResult", nil)
	end

	if duration ~= nil and onEnded ~= nil then
		phaseThread = task.delay(duration, function()
			phaseThread = nil
			onEnded()
		end)
	end
end

local function placeOnVenueAsync(player: Player, character: Model, spawnIndex: number)
	local root = character:WaitForChild("HumanoidRootPart", CHARACTER_LOAD_TIMEOUT_SECONDS)
	local currentSession = matchSession
	if
		root == nil
		or player.Character ~= character
		or currentSession == nil
		or not currentSession:HasParticipant(player)
	then
		return
	end

	local rules = matchRules
	local placeCharacter = if rules ~= nil then rules.PlaceCharacter else nil
	if placeCharacter == nil or not placeCharacter(player, character) then
		local spawnPoint = spawnPoints[(spawnIndex - 1) % #spawnPoints + 1]
		character:PivotTo(spawnPoint.CFrame + Vector3.new(0, SPAWN_HEIGHT, 0))
	end

	if matchPhase == "Countdown" or matchPhase == "Intermission" then
		root.Anchored = true
		frozenRoots[player] = root
	end
end

local function unfreeze(player: Player)
	local root = frozenRoots[player]
	frozenRoots[player] = nil
	if root ~= nil then
		root.Anchored = false
	end
end

-- Reward amounts come from config and may be 0, which grants nothing
local function grantCoins(player: Player, amount: number)
	if amount > 0 then
		ProfileService.addCoins(player, amount)
	end
end

local function onParticipantDied(player: Player)
	local killer = pendingKillers[player]
	local assists = pendingAssists[player] or {}
	pendingKillers[player] = nil
	pendingAssists[player] = nil

	-- Only a death the rules call an elimination removes the Participant. Others
	-- respawn on the Venue through onCharacterSpawned.
	local rules = matchRules
	local mode = matchMode
	local currentSession = matchSession
	if rules == nil or mode == nil or currentSession == nil or not rules.OnParticipantDied(player) then
		return
	end
	local rewards = ArenaRewards.getForMode(mode.Id)

	-- A killer who already left the Match, or the victim themselves, earns no Goal
	if killer == player or (killer ~= nil and not currentSession:HasParticipant(killer)) then
		killer = nil
	end

	local killerGoals = 0
	if killer ~= nil then
		killerGoals = (goalCounts[killer] or 0) + 1
		goalCounts[killer] = killerGoals
		ProfileService.addStat(killer, "Goals", 1)
		grantCoins(killer, rewards.KoCoins)
	end

	-- Each assisting Participant is paid once, and never the victim or killer
	local paidAssists: { [Player]: boolean } = {}
	for _, assister in assists do
		if
			assister ~= player
			and assister ~= killer
			and not paidAssists[assister]
			and currentSession:HasParticipant(assister)
		then
			paidAssists[assister] = true
			grantCoins(assister, rewards.AssistCoins)
		end
	end
	Module.ParticipantEliminated:Fire(player, killer, killerGoals)

	SessionService.leave(player)
	QueueService.requeue(player)
end

-- A mode that handles speed-ups itself (OnSpeedUp) keeps every Participant's
-- movement the same, so the walk-speed reaction applies only to the others
local function walkSpeedAt(level: number): number
	local rules = matchRules
	if rules ~= nil and rules.OnSpeedUp ~= nil then
		return BASE_WALK_SPEED
	end
	return BASE_WALK_SPEED + WALK_SPEED_PER_LEVEL * level
end

--[[
	Watches the Participant's living character: moves it onto the Venue and
	ends their Match when it dies. A Participant who was dead when the Match
	started gets this when they respawn.
]]
local function enterCharacter(player: Player, character: Model)
	local trove = participantTroves[player]
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if trove == nil or humanoid == nil or humanoid.Health <= 0 then
		return
	end

	trove:Connect(humanoid.Died, function()
		onParticipantDied(player)
	end)
	-- A respawned Participant joins at the Match's current speed
	humanoid.WalkSpeed = walkSpeedAt(speedLevel)

	-- Each arrival takes the next spawn, so Participants never share one
	placedCount += 1
	task.spawn(placeOnVenueAsync, player, character, placedCount)
end

local function onParticipantAdded(player: Player)
	participantTroves[player] = Trove.new()
	player:SetAttribute(PlayerAttributes.Team, teams[player])

	local character = player.Character
	if character ~= nil then
		enterCharacter(player, character)
	end
end

local function clearSpeedUps()
	for _, thread in speedUpThreads do
		task.cancel(thread)
	end
	speedUpThreads = {}
end

local function setWalkSpeed(player: Player, walkSpeed: number)
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		humanoid.WalkSpeed = walkSpeed
	end
end

-- Moves the Participants eliminated without dying to the Lobby
local function sendEliminatedToLobby()
	local waiting = awaitingLobby
	awaitingLobby = {}
	for player in waiting do
		if player.Parent ~= nil then
			setWalkSpeed(player, BASE_WALK_SPEED)
			moveToLobby(player)
		end
	end
end

local function onSpeedUp(level: number)
	local currentSession = matchSession
	if currentSession == nil then
		return
	end
	local rules = matchRules
	if rules ~= nil and rules.OnSpeedUp ~= nil then
		rules.OnSpeedUp(level)
		return
	end
	for _, player in currentSession:GetParticipants() do
		setWalkSpeed(player, walkSpeedAt(level))
	end
end

local function endActive()
	local rules = matchRules
	if rules ~= nil then
		rules.OnActiveEnd()
	end
end

local function clearReset()
	local thread = resetThread
	if thread ~= nil then
		task.cancel(thread)
		resetThread = nil
	end
end

local function clearMatchTimeout()
	local thread = matchTimeoutThread
	if thread ~= nil then
		task.cancel(thread)
		matchTimeoutThread = nil
	end
end

local function endMatch()
	local currentSession = matchSession
	if currentSession == nil then
		return
	end

	local participants = currentSession:GetParticipants()
	sendEliminatedToLobby()
	matchSession = nil
	matchMode = nil
	startingTeams = {}
	clearSpeedUps()
	clearMatchTimeout()
	clearReset()
	endActive()
	matchRules = nil
	setMatchPhase(nil)
	-- Destroyed before the trove, so ParticipantRemoved still cleans up each
	-- Participant's Team and connections
	SessionService.destroySession(currentSession)
	local trove = matchTrove
	if trove ~= nil then
		trove:Destroy()
		matchTrove = nil
	end

	for _, player in participants do
		setWalkSpeed(player, BASE_WALK_SPEED)
		moveToLobby(player)
		QueueService.requeue(player)
	end
	Module.VenueFreed:Fire()
end

--[[
	Names a Team's members for an announcement, such as "Ann & Bo win!". The
	names were saved at the start, so members who left still show.
]]
local function describeWin(team: number): string
	local names = teamNames[team]
	if names == nil then
		return "Draw"
	end

	local verb = if #names == 1 then "wins" else "win"
	return `{table.concat(names, " & ")} {verb}!`
end

--[[
	Grants the Match's Outcome to every starting Participant still in the
	server, eliminated ones included, once per Match. Each gets the completion
	Coins. Each member of the winning Team also gets a Win, the win Coins and a
	longer Win Streak, and everyone else loses their streak. A Draw changes no
	Stats.
]]
local function grantRewards(mode: ArenaMode, winningTeam: number?)
	if hasGrantedOutcome then
		return
	end
	hasGrantedOutcome = true

	local rewards = ArenaRewards.getForMode(mode.Id)
	local winStat: ProfileService.StatName = if mode.TeamSize == 1 then "SoloWins" else "TeamWins"
	for player, team in startingTeams do
		grantCoins(player, rewards.CompletionCoins)
		if winningTeam == nil then
			continue
		end

		if team == winningTeam then
			ProfileService.addStat(player, winStat, 1)
			ProfileService.addStat(player, "WinStreak", 1)
			grantCoins(player, rewards.WinCoins)
		else
			ProfileService.resetStat(player, "WinStreak")
		end
	end
end

--[[
	Disconnecting before the Match is decided counts as a loss. Results never
	reach a Player who already left, so their streak resets here.
]]
local function onPlayerLeaving(player: Player)
	if startingTeams[player] == nil or matchPhase == "Results" then
		return
	end
	startingTeams[player] = nil
	ProfileService.resetStat(player, "WinStreak")
end

local function finishMatch(winningTeam: number?, detail: string?)
	local mode = matchMode
	if mode == nil or (matchPhase ~= "Active" and matchPhase ~= "Intermission") then
		return
	end
	clearSpeedUps()
	clearMatchTimeout()
	clearReset()
	endActive()

	local resultText = "Draw"
	if winningTeam ~= nil then
		resultText = describeWin(winningTeam)
		if detail ~= nil then
			resultText ..= ` {detail}`
		end
	end
	MatchmakingStateStore.set("MatchResult", resultText)
	grantRewards(mode, winningTeam)
	setMatchPhase("Results", RESULTS_SECONDS, endMatch)
end

-- Assigned below; rounds start the next round when an intermission ends.
local startActive: () -> ()

-- The Player's name as rich text, in their Match color when the mode gave one
local function describePlayer(player: Player): string
	local name = player.DisplayName:gsub("[&<>\"']", {
		["&"] = "&amp;",
		["<"] = "&lt;",
		[">"] = "&gt;",
		['"'] = "&quot;",
		["'"] = "&apos;",
	})
	local color = player:GetAttribute(PlayerAttributes.MatchColor)
	if typeof(color) == "Color3" then
		return `<font color="#{color:ToHex()}">{name}</font>`
	end
	return name
end

--[[
	Resets the survivors for the next round: the mode rebuilds its Arena
	(OnRoundEnd), then each survivor gets a fresh character, or with
	ResetCharacters = false keeps theirs and is placed again.
]]
local function resetSurvivors(outPlayer: Player?)
	local currentSession = matchSession
	local rules = matchRules
	local mode = matchMode
	local rounds = if mode ~= nil then mode.Rounds else nil
	if currentSession == nil or rules == nil or rounds == nil then
		return
	end

	-- Before the Arena changes, so nobody is left standing on the old floor
	sendEliminatedToLobby()
	local onRoundEnd = rules.OnRoundEnd
	if onRoundEnd ~= nil then
		onRoundEnd(outPlayer)
	end

	for _, player in currentSession:GetParticipants() do
		if rounds.ResetCharacters ~= false then
			task.spawn(function()
				player:LoadCharacter()
			end)
			continue
		end

		-- A dead survivor is placed by enterCharacter when they respawn
		local character = player.Character
		local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
		if character ~= nil and humanoid ~= nil and humanoid.Health > 0 then
			placedCount += 1
			task.spawn(placeOnVenueAsync, player, character, placedCount)
		end
	end
end

--[[
	Ends the current round, either because a Participant was eliminated or
	because the round timer ran out (a drawn round). The survivors are reset
	after RoundConfig.ResetDelaySeconds, so the goal can play out first, and are
	held in place for the rest of the intermission. A mode with OnRoundEnd
	hears of a Participant who leaves during the intermission too, which does
	not restart it; one who leaves before the delay is over is counted when it
	ends.
]]
local function endRound(outPlayer: Player?)
	local mode = matchMode
	local currentSession = matchSession
	local rules = matchRules
	local rounds = if mode ~= nil then mode.Rounds else nil
	if currentSession == nil or rules == nil or rounds == nil then
		return
	end

	local isRepeat = matchPhase == "Intermission" and rules.OnRoundEnd ~= nil
	if matchPhase ~= "Active" and not isRepeat then
		return
	end

	local delay = math.min(rounds.ResetDelaySeconds or 0, rounds.IntermissionSeconds)
	if isRepeat and resetThread ~= nil then
		return
	end

	if not isRepeat then
		clearSpeedUps()
		local result = if outPlayer ~= nil then `{describePlayer(outPlayer)} is out!` else `Round {roundNumber} draw`
		MatchmakingStateStore.set("RoundResult", result)
		setMatchPhase("Intermission", rounds.IntermissionSeconds, startActive)
	end

	if delay > 0 then
		resetThread = task.delay(delay, function()
			resetThread = nil
			if matchSession == currentSession and matchPhase == "Intermission" then
				resetSurvivors(outPlayer)
			end
		end)
	else
		resetSurvivors(outPlayer)
	end
end

--[[
	Asks the mode's rules whether the Match, or the round, is decided now.
	leftPlayer is the Participant who just left, if any.
]]
local function evaluateMatch(leftPlayer: Player?)
	local rules = matchRules
	if rules == nil or (matchPhase ~= "Active" and matchPhase ~= "Intermission") then
		return
	end
	rules.Evaluate(leftPlayer)
end

local function finishOnTimeout()
	local rules = matchRules
	if rules ~= nil then
		rules.OnTimeout()
	end
end

local function onActiveTimeout()
	local mode = matchMode
	if mode == nil then
		return
	end

	if mode.Rounds ~= nil then
		endRound(nil)
	else
		finishOnTimeout()
	end
end

startActive = function()
	local mode = matchMode
	local currentSession = matchSession
	if mode == nil or currentSession == nil then
		return
	end

	clearReset()
	for player in frozenRoots do
		unfreeze(player)
	end

	local rounds = mode.Rounds
	roundNumber += 1
	speedLevel = 0
	if rounds ~= nil then
		MatchmakingStateStore.set("Round", roundNumber)
		MatchmakingStateStore.set("RoundResult", nil)
		setMatchPhase("Active", rounds.RoundSeconds, onActiveTimeout)
		if matchTimeoutThread == nil then
			matchTimeoutThread = task.delay(mode.MatchSeconds, function()
				matchTimeoutThread = nil
				finishOnTimeout()
			end)
		end
	else
		setMatchPhase("Active", mode.MatchSeconds, onActiveTimeout)
	end

	local rules = matchRules
	if rules ~= nil then
		rules.OnActiveStart()
	end

	for _, seconds in mode.SpeedUpSeconds do
		table.insert(
			speedUpThreads,
			task.delay(seconds, function()
				speedLevel += 1
				MatchmakingStateStore.set("SpeedLevel", speedLevel)
				MatchmakingStateStore.set("SpeedUpAt", workspace:GetServerTimeNow())
				Module.SpeedUp:Fire(speedLevel)
			end)
		)
	end
	evaluateMatch(nil)
end

local function onParticipantRemoved(player: Player)
	teams[player] = nil
	player:SetAttribute(PlayerAttributes.Team, nil)
	goalCounts[player] = nil
	pendingKillers[player] = nil
	pendingEliminations[player] = nil
	unfreeze(player)

	local trove = participantTroves[player]
	if trove ~= nil then
		trove:Destroy()
		participantTroves[player] = nil
	end

	local currentSession = matchSession
	if currentSession == nil then
		return
	end
	if currentSession:GetParticipantCount() == 0 then
		endMatch()
	else
		evaluateMatch(player)
	end
end

local function onCharacterSpawned(player: Player, character: Model)
	local currentSession = matchSession
	if currentSession ~= nil and currentSession:HasParticipant(player) then
		enterCharacter(player, character)
	end
end

function Module.isVenueFree(): boolean
	return #spawnPoints > 0 and matchSession == nil
end

--[[
	Starts a Match for the given Players, pulling each out of whatever Session
	they are in. Returns false when the Venue is missing or already in use.
]]
function Module.startMatch(mode: ArenaMode, players: { Player }): boolean
	if not Module.isVenueFree() then
		return false
	end
	local rulesId = mode.RulesId or mode.EndCondition
	local rulesFactory = rulesFactories[rulesId]
	if rulesFactory == nil then
		error(`Arena Mode "{mode.Id}" names unknown rules "{rulesId}"`)
	end

	local session = SessionService.createSession({ Capacity = mode.MaxPlayers })
	local trove = Trove.new()
	trove:Connect(session.ParticipantAdded, onParticipantAdded)
	trove:Connect(session.ParticipantRemoved, onParticipantRemoved)
	matchSession = session
	matchMode = mode
	matchTrove = trove
	placedCount = 0
	speedLevel = 0
	roundNumber = 0
	goalCounts = {}
	pendingKillers = {}
	pendingAssists = {}
	pendingEliminations = {}
	awaitingLobby = {}
	hasGrantedOutcome = false
	setMatchPhase("Countdown", COUNTDOWN_SECONDS, startActive)
	-- Assigned before anyone joins, so ParticipantAdded can publish the Team
	teams = assignTeams(players, mode.TeamSize)
	startingTeams = table.clone(teams) :: { [Player]: number }
	teamNames = {}
	for player, team in teams do
		local names = teamNames[team] or {}
		table.insert(names, player.DisplayName)
		teamNames[team] = names
	end

	local context: ModeTypes.MatchContext = {
		Session = session,
		Mode = mode,
		Players = table.clone(players),
		TokenArea = tokenArea,
		GetTeam = function(player: Player)
			return teams[player]
		end,
		FinishMatch = finishMatch,
		EndRound = endRound,
		Eliminate = function(player: Player, killer: Player?, assists: { Player }?)
			return Module.eliminate(player, killer, assists)
		end,
	}
	matchRules = rulesFactory(context)

	for _, player in players do
		QueueService.endReservation(player)
		local result = SessionService.join(player, session)
		if not result.Success then
			QueueService.requeue(player)
		end
	end

	-- Everyone may have disconnected during the countdown
	if session:GetParticipantCount() == 0 then
		endMatch()
	end
	return true
end

function Module.getMatchSession(): Session?
	return matchSession
end

function Module.getMatchMode(): ArenaMode?
	return matchMode
end

--[[
	How a mode eliminates a Participant. It defeats their character, and the
	usual death handling removes them from the Match and returns them to the
	Lobby; a mode with EliminationKillsCharacter = false removes them and moves
	their living character to the Lobby instead. Returns false when the Player is not in the current Match. Pass the
	killer, if the mode has one, to credit them the Goal, and any Participants
	the mode counts as assisting to pay them the assist Coins.
]]
function Module.eliminate(player: Player, killer: Player?, assists: { Player }?): boolean
	local currentSession = matchSession
	if currentSession == nil or not currentSession:HasParticipant(player) then
		return false
	end

	local mode = matchMode
	if mode ~= nil and mode.EliminationKillsCharacter == false then
		if pendingEliminations[player] then
			return false
		end

		-- Deferred, as a death's handler would be: the caller is still in the
		-- middle of the rules that decided this
		pendingEliminations[player] = true
		pendingKillers[player] = killer
		pendingAssists[player] = if assists ~= nil then table.clone(assists) else nil
		task.defer(function()
			if matchSession == currentSession and currentSession:HasParticipant(player) then
				onParticipantDied(player)
				awaitingLobby[player] = true
			end
		end)
		return true
	end

	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 then
		return false
	end

	pendingKillers[player] = killer
	pendingAssists[player] = if assists ~= nil then table.clone(assists) else nil
	humanoid.Health = 0
	return true
end

function Module.getTeam(player: Player): number?
	return teams[player]
end

function Module.init() end

function Module.start()
	Module.SpeedUp:Connect(onSpeedUp)
	lobbySpawn = findLobbySpawn()
	spawnPoints = findSpawnPoints()
	tokenArea = findTokenArea()
	if #spawnPoints == 0 then
		warn(`ArenaService: no Venue tagged with VenueId "{VENUE_ID}" with VenueSpawn parts, so Arena is disabled`)
	end

	PlayerService.CharacterSpawned:Connect(onCharacterSpawned)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
