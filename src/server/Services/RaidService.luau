--!strict
-- Raids: steal a creature from another player's base and carry it home.
-- The owner can stop the thief by tagging them (getting close), and bases get
-- a shield after a theft or when the owner locks their base.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Creatures = require(Shared.Config.Creatures)
local Rarities = require(Shared.Config.Rarities)
local CreatureModel = require(Shared.CreatureModel)

local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

export type Deps = {
	Notify: (Player, string, string?) -> (),
	NotifyAll: (string, string?) -> (),
	RefreshBase: (Player) -> (),
	PushState: (Player) -> (),
}

type Carry = {
	Victim: Player,
	CreatureId: string,
	Started: number,
	Visual: Model?,
}

local RaidService = {}

local Raid = GameConfig.Raid
local deps: Deps
local carrying: { [Player]: Carry } = {}
local shieldUntil: { [Player]: number } = {}
local lockReadyAt: { [Player]: number } = {}
local shieldShown: { [Player]: boolean } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function isAlive(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function attachVisual(thief: Player, creatureId: string): Model?
	local character = thief.Character
	local head = character and character:FindFirstChild("Head")
	if not character or not head or not head:IsA("BasePart") then
		return nil
	end
	local model = CreatureModel.Build(creatureId, false)
	model.Name = "CarriedCreature"
	local body = model.PrimaryPart :: BasePart
	model:PivotTo(head.CFrame * CFrame.new(0, 1.5 + body.Size.Y / 2, 0))
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = body
	weld.Parent = body
	model.Parent = character
	return model
end

local function endCarry(thief: Player)
	local carry = carrying[thief]
	if not carry then
		return
	end
	carrying[thief] = nil
	if carry.Visual then
		carry.Visual:Destroy()
	end
end

local function fail(thief: Player, thiefMessage: string, victimMessage: string?)
	local carry = carrying[thief]
	if not carry then
		return
	end
	local victim = carry.Victim
	endCarry(thief)
	if thief.Parent then
		deps.Notify(thief, thiefMessage, "bad")
		deps.PushState(thief)
	end
	if victimMessage and victim.Parent then
		deps.Notify(victim, victimMessage, "good")
	end
end

function RaidService.ShieldLeft(player: Player): number
	return math.max(0, (shieldUntil[player] or 0) - os.clock())
end

function RaidService.LockCooldownLeft(player: Player): number
	return math.max(0, (lockReadyAt[player] or 0) - os.clock())
end

function RaidService.CarryingId(player: Player): string?
	local carry = carrying[player]
	return if carry then carry.CreatureId else nil
end

local function addShield(player: Player, seconds: number)
	shieldUntil[player] = math.max(shieldUntil[player] or 0, os.clock() + seconds)
end

-- Called when a thief finishes holding the Steal prompt on a base creature.
function RaidService.TrySteal(thief: Player, victim: Player, creatureId: string)
	if thief == victim or not victim.Parent then
		return
	end
	local thiefProfile = DataService.Get(thief)
	local victimProfile = DataService.Get(victim)
	if not thiefProfile or not victimProfile or not Creatures.Get(creatureId) or not isAlive(thief) then
		return
	end
	local name = Creatures.DisplayName(creatureId)
	if carrying[thief] then
		deps.Notify(thief, "You're already carrying a creature! Get it home first.", "bad")
		return
	end
	if victimProfile.TotalCaught < Raid.NewPlayerCaught then
		deps.Notify(thief, `{victim.DisplayName} is new and can't be raided yet.`, "bad")
		return
	end
	if thiefProfile.TotalCaught < Raid.NewPlayerCaught then
		deps.Notify(thief, `Catch {Raid.NewPlayerCaught} creatures before you can raid.`, "bad")
		return
	end
	local shield = RaidService.ShieldLeft(victim)
	if shield > 0 then
		deps.Notify(thief, `This base is shielded for {math.ceil(shield)}s.`, "bad")
		return
	end
	for _, carry in carrying do
		if carry.Victim == victim then
			deps.Notify(thief, "Someone is already raiding this base.", "bad")
			return
		end
	end
	if #thiefProfile.Creatures >= GameConfig.MaxOwnedCreatures then
		deps.Notify(thief, "Your storage is full. Sell extras in the Shop.", "bad")
		return
	end
	if not table.find(victimProfile.Creatures, creatureId) then
		return
	end

	carrying[thief] = {
		Victim = victim,
		CreatureId = creatureId,
		Started = os.clock(),
		Visual = attachVisual(thief, creatureId),
	}
	deps.Notify(thief, `You grabbed {name}! Run to your base pad before {victim.DisplayName} tags you!`, "rare")
	deps.Notify(victim, `{thief.DisplayName} is stealing your {name}! Tag them to stop it!`, "bad")
	deps.PushState(thief)
end

-- Called when a player steps on their own collect pad.
function RaidService.OnHomePad(thief: Player)
	local carry = carrying[thief]
	if not carry then
		return
	end
	local victim = carry.Victim
	local thiefProfile = DataService.Get(thief)
	local victimProfile = DataService.Get(victim)
	local def = Creatures.Get(carry.CreatureId)
	local index = victimProfile and table.find(victimProfile.Creatures, carry.CreatureId)
	if not thiefProfile or not victimProfile or not index or not def then
		fail(thief, "The creature slipped away.", nil)
		return
	end

	endCarry(thief)
	table.remove(victimProfile.Creatures, index)
	table.insert(thiefProfile.Creatures, carry.CreatureId)
	thiefProfile.Discovered[def.Id] = true
	local name = Creatures.DisplayName(carry.CreatureId)
	local variant = Creatures.VariantOf(carry.CreatureId)
	thiefProfile.Steals += 1
	addShield(victim, Raid.ShieldAfterTheft)

	deps.RefreshBase(thief)
	deps.RefreshBase(victim)
	deps.Notify(thief, `You stole {name}!`, "good")
	deps.Notify(victim, `{thief.DisplayName} stole your {name}. Your base is shielded for a while.`, "bad")
	if Rarities[def.Rarity].Order >= 5 or variant.Order >= 2 then
		deps.NotifyAll(`{thief.DisplayName} stole a {def.Rarity} {name} from {victim.DisplayName}!`, "rare")
	end
	deps.PushState(thief)
	deps.PushState(victim)
end

function RaidService.LockBase(player: Player): (boolean, string?)
	local cooldown = RaidService.LockCooldownLeft(player)
	if cooldown > 0 then
		return false, `Lock recharging: {math.ceil(cooldown)}s`
	end
	addShield(player, Raid.LockSeconds)
	lockReadyAt[player] = os.clock() + Raid.LockCooldown
	return true, `Base locked for {Raid.LockSeconds}s!`
end

function RaidService.Release(player: Player)
	endCarry(player)
	for thief, carry in carrying do
		if carry.Victim == player then
			fail(thief, `{player.DisplayName} left, so the creature escaped.`, nil)
		end
	end
	shieldUntil[player] = nil
	lockReadyAt[player] = nil
	shieldShown[player] = nil
	PlotService.SetShield(player, false)
end

function RaidService.Init(dependencies: Deps)
	deps = dependencies
end

function RaidService.Start()
	task.spawn(function()
		while true do
			task.wait(0.2)
			local now = os.clock()
			for thief, carry in carrying do
				local victim = carry.Victim
				local thiefRoot = rootOf(thief)
				local victimRoot = rootOf(victim)
				if not thiefRoot or not isAlive(thief) then
					fail(thief, "You dropped the creature!", "Your creature is safe!")
				elseif now - carry.Started > Raid.CarryTimeout then
					fail(thief, "Too slow! The creature ran home.", "Your creature ran back home!")
				elseif
					victimRoot
					and isAlive(victim)
					and (victimRoot.Position - thiefRoot.Position).Magnitude <= Raid.TagDistance
				then
					fail(
						thief,
						`{victim.DisplayName} tagged you! The creature went home.`,
						`You stopped {thief.DisplayName}!`
					)
				end
			end
			for _, player in Players:GetPlayers() do
				local shielded = RaidService.ShieldLeft(player) > 0
				if (shieldShown[player] or false) ~= shielded then
					shieldShown[player] = shielded
					PlotService.SetShield(player, shielded)
				end
			end
		end
	end)
end

return RaidService
