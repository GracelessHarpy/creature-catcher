--!strict
-- Builds a simple playable map from code if the place doesn't have one yet.
-- If you build your own map in Studio, name it "Map" and include:
--   Map/Plots/Plot1..PlotN  (each a Model with a "Base" part)
--   Map/Zones/<ZoneId>      (one big flat part per zone, e.g. Map/Zones/Meadow)
-- and this builder will leave it alone.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Zones = require(Shared.Config.Zones)

local WorldBuilder = {}

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

-- width is in studs, so signs shrink with distance. maxDistance hides them when far away.
local function sign(parent: BasePart, text: string, height: number, color: Color3?, width: number?, maxDistance: number?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromScale(width or 30, (width or 30) / 5)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = maxDistance or 300
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
end

local function buildPlot(index: number, parent: Instance)
	local plot = Instance.new("Model")
	plot.Name = "Plot" .. index

	local x = -((GameConfig.PlotCount - 1) * 70) / 2 + (index - 1) * 70
	local base = part({
		Name = "Base",
		Size = Vector3.new(56, 1, 64),
		Position = Vector3.new(x, 1, -140),
		Color = Color3.fromRGB(230, 220, 190),
		Material = Enum.Material.WoodPlanks,
	})
	base.Parent = plot
	plot.PrimaryPart = base
	sign(base, "Empty Plot", 12, nil, 26, 110)

	-- Low fence on three sides. The front stays open so players can walk in.
	for _, side in { -1, 1 } do
		part({
			Name = "Fence",
			Size = Vector3.new(1, 3, base.Size.Z),
			Position = base.Position + Vector3.new(side * (base.Size.X / 2 - 0.5), 2, 0),
			Color = Color3.fromRGB(150, 105, 65),
			Material = Enum.Material.Wood,
		}).Parent = plot
	end
	part({
		Name = "Fence",
		Size = Vector3.new(base.Size.X, 3, 1),
		Position = base.Position + Vector3.new(0, 2, -(base.Size.Z / 2 - 0.5)),
		Color = Color3.fromRGB(150, 105, 65),
		Material = Enum.Material.Wood,
	}).Parent = plot

	local pad = part({
		Name = "CollectPad",
		Size = Vector3.new(10, 0.4, 10),
		Position = base.Position + Vector3.new(0, 0.7, 27),
		Color = Color3.fromRGB(80, 220, 100),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	pad.Parent = plot
	sign(pad, "Collect $0", 4, Color3.fromRGB(150, 255, 150), 12, 60)

	plot.Parent = parent
end

local function rock(parent: Instance, position: Vector3, size: number, color: Color3)
	part({
		Name = "Rock",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * size,
		Position = position + Vector3.new(0, size * 0.2, 0),
		Color = color,
		Material = Enum.Material.Slate,
	}).Parent = parent
end

local function tree(parent: Instance, position: Vector3, height: number, trunkColor: Color3, leafColor: Color3)
	part({
		Name = "Trunk",
		Size = Vector3.new(2.4, height, 2.4),
		Position = position + Vector3.new(0, height / 2, 0),
		Color = trunkColor,
		Material = Enum.Material.Wood,
	}).Parent = parent
	local crown = height * 0.9
	part({
		Name = "Leaves",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * crown,
		Position = position + Vector3.new(0, height + crown * 0.3, 0),
		Color = leafColor,
		Material = Enum.Material.Grass,
		CanCollide = false,
	}).Parent = parent
end

local function glowPart(props: { [string]: any }, lightRange: number): Part
	props.Material = Enum.Material.Neon
	local p = part(props)
	local light = Instance.new("PointLight")
	light.Color = p.Color
	light.Range = lightRange
	light.Brightness = 1.5
	light.Parent = p
	return p
end

-- Scatters scenery over a zone. Seeded, so the map is the same on every server.
local function decorate(zoneId: string, order: number, ground: BasePart, parent: Instance)
	local rng = Random.new(order * 7919)
	local folder = Instance.new("Folder")
	folder.Name = zoneId .. "Scenery"
	folder.Parent = parent
	local top = ground.Position.Y + ground.Size.Y / 2

	local function spot(): Vector3
		local x = rng:NextNumber(-ground.Size.X / 2 + 6, ground.Size.X / 2 - 6)
		local z = rng:NextNumber(-ground.Size.Z / 2 + 6, ground.Size.Z / 2 - 6)
		return Vector3.new(ground.Position.X + x, top, ground.Position.Z + z)
	end

	if zoneId == "Meadow" then
		for _ = 1, 12 do
			tree(folder, spot(), rng:NextNumber(7, 10), Color3.fromRGB(120, 80, 50), Color3.fromRGB(70, 170, 70))
		end
		local petals = { Color3.fromRGB(255, 120, 160), Color3.fromRGB(255, 220, 80), Color3.fromRGB(250, 250, 255) }
		for _ = 1, 40 do
			local at = spot()
			part({
				Name = "Flower",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 1.2,
				Position = at + Vector3.new(0, 1, 0),
				Color = petals[rng:NextInteger(1, #petals)],
				CanCollide = false,
				CanQuery = false,
			}).Parent = folder
		end
	elseif zoneId == "Glowwood" then
		for _ = 1, 16 do
			tree(folder, spot(), rng:NextNumber(14, 20), Color3.fromRGB(50, 40, 45), Color3.fromRGB(20, 90, 80))
		end
		for _ = 1, 24 do
			local at = spot()
			part({
				Name = "MushroomStem",
				Size = Vector3.new(0.8, 2, 0.8),
				Position = at + Vector3.new(0, 1, 0),
				Color = Color3.fromRGB(230, 230, 210),
				CanCollide = false,
				CanQuery = false,
			}).Parent = folder
			glowPart({
				Name = "MushroomCap",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 2.6,
				Position = at + Vector3.new(0, 2.6, 0),
				Color = if rng:NextNumber() < 0.5 then Color3.fromRGB(80, 255, 220) else Color3.fromRGB(190, 110, 255),
				CanCollide = false,
				CanQuery = false,
			}, 12).Parent = folder
		end
	elseif zoneId == "Crystal" then
		local tints = { Color3.fromRGB(150, 220, 255), Color3.fromRGB(190, 130, 255), Color3.fromRGB(255, 150, 240) }
		for _ = 1, 26 do
			local at = spot()
			local height = rng:NextNumber(5, 14)
			local crystal = glowPart({
				Name = "Crystal",
				Size = Vector3.new(2.2, height, 2.2),
				Color = tints[rng:NextInteger(1, #tints)],
				Transparency = 0.15,
			}, 14)
			crystal.CFrame = CFrame.new(at + Vector3.new(0, height * 0.4, 0))
				* CFrame.Angles(math.rad(rng:NextNumber(-18, 18)), math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-18, 18)))
			crystal.Parent = folder
		end
		for _ = 1, 14 do
			rock(folder, spot(), rng:NextNumber(4, 9), Color3.fromRGB(90, 100, 130))
		end
	elseif zoneId == "Volcano" then
		for _ = 1, 22 do
			rock(folder, spot(), rng:NextNumber(4, 12), Color3.fromRGB(45, 35, 35))
		end
		for _ = 1, 10 do
			local at = spot()
			local width = rng:NextNumber(10, 20)
			-- A cylinder's round faces point along X, so tip it to lie flat.
			local lava = glowPart({
				Name = "Lava",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.3, width, width),
				Color = Color3.fromRGB(255, 110, 20),
				CanCollide = false,
				CanQuery = false,
			}, 18)
			lava.CFrame = CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
			lava.Parent = folder
		end
	end
end

local ZONE_MATERIALS: { [string]: Enum.Material } = {
	Meadow = Enum.Material.Grass,
	Glowwood = Enum.Material.LeafyGrass,
	Crystal = Enum.Material.Slate,
	Volcano = Enum.Material.Basalt,
}

local function setLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 150)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.28
		atmosphere.Color = Color3.fromRGB(200, 225, 255)
		atmosphere.Decay = Color3.fromRGB(110, 140, 200)
		atmosphere.Haze = 1
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChild("GameColor") then
		local color = Instance.new("ColorCorrectionEffect")
		color.Name = "GameColor"
		color.Saturation = 0.2
		color.Contrast = 0.05
		color.Parent = Lighting
	end
end

function WorldBuilder.Build(): Instance
	local existing = Workspace:FindFirstChild("Map")
	if existing then
		return existing
	end

	local map = Instance.new("Folder")
	map.Name = "Map"

	local hub = part({
		Name = "Hub",
		Size = Vector3.new(120, 1, 120),
		Position = Vector3.new(0, 0.5, 0),
		Color = Color3.fromRGB(200, 200, 210),
		Material = Enum.Material.Pavement,
	})
	hub.Parent = map

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Anchored = true
	spawnLocation.Size = Vector3.new(12, 1, 12)
	spawnLocation.Position = Vector3.new(0, 1.5, 0)
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Parent = map

	-- Path from hub to the plot row.
	part({
		Name = "PlotPath",
		Size = Vector3.new(20, 1, 80),
		Position = Vector3.new(0, 0.5, -90),
		Color = Color3.fromRGB(180, 170, 150),
		Material = Enum.Material.Pavement,
	}).Parent = map

	part({
		Name = "PlotRow",
		Size = Vector3.new(GameConfig.PlotCount * 70 + 20, 0.9, 90),
		Position = Vector3.new(0, 0.45, -140),
		Color = Color3.fromRGB(110, 170, 90),
		Material = Enum.Material.Grass,
	}).Parent = map

	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	plots.Parent = map
	for i = 1, GameConfig.PlotCount do
		buildPlot(i, plots)
	end

	local zones = Instance.new("Folder")
	zones.Name = "Zones"
	zones.Parent = map
	local z = 60
	for _, zone in Zones.List do
		local depth = 180
		local ground = part({
			Name = zone.Id,
			Size = Vector3.new(240, 1, depth),
			Position = Vector3.new(0, 0.5, z + depth / 2),
			Color = zone.GroundColor,
			Material = ZONE_MATERIALS[zone.Id] or Enum.Material.Grass,
		})
		ground.Parent = zones
		decorate(zone.Id, zone.Order, ground, map)
		local label = if zone.UnlockCost > 0 then `{zone.Name} (unlock in Shop)` else zone.Name
		local marker = part({
			Name = zone.Id .. "Sign",
			Size = Vector3.new(1, 1, 1),
			Position = Vector3.new(0, 2, z + 4),
			Transparency = 1,
			CanCollide = false,
		})
		marker.Parent = map
		sign(marker, label, 10, nil, 40, 260)
		z += depth
	end

	setLighting()
	map.Parent = Workspace
	return map
end

return WorldBuilder
