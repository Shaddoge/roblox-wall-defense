--!strict

--[[
	Studio-only helpers that put a Player's Court ball into a known state, so
	strike synchronization cases can be repeated (see StrikeTrace and
	docs/playtest-log.md). Nothing requires this module: run it from the
	command bar or a Studio MCP eval during a playtest, for example

		local Harness = require(game.ServerScriptService.Server.StrikeReproHarness)
		Harness.pin(game.Players:GetPlayers()[1], Vector2.new(0, -10))

	It reaches into the Court's private state on purpose; it is a test tool,
	not an API.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CourtActionGuard = require(script.Parent.CourtActionGuard)

-- Slow enough to stay put, fast enough that the Court counts the ball as moving
local PINNED_SPEED = 0.01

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
	local root = CourtActionGuard.getAliveRoot(player)
	if court == nil or root == nil then
		error(`{player.Name} has no Court or no living character`)
	end
	return court, root
end

local function setBall(court: any, position: Vector2, velocity: Vector2)
	court._Ball = { Position = position, Velocity = velocity }
	court._MissClock = nil
	court._RelaunchAt = nil
	table.clear(court._History)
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
