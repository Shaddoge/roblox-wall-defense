--!strict

--[[
	Coins granted by Arena Matches, with an optional override per Arena Mode.
	Free Battle grants no Coins, so it has no entry. The values are
	placeholders that each game replaces.
]]

local ArenaModes = require(script.Parent.ArenaModes)

export type Rewards = {
	-- Every starting Participant still in the server when the Match ends,
	-- eliminated ones included
	CompletionCoins: number,
	-- Added for each member of the winning Team
	WinCoins: number,
	-- Per credited Goal
	KoCoins: number,
	-- Per credited assist, for modes that define assists
	AssistCoins: number,
}

local DEFAULT: Rewards = {
	CompletionCoins = 20,
	WinCoins = 40,
	KoCoins = 10,
	AssistCoins = 5,
}

-- Arena Mode id to the Rewards that replace the default for it
local MODE_OVERRIDES: { [string]: Rewards } = {}

local function validate(rewards: Rewards, name: string)
	for field, amount in rewards :: { [string]: number } do
		if amount < 0 or amount % 1 ~= 0 or amount == math.huge then
			error(`{name} {field} must be a whole number of at least 0, got {amount}`)
		end
	end
end

validate(DEFAULT, "Default Arena Rewards")
for modeId, rewards in MODE_OVERRIDES do
	if ArenaModes.get(modeId) == nil then
		error(`Arena Rewards override names an unknown Arena Mode "{modeId}"`)
	end
	validate(rewards, `Arena Rewards for "{modeId}"`)
end

local Module = {}

function Module.getForMode(modeId: string): Rewards
	return MODE_OVERRIDES[modeId] or DEFAULT
end

return Module
