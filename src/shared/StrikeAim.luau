--!strict

--[[
	Which directions a strike may send the ball, in Court space (X is the
	Court's X and Y its Z, as in BallSimulation). In a 1v1 Court a strike must
	keep a minimum share of its speed toward the opposing Territory, so a
	sideways strike cannot bounce between the side walls for ever. The cone is
	set by the Territory the Player owns, never by where their character or
	camera faces, and is applied once, when a strike is resolved.

	Pure math, shared so the client's predicted strike and the server's real
	one pick the same direction.
]]

-- A direction the Player may strike in: the unit vector toward the opponent
-- and the least the strike's unit direction may point along it (the cosine of
-- the cone's half angle)
export type AimRule = {
	Forward: Vector2,
	MinForward: number,
}

local MIN_DIRECTION_LENGTH = 1e-4

local Module = {}

local function isFinite(value: number): boolean
	-- value ~= value catches NaN, which passes every range check
	return value == value and value ~= math.huge and value ~= -math.huge
end

--[[
	The rule for a cone of `halfAngleDegrees` either side of `forward` (a unit
	vector). Nil when the angle is 180 or more, since every direction is then
	allowed.
]]
function Module.newRule(forward: Vector2, halfAngleDegrees: number): AimRule?
	if halfAngleDegrees >= 180 then
		return nil
	end
	return { Forward = forward, MinForward = math.cos(math.rad(halfAngleDegrees)) }
end

--[[
	The unit direction a strike requested in `direction` goes in. With no rule,
	the request as it is. With one, a request inside the cone is kept and any
	other is moved to the nearest edge of the cone on its own side; one exactly
	behind the Player (no side) goes to the Player's right-hand edge. The
	outgoing speed is the caller's, so it is unchanged. Returns nil for a
	direction that is not finite or has no length.
]]
function Module.resolve(direction: Vector2, rule: AimRule?): Vector2?
	if not isFinite(direction.X) or not isFinite(direction.Y) then
		return nil
	end
	-- Finite components can still overflow the length, and Unit then gives NaN
	local length = direction.Magnitude
	if length < MIN_DIRECTION_LENGTH or not isFinite(length) then
		return nil
	end

	local unit = direction / length
	if rule == nil or unit:Dot(rule.Forward) >= rule.MinForward then
		return unit
	end

	-- The Player's right: Court -Z faces to +X, +Z faces to -X
	local right = Vector2.new(-rule.Forward.Y, rule.Forward.X)
	local side = if unit:Dot(right) < 0 then -1 else 1
	local sideways = math.sqrt(math.max(1 - rule.MinForward * rule.MinForward, 0))
	return rule.Forward * rule.MinForward + right * (side * sideways)
end

return Module
