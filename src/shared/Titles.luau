--!strict

--[[
	Title ids and their display names. A Player's profile stores only the id,
	built from a Season, Stat and tier ("S1.SoloWins.Top10") or a Login Days
	milestone ("Login.7"), so renaming a Stat or milestone never changes what
	Players own; the name is worked out here when it is shown.
]]

local LeaderboardPrizes = require(script.Parent.LeaderboardPrizes)
local LeaderboardState = require(script.Parent.LeaderboardState)
local LoginMilestones = require(script.Parent.LoginMilestones)

local Module = {}

function Module.getPrizeId(season: number, stat: LeaderboardState.Stat, tierId: string): string
	return `S{season}.{stat}.{tierId}`
end

function Module.getLoginId(days: number): string
	return `Login.{days}`
end

-- The text to show for a Title id; an id nothing recognizes shows as it is
function Module.getDisplayName(titleId: string): string
	local season, statId, tierId = string.match(titleId, "^S(%d+)%.(%w+)%.(%w+)$")
	if season ~= nil and statId ~= nil and tierId ~= nil then
		local tier = LeaderboardPrizes.findTier(tierId)
		for _, stat in LeaderboardState.Stats do
			if stat.Id == statId and tier ~= nil then
				return `S{season} {stat.TitleName} {tier.DisplayName}`
			end
		end
		return titleId
	end

	local days = string.match(titleId, "^Login%.(%d+)$")
	if days ~= nil then
		local milestone = LoginMilestones.findByDays(tonumber(days) :: number)
		if milestone ~= nil then
			return milestone.Name
		end
	end
	return titleId
end

return Module
