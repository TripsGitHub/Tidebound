-- The cave network under the whole map.
--
-- Every island has a cave mouth (a ring of pale fang rocks). From it a wide hall
-- spirals down under the island through two chambers:
--   Upper Chamber  about 32 studs down   torch-lit, Silver and Gold
--   Lower Chamber  about 64 studs down   Gold and Sunstone, the first crystals
-- and then drops to the island's Root Cavern in the Deep Network, about 100 studs
-- down, far below the sea floor. Long halls link every island's roots, with big
-- caverns where they meet and halfway between islands.
--
-- The halls are wide (built for a tribe, not one player) and the best ore is never on
-- the main way. Side branches wander off the halls: most are dead ends, some squeeze
-- down to a crawlway that opens into a small pocket with rare ore (Diamond in the
-- lower caves; Amethyst only deep down), and a few hide a sealed-looking
-- secret room, kept empty for traders and events later.
--
-- Ways out besides the fang mouths:
--   * a second exit on every island, coming up inside its landmark (WorldBuilder
--     builds the landmark round the hole);
--   * ravines in the sea floor halfway between islands: a hall climbs from the deep
--     cavern to a water shaft; swim up it into the trench and on to the open sea.
--
-- Carved after the islands are written. A tunnel is a chain of air balls wrapped in a
-- shell of rock wherever it runs below the islands (so the sea never leaks in and the
-- deep tunnels have walls). Shapes come from a fixed seed, so the map is the same every
-- time.
local Caves = {}

local M = Enum.Material
local rng = Random.new(4242)

local HALL_R = 11 -- main halls: 22 studs tall, room for a tribe to fight in
local BRANCH_R = 7 -- side branches
local CRAWL_R = 4.5 -- the squeeze into a rare-ore pocket
local STEP = 3 -- distance between carved balls
local UPPER_Y, LOWER_Y, DEEP_Y = -32, -64, -100
local SEA_FLOOR = -60 -- the sand layer's middle (WorldBuilder: -40 * V)
Caves.HALL_R = HALL_R
Caves.SHALLOW_Y = -45 -- above this caves are torch-lit; below it the crystals start

export type Tunnel = { points: { Vector3 }, r: number, kind: string }
export type Chamber = { pos: Vector3, r: number, tier: string }
export type Result = {
	chambers: { Chamber },
	paths: { { Vector3 } },
	tunnels: { Tunnel },
	entrances: { { pos: Vector3, facing: Vector3 } },
	exits: { { pos: Vector3, island: number, biome: string } },
	pockets: { { pos: Vector3, tier: string } },
	secretRooms: { { pos: Vector3, size: Vector3, facing: Vector3 } },
	ravines: { { a: Vector3, b: Vector3, shaft: Vector3? } },
	spoke: { Vector3 }?,
	hub: { pos: Vector3, r: number }?,
	bossRooms: { { pos: Vector3, r: number, boss: string } },
	barriers: { { pos: Vector3, dir: Vector3, r: number, kind: string } },
	plugs: { { pos: Vector3, dir: Vector3, r: number, zones: string } }?,
	roofs: { { x: number, z: number, y0: number, y1: number, r: number, top: Enum.Material } }?,
	shafts: { { bottom: Vector3, top: Vector3, kind: string, r: number } },
	lobes: { { pos: Vector3, r: number } },
	pillars: { { pos: Vector3, height: number, r: number } },
	crystalCaves: { Vector3 },
}

local ROOT_Y, ROOT_R = DEEP_Y - 50, 32 -- each island's root cavern: far enough under the lower caves that spiral round it for a full rock wall
local HUB_Y = -250 -- the Maw's great cavern (its dome stays well below Maw Rock's root cavern)
local BOSS_Y = -305 -- the boss lairs below it
local BEDROCK_Y = -390 -- solid rock from the sea floor down to here, so no cave has a hollow underside
Caves.BEDROCK_Y = BEDROCK_Y

-- The layers. You break through a barrier to drop from one to the next (see
-- WorldBuilder: CaveBarrier nodes), so the deeper ores take real tools to reach.
--   1  Upper Caves  entrance to ~-32     open to everyone, common ores, torches
--   2  Lower Caves  ~-32 to ~-64         behind a layer-2 barrier
--   3  Deep Network ~-64 to ~-110        behind a layer-3 barrier; roots and links
--   *  Crystal caves                     hidden off a few deep roots, behind a crystal barrier
--   *  The Maw and boss lairs            under Maw Rock, behind the Maw barrier and keyed gates
local function layerFloor(y: number): number
	if y > UPPER_Y - 6 then
		return UPPER_Y - 10
	elseif y > LOWER_Y - 6 then
		return LOWER_Y - 10
	elseif y > DEEP_Y - 30 then
		return DEEP_Y - 22
	end
	return y - 25
end
local BOSSES = { "CrawlerQueen", "CrystalWarden", "MagmaGolem" }

-- Zones: which side of which seals a bit of cave is on. Two bits of cave in different
-- zones must never touch except through the seal between them, or you could walk round
-- the seal. Caves.build checks this before carving and fixes what it finds.
local Z = { SURF = 0, L2A = 1, L2B = 2, L3A = 3, DEEP = 4, CRYSTAL = 5, MAW = 6, LAIR = 7 }
local WALL = 5 -- rock left between two caves that mustn't join

local function tierAt(y: number): string
	if y > Caves.SHALLOW_Y then
		return "upper"
	elseif y > -80 then
		return "lower"
	elseif y > -130 then
		return "deep"
	end
	return "abyss"
end
Caves.tierAt = tierAt

-- Rock round a tunnel wherever it's underground, so it has walls under the sea and
-- never opens into the water beside an island.
local function shell(terrain: Terrain, p: Vector3, r: number)
	if p.Y + r + 6 > -2 then
		return -- up here it's inside the island already
	end
	local pad = Vector3.one * (r + 6)
	local region = Region3.new(p - pad, p + pad):ExpandToGrid(4)
	terrain:ReplaceMaterial(region, 4, M.Air, M.Rock)
	terrain:ReplaceMaterial(region, 4, M.Water, M.Rock)
end

local function samples(points: { Vector3 }): { Vector3 }
	local out = {}
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local n = math.max(1, math.ceil((b - a).Magnitude / STEP))
		for s = 0, n - 1 do
			table.insert(out, a:Lerp(b, s / n))
		end
	end
	if #points > 0 then
		table.insert(out, points[#points])
	end
	return out
end
Caves.samples = samples

-- A tunnel that spirals down around (cx, cz) from `fromY` to height `toY`, ending at
-- angle `a1`. Gentle enough to walk: about 1 stud down for every 6 along.
local function spiral(cx: number, cz: number, radius: number, a0: number, fromY: number, toY: number): ({ Vector3 }, number)
	local pts = {}
	local drop = fromY - toY
	local length = drop * 6
	local turn = length / radius -- radians to go round
	local steps = math.max(4, math.ceil(turn / math.rad(15)))
	for i = 0, steps do
		local t = i / steps
		local a = a0 + turn * t
		local r = radius * (1 + math.sin(t * 7) * 0.08)
		table.insert(pts, Vector3.new(cx + math.cos(a) * r, fromY - drop * t, cz + math.sin(a) * r))
	end
	return pts, a0 + turn
end

-- A long tunnel between two points, wandering a little so it isn't a straight pipe.
local function wander(a: Vector3, b: Vector3, sway: number?): { Vector3 }
	local pts = { a }
	local d = b - a
	local flat = Vector3.new(-d.Z, 0, d.X)
	local side = if flat.Magnitude > 0 then flat.Unit else Vector3.xAxis
	local n = math.max(2, math.floor(d.Magnitude / 60))
	local phase = rng:NextNumber(0, 6)
	local amp = sway or 30
	for i = 1, n - 1 do
		local t = i / n
		local off = math.sin(t * math.pi * 2 + phase) * amp + rng:NextNumber(-8, 8)
		table.insert(pts, a:Lerp(b, t) + side * off + Vector3.new(0, rng:NextNumber(-3, 3), 0))
	end
	table.insert(pts, b)
	return pts
end

local function yaw(v: Vector3, a: number): Vector3
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(v.X * c - v.Z * s, 0, v.X * s + v.Z * c)
end

-- A side branch: wanders off from `origin`, turning as it goes. Returns its points.
local function crooked(origin: Vector3, heading: Vector3, length: number, minY: number, maxY: number): { Vector3 }
	local pts = { origin }
	local p, h = origin, heading
	for _ = 1, math.max(2, math.ceil(length / 28)) do
		h = yaw(h, rng:NextNumber(-0.7, 0.7))
		p = p + h * 28 + Vector3.new(0, rng:NextNumber(-5, 4), 0)
		p = Vector3.new(p.X, math.clamp(p.Y, minY, maxY), p.Z)
		table.insert(pts, p)
	end
	return pts
end

-- islands: the scaled island list. groundAt(x, z) -> RaycastResult?
-- canEnter(isl, x, z) -> true if that spot is dry, open land for an entrance.
function Caves.build(terrain: Terrain, islands: { any }, groundAt: (number, number) -> RaycastResult?, canEnter: (any, number, number) -> boolean): Result
	local result: Result = { chambers = {}, paths = {}, tunnels = {}, entrances = {}, exits = {}, pockets = {}, secretRooms = {}, ravines = {}, spoke = nil, hub = nil, bossRooms = {}, barriers = {}, shafts = {}, lobes = {}, pillars = {}, crystalCaves = {} }
	local roots = {}
	local halls = {} -- main halls branches can grow from: { points, depth range }

	local function add(points: { Vector3 }, r: number, kind: string, zone: number, parent: any?): any
		local t = { points = points, r = r, kind = kind, zone = zone, seals = {}, parent = parent, optional = parent ~= nil }
		table.insert(result.tunnels, t)
		table.insert(result.paths, points)
		return t
	end
	local function chamber(pos: Vector3, r: number, tier: string, zone: number, parent: any?)
		local c = { pos = pos, r = r, tier = tier, zone = zone, parent = parent, optional = parent ~= nil }
		table.insert(result.chambers, c)
		-- Big chambers get a lumpy, one-off shape: a couple of side lobes, and maybe
		-- rock pillars holding up the roof, so no two look the same.
		if r >= 22 and tier ~= "pocket" then
			for _ = 1, rng:NextInteger(1, 3) do
				local a = rng:NextNumber(0, math.pi * 2)
				local d = r * rng:NextNumber(0.45, 0.75)
				table.insert(result.lobes, { pos = pos + Vector3.new(math.cos(a) * d, rng:NextNumber(-2, 4) + r * 0.3, math.sin(a) * d), r = r * rng:NextNumber(0.45, 0.7), zone = zone, parent = c, optional = true })
			end
			if rng:NextNumber() < 0.45 then
				for _ = 1, rng:NextInteger(1, 3) do
					local a = rng:NextNumber(0, math.pi * 2)
					local d = r * rng:NextNumber(0.3, 0.6)
					table.insert(result.pillars, { pos = pos + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), height = r * 1.6, r = rng:NextNumber(2.5, 5) })
				end
			end
		end
	end
	-- A barrier plugging tunnel `t` at its sample `i`; past it the tunnel is in zone `after`.
	local function barrier(t, i: number, r: number, kind: string, after: number)
		local n = #samples(t.points)
		table.insert(t.seals, { i = math.clamp(i, 2, n - 1), r = r, kind = kind, after = after })
		table.sort(t.seals, function(a, b)
			return a.i < b.i
		end)
	end

	-- A dry, flat, enterable spot on an island between `d0` and `d1` of its radius.
	local function spotOn(isl, d0: number, d1: number, avoid: Vector3?, gap: number?): (Vector3?, number?)
		for _ = 1, 80 do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = isl.r * rng:NextNumber(d0, d1)
			local x, z = isl.x + math.cos(a) * d, isl.z + math.sin(a) * d
			local hit = groundAt(x, z)
			if
				hit
				and hit.Position.Y > 5
				and hit.Normal.Y > 0.85
				and hit.Material ~= M.Water
				and canEnter(isl, x, z)
				and (avoid == nil or (Vector3.new(x, 0, z) - Vector3.new(avoid.X, 0, avoid.Z)).Magnitude > (gap or 0))
			then
				return hit.Position, a
			end
		end
		return nil, nil
	end

	for index, isl in islands do
		local cx, cz = isl.x, isl.z
		local root = Vector3.new(cx, ROOT_Y, cz)
		local entrance, angle = spotOn(isl, 0.3, 0.55)
		if entrance and angle then
			local radius = math.max(60, (Vector3.new(entrance.X, 0, entrance.Z) - Vector3.new(cx, 0, cz)).Magnitude)
			-- Down into the hill from the mouth, then spiral.
			-- A short steep ramp first (about 1 down for 2.5 along), so the hall is under a
			-- proper roof within a few strides instead of running as an open trench.
			local path = { entrance + Vector3.new(0, 3, 0) }
			local s1, a1 = spiral(cx, cz, radius, angle + 26 / radius, entrance.Y - 9, UPPER_Y)
			table.move(s1, 1, #s1, #path + 1, path)
			local upper = path[#path]
			table.insert(halls, add(path, HALL_R, "hall", Z.SURF))
			chamber(upper - Vector3.new(0, HALL_R * 0.6, 0), 24, "upper", Z.SURF)

			local s2, a2 = spiral(cx, cz, radius * 0.75, a1 + 0.6, UPPER_Y, LOWER_Y)
			table.insert(s2, 1, upper)
			local t2 = add(s2, HALL_R, "hall", Z.SURF)
			table.insert(halls, t2)
			-- A second, tougher seal further down the same hall: more layers to dig
			-- through before the deep caves.
			local has2b = #samples(s2) > 34
			barrier(t2, 14, HALL_R, "layer2", if has2b then Z.L2A else Z.L2B)
			if has2b then
				barrier(t2, #samples(s2) - 10, HALL_R, "layer2b", Z.L2B)
			end
			local lower = s2[#s2]
			-- Sunk a little below the hall that reaches it, so the entrance spiral above
			-- keeps a full rock wall over its dome.
			chamber(lower - Vector3.new(0, HALL_R * 0.6 + 6, 0), 26, "lower", Z.L2B)

			local s3 = spiral(cx, cz, radius * 0.45, a2 + 0.6, LOWER_Y, ROOT_Y + 8)
			table.insert(s3, 1, lower)
			table.insert(s3, root + Vector3.new(0, 8, 0))
			local t3 = add(s3, HALL_R, "hall", Z.L2B)
			table.insert(halls, t3)
			local has3b = #samples(s3) > 36
			barrier(t3, 14, HALL_R, "layer3", if has3b then Z.L3A else Z.DEEP)
			if has3b then
				barrier(t3, #samples(s3) - 12, HALL_R, "layer3b", Z.DEEP)
			end

			-- Quick ways back up from the Upper Caves: a ladder shaft or a waterfall you
			-- swim up, from the upper chamber's edge to a spot on the surface.
			local upperC = upper - Vector3.new(0, HALL_R * 0.6, 0)
			-- One ladder per island (two side by side looked like a mistake).
			for k = 1, 1 do
				local a = rng:NextNumber(0, math.pi * 2)
				local foot = upperC + Vector3.new(math.cos(a) * 18, 2, math.sin(a) * 18)
				local hit = groundAt(foot.X, foot.Z)
				if hit and hit.Position.Y > 4 and hit.Material ~= M.Water and canEnter(isl, foot.X, foot.Z) then
					-- Always a ladder: a water-filled shaft left a pond sitting on the hilltop.
					local kind = "ladder"
					local r = 6 -- wide enough to climb or swim up without catching the walls
					local pts = {}
					for y = foot.Y, hit.Position.Y + 2, 3 do
						table.insert(pts, Vector3.new(foot.X, y, foot.Z))
					end
					if #pts >= 2 then
						local ts = add(pts, r, "shaft", Z.SURF)
						ts.optional = true -- dropped if it would cut into a sealed cave
						table.insert(result.shafts, { bottom = foot, top = Vector3.new(foot.X, hit.Position.Y, foot.Z), kind = kind, r = r, tunnel = ts })
					end
				end
			end

			-- The mouth's fang ring has its gap on its left, so face it inwards: the gap
			-- then opens the way the spiral runs (anticlockwise round the island).
			local inward = Vector3.new(cx - entrance.X, 0, cz - entrance.Z)
			table.insert(result.entrances, { pos = entrance, facing = if inward.Magnitude > 0 then inward.Unit else Vector3.zAxis })

			-- The second way out, up into the island's landmark: a ramp from the upper
			-- chamber, no steeper than 1 up for 3 along.
			local upperFloor = upper - Vector3.new(0, HALL_R * 0.6, 0)
			for _ = 1, 3 do
				local spot = spotOn(isl, 0.12, 0.5, entrance, isl.r * 0.45)
				if spot then
					local run = (Vector3.new(spot.X, 0, spot.Z) - Vector3.new(upperFloor.X, 0, upperFloor.Z)).Magnitude
					if run > (spot.Y - upperFloor.Y) * 3 then
						local ramp = wander(upperFloor + Vector3.new(0, HALL_R * 0.6, 0), spot + Vector3.new(0, 3, 0), 12)
						add(ramp, BRANCH_R + 1, "exit", Z.SURF)
						table.insert(result.exits, { pos = spot, island = index, biome = isl.biome })
						break
					end
				end
			end
		end
		-- The island's root cavern in the Deep Network.
		chamber(root, ROOT_R, "deep", Z.DEEP)
		roots[index] = root
	end

	-- Deep Network: the outer islands in a ring, and each one to the middle island.
	local middle
	for i, isl in islands do
		if isl.biome == "tide" then
			middle = i
		end
	end
	local ring = {}
	for i, isl in islands do
		if i ~= middle and isl.ring ~= false then
			table.insert(ring, { i = i, a = math.atan2(isl.z, isl.x) })
		end
	end
	table.sort(ring, function(p, q)
		return p.a < q.a
	end)
	local links = {}
	for k, entry in ring do
		local nextEntry = ring[k % #ring + 1]
		table.insert(links, { a = roots[entry.i], b = roots[nextEntry.i], ring = true })
		if middle then
			table.insert(links, { a = roots[entry.i], b = roots[middle], ring = false })
		end
	end
	-- Islands left out of the ring (small outer isles) hang off their nearest root.
	for i, isl in islands do
		if i ~= middle and isl.ring == false then
			local best, bestD
			for j, other in islands do
				if j ~= i and other.ring ~= false then
					local d = (roots[j] - roots[i]).Magnitude
					if not bestD or d < bestD then
						best, bestD = j, d
					end
				end
			end
			if best then
				table.insert(links, { a = roots[i], b = roots[best], ring = false })
			end
		end
	end
	for _, link in links do
		local a, b = link.a + Vector3.new(0, 8, 0), link.b + Vector3.new(0, 8, 0)
		local path = wander(a, b)
		table.insert(halls, add(path, HALL_R, "hall", Z.DEEP))
		if middle and link.a == roots[1] and link.b == roots[middle] then
			result.spoke = path -- the first island's way to the middle one, for the self-test
		end
		-- A long cavern halfway along each hall: three overlapping domes, kept low so
		-- they stay under the sea floor.
		local mid = path[math.max(1, math.floor(#path / 2))]
		local floor = Vector3.new(mid.X, mid.Y - 8 - rng:NextNumber(4, 8), mid.Z)
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local along = if flat.Magnitude > 0 then flat.Unit else Vector3.xAxis
		for k = -1, 1 do
			chamber(floor + along * (k * 34), 26, "deep", Z.DEEP)
		end

		-- Ring halls run under open sea: a ravine in the sea floor above the cavern,
		-- with a hall climbing up to a water shaft into it.
		if link.ring and (b - a).Magnitude > 900 then
			local side = Vector3.new(-along.Z, 0, along.X)
			local centre = Vector3.new(floor.X, SEA_FLOOR, floor.Z) + side * 70
			local ra, rb = centre - along * 120, centre + along * 120
			table.insert(result.ravines, { a = ra, b = rb })
			-- The hall climbs to just under the trench and ends at a round shaft full of
			-- water: a flat water ceiling you swim up through into the ravine.
			local bottom = Vector3.new(centre.X, SEA_FLOOR - 28, centre.Z)
			local climb = wander(floor + Vector3.new(0, 8, 0), bottom, 10)
			local tc = add(climb, BRANCH_R + 2, "ravine", Z.DEEP)
			tc.optional = true -- dropped if its seal can't be made watertight
			barrier(tc, 4, BRANCH_R + 2, "layer3", Z.SURF)
			result.ravines[#result.ravines].shaft = bottom
		end
	end

	-- The Maw: under the island marked `hub`, a wide spiral drops past its root cavern
	-- to a great cavern far below everything else. Long halls run from it to the middle
	-- island's root and the spawn island's root, and three lairs lie deeper still, each
	-- with a boss in it.
	for i, isl in islands do
		if isl.hub then
			local root = roots[i]
			local centre = Vector3.new(isl.x, HUB_Y, isl.z)
			local down = spiral(isl.x, isl.z, 60, 0, root.Y + 8, HUB_Y + 14)
			table.insert(down, 1, root + Vector3.new(0, 8, 0))
			local td = add(down, HALL_R + 3, "hall", Z.DEEP)
			table.insert(halls, td)
			barrier(td, 10, HALL_R + 3, "maw", Z.MAW)
			for k = 0, 3 do
				local a = k / 4 * math.pi * 2 + 0.4
				chamber(centre + Vector3.new(math.cos(a) * 40, 0, math.sin(a) * 40), 46, "abyss", Z.MAW)
			end
			chamber(centre, 52, "abyss", Z.MAW)
			result.hub = { pos = centre, r = 80 }
			local targets = { 1 }
			if middle then
				table.insert(targets, middle)
			end
			for _, j in targets do
				if j ~= i then
					local hall = wander(centre + Vector3.new(0, 8, 0), roots[j] + Vector3.new(0, 8, 0), 40)
					local th = add(hall, HALL_R + 1, "hall", Z.MAW)
					table.insert(halls, th)
					-- From the Deep Network side the Maw is sealed too.
					barrier(th, #samples(hall) - 12, HALL_R + 1, "maw", Z.DEEP)
				end
			end
			-- Each lair is a long, winding way from the Maw, behind a gate that needs a
			-- key, and opens into a huge arena.
			for k, boss in BOSSES do
				local a = k / #BOSSES * math.pi * 2 + 1
				local lair = centre + Vector3.new(math.cos(a) * 360, BOSS_Y - HUB_Y, math.sin(a) * 360)
				local way = wander(centre + Vector3.new(math.cos(a) * 60, 8, math.sin(a) * 60), lair + Vector3.new(0, 10, 0), 60)
				local tw = add(way, HALL_R + 1, "hall", Z.MAW)
				table.insert(halls, tw)
				barrier(tw, #samples(way) - 24, HALL_R + 1, "gate_" .. boss, Z.LAIR)
				for q = 0, 3 do
					local b = a + q * math.pi / 2
					chamber(lair + Vector3.new(math.cos(b) * 34, 0, math.sin(b) * 34), 44, "lair", Z.LAIR)
				end
				chamber(lair, 60, "lair", Z.LAIR)
				table.insert(result.bossRooms, { pos = lair, r = 80, boss = boss })
			end
		end
	end

	-- Crystal caves: off a few islands' root caverns (never the spawn island or the
	-- Maw), a long dark passage ends at a crystal barrier, and past it the way drops to
	-- a grotto full of crystal. Nothing on the map points to them.
	local crystalOwner = {}
	result.crystalOwner = crystalOwner
	local candidates = {}
	for i, isl in islands do
		if i ~= 1 and not isl.hub and roots[i] and isl.r > 150 then
			table.insert(candidates, i)
		end
	end
	for _ = 1, math.min(4, #candidates) do
		local i = table.remove(candidates, rng:NextInteger(1, #candidates))
		local root = roots[i]
		local a = rng:NextNumber(0, math.pi * 2)
		local heading = Vector3.new(math.cos(a), 0, math.sin(a))
		local passage = crooked(root + Vector3.new(0, 4, 0), heading, rng:NextNumber(160, 240), ROOT_Y - 6, ROOT_Y + 12)
		add(passage, BRANCH_R, "branch", Z.DEEP)
		local tip = passage[#passage]
		local grotto = tip + heading * 70 + Vector3.new(0, -40, 0)
		local drop = wander(tip, grotto + Vector3.new(0, 10, 0), 12)
		table.insert(drop, 1, tip)
		-- The whole crystal cave goes if it would touch any other cave.
		local tdrop = add(drop, BRANCH_R + 1, "branch", Z.DEEP)
		tdrop.optional = true
		barrier(tdrop, 3, BRANCH_R + 1, "crystal", Z.CRYSTAL)
		chamber(grotto, 34, "crystal", Z.CRYSTAL, tdrop)
		for q = 0, 2 do
			local b = a + q * 2.1
			chamber(grotto + Vector3.new(math.cos(b) * 30, rng:NextNumber(-4, 4), math.sin(b) * 30), rng:NextNumber(18, 26), "crystal", Z.CRYSTAL, tdrop)
		end
		for _, c in result.chambers do
			if c.parent == tdrop then
				c.group = tdrop
			end
		end
		table.insert(result.crystalCaves, grotto)
		crystalOwner[grotto] = tdrop
	end

	-- Side branches off the halls: dead ends, crawlways into rare-ore pockets, and a
	-- few secret rooms. They stay in their own layer, so they never get round a barrier.
	-- Every tunnel so far goes in a coarse grid, so a new branch can check it doesn't
	-- run into some other tunnel (that would open a way round a barrier).
	local CELL = 32
	local grid: { [string]: { { p: Vector3, id: number, i: number, r: number } } } = {}
	local idOf = {}
	for id, t in result.tunnels do
		idOf[t.points] = id
		for i, p in samples(t.points) do
			local key = math.floor(p.X / CELL) .. "," .. math.floor(p.Y / CELL) .. "," .. math.floor(p.Z / CELL)
			grid[key] = grid[key] or {}
			table.insert(grid[key], { p = p, id = id, i = i, r = t.r })
		end
	end
	local function clashes(points: { Vector3 }, r: number, ownId: number?, ownIndex: number): boolean
		for _, p in samples(points) do
			local cx, cy, cz = math.floor(p.X / CELL), math.floor(p.Y / CELL), math.floor(p.Z / CELL)
			for dx = -1, 1 do
				for dy = -1, 1 do
					for dz = -1, 1 do
						for _, q in grid[(cx + dx) .. "," .. (cy + dy) .. "," .. (cz + dz)] or {} do
							if (q.id ~= ownId or math.abs(q.i - ownIndex) > 30) and (q.p - p).Magnitude < r + q.r + 6 then
								return true
							end
						end
					end
				end
			end
		end
		return false
	end

	local secrets = 0
	local function zoneAt(t, i: number): number
		local z = t.zone
		for _, seal in t.seals do
			if i >= seal.i then
				z = seal.after
			end
		end
		return z
	end
	local function nearSeal(t, i: number): boolean
		for _, seal in t.seals do
			if math.abs(i - seal.i) < 10 then
				return true
			end
		end
		return false
	end
	for hi, hallT in halls do
		local hall = hallT.points
		local ownId = idOf[hall]
		local pts = samples(hall)
		local count = math.clamp(math.floor(#pts * STEP / 140), 1, 6)
		for _ = 1, count do
			local i = rng:NextInteger(math.max(2, math.floor(#pts * 0.1)), math.max(2, math.floor(#pts * 0.9)))
			local at = pts[i]
			local nxt = pts[math.min(i + 1, #pts)]
			local dir = Vector3.new(nxt.X - at.X, 0, nxt.Z - at.Z)
			if at.Y < -30 and dir.Magnitude > 0 and not nearSeal(hallT, i) then
				local zone = zoneAt(hallT, i)
				local side = Vector3.new(-dir.Z, 0, dir.X).Unit * (if rng:NextNumber() < 0.5 then 1 else -1)
				local heading = yaw(side, rng:NextNumber(-0.5, 0.5))
				local maxY = math.min(-34, at.Y + 12)
				local minY = math.min(math.max(layerFloor(at.Y), at.Y - 25), maxY - 10)
				local branch = crooked(at, heading, rng:NextNumber(70, 200), minY, maxY)
				-- The first few points start inside the hall itself; check the rest.
				local tail = { table.unpack(branch, 2) }
				if #tail < 2 or clashes(tail, BRANCH_R, ownId, i) then
					continue
				end
				local tb = add(branch, BRANCH_R, "branch", zone, hallT)
				local tip = branch[#branch]
				local roll = rng:NextNumber()
				local tier = tierAt(tip.Y)
				if roll < 0.12 and secrets < 10 and tier ~= "upper" then
					-- A secret room behind a squeeze: flat floor, square walls.
					local last = branch[#branch - 1] or at
					local face = Vector3.new(tip.X - last.X, 0, tip.Z - last.Z)
					face = if face.Magnitude > 0 then face.Unit else Vector3.xAxis
					local door = tip + face * 18
					local tdoor = add({ tip, door }, CRAWL_R, "crawl", zone, tb)
					local size = Vector3.new(rng:NextInteger(28, 40), 16, rng:NextInteger(28, 40))
					local roomPos = door + face * (size.X / 2 + 2) + Vector3.new(0, size.Y / 2 - CRAWL_R, 0)
					table.insert(result.secretRooms, { pos = roomPos, size = size, facing = face, zone = zone, parent = tdoor, optional = true })
					secrets += 1
				elseif roll < 0.5 and tier ~= "upper" then
					-- A crawlway into a small pocket of rare ore.
					local crawl = crooked(tip, yaw(heading, rng:NextNumber(-0.9, 0.9)), rng:NextNumber(30, 60), minY, maxY)
					if clashes({ table.unpack(crawl, 2) }, CRAWL_R, nil, 0) then
						continue
					end
					local tcrawl = add(crawl, CRAWL_R, "crawl", zone, tb)
					local pocket = crawl[#crawl] - Vector3.new(0, CRAWL_R * 0.4, 0)
					chamber(pocket, 11, "pocket", zone, tcrawl)
					table.insert(result.pockets, { pos = pocket, tier = tierAt(pocket.Y), parent = tcrawl, optional = true })
				elseif roll < 0.62 then
					-- Splits once, both ends dead.
					local fork = crooked(branch[math.max(2, #branch - 2)], yaw(heading, rng:NextNumber(0.8, 1.4)), rng:NextNumber(40, 90), minY, maxY)
					add(fork, BRANCH_R - 1, "branch", zone, tb)
				end
				-- else: just a dead end
			end
		end
		if hi % 3 == 0 then
			task.wait()
		end
	end

	Caves.fixLeaks(result)
	Caves.fixWindows(result)
	-- Where a tunnel runs close under the ground its balls break the surface and leave
	-- round dirt craters. Away from the mouths, put the ground back over it: rock down to
	-- a roof a little over the middle of the tunnel, the island's own top layer on top.
	local mouths = {}
	for _, e in result.entrances do
		table.insert(mouths, { p = e.pos, r = 6 })
	end
	for _, e in result.exits do
		table.insert(mouths, { p = e.pos, r = 12 })
	end
	for _, sh in result.shafts do
		table.insert(mouths, { p = sh.top, r = sh.r + 14 })
	end
	result.roofs = {}
	for _, t in result.tunnels do
		if t.kind ~= "shaft" then
			for _, p in samples(t.points) do
				local clear = true
				for _, m in mouths do
					if (Vector3.new(p.X - m.p.X, 0, p.Z - m.p.Z)).Magnitude < m.r + t.r then
						clear = false
						break
					end
				end
				if clear and p.Y + t.r > -2 then
					local g = groundAt(p.X, p.Z)
					local roof = p.Y + t.r * 0.55
					if g and g.Material ~= M.Water and g.Position.Y > roof + 1 and g.Position.Y < p.Y + t.r + 4 then
						table.insert(result.roofs, { x = p.X, z = p.Z, y0 = roof, y1 = g.Position.Y, r = t.r + 1, top = g.Material })
					end
				end
			end
		end
	end
	Caves.carveAll(terrain, result)
	return result
end

-- Makes sure no seal can be walked round. Every bit of cave (tunnel samples, chambers,
-- lobes, rooms) has a zone; two bits in different zones closer than their radii plus
-- WALL would leave a hole between them. For each such pair: an optional bit (side
-- branch, crawl, pocket, room, lobe) is dropped; otherwise the seal on the tunnel is
-- slid along it so both bits end up on the same side. Then the barriers are listed.
function Caves.fixLeaks(result: Result)
	local function zoneAt(t, i: number): number
		local z = t.zone
		for _, seal in t.seals do
			if i >= seal.i then
				z = seal.after
			end
		end
		return z
	end
	local removed: { [any]: boolean } = {}
	local function isRemoved(x): boolean
		while x do
			if removed[x] then
				return true
			end
			x = x.parent
		end
		return false
	end
	local CELL = 64
	local moved, dropped, unresolved = 0, 0, 0
	local unresolvedAt = {}
	local lastLeaks = 0
	local lastLeakList = {}
	local function what(x)
		local o = x.owner
		return string.format("%s%s r%d i%s seals%d @(%d,%d,%d)", o.kind or "", o.tier and ("chamber " .. o.tier) or "", x.r, tostring(x.i), if o.seals then #o.seals else -1, x.p.X, x.p.Y, x.p.Z)
	end
	local function collect()
		-- Every carved ball, in a coarse grid.
		local balls = {}
		local tsamples = {}
		for _, t in result.tunnels do
			if not isRemoved(t) then
				local s = samples(t.points)
				tsamples[t] = s
				for i, p in s do
					table.insert(balls, { p = p, r = t.r, zone = zoneAt(t, i), owner = t, i = i })
				end
			end
		end
		for _, c in result.chambers do
			if not isRemoved(c) then
				table.insert(balls, { p = c.pos + Vector3.new(0, c.r * 0.45, 0), r = c.r, zone = c.zone, owner = c })
			end
		end
		for _, l in result.lobes do
			if not isRemoved(l) then
				table.insert(balls, { p = l.pos, r = l.r, zone = l.zone, owner = l })
			end
		end
		for _, room in result.secretRooms do
			if not isRemoved(room) then
				table.insert(balls, { p = room.pos, r = math.max(room.size.X, room.size.Z) * 0.6, zone = room.zone, owner = room })
			end
		end
		local grid = {}
		for n, b in balls do
			local key = math.floor(b.p.X / CELL) .. "," .. math.floor(b.p.Y / CELL) .. "," .. math.floor(b.p.Z / CELL)
			grid[key] = grid[key] or {}
			table.insert(grid[key], n)
		end
		return balls, grid, tsamples
	end
	local function near(balls, grid, a, n, fn)
		local cx, cy, cz = math.floor(a.p.X / CELL), math.floor(a.p.Y / CELL), math.floor(a.p.Z / CELL)
		for dx = -1, 1 do
			for dy = -1, 1 do
				for dz = -1, 1 do
					for _, m in grid[(cx + dx) .. "," .. (cy + dy) .. "," .. (cz + dz)] or {} do
						local b = balls[m]
						if m > n and a.zone ~= b.zone and (a.p - b.p).Magnitude < a.r + b.r + WALL then
							local span = math.ceil(2 * math.max(a.r, b.r) / STEP) + 2
							local neighbours = a.owner == b.owner and a.i and b.i and math.abs(a.i - b.i) <= span * 3 -- a tunnel's own curve past its seal is plugged by the seal
							if not neighbours then
								fn(b)
							end
						end
					end
				end
			end
		end
	end
	for _ = 1, 200 do
		local balls, grid, tsamples = collect()
		-- Find the leaks (each owner at most once a round: a fix moves things).
		local leaks = {}
		local seen = {}
		for n, a in balls do
			if not seen[a.owner] then
				local cx, cy, cz = math.floor(a.p.X / CELL), math.floor(a.p.Y / CELL), math.floor(a.p.Z / CELL)
				local found = nil
				for dx = -1, 1 do
					for dy = -1, 1 do
						for dz = -1, 1 do
							for _, m in grid[(cx + dx) .. "," .. (cy + dy) .. "," .. (cz + dz)] or {} do
								local b = balls[m]
								if m > n and not found and not seen[b.owner] and a.zone ~= b.zone and (a.p - b.p).Magnitude < a.r + b.r + WALL then
									local span = math.ceil(2 * math.max(a.r, b.r) / STEP) + 2
									local neighbours = a.owner == b.owner and a.i and b.i and math.abs(a.i - b.i) <= span * 3 -- a tunnel's own curve past its seal is plugged by the seal
									if not neighbours and not unresolvedAt[a.owner] and not unresolvedAt[b.owner] then
										found = b
									end
								end
							end
						end
					end
				end
				if found then
					seen[a.owner], seen[found.owner] = true, true
					table.insert(leaks, { a, found })
				end
			end
		end
		lastLeaks = #leaks
		lastLeakList = leaks
		if #leaks == 0 then
			break
		end
		for _, leak in leaks do
		local leakA, leakB = leak[1], leak[2]
		local a, b = leakA, leakB
		local fixed = false
		-- Slide seal `seal` of tunnel `t` to sample `to`. If a neighbouring seal is in
		-- the way, the two merge into one (that tunnel loses a layer, but stays sealed).
		local function slide(t, seal, to: number, n: number, span: number): boolean
			local idx = table.find(t.seals, seal) :: number
			local prev, nxt = t.seals[idx - 1], t.seals[idx + 1]
			local lo = if prev then prev.i + span else 2
			local hi = if nxt then nxt.i - span else n - 1
			if to >= lo and to <= hi then
				seal.i = to
				return true
			end
			if to < seal.i and prev then
				prev.after = seal.after
				table.remove(t.seals, idx)
				return true
			elseif to > seal.i and nxt then
				table.remove(t.seals, idx)
				return true
			end
			return false
		end
		for _, pair in { { a, b }, { b, a } } do
			local x, y = pair[1], pair[2]
			if not fixed and x.i and #x.owner.seals > 0 then
				local t = x.owner
				local n = #tsamples[t]
				local span = math.ceil(2 * t.r / STEP) + 2
				-- The seal just before x, and the zone in front of it.
				local before, beforeZone, z = nil, t.zone, t.zone
				for _, seal in t.seals do
					if seal.i <= x.i then
						before, beforeZone = seal, z
					end
					z = seal.after
				end
				if before and beforeZone == y.zone then
					-- x is past a seal that y is in front of: slide the seal past x.
					fixed = slide(t, before, x.i + span, n, span)
				end
				if not fixed then
					for _, seal in t.seals do
						if seal.i > x.i then
							-- x is in front of a seal whose far side is y's zone: slide it before x.
							if seal.after == y.zone then
								fixed = slide(t, seal, x.i - span, n, span)
							end
							break
						end
					end
				end
				if fixed then
					moved += 1
				end
			end
		end
		for _, x in { a, b } do
			if not fixed and x.owner.optional then
				removed[x.owner.group or x.owner] = true
				dropped += 1
				fixed = true
			end
		end
		if not fixed then
			-- Last resort: move the deeper of the two down until there is a full wall of
			-- rock between them. A tunnel bends down around the spot (its control points
			-- near it move, fading out further along); a chamber or lobe moves whole.
			local deep, other = a, b
			if b.zone > a.zone then
				deep, other = b, a
			end
			local need = deep.r + other.r + WALL + 2
			local flat = Vector3.new(deep.p.X - other.p.X, 0, deep.p.Z - other.p.Z).Magnitude
			local dy = other.p.Y - deep.p.Y -- how far the deep one already sits below
			local drop = if flat < need then math.sqrt(need * need - flat * flat) - math.max(dy, 0) else 0
			if drop > 0 and deep.p.Y - drop > BOSS_Y + 40 then
				-- Prefer moving a tunnel; a chamber stays put (tunnels end in it).
				local owner = if deep.owner.points then deep.owner else nil
				if owner then
					for k, pt in owner.points do
						local d = (Vector3.new(pt.X, 0, pt.Z) - Vector3.new(deep.p.X, 0, deep.p.Z)).Magnitude
						local w = math.clamp(1 - (d - need) / (need * 2), 0, 1)
						-- Never move a tunnel's two ends: they join a chamber or the surface.
						if w > 0 and k > 1 and k < #owner.points then
							owner.points[k] = pt - Vector3.new(0, drop * w, 0)
							fixed = true
						end
					end
				elseif deep.owner.parent and deep.owner.pos then
					-- A lobe hangs off a chamber: sink it into the chamber's floor side.
					deep.owner.pos -= Vector3.new(0, math.min(drop, deep.r), 0)
					fixed = true
				end
				if fixed then
					moved += 1
				end
			end
		end
		if not fixed then
			unresolved += 1
			unresolvedAt[a.owner] = true
			warn(string.format("[Caves] can't close a gap between zone %d [%s] and zone %d [%s]", a.zone, what(a), b.zone, what(b)))
		end
		end
		task.wait()
	end
	-- Whatever the rounds couldn't settle (fixes that undo each other) gets a plug: a
	-- slab of rock right across the contact, carved last, so it can't be walked round.
	local patches = {}
	do
		local balls, grid = collect()
		for n, a in balls do
			near(balls, grid, a, n, function(b)
				local d = b.p - a.p
				local at = a.p + d * (a.r / (a.r + b.r))
				local r = math.min(a.r, b.r) + 3
				for _, pt in patches do
					if (pt.pos - at).Magnitude < r * 0.6 then
						return
					end
				end
				table.insert(patches, { pos = at, dir = if d.Magnitude > 0 then d.Unit else Vector3.xAxis, r = r, zones = a.zone .. "/" .. b.zone })
			end)
		end
	end
	-- Drop what was removed, and list the barriers where the seals ended up.
	local function keep(list)
		local out = {}
		for _, x in list do
			if not isRemoved(x) then
				table.insert(out, x)
			end
		end
		return out
	end
	result.tunnels = keep(result.tunnels)
	result.chambers = keep(result.chambers)
	result.lobes = keep(result.lobes)
	result.secretRooms = keep(result.secretRooms)
	result.pockets = keep(result.pockets)
	local grottos = {}
	for _, g in result.crystalCaves do
		local owner = result.crystalOwner and result.crystalOwner[g]
		if not (owner and isRemoved(owner)) then
			table.insert(grottos, g)
		end
	end
	result.crystalCaves = grottos
	local shafts = {}
	for _, sh in result.shafts do
		if not (sh.tunnel and isRemoved(sh.tunnel)) then
			table.insert(shafts, sh)
		end
	end
	result.shafts = shafts
	result.paths = {}
	result.barriers = {}
	for _, t in result.tunnels do
		table.insert(result.paths, t.points)
		local s = samples(t.points)
		for _, seal in t.seals do
			local i = math.clamp(seal.i, 2, #s - 1)
			local dir = s[i + 1] - s[i - 1]
			table.insert(result.barriers, { pos = s[i], dir = if dir.Magnitude > 0 then dir.Unit else Vector3.zAxis, r = seal.r, kind = seal.kind })
		end
	end
	result.plugs = patches
	for _, pt in patches do
		print(string.format("[Caves] plugged zones %s at (%d,%d,%d) r%d", pt.zones, pt.pos.X, pt.pos.Y, pt.pos.Z, pt.r))
	end
	local summary = string.format("seals moved %d, side caves dropped %d, gaps left %d, plugs %d (%d pairs were still open after 200 rounds)", moved, dropped, unresolved, #patches, lastLeaks)
	workspace:SetAttribute("CaveSeals", summary)
	print("[Caves] " .. summary)
end

-- Round "air bubble" windows: two tunnels that pass close by each other without
-- meeting leave a thin wall, and a 4-stud voxel wall that thin breaks into round holes
-- you can see (or fall) through. Wherever two bits of tunnel pass within their radii
-- plus THICK of each other away from a real junction:
--   * same zone and already overlapping: open it into a proper, wide junction;
--   * otherwise: a ball of rock in the gap, so the wall between is solid.
local THICK = 9
function Caves.fixWindows(result: Result)
	local CELL = 64
	local balls = {}
	for ti, t in result.tunnels do
		local s = samples(t.points)
		for i, p in s do
			local z = t.zone
			for _, seal in t.seals or {} do
				if i >= seal.i then
					z = seal.after
				end
			end
			table.insert(balls, { p = p, r = t.r, zone = z, t = ti, i = i })
		end
	end
	-- Chambers and lobes too (as single balls): a cavern dome under another tunnel
	-- leaves the same round window in its roof.
	local nt = #result.tunnels
	for ci, c in result.chambers do
		table.insert(balls, { p = c.pos + Vector3.new(0, c.r * 0.45, 0), r = c.r, zone = c.zone, t = nt + ci, i = 0, solo = true, centre = c.pos, realR = c.r })
	end
	for li, l in result.lobes do
		table.insert(balls, { p = l.pos, r = l.r, zone = l.zone, t = nt + #result.chambers + li, i = 0, solo = true, centre = l.pos, realR = l.r })
	end
	local grid = {}
	for n, b in balls do
		local key = math.floor(b.p.X / CELL) .. "," .. math.floor(b.p.Y / CELL) .. "," .. math.floor(b.p.Z / CELL)
		grid[key] = grid[key] or {}
		table.insert(grid[key], n)
	end
	local function eachNear(a, n, fn)
		local cx, cy, cz = math.floor(a.p.X / CELL), math.floor(a.p.Y / CELL), math.floor(a.p.Z / CELL)
		for dx = -1, 1 do
			for dy = -1, 1 do
				for dz = -1, 1 do
					for _, m in grid[(cx + dx) .. "," .. (cy + dy) .. "," .. (cz + dz)] or {} do
						if m > n then
							fn(balls[m])
						end
					end
				end
			end
		end
	end
	-- Pass 1: where tunnels really join (one runs into the other), per pair of tunnels.
	local joins: { [string]: { Vector3 } } = {}
	for n, a in balls do
		eachNear(a, n, function(b)
			if a.t ~= b.t and (a.p - b.p).Magnitude < math.max(a.r, b.r) then
				local key = math.min(a.t, b.t) .. "/" .. math.max(a.t, b.t)
				local list = joins[key]
				if not list then
					list = {}
					joins[key] = list
				end
				if #list < 40 then
					table.insert(list, (a.p + b.p) / 2)
				end
			end
		end)
		if n % 4000 == 0 then
			task.wait()
		end
	end
	local function nearJoin(a, b): boolean
		local list = joins[math.min(a.t, b.t) .. "/" .. math.max(a.t, b.t)]
		if not list then
			return false
		end
		local reach = a.r + b.r + THICK + 14
		for _, j in list do
			if (a.p - j).Magnitude < reach or (b.p - j).Magnitude < reach then
				return true
			end
		end
		return false
	end
	-- Pass 2: the thin walls.
	local opens, fills = {}, {}
	local doneOpen, doneFill = {}, {}
	for n, a in balls do
		eachNear(a, n, function(b)
			local d = (a.p - b.p).Magnitude
			if d >= a.r + b.r + THICK then
				return
			end
			if a.t == b.t then
				-- A tunnel's own bends: only where it loops back on itself.
				if math.abs(a.i - b.i) * STEP < (a.r + b.r + THICK) * 2.2 then
					return
				end
			elseif nearJoin(a, b) then
				return
			end
			-- A cavern only gets a window filled in its roof: a tunnel running into its
			-- side or floor is a way in, never a wall to fill (that sealed passages off).
			local solo, other = if a.solo then a else (if b.solo then b else nil), if a.solo then b else a
			if solo and not other.solo then
				local off = other.p - solo.centre
				if off.Magnitude < solo.realR + other.r * 0.75 or off.Y < solo.realR * 0.35 then
					return
				end
			elseif solo then
				return -- two caverns side by side: leave them be
			end
			local mid = (a.p + b.p) / 2
			local cell = math.floor(mid.X / 8) .. "," .. math.floor(mid.Y / 8) .. "," .. math.floor(mid.Z / 8)
			local gap = d - a.r - b.r
			if gap < 1 and a.zone == b.zone then
				if not doneOpen[cell] then
					doneOpen[cell] = true
					table.insert(opens, { pos = mid, r = math.min(a.r, b.r) * 0.85 })
				end
			elseif a.zone ~= b.zone or gap >= 1 then
				if not doneFill[cell] and d > 0.1 then
					doneFill[cell] = true
					local dir = (b.p - a.p) / d
					local at = a.p + dir * (a.r + math.max(gap, 0) / 2)
					table.insert(fills, { pos = at, r = math.max(gap, 0) / 2 + 2.5 })
				end
			end
		end)
		if n % 4000 == 0 then
			task.wait()
		end
	end
	result.windowOpens = opens
	result.windowFills = fills
	print(string.format("[Caves] thin walls: %d opened into junctions, %d filled solid", #opens, #fills))
end

-- The squeezes (crawls into ore pockets and the doors into secret rooms) were bored as
-- r4.5 balls, which on 4-stud voxels came out too tight to walk through, and the later
-- wall fixes could close a door off. Runs on every server start, straight on the real
-- terrain (the bake included): re-bores each squeeze as a flat-floored passage 8 wide
-- and 9 tall, and clears each secret room again. Passes by any plug between zones, so
-- it never opens a way round a seal.
function Caves.openSqueezes(terrain: Terrain, network: any): number
	local W, H = 10, 10
	local plugs = network.plugs or {}
	local function nearPlug(q: Vector3): boolean
		for _, gate in network.barriers or {} do
			if (gate.pos - q).Magnitude < gate.r + 7 then return true end
		end
		for _, pt in plugs do
			if (pt.pos - q).Magnitude < pt.r + 7 then
				return true
			end
		end
		return false
	end
	local count = 0
	local function bore(a: Vector3, b: Vector3, r: number)
		local d = b - a
		local len = d.Magnitude
		if len < 0.1 then
			return
		end
		local steps = math.max(1, math.ceil(len / 2))
		for k = 0, steps do
			local q = a:Lerp(b, k / steps)
			if not nearPlug(q) then
				local mid = q + Vector3.new(0, H / 2 - r + 0.5, 0)
				if math.abs(d.Unit.Y) > 0.8 then
					terrain:FillBall(mid, W / 2 + 0.5, Enum.Material.Air)
				else
					local flat = Vector3.new(d.X, 0, d.Z).Unit
					terrain:FillBlock(CFrame.lookAt(mid, mid + flat), Vector3.new(W, H, 3), Enum.Material.Air)
				end
			end
		end
		count += 1
	end
	for _, t in network.tunnels or {} do
		if t.kind == "crawl" then
			for i = 1, #t.points - 1 do
				local a, b = t.points[i], t.points[i + 1]
				if i == #t.points - 1 then
					b += (b - a).Unit * 5 -- on into the pocket or room
				end
				bore(a, b, t.r)
			end
		end
	end
	-- Only surface halls start three studs above a marked entrance. Follow their
	-- original centerlines, never connecting unrelated tunnels across a seal.
	for _, tunnel in network.tunnels or {} do
		local exit = tunnel.kind == "exit"
		local mouth = false
		if tunnel.kind == "hall" then
			for _, entrance in network.entrances or {} do
				if (tunnel.points[1]-entrance.pos).Magnitude < 4 then mouth = true break end
			end
		end
		if mouth or exit then
			local path = samples(tunnel.points)
			local radius = math.min(tunnel.r - 0.5, 8)
			for i = 1, math.min(45,#path) do
				local at = path[if exit then #path-i+1 else i]
				if not nearPlug(at) then
					terrain:FillBall(at, radius, Enum.Material.Air)
					if i == 1 then
						terrain:FillCylinder(CFrame.new(at+Vector3.yAxis*6),12,radius,Enum.Material.Air)
					end
				end
			end
			count += 1
		end
	end
	for _, room in network.secretRooms or {} do
		local doorway = room.parent
		local branch = doorway and doorway.parent
		if branch and branch.kind == "branch" then
			for i = 2,#branch.points do
				bore(branch.points[i-1],branch.points[i],branch.r)
			end
			-- At sharp bends the inside of a voxel can survive a rotated block.
			for _, at in samples(branch.points) do
				if not nearPlug(at) then terrain:FillBall(at, branch.r, Enum.Material.Air) end
			end
		end
		local cf = CFrame.lookAt(room.pos, room.pos + room.facing)
		terrain:FillBlock(cf, Vector3.new(room.size.Z, room.size.Y, room.size.X), Enum.Material.Air)
		-- Overlap the room by two voxels instead of leaving a thin lip at the threshold.
		local threshold = room.pos - room.facing*(room.size.X/2) - Vector3.yAxis*(room.size.Y/2-CRAWL_R)
		bore(threshold-room.facing*8,threshold+room.facing*8,CRAWL_R)
	end
	return count
end

-- Carves everything at once, in an order where nothing undoes anything else:
-- 1. rock shells round every deep tunnel, chamber, room and ravine, 2. hollow the
-- chambers, 3. lay their flat floors, 4. bore every tunnel (through those floors
-- where a tunnel leads on), 5. the secret rooms, 6. flood the ravines and their shafts.
function Caves.carveAll(terrain: Terrain, result: Result)
	-- Solid rock from the bottom of the sea floor down past the deepest lair, under the
	-- whole network, so a cave never has a thin, lumpy shell for a floor.
	local lo, hi = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
	for _, t in result.tunnels do
		for _, p in t.points do
			lo = Vector3.new(math.min(lo.X, p.X), 0, math.min(lo.Z, p.Z))
			hi = Vector3.new(math.max(hi.X, p.X), 0, math.max(hi.Z, p.Z))
		end
	end
	lo -= Vector3.new(160, 0, 160)
	hi += Vector3.new(160, 0, 160)
	local top = SEA_FLOOR - 6
	local CHUNK = 1024
	for x = lo.X, hi.X, CHUNK do
		for z = lo.Z, hi.Z, CHUNK do
			local w, d = math.min(CHUNK, hi.X - x), math.min(CHUNK, hi.Z - z)
			terrain:FillBlock(CFrame.new(x + w / 2, (top + BEDROCK_Y) / 2, z + d / 2), Vector3.new(w, top - BEDROCK_Y, d), M.Rock)
			task.wait()
		end
	end

	local all = {}
	for _, t in result.tunnels do
		table.insert(all, { pts = samples(t.points), r = t.r })
	end
	for n, t in all do
		for _, p in t.pts do
			shell(terrain, p, t.r)
		end
		if n % 4 == 0 then
			task.wait()
		end
	end
	for _, c in result.chambers do
		shell(terrain, c.pos + Vector3.new(0, c.r * 0.45, 0), c.r)
	end
	for _, l in result.lobes do
		shell(terrain, l.pos, l.r)
	end
	for _, room in result.secretRooms do
		local pad = room.size / 2 + Vector3.one * 6
		local region = Region3.new(room.pos - pad, room.pos + pad):ExpandToGrid(4)
		terrain:ReplaceMaterial(region, 4, M.Air, M.Rock)
		terrain:ReplaceMaterial(region, 4, M.Water, M.Rock)
	end
	-- Ravines: rock under the whole trench and round the shaft, so the water only
	-- ever touches rock, sand and the open sea.
	local ravineCuts = {}
	for _, rv in result.ravines do
		local d = rv.b - rv.a
		local n = math.max(1, math.floor(d.Magnitude / 16))
		for k = 0, n do
			local p = rv.a:Lerp(rv.b, k / n)
			local width = 18 + math.sin(k * 1.3) * 5 + rng:NextNumber(-2, 2)
			local depth = 14 + math.sin(k * 0.7 + 1) * 4
			table.insert(ravineCuts, { cf = CFrame.lookAt(p, p + d) * CFrame.new(0, -depth / 2 + 6, 0), size = Vector3.new(width, depth + 12, 20) })
			local below = Vector3.new(p.X, SEA_FLOOR - 6 - depth, p.Z)
			terrain:ReplaceMaterial(Region3.new(below - Vector3.new(16, 14, 16), below + Vector3.new(16, 8, 16)):ExpandToGrid(4), 4, M.Air, M.Rock)
		end
		if rv.shaft then
			local top = SEA_FLOOR - 6
			local mid = Vector3.new(rv.shaft.X, (rv.shaft.Y + top) / 2, rv.shaft.Z)
			terrain:ReplaceMaterial(Region3.new(mid - Vector3.new(14, (top - rv.shaft.Y) / 2 + 4, 14), mid + Vector3.new(14, (top - rv.shaft.Y) / 2, 14)):ExpandToGrid(4), 4, M.Air, M.Rock)
		end
	end
	task.wait()

	for _, c in result.chambers do
		terrain:FillBall(c.pos + Vector3.new(0, c.r * 0.45, 0), c.r, M.Air)
	end
	for _, l in result.lobes do
		terrain:FillBall(l.pos, l.r, M.Air)
	end
	for _, c in result.chambers do
		terrain:FillCylinder(CFrame.new(c.pos - Vector3.new(0, 3, 0)), 6, c.r * 0.95, M.Rock)
	end
	-- Pillars from floor to roof, a little thicker at the ends.
	for _, p in result.pillars do
		terrain:FillCylinder(CFrame.new(p.pos + Vector3.new(0, p.height / 2, 0)), p.height, p.r, M.Rock)
		terrain:FillBall(p.pos + Vector3.new(0, 1, 0), p.r * 1.6, M.Rock)
		terrain:FillBall(p.pos + Vector3.new(0, p.height - 2, 0), p.r * 1.5, M.Rock)
	end
	for n, t in all do
		for _, p in t.pts do
			terrain:FillBall(p, t.r, M.Air)
		end
		if n % 4 == 0 then
			task.wait()
		end
	end
	for _, room in result.secretRooms do
		local cf = CFrame.lookAt(room.pos, room.pos + room.facing)
		terrain:FillBlock(cf, Vector3.new(room.size.Z, room.size.Y, room.size.X), M.Air)
		terrain:FillBlock(cf - Vector3.new(0, room.size.Y / 2 + 1, 0), Vector3.new(room.size.Z, 2, room.size.X), M.Slate)
	end
	-- Thin walls between tunnels that pass close (see Caves.fixWindows).
	for _, w in result.windowFills or {} do
		terrain:FillBall(w.pos, w.r, M.Rock)
	end
	for _, w in result.windowOpens or {} do
		terrain:FillBall(w.pos, w.r, M.Air)
	end
	-- Rock slabs between bits of cave in different zones that the gap fixer couldn't part.
	for _, pt in result.plugs or {} do
		terrain:FillCylinder(CFrame.lookAt(pt.pos, pt.pos + pt.dir) * CFrame.Angles(-math.pi / 2, 0, 0), WALL, pt.r, M.Rock)
	end
	-- Roofs back over tunnels that ran too close under the ground (see Caves.build).
	for _, rf in result.roofs or {} do
		local skin = math.min(3, rf.y1 - rf.y0)
		local rockH = rf.y1 - skin - rf.y0
		if rockH > 0.5 then
			terrain:FillCylinder(CFrame.new(rf.x, rf.y0 + rockH / 2, rf.z), rockH, rf.r, M.Rock)
		end
		terrain:FillCylinder(CFrame.new(rf.x, rf.y1 - skin / 2, rf.z), skin, rf.r, rf.top)
	end

	Caves.paint(terrain, result)

	-- The ravines are open to the sea: a flat-floored trench with ragged walls, and a
	-- water shaft from the end of the climbing hall up into it.
	for _, cut in ravineCuts do
		terrain:FillBlock(cut.cf, cut.size, M.Water)
	end
	-- Waterfall shafts: a column of water you swim up to the surface.
	for _, sh in result.shafts do
		if sh.kind == "waterfall" then
			local h = sh.top.Y - sh.bottom.Y
			terrain:FillCylinder(CFrame.new(sh.bottom + Vector3.new(0, h / 2 + 1, 0)), h - 2, sh.r - 0.5, M.Water)
		end
	end
	for _, rv in result.ravines do
		if rv.shaft then
			-- Right up through the trench floor into the open sea, so it always opens.
			local top = SEA_FLOOR + 6
			local bottom = rv.shaft.Y + BRANCH_R
			terrain:FillCylinder(CFrame.new(rv.shaft.X, (top + bottom) / 2, rv.shaft.Z), top - bottom, BRANCH_R + 1, M.Water)
		end
	end
end

-- Gives the cave walls some character by depth, only recolouring rock that's already
-- there (never adding or removing any, so nothing gets blocked):
--   * upper caves: mossy, grassy paths along the floor;
--   * lower caves: mud floors and sandstone bands in the walls;
--   * deep down: dark basalt walls with glowing lava veins running through them.
function Caves.paint(terrain: Terrain, result: Result)
	local prng = Random.new(777)
	local function patch(at: Vector3, size: Vector3, from: { Enum.Material }, to: Enum.Material)
		local region = Region3.new(at - size / 2, at + size / 2):ExpandToGrid(4)
		for _, m in from do
			terrain:ReplaceMaterial(region, 4, m, to)
		end
	end
	local WALLS = { M.Rock, M.Slate, M.Sandstone, M.Ground, M.Basalt, M.Limestone }
	result.veins = {}
	for n, t in result.tunnels do
		local s = samples(t.points)
		for i = 1, #s, 4 do
			local p = s[i]
			local ahead = s[math.min(#s, i + 1)] - s[math.max(1, i - 1)]
			local flat = Vector3.new(ahead.X, 0, ahead.Z)
			local side = if flat.Magnitude > 0.01 then Vector3.new(-flat.Z, 0, flat.X).Unit else Vector3.xAxis
			local floorAt = p - Vector3.new(0, t.r - 0.5, 0)
			if p.Y > -40 then
				-- Upper caves: a grassy, mossy path down the middle of the floor.
				if prng:NextNumber() < 0.7 then
					patch(floorAt, Vector3.new(t.r * 1.1, 4, t.r * 1.1), WALLS, if prng:NextNumber() < 0.6 then M.Grass else M.Ground)
				end
			elseif p.Y > -120 then
				if prng:NextNumber() < 0.5 then
					patch(floorAt, Vector3.new(t.r * 1.2, 4, t.r * 1.2), WALLS, M.Mud)
				end
				if prng:NextNumber() < 0.25 then
					local dir = if prng:NextNumber() < 0.5 then 1 else -1
					patch(p + side * dir * t.r + Vector3.new(0, prng:NextNumber(-2, 3), 0), Vector3.new(6, 3, 6), WALLS, M.Sandstone)
				end
			else
				-- Deep: basalt walls, and a lava vein climbing the wall now and then.
				if prng:NextNumber() < 0.6 then
					patch(floorAt, Vector3.new(t.r * 1.3, 4, t.r * 1.3), { M.Rock, M.Slate }, M.Basalt)
				end
				if prng:NextNumber() < 0.3 then
					local dir = if prng:NextNumber() < 0.5 then 1 else -1
					local start = p + side * dir * (t.r + 0.5) - Vector3.new(0, t.r * 0.5, 0)
					local step = Vector3.new(prng:NextNumber(-3, 3), 3.5, prng:NextNumber(-3, 3))
					local count = prng:NextInteger(3, 5)
					for k = 0, count do
						patch(start + step * k, Vector3.new(4, 4, 4), { M.Rock, M.Slate, M.Basalt }, M.CrackedLava)
					end
					-- A warm glow off the vein (WorldBuilder lights it), pulled into the tunnel.
					table.insert(result.veins, (start + step * (count / 2)) - side * dir * 2.5)
				end
			end
		end
		if n % 6 == 0 then
			task.wait()
		end
	end
end

-- Studio self-test: checks every tunnel's centre line is open (air, or water in the
-- ravine shafts). PathfindingService isn't used: it reports false blocks in
-- deep terrain caves that walk fine.
function Caves.verify(terrain: Terrain, result: Result)
	local solid, total = 0, 0
	local blocked = {} -- where the walkable paths are solid rock, to go and look
	-- The walk from the first island's entrance down to its root and on to the
	-- middle island, as "x,y,z;..." so a test client (and /tp route) can walk it.
	local route = {}
	for i = 1, math.min(3, #result.paths) do
		for _, p in samples(result.paths[i]) do
			table.insert(route, p)
		end
	end
	for _, p in samples(result.spoke or {}) do
		table.insert(route, p)
	end
	local parts = {}
	for i = 1, #route, 4 do
		local p = route[i]
		table.insert(parts, string.format("%d,%d,%d", p.X, p.Y, p.Z))
	end
	workspace:SetAttribute("CaveRoute", table.concat(parts, ";"))
	for n, path in result.paths do
		for _, p in samples(path) do
			total += 1
			local region = Region3.new(p - Vector3.one * 2, p + Vector3.one * 2):ExpandToGrid(4)
			local mats, occ = terrain:ReadVoxels(region, 4)
			if mats[1][1][1] ~= M.Air and mats[1][1][1] ~= M.Water and occ[1][1][1] > 0.5 then
				solid += 1
				if solid <= 40 then
					table.insert(blocked, string.format("%d,%d,%d", p.X, p.Y, p.Z))
				end
			end
		end
		if n % 4 == 0 then
			task.wait()
		end
	end
	local summary = string.format(
		"solid samples %d of %d | %d tunnels, %d pockets, %d secret rooms, %d ravines, %d landmark exits, %d barriers, %d shafts, %d crystal caves",
		solid,
		total,
		#result.tunnels,
		#result.pockets,
		#result.secretRooms,
		#result.ravines,
		#result.exits,
		#result.barriers,
		#result.shafts,
		#result.crystalCaves
	)
	workspace:SetAttribute("CaveCheck", summary)
	workspace:SetAttribute("CaveBlocked", table.concat(blocked, ";"))
	print("[Caves] " .. summary)
end

return Caves
