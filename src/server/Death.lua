-- Drop one copy per equipped item, preserving bags. Lucky remains bound.
local Drops = require(script.Parent.Drops)
local Inventory = require(script.Parent.Inventory)
local Harvest = require(script.Parent.Harvest)
local Combat = require(script.Parent.Combat)

local Death = {}

-- Drop the held tool (not the Rock) and worn armour (not the bag) on the ground
-- under the character. Used on death, and when someone leaves while in combat.
function Death.dropGear(player: Player, character: Model?, fallbackAt: Vector3?): (Vector3?, number, {Model})
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if root and root.Position.Y >= -410 then root.Position else fallbackAt
	if not from then
		return nil, 0, {}
	end
	local lost: { string } = {}
	local held = Inventory.getEquipped(player)
	if held and held ~= "tribe_totem" then -- the totem comes from the tribe menu, not loot
		table.insert(lost, held)
	end
	-- Everything brought out during the fight goes too.
	for _, itemId in Inventory.combatOut(player) do
		if itemId ~= "rock" and not table.find(lost, itemId) then
			table.insert(lost, itemId)
		end
	end
	Inventory.clearCombatOut(player)
	for slot, itemId in Inventory.getArmour(player) do
		if slot ~= "bag" and not table.find(lost, itemId) then
			table.insert(lost, itemId)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(from + Vector3.new(0, 2, 0), Vector3.new(0, -80, 0), params)
	local at = (if hit then hit.Position else from) + Vector3.new(0, 2, 0)
	-- Whoever did the most damage gets first pick (see Drops.reserve).
	local top = character and Drops.topDamager(Harvest.damageBy[character])
	local lostGear = Inventory.loseGear(player, lost)
	local models={}
	for _, itemId in lostGear do
		local model=Drops.spawn(itemId,1,at)
		if model then table.insert(models,model) Drops.markGiven(model,player) end
		Drops.reserve(model, top)
	end
	return at, #lostGear, models
end

-- Leaving the game while combat-tagged counts as dying: everything you have out (the
-- tool in your hand and all the armour you wear) drops where you stood, and the save
-- that runs right after no longer has it. Called from PlayerRemoving.
function Death.combatLog(player: Player): boolean
	if not Combat.inCombat(player) then
		return false
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return false -- already dead: the death drop has run
	end
	local at, dropped = Death.dropGear(player, character, Combat.lastPosition(player))
	print(string.format("[Combat] %s logged out in combat: dropped %d item(s) at %s", player.Name, dropped, tostring(at)))
	return dropped > 0
end

function Death.onDied(player: Player, character: Model)
	local at,_,models = Death.dropGear(player, character, character:GetAttribute("LastSafeAt") or character:GetPivot().Position)
	-- Kill feed, and a Soul for a PvP kill (the killer gets first pick of it).
	local attacker=Combat.onDied(player, at, function(itemId: string, amount: number, where: Vector3, killer: Player)
		Drops.reserve(Drops.spawn(itemId, amount, where), killer)
	end)
	require(script.Parent.Restitution).track(player,attacker,models)
end

return Death
