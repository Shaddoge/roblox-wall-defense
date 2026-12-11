--!strict

--[[
	Tunable values for Wall Defense. Every value is a starting guess to tune by
	playtesting, not final balance (see docs/gameplay-rules.md). Lengths are in
	studs and times in seconds. Services and controllers read these and never
	hold the numbers themselves.
]]

-- How hard and how long the camera shakes for one kind of event. A Magnitude
-- of 0 turns that shake off.
export type CameraShakeProfile = {
	-- Largest sideways and vertical camera offset, in studs, at the start
	Magnitude: number,
	DurationSeconds: number,
}

local ArenaLayout = require(script.Parent.ArenaLayout)
local ArenaModes = require(script.Parent.ArenaModes)
local BallSpeedTiers = require(script.Parent.BallSpeedTiers)

export type TestMatchMode = "ClassicDefense" | "Breakthrough"

export type WallDefenseConfig = {
	Ball: {
		Radius: number,
		-- Of the ball's center above the Court floor, constant for the whole rally
		Height: number,
		-- Base speed: what strikes are measured from, and the lowest a bounce slows
		-- the ball to
		Speed: number,
		-- Speed of every launch, usually below Speed so a player has time to react
		LaunchSpeed: number,
		-- The ball rests this long before each launch while an arrow shows its
		-- direction
		LaunchTelegraphSeconds: number,
		-- A strike sends the ball at Speed times this (never above MaxSpeed), however
		-- fast it came in, so strikes do not compound
		StrikeSpeedMultiplier: number,
		PowerStrikeSpeedMultiplier: number,
		-- Hard limit on the ball's speed, applied to every strike (and so to any
		-- future mechanic that redirects the ball)
		MaxSpeed: number,
		-- Speed lost at each bounce while the ball is faster than Speed; 0 keeps the
		-- speed through every bounce and corner
		BounceSpeedLoss: number,
		-- Between a missed return and the next launch
		RelaunchDelaySeconds: number,
		-- Largest sideways share of a launch direction; 0 launches straight
		LaunchSpread: number,
	},
	-- Speed Tiers: each Round starts at Tier 0 and reaches the next one every
	-- SecondsPerTier, up to the last. A Tier changes only the speed of later
	-- launches and Strikes. Multipliers[1] is Tier 0 (see BallSpeedTiers).
	SpeedTiers: BallSpeedTiers.SpeedTiers & { SecondsPerTier: number },
	Strike: {
		-- Horizontal distance from the Player to the ball's center
		Radius: number,
		CooldownSeconds: number,
		-- Furthest back the server will judge a strike, so a Player's latency is
		-- made up for without a client being able to pick any moment it likes
		MaxRewindSeconds: number,
		-- How long a Goal Area entry is held before it eliminates; a strike clicked
		-- before it saves the ball. Shorter than MaxRewindSeconds, so a save judged
		-- earlier than this arrives too late
		GoalSaveSeconds: number,
		-- 1v1 only (a Court with exactly two Territories): the widest angle, in
		-- degrees either side of the direction of the opposing Territory, that a
		-- strike may send the ball. A wider request is clamped to this edge. 60
		-- guarantees half the strike speed toward the opponent, 75 about a
		-- quarter. 180 turns the limit off.
		DuelAimHalfAngleDegrees: number,
		-- How many seconds of walking a client's reported position may be ahead
		-- of the server's copy of the Player, on top of any accepted dash the
		-- server has not seen yet. The server's copy reaches a position 0.17 to
		-- 0.23 s after the strike request arrives, so a strike would otherwise
		-- be refused at ranges the client showed as hits. This times the walking
		-- speed is how far one false claim can stretch reach before it is
		-- caught.
		ClaimWalkSeconds: number,
		-- How long the server waits for its copy of the Player to pass the
		-- reported position before it calls the claim false
		ClaimCheckSeconds: number,
		-- How close the server's copy must pass to the reported position to
		-- confirm it
		ClaimMatchStuds: number,
		-- Extra reach the server allows over Radius, so a hit at the ring's edge
		-- is not lost to rounding or a few milliseconds of clock error
		ServerToleranceStuds: number,
		-- Extra reach over Radius within which the client predicts a hit. Keep it
		-- below ServerToleranceStuds by more than the client's and server's
		-- disagreement about where the ball is (about a stud at strike speed), so
		-- a strike the client predicts is never refused and rubber-banded. The
		-- gap is also the band where the server strikes and the client shows a
		-- miss, so a wider gap trades more unpredicted strikes for fewer refusals.
		ClientToleranceStuds: number,
		-- Taken off the cooldown the server enforces, so network jitter cannot
		-- refuse a swing the client was allowed to send
		ServerCooldownSlackSeconds: number,
	},
	PowerBurst: {
		HoldSeconds: number,
		EnergyCost: number,
		EnergyPerNormalStrike: number,
	},
	Dash: {
		-- The whole dash, from the first push to handing back to walking
		DurationSeconds: number,
		-- Speed at the start; it falls to zero by the end (see DashMotion)
		PeakSpeed: number,
		-- Shape of the fall: 1 is linear, higher drops faster at the start and
		-- tails off longer. The ideal distance is
		-- PeakSpeed * DurationSeconds / (CurveExponent + 1).
		CurveExponent: number,
		-- Share of the duration at which held move input starts blending in, so
		-- the dash ends at walking speed instead of stopping first
		WalkHandoffStart: number,
		-- Most acceleration the push may apply, in studs per second squared. The
		-- force limit is this times the character's mass. Unlimited force pushing
		-- into a wall threw the character several studs into the air; 4000
		-- reaches peak speed in about 25 ms without that.
		MaxAcceleration: number,
		CooldownSeconds: number,
		-- Taken off the cooldown the server enforces for one dash, so network
		-- jitter cannot refuse a legal dash. It never adds up over several
		-- dashes: on average the server still allows one per CooldownSeconds.
		ServerCooldownSlackSeconds: number,
	},
	-- How the server checks where a client moves its own character in a Court
	-- (see MovementGuard). Movement beyond these limits is corrected.
	Movement: {
		-- Share over the Humanoid's WalkSpeed, and over a dash's distance, that
		-- the server allows, for rounding and uneven replication
		SpeedTolerance: number,
		-- Walking distance kept in reserve, in seconds of walking. Absorbs
		-- positions that arrive in a burst after a network stall, so it is also
		-- the furthest a client can jump at once without being corrected. The
		-- reserve plus walking for one dash's duration must stay below a dash's
		-- distance, or a dash the server refused goes uncorrected (MovementGuard
		-- warns at load).
		BurstSeconds: number,
		-- How long the server waits for a dash request whose movement arrived
		-- first, and how long a dash's distance stays usable after the dash
		-- ends, since its movement can also arrive after the request
		ReplicationGraceSeconds: number,
		-- After the server moves a character, how long it ignores positions the
		-- client sent before it saw the move
		SettleSeconds: number,
		-- How far past the walls' inner faces the character's root may be
		BoundsMarginStuds: number,
	},
	Simulation: {
		-- Fixed step of the server's ball simulation
		StepSeconds: number,
		-- Longest frame the simulation catches up on, so a stall cannot snowball
		MaxCatchUpSeconds: number,
	},
	ClassicDefense: {
		-- Each Wall's starting Lives
		Lives: number,
		-- How long a Wall takes to drop to its next height after a hit
		WallLowerSeconds: number,
	},
	Breakthrough: {
		-- Hits each Panel takes before it breaks; above 1 is experimental
		HitsPerPanel: number,
		-- Panels side by side across each Wall, each an equal share of its width
		PanelsPerWall: number,
	},
	-- The Layouts a Match contracts through (see ArenaLayout)
	Arena: {
		-- Shared by every Layout's Walls and neutral walls
		WallHeightStuds: number,
		WallThicknessStuds: number,
		-- One per Participant count, from 2 up in order with none missing
		Layouts: { ArenaLayout.LayoutConfig },
	},
	LayoutPreview: {
		-- Studio-only: builds every Layout side by side in the Workspace, so
		-- they can be inspected without the matching number of clients
		Enabled: boolean,
	},
	Practice: {
		-- Studio-only Solo Practice harness; false keeps the Lobby as the spawn
		Enabled: boolean,
	},
	TestMatch: {
		-- Studio-only Test Match harness; needs Practice, which it pairs from
		Enabled: boolean,
		-- Which rules the Test Match plays
		Mode: TestMatchMode,
		-- Fewest Players in Solo Practice that start a Match, 2 to 8. A Match takes
		-- everyone practicing then, up to the Mode's MaxPlayers, and plays on the
		-- Arena Layout for that count.
		MinPlayers: number,
		-- With MinPlayers practicing, how long to wait after the latest arrival
		-- before starting, so Players joining together are in the same Match
		GatherSeconds: number,
		-- Studio Test Matches of two Players use shared bounds and reflecting walls.
		StrikeOverlapPractice: boolean,
	},
	-- The Arena Modes a Wall Defense Match runs as through ArenaService. Not in
	-- the Mode Vote (ArenaModes.Modes): only the Test Match starts them.
	ArenaModes: { [TestMatchMode]: ArenaModes.ArenaMode },
	-- What a Court's participants see and feel (see CourtFeedback, CameraShake).
	-- Display only: nothing here changes a rule.
	Feedback: {
		HitFlash: {
			-- How long a Wall's marker takes to fade after the ball hits it
			DurationSeconds: number,
			Color: Color3,
			-- Marker transparency at the moment of the hit; 0 is solid
			StartTransparency: number,
		},
		-- The strip behind each end wall, one segment per Panel, in the Wall's color
		DangerZone: {
			-- How far it reaches behind the end line
			DepthStuds: number,
			-- Segment transparency behind a standing Panel and behind a broken one
			StandingTransparency: number,
			OpenTransparency: number,
			-- How long a segment takes to change when its Panel breaks
			OpenSeconds: number,
		},
		-- The outline of each Territory's Area on the floor, in its Wall's color
		AreaBoundary: {
			ThicknessStuds: number,
			Transparency: number,
		},
		CameraShake: {
			-- Shakes per second; the shake is smooth noise, not random jumps
			Frequency: number,
			-- A strike, by anyone, on the ball
			BallHit: CameraShakeProfile,
			-- The ball bouncing off a Wall
			WallHit: CameraShakeProfile,
			-- The ball reaching a Goal Area
			Goal: CameraShakeProfile,
		},
	},
	Diagnostics: {
		-- Studio-only strike trace lines in the Output (see StrikeTrace); a
		-- running playtest can also turn it on with the StrikeTrace attribute
		-- on Workspace
		StrikeTrace: boolean,
		-- Studio-only pacing lines per Round and Match (see PacingLog); a
		-- running playtest can also turn it on with the PacingLog attribute on
		-- Workspace
		PacingLog: boolean,
	},
}

local SPEED_TIERS = {
	Multipliers = { 1.0, 1.1, 1.2, 1.3, 1.4 },
	SecondsPerTier = 10,
	AbsoluteMaxSpeed = 120,
}

-- Seconds into a Round at which each Tier after Tier 0 begins, for ArenaService
local tierSeconds: { number } = {}
for tier = 1, #SPEED_TIERS.Multipliers - 1 do
	table.insert(tierSeconds, tier * SPEED_TIERS.SecondsPerTier)
end

local Module: WallDefenseConfig = {
	Ball = {
		Radius = 1.5,
		Height = 2.5,
		Speed = 40,
		LaunchSpeed = 20,
		LaunchTelegraphSeconds = 1.5,
		StrikeSpeedMultiplier = 1.5,
		PowerStrikeSpeedMultiplier = 2.25,
		MaxSpeed = 90,
		BounceSpeedLoss = 0,
		RelaunchDelaySeconds = 1,
		LaunchSpread = 0.35,
	},
	SpeedTiers = SPEED_TIERS,
	Strike = {
		Radius = 6,
		CooldownSeconds = 0.4,
		MaxRewindSeconds = 0.2,
		GoalSaveSeconds = 0.1,
		DuelAimHalfAngleDegrees = 60,
		ClaimWalkSeconds = 0.25,
		ClaimCheckSeconds = 0.5,
		ClaimMatchStuds = 2,
		ServerToleranceStuds = 4,
		ClientToleranceStuds = 2,
		ServerCooldownSlackSeconds = 0.1,
	},
	PowerBurst = {
		HoldSeconds = 1,
		EnergyCost = 100,
		EnergyPerNormalStrike = 25,
	},
	Dash = {
		DurationSeconds = 0.3,
		PeakSpeed = 100,
		CurveExponent = 1.5,
		WalkHandoffStart = 0.5,
		MaxAcceleration = 4000,
		CooldownSeconds = 1.5,
		ServerCooldownSlackSeconds = 0.1,
	},
	Movement = {
		SpeedTolerance = 0.1,
		BurstSeconds = 0.25,
		ReplicationGraceSeconds = 0.5,
		SettleSeconds = 1,
		BoundsMarginStuds = 2,
	},
	Simulation = {
		StepSeconds = 1 / 60,
		MaxCatchUpSeconds = 0.25,
	},
	ClassicDefense = {
		Lives = 2,
		WallLowerSeconds = 0.25,
	},
	Breakthrough = {
		HitsPerPanel = 1,
		PanelsPerWall = 3,
	},
	Arena = {
		WallHeightStuds = 6,
		WallThicknessStuds = 2,
		Layouts = {
			{
				Participants = 2,
				Shape = "Rectangle",
				WallWidth = 24,
				NeutralWallWidth = 48,
				TerritoryDepth = 16,
				TerritoryFrontWidth = 24,
			},
			{
				Participants = 3,
				Shape = "Polygon",
				WallWidth = 24,
				NeutralWallWidth = 24,
				TerritoryDepth = 12,
				TerritoryFrontWidth = 18,
			},
			{
				Participants = 4,
				Shape = "Polygon",
				WallWidth = 24,
				NeutralWallWidth = 24,
				TerritoryDepth = 16,
				TerritoryFrontWidth = 18,
			},
			{
				Participants = 5,
				Shape = "Polygon",
				WallWidth = 24,
				NeutralWallWidth = 24,
				TerritoryDepth = 16,
				TerritoryFrontWidth = 18,
			},
			{
				Participants = 6,
				Shape = "Polygon",
				WallWidth = 24,
				NeutralWallWidth = 24,
				TerritoryDepth = 16,
				TerritoryFrontWidth = 18,
			},
			{
				Participants = 7,
				Shape = "Polygon",
				WallWidth = 24,
				NeutralWallWidth = 24,
				TerritoryDepth = 16,
				TerritoryFrontWidth = 18,
			},
			{
				Participants = 8,
				Shape = "Polygon",
				WallWidth = 24,
				NeutralWallWidth = 24,
				TerritoryDepth = 16,
				TerritoryFrontWidth = 18,
			},
		},
	},
	LayoutPreview = {
		Enabled = false,
	},
	Practice = {
		Enabled = true,
	},
	TestMatch = {
		Enabled = true,
		Mode = "Breakthrough",
		MinPlayers = 2,
		GatherSeconds = 3,
		StrikeOverlapPractice = false,
	},
	-- SpeedUpSeconds are the Speed Tiers' schedule. The mode's OnSpeedUp takes
	-- over from ArenaService's walk-speed reaction, since movement must be the
	-- same for everyone.
	ArenaModes = {
		ClassicDefense = {
			Id = "ClassicDefense",
			DisplayName = "Classic Defense",
			MinPlayers = 2,
			MaxPlayers = 8,
			TeamSize = 1,
			EndCondition = "LastStanding",
			RulesId = "WallDefense",
			EliminationKillsCharacter = false,
			MatchSeconds = 300,
			SpeedUpSeconds = tierSeconds,
			Rounds = { IntermissionSeconds = 5, ResetDelaySeconds = 3, ResetCharacters = false },
		},
		Breakthrough = {
			Id = "Breakthrough",
			DisplayName = "Breakthrough",
			MinPlayers = 2,
			MaxPlayers = 8,
			TeamSize = 1,
			EndCondition = "LastStanding",
			RulesId = "WallDefense",
			EliminationKillsCharacter = false,
			MatchSeconds = 300,
			SpeedUpSeconds = tierSeconds,
			Rounds = { IntermissionSeconds = 5, ResetDelaySeconds = 3, ResetCharacters = false },
		},
	},
	Feedback = {
		HitFlash = {
			DurationSeconds = 0.35,
			Color = Color3.fromRGB(255, 255, 255),
			StartTransparency = 0.3,
		},
		DangerZone = {
			DepthStuds = 8,
			StandingTransparency = 0.85,
			OpenTransparency = 0.3,
			OpenSeconds = 0.25,
		},
		AreaBoundary = {
			ThicknessStuds = 0.5,
			Transparency = 0.4,
		},
		CameraShake = {
			Frequency = 28,
			BallHit = { Magnitude = 0.15, DurationSeconds = 0.15 },
			WallHit = { Magnitude = 0.4, DurationSeconds = 0.3 },
			Goal = { Magnitude = 0.9, DurationSeconds = 0.5 },
		},
	},
	Diagnostics = {
		StrikeTrace = false,
		PacingLog = false,
	},
}

local function requirePositive(value: number, name: string)
	-- value ~= value catches NaN, which passes every range check
	if value ~= value or value <= 0 or value == math.huge then
		error(`Wall Defense {name} must be a positive finite number, got {value}`)
	end
end

requirePositive(Module.Ball.Radius, "Ball Radius")
requirePositive(Module.Ball.Height, "Ball Height")
requirePositive(Module.Ball.Speed, "Ball Speed")
requirePositive(Module.Ball.LaunchSpeed, "Ball LaunchSpeed")
requirePositive(Module.Ball.LaunchTelegraphSeconds, "Ball LaunchTelegraphSeconds")
-- loss ~= loss catches NaN, which passes every range check
local bounceLoss = Module.Ball.BounceSpeedLoss
if bounceLoss ~= bounceLoss or bounceLoss < 0 or bounceLoss == math.huge then
	error(`Wall Defense Ball BounceSpeedLoss must be 0 or more and finite, got {bounceLoss}`)
end
requirePositive(Module.Ball.MaxSpeed, "Ball MaxSpeed")
if Module.Ball.MaxSpeed < Module.Ball.Speed then
	error("Wall Defense Ball MaxSpeed must not be below Speed")
end
-- multiplier ~= multiplier catches NaN, which passes every range check
if Module.Ball.StrikeSpeedMultiplier ~= Module.Ball.StrikeSpeedMultiplier or Module.Ball.StrikeSpeedMultiplier < 1 then
	error(`Wall Defense Ball StrikeSpeedMultiplier must be 1 or more, got {Module.Ball.StrikeSpeedMultiplier}`)
end
if Module.Ball.StrikeSpeedMultiplier == math.huge then
	error("Wall Defense Ball StrikeSpeedMultiplier must be finite")
end
requirePositive(Module.Ball.PowerStrikeSpeedMultiplier, "Ball PowerStrikeSpeedMultiplier")
if Module.Ball.PowerStrikeSpeedMultiplier < Module.Ball.StrikeSpeedMultiplier then
	error("Wall Defense Ball PowerStrikeSpeedMultiplier must not be below StrikeSpeedMultiplier")
end
do
	local tiers = Module.SpeedTiers
	requirePositive(tiers.SecondsPerTier, "SpeedTiers SecondsPerTier")
	requirePositive(tiers.AbsoluteMaxSpeed, "SpeedTiers AbsoluteMaxSpeed")
	if tiers.AbsoluteMaxSpeed < Module.Ball.MaxSpeed then
		error("Wall Defense SpeedTiers AbsoluteMaxSpeed must not be below Ball MaxSpeed")
	end
	for index, multiplier in tiers.Multipliers do
		requirePositive(multiplier, `SpeedTiers Multipliers[{index}]`)
	end
	if tiers.Multipliers[1] ~= 1 then
		error("Wall Defense SpeedTiers Multipliers[1] is Tier 0 and must be 1")
	end
end
requirePositive(Module.Ball.RelaunchDelaySeconds, "Ball RelaunchDelaySeconds")
requirePositive(Module.Simulation.MaxCatchUpSeconds, "Simulation MaxCatchUpSeconds")
-- spread ~= spread catches NaN, which passes every range check
if Module.Ball.LaunchSpread ~= Module.Ball.LaunchSpread or Module.Ball.LaunchSpread < 0 then
	error(`Wall Defense Ball LaunchSpread must be 0 or more, got {Module.Ball.LaunchSpread}`)
end
requirePositive(Module.Strike.Radius, "Strike Radius")
requirePositive(Module.PowerBurst.HoldSeconds, "PowerBurst HoldSeconds")
requirePositive(Module.PowerBurst.EnergyCost, "PowerBurst EnergyCost")
requirePositive(Module.PowerBurst.EnergyPerNormalStrike, "PowerBurst EnergyPerNormalStrike")
requirePositive(Module.Strike.CooldownSeconds, "Strike CooldownSeconds")
requirePositive(Module.Strike.MaxRewindSeconds, "Strike MaxRewindSeconds")
requirePositive(Module.Strike.GoalSaveSeconds, "Strike GoalSaveSeconds")
if Module.Strike.GoalSaveSeconds > Module.Strike.MaxRewindSeconds then
	error("Wall Defense Strike GoalSaveSeconds must not exceed MaxRewindSeconds")
end
-- angle ~= angle catches NaN, which passes every range check
local duelAngle = Module.Strike.DuelAimHalfAngleDegrees
if duelAngle ~= duelAngle or duelAngle <= 0 or duelAngle > 180 then
	error(`Wall Defense Strike DuelAimHalfAngleDegrees must be above 0 and at most 180, got {duelAngle}`)
end
requirePositive(Module.Strike.ClaimWalkSeconds, "Strike ClaimWalkSeconds")
requirePositive(Module.Strike.ClaimCheckSeconds, "Strike ClaimCheckSeconds")
requirePositive(Module.Strike.ClaimMatchStuds, "Strike ClaimMatchStuds")
requirePositive(Module.Strike.ServerToleranceStuds, "Strike ServerToleranceStuds")
requirePositive(Module.Strike.ClientToleranceStuds, "Strike ClientToleranceStuds")
requirePositive(Module.Strike.ServerCooldownSlackSeconds, "Strike ServerCooldownSlackSeconds")
-- The slack must leave a cooldown, since a Cooldown cannot last 0 seconds
if Module.Strike.ServerCooldownSlackSeconds >= Module.Strike.CooldownSeconds then
	error("Wall Defense Strike ServerCooldownSlackSeconds must be less than CooldownSeconds")
end
requirePositive(Module.Dash.DurationSeconds, "Dash DurationSeconds")
requirePositive(Module.Dash.PeakSpeed, "Dash PeakSpeed")
requirePositive(Module.Dash.CurveExponent, "Dash CurveExponent")
requirePositive(Module.Dash.MaxAcceleration, "Dash MaxAcceleration")
-- handoff ~= handoff catches NaN, which passes every range check
local handoff = Module.Dash.WalkHandoffStart
if handoff ~= handoff or handoff < 0 or handoff >= 1 then
	error(`Wall Defense Dash WalkHandoffStart must be at least 0 and below 1, got {handoff}`)
end
requirePositive(Module.Dash.CooldownSeconds, "Dash CooldownSeconds")
requirePositive(Module.Dash.ServerCooldownSlackSeconds, "Dash ServerCooldownSlackSeconds")
if Module.Dash.ServerCooldownSlackSeconds >= Module.Dash.CooldownSeconds then
	error("Wall Defense Dash ServerCooldownSlackSeconds must be less than CooldownSeconds")
end
requirePositive(Module.Movement.SpeedTolerance, "Movement SpeedTolerance")
requirePositive(Module.Movement.BurstSeconds, "Movement BurstSeconds")
requirePositive(Module.Movement.ReplicationGraceSeconds, "Movement ReplicationGraceSeconds")
requirePositive(Module.Movement.SettleSeconds, "Movement SettleSeconds")
requirePositive(Module.Movement.BoundsMarginStuds, "Movement BoundsMarginStuds")
requirePositive(Module.Simulation.StepSeconds, "Simulation StepSeconds")
requirePositive(Module.Arena.WallHeightStuds, "Arena WallHeightStuds")
requirePositive(Module.Arena.WallThicknessStuds, "Arena WallThicknessStuds")
for index, layoutConfig in Module.Arena.Layouts do
	-- Generating validates the Layout, so a bad number fails at load
	ArenaLayout.generate(layoutConfig)
	if layoutConfig.Participants ~= index + 1 then
		error(`Wall Defense Arena Layouts[{index}] must be for {index + 1} Participants`)
	end
end
local maxTestPlayers = #Module.Arena.Layouts + 1
local testPlayers = Module.TestMatch.MinPlayers
-- testPlayers % 1 ~= 0 also catches NaN
if testPlayers % 1 ~= 0 or testPlayers < 2 or testPlayers > maxTestPlayers then
	error(`Wall Defense TestMatch MinPlayers must be a whole number from 2 to {maxTestPlayers}, got {testPlayers}`)
end
local gatherSeconds = Module.TestMatch.GatherSeconds
-- gatherSeconds ~= gatherSeconds catches NaN
if gatherSeconds ~= gatherSeconds or gatherSeconds < 0 or gatherSeconds == math.huge then
	error(`Wall Defense TestMatch GatherSeconds must be 0 or more and finite, got {gatherSeconds}`)
end
for modeName, mode in Module.ArenaModes do
	if mode.Id ~= modeName then
		error(`Wall Defense ArenaModes.{modeName} must have the Id "{modeName}", got "{mode.Id}"`)
	end
	if mode.MaxPlayers > maxTestPlayers then
		error(`Wall Defense ArenaModes.{modeName} MaxPlayers must be at most {maxTestPlayers}`)
	end
end
requirePositive(Module.ClassicDefense.Lives, "ClassicDefense Lives")
if Module.ClassicDefense.Lives % 1 ~= 0 then
	error(`Wall Defense ClassicDefense Lives must be a whole number, got {Module.ClassicDefense.Lives}`)
end
requirePositive(Module.ClassicDefense.WallLowerSeconds, "ClassicDefense WallLowerSeconds")
requirePositive(Module.Breakthrough.HitsPerPanel, "Breakthrough HitsPerPanel")
if Module.Breakthrough.HitsPerPanel % 1 ~= 0 then
	error(`Wall Defense Breakthrough HitsPerPanel must be a whole number, got {Module.Breakthrough.HitsPerPanel}`)
end
requirePositive(Module.Breakthrough.PanelsPerWall, "Breakthrough PanelsPerWall")
if Module.Breakthrough.PanelsPerWall % 1 ~= 0 then
	error(`Wall Defense Breakthrough PanelsPerWall must be a whole number, got {Module.Breakthrough.PanelsPerWall}`)
end
if Module.TestMatch.Mode ~= "ClassicDefense" and Module.TestMatch.Mode ~= "Breakthrough" then
	error(`Wall Defense TestMatch Mode must be "ClassicDefense" or "Breakthrough", got {Module.TestMatch.Mode}`)
end
requirePositive(Module.Feedback.HitFlash.DurationSeconds, "Feedback HitFlash DurationSeconds")
local flashStart = Module.Feedback.HitFlash.StartTransparency
-- flashStart ~= flashStart catches NaN, which passes every range check
if flashStart ~= flashStart or flashStart < 0 or flashStart > 1 then
	error(`Wall Defense Feedback HitFlash StartTransparency must be from 0 to 1, got {flashStart}`)
end
requirePositive(Module.Feedback.DangerZone.DepthStuds, "Feedback DangerZone DepthStuds")
requirePositive(Module.Feedback.DangerZone.OpenSeconds, "Feedback DangerZone OpenSeconds")
requirePositive(Module.Feedback.AreaBoundary.ThicknessStuds, "Feedback AreaBoundary ThicknessStuds")
local function requireTransparency(value: number, name: string)
	-- value ~= value catches NaN, which passes every range check
	if value ~= value or value < 0 or value > 1 then
		error(`Wall Defense Feedback {name} must be from 0 to 1, got {value}`)
	end
end
requireTransparency(Module.Feedback.DangerZone.StandingTransparency, "DangerZone StandingTransparency")
requireTransparency(Module.Feedback.DangerZone.OpenTransparency, "DangerZone OpenTransparency")
requireTransparency(Module.Feedback.AreaBoundary.Transparency, "AreaBoundary Transparency")
requirePositive(Module.Feedback.CameraShake.Frequency, "Feedback CameraShake Frequency")
local function requireShakeProfile(profile: CameraShakeProfile, name: string)
	-- magnitude ~= magnitude catches NaN, which passes every range check
	local magnitude = profile.Magnitude
	if magnitude ~= magnitude or magnitude < 0 or magnitude == math.huge then
		error(`Wall Defense Feedback CameraShake {name} Magnitude must be 0 or more, got {magnitude}`)
	end
	requirePositive(profile.DurationSeconds, `Feedback CameraShake {name} DurationSeconds`)
end
requireShakeProfile(Module.Feedback.CameraShake.BallHit, "BallHit")
requireShakeProfile(Module.Feedback.CameraShake.WallHit, "WallHit")
requireShakeProfile(Module.Feedback.CameraShake.Goal, "Goal")

return Module
