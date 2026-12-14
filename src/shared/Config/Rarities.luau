--!strict
export type Rarity = {
	Name: string,
	Order: number,
	Color: Color3,
	SpawnWeight: number,
}

local Rarities: { [string]: Rarity } = {
	Common = { Name = "Common", Order = 1, Color = Color3.fromRGB(200, 200, 200), SpawnWeight = 60 },
	Uncommon = { Name = "Uncommon", Order = 2, Color = Color3.fromRGB(90, 210, 110), SpawnWeight = 25 },
	Rare = { Name = "Rare", Order = 3, Color = Color3.fromRGB(70, 150, 255), SpawnWeight = 10 },
	Epic = { Name = "Epic", Order = 4, Color = Color3.fromRGB(180, 90, 255), SpawnWeight = 4 },
	Legendary = { Name = "Legendary", Order = 5, Color = Color3.fromRGB(255, 190, 40), SpawnWeight = 0.9 },
	-- Weekly creatures. SpawnWeight 0 because Weekly.luau controls how often they appear.
	Limited = { Name = "Limited", Order = 7, Color = Color3.fromRGB(80, 255, 240), SpawnWeight = 0 },
	Mythic = { Name = "Mythic", Order = 6, Color = Color3.fromRGB(255, 70, 120), SpawnWeight = 0.1 },
}

return Rarities
