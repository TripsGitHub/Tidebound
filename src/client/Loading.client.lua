-- The loading screen and the start screen.
--
-- Loading: the Tidebound key art, slowly drifting, under a dark wash. The logo drops
-- in and a light sweeps across it now and then; underneath, a "tide" bar rises with
-- a rolling wave on top while the server builds the world (workspace "LoadingStep",
-- set by WorldBuilder), with a turning compass and tips.
--
-- Start: once the world is ready, the camera circles the spawn island with the logo
-- floating at the top and a big wooden PLAY sign. Nobody spawns until they press
-- Play (the server waits for Remotes.Play, see Main.server.lua), then the camera
-- swoops down to your character and the HUD comes back.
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
local AMETHYST = Color3.fromRGB(168, 96, 236)
local CREAM = Color3.fromRGB(250, 238, 210)
local WOOD = Color3.fromRGB(96, 62, 34)
local PLANK = Color3.fromRGB(150, 104, 60)
local BRASS = Color3.fromRGB(226, 182, 92)
local TITLE_FONT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)
local BODY_FONT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local TIPS = {
	"Tip: leaving while in combat drops everything you have out.",
	"Tip: a tribe can't hurt its own members.",
	"Tip: Ember Isle's volcano erupts now and then. Stay clear of the rocks!",
	"Tip: build a bed to respawn at your camp.",
	"Tip: rafts let you reach the far islands.",
	"Tip: hungry? Berries and cooked meat keep you going.",
	"Tip: hit trees and rocks with better tools to gather faster.",
}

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

-- Text with the game's look: cream, dark outline.
local function text(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.FontFace = props.FontFace or BODY_FONT
	props.TextColor3 = props.TextColor3 or CREAM
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0.35
	props.TextStrokeColor3 = props.TextStrokeColor3 or Color3.fromRGB(20, 12, 30)
	return new("TextLabel", props)
end

-------------------------------------------------------------------------------
-- The screen

local gui = new("ScreenGui", { Name = "Loading", IgnoreGuiInset = true, DisplayOrder = 100, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })

-- Loading layer: solid, covers the world.
local loading = new("Frame", { Parent = gui, Name = "LoadingLayer", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(16, 12, 30), BorderSizePixel = 0, ClipsDescendants = true })
local art = new("ImageLabel", { Parent = loading, Name = "Art", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.12, 1.12), BackgroundTransparency = 1, Image = ART, ScaleType = Enum.ScaleType.Crop, ImageTransparency = 1 })
if ART == "" then
	-- No key art uploaded: a deep twilight sea gradient instead.
	art.BackgroundTransparency = 0
	art.BackgroundColor3 = Color3.new(1, 1, 1)
	new("UIGradient", { Parent = art, Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 50, 110)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(150, 80, 120)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(30, 70, 110)), ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 24, 40)) }) })
end
-- Dark wash: strongest at the bottom where the bar sits, and round the edges.
new("Frame", { Parent = loading, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(12, 6, 26), BorderSizePixel = 0, BackgroundTransparency = 0 }, {
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.45, 0.62), NumberSequenceKeypoint.new(0.7, 0.4), NumberSequenceKeypoint.new(1, 0.05) }) }),
})
for _, r in { 0, 180 } do
	new("Frame", { Parent = loading, AnchorPoint = Vector2.new(if r == 0 then 0 else 1, 0), Position = UDim2.fromScale(if r == 0 then 0 else 1, 0), Size = UDim2.fromScale(0.25, 1), BackgroundColor3 = Color3.fromRGB(12, 6, 26), BorderSizePixel = 0 }, {
		new("UIGradient", { Rotation = r, Transparency = NumberSequence.new(0.25, 1) }),
	})
end

-- Logo (or a text version of it if the image isn't uploaded).
local function makeLogo(parent: Instance, name: string): GuiObject
	if LOGO ~= "" then
		local img = new("ImageLabel", { Parent = parent, Name = name, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = LOGO, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(0.6, 1) }, {
			new("UISizeConstraint", { MaxSize = Vector2.new(860, 246) }),
			new("UIAspectRatioConstraint", { AspectRatio = 1024 / 293, DominantAxis = Enum.DominantAxis.Width }),
		})
		-- The light sweep: a white copy of the logo shown only through a narrow band.
		local shine = new("ImageLabel", { Parent = img, Name = "Shine", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = LOGO, ScaleType = Enum.ScaleType.Fit, ImageColor3 = Color3.new(1, 1, 1), ImageTransparency = 0.35 })
		new("UIGradient", { Parent = shine, Rotation = 20, Color = ColorSequence.new(Color3.new(1, 1, 1)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1) }), Offset = Vector2.new(-1, 0) })
		return img
	end
	local label = text({ Parent = parent, Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.16), Text = "TIDEBOUND", TextScaled = true, FontFace = TITLE_FONT, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 1 })
	new("UIGradient", { Parent = label, Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 220, 255)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(196, 140, 250)), ColorSequenceKeypoint.new(0.505, Color3.fromRGB(110, 50, 190)), ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 20, 110)) }) })
	new("UIStroke", { Parent = label, Thickness = 4, Color = Color3.fromRGB(26, 10, 46) })
	return label
end

local function sweep(logo: GuiObject)
	local shine = logo:FindFirstChild("Shine")
	local g = shine and shine:FindFirstChildOfClass("UIGradient")
	if g then
		g.Offset = Vector2.new(-1, 0)
		tween(g, 1.1, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	end
end

local loadLogo = makeLogo(loading, "Logo")
loadLogo.Position = UDim2.fromScale(0.5, 0.36)

-- The tide bar.
local barW = 520
local bar = new("Frame", { Parent = loading, Name = "Tide", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.66, 0), Size = UDim2.fromOffset(barW, 26), BackgroundColor3 = Color3.fromRGB(20, 12, 36), BackgroundTransparency = 0.15, ClipsDescendants = true }, {
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	new("UISizeConstraint", { MaxSize = Vector2.new(barW, 26) }),
})
new("UIStroke", { Parent = bar, Thickness = 2, Color = BRASS, Transparency = 0.15, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
bar.Size = UDim2.new(0.7, 0, 0, 26)
local fill = new("Frame", { Parent = bar, Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ClipsDescendants = true }, {
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 130, 200)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(110, 120, 230)), ColorSequenceKeypoint.new(1, AMETHYST) }) }),
})
-- Little wave crests rolling along the top of the fill.
local crests: { Frame } = {}
for i = 1, 26 do
	crests[i] = new("Frame", { Parent = fill, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromRGB(220, 236, 255), BackgroundTransparency = 0.55, BorderSizePixel = 0 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
end
-- The leading edge: a bright foam cap.
local foam = new("Frame", { Parent = bar, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(10, 30), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.2, BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
})

-- Compass + status line under the bar.
local status = new("Frame", { Parent = loading, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.66, 36), Size = UDim2.fromOffset(520, 30), BackgroundTransparency = 1 })
local compass = new("Frame", { Parent = status, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1 })
new("Frame", { Parent = compass, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	new("UIStroke", { Thickness = 2.5, Color = BRASS }),
})
local needle = new("Frame", { Parent = compass, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 20), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, {
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 70, 70)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(240, 70, 70)), ColorSequenceKeypoint.new(0.51, CREAM), ColorSequenceKeypoint.new(1, CREAM) }) }),
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
})
local stepLabel = text({ Parent = status, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -36, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, Text = "Charting the islands" })
local pct = text({ Parent = status, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 20, Text = "0%", TextColor3 = BRASS })
local tip = text({ Parent = loading, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.new(0.9, 0, 0, 24), TextSize = 18, TextColor3 = Color3.fromRGB(210, 200, 230), Text = TIPS[math.random(1, #TIPS)] })

gui.Parent = player:WaitForChild("PlayerGui")

-- Hide the Roblox top bar buttons and every other screen while this is up.
local hidden: { [ScreenGui]: boolean } = {}
local function hideOthers()
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled and not hidden[g] then
			hidden[g] = true
			g.Enabled = false
		end
	end
end
local hideConn = RunService.Heartbeat:Connect(hideOthers)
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

-------------------------------------------------------------------------------
-- Loading animation

local preload = {}
if LOGO ~= "" then
	table.insert(preload, loadLogo)
end
if ART ~= "" then
	table.insert(preload, art)
end
task.spawn(function()
	pcall(ContentProvider.PreloadAsync, ContentProvider, preload)
end)

-- Intro: art fades up, the logo drops in with a little bounce, then the first sweep.
tween(art, 1.6, { ImageTransparency = 0 })
loadLogo.Position = UDim2.fromScale(0.5, 0.3)
if loadLogo:IsA("ImageLabel") then
	loadLogo.ImageTransparency = 1
	tween(loadLogo, 0.9, { ImageTransparency = 0 })
else
	(loadLogo :: TextLabel).TextTransparency = 1
	tween(loadLogo, 0.9, { TextTransparency = 0 })
end
tween(loadLogo, 1.1, { Position = UDim2.fromScale(0.5, 0.36) }, Enum.EasingStyle.Back)
task.delay(1.2, sweep, loadLogo)

local start = os.clock()
local shown = 0
local lastSweep, lastTip = os.clock(), os.clock()
local loadConn = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - start
	-- The art drifts in slowly (a long, gentle push-in).
	local z = 1.12 - 0.08 * math.min(t / 40, 1)
	art.Size = UDim2.fromScale(z, z)
	art.Position = UDim2.fromScale(0.5 + 0.01 * math.sin(t * 0.15), 0.5)
	-- Progress: creeps towards 90% while the world builds, then fills.
	local target = if workspace:GetAttribute("SpawnReady") then 1 else 0.9 * (1 - math.exp(-t / 18))
	shown += (target - shown) * math.min(1, dt * 3)
	fill.Size = UDim2.fromScale(shown, 1)
	foam.Position = UDim2.fromScale(shown, 0.5)
	foam.BackgroundTransparency = if shown > 0.01 then 0.2 + 0.15 * math.sin(t * 8) else 1
	pct.Text = math.floor(shown * 100 + 0.5) .. "%"
	-- Wave crests along the top of the fill.
	local w = math.max(fill.AbsoluteSize.X, 1)
	for i, c in crests do
		local x = ((i - 1) * 22 + t * 40) % (#crests * 22) - 11
		c.Position = UDim2.fromOffset(x, 2 + 3 * math.sin(t * 3 + i * 0.9))
		c.Visible = x < w + 10
	end
	needle.Rotation = 25 * math.sin(t * 1.7) + 10 * math.sin(t * 4.3) + t * 30
	stepLabel.Text = (workspace:GetAttribute("LoadingStep") or "Charting the islands") .. string.rep(".", math.floor(t * 2) % 4)
	if os.clock() - lastSweep > 4.5 then
		lastSweep = os.clock()
		sweep(loadLogo)
	end
	if os.clock() - lastTip > 6 then
		lastTip = os.clock()
		tip.Text = TIPS[math.random(1, #TIPS)]
	end
end)

-- Wait for the world (and a short minimum so the intro plays).
while not workspace:GetAttribute("SpawnReady") do
	workspace:GetAttributeChangedSignal("SpawnReady"):Wait()
end
if not game:IsLoaded() then
	game.Loaded:Wait()
end
task.wait(math.max(0, 2.5 - (os.clock() - start)))
-- Let the bar visibly reach 100%.
local waited = 0
while shown < 0.995 and waited < 1.5 do
	waited += task.wait()
end
stepLabel.Text = "Land ho!"
task.wait(0.4)

-------------------------------------------------------------------------------
-- Start screen

local camera = workspace.CurrentCamera
local spawnPart = workspace:WaitForChild("TideboundSpawn", 20) :: BasePart?
local centre = if spawnPart then spawnPart.Position else Vector3.new(0, 10, 0)
-- Look across the island from out over the sea: circle wide and slow.
local ORBIT_R, ORBIT_H, ORBIT_SPEED = 190, 70, 0.025
local orbitStart = os.clock()
local function orbitCFrame(): CFrame
	local a = (os.clock() - orbitStart) * ORBIT_SPEED + 0.6
	local eye = centre + Vector3.new(math.cos(a) * ORBIT_R, ORBIT_H + 6 * math.sin(a * 2.3), math.sin(a) * ORBIT_R)
	return CFrame.lookAt(eye, centre + Vector3.new(0, 12, 0))
end
camera.CameraType = Enum.CameraType.Scriptable
camera.CFrame = orbitCFrame()
RunService:BindToRenderStep("TitleCamera", Enum.RenderPriority.Camera.Value + 1, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = orbitCFrame()
end)

local title = new("Frame", { Parent = gui, Name = "StartLayer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
-- Cinematic dark bands top and bottom so the logo and sign read over any sky.
new("Frame", { Parent = title, Size = UDim2.fromScale(1, 0.42), BackgroundColor3 = Color3.fromRGB(14, 8, 30), BorderSizePixel = 0 }, {
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.25, 1) }),
})
new("Frame", { Parent = title, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.45), BackgroundColor3 = Color3.fromRGB(14, 8, 30), BorderSizePixel = 0 }, {
	new("UIGradient", { Rotation = -90, Transparency = NumberSequence.new(0.2, 1) }),
})
local titleLogo = makeLogo(title, "Logo")
titleLogo.Position = UDim2.fromScale(0.5, 0.2)

-- Embers / motes drifting up the screen.
local motes = {}
for i = 1, 22 do
	local m = new("Frame", { Parent = title, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = if i % 3 == 0 then AMETHYST else Color3.fromRGB(255, 200, 120), BorderSizePixel = 0, BackgroundTransparency = 0.3 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	motes[i] = { f = m, x = math.random(), speed = 0.02 + math.random() * 0.04, phase = math.random() * 10, size = 2 + math.random() * 4, y = math.random() }
end

-- The PLAY sign: a driftwood plank with brass nails and an amethyst glow behind it.
local play = new("TextButton", { Parent = title, Name = "Play", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromOffset(300, 86), BackgroundColor3 = WOOD, AutoButtonColor = false, Text = "", BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 10) }),
})
local glow = new("Frame", { Parent = play, ZIndex = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 40, 1, 40), BackgroundColor3 = AMETHYST, BackgroundTransparency = 0.6, BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 30) }),
})
local plank = new("Frame", { Parent = play, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -10, 1, -10), BackgroundColor3 = PLANK, BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 7) }),
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(190, 140, 88)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 104, 60)), ColorSequenceKeypoint.new(1, Color3.fromRGB(112, 74, 40)) }) }),
})
-- Wood grain lines.
for i, y in { 0.3, 0.55, 0.78 } do
	new("Frame", { Parent = plank, Position = UDim2.new(0.06 + i * 0.03, 0, y, 0), Size = UDim2.new(0.82 - i * 0.05, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(96, 62, 34), BackgroundTransparency = 0.55, BorderSizePixel = 0 })
end
for _, x in { 0.04, 0.96 } do
	for _, y in { 0.24, 0.76 } do
		new("Frame", { Parent = plank, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = BRASS, BorderSizePixel = 0 }, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
	end
end
local playText = text({ Parent = plank, Size = UDim2.fromScale(1, 1), Text = "PLAY", TextSize = 46, FontFace = TITLE_FONT, TextColor3 = CREAM, TextStrokeTransparency = 0, TextStrokeColor3 = Color3.fromRGB(52, 30, 12) })
local playScale = new("UIScale", { Parent = play, Scale = 1 })

-- Who you are, under the sign.
local level = player:GetAttribute("Level")
local who = text({ Parent = title, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.68, 56), Size = UDim2.fromOffset(500, 26), TextSize = 19, Text = player.DisplayName .. (if level then "  ·  Level " .. level else "") })
player:GetAttributeChangedSignal("Level"):Connect(function()
	who.Text = player.DisplayName .. "  ·  Level " .. tostring(player:GetAttribute("Level"))
end)
text({ Parent = title, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -12), Size = UDim2.fromOffset(200, 20), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(200, 190, 220), Text = if game.PlaceVersion > 0 then "v" .. game.PlaceVersion else "" })

-- Reveal: the loading layer lifts away like a curtain, the logo settles in.
title.Visible = true
loadConn:Disconnect()
tween(loading, 0.9, { Position = UDim2.fromScale(0, -1) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
task.delay(0.95, function()
	loading.Visible = false
end)
titleLogo.Position = UDim2.fromScale(0.5, 0.26)
tween(titleLogo, 1.2, { Position = UDim2.fromScale(0.5, 0.2) }, Enum.EasingStyle.Back)
playScale.Scale = 0
task.delay(0.6, function()
	tween(playScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
end)
task.delay(1.3, sweep, titleLogo)

local hovering = false
play.MouseEnter:Connect(function()
	hovering = true
end)
play.MouseLeave:Connect(function()
	hovering = false
end)

local titleStart = os.clock()
local lastTitleSweep = os.clock()
local titleConn = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - titleStart
	titleLogo.Position = UDim2.new(0.5, 0, 0.2, 5 * math.sin(t * 1.1))
	titleLogo.Rotation = 0.8 * math.sin(t * 0.7)
	glow.BackgroundTransparency = 0.55 + 0.2 * math.sin(t * 2.4)
	glow.Size = UDim2.new(1, 30 + 10 * math.sin(t * 2.4), 1, 30 + 10 * math.sin(t * 2.4))
	if t > 1.3 then
		playScale.Scale += ((if hovering then 1.07 else 1 + 0.025 * math.sin(t * 2.4)) - playScale.Scale) * math.min(1, dt * 10)
	end
	for _, m in motes do
		m.y -= m.speed * dt
		if m.y < -0.05 then
			m.y, m.x = 1.05, math.random()
		end
		m.f.Position = UDim2.fromScale(m.x + 0.015 * math.sin(t + m.phase), m.y)
		m.f.Size = UDim2.fromOffset(m.size, m.size)
		m.f.BackgroundTransparency = 0.2 + 0.6 * (1 - m.y) ^ 2
	end
	if os.clock() - lastTitleSweep > 6 then
		lastTitleSweep = os.clock()
		sweep(titleLogo)
	end
end)

-- Press Play.
local pressed = false
play.Activated:Connect(function()
	if pressed then
		return
	end
	pressed = true
	playText.Text = "SETTING SAIL..."
	playText.TextSize = 30
	tween(playScale, 0.12, { Scale = 0.92 }).Completed:Wait()
	tween(playScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	Remotes.Play:FireServer()
end)

local character = player.Character or player.CharacterAdded:Wait()
local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
task.wait(0.3)
-- Swoop from the orbit down behind the character, then hand the camera back.
RunService:UnbindFromRenderStep("TitleCamera")
for _, o in title:GetChildren() do
	if o:IsA("GuiObject") then
		o.Visible = false
	end
end
local from = camera.CFrame
local to = if root then CFrame.lookAt((root.CFrame * CFrame.new(0, 6, 14)).Position, root.Position + Vector3.new(0, 2, 0)) else from
local swoop = 1.6
local s0 = os.clock()
while os.clock() - s0 < swoop do
	local a = (os.clock() - s0) / swoop
	local e = 1 - (1 - a) ^ 3
	camera.CFrame = from:Lerp(to, e)
	RunService.RenderStepped:Wait()
end
titleConn:Disconnect()
camera.CameraType = Enum.CameraType.Custom
local hum = character:FindFirstChildOfClass("Humanoid")
if hum then
	camera.CameraSubject = hum
end
restoreOthers()
gui:Destroy()
