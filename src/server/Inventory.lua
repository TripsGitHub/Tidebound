-- What every player carries, holds and wears. Lives on the server so it can't be faked.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local GearAccess = require(Shared.GearAccess)
local Remotes = require(Shared.Remotes)
local Appearance = require(script.Parent.Appearance)

type PlayerData = {
	items: { [string]: number },
	equipped: string?,
	armour: { [string]: string }, -- slot -> itemId (worn items stay counted in items)
	combatOut: { [string]: boolean }?, -- weapons and tools brought out in the current fight
}

local Inventory = {}
local Ledger=require(script.Parent.Ledger)
local data: { [Player]: PlayerData } = {}

function Inventory.init(player: Player)
	data[player] = { items = {}, equipped = nil, armour = {} }
	Ledger.reset(player,{})
	player:GetAttributeChangedSignal("Level"):Connect(function()
		Inventory.validateGear(player)
	end)
	-- When a fight ends without dying, what you brought out is safe again.
	player:GetAttributeChangedSignal("InCombat"):Connect(function()
		local d = data[player]
		if d and player:GetAttribute("InCombat") ~= true then
			d.combatOut = nil
		end
	end)
end

function Inventory.removePlayer(player: Player)
	data[player] = nil
end

function Inventory.bagSize(player: Player): number
	local d = data[player]
	local bag = d and d.armour.bag
	return if bag then Items[bag].bagSize or Config.BaseBagSize else Config.BaseBagSize
end

function Inventory.used(player: Player): number
	local d = data[player]
	if not d then
		return 0
	end
	local total = 0
	for itemId, count in d.items do
		-- Worn armour and your bag don't take up bag space.
		local item = Items[itemId]
		local worn = item.kind == "armour" and d.armour[item.slot] == itemId
		total += (if worn then count - 1 else count) * (item.weight or 1)
	end
	return math.floor(total * 10 + 0.5) / 10
end

function Inventory.space(player: Player): number
	return math.max(0, Inventory.bagSize(player) - Inventory.used(player))
end

function Inventory.sync(player: Player)
	local d = data[player]
	if d then
		Ledger.check(player,d.items)
		Remotes.Inventory:FireClient(player, d.items, d.equipped, d.armour, Inventory.bagSize(player))
		player:SetAttribute("BagUsed", Inventory.used(player))
		player:SetAttribute("BagSize", Inventory.bagSize(player))
		-- Armour %s for the badges over everyone's nameplate.
		player:SetAttribute("DefMob", math.floor(Inventory.defense(player, "mob") * 1000 + 0.5) / 10)
		player:SetAttribute("DefPlayer", math.floor(Inventory.defense(player, "player") * 1000 + 0.5) / 10)
		-- The tier most of your armour is made of (chestplate wins a tie), so the
		-- shield badge can be drawn in that material.
		local votes, best, bestN = {}, nil, 0
		for slot, id in d.armour do
			local t = string.match(id, "^(.-)_") 
			if t and slot ~= "bag" then
				votes[t] = (votes[t] or 0) + (if slot == "body" then 1.5 else 1)
				if votes[t] > bestN then
					best, bestN = t, votes[t]
				end
			end
		end
		player:SetAttribute("ArmourTier", best)
	end
end

function Inventory.count(player: Player, itemId: string): number
	local d = data[player]
	return d and d.items[itemId] or 0
end

-- Adds up to `amount`, limited by bag space unless `ignoreSpace`. Returns how many were added.
function Inventory.add(player: Player, itemId: string, amount: number, ignoreSpace: boolean?): number
	local d = data[player]
	assert(Items[itemId], "Unknown item " .. tostring(itemId))
	if not d or not Ledger.valid(player,itemId,amount) then
		return 0
	end
	Ledger.check(player,d.items)
	local weight = Items[itemId].weight or 1
	local n = if ignoreSpace or weight == 0 then amount else math.min(amount, math.floor(Inventory.space(player) / weight + 1e-6))
	if Items[itemId].permanent then n = math.min(n, 1 - (d.items[itemId] or 0)) end
	-- Overweight bags have no free slots. Never report a negative transfer.
	if n<=0 then return 0 end
	if n > 0 then
		d.items[itemId] = (d.items[itemId] or 0) + n
		Ledger.change(player,itemId,n,"Credit")
		Inventory.sync(player)
	end
	return n
end

function Inventory.hasAll(player: Player, cost: { [string]: number }): boolean
	for itemId, amount in cost do
		if Inventory.count(player, itemId) < amount then
			return false
		end
	end
	return true
end

function Inventory.takeAll(player: Player, cost: { [string]: number }): boolean
	local d = data[player]
	if not d then return false end
	Ledger.check(player,d.items)
	for id,n in cost do
		if not Items[id] or not Ledger.valid(player,id,n) then return false end
	end
	if not Inventory.hasAll(player, cost) then
		return false
	end
	for itemId in cost do
		if Items[itemId].permanent then return false end
	end
	for itemId, amount in cost do
		local left = d.items[itemId] - amount
		Ledger.change(player,itemId,-amount,"Debit")
		d.items[itemId] = if left > 0 then left else nil
		if left <= 0 then
			if d.equipped == itemId then
				d.equipped = nil
				Appearance.setTool(player, nil)
			end
			local item = Items[itemId]
			if item.kind == "armour" and d.armour[item.slot] == itemId then
				d.armour[item.slot] = nil
				Appearance.setArmour(player, d.armour)
			end
		end
	end
	Inventory.sync(player)
	return true
end

function Inventory.take(player: Player, itemId: string, amount: number): boolean
	return Inventory.takeAll(player, { [itemId] = amount })
end

function Inventory.getAll(player: Player): { [string]: number }
	local d = data[player]
	return if d then table.clone(d.items) else {}
end

-- Every weapon or tool brought out during the current fight (see setEquipped).
function Inventory.combatOut(player: Player): { string }
	local d = data[player]
	local out = {}
	if d and d.combatOut then
		for id in d.combatOut do
			table.insert(out, id)
		end
	end
	return out
end
function Inventory.clearCombatOut(player: Player)
	local d = data[player]
	if d then
		d.combatOut = nil
	end
end

function Inventory.getArmour(player: Player): { [string]: string }
	local d = data[player]
	return if d then table.clone(d.armour) else {}
end

-- Removes everything except the listed item ids.
function Inventory.clearExcept(player: Player, keep: { [string]: boolean })
	local d = data[player]
	if not d then
		return
	end
	local newItems = {}
	for itemId, count in d.items do
		if keep[itemId] or Items[itemId].permanent or Items[itemId].bound then
			newItems[itemId] = 1
		end
	end
	d.items = newItems
	Ledger.reset(player,newItems)
	for slot, itemId in d.armour do
		if not newItems[itemId] then
			d.armour[slot] = nil
		end
	end
	if d.equipped and not newItems[d.equipped] then
		d.equipped = nil
	end
	Appearance.setArmour(player, d.armour)
	Appearance.setTool(player, d.equipped)
	Inventory.sync(player)
end

function Inventory.getEquipped(player: Player): string?
	local d = data[player]
	return d and d.equipped
end

-- In combat (the InCombat attribute, see Combat.lua) your gear is locked: you can't
-- switch or put away what you hold, take armour on or off, or get rid of the last of
-- an item you're holding or wearing. Logging out to dodge a fight drops it all.
local LOCK_TEXT = "You can't change your gear while in combat!"
function Inventory.inCombat(player: Player): boolean
	return player:GetAttribute("InCombat") == true
end
-- Would taking `amount` of itemId take away gear the player has on, mid-combat?
function Inventory.gearLocked(player: Player, itemId: string, amount: number): boolean
	local d = data[player]
	if Items[itemId] and (Items[itemId].permanent or Items[itemId].bound) then
		Remotes.Notify:FireClient(player, "Lucky items stay with you: they cannot be dropped, stored or traded.", "warn")
		return true
	end
	-- The starter Rock never leaves you: it can't be dropped, stored, sold or traded
	-- away (losing it left new players with nothing to gather with).
	if d and itemId == "rock" and (d.items.rock or 0) - amount < 1 then
		Remotes.Notify:FireClient(player, "Your Rock always stays with you", "warn")
		return true
	end
	if not d or not Inventory.inCombat(player) then
		return false
	end
	local item = Items[itemId]
	local worn = item and item.kind == "armour" and d.armour[item.slot] == itemId
	-- Worn armour can't leave your bag at all mid-fight (not even a spare copy
	-- of it), and nor can the last of what you hold or brought out in this fight.
	local brought = d.combatOut and d.combatOut[itemId]
	if worn or ((d.equipped == itemId or brought) and (d.items[itemId] or 0) - amount <= 0) then
		Remotes.Notify:FireClient(player, LOCK_TEXT, "warn")
		return true
	end
	return false
end

function Inventory.setEquipped(player: Player, itemId: string?)
	local d = data[player]
	if not d then
		return
	end
	if itemId ~= nil then
		local item = Items[itemId]
		if item and item.permanent and not Inventory.luckyReady(player) then return end
		if not item or (d.items[itemId] or 0) <= 0 or item.kind == "resource" or item.kind == "armour" then
			return
		end
		if not GearAccess.canEquip(itemId, player:GetAttribute("Level") or 1) then
			Remotes.Notify:FireClient(player, item.name .. " requires level " .. GearAccess.requiredLevel(itemId) .. " to equip.", "warn")
			return
		end
	end
	-- In combat you may switch freely, but every weapon and tool you bring out is
	-- at stake: die before the fight ends and you drop all of them (Death.lua).
	if Inventory.inCombat(player) then
		d.combatOut = d.combatOut or {}
		if d.equipped and d.equipped ~= "rock" and Items[d.equipped].kind == "tool" then
			d.combatOut[d.equipped] = true
		end
		if itemId and itemId ~= "rock" and Items[itemId].kind == "tool" then
			d.combatOut[itemId] = true
		end
	else
		d.combatOut = nil
	end
	d.equipped = itemId
	Appearance.setTool(player, itemId)
	Inventory.sync(player)
end

-- Put on a piece of armour, or take it off if it's already worn.
function Inventory.toggleWear(player: Player, itemId: string)
	local d = data[player]
	local item = Items[itemId]
	if not d or not item or item.kind ~= "armour" or (d.items[itemId] or 0) <= 0 then
		return
	end
	if item.permanent and not Inventory.luckyReady(player) then return end
	if Inventory.inCombat(player) then
		Remotes.Notify:FireClient(player, LOCK_TEXT, "warn")
		Inventory.sync(player)
		return
	end
	if d.armour[item.slot] == itemId then
		if item.slot == "bag" then
			-- Taking the bag off would overflow it.
			local after = Inventory.used(player) + 1
			if after > Config.BaseBagSize then
				Remotes.Notify:FireClient(player, "Empty your bag before taking it off.", "warn")
				return
			end
		end
		d.armour[item.slot] = nil
	else
		if not GearAccess.canEquip(itemId, player:GetAttribute("Level") or 1) then
			Remotes.Notify:FireClient(player, item.name .. " requires level " .. GearAccess.requiredLevel(itemId) .. " to equip.", "warn")
			return
		end
		d.armour[item.slot] = itemId
	end
	Appearance.setArmour(player, d.armour)
	Inventory.sync(player)
end

-- Total damage reduction from worn armour (0 to 0.9).
-- How much of a hit the player's armour blocks (0..0.9). `vs` is what's hitting them:
-- "mob" (animals, bosses) or "player"; each set is better against one or the other.
function Inventory.defense(player: Player, vs: string?): number
	local d = data[player]
	if not d then
		return 0
	end
	local total = 0
	for _, itemId in d.armour do
		local item = Items[itemId]
		local mult = if vs == "mob" then item.vsMob elseif vs == "player" then item.vsPlayer else 1
		total += (item.defense or 0) * (mult or 1)
	end
	return math.min(total, 0.92)
end

-- A copy of what the player has, for saving. Plain tables only (DataStore-safe).
function Inventory.export(player: Player): { items: { [string]: number }, armour: { [string]: string }, equipped: string? }?
	local d = data[player]
	if not d then
		return nil
	end
	Ledger.check(player,d.items)
	return { items = table.clone(d.items), armour = table.clone(d.armour), equipped = d.equipped }
end

-- Restores saved items. Anything that no longer exists in Items.lua is dropped, and
-- armour only goes back on if the player still has it and it fits that slot.
function Inventory.load(player: Player, saved: { [string]: any })
	local d = data[player]
	if not d or type(saved) ~= "table" then
		return
	end
	local items = {}
	if type(saved.items) == "table" then
		for itemId, count in saved.items do
			if type(itemId) == "string" and Items.LEGACY[itemId] then
				itemId = Items.LEGACY[itemId]
			end
			if type(itemId) == "string" and Items[itemId] and type(count) == "number" and count >= 1 then
				items[itemId] = (items[itemId] or 0) + math.floor(count)
			end
		end
	end
	local armour = {}
	if type(saved.armour) == "table" then
		for slot, itemId in saved.armour do
			local item = type(itemId) == "string" and Items[itemId]
			if item and item.kind == "armour" and item.slot == slot and items[itemId] and GearAccess.canEquip(itemId, player:GetAttribute("Level") or 1) then
				armour[slot] = itemId
			end
		end
	end
	for id,n in items do
		if not Ledger.valid(player,id,n) then items[id]=nil
		elseif Items[id].permanent and n>1 then
			items[id]=1
			require(script.Parent.Guard).signal(player,"Inventory",n,"Duplicate permanent "..id)
		end
	end
	d.items = items
	Ledger.reset(player,items)
	d.armour = armour
	d.equipped = if type(saved.equipped) == "string" and items[saved.equipped] and GearAccess.canEquip(saved.equipped, player:GetAttribute("Level") or 1) then saved.equipped else nil
	Inventory.sync(player)
end

-- Level resets and old saves may leave over-level gear equipped. Keep the items.
function Inventory.validateGear(player: Player)
	local d = data[player]
	if not d then return end
	local level = player:GetAttribute("Level") or 1
	local changed = false
	if d.equipped and not GearAccess.canEquip(d.equipped, level) then
		d.equipped = nil
		changed = true
	end
	for slot, id in d.armour do
		if not GearAccess.canEquip(id, level) then d.armour[slot] = nil; changed = true end
	end
	if changed then
		Inventory.reapplyAppearance(player)
		Inventory.sync(player)
	end
end

function Inventory.reapplyAppearance(player: Player)
	local d = data[player]
	if d then
		Appearance.setArmour(player, d.armour)
		Appearance.setTool(player, d.equipped)
	end
end

function Inventory.luckyReady(player: Player): boolean
	local left = (player:GetAttribute("LuckyReadyAt") or 0) - workspace:GetServerTimeNow()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	if left > 0 then
		Remotes.Notify:FireClient(player, "Lucky gear recharges in " .. math.ceil(left) .. "s", "warn")
		return false
	end
	return true
end

function Inventory.autoEquipLucky(player: Player)
	local d = data[player]
	if not d or Inventory.inCombat(player) or not Inventory.luckyReady(player) then return end
	for _, id in Items.LUCKY do
		local item = Items[id]
		if (d.items[id] or 0) > 0 and item.kind == "armour" and not d.armour[item.slot] then
			d.armour[item.slot] = id
		end
	end
	if not d.equipped and (d.items.lucky_harvester or 0) > 0 then d.equipped = "lucky_harvester" end
	Inventory.reapplyAppearance(player)
	Inventory.sync(player)
end

-- Remove just the equipped copy even when another copy remains in the bag.
function Inventory.loseGear(player: Player, ids: {string}): {string}
	local d = data[player]
	local lost = {}
	if not d then return lost end
	Ledger.check(player,d.items)
	for _, id in ids do
		local n = d.items[id] or 0
		if n > 0 and Items[id] and Items[id].slot ~= "bag" and not Items[id].permanent then
			d.items[id] = if n > 1 then n - 1 else nil
			Ledger.change(player,id,-1,"Death")
			table.insert(lost, id)
		end
	end
	d.equipped = nil
	for slot in d.armour do
		if slot ~= "bag" then d.armour[slot] = nil end
	end
	Inventory.sync(player)
	return lost
end

function Inventory.suspendLucky(player: Player)
	local d = data[player]
	if not d then return end
	for slot, id in d.armour do
		if slot ~= "bag" and Items[id].permanent then d.armour[slot] = nil end
	end
	if d.equipped and Items[d.equipped].permanent then d.equipped = nil end
	Inventory.reapplyAppearance(player)
	Inventory.sync(player)
end

function Inventory.onRespawn(player: Player, character: Model)
	-- Restart on every character (also reconnects), so leaving cannot bypass recharge.
	local seconds = require(Shared.Store).LuckyCooldown
	player:SetAttribute("LuckyReadyAt", workspace:GetServerTimeNow() + seconds)
	Inventory.suspendLucky(player)
	task.delay(seconds, function()
		if player.Parent and player.Character == character then Inventory.autoEquipLucky(player) end
	end)
end

return Inventory
