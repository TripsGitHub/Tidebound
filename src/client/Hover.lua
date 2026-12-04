-- Works out what the player is pointing at, every frame.
-- Gives the hover panel its text and tells input what F / E / click would act on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Reach = require(Shared.Reach)
local Pointer = require(script.Parent.Pointer)

local player = Players.LocalPlayer
local Hover = {}

export type Info = {
	target: Model?,
	kind: string?, -- "drop" | "node" | "structure" | "animal" | "player"
	name: string?,
	hp: number?,
	maxHp: number?,
	inRange: boolean,
}

local current: Info = { inRange = false }
local lastHit: Instance? = nil
local lastHitPos: Vector3? = nil

-- The part under the pointer this frame, and where on it (click-to-use, Interact.lua).
function Hover.hitInstance(): Instance?
	return lastHit
end
function Hover.hitPosition(): Vector3?
	return lastHitPos
end
local highlight = Instance.new("Highlight")
highlight.FillTransparency = 1
highlight.OutlineColor = Color3.fromRGB(255, 240, 200)
highlight.OutlineTransparency = 0.2
highlight.DepthMode = Enum.HighlightDepthMode.Occluded

local function classify(inst: Instance?): (Model?, string?)
	while inst and inst ~= workspace do
		if inst:IsA("Model") then
			local parent = inst.Parent
			if parent and parent.Name == "Drops" and parent.Parent == workspace then
				return inst, "drop"
			elseif inst:GetAttribute("NodeType") then
				return inst, "node"
			elseif inst:GetAttribute("StructureType") then
				return inst, "structure"
			elseif inst:GetAttribute("AnimalType") then
				return inst, "animal"
			elseif Players:GetPlayerFromCharacter(inst) then
				return inst, "player"
			end
		end
		inst = inst.Parent
	end
	return nil, nil
end

local function distanceTo(model: Model): number
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return math.huge
	end
	local cf, size = model:GetBoundingBox()
	local offset = cf:PointToObjectSpace(root.Position)
	local half = size / 2
	local closest = Vector3.new(math.clamp(offset.X, -half.X, half.X), math.clamp(offset.Y, -half.Y, half.Y), math.clamp(offset.Z, -half.Z, half.Z))
	return (offset - closest).Magnitude
end

-- Clicking a tree, rock, animal or player hits it while its nearest solid part is
-- within reach; a contact swing (mode "contact") only reaches what's touching
-- distance in front of you. See Shared/Reach.
local function aimOk(model: Model, kind: string?, mode: string?): boolean
	if kind ~= "player" and kind ~= "animal" and kind ~= "node" then
		return true
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	return Reach.ok(root, model, kind, 0, mode)
end
Hover.aimOk = aimOk

-- The nearest drop to the player (for F when not pointing at one).
function Hover.nearestDrop(): Model?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local drops = workspace:FindFirstChild("Drops")
	if not root or not drops then
		return nil
	end
	local best, bestDist = nil, Config.PickupRange - 1
	for _, d in drops:GetChildren() do
		if d:IsA("Model") then
			local dist = (d:GetPivot().Position - root.Position).Magnitude
			if dist < bestDist then
				best, bestDist = d, dist
			end
		end
	end
	return best
end

-- The drop in pickup range that sits closest to the mouse pointer on screen (within
-- about 60 px of it), so small items under the cursor win even when the hover ray
-- slips past them onto the ground or a tree.
function Hover.dropUnderMouse(): Model?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local drops = workspace:FindFirstChild("Drops")
	local camera = workspace.CurrentCamera
	if not root or not drops or not camera then
		return nil
	end
	if current.kind == "drop" and current.inRange and current.target then
		return current.target
	end
	local mouse = game:GetService("UserInputService"):GetMouseLocation()
	local best, bestPx = nil, 60
	for _, d in drops:GetChildren() do
		if d:IsA("Model") then
			local pos = d:GetPivot().Position
			if (pos - root.Position).Magnitude <= Config.PickupRange then
				local screen, onScreen = camera:WorldToViewportPoint(pos)
				if onScreen then
					local px = (Vector2.new(screen.X, screen.Y) - mouse).Magnitude
					if px < bestPx then
						best, bestPx = d, px
					end
				end
			end
		end
	end
	return best
end

-- The thing your tool touches when you swing without pointing at anything: the
-- closest node, animal or other player right in front of you. Lets you fight and
-- harvest by just swinging next to something (handy on phones).
function Hover.nearestTarget(): (Model?, string?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil, nil
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character :: Instance, workspace.CurrentCamera }
	local seen: { [Model]: boolean } = {}
	local best, bestScore = nil, math.huge
	local bestKind = nil
	local facing = root.CFrame.LookVector
	for _, part in workspace:GetPartBoundsInRadius(root.Position, Config.ContactRange + 8, params) do
		local model, kind = classify(part)
		if model and not seen[model] and (kind == "node" or kind == "animal" or kind == "player") then
			seen[model] = true
			local ok = not model:GetAttribute("Depleted")
			if kind == "player" or kind == "animal" then
				local hum = model:FindFirstChildOfClass("Humanoid")
				ok = ok and (kind == "animal" or (hum ~= nil and hum.Health > 0))
			end
			local d = distanceTo(model)
			if ok and aimOk(model, kind, "contact") then
				local to = model:GetPivot().Position - root.Position
				to = Vector3.new(to.X, 0, to.Z)
				local ahead = if to.Magnitude > 0.1 then facing:Dot(to.Unit) else 1
				-- Behind you counts as a few studs further away.
				local score = d + (1 - ahead) * 3
				if score < bestScore then
					best, bestScore, bestKind = model, score, kind
				end
			end
		end
	end
	return best, bestKind
end

function Hover.get(): Info
	return current
end

-- Name and range for a drop, for the pickup prompt on a drop you clicked.
function Hover.dropInfo(model: Model): (string, boolean, number)
	local itemId = model:GetAttribute("ItemId")
	local amount = model:GetAttribute("Amount") or 1
	local item = Items[itemId]
	local name = (if item then item.name else "Item") .. (if amount > 1 then " x" .. amount else "")
	local d = distanceTo(model)
	return name, d <= Config.PickupRange, d
end

local function update()
	local exclude: { Instance } = { workspace.CurrentCamera }
	if player.Character then
		table.insert(exclude, player.Character)
	end
	local hit = Pointer.cast(exclude, 120)
	lastHit = hit and hit.Instance
	lastHitPos = hit and hit.Position
	local model, kind = classify(hit and hit.Instance)
	if model and kind then
		local info: Info = { target = model, kind = kind, inRange = false }
		if kind == "drop" then
			local itemId = model:GetAttribute("ItemId")
			local amount = model:GetAttribute("Amount") or 1
			info.name = Items[itemId].name .. (if amount > 1 then " x" .. amount else "")
			info.inRange = distanceTo(model) <= Config.PickupRange
		elseif kind == "player" then
			local hum = model:FindFirstChildOfClass("Humanoid")
			info.name = model.Name
			info.hp = hum and hum.Health
			info.maxHp = hum and hum.MaxHealth
			info.inRange = aimOk(model, "player")
		else
			info.name = model:GetAttribute("DisplayName") or model.Name
			info.hp = model:GetAttribute("HP")
			info.maxHp = model:GetAttribute("MaxHP")
			info.inRange = if kind == "node" or kind == "animal" then aimOk(model, kind) else distanceTo(model) <= Config.HitRange + 2
			if model:GetAttribute("Depleted") then
				model, info = nil, { inRange = false }
			end
		end
		current = info
		highlight.Adornee = model
		highlight.Parent = if model then workspace.CurrentCamera else nil
	else
		current = { inRange = false }
		highlight.Adornee = nil
		highlight.Parent = nil
	end
end

-- Re-reads what's under the pointer right now (a tap moves the pointer between frames).
Hover.refresh = update

function Hover.start()
	RunService.RenderStepped:Connect(update)
end

return Hover
