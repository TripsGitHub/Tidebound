-- World events: the only places the two best ores come from.
--   Eruption       every 15-25 minutes Ember Isle rumbles, smokes and blows. Obsidian
--                  Spires are thrown out of the crater and land on its slopes. A spire
--                  left alone cracks and sheds flakes, so it gives more the longer it
--                  stands (up to about three times), but it crumbles after 6 minutes.
--   Meteor shower  some nights a few meteors streak down, each onto a random point of
--                  interest (a landmark or outpost), shown on the minimap with a pulsing
--                  meteor icon. Each leaves a giant Moonstone Cluster that fades at dawn.
-- Event nodes are tagged Temporary, so Harvest destroys them instead of regrowing them.
-- Tune the amounts and timings in Config.Events. To try one in Studio, run in the
-- server command bar:
--   require(game.ServerScriptService.Server.Events).erupt()   (or .meteorShower())
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local WorldBuilder = require(script.Parent.WorldBuilder)
local Drops = require(script.Parent.Drops)

local Events = {}
local rng = Random.new()
local erupting = false

-- Loose bits that belong to an event node (obsidian flakes): not part of the node, so
-- they don't stretch its hit box, and nothing can target them.
local function debrisFolder(): Folder
	local f = workspace:FindFirstChild("EventDebris") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "EventDebris"
		f.Parent = workspace
	end
	return f :: Folder
end

-- Pins on the minimap (client Minimap.lua draws them): one Vector3Value each in
-- ReplicatedStorage.EventMarks, with Kind and Label attributes.
local function addMark(kind: string, at: Vector3, label: string): Vector3Value
	local folder = ReplicatedStorage:FindFirstChild("EventMarks")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "EventMarks"
		folder.Parent = ReplicatedStorage
	end
	local v = Instance.new("Vector3Value")
	v.Name = kind
	v.Value = at
	v:SetAttribute("Kind", kind)
	v:SetAttribute("Label", label)
	v.Parent = folder
	return v
end

local function island(name: string)
	for _, isl in WorldBuilder.Islands do
		if isl.name == name then
			return isl
		end
	end
	return nil
end

local function announce(text: string, kind: string)
	Remotes.Notify:FireAllClients(text, "good")
	Remotes.WorldEvent:FireAllClients(text, kind)
end

local function groundAt(x: number, z: number): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(Vector3.new(x, 500, z), Vector3.new(0, -800, 0), params)
end

-- Removes an event node later if it's still there and nobody broke it.
local function expire(model: Model, after: number, crumble: string?)
	task.delay(after, function()
		if model.Parent and not model:GetAttribute("Depleted") then
			if crumble then
				Remotes.WorldFx:FireAllClients("flake", model:GetPivot().Position + Vector3.new(0, 2, 0), crumble, 30)
			end
			model:Destroy()
		end
	end)
end

local function tag(model: Model?)
	if model then
		model:SetAttribute("Temporary", true)
	end
	return model
end

-- Hurts and shoves everyone near a blast.
local function blast(at: Vector3, radius: number, damage: number, push: number)
	for _, plr in Players:GetPlayers() do
		local character = plr.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local d = hrp.Position - at
			if d.Magnitude < radius then
				local t = 1 - d.Magnitude / radius
				hum:TakeDamage(damage * t)
				local dir = (d * Vector3.new(1, 0, 1)).Unit
				if dir ~= dir then
					dir = Vector3.new(1, 0, 0)
				end
				hrp.AssemblyLinearVelocity += dir * push * t + Vector3.new(0, push * 0.6 * t, 0)
			end
		end
	end
end

-- Eruption -------------------------------------------------------------------------

local function plume(at: Vector3, seconds: number)
	local p = Instance.new("Part")
	p.Name = "EruptionPlume"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.new(10, 2, 10)
	p.CFrame = CFrame.new(at)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 60, 60), Color3.fromRGB(30, 28, 30))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 30) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(6, 9)
	smoke.Speed = NumberRange.new(18, 26)
	smoke.SpreadAngle = Vector2.new(18, 18)
	smoke.Rate = 14
	smoke.Parent = p
	local embers = Instance.new("ParticleEmitter")
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 160, 60), Color3.fromRGB(255, 60, 20))
	embers.LightEmission = 1
	embers.Size = NumberSequence.new(1.2, 0.2)
	embers.Lifetime = NumberRange.new(2, 3.5)
	embers.Speed = NumberRange.new(30, 50)
	embers.SpreadAngle = Vector2.new(35, 35)
	embers.Acceleration = Vector3.new(0, -30, 0)
	embers.Rate = 40
	embers.Parent = p
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 120, 50)
	light.Range = 60
	light.Brightness = 3
	light.Parent = p
	p.Parent = workspace
	task.delay(seconds, function()
		smoke.Enabled = false
		embers.Enabled = false
		light.Enabled = false
		task.wait(10)
		p:Destroy()
	end)
end

local SPIRE_NAMES = { [1] = "Cracked", [3] = "Splintering", [5] = "Shattering" }
local OBSIDIAN = Color3.fromRGB(28, 26, 38)

-- A spire that's left standing cracks: every so often a flake of obsidian breaks off
-- its side, tumbles down and lands round its foot, the spire shrinks a little, and
-- what it gives when broken goes up. Break it early and you get the base amount.
local function startFlaking(model: Model)
	local cfg = Config.Events
	local flakes: { BasePart } = {}
	model.Destroying:Connect(function()
		-- Broken or crumbled: the flakes go with it (their obsidian is in the spire's loot).
		for _, f in flakes do
			f:Destroy()
		end
	end)
	local baseName = model:GetAttribute("DisplayName") or "Obsidian Spire"
	local scale = 1
	task.spawn(function()
		for n = 1, cfg.SpireFlakes do
			task.wait(cfg.SpireFlakeEvery * rng:NextNumber(0.85, 1.15))
			if not model.Parent or model:GetAttribute("Depleted") then
				return
			end
			local cf, size = model:GetBoundingBox()
			local base = model:GetPivot().Position
			local a = rng:NextNumber(0, math.pi * 2)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local radius = math.max(size.X, size.Z) / 2
			local from = Vector3.new(cf.Position.X, base.Y + size.Y * rng:NextNumber(0.45, 0.8), cf.Position.Z) + out * radius * 0.6
			local landX, landZ = base.X + out.X * (radius + rng:NextNumber(1.5, 4)), base.Z + out.Z * (radius + rng:NextNumber(1.5, 4))
			local ground = groundAt(landX, landZ)
			local land = if ground then ground.Position else Vector3.new(landX, base.Y, landZ)
			local flake = Instance.new("Part")
			flake.Name = "ObsidianFlake"
			flake.Anchored, flake.CanCollide, flake.CanQuery, flake.CanTouch = true, false, false, false
			flake.Material = Enum.Material.Glass
			flake.Reflectance = 0.15
			flake.Color = OBSIDIAN
			flake.Size = Vector3.new(rng:NextNumber(0.9, 1.6), rng:NextNumber(1.6, 2.8), rng:NextNumber(0.5, 0.9))
			flake.CFrame = CFrame.lookAt(from, from + out)
			-- A thin hot edge so the flakes read as freshly broken.
			local edge = Instance.new("Part")
			edge.Name = "HotEdge"
			edge.Anchored, edge.CanCollide, edge.CanQuery, edge.CanTouch = false, false, false, false
			edge.Massless = true
			edge.Material = Enum.Material.Neon
			edge.Color = Color3.fromRGB(255, 110, 40)
			edge.Size = Vector3.new(flake.Size.X * 0.9, 0.12, flake.Size.Z * 0.9)
			local weld = Instance.new("WeldConstraint")
			edge.CFrame = flake.CFrame * CFrame.new(0, flake.Size.Y / 2, 0)
			edge.Parent = flake
			weld.Part0, weld.Part1 = flake, edge
			weld.Parent = edge
			flake.Parent = debrisFolder()
			table.insert(flakes, flake)
			Remotes.WorldFx:FireAllClients("flake", from, "obsidian", 10)
			-- Pop off the side, then tumble down and land lying at the foot.
			local pop = CFrame.lookAt(from + out * 1.2 + Vector3.new(0, 0.8, 0), from + out * 2) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6))
			local rest = CFrame.new(land + Vector3.new(0, flake.Size.Z / 2, 0)) * CFrame.Angles(math.pi / 2, rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.3, 0.3))
			local t1 = TweenService:Create(flake, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = pop })
			t1:Play()
			t1.Completed:Once(function()
				if flake.Parent then
					TweenService:Create(flake, TweenInfo.new(0.55, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = rest }):Play()
					task.delay(0.6, function()
						if flake.Parent then
							Remotes.WorldFx:FireAllClients("flake", land, "obsidian", 6)
						end
					end)
				end
			end)
			task.delay(4, function()
				edge.Material = Enum.Material.SmoothPlastic -- cools down
				edge.Color = Color3.fromRGB(60, 40, 40)
			end)
			-- The spire wears down as it sheds; the flakes' obsidian goes on its loot.
			scale = math.max(0.72, scale * 0.95)
			pcall(function()
				model:ScaleTo(scale)
			end)
			model:SetAttribute("BonusOre", (model:GetAttribute("BonusOre") or 0) + rng:NextInteger(cfg.SpireFlakeOre[1], cfg.SpireFlakeOre[2]))
			model:SetAttribute("Flakes", n)
			local word = nil
			for k = n, 1, -1 do
				word = SPIRE_NAMES[k]
				if word then
					break
				end
			end
			if word then
				model:SetAttribute("DisplayName", word .. " " .. baseName)
			end
		end
	end)
end

-- One spire flies out of the crater as a glowing lump of rock, lands with a bang and
-- punches up out of the ground where it hit.
local function throwSpire(model: Model, parent: Instance, crater: Vector3)
	local cfg = Config.Events
	local home = model:GetPivot()
	local landAt = home.Position
	local flight = rng:NextNumber(3.2, 4.4)
	Remotes.WorldFx:FireAllClients("ejecta", crater + Vector3.new(0, 14, 0), landAt + Vector3.new(0, 1.5, 0), flight)
	task.wait(flight)
	blast(landAt, 12, 30, 50)
	Remotes.WorldFx:FireAllClients("impact", landAt, 18, "lava")
	if not parent.Parent then
		model:Destroy()
		return
	end
	model:PivotTo(home * CFrame.new(0, -5, 0))
	model.Parent = parent
	local v = Instance.new("CFrameValue")
	v.Value = model:GetPivot()
	v.Changed:Connect(function(cf)
		if model.Parent then
			model:PivotTo(cf)
		end
	end)
	local tween = TweenService:Create(v, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = home })
	tween:Play()
	tween.Completed:Once(function()
		v:Destroy()
		if model.Parent then
			startFlaking(model)
		end
	end)
	expire(model, cfg.EruptionLasts, "obsidian")
end

function Events.erupt()
	local ember = island("Ember Isle")
	if not ember or erupting then
		return
	end
	erupting = true
	local cfg = Config.Events
	announce("The ground shakes... Ember Isle is about to erupt!", "eruption")
	local top = groundAt(ember.x, ember.z)
	local crater = (if top then top.Position else Vector3.new(ember.x, 40, ember.z)) + Vector3.new(0, 2, 0)
	plume(crater, cfg.EruptionWarning + 40)
	-- Warning rumbles that build up, then the sky goes red as it blows.
	Remotes.WorldFx:FireAllClients("quake", crater, cfg.EruptionWarning, 0.35)
	task.wait(cfg.EruptionWarning)
	Remotes.WorldFx:FireAllClients("quake", crater, 6, 1.6)
	Remotes.WorldFx:FireAllClients("sky", Color3.fromRGB(255, 200, 172), 45, "eruption")
	Remotes.WorldFx:FireAllClients("impact", crater, 40, "lava")
	-- The big show (all drawn by each client): an ash column with lightning in it, a
	-- lava fountain, and volcanic rock flung out over the island.
	Remotes.WorldFx:FireAllClients("eruption", crater, 45)
	-- Lava bombs: arcs of molten rock rain over the island for half a minute. Where
	-- they land they hurt, and sometimes leave a shard or two of obsidian.
	task.spawn(function()
		local radius = (ember.r or 120) * 0.85
		for _ = 1, cfg.LavaBombs do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(20, radius)
			local ground = groundAt(ember.x + math.cos(a) * r, ember.z + math.sin(a) * r)
			if ground and ground.Material ~= Enum.Material.Water then
				local flight = rng:NextNumber(2.2, 3.6)
				Remotes.WorldFx:FireAllClients("bomb", crater + Vector3.new(0, 10, 0), ground.Position, flight)
				task.delay(flight, function()
					blast(ground.Position, 10, 30, 40)
					Remotes.WorldFx:FireAllClients("impact", ground.Position, 8, "lava")
					if rng:NextNumber() < cfg.LavaBombObsidian then
						Drops.spawn("obsidian", rng:NextInteger(1, 2), ground.Position + Vector3.new(0, 2, 0), Vector3.new(0, 1, 0))
					end
				end)
			end
			task.wait(rng:NextNumber(0.25, 0.6))
		end
	end)
	-- Pick every landing spot first (all the spires down at once so they keep apart),
	-- then hide them and throw them out of the crater one after another.
	local count = rng:NextInteger(cfg.EruptionSpires[1], cfg.EruptionSpires[2])
	local spires: { Model } = {}
	for _ = 1, count do
		local model = tag(WorldBuilder.spawnNodeOn(ember, "ObsidianSpire", "slopes") or WorldBuilder.spawnNodeOn(ember, "ObsidianSpire"))
		if model then
			table.insert(spires, model)
		end
	end
	local parent = workspace:FindFirstChild("Nodes")
	for _, model in spires do
		model.Parent = nil
	end
	if parent and #spires > 0 then
		for i, model in spires do
			task.spawn(throwSpire, model, parent, crater)
			if i < #spires then
				task.wait(rng:NextNumber(0.8, 1.8))
			end
		end
		task.wait(4)
		announce("Ember Isle erupted! " .. #spires .. " Obsidian Spires were thrown onto its slopes. Leave one standing and it sheds more obsidian, before it crumbles", "eruption")
	end
	erupting = false
end

-- Meteor shower ----------------------------------------------------------------------

-- Where meteors come down: the landmarks and outposts (not tribe camps, and nothing on
-- the spawn island). { name, pos } each.
local function pointsOfInterest(): { { name: string, pos: Vector3 } }
	local list = {}
	local home = WorldBuilder.Islands[1]
	local function add(m: Instance, name: string)
		if not m:IsA("Model") then
			return
		end
		local p = (m :: Model):GetPivot().Position
		if home and Vector2.new(p.X - home.x, p.Z - home.z).Magnitude < home.r + 30 then
			return
		end
		if p.Y < 0 then
			return -- underground (the Maw's inner workings and the like)
		end
		table.insert(list, { name = name, pos = p })
	end
	local landmarks = workspace:FindFirstChild("Landmarks")
	if landmarks then
		for _, m in landmarks:GetChildren() do
			add(m, m:GetAttribute("Landmark") or m.Name)
		end
	end
	local camps = workspace:FindFirstChild("Camps")
	if camps then
		for _, m in camps:GetChildren() do
			if m:GetAttribute("Outpost") then
				add(m, m.Name)
			end
		end
	end
	return list
end

-- An open patch of ground near a point of interest: dry, fairly flat, not inside a
-- building or on top of another node, and not down the landmark's cave hole.
local function landingNear(poi: Vector3): Vector3?
	local exclude = {}
	for _, name in { "Nodes", "Drops", "Decor", "Animals", "EventDebris" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(exclude, f)
		end
	end
	for _, plr in Players:GetPlayers() do
		if plr.Character then
			table.insert(exclude, plr.Character)
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = exclude
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = table.move(exclude, 1, #exclude, 2, { workspace.Terrain })
	local nodes = workspace:FindFirstChild("Nodes")
	for attempt = 1, 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(16, 30 + attempt)
		local x, z = poi.X + math.cos(a) * d, poi.Z + math.sin(a) * d
		local hit = workspace:Raycast(Vector3.new(x, poi.Y + 150, z), Vector3.new(0, -300, 0), ray)
		if hit and hit.Instance == workspace.Terrain and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.8 and hit.Position.Y > 1 and math.abs(hit.Position.Y - poi.Y) < 30 then
			local clear = #workspace:GetPartBoundsInRadius(hit.Position + Vector3.new(0, 4, 0), 7, overlap) == 0
			if clear and nodes then
				for _, m in nodes:GetChildren() do
					if (m:GetPivot().Position - hit.Position).Magnitude < 10 then
						clear = false
						break
					end
				end
			end
			if clear then
				return hit.Position
			end
		end
	end
	return nil
end

-- A meteor: the client draws the fireball streaking in (it's big, slow and loud);
-- the server times the landing, blasts a crater, and puts down a giant Moonstone
-- Cluster in the middle of it that takes a lot of mining and gives a lot back.
local METEOR_FALL = 4.5
local function meteor(model: Model)
	local target = model:GetPivot().Position
	local parent = model.Parent
	model.Parent = nil -- hidden until the meteor lands
	local start = target + Vector3.new(rng:NextNumber(-260, 260), 520, rng:NextNumber(-260, 260))
	Remotes.WorldFx:FireAllClients("meteor", start, target, METEOR_FALL)
	task.wait(METEOR_FALL)
	-- Crater: scoop the ground out and leave a scorched rim.
	local terrain = workspace.Terrain
	pcall(function()
		terrain:FillBall(target + Vector3.new(0, 3, 0), 11, Enum.Material.Air)
		terrain:FillCylinder(CFrame.new(target + Vector3.new(0, -5, 0)), 3, 12, Enum.Material.Basalt)
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			terrain:FillBall(target + Vector3.new(math.cos(a) * 12, -1, math.sin(a) * 12), 3.4, Enum.Material.CrackedLava)
		end
	end)
	blast(target, 26, 45, 90)
	Remotes.WorldFx:FireAllClients("impact", target, 60, "moon")
	if parent and parent.Parent then
		-- Massive: sits in the crater floor, needs many more hits, drops a lot more.
		local mult = Config.Events.MeteorLoot
		model:PivotTo(model:GetPivot() * CFrame.new(0, -3.5, 0))
		pcall(function()
			model:ScaleTo(2.4)
		end)
		local def = model:GetAttribute("MaxHP") or 100
		model:SetAttribute("MaxHP", def * 4)
		model:SetAttribute("HP", def * 4)
		model:SetAttribute("LootMult", mult)
		model.Parent = parent
	end
end

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= 19 or t < 5
end

function Events.meteorShower()
	local cfg = Config.Events
	local fallback = {}
	for i, isl in WorldBuilder.Islands do
		if i > 1 then -- not on the spawn island
			table.insert(fallback, isl)
		end
	end
	local pois = pointsOfInterest()
	announce("A meteor shower lights up the night sky! Watch your map for where they land", "meteor")
	Remotes.WorldFx:FireAllClients("sky", Color3.fromRGB(170, 150, 255), 150, "meteor")
	local count = rng:NextInteger(cfg.Meteors[1], cfg.Meteors[2])
	for _ = 1, count do
		task.wait(rng:NextNumber(3, 10))
		-- A random point of interest (each one at most once a shower), and an open
		-- spot beside it.
		local model: Model? = nil
		local where = ""
		while not model and #pois > 0 do
			local poi = table.remove(pois, rng:NextInteger(1, #pois)) :: any
			local spot = landingNear(poi.pos)
			if spot then
				model = tag(WorldBuilder.spawnNodeAt("MoonstoneCluster", spot))
				where = poi.name
			end
		end
		if not model then
			local isl = fallback[rng:NextInteger(1, #fallback)]
			model = tag(WorldBuilder.spawnNodeOn(isl, "MoonstoneCluster"))
			where = if isl.nameless then "an outer island" else isl.name
		end
		if model then
			local m = model :: Model
			announce("A meteor is falling near " .. where .. "!", "meteor")
			local mark = addMark("meteor", m:GetPivot().Position, where)
			m.Destroying:Connect(function()
				mark:Destroy()
			end)
			m:GetAttributeChangedSignal("Depleted"):Connect(function()
				if m:GetAttribute("Depleted") then
					mark:Destroy()
				end
			end)
			task.spawn(function()
				meteor(m)
				-- Fades at dawn if nobody mines it.
				while m.Parent and isNight() do
					task.wait(5)
				end
				mark:Destroy()
				if m.Parent and not m:GetAttribute("Depleted") then
					Remotes.WorldFx:FireAllClients("flake", m:GetPivot().Position + Vector3.new(0, 3, 0), "moon", 30)
					m:Destroy()
				end
			end)
		end
	end
end

-- Between eruptions the crater still smoulders: a thin column of smoke and a red glow
-- that can be seen from the neighbouring islands.
local function idleVent()
	local ember = island("Ember Isle")
	local top = ember and groundAt(ember.x, ember.z)
	if not top then
		return
	end
	local p = Instance.new("Part")
	p.Name = "CraterVent"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(30, 2, 30)
	p.CFrame = CFrame.new(top.Position + Vector3.new(0, 4, 0))
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(150, 140, 140), Color3.fromRGB(110, 106, 108))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 14), NumberSequenceKeypoint.new(1, 60) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(12, 18)
	smoke.Speed = NumberRange.new(10, 16)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.Acceleration = Vector3.new(2.5, 0.5, 1)
	smoke.RotSpeed = NumberRange.new(-10, 10)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Rate = 3
	smoke.Parent = p
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 110, 40)
	light.Range = 60
	light.Brightness = 2.5
	light.Parent = p
	p.Parent = workspace
end

function Events.start()
	local cfg = Config.Events
	task.spawn(idleVent)
	task.spawn(function()
		while true do
			task.wait(rng:NextNumber(cfg.EruptionEvery[1], cfg.EruptionEvery[2]))
			Events.erupt()
		end
	end)
	task.spawn(function()
		local wasNight = isNight()
		while true do
			task.wait(5)
			local night = isNight()
			if night and not wasNight and rng:NextNumber() < cfg.MeteorChance then
				task.delay(rng:NextNumber(10, 60), Events.meteorShower)
			end
			wasNight = night
		end
	end)
end

return Events
