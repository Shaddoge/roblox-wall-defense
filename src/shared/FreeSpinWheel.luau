--!strict

--[[
	How code finds and reaches a Free Spin wheel in the world. Shared so the
	client's prompt and the server's distance check agree.

	A wheel is any Model with this tag that holds these children, whatever
	their shape, so a modeled replacement only has to keep the names:
	- Base: a BasePart that stays still; the prompt sits on it, and the server
	  measures distance from it.
	- Disc: a BasePart that turns. Its SurfaceGui named Face shows the
	  segments, turns around that face's normal, and has its top edge toward
	  the Pointer when the Disc is at rest.
	- Pointer: a BasePart that stays still; its BillboardGui named Countdown,
	  with a TextLabel named Text, shows the spins and the countdown.
]]

local Module = {
	Tag = "FreeSpinWheel",
	-- Studs from the Base at which the spin prompt appears
	PromptDistance = 10,
}

return Module
