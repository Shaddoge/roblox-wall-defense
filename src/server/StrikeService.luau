--!strict

--[[
	Handles a Player's request to strike the ball. The client sends an aim
	direction in the world, the server time of the click and where it stood;
	the server decides whether the strike happens. It checks the arguments,
	that the Player is a Participant of a Session with a Court, that their
	character is alive, and the cooldown, then the Court checks the ball is in
	play and in range as of the click (see Court:TryStrike). The bat and any
	client-reported contact are never used.

	The server's copy of the character trails the client, so the strike is
	judged from the reported position, if it is reachable from the server's
	copy (MovementGuard.getClaimAllowance); an unreachable one is refused, not
	moved closer. MovementGuard then checks that the server's copy passes the
	reported position. Once a claim of a Player's is found false, their strikes
	are judged from the server's copy for the rest of that Session.

	A refused strike is answered with the ball's real state, since the client
	has already moved its ball as if the strike had happened.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local ClaimCheck = require(script.Parent.ClaimCheck)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local CourtBallService = require(script.Parent.CourtBallService)
local MovementGuard = require(script.Parent.MovementGuard)
local PlayerService = require(script.Parent.PlayerService)
local Session = require(script.Parent.Session)
local SessionService = require(script.Parent.SessionService)

type Session = Session.Session

local RequestStrike = ReplicatedStorage.Shared.Remotes.RequestStrike :: RemoteEvent

local Module = {}

-- What a strike decision used, filled in only while StrikeTrace is enabled
type Record = {
	ReceivedAt: number,
	Origin: StrikeTrace.Origin?,
	CooldownRemaining: number?,
	ServerPosition: Vector2?,
	ClaimedPosition: Vector2?,
	StrikerPosition: Vector2?,
	AllowanceStuds: number?,
	IsDistrusted: boolean?,
	Correction: string?,
	ClaimCheck: string?,
	Court: StrikeTrace.CourtTrace,
}

local cooldowns: { [Player]: Cooldown.Cooldown? } = {}
-- The Session in which each Player reported a strike position they never
-- reached; their claims are ignored while they stay in it
local distrustedSessions: { [Player]: Session? } = {}

local function correct(player: Player, record: Record?)
	local status = CourtBallService.correct(player, if record then record.Origin else nil)
	if record ~= nil then
		record.Correction = status
	end
end

-- Returns the reason for the decision, which only the trace reads
local function judgeStrike(player: Player, aim: unknown, clickTime: unknown, position: unknown, record: Record?): string
	if typeof(aim) ~= "Vector3" or typeof(clickTime) ~= "number" or typeof(position) ~= "Vector3" then
		return "Malformed"
	end
	local aimDirection = aim :: Vector3
	local clickedAt = clickTime :: number
	local claimedPosition = position :: Vector3
	-- clickedAt ~= clickedAt catches NaN, which passes every range check
	if
		not CourtActionGuard.isFiniteVector(aimDirection)
		or not CourtActionGuard.isFiniteVector(claimedPosition)
		or clickedAt ~= clickedAt
		or math.abs(clickedAt) == math.huge
	then
		return "Malformed"
	end

	local court = CourtActionGuard.getCourt(player)
	if court == nil then
		return "NoCourt"
	end
	local root = CourtActionGuard.getAliveRoot(player)
	if root == nil then
		return "Dead"
	end

	-- Created only for a Participant with a Court, so a stranger's requests
	-- cost nothing to keep. A swing that misses still uses the cooldown.
	-- Shorter than the client's, which starts counting when it sends, not when
	-- the request arrives: network jitter would otherwise refuse a legal swing
	local cooldown = cooldowns[player]
		or Cooldown.new(WallDefenseConfig.Strike.CooldownSeconds - WallDefenseConfig.Strike.ServerCooldownSlackSeconds)
	cooldowns[player] = cooldown
	if record ~= nil then
		record.CooldownRemaining = cooldown:GetRemaining()
	end
	if not cooldown:TryUse() then
		correct(player, record)
		return "Cooldown"
	end

	-- How long ago the Player pressed the button. A time in the future gives a
	-- negative number, and the Court clamps it, so it cannot widen the range.
	local rewindSeconds = workspace:GetServerTimeNow() - clickedAt

	local serverPosition = court:ToCourtPosition(root.Position)
	local claim = court:ToCourtPosition(claimedPosition)
	local session = SessionService.getSessionOf(player)
	if distrustedSessions[player] ~= session then
		distrustedSessions[player] = nil
	end
	local isDistrusted = distrustedSessions[player] ~= nil
	local allowance = MovementGuard.getClaimAllowance(player)
	if record ~= nil then
		record.ServerPosition = serverPosition
		record.ClaimedPosition = claim
		record.AllowanceStuds = allowance
		record.IsDistrusted = isDistrusted
	end
	if not isDistrusted and not ClaimCheck.isReachable(claim, serverPosition, allowance) then
		correct(player, record)
		return "Unreachable"
	end

	local strikerPosition = if isDistrusted then serverPosition else claim
	if record ~= nil then
		record.StrikerPosition = strikerPosition
	end
	local origin = if record then record.Origin else nil
	local result = court:TryStrike(
		player,
		strikerPosition,
		court:ToCourtDirection(aimDirection),
		rewindSeconds,
		if record then record.Court else nil,
		origin,
		clickedAt
	)
	if result ~= "Struck" then
		correct(player, record)
	elseif not isDistrusted then
		local status = MovementGuard.expectClaim(player, claim, if origin then origin.RequestId else nil)
		if record ~= nil then
			record.ClaimCheck = status
		end
	elseif record ~= nil then
		record.ClaimCheck = "Distrusted"
	end
	return result
end

local function onClaimFailed(player: Player)
	distrustedSessions[player] = SessionService.getSessionOf(player)
end

local function onStrikeRequested(player: Player, aim: unknown, clickTime: unknown, position: unknown, request: unknown)
	if not StrikeTrace.isEnabled() then
		judgeStrike(player, aim, clickTime, position, nil)
		return
	end

	local receivedAt = workspace:GetServerTimeNow()
	local requestId = StrikeTrace.getRequestId(request)
	local record: Record = {
		ReceivedAt = receivedAt,
		Origin = if requestId then { UserId = player.UserId, RequestId = requestId } else nil,
		Court = {},
	}
	local reason = judgeStrike(player, aim, clickTime, position, record)
	local decidedAt = workspace:GetServerTimeNow()
	local click = if typeof(clickTime) == "number" and math.abs(clickTime) < math.huge then clickTime else nil
	local court = record.Court
	StrikeTrace.count("S", reason)
	StrikeTrace.log(
		"S",
		"decision",
		"player",
		player.UserId,
		"request",
		requestId,
		"click",
		click,
		"received",
		receivedAt,
		"decided",
		decidedAt,
		"result",
		if reason == "Struck" then "Accepted" else "Rejected",
		"reason",
		reason,
		"correct",
		record.Correction,
		"claimCheck",
		record.ClaimCheck,
		"age",
		if click then record.ReceivedAt - click else nil,
		"cooldownLeft",
		record.CooldownRemaining,
		"root",
		record.ServerPosition,
		"claim",
		record.ClaimedPosition,
		"claimDist",
		if record.ClaimedPosition and record.ServerPosition
			then (record.ClaimedPosition - record.ServerPosition).Magnitude
			else nil,
		"allowance",
		record.AllowanceStuds,
		"distrusted",
		record.IsDistrusted,
		"strikerPos",
		record.StrikerPosition,
		"requestedRewind",
		court.RequestedRewind,
		"rewind",
		court.UsedRewind,
		"rewindClamped",
		if court.UsedRewind ~= nil then court.UsedRewind ~= court.RequestedRewind else nil,
		"clock",
		court.Clock,
		"accum",
		court.Accumulator,
		"droppedSeconds",
		court.DroppedSeconds,
		"sampleClock",
		court.SampleClock,
		"evaluatedClock",
		court.StrikeClock,
		"sampleShift",
		if court.StrikeClock and court.SampleClock then court.StrikeClock - court.SampleClock else nil,
		"ballThen",
		court.SampledPosition,
		"velThen",
		court.SampledVelocity,
		"ballNow",
		court.CurrentPosition,
		"dist",
		court.Distance,
		"limit",
		court.Threshold
	)
end

local function onPlayerLeaving(player: Player)
	cooldowns[player] = nil
	distrustedSessions[player] = nil
end

function Module.init() end

function Module.start()
	RequestStrike.OnServerEvent:Connect(onStrikeRequested)
	MovementGuard.ClaimFailed:Connect(onClaimFailed)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
