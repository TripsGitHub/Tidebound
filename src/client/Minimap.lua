-- The minimap (bottom left).
--
-- Above ground it shows the islands drawn from ReplicatedStorage.MapData.Land, north
-- up, with island and landmark names, and an arrow for you.
--
-- Go underground and it dives: the map plunges in (zooms, a ripple, the surface
-- fades to black) and switches to the cave map. Underground nothing is shown that you
-- haven't been near: tunnels and chambers appear as your light reaches them and stay
-- drawn after, and a soft dark ring round the edge works like a flashlight, so the map
-- helps you find your way back without giving the caves away. Coming back up plays the
-- dive in reverse.
--
-- Tap the map (or the [ ] button) to open it big in the middle of the screen. Big, you
-- can drag it to look around (it stops following you), scroll or pinch to zoom, and
-- tap a spot to drop a ping or a note there:
--   ping  a pulsing marker your whole tribe sees on the map and as a beacon in the
--         world for 45 seconds (Remotes.MapPing; the server checks and relays it)
--   note  your own label on the map, saved with your data (Remotes.MapNotes; the
--         server filters the text). Tap a note to remove it.
-- Close it with the X, Escape, or the [ ] button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local UIKit = require(script.Parent.UIKit)
local Glyphs = require(script.Parent.Glyphs)

local new = UIKit.new
local C = UIKit.Colors
local rgb = Color3.fromRGB

local Minimap = {}

local player = Players.LocalPlayer
local SMALL = 210 -- on screen, pixels, as a minimap
local SIZE = SMALL -- the size right now (bigger when the map is open big)
local SURFACE_PX = 1.6 -- pixels per land cell above ground
local CAVE_ZOOM = 0.55 -- pixels per stud underground
local REVEAL = 90 -- studs: how far your light reaches on the cave map
local SHOW_DEPTH = 40 -- studs: tunnels this far above or below you aren't drawn

-- Soft, muted colours, like an old sea chart: olive land, sandy beaches, a dark
-- green-teal sea. Easy on the eyes and islands still stand out.
local LAND_COLOURS = {
	s = rgb(196, 182, 128),
	g = rgb(126, 146, 74),
	f = rgb(98, 122, 60),
	r = rgb(128, 124, 112),
	n = rgb(206, 214, 214),
	i = rgb(160, 190, 196),
	m = rgb(90, 98, 62),
	d = rgb(132, 108, 78),
	b = rgb(72, 66, 66),
	l = rgb(196, 104, 52),
}
local SEA = rgb(44, 66, 60)

local root: Frame
local surfaceLayer: Frame
local surfaceWorld: Frame
local caveLayer: Frame
local caveWorld: Frame
local darkness: Frame
local ripple: Frame
local arrow: Frame
local depthLabel: TextLabel
local cell, x0, z0 = 32, 0, 0

local segments = {} -- { a: Vector2, b: Vector2, y: number, r: number, frame: Frame? }
local rooms = {} -- { p: Vector2, r: number, y: number, frame: Frame? }
local marks = {} -- { kind, p: Vector3, label, icon: Frame? } boss lairs, gates, the Maw, ways out
local markLayer: Frame
local placeMarks: (Vector3) -> ()
local underground = false
local diving = false
-- Zoom: scroll over the map (or tap + / -). The view eases toward the target so
-- it glides instead of jumping.
local ZOOMS = { 0.5, 0.75, 1, 1.5, 2.25, 3.25 }
local zoomIndex = 3
local zoom = 1
local pinned: { UIScale } = {} -- labels and dots that keep their size when you zoom
local big = false -- open big in the middle of the screen
local pan = Vector2.zero -- studs (X, Z) the big map has been dragged away from you
local viewCentre = Vector3.zero -- the world point in the middle of the map

local function surfacePixel(x: number, z: number): Vector2
	return Vector2.new((x - x0) / cell * SURFACE_PX, (z - z0) / cell * SURFACE_PX)
end

-- Land, drawn as a picture: one pixel a cell, coloured by material, lighter the
-- higher it is, with hill shading (lit from the north-west) so hills and cliffs read,
-- pale shallows round every coast and darker deep sea. Falls back to flat blocks of
-- colour if this device can't make images.
local function readLand(data: Folder): ({ string }, number, number)
	local land = data:WaitForChild("Land") :: StringValue
	cell = land:GetAttribute("Cell") or 20
	x0, z0 = land:GetAttribute("X0") or 0, land:GetAttribute("Z0") or 0
	local rows = {}
	for i = 1, land:GetAttribute("Chunks") or 0 do
		local v = data:WaitForChild("Land" .. i) :: StringValue
		for _, line in string.split(v.Value, "\n") do
			table.insert(rows, line)
		end
	end
	return rows, land:GetAttribute("Cols") or 0, #rows
end

local function cellColour(rows: { string }, cols: number, nrows: number, c: number, r: number): Color3
	local line = rows[r]
	local ch = string.sub(line, c * 2 - 1, c * 2 - 1)
	local v = (string.byte(line, c * 2) or 33) - 33
	if ch == "." then
		-- Shallows near land are pale turquoise, open sea a deep blue.
		local t = math.clamp(v / 30, 0, 1)
		return rgb(92, 124, 108):Lerp(SEA, t ^ 0.6)
	elseif ch == "w" then
		return rgb(84, 118, 112)
	end
	local base = LAND_COLOURS[ch] or LAND_COLOURS.g
	local function h(cc: number, rr: number): number
		if cc < 1 or rr < 1 or cc > cols or rr > nrows then
			return 0
		end
		local l = rows[rr]
		if string.sub(l, cc * 2 - 1, cc * 2 - 1) == "." then
			return 0
		end
		return (string.byte(l, cc * 2) or 33) - 33
	end
	local slope = (h(c - 1, r - 1) - h(c + 1, r + 1)) * 0.06
	local lift = math.clamp(v / 50, 0, 0.35)
	local col = base:Lerp(rgb(236, 230, 200), lift * 0.4)
	if slope > 0 then
		col = col:Lerp(rgb(255, 255, 240), math.clamp(slope, 0, 0.35))
	else
		col = col:Lerp(rgb(20, 24, 30), math.clamp(-slope, 0, 0.4))
	end
	return col
end

local function drawLand(data: Folder)
	local rows, cols, nrows = readLand(data)
	surfaceWorld.Size = UDim2.fromOffset(cols * SURFACE_PX, nrows * SURFACE_PX)
	local ok = pcall(function()
		local AssetService = game:GetService("AssetService")
		local image = AssetService:CreateEditableImage({ Size = Vector2.new(cols, nrows) })
		local buf = buffer.create(cols * nrows * 4)
		for r = 1, nrows do
			for c = 1, cols do
				local col = cellColour(rows, cols, nrows, c, r)
				local o = ((r - 1) * cols + (c - 1)) * 4
				buffer.writeu8(buf, o, math.floor(col.R * 255))
				buffer.writeu8(buf, o + 1, math.floor(col.G * 255))
				buffer.writeu8(buf, o + 2, math.floor(col.B * 255))
				buffer.writeu8(buf, o + 3, 255)
			end
			if r % 60 == 0 then
				task.wait()
			end
		end
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(cols, nrows), buf)
		new("ImageLabel", {
			Parent = surfaceWorld,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ImageContent = Content.fromObject(image),
			ZIndex = 1,
		})
	end)
	if ok then
		return
	end
	-- Fallback: each row's runs of one letter, merged down into rectangles.
	local open = {}
	for r = 1, nrows do
		local line = rows[r]
		local runs = {}
		local start, letter = 1, string.sub(line, 1, 1)
		for c = 2, cols + 1 do
			local ch = string.sub(line, c * 2 - 1, c * 2 - 1)
			if ch ~= letter then
				if letter ~= "." and letter ~= "" then
					table.insert(runs, start .. "," .. (c - 1) .. "," .. letter)
				end
				start, letter = c, ch
			end
		end
		local nextOpen = {}
		for _, key in runs do
			local entry = open[key]
			if entry then
				entry.frame.Size = UDim2.fromOffset(entry.frame.Size.X.Offset, (r - entry.row0 + 1) * SURFACE_PX)
				nextOpen[key] = entry
			else
				local parts = string.split(key, ",")
				local c0, c1 = tonumber(parts[1]) :: number, tonumber(parts[2]) :: number
				local colour = if parts[3] == "w" then rgb(84, 118, 112) else LAND_COLOURS[parts[3]] or LAND_COLOURS.g
				local frame = new("Frame", {
					Parent = surfaceWorld,
					Position = UDim2.fromOffset((c0 - 1) * SURFACE_PX, (r - 1) * SURFACE_PX),
					Size = UDim2.fromOffset((c1 - c0 + 1) * SURFACE_PX, SURFACE_PX),
					BackgroundColor3 = colour,
					BorderSizePixel = 0,
				})
				nextOpen[key] = { frame = frame, row0 = r }
			end
		end
		open = nextOpen
		if r % 40 == 0 then
			task.wait()
		end
	end
end

local function drawPlaces(places: StringValue)
	for _, entry in string.split(places.Value, ";") do
		local bits = string.split(entry, "|")
		if #bits == 3 then
			local p = surfacePixel(tonumber(bits[2]) :: number, tonumber(bits[3]) :: number)
			local isIsland = string.find(bits[1], "Isle") or string.find(bits[1], "Island") or string.find(bits[1], "Hills") or string.find(bits[1], "Shelf")
				or string.find(bits[1], "Marsh") or string.find(bits[1], "Cay") or string.find(bits[1], "Atoll") or string.find(bits[1], "Crags")
				or string.find(bits[1], "Mesa") or string.find(bits[1], "Ruins") or string.find(bits[1], "Key") or string.find(bits[1], "Rock")
			local label = new("TextLabel", {
				Parent = surfaceWorld,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(p.X, p.Y),
				Size = UDim2.fromOffset(120, 14),
				BackgroundTransparency = 1,
				FontFace = UIKit.FontFace,
				Text = bits[1],
				TextSize = if isIsland then 12 else 10,
				TextColor3 = if isIsland then rgb(255, 255, 255) else rgb(250, 214, 90),
				TextStrokeTransparency = 0.3,
				ZIndex = 3,
			})
			table.insert(pinned, new("UIScale", { Parent = label, Scale = 1 }))
			if not isIsland then
				label.Visible = false -- landmarks are just a dot; their names show when you get there
				local dot = new("Frame", { Parent = surfaceWorld, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(p.X, p.Y), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = rgb(250, 214, 90), BorderSizePixel = 0, ZIndex = 3 }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
				table.insert(pinned, new("UIScale", { Parent = dot, Scale = 1 }))
			end
		end
	end
end

-- Every wandering trader out right now: a sack pin in their rarity's colour with their
-- name under it, moved each time they pack up and go.
local RARITY_COLOUR = {
	Common = rgb(214, 190, 150),
	Uncommon = rgb(110, 200, 90),
	Rare = rgb(80, 150, 240),
	Legendary = rgb(250, 200, 60),
}
local function drawMerchant()
	local folder = workspace:WaitForChild("Wanderers", 600)
	if not folder then
		return
	end
	local pins: { [Instance]: { pin: Frame, tag: TextLabel, edge: Frame, at: Vector2 } } = {}
	local function place(m: Instance)
		local entry = pins[m]
		if not entry then
			local colour = RARITY_COLOUR[m:GetAttribute("Rarity") or "Common"] or RARITY_COLOUR.Common
			local pin = Glyphs.holder({ Parent = surfaceWorld, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), ZIndex = 5 })
			Glyphs.sack(pin, colour)
			local tag = new("TextLabel", { Parent = surfaceWorld, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(120, 14), BackgroundTransparency = 1, FontFace = UIKit.FontFace, Text = m.Name, TextSize = 11, TextColor3 = colour:Lerp(rgb(255, 255, 255), 0.4), TextStrokeTransparency = 0.2, ZIndex = 5 })
			table.insert(pinned, new("UIScale", { Parent = pin, Scale = 1 / zoom }))
			table.insert(pinned, new("UIScale", { Parent = tag, Scale = 1 / zoom }))
			-- Off the edge of the map: an arrow on the rim pointing the way to them.
			local edge = Glyphs.holder({ Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 11, Visible = false })
			Glyphs.point(edge, colour)
			entry = { pin = pin, tag = tag, edge = edge, at = Vector2.zero }
			pins[m] = entry
		end
		local at = (m :: Model):GetPivot().Position
		local p = surfacePixel(at.X, at.Z)
		entry.at = p
		entry.pin.Position = UDim2.fromOffset(p.X, p.Y)
		entry.tag.Position = UDim2.fromOffset(p.X, p.Y + 8)
	end
	local function drop(m: Instance)
		local entry = pins[m]
		if entry then
			entry.pin:Destroy()
			entry.tag:Destroy()
			entry.edge:Destroy()
			pins[m] = nil
		end
	end
	RunService.RenderStepped:Connect(function()
		local off = surfaceWorld.Position
		local half = SIZE / 2
		local underground = caveLayer and caveLayer.Visible
		for _, entry in pins do
			local x = off.X.Offset + entry.at.X * zoom
			local y = off.Y.Offset + entry.at.Y * zoom
			local dx, dy = x - half, y - half
			local inside = math.abs(dx) < half - 6 and math.abs(dy) < half - 6
			entry.edge.Visible = not inside and not underground
			if not inside then
				local k = (half - 11) / math.max(math.abs(dx), math.abs(dy))
				entry.edge.Position = UDim2.fromOffset(half + dx * k, half + dy * k)
				entry.edge.Rotation = math.deg(math.atan2(dy, dx)) - 90
			end
		end
	end)
	folder.ChildAdded:Connect(function(m)
		task.wait(0.5) -- let the model's parts and attributes arrive
		if m.Parent == folder then
			place(m)
		end
	end)
	folder.ChildRemoved:Connect(drop)
	for _, m in folder:GetChildren() do
		place(m)
	end
end

local function loadCaves(data: Folder)
	for _, v in data:GetChildren() do
		if string.sub(v.Name, 1, 5) == "Caves" and v:IsA("StringValue") then
			for _, s in string.split(v.Value, ";") do
				local n = string.split(s, ",")
				if #n == 6 then
					table.insert(segments, {
						a = Vector2.new(tonumber(n[1]) :: number, tonumber(n[2]) :: number),
						b = Vector2.new(tonumber(n[3]) :: number, tonumber(n[4]) :: number),
						y = tonumber(n[5]) :: number,
						r = tonumber(n[6]) :: number,
					})
				end
			end
		end
	end
	local markValue = data:FindFirstChild("CaveMarks") :: StringValue?
	if markValue then
		for _, s in string.split(markValue.Value, ";") do
			local n = string.split(s, "|")
			if #n == 5 then
				table.insert(marks, { kind = n[1], p = Vector3.new(tonumber(n[2]) :: number, tonumber(n[4]) :: number, tonumber(n[3]) :: number), label = n[5] })
			end
		end
	end
	local roomValue = data:FindFirstChild("Rooms") :: StringValue?
	if roomValue then
		for _, s in string.split(roomValue.Value, ";") do
			local n = string.split(s, ",")
			if #n == 4 then
				table.insert(rooms, { p = Vector2.new(tonumber(n[1]) :: number, tonumber(n[2]) :: number), r = tonumber(n[3]) :: number, y = tonumber(n[4]) :: number })
			end
		end
	end
end

-- Cave colours by depth, one clear band per layer, so a deep cave isn't one flat
-- blue splat: torch-lit brown up top, amber, teal, deep blue, and dark red down in
-- the lairs.
local DEPTH_BANDS = {
	{ -40, rgb(176, 128, 80) },
	{ -80, rgb(190, 150, 70) },
	{ -120, rgb(70, 150, 140) },
	{ -165, rgb(80, 110, 190) },
	{ -205, rgb(120, 90, 190) },
	{ -1000, rgb(170, 70, 80) },
}
local function caveColour(y: number): Color3
	for i, band in DEPTH_BANDS do
		if y > band[1] then
			if i == 1 then
				return band[2]
			end
			-- blend a little towards the band above near the boundary
			local above = DEPTH_BANDS[i - 1]
			local t = math.clamp((y - band[1]) / (above[1] - band[1]), 0, 1)
			return band[2]:Lerp(above[2], t * 0.35)
		end
	end
	return DEPTH_BANDS[#DEPTH_BANDS][2]
end

-- Each tunnel and room is drawn twice: a dark rim underneath (ZIndex 1) and the
-- lit floor on top (ZIndex 2), so overlapping passages merge into one clean cave
-- shape with an outline, instead of a pile of separate blobs.
local RIM = 3 -- studs of outline
local function capsule(pos: Vector2, length: number, width: number, rot: number, colour: Color3, z: number): Frame
	return new("Frame", {
		Parent = caveWorld,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(pos.X * CAVE_ZOOM, pos.Y * CAVE_ZOOM),
		Size = UDim2.fromOffset((length + width) * CAVE_ZOOM, width * CAVE_ZOOM),
		Rotation = rot,
		BackgroundColor3 = colour,
		BorderSizePixel = 0,
		ZIndex = z,
	}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
end

local function segmentFrame(s)
	local mid = (s.a + s.b) / 2
	local d = s.b - s.a
	local rot = math.deg(math.atan2(d.Y, d.X))
	local col = caveColour(s.y)
	s.rim = capsule(mid, d.Magnitude, s.r * 2 + RIM * 2, rot, rgb(240, 230, 200), 1)
	s.frame = capsule(mid, d.Magnitude, s.r * 2, rot, col, 2)
end

local function roomFrame(rm)
	local col = caveColour(rm.y)
	rm.rim = capsule(rm.p, 0, rm.r * 2 + RIM * 2, 0, rgb(240, 230, 200), 1)
	rm.frame = capsule(rm.p, 0, rm.r * 2, 0, col, 2)
end

-- Light up whatever is close to you, and fade out what's far above or below.
local function reveal(pos: Vector3)
	local here = Vector2.new(pos.X, pos.Z)
	for _, s in segments do
		if not s.frame then
			local ab = s.b - s.a
			local t = if ab.Magnitude > 0 then math.clamp((here - s.a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
			local nearest = s.a + ab * t
			if (nearest - here).Magnitude < REVEAL and math.abs(s.y - pos.Y) < REVEAL then
				segmentFrame(s)
			end
		end
		if s.frame then
			-- Your own level stands out with a pale outline; other levels sink back.
			local off = math.abs(s.y - pos.Y) > SHOW_DEPTH
			s.frame.BackgroundTransparency = if off then 0.8 else 0
			s.rim.BackgroundTransparency = if off then 1 else 0.15
		end
	end
	for _, rm in rooms do
		if not rm.frame and (rm.p - here).Magnitude < REVEAL + rm.r and math.abs(rm.y - pos.Y) < REVEAL then
			roomFrame(rm)
		end
		if rm.frame then
			local off = math.abs(rm.y - pos.Y) > SHOW_DEPTH
			rm.frame.BackgroundTransparency = if off then 0.8 else 0
			rm.rim.BackgroundTransparency = if off then 1 else 0.15
		end
	end
end

-- Cave map icons. Boss lairs always show (pinned to the edge of the map when they're
-- off it, with how far down they are), so players can find them; gates, the Maw and
-- ways out show once you've been near them.
local MARK_STYLE = {
	boss = { colour = rgb(200, 50, 46), size = 22 },
	gate = { colour = rgb(214, 140, 52), size = 18 },
	maw = { colour = rgb(150, 90, 220), size = 20 },
	exit = { colour = rgb(88, 186, 74), size = 16 },
}
placeMarks = function(pos: Vector3)
	local half = SIZE / 2
	for _, mk in marks do
		local style = MARK_STYLE[mk.kind] or MARK_STYLE.exit
		local seen = mk.kind == "boss" or mk.seen
		if not seen and (Vector2.new(mk.p.X - pos.X, mk.p.Z - pos.Z)).Magnitude < REVEAL * 1.3 and math.abs(mk.p.Y - pos.Y) < REVEAL then
			mk.seen = true
			seen = true
		end
		if not seen then
			continue
		end
		if not mk.icon then
			local icon = Glyphs.holder({ Parent = markLayer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(style.size, style.size), ZIndex = 7 })
			if mk.kind == "boss" then
				Glyphs.skull(icon)
			elseif mk.kind == "gate" then
				Glyphs.gate(icon, style.colour)
			elseif mk.kind == "maw" then
				Glyphs.ring(icon, style.colour)
			else
				Glyphs.chevron(icon, style.colour)
			end
			if mk.kind == "boss" then
				mk.tag = new("TextLabel", { Parent = markLayer, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(110, 14), BackgroundTransparency = 1, Text = mk.label, TextColor3 = rgb(255, 220, 210), TextStrokeTransparency = 0.2, TextSize = 12, FontFace = UIKit.FontFace, ZIndex = 8 })
			end
			mk.icon = icon
		end
		local d = Vector2.new(mk.p.X - viewCentre.X, mk.p.Z - viewCentre.Z) * CAVE_ZOOM * zoom
		local edge = half - style.size / 2 - 4
		local pinned = d.Magnitude > edge
		if pinned then
			d = d.Unit * edge
		end
		mk.icon.Position = UDim2.fromOffset(half + d.X, half + d.Y)
		mk.icon.Size = UDim2.fromOffset(if pinned then style.size * 0.8 else style.size, if pinned then style.size * 0.8 else style.size)
		if mk.tag then
			mk.tag.Visible = not pinned
			mk.tag.Position = UDim2.fromOffset(half + d.X, half + d.Y + style.size / 2)
			local below = math.floor(pos.Y - mk.p.Y)
			mk.tag.Text = mk.label .. (if math.abs(below) > 15 then "  " .. math.abs(below) .. (if below > 0 then " down" else " up") else "")
		end
	end
end

local function depthName(y: number): string
	if y > -45 then
		return "Upper Caves"
	elseif y > -80 then
		return "Lower Caves"
	elseif y > -150 then
		return "Deep Network"
	elseif y > -180 then
		return "The Maw"
	end
	return "Boss Lairs"
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = true

local function isUnderground(pos: Vector3): boolean
	if pos.Y > 0 then
		local up = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, 160, 0), params)
		return up ~= nil and pos.Y < (up.Position.Y - 12)
	end
	local up = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, 200, 0), params)
	return up ~= nil
end

-- The dive: zoom in hard, a ripple, black, then the other layer zooms out into place.
local function dive(down: boolean)
	diving = true
	local from = if down then surfaceLayer else caveLayer
	local to = if down then caveLayer else surfaceLayer
	local fromScale = from:FindFirstChild("Zoom") :: UIScale
	local toScale = to:FindFirstChild("Zoom") :: UIScale
	ripple.Size = UDim2.fromOffset(10, 10)
	ripple.Visible = true
	local stroke = ripple:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Transparency = 0
	TweenService:Create(ripple, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(SIZE * 1.4, SIZE * 1.4) }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.6), { Transparency = 1 }):Play()
	TweenService:Create(fromScale, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = if down then 3 else 0.4 }):Play()
	TweenService:Create(darkness, TweenInfo.new(0.45), { BackgroundTransparency = 0 }):Play()
	task.wait(0.45)
	from.Visible = false
	to.Visible = true
	toScale.Scale = if down then 0.4 else 3
	TweenService:Create(toScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(darkness, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	depthLabel.Visible = down
	task.wait(0.5)
	fromScale.Scale = 1
	ripple.Visible = false
	diving = false
end

-- Big map, pings and notes ------------------------------------------------------------

local PING_LIFE = 45 -- seconds a ping stays up
local MAX_NOTES = 20
type Ping = { p: Vector3, from: string, colour: Color3, born: number, dot: Frame, tag: TextLabel, beacon: BasePart? }
type Note = { p: Vector3, text: string, dot: Frame?, tag: TextLabel? }
local pings: { Ping } = {}
local notes: { Note } = {}
local ownLayer: Frame

-- Map pixels per stud right now (surface or caves).
local function studScale(): number
	return (if underground then CAVE_ZOOM else SURFACE_PX / cell) * zoom
end

-- Where a world point sits on the map, from its top-left corner.
local function toMap(p: Vector3): Vector2
	return Vector2.new(SIZE / 2 + (p.X - viewCentre.X) * studScale(), SIZE / 2 + (p.Z - viewCentre.Z) * studScale())
end

-- The world point under a spot on the map (map pixels from its top-left corner).
local function toWorld(m: Vector2): Vector3
	local s = studScale()
	return Vector3.new(viewCentre.X + (m.X - SIZE / 2) / s, 0, viewCentre.Z + (m.Y - SIZE / 2) / s)
end

local function groundY(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 700, z), Vector3.new(0, -1400, 0))
	return if hit then hit.Position.Y else 0
end

-- A beacon in the world: a tall soft beam with the pinger's name and the distance.
local function beacon(p: Vector3, from: string, colour: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = "MapPing"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = Vector3.new(p.X, groundY(p.X, p.Z) + 1, p.Z)
	local a0 = Instance.new("Attachment")
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 90, 0)
	a1.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Color = ColorSequence.new(colour)
	beam.LightEmission, beam.LightInfluence, beam.FaceCamera = 1, 0, true
	beam.Width0, beam.Width1 = 2, 0.6
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	beam.Parent = part
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 36)
	gui.StudsOffset = Vector3.new(0, 7, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = part
	local text = UIKit.label({ Parent = gui, Size = UDim2.fromScale(1, 1), Text = from, TextScaled = false, TextSize = 15, TextColor3 = colour:Lerp(Color3.new(1, 1, 1), 0.45) })
	task.spawn(function()
		while part.Parent do
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				text.Text = from .. "  ·  " .. math.floor((hrp.Position - part.Position).Magnitude) .. "m"
			end
			task.wait(0.25)
		end
	end)
	part.Parent = workspace
	return part
end

local function addPing(from: string, p: Vector3, colour: Color3)
	local dot = Glyphs.holder({ Parent = ownLayer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 12 })
	Glyphs.ring(dot, colour)
	local tag = new("TextLabel", { Parent = ownLayer, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(120, 14), BackgroundTransparency = 1, FontFace = UIKit.FontFace, Text = from, TextSize = 11, TextColor3 = colour:Lerp(rgb(255, 255, 255), 0.4), TextStrokeTransparency = 0.2, ZIndex = 12 })
	table.insert(pings, { p = p, from = from, colour = colour, born = os.clock(), dot = dot, tag = tag, beacon = beacon(p, from, colour) })
end

local function drawNote(n: Note)
	n.dot = Glyphs.holder({ Parent = ownLayer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), ZIndex = 11 })
	Glyphs.sack(n.dot :: Frame, rgb(250, 236, 170))
	n.tag = new("TextLabel", { Parent = ownLayer, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(150, 14), BackgroundTransparency = 1, FontFace = UIKit.FontFace, Text = n.text, TextSize = 12, TextColor3 = rgb(255, 246, 200), TextStrokeTransparency = 0.2, ZIndex = 11 })
end

local function clearNotes()
	for _, n in notes do
		if n.dot then
			n.dot:Destroy()
		end
		if n.tag then
			n.tag:Destroy()
		end
	end
	notes = {}
end

-- Notes come back from the server as "x;z;text|x;z;text" (already filtered).
local function loadNotes(text: string?)
	clearNotes()
	for chunk in string.gmatch(text or "", "[^|]+") do
		local bits = string.split(chunk, ";")
		local x, z = tonumber(bits[1]), tonumber(bits[2])
		if x and z and bits[3] and bits[3] ~= "" then
			local n: Note = { p = Vector3.new(x, 0, z), text = bits[3] }
			drawNote(n)
			table.insert(notes, n)
		end
	end
end

local function sendNotes()
	local parts = {}
	for _, n in notes do
		table.insert(parts, string.format("%d;%d;%s", math.floor(n.p.X), math.floor(n.p.Z), n.text))
	end
	Remotes.MapNotes:FireServer(table.concat(parts, "|"))
end

-- Every frame: pings and notes follow the map; old pings fade away.
function Minimap.placeOwn()
	if not ownLayer then
		return
	end
	local now = os.clock()
	for i = #pings, 1, -1 do
		local pg = pings[i]
		local age = now - pg.born
		if age > PING_LIFE then
			pg.dot:Destroy()
			pg.tag:Destroy()
			if pg.beacon then
				pg.beacon:Destroy()
			end
			table.remove(pings, i)
			continue
		end
		local m = toMap(pg.p)
		local d = m - Vector2.new(SIZE / 2, SIZE / 2)
		local rim = SIZE / 2 - 10
		local inside = math.abs(d.X) < rim and math.abs(d.Y) < rim
		if not inside then
			d = d * (rim / math.max(math.abs(d.X), math.abs(d.Y)))
		end
		local pulse = 16 + 6 * math.abs(math.sin(age * 4))
		pg.dot.Size = UDim2.fromOffset(pulse, pulse)
		pg.dot.Position = UDim2.fromOffset(SIZE / 2 + d.X, SIZE / 2 + d.Y)
		pg.tag.Visible = inside
		pg.tag.Position = UDim2.fromOffset(SIZE / 2 + d.X, SIZE / 2 + d.Y + 10)
	end
	for _, n in notes do
		local m = toMap(n.p)
		local inside = m.X > 4 and m.Y > 4 and m.X < SIZE - 4 and m.Y < SIZE - 4
		if n.dot and n.tag then
			n.dot.Visible, n.tag.Visible = inside, inside and (big or zoom >= 1)
			n.dot.Position = UDim2.fromOffset(m.X, m.Y)
			n.tag.Position = UDim2.fromOffset(m.X, m.Y + 7)
		end
	end
end

function Minimap.initBig(parent: ScreenGui, frame: Frame, light: Frame)
	-- Input positions count the top bar; this HUD's positions don't (IgnoreGuiInset off).
	local GuiService = game:GetService("GuiService")
	local function guiPoint(input: InputObject): Vector2
		local p = Vector2.new(input.Position.X, input.Position.Y)
		return if parent.IgnoreGuiInset then p else p - GuiService:GetGuiInset()
	end
	-- The HUD is scaled to the screen (UIScale): screen pixels per map unit.
	local function uiScale(): number
		local k = root.AbsoluteSize.X / SIZE
		return if k > 0.05 then k else 1
	end
	ownLayer = new("Frame", { Parent = root, Name = "Own", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 11 })
	-- A dark wash behind the big map (it takes no clicks: a tap outside the map closes it).
	local backdrop = new("Frame", { Parent = parent, Name = "MapBackdrop", Size = UDim2.new(1, 0, 1, 60), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.45, Active = false, Visible = false, ZIndex = 0 })
	local closeBig = new("TextButton", { Parent = frame, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 52), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 0.35, Text = "[ ]", TextColor3 = rgb(255, 250, 235), TextSize = 12, FontFace = UIKit.FontFace, ZIndex = 12 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 5) }),
	})
	local hint = UIKit.label({ Parent = frame, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Size = UDim2.new(1, 0, 0, 18), Text = "Drag to look around  ·  tap a spot to ping or leave a note", TextScaled = false, TextSize = 15, Visible = false })
	local recentre = new("TextButton", { Parent = frame, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -4), Size = UDim2.fromOffset(84, 24), BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 0.25, Text = "Back to me", TextColor3 = rgb(255, 250, 235), TextSize = 14, FontFace = UIKit.FontFace, ZIndex = 12, Visible = false }, {
		new("UICorner", { CornerRadius = UDim.new(0, 5) }),
	})
	recentre.MouseButton1Click:Connect(function()
		pan = Vector2.zero
	end)

	-- The little menu for a tapped spot.
	local menu = new("Frame", { Parent = frame, Size = UDim2.fromOffset(150, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 0.1, Visible = false, ZIndex = 20 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 6) }),
		new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		new("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5), PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) }),
	})
	local menuAt = Vector3.zero
	local menuNote: Note? = nil
	local function menuButton(order: number, text: string, colour: Color3): TextButton
		return new("TextButton", { Parent = menu, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = colour, Text = text, TextColor3 = rgb(255, 250, 235), TextSize = 15, FontFace = UIKit.FontFace, ZIndex = 21 }, {
			new("UICorner", { CornerRadius = UDim.new(0, 5) }),
		})
	end
	local pingButton = menuButton(1, "Ping here", rgb(70, 130, 190))
	local noteBox = new("TextBox", { Parent = menu, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = rgb(250, 244, 226), PlaceholderText = "Write a note...", Text = "", ClearTextOnFocus = false, TextColor3 = rgb(40, 30, 20), TextSize = 14, FontFace = UIKit.FontFace, ZIndex = 21 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 5) }),
	})
	local noteButton = menuButton(3, "Save note", rgb(120, 150, 70))
	local removeButton = menuButton(4, "Remove note", rgb(170, 70, 60))
	local cancelButton = menuButton(5, "Cancel", rgb(90, 80, 70))
	local function closeMenu()
		menu.Visible = false
		menuNote = nil
	end
	local function openMenu(at: Vector2)
		menuAt = toWorld(at)
		menuNote = nil
		local s = studScale()
		for _, n in notes do
			if (Vector2.new(n.p.X - menuAt.X, n.p.Z - menuAt.Z) * s).Magnitude < 14 then
				menuNote = n
				break
			end
		end
		noteBox.Text = if menuNote then menuNote.text else ""
		removeButton.Visible = menuNote ~= nil
		noteButton.Text = if menuNote then "Change note" else "Save note"
		menu.Position = UDim2.fromOffset(math.clamp(at.X + 8, 4, SIZE - 154), math.clamp(at.Y - 20, 4, SIZE - 170))
		menu.Visible = true
	end
	pingButton.MouseButton1Click:Connect(function()
		Remotes.MapPing:FireServer(menuAt.X, menuAt.Z)
		closeMenu()
	end)
	noteButton.MouseButton1Click:Connect(function()
		local text = string.sub((string.gsub(noteBox.Text, "[|;\n]", " ")), 1, 40)
		if string.match(text, "%S") then
			if menuNote then
				menuNote.text = text
			elseif #notes < MAX_NOTES then
				local n: Note = { p = Vector3.new(math.floor(menuAt.X), 0, math.floor(menuAt.Z)), text = text }
				drawNote(n)
				table.insert(notes, n)
			end
			sendNotes()
		end
		closeMenu()
	end)
	removeButton.MouseButton1Click:Connect(function()
		local gone = menuNote
		if gone then
			local i = table.find(notes, gone)
			if i then
				table.remove(notes, i)
			end
			if gone.dot then
				gone.dot:Destroy()
			end
			if gone.tag then
				gone.tag:Destroy()
			end
			sendNotes()
		end
		closeMenu()
	end)
	cancelButton.MouseButton1Click:Connect(closeMenu)

	-- Open big / back to the corner.
	local smallAnchor, smallPos = frame.AnchorPoint, frame.Position
	local function setBig(on: boolean)
		if on and not big then
			-- Remember where the corner map sits (phones move it top right).
			smallAnchor, smallPos = frame.AnchorPoint, frame.Position
		end
		big = on
		closeMenu()
		pan = Vector2.zero
		local view = workspace.CurrentCamera.ViewportSize
		local k = uiScale()
		SIZE = if on then math.floor(math.min(view.X, view.Y) * 0.82 / k) else SMALL
		frame.Size = UDim2.fromOffset(SIZE, SIZE)
		root.Size = UDim2.fromOffset(SIZE, SIZE)
		light.Size = UDim2.fromOffset(SIZE * 0.82, SIZE * 0.82)
		depthLabel.Size = UDim2.fromOffset(SIZE, 18)
		frame.AnchorPoint = if on then Vector2.new(0.5, 0.5) else smallAnchor
		frame.Position = if on then UDim2.new(0.5, 0, 0.5, -10) else smallPos
		frame.ZIndex = if on then 50 else 1
		backdrop.Visible = on
		hint.Visible = on
		recentre.Visible = on
		closeBig.Text = if on then "X" else "[ ]"
	end
	Minimap.setBig = setBig
	Minimap.isBig = function()
		return big
	end
	closeBig.MouseButton1Click:Connect(function()
		setBig(not big)
	end)
	UserInputService.InputBegan:Connect(function(input)
		if not big then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			setBig(false)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local at = (guiPoint(input) - frame.AbsolutePosition) / uiScale()
			if at.X < -4 or at.Y < -4 or at.X > SIZE + 4 or at.Y > SIZE + 30 then
				setBig(false)
			end
		end
	end)

	-- Drag to pan (big only), tap to open big or drop a pin.
	local downAt: Vector2? = nil
	local dragging = false
	local touches = 0
	root.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if input.UserInputType == Enum.UserInputType.Touch then
				touches += 1
			end
			downAt = guiPoint(input)
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not downAt or touches > 1 then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local now = guiPoint(input)
			if not dragging and (now - (downAt :: Vector2)).Magnitude > 8 then
				dragging = true
				closeMenu()
			end
			if dragging and big then
				local delta = Vector2.new(input.Delta.X, input.Delta.Y)
				if input.UserInputType == Enum.UserInputType.Touch and delta.Magnitude == 0 then
					delta = now - (downAt :: Vector2)
					downAt = now
				end
				pan -= delta / uiScale() / studScale()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			touches = math.max(0, touches - 1)
		end
		if not downAt or (input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch) then
			return
		end
		local start = downAt :: Vector2
		downAt = nil
		if dragging then
			dragging = false
			return
		end
		local at = (start - root.AbsolutePosition) / uiScale()
		if at.X < 0 or at.Y < 0 or at.X > SIZE or at.Y > SIZE then
			return
		end
		if not big then
			setBig(true)
		elseif not menu.Visible then
			openMenu(at)
		end
	end)
	-- Pinch to zoom on the big map.
	local pinchBase = 1
	UserInputService.TouchPinch:Connect(function(_, scale, _, state)
		if not big then
			return
		end
		if state == Enum.UserInputState.Begin then
			pinchBase = 1
		end
		if scale / pinchBase > 1.3 then
			zoomIndex = math.min(zoomIndex + 1, #ZOOMS)
			pinchBase = scale
		elseif scale / pinchBase < 0.77 then
			zoomIndex = math.max(zoomIndex - 1, 1)
			pinchBase = scale
		end
	end)

	-- Pings from you and your tribe; your saved notes.
	Remotes.MapPing.OnClientEvent:Connect(function(from: string, x: number, z: number, colour: Color3?)
		addPing(from, Vector3.new(x, 0, z), colour or rgb(255, 214, 90))
	end)
	Remotes.MapNotes.OnClientEvent:Connect(loadNotes)
	player:GetAttributeChangedSignal("MapNotes"):Connect(function()
		loadNotes(player:GetAttribute("MapNotes") :: string?)
	end)
	loadNotes(player:GetAttribute("MapNotes") :: string?)
end

local function layer(name: string): (Frame, Frame)
	local l = new("Frame", { Parent = root, Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true }, {
		new("UIScale", { Name = "Zoom", Scale = 1 }),
	})
	local world = new("Frame", { Parent = l, Name = "World", BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1) }, {
		new("UIScale", { Name = "MapZoom", Scale = 1 }),
	})
	return l, world
end

function Minimap.init(parent: ScreenGui)
	-- A plain square: no rim, no rounded corners, just the map.
	local frame = new("Frame", { Parent = parent, Name = "Minimap", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12), Size = UDim2.fromOffset(SIZE, SIZE), BackgroundTransparency = 1 })
	root = new("Frame", { Parent = frame, Size = UDim2.fromOffset(SIZE, SIZE), BackgroundColor3 = SEA, BorderSizePixel = 0, ClipsDescendants = true, Active = true })
	-- A thin dark frame round the map so it sits on the screen like a chart.
	new("UIStroke", { Parent = frame, Color = rgb(40, 30, 20), Thickness = 3, Transparency = 0.15 })
	new("Frame", { Parent = frame, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		new("UIStroke", { Color = rgb(236, 224, 190), Thickness = 1, Transparency = 0.5 }),
	})
	local function setZoom(step: number)
		zoomIndex = math.clamp(zoomIndex + step, 1, #ZOOMS)
	end
	root.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			setZoom(if input.Position.Z > 0 then 1 else -1)
		end
	end)
	for i, sign in { "+", "-" } do
		local b = new("TextButton", { Parent = frame, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4 + (i - 1) * 24), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 0.35, Text = sign, TextColor3 = rgb(255, 250, 235), TextSize = 18, FontFace = UIKit.FontFace, ZIndex = 12 }, {
			new("UICorner", { CornerRadius = UDim.new(0, 5) }),
		})
		b.MouseButton1Click:Connect(function()
			setZoom(if sign == "+" then 1 else -1)
		end)
	end
	-- Hide the map (button or M) and bring it back from the small tab left in its place.
	local hidden = false
	local tab = new("TextButton", { Parent = parent, Name = "MapTab", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12), Size = UDim2.fromOffset(74, 26), BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 0.25, Text = "Map  [M]", TextColor3 = rgb(255, 250, 235), TextSize = 15, FontFace = UIKit.FontFace, Visible = false }, {
		new("UICorner", { CornerRadius = UDim.new(0, 6) }),
		new("UIStroke", { Color = rgb(236, 224, 190), Thickness = 1, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	local function setHidden(h: boolean)
		hidden = h
		tab.Visible = h
	end
	Minimap.setHidden = setHidden
	Minimap.isHidden = function()
		return hidden
	end
	local hide = new("TextButton", { Parent = frame, Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 0.35, Text = "×", TextColor3 = rgb(255, 250, 235), TextSize = 18, FontFace = UIKit.FontFace, ZIndex = 12 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 5) }),
	})
	hide.MouseButton1Click:Connect(function()
		setHidden(true)
	end)
	tab.MouseButton1Click:Connect(function()
		setHidden(false)
	end)
	game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.M then
			setHidden(not hidden)
		end
	end)
	-- North marker on the top edge.
	new("TextLabel", { Parent = frame, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, Text = "N", TextColor3 = rgb(255, 250, 235), TextSize = 14, FontFace = UIKit.FontFace, TextStrokeTransparency = 0.2, ZIndex = 12 })
	surfaceLayer, surfaceWorld = layer("Surface")
	caveLayer, caveWorld = layer("Caves")
	caveLayer.BackgroundColor3 = rgb(14, 12, 18)
	caveLayer.BackgroundTransparency = 0
	caveLayer.Visible = false

	-- The flashlight: soft dark rings round the edge of the cave map.
	local light = new("Frame", { Parent = caveLayer, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(SIZE * 0.82, SIZE * 0.82), BackgroundTransparency = 1, ZIndex = 5 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	for k = 1, 6 do
		local ring = new("Frame", { Parent = light, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, k * 12, 1, k * 12), BackgroundTransparency = 1, ZIndex = 5 }, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		new("UIStroke", { Parent = ring, Color = rgb(6, 5, 8), Thickness = 5, Transparency = 0.94 - k * 0.1 })
	end
	local outer = new("Frame", { Parent = light, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 84, 1, 84), BackgroundTransparency = 1, ZIndex = 5 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	new("UIStroke", { Parent = outer, Color = rgb(6, 5, 8), Thickness = 160, Transparency = 0 })

	-- Icons over the cave map (above the flashlight ring), placed every frame.
	markLayer = new("Frame", { Parent = caveLayer, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 })

	darkness = new("Frame", { Parent = root, Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(6, 8, 14), BackgroundTransparency = 1, ZIndex = 8 })
	ripple = new("Frame", { Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = 9 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		new("UIStroke", { Color = rgb(170, 220, 255), Thickness = 3 }),
	})
	arrow = Glyphs.holder({ Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 10 })
	Glyphs.chevron(arrow, C.star)
	depthLabel = UIKit.label({ Parent = frame, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.fromOffset(SIZE, 18), Text = "", TextScaled = false, TextSize = 15, Visible = false })

	Minimap.initBig(parent, frame, light)

	task.spawn(function()
		local data = ReplicatedStorage:WaitForChild("MapData", 600)
		if not data then
			return
		end
		drawLand(data)
		drawPlaces(data:WaitForChild("Places") :: StringValue)
		task.spawn(drawMerchant)
		loadCaves(data)
	end)

	local check = 0
	RunService.RenderStepped:Connect(function(dt)
		-- The inventory's craft panel sits where the map is: step aside while it's open.
		local inventory = parent:FindFirstChild("Inventory") :: Frame?
		frame.Visible = not hidden and not (inventory and inventory.Visible) and not parent:GetAttribute("Minimised")
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return
		end
		local pos = hrp.Position
		local target = ZOOMS[zoomIndex]
		if math.abs(target - zoom) > 0.001 then
			zoom += (target - zoom) * math.min(1, dt * 10)
			for _, sc in pinned do
				sc.Scale = 1 / zoom
			end
		end
		;(surfaceWorld:FindFirstChild("MapZoom") :: UIScale).Scale = zoom
		;(caveWorld:FindFirstChild("MapZoom") :: UIScale).Scale = zoom
		if not big then
			pan = Vector2.zero
		end
		viewCentre = Vector3.new(pos.X + pan.X, pos.Y, pos.Z + pan.Y)
		local p = surfacePixel(viewCentre.X, viewCentre.Z)
		surfaceWorld.Position = UDim2.fromOffset(SIZE / 2 - p.X * zoom, SIZE / 2 - p.Y * zoom)
		caveWorld.Position = UDim2.fromOffset(SIZE / 2 - viewCentre.X * CAVE_ZOOM * zoom, SIZE / 2 - viewCentre.Z * CAVE_ZOOM * zoom)
		local look = workspace.CurrentCamera.CFrame.LookVector
		arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
		-- You, wherever the view has been dragged to (kept on the rim when off the map).
		local me = Vector2.new(-pan.X, -pan.Y) * (if underground then CAVE_ZOOM else SURFACE_PX / cell) * zoom
		local rim = SIZE / 2 - 10
		if me.Magnitude > rim then
			me = me.Unit * rim
		end
		arrow.Position = UDim2.new(0.5, me.X, 0.5, me.Y)
		Minimap.placeOwn()

		check += dt
		if check > 0.25 then
			check = 0
			local below = isUnderground(pos)
			if below ~= underground and not diving then
				underground = below
				task.spawn(dive, below)
			end
			if underground then
				reveal(pos)
				placeMarks(pos)
				depthLabel.Text = depthName(pos.Y) .. "  ·  " .. math.floor(-pos.Y) .. " down"
			end
		end
	end)
end

return Minimap
