-- Sizes and health of buildable structures (used by the build preview and the server).
local Config = require(script.Parent.Config)

local Structures = {
	Campfire = { size = Vector3.new(10, 2.6, 10), hp = 120 },
	-- Bases: the plot your home stands on. One per player; what's built on it saves.
	-- Every side is a whole number of 20-stud wall lengths (3, 4 and 5 walls), so
	-- walls snapped along the rim fill it exactly with no gap at the end.
	WoodBase = { size = Vector3.new(60, 1.6, 60), hp = 1500 },
	StoneBase = { size = Vector3.new(80, 1.8, 80), hp = 4000 },
	LargeStoneBase = { size = Vector3.new(100, 2, 100), hp = 7000 },
	WoodWall = { size = Vector3.new(20, 24, 1.6), hp = 300, tier = "wood", wall = true, plain = true },
	StoneWall = { size = Vector3.new(20, 24, 2.6), hp = 900, tier = "stone", wall = true, plain = true },
	-- Gates: a wall with a door in the middle that its owner (and their tribe, unless
	-- it's locked) can open and close.
	WoodGate = { size = Vector3.new(20, 24, 1.6), hp = 250, tier = "wood", gate = true, wallOf = "WoodWall", plain = true },
	StoneGate = { size = Vector3.new(20, 24, 2.6), hp = 760, tier = "stone", gate = true, wallOf = "StoneWall", plain = true },
	Chest = { size = Vector3.new(6, 4.2, 4.2), hp = 260 },
}

-- Round 7: lights, bed, trap, ladder, ore walls and chests, carts.
Structures.PlantBox = { size = Vector3.new(7, 1.8, 7), hp = 220, planter = true }
-- A tribe totem: only a tribe chief can place one (one per tribe). While it stands it
-- pays every online member Shells, more the longer it has stood (Building.lua).
Structures.TribeTotem = { size = Vector3.new(7, 24, 7), hp = 2500, totem = true } -- matches TotemModel.SIZE
Structures.Torch = { size = Vector3.new(1.6, 7, 1.6), hp = 40, small = true }
Structures.Lamp = { size = Vector3.new(2.4, 9, 2.4), hp = 90, small = true }
Structures.Bed = { size = Vector3.new(5.2, 2.4, 9.4), hp = 150 }
Structures.SpikeTrap = { size = Vector3.new(8, 1, 8), hp = 160, trap = true }
Structures.Ladder = { size = Vector3.new(3.6, 22, 1.1), hp = 120 }
Structures.Chest.chest = Config.ChestCapacity
do
	local Tiers = require(script.Parent.Tiers)
	for _, tier in Tiers.list do
		-- Trader-only tiers (Tidecaller) have no building pieces.
		if tier.rank >= 3 and not tier.mythic then
			local name = tier.name:gsub("%s", "")
			local wallHp = math.floor(900 * (1 + (tier.rank - 2) * 0.55))
			Structures[name .. "Wall"] = { size = Vector3.new(20, 24, 2.4), hp = wallHp, tier = tier.id, wall = true }
			Structures[name .. "Gate"] = { size = Vector3.new(20, 24, 2.4), hp = math.floor(wallHp * 0.85), tier = tier.id, gate = true, wallOf = name .. "Wall" }
			Structures[name .. "Chest"] = { size = Vector3.new(6, 4.2, 4.2), hp = 260 + tier.rank * 220, tier = tier.id, chest = Config.ChestCapacity + (tier.rank - 2) * 150 }
		end
	end
	-- Surfaces for every building tier (floors and roofs are one piece now): lay them
	-- on the ground, on a base, or on top of your walls for an upper floor or a roof.
	-- One cell is 20x20 (a wall length); a surface is 1 to 4 cells a side ([ and ]),
	-- 1x1 by default. The key stays "...Floor" so saved bases still load.
	for _, tier in Tiers.list do
		if not tier.mythic then
			local name = tier.name:gsub("%s", "")
			local k = 1 + (tier.rank - 1) * 0.5
			Structures[name .. "Floor"] = { size = Vector3.new(20, 1, 20), hp = math.floor(220 * k), tier = tier.id, tile = true }
		end
	end
	for i, t in { "wood", "stone", "silver", "gold" } do
		local tier = Tiers.get(t) :: any
		Structures[tier.name .. "Cart"] = { size = Vector3.new(8, 5, 5), hp = 200 + i * 150, tier = t, chest = 250 + i * 150, cart = true, speed = 20 + i * 4 }
	end
end

function Structures.snap(position: Vector3): Vector3
	local g = Config.GridSize
	return Vector3.new(math.round(position.X / g) * g, position.Y, math.round(position.Z / g) * g)
end

-- Bases come in fixed sizes (wooden, stone, large stone); no tiling.
Structures.MAX_TILES = 1
function Structures.isFloor(structure: string): boolean
	return structure == "WoodBase" or structure == "StoneBase" or structure == "LargeStoneBase"
end
Structures.isBase = Structures.isFloor

-- The build grid: one cell is one wall length. Bases, surfaces and wall snapping all
-- line up on it, so rooms close with no gaps.
Structures.CELL = 20
Structures.SURFACE_MIN, Structures.SURFACE_MAX, Structures.SURFACE_DEFAULT = 1, 4, 1

function Structures.isSurface(structure: string): boolean
	local def = Structures[structure]
	return type(def) == "table" and def.tile == true
end

-- Cells a side for a piece placed with `tiles` (surfaces only; everything else is 1).
function Structures.tilesFor(structure: string, tiles: number?): number
	if Structures.isSurface(structure) then
		return math.clamp(math.floor(tonumber(tiles) or Structures.SURFACE_DEFAULT), Structures.SURFACE_MIN, Structures.SURFACE_MAX)
	end
	return 1
end

function Structures.sizeFor(structure: string, tiles: number?): Vector3
	local size = Structures[structure].size
	local n = if Structures.isSurface(structure) then Structures.tilesFor(structure, tiles) else 1
	return Vector3.new(size.X * n, size.Y, size.Z * n)
end

-- How many of the item a piece of this size uses: a 1x1 or 2x2 surface takes one,
-- 3x3 takes 3, 4x4 takes 4.
function Structures.costFor(structure: string, tiles: number?): number
	if Structures.isSurface(structure) then
		local n = Structures.tilesFor(structure, tiles)
		return math.max(1, math.ceil(n * n / 4))
	end
	return 1
end

function Structures.hpFor(structure: string, tiles: number?): number
	local def = Structures[structure]
	if Structures.isSurface(structure) then
		local n = Structures.tilesFor(structure, tiles)
		return math.floor(def.hp * math.max(1, n * n / 4))
	end
	return def.hp
end

-- The size a piece is built at. Walls and gates are exactly one cell long and meet
-- their neighbours end to end (no overlap, no gap).
function Structures.buildSize(structure: string, tiles: number?): Vector3
	return Structures.sizeFor(structure, tiles)
end

-- Bases can be raised on stilts: 0 sits on the ground (on an earth footing), each
-- step lifts it BASE_LIFT_STEP studs.
Structures.BASE_LIFT_STEP = 4
Structures.BASE_LIFT_MAX = 5

-- What blocks a piece: other builds anywhere in its box (except base dressing), and
-- for pieces on bare ground, trees and rocks where they meet the ground. Returns the
-- blocking model (for the "... is in the way" message), or nil. Used by the build
-- preview and the server, so the ghost goes red for the same reasons the server
-- says no.
local DRESSING = { CornerTorch = true, CornerTorchHead = true, TorchCord = true, TorchCup = true, TorchCloth = true, TorchEmber = true, Post = true, Plinth = true, Step = true, Brace = true }
local function modelOf(p: Instance, folder: Instance): Instance
	local m = p
	while m.Parent and m.Parent ~= folder and m.Parent ~= workspace do
		m = m.Parent
	end
	return m
end
function Structures.blockedBy(cf: CFrame, size: Vector3, opts: { wallLike: boolean?, structuresOnly: boolean?, ignore: Instance?, inset: number? }?): Instance?
	local o = opts or {}
	local structures = workspace:FindFirstChild("Structures")
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	local box = size - Vector3.new(0.3, 0.3, 0.3)
	if o.inset then
		-- Surfaces: their edges may tuck over a wall's thickness.
		box = Vector3.new(math.max(1, box.X - o.inset * 2), box.Y, math.max(1, box.Z - o.inset * 2))
	end
	if o.wallLike then
		-- A wall's ends never count: a wall meeting it at a corner overlaps them by
		-- half its thickness.
		box = Vector3.new(math.max(1, size.X - size.Z * 2 - 0.3), box.Y, box.Z)
	end
	if structures then
		overlap.FilterDescendantsInstances = { structures }
		for _, p in workspace:GetPartBoundsInBox(cf, box, overlap) do
			if not DRESSING[p.Name] and not (o.ignore and p:IsDescendantOf(o.ignore)) then
				local m = modelOf(p, structures)
				local st = m:GetAttribute("StructureType")
				local core = m:IsA("Model") and m.PrimaryPart
				if o.wallLike and st and Structures.isSurface(st) and core then
					-- Floors added after walls can raise a replacement's feet into the
					-- roof. Allow the surface thickness at either end, not mid-wall.
					local bottom, top = cf.Position.Y - size.Y / 2, cf.Position.Y + size.Y / 2
					local joint = core.Size.Y + 0.3
					if core.Position.Y + core.Size.Y / 2 <= bottom + joint
						or core.Position.Y - core.Size.Y / 2 >= top - joint then
						continue
					end
				end
				return m
			end
		end
	end
	if o.structuresOnly then
		return nil
	end
	local nodes = workspace:FindFirstChild("Nodes")
	if not nodes then
		return nil
	end
	overlap.FilterDescendantsInstances = { nodes }
	local low = math.min(size.Y, 3)
	local foot = cf * CFrame.new(0, -size.Y / 2 + low / 2, 0)
	for _, p in workspace:GetPartBoundsInBox(foot, Vector3.new(size.X, low, size.Z) - Vector3.new(0.6, 0.3, 0.6), overlap) do
		if p.CanCollide then
			return modelOf(p, nodes)
		end
	end
	return nil
end

-- "A Stone Wall is in the way" from what blockedBy returned.
function Structures.blockedText(thing: Instance?): string
	if not thing then
		return "Something is in the way"
	end
	local name = thing:GetAttribute("DisplayName") or thing:GetAttribute("NodeType") or thing.Name
	name = tostring(name):gsub("(%l)(%u)", "%1 %2")
	return name .. " is in the way"
end

function Structures.snapRotation(degrees: number): number
	return (math.round(degrees / 90) % 4) * 90
end

return Structures
