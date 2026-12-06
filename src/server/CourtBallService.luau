--!strict

--[[
	Tells a client what its Court's ball is doing so the client can draw it. The
	server simulates the ball (see Court); this sends only the changes of its
	course, never its position every frame.

	A client asks with RequestCourtSync once it is listening. The answer is a
	Sync with the Court's geometry and the ball's current state, and from then
	on the Player is sent each launch, bounce, strike and miss. Subscribing on
	request keeps this independent of who owns the Court (practice now, an
	Arena Match later), and a message sent before the client listened cannot
	leave it without the ball.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trove = require(ReplicatedStorage.Packages.trove)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local CourtBallMessage = require(ReplicatedStorage.Shared.CourtBallMessage)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local Court = require(script.Parent.Court)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local PlayerService = require(script.Parent.PlayerService)

local CourtBall = ReplicatedStorage.Shared.Remotes.CourtBall :: RemoteEvent
local RequestCourtSync = ReplicatedStorage.Shared.Remotes.RequestCourtSync :: RemoteEvent

-- A client asks once per Court, so a faster request is a script gone wrong
local SYNC_COOLDOWN_SECONDS = 0.5
-- Shorter than a strike cooldown, so each refused strike is answered, yet a
-- client spamming strikes cannot make the server spam it back
local CORRECT_COOLDOWN_SECONDS = 0.1

local Module = {}

local subscriptions: { [Player]: { Court: Court.Court, Trove: Trove.Trove }? } = {}
local cooldowns: { [Player]: Cooldown.Cooldown? } = {}
local correctCooldowns: { [Player]: Cooldown.Cooldown? } = {}

local function sendEvent(
	player: Player,
	court: Court.Court,
	kind: CourtBallMessage.EventKind,
	position: Vector2,
	velocity: Vector2,
	side: number?,
	panel: number?,
	stateTime: number?,
	stamp: StrikeTrace.StateStamp?,
	origin: CourtBallMessage.Origin?,
	reason: string?,
	capture: CourtBallMessage.Capture?,
	powerStrikeTier: number?
)
	local sentTime = workspace:GetServerTimeNow()
	local message: CourtBallMessage.Event = {
		Capture = capture,
		PowerStrikeTier = powerStrikeTier,
		Kind = kind,
		CourtId = court.Id,
		Generation = court:GetGeneration(),
		CourseId = court:GetCourseId(),
		GeometryVersion = court:GetGeometryVersion(),
		Side = side,
		Panel = panel,
		Position = position,
		Velocity = velocity,
		StateTime = stateTime,
		SentTime = sentTime,
		Time = sentTime,
		Origin = origin,
		Reason = reason,
		TraceStamp = stamp,
	}
	CourtBall:FireClient(player, message)
	if origin ~= nil and player.UserId == origin.UserId and StrikeTrace.isEnabled() then
		StrikeTrace.log(
			"S",
			"sent",
			"player",
			origin.UserId,
			"request",
			origin.RequestId,
			"kind",
			kind,
			"course",
			message.CourseId,
			"sent",
			message.SentTime,
			"stateTime",
			stateTime,
			"stateClock",
			if stamp then stamp.StateClock else nil
		)
	end
end

local function sendSync(player: Player, court: Court.Court)
	local snapshot = court:GetBallSnapshot()
	local sentTime = workspace:GetServerTimeNow()
	local message: CourtBallMessage.Sync = {
		Capture = snapshot.Capture,
		Kind = "Sync",
		CourtId = court.Id,
		Generation = court:GetGeneration(),
		CourseId = court:GetCourseId(),
		GeometryVersion = court:GetGeometryVersion(),
		Frame = snapshot.Frame,
		Model = court.Model,
		Aim = court:GetAimRule(player),
		FloorTop = snapshot.FloorTop,
		Polygon = snapshot.Polygon,
		Territories = snapshot.Territories,
		Position = snapshot.Position,
		Velocity = snapshot.Velocity,
		StateTime = snapshot.StateTime,
		SentTime = sentTime,
		Time = sentTime,
		TraceStamp = court:GetTraceStamp(),
	}
	CourtBall:FireClient(player, message)
end

local function unsubscribe(player: Player)
	local subscription = subscriptions[player]
	if subscription ~= nil then
		subscriptions[player] = nil
		subscription.Trove:Destroy()
	end
end

local function subscribe(player: Player, court: Court.Court)
	-- A new Sync replaces the client's picture, so the old subscription goes
	-- first and the Player never gets each event twice
	unsubscribe(player)

	local trove = Trove.new()
	subscriptions[player] = { Court = court, Trove = trove }
	trove:Connect(court.BallLaunched, function(position, velocity, stamp, stateTime)
		sendEvent(player, court, "Launch", position, velocity, nil, nil, stateTime, stamp)
	end)
	trove:Connect(court.BallStruck, function(position, velocity, stamp, origin, stateTime, powerStrikeTier)
		sendEvent(
			player,
			court,
			"Strike",
			position,
			velocity,
			nil,
			nil,
			stateTime,
			stamp,
			origin,
			nil,
			nil,
			powerStrikeTier
		)
	end)
	trove:Connect(court.CaptureChanged, function(kind, position, velocity, stamp, stateTime, capture, origin)
		sendEvent(
			player,
			court,
			kind :: CourtBallMessage.EventKind,
			position,
			velocity,
			nil,
			nil,
			stateTime,
			stamp,
			origin,
			nil,
			capture
		)
	end)
	trove:Connect(court.BallEvent, function(event, stamp, stateTime)
		-- Only a WallHit names its place, which the client flashes
		if event.Kind == "WallHit" then
			sendEvent(
				player,
				court,
				event.Kind,
				event.Position,
				event.Velocity,
				event.Side,
				event.Panel,
				stateTime,
				stamp
			)
		else
			sendEvent(player, court, event.Kind, event.Position, event.Velocity, nil, nil, stateTime, stamp)
		end
	end)
	trove:Connect(court.BallStopped, function(position, stamp, stateTime)
		sendEvent(player, court, "Stop", position, Vector2.zero, nil, nil, stateTime, stamp)
	end)
	trove:Connect(court.ClockReset, function()
		if CourtActionGuard.getCourt(player) == court then
			sendSync(player, court)
		end
	end)
	-- Every Panel of the side reflects again, so the client rebuilds its walls
	-- and Panel feedback from a Sync rather than a new kind of event
	trove:Connect(court.TerritoryClosed, function()
		if CourtActionGuard.getCourt(player) == court then
			sendSync(player, court)
		end
	end)
	trove:Connect(court.WallBroken, function(side: number, panel: number)
		sendEvent(player, court, "WallBroken", Vector2.zero, Vector2.zero, side, panel)
	end)

	sendSync(player, court)
end

local function onSyncRequested(player: Player)
	local court = CourtActionGuard.getCourt(player)
	if court == nil then
		unsubscribe(player)
		return
	end

	-- Created only for a Player with a Court, so a stranger's requests cost
	-- nothing to keep
	local cooldown = cooldowns[player] or Cooldown.new(SYNC_COOLDOWN_SECONDS)
	cooldowns[player] = cooldown
	if not cooldown:TryUse() then
		return
	end

	subscribe(player, court)
end

local function onPlayerLeaving(player: Player)
	unsubscribe(player)
	cooldowns[player] = nil
	correctCooldowns[player] = nil
end

--[[
	A subscribed requester receives its acceptance in the Strike broadcast. A
	StaleContext refusal gets only a StrikeResult: the client already has the
	Ball that replaced the one it clicked at, and a correction would disturb
	the Strikes it predicted since.
]]
function Module.resolve(player: Player, origin: CourtBallMessage.Origin, reason: string, court: Court.Court?): string
	local subscription = subscriptions[player]
	if court ~= nil and subscription ~= nil and subscription.Court == court and reason ~= "StaleContext" then
		if reason == "Struck" or reason == "Captured" then
			return "Broadcast"
		end
		local cooldown = correctCooldowns[player] or Cooldown.new(CORRECT_COOLDOWN_SECONDS)
		correctCooldowns[player] = cooldown
		if cooldown:TryUse() then
			local snapshot = court:GetBallSnapshot()
			sendEvent(
				player,
				court,
				"Correct",
				snapshot.Position,
				snapshot.Velocity,
				nil,
				nil,
				snapshot.StateTime,
				court:GetTraceStamp(),
				origin,
				reason,
				snapshot.Capture
			)
			return "Sent"
		end
	end
	local result: CourtBallMessage.StrikeResult = { Kind = "StrikeResult", Origin = origin, Reason = reason }
	CourtBall:FireClient(player, result)
	return "ResultOnly"
end

--[[
	Sends the Player a fresh Sync of their Session's current Court and
	subscribes them to it. For a Court that replaced the one they were
	subscribed to, since InCourt may not change and so would not make the client
	ask. Does nothing for a Player with no Court.
]]
function Module.resync(player: Player)
	local court = CourtActionGuard.getCourt(player)
	if court == nil then
		unsubscribe(player)
		return
	end

	subscribe(player, court)
end

function Module.init() end

function Module.start()
	RequestCourtSync.OnServerEvent:Connect(onSyncRequested)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
