--!strict

--[[
	Turns what the Player points at into a flat direction on the Court floor,
	for the strike and dash requests. Nothing here raycasts against the world,
	so a wall or part between the camera and the cursor can never move the aim.
]]

-- Shortest flat length, and ray slope, treated as pointing somewhere
local MIN_FLAT_LENGTH = 1e-3
local MIN_RAY_SLOPE = 1e-4

local Module = {}

-- Unit direction along the floor, or nil if the vector is nearly vertical
function Module.flatten(vector: Vector3): Vector3?
	local flat = Vector3.new(vector.X, 0, vector.Z)
	local length = flat.Magnitude
	-- Written as not (>=) so a NaN length is rejected too
	if not (length >= MIN_FLAT_LENGTH) then
		return nil
	end
	return flat / length
end

--[[
	Direction from `origin` to where the ray crosses the horizontal plane
	through `origin`. A ray that never reaches the plane (a cursor above the
	horizon) falls back to its own flat direction, so a click is never lost.
]]
function Module.fromRay(ray: Ray, origin: Vector3): Vector3?
	local direction = ray.Direction
	if math.abs(direction.Y) > MIN_RAY_SLOPE then
		local distance = (origin.Y - ray.Origin.Y) / direction.Y
		if distance > 0 then
			local toPoint = Module.flatten(ray.Origin + direction * distance - origin)
			if toPoint ~= nil then
				return toPoint
			end
		end
	end

	return Module.flatten(direction)
end

return Module
