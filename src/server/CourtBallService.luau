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

local subscriptions: { [Player]: Trove.Trove? } = {}
local cooldowns: { [Player]: Cooldown.Cooldown? } = {}
local correctCooldowns: { [Player]: Cooldown.Cooldown? } = {}

local function sendEvent(
	player: Player,
	kind: CourtBallMessage.EventKind,
	position: Vector2,
	velocity: Vector2,
	side: number?,
	panel: number?
)
	local message: CourtBallMessage.Event = {
		Kind = kind,
		Side = side,
		Panel = panel,
		Position = position,
		Velocity = velocity,
		Time = workspace:GetServerTimeNow(),
	}
	CourtBall:FireClient(player, message)
end

local function sendSync(player: Player, court: Court.Court)
	local snapshot = court:GetBallSnapshot()
	local message: CourtBallMessage.Sync = {
		Kind = "Sync",
		Frame = snapshot.Frame,
		Model = court.Model,
		Aim = court:GetAimRule(player),
		FloorTop = snapshot.FloorTop,
		Polygon = snapshot.Polygon,
		Territories = snapshot.Territories,
		Position = snapshot.Position,
		Velocity = snapshot.Velocity,
		Time = workspace:GetServerTimeNow(),
	}
	CourtBall:FireClient(player, message)
end

local function unsubscribe(player: Player)
	local trove = subscriptions[player]
	if trove ~= nil then
		subscriptions[player] = nil
		trove:Destroy()
	end
end

local function subscribe(player: Player, court: Court.Court)
	-- A new Sync replaces the client's picture, so the old subscription goes
	-- first and the Player never gets each event twice
	unsubscribe(player)

	local trove = Trove.new()
	subscriptions[player] = trove
	trove:Connect(court.BallLaunched, function(position: Vector2, velocity: Vector2)
		sendEvent(player, "Launch", position, velocity)
	end)
	trove:Connect(court.BallStruck, function(position: Vector2, velocity: Vector2)
		sendEvent(player, "Strike", position, velocity)
	end)
	trove:Connect(court.BallEvent, function(event)
		-- Only a WallHit names its place, which the client flashes
		if event.Kind == "WallHit" then
			sendEvent(player, event.Kind, event.Position, event.Velocity, event.Side, event.Panel)
		else
			sendEvent(player, event.Kind, event.Position, event.Velocity)
		end
	end)
	trove:Connect(court.BallStopped, function(position: Vector2)
		sendEvent(player, "Stop", position, Vector2.zero)
	end)
	trove:Connect(court.WallBroken, function(side: number, panel: number)
		sendEvent(player, "WallBroken", Vector2.zero, Vector2.zero, side, panel)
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
	Tells a Player where the ball really is, for a strike the server did not
	accept: the client has already moved its ball as if it had, and this puts
	it back within a round trip. Does nothing for a Player who is not
	subscribed or has no Court.
]]
function Module.correct(player: Player)
	local court = CourtActionGuard.getCourt(player)
	if court == nil or subscriptions[player] == nil then
		return
	end

	local cooldown = correctCooldowns[player] or Cooldown.new(CORRECT_COOLDOWN_SECONDS)
	correctCooldowns[player] = cooldown
	if not cooldown:TryUse() then
		return
	end

	local snapshot = court:GetBallSnapshot()
	sendEvent(player, "Correct", snapshot.Position, snapshot.Velocity)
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
