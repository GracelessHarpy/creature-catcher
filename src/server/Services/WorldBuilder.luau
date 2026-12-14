--!strict
-- Builds a simple playable map from code if the place doesn't have one yet.
-- If you build your own map in Studio, name it "Map" and include:
--   Map/Plots/Plot1..PlotN  (each a Model with a "Base" part)
--   Map/Zones/<ZoneId>      (one big flat part per zone, e.g. Map/Zones/Meadow)
-- and this builder will leave it alone.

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

local function sign(parent: BasePart, text: string, height: number, color: Color3?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(300, 60)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = 400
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
	sign(base, "Empty Plot", 14)

	local pad = part({
		Name = "CollectPad",
		Size = Vector3.new(10, 0.4, 10),
		Position = base.Position + Vector3.new(0, 0.7, 27),
		Color = Color3.fromRGB(80, 220, 100),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	pad.Parent = plot
	sign(pad, "Collect $0", 5, Color3.fromRGB(150, 255, 150))

	plot.Parent = parent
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
			Material = Enum.Material.Grass,
		})
		ground.Parent = zones
		local label = if zone.UnlockCost > 0 then `{zone.Name} (unlock in Shop)` else zone.Name
		local marker = part({
			Name = zone.Id .. "Sign",
			Size = Vector3.new(1, 1, 1),
			Position = Vector3.new(0, 2, z + 4),
			Transparency = 1,
			CanCollide = false,
		})
		marker.Parent = map
		sign(marker, label, 10)
		z += depth
	end

	map.Parent = Workspace
	return map
end

return WorldBuilder
