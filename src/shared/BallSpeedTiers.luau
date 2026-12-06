--!strict

--[[
	The Ball's speeds at a Speed Tier. Pure, so the server's launches and
	Strikes and the client's predicted Strikes read the same numbers.
]]

export type BallRules = {
	Speed: number,
	LaunchSpeed: number,
	StrikeSpeedMultiplier: number,
	PowerStrikeSpeedMultiplier: number,
	MaxSpeed: number,
}

export type SpeedTiers = {
	-- Index 1 is Tier 0, the Round's start
	Multipliers: { number },
	-- Above every other limit, whatever the multipliers say
	AbsoluteMaxSpeed: number,
}

export type Speeds = {
	Base: number,
	-- The most a Strike may give the Ball
	Max: number,
	Strike: number,
	PowerStrike: number,
	Launch: number,
}

local Module = {}

-- The last Tier the table has
function Module.maxTier(tiers: SpeedTiers): number
	return #tiers.Multipliers - 1
end

--[[
	Speeds at a Tier, which is held to 0 through the last Tier. Tiers add to
	the multiplier rather than compounding, and a Strike's speed comes from the
	Base alone, never from the speed the Ball arrived at.
]]
function Module.speeds(rules: BallRules, tiers: SpeedTiers, tier: number): Speeds
	local index = math.clamp(math.floor(tier), 0, Module.maxTier(tiers)) + 1
	local multiplier = tiers.Multipliers[index]
	local max = math.min(rules.MaxSpeed * multiplier, tiers.AbsoluteMaxSpeed)
	local base = math.min(rules.Speed * multiplier, max)
	return {
		Base = base,
		Max = max,
		Strike = math.min(base * rules.StrikeSpeedMultiplier, max),
		PowerStrike = math.min(base * rules.PowerStrikeSpeedMultiplier, max),
		Launch = math.min(rules.LaunchSpeed * multiplier, base),
	}
end

return Module
