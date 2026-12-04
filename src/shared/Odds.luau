--!strict

--[[
	Shared helpers for configured chances, such as Gacha Rarities and Free Spin
	Prizes. Chances are percentages that must add up to exactly 100, so the
	odds shown to Players are the odds the server rolls.
]]

-- Floating-point sums such as 33.3 + 33.3 + 33.4 miss 100 by a hair
local TOTAL_TOLERANCE = 1e-6

export type Entry = {
	Chance: number,
}

local Module = {}

--[[
	Errors, naming the config, unless every chance is a non-negative number
	and they add up to 100. Configs call this when they load, so a bad edit
	fails the moment the game starts rather than mid-draw.
]]
function Module.validate<T>(entries: { T & Entry }, configName: string)
	if #entries == 0 then
		error(`{configName} has no entries`)
	end

	local total = 0
	for index, entry in entries do
		local chance = entry.Chance
		-- chance ~= chance catches NaN, which passes every range check
		if chance ~= chance or chance < 0 or chance == math.huge then
			error(`{configName} entry {index} has an invalid Chance: {chance}`)
		end
		total += chance
	end

	if math.abs(total - 100) > TOTAL_TOLERANCE then
		error(`{configName} chances add up to {total}, not 100`)
	end
end

--[[
	Picks one entry using the configured chances. Entries with a Chance of 0
	are never picked.
]]
function Module.pick<T>(entries: { T & Entry }, random: Random): T & Entry
	local roll = random:NextNumber(0, 100)
	local cumulative = 0
	for _, entry in entries do
		cumulative += entry.Chance
		if roll < cumulative then
			return entry
		end
	end

	-- A roll of exactly 100, or a total a hair under it, lands on the last
	-- entry that can be picked
	for index = #entries, 1, -1 do
		if entries[index].Chance > 0 then
			return entries[index]
		end
	end
	error("Odds.pick needs at least one entry with a Chance above 0")
end

--[[
	Picks one entry with a chance proportional to its Weight. Weights are
	relative, so they need not add up to anything. Callers check that every
	Weight is above 0 when their config loads.
]]
function Module.pickByWeight<T>(entries: { T & { Weight: number } }, random: Random): T & { Weight: number }
	local total = 0
	for _, entry in entries do
		total += entry.Weight
	end

	local roll = random:NextNumber(0, total)
	local cumulative = 0
	for _, entry in entries do
		cumulative += entry.Weight
		if roll < cumulative then
			return entry
		end
	end
	-- A roll of exactly the total lands on the last entry
	return entries[#entries]
end

return Module
