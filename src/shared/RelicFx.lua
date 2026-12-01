-- Effects for the relics (the held-back endgame gear, see Release.lua): a soft light,
-- drifting particles in the relic's colour, and on weapons and harvesters a glowing
-- trail that streaks behind each swing. Used for the tool in your hand
-- (Appearance.lua) and items on the ground (Drops.lua). Particles don't show in UI
-- icons, so icons stay clean.
local RelicFx = {}

type Look = { colour: Color3, kind: "wisp" | "ember" | "mote" | "sparkle" | "bubble", trail: boolean? }

local rgb = Color3.fromRGB
local SOUL = { colour = rgb(130, 236, 255), kind = "wisp", trail = true }
local LOOKS: { [string]: Look } = {
	soul_sword = SOUL,
	soul_sword_2 = SOUL,
	soul_reaver = SOUL,
	reaper_scythe = SOUL,
	ember_cleaver = { colour = rgb(255, 130, 40), kind = "ember", trail = true },
	golem_harvester = { colour = rgb(255, 110, 30), kind = "ember", trail = true },
	fang_blade = { colour = rgb(210, 130, 255), kind = "mote", trail = true },
	titan_harvester = { colour = rgb(170, 245, 255), kind = "sparkle", trail = true },
	warden_pack = { colour = rgb(200, 150, 255), kind = "mote" },
	star_shard = { colour = rgb(255, 226, 120), kind = "sparkle" },
	abyss_pearl = { colour = rgb(170, 130, 255), kind = "mote" },
	ancient_rune = { colour = rgb(120, 255, 220), kind = "mote" },
}

function RelicFx.look(itemId: string): Look?
	if LOOKS[itemId] then
		return LOOKS[itemId]
	end
	if string.sub(itemId, 1, 11) == "tidecaller_" then
		return { colour = rgb(120, 255, 220), kind = "bubble", trail = string.find(itemId, "sword") ~= nil or string.find(itemId, "harvester") ~= nil }
	end
	return nil
end

local function emitter(parent: Instance, look: Look, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "RelicFx"
	e.Color = ColorSequence.new(look.colour, look.colour:Lerp(Color3.new(1, 1, 1), 0.5))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 6
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(0.3, 0.8)
	e.SpreadAngle = Vector2.new(25, 25)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12 * size), NumberSequenceKeypoint.new(1, 0) })
	if look.kind == "wisp" then
		e.Acceleration = Vector3.new(0, 1.2, 0)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2 * size), NumberSequenceKeypoint.new(1, 0.02) })
		e.Rate = 8
	elseif look.kind == "ember" then
		e.Acceleration = Vector3.new(0, 2.5, 0)
		e.Speed = NumberRange.new(0.6, 1.4)
		e.Rate = 10
	elseif look.kind == "sparkle" then
		e.Speed = NumberRange.new(0, 0.2)
		e.Lifetime = NumberRange.new(0.4, 0.8)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.18 * size), NumberSequenceKeypoint.new(1, 0) })
	elseif look.kind == "bubble" then
		e.Acceleration = Vector3.new(0, 1.6, 0)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.45), NumberSequenceKeypoint.new(1, 1) })
	end
	e.Parent = parent
	return e
end

-- Adds the effects to a built item model whose pivot is the grip (tools) or the middle.
-- Returns false when the item isn't a relic.
function RelicFx.apply(model: Model, itemId: string): boolean
	local look = RelicFx.look(itemId)
	local primary = model.PrimaryPart
	if not look or not primary or model:FindFirstChild("RelicFxBox") then
		return false
	end
	local cf, size = model:GetBoundingBox()
	-- An invisible box over the whole model carries the light and the particles.
	local box = Instance.new("Part")
	box.Name = "RelicFxBox"
	box.Transparency = 1
	box.CanCollide, box.CanQuery, box.CanTouch, box.Massless, box.CastShadow = false, false, false, true, false
	box.Anchored = primary.Anchored
	box.Size = size * 0.8
	box.CFrame = cf
	box.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = box, primary
	weld.Parent = box
	local light = Instance.new("PointLight")
	light.Color = look.colour
	light.Brightness = 1.2
	light.Range = 7
	light.Shadows = false
	light.Parent = box
	emitter(box, look, math.clamp(size.Magnitude / 4, 0.6, 1.6))
	if look.trail then
		-- Along the length of the tool: from a third of the way up to the tip.
		local pivot = model:GetPivot()
		local up = pivot.UpVector
		local length = math.max(size.X, size.Y, size.Z)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "TrailA", "TrailB"
		a0.Parent, a1.Parent = box, box
		a0.WorldPosition = pivot.Position + up * length * 0.35
		a1.WorldPosition = pivot.Position + up * length * 0.95
		local trail = Instance.new("Trail")
		trail.Name = "RelicTrail"
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Color = ColorSequence.new(look.colour)
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Lifetime = 0.18
		trail.MinLength = 0.4
		trail.FaceCamera = true
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		trail.WidthScale = NumberSequence.new(1, 0.3)
		trail.Parent = box
	end
	return true
end

return RelicFx
