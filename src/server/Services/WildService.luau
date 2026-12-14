--!strict
-- Spawns wild creatures in each zone and makes them wander.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Creatures = require(Shared.Config.Creatures)
local Rarities = require(Shared.Config.Rarities)
local Variants = require(Shared.Config.Variants)
local Weekly = require(Shared.Config.Weekly)
local Zones = require(Shared.Config.Zones)
local CreatureModel = require(Shared.CreatureModel)
local Remotes = require(Shared.Remotes)

export type Wild = {
	Uid: string,
	CreatureId: string,
	Zone: string,
	Model: Model,
	Busy: boolean,
}

local WildService = {}

local TAG = "WildCreature"
local wilds: { [string]: Wild } = {}
local countByZone: { [string]: number } = {}
local folder: Folder
local rng = Random.new()

local function zonePart(zoneId: string): BasePart?
	local map = Workspace:FindFirstChild("Map")
	local zones = map and map:FindFirstChild("Zones")
	local p = zones and zones:FindFirstChild(zoneId)
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

local function randomPointIn(p: BasePart, height: number): Vector3
	local margin = 10
	local x = rng:NextNumber(-p.Size.X / 2 + margin, p.Size.X / 2 - margin)
	local z = rng:NextNumber(-p.Size.Z / 2 + margin, p.Size.Z / 2 - margin)
	local top = p.Position.Y + p.Size.Y / 2
	return Vector3.new(p.Position.X + x, top + height, p.Position.Z + z)
end

local function pickCreature(zoneId: string): Creatures.Creature?
	local pool = Creatures.ByZone[zoneId]
	if not pool or #pool == 0 then
		return nil
	end
	local total = 0
	for _, def in pool do
		total += Rarities[def.Rarity].SpawnWeight
	end
	local roll = rng:NextNumber(0, total)
	for _, def in pool do
		roll -= Rarities[def.Rarity].SpawnWeight
		if roll <= 0 then
			return def
		end
	end
	return pool[#pool]
end

local function wander(wild: Wild, ground: BasePart)
	task.spawn(function()
		while wilds[wild.Uid] == wild and wild.Model.Parent do
			task.wait(rng:NextNumber(2, 6))
			if wilds[wild.Uid] ~= wild or not wild.Model.Parent then
				break
			end
			if wild.Busy then
				continue
			end
			local body = wild.Model.PrimaryPart :: BasePart
			local here = body.Position
			local target = here
				+ Vector3.new(
					rng:NextNumber(-GameConfig.WildWanderRadius, GameConfig.WildWanderRadius),
					0,
					rng:NextNumber(-GameConfig.WildWanderRadius, GameConfig.WildWanderRadius)
				)
			-- Keep inside the zone.
			local half = ground.Size / 2 - Vector3.new(8, 0, 8)
			local rel = target - ground.Position
			target = ground.Position
				+ Vector3.new(math.clamp(rel.X, -half.X, half.X), rel.Y, math.clamp(rel.Z, -half.Z, half.Z))
			local distance = (target - here).Magnitude
			if distance < 1 then
				continue
			end
			local goal = CFrame.lookAt(target, target + (target - here).Unit)
			body.CFrame = CFrame.lookAt(here, here + (target - here).Unit)
			local tween = TweenService:Create(
				body,
				TweenInfo.new(distance / 8, Enum.EasingStyle.Linear),
				{ CFrame = goal }
			)
			tween:Play()
			tween.Completed:Wait()
		end
	end)
end

local function spawnOne(zoneId: string)
	local ground = zonePart(zoneId)
	local picked = pickCreature(zoneId)
	local tier: number? = nil
	local weekly = Weekly.Current(os.time())
	if weekly and rng:NextNumber() < Weekly.SpawnChance then
		picked = weekly
		tier = Zones.ById[zoneId].Order
	end
	if not ground or not picked then
		return
	end
	local def = picked :: Creatures.Creature
	local variant = Variants.Normal
	local roll = rng:NextNumber()
	for _, candidate in Variants.List do
		if roll < candidate.SpawnChance then
			variant = candidate
			break
		end
		roll -= candidate.SpawnChance
	end
	local key = Creatures.MakeKey(def.Id, variant.Id, tier)
	local model = CreatureModel.Build(key)
	local body = model.PrimaryPart :: BasePart
	model:PivotTo(CFrame.new(randomPointIn(ground, body.Size.Y / 2)))

	local uid = HttpService:GenerateGUID(false)
	model:SetAttribute("Uid", uid)
	model:SetAttribute("CreatureId", key)
	model:SetAttribute("Zone", zoneId)
	CollectionService:AddTag(model, TAG)
	model.Parent = folder

	local wild: Wild = { Uid = uid, CreatureId = key, Zone = zoneId, Model = model, Busy = false }
	wilds[uid] = wild
	countByZone[zoneId] = (countByZone[zoneId] or 0) + 1
	wander(wild, ground)

	if Rarities[def.Rarity].Order >= 6 or variant.Order >= 2 then
		local zone = Zones.ById[zoneId]
		local what = if Rarities[def.Rarity].Order >= 6 then `{def.Rarity} {model.Name}` else model.Name
		Remotes.Event("Notify"):FireAllClients(`A {what} appeared in {zone.Name}!`, "rare")
	end
end

function WildService.Get(uid: string): Wild?
	return wilds[uid]
end

function WildService.Remove(uid: string)
	local wild = wilds[uid]
	if not wild then
		return
	end
	wilds[uid] = nil
	countByZone[wild.Zone] = math.max(0, (countByZone[wild.Zone] or 1) - 1)
	wild.Model:Destroy()
end

-- Creature dodges after a failed catch.
function WildService.Flee(uid: string, from: Vector3)
	local wild = wilds[uid]
	if not wild then
		return
	end
	local body = wild.Model.PrimaryPart :: BasePart
	local away = body.Position - from
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.1 then
		away = Vector3.new(1, 0, 0)
	end
	local ground = zonePart(wild.Zone)
	local target = body.Position + away.Unit * 14
	if ground then
		local half = ground.Size / 2 - Vector3.new(8, 0, 8)
		local rel = target - ground.Position
		target = ground.Position
			+ Vector3.new(math.clamp(rel.X, -half.X, half.X), rel.Y, math.clamp(rel.Z, -half.Z, half.Z))
	end
	TweenService:Create(body, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { CFrame = CFrame.new(target) }):Play()
end

function WildService.Start()
	folder = Instance.new("Folder")
	folder.Name = "WildCreatures"
	folder.Parent = Workspace

	task.spawn(function()
		while true do
			for _, zone in Zones.List do
				if (countByZone[zone.Id] or 0) < GameConfig.WildPerZone then
					spawnOne(zone.Id)
				end
			end
			task.wait(GameConfig.WildRespawnSeconds / 2)
		end
	end)
end

return WildService
