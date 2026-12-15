--!strict
-- Loads and saves each player's progress with DataStoreService.
-- In Studio without "Enable Studio Access to API Services", it runs without saving.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

export type Profile = {
	Version: number,
	Cash: number,
	Bait: { [string]: number },
	Creatures: { string }, -- creature ids, newest last
	Slots: number,
	Zones: { [string]: boolean },
	Rebirths: number,
	LuckBoostUntil: number, -- os.time()
	TotalCaught: number,
	Discovered: { [string]: boolean },
	Receipts: { [string]: boolean }, -- processed purchase ids
	LastSeen: number, -- os.time() of last save, for offline earnings
	LastDaily: number, -- day number of the last daily reward
	Streak: number,
	Steals: number,
	Quest: number, -- index of the current goal
	QuestProgress: number,
}

local DataService = {}

local profiles: { [Player]: Profile } = {}
local loaded: { [Player]: boolean } = {}
local store: DataStore? = nil
local savingEnabled = true

local function newProfile(): Profile
	local bait: { [string]: number } = {}
	for id, count in GameConfig.StartingBait do
		bait[id] = count
	end
	return {
		Version = 1,
		Cash = GameConfig.StartingCash,
		Bait = bait,
		Creatures = {},
		Slots = GameConfig.BaseSlots,
		Zones = { Meadow = true },
		Rebirths = 0,
		LuckBoostUntil = 0,
		TotalCaught = 0,
		Discovered = {},
		Receipts = {},
		LastSeen = 0,
		LastDaily = 0,
		Streak = 0,
		Steals = 0,
		Quest = 1,
		QuestProgress = 0,
	}
end

-- Fill in any fields added after a player first saved.
local function reconcile(data: any): Profile
	local template = newProfile()
	if type(data) ~= "table" then
		return template
	end
	for key, value in template :: any do
		if data[key] == nil then
			data[key] = value
		end
	end
	return data :: Profile
end

local function key(player: Player): string
	return "Player_" .. player.UserId
end

local function withRetries<T>(attempts: number, fn: () -> T): (boolean, T | string)
	local lastErr: any
	for i = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		task.wait(i)
	end
	return false, tostring(lastErr)
end

function DataService.Init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end)
	if ok then
		store = result
	else
		savingEnabled = false
		warn("[DataService] DataStores unavailable, progress will NOT save:", result)
	end
end

function DataService.Load(player: Player): Profile?
	if not savingEnabled or not store then
		local profile = newProfile()
		profiles[player] = profile
		loaded[player] = true
		return profile
	end

	local activeStore = store :: DataStore
	local ok, result = withRetries(3, function()
		return activeStore:GetAsync(key(player))
	end)

	if not ok then
		if RunService:IsStudio() then
			warn("[DataService] Load failed in Studio, using a fresh unsaved profile:", result)
			savingEnabled = false
			local profile = newProfile()
			profiles[player] = profile
			loaded[player] = true
			return profile
		end
		-- Never let a player play on a blank profile that would overwrite their real save.
		player:Kick("Couldn't load your data. Please rejoin in a minute.")
		return nil
	end

	if not player.Parent then
		return nil
	end

	local profile = reconcile(result)
	profiles[player] = profile
	loaded[player] = true
	return profile
end

function DataService.Get(player: Player): Profile?
	return profiles[player]
end

function DataService.Save(player: Player): boolean
	local profile = profiles[player]
	if not profile or not loaded[player] or not savingEnabled or not store then
		return false
	end
	profile.LastSeen = os.time()
	local activeStore = store :: DataStore
	local ok, err = withRetries(3, function()
		activeStore:UpdateAsync(key(player), function()
			return profile
		end)
		return true
	end)
	if not ok then
		warn("[DataService] Save failed for", player.Name, err)
	end
	return ok
end

function DataService.Release(player: Player)
	DataService.Save(player)
	profiles[player] = nil
	loaded[player] = nil
end

function DataService.Start()
	task.spawn(function()
		while true do
			task.wait(GameConfig.AutoSaveSeconds)
			for _, player in Players:GetPlayers() do
				task.spawn(DataService.Save, player)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				DataService.Save(player)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.2)
		end
	end)
end

return DataService
