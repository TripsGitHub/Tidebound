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
--   note  your own label on the map with an icon and colour, saved with your data
--         (Remotes.MapNotes; the server filters the text). Tap a note to open it:
--         the whole text, Edit (text, icon, colour), Move, Ping, Delete.
-- Drag with the left or right mouse button, or hold and drag a finger, to look around.
-- Close it with the X, Escape, or a tap outside it.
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
local hideButton: TextButton? = nil -- the corner map's hide button (put away while big)
local zoomButtons: { TextButton } = {} -- + and -
local frameShown = false -- the map is on screen this frame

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
	-- Shared with the place picker (PlacePicker.lua): the land picture and where it sits.
	Minimap.land = { x0 = x0, z0 = z0, cell = cell, cols = cols, rows = nrows, content = nil :: Content? }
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
		Minimap.land.content = Content.fromObject(image)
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

-- World-event pins (ReplicatedStorage.EventMarks, made by the server's Events.lua):
-- a meteor shows as a glowing meteor icon with rings pulsing out of it, and stays on
-- the edge of the map pointing the way when it's off the map.
local EVENT_STYLE = {
	meteor = { colour = rgb(150, 120, 255), glyph = "☄", size = 20 },
}
local eventPins: { [Instance]: { icon: Frame, rings: { Frame }, tag: TextLabel } } = {}
local eventLayer: Frame

local function addEventPin(v: Instance)
	if not v:IsA("Vector3Value") or eventPins[v] then
		return
	end
	local style = EVENT_STYLE[v:GetAttribute("Kind") or ""] or EVENT_STYLE.meteor
	local rings = {}
	for _ = 1, 2 do
		table.insert(rings, new("Frame", { Parent = eventLayer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(style.size, style.size), BackgroundTransparency = 1, ZIndex = 6 }, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			new("UIStroke", { Color = style.colour, Thickness = 2 }),
		}))
	end
	local icon = new("Frame", { Parent = eventLayer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(style.size, style.size), BackgroundColor3 = style.colour, ZIndex = 7 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		new("UIStroke", { Color = rgb(240, 236, 255), Thickness = 1.5 }),
		new("UIScale", { Name = "Pulse", Scale = 1 }),
	})
	new("TextLabel", { Parent = icon, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = style.glyph, TextColor3 = rgb(255, 255, 255), TextScaled = true, FontFace = UIKit.FontFace, ZIndex = 8 })
	local tag = new("TextLabel", { Parent = eventLayer, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(120, 14), BackgroundTransparency = 1, FontFace = UIKit.FontFace, Text = "Meteor", TextSize = 11, TextColor3 = rgb(226, 214, 255), TextStrokeTransparency = 0.2, ZIndex = 8 })
	eventPins[v] = { icon = icon, rings = rings, tag = tag }
	v.AncestryChanged:Connect(function()
		if not v:IsDescendantOf(game) and eventPins[v] then
			local pin = eventPins[v]
			pin.icon:Destroy()
			pin.tag:Destroy()
			for _, r in pin.rings do
				r:Destroy()
			end
			eventPins[v] = nil
		end
	end)
end

local function watchEventMarks()
	local folder = ReplicatedStorage:WaitForChild("EventMarks", math.huge)
	if not folder then
		return
	end
	for _, v in folder:GetChildren() do
		addEventPin(v)
	end
	folder.ChildAdded:Connect(addEventPin)
end

-- Every frame: place the pins round you (scaled with the zoom) and pulse them.
local function placeEventPins(pos: Vector3)
	local half = SIZE / 2
	local me = surfacePixel(pos.X, pos.Z)
	local now = os.clock()
	for v, pin in eventPins do
		local at = (v :: Vector3Value).Value
		local style = EVENT_STYLE[v:GetAttribute("Kind") or ""] or EVENT_STYLE.meteor
		local d = (surfacePixel(at.X, at.Z) - me) * zoom
		local edge = half - style.size / 2 - 4
		local off = d.Magnitude > edge
		if off then
			d = d.Unit * edge
		end
		local p = UDim2.fromOffset(half + d.X, half + d.Y)
		pin.icon.Position = p
		pin.icon.BackgroundTransparency = if off then 0.2 else 0
		;(pin.icon:FindFirstChild("Pulse") :: UIScale).Scale = 1 + 0.12 * math.sin(now * 6)
		for i, ring in pin.rings do
			local t = (now * 0.8 + (i - 1) * 0.5) % 1
			local s = style.size * (1 + t * 2.2)
			ring.Position = p
			ring.Size = UDim2.fromOffset(s, s)
			;(ring:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 0.1 + t * 0.9
		end
		pin.tag.Visible = not off
		pin.tag.Position = UDim2.fromOffset(half + d.X, half + d.Y + style.size / 2 + 1)
		local label = v:GetAttribute("Label")
		pin.tag.Text = if label and label ~= "" then "Meteor · " .. label else "Meteor"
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

local GuiService = game:GetService("GuiService")
local PING_LIFE = 45 -- seconds a ping stays up
local MAX_NOTES = 20
local MAX_TEXT = 120 -- characters in a note (the server cuts to the same)
local SHORT_TEXT = 16 -- characters shown on the map before a note is opened
-- Icons a note can wear (the key is what's saved).
local NOTE_ICONS = {
	{ key = "pin", draw = Glyphs.ring },
	{ key = "star", draw = Glyphs.star },
	{ key = "home", draw = Glyphs.house },
	{ key = "fight", draw = Glyphs.swords },
	{ key = "danger", draw = Glyphs.skull },
	{ key = "loot", draw = Glyphs.sack },
	{ key = "ore", draw = Glyphs.gem },
	{ key = "flag", draw = Glyphs.flag },
}
local NOTE_COLOURS = { rgb(250, 236, 170), rgb(240, 196, 70), rgb(232, 110, 90), rgb(120, 190, 240), rgb(140, 205, 110), rgb(200, 150, 230) }
local function iconDraw(key: string): (GuiObject, Color3) -> ()
	for _, ic in NOTE_ICONS do
		if ic.key == key then
			return ic.draw
		end
	end
	return Glyphs.ring
end

type Ping = { p: Vector3, from: string, colour: Color3, born: number, dot: Frame, tag: TextLabel, beacon: BasePart? }
type Note = { p: Vector3, text: string, icon: string, colour: number, dot: Frame?, tag: TextLabel? }
local pings: { Ping } = {}
local notes: { Note } = {}
local ownLayer: Frame
local openNote: Note? = nil -- the note whose card is open (its label stays expanded)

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

-- The HUD is scaled to the screen (UIScale): screen pixels per map unit.
local function uiScale(): number
	local k = root.AbsoluteSize.X / SIZE
	return if k > 0.05 then k else 1
end

-- Where the pointer is, in the same space as AbsolutePosition (below the top bar).
-- InputObject.Position already leaves the top bar out; the old code took the inset
-- off a second time, so every ping and note landed north of the click (further the
-- more zoomed out). The mouse is read like UI.lua does: GetMouseLocation, which
-- counts the top bar, minus the inset. A finger uses its own touch position.
local function pointOf(input: InputObject?): Vector2
	if input and input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	return UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
end

-- A screen point (pointOf) as map pixels from the map's top-left corner.
local function mapPoint(screen: Vector2): Vector2
	return (screen - root.AbsolutePosition) / uiScale()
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

-- The first few words of a note, for the map; the whole note shows when it's opened
-- or the mouse rests on it.
local function shortText(text: string): string
	local cut = utf8.offset(text, SHORT_TEXT + 1)
	if cut and cut <= #text then
		return string.sub(text, 1, cut - 1) .. "..."
	end
	return text
end

local function noteColour(n: Note): Color3
	return NOTE_COLOURS[n.colour] or NOTE_COLOURS[1]
end

local function undrawNote(n: Note)
	if n.dot then
		n.dot:Destroy()
		n.dot = nil
	end
	if n.tag then
		n.tag:Destroy()
		n.tag = nil
	end
end

local function drawNote(n: Note)
	undrawNote(n)
	local colour = noteColour(n)
	n.dot = Glyphs.holder({ Parent = ownLayer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 11 })
	iconDraw(n.icon)(n.dot :: Frame, colour)
	n.tag = new("TextLabel", { Parent = ownLayer, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(150, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 1, FontFace = UIKit.FontFace, Text = shortText(n.text), TextWrapped = true, TextSize = 12, TextColor3 = colour:Lerp(rgb(255, 255, 255), 0.3), TextStrokeTransparency = 0.2, ZIndex = 11 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 4) }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 1), PaddingBottom = UDim.new(0, 2) }),
	})
end

local function clearNotes()
	for _, n in notes do
		undrawNote(n)
	end
	notes = {}
	openNote = nil
end

-- Notes come back from the server as "x;z;text;icon;colour|..." (already filtered).
-- Older saves have only "x;z;text": those get the pin icon in cream.
local function loadNotes(text: string?)
	clearNotes()
	for chunk in string.gmatch(text or "", "[^|]+") do
		local bits = string.split(chunk, ";")
		local x, z = tonumber(bits[1]), tonumber(bits[2])
		if x and z and bits[3] and bits[3] ~= "" then
			local n: Note = { p = Vector3.new(x, 0, z), text = bits[3], icon = bits[4] or "pin", colour = tonumber(bits[5]) or 1 }
			drawNote(n)
			table.insert(notes, n)
		end
	end
end

local function sendNotes()
	local parts = {}
	for _, n in notes do
		table.insert(parts, string.format("%d;%d;%s;%s;%d", math.floor(n.p.X), math.floor(n.p.Z), n.text, n.icon, n.colour))
	end
	Remotes.MapNotes:FireServer(table.concat(parts, "|"))
end

-- The note under a spot on the map (map pixels), if any.
local function noteAt(at: Vector2): Note?
	local best, bestD = nil, 12
	for _, n in notes do
		local d = (toMap(n.p) - at).Magnitude
		if d < bestD then
			best, bestD = n, d
		end
	end
	return best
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
	-- The mouse resting on a note opens its label out to the whole text.
	local hovered: Note? = nil
	if UserInputService.MouseEnabled and frameShown then
		hovered = noteAt(mapPoint(pointOf(nil)))
	end
	for _, n in notes do
		local m = toMap(n.p)
		local inside = m.X > 4 and m.Y > 4 and m.X < SIZE - 4 and m.Y < SIZE - 4
		local dot, tag = n.dot, n.tag
		if dot and tag then
			local full = n == hovered or n == openNote
			dot.Visible = inside
			dot.Size = if full then UDim2.fromOffset(20, 20) else UDim2.fromOffset(16, 16)
			tag.Visible = inside and (big or zoom >= 1 or full)
			tag.Text = if full then n.text else shortText(n.text)
			tag.BackgroundTransparency = if full then 0.2 else 1
			tag.ZIndex = if full then 13 else 11
			dot.Position = UDim2.fromOffset(m.X, m.Y)
			tag.Position = UDim2.fromOffset(m.X, m.Y + 9)
		end
	end
end

function Minimap.initBig(parent: ScreenGui, frame: Frame, light: Frame)
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	ownLayer = new("Frame", { Parent = root, Name = "Own", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 11 })
	-- A dark wash behind the big map (it takes no clicks: a tap outside the map closes it).
	local backdrop = new("Frame", { Parent = parent, Name = "MapBackdrop", Size = UDim2.new(1, 0, 1, 60), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.45, Active = false, Visible = false, ZIndex = 0 })
	-- One button in the top right: [ ] opens the map big, X closes it again. (The
	-- corner map's hide button is put away while the map is big, so there's one X.)
	local closeBig = new("TextButton", { Parent = frame, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 52), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 0.35, Text = "[ ]", TextColor3 = rgb(255, 250, 235), TextSize = 12, FontFace = UIKit.FontFace, ZIndex = 12 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 5) }),
	})
	local HINT = if touchOnly then "Hold and drag to look around  ·  tap a spot to ping or add a note  ·  tap a note to open it" else "Drag or right-drag to look around  ·  click a spot to ping or add a note  ·  click a note to open it"
	local hint = UIKit.label({ Parent = frame, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Size = UDim2.new(1, 0, 0, 36), Text = HINT, TextScaled = false, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 15, Visible = false })
	local recentre = new("TextButton", { Parent = frame, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -4), Size = UDim2.fromOffset(84, 24), BackgroundColor3 = rgb(40, 30, 20), BackgroundTransparency = 0.25, Text = "Back to me", TextColor3 = rgb(255, 250, 235), TextSize = 14, FontFace = UIKit.FontFace, ZIndex = 12, Visible = false }, {
		new("UICorner", { CornerRadius = UDim.new(0, 5) }),
	})
	recentre.MouseButton1Click:Connect(function()
		pan = Vector2.zero
	end)

	-- Panels over the big map: the spot menu, a note's card, the note editor.
	local function panel(name: string, width: number): Frame
		return new("Frame", { Parent = frame, Name = name, Size = UDim2.fromOffset(width, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = rgb(46, 34, 24), BackgroundTransparency = 0.05, Visible = false, ZIndex = 20, Active = true }, {
			new("UICorner", { CornerRadius = UDim.new(0, 7) }),
			new("UIStroke", { Color = rgb(236, 224, 190), Thickness = 1, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
		})
	end
	local function button(parentFrame: GuiObject, order: number, text: string, colour: Color3, size: UDim2?): TextButton
		return new("TextButton", { Parent = parentFrame, LayoutOrder = order, Size = size or UDim2.new(1, 0, 0, 28), BackgroundColor3 = colour, AutoButtonColor = true, Text = text, TextColor3 = rgb(255, 250, 235), TextSize = 15, FontFace = UIKit.FontFace, ZIndex = 21 }, {
			new("UICorner", { CornerRadius = UDim.new(0, 5) }),
			new("UIStroke", { Color = rgb(30, 22, 14), Thickness = 1, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
	end
	local function row(parentFrame: GuiObject, order: number, height: number, columns: number): Frame
		return new("Frame", { Parent = parentFrame, LayoutOrder = order, Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1, ZIndex = 21 }, {
			new("UIGridLayout", { CellSize = UDim2.new(1 / columns, -4 * (columns - 1) / columns, 1, 0), CellPadding = UDim2.fromOffset(4, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
	end
	local BLUE, GREEN, RED, GREY, WOOD = rgb(70, 130, 190), rgb(110, 145, 65), rgb(170, 70, 60), rgb(90, 80, 70), rgb(120, 86, 52)

	-- 1. A tapped empty spot: ping it or write a note there.
	local spotMenu = panel("SpotMenu", 150)
	local pingSpot = button(spotMenu, 1, "Ping here", BLUE)
	local addNote = button(spotMenu, 2, "Add note", GREEN)
	local cancelSpot = button(spotMenu, 3, "Cancel", GREY)

	-- 2. A tapped note: the whole text and what you can do with it.
	local card = panel("NoteCard", 200)
	local cardHead = new("Frame", { Parent = card, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 21 })
	local cardIcon = Glyphs.holder({ Parent = cardHead, Position = UDim2.fromOffset(0, 2), Size = UDim2.fromOffset(24, 24), ZIndex = 21 })
	local cardText = new("TextLabel", { Parent = cardHead, Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -30, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, FontFace = UIKit.FontFace, Text = "", TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 15, TextColor3 = rgb(255, 246, 214), ZIndex = 21 })
	local cardRow1 = row(card, 2, 28, 2)
	local editNote = button(cardRow1, 1, "Edit", WOOD)
	local moveNote = button(cardRow1, 2, "Move", WOOD)
	local cardRow2 = row(card, 3, 28, 2)
	local pingNote = button(cardRow2, 1, "Ping", BLUE)
	local deleteNote = button(cardRow2, 2, "Delete", RED)
	local closeCard = button(card, 4, "Close", GREY)

	-- 3. The editor: text, icon and colour.
	local editor = panel("NoteEditor", 214)
	local editTitle = UIKit.label({ Parent = editor, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), Text = "New note", TextScaled = false, TextSize = 15, ZIndex = 21 })
	local textBox = new("TextBox", { Parent = editor, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = rgb(250, 244, 226), PlaceholderText = "Write a note...", Text = "", ClearTextOnFocus = false, MultiLine = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = rgb(40, 30, 20), PlaceholderColor3 = rgb(140, 124, 100), TextSize = 14, FontFace = UIKit.FontFace, ZIndex = 21 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 5) }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingTop = UDim.new(0, 4) }),
	})
	local counter = new("TextLabel", { Parent = editor, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 1, FontFace = UIKit.FontFace, Text = "0/" .. MAX_TEXT, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = rgb(200, 188, 160), ZIndex = 21 })
	local iconRow = row(editor, 4, 64, 4)
	local colourRow = row(editor, 5, 22, #NOTE_COLOURS)
	local editRow = row(editor, 6, 28, 2)
	local saveEdit = button(editRow, 1, "Save", GREEN)
	local cancelEdit = button(editRow, 2, "Cancel", GREY)
	local deleteEdit = button(editor, 7, "Delete note", RED)

	local panels = { spotMenu, card, editor }
	local mode: string? = nil -- nil, "spot", "card", "edit" or "move"
	local spotAt = Vector3.zero -- the world point of the tapped spot
	local target: Note? = nil -- the note being looked at, edited or moved
	local draftIcon, draftColour = "pin", 1
	local iconButtons: { [string]: TextButton } = {}
	local colourButtons: { TextButton } = {}

	local function refreshPicker()
		for key, b in iconButtons do
			local on = key == draftIcon
			b.BackgroundColor3 = if on then rgb(120, 96, 60) else rgb(70, 54, 38)
			;(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = if on then 0 else 0.8
			local holder = b:FindFirstChild("Icon")
			if holder then
				holder:Destroy()
			end
			local h = Glyphs.holder({ Parent = b, Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7), SizeConstraint = Enum.SizeConstraint.RelativeYY, ZIndex = 22 })
			iconDraw(key)(h, NOTE_COLOURS[draftColour])
		end
		for i, b in colourButtons do
			(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = if i == draftColour then 0 else 0.85
		end
	end
	for i, ic in NOTE_ICONS do
		local b = new("TextButton", { Parent = iconRow, LayoutOrder = i, Text = "", AutoButtonColor = true, BackgroundColor3 = rgb(70, 54, 38), ZIndex = 21 }, {
			new("UICorner", { CornerRadius = UDim.new(0, 5) }),
			new("UIStroke", { Color = rgb(255, 236, 170), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
		iconButtons[ic.key] = b
		b.MouseButton1Click:Connect(function()
			draftIcon = ic.key
			refreshPicker()
		end)
	end
	-- Two rows of four icons.
	;(iconRow:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout).CellSize = UDim2.new(0.25, -3, 0.5, -2)
	for i, colour in NOTE_COLOURS do
		local b = new("TextButton", { Parent = colourRow, LayoutOrder = i, Text = "", AutoButtonColor = true, BackgroundColor3 = colour, ZIndex = 21 }, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			new("UIStroke", { Color = rgb(255, 255, 255), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
		colourButtons[i] = b
		b.MouseButton1Click:Connect(function()
			draftColour = i
			refreshPicker()
		end)
	end
	local colourGrid = colourRow:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	colourGrid.CellSize = UDim2.fromOffset(22, 22)
	colourGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	textBox:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = string.gsub(textBox.Text, "[|;\n\r]", " ")
		if (utf8.len(clean) or #clean) > MAX_TEXT then
			clean = string.sub(clean, 1, (utf8.offset(clean, MAX_TEXT + 1) or (MAX_TEXT + 1)) - 1)
		end
		if clean ~= textBox.Text then
			textBox.Text = clean
		end
		counter.Text = (utf8.len(clean) or #clean) .. "/" .. MAX_TEXT
	end)

	local function closePanels()
		for _, p in panels do
			p.Visible = false
		end
		if textBox:IsFocused() then
			textBox:ReleaseFocus()
		end
		mode, target, openNote = nil, nil, nil
		hint.Text = HINT
	end
	-- Show a panel next to a spot on the map, kept inside the map.
	local function show(p: Frame, at: Vector2)
		for _, other in panels do
			other.Visible = other == p
		end
		local function place()
			local h = p.AbsoluteSize.Y / uiScale()
			local w = p.Size.X.Offset
			local x = if at.X + 12 + w < SIZE - 4 then at.X + 12 else at.X - 12 - w
			p.Position = UDim2.fromOffset(math.clamp(x, 4, SIZE - w - 4), math.clamp(at.Y - 20, 4, math.max(4, SIZE - h - 4)))
		end
		place()
		p.Visible = true
		task.defer(place) -- again once its height has been worked out
	end
	local function openSpot(at: Vector2)
		mode, target, openNote = "spot", nil, nil
		spotAt = toWorld(at)
		show(spotMenu, at)
	end
	local function openCard(n: Note)
		mode, target, openNote = "card", n, n
		cardText.Text = n.text
		cardText.TextColor3 = noteColour(n):Lerp(rgb(255, 255, 255), 0.35)
		cardIcon:ClearAllChildren()
		iconDraw(n.icon)(cardIcon, noteColour(n))
		show(card, toMap(n.p))
	end
	local function openEditor(n: Note?, at: Vector2)
		mode, target, openNote = "edit", n, n
		editTitle.Text = if n then "Edit note" else "New note"
		textBox.Text = if n then n.text else ""
		draftIcon = if n then n.icon else "pin"
		draftColour = if n then n.colour else 1
		deleteEdit.Visible = n ~= nil
		refreshPicker()
		show(editor, at)
		if not touchOnly then
			textBox:CaptureFocus()
		end
	end
	local function removeNote(n: Note)
		local i = table.find(notes, n)
		if i then
			table.remove(notes, i)
		end
		undrawNote(n)
		sendNotes()
	end

	pingSpot.MouseButton1Click:Connect(function()
		Remotes.MapPing:FireServer(spotAt.X, spotAt.Z)
		closePanels()
	end)
	addNote.MouseButton1Click:Connect(function()
		if #notes >= MAX_NOTES then
			addNote.Text = "Notes full (" .. MAX_NOTES .. ")"
			task.delay(1.5, function()
				addNote.Text = "Add note"
			end)
			return
		end
		openEditor(nil, toMap(spotAt))
	end)
	cancelSpot.MouseButton1Click:Connect(closePanels)
	editNote.MouseButton1Click:Connect(function()
		local n = target
		if n then
			openEditor(n, toMap(n.p))
		end
	end)
	moveNote.MouseButton1Click:Connect(function()
		if target then
			card.Visible = false
			mode = "move"
			hint.Text = if touchOnly then "Tap where this note should go" else "Click where this note should go  ·  Escape to cancel"
		end
	end)
	pingNote.MouseButton1Click:Connect(function()
		local n = target
		if n then
			Remotes.MapPing:FireServer(n.p.X, n.p.Z)
		end
		closePanels()
	end)
	deleteNote.MouseButton1Click:Connect(function()
		local n = target
		if n then
			removeNote(n)
		end
		closePanels()
	end)
	closeCard.MouseButton1Click:Connect(closePanels)
	saveEdit.MouseButton1Click:Connect(function()
		local text = string.gsub(textBox.Text, "^%s+", "")
		text = string.gsub(text, "%s+$", "")
		if not string.match(text, "%S") then
			textBox.PlaceholderText = "Write something first"
			return
		end
		local n = target
		if n then
			n.text, n.icon, n.colour = text, draftIcon, draftColour
			drawNote(n)
		elseif #notes < MAX_NOTES then
			n = { p = Vector3.new(math.floor(spotAt.X), 0, math.floor(spotAt.Z)), text = text, icon = draftIcon, colour = draftColour }
			drawNote(n :: Note)
			table.insert(notes, n :: Note)
		end
		sendNotes()
		closePanels()
	end)
	cancelEdit.MouseButton1Click:Connect(closePanels)
	deleteEdit.MouseButton1Click:Connect(function()
		local n = target
		if n then
			removeNote(n)
		end
		closePanels()
	end)

	-- Open big / back to the corner.
	local smallAnchor, smallPos = frame.AnchorPoint, frame.Position
	local function setBig(on: boolean)
		if on and not big then
			-- Remember where the corner map sits (phones move it top right).
			smallAnchor, smallPos = frame.AnchorPoint, frame.Position
		end
		big = on
		closePanels()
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
		-- Big: one close button, bigger, in the top right with + and - under it.
		if hideButton then
			hideButton.Visible = not on
		end
		closeBig.Text = if on then "X" else "[ ]"
		closeBig.TextSize = if on then 18 else 12
		closeBig.Size = if on then UDim2.fromOffset(30, 30) else UDim2.fromOffset(20, 20)
		closeBig.Position = if on then UDim2.new(1, -4, 0, 4) else UDim2.new(1, -4, 0, 52)
		closeBig.BackgroundColor3 = if on then rgb(170, 70, 60) else rgb(40, 30, 20)
		for i, b in zoomButtons do
			local size = if on then 26 else 20
			b.Size = UDim2.fromOffset(size, size)
			b.Position = if on then UDim2.new(1, -6, 0, 40 + (i - 1) * 30) else UDim2.new(1, -4, 0, 4 + (i - 1) * 24)
		end
	end
	Minimap.setBig = setBig
	Minimap.isBig = function()
		return big
	end
	closeBig.MouseButton1Click:Connect(function()
		setBig(not big)
	end)

	-- Panels and buttons sitting on the map: a press on them isn't a press on the map.
	local function insidePanel(screen: Vector2): boolean
		local over = table.clone(panels)
		table.insert(over, closeBig)
		table.insert(over, recentre)
		for _, b in zoomButtons do
			table.insert(over, b)
		end
		if hideButton then
			table.insert(over, hideButton)
		end
		for _, p in over do
			if p.Visible then
				local a, s = p.AbsolutePosition, p.AbsoluteSize
				if screen.X >= a.X and screen.Y >= a.Y and screen.X <= a.X + s.X and screen.Y <= a.Y + s.Y then
					return true
				end
			end
		end
		return false
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if not big then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			if mode then
				closePanels()
			else
				setBig(false)
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local screen = pointOf(input)
			if insidePanel(screen) then
				return
			end
			local at = mapPoint(screen)
			if at.X < -4 or at.Y < -4 or at.X > SIZE + 4 or at.Y > SIZE + 30 then
				-- A tap outside closes the map (not one that lands on another button).
				if not processed or input.UserInputType == Enum.UserInputType.Touch then
					setBig(false)
				end
			end
		end
	end)

	-- Pressing on the map. Left button, right button or a finger: drag to pan (big
	-- only); a left click or tap without a drag opens the map, a spot or a note.
	type Press = { input: InputObject, kind: Enum.UserInputType, start: Vector2, last: Vector2, dragging: boolean }
	local press: Press? = nil
	local fingers: { [InputObject]: boolean } = {} -- fingers down on the map (two = pinch)
	local function fingerCount(): number
		local k = 0
		for _ in fingers do
			k += 1
		end
		return k
	end
	root.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch then
			fingers[input] = true
		end
		if press or (kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.MouseButton2 and kind ~= Enum.UserInputType.Touch) then
			return
		end
		local at = pointOf(input)
		if insidePanel(at) then
			return
		end
		press = { input = input, kind = kind, start = at, last = at, dragging = false }
	end)
	UserInputService.InputChanged:Connect(function(input)
		local pr = press
		if not pr or fingerCount() > 1 then
			return
		end
		local now: Vector2
		if pr.kind == Enum.UserInputType.Touch then
			if input ~= pr.input then
				return -- another finger (the thumbstick) mustn't move the map
			end
			now = pointOf(input)
		elseif input.UserInputType == Enum.UserInputType.MouseMovement then
			now = pointOf(nil)
		else
			return
		end
		local delta = now - pr.last
		if delta.Magnitude == 0 and pr.kind ~= Enum.UserInputType.Touch then
			delta = Vector2.new(input.Delta.X, input.Delta.Y) -- the mouse is held in place
		end
		pr.last = now
		if not pr.dragging and (now - pr.start).Magnitude > 8 then
			pr.dragging = true
			if mode == "spot" or mode == "card" then
				closePanels()
			end
		end
		if pr.dragging and big then
			pan -= delta / uiScale() / studScale()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			fingers[input] = nil
		end
		local pr = press
		if not pr then
			return
		end
		if pr.kind == Enum.UserInputType.Touch then
			if input ~= pr.input then
				return
			end
		elseif input.UserInputType ~= pr.kind then
			return
		end
		press = nil
		if pr.dragging or pr.kind == Enum.UserInputType.MouseButton2 then
			return
		end
		if insidePanel(pr.start) then
			return
		end
		local at = mapPoint(pr.start)
		if at.X < 0 or at.Y < 0 or at.X > SIZE or at.Y > SIZE then
			return
		end
		if not big then
			setBig(true)
			return
		end
		if mode == "move" then
			local n = target
			if n then
				local w = toWorld(at)
				n.p = Vector3.new(math.floor(w.X), 0, math.floor(w.Z))
				sendNotes()
			end
			closePanels()
			return
		end
		if mode then
			-- A tap on the map away from an open panel just closes it.
			closePanels()
			return
		end
		local n = noteAt(at)
		if n then
			openCard(n)
		else
			openSpot(at)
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
	local function reload(text: string?)
		-- Don't pull a note out from under an open card or editor.
		if mode then
			closePanels()
		end
		loadNotes(text)
	end
	Remotes.MapNotes.OnClientEvent:Connect(reload)
	player:GetAttributeChangedSignal("MapNotes"):Connect(function()
		reload(player:GetAttribute("MapNotes") :: string?)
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
		table.insert(zoomButtons, b)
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
	hideButton = hide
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

	-- World-event pins over the surface map (hidden with it when you go underground).
	eventLayer = new("Frame", { Parent = surfaceLayer, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 })
	task.spawn(watchEventMarks)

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
		frameShown = frame.Visible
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
		placeEventPins(viewCentre)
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
