-- Flames: Tidebound's own fire, used everywhere instead of Roblox's default Fire and
-- Smoke objects. A flame is a few layered ParticleEmitters: a bright soft core that
-- rises and pinches to a point, a wider orange body, a few drifting embers and a thin
-- curl of smoke. Culling.lua and the low detail setting switch them off like any emitter.
--
--   Flames.add(part, { size = 3, colour = c1, tip = c2, smoke = true, embers = true })
--   Flames.smoke(part, { size = 12, colour = c, rise = 8, opacity = 0.25 })
--
-- size is roughly the flame's height in studs (a torch is 2 to 3, a campfire 6 to 9).
local Flames = {}

local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

export type Options = {
	size: number?,
	colour: Color3?, -- the body of the flame (default warm orange)
	tip: Color3?, -- the hot core (default pale yellow)
	smoke: boolean?, -- a thin curl of smoke above (default true)
	embers: boolean?, -- drifting sparks (default true)
	offset: Vector3?, -- where the flame sits, from the part's centre
}

local function emitter(parent: Instance, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-50, 50)
	e.LockedToPart = false
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- Puts a flame on a part. Returns the attachment the emitters hang from.
function Flames.add(part: BasePart, options: Options?): Attachment
	local o: Options = options or {}
	local s = o.size or 3
	local body = o.colour or rgb(255, 136, 44)
	local tip = o.tip or rgb(255, 236, 150)
	local hot = tip:Lerp(Color3.new(1, 1, 1), 0.35)

	-- The attachment points straight up in the world, so a flame on a tipped part
	-- (a cylinder bowl lies on its side) still burns upward. It sits on top of the part.
	local at = Instance.new("Attachment")
	at.Name = "Flame"
	at.Parent = part
	local cf = part.CFrame
	local half = math.abs(cf.RightVector.Y) * part.Size.X / 2 + math.abs(cf.UpVector.Y) * part.Size.Y / 2 + math.abs(cf.LookVector.Y) * part.Size.Z / 2
	at.WorldCFrame = CFrame.new(part.Position + (o.offset or Vector3.new(0, half, 0)))

	-- The hot core: small, bright, fast, pinching to a point as it rises.
	emitter(at, "FlameCore", {
		Texture = PUFF,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hot),
			ColorSequenceKeypoint.new(0.4, tip),
			ColorSequenceKeypoint.new(1, body),
		}),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, s * 0.42),
			NumberSequenceKeypoint.new(0.45, s * 0.34),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.6, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
		LightEmission = 1,
		Lifetime = NumberRange.new(0.3, 0.5),
		Rate = 34,
		Speed = NumberRange.new(s * 1.1, s * 1.7),
		SpreadAngle = Vector2.new(6, 6),
		Acceleration = Vector3.new(0, s * 1.5, 0),
		ZOffset = 0.3,
	})
	-- The body: wider, orange to red, licking up past the core.
	emitter(at, "FlameBody", {
		Texture = PUFF,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tip),
			ColorSequenceKeypoint.new(0.35, body),
			ColorSequenceKeypoint.new(1, body:Lerp(rgb(170, 40, 20), 0.6)),
		}),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, s * 0.55),
			NumberSequenceKeypoint.new(0.5, s * 0.45),
			NumberSequenceKeypoint.new(1, s * 0.05),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.7, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		}),
		LightEmission = 0.85,
		Lifetime = NumberRange.new(0.45, 0.75),
		Rate = 18,
		Speed = NumberRange.new(s * 0.8, s * 1.3),
		SpreadAngle = Vector2.new(14, 14),
		Acceleration = Vector3.new(0, s * 1.2, 0),
		ZOffset = 0.15,
	})
	if o.embers ~= false then
		emitter(at, "Embers", {
			Texture = SPARK,
			Color = ColorSequence.new(tip, body),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, math.max(0.12, s * 0.06)),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Transparency = NumberSequence.new(0, 0.4),
			LightEmission = 1,
			Lifetime = NumberRange.new(0.8, 1.5),
			Rate = math.clamp(s * 1.2, 2, 10),
			Speed = NumberRange.new(s * 0.8, s * 1.8),
			SpreadAngle = Vector2.new(25, 25),
			Acceleration = Vector3.new(0, 1, 0),
			Drag = 1,
		})
	end
	if o.smoke ~= false then
		emitter(at, "FlameSmoke", {
			Texture = PUFF,
			Color = ColorSequence.new(rgb(70, 62, 58), rgb(120, 116, 112)),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, s * 0.3),
				NumberSequenceKeypoint.new(1, s * 1.2),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, 0.8),
				NumberSequenceKeypoint.new(1, 1),
			}),
			LightEmission = 0,
			LightInfluence = 1,
			Lifetime = NumberRange.new(1.6, 2.6),
			Rate = math.clamp(s * 0.8, 1.5, 6),
			Speed = NumberRange.new(s * 1.2, s * 1.8),
			SpreadAngle = Vector2.new(10, 10),
			Acceleration = Vector3.new(0.4, 0.6, 0),
		})
	end
	return at
end

-- A soft column of smoke (vents, chimneys, a smouldering crater).
function Flames.smoke(part: BasePart, options: { size: number?, colour: Color3?, rise: number?, opacity: number? }?): ParticleEmitter
	local o = options or {}
	local s = o.size or 8
	local c = o.colour or rgb(90, 86, 88)
	local op = o.opacity or 0.3
	return emitter(part, "Smoke", {
		Texture = PUFF,
		Color = ColorSequence.new(c, c:Lerp(Color3.new(1, 1, 1), 0.25)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, s * 0.3),
			NumberSequenceKeypoint.new(1, s * 1.1),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 1 - op),
			NumberSequenceKeypoint.new(1, 1),
		}),
		LightEmission = 0,
		LightInfluence = 1,
		Lifetime = NumberRange.new(4, 6),
		Rate = math.clamp(s * 0.6, 2, 10),
		Speed = NumberRange.new(o.rise or 6, (o.rise or 6) * 1.4),
		SpreadAngle = Vector2.new(12, 12),
		Acceleration = Vector3.new(0.8, 0, 0.3),
		RotSpeed = NumberRange.new(-20, 20),
	})
end

return Flames
