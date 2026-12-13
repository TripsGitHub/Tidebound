-- The map you pick places on: one screen for every "where to?" in the game (server
-- Travel.lua decides what's on it). Waking up after dying, choosing which bed is
-- home, the Island Selector pass and the island guides all open it.
--
-- The whole sea chart (the minimap's land picture) with a pin on every place you can
-- pick. Tap a pin to see its card on the side: what the island is like, how dangerous
-- it is, and the button to go. Your own spot is the white dot.
--
-- Island Selector owners also get a Travel button over the minimap (and the G key):
-- it asks the server to open the map from wherever they are.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Places = require(Shared.Places)
local UIKit = require(script.Parent.UIKit)
local Minimap = require(script.Parent.Minimap)

local new = UIKit.new
local C = UIKit.Colors
local rgb = Color3.fromRGB

local PlacePicker = {}

local player = Players.LocalPlayer
local SEA = rgb(44, 66, 60)
local HOME = rgb(236, 150, 70)

local gui: ScreenGui
local fader: Frame
local open: { close: (boolean) -> () }? = nil

type Place = { id: string, name: string, x: number, z: number, kind: string, blurb: string?, danger: number?, colour: Color3?, current: boolean? }

local function text(props)
	props.BackgroundTransparency = 1
	props.FontFace = props.FontFace or UIKit.FontFace
	props.TextColor3 = props.TextColor3 or C.text
	props.TextStrokeColor3 = C.edge
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0
	props.TextScaled = false
	return new("TextLabel", props)
end

local function fade()
	fader.Visible = true
	fader.BackgroundTransparency = 1
	TweenService:Create(fader, TweenInfo.new(0.3), { BackgroundTransparency = 0 }):Play()
	task.delay(0.9, function()
		local tw = TweenService:Create(fader, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		fader.Visible = false
	end)
end

local function show(spec)
	if open then
		open.close(false)
	end
	local vp = workspace.CurrentCamera.ViewportSize
	local scale = UIKit.screenScale()
	local W = math.min(920, vp.X / scale - 24)
	local H = math.min(600, vp.Y / scale - 24)
	local side = W >= 640 -- card beside the map, or under it on narrow screens
	local CARD = if side then 250 else 168

	local root = new("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 1, Active = true })
	TweenService:Create(root, TweenInfo.new(0.25), { BackgroundTransparency = 0.45 }):Play()
	local panel = UIKit.panel({ Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(W, H), ZIndex = 2 })
	new("UIScale", { Parent = panel, Scale = scale })
	TweenService:Create(panel, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()

	text({ Parent = panel, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -200, 0, 30), Text = spec.title or "Choose a place", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	text({ Parent = panel, Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -200, 0, 18), Text = spec.subtitle or "", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
	local timer = text({ Parent = panel, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 34), Size = UDim2.fromOffset(170, 22), Text = "", TextSize = 15, TextColor3 = C.star, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })

	local done = false
	local function close(send: boolean, placeId: string?)
		if done then
			return
		end
		done = true
		open = nil
		if send then
			Remotes.RespawnIsland:FireServer(spec.id, placeId)
		end
		local tw = TweenService:Create(root, TweenInfo.new(0.2), { BackgroundTransparency = 1 })
		tw:Play()
		panel:Destroy()
		tw.Completed:Wait()
		root:Destroy()
	end
	open = { close = close }

	-- Skip (dead: wake up as usual) or X (close).
	if spec.skip then
		UIKit.button({ Parent = panel, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.fromOffset(150, 26), Text = spec.skip, TextSize = 15, ZIndex = 4 }, function()
			close(true, nil)
		end)
	else
		UIKit.closeButton({ Parent = panel, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), ZIndex = 4 }, function()
			close(true, nil)
		end)
	end

	-- The chart.
	local mapW = if side then W - 24 - CARD - 10 else W - 24
	local mapH = if side then H - 74 else H - 74 - CARD - 10
	local map = new("Frame", { Parent = panel, Position = UDim2.fromOffset(12, 64), Size = UDim2.fromOffset(mapW, mapH), BackgroundColor3 = SEA, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 3 }, {
		UIKit.corner(4),
		new("UIStroke", { Color = rgb(40, 30, 20), Thickness = 2 }),
	})
	-- Fit the land to the frame, or (no land picture yet) the places themselves.
	local land = Minimap.land
	local x0, z0, wx, wz
	if land and land.cols > 0 then
		x0, z0, wx, wz = land.x0, land.z0, land.cols * land.cell, land.rows * land.cell
	else
		local minX, minZ, maxX, maxZ = math.huge, math.huge, -math.huge, -math.huge
		for _, p in spec.places do
			minX, minZ, maxX, maxZ = math.min(minX, p.x), math.min(minZ, p.z), math.max(maxX, p.x), math.max(maxZ, p.z)
		end
		x0, z0, wx, wz = minX - 150, minZ - 150, math.max(300, maxX - minX + 300), math.max(300, maxZ - minZ + 300)
	end
	local k = math.min(mapW / wx, mapH / wz) -- pixels per stud
	local ox, oz = (mapW - wx * k) / 2, (mapH - wz * k) / 2
	local function at(x: number, z: number): UDim2
		return UDim2.fromOffset(ox + (x - x0) * k, oz + (z - z0) * k)
	end
	if land and land.content then
		new("ImageLabel", { Parent = map, Position = UDim2.fromOffset(ox, oz), Size = UDim2.fromOffset(wx * k, wz * k), BackgroundTransparency = 1, ImageContent = land.content, ZIndex = 3 })
	end
	-- You are here.
	local character = player.Character
	local me = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if me and hum and hum.Health > 0 then
		local dot = new("Frame", { Parent = map, AnchorPoint = Vector2.new(0.5, 0.5), Position = at(me.Position.X, me.Position.Z), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = rgb(255, 255, 255), ZIndex = 6 }, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			new("UIStroke", { Color = C.edge, Thickness = 2 }),
		})
		text({ Parent = dot, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.fromOffset(60, 14), Text = "You", TextSize = 12, ZIndex = 6 })
	end

	-- The card.
	local card = new("Frame", {
		Parent = panel, Position = if side then UDim2.fromOffset(12 + mapW + 10, 64) else UDim2.fromOffset(12, 64 + mapH + 10),
		Size = if side then UDim2.fromOffset(CARD, H - 74) else UDim2.fromOffset(W - 24, CARD), BackgroundColor3 = C.card, ZIndex = 3,
	}, { UIKit.corner(6) })
	local strip = new("Frame", { Parent = card, Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = C.cardDark, BorderSizePixel = 0, ZIndex = 4 }, { UIKit.corner(3) })
	local name = text({ Parent = card, Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 0, 26), TextSize = 20, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 4 })
	local tag = text({ Parent = card, Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -24, 0, 18), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Text = "", RichText = true, ZIndex = 4 })
	local blurb = text({ Parent = card, Position = UDim2.fromOffset(12, 62), Size = UDim2.new(1, -24, 1, -116), TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = "", TextStrokeTransparency = 0.6, ZIndex = 4 })
	local chosen: Place? = nil
	local go = UIKit.button({ Parent = card, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -24, 0, 38), Text = spec.confirm or "Go", TextSize = 18, BackgroundColor3 = C.good, ZIndex = 5 }, function()
		if chosen then
			close(true, chosen.id)
		end
	end)

	-- Pins.
	local pins: { [string]: { button: TextButton, label: TextLabel, place: Place } } = {}
	local function colourOf(p: Place): Color3
		return if p.kind == "home" then HOME else (p.colour or C.gold)
	end
	local function choose(p: Place)
		chosen = p
		for id, pin in pins do
			local on = id == p.id
			TweenService:Create(pin.button, TweenInfo.new(0.15), { Size = if on then UDim2.fromOffset(26, 26) else UDim2.fromOffset(18, 18) }):Play()
			pin.label.TextColor3 = if on then C.star else C.text
			pin.button.ZIndex, pin.label.ZIndex = if on then 9 else 7, if on then 9 else 7
		end
		strip.BackgroundColor3 = colourOf(p)
		name.Text = p.name
		local bits = { if p.kind == "home" then "Home" else "Island" }
		if p.danger then
			local c = Places.DANGER_COLOUR[p.danger] or C.text
			table.insert(bits, string.format('<font color="#%s">%s</font>', c:ToHex(), Places.DANGER[p.danger] or ""))
		end
		if p.current then
			table.insert(bits, string.format('<font color="#%s">Current home</font>', C.star:ToHex()))
		end
		tag.Text = table.concat(bits, "  ·  ")
		blurb.Text = p.blurb or ""
		go.Text = if p.current and spec.select then "Keep this home" else (spec.confirm or "Go")
	end
	for _, p in spec.places do
		local b = new("TextButton", { Parent = map, AnchorPoint = Vector2.new(0.5, 0.5), Position = at(p.x, p.z), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = colourOf(p), Text = "", AutoButtonColor = false, ZIndex = 7 }, {
			new("UICorner", { CornerRadius = if p.kind == "home" then UDim.new(0, 4) else UDim.new(1, 0) }),
			new("UIStroke", { Color = if p.current then C.star else C.edge, Thickness = if p.current then 3 else 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
		local label = text({ Parent = map, AnchorPoint = Vector2.new(0.5, 0), Position = at(p.x, p.z) + UDim2.fromOffset(0, 12), Size = UDim2.fromOffset(140, 16), Text = p.name, TextSize = 13, ZIndex = 7 })
		pins[p.id] = { button = b, label = label, place = p }
		b.Activated:Connect(function()
			choose(p)
		end)
		b.MouseEnter:Connect(function()
			if chosen ~= p then
				TweenService:Create(b, TweenInfo.new(0.1), { Size = UDim2.fromOffset(22, 22) }):Play()
			end
		end)
		b.MouseLeave:Connect(function()
			if chosen ~= p then
				TweenService:Create(b, TweenInfo.new(0.1), { Size = UDim2.fromOffset(18, 18) }):Play()
			end
		end)
	end
	-- Start on the place asked for, your current home, or the first.
	local first = nil
	for _, p in spec.places do
		if p.id == spec.select then
			first = p
		end
	end
	if not first then
		for _, p in spec.places do
			if p.current then
				first = p
			end
		end
	end
	first = first or spec.places[1]
	if first then
		choose(first)
	else
		name.Text = "Nowhere to go yet"
		go.Visible = false
	end

	if spec.seconds then
		task.spawn(function()
			local ends = os.clock() + spec.seconds
			while not done and os.clock() < ends do
				timer.Text = "Choose in " .. math.ceil(ends - os.clock()) .. "s"
				task.wait(0.2)
			end
			close(false)
		end)
	end
end

function PlacePicker.start()
	gui = new("ScreenGui", { Name = "PlacePicker", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 60, Parent = player:WaitForChild("PlayerGui") })
	fader = new("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(10, 14, 16), BackgroundTransparency = 1, Visible = false, ZIndex = 50 })
	local channel = text({Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.68),
		Size = UDim2.fromOffset(280, 42), TextSize = 21, TextColor3 = C.star, ZIndex = 8, Visible = false})
	player:GetAttributeChangedSignal("TravelUntil"):Connect(function()
		local deadline = player:GetAttribute("TravelUntil")
		channel.Visible = deadline ~= nil
		while deadline and player:GetAttribute("TravelUntil") == deadline do
			channel.Text = string.format("Hold still  ·  %.1fs", math.max(0, deadline - workspace:GetServerTimeNow()))
			task.wait(0.05)
		end
	end)
	Remotes.RespawnIsland.OnClientEvent:Connect(function(spec)
		if type(spec) ~= "table" then
			return
		end
		if spec.fade then
			if open then
				open.close(false)
			end
			fade()
		elseif spec.places then
			show(spec)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Escape and open then
			open.close(true)
		elseif not processed and input.KeyCode == Enum.KeyCode.G and not open and player:GetAttribute("Pass_island_selector") then
			Remotes.RespawnIsland:FireServer("hop")
		end
	end)

	-- The Island Selector's Travel button, over the top right of the minimap.
	task.spawn(function()
		local frame = nil
		for _ = 1, 60 do
			frame = player.PlayerGui:FindFirstChild("Minimap", true)
			if frame then
				break
			end
			task.wait(1)
		end
		if not frame then
			return
		end
		local button = UIKit.button({ Parent = frame, Name = "TravelButton", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 0, -6), Size = UDim2.fromOffset(104, 26), Text = "Travel  [G]", TextSize = 14, BackgroundColor3 = rgb(64, 150, 160), Visible = false, ZIndex = 12 }, function()
			Remotes.RespawnIsland:FireServer("hop")
		end)
		local function refresh()
			local owns = player:GetAttribute("Pass_island_selector") == true
			button.Visible = owns
			if owns then
				local left = (player:GetAttribute("HopReadyAt") or 0) - os.time()
				button.Text = if left > 0 then string.format("Travel %d:%02d", left // 60, left % 60) else "Travel  [G]"
				button.BackgroundColor3 = if left > 0 then C.cardLocked else rgb(64, 150, 160)
			end
		end
		while button.Parent do
			refresh()
			task.wait(1)
		end
	end)
end

return PlacePicker
