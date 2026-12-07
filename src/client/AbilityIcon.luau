--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local Children = Fusion.Children

export type Kind = "Dash" | "PowerStrike"
type Shape = {
	Name: string,
	Position: Vector2,
	Size: Vector2,
	Color: Color3,
	Rotation: number?,
	Round: boolean?,
}

local Module = {}

function Module.new(scope: Fusion.Scope<typeof(Fusion)>, kind: Kind, opacity: Fusion.UsedAs<number>): Frame
	local shapes: { Instance } = {}
	local function add(shape: Shape)
		table.insert(
			shapes,
			scope:New("Frame")({
				Name = shape.Name,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(shape.Position.X, shape.Position.Y),
				Size = UDim2.fromScale(shape.Size.X, shape.Size.Y),
				Rotation = shape.Rotation or 0,
				BackgroundColor3 = shape.Color,
				BackgroundTransparency = opacity,
				BorderSizePixel = 0,
				[Children] = if shape.Round then scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) else nil,
			})
		)
	end
	if kind == "Dash" then
		for _, layer in
			{
				{ Color = Color3.fromHex("2187B9"), Width = 0.48, Height = 0.20 },
				{ Color = Color3.fromHex("32B8E7"), Width = 0.43, Height = 0.13 },
			}
		do
			for _, x in { 0.26, 0.65 } do
				for _, direction in { -1, 1 } do
					add({
						Name = "Chevron",
						Position = Vector2.new(x, 0.5 + direction * 0.15),
						Size = Vector2.new(layer.Width, layer.Height),
						Color = layer.Color,
						Rotation = -direction * 45,
					})
				end
			end
		end
		add({
			Name = "Highlight",
			Position = Vector2.new(0.64, 0.32),
			Size = Vector2.new(0.32, 0.035),
			Color = Color3.fromHex("7AE3FF"),
			Rotation = 45,
		})
	else
		local outline = Color3.fromHex("B67A22")
		for index = 0, 11 do
			if index == 0 or index == 6 then
				continue
			end
			local angle = index * math.pi / 6
			local position = Vector2.new(0.5 + math.cos(angle) * 0.40, 0.5 + math.sin(angle) * 0.40)
			for _, layer in
				{
					{ Color = outline, Size = Vector2.new(0.18, 0.085) },
					{ Color = Color3.fromHex("E7A62B"), Size = Vector2.new(0.16, 0.055) },
				}
			do
				add({
					Name = "ContainmentSegment",
					Position = position,
					Size = layer.Size,
					Color = layer.Color,
					Rotation = math.deg(angle) + 90,
				})
			end
		end
		for _, layer in
			{
				{ Color = outline, Size = 0.59 },
				{ Color = Color3.fromHex("FFCE4E"), Size = 0.51 },
			}
		do
			add({
				Name = "EnergyBall",
				Position = Vector2.new(0.5, 0.5),
				Size = Vector2.new(layer.Size, layer.Size),
				Color = layer.Color,
				Round = true,
			})
		end
		add({
			Name = "Highlight",
			Position = Vector2.new(0.41, 0.40),
			Size = Vector2.new(0.17, 0.17),
			Color = Color3.fromHex("FFF0B5"),
			Round = true,
		})
		for _, x in { 0.10, 0.90 } do
			add({
				Name = "CaptureOutline",
				Position = Vector2.new(x, 0.5),
				Size = Vector2.new(0.17, 0.25),
				Color = outline,
				Round = true,
			})
			add({
				Name = "CaptureElement",
				Position = Vector2.new(x, 0.5),
				Size = Vector2.new(0.13, 0.21),
				Color = Color3.fromHex("FFE6A4"),
				Round = true,
			})
		end
	end
	return scope:New("Frame")({
		Name = kind,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Children] = shapes,
	}) :: Frame
end

return Module
