-- WorldBake: the map is baked once and saved in the place, so a server never has to
-- raise the islands or carve the caves again. Everything made of terrain (islands, sea
-- floor, caves, grottos, terrain landmarks) loads with the place; the server only lays
-- the parts (trees, ores, props, NPCs) on top, which is quick.
--
-- How a bake is made (Studio only):
--   In edit mode, run the command shown above WorldBake.bakeInStudio below, then save
--   the place. (install() is for a TerrainRegion bake pasted in from elsewhere.)
-- Bump VERSION whenever terrain code changes, so the old bake is ignored until re-baked.
local WorldBake = {}

local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

WorldBake.VERSION = 16

local real = workspace.Terrain

local function bakeFolder(): Instance?
	return ServerStorage:FindFirstChild("WorldBake")
end

WorldBake.baked = real:GetAttribute("BakeVersion") == WorldBake.VERSION
	and bakeFolder() ~= nil
	and (bakeFolder() :: Instance):GetAttribute("Version") == WorldBake.VERSION

-- Calls that change terrain voxels. While the map is baked, the world builder's calls
-- to these do nothing (the voxels are already there); everything else goes through.
local WRITES = {
	Clear = true,
	FillBall = true,
	FillBlock = true,
	FillCylinder = true,
	FillWedge = true,
	FillRegion = true,
	ReplaceMaterial = true,
	WriteVoxels = true,
	PasteRegion = true,
}

-- Stands in for workspace.Terrain in world-building code.
WorldBake.terrain = setmetatable({}, {
	__index = function(_, key)
		local v = (real :: any)[key]
		if typeof(v) == "function" then
			return function(_, ...)
				if WorldBake.baked and WRITES[key] then
					return nil
				end
				return v(real, ...)
			end
		end
		return v
	end,
	__newindex = function(_, key, value)
		(real :: any)[key] = value
	end,
}) :: any

-- Encodes a table of plain values, Vector3s and CFrames (shared and nested tables kept)
-- as JSON, and back again.
local function encode(root: any): string
	local ids, list = {}, {}
	local function enc(v: any): any
		local t = typeof(v)
		if t == "Vector3" then
			return { v = { v.X, v.Y, v.Z } }
		elseif t == "CFrame" then
			return { c = { v:GetComponents() } }
		elseif t == "table" then
			if not ids[v] then
				local id = #list + 1
				ids[v] = id
				list[id] = false
				local pairs_ = {}
				for k, x in v do
					table.insert(pairs_, { enc(k), enc(x) })
				end
				list[id] = pairs_
			end
			return { r = ids[v] }
		elseif t == "number" or t == "string" or t == "boolean" then
			return { p = v }
		end
		return { p = tostring(v) }
	end
	local top = enc(root)
	return HttpService:JSONEncode({ top = top, list = list })
end

local function decode(s: string): any
	local data = HttpService:JSONDecode(s)
	local made = {}
	for id in data.list do
		made[id] = {}
	end
	local function dec(v: any): any
		if v.v then
			return Vector3.new(v.v[1], v.v[2], v.v[3])
		elseif v.c then
			return CFrame.new(table.unpack(v.c))
		elseif v.r then
			return made[v.r]
		end
		return v.p
	end
	for id, pairs_ in data.list do
		local t = made[id]
		for _, kv in pairs_ do
			t[dec(kv[1])] = dec(kv[2])
		end
	end
	return dec(data.top)
end

local CHUNK = 150000

-- The cave network saved with the bake (the result of Caves.build).
function WorldBake.loadNetwork(): any
	local f = bakeFolder() :: Instance
	local parts = {}
	local n = f:GetAttribute("Chunks") or 0
	for i = 1, n do
		table.insert(parts, (f:FindFirstChild("Network" .. i) :: StringValue).Value)
	end
	return decode(table.concat(parts))
end

-- Extras: things worked out from the baked terrain alone, made once in Studio and kept
-- in ServerStorage.WorldBake.Extras so a new server just copies them instead of
-- raycasting the whole map again (about 26 seconds saved on a Studio PC):
--   MapLand  the minimap's Land values (Minimap.writeLand)
--   Seabed   the sea-floor dressing: coral, kelp, sea grass, shells, fish schools
-- Returns nil when there are none for this bake version (the server then makes them).
function WorldBake.extra(name: string): Instance?
	if not WorldBake.baked then
		return nil
	end
	local f = bakeFolder()
	local extras = f and f:FindFirstChild("Extras")
	if extras and extras:GetAttribute("Version") == WorldBake.VERSION then
		return extras:FindFirstChild(name)
	end
	return nil
end

-- Makes the Extras for the current bake. Runs at the end of bakeInStudio; to add them
-- to a place that is already baked, run in EDIT mode, then save the place:
--   local s = game.ServerScriptService.Server:Clone() s.Parent = game.ServerStorage require(s.WorldBake).bakeExtras() s:Destroy()
function WorldBake.bakeExtras()
	assert(not game:GetService("RunService"):IsRunning(), "stop the game first: bake in edit mode")
	local f = assert(bakeFolder(), "bake the map first (bakeInStudio)")
	assert(real:GetAttribute("BakeVersion") == WorldBake.VERSION, "the map's bake is out of date: run bakeInStudio")
	WorldBake.baked = true -- terrain writes do nothing while the extras are made
	local t0 = os.clock()
	local old = f:FindFirstChild("Extras")
	if old then
		old:Destroy()
	end
	local extras = Instance.new("Folder")
	extras.Name = "Extras"
	local islands = require(script.Parent.WorldBuilder).Islands
	local land = Instance.new("Folder")
	land.Name = "MapLand"
	require(script.Parent.Minimap).writeLand(land, islands)
	land.Parent = extras
	local stray = workspace:FindFirstChild("Seabed")
	if stray then
		stray:Destroy()
	end
	local bed = require(script.Parent.SeaFloor).dressOnly(islands)
	bed.Parent = extras
	extras:SetAttribute("Version", WorldBake.VERSION)
	extras.Parent = f
	print(string.format("[WorldBake] extras made in %.0fs: map %d values, sea floor %d pieces. Save the place", os.clock() - t0, #land:GetChildren(), #bed:GetDescendants()))
end

-- After a slow build in Studio: copies the terrain and the cave network into
-- ServerStorage.WorldBake, ready to be copied into the place.
-- lo, hi: the corners of the world in studs, to copy the terrain too (nil: network only).
function WorldBake.save(network: any, lo: Vector3?, hi: Vector3?)
	local old = bakeFolder()
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "WorldBake"
	local text = encode(network)
	local n = 0
	for i = 1, #text, CHUNK do
		n += 1
		local sv = Instance.new("StringValue")
		sv.Name = "Network" .. n
		sv.Value = string.sub(text, i, i + CHUNK - 1)
		sv.Parent = f
	end
	f:SetAttribute("Chunks", n)
	f:SetAttribute("Version", WorldBake.VERSION)
	local ok, err = true, nil
	if lo and hi then
		ok, err = pcall(function()
		local a = Vector3int16.new(math.floor(lo.X / 4), math.floor(lo.Y / 4), math.floor(lo.Z / 4))
		local b = Vector3int16.new(math.ceil(hi.X / 4), math.ceil(hi.Y / 4), math.ceil(hi.Z / 4))
		local region = real:CopyRegion(Region3int16.new(a, b))
		region.Name = "Terrain"
		region.Parent = f
	end)
	end
	f.Parent = ServerStorage
	print(string.format("[WorldBake] saved: network %d chars in %d parts, terrain %s", #text, n, if lo == nil then "already in place" elseif ok then "copied" else "FAILED: " .. tostring(err)))
end

-- Run from the command bar (edit mode) after pasting ServerStorage.WorldBake: writes the
-- baked terrain into the place and marks it baked. Then save the place.
function WorldBake.install()
	local f = assert(bakeFolder(), "paste ServerStorage.WorldBake first")
	local region = f:FindFirstChild("Terrain") :: TerrainRegion
	assert(region, "WorldBake has no Terrain region")
	real:Clear()
	real:PasteRegion(region, region.ExtentsMin, true)
	real:SetAttribute("BakeVersion", f:GetAttribute("Version"))
	-- The region is big and the terrain now holds it: keep only the network text.
	region:Destroy()
	print("[WorldBake] installed version " .. tostring(f:GetAttribute("Version")) .. ": save the place")
end

-- The easy way to bake: run from the command bar in EDIT mode (not while playing). The
-- command bar keeps modules it has required before, so bake from a fresh copy:
--   local s = game.ServerScriptService.Server:Clone() s.Parent = game.ServerStorage require(s.WorldBake).bakeInStudio() s:Destroy()
-- Builds the islands, sea floor and caves straight into the place's terrain, saves the
-- cave network beside it, and removes everything else the build made. Then save the place.
function WorldBake.bakeInStudio()
	assert(not game:GetService("RunService"):IsRunning(), "stop the game first: bake in edit mode")
	local t0 = os.clock()
	WorldBake.baked = false
	local services = { workspace, game:GetService("Lighting"), game:GetService("ReplicatedStorage"), ServerStorage }
	local before = {}
	for _, s in services do
		for _, c in s:GetChildren() do
			before[c] = true
		end
	end
	local attrs = workspace:GetAttributes()
	-- The build clears the template's baseplate and spawn: keep them safe meanwhile.
	local hold = {}
	for _, c in workspace:GetChildren() do
		if c.Name == "Baseplate" or c:IsA("SpawnLocation") or c.Name == "TestGround" then
			hold[c] = c.Parent
			c.Parent = nil
		end
	end
	local old = bakeFolder()
	if old then
		old:Destroy()
	end
	local ok, err = pcall(function()
		require(script.Parent.WorldBuilder).build(true)
	end)
	for _, s in services do
		for _, c in s:GetChildren() do
			if not before[c] and c.Name ~= "WorldBake" and c ~= workspace.Terrain and c ~= workspace.CurrentCamera then
				c:Destroy()
			end
		end
	end
	for c, parent in hold do
		c.Parent = parent
	end
	for name in workspace:GetAttributes() do
		if attrs[name] == nil then
			workspace:SetAttribute(name, nil)
		end
	end
	if not ok then
		warn("[WorldBake] build failed: " .. tostring(err))
		return
	end
	real:SetAttribute("BakeVersion", WorldBake.VERSION)
	WorldBake.baked = true
	local okExtras, errExtras = pcall(WorldBake.bakeExtras)
	if not okExtras then
		warn("[WorldBake] extras failed (servers will make them instead): " .. tostring(errExtras))
	end
	print(string.format("[WorldBake] baked version %d in %.0fs: save the place", WorldBake.VERSION, os.clock() - t0))
end

return WorldBake
