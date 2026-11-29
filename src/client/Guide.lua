-- First-time help. A new player (Tribe Path step 1, nothing done yet) gets a welcome
-- card, and for the first five steps of the Tribe Path the thing to do next is
-- pointed out in the world or on the HUD:
--   1 Gather wood       the nearest tree glows, with a bouncing arrow over it
--   2 Gather rocks      the nearest boulder, the same way
--   3 Your first tool   the Inventory button pulses ("craft it here")
--   4 Light a fire      the Inventory button again
--   5 Hunt              the nearest boar
-- After that you're on your own (the Tribe Path card still shows each step).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NodeDefs = require(Shared.Nodes)
local UIKit = require(script.Parent.UIKit)

local Guide = {}
local player = Players.LocalPlayer
local C = UIKit.Colors
local GUIDED = 5

local step: number? = nil
local progress = 0
local hud: ScreenGui? = nil

-- World pointer: a highlight and a bouncing arrow over the target.
local highlight = Instance.new("Highlight")
highlight.FillColor = Color3.fromRGB(255, 230, 120)
highlight.FillTransparency = 0.75
highlight.OutlineColor = Color3.fromRGB(255, 240, 160)
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
local arrow = Instance.new("BillboardGui")
arrow.Name = "GuideArrow"
arrow.AlwaysOnTop = true
arrow.Size = UDim2.fromOffset(140, 70)
arrow.LightInfluence = 0
arrow.MaxDistance = 400
arrow.ResetOnSpawn = false -- lives in PlayerGui, so it must survive a respawn
local arrowText = UIKit.label({ Parent = arrow, Size = UDim2.new(1, 0, 0, 24), Text = "", TextScaled = false, TextSize = 18, TextColor3 = Color3.fromRGB(255, 236, 140) })
local arrowHead = UIKit.label({ Parent = arrow, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 44), Text = "▼", TextScaled = false, TextSize = 40, TextColor3 = Color3.fromRGB(255, 220, 90) })

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function nearest(folderName: string, ok: (Model) -> boolean): Model?
	local r = root()
	local folder = workspace:FindFirstChild(folderName)
	if not r or not folder then
		return nil
	end
	local best, bestD = nil, 250
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and ok(m) then
			local d = (m:GetPivot().Position - r.Position).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

local function isTree(m: Model): boolean
	local def = NodeDefs[m:GetAttribute("NodeType")]
	return def ~= nil and def.material == "wood" and not m:GetAttribute("Depleted")
end
local function isBoulder(m: Model): boolean
	return m:GetAttribute("NodeType") == "Boulder" and not m:GetAttribute("Depleted")
end
local function isBoar(m: Model): boolean
	return m:GetAttribute("AnimalType") == "Boar"
end

local function point(target: Model?, words: string)
	highlight.Adornee = target
	highlight.Parent = if target then workspace.CurrentCamera else nil
	local part = target and (target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true))
	arrow.Adornee = part
	arrow.Parent = if part then player:FindFirstChildOfClass("PlayerGui") else nil
	if target then
		local _, size = target:GetBoundingBox()
		arrow.StudsOffsetWorldSpace = Vector3.new(0, math.min(size.Y, 30) / 2 + 3, 0)
	end
	arrowText.Text = words
end

-- HUD pointer: a glowing ring pulsing round the Inventory button.
local ring: Frame? = nil
local function pulseInventory(on: boolean)
	if not hud then
		return
	end
	if not on then
		if ring then
			ring:Destroy()
			ring = nil
		end
		return
	end
	if ring then
		return
	end
	local target = hud:FindFirstChild("MenuInventory", true) :: GuiObject?
	local host = target or hud
	local r = UIKit.new("Frame", { Parent = host, Name = "GuideRing", AnchorPoint = Vector2.new(0.5, 0.5), Position = if target then UDim2.fromScale(0.5, 0.5) else UDim2.fromOffset(40, 40), Size = UDim2.new(1, 14, 1, 14), BackgroundTransparency = 1, ZIndex = 30 }, {
		UIKit.new("UICorner", { CornerRadius = UDim.new(0, 10) }),
		UIKit.new("UIStroke", { Color = Color3.fromRGB(255, 220, 90), Thickness = 4 }),
	})
	if not target then
		r.Size = UDim2.fromOffset(70, 70)
	end
	UIKit.label({ Parent = r, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 8, 0.5, 0), Size = UDim2.fromOffset(170, 22), Text = "◀ Craft it here (C)", TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 16, TextColor3 = Color3.fromRGB(255, 236, 140), ZIndex = 30 })
	TweenService:Create(r.UIStroke :: UIStroke, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.7 }):Play()
	ring = r
end

local function welcome()
	if not hud then
		return
	end
	local card = UIKit.panel({ Parent = hud, Name = "Welcome", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(420, 210), ZIndex = 40 })
	local scale = UIKit.new("UIScale", { Parent = card, Scale = 0.6 })
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	UIKit.label({ Parent = card, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 30), Text = "Welcome to Tidebound, " .. player.DisplayName .. "!", TextScaled = false, TextSize = 24, ZIndex = 41 })
	UIKit.label({ Parent = card, Position = UDim2.fromOffset(20, 52), Size = UDim2.new(1, -40, 0, 96), Text = "The tide has washed you up on Clover Island with nothing but a rock. Gather, craft and build your way up, and follow the Tribe Path (top left). We'll show you the first few steps.", TextWrapped = true, TextScaled = false, TextSize = 16, ZIndex = 41 })
	local go = UIKit.new("TextButton", { Parent = card, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(170, 38), BackgroundColor3 = C.good, Text = "Let's go!", TextColor3 = Color3.new(1, 1, 1), TextSize = 22, FontFace = UIKit.FontFace, TextStrokeTransparency = 0.3, ZIndex = 42 }, {
		UIKit.new("UICorner", { CornerRadius = UDim.new(0, 8) }),
	})
	go.Activated:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0 }):Play()
		task.delay(0.16, function()
			card:Destroy()
		end)
	end)
end

function Guide.setPath(path)
	if type(path) ~= "table" then
		return
	end
	local first = step == nil
	step = path.index or 1
	progress = path.progress or 0
	if first and step == 1 and progress == 0 then
		task.delay(1.5, welcome)
	end
end

function Guide.start(parent: ScreenGui)
	hud = parent
	local lastScan = 0
	local target: Model? = nil
	RunService.Heartbeat:Connect(function()
		local s = step
		if not s or s > GUIDED then
			point(nil, "")
			pulseInventory(false)
			return
		end
		-- Bob the arrow.
		arrowHead.Position = UDim2.fromOffset(0, 22 + 6 * math.sin(os.clock() * 5))
		if os.clock() - lastScan < 0.5 then
			return
		end
		lastScan = os.clock()
		if s == 1 then
			target = nearest("Nodes", isTree)
			point(target, "Hit the tree!")
			pulseInventory(false)
		elseif s == 2 then
			target = nearest("Nodes", isBoulder)
			point(target, "Hit the boulder!")
			pulseInventory(false)
		elseif s == 3 or s == 4 then
			point(nil, "")
			pulseInventory(true)
		elseif s == 5 then
			target = nearest("Animals", isBoar)
			point(target, "Hunt the boar!")
			pulseInventory(false)
		end
	end)
end

return Guide
