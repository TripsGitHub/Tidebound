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

local Voyage = require(script.Parent.Voyage)
local LOGO = Config.TitleLogo or ""
local ART = Config.LoadingArt or ""
local STEPS = 15 -- how many stage() calls WorldBuilder makes on a baked map (workspace LoadingIndex)
local SKIP_AFTER = 0.15 -- seconds before the Skip loading button shows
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
			new("UISizeConstraint", { MaxSize = Vector2.new(1100, 315) }),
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
local card = new("ImageLabel", { Parent = sand, Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.88), BackgroundColor3 = Color3.fromRGB(30, 40, 60), BorderSizePixel = 0, Image = ART, ScaleType = Enum.ScaleType.Crop }, {
	new("UICorner", { CornerRadius = UDim.new(0, 26) }),
})
new("UIStroke", { Parent = card, Color = Color3.fromRGB(255,234,184), Thickness = 2, Transparency = 0.28 })
local cardScale = new("UIScale", { Parent = card, Scale = 1 })
-- Darken the bottom of the art so the bar reads.
new("Frame", { Parent = card, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(9, 30, 38), BorderSizePixel = 0, BackgroundTransparency = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 26) }),
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(0.84, 0.32), NumberSequenceKeypoint.new(1, 0.06) }) }),
})

-- The bar.
local bar = new("Frame", { Parent = card, Name = "Bar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.new(0.86, 0, 0, 8), BackgroundColor3 = Color3.fromRGB(198, 235, 225), BackgroundTransparency = 0.76, BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 4) }),
})
local fill = new("Frame", { Parent = bar, Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(0, 4) }),
	new("UIGradient", { Rotation = 0, Color = ColorSequence.new(GREEN, Color3.fromRGB(166,222,88)) }),
})
local barText = text({ Parent = bar, Name = "Stage", Position = UDim2.fromOffset(31,-39),
	Size = UDim2.new(1,-95,0,30), TextSize = 17, Text = "Preparing the islands",
	TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	TextStrokeTransparency = 0.78, ZIndex = 2 })
local percent = text({ Parent = bar, Name = "Percent", Position = UDim2.new(1,-62,0,-39),
	Size = UDim2.fromOffset(62,30), TextSize = 17, Text = "0%", TextColor3 = Color3.fromRGB(255,229,165),
	TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.8, ZIndex = 2 })
local sun = new("Frame", { Parent = bar, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(11,-24), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1 })
for i = 0, 7 do
	new("Frame", { Parent = sun, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 22), Rotation = i * 22.5, BackgroundColor3 = Color3.fromRGB(255, 196, 40), BorderSizePixel = 0 })
end
new("Frame", { Parent = sun, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(13, 13), BackgroundColor3 = Color3.fromRGB(255, 226, 90), BorderSizePixel = 0 }, {
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	new("UIStroke", { Thickness = 1.5, Color = Color3.fromRGB(220, 140, 20) }),
})

local loadingLogo = makeLogo(card,0.30)
loadingLogo.Position = UDim2.fromScale(0.5,0.21)
Voyage.steel(loadingLogo)
gui.Parent = player:WaitForChild("PlayerGui")
task.spawn(Voyage.warm)
task.spawn(function()
	while not player:GetAttribute("DataLoaded") and gui.Parent do task.wait(0.2) end
	if gui.Parent and player:GetAttribute("FirstVoyage") ~= false then Voyage.prepare() end
end)

-- Hide the top bar and every other screen while this is up.
local hidden: { [ScreenGui]: boolean } = {}
local hideConn = RunService.Heartbeat:Connect(function()
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and not g:GetAttribute("ShowOnTitle") and g.Enabled and not hidden[g] then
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
tween(cardScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
tween(card, 0.3, { ImageTransparency = 0 })

-- Loading waits for everything, not just the spawn island, so the start screen
-- isn't left stuttering while the server is still building and the map is still
-- arriving:
--   1. the server's whole world build (LoadingIndex counts its stages, WorldReady
--      marks the end; Main also holds your spawn until then)
--   2. game.Loaded, the ground round the spawn streamed in, and the HUD's images
--   3. the frame rate settling (or 8 seconds, whichever comes first)
-- The bar's first 80% is the server build, the rest this device. After SKIP_AFTER
-- seconds a Skip loading button lets you go straight to the start screen; pressing
-- Play early still waits for the world before you spawn (Main.server.lua).
local phase = "world" -- world, device, settle
local deviceDone = 0 -- 0 to 1 through the device steps
local skipped = false

local skip = new("TextButton", { Parent = card, Name = "Skip", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 18), Size = UDim2.fromOffset(124, 36), BackgroundColor3 = Color3.fromRGB(58, 44, 28), BackgroundTransparency = 0.25, AutoButtonColor = false, Text = "Play now", FontFace = BOLD, TextSize = 15, TextColor3 = Color3.fromRGB(246, 236, 210), TextStrokeTransparency = 0.4, TextStrokeColor3 = EDGE, Visible = false }, {
	new("UICorner", { CornerRadius = UDim.new(0, 6) }),
	new("UIStroke", { Thickness = 2, Color = Color3.fromRGB(214, 190, 150), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
})
local skipScale = new("UIScale", { Parent = skip, Scale = 1 })
skip.MouseEnter:Connect(function()
	tween(skipScale, 0.12, { Scale = 1.05 })
end)
skip.MouseLeave:Connect(function()
	tween(skipScale, 0.12, { Scale = 1 })
end)
skip.Activated:Connect(function()
	if skipped then return end
	skipped = true
	skip.Text = "Joining..."
	task.spawn(function()
		while not player:GetAttribute("PlayReady") and not player.Character do task.wait(0.08) end
		if not player.Character then Remotes.Play:FireServer() end
	end)
end)
task.delay(SKIP_AFTER, function()
	if skip.Parent and phase ~= "done" then
		skip.Visible = true
		skip.TextTransparency = 1
		skip.BackgroundTransparency = 1
		tween(skip, 0.3, { TextTransparency = 0, BackgroundTransparency = 0.25 })
	end
end)

local start = os.clock()
local shown = 0
local loadConn = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - start
	local index = workspace:GetAttribute("LoadingIndex") or 0
	local worldDone = workspace:GetAttribute("WorldReady") == true
	local target
	if phase == "world" and not worldDone then
		target = math.clamp(index / STEPS, 0.03, 1) * 0.8
	elseif phase == "done" then
		target = 1
	else
		target = 0.8 + 0.2 * deviceDone
	end
	shown += (target - shown) * math.min(1, dt * 4)
	fill.Size = UDim2.fromScale(shown, 1)
	percent.Text = (if phase == "done" and shown >= 0.99 then 100 else math.min(99, math.floor(shown*100))) .. "%"
	if phase == "done" then
		barText.Text = "Ready to explore"
	elseif phase == "world" and not worldDone then
		barText.Text = workspace:GetAttribute("LoadingStep") or "Preparing the islands"
	elseif phase == "settle" then
		barText.Text = "Settling in"
	else
		barText.Text = "Loading nearby islands"
	end
	sun.Rotation = t * 90
end)

-- Waits until done() is true, the player skips, or `limit` seconds pass.
local function waitFor(done: () -> boolean, limit: number)
	local t = os.clock()
	while not done() and not skipped and os.clock() - t < limit do
		task.wait(0.1)
	end
end

-- SpawnReady includes island vegetation. The server still gates Play on WorldReady.
waitFor(function()
	return workspace:GetAttribute("SpawnReady") == true
end, 240)
local buildDeadline = os.clock()+24
local function milestone(key: string)
	waitFor(function()
		return workspace:GetAttribute(key)==true or workspace:GetAttribute("WorldReady")==true
	end, math.max(0,buildDeadline-os.clock()))
end
-- Fetch HUD art while the server grows the remaining islands.
task.spawn(function()
	local images = {}
	for _,d in player.PlayerGui:GetDescendants() do
		if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
			table.insert(images,d)
		end
	end
	pcall(ContentProvider.PreloadAsync,ContentProvider,images)
end)
milestone("IslandGrowthReady")
if not skipped then
	Voyage.requestIslands()
	-- On a fresh server, overlap the geometry/asset checks with cave building.
	-- On a running server the regions may still be arriving on this client.
	local deadline = os.clock()+4
	Voyage.prime(function() return skipped or os.clock()>=deadline end)
end
milestone("IslandTerrainReady")
-- The first pass can race terrain replication on a cold join. Recheck while
-- the loading card is still opaque, before the camera clock starts.
if not skipped and not Voyage.tourReady() then
	local deadline = os.clock()+3
	repeat
		Voyage.prime(function() return skipped or os.clock()>=deadline end)
		if skipped or Voyage.tourReady() then break end
		task.wait(0.18)
	until os.clock()>=deadline
end
phase = "device"
deviceDone = 0.5
waitFor(function() return player:GetAttribute("DataLoaded") == true end, 6)
phase = "settle"
-- Check cadence, not a fixed target FPS. A slow but steady phone can start.
local stable,elapsed,average = 0,0,0
while not skipped and elapsed<3 do
	local dt = RunService.RenderStepped:Wait()
	elapsed += dt
	if average==0 then average=dt end
	local limit = math.clamp(average*1.55,1/32,1/14)
	average += (math.min(dt,0.1)-average)*0.14
	stable = if dt<=limit then stable+math.min(dt,0.05) else 0
	local needed = if workspace:GetAttribute("WorldReady") then 0.42 else 0.8
	deviceDone = 0.5+0.5*math.min(1,math.max(stable/needed,elapsed/3))
	if stable>=needed then break end
end
deviceDone = 1
phase = "done"
skip.Visible = false
-------------------------------------------------------------------------------
-- Start screen

local camera = workspace.CurrentCamera
local playVoyage, finishVoyage = Voyage.new(gui)
local title = new("Frame", { Parent = gui, Name = "StartLayer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 0 })
local veil = new("Frame",{Parent=title,Size=UDim2.fromScale(1,1),BackgroundColor3=EDGE,BorderSizePixel=0,ZIndex=0})
new("UIGradient",{Parent=veil,Rotation=90,Transparency=NumberSequence.new({
	NumberSequenceKeypoint.new(0,0.53),NumberSequenceKeypoint.new(0.45,0.98),NumberSequenceKeypoint.new(1,0.19)})})
local titleLogo = makeLogo(title, 0.55)
Voyage.steel(titleLogo)
titleLogo.Position = UDim2.fromScale(0.5, 0.36)

local function button(label: string, colour: Color3, w: number, h: number, size: number): (TextButton, UIScale)
	local b = new("TextButton", { Parent = title, Name = label, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(w, 0, 0, h), BackgroundColor3 = colour, AutoButtonColor = false, Text = label, FontFace = BOLD, TextSize = size, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.2, TextStrokeColor3 = EDGE, BorderSizePixel = 0 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 6) }),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(215, 215, 215)) }),
		new("UIStroke",{Color=EDGE,Transparency=0.06,Thickness=2.5,ApplyStrokeMode=Enum.ApplyStrokeMode.Border}),
		new("UISizeConstraint", { MinSize = Vector2.new(if label=="Play" then 104 else 84, 0),MaxSize=Vector2.new(if label=="Play" then 252 else 164,70) }),
	})
	local lip = new("Frame",{Parent=b,Name="Rim",Size=UDim2.new(1,-16,0,2),Position=UDim2.fromOffset(8,3),
		BackgroundColor3=Color3.fromRGB(255,245,210),BackgroundTransparency=0.55,BorderSizePixel=0})
	new("UICorner",{Parent=lip,CornerRadius=UDim.new(1,0)})
	local scale = new("UIScale", { Parent = b, Scale = 1 })
	b.MouseEnter:Connect(function()
		tween(scale, 0.12, { Scale = 1.05 })
	end)
	b.MouseLeave:Connect(function()
		tween(scale, 0.12, { Scale = 1 })
	end)
	return b, scale
end
-- The buttons sit side by side under the logo: Shop | Play | Settings.
local row = new("Frame", { Parent = title, Name = "Buttons", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.635), Size = UDim2.new(0.96, 0, 0, 56), BackgroundTransparency = 1 }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local shop = button("Shop", PURPLE, 0.16, 46, 19)
local play, playScale = button("Play", GREEN, 0.23, 56, 30)
local settings = button("Settings", SAND, 0.16, 46, 19)
for i, b in { shop, play, settings } do
	b.AnchorPoint = Vector2.new(0, 0)
	b.LayoutOrder = i
	b.Parent = row
end

local replay = new("TextButton",{Parent=title,Name="Replay",AnchorPoint=Vector2.new(0.5,0),
	Position=UDim2.new(0.5,0,0.635,66),Size=UDim2.fromOffset(180,35),BackgroundTransparency=1,
	FontFace=BOLD,Text="Replay cutscene",TextSize=16,TextColor3=Color3.fromRGB(255,236,195),
	TextStrokeTransparency=0.1,TextStrokeColor3=EDGE})
local first = not skipped and player:GetAttribute("FirstVoyage") ~= false
title.Visible = not first and not skipped
-- Fade the loading card away to the world.
loadConn:Disconnect()
fadeAll(sand, 0.4)
tween(sand, 0.4, { BackgroundTransparency = 1 })
tween(cardScale, 0.4, { Scale = 1.06 })
task.delay(0.45, function()
	sand.Visible = false
end)
if first then
	task.wait(0.2)
	playVoyage()
	title.Visible = true
end
-- Logo and buttons pop in.
local logoScale = new("UIScale", { Parent = titleLogo, Scale = 0 })
task.delay(0.1, function()
	tween(logoScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
end)
for i, b in { play, shop, settings } do
	local s = b:FindFirstChildOfClass("UIScale") :: UIScale
	s.Scale = 0
	task.delay(0.25 + i * 0.06, function()
		tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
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
replay.Activated:Connect(function()
	if busy or not title.Visible then return end
	busy = true
	title.Visible = false
	playVoyage()
	title.Visible = true
	busy = false
end)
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
	-- Borrow the panel into this screen (the rest of the HUD stays hidden).
	local oldParent = panel.Parent
	panel.Parent = gui
	title.Visible = false
	UI.openPanel(name)
	while panel.Visible and panel.Parent == gui do
		panel:GetPropertyChangedSignal("Visible"):Wait()
	end
	panel.Parent = oldParent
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
local pressed = skipped
local changeLog=require(script.Parent.ChangeLog)
if not skipped then
	changeLog.title(title,replay,function()
		if pressed or busy or not title.Visible then return false end
		busy=true
		return true
	end,function() busy=false end)
end
play.Activated:Connect(function()
	if pressed or busy then
		return
	end
	pressed = true
	tween(playScale, 0.08, { Scale = 0.92 }).Completed:Wait()
	tween(playScale, 0.15, { Scale = 1 })
	Remotes.Play:FireServer()
end)
while not pressed and not player.Character do task.wait() end

-------------------------------------------------------------------------------
-- "The islands await.." then the circle opens onto your character.

local curtain = new("Frame", { Parent = gui, Name = "Curtain", Size = UDim2.fromScale(1, 1), BackgroundColor3 = SAND, BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 5 })
tween(curtain, 0.2, { BackgroundTransparency = 0 }).Completed:Wait()
title.Visible = false
titleConn:Disconnect()
local bigLogo = makeLogo(gui, 0.66)
bigLogo.ZIndex = 8
Voyage.steel(bigLogo)
bigLogo.Position = UDim2.fromScale(0.5, 0.44)
local bigScale = new("UIScale", { Parent = bigLogo, Scale = 0.2 })
bigLogo.Rotation = -8
tween(bigScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
tween(bigLogo, 0.6, { Rotation = 0 }, Enum.EasingStyle.Elastic)
local await = text({ Parent = gui, ZIndex = 8, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.new(0.6, 0, 0, 26), TextSize = 20, Text = "" })
task.spawn(function()
	-- Pressed Play (or skipped) before the world finished: the server holds the spawn
	-- until your totem, bed or wash-up spot exists, so say why it's taking a moment.
	local line = if workspace:GetAttribute("WorldReady") then "The islands await.." else "The islands are still forming.."
	for i = 1, #line do
		if not await.Parent or player.Character then break end
		await.Text = string.sub(line, 1, i)
		task.wait(0.022)
	end
end)

local shownAt = os.clock()
local character = player.Character or player.CharacterAdded:Wait()
local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
if not skipped then task.wait(math.max(0,0.35-(os.clock()-shownAt))) end

-- Hand the camera back behind the character, then open the circle.
finishVoyage()
camera.CameraType = Enum.CameraType.Custom
local hum = character:FindFirstChildOfClass("Humanoid")
if hum then
	camera.CameraSubject = hum
end
if root then
	camera.CFrame = CFrame.lookAt((root.CFrame * CFrame.new(0, 5, 12)).Position, root.Position + Vector3.new(0, 2, 0))
end
restoreOthers()
task.wait(0.05)

-- The iris: a clear circle with a huge sand-coloured outline, growing from nothing.
local vp = camera.ViewportSize
local diag = math.sqrt(vp.X ^ 2 + vp.Y ^ 2)
local iris = new("Frame", { Parent = gui, Name = "Iris", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 7 }, {
	new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	new("UIStroke", { Thickness = diag, Color = SAND, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
})
curtain:Destroy()
if bigLogo:IsA("ImageLabel") then
	tween(bigLogo, 0.3, { ImageTransparency = 1 })
end
tween(await, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 })
tween(iris, 0.6, { Size = UDim2.fromOffset(diag * 1.05, diag * 1.05) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
gui:Destroy()
changeLog.afterSpawn()
