--!strict

--[[
	Ball motion in a Court's local space: a circle that moves in straight lines
	in X and Z only inside a rectangle of four sides and ricochets off them
	(slowing toward its base speed at each bounce if a strike sped it up and a
	loss is configured). What it does at a side is set per Panel (see Panel).
	Positions are Vector2s with X as the Court's X and Y as its Z. The Far side
	has the smaller Z, so a Player facing it looks along -Z.

	stepPolygon is the same rule for any convex Arena (see Polygon), the 2-Player
	rectangle included as a 4-sided one. The Courts still run step until they
	are built from an ArenaLayout.

	Pure data and math, with no Instances or globals, so the server's Court and
	the client's visual ball run the same rule. The height is the caller's.
]]

export type Wall = "Left" | "Right" | "Far" | "Near"

--[[
	What the ball does when it reaches a Panel. Reflect: ricochets. Wall:
	ricochets too, but the event is a WallHit, for a wall that a Player owns.
	Miss: the ball passes the line and the event is a Miss once the whole ball
	is behind the wall (its center a radius past the side's Back face), where it
	stops.
]]
export type PanelBehavior = "Reflect" | "Wall" | "Miss"

--[[
	A section of a side, from Min to Max along it (X for Far and Near, Z for
	Left and Right, in Court space; studs from Start for a Segment), with its
	own behavior. A Wall a Player owns
	can be one Panel across its whole length or several side by side, and a
	Panel that breaks becomes a Miss while its neighbors keep reflecting.
]]
export type Panel = {
	Min: number,
	Max: number,
	Behavior: PanelBehavior,
}

--[[
	One side of the Court: the face the ball touches, the face behind it, and
	its Panels. Panels run from the smallest coordinate up, touching, and
	together cover every place the ball's center can reach along the side.
]]
export type Side = {
	-- Where the ball touches the side, on the axis across it
	Inner: number,
	-- A ball is behind the side, and through a gap in it, once its whole body
	-- is past this line
	Back: number,
	Panels: { Panel },
}

--[[
	The four sides of the Court, which is always a rectangle: Far is the
	smallest Z, Near the largest, Left the smallest X, Right the largest. The
	ball's radius is applied inside step.
]]
export type Bounds = {
	Far: Side,
	Near: Side,
	Left: Side,
	Right: Side,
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
	-- Which of the side's Panels the ball touched, counting from 1 at the
	-- smallest coordinate along the side
	Panel: number,
	-- Seconds into the step at which the ball touched the wall
	Time: number,
	Position: Vector2,
	-- After the event; zero for a Miss
	Velocity: Vector2,
}

--[[
	One side of a Polygon: the line the ball touches, from Start to End, with
	the Arena on the side its Normal points to. Build one with newSegment.
]]
export type Segment = {
	Start: Vector2,
	End: Vector2,
	-- Unit vector from Start to End
	Tangent: Vector2,
	-- Unit vector into the Arena, perpendicular to the side
	Normal: Vector2,
	Length: number,
	-- How far the wall reaches behind its line. A ball through a gap in it is
	-- a Miss once its whole body is past that depth
	Depth: number,
	-- From Start, touching, together covering every place the ball's center
	-- can reach along the side
	Panels: { Panel },
}

--[[
	A convex Arena of any number of sides, in order around it, each Segment's
	End being the next one's Start. ArenaLayout's sides map to it one to one,
	in the same order.
]]
export type Polygon = { Segment }

export type PolygonEvent = {
	Kind: EventKind,
	-- The Segment's index in the Polygon
	Side: number,
	-- Which of the Segment's Panels the ball touched, counting from 1 at Start
	Panel: number,
	-- Seconds into the step at which the ball touched the side
	Time: number,
	Position: Vector2,
	-- After the event; zero for a Miss
	Velocity: Vector2,
}

-- One side the ball reaches at a hit, several at a corner
type Contact = {
	Side: number,
	Panel: number,
	Behavior: PanelBehavior,
	-- Speed toward the side before the hit
	Closing: number,
}

-- Stops a huge step from looping for long; the ball stays in bounds and the
-- time left over is dropped
local MAX_EVENTS_PER_STEP = 64
local MIN_DIRECTION_LENGTH = 1e-4
-- Rounding room when Panels built from parts are checked for touching
local PANEL_EDGE_SLACK = 0.01
-- Two sides reached this close in time are one corner. A Vector2 holds 32-bit
-- floats, so a ball aimed exactly at a corner reaches its two sides a few
-- nanoseconds apart, and must not count as two hits
local CORNER_TIME_SECONDS = 1e-6
-- A ball snapped onto an angled side's line lands a little off it, since a
-- Vector2 holds 32-bit floats; this close counts as on the line. Without it a
-- ball leaving a gap could stop a hair short of the line and never get out
local LINE_SLACK = 1e-4
-- Rounding room when a Polygon's corners, normals and lengths are checked
local GEOMETRY_SLACK = 1e-3

local NO_EVENTS: { Event } = table.freeze({})
local NO_POLYGON_EVENTS: { PolygonEvent } = table.freeze({})

-- The order in which sides are checked when more than one could apply
local WALLS_BY_PRIORITY: { Wall } = { "Far", "Near", "Left", "Right" }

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
	The side of the bounds for a wall.
]]
function Module.getSide(bounds: Bounds, wall: Wall): Side
	if wall == "Far" then
		return bounds.Far
	elseif wall == "Near" then
		return bounds.Near
	elseif wall == "Left" then
		return bounds.Left
	end
	return bounds.Right
end

-- Left and Right are crossed along X, Far and Near along Z (a Vector2's Y)
local function isAcrossX(wall: Wall): boolean
	return wall == "Left" or wall == "Right"
end

-- Which way is out of the Court on the axis across the wall
local function getOutwardSign(wall: Wall): number
	return if wall == "Far" or wall == "Left" then -1 else 1
end

local function getAcross(wall: Wall, vector: Vector2): number
	return if isAcrossX(wall) then vector.X else vector.Y
end

local function getAlong(wall: Wall, vector: Vector2): number
	return if isAcrossX(wall) then vector.Y else vector.X
end

local function toVector(wall: Wall, across: number, along: number): Vector2
	return if isAcrossX(wall) then Vector2.new(across, along) else Vector2.new(along, across)
end

-- Where the ball's center is when it touches the wall
local function getTouchLine(bounds: Bounds, wall: Wall, radius: number): number
	return Module.getSide(bounds, wall).Inner - getOutwardSign(wall) * radius
end

-- The range along a wall that the ball's center can reach, between the touch
-- lines of the two sides that cross it
local function getReach(bounds: Bounds, wall: Wall, radius: number): (number, number)
	if isAcrossX(wall) then
		return bounds.Far.Inner + radius, bounds.Near.Inner - radius
	end
	return bounds.Left.Inner + radius, bounds.Right.Inner - radius
end

-- The Panel the ball's center is over; one that touches it, else the nearest
local function findPanel(panels: { Panel }, along: number): number
	local nearest = 1
	local nearestDistance = math.huge
	for index, panel in panels do
		local distance = math.max(panel.Min - along, along - panel.Max, 0)
		-- Strictly less, so a center on an edge between two Panels takes the first
		if distance < nearestDistance then
			nearest = index
			nearestDistance = distance
		end
	end
	return nearest
end

-- The wall the ball is in the gap of: at or past the line where it first
-- touches the wall, over a Panel that is a Miss, and not heading back into the
-- Court from exactly that line, which is where a ricochet leaves it. A ball
-- placed on the line of a solid Panel is not in a gap, so it ricochets
local function getGapWall(position: Vector2, velocity: Vector2, bounds: Bounds, radius: number): Wall?
	for index = 1, #WALLS_BY_PRIORITY do
		local wall = WALLS_BY_PRIORITY[index]
		local sign = getOutwardSign(wall)
		local pastTouch = sign * (getAcross(wall, position) - getTouchLine(bounds, wall, radius))
		if pastTouch > 0 or (pastTouch == 0 and sign * getAcross(wall, velocity) > 0) then
			local panels = Module.getSide(bounds, wall).Panels
			if panels[findPanel(panels, getAlong(wall, position))].Behavior == "Miss" then
				return wall
			end
		end
	end
	return nil
end

-- sideName reads as "the <sideName>" in errors: "Far side", "side 3"
local function validatePanels(panels: { Panel }, sideName: string, reachLow: number, reachHigh: number)
	if #panels == 0 then
		error(`The {sideName} needs at least one Panel`)
	end

	local previous: Panel? = nil
	for _, panel in panels do
		if not (isFinite(panel.Min) and isFinite(panel.Max) and panel.Min < panel.Max) then
			error(`A Panel of the {sideName} needs a finite Min below its Max`)
		end
		if previous ~= nil and math.abs(panel.Min - previous.Max) > PANEL_EDGE_SLACK then
			error(`The {sideName}'s Panels must touch, in order along it`)
		end
		previous = panel
	end

	local first = panels[1]
	local last = panels[#panels]
	if first.Min > reachLow or last.Max < reachHigh then
		error(`The {sideName}'s Panels must cover every place the ball's center can reach`)
	end
end

--[[
	Panels that fill a side's length as one, for a side that is a single piece.
]]
function Module.fullWidthPanels(min: number, max: number, behavior: PanelBehavior): { Panel }
	return { { Min = min, Max = max, Behavior = behavior } }
end

--[[
	A copy of the bounds that shares nothing with the original, Panels included,
	so a later change to one never reaches the other.
]]
function Module.copyBounds(bounds: Bounds): Bounds
	local function copySide(side: Side): Side
		local panels: { Panel } = {}
		for index, panel in side.Panels do
			panels[index] = table.clone(panel)
		end
		return { Inner = side.Inner, Back = side.Back, Panels = panels }
	end

	return {
		Far = copySide(bounds.Far),
		Near = copySide(bounds.Near),
		Left = copySide(bounds.Left),
		Right = copySide(bounds.Right),
	}
end

--[[
	Gives one Panel of the side (counting from 1 at the smallest coordinate)
	this behavior. Returns false and changes nothing if the side has no such
	Panel.
]]
function Module.setPanelBehavior(bounds: Bounds, wall: Wall, index: number, behavior: PanelBehavior): boolean
	local panel = Module.getSide(bounds, wall).Panels[index]
	if panel == nil then
		return false
	end
	panel.Behavior = behavior
	return true
end

--[[
	Errors if the Court cannot hold a ball of this radius, or its sides' Panels
	are malformed. Call once when building a Court, so a bad model fails at
	setup instead of mid-rally.
]]
function Module.validateBounds(bounds: Bounds, radius: number)
	if not isPositiveFinite(radius) then
		error(`Ball radius must be a positive finite number, got {radius}`)
	end

	local isWideEnough = bounds.Right.Inner - bounds.Left.Inner > radius * 2
	local isLongEnough = bounds.Near.Inner - bounds.Far.Inner > radius * 2
	if not (isWideEnough and isLongEnough) then
		error("Court bounds must be larger than the ball's diameter on both axes")
	end
	-- A back face before its inner face, or a NaN, would make the ball finish a Miss in front of the wall
	local isBehind = bounds.Far.Back <= bounds.Far.Inner
		and bounds.Left.Back <= bounds.Left.Inner
		and bounds.Near.Back >= bounds.Near.Inner
		and bounds.Right.Back >= bounds.Right.Inner
	if not isBehind then
		error("The sides' back faces must lie behind their inner faces")
	end

	for index = 1, #WALLS_BY_PRIORITY do
		local wall = WALLS_BY_PRIORITY[index]
		local reachLow, reachHigh = getReach(bounds, wall, radius)
		validatePanels(Module.getSide(bounds, wall).Panels, `{wall} side`, reachLow, reachHigh)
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
	large dt is. At a side the Panel under the ball's center decides: it
	ricochets (Reflect, or WallHit for a Wall) or, for a Miss, lets the ball
	through the gap in a straight line, ignoring the other sides and held over
	the Panel it entered by. The Miss is reported, and the ball stopped, once its
	center is a radius past the side's Back face, so calling step again changes
	nothing until it is launched again. A ball sent back from inside the gap
	runs to the line and rejoins the Court.

	A ball in a corner touches two sides at once, and the pair gives at most one
	WallHit or Miss. If either side is a Miss the ball enters that gap (Far or
	Near before Left or Right when both are), and the other side, if it is not
	a Miss, still bounces it first. Otherwise both sides ricochet it, and if
	both are Walls the one the ball struck harder (the larger speed across it,
	Far or Near on a tie) takes the WallHit and the other reports a Bounce.
	Events are listed X side first, then Z side.
]]
function Module.step(state: State, dt: number, bounds: Bounds, rules: Rules): { Event }
	if not isFinite(dt) or dt < 0 then
		error(`Step time must be a finite number of at least 0, got {dt}`)
	end

	local radius = rules.Radius
	local minX = bounds.Left.Inner + radius
	local maxX = bounds.Right.Inner - radius
	local farZ = bounds.Far.Inner + radius
	local nearZ = bounds.Near.Inner - radius

	local events: { Event }? = nil
	local remaining = dt
	local elapsed = 0

	for _ = 1, MAX_EVENTS_PER_STEP do
		local position = state.Position
		local velocity = state.Velocity

		-- Past the line of a broken Panel, the ball is on its way through the gap
		local gapWall = getGapWall(position, velocity, bounds, radius)
		if gapWall ~= nil then
			local side = Module.getSide(bounds, gapWall)
			local sign = getOutwardSign(gapWall)
			local panelIndex = findPanel(side.Panels, getAlong(gapWall, position))
			local panel = side.Panels[panelIndex]
			local touchLine = getTouchLine(bounds, gapWall, radius)
			local passLine = side.Back + sign * radius
			local acrossVelocity = getAcross(gapWall, velocity)
			if acrossVelocity == 0 then
				return events or NO_EVENTS
			end

			-- Outward the ball runs until it has wholly passed the line; a ball
			-- sent back inward runs to the line and rejoins the Court
			local isOutward = sign * acrossVelocity > 0
			local targetLine = if isOutward then passLine else touchLine
			local acrossPosition = getAcross(gapWall, position)
			local timeToTarget = math.max((targetLine - acrossPosition) / acrossVelocity, 0)
			local travel = math.min(timeToTarget, remaining)

			-- Held over the Panel it entered by, so the Miss names an open Panel,
			-- and just inside the crossing sides, so the ball is not also in
			-- their gap. The range is clamped by hand because it can be empty
			local reachLow, reachHigh = getReach(bounds, gapWall, radius)
			local low = math.max(panel.Min + PANEL_EDGE_SLACK, reachLow + PANEL_EDGE_SLACK)
			local high = math.min(panel.Max - PANEL_EDGE_SLACK, reachHigh - PANEL_EDGE_SLACK)
			local along =
				math.min(math.max(getAlong(gapWall, position) + getAlong(gapWall, velocity) * travel, low), high)

			if timeToTarget > remaining then
				state.Position = toVector(gapWall, acrossPosition + acrossVelocity * remaining, along)
				return events or NO_EVENTS
			end

			remaining -= timeToTarget
			elapsed += timeToTarget
			if isOutward then
				local missEvents = events or {}
				events = missEvents
				state.Position = toVector(gapWall, passLine, along)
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
			state.Position = toVector(gapWall, touchLine, along)
			continue
		end

		local timeToX = timeToWall(position.X, velocity.X, minX, maxX)
		local timeToZ = timeToWall(position.Y, velocity.Y, farZ, nearZ)
		local timeToHit = math.min(timeToX, timeToZ)

		-- Held inside the touch lines, so rounding never leaves the ball a hair
		-- past one, which would read as a gap
		if timeToHit > remaining then
			local moved = position + velocity * remaining
			state.Position = Vector2.new(math.clamp(moved.X, minX, maxX), math.clamp(moved.Y, farZ, nearZ))
			return events or NO_EVENTS
		end

		remaining -= timeToHit
		elapsed += timeToHit

		-- Snapped to the wall so rounding never carries the ball past it
		local x = math.clamp(position.X + velocity.X * timeToHit, minX, maxX)
		local z = math.clamp(position.Y + velocity.Y * timeToHit, farZ, nearZ)
		local xWall: Wall? = nil
		local zWall: Wall? = nil
		if timeToX <= timeToHit + CORNER_TIME_SECONDS then
			xWall = if velocity.X > 0 then "Right" else "Left"
			x = if velocity.X > 0 then maxX else minX
		end
		if timeToZ <= timeToHit + CORNER_TIME_SECONDS then
			zWall = if velocity.Y > 0 then "Near" else "Far"
			z = if velocity.Y > 0 then nearZ else farZ
		end

		-- x and z are already clamped to the sides, so a corner is the outer Panel
		local xPanel = 0
		local xBehavior: PanelBehavior = "Reflect"
		if xWall ~= nil then
			local panels = Module.getSide(bounds, xWall).Panels
			xPanel = findPanel(panels, z)
			xBehavior = panels[xPanel].Behavior
		end
		local zPanel = 0
		local zBehavior: PanelBehavior = "Reflect"
		if zWall ~= nil then
			local panels = Module.getSide(bounds, zWall).Panels
			zPanel = findPanel(panels, x)
			zBehavior = panels[zPanel].Behavior
		end

		local newPosition = Vector2.new(x, z)
		local newVelocityX = velocity.X
		local newVelocityZ = velocity.Y
		local hitEvents = events or {}
		events = hitEvents

		local isXMiss = xWall ~= nil and xBehavior == "Miss"
		local isZMiss = zWall ~= nil and zBehavior == "Miss"
		if isXMiss or isZMiss then
			-- The other side of a corner still bounced the ball before it entered the gap
			local bounceWall: Wall? = nil
			local bouncePanel = 0
			if isZMiss then
				if xWall ~= nil and not isXMiss then
					bounceWall = xWall
					bouncePanel = xPanel
					newVelocityX = -velocity.X
				end
			elseif zWall ~= nil then
				bounceWall = zWall
				bouncePanel = zPanel
				newVelocityZ = -velocity.Y
			end

			local enteringVelocity = velocity
			if bounceWall ~= nil then
				enteringVelocity = slowAfterBounce(Vector2.new(newVelocityX, newVelocityZ), rules)
				table.insert(hitEvents, {
					Kind = "Bounce",
					Wall = bounceWall,
					Panel = bouncePanel,
					Time = elapsed,
					Position = newPosition,
					Velocity = enteringVelocity,
				})
			end
			-- The next pass of this loop carries the ball through the gap
			state.Position = newPosition
			state.Velocity = enteringVelocity
			continue
		end

		local xKind: EventKind = if xBehavior == "Wall" then "WallHit" else "Bounce"
		local zKind: EventKind = if zBehavior == "Wall" then "WallHit" else "Bounce"
		if xWall ~= nil and zWall ~= nil and xKind == "WallHit" and zKind == "WallHit" then
			-- One corner is one hit, on the wall the ball struck harder
			if math.abs(velocity.X) > math.abs(velocity.Y) then
				zKind = "Bounce"
			else
				xKind = "Bounce"
			end
		end

		if xWall ~= nil then
			newVelocityX = -velocity.X
		end
		if zWall ~= nil then
			newVelocityZ = -velocity.Y
		end
		local newVelocity = slowAfterBounce(Vector2.new(newVelocityX, newVelocityZ), rules)
		if xWall ~= nil then
			table.insert(hitEvents, {
				Kind = xKind,
				Wall = xWall,
				Panel = xPanel,
				Time = elapsed,
				Position = newPosition,
				Velocity = newVelocity,
			})
		end
		if zWall ~= nil then
			table.insert(hitEvents, {
				Kind = zKind,
				Wall = zWall,
				Panel = zPanel,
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

-- Polygon rule

local function isFiniteVector(vector: Vector2): boolean
	return isFinite(vector.X) and isFinite(vector.Y)
end

-- Distance from the Segment's line, positive inside the Arena
local function getHeight(segment: Segment, point: Vector2): number
	return (point - segment.Start):Dot(segment.Normal)
end

local function getAlongSegment(segment: Segment, point: Vector2): number
	return (point - segment.Start):Dot(segment.Tangent)
end

local function toSegmentPoint(segment: Segment, along: number, height: number): Vector2
	return segment.Start + segment.Tangent * along + segment.Normal * height
end

-- How far along the Segment its touch line crosses a neighbor's touch line
local function getTouchCrossing(segment: Segment, neighbor: Segment, radius: number): number
	local origin = segment.Start + segment.Normal * radius
	return (radius - getHeight(neighbor, origin)) / segment.Tangent:Dot(neighbor.Normal)
end

-- The range along a Segment that the ball's center can reach, between the
-- touch lines of its two neighbors
local function getSegmentReach(polygon: Polygon, index: number, radius: number): (number, number)
	local count = #polygon
	local segment = polygon[index]
	local previous = polygon[(index - 2) % count + 1]
	local following = polygon[index % count + 1]
	return getTouchCrossing(segment, previous, radius), getTouchCrossing(segment, following, radius)
end

-- Pushes a point that rounding left past a touch line back onto it
local function keepInside(polygon: Polygon, point: Vector2, radius: number): Vector2
	local inside = point
	for _, segment in polygon do
		local height = getHeight(segment, inside)
		if height < radius then
			inside += segment.Normal * (radius - height)
		end
	end
	return inside
end

-- The Segment the ball is in the gap of, as getGapWall for the rectangle. Past
-- two lines at once (only possible outside a corner), the one it is deeper
-- past is the gap it entered by; on two lines at once, the one it leaves
-- faster, then the lower index, as stepPolygon chooses at a corner
local function getGapSide(position: Vector2, velocity: Vector2, polygon: Polygon, radius: number): number?
	local gapSide: number? = nil
	local gapDepth = 0
	local gapSpeed = 0
	for index, segment in polygon do
		local past = radius - getHeight(segment, position)
		local outwardSpeed = -velocity:Dot(segment.Normal)
		local isPast = past > LINE_SLACK
		if isPast or (past >= -LINE_SLACK and outwardSpeed > 0) then
			local panels = segment.Panels
			if panels[findPanel(panels, getAlongSegment(segment, position))].Behavior == "Miss" then
				local depth = if isPast then past else 0
				if gapSide == nil or depth > gapDepth or (depth == gapDepth and outwardSpeed > gapSpeed) then
					gapSide = index
					gapDepth = depth
					gapSpeed = outwardSpeed
				end
			end
		end
	end
	return gapSide
end

--[[
	A Segment from start to finish whose Normal points to the right of travel
	seen from above, which is into the Arena when sides run clockwise, as
	ArenaLayout's do. Panels measure studs from start. Errors on a zero length.
]]
function Module.newSegment(start: Vector2, finish: Vector2, depth: number, panels: { Panel }): Segment
	local along = finish - start
	local length = along.Magnitude
	if not (isPositiveFinite(length) and isFiniteVector(start)) then
		error(`A Segment needs two distinct, finite ends, got {start} and {finish}`)
	end
	local tangent = along / length
	return {
		Start = start,
		End = finish,
		Tangent = tangent,
		Normal = Vector2.new(-tangent.Y, tangent.X),
		Length = length,
		Depth = depth,
		Panels = panels,
	}
end

--[[
	Errors if the Polygon is not a closed, convex ring with unit normals
	pointing inward, cannot hold a ball of this radius along every side, or has
	malformed Panels. Call once when building a Court, as validateBounds.
]]
function Module.validatePolygon(polygon: Polygon, radius: number)
	if not isPositiveFinite(radius) then
		error(`Ball radius must be a positive finite number, got {radius}`)
	end
	local count = #polygon
	if count < 3 then
		error(`A Polygon needs at least 3 sides, got {count}`)
	end

	for index, segment in polygon do
		local isFiniteSide = isFiniteVector(segment.Start)
			and isFiniteVector(segment.End)
			and isFiniteVector(segment.Tangent)
			and isFiniteVector(segment.Normal)
			and isPositiveFinite(segment.Length)
		if not isFiniteSide then
			error(`Side {index} of the Polygon needs finite ends, directions and length`)
		end
		local along = segment.End - segment.Start
		local isConsistent = math.abs(along.Magnitude - segment.Length) <= GEOMETRY_SLACK
			and (along - segment.Tangent * segment.Length).Magnitude <= GEOMETRY_SLACK
			and math.abs(segment.Normal.Magnitude - 1) <= GEOMETRY_SLACK
			and math.abs(segment.Normal:Dot(segment.Tangent)) <= GEOMETRY_SLACK
		if not isConsistent then
			error(`Side {index} of the Polygon needs a Tangent, Normal and Length that match its ends`)
		end
		-- Depth ~= Depth catches NaN, which passes every range check
		if segment.Depth ~= segment.Depth or segment.Depth < 0 or segment.Depth == math.huge then
			error(`Side {index} of the Polygon needs a finite Depth of at least 0, got {segment.Depth}`)
		end
		if (polygon[index % count + 1].Start - segment.End).Magnitude > GEOMETRY_SLACK then
			error(`Side {index} of the Polygon must end where the next side starts`)
		end
	end

	-- Every corner on the inner side of every line, with a real turn at each
	-- corner, is a convex ring with its normals inward. A straight corner would
	-- leave two neighbors' touch lines parallel
	for index, segment in polygon do
		for _, other in polygon do
			if getHeight(segment, other.Start) < -GEOMETRY_SLACK then
				error(`The Polygon must be convex with every Normal pointing inward (side {index})`)
			end
		end
		if segment.Tangent:Dot(polygon[index % count + 1].Normal) > -GEOMETRY_SLACK then
			error(`The Polygon must turn inward at the end of side {index}`)
		end
	end

	for index, segment in polygon do
		local reachLow, reachHigh = getSegmentReach(polygon, index, radius)
		if not (reachHigh - reachLow > 0) then
			error(`Side {index} of the Polygon is too short for a ball of radius {radius}`)
		end
		validatePanels(segment.Panels, `side {index}`, reachLow, reachHigh)
	end
end

--[[
	A copy of the Polygon that shares nothing with the original, Panels
	included, as copyBounds.
]]
function Module.copyPolygon(polygon: Polygon): Polygon
	local copy: Polygon = table.create(#polygon)
	for index, segment in polygon do
		local panels: { Panel } = table.create(#segment.Panels)
		for panelIndex, panel in segment.Panels do
			panels[panelIndex] = table.clone(panel)
		end
		local segmentCopy = table.clone(segment)
		segmentCopy.Panels = panels
		copy[index] = segmentCopy
	end
	return copy
end

--[[
	Gives one Panel of a side (counting from 1 at the side's Start) this
	behavior. Returns false and changes nothing if there is no such side or
	Panel.
]]
function Module.setPolygonPanelBehavior(polygon: Polygon, side: number, index: number, behavior: PanelBehavior): boolean
	local segment = polygon[side]
	local panel = if segment ~= nil then segment.Panels[index] else nil
	if panel == nil then
		return false
	end
	panel.Behavior = behavior
	return true
end

--[[
	Moves the ball forward by dt seconds in place and returns what it touched,
	in order, as step does for the rectangle, for any convex Polygon. A
	ricochet mirrors the velocity across the side's Normal. Gaps, Misses, the
	ball's stop after a Miss, the return from a gap and the bounce slowdown
	work as in step, and on a rectangle the two give the same course.

	At a corner the sides the ball reaches mirror it one after another, the one
	it closes on fastest first, each only if the ball still heads into it; on
	an angled corner the first can already turn it away from the second, which
	then gives no event. If it then heads out through a Miss Panel it enters
	that gap (the one it leaves fastest), and every side that mirrored it
	reports a Bounce. Otherwise a side with a Wall Panel that mirrored it
	reports a WallHit, and when several did, only the one it closed on fastest
	does. Ties go to the lower index; the rectangle rule breaks them by naming
	Far and Near first instead, which only matters for a corner between two
	Walls or two gaps, which no Layout has.
]]
function Module.stepPolygon(state: State, dt: number, polygon: Polygon, rules: Rules): { PolygonEvent }
	if not isFinite(dt) or dt < 0 then
		error(`Step time must be a finite number of at least 0, got {dt}`)
	end

	local radius = rules.Radius
	local events: { PolygonEvent }? = nil
	local remaining = dt
	local elapsed = 0

	for _ = 1, MAX_EVENTS_PER_STEP do
		local position = state.Position
		local velocity = state.Velocity

		local gapSide = getGapSide(position, velocity, polygon, radius)
		if gapSide ~= nil then
			local segment = polygon[gapSide]
			local panelIndex = findPanel(segment.Panels, getAlongSegment(segment, position))
			local panel = segment.Panels[panelIndex]
			local acrossVelocity = velocity:Dot(segment.Normal)
			if acrossVelocity == 0 then
				return events or NO_POLYGON_EVENTS
			end

			local isOutward = acrossVelocity < 0
			local passHeight = -(segment.Depth + radius)
			local targetHeight = if isOutward then passHeight else radius
			local height = getHeight(segment, position)
			local timeToTarget = math.max((targetHeight - height) / acrossVelocity, 0)
			local travel = math.min(timeToTarget, remaining)

			-- Held over the Panel it entered by and just inside the neighbors'
			-- touch lines, as in step
			local reachLow, reachHigh = getSegmentReach(polygon, gapSide, radius)
			local low = math.max(panel.Min, reachLow) + PANEL_EDGE_SLACK
			local high = math.min(panel.Max, reachHigh) - PANEL_EDGE_SLACK
			local moved = getAlongSegment(segment, position) + velocity:Dot(segment.Tangent) * travel
			local along = math.min(math.max(moved, low), high)

			if timeToTarget > remaining then
				state.Position = toSegmentPoint(segment, along, height + acrossVelocity * remaining)
				return events or NO_POLYGON_EVENTS
			end

			remaining -= timeToTarget
			elapsed += timeToTarget
			if isOutward then
				local missEvents = events or {}
				events = missEvents
				state.Position = toSegmentPoint(segment, along, passHeight)
				state.Velocity = Vector2.zero
				table.insert(missEvents, {
					Kind = "Miss",
					Side = gapSide,
					Panel = panelIndex,
					Time = elapsed,
					Position = state.Position,
					Velocity = Vector2.zero,
				})
				return missEvents
			end
			state.Position = toSegmentPoint(segment, along, radius)
			continue
		end

		local timeToHit = math.huge
		for _, segment in polygon do
			local closing = -velocity:Dot(segment.Normal)
			if closing > 0 then
				timeToHit = math.min(timeToHit, math.max((getHeight(segment, position) - radius) / closing, 0))
			end
		end

		if timeToHit > remaining then
			state.Position = keepInside(polygon, position + velocity * remaining, radius)
			return events or NO_POLYGON_EVENTS
		end

		remaining -= timeToHit
		elapsed += timeToHit

		-- Snapped onto every side it reaches, so rounding never carries it past
		local hitPosition = keepInside(polygon, position + velocity * timeToHit, radius)
		local contacts: { Contact } = {}
		for index, segment in polygon do
			local closing = -velocity:Dot(segment.Normal)
			if closing > 0 then
				local timeToSide = math.max((getHeight(segment, position) - radius) / closing, 0)
				if timeToSide <= timeToHit + CORNER_TIME_SECONDS then
					hitPosition += segment.Normal * (radius - getHeight(segment, hitPosition))
					table.insert(contacts, {
						Side = index,
						Panel = 0,
						Behavior = "Reflect",
						Closing = closing,
					})
				end
			end
		end
		table.sort(contacts, function(first: Contact, second: Contact): boolean
			if first.Closing ~= second.Closing then
				return first.Closing > second.Closing
			end
			return first.Side < second.Side
		end)

		local newVelocity = velocity
		local bounced: { Contact } = {}
		for _, contact in contacts do
			local segment = polygon[contact.Side]
			-- Read once the ball sits on every side it reaches, so a corner is the
			-- outer Panel
			contact.Panel = findPanel(segment.Panels, getAlongSegment(segment, hitPosition))
			contact.Behavior = segment.Panels[contact.Panel].Behavior
			local across = newVelocity:Dot(segment.Normal)
			if contact.Behavior ~= "Miss" and across < 0 then
				newVelocity -= segment.Normal * (2 * across)
				table.insert(bounced, contact)
			end
		end

		local entersGap = false
		local gapSpeed = 0
		for _, contact in contacts do
			local outwardSpeed = -newVelocity:Dot(polygon[contact.Side].Normal)
			if contact.Behavior == "Miss" and outwardSpeed > gapSpeed then
				entersGap = true
				gapSpeed = outwardSpeed
			end
		end

		if #bounced > 0 then
			newVelocity = slowAfterBounce(newVelocity, rules)
		end

		-- bounced is in order of closing speed, so the first Wall is the hardest hit
		local wallHit: Contact? = nil
		if not entersGap then
			for _, contact in bounced do
				if contact.Behavior == "Wall" then
					wallHit = contact
					break
				end
			end
		end

		local hitEvents = events or {}
		events = hitEvents
		for _, contact in bounced do
			table.insert(hitEvents, {
				Kind = if contact == wallHit then "WallHit" else "Bounce",
				Side = contact.Side,
				Panel = contact.Panel,
				Time = elapsed,
				Position = hitPosition,
				Velocity = newVelocity,
			})
		end

		-- A ball entering a gap is carried through it by the next pass of the loop
		state.Position = hitPosition
		state.Velocity = newVelocity
	end

	return events or NO_POLYGON_EVENTS
end

return Module
