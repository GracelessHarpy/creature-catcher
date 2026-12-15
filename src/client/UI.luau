--!strict
-- All on-screen UI, built from code so it works with no assets.
-- Later you can replace pieces with designed UI; keep the same Update() calls.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Baits = require(Shared.Config.Baits)
local Zones = require(Shared.Config.Zones)
local Creatures = require(Shared.Config.Creatures)
local Rarities = require(Shared.Config.Rarities)
local Monetization = require(Shared.Config.Monetization)
local Weekly = require(Shared.Config.Weekly)
local Format = require(Shared.Format)

local UI = {}

local player = Players.LocalPlayer
local state: any = nil
local selectedBait = "Berry"
local request: (string, ...any) -> () = function() end

local COLORS = {
	Panel = Color3.fromRGB(30, 32, 45),
	Button = Color3.fromRGB(70, 130, 255),
	Good = Color3.fromRGB(70, 200, 110),
	Bad = Color3.fromRGB(230, 80, 80),
	Gold = Color3.fromRGB(255, 200, 60),
	Text = Color3.new(1, 1, 1),
	Muted = Color3.fromRGB(170, 175, 190),
}

local gui: ScreenGui
local cashLabel: TextLabel
local incomeLabel: TextLabel
local luckLabel: TextLabel
local baitBar: Frame
local toastHolder: Frame
local shopPanel: ScrollingFrame
local storePanel: ScrollingFrame
local indexPanel: ScrollingFrame
local carryLabel: TextLabel
local refreshers: { () -> () } = {}

---------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2?, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos or UDim2.new()
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color or COLORS.Text
	l.TextStrokeTransparency = 0.5
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, size: UDim2, color: Color3?, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = color or COLORS.Button
	b.AutoButtonColor = true
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = COLORS.Text
	b.Text = text
	b.Parent = parent
	corner(b, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = b
	b.Activated:Connect(function()
		onClick()
	end)
	return b
end

local function panel(title: string): ScrollingFrame
	local frame = Instance.new("ScrollingFrame")
	frame.Name = title
	frame.Size = UDim2.fromScale(0.5, 0.65)
	frame.Position = UDim2.fromScale(0.25, 0.17)
	frame.BackgroundColor3 = COLORS.Panel
	frame.BackgroundTransparency = 0.05
	frame.BorderSizePixel = 0
	frame.ScrollBarThickness = 8
	frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	frame.CanvasSize = UDim2.new()
	frame.Visible = false
	frame.Parent = gui
	corner(frame, 14)

	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(300, 260)
	size.MaxSize = Vector2.new(560, 620)
	size.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = frame

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = frame

	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(0.94, 0, 0, 40)
	header.LayoutOrder = 0
	header.Parent = frame
	label(header, title, UDim2.fromScale(0.8, 1), nil, COLORS.Gold).TextXAlignment = Enum.TextXAlignment.Left
	button(header, "X", UDim2.new(0, 40, 0, 40), COLORS.Bad, function()
		frame.Visible = false
	end).Position = UDim2.new(1, -40, 0, 0)
	return frame
end

-- A row: description on the left, a button on the right.
local function row(parent: Instance, order: number, buttonColor: Color3?, onClick: () -> ()): (TextLabel, TextButton, Frame)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0.94, 0, 0, 48)
	frame.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
	frame.LayoutOrder = order
	frame.Parent = parent
	corner(frame, 8)
	local text = label(frame, "", UDim2.new(0.62, -8, 0.8, 0), UDim2.new(0, 8, 0.1, 0))
	text.TextXAlignment = Enum.TextXAlignment.Left
	local btn = button(frame, "", UDim2.new(0.36, -6, 0.8, 0), buttonColor, onClick)
	btn.Position = UDim2.new(0.64, 0, 0.1, 0)
	return text, btn, frame
end

local function section(parent: Instance, order: number, title: string)
	local l = label(parent, title, UDim2.new(0.94, 0, 0, 28), nil, COLORS.Muted)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.LayoutOrder = order
end

local function openOnly(target: GuiObject)
	for _, p in { shopPanel, storePanel, indexPanel } do
		if p ~= target then
			p.Visible = false
		end
	end
	target.Visible = not target.Visible
end

---------------------------------------------------------------------
-- Toasts
---------------------------------------------------------------------

function UI.Toast(text: string, kind: string?)
	local color = COLORS.Panel
	if kind == "goal" then
		color = Color3.fromRGB(150, 110, 10)
		UI.Flash("GOAL COMPLETE!", COLORS.Gold)
		UI.PlaySound("Goal")
	end
	if kind == "good" or kind == "cash" then
		color = Color3.fromRGB(40, 120, 70)
	elseif kind == "bad" then
		color = Color3.fromRGB(140, 40, 50)
	elseif kind == "rare" then
		color = Color3.fromRGB(150, 90, 20)
	end
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 0, 36)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0.1
	frame.Parent = toastHolder
	corner(frame, 8)
	label(frame, text, UDim2.new(1, -12, 0.8, 0), UDim2.new(0, 6, 0.1, 0))
	task.delay(3, function()
		local tween = TweenService:Create(frame, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		tween:Play()
		for _, d in frame:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end
		tween.Completed:Wait()
		frame:Destroy()
	end)
end

-- Built-in Roblox sounds, so nothing needs uploading. Swap these ids for custom sounds later.
local SOUNDS: { [string]: string } = {
	Throw = "rbxasset://sounds/swoosh.wav",
	Perfect = "rbxasset://sounds/electronicpingshort.wav",
	Catch = "rbxasset://sounds/electronicpingshort.wav",
	BigCatch = "rbxasset://sounds/victory.wav",
	Miss = "rbxasset://sounds/button.wav",
	Goal = "rbxasset://sounds/victory.wav",
}
local soundCache: { [string]: Sound } = {}

function UI.PlaySound(name: string)
	local id = SOUNDS[name]
	if not id then
		return
	end
	local sound = soundCache[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = id
		sound.Volume = 0.6
		sound.Parent = gui
		soundCache[name] = sound
	end
	sound:Play()
end

-- Short punchy text in the middle of the screen.
function UI.Flash(text: string, color: Color3)
	local l = label(gui, text, UDim2.fromScale(0.5, 0.1), UDim2.fromScale(0.25, 0.42), color)
	l.TextStrokeTransparency = 0
	local scale = Instance.new("UIScale")
	scale.Scale = 0.6
	scale.Parent = l
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(0.7, function()
		local t = TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		l:Destroy()
	end)
end

-- Big center popup for a catch.
function UI.CatchPopup(success: boolean, creatureId: string, chance: number, isNew: boolean)
	local def = Creatures.Get(creatureId)
	if not def then
		return
	end
	local rarity = Rarities[def.Rarity]
	local name = Creatures.DisplayName(creatureId)
	local text
	if success then
		text = (if isNew then "NEW! " else "") .. `Caught {name}!  +{Format.Cash(Creatures.Income(creatureId))}/s`
		UI.PlaySound(if rarity.Order >= 4 then "BigCatch" else "Catch")
	else
		UI.PlaySound("Miss")
		text = `{name} escaped! ({math.floor(chance * 100)}% chance)`
	end
	local l = label(gui, text, UDim2.fromScale(0.6, 0.08), UDim2.fromScale(0.2, 0.3), if success then rarity.Color else COLORS.Bad)
	l.TextStrokeTransparency = 0
	l.TextTransparency = 1
	TweenService:Create(l, TweenInfo.new(0.15), { TextTransparency = 0 }):Play()
	task.delay(1.4, function()
		local t = TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		l:Destroy()
	end)
end

---------------------------------------------------------------------
-- Build
---------------------------------------------------------------------

local function buildHud()
	-- Money box in the top-right corner, out of the way of the action.
	local top = Instance.new("Frame")
	top.Size = UDim2.new(0, 190, 0, 62)
	top.Position = UDim2.new(1, -198, 0, 6)
	top.BackgroundColor3 = COLORS.Panel
	top.BackgroundTransparency = 0.2
	top.Parent = gui
	corner(top, 10)
	cashLabel = label(top, "$0", UDim2.new(1, -12, 0.5, 0), UDim2.new(0, 6, 0.02, 0), COLORS.Gold)
	incomeLabel = label(top, "+$0/s", UDim2.new(1, -12, 0.26, 0), UDim2.new(0, 6, 0.5, 0), COLORS.Good)
	luckLabel = label(top, "", UDim2.new(1, -12, 0.2, 0), UDim2.new(0, 6, 0.77, 0), COLORS.Muted)

	local weeklyLabel = label(gui, "", UDim2.new(0, 190, 0, 16), UDim2.new(1, -198, 0, 70), Rarities.Limited.Color)
	weeklyLabel.TextStrokeTransparency = 0
	table.insert(refreshers, function()
		local def = state.WeeklyId and Creatures.ById[state.WeeklyId]
		weeklyLabel.Visible = def ~= nil
		if def then
			local left: number = state.WeeklyLeft
			local days = math.floor(left / 86400)
			local hours = math.floor(left % 86400 / 3600)
			local timeText = if days > 0 then `{days}d {hours}h` else `{hours}h {math.floor(left % 3600 / 60)}m`
			weeklyLabel.Text = `Weekly: {def.Name} ({timeText})`
		end
	end)

	-- Goal strip at the top center: always says what to do next.
	local goal = Instance.new("Frame")
	goal.Size = UDim2.new(0.42, 0, 0, 40)
	goal.Position = UDim2.new(0.29, 0, 0, 6)
	goal.BackgroundColor3 = COLORS.Panel
	goal.BackgroundTransparency = 0.25
	goal.Parent = gui
	corner(goal, 10)
	local goalText = label(goal, "", UDim2.new(1, -12, 0.56, 0), UDim2.new(0, 6, 0.04, 0))
	local goalReward = label(goal, "", UDim2.new(1, -12, 0.36, 0), UDim2.new(0, 6, 0.6, 0), COLORS.Gold)
	table.insert(refreshers, function()
		local quest = state.Quest
		goal.Visible = quest ~= nil
		if quest then
			goalText.Text = "Goal: " .. quest.Text
			local progress = if quest.Goal > 1 then `{quest.Progress}/{quest.Goal}   ` else ""
			goalReward.Text = `{progress}Reward {Format.Cash(quest.Reward)}`
		end
	end)

	local side = Instance.new("Frame")
	side.BackgroundTransparency = 1
	side.Size = UDim2.new(0, 110, 0, 5 * 54)
	side.Position = UDim2.new(0, 10, 0.5, -(5 * 54) / 2)
	side.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = side
	button(side, "Shop", UDim2.new(1, 0, 0, 46), COLORS.Good, function()
		openOnly(shopPanel)
	end)
	button(side, "Store", UDim2.new(1, 0, 0, 46), COLORS.Gold, function()
		openOnly(storePanel)
	end)
	button(side, "Index", UDim2.new(1, 0, 0, 46), Color3.fromRGB(180, 90, 255), function()
		openOnly(indexPanel)
	end)
	button(side, "Base", UDim2.new(1, 0, 0, 46), COLORS.Button, function()
		request("Home")
	end)
	local lockButton = button(side, "Lock Base", UDim2.new(1, 0, 0, 46), Color3.fromRGB(60, 150, 220), function()
		request("LockBase")
	end)
	-- Keep the buttons in the order they were made.
	local position = 0
	for _, child in side:GetChildren() do
		if child:IsA("TextButton") then
			position += 1
			child.LayoutOrder = position
		end
	end
	table.insert(refreshers, function()
		if state.ShieldLeft > 0 then
			lockButton.Text = `Shield {math.ceil(state.ShieldLeft)}s`
			lockButton.BackgroundColor3 = COLORS.Good
		elseif state.LockCooldownLeft > 0 then
			lockButton.Text = `Lock in {math.ceil(state.LockCooldownLeft)}s`
			lockButton.BackgroundColor3 = COLORS.Muted
		else
			lockButton.Text = "Lock Base"
			lockButton.BackgroundColor3 = Color3.fromRGB(60, 150, 220)
		end
	end)

	carryLabel = label(gui, "", UDim2.fromScale(0.6, 0.06), UDim2.fromScale(0.2, 0.2), COLORS.Gold)
	carryLabel.TextStrokeTransparency = 0
	carryLabel.Visible = false
	table.insert(refreshers, function()
		local carried: string? = state.Carrying
		carryLabel.Visible = carried ~= nil
		if carried then
			carryLabel.Text = `Carrying {Creatures.DisplayName(carried)}! Run to your base pad!`
		end
	end)

	toastHolder = Instance.new("Frame")
	toastHolder.BackgroundTransparency = 1
	toastHolder.Size = UDim2.new(0, 260, 0, 200)
	toastHolder.Position = UDim2.new(1, -268, 0, 92)
	toastHolder.Parent = gui
	local toastLayout = Instance.new("UIListLayout")
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.Parent = toastHolder

	baitBar = Instance.new("Frame")
	baitBar.BackgroundTransparency = 1
	baitBar.Size = UDim2.new(0, 4 * 118, 0, 64)
	baitBar.Position = UDim2.new(0.5, -(4 * 118) / 2, 1, -76)
	baitBar.Parent = gui
	local barLayout = Instance.new("UIListLayout")
	barLayout.FillDirection = Enum.FillDirection.Horizontal
	barLayout.Padding = UDim.new(0, 8)
	barLayout.SortOrder = Enum.SortOrder.LayoutOrder
	barLayout.Parent = baitBar

	for _, bait in Baits.List do
		local b = button(baitBar, bait.Name, UDim2.new(0, 110, 1, 0), COLORS.Panel, function()
			selectedBait = bait.Id
			UI.Update(state)
		end)
		b.Name = bait.Id
		b.LayoutOrder = bait.Order
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = bait.Color
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = b
	end
end

local function buildShop()
	shopPanel = panel("Shop")
	local order = 1

	section(shopPanel, order, "Bait (better bait = higher catch chance)")
	for _, bait in Baits.List do
		order += 1
		local text, btn = row(shopPanel, order, COLORS.Good, function()
			request("BuyBait", bait.Id, 1)
		end)
		btn.Size = UDim2.new(0.17, -4, 0.8, 0)
		local btn10 = button(btn.Parent :: Instance, "x10", UDim2.new(0.17, -4, 0.8, 0), COLORS.Good, function()
			request("BuyBait", bait.Id, 10)
		end)
		btn10.Position = UDim2.new(0.83, 0, 0.1, 0)
		table.insert(refreshers, function()
			text.Text = `{bait.Name}  (power {bait.Power})`
			btn.Text = Format.Cash(bait.Cost)
		end)
	end

	order += 1
	section(shopPanel, order, "Base")
	order += 1
	local slotText, slotBtn = row(shopPanel, order, COLORS.Button, function()
		request("BuySlot")
	end)
	table.insert(refreshers, function()
		slotText.Text = `Base slots: {state.Slots}`
		if state.SlotsBought >= state.MaxSlots then
			slotBtn.Text = "MAX"
		else
			slotBtn.Text = "+1 for " .. Format.Cash(state.SlotCost)
		end
	end)
	order += 1
	local sellText, sellBtn = row(shopPanel, order, COLORS.Bad, function()
		request("SellStorage")
	end)
	table.insert(refreshers, function()
		sellText.Text = `Extra creatures in storage: {state.Storage}`
		sellBtn.Text = "Sell extras"
	end)

	order += 1
	section(shopPanel, order, "Fusion (3 of the same creature make 1 stronger one)")
	order += 1
	local fuseText, fuseBtn = row(shopPanel, order, Color3.fromRGB(180, 90, 255), function()
		request("Fuse")
	end)
	table.insert(refreshers, function()
		local ready: number = state.FusionsReady or 0
		fuseText.Text = `Ready to fuse: {ready}`
		fuseBtn.Text = "Fuse all"
		fuseBtn.BackgroundColor3 = if ready > 0 then Color3.fromRGB(180, 90, 255) else COLORS.Muted
	end)

	order += 1
	section(shopPanel, order, "Zones")
	for _, zone in Zones.List do
		if zone.UnlockCost <= 0 then
			continue
		end
		order += 1
		local text, btn = row(shopPanel, order, COLORS.Button, function()
			request("UnlockZone", zone.Id)
		end)
		table.insert(refreshers, function()
			text.Text = zone.Name
			if state.Zones[zone.Id] then
				btn.Text = "Unlocked"
				btn.BackgroundColor3 = COLORS.Muted
			else
				btn.Text = Format.Cash(zone.UnlockCost)
				btn.BackgroundColor3 = COLORS.Button
			end
		end)
	end

	order += 1
	section(shopPanel, order, "Rebirth (resets progress, +50% income forever)")
	order += 1
	local rbText, rbBtn = row(shopPanel, order, COLORS.Gold, function()
		request("Rebirth")
	end)
	table.insert(refreshers, function()
		rbText.Text = `Rebirths: {state.Rebirths}`
		rbBtn.Text = Format.Cash(state.RebirthCost)
	end)
end

local function buildStore()
	storePanel = panel("Store")
	local order = 1
	local empty = label(storePanel, "Coming soon!", UDim2.new(0.94, 0, 0, 40), nil, COLORS.Muted)
	empty.LayoutOrder = 999

	section(storePanel, order, "Game passes (forever)")
	for key, pass in Monetization.GamePasses do
		order += 1
		local text, btn, frame = row(storePanel, order, COLORS.Gold, function()
			request("BuyPass", key)
		end)
		text.Text = `{pass.Name}: {pass.Description}`
		table.insert(refreshers, function()
			frame.Visible = state.Available.Passes[key] == true
			btn.Text = if state.Passes[key] then "Owned" else "Buy"
		end)
	end
	order += 1
	section(storePanel, order, "Boosts")
	for key, product in Monetization.Products do
		order += 1
		local text, btn, frame = row(storePanel, order, COLORS.Gold, function()
			request("BuyProduct", key)
		end)
		text.Text = `{product.Name}: {product.Description}`
		btn.Text = "Buy"
		table.insert(refreshers, function()
			frame.Visible = state.Available.Products[key] == true
		end)
	end
	table.insert(refreshers, function()
		empty.Visible = next(state.Available.Passes) == nil and next(state.Available.Products) == nil
	end)
end

local function buildIndex()
	indexPanel = panel("Index")
	local order = 1

	local summary = label(indexPanel, "", UDim2.new(0.94, 0, 0, 30), nil, COLORS.Text)
	summary.LayoutOrder = order
	local bonus = label(indexPanel, "", UDim2.new(0.94, 0, 0, 24), nil, COLORS.Good)
	order += 1
	bonus.LayoutOrder = order
	table.insert(refreshers, function()
		local found = 0
		for _, def in Creatures.List do
			if state.Discovered[def.Id] then
				found += 1
			end
		end
		summary.Text = `Discovered {found} / {#Creatures.List}`
		bonus.Text = `Finish a zone for +10% income forever. Zones finished: {state.ZonesCompleted}`
	end)

	order += 1
	section(indexPanel, order, "Limited (one per week, then gone forever)")
	for week, id in Weekly.Schedule do
		local def = Creatures.ById[id]
		if not def then
			continue
		end
		order += 1
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(0.94, 0, 0, 36)
		frame.BackgroundColor3 = Color3.fromRGB(35, 60, 70)
		frame.LayoutOrder = order
		frame.Parent = indexPanel
		corner(frame, 8)
		local nameLabel = label(frame, "", UDim2.new(0.5, -8, 0.8, 0), UDim2.new(0, 8, 0.1, 0))
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		local statusLabel = label(frame, "", UDim2.new(0.46, 0, 0.7, 0), UDim2.new(0.52, 0, 0.15, 0))
		statusLabel.TextXAlignment = Enum.TextXAlignment.Right
		table.insert(refreshers, function()
			local owned = state.Discovered[id] == true
			local current: number = state.WeekNumber
			frame.Visible = week <= current
			nameLabel.Text = if owned or week == current then def.Name else "???"
			nameLabel.TextColor3 = if owned then Rarities.Limited.Color else COLORS.Muted
			if owned then
				statusLabel.Text = "Collected"
				statusLabel.TextColor3 = COLORS.Good
			elseif week == current then
				statusLabel.Text = "This week only!"
				statusLabel.TextColor3 = COLORS.Gold
			else
				statusLabel.Text = "Missed"
				statusLabel.TextColor3 = COLORS.Bad
			end
		end)
	end

	for _, zone in Zones.List do
		order += 1
		section(indexPanel, order, zone.Name)
		for _, def in Creatures.ByZone[zone.Id] do
			order += 1
			local rarity = Rarities[def.Rarity]
			local frame = Instance.new("Frame")
			frame.Size = UDim2.new(0.94, 0, 0, 36)
			frame.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
			frame.LayoutOrder = order
			frame.Parent = indexPanel
			corner(frame, 8)
			local nameLabel = label(frame, "", UDim2.new(0.5, -8, 0.8, 0), UDim2.new(0, 8, 0.1, 0))
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			local rarityLabel = label(frame, rarity.Name, UDim2.new(0.25, 0, 0.7, 0), UDim2.new(0.5, 0, 0.15, 0), rarity.Color)
			local incomeLabelRow = label(frame, "", UDim2.new(0.23, 0, 0.7, 0), UDim2.new(0.76, 0, 0.15, 0), COLORS.Good)
			table.insert(refreshers, function()
				local known = state.Discovered[def.Id] == true
				nameLabel.Text = if known then def.Name else "???"
				nameLabel.TextColor3 = if known then COLORS.Text else COLORS.Muted
				incomeLabelRow.Text = if known then `{Format.Cash(def.Income)}/s` else ""
				rarityLabel.TextTransparency = if known then 0 else 0.4
			end)
		end
	end
end

---------------------------------------------------------------------
-- Public
---------------------------------------------------------------------

function UI.Init(requestFn: (string, ...any) -> ())
	request = requestFn
	gui = Instance.new("ScreenGui")
	gui.Name = "CreatureCatcherUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.Parent = player:WaitForChild("PlayerGui")
	buildHud()
	buildShop()
	buildStore()
	buildIndex()
end

function UI.SelectedBait(): string
	return selectedBait
end

function UI.Update(newState: any)
	if not newState then
		return
	end
	state = newState
	cashLabel.Text = Format.Cash(state.Cash)
	incomeLabel.Text = `+{Format.Cash(state.Income)}/s   Stored: {Format.Cash(state.Stored)}`
	local luckText = `Luck x{string.format("%.1f", state.Luck)}`
	if state.LuckBoostLeft > 0 then
		luckText ..= `  (boost {math.ceil(state.LuckBoostLeft / 60)}m)`
	end
	luckLabel.Text = luckText

	-- If the selected bait ran out, switch to the best one the player still has.
	if (state.Bait[selectedBait] or 0) <= 0 then
		for i = #Baits.List, 1, -1 do
			local id = Baits.List[i].Id
			if (state.Bait[id] or 0) > 0 then
				selectedBait = id
				break
			end
		end
	end
	for _, bait in Baits.List do
		local b = baitBar:FindFirstChild(bait.Id)
		if b and b:IsA("TextButton") then
			b.Text = `{bait.Name}\n{state.Bait[bait.Id] or 0}`
			b.BackgroundColor3 = if bait.Id == selectedBait then Color3.fromRGB(80, 85, 120) else COLORS.Panel
		end
	end
	for _, fn in refreshers do
		fn()
	end
end

function UI.State(): any
	return state
end

return UI
