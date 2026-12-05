--!strict

--[[
	Every Gacha (Pack): its price, its odds per Rarity and the Cosmetics it
	can grant. A draw picks a Rarity with the Pack's chances, then one of the
	Pack's items of that Rarity, weighted by each item's Weight. Drawing one
	already owned refunds that Rarity's DuplicateRefund instead. Shared so
	the stations show the same odds the server rolls.

	The Starter Pack draws from every item; each category Pack draws only from
	one Slot's items. Each Gacha station in the world names its Pack in a
	GachaId attribute. The values are placeholders that each game replaces.
]]

local CosmeticCatalog = require(script.Parent.CosmeticCatalog)
local Odds = require(script.Parent.Odds)

export type RarityOdds = {
	Rarity: CosmeticCatalog.Rarity,
	-- Percent; all Rarities in a Pack add up to 100
	Chance: number,
	-- Coins returned for a duplicate; always less than the Pack's price
	DuplicateRefund: number,
}

export type PackItem = {
	CosmeticId: string,
	-- Relative to the other items of the same Rarity in this Pack
	Weight: number,
}

export type Pack = {
	-- Referenced by station GachaId attributes; never saved
	Id: string,
	DisplayName: string,
	-- Coins per draw
	Price: number,
	Rarities: { RarityOdds },
	Items: { PackItem },
}

export type ItemChance = {
	Cosmetic: CosmeticCatalog.Cosmetic,
	-- Percent chance that one draw grants this item
	Chance: number,
}

export type RarityGroup = {
	Rarity: CosmeticCatalog.Rarity,
	-- Percent chance that one draw lands on this Rarity
	Chance: number,
	Items: { ItemChance },
}

local EQUIPMENT_ITEMS: { PackItem } = {
	{ CosmeticId = "EquipmentSkin.Gray", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Crimson", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Forest", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Sand", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Ocean", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Gold", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Neon", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Carbon", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Magma", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Frost", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Crystal", Weight = 1 },
	{ CosmeticId = "EquipmentSkin.Galaxy", Weight = 1 },
}

local PROJECTILE_ITEMS: { PackItem } = {
	{ CosmeticId = "ProjectileSkin.Classic", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Red", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Blue", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Lime", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Chrome", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Toxic", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Neon", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Ice", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Ember", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Storm", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Glitch", Weight = 1 },
	{ CosmeticId = "ProjectileSkin.Nebula", Weight = 1 },
}

local TRAIL_ITEMS: { PackItem } = {
	{ CosmeticId = "Trail.White", Weight = 1 },
	{ CosmeticId = "Trail.Red", Weight = 1 },
	{ CosmeticId = "Trail.Blue", Weight = 1 },
	{ CosmeticId = "Trail.Green", Weight = 1 },
	{ CosmeticId = "Trail.Flame", Weight = 1 },
	{ CosmeticId = "Trail.Frost", Weight = 1 },
	{ CosmeticId = "Trail.Electric", Weight = 1 },
	{ CosmeticId = "Trail.Toxic", Weight = 1 },
	{ CosmeticId = "Trail.Stardust", Weight = 1 },
	{ CosmeticId = "Trail.Glitch", Weight = 1 },
	{ CosmeticId = "Trail.Shadow", Weight = 1 },
	{ CosmeticId = "Trail.Rainbow", Weight = 1 },
}

local KO_EFFECT_ITEMS: { PackItem } = {
	{ CosmeticId = "GoalEffect.Poof", Weight = 1 },
	{ CosmeticId = "GoalEffect.WaterSplash", Weight = 1 },
	{ CosmeticId = "GoalEffect.Smoke", Weight = 1 },
	{ CosmeticId = "GoalEffect.InkSplash", Weight = 1 },
	{ CosmeticId = "GoalEffect.Lightning", Weight = 1 },
	{ CosmeticId = "GoalEffect.FireBurst", Weight = 1 },
	{ CosmeticId = "GoalEffect.IceShatter", Weight = 1 },
	{ CosmeticId = "GoalEffect.Hearts", Weight = 1 },
	{ CosmeticId = "GoalEffect.Disintegrate", Weight = 1 },
	{ CosmeticId = "GoalEffect.Meteor", Weight = 1 },
	{ CosmeticId = "GoalEffect.PixelBurst", Weight = 1 },
	{ CosmeticId = "GoalEffect.BlackHole", Weight = 1 },
}

local WIN_EFFECT_ITEMS: { PackItem } = {
	{ CosmeticId = "WinEffect.Confetti", Weight = 1 },
	{ CosmeticId = "WinEffect.Stars", Weight = 1 },
	{ CosmeticId = "WinEffect.Bubbles", Weight = 1 },
	{ CosmeticId = "WinEffect.Streamers", Weight = 1 },
	{ CosmeticId = "WinEffect.GoldenSparkles", Weight = 1 },
	{ CosmeticId = "WinEffect.Spotlight", Weight = 1 },
	{ CosmeticId = "WinEffect.Hearts", Weight = 1 },
	{ CosmeticId = "WinEffect.VictoryAura", Weight = 1 },
	{ CosmeticId = "WinEffect.Fireworks", Weight = 1 },
	{ CosmeticId = "WinEffect.Aurora", Weight = 1 },
	{ CosmeticId = "WinEffect.DiscoParty", Weight = 1 },
	{ CosmeticId = "WinEffect.Celestial", Weight = 1 },
}

local STARTER_ITEMS: { PackItem } = {}
for _, items in { EQUIPMENT_ITEMS, PROJECTILE_ITEMS, TRAIL_ITEMS, KO_EFFECT_ITEMS, WIN_EFFECT_ITEMS } do
	for _, item in items do
		table.insert(STARTER_ITEMS, item)
	end
end

local STARTER_RARITIES: { RarityOdds } = {
	{ Rarity = "Common", Chance = 60, DuplicateRefund = 25 },
	{ Rarity = "Rare", Chance = 30, DuplicateRefund = 40 },
	{ Rarity = "Epic", Chance = 9, DuplicateRefund = 60 },
	{ Rarity = "Legendary", Chance = 1, DuplicateRefund = 80 },
}

local CATEGORY_RARITIES: { RarityOdds } = {
	{ Rarity = "Common", Chance = 60, DuplicateRefund = 40 },
	{ Rarity = "Rare", Chance = 30, DuplicateRefund = 60 },
	{ Rarity = "Epic", Chance = 9, DuplicateRefund = 90 },
	{ Rarity = "Legendary", Chance = 1, DuplicateRefund = 120 },
}

local PACKS: { Pack } = {
	{
		Id = "Starter",
		DisplayName = "Starter Pack",
		Price = 100,
		Rarities = STARTER_RARITIES,
		Items = STARTER_ITEMS,
	},
	{
		Id = "EquipmentSkin",
		DisplayName = "Equipment Skin Pack",
		Price = 150,
		Rarities = CATEGORY_RARITIES,
		Items = EQUIPMENT_ITEMS,
	},
	{
		Id = "ProjectileSkin",
		DisplayName = "Projectile Skin Pack",
		Price = 150,
		Rarities = CATEGORY_RARITIES,
		Items = PROJECTILE_ITEMS,
	},
	{
		Id = "Trail",
		DisplayName = "Trail Pack",
		Price = 150,
		Rarities = CATEGORY_RARITIES,
		Items = TRAIL_ITEMS,
	},
	{
		Id = "GoalEffect",
		DisplayName = "Goal Effect Pack",
		Price = 150,
		Rarities = CATEGORY_RARITIES,
		Items = KO_EFFECT_ITEMS,
	},
	{
		Id = "WinEffect",
		DisplayName = "Win Effect Pack",
		Price = 150,
		Rarities = CATEGORY_RARITIES,
		Items = WIN_EFFECT_ITEMS,
	},
}

local packsById: { [string]: Pack? } = {}

local function isWholeAmount(value: number): boolean
	return value >= 0 and value % 1 == 0 and value ~= math.huge
end

local function getRarity(cosmeticId: string): CosmeticCatalog.Rarity
	return (CosmeticCatalog.get(cosmeticId) :: CosmeticCatalog.Cosmetic).Rarity
end

local function validate(pack: Pack)
	local name = `Gacha "{pack.Id}"`
	if packsById[pack.Id] ~= nil then
		error(`{name} is listed twice`)
	end
	if not isWholeAmount(pack.Price) or pack.Price == 0 then
		error(`{name} Price must be a positive whole number, got {pack.Price}`)
	end
	Odds.validate(pack.Rarities, `{name} Rarities`)

	local chancesByRarity: { [string]: number? } = {}
	for _, odds in pack.Rarities do
		if not isWholeAmount(odds.DuplicateRefund) or odds.DuplicateRefund >= pack.Price then
			error(`{name} {odds.Rarity} DuplicateRefund must be a whole number below the Price`)
		end
		chancesByRarity[odds.Rarity] = odds.Chance
	end

	local itemCountsByRarity: { [string]: number? } = {}
	local listed: { [string]: boolean? } = {}
	for _, item in pack.Items do
		local cosmetic = CosmeticCatalog.get(item.CosmeticId)
		if cosmetic == nil then
			error(`{name} lists an unknown Cosmetic "{item.CosmeticId}"`)
		end
		if listed[item.CosmeticId] then
			error(`{name} lists "{item.CosmeticId}" twice`)
		end
		-- item.Weight ~= item.Weight catches NaN, which passes every range check
		if item.Weight ~= item.Weight or item.Weight <= 0 or item.Weight == math.huge then
			error(`{name} "{item.CosmeticId}" needs a Weight above 0`)
		end
		local chance = chancesByRarity[cosmetic.Rarity]
		if chance == nil or chance == 0 then
			error(`{name} lists "{item.CosmeticId}", but its Rarity {cosmetic.Rarity} has no chance`)
		end
		listed[item.CosmeticId] = true
		itemCountsByRarity[cosmetic.Rarity] = (itemCountsByRarity[cosmetic.Rarity] or 0) + 1
	end

	for _, odds in pack.Rarities do
		if odds.Chance > 0 and itemCountsByRarity[odds.Rarity] == nil then
			error(`{name} can draw {odds.Rarity}, but lists no item of that Rarity`)
		end
	end
end

for _, pack in PACKS do
	validate(pack)
	packsById[pack.Id] = pack
end

local Module = {
	Packs = PACKS,
}

function Module.get(id: string): Pack?
	return packsById[id]
end

--[[
	The Pack's items of one Rarity, which a draw picks from by Weight.
]]
function Module.getItemsByRarity(pack: Pack, rarity: CosmeticCatalog.Rarity): { PackItem }
	local matching = {}
	for _, item in pack.Items do
		if getRarity(item.CosmeticId) == rarity then
			table.insert(matching, item)
		end
	end
	return matching
end

--[[
	The Pack's odds for display, one group per Rarity it can draw, from the
	rarest down. Each item's chance is its Rarity's chance shared among that
	Rarity's items by Weight; items keep the Pack's order.
]]
function Module.getRarityGroups(pack: Pack): { RarityGroup }
	local groups = {}
	for index = #CosmeticCatalog.Rarities, 1, -1 do
		local rarity = CosmeticCatalog.Rarities[index].Id
		local rarityChance = 0
		for _, odds in pack.Rarities do
			if odds.Rarity == rarity then
				rarityChance = odds.Chance
			end
		end

		local items = Module.getItemsByRarity(pack, rarity)
		if rarityChance == 0 or #items == 0 then
			continue
		end
		local totalWeight = 0
		for _, item in items do
			totalWeight += item.Weight
		end

		local itemChances = {}
		for _, item in items do
			table.insert(itemChances, {
				Cosmetic = CosmeticCatalog.get(item.CosmeticId) :: CosmeticCatalog.Cosmetic,
				Chance = rarityChance * item.Weight / totalWeight,
			})
		end
		table.insert(groups, { Rarity = rarity, Chance = rarityChance, Items = itemChances })
	end
	return groups
end

return Module
