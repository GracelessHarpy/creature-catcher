--!strict
-- Goals: one clear "what to do next" at a time, each with a cash reward.
-- After the list below is finished, players get repeating catch goals.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Creatures = require(Shared.Config.Creatures)
local Rarities = require(Shared.Config.Rarities)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)

local DataService = require(script.Parent.DataService)

type Profile = DataService.Profile

-- What happened, sent by GameService. Fields are optional and depend on the event.
export type Info = {
	CreatureKey: string?,
	BaitId: string?,
	ZoneId: string?,
	Quality: number?,
}

type Quest = {
	Text: string,
	Event: string, -- "Catch" | "Collect" | "BuyBait" | "BuySlot" | "UnlockZone" | "Fuse" | "Rebirth"
	Goal: number,
	Reward: number,
	Filter: ((Info) -> boolean)?,
	-- If set, progress is this number instead of a running count.
	Absolute: ((Profile) -> number)?,
}

local function rarityAtLeast(order: number): (Info) -> boolean
	return function(info: Info): boolean
		local def = info.CreatureKey and Creatures.Get(info.CreatureKey)
		return def ~= nil and Rarities[def.Rarity].Order >= order
	end
end

local function discovered(profile: Profile): number
	local count = 0
	for _, def in Creatures.List do
		if profile.Discovered[def.Id] then
			count += 1
		end
	end
	return count
end

local QUESTS: { Quest } = {
	{ Text = "Catch 3 creatures", Event = "Catch", Goal = 3, Reward = 100 },
	{ Text = "Press Base, then step on the green pad to collect cash", Event = "Collect", Goal = 1, Reward = 150 },
	{
		Text = "Buy Honeycake bait in the Shop",
		Event = "BuyBait",
		Goal = 1,
		Reward = 300,
		Filter = function(info)
			return info.BaitId == "Honeycake"
		end,
	},
	{
		Text = "Land a Perfect throw (stop the bar in the gold zone)",
		Event = "Catch",
		Goal = 1,
		Reward = 300,
		Filter = function(info)
			return info.Quality == 2
		end,
	},
	{ Text = "Catch 10 creatures", Event = "Catch", Goal = 10, Reward = 500 },
	{ Text = "Fuse 3 of the same creature in the Shop", Event = "Fuse", Goal = 1, Reward = 750 },
	{ Text = "Add a slot to your base in the Shop", Event = "BuySlot", Goal = 1, Reward = 500 },
	{ Text = "Catch a Rare or better creature", Event = "Catch", Goal = 1, Reward = 1_000, Filter = rarityAtLeast(3) },
	{ Text = "Discover 5 different creatures", Event = "Catch", Goal = 5, Reward = 1_500, Absolute = discovered },
	{ Text = "Unlock Glowwood Forest in the Shop", Event = "UnlockZone", Goal = 1, Reward = 3_000 },
	{ Text = "Catch an Epic or better creature", Event = "Catch", Goal = 1, Reward = 10_000, Filter = rarityAtLeast(4) },
	{ Text = "Discover 12 different creatures", Event = "Catch", Goal = 12, Reward = 20_000, Absolute = discovered },
	{ Text = "Unlock Crystal Caves in the Shop", Event = "UnlockZone", Goal = 1, Reward = 40_000 },
	{ Text = "Catch a Legendary or better creature", Event = "Catch", Goal = 1, Reward = 150_000, Filter = rarityAtLeast(5) },
	{ Text = "Unlock Ember Volcano in the Shop", Event = "UnlockZone", Goal = 1, Reward = 800_000 },
	{ Text = "Rebirth in the Shop", Event = "Rebirth", Goal = 1, Reward = 5_000 },
}

local QuestService = {}

-- Set by GameService so repeat goals can scale with the player's income.
local incomeOf: ((Player) -> number)? = nil

function QuestService.Init(income: (Player) -> number)
	incomeOf = income
end

local function current(player: Player, profile: Profile): Quest
	local quest = QUESTS[profile.Quest]
	if quest then
		return quest
	end
	local income = if incomeOf then incomeOf(player) else 0
	return {
		Text = "Catch 25 creatures",
		Event = "Catch",
		Goal = 25,
		Reward = math.floor(math.max(1_000, income * 120)),
	}
end

local function progressOf(profile: Profile, quest: Quest): number
	if quest.Absolute then
		return math.min(quest.Goal, quest.Absolute(profile))
	end
	return math.min(quest.Goal, profile.QuestProgress)
end

-- What the client shows on the Goal line.
function QuestService.StateFor(player: Player, profile: Profile): { [string]: any }
	local quest = current(player, profile)
	return {
		Text = quest.Text,
		Progress = progressOf(profile, quest),
		Goal = quest.Goal,
		Reward = quest.Reward,
	}
end

function QuestService.Report(player: Player, event: string, info: Info?)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local quest = current(player, profile)
	if quest.Event ~= event then
		return
	end
	if quest.Filter and not quest.Filter(info or {}) then
		return
	end
	if not quest.Absolute then
		profile.QuestProgress += 1
	end
	if progressOf(profile, quest) < quest.Goal then
		return
	end

	profile.Cash += quest.Reward
	profile.Quest += 1
	profile.QuestProgress = 0
	Remotes.Event("Notify"):FireClient(player, `Goal complete! +{Format.Cash(quest.Reward)}`, "goal")
end

return QuestService
