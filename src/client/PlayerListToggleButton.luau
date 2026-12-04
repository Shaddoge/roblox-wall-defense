--!strict

--[[
	The round top bar button with a player icon that shows and hides the
	player list. While the list is shown, its background lightens and a white
	border appears.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local PlayerListTheme = require(script.Parent.PlayerListTheme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

export type Props = {
	IsSelected: Fusion.UsedAs<boolean>,
	OnActivated: () -> (),
}

local Module = {}

-- A head and shoulders, drawn so the template needs no image asset
local function createDrawnIcon(scope: Fusion.Scope<typeof(Fusion)>)
	return scope:New("Frame")({
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1,

		[Children] = {
			scope:New("Frame")({
				Name = "Head",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(10, 10),
				BackgroundColor3 = PlayerListTheme.IconColor,

				[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
			}),
			scope:New("Frame")({
				Name = "Shoulders",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.fromOffset(20, 9),
				BackgroundColor3 = PlayerListTheme.IconColor,

				[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(0, 5) }),
			}),
		},
	})
end

local function createIcon(scope: Fusion.Scope<typeof(Fusion)>)
	local image = PlayerListTheme.IconImage
	if image == nil then
		return createDrawnIcon(scope)
	end

	return scope:New("ImageLabel")({
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.6, 0.6),
		BackgroundTransparency = 1,
		Image = image,
		ImageColor3 = PlayerListTheme.IconColor,
	})
end

function Module.new(scope: Fusion.Scope<typeof(Fusion)>, props: Props): ImageButton
	local size = PlayerListTheme.ToggleButtonSize

	return scope:New("ImageButton")({
		Name = "PlayerListButton",
		-- Right end of the top bar, away from Roblox's buttons on the left
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = scope:Computed(function(use)
			return if use(props.IsSelected)
				then PlayerListTheme.ToggleButtonSelectedColor
				else PlayerListTheme.ToggleButtonColor
		end),
		BackgroundTransparency = PlayerListTheme.ToggleButtonTransparency,
		AutoButtonColor = true,

		[OnEvent("Activated")] = props.OnActivated,

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
			scope:New("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = PlayerListTheme.ToggleButtonBorderColor,
				Thickness = 2,
				Enabled = props.IsSelected,
			}),
			createIcon(scope),
		},
	}) :: ImageButton
end

return Module
