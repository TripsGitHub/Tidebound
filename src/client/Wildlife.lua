-- Little bits of life around you, client-side only so they cost the server nothing:
-- seagulls wheeling over the coast, fish leaping out of the sea, and butterflies
-- drifting over grass in the daytime. They only exist near the camera.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Wildlife = {}

local rng = Random.new()
local camera = workspace.CurrentCamera
local folder: Folder

local function part(parent: Instance, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = false

local function groundBelow(x: number, z: number): (Vector3?, Enum.Material?)
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), params)
	if hit then
		return hit.Position, hit.Material
	end
	return nil, nil
end

-- Seagulls ---------------------------------------------------------------------------
-- Gulls wheel in small flocks. Each flies a circle at a height worked out from what is
-- under the whole circle (hills, trees, buildings, cliffs), so none clip through a wall
-- or skim the ground; the height is checked again every few seconds as you build.
type Gull = { body: Part, wl: Part, wr: Part, centre: Vector3, radius: number, height: number, target: number, speed: number, phase: number }
local gulls: { Gull } = {}
local MAX_GULLS = 10
local CLEAR_MIN, CLEAR_MAX = 16, 28 -- studs above the highest thing under the circle
local SEA_LEVEL = 0

local skyParams = RaycastParams.new()
skyParams.FilterType = Enum.RaycastFilterType.Exclude
skyParams.IgnoreWater = true

-- The highest solid thing at (x, z): terrain, trees, rocks, buildings. Invisible
-- volumes (zones, barriers) are looked through.
local function topAt(x: number, z: number): number
	skyParams.FilterDescendantsInstances = { folder, Players.LocalPlayer.Character :: Instance }
	local from = Vector3.new(x, 500, z)
	for _ = 1, 5 do
		local hit = workspace:Raycast(from, Vector3.new(0, -1000, 0), skyParams)
		if not hit then
			return SEA_LEVEL
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") and inst.Transparency >= 0.95 and inst ~= workspace.Terrain then
			from = hit.Position - Vector3.new(0, 0.1, 0)
		else
			return math.max(hit.Position.Y, SEA_LEVEL)
		end
	end
	return SEA_LEVEL
end

-- The flying height for a circle: clear of the highest point under it and a ring
-- just outside it (wings and bobbing need room).
local function safeHeight(centre: Vector3, radius: number): number
	local top = topAt(centre.X, centre.Z)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		for _, r in { radius, radius + 6 } do
			top = math.max(top, topAt(centre.X + math.cos(a) * r, centre.Z + math.sin(a) * r))
		end
	end
	return top
end

-- A smooth oval part (a sphere mesh fills the part's box, so it can be any shape).
local function oval(parent: Instance, size: Vector3, color: Color3): Part
	local p = part(parent, size, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A gull: a smooth white body and head, orange beak, grey back, and two-part
-- wings (inner and outer, swept back, black tips) that bend as they flap.
local GULL_WHITE, GULL_GREY, GULL_TIP = Color3.fromRGB(246, 246, 242), Color3.fromRGB(176, 182, 190), Color3.fromRGB(46, 46, 50)
local function makeGull(centre: Vector3): Gull
	local m = Instance.new("Model")
	m.Name = "Gull"
	m.Parent = folder
	local body = oval(m, Vector3.new(0.7, 0.62, 1.7), GULL_WHITE)
	local head = oval(m, Vector3.new(0.5, 0.48, 0.58), GULL_WHITE)
	local beak = oval(m, Vector3.new(0.12, 0.12, 0.46), Color3.fromRGB(246, 176, 50))
	local back = oval(m, Vector3.new(0.52, 0.16, 1.2), GULL_GREY)
	local tail = oval(m, Vector3.new(0.5, 0.08, 0.7), GULL_GREY)
	local parts: { [string]: BasePart } = { head = head, beak = beak, back = back, tail = tail }
	for _, side in { "L", "R" } do
		parts["in" .. side] = oval(m, Vector3.new(1.4, 0.1, 0.78), GULL_GREY)
		parts["out" .. side] = oval(m, Vector3.new(1.4, 0.09, 0.58), GULL_GREY)
		parts["tip" .. side] = oval(m, Vector3.new(0.6, 0.08, 0.42), GULL_TIP)
	end
	local radius = rng:NextNumber(22, 50)
	local h = safeHeight(centre, radius) + rng:NextNumber(CLEAR_MIN, CLEAR_MAX)
	local g = { body = body, wl = parts.inL, wr = parts.inR, centre = centre, radius = radius, height = h, target = h, speed = rng:NextNumber(0.25, 0.4) * (if rng:NextNumber() < 0.5 then -1 else 1), phase = rng:NextNumber(0, math.pi * 2) }
	;(g :: any).parts = parts
	;(g :: any).clear = h - safeHeight(centre, radius)
	return g
end

local function stepGull(g: Gull, t: number)
	local a = g.phase + t * g.speed
	-- Ease toward the latest safe height (it rises over a new wall within a second or two).
	g.height += (g.target - g.height) * (if g.target > g.height then 0.05 else 0.01)
	local pos = Vector3.new(g.centre.X, 0, g.centre.Z) + Vector3.new(math.cos(a) * g.radius, g.height + math.sin(t * 0.7 + g.phase) * 2.5, math.sin(a) * g.radius)
	local dir = Vector3.new(-math.sin(a), 0, math.cos(a)) * math.sign(g.speed)
	local bank = CFrame.Angles(0, 0, -0.35 * math.sign(g.speed))
	local cf = CFrame.lookAt(pos, pos + dir) * bank
	-- Mostly gliding, with a few flaps now and then; the outer wing lags the inner.
	local flapping = math.sin(t * 0.5 + g.phase) > 0.3
	local flap = if flapping then math.sin(t * 9 + g.phase) * 0.55 else 0.08
	local lag = if flapping then math.sin(t * 9 + g.phase - 0.7) * 0.45 else -0.06
	local p = (g :: any).parts
	g.body.CFrame = cf
	p.head.CFrame = cf * CFrame.new(0, 0.28, -0.85)
	p.beak.CFrame = cf * CFrame.new(0, 0.24, -1.25) * CFrame.Angles(math.rad(-8), 0, 0)
	p.back.CFrame = cf * CFrame.new(0, 0.26, 0.1)
	p.tail.CFrame = cf * CFrame.new(0, 0.1, 1.05) * CFrame.Angles(math.rad(8), 0, 0)
	for _, side in { -1, 1 } do
		local k = if side < 0 then "L" else "R"
		local shoulder = cf * CFrame.new(side * 0.25, 0.18, -0.1) * CFrame.Angles(0, side * math.rad(-10), side * -flap)
		local inner = shoulder * CFrame.new(side * 0.65, 0, 0)
		p["in" .. k].CFrame = inner
		local elbow = shoulder * CFrame.new(side * 1.3, 0, 0.05) * CFrame.Angles(0, side * math.rad(-22), side * -lag)
		p["out" .. k].CFrame = elbow * CFrame.new(side * 0.62, 0, 0.1)
		p["tip" .. k].CFrame = elbow * CFrame.new(side * 1.45, 0, 0.2)
	end
end

-- Leaping fish ----------------------------------------------------------------------
local function leap(at: Vector3)
	local fish = part(folder, Vector3.new(1.4, 0.5, 0.35), Color3.fromRGB(120, 170, 200))
	fish.Shape = Enum.PartType.Ball
	local dir = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.xAxis
	local dur = rng:NextNumber(0.7, 1.0)
	local len = rng:NextNumber(4, 7)
	local h = rng:NextNumber(2, 3.5)
	local t0 = os.clock()
	local splash = Instance.new("Attachment")
	splash.Parent = workspace.Terrain
	splash.WorldPosition = at
	local drops = Instance.new("ParticleEmitter")
	drops.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	drops.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
	drops.Size = NumberSequence.new(0.3, 0)
	drops.Lifetime = NumberRange.new(0.4, 0.6)
	drops.Speed = NumberRange.new(4, 7)
	drops.SpreadAngle = Vector2.new(35, 35)
	drops.Acceleration = Vector3.new(0, -20, 0)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Rate = 0
	drops.Parent = splash
	drops:Emit(8)
	task.spawn(function()
		while os.clock() - t0 < dur do
			local k = (os.clock() - t0) / dur
			local p = at + dir * len * k + Vector3.new(0, math.sin(k * math.pi) * h, 0)
			local tangent = dir * len + Vector3.new(0, math.cos(k * math.pi) * h * math.pi, 0)
			fish.CFrame = CFrame.lookAt(p, p + tangent) * CFrame.Angles(0, math.pi / 2, 0)
			task.wait()
		end
		splash.WorldPosition = at + dir * len
		drops:Emit(10)
		fish:Destroy()
		task.wait(1)
		splash:Destroy()
	end)
end

-- Butterflies -----------------------------------------------------------------------
type Fly = { a: Part, b: Part, home: Vector3, phase: number }
local flies: { Fly } = {}
local FLY_COLOURS = { Color3.fromRGB(255, 200, 60), Color3.fromRGB(250, 130, 60), Color3.fromRGB(140, 190, 255), Color3.fromRGB(255, 255, 255) }

local function makeFly(home: Vector3): Fly
	local c = FLY_COLOURS[rng:NextInteger(1, #FLY_COLOURS)]
	local a = part(folder, Vector3.new(0.5, 0.05, 0.45), c, Enum.Material.Neon)
	local b = part(folder, Vector3.new(0.5, 0.05, 0.45), c, Enum.Material.Neon)
	return { a = a, b = b, home = home, phase = rng:NextNumber(0, 20) }
end

local function stepFly(f: Fly, t: number)
	local tt = t * 0.6 + f.phase
	local pos = f.home + Vector3.new(math.sin(tt * 1.3) * 4 + math.sin(tt * 0.4) * 3, 1.6 + math.sin(tt * 2.1) * 0.8, math.cos(tt * 1.1) * 4)
	local flap = math.sin(t * 18 + f.phase) * 0.9
	local cf = CFrame.lookAt(pos, pos + Vector3.new(math.cos(tt * 1.3), 0, -math.sin(tt * 1.1)))
	f.a.CFrame = cf * CFrame.Angles(0, 0, flap) * CFrame.new(-0.27, 0, 0)
	f.b.CFrame = cf * CFrame.Angles(0, 0, -flap) * CFrame.new(0.27, 0, 0)
end

-- Each streamed perch gets a small local rig only while the player is near.
local function songbird(perch: BasePart)
	local bird = Instance.new("Model")
	bird.Name = "Sunbird"
	local gold, amber, sea = Color3.fromRGB(255,207,68), Color3.fromRGB(237,120,47), Color3.fromRGB(34,125,129)
	local body = oval(bird, Vector3.new(0.46,0.44,0.61),gold)
	body.CFrame = CFrame.identity
	bird.PrimaryPart = body
	local function feather(size, cf, tint)
		local p = oval(bird,size,tint)
		p.CFrame = cf
		return p
	end
	local pos, rot = CFrame.new, CFrame.Angles
	feather(Vector3.one*0.39,pos(0,0.21,-0.19),gold)
	feather(Vector3.new(0.33,0.31,0.24),pos(0,-0.03,-0.215),Color3.fromRGB(255,239,184))
	feather(Vector3.new(0.25,0.09,0.45),pos(0,0.04,0.4)*rot(-0.22,0,0),sea)
	feather(Vector3.new(0.13,0.10,0.23),pos(0,0.18,-0.413),amber)
	local wings = {}
	for _,side in {-1,1} do
		feather(Vector3.one*0.066,pos(side*0.146,0.25,-0.305),Color3.fromRGB(35,30,27))
		feather(Vector3.new(0.08,0.085,0.15),pos(side*0.088,-0.225,-0.06),amber)
		wings[side] = feather(Vector3.new(0.12,0.29,0.46),pos(side*0.21,0,0),sea)
	end
	local song = Instance.new("ParticleEmitter")
	song.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	song.Enabled = false
	song.Color = ColorSequence.new(gold,Color3.fromRGB(255,251,208))
	song.Size = NumberSequence.new(0.15,0)
	song.Lifetime = NumberRange.new(0.55,1.05)
	song.Speed = NumberRange.new(0.6,1.35)
	song.SpreadAngle = Vector2.new(38,38)
	song.LightEmission = 0.8
	song.Parent = body
	bird.Parent = folder
	local phase, singing = math.random()*6, false
	return bird, function(t)
		local cycle = (t+phase)%6
		local hop = math.sin(math.pi*math.clamp((cycle%3-1.9)/0.72,0,1))
		local side = if cycle < 3 then 1 else -1
		local x = side*0.32*math.cos(math.pi*math.clamp((cycle%3-1.9)/0.72,0,1))
		local base = perch.CFrame * rot(0,math.pi/2,0)
		bird:PivotTo(base * pos(x,0.307+0.39*hop,0) * rot(0.09*math.sin(t*5),x*1.7+0.17*math.sin(t*3),0))
		for sign,wing in wings do
			local flap = hop*(0.95+0.63*math.sin(t*34))
			wing.CFrame = body.CFrame * pos(sign*0.205,0.1,0.05)*rot(0,0,sign*flap)*pos(0,-0.11,0)
		end
		local chirp = cycle%3 < 0.25
		if chirp and not singing then song:Emit(3) end
		singing = chirp
	end
end

function Wildlife.start()
	folder = Instance.new("Folder")
	folder.Name = "Wildlife"
	folder.Parent = camera
	local collection = game:GetService("CollectionService")
	local settings = require(script.Parent.Settings)
	local birds = {}
	local nextFish, nextCheck = os.clock() + 3, 0
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local focus = camera.Focus.Position
		for perch, rig in birds do
			if not perch:IsDescendantOf(workspace) or (focus-perch.Position).Magnitude > 100 or settings.get("lowDetail") then
				rig.model:Destroy()
				birds[perch] = nil
			else
				rig.step(t)
			end
		end
		local hour = Lighting.ClockTime
		local day = hour > 6 and hour < 19
		local outside = focus.Y > -4
		-- Every couple of seconds: refresh which creatures should be near you.
		if t > nextCheck then
			nextCheck = t + 2
			if not settings.get("lowDetail") then
				for _, perch in collection:GetTagged("TideboundPerch") do
					if not birds[perch] and perch:IsA("BasePart") and (focus-perch.Position).Magnitude < 90 then
						local model, step = songbird(perch)
						birds[perch] = {model=model,step=step}
						step(t)
					end
				end
			end
			-- Gulls circle the nearest coast: keep a small flock over you outside.
			for i = #gulls, 1, -1 do
				local g = gulls[i]
				if not outside or (Vector3.new(g.centre.X, 0, g.centre.Z) - Vector3.new(focus.X, 0, focus.Z)).Magnitude > 160 then
					g.body.Parent:Destroy()
					table.remove(gulls, i)
				end
			end
			if outside and day and #gulls < MAX_GULLS then
				-- A small flock of 2 to 4 sharing one patch of sky, each on its own circle.
				local c = focus + Vector3.new(rng:NextNumber(-70, 70), 0, rng:NextNumber(-70, 70))
				for _ = 1, math.min(rng:NextInteger(2, 4), MAX_GULLS - #gulls) do
					local o = Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-14, 14))
					table.insert(gulls, makeGull(Vector3.new(c.X + o.X, 0, c.Z + o.Z)))
				end
			end
			-- Re-check a couple of gulls' heights each time (new walls, trees, cliffs).
			for _ = 1, math.min(3, #gulls) do
				local g = gulls[rng:NextInteger(1, #gulls)]
				g.target = safeHeight(g.centre, g.radius) + (g :: any).clear
			end
			-- Butterflies over grass in the daytime.
			for i = #flies, 1, -1 do
				local f = flies[i]
				if not day or not outside or (f.home - focus).Magnitude > 70 then
					f.a:Destroy()
					f.b:Destroy()
					table.remove(flies, i)
				end
			end
			if day and outside and #flies < 6 then
				local x, z = focus.X + rng:NextNumber(-30, 30), focus.Z + rng:NextNumber(-30, 30)
				local pos, mat = groundBelow(x, z)
				if pos and (mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass) then
					table.insert(flies, makeFly(pos))
				end
			end
		end
		if t > nextFish and outside then
			nextFish = t + rng:NextNumber(2.5, 6)
			local x, z = focus.X + rng:NextNumber(-50, 50), focus.Z + rng:NextNumber(-50, 50)
			local pos, mat = groundBelow(x, z)
			if pos and mat == Enum.Material.Water then
				leap(Vector3.new(x, pos.Y - 0.3, z))
			end
		end
		for _, g in gulls do
			stepGull(g, t)
		end
		for _, f in flies do
			stepFly(f, t)
		end
	end)
	-- A fresh character (after dying) shouldn't keep old flocks hanging about.
	Players.LocalPlayer.CharacterAdded:Connect(function()
		nextCheck = 0
	end)
end

return Wildlife
