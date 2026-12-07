--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local SEGMENTS = 40

local function pointAt(fraction: number, circular: boolean): Vector2
	if circular then
		local angle = fraction * math.pi * 2 - math.pi / 2
		return Vector2.new(0.5 + math.cos(angle) * 0.5, 0.5 + math.sin(angle) * 0.5)
	end
	local radius = 0.15
	local straight = 1 - radius * 2
	local quarter = straight + math.pi * radius / 2
	local distance = fraction * 4 * quarter
	local side = math.floor(distance / quarter)
	local along = distance % quarter
	local point
	if along < straight then
		point = Vector2.new(radius + along, 0)
	else
		local angle = (along - straight) / radius - math.pi / 2
		point = Vector2.new(1 - radius + math.cos(angle) * radius, radius + math.sin(angle) * radius)
	end
	local angle = side * math.pi / 2
	local centered = point - Vector2.new(0.5, 0.5)
	return Vector2.new(
		0.5 + centered.X * math.cos(angle) - centered.Y * math.sin(angle),
		0.5 + centered.X * math.sin(angle) + centered.Y * math.cos(angle)
	)
end

local Module = {}

function Module.new(
	scope: Fusion.Scope<typeof(Fusion)>,
	circular: Fusion.UsedAs<boolean>,
	progress: Fusion.UsedAs<number>,
	accent: Fusion.UsedAs<Color3>
): { Instance }
	local segments: { Instance } = {}
	for index = 1, SEGMENTS do
		local geometry = scope:Computed(function(use)
			local start = pointAt((index - 1) / SEGMENTS, use(circular))
			local finish = pointAt(index / SEGMENTS, use(circular))
			return { Center = (start + finish) / 2, Delta = finish - start }
		end)
		table.insert(
			segments,
			scope:New("Frame")({
				Name = "BorderSegment",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = scope:Computed(function(use)
					local center = use(geometry).Center
					return UDim2.fromScale(center.X, center.Y)
				end),
				Size = scope:Computed(function(use)
					return UDim2.new(use(geometry).Delta.Magnitude, 1, 0, 3)
				end),
				Rotation = scope:Computed(function(use)
					local delta = use(geometry).Delta
					return math.deg(math.atan2(delta.Y, delta.X))
				end),
				BackgroundColor3 = accent,
				BackgroundTransparency = scope:Computed(function(use)
					return if index / SEGMENTS <= use(progress) then 0 else 0.85
				end),
				BorderSizePixel = 0,
			})
		)
	end
	return segments
end

return Module
