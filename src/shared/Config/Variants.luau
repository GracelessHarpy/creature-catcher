--!strict
-- Special versions of any creature. A wild creature rolls for a variant when it spawns.
-- SpawnChance is checked rarest first; whatever is left over is Normal.

export type Variant = {
	Id: string,
	Name: string,
	Order: number,
	SpawnChance: number,
	IncomeMult: number,
	DifficultyMult: number,
	Color: Color3,
}

local Normal: Variant = {
	Id = "Normal",
	Name = "",
	Order = 0,
	SpawnChance = 0,
	IncomeMult = 1,
	DifficultyMult = 1,
	Color = Color3.new(1, 1, 1),
}

local List: { Variant } = {
	{
		Id = "Rainbow",
		Name = "Rainbow",
		Order = 3,
		SpawnChance = 1 / 750,
		IncomeMult = 15,
		DifficultyMult = 4,
		Color = Color3.fromRGB(255, 90, 220),
	},
	{
		Id = "Golden",
		Name = "Golden",
		Order = 2,
		SpawnChance = 1 / 150,
		IncomeMult = 5,
		DifficultyMult = 2.5,
		Color = Color3.fromRGB(255, 200, 40),
	},
	{
		Id = "Shiny",
		Name = "Shiny",
		Order = 1,
		SpawnChance = 1 / 25,
		IncomeMult = 2,
		DifficultyMult = 1.5,
		Color = Color3.fromRGB(190, 240, 255),
	},
}

local byId: { [string]: Variant } = { Normal = Normal }
for _, variant in List do
	byId[variant.Id] = variant
end

return {
	Normal = Normal,
	List = List, -- rarest first
	ById = byId,
}
