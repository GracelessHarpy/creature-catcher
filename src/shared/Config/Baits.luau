--!strict
export type Bait = {
	Id: string,
	Name: string,
	Order: number,
	Cost: number,
	Power: number,
	Color: Color3,
}

local Baits: { Bait } = {
	{ Id = "Berry", Name = "Berry", Order = 1, Cost = 10, Power = 1, Color = Color3.fromRGB(220, 50, 80) },
	{ Id = "Honeycake", Name = "Honeycake", Order = 2, Cost = 200, Power = 3, Color = Color3.fromRGB(240, 180, 50) },
	{ Id = "Starfruit", Name = "Starfruit", Order = 3, Cost = 4_000, Power = 9, Color = Color3.fromRGB(255, 240, 110) },
	{ Id = "CosmicCandy", Name = "Cosmic Candy", Order = 4, Cost = 75_000, Power = 27, Color = Color3.fromRGB(150, 90, 255) },
}

local byId: { [string]: Bait } = {}
for _, bait in Baits do
	byId[bait.Id] = bait
end

return {
	List = Baits,
	ById = byId,
}
