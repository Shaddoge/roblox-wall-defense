--!strict

--[[
	The geometry of an Arena Layout: a closed convex ring of sides that alternate
	between a Wall a Participant defends and a neutral wall, with one Territory
	behind each Wall. Pure data and math with no Instances or requires, so the
	server's Court, the client and a Lune script generate the same shapes from the
	same config. All lengths are studs, in Court space: X is the Court's X and the
	Vector2's Y is its Z.

	Seat 1's Wall is the +Z side (the Near side of the old Courts). Sides and
	seats then run clockwise seen from above, which is increasing angle in
	atan2(Z, X) because Z grows toward the viewer's bottom edge.
]]

export type Shape = "Rectangle" | "Polygon"

export type LayoutConfig = {
	-- Seats, and so Walls and Territories; a Rectangle has exactly 2
	Participants: number,
	-- A Rectangle has opposite Walls and neutral walls on the long sides. A
	-- Polygon is regular with 2 * Participants sides, so its Walls and neutral
	-- walls have the same width.
	Shape: Shape,
	WallWidth: number,
	-- A Rectangle's long side, which sets the distance between the two Walls
	NeutralWallWidth: number,
	-- How far a Territory reaches in from its Wall
	TerritoryDepth: number,
	-- Width of the Territory's front edge; the rear edge is the Wall's width
	TerritoryFrontWidth: number,
}

export type SideKind = "Wall" | "Neutral"

export type Side = {
	-- "Wall1", "Wall2", ... for Walls and "Neutral1", ... for neutral walls,
	-- numbered in clockwise order from seat 1
	Id: string,
	Kind: SideKind,
	-- 1 to SideCount; also the position in Layout.Sides
	Index: number,
	-- The seat that defends a Wall; nil for a neutral wall
	Seat: number?,
	-- The corners it runs between, in clockwise order
	Start: Vector2,
	End: Vector2,
	Center: Vector2,
	-- Unit vector into the Arena, perpendicular to the side
	Normal: Vector2,
	-- Unit vector from Start to End
	Tangent: Vector2,
	Length: number,
}

export type Territory = {
	-- "Territory1", ...: the seat's Territory
	Id: string,
	Seat: number,
	-- The Wall behind the Territory
	Side: Side,
	-- Clockwise: the Wall's Start and End, then the front edge's end and start
	Corners: { Vector2 },
	Depth: number,
	-- Where the Participant starts, at the middle of the Territory's depth
	Spawn: Vector2,
	-- Unit vector the Participant faces at the start (the Wall's Normal)
	Facing: Vector2,
}

export type Layout = {
	Participants: number,
	Shape: Shape,
	SideCount: number,
	-- Clockwise, the Side at index 1 being seat 1's Wall; Walls and neutral
	-- walls alternate, so odd indexes are Walls
	Sides: { Side },
	Territories: { Territory },
	-- Where a Round's Ball starts
	Center: Vector2,
	-- Distance from the center to a corner of a Polygon, nil for a Rectangle
	Circumradius: number?,
	-- Distance from the center to the middle of the nearest side
	Inradius: number,
}

local Module = {}

local function isPositiveFinite(value: number): boolean
	-- value ~= value catches NaN, which passes every range check
	return value == value and value > 0 and value < math.huge
end

local function requirePositive(value: number, name: string)
	if not isPositiveFinite(value) then
		error(`Arena Layout {name} must be a positive finite number, got {value}`)
	end
end

local function validate(config: LayoutConfig)
	local participants = config.Participants
	-- participants ~= participants catches NaN, which passes every range check
	if participants ~= participants or participants % 1 ~= 0 then
		error(`Arena Layout Participants must be a whole number, got {participants}`)
	end
	requirePositive(config.WallWidth, "WallWidth")
	requirePositive(config.NeutralWallWidth, "NeutralWallWidth")
	requirePositive(config.TerritoryDepth, "TerritoryDepth")
	requirePositive(config.TerritoryFrontWidth, "TerritoryFrontWidth")

	if config.Shape == "Rectangle" then
		if participants ~= 2 then
			error(`Arena Layout Rectangle needs exactly 2 Participants, got {participants}`)
		end
		-- The two Territories must not overlap
		if config.TerritoryDepth * 2 > config.NeutralWallWidth then
			error("Arena Layout TerritoryDepth is more than half of NeutralWallWidth")
		end
	elseif config.Shape == "Polygon" then
		if participants < 3 then
			error(`Arena Layout Polygon needs at least 3 Participants, got {participants}`)
		end
		if config.WallWidth ~= config.NeutralWallWidth then
			error("Arena Layout Polygon needs WallWidth equal to NeutralWallWidth")
		end
		local inradius = config.WallWidth / (2 * math.tan(math.pi / (participants * 2)))
		-- A front edge at or past the center would cross the opposite Territory
		if config.TerritoryDepth >= inradius then
			error(`Arena Layout TerritoryDepth {config.TerritoryDepth} must be below {inradius}`)
		end
	else
		error(`Arena Layout Shape must be "Rectangle" or "Polygon", got {config.Shape}`)
	end
end

local function cornersOfRectangle(config: LayoutConfig): { Vector2 }
	local halfWidth = config.WallWidth / 2
	local halfLength = config.NeutralWallWidth / 2
	-- Clockwise from the start of the +Z Wall, which is seat 1's
	return {
		Vector2.new(halfWidth, halfLength),
		Vector2.new(-halfWidth, halfLength),
		Vector2.new(-halfWidth, -halfLength),
		Vector2.new(halfWidth, -halfLength),
	}
end

local function cornersOfPolygon(config: LayoutConfig): ({ Vector2 }, number)
	local sideCount = config.Participants * 2
	local halfStep = math.pi / sideCount
	local circumradius = config.WallWidth / (2 * math.sin(halfStep))
	local corners = table.create(sideCount)
	for index = 1, sideCount do
		-- Side 1 faces +Z (angle pi / 2) and starts half a side earlier; each
		-- side is 2 * halfStep clockwise from the last
		local angle = math.pi / 2 + (index - 1) * 2 * halfStep - halfStep
		table.insert(corners, Vector2.new(math.cos(angle), math.sin(angle)) * circumradius)
	end
	return corners, circumradius
end

--[[
	Builds a Layout from its config. Errors, naming the field, if the config is
	invalid, so a bad number in WallDefenseConfig fails when the server starts.
]]
function Module.generate(config: LayoutConfig): Layout
	validate(config)

	local corners: { Vector2 }
	local circumradius: number? = nil
	if config.Shape == "Rectangle" then
		corners = cornersOfRectangle(config)
	else
		corners, circumradius = cornersOfPolygon(config)
	end

	local sideCount = #corners
	local sides: { Side } = table.create(sideCount)
	local territories: { Territory } = table.create(config.Participants)
	local inradius = math.huge

	for index = 1, sideCount do
		local startCorner = corners[index]
		local endCorner = corners[index % sideCount + 1]
		local along = endCorner - startCorner
		local length = along.Magnitude
		local tangent = along / length
		-- Travel is clockwise seen from above, so the Arena is on the side the
		-- tangent (x, z) turns toward: (-z, x)
		local normal = Vector2.new(-tangent.Y, tangent.X)
		local center = (startCorner + endCorner) / 2

		local isWall = index % 2 == 1
		local number = (index + 1) // 2
		local side: Side = {
			Id = if isWall then `Wall{number}` else `Neutral{number}`,
			Kind = if isWall then "Wall" else "Neutral",
			Index = index,
			Seat = if isWall then number else nil,
			Start = startCorner,
			End = endCorner,
			Center = center,
			Normal = normal,
			Tangent = tangent,
			Length = length,
		}
		sides[index] = side
		inradius = math.min(inradius, math.abs(center:Dot(normal)))

		if isWall then
			local frontCenter = center + normal * config.TerritoryDepth
			local halfFront = tangent * (config.TerritoryFrontWidth / 2)
			territories[number] = {
				Id = `Territory{number}`,
				Seat = number,
				Side = side,
				Corners = {
					startCorner,
					endCorner,
					frontCenter + halfFront,
					frontCenter - halfFront,
				},
				Depth = config.TerritoryDepth,
				Spawn = center + normal * (config.TerritoryDepth / 2),
				Facing = normal,
			}
		end
	end

	return {
		Participants = config.Participants,
		Shape = config.Shape,
		SideCount = sideCount,
		Sides = sides,
		Territories = territories,
		Center = Vector2.zero,
		Circumradius = circumradius,
		Inradius = inradius,
	}
end

--[[
	Where a side splits into `count` equal Panels: count + 1 distances in studs
	from its Start, from 0 to its Length. The Court's Panels and the builder's
	Panel parts both come from this, so they always line up.
]]
function Module.panelEdges(side: Side, count: number): { number }
	if count ~= count or count < 1 or count % 1 ~= 0 then
		error(`Arena Layout Panel count must be a whole number of at least 1, got {count}`)
	end

	local edges = table.create(count + 1)
	for index = 0, count do
		table.insert(edges, side.Length * index / count)
	end
	return edges
end

--[[
	The footprint of a side drawn as a solid wall of the given thickness standing
	outside the side's line, so the ball's reflecting face is the Layout's own
	line. Returns the middle of the footprint and its length along the side. Each
	end is lengthened by thickness * tan(half the turn at that corner), so
	neighboring walls meet with no gap and none reaches inside the Arena.
]]
function Module.wallFootprint(layout: Layout, sideIndex: number, thickness: number): (Vector2, number)
	local sideCount = layout.SideCount
	local side = layout.Sides[sideIndex]
	local previous = layout.Sides[(sideIndex - 2) % sideCount + 1]
	local following = layout.Sides[sideIndex % sideCount + 1]

	-- The turn at a corner is the angle between the two tangents
	local function extension(from: Vector2, to: Vector2): number
		local turn = math.atan2(from.X * to.Y - from.Y * to.X, from:Dot(to))
		return thickness * math.tan(math.abs(turn) / 2)
	end

	local startExtension = extension(previous.Tangent, side.Tangent)
	local endExtension = extension(side.Tangent, following.Tangent)
	local length = side.Length + startExtension + endExtension
	local middle = side.Center + side.Tangent * ((endExtension - startExtension) / 2)
	return middle - side.Normal * (thickness / 2), length
end

return Module
