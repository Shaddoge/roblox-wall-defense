--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local AbilityBorder = require(script.Parent.AbilityBorder)
local AbilityIcon = require(script.Parent.AbilityIcon)
local AbilityUiConfig = require(script.Parent.AbilityUiConfig)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

export type State = "Ready" | "Cooldown" | "Unavailable" | "Charging" | "Pending" | "Active" | "Released"
export type Status = { State: State, Progress: number, Text: string }
export type Metrics = {
	VisualSize: number,
	TargetSize: number,
	Width: number,
	Height: number,
	LineHeight: number,
	FontSize: number,
	BadgeSize: number,
}
export type Definition = {
	Name: string,
	Accent: Color3,
	Icon: string,
	ActiveIcon: string,
	Geometry: AbilityIcon.Kind,
}
export type Props = {
	Definition: Definition,
	Metrics: Fusion.UsedAs<Metrics>,
	Circular: Fusion.UsedAs<boolean>,
	Position: Fusion.UsedAs<UDim2>,
	AnchorPoint: Fusion.UsedAs<Vector2>,
	BadgeText: Fusion.UsedAs<string>,
	BadgeImage: Fusion.UsedAs<string>,
	OnActivated: (() -> ())?,
}
export type AbilitySlot = { Root: Frame, update: (status: Status) -> () }

local Module = {}

function Module.new(scope: Fusion.Scope<typeof(Fusion)>, props: Props): AbilitySlot
	local definition = props.Definition
	local state = scope:Value("Unavailable" :: State)
	local progress = scope:Value(0)
	local image = scope:Computed(function(use)
		return if use(state) == "Active" and definition.ActiveIcon ~= "" then definition.ActiveIcon else definition.Icon
	end)
	local opacity = scope:Computed(function(use)
		local current = use(state)
		return if current == "Ready" or current == "Active" or current == "Released" then 0 else 0.6
	end)
	local borderColor = scope:Computed(function(use)
		return if use(state) == "Unavailable" then AbilityUiConfig.Muted else definition.Accent
	end)
	local scale = scope:New("UIScale")({ Scale = 1 }) :: UIScale
	local pulse: Tween? = nil
	local function stopPulse()
		if pulse then
			pulse:Cancel()
			pulse = nil
		end
		scale.Scale = 1
	end
	local function playPulse()
		stopPulse()
		if GuiService.ReducedMotionEnabled then
			return
		end
		pulse = TweenService:Create(
			scale,
			TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
			{ Scale = 1.06 }
		)
		pulse:Play()
	end
	table.insert(scope, stopPulse)
	table.insert(scope, GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(stopPulse))
	local well = scope:New("Frame")({
		Name = "Well",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = scope:Computed(function(use)
			local size = use(props.Metrics).VisualSize
			return UDim2.fromOffset(size, size)
		end),
		BackgroundColor3 = AbilityUiConfig.Background,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		[Children] = {
			scale,
			scope:New("UICorner")({
				CornerRadius = scope:Computed(function(use)
					return if use(props.Circular) then UDim.new(0.5, 0) else UDim.new(0.15, 0)
				end),
			}),
			AbilityBorder.new(scope, props.Circular, progress, borderColor),
			scope:New("ImageLabel")({
				Name = "Illustration",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.8, 0.8),
				BackgroundTransparency = 1,
				Image = image,
				ImageTransparency = opacity,
				ScaleType = Enum.ScaleType.Fit,
			}),
			scope:New("Frame")({
				Name = "GeometricIcon",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.78, 0.78),
				BackgroundTransparency = 1,
				Visible = scope:Computed(function(use)
					return use(image) == ""
				end),
				[Children] = AbilityIcon.new(scope, definition.Geometry, opacity),
			}),
			scope:New("Frame")({
				Name = "InputBadge",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(1, 0),
				Size = scope:Computed(function(use)
					local size = use(props.Metrics).BadgeSize
					return UDim2.fromOffset(size, size)
				end),
				Visible = scope:Computed(function(use)
					return use(props.BadgeText) ~= "" or use(props.BadgeImage) ~= ""
				end),
				BackgroundColor3 = AbilityUiConfig.Text,
				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					scope:New("TextLabel")({
						Name = "Key",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Text = props.BadgeText,
						TextSize = scope:Computed(function(use)
							return use(props.Metrics).FontSize
						end),
						TextColor3 = AbilityUiConfig.Background,
						FontFace = Font.fromEnum(Enum.Font.GothamBold),
					}),
					scope:New("ImageLabel")({
						Name = "Glyph",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(0.85, 0.85),
						BackgroundTransparency = 1,
						Image = props.BadgeImage,
					}),
				},
			}),
		},
	})
	local button = scope:New("TextButton")({
		Name = "Activation",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = scope:Computed(function(use)
			local size = use(props.Metrics).TargetSize
			return UDim2.fromOffset(size, size)
		end),
		BackgroundTransparency = 1,
		Text = "",
		Active = true,
		Selectable = false,
		AutoButtonColor = false,
		[OnEvent("Activated")] = function()
			if props.OnActivated then
				props.OnActivated()
			end
		end,
		[Children] = well,
	})
	local root = scope:New("Frame")({
		Name = definition.Name:gsub(" ", ""),
		AnchorPoint = props.AnchorPoint,
		Position = props.Position,
		Size = scope:Computed(function(use)
			local metrics = use(props.Metrics)
			return UDim2.fromOffset(metrics.Width, metrics.Height)
		end),
		BackgroundTransparency = 1,
		[Children] = button,
	}) :: Frame
	local previous: State = "Unavailable"
	local readyPulsePending = false
	root:SetAttribute("AbilityState", previous)
	return {
		Root = root,
		update = function(status: Status)
			if status.State == "Charging" and status.Progress < 1 then
				readyPulsePending = true
			end
			if status.State ~= previous then
				if
					(status.State == "Ready" and (previous == "Cooldown" or readyPulsePending))
					or status.State == "Released"
					or status.State == "Pending"
				then
					playPulse()
					if status.State == "Ready" then
						readyPulsePending = false
					end
				else
					stopPulse()
				end
				previous = status.State
				root:SetAttribute("AbilityState", status.State)
			end
			state:set(status.State)
			progress:set(math.clamp(status.Progress, 0, 1))
		end,
	}
end

return Module
