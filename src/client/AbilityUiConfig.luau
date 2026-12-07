--!strict

local Module = {
	Background = Color3.fromRGB(23, 29, 39),
	Muted = Color3.fromRGB(125, 137, 151),
	Text = Color3.fromRGB(248, 250, 255),
	Desktop = { VisualSize = 80, TargetSize = 80, FontSize = 14, BadgeSize = 24, Gap = 12, Edge = 24 },
	Console = { VisualSize = 112, TargetSize = 112, FontSize = 26, BadgeSize = 34, Gap = 20, Edge = 32 },
	Touch = { VisualSize = 72, TargetSize = 88, FontSize = 14, BadgeSize = 0, Gap = 16, Edge = 18 },
	Dash = {
		Name = "Dash",
		Accent = Color3.fromRGB(72, 193, 244),
		Icon = "",
		ActiveIcon = "",
		Placeholder = "DASH",
		ActivePlaceholder = "DASH",
	},
	PowerStrike = {
		Name = "Power Strike",
		Accent = Color3.fromRGB(255, 194, 65),
		Icon = "",
		ActiveIcon = "",
		Placeholder = "CAP",
		ActivePlaceholder = "AIM",
	},
}

return Module
