--!strict

--[[
	How Free Spins are earned and what one can win. Shared so the Store shows
	the same chances the server rolls.

	The values are placeholders that each game replaces. Prizes are Coins
	only for now; another kind of Prize, such as a Cosmetic, needs a new Kind
	here and its grant in FreeSpinService.
]]

local Odds = require(script.Parent.Odds)

export type Prize = {
	Kind: "Coins",
	Amount: number,
	-- Percent; all Prizes add up to 100
	Chance: number,
}

export type FreeSpinConfig = {
	-- Time in the server that earns one spin; the timer is never saved
	IntervalSeconds: number,
	-- Saved spins stop building up here until one is used
	MaxSpins: number,
	Prizes: { Prize },
}

local Module: FreeSpinConfig = {
	IntervalSeconds = 20 * 60,
	MaxSpins = 3,
	Prizes = {
		{ Kind = "Coins", Amount = 25, Chance = 40 },
		{ Kind = "Coins", Amount = 50, Chance = 30 },
		{ Kind = "Coins", Amount = 100, Chance = 20 },
		{ Kind = "Coins", Amount = 250, Chance = 10 },
	},
}

if Module.IntervalSeconds <= 0 then
	error(`Free Spin IntervalSeconds must be above 0, got {Module.IntervalSeconds}`)
end
if Module.MaxSpins < 1 or Module.MaxSpins % 1 ~= 0 then
	error(`Free Spin MaxSpins must be a whole number of at least 1, got {Module.MaxSpins}`)
end
Odds.validate(Module.Prizes, "Free Spin Prizes")
for index, prize in Module.Prizes do
	if prize.Amount <= 0 or prize.Amount % 1 ~= 0 then
		error(`Free Spin Prize {index} must grant a positive whole number of Coins`)
	end
end

return Module
