--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local AbilitySlot = require(script.Parent.AbilitySlot)
local AbilityUiConfig = require(script.Parent.AbilityUiConfig)

local Children = Fusion.Children

export type BurstStatus = AbilitySlot.Status & {
	Visible: boolean,
	HoldText: string,
	OwnsCapture: boolean,
	ShowStrikeHint: boolean,
	Ball: BasePart?,
}
export type AbilityHud = {
	updateBurst: (status: BurstStatus) -> (),
	updateDash: (status: AbilitySlot.Status) -> (),
}

local Module = {}

function Module.new(
	scope: Fusion.Scope<typeof(Fusion)>,
	parent: Instance,
	onDash: () -> (),
	onBurst: () -> ()
): AbilityHud
	local visible = scope:Value(false)
	local input = scope:Value(UserInputService.PreferredInput)
	local deviceRevision = scope:Value(0)
	local ownsCapture = scope:Value(false)
	local showStrikeHint = scope:Value(false)
	local holdText = scope:Value("")
	local ball: Fusion.Value<BasePart?> = scope:Value(nil)
	local function updateDevice()
		input:set(UserInputService.PreferredInput)
		deviceRevision:set(Fusion.peek(deviceRevision) + 1)
	end
	table.insert(scope, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateDevice))
	table.insert(scope, UserInputService.GamepadConnected:Connect(updateDevice))
	table.insert(scope, UserInputService.GamepadDisconnected:Connect(updateDevice))
	table.insert(scope, GuiService:GetPropertyChangedSignal("PreferredTextSize"):Connect(updateDevice))
	local touch = scope:Computed(function(use)
		return use(input) == Enum.PreferredInput.Touch
	end)
	local gamepad = scope:Computed(function(use)
		return use(input) == Enum.PreferredInput.Gamepad
	end)
	local settings = scope:Computed(function(use)
		return if use(touch)
			then AbilityUiConfig.Touch
			elseif use(gamepad) then AbilityUiConfig.Console
			else AbilityUiConfig.Desktop
	end)
	local metrics = scope:Computed(function(use): AbilitySlot.Metrics
		use(deviceRevision)
		local style = use(settings)
		local bounds = TextService:GetTextSize(
			"Power Strike",
			style.FontSize,
			Enum.Font.GothamBold,
			Vector2.new(math.huge, math.huge)
		)
		local lineHeight = math.ceil(bounds.Y) + 4
		return {
			VisualSize = style.VisualSize,
			TargetSize = style.TargetSize,
			Width = math.max(style.TargetSize, math.ceil(bounds.X) + 8),
			Height = style.TargetSize + lineHeight * 2 + 8,
			LineHeight = lineHeight,
			FontSize = style.FontSize,
			BadgeSize = if use(touch) then 0 else math.max(style.BadgeSize, lineHeight),
		}
	end)
	local function badgeText(key: string)
		return scope:Computed(function(use)
			return if use(touch) or use(gamepad) then "" else key
		end)
	end
	local function badgeImage(key: Enum.KeyCode)
		return scope:Computed(function(use)
			use(deviceRevision)
			return if use(gamepad) then UserInputService:GetImageForKeyCode(key) else ""
		end)
	end
	local anchor = scope:Computed(function(use)
		return if use(touch) then Vector2.new(1, 1) else Vector2.zero
	end)
	local dash = AbilitySlot.new(scope, {
		Definition = AbilityUiConfig.Dash,
		Metrics = metrics,
		Circular = touch,
		AnchorPoint = anchor,
		Position = scope:Computed(function(use)
			local edge = use(settings).Edge
			return if use(touch) then UDim2.new(1, -edge, 1, -edge) else UDim2.fromOffset(0, 0)
		end),
		BadgeText = badgeText("E"),
		BadgeImage = badgeImage(Enum.KeyCode.ButtonR1),
		OnActivated = function()
			if Fusion.peek(touch) then
				onDash()
			end
		end,
	})
	local power = AbilitySlot.new(scope, {
		Definition = AbilityUiConfig.PowerStrike,
		Metrics = metrics,
		Circular = touch,
		AnchorPoint = anchor,
		Position = scope:Computed(function(use)
			local style = use(settings)
			local size = use(metrics)
			return if use(touch)
				then UDim2.new(1, -style.Edge - size.Width - style.Gap, 1, -style.Edge - size.TargetSize - style.Gap)
				else UDim2.fromOffset(size.Width + style.Gap, 0)
		end),
		BadgeText = badgeText("Q"),
		BadgeImage = badgeImage(Enum.KeyCode.ButtonX),
		OnActivated = onBurst,
	})
	local instruction = scope:Computed(function(use)
		use(deviceRevision)
		if use(touch) then
			return "Tap court to strike"
		end
		if use(gamepad) then
			local key = UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonR2):gsub("^Button", "")
			return if use(ownsCapture) then `Aim + {key}` else `Strike [{key}]`
		end
		return if use(ownsCapture) then "Aim + click" else "Click to strike"
	end)
	local rail = scope:New("Frame")({
		Name = "AbilityRail",
		AnchorPoint = scope:Computed(function(use)
			return if use(touch) then Vector2.zero else Vector2.new(0.5, 1)
		end),
		Position = scope:Computed(function(use)
			return if use(touch) then UDim2.fromOffset(0, 0) else UDim2.new(0.5, 0, 1, -use(settings).Edge)
		end),
		Size = scope:Computed(function(use)
			local size = use(metrics)
			return if use(touch)
				then UDim2.fromScale(1, 1)
				else UDim2.fromOffset(size.Width * 2 + use(settings).Gap, size.Height)
		end),
		BackgroundTransparency = 1,
		[Children] = { dash.Root, power.Root },
	})
	scope:New("ScreenGui")({
		Name = "AbilityHud",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = visible,
		Parent = parent,
		[Children] = {
			rail,
			scope:New("TextLabel")({
				Name = "StrikeHint",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = scope:Computed(function(use)
					return UDim2.new(
						0.5,
						0,
						1,
						if use(touch) then -use(settings).Edge else -use(settings).Edge - use(metrics).Height - 12
					)
				end),
				Size = scope:Computed(function(use)
					local style = use(settings)
					local bounds = TextService:GetTextSize(
						use(instruction),
						style.FontSize,
						Enum.Font.GothamMedium,
						Vector2.new(math.huge, math.huge)
					)
					return UDim2.fromOffset(bounds.X + 20, bounds.Y + 8)
				end),
				Visible = scope:Computed(function(use)
					return use(ownsCapture) or use(showStrikeHint)
				end),
				BackgroundColor3 = AbilityUiConfig.Background,
				BackgroundTransparency = 0.15,
				Text = instruction,
				TextSize = scope:Computed(function(use)
					return use(settings).FontSize
				end),
				TextColor3 = AbilityUiConfig.Text,
				FontFace = Font.fromEnum(Enum.Font.GothamMedium),
				[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
		},
	})
	scope:New("BillboardGui")({
		Name = "PowerStrikeHold",
		Adornee = ball,
		Size = UDim2.fromOffset(280, 100),
		StudsOffset = Vector3.new(0, 4, 0),
		AlwaysOnTop = true,
		Enabled = scope:Computed(function(use)
			return use(visible) and use(holdText) ~= ""
		end),
		Parent = parent,
		[Children] = scope:New("TextLabel")({
			Name = "Instruction",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = AbilityUiConfig.Background,
			BackgroundTransparency = 0.1,
			Text = scope:Computed(function(use)
				return if use(ownsCapture) then `{use(instruction)}\n{use(holdText)}` else use(holdText)
			end),
			TextColor3 = AbilityUiConfig.Text,
			TextSize = 22,
			FontFace = Font.fromEnum(Enum.Font.GothamBold),
			TextWrapped = true,
			[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
		}),
	})
	return {
		updateBurst = function(status: BurstStatus)
			visible:set(status.Visible)
			power.update(status)
			holdText:set(status.HoldText)
			ownsCapture:set(status.OwnsCapture)
			showStrikeHint:set(status.ShowStrikeHint)
			ball:set(status.Ball)
		end,
		updateDash = dash.update,
	}
end

return Module
