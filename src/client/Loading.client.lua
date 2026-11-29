-- The loading screen and the start screen.
--
-- Loading: a sand-coloured screen with a big rounded card of the Tidebound key art.
-- A flat green bar at the bottom of the card counts the world build ("Loading..
-- (3/14)", workspace "LoadingStep" set by WorldBuilder) with a little turning sun.
--
-- Start: the card fades away to the world. The camera circles the spawn island with
-- the logo in the middle, and under it a big green Play button, a purple Shop button
-- and a small orange Settings button. Nobody spawns until they press Play (the
-- server waits for Remotes.Play, see Main.server.lua).
--
-- After Play: the sand screen comes back with the logo bouncing in and "The islands
-- await..", then a circle opens from the middle onto your character.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
if player.Character then
	return -- a Studio restart of the script with a character already in: skip it all
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local LOGO = Config.TitleLogo or ""
local ART = Config.LoadingArt or ""
local STEPS = 14 -- how many stage() calls WorldBuilder makes
local SAND = Color3.fromRGB(196, 176, 130) -- the HUD's panel tan
local GREEN = Color3.fromRGB(88, 186, 74)
local PURPLE = Color3.fromRGB(122, 64, 190)
local ORANGE = Color3.fromRGB(236, 140, 60)
local EDGE = Color3.fromRGB(46, 34, 20)
local BOLD = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local HEAVY = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)

local function new(class: string, props: { [string]: any }, children: { Instance }?): any
	local o = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(o :: any)[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = o
	end
	o.Parent = props.Parent
	return o
end

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- White bold text with the game's dark outline.
local function text(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.FontFace = props.FontFace or BOLD
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0.2
	props.TextStrokeColor3 = props.TextStrokeColor3 or EDGE
	return new("TextLabel", props)
end

-- The logo: the uploaded image, or a text stand-in.
local function makeLogo(parent: Instance, widthScale: number): GuiObject
	if LOGO ~= "" then
		return new("ImageLabel", { Parent = parent, Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = LOGO, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(widthScale, 1) }, {
			new("UIAspectRatioConstraint", { AspectRatio = 1024 / 293, DominantAxis = Enum.DominantAxis.Width }),
			new("UISizeConstraint", { MaxSize = Vector2.new(900, 258) }),
		})
	end
	local label = text({ Parent = parent, Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(widthScale, 0.16), Text = "TIDEBOUND", TextScaled = true, FontFace = HEAVY, TextStrokeTransparency = 1 })
	new("UIGradient", { Parent = label, Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(230, 200, 255), Color3.fromRGB(90, 40, 170)) })
	new("UIStroke", { Parent = label, Thickness = 4, Color = Color3.fromRGB(26, 10, 46) })
	return label
end

local function fadeAll(root: Instance, t: number)
	for _, d in root:GetDescendants() do
		if d:IsA("ImageLabel") then
			tween(d, t, { ImageTransparency = 1 })
		end
		if d:IsA("GuiObject") and d.BackgroundTransparency < 1 then
			tween(d, t, { BackgroundTransparency = 1 })
		end
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			tween(d, t, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
		if d:IsA("UIStroke") then
			tween(d, t, { Transparency = 1 })
		end
	end
end

-------------------------------------------------------------------------------
-- Loading screen

local gui = new("ScreenGui", { Name = "Loading", IgnoreGuiInset = true, DisplayOrder = 100, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local sand = new("Frame", { Parent = gui, Name = "Sand", Size = UDim2.fromScale(1, 1), BackgroundColor3 = SAND, BorderSizePixel = 0 })

-- The card: the key art with rounded corners.
local card = new("ImageLabel", { Parent = sand, Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.88, 0.84), BackgroundColor3 = Color3.fromRGB(30, 40, 60), BorderSizePixel = 0, Image = ART, ScaleType = Enum.ScaleType.Crop }, {
	new("UICorner", { CornerRadius = UDim.new(0, 26) }),
})
local cardScale = new("UIScale", { Parent = card, Scale = 1 })
-- Darken the bottom of the art so the bar reads.
new("Frame", { Parent = card, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, BackgroundTransparency = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 26) }),
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.65, 1), NumberSequenceKeypoint.new(1, 0.45) }) }),
})

-- The bar.
local bar = new("Frame", { Parent = card, Name = "Bar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.new(0.44, 0, 0, 22), BackgroundColor3 = Color3.fromRGB(40, 52, 34), BackgroundTransparency = 0.35, BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 4) }),
})
local fill = new("Frame", { Parent = bar, Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 4) }),
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 225, 200)) }),
})
local barText = text({ Parent = bar, Size = UDim2.fromScale(1, 1), TextSize = 13, Text = "Loading.. (0/" .. STEPS .. ")", ZIndex = 2 })
-- The little turning sun just right of the bar.
local sun = new("Frame", { Parent = bar, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 10, 0.5, 0), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1 })
for i = 0, 7 do
	new("Frame", { Parent = sun, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 22), Rotation = i * 22.5, BackgroundColor3 = Color3.fromRGB(255, 196, 40), BorderSizePixel = 0 })
end
new("Frame", { Parent = sun, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(13, 13), BackgroundColor3 = Color3.fromRGB(255, 226, 90), BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	new("UIStroke", { Thickness = 1.5, Color = Color3.fromRGB(220, 140, 20) }),
})

gui.Parent = player:WaitForChild("PlayerGui")

-- Hide the top bar and every other screen while this is up.
local hidden: { [ScreenGui]: boolean } = {}
local hideConn = RunService.Heartbeat:Connect(function()
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled and not hidden[g] then
			hidden[g] = true
			g.Enabled = false
		end
	end
end)
local function restoreOthers()
	hideConn:Disconnect()
	for g in hidden do
		if g.Parent then
			g.Enabled = true
		end
	end
	pcall(StarterGui.SetCore, StarterGui, "TopbarEnabled", true)
end
task.spawn(function()
	for _ = 1, 20 do
		if pcall(StarterGui.SetCore, StarterGui, "TopbarEnabled", false) then
			break
		end
		task.wait(0.25)
	end
end)

task.spawn(function()
	pcall(ContentProvider.PreloadAsync, ContentProvider, { card })
end)

-- Pop the card in.
cardScale.Scale = 0.92
card.ImageTransparency = 1
tween(cardScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
tween(card, 0.5, { ImageTransparency = 0 })

-- Count the build steps as they come in.
local seen: { [string]: boolean } = {}
local steps = 0
local function noteStep()
	local s = workspace:GetAttribute("LoadingStep")
	if type(s) == "string" and not seen[s] then
		seen[s] = true
		steps += 1
	end
end
noteStep()
workspace:GetAttributeChangedSignal("LoadingStep"):Connect(noteStep)

local start = os.clock()
local shown = 0
local loadConn = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - start
	local ready = workspace:GetAttribute("SpawnReady") == true
	local target = if ready then 1 else math.clamp(steps / STEPS, 0.04, 0.95)
	shown += (target - shown) * math.min(1, dt * (if ready then 2.5 else 4))
	fill.Size = UDim2.fromScale(shown, 1)
	local n = if ready then math.max(steps, math.floor(shown * STEPS + 0.5)) else steps
	barText.Text = "Loading" .. string.rep(".", 2 + math.floor(t * 2) % 2) .. " (" .. math.min(n, STEPS) .. "/" .. STEPS .. ")"
	sun.Rotation = t * 90
end)

while not workspace:GetAttribute("SpawnReady") do
	workspace:GetAttributeChangedSignal("SpawnReady"):Wait()
end
if not game:IsLoaded() then
	game.Loaded:Wait()
end
task.wait(math.max(0, 2 - (os.clock() - start)))
local waited = 0
while shown < 0.995 and waited < 2 do
	waited += task.wait()
end
task.wait(0.35)

-------------------------------------------------------------------------------
-- Start screen

local camera = workspace.CurrentCamera
local spawnPart = workspace:WaitForChild("TideboundSpawn", 20) :: BasePart?
local centre = if spawnPart then spawnPart.Position else Vector3.new(0, 10, 0)
local ORBIT_R, ORBIT_H, ORBIT_SPEED = 170, 55, 0.025
local orbitStart = os.clock()
local function orbitCFrame(): CFrame
	local a = (os.clock() - orbitStart) * ORBIT_SPEED + 0.6
	local eye = centre + Vector3.new(math.cos(a) * ORBIT_R, ORBIT_H + 5 * math.sin(a * 2.3), math.sin(a) * ORBIT_R)
	return CFrame.lookAt(eye, centre + Vector3.new(0, 18, 0))
end
camera.CameraType = Enum.CameraType.Scriptable
camera.CFrame = orbitCFrame()
RunService:BindToRenderStep("TitleCamera", Enum.RenderPriority.Camera.Value + 1, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = orbitCFrame()
end)

local title = new("Frame", { Parent = gui, Name = "StartLayer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 0 })
local titleLogo = makeLogo(title, 0.46)
titleLogo.Position = UDim2.fromScale(0.5, 0.36)

local function button(label: string, colour: Color3, w: number, h: number, size: number): (TextButton, UIScale)
	local b = new("TextButton", { Parent = title, Name = label, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(w, 0, 0, h), BackgroundColor3 = colour, AutoButtonColor = false, Text = label, FontFace = BOLD, TextSize = size, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.2, TextStrokeColor3 = EDGE, BorderSizePixel = 0 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 6) }),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(215, 215, 215)) }),
		new("UISizeConstraint", { MinSize = Vector2.new(w * 900, 0) }),
	})
	local scale = new("UIScale", { Parent = b, Scale = 1 })
	b.MouseEnter:Connect(function()
		tween(scale, 0.12, { Scale = 1.05 })
	end)
	b.MouseLeave:Connect(function()
		tween(scale, 0.12, { Scale = 1 })
	end)
	return b, scale
end
local play, playScale = button("Play", GREEN, 0.22, 44, 30)
play.Position = UDim2.fromScale(0.5, 0.68)
local shop = button("Shop", PURPLE, 0.17, 28, 18)
shop.Position = UDim2.new(0.5, 0, 0.68, 50)
local settings = button("Settings", ORANGE, 0.1, 20, 13)
settings.Position = UDim2.new(0.5, 0, 0.68, 84)

-- Fade the loading card away to the world.
loadConn:Disconnect()
fadeAll(sand, 0.7)
tween(sand, 0.7, { BackgroundTransparency = 1 })
tween(cardScale, 0.7, { Scale = 1.06 })
task.delay(0.75, function()
	sand.Visible = false
end)
-- Logo and buttons pop in.
local logoScale = new("UIScale", { Parent = titleLogo, Scale = 0 })
task.delay(0.3, function()
	tween(logoScale, 0.7, { Scale = 1 }, Enum.EasingStyle.Back)
end)
for i, b in { play, shop, settings } do
	local s = b:FindFirstChildOfClass("UIScale") :: UIScale
	s.Scale = 0
	task.delay(0.6 + i * 0.1, function()
		tween(s, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
end

local titleStart = os.clock()
local titleConn = RunService.RenderStepped:Connect(function()
	local t = os.clock() - titleStart
	titleLogo.Position = UDim2.new(0.5, 0, 0.36, 4 * math.sin(t * 1.2))
	titleLogo.Rotation = 1.2 * math.sin(t * 0.8)
end)

-- Shop and Settings open the HUD's own panels over the start screen.
local UI = require(script.Parent.UI)
local busy = false
local function showPanel(name: string)
	local hud = UI.root
	if busy or not hud then
		return
	end
	local panel = hud:FindFirstChild(name) :: GuiObject?
	if not panel then
		return
	end
	busy = true
	local shownBefore: { GuiObject } = {}
	for _, c in hud:GetChildren() do
		if c:IsA("GuiObject") and c.Visible and c ~= panel then
			table.insert(shownBefore, c)
			c.Visible = false
		end
	end
	hud.Enabled = true
	title.Visible = false
	UI.openPanel(name)
	-- Keep the rest of the HUD hidden while it's open (some of it redraws itself).
	local keepHidden = RunService.Heartbeat:Connect(function()
		for _, c in hud:GetChildren() do
			if c:IsA("GuiObject") and c ~= panel and c.Visible then
				if not table.find(shownBefore, c) then
					table.insert(shownBefore, c)
				end
				c.Visible = false
			end
		end
	end)
	while panel.Visible and panel.Parent do
		panel:GetPropertyChangedSignal("Visible"):Wait()
	end
	keepHidden:Disconnect()
	hud.Enabled = false
	for _, c in shownBefore do
		c.Visible = true
	end
	title.Visible = true
	busy = false
end
shop.Activated:Connect(function()
	task.spawn(showPanel, "store")
end)
settings.Activated:Connect(function()
	task.spawn(showPanel, "settings")
end)

-- Press Play.
local pressed = false
play.Activated:Connect(function()
	if pressed or busy then
		return
	end
	pressed = true
	tween(playScale, 0.08, { Scale = 0.92 }).Completed:Wait()
	tween(playScale, 0.15, { Scale = 1 })
	Remotes.Play:FireServer()
end)
while not pressed do
	play.Activated:Wait()
	task.wait()
end

-------------------------------------------------------------------------------
-- "The islands await.." then the circle opens onto your character.

local curtain = new("Frame", { Parent = gui, Name = "Curtain", Size = UDim2.fromScale(1, 1), BackgroundColor3 = SAND, BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 5 })
tween(curtain, 0.35, { BackgroundTransparency = 0 }).Completed:Wait()
title.Visible = false
titleConn:Disconnect()
local bigLogo = makeLogo(gui, 0.5)
bigLogo.ZIndex = 8
bigLogo.Position = UDim2.fromScale(0.5, 0.44)
local bigScale = new("UIScale", { Parent = bigLogo, Scale = 0.2 })
bigLogo.Rotation = -8
tween(bigScale, 0.7, { Scale = 1 }, Enum.EasingStyle.Back)
tween(bigLogo, 0.9, { Rotation = 0 }, Enum.EasingStyle.Elastic)
local await = text({ Parent = gui, ZIndex = 8, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.new(0.6, 0, 0, 26), TextSize = 20, Text = "" })
task.spawn(function()
	local line = "The islands await.."
	for i = 1, #line do
		await.Text = string.sub(line, 1, i)
		task.wait(0.04)
	end
end)

local shownAt = os.clock()
local character = player.Character or player.CharacterAdded:Wait()
local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
task.wait(math.max(0.4, 1.8 - (os.clock() - shownAt)))

-- Hand the camera back behind the character, then open the circle.
RunService:UnbindFromRenderStep("TitleCamera")
camera.CameraType = Enum.CameraType.Custom
local hum = character:FindFirstChildOfClass("Humanoid")
if hum then
	camera.CameraSubject = hum
end
if root then
	camera.CFrame = CFrame.lookAt((root.CFrame * CFrame.new(0, 5, 12)).Position, root.Position + Vector3.new(0, 2, 0))
end
restoreOthers()
task.wait(0.15)

-- The iris: a clear circle with a huge sand-coloured outline, growing from nothing.
local vp = camera.ViewportSize
local diag = math.sqrt(vp.X ^ 2 + vp.Y ^ 2)
local iris = new("Frame", { Parent = gui, Name = "Iris", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 7 }, {
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	new("UIStroke", { Thickness = diag, Color = SAND, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
})
curtain:Destroy()
if bigLogo:IsA("ImageLabel") then
	tween(bigLogo, 0.5, { ImageTransparency = 1 })
end
tween(await, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
tween(iris, 1.1, { Size = UDim2.fromOffset(diag * 1.05, diag * 1.05) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
gui:Destroy()
