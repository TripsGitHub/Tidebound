-- Builds the world when the server starts: a ring of five outer islands (one biome
-- each, Clover Island as the spawn) around a late-game middle island, in Smooth Terrain, plus trees, rocks,
-- bushes, slime pools, boars, a quest board and a trader. Every island has a
-- hand-designed shape (CloverIsland.lua, IslandFields.lua) with named zones that
-- decide what grows where.
-- (The hand-built v2 map replaces this in a later milestone.)
local Flames = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Flames"))
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Nodes = require(Shared.Nodes)
local Meshes = require(Shared.Meshes)
local ItemModels = require(Shared.ItemModels)
local Grottos = require(script.Parent.Grottos)
local Tiers = require(Shared.Tiers)
local Remotes = require(Shared.Remotes)
local Animals = require(script.Parent.Animals)
local CloverIsland = require(script.Parent.CloverIsland)
local IslandFields = require(script.Parent.IslandFields)
local MapScale = require(script.Parent.MapScale)
local Caves = require(script.Parent.Caves)

local Landmarks = require(script.Parent.Landmarks)
local Minimap = require(script.Parent.Minimap)
local Props = require(script.Parent.Props)
local Ambient = require(script.Parent.Ambient)
local Outposts = require(script.Parent.Outposts)
local Bosses = require(script.Parent.Bosses)
local SeaFloor = require(script.Parent.SeaFloor)
local WorldBake = require(script.Parent.WorldBake)

-- Walks every cave path and opens any stretch that terrain filled back in (the same
-- check Caves.verify reports on), so a way the minimap shows as open is open. Run
-- after anything that writes terrain over the caves, the crack fill last of all.
local function reopenCavePaths(network): number
	local opened = 0
	for n, path in network.paths or {} do
		for _, pt in Caves.samples(path) do
			local region = Region3.new(pt - Vector3.one * 2, pt + Vector3.one * 2):ExpandToGrid(4)
			local mats, occ = workspace.Terrain:ReadVoxels(region, 4)
			local m = mats[1][1][1]
			if m ~= Enum.Material.Air and m ~= Enum.Material.Water and occ[1][1][1] > 0.5 then
				WorldBake.terrain:FillBall(pt, Caves.HALL_R * 0.7, if pt.Y < -2 and m == Enum.Material.Sand then Enum.Material.Water else Enum.Material.Air)
				opened += 1
			end
		end
		if n % 4 == 0 then
			task.wait()
		end
	end
	return opened
end

local WorldBuilder = {}
local rng = Random.new(1911)

local COLORS = {
	trunk = Color3.fromRGB(122, 88, 58),
	trunkDark = Color3.fromRGB(96, 68, 44),
	pine = Color3.fromRGB(52, 112, 64),
	pineDark = Color3.fromRGB(40, 92, 54),
	palmLeaf = Color3.fromRGB(86, 158, 66),
	coconut = Color3.fromRGB(105, 72, 45),
	rock = Color3.fromRGB(132, 132, 138),
	rockDark = Color3.fromRGB(104, 104, 112),
	bush = Color3.fromRGB(70, 132, 58),
	berry = Color3.fromRGB(196, 40, 66),
	slime = Color3.fromRGB(122, 214, 84),
}

local function part(model: Model, props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	p:SetAttribute("BaseTransparency", p.Transparency)
	p:SetAttribute("BaseCollide", p.CanCollide)
	p.Parent = model
	return p
end

local function folder(name: string): Folder
	local old = workspace:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = workspace
	return f
end

-- Low-poly node models (each stands on the origin) ----------------------------------

local function makePine(cf: CFrame): Model
	local m = Instance.new("Model")
	local scale = rng:NextNumber(0.85, 1.25)
	local trunkH = 7 * scale
	local trunk = part(m, { Name = "Trunk", Size = Vector3.new(1.4, trunkH, 1.4) * Vector3.new(scale, 1, scale), CFrame = cf * CFrame.new(0, trunkH / 2, 0), Color = COLORS.trunk, Material = Enum.Material.Wood })
	-- Stacked, alternately-rotated tiers read as a faceted low-poly pine.
	local y = trunkH * 0.55
	local width = 7.5 * scale
	for tier = 1, 4 do
		local h = 3.2 * scale
		local color = if tier % 2 == 0 then COLORS.pine else COLORS.pineDark
		for k = 0, 1 do
			part(m, { Name = "Needles", Size = Vector3.new(width, h, width), CFrame = cf * CFrame.new(0, y + h / 2, 0) * CFrame.Angles(0, math.rad(k * 45 + tier * 20), 0), Color = color })
		end
		y += h * 0.8
		width *= 0.68
	end
	part(m, { Name = "Top", Size = Vector3.new(1.2, 1.8, 1.2) * scale, CFrame = cf * CFrame.new(0, y + 0.6, 0) * CFrame.Angles(0, math.rad(45), 0), Color = COLORS.pine })
	m.PrimaryPart = trunk
	trunk.PivotOffset = trunk.CFrame:Inverse() * cf
	return m
end

local function makePalm(cf: CFrame): Model
	local m = Instance.new("Model")
	local lean = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(5, 12)))
	local c = cf * lean
	local trunk
	local segH = 2.6
	for i = 0, 5 do
		local w = 1.5 - i * 0.12
		local seg = part(m, { Name = if i == 0 then "Trunk" else "Segment", Size = Vector3.new(w, segH + 0.15, w), CFrame = c * CFrame.new(0, segH * (i + 0.5), 0) * CFrame.Angles(0, math.rad(i * 25), 0), Color = if i % 2 == 0 then COLORS.trunk else COLORS.trunkDark, Material = Enum.Material.Wood })
		if i == 0 then
			trunk = seg
		end
		c = c * CFrame.Angles(0, 0, math.rad(2.5))
	end
	local top = c * CFrame.new(0, segH * 6, 0)
	for i = 0, 6 do
		local yaw = i / 7 * math.pi * 2
		-- Each frond is two drooping planks.
		local base = top * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-12), 0, 0)
		part(m, { Name = "Frond", Size = Vector3.new(1.9, 0.2, 3.6), CFrame = base * CFrame.new(0, 0, -1.8), Color = COLORS.palmLeaf, CanCollide = false })
		part(m, { Name = "Frond", Size = Vector3.new(1.5, 0.2, 3.2), CFrame = base * CFrame.new(0, 0, -3.4) * CFrame.Angles(math.rad(-28), 0, 0) * CFrame.new(0, 0, -1.4), Color = COLORS.palmLeaf:Lerp(Color3.new(0, 0, 0), 0.12), CanCollide = false })
	end
	for i = 0, 2 do
		part(m, { Name = "Coconut", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), CFrame = top * CFrame.Angles(0, i * 2.1, 0) * CFrame.new(0, -0.6, -0.65), Color = COLORS.coconut, CanCollide = false })
	end
	m.PrimaryPart = trunk
	trunk.PivotOffset = trunk.CFrame:Inverse() * cf
	return m
end

local function lump(m: Model, size: Vector3, cf: CFrame, color: Color3, name: string): Part
	local main = part(m, { Name = name, Size = size, CFrame = cf * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), Color = color, Material = Enum.Material.Slate })
	part(m, { Name = name, Size = size * Vector3.new(0.8, 0.75, 0.8), CFrame = cf * CFrame.new(0, size.Y * 0.2, 0) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)), Color = color:Lerp(Color3.new(1, 1, 1), 0.06), Material = Enum.Material.Slate })
	return main
end

local function makeBoulder(cf: CFrame): Model
	local m = Instance.new("Model")
	local s = rng:NextNumber(0.9, 1.3)
	local main = lump(m, Vector3.new(6, 4.5, 5.5) * s, cf * CFrame.new(0, 1.8 * s, 0), COLORS.rock, "Rock")
	lump(m, Vector3.new(3.4, 2.6, 3.2) * s, cf * CFrame.new(2.8 * s, 0.9 * s, 1.2 * s), COLORS.rockDark, "Rock")
	m.PrimaryPart = main
	main.PivotOffset = main.CFrame:Inverse() * cf
	return m
end

local function makeBush(cf: CFrame): Model
	local m = Instance.new("Model")
	local main
	for i = 1, 3 do
		local s = rng:NextNumber(2.4, 3.2)
		local p = part(m, { Name = "Leaves", Size = Vector3.new(s, s * 0.8, s), CFrame = cf * CFrame.new(rng:NextNumber(-1.1, 1.1), s * 0.35, rng:NextNumber(-1.1, 1.1)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)), Color = COLORS.bush:Lerp(COLORS.pineDark, i * 0.2), Material = Enum.Material.Grass })
		main = main or p
	end
	for _ = 1, 6 do
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.3, 1), rng:NextNumber(-1, 1)).Unit
		part(m, { Name = "Berry", Size = Vector3.new(0.45, 0.45, 0.45), CFrame = cf * CFrame.new(Vector3.new(0, 1.1, 0) + dir * 1.6) * CFrame.Angles(0.5, 0.5, 0), Color = COLORS.berry, CanCollide = false })
	end
	m.PrimaryPart = main
	main.PivotOffset = main.CFrame:Inverse() * cf
	return m
end

local function makeSlimePool(cf: CFrame): Model
	local m = Instance.new("Model")
	local pool = part(m, { Name = "Pool", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 6.5, 6.5), CFrame = cf * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = COLORS.slime, Material = Enum.Material.Glass, Transparency = 0.15 })
	for _ = 1, 3 do
		local d = rng:NextNumber(1, 1.7)
		local blob = part(m, { Name = "Blob", Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = cf * CFrame.new(rng:NextNumber(-1.8, 1.8), 0.4 + d / 3, rng:NextNumber(-1.8, 1.8)), Color = COLORS.slime:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.25)), Material = Enum.Material.Glass, Transparency = 0.1, CanCollide = false })
		blob:SetAttribute("Bob", true)
	end
	-- A ring of rocks so it reads as a pool, not a decal.
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		part(m, { Name = "Rim", Size = Vector3.new(1.4, 0.9, 1.2), CFrame = cf * CFrame.new(math.cos(a) * 3.4, 0.3, math.sin(a) * 3.4) * CFrame.Angles(0.3, a, 0.2), Color = COLORS.rockDark, Material = Enum.Material.Slate })
	end
	m.PrimaryPart = pool
	pool.PivotOffset = pool.CFrame:Inverse() * cf
	return m
end

-- Fallback when the place has no crop_patch mesh: a soil slab with leafy tufts.
local function makeCropPatch(cf: CFrame): Model
	local m = Instance.new("Model")
	local soil = part(m, { Name = "Soil", Size = Vector3.new(10, 0.6, 7), CFrame = cf * CFrame.new(0, 0.1, 0), Color = Color3.fromRGB(92, 66, 44), Material = Enum.Material.Ground })
	for row = -1, 1 do
		for i = -2, 2 do
			part(m, { Name = "Leaf", Size = Vector3.new(0.9, 1.2, 0.9), CFrame = cf * CFrame.new(i * 1.8, 0.9, row * 2), Color = Color3.fromRGB(110, 170, 60), Material = Enum.Material.Grass, CanCollide = false })
		end
	end
	m.PrimaryPart = soil
	return m
end

-- Wild crops: a low, lumpy mound of tilled soil with the plants growing out of it,
-- the crop itself just showing so you can tell carrots from potatoes from melons.
--   carrots   feathery fans of fronds over orange shoulders poking out of the soil
--   potatoes  bushy clumps of round leaves with little pale flowers on top
--   melons    big flat leaves on a trailing vine, striped melons and a yellow flower
-- Everything leans and varies a little so no two patches look stamped out.
local function makeWildCrop(kind: string, cf: CFrame): Model
	local m = Instance.new("Model")
	local soilColour = Color3.fromRGB(92, 66, 44)
	-- A native Ball renders at the shortest axis. Use an ellipsoid for mounds and leaves.
	local function plantPart(parent, props)
		local oval = props.Shape == Enum.PartType.Ball
		if oval then props.Shape = nil end
		local p = part(parent, props)
		if oval then Instance.new("SpecialMesh",p).MeshType = Enum.MeshType.Sphere end
		return p
	end
	local part = plantPart
	local soil = part(m, { Name = "Soil", Shape = Enum.PartType.Ball, Size = Vector3.new(5.8, 1.16, 5.6), CFrame = cf, Color = soilColour, Material = Enum.Material.Ground, CanCollide = false })
	local function produce(id, frame, scale)
		local fruit = Meshes.build("item_" .. id, {centre=true, collide=false, scale=scale})
		if not fruit then return false end
		fruit:PivotTo(frame)
		for _, p in fruit:GetChildren() do
			p:SetAttribute("BaseTransparency", p.Transparency)
			p:SetAttribute("BaseCollide", false)
			p.Parent = m
		end
		fruit:Destroy()
		return true
	end
	-- Lumps and a few pebbles break up the flat disc.
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local r = rng:NextNumber(1.4, 2.3)
		local w = rng:NextNumber(1.3, 2)
		part(m, { Name = "Soil", Shape = Enum.PartType.Ball, Size = Vector3.new(w, w * 0.45, w), CFrame = cf * CFrame.new(math.cos(a) * r, 0.25, math.sin(a) * r), Color = soilColour:Lerp(Color3.fromRGB(70, 50, 34), rng:NextNumber(0, 0.6)), Material = Enum.Material.Ground, CanCollide = false })
	end
	for _ = 1, 2 do
		local a = rng:NextNumber(0, math.pi * 2)
		part(m, { Name = "Pebble", Shape = Enum.PartType.Ball, Size = Vector3.new(0.4, 0.28, 0.35), CFrame = cf * CFrame.new(math.cos(a) * 2.35, 0.32, math.sin(a) * 2.35), Color = Color3.fromRGB(140, 134, 124), Material = Enum.Material.Slate, CanCollide = false })
	end
	local function green(base: Color3): Color3
		return base:Lerp(Color3.fromRGB(150, 200, 80), rng:NextNumber(0, 0.25))
	end
	if kind == "WildMelons" then
		-- A trailing vine across the mound, leaves along it, two or three melons.
		local leaf = Color3.fromRGB(74, 150, 56)
		local a0 = rng:NextNumber(0, math.pi * 2)
		local prev = cf * CFrame.new(math.cos(a0) * 2.2, 0.45, math.sin(a0) * 2.2)
		for k = 1, 4 do
			local a = a0 + k * 0.9
			local r = 2.2 - k * 0.35
			local nextAt = cf * CFrame.new(math.cos(a) * r, 0.45, math.sin(a) * r)
			local mid = prev.Position:Lerp(nextAt.Position, 0.5)
			local len = (nextAt.Position - prev.Position).Magnitude
			part(m, { Name = "Vine", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, 0.16, 0.16), CFrame = CFrame.lookAt(mid, nextAt.Position) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(86, 132, 50), Material = Enum.Material.Grass, CanCollide = false })
			-- A big round leaf, cupped up a little.
			local l = rng:NextNumber(1.3, 1.8)
			part(m, { Name = "Leaf", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, l, l), CFrame = nextAt * CFrame.Angles(0, a, 0) * CFrame.new(0.5, 0.15, 0) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), 0, math.rad(90) + rng:NextNumber(-0.35, 0.35)), Color = green(leaf), Material = Enum.Material.Grass, CanCollide = false })
			prev = nextAt
		end
		for k = 1, rng:NextInteger(2, 3) do
			local a = a0 + k * 2.1
			local at = cf * CFrame.new(math.cos(a) * 1.3, 0.35, math.sin(a) * 1.3) * CFrame.Angles(0, a, 0)
			local sz = rng:NextNumber(1.6, 2.2)
			if produce("watermelon", at * CFrame.new(0, sz*0.34, 0) * CFrame.Angles(0.12, 0, -0.08), sz*0.64) then continue end
			local melon = part(m, { Name = "Melon", Shape = Enum.PartType.Ball, Size = Vector3.new(sz * 1.3, sz * 0.95, sz), CFrame = at * CFrame.new(0, sz * 0.4, 0), Color = Color3.fromRGB(58, 132, 54), Material = Enum.Material.SmoothPlastic, CanCollide = false })
			for st = -1, 1 do
				part(m, { Name = "Stripe", Shape = Enum.PartType.Ball, Size = Vector3.new(sz * 1.32, sz * 0.97, sz * 0.14), CFrame = melon.CFrame * CFrame.new(0, 0, st * sz * 0.3), Color = Color3.fromRGB(32, 84, 34), Material = Enum.Material.SmoothPlastic, CanCollide = false })
			end
		end
		part(m, { Name = "Flower", Shape = Enum.PartType.Ball, Size = Vector3.new(0.45, 0.2, 0.45), CFrame = prev * CFrame.new(0, 0.55, 0), Color = Color3.fromRGB(250, 214, 70), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	elseif kind == "WildCarrots" then
		-- Rows of carrots: each a fan of thin fronds over an orange shoulder.
		local leaf = Color3.fromRGB(104, 182, 66)
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2 + rng:NextNumber(0, 0.6)
			local r = rng:NextNumber(0.7, 1.9)
			local at = cf * CFrame.new(math.cos(a) * r, 0.35, math.sin(a) * r) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local planted = at * CFrame.new(0, -0.07, 0) * CFrame.Angles(0.18*math.sin(a), 0, 0.21*math.cos(a))
			if produce("carrot", planted, 1.18) then continue end
			part(m, { Name = "Carrot", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 0.6, 0.6), CFrame = at * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(238, 128, 40), Material = Enum.Material.SmoothPlastic, CanCollide = false })
			local h = rng:NextNumber(1.3, 2)
			for k = 0, 3 do
				local b = k / 4 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
				local lean = math.rad(rng:NextNumber(14, 30))
				part(m, { Name = "Leaf", Size = Vector3.new(0.08, h, 0.42), CFrame = at * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, b, 0) * CFrame.Angles(lean, 0, 0) * CFrame.new(0, h / 2, 0), Color = green(leaf), Material = Enum.Material.Grass, CanCollide = false })
			end
		end
	else
		-- Potatoes: bushy clumps of round leaves, pale flowers, a potato or two showing.
		local leaf = Color3.fromRGB(70, 136, 52)
		for i = 1, 3 do
			local a = i / 3 * math.pi * 2 + rng:NextNumber(0, 0.8)
			local r = rng:NextNumber(0.8, 1.6)
			local at = cf * CFrame.new(math.cos(a) * r, 0.3, math.sin(a) * r)
			local crown = at * CFrame.new(0,0.78,0)
			part(m,{Name="Stem",Size=Vector3.new(0.09,0.88,0.09),CFrame=at*CFrame.new(0,0.43,0),Color=leaf,CanCollide=false})
			for k = 1, 5 do
				local branch = crown * CFrame.Angles(0, k*2.4, 0) * CFrame.Angles(0,0,0.1*k)
				part(m,{Name="Leaf",Shape=Enum.PartType.Ball,Size=Vector3.new(1.12,0.14,0.56),CFrame=branch*CFrame.new(0.44,-0.09*k,0),Color=green(leaf),CanCollide=false})
				local petal = crown*CFrame.new(0,0.15,0)*CFrame.Angles(0,k*math.pi*0.4,0)
				part(m,{Name="Petal",Shape=Enum.PartType.Ball,Size=Vector3.new(0.22,0.09,0.16),CFrame=petal*CFrame.new(0.13,0,0),Color=Color3.fromRGB(224,198,247),CanCollide=false})
			end
			part(m,{Name="Pollen",Shape=Enum.PartType.Ball,Size=Vector3.one*0.15,CFrame=crown*CFrame.new(0,0.18,0),Color=Color3.fromRGB(255,188,52),CanCollide=false})
			if produce("potato", at*CFrame.new(0.46,0.16,0.28)*CFrame.Angles(0,a,0.14), 0.84) then continue end
			part(m, { Name = "Potato", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.6, 0.7), CFrame = at * CFrame.new(0.7, 0.05, 0.3) * CFrame.Angles(0, a, 0), Color = Color3.fromRGB(184, 144, 92), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		end
	end
	m.PrimaryPart = soil
	soil.PivotOffset = soil.CFrame:Inverse() * cf
	return m
end

local makers = { Pine = makePine, Palm = makePalm, Boulder = makeBoulder, Bush = makeBush, SlimePool = makeSlimePool, CropPatch = makeCropPatch }
for _, k in { "WildCarrots", "WildPotatoes", "WildMelons" } do
	makers[k] = function(cf: CFrame)
		return makeWildCrop(k, cf)
	end
end

-- The Blender mesh for each node, and how much its size varies.
-- Trees and rocks are built big next to a player (pines several times your height), so
-- the islands feel like places rather than models.
local NODE_MESHES = {
	Pine = { mesh = "pine", scale = { 1.25, 1.7 } },
	Palm = { mesh = "palm", scale = { 1.2, 1.6 } },
	FruitPalm = { mesh = "palm", scale = { 1.3, 1.7 } },
	Boulder = { mesh = "boulder", scale = { 1.1, 1.6 } },
	Bush = { mesh = "bush", scale = { 0.7, 1.6 } },
	SlimePool = { mesh = "slimepool", scale = { 1, 1 } },
	CropPatch = { mesh = "crop_patch", scale = { 0.9, 1.3 } },
}

-- Ore veins and crystal clusters: a squat boulder (the mesh when there is one) with
-- the tier's colour breaking out of it, as metal nuggets or a crown of shards.
local function makeOre(def, cf: CFrame): Model
	local tier = Tiers.get(def.tier)
	local s = rng:NextNumber(0.85, 1.1)
	local turn = cf * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local rockColor = if def.look == "crystal" then COLORS.rockDark else COLORS.rock
	local m = Meshes.build("boulder", { fit = Vector3.new(5, 3.2, 4.6) * s })
	if m then
		m:PivotTo(turn)
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Color = p.Color:Lerp(rockColor, 0.35)
				p:SetAttribute("BaseTransparency", p.Transparency)
				p:SetAttribute("BaseCollide", p.CanCollide)
			end
		end
	else
		m = Instance.new("Model")
		local main = lump(m, Vector3.new(5, 3.2, 4.6) * s, turn * CFrame.new(0, 1.3 * s, 0), rockColor, "Rock")
		m.PrimaryPart = main
		main.PivotOffset = main.CFrame:Inverse() * cf
	end

	local glow = tier.glow
	if def.look == "metal" then
		-- Nuggets half-buried round the sides and top.
		for i = 1, 7 do
			local a = i / 7 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local up = rng:NextNumber(0.2, 1)
			local r = 2.1 * s * (1 - up * 0.45)
			local d = rng:NextNumber(0.7, 1.2) * s
			part(m, {
				Name = "Ore",
				Size = Vector3.new(d, d * 0.8, d),
				CFrame = turn * CFrame.new(math.cos(a) * r, 0.5 * s + up * 2.3 * s, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)),
				Color = if i % 3 == 0 then tier.trim else tier.plate,
				Material = if glow and i % 3 == 1 then Enum.Material.Neon else Enum.Material.Metal,
				Reflectance = 0.1,
				CanCollide = false,
			})
		end
	else
		-- A crown of shards leaning outwards from the top.
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
			local h = rng:NextNumber(2.4, 4.2) * s
			local w = rng:NextNumber(0.7, 1.1) * s
			local lean = rng:NextNumber(0.25, 0.55)
			local base = turn * CFrame.new(math.cos(a) * 1.1 * s, 2.3 * s, math.sin(a) * 1.1 * s)
			part(m, {
				Name = "Crystal",
				Size = Vector3.new(w, h, w),
				CFrame = base * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -lean) * CFrame.new(0, h * 0.3, 0) * CFrame.Angles(0, math.rad(45), 0),
				Color = if i % 2 == 0 then tier.accent else tier.plate,
				Material = if glow and i % 2 == 0 then Enum.Material.Neon else Enum.Material.Glass,
				Transparency = if glow and i % 2 == 0 then 0 else 0.15,
				CanCollide = false,
			})
		end
		part(m, {
			Name = "Crystal",
			Size = Vector3.new(1.3, 4.8, 1.3) * s,
			CFrame = turn * CFrame.new(0, 3.6 * s, 0) * CFrame.Angles(0, math.rad(45), rng:NextNumber(-0.1, 0.1)),
			Color = tier.plate,
			Material = if glow then Enum.Material.Neon else Enum.Material.Glass,
			Transparency = if glow then 0 else 0.1,
			CanCollide = false,
		})
	end
	if glow then
		local light = Instance.new("PointLight")
		light.Color = tier.accent
		light.Range = 12
		light.Brightness = 1.2
		light.Parent = m.PrimaryPart
	end
	return m
end

-- Uses the imported mesh when the place has it, otherwise the block model.
-- Variants: the same tree, bush or rock in different colours, chosen per island, so
-- an autumn forest has orange and gold pines, Frost Isle's pines carry snow, and so on.
-- { tint name, weight }; nil = the plain mesh colours.
local rgbc = Color3.fromRGB
local TINTS = {
	autumn = { Leaf = rgbc(232, 120, 44) },
	gold = { Leaf = rgbc(236, 186, 60) },
	snowy = { Leaf = rgbc(240, 246, 250), mix = 0.93 },
	frosted = { Leaf = rgbc(200, 222, 228), mix = 0.8 },
	dry = { Leaf = rgbc(150, 128, 64), BushLeaf = rgbc(150, 128, 64), mix = 0.9 },
	dead = { Leaf = rgbc(112, 92, 70), BushLeaf = rgbc(118, 98, 72), Berry = rgbc(110, 70, 50), mix = 0.95 },
	dark = { Leaf = rgbc(46, 92, 70) },
	blueberry = { Berry = rgbc(70, 90, 200) },
	blossom = { Berry = rgbc(255, 190, 220), BushLeaf = rgbc(120, 170, 70) },
	sandstone = { Basalt = rgbc(190, 134, 92), Moss = rgbc(190, 134, 92) },
	ashen = { Basalt = rgbc(70, 66, 70), Moss = rgbc(70, 66, 70) },
	snowcap = { Moss = rgbc(240, 244, 248) },
	bare = { Moss = rgbc(120, 116, 110) },
	lush = { Frond = rgbc(110, 190, 70) },
	sunfruit = { Coconut = rgbc(255, 150, 40) },
	banana = { Coconut = rgbc(250, 214, 70), Frond = rgbc(96, 170, 60) },
}
local VARIANTS = {
	Pine = {
		default = { { nil, 6 }, { "autumn", 1 }, { "gold", 1 } },
		hills = { { nil, 5 }, { "autumn", 2 }, { "gold", 2 }, { "dark", 1 } },
		ruins = { { "autumn", 4 }, { "gold", 3 } }, -- the autumn island
		snow = { { "snowy", 4 }, { "frosted", 1 } },
		crags = { { "dark", 3 }, { nil, 1 } },
	},
	Bush = { default = { { nil, 4 }, { "blueberry", 1 }, { "blossom", 1 } }, snow = { { "snowy", 1 } } },
	Boulder = {
		default = { { nil, 1 } },
		mesa = { { "sandstone", 1 } },
		ember = { { "ashen", 1 } },
		skull = { { "ashen", 2 }, { nil, 1 } },
		maw = { { "ashen", 1 } },
		snow = { { "snowcap", 2 }, { nil, 1 } },
	},
	Palm = { default = { { nil, 3 }, { "lush", 1 } } },
	FruitPalm = { default = { { "sunfruit", 1 } } },
	BananaPalm = { default = { { "banana", 1 } } },
}
local dressFruit: (Model, string, string?) -> ()
local currentBiome = "default" -- set by populate while it fills an island

local function pickVariant(nodeType: string): string?
	local byBiome = VARIANTS[nodeType]
	if not byBiome then
		return nil
	end
	local list = byBiome[currentBiome] or byBiome.default
	if not list then
		return nil
	end
	local total = 0
	for _, v in list do
		total += v[2]
	end
	local roll = rng:NextNumber(0, total)
	for _, v in list do
		roll -= v[2]
		if roll <= 0 then
			return v[1]
		end
	end
	return nil
end

local function applyTint(model: Model, tintName: string?)
	local tint = tintName and TINTS[tintName]
	if not tint then
		return
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			for key, colour in tint do
				-- Match the Blender material name (Leaf0, Bark, BushLeaf...), or the part name for block models.
				if key ~= "mix" and string.find(p:GetAttribute("Mat") or p.Name, key) then
					p.Color = p.Color:Lerp(colour, tint.mix or 0.85)
				end
			end
		end
	end
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true
local function groundMaterialAt(pos: Vector3): Enum.Material?
	groundParams.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), groundParams)
	return hit and hit.Material
end

-- Fruit hanging on the trees and bushes so you can see what they'll give you:
-- coconuts under a palm's crown, sunfruit on fruit palms, banana hands on banana
-- palms, berries dotted over berry bushes.
local function deco(model: Model, props): Part
	local p = part(model, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

-- The same model as the item you pick up (ItemModels), shrunk to `size` studs across
-- and hung at cf, so what grows on a tree looks like what lands in your bag.
local function fruitModel(model: Model, itemId: string, cf: CFrame, size: number)
	local ok, fruit = pcall(ItemModels.build, itemId)
	if not ok or not fruit then
		return
	end
	local _, ext = fruit:GetBoundingBox()
	local biggest = math.max(ext.X, ext.Y, ext.Z)
	if biggest > 0 then
		fruit:ScaleTo(size / biggest)
	end
	fruit:PivotTo(cf)
	for _, p in fruit:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Name = "Fruit"
		end
	end
	fruit.Name = "Fruit"
	fruit.Parent = model
end

-- Banana trees: built as real banana plants (BananaPlant.lua), not palms.
makers.BananaPalm = function(cf: CFrame): Model
	local m = Instance.new("Model")
	local trunk = require(script.Parent.BananaPlant).build(m, cf, rng:NextNumber(1.05, 1.35), { hands = rng:NextInteger(3, 4), seed = rng:NextInteger(1, 1e6) })
	m.PrimaryPart = trunk
	trunk.PivotOffset = trunk.CFrame:Inverse() * cf
	return m
end

function dressFruit(model: Model, nodeType: string, tint: string?)
	if nodeType ~= "Palm" and nodeType ~= "FruitPalm" and nodeType ~= "BananaPalm" and nodeType ~= "Bush" then
		return
	end
	local leaves = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and string.find(p:GetAttribute("Mat") or p.Name, "Lea") then
			table.insert(leaves, p)
		end
	end
	if #leaves == 0 then
		return
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in leaves do
		local half = p.Size / 2
		lo = lo:Min(p.Position - half)
		hi = hi:Max(p.Position + half)
	end
	local mid = (lo + hi) / 2
	if nodeType == "Bush" then
		local colour = if tint == "blueberry" then Color3.fromRGB(70, 90, 200) elseif tint == "snowy" or tint == "dry" or tint == "dead" then nil else Color3.fromRGB(200, 40, 52)
		if not colour then
			return
		end
		-- The bush mesh already carries its berries: don't pile balls on top of them.
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and (p.Name == "Berries" or p:GetAttribute("Mat") == "Berry") then
				return
			end
		end
		-- Not every bush is in fruit, and the ones that are carry a few bunches in
		-- different spots, not one even ring.
		if rng:NextNumber() < 0.3 then
			return
		end
		local r = (hi - lo) / 2
		for _ = 1, rng:NextInteger(1, 3) do
			local a = rng:NextNumber(0, math.pi * 2)
			local y = rng:NextNumber(-0.1, 0.6)
			local centre = mid + Vector3.new(math.cos(a) * r.X * 0.85, y * r.Y, math.sin(a) * r.Z * 0.85)
			if tint == "blueberry" then
				for _ = 1, rng:NextInteger(2, 4) do
					local at = centre + Vector3.new(rng:NextNumber(-0.45, 0.45), rng:NextNumber(-0.35, 0.35), rng:NextNumber(-0.45, 0.45))
					deco(model, { Name = "Berry", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(0.45, 0.65), CFrame = CFrame.new(at), Color = colour:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.25)), Material = Enum.Material.SmoothPlastic })
				end
			else
				-- Red bushes carry the very berries you pick (the Redberries model).
				fruitModel(model, "berries", CFrame.new(centre) * CFrame.Angles(0, a, 0), 1.0)
			end
		end
		return
	end
	-- Under the crown: a little below the leaves' centre, around the trunk top.
	local crown = Vector3.new(mid.X, lo.Y + (hi.Y - lo.Y) * 0.35, mid.Z)
	-- The palm mesh comes with its own coconuts. A plain palm keeps them; fruit and
	-- banana palms lose them, so only their own fruit hangs there (the coconut balls
	-- tinted orange or yellow didn't look like sunfruit or bananas).
	local meshNuts = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Coconuts" or p:GetAttribute("Mat") == "Coconut") then
			table.insert(meshNuts, p)
		end
	end
	if nodeType == "Palm" then
		if #meshNuts > 0 then
			return
		end
	else
		for _, p in meshNuts do
			p:Destroy()
		end
	end
	local count = if nodeType == "BananaPalm" then 2 else 3
	for i = 1, count do
		local a = i / count * math.pi * 2 + rng:NextNumber(0, 0.6)
		local at = crown + Vector3.new(math.cos(a) * 1.1, -rng:NextNumber(0, 0.6), math.sin(a) * 1.1)
		if nodeType == "Palm" then
			fruitModel(model, "coconut", CFrame.new(at) * CFrame.Angles(0, a, 0), 1.3)
		elseif nodeType == "FruitPalm" then
			fruitModel(model, "sunfruit", CFrame.new(at) * CFrame.Angles(0, a, 0.2), 1.4)
		else
			-- A hand of bananas: a short stalk with the same bananas you pick up fanning
			-- out round it, tips curling up.
			local base = CFrame.new(at) * CFrame.Angles(0, a, 0)
			deco(model, { Name = "Stalk", Size = Vector3.new(0.35, 2, 0.35), CFrame = base * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(110, 120, 50), Material = Enum.Material.Wood })
			for k = 0, 4 do
				local turn = k / 5 * math.pi * 2
				fruitModel(model, "banana", base * CFrame.Angles(0, turn, 0) * CFrame.new(0, -0.2, -0.55) * CFrame.Angles(0, math.pi / 2, 0), 1.6)
			end
		end
	end
end

local function makeNode(nodeType: string, cf: CFrame): Model
	if Nodes[nodeType].ore then
		return makeOre(Nodes[nodeType], cf)
	end
	local spec = NODE_MESHES[nodeType]
	local scale = spec and rng:NextNumber(spec.scale[1], spec.scale[2])
	if spec and (nodeType == "Pine" or nodeType == "Palm") and rng:NextNumber() < 0.06 then
		scale *= 1.5 -- now and then a giant
	end
	local model = spec and Meshes.build(spec.mesh, { scale = scale })
	if model then
		model:PivotTo(cf * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
		local tint = pickVariant(nodeType)
		-- Trees and bushes match the ground they grow from: white on snow, dry and
		-- brown on rock, sand, sandstone or bare earth. Only grass grows green ones.
		if nodeType == "Pine" or nodeType == "Bush" then
			local ground = groundMaterialAt(cf.Position)
			if ground == Enum.Material.Snow or ground == Enum.Material.Glacier or ground == Enum.Material.Ice then
				tint = if rng:NextNumber() < 0.8 then "snowy" else "frosted"
			elseif ground and ground ~= Enum.Material.Grass and ground ~= Enum.Material.LeafyGrass and ground ~= Enum.Material.Mud then
				tint = if rng:NextNumber() < 0.7 then "dry" else "dead"
			end
		end
		applyTint(model, tint)
		dressFruit(model, nodeType, tint)
		return model
	end
	return makers[nodeType](cf)
end

-- Terrain ------------------------------------------------------------------------
-- Island Tribes-style layout: a ring of outer islands around a large middle island.
-- Each outer island is one biome with its own main resource; better resources sit
-- further out or in the middle, across water. Nothing is a safe island.

export type Island = {
	name: string,
	x: number,
	z: number,
	r: number, -- radius of the island's land (studs)
	biome: string,
	ring: boolean?, -- false: left out of the Deep Network's ring (hangs off its nearest island)
	field: string?, -- the IslandFields / BIOME_NODES key when it differs from biome (resized recipes)
}

local ISLANDS: { Island } = {
	{ name = "Clover Island", x = 0, z = 320, r = 110, biome = "clover" }, -- spawn, south
	{ name = "Pine Hills", x = -300, z = 90, r = 100, biome = "hills" },
	{ name = "Stone Shelf", x = 300, z = 90, r = 110, biome = "rock" },
	{ name = "Frost Isle", x = -190, z = -265, r = 95, biome = "snow" },
	{ name = "Slime Marsh", x = 195, z = -265, r = 96, biome = "marsh" },
	{ name = "Ember Isle", x = 440, z = -460, r = 150, biome = "ember" }, -- late game, out past the north-east
	-- Smaller islands between and beyond the big ones (IslandFields.make recipes).
	{ name = "Driftwood Cay", x = -190, z = 300, r = 45, biome = "cay" }, -- food next to spawn
	{ name = "Coral Atoll", x = 190, z = 300, r = 58, biome = "atoll" }, -- palms round a lagoon
	{ name = "Silver Crags", x = -345, z = -110, r = 62, biome = "crags" }, -- silver, wolves
	{ name = "Gold Mesa", x = 345, z = -110, r = 64, biome = "mesa" }, -- gold on the terraces
	{ name = "Old Ruins", x = 0, z = -370, r = 72, biome = "ruins" }, -- far north, past Tide Isle
	{ name = "Skull Key", x = 480, z = 330, r = 34, biome = "skull", ring = false },
	{ name = "Gull Rock", x = -480, z = 330, r = 28, biome = "rockcay", ring = false },
	{ name = "Banana Isle", x = -340, z = 270, r = 78, biome = "fruit" }, -- banana palms and ponds, near the start
	{ name = "Tide Isle", x = 0, z = 0, r = 150, biome = "tide" }, -- the big middle island: a bit of everything, the place to explore and fight
	{ name = "Maw Rock", x = 0, z = 150, r = 72, biome = "maw", ring = false, hub = true }, -- the way down to the Maw, joined onto Tide Isle's south coast
	-- Nameless islands: no name on the map, no cave, one hand-built outpost each
	-- (see Outposts.lua). Always after the named ones.
	{ name = "Isle 1", x = -192, z = -55, r = 30, biome = "isle1", nameless = true, outpost = "stoneCircle" },
	{ name = "Isle 2", x = 184, z = -77, r = 32, biome = "isle2", nameless = true, outpost = "ruinedTower" },
	{ name = "Isle 3", x = -136, z = 144, r = 32, biome = "isle3", nameless = true, outpost = "dockMarket" },
	{ name = "Isle 4", x = 537, z = 90, r = 40, biome = "isle4", nameless = true, outpost = "hillTrader" },
	{ name = "Isle 5", x = -480, z = -260, r = 42, biome = "isle5", nameless = true, outpost = "hermit" },
	{ name = "Isle 6", x = 239, z = -412, r = 38, biome = "isle6", nameless = true, outpost = "lighthouse" },
	{ name = "Isle 7", x = -301, z = -437, r = 36, biome = "isle7", nameless = true, outpost = "shipwreck" },
	{ name = "Isle 8", x = 147, z = 133, r = 30, biome = "isle8", nameless = true, outpost = "fishingHut" },
	-- Wild islands: bigger nameless islands across the open sea, ten different kinds
	-- (forest, beach lagoon, rock, meadow, mesa, crescent, lakes, jungle, dunes, highland),
	-- each built at its own size and seed so no two look alike (see WILD below).
	{ name = "Wild 1", x = 528, z = -126, r = 42, biome = "wild_rocks", nameless = true },
	{ name = "Wild 2", x = -505, z = 43, r = 34, biome = "wild_lakes", nameless = true },
	{ name = "Wild 3", x = 98, z = 492, r = 42, biome = "wild_pine", nameless = true },
	{ name = "Wild 4", x = -546, z = -80, r = 38, biome = "wild_beach", nameless = true },
	{ name = "Wild 5", x = -41, z = 508, r = 42, biome = "wild_crescent", nameless = true },
	{ name = "Wild 6", x = -186, z = 520, r = 58, biome = "wild_mesa", nameless = true },
	{ name = "Wild 7", x = -544, z = 202, r = 46, biome = "wild_meadow", nameless = true },
	{ name = "Wild 8", x = -119, z = -476, r = 46, biome = "wild_highland", nameless = true },
	{ name = "Wild 9", x = 227, z = 548, r = 38, biome = "wild_dunes", nameless = true },
	{ name = "Wild 10", x = 364, z = 268, r = 46, biome = "wild_jungle", nameless = true },
	{ name = "Wild 11", x = 469, z = 195, r = 42, biome = "wild_mesa", nameless = true },
	{ name = "Wild 12", x = -436, z = -418, r = 50, biome = "wild_lakes", nameless = true },
	{ name = "Wild 13", x = 326, z = 460, r = 58, biome = "wild_crescent", nameless = true },
	{ name = "Wild 14", x = 144, z = -548, r = 42, biome = "wild_pine", nameless = true },
	{ name = "Wild 15", x = -361, z = 462, r = 34, biome = "wild_jungle", nameless = true },
	{ name = "Wild 16", x = -371, z = -317, r = 38, biome = "wild_dunes", nameless = true },
	{ name = "Wild 17", x = 561, z = -21, r = 34, biome = "wild_meadow", nameless = true },
	{ name = "Wild 18", x = 12, z = -551, r = 50, biome = "wild_beach", nameless = true },
	{ name = "Wild 19", x = 557, z = -245, r = 50, biome = "wild_rocks", nameless = true },
	{ name = "Wild 20", x = -240, z = -573, r = 54, biome = "wild_highland", nameless = true },
	{ name = "Wild 21", x = 386, z = -249, r = 34, biome = "wild_meadow", nameless = true },
	{ name = "Wild 22", x = 45, z = 598, r = 42, biome = "wild_pine", nameless = true },
	{ name = "Wild 23", x = 12, z = -220, r = 38, biome = "wild_rocks", nameless = true },
	{ name = "Wild 24", x = 579, z = 226, r = 34, biome = "wild_beach", nameless = true },
	{ name = "Wild 25", x = 251, z = -576, r = 34, biome = "wild_mesa", nameless = true },
	{ name = "Wild 26", x = -475, z = 428, r = 34, biome = "wild_dunes", nameless = true },
	{ name = "Wild 27", x = 458, z = 19, r = 34, biome = "wild_crescent", nameless = true },
	{ name = "Wild 28", x = -271, z = 409, r = 38, biome = "wild_jungle", nameless = true },
	{ name = "Wild 29", x = -368, z = -515, r = 34, biome = "wild_lakes", nameless = true },
	{ name = "Wild 30", x = 199, z = 435, r = 38, biome = "wild_highland", nameless = true },
	{ name = "Wild 31", x = -584, z = -208, r = 34, biome = "wild_meadow", nameless = true },
	{ name = "Wild 32", x = 452, z = 440, r = 34, biome = "wild_rocks", nameless = true },
	{ name = "Wild 33", x = -308, z = 560, r = 34, biome = "wild_mesa", nameless = true },
	{ name = "Wild 34", x = -123, z = -598, r = 34, biome = "wild_lakes", nameless = true },
	{ name = "Wild 35", x = 128, z = -442, r = 34, biome = "wild_crescent", nameless = true },
	{ name = "Wild 36", x = -589, z = 99, r = 34, biome = "wild_highland", nameless = true },
}
-- Built MapScale.H times bigger than the shapes above, and MapScale.Spread further apart.
for _, isl in ISLANDS do
	isl.x *= MapScale.Spread
	isl.z *= MapScale.Spread
	isl.r *= MapScale.H
end
WorldBuilder.Islands = ISLANDS
WorldBuilder.SpawnSpots = {} :: { { at: Vector3, place: string } }
WorldBuilder.TravelSpots = {} :: { [string]: Vector3 } -- one landing per island (Places.ISLANDS), see Travel.lua
-- The named islands only: these get caves, landmarks and names on the map.
local NAMED: { Island } = {}
for _, isl in ISLANDS do
	if not isl.nameless then
		table.insert(NAMED, isl)
	end
end

-- What grows where. `cluster` = trees per clump (min, max).
local BIOME_NODES = {
	-- Clover Island is zoned per leaf: { node, count, clump?, zone }.
	clover = {
		{ "Pine", 24, { 2, 4 }, zone = "pines" },
		{ "Bush", 3, zone = "pines" },
		{ "Boulder", 2, zone = "pines" },
		{ "Boulder", 13, zone = "rocks" },
		{ "Pine", 2, { 1, 1 }, zone = "rocks" },
		{ "Palm", 11, { 1, 3 }, zone = "palms" },
		{ "FruitPalm", 4, { 1, 2 }, zone = "palms" },
		{ "Bush", 3, zone = "palms" },
		{ "Bush", 8, zone = "meadow" },
		{ "Pine", 3, { 1, 2 }, zone = "meadow" },
		{ "Boulder", 2, zone = "meadow" },
		{ "SilverVein", 7, zone = "rocks" },
		{ "GoldVein", 2, zone = "rocks" },
		{ "SilverVein", 2, zone = "meadow" },
		{ "Pine", 3, { 1, 2 }, zone = "centre" },
		{ "Bush", 2, zone = "centre" },
		{ "CropPatch", 3, zone = "meadow" },
	},
	-- The other islands are zoned too (see IslandFields.lua). "*" = anywhere.
	hills = { -- wood: thick clumps in the western forest, open meadow to the south
		{ "Pine", 30, { 2, 4 }, zone = "forest" },
		{ "Bush", 3, zone = "forest" },
		{ "Boulder", 3, zone = "forest" },
		{ "Pine", 4, { 1, 2 }, zone = "meadow" },
		{ "Bush", 8, zone = "meadow" },
		{ "Palm", 5, { 1, 2 }, zone = "shore" },
		{ "CropPatch", 4, zone = "meadow" },
		{ "SilverVein", 4, zone = "forest" },
		{ "SilverVein", 2, zone = "meadow" },
	},
	rock = { -- stone: boulders all over the stepped cliffs
		{ "Boulder", 16, zone = "cliffs" },
		{ "SilverVein", 10, zone = "cliffs" },
		{ "GoldVein", 7, zone = "cliffs" },
		{ "SilverVein", 3, zone = "slope" },
		{ "Boulder", 3, zone = "slope" },
		{ "Pine", 5, { 1, 2 }, zone = "slope" },
		{ "Bush", 4, zone = "slope" },
	},
	snow = {
		{ "Pine", 14, { 1, 3 }, zone = "slopes" },
		{ "Boulder", 6, zone = "peak" },
		{ "GoldVein", 3, zone = "slopes" },
		{ "SilverVein", 4, zone = "slopes" },
		{ "Boulder", 2, zone = "shore" },
		{ "CropPatch", 4, zone = "slopes" },
	},
	marsh = { -- slime: pools on every islet
		{ "SlimePool", 8, zone = "*" },
		{ "Bush", 10, zone = "*" },
		{ "Pine", 2, { 1, 1 }, zone = "heart" },
		{ "CropPatch", 2, zone = "*" },
	},
	ember = {
		{ "Boulder", 9, zone = "slopes" },
		{ "Boulder", 3, zone = "camp" },
		-- The lowland round the volcano: burnt woods, ash and a little silver.
		{ "Pine", 8, { 1, 3 }, zone = "lowland" },
		{ "Bush", 5, zone = "lowland" },
		{ "Boulder", 6, zone = "lowland" },
		{ "SilverVein", 2, zone = "lowland" },
		{ "Palm", 3, { 1, 1 }, zone = "shore" },
	},
	-- Recipe islands are zoned shore / inland / peak.
	cay = {
		{ "Palm", 10, { 1, 3 }, zone = "inland" },
		{ "Palm", 4, { 1, 1 }, zone = "shore" },
		{ "Bush", 7, zone = "inland" },
		{ "Boulder", 5, zone = "*" },
		{ "SilverVein", 2, zone = "peak" },
		{ "Pine", 3, { 1, 2 }, zone = "peak" },
		{ "FruitPalm", 2, { 1, 1 }, zone = "inland" },
		{ "CropPatch", 2, zone = "inland" },
	},
	atoll = {
		{ "Palm", 13, { 1, 3 }, zone = "inland" },
		{ "FruitPalm", 4, { 1, 2 }, zone = "inland" },
		{ "Bush", 6, zone = "inland" },
		{ "Boulder", 6, zone = "shore" },
		{ "SilverVein", 2, zone = "peak" },
	},
	crags = { -- silver
		{ "SilverVein", 10, zone = "inland" },
		{ "SilverVein", 4, zone = "peak" },
		{ "GoldVein", 2, zone = "peak" },
		{ "Boulder", 10, zone = "inland" },
		{ "Pine", 6, { 1, 2 }, zone = "inland" },
	},
	mesa = { -- gold
		{ "GoldVein", 10, zone = "inland" },
		{ "GoldVein", 4, zone = "peak" },
		{ "Boulder", 8, zone = "*" },
		{ "Bush", 4, zone = "inland" },
		{ "Palm", 4, { 1, 1 }, zone = "shore" },
	},
	ruins = {
		{ "Pine", 20, { 2, 4 }, zone = "inland" },
		{ "Bush", 6, zone = "inland" },
		{ "Boulder", 6, zone = "*" },
		{ "SilverVein", 3, zone = "inland" },
		{ "GoldVein", 3, zone = "peak" },
	},
	skull = {
		{ "Boulder", 6, zone = "*" },
		{ "SilverVein", 2, zone = "*" },
		{ "GoldVein", 3, zone = "*" },
	},
	maw = {
		{ "Boulder", 8, zone = "*" },
		{ "SilverVein", 2, zone = "*" },
	},
	rockcay = {
		{ "Boulder", 4, zone = "*" },
		{ "Palm", 2, { 1, 1 }, zone = "shore" },
	},
	fruit = { -- Banana Isle: groves of banana palms, berry bushes round the ponds
		{ "BananaPalm", 18, { 2, 4 }, zone = "inland" },
		{ "Palm", 6, { 1, 2 }, zone = "shore" },
		{ "Bush", 10, zone = "inland" },
		{ "Boulder", 3, zone = "*" },
		{ "CropPatch", 4, zone = "inland" },
	},
}

-- Islets: four plantings, round in turn (see the ISLANDS list).
local ISLET_NODES = {
	palm = { { "Palm", 4, { 1, 3 }, zone = "*" }, { "FruitPalm", 1, { 1, 1 }, zone = "shore" }, { "Bush", 2, zone = "inland" }, { "CropPatch", 1, zone = "inland" } },
	rock = { { "Boulder", 5, zone = "*" }, { "SilverVein", 3, zone = "peak" }, { "GoldVein", 1, zone = "*" }, { "Bush", 1, zone = "inland" } },
	grass = { { "Pine", 3, { 1, 2 }, zone = "inland" }, { "Bush", 3, zone = "*" }, { "SilverVein", 1, zone = "*" }, { "CropPatch", 2, zone = "inland" }, { "Boulder", 1, zone = "*" } },
	sand = { { "Palm", 2, { 1, 2 }, zone = "*" }, { "Boulder", 2, zone = "shore" }, { "Bush", 1, zone = "inland" } },
}
for i, kind in { "palm", "rock", "grass", "sand", "palm", "rock", "grass", "sand", "palm", "rock", "grass", "sand", "palm", "rock", "grass", "sand" } do
	BIOME_NODES["islet" .. i] = ISLET_NODES[kind]
end

-- The nameless islands borrow a planting from the small named ones.
BIOME_NODES.isle1 = { -- grassy foot under a rocky crown
	{ "Pine", 6, { 1, 3 }, zone = "inland" },
	{ "Bush", 4, zone = "inland" },
	{ "Boulder", 6, zone = "peak" },
	{ "SilverVein", 2, zone = "peak" },
	{ "Palm", 2, { 1, 1 }, zone = "shore" },
	{ "CropPatch", 2, zone = "inland" },
}
BIOME_NODES.isle2 = BIOME_NODES.crags
BIOME_NODES.isle3 = {
	{ "Palm", 6, { 1, 3 }, zone = "inland" },
	{ "Pine", 4, { 1, 2 }, zone = "peak" },
	{ "Bush", 6, zone = "inland" },
	{ "Boulder", 4, zone = "*" },
	{ "FruitPalm", 2, { 1, 1 }, zone = "shore" },
	{ "CropPatch", 2, zone = "inland" },
}
BIOME_NODES.isle4 = BIOME_NODES.ruins
BIOME_NODES.isle5 = BIOME_NODES.fruit
BIOME_NODES.isle6 = {
	{ "Boulder", 8, zone = "*" },
	{ "SilverVein", 3, zone = "inland" },
	{ "GoldVein", 2, zone = "peak" },
	{ "Bush", 3, zone = "shore" },
}
BIOME_NODES.isle7 = {
	{ "Palm", 8, { 1, 3 }, zone = "inland" },
	{ "Boulder", 5, zone = "*" },
	{ "Bush", 4, zone = "inland" },
	{ "SilverVein", 1, zone = "peak" },
}
BIOME_NODES.isle8 = {
	{ "Pine", 6, { 1, 3 }, zone = "inland" },
	{ "Palm", 3, { 1, 2 }, zone = "shore" },
	{ "Bush", 5, zone = "inland" },
	{ "Boulder", 4, zone = "*" },
	{ "CropPatch", 2, zone = "inland" },
}

-- Wild islands: one planting per kind, for an island of radius 46 (grown to fit).
BIOME_NODES.wild_pine = { { "Pine", 18, { 2, 4 }, zone = "inland" }, { "Bush", 4, zone = "inland" }, { "Boulder", 4, zone = "*" }, { "SilverVein", 2, zone = "peak" }, { "CropPatch", 1, zone = "inland" } }
BIOME_NODES.wild_beach = { { "Palm", 12, { 1, 3 }, zone = "inland" }, { "FruitPalm", 3, { 1, 2 }, zone = "shore" }, { "Bush", 3, zone = "inland" }, { "Boulder", 3, zone = "shore" }, { "CropPatch", 1, zone = "inland" } }
BIOME_NODES.wild_rocks = { { "Boulder", 12, zone = "*" }, { "SilverVein", 4, zone = "inland" }, { "GoldVein", 3, zone = "peak" }, { "Bush", 2, zone = "shore" }, { "Pine", 2, { 1, 1 }, zone = "inland" } }
BIOME_NODES.wild_meadow = { { "Bush", 12, zone = "inland" }, { "CropPatch", 4, zone = "inland" }, { "Pine", 4, { 1, 2 }, zone = "inland" }, { "Boulder", 3, zone = "*" }, { "SilverVein", 1, zone = "peak" } }
BIOME_NODES.wild_mesa = { { "GoldVein", 4, zone = "peak" }, { "Boulder", 8, zone = "*" }, { "Palm", 3, { 1, 1 }, zone = "shore" }, { "Bush", 3, zone = "inland" }, { "SilverVein", 2, zone = "inland" } }
BIOME_NODES.wild_crescent = { { "Palm", 8, { 1, 3 }, zone = "inland" }, { "BananaPalm", 4, { 1, 2 }, zone = "inland" }, { "Bush", 4, zone = "inland" }, { "Boulder", 3, zone = "*" } }
BIOME_NODES.wild_lakes = { { "Bush", 8, zone = "inland" }, { "Pine", 6, { 1, 3 }, zone = "inland" }, { "CropPatch", 3, zone = "inland" }, { "Boulder", 3, zone = "*" }, { "SlimePool", 2, zone = "inland" } }
BIOME_NODES.wild_jungle = { { "Pine", 8, { 2, 3 }, zone = "inland" }, { "Palm", 8, { 2, 3 }, zone = "*" }, { "FruitPalm", 3, { 1, 2 }, zone = "inland" }, { "Bush", 8, zone = "inland" }, { "Boulder", 2, zone = "*" } }
BIOME_NODES.wild_dunes = { { "Palm", 4, { 1, 2 }, zone = "*" }, { "Boulder", 6, zone = "*" }, { "Bush", 2, zone = "inland" }, { "SilverVein", 2, zone = "*" }, { "GoldVein", 1, zone = "peak" } }
BIOME_NODES.wild_highland = { { "Pine", 8, { 1, 3 }, zone = "inland" }, { "Boulder", 8, zone = "peak" }, { "SilverVein", 3, zone = "peak" }, { "GoldVein", 2, zone = "peak" }, { "Bush", 3, zone = "shore" } }

BIOME_NODES.tide = { -- Tide Isle: a bit of everything, by quarter
	{ "Pine", 26, { 2, 4 }, zone = "forest" },
	{ "Bush", 5, zone = "forest" },
	{ "Boulder", 3, zone = "forest" },
	{ "Boulder", 14, zone = "rocks" },
	{ "SilverVein", 5, zone = "rocks" },
	{ "GoldVein", 4, zone = "rocks" },
	{ "SunstoneVein", 1, { 1, 2 }, zone = "rocks" },
	{ "Pine", 3, { 1, 2 }, zone = "rocks" },
	{ "Palm", 12, { 1, 3 }, zone = "dunes" },
	{ "FruitPalm", 4, { 1, 2 }, zone = "dunes" },
	{ "BananaPalm", 3, { 1, 2 }, zone = "dunes" },
	{ "Boulder", 3, zone = "dunes" },
	{ "Bush", 8, zone = "meadow" },
	{ "Pine", 3, { 1, 2 }, zone = "meadow" },
	{ "SlimePool", 3, zone = "meadow" },
	{ "CropPatch", 4, zone = "meadow" },
	{ "Boulder", 2, zone = "meadow" },
	{ "Bush", 2, zone = "centre" },
	{ "Pine", 2, { 1, 2 }, zone = "centre" },
	{ "CropPatch", 1, zone = "centre" },
	{ "Palm", 4, { 1, 1 }, zone = "shore" },
}

-- Wild crops (seeds for plant boxes) grow wherever wild crop patches do, plus a few
-- on Clover Island's meadow and the shore of every island so they're easy to find.
do
	local WILD = { "WildCarrots", "WildPotatoes", "WildMelons" }
	local seen = {} -- some biomes share one planting list: add to each list once
	for biome, list in BIOME_NODES do
		if seen[list] then
			continue
		end
		seen[list] = true
		local extra = {}
		local found = false
		for _, e in list do
			if e[1] == "CropPatch" then
				found = true
				for k, w in WILD do
					table.insert(extra, { w, math.max(1, math.ceil(e[2] * (if k == 3 then 0.5 else 0.8))), zone = e.zone })
				end
			end
		end
		if not found and biome ~= "ember" then
			local small = string.match(biome, "^isle") ~= nil -- isles and islets: one patch of each
			for k, w in WILD do
				table.insert(extra, { w, if small or k == 3 then 1 else 2, zone = "*" })
			end
		end
		if biome == "clover" then
			for k, w in WILD do
				table.insert(extra, { w, if k == 3 then 3 else 5, zone = "meadow" })
				table.insert(extra, { w, 2, zone = "palms" })
			end
		end
		for _, e in extra do
			table.insert(list, e)
		end
	end
end


-- Resized recipes: clusters, islets and the extra nameless islands are each built from
-- an islet or isle recipe at their own size (and with their own seed, so no two look
-- the same), with node counts grown to match the extra land.
do
	local TEMPLATES = {}
	for i = 1, 16 do
		table.insert(TEMPLATES, "islet" .. i)
	end
	for _, k in { "isle1", "isle3", "isle5", "isle7", "isle8" } do
		table.insert(TEMPLATES, k)
	end
	local H = MapScale.H
	for i, isl in ISLANDS do
		if not isl.nameless then
			continue
		end
		if isl.biome == "gen" then
			isl.biome = TEMPLATES[(i * 7) % #TEMPLATES + 1]
		end
		local template = IslandFields[isl.biome]
		local spec = template and template.spec
		local r = isl.r / H
		if spec and (math.abs(spec.r - r) > 0.5 or string.sub(isl.biome, 1, 5) == "wild_") then
			local copy = table.clone(spec)
			copy.r = r
			copy.seed = spec.seed + i * 13
			copy.peak = spec.peak * math.clamp((r / spec.r) ^ 0.5, 1, 1.6)
			if string.sub(isl.biome, 1, 5) == "wild_" then
				-- Wild islands vary within their kind: height, hills, ponds and spires.
				local vary = Random.new(i * 31 + 7)
				copy.peak *= vary:NextNumber(0.75, 1.3)
				copy.hills = math.max(1, (spec.hills or 3) + vary:NextInteger(-1, 2))
				copy.ponds = (spec.ponds or 0) + (if vary:NextNumber() < 0.3 then 1 else 0)
				copy.spires = (spec.spires or 0) + (if vary:NextNumber() < 0.25 then vary:NextInteger(1, 3) else 0)
			end
			local key = "sized" .. i
			IslandFields[key] = IslandFields.make(copy)
			local grow = (r / spec.r) ^ 2
			local list = {}
			for _, e in BIOME_NODES[isl.biome] or {} do
				local n = table.clone(e)
				n[2] = math.max(1, math.round(e[2] * grow))
				table.insert(list, n)
			end
			BIOME_NODES[key] = list
			isl.field = key
		end
	end
end

-- Spacing, in studs. Island Tribes keeps trees 20-40 studs apart with open ground
-- between, so you can always see the next one.
local CLUMP_SPACING = 36 -- between clumps of trees
local IN_CLUMP_SPACING = 12 -- between trees in one clump (room to walk between)
local NODE_SPACING = 18 -- between any other nodes

local function lerpColor(a: Color3, b: Color3, t: number)
	return a:Lerp(b, t)
end

local function island(terrain: Terrain, isl: Island)
	local x, z, r = isl.x, isl.z, isl.r
	if isl.biome == "clover" then
		CloverIsland.fill(terrain, x, z)
		return
	end
	local field = IslandFields[isl.field or isl.biome]
	if field then
		IslandFields.fill(field, terrain, x, z)
		return
	end
	local top = if isl.biome == "beach" then "Sand" else "Grass"
	-- Sand shelves stepping down into the water, then the beach.
	for k = 4, 1, -1 do
		terrain:FillCylinder(CFrame.new(x, 1.5 - k * 7 - 20, z), 40, r + 16 + k * 12, Enum.Material.Sand)
	end
	terrain:FillCylinder(CFrame.new(x, 1.5 - 20, z), 40, r + 16, Enum.Material.Sand)

	local core = {
		beach = Enum.Material.Grass,
		hills = Enum.Material.Grass,
		rock = Enum.Material.Rock,
		snow = Enum.Material.Snow,
		marsh = Enum.Material.Grass,
		ember = Enum.Material.Basalt,
	}
	local coreR = if top == "Sand" then r * 0.5 else r
	terrain:FillCylinder(CFrame.new(x, 3 - 20, z), 40, coreR, core[isl.biome])

	if isl.biome == "hills" then
		-- Rolling hills (no inland lakes: they read as stray pools).
		for _ = 1, 7 do
			local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, r * 0.6)
			local rad = rng:NextNumber(20, 38)
			terrain:FillBall(Vector3.new(x + math.cos(a) * d, -rad * 0.6, z + math.sin(a) * d), rad, Enum.Material.Grass)
		end
	elseif isl.biome == "rock" then
		-- Steep rock cliffs along the coast, grass between.
		terrain:FillCylinder(CFrame.new(x, 3.2 - 20, z), 40, r * 0.55, Enum.Material.Grass)
		for _ = 1, 9 do
			local a = rng:NextNumber(0, math.pi * 2)
			local rad = rng:NextNumber(14, 22)
			local d = r - rad * 0.35
			terrain:FillBall(Vector3.new(x + math.cos(a) * d, -rad * 0.1, z + math.sin(a) * d), rad, Enum.Material.Rock)
		end
	elseif isl.biome == "snow" then
		terrain:FillBall(Vector3.new(x, -16, z), 50, Enum.Material.Rock)
		terrain:FillBall(Vector3.new(x, -4, z), 40, Enum.Material.Snow)
	elseif isl.biome == "marsh" then
		for _ = 1, 5 do
			local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, r * 0.7)
			terrain:FillCylinder(CFrame.new(x + math.cos(a) * d, 2.4, z + math.sin(a) * d), 2, rng:NextNumber(8, 14), Enum.Material.Mud)
		end
	elseif isl.biome == "ember" then
		-- The late-game middle: a dark volcano ringed by cliffs.
		for _ = 1, 10 do
			local a = rng:NextNumber(0, math.pi * 2)
			local rad = rng:NextNumber(16, 26)
			local d = r - rad * 0.3
			terrain:FillBall(Vector3.new(x + math.cos(a) * d, -rad * 0.05, z + math.sin(a) * d), rad, Enum.Material.Basalt)
		end
		terrain:FillBall(Vector3.new(x, -30, z), 70, Enum.Material.Basalt)
		terrain:FillBall(Vector3.new(x, 26, z), 26, Enum.Material.Basalt)
		terrain:FillCylinder(CFrame.new(x, 50, z), 6, 9, Enum.Material.CrackedLava)
	end
end

local function buildTerrain()
	local terrain = WorldBake.terrain
	terrain:Clear()
	terrain.WaterColor = Color3.fromRGB(64, 150, 160) -- bright turquoise shallows
	terrain.WaterTransparency = 0.82 -- clear enough to see the sand shelf fall away
	terrain.WaterReflectance = 1
	terrain.WaterWaveSize = 0.16
	terrain.WaterWaveSpeed = 10
	-- Animated long grass (Roblox only grows it on Grass, so all green ground is Grass), like the footage. Not settable
	-- from scripts on every engine version, so default.project.json sets it too.
	pcall(function()
		(terrain :: any).Decoration = true
	end)
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(142, 172, 58)) -- bright, warm green like the footage
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(178, 156, 70)) -- autumn grass (Old Ruins)
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(228, 212, 168))
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(112, 104, 94))
	terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(44, 42, 46))
	terrain:SetMaterialColor(Enum.Material.Sandstone, Color3.fromRGB(196, 128, 82))
	terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(96, 80, 56))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(150, 118, 78))
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(236, 242, 246))
	terrain:SetMaterialColor(Enum.Material.Glacier, Color3.fromRGB(176, 214, 232))
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(74, 74, 78))
	terrain:SetMaterialColor(Enum.Material.CrackedLava, Color3.fromRGB(240, 100, 36))

	-- Ocean and sea floor
	local V = MapScale.V
	local extent = 0
	for _, isl in ISLANDS do
		extent = math.max(extent, math.abs(isl.x) + isl.r, math.abs(isl.z) + isl.r)
	end
	local sea = (extent + 600) * 2 -- open water well past the outer islands
	terrain:FillBlock(CFrame.new(0, -18 * V, 0), Vector3.new(sea, 36 * V, sea), Enum.Material.Water)
	-- A thick sand bed under the whole sea: SeaFloor scoops basins out of it later.
	local bedTop, bedBottom = -36 * V, -240 -- well below the deepest basin, so no basin ever opens to the void
	local CH = 2048
	for bx = -sea / 2, sea / 2 - 1, CH do
		for bz = -sea / 2, sea / 2 - 1, CH do
			local w, d = math.min(CH, sea / 2 - bx), math.min(CH, sea / 2 - bz)
			terrain:FillBlock(CFrame.new(bx + w / 2, (bedTop + bedBottom) / 2, bz + d / 2), Vector3.new(w, bedTop - bedBottom, d), Enum.Material.Sand)
		end
		task.wait()
	end

	if not WorldBake.baked then
		for _, isl in ISLANDS do
			island(terrain, isl)
		end
	end

	-- Wet sand: the strip of beach the waves reach is darker and smoother than the dry
	-- sand above it (Salt is otherwise unused, so it's free to be "wet sand").
	terrain:SetMaterialColor(Enum.Material.Salt, Color3.fromRGB(176, 150, 106))
	for _, isl in ISLANDS do
		local r = isl.r + 40
		local region = Region3.new(Vector3.new(isl.x - r, -4, isl.z - r), Vector3.new(isl.x + r, 4, isl.z + r)):ExpandToGrid(4)
		pcall(function()
			terrain:ReplaceMaterial(region, 4, Enum.Material.Sand, Enum.Material.Salt)
		end)
	end
end

local function groundAt(x: number, z: number): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = false
	return workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), params)
end

local NO_GROW = { [Enum.Material.Water] = true, [Enum.Material.CrackedLava] = true, [Enum.Material.Mud] = true }

local settleParams = RaycastParams.new()
settleParams.FilterType = Enum.RaycastFilterType.Include

-- Sinks a model until its whole footprint touches the ground: on a slope the downhill
-- side would otherwise float. Looks under the corners of its base and drops it to the
-- lowest one (plus a little, so it sits in the ground rather than on it).
local function settle(model: Model, pos: Vector3, extra: number?)
	settleParams.FilterDescendantsInstances = { workspace.Terrain }
	local _, size = model:GetBoundingBox()
	local rx, rz = math.min(size.X * 0.32, 3), math.min(size.Z * 0.32, 3) -- the base, not a canopy
	local low = pos.Y
	for _, off in { Vector3.new(rx, 0, 0), Vector3.new(-rx, 0, 0), Vector3.new(0, 0, rz), Vector3.new(0, 0, -rz), Vector3.new(rx, 0, rz) * 0.7, Vector3.new(-rx, 0, -rz) * 0.7 } do
		local from = pos + off + Vector3.new(0, 6, 0)
		local hit = workspace:Raycast(from, Vector3.new(0, -16, 0), settleParams)
		if hit then
			low = math.min(low, hit.Position.Y)
		end
	end
	local drop = pos.Y - low + (extra or 0)
	if drop > 0 then
		model:PivotTo(model:GetPivot() - Vector3.new(0, drop, 0))
	end
end
WorldBuilder.settle = settle

local function spawnNode(nodeFolder: Folder, nodeType: string, pos: Vector3)
	local model = makeNode(nodeType, CFrame.new(pos - Vector3.new(0, 0.3, 0)))
	local sink = 0.2
	if nodeType == "Boulder" then
		-- Bedded into the ground a little, not perched on it.
		local _, size = model:GetBoundingBox()
		sink = size.Y * 0.15
	end
	settle(model, pos, sink)
	model.Name = nodeType
	model:SetAttribute("NodeType", nodeType)
	model:SetAttribute("DisplayName", Nodes[nodeType].name)
	model:SetAttribute("HP", Nodes[nodeType].hp)
	model:SetAttribute("MaxHP", Nodes[nodeType].hp)
	model:SetAttribute("Depleted", false)
	model.Parent = nodeFolder
	return model
end

-- A spot on this island that is dry, not too steep, and `spacing` away from everything taken.
-- Keep the exact 3D spacing rule, but only compare nearby occupied cells.
type GrowthGrid = { [number]: { Vector3 } }
local function indexGrowth(grid: GrowthGrid, p: Vector3)
	local key = math.floor(p.X / CLUMP_SPACING) * 100000 + math.floor(p.Z / CLUMP_SPACING)
	local bucket = grid[key]
	if not bucket then
		bucket = {}
		grid[key] = bucket
	end
	table.insert(bucket,p)
end

local function growthClear(grid: GrowthGrid, p: Vector3, spacing: number): boolean
	for x=math.floor((p.X-spacing)/CLUMP_SPACING),math.floor((p.X+spacing)/CLUMP_SPACING) do
		for z=math.floor((p.Z-spacing)/CLUMP_SPACING),math.floor((p.Z+spacing)/CLUMP_SPACING) do
			local bucket = grid[x*100000+z]
			if bucket then
				for _,other in bucket do
					if (other-p).Magnitude < spacing then return false end
				end
			end
		end
	end
	return true
end

local function findSpot(
	isl: Island,
	taken: { Vector3 },
	spacing: number,
	near: Vector3?,
	nearRadius: number?,
	zone: string?,
	grid: GrowthGrid?
): Vector3?
	for _ = 1, 30 do
		local px, pz
		if near then
			local a = rng:NextNumber(0, math.pi * 2)
			local d = rng:NextNumber(spacing, nearRadius or spacing * 1.4)
			px, pz = near.X + math.cos(a) * d, near.Z + math.sin(a) * d
		else
			local a = rng:NextNumber(0, math.pi * 2)
			local d = math.sqrt(rng:NextNumber()) * (isl.r + 10)
			px, pz = isl.x + math.cos(a) * d, isl.z + math.sin(a) * d
		end
		local zoneOk = true
		local rx, rz = (px - isl.x) / MapScale.H, (pz - isl.z) / MapScale.H -- the zone maps are at 1x
		local field = if isl.biome == "clover" then CloverIsland else IslandFields[isl.field or isl.biome]
		if field then
			zoneOk = field.canGrow(rx, rz) and (zone == nil or zone == "*" or field.zoneAt(rx, rz) == zone)
		end
		local hit = zoneOk and groundAt(px, pz)
		if hit and not NO_GROW[hit.Material] and hit.Position.Y > 0.8 and hit.Normal.Y > 0.8 then
			if grid then
				if growthClear(grid,hit.Position,spacing) then return hit.Position end
				continue
			end
			local ok = true
			for _, other in taken do
				if (other - hit.Position).Magnitude < spacing then
					ok = false
					break
				end
			end
			if ok then
				return hit.Position
			end
		end
	end
	return nil
end

local function populate(nodeFolder: Folder, isl: Island, taken: { Vector3 })
	local grid: GrowthGrid = {}
	for _,p in taken do indexGrowth(grid,p) end
	currentBiome = isl.biome
	for _, entry in BIOME_NODES[isl.field or isl.biome] do
		local nodeType, clump, zone = entry[1], entry[3], entry.zone
		-- Same density as the hand-tuned 1x map (scaled by Density), over more land.
		local count = math.max(1, math.round(entry[2] * MapScale.H * MapScale.H * MapScale.Density))
		if nodeType == "Boulder" then
			-- Rocks: well under half as many, in groups of one to three with open ground
			-- between, rather than sprinkled evenly over every slope.
			count = math.max(1, math.round(count * 0.4))
			clump = clump or { 1, 3 }
		end
		if nodeType == "Tree" or nodeType == "Palm" or nodeType == "Pine" then
			-- Fewer trees, so islands have open meadows between the groves.
			count = math.max(1, math.round(count * 0.65))
		end
		if nodeType == "Bush" then
			-- About half as many bushes, in loose groups of one to three, so they don't
			-- read as the same bush stamped evenly over every meadow.
			count = math.max(1, math.round(count * 0.5))
			clump = clump or { 1, 3 }
		end
		if Nodes[nodeType] and Nodes[nodeType].ore then
			-- Ore veins in small seams of two or three rather than dotted evenly about.
			clump = clump or { 2, 3 }
		end
		local made = 0
		for _ = 1, count * 3 do
			if made >= count then
				break
			end
			if clump then
				-- Trees grow alone or in small clumps, with open ground between clumps.
				local centre = findSpot(isl, taken, if zone then CLUMP_SPACING * 0.75 else CLUMP_SPACING, nil, nil, zone, grid)
				if centre then
					local size = rng:NextInteger(clump[1], clump[2])
					local clumpTaken = {}
					spawnNode(nodeFolder, nodeType, centre)
					table.insert(clumpTaken, centre)
					made += 1
					for _ = 2, size do
						if made >= count then
							break
						end
						local spot = findSpot(isl, clumpTaken, IN_CLUMP_SPACING, centre, IN_CLUMP_SPACING * 1.6, zone)
						if spot then
							spawnNode(nodeFolder, nodeType, spot)
							table.insert(clumpTaken, spot)
							made += 1
						end
					end
					for _, p in clumpTaken do
						indexGrowth(grid,p)
						table.insert(taken, p)
					end
				end
			else
				local spot = findSpot(isl, taken, if zone then NODE_SPACING * 0.75 else NODE_SPACING, nil, nil, zone, grid)
				if spot then
					spawnNode(nodeFolder, nodeType, spot)
					indexGrowth(grid,spot)
					table.insert(taken, spot)
					made += 1
				end
			end
		end
	end
end

-- Caves ---------------------------------------------------------------------------
-- The advanced ores only grow underground (or come from world events, see Events.lua).
-- Stone Shelf has its own hand-carved cave (IslandFields), and Caves.lua runs a
-- network under the whole map. The deeper the chamber, the better the ore.
-- { node, count, chance? }: chance is the odds that this entry appears at all.
-- Each layer's chambers hold the same common ores; the good ones are out in the
-- side pockets, and the end-game ones mostly in the hidden crystal caves.
local CAVE_NODES = {
	upper = { { "Boulder", 1 }, { "SilverVein", 1, 0.6 } },
	lower = { { "SilverVein", 1 }, { "GoldVein", 1, 0.5 } },
	deep = { { "GoldVein", 1 }, { "SunstoneVein", 1, 0.4 } },
	-- Side pockets at the end of crawlways: usually the layer's better ore, rarely more.
	pocket_lower = { { "GoldVein", 1, 0.65 }, { "DiamondCluster", 1, 0.17 } },
	pocket_deep = { { "SunstoneVein", 1, 0.65 }, { "DiamondCluster", 1, 0.33 }, { "AmethystGeode", 1, 0.1 } },
	-- The hidden crystal caves: the only place Amethyst grows.
	crystal = { { "DiamondCluster", 1 }, { "AmethystGeode", 1, 0.5 } },
	abyss = { { "SunstoneVein", 1 }, { "DiamondCluster", 1, 0.4 }, { "AmethystGeode", 1, 0.05 } },
	lair = {},
}
-- Odd ores along the halls, by depth (and never the rare ones).
local HALL_ORE = { upper = "SilverVein", lower = "SilverVein", deep = "GoldVein", abyss = "SunstoneVein" }
local CRYSTAL_GLOW = { Color3.fromRGB(120, 200, 255), Color3.fromRGB(190, 140, 255), Color3.fromRGB(120, 255, 210) }
local TORCH_GLOW = Color3.fromRGB(255, 170, 80)

local function terrainParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	return params
end

-- Raycast down inside a cave from `from` to find the floor.
local function caveFloorAt(x: number, z: number, from: number): RaycastResult?
	return workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, -40, 0), terrainParams())
end

-- A cluster of glowing crystals growing out of a cave surface (floor, wall or roof):
-- shards fan out round the surface's normal, a few long ones and more short ones,
-- each a slightly different shade. The deep caves' light, and a sign of rare ore.
local function crystal(parent: Instance, pos: Vector3, color: Color3, big: boolean?, normal: Vector3?)
	local up = normal or Vector3.yAxis
	local k = (if big then 2 else 1) * rng:NextNumber(0.7, 1.3)
	local count = rng:NextInteger(if big then 5 else 3, if big then 9 else 6)
	local cluster = Instance.new("Model")
	cluster.Name = "CaveCrystal"
	for i = 1, count do
		local lean = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * (if i == 1 then 0.15 else 0.65)
		local dir = (up + lean).Unit
		local long = if i <= 2 then rng:NextNumber(2.2, 3.6) else rng:NextNumber(0.8, 2.2)
		local w = rng:NextNumber(0.45, 0.8) * k * (if i <= 2 then 1.15 else 0.85)
		local base = pos + Vector3.new(rng:NextNumber(-0.8, 0.8), rng:NextNumber(-0.8, 0.8), rng:NextNumber(-0.8, 0.8)) * k - up * 0.3
		local length = long * k
		local right = dir:Cross(if math.abs(dir.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis).Unit
		local cf = CFrame.fromMatrix(base + dir * length / 2, right, dir) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		local shard = Instance.new("Part")
		shard.Name = "Shard"
		shard.Anchored = true
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CastShadow = false
		shard.Size = Vector3.new(w, length, w)
		shard.CFrame = cf
		shard.Material = if i % 3 == 0 then Enum.Material.Glass else Enum.Material.Neon
		shard.Transparency = if i % 3 == 0 then 0.2 else 0
		local h, sat, val = color:ToHSV()
		shard.Color = Color3.fromHSV((h + rng:NextNumber(-0.03, 0.03)) % 1, math.clamp(sat * rng:NextNumber(0.75, 1.1), 0, 1), math.clamp(val * rng:NextNumber(0.8, 1), 0, 1))
		shard.Parent = cluster
		if i == 1 then
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = (if big then 24 else 16) * rng:NextNumber(0.85, 1.15)
			light.Brightness = 0.8
			light.Shadows = false
			light.Parent = shard
		end
	end
	cluster.Parent = parent
end

-- A random direction out from a tunnel's middle, more often sideways or down than up,
-- so crystals end up on walls, floor and now and then the roof.
local function surfaceDir(): Vector3
	local y = rng:NextNumber(-1, 0.6)
	local a = rng:NextNumber(0, math.pi * 2)
	local flat = math.sqrt(math.max(0, 1 - y * y))
	return Vector3.new(math.cos(a) * flat, y, math.sin(a) * flat)
end

-- A torch stuck in the wall: the shallow caves are lit by people, not crystals.
-- Torches already placed, so none end up crowded together (chamber rings, tunnels
-- and ladder lanterns all meet at the same spots).
local torchSpots: { Vector3 } = {}
local TORCH_GAP = 16
local function torch(parent: Instance, wall: Vector3, normal: Vector3)
	for _, o in torchSpots do
		if (o - wall).Magnitude < TORCH_GAP then
			return
		end
	end
	table.insert(torchSpots, wall)
	local m = Instance.new("Model")
	m.Name = "CaveTorch"
	local out = Vector3.new(normal.X, 0, normal.Z)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
	local base = wall + out * 0.6
	local stick = part(m, {
		Name = "Stick",
		Size = Vector3.new(0.35, 2.2, 0.35),
		CFrame = CFrame.lookAt(base, base + out) * CFrame.Angles(math.rad(-55), 0, 0) * CFrame.new(0, 0.9, 0),
		Color = Color3.fromRGB(96, 64, 40),
		Material = Enum.Material.Wood,
	})
	stick.CanCollide = false
	local flame = part(m, {
		Name = "Flame",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 0.55,
		CFrame = stick.CFrame * CFrame.new(0, 1.3, 0),
		Color = TORCH_GLOW,
		Material = Enum.Material.Neon,
	})
	flame.CanCollide = false
	flame.CanQuery = false
	Flames.add(flame, { size = 1.5, colour = Color3.fromRGB(255, 150, 60), tip = Color3.fromRGB(255, 220, 120) })
	local light = Instance.new("PointLight")
	light.Color = TORCH_GLOW
	light.Range = 16
	light.Brightness = 0.8
	light.Shadows = false
	light.Parent = flame
	m.Parent = parent
end

-- tunnels: { points, r, kind }; chambers: { pos = floor centre, r, tier };
-- pockets: { pos, tier }.
local function dressCaves(nodeFolder: Folder, chambers: { any }, tunnels: { any }, pockets: { any })
	local decor = workspace:FindFirstChild("CaveLights") or Instance.new("Folder")
	decor.Name = "CaveLights"
	decor.Parent = workspace
	local params = terrainParams()
	local taken = {}
	local function free(pos: Vector3, gap: number): boolean
		for _, o in taken do
			if (o - pos).Magnitude < gap then
				return false
			end
		end
		return true
	end

	-- Along every tunnel: torches on the walls up high, crystals on the floor deep
	-- down, and now and then a common ore in the halls.
	for n, t in tunnels do
		if t.kind ~= "ravine" then
			local pts = Caves.samples(t.points)
			local every = if t.kind == "hall" then rng:NextInteger(9, 11) else rng:NextInteger(8, 10) -- samples (3 studs each)
			local sinceOre = 0
			for i = 1, #pts - 1, every do
				local p, q = pts[i], pts[i + 1]
				local tier = Caves.tierAt(p.Y)
				local dir = Vector3.new(q.X - p.X, 0, q.Z - p.Z)
				-- Torches all through the upper and lower caves, every other beat deeper down
				-- (crystals light the beats between).
				local lit = tier == "upper" or tier == "lower" or (i // every) % 2 == 0
				if lit and dir.Magnitude > 0 then
					local side = Vector3.new(-dir.Z, 0, dir.X).Unit * (if (i // every) % 2 == 0 then 1 else -1)
					local hit = workspace:Raycast(p, side * (t.r + 6), params)
					if hit then
						torch(decor, hit.Position, hit.Normal)
					end
				elseif rng:NextNumber() < 0.85 then
					-- Not on a beat: some stretches get two clusters, some none.
					for _ = 1, (if rng:NextNumber() < 0.3 then 2 else 1) do
						local hit = workspace:Raycast(p, surfaceDir() * (t.r + 6), params)
						if hit then
							crystal(decor, hit.Position, CRYSTAL_GLOW[rng:NextInteger(1, #CRYSTAL_GLOW)], rng:NextNumber() < 0.15, hit.Normal)
						end
					end
				end
				sinceOre += every * 3
				if t.kind == "hall" and sinceOre > 280 and p.Y < -15 and HALL_ORE[tier] then
					local hit = caveFloorAt(p.X, p.Z, p.Y + 2)
					if hit and hit.Position.Y < p.Y and free(hit.Position, 40) then
						spawnNode(nodeFolder, HALL_ORE[tier], hit.Position + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)))
						table.insert(taken, hit.Position)
						sinceOre = 0
					end
				end
			end
		end
		if n % 6 == 0 then
			task.wait()
		end
	end

	local function oresIn(c, list)
		local f, r = c.pos, c.r
		for _, entry in list or {} do
			if entry[3] and rng:NextNumber() > entry[3] then
				continue
			end
			local made = 0
			for _ = 1, entry[2] * 12 do
				if made >= entry[2] then
					break
				end
				local a = rng:NextNumber(0, math.pi * 2)
				local d = math.sqrt(rng:NextNumber()) * r * 0.65
				local hit = caveFloorAt(f.X + math.cos(a) * d, f.Z + math.sin(a) * d, f.Y + r * 0.6)
				if hit and hit.Normal.Y > 0.7 and math.abs(hit.Position.Y - f.Y) < 8 and free(hit.Position, 7) then
					spawnNode(nodeFolder, entry[1], hit.Position)
					table.insert(taken, hit.Position)
					made += 1
				end
			end
		end
	end

	-- Chambers: a ring of torches or crystals, and their ores.
	for _, c in chambers do
		if c.tier ~= "pocket" then
			local f, r = c.pos, c.r
			-- A soft glow filling the chamber, so the middle isn't a black hole.
			local glowPart = part(decor, { Name = "ChamberGlow", Size = Vector3.one, CFrame = CFrame.new(f + Vector3.new(0, math.min(r * 0.4, 14), 0)), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
			local fill = Instance.new("PointLight")
			fill.Color = if c.tier == "upper" or c.tier == "lower" then Color3.fromRGB(255, 190, 130) else Color3.fromRGB(170, 160, 255)
			fill.Range = math.clamp(r * 1.1, 20, 60)
			fill.Brightness = 0.35
			fill.Shadows = false
			fill.Parent = glowPart
			local ringN = math.clamp(math.round(r / 6), 5, 8)
			for i = 1, ringN do
				local a = i / ringN * math.pi * 2
				local x, z = f.X + math.cos(a) * r * 0.75, f.Z + math.sin(a) * r * 0.75
				if c.tier == "upper" or c.tier == "lower" or i % 2 == 0 then
					local from = f + Vector3.new(0, 5, 0)
					local hit = workspace:Raycast(from, Vector3.new(x - f.X, 0, z - f.Z).Unit * (r + 6), params)
					if hit then
						torch(decor, hit.Position, hit.Normal)
					end
				else
					local centre = f + Vector3.new(0, r * 0.45, 0)
					local hit = workspace:Raycast(centre, surfaceDir() * (r + 8), params)
					if hit then
						crystal(decor, hit.Position, CRYSTAL_GLOW[rng:NextInteger(1, #CRYSTAL_GLOW)], c.tier ~= "lower" and rng:NextNumber() < 0.5, hit.Normal)
					end
				end
			end
			if c.tier == "crystal" then
				-- A crystal cave glitters all over.
				for _ = 1, rng:NextInteger(12, 18) do
					local hit = workspace:Raycast(f + Vector3.new(0, r * 0.45, 0), surfaceDir() * (r + 8), params)
					if hit then
						crystal(decor, hit.Position, CRYSTAL_GLOW[rng:NextInteger(1, #CRYSTAL_GLOW)], rng:NextNumber() < 0.6, hit.Normal)
					end
				end
			end
			oresIn(c, CAVE_NODES[c.tier] or CAVE_NODES.deep)
		end
	end

	-- Pockets at the end of the crawlways: big crystals and the rare ore.
	for _, pk in pockets do
		local c = { pos = pk.pos, r = 11 }
		local glow = CRYSTAL_GLOW[rng:NextInteger(1, #CRYSTAL_GLOW)]
		for _ = 1, rng:NextInteger(3, 6) do
			local hit = workspace:Raycast(pk.pos + Vector3.new(0, 5, 0), surfaceDir() * 18, params)
			if hit then
				crystal(decor, hit.Position, glow, rng:NextNumber() < 0.4, hit.Normal)
			end
		end
		oresIn(c, CAVE_NODES[if pk.tier == "deep" then "pocket_deep" else "pocket_lower"])
	end
end

-- Cave seals, ladders and waterfalls ---------------------------------------------------
local SEAL_NODE = { layer2 = "CaveSealLower", layer2b = "CaveSealMid", layer3 = "CaveSealDeep", layer3b = "CaveSealAbyss", crystal = "CaveSealCrystal", maw = "CaveSealMaw", tide = "TideSeal", abyss = "AbyssSeal" }
local SEAL_GLOW = {
	layer2 = Color3.fromRGB(150, 96, 44),
	layer2b = Color3.fromRGB(150, 130, 60),
	layer3 = Color3.fromRGB(60, 110, 150),
	layer3b = Color3.fromRGB(40, 140, 120),
	crystal = Color3.fromRGB(120, 80, 160),
	maw = Color3.fromRGB(150, 40, 30),
	tide = Color3.fromRGB(90, 230, 200),
	abyss = Color3.fromRGB(170, 90, 255),
}

local CAVE_SEAL_ROCK = Enum.Material.Rock

-- A boulder of cracked rock jammed in the tunnel, with light leaking through the cracks.
local function makeSeal(nodeFolder: Folder, b)
	local nodeType = SEAL_NODE[b.kind]
	local def = nodeType and Nodes[nodeType]
	if not def then
		return
	end
	local m = Instance.new("Model")
	m.Name = nodeType
	local size = b.r * 2 + 6
	local look = CFrame.lookAt(b.pos, b.pos + b.dir)
	local core = Props.part(m, { Name = "Seal", Shape = Enum.PartType.Ball, Size = Vector3.one * size, CFrame = look, Color = Color3.fromRGB(78, 72, 70), Material = Enum.Material.Slate })
	-- Chunky slabs round it so it reads as stacked rock, not a ball.
	for k = 1, 7 do
		local a = k / 7 * math.pi * 2
		Props.part(m, { Name = "Slab", Size = Vector3.new(size * 0.45, size * 0.38, 3), CFrame = look * CFrame.Angles(0, 0, a) * CFrame.new(0, size * 0.28, 0) * CFrame.new(0, 0, (if k % 2 == 0 then -1 else 1) * size * 0.42) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.3, 0.3), 0), Color = Color3.fromRGB(96, 90, 86), Material = Enum.Material.Slate })
	end
	local glow = SEAL_GLOW[b.kind]
	for side = -1, 1, 2 do
		for k = 1, 4 do
			local a = rng:NextNumber(0, math.pi * 2)
			Props.part(m, { Name = "Crack", Size = Vector3.new(0.25, size * rng:NextNumber(0.2, 0.35), 0.2), CFrame = look * CFrame.new(0, 0, side * size * 0.49) * CFrame.Angles(0, 0, a) * CFrame.new(0, size * 0.12 * k / 2, 0), Color = glow, Material = Enum.Material.Neon, CanCollide = false })
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = glow, 18, 0.8
	light.Parent = core
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and not p.CanCollide then
			p:SetAttribute("BaseCollide", false)
		end
	end
	m.PrimaryPart = core
	m:SetAttribute("NodeType", nodeType)
	m:SetAttribute("DisplayName", def.name)
	m:SetAttribute("HP", def.hp)
	m:SetAttribute("MaxHP", def.hp)
	m:SetAttribute("Depleted", false)
	m.Parent = nodeFolder
	-- Wall the tunnel off round the seal: a thick disc of rock across it, wider than
	-- any bend or lobe, with a hole just smaller than the seal. Only the seal blocks
	-- the hole, so breaking it is the only way through and nothing slips past.
	local terrain = WorldBake.terrain
	local disc = look * CFrame.Angles(math.pi / 2, 0, 0)
	terrain:FillCylinder(disc, 5, b.r + 11, CAVE_SEAL_ROCK)
	terrain:FillBall(b.pos, size / 2 - 1.2, Enum.Material.Air)
	if b.water then
		-- In a flooded tunnel (the sunken grottos): water round it, not an air bubble.
		terrain:FillBall(b.pos, size / 2 - 1.2, Enum.Material.Water)
	end
end

-- Make sure a shaft really comes out at the surface: find the ground round the hole
-- (not down the hole), then clear a clean round shaft from the cave up through it,
-- with a wider mouth at the top. Waterfalls fill with water right up to the brim.
local function openShaft(sh)
	local terrain = WorldBake.terrain
	local x, z = sh.bottom.X, sh.bottom.Z
	-- The ground level round the hole: the middle of the ring of heights, so a hill on
	-- one side doesn't make the ladder stick up into the air.
	local heights = {}
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local hit = groundAt(x + math.cos(a) * (sh.r + 4), z + math.sin(a) * (sh.r + 4))
		if hit and hit.Material ~= Enum.Material.Water then
			table.insert(heights, hit.Position.Y)
		end
	end
	table.sort(heights)
	local surface = if #heights > 0 then heights[math.ceil(#heights / 2)] else sh.top.Y
	sh.top = Vector3.new(x, surface, z)
	local h = surface + 10 - sh.bottom.Y
	terrain:FillCylinder(CFrame.new(x, sh.bottom.Y + h / 2, z), h, sh.r, Enum.Material.Air)
	terrain:FillBall(Vector3.new(x, surface + 3, z), sh.r + 1, Enum.Material.Air) -- just a lip, not a crater
	if sh.kind == "waterfall" then
		local wh = surface - 0.5 - (sh.bottom.Y + 1)
		terrain:FillCylinder(CFrame.new(x, sh.bottom.Y + 1 + wh / 2, z), wh, sh.r - 0.5, Enum.Material.Water)
	end
end

-- Ladders: a wooden ladder up the shaft with a frame round the top. Waterfalls: the
-- shaft is already full of water (Caves.carveAll); add the falling spray and a glow.
local function dressShaft(sh)
	local folder = workspace:FindFirstChild("CaveExits") or Instance.new("Folder")
	folder.Name = "CaveExits"
	folder.Parent = workspace
	local m = Instance.new("Model")
	m.Name = if sh.kind == "ladder" then "Ladder" else "Waterfall"
	if sh.kind == "ladder" then
		-- Reach right down to whatever floor is under the foot (a tunnel carved below can
		-- leave it hanging in the air); with no floor in reach, a rock ledge to stand on.
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { workspace.Terrain }
		params.IgnoreWater = true
		local x = sh.bottom.X + sh.r - 1.6
		local floor = workspace:Raycast(Vector3.new(x, sh.bottom.Y + 1, sh.bottom.Z), Vector3.new(0, -120, 0), params)
		if floor and floor.Position.Y < sh.bottom.Y - 1 and floor.Position.Y > sh.bottom.Y - 30 then
			sh.bottom = Vector3.new(sh.bottom.X, floor.Position.Y + 1, sh.bottom.Z)
		elseif not floor or floor.Position.Y <= sh.bottom.Y - 30 then
			WorldBake.terrain:FillBlock(CFrame.new(sh.bottom.X, sh.bottom.Y - 3, sh.bottom.Z), Vector3.new(sh.r * 2 + 6, 4, sh.r * 2 + 6), Enum.Material.Rock)
		end
	end
	local h = sh.top.Y - sh.bottom.Y + 2.5 -- just over the lip, so you can step off
	local mid = Vector3.new(sh.bottom.X, sh.bottom.Y - 1 + h / 2, sh.bottom.Z)
	if sh.kind == "ladder" then
		local truss = Instance.new("TrussPart")
		truss.Name = "Rungs"
		truss.Size = Vector3.new(2, math.floor(h / 2) * 2, 2)
		truss.CFrame = CFrame.new(mid + Vector3.new(sh.r - 1.6, 0, 0))
		truss.Transparency = 1 -- the climbable part; the wooden rungs below are what you see
		truss.Anchored = true
		truss.Parent = m
		for y = 1, truss.Size.Y, 2 do
			Props.part(m, { Name = "Rung", Size = Vector3.new(0.4, 0.4, 2.6), CFrame = CFrame.new(mid + Vector3.new(sh.r - 1.6, y - truss.Size.Y / 2, 0)), Color = Props.WOOD_LIGHT, Material = Enum.Material.Wood, CanCollide = false })
		end
		for side = -1, 1, 2 do
			Props.part(m, { Name = "Rail", Size = Vector3.new(0.5, h, 0.5), CFrame = CFrame.new(mid + Vector3.new(sh.r - 1.6, 0, side * 1.2)), Color = Props.WOOD_DARK, Material = Enum.Material.Wood })
		end
		-- A lantern at the top so you can spot it from the surface.
		Props.torchPost(m, sh.top + Vector3.new(sh.r + 3, 0, 0), 5)
	else
		local spray = Props.part(m, { Name = "Spray", Size = Vector3.new(sh.r * 2 - 2, h, sh.r * 2 - 2), CFrame = CFrame.new(mid), Transparency = 1, CanCollide = false, CanQuery = false })
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(3, 6)
		e.Lifetime = NumberRange.new(1.5, 2.5)
		e.Rate = 18
		e.Speed = NumberRange.new(10, 16)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Parent = spray
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(150, 210, 255), 24, 0.8
		light.Parent = spray
		-- Mossy stones round the spring at the top.
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			Props.part(m, { Name = "Stone", Size = Vector3.new(rng:NextNumber(2, 3.5), rng:NextNumber(1.2, 2), rng:NextNumber(2, 3.5)), CFrame = CFrame.new(sh.top + Vector3.new(math.cos(a) * (sh.r + 1.5), 0.4, math.sin(a) * (sh.r + 1.5))) * CFrame.Angles(0, a, 0), Color = Color3.fromRGB(104, 112, 92), Material = Enum.Material.Slate })
		end
	end
	m.WorldPivot = CFrame.new(sh.top)
	m.Parent = folder
end

-- Each island's caves are its own rock: ice under Frost Isle, basalt under Ember, and so on.
local CAVE_ROCK = {
	snow = Enum.Material.Glacier,
	ember = Enum.Material.Basalt,
	marsh = Enum.Material.Mud,
	mesa = Enum.Material.Sandstone,
	crags = Enum.Material.Slate,
	skull = Enum.Material.Basalt,
	maw = Enum.Material.Basalt,
	ruins = Enum.Material.Limestone,
	fruit = Enum.Material.Limestone,
	atoll = Enum.Material.Limestone,
	hills = Enum.Material.Ground,
}
local function tintCaveRock()
	local terrain = WorldBake.terrain
	for _, isl in ISLANDS do
		local mat = CAVE_ROCK[isl.biome]
		if mat then
			-- In blocks small enough for ReplaceMaterial's region limit.
			local r = isl.r + 40
			local B = 160
			for x = isl.x - r, isl.x + r, B do
				for z = isl.z - r, isl.z + r, B do
					for y = Caves.BEDROCK_Y, -8, B do
						local region = Region3.new(Vector3.new(x, y, z), Vector3.new(x + B, math.min(y + B, -8), z + B)):ExpandToGrid(4)
						terrain:ReplaceMaterial(region, 4, Enum.Material.Rock, mat)
					end
				end
				task.wait()
			end
		end
	end
end

-- Stone Shelf's hand-carved cave, in world coordinates.
local function shelfCave(isl: Island): ({ any }, { any })
	local H, V = MapScale.H, MapScale.V
	local field = IslandFields.rock
	local tiers = { chamber = "upper", vault = "upper", hollow = "lower" } -- no seal on this cave, so nothing deep in it
	local chambers, paths = {}, {}
	for _, c in field.chambers do
		table.insert(chambers, { pos = Vector3.new(isl.x + c[1] * H, c[4] * V, isl.z + c[2] * H), r = c[3] * H * 0.8, tier = tiers[c.name] })
	end
	for _, path in field.tunnels do
		local pts = {}
		for _, q in path do
			table.insert(pts, Vector3.new(isl.x + q[1] * H, q[3] * V + 5, isl.z + q[2] * H))
		end
		table.insert(paths, pts)
	end
	local tunnels = {}
	for _, pts in paths do
		table.insert(tunnels, { points = pts, r = 6, kind = "hall" })
	end
	return chambers, tunnels
end

-- Landmarks ----------------------------------------------------------------------

-- A ring of pale fang-shaped rocks round the cave mouth on Stone Shelf, so the
-- entrance reads from across the water.
local function makeCaveMouth(centre: Vector3, facing: Vector3, size: number?)
	local k0 = size or 1
	local m = Instance.new("Model")
	m.Name = "CaveMouth"
	local look = CFrame.lookAt(centre, centre + Vector3.new(facing.X, 0, facing.Z))
	for k = 0, 8 do
		local a = math.rad(-150 + k * 37.5)
		local offset = Vector3.new(math.cos(a) * 9.5, 0, math.sin(a) * 6 - 3) * k0
		if offset.Z < -1 * k0 and math.abs(offset.X) < 8 * k0 then
			continue -- nothing in front of the mouth, where the tunnel runs in
		end
		local base = look * CFrame.new(offset)
		local hit = groundAt(base.X, base.Z)
		local y = if hit then hit.Position.Y else base.Y
		local h = (if k % 2 == 0 then 7 else 10) * k0
		-- Big rocks round the mouth, half sunk, the way a real cave opens out of a hill.
		local rockMesh = Meshes.has("boulder") and Meshes.build("boulder", { scale = k0 * rng:NextNumber(0.55, 0.85) * (if k % 2 == 0 then 1 else 1.25) })
		if rockMesh then
			local _, size = rockMesh:GetBoundingBox()
			rockMesh:PivotTo(CFrame.new(base.X, y - size.Y * 0.3, base.Z) * CFrame.Angles(0, a + rng:NextNumber(-0.6, 0.6), math.rad(rng:NextNumber(-8, 8))))
			for _, p in rockMesh:GetDescendants() do
				if p:IsA("BasePart") then
					p.Color = Color3.fromRGB(112, 106, 98)
				end
			end
			rockMesh.Parent = m
			continue
		end
		part(m, {
			Name = "Fang",
			Size = Vector3.new(2.6, h / k0, 2.6) * k0,
			CFrame = CFrame.new(base.X, y + h / 2 - 1, base.Z) * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), a, math.rad(rng:NextNumber(-12, 12))),
			Color = Color3.fromRGB(232, 228, 214),
			Material = Enum.Material.Limestone,
		})
		local tip = part(m, {
			Name = "FangTip",
			Size = Vector3.new(1.4, h * 0.45 / k0, 1.4) * k0,
			CFrame = CFrame.new(base.X, y + h + h * 0.18 - 1, base.Z) * CFrame.Angles(0, a + 0.4, 0),
			Color = Color3.fromRGB(244, 240, 228),
			Material = Enum.Material.Limestone,
		})
		tip.CanCollide = false
	end
	m.Parent = workspace
end

local function prompt(parent: BasePart, action: string, object: string, panel: string)
	local npc = parent.Parent
	if npc and npc:IsA("Model") and npc:GetAttribute("NpcName") then
		require(script.Parent.NpcDialogue).bind(npc, panel, npc, object)
		return
	end
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	require(script.Parent.Use).bind(p, function(player)
		Remotes.OpenPanel:FireClient(player, panel)
	end)
end

-- NPCs are ordinary Roblox avatars (R15, with the official idle animation), with a
-- dark name bar and a level badge over their heads like a player's.
local IDLE_ANIM = "rbxassetid://507766388" -- Roblox's own R15 idle
-- Making a rig from a description waits on Roblox's asset servers (hair, face) every
-- time, which held the world build up for seconds. Each hair and face pair is made
-- once and copied after that, recoloured for its outfit.
local npcRigs: { [string]: Model } = {}
local function npcRig(outfit: { shirt: Color3, pants: Color3, skin: Color3, hair: number?, face: number? }): Model?
	local key = tostring(outfit.hair or 0) .. ":" .. tostring(outfit.face or 0)
	local rig = npcRigs[key]
	if not rig then
		local desc = Instance.new("HumanoidDescription")
		if outfit.hair then
			desc.HairAccessory = tostring(outfit.hair)
		end
		if outfit.face then
			desc.Face = outfit.face
		end
		local ok, made = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		desc:Destroy()
		if not ok or not made then
			-- An unavailable catalog hair/face must not remove a quest giver or shop.
			local fallback = Instance.new("HumanoidDescription")
			ok, made = pcall(function()
				return Players:CreateHumanoidModelFromDescription(fallback, Enum.HumanoidRigType.R15)
			end)
			fallback:Destroy()
		end
		if not ok or not made then
			warn("[NPC] Could not create Roblox avatar: " .. tostring(made))
			return nil
		end
		rig = made
		npcRigs[key] = made
	end
	local model = rig:Clone()
	local colours = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	colours.HeadColor3, colours.LeftArmColor3, colours.RightArmColor3 = outfit.skin, outfit.skin, outfit.skin
	colours.TorsoColor3, colours.LeftLegColor3, colours.RightLegColor3 = outfit.shirt, outfit.pants, outfit.pants
	colours.Parent = model
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			local n = p.Name
			if n == "Head" or string.find(n, "Arm") or string.find(n, "Hand") then
				p.Color = outfit.skin
			elseif string.find(n, "Torso") then
				p.Color = outfit.shirt
			elseif string.find(n, "Leg") or string.find(n, "Foot") then
				p.Color = outfit.pants
			end
		end
	end
	return model
end

local function npcAvatar(cf: CFrame, name: string, level: number, outfit: { shirt: Color3, pants: Color3, skin: Color3, hair: number?, face: number? }): Model?
	local model = npcRig(outfit)
	if not model then
		return nil
	end
	model.Name = name
	require(script.Parent.NpcOutfits).apply(model, name)
	for _, body in model:GetDescendants() do
		if body:IsA("BasePart") then body.CanCollide, body.CanTouch = false, false end
	end
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	-- Stand on whatever is really underfoot: the spot we were given can sit a few
	-- studs under settled sand or a raised floor, which left NPCs sunk to the knees.
	-- Look from a little above (then lower, under a low ceiling) down to 6 below.
	local feet = cf
	do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model }
		params.IgnoreWater = true
		params.RespectCanCollide = true
		for _, up in { 5, 2.5 } do
			local from = cf.Position + Vector3.new(0, up, 0)
			local hit = workspace:Raycast(from, Vector3.new(0, -(up + 6), 0), params)
			if hit and hit.Position.Y < from.Y - 0.2 then
				feet = cf + Vector3.new(0, hit.Position.Y - cf.Position.Y, 0)
				break
			end
		end
	end
	model:PivotTo(feet * CFrame.new(0, 3, 0))
	model.Parent = workspace
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local anim = Instance.new("Animation")
	anim.AnimationId = IDLE_ANIM
	pcall(function()
		local track = (animator :: Animator):LoadAnimation(anim)
		track.Looped = true
		track:Play()
	end)
	-- The client gives NPCs the same plank nameplate as players, with an NPC badge.
	model:SetAttribute("Level", level)
	model:SetAttribute("NpcName", name)
	game:GetService("CollectionService"):AddTag(model, "NPC")
	return model
end

-- Admin outfit gallery uses the same rig, wearables and portrait as live NPCs.
function WorldBuilder.previewNpcs(player: Player, clear: boolean?)
	local folderName = "NpcPreview_" .. player.UserId
	local old = workspace:FindFirstChild(folderName)
	if old then old:Destroy() end
	if clear then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = folderName, workspace
	-- Every named role, six to a row.
	local roles = { "Quest Master", "Farmer", "Blacksmith", "Pearl Diver", "Curio Dealer", "Reaper",
		"Supply Trader", "Dock Trader", "Hill Trader", "Pleb Trader", "Fisher", "Hunter",
		"Ore Trader", "Star Merchant", "Rich Trader", "Drowned Hermit", "Vault Keeper", "Fish" }
	for i, role in roles do
		local profile = require(script.Parent.NpcOutfits).profiles[role]
		local at = root.CFrame * CFrame.new(((i - 1) % 6 - 2.5) * 6, -3, -10 - math.floor((i - 1) / 6) * 8)
		local npc = npcAvatar(CFrame.lookAt(at.Position, Vector3.new(root.Position.X, at.Position.Y, root.Position.Z)), role, 1, { shirt = profile.color, pants = Color3.fromRGB(65, 57, 48), skin = Color3.fromRGB(214, 170, 130) })
		if npc then
			npc.Parent = folder
			require(script.Parent.NpcDialogue).bind(npc, nil, nil, role, "This is my outfit preview: a standard Roblox avatar wearing my role's custom accessories.")
		end
	end
	game:GetService("Debris"):AddItem(folder, 180)
end

local function makeQuestBoard(cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "QuestBoard"
	for _, x in { -2.8, 2.8 } do
		part(m, { Size = Vector3.new(0.7, 7.5, 0.7), CFrame = cf * CFrame.new(x, 3.75, 0), Color = COLORS.trunk, Material = Enum.Material.Wood })
	end
	local board = part(m, { Name = "Board", Size = Vector3.new(6.4, 3.8, 0.4), CFrame = cf * CFrame.new(0, 4.8, 0), Color = Color3.fromRGB(168, 126, 82), Material = Enum.Material.WoodPlanks })
	part(m, { Size = Vector3.new(7.4, 0.5, 1.8), CFrame = cf * CFrame.new(0, 7.4, 0), Color = COLORS.trunkDark, Material = Enum.Material.Wood })
	for i, x in { -1.7, 0.1, 1.8 } do
		part(m, { Size = Vector3.new(1.3, 1.6, 0.05), CFrame = cf * CFrame.new(x, 4.8 + (i % 2) * 0.3, -0.23) * CFrame.Angles(0, 0, math.rad((i - 2) * 6)), Color = Color3.fromRGB(240, 228, 196) })
	end
	prompt(board, "View quests", "Quest Board", "quests")
	m.Parent = workspace
	local npc = npcAvatar(cf * CFrame.new(4.6, 0, -1.5) * CFrame.Angles(0, math.rad(-20), 0), "Quest Master", 100, { shirt = Color3.fromRGB(150, 70, 50), pants = Color3.fromRGB(90, 60, 40), skin = Color3.fromRGB(214, 170, 130) })
	if npc then
		prompt(npc:FindFirstChild("Head") :: BasePart, "Talk", "Quest Master", "quests")
	end
end


-- Traders who stay put (Wanderers.lua): sets the NPC up with its stock and a Trade
-- prompt that opens the trader panel.
-- (Skipped while baking in Studio: the bake only keeps terrain.)
-- Held-back traders use the same portrait dialogue, without a trade option.
local function crypticTalk(npc: Model, name: string, line: string)
	require(script.Parent.NpcDialogue).bind(npc, nil, nil, name, line)
end

-- Name and level over their heads (their stock is in Wanderers.lua).
local FIXED_TRADER = { supply = { "Supply Trader", 20 }, dock = { "Dock Trader", 35 }, hill = { "Hill Trader", 45 } }
local function merchant(npc: Model?, kindId: string, place: string)
	local root = npc and npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not npc or not root or not RunService:IsRunning() then
		return
	end
	local Release = require(ReplicatedStorage.Shared.Release)
	if not Release.trader(kindId) then
		crypticTalk(npc, npc.Name, Release.CRYPTIC[kindId])
		return
	end
	local name = require(script.Parent.Wanderers).addFixed(npc, kindId, place)
	require(script.Parent.NpcDialogue).bind(npc, "wanderer", npc, name)
end

local function makeTrader(cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Trader"
	-- (The old block stand-in body that stood behind the counter is gone: the real
	-- NPC below stands there, and it was landing on top of the blocks.)
	part(m, { Size = Vector3.new(7, 2.8, 1.6), CFrame = cf * CFrame.new(0, 1.4, -0.6), Color = COLORS.trunk, Material = Enum.Material.WoodPlanks })
	part(m, { Size = Vector3.new(7.6, 0.3, 4.2), CFrame = cf * CFrame.new(0, 7.2, 0.4) * CFrame.Angles(math.rad(-12), 0, 0), Color = Color3.fromRGB(196, 92, 62), Material = Enum.Material.Fabric })
	for _, x in { -3.4, 3.4 } do
		part(m, { Size = Vector3.new(0.45, 7.3, 0.45), CFrame = cf * CFrame.new(x, 3.65, -1.2), Color = COLORS.trunkDark, Material = Enum.Material.Wood })
	end
	m.Parent = workspace
	local look = FIXED_TRADER.supply
	merchant(npcAvatar(cf * CFrame.new(0, 0, 1.6), look[1], look[2], { shirt = Color3.fromRGB(70, 110, 130), pants = Color3.fromRGB(96, 72, 50), skin = Color3.fromRGB(200, 156, 118) }), "supply", "the spawn")
end

-- Island Tribes' look comes mostly from Roblox's own lighting: warm low sun, thick
-- golden haze over the sea, bloom and sun rays, and slightly muted, contrasty
-- colour. Lighting.Technology = Future is set in default.project.json (it can't be
-- set from a script).
local function lightingEffect(className: string, props: { [string]: any })
	local e = Lighting:FindFirstChildOfClass(className) or Instance.new(className)
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = Lighting
end

local function setLighting()
	-- Warm, bright and golden by day: saturated grass, creamy sand, a soft haze on the
	-- horizon that turns far islands pale.
	Lighting.Brightness = 3.2
	Lighting.Ambient = Color3.fromRGB(64, 58, 52)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 138, 114)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.ExposureCompensation = 0.1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	Lighting.ClockTime = 9
	Lighting.GeographicLatitude = 30
	lightingEffect("Atmosphere", {
		Density = 0.26,
		Offset = 0.12,
		Color = Color3.fromRGB(240, 226, 192),
		Decay = Color3.fromRGB(196, 176, 136),
		Glare = 1.2,
		Haze = 1.2,
	})
	lightingEffect("BloomEffect", { Intensity = 0.5, Size = 28, Threshold = 1.4 })
	lightingEffect("SunRaysEffect", { Intensity = 0.15, Spread = 0.8 })
	-- A big, bright sun you can actually see, and the moon at night.
	lightingEffect("Sky", { CelestialBodiesShown = true, SunAngularSize = 16, MoonAngularSize = 9, StarCount = 3000 })
	lightingEffect("ColorCorrectionEffect", {
		Brightness = 0.03,
		Contrast = 0.08,
		Saturation = 0.14,
		TintColor = Color3.fromRGB(255, 246, 224),
	})
	lightingEffect("DepthOfFieldEffect", { FarIntensity = 0.05, FocusDistance = 160, InFocusRadius = 220, NearIntensity = 0 })
end

-- Day and night: a full cycle every Config.DayLengthSeconds. A fresh server opens
-- in the morning and holds there for Config.FreshDaySeconds before the clock runs.
local function startDayNight()
	local pending = 0
	Lighting.ClockTime = 9
	local holdUntil = os.clock() + Config.FreshDaySeconds
	RunService.Heartbeat:Connect(function(dt)
		if os.clock() < holdUntil then
			return
		end
		pending += dt
		if pending >= 0.5 then
			Lighting.ClockTime = (Lighting.ClockTime + pending * 24 / Config.DayLengthSeconds) % 24
			pending = 0
		end
	end)
end

-- For world events (Events.lua): drop a node somewhere on an island's open ground.
function WorldBuilder.spawnNodeOn(isl: Island, nodeType: string, zone: string?): Model?
	local nodes = workspace:FindFirstChild("Nodes") :: Folder?
	if not nodes then
		return nil
	end
	local taken = {}
	for _, m in nodes:GetChildren() do
		table.insert(taken, m:GetPivot().Position)
	end
	local spot = findSpot(isl, taken, 10, nil, nil, zone)
	return if spot then spawnNode(nodes, nodeType, spot) else nil
end

-- For world events: put a node down at an exact spot (Events.lua picks it).
function WorldBuilder.spawnNodeAt(nodeType: string, pos: Vector3): Model?
	local nodes = workspace:FindFirstChild("Nodes") :: Folder?
	return if nodes then spawnNode(nodes, nodeType, pos) else nil
end

-- Ground cover: grass tufts, ferns, flowers, pebbles, mushrooms and reeds, by island.
-- Not harvestable, no collisions; just so the ground between resources isn't bare.
local DECOR = {
	default = { "tuft", "tuft", "flowers", "pebbles", "fern" },
	clover = { "tuft", "tuft", "flowers", "flowers", "pebbles", "fern" },
	hills = { "tuft", "fern", "fern", "mushrooms", "flowers", "pebbles" },
	rock = { "pebbles", "pebbles", "tuft" },
	snow = { "pebbles", "icicles" },
	marsh = { "reeds", "reeds", "mushrooms", "tuft" },
	ember = { "pebbles", "embers" },
	cay = { "tuft", "shells", "pebbles" },
	atoll = { "tuft", "shells", "flowers" },
	crags = { "pebbles", "pebbles", "fern" },
	mesa = { "pebbles", "tuft" },
	ruins = { "fern", "mushrooms", "flowers", "tuft", "pebbles" },
	skull = { "pebbles", "shells" },
	rockcay = { "pebbles", "shells" },
	maw = { "pebbles", "pebbles", "shells" },
	fruit = { "flowers", "flowers", "tuft", "fern", "shells" },
}
local function decorPiece(f: Instance, kind: string, at: Vector3)
	local function bit(props)
		props.Anchored = true
		props.CanCollide = false
		props.CanQuery = false
		props.CastShadow = false
		local p = Instance.new(props.Class or "Part")
		props.Class = nil
		for k, v in props do
			(p :: any)[k] = v
		end
		p.Parent = f
		return p
	end
	if kind == "tuft" then
		for i = 1, 4 do
			bit({ Size = Vector3.new(0.25, rng:NextNumber(1.2, 2.2), 0.6), CFrame = CFrame.new(at + Vector3.new(rng:NextNumber(-0.6, 0.6), 0.6, rng:NextNumber(-0.6, 0.6))) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), i * 0.8, rng:NextNumber(-0.4, 0.4)), Color = rgbc(150, 176, 60):Lerp(rgbc(200, 196, 80), rng:NextNumber()), Material = Enum.Material.Grass })
		end
	elseif kind == "fern" then
		for i = 0, 5 do
			bit({ Class = "WedgePart", Size = Vector3.new(0.15, 0.8, 2.6), CFrame = CFrame.new(at + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, i * 1.05, 0) * CFrame.new(0, 0, -1.2) * CFrame.Angles(0.5, 0, 0), Color = rgbc(70, 130, 50), Material = Enum.Material.Grass })
		end
	elseif kind == "flowers" then
		local colours = { rgbc(255, 120, 150), rgbc(255, 220, 90), rgbc(200, 140, 255), rgbc(255, 255, 255), rgbc(255, 150, 70) }
		local c = colours[rng:NextInteger(1, #colours)]
		for _ = 1, rng:NextInteger(3, 6) do
			local p = at + Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
			bit({ Size = Vector3.new(0.12, 0.8, 0.12), CFrame = CFrame.new(p + Vector3.new(0, 0.4, 0)), Color = rgbc(70, 130, 50) })
			bit({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.5, CFrame = CFrame.new(p + Vector3.new(0, 0.85, 0)), Color = c })
		end
	elseif kind == "pebbles" then
		for _ = 1, rng:NextInteger(2, 4) do
			bit({ Size = Vector3.new(rng:NextNumber(0.6, 1.4), rng:NextNumber(0.3, 0.7), rng:NextNumber(0.6, 1.4)), CFrame = CFrame.new(at + Vector3.new(rng:NextNumber(-1.5, 1.5), 0.15, rng:NextNumber(-1.5, 1.5))) * CFrame.Angles(0, rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)), Color = rgbc(130, 126, 118):Lerp(rgbc(170, 162, 148), rng:NextNumber()), Material = Enum.Material.Slate })
		end
	elseif kind == "mushrooms" then
		for _ = 1, rng:NextInteger(2, 4) do
			local p = at + Vector3.new(rng:NextNumber(-1.2, 1.2), 0, rng:NextNumber(-1.2, 1.2))
			local h = rng:NextNumber(0.5, 1.1)
			bit({ Size = Vector3.new(0.25, h, 0.25), CFrame = CFrame.new(p + Vector3.new(0, h / 2, 0)), Color = rgbc(236, 226, 206) })
			bit({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.4, 0.9) * (h + 0.4), CFrame = CFrame.new(p + Vector3.new(0, h, 0)), Color = if rng:NextNumber() < 0.5 then rgbc(210, 70, 60) else rgbc(220, 180, 120) })
		end
	elseif kind == "reeds" then
		for _ = 1, rng:NextInteger(4, 7) do
			local h = rng:NextNumber(2.5, 4.5)
			bit({ Size = Vector3.new(0.2, h, 0.2), CFrame = CFrame.new(at + Vector3.new(rng:NextNumber(-1, 1), h / 2, rng:NextNumber(-1, 1))) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)), Color = rgbc(120, 150, 60) })
		end
	elseif kind == "shells" then
		for _ = 1, rng:NextInteger(1, 3) do
			bit({ Size = Vector3.new(0.7, 0.25, 0.6), CFrame = CFrame.new(at + Vector3.new(rng:NextNumber(-1.5, 1.5), 0.1, rng:NextNumber(-1.5, 1.5))) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color = rgbc(250, 226, 210):Lerp(rgbc(240, 170, 150), rng:NextNumber()) })
		end
	elseif kind == "icicles" then
		for _ = 1, 3 do
			bit({ Size = Vector3.new(0.5, rng:NextNumber(1, 2.2), 0.5), CFrame = CFrame.new(at + Vector3.new(rng:NextNumber(-1, 1), 0.6, rng:NextNumber(-1, 1))) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)), Color = rgbc(200, 236, 250), Material = Enum.Material.Glass, Transparency = 0.25 })
		end
	elseif kind == "embers" then
		bit({ Size = Vector3.new(rng:NextNumber(1, 2), 0.2, rng:NextNumber(0.3, 0.6)), CFrame = CFrame.new(at + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color = rgbc(255, 110, 40), Material = Enum.Material.Neon })
	end
end

local function decorate(isl: Island)
	local f = workspace:FindFirstChild("Decor") or folder("Decor")
	local kinds = DECOR[isl.biome] or DECOR.default
	local count = math.floor((isl.r / 10) ^ 2 * 0.04) -- light touches, not a carpet
	for i = 1, count do
		local spot = findSpot(isl, {}, 0, nil, nil, "*")
		if spot then
			decorPiece(f, kinds[rng:NextInteger(1, #kinds)], spot)
		end
		if i % 40 == 0 then
			task.wait()
		end
	end
end

-- bakeOnly: build just enough to make the map's terrain and cave network, then save
-- them (WorldBake.bakeInStudio runs this from the command bar in edit mode).
local buildStart, stageStart, stageName = os.clock(), os.clock(), "start"
-- Names the loading step for players and logs how long the last one took, so slow
-- steps show up in the output.
local function stage(name: string)
	local now = os.clock()
	print(string.format("[World] %s took %.1fs (%.1fs total)", stageName, now - stageStart, now - buildStart))
	workspace:SetAttribute("BuildTimes", (workspace:GetAttribute("BuildTimes") or "") .. string.format("%s %.1f | ", stageName, now - stageStart))
	stageName, stageStart = name, now
	workspace:SetAttribute("LoadingStep", name)
	-- A count too, so a player who joins halfway sees the bar halfway (Loading.client.lua).
	workspace:SetAttribute("LoadingIndex", (workspace:GetAttribute("LoadingIndex") or 0) + 1)
end

function WorldBuilder.build(bakeOnly: boolean?)
	buildStart, stageStart = os.clock(), os.clock()
	for _, child in workspace:GetChildren() do
		if child.Name == "Baseplate" or child:IsA("SpawnLocation") or child.Name == "TestGround" then
			child:Destroy()
		end
	end
	if not bakeOnly then
		setLighting()
	end
	stage("Raising the islands")
	buildTerrain()

	-- Right after the server starts, raycasts can't see freshly filled terrain yet.
	-- Wait (up to 10s) until the main island answers, or nothing gets placed.
	local waited = 0
	while not groundAt(0, 0) and waited < 10 do
		waited += task.wait(0.1)
	end
	task.wait(0.2)

	-- Spawn on the stem of Clover Island.
	local home = ISLANDS[1]
	local H = MapScale.H
	local sx, sz = home.x + CloverIsland.Spawn.X * H, home.z + CloverIsland.Spawn.Y * H
	local spawnHit = groundAt(sx, sz)
	local spawnPos = if spawnHit then spawnHit.Position else Vector3.new(sx, 3, sz)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "TideboundSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(spawnPos + Vector3.new(0, 0.2, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 3
	spawn.Neutral = true
	spawn.Parent = workspace

	local nodes = folder("Nodes")
	folder("Structures")
	folder("Drops")
	folder("Animals")
	folder("LootSacks")

	-- The edge of the world: invisible walls just inside where the sea ends, so nobody
	-- can swim off the edge and drop under the sea bed.
	do
		local extent = 0
		for _, isl in ISLANDS do
			extent = math.max(extent, math.abs(isl.x) + isl.r, math.abs(isl.z) + isl.r)
		end
		local half = extent + 600 - 30
		local edge = folder("WorldEdge")
		for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local w = Instance.new("Part")
			w.Name = "Edge"
			w.Anchored = true
			w.Transparency = 1
			w.CanQuery = false
			w.CanTouch = false
			w.CastShadow = false
			w.Size = if side[1] ~= 0 then Vector3.new(8, 900, half * 2 + 16) else Vector3.new(half * 2 + 16, 900, 8)
			w.CFrame = CFrame.new(side[1] * half, 0, side[2] * half)
			w.Parent = edge
		end
	end

	-- Quest board and trader just inland from the spawn, facing it.
	-- The board and trader stay close to the spawn (not scaled out with the island).
	local boardHit = groundAt(sx + CloverIsland.Board.X, sz + (CloverIsland.Board.Y - CloverIsland.Spawn.Y))
	local traderHit = groundAt(sx + CloverIsland.Trader.X, sz + (CloverIsland.Trader.Y - CloverIsland.Spawn.Y))
	local taken = { spawnPos }
	if boardHit then
		makeQuestBoard(CFrame.lookAt(boardHit.Position, Vector3.new(spawnPos.X, boardHit.Position.Y, spawnPos.Z)))
		table.insert(taken, boardHit.Position)
	end
	if traderHit then
		makeTrader(CFrame.lookAt(traderHit.Position, Vector3.new(spawnPos.X, traderHit.Position.Y, spawnPos.Z)))
		table.insert(taken, traderHit.Position)
	end
	-- Keep a clearing around the spawn.
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		table.insert(taken, spawnPos + Vector3.new(math.cos(a) * 10, 0, math.sin(a) * 10))
	end

	stage("Growing the forests")
	for _, isl in ISLANDS do
		-- Each island only checks spacing against what's on it (keeps placement fast).
		local local_ = {}
		local centre = Vector3.new(isl.x, 0, isl.z)
		for _, p in taken do
			if (Vector3.new(p.X, 0, p.Z) - centre).Magnitude < isl.r * 1.6 then
				table.insert(local_, p)
			end
		end
		populate(nodes, isl, local_)
		decorate(isl)
		if isl == ISLANDS[1] and not bakeOnly then
			-- Clover Island (the spawn) is grown: let players in now (see Main). The
			-- other islands, caves, camps, the map and the animals keep building
			-- round them, far off, instead of everyone waiting on a loading screen.
			workspace:SetAttribute("SpawnReady", true)
		end
		task.wait()
	end

	-- Stone Shelf's cave mouth faces north.
	local shelf = ISLANDS[3]
	local mouth = IslandFields.rock.caveMouth
	makeCaveMouth(Vector3.new(shelf.x + mouth.X * H, 3 * MapScale.V, shelf.z + mouth.Y * H), Vector3.new(0, 0, -1), 1.9)
	local chambers, tunnels = shelfCave(shelf)

	-- The cave network under the whole map, with an entrance on every island.
	if not bakeOnly then workspace:SetAttribute("IslandGrowthReady",true) end
	stage("Carving the caves")
	-- A baked map already has its caves: load the network that was saved with it.
	local network = if WorldBake.baked
		then WorldBake.loadNetwork()
		else Caves.build(WorldBake.terrain, NAMED, groundAt, function(isl, x, z)
			local field = if isl.biome == "clover" then CloverIsland else IslandFields[isl.field or isl.biome]
			local rx, rz = (x - isl.x) / H, (z - isl.z) / H
			local far = (Vector3.new(x, 0, z) - Vector3.new(sx, 0, sz)).Magnitude > 60
			return far and (field == nil or field.canGrow(rx, rz))
		end)
	print("[World] map " .. (if WorldBake.baked then "loaded from the bake" else "built from scratch"))
	WorldBuilder.network = network -- the admin menu's teleports read it (Admin.lua)
	-- Rocks round every cave mouth, except the Maw's: its stone doorway frames it.
	local mawMouth
	for _, isl in ISLANDS do
		if isl.hub then
			local centre = Vector3.new(isl.x, 0, isl.z)
			for _, e in network.entrances do
				local flat = Vector3.new(e.pos.X, 0, e.pos.Z) - centre
				if flat.Magnitude < isl.r * 1.4 and (not mawMouth or e.pos.Y < mawMouth.pos.Y) then
					mawMouth = e
				end
			end
		end
	end
	for _, e in network.entrances do
		if e ~= mawMouth then
			makeCaveMouth(e.pos, e.facing, Caves.HALL_R / 7)
		end
	end
	table.move(network.chambers, 1, #network.chambers, #chambers + 1, chambers)
	table.move(network.tunnels, 1, #network.tunnels, #tunnels + 1, tunnels)
	-- Climb-out ropes: in the Maw's great cavern, every boss lair and every island's
	-- deep root cavern, a knotted rope with a lantern hauls you back up to the surface
	-- (the Maw's ropes to Maw Rock, the rest to the island above). The minimap shows
	-- them as ways out.
	do
		local folder = Instance.new("Folder")
		folder.Name = "ClimbRopes"
		folder.Parent = workspace
		network.ropes = {}
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { workspace.Terrain }
		params.IgnoreWater = true
		local function surfaceOf(isl): Vector3?
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				local d = if k == 0 then 0 else isl.r * 0.25
				local x, z = isl.x + math.cos(a) * d, isl.z + math.sin(a) * d
				local hit = groundAt(x, z)
				if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y > 1 then
					return hit.Position + Vector3.new(0, 4, 0)
				end
			end
			return nil
		end
		local function rope(at: Vector3, target: Vector3, label: string)
			local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -140, 0), params)
			if not hit then
				return
			end
			local foot = hit.Position
			local m = Instance.new("Model")
			m.Name = "ClimbRope"
			local up = workspace:Raycast(foot + Vector3.new(0, 3, 0), Vector3.new(0, 80, 0), params)
			local len = if up then math.max(12, up.Position.Y - foot.Y) else 40
			local core = Props.part(m, { Name = "Rope", Size = Vector3.new(0.7, len, 0.7), CFrame = CFrame.new(foot + Vector3.new(0, len / 2, 0)), Color = Color3.fromRGB(176, 140, 92), Material = Enum.Material.Fabric, CanCollide = false })
			for y = 2, len - 2, 3 do
				Props.part(m, { Name = "Knot", Size = Vector3.new(1.1, 0.7, 1.1), CFrame = CFrame.new(foot + Vector3.new(0, y, 0)), Color = Color3.fromRGB(150, 116, 72), Material = Enum.Material.Fabric, CanCollide = false, Shape = Enum.PartType.Ball })
			end
			-- A coil on the floor, a post with a sign, and a lantern so you can spot it.
			Props.part(m, { Name = "Coil", Size = Vector3.new(0.8, 3, 3), CFrame = CFrame.new(foot + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(160, 124, 80), Material = Enum.Material.Fabric, Shape = Enum.PartType.Cylinder, CanCollide = false })
			Props.part(m, { Name = "Post", Size = Vector3.new(0.6, 5, 0.6), CFrame = CFrame.new(foot + Vector3.new(3, 2.5, 0)), Color = Props.WOOD_DARK, Material = Enum.Material.Wood })
			local sign = Props.part(m, { Name = "Sign", Size = Vector3.new(0.3, 1.6, 3.4), CFrame = CFrame.new(foot + Vector3.new(3, 4.6, 0)), Color = Props.WOOD_LIGHT, Material = Enum.Material.WoodPlanks })
			for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
				local gui = Instance.new("SurfaceGui")
				gui.Face = face
				gui.LightInfluence = 0
				gui.Brightness = 1.5
				gui.PixelsPerStud = 40
				gui.Parent = sign
				local t = Instance.new("TextLabel")
				t.Size = UDim2.fromScale(1, 1)
				t.BackgroundTransparency = 1
				t.Text = "WAY UP"
				t.TextScaled = true
				t.Font = Enum.Font.Merriweather
				t.TextColor3 = Color3.fromRGB(60, 40, 24)
				t.Parent = gui
			end
			Props.torchPost(m, foot + Vector3.new(-3, 0, 0), 6)
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 210, 140), 26, 1.4
			glow.Parent = sign
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Climb out"
			prompt.ObjectText = label
			prompt.HoldDuration = 1
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt.Parent = core
			require(script.Parent.Use).bind(prompt, function(player)
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if char and hum and hum.Health > 0 then
					require(script.Parent.Guard).grace(player,3)
					char:PivotTo(CFrame.new(target))
				end
			end)
			m.PrimaryPart = core
			m.Parent = folder
			table.insert(network.ropes, { pos = foot, label = label })
		end
		local mawIsland, islandOf = nil, {}
		for i, isl in ISLANDS do
			if isl.hub then
				mawIsland = isl
			end
			islandOf[i] = isl
		end
		local mawTop = mawIsland and surfaceOf(mawIsland)
		if mawTop then
			if network.hub then
				for k = 0, 2 do
					local a = k / 3 * math.pi * 2
					rope(network.hub.pos + Vector3.new(math.cos(a) * 34, 0, math.sin(a) * 34), mawTop, "Rope up to Maw Rock")
				end
			end
			for _, room in network.bossRooms or {} do
				rope(room.pos + Vector3.new(36, 0, 0), mawTop, "Rope up to Maw Rock")
			end
		end
		-- Every named island's deep root cavern: the "deep" chamber nearest under it.
		for _, isl in NAMED do
			local top = surfaceOf(isl)
			if top and not isl.hub then
				local best, bestD
				for _, c in network.chambers do
					if c.tier == "deep" and c.pos then
						local d = (Vector3.new(c.pos.X, 0, c.pos.Z) - Vector3.new(isl.x, 0, isl.z)).Magnitude
						if d < isl.r and (not bestD or d < bestD) then
							best, bestD = c, d
						end
					end
				end
				if best then
					rope(best.pos + Vector3.new((best.r or 20) * 0.4, 0, 0), top, "Rope up to " .. isl.name)
				end
			end
		end
	end
	for _, b in network.barriers do
		local boss = string.match(b.kind, "^gate_(.+)$")
		if boss then
			-- The boss only appears once someone opens its gate, and only one at a time.
			local lair
			for _, room in network.bossRooms do
				if room.boss == boss then
					lair = room
				end
			end
			Bosses.makeGate(b, boss, function()
				if lair and not Animals.alive(boss) then
					Animals.spawnHerd(boss, lair.pos + Vector3.new(0, 3, 0), 1)
				end
			end)
		else
			makeSeal(nodes, b)
		end
	end
	for _, sh in network.shafts do
		openShaft(sh)
	end
	tintCaveRock()
	-- The deep, dressed sea floor, kept clear of every cave space below it.
	do
		local spaces = table.clone(chambers)
		local bores = table.clone(tunnels)
		for _, rv in network.ravines or {} do
			table.insert(bores, { points = { rv.a, rv.b }, r = 26 })
		end
		for _, room in network.secretRooms or {} do
			table.insert(spaces, { pos = room.pos, r = room.size.Magnitude / 2 })
		end
		for _, b in network.bossRooms or {} do
			table.insert(spaces, { pos = b.pos, r = b.r })
		end
		if network.hub then
			table.insert(spaces, network.hub)
		end
		stage("Dressing the sea floor")
		SeaFloor.build(ISLANDS, bores, spaces)
		if not bakeOnly then
			-- The ravines' special resources: richer ore and crystal down in the trenches.
			local RAVINE = { "GoldVein", "SunstoneVein", "DiamondCluster", "GoldVein", "DiamondCluster", "SunstoneVein" }
			for i, p in SeaFloor.ravineSpots(ISLANDS, 48) do
				local kind = RAVINE[(i - 1) % #RAVINE + 1]
				if Nodes[kind] then
					local m = spawnNode(nodes, kind, p)
					m:SetAttribute("Ravine", true)
				end
			end
		end
		stage("Sinking the grottos")
		-- Sunken grottos under the open sea, clear of every cave above.
		local avoid = {}
		for _, t in bores do
			for _, p in Caves.samples(t.points) do
				table.insert(avoid, p)
			end
		end
		for _, c in spaces do
			table.insert(avoid, c.pos)
		end
		local extent = 0
		for _, isl in ISLANDS do
			extent = math.max(extent, math.abs(isl.x) + isl.r, math.abs(isl.z) + isl.r)
		end
		Grottos.build(ISLANDS, avoid, nodes, { spawnNode = spawnNode, crystal = crystal, makeSeal = makeSeal, npcAvatar = npcAvatar, merchant = merchant }, extent)
	end
	stage("Lighting the lava")
	-- Glowing lava veins in the deep caves (painted by Caves.paint).
	do
		local glow = Instance.new("Folder")
		glow.Name = "VeinGlow"
		glow.Parent = workspace
		for n, at in network.veins or {} do
			if n > 260 then
				break
			end
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Transparency = 1
			p.Size = Vector3.new(1, 1, 1)
			p.Position = at
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 96, 40)
			light.Range = 22
			light.Brightness = 3
			light.Shadows = false
			light.Parent = p
			p.Parent = glow
			-- Glowing cracks on the wall itself: find the nearest wall and lay a few thin
			-- neon slivers into it, so the vein reads as lit from inside.
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { workspace.Terrain }
			local best
			for k = 0, 7 do
				local a = k / 8 * math.pi * 2
				local hit = workspace:Raycast(at, Vector3.new(math.cos(a), 0, math.sin(a)) * 10, params)
				if hit and (not best or hit.Distance < best.Distance) then
					best = hit
				end
			end
			if best then
				local rng = Random.new(n)
				local base = CFrame.lookAt(best.Position, best.Position + best.Normal)
				for c = 1, 4 do
					local crack = Instance.new("Part")
					crack.Anchored, crack.CanCollide, crack.CanQuery, crack.CanTouch, crack.CastShadow = true, false, false, false, false
					crack.Material = Enum.Material.Neon
					crack.Color = Color3.fromRGB(255, rng:NextInteger(70, 130), 30)
					crack.Size = Vector3.new(rng:NextNumber(0.25, 0.45), rng:NextNumber(3, 7), 0.6)
					crack.CFrame = base * CFrame.new(rng:NextNumber(-2.5, 2.5), rng:NextNumber(-4, 4), 0.1) * CFrame.Angles(0, 0, rng:NextNumber(-0.7, 0.7))
					crack.Parent = glow
				end
			end
		end
	end
	stage("Dressing the caves")
	dressCaves(nodes, chambers, tunnels, network.pockets)
	for _, sh in network.shafts do
		dressShaft(sh)
	end
	if network.hub then
		-- The heart of the Maw: a giant crystal pillar from floor to roof, ringed by
		-- torches, with a sign pointing the way down to the lairs.
		local hub = Instance.new("Model")
		hub.Name = "MawHeart"
		local c = network.hub.pos
		hub.WorldPivot = CFrame.new(c)
		local hit = caveFloorAt(c.X, c.Z, c.Y + 10)
		local floor = if hit then hit.Position else c
		crystal(hub, floor, Color3.fromRGB(190, 140, 255), true, Vector3.yAxis)
		local pillar = Props.part(hub, { Name = "HeartPillar", Size = Vector3.new(9, 46, 9), CFrame = CFrame.new(floor + Vector3.new(0, 23, 0)) * CFrame.Angles(0, 0.4, 0), Color = Color3.fromRGB(170, 120, 255), Material = Enum.Material.Glass, Transparency = 0.15 })
		local core = Props.part(hub, { Name = "HeartCore", Size = Vector3.new(3, 40, 3), CFrame = pillar.CFrame, Color = Color3.fromRGB(210, 170, 255), Material = Enum.Material.Neon, CanCollide = false })
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(190, 150, 255), 60, 2
		light.Parent = core
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2
			local at = caveFloorAt(floor.X + math.cos(a) * 20, floor.Z + math.sin(a) * 20, floor.Y + 12)
			if at then
				if k % 2 == 0 then
					Props.torchPost(hub, at.Position, 8)
				else
					crystal(hub, at.Position, CRYSTAL_GLOW[rng:NextInteger(1, #CRYSTAL_GLOW)], true, Vector3.yAxis)
				end
			end
		end
		Props.bigSign(hub, floor + Vector3.new(0, 0, 14), Vector3.new(0, 0, 1), "THE MAW")
		hub.Parent = workspace
	end
	stage("Raising the landmarks")
	Landmarks.build(network, NAMED, groundAt, function(isl)
		if isl.hub then
			return nil -- Maw Rock gets the jaw gate at its cave mouth instead (below)
		end
		return findSpot(isl, {}, 0, Vector3.new(isl.x, 0, isl.z), isl.r * 0.4, "*")
	end)
	-- The Sunfruit Giant can be chopped down: its trunk, fronds and fruit become a node.
	local giantLandmark = workspace.Landmarks:FindFirstChild("The Banana Giant")
	if giantLandmark then
		local giant = Instance.new("Model")
		giant.Name = "SunfruitGiant"
		for _, p in giantLandmark:GetDescendants() do
			if p:IsA("BasePart") and (p.Name == "Trunk" or p.Name == "Frond" or p.Name == "Banana") then
				if not p.CanCollide then
					p:SetAttribute("BaseCollide", false)
				end
				p.Parent = giant
			end
		end
		local trunk = giant:FindFirstChild("Trunk") :: BasePart?
		if trunk then
			giant.PrimaryPart = trunk
			giant:SetAttribute("NodeType", "SunfruitGiant")
			giant:SetAttribute("DisplayName", Nodes.SunfruitGiant.name)
			giant:SetAttribute("HP", Nodes.SunfruitGiant.hp)
			giant:SetAttribute("MaxHP", Nodes.SunfruitGiant.hp)
			giant:SetAttribute("Depleted", false)
			giant.Parent = nodes
		else
			giant:Destroy()
		end
	end
	-- The way into the Maw, at Maw Rock's cave mouth.
	for _, isl in ISLANDS do
		if isl.hub then
			local centre = Vector3.new(isl.x, 0, isl.z)
			local best
			for _, e in network.entrances do
				local flat = Vector3.new(e.pos.X, 0, e.pos.Z) - centre
				if flat.Magnitude < isl.r * 1.4 and (not best or e.pos.Y < best.pos.Y) then
					best = e
				end
			end
			if best then
				local flat = Vector3.new(best.pos.X, 0, best.pos.Z) - centre
				local ok, err = pcall(function()
					Landmarks.mawGate(best.pos, if flat.Magnitude > 1 then flat.Unit else Vector3.zAxis, groundAt).Parent = workspace.Landmarks
				end)
				if not ok then
					warn("[World] Maw gate failed: " .. tostring(err))
				end
			end
		end
	end
	stage("Building the camps")
	-- Four big camps, each built by hand in its own style, and one small outpost on
	-- every nameless island. Trees and rocks inside them are cleared.
	local places = Instance.new("Folder")
	places.Name = "Camps"
	places.Parent = workspace
	local landmarks = workspace:FindFirstChild("Landmarks") :: Folder
	local function flatSpot(isl, radius: number, tolerance: number): Vector3?
		local best, bestScore = nil, math.huge
		for _ = 1, 60 do
			local spot = findSpot(isl, {}, 0, nil, nil, "*")
			if spot and (spot - Vector3.new(sx, spot.Y, sz)).Magnitude > 120 then
				local worst = 0
				for k = 0, 11 do
					local a = k / 12 * math.pi * 2
					for _, f in { 0.5, 1 } do
						local hit = groundAt(spot.X + math.cos(a) * radius * f, spot.Z + math.sin(a) * radius * f)
						if not hit or hit.Material == Enum.Material.Water or hit.Position.Y < 1 then
							worst = math.huge
						else
							worst = math.max(worst, math.abs(hit.Position.Y - spot.Y))
						end
					end
				end
				for _, lm in landmarks:GetChildren() do
					if (lm:GetPivot().Position - spot).Magnitude < radius + 40 then
						worst = math.huge
					end
				end
				if worst < bestScore then
					best, bestScore = spot, worst
				end
				if worst <= tolerance then
					break
				end
			end
		end
		return if bestScore < tolerance * 2.5 then best else nil
	end
	-- The shore: march out from the middle until the ground drops into the sea, then
	-- step back onto dry land. Returns the spot and the way out to sea.
	local function coastSpot(isl): (Vector3?, Vector3?)
		local best, bestDir, bestFlat = nil, nil, math.huge
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2 + rng:NextNumber(0, 0.4)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local edge
			for d = 0, isl.r * 1.6, 4 do
				local hit = groundAt(isl.x + dir.X * d, isl.z + dir.Z * d)
				if not hit or hit.Material == Enum.Material.Water or hit.Position.Y < 1.5 then
					break
				end
				edge = d
			end
			if edge and edge > 20 then
				local spot = groundAt(isl.x + dir.X * (edge - 12), isl.z + dir.Z * (edge - 12))
				local back = groundAt(isl.x + dir.X * (edge - 26), isl.z + dir.Z * (edge - 26))
				if spot and back then
					local flat = math.abs(back.Position.Y - spot.Position.Y)
					if flat < bestFlat then
						best, bestDir, bestFlat = spot.Position, dir, flat
					end
				end
			end
		end
		return best, bestDir
	end
	local hooks = {
		trader = function(cf: CFrame, name: string, outfit)
			local kindId = if name == "Dock Trader" then "dock" else "hill"
			merchant(npcAvatar(cf, name, FIXED_TRADER[kindId][2], outfit), kindId, "the " .. (if kindId == "dock" then "dock" else "hill fort"))
		end,
	}
	local CAMP_AT = {
		["Pine Hills"] = { "fort", "Hilltop Fort", Props.CLOTH[1], 52 },
		["Banana Isle"] = { "homestead", "Banana Farm", Color3.fromRGB(250, 210, 70), 40 },
		["Coral Atoll"] = { "teepees", "Reef Camp", Props.CLOTH[2], 34 },
		["Stone Shelf"] = { "quarry", "Quarry Yard", Props.CLOTH[4], 40 },
		["Tide Isle"] = { "fort", "Tide Fort", Props.CLOTH[3], 52 },
	}
	local COASTAL = { dockMarket = true, fishingHut = true, shipwreck = true, lighthouse = true }
	local built = {}
	for _, isl in ISLANDS do
		local camp = CAMP_AT[isl.name]
		local spot, facing, clearR
		if camp then
			spot = flatSpot(isl, camp[4], 6)
			clearR = camp[4] + 6
		elseif isl.outpost and COASTAL[isl.outpost] then
			spot, facing = coastSpot(isl)
			clearR = 26
		elseif isl.outpost then
			spot = flatSpot(isl, 18, 4)
			clearR = 24
		end
		if spot then
			if not facing then
				-- The way in faces the island's nearest coast, so you see it as you land.
				local out = Vector3.new(spot.X - isl.x, 0, spot.Z - isl.z)
				facing = if out.Magnitude > 1 then out.Unit else Vector3.zAxis
			end
			-- Clear the ground first, so nothing grows through the buildings.
			for _, n in nodes:GetChildren() do
				if (n:GetPivot().Position - spot).Magnitude < clearR then
					n:Destroy()
				end
			end
			for _, d in workspace.Decor:GetChildren() do
				if (d.Position - spot).Magnitude < clearR then
					d:Destroy()
				end
			end
			local ok, err = pcall(function()
				if camp then
					Outposts.place(places, camp[1], camp[2], spot, facing, groundAt, { banner = camp[3] })
				else
					Outposts.place(places, isl.outpost, isl.outpost, spot, facing, groundAt, hooks)
				end
			end)
			if ok then
				table.insert(built, isl.name)
			else
				warn("[World] outpost on " .. isl.name .. " failed: " .. tostring(err))
			end
			task.wait()
		end
	end
	print("[World] camps and outposts: " .. table.concat(built, ", "))
	local caveThroats: { Vector3 } = {}
	do
		-- The first stretch of every way in, from the mouth down until it's well under
		-- the ground: later passes (island dressing, camps, landmarks) can put rock or
		-- earth back over it, so carve it open again here and keep nodes out of it.
		caveThroats = {}
		for _, path in network.paths or {} do
			local pts = Caves.samples(path)
			for i, pt in pts do
				if i > 40 or pt.Y < -20 then
					break
				end
				table.insert(caveThroats, pt)
			end
		end
		if not WorldBake.baked then
			for i, pt in caveThroats do
				WorldBake.terrain:FillBall(pt, Caves.HALL_R * 0.8, Enum.Material.Air)
				if i % 30 == 0 then
					task.wait()
				end
			end
			print("[World] reopened " .. reopenCavePaths(network) .. " blocked bits of cave path")
		end
	end
	-- Everything made of terrain is done by here. Last of all, before the bake is
	-- saved: fill narrow cracks and clear every ladder shaft once more.
	if not WorldBake.baked then
		-- Fill any narrow crack left in the ground (sea floor included) first, keeping
		-- every cave mouth, exit and shaft open; the shafts are cleared again below.
		local okFill, errFill = pcall(function()
			local keep = {}
			for _, e in network.entrances or {} do
				table.insert(keep, e.pos)
			end
			for _, e in network.exits or {} do
				table.insert(keep, e.pos)
			end
			for _, sh in network.shafts or {} do
				table.insert(keep, sh.top)
			end
			-- Sea-floor ravines are cave exits too: keep their whole length open.
			for _, rv in network.ravines or {} do
				local len = (rv.b - rv.a).Magnitude
				for k = 0, math.max(1, math.ceil(len / 24)) do
					table.insert(keep, rv.a:Lerp(rv.b, math.min(1, k * 24 / math.max(len, 1))))
				end
				if rv.shaft then
					table.insert(keep, rv.shaft)
				end
			end
			local far = 0
			for _, isl in ISLANDS do
				far = math.max(far, math.abs(isl.x) + isl.r, math.abs(isl.z) + isl.r)
			end
			stage("Smoothing the sea floor")
			local WorldSettle = require(script.Parent.WorldSettle)
			WorldSettle.fillCracks(far + 560, keep)
			-- Thin gaps hidden under overhangs on the sea floor (the height field above
			-- can't see them), keeping every cave path and grotto open.
			local samples = {}
			for _, path in network.paths or {} do
				for _, pt in Caves.samples(path) do
					table.insert(samples, pt)
				end
			end
			-- Every tunnel (branches, crawls, squeezes) every few studs, and every room.
			for _, t in network.tunnels or {} do
				for k = 1, #t.points - 1 do
					local a, b = t.points[k], t.points[k + 1]
					local steps = math.max(1, math.ceil((b - a).Magnitude / 6))
					for q = 0, steps do
						table.insert(samples, a:Lerp(b, q / steps))
					end
				end
			end
			for _, list in { network.chambers, network.pockets, network.secretRooms, network.bossRooms, network.lobes } do
				for _, room in list or {} do
					table.insert(samples, room.pos)
				end
			end
			for _, p in network.crystalCaves or {} do
				table.insert(samples, p)
			end
			WorldSettle.fillSlivers(far + 560, keep, samples, Grottos.sites)
		end)
		if not okFill then
			warn("[World] crack fill failed: " .. tostring(errFill))
		end
		-- The crack fill can seal narrow cave passages near the surface: open them again.
		print("[World] reopened " .. reopenCavePaths(network) .. " cave path bits after the crack fill")
		for _, sh in network.shafts do
			local x, z = sh.bottom.X, sh.bottom.Z
			local h = sh.top.Y + 12 - sh.bottom.Y
			workspace.Terrain:FillCylinder(CFrame.new(x, sh.bottom.Y + h / 2, z), h, sh.r, Enum.Material.Air)
			workspace.Terrain:FillCylinder(CFrame.new(x, sh.top.Y + 4, z), 8, sh.r + 2.5, Enum.Material.Air)
		end
	end
	-- Restore the saved approaches after landmarks and crack filling, including on baked servers.
	print(string.format("[World] restored %d cave passages", Caves.openSqueezes(workspace.Terrain, network)))
	if bakeOnly then
		WorldBake.save(network)
		return
	end
	if not bakeOnly then workspace:SetAttribute("IslandTerrainReady",true) end
	stage("Setting out the scenes")
	-- Wandering traders (Wanderers.lua): they roam these islands' open spots as the
	-- day goes by, a few at a time, each kind with its own look and stall colour.
	do
		local Wanderers = require(script.Parent.Wanderers)
		local stops = {}
		for _, name in { "Pine Hills", "Stone Shelf", "Frost Isle", "Slime Marsh", "Gold Mesa", "Silver Crags", "Old Ruins", "Banana Isle", "Tide Isle", "Coral Atoll" } do
			for _, isl in ISLANDS do
				if isl.name == name then
					local spot = flatSpot(isl, 7, 3)
					if spot then
						for _, nd in nodes:GetChildren() do
							if (nd:GetPivot().Position - spot).Magnitude < 12 then
								nd:Destroy()
							end
						end
						for _, d in workspace.Decor:GetChildren() do
							if d:IsA("BasePart") and (d.Position - spot).Magnitude < 12 then
								d:Destroy()
							end
						end
						local look = Vector3.new(isl.x - spot.X, 0, isl.z - spot.Z)
						local face = if look.Magnitude > 1 then look.Unit else Vector3.zAxis
						table.insert(stops, { cf = CFrame.lookAt(spot, spot + face), place = name })
					end
				end
			end
		end
		print("[World] wandering trader stops: " .. #stops)
		-- Spawn points round the map for players past the first Tribe Path steps (see
		-- Main.server.lua): a flat, clear spot on each of these islands.
		for _, name in { "Pine Hills", "Stone Shelf", "Banana Isle", "Tide Isle", "Coral Atoll", "Slime Marsh", "Driftwood Cay" } do
			for _, isl in ISLANDS do
				if isl.name == name then
					local spot = flatSpot(isl, 5, 3)
					if spot then
						table.insert(WorldBuilder.SpawnSpots, { at = spot + Vector3.new(0, 3, 0), place = name })
					end
				end
			end
		end
		print("[World] spawn points round the map: " .. #WorldBuilder.SpawnSpots)
		-- Travel spots (Travel.lua): one flat, clear landing on every island in
		-- Places.ISLANDS, for the map picker (Island Selector pass, island guides).
		-- Clover Island lands at the spawn.
		local Places = require(ReplicatedStorage.Shared.Places)
		for _, info in Places.ISLANDS do
			for _, isl in ISLANDS do
				if isl.name == info.name and info.name ~= "Clover Island" then
					local spot = flatSpot(isl, 5, 3) or flatSpot(isl, 4, 5)
					if spot then
						WorldBuilder.TravelSpots[info.name] = spot + Vector3.new(0, 3, 0)
					end
				end
			end
		end
		-- Island guides: a boatman by a little jetty on each guide's island. Talk to
		-- them to pick one of their islands on the map (Travel.lua).
		local folderG = Instance.new("Folder")
		folderG.Name = "Guides"
		folderG.Parent = workspace
		for _, guide in Places.GUIDES do
			for _, isl in ISLANDS do
				if isl.name == guide.at then
					local spot = flatSpot(isl, 6, 3)
					if spot then
						for _, nd in nodes:GetChildren() do
							if (nd:GetPivot().Position - spot).Magnitude < 10 then nd:Destroy() end
						end
						for _, d in workspace.Decor:GetChildren() do
							if d:IsA("BasePart") and (d.Position - spot).Magnitude < 10 then d:Destroy() end
						end
						local look = Vector3.new(isl.x - spot.X, 0, isl.z - spot.Z)
						local face = if look.Magnitude > 1 then look.Unit else Vector3.zAxis
						local o = CFrame.lookAt(spot, spot + face)
						local m = Instance.new("Model")
						m.Name = guide.name
						-- Planks, two mooring posts and a pennant in the guide's colour.
						local deck = part(m, { Name = "Base", Size = Vector3.new(6, 0.3, 4.5), CFrame = o * CFrame.new(0, 0.15, -1.5), Color = COLORS.trunk, Material = Enum.Material.WoodPlanks })
						m.PrimaryPart = deck
						for _, x in { -2.7, 2.7 } do
							part(m, { Size = Vector3.new(0.45, 2.4, 0.45), CFrame = o * CFrame.new(x, 1.2, -3.5), Color = COLORS.trunkDark, Material = Enum.Material.Wood })
						end
						part(m, { Size = Vector3.new(5.4, 0.18, 0.18), CFrame = o * CFrame.new(0, 2.1, -3.5), Color = Props.CLOTH[4], Material = Enum.Material.Fabric })
						part(m, { Size = Vector3.new(0.25, 6, 0.25), CFrame = o * CFrame.new(-2.7, 3, -0.2), Color = COLORS.trunkDark, Material = Enum.Material.Wood })
						part(m, { Size = Vector3.new(0.1, 1.1, 1.9), CFrame = o * CFrame.new(-2.7, 5.3, 0.8), Color = guide.colour, Material = Enum.Material.Fabric })
						m.Parent = folderG
						local npc = npcAvatar(o * CFrame.new(0, 0, -1.4), guide.name, 100, { shirt = guide.colour, pants = Color3.fromRGB(70, 58, 46), skin = Color3.fromRGB(196, 150, 110) })
						if npc then
							npc.Parent = m
							npc:SetAttribute("GuideTheme", guide.theme)
							require(script.Parent.NpcDialogue).bind(npc, "travel", npc, guide.name, guide.line)
						end
					end
				end
			end
		end
		print("[World] island guides: " .. #folderG:GetChildren())
		local folderW = Instance.new("Folder")
		folderW.Name = "Wanderers"
		folderW.Parent = workspace
		Wanderers.start(stops, function(stop, kind)
			local m = Instance.new("Model")
			m.Name = kind.name
			local o = stop.cf
			-- A rug, a crate or two and a pole with a pennant in the trader's colour.
			local rug = part(m, { Name = "Base", Size = Vector3.new(7, 0.2, 5), CFrame = o * CFrame.new(0, 0.1, -2.5), Color = kind.cloth, Material = Enum.Material.Fabric })
			m.PrimaryPart = rug
			part(m, { Size = Vector3.new(2, 1.6, 1.6), CFrame = o * CFrame.new(-2.4, 0.8, -4), Color = COLORS.trunk, Material = Enum.Material.WoodPlanks })
			part(m, { Size = Vector3.new(1.6, 1.2, 1.4), CFrame = o * CFrame.new(2.4, 0.6, -4.1) * CFrame.Angles(0, 0.3, 0), Color = COLORS.trunkDark, Material = Enum.Material.WoodPlanks })
			part(m, { Size = Vector3.new(0.3, 6, 0.3), CFrame = o * CFrame.new(3.2, 3, -1), Color = COLORS.trunkDark, Material = Enum.Material.Wood })
			part(m, { Size = Vector3.new(0.1, 1.2, 2), CFrame = o * CFrame.new(3.2, 5.3, -0.0), Color = kind.cloth, Material = Enum.Material.Fabric })
			-- Rare and legendary traders get a light pillar so you can find them.
			if kind.rarity == "Rare" or kind.rarity == "Legendary" then
				local a0 = Instance.new("Attachment")
				a0.Position = Vector3.new(0, 6, 0)
				a0.Parent = rug
				local a1 = Instance.new("Attachment")
				a1.Position = Vector3.new(0, 140, 0)
				a1.Parent = rug
				local beam = Instance.new("Beam")
				beam.Attachment0, beam.Attachment1 = a0, a1
				beam.Color = ColorSequence.new(Wanderers.RARITY_COLOUR[kind.rarity])
				beam.LightEmission, beam.LightInfluence, beam.FaceCamera = 1, 0, true
				beam.Width0, beam.Width1 = 2.5, 1.2
				beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) })
				beam.Parent = rug
			end
			m.Parent = folderW
			local npc = npcAvatar(o * CFrame.new(0, 0, -2.6), kind.name, kind.level, kind.outfit)
			if npc then
				npc.Parent = m
				local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					require(script.Parent.NpcDialogue).bind(npc, "wanderer", m, kind.name, kind.line)
				end
			end
			return m
		end)
	end
	-- The special traders never move: each stands in a secret room (nearest the spawn
	-- first), so once you've found one you always know where they are.
	--   the Reaper (souls), the Blacksmith (forged gear), the Fish (Aqua gear), and the
	--   Curio Dealer (crates and the rare crate-only materials).
	do
		local Traders = require(script.Parent.Traders)
		local function station(kind: string, title: string, cf: CFrame, outfit)
			local m = Instance.new("Model")
			m.Name = title
			m.Parent = workspace
			local npc = npcAvatar(cf * CFrame.new(0, 0, -1.8), title, 100, outfit)
			if npc then
				npc.Parent = m
			end
			local root = npc and npc:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local Release = require(ReplicatedStorage.Shared.Release)
				if Release.trader(kind) then
					prompt(root, "Trade", title, kind)
				else
					crypticTalk(npc :: Model, title, Release.CRYPTIC[kind])
				end
				Traders.addStation(kind, root)
			end
		end
		local SPECIAL = {
			{ "reaper", "Reaper", { shirt = Color3.fromRGB(30, 28, 34), pants = Color3.fromRGB(20, 18, 24), skin = Color3.fromRGB(200, 196, 190), face = 86487700 } },
			{ "blacksmith", "Blacksmith", { shirt = Color3.fromRGB(90, 60, 40), pants = Color3.fromRGB(50, 44, 40), skin = Color3.fromRGB(170, 120, 90), hair = 451220849, face = 7074786 } },
			{ "fish", "Fish", { shirt = Color3.fromRGB(60, 150, 170), pants = Color3.fromRGB(40, 90, 120), skin = Color3.fromRGB(120, 190, 190), face = 144075659 } },
			{ "merchant", "Curio Dealer", { shirt = Color3.fromRGB(96, 52, 140), pants = Color3.fromRGB(60, 44, 36), skin = Color3.fromRGB(196, 150, 110), hair = 376548738, face = 86487700 } },
		}
		local rooms = {}
		for _, room in (workspace:FindFirstChild("SecretRooms") or Instance.new("Folder")):GetChildren() do
			local marker = room:FindFirstChild("Marker") :: BasePart?
			if marker then
				table.insert(rooms, { marker = marker, d = (marker.Position - spawnPos).Magnitude })
			end
		end
		table.sort(rooms, function(x, y)
			return x.d < y.d
		end)
		for i, sp in SPECIAL do
			local room = rooms[i]
			if room then
				local best = room.marker
				best:SetAttribute("Reserved", sp[1])
				local floor = best.Position - Vector3.new(0, best.Size.Y / 2, 0)
				local spot = floor + best.CFrame.LookVector * (best.Size.Z / 2 - 6)
				station(sp[1], sp[2], CFrame.lookAt(spot, spot - best.CFrame.LookVector), sp[3])
				print(string.format("[World] %s is in the secret room %d studs from the spawn", sp[2], room.d))
			elseif traderHit then
				-- Not enough secret rooms: fall back to standing by the spawn's trader.
				local tcf = CFrame.lookAt(traderHit.Position, Vector3.new(spawnPos.X, traderHit.Position.Y, spawnPos.Z))
				local want = (tcf * CFrame.new(-16 + i * 8, 0, 0)).Position
				local hit = groundAt(want.X, want.Z)
				if hit then
					station(sp[1], sp[2], CFrame.lookAt(hit.Position, Vector3.new(spawnPos.X, hit.Position.Y, spawnPos.Z)), sp[3])
				end
			end
		end
	end
	-- Small lived-in scenes between the camps: one to three per island.
	local ambient = Instance.new("Folder")
	ambient.Name = "Ambient"
	ambient.Parent = workspace
	local inland = {}
	for _, k in Ambient.KINDS do
		if not Ambient.SHORE[k] then
			table.insert(inland, k)
		end
	end
	local campSpots = {}
	for _, c in places:GetChildren() do
		table.insert(campSpots, c:GetPivot().Position)
	end
	local placedAmbient, kindIx = 0, 0
	for _, isl in ISLANDS do
		if isl.r >= 60 then
			local n = if isl.r > 200 then 3 elseif isl.r > 110 then 2 else 1
			local wantShore = rng:NextNumber() < 0.5
			for i = 1, n do
				local kind, spot
				if i == 1 and wantShore then
					kind = "fishRack"
					spot = coastSpot(isl)
				else
					kindIx += 1
					kind = inland[(kindIx - 1) % #inland + 1]
					spot = flatSpot(isl, 7, 3)
				end
				if spot then
					local clear = true
					for _, c in campSpots do
						if (c - spot).Magnitude < 60 then
							clear = false
							break
						end
					end
					if clear then
						for _, nd in nodes:GetChildren() do
							if (nd:GetPivot().Position - spot).Magnitude < 10 then
								nd:Destroy()
							end
						end
						for _, d in workspace.Decor:GetChildren() do
							if (d.Position - spot).Magnitude < 10 then
								d:Destroy()
							end
						end
						local ok, err = pcall(Ambient.place, ambient, kind, spot, rng:NextNumber(0, math.pi * 2))
						if ok then
							placedAmbient += 1
							table.insert(campSpots, spot)
						else
							warn("[World] ambient " .. kind .. " failed: " .. tostring(err))
						end
					end
				end
			end
			task.wait()
		end
	end
	print("[World] ambient scenes: " .. placedAmbient)
	-- Keep every cave mouth and way out clear: no tree, rock or bush stands in one.
	do
		local mouths = {}
		for _, e in network.entrances or {} do
			table.insert(mouths, e.pos)
		end
		for _, e in network.exits or {} do
			table.insert(mouths, e.pos)
		end
		for _, sh in network.shafts or {} do
			table.insert(mouths, sh.top)
		end
		local nodes = workspace:FindFirstChild("Nodes")
		local cleared = 0
		if nodes then
			for _, m in nodes:GetDescendants() do
				if m:IsA("Model") and m.Parent and m:GetAttribute("NodeType") ~= nil and not string.find(m:GetAttribute("NodeType"), "Seal") then
					local p = m:GetPivot().Position
					for _, at in mouths do
						if math.abs(p.Y - at.Y) < 24 and (Vector3.new(p.X, 0, p.Z) - Vector3.new(at.X, 0, at.Z)).Magnitude < 20 then
							m:Destroy()
							cleared += 1
							break
						end
					end
					if m.Parent then
						for _, at in caveThroats do
							if (p - at).Magnitude < Caves.HALL_R + 3 then
								m:Destroy()
								cleared += 1
								break
							end
						end
					end
				end
			end
		end
		print("[World] cleared " .. cleared .. " nodes out of cave mouths")
	end
	-- Landmarks, camps and scenes reshape the ground after the shafts were opened and
	-- could close a ladder's hole again: clear every shaft once more, last of all, so
	-- nothing generated later ever sits in the way of a ladder out.
	if not WorldBake.baked then
		for _, sh in network.shafts do
			local terrain = WorldBake.terrain
			local x, z = sh.bottom.X, sh.bottom.Z
			local h = sh.top.Y + 12 - sh.bottom.Y
			terrain:FillCylinder(CFrame.new(x, sh.bottom.Y + h / 2, z), h, sh.r, Enum.Material.Air)
			-- A clean mouth: a shallow round dip a little wider than the shaft.
			terrain:FillCylinder(CFrame.new(x, sh.top.Y + 4, z), 8, sh.r + 2.5, Enum.Material.Air)
		end
	end
	-- Anything else standing in a shaft (a prop, a rock, a tree) goes.
	do
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Include
		local folders = {}
		for _, name in { "Nodes", "Decor", "Scenes", "Camps", "Landmarks", "Outposts" } do
			local f = workspace:FindFirstChild(name)
			if f then
				table.insert(folders, f)
			end
		end
		overlap.FilterDescendantsInstances = folders
		local cleared = 0
		for _, sh in network.shafts do
			local h = sh.top.Y + 10 - sh.bottom.Y
			local cf = CFrame.new(sh.bottom.X, sh.bottom.Y + h / 2, sh.bottom.Z)
			for _, p in workspace:GetPartBoundsInBox(cf, Vector3.new(sh.r * 2 - 1, h, sh.r * 2 - 1), overlap) do
				local top: Instance = p
				while top.Parent and not table.find(folders, top.Parent) do
					top = top.Parent
				end
				-- Trees, rocks and decoration go whole; from a landmark or camp only the
				-- single part in the way goes, so the rest of it still stands.
				local folder = top.Parent
				local kind = tostring(top:GetAttribute("NodeType") or "")
				if folder and not string.find(kind, "Seal") and not top:GetAttribute("Boss") then
					if folder.Name == "Nodes" or folder.Name == "Decor" then
						top:Destroy()
					else
						p:Destroy()
					end
					cleared += 1
				end
			end
		end
		print("[World] cleared " .. cleared .. " things out of ladder shafts")
	end
	stage("Drawing the map")
	Minimap.publish(ISLANDS, network, groundAt)
	if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("VerifyCaves") ~= false then
		task.spawn(Caves.verify, workspace.Terrain, network)
	end

	stage("Waking the animals")
	-- Boars roam the two grassy islands.
	Animals.spawnHerd("Boar", Vector3.new(home.x + CloverIsland.Herd.X * H, 0, home.z + CloverIsland.Herd.Y * H), 5)
	local hills = ISLANDS[2]
	Animals.spawnHerd("Boar", Vector3.new(hills.x - 20 * H, 0, hills.z + 45 * H), 6) -- Pine Hills' meadow
	-- Everything else, by island: { kind, herds, per herd, zone }.
	local MOBS = {
		["Clover Island"] = { { "Crab", 2, 3, "palms" } },
		["Tide Isle"] = { { "Boar", 3, 3, "meadow" }, { "Wolf", 2, 3, "forest" }, { "Goat", 2, 3, "rocks" }, { "Crab", 3, 3, "shore" }, { "Turtle", 2, 2, "shore" }, { "BogSlime", 1, 3, "meadow" } },
		["Coral Atoll"] = { { "Crab", 4, 3, "shore" }, { "Boar", 1, 3, "inland" }, { "Turtle", 3, 2, "shore" } },
		["Banana Isle"] = { { "Boar", 2, 3, "inland" }, { "Turtle", 2, 2, "shore" }, { "Crab", 2, 3, "shore" } },
		["Pine Hills"] = { { "Boar", 1, 4, "forest" } },
		["Silver Crags"] = { { "Wolf", 2, 3, "inland" }, { "Goat", 2, 3, "peak" } },
		["Frost Isle"] = { { "Wolf", 3, 3, "slopes" } },
		["Slime Marsh"] = { { "BogSlime", 4, 3, "*" } },
		["Gold Mesa"] = { { "Boar", 2, 3, "inland" }, { "Goat", 3, 3, "*" } },
		["Driftwood Cay"] = { { "Crab", 3, 3, "shore" }, { "Turtle", 2, 2, "shore" } },
		["Old Ruins"] = { { "Wolf", 2, 3, "inland" }, { "Boar", 2, 4, "inland" } },
		["Ember Isle"] = { { "CinderBeetle", 3, 2, "slopes" } },
		["Skull Key"] = { { "Crab", 2, 4, "*" } },
		["Isle 3"] = { { "Crab", 1, 3, "shore" } },
		["Isle 4"] = { { "Boar", 1, 3, "inland" } },
		["Isle 7"] = { { "Crab", 2, 3, "shore" }, { "Turtle", 1, 2, "shore" } },
		["Isle 8"] = { { "Crab", 1, 2, "shore" } },
	}
	-- Wild islands get animals that fit their kind.
	local WILD_MOBS = {
		wild_pine = { { "Boar", 1, 3, "inland" }, { "Wolf", 1, 2, "inland" } },
		wild_beach = { { "Crab", 2, 3, "shore" }, { "Turtle", 1, 2, "shore" } },
		wild_rocks = { { "Goat", 2, 3, "*" } },
		wild_meadow = { { "Boar", 2, 3, "inland" } },
		wild_mesa = { { "Goat", 1, 3, "*" }, { "Crab", 1, 2, "shore" } },
		wild_crescent = { { "Crab", 2, 3, "shore" }, { "Boar", 1, 2, "inland" } },
		wild_lakes = { { "BogSlime", 2, 2, "inland" }, { "Boar", 1, 2, "inland" } },
		wild_jungle = { { "Boar", 1, 3, "inland" }, { "Turtle", 1, 2, "shore" } },
		wild_dunes = { { "Crab", 2, 4, "*" } },
		wild_highland = { { "Wolf", 1, 3, "inland" }, { "Goat", 1, 2, "peak" } },
	}
	for _, isl in ISLANDS do
		local kind = string.match(isl.name, "^Wild %d+$") and isl.biome
		if kind and WILD_MOBS[kind] then
			MOBS[isl.name] = WILD_MOBS[kind]
		end
	end
	for _, isl in ISLANDS do
		for _, mob in MOBS[isl.name] or {} do
			for _ = 1, mob[2] do
				local spot = findSpot(isl, {}, 0, nil, nil, mob[4])
				if spot then
					Animals.spawnHerd(mob[1], spot, mob[3])
				end
			end
		end
	end
	-- Cave Crawlers wait in some of the lower and deep chambers.
	for _, c in network.chambers do
		if (c.tier == "lower" or c.tier == "deep") and rng:NextNumber() < 0.35 then
			Animals.spawnHerd("CaveCrawler", c.pos + Vector3.new(0, 3, 0), rng:NextInteger(1, 2))
		end
	end
	-- Cave Slimes ooze about some of the upper and lower chambers.
	for _, c in network.chambers do
		if (c.tier == "upper" or c.tier == "lower") and rng:NextNumber() < 0.3 then
			Animals.spawnHerd("CaveSlime", c.pos + Vector3.new(0, 3, 0), rng:NextInteger(1, 3))
		end
	end
	-- Bosses wait behind their gates: they spawn when a gate is opened (see above).
	Animals.start()

	stage("Setting everything on the ground")
	pcall(function()
		local settle = require(script.Parent.WorldSettle)
		print("[World] rocks and ores grown into each other, removed: " .. settle.nodeOverlaps(true))
		settle.run(true)
	end)
	stage("Almost there")
	startDayNight()
	stage("Ready")
	if not bakeOnly then
		workspace:SetAttribute("WorldReady", true) -- loading screens and held spawns wait on this (Main)
	end
	if not WorldBake.baked then
		warn("[World] this place has no baked map, so it was built from scratch (slow). See WorldBake.lua for the one-line bake, then save the place.")
	end
end

return WorldBuilder
