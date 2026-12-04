--!strict

--[[
	The one writer of the replicated matchmaking and Match state. Services set
	keys here; Replica sends each change to every client, and a client that
	joins late receives the whole table. Clients only read it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ReplicaServer = require(ServerScriptService.ReplicaServer)

local MatchmakingState = require(ReplicatedStorage.Shared.MatchmakingState)

local initialData: MatchmakingState.Data = {
	Votes = {},
	Locked = {},
}

local replica = ReplicaServer.New({
	Token = ReplicaServer.Token(MatchmakingState.Token),
	Data = initialData,
})
replica:Replicate()

local Module = {}

--[[
	Sets one top-level key and replicates it. Unchanged plain values are not
	sent again; tables always are, since a caller may pass a new table with
	the same contents.
]]
function Module.set(key: MatchmakingState.Key, value: unknown)
	if type(value) ~= "table" and replica.Data[key] == value then
		return
	end
	replica:Set({ key }, value)
end

return Module
