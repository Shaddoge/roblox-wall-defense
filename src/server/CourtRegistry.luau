--!strict

--[[
	Which Court belongs to which Session, so a request is routed through the
	Player's own Session and a Player can never act on another Session's Court.
	The owner of a Court registers it when the Session starts and unregisters
	it when the Session ends.
]]

local Court = require(script.Parent.Court)
local Session = require(script.Parent.Session)

type Session = Session.Session

local Module = {}

local courts: { [Session]: Court.Court? } = {}

function Module.register(session: Session, court: Court.Court)
	courts[session] = court
end

function Module.unregister(session: Session)
	courts[session] = nil
end

-- Nil if the Session has no Court or its Court is already destroyed
function Module.get(session: Session): Court.Court?
	local court = courts[session]
	if court == nil or court:IsDestroyed() then
		return nil
	end
	return court
end

return Module
