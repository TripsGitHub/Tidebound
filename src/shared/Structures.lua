-- Sizes and health of buildable structures (used by the build preview and the server).
local Config = require(script.Parent.Config)

local Structures = {
	Campfire = { size = Vector3.new(10, 2.6, 10), hp = 120 },
	-- Bases: the plot your home stands on. One per player; what's built on it saves.
	WoodBase = { size = Vector3.new(56, 1.6, 56), hp = 1500 },
	StoneBase = { size = Vector3.new(68, 1.8, 68), hp = 4000 },
	LargeStoneBase = { size = Vector3.new(92, 2, 92), hp = 7000 },
	WoodWall = { size = Vector3.new(12, 24, 1.6), hp = 300, tier = "wood", wall = true, plain = true },
	StoneWall = { size = Vector3.new(12, 24, 2.6), hp = 900, tier = "stone", wall = true, plain = true },
	-- Gates: a wall with a door in the middle that its owner (and their tribe, unless
	-- it's locked) can open and close.
	WoodGate = { size = Vector3.new(12, 24, 1.6), hp = 250, tier = "wood", gate = true, wallOf = "WoodWall", plain = true },
	StoneGate = { size = Vector3.new(12, 24, 2.6), hp = 760, tier = "stone", gate = true, wallOf = "StoneWall", plain = true },
	Chest = { size = Vector3.new(6, 4.2, 4.2), hp = 260 },
}

-- Round 7: lights, bed, trap, ladder, ore walls and chests, carts.
Structures.PlantBox = { size = Vector3.new(7, 1.8, 7), hp = 220, planter = true }
-- A tribe totem: only a tribe chief can place one (one per tribe). While it stands it
-- pays every online member Shells, more the longer it has stood (Building.lua).
Structures.TribeTotem = { size = Vector3.new(4, 11, 4), hp = 2500, totem = true }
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
			Structures[name .. "Wall"] = { size = Vector3.new(12, 24, 2.4), hp = wallHp, tier = tier.id, wall = true }
			Structures[name .. "Gate"] = { size = Vector3.new(12, 24, 2.4), hp = math.floor(wallHp * 0.85), tier = tier.id, gate = true, wallOf = name .. "Wall" }
			Structures[name .. "Chest"] = { size = Vector3.new(6, 4.2, 4.2), hp = 260 + tier.rank * 220, tier = tier.id, chest = Config.ChestCapacity + (tier.rank - 2) * 150 }
		end
	end
	-- Floor tiles and roofs for every building tier: lay them on the ground, on a
	-- base, or on top of your walls for an upper floor or a roof over a room.
	for _, tier in Tiers.list do
		if not tier.mythic then
			local name = tier.name:gsub("%s", "")
			local k = 1 + (tier.rank - 1) * 0.5
			Structures[name .. "Floor"] = { size = Vector3.new(12, 1, 12), hp = math.floor(220 * k), tier = tier.id, tile = true }
			Structures[name .. "Roof"] = { size = Vector3.new(12, 1, 12), hp = math.floor(200 * k), tier = tier.id, roof = true }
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

-- Bases come in fixed sizes now (wooden, stone, large stone); no tiling.
Structures.MAX_TILES = 1
function Structures.isFloor(structure: string): boolean
	return structure == "WoodBase" or structure == "StoneBase" or structure == "LargeStoneBase"
end
Structures.isBase = Structures.isFloor
function Structures.sizeFor(structure: string, tiles: number?): Vector3
	local size = Structures[structure].size
	local n = if Structures.isFloor(structure) then math.clamp(math.floor(tiles or 1), 1, Structures.MAX_TILES) else 1
	return Vector3.new(size.X * n, size.Y, size.Z * n)
end

function Structures.snapRotation(degrees: number): number
	return (math.round(degrees / 90) % 4) * 90
end

return Structures
