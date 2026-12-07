--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trove = require(ReplicatedStorage.Packages.trove)

local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local Session = require(script.Parent.Session)
local SessionService = require(script.Parent.SessionService)

local Module = {}
Module.__index = Module

export type PowerBurstEnergy = typeof(setmetatable(
	{} :: {
		_Session: Session.Session,
		_Values: { [Player]: number? },
		_IsDestroyed: boolean,
		_Trove: Trove.Trove,
	},
	Module
))

function Module._Publish(self: PowerBurstEnergy, player: Player, value: number?)
	local current = SessionService.getSessionOf(player)
	-- An old Session's cleanup must not erase the new Session's meter.
	if current == self._Session or (current == nil and value == nil) then
		player:SetAttribute(PlayerAttributes.PowerBurstEnergy, value)
	end
end

function Module._Add(self: PowerBurstEnergy, player: Player)
	if self._IsDestroyed or not self._Session:HasParticipant(player) then
		return
	end
	self._Values[player] = 0
	self:_Publish(player, 0)
end

function Module._Remove(self: PowerBurstEnergy, player: Player)
	self._Values[player] = nil
	self:_Publish(player, nil)
end

function Module.new(session: Session.Session): PowerBurstEnergy
	assert(not session:IsDestroyed(), "Energy requires a live Session")
	local self = setmetatable({
		_Session = session,
		_Values = {},
		_IsDestroyed = false,
		_Trove = Trove.new(),
	}, Module)
	self._Trove:Connect(session.ParticipantAdded, function(player: Player)
		self:_Add(player)
	end)
	self._Trove:Connect(session.ParticipantRemoved, function(player: Player)
		self:_Remove(player)
	end)
	self._Trove:Connect(session.Destroyed, function()
		self:Destroy()
	end)
	for _, player in session:GetParticipants() do
		self:_Add(player)
	end
	return self
end

function Module.Get(self: PowerBurstEnergy, player: Player): number
	if self._IsDestroyed or not self._Session:HasParticipant(player) then
		return 0
	end
	return self._Values[player] or 0
end

function Module.AwardNormalStrike(self: PowerBurstEnergy, player: Player)
	if self._IsDestroyed or not self._Session:HasParticipant(player) then
		return
	end
	local config = WallDefenseConfig.PowerBurst
	local value = math.min(self:Get(player) + config.EnergyPerNormalStrike, config.EnergyCost)
	self._Values[player] = value
	self:_Publish(player, value)
end

function Module.TrySpend(self: PowerBurstEnergy, player: Player): boolean
	local cost = WallDefenseConfig.PowerBurst.EnergyCost
	if self:Get(player) < cost then
		return false
	end
	self._Values[player] = 0
	self:_Publish(player, 0)
	return true
end

function Module.FillFixture(self: PowerBurstEnergy, player: Player)
	assert(RunService:IsStudio() and RunService:IsServer(), "Fixture Energy requires a Studio server")
	assert(not self._IsDestroyed and self._Session:HasParticipant(player), "Fixture requires an Energy Participant")
	self._Values[player] = WallDefenseConfig.PowerBurst.EnergyCost
	self:_Publish(player, self._Values[player])
end

function Module.Destroy(self: PowerBurstEnergy)
	if self._IsDestroyed then
		return
	end
	self._IsDestroyed = true
	for player in self._Values do
		self:_Publish(player, nil)
	end
	table.clear(self._Values)
	self._Trove:Destroy()
end

return Module
