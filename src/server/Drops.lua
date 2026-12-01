-- Items lying on the ground. Gathering, hunting and dropping all create these;
-- players walk up and press F to pick them up (or E to eat food).
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local ItemModels = require(Shared.ItemModels)
local RelicFx = require(Shared.RelicFx)
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)

local Ores = require(Shared.Ores)
local Tiers = require(Shared.Tiers)

local Drops = {}

-- Drops never push players about (no getting stuck on, standing on, or being flung by
-- a pile of loot): they're in their own collision group that ignores characters.
do
	local PhysicsService = game:GetService("PhysicsService")
	local Players = game:GetService("Players")
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Drops")
		PhysicsService:RegisterCollisionGroup("Characters")
		PhysicsService:CollisionGroupSetCollidable("Drops", "Characters", false)
	end)
	local function tag(inst: Instance)
		if inst:IsA("BasePart") then
			inst.CollisionGroup = "Characters"
		end
	end
	local function onCharacter(character: Model)
		for _, d in character:GetDescendants() do
			tag(d)
		end
		character.DescendantAdded:Connect(tag)
	end
	local function onPlayer(p: Player)
		p.CharacterAdded:Connect(onCharacter)
		if p.Character then
			onCharacter(p.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
end

local onPickedUp: ((Player, string, number) -> ())? = nil

local function dropFolder(): Folder
	return workspace:WaitForChild("Drops") :: Folder
end

-- Spawns `amount` of an item as one pile at `position`, tossed in `direction`.
function Drops.spawn(itemId: string, amount: number, position: Vector3, direction: Vector3?): Model?
	if amount <= 0 or not Items[itemId] then
		return nil
	end
	local model = ItemModels.build(itemId)
	model:ScaleTo(Config.DropScale)
	model.Name = "Drop"
	model:SetAttribute("ItemId", itemId)
	model:SetAttribute("Amount", amount)
	local spin = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	model:PivotTo(CFrame.new(position) * spin)
	RelicFx.apply(model, itemId) -- relics glow and sparkle on the ground too

	-- Physics: the main part collides so it lands on the ground; the rest is welded on.
	-- Small items get an invisible box round them to land on instead, so they never
	-- slip through the terrain.
	local primary = model.PrimaryPart :: BasePart
	local boxCf, boxSize = model:GetBoundingBox()
	if math.min(primary.Size.X, primary.Size.Y, primary.Size.Z) < 1.6 then
		local box = Instance.new("Part")
		box.Name = "Collider"
		box.Transparency = 1
		box.Size = Vector3.new(math.max(boxSize.X, 1.8), math.max(boxSize.Y, 1.8), math.max(boxSize.Z, 1.8))
		box.CFrame = boxCf
		box.CanTouch = false
		box.Parent = model
		primary.CanCollide = false
		model.PrimaryPart = box
		primary = box
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanQuery = true
			p.CollisionGroup = "Drops"
			if p ~= primary then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = primary
				weld.Part1 = p
				weld.Parent = p
			end
		end
	end
	primary.CanCollide = true
	primary.Massless = false
	primary.CustomPhysicalProperties = PhysicalProperties.new(1, 0.6, 0.1)
	if itemId == "soul" then
		-- A Soul is a ghost: no solid model, just a ball of pale glowing particles
		-- swirling round a faint core, drifting down slowly and bobbing as it floats.
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = 1
				p.CastShadow = false
			end
		end
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(150, 240, 255), 12, 1.4
		light.Parent = primary
		local function emitter(props)
			local e = Instance.new("ParticleEmitter")
			e.LightEmission = 1
			e.LockedToPart = true
			e.Shape = Enum.ParticleEmitterShape.Sphere
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			e.EmissionDirection = Enum.NormalId.Top
			e.SpreadAngle = Vector2.new(180, 180)
			e.Rotation = NumberRange.new(0, 360)
			for k, v in props do
				(e :: any)[k] = v
			end
			e.Parent = primary
			return e
		end
		-- The swirl: lots of small motes.
		emitter({
			Color = ColorSequence.new(Color3.fromRGB(200, 250, 255), Color3.fromRGB(120, 220, 255)),
			Rate = 30,
			Lifetime = NumberRange.new(0.6, 1),
			Speed = NumberRange.new(0.3, 0.8),
			RotSpeed = NumberRange.new(-90, 90),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.4, 0.18), NumberSequenceKeypoint.new(1, 0) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 1) }),
			Acceleration = Vector3.new(0, 0.4, 0),
			Drag = 4,
		})
		-- The glowing ball itself: soft round puffs stacked in the middle so it
		-- reads as one floating orb from a distance.
		emitter({
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Color = ColorSequence.new(Color3.fromRGB(190, 245, 255), Color3.fromRGB(120, 210, 255)),
			Rate = 14,
			Lifetime = NumberRange.new(0.6, 0.9),
			Speed = NumberRange.new(0, 0.15),
			RotSpeed = NumberRange.new(-40, 40),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.5, 1.2), NumberSequenceKeypoint.new(1, 1) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.68), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 1) }),
			LightInfluence = 0,
		})
		-- A bright little heart in the very centre.
		emitter({
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Color = ColorSequence.new(Color3.fromRGB(240, 255, 255)),
			Rate = 10,
			Lifetime = NumberRange.new(0.4, 0.6),
			Speed = NumberRange.new(0, 0),
			Size = NumberSequence.new(0.35),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 1) }),
			LightInfluence = 0,
		})
		-- Wisps trailing off the top.
		emitter({
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Color = ColorSequence.new(Color3.fromRGB(190, 250, 255)),
			Rate = 5,
			Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(0.6, 1.2),
			SpreadAngle = Vector2.new(20, 20),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0.1) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
			LockedToPart = false,
		})
		-- Low gravity: almost all of its weight held up, and air drag so it floats
		-- down gently instead of dropping.
		local mass = 0
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and not p.Massless then
				mass += p:GetMass()
			end
		end
		local att = Instance.new("Attachment")
		att.Parent = primary
		local float = Instance.new("VectorForce")
		float.Attachment0 = att
		float.RelativeTo = Enum.ActuatorRelativeTo.World
		float.Force = Vector3.new(0, mass * workspace.Gravity * 0.94, 0)
		float.Parent = primary
		local drag = Instance.new("LinearVelocity")
		drag.Attachment0 = att
		drag.RelativeTo = Enum.ActuatorRelativeTo.World
		drag.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		drag.VectorVelocity = Vector3.new(0, -1.2, 0)
		drag.MaxForce = mass * workspace.Gravity * 1.5
		drag.Parent = primary
		primary.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 1, 1)
		-- Bob gently once it's settled.
		local bob = Instance.new("AlignOrientation")
		bob.Mode = Enum.OrientationAlignmentMode.OneAttachment
		bob.Attachment0 = att
		bob.RigidityEnabled = false
		bob.MaxTorque = mass * 200
		bob.Responsiveness = 10
		bob.CFrame = CFrame.new()
		bob.Parent = primary
		task.spawn(function()
			local t0 = os.clock()
			while model.Parent or os.clock() - t0 < 1 do
				task.wait(0.1)
				if not model.Parent and os.clock() - t0 > 1 then
					break
				end
				local t = os.clock() - t0
				-- Hover about 2.5 studs off whatever is below it and bob there,
				-- drifting down slowly when it's higher up.
				local params = RaycastParams.new()
				params.FilterDescendantsInstances = { model }
				params.FilterType = Enum.RaycastFilterType.Exclude
				local hit = workspace:Raycast(primary.Position, Vector3.new(0, -12, 0), params)
				local vy = -1.2
				if hit then
					local gap = primary.Position.Y - hit.Position.Y
					vy = math.clamp((2.5 - gap) * 2, -1.2, 2)
				end
				drag.VectorVelocity = Vector3.new(0, vy + math.sin(t * 2.2) * 0.6, 0)
			end
		end)
	end

	model.Parent = dropFolder()
	primary:SetNetworkOwner(nil)
	local dir = (direction or Vector3.new(math.random() - 0.5, 0, math.random() - 0.5))
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude > 0 then
		dir = dir.Unit
	end
	local scatter = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 6
	primary.AssemblyLinearVelocity = dir * math.random(6, 12) + scatter + Vector3.new(0, math.random(14, 20), 0)
	primary.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))

	-- Settle: once it lands, anchor it so hundreds of drops don't cost physics.
	task.delay(2.5, function()
		-- Souls stay unanchored: they keep floating and bobbing.
		if model.Parent and itemId ~= "soul" and not model:GetAttribute("Dragged") then
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = true
				end
			end
			primary.CanCollide = false
		end
	end)
	-- Drag it about with the mouse (or a finger). It's pulled along by a soft force,
	-- not teleported: it slides over the ground, bumps into rocks, trees and walls,
	-- drops off ledges under its own weight, and never pushes you about (drops don't
	-- collide with characters). The dragger's own client runs its physics while they
	-- drag, so it follows the cursor smoothly; it settles and anchors again after.
	if itemId ~= "soul" then
		local mass = 0
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and not p.Massless then
				mass += p:GetMass()
			end
		end
		local drag = Instance.new("DragDetector")
		drag.MaxActivationDistance = 16
		drag.DragStyle = Enum.DragDetectorDragStyle.TranslatePlane
		drag.ResponseStyle = Enum.DragDetectorResponseStyle.Physical
		drag.Axis = Vector3.yAxis -- the plane it slides in is flat
		drag.MinDragTranslation = Vector3.new(-16, -4, -16)
		drag.MaxDragTranslation = Vector3.new(16, 4, 16)
		drag.ApplyAtCenterOfMass = true
		-- Less than its weight: it can be pulled along and up a slope, but not lifted
		-- into the air, so gravity still has it.
		drag.MaxForce = math.max(1, mass * workspace.Gravity * 0.85)
		drag.MaxTorque = math.max(1, mass * 40)
		drag.Responsiveness = 30
		drag.CursorIcon = ""
		drag.Parent = model
		local dragging = 0
		local slick = PhysicalProperties.new(1, 0.15, 0.1)
		local grip = PhysicalProperties.new(1, 0.6, 0.1)
		drag.DragStart:Connect(function(who: Player)
			dragging += 1
			model:SetAttribute("Dragged", true)
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = false
				end
			end
			primary.CanCollide = true
			primary.CustomPhysicalProperties = slick
			pcall(function()
				primary:SetNetworkOwner(who)
			end)
		end)
		drag.DragEnd:Connect(function()
			if not model.Parent then
				return
			end
			primary.CustomPhysicalProperties = grip
			local mine = dragging
			-- Let it come to rest, then hand it back to the server and anchor it.
			task.spawn(function()
				local still = 0
				for _ = 1, 40 do
					task.wait(0.1)
					if not model.Parent or dragging ~= mine then
						return
					end
					if primary.AssemblyLinearVelocity.Magnitude < 0.6 then
						still += 1
						if still >= 4 then
							break
						end
					else
						still = 0
					end
				end
				if model.Parent and dragging == mine then
					pcall(function()
						primary:SetNetworkOwner(nil)
					end)
					for _, p in model:GetDescendants() do
						if p:IsA("BasePart") then
							p.Anchored = true
						end
					end
					primary.CanCollide = false
				end
			end)
		end)
	end
	Debris:AddItem(model, Config.DropLifetime)
	return model
end

-- Loot priority: when something dies, whoever did the most damage to it gets first
-- pick of what it dropped for 5-10 seconds (longer the rarer the item); after that
-- anyone can take it.
local oreRank = {}
for i, ore in Ores do
	oreRank[ore.item] = i
end
local tierRank = {}
for i, tier in Tiers.list do
	tierRank[tier.id] = i
end
local RARE = { key_fragment = 4, maw_key = 5, queen_fang = 5, warden_core = 5, golem_heart = 5, supply_crate = 2, rare_crate = 3, epic_crate = 4, mythic_crate = 5, star_shard = 5, abyss_pearl = 5, ancient_rune = 5 }

function Drops.prioritySeconds(itemId: string): number
	local item = Items[itemId]
	local bonus = RARE[itemId] or 0
	if oreRank[itemId] then
		bonus = math.max(bonus, math.ceil(oreRank[itemId] * 5 / #Ores))
	end
	if item and (item.kind == "tool" or item.kind == "armour") then
		local tier = string.match(itemId, "^(%a+)_")
		bonus = math.max(bonus, 1 + math.ceil((tierRank[tier or ""] or 1) * 4 / #Tiers.list))
	end
	return 5 + math.clamp(bonus, 0, 5)
end

-- Reserves a drop for `player` (no-op when player is nil).
function Drops.reserve(model: Model?, player: Player?)
	if not model or not player then
		return
	end
	local itemId = model:GetAttribute("ItemId") :: string
	model:SetAttribute("OwnerId", player.UserId)
	model:SetAttribute("OwnerName", player.DisplayName)
	model:SetAttribute("OwnerUntil", workspace:GetServerTimeNow() + Drops.prioritySeconds(itemId))
end

-- Who did the most damage, from a { [Player]: number } tally.
function Drops.topDamager(tally: { [Player]: number }?): Player?
	local best, most = nil, 0
	for p, d in tally or {} do
		if p.Parent and d > most then
			best, most = p, d
		end
	end
	return best
end

local function reservedFor(player: Player, model: Model): boolean
	local owner = model:GetAttribute("OwnerId")
	local untilT = model:GetAttribute("OwnerUntil")
	if not owner or owner == player.UserId or not untilT then
		return false
	end
	local left = untilT - workspace:GetServerTimeNow()
	if left <= 0 then
		return false
	end
	Remotes.Notify:FireClient(player, string.format("%s has first pick for %ds", model:GetAttribute("OwnerName") or "Someone", math.ceil(left)), "warn")
	return true
end

local function validDrop(player: Player, drop: unknown): Model?
	if typeof(drop) ~= "Instance" or not (drop :: Instance):IsA("Model") then
		return nil
	end
	local model = drop :: Model
	if model.Parent ~= dropFolder() or not model:GetAttribute("ItemId") then
		return nil
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	-- Dead players can't grab anything (not even what they just dropped): only once
	-- they've respawned, like everyone else.
	local hum = player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
		return nil
	end
	if (model:GetPivot().Position - root.Position).Magnitude > Config.PickupRange then
		return nil
	end
	return model
end

function Drops.pickUp(player: Player, drop: unknown)
	local model = validDrop(player, drop)
	if not model or reservedFor(player, model) then
		return
	end
	local itemId = model:GetAttribute("ItemId") :: string
	local amount = model:GetAttribute("Amount") :: number
	local added = Inventory.add(player, itemId, amount)
	if added <= 0 then
		Remotes.Notify:FireClient(player, "Bag too full!", "warn")
		return
	end
	Remotes.PickedUp:FireClient(player, itemId, added)
	if onPickedUp then
		onPickedUp(player, itemId, added)
	end
	if added < amount then
		model:SetAttribute("Amount", amount - added)
		Remotes.Notify:FireClient(player, "Bag too full!", "warn")
	else
		model:Destroy()
	end
end

-- Eat food straight off the ground.
function Drops.eat(player: Player, drop: unknown, eatFn: (Player, string) -> boolean)
	local model = validDrop(player, drop)
	if not model or reservedFor(player, model) then
		return
	end
	local itemId = model:GetAttribute("ItemId") :: string
	if Items[itemId].kind ~= "food" then
		return
	end
	if eatFn(player, itemId) then
		local amount = (model:GetAttribute("Amount") :: number) - 1
		if amount <= 0 then
			model:Destroy()
		else
			model:SetAttribute("Amount", amount)
		end
	end
end

-- Drop one of an item from your bag onto the ground in front of you.
function Drops.dropFromBag(player: Player, itemId: unknown)
	if type(itemId) ~= "string" or not Items[itemId] then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local count = Inventory.count(player, itemId)
	if count <= 0 then
		return
	end
	-- Everything drops one at a time (click again for the next), each landing a
	-- little apart so they don't pile into one spot.
	if Inventory.gearLocked(player, itemId, 1) then
		return
	end
	if Inventory.take(player, itemId, 1) then
		local side = root.CFrame.RightVector * (math.random() - 0.5) * 2.4
		local model = Drops.spawn(itemId, 1, root.Position + root.CFrame.LookVector * 3 + side, root.CFrame.LookVector)
		if model then
			model:SetAttribute("DroppedBy", player.UserId) -- smelting XP goes to whoever dropped it in
		end
	end
end

function Drops.setPickupCallback(fn: (Player, string, number) -> ())
	onPickedUp = fn
end

return Drops
