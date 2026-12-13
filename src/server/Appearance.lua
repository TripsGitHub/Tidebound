-- Shows the held tool in the player's hand and worn armour on their body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local ItemModels = require(Shared.ItemModels)
local Config = require(Shared.Config)
local ArmourModels = require(Shared.ArmourModels)
local RelicFx = require(Shared.RelicFx)

local Appearance = {}

local function weldModel(model: Model, to: BasePart)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = to
			weld.Part1 = p
			weld.Parent = p
		end
	end
end

local function findPart(character: Model, names: { string }): BasePart?
	for _, name in names do
		local p = character:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return nil
end

-- Lunar (Moonstone) gear is heavy: every worn piece, and a held Lunar tool, slows you
-- and lowers your jump a little. Speeds are recomputed whenever armour or the held
-- tool changes.
local HEAVY = { lunar = { walk = 0.6, jump = 2.2 } } -- per piece: walk speed and jump power lost
local worn: { [Player]: { [string]: string } } = {}
local held: { [Player]: string? } = {}
local function updateWeight(player: Player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local walk, jump = 0, 0
	local function add(id: string?)
		local tier = id and string.match(id, "^(%a+)_")
		local heavy = tier and HEAVY[tier]
		if id and string.match(id, "_bag$") then
			heavy = nil -- bags never weigh you down
		end
		if heavy then
			walk += heavy.walk
			jump += heavy.jump
		end
	end
	for _, id in worn[player] or {} do
		add(id)
	end
	add(held[player])
	humanoid.UseJumpPower = true
	humanoid.WalkSpeed = 16 - walk
	humanoid.JumpPower = 50 - jump
	player:SetAttribute("Heavy", if walk > 0 then math.floor(walk / 16 * 100 + 0.5) else nil)
end

game:GetService("Players").PlayerRemoving:Connect(function(player)
	worn[player] = nil
	held[player] = nil
end)

-- How each kind of tool sits in the fist: { yaw, tilt, roll } in degrees. Tools are
-- built standing up out of the grip (+Y); with the arm hanging at your side a tilt
-- of -90 points the tool straight ahead. Island Tribes holds tools with the arm
-- relaxed (Anim HOLD) and the tool pointing ahead, a little out to the right:
--   slash (swords, clubs): level ahead, angled out, and turned a quarter round its
--     length so the blade's edge leads the chop instead of the flat.
--   chop (harvesters, the Rock): ahead and a touch down, angled out; the head's
--     edge already faces down the swing.
--   shoot (bows, crossbows): at right angles to the forearm, so when the arm comes
--     up to aim the bow stands upright with the string towards you and the
--     crossbow's stock points at the target (the old grip laid them along the arm).
-- Checked for every tool shape with the preview renders in docs/previews/grips.
local GRIPS: { [string]: { number } } = {
	slash = { -35, -105, 90 },
	chop = { -25, -110, 0 },
	shoot = { 0, -90, 0 },
}
GRIPS.swing = GRIPS.chop
-- Single items that need their own angle.
local GRIP_FOR: { [string]: { number } } = {
	-- The long-shafted scythe stands upright at your side like a staff, blade forward
	-- at the top, and still comes over in the chop.
	reaper_scythe = { -20, -55, 90 },
}

function Appearance.setTool(player: Player, itemId: string?)
	held[player] = itemId
	updateWeight(player)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("HeldItem")
	if old then
		old:Destroy()
	end
	if not itemId or Items[itemId].kind ~= "tool" then
		return
	end
	local hand = findPart(character, { "RightHand", "Right Arm" })
	if not hand then
		return
	end
	local model = ItemModels.build(itemId)
	model:ScaleTo(Config.HeldScale) -- scales around the grip
	model.Name = "HeldItem"
	model:SetAttribute("ItemId", itemId)
	-- Grip at the bottom of the fist, then the tool's angle in the hand (see GRIPS).
	local item = Items[itemId]
	local g = GRIP_FOR[itemId] or GRIPS[item.swing or "chop"] or GRIPS.chop
	model:PivotTo(hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 + 0.1, 0)
		* CFrame.Angles(0, math.rad(g[1]), 0) * CFrame.Angles(math.rad(g[2]), 0, 0) * CFrame.Angles(0, math.rad(g[3]), 0))
	RelicFx.apply(model, itemId) -- light, particles and a swing trail on relics
	weldModel(model, hand)
	model.Parent = character
end

-- Where each armour slot sits, for R15 and R6 characters.
local SLOT_PARTS = {
	head = { { names = { "Head" }, offset = CFrame.new(0, 0.45, 0), scale = 1 } },
	body = { { names = { "UpperTorso", "Torso" }, offset = CFrame.new(0, 0, 0), scale = 1 } },
	legs = {
		{ names = { "LeftUpperLeg", "Left Leg" }, offset = CFrame.new(0, 0, 0), scale = 0.55, half = "left" },
		{ names = { "RightUpperLeg", "Right Leg" }, offset = CFrame.new(0, 0, 0), scale = 0.55, half = "right" },
	},
	feet = {
		{ names = { "LeftFoot", "Left Leg" }, offset = CFrame.new(0, 0, -0.1), scale = 1, half = "left", foot = true },
		{ names = { "RightFoot", "Right Leg" }, offset = CFrame.new(0, 0, -0.1), scale = 1, half = "right", foot = true },
	},
	bag = { { names = { "UpperTorso", "Torso" }, offset = CFrame.new(0, 0.1, 0.95), scale = 1 } },
	shield = { { names = { "LeftLowerArm", "Left Arm" }, offset = CFrame.new(-0.85, 0.15, 0), scale = 1 } },
}

local function simplePiece(itemId: string, attach: BasePart, spec): Model
	-- Builds a fitted shell around the body part instead of scaling the icon model.
	local item = Items[itemId]
	local model = ItemModels.build(itemId)
	local color = model.PrimaryPart.Color
	local material = model.PrimaryPart.Material
	if itemId == "aqua_mask" or itemId == "pearl_helm" then
		model:ScaleTo(math.max(attach.Size.Z, attach.Size.Y) / 1.18)
		model:PivotTo(attach.CFrame)
	elseif item.slot == "shield" then
		-- Strapped to the outside of the forearm, facing out to the side.
		model:ScaleTo(1.25) -- worn big, like Island Tribes'
		model:PivotTo(attach.CFrame * spec.offset * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(-8)))
	elseif item.slot ~= "bag" then
		model:ClearAllChildren()
		local shell = Instance.new("Part")
		shell.Color = color
		shell.Material = material
		local size = attach.Size
		if item.slot == "head" then
			shell.Size = Vector3.new(size.X + 0.25, size.Y * 0.55, size.Z + 0.25)
		elseif item.slot == "body" then
			shell.Size = size + Vector3.new(0.2, 0.05, 0.2)
		elseif spec.foot then
			shell.Size = Vector3.new(size.X + 0.15, math.min(size.Y, 0.6) + 0.1, size.Z + 0.2)
		else
			shell.Size = size + Vector3.new(0.15, -size.Y * 0.2, 0.15)
		end
		shell.CFrame = attach.CFrame * (if spec.foot then CFrame.new(0, -size.Y / 2 + shell.Size.Y / 2 - 0.05, 0) else spec.offset)
		shell.Parent = model
		model.PrimaryPart = shell
	else
		-- Sit the bag against the wearer's back, however deep it is.
		local depth = model:GetExtentsSize().Z
		model:PivotTo(attach.CFrame * CFrame.new(0, spec.offset.Y, attach.Size.Z / 2 + depth / 2 - 0.08))
	end
	return model
end

function Appearance.setArmour(player: Player, armour: { [string]: string })
	worn[player] = table.clone(armour)
	updateWeight(player)
	local character = player.Character
	if not character then
		return
	end
	local folder = character:FindFirstChild("Armour")
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Armour"
	require(script.Parent.Avatar).hideUnder(character, armour)
	for slot, itemId in armour do
		-- Real armour meshes, fitted to each body part (R15 only).
		local pieces = ArmourModels.wear(itemId, character)
		if #pieces > 0 then
			for _, piece in pieces do
				-- Clients read these to play the putting-on animation (Anim.lua).
				piece.model:SetAttribute("Slot", slot)
				piece.model:SetAttribute("ItemId", itemId)
				weldModel(piece.model, piece.part)
				piece.model.Parent = folder
			end
			continue
		end
		-- Otherwise: block shells (R6, or the meshes aren't imported), and bags.
		for _, spec in SLOT_PARTS[slot] or {} do
			local attach = findPart(character, spec.names)
			if attach then
				local piece = simplePiece(itemId, attach, spec)
				piece:SetAttribute("Slot", slot)
				piece:SetAttribute("ItemId", itemId)
				weldModel(piece, attach)
				piece.Parent = folder
			end
		end
	end
	folder.Parent = character
end

return Appearance
