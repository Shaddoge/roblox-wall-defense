--!strict

-- The Lobby panel and its windows' look in one place, so a game restyles them
-- here without touching the layout code.

local Module = {
	Font = Font.fromEnum(Enum.Font.GothamMedium),
	BoldFont = Font.fromEnum(Enum.Font.GothamBold),
	TextSize = 18,
	TitleTextSize = 24,
	TextColor = Color3.fromRGB(255, 255, 255),
	MutedTextColor = Color3.fromRGB(170, 170, 170),

	-- The left-edge column, matching the Free Battle and Auto Queue buttons
	ColumnButtonSize = UDim2.fromOffset(170, 48),
	ColumnButtonColor = Color3.fromRGB(45, 45, 45),
	ColumnTextSize = 20,

	-- Windows open centered and shrink on small screens
	WindowColor = Color3.fromRGB(15, 15, 15),
	WindowTransparency = 0.05,
	WindowMaxSize = Vector2.new(520, 440),
	SectionColor = Color3.fromRGB(30, 30, 30),
	ItemColor = Color3.fromRGB(45, 45, 45),
	-- An equipped item, or the selected tab
	SelectedColor = Color3.fromRGB(90, 90, 90),
	SelectedBorderColor = Color3.fromRGB(255, 255, 255),
	ActionColor = Color3.fromRGB(60, 160, 90),
	DisabledColor = Color3.fromRGB(70, 70, 70),
	-- Taller than the 44 pixel touch minimum for the main actions
	ActionHeight = 48,
	ItemHeight = 40,
}

return Module
