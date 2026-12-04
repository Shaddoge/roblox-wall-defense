--!strict

-- The shape of each Player's private data, which the server replicates through
-- Replica to that Player only. Shared so both sides agree on the token and
-- keys. Other Players see only what PlayerAttributes publishes.

local Module = {
	Token = "PlayerData",
}

export type Data = {
	Coins: number,
	FreeSpins: number,
	-- Server time (workspace:GetServerTimeNow) when the next Free Spin is
	-- earned; nil while the Player holds the maximum
	NextFreeSpinAt: number?,
	-- Cosmetic ids the Player owns
	OwnedCosmetics: { [string]: boolean },
	-- Cosmetic Slot to the equipped Cosmetic's id
	EquippedCosmetics: { [string]: string },
	-- Title ids the Player holds
	Titles: { [string]: boolean },
	-- "" when no Title is equipped
	EquippedTitle: string,
}

export type Key =
	"Coins"
	| "FreeSpins"
	| "NextFreeSpinAt"
	| "OwnedCosmetics"
	| "EquippedCosmetics"
	| "Titles"
	| "EquippedTitle"

return Module
