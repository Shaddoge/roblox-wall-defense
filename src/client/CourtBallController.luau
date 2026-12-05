--!strict

--[[
	Draws the Player's Court ball. The server owns the ball (see Court) and
	sends only changes of its course (see CourtBallService). Between those
	messages this moves a local, non-colliding ball by the same BallSimulation
	rule, and each message resets its course, so it can drift only by the
	messages' travel time. The ball here is for the eyes: it decides nothing.

	A strike is predicted: when the Player swings with the ball in range, the
	local ball is redirected at once, by the rule the server will apply, so the
	hit does not wait a round trip. The server judges the strike as of the
	click (see Court:TryStrike), so its answer matches the prediction closely,
	and what differs is blended in over a moment instead of jumping. When the
	server refuses a strike it sends the ball's real state and the ball goes back.

	While the Player is in a Court it also shows the strike range and an arrow
	to the ball (see StrikeRangeIndicator).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.trove)

local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local CourtBallMessage = require(ReplicatedStorage.Shared.CourtBallMessage)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local StrikeAim = require(ReplicatedStorage.Shared.StrikeAim)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CameraShake = require(script.Parent.CameraShake)
local CourtFeedback = require(script.Parent.CourtFeedback)
local CourtInputController = require(script.Parent.CourtInputController)
local StrikeRangeIndicator = require(script.Parent.StrikeRangeIndicator)

type View = {
	Trove: Trove.Trove,
	Frame: CFrame,
	FloorTop: number,
	Polygon: BallSimulation.Polygon,
	-- How this Player's strikes are limited, as the server sent it
	Aim: StrikeAim.AimRule?,
	-- The course the ball is on; what is drawn is this plus Offset
	State: BallSimulation.State,
	-- A correction being blended in: where the ball was drawn minus where the
	-- new course puts it, shrinking to zero
	Offset: Vector2,
	-- Strikes this client moved its ball for that the server has not answered
	PendingPredictions: number,
	-- os.clock time of the latest predicted strike
	LastPredictedAt: number,
	Ball: Part,
	Range: StrikeRangeIndicator.StrikeRangeIndicator,
	-- Nil when the Court's model had not replicated, so Lives and hit flashes
	-- are missing but the ball is not
	Feedback: CourtFeedback.CourtFeedback?,
	-- os.clock time until which the strike pulse lasts
	PulseUntil: number,
	-- Kept for StrikeTrace only
	Trace: {
		Stamp: StrikeTrace.StateStamp?,
		CursorClock: number?,
		GeometryVersion: number?,
		Comparison: { RequestId: number, Predicted: boolean, Stamp: StrikeTrace.StateStamp? }?,
		LastKind: string?,
		LastSentAt: number?,
		LastAge: number?,
		LastRenderDelta: number,
		LastDrawn: Vector2,
		-- After a Strike or Correct: the largest one-frame move of the drawn
		-- ball until SettleUntil (os.clock)
		SettleKind: string?,
		SettleOrigin: StrikeTrace.Origin?,
		SettleUntil: number,
		SettlePeak: number,
		SettleExcess: number,
	},
}

local BALL_COLOR = Color3.fromRGB(255, 240, 160)
local MISSED_COLOR = Color3.fromRGB(255, 90, 90)
local MISSED_TRANSPARENCY = 0.5
local PULSE_SECONDS = 0.2
-- Extra size at the start of the pulse, as a share of the ball's size
local PULSE_GROWTH = 0.4
-- Longest a message's travel time is made up for, so a bad clock cannot send
-- the ball far
local MAX_CATCH_UP_SECONDS = 0.5
-- A correction decays by a factor of e every this many seconds
local OFFSET_TIME_CONSTANT_SECONDS = 0.07
-- A large correction (a strike answered the other way than predicted) decays
-- slower, or its first frames cover several studs and still read as a jump
local LARGE_OFFSET_STUDS = 4
local LARGE_OFFSET_TIME_CONSTANT_SECONDS = 0.15
-- A correction this large is a real disagreement, shown as it is instead of slid
local MAX_BLENDED_OFFSET_STUDS = 8
-- Closer than this the arrow's direction is meaningless
local MIN_ARROW_DISTANCE_STUDS = 0.5
-- How long StrikeTrace watches the drawn ball settle after a Strike or Correct
local TRACE_SETTLE_SECONDS = 0.5
-- Longer than any answer to a strike takes; the server sends none for a
-- request it drops as malformed or from a dead Player
local PREDICTION_TIMEOUT_SECONDS = 1
-- Longer than the server's cooldown between a client's Sync requests
local MODEL_RETRY_SECONDS = 0.6

local Module = {}

local player = Players.LocalPlayer
local currentView: View? = nil
local requestCourtSync: RemoteEvent? = nil

local function isInCourt(): boolean
	return player:GetAttribute(PlayerAttributes.InCourt) == true
end

local function getAliveRoot(): BasePart?
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function createBallPart(): Part
	local part = Instance.new("Part")
	part.Name = "Ball"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * WallDefenseConfig.Ball.Radius * 2
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = BALL_COLOR
	return part
end

-- Whether the side has a Panel that is not a plain reflecting wall: an owned
-- Wall, or a gap a ball can run through
local function canPassBehind(segment: BallSimulation.Segment): boolean
	for _, panel in segment.Panels do
		if panel.Behavior ~= "Reflect" then
			return true
		end
	end
	return false
end

-- Where the ball is drawn, kept inside the walls so a correction never shows it through
-- one. Behind a Wall it may run as far as it can go (its whole body behind the wall), since a
-- ball through a broken Panel really goes there, and only that wall holds it.
local function getDrawnPosition(view: View): Vector2
	local radius = WallDefenseConfig.Ball.Radius
	local position = view.State.Position + view.Offset
	for _, segment in view.Polygon do
		local height = (position - segment.Start):Dot(segment.Normal)
		if height < 0 and canPassBehind(segment) then
			local deepest = -(segment.Depth + radius)
			return if height < deepest then position + segment.Normal * (deepest - height) else position
		end
	end

	for _, segment in view.Polygon do
		local height = (position - segment.Start):Dot(segment.Normal)
		if height < radius then
			position += segment.Normal * (radius - height)
		end
	end
	return position
end

-- The Player's Court position, or nil without a living character
local function getPlayerCourtPosition(view: View): (Vector2?, Vector3?)
	local root = getAliveRoot()
	if root == nil then
		return nil, nil
	end

	local position = view.Frame:PointToObjectSpace(root.Position)
	return Vector2.new(position.X, position.Z), position
end

--[[
	Makes the ball follow a course that began at serverTime, moved forward by
	the time since, so it shows where the server's ball is now. With
	isBlended the ball is still drawn where it was and slides onto the new
	course, which hides small disagreements; without it the ball jumps, as a
	launch really does. A blend longer than maxBlendedStuds jumps instead,
	since a gap that large means the picture was wrong, not slightly late.
]]
local function setCourse(
	view: View,
	position: Vector2,
	velocity: Vector2,
	serverTime: number,
	isBlended: boolean,
	maxBlendedStuds: number,
	stamp: StrikeTrace.StateStamp?
)
	local drawn = view.State.Position + view.Offset

	local state: BallSimulation.State = { Position = position, Velocity = velocity }
	local age = workspace:GetServerTimeNow() - serverTime
	local elapsed = math.clamp(age, 0, MAX_CATCH_UP_SECONDS)
	BallSimulation.step(state, elapsed, view.Polygon, WallDefenseConfig.Ball)
	view.State = state

	local offset = drawn - state.Position
	view.Offset = if isBlended and offset.Magnitude <= maxBlendedStuds then offset else Vector2.zero

	local trace = view.Trace
	trace.Stamp = stamp
	trace.CursorClock = if stamp and age >= 0 and age <= MAX_CATCH_UP_SECONDS then stamp.StateClock + elapsed else nil
	if trace.CursorClock == nil then
		trace.Comparison = nil
	end
end

-- Observe the exact durations the live client simulates. To compare, advance
-- copies of the earlier state only, with the same polygon, to the later clock.
local function equalTimeError(view: View, event: CourtBallMessage.Event): (number?, number?, string?)
	local trace = view.Trace
	local origin = event.Origin
	local stamp = event.TraceStamp
	local baseline = trace.Stamp
	local cursor = trace.CursorClock
	local comparison = trace.Comparison
	if
		origin == nil
		or origin.UserId ~= player.UserId
		or comparison == nil
		or origin.RequestId ~= comparison.RequestId
	then
		return nil, nil, "NoMatchingInput"
	end
	local inputStamp = comparison.Stamp
	if stamp == nil or baseline == nil or cursor == nil or inputStamp == nil then
		return nil, nil, "NoClockCoverage"
	end
	if
		stamp.Epoch ~= baseline.Epoch
		or stamp.Epoch ~= inputStamp.Epoch
		or stamp.DroppedSeconds ~= baseline.DroppedSeconds
		or stamp.DroppedSeconds ~= inputStamp.DroppedSeconds
	then
		return nil, nil, "Discontinuity"
	end
	if
		stamp.GeometryVersion ~= baseline.GeometryVersion
		or stamp.GeometryVersion ~= inputStamp.GeometryVersion
		or stamp.GeometryVersion ~= trace.GeometryVersion
	then
		return nil, nil, "GeometryChanged"
	end
	if math.abs(cursor - stamp.StateClock) > MAX_CATCH_UP_SECONDS or stamp.StateClock < baseline.StateClock then
		return nil, nil, "OutsideComparisonWindow"
	end
	-- A stopped course may belong to a terminal event or pending relaunch.
	if view.State.Velocity == Vector2.zero or event.Velocity == Vector2.zero then
		return nil, nil, "Stopped"
	end

	local target = math.max(cursor, stamp.StateClock)
	local client = { Position = view.State.Position, Velocity = view.State.Velocity }
	local server = { Position = event.Position, Velocity = event.Velocity }
	local rules = WallDefenseConfig.Ball
	BallSimulation.step(client, target - cursor, view.Polygon, rules)
	BallSimulation.step(server, target - stamp.StateClock, view.Polygon, rules)
	if client.Velocity == Vector2.zero or server.Velocity == Vector2.zero then
		return nil, nil, "TerminalEvent"
	end
	return (client.Position - server.Position).Magnitude, target, nil
end

--[[
	Moves the ball as the server will when it accepts this strike. Returns why
	it did or did not, which only StrikeTrace reads.
]]
local function predictStrike(view: View, aim: Vector3): string
	if view.State.Velocity == Vector2.zero then
		return "Stopped"
	end

	local playerPosition = getPlayerCourtPosition(view)
	if playerPosition == nil then
		return "NoRoot"
	end

	-- Out of range the swing leaves the ball alone. The server tests its own
	-- historical ball and character positions.
	local reach = WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ClientToleranceStuds
	if (getDrawnPosition(view) - playerPosition).Magnitude > reach then
		return "OutOfRange"
	end

	local courtAim = view.Frame:VectorToObjectSpace(aim)
	-- The same resolution, speed and limit as the server's strike
	local direction = StrikeAim.resolve(Vector2.new(courtAim.X, courtAim.Z), view.Aim)
	local strikeSpeed = BallSimulation.strikeSpeed(WallDefenseConfig.Ball)
	if
		direction == nil
		or not BallSimulation.redirect(view.State, direction, strikeSpeed, WallDefenseConfig.Ball.MaxSpeed)
	then
		return "InvalidAim"
	end
	view.PulseUntil = os.clock() + PULSE_SECONDS
	CameraShake.add(WallDefenseConfig.Feedback.CameraShake.BallHit)
	view.PendingPredictions += 1
	view.LastPredictedAt = os.clock()
	return "Predicted"
end

local function startSettleTrace(view: View, kind: string, origin: StrikeTrace.Origin?)
	view.Trace.SettleKind = kind
	view.Trace.SettleOrigin = origin
	view.Trace.SettleUntil = os.clock() + TRACE_SETTLE_SECONDS
	view.Trace.SettlePeak = 0
	view.Trace.SettleExcess = 0
end

-- Logs the client's picture at the moment of a strike, before it is predicted
local function traceStrike(view: View, aim: Vector3, clickTime: number, requestId: number?)
	local raw = view.State.Position
	local drawn = getDrawnPosition(view)
	local playerPosition = getPlayerCourtPosition(view)
	local pendingBefore = view.PendingPredictions
	local trace = view.Trace
	local reason = predictStrike(view, aim)
	trace.Comparison = if pendingBefore == 0
			and requestId ~= nil
			and trace.CursorClock ~= nil
		then { RequestId = requestId, Predicted = reason == "Predicted", Stamp = trace.Stamp }
		else nil
	if reason == "Predicted" then
		startSettleTrace(
			view,
			"Predicted",
			if requestId then { UserId = player.UserId, RequestId = requestId } else nil
		)
	end

	StrikeTrace.log(
		"C",
		"strike",
		"player",
		player.UserId,
		"request",
		requestId,
		"click",
		clickTime,
		"predict",
		reason,
		"root",
		playerPosition,
		"raw",
		raw,
		"sampleClock",
		trace.CursorClock,
		"drawn",
		drawn,
		"offset",
		view.Offset.Magnitude,
		"wallClamp",
		(raw + view.Offset - drawn).Magnitude,
		"rawDist",
		if playerPosition then (raw - playerPosition).Magnitude else nil,
		"drawnDist",
		if playerPosition then (drawn - playerPosition).Magnitude else nil,
		"reach",
		WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ClientToleranceStuds,
		"pending",
		pendingBefore,
		"lastMsg",
		trace.LastKind,
		"lastSent",
		trace.LastSentAt,
		"lastAge",
		trace.LastAge,
		"renderDt",
		trace.LastRenderDelta
	)
end

local function renderStep(view: View, deltaSeconds: number)
	local radius = WallDefenseConfig.Ball.Radius
	local rawBefore = view.State.Position
	BallSimulation.step(view.State, deltaSeconds, view.Polygon, WallDefenseConfig.Ball)

	local timeConstant = if view.Offset.Magnitude > LARGE_OFFSET_STUDS
		then LARGE_OFFSET_TIME_CONSTANT_SECONDS
		else OFFSET_TIME_CONSTANT_SECONDS
	view.Offset *= math.exp(-deltaSeconds / timeConstant)
	if view.Offset.Magnitude < 0.01 then
		view.Offset = Vector2.zero
	end

	local position = getDrawnPosition(view)
	local trace = view.Trace
	if trace.CursorClock ~= nil then
		if deltaSeconds <= MAX_CATCH_UP_SECONDS then
			trace.CursorClock += deltaSeconds
		else
			trace.CursorClock = nil
			trace.Comparison = nil
		end
	end
	trace.LastRenderDelta = deltaSeconds
	if trace.SettleKind ~= nil then
		local drawnMove = (position - trace.LastDrawn).Magnitude
		local rawMove = (view.State.Position - rawBefore).Magnitude
		trace.SettlePeak = math.max(trace.SettlePeak, drawnMove)
		trace.SettleExcess = math.max(trace.SettleExcess, drawnMove - rawMove)
		if os.clock() >= trace.SettleUntil then
			local origin = trace.SettleOrigin
			if StrikeTrace.isEnabled() then
				StrikeTrace.log(
					"C",
					"settle",
					"after",
					trace.SettleKind,
					"player",
					if origin then origin.UserId else nil,
					"request",
					if origin then origin.RequestId else nil,
					"viewer",
					player.UserId,
					"peakFrameMove",
					trace.SettlePeak,
					"peakExcessMove",
					trace.SettleExcess
				)
			end
			trace.SettleKind = nil
			trace.SettleOrigin = nil
		end
	end
	trace.LastDrawn = position

	-- A stopped ball is waiting to relaunch after a miss
	local isMissed = view.State.Velocity == Vector2.zero
	local pulse = math.max(view.PulseUntil - os.clock(), 0) / PULSE_SECONDS

	local ball = view.Ball
	ball.CFrame = view.Frame * CFrame.new(position.X, view.FloorTop + WallDefenseConfig.Ball.Height, position.Y)
	ball.Size = Vector3.one * radius * 2 * (1 + PULSE_GROWTH * pulse)
	ball.Color = if isMissed then MISSED_COLOR else BALL_COLOR
	ball.Transparency = if isMissed then MISSED_TRANSPARENCY else 0

	local playerPosition, playerCourtPosition = getPlayerCourtPosition(view)
	if playerPosition == nil or playerCourtPosition == nil then
		view.Range:Update(nil, nil, false)
		return
	end

	local toBall = position - playerPosition
	local isInRange = not isMissed and toBall.Magnitude <= WallDefenseConfig.Strike.Radius
	local arrowDirection = if isMissed or toBall.Magnitude < MIN_ARROW_DISTANCE_STUDS then nil else toBall.Unit
	view.Range:Update(
		view.Frame * CFrame.new(playerCourtPosition.X, view.FloorTop, playerCourtPosition.Z),
		arrowDirection,
		isInRange
	)
end

local function destroyView()
	local view = currentView
	if view ~= nil then
		currentView = nil
		view.Trove:Destroy()
		CameraShake.clear()
	end
end

local function createView(sync: CourtBallMessage.Sync)
	-- Only ever one view, so repeated Courts leave no second ball or connection
	destroyView()

	local trove = Trove.new()
	local folder = trove:Add(Instance.new("Folder"))
	folder.Name = "CourtVisuals"

	local ball = createBallPart()
	ball.Parent = folder
	local view: View = {
		Trove = trove,
		Frame = sync.Frame,
		FloorTop = sync.FloorTop,
		Polygon = sync.Polygon,
		Aim = sync.Aim,
		State = { Position = sync.Position, Velocity = sync.Velocity },
		Offset = Vector2.zero,
		PendingPredictions = 0,
		LastPredictedAt = 0,
		Ball = ball,
		Range = StrikeRangeIndicator.new(folder, WallDefenseConfig.Strike.Radius),
		Feedback = if sync.Model then trove:Add(CourtFeedback.new(folder, sync.Model, sync)) else nil,
		PulseUntil = 0,
		Trace = {
			GeometryVersion = if sync.TraceStamp then sync.TraceStamp.GeometryVersion else nil,
			LastRenderDelta = 0,
			LastDrawn = sync.Position,
			SettleUntil = 0,
			SettlePeak = 0,
			SettleExcess = 0,
		},
	}
	setCourse(view, sync.Position, sync.Velocity, sync.Time, false, MAX_BLENDED_OFFSET_STUDS, sync.TraceStamp)

	trove:Connect(RunService.RenderStepped, function(deltaSeconds: number)
		renderStep(view, deltaSeconds)
	end)
	folder.Parent = workspace
	currentView = view

	-- A Court created in the same moment as its Sync can arrive before its model
	-- has replicated, which reaches the client as nil. Ask again until it has.
	if sync.Model == nil then
		trove:Add(task.delay(MODEL_RETRY_SECONDS, function()
			local remote = requestCourtSync
			if currentView == view and remote ~= nil then
				remote:FireServer()
			end
		end))
	end
end

local function onCourtBallMessage(message: CourtBallMessage.Message)
	if (message.Kind == "Sync" or message.Kind == "Stop") and StrikeTrace.isEnabled() then
		StrikeTrace.log(
			"C",
			"timing",
			"kind",
			message.Kind,
			"viewer",
			player.UserId,
			"stateTime",
			message.StateTime,
			"sent",
			message.SentTime
		)
	end
	if message.Kind == "Sync" then
		if isInCourt() then
			createView(message :: CourtBallMessage.Sync)
		end
		return
	end

	-- Messages sent before the Sync describe a picture the client has not got
	local view = currentView
	if view == nil then
		local origin = message.Origin
		if origin ~= nil and StrikeTrace.isEnabled() then
			StrikeTrace.log(
				"C",
				"message",
				"kind",
				message.Kind,
				"player",
				origin.UserId,
				"request",
				origin.RequestId,
				"viewer",
				player.UserId,
				"received",
				workspace:GetServerTimeNow(),
				"ignored",
				"NoView"
			)
		end
		return
	end

	local event = message :: CourtBallMessage.Event

	-- A strike the server dropped without an answer must not hold back
	-- corrections forever
	if view.PendingPredictions > 0 and os.clock() - view.LastPredictedAt > PREDICTION_TIMEOUT_SECONDS then
		view.PendingPredictions = 0
	end

	-- Not a change of course: the ball only meets a different rule at that Wall from
	-- now on, whichever course it is on
	if event.Kind == "WallBroken" then
		local side = event.Side
		local panel = event.Panel
		if side ~= nil and panel ~= nil then
			BallSimulation.setPanelBehavior(view.Polygon, side, panel, "Miss")
			local trace = view.Trace
			if trace.GeometryVersion ~= nil then
				trace.GeometryVersion += 1
			end
			if view.Feedback ~= nil then
				view.Feedback:SetPanelBroken(side, panel)
			end
		end
		return
	end

	-- The ball is over, so unlike a Miss it is applied even with a predicted strike
	-- unanswered: the server will refuse that strike, and the ball must not fly on
	-- until its answer arrives
	if event.Kind == "Stop" then
		view.PendingPredictions = 0
		view.PulseUntil = 0
		view.Trace.Comparison = nil
		setCourse(view, event.Position, Vector2.zero, event.Time, false, math.huge, event.TraceStamp)
		return
	end

	--[[
		While a predicted strike is unanswered, a Bounce, WallHit or Miss comes from the
		course the strike replaced: the server sends its Strike before any event
		of the new course, on the same remote. That Strike already includes them,
		so applying one would only undo the prediction until it arrives. A Miss
		the strike came too late to save is answered by a Correct that slides the
		ball there instead.
	]]
	local isStaleEvent = event.Kind == "Bounce" or event.Kind == "WallHit" or event.Kind == "Miss"
	if isStaleEvent and view.PendingPredictions > 0 then
		if StrikeTrace.isEnabled() then
			StrikeTrace.log(
				"C",
				"message",
				"kind",
				event.Kind,
				"viewer",
				player.UserId,
				"sent",
				event.SentTime,
				"stateTime",
				event.StateTime,
				"received",
				workspace:GetServerTimeNow(),
				"ignored",
				"PendingStrike"
			)
		end
		return
	end

	-- A launch moves the ball to a new place, so it is the one course change that is never blended
	local isBlended = event.Kind ~= "Launch" and event.Kind ~= "Miss"
	-- A refusal, or a strike the client judged out of range and the server
	-- accepted, can leave the ball far from where this client drew it, and a
	-- slide over a few frames reads better than a teleport
	local isStrikeAnswer = event.Kind == "Correct" or event.Kind == "Strike"
	local maxBlendedStuds = if isStrikeAnswer then math.huge else MAX_BLENDED_OFFSET_STUDS
	local isTraced = StrikeTrace.isEnabled()
	local received = if isTraced then workspace:GetServerTimeNow() else 0
	local drawnBefore = if isTraced then getDrawnPosition(view) else Vector2.zero
	local rawError: number?, comparisonClock: number?, comparisonSkip: string?
	if isTraced and isStrikeAnswer then
		rawError, comparisonClock, comparisonSkip = equalTimeError(view, event)
	end
	local cursorBefore = view.Trace.CursorClock
	setCourse(view, event.Position, event.Velocity, event.Time, isBlended, maxBlendedStuds, event.TraceStamp)
	-- After an unpredicted input, a ricochet can still provide the actual
	-- client baseline for measuring the difference when the answer arrives.
	local comparison = view.Trace.Comparison
	if event.Kind ~= "Bounce" and event.Kind ~= "WallHit" or (comparison ~= nil and comparison.Predicted) then
		view.Trace.Comparison = nil
	end

	if event.Kind == "Strike" then
		if view.PendingPredictions > 0 then
			-- The pulse already played when this strike was predicted
			view.PendingPredictions -= 1
		else
			-- Another Player's strike, or one this client judged out of range
			view.PulseUntil = os.clock() + PULSE_SECONDS
			CameraShake.add(WallDefenseConfig.Feedback.CameraShake.BallHit)
		end
	elseif event.Kind == "WallHit" then
		-- Shown at the bounce, before the Life is committed: a late save can still cancel it
		local side = event.Side
		local panel = event.Panel
		if view.Feedback ~= nil and side ~= nil and panel ~= nil then
			view.Feedback:FlashPanel(side, panel)
		end
		CameraShake.add(WallDefenseConfig.Feedback.CameraShake.WallHit)
	elseif event.Kind == "Miss" then
		CameraShake.add(WallDefenseConfig.Feedback.CameraShake.Goal)
	elseif event.Kind == "Correct" then
		view.PendingPredictions = math.max(view.PendingPredictions - 1, 0)
		view.PulseUntil = 0
	end

	if isTraced then
		local age = received - event.Time
		local trace = view.Trace
		local origin = event.Origin
		local stamp = event.TraceStamp
		trace.LastKind = event.Kind
		trace.LastSentAt = event.Time
		trace.LastAge = age
		if event.Kind == "Strike" or event.Kind == "Correct" then
			startSettleTrace(view, event.Kind, origin)
		end
		StrikeTrace.log(
			"C",
			"message",
			"player",
			if origin then origin.UserId else nil,
			"request",
			if origin then origin.RequestId else nil,
			"viewer",
			player.UserId,
			"kind",
			event.Kind,
			"sent",
			event.SentTime,
			"stateTime",
			event.StateTime,
			"received",
			received,
			"age",
			age,
			"applied",
			true,
			"clientClock",
			cursorBefore,
			"stateClock",
			if stamp then stamp.StateClock else nil,
			"referenceClock",
			if stamp then stamp.ReferenceClock else nil,
			"referenceTime",
			if stamp then stamp.ReferenceServerTime else nil,
			"epoch",
			if stamp then stamp.Epoch else nil,
			"droppedSeconds",
			if stamp then stamp.DroppedSeconds else nil,
			"error",
			(drawnBefore - view.State.Position).Magnitude,
			"rawError",
			rawError,
			"comparisonClock",
			comparisonClock,
			"comparisonSkip",
			comparisonSkip,
			"blended",
			view.Offset ~= Vector2.zero,
			"pending",
			view.PendingPredictions
		)
	end
end

local function onInCourtChanged()
	if not isInCourt() then
		destroyView()
		return
	end

	local remote = requestCourtSync
	if remote ~= nil then
		remote:FireServer()
	end
end

local function onStrikeSent(aim: Vector3, clickTime: number, requestId: number?)
	local view = currentView
	if view == nil then
		if StrikeTrace.isEnabled() then
			StrikeTrace.log(
				"C",
				"strike",
				"player",
				player.UserId,
				"request",
				requestId,
				"click",
				clickTime,
				"predict",
				"NoView"
			)
		end
		return
	end

	view.Range:Flash()
	if StrikeTrace.isEnabled() then
		traceStrike(view, aim, clickTime, requestId)
	else
		predictStrike(view, aim)
	end
end

local function setUpAsync()
	local remotes = ReplicatedStorage.Shared:WaitForChild("Remotes")
	local courtBall = remotes:WaitForChild("CourtBall") :: RemoteEvent
	requestCourtSync = remotes:WaitForChild("RequestCourtSync") :: RemoteEvent

	-- Listening before asking, so the answer cannot arrive unheard
	courtBall.OnClientEvent:Connect(onCourtBallMessage)
	player:GetAttributeChangedSignal(PlayerAttributes.InCourt):Connect(onInCourtChanged)
	if isInCourt() then
		onInCourtChanged()
	end
end

function Module.init() end

function Module.start()
	CourtInputController.StrikeSent:Connect(onStrikeSent)

	task.spawn(setUpAsync)
end

return Module
