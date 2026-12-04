--!strict

-- Every on/off toggle button keeps a neutral background and shows its state
-- in a green or red border, and keeps "On" or "Off" in its text so the state
-- never depends on color alone.

local Module = {
	Background = Color3.fromRGB(45, 45, 45),
	On = Color3.fromRGB(60, 200, 90),
	Off = Color3.fromRGB(220, 60, 60),
	BorderThickness = 3,
}

return Module
