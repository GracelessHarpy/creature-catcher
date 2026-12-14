--!strict
export type Zone = {
	Id: string,
	Name: string,
	Order: number,
	UnlockCost: number,
	GroundColor: Color3,
}

local Zones: { Zone } = {
	{ Id = "Meadow", Name = "Sunny Meadow", Order = 1, UnlockCost = 0, GroundColor = Color3.fromRGB(110, 190, 90) },
	{ Id = "Glowwood", Name = "Glowwood Forest", Order = 2, UnlockCost = 7_500, GroundColor = Color3.fromRGB(40, 110, 90) },
	{ Id = "Crystal", Name = "Crystal Caves", Order = 3, UnlockCost = 150_000, GroundColor = Color3.fromRGB(120, 150, 210) },
	{ Id = "Volcano", Name = "Ember Volcano", Order = 4, UnlockCost = 3_000_000, GroundColor = Color3.fromRGB(120, 50, 40) },
}

local byId: { [string]: Zone } = {}
for _, zone in Zones do
	byId[zone.Id] = zone
end

return {
	List = Zones,
	ById = byId,
}
