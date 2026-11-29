--!strict
-- The last pass over the built world: everything is checked against the ground it
-- ends up on. The terrain keeps changing while the world is built (caves, shafts,
-- the sea floor and the grottos all carve after things are placed), so landmarks,
-- camps and props could be left hovering, and plants could end up buried. This
-- looks under each one and sets it back down on the ground.
--
-- WorldSettle.run(fix) returns a short report; with fix false it only measures (handy
-- from the command bar: require(game.ServerScriptService.Server.WorldSettle).run(false)).
local WorldSettle = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = true

-- The ground under (x, z), looking down from y.
local function groundBelow(x: number, y: number, z: number, reach: number): number?
	local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -reach, 0), params)
	return hit and hit.Position.Y
end

-- What sort of thing a model is, which decides how it should sit.
--   big:   landmarks, camps, outposts, stalls: only lifted down when hovering
--   prop:  trees, rocks, bushes, decor: down when hovering, up when buried
local FOLDERS = {
	{ name = "Landmarks", kind = "big" },
	{ name = "Camps", kind = "big" },
	{ name = "Outposts", kind = "big" },
	{ name = "Grottos", kind = "big" },
	{ name = "Scenes", kind = "big" },
	{ name = "Wanderers", kind = "big" },
	{ name = "CaveExits", kind = "skip" },
	{ name = "Nodes", kind = "prop" },
	{ name = "Decor", kind = "prop" },
}

type Result = { name: string, gap: number, at: Vector3 }

-- Only plants get lifted when they're sunk: rocks and ores are meant to sit half
-- buried, trees have roots.
local PLANTS = { Bush = true, CropPatch = true, WildCarrots = true, WildPotatoes = true, WildMelons = true, SlimePool = false }

-- Sample the ground across a footprint: the gap under the model's bottom at each
-- point. Returns the smallest and largest gaps over points that found ground.
local function gaps(cf: CFrame, size: Vector3): (number?, number?, number)
	local bottom = cf.Position.Y - size.Y / 2
	local top = cf.Position.Y + size.Y / 2
	local lo, hi, n = nil, nil, 0
	local hx, hz = size.X / 2 * 0.7, size.Z / 2 * 0.7
	for _, o in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local p = cf:PointToWorldSpace(Vector3.new(o[1] * hx, 0, o[2] * hz))
		local g = groundBelow(p.X, top + 1, p.Z, size.Y + 60)
		if g then
			local gap = bottom - g
			lo = if lo then math.min(lo, gap) else gap
			hi = if hi then math.max(hi, gap) else gap
			n += 1
		end
	end
	return lo, hi, n
end

local function settleModel(m: PVInstance, kind: string, fix: boolean, floating: { Result }, buried: { Result })
	local cf, size
	if m:IsA("Model") then
		cf, size = m:GetBoundingBox()
	elseif m:IsA("BasePart") then
		cf, size = m.CFrame, m.Size
		-- A rotated part: use its world-aligned extent.
		local ex = m.ExtentsSize
		size = ex
		cf = CFrame.new(m.Position)
	else
		return
	end
	if size.Magnitude < 0.5 or size.Magnitude > 400 then
		return
	end
	local lo, hi, n = gaps(cf, size)
	if not lo or not hi or n == 0 then
		return
	end
	-- Hovering: even the lowest point under it has a gap. Set it down so its lowest
	-- foot just sinks in.
	if lo > 0.8 and lo < 40 then
		table.insert(floating, { name = m:GetFullName(), gap = lo, at = cf.Position })
		if fix then
			local sink = if kind == "big" then 0.6 else math.min(0.4, size.Y * 0.08)
			m:PivotTo(m:GetPivot() - Vector3.new(0, lo + sink, 0))
		end
		return
	end
	-- Buried: plants and props whose bottom is well under the ground everywhere.
	if kind == "prop" and (PLANTS[m.Name] or m:IsA("BasePart") or m.Name == "DecorPiece") then
		local deep = -hi -- how far under the ground even its highest point's foot is
		local allowed = math.max(0.5, math.min(1.5, size.Y * 0.2))
		if deep > allowed and deep < size.Y * 0.9 then
			table.insert(buried, { name = m:GetFullName(), gap = -deep, at = cf.Position })
			if fix then
				m:PivotTo(m:GetPivot() + Vector3.new(0, deep - allowed * 0.5, 0))
			end
		end
	end
end

-- Decor is loose parts (a flower is a stem and a head), so it's settled in little
-- clumps: every part within a 3-stud cell moves together, judged by its lowest part.
local function settleDecor(folder: Instance, fix: boolean, floating: { Result }, buried: { Result }): number
	local cells: { [string]: { BasePart } } = {}
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") and p.Position.Y > -8 then
			local k = math.floor(p.Position.X / 3) .. "," .. math.floor(p.Position.Z / 3)
			local list = cells[k]
			if not list then
				list = {}
				cells[k] = list
			end
			table.insert(list, p)
		end
	end
	local n = 0
	for _, list in cells do
		local bottom, top = math.huge, -math.huge
		local cx, cz = 0, 0
		for _, p in list do
			local half = p.ExtentsSize.Y / 2
			bottom = math.min(bottom, p.Position.Y - half)
			top = math.max(top, p.Position.Y + half)
			cx += p.Position.X
			cz += p.Position.Z
		end
		cx /= #list
		cz /= #list
		local g = groundBelow(cx, top + 1, cz, top - bottom + 40)
		if g then
			local gap = bottom - g
			local height = top - bottom
			local delta = 0
			if gap > 0.6 and gap < 40 then
				table.insert(floating, { name = "Decor clump", gap = gap, at = Vector3.new(cx, bottom, cz) })
				delta = -(gap + 0.1)
			elseif gap < -math.max(0.4, height * 0.35) then
				table.insert(buried, { name = "Decor clump", gap = gap, at = Vector3.new(cx, bottom, cz) })
				delta = -gap - 0.1
			end
			if fix and delta ~= 0 then
				for _, p in list do
					p.CFrame += Vector3.new(0, delta, 0)
				end
			end
		end
		n += 1
		if n % 300 == 0 then
			task.wait()
		end
	end
	return n
end

function WorldSettle.run(fix: boolean): string
	local floating: { Result } = {}
	local buried: { Result } = {}
	local count = 0
	local decor = workspace:FindFirstChild("Decor")
	if decor then
		count += settleDecor(decor, fix, floating, buried)
	end
	for _, f in FOLDERS do
		local folder = workspace:FindFirstChild(f.name)
		if folder and f.kind ~= "skip" and f.name ~= "Decor" then
			for _, m in folder:GetChildren() do
				if (m:IsA("Model") or m:IsA("BasePart")) and not (m:IsA("Model") and m:FindFirstChildOfClass("Humanoid")) then
					-- Things down in the caves sit on cave floors: leave them be.
					local pos = (m :: PVInstance):GetPivot().Position
					if pos.Y > -8 then
						settleModel(m :: PVInstance, f.kind, fix, floating, buried)
						count += 1
						if count % 200 == 0 then
							task.wait()
						end
					end
				end
			end
		end
	end
	table.sort(floating, function(a, b)
		return a.gap > b.gap
	end)
	-- Group the counts by name so the report says what kind of thing was off.
	local byName: { [string]: number } = {}
	for _, r in floating do
		local short = string.match(r.name, "[^%.]+$") or r.name
		byName[short] = (byName[short] or 0) + 1
	end
	table.sort(buried, function(a, b)
		return a.gap < b.gap
	end)
	local kinds = {}
	for k, v in byName do
		table.insert(kinds, k .. " " .. v)
	end
	local lines = { string.format("[World] settle: checked %d, %d were hovering, %d were buried%s. Hovering: %s", count, #floating, #buried, if fix then " (all set down)" else "", table.concat(kinds, ", ")) }
	for i = 1, math.min(6, #floating) do
		local r = floating[i]
		table.insert(lines, string.format("  hovering %.1f  %s  (%d, %d, %d)", r.gap, r.name, r.at.X, r.at.Y, r.at.Z))
	end
	for i = 1, math.min(6, #buried) do
		local r = buried[i]
		table.insert(lines, string.format("  buried %.1f  %s  (%d, %d, %d)", -r.gap, r.name, r.at.X, r.at.Y, r.at.Z))
	end
	local text = table.concat(lines, "\n")
	print(text)
	return text
end

-- The sea floor and stray water, measured over the whole map on a grid.
--   holes: spots where there's no floor under the sea at all (or only far down),
--          which is how you get under the map
--   pools: water sitting above sea level (a pond left on a hill by a carve)
function WorldSettle.water(extent: number, step: number?): string
	local s = step or 24
	local any = RaycastParams.new()
	any.FilterType = Enum.RaycastFilterType.Include
	any.FilterDescendantsInstances = { workspace.Terrain }
	any.IgnoreWater = false
	local holes, pools = {}, {}
	local n = 0
	for x = -extent, extent, s do
		for z = -extent, extent, s do
			-- From high up: a ray that starts inside solid ground never hits it.
			local floor = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), params)
			if not floor or floor.Position.Y < -210 then
				table.insert(holes, Vector3.new(x, if floor then floor.Position.Y else -999, z))
			end
			local top = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -298, 0), any)
			if top and top.Material == Enum.Material.Water and top.Position.Y > 1.5 then
				table.insert(pools, top.Position)
			end
			n += 1
			if n % 400 == 0 then
				task.wait()
			end
		end
	end
	local lines = { string.format("[World] water check: %d points, %d holes in the sea floor, %d spots of water above sea level", n, #holes, #pools) }
	for i = 1, math.min(8, #holes) do
		local p = holes[i]
		table.insert(lines, string.format("  hole (%d, %d, %d)", p.X, p.Y, p.Z))
	end
	for i = 1, math.min(8, #pools) do
		local p = pools[i]
		table.insert(lines, string.format("  pool (%d, %d, %d)", p.X, p.Y, p.Z))
	end
	local text = table.concat(lines, "\n")
	print(text)
	return text
end

return WorldSettle
