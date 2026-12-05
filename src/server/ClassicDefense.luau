--!strict

--[[
	The rules of Classic Defense on one Court: each Participant's Wall has
	Lives, and each committed Wall hit costs its owner one (whoever struck last,
	so a Player who strikes the ball into their own Wall loses a Life). A goal is
	credited to the last striker; a self goal goes to the opponent when there
	is only one. The hit
	that takes the last Life still reflects, then the Wall breaks and the Goal
	Area behind it is open. The owner is eliminated when the ball reaches that
	Goal Area. When one Participant is left they win and the ball stops. Lives
	last as long as this object does. Nobody's character is touched.

	Each hit lowers the Wall's part in proportion to the Lives left, and the
	owners and the result are set as attributes on the Court's model (see
	CourtAttributes), which is how clients draw them.

	It knows nothing of queues, Rewards or what happens after the result: it
	reports through its signals and the caller decides. It owns only its
	connections and signals, and never destroys the Court.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.signal)
local Trove = require(ReplicatedStorage.Packages.trove)

local CourtAttributes = require(ReplicatedStorage.Shared.CourtAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local Court = require(script.Parent.Court)

local Module = {}
Module.__index = Module

export type ClassicDefense = typeof(setmetatable(
	{} :: {
		-- The Player, their Lives left, and the last striker (nil if the ball had
		-- no striker)
		LifeLost: Signal.Signal<Player, number, Player?>,
		-- The Player whose last Life went: their Wall is broken
		WallBroken: Signal.Signal<Player>,
		-- The Player whose Goal Area the ball reached, and who is credited with
		-- it (see _GetCredit): nil for a self goal
		Eliminated: Signal.Signal<Player, Player?>,
		-- The winner, or nil if nobody is left alive
		Finished: Signal.Signal<Player?>,
		_Court: Court.Court,
		_Lives: { [Player]: number? },
		_Eliminated: { [Player]: true? },
		_IsFinished: boolean,
		_Trove: Trove.Trove,
	},
	Module
))

--[[
	Starts the rules for the participants, each of whom must already own a
	Territory on the Court. Errors if one does not, or fewer than two are given.
]]
function Module.new(court: Court.Court, participants: { Player }): ClassicDefense
	if #participants < 2 then
		error("ClassicDefense needs at least two participants")
	end

	local lives: { [Player]: number? } = {}
	local startingLives = WallDefenseConfig.ClassicDefense.Lives
	for _, player in participants do
		if court:GetTerritoryOf(player) == nil then
			error(`ClassicDefense: {player.Name} owns no Territory on the Court`)
		end
		lives[player] = startingLives
	end

	-- Published for the clients to draw (see CourtAttributes)
	for _, player in participants do
		local territoryId = court:GetTerritoryOf(player) :: Court.TerritoryId
		court.Model:SetAttribute(CourtAttributes.owner(territoryId), player.UserId)
	end

	local trove = Trove.new()
	local self = setmetatable({
		LifeLost = trove:Add(Signal.new() :: Signal.Signal<Player, number, Player?>),
		WallBroken = trove:Add(Signal.new() :: Signal.Signal<Player>),
		Eliminated = trove:Add(Signal.new() :: Signal.Signal<Player, Player?>),
		Finished = trove:Add(Signal.new() :: Signal.Signal<Player?>),
		_Court = court,
		_Lives = lives,
		_Eliminated = {},
		_IsFinished = false,
		_Trove = trove,
	}, Module)

	trove:Connect(court.WallHitCommitted, function(territoryId: Court.TerritoryId, striker: Player?)
		self:_OnWallHit(territoryId, striker)
	end)
	trove:Connect(court.GoalCommitted, function(territoryId: Court.TerritoryId, striker: Player?)
		self:_OnGoal(territoryId, striker)
	end)
	return self
end

-- Nil for a Player who is not a participant
function Module.GetLives(self: ClassicDefense, player: Player): number?
	return self._Lives[player]
end

function Module.IsFinished(self: ClassicDefense): boolean
	return self._IsFinished
end

-- Disconnects and clears the signals. Safe to call more than once.
function Module.Destroy(self: ClassicDefense)
	self._Trove:Destroy()
end

function Module._GetOwner(self: ClassicDefense, territoryId: Court.TerritoryId): Player?
	for player in self._Lives do
		if self._Court:GetTerritoryOf(player) == territoryId then
			return player
		end
	end
	return nil
end

function Module._OnWallHit(self: ClassicDefense, territoryId: Court.TerritoryId, striker: Player?)
	if self._IsFinished then
		return
	end

	local owner = self:_GetOwner(territoryId)
	local livesLeft = if owner then self._Lives[owner] else nil
	if owner == nil or livesLeft == nil or livesLeft <= 0 then
		return
	end

	livesLeft -= 1
	self._Lives[owner] = livesLeft
	self.LifeLost:Fire(owner, livesLeft, striker)
	if livesLeft == 0 then
		self._Court:BreakWall(territoryId)
		self.WallBroken:Fire(owner)
	else
		-- The Wall's height shows the Lives left
		self._Court:SetWallHeight(
			territoryId,
			livesLeft / WallDefenseConfig.ClassicDefense.Lives,
			WallDefenseConfig.ClassicDefense.WallLowerSeconds
		)
	end
end

-- The last striker, unless that is the victim or nobody. With exactly one
-- opponent they are credited instead, so a 1v1 never has a self goal.
function Module._GetCredit(self: ClassicDefense, victim: Player, striker: Player?): Player?
	if striker ~= nil and striker ~= victim then
		return striker
	end

	local opponent: Player? = nil
	for player in self._Lives do
		if player ~= victim then
			if opponent ~= nil then
				return nil
			end
			opponent = player
		end
	end
	return opponent
end

function Module._OnGoal(self: ClassicDefense, territoryId: Court.TerritoryId, striker: Player?)
	if self._IsFinished then
		return
	end

	local owner = self:_GetOwner(territoryId)
	-- A Goal Area is only open once the Wall has no Lives
	if owner == nil or self._Lives[owner] ~= 0 or self._Eliminated[owner] then
		return
	end

	self._Eliminated[owner] = true
	local credited = self:_GetCredit(owner, striker)
	-- Published for the victim's client: 0 means a self goal
	self._Court.Model:SetAttribute(CourtAttributes.scorer(territoryId), if credited then credited.UserId else 0)
	self.Eliminated:Fire(owner, credited)

	local survivors: { Player } = {}
	for player in self._Lives do
		if not self._Eliminated[player] then
			table.insert(survivors, player)
		end
	end
	if #survivors > 1 then
		return
	end

	self._IsFinished = true
	local winner = survivors[1]
	self._Court:Stop()
	self.Finished:Fire(winner)
end

return Module
