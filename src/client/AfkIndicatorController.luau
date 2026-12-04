--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)
local Trove = require(ReplicatedStorage.Packages.trove)

local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)

local Children = Fusion.Children

-- Billboard sizes in studs, so the label scales with distance like the head
local LABEL_SIZE = UDim2.fromScale(4, 1.2)
local LABEL_OFFSET = Vector3.new(0, 2.5, 0)
local LABEL_MAX_DISTANCE = 100
local LABEL_COLOR = Color3.fromRGB(230, 230, 230)
local CHARACTER_LOAD_TIMEOUT_SECONDS = 5

local Module = {}

local playerTroves: { [Player]: Trove.Trove? } = {}

local function isAfk(player: Player): boolean
	return player:GetAttribute(PlayerAttributes.Afk) == true
end

local function buildLabelAsync(
	player: Player,
	character: Model,
	isShown: Fusion.Value<boolean>,
	scope: Fusion.Scope<typeof(Fusion)>
)
	local head = character:WaitForChild("Head", CHARACTER_LOAD_TIMEOUT_SECONDS)
	if head == nil or player.Character ~= character then
		return
	end

	scope:New("BillboardGui")({
		Name = "AfkIndicator",
		Size = LABEL_SIZE,
		StudsOffset = LABEL_OFFSET,
		MaxDistance = LABEL_MAX_DISTANCE,
		LightInfluence = 0,
		Enabled = isShown,
		Parent = head,

		[Children] = scope:New("TextLabel")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "AFK",
			TextScaled = true,
			TextColor3 = LABEL_COLOR,
			TextStrokeTransparency = 0,
			FontFace = Font.fromEnum(Enum.Font.GothamBold),
		}),
	})
end

local function watchPlayer(player: Player)
	local trove = Trove.new()
	playerTroves[player] = trove

	local scope = Fusion.scoped(Fusion)
	trove:Add(function()
		Fusion.doCleanup(scope)
	end)
	local isShown: Fusion.Value<boolean> = scope:Value(isAfk(player))

	trove:Connect(player:GetAttributeChangedSignal(PlayerAttributes.Afk), function()
		isShown:set(isAfk(player))
	end)

	-- Each character gets its own label, cleaned up when it is removed
	local function onCharacterAdded(character: Model)
		local characterScope = scope:innerScope()
		table.insert(
			characterScope,
			character.AncestryChanged:Connect(function()
				if character.Parent == nil then
					Fusion.doCleanup(characterScope)
				end
			end)
		)
		task.spawn(buildLabelAsync, player, character, isShown, characterScope)
	end

	trove:Connect(player.CharacterAdded, onCharacterAdded)
	local character = player.Character
	if character ~= nil then
		onCharacterAdded(character)
	end
end

local function onPlayerRemoving(player: Player)
	local trove = playerTroves[player]
	if trove ~= nil then
		trove:Destroy()
		playerTroves[player] = nil
	end
end

function Module.init() end

function Module.start()
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return Module
