--!strict

--[[
	The rules of Classic Defense and Breakthrough on one Court, which differ
	only in the Panels each end wall has and the hits each Panel takes: a Classic
	Defense Wall is one Panel with Lives for hits, a Breakthrough Wall is a row
	of Panels with one hit each. It runs for 2 to 8 Participants, one per
	Territory.

	Each committed hit on a Panel costs it one hit (whoever struck last, so a
	Player who strikes the ball into their own Wall damages it). The hit that
	takes the last one still reflects, then that Panel breaks and the Goal Area
	behind it is open. The owner is eliminated when the ball reaches the Goal
	Area through any broken Panel. A goal is credited to the last striker, if
	they are another Participant still in the Match; a self goal goes to the
	one opponent left, if there is only one. The ball stops at every goal, and
	with one Participant left they win. With two or more left, the caller builds
	the next Court and Rebinds these rules to it: survivors keep their hits, and
	Panels that were broken or damaged look the same on the new Court. Hits last
	as long as this object does. Nobody's character is touched.

	Each hit lowers the Panel's part in proportion to the hits left, and the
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

-- One per Wall of the largest Arena Layout
local MAX_PARTICIPANTS = 8

local Module = {}
Module.__index = Module

export type DefenseRulesOptions = {
	-- Hits each Panel takes before it breaks, a whole number of at least 1
	HitsPerPanel: number,
}

export type DefenseRules = typeof(setmetatable(
	{} :: {
		-- The Player, the Panel hit, its hits left, and the last striker (nil if
		-- the ball had no striker)
		PanelHit: Signal.Signal<Player, number, number, Player?>,
		-- The Player and the Panel whose last hit went: that Panel is broken
		PanelBroken: Signal.Signal<Player, number>,
		-- The Player whose Goal Area the ball reached, and who is credited with
		-- it (see _GetCredit): nil for a self goal
		Eliminated: Signal.Signal<Player, Player?>,
		-- The winner, or nil if nobody is left alive
		Finished: Signal.Signal<Player?>,
		_Court: Court.Court,
		-- Holds the connections to the current Court only
		_CourtTrove: Trove.Trove,
		_HitsPerPanel: number,
		-- Each Participant's hits left per Panel, counting from the Wall side's Start
		_HitsLeft: { [Player]: { number }? },
		_Eliminated: { [Player]: true? },
		_IsFinished: boolean,
		_Trove: Trove.Trove,
	},
	Module
))

--[[
	Starts the rules for the participants, each of whom must already own a
	Territory on the Court. Errors if one does not, fewer than two or more than
	eight are given, or the hits per Panel are not a whole number of at least 1.
]]
function Module.new(court: Court.Court, participants: { Player }, options: DefenseRulesOptions): DefenseRules
	if #participants < 2 or #participants > MAX_PARTICIPANTS then
		error(`DefenseRules needs 2 to {MAX_PARTICIPANTS} participants, got {#participants}`)
	end
	local hitsPerPanel = options.HitsPerPanel
	-- hitsPerPanel ~= hitsPerPanel catches NaN, which passes every range check
	if hitsPerPanel ~= hitsPerPanel or hitsPerPanel < 1 or hitsPerPanel % 1 ~= 0 or hitsPerPanel == math.huge then
		error(`DefenseRules: HitsPerPanel must be a whole number of at least 1, got {hitsPerPanel}`)
	end

	local hitsLeft: { [Player]: { number }? } = {}
	for _, player in participants do
		local territoryId = court:GetTerritoryOf(player)
		if territoryId == nil then
			error(`DefenseRules: {player.Name} owns no Territory on the Court`)
		end

		local panels = table.create(court:GetPanelCount(territoryId), hitsPerPanel)
		if #panels == 0 then
			error(`DefenseRules: the Court has no Panels for {player.Name}'s Territory`)
		end
		hitsLeft[player] = panels
	end

	local trove = Trove.new()
	local self = setmetatable({
		PanelHit = trove:Add(Signal.new() :: Signal.Signal<Player, number, number, Player?>),
		PanelBroken = trove:Add(Signal.new() :: Signal.Signal<Player, number>),
		Eliminated = trove:Add(Signal.new() :: Signal.Signal<Player, Player?>),
		Finished = trove:Add(Signal.new() :: Signal.Signal<Player?>),
		_Court = court,
		_CourtTrove = trove:Extend(),
		_HitsPerPanel = hitsPerPanel,
		_HitsLeft = hitsLeft,
		_Eliminated = {},
		_IsFinished = false,
		_Trove = trove,
	}, Module)

	self:_Attach(court, participants)
	return self
end

--[[
	Moves the rules to the Court that replaces the current one, for the
	participants who remain. Each must already own a Territory on it with as
	many Panels as their Wall had. Everyone else is dropped, and the Court's
	Panels are redrawn broken or lowered to match each participant's hits.
	Errors under new's conditions, or for a participant the rules did not
	start with.
]]
function Module.Rebind(self: DefenseRules, court: Court.Court, participants: { Player })
	if #participants < 2 or #participants > MAX_PARTICIPANTS then
		error(`DefenseRules needs 2 to {MAX_PARTICIPANTS} participants, got {#participants}`)
	end

	local remaining: { [Player]: true? } = {}
	for _, player in participants do
		local panels = self._HitsLeft[player]
		local territoryId = court:GetTerritoryOf(player)
		if panels == nil then
			error(`DefenseRules: {player.Name} was not in the Match when the rules started`)
		elseif territoryId == nil or court:GetPanelCount(territoryId) ~= #panels then
			error(`DefenseRules: the Court's Territory for {player.Name} does not fit their Wall`)
		end
		remaining[player] = true
	end

	for player in self._HitsLeft do
		if remaining[player] == nil then
			self._HitsLeft[player] = nil
		end
	end
	table.clear(self._Eliminated)
	self._Court = court
	self:_Attach(court, participants)

	for _, player in participants do
		local territoryId = court:GetTerritoryOf(player) :: Court.TerritoryId
		for panel, hitsLeft in self._HitsLeft[player] :: { number } do
			if hitsLeft == 0 then
				court:BreakPanel(territoryId, panel)
			elseif hitsLeft < self._HitsPerPanel then
				court:SetPanelHeight(territoryId, panel, hitsLeft / self._HitsPerPanel, 0)
			end
		end
	end
end

-- Nil for a Player who is not a participant or a Panel the Player does not have
function Module.GetHitsLeft(self: DefenseRules, player: Player, panel: number): number?
	local panels = self._HitsLeft[player]
	return if panels then panels[panel] else nil
end

function Module.IsFinished(self: DefenseRules): boolean
	return self._IsFinished
end

-- Disconnects and clears the signals. Safe to call more than once.
function Module.Destroy(self: DefenseRules)
	self._Trove:Destroy()
end

-- Listens to the Court, and publishes its owners for the clients to draw (see
-- CourtAttributes)
function Module._Attach(self: DefenseRules, court: Court.Court, participants: { Player })
	self._CourtTrove:Clean()
	for _, player in participants do
		local territoryId = court:GetTerritoryOf(player) :: Court.TerritoryId
		court.Model:SetAttribute(CourtAttributes.owner(territoryId), player.UserId)
	end

	self._CourtTrove:Connect(
		court.WallHitCommitted,
		function(territoryId: Court.TerritoryId, panel: number, striker: Player?)
			self:_OnPanelHit(territoryId, panel, striker)
		end
	)
	self._CourtTrove:Connect(
		court.GoalCommitted,
		function(territoryId: Court.TerritoryId, panel: number, striker: Player?)
			self:_OnGoal(territoryId, panel, striker)
		end
	)
end

function Module._GetOwner(self: DefenseRules, territoryId: Court.TerritoryId): Player?
	for player in self._HitsLeft do
		if self._Court:GetTerritoryOf(player) == territoryId then
			return player
		end
	end
	return nil
end

function Module._OnPanelHit(self: DefenseRules, territoryId: Court.TerritoryId, panel: number, striker: Player?)
	if self._IsFinished then
		return
	end

	local owner = self:_GetOwner(territoryId)
	local panels = if owner then self._HitsLeft[owner] else nil
	local hitsLeft = if panels then panels[panel] else nil
	if owner == nil or panels == nil or hitsLeft == nil or hitsLeft <= 0 or self._Eliminated[owner] then
		return
	end

	hitsLeft -= 1
	panels[panel] = hitsLeft
	self.PanelHit:Fire(owner, panel, hitsLeft, striker)
	if hitsLeft == 0 then
		self._Court:BreakPanel(territoryId, panel)
		self.PanelBroken:Fire(owner, panel)
	else
		-- The Panel's height shows the hits it has left
		self._Court:SetPanelHeight(
			territoryId,
			panel,
			hitsLeft / self._HitsPerPanel,
			WallDefenseConfig.ClassicDefense.WallLowerSeconds
		)
	end
end

-- The last striker, unless that is the victim, nobody, or a Participant already
-- eliminated. With exactly one opponent left they are credited instead, so a
-- Match down to two never has a self goal.
function Module._GetCredit(self: DefenseRules, victim: Player, striker: Player?): Player?
	if striker ~= nil and striker ~= victim and self._HitsLeft[striker] ~= nil and not self._Eliminated[striker] then
		return striker
	end

	local opponent: Player? = nil
	for player in self._HitsLeft do
		if player ~= victim and not self._Eliminated[player] then
			if opponent ~= nil then
				return nil
			end
			opponent = player
		end
	end
	return opponent
end

function Module._OnGoal(self: DefenseRules, territoryId: Court.TerritoryId, panel: number, striker: Player?)
	if self._IsFinished then
		return
	end

	local owner = self:_GetOwner(territoryId)
	local panels = if owner then self._HitsLeft[owner] else nil
	-- A Goal Area is only open behind a Panel with no hits left
	if owner == nil or panels == nil or panels[panel] ~= 0 or self._Eliminated[owner] then
		return
	end

	self._Eliminated[owner] = true
	local credited = self:_GetCredit(owner, striker)
	-- Published for the victim's client: 0 means a self goal
	self._Court.Model:SetAttribute(CourtAttributes.scorer(territoryId), if credited then credited.UserId else 0)

	local survivors: { Player } = {}
	for player in self._HitsLeft do
		if not self._Eliminated[player] then
			table.insert(survivors, player)
		end
	end

	-- The ball rests until the caller's next Round launches it
	self._Court:Stop()
	self.Eliminated:Fire(owner, credited)
	if #survivors == 1 then
		self._IsFinished = true
		self.Finished:Fire(survivors[1])
	end
end

return Module
