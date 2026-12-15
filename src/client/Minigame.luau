--!strict
-- The throw timing bar. A marker slides back and forth; tap to stop it.
-- Green zone = good throw, gold zone = perfect throw, anywhere else = weak throw.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Minigame = {}

local active = false
local gui: ScreenGui? = nil

local function getGui(): ScreenGui
	if gui then
		return gui
	end
	local created = Instance.new("ScreenGui")
	created.Name = "ThrowMinigame"
	created.ResetOnSpawn = false
	created.DisplayOrder = 5
	created.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = created
	return created
end

function Minigame.IsActive(): boolean
	return active
end

-- rarityOrder: 1 (Common) to 7 (Limited). Harder creatures get a faster marker and smaller zones.
-- onDone(quality): 0 = miss, 1 = good, 2 = perfect. Not called if the player lets it time out.
function Minigame.Play(rarityOrder: number, title: string, onDone: (number) -> ())
	if active then
		return
	end
	active = true
	local screen = getGui()

	local sweepSeconds = math.max(0.45, 1.25 - rarityOrder * 0.11)
	local greenWidth = math.clamp(0.4 - rarityOrder * 0.04, 0.14, 0.4)
	local goldWidth = greenWidth * 0.3
	local greenStart = Random.new():NextNumber(0.1, 0.9 - greenWidth)
	local goldStart = greenStart + (greenWidth - goldWidth) / 2

	-- Full-screen button so a tap anywhere stops the marker.
	local catcher = Instance.new("TextButton")
	catcher.Name = "TapCatcher"
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.BackgroundTransparency = 1
	catcher.Text = ""
	catcher.Parent = screen

	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(0.5, 0, 0, 34)
	holder.Position = UDim2.new(0.25, 0, 1, -150)
	holder.BackgroundColor3 = Color3.fromRGB(30, 32, 45)
	holder.BorderSizePixel = 0
	holder.Parent = catcher
	local holderCorner = Instance.new("UICorner")
	holderCorner.CornerRadius = UDim.new(0, 10)
	holderCorner.Parent = holder
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = holder

	local function zone(start: number, width: number, color: Color3)
		local z = Instance.new("Frame")
		z.Size = UDim2.fromScale(width, 1)
		z.Position = UDim2.fromScale(start, 0)
		z.BackgroundColor3 = color
		z.BorderSizePixel = 0
		z.Parent = holder
	end
	zone(greenStart, greenWidth, Color3.fromRGB(70, 200, 110))
	zone(goldStart, goldWidth, Color3.fromRGB(255, 200, 60))

	local marker = Instance.new("Frame")
	marker.Size = UDim2.new(0, 6, 1.5, 0)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0, 0.5)
	marker.BackgroundColor3 = Color3.new(1, 1, 1)
	marker.BorderSizePixel = 0
	marker.ZIndex = 3
	marker.Parent = holder

	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, 0, 0, 26)
	hint.Position = UDim2.new(0, 0, 0, -32)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.FredokaOne
	hint.TextScaled = true
	hint.TextColor3 = Color3.new(1, 1, 1)
	hint.TextStrokeTransparency = 0
	hint.Text = `{title}: tap to throw!`
	hint.Parent = holder

	local started = os.clock()
	local position = 0
	local connection: RBXScriptConnection? = nil

	local function finish(quality: number?)
		if not active then
			return
		end
		active = false
		if connection then
			connection:Disconnect()
		end
		catcher:Destroy()
		if quality then
			onDone(quality)
		end
	end

	connection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - started
		if elapsed > 5 then
			finish(nil)
			return
		end
		-- Ping-pong between 0 and 1.
		local t = (elapsed / sweepSeconds) % 2
		position = if t <= 1 then t else 2 - t
		marker.Position = UDim2.fromScale(position, 0.5)
	end)

	catcher.Activated:Connect(function()
		local quality = 0
		if position >= goldStart and position <= goldStart + goldWidth then
			quality = 2
		elseif position >= greenStart and position <= greenStart + greenWidth then
			quality = 1
		end
		finish(quality)
	end)
end

return Minigame
