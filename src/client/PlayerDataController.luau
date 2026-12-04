--!strict

--[[
	The local Player's private data (Coins, Free Spins, Cosmetics, Titles) as
	a Fusion value, for the Lobby UI. It mirrors the PlayerData Replica the
	server sends only to this Player, and is nil until that arrives.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)
local ReplicaClient = require(ReplicatedStorage.ReplicaClient)

local PlayerDataState = require(ReplicatedStorage.Shared.PlayerDataState)

local scope = Fusion.scoped(Fusion)

local holdCount = scope:Value(0)
local heldCoins = scope:Value(0)

local Module = {
	-- Replica updates one table in place; setting it again still notifies,
	-- because Fusion treats every plain table as changed
	Data = scope:Value(nil) :: Fusion.Value<PlayerDataState.Data?>,
}

-- The Coins to show: the real amount, or the amount when a hold began
Module.DisplayedCoins = scope:Computed(function(use): number?
	if use(holdCount) > 0 then
		return use(heldCoins)
	end
	local data = use(Module.Data)
	return if data ~= nil then data.Coins else nil
end)

--[[
	Freezes DisplayedCoins at its current amount until the returned function
	is called, so a reveal such as the Free Spin wheel does not show its
	Prize in the Coins counter before it lands. Begin the hold before sending
	the request: the new Coins can arrive before the request's answer.
	Holds can overlap; the counter catches up when the last one ends.
]]
function Module.holdCoins(): () -> ()
	if Fusion.peek(holdCount) == 0 then
		heldCoins:set(Fusion.peek(Module.DisplayedCoins) or 0)
	end
	holdCount:set(Fusion.peek(holdCount) + 1)

	local isReleased = false
	return function()
		if not isReleased then
			isReleased = true
			holdCount:set(Fusion.peek(holdCount) - 1)
		end
	end
end

function Module.init() end

function Module.start()
	-- The server replicates only this Player's own PlayerData Replica here
	ReplicaClient.OnNew(PlayerDataState.Token, function(replica)
		local data = replica.Data :: PlayerDataState.Data
		Module.Data:set(data)
		replica:OnChange(function()
			Module.Data:set(data)
		end)
	end)
end

return Module
