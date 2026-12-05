-- Equip found gear one material tier before its crafting tier; shared by UI/server.
local Config = require(script.Parent.Config)
local Items = require(script.Parent.Items)
local Recipes = require(script.Parent.Recipes)
local Tiers = require(script.Parent.Tiers)
local GearAccess = {}
local craftLevels, tierLevels = {}, {}

for _, recipe in Recipes do
	local item = Items[recipe.id]
	if item and (item.kind == "tool" or item.kind == "armour") then
		craftLevels[recipe.id] = math.min(craftLevels[recipe.id] or math.huge, recipe.level)
		local tier = Tiers.split(recipe.id)
		if tier and Tiers.list[tier.rank] == tier then
			tierLevels[tier.rank] = math.min(tierLevels[tier.rank] or math.huge, recipe.level)
		end
	end
end
-- Keep the material ladder ordered even if a special trader's recipe is earlier.
for rank in Tiers.list do
	tierLevels[rank] = math.max(tierLevels[rank] or Config.MaxLevel, tierLevels[rank - 1] or 1)
end

function GearAccess.requiredLevel(itemId: string): number
	local item = Items[itemId]
	if not item or (item.kind ~= "tool" and item.kind ~= "armour") then return 1 end
	-- Purchased Lucky Silver gear is explicitly starter equipment.
	if item.permanent and item.modelId and string.match(itemId, "^lucky_") then return 1 end
	local tier = (item.tier and Tiers.get(item.tier)) or Tiers.split(itemId)
	if tier then
		return tierLevels[math.max(1, tier.rank - Config.GearTierAllowance)] or 1
	end
	-- Non-material relics and specialist gear use the material band of their recipe.
	local craftLevel = craftLevels[itemId]
	if not craftLevel then return 1 end
	local rank = 1
	for i, level in tierLevels do
		if level <= craftLevel then rank = i end
	end
	return tierLevels[math.max(1, rank - Config.GearTierAllowance)] or 1
end

function GearAccess.canEquip(itemId: string, level: number): boolean
	return level >= GearAccess.requiredLevel(itemId)
end

return GearAccess
