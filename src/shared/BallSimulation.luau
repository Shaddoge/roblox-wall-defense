--!strict

--[[
	Ball motion in a Court's local space: a circle that moves in straight lines
	in X and Z only and ricochets off the side walls (slowing toward its base
	speed at each bounce if a strike sped it up and a loss is configured). What it does at the far and
	near end walls is set per Court (see EndWallBehavior). Positions are
	Vector2s with X as the Court's X and Y as its Z. The far wall has the
	smaller Z, so a Player facing it looks along -Z.

	Pure data and math, with no Instances or globals, so the server's Court and
	the client's visual ball run the same rule. The height is the caller's.
]]

export type Wall = "Left" | "Right" | "Far" | "Near"

--[[
	What the ball does when it reaches an end wall. Reflect: ricochets like a
	side wall. Wall: ricochets too, but the event is a WallHit, for a wall that
	a Player owns. Miss: the ball stops and the event is a Miss.
]]
export type EndWallBehavior = "Reflect" | "Wall" | "Miss"

-- Wall surfaces, and what the end walls do; the ball's radius is applied inside step
export type Bounds = {
	MinX: number,
	MaxX: number,
	FarZ: number,
	NearZ: number,
	FarBehavior: EndWallBehavior,
	NearBehavior: EndWallBehavior,
}

export type State = {
	Position: Vector2,
	Velocity: Vector2,
}

-- The ball's tunables that step and strikeSpeed need, the shape of WallDefenseConfig.Ball
export type Rules = {
	Radius: number,
	-- Base speed; also the lowest a bounce slows the ball to
	Speed: number,
	-- A strike sends the ball at Speed times this, up to MaxSpeed
	StrikeSpeedMultiplier: number,
	-- Hard limit on any strike
	MaxSpeed: number,
	-- Speed lost at each bounce while above Speed; 0 keeps the speed
	BounceSpeedLoss: number,
}

export type EventKind = "Bounce" | "WallHit" | "Miss"

export type Event = {
	Kind: EventKind,
	Wall: Wall,
	-- Seconds into the step at which the ball touched the wall
	Time: number,
	Position: Vector2,
	-- After the event; zero for a Miss
	Velocity: Vector2,
}

-- Stops a huge step from looping for long; the ball stays in bounds and the
-- time left over is dropped
local MAX_EVENTS_PER_STEP = 64
local MIN_DIRECTION_LENGTH = 1e-4

local NO_EVENTS: { Event } = table.freeze({})

local Module = {}

local function isFinite(value: number): boolean
	-- value ~= value catches NaN, which passes every range check
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function isPositiveFinite(value: number): boolean
	return isFinite(value) and value > 0
end

local function toVelocity(direction: Vector2, speed: number): Vector2?
	if not isFinite(direction.X) or not isFinite(direction.Y) or not isPositiveFinite(speed) then
		return nil
	end
	-- Finite components can still overflow the length, and Unit then gives NaN
	local length = direction.Magnitude
	if length < MIN_DIRECTION_LENGTH or not isFinite(length) then
		return nil
	end
	return direction.Unit * speed
end

-- Time until the ball's center reaches the wall it is moving toward
local function timeToWall(position: number, velocity: number, low: number, high: number): number
	if velocity > 0 then
		return math.max((high - position) / velocity, 0)
	elseif velocity < 0 then
		return math.max((low - position) / velocity, 0)
	end
	return math.huge
end

--[[
	Errors if the Court cannot hold a ball of this radius. Call once when
	building a Court, so a bad model fails at setup instead of mid-rally.
]]
function Module.validateBounds(bounds: Bounds, radius: number)
	if not isPositiveFinite(radius) then
		error(`Ball radius must be a positive finite number, got {radius}`)
	end

	local isWideEnough = bounds.MaxX - bounds.MinX > radius * 2
	local isLongEnough = bounds.NearZ - bounds.FarZ > radius * 2
	if not (isWideEnough and isLongEnough) then
		error("Court bounds must be larger than the ball's diameter on both axes")
	end
end

--[[
	A ball at the position, moving along the direction (any length above zero)
	at the speed. Errors on a direction or speed that is not finite and
	positive, since callers pass values from config.
]]
function Module.new(position: Vector2, direction: Vector2, speed: number): State
	local velocity = toVelocity(direction, speed)
	if velocity == nil then
		error(`Ball needs a finite, non-zero direction and a positive speed, got {direction}, {speed}`)
	end
	return { Position = position, Velocity = velocity }
end

--[[
	The speed of a struck ball: the base speed times the strike multiplier,
	never above the maximum. It does not depend on the speed the ball had, so
	strikes in a row do not compound. `baseSpeed` is for a base speed that
	changes during a rally; it defaults to the configured one.
]]
function Module.strikeSpeed(rules: Rules, baseSpeed: number?): number
	return math.min((baseSpeed or rules.Speed) * rules.StrikeSpeedMultiplier, rules.MaxSpeed)
end

--[[
	Points a moving or stopped ball along a new direction at the given speed,
	keeping its position, with the speed held to maxSpeed so no caller can
	exceed the limit. Returns false and changes nothing if the direction or
	speed is not finite, or the direction is zero, so a bad aim from a client
	leaves the ball alone.
]]
function Module.redirect(state: State, direction: Vector2, speed: number, maxSpeed: number): boolean
	local velocity = toVelocity(direction, speed)
	if velocity == nil then
		return false
	end
	if speed > maxSpeed then
		velocity = velocity.Unit * maxSpeed
	end
	state.Velocity = velocity
	return true
end

-- A ball faster than rules.Speed loses BounceSpeedLoss, never dropping below Speed;
-- with no loss configured the speed is kept
local function slowAfterBounce(velocity: Vector2, rules: Rules): Vector2
	local speed = velocity.Magnitude
	if rules.BounceSpeedLoss <= 0 or speed <= rules.Speed then
		return velocity
	end
	return velocity * (math.max(speed - rules.BounceSpeedLoss, rules.Speed) / speed)
end

--[[
	Moves the ball forward by dt seconds in place and returns what it touched,
	in order. A ricochet flips the velocity component across the wall; a ball
	above rules.Speed also slows by rules.BounceSpeedLoss, once per bounce
	(a corner counts once). Between bounces the speed is constant, so a course
	is a straight line. The ball never ends a step outside the bounds, however
	large dt is. An end wall ricochets (Reflect, or WallHit for a Wall) or, for
	a Miss, stops the ball, so calling step again changes nothing until it is
	launched again. A ball in a corner reports the side bounce first, then the
	end wall's event, which is one hit of that wall.
]]
function Module.step(state: State, dt: number, bounds: Bounds, rules: Rules): { Event }
	if not isFinite(dt) or dt < 0 then
		error(`Step time must be a finite number of at least 0, got {dt}`)
	end

	local radius = rules.Radius
	local minX = bounds.MinX + radius
	local maxX = bounds.MaxX - radius
	local farZ = bounds.FarZ + radius
	local nearZ = bounds.NearZ - radius

	local events: { Event }? = nil
	local remaining = dt
	local elapsed = 0

	for _ = 1, MAX_EVENTS_PER_STEP do
		local position = state.Position
		local velocity = state.Velocity
		local timeToX = timeToWall(position.X, velocity.X, minX, maxX)
		local timeToZ = timeToWall(position.Y, velocity.Y, farZ, nearZ)
		local timeToHit = math.min(timeToX, timeToZ)

		if timeToHit > remaining then
			state.Position = position + velocity * remaining
			return events or NO_EVENTS
		end

		remaining -= timeToHit
		elapsed += timeToHit

		-- Snapped to the wall so rounding never carries the ball past it
		local x = position.X + velocity.X * timeToHit
		local z = position.Y + velocity.Y * timeToHit
		local newVelocityX = velocity.X
		local newVelocityZ = velocity.Y
		local hitEvents = events or {}
		events = hitEvents

		local sideWall: Wall? = nil
		if timeToX <= timeToHit then
			sideWall = if velocity.X > 0 then "Right" else "Left"
			x = if velocity.X > 0 then maxX else minX
			newVelocityX = -velocity.X
		end

		local endWall: Wall? = nil
		local endBehavior: EndWallBehavior = "Reflect"
		if timeToZ <= timeToHit then
			local isNear = velocity.Y > 0
			local wall: Wall = if isNear then "Near" else "Far"
			endBehavior = if isNear then bounds.NearBehavior else bounds.FarBehavior
			z = if isNear then nearZ else farZ

			if endBehavior == "Miss" then
				-- A side bounce in the same corner still happened before the miss
				if sideWall ~= nil then
					table.insert(hitEvents, {
						Kind = "Bounce",
						Wall = sideWall,
						Time = elapsed,
						Position = Vector2.new(x, z),
						Velocity = slowAfterBounce(Vector2.new(newVelocityX, newVelocityZ), rules),
					})
				end
				state.Position = Vector2.new(x, z)
				state.Velocity = Vector2.zero
				table.insert(hitEvents, {
					Kind = "Miss",
					Wall = wall,
					Time = elapsed,
					Position = state.Position,
					Velocity = Vector2.zero,
				})
				return hitEvents
			end

			endWall = wall
			newVelocityZ = -velocity.Y
		end

		local newPosition = Vector2.new(x, z)
		local newVelocity = slowAfterBounce(Vector2.new(newVelocityX, newVelocityZ), rules)
		if sideWall ~= nil then
			table.insert(hitEvents, {
				Kind = "Bounce",
				Wall = sideWall,
				Time = elapsed,
				Position = newPosition,
				Velocity = newVelocity,
			})
		end
		if endWall ~= nil then
			table.insert(hitEvents, {
				Kind = if endBehavior == "Wall" then "WallHit" else "Bounce",
				Wall = endWall,
				Time = elapsed,
				Position = newPosition,
				Velocity = newVelocity,
			})
		end

		state.Position = newPosition
		state.Velocity = newVelocity
	end

	return events or NO_EVENTS
end

return Module
