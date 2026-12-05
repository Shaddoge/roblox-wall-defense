--!strict

--[[
	Ball motion in a Court's local space: a circle that moves in straight lines
	in X and Z only and ricochets off the side walls (slowing toward its base
	speed at each bounce if a strike sped it up and a loss is configured). What it does at the far and
	near end walls is set per Panel (see Panel). Positions are
	Vector2s with X as the Court's X and Y as its Z. The far wall has the
	smaller Z, so a Player facing it looks along -Z.

	Pure data and math, with no Instances or globals, so the server's Court and
	the client's visual ball run the same rule. The height is the caller's.
]]

export type Wall = "Left" | "Right" | "Far" | "Near"

--[[
	What the ball does when it reaches an end wall. Reflect: ricochets like a
	side wall. Wall: ricochets too, but the event is a WallHit, for a wall that
	a Player owns. Miss: the ball passes the line and the event is a Miss once
	the whole ball is behind the wall (its center a radius past the wall's back
	face, see Bounds), where it stops.
]]
export type EndWallBehavior = "Reflect" | "Wall" | "Miss"

export type EndWall = "Far" | "Near"

--[[
	A section of an end wall, from MinX to MaxX in Court space, with its own
	behavior. A Wall a Player owns can be one Panel across its whole width or
	several side by side, and a Panel that breaks becomes a Miss while its
	neighbors keep reflecting.
]]
export type Panel = {
	MinX: number,
	MaxX: number,
	Behavior: EndWallBehavior,
}

--[[
	Wall surfaces, and the Panels of each end wall; the ball's radius is applied
	inside step. Panels run from the smallest X to the largest, touching, and
	together cover the width of the Court.
]]
export type Bounds = {
	MinX: number,
	MaxX: number,
	-- The end walls' inner faces, where the ball touches them
	FarZ: number,
	NearZ: number,
	-- Their back faces. A ball is behind a wall, and through a gap in it, once
	-- its whole body is past this line
	FarBackZ: number,
	NearBackZ: number,
	FarPanels: { Panel },
	NearPanels: { Panel },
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
	-- For an end wall: which of its Panels the ball touched, counting from 1 at
	-- the smallest X. Nil for a side wall
	Panel: number?,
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
-- Rounding room when Panels built from parts are checked for touching
local PANEL_EDGE_SLACK = 0.01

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

-- The Panel the ball's center is over; one that touches it, else the nearest
local function findPanel(panels: { Panel }, x: number): number
	local nearest = 1
	local nearestDistance = math.huge
	for index, panel in panels do
		local distance = math.max(panel.MinX - x, x - panel.MaxX, 0)
		-- Strictly less, so a center on an edge between two Panels takes the first
		if distance < nearestDistance then
			nearest = index
			nearestDistance = distance
		end
	end
	return nearest
end

-- The end the ball is in the gap of: at or past the line where it first touches
-- an end wall and not heading back into the Court from exactly that line, which
-- is where a ricochet leaves it
local function getGapWall(position: Vector2, velocity: Vector2, bounds: Bounds, radius: number): EndWall?
	local farTouchZ = bounds.FarZ + radius
	local nearTouchZ = bounds.NearZ - radius
	if position.Y < farTouchZ or (position.Y == farTouchZ and velocity.Y < 0) then
		return "Far"
	elseif position.Y > nearTouchZ or (position.Y == nearTouchZ and velocity.Y > 0) then
		return "Near"
	end
	return nil
end

local function validatePanels(panels: { Panel }, name: string, bounds: Bounds, radius: number)
	if #panels == 0 then
		error(`The {name} end wall needs at least one Panel`)
	end

	local previous: Panel? = nil
	for _, panel in panels do
		if not (isFinite(panel.MinX) and isFinite(panel.MaxX) and panel.MinX < panel.MaxX) then
			error(`A Panel of the {name} end wall needs a finite MinX below its MaxX`)
		end
		if previous ~= nil and math.abs(panel.MinX - previous.MaxX) > PANEL_EDGE_SLACK then
			error(`The {name} end wall's Panels must touch, in order from the smallest X`)
		end
		previous = panel
	end

	local first = panels[1]
	local last = panels[#panels]
	if first.MinX > bounds.MinX + radius or last.MaxX < bounds.MaxX - radius then
		error(`The {name} end wall's Panels must cover every place the ball's center can reach`)
	end
end

--[[
	Panels that fill the Court's width as one, for an end wall that is a single
	piece.
]]
function Module.fullWidthPanels(minX: number, maxX: number, behavior: EndWallBehavior): { Panel }
	return { { MinX = minX, MaxX = maxX, Behavior = behavior } }
end

--[[
	A copy of the bounds that shares nothing with the original, Panels included,
	so a later change to one never reaches the other.
]]
function Module.copyBounds(bounds: Bounds): Bounds
	local function copyPanels(panels: { Panel }): { Panel }
		local copy: { Panel } = {}
		for index, panel in panels do
			copy[index] = table.clone(panel)
		end
		return copy
	end

	local copy = table.clone(bounds)
	copy.FarPanels = copyPanels(bounds.FarPanels)
	copy.NearPanels = copyPanels(bounds.NearPanels)
	return copy
end

--[[
	Gives one Panel of the end wall (counting from 1 at the smallest X) this
	behavior. Returns false and changes nothing if the wall has no such Panel.
]]
function Module.setPanelBehavior(bounds: Bounds, wall: EndWall, index: number, behavior: EndWallBehavior): boolean
	local panels: { Panel } = if wall == "Far" then bounds.FarPanels else bounds.NearPanels
	local panel = panels[index]
	if panel == nil then
		return false
	end
	panel.Behavior = behavior
	return true
end

--[[
	Errors if the Court cannot hold a ball of this radius, or its end walls'
	Panels are malformed. Call once when building a Court, so a bad model fails
	at setup instead of mid-rally.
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
	-- A back face before its inner face, or a NaN, would make the ball finish a Miss in front of the wall
	if not (bounds.FarBackZ <= bounds.FarZ and bounds.NearBackZ >= bounds.NearZ) then
		error("The end walls' back faces must lie behind their inner faces")
	end

	validatePanels(bounds.FarPanels, "far", bounds, radius)
	validatePanels(bounds.NearPanels, "near", bounds, radius)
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
	large dt is. At an end wall the Panel under the ball's center decides: it
	ricochets (Reflect, or WallHit for a Wall) or, for a Miss, lets the ball
	through the gap in a straight line, ignoring the side walls and held over
	the Panel it entered by. The Miss is reported, and the ball stopped, once its
	center is a radius past the wall's back face, so calling step again changes nothing
	until it is launched again. A ball sent back from inside the gap runs to the
	line and rejoins the Court. A ball in a corner reports the side bounce
	first, then the end wall's event, which is one hit of that wall, on the
	outer Panel.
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

		-- Past the line of a broken Panel, the ball is on its way through the gap
		local gapWall = getGapWall(position, velocity, bounds, radius)
		if gapWall ~= nil then
			local isNear = gapWall == "Near"
			local panels = if isNear then bounds.NearPanels else bounds.FarPanels
			local panelIndex = findPanel(panels, position.X)
			local panel = panels[panelIndex]
			local touchZ = if isNear then nearZ else farZ
			local passZ = if isNear then bounds.NearBackZ + radius else bounds.FarBackZ - radius
			local velocityZ = velocity.Y
			if velocityZ == 0 then
				return events or NO_EVENTS
			end

			-- Outward the ball runs until it has wholly passed the line; a ball
			-- sent back inward runs to the line and rejoins the Court
			local isOutward = if isNear then velocityZ > 0 else velocityZ < 0
			local targetZ = if isOutward then passZ else touchZ
			local timeToTarget = math.max((targetZ - position.Y) / velocityZ, 0)
			local travel = math.min(timeToTarget, remaining)
			-- Held over the Panel it entered by, so the Miss names an open Panel
			local x = math.clamp(position.X + velocity.X * travel, panel.MinX + PANEL_EDGE_SLACK, panel.MaxX)

			if timeToTarget > remaining then
				state.Position = Vector2.new(x, position.Y + velocityZ * remaining)
				return events or NO_EVENTS
			end

			remaining -= timeToTarget
			elapsed += timeToTarget
			if isOutward then
				local missEvents = events or {}
				events = missEvents
				state.Position = Vector2.new(x, passZ)
				state.Velocity = Vector2.zero
				table.insert(missEvents, {
					Kind = "Miss",
					Wall = gapWall,
					Panel = panelIndex,
					Time = elapsed,
					Position = state.Position,
					Velocity = Vector2.zero,
				})
				return missEvents
			end
			state.Position = Vector2.new(x, touchZ)
			continue
		end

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
		local panelIndex: number? = nil
		if timeToZ <= timeToHit then
			local isNear = velocity.Y > 0
			local wall: Wall = if isNear then "Near" else "Far"
			local panels = if isNear then bounds.NearPanels else bounds.FarPanels
			-- x is already clamped to the side walls, so a corner is the outer Panel
			local index = findPanel(panels, x)
			panelIndex = index
			endBehavior = panels[index].Behavior
			z = if isNear then nearZ else farZ

			if endBehavior == "Miss" then
				-- A side bounce in the same corner still happened before the ball
				-- entered the gap
				local enteringVelocity = velocity
				if sideWall ~= nil then
					enteringVelocity = slowAfterBounce(Vector2.new(newVelocityX, newVelocityZ), rules)
					table.insert(hitEvents, {
						Kind = "Bounce",
						Wall = sideWall,
						Time = elapsed,
						Position = Vector2.new(x, z),
						Velocity = enteringVelocity,
					})
				end
				-- The next pass of this loop carries the ball through the gap
				state.Position = Vector2.new(x, z)
				state.Velocity = enteringVelocity
				continue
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
				Panel = panelIndex,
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
