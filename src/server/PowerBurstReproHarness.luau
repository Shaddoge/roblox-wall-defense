--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local Court = require(script.Parent.Court)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local StrikeReproHarness = require(script.Parent.StrikeReproHarness)

local Module = {}

-- Uses private state only to seed a repeatable Studio trial, never for live admission.
function Module.prepare(player: Player)
	assert(RunService:IsStudio() and RunService:IsServer(), "Power Burst fixtures require a Studio server")
	local court = assert(CourtActionGuard.getCourt(player), "Wait for the Player's active Court")
	assert(court._Connection ~= nil, "Wait for active play")
	court:Stop()
	StrikeReproHarness.seed(player, Vector2.zero, Vector2.new(0.01, 0))
	player:SetAttribute("PowerBurstFixtureEnergy", WallDefenseConfig.PowerBurst.EnergyCost)
end

function Module.checkRules(): { string }
	assert(RunService:IsStudio() and RunService:IsServer(), "Power Burst fixtures require a Studio server")
	local players = Players:GetPlayers()
	assert(#players >= 2, "Run the rules fixture with two living clients")
	local owner, opponent = players[1], players[2]
	local layout = ArenaLayout.generate(WallDefenseConfig.Arena.Layouts[1])
	local model = ArenaBuilder.build(layout, CFrame.new(0, -1000, 0), workspace)
	local court = Court.fromLayout(model, layout)
	court:AssignTerritory(owner, "Territory1")
	court:AssignTerritory(opponent, "Territory2")
	court:Start()
	assert(court._Connection, "Fixture Court did not start"):Disconnect()
	local passed: { string } = {}
	local function check(condition: boolean, name: string)
		assert(condition, name)
		table.insert(passed, name)
	end
	local function seed()
		court:Stop()
		court._Ball = { Position = Vector2.zero, Velocity = Vector2.new(40, 0) }
		court._RelaunchAt = nil
		court._LastStrikeClock = nil
		court._LastStriker = opponent
		court._ClockOrigin = workspace:GetServerTimeNow() - court._Clock
		court:_Record(court._Clock, court._Ball.Position, court._Ball.Velocity)
	end
	local spent = 0
	local function spend(): boolean
		spent += 1
		return true
	end
	local function current(): boolean
		return true
	end
	local function capture(): number
		check(
			court:TryCapture(owner, Vector2.zero, court:GetCourseId(), spend, current) == "Captured",
			"capture succeeds"
		)
		return assert(court:GetCapture()).Id
	end
	local function strike(player: Player, id: number?, time: number?): Court.StrikeResult
		return court:TryStrike(
			player,
			Vector2.zero,
			Vector2.new(0, -1),
			0,
			nil,
			nil,
			time or workspace:GetServerTimeNow(),
			id
		)
	end
	local ok, failure = pcall(function()
		seed()
		check(court:TryCapture(owner, Vector2.zero, court:GetCourseId(), function()
			return false
		end, current) == "NoEnergy", "empty meter changes no Ball state")
		check(court._Ball.Velocity.Magnitude == 40, "refused capture preserves velocity")
		check(
			court:TryCapture(owner, Vector2.new(100, 100), court:GetCourseId(), spend, current) == "OutOfRange",
			"capture checks range"
		)
		check(
			court:TryCapture(owner, Vector2.zero, court:GetCourseId() - 1, spend, current) == "StaleContext",
			"capture checks course"
		)
		check(spent == 0, "refusals spend no Energy")
		local before = workspace:GetServerTimeNow() - 0.01
		local id = capture()
		check(
			court:TryStrike(
				owner,
				Vector2.new(100, 100),
				Vector2.new(1, 0),
				0,
				nil,
				nil,
				workspace:GetServerTimeNow(),
				id
			)
					== "OutOfRange"
				and court:GetCapture() ~= nil,
			"out-of-range release keeps hold"
		)
		check(
			court:TryStrike(owner, Vector2.zero, Vector2.zero, 0, nil, nil, workspace:GetServerTimeNow(), id)
					== "InvalidAim"
				and court:GetCapture() ~= nil,
			"invalid aim keeps hold"
		)
		check(court._Ball.Velocity == Vector2.zero and spent == 1, "capture freezes and spends once")
		check(court:GetBallSnapshot().Capture ~= nil, "Sync snapshot identifies hold")
		check(
			court:TryCapture(opponent, Vector2.zero, court:GetCourseId(), spend, current) == "BallHeld" and spent == 1,
			"second contender cannot spend"
		)
		check(strike(opponent, id) == "StaleCapture", "opponent cannot release")
		check(strike(owner, nil, before) == "CaptureBoundary", "old normal input cannot cross capture")
		check(strike(owner, nil) == "BallHeld", "ordinary input cannot release")
		check(strike(owner, id + 1) == "StaleCapture", "release checks capture id")
		court:SetSpeedTier(4)
		check(
			strike(owner, id) == "Struck" and court._Ball.Velocity.Magnitude == 120,
			"release uses current Tier and ceiling"
		)
		check(court:GetLastStriker() == owner, "release updates credit")
		check(strike(owner, id) == "StaleCapture", "duplicate release cannot become normal")
		check(strike(owner, nil, before) == "CaptureBoundary", "old input remains blocked after release")
		check(
			strike(opponent, nil) == "Struck" and math.abs(court._Ball.Velocity.Magnitude - 84) < 0.001,
			"Normal return drops Power speed"
		)

		seed()
		id = capture()
		assert(court._Capture).ExpiresAt = workspace:GetServerTimeNow()
		check(strike(owner, id) == "StaleCapture", "expiry wins at the deadline")
		check(
			court._Ball.Velocity == Vector2.new(40, 0) and court:GetLastStriker() == opponent,
			"expiry restores incoming velocity and credit"
		)
		local course = court:GetCourseId()
		court:_UpdateCapture()
		check(court:GetCourseId() == course, "expiry resumes only once")

		seed()
		capture()
		assert(court._Capture).IsOwnerCurrent = function()
			return false
		end
		court:_UpdateCapture()
		check(court:GetCapture() == nil and court._Ball.Velocity.Magnitude == 40, "owner departure resumes")

		seed()
		local committed = 0
		court.WallHitCommitted:Connect(function()
			committed += 1
		end)
		table.insert(
			court._PendingHits,
			{ Clock = court._Clock - 1, TerritoryId = "Territory1", Panel = 1, Striker = opponent }
		)
		capture()
		court:_Step(WallDefenseConfig.Simulation.StepSeconds)
		check(committed == 1 and court:GetCapture() ~= nil, "pending damage commits during hold")
		court:_Step(WallDefenseConfig.Simulation.StepSeconds)
		check(committed == 1, "pending damage commits once")
		court:BreakPanel("Territory1", 1)
		check(
			court:GetCapture() ~= nil and court:GetBallSnapshot().Velocity == Vector2.zero,
			"Panel change preserves hold"
		)
		court:Stop()
		check(court:GetCapture() == nil and court._Ball.Velocity == Vector2.zero, "Stop discards capture")
		seed()
		capture()
		assert(court._Capture).Character = assert(opponent.Character, "The opponent lost their character")
		court:_UpdateCapture()
		check(court:GetCapture() == nil and court._Ball.Velocity.Magnitude == 40, "character replacement resumes")
		seed()
		capture()
		court:_OnHeartbeat(workspace:GetServerTimeNow() + 1)
		check(court:GetCapture() == nil and court._Ball.Velocity.Magnitude == 40, "clock discontinuity cancels hold")
		seed()
		capture()
		court:Destroy()
		check(court:GetCapture() == nil, "Destroy discards capture")
	end)
	court:Destroy()
	model:Destroy()
	assert(ok, tostring(failure))
	return passed
end

return Module
