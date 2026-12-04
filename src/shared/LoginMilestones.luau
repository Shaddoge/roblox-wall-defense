--!strict

--[[
	Login Days milestones: reaching Days grants a Title named Name. Names are
	placeholders for each game to replace. Never change a milestone's Days
	once Players hold its Title, since the saved id is built from it.
]]

export type Milestone = {
	Days: number,
	Name: string,
}

-- Fewest days first
local MILESTONES: { Milestone } = {
	{ Days = 7, Name = "Regular" },
	{ Days = 30, Name = "Veteran" },
	{ Days = 100, Name = "Legend" },
}

local previousDays = 0
for _, milestone in MILESTONES do
	if milestone.Days <= previousDays or milestone.Days % 1 ~= 0 then
		error(`Login milestone {milestone.Days} must be a whole number above the one before it`)
	end
	previousDays = milestone.Days
end

local Module = {
	Milestones = MILESTONES,
}

function Module.findByDays(days: number): Milestone?
	for _, milestone in MILESTONES do
		if milestone.Days == days then
			return milestone
		end
	end
	return nil
end

return Module
