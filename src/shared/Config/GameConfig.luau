--!strict
-- Core tuning numbers. Change these to rebalance the game without touching logic.
local GameConfig = {
	DataStoreName = "CreatureCatcher_PlayerData_v1",
	AutoSaveSeconds = 60,

	StartingCash = 50,
	StartingBait = { Berry = 10 } :: { [string]: number },

	BaseSlots = 6, -- creatures shown on your base at the start
	MaxBaseSlots = 30,
	MaxOwnedCreatures = 300, -- hard cap so saves stay small

	CatchRange = 90, -- studs between player and creature
	CatchCooldown = 0.6, -- seconds between throws
	MinCatchChance = 0.03,
	MaxCatchChance = 0.95,

	WildPerZone = 14,
	WildRespawnSeconds = 4,
	WildWanderRadius = 40,

	SellMultiplier = 25, -- selling a creature pays income * this
	RebirthIncomeBonus = 0.5, -- +50% income per rebirth
	RebirthBaseCost = 1_000_000,

	PlotCount = 8,

	-- Raids
	Raid = {
		HoldSeconds = 3, -- how long to hold the Steal prompt
		CarryTimeout = 45, -- seconds to get the creature home
		TagDistance = 7, -- owner within this many studs stops the theft
		ShieldAfterTheft = 180, -- victim's base is safe this long after a theft
		LockSeconds = 45, -- how long the Lock button shields your base
		LockCooldown = 180,
		NewPlayerCaught = 5, -- players with fewer catches can't raid or be raided
	},

	-- Offline earnings: a share of your income while away, up to a cap.
	OfflineRate = 0.25,
	OfflineCapSeconds = 2 * 60 * 60,
	OfflineMinSeconds = 5 * 60,

	-- Index: permanent income bonus for discovering every creature in a zone.
	IndexZoneBonus = 0.1,

	-- Daily reward: cash = max(DailyBaseCash * streak, income * DailyIncomeSeconds), streak caps at 7.
	DailyBaseCash = 150,
	DailyIncomeSeconds = 300,
	DailyBait = 5,
	DailyLuckBoostDay = 7, -- every 7th day in a row also gives a free luck boost
}

function GameConfig.RebirthCost(rebirths: number): number
	return math.floor(GameConfig.RebirthBaseCost * (3 ^ rebirths))
end

function GameConfig.SlotCost(currentSlots: number): number
	local bought = currentSlots - GameConfig.BaseSlots
	return math.floor(250 * (1.6 ^ bought))
end

return GameConfig
