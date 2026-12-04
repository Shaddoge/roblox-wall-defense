--!strict

-- The player list's look in one place, so a game restyles it here without
-- touching the layout code.

local Module = {
	Width = 260,
	RowHeight = 28,
	ColumnWidth = 48,
	TextSize = 18,
	Font = Font.fromEnum(Enum.Font.GothamMedium),
	HeaderFont = Font.fromEnum(Enum.Font.GothamBold),

	PanelColor = Color3.fromRGB(15, 15, 15),
	PanelTransparency = 0.35,
	HeaderColor = Color3.fromRGB(35, 35, 35),
	-- The local Player's own row
	HighlightColor = Color3.fromRGB(80, 80, 80),
	TextColor = Color3.fromRGB(255, 255, 255),
	MutedTextColor = Color3.fromRGB(170, 170, 170),
	-- The equipped Title before a name
	TitleColor = Color3.fromRGB(255, 200, 80),
	TitleTextSize = 14,

	-- The menu that opens beside a selected row
	MenuWidth = 230,
	MenuButtonHeight = 44,
	MenuButtonColor = Color3.fromRGB(35, 35, 35),
	HeadshotSize = 48,

	-- The profile window
	ProfileWidth = 320,
	ProfileHeadshotSize = 96,

	-- The top bar button that shows and hides the list, styled like Roblox's
	-- own top bar buttons
	ToggleButtonSize = 44,
	ToggleButtonColor = Color3.fromRGB(0, 0, 0),
	ToggleButtonTransparency = 0.3,
	-- Behind the icon while the list is shown
	ToggleButtonSelectedColor = Color3.fromRGB(90, 90, 90),
	ToggleButtonBorderColor = Color3.fromRGB(255, 255, 255),
	IconColor = Color3.fromRGB(255, 255, 255),
	-- An image asset such as "rbxassetid://123" replaces the drawn player icon
	IconImage = nil :: string?,
}

return Module
