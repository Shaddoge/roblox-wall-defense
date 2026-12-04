--!strict

--[[
	How code finds and reaches a Gacha station in the world. Shared so the
	client's prompt and the server's distance check agree.

	A station is any Model with this tag, a GachaId attribute naming a Pack
	in GachaConfig, and a BasePart child named Base, whatever its shape. The
	prompt and the Pack's popup sit on the Base, and the server measures
	distance from it.
]]

local Module = {
	Tag = "GachaStation",
	PackAttribute = "GachaId",
	-- Studs from the Base at which the buy prompt appears
	PromptDistance = 8,
	-- Studs from the Base within which the Pack's popup shows
	PopupDistance = 20,
}

return Module
