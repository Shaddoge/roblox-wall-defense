--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.signal)
local Trove = require(ReplicatedStorage.Packages.trove)

export type PlayerRecord = {
	Player: Player,
	JoinTime: number,
	Character: Model?,
	Trove: Trove.Trove,
}

local Module = {
	PlayerJoined = Signal.new() :: Signal.Signal<Player>,
	PlayerLeaving = Signal.new() :: Signal.Signal<Player>,
	CharacterSpawned = Signal.new() :: Signal.Signal<Player, Model>,
}

local records: { [Player]: PlayerRecord? } = {}

local function onCharacterAdded(record: PlayerRecord, character: Model)
	if record.Character == character then
		return
	end

	record.Character = character
	Module.CharacterSpawned:Fire(record.Player, character)
end

local function addPlayer(player: Player)
	if records[player] ~= nil then
		return
	end

	local record: PlayerRecord = {
		Player = player,
		JoinTime = os.clock(),
		Character = nil,
		Trove = Trove.new(),
	}
	records[player] = record

	record.Trove:Connect(player.CharacterAdded, function(character: Model)
		onCharacterAdded(record, character)
	end)
	record.Trove:Connect(player.CharacterRemoving, function()
		record.Character = nil
	end)

	Module.PlayerJoined:Fire(player)

	-- Checked after connecting so a spawn in between is not missed. The guard
	-- in onCharacterAdded skips the duplicate if both paths see the character.
	if player.Character ~= nil then
		onCharacterAdded(record, player.Character)
	end
end

local function removePlayer(player: Player)
	local record = records[player]
	if record == nil then
		return
	end

	-- Listeners can still call getRecord while handling PlayerLeaving.
	Module.PlayerLeaving:Fire(player)
	record.Trove:Destroy()
	records[player] = nil
end

function Module.getRecord(player: Player): PlayerRecord?
	return records[player]
end

function Module.init() end

function Module.start()
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)

	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
end

return Module
