-- Original role-specific wearables on ordinary Roblox R15 avatars. No custom
-- body meshes or catalog dependencies: hats, work gear and bags follow the rig.
--
-- The gear is the sculpted set 9 meshes (assets/models/blender/set9.py, imported as
-- gear9.obj into ReplicatedStorage.Models): each piece is modelled on the reference
-- blocky R15 rig, centred on the part it's worn on, and fitted to the NPC's own part
-- size like armour. Until those meshes are in the place, the old block pieces below
-- (legacyApply) stand in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Meshes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Meshes"))
local Outfits = {}
local rgb = Color3.fromRGB
local leather, brass, linen = rgb(104, 70, 44), rgb(201, 163, 75), rgb(225, 208, 163)
local PROFILES = {
	["Quest Master"] = { color = rgb(155, 67, 45), hat = "cap", bag = "satchel", scroll = true },
	["Supply Trader"] = { color = rgb(92, 124, 73), hat = "cap", bag = "pack", apron = true },
	["Dock Trader"] = { color = rgb(55, 104, 146), hat = "cap", bag = "satchel", rope = true },
	["Hill Trader"] = { color = rgb(139, 74, 48), hat = "miner", bag = "pack", hammer = true },
	["Pleb Trader"] = { color = rgb(125, 104, 73), hat = "straw", bag = "pack" },
	["Fisher"] = { color = rgb(57, 123, 135), hat = "straw", bag = "satchel", rope = true },
	["Farmer"] = { color = rgb(96, 130, 62), hat = "straw", bag = "basket", apron = true },
	["Hunter"] = { color = rgb(84, 102, 68), hat = "hood", bag = "quiver" },
	["Ore Trader"] = { color = rgb(109, 121, 130), hat = "miner", bag = "pack", hammer = true },
	["Star Merchant"] = { color = rgb(53, 77, 136), hat = "tall", bag = "satchel", gem = true },
	["Rich Trader"] = { color = rgb(107, 46, 73), hat = "tall", bag = "satchel", shoulders = true, gem = true },
	["Pearl Diver"] = { color = rgb(51, 138, 146), goggles = true, bag = "tank", rope = true },
	["Drowned Hermit"] = { color = rgb(59, 91, 81), hat = "hood", bag = "satchel", rope = true },
	["Vault Keeper"] = { color = rgb(67, 67, 93), hat = "helmet", shoulders = true, gem = true },
	["Reaper"] = { color = rgb(36, 31, 44), hat = "hood", shoulders = true, gem = true },
	["Blacksmith"] = { color = rgb(87, 59, 43), apron = true, hammer = true, goggles = true },
	["Fish"] = { color = rgb(47, 143, 161), goggles = true, bag = "tank", gem = true },
	["Curio Dealer"] = { color = rgb(109, 65, 142), hat = "tall", bag = "satchel", gem = true },
	-- Island guides (Travel.lua): boatmen, each in their islands' colours, with an oar.
	["Shore Guide"] = { color = rgb(58, 132, 168), hat = "straw", bag = "satchel", rope = true, oar = true },
	["Hill Guide"] = { color = rgb(86, 126, 62), hat = "cap", bag = "pack", oar = true },
	["Frost Guide"] = { color = rgb(150, 186, 214), hat = "hood", shoulders = true, rope = true, oar = true },
	["Ember Guide"] = { color = rgb(170, 64, 36), hat = "tall", goggles = true, gem = true, oar = true },
	["Marsh Guide"] = { color = rgb(96, 112, 58), hat = "hood", bag = "satchel", rope = true, oar = true },
}
Outfits.profiles = PROFILES
-- R15 reference part sizes the meshes were modelled for.
local REF = { Head = Vector3.new(1.2, 1.2, 1.2), UpperTorso = Vector3.new(2, 1.6, 1), LowerTorso = Vector3.new(2, 0.4, 1) }
local PIECE_PART = {
	gear_cap = "Head", gear_strawhat = "Head", gear_widehat = "Head", gear_hood = "Head", gear_goggles = "Head", gear_helmet = "Head",
}
-- Each role's pieces. A piece's table recolours its parts by role name (Main, Gem,
-- Lens, Pocket); anything not named keeps the colour it was modelled with.
local tan, navy, plum = rgb(196, 160, 104), rgb(48, 62, 112), rgb(112, 50, 140)
local GEAR: { [string]: { { any } } } = {
	["Quest Master"] = { { "gear_cap", { Main = tan } }, { "gear_scarf", { Main = rgb(168, 42, 36) } }, { "gear_satchel" }, { "gear_scroll" }, { "gear_belt" } },
	["Supply Trader"] = { { "gear_cap", { Main = rgb(96, 128, 76) } }, { "gear_pack" }, { "gear_belt" } },
	["Dock Trader"] = { { "gear_cap", { Main = rgb(56, 92, 134) } }, { "gear_scarf", { Main = rgb(222, 214, 196) } }, { "gear_satchel" }, { "gear_rope" } },
	["Hill Trader"] = { { "gear_helmet", { Main = rgb(150, 84, 52) } }, { "gear_pack" }, { "gear_hammer" } },
	["Pleb Trader"] = { { "gear_strawhat" }, { "gear_pack" }, { "gear_belt" } },
	["Fisher"] = { { "gear_strawhat" }, { "gear_satchel" }, { "gear_rope" } },
	["Farmer"] = { { "gear_strawhat" }, { "gear_apron_bib", { Main = rgb(214, 186, 130), Pocket = rgb(96, 146, 70) } }, { "gear_basket" } },
	["Hunter"] = { { "gear_hood", { Main = rgb(78, 96, 62) } }, { "gear_quiver" }, { "gear_belt" } },
	["Ore Trader"] = { { "gear_helmet", { Main = rgb(112, 122, 132) } }, { "gear_pack" }, { "gear_hammer" } },
	["Star Merchant"] = { { "gear_widehat", { Main = navy } }, { "gear_cape", { Main = navy, Gem = rgb(246, 214, 96) } }, { "gear_satchel" } },
	["Rich Trader"] = { { "gear_widehat", { Main = rgb(112, 40, 70) } }, { "gear_cape", { Main = rgb(112, 40, 70), Gem = rgb(230, 70, 90) } }, { "gear_satchel" } },
	["Pearl Diver"] = { { "gear_goggles", { Lens = rgb(70, 190, 190) } }, { "gear_tank" , { Main = rgb(214, 172, 86) } }, { "gear_rope" } },
	["Drowned Hermit"] = { { "gear_hood", { Main = rgb(58, 92, 82) } }, { "gear_mantle", { Main = rgb(58, 92, 82), Gem = rgb(90, 210, 200) } }, { "gear_rope" } },
	["Vault Keeper"] = { { "gear_helmet", { Main = rgb(84, 84, 108) } }, { "gear_mantle", { Main = rgb(66, 66, 92), Gem = rgb(90, 210, 200) } } },
	["Reaper"] = { { "gear_hood", { Main = rgb(52, 48, 54) } }, { "gear_mantle", { Main = rgb(52, 48, 54), Gem = rgb(160, 90, 220) } } },
	["Blacksmith"] = { { "gear_goggles", { Lens = rgb(60, 40, 30) } }, { "gear_apron_leather" }, { "gear_hammer" } },
	["Fish"] = { { "gear_goggles", { Lens = rgb(70, 190, 190) } }, { "gear_tank", { Main = rgb(70, 150, 160) } } },
	["Curio Dealer"] = { { "gear_widehat", { Main = plum } }, { "gear_cape", { Main = plum, Gem = rgb(80, 210, 200) } }, { "gear_satchel" } },
	["Shore Guide"] = { { "gear_strawhat" }, { "gear_scarf", { Main = rgb(58, 150, 176) } }, { "gear_satchel" }, { "gear_rope" } },
	["Hill Guide"] = { { "gear_cap", { Main = rgb(86, 126, 62) } }, { "gear_scarf", { Main = rgb(150, 112, 64) } }, { "gear_pack" }, { "gear_belt" } },
	["Frost Guide"] = { { "gear_hood", { Main = rgb(196, 214, 230) } }, { "gear_mantle", { Main = rgb(150, 186, 214), Gem = rgb(170, 230, 255) } }, { "gear_rope" } },
	["Ember Guide"] = { { "gear_goggles", { Lens = rgb(240, 150, 50) } }, { "gear_cape", { Main = rgb(150, 50, 30), Gem = rgb(255, 140, 50) } }, { "gear_belt" } },
	["Marsh Guide"] = { { "gear_hood", { Main = rgb(96, 112, 58) } }, { "gear_apron_leather" }, { "gear_satchel" }, { "gear_rope" } },
}
Outfits.gear = GEAR

-- The sculpted gear, if its meshes are in the place. Returns false to fall back.
local function meshApply(model: Model, role: string): boolean
	local list = GEAR[role]
	if not list or not Meshes.has(list[1][1]) then return false end
	local outfit = Instance.new("Model")
	outfit.Name = "RoleOutfit"
	for _, entry in list do
		local name, colours = entry[1], entry[2]
		local partName = PIECE_PART[name] or "UpperTorso"
		local body = model:FindFirstChild(partName)
		local bounds = Meshes.size(name)
		if not body or not body:IsA("BasePart") or not bounds then continue end
		local piece = Meshes.build(name, { centre = true, fit = bounds * (body.Size / REF[partName]), collide = false })
		if not piece then continue end
		-- The OBJ import turns the set around (its front lands on the back), so
		-- turn each piece to face the way the NPC does.
		piece:PivotTo(body.CFrame * CFrame.Angles(0, math.pi, 0))
		for _, p in piece:GetDescendants() do
			if p:IsA("BasePart") then
				local tint = colours and colours[p.Name]
				if tint then p.Color = tint end
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = body, p, p
			end
		end
		piece.Parent = outfit
	end
	outfit.Parent = model
	return true
end

-- A guide's oar, slung across the back: a long shaft and a flat blade, welded on.
local function addOar(model: Model)
	local torso = model:FindFirstChild("UpperTorso") :: BasePart?
	if not torso then return end
	local oar = Instance.new("Model")
	oar.Name = "GuideOar"
	local back = torso.Size.Z / 2 + 0.22
	local tilt = CFrame.new(0, 0.1, back) * CFrame.Angles(0, 0, math.rad(32))
	for _, spec in {
		{ "Shaft", Vector3.new(0.18, 5.2, 0.18), CFrame.new(0, 0, 0), rgb(122, 86, 52), Enum.PartType.Cylinder },
		{ "Blade", Vector3.new(0.62, 1.5, 0.12), CFrame.new(0, -2.75, 0), rgb(150, 108, 64) },
		{ "Grip", Vector3.new(0.3, 0.42, 0.3), CFrame.new(0, 2.6, 0), rgb(84, 58, 36) },
		{ "Band", Vector3.new(0.26, 0.18, 0.26), CFrame.new(0, -1.9, 0), brass },
	} do
		local p = Instance.new("Part")
		p.Name = spec[1]
		p.Size = if spec[5] then Vector3.new(spec[2].Y, spec[2].X, spec[2].Z) else spec[2]
		p.Shape = spec[5] or Enum.PartType.Block
		p.CFrame = torso.CFrame * tilt * spec[3] * (if spec[5] then CFrame.Angles(0, 0, math.pi / 2) else CFrame.new())
		p.Color = spec[4]
		p.Material = if spec[1] == "Band" then Enum.Material.Metal else Enum.Material.Wood
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = torso, p, p
		p.Parent = oar
	end
	oar.Parent = model
end

function Outfits.apply(model: Model, role: string)
	if model:FindFirstChild("RoleOutfit") then return end
	if PROFILES[role] and PROFILES[role].oar then addOar(model) end
	if meshApply(model, role) then return end
	local profile = PROFILES[role]
	local torso, head = model:FindFirstChild("UpperTorso"), model:FindFirstChild("Head")
	if not profile or not torso or not head then return end
	-- A plain Model, not an Accessory: a Humanoid takes over any Accessory parented
	-- to it and tries to hang it off an attachment, and these pieces have none (they
	-- are welded straight to the body), so as Accessories the gear never showed.
	local accessory = Instance.new("Model")
	accessory.Name = "RoleOutfit"
	local function piece(name, body, size, offset, color, material, shape)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, body.CFrame * offset, color
		p.Material = material or Enum.Material.Fabric
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = accessory
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = body, p, p
		return p
	end
	local width, depth = torso.Size.X, torso.Size.Z
	local front = -depth / 2 - 0.08
	piece("Belt", torso, Vector3.new(width + 0.08, 0.18, depth + 0.1), CFrame.new(0, -torso.Size.Y / 2 + 0.12, 0), leather)
	piece("Buckle", torso, Vector3.new(0.25, 0.22, 0.09), CFrame.new(0, -torso.Size.Y / 2 + 0.12, front - 0.04), brass, Enum.Material.Metal)
	piece("Collar", torso, Vector3.new(width + 0.14, 0.22, depth + 0.16), CFrame.new(0, torso.Size.Y / 2 - 0.06, 0), profile.color)
	if profile.hat then
		local y = head.Size.Y / 2
		if profile.hat == "hood" then
			piece("HoodTop", head, Vector3.new(head.Size.X + 0.28, 0.24, head.Size.Z + 0.35), CFrame.new(0, y + 0.08, 0.08), profile.color)
			for _, x in { -1, 1 } do piece("HoodSide", head, Vector3.new(0.2, head.Size.Y + 0.3, head.Size.Z + 0.3), CFrame.new(x * (head.Size.X / 2 + 0.06), 0, 0.1), profile.color) end
			piece("HoodBack", head, Vector3.new(head.Size.X + 0.2, head.Size.Y + 0.2, 0.2), CFrame.new(0, 0, head.Size.Z / 2 + 0.1), profile.color)
		else
			local wide = profile.hat == "straw" or profile.hat == "tall"
			local color = if profile.hat == "straw" then rgb(198, 166, 103) else profile.color
			local diameter = head.Size.X + (if wide then 1.15 else 0.3)
			piece("HatBrim", head, Vector3.new(0.12, diameter, diameter), CFrame.new(0, y + 0.08, 0) * CFrame.Angles(0, 0, math.pi / 2), color, nil, Enum.PartType.Cylinder)
			local height = if profile.hat == "tall" then 0.85 else 0.35
			piece("HatCrown", head, Vector3.new(height, head.Size.X + 0.12, head.Size.X + 0.12), CFrame.new(0, y + height / 2 + 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2), color, if profile.hat == "helmet" or profile.hat == "miner" then Enum.Material.Metal else nil, Enum.PartType.Cylinder)
			piece("HatBand", head, Vector3.new(0.12, head.Size.X + 0.16, head.Size.X + 0.16), CFrame.new(0, y + 0.21, 0) * CFrame.Angles(0, 0, math.pi / 2), leather, nil, Enum.PartType.Cylinder)
			if profile.hat == "miner" then piece("Headlamp", head, Vector3.new(0.32, 0.28, 0.18), CFrame.new(0, y + 0.3, -head.Size.Z / 2 - 0.2), rgb(244, 214, 139), Enum.Material.Neon) end
		end
	end
	if profile.goggles then
		for _, side in { -1, 1 } do
			piece("GoggleRim", head, Vector3.new(0.44, 0.36, 0.16), CFrame.new(side * 0.28, 0.12, -head.Size.Z / 2 - 0.06), brass, Enum.Material.Metal)
			piece("GoggleLens", head, Vector3.new(0.32, 0.24, 0.06), CFrame.new(side * 0.28, 0.12, -head.Size.Z / 2 - 0.17), rgb(75, 165, 180), Enum.Material.Glass)
		end
	end
	if profile.apron then
		piece("WorkApron", torso, Vector3.new(width * 0.74, torso.Size.Y + 0.35, 0.12), CFrame.new(0, -0.17, front - 0.06), if role == "Farmer" then linen else leather)
		piece("ApronPocket", torso, Vector3.new(width * 0.48, 0.3, 0.08), CFrame.new(0, -0.3, front - 0.16), profile.color)
	end
	if profile.bag then
		local satchel = profile.bag == "satchel"
		local x, z = if satchel then width / 2 + 0.1 else 0, if satchel then 0.1 else depth / 2 + 0.45
		local narrow = profile.bag == "quiver" or profile.bag == "tank"
		piece("TravelBag", torso, Vector3.new(if narrow then 0.62 elseif satchel then 0.65 else 1.3, if satchel then 0.75 else 1.5, if satchel then 0.8 else 0.7), CFrame.new(x, if satchel then -0.55 else 0, z), if profile.bag == "tank" then brass elseif profile.bag == "basket" then linen else leather, if profile.bag == "tank" then Enum.Material.Metal else nil)
		for _, side in { -1, 1 } do piece("BagStrap", torso, Vector3.new(0.12, torso.Size.Y, 0.08), CFrame.new(side * width * 0.32, 0, front), leather) end
		if profile.bag == "pack" then piece("Bedroll", torso, Vector3.new(1.5, 0.4, 0.4), CFrame.new(0, 0.95, z), linen, nil, Enum.PartType.Cylinder) end
		if profile.bag == "quiver" then
			for i = -1, 1 do piece("ArrowShaft", torso, Vector3.new(0.06, 1.2, 0.06), CFrame.new(i * 0.15, 0.85, z), linen, Enum.Material.Wood) end
		end
	end
	if profile.scroll then piece("MapRoll", torso, Vector3.new(0.75, 0.22, 0.22), CFrame.new(width / 2 + 0.1, -0.12, -0.2) * CFrame.Angles(0, 0, 0.3), linen, nil, Enum.PartType.Cylinder) end
	if profile.hammer then
		piece("HammerHandle", torso, Vector3.new(0.12, 0.9, 0.12), CFrame.new(width / 2 + 0.12, -0.5, 0), leather, Enum.Material.Wood)
		piece("HammerHead", torso, Vector3.new(0.5, 0.23, 0.25), CFrame.new(width / 2 + 0.12, -0.05, 0), rgb(110, 117, 123), Enum.Material.Metal)
	end
	if profile.shoulders then
		for _, side in { -1, 1 } do piece("ShoulderGuard", torso, Vector3.new(0.54, 0.25, depth + 0.25), CFrame.new(side * width / 2, torso.Size.Y / 2, 0), if role == "Vault Keeper" then brass else profile.color, Enum.Material.Metal) end
	end
	if profile.gem then piece("Clasp", torso, Vector3.new(0.24, 0.3, 0.12), CFrame.new(0, torso.Size.Y / 2 - 0.28, front - 0.05) * CFrame.Angles(0, 0, math.pi / 4), if role == "Reaper" then rgb(157, 117, 211) else rgb(87, 194, 192), Enum.Material.Neon) end
	if profile.rope then
		for i = 1, 3 do piece("RopeLoop", torso, Vector3.new(0.46, 0.06, 0.5), CFrame.new(width / 2 + 0.12, -0.25 - i * 0.09, 0.05), linen) end
	end
	accessory.Parent = model
end
return Outfits
