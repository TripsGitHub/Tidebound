-- Your settings: sound, camera, visuals and the combat read-outs. Kept with your save
-- (the server stores the JSON in the "Settings" attribute), applied here on the client.
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local Settings = {}

export type Key = string

-- What the settings screen shows, in order. kind "slider": min..max (step); "toggle".
Settings.LIST = {
	{ section = "Sound" },
	{ key = "volume", kind = "slider", label = "Sound effects", min = 0, max = 100, step = 5, default = 80, suffix = "%" },
	{ key = "music", kind = "slider", label = "Music", min = 0, max = 100, step = 5, default = 60, suffix = "%" },
	{ key = "ambience", kind = "slider", label = "Ambience", min = 0, max = 100, step = 5, default = 80, suffix = "%" },
	{ section = "Camera" },
	{ key = "hands", kind = "toggle", label = "First-person hands", default = true, hint = "Zoom all the way in to see your hands." },
	{ key = "farBlur", kind = "slider", label = "Distance blur", min = 0, max = 100, step = 5, default = 20, suffix = "%" },
	{ key = "fov", kind = "slider", label = "Field of view", min = 50, max = 100, step = 1, default = 62, suffix = "" },
	{ section = "Visuals" },
	{ key = "lowDetail", kind = "toggle", label = "Low detail mode", default = false, hint = "Hides grass tufts, small props and particles. Faster on phones." },
	{ key = "shadows", kind = "toggle", label = "Shadows", default = true },
	{ key = "glow", kind = "toggle", label = "Bloom and sun rays", default = true },
	{ key = "uiScale", kind = "slider", label = "Interface size", min = 60, max = 130, step = 5, default = 100, suffix = "%" },
	{ key = "autoPickupOn", kind = "toggle", label = "Auto pick up", default = false, hint = "Grab things as you walk over them (not what you dropped)." },
	{ section = "Combat" },
	{ key = "damageNumbers", kind = "toggle", label = "Damage numbers", default = true, hint = "The numbers over what you hit." },
	{ key = "healthMarkers", kind = "toggle", label = "Your hurt and heal markers", default = true },
	{ key = "killFeed", kind = "toggle", label = "Kill feed", default = true },
	{ key = "hitFlash", kind = "toggle", label = "Hit indicators", default = true, hint = "The flash on whatever you hit." },
}

local defaults: { [string]: any } = {}
for _, s in Settings.LIST do
	if s.key then
		defaults[s.key] = s.default
	end
end

local values: { [string]: any } = table.clone(defaults)
local changed = Instance.new("BindableEvent")
Settings.Changed = changed.Event -- (key, value)

function Settings.get(key: string): any
	local v = values[key]
	if v == nil then
		return defaults[key]
	end
	return v
end

-- Sounds: everything the game plays goes into one of two groups, so the sliders
-- turn them up and down together. Ambience is the wind, sea, birds and so on.
local groups = {}
local function group(name: string): SoundGroup
	local g = groups[name]
	if not g then
		-- Audio.lua may have made it already.
		local found = SoundService:FindFirstChild("Tidebound" .. name)
		if found and found:IsA("SoundGroup") then
			groups[name] = found
			return found
		end
		g = Instance.new("SoundGroup")
		g.Name = "Tidebound" .. name
		g.Parent = SoundService
		groups[name] = g
	end
	return g
end

local function sortSound(s: Sound)
	if s.SoundGroup then
		return
	end
	local ambient = s.Looped or s:FindFirstAncestor("Ambience") ~= nil or s:FindFirstAncestor("AmbientAir") ~= nil
	s.SoundGroup = group(if ambient then "Ambience" else "Effects")
end

-- Low detail: hide the small stuff and stop the particles.
local hidden: { [Instance]: boolean } = {}
local function lowDetailPart(p: Instance, on: boolean)
	if p:IsA("BasePart") then
		p.LocalTransparencyModifier = if on then 1 else 0
	elseif p:IsA("ParticleEmitter") or p:IsA("Fire") or p:IsA("Smoke") or p:IsA("Sparkles") then
		if on then
			if (p :: any).Enabled then
				hidden[p] = true
				(p :: any).Enabled = false
			end
		elseif hidden[p] then
			hidden[p] = nil;
			(p :: any).Enabled = true
		end
	end
end

local function applyLowDetail()
	local on = Settings.get("lowDetail")
	for _, name in { "Decor", "Ambient" } do
		local f = workspace:FindFirstChild(name)
		if f then
			for _, d in f:GetDescendants() do
				lowDetailPart(d, on)
			end
		end
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("ParticleEmitter") and not d:FindFirstAncestorWhichIsA("Model") then
			lowDetailPart(d, on)
		end
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Enabled = not on
	end
end

-- The map streams in round you (StreamingEnabled), so decor that arrives after the
-- setting was applied gets it too.
workspace.DescendantAdded:Connect(function(d)
	if not Settings.get("lowDetail") then
		return
	end
	if d:FindFirstAncestor("Decor") or d:FindFirstAncestor("Ambient") then
		lowDetailPart(d, true)
	elseif d:IsA("ParticleEmitter") and not d:FindFirstAncestorWhichIsA("Model") then
		lowDetailPart(d, true)
	end
end)

local depth = Instance.new("DepthOfFieldEffect")
depth.Name = "TideboundDistance"
depth.FocusDistance = 40
depth.InFocusRadius = 65
depth.NearIntensity = 0

local function apply(key: string?)
	local v = function(k)
		return Settings.get(k)
	end
	if not key or key == "volume" then
		group("Effects").Volume = v("volume") / 100
	end
	if not key or key == "ambience" then
		group("Ambience").Volume = v("ambience") / 100
	end
	if not key or key == "music" then
		group("Music").Volume = v("music") / 100
	end
	if not key or key == "fov" then
		local cam = workspace.CurrentCamera
		if cam then
			cam.FieldOfView = v("fov")
		end
	end
	if not key or key == "shadows" then
		Lighting.GlobalShadows = v("shadows")
	end
	if not key or key == "farBlur" or key == "lowDetail" then
		local amount = v("farBlur")
		depth.FarIntensity = if type(amount) == "number" then math.clamp(amount / 100, 0, 1) else 0
		depth.Enabled = depth.FarIntensity > 0 and not v("lowDetail")
		depth.Parent = Lighting
	end
	if not key or key == "glow" then
		for _, e in Lighting:GetChildren() do
			if e:IsA("BloomEffect") or e:IsA("SunRaysEffect") then
				e.Enabled = v("glow")
			end
		end
	end
	if not key or key == "lowDetail" then
		applyLowDetail()
	end
end

local saveQueued = false
local lastSent: string? = nil
function Settings.set(key: string, value: any)
	if defaults[key] == nil or values[key] == value then
		return
	end
	values[key] = value
	apply(key)
	changed:Fire(key, value)
	-- Saved a moment after you stop changing things.
	if not saveQueued then
		saveQueued = true
		task.delay(1.5, function()
			saveQueued = false
			lastSent = HttpService:JSONEncode(values)
			Remotes.SaveSettings:FireServer(lastSent)
		end)
	end
end

local function loadFrom(text: any)
	if type(text) ~= "string" or text == lastSent then
		return
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(data) ~= "table" then
		return
	end
	for k, v in data do
		if defaults[k] ~= nil and type(v) == type(defaults[k]) then
			values[k] = v
			changed:Fire(k, v)
		end
	end
	apply(nil)
end

function Settings.start()
	local player = Players.LocalPlayer
	for _, d in game:GetDescendants() do
		local ok, isSound = pcall(function()
			return d:IsA("Sound")
		end)
		if ok and isSound then
			sortSound(d)
		end
	end
	game.DescendantAdded:Connect(function(d)
		local ok, isSound = pcall(function()
			return d:IsA("Sound")
		end)
		if ok and isSound then
			task.defer(sortSound, d)
		elseif Settings.get("lowDetail") and (d:IsA("ParticleEmitter") or d:IsA("BasePart")) then
			if d:FindFirstAncestor("Decor") or d:FindFirstAncestor("Ambient") then
				task.defer(lowDetailPart, d, true)
			end
		end
	end)
	loadFrom(player:GetAttribute("Settings"))
	player:GetAttributeChangedSignal("Settings"):Connect(function()
		loadFrom(player:GetAttribute("Settings"))
	end)
	apply(nil)
	-- Other scripts set the field of view once at start; keep ours.
	task.delay(3, function()
		apply("fov")
	end)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		apply("fov")
	end)
end

return Settings
