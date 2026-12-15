--!strict
-- The game rules: income, catching, shop, rebirth, purchases, and syncing state to the client.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Creatures = require(Shared.Config.Creatures)
local Baits = require(Shared.Config.Baits)
local Zones = require(Shared.Config.Zones)
local Rarities = require(Shared.Config.Rarities)
local Monetization = require(Shared.Config.Monetization)
local Weekly = require(Shared.Config.Weekly)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)

local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local WildService = require(script.Parent.WildService)
local MonetizationService = require(script.Parent.MonetizationService)
local RaidService = require(script.Parent.RaidService)
local QuestService = require(script.Parent.QuestService)

type Profile = DataService.Profile

local GameService = {}

local lastThrow: { [Player]: number } = {}
local requestTimes: { [Player]: { number } } = {}
local rng = Random.new()

local StateEvent = Remotes.Event("State")
local NotifyEvent = Remotes.Event("Notify")
local CatchResultEvent = Remotes.Event("CatchResult")

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------

local function notify(player: Player, text: string, kind: string?)
	NotifyEvent:FireClient(player, text, kind or "info")
end

local function effectiveSlots(player: Player, profile: Profile): number
	local slots = profile.Slots
	if MonetizationService.Has(player, "VIP") then
		slots += 5
	end
	return math.min(slots, GameConfig.MaxBaseSlots + 5)
end

-- Owned creature ids sorted best income first.
local function sortedCreatures(profile: Profile): { string }
	local list = table.clone(profile.Creatures)
	table.sort(list, function(a, b)
		return Creatures.Income(a) > Creatures.Income(b)
	end)
	return list
end

local function baseCreatures(player: Player, profile: Profile): { string }
	local sorted = sortedCreatures(profile)
	local slots = effectiveSlots(player, profile)
	local shown = {}
	for i = 1, math.min(slots, #sorted) do
		shown[i] = sorted[i]
	end
	return shown
end

-- How many zones the player has fully discovered (every creature caught at least once).
local function zonesCompleted(profile: Profile): number
	local count = 0
	for _, zone in Zones.List do
		local complete = true
		for _, def in Creatures.ByZone[zone.Id] or {} do
			if not profile.Discovered[def.Id] then
				complete = false
				break
			end
		end
		if complete then
			count += 1
		end
	end
	return count
end

local function incomeMultiplier(player: Player, profile: Profile): number
	local mult = 1 + profile.Rebirths * GameConfig.RebirthIncomeBonus
	mult *= 1 + zonesCompleted(profile) * GameConfig.IndexZoneBonus
	if MonetizationService.Has(player, "DoubleCash") then
		mult *= 2
	end
	return mult
end

function GameService.IncomePerSecond(player: Player): number
	local profile = DataService.Get(player)
	if not profile then
		return 0
	end
	local total = 0
	for _, id in baseCreatures(player, profile) do
		total += Creatures.Income(id)
	end
	return total * incomeMultiplier(player, profile)
end

local function luck(player: Player, profile: Profile): number
	local value = 1
	if MonetizationService.Has(player, "LuckyHands") then
		value *= 1.5
	end
	if profile.LuckBoostUntil > os.time() then
		value *= 2
	end
	return value
end

local function catchChance(player: Player, profile: Profile, baitId: string, creatureId: string): number
	local bait = Baits.ById[baitId]
	if not bait or not Creatures.Get(creatureId) then
		return 0
	end
	local chance = bait.Power / Creatures.Difficulty(creatureId) * luck(player, profile)
	return math.clamp(chance, GameConfig.MinCatchChance, GameConfig.MaxCatchChance)
end

local function updateLeaderstats(player: Player, profile: Profile)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	local cash = stats:FindFirstChild("Cash")
	if cash and cash:IsA("StringValue") then
		cash.Value = Format.Cash(profile.Cash)
	end
	local caught = stats:FindFirstChild("Caught")
	if caught and caught:IsA("IntValue") then
		caught.Value = profile.TotalCaught
	end
end

-- Fusion helpers (the Fuse action itself is further down).
local NEXT_VARIANT: { [string]: string } = { Normal = "Shiny", Shiny = "Golden", Golden = "Rainbow" }

-- The key a creature turns into when fused, or nil if it is already Rainbow.
local function fusedKey(key: string): string?
	local parts = string.split(key, ":")
	local nextVariant = NEXT_VARIANT[parts[2] or "Normal"]
	if not nextVariant or not Creatures.Get(key) then
		return nil
	end
	return Creatures.MakeKey(parts[1], nextVariant, tonumber(parts[3]))
end

local function countByKey(profile: Profile): { [string]: number }
	local counts: { [string]: number } = {}
	for _, key in profile.Creatures do
		counts[key] = (counts[key] or 0) + 1
	end
	return counts
end

local function fusionsReady(profile: Profile): number
	local ready = 0
	for key, count in countByKey(profile) do
		if count >= 3 and fusedKey(key) then
			ready += math.floor(count / 3)
		end
	end
	return ready
end

function GameService.PushState(player: Player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local available: { Passes: { [string]: boolean }, Products: { [string]: boolean } } = { Passes = {}, Products = {} }
	for k, pass in Monetization.GamePasses do
		if pass.Id ~= 0 then
			available.Passes[k] = true
		end
	end
	for k, product in Monetization.Products do
		if product.Id ~= 0 then
			available.Products[k] = true
		end
	end
	local slots = effectiveSlots(player, profile)
	local weekly, weeklyLeft = Weekly.Current(os.time())
	StateEvent:FireClient(player, {
		WeeklyId = if weekly then weekly.Id else nil,
		WeeklyLeft = weeklyLeft,
		Quest = QuestService.StateFor(player, profile),
		FusionsReady = fusionsReady(profile),
		WeekNumber = Weekly.WeekNumber(os.time()),
		Cash = profile.Cash,
		Bait = profile.Bait,
		Slots = slots,
		SlotsBought = profile.Slots,
		MaxSlots = GameConfig.MaxBaseSlots,
		SlotCost = GameConfig.SlotCost(profile.Slots),
		Zones = profile.Zones,
		Rebirths = profile.Rebirths,
		RebirthCost = GameConfig.RebirthCost(profile.Rebirths),
		Income = GameService.IncomePerSecond(player),
		Stored = PlotService.GetStored(player),
		Luck = luck(player, profile),
		LuckBoostLeft = math.max(0, profile.LuckBoostUntil - os.time()),
		Passes = MonetizationService.OwnedList(player),
		Available = available,
		Owned = #profile.Creatures,
		Storage = math.max(0, #profile.Creatures - slots),
		TotalCaught = profile.TotalCaught,
		Discovered = profile.Discovered,
		ZonesCompleted = zonesCompleted(profile),
		Streak = profile.Streak,
		ShieldLeft = RaidService.ShieldLeft(player),
		LockCooldownLeft = RaidService.LockCooldownLeft(player),
		Carrying = RaidService.CarryingId(player),
	})
	updateLeaderstats(player, profile)
end

local function refreshBase(player: Player)
	local profile = DataService.Get(player)
	if profile then
		PlotService.Render(player, baseCreatures(player, profile), effectiveSlots(player, profile))
	end
end

local function addCash(player: Player, amount: number)
	local profile = DataService.Get(player)
	if profile then
		profile.Cash += amount
	end
end

---------------------------------------------------------------------
-- Catching
---------------------------------------------------------------------

local function throwVisual(from: Vector3, to: Vector3, color: Color3, duration: number)
	local bait = Instance.new("Part")
	bait.Name = "ThrownBait"
	bait.Shape = Enum.PartType.Ball
	bait.Size = Vector3.one * 1.2
	bait.Color = color
	bait.Material = Enum.Material.Neon
	bait.Anchored = true
	bait.CanCollide = false
	bait.CanQuery = false
	bait.Position = from
	bait.Parent = Workspace
	TweenService:Create(bait, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = to,
	}):Play()
	task.delay(duration + 0.1, function()
		bait:Destroy()
	end)
end

-- A burst of sparkles where a creature was caught.
local function catchBurst(position: Vector3, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Name = "CatchBurst"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.9
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.5, 1)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = anchor
	anchor.Parent = Workspace
	emitter:Emit(40)
	task.delay(1.5, function()
		anchor:Destroy()
	end)
end

-- quality comes from the throw timing bar: 2 = perfect, 1 = good, anything else = weak.
local THROW_MULTIPLIER = { [0] = 0.6, [1] = 1.25, [2] = 2 }

local function catch(player: Player, profile: Profile, uid: any, baitId: any, quality: any): (boolean, string?)
	if type(uid) ~= "string" or type(baitId) ~= "string" then
		return false, "Bad request"
	end
	local now = os.clock()
	if now - (lastThrow[player] or 0) < GameConfig.CatchCooldown then
		return false, nil
	end

	local wild = WildService.Get(uid)
	if not wild or wild.Busy then
		return false, nil
	end
	local bait = Baits.ById[baitId]
	if not bait then
		return false, "Unknown bait"
	end
	if (profile.Bait[baitId] or 0) <= 0 then
		return false, `You're out of {bait.Name}. Buy more in the Shop.`
	end
	if not profile.Zones[wild.Zone] then
		return false, `Unlock {Zones.ById[wild.Zone].Name} in the Shop to catch here.`
	end
	if #profile.Creatures >= GameConfig.MaxOwnedCreatures then
		return false, "Your storage is full. Sell extras in the Shop."
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local body = wild.Model.PrimaryPart :: BasePart
	if not root or (root.Position - body.Position).Magnitude > GameConfig.CatchRange then
		return false, "Get closer to throw!"
	end

	lastThrow[player] = now
	wild.Busy = true
	profile.Bait[baitId] -= 1

	local throwQuality = if quality == 1 or quality == 2 then quality else 0
	local chance = math.clamp(
		catchChance(player, profile, baitId, wild.CreatureId) * THROW_MULTIPLIER[throwQuality],
		GameConfig.MinCatchChance,
		GameConfig.MaxCatchChance
	)
	local flight = 0.45
	throwVisual(root.Position + Vector3.new(0, 1.5, 0), body.Position, bait.Color, flight)

	task.delay(flight, function()
		if WildService.Get(uid) ~= wild then
			return
		end
		local success = rng:NextNumber() < chance
		local def = Creatures.Get(wild.CreatureId) :: Creatures.Creature
		local variant = Creatures.VariantOf(wild.CreatureId)
		if success and DataService.Get(player) == profile then
			table.insert(profile.Creatures, wild.CreatureId)
			profile.TotalCaught += 1
			local isNew = not profile.Discovered[def.Id]
			profile.Discovered[def.Id] = true
			catchBurst(body.Position, Rarities[def.Rarity].Color)
			WildService.Remove(uid)
			CatchResultEvent:FireClient(player, true, wild.CreatureId, chance, isNew)
			QuestService.Report(player, "Catch", { CreatureKey = wild.CreatureId, Quality = throwQuality })
			local shownName = Creatures.DisplayName(wild.CreatureId)
			if Rarities[def.Rarity].Order >= 5 then
				NotifyEvent:FireAllClients(`{player.DisplayName} caught a {def.Rarity} {shownName}!`, "rare")
			elseif variant.Order >= 2 then
				NotifyEvent:FireAllClients(`{player.DisplayName} caught a {shownName}!`, "rare")
			end
			refreshBase(player)
		else
			wild.Busy = false
			WildService.Flee(uid, root.Position)
			CatchResultEvent:FireClient(player, false, wild.CreatureId, chance, false)
		end
		GameService.PushState(player)
	end)
	return true, nil
end

---------------------------------------------------------------------
-- Shop
---------------------------------------------------------------------

local function buyBait(player: Player, profile: Profile, baitId: any, amount: any): (boolean, string?)
	local bait = Baits.ById[baitId]
	if not bait or (amount ~= 1 and amount ~= 10) then
		return false, "Bad request"
	end
	local cost = bait.Cost * amount
	if profile.Cash < cost then
		return false, `Need {Format.Cash(cost)}`
	end
	profile.Cash -= cost
	profile.Bait[bait.Id] = (profile.Bait[bait.Id] or 0) + amount
	QuestService.Report(player, "BuyBait", { BaitId = bait.Id })
	return true, `Bought {amount} {bait.Name}`
end

local function buySlot(player: Player, profile: Profile): (boolean, string?)
	if profile.Slots >= GameConfig.MaxBaseSlots then
		return false, "Your base is maxed out!"
	end
	local cost = GameConfig.SlotCost(profile.Slots)
	if profile.Cash < cost then
		return false, `Need {Format.Cash(cost)}`
	end
	profile.Cash -= cost
	profile.Slots += 1
	QuestService.Report(player, "BuySlot")
	refreshBase(player)
	return true, "Base expanded!"
end

local function unlockZone(player: Player, profile: Profile, zoneId: any): (boolean, string?)
	local zone = Zones.ById[zoneId]
	if not zone then
		return false, "Bad request"
	end
	if profile.Zones[zone.Id] then
		return false, "Already unlocked"
	end
	-- Must unlock in order.
	for _, other in Zones.List do
		if other.Order < zone.Order and not profile.Zones[other.Id] then
			return false, `Unlock {other.Name} first`
		end
	end
	if profile.Cash < zone.UnlockCost then
		return false, `Need {Format.Cash(zone.UnlockCost)}`
	end
	profile.Cash -= zone.UnlockCost
	profile.Zones[zone.Id] = true
	QuestService.Report(player, "UnlockZone", { ZoneId = zone.Id })
	return true, `{zone.Name} unlocked!`
end

local function sellStorage(player: Player, profile: Profile): (boolean, string?)
	local sorted = sortedCreatures(profile)
	local slots = effectiveSlots(player, profile)
	if #sorted <= slots then
		return false, "Nothing in storage to sell"
	end
	local keep = {}
	local earned = 0
	for i, id in sorted do
		if i <= slots then
			table.insert(keep, id)
		else
			earned += Creatures.Income(id) * GameConfig.SellMultiplier
		end
	end
	earned *= incomeMultiplier(player, profile)
	profile.Creatures = keep
	profile.Cash += earned
	return true, `Sold {#sorted - slots} creatures for {Format.Cash(earned)}`
end

---------------------------------------------------------------------
-- Fusion: 3 of the same creature become 1 of the next variant.
---------------------------------------------------------------------

local function fuseAll(player: Player, profile: Profile): (boolean, string?)
	local total = 0
	local best: string? = nil
	-- Repeat so new Shinies can fuse into Goldens in the same press.
	for _ = 1, 4 do
		local fusedThisPass = 0
		for key, count in countByKey(profile) do
			local result = fusedKey(key)
			local times = math.floor(count / 3)
			if result and times > 0 then
				local toRemove = times * 3
				for i = #profile.Creatures, 1, -1 do
					if toRemove > 0 and profile.Creatures[i] == key then
						table.remove(profile.Creatures, i)
						toRemove -= 1
					end
				end
				for _ = 1, times do
					table.insert(profile.Creatures, result)
				end
				fusedThisPass += times
				if not best or Creatures.Income(result) > Creatures.Income(best) then
					best = result
				end
			end
		end
		total += fusedThisPass
		if fusedThisPass == 0 then
			break
		end
	end
	if total == 0 or not best then
		return false, "You need 3 of the same creature to fuse"
	end
	local top = best :: string
	refreshBase(player)
	QuestService.Report(player, "Fuse")
	if Creatures.VariantOf(top).Order >= 3 then
		NotifyEvent:FireAllClients(`{player.DisplayName} fused a {Creatures.DisplayName(top)}!`, "rare")
	end
	return true, `Fused {total}x! Best result: {Creatures.DisplayName(top)}`
end

local function rebirth(player: Player, profile: Profile): (boolean, string?)
	local cost = GameConfig.RebirthCost(profile.Rebirths)
	if profile.Cash < cost then
		return false, `Need {Format.Cash(cost)} to rebirth`
	end
	profile.Rebirths += 1
	profile.Cash = GameConfig.StartingCash
	profile.Creatures = {}
	profile.Slots = GameConfig.BaseSlots
	profile.Zones = { Meadow = true }
	profile.Bait = table.clone(GameConfig.StartingBait)
	refreshBase(player)
	QuestService.Report(player, "Rebirth")
	local bonus = math.floor(profile.Rebirths * GameConfig.RebirthIncomeBonus * 100)
	return true, `Rebirth {profile.Rebirths}! Income +{bonus}% forever.`
end

local function goHome(player: Player): (boolean, string?)
	local target = PlotService.HomeCFrame(player)
	local character = player.Character
	if target and character then
		character:PivotTo(target)
		return true, nil
	end
	return false, nil
end

---------------------------------------------------------------------
-- Purchases
---------------------------------------------------------------------

local function bestBaitFor(profile: Profile): string
	local best = Baits.List[1].Id
	for _, zone in Zones.List do
		if profile.Zones[zone.Id] and Baits.List[zone.Order] then
			best = Baits.List[zone.Order].Id
		end
	end
	return best
end

local function grantProduct(player: Player, productKey: string, purchaseId: string): boolean
	local profile = DataService.Get(player)
	if not profile then
		return false
	end
	if profile.Receipts[purchaseId] then
		return true -- already granted
	end

	if productKey == "LuckBoost" then
		profile.LuckBoostUntil = math.max(profile.LuckBoostUntil, os.time()) + Monetization.LuckBoostSeconds
		notify(player, "2x Luck active for 15 minutes!", "good")
	elseif productKey == "CashPack" then
		local amount = math.max(
			Monetization.CashPackMinimum,
			GameService.IncomePerSecond(player) * Monetization.CashPackSeconds
		)
		profile.Cash += amount
		notify(player, `+{Format.Cash(amount)}!`, "good")
	elseif productKey == "BaitCrate" then
		local baitId = bestBaitFor(profile)
		profile.Bait[baitId] = (profile.Bait[baitId] or 0) + 10
		notify(player, `+10 {Baits.ById[baitId].Name}!`, "good")
	else
		return false
	end

	profile.Receipts[purchaseId] = true
	DataService.Save(player)
	GameService.PushState(player)
	return true
end

---------------------------------------------------------------------
-- Requests from the client
---------------------------------------------------------------------

local handlers: { [string]: (Player, Profile, ...any) -> (boolean, string?) } = {
	Catch = catch,
	BuyBait = buyBait,
	BuySlot = buySlot,
	UnlockZone = unlockZone,
	SellStorage = sellStorage,
	Fuse = fuseAll,
	Rebirth = rebirth,
	Home = function(player)
		return goHome(player)
	end,
	LockBase = function(player)
		return RaidService.LockBase(player)
	end,
	BuyPass = function(player, _, passKey)
		MonetizationService.PromptPass(player, passKey)
		return true, nil
	end,
	BuyProduct = function(player, _, productKey)
		MonetizationService.PromptProduct(player, productKey)
		return true, nil
	end,
	GetState = function()
		return true, nil
	end,
}

local function rateLimited(player: Player): boolean
	local times = requestTimes[player]
	if not times then
		times = {}
		requestTimes[player] = times
	end
	local now = os.clock()
	while times[1] and now - times[1] > 1 do
		table.remove(times, 1)
	end
	if #times >= 15 then
		return true
	end
	table.insert(times, now)
	return false
end

local function onRequest(player: Player, action: any, ...: any): (boolean, string?)
	if type(action) ~= "string" or rateLimited(player) then
		return false, nil
	end
	local handler = handlers[action]
	local profile = DataService.Get(player)
	if not handler or not profile then
		return false, nil
	end
	local ok, success, message = pcall(handler, player, profile, ...)
	if not ok then
		warn("[GameService]", action, "error:", success)
		return false, nil
	end
	GameService.PushState(player)
	return success, message
end

---------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------

-- Cash for time spent away, and the once-a-day login reward.
local function welcomeBack(player: Player, profile: Profile)
	local now = os.time()

	if profile.LastSeen > 0 then
		local away = math.min(now - profile.LastSeen, GameConfig.OfflineCapSeconds)
		local earned = math.floor(away * GameService.IncomePerSecond(player) * GameConfig.OfflineRate)
		if away >= GameConfig.OfflineMinSeconds and earned > 0 then
			profile.Cash += earned
			notify(player, `Your creatures earned {Format.Cash(earned)} while you were away!`, "cash")
		end
	end

	local today = math.floor(now / 86400)
	if today > profile.LastDaily then
		profile.Streak = if today == profile.LastDaily + 1 then profile.Streak + 1 else 1
		profile.LastDaily = today
		local tier = math.min(profile.Streak, 7)
		local cash = math.floor(
			math.max(GameConfig.DailyBaseCash * tier, GameService.IncomePerSecond(player) * GameConfig.DailyIncomeSeconds)
		)
		local baitId = bestBaitFor(profile)
		profile.Cash += cash
		profile.Bait[baitId] = (profile.Bait[baitId] or 0) + GameConfig.DailyBait
		local text = `Day {profile.Streak} reward: {Format.Cash(cash)} and {GameConfig.DailyBait} {Baits.ById[baitId].Name}!`
		if profile.Streak % GameConfig.DailyLuckBoostDay == 0 then
			profile.LuckBoostUntil = math.max(profile.LuckBoostUntil, now) + Monetization.LuckBoostSeconds
			text ..= " Plus a free 2x Luck boost!"
		end
		notify(player, text, "good")
		notify(player, "Come back tomorrow for a bigger reward.", "info")
	end
end

local function onPlayerAdded(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local cash = Instance.new("StringValue")
	cash.Name = "Cash"
	cash.Value = "$0"
	cash.Parent = leaderstats
	local caught = Instance.new("IntValue")
	caught.Name = "Caught"
	caught.Parent = leaderstats
	leaderstats.Parent = player

	MonetizationService.LoadPasses(player)
	local profile = DataService.Load(player)
	if not profile or not player.Parent then
		return
	end
	PlotService.Assign(player)
	refreshBase(player)
	welcomeBack(player, profile)
	GameService.PushState(player)
	notify(player, "Click or tap a creature to throw bait and catch it!", "info")
end

local function onPlayerRemoving(player: Player)
	-- Bank any uncollected income so nothing is lost on leave.
	local profile = DataService.Get(player)
	if profile then
		profile.Cash += PlotService.GetStored(player)
	end
	RaidService.Release(player)
	DataService.Release(player)
	PlotService.Release(player)
	MonetizationService.Release(player)
	lastThrow[player] = nil
	requestTimes[player] = nil
end

function GameService.Start()
	PlotService.Init(function(player, amount)
		addCash(player, amount)
		notify(player, `+{Format.Cash(amount)}`, "cash")
		QuestService.Report(player, "Collect")
		GameService.PushState(player)
	end)

	QuestService.Init(GameService.IncomePerSecond)
	RaidService.Init({
		Notify = notify,
		NotifyAll = function(text, kind)
			NotifyEvent:FireAllClients(text, kind or "info")
		end,
		RefreshBase = refreshBase,
		PushState = GameService.PushState,
	})
	PlotService.SetRaidHandlers(RaidService.OnHomePad, RaidService.TrySteal)
	RaidService.Start()

	MonetizationService.Init(grantProduct, function(player)
		refreshBase(player)
		GameService.PushState(player)
	end)

	Remotes.Function("Request").OnServerInvoke = onRequest

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Income tick.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local profile = DataService.Get(player)
				if profile then
					local income = GameService.IncomePerSecond(player)
					if income > 0 then
						if MonetizationService.Has(player, "AutoCollect") then
							profile.Cash += income
						else
							PlotService.AddStored(player, income)
						end
					end
					GameService.PushState(player)
				end
			end
		end
	end)
end

return GameService
