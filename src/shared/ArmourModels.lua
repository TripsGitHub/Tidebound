-- Builds worn armour from the Blender meshes (assets/models/blender/set3.py).
--
-- Each slot is made of pieces, and each piece is worn on one body part. A piece's mesh
-- is centred on that part and modelled around the R15 reference size below, so scaling
-- it by part.Size / reference fits it to any R15 avatar (wide, tall or slim).
-- The same pieces, put on a reference rig, make the item's icon and dropped model.
local Meshes = require(script.Parent.Meshes)
local Tiers = require(script.Parent.Tiers)

local ArmourModels = {}

-- R15 reference part sizes (the size each mesh was modelled for).
local REF: { [string]: Vector3 } = {
	Head = Vector3.new(1.2, 1.2, 1.2),
	UpperTorso = Vector3.new(2, 1.6, 1),
	LowerTorso = Vector3.new(2, 0.4, 1),
	UpperArm = Vector3.new(1, 1.169, 1),
	UpperLeg = Vector3.new(1, 1.217, 1),
	LowerLeg = Vector3.new(1, 1.193, 1),
}

type Piece = { piece: string, part: string, ref: string, turn: boolean? }

-- turn: the piece is modelled for the right side, so the left one is turned around.
local SLOTS: { [string]: { Piece } } = {
	head = { { piece = "helmet", part = "Head", ref = "Head" } },
	body = {
		{ piece = "chest", part = "UpperTorso", ref = "UpperTorso" },
		{ piece = "pauldron", part = "RightUpperArm", ref = "UpperArm" },
		{ piece = "pauldron", part = "LeftUpperArm", ref = "UpperArm", turn = true },
	},
	legs = {
		{ piece = "hip", part = "LowerTorso", ref = "LowerTorso" },
		{ piece = "thigh", part = "RightUpperLeg", ref = "UpperLeg" },
		{ piece = "thigh", part = "LeftUpperLeg", ref = "UpperLeg" },
	},
	feet = {
		{ piece = "boot", part = "RightLowerLeg", ref = "LowerLeg" },
		{ piece = "boot", part = "LeftLowerLeg", ref = "LowerLeg" },
	},
}

-- Where each part sits on a standing R15 rig, relative to the UpperTorso (for icons).
local RIG: { [string]: Vector3 } = {
	Head = Vector3.new(0, 1.4, 0),
	UpperTorso = Vector3.zero,
	LowerTorso = Vector3.new(0, -1, 0),
	RightUpperArm = Vector3.new(1.5, 0.2, 0),
	LeftUpperArm = Vector3.new(-1.5, 0.2, 0),
	RightUpperLeg = Vector3.new(0.5, -1.55, 0),
	LeftUpperLeg = Vector3.new(-0.5, -1.55, 0),
	RightLowerLeg = Vector3.new(0.5, -2.35, 0),
	LeftLowerLeg = Vector3.new(-0.5, -2.35, 0),
}

local SLOT_KEY = { helmet = "head", body = "body", legs = "legs", boots = "feet" }

-- "gold_body" -> gold tier, "body" slot. Nil if it isn't tiered armour.
local function parse(itemId: string): (Tiers.Tier?, string?)
	itemId = string.gsub(itemId, "^lucky_", "silver_")
	local tier, rest = Tiers.split(itemId)
	local slot = rest and SLOT_KEY[rest]
	if tier and slot then
		return tier, slot
	end
	return nil, nil
end

-- A tier with its own meshes (meshStyle, e.g. Aqua) uses them once they're in the
-- place; until then it borrows its style's.
local function meshStyle(tier: Tiers.Tier): string
	local own = (tier :: any).meshStyle
	if own and Meshes.has("armour_" .. own .. "_chest") then
		return own
	end
	return tier.style
end

-- Whether this item has armour meshes in the place.
function ArmourModels.has(itemId: string): boolean
	local tier, slot = parse(itemId)
	if not tier or not slot then
		return false
	end
	return Meshes.has("armour_" .. meshStyle(tier) .. "_" .. SLOTS[slot][1].piece)
end

-- Imported fronts point +Z. A pauldron is lateral, keep its side-specific turn.
local function facing(spec: Piece): CFrame
	return if spec.piece == "pauldron" and not spec.turn then CFrame.identity else CFrame.Angles(0, math.pi, 0)
end

-- Visible envelopes on the block R15 rig. Imported Bounds include empty margins
-- for authoring, so normalize the visible group once, preserving relative details.
local V = Vector3.new
local fits = {
	helmet = { V(1.65,1.48,1.66), V(0,0.18,0) },
	chest = { V(2.34,1.84,1.66), V(0,0,0.09) },
	pauldron = { V(1.39,1.01,1.40), V(0.08,0.40,0) },
	hip = { V(2.25,0.73,1.47), V(0,-0.19,0) },
	thigh = { V(1.15,1.12,1.27), V(0,-0.01,0.035) },
	boot = { V(1.23,1.48,1.47), V(0,-0.18,0.085) },
}

local function fitGroup(model: Model, spec: Piece, partSize: Vector3, tier: Tiers.Tier)
	local center, extent = model:GetBoundingBox()
	local fit = fits[spec.piece]
	local ratio = partSize / REF[spec.ref]
	local scale = fit[1] * ratio / extent
	local offset = fit[2]
	-- Open-backed greaves must stay in front of the knee.
	if spec.piece == "thigh" and extent.Z < partSize.Z*1.2 then
		scale = V(scale.X,scale.Y,1)
		offset = V(0,-0.01,0.16)
	end
	local primary = model.PrimaryPart :: BasePart
	for _, child in model:GetChildren() do
		local p = child :: BasePart
		p.Size *= scale
		p.CFrame = CFrame.new((p.Position-center.Position)*scale + offset*ratio) * p.CFrame.Rotation
	end
	primary.PivotOffset = primary.CFrame:Inverse()
	-- The curved shells leave the square R15 corners exposed. Fit a closed
	-- underlayer to each moving segment, without hiding the face or hands.
	local function layer(label, size, offsetAt, color, material)
		local p = Instance.new("Part")
		p.Name = label
		p.Size = size * ratio
		p.CFrame = CFrame.new(offsetAt * ratio)
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.Parent = model
	end
	local cloth = tier.strap:Lerp(tier.plate,0.32)
	local plate = tier.plate:Lerp(tier.strap,0.15)
	local finish = if tier.style == "wood" then Enum.Material.Wood else Enum.Material.Metal
	if spec.piece == "chest" then
		layer("Cuirass",V(2.085,1.64,1.10),Vector3.zero,plate,finish)
		for _, y in {-0.70,0.70} do
			layer("Binding",V(2.115,0.085,1.13),V(0,y,0),tier.trim,finish)
		end
	elseif spec.piece == "pauldron" then
		layer("Sleeve",V(1.045,1.18,1.045),Vector3.zero,cloth,Enum.Material.Fabric)
		layer("ShoulderCap",V(1.095,0.49,1.1),V(0,0.36,0),plate,finish)
		layer("Cuff",V(1.09,0.105,1.09),V(0,-0.49,0),tier.trim,finish)
	elseif spec.piece == "helmet" then
		layer("Crown",V(1.29,0.27,1.29),V(0,0.49,0),plate,finish)
	elseif spec.piece == "thigh" or spec.piece == "hip" or spec.piece == "boot" then
		layer("Lining", REF[spec.ref]*V(1.035,1.005,1.035),Vector3.zero,cloth,Enum.Material.Fabric)
	end
end

local function buildPiece(tier: Tiers.Tier, spec: Piece, partSize: Vector3): Model?
	local name = "armour_" .. meshStyle(tier) .. "_" .. spec.piece
	local bounds = Meshes.size(name)
	if not bounds then
		return nil
	end
	local model = Meshes.build(name, { centre = true, fit = bounds * (partSize / REF[spec.ref]), collide = false })
	if model then
		Tiers.paint(model, tier)
		fitGroup(model, spec, partSize, tier)
		for _, p in model:GetChildren() do
			local part = p :: BasePart
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end
	return model
end

-- Builds the pieces of a worn item on a character. Returns one model per piece, each
-- already placed on its body part (not welded). Empty if the character isn't R15.
function ArmourModels.wear(itemId: string, character: Model): { { model: Model, part: BasePart } }
	local out = {}
	local tier, slot = parse(itemId)
	if not tier or not slot then
		return out
	end
	for _, spec in SLOTS[slot] do
		local part = character:FindFirstChild(spec.part)
		if part and part:IsA("BasePart") then
			local model = buildPiece(tier, spec, part.Size)
			if model then
				model:PivotTo(part.CFrame * facing(spec))
				table.insert(out, { model = model, part = part })
			end
		end
	end
	return out
end

-- The whole item on an invisible reference rig, as one model (for icons and drops).
-- Pivot is the centre of the pieces. Nil if the meshes aren't in the place.
function ArmourModels.build(itemId: string): Model?
	local tier, slot = parse(itemId)
	if not tier or not slot or not ArmourModels.has(itemId) then
		return nil
	end
	local result = Instance.new("Model")
	result.Name = itemId
	local primary: BasePart? = nil
	for _, spec in SLOTS[slot] do
		local model = buildPiece(tier, spec, REF[spec.ref])
		if model then
			model:PivotTo(CFrame.new(RIG[spec.part]) * facing(spec))
			for _, p in model:GetChildren() do
				p.Parent = result
				local part = p :: BasePart
				if not primary or part.Size.Magnitude > primary.Size.Magnitude then
					primary = part
				end
			end
			model:Destroy()
		end
	end
	if not primary then
		result:Destroy()
		return nil
	end
	result.PrimaryPart = primary
	local centre = result:GetBoundingBox()
	primary.PivotOffset = primary.CFrame:ToObjectSpace(CFrame.new(centre.Position))
	result:PivotTo(CFrame.new())
	return result
end

return ArmourModels
