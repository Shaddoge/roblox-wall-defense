--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.signal)
local Trove = require(ReplicatedStorage.Packages.trove)

export type Config = {
	Capacity: number,
}

local Module = {}
Module.__index = Module

export type Session = typeof(setmetatable(
	{} :: {
		Id: number,
		Capacity: number,
		ParticipantAdded: Signal.Signal<Player>,
		ParticipantRemoved: Signal.Signal<Player>,
		PointsChanged: Signal.Signal<Player, number>,
		Destroyed: Signal.Signal<>,
		_Participants: { [Player]: true? },
		_Points: { [Player]: number? },
		_ParticipantCount: number,
		_Trove: Trove.Trove,
		_IsDestroyed: boolean,
	},
	Module
))

function Module.new(id: number, config: Config): Session
	local capacity = config.Capacity
	-- capacity ~= capacity catches NaN, which passes every range check
	if capacity ~= capacity or capacity < 1 or capacity % 1 ~= 0 then
		error(`Session capacity must be a positive whole number, got {capacity}`)
	end

	local trove = Trove.new()
	local self = {
		Id = id,
		Capacity = capacity,
		ParticipantAdded = trove:Add(Signal.new() :: Signal.Signal<Player>),
		ParticipantRemoved = trove:Add(Signal.new() :: Signal.Signal<Player>),
		PointsChanged = trove:Add(Signal.new() :: Signal.Signal<Player, number>),
		Destroyed = trove:Add(Signal.new() :: Signal.Signal<>),
		_Participants = {},
		_Points = {},
		_ParticipantCount = 0,
		_Trove = trove,
		_IsDestroyed = false,
	}
	return setmetatable(self, Module)
end

function Module.HasParticipant(self: Session, player: Player): boolean
	return self._Participants[player] == true
end

function Module.GetParticipants(self: Session): { Player }
	local participants = {}
	for player in self._Participants do
		table.insert(participants, player)
	end
	return participants
end

function Module.GetParticipantCount(self: Session): number
	return self._ParticipantCount
end

function Module.IsFull(self: Session): boolean
	return self._ParticipantCount >= self.Capacity
end

function Module.IsDestroyed(self: Session): boolean
	return self._IsDestroyed
end

function Module.GetPoints(self: Session, player: Player): number
	return self._Points[player] or 0
end

--[[
	Adds Points to a Participant. Returns false and changes nothing when the
	Player is not a Participant, so a late request after leaving is harmless.
]]
function Module.AddPoints(self: Session, player: Player, amount: number): boolean
	-- amount ~= amount catches NaN, which passes every range check
	if amount ~= amount or amount <= 0 or amount == math.huge then
		error(`Points to add must be a positive finite number, got {amount}`)
	end
	if not self._Participants[player] then
		return false
	end

	local points = self:GetPoints(player) + amount
	self._Points[player] = points
	self.PointsChanged:Fire(player, points)
	return true
end

function Module.ResetPoints(self: Session)
	local scoredPlayers = {}
	for player in self._Points do
		table.insert(scoredPlayers, player)
	end

	for _, player in scoredPlayers do
		self._Points[player] = nil
		self.PointsChanged:Fire(player, 0)
	end
end

--[[
	Admission is SessionService's job: it checks Capacity and eligibility and
	keeps its player-to-Session map in step. Nothing else calls these.
]]
function Module._AddParticipant(self: Session, player: Player)
	if self._IsDestroyed or self._Participants[player] then
		return
	end

	self._Participants[player] = true
	self._ParticipantCount += 1
	self.ParticipantAdded:Fire(player)
end

function Module._RemoveParticipant(self: Session, player: Player)
	if not self._Participants[player] then
		return
	end

	self._Participants[player] = nil
	self._ParticipantCount -= 1
	if self._Points[player] ~= nil then
		self._Points[player] = nil
		self.PointsChanged:Fire(player, 0)
	end
	self.ParticipantRemoved:Fire(player)
end

--[[
	Removes every Participant, then disconnects everything the Session owns.
	Safe to call more than once. Use SessionService.destroySession so the
	service's player-to-Session map stays correct.
]]
function Module.Destroy(self: Session)
	if self._IsDestroyed then
		return
	end

	-- Set first so a listener that calls Destroy again returns early.
	self._IsDestroyed = true

	for _, player in self:GetParticipants() do
		self:_RemoveParticipant(player)
	end

	self.Destroyed:Fire()
	self._Trove:Destroy()
end

return Module
