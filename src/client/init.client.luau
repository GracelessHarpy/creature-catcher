--!strict
-- Client entry point: UI, plus click/tap on a wild creature to throw bait.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Creatures = require(Shared.Config.Creatures)
local Baits = require(Shared.Config.Baits)
local GameConfig = require(Shared.Config.GameConfig)

local UI = require(script:WaitForChild("UI"))
local Minigame = require(script:WaitForChild("Minigame"))
local Rarities = require(Shared.Config.Rarities)

local player = Players.LocalPlayer
local RequestFn = Remotes.Function("Request")

local function request(action: string, ...: any)
	local args = table.pack(...)
	task.spawn(function()
		local ok, success, message = pcall(function()
			return RequestFn:InvokeServer(action, table.unpack(args, 1, args.n))
		end)
		if ok and message then
			UI.Toast(message, if success then "good" else "bad")
		end
	end)
end

UI.Init(request)

Remotes.Event("State").OnClientEvent:Connect(function(state)
	UI.Update(state)
end)
Remotes.Event("Notify").OnClientEvent:Connect(function(text, kind)
	UI.Toast(text, kind)
end)
Remotes.Event("CatchResult").OnClientEvent:Connect(function(success, creatureId, chance, isNew)
	UI.CatchPopup(success, creatureId, chance, isNew)
end)

request("GetState")

---------------------------------------------------------------------
-- Picking creatures
---------------------------------------------------------------------

local function wildFromInstance(inst: Instance?): Model?
	while inst and inst ~= Workspace do
		if inst:IsA("Model") and CollectionService:HasTag(inst, "WildCreature") then
			return inst
		end
		inst = inst.Parent
	end
	return nil
end

-- Mouse positions exclude the top bar inset (ScreenPointToRay); touch taps include it (ViewportPointToRay).
local function pick(screenPos: Vector2, isViewport: boolean?): Model?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local ray = if isViewport
		then camera:ViewportPointToRay(screenPos.X, screenPos.Y)
		else camera:ScreenPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	return wildFromInstance(result and result.Instance)
end

local function tryCatch(screenPos: Vector2, isViewport: boolean?)
	local model = pick(screenPos, isViewport)
	if not model then
		return
	end
	local uid = model:GetAttribute("Uid")
	local key = model:GetAttribute("CreatureId")
	if type(uid) ~= "string" or type(key) ~= "string" or Minigame.IsActive() then
		return
	end
	local def = Creatures.Get(key)
	local state = UI.State()
	local baitId = UI.SelectedBait()
	local zone = model:GetAttribute("Zone")
	-- If the throw can't happen anyway, skip the timing bar and let the server explain why.
	local blocked = not def
		or not state
		or (state.Bait[baitId] or 0) <= 0
		or (type(zone) == "string" and not state.Zones[zone])
	if blocked or not def then
		request("Catch", uid, baitId, 1)
		return
	end
	Minigame.Play(Rarities[def.Rarity].Order, Creatures.DisplayName(key), function(quality)
		if quality == 2 then
			UI.Flash("PERFECT!", Color3.fromRGB(255, 200, 60))
			UI.PlaySound("Perfect")
		elseif quality == 1 then
			UI.Flash("Good throw", Color3.fromRGB(70, 200, 110))
			UI.PlaySound("Throw")
		else
			UI.Flash("Weak throw...", Color3.fromRGB(230, 80, 80))
			UI.PlaySound("Throw")
		end
		request("Catch", uid, baitId, quality)
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		tryCatch(Vector2.new(input.Position.X, input.Position.Y))
	end
end)

UserInputService.TouchTapInWorld:Connect(function(position, processed)
	if not processed then
		tryCatch(position, true)
	end
end)

-- You can't steal from yourself, so hide the Steal prompt on your own creatures.
ProximityPromptService.PromptShown:Connect(function(prompt)
	if prompt.Name == "StealPrompt" and prompt:GetAttribute("OwnerUserId") == player.UserId then
		prompt.Enabled = false
	end
end)

---------------------------------------------------------------------
-- Hover: highlight a creature and show your catch chance (desktop).
---------------------------------------------------------------------

local highlight = Instance.new("Highlight")
highlight.FillTransparency = 1
highlight.OutlineColor = Color3.new(1, 1, 1)
highlight.Enabled = false
highlight.Parent = Workspace

local hoverGui = Instance.new("BillboardGui")
hoverGui.Size = UDim2.fromOffset(140, 30)
hoverGui.AlwaysOnTop = true
hoverGui.Enabled = false
hoverGui.Parent = player:WaitForChild("PlayerGui")
local hoverLabel = Instance.new("TextLabel")
hoverLabel.Size = UDim2.fromScale(1, 1)
hoverLabel.BackgroundTransparency = 1
hoverLabel.Font = Enum.Font.FredokaOne
hoverLabel.TextScaled = true
hoverLabel.TextColor3 = Color3.new(1, 1, 1)
hoverLabel.TextStrokeTransparency = 0
hoverLabel.Parent = hoverGui

local function chanceText(model: Model): string
	local state = UI.State()
	local key = model:GetAttribute("CreatureId")
	if type(key) ~= "string" then
		return ""
	end
	local def = Creatures.Get(key)
	local bait = Baits.ById[UI.SelectedBait()]
	if not state or not def or not bait then
		return ""
	end
	local zone = model:GetAttribute("Zone")
	if type(zone) == "string" and not state.Zones[zone] then
		return "Zone locked"
	end
	local chance = math.clamp(bait.Power / Creatures.Difficulty(key) * state.Luck, GameConfig.MinCatchChance, GameConfig.MaxCatchChance)
	return `{math.floor(chance * 100)}% (x2 if Perfect)`
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	local model = pick(Vector2.new(input.Position.X, input.Position.Y))
	if model and model.PrimaryPart then
		highlight.Adornee = model
		highlight.Enabled = true
		hoverGui.Adornee = model.PrimaryPart
		hoverGui.StudsOffset = Vector3.new(0, -(model.PrimaryPart :: BasePart).Size.Y, 0)
		hoverLabel.Text = chanceText(model)
		hoverGui.Enabled = true
	else
		highlight.Enabled = false
		hoverGui.Enabled = false
	end
end)
