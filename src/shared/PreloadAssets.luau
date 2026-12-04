--!strict

--[[
	Assets the loading screen downloads before it lets the Player in. List
	only what must work the moment play starts, such as HUD images and the
	first sounds heard; everything else loads on first use, and every entry
	here makes joining slower.

	Roblox's built-in fonts ship with the client and need no entry; list a
	Font only when it comes from an uploaded asset.
]]

export type PreloadAssets = {
	-- Image asset IDs, such as "rbxassetid://123"
	Images: { string },
	-- Sound asset IDs
	Sounds: { string },
	Fonts: { Font },
}

local Module: PreloadAssets = {
	Images = {},
	Sounds = {},
	Fonts = {},
}

return Module
