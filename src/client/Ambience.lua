--!strict
-- The look of the world through the day, on this client only.
--
-- The server only turns the clock (Lighting.ClockTime). Here the light, sky, haze,
-- clouds and colour grading follow it through dawn, a contrasty golden day, a warm
-- low sun, a mauve dusk and a moonlit night: deep purple sky, a big crisp moon, dark
-- clouds, near-black water, and ground still readable in cool blue moonlight.
--
-- It also adds the small life in the air round the player (pollen and leaves by day,
-- fireflies at night, snow on frozen ground, embers near lava) and the underwater
-- feel when the camera goes under: a blue-green grade, thick fog, a little blur,
-- bubbles drifting up and shafts of light from the surface.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ambience = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- One look per time of day. Keys are hours; values blend between neighbours.
type Look = {
	brightness: number,
	exposure: number,
	ambient: Color3,
	outdoor: Color3,
	atmoColor: Color3,
	atmoDecay: Color3,
	density: number,
	haze: number,
	glare: number,
	tint: Color3,
	contrast: number,
	saturation: number,
	bloom: number,
	rays: number,
	clouds: Color3,
	cover: number,
	water: Color3,
}

local KEYS: { { h: number, look: Look } } = {
	{ h = 0, look = { -- midnight
		brightness = 1.6, exposure = 0.25,
		ambient = rgb(38, 40, 66), outdoor = rgb(78, 90, 136),
		atmoColor = rgb(104, 70, 146), atmoDecay = rgb(52, 32, 86), density = 0.36, haze = 2.4, glare = 0,
		tint = rgb(204, 200, 255), contrast = 0.16, saturation = -0.06, bloom = 0.45, rays = 0.02,
		clouds = rgb(48, 42, 70), cover = 0.62, water = rgb(14, 26, 44),
	} },
	{ h = 4.8, look = { -- deep night before dawn
		brightness = 1.6, exposure = 0.25,
		ambient = rgb(40, 42, 70), outdoor = rgb(80, 92, 140),
		atmoColor = rgb(108, 74, 150), atmoDecay = rgb(54, 34, 88), density = 0.36, haze = 2.4, glare = 0,
		tint = rgb(206, 202, 255), contrast = 0.16, saturation = -0.06, bloom = 0.45, rays = 0.02,
		clouds = rgb(52, 46, 74), cover = 0.6, water = rgb(16, 28, 48),
	} },
	{ h = 6.2, look = { -- dawn: pink haze, long shadows
		brightness = 2.2, exposure = 0.15,
		ambient = rgb(70, 56, 64), outdoor = rgb(150, 118, 122),
		atmoColor = rgb(250, 190, 170), atmoDecay = rgb(170, 116, 136), density = 0.29, haze = 1.6, glare = 1.0,
		tint = rgb(255, 232, 224), contrast = 0.14, saturation = 0.06, bloom = 0.5, rays = 0.2,
		clouds = rgb(255, 196, 186), cover = 0.5, water = rgb(70, 110, 140),
	} },
	-- Daytime: a strong warm sun with cool blue sky-light in the shade, so the side
	-- of a hill or tree facing away from the sun is shaded rather than flat, a little
	-- more contrast and saturation so the grass pops, and a lighter haze.
	{ h = 8.5, look = { -- morning
		brightness = 3.1, exposure = 0.1,
		ambient = rgb(64, 66, 76), outdoor = rgb(118, 130, 152),
		atmoColor = rgb(240, 228, 204), atmoDecay = rgb(206, 188, 156), density = 0.24, haze = 1.6, glare = 1.6,
		tint = rgb(255, 244, 226), contrast = 0.12, saturation = 0.06, bloom = 0.7, rays = 0.14,
		clouds = rgb(252, 248, 240), cover = 0.45, water = rgb(84, 150, 156),
	} },
	{ h = 12.5, look = { -- midday
		brightness = 3.2, exposure = 0.08,
		ambient = rgb(62, 66, 78), outdoor = rgb(116, 130, 154),
		atmoColor = rgb(238, 230, 210), atmoDecay = rgb(200, 190, 164), density = 0.23, haze = 1.5, glare = 1.4,
		tint = rgb(255, 246, 230), contrast = 0.12, saturation = 0.07, bloom = 0.65, rays = 0.12,
		clouds = rgb(255, 252, 246), cover = 0.42, water = rgb(80, 152, 160),
	} },
	{ h = 16.3, look = { -- golden afternoon
		brightness = 3.3, exposure = 0.1,
		ambient = rgb(68, 64, 74), outdoor = rgb(124, 122, 146),
		atmoColor = rgb(244, 228, 200), atmoDecay = rgb(208, 184, 148), density = 0.23, haze = 1.6, glare = 1.3,
		tint = rgb(255, 242, 220), contrast = 0.13, saturation = 0.08, bloom = 0.65, rays = 0.16,
		clouds = rgb(255, 236, 210), cover = 0.44, water = rgb(88, 142, 146),
	} },
	{ h = 18.2, look = { -- sunset: deep orange to rose
		brightness = 2.4, exposure = 0.12,
		ambient = rgb(68, 48, 56), outdoor = rgb(156, 106, 100),
		atmoColor = rgb(250, 182, 136), atmoDecay = rgb(160, 104, 118), density = 0.28, haze = 1.6, glare = 1.1,
		tint = rgb(255, 230, 214), contrast = 0.16, saturation = 0.06, bloom = 0.5, rays = 0.22,
		clouds = rgb(240, 150, 140), cover = 0.48, water = rgb(70, 90, 120),
	} },
	{ h = 19.6, look = { -- dusk: mauve sky, first stars
		brightness = 1.8, exposure = 0.22,
		ambient = rgb(46, 40, 66), outdoor = rgb(98, 90, 134),
		atmoColor = rgb(132, 92, 140), atmoDecay = rgb(58, 38, 80), density = 0.33, haze = 1.8, glare = 0.4,
		tint = rgb(220, 210, 255), contrast = 0.16, saturation = -0.04, bloom = 0.5, rays = 0.06,
		clouds = rgb(96, 70, 108), cover = 0.55, water = rgb(26, 36, 62),
	} },
	{ h = 24, look = nil :: any }, -- filled in below: same as midnight
}
KEYS[#KEYS].look = KEYS[1].look

local function lerpLook(a: Look, b: Look, t: number): Look
	local out = {} :: any
	for k, va in a :: any do
		local vb = (b :: any)[k]
		if typeof(va) == "Color3" then
			out[k] = (va :: Color3):Lerp(vb, t)
		else
			out[k] = va + (vb - va) * t
		end
	end
	return out
end

local function lookAt(hour: number): Look
	for i = 1, #KEYS - 1 do
		local a, b = KEYS[i], KEYS[i + 1]
		if hour >= a.h and hour <= b.h then
			local t = (hour - a.h) / (b.h - a.h)
			t = t * t * (3 - 2 * t) -- ease, so each look holds for a while
			return lerpLook(a.look, b.look, t)
		end
	end
	return KEYS[1].look
end

local function getOrMake(parent: Instance, className: string, name: string?): any
	local found = if name then parent:FindFirstChild(name) else parent:FindFirstChildOfClass(className)
	if found then
		return found
	end
	local inst = Instance.new(className)
	if name then
		inst.Name = name
	end
	inst.Parent = parent
	return inst
end

-- Particles -------------------------------------------------------------------------
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Enabled = false
	e.LightInfluence = 1
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function fade(a: number, b: number, c: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, a), NumberSequenceKeypoint.new(0.8, b), NumberSequenceKeypoint.new(1, c) })
end

local tween = game:GetService("TweenService")
local debris = game:GetService("Debris")
local function beads(submerged: boolean)
	local gui = Instance.new("ScreenGui")
	gui.Name = "TideboundSpray"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -2
	gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	debris:AddItem(gui, 2)
	for i = 1, if submerged then 4 else 12 do
		local bead = Instance.new("Frame")
		local radius = math.random(5,16)
		local x = if submerged then 0.5 + (if i%2==0 then 1 else -1)*math.random(12,38)/100 else math.random()
		local y = if submerged then 1.04 else math.random()*0.66
		bead.Position = UDim2.fromScale(x,y)
		bead.Size = UDim2.fromOffset(radius, if submerged then radius else radius*1.35)
		bead.BackgroundColor3 = rgb(175,231,255)
		bead.BackgroundTransparency = 0.86
		bead.BorderSizePixel = 0
		bead.Parent = gui
		Instance.new("UICorner",bead).CornerRadius = UDim.new(1,0)
		local edge = Instance.new("UIStroke",bead)
		edge.Color = rgb(230,254,255)
		edge.Transparency = 0.55
		local gleam = Instance.new("Frame",bead)
		gleam.Size = UDim2.fromScale(0.27,0.16)
		gleam.Position = UDim2.fromScale(0.18,0.15)
		gleam.BackgroundTransparency = 0.34
		gleam.BorderSizePixel = 0
		Instance.new("UICorner",gleam).CornerRadius = UDim.new(1,0)
		local info = TweenInfo.new(0.8+math.random()*0.9,Enum.EasingStyle.Sine,if submerged then Enum.EasingDirection.Out else Enum.EasingDirection.In)
		tween:Create(bead,info,{Position=UDim2.fromScale(x+math.random(-3,3)/100,y+(if submerged then -0.92 else 0.32)),BackgroundTransparency=1}):Play()
		tween:Create(gleam,info,{BackgroundTransparency=1}):Play()
		tween:Create(edge,info,{Transparency=1}):Play()
	end
end

function Ambience.start()
	local terrain = workspace.Terrain
	local camera = workspace.CurrentCamera
	local atmosphere = getOrMake(Lighting, "Atmosphere") :: Atmosphere
	local bloom = getOrMake(Lighting, "BloomEffect") :: BloomEffect
	local rays = getOrMake(Lighting, "SunRaysEffect") :: SunRaysEffect
	local grade = getOrMake(Lighting, "ColorCorrectionEffect", "ColorCorrectionEffect") :: ColorCorrectionEffect
	local sky = getOrMake(Lighting, "Sky") :: Sky
	local clouds = getOrMake(terrain, "Clouds") :: Clouds
	local underGrade = getOrMake(Lighting, "ColorCorrectionEffect", "Underwater") :: ColorCorrectionEffect
	local underBlur = getOrMake(Lighting, "BlurEffect", "UnderwaterBlur") :: BlurEffect
	underGrade.Enabled, underBlur.Enabled = false, false
	underBlur.Size = 5
	underGrade.TintColor = rgb(150, 220, 230)
	underGrade.Saturation = -0.1
	underGrade.Contrast = 0.1
	underGrade.Brightness = -0.04

	-- A slightly narrower view than Roblox's 70: the world reads bigger round you.
	camera.FieldOfView = 62
	sky.MoonAngularSize = 22 -- big and crisp, like the reference
	sky.SunAngularSize = 16
	sky.StarCount = 3000
	sky.CelestialBodiesShown = true
	clouds.Density = 0.55

	-- A box of air round the player that the life in the air spawns in.
	local air = Instance.new("Part")
	air.Name = "AmbientAir"
	air.Anchored, air.CanCollide, air.CanQuery, air.CanTouch = true, false, false, false
	air.Transparency = 1
	air.Size = Vector3.new(90, 18, 90)
	air.Parent = camera
	local fx = {
		pollen = emitter(air, {
			Texture = SPARK, Color = ColorSequence.new(rgb(255, 244, 196)), LightEmission = 0.6,
			Size = NumberSequence.new(0.12, 0.08), Transparency = fade(0.3, 0.4, 1),
			Lifetime = NumberRange.new(6, 10), Rate = 22, Speed = NumberRange.new(0.3, 1),
			SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.6, 0.05, 0.3),
			RotSpeed = NumberRange.new(-40, 40),
		}),
		leaves = emitter(air, {
			Texture = SMOKE, Color = ColorSequence.new(rgb(170, 190, 80), rgb(210, 150, 60)), LightEmission = 0,
			Size = NumberSequence.new(0.35, 0.3), Transparency = fade(0.1, 0.2, 1), Squash = NumberSequence.new(0.6),
			Lifetime = NumberRange.new(5, 8), Rate = 3, Speed = NumberRange.new(1, 3),
			SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(2, -1.2, 1),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-180, 180),
		}),
		fireflies = emitter(air, {
			Texture = SPARK, Color = ColorSequence.new(rgb(210, 255, 120)), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0.1) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(4, 7), Rate = 14, Speed = NumberRange.new(0.4, 1.4),
			SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 0.15, 0),
		}),
		snow = emitter(air, {
			Texture = SPARK, Color = ColorSequence.new(rgb(255, 255, 255)), LightEmission = 0.3,
			Size = NumberSequence.new(0.22, 0.16), Transparency = fade(0.1, 0.2, 1),
			Lifetime = NumberRange.new(5, 8), Rate = 70, Speed = NumberRange.new(2, 4),
			EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(1.2, -0.6, 0.4),
		}),
		embers = emitter(air, {
			Texture = FIRE, Color = ColorSequence.new(rgb(255, 180, 70), rgb(255, 70, 20)), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new(0.18, 0.05), Transparency = fade(0, 0.3, 1),
			Lifetime = NumberRange.new(3, 5), Rate = 26, Speed = NumberRange.new(1.5, 4),
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0.8, 1.2, 0),
		}),
		bubbles = emitter(air, {
			Texture = SPARK, Color = ColorSequence.new(rgb(220, 250, 255)), LightEmission = 0.5,
			Size = NumberSequence.new(0.14, 0.3), Transparency = fade(0.2, 0.4, 1),
			Lifetime = NumberRange.new(3, 6), Rate = 40, Speed = NumberRange.new(2, 5),
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(15, 15), Acceleration = Vector3.new(0, 1.5, 0),
		}),
		motes = emitter(air, { -- the specks of drifting stuff that make water look like water
			Texture = SMOKE, Color = ColorSequence.new(rgb(170, 230, 210)), LightEmission = 0.2,
			Size = NumberSequence.new(0.1, 0.18), Transparency = fade(0.5, 0.6, 1),
			Lifetime = NumberRange.new(6, 10), Rate = 60, Speed = NumberRange.new(0.1, 0.5),
			SpreadAngle = Vector2.new(180, 180),
		}),
	}

	-- Shafts of sunlight coming down through the water near the camera.
	local shafts = Instance.new("Folder")
	shafts.Name = "LightShafts"
	shafts.Parent = camera
	local beams: { Beam } = {}
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new()
	anchor.Parent = shafts
	for k = 1, 9 do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = anchor, anchor
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = ColorSequence.new(rgb(200, 250, 255))
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.6, 0.95), NumberSequenceKeypoint.new(1, 1) })
		b.Width0 = 1.5 + (k % 3)
		b.Width1 = b.Width0 * 2.5
		b.Segments = 1
		b.Enabled = false
		b.Parent = anchor
		table.insert(beams, b)
	end
	local shaftCentre: Vector3? = nil
	local function placeShafts(at: Vector3)
		shaftCentre = at
		for k, b in beams do
			local a = k * 2.4
			local d = 8 + (k * 7) % 34
			local top = Vector3.new(at.X + math.cos(a) * d, -0.5, at.Z + math.sin(a) * d)
			local slant = Vector3.new(-14, -46, -6)
			;(b.Attachment0 :: Attachment).WorldPosition = top
			;(b.Attachment1 :: Attachment).WorldPosition = top + slant
		end
	end

	local voxelSize = Vector3.new(4, 4, 4)
	local function inWater(p: Vector3): boolean
		if p.Y > 1 then
			return false
		end
		local min = Vector3.new(math.floor(p.X / 4) * 4, math.floor(p.Y / 4) * 4, math.floor(p.Z / 4) * 4)
		local ok, mats = pcall(function()
			return (terrain:ReadVoxels(Region3.new(min, min + voxelSize), 4))
		end)
		return ok and mats[1] and mats[1][1] and mats[1][1][1] == Enum.Material.Water
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	params.IgnoreWater = true

	local underwater = false
	local ground: Enum.Material? = nil
	local nearLava = false
	local leavesAutumn = false
	local lastProbe, nextBreath = 0, 0
	local settings = require(script.Parent.Settings)
	local lastGrade, lastUnder = 0, false
	local lastWater: Color3? = nil
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local hour = Lighting.ClockTime
		local look = lookAt(hour)
		local night = hour < 5.6 or hour > 19.4

		-- Every so often: is the camera under water, and what's the ground underfoot?
		if now - lastProbe > 0.15 then
			lastProbe = now
			local wasUnder = underwater
			underwater = inWater(camera.CFrame.Position)
			if not settings.get("lowDetail") then
				if wasUnder and not underwater then beads(false) end
				if underwater and now >= nextBreath then
					nextBreath = now + 1.7
					beads(true)
				end
			end
			local wind = workspace.GlobalWind
			local gust = math.clamp(look.cover*0.8 + wind.Magnitude/70 + math.noise(now*0.22,0.5)*0.4,0,1)
			local drift = Vector3.new(0.8+gust*2,0,0.5) + wind*0.09
			fx.leaves.Acceleration = drift - Vector3.yAxis*1.2
			fx.pollen.Acceleration = drift*0.42
			fx.snow.Acceleration = drift - Vector3.yAxis*(0.5+gust)
			fx.snow.Rate = 38+gust*64
			fx.pollen.Rate = 24-17*gust
			fx.leaves.Rate = (if leavesAutumn then 14 else 2) + 6*gust
			local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local hit = workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), params)
				ground = hit and hit.Material
				nearLava = ground == Enum.Material.CrackedLava or ground == Enum.Material.Basalt
			end
		end

		-- The world grade for the time of day. The sky changes slowly, so the lighting
		-- is only rewritten a few times a second (rewriting it every frame relit the
		-- whole world each frame, which cost frames on phones).
		if now - lastGrade > 0.25 or underwater ~= lastUnder then
			lastGrade, lastUnder = now, underwater
			-- The world grade for the time of day.
			Lighting.Brightness = look.brightness
			Lighting.ExposureCompensation = look.exposure
			Lighting.Ambient = look.ambient
			Lighting.OutdoorAmbient = look.outdoor
			Lighting.ShadowSoftness = 0.15
			Lighting.EnvironmentDiffuseScale = 1
			Lighting.EnvironmentSpecularScale = 1
			bloom.Intensity, bloom.Size, bloom.Threshold = look.bloom, 28, 1.6
			rays.Intensity, rays.Spread = look.rays, 0.75
			grade.TintColor, grade.Contrast, grade.Saturation, grade.Brightness = look.tint, look.contrast, look.saturation, 0.02
			clouds.Color, clouds.Cover = look.clouds, look.cover
			if lastWater ~= look.water then
				lastWater = look.water
				terrain.WaterColor = look.water
			end

			-- Down in the caves: a soft cool ambient so the rock always reads (torches and
			-- crystals do the rest), whatever the time of day up top.
			local camY = camera.CFrame.Position.Y
			local depth = math.clamp((-camY - 12) / 30, 0, 1)
			if depth > 0 and not underwater then
				Lighting.Ambient = look.ambient:Lerp(rgb(92, 86, 104), depth)
				Lighting.OutdoorAmbient = look.outdoor:Lerp(rgb(70, 66, 80), depth)
				Lighting.ExposureCompensation = look.exposure + 0.35 * depth
			end

			if underwater then
				atmosphere.Color, atmosphere.Decay = rgb(40, 120, 140), rgb(14, 60, 90)
				atmosphere.Density, atmosphere.Offset, atmosphere.Haze, atmosphere.Glare = 0.62, 0, 2.5, 0
				underGrade.Enabled, underBlur.Enabled = true, true
				underGrade.TintColor = if night then rgb(110, 150, 200) else rgb(150, 220, 230)
				rays.Intensity = 0
			else
				atmosphere.Color, atmosphere.Decay = look.atmoColor, look.atmoDecay
				atmosphere.Density, atmosphere.Offset, atmosphere.Haze, atmosphere.Glare = look.density * (1 - depth * 0.6), 0.1, look.haze * (1 - depth), look.glare
				underGrade.Enabled, underBlur.Enabled = false, false
			end

		end

		-- Life in the air round the player.
		local focus = camera.Focus.Position
		air.CFrame = CFrame.new(focus + Vector3.new(0, if underwater then -6 else 4, 0))
		local grassy = ground == Enum.Material.Grass or ground == Enum.Material.LeafyGrass or ground == Enum.Material.Ground
		local snowy = ground == Enum.Material.Snow or ground == Enum.Material.Glacier or ground == Enum.Material.Ice
		local outside = focus.Y > -4
		local low = require(script.Parent.Settings).get("lowDetail")
		outside = outside and not low
		fx.pollen.Enabled = outside and not underwater and not night and grassy
		fx.leaves.Enabled = outside and not underwater and not night and grassy
		-- Autumn ground (golden LeafyGrass): lots of orange leaves blowing past.
		local autumn = ground == Enum.Material.LeafyGrass
		if autumn ~= leavesAutumn then
			leavesAutumn = autumn
			fx.leaves.Rate = if autumn then 16 else 3
			fx.leaves.Color = if autumn then ColorSequence.new(rgb(236, 120, 40), rgb(214, 70, 30)) else ColorSequence.new(rgb(170, 190, 80), rgb(210, 150, 60))
			fx.leaves.Size = if autumn then NumberSequence.new(0.5, 0.4) else NumberSequence.new(0.35, 0.3)
		end
		fx.fireflies.Enabled = outside and not underwater and night and (grassy or ground == Enum.Material.Mud)
		fx.snow.Enabled = outside and not underwater and snowy
		fx.embers.Enabled = not low and not underwater and nearLava
		fx.bubbles.Enabled = not low and underwater
		fx.motes.Enabled = not low and underwater

		local shaftsOn = underwater and not night
		if shaftsOn and (shaftCentre == nil or (Vector3.new(focus.X, 0, focus.Z) - Vector3.new((shaftCentre :: Vector3).X, 0, (shaftCentre :: Vector3).Z)).Magnitude > 30) then
			placeShafts(focus)
		end
		for _, b in beams do
			b.Enabled = shaftsOn
		end
	end)
end

return Ambience
