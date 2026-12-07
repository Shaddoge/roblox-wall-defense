--!nonstrict

-- Run in the Studio server VM of a two-client Breakthrough Test Match.
assert(game:GetService("RunService"):IsServer() and game:GetService("RunService"):IsStudio(), "Use the Studio server")
-- Separate Studio command-bar evaluations share the probe through this table.
-- selene: allow(global_usage)
local runtime = _G
assert(game.PlaceId == 130614782331682 and not runtime.PanelTiming, "Wrong place or probe already installed")
local Players = game:GetService("Players")
local server = game.ServerScriptService.Server
local shared = game.ReplicatedStorage.Shared
local BallSimulation = require(shared.BallSimulation)
local config = require(shared.WallDefenseConfig)
local guard = require(server.CourtActionGuard)
local rulesModule = require(server.DefenseRules)
local fixture = require(server.StrikeReproHarness)

local probe = { Rows = {}, Busy = false }
runtime.PanelTiming = probe
local currentRules
local originalNew = rulesModule.new
config.TestMatch.StrikeOverlapPractice = false
rulesModule.new = function(...)
	currentRules = originalNew(...)
	return currentRules
end
workspace:SetAttribute("StrikeTrace", true)

local function waitForMatch(player, lastCourt)
	local deadline = os.clock() + 100
	repeat
		local court = guard.getCourt(player)
		if
			currentRules
			and court == currentRules._Court
			and court ~= lastCourt
			and court._Connection
			and court._Ball.Velocity.Magnitude > 0
			and court._Clock < 4
		then
			return court
		end
		task.wait(0.05)
	until os.clock() >= deadline
	error("No fresh Breakthrough Match launched")
end

local function runTrial(player, court, kind, profile, speed)
	local id = court:GetTerritoryOf(player)
	local side = court._TerritoryById[id].Side
	local wall = court._Polygon[side]
	local panel = 2
	local normal = wall.Normal
	local midpoint = wall.Start + wall.Tangent * (wall.Length / 2)
	local contact = midpoint + normal * config.Ball.Radius
	local root = guard.getAliveRoot(player)
	local position = court:ToCourtPosition(root.Position)
	local lead = 0.34
	local offset = if kind == "Early" then 0.008 elseif kind == "Late" then 0.27 else 0.086
	local hp = if kind == "Intact" then 2 else 1
	local rules = currentRules
	assert(rules:GetHitsLeft(player, panel) == 1 and wall.Panels[panel].Behavior == "Wall", "Panel already hit")
	rules._HitsPerPanel = hp
	rules._HitsLeft[player][panel] = hp
	local row = {
		Kind = kind,
		Profile = profile,
		Court = court.Id,
		Player = player.UserId,
		Side = side,
		Panel = panel,
		InitialHP = hp,
		Root = tostring(position),
		Speed = speed,
		Offset = offset,
	}
	table.insert(probe.Rows, row)
	fixture.seed(player, contact + normal * (speed * lead) - position, -normal * speed)
	row.Generation = court:GetGeneration()
	row.Course = court:GetCourseId()
	row.Geometry = court:GetGeometryVersion()
	local shadow
	local eventConn = court.BallEvent:Connect(function(event, stamp)
		if not shadow and event.Kind == "WallHit" and event.Side == side and event.Panel == panel then
			row.ContactClock = stamp.StateClock
			-- History records are append-only. Keep the polygon and entries before damage.
			shadow = { _History = table.clone(court._History), _Polygon = BallSimulation.copyPolygon(court._Polygon) }
		end
	end)
	local commitConn = court.WallHitCommitted:Connect(function(territory, hitPanel)
		if territory == id and hitPanel == panel and not row.CommitClock then
			row.CommitClock = court._Clock
			row.CommitBallClock = court._BallClock
		end
	end)
	local brokeConn = court.WallBroken:Connect(function(hitSide, hitPanel)
		if hitSide == side and hitPanel == panel then
			row.BreakClock = court._GeometryClock
			row.BreakCourtClock = court._Clock
			row.BreakVersion = court:GetGeometryVersion()
		end
	end)
	local tryStrike = court.TryStrike
	court.TryStrike = function(self, striker, strikerPosition, aim, rewind, trace, origin, clickedAt)
		if striker ~= player then
			return tryStrike(self, striker, strikerPosition, aim, rewind, trace, origin, clickedAt)
		end
		row.Request = origin.RequestId
		row.Click = clickedAt
		row.ClickCourtClock = clickedAt - self._ClockOrigin
		row.ReceiptClock = self._Clock
		row.GenerationAtDecision = self:GetGeneration()
		row.CourseAtDecision = self:GetCourseId()
		row.VersionAtDecision = self:GetGeometryVersion()
		row.GenerationFloor = self._GenerationClock
		row.GeometryFloor = self._GeometryClock
		row.Requested = math.min(
			self._Clock,
			self._Clock + self._Accumulator - math.clamp(rewind, 0, config.Strike.MaxRewindSeconds)
		)
		if shadow and row.Requested >= row.ContactClock and (not row.BreakClock or row.Requested < row.BreakClock) then
			local state, evaluated, course = self._GetBallAt(shadow, row.Requested)
			row.ComparisonClock = evaluated
			row.ComparisonCourse = course
			row.ComparisonDistance = if state then (state.Position - strikerPosition).Magnitude else nil
		end
		local reason = tryStrike(self, striker, strikerPosition, aim, rewind, trace, origin, clickedAt)
		row.Result = reason
		row.Sample = trace.SampleClock
		row.Evaluated = trace.StrikeClock
		row.Distance = trace.Distance
		row.Limit = trace.Threshold
		row.SampleCourse = trace.SampledCourseId
		return reason
	end
	local scheduled = court._ClockOrigin + court._BallClock + lead + offset
	player:SetAttribute("StrikeFixtureSwingAt", scheduled)
	task.wait(1.05)
	court.TryStrike = nil
	eventConn:Disconnect()
	commitConn:Disconnect()
	brokeConn:Disconnect()
	row.FinalHP = rules:GetHitsLeft(player, panel)
	row.FinalVersion = court:GetGeometryVersion()
	-- End this trial through the real goal rule so the next one has a fresh Court.
	for _ = 1, 3 do
		if court:IsDestroyed() or rules:IsFinished() then
			break
		end
		fixture.seed(player, contact + normal * 3 - court:ToCourtPosition(root.Position), -normal * speed)
		task.wait(0.32)
	end
end

function probe.Run(kinds, profile, speed)
	assert(not probe.Busy, "A series is already running")
	probe.Busy = true
	probe.Error = nil
	local player = Players:FindFirstChild("Player1")
	task.spawn(function()
		local ok, message = pcall(function()
			for _, kind in kinds do
				local court = waitForMatch(player, probe.LastCourt)
				probe.LastCourt = court
				runTrial(player, court, kind, profile, speed)
			end
		end)
		if not ok then
			probe.Error = tostring(message)
		end
		probe.Busy = false
	end)
end
return "Panel timing probe ready"
