-- RPG conversations: a portrait of the actual NPC, eased entrance, skippable
-- typewriter text and explicit menu choices. Closes on death or walking away.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIKit = require(script.Parent.UIKit)
local C = UIKit.Colors
local Dialogue = {}
local screen, activeNpc, heartbeat, tween
local generation = 0
function Dialogue.close()
	generation += 1
	if heartbeat then heartbeat:Disconnect(); heartbeat = nil end
	if tween then tween:Cancel(); tween = nil end
	if screen then screen:Destroy(); screen = nil end
	activeNpc = nil
end
function Dialogue.isOpen() return screen ~= nil end
function Dialogue.open(npc, info, onChoose)
	Dialogue.close()
	if typeof(npc) ~= "Instance" or not npc:IsA("Model") or not npc.Parent then return end
	activeNpc = npc
	local token = generation
	screen = UIKit.new("ScreenGui", { Name = "NpcDialogue", ResetOnSpawn = false, DisplayOrder = 40, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	-- A short-lived dialogue must not register permanent camera listeners.
	local scale = UIKit.new("UIScale", { Parent = screen, Scale = UIKit.screenScale() })
	local panel = UIKit.panel({ Parent = screen, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 40), Size = UDim2.fromOffset(660, 242) })
	local viewport = UIKit.new("ViewportFrame", { Parent = panel, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(164, 180), BackgroundColor3 = C.wood, BackgroundTransparency = 0.15, Ambient = Color3.fromRGB(200, 200, 200), LightColor = Color3.fromRGB(255, 237, 207), LightDirection = Vector3.new(-1, -1, -2) }, { UIKit.corner(8) })
	local world = Instance.new("WorldModel", viewport)
	local camera = Instance.new("Camera", viewport)
	viewport.CurrentCamera = camera
	local archivable = npc.Archivable
	npc.Archivable = true
	local ok, clone = pcall(function() return npc:Clone() end)
	npc.Archivable = archivable
	if ok and clone then
		for _, child in clone:GetDescendants() do
			if child:IsA("LuaSourceContainer") or child:IsA("ProximityPrompt") or child:IsA("BillboardGui") or child:IsA("Sound") or child:IsA("ParticleEmitter") then child:Destroy()
			elseif child:IsA("BasePart") then child.Anchored, child.CanCollide = true, false end
		end
		clone.Parent = world
		clone:PivotTo(CFrame.new())
		local head = clone:FindFirstChild("Head")
		local focus = if head then head.Position - Vector3.new(0, 0.6, 0) else clone:GetPivot().Position
		camera.FieldOfView = 38
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, 0.15, -6.5), focus)
	end
	UIKit.label({ Parent = panel, Position = UDim2.fromOffset(192, 12), Size = UDim2.new(1, -238, 0, 30), Text = info.name, TextScaled = false, TextSize = 25, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left })
	local speech = UIKit.new("TextButton", { Parent = panel, Position = UDim2.fromOffset(192, 48), Size = UDim2.new(1, -210, 0, 108), BackgroundTransparency = 1, Text = info.line, TextColor3 = C.text, TextStrokeColor3 = C.edge, TextStrokeTransparency = 0.4, Font = Enum.Font.GothamMedium, TextSize = 19, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, AutoButtonColor = false, MaxVisibleGraphemes = 0 })
	UIKit.label({ Parent = panel, Position = UDim2.fromOffset(192, 158), Size = UDim2.new(1, -210, 0, 18), Text = "Tap the dialogue to show the full line", TextScaled = false, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left })
	local revision = 0
	local function say(line)
		revision += 1
		local turn = revision
		speech.Text, speech.MaxVisibleGraphemes = line, 0
		task.spawn(function()
			local length = utf8.len(line) or #line
			for n = 1, length do
				if generation ~= token or revision ~= turn or speech.MaxVisibleGraphemes == -1 then return end
				speech.MaxVisibleGraphemes = n
				task.wait(0.022)
			end
		end)
	end
	speech.Activated:Connect(function() speech.MaxVisibleGraphemes = -1 end)
	UIKit.closeButton({ Parent = panel, Position = UDim2.new(1, -38, 0, 8), Size = UDim2.fromOffset(28, 26) }, Dialogue.close)
	local options = UIKit.new("Frame", { Parent = panel, Position = UDim2.fromOffset(12, 198), Size = UDim2.new(1, -24, 0, 32), BackgroundTransparency = 1 }, {
		UIKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local function option(label, order, callback)
		UIKit.button({ Parent = options, LayoutOrder = order, Size = UDim2.new(1 / 3, -6, 1, 0), Text = label, TextSize = 17, TextScaled = false }, callback)
	end
	if info.panel then
		option(if info.panel == "quests" then "Show quests" else "Let's trade", 1, function()
			Dialogue.close()
			onChoose(info.panel, info.target)
		end)
	end
	option(if info.panel == "quests" then "Any advice?" else "Tell me more", 2, function()
		say(if info.panel == "quests" then "Follow the Tribe Path to learn the islands. Quests and Rewards are also in your menu buttons, wherever your travels take you."
			elseif info.panel == "wanderer" then "I buy, sell and swap supplies. My stock refreshes regularly, and some goods only arrive by day or by night."
			elseif info.panel then "Bring every material listed in the trade menu. You must stay near me to complete a trade."
			else "My work is not ready yet. There are other traders across the islands who can help you on your journey.")
	end)
	option("Goodbye", 3, Dialogue.close)
	tween = TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 1, -124) })
	tween:Play()
	say(info.line)
	heartbeat = RunService.Heartbeat:Connect(function()
		local cameraNow = workspace.CurrentCamera
		if cameraNow then scale.Scale = math.min(UIKit.screenScale(), cameraNow.ViewportSize.X / 680, cameraNow.ViewportSize.Y / 440) end
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not activeNpc or not activeNpc:IsDescendantOf(workspace) or not root or not hum or hum.Health <= 0 or (root.Position - activeNpc:GetPivot().Position).Magnitude > 22 then Dialogue.close() end
	end)
end
return Dialogue
