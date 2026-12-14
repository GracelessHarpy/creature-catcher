--!strict
-- Every catchable creature. Income is cash per second while it sits on your base.
-- Difficulty is compared to bait Power: chance ~= Power / Difficulty (clamped).

export type Creature = {
	Id: string,
	Name: string,
	Zone: string,
	Rarity: string,
	Income: number,
	Difficulty: number,
	Color: Color3,
	Size: number,
	Shape: "Ball" | "Block",
	-- Weekly limited creatures only:
	Limited: boolean?,
	Accessory: string?, -- "Horns" | "Halo" | "Wings" | "Crown"
	TierIncome: { number }?, -- income by the zone number it was caught in
	TierDifficulty: { number }?,
}

local function c(
	id: string,
	zone: string,
	rarity: string,
	income: number,
	difficulty: number,
	color: Color3,
	size: number,
	shape: ("Ball" | "Block")?
): Creature
	-- Display name is the id with spaces before capitals: "SunMane" -> "Sun Mane".
	local name = id:gsub("(%l)(%u)", "%1 %2")
	return {
		Id = id,
		Name = name,
		Zone = zone,
		Rarity = rarity,
		Income = income,
		Difficulty = difficulty,
		Color = color,
		Size = size,
		Shape = shape or "Ball",
	}
end

local rgb = Color3.fromRGB

local List: { Creature } = {
	-- Sunny Meadow
	c("Puffbun", "Meadow", "Common", 1, 1.1, rgb(255, 230, 240), 2.5),
	c("Sprigling", "Meadow", "Common", 2, 1.4, rgb(120, 210, 90), 2.2),
	c("Mossnail", "Meadow", "Uncommon", 5, 2.5, rgb(90, 140, 60), 2.6, "Block"),
	c("Dewdrake", "Meadow", "Rare", 14, 5, rgb(110, 200, 255), 3),
	c("SunMane", "Meadow", "Epic", 40, 12, rgb(255, 200, 60), 3.4),
	c("Petalwyrm", "Meadow", "Legendary", 150, 35, rgb(255, 140, 200), 3.8),
	c("Glimmerfox", "Meadow", "Mythic", 600, 90, rgb(255, 250, 200), 4),

	-- Glowwood Forest
	c("Glowmoth", "Glowwood", "Common", 15, 3, rgb(200, 255, 150), 2.4),
	c("Barkbear", "Glowwood", "Common", 22, 4, rgb(120, 80, 50), 3.2, "Block"),
	c("Lumishroom", "Glowwood", "Uncommon", 55, 7, rgb(80, 220, 200), 2.6),
	c("Owlantern", "Glowwood", "Rare", 140, 15, rgb(255, 170, 60), 3),
	c("Vinecat", "Glowwood", "Epic", 400, 35, rgb(60, 170, 80), 3.2),
	c("Elderstag", "Glowwood", "Legendary", 1_500, 100, rgb(200, 255, 230), 4.2, "Block"),
	c("Nightbloom", "Glowwood", "Mythic", 6_000, 260, rgb(40, 20, 90), 4.2),

	-- Crystal Caves
	c("Shardling", "Crystal", "Common", 180, 9, rgb(170, 220, 255), 2.4, "Block"),
	c("Geodrop", "Crystal", "Common", 260, 12, rgb(140, 120, 255), 2.6),
	c("Prismole", "Crystal", "Uncommon", 650, 21, rgb(255, 150, 255), 2.8),
	c("Quartzowl", "Crystal", "Rare", 1_700, 45, rgb(240, 240, 255), 3.2),
	c("Amethyrm", "Crystal", "Epic", 4_800, 105, rgb(160, 60, 220), 3.6),
	c("Diamaw", "Crystal", "Legendary", 18_000, 300, rgb(200, 250, 255), 4.2, "Block"),
	c("Voidgem", "Crystal", "Mythic", 72_000, 780, rgb(20, 10, 40), 4.4),

	-- Ember Volcano
	c("Cindertoad", "Volcano", "Common", 2_200, 27, rgb(200, 80, 30), 2.8),
	c("Ashpup", "Volcano", "Common", 3_200, 36, rgb(90, 90, 90), 2.6),
	c("Magmaroo", "Volcano", "Uncommon", 8_000, 63, rgb(255, 110, 20), 3.2),
	c("Flarehawk", "Volcano", "Rare", 21_000, 135, rgb(255, 60, 30), 3.2),
	c("Obsidigon", "Volcano", "Epic", 60_000, 315, rgb(30, 20, 25), 3.8, "Block"),
	c("Phoenixling", "Volcano", "Legendary", 220_000, 900, rgb(255, 200, 80), 4.2),
	c("Infernova", "Volcano", "Mythic", 900_000, 2_300, rgb(255, 40, 90), 4.6),
}

-- Weekly limited creatures (see Weekly.luau for the schedule). They can appear in any
-- zone, and are worth more when caught in a later zone, about the same as a Legendary there.
local LIMITED_INCOME = { 150, 1_500, 18_000, 220_000 }
local LIMITED_DIFFICULTY = { 30, 90, 270, 800 }

local function limited(id: string, color: Color3, accessory: string, shape: ("Ball" | "Block")?): Creature
	local creature = c(id, "Weekly", "Limited", LIMITED_INCOME[1], LIMITED_DIFFICULTY[1], color, 3.6, shape)
	creature.Limited = true
	creature.Accessory = accessory
	creature.TierIncome = LIMITED_INCOME
	creature.TierDifficulty = LIMITED_DIFFICULTY
	return creature
end

local Limited: { Creature } = {
	limited("Frostfang", rgb(150, 220, 255), "Horns"),
	limited("Jinglepuff", rgb(220, 40, 50), "Crown"),
	limited("Sparklet", rgb(255, 215, 80), "Halo"),
	limited("Snowlet", rgb(245, 250, 255), "Wings"),
	limited("Aurorabbit", rgb(70, 230, 190), "Halo"),
	limited("Blizzardon", rgb(50, 80, 200), "Horns", "Block"),
	limited("Cocoaloaf", rgb(130, 80, 50), "Crown", "Block"),
	limited("Heartling", rgb(255, 110, 170), "Wings"),
}

local byId: { [string]: Creature } = {}
for _, creature in Limited do
	byId[creature.Id] = creature
end
local byZone: { [string]: { Creature } } = {}
for _, creature in List do
	byId[creature.Id] = creature
	byZone[creature.Zone] = byZone[creature.Zone] or {}
	table.insert(byZone[creature.Zone], creature)
end

-- A "key" is how an owned or wild creature is stored: "Puffbun", "Puffbun:Golden",
-- or for weekly creatures "Frostfang:Normal:2" (the last part is the zone number it was caught in).
local Variants = require(script.Parent.Variants)

local Creatures = {
	List = List, -- regular creatures only
	Limited = Limited,
	ById = byId, -- regular and limited
	ByZone = byZone,
}

function Creatures.MakeKey(id: string, variantId: string?, tier: number?): string
	if tier then
		return id .. ":" .. (variantId or "Normal") .. ":" .. tier
	end
	if variantId and variantId ~= "Normal" then
		return id .. ":" .. variantId
	end
	return id
end

function Creatures.Get(key: string): Creature?
	local id = string.split(key, ":")[1]
	return byId[id]
end

function Creatures.VariantOf(key: string): Variants.Variant
	local variantId = string.split(key, ":")[2]
	return (variantId and Variants.ById[variantId]) or Variants.Normal
end

local function tierValue(key: string, values: { number }?, fallback: number): number
	if not values then
		return fallback
	end
	local tier = tonumber(string.split(key, ":")[3]) or 1
	return values[math.clamp(tier, 1, #values)]
end

function Creatures.Income(key: string): number
	local def = Creatures.Get(key)
	if not def then
		return 0
	end
	return tierValue(key, def.TierIncome, def.Income) * Creatures.VariantOf(key).IncomeMult
end

function Creatures.Difficulty(key: string): number
	local def = Creatures.Get(key)
	if not def then
		return math.huge
	end
	return tierValue(key, def.TierDifficulty, def.Difficulty) * Creatures.VariantOf(key).DifficultyMult
end

-- "Golden Puffbun" or just "Puffbun".
function Creatures.DisplayName(key: string): string
	local def = Creatures.Get(key)
	local variant = Creatures.VariantOf(key)
	local name = if def then def.Name else key
	return if variant.Order > 0 then variant.Name .. " " .. name else name
end

return Creatures
