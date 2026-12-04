--!strict

-- What the server answers to a Gacha draw or Free Spin request, so the Gacha
-- station or Free Spin wheel can show the outcome. The Player's Coins, spins and Cosmetics themselves
-- arrive through their PlayerData Replica.

export type DrawResult =
	{
		Success: true,
		CosmeticId: string,
		-- True when the Player already owned it and received Refund Coins instead
		IsDuplicate: boolean,
		Refund: number,
	}
	| {
		Success: false,
	}

export type SpinResult =
	{
		Success: true,
		Kind: "Coins",
		Amount: number,
		-- Position in FreeSpinConfig.Prizes, so the wheel lands on its segment
		PrizeIndex: number,
	}
	| {
		Success: false,
	}

return {}
