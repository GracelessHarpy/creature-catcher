--!strict
-- Gives each player a plot, shows their best creatures on it, and handles the collect pad.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local CreatureModel = require(Shared.CreatureModel)
local Format = require(Shared.Format)

local PlotService = {}

local plotOwners: { [Model]: Player } = {}
local playerPlots: { [Player]: Model } = {}
local stored: { [Player]: number } = {}
local onCollect: ((Player, number) -> ())? = nil
local onHomePad: ((Player) -> ())? = nil
local onSteal: ((Player, Player, string) -> ())? = nil

local function plotsFolder(): Folder
	return (Workspace:WaitForChild("Map") :: Folder):WaitForChild("Plots") :: Folder
end

local function setSign(part: BasePart?, text: string)
	if not part then
		return
	end
	local gui = part:FindFirstChild("Sign")
	local label = gui and gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

function PlotService.Init(collectHandler: (Player, number) -> ())
	onCollect = collectHandler
	for _, child in plotsFolder():GetChildren() do
		if not child:IsA("Model") then
			continue
		end
		local plot = child :: Model
		local pad = plot:FindFirstChild("CollectPad")
		if pad and pad:IsA("BasePart") then
			local debounce: { [Player]: boolean } = {}
			pad.Touched:Connect(function(hit)
				local player = Players:GetPlayerFromCharacter(hit.Parent :: any)
				if not player or plotOwners[plot] ~= player or debounce[player] then
					return
				end
				debounce[player] = true
				if onHomePad then
					onHomePad(player)
				end
				PlotService.Collect(player)
				task.delay(0.5, function()
					debounce[player] = nil
				end)
			end)
		end
	end
end

-- homePad: owner stepped on their own pad. steal: (thief, owner, creatureId).
function PlotService.SetRaidHandlers(homePad: (Player) -> (), steal: (Player, Player, string) -> ())
	onHomePad = homePad
	onSteal = steal
end

-- Shows or hides the glowing shield over a player's base.
function PlotService.SetShield(player: Player, on: boolean)
	local plot = playerPlots[player]
	local base = plot and plot:FindFirstChild("Base")
	if not plot or not base or not base:IsA("BasePart") then
		return
	end
	local shield = plot:FindFirstChild("Shield")
	if on and not shield then
		local part = Instance.new("Part")
		part.Name = "Shield"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.ForceField
		part.Color = Color3.fromRGB(90, 170, 255)
		part.Transparency = 0.3
		part.Size = Vector3.new(base.Size.X, 24, base.Size.Z)
		part.CFrame = base.CFrame * CFrame.new(0, 12, 0)
		part.Parent = plot
	elseif not on and shield then
		shield:Destroy()
	end
end

function PlotService.Assign(player: Player): Model?
	for _, plot in plotsFolder():GetChildren() do
		if plot:IsA("Model") and not plotOwners[plot] then
			plotOwners[plot] = player
			playerPlots[player] = plot
			stored[player] = 0
			setSign(plot:FindFirstChild("Base") :: BasePart?, `{player.DisplayName}'s Base`)
			return plot
		end
	end
	warn("[PlotService] No free plot for", player.Name)
	return nil
end

function PlotService.Release(player: Player)
	local plot = playerPlots[player]
	if plot then
		local display = plot:FindFirstChild("Display")
		if display then
			display:Destroy()
		end
		local shield = plot:FindFirstChild("Shield")
		if shield then
			shield:Destroy()
		end
		setSign(plot:FindFirstChild("Base") :: BasePart?, "Empty Plot")
		setSign(plot:FindFirstChild("CollectPad") :: BasePart?, "Collect $0")
		plotOwners[plot] = nil
	end
	playerPlots[player] = nil
	stored[player] = nil
end

function PlotService.GetPlot(player: Player): Model?
	return playerPlots[player]
end

-- Where a player teleports to when they press "Base".
function PlotService.HomeCFrame(player: Player): CFrame?
	local plot = playerPlots[player]
	local pad = plot and plot:FindFirstChild("CollectPad") :: BasePart?
	if pad then
		return pad.CFrame + Vector3.new(0, 4, 6)
	end
	return nil
end

-- creatureIds: the creatures to show, best first. slots: how many pedestals.
function PlotService.Render(player: Player, creatureIds: { string }, slots: number)
	local plot = playerPlots[player]
	if not plot then
		return
	end
	local base = plot:FindFirstChild("Base") :: BasePart?
	if not base then
		return
	end

	local old = plot:FindFirstChild("Display")
	if old then
		old:Destroy()
	end
	local display = Instance.new("Folder")
	display.Name = "Display"

	local columns = 5
	local spacing = 9
	for i = 1, slots do
		local col = (i - 1) % columns
		local row = math.floor((i - 1) / columns)
		local offset = Vector3.new((col - (columns - 1) / 2) * spacing, 1.1, -24 + row * spacing)
		local pedestal = Instance.new("Part")
		pedestal.Name = "Pedestal" .. i
		pedestal.Anchored = true
		pedestal.Size = Vector3.new(6, 1.2, 6)
		pedestal.Color = Color3.fromRGB(160, 150, 140)
		pedestal.Material = Enum.Material.Slate
		pedestal.CFrame = base.CFrame * CFrame.new(offset)
		pedestal.Parent = display

		local id = creatureIds[i]
		if id then
			local model = CreatureModel.Build(id)
			local body = model.PrimaryPart :: BasePart
			-- Face the collect pad side so players see the eyes.
			model:PivotTo(pedestal.CFrame * CFrame.new(0, 0.6 + body.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0))

			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "StealPrompt"
			prompt.ActionText = "Steal"
			prompt.ObjectText = model.Name
			prompt.HoldDuration = GameConfig.Raid.HoldSeconds
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("OwnerUserId", player.UserId)
			prompt.Triggered:Connect(function(thief)
				if onSteal and thief ~= player then
					onSteal(thief, player, id)
				end
			end)
			prompt.Parent = body

			model.Parent = display
		end
	end
	display.Parent = plot
end

function PlotService.AddStored(player: Player, amount: number)
	if stored[player] == nil then
		return
	end
	stored[player] += amount
	local plot = playerPlots[player]
	if plot then
		setSign(plot:FindFirstChild("CollectPad") :: BasePart?, "Collect " .. Format.Cash(stored[player]))
	end
end

function PlotService.GetStored(player: Player): number
	return stored[player] or 0
end

function PlotService.Collect(player: Player)
	local amount = stored[player]
	if not amount or amount <= 0 then
		return
	end
	stored[player] = 0
	local plot = playerPlots[player]
	if plot then
		setSign(plot:FindFirstChild("CollectPad") :: BasePart?, "Collect $0")
	end
	if onCollect then
		onCollect(player, amount)
	end
end

return PlotService
