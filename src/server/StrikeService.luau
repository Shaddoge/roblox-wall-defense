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

	Each request also names the Court, Ball generation and character it was
	made for. A mismatch is refused as StaleContext before the cooldown or the
	rewind, so a click made before a relaunch, a respawn or a move to another
	Court is never judged against the state that replaced it.

	It also names the course the client last had from the server. That is
	recorded in StrikeTrace only, beside the course the strike was judged on:
	whether to refuse a strike aimed at a course another Player has since
	replaced is an open decision.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.signal)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local CourtBallMessage = require(ReplicatedStorage.Shared.CourtBallMessage)
local Court = require(script.Parent.Court)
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
local RequestPowerBurst = ReplicatedStorage.Shared.Remotes.RequestPowerBurst :: RemoteEvent

local Module = {
	-- Every admitted request's Player, RequestId and result reason, for Studio fixtures
	StrikeDecided = Signal.new() :: Signal.Signal<Player, number, string>,
}

-- What the client says it was looking at when it clicked; checked by isCurrentContext
type RequestContext = {
	CourtId: unknown,
	Generation: unknown,
	Character: unknown,
	CourseId: unknown,
	CaptureId: unknown,
}

-- What a strike decision used, filled in only while StrikeTrace is enabled
type Record = {
	ReceivedAt: number,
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

-- Bound all replies, including lightweight cooldown rejections during a burst.
local REQUESTS_PER_SECOND = 8
local admissions: { [Player]: { LastId: number, WindowStart: number, Count: number } } = {}

local function admit(player: Player, id: unknown): CourtBallMessage.Origin?
	if typeof(id) ~= "number" or id < 1 or id > 2 ^ 53 - 1 or id ~= math.floor(id) then
		return nil
	end
	local now = os.clock()
	local admission = admissions[player]
	if admission == nil then
		admission = { LastId = 0, WindowStart = now, Count = 0 }
		admissions[player] = admission
	end
	if id <= admission.LastId then
		return nil
	end
	admission.LastId = id
	if now - admission.WindowStart >= 1 then
		admission.WindowStart = now
		admission.Count = 0
	end
	if admission.Count >= REQUESTS_PER_SECOND then
		return nil
	end
	admission.Count += 1
	return { UserId = player.UserId, RequestId = id }
end

local function isInteger(value: unknown): boolean
	return typeof(value) == "number" and value >= 0 and value <= 2 ^ 53 - 1 and value == math.floor(value)
end

-- A destroyed character reaches the server as nil, so it never matches.
local function isCurrentContext(player: Player, court: Court.Court, context: RequestContext): boolean
	return context.CourtId == court.Id
		and context.Generation == court:GetGeneration()
		and context.Character ~= nil
		and context.Character == player.Character
end

local function judgeStrike(
	player: Player,
	aim: unknown,
	clickTime: unknown,
	position: unknown,
	context: RequestContext,
	court: Court.Court?,
	origin: CourtBallMessage.Origin,
	record: Record?,
	action: string?
): string
	if typeof(aim) ~= "Vector3" or typeof(clickTime) ~= "number" or typeof(position) ~= "Vector3" then
		return "Malformed"
	end
	if not isInteger(context.CourtId) or not isInteger(context.Generation) or not isInteger(context.CourseId) then
		return "Malformed"
	end
	if context.CaptureId ~= nil and not isInteger(context.CaptureId) then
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

	if court == nil then
		return "NoCourt"
	end
	if not isCurrentContext(player, court, context) then
		return "StaleContext"
	end
	local root = CourtActionGuard.getAliveRoot(player)
	if root == nil then
		return "Dead"
	end

	-- Created only for a Participant with a Court, so a stranger's requests
	-- cost nothing to keep. A swing that misses still uses the cooldown.
	-- Shorter than the client's, which starts counting when it sends, not when
	-- the request arrives: network jitter would otherwise refuse a legal swing
	if action ~= "Capture" then
		local cooldown = cooldowns[player]
			or Cooldown.new(
				WallDefenseConfig.Strike.CooldownSeconds - WallDefenseConfig.Strike.ServerCooldownSlackSeconds
			)
		cooldowns[player] = cooldown
		if record ~= nil then
			record.CooldownRemaining = cooldown:GetRemaining()
		end
		if not cooldown:TryUse() then
			return "Cooldown"
		end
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
		return "Unreachable"
	end

	local strikerPosition = if isDistrusted then serverPosition else claim
	if record ~= nil then
		record.StrikerPosition = strikerPosition
	end
	local result: string
	if action == "Capture" then
		if record ~= nil then
			court:TraceCaptureSample(record.Court, strikerPosition, rewindSeconds)
		end
		result = court:TryCapture(
			player,
			strikerPosition,
			context.CourseId :: number,
			rewindSeconds,
			clickedAt,
			function()
				local energy = court.PowerBurstEnergy
				return energy ~= nil and energy:TrySpend(player)
			end,
			function()
				return CourtActionGuard.getCourt(player) == court
			end,
			origin
		)
	else
		result = court:TryStrike(
			player,
			strikerPosition,
			court:ToCourtDirection(aimDirection),
			rewindSeconds,
			if record then record.Court else nil,
			origin,
			clickedAt,
			context.CaptureId :: number?
		)
	end
	if (result == "Struck" or result == "Captured") and not isDistrusted then
		local status = MovementGuard.expectClaim(player, claim, origin.RequestId)
		if record ~= nil then
			record.ClaimCheck = status
		end
	elseif result == "Struck" and record ~= nil then
		record.ClaimCheck = "Distrusted"
	end
	return result
end

local function onClaimFailed(player: Player)
	distrustedSessions[player] = SessionService.getSessionOf(player)
end

local function onStrikeRequested(
	player: Player,
	aim: unknown,
	clickTime: unknown,
	position: unknown,
	request: unknown,
	courtId: unknown,
	generation: unknown,
	character: unknown,
	courseId: unknown,
	captureId: unknown,
	action: string?
)
	local origin = admit(player, request)
	if origin == nil then
		return
	end
	local receivedAt = workspace:GetServerTimeNow()
	local record: Record? = if StrikeTrace.isEnabled() then { ReceivedAt = receivedAt, Court = {} } else nil
	local activeCourt = CourtActionGuard.getCourt(player)
	local context = {
		CourtId = courtId,
		Generation = generation,
		Character = character,
		CourseId = courseId,
		CaptureId = captureId,
	}
	local reason = judgeStrike(player, aim, clickTime, position, context, activeCourt, origin, record, action)
	local delivery = CourtBallService.resolve(player, origin, reason, activeCourt)
	Module.StrikeDecided:Fire(player, origin.RequestId, reason)
	if record == nil then
		return
	end
	record.Correction = delivery
	local requestId = origin.RequestId
	local decidedAt = workspace:GetServerTimeNow()
	local click = if typeof(clickTime) == "number" and math.abs(clickTime) < math.huge then clickTime else nil
	local court = record.Court
	local baseCourseId = if isInteger(courseId) then courseId :: number else nil
	local sampledCourseId = court.SampledCourseId
	-- Behind: the course changed between what the client last had and the
	-- strike's moment, by its own earlier Strike or by another Player's
	local courseRelation = if baseCourseId == nil or sampledCourseId == nil
		then nil
		elseif baseCourseId == sampledCourseId then "Same"
		elseif baseCourseId < sampledCourseId then "Behind"
		else "Ahead"
	local actionName = if action == "Capture" then "Capture" elseif isInteger(captureId) then "Release" else "Strike"
	StrikeTrace.count("S", reason)
	StrikeTrace.log(
		"S",
		"decision",
		"player",
		player.UserId,
		"request",
		requestId,
		"action",
		actionName,
		"click",
		click,
		"received",
		receivedAt,
		"decided",
		decidedAt,
		"result",
		if reason == "Struck" or reason == "Captured" then "Accepted" else "Rejected",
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
		"receiptDist",
		court.ReceiptDistance,
		"limit",
		court.Threshold,
		"sampleFloor",
		court.SampleFloor,
		"holdAge",
		court.HoldAge,
		"holdLeft",
		court.HoldRemaining,
		"clickAfterCapture",
		court.ClickAfterCapture,
		"baseCourse",
		baseCourseId,
		"sampledCourse",
		sampledCourseId,
		"currentCourse",
		court.CurrentCourseId,
		"courseRelation",
		courseRelation
	)
end

local function onPlayerLeaving(player: Player)
	admissions[player] = nil
	cooldowns[player] = nil
	distrustedSessions[player] = nil
end

function Module.init() end

function Module.start()
	RequestStrike.OnServerEvent:Connect(
		function(
			player: Player,
			aim: unknown,
			clickTime: unknown,
			position: unknown,
			request: unknown,
			courtId: unknown,
			generation: unknown,
			character: unknown,
			courseId: unknown,
			captureId: unknown
		)
			onStrikeRequested(
				player,
				aim,
				clickTime,
				position,
				request,
				courtId,
				generation,
				character,
				courseId,
				captureId
			)
		end
	)
	RequestPowerBurst.OnServerEvent:Connect(
		function(
			player: Player,
			clickTime: unknown,
			position: unknown,
			request: unknown,
			courtId: unknown,
			generation: unknown,
			character: unknown,
			courseId: unknown
		)
			onStrikeRequested(
				player,
				Vector3.xAxis,
				clickTime,
				position,
				request,
				courtId,
				generation,
				character,
				courseId,
				nil,
				"Capture"
			)
		end
	)
	MovementGuard.ClaimFailed:Connect(onClaimFailed)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
