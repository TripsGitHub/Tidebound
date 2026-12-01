-- A banana plant, drawn the way they really grow: not a palm, but a thick green
-- false stem of rolled leaf sheaths, a crown of huge paddle leaves that arch up and
-- droop over, torn along their edges, and one heavy stalk that curves out of the
-- crown and hangs down with tiers of banana hands (the same bananas you pick up)
-- ending in a dark purple flower bud.
--
-- BananaPlant.build(model, cf, scale, opts) adds the parts to `model` standing at cf
-- and returns the bottom trunk part. Parts are named Trunk, Frond and Banana (the
-- Banana Giant landmark becomes a node from those names). opts.hands: how many tiers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemModels"))
local Props = require(script.Parent.Props)

local BananaPlant = {}

local rgb = Color3.fromRGB
local STEM = rgb(124, 134, 62)
local STEM_DARK = rgb(98, 104, 50)
local LEAF = rgb(78, 152, 54)
local LEAF_LIGHT = rgb(104, 172, 64)
local RIB = rgb(150, 176, 90)
local TORN = rgb(150, 134, 74)
local STALK = rgb(104, 122, 56)
local BUD = rgb(112, 34, 66)

local function piece(m: Model, props): BasePart
	local p = Props.part(m, props)
	p.CastShadow = props.CastShadow ~= false
	p:SetAttribute("BaseTransparency", p.Transparency)
	p:SetAttribute("BaseCollide", p.CanCollide)
	return p
end

-- One banana from the pickup model, shrunk to `size` studs long, flattened into m.
local function banana(m: Model, cf: CFrame, size: number)
	local ok, fruit = pcall(ItemModels.build, "banana")
	if not ok or not fruit then
		piece(m, { Name = "Banana", Size = Vector3.new(size * 0.25, size, size * 0.25), CFrame = cf, Color = rgb(246, 210, 70), CanCollide = false })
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
			p.CanTouch = false
			p.CastShadow = false
			p.Name = "Banana"
			p:SetAttribute("BaseTransparency", p.Transparency)
			p:SetAttribute("BaseCollide", false)
			p.Parent = m
		end
	end
	fruit:Destroy()
end

function BananaPlant.build(m: Model, cf: CFrame, s: number, opts: { hands: number?, seed: number? }?): BasePart
	local o = opts or {}
	local rng = Random.new(o.seed or math.floor(cf.Position.X * 7 + cf.Position.Z * 13))
	-- The false stem: four stacked sections, thick at the foot and a little leaning.
	local height = 8 * s
	local lean = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.Angles(math.rad(rng:NextNumber(2, 6)), 0, 0)
	local c = cf * lean
	local trunk: BasePart? = nil
	local segs = 4
	for i = 0, segs - 1 do
		local h = height / segs
		local r = (1.0 - i * 0.12) * s
		local seg = piece(m, {
			Name = "Trunk",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h + 0.1 * s, r * 2, r * 2),
			CFrame = c * CFrame.new(0, h * (i + 0.5), 0) * CFrame.Angles(0, i * 0.7, math.pi / 2),
			Color = if i % 2 == 0 then STEM else STEM_DARK,
			Material = Enum.Material.Wood,
		})
		trunk = trunk or seg
		-- Dry brown sheath strips peeling off the lower stem.
		if i <= 1 then
			for k = 0, 2 do
				local a = k * 2.1 + i
				piece(m, { Name = "Trunk", Size = Vector3.new(0.12 * s, h * 0.8, r * 0.9), CFrame = c * CFrame.new(0, h * (i + 0.5), 0) * CFrame.Angles(0, a, 0) * CFrame.new(r * 0.95, 0, 0) * CFrame.Angles(0, 0, math.rad(4)), Color = TORN, Material = Enum.Material.Fabric, CanCollide = false })
			end
		end
	end
	local top = c * CFrame.new(0, height, 0)

	-- The leaves: big paddles, each a rising inner half and a drooping outer half,
	-- with a pale midrib and the odd torn brown edge.
	local leaves = 8
	for i = 0, leaves - 1 do
		local yaw = i / leaves * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local young = i % 4 == 0
		local rise = math.rad(if young then 62 else rng:NextNumber(30, 44))
		local droop = math.rad(if young then 20 else rng:NextNumber(-28, -12))
		local L1, L2, W = 3.6 * s, 4.4 * s, 2.4 * s
		local colour = if i % 2 == 0 then LEAF else LEAF_LIGHT
		local base = top * CFrame.Angles(0, yaw, 0) * CFrame.new(0, -0.3 * s, 0)
		local inner = base * CFrame.Angles(rise, 0, 0)
		piece(m, { Name = "Frond", Size = Vector3.new(W * 0.85, 0.1 * s, L1), CFrame = inner * CFrame.new(0, 0, -L1 / 2), Color = colour, Material = Enum.Material.Grass, CanCollide = false })
		piece(m, { Name = "Frond", Size = Vector3.new(0.22 * s, 0.22 * s, L1), CFrame = inner * CFrame.new(0, 0.08 * s, -L1 / 2), Color = RIB, CanCollide = false })
		local bend = inner * CFrame.new(0, 0, -L1) * CFrame.Angles(droop - rise, 0, 0)
		piece(m, { Name = "Frond", Size = Vector3.new(W, 0.1 * s, L2), CFrame = bend * CFrame.new(0, 0, -L2 / 2), Color = colour:Lerp(rgb(40, 70, 30), 0.12), Material = Enum.Material.Grass, CanCollide = false })
		piece(m, { Name = "Frond", Size = Vector3.new(0.18 * s, 0.18 * s, L2), CFrame = bend * CFrame.new(0, 0.07 * s, -L2 / 2), Color = RIB, CanCollide = false })
		if rng:NextNumber() < 0.45 then
			-- A wind-torn, browning strip down one edge of the outer half.
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			piece(m, { Name = "Frond", Size = Vector3.new(W * 0.22, 0.11 * s, L2 * 0.55), CFrame = bend * CFrame.new(side * W * 0.42, 0, -L2 * 0.7), Color = TORN, Material = Enum.Material.Grass, CanCollide = false })
		end
	end

	-- The bunch: the stalk leaves the crown sideways, bends over and hangs down, with
	-- tiers of hands along it and the purple bud at the very end.
	local out = top * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local arc = out * CFrame.new(0, -0.2 * s, 0)
	piece(m, { Name = "Banana", Size = Vector3.new(0.35 * s, 0.35 * s, 1.8 * s), CFrame = arc * CFrame.Angles(math.rad(10), 0, 0) * CFrame.new(0, 0, -0.9 * s), Color = STALK, Material = Enum.Material.Wood, CanCollide = false })
	local hangTop = (arc * CFrame.new(0, -0.1 * s, -1.8 * s)).Position
	local hands = o.hands or 4
	local tier = 0.75 * s
	local stalkLen = hands * tier + 1.2 * s
	piece(m, { Name = "Banana", Size = Vector3.new(0.3 * s, stalkLen, 0.3 * s), CFrame = CFrame.new(hangTop - Vector3.new(0, stalkLen / 2, 0)), Color = STALK, Material = Enum.Material.Wood, CanCollide = false })
	for h = 0, hands - 1 do
		local y = hangTop.Y - 0.5 * s - h * tier
		local ring = 1 - h * 0.08
		for k = 0, 6 do
			local turn = k / 7 * math.pi * 2 + h * 0.45
			local at = CFrame.new(hangTop.X, y, hangTop.Z) * CFrame.Angles(0, turn, 0)
			-- Fingers point out and curl their tips upwards, like a real hand.
			banana(m, at * CFrame.new(0, 0, -0.5 * s * ring) * CFrame.Angles(math.rad(35), 0, 0) * CFrame.Angles(0, math.pi / 2, 0), 1.25 * s * ring)
		end
	end
	local budAt = hangTop - Vector3.new(0, stalkLen + 0.4 * s, 0)
	local bud = piece(m, { Name = "Banana", Size = Vector3.new(0.9 * s, 1.5 * s, 0.9 * s), CFrame = CFrame.new(budAt), Color = BUD, CanCollide = false })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = bud
	return trunk :: BasePart
end

return BananaPlant
