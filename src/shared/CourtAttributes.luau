--!strict

--[[
	Attributes the server sets on a Court's model for the Court's participants
	to show, and clients only read. They replicate with the model, so a client
	that syncs late sees them without a message. (A Wall's Lives show as the
	height of its part, which replicates too.)
]]

local Module = {}

-- UserId of the Player who owns the Territory
function Module.owner(territoryId: string): string
	return `Owner{territoryId}`
end

-- Set once the Territory's owner is eliminated: the UserId of the Player
-- credited with the goal, or 0 for a self goal (the owner struck last, or
-- nobody did, and there is more than one opponent)
function Module.scorer(territoryId: string): string
	return `Scorer{territoryId}`
end

-- Set while the ball rests before a launch, and cleared when it launches: the
-- server time of the launch, where the ball starts (world position) and its
-- direction (world, horizontal, unit). Clients draw an arrow from them.
Module.LaunchAt = "LaunchAt"
Module.LaunchFrom = "LaunchFrom"
Module.LaunchDirection = "LaunchDirection"

-- The Speed Tier in force (a whole number from 0, see BallSpeedTiers), from
-- which clients predict a Strike's speed
Module.SpeedTier = "SpeedTier"

return Module
