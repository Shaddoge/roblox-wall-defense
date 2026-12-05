--!strict

--[[
	What the server tells a client about its dash requests (see DashService).
	Each request carries a RequestId that the client counts up from 1, and the
	server echoes it so the client can tell which dash an answer is about.

	Rejected names one request the server refused. Corrected means the server
	put the character back, and names the newest request it had seen then. A
	client cancels its running dash only if the answer covers it, so a late
	answer never cancels a newer dash.
]]

export type Resolution = "Rejected" | "Corrected"

local Module = {
	-- Highest RequestId the server accepts, so the count stays an exact integer
	MaxRequestId = 2 ^ 31,
}

return Module
