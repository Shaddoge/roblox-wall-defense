--!strict

--[[
	One Court's ball: the server simulates it in the Court's local space with
	BallSimulation at a fixed step, and relaunches it after a miss. A Court is
	built from a model that follows the contract in docs/world-models.md, is
	created for one Session, and owns only what it creates (its connection and
	its signals). It never destroys the model, and reads no queue, Lobby,
	profile or Rewards state, so the same Court runs under Solo Practice and
	under an Arena Match.

	The ball has no Instance: clients draw it from the events this Court fires
	(see CourtBallService).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Signal = require(ReplicatedStorage.Packages.signal)
local Trove = require(ReplicatedStorage.Packages.trove)

local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)

local Module = {}
Module.__index = Module

--[[
	Missed: the ball had already missed at the strike's moment and waits to
	relaunch. NotLaunched: no ball is
	moving (before the first launch, or the Court is destroyed). NoHistory: no
	course reaches the strike's moment.
]]
export type StrikeResult = "Struck" | "OutOfRange" | "Missed" | "NotLaunched" | "NoHistory" | "InvalidAim"

-- Where the ball was and which way it went when its course last changed. Between
-- two courses the ball moves in straight lines, so this is all a rewind needs.
type Course = {
	-- On the Court's simulation clock
	Clock: number,
	Position: Vector2,
	-- Zero while the ball is stopped
	Velocity: Vector2,
}

-- Everything a client needs to draw the ball, copied so it cannot change the Court
export type BallSnapshot = {
	Frame: CFrame,
	FloorTop: number,
	Bounds: BallSimulation.Bounds,
	-- Court space; a Velocity of zero means the ball is waiting to relaunch
	Position: Vector2,
	Velocity: Vector2,
}

export type Court = typeof(setmetatable(
	{} :: {
		Model: Model,
		-- Position and velocity, in Court space, of each launch
		BallLaunched: Signal.Signal<Vector2, Vector2>,
		-- Position and new velocity, in Court space, of each accepted strike
		BallStruck: Signal.Signal<Vector2, Vector2>,
		BallEvent: Signal.Signal<BallSimulation.Event>,
		_Bounds: BallSimulation.Bounds,
		_Frame: CFrame,
		_FloorTop: number,
		_LaunchPosition: Vector2,
		_PlayerSpawn: BasePart,
		_Ball: BallSimulation.State,
		-- Oldest first, covering at least the longest rewind
		_History: { Course },
		_Random: Random,
		_Clock: number,
		_Accumulator: number,
		-- Real time the simulation skipped because a frame was too long to catch up
		_DroppedSeconds: number,
		-- When the waiting ball missed, so a strike clicked before then can save it
		_MissClock: number?,
		_RelaunchAt: number?,
		_Connection: RBXScriptConnection?,
		_IsDestroyed: boolean,
		_Trove: Trove.Trove,
	},
	Module
))

local function getPart(model: Model, name: string): BasePart
	local part = model:FindFirstChild(name)
	if not part or not part:IsA("BasePart") then
		error(`Court "{model.Name}" needs a BasePart named {name}`)
	end
	return part
end

--[[
	Reads the contract from the model: Floor sets the Court's frame, each wall
	sets its side of the bounds by its inner face, and the walls must be
	axis-aligned with the Floor.
]]
function Module.new(model: Model): Court
	local floor = getPart(model, "Floor")
	local frame = floor.CFrame
	local ballSpawn = getPart(model, "BallSpawn")

	local function localPosition(part: BasePart): Vector3
		return frame:PointToObjectSpace(part.Position)
	end

	local leftWall = getPart(model, "LeftWall")
	local rightWall = getPart(model, "RightWall")
	local farWall = getPart(model, "FarWall")
	local nearWall = getPart(model, "NearWall")
	local bounds: BallSimulation.Bounds = {
		MinX = localPosition(leftWall).X + leftWall.Size.X / 2,
		MaxX = localPosition(rightWall).X - rightWall.Size.X / 2,
		FarZ = localPosition(farWall).Z + farWall.Size.Z / 2,
		NearZ = localPosition(nearWall).Z - nearWall.Size.Z / 2,
	}

	local config = WallDefenseConfig.Ball
	BallSimulation.validateBounds(bounds, config.Radius)

	local spawn = localPosition(ballSpawn)
	local launchPosition = Vector2.new(spawn.X, spawn.Z)
	local isInsideX = launchPosition.X >= bounds.MinX + config.Radius
		and launchPosition.X <= bounds.MaxX - config.Radius
	local isInsideZ = launchPosition.Y >= bounds.FarZ + config.Radius
		and launchPosition.Y <= bounds.NearZ - config.Radius
	if not (isInsideX and isInsideZ) then
		error(`Court "{model.Name}" BallSpawn must lie inside the walls, clear of the ball's radius`)
	end

	local trove = Trove.new()

	local self = setmetatable({
		Model = model,
		BallLaunched = trove:Add(Signal.new() :: Signal.Signal<Vector2, Vector2>),
		BallStruck = trove:Add(Signal.new() :: Signal.Signal<Vector2, Vector2>),
		BallEvent = trove:Add(Signal.new() :: Signal.Signal<BallSimulation.Event>),
		_Bounds = bounds,
		_Frame = frame,
		_FloorTop = floor.Size.Y / 2,
		_LaunchPosition = launchPosition,
		_PlayerSpawn = getPart(model, "PlayerSpawn"),
		-- At rest until Start launches it
		_Ball = { Position = launchPosition, Velocity = Vector2.zero },
		_History = {},
		_Random = Random.new(),
		_Clock = 0,
		_Accumulator = 0,
		_DroppedSeconds = 0,
		_MissClock = nil,
		_RelaunchAt = nil,
		_Connection = nil,
		_IsDestroyed = false,
		_Trove = trove,
	}, Module)

	return self
end

function Module.GetPlayerSpawn(self: Court): CFrame
	return self._PlayerSpawn.CFrame
end

function Module.IsDestroyed(self: Court): boolean
	return self._IsDestroyed
end

function Module.GetBallSnapshot(self: Court): BallSnapshot
	return {
		Frame = self._Frame,
		FloorTop = self._FloorTop,
		Bounds = table.clone(self._Bounds),
		Position = self._Ball.Position,
		Velocity = self._Ball.Velocity,
	}
end

--[[
	Applies the Court's rules to a Player's character. Call it on every spawn:
	a new character starts with the default Humanoid values. The Court allows
	no jumping, set here on the server so a client cannot opt out.
]]
function Module.PrepareCharacter(_self: Court, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end

	-- R15 reads JumpHeight and R6 reads JumpPower, depending on UseJumpPower
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
end

-- Court space is X and Z of the Floor's frame, as BallSimulation uses
function Module.ToCourtPosition(self: Court, worldPosition: Vector3): Vector2
	local position = self._Frame:PointToObjectSpace(worldPosition)
	return Vector2.new(position.X, position.Z)
end

function Module.ToCourtDirection(self: Court, worldDirection: Vector3): Vector2
	local direction = self._Frame:VectorToObjectSpace(worldDirection)
	return Vector2.new(direction.X, direction.Z)
end

-- Whether a world position lies inside the walls' inner faces, widened by
-- marginStuds on every side. Height is not checked.
function Module.ContainsPosition(self: Court, worldPosition: Vector3, marginStuds: number): boolean
	local position = self:ToCourtPosition(worldPosition)
	local bounds = self._Bounds
	return position.X >= bounds.MinX - marginStuds
		and position.X <= bounds.MaxX + marginStuds
		and position.Y >= bounds.FarZ - marginStuds
		and position.Y <= bounds.NearZ + marginStuds
end

--[[
	Sends the ball along the aim (any length above zero, in Court space) if it
	is in play and within the strike radius of the Player's Court position.
	Anything else returns the reason and leaves the ball unchanged. The caller
	owns who may strike and how often.

	The strike is judged as of rewindSeconds ago (clamped to
	Strike.MaxRewindSeconds), when the Player pressed the button and saw the
	ball where it was then: the range is checked against the ball's position at
	that moment, the ball is redirected from there, and the new course is
	carried forward to now. A ball that was stopped at that moment is struck as
	it starts moving. BallStruck fires with the ball's state now.

	A strike clicked before a miss saves the ball even when it arrives after
	the miss: the relaunch is canceled and clients, already sent the Miss, are
	sent the Strike. The miss costs nothing at 0.1; once a miss damages a wall,
	that damage must wait out Strike.MaxRewindSeconds before it is committed.

	A trace table, if given, is filled with what the judgment used (Studio
	diagnostics only; see StrikeTrace).
]]
function Module.TryStrike(
	self: Court,
	playerPosition: Vector2,
	aim: Vector2,
	rewindSeconds: number,
	trace: StrikeTrace.CourtTrace?
): StrikeResult
	if trace ~= nil then
		trace.RequestedRewind = rewindSeconds
		trace.Clock = self._Clock
		trace.Accumulator = self._Accumulator
		trace.DroppedSeconds = self._DroppedSeconds
		trace.CurrentPosition = self._Ball.Position
	end

	if self._IsDestroyed then
		return "NotLaunched"
	end

	-- Written as not (>=) so a NaN counts as no rewind
	local rewind = if rewindSeconds >= 0 then math.min(rewindSeconds, WallDefenseConfig.Strike.MaxRewindSeconds) else 0
	-- The ball was last simulated at the Clock, up to a step before real time
	local sampleClock = math.min(self._Clock, self._Clock + self._Accumulator - rewind)

	local missClock = self._MissClock
	if missClock ~= nil then
		if not (sampleClock < missClock) then
			return "Missed"
		end
	elseif self._Ball.Velocity == Vector2.zero then
		return "NotLaunched"
	end
	local ball, strikeClock = self:_GetBallAt(sampleClock)
	-- The tolerance keeps a hit the client drew at the ring's edge from being
	-- lost to rounding or a few milliseconds of clock error
	local threshold = WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ServerToleranceStuds
	if trace ~= nil then
		trace.UsedRewind = rewind
		trace.SampleClock = sampleClock
		trace.StrikeClock = strikeClock
		trace.Threshold = threshold
		if ball ~= nil then
			trace.SampledPosition = ball.Position
			trace.SampledVelocity = ball.Velocity
			trace.Distance = (ball.Position - playerPosition).Magnitude
		end
	end
	if ball == nil then
		return "NoHistory"
	end

	-- Written as not (<=) so a NaN distance is out of range
	local distance = (ball.Position - playerPosition).Magnitude
	if not (distance <= threshold) then
		return "OutOfRange"
	end

	local strikeSpeed = WallDefenseConfig.Ball.Speed * WallDefenseConfig.Ball.StrikeSpeedMultiplier
	if not BallSimulation.redirect(ball, aim, strikeSpeed) then
		return "InvalidAim"
	end

	-- The history after the strike belongs to a course that never happened
	local history = self._History
	while #history > 0 and history[#history].Clock > strikeClock do
		table.remove(history)
	end
	self:_Record(strikeClock, ball.Position, ball.Velocity)
	-- A saved miss is part of the discarded course
	self._MissClock = nil
	self._RelaunchAt = nil

	local events = BallSimulation.step(ball, self._Clock - strikeClock, self._Bounds, WallDefenseConfig.Ball)
	local missEvent: BallSimulation.Event? = nil
	for _, event in events do
		self:_Record(strikeClock + event.Time, event.Position, event.Velocity)
		if event.Kind == "Miss" then
			missEvent = event
			self._MissClock = strikeClock + event.Time
			self._RelaunchAt = strikeClock + event.Time + WallDefenseConfig.Ball.RelaunchDelaySeconds
		end
	end

	self._Ball = ball
	-- Bounces inside the window are already in the ball's state, so clients
	-- are sent only where the ball is now
	self.BallStruck:Fire(ball.Position, ball.Velocity)
	if missEvent ~= nil and not self._IsDestroyed then
		self.BallEvent:Fire(missEvent)
	end
	return "Struck"
end

--[[
	Starts the simulation and launches the first ball. Does nothing if the
	Court is already running or destroyed.
]]
function Module.Start(self: Court)
	if self._IsDestroyed or self._Connection ~= nil then
		return
	end

	self._Connection = self._Trove:Connect(RunService.Heartbeat, function(dt: number)
		self:_OnHeartbeat(dt)
	end)
	self:_Launch()
end

--[[
	Disconnects the simulation and the signals. Leaves the model alone. Safe to
	call more than once.
]]
function Module.Destroy(self: Court)
	if self._IsDestroyed then
		return
	end

	self._IsDestroyed = true
	self._Trove:Destroy()
end

function Module._Launch(self: Court)
	local config = WallDefenseConfig.Ball
	local sideways = self._Random:NextNumber(-config.LaunchSpread, config.LaunchSpread)
	-- Toward the near wall, where the Player stands
	local direction = Vector2.new(sideways, 1)

	self._Ball = BallSimulation.new(self._LaunchPosition, direction, config.Speed)
	self._MissClock = nil
	self._RelaunchAt = nil
	self:_Record(self._Clock, self._Ball.Position, self._Ball.Velocity)
	self.BallLaunched:Fire(self._Ball.Position, self._Ball.Velocity)
end

-- Notes a change of the ball's course for rewinding, and forgets what no rewind can reach
function Module._Record(self: Court, clock: number, position: Vector2, velocity: Vector2)
	local history = self._History
	table.insert(history, { Clock = clock, Position = position, Velocity = velocity })

	-- The oldest course stays as the base for a rewind that lands just after the cutoff
	local cutoff = self._Clock - WallDefenseConfig.Strike.MaxRewindSeconds - WallDefenseConfig.Simulation.StepSeconds
	while #history >= 2 and history[2].Clock <= cutoff do
		table.remove(history, 1)
	end
end

--[[
	The ball as it was at the Court clock time, and the time it is for: later
	than asked if the ball was stopped then (it is taken as it starts moving
	again) or the history does not reach back that far. Nil if it never moved.
]]
function Module._GetBallAt(self: Court, clock: number): (BallSimulation.State?, number)
	local history = self._History
	local index = 1
	for candidate = #history, 1, -1 do
		if history[candidate].Clock <= clock then
			index = candidate
			break
		end
	end

	local course = history[index]
	if course ~= nil and course.Velocity == Vector2.zero then
		course = history[index + 1]
	end
	if course == nil then
		return nil, clock
	end

	local atClock = math.max(course.Clock, clock)
	local state: BallSimulation.State = { Position = course.Position, Velocity = course.Velocity }
	BallSimulation.step(state, atClock - course.Clock, self._Bounds, WallDefenseConfig.Ball)
	return state, atClock
end

function Module._OnHeartbeat(self: Court, dt: number)
	local stepSeconds = WallDefenseConfig.Simulation.StepSeconds
	local maxCatchUp = WallDefenseConfig.Simulation.MaxCatchUpSeconds
	self._DroppedSeconds += math.max(self._Accumulator + dt - maxCatchUp, 0)
	self._Accumulator = math.min(self._Accumulator + dt, maxCatchUp)

	while self._Accumulator >= stepSeconds and not self._IsDestroyed do
		self._Accumulator -= stepSeconds
		self:_Step(stepSeconds)
	end
end

function Module._Step(self: Court, stepSeconds: number)
	self._Clock += stepSeconds

	local relaunchAt = self._RelaunchAt
	if relaunchAt ~= nil then
		if self._Clock >= relaunchAt then
			self:_Launch()
		end
		return
	end

	local events = BallSimulation.step(self._Ball, stepSeconds, self._Bounds, WallDefenseConfig.Ball)
	for _, event in events do
		-- A BallEvent listener may destroy the Court
		if self._IsDestroyed then
			return
		end
		self:_Record(self._Clock - stepSeconds + event.Time, event.Position, event.Velocity)
		if event.Kind == "Miss" then
			self._MissClock = self._Clock - stepSeconds + event.Time
			self._RelaunchAt = self._Clock + WallDefenseConfig.Ball.RelaunchDelaySeconds
		end
		self.BallEvent:Fire(event)
	end
end

return Module
