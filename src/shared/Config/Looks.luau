--!strict
-- Body features for each creature, built from simple parts in CreatureModel.
-- Any creature not listed here just gets feet and cheeks.
--   Ears:  "Round" | "Pointy" | "Long"
--   Tail:  "Stub" | "Long"
--   Top:   "Leaf" | "Cap" | "Petals" | "Mane" | "Antenna"
--   Wings, Horns, Spikes: true to add them
--   NoFeet: true for creatures that shouldn't have feet

export type Look = {
	Ears: string?,
	Tail: string?,
	Top: string?,
	Wings: boolean?,
	Horns: boolean?,
	Spikes: boolean?,
	NoFeet: boolean?,
}

local Looks: { [string]: Look } = {
	-- Sunny Meadow
	Puffbun = { Ears = "Long", Tail = "Stub" },
	Sprigling = { Top = "Leaf" },
	Mossnail = { Top = "Antenna", NoFeet = true },
	Dewdrake = { Wings = true, Tail = "Long", Horns = true },
	SunMane = { Top = "Mane", Ears = "Round", Tail = "Long" },
	Petalwyrm = { Top = "Petals", Tail = "Long" },
	Glimmerfox = { Ears = "Pointy", Tail = "Long" },

	-- Glowwood Forest
	Glowmoth = { Wings = true, Top = "Antenna" },
	Barkbear = { Ears = "Round", Tail = "Stub" },
	Lumishroom = { Top = "Cap" },
	Owlantern = { Ears = "Pointy", Wings = true },
	Vinecat = { Ears = "Pointy", Tail = "Long", Top = "Leaf" },
	Elderstag = { Horns = true, Ears = "Pointy", Tail = "Stub" },
	Nightbloom = { Top = "Petals", Wings = true },

	-- Crystal Caves
	Shardling = { Spikes = true },
	Geodrop = { Spikes = true, Tail = "Stub" },
	Prismole = { Ears = "Round", Tail = "Stub" },
	Quartzowl = { Ears = "Pointy", Wings = true },
	Amethyrm = { Horns = true, Tail = "Long", Spikes = true },
	Diamaw = { Spikes = true, Horns = true },
	Voidgem = { Horns = true, Wings = true, NoFeet = true },

	-- Ember Volcano
	Cindertoad = { Spikes = true },
	Ashpup = { Ears = "Pointy", Tail = "Long" },
	Magmaroo = { Ears = "Long", Tail = "Long" },
	Flarehawk = { Wings = true, Tail = "Stub", Top = "Mane" },
	Obsidigon = { Horns = true, Wings = true, Tail = "Long", Spikes = true },
	Phoenixling = { Wings = true, Tail = "Long", Top = "Mane" },
	Infernova = { Horns = true, Spikes = true, Wings = true, Tail = "Long" },
}

return Looks
