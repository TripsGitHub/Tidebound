-- Crafting recipes. tab: which crafting tab it shows in. level: level needed.
local Recipes = {
	-- Tools
	{ id = "wood_club", tab = "Tools", level = 1, cost = { log = 3, stick = 1 } },
	{ id = "wood_harvester", tab = "Tools", level = 1, cost = { log = 2, stick = 2, stone = 2 } },
	{ id = "stone_harvester", tab = "Tools", level = 4, cost = { stick = 3, stone = 10, log = 2 } },
	{ id = "stone_sword", tab = "Tools", level = 4, cost = { log = 4, stone = 10, stick = 2 } },
	{ id = "wood_sword", tab = "Tools", level = 2, cost = { log = 5, stick = 2 } },

	-- Armour
	{ id = "leather_bag", tab = "Armour", level = 2, cost = { leather = 3, leaves = 6 } },
	{ id = "wood_boots", tab = "Armour", level = 2, cost = { log = 4, leaves = 2 } },
	{ id = "wood_helmet", tab = "Armour", level = 3, cost = { log = 5, leaves = 2 } },
	{ id = "wood_legs", tab = "Armour", level = 4, cost = { log = 6, leaves = 3 } },
	{ id = "wood_body", tab = "Armour", level = 4, cost = { log = 8, leaves = 3 } },
	{ id = "stone_boots", tab = "Armour", level = 4, cost = { stone = 6, leather = 2 } },
	{ id = "stone_helmet", tab = "Armour", level = 5, cost = { stone = 10, leather = 2 } },
	{ id = "stone_legs", tab = "Armour", level = 5, cost = { stone = 14, leather = 3 } },
	{ id = "stone_body", tab = "Armour", level = 6, cost = { stone = 18, leather = 4 } },
	{ id = "aqua_mask", tab = "Armour", level = 6, cost = { leather = 4, sticky_slime = 6, stone = 4 } },
	{ id = "pearl_helm", tab = "Armour", level = 15, cost = { silver_bar = 8, sticky_slime = 10, leather = 6 } },
	{ id = "explorer_pack", tab = "Armour", level = 14, cost = { leather = 16, gold_bar = 4, sticky_slime = 4 } },


	-- Cave and boss gear (levels on the 1-20 scale like the rest)
	{ id = "maw_key", tab = "Tools", level = 9, cost = { key_fragment = 3, gold_bar = 4 } },
	-- Trader-only gear (trader = which trader makes it, see Traders.lua). The
	-- Blacksmith: boss gear and his own tools.
	{ id = "fang_blade", tab = "Tools", level = 19, trader = "blacksmith", cost = { queen_fang = 1, diamond = 6, gold_bar = 3, leather = 4 } },
	{ id = "golem_harvester", tab = "Tools", level = 20, trader = "blacksmith", cost = { golem_heart = 1, obsidian = 8, sunsteel_bar = 4 } },
	{ id = "warden_pack", tab = "Armour", level = 19, trader = "blacksmith", cost = { warden_core = 1, amethyst = 4, leather = 12 } },
	{ id = "ember_cleaver", tab = "Tools", level = 18, trader = "blacksmith", cost = { obsidian = 10, sunstone = 8, gold_bar = 4 } },
	{ id = "titan_harvester", tab = "Tools", level = 19, trader = "blacksmith", cost = { diamond = 8, obsidian = 6, moonstone = 4, sunsteel_bar = 4 } },
	-- The Reaper: the Soul Sword and its upgrades (each takes the last blade).
	{ id = "soul_sword", tab = "Tools", level = 14, trader = "reaper", cost = { diamond = 6, sunstone = 4, soul = 2 } },
	{ id = "soul_sword_2", tab = "Tools", level = 16, trader = "reaper", cost = { soul_sword = 1, soul = 6, amethyst = 6 } },
	{ id = "soul_reaver", tab = "Tools", level = 18, trader = "reaper", cost = { soul_sword_2 = 1, soul = 14, obsidian = 6, queen_fang = 1 } },
	{ id = "reaper_scythe", tab = "Tools", level = 20, trader = "reaper", cost = { soul_reaver = 1, soul = 25, moonstone = 6, warden_core = 1 } },
	-- The wandering merchant: crates and the rare crate-only materials.
	{ id = "rare_crate", tab = "Tools", level = 4, trader = true, cost = { gold_ore = 8, leather = 6 } },
	{ id = "epic_crate", tab = "Tools", level = 10, trader = true, cost = { diamond = 4, amethyst = 3 } },
	{ id = "mythic_crate", tab = "Tools", level = 16, trader = true, cost = { moonstone = 6, diamond = 6, key_fragment = 2 } },
	{ id = "star_shard", tab = "Tools", level = 15, trader = true, cost = { moonstone = 4, sunstone = 6, diamond = 2 } },
	{ id = "abyss_pearl", tab = "Tools", level = 17, trader = true, cost = { moonstone = 6, amethyst = 3, obsidian = 4 } },
	{ id = "ancient_rune", tab = "Tools", level = 17, trader = true, cost = { obsidian = 8, key_fragment = 3 } },

	-- Slime armour: soaks up beasts' bites, weak against other players' blades.
	{ id = "slime_boots", tab = "Armour", level = 9, cost = { sticky_slime = 10, leather = 2 } },
	{ id = "slime_helmet", tab = "Armour", level = 9, cost = { sticky_slime = 14, leather = 2 } },
	{ id = "slime_legs", tab = "Armour", level = 10, cost = { sticky_slime = 18, leather = 3 } },
	{ id = "slime_body", tab = "Armour", level = 10, cost = { sticky_slime = 24, leather = 4 } },

	-- Buildables
	{ id = "campfire", tab = "Buildables", level = 1, cost = { log = 3, stick = 2, stone = 3 } },
	{ id = "wood_base", tab = "Buildables", level = 3, cost = { log = 30 } },
	{ id = "wood_wall", tab = "Buildables", level = 3, cost = { log = 8 } },
	{ id = "storage_chest", tab = "Buildables", level = 3, cost = { log = 10, stick = 4 } },
	{ id = "wood_gate", tab = "Buildables", level = 4, cost = { log = 8, stick = 2 } },
	{ id = "stone_base", tab = "Buildables", level = 8, cost = { stone = 50, sticky_slime = 4 } },
	{ id = "large_stone_base", tab = "Buildables", level = 12, cost = { stone = 90, sticky_slime = 8, silver_bar = 4 } },
	{ id = "stone_wall", tab = "Buildables", level = 8, cost = { stone = 14, sticky_slime = 2 } },
	{ id = "stone_gate", tab = "Buildables", level = 8, cost = { stone = 14, log = 4, sticky_slime = 2 } },
	{ id = "wood_floor", tab = "Buildables", level = 3, cost = { log = 6 } },
	{ id = "wood_roof", tab = "Buildables", level = 3, cost = { log = 8, leaves = 6 } },
	{ id = "stone_floor", tab = "Buildables", level = 8, cost = { stone = 10 } },
	{ id = "stone_roof", tab = "Buildables", level = 8, cost = { stone = 12, log = 4 } },

	-- Round 7: lights, beds, traps, ladders, carts, rafts, shields, bows
	{ id = "tribe_totem", tab = "Buildables", level = 6, cost = { log = 20, stone = 20, leaves = 10 } },
	{ id = "torch", tab = "Buildables", level = 2, cost = { stick = 3, leaves = 2, log = 1 } },
	{ id = "ladder", tab = "Buildables", level = 3, cost = { log = 4, stick = 6 } },
	{ id = "bed", tab = "Buildables", level = 3, cost = { log = 8, leaves = 10, leather = 3 } },
	{ id = "spike_trap", tab = "Buildables", level = 5, cost = { log = 4, stone = 8 } },
	{ id = "lamp", tab = "Buildables", level = 9, cost = { log = 3, silver_bar = 1, sticky_slime = 2 } },
	{ id = "plant_box", tab = "Buildables", level = 2, cost = { log = 6, stick = 4, leaves = 4 } },
	{ id = "wood_cart", tab = "Buildables", level = 3, cost = { log = 14, stick = 6 } },
	{ id = "stone_cart", tab = "Buildables", level = 5, cost = { log = 10, stone = 16 } },
	{ id = "silver_cart", tab = "Buildables", level = 9, cost = { log = 10, silver_bar = 8 } },
	{ id = "gold_cart", tab = "Buildables", level = 11, cost = { log = 12, gold_bar = 8 } },
	{ id = "log_raft", tab = "Buildables", level = 2, cost = { log = 10, leaves = 6 } },
	{ id = "sail_raft", tab = "Buildables", level = 8, cost = { log = 14, leather = 6, sticky_slime = 3 } },
	{ id = "gold_raft", tab = "Buildables", level = 12, cost = { log = 18, leather = 8, gold_bar = 6 } },
	{ id = "wood_shield", tab = "Armour", level = 2, cost = { log = 6, leather = 1 } },
	{ id = "stone_shield", tab = "Armour", level = 4, cost = { stone = 12, leather = 3 } },
	{ id = "wood_bow", tab = "Tools", level = 3, cost = { log = 3, stick = 4, leather = 1 } },
	{ id = "arrow", tab = "Tools", level = 3, amount = 10, cost = { stick = 3, stone = 2, leaves = 2 } },
}

-- Every tier from Silver up: a harvester and sword first (the harvester mines the next
-- tier's ore), then armour. Each piece takes that tier's ore, and the bigger pieces
-- also take some of the tier below's, so you can't skip a tier.
local Ores = require(script.Parent.Ores)
-- Metal ores have to be smelted into bars first (Smelting.lua); crystals are used as cut.
local BAR = { silver_ore = "silver_bar", gold_ore = "gold_bar", sunstone = "sunsteel_bar" }
local function material(item: string): string
	return BAR[item] or item
end
for i, ore in Ores do
	local prev = Ores[i - 1]
	local m = 1 + 0.1 * (i - 1) -- later tiers need a bit more ore
	local function cost(n: number, extra: { [string]: number }, prevAmount: number?)
		local c = table.clone(extra)
		c[material(ore.item)] = math.ceil(n * m)
		if prev and prevAmount then
			c[material(prev.item)] = prevAmount
		end
		return c
	end
	local L, L2 = ore.level, ore.level + 1
	local t = ore.tier
	table.insert(Recipes, { id = t .. "_harvester", tab = "Tools", level = L, cost = cost(8, { stick = 4 }, 3) })
	table.insert(Recipes, { id = t .. "_sword", tab = "Tools", level = L, cost = cost(10, { log = 3 }, 4) })
	table.insert(Recipes, { id = t .. "_boots", tab = "Armour", level = L, cost = cost(6, { leather = 2 }) })
	table.insert(Recipes, { id = t .. "_helmet", tab = "Armour", level = L, cost = cost(9, { leather = 2 }) })
	table.insert(Recipes, { id = t .. "_legs", tab = "Armour", level = L2, cost = cost(12, { leather = 3 }, 4) })
	table.insert(Recipes, { id = t .. "_body", tab = "Armour", level = L2, cost = cost(15, { leather = 4 }, 6) })
	table.insert(Recipes, { id = t .. "_bag", tab = "Armour", level = L2, cost = cost(10, { leather = 6, sticky_slime = 2 }, 4) })
	table.insert(Recipes, { id = t .. "_shield", tab = "Armour", level = L, cost = cost(9, { leather = 3 }, 3) })
	table.insert(Recipes, { id = t .. "_wall", tab = "Buildables", level = L, cost = cost(10, { stone = 6 }) })
	table.insert(Recipes, { id = t .. "_gate", tab = "Buildables", level = L, cost = cost(10, { stone = 6, log = 4 }) })
	table.insert(Recipes, { id = t .. "_floor", tab = "Buildables", level = L, cost = cost(6, { stone = 4 }) })
	table.insert(Recipes, { id = t .. "_roof", tab = "Buildables", level = L, cost = cost(7, { log = 4 }) })
	table.insert(Recipes, { id = t .. "_chest", tab = "Buildables", level = L, cost = cost(8, { log = 8 }) })
	local Items = require(script.Parent.Items)
	local bowId = if Items[t .. "_crossbow"] then t .. "_crossbow" else t .. "_bow"
	if Items[bowId] then
		table.insert(Recipes, { id = bowId, tab = "Tools", level = L, cost = cost(if Items[bowId].crossbow then 9 else 7, { log = 2, leather = 2 }, 2) })
	end
end

-- Aqua (Tidecaller, Mythic) gear: Moonstone plus the crate-only Mythic materials. Made
-- only by the Fish (Traders.lua), never at the crafting menu.
for _, r in {
	{ "harvester", "Tools", 18, { moonstone = 8, star_shard = 3, ancient_rune = 1, queen_fang = 1 } },
	{ "sword", "Tools", 18, { moonstone = 10, star_shard = 3, abyss_pearl = 1, warden_core = 1 } },
	{ "shield", "Armour", 18, { moonstone = 8, star_shard = 2, abyss_pearl = 1 } },
	{ "boots", "Armour", 18, { moonstone = 6, star_shard = 2, leather = 4 } },
	{ "helmet", "Armour", 19, { moonstone = 9, star_shard = 3, ancient_rune = 1 } },
	{ "legs", "Armour", 19, { moonstone = 12, star_shard = 3, abyss_pearl = 1 } },
	{ "body", "Armour", 20, { moonstone = 15, star_shard = 4, abyss_pearl = 1, ancient_rune = 1, golem_heart = 1 } },
	{ "bag", "Armour", 20, { moonstone = 10, star_shard = 3, ancient_rune = 2, leather = 10 } },
} do
	table.insert(Recipes, { id = "tidecaller_" .. r[1], tab = r[2], level = r[3], cost = r[4], trader = "fish" })
end

-- A whole tier's gear unlocks together, at the level of its first piece: reaching
-- Silver's level opens the silver harvester, sword, shield, bow and all the armour
-- at once, instead of one piece a level.
do
	local GEAR = { "harvester", "sword", "boots", "helmet", "legs", "body", "bag", "shield", "bow", "crossbow" }
	local tierLevel: { [string]: number } = {}
	local function tierOf(id: string): string?
		for _, g in GEAR do
			local t = string.match(id, "^(.-)_" .. g .. "$")
			if t then
				return t
			end
		end
		return nil
	end
	for _, r in Recipes do
		local t = tierOf(r.id)
		if t then
			tierLevel[t] = math.min(tierLevel[t] or math.huge, r.level)
		end
	end
	for _, r in Recipes do
		local t = tierOf(r.id)
		if t then
			r.level = tierLevel[t]
		end
	end
end

-- Wood is for Wood gear only: no other armour, shield or bag takes logs or sticks.
for _, r in Recipes do
	if r.tab == "Armour" and not string.match(r.id, "^wood_") then
		r.cost.log, r.cost.stick = nil, nil
	end
end

-- Cheaper crafting across the board (x0.75), and cheaper still (x0.6) for the
-- everyday, low-value things: camp gear, lights, ladders, floors, roofs, chests,
-- arrows, carts, rafts, wood gear and the first bag.
local LOW_VALUE = {
	campfire = true, torch = true, ladder = true, bed = true, plant_box = true, spike_trap = true,
	lamp = true, storage_chest = true, arrow = true, wood_club = true, wood_bow = true,
	wood_shield = true, leather_bag = true, wood_cart = true, stone_cart = true, log_raft = true,
	wood_boots = true, wood_helmet = true, wood_legs = true, wood_body = true,
}
local function lowValue(id: string): boolean
	return LOW_VALUE[id] == true or string.match(id, "_floor$") ~= nil or string.match(id, "_roof$") ~= nil
		or string.match(id, "_chest$") ~= nil or string.match(id, "_surface$") ~= nil
end
for _, r in Recipes do
	local k = if lowValue(r.id) then 0.6 else 0.75
	for id, n in r.cost do
		r.cost[id] = math.max(1, math.ceil(n * k))
	end
end

-- Recipes above are on a 1-20 scale; spread them over the real level range.
local Config = require(script.Parent.Config)
for _, r in Recipes do
	r.level = Config.ScaleLevel(r.level)
end

-- Lowest level first, so the crafting screen lists them in the order you unlock them.
local order = {}
for i, r in Recipes do
	order[r] = i
end
table.sort(Recipes, function(a, b)
	if a.level ~= b.level then
		return a.level < b.level
	end
	return order[a] < order[b]
end)

return Recipes
