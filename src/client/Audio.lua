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
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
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
Audio.ateAt = 0 -- when Main played the eat sound itself (on the click)
function Audio.ate()
	Audio.ateAt = os.clock()
	Audio.play("Eat")
end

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
	s.Volume = ((def and def.volume) or 0.6) * (volumeScale or 1) * levelGain("sfx", id)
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
		Audio.play(def.layer, at, volumeScale) -- a second sound on top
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

-- The menu score shares the player's regular mixer groups.
local inVoyage = false
local cues: {[string]: Sound} = {}
local voices: {Sound} = {}
local strikeIndex = 0

function Audio.prepareVoyage()
	if cues.Tension then return end
	local function cue(name: string, id: number, bus: string)
		local clip = Instance.new("Sound")
		clip.Name = "Voyage_" .. name
		clip.SoundId = "rbxassetid://" .. tostring(id)
		clip.SoundGroup = group(bus)
		clip.Volume = 0
		clip.Parent = SoundService
		cues[name] = clip
	end
	cue("Tension", Sounds.Music.EventEruption[3].id, "Music")
	cue("Dawn", Sounds.Music.EventMeteor[1].id, "Music")
	cue("Surf", Sounds.Ambience.Sea.id, "Ambience")
	cue("Gust", Sounds.Ambience.Wind.id, "Ambience")
	cue("Pulse", Sounds.Ambience.Heartbeat.id, "Effects")
	cue("Rumble", Sounds.Sfx.Rumble.ids[1], "Effects")
	cue("Rush", Sounds.Sfx.MeteorWhoosh.ids[1], "Effects")
	cue("Thunder", Sounds.Sfx.Boom.ids[1], "Effects")
	cue("Ring", Sounds.Sfx.HitMetal.ids[1], "Effects")
	cue("Strike", Sounds.Sfx.HitMetal.ids[2], "Effects")
	local list = {}
	for _,clip in cues do table.insert(list,clip) end
	task.spawn(pcall,game:GetService("ContentProvider").PreloadAsync,game:GetService("ContentProvider"),list)
end

function Audio.strikeLogo()
	Audio.prepareVoyage()
	-- Six overlapping impacts, each with a short body and a ringing overtone.
	strikeIndex = strikeIndex%6+1
	local pitch = 0.97 + math.random()*0.07
	for i,name in {"Strike","Ring"} do
		local slot = 2*strikeIndex+i-2
		local sound = voices[slot]
		if not sound then
			sound = cues[name]:Clone()
			sound.Parent = SoundService
			voices[slot] = sound
		end
		sound:Stop()
		sound.PlaybackSpeed = pitch*(if i==1 then 0.81 else 1.21)
		sound.Volume = if i==1 then 0.48 else 0.31
		sound:Play()
		TweenService:Create(sound,TweenInfo.new(if i==1 then 0.31 else 0.83,Enum.EasingStyle.Quad),{Volume=0}):Play()
	end
end

function Audio.voyage(active: boolean)
	inVoyage = active
	if active then
		Audio.prepareVoyage()
		for name,s in cues do
			if name ~= "Ring" and name ~= "Strike" then
				s:Stop()
				TweenService:Create(s,TweenInfo.new(0),{Volume=0}):Play()
			end
		end
		if current then fadeOut(current,0.38) end
		current,currentMood = nil,nil
	else
		for _,s in cues do
			if s.Playing then
				local fade = TweenService:Create(s,TweenInfo.new(0.32),{Volume=0})
				fade.Completed:Once(function()
					if not inVoyage and s.Parent then s:Stop() end
				end)
				fade:Play()
			end
		end
	end
end

-- Volume envelopes follow the picture clock, including on slow frames.
function Audio.score(t: number)
	local function ramp(a: number,b: number): number
		local x = math.clamp((t-a)/(b-a),0,1)
		return x*x*(3-2*x)
	end
	local function layer(name: string,start: number,finish: number,level: number,speed: number)
		local s = cues[name]
		if t<start or t>=finish then
			if s.Playing then s:Stop() end
			return
		end
		if not s.Playing then
			s.Looped = true
			-- The surf recording has a long fade-in before its first breaker.
			s.TimePosition = if name == "Surf" then 5.2 else 0
			s:Play()
		end
		s.PlaybackSpeed,s.Volume = speed,level
	end
	local build = ramp(0.35,3.88)
	local cut = 1-ramp(3.91,4.02)
	layer("Tension",0,4.02,(0.12+0.58*build)*cut,1)
	layer("Gust",0,4.02,(0.11+0.23*build)*cut,0.85+0.25*build)
	layer("Pulse",0.65,4.02,0.48*ramp(0.65,2.7)*cut,0.84+0.53*build)
	layer("Rumble",1.3,4.02,0.49*ramp(1.3,3.9)*cut,0.83)
	layer("Rush",2.57,3.35,0.32*ramp(2.57,3.05)*(1-ramp(3.08,3.35)),1.18)
	layer("Thunder",3.04,4.02,0.62*cut,0.88)
	layer("Surf",4.4,14.05,0.64*ramp(4.4,5.48)*(1-0.82*ramp(7.1,9.7)),0.94)
	layer("Dawn",6.4,14.05,0.51*ramp(6.4,9.65),1)
end

function Audio.releaseVoyage()
	for _,s in voices do s:Destroy() end
	for _,s in cues do s:Destroy() end
	table.clear(voices)
	table.clear(cues)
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
					-- A sleeping boss in its lair stays quiet until you're close or it's been hit.
					local hurt = (m:GetAttribute("HP") or 0) < (m:GetAttribute("MaxHP") or math.huge)
					local range = if hurt then Sounds.BossMusicRange else Sounds.BossCloseRange
					if pp and (pp.Position - root.Position).Magnitude < range then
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
-- A world event (eruption, meteor shower) takes over the music for a while and
-- brings its own sound bed (a rumble, a shimmer in the sky).
function Audio.event(kind: string, seconds: number)
	if kind ~= eventKind and os.clock() < eventUntil then
		eventUntil = 0 -- a newer event takes over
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

local function nodeSound(nodeType: string): string
	for _, rule in Sounds.NodeHits do
		if string.find(nodeType, rule[1], 1, true) then
			return rule[2]
		end
	end
	return "HitStone"
end

local watchedNodes: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function onHit(target: Instance?)
	if not target or not target:IsA("Model") then
		return
	end
	local model = target :: Model
	local pp = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local node = model:GetAttribute("NodeType")
	if type(node) == "string" then
		local hitName = nodeSound(node)
		Audio.play(hitName, pp)
		if not watchedNodes[model] then
			watchedNodes[model] = true
			model:GetAttributeChangedSignal("Depleted"):Connect(function()
				if model:GetAttribute("Depleted") == true then
					local p2 = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
					local fell = if hitName == "ChopWood" then "TreeFall" elseif hitName == "HitStone" then "RockBreak" else nil
					if fell then
						Audio.play(fell, p2)
					end
				end
			end)
		end
	elseif model:GetAttribute("StructureType") then
		local kind = string.lower(tostring(model:GetAttribute("StructureType")))
		Audio.play(if string.find(kind, "stone") then "HitStone" else "HitWoodStructure", pp)
	else
		Audio.play("HitFlesh", pp)
		local kind = model:GetAttribute("AnimalType")
		if type(kind) == "string" and Sounds.AnimalHurt[kind] then
			Audio.play(Sounds.AnimalHurt[kind], pp)
		end
	end
end

-- Your own hits sound the moment you click; the server's echo of them is skipped.
local ownHitAt: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
function Audio.localHit(target: Instance?)
	if target then
		ownHitAt[target] = os.clock()
		onHit(target)
	end
end

-- An NPC says hi: a few quick blips at that NPC's own pitch.
local function nameHash(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 100003
	end
	return h
end
function Audio.greet(npc: Instance?)
	local name = "npc"
	local at: Instance? = nil
	if npc then
		local n = npc:GetAttribute("NpcName")
		name = if type(n) == "string" then n else npc.Name
		if npc:IsA("Model") then
			at = npc.PrimaryPart or npc:FindFirstChild("Head") or npc:FindFirstChildWhichIsA("BasePart", true)
		elseif npc:IsA("BasePart") then
			at = npc
		end
	end
	local base = 0.75 + (nameHash(name) % 1000) / 1000 * 0.75
	local count = math.random(3, 5)
	local function blip(i: number)
		local s = Audio.play("NpcBlip", at)
		if s then
			s.PlaybackSpeed = base + (math.random() - 0.5) * 0.1
		end
		if i < count then
			task.delay(0.07 + math.random() * 0.03, blip, i + 1)
		end
	end
	blip(1)
end

-- NPC voices (Sounds.Voices): the dialogue box asks for a voice when it opens, then
-- plays one blip per letter or two. Each blip cuts off the one before, so fast talk
-- stays crisp instead of piling up.
function Audio.voiceFor(name: string?, npc: Instance?): any
	local voices = Sounds.Voices
	local npcName = npc and npc:GetAttribute("NpcName")
	local v = (name and voices[name]) or (type(npcName) == "string" and voices[npcName]) or nil
	if not v then
		local d = voices.default
		v = table.clone(d)
		v.pitch = d.pitch * (0.8 + (nameHash(name or "npc") % 1000) / 1000 * 0.5)
	end
	local id = asId(Sounds.VoiceWaves[v.wave or "plain"]) or asId(Sounds.Sfx.NpcBlip.ids[1])
	if id then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync({ id })
			end)
		end)
	end
	return v
end

local lastBlip: Sound? = nil
function Audio.voiceBlip(voice: any)
	local wave = voice.wave or "plain"
	local own = asId(Sounds.VoiceWaves[wave])
	local id = own or asId(Sounds.Sfx.NpcBlip.ids[1])
	if not id then
		return
	end
	if lastBlip then
		lastBlip:Destroy()
	end
	local s = Instance.new("Sound")
	s.Name = "VoiceBlip"
	s.SoundId = id
	s.Volume = (voice.volume or Sounds.Voices.default.volume or 0.3) * (if own then 1 else 1.3)
	s.PlaybackSpeed = (voice.pitch or 1) * (0.96 + math.random() * 0.08)
	s.SoundGroup = group("Effects")
	if not own then
		-- Stand-ins for our own waves until they're uploaded.
		if wave == "gruff" then
			local e = Instance.new("DistortionSoundEffect")
			e.Level = 0.45
			e.Parent = s
		elseif wave == "soft" then
			local e = Instance.new("EqualizerSoundEffect")
			e.HighGain, e.MidGain, e.LowGain = -14, -2, 3
			e.Parent = s
		elseif wave == "bubbly" then
			local e = Instance.new("ChorusSoundEffect")
			e.Depth, e.Mix, e.Rate = 0.4, 0.6, 6
			e.Parent = s
		end
	end
	if voice.echo then
		local e = Instance.new("ReverbSoundEffect")
		e.DecayTime, e.WetLevel, e.DryLevel = 0.9, -8, 0
		e.Priority = 2
		e.Parent = s
	end
	s.Parent = SoundService
	s:Play()
	lastBlip = s
	Debris:AddItem(s, if voice.echo then 1.5 else 0.6)
end

local function nearestNpc(within: number): Instance?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local best, bestD = nil, within
	for _, m in CollectionService:GetTagged("NPC") do
		local part = if m:IsA("Model") then (m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)) elseif m:IsA("BasePart") then m else nil
		if part then
			local d = (part.Position - root.Position).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

-- Special ores hum (and now and then sparkle) while you stand near one.
local function oreAuras()
	local candidates: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any
	local function consider(d: Instance)
		if d:IsA("Model") then
			local node = d:GetAttribute("NodeType")
			if type(node) == "string" then
				for _, rule in Sounds.OreAuras do
					if string.find(node, rule[1], 1, true) then
						candidates[d] = rule[2]
						break
					end
				end
			end
		end
	end
	for _, d in workspace:GetDescendants() do
		consider(d)
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			task.defer(consider, d) -- attributes land just after the model does
		end
	end)
	local loops: { [string]: Sound } = {}
	local nextSparkle = 0
	local range = Sounds.OreAuraRange
	while true do
		task.wait(0.5)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local nearest: { [string]: number } = {}
		local closestPart: BasePart? = nil
		local closestD = range
		if root then
			for m, key in candidates do
				if m.Parent and m:GetAttribute("Depleted") ~= true then
					local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
					if part then
						local d = (part.Position - root.Position).Magnitude
						if d < range and d < (nearest[key] or math.huge) then
							nearest[key] = d
						end
						if d < closestD then
							closestD, closestPart = d, part
						end
					end
				end
			end
		end
		for _, rule in Sounds.OreAuras do
			local key = rule[2]
			local def = Sounds.Ambience[key]
			if def then
				local d = nearest[key]
				local s = loops[key]
				if d and not s then
					s = Instance.new("Sound")
					s.Name = key
					s.SoundId = "rbxassetid://" .. tostring(def.id)
					s.Looped = true
					s.Volume = 0
					s.PlaybackSpeed = def.speed or 1
					s.SoundGroup = group("Ambience")
					s.Parent = SoundService
					s:Play()
					loops[key] = s
				end
				if s then
					local target = if d then (def.volume or 0.4) * (1 - d / range) else 0
					TweenService:Create(s, TweenInfo.new(0.5), { Volume = target }):Play()
				end
			end
		end
		if closestPart and os.clock() > nextSparkle then
			nextSparkle = os.clock() + 6 + math.random() * 6
			Audio.play("OreSparkle", closestPart)
		end
	end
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
	soundBoard()
	startedAt = os.clock()
	task.spawn(loadPlaces)

	-- Hits, swings, pickups and the rest the server already tells us about.
	Remotes.HitFeedback.OnClientEvent:Connect(function(target)
		local mine = typeof(target) == "Instance" and ownHitAt[target]
		if mine and os.clock() - mine < 0.5 then
			return -- already played when you clicked
		end
		onHit(target)
	end)
	-- Load every effect now so none waits on its first play.
	task.spawn(function()
		local list: { Instance } = {}
		local seen: { [any]: boolean } = {}
		for _, def in Sounds.Sfx do
			for _, id in def.ids do
				if not seen[id] then
					seen[id] = true
					local s = Instance.new("Sound")
					s.SoundId = "rbxassetid://" .. tostring(id)
					table.insert(list, s)
				end
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
	task.spawn(oreAuras)
	Remotes.Arrow.OnClientEvent:Connect(function(character, from)
		if typeof(from) == "Vector3" then
			Audio.play("BowShot", if character == player.Character then nil else from)
		end
	end)
	Remotes.Notify.OnClientEvent:Connect(function(text, style)
		if type(text) ~= "string" then
			return
		end
		local lower = string.lower(text)
		for _, rule in Sounds.NoticeSounds do
			if (rule.style == nil or rule.style == style) and string.find(lower, rule.match, 1, true) then
				Audio.play(rule.sound)
				return
			end
		end
		if string.sub(text, 1, 8) == "Crafted " then
			Audio.play("Craft")
		elseif style == "warn" then
			Audio.play("Error")
		elseif style == "good" then
			Audio.play("NotifyGood")
		else
			Audio.play("NotifyInfo")
		end
	end)
	Remotes.WorldEvent.OnClientEvent:Connect(function(text, kind)
		if type(text) ~= "string" then
			return
		end
		if string.find(text, " founded the tribe ", 1, true) and string.sub(text, 1, #player.DisplayName) == player.DisplayName then
			Audio.sting("TribeFounded")
		elseif kind == "eruption" and string.find(text, "about to", 1, true) then
			Audio.sting("EruptionWarning")
		elseif kind == "meteor" and string.find(text, "shower", 1, true) then
			Audio.sting("MeteorShower")
		elseif kind == "boss" or kind == "lair" then
			Audio.sting("BossHorn")
		else
			Audio.play("WorldNews")
		end
	end)
	-- Tribes: joining or leaving one (founding has its own sting above), and invites.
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
		if tribeSeen and now ~= myTribe and not (now and chief and size <= 1) then
			if now then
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
		if name == "shop" or name == "quests" or name == "wanderer" then
			Audio.greet(if typeof(model) == "Instance" then model else nearestNpc(20))
		end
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
			if near(a, Sounds.EventMusicRange) then
				Audio.event("Eruption", 75)
			end
		elseif kind == "bomb" and typeof(a) == "Vector3" then
			Audio.play("FireballWhoosh", a)
		elseif kind == "meteor" and typeof(a) == "Vector3" then
			Audio.play("MeteorWhoosh", if typeof(b) == "Vector3" then b else a)
		elseif kind == "sky" and c == "meteor" then
			Audio.event("Meteor", tonumber(b) or 150)
		elseif kind == "impact" and typeof(a) == "Vector3" then
			if (tonumber(b) or 0) <= 30 then
				Audio.play("SmallImpact", a)
			end
		end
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
	local lastHunger = player:GetAttribute("Hunger")
	player:GetAttributeChangedSignal("Hunger"):Connect(function()
		local h = player:GetAttribute("Hunger")
		if type(h) == "number" and type(lastHunger) == "number" and h > lastHunger + 0.5 and os.clock() - Audio.ateAt > 1 then
			Audio.play("Eat")
		end
		lastHunger = h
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
		if d:IsA("GuiButton") and d.Name ~= "Strike" then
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
			if not inVoyage then musicTick(moodFor(st :: State)) end
			heartbeatTick()
			local under = (st :: State).underwater
			local g = if under then -28 else 0
			muffle.HighGain, muffle.MidGain = g, if under then -12 else 0
			ambMuffle.HighGain, ambMuffle.MidGain = g, if under then -6 else 0
		end
		local targets = if inVoyage then {} else ambienceTargets(st :: State)
		local k = math.clamp(dt * (if inVoyage then 12 else 0.8), 0, 1) -- about a second and a half to settle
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
