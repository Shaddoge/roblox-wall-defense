--!strict

--[[
	Ball motion in a Court's local space: a circle that moves in straight lines
	in X and Z only inside a convex Arena of any number of sides (see Polygon)
	and ricochets off them (slowing toward its base speed at each bounce if a
	strike sped it up and a loss is configured). What it does at a side is set
	per Panel (see Panel). Positions are Vector2s with X as the Court's X and Y
	as its Z. ArenaLayout's sides map onto a Polygon one to one, the 2-Player
	rectangle included as a 4-sided one.

	Pure data and math, with no Instances or globals, so the server's Court and
	the client's visual ball run the same rule. The height is the caller's.
]]

--[[
	What the ball does when it reaches a Panel. Reflect: ricochets. Wall:
	ricochets too, but the event is a WallHit, for a wall that a Player owns.
	Miss: the ball passes the line and the event is a Miss once the whole ball
	is behind the wall (its center a radius past the side's Depth), where it
	stops.
]]
export type PanelBehavior = "Reflect" | "Wall" | "Miss"

--[[
	A section of a side, from Min to Max in studs from the side's Start, with
	its own behavior. A Wall a Player owns can be one Panel across its whole
	length or several side by side, and a Panel that breaks becomes a Miss
	while its neighbors keep reflecting.
]]
export type Panel = {
	Min: number,
	Max: number,
	Behavior: PanelBehavior,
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
	PowerStrikeSpeedMultiplier: number,
	-- Hard limit on any strike
	MaxSpeed: number,
	-- Speed lost at each bounce while above Speed; 0 keeps the speed
	BounceSpeedLoss: number,
}

export type EventKind = "Bounce" | "WallHit" | "Miss"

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
	End being the next one's Start.
]]
export type Polygon = { Segment }

export type Event = {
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

-- sideName reads as "the <sideName>" in errors: "side 3"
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

function Module.powerStrikeSpeed(rules: Rules, baseSpeed: number?): number
	return math.min((baseSpeed or rules.Speed) * rules.PowerStrikeSpeedMultiplier, rules.MaxSpeed)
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

-- The Segment the ball is in the gap of: at or past its touch line, over a
-- Miss Panel, and not heading back in from exactly that line, which is where
-- a ricochet leaves it. Past two lines at once (only possible outside a
-- corner), the one it is deeper past is the gap it entered by; on two lines
-- at once, the one it leaves faster, then the lower index, as step chooses at
-- a corner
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
	malformed Panels. Call once when building a Court, so a bad model fails at
	setup instead of mid-rally.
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
	included, so a later change to one never reaches the other.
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
function Module.setPanelBehavior(polygon: Polygon, side: number, index: number, behavior: PanelBehavior): boolean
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
	in order. A ricochet mirrors the velocity across the side's Normal; a ball
	above rules.Speed also slows by rules.BounceSpeedLoss, once per bounce (a
	corner counts once). Between bounces the speed is constant, so a course is
	a straight line. The ball never ends a step outside the Polygon, however
	large dt is. At a side the Panel under the ball's center decides: it
	ricochets (Reflect, or WallHit for a Wall) or, for a Miss, lets the ball
	through the gap in a straight line, ignoring the other sides and held over
	the Panel it entered by. The Miss is reported, and the ball stopped, once
	its center is a radius past the side's Depth, so calling step again
	changes nothing until it is launched again. A ball sent back from inside
	the gap runs to the line and rejoins the Arena.

	At a corner the sides the ball reaches mirror it one after another, the one
	it closes on fastest first, each only if the ball still heads into it; on
	an angled corner the first can already turn it away from the second, which
	then gives no event. If it then heads out through a Miss Panel it enters
	that gap (the one it leaves fastest), and every side that mirrored it
	reports a Bounce. Otherwise a side with a Wall Panel that mirrored it
	reports a WallHit, and when several did, only the one it closed on fastest
	does. Ties go to the lower index, which only matters for a corner between
	two Walls or two gaps, which no Layout has.
]]
function Module.step(state: State, dt: number, polygon: Polygon, rules: Rules): { Event }
	if not isFinite(dt) or dt < 0 then
		error(`Step time must be a finite number of at least 0, got {dt}`)
	end

	local radius = rules.Radius
	local events: { Event }? = nil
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
				return events or NO_EVENTS
			end

			local isOutward = acrossVelocity < 0
			local passHeight = -(segment.Depth + radius)
			local targetHeight = if isOutward then passHeight else radius
			local height = getHeight(segment, position)
			local timeToTarget = math.max((targetHeight - height) / acrossVelocity, 0)
			local travel = math.min(timeToTarget, remaining)

			-- Held over the Panel it entered by and just inside the neighbors'
			-- touch lines
			local reachLow, reachHigh = getSegmentReach(polygon, gapSide, radius)
			local low = math.max(panel.Min, reachLow) + PANEL_EDGE_SLACK
			local high = math.min(panel.Max, reachHigh) - PANEL_EDGE_SLACK
			local moved = getAlongSegment(segment, position) + velocity:Dot(segment.Tangent) * travel
			local along = math.min(math.max(moved, low), high)

			if timeToTarget > remaining then
				state.Position = toSegmentPoint(segment, along, height + acrossVelocity * remaining)
				return events or NO_EVENTS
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
			return events or NO_EVENTS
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

	return events or NO_EVENTS
end

return Module
