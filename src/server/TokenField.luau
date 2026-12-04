--!strict

--[[
	Placeholder Free Battle mechanic: tokens appear over an area, and touching
	one gives its collector Points. It exists to exercise Sessions, Points and
	server-side validation, and a real game replaces it with its own mechanic.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trove = require(ReplicatedStorage.Packages.trove)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)

local TOKEN_COUNT = 12
local RESPAWN_DELAY_SECONDS = 3
local POINTS_PER_TOKEN = 1
-- A touch from farther away means the character position was faked
local MAX_COLLECT_DISTANCE = 10
local COLLECT_COOLDOWN_SECONDS = 0.15
local TOKEN_SIZE = Vector3.new(2, 2, 2)
local TOKEN_COLOR = Color3.fromRGB(255, 205, 40)

local SessionModule = require(script.Parent.Session)
type Session = SessionModule.Session

local Module = {}
Module.__index = Module

export type TokenField = typeof(setmetatable(
	{} :: {
		_Session: Session,
		_Area: BasePart,
		_Folder: Folder,
		_Random: Random,
		_Cooldowns: { [Player]: Cooldown.Cooldown? },
		_Trove: Trove.Trove,
		_IsDestroyed: boolean,
	},
	Module
))

--[[
	Starts spawning tokens over the top of area, a flat invisible part. Tokens
	only count for Participants of session.
]]
function Module.new(session: Session, area: BasePart): TokenField
	local trove = Trove.new()
	local folder = Instance.new("Folder")
	folder.Name = "Tokens"
	folder.Parent = area.Parent
	trove:Add(folder)

	local self = setmetatable({
		_Session = session,
		_Area = area,
		_Folder = folder,
		_Random = Random.new(),
		_Cooldowns = {},
		_Trove = trove,
		_IsDestroyed = false,
	}, Module)

	trove:Connect(session.ParticipantRemoved, function(player: Player)
		self._Cooldowns[player] = nil
	end)

	for _ = 1, TOKEN_COUNT do
		self:_SpawnToken()
	end
	return self
end

function Module._SpawnToken(self: TokenField)
	local area = self._Area
	local offset =
		Vector3.new((self._Random:NextNumber() - 0.5) * area.Size.X, 0, (self._Random:NextNumber() - 0.5) * area.Size.Z)

	local token = Instance.new("Part")
	token.Name = "Token"
	token.Shape = Enum.PartType.Ball
	token.Size = TOKEN_SIZE
	token.Color = TOKEN_COLOR
	token.Material = Enum.Material.Neon
	token.Anchored = true
	token.CanCollide = false
	token.CanQuery = false
	token.CastShadow = false
	token.Position = area.CFrame:PointToWorldSpace(offset)
	token.Touched:Connect(function(hit: BasePart)
		self:_OnTokenTouched(token, hit)
	end)
	token.Parent = self._Folder
end

function Module._OnTokenTouched(self: TokenField, token: BasePart, hit: BasePart)
	-- A token already collected can still report touches queued this frame.
	if self._IsDestroyed or token.Parent == nil then
		return
	end

	local character = hit:FindFirstAncestorOfClass("Model")
	local player = if character then Players:GetPlayerFromCharacter(character) else nil
	if character == nil or player == nil or not self._Session:HasParticipant(player) then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or humanoid.Health <= 0 or root == nil then
		return
	end
	if (root.Position - token.Position).Magnitude > MAX_COLLECT_DISTANCE then
		return
	end

	local cooldown = self._Cooldowns[player] or Cooldown.new(COLLECT_COOLDOWN_SECONDS)
	self._Cooldowns[player] = cooldown
	if not cooldown:TryUse() then
		return
	end

	token:Destroy()
	self._Session:AddPoints(player, POINTS_PER_TOKEN)
	task.delay(RESPAWN_DELAY_SECONDS, function()
		if not self._IsDestroyed then
			self:_SpawnToken()
		end
	end)
end

--[[
	Removes every token and stops spawning. Safe to call more than once.
]]
function Module.Destroy(self: TokenField)
	if self._IsDestroyed then
		return
	end

	self._IsDestroyed = true
	self._Trove:Destroy()
end

return Module
