--!strict

local Players = game:GetService("Players")

local PlayerService = require(script.Parent.PlayerService)
local Session = require(script.Parent.Session)

type Session = Session.Session

export type SessionConfig = {
	Capacity: number?,
}

export type JoinFailure = "NotEligible" | "SessionEnded" | "AlreadyInSession" | "Full"

export type JoinResult = { Success: true, Session: Session } | { Success: false, Reason: JoinFailure }

local Module = {}

local sessions: { [number]: Session? } = {}
local sessionOf: { [Player]: Session? } = {}
local nextSessionId = 1

local function removeFromSession(player: Player, session: Session)
	sessionOf[player] = nil
	session:_RemoveParticipant(player)
end

function Module.createSession(config: SessionConfig): Session
	local session = Session.new(nextSessionId, {
		Capacity = config.Capacity or Players.MaxPlayers,
	})
	sessions[session.Id] = session
	nextSessionId += 1
	return session
end

--[[
	Admits the Player to the Session. A Player in another Session leaves it
	first. A failed join leaves the Player where they were.
]]
function Module.join(player: Player, session: Session): JoinResult
	if PlayerService.getRecord(player) == nil then
		return { Success = false, Reason = "NotEligible" }
	end

	if session:IsDestroyed() or sessions[session.Id] ~= session then
		return { Success = false, Reason = "SessionEnded" }
	end

	local currentSession = sessionOf[player]
	if currentSession == session then
		return { Success = false, Reason = "AlreadyInSession" }
	end

	if session:IsFull() then
		return { Success = false, Reason = "Full" }
	end

	if currentSession ~= nil then
		removeFromSession(player, currentSession)
	end

	sessionOf[player] = session
	session:_AddParticipant(player)
	return { Success = true, Session = session }
end

--[[
	Removes the Player from their Session, returning them to the Lobby.
	Returns false if they were not in one.
]]
function Module.leave(player: Player): boolean
	local session = sessionOf[player]
	if session == nil then
		return false
	end

	removeFromSession(player, session)
	return true
end

function Module.getSessionOf(player: Player): Session?
	return sessionOf[player]
end

--[[
	Ends the Session and removes all its Participants. Safe to call more than
	once.
]]
function Module.destroySession(session: Session)
	if sessions[session.Id] ~= session then
		return
	end

	sessions[session.Id] = nil
	for _, player in session:GetParticipants() do
		sessionOf[player] = nil
	end
	session:Destroy()
end

function Module.init() end

function Module.start()
	PlayerService.PlayerLeaving:Connect(function(player: Player)
		Module.leave(player)
	end)
end

return Module
