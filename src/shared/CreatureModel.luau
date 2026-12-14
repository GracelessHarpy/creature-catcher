--!strict
-- Builds a simple, readable creature model from code so the game works with no art yet.
-- Later, swap this for real meshes: keep the same function name and return a Model.

local Creatures = require(script.Parent.Config.Creatures)
local Rarities = require(script.Parent.Config.Rarities)

local CreatureModel = {}

local function eye(parent: BasePart, offset: Vector3, size: number)
	local white = Instance.new("Part")
	white.Name = "Eye"
	white.Shape = Enum.PartType.Ball
	white.Size = Vector3.one * size
	white.Color = Color3.new(1, 1, 1)
	white.Material = Enum.Material.SmoothPlastic
	white.CanCollide = false
	white.CanQuery = false
	white.Massless = true
	white.CFrame = parent.CFrame * CFrame.new(offset)
	white.Parent = parent.Parent

	local pupil = white:Clone()
	pupil.Name = "Pupil"
	pupil.Size = Vector3.one * size * 0.5
	pupil.Color = Color3.new(0.05, 0.05, 0.05)
	pupil.CFrame = white.CFrame * CFrame.new(0, 0, -size * 0.35)
	pupil.Parent = parent.Parent

	for _, p in { white, pupil } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = parent
		weld.Part1 = p
		weld.Parent = p
	end
end

local function attach(body: BasePart, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = "Accessory"
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.CanCollide = false
	p.CanQuery = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = body.CFrame * offset
	p.Parent = body.Parent
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = p
	weld.Parent = p
	return p
end

-- Simple extras that make weekly creatures look different from everything else.
local function accessory(body: BasePart, kind: string, s: number)
	local white = Color3.new(1, 1, 1)
	local gold = Color3.fromRGB(255, 210, 60)
	if kind == "Horns" then
		for _, side in { -1, 1 } do
			attach(
				body,
				Vector3.new(s * 0.14, s * 0.55, s * 0.14),
				CFrame.new(side * s * 0.28, s * 0.55, 0) * CFrame.Angles(0, 0, -side * math.rad(20)),
				white
			)
		end
	elseif kind == "Halo" then
		-- A cylinder's round faces point along X, so tip it to lie flat.
		attach(
			body,
			Vector3.new(s * 0.06, s * 0.8, s * 0.8),
			CFrame.new(0, s * 0.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
			gold,
			Enum.PartType.Cylinder
		)
	elseif kind == "Wings" then
		for _, side in { -1, 1 } do
			attach(
				body,
				Vector3.new(s * 0.7, s * 0.5, s * 0.06),
				CFrame.new(side * s * 0.7, s * 0.2, s * 0.15) * CFrame.Angles(0, side * math.rad(25), side * math.rad(15)),
				white
			)
		end
	elseif kind == "Crown" then
		attach(
			body,
			Vector3.new(s * 0.22, s * 0.5, s * 0.5),
			CFrame.new(0, s * 0.58, 0) * CFrame.Angles(0, 0, math.rad(90)),
			gold,
			Enum.PartType.Cylinder
		)
		for i = 0, 3 do
			local angle = i * math.pi / 2
			attach(
				body,
				Vector3.one * s * 0.14,
				CFrame.new(math.cos(angle) * s * 0.2, s * 0.74, math.sin(angle) * s * 0.2),
				white,
				Enum.PartType.Ball
			)
		end
	end
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 230, 110)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(60, 150, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 80, 255)),
})

local function sparkle(body: BasePart, color: ColorSequence, rate: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "VariantSparkle"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = color
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(2, 4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = rate
	emitter.Parent = body
end

-- key is a creature id, optionally with a variant: "Puffbun" or "Puffbun:Golden".
function CreatureModel.Build(key: string, showLabel: boolean?): Model
	local found = Creatures.Get(key)
	assert(found, "Unknown creature " .. tostring(key))
	local def = found :: Creatures.Creature
	local rarity = Rarities[def.Rarity]
	local variant = Creatures.VariantOf(key)

	local model = Instance.new("Model")
	model.Name = Creatures.DisplayName(key)

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = if def.Shape == "Block" then Enum.PartType.Block else Enum.PartType.Ball
	body.Size = Vector3.one * def.Size
	body.Color = def.Color
	body.Material = if rarity.Order >= 5 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.Parent = model
	model.PrimaryPart = body

	local eyeSize = def.Size * 0.28
	eye(body, Vector3.new(-def.Size * 0.2, def.Size * 0.15, -def.Size * 0.42), eyeSize)
	eye(body, Vector3.new(def.Size * 0.2, def.Size * 0.15, -def.Size * 0.42), eyeSize)

	if def.Limited then
		body.Material = Enum.Material.Glass
		accessory(body, def.Accessory or "Halo", def.Size)
		sparkle(body, ColorSequence.new(rarity.Color), 10)
	end

	if variant.Id == "Shiny" then
		body.Reflectance = 0.35
		sparkle(body, ColorSequence.new(variant.Color), 8)
	elseif variant.Id == "Golden" then
		body.Color = variant.Color
		body.Material = Enum.Material.Metal
		body.Reflectance = 0.3
		sparkle(body, ColorSequence.new(variant.Color), 12)
	elseif variant.Id == "Rainbow" then
		body.Color = variant.Color
		body.Material = Enum.Material.Neon
		sparkle(body, RAINBOW, 25)
	end
	if variant.Order > 0 then
		local glow = Instance.new("PointLight")
		glow.Name = "VariantGlow"
		glow.Color = variant.Color
		glow.Range = 8 + variant.Order * 3
		glow.Brightness = 1.5
		glow.Parent = body
	end

	if rarity.Order >= 4 then
		local light = Instance.new("PointLight")
		light.Color = rarity.Color
		light.Range = 10
		light.Brightness = 2
		light.Parent = body
	end

	if showLabel ~= false then
		local gui = Instance.new("BillboardGui")
		gui.Name = "Label"
		gui.Size = UDim2.fromOffset(160, 44)
		gui.StudsOffset = Vector3.new(0, def.Size * 0.5 + 1.5, 0)
		gui.AlwaysOnTop = false
		gui.MaxDistance = 120
		gui.Parent = body

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(1, 0, 0.55, 0)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Font = Enum.Font.FredokaOne
		nameLabel.TextScaled = true
		nameLabel.TextColor3 = Color3.new(1, 1, 1)
		nameLabel.TextStrokeTransparency = 0.3
		nameLabel.Text = model.Name
		if variant.Order > 0 then
			nameLabel.TextColor3 = variant.Color
		end
		if variant.Id == "Rainbow" then
			nameLabel.TextColor3 = Color3.new(1, 1, 1)
			local gradient = Instance.new("UIGradient")
			gradient.Color = RAINBOW
			gradient.Parent = nameLabel
		end
		nameLabel.Parent = gui

		local rarityLabel = nameLabel:Clone()
		rarityLabel.Position = UDim2.fromScale(0, 0.55)
		rarityLabel.Size = UDim2.new(1, 0, 0.45, 0)
		rarityLabel.TextColor3 = rarity.Color
		rarityLabel.Text = rarity.Name
		rarityLabel.Parent = gui
	end

	return model
end

return CreatureModel
