--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Fusion = require(ReplicatedStorage.Packages.fusion)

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
	Placeholder: string,
	ActivePlaceholder: string,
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
	local text = scope:Value("")
	local tint = scope:Computed(function(use)
		local current = use(state)
		return if current == "Ready"
				or current == "Active"
				or current == "Released"
				or current == "Pending"
			then definition.Accent
			else AbilityUiConfig.Muted
	end)
	local image = scope:Computed(function(use)
		return if use(state) == "Active" and definition.ActiveIcon ~= "" then definition.ActiveIcon else definition.Icon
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
		[Children] = {
			scale,
			scope:New("UICorner")({
				CornerRadius = scope:Computed(function(use)
					return if use(props.Circular) then UDim.new(0.5, 0) else UDim.new(0, 12)
				end),
			}),
			scope:New("UIStroke")({ Name = "Accent", Color = tint, Thickness = 2 }),
			scope:New("ImageLabel")({
				Name = "Illustration",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.46),
				Size = UDim2.fromScale(0.8, 0.8),
				BackgroundTransparency = 1,
				Image = image,
				ImageTransparency = scope:Computed(function(use)
					return if use(state) == "Ready"
							or use(state) == "Active"
							or use(state) == "Released"
						then 0
						else 0.6
				end),
				ScaleType = Enum.ScaleType.Fit,
			}),
			scope:New("TextLabel")({
				Name = "Placeholder",
				Size = UDim2.fromScale(1, 0.85),
				BackgroundTransparency = 1,
				Visible = scope:Computed(function(use)
					return use(image) == ""
				end),
				Text = scope:Computed(function(use)
					return if use(state) == "Active" then definition.ActivePlaceholder else definition.Placeholder
				end),
				TextColor3 = tint,
				TextSize = scope:Computed(function(use)
					return use(props.Metrics).VisualSize * 0.23
				end),
				FontFace = Font.fromEnum(Enum.Font.GothamBold),
			}),
			scope:New("Frame")({
				Name = "ProgressTrack",
				Position = UDim2.new(0.2, 0, 1, -14),
				Size = UDim2.new(0.6, 0, 0, 5),
				BackgroundColor3 = Color3.fromRGB(68, 75, 85),
				BorderSizePixel = 0,
				[Children] = scope:New("Frame")({
					Name = "Progress",
					Size = scope:Computed(function(use)
						return UDim2.fromScale(use(progress), 1)
					end),
					BackgroundColor3 = definition.Accent,
					BorderSizePixel = 0,
				}),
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
		[Children] = {
			button,
			scope:New("TextLabel")({
				Name = "AbilityName",
				Position = scope:Computed(function(use)
					return UDim2.fromOffset(0, use(props.Metrics).TargetSize + 4)
				end),
				Size = scope:Computed(function(use)
					return UDim2.new(1, 0, 0, use(props.Metrics).LineHeight)
				end),
				BackgroundTransparency = 1,
				Text = definition.Name,
				TextColor3 = AbilityUiConfig.Text,
				TextStrokeTransparency = 0.2,
				TextSize = scope:Computed(function(use)
					return use(props.Metrics).FontSize
				end),
				FontFace = Font.fromEnum(Enum.Font.GothamBold),
			}),
			scope:New("TextLabel")({
				Name = "Status",
				Position = scope:Computed(function(use)
					local metrics = use(props.Metrics)
					return UDim2.fromOffset(0, metrics.TargetSize + metrics.LineHeight + 4)
				end),
				Size = scope:Computed(function(use)
					return UDim2.new(1, 0, 0, use(props.Metrics).LineHeight)
				end),
				BackgroundTransparency = 1,
				Text = text,
				TextColor3 = AbilityUiConfig.Text,
				TextStrokeTransparency = 0.2,
				TextSize = scope:Computed(function(use)
					return use(props.Metrics).FontSize
				end),
				FontFace = Font.fromEnum(Enum.Font.GothamMedium),
			}),
		},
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
			text:set(status.Text)
		end,
	}
end

return Module
