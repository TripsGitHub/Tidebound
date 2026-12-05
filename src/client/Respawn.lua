-- Dying: a moment after you fall, a circle closes in on you (the same sand-coloured
-- iris as the start screen), the screen holds with a short count while the server
-- waits Config.RespawnDelay, then the circle opens again on your new character.
-- The wait stops anyone from resetting over and over to get somewhere fast.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIKit = require(script.Parent.UIKit)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local selector: Frame?

local Respawn = {}

local player = Players.LocalPlayer
local SAND = Color3.fromRGB(196, 176, 130)
local DARK = Color3.fromRGB(60, 42, 26)

local gui: ScreenGui
local iris: Frame
local stroke: UIStroke
local title: TextLabel
local count: TextLabel
local closed = false

local function diag(): number
	local vp = workspace.CurrentCamera.ViewportSize
	return math.sqrt(vp.X ^ 2 + vp.Y ^ 2)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Respawn"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	iris = Instance.new("Frame")
	iris.Name = "Iris"
	iris.AnchorPoint = Vector2.new(0.5, 0.5)
	iris.Position = UDim2.fromScale(0.5, 0.5)
	iris.BackgroundTransparency = 1
	iris.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = iris
	stroke = Instance.new("UIStroke")
	stroke.Color = SAND
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = iris
	-- The hole closes to nothing, but the stroke has to cover the whole screen:
	-- a solid backing fills in once the circle is shut.
	local function text(y: number, size: number): TextLabel
		local t = Instance.new("TextLabel")
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, y)
		t.Size = UDim2.new(0.8, 0, 0, size + 8)
		t.BackgroundTransparency = 1
		t.FontFace = UIKit.FontFace
		t.TextSize = size
		t.TextColor3 = DARK
		t.TextTransparency = 1
		t.Text = ""
		t.ZIndex = 3
		t.Parent = gui
		return t
	end
	title = text(0.45, 40)
	count = text(0.53, 22)
end

local function setHole(px: number)
	local d = diag()
	iris.Size = UDim2.fromOffset(px, px)
	stroke.Thickness = d
end

local function close()
	if closed then
		return
	end
	closed = true
	gui.Enabled = true
	local d = diag()
	setHole(d * 1.05)
	local v = Instance.new("NumberValue")
	v.Value = d * 1.05
	v.Changed:Connect(setHole)
	local tw = TweenService:Create(v, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 0 })
	tw:Play()
	tw.Completed:Wait()
	v:Destroy()
	title.Text = "You died"
	TweenService:Create(title, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	TweenService:Create(count, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
end

local function open()
	if selector then selector:Destroy(); selector = nil end
	if not closed then
		return
	end
	closed = false
	TweenService:Create(title, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
	TweenService:Create(count, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
	local d = diag()
	local v = Instance.new("NumberValue")
	v.Value = 0
	v.Changed:Connect(setHole)
	local tw = TweenService:Create(v, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = d * 1.05 })
	tw:Play()
	tw.Completed:Wait()
	v:Destroy()
	gui.Enabled = false
end

local function watch(character: Model)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	hum.Died:Connect(function()
		local diedAt = os.clock()
		task.wait(0.9)
		close()
		-- Count down to the respawn the server is waiting on.
		while closed and player.Character == character do
			local left = math.max(1, math.ceil(Config.RespawnDelay - (os.clock() - diedAt)))
			count.Text = "Washing ashore in " .. left .. "..."
			task.wait(0.2)
		end
	end)
	if closed then
		-- A new character after dying: let it settle in place, then open the circle.
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.6)
		open()
	end
end

function Respawn.start()
	build()
	Remotes.RespawnIsland.OnClientEvent:Connect(function(names)
		if selector then selector:Destroy() end
		gui.Enabled = true
		local panel = UIKit.panel({ Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(math.min(360, workspace.CurrentCamera.ViewportSize.X - 24), math.min(330, workspace.CurrentCamera.ViewportSize.Y - 40)), ZIndex = 5 })
		selector = panel
		UIKit.label({ Parent = panel, Text = "Choose your shore", Size = UDim2.new(1, 0, 0, 36), TextSize = 20, ZIndex = 6 })
		local list = UIKit.new("ScrollingFrame", { Parent = panel, Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 1, -54), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 6 }, { UIKit.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
		for i, name in names do
			UIKit.button({ Parent = list, Text = name, LayoutOrder = i, Size = UDim2.new(1, -8, 0, 34), BackgroundColor3 = UIKit.Colors.cardDark, TextSize = 16, ZIndex = 7 }, function()
				Remotes.RespawnIsland:FireServer(name)
				panel:Destroy()
				selector = nil
			end)
		end
	end)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(watch)
end

return Respawn
