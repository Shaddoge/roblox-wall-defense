--!strict

--[[
	Handles a Player's request to strike the ball. The client sends an aim
	direction in the world, the server time of the click and where it stood;
	the server decides whether the strike happens. It checks the arguments,
	that the Player is a Participant of a Session with a Court, that their
	character is alive, and the cooldown, then the Court checks the ball is in
	play and in range as of the click (see Court:TryStrike). The reported
	position is held within Strike.MaxPositionErrorStuds of the server's copy.
	The bat and any client-reported contact are never used.

	A refused strike is answered with the ball's real state, since the client
	has already moved its ball as if the strike had happened.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local CourtBallService = require(script.Parent.CourtBallService)
local PlayerService = require(script.Parent.PlayerService)

local RequestStrike = ReplicatedStorage.Shared.Remotes.RequestStrike :: RemoteEvent

local Module = {}

-- What a strike decision used, filled in only while StrikeTrace is enabled
type Record = {
	ReceivedAt: number,
	CooldownRemaining: number?,
	ServerPosition: Vector2?,
	ClaimedPosition: Vector2?,
	ClampedStuds: number?,
	Court: StrikeTrace.CourtTrace,
}

local cooldowns: { [Player]: Cooldown.Cooldown? } = {}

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
		CourtBallService.correct(player)
		return "Cooldown"
	end

	-- How long ago the Player pressed the button. A time in the future gives a
	-- negative number, and the Court clamps it, so it cannot widen the range.
	local rewindSeconds = workspace:GetServerTimeNow() - clickedAt

	-- The server's copy of the Player trails the client's, so the reported
	-- position is used, held within a distance of the server's copy. Replace
	-- with the server's own position history at the click time before real
	-- opponents (see docs/architecture.md, Strike timing).
	local serverPosition = court:ToCourtPosition(root.Position)
	local offset = court:ToCourtPosition(claimedPosition) - serverPosition
	local maxError = WallDefenseConfig.Strike.MaxPositionErrorStuds
	local strikerPosition = serverPosition
	if offset.Magnitude > 0 then
		strikerPosition += offset.Unit * math.min(offset.Magnitude, maxError)
	end

	local courtTrace = if record ~= nil then record.Court else nil
	if record ~= nil then
		record.ServerPosition = serverPosition
		record.ClaimedPosition = serverPosition + offset
		record.ClampedStuds = math.max(offset.Magnitude - maxError, 0)
	end
	local result =
		court:TryStrike(player, strikerPosition, court:ToCourtDirection(aimDirection), rewindSeconds, courtTrace)
	if result ~= "Struck" then
		CourtBallService.correct(player)
	end
	return result
end

local function onStrikeRequested(player: Player, aim: unknown, clickTime: unknown, position: unknown)
	if not StrikeTrace.isEnabled() then
		judgeStrike(player, aim, clickTime, position, nil)
		return
	end

	local record: Record = { ReceivedAt = workspace:GetServerTimeNow(), Court = {} }
	local reason = judgeStrike(player, aim, clickTime, position, record)
	local click = if typeof(clickTime) == "number" then clickTime else nil
	local court = record.Court
	StrikeTrace.count("S", reason)
	StrikeTrace.log(
		"S",
		"decision",
		"click",
		click,
		"reason",
		reason,
		"age",
		if click then record.ReceivedAt - click else nil,
		"cooldownLeft",
		record.CooldownRemaining,
		"root",
		record.ServerPosition,
		"claim",
		record.ClaimedPosition,
		"clamped",
		record.ClampedStuds,
		"rewind",
		court.UsedRewind,
		"clock",
		court.Clock,
		"accum",
		court.Accumulator,
		"dropped",
		court.DroppedSeconds,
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
end

function Module.init() end

function Module.start()
	RequestStrike.OnServerEvent:Connect(onStrikeRequested)
	PlayerService.PlayerLeaving:Connect(onPlayerLeaving)
end

return Module
