-- Placing structures. The client sends where it wants to build;
-- the server snaps it to the grid, checks it, and builds it.
local Flames = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Flames"))
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Structures = require(Shared.Structures)
local Meshes = require(Shared.Meshes)
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)
local Quests = require(script.Parent.Quests)
local Crafting = require(script.Parent.Crafting)
local Chests = require(script.Parent.Chests)
local Vehicles = require(script.Parent.Vehicles)
local Farming = require(script.Parent.Farming)
local Access = require(script.Parent.Access)
local Combat = require(script.Parent.Combat)
local TweenService = game:GetService("TweenService")

local Building = {}

local WOOD = Color3.fromRGB(150, 108, 68)
local WOOD_DARK = Color3.fromRGB(108, 76, 48)
local WOOD_LIGHT = Color3.fromRGB(184, 142, 96)
local STONE = Color3.fromRGB(128, 128, 133)
local STONE_DARK = Color3.fromRGB(100, 100, 106)

local rng = Random.new()

-- `solid` parts can be hit and block placement; decoration can't.
local function part(model: Model, solid: boolean, props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanQuery = solid
	-- Only the flat core collides: no logs or boulders sticking out to climb on.
	p.CanCollide = solid
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = model
	return p
end

local function boulder(model: Model, size: number, cf: CFrame, color: Color3)
	part(model, false, { Name = "Rock", Size = Vector3.new(size, size * 0.8, size * 0.9), CFrame = cf * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)), Color = color, Material = Enum.Material.Slate })
	part(model, false, { Name = "Rock", Size = Vector3.new(size * 0.7, size * 0.7, size * 0.7), CFrame = cf * CFrame.new(0, size * 0.15, 0) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)), Color = color:Lerp(Color3.new(1, 1, 1), 0.08), Material = Enum.Material.Slate })
end

local builders = {}

function builders.WoodBase(model: Model, cf: CFrame, size: Vector3)
	local core = part(model, true, { Name = "Core", Size = size - Vector3.new(0, 0.3, 0), CFrame = cf * CFrame.new(0, -0.15, 0), Color = WOOD_LIGHT, Material = Enum.Material.WoodPlanks })
	-- Log border
	for i = 0, 3 do
		local side = cf * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 0.2, size.Z / 2 - 0.45)
		part(model, false, { Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(size.X, 0.9, 0.9), CFrame = side, Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	return core
end

function builders.StoneBase(model: Model, cf: CFrame, size: Vector3)
	local core = part(model, true, { Name = "Core", Size = size - Vector3.new(0, 0.3, 0), CFrame = cf * CFrame.new(0, -0.15, 0), Color = STONE, Material = Enum.Material.Slate })
	-- Chunky boulder border
	local step = 2
	for i = 0, 3 do
		local side = cf * CFrame.Angles(0, i * math.pi / 2, 0)
		for x = -size.X / 2 + 1, size.X / 2 - 1, step do
			boulder(model, rng:NextNumber(1.6, 2.1), side * CFrame.new(x, 0.5, size.Z / 2 - 0.8), if rng:NextNumber() < 0.5 then STONE else STONE_DARK)
		end
	end
	return core
end

function builders.LargeStoneBase(model: Model, cf: CFrame, size: Vector3)
	local core = builders.StoneBase(model, cf, size)
	core.Color = STONE_DARK
	-- Flagstone inlay so it reads as the big one.
	for _, o in { Vector3.new(-size.X / 4, 0, -size.Z / 4), Vector3.new(size.X / 4, 0, size.Z / 4), Vector3.new(-size.X / 4, 0, size.Z / 4), Vector3.new(size.X / 4, 0, -size.Z / 4) } do
		part(model, false, { Name = "Flag", Size = Vector3.new(size.X / 2 - 3, 0.12, size.Z / 2 - 3), CFrame = cf * CFrame.new(o + Vector3.new(0, size.Y / 2 - 0.25, 0)), Color = STONE, Material = Enum.Material.Slate })
	end
	return core
end

function builders.WoodWall(model: Model, cf: CFrame, size: Vector3)
	-- Full length: walls meet their neighbours end to end, no cracks.
	local core = part(model, true, { Name = "Core", Size = size - Vector3.new(0, 0, 0.3), CFrame = cf, Color = WOOD, Material = Enum.Material.Wood })
	-- Upright logs with pointed tops, like a palisade.
	local logs = math.max(7, math.round(size.X / 1.4))
	local w = size.X / logs
	for i = 0, logs - 1 do
		local x = -size.X / 2 + w * (i + 0.5)
		local h = size.Y - 0.8 + (i % 2) * 0.4
		part(model, false, { Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, w + 0.05, w + 0.05), CFrame = cf * CFrame.new(x, -size.Y / 2 + h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = if i % 2 == 0 then WOOD else WOOD_DARK, Material = Enum.Material.Wood })
		local tip = part(model, false, { Name = "Tip", Size = Vector3.new(w * 0.7, 0.9, w * 0.7), CFrame = cf * CFrame.new(x, -size.Y / 2 + h + 0.3, 0) * CFrame.Angles(0, math.rad(45), 0), Color = WOOD_LIGHT, Material = Enum.Material.Wood })
		tip.Shape = Enum.PartType.Block
	end
	return core
end

function builders.StoneWall(model: Model, cf: CFrame, size: Vector3)
	local core = part(model, true, { Name = "Core", Size = size - Vector3.new(0, 0.3, 0.4), CFrame = cf, Color = STONE_DARK, Material = Enum.Material.Slate })
	for row = 0, math.floor((size.Y - 1) / 2.2) - 1 do
		local y = -size.Y / 2 + 1.1 + row * 2.2
		-- Every other row is staggered, but no stone ever pokes past the wall's ends
		-- (gate pillars are only 3 studs wide).
		local shift = if row % 2 == 1 and size.X > 4 then 1 else 0
		for x = -size.X / 2 + 1 + shift, size.X / 2 - 1, 2 do
			boulder(model, math.min(rng:NextNumber(2.1, 2.6), size.X - 0.4), cf * CFrame.new(math.min(x, size.X / 2 - 1.1), y, 0), if rng:NextNumber() < 0.5 then STONE else STONE_DARK)
		end
	end
	return core
end

-- A wooden storage chest: planked box, darker lid, iron bands and a brass lock.
-- A raised wooden box full of dark soil, with corner posts.
function builders.PlantBox(model: Model, cf: CFrame, size: Vector3)
	local core = part(model, true, { Name = "Core", Size = size, CFrame = cf, Color = Color3.fromRGB(70, 48, 32), Material = Enum.Material.Ground })
	for i = 0, 3 do
		local side = cf * CFrame.Angles(0, i * math.pi / 2, 0)
		part(model, false, { Name = "Plank", Size = Vector3.new(size.X + 0.5, size.Y + 0.4, 0.5), CFrame = side * CFrame.new(0, 0.2, size.Z / 2), Color = if i % 2 == 0 then WOOD else WOOD_DARK, Material = Enum.Material.WoodPlanks })
		part(model, false, { Name = "Post", Size = Vector3.new(0.7, size.Y + 0.8, 0.7), CFrame = side * CFrame.new(size.X / 2, 0.4, size.Z / 2), Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	-- Furrows in the soil.
	for r = -1, 1 do
		part(model, false, { Name = "Furrow", Size = Vector3.new(size.X - 1, 0.2, 0.6), CFrame = cf * CFrame.new(0, size.Y / 2 + 0.02, r * size.Z * 0.28), Color = Color3.fromRGB(56, 38, 26), Material = Enum.Material.Ground })
	end
	return core
end

function builders.Chest(model: Model, cf: CFrame, size: Vector3)
	local bodyH = size.Y * 0.68
	local core = part(model, true, { Name = "Core", Size = Vector3.new(size.X, bodyH, size.Z), CFrame = cf * CFrame.new(0, -size.Y / 2 + bodyH / 2, 0), Color = WOOD, Material = Enum.Material.WoodPlanks })
	local lidH = size.Y - bodyH
	part(model, false, { Name = "Lid", Size = Vector3.new(size.X + 0.2, lidH, size.Z + 0.2), CFrame = cf * CFrame.new(0, size.Y / 2 - lidH / 2, 0), Color = WOOD_DARK, Material = Enum.Material.WoodPlanks })
	for _, x in { -size.X * 0.32, size.X * 0.32 } do
		part(model, false, { Name = "Band", Size = Vector3.new(0.35, size.Y + 0.05, size.Z + 0.3), CFrame = cf * CFrame.new(x, 0, 0), Color = Color3.fromRGB(80, 80, 86), Material = Enum.Material.Metal })
	end
	part(model, false, { Name = "Lock", Size = Vector3.new(0.7, 0.8, 0.25), CFrame = cf * CFrame.new(0, size.Y / 2 - lidH - 0.1, -size.Z / 2 - 0.2), Color = Color3.fromRGB(214, 176, 72), Material = Enum.Material.Metal })
	return core
end

function builders.Campfire(model: Model, cf: CFrame, size: Vector3)
	local core = part(model, true, { Name = "Core", Size = Vector3.new(size.X, 0.4, size.Z), CFrame = cf * CFrame.new(0, -size.Y / 2 + 0.2, 0), Transparency = 1, CanCollide = false })
	local ringR = size.X * 0.4
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		boulder(model, 1.5, cf * CFrame.new(math.cos(a) * ringR, -size.Y / 2 + 0.6, math.sin(a) * ringR), STONE)
	end
	for i = 0, 3 do
		-- Logs leaning in toward the middle, like a teepee.
		local a = i * math.pi / 2 + 0.4
		part(model, false, { Name = "Log", Size = Vector3.new(0.8, 0.8, size.X * 0.55), CFrame = cf * CFrame.new(math.cos(a) * 1.3, -size.Y / 2 + 1.2, math.sin(a) * 1.3) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(math.rad(35), 0, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	Flames.add(core, { size = 6.75 })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 80)
	light.Range = 32
	light.Brightness = 2.2
	light.Shadows = true
	light.Parent = core

	-- Cooking and smelting: drop raw meat or ore into the fire (Smelting.lua).
	return core
end

-- Round 7 structures -----------------------------------------------------------
local Tiers = require(Shared.Tiers)

-- A tribe totem: a carved pole of stacked faces under a tribe-coloured banner and a
-- glowing crown. Placed by a tribe chief (see onPlace); pays Shells while it stands.
function builders.TribeTotem(model: Model, cf: CFrame, size: Vector3, owner: Player?)
	local base = -size.Y / 2
	local core = part(model, true, { Name = "Core", Size = Vector3.new(2.6, size.Y, 2.6), CFrame = cf, Color = WOOD_DARK, Material = Enum.Material.Wood })
	part(model, false, { Name = "Footing", Size = Vector3.new(size.X, 0.8, size.Z), CFrame = cf * CFrame.new(0, base + 0.4, 0), Color = STONE_DARK, Material = Enum.Material.Slate })
	local colour = (owner and owner:GetAttribute("TribeColor")) or Color3.fromRGB(214, 64, 52)
	for i = 0, 2 do
		local y = base + 2 + i * 2.9
		local face = part(model, false, { Name = "Face", Size = Vector3.new(3, 2.4, 3), CFrame = cf * CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(i * 30), 0), Color = if i % 2 == 0 then WOOD else WOOD_LIGHT, Material = Enum.Material.Wood })
		for sx = -1, 1, 2 do
			part(model, false, { Name = "Eye", Size = Vector3.new(0.5, 0.4, 0.2), CFrame = face.CFrame * CFrame.new(sx * 0.6, 0.35, -1.55), Color = Color3.fromRGB(30, 22, 16), Material = Enum.Material.SmoothPlastic })
		end
		part(model, false, { Name = "Mouth", Size = Vector3.new(1.4, 0.35, 0.2), CFrame = face.CFrame * CFrame.new(0, -0.55, -1.55), Color = colour, Material = Enum.Material.SmoothPlastic })
	end
	for sx = -1, 1, 2 do
		part(model, false, { Name = "Wing", Size = Vector3.new(2.2, 0.5, 0.9), CFrame = cf * CFrame.new(sx * 2.2, base + 8.6, 0) * CFrame.Angles(0, 0, math.rad(sx * -20)), Color = colour, Material = Enum.Material.Wood })
	end
	part(model, false, { Name = "Banner", Size = Vector3.new(0.15, 2.6, 1.8), CFrame = cf * CFrame.new(1.4, base + 6.6, 0), Color = colour, Material = Enum.Material.Fabric })
	local crown = part(model, false, { Name = "Crown", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = cf * CFrame.new(0, size.Y / 2 + 0.3, 0), Color = colour, Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = colour, 18, 1.4
	light.Parent = crown
	return core
end

-- A round torch head on top of a stake: cord wraps, a small iron cup, a pitch-soaked
-- cloth ball with glowing embers, and a Tidebound flame (Flames.lua). top is the
-- CFrame at the top of the stake; k scales it. Returns the ember (the light's home).
local CORD = Color3.fromRGB(204, 176, 122)
local function torchHead(model: Model, top: CFrame, k: number): BasePart
	local up = CFrame.Angles(0, 0, math.pi / 2) -- cylinders lie along X; stand them up
	for i = 0, 2 do
		part(model, false, { Name = "TorchCord", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.16 * k, 0.66 * k, 0.66 * k), CFrame = top * CFrame.new(0, -(1.0 + i * 0.28) * k, 0) * up, Color = CORD, Material = Enum.Material.Fabric, CanQuery = false })
	end
	part(model, false, { Name = "TorchCup", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5 * k, 1.05 * k, 1.05 * k), CFrame = top * CFrame.new(0, 0.05 * k, 0) * up, Color = Color3.fromRGB(70, 64, 60), Material = Enum.Material.Metal, CanQuery = false })
	part(model, false, { Name = "TorchCloth", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.95 * k, CFrame = top * CFrame.new(0, 0.42 * k, 0), Color = Color3.fromRGB(86, 58, 38), Material = Enum.Material.Fabric, CanQuery = false })
	local ember = part(model, false, { Name = "TorchEmber", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6 * k, CFrame = top * CFrame.new(0, 0.7 * k, 0), Color = Color3.fromRGB(255, 150, 50), Material = Enum.Material.Neon, CanQuery = false })
	ember.CastShadow = false
	Flames.add(ember, { size = 2.4 * k })
	return ember
end

-- A torch on a round stake: an invisible core for hits and placing, and a round
-- tapered stake with the torch head on top.
function builders.Torch(model: Model, cf: CFrame, size: Vector3)
	local core = part(model, true, { Name = "Core", Size = Vector3.new(0.7, size.Y, 0.7), CFrame = cf, Transparency = 1 })
	local h = size.Y - 0.8
	local up = CFrame.Angles(0, 0, math.pi / 2)
	part(model, false, { Name = "Stake", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 0.5, 0.5), CFrame = cf * CFrame.new(0, -0.4, 0) * up, Color = WOOD_DARK, Material = Enum.Material.Wood })
	part(model, false, { Name = "StakeFoot", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 0.62, 0.62), CFrame = cf * CFrame.new(0, -size.Y / 2 + 0.25, 0) * up, Color = WOOD_DARK:Lerp(Color3.new(0, 0, 0), 0.15), Material = Enum.Material.Wood })
	local ember = torchHead(model, cf * CFrame.new(0, size.Y / 2 - 0.8, 0), 1)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 170, 90), 26, 1.8, true
	light.Parent = ember
	return core
end

-- A lantern hung from the arm of a post: glass box with a steady glow.
function builders.Lamp(model: Model, cf: CFrame, size: Vector3)
	local core = part(model, true, { Name = "Core", Size = Vector3.new(0.8, size.Y, 0.8), CFrame = cf, Color = WOOD_DARK, Material = Enum.Material.Wood })
	part(model, false, { Name = "Arm", Size = Vector3.new(0.4, 0.4, 2.2), CFrame = cf * CFrame.new(0, size.Y / 2 - 0.4, -0.9), Color = WOOD_DARK, Material = Enum.Material.Wood })
	local glass = part(model, false, { Name = "Lantern", Size = Vector3.new(1.1, 1.4, 1.1), CFrame = cf * CFrame.new(0, size.Y / 2 - 1.5, -1.8), Color = Color3.fromRGB(255, 214, 140), Material = Enum.Material.Neon, Transparency = 0.25 })
	part(model, false, { Name = "Cap", Size = Vector3.new(1.4, 0.3, 1.4), CFrame = glass.CFrame * CFrame.new(0, 0.85, 0), Color = Color3.fromRGB(60, 56, 54), Material = Enum.Material.Metal })
	part(model, false, { Name = "Cap", Size = Vector3.new(1.3, 0.25, 1.3), CFrame = glass.CFrame * CFrame.new(0, -0.8, 0), Color = Color3.fromRGB(60, 56, 54), Material = Enum.Material.Metal })
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 200, 130), 40, 2, true
	light.Parent = glass
	return core
end

-- A low wooden bed with a straw mattress, a pillow and a hide blanket.
function builders.Bed(model: Model, cf: CFrame, size: Vector3, owner: Player?)
	local core = part(model, true, { Name = "Core", Size = Vector3.new(size.X, 1, size.Z), CFrame = cf * CFrame.new(0, -size.Y / 2 + 0.5, 0), Color = WOOD, Material = Enum.Material.WoodPlanks })
	part(model, false, { Name = "Mattress", Size = Vector3.new(size.X - 0.4, 0.6, size.Z - 0.4), CFrame = cf * CFrame.new(0, -size.Y / 2 + 1.3, 0), Color = Color3.fromRGB(214, 190, 130), Material = Enum.Material.Fabric })
	part(model, false, { Name = "Pillow", Size = Vector3.new(size.X - 1.2, 0.5, 1.4), CFrame = cf * CFrame.new(0, -size.Y / 2 + 1.8, size.Z / 2 - 1.2), Color = Color3.fromRGB(240, 232, 214), Material = Enum.Material.Fabric })
	part(model, false, { Name = "Blanket", Size = Vector3.new(size.X - 0.2, 0.2, size.Z * 0.55), CFrame = cf * CFrame.new(0, -size.Y / 2 + 1.7, -size.Z * 0.18), Color = Color3.fromRGB(150, 82, 56), Material = Enum.Material.Fabric })
	part(model, false, { Name = "Headboard", Size = Vector3.new(size.X, 2.4, 0.5), CFrame = cf * CFrame.new(0, -size.Y / 2 + 1.2, size.Z / 2 - 0.25), Color = WOOD_DARK, Material = Enum.Material.Wood })
	-- Sleeping in it sets where you wake up after dying.
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Set spawn here"
	prompt.ObjectText = "Bed"
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = core
	require(script.Parent.Use).bind(prompt, function(who)
		if who.UserId ~= model:GetAttribute("OwnerId") then
			Remotes.Notify:FireClient(who, "That bed isn't yours", "warn")
			return
		end
		who:SetAttribute("BedAt", core.Position + Vector3.new(0, 4, 0))
		Remotes.Notify:FireClient(who, "You'll wake up here when you die", "good")
	end)
	if owner then
		owner:SetAttribute("BedAt", core.Position + Vector3.new(0, 4, 0))
	end
	return core
end

-- A wooden frame of sharpened stakes, low to the ground. Bites anyone but its owner.
function builders.SpikeTrap(model: Model, cf: CFrame, size: Vector3)
	local core = part(model, true, { Name = "Core", Size = size, CFrame = cf, Color = WOOD_DARK, Material = Enum.Material.Wood, CanCollide = false })
	core.CanTouch = true
	for x = -2, 2, 1 do
		for z = -2, 2, 1 do
			if (x + z) % 2 == 0 then
				part(model, false, { Name = "Spike", Size = Vector3.new(0.35, 1.4, 0.35), CFrame = cf * CFrame.new(x * 1.1, 0.6, z * 1.1) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(196, 184, 160), Material = Enum.Material.Wood })
			end
		end
	end
	local last: { [Instance]: number } = {}
	core.Touched:Connect(function(hit)
		local m = hit:FindFirstAncestorOfClass("Model")
		local hum = m and m:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return
		end
		local who = Players:GetPlayerFromCharacter(m)
		if who and who.UserId == model:GetAttribute("OwnerId") then
			return
		end
		if (last[m :: Model] or 0) + 1 > os.clock() then
			return
		end
		last[m :: Model] = os.clock()
		hum:TakeDamage(12)
	end)
	-- Beasts are moved by script, so Touched doesn't see them: check for them instead.
	task.spawn(function()
		local Animals = require(script.Parent.Animals)
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		while model.Parent do
			task.wait(0.5)
			local animals = workspace:FindFirstChild("Animals")
			local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerId") or 0)
			if animals and owner then
				params.FilterDescendantsInstances = { animals }
				local seen = {}
				for _, p in workspace:GetPartBoundsInBox(core.CFrame, core.Size + Vector3.new(0, 4, 0), params) do
					local a = p:FindFirstAncestorOfClass("Model")
					while a and a.Parent ~= animals do
						a = a:FindFirstAncestorOfClass("Model")
					end
					if a and not seen[a] and (last[a] or 0) + 1 <= os.clock() then
						seen[a] = true
						last[a] = os.clock()
						Animals.damage(a, 12, owner)
					end
				end
			end
		end
	end)
	return core
end

-- A climbable ladder (a truss inside, so the character climbs it).
function builders.Ladder(model: Model, cf: CFrame, size: Vector3)
	local core = Instance.new("TrussPart")
	core.Name = "Core"
	core.Anchored = true
	core.Size = Vector3.new(2, size.Y, 2)
	core.CFrame = cf
	core.Transparency = 1
	core.Parent = model
	for sx = -1, 1, 2 do
		part(model, false, { Name = "Rail", Size = Vector3.new(0.4, size.Y, 0.4), CFrame = cf * CFrame.new(sx * 1.3, 0, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	for y = -size.Y / 2 + 1, size.Y / 2 - 0.5, 1.6 do
		part(model, false, { Name = "Rung", Size = Vector3.new(2.6, 0.3, 0.3), CFrame = cf * CFrame.new(0, y, 0), Color = WOOD, Material = Enum.Material.Wood })
	end
	return core :: any
end

-- Ore walls: a stone wall faced with plates of the ore, with a rim along the top.
-- Ore chests and carts: the wooden chest bound in the ore.
for name, def in Structures do
	if type(def) ~= "table" or not def.tier or def.plain or def.gate or def.tile then
		continue
	end
	local tier = Tiers.get(def.tier) :: any
	if def.wall then
		builders[name] = function(model: Model, cf: CFrame, size: Vector3)
			local core = part(model, true, { Name = "Core", Size = size - Vector3.new(0, 0.3, 0.4), CFrame = cf, Color = STONE_DARK, Material = Enum.Material.Slate })
			-- Plates sized to the piece (gate pillars and lintels are smaller than a
			-- wall): whole rows and columns that always stay inside the wall's face.
			local rows = math.max(1, math.floor((size.Y - 1.2) / 4.4 + 0.5))
			local cols = math.max(1, math.floor(size.X / 6 + 0.5))
			local rowH = (size.Y - 1.2) / rows
			local colW = size.X / cols
			for row = 0, rows - 1 do
				for col = 0, cols - 1 do
					local y = -size.Y / 2 + 0.3 + (row + 0.5) * rowH
					local x = -size.X / 2 + (col + 0.5) * colW
					for side = -1, 1, 2 do
						part(model, false, { Name = "Plate", Size = Vector3.new(math.max(0.4, colW - 0.5), math.max(0.4, rowH - 0.4), 0.25), CFrame = cf * CFrame.new(x, y, side * (size.Z / 2 - 0.05)), Color = if (row + col) % 2 == 0 then tier.plate else tier.plate:Lerp(tier.trim, 0.3), Material = Enum.Material.Metal })
					end
				end
			end
			part(model, false, { Name = "Rim", Size = Vector3.new(size.X + 0.2, 0.6, size.Z + 0.3), CFrame = cf * CFrame.new(0, size.Y / 2 - 0.3, 0), Color = tier.trim, Material = Enum.Material.Metal })
			if tier.glow then
				part(model, false, { Name = "Glow", Size = Vector3.new(size.X - 1, 0.2, size.Z + 0.35), CFrame = cf * CFrame.new(0, size.Y / 2 - 0.75, 0), Color = tier.accent, Material = Enum.Material.Neon })
			end
			return core
		end
	elseif def.chest and not def.cart then
		builders[name] = function(model: Model, cf: CFrame, size: Vector3)
			local core = builders.Chest(model, cf, size)
			for _, p in model:GetChildren() do
				if p:IsA("BasePart") and (p.Name == "Band" or p.Name == "Lock") then
					p.Color = if p.Name == "Lock" then tier.accent else tier.plate
				end
			end
			return core
		end
	elseif def.cart then
		builders[name] = function(model: Model, cf: CFrame, size: Vector3)
			local boxH = size.Y * 0.55
			local core = part(model, true, { Name = "Core", Size = Vector3.new(size.X, boxH, size.Z), CFrame = cf * CFrame.new(0, size.Y / 2 - boxH / 2, 0), Color = WOOD, Material = Enum.Material.WoodPlanks })
			for sx = -1, 1, 2 do
				for sz = -1, 1, 2 do
					part(model, false, { Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 2.2, 2.2), CFrame = cf * CFrame.new(sx * (size.X / 2 - 1.2), -size.Y / 2 + 1.1, sz * (size.Z / 2 + 0.2)) * CFrame.Angles(0, math.rad(90), 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
									end
			end
			part(model, false, { Name = "Rim", Size = Vector3.new(size.X + 0.2, 0.3, size.Z + 0.2), CFrame = cf * CFrame.new(0, size.Y / 2 - 0.15, 0), Color = if def.tier == "wood" then WOOD_DARK else tier.plate, Material = if def.tier == "wood" then Enum.Material.Wood else Enum.Material.Metal })
			part(model, false, { Name = "Handle", Size = Vector3.new(0.3, 0.3, 3), CFrame = cf * CFrame.new(-size.X / 2 - 1.2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
			return core
		end
	end
end

-- Gates: the tier's wall, cut into two pillars and a lintel, with a door in the gap.
-- The invisible core covers the whole gate (hits, placement) but doesn't collide; the
-- pillars, lintel and door do. The door swings open on its hinge (see setupGate).
local DOOR_W, DOOR_H = 6, 11

-- A stretched Blender mesh along a piece: a long wall gets several copies side by
-- side (about 10 studs each) so its logs keep their shape instead of being pulled
-- wide. Returns the parts (not query-able), or nil if the mesh isn't loaded.
local function meshRow(name: string, cf: CFrame, size: Vector3, tile: boolean?): { BasePart }?
	local count = if tile then math.max(1, math.round(size.X / 10)) else 1
	local w = size.X / count
	local parts = {}
	for i = 0, count - 1 do
		local mesh = Meshes.build(name, { fit = Vector3.new(w, size.Y, size.Z), collide = false })
		if not mesh then
			return nil
		end
		mesh:PivotTo(cf * CFrame.new(-size.X / 2 + w * (i + 0.5), -size.Y / 2, 0))
		for _, p in mesh:GetChildren() do
			(p :: BasePart).CanQuery = false
			p.Parent = nil -- out before the Destroy below, or it goes with it (Parent locked)
			table.insert(parts, p :: BasePart)
		end
		mesh:Destroy()
	end
	return parts
end

local function wallPiece(model: Model, wallName: string, cf: CFrame, size: Vector3)
	local temp = Instance.new("Model")
	local core = builders[wallName](temp, cf, size)
	if wallName == "WoodWall" then
		local parts = meshRow("woodwall", cf, size, true)
		if parts then
			for _, p in temp:GetChildren() do
				if p ~= core and p:IsA("BasePart") then
					p:Destroy()
				end
			end
			core.Transparency = 1
			for _, p in parts do
				p.Parent = temp
			end
		end
	end
	core.Name = "Segment"
	for _, p in temp:GetChildren() do
		p.Parent = model
	end
	temp:Destroy()
end

local function tierLook(tierId: string): (Color3, Color3, Color3, Enum.Material, boolean)
	local tier = Tiers.get(tierId) :: any
	if tierId == "wood" then
		return WOOD_DARK, WOOD_LIGHT, WOOD, Enum.Material.WoodPlanks, false
	elseif tierId == "stone" then
		return STONE, STONE_DARK, WOOD_DARK, Enum.Material.Slate, false
	end
	local mat = if tier.style == "crystal" then Enum.Material.Glass else Enum.Material.Metal
	return tier.plate, tier.trim, tier.accent, mat, tier.glow
end

local function gateBuilder(def)
	return function(model: Model, cf: CFrame, size: Vector3)
		local core = part(model, true, { Name = "Core", Size = size, CFrame = cf, Transparency = 1 })
		core.CanCollide = false
		local side = (size.X - DOOR_W) / 2
		for sx = -1, 1, 2 do
			wallPiece(model, def.wallOf, cf * CFrame.new(sx * (DOOR_W / 2 + side / 2), 0, 0), Vector3.new(side, size.Y, size.Z))
		end
		local lintelH = size.Y - DOOR_H
		wallPiece(model, def.wallOf, cf * CFrame.new(0, size.Y / 2 - lintelH / 2, 0), Vector3.new(DOOR_W, lintelH, size.Z))
		-- No separate door model: the doorway is filled with the gate's own wall,
		-- framed so it reads as a gate. Opening it (E, see setupGate) makes the fill
		-- vanish at once and closing brings it straight back, no animation.
		local _, trim = tierLook(def.tier)
		local frame = if def.tier == "wood" or def.tier == "stone" then WOOD_DARK else trim
		local frameMat = if def.tier == "wood" or def.tier == "stone" then Enum.Material.Wood else Enum.Material.Metal
		local doorCf = cf * CFrame.new(0, -size.Y / 2 + DOOR_H / 2, 0)
		local fz = size.Z + 0.3
		for sx = -1, 1, 2 do
			part(model, false, { Name = "Jamb", Size = Vector3.new(0.6, DOOR_H, fz), CFrame = doorCf * CFrame.new(sx * (DOOR_W / 2 - 0.3), 0, 0), Color = frame, Material = frameMat })
		end
		part(model, false, { Name = "Header", Size = Vector3.new(DOOR_W + 0.4, 0.7, fz + 0.1), CFrame = doorCf * CFrame.new(0, DOOR_H / 2 - 0.35, 0), Color = frame, Material = frameMat })
		local fill = Instance.new("Model")
		fill.Name = "GateFill"
		local temp = Instance.new("Model")
		-- The fill closes the whole doorway (no slit beside it to squeeze through);
		-- the jambs and header sit over its edges.
		wallPiece(temp, def.wallOf, doorCf, Vector3.new(DOOR_W, DOOR_H, size.Z - 0.2))
		for _, p in temp:GetChildren() do
			p.Parent = fill
		end
		temp:Destroy()
		fill.Parent = model
		model:SetAttribute("DoorClosed", doorCf)
		return core
	end
end

local function tileBuilder(def)
	return function(model: Model, cf: CFrame, size: Vector3)
		local plate, trim, accent, mat, glow = tierLook(def.tier)
		local top = if def.tier == "wood" then WOOD else plate
		local core = part(model, true, { Name = "Core", Size = size, CFrame = cf, Color = if def.tier == "wood" then WOOD_DARK else trim, Material = if def.tier == "wood" then Enum.Material.Wood else mat })
		-- Planks and slabs keep the same size on a bigger surface: there are just more.
		local cells = math.max(1, math.round(size.X / Structures.CELL))
		if def.tier == "wood" then
			local planks = 6 * cells
			local w = size.X / planks
			for i = 0, planks - 1 do
				part(model, false, { Name = "Plank", Size = Vector3.new(w - 0.12, 0.2, size.Z - 0.2), CFrame = cf * CFrame.new(-size.X / 2 + w / 2 + i * w, size.Y / 2 + 0.05, 0), Color = if i % 2 == 0 then WOOD else WOOD_LIGHT, Material = Enum.Material.WoodPlanks })
			end
		else
			local slabs = 3 * cells
			local w = size.X / slabs
			for gx = 0, slabs - 1 do
				for gz = 0, slabs - 1 do
					part(model, false, { Name = "Slab", Size = Vector3.new(w - 0.3, 0.2, w - 0.3), CFrame = cf * CFrame.new(-size.X / 2 + w / 2 + gx * w, size.Y / 2 + 0.05, -size.Z / 2 + w / 2 + gz * w), Color = if (gx + gz) % 2 == 0 then top else top:Lerp(Color3.new(0, 0, 0), 0.12), Material = mat })
				end
			end
			if glow then
				part(model, false, { Name = "Glow", Size = Vector3.new(1, 0.22, 1), CFrame = cf * CFrame.new(0, size.Y / 2 + 0.08, 0) * CFrame.Angles(0, math.rad(45), 0), Color = accent, Material = Enum.Material.Neon })
			end
		end
		return core
	end
end

for name, def in Structures do
	if type(def) == "table" then
		if def.gate then
			builders[name] = gateBuilder(def)
		elseif def.tile then
			-- Surfaces: floors and flat roofs are the same piece, laid on the ground, a
			-- base or on top of your walls.
			builders[name] = tileBuilder(def)
		end
	end
end

-- Opening a gate: E at the doorway. The fill vanishes at once (no animation) and
-- comes straight back on the next E. It stays open until someone closes it. Only those who may use it (Access.canUse) can.
local function setupGate(model: Model, core: BasePart)
	local fill = model:FindFirstChild("GateFill") :: Model?
	local closed = model:GetAttribute("DoorClosed")
	if not fill or typeof(closed) ~= "CFrame" then
		return
	end
	local parts: { [BasePart]: { t: number, c: boolean, q: boolean } } = {}
	for _, p in fill:GetDescendants() do
		if p:IsA("BasePart") then
			parts[p] = { t = p.Transparency, c = p.CanCollide, q = p.CanQuery }
		end
	end
	local at = Instance.new("Attachment")
	at.Name = "DoorPrompt"
	at.Position = core.CFrame:PointToObjectSpace(closed.Position)
	at.Parent = core
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GatePrompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = model:GetAttribute("DisplayName") or "Gate"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = at
	local open = false
	local token = 0
	local function setOpen(v: boolean)
		open = v
		token += 1
		model:SetAttribute("Open", v)
		prompt.ActionText = if v then "Close" else "Open"
		for p, was in parts do
			if p.Parent then
				p.Transparency = if v then 1 else was.t
				p.CanCollide = if v then false else was.c
				p.CanQuery = if v then false else was.q
			end
		end
	end
	require(script.Parent.Use).bind(prompt, function(player)
		if not Access.canUse(player, model) then
			Remotes.Notify:FireClient(player, if model:GetAttribute("Locked") then "That gate is locked" else "That gate isn't yours", "warn")
			return
		end
		setOpen(not open)
	end)
end

-- Locking: the owner's client shows a Lock / Unlock prompt on each lockable build
-- (client/Locks.lua) and sends ToggleLock.
function Building.toggleLock(player: Player, model: unknown)
	if typeof(model) ~= "Instance" or not (model :: Instance):IsA("Model") or (model :: Instance).Parent ~= workspace.Structures then
		return
	end
	local m = model :: Model
	if m:GetAttribute("OwnerId") ~= player.UserId then
		return
	end
	local def = Structures[m:GetAttribute("StructureType") or ""]
	if not Access.lockable(def) then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not m.PrimaryPart or (root.Position - m.PrimaryPart.Position).Magnitude > 20 then
		return
	end
	local locked = not m:GetAttribute("Locked")
	m:SetAttribute("Locked", locked)
	Remotes.Notify:FireClient(player, (m:GetAttribute("DisplayName") or "It") .. (if locked then " locked: only you can use it" else " unlocked: your tribe can use it too"), "good")
end

local function characterList(): { Instance }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- Structures that have a Blender mesh. The builder still makes the invisible core
-- (collision, hits, fire, prompts); the mesh replaces the block decoration.
local STRUCTURE_MESHES = {
	WoodWall = { mesh = "woodwall", stretch = true, tile = true },
	WoodBase = { mesh = "woodfloor", stretch = true },
	Campfire = { mesh = "campfire" },
}

local function dressWithMesh(model: Model, core: BasePart, structure: string, cf: CFrame, size: Vector3)
	local spec = STRUCTURE_MESHES[structure]
	if not spec then
		return
	end
	local parts: { BasePart }? = nil
	if spec.stretch then
		parts = meshRow(spec.mesh, cf, size, spec.tile)
	else
		local mesh = Meshes.build(spec.mesh, { width = size.X, collide = false })
		if mesh then
			mesh:PivotTo(cf * CFrame.new(0, -size.Y / 2, 0))
			parts = {}
			for _, p in mesh:GetChildren() do
				(p :: BasePart).CanQuery = false
				p.Parent = nil
				table.insert(parts :: { BasePart }, p :: BasePart)
			end
			mesh:Destroy()
		end
	end
	if not parts then
		return
	end
	for _, p in model:GetChildren() do
		if p ~= core and p:IsA("BasePart") then
			p:Destroy()
		end
	end
	core.Transparency = 1
	for _, p in parts do
		p.Parent = model
	end
end

-- Builds the structure at cf, owned by userId. No checks: callers check first.
local function construct(ownerId: number, ownerPlayer: Player?, itemId: string, cf: CFrame, tiles: number, hp: number?, stored: any?): Model
	local item = Items[itemId]
	local def = Structures[item.structure]
	tiles = Structures.tilesFor(item.structure, tiles)
	local size = Structures.buildSize(item.structure, tiles)
	local model = Instance.new("Model")
	model.Name = item.structure
	local core = builders[item.structure](model, cf, size, ownerPlayer)
	model.PrimaryPart = core
	dressWithMesh(model, core, item.structure, cf, size)
	local maxHp = Structures.hpFor(item.structure, tiles)
	model:SetAttribute("StructureType", item.structure)
	model:SetAttribute("ItemId", itemId)
	model:SetAttribute("Tiles", tiles)
	model:SetAttribute("DisplayName", item.name)
	model:SetAttribute("HP", math.min(hp or maxHp, maxHp))
	model:SetAttribute("MaxHP", maxHp)
	model:SetAttribute("OwnerId", ownerId)
	-- A totem rebuilt from a save or a moved base keeps paying its tribe.
	if def.totem and ownerPlayer and ownerPlayer:GetAttribute("Tribe") then
		model:SetAttribute("TotemTribe", ownerPlayer:GetAttribute("Tribe"))
		model:SetAttribute("PlacedAt", os.time())
	end
	if ownerPlayer and ownerPlayer:GetAttribute("Tribe") ~= nil then
		model:SetAttribute("OwnerTribe", ownerPlayer:GetAttribute("Tribe"))
	end
	if Access.lockable(def) then
		model:SetAttribute("Lockable", true)
		model:SetAttribute("Locked", false)
	end
	if def.gate then
		setupGate(model, core)
	end
	if def.chest then
		model:SetAttribute("Capacity", def.chest)
		Chests.setup(model, stored)
	end
	if def.planter then
		Farming.setup(model, stored)
	end
	if def.cart then
		-- Carts roll: an invisible low-friction skid under the wheels touches the
		-- ground, the seat sits on the back of the box, and the owner can drive it.
		local skid = part(model, true, { Name = "Skid", Size = Vector3.new(size.X - 0.4, 0.6, size.Z), CFrame = cf * CFrame.new(0, -size.Y / 2 + 0.3, 0), Transparency = 1 })
		skid.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.05, 0, 1, 1)
		local seatCf = cf * CFrame.new(size.X / 2 - 1.3, size.Y / 2 + 0.25, 0) * CFrame.Angles(0, math.rad(90), 0)
		local rig = Vehicles.rig(model, core, "cart", def.speed or 24, seatCf)
		model:SetAttribute("Forward", Vector3.new(-1, 0, 0))
		-- Pack it up: its owner holds P to fold the cart back into their bag, with
		-- everything that was in it.
		local pack = Instance.new("ProximityPrompt")
		pack.Name = "PackPrompt"
		pack.ActionText = "Pack up"
		pack.ObjectText = item.name
		pack.KeyboardKeyCode = Enum.KeyCode.P
		pack.GamepadKeyCode = Enum.KeyCode.ButtonB
		pack.HoldDuration = 0.8
		pack.MaxActivationDistance = 10
		pack.RequiresLineOfSight = false
		pack.Parent = core
		pack.Triggered:Connect(function(player)
			if model:GetAttribute("OwnerId") ~= player.UserId then
				Remotes.Notify:FireClient(player, "Only its owner can pack this cart up", "warn")
				return
			end
			if rig.seat.Occupant then
				Remotes.Notify:FireClient(player, "Get off the cart first", "warn")
				return
			end
			if not model.Parent then
				return
			end
			local box = Chests.takeAll(model)
			local at = core.Position + Vector3.new(0, 2, 0)
			for id, n in box do
				local got = Inventory.add(player, id, n)
				if got < n then
					require(script.Parent.Drops).spawn(id, n - got, at)
				end
			end
			Inventory.add(player, itemId, 1, true)
			model:SetAttribute("Despawn", true)
			model:Destroy()
			Remotes.Notify:FireClient(player, "Packed up your " .. item.name, "good")
		end)
	end
	model.Parent = workspace.Structures
	return model
end

-- Is anything in the way of a piece? See Structures.blockedBy (the build preview
-- runs the same check, so the ghost goes red for the same reasons).
local function blocked(cf: CFrame, size: Vector3, structuresOnly: boolean?, wallLike: boolean?, surface: boolean?): Instance?
	return Structures.blockedBy(cf, size, { structuresOnly = structuresOnly, wallLike = wallLike, inset = if surface then 1.5 else nil })
end

-- The ground under a base's footprint (5 x 5 samples): the highest dry ground, and
-- whether any of it is open sea. A base sits on the highest ground (never sunk into
-- a slope), or floats just above the sea when it's over water.
local function groundUnder(cf: CFrame, size: Vector3, from: number, params: RaycastParams): (number?, boolean)
	local best: number? = nil
	local water = false
	for i = 0, 4 do
		for k = 0, 4 do
			local p = cf:PointToWorldSpace(Vector3.new((i / 4 - 0.5) * size.X, 0, (k / 4 - 0.5) * size.Z))
			local hit = workspace:Raycast(Vector3.new(p.X, from, p.Z), Vector3.new(0, -(from - Config.SeaLevel + 140), 0), params)
			if hit and hit.Material == Enum.Material.Water then
				water = true
			elseif hit then
				best = if best then math.max(best, hit.Position.Y) else hit.Position.Y
			end
		end
	end
	return best, water
end
Building.groundUnder = groundUnder

-- Where a base plate's bottom goes: on the highest ground, or just above the sea,
-- plus the lift the player picked (0 = on the ground).
local function baseBottom(ground: number?, water: boolean, lift: number): number?
	local y = ground
	if water then
		y = math.max(y or -math.huge, Config.SeaLevel + 1.5)
	end
	if not y then
		return nil
	end
	return y + lift * Structures.BASE_LIFT_STEP
end
Building.baseBottom = baseBottom

-- What holds a new base up. On the ground (no lift): an earth or stone footing down
-- to the lowest ground under it, so it reads as a solid platform, not stilts. Raised
-- by the player, or over the sea: wooden stilts (pilings) down to the ground or the
-- sea floor, and steps up on the side facing the builder. A lit torch on each corner
-- either way. All of it is part of the base (no build slots) and never blocks a build.
local function dressBase(model: Model, params: RaycastParams, lift: number, facing: Vector3?)
	local core = model.PrimaryPart :: BasePart
	local half = core.Size / 2
	local stone = model:GetAttribute("StructureType") ~= "WoodBase"
	local floorParams = RaycastParams.new()
	floorParams.FilterType = params.FilterType
	floorParams.FilterDescendantsInstances = params.FilterDescendantsInstances
	floorParams.IgnoreWater = true
	local bottomY = core.Position.Y - half.Y
	local topY = core.Position.Y + half.Y
	local function floorAt(p: Vector3): (number, boolean)
		local wet = workspace:Raycast(p, Vector3.new(0, -160, 0), params)
		local dry = workspace:Raycast(p, Vector3.new(0, -160, 0), floorParams)
		local y = if dry then dry.Position.Y else p.Y - 120
		return y, wet ~= nil and wet.Material == Enum.Material.Water
	end
	-- Sample the ground under the plate.
	local lowest = bottomY
	local overWater = false
	local samples = {}
	for i = 0, 4 do
		for k = 0, 4 do
			local lx, lz = (i / 4 - 0.5) * (core.Size.X - 1.4), (k / 4 - 0.5) * (core.Size.Z - 1.4)
			local top = core.CFrame:PointToWorldSpace(Vector3.new(lx, -half.Y, lz))
			local y, wet = floorAt(top)
			overWater = overWater or wet
			lowest = math.min(lowest, y)
			table.insert(samples, { i = i, k = k, top = top, y = y })
		end
	end
	local stilts = lift > 0 or overWater
	if not stilts then
		local depth = math.min(bottomY - lowest + 2, 60)
		if depth > 2.3 then
			local footing = part(model, false, {
				Name = "Plinth",
				Size = Vector3.new(core.Size.X - 0.6, depth, core.Size.Z - 0.6),
				CFrame = core.CFrame * CFrame.new(0, -half.Y - depth / 2 + 0.05, 0),
				Color = if stone then STONE_DARK else Color3.fromRGB(104, 84, 60),
				Material = if stone then Enum.Material.Slate else Enum.Material.Ground,
			})
			footing.CanCollide = true
		end
	else
		for _, s in samples do
			if s.i == 0 or s.i == 4 or s.k == 0 or s.k == 4 or (s.i == 2 and s.k == 2) then
				local gap = s.top.Y - s.y
				if gap > 0.3 then
					local len = math.min(gap + 1, 140)
					local post = part(model, false, { Name = "Post", Size = Vector3.new(1.4, len, 1.4), CFrame = CFrame.new(s.top.X, s.top.Y - len / 2 + 0.5, s.top.Z), Color = WOOD_DARK, Material = Enum.Material.Wood })
					post.CanCollide = true
				end
			end
		end
		-- A brace under each edge so the stilts read as one frame.
		for i = 0, 3 do
			local side = core.CFrame * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, -half.Y - 0.6, half.Z - 0.7)
			part(model, false, { Name = "Brace", Size = Vector3.new(core.Size.X - 1, 0.8, 0.8), CFrame = side, Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
		-- Steps up the side facing whoever placed it, down to the ground or the sea.
		local rel = if facing then core.CFrame:PointToObjectSpace(facing) else Vector3.new(0, 0, 1)
		local dir = if math.abs(rel.X) > math.abs(rel.Z) then Vector3.new(math.sign(rel.X), 0, 0) else Vector3.new(0, 0, if rel.Z == 0 then 1 else math.sign(rel.Z))
		local edge = if dir.X ~= 0 then half.X else half.Z
		local footY, wet = floorAt(core.CFrame:PointToWorldSpace(dir * (edge + 4) + Vector3.new(0, 2, 0)))
		local landY = if wet then math.max(footY, Config.SeaLevel) else footY
		local rise = topY - landY
		local count = math.ceil(rise / 1.4)
		if count >= 1 and count <= 28 then
			local stepH = rise / count
			for n = 1, count do
				local stepTop = topY - n * stepH
				local h = stepTop - footY + 0.5
				local out = edge + 0.2 + (n - 0.5) * 2
				local c = core.CFrame:PointToWorldSpace(dir * out)
				local step = part(model, false, {
					Name = "Step",
					Size = Vector3.new(if dir.X ~= 0 then 2 else 8, h, if dir.X ~= 0 then 8 else 2),
					CFrame = CFrame.new(c.X, stepTop - h / 2, c.Z) * (core.CFrame - core.CFrame.Position),
					Color = if stone then STONE else WOOD,
					Material = if stone then Enum.Material.Slate else Enum.Material.WoodPlanks,
				})
				step.CanCollide = true
			end
		end
	end
	for _, c in { Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) } do
		local at = core.CFrame * CFrame.new(c.X * (half.X - 0.8), half.Y + 2.2, c.Y * (half.Z - 0.8))
		local stick = part(model, false, { Name = "CornerTorch", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.4, 0.5, 0.5), CFrame = at * CFrame.Angles(0, 0, math.pi / 2), Color = WOOD_DARK, Material = Enum.Material.Wood })
		stick.CanQuery = false
		local head = torchHead(model, at * CFrame.new(0, 2.2, 0), 0.95)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 170, 90), 30, 1.8, false
		light.Parent = head
	end
end

-- A base plate clears the ground it's laid on: trees, rocks and bushes under it go
-- (cave seals and the like are never touched), and so does loose decoration.
-- A raised base clears down to the ground under its stilts too (not deeper, so
-- caves under a base keep their ore).
local function clearGround(cf: CFrame, size: Vector3, lift: number?)
	local below = 2 + (lift or 0) * Structures.BASE_LIFT_STEP
	local box = Vector3.new(size.X + 2, 38 + below, size.Z + 2)
	local at = cf * CFrame.new(0, 38 - box.Y / 2, 0)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	local folders = {}
	for _, name in { "Nodes", "Decor" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(folders, f)
		end
	end
	overlap.FilterDescendantsInstances = folders
	local gone: { [Instance]: boolean } = {}
	for _, p in workspace:GetPartBoundsInBox(at, box, overlap) do
		local nodes = workspace:FindFirstChild("Nodes")
		local target: Instance = p
		if nodes and p:IsDescendantOf(nodes) then
			while target.Parent and target.Parent ~= nodes do
				target = target.Parent
			end
			local kind = tostring(target:GetAttribute("NodeType") or "")
			if string.find(kind, "Seal") or string.find(kind, "Gate") or target:GetAttribute("Boss") then
				continue
			end
		end
		if not gone[target] then
			gone[target] = true
			target:Destroy()
		end
	end
end

-- Defined with the base saving code below.
local baseOf: (userId: number) -> Model?
local rebuildOn: (player: Player, base: Model) -> ()
local countPieces: (player: Player, at: Vector3) -> (number, number, boolean)
local watchBase: (base: Model, owner: Player) -> ()

local function hasTotem(tribe: string): boolean
	for _, m in workspace.Structures:GetChildren() do
		if m:GetAttribute("TotemTribe") == tribe then
			return true
		end
	end
	return false
end

-- Is there a build top (a base, a surface, or a wall or gate for upper pieces) right
-- under `pos`, level with it? Then a piece may stand there, even over water or high
-- above the ground (the client snapped it onto that build).
local function supportedAt(pos: Vector3, size: Vector3, def): boolean
	local upper = def.tile or def.wall or def.gate
	for _, m in workspace.Structures:GetChildren() do
		local st = m:GetAttribute("StructureType")
		local core = m:IsA("Model") and m.PrimaryPart
		local sdef = st and Structures[st]
		if st and core and sdef and (Structures.isFloor(st) or sdef.tile or (upper and (sdef.wall or sdef.gate))) then
			local top = core.Position.Y + core.Size.Y / 2
			local bottom = core.Position.Y - core.Size.Y / 2
			local rel = core.CFrame:PointToObjectSpace(pos)
			local reach = if Structures.isFloor(st) then 1.5 elseif sdef.tile then 1 else size.X / 2 + 1
			local level = math.abs(top - pos.Y) < 0.8 or (def.tile and sdef.tile and math.abs(bottom - pos.Y) < 0.3)
			if level and math.abs(rel.X) <= core.Size.X / 2 + reach and math.abs(rel.Z) <= core.Size.Z / 2 + reach then
				return true
			end
		end
	end
	return false
end

function Building.onPlace(player: Player, itemId: unknown, position: unknown, rotation: unknown, tiles: unknown, lift: unknown)
	if type(itemId) ~= "string" or typeof(position) ~= "Vector3" or type(rotation) ~= "number" then
		return
	end
	local item = Items[itemId]
	if not item or item.kind ~= "placeable" then
		return
	end
	local def = Structures[item.structure]
	local builder = builders[item.structure]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not def or not builder or not root then
		return
	end
	local isBase = Structures.isBase(item.structure)
	local n = Structures.tilesFor(item.structure, tiles)
	local cost = Structures.costFor(item.structure, n)
	if Inventory.count(player, itemId) < cost then
		Remotes.Notify:FireClient(player, "You need " .. cost .. " " .. item.name .. " for that size", "warn")
		return
	end
	if isBase and baseOf(player.UserId) then
		Remotes.Notify:FireClient(player, "You already have a base. Build on it, or Retrieve it to move", "warn")
		return
	end
	-- Two separate limits: what stands on your base (saved with it), and loose
	-- pieces out in the world (camps, bridges, walls on the way somewhere).
	if not isBase then
		local onYourBase, loose, isOnBase = countPieces(player, position :: Vector3)
		if isOnBase and onYourBase >= Config.MaxStructures then
			Remotes.Notify:FireClient(player, "Your base is full (" .. Config.MaxStructures .. " pieces)", "warn")
			return
		elseif not isOnBase and loose >= Config.MaxLooseStructures then
			Remotes.Notify:FireClient(player, "Too many pieces out in the world (" .. Config.MaxLooseStructures .. "). Break some, or build on your base", "warn")
			return
		end
	end
	local tribeName = player:GetAttribute("Tribe")
	if def.totem then
		if not tribeName or player:GetAttribute("TribeChief") ~= true then
			Remotes.Notify:FireClient(player, "Only a tribe chief can place a Tribe Totem", "warn")
			return
		end
		if hasTotem(tribeName) then
			Remotes.Notify:FireClient(player, "Your tribe already has a totem standing", "warn")
			return
		end
	end
	local size = Structures.sizeFor(item.structure, n)
	local pos = position :: Vector3
	if (pos - root.Position).Magnitude > Config.BuildRange + size.X / 2 then
		Remotes.Notify:FireClient(player, "Too far away", "warn")
		return
	end
	local spawnPoint = workspace:FindFirstChild("TideboundSpawn") :: BasePart?
	if spawnPoint and (pos - spawnPoint.Position).Magnitude < Config.SpawnNoBuildRadius then
		Remotes.Notify:FireClient(player, "Too close to the spawn", "warn")
		return
	end

	-- Bases go on the 2-stud world grid; everything else stays exactly where the
	-- preview snapped it (to a base's cells or beside another wall), so neighbours
	-- line up with no gap.
	local snapped = if isBase then Structures.snap(pos) else Vector3.new(math.round(pos.X * 20) / 20, pos.Y, math.round(pos.Z * 20) / 20)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = characterList()
	for _, name in { "Nodes", "Drops", "Animals", "LootSacks" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(exclude, f)
		end
	end
	params.FilterDescendantsInstances = exclude
	local rot = Structures.snapRotation(rotation :: number)
	local groundY: number
	local onBuild = false
	local liftN = 0
	if isBase then
		-- Bases go on land or on the sea, at the height the player picked.
		liftN = math.clamp(math.floor(tonumber(lift) or 0), 0, Structures.BASE_LIFT_MAX)
		local flat = CFrame.new(snapped.X, 0, snapped.Z) * CFrame.Angles(0, math.rad(rot), 0)
		local ground, water = groundUnder(flat, size, pos.Y + 40, params)
		local bottom = baseBottom(ground, water, liftN)
		if not bottom then
			Remotes.Notify:FireClient(player, "Can't build there", "warn")
			return
		end
		groundY = bottom
	else
		local hit = workspace:Raycast(Vector3.new(snapped.X, pos.Y + 4, snapped.Z), Vector3.new(0, -40, 0), params)
		-- On a build (a wall on a base's rim, a surface on top of walls, anything on a
		-- base over the sea): trust the preview's height if a build's top is there.
		if supportedAt(snapped, size, def) then
			groundY = pos.Y
			onBuild = true
		elseif hit and hit.Material ~= Enum.Material.Water then
			groundY = hit.Position.Y
			onBuild = hit.Instance:IsDescendantOf(workspace.Structures)
		else
			Remotes.Notify:FireClient(player, "Can't build there", "warn")
			return
		end
	end
	local cf = CFrame.new(snapped.X, groundY + size.Y / 2, snapped.Z) * CFrame.Angles(0, math.rad(rot), 0)
	-- Surfaces and pieces on a build only clash with other builds; a piece on bare
	-- ground also can't go through a tree trunk or a boulder.
	local thing = blocked(cf, size, isBase or onBuild or def.tile == true, def.wall == true or def.gate == true, def.tile == true)
	if thing then
		Remotes.Notify:FireClient(player, if isBase then "Too close to someone else's build" else Structures.blockedText(thing), "warn")
		return
	end

	if Inventory.gearLocked(player, itemId, cost) or not Inventory.take(player, itemId, cost) then
		return
	end
	if isBase then
		clearGround(cf, size, liftN)
	end
	local placed = construct(player.UserId, player, itemId, cf, n)
	if def.totem then
		placed:SetAttribute("TotemTribe", tribeName)
		placed:SetAttribute("PlacedAt", os.time())
	end
	Crafting.placed(player, itemId)
	if isBase then
		placed:SetAttribute("Lift", liftN)
		dressBase(placed, params, liftN, root.Position)
		watchBase(placed, player)
		rebuildOn(player, placed)
	end
	Quests.record(player, "build", nil, 1)
end

-- Bases ---------------------------------------------------------------------------
-- Each player has one base (a Wooden, Stone or Large Stone plot). Only what stands on
-- it is saved, relative to the base, so the whole thing can be put down anywhere:
-- when you join you craft a new base plate, and placing it rebuilds what was on your
-- old one (any plate type; pieces that don't fit on a smaller plate stay saved).
-- Pieces built away from your base are temporary. Leaving clears your pieces.
-- When a base is broken, everything on it goes down with it, but every piece that
-- was still standing stays in your save and comes back on your next base.

local pending: { [Player]: { itemId: string?, builds: { any } } } = {}

function baseOf(userId: number): Model?
	for _, m in workspace.Structures:GetChildren() do
		local st = m:GetAttribute("StructureType")
		if m:GetAttribute("OwnerId") == userId and st and Structures.isBase(st) and m:IsA("Model") and m.PrimaryPart and not m:GetAttribute("Despawn") then
			return m
		end
	end
	return nil
end
Building.baseOf = baseOf

-- The base's build frame: centre of its top face, turned with it.
local function baseFrame(base: Model): (CFrame, Vector3)
	local core = base.PrimaryPart :: BasePart
	local _, ry = core.CFrame:ToOrientation()
	local top = core.Position.Y + core.Size.Y / 2
	return CFrame.new(core.Position.X, top, core.Position.Z) * CFrame.Angles(0, ry, 0), core.Size
end

-- Where a piece was built (the cf construct() got), from its core.
local function buildCf(m: Model): CFrame
	local cf = (m.PrimaryPart :: BasePart).CFrame
	local st = m:GetAttribute("StructureType")
	if st and Structures[st] and Structures[st].chest and not Structures[st].cart then
		local size = Structures.sizeFor(st)
		cf = cf * CFrame.new(0, size.Y / 2 - size.Y * 0.34, 0)
	elseif st == "Campfire" then
		cf = cf * CFrame.new(0, Structures.sizeFor("Campfire").Y / 2 - 0.2, 0)
	elseif st and Structures.isBase(st) then
		cf = cf * CFrame.new(0, 0.15, 0)
	end
	return cf
end

local function onBase(frame: CFrame, size: Vector3, p: Vector3): boolean
	local rel = frame:PointToObjectSpace(p)
	return math.abs(rel.X) <= size.X / 2 + 1.5 and math.abs(rel.Z) <= size.Z / 2 + 1.5 and rel.Y > -3 and rel.Y < 60
end

-- Everything a player has built standing on their base.
local function piecesOn(ownerId: number, base: Model, frame: CFrame, size: Vector3): { Model }
	local list = {}
	for _, m in workspace.Structures:GetChildren() do
		local st = m:GetAttribute("StructureType")
		if m ~= base and m:GetAttribute("OwnerId") == ownerId and m:GetAttribute("ItemId") and st and not Structures.isBase(st) and m:IsA("Model") and m.PrimaryPart and not m:GetAttribute("Despawn") then
			if onBase(frame, size, buildCf(m).Position) then
				table.insert(list, m)
			end
		end
	end
	return list
end

function countPieces(player: Player, at: Vector3): (number, number, boolean)
	local base = baseOf(player.UserId)
	local frame, size
	if base then
		frame, size = baseFrame(base)
	end
	local on, loose = 0, 0
	for _, m in workspace.Structures:GetChildren() do
		local st = m:GetAttribute("StructureType")
		if m ~= base and m:GetAttribute("OwnerId") == player.UserId and st and not Structures.isBase(st) and m:IsA("Model") and m.PrimaryPart then
			if frame and onBase(frame, size, m.PrimaryPart.Position) then
				on += 1
			else
				loose += 1
			end
		end
	end
	return on, loose, frame ~= nil and onBase(frame, size, at)
end

local function round1(n: number): number
	return math.round(n * 10) / 10
end

-- One saved piece, relative to its base's frame.
local function entryFor(m: Model, frame: CFrame): any
	local st = m:GetAttribute("StructureType")
	local def = Structures[st]
	local rel = frame:ToObjectSpace(buildCf(m))
	local _, ry = rel:ToOrientation()
	local tiles = m:GetAttribute("Tiles")
	return {
		i = m:GetAttribute("ItemId"),
		x = round1(rel.X),
		y = round1(rel.Y),
		z = round1(rel.Z),
		r = Structures.snapRotation(math.deg(ry)),
		t = if def and def.tile and type(tiles) == "number" and tiles ~= 1 then tiles else nil,
		hp = math.floor(m:GetAttribute("HP") or 0),
		l = if m:GetAttribute("Locked") then true else nil,
		a = if def and def.totem then math.max(0, os.time() - (m:GetAttribute("PlacedAt") or os.time())) else nil,
		c = if def and def.chest then Chests.export(m) elseif def and def.planter then Farming.export(m) else nil,
	}
end

-- Keep these pieces in the player's save until they place a base again (added in
-- front of anything already waiting, up to the base limit).
local function stash(player: Player, itemId: string?, entries: { any })
	local old = pending[player]
	local list = table.clone(entries)
	for _, e in if old then old.builds else {} do
		if #list >= Config.MaxStructures then
			break
		end
		table.insert(list, e)
	end
	if #list > 0 then
		pending[player] = { itemId = itemId or (old and old.itemId), builds = list }
	end
end

-- Removes a build without spilling it (its contents are saved or handed back).
local function despawn(m: Instance)
	m:SetAttribute("Despawn", true)
	m:Destroy()
end

-- A base going down takes everything on it: broken by raiders (its pieces are saved,
-- they come back on your next base). A base packed up (Retrieve) or removed when its
-- owner leaves is marked Despawn and handled where that happens.
function watchBase(base: Model, owner: Player)
	local ownerId = owner.UserId
	local frame, size = baseFrame(base)
	base.Destroying:Connect(function()
		if base:GetAttribute("Despawn") then
			return
		end
		local models = piecesOn(ownerId, base, frame, size)
		local player = Players:GetPlayerByUserId(ownerId)
		if player then
			local entries = {}
			for _, m in models do
				table.insert(entries, entryFor(m, frame))
			end
			stash(player, base:GetAttribute("ItemId"), entries)
		end
		for _, m in models do
			despawn(m)
		end
		if player then
			Remotes.Notify:FireClient(player, "Your base was broken. " .. (if #models > 0 then "The " .. #models .. " pieces still standing on it are saved: place a base to bring them back" else "Craft a new one to rebuild"), "warn")
		end
	end)
end

-- Called when a base goes down: if it's the one you saved, everything on it comes back.
function rebuildOn(player: Player, base: Model)
	local saved = pending[player]
	if not saved then
		return
	end
	pending[player] = nil
	local frame, plate = baseFrame(base)
	local count, skipped = 0, 0
	local leftover = {}
	for _, e in saved.builds do
		local id = type(e) == "table" and e.i
		if type(id) == "string" and Items.LEGACY[id] then
			id = Items.LEGACY[id]
			e.i = id
		end
		local item = type(id) == "string" and Items[id]
		if item and item.kind == "placeable" and Structures[item.structure] and not Structures.isBase(item.structure) and type(e.x) == "number" then
			local def = Structures[item.structure]
			local tribe = player:GetAttribute("Tribe")
			local tiles = Structures.tilesFor(item.structure, tonumber(e.t) or 1)
			local size = Structures.sizeFor(item.structure, tiles)
			local cf = frame * CFrame.new(e.x, e.y, e.z) * CFrame.Angles(0, math.rad(tonumber(e.r) or 0), 0)
			if not onBase(frame, plate, cf.Position) or (def.totem and (not tribe or player:GetAttribute("TribeChief") ~= true or hasTotem(tribe))) then
				table.insert(leftover, e) -- cannot restore yet; kept for next time
			elseif count < Config.MaxStructures and not blocked(cf, size, true, def.wall == true or def.gate == true, def.tile == true) then
				local m = construct(player.UserId, player, id, cf, tiles, if (tonumber(e.hp) or 0) > 0 then e.hp else nil, e.c)
				if def.totem then
					m:SetAttribute("PlacedAt", os.time() - math.max(0, tonumber(e.a) or 0))
				end
				if e.l == true and m:GetAttribute("Lockable") then
					m:SetAttribute("Locked", true)
				end
				count += 1
			else
				skipped += 1
			end
		end
	end
	if #leftover > 0 then
		-- Remember what didn't fit, so a bigger plate later still brings it back.
		pending[player] = { itemId = saved.itemId, builds = leftover }
	end
	Remotes.Notify:FireClient(player, "Your base is back" .. (if count > 0 then " with " .. count .. " pieces" else "") .. (if #leftover > 0 then " (" .. #leftover .. " could not be restored yet)" elseif skipped > 0 then " (" .. skipped .. " were blocked)" else ""), "good")
end

-- What to save: your base and everything on it. nil when you have no base.
function Building.export(player: Player): any
	local base = baseOf(player.UserId)
	if not base then
		local p = pending[player]
		return if p then { i = p.itemId, builds = p.builds } else nil
	end
	local frame, size = baseFrame(base)
	local list = {}
	for _, m in piecesOn(player.UserId, base, frame, size) do
		table.insert(list, entryFor(m, frame))
		if #list >= Config.MaxStructures then
			break
		end
	end
	local waiting = pending[player]
	for _, e in if waiting then waiting.builds else {} do
		if #list >= Config.MaxStructures then
			break
		end
		table.insert(list, e)
	end
	return { i = base:GetAttribute("ItemId"), hp = math.floor(base:GetAttribute("HP") or 0), builds = list }
end

-- On join: remember what stood on your base. Craft and place a base plate to get it back.
function Building.load(player: Player, saved: any)
	if type(saved) ~= "table" or type(saved.builds) ~= "table" or #saved.builds == 0 then
		return
	end
	local item = type(saved.i) == "string" and Items[saved.i]
	pending[player] = { itemId = saved.i, builds = saved.builds }
	task.delay(6, function() -- once their screen is up
		if player.Parent and pending[player] then
			Remotes.Notify:FireClient(player, "Craft and place a base to bring back your " .. #saved.builds .. " saved pieces" .. (if item then " (you had a " .. item.name .. ")" else ""), "good")
		end
	end)
end

function Building.pendingBase(player: Player): string?
	local p = pending[player]
	return p and p.itemId
end

-- Base options (the base's information page in the bag, client/Interact.lua) ------
-- Retrieve: pack the base back into your bag; everything on it is saved and comes
-- back when you place it again (anywhere). Reset: clear everything built on your
-- base for good (chest contents come back to you), keeping the plate.
-- None of them work in a fight or right after your builds were hit, so they can't be
-- used to dodge a raid.
local RAID_LOCK = 90 -- seconds after any of your builds was hit

local function recentlyHit(models: { Instance }): boolean
	for _, m in models do
		local at = m:GetAttribute("HitAt")
		if type(at) == "number" and os.clock() - at < RAID_LOCK then
			return true
		end
	end
	return false
end

local function giveOrDrop(player: Player, itemId: string, n: number, at: Vector3)
	if not Items[itemId] or n <= 0 then
		return
	end
	local got = Inventory.add(player, itemId, n)
	if got < n then
		require(script.Parent.Drops).spawn(itemId, n - got, at)
	end
end

local function emptyInto(player: Player, m: Model)
	local def = Structures[m:GetAttribute("StructureType") or ""]
	if def and def.chest then
		local at = m:GetPivot().Position + Vector3.new(0, 2, 0)
		for id, n in Chests.takeAll(m) do
			giveOrDrop(player, id, n, at)
		end
	end
end

local channelling: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local RETRIEVE_WAIT = 5 -- seconds of standing still before a base packs up

local runBaseAction: (Player, unknown, boolean) -> ()
function runBaseAction(player: Player, action: unknown, channelled: boolean)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or type(action) ~= "string" then
		return
	end
	if Combat.inCombat(player) then
		Remotes.Notify:FireClient(player, "Not while you're in a fight", "warn")
		return
	end
	if action ~= "retrieve" and action ~= "reset" then
		return
	end
	local base = baseOf(player.UserId)
	if not base then
		Remotes.Notify:FireClient(player, "You don't have a base out", "warn")
		return
	end
	local frame, size = baseFrame(base)
	if (frame.Position - root.Position).Magnitude > size.X / 2 + 40 then
		Remotes.Notify:FireClient(player, "Go back to your base first", "warn")
		return
	end
	local models = piecesOn(player.UserId, base, frame, size)
	local all: { Instance } = table.clone(models) :: any
	table.insert(all, base)
	if recentlyHit(all) then
		Remotes.Notify:FireClient(player, "Your base was attacked in the last " .. RAID_LOCK .. " seconds. Try again soon", "warn")
		return
	end
	if action == "retrieve" and not channelled then
		-- Stand still for RETRIEVE_WAIT seconds (the client shows a countdown from the
		-- RetrieveUntil attribute). Moving, getting hurt or a fight cancels it.
		if channelling[player] then
			return
		end
		channelling[player] = true
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local start, health = root.Position, if humanoid then humanoid.Health else 0
		player:SetAttribute("RetrieveUntil", workspace:GetServerTimeNow() + RETRIEVE_WAIT)
		Remotes.Notify:FireClient(player, "Packing up your base: stand still for " .. RETRIEVE_WAIT .. " seconds", "good")
		task.spawn(function()
			local why: string? = nil
			local t0 = os.clock()
			while os.clock() - t0 < RETRIEVE_WAIT do
				task.wait(0.1)
				local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if not player.Parent or not r or not h or h.Health <= 0 then
					why = "Base packing cancelled"
				elseif (r.Position - start).Magnitude > 1.5 then
					why = "You moved: base packing cancelled"
				elseif h.Health < health - 0.01 then
					why = "You were hurt: base packing cancelled"
				elseif Combat.inCombat(player) then
					why = "You're in a fight: base packing cancelled"
				end
				if why then
					break
				end
				health = math.max(health, h.Health)
			end
			channelling[player] = nil
			if player.Parent then
				player:SetAttribute("RetrieveUntil", nil)
			end
			if why then
				if player.Parent then
					Remotes.Notify:FireClient(player, why, "warn")
				end
			else
				runBaseAction(player, "retrieve", true)
			end
		end)
	elseif action == "retrieve" then
		local entries = {}
		for _, m in models do
			table.insert(entries, entryFor(m, frame))
		end
		local baseItem = base:GetAttribute("ItemId")
		stash(player, baseItem, entries)
		for _, m in models do
			despawn(m)
		end
		despawn(base)
		if type(baseItem) == "string" and Items[baseItem] then
			Inventory.add(player, baseItem, 1, true)
		end
		Remotes.Notify:FireClient(player, "Packed up your base" .. (if #models > 0 then " and its " .. #models .. " pieces" else "") .. ". Place it anywhere to put it all back", "good")
	else
		for _, m in models do
			emptyInto(player, m)
			despawn(m)
		end
		pending[player] = nil
		Remotes.Notify:FireClient(player, "Base reset: " .. #models .. " pieces cleared", "good")
	end
end

function Building.onBaseAction(player: Player, action: unknown, _target: unknown)
	runBaseAction(player, action, false)
end

-- Leaving: your pieces go with you (they're saved on your base).
function Building.removePlayer(player: Player)
	local id = player.UserId
	task.delay(1, function() -- after Save.leave has taken its snapshot
		pending[player] = nil
		if game:GetService("Players"):GetPlayerByUserId(id) then
			return -- came straight back
		end
		for _, m in workspace.Structures:GetChildren() do
			if m:GetAttribute("OwnerId") == id then
				despawn(m)
			end
		end
	end)
end
Players.PlayerRemoving:Connect(Building.removePlayer)

-- Tribe totems pay out: every Config.TotemPayEvery seconds each online member of the
-- tribe gets Shells, 1 at first plus 1 for every Config.TotemStep seconds the totem
-- has stood, up to Config.TotemCap. Breaking the totem resets it (a new one starts
-- from 1 again). The totem shows its tribe and current pay on hover (DisplayName),
-- and carries TotemPay (Shells per payout) and NextPay (os.time of the next one).
function Building.totemPay(m: Model): number
	local age = os.time() - (m:GetAttribute("PlacedAt") or os.time())
	return math.min(Config.TotemCap, 1 + math.floor(math.max(0, age) / Config.TotemStep))
end

task.spawn(function()
	local Progression = require(script.Parent.Progression)
	while true do
		task.wait(5)
		local structures = workspace:FindFirstChild("Structures")
		local now = os.time()
		for _, m in if structures then structures:GetChildren() else {} do
			local tribe = m:GetAttribute("TotemTribe")
			if m:GetAttribute("StructureType") == "TribeTotem" then
				if not tribe then
					m:SetAttribute("DisplayName", "Tribe Totem (no tribe)")
				elseif (m:GetAttribute("HP") or 0) > 0 then
					local pay = Building.totemPay(m)
					local nextPay = m:GetAttribute("NextPay")
					if type(nextPay) ~= "number" then
						nextPay = now + Config.TotemPayEvery
					elseif now >= nextPay then
						nextPay = now + Config.TotemPayEvery
						for _, p in Players:GetPlayers() do
							if p:GetAttribute("Tribe") == tribe then
								Progression.addShells(p, pay)
								Remotes.Notify:FireClient(p, "+" .. pay .. " Shells from your tribe totem", "good")
							end
						end
					end
					m:SetAttribute("NextPay", nextPay)
					m:SetAttribute("TotemPay", pay)
					m:SetAttribute("DisplayName", tribe .. " Totem (+" .. pay .. (if pay >= Config.TotemCap then " Shells, max)" else " Shells)"))
				end
			end
		end
	end
end)

return Building
