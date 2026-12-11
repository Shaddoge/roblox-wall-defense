--!strict

--[[
	Draws the Player's Court ball. The server owns the ball (see Court) and
	sends only changes of its course (see CourtBallService). Between those
	messages this moves a local, non-colliding ball by the same BallSimulation
	rule. Each course starts at the server time of its state. Input and render
	advance the course to their target times.

	A strike is predicted: when the Player swings with the ball in range, the
	local ball is redirected at once, by the rule the server will apply, so the
	hit does not wait a round trip. The server judges the strike as of the
	click (see Court:TryStrike), so its answer matches the prediction closely,
	and what differs is blended in over a moment instead of jumping. When the
	server refuses a strike it sends the ball's real state and the ball goes back.

	Strikes are sent and predicted only once a Sync names the Court and the
	Ball's generation. A new generation (a launch, a Stop, a clock reset)
	drops the Strikes sent for the old one, and their late answers are ignored,
	so they never disturb the current Ball or the Strikes made on it.

	While the Player is in a Court it also shows the strike range and an arrow
	to the ball (see StrikeRangeIndicator).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.trove)

local BallSimulation = require(ReplicatedStorage.Shared.BallSimulation)
local BallSpeedTiers = require(ReplicatedStorage.Shared.BallSpeedTiers)
local CourtAttributes = require(ReplicatedStorage.Shared.CourtAttributes)
local CourtBallMessage = require(ReplicatedStorage.Shared.CourtBallMessage)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local StrikeAim = require(ReplicatedStorage.Shared.StrikeAim)
local StrikeTrace = require(ReplicatedStorage.Shared.StrikeTrace)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CameraShake = require(script.Parent.CameraShake)
local CourtFeedback = require(script.Parent.CourtFeedback)
local CourtInputController = require(script.Parent.CourtInputController)
local StrikeRangeIndicator = require(script.Parent.StrikeRangeIndicator)

-- A sent swing, kept so it can be played again on a course that replaced the
-- one it was predicted on
type PendingStrike = {
	Predicted: boolean,
	ExpiresAt: number,
	ClickTime: number,
	Aim: Vector3,
	-- Nil without a living character
	PlayerPosition: Vector2?,
	-- Sent naming this Player's capture, so the server judges it only as a
	-- release, never as a Normal Strike
	IsRelease: boolean,
}

-- The course this client froze at a Power Burst press, kept until the server
-- answers so a refusal can put the Ball back on it
type ProvisionalCapture = {
	RequestId: number,
	ClickTime: number,
	CourseId: number,
	Position: Vector2,
	Velocity: Vector2,
	-- os.clock time after which an unanswered freeze is let go
	ExpiresAt: number,
}

type Redirect = {
	State: BallSimulation.State,
	StartedAt: number,
	-- When it has had its intercept and hands over; nil on the first leg
	JoinAt: number?,
	-- When it hands over at the latest (os.clock), early enough that the gap
	-- is blended away before this Player can reach the server's ball
	Deadline: number,
}

type View = {
	Trove: Trove.Trove,
	CourtId: number,
	Generation: number,
	-- The first of this Player's requests sent during this generation; answers
	-- to earlier ones belong to a Ball that has been replaced
	FirstRequestId: number,
	-- The server course last applied; local predictions do not change it
	CourseId: number,
	Capture: CourtBallMessage.Capture?,
	-- This Player's capture, frozen here before the server confirmed it; kept
	-- apart from Capture, which only the server sets
	Provisional: ProvisionalCapture?,
	CaptureBoundaryCourseId: number,
	-- Of Polygon, as the server numbered its Panel changes
	GeometryVersion: number,
	-- Carries the Speed Tier attribute; nil when it had not replicated
	Model: Model?,
	Frame: CFrame,
	FloorTop: number,
	Polygon: BallSimulation.Polygon,
	-- How this Player's strikes are limited, as the server sent it
	Aim: StrikeAim.AimRule?,
	-- The course the ball is on; what is drawn is this plus Offset
	State: BallSimulation.State,
	-- Estimated server time represented by State, and the last target requested.
	CursorTime: number,
	LastTargetTime: number,
	-- A correction being blended in: where the ball was drawn minus where the
	-- new course puts it, shrinking to zero
	Offset: Vector2,
	-- After another Player's strike: a ball sent the new way from where this
	-- client drew it, drawn in place of State plus Offset while it is pulled
	-- onto State (see updateRedirect)
	Redirect: Redirect?,
	-- Sent inputs, including swings that left the Ball on its course.
	Pending: { [number]: PendingStrike? },
	ActivePredictionId: number?,
	-- The server course the active prediction replaced
	PredictedFromCourseId: number?,
	LastAnswerId: { [number]: number? },
	-- Server-to-client ages of the latest applied events, newest last
	RecentAges: { number },
	RetrySyncAt: number?,
	Ball: Part,
	Trail: Trail,
	Range: StrikeRangeIndicator.StrikeRangeIndicator,
	-- Nil when the Court's model had not replicated, so Lives and hit flashes
	-- are missing but the ball is not
	Feedback: CourtFeedback.CourtFeedback?,
	-- os.clock time until which the strike pulse lasts
	PulseUntil: number,
	-- Kept for StrikeTrace only
	Trace: {
		Stamp: StrikeTrace.StateStamp?,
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
		SettleOrigin: CourtBallMessage.Origin?,
		SettleUntil: number,
		SettlePeak: number,
		SettleExcess: number,
		-- The largest one-frame move beyond the course's speed times the frame
		SettleSpeedExcess: number,
	},
}

local BALL_COLOR = Color3.fromRGB(255, 240, 160)
local MISSED_COLOR = Color3.fromRGB(255, 90, 90)
local MISSED_TRANSPARENCY = 0.5
local PULSE_SECONDS = 0.2
-- Extra size at the start of the pulse, as a share of the ball's size
local PULSE_GROWTH = 0.4
-- Maximum moving-ball catch-up per new target. Later frames drain any backlog.
local MAX_CATCH_UP_SECONDS = 0.5
-- A correction decays by a factor of e every this many seconds
local OFFSET_TIME_CONSTANT_SECONDS = 0.07
-- A large correction (a strike answered the other way than predicted) decays
-- slower, or its first frames cover several studs and still read as a jump
local LARGE_OFFSET_STUDS = 4
local LARGE_OFFSET_TIME_CONSTANT_SECONDS = 0.15
-- A correction this large is a real disagreement, shown as it is instead of slid
local MAX_BLENDED_OFFSET_STUDS = 8
-- Within this the client predicts a hit; the server allows more (see Court:TryStrike)
local CLIENT_REACH_STUDS = WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ClientToleranceStuds
-- How the drawn ball joins the server's course after another Player's strike.
-- It first flies straight the way the strike sent it, only faster or slower
-- along that line to make up the time gap, so its path is never bent. A
-- sideways gap is closed by one change of heading, at the ball's first bounce
-- or after the first leg, aimed at where the server's ball will be one
-- intercept later. A ricochet already is a change of heading, so it hides it.
-- It is aimed only once: re-aiming at every bounce keeps it from ever joining.
local REDIRECT_FIRST_LEG_SECONDS = 0.35
local REDIRECT_INTERCEPT_SECONDS = 0.4
-- A drawn ball off the server's course can be struck where the server has no
-- ball, so the Redirect hands over this long before the server's ball comes
-- within reach, and the blend closes the rest. About two large-offset time
-- constants, so a typical gap is down to a couple of studs by then.
local REDIRECT_BLEND_LEAD_SECONDS = 0.35
-- Added to the reach for the Player's own movement and the lookahead's sampling
local REDIRECT_REACH_MARGIN_STUDS = 2
local REDIRECT_LOOKAHEAD_STEP_SECONDS = 1 / 60
-- An intercept shorter than this would have to fly faster than the ball can
local REDIRECT_MIN_INTERCEPT_SECONDS = 0.1
-- Time to close a gap along the line of flight, so speed follows the gap
local REDIRECT_CATCH_UP_SECONDS = 0.4
-- Of the server ball's speed. Outside these the ball stops reading as the same ball.
local REDIRECT_MIN_SPEED_SHARE = 0.6
local REDIRECT_MAX_SPEED_SHARE = 2
-- After this the remaining gap is blended like any other correction
local REDIRECT_MAX_SECONDS = 1.5
-- A strike that sends the ball back the way it came leaves a gap of about both
-- speeds times the delay; one larger than this is slid as before
local REDIRECT_MAX_GAP_STUDS = 40
-- Closer than this the arrow's direction is meaningless
local MIN_ARROW_DISTANCE_STUDS = 0.5
-- How long StrikeTrace watches the drawn ball settle after a Strike or Correct
local TRACE_SETTLE_SECONDS = 0.5
-- Longer than any answer to a strike takes; the server sends none for a
-- request it drops as malformed or from a dead Player
local PREDICTION_TIMEOUT_SECONDS = 1
-- How many recent message ages the release deadline guard takes the largest of,
-- so one quick message after a slow one does not hide the jitter
local RECENT_AGE_COUNT = 8
-- Longer than the server's cooldown between a client's Sync requests
local MODEL_RETRY_SECONDS = 0.6

-- Long enough to read the path the ball just took, short enough not to clutter
local TRAIL_LIFETIME_SECONDS = 0.4
local TRAIL_START_TRANSPARENCY = 0.15
-- Cleared, not drawn, when the drawn ball moves farther than this in one frame
-- (a launch, or a correction shown as it is), or it would streak across the Court
local TRAIL_BREAK_STUDS = 8

local Module = {}

local player = Players.LocalPlayer
local currentView: View? = nil
local requestCourtSync: RemoteEvent? = nil
local lastSentRequestId = 0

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

-- Fades behind the ball so a change of direction, such as an opponent's strike,
-- shows as a bend in the path as soon as the ball is drawn turning
local function createTrail(ball: Part): Trail
	local height = WallDefenseConfig.Ball.Radius * 0.8
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, height, 0)
	top.Parent = ball
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -height, 0)
	bottom.Parent = ball

	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.FaceCamera = true
	trail.Lifetime = TRAIL_LIFETIME_SECONDS
	trail.LightEmission = 1
	trail.Color = ColorSequence.new(BALL_COLOR)
	trail.Transparency = NumberSequence.new(TRAIL_START_TRANSPARENCY, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = ball
	return trail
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
local function getDrawnBase(view: View): Vector2
	local redirect = view.Redirect
	return if redirect then redirect.State.Position else view.State.Position + view.Offset
end

local function getDrawnPosition(view: View): Vector2
	local radius = WallDefenseConfig.Ball.Radius
	local position = getDrawnBase(view)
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

-- Repeated callbacks for one instant share one catch-up budget.
local function advanceTo(view: View, targetTime: number)
	if targetTime <= view.LastTargetTime then
		return
	end
	view.LastTargetTime = targetTime
	local nextTime = targetTime
	if view.State.Velocity ~= Vector2.zero then
		nextTime = math.min(targetTime, view.CursorTime + MAX_CATCH_UP_SECONDS)
		BallSimulation.step(view.State, nextTime - view.CursorTime, view.Polygon, WallDefenseConfig.Ball)
	end
	view.CursorTime = nextTime
end

-- Convert the production cursor into Court seconds for diagnostic comparisons.
local function getCursorClock(view: View): number?
	local stamp = view.Trace.Stamp
	return if stamp then stamp.ReferenceClock + (view.CursorTime - stamp.ReferenceServerTime) else nil
end

local function setCourse(
	view: View,
	position: Vector2,
	velocity: Vector2,
	stateTime: number,
	targetTime: number,
	isBlended: boolean,
	maxBlendedStuds: number,
	stamp: StrikeTrace.StateStamp?
)
	local drawn = getDrawnBase(view)

	view.State = { Position = position, Velocity = velocity }
	view.CursorTime = stateTime
	view.LastTargetTime = stateTime
	advanceTo(view, targetTime)

	-- A redirected ball keeps flying and joins the new course on its own
	if not isBlended then
		view.Redirect = nil
	end
	local offset = drawn - view.State.Position
	view.Offset = if isBlended
			and view.Redirect == nil
			and offset.Magnitude <= maxBlendedStuds
		then offset
		else Vector2.zero

	local trace = view.Trace
	trace.Stamp = stamp
	if stamp == nil then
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
	local cursor = getCursorClock(view)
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

-- Sends the state along the Player's aim as the server's strike, or its Power
-- release, would
local function redirectState(
	view: View,
	state: BallSimulation.State,
	aim: Vector3,
	kind: "Strike" | "PowerStrike"
): boolean
	local courtAim = view.Frame:VectorToObjectSpace(aim)
	-- The same resolution, speed and limit as the server's strike
	local direction = StrikeAim.resolve(Vector2.new(courtAim.X, courtAim.Z), view.Aim)
	local model = view.Model
	local tier = if model then model:GetAttribute(CourtAttributes.SpeedTier) else nil
	local speeds = BallSpeedTiers.speeds(
		WallDefenseConfig.Ball,
		WallDefenseConfig.SpeedTiers,
		if typeof(tier) == "number" then tier else 0
	)
	local speed = if kind == "PowerStrike" then speeds.PowerStrike else speeds.Strike
	return direction ~= nil and BallSimulation.redirect(state, direction, speed, speeds.Max)
end

local function hasPredictedRelease(view: View): boolean
	for _, entry in view.Pending do
		if entry.IsRelease and entry.Predicted then
			return true
		end
	end
	return false
end

-- The largest recent server-to-client age: a conservative guess at how long a
-- request takes to reach the server
local function getEstimatedOneWay(view: View): number
	local largest = 0
	for _, age in view.RecentAges do
		largest = math.max(largest, age)
	end
	return largest
end

--[[
	Launches the Ball this Player holds as the server's release will, from the
	held position at the click. A press so close to the hold's deadline that
	it may arrive after it is sent unpredicted instead, since expiry wins at
	the server's receipt.
]]
local function predictRelease(view: View, capture: CourtBallMessage.Capture, aim: Vector3, clickTime: number): string
	if hasPredictedRelease(view) then
		return "ReleasePending"
	end
	if view.CursorTime ~= clickTime then
		return "OutsideCursorTime"
	end
	if clickTime + getEstimatedOneWay(view) >= capture.ExpiresAt then
		return "NearExpiry"
	end
	local playerPosition = getPlayerCourtPosition(view)
	if playerPosition == nil then
		return "NoRoot"
	end
	if
		(getDrawnPosition(view) - playerPosition).Magnitude > CLIENT_REACH_STUDS
		or (view.State.Position - playerPosition).Magnitude > CLIENT_REACH_STUDS
	then
		return "OutOfRange"
	end
	local released = { Position = view.State.Position, Velocity = Vector2.zero }
	if not redirectState(view, released, aim, "PowerStrike") then
		return "InvalidAim"
	end

	view.Capture = nil
	view.State = released
	view.Offset = Vector2.zero
	view.Redirect = nil
	view.PulseUntil = os.clock() + PULSE_SECONDS
	CameraShake.add(WallDefenseConfig.Feedback.CameraShake.BallHit)
	return "Predicted"
end

--[[
	Moves the ball as the server will when it accepts this strike. Returns why
	it did or did not, which only StrikeTrace reads.
]]
local function predictStrike(view: View, aim: Vector3, clickTime: number): string
	local capture = view.Capture
	if capture ~= nil then
		return if capture.OwnerUserId == player.UserId
			then predictRelease(view, capture, aim, clickTime)
			else "BallHeld"
	end
	-- The server has not yet accepted the course a predicted release started
	if hasPredictedRelease(view) then
		return "ReleasePending"
	end
	if view.CursorTime ~= clickTime then
		return "OutsideCursorTime"
	end
	if view.State.Velocity == Vector2.zero then
		return "Stopped"
	end

	local playerPosition = getPlayerCourtPosition(view)
	if playerPosition == nil then
		return "NoRoot"
	end

	-- Out of range the swing leaves the ball alone. The server tests its own
	-- historical ball and character positions.
	if (getDrawnPosition(view) - playerPosition).Magnitude > CLIENT_REACH_STUDS then
		return "OutOfRange"
	end
	-- The server's ball is State, not the drawn ball, which a Redirect or a
	-- blend can leave studs away; a hit only the drawn ball allows is refused
	if (view.State.Position - playerPosition).Magnitude > CLIENT_REACH_STUDS then
		return "CourseOutOfRange"
	end

	if not redirectState(view, view.State, aim, "Strike") then
		return "InvalidAim"
	end
	-- The Player hit the ball they saw, so that one turns
	local redirect = view.Redirect
	if redirect ~= nil then
		redirect.State.Velocity = view.State.Velocity
	end
	view.PulseUntil = os.clock() + PULSE_SECONDS
	CameraShake.add(WallDefenseConfig.Feedback.CameraShake.BallHit)
	return "Predicted"
end

local function startSettleTrace(view: View, kind: string, origin: CourtBallMessage.Origin?)
	view.Trace.SettleKind = kind
	view.Trace.SettleOrigin = origin
	view.Trace.SettleUntil = os.clock() + TRACE_SETTLE_SECONDS
	view.Trace.SettlePeak = 0
	view.Trace.SettleExcess = 0
	view.Trace.SettleSpeedExcess = 0
end

local function pendingPredictionCount(view: View): number
	local pendingBefore = 0
	for _, entry in view.Pending do
		if entry.Predicted then
			pendingBefore += 1
		end
	end
	return pendingBefore
end

-- Logs the positions sampled before this input redirects the Ball.
local function traceStrike(view: View, aim: Vector3, clickTime: number, requestId: number): string
	local raw = view.State.Position
	local drawnBase = getDrawnBase(view)
	local drawn = getDrawnPosition(view)
	local redirect = view.Redirect
	local playerPosition = getPlayerCourtPosition(view)
	local pendingBefore = pendingPredictionCount(view)
	local trace = view.Trace
	local cursorClock = getCursorClock(view)
	-- Read first: a predicted release lets go of the capture
	local action = if view.Capture ~= nil and view.Capture.OwnerUserId == player.UserId then "Release" else "Strike"
	local reason = predictStrike(view, aim, clickTime)
	trace.Comparison = if pendingBefore == 0
			and cursorClock ~= nil
			and view.CursorTime == clickTime
		then { RequestId = requestId, Predicted = reason == "Predicted", Stamp = trace.Stamp }
		else nil
	if reason == "Predicted" then
		startSettleTrace(
			view,
			if action == "Release" then "PredictedRelease" else "Predicted",
			{ UserId = player.UserId, RequestId = requestId }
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
		"action",
		action,
		"burstPending",
		CourtInputController.hasPendingBurst(),
		"root",
		playerPosition,
		"raw",
		raw,
		"sampleClock",
		cursorClock,
		"cursorTime",
		view.CursorTime,
		"drawn",
		drawn,
		"offset",
		view.Offset.Magnitude,
		"wallClamp",
		(drawnBase - drawn).Magnitude,
		-- How far behind or beside the course another Player's strike left the drawn ball
		"redirectGap",
		if redirect then (redirect.State.Position - raw).Magnitude else nil,
		"redirectAge",
		if redirect then os.clock() - redirect.StartedAt else nil,
		"rawDist",
		if playerPosition then (raw - playerPosition).Magnitude else nil,
		"drawnDist",
		if playerPosition then (drawn - playerPosition).Magnitude else nil,
		"reach",
		CLIENT_REACH_STUDS,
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
	return reason
end

--[[
	Plays this Player's unanswered swings again, oldest first, on a course the
	server has just announced, so the ball keeps the hits it was predicted to
	have. A swing clicked before the course began cannot be placed on it (the
	server refuses it as Stale), and one that no longer reaches the ball or
	finds it stopped stays unpredicted. Returns the ball where the last swing
	left it with its server time, the last swing that redirects it, and
	whether a swing newly predicted.
]]
local function replayPending(
	view: View,
	position: Vector2,
	velocity: Vector2,
	stateTime: number,
	courseId: number
): (Vector2, Vector2, number, number?, boolean)
	local state = { Position = position, Velocity = velocity }
	local time = stateTime
	local ids = {}
	for id in view.Pending do
		table.insert(ids, id)
	end
	table.sort(ids)

	local lastPredicted: number? = nil
	local isNewlyPredicted = false
	for _, id in ids do
		local entry = view.Pending[id]
		if entry == nil then
			continue
		end

		local reason = "Predicted"
		if entry.IsRelease then
			reason = "Release"
		elseif entry.ClickTime < time then
			reason = "BeforeCourse"
		else
			if state.Velocity ~= Vector2.zero then
				BallSimulation.step(state, entry.ClickTime - time, view.Polygon, WallDefenseConfig.Ball)
			end
			time = entry.ClickTime
			local playerPosition = entry.PlayerPosition
			if state.Velocity == Vector2.zero then
				reason = "Stopped"
			elseif playerPosition == nil then
				reason = "NoRoot"
			elseif (state.Position - playerPosition).Magnitude > CLIENT_REACH_STUDS then
				reason = "OutOfRange"
			elseif not redirectState(view, state, entry.Aim, "Strike") then
				reason = "InvalidAim"
			end
		end

		local isPredicted = reason == "Predicted"
		if isPredicted then
			lastPredicted = id
			isNewlyPredicted = isNewlyPredicted or not entry.Predicted
		end
		entry.Predicted = isPredicted
		if StrikeTrace.isEnabled() then
			StrikeTrace.log(
				"C",
				"rebuild",
				"viewer",
				player.UserId,
				"request",
				id,
				"predicted",
				isPredicted,
				"reason",
				reason,
				"course",
				courseId
			)
		end
	end
	return state.Position, state.Velocity, time, lastPredicted, isNewlyPredicted
end

local function updatePending(view: View)
	local now = os.clock()
	for id, entry in view.Pending do
		if now >= entry.ExpiresAt then
			view.Pending[id] = nil
			if view.ActivePredictionId == id then
				view.ActivePredictionId = nil
			end
			view.RetrySyncAt = view.RetrySyncAt or now
		end
	end
	local remote = requestCourtSync
	if view.RetrySyncAt and now >= view.RetrySyncAt and remote then
		view.RetrySyncAt = now + MODEL_RETRY_SECONDS
		remote:FireServer()
	end
end

-- Hands the redirected ball's remaining gap to the ordinary blend
local function dropRedirect(view: View)
	local redirect = view.Redirect
	if redirect ~= nil then
		view.Offset = redirect.State.Position - view.State.Position
		view.Redirect = nil
	end
end

--[[
	When a Redirect starting now must hand over: before the server's ball can
	come within this Player's reach, less the time the blend needs, and never
	later than REDIRECT_MAX_SECONDS. Nil when that leaves no time to fly, so
	the gap is blended at once. Assumes the Player stands still; updateRedirect
	ends it early if they walk into reach.
]]
local function getRedirectDeadline(view: View): number?
	local now = os.clock()
	local playerPosition = getPlayerCourtPosition(view)
	if playerPosition == nil then
		return now + REDIRECT_MAX_SECONDS
	end

	local reach = CLIENT_REACH_STUDS + REDIRECT_REACH_MARGIN_STUDS
	local horizon = REDIRECT_MAX_SECONDS + REDIRECT_BLEND_LEAD_SECONDS
	local ahead = { Position = view.State.Position, Velocity = view.State.Velocity }
	local elapsed = 0
	while elapsed < horizon and ahead.Velocity ~= Vector2.zero do
		if (ahead.Position - playerPosition).Magnitude <= reach then
			break
		end
		BallSimulation.step(ahead, REDIRECT_LOOKAHEAD_STEP_SECONDS, view.Polygon, WallDefenseConfig.Ball)
		elapsed += REDIRECT_LOOKAHEAD_STEP_SECONDS
	end

	local flight = math.min(elapsed - REDIRECT_BLEND_LEAD_SECONDS, REDIRECT_MAX_SECONDS)
	return if flight > 0 then now + flight else nil
end

-- Aims the redirected ball straight at where the server's ball will be one
-- intercept from now, or at its deadline if that is sooner. False if the
-- course ends before then or no time is left to fly.
local function aimRedirect(view: View, redirect: Redirect): boolean
	local now = os.clock()
	local intercept = math.min(REDIRECT_INTERCEPT_SECONDS, redirect.Deadline - now)
	if intercept < REDIRECT_MIN_INTERCEPT_SECONDS then
		return false
	end
	local ahead = { Position = view.State.Position, Velocity = view.State.Velocity }
	BallSimulation.step(ahead, intercept, view.Polygon, WallDefenseConfig.Ball)
	local toward = ahead.Position - redirect.State.Position
	if ahead.Velocity == Vector2.zero or toward.Magnitude < 0.01 then
		return false
	end

	local speed = view.State.Velocity.Magnitude
	local aimedSpeed =
		math.clamp(toward.Magnitude / intercept, REDIRECT_MIN_SPEED_SHARE * speed, REDIRECT_MAX_SPEED_SHARE * speed)
	redirect.State.Velocity = toward.Unit * aimedSpeed
	redirect.JoinAt = now + intercept
	return true
end

--[[
	Moves the redirected ball by its own simulation, so it bounces where it
	is drawn, steering it onto the server's course as described at the
	constants. Ends, handing any remaining gap to the ordinary blend, once it
	has had an intercept to join that course, at its deadline, when the
	server's ball comes within this Player's reach, or when it can no longer
	follow the course: stopped, gone through a Goal Area the course did not
	take, or bounced after its one aim.
]]
local function updateRedirect(view: View, deltaSeconds: number)
	local redirect = view.Redirect
	if redirect == nil then
		return
	end
	local state = redirect.State
	local now = os.clock()
	local isBounced = false
	for _, event in BallSimulation.step(state, deltaSeconds, view.Polygon, WallDefenseConfig.Ball) do
		isBounced = isBounced or event.Kind ~= "Miss"
	end
	local speed = view.State.Velocity.Magnitude
	local playerPosition = getPlayerCourtPosition(view)
	local isCourseInReach = playerPosition ~= nil
		and (view.State.Position - playerPosition).Magnitude <= CLIENT_REACH_STUDS + REDIRECT_REACH_MARGIN_STUDS
	if speed == 0 or state.Velocity == Vector2.zero or now >= redirect.Deadline or isCourseInReach then
		dropRedirect(view)
		return
	end

	local joinAt = redirect.JoinAt
	if joinAt ~= nil then
		if isBounced or now >= joinAt then
			dropRedirect(view)
		end
	elseif isBounced or now - redirect.StartedAt >= REDIRECT_FIRST_LEG_SECONDS then
		if not aimRedirect(view, redirect) then
			dropRedirect(view)
		end
	else
		-- Same heading, only quicker or slower by how far the server's ball is ahead
		local heading = state.Velocity.Unit
		local along = (view.State.Position - state.Position):Dot(heading)
		local share = math.clamp(
			1 + along / (speed * REDIRECT_CATCH_UP_SECONDS),
			REDIRECT_MIN_SPEED_SHARE,
			REDIRECT_MAX_SPEED_SHARE
		)
		state.Velocity = heading * speed * share
	end
end

--[[
	Sends the drawn ball on from where it is drawn, along velocity, to join
	State (see updateRedirect), instead of sliding it there. It is slid when
	the gap is too large, or when the ball comes within reach too soon to fly
	the gap closed.
]]
local function startRedirect(view: View, from: Vector2, velocity: Vector2)
	local deadline = if (view.State.Position - from).Magnitude <= REDIRECT_MAX_GAP_STUDS
		then getRedirectDeadline(view)
		else nil
	if deadline ~= nil then
		view.Redirect = {
			State = { Position = from, Velocity = velocity },
			StartedAt = os.clock(),
			Deadline = deadline,
		}
		view.Offset = Vector2.zero
	else
		dropRedirect(view)
	end
end

--[[
	Freezes the Ball at a Power Burst press where the server, which judges a
	capture at its click, will hold it. Only when both the drawn Ball and the
	course are within reach, and no Strike is unanswered, since its answer
	could replace the course the freeze stands on. Returns why it did or did
	not, which only StrikeTrace reads.
]]
local function predictCapture(view: View, clickTime: number, requestId: number): string
	if view.Capture ~= nil then
		return "BallHeld"
	end
	if view.Provisional ~= nil then
		return "CapturePending"
	end
	if view.CursorTime ~= clickTime then
		return "OutsideCursorTime"
	end
	if view.State.Velocity == Vector2.zero then
		return "Stopped"
	end
	if next(view.Pending) ~= nil then
		return "StrikePending"
	end
	local playerPosition = getPlayerCourtPosition(view)
	if playerPosition == nil then
		return "NoRoot"
	end
	if (getDrawnPosition(view) - playerPosition).Magnitude > CLIENT_REACH_STUDS then
		return "OutOfRange"
	end
	if (view.State.Position - playerPosition).Magnitude > CLIENT_REACH_STUDS then
		return "CourseOutOfRange"
	end

	view.Provisional = {
		RequestId = requestId,
		ClickTime = clickTime,
		CourseId = view.CourseId,
		Position = view.State.Position,
		Velocity = view.State.Velocity,
		ExpiresAt = os.clock() + PREDICTION_TIMEOUT_SECONDS,
	}
	-- The drawn Ball stops where it is and settles onto the held spot
	dropRedirect(view)
	view.State = { Position = view.State.Position, Velocity = Vector2.zero }
	return "Predicted"
end

local function traceProvisional(view: View, provisional: ProvisionalCapture, outcome: string, gap: number?)
	if not StrikeTrace.isEnabled() then
		return
	end
	StrikeTrace.log(
		"C",
		"provisional",
		"player",
		player.UserId,
		"request",
		provisional.RequestId,
		"outcome",
		outcome,
		"gap",
		gap,
		"held",
		workspace:GetServerTimeNow() - provisional.ClickTime,
		"frozen",
		view.State.Position
	)
end

--[[
	Lets go of a freeze the server refused without sending a course, or never
	answered: the Ball goes back on the course it was frozen on, carried to
	now, and flies from where it was frozen to join it.
]]
local function restoreProvisional(view: View, provisional: ProvisionalCapture, outcome: string)
	traceProvisional(view, provisional, outcome)
	local frozen = getDrawnBase(view)
	view.Provisional = nil
	view.State = { Position = provisional.Position, Velocity = provisional.Velocity }
	view.CursorTime = provisional.ClickTime
	view.LastTargetTime = provisional.ClickTime
	advanceTo(view, workspace:GetServerTimeNow())
	-- Slid from the frozen spot when the gap is too large to fly
	view.Offset = frozen - view.State.Position
	startRedirect(view, frozen, view.State.Velocity)
end

local function renderStep(view: View, deltaSeconds: number)
	updatePending(view)
	local provisional = view.Provisional
	if provisional ~= nil and os.clock() >= provisional.ExpiresAt then
		restoreProvisional(view, provisional, "Timeout")
		view.RetrySyncAt = view.RetrySyncAt or os.clock()
	end
	local radius = WallDefenseConfig.Ball.Radius
	local rawBefore = view.State.Position
	advanceTo(view, workspace:GetServerTimeNow())
	updateRedirect(view, deltaSeconds)

	local timeConstant = if view.Offset.Magnitude > LARGE_OFFSET_STUDS
		then LARGE_OFFSET_TIME_CONSTANT_SECONDS
		else OFFSET_TIME_CONSTANT_SECONDS
	view.Offset *= math.exp(-deltaSeconds / timeConstant)
	if view.Offset.Magnitude < 0.01 then
		view.Offset = Vector2.zero
	end

	local position = getDrawnPosition(view)
	local trace = view.Trace
	if (position - trace.LastDrawn).Magnitude > TRAIL_BREAK_STUDS then
		view.Trail:Clear()
	end
	trace.LastRenderDelta = deltaSeconds
	if trace.SettleKind ~= nil then
		local drawnMove = (position - trace.LastDrawn).Magnitude
		local rawMove = (view.State.Position - rawBefore).Magnitude
		trace.SettlePeak = math.max(trace.SettlePeak, drawnMove)
		trace.SettleExcess = math.max(trace.SettleExcess, drawnMove - rawMove)
		-- Unlike the raw move, unaffected by a message that advanced State
		-- between frames
		trace.SettleSpeedExcess =
			math.max(trace.SettleSpeedExcess, drawnMove - view.State.Velocity.Magnitude * deltaSeconds)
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
					trace.SettleExcess,
					"peakSpeedExcess",
					trace.SettleSpeedExcess
				)
			end
			trace.SettleKind = nil
			trace.SettleOrigin = nil
		end
	end
	trace.LastDrawn = position

	-- A provisional freeze is stopped but not missed, and not yet drawn as held
	local isStopped = view.Capture ~= nil or view.Provisional ~= nil
	local isMissed = view.State.Velocity == Vector2.zero and not isStopped
	local pulse = math.max(view.PulseUntil - os.clock(), 0) / PULSE_SECONDS

	local ball = view.Ball
	ball.CFrame = view.Frame * CFrame.new(position.X, view.FloorTop + WallDefenseConfig.Ball.Height, position.Y)
	ball.Size = Vector3.one * radius * 2 * (1 + PULSE_GROWTH * pulse)
	ball.Color = if view.Capture then Color3.fromRGB(255, 210, 70) elseif isMissed then MISSED_COLOR else BALL_COLOR
	ball.Transparency = if isMissed then MISSED_TRANSPARENCY else 0
	view.Trail.Enabled = not isMissed and not isStopped
	CourtInputController.setPowerBurstState(view.Capture, ball, view.State.Velocity ~= Vector2.zero)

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
		CourtInputController.setStrikeContext(nil)
	end
end

-- Strikes sent for the previous generation can only be refused, so they stop
-- holding back the new Ball's events.
local function enterGeneration(view: View, generation: number, courseId: number)
	view.Capture = nil
	view.Provisional = nil
	view.CaptureBoundaryCourseId = 0
	view.Generation = generation
	view.CourseId = courseId
	view.FirstRequestId = lastSentRequestId + 1
	table.clear(view.Pending)
	view.ActivePredictionId = nil
	CourtInputController.setStrikeContext({ CourtId = view.CourtId, Generation = generation, CourseId = courseId })
end

local function setServerCourse(view: View, courseId: number)
	view.CourseId = courseId
	CourtInputController.setStrikeContext({
		CourtId = view.CourtId,
		Generation = view.Generation,
		CourseId = courseId,
		CaptureId = if view.Capture and view.Capture.OwnerUserId == player.UserId then view.Capture.Id else nil,
	})
end

local function createView(sync: CourtBallMessage.Sync)
	-- A repeated Sync of the same Ball, such as a model retry, keeps answering
	-- the requests already sent for it
	local previous = currentView
	local firstRequestId = if previous
			and previous.CourtId == sync.CourtId
			and previous.Generation == sync.Generation
		then previous.FirstRequestId
		else lastSentRequestId + 1

	-- Only ever one view, so repeated Courts leave no second ball or connection
	destroyView()

	local trove = Trove.new()
	local folder = trove:Add(Instance.new("Folder"))
	folder.Name = "CourtVisuals"

	local ball = createBallPart()
	local trail = createTrail(ball)
	ball.Parent = folder
	local view: View = {
		Trove = trove,
		CourtId = sync.CourtId,
		Generation = sync.Generation,
		FirstRequestId = firstRequestId,
		CourseId = sync.CourseId,
		Capture = sync.Capture,
		CaptureBoundaryCourseId = sync.CourseId,
		GeometryVersion = sync.GeometryVersion,
		Model = sync.Model,
		Frame = sync.Frame,
		FloorTop = sync.FloorTop,
		Polygon = sync.Polygon,
		Aim = sync.Aim,
		State = { Position = sync.Position, Velocity = sync.Velocity },
		CursorTime = sync.StateTime,
		LastTargetTime = sync.StateTime,
		Offset = Vector2.zero,
		Pending = {},
		LastAnswerId = {},
		RecentAges = {},
		Ball = ball,
		Trail = trail,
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
			SettleSpeedExcess = 0,
		},
	}
	setCourse(
		view,
		sync.Position,
		sync.Velocity,
		sync.StateTime,
		workspace:GetServerTimeNow(),
		false,
		MAX_BLENDED_OFFSET_STUDS,
		sync.TraceStamp
	)

	trove:Connect(RunService.RenderStepped, function(deltaSeconds: number)
		renderStep(view, deltaSeconds)
	end)
	folder.Parent = workspace
	currentView = view
	CourtInputController.setStrikeContext({
		CourtId = sync.CourtId,
		Generation = sync.Generation,
		CourseId = sync.CourseId,
		CaptureId = if sync.Capture and sync.Capture.OwnerUserId == player.UserId then sync.Capture.Id else nil,
	})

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

-- For StrikeTrace: how many Panels the client will treat as open Goal Areas
local function countMissPanels(polygon: BallSimulation.Polygon): number
	local count = 0
	for _, segment in polygon do
		for _, panel in segment.Panels do
			if panel.Behavior == "Miss" then
				count += 1
			end
		end
	end
	return count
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
			message.SentTime,
			"course",
			message.CourseId,
			"geometry",
			message.GeometryVersion,
			"missPanels",
			if message.Kind == "Sync" then countMissPanels(message.Polygon) else nil
		)
	end
	if message.Kind == "Sync" then
		local previous = currentView
		if
			previous
			and message.CourtId == previous.CourtId
			and (
				message.Generation < previous.Generation
				or (message.Generation == previous.Generation and message.CourseId < previous.CourseId)
			)
		then
			return
		end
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

	local ignoredReason: string? = nil
	if message.Kind ~= "StrikeResult" then
		local event = message :: CourtBallMessage.Event
		if event.CourtId ~= view.CourtId or event.Generation < view.Generation then
			ignoredReason = "EarlierGeneration"
		elseif event.Generation > view.Generation then
			enterGeneration(view, event.Generation, event.CourseId)
		end
		if event.Kind ~= "WallBroken" and event.CourseId < view.CaptureBoundaryCourseId then
			ignoredReason = "BeforeCaptureBoundary"
		end
	end
	local origin = message.Origin
	if origin and origin.UserId == player.UserId and origin.RequestId < view.FirstRequestId then
		ignoredReason = "EarlierGenerationRequest"
	end
	if ignoredReason ~= nil then
		if StrikeTrace.isEnabled() then
			StrikeTrace.log(
				"C",
				"message",
				"kind",
				message.Kind,
				"player",
				if origin then origin.UserId else nil,
				"request",
				if origin then origin.RequestId else nil,
				"viewer",
				player.UserId,
				"reason",
				message.Reason,
				"ignored",
				ignoredReason
			)
		end
		return
	end

	local predictedHere = false
	local isPredictedReleaseHere = false
	if origin then
		if origin.UserId == player.UserId then
			local entry = view.Pending[origin.RequestId]
			predictedHere = entry ~= nil and entry.Predicted
			isPredictedReleaseHere = predictedHere and entry ~= nil and entry.IsRelease
			view.Pending[origin.RequestId] = nil
		end
		local lastId = view.LastAnswerId[origin.UserId] or 0
		if origin.RequestId <= lastId then
			return
		end
		view.LastAnswerId[origin.UserId] = origin.RequestId
	end
	local provisional = view.Provisional
	local isProvisionalAnswer = provisional ~= nil
		and origin ~= nil
		and origin.UserId == player.UserId
		and origin.RequestId == provisional.RequestId
	if message.Kind == "StrikeResult" then
		if origin and origin.UserId == player.UserId and view.ActivePredictionId == origin.RequestId then
			view.ActivePredictionId = nil
			view.RetrySyncAt = view.RetrySyncAt or os.clock()
		end
		if provisional ~= nil and isProvisionalAnswer then
			restoreProvisional(view, provisional, "Refused")
		end
		if StrikeTrace.isEnabled() then
			StrikeTrace.log("C", "result", "request", message.Origin.RequestId, "reason", message.Reason)
		end
		return
	end
	local event = message :: CourtBallMessage.Event

	-- A WallBroken brings its own change; any other jump means this client
	-- missed one and simulates the wrong walls until a Sync replaces them
	local expectedGeometry = if event.Kind == "WallBroken" then view.GeometryVersion + 1 else view.GeometryVersion
	if event.GeometryVersion > expectedGeometry then
		view.RetrySyncAt = view.RetrySyncAt or os.clock()
	end

	-- Not a change of course: the ball only meets a different rule at that Wall from
	-- now on, whichever course it is on
	if event.Kind == "WallBroken" then
		view.GeometryVersion = math.max(view.GeometryVersion, event.GeometryVersion)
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
	local stateTime = assert(event.StateTime, "Ball course requires StateTime")
	local received = workspace:GetServerTimeNow()
	local ages = view.RecentAges
	table.insert(ages, received - event.SentTime)
	if #ages > RECENT_AGE_COUNT then
		table.remove(ages, 1)
	end
	--[[
		While this client holds a provisional freeze, a Bounce, WallHit or Miss
		on the course it froze only continues that course: an accepted capture
		discards them, and a refusal brings the current course. Any other event
		ends the freeze: the answer to it, or a change of course that means the
		capture will be refused.
	]]
	local isProvisionalRefusal = false
	if provisional ~= nil then
		if
			(event.Kind == "Bounce" or event.Kind == "WallHit" or event.Kind == "Miss")
			and event.CourseId <= provisional.CourseId
		then
			if StrikeTrace.isEnabled() then
				StrikeTrace.log(
					"C",
					"message",
					"kind",
					event.Kind,
					"viewer",
					player.UserId,
					"course",
					event.CourseId,
					"received",
					received,
					"ignored",
					"ProvisionalCapture"
				)
			end
			return
		end
		view.Provisional = nil
		if event.Kind == "Capture" and isProvisionalAnswer then
			traceProvisional(view, provisional, "Confirmed", (view.State.Position - event.Position).Magnitude)
		else
			isProvisionalRefusal = isProvisionalAnswer
			traceProvisional(view, provisional, if isProvisionalAnswer then "Refused" else "Superseded")
		end
	end
	-- A release takes the Strike path: this Player's predicted one is blended
	-- like any predicted Strike, and an unpredicted one, theirs or another
	-- Player's, leaves the held spot by the Redirect instead of popping forward
	local isRelease = event.Kind == "Strike" and event.PowerStrikeTier ~= nil and event.Capture == nil
	if
		event.Kind == "Capture"
		or event.Kind == "Resume"
		or event.Capture ~= nil
		or (view.Capture ~= nil and not isRelease)
	then
		local isCaptureTraced = StrikeTrace.isEnabled()
		local drawnBefore = if isCaptureTraced then getDrawnPosition(view) else Vector2.zero
		local heldOwner = if view.Capture then view.Capture.OwnerUserId else nil
		-- A refused or expired predicted release is slid back, never snapped
		local isRollback = isPredictedReleaseHere or hasPredictedRelease(view)
		-- A capture is judged at its click, so the held spot can be a round trip
		-- of flight behind the drawn Ball: slid there, never snapped
		local isBlended = isRollback or event.Kind == "Capture"
		view.Capture = event.Capture
		view.CaptureBoundaryCourseId = math.max(view.CaptureBoundaryCourseId, event.CourseId)
		table.clear(view.Pending)
		view.ActivePredictionId = nil
		view.PredictedFromCourseId = nil
		view.Trace.Comparison = nil
		view.PulseUntil = 0
		if isBlended then
			-- A Redirect would keep flying past the held Ball
			dropRedirect(view)
		end
		setCourse(view, event.Position, event.Velocity, stateTime, received, isBlended, math.huge, event.TraceStamp)
		setServerCourse(view, event.CourseId)
		if isCaptureTraced then
			startSettleTrace(view, event.Kind, origin)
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
				"power",
				event.PowerStrikeTier ~= nil,
				"owner",
				if event.Capture then event.Capture.OwnerUserId else heldOwner,
				"course",
				event.CourseId,
				"sent",
				event.SentTime,
				"stateTime",
				stateTime,
				"received",
				received,
				"age",
				received - event.SentTime,
				"jump",
				(drawnBefore - getDrawnPosition(view)).Magnitude,
				"rollback",
				isRollback,
				"applied",
				true,
				"reason",
				event.Reason
			)
		end
		return
	end
	if event.Kind == "Stop" then
		view.Capture = nil
		table.clear(view.Pending)
		view.ActivePredictionId = nil
		view.PulseUntil = 0
		view.Trace.Comparison = nil
		setCourse(view, event.Position, Vector2.zero, stateTime, received, false, math.huge, event.TraceStamp)
		setServerCourse(view, event.CourseId)
		return
	end

	--[[
		While a predicted strike is unanswered, a Bounce, WallHit or Miss on the
		course the strike replaced only continues that course. The server's
		Strike already includes them, so applying one would undo the prediction
		until the answer arrives. A Miss the strike came too late to save is
		answered by a Correct that slides the ball there instead. An event on a
		later course, such as the Miss replayed after another Player's Strike,
		is applied.
	]]
	if isRelease then
		view.Capture = nil
		view.CaptureBoundaryCourseId = math.max(view.CaptureBoundaryCourseId, event.CourseId)
	end
	local isContinuation = event.Kind == "Bounce" or event.Kind == "WallHit" or event.Kind == "Miss"
	local predictedFrom = view.PredictedFromCourseId
	if
		isContinuation
		and view.ActivePredictionId ~= nil
		and predictedFrom ~= nil
		and event.CourseId <= predictedFrom
	then
		if StrikeTrace.isEnabled() then
			StrikeTrace.log(
				"C",
				"message",
				"kind",
				event.Kind,
				"viewer",
				player.UserId,
				"course",
				event.CourseId,
				"predictedFrom",
				predictedFrom,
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
	local drawnBefore = if isTraced then getDrawnPosition(view) else Vector2.zero
	advanceTo(view, received)
	local rawError: number?, comparisonClock: number?, comparisonSkip: string?
	if isTraced and isStrikeAnswer then
		rawError, comparisonClock, comparisonSkip = equalTimeError(view, event)
	end
	local cursorBefore = getCursorClock(view)
	-- Swings still unanswered are played again on the new course
	local position, velocity, courseTime = event.Position, event.Velocity, stateTime
	local replayedId: number?, isNewlyPredicted = nil, false
	if isStrikeAnswer and next(view.Pending) ~= nil then
		position, velocity, courseTime, replayedId, isNewlyPredicted =
			replayPending(view, position, velocity, courseTime, event.CourseId)
	end
	-- The stamp describes the server's state, which a replayed one no longer is
	local courseStamp = if courseTime == stateTime then event.TraceStamp else nil
	-- A refusal puts the ball back, which is slid, never flown
	if event.Kind == "Correct" then
		dropRedirect(view)
	end
	local drawnAtReceipt = getDrawnPosition(view)
	setCourse(view, position, velocity, courseTime, received, isBlended, maxBlendedStuds, courseStamp)
	setServerCourse(view, event.CourseId)
	-- After an unpredicted input, a ricochet can still provide the actual
	-- client baseline for measuring the difference when the answer arrives.
	local comparison = view.Trace.Comparison
	if event.Kind ~= "Bounce" and event.Kind ~= "WallHit" or (comparison ~= nil and comparison.Predicted) then
		view.Trace.Comparison = nil
	end

	view.ActivePredictionId = replayedId
	if replayedId ~= nil then
		view.PredictedFromCourseId = event.CourseId
	end
	-- Another Player's strike turns the ball where this client drew it, at
	-- once, instead of sliding it onto a course that began a latency ago. A
	-- refused freeze flies on from where it stopped the same way.
	if
		(event.Kind == "Strike" and not predictedHere or isProvisionalRefusal)
		and replayedId == nil
		and view.State.Velocity ~= Vector2.zero
	then
		startRedirect(view, drawnAtReceipt, velocity)
	end
	if event.Kind == "Strike" then
		if not predictedHere then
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
		view.PulseUntil = 0
	end
	if isNewlyPredicted then
		view.PulseUntil = os.clock() + PULSE_SECONDS
		CameraShake.add(WallDefenseConfig.Feedback.CameraShake.BallHit)
	end

	if isTraced then
		local age = received - event.SentTime
		local trace = view.Trace
		local stamp = event.TraceStamp
		trace.LastKind = event.Kind
		trace.LastSentAt = event.SentTime
		trace.LastAge = age
		if event.Kind == "Strike" or event.Kind == "Correct" then
			startSettleTrace(view, if isRelease then "PowerStrike" else event.Kind, origin)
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
			"power",
			event.PowerStrikeTier ~= nil,
			"course",
			event.CourseId,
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
			"cursorTime",
			view.CursorTime,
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
			view.Offset ~= Vector2.zero or view.Redirect ~= nil,
			"pending",
			pendingPredictionCount(view),
			"reason",
			event.Reason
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

local function onStrikeSent(aim: Vector3, clickTime: number, requestId: number)
	lastSentRequestId = requestId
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

	advanceTo(view, clickTime)
	view.Range:Flash()
	updatePending(view)
	-- Read before predicting, which lets go of the capture; the request names it
	-- exactly when this is true (see setServerCourse)
	local isRelease = view.Capture ~= nil and view.Capture.OwnerUserId == player.UserId
	local reason = if StrikeTrace.isEnabled()
		then traceStrike(view, aim, clickTime, requestId)
		else predictStrike(view, aim, clickTime)
	local predicted = reason == "Predicted"
	local playerPosition = getPlayerCourtPosition(view)
	view.Pending[requestId] = {
		Predicted = predicted,
		ExpiresAt = os.clock() + PREDICTION_TIMEOUT_SECONDS,
		ClickTime = clickTime,
		Aim = aim,
		PlayerPosition = playerPosition,
		IsRelease = isRelease,
	}
	if predicted then
		view.ActivePredictionId = requestId
		view.PredictedFromCourseId = view.CourseId
		if isRelease then
			CourtInputController.notePredictedRelease(requestId)
		end
	end
end

-- Freezes the Ball where the capture will hold it, if it can (see
-- predictCapture), and logs where it was drawn and simulated at the press
local function onBurstSent(clickTime: number, requestId: number)
	local view = currentView
	if view == nil then
		return
	end

	advanceTo(view, clickTime)
	if not StrikeTrace.isEnabled() then
		predictCapture(view, clickTime, requestId)
		return
	end
	local raw = view.State.Position
	local drawn = getDrawnPosition(view)
	local redirect = view.Redirect
	local playerPosition = getPlayerCourtPosition(view)
	local trace = view.Trace
	local reason = predictCapture(view, clickTime, requestId)
	if reason == "Predicted" then
		startSettleTrace(view, "ProvisionalCapture", { UserId = player.UserId, RequestId = requestId })
	end
	StrikeTrace.log(
		"C",
		"burst",
		"player",
		player.UserId,
		"request",
		requestId,
		"click",
		clickTime,
		"predict",
		reason,
		"action",
		"Capture",
		"root",
		playerPosition,
		"raw",
		raw,
		"drawn",
		drawn,
		"offset",
		view.Offset.Magnitude,
		"redirectGap",
		if redirect then (redirect.State.Position - raw).Magnitude else nil,
		"rawDist",
		if playerPosition then (raw - playerPosition).Magnitude else nil,
		"drawnDist",
		if playerPosition then (drawn - playerPosition).Magnitude else nil,
		"reach",
		CLIENT_REACH_STUDS,
		"lastMsg",
		trace.LastKind,
		"lastAge",
		trace.LastAge,
		"renderDt",
		trace.LastRenderDelta
	)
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
	CourtInputController.BurstSent:Connect(onBurstSent)

	task.spawn(setUpAsync)
end

return Module
