--!strict
-- Everything you hear, on this client: the music, the sound of the world round you
-- and the sound effects. The ids, volumes and pitches all live in shared Sounds.lua;
-- this file only decides what plays when.
--
-- Music works like a survival game's: a quiet piece for where you are (the island's
-- biome, the caves, day or night), then a long silence, then another. A fight,
-- a boss or a world event cuts straight in with drums and fades out once it's over.
--
-- Ambience is a few looping beds (sea, wind, birds, insects, frogs, lava, blizzard,
-- cave, underwater) that fade up and down with where you stand and the time of day.
-- Under water, everything else is muffled.
--
-- Effects listen to what the game already tells this client (hits, swings, pickups,
-- crafting, level ups, world events and so on), so nothing on the server changes.
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Sounds = require(Shared.Sounds)

local player = Players.LocalPlayer
local Audio = {}

-- Groups ---------------------------------------------------------------------------
-- The same SoundGroups Settings.lua turns up and down (it finds these by name).
local function group(name: string): SoundGroup
	local full = "Tidebound" .. name
	local g = SoundService:FindFirstChild(full)
	if g and g:IsA("SoundGroup") then
		return g
	end
	local made = Instance.new("SoundGroup")
	made.Name = full
	made.Parent = SoundService
	return made
end

local function asId(id: any): string?
	if type(id) == "number" then
		return if id > 0 then "rbxassetid://" .. id else nil
	elseif type(id) == "string" and id ~= "" then
		return if string.find(id, "://") then id else "rbxassetid://" .. id
	end
	return nil
end

local function pick(list: { any }?, last: any?): any?
	if not list or #list == 0 then
		return nil
	end
	if #list == 1 then
		return list[1]
	end
	for _ = 1, 4 do
		local v = list[math.random(1, #list)]
		if v ~= last then
			return v
		end
	end
	return list[1]
end

-- Levelling ----------------------------------------------------------------------
-- Clips from different libraries come in at very different loudness. The first few
-- times a clip plays flat (2D), we listen to how loud it actually is and scale it
-- from then on so everything in a group sits at about the same level.
local measured: { [string]: { [string]: number } } = { sfx = {}, music = {} }
local samples: { [string]: number } = {}
local function median(list: { [string]: number }): number?
	local values = {}
	for _, v in list do
		table.insert(values, v)
	end
	if #values < 4 then
		return nil
	end
	table.sort(values)
	return values[math.ceil(#values / 2)]
end
local function levelGain(kind: string, id: string): number
	local mine = measured[kind][id]
	local ref = median(measured[kind])
	if not mine or not ref or mine <= 0 then
		return 1
	end
	return math.clamp(ref / mine, Sounds.LevelRange[1], Sounds.LevelRange[2])
end
-- Listen to a playing sound between `from` and `to` seconds in, at volume `base`.
local function listen(s: Sound, kind: string, id: string, base: number, from: number, to: number)
	if (samples[id] or 0) >= 3 or base <= 0 then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		local peak, sum, n = 0, 0, 0
		while s.Parent and os.clock() - t0 < to do
			if os.clock() - t0 >= from and s.IsPlaying then
				local l = s.PlaybackLoudness
				peak = math.max(peak, l)
				sum += l
				n += 1
			end
			task.wait(0.05)
		end
		-- Short clips: their peak. Music: its average.
		local value = if kind == "music" then (if n > 0 then sum / n else 0) else peak
		if value > 2 then
			local k = samples[id] or 0
			local was = measured[kind][id] or 0
			measured[kind][id] = (was * k + value / base) / (k + 1)
			samples[id] = k + 1
		end
	end)
end

-- One-shot effects ------------------------------------------------------------------

local lastPlayed: { [string]: number } = {}
local lastVariant: { [string]: any } = {}

-- Play a sound effect by name (a key of Sounds.Sfx). at: a part (the sound follows
-- it), a position, or nil for a flat 2D sound (UI, your own body). Returns the Sound.
function Audio.play(name: string, at: (Instance | Vector3)?, volumeScale: number?): Sound?
	local def = Sounds.Sfx[name]
	local id: string?
	if def then
		local v = pick(def.ids, lastVariant[name])
		lastVariant[name] = v
		id = asId(v)
	else
		id = asId(Config.Sounds and (Config.Sounds :: any)[name])
	end
	if not id then
		return nil
	end
	local now = os.clock()
	local gap = (def and def.gap) or 0.04
	if now - (lastPlayed[name] or 0) < gap then
		return nil
	end
	lastPlayed[name] = now

	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	local base = ((def and def.volume) or 0.6) * (volumeScale or 1)
	s.Volume = base * levelGain("sfx", id)
	local p = (def and def.pitch) or { 0.94, 1.06 }
	s.PlaybackSpeed = p[1] + math.random() * (p[2] - p[1])
	s.SoundGroup = group(if def and def.group then def.group else "Effects")
	if def and def.start then
		s.TimePosition = def.start
	end
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = (def and def.near) or 10
	s.RollOffMaxDistance = (def and def.range) or 140
	local holder: Instance? = nil
	if typeof(at) == "Vector3" then
		local a = Instance.new("Attachment")
		a.Name = "SoundAt"
		a.Parent = workspace.Terrain
		a.WorldPosition = at :: Vector3
		holder = a
		s.Parent = a
	elseif typeof(at) == "Instance" and ((at :: Instance):IsA("BasePart") or (at :: Instance):IsA("Attachment")) then
		s.Parent = at :: Instance
	else
		s.Parent = SoundService
	end
	s:Play()
	if def and def.layer then
		-- A second sound on top (the punch of a thump under a hit, a sparkle on crystal).
		Audio.play(def.layer, at, volumeScale)
	end
	if s.Parent == SoundService then
		listen(s, "sfx", id, s.Volume, 0, 0.8)
	end
	local life = (def and def.length) or 8
	if def and def.stopAfter then
		task.delay(def.stopAfter, function()
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(0.4), { Volume = 0 }):Play()
			end
		end)
		life = def.stopAfter + 0.5
	end
	Debris:AddItem(holder or s, life)
	s.Ended:Once(function()
		(holder or s):Destroy()
	end)
	return s
end

-- Music -----------------------------------------------------------------------------

local music = group("Music")
local muffle = Instance.new("EqualizerSoundEffect")
muffle.Name = "Muffle"
muffle.HighGain, muffle.MidGain, muffle.LowGain = 0, 0, 0
muffle.Priority = 1
muffle.Parent = music
local ambienceGroup = group("Ambience")
local ambMuffle = muffle:Clone()
ambMuffle.Parent = ambienceGroup

local INTENSE = { Combat = true, Boss = true, EventEruption = true, EventMeteor = true }

local current: Sound? = nil
local currentMood: string? = nil
local currentTrack: any = nil
local lastTrackOf: { [string]: any } = {}
local quietUntil = 0 -- the silence between calm tracks
local intenseSince = 0
local calmEndedAt = 0

local function fadeOut(s: Sound, seconds: number)
	local t = TweenService:Create(s, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = 0 })
	t:Play()
	t.Completed:Once(function()
		s:Destroy()
	end)
end

local function startTrack(mood: string, fadeIn: number): boolean
	local list = Sounds.Music[mood]
	if (not list or #list == 0) and Sounds.MusicFallback[mood] then
		mood = Sounds.MusicFallback[mood]
		list = Sounds.Music[mood]
	end
	local track = pick(list, lastTrackOf[mood])
	local id = track and asId(track.id)
	if not id then
		return false
	end
	lastTrackOf[mood] = track
	local s = Instance.new("Sound")
	s.Name = "Music_" .. mood
	s.SoundId = id
	s.Volume = 0
	s.Looped = INTENSE[mood] == true or track.loop == true
	s.SoundGroup = music
	s.Parent = SoundService
	s:Play()
	local full = (track.volume or 0.5) * Sounds.MusicVolume * levelGain("music", id)
	s:SetAttribute("Full", full)
	TweenService:Create(s, TweenInfo.new(fadeIn, Enum.EasingStyle.Sine), { Volume = full }):Play()
	listen(s, "music", id, full, fadeIn + 1, fadeIn + 12)
	current, currentTrack = s, track
	if not s.Looped then
		-- A calm piece plays at most this long, then fades into the silence.
		local cap = track.maxLength or Sounds.MusicMaxSeconds
		task.delay(cap, function()
			if current == s then
				fadeOut(s, 6)
				current = nil
				calmEndedAt = os.clock()
				quietUntil = os.clock() + Sounds.MusicGap[1] + math.random() * (Sounds.MusicGap[2] - Sounds.MusicGap[1])
			end
		end)
		s.Ended:Once(function()
			if current == s then
				s:Destroy()
				current = nil
				calmEndedAt = os.clock()
				quietUntil = os.clock() + Sounds.MusicGap[1] + math.random() * (Sounds.MusicGap[2] - Sounds.MusicGap[1])
			end
		end)
	end
	return true
end

-- Called a few times a second with what the music should be about now.
local function musicTick(mood: string)
	local now = os.clock()
	if mood == currentMood and current then
		return
	end
	local wasIntense = currentMood and INTENSE[currentMood]
	if INTENSE[mood] then
		if mood ~= currentMood then
			if current then
				fadeOut(current, 1.2)
			end
			current = nil
			currentMood = mood
			intenseSince = now
			startTrack(mood, 1.5)
		elseif not current then
			startTrack(mood, 1.5)
		end
		return
	end
	-- Calm moods.
	if wasIntense then
		-- Hold the drums a moment after the fight so they don't stutter on and off.
		if now - intenseSince < 6 then
			return
		end
		if current then
			fadeOut(current, 4)
		end
		current = nil
		currentMood = mood
		quietUntil = now + 8
		return
	end
	if mood ~= currentMood then
		local first = currentMood == nil
		currentMood = mood
		if current then
			-- A new place or time of day: let the old piece go and bring the new one in.
			fadeOut(current, 5)
			current = nil
			quietUntil = now + 4
		elseif not first and now - calmEndedAt > 20 then
			quietUntil = math.min(quietUntil, now + 4)
		end
		if first then
			quietUntil = now + (if mood == "Title" then 0.5 else 3)
		end
	end
	if not current and now >= quietUntil then
		if not startTrack(mood, if mood == "Title" then 2 else 5) then
			quietUntil = now + 10
		end
	end
end

-- A short musical sting over whatever is playing (level up, death, quest).
function Audio.sting(name: string)
	local s = Audio.play(name)
	if s then
		s.SoundGroup = music
		if current then
			local was = current.Volume
			local c = current
			TweenService:Create(c, TweenInfo.new(0.3), { Volume = was * 0.3 }):Play()
			task.delay(3, function()
				if c.Parent and current == c then
					TweenService:Create(c, TweenInfo.new(2), { Volume = c:GetAttribute("Full") or 0.5 }):Play()
				end
			end)
		end
	end
end

-- Where you are -------------------------------------------------------------------

type Place = { name: string, x: number, z: number, biome: string }
local places: { Place } = {}
local function biomeOfName(name: string): string?
	for _, rule in Sounds.BiomeNames do
		if string.find(string.lower(name), string.lower(rule[1]), 1, true) then
			return rule[2]
		end
	end
	return nil
end
local function loadPlaces()
	local data = ReplicatedStorage:WaitForChild("MapData", 60)
	local v = data and data:WaitForChild("Places", 60)
	if not v or not v:IsA("StringValue") then
		return
	end
	local function read()
		local list = {}
		for _, entry in string.split(v.Value, ";") do
			local bits = string.split(entry, "|")
			local x, z = tonumber(bits[2]), tonumber(bits[3])
			if #bits == 3 and x and z then
				local b = biomeOfName(bits[1])
				if b then
					table.insert(list, { name = bits[1], x = x, z = z, biome = b })
				end
			end
		end
		places = list
	end
	read()
	v.Changed:Connect(read)
end

local terrain = workspace.Terrain
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { terrain }
params.IgnoreWater = true

local MATERIAL_BIOME: { [Enum.Material]: string } = {
	[Enum.Material.Snow] = "Frost",
	[Enum.Material.Glacier] = "Frost",
	[Enum.Material.Ice] = "Frost",
	[Enum.Material.CrackedLava] = "Ember",
	[Enum.Material.Basalt] = "Ember",
	[Enum.Material.Mud] = "Marsh",
}

local function inWater(p: Vector3): boolean
	if p.Y > 1 then
		return false
	end
	local min = Vector3.new(math.floor(p.X / 4) * 4, math.floor(p.Y / 4) * 4, math.floor(p.Z / 4) * 4)
	local ok, mats = pcall(function()
		return (terrain:ReadVoxels(Region3.new(min, min + Vector3.new(4, 4, 4)), 4))
	end)
	return ok and mats[1] and mats[1][1] and mats[1][1][1] == Enum.Material.Water
end

type State = {
	root: BasePart?,
	ground: Enum.Material?,
	biome: string,
	night: number, -- 0 day .. 1 night
	depth: number, -- 0 outside .. 1 deep in the caves
	underwater: boolean,
	height: number,
	nearSea: number,
}

local function nightAmount(hour: number): number
	-- 1 from 20:00 to 05:00, 0 from 07:00 to 18:00, a slow blend through dusk and dawn.
	if hour >= 7 and hour <= 18 then
		return 0
	elseif hour >= 20 or hour <= 5 then
		return 1
	elseif hour > 18 then
		return (hour - 18) / 2
	else
		return 1 - (hour - 5) / 2
	end
end

local function sense(): State
	local cam = workspace.CurrentCamera
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = if root then root.Position else (cam and cam.Focus.Position or Vector3.zero)
	local ground: Enum.Material? = nil
	local hit = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -16, 0), params)
	if hit then
		ground = hit.Material
	end
	local biome = (ground and MATERIAL_BIOME[ground]) or nil
	if not biome then
		local best, bestD = nil, math.huge
		for _, p in places do
			local d = (Vector2.new(p.x, p.z) - Vector2.new(at.X, at.Z)).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
		biome = if best and bestD < Sounds.BiomeRadius then best.biome else "Tropical"
	end
	local camY = cam and cam.CFrame.Position.Y or at.Y
	local depth = math.clamp((-math.min(camY, at.Y) - 12) / 24, 0, 1)
	-- Near the sea: low down, on sand, or with water just below.
	local nearSea = 0
	if at.Y < 40 then
		nearSea = math.clamp(1 - (at.Y - 4) / 36, 0, 1)
	end
	if ground == Enum.Material.Sand or ground == Enum.Material.Sandstone or ground == Enum.Material.Salt then
		nearSea = math.max(nearSea, 0.85)
	end
	if not hit then
		nearSea = 1 -- swimming or over the water on a raft
	end
	return {
		root = root,
		ground = ground,
		biome = biome :: string,
		night = nightAmount(Lighting.ClockTime),
		depth = depth,
		underwater = cam ~= nil and inWater(cam.CFrame.Position),
		height = at.Y,
		nearSea = nearSea,
	}
end

local function bossNear(root: BasePart?): boolean
	if not root then
		return false
	end
	for _, folderName in { "Animals", "Bosses", "Mobs" } do
		local f = workspace:FindFirstChild(folderName)
		if f then
			for _, m in f:GetChildren() do
				if m:FindFirstChild("BossTag") and (m:GetAttribute("HP") or 0) > 0 then
					local pp = (m :: Model).PrimaryPart
					if pp and (pp.Position - root.Position).Magnitude < Sounds.BossMusicRange then
						return true
					end
				end
			end
		end
	end
	return false
end

local eventUntil = 0
local eventKind = "Eruption"
-- A world event (eruption, meteor shower) takes over the music for a while, and
-- brings its own sound bed (a rumble, a shimmer in the sky).
function Audio.event(kind: string, seconds: number, _at: Vector3?)
	if kind ~= eventKind and os.clock() < eventUntil then
		-- Already in another event: let the newer one take over.
		eventUntil = 0
	end
	eventKind = kind
	eventUntil = math.max(eventUntil, os.clock() + seconds)
end

local everSpawned = false
local function moodFor(st: State): string
	if not st.root then
		-- The start screen; while dead, keep whatever was playing.
		return if everSpawned then (currentMood or "Tropical") else "Title"
	end
	everSpawned = true
	if bossNear(st.root) then
		return "Boss"
	end
	if player:GetAttribute("InCombat") == true then
		return "Combat"
	end
	if os.clock() < eventUntil then
		return "Event" .. eventKind
	end
	if st.depth > 0.3 then
		return "Cave"
	end
	if st.night > 0.5 then
		return if st.biome == "Frost" or st.biome == "Ember" or st.biome == "Marsh" then st.biome .. "Night" else "Night"
	end
	return st.biome
end

-- Ambience ------------------------------------------------------------------------

type Bed = { sound: Sound, level: number, base: number }
local beds: { [string]: Bed } = {}
local function bed(name: string): Bed?
	local b = beds[name]
	if b then
		return b
	end
	local def = Sounds.Ambience[name]
	local id = def and asId(def.id)
	if not def or not id then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "Ambience_" .. name
	s.SoundId = id
	s.Looped = true
	s.Volume = 0
	s.PlaybackSpeed = def.speed or 1
	s.SoundGroup = ambienceGroup
	s.Parent = SoundService
	s:Play()
	local made = { sound = s, level = 0, base = def.volume or 0.5 }
	beds[name] = made
	return made
end

local function ambienceTargets(st: State): { [string]: number }
	local out = 1 - st.depth
	local day = 1 - st.night
	local t: { [string]: number } = {}
	if not st.root then
		t.Sea = 0.6
		return t
	end
	if st.underwater then
		t.Underwater = 1
		t.Sea = 0.15
		return t
	end
	local frost = st.biome == "Frost" or st.biome == "FrostNight"
	local ember = st.biome == "Ember"
	local marsh = st.biome == "Marsh"
	local green = not frost and not ember
	t.Sea = (0.25 + 0.75 * st.nearSea) * out
	t.Wind = math.clamp(0.25 + (st.height - 30) / 140, 0.2, 1) * out * (if frost then 0.4 else 1)
	t.Birds = (if green and not marsh then day else 0) * out * (1 - st.nearSea * 0.5)
	t.Trees = (if green then 0.4 + 0.6 * (1 - st.nearSea) else 0) * out
	t.Insects = (if green then st.night else 0) * out
	t.Frogs = (if marsh then 0.5 + 0.5 * st.night else 0) * out
	t.Lava = (if ember then 1 else 0) * out
	t.Blizzard = (if frost then 1 else 0) * out
	t.Cave = st.depth
	t.CaveDrips = st.depth
	if os.clock() < eventUntil then
		t["Event" .. eventKind] = if eventKind == "Eruption" and ember then 1 else 0.5
	end
	return t
end

local startedAt = math.huge

-- Campfires crackle where they stand.
local fires: { [Model]: Sound } = {}
local function watchStructure(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local kind = m:GetAttribute("StructureType")
	if type(kind) ~= "string" then
		return
	end
	if Sounds.StructureLoops[kind] and not fires[m] then
		local def = Sounds.Ambience[Sounds.StructureLoops[kind]]
		local id = def and asId(def.id)
		if id then
			task.defer(function()
				local pp = (m :: Model).PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
				if not pp or not m.Parent then
					return
				end
				local s = Instance.new("Sound")
				s.Name = "Crackle"
				s.SoundId = id
				s.Looped = true
				s.Volume = def.volume or 0.5
				s.RollOffMode = Enum.RollOffMode.InverseTapered
				s.RollOffMinDistance, s.RollOffMaxDistance = 6, 50
				s.SoundGroup = ambienceGroup
				s.Parent = pp
				s:Play()
				fires[m :: Model] = s
				m.AncestryChanged:Connect(function()
					if not m:IsDescendantOf(workspace) then
						fires[m :: Model] = nil
					end
				end)
			end)
		end
	end
	-- Something you just built, right next to you.
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and os.clock() - startedAt > 8 and m:GetAttribute("OwnerId") == player.UserId then
		task.defer(function()
			local pp = (m :: Model).PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
			if pp and (pp.Position - root.Position).Magnitude < 40 then
				local stony = string.find(string.lower(kind), "stone") ~= nil
				Audio.play(if stony then "BuildStone" else "BuildWood", pp)
			end
		end)
	end
end

-- Hits --------------------------------------------------------------------------

-- What a thing is made of decides how hitting it sounds.
local Ores = require(Shared.Ores)
local oreLook: { [string]: string } = {}
for _, o in Ores do
	oreLook[o.node] = o.look
end
local function materialOf(model: Model): string
	local node = model:GetAttribute("NodeType")
	if type(node) == "string" then
		if oreLook[node] then
			return if oreLook[node] == "crystal" then "crystal" else "metal"
		end
		for _, rule in Sounds.NodeMaterials do
			if string.find(node, rule[1], 1, true) then
				return rule[2]
			end
		end
		return "stone"
	end
	local kind = model:GetAttribute("StructureType")
	if kind then
		local k = string.lower(tostring(kind))
		for _, rule in Sounds.StructureMaterials do
			if string.find(k, rule[1], 1, true) then
				return rule[2]
			end
		end
		return "wood"
	end
	if Players:GetPlayerFromCharacter(model) then
		return "player"
	end
	local animal = model:GetAttribute("AnimalType")
	if type(animal) == "string" and string.find(animal, "Slime", 1, true) then
		return "slime"
	end
	return "creature"
end

local watchedNodes: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local mine: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local function hitSound(model: Model, flat: boolean)
	local pp = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local material = materialOf(model)
	Audio.play(Sounds.HitByMaterial[material] or "HitStone", if flat then nil else pp)
	local kind = model:GetAttribute("AnimalType")
	if type(kind) == "string" and Sounds.AnimalHurt[kind] then
		Audio.play(Sounds.AnimalHurt[kind], pp)
	end
	if model:GetAttribute("NodeType") and not watchedNodes[model] then
		watchedNodes[model] = true
		model:GetAttributeChangedSignal("Depleted"):Connect(function()
			if model:GetAttribute("Depleted") == true then
				local fell = Sounds.BreakByMaterial[materialOf(model)]
				if fell then
					Audio.play(fell, model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true))
				end
			end
		end)
	end
end

-- Your own hit: sounds the moment you swing at it (the server's echo is skipped).
function Audio.hitLocal(target: Instance?)
	if target and target:IsA("Model") then
		mine[target] = os.clock()
		hitSound(target :: Model, true)
	end
end

local function onHit(target: Instance?)
	if not target or not target:IsA("Model") then
		return
	end
	if os.clock() - (mine[target] or 0) < 0.8 then
		mine[target] = nil
		return
	end
	hitSound(target :: Model, false)
end

-- Wildlife calls: now and then a creature near you makes its noise.
local function animalCalls()
	while true do
		task.wait(2 + math.random() * 3)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local f = workspace:FindFirstChild("Animals")
		if root and f then
			local near = {}
			for _, m in f:GetChildren() do
				local kind = m:GetAttribute("AnimalType")
				local pp = (m :: Model).PrimaryPart
				if type(kind) == "string" and Sounds.AnimalCalls[kind] and pp and (m:GetAttribute("HP") or 1) > 0
					and (pp.Position - root.Position).Magnitude < 70 then
					table.insert(near, { kind = kind, part = pp, angry = m:GetAttribute("Enraged") == true })
				end
			end
			if #near > 0 and math.random() < 0.55 then
				local a = near[math.random(1, #near)]
				Audio.play(Sounds.AnimalCalls[a.kind], a.part)
			end
		end
	end
end

-- Your own body: hurt, heartbeat when low, splashing in -----------------------------

local heartbeat: Sound? = nil
local function watchCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 20) :: Humanoid?
	if not hum then
		return
	end
	local last = hum.Health
	hum.HealthChanged:Connect(function(h)
		if h < last - 2 and h > 0 then
			Audio.play("Hurt")
		end
		last = h
	end)
	hum.Died:Connect(function()
		Audio.sting("Death")
	end)
	hum.StateChanged:Connect(function(old, new)
		if new == Enum.HumanoidStateType.Swimming and old ~= Enum.HumanoidStateType.Swimming then
			Audio.play("Splash", char:FindFirstChild("HumanoidRootPart"))
		end
	end)
end

local function heartbeatTick()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local low = hum and hum.Health > 0 and hum.Health / math.max(hum.MaxHealth, 1) < 0.25
	if low and not heartbeat then
		local def = Sounds.Ambience.Heartbeat
		local id = def and asId(def.id)
		if id then
			local s = Instance.new("Sound")
			s.Name = "LowHealth"
			s.SoundId = id
			s.Looped = true
			s.Volume = def.volume or 0.6
			s.SoundGroup = group("Effects")
			s.Parent = SoundService
			s:Play()
			heartbeat = s
		end
	elseif not low and heartbeat then
		fadeOut(heartbeat, 1)
		heartbeat = nil
	end
end

-- Notices, eating, greetings ---------------------------------------------------------

-- Every notice on screen (UI.notify) makes a sound that fits it.
function Audio.notify(text: string, style: string?)
	local t = string.lower(text or "")
	for _, rule in Sounds.NoticeSounds do
		if (rule.style == nil or rule.style == style) and string.find(t, rule.match, 1, true) then
			if rule.sound ~= "" then
				Audio.play(rule.sound)
			end
			return
		end
	end
	Audio.play(if style == "warn" then "NoticeWarn" elseif style == "good" then "NoticeGood" else "NoticeInfo")
end

-- You eat something (played the moment you do, not when the server answers).
function Audio.eat()
	Audio.play("Eat")
end

-- Talking to someone: a short voice in a pitch that's theirs.
function Audio.greet(panel: string?, model: Instance?)
	local who = panel or ""
	if typeof(model) == "Instance" then
		local kind = (model :: Instance):GetAttribute("TraderKind")
		if type(kind) == "string" then
			who = kind
		end
	end
	local voice = Sounds.Greetings[who] or Sounds.Greetings.default
	if voice then
		local s = Audio.play(voice.sound)
		if s then
			s.PlaybackSpeed = voice.pitch[1] + math.random() * (voice.pitch[2] - voice.pitch[1])
		end
	end
end

-- Ore auras: special ores hum where they stand ---------------------------------------
local auras: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function watchNode(m: Instance)
	if auras[m] or not m:IsA("Model") then
		return
	end
	local node = m:GetAttribute("NodeType")
	local aura = type(node) == "string" and Sounds.OreAuras[node]
	if not aura then
		return
	end
	auras[m] = true
	task.defer(function()
		local pp = (m :: Model).PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
		if not pp or not m.Parent then
			return
		end
		local def = Sounds.Ambience[aura.loop]
		local id = def and asId(def.id)
		if not id then
			return
		end
		local s = Instance.new("Sound")
		s.Name = "OreAura"
		s.SoundId = id
		s.Looped = true
		s.Volume = def.volume or 0.5
		s.PlaybackSpeed = def.speed or 1
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance, s.RollOffMaxDistance = 6, aura.range or 60
		s.SoundGroup = ambienceGroup
		s.Parent = pp
		s:Play()
		local function quiet()
			if m:GetAttribute("Depleted") == true then
				s:Stop()
			elseif not s.IsPlaying then
				s:Play()
			end
		end
		m:GetAttributeChangedSignal("Depleted"):Connect(quiet)
		quiet()
		-- Now and then a sparkle or a crackle on top, if you're close.
		if aura.sparkle then
			task.spawn(function()
				while m.Parent and pp.Parent do
					task.wait(2.5 + math.random() * 4)
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and m:GetAttribute("Depleted") ~= true and (root.Position - pp.Position).Magnitude < (aura.range or 60) * 0.6 then
						Audio.play(aura.sparkle, pp)
					end
				end
			end)
		end
	end)
end

-- Preload every effect so the first one of each isn't late.
local function preload()
	local list = {}
	for _, def in Sounds.Sfx do
		for _, id in def.ids do
			local a = asId(id)
			if a then
				local s = Instance.new("Sound")
				s.SoundId = a
				table.insert(list, s)
			end
		end
	end
	for _, def in Sounds.Ambience do
		local a = asId(def.id)
		if a then
			local s = Instance.new("Sound")
			s.SoundId = a
			table.insert(list, s)
		end
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(list)
	end)
end

-- Sound board (Studio and admins): F7 lists every track and sound; click to hear it.
local function soundBoard()
	local UserInputService = game:GetService("UserInputService")
	local gui: ScreenGui? = nil
	local preview: Sound? = nil
	local function stopPreview()
		if preview then
			preview:Destroy()
			preview = nil
		end
	end
	local function build(): ScreenGui
		local sg = Instance.new("ScreenGui")
		sg.Name = "SoundBoard"
		sg.ResetOnSpawn = false
		sg.DisplayOrder = 50
		local frame = Instance.new("ScrollingFrame")
		frame.Size = UDim2.fromOffset(460, 520)
		frame.Position = UDim2.new(1, -480, 0.5, -260)
		frame.BackgroundColor3 = Color3.fromRGB(30, 26, 22)
		frame.BackgroundTransparency = 0.1
		frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
		frame.CanvasSize = UDim2.new()
		frame.ScrollBarThickness = 8
		frame.Parent = sg
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = frame
		local order = 0
		local function row(text: string, id: any?, looped: boolean?)
			order += 1
			local b = Instance.new("TextButton")
			b.LayoutOrder = order
			b.Size = UDim2.new(1, -10, 0, 24)
			b.BackgroundTransparency = if id then 0.6 else 1
			b.BackgroundColor3 = Color3.fromRGB(70, 56, 40)
			b.TextColor3 = if id then Color3.fromRGB(240, 230, 210) else Color3.fromRGB(250, 200, 90)
			b.Font = if id then Enum.Font.BuilderSans else Enum.Font.BuilderSansBold
			b.TextSize = 15
			b.TextXAlignment = Enum.TextXAlignment.Left
			b.Text = "  " .. text
			b.Parent = frame
			if id then
				b.Activated:Connect(function()
					local playing = preview and preview:GetAttribute("Id") == tostring(id)
					stopPreview()
					if playing then
						return
					end
					local snd = Instance.new("Sound")
					snd.SoundId = asId(id) or ""
					snd.Volume = 0.6
					snd.Looped = looped == true
					snd:SetAttribute("Id", tostring(id))
					snd.Parent = SoundService
					snd:Play()
					preview = snd
				end)
			end
		end
		row("SOUND BOARD (F7 to close, click a row to play / stop)")
		local moods = {}
		for mood in Sounds.Music do
			table.insert(moods, mood)
		end
		table.sort(moods)
		for _, mood in moods do
			row("Music: " .. mood)
			for i, t in Sounds.Music[mood] do
				row(mood .. " " .. i .. ".  " .. t.name .. "  (" .. t.id .. ")", t.id)
			end
		end
		row("Ambience")
		local beds = {}
		for name in Sounds.Ambience do
			table.insert(beds, name)
		end
		table.sort(beds)
		for _, name in beds do
			local d = Sounds.Ambience[name]
			row(name .. ".  " .. d.name .. "  (" .. d.id .. ")", d.id, true)
		end
		row("Effects")
		local fx = {}
		for name in Sounds.Sfx do
			table.insert(fx, name)
		end
		table.sort(fx)
		for _, name in fx do
			for i, id in Sounds.Sfx[name].ids do
				row(name .. " " .. i .. "  (" .. id .. ")", id)
			end
		end
		sg.Parent = player:WaitForChild("PlayerGui")
		return sg
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= Enum.KeyCode.F7 then
			return
		end
		if not (RunService:IsStudio() or player:GetAttribute("Admin")) then
			return
		end
		if gui then
			gui:Destroy()
			gui = nil
			stopPreview()
		else
			gui = build()
		end
	end)
end

-- Start ----------------------------------------------------------------------------

function Audio.start()
	startedAt = os.clock()
	task.spawn(loadPlaces)
	task.spawn(preload)
	soundBoard()

	-- Special ores (anywhere in the world, including ones events make later).
	task.spawn(function()
		local n = 0
		for _, d in workspace:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("NodeType") then
				watchNode(d)
			end
			n += 1
			if n % 4000 == 0 then
				task.wait()
			end
		end
		workspace.DescendantAdded:Connect(function(d)
			if d:IsA("Model") then
				task.defer(function()
					if d:GetAttribute("NodeType") then
						watchNode(d)
					end
				end)
			end
		end)
	end)

	-- Hits, swings, pickups and the rest the server already tells us about.
	Remotes.HitFeedback.OnClientEvent:Connect(function(target)
		onHit(target)
	end)
	Remotes.Arrow.OnClientEvent:Connect(function(character, from)
		if typeof(from) == "Vector3" then
			if character ~= player.Character then
				Audio.play("BowShot", from)
			end
		end
	end)
	local openChest: any = nil
	Remotes.ChestState.OnClientEvent:Connect(function(model, contents)
		local now = if contents then model else nil
		if now and now ~= openChest then
			Audio.play("ChestOpen")
		end
		openChest = now
	end)
	Remotes.OpenPanel.OnClientEvent:Connect(function(name, model)
		Audio.play("PanelOpen")
		Audio.greet(name, model)
	end)
	Remotes.QuestState.OnClientEvent:Connect(function(_, claimed)
		-- A quest claimed since last time: a little fanfare.
		if type(claimed) == "table" then
			local n = 0
			for _ in claimed do
				n += 1
			end
			local before = (Audio :: any)._claimed
			;(Audio :: any)._claimed = n
			if before and n > before then
				Audio.sting("QuestComplete")
			end
		end
	end)
	local held: any = nil
	Remotes.Inventory.OnClientEvent:Connect(function(_, equipped)
		if equipped ~= held then
			held = equipped
			if equipped then
				Audio.play("Equip")
			end
		end
	end)
	Remotes.KillFeed.OnClientEvent:Connect(function(killer)
		if killer == player.DisplayName then
			Audio.play("Kill")
		end
	end)
	local function near(at: Vector3, within: number): boolean
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		return root ~= nil and (root.Position - at).Magnitude < within
	end
	Remotes.WorldFx.OnClientEvent:Connect(function(kind, a, b, c)
		if kind == "quake" and typeof(a) == "Vector3" then
			if near(a, 900) then
				Audio.play("Rumble", nil, math.clamp(tonumber(c) or 1, 0.3, 1))
			end
		elseif kind == "eruption" and typeof(a) == "Vector3" then
			Audio.play("Eruption", a)
			Audio.event("Eruption", 75, a)
		elseif kind == "bomb" and typeof(a) == "Vector3" then
			Audio.play("FireballWhoosh", a)
		elseif kind == "meteor" and typeof(a) == "Vector3" then
			Audio.play("MeteorWhoosh", if typeof(b) == "Vector3" then b else a)
		elseif kind == "sky" and c == "meteor" then
			Audio.event("Meteor", tonumber(b) or 150, nil)
		elseif kind == "impact" and typeof(a) == "Vector3" then
			if (tonumber(b) or 0) <= 30 then
				Audio.play("SmallImpact", a)
			end
		end
	end)

	-- World announcements: a horn or gong, and the event's music.
	Remotes.WorldEvent.OnClientEvent:Connect(function(text, kind)
		if type(kind) ~= "string" then
			return
		end
		if kind == "eruption" then
			if type(text) == "string" and string.find(text, "about to", 1, true) then
				Audio.sting("EruptionWarning")
				Audio.event("Eruption", 40, nil)
			end
		elseif kind == "meteor" then
			if type(text) == "string" and string.find(text, "shower", 1, true) then
				Audio.sting("MeteorShower")
			end
		elseif kind == "boss" or kind == "lair" then
			Audio.sting("BossHorn")
		elseif kind == "trader" or kind == "trader_rare" or kind == "merchant" then
			Audio.play("TraderArrives")
		end
	end)

	-- Tribes: making, joining and leaving one, and invites.
	local myTribe: string? = nil
	local tribeSeen = false
	Remotes.TribeState.OnClientEvent:Connect(function(list)
		if type(list) ~= "table" then
			return
		end
		local now: string?, chief, size = nil, false, 0
		for _, t in list do
			for _, m in (t.members or {}) do
				if m.id == player.UserId then
					now, chief, size = t.name, m.chief == true, #t.members
				end
			end
		end
		if tribeSeen and now ~= myTribe then
			if now and chief and size <= 1 then
				Audio.sting("TribeCreate")
			elseif now then
				Audio.sting("TribeJoin")
			else
				Audio.play("TribeLeave")
			end
		end
		myTribe, tribeSeen = now, true
	end)
	Remotes.TribeInvite.OnClientEvent:Connect(function()
		Audio.play("TribeInvite")
	end)

	-- Your stats going up.
	local lastLevel = player:GetAttribute("Level")
	player:GetAttributeChangedSignal("Level"):Connect(function()
		local l = player:GetAttribute("Level")
		if type(l) == "number" and type(lastLevel) == "number" and l > lastLevel and player:GetAttribute("DataLoaded") then
			Audio.sting("LevelUp")
		end
		lastLevel = l
	end)
	local lastShells = player:GetAttribute("Shells")
	player:GetAttributeChangedSignal("Shells"):Connect(function()
		local s = player:GetAttribute("Shells")
		if type(s) == "number" and type(lastShells) == "number" and s ~= lastShells then
			Audio.play(if s > lastShells then "Coins" else "Buy")
		end
		lastShells = s
	end)

	-- Buttons click.
	local function hookButton(d: Instance)
		if d:IsA("GuiButton") then
			(d :: GuiButton).Activated:Connect(function()
				Audio.play("Click")
			end)
		end
	end
	local gui = player:WaitForChild("PlayerGui")
	for _, d in gui:GetDescendants() do
		hookButton(d)
	end
	gui.DescendantAdded:Connect(hookButton)

	-- Your character.
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	player.CharacterAdded:Connect(watchCharacter)

	-- Campfires and your own builds.
	task.spawn(function()
		local structures = workspace:WaitForChild("Structures", 120)
		if not structures then
			return
		end
		for _, d in structures:GetChildren() do
			watchStructure(d)
		end
		-- Attributes arrive with the model when it replicates.
		structures.ChildAdded:Connect(watchStructure)
	end)

	task.spawn(animalCalls)

	-- The director: music mood, ambience levels and the underwater muffle.
	local st: State? = nil
	local lastSense = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		if now - lastSense > 0.4 or not st then
			lastSense = now
			st = sense()
			musicTick(moodFor(st :: State))
			heartbeatTick()
			local under = (st :: State).underwater
			local g = if under then -28 else 0
			muffle.HighGain, muffle.MidGain = g, if under then -12 else 0
			ambMuffle.HighGain, ambMuffle.MidGain = g, if under then -6 else 0
		end
		local targets = ambienceTargets(st :: State)
		local k = math.clamp(dt * 0.8, 0, 1) -- about a second and a half to settle
		for name in Sounds.Ambience do
			if name ~= "Heartbeat" and not Sounds.AmbienceIsLoopOnly[name] then
				local want = targets[name] or 0
				local b = beds[name]
				if want > 0.001 and not b then
					b = bed(name)
				end
				if b then
					b.level += (want - b.level) * k
					b.sound.Volume = b.level * b.base
				end
			end
		end
	end)
end

return Audio
