-- Shows the held tool in the player's hand and worn armour on their body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Fit = require(Shared.GearFit)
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
	local model = Fit.tool(itemId, hand)
	RelicFx.apply(model, itemId) -- light, particles and a swing trail on relics
	weldModel(model, hand)
	model.Parent = character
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
	Fit.armour(character, armour, folder, weldModel)
	folder.Parent = character
end

return Appearance
