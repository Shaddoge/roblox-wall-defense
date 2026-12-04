--!strict

--[[
	The Title tiers granted for each Stat's final weekly ranking, best first.
	A Player receives only the tier their rank falls in. Edit the list to
	change the tiers; it checks itself when required.
]]

export type Tier = {
	-- Part of the Title's saved id, so never change one that Players hold
	Id: string,
	-- Shown in the Title's name, such as "S1 Solo Champion #1"
	DisplayName: string,
	-- The worst rank that still earns this tier
	MaxRank: number,
}

local TIERS: { Tier } = {
	{ Id = "Rank1", DisplayName = "#1", MaxRank = 1 },
	{ Id = "Rank2", DisplayName = "#2", MaxRank = 2 },
	{ Id = "Rank3", DisplayName = "#3", MaxRank = 3 },
	{ Id = "Top10", DisplayName = "Top 10", MaxRank = 10 },
	{ Id = "Top100", DisplayName = "Top 100", MaxRank = 100 },
}

local previousMaxRank = 0
for _, tier in TIERS do
	if tier.MaxRank <= previousMaxRank or tier.MaxRank % 1 ~= 0 then
		error(`Prize tier "{tier.Id}" must end at a whole rank after the tier before it`)
	end
	previousMaxRank = tier.MaxRank
end

local Module = {
	Tiers = TIERS,
	-- Ranks past this earn nothing, so snapshots keep this many
	MaxRank = previousMaxRank,
}

function Module.getTier(rank: number): Tier?
	for _, tier in TIERS do
		if rank <= tier.MaxRank then
			return tier
		end
	end
	return nil
end

function Module.findTier(tierId: string): Tier?
	for _, tier in TIERS do
		if tier.Id == tierId then
			return tier
		end
	end
	return nil
end

return Module
