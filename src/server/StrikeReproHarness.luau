--!strict

--[[
	Studio-only helpers that put a Player's Court ball into a known state, so
	strike synchronization cases can be repeated (see StrikeTrace and
	docs/playtest-log.md). The server owns the fixture so it uses the live
	Court registry. In a solo playtest's server Command Bar, run:

		workspace:SetAttribute("StrikeFixtureDistance", 7.25)

	It reaches into the Court's private state on purpose; it is a test tool,
	not an API.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CourtActionGuard = require(script.Parent.CourtActionGuard)
local CourtBallService = require(script.Parent.CourtBallService)

-- Slow enough to stay put, fast enough that the Court counts the ball as moving
local PINNED_SPEED = 0.01
local EDGE_REQUEST_ATTRIBUTE = "StrikeFixtureDistance"

if not RunService:IsStudio() then
	error("StrikeReproHarness is for Studio only")
end

local Module = {}

local pinConnection: RBXScriptConnection? = nil
local struckConnection: { Disconnect: (any) -> () }? = nil
local eventConnection: { Disconnect: (any) -> () }? = nil
local stats = { Struck = 0, Bounce = 0, Miss = 0 }

local function getCourtAndRoot(player: Player)
	local court = CourtActionGuard.getCourt(player)
	if court == nil then
		error(`{player.Name} has no registered Court yet`)
	end
	local root = CourtActionGuard.getAliveRoot(player)
	if root == nil then
		error(`{player.Name} has no living character root yet`)
	end
	return court, root
end

local function setBall(court: any, position: Vector2, velocity: Vector2)
	court._Ball = { Position = position, Velocity = velocity }
	court._MissClock = nil
	court._RelaunchAt = nil
	table.clear(court._History)
	court:_ResetTraceEpoch()
	court:_Record(court._Clock, position, velocity)
end

local function disconnectAll()
	if pinConnection ~= nil then
		pinConnection:Disconnect()
		pinConnection = nil
	end
	if struckConnection ~= nil then
		struckConnection:Disconnect()
		struckConnection = nil
	end
	if eventConnection ~= nil then
		eventConnection:Disconnect()
		eventConnection = nil
	end
end

local function watch(court: any)
	stats = { Struck = 0, Bounce = 0, Miss = 0 }
	struckConnection = court.BallStruck:Connect(function()
		stats.Struck += 1
	end)
	eventConnection = court.BallEvent:Connect(function(event)
		stats[event.Kind] = (stats[event.Kind] or 0) + 1
	end)
end

-- Seed one trial and sync every Player on the Court so real input sees the
-- same starting course as the server. In a live rally velocity is in Court space.
function Module.seed(player: Player, offset: Vector2, velocity: Vector2)
	disconnectAll()
	local court, root = getCourtAndRoot(player)
	court._LastStrikeClock = nil
	court._LastStriker = nil
	setBall(court, court:ToCourtPosition(root.Position) + offset, velocity)
	watch(court)
	for _, viewer in Players:GetPlayers() do
		if CourtActionGuard.getCourt(viewer) == court then
			CourtBallService.resync(viewer)
		end
	end
end

-- A one-player Command Bar fixture. Wait for Practice to finish placing the
-- Player, then put the Ball at the requested distance in a clear direction.
function Module.edge(distance: number)
	assert(RunService:IsServer(), "The edge fixture runs on the Studio server")
	assert(distance > 0 and distance < math.huge, "Give edge() a finite positive distance in studs")

	local deadline = os.clock() + 10
	repeat
		local viewers = Players:GetPlayers()
		assert(#viewers <= 1, "Run edge() in a one-player Solo Practice playtest")
		local player = viewers[1]
		local court = if player then CourtActionGuard.getCourt(player) else nil
		local root = if player then CourtActionGuard.getAliveRoot(player) else nil
		if player and court and root and court:ContainsPositionFor(player, root.Position, 0) then
			local position = court:ToCourtPosition(root.Position)
			local polygon = court:GetBallSnapshot().Polygon
			local bestOffset: Vector2? = nil
			local bestClearance = WallDefenseConfig.Ball.Radius + 0.5
			for index = 0, 7 do
				local angle = index * math.pi / 4
				local offset = Vector2.new(math.cos(angle), math.sin(angle)) * distance
				local clearance = math.huge
				for _, segment in polygon do
					clearance = math.min(clearance, (position + offset - segment.Start):Dot(segment.Normal))
				end
				if clearance > bestClearance then
					bestOffset, bestClearance = offset, clearance
				end
			end
			assert(bestOffset ~= nil, "Move away from the Court walls and try edge() again")
			workspace:SetAttribute("StrikeTrace", true)
			Module.seed(player, bestOffset, Vector2.new(0, -PINNED_SPEED))
			print(`[StrikeFixture] Ready at {distance} studs. Switch to Client and strike once without moving.`)
			return
		end
		task.wait(0.1)
	until os.clock() >= deadline
	error("Solo Practice did not place a living Player inside a Court within 10 seconds")
end

function Module.start()
	local busy = false
	workspace:GetAttributeChangedSignal(EDGE_REQUEST_ATTRIBUTE):Connect(function()
		local distance = workspace:GetAttribute(EDGE_REQUEST_ATTRIBUTE)
		if distance == nil then
			return
		end
		workspace:SetAttribute(EDGE_REQUEST_ATTRIBUTE, nil)
		if typeof(distance) ~= "number" or not (distance > 0 and distance < math.huge) then
			warn("[StrikeFixture] Set StrikeFixtureDistance to a finite positive distance in studs.")
			return
		end
		if busy then
			warn("[StrikeFixture] A setup is already in progress.")
			return
		end
		busy = true
		local ok, message = pcall(Module.edge, distance)
		busy = false
		if not ok then
			warn(`[StrikeFixture] {message}`)
		end
	end)
end

--[[
	Holds the ball, nearly still, at offset (Court space) from the Player's
	server position, until released. After each accepted strike it is put back,
	so repeated requests meet the same ball.
]]
function Module.pin(player: Player, offset: Vector2)
	disconnectAll()
	local court, root = getCourtAndRoot(player)
	local pinned = court:ToCourtPosition(root.Position) + offset
	local velocity = Vector2.new(0, -PINNED_SPEED)
	setBall(court, pinned, velocity)
	watch(court)

	pinConnection = RunService.Heartbeat:Connect(function()
		if court._Ball.Velocity.Magnitude > 1 then
			-- Struck: put the ball back once the strike has been sent
			setBall(court, pinned, velocity)
		else
			court._Ball.Position = pinned
		end
	end)
end

--[[
	Sends the ball at full speed toward the near wall along the Player's Court
	X, timed to miss secondsToMiss from now, for strikes just before or after
	a miss is committed.
]]
function Module.nearMiss(player: Player, secondsToMiss: number)
	disconnectAll()
	local court, root = getCourtAndRoot(player)
	local playerPosition = court:ToCourtPosition(root.Position)
	local config = WallDefenseConfig.Ball
	-- The Solo Court's side 1 is its near wall, a line of constant Z
	local nearZ = court._Polygon[1].Start.Y - config.Radius
	local start = Vector2.new(playerPosition.X, nearZ - config.Speed * secondsToMiss)
	setBall(court, start, Vector2.new(0, config.Speed))
	watch(court)
end

-- Stops any pin and relaunches the ball normally
function Module.release(player: Player)
	disconnectAll()
	local court = getCourtAndRoot(player)
	court:_Launch()
end

-- Strikes and ball events counted since the last pin or nearMiss
function Module.stats(): { [string]: number }
	return table.clone(stats)
end

return Module
