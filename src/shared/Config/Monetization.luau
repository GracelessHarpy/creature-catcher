--!strict
-- Paste your real IDs here after creating passes and products on the Creator Hub.
-- An ID of 0 means "not set up yet": the store button is hidden and nothing breaks.

export type Item = { Id: number, Name: string, Description: string }

local GamePasses: { [string]: Item } = {
	DoubleCash = { Id = 0, Name = "2x Cash", Description = "Double all creature income forever." },
	AutoCollect = { Id = 0, Name = "Auto Collect", Description = "Income goes straight to your wallet." },
	LuckyHands = { Id = 0, Name = "Lucky Hands", Description = "+50% catch chance forever." },
	VIP = { Id = 0, Name = "VIP", Description = "+5 base slots on your base." },
}

local Products: { [string]: Item } = {
	LuckBoost = { Id = 0, Name = "2x Luck (15 min)", Description = "Double catch chance." },
	CashPack = { Id = 0, Name = "Cash Pack", Description = "10 minutes of your current income, instantly." },
	BaitCrate = { Id = 0, Name = "Bait Crate", Description = "10 of the best bait you can use." },
}

local Monetization = {
	GamePasses = GamePasses,
	Products = Products,
	LuckBoostSeconds = 15 * 60,
	CashPackSeconds = 10 * 60,
	CashPackMinimum = 1_000,
}

return Monetization
