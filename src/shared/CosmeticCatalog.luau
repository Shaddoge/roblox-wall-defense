--!strict

--[[
	Every Cosmetic a Player can own, the five Slots they are equipped in, and
	the Rarities that set Gacha odds and duplicate refunds. The items here are
	placeholders: each game replaces them with its own, and decides how a mode
	displays them.

	Ids are saved in Player profiles, so never rename or reuse one. Each Pack
	in GachaConfig lists which of these items it can grant.
]]

export type Slot = "EquipmentSkin" | "ProjectileSkin" | "Trail" | "GoalEffect" | "WinEffect"

export type Rarity = "Common" | "Rare" | "Epic" | "Legendary"

export type SlotInfo = {
	Id: Slot,
	DisplayName: string,
}

export type RarityInfo = {
	Id: Rarity,
	DisplayName: string,
	Color: Color3,
}

export type Cosmetic = {
	Id: string,
	DisplayName: string,
	Slot: Slot,
	Rarity: Rarity,
	-- Preview image ("rbxassetid://..."); the Gacha popup draws a placeholder
	-- from the name until one is set
	Image: string?,
}

-- In display order
local SLOTS: { SlotInfo } = {
	{ Id = "EquipmentSkin", DisplayName = "Equipment Skin" },
	{ Id = "ProjectileSkin", DisplayName = "Projectile Skin" },
	{ Id = "Trail", DisplayName = "Trail" },
	{ Id = "GoalEffect", DisplayName = "Goal Effect" },
	{ Id = "WinEffect", DisplayName = "Win Effect" },
}

-- From most to least common
local RARITIES: { RarityInfo } = {
	{ Id = "Common", DisplayName = "Common", Color = Color3.fromRGB(190, 190, 190) },
	{ Id = "Rare", DisplayName = "Rare", Color = Color3.fromRGB(70, 140, 255) },
	{ Id = "Epic", DisplayName = "Epic", Color = Color3.fromRGB(170, 80, 255) },
	{ Id = "Legendary", DisplayName = "Legendary", Color = Color3.fromRGB(255, 180, 40) },
}

local COSMETICS: { Cosmetic } = {
	-- Equipment Skins
	{ Id = "EquipmentSkin.Gray", DisplayName = "Gray", Slot = "EquipmentSkin", Rarity = "Common" },
	{ Id = "EquipmentSkin.Crimson", DisplayName = "Crimson", Slot = "EquipmentSkin", Rarity = "Common" },
	{ Id = "EquipmentSkin.Forest", DisplayName = "Forest", Slot = "EquipmentSkin", Rarity = "Common" },
	{ Id = "EquipmentSkin.Sand", DisplayName = "Sand", Slot = "EquipmentSkin", Rarity = "Common" },

	{ Id = "EquipmentSkin.Ocean", DisplayName = "Ocean", Slot = "EquipmentSkin", Rarity = "Rare" },
	{ Id = "EquipmentSkin.Gold", DisplayName = "Gold", Slot = "EquipmentSkin", Rarity = "Rare" },
	{ Id = "EquipmentSkin.Neon", DisplayName = "Neon", Slot = "EquipmentSkin", Rarity = "Rare" },
	{ Id = "EquipmentSkin.Carbon", DisplayName = "Carbon", Slot = "EquipmentSkin", Rarity = "Rare" },

	{ Id = "EquipmentSkin.Magma", DisplayName = "Magma", Slot = "EquipmentSkin", Rarity = "Epic" },
	{ Id = "EquipmentSkin.Frost", DisplayName = "Frost", Slot = "EquipmentSkin", Rarity = "Epic" },
	{ Id = "EquipmentSkin.Crystal", DisplayName = "Crystal", Slot = "EquipmentSkin", Rarity = "Epic" },

	{ Id = "EquipmentSkin.Galaxy", DisplayName = "Galaxy", Slot = "EquipmentSkin", Rarity = "Legendary" },

	-- Projectile Skins
	{ Id = "ProjectileSkin.Classic", DisplayName = "Classic", Slot = "ProjectileSkin", Rarity = "Common" },
	{ Id = "ProjectileSkin.Red", DisplayName = "Red", Slot = "ProjectileSkin", Rarity = "Common" },
	{ Id = "ProjectileSkin.Blue", DisplayName = "Blue", Slot = "ProjectileSkin", Rarity = "Common" },
	{ Id = "ProjectileSkin.Lime", DisplayName = "Lime", Slot = "ProjectileSkin", Rarity = "Common" },

	{ Id = "ProjectileSkin.Chrome", DisplayName = "Chrome", Slot = "ProjectileSkin", Rarity = "Rare" },
	{ Id = "ProjectileSkin.Toxic", DisplayName = "Toxic", Slot = "ProjectileSkin", Rarity = "Rare" },
	{ Id = "ProjectileSkin.Neon", DisplayName = "Neon", Slot = "ProjectileSkin", Rarity = "Rare" },
	{ Id = "ProjectileSkin.Ice", DisplayName = "Ice", Slot = "ProjectileSkin", Rarity = "Rare" },

	{ Id = "ProjectileSkin.Ember", DisplayName = "Ember", Slot = "ProjectileSkin", Rarity = "Epic" },
	{ Id = "ProjectileSkin.Storm", DisplayName = "Storm", Slot = "ProjectileSkin", Rarity = "Epic" },
	{ Id = "ProjectileSkin.Glitch", DisplayName = "Glitch", Slot = "ProjectileSkin", Rarity = "Epic" },

	{ Id = "ProjectileSkin.Nebula", DisplayName = "Nebula", Slot = "ProjectileSkin", Rarity = "Legendary" },

	-- Trails
	{ Id = "Trail.White", DisplayName = "White Trail", Slot = "Trail", Rarity = "Common" },
	{ Id = "Trail.Red", DisplayName = "Red Trail", Slot = "Trail", Rarity = "Common" },
	{ Id = "Trail.Blue", DisplayName = "Blue Trail", Slot = "Trail", Rarity = "Common" },
	{ Id = "Trail.Green", DisplayName = "Green Trail", Slot = "Trail", Rarity = "Common" },

	{ Id = "Trail.Flame", DisplayName = "Flame Trail", Slot = "Trail", Rarity = "Rare" },
	{ Id = "Trail.Frost", DisplayName = "Frost Trail", Slot = "Trail", Rarity = "Rare" },
	{ Id = "Trail.Electric", DisplayName = "Electric Trail", Slot = "Trail", Rarity = "Rare" },
	{ Id = "Trail.Toxic", DisplayName = "Toxic Trail", Slot = "Trail", Rarity = "Rare" },

	{ Id = "Trail.Stardust", DisplayName = "Stardust Trail", Slot = "Trail", Rarity = "Epic" },
	{ Id = "Trail.Glitch", DisplayName = "Glitch Trail", Slot = "Trail", Rarity = "Epic" },
	{ Id = "Trail.Shadow", DisplayName = "Shadow Trail", Slot = "Trail", Rarity = "Epic" },

	{ Id = "Trail.Rainbow", DisplayName = "Rainbow Trail", Slot = "Trail", Rarity = "Legendary" },

	-- Goal Effects

	{ Id = "GoalEffect.Poof", DisplayName = "Poof", Slot = "GoalEffect", Rarity = "Common" },
	{ Id = "GoalEffect.WaterSplash", DisplayName = "Water Splash", Slot = "GoalEffect", Rarity = "Common" },
	{ Id = "GoalEffect.Smoke", DisplayName = "Smoke", Slot = "GoalEffect", Rarity = "Common" },
	{ Id = "GoalEffect.InkSplash", DisplayName = "Ink Splash", Slot = "GoalEffect", Rarity = "Common" },

	{ Id = "GoalEffect.Lightning", DisplayName = "Lightning", Slot = "GoalEffect", Rarity = "Rare" },
	{ Id = "GoalEffect.FireBurst", DisplayName = "Fire Burst", Slot = "GoalEffect", Rarity = "Rare" },
	{ Id = "GoalEffect.IceShatter", DisplayName = "Ice Shatter", Slot = "GoalEffect", Rarity = "Rare" },
	{ Id = "GoalEffect.Hearts", DisplayName = "Hearts", Slot = "GoalEffect", Rarity = "Rare" },

	{ Id = "GoalEffect.Disintegrate", DisplayName = "Disintegrate", Slot = "GoalEffect", Rarity = "Epic" },
	{ Id = "GoalEffect.Meteor", DisplayName = "Meteor", Slot = "GoalEffect", Rarity = "Epic" },
	{ Id = "GoalEffect.PixelBurst", DisplayName = "Pixel Burst", Slot = "GoalEffect", Rarity = "Epic" },

	{ Id = "GoalEffect.BlackHole", DisplayName = "Black Hole", Slot = "GoalEffect", Rarity = "Legendary" },

	-- Win Effects

	{ Id = "WinEffect.Confetti", DisplayName = "Confetti", Slot = "WinEffect", Rarity = "Common" },
	{ Id = "WinEffect.Stars", DisplayName = "Stars", Slot = "WinEffect", Rarity = "Common" },
	{ Id = "WinEffect.Bubbles", DisplayName = "Bubbles", Slot = "WinEffect", Rarity = "Common" },
	{ Id = "WinEffect.Streamers", DisplayName = "Streamers", Slot = "WinEffect", Rarity = "Common" },

	{ Id = "WinEffect.GoldenSparkles", DisplayName = "Golden Sparkles", Slot = "WinEffect", Rarity = "Rare" },
	{ Id = "WinEffect.Spotlight", DisplayName = "Spotlight", Slot = "WinEffect", Rarity = "Rare" },
	{ Id = "WinEffect.Hearts", DisplayName = "Hearts", Slot = "WinEffect", Rarity = "Rare" },
	{ Id = "WinEffect.VictoryAura", DisplayName = "Victory Aura", Slot = "WinEffect", Rarity = "Rare" },

	{ Id = "WinEffect.Fireworks", DisplayName = "Fireworks", Slot = "WinEffect", Rarity = "Epic" },
	{ Id = "WinEffect.Aurora", DisplayName = "Aurora", Slot = "WinEffect", Rarity = "Epic" },
	{ Id = "WinEffect.DiscoParty", DisplayName = "Disco Party", Slot = "WinEffect", Rarity = "Epic" },

	{ Id = "WinEffect.Celestial", DisplayName = "Celestial", Slot = "WinEffect", Rarity = "Legendary" },
}

local cosmeticsById: { [string]: Cosmetic? } = {}
local slotIds: { [string]: boolean? } = {}
local rarityIds: { [string]: boolean? } = {}

for _, slot in SLOTS do
	slotIds[slot.Id] = true
end
for _, rarity in RARITIES do
	rarityIds[rarity.Id] = true
end
for _, cosmetic in COSMETICS do
	if cosmeticsById[cosmetic.Id] ~= nil then
		error(`Cosmetic id "{cosmetic.Id}" is listed twice`)
	end
	if not slotIds[cosmetic.Slot] then
		error(`Cosmetic "{cosmetic.Id}" has an unknown Slot "{cosmetic.Slot}"`)
	end
	if not rarityIds[cosmetic.Rarity] then
		error(`Cosmetic "{cosmetic.Id}" has an unknown Rarity "{cosmetic.Rarity}"`)
	end
	cosmeticsById[cosmetic.Id] = cosmetic
end

local Module = {
	Slots = SLOTS,
	Rarities = RARITIES,
	Cosmetics = COSMETICS,
}

function Module.get(id: string): Cosmetic?
	return cosmeticsById[id]
end

function Module.isSlot(id: string): boolean
	return slotIds[id] == true
end

return Module
