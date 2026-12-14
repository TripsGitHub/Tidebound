-- Every trader NPC who deals in Shells or goods: the wandering traders who move about,
-- and the traders who stay put (the spawn Supply Trader, the Dock and Hill Traders at
-- the outposts, and the three grotto strangers). The four special traders who make
-- gear from your materials (Reaper, Blacksmith, Fish, Curio Dealer) are in Traders.lua.
--
-- Stock works like a market stall that refreshes:
--   * Every trader restocks on one shared clock, every Config.TraderRestockSeconds
--     (the panel shows the countdown). A restock rolls their lists again.
--   * Each offer has limited stock per player per restock (Buy, Sell or Swap that many
--     times, then "Sold out" until the next restock).
--   * Three kinds of deal: they sell for Shells, they buy for Shells, and swaps (item
--     for item, no Shells).
--   * Rare offers (chance) only show up on some restocks. Night offers (when = "night")
--     only roll at a restock that happens at night, day offers only by day. A rare
--     offer that rolls gets a banner for everyone.
--
-- Wandering traders, commonest first (they set up at the islands' points of interest,
-- show a few random offers from their line of trade, and move on after about 10 to 13
-- minutes, one at a time, never while someone is at their stall):
--   Pleb Trader     common     scraps: wood, sticks, rock, leaves, berries
--   Fisher          common     fish, coconuts, slime
--   Farmer          common     seeds, vegetables, fruit
--   Hunter          uncommon   leather, meat, bows and arrows
--   Ore Trader      uncommon   ores, bars, key fragments, supply crates
--   Star Merchant   rare       sunstone, diamonds, star shards, rare crates
--   Rich Trader     legendary  epic crates, abyss pearls, runes; pays well for the rarest
-- Three are out at once, never two of the same kind. Rare and legendary arrivals get
-- a banner; the rarest one out is pinned on the map (MerchantAt).
--
-- Traders who stay put show every common offer they have (plus whatever rare stock
-- rolled), all the time:
--   Supply Trader   (spawn)            food, wood, rock; cooks your raw catch
--   Dock Trader     (dock outpost)     fish, rafts, diving gear
--   Hill Trader     (hill outpost)     ore, leather, arrows
--   Pearl Diver     (Pearl Grotto)     diving gear and pearls
--   Drowned Hermit  (Drowned Hollow)   swaps gems up the ladder
--   Vault Keeper    (Abyssal Vault)    the rarest swaps: moonstone, star shards, crates
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Config = require(Shared.Config)
local Release = require(Shared.Release)
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)
local Progression = require(script.Parent.Progression)

local Wanderers = {}

-- give/giveAmount: a swap (you hand over giveAmount give, you get amount item).
-- stock: deals per player per restock (defaults below). chance: rolls on only some
-- restocks. when: "night" or "day" only.
type Offer = { item: string, amount: number, price: number, give: string?, giveAmount: number?, stock: number?, chance: number?, when: string? }
type Extra = { stock: number?, chance: number?, when: string? }
type Kind = {
	id: string,
	name: string,
	rarity: string,
	weight: number,
	level: number,
	outfit: { shirt: Color3, pants: Color3, skin: Color3, hair: number?, face: number? },
	cloth: Color3?,
	line: string?,
	sells: { Offer },
	buys: { Offer },
	swaps: { Offer }?,
}

local rgb = Color3.fromRGB
local function o(item: string, amount: number, price: number, extra: Extra?): Offer
	local e = extra or {}
	return { item = item, amount = amount, price = price, stock = e.stock, chance = e.chance, when = e.when }
end
-- swap(you give, how many, you get, how many)
local function swap(give: string, giveAmount: number, item: string, amount: number, extra: Extra?): Offer
	local e = extra or {}
	return { item = item, amount = amount, price = 0, give = give, giveAmount = giveAmount, stock = e.stock, chance = e.chance, when = e.when }
end

-- Default deals per player per restock.
local STOCK = { buy = 5, sell = 4, swap = 2, rare = 1 }
-- A rare offer with this chance or lower gets a banner when it rolls.
local BANNER_CHANCE = 0.2

local KINDS: { Kind } = {
	{
		id = "pleb", name = "Pleb Trader", rarity = "Common", weight = 30, level = 8,
		outfit = { shirt = rgb(128, 110, 88), pants = rgb(84, 70, 56), skin = rgb(214, 170, 130), hair = 63690008, face = 144075659 },
		cloth = rgb(140, 120, 96),
		line = "Wood, rock, odds and ends. Cheap, and I'll take yours.",
		sells = { o("log", 10, 12), o("stick", 10, 8), o("stone", 10, 14), o("leaves", 12, 6), o("berries", 6, 6), o("coconut", 3, 8), o("storage_chest", 1, 45, { chance = 0.25 }) },
		buys = { o("log", 20, 3), o("stone", 20, 4), o("leaves", 20, 2), o("stick", 15, 2), o("berries", 10, 2) },
		swaps = { swap("log", 15, "stone", 10), swap("stone", 15, "log", 10) },
	},
	{
		id = "fisher", name = "Fisher", rarity = "Common", weight = 20, level = 18,
		outfit = { shirt = rgb(70, 110, 140), pants = rgb(60, 70, 80), skin = rgb(200, 150, 110), hair = 376548738, face = 7074786 },
		cloth = rgb(70, 130, 170),
		line = "Fresh off the boat. The good catch comes in after dark.",
		sells = { o("cooked_fish", 2, 10), o("raw_fish", 3, 8), o("coconut", 3, 8), o("sticky_slime", 2, 14), o("aqua_mask", 1, 60, { chance = 0.35 }), o("abyss_pearl", 1, 460, { chance = 0.12, when = "night" }) },
		buys = { o("raw_fish", 4, 4), o("cooked_fish", 3, 5), o("coconut", 5, 3), o("sticky_slime", 5, 6) },
		swaps = { swap("raw_fish", 5, "cooked_fish", 4) },
	},
	{
		id = "farmer", name = "Farmer", rarity = "Common", weight = 18, level = 20,
		outfit = { shirt = rgb(110, 140, 70), pants = rgb(90, 70, 46), skin = rgb(220, 176, 136), hair = 62234425, face = 144075659 },
		cloth = rgb(130, 160, 80),
		line = "Seeds for your garden, and I'll buy what you grow.",
		sells = { o("carrot_seeds", 3, 10), o("potato_seeds", 3, 10), o("watermelon_seeds", 2, 18), o("banana", 4, 8), o("mango", 3, 10), o("baked_potato", 2, 10), o("watermelon_seeds", 5, 30, { chance = 0.3, when = "day" }) },
		buys = { o("carrot", 6, 4), o("potato", 6, 4), o("watermelon", 2, 6), o("banana", 6, 3), o("sunfruit", 4, 4) },
		swaps = { swap("carrot", 8, "potato_seeds", 3), swap("potato", 8, "carrot_seeds", 3) },
	},
	{
		id = "hunter", name = "Hunter", rarity = "Uncommon", weight = 14, level = 30,
		outfit = { shirt = rgb(96, 74, 50), pants = rgb(60, 70, 44), skin = rgb(180, 130, 96), hair = 20573078, face = 86487700 },
		cloth = rgb(120, 86, 54),
		line = "Hides, meat and arrows. Bring me a queen's fang and I'll make it worth it.",
		sells = { o("leather", 3, 16), o("cooked_meat", 4, 12), o("arrow", 20, 18), o("wood_bow", 1, 40), o("raw_meat", 4, 8), o("leather_bag", 1, 140, { chance = 0.2 }) },
		buys = { o("leather", 5, 8), o("raw_meat", 5, 4), o("queen_fang", 1, 120), o("cooked_meat", 4, 5) },
		swaps = { swap("leather", 4, "arrow", 20), swap("raw_meat", 5, "cooked_meat", 4) },
	},
	{
		id = "ore", name = "Ore Trader", rarity = "Uncommon", weight = 12, level = 40,
		outfit = { shirt = rgb(70, 76, 90), pants = rgb(50, 50, 60), skin = rgb(170, 124, 92), hair = 376548738, face = 7074786 },
		cloth = rgb(90, 100, 120),
		line = "Ore, bars, and the odd key fragment if you're lucky.",
		sells = { o("silver_ore", 3, 40), o("gold_ore", 2, 60), o("silver_bar", 2, 55), o("supply_crate", 1, 160), o("key_fragment", 1, 90, { chance = 0.4 }) },
		buys = { o("silver_ore", 5, 15), o("gold_ore", 5, 25), o("silver_bar", 3, 18), o("key_fragment", 1, 20), o("gold_bar", 2, 22) },
		swaps = { swap("silver_ore", 6, "gold_ore", 2), swap("gold_bar", 4, "sunstone", 1, { chance = 0.3 }) },
	},
	{
		id = "star", name = "Star Merchant", rarity = "Rare", weight = 5, level = 60,
		outfit = { shirt = rgb(60, 50, 120), pants = rgb(30, 26, 60), skin = rgb(150, 110, 84), hair = 20573078, face = 86487700 },
		cloth = rgb(90, 70, 170),
		line = "Stones from the sky. They shine brightest at night, and so do my prices.",
		sells = { o("sunstone", 2, 140), o("diamond", 1, 180), o("star_shard", 1, 260), o("rare_crate", 1, 650), o("gold_bar", 2, 110), o("star_shard", 2, 420, { chance = 0.5, when = "night" }) },
		buys = { o("diamond", 1, 40), o("sunstone", 3, 45), o("amethyst", 1, 60), o("gold_bar", 4, 45), o("star_shard", 1, 50) },
		swaps = { swap("diamond", 3, "star_shard", 1), swap("sunstone", 4, "diamond", 1) },
	},
	{
		id = "rich", name = "Rich Trader", rarity = "Legendary", weight = 2, level = 90,
		outfit = { shirt = rgb(230, 186, 70), pants = rgb(120, 80, 30), skin = rgb(110, 76, 56), hair = 62234425, face = 144075659 },
		cloth = rgb(240, 200, 80),
		line = "Only the finest. I pay well for what nobody else can find.",
		sells = { o("epic_crate", 1, 2200), o("abyss_pearl", 1, 500), o("ancient_rune", 1, 500), o("amethyst", 2, 360), o("star_shard", 2, 480), o("mythic_crate", 1, 7500, { chance = 0.08 }) },
		buys = { o("obsidian", 1, 110), o("moonstone", 1, 140), o("golem_heart", 1, 180), o("warden_core", 1, 180), o("queen_fang", 1, 160) },
		swaps = { swap("star_shard", 4, "epic_crate", 1, { chance = 0.3 }) },
	},
}

-- Traders who stay put. They aren't in the wandering rotation (weight 0).
local FIXED: { [string]: Kind } = {}
for _, k in ({
	{
		id = "supply", name = "Supply Trader", rarity = "Common", weight = 0, level = 20,
		outfit = { shirt = rgb(70, 110, 130), pants = rgb(96, 72, 50), skin = rgb(200, 156, 118) },
		line = "Welcome ashore. Food and building stock, and I'll cook your raw catch for you.",
		sells = { o("cooked_meat", 3, 6), o("log", 10, 8), o("stone", 10, 10), o("sticky_slime", 2, 12, { stock = 3 }), o("berries", 6, 5), o("leather_bag", 1, 120, { chance = 0.15 }), o("supply_crate", 1, 150, { chance = 0.1 }) },
		buys = { o("log", 20, 3), o("stone", 20, 4), o("leaves", 20, 2) },
		swaps = { swap("raw_meat", 4, "cooked_meat", 3), swap("raw_fish", 4, "cooked_fish", 3) },
	},
	{
		id = "dock", name = "Dock Trader", rarity = "Common", weight = 0, level = 35,
		outfit = { shirt = rgb(60, 100, 140), pants = rgb(80, 66, 50), skin = rgb(160, 112, 80) },
		line = "Boats, bait and diving gear. The deep-water stock comes in at night.",
		sells = { o("raw_fish", 4, 8), o("cooked_fish", 3, 12), o("coconut", 3, 8), o("log_raft", 1, 40, { stock = 1 }), o("aqua_mask", 1, 60, { chance = 0.3 }), o("sail_raft", 1, 180, { chance = 0.15 }), o("pearl_helm", 1, 420, { chance = 0.08, when = "night" }) },
		buys = { o("raw_fish", 5, 4), o("cooked_fish", 3, 5), o("sticky_slime", 5, 6), o("abyss_pearl", 1, 150, { chance = 0.25 }) },
		swaps = { swap("log", 12, "log_raft", 1), swap("coconut", 6, "raw_fish", 4) },
	},
	{
		id = "hill", name = "Hill Trader", rarity = "Common", weight = 0, level = 45,
		outfit = { shirt = rgb(150, 70, 52), pants = rgb(70, 60, 50), skin = rgb(222, 180, 140) },
		line = "Ore from the hills and hides from the hunt. Night brings out the good rocks.",
		sells = { o("silver_ore", 3, 40), o("stone", 20, 16), o("leather", 3, 16), o("arrow", 20, 18), o("gold_ore", 2, 60, { chance = 0.35 }), o("key_fragment", 1, 90, { chance = 0.15 }), o("diamond", 1, 200, { chance = 0.08, when = "night" }) },
		buys = { o("silver_ore", 5, 15), o("gold_ore", 5, 25), o("leather", 5, 8), o("raw_meat", 5, 4) },
		swaps = { swap("leather", 6, "leather_bag", 1, { stock = 1 }), swap("stone", 30, "silver_ore", 3) },
	},
	{
		id = "pearl", name = "Pearl Diver", rarity = "Rare", weight = 0, level = 60,
		outfit = { shirt = rgb(60, 120, 150), pants = rgb(50, 60, 80), skin = rgb(196, 150, 112) },
		line = "Not many find their way down here. Mind your air on the way back up.",
		sells = { o("aqua_mask", 1, 50, { stock = 2 }), o("cooked_fish", 3, 10), o("sticky_slime", 3, 14), o("abyss_pearl", 1, 420, { chance = 0.12, when = "night" }), o("pearl_helm", 1, 380, { chance = 0.1 }) },
		buys = { o("raw_fish", 5, 5), o("abyss_pearl", 1, 170), o("sunstone", 2, 32), o("diamond", 1, 45) },
		swaps = { swap("abyss_pearl", 2, "pearl_helm", 1, { stock = 1 }), swap("sunstone", 3, "abyss_pearl", 1, { chance = 0.3 }) },
	},
	{
		id = "hermit", name = "Drowned Hermit", rarity = "Rare", weight = 0, level = 85,
		outfit = { shirt = rgb(70, 96, 80), pants = rgb(56, 50, 44), skin = rgb(160, 176, 160) },
		line = "The tide sealed this place long ago. You cracked it. Show me what you carry.",
		sells = { o("key_fragment", 1, 80, { stock = 2 }), o("amethyst", 1, 220, { chance = 0.3 }) },
		buys = { o("ancient_rune", 1, 200), o("queen_fang", 1, 140) },
		swaps = { swap("sunstone", 4, "diamond", 1), swap("diamond", 3, "amethyst", 1), swap("amethyst", 3, "ancient_rune", 1, { stock = 1 }), swap("queen_fang", 1, "key_fragment", 2), swap("abyss_pearl", 1, "moonstone", 1, { chance = 0.4, when = "night" }) },
	},
	{
		id = "keeper", name = "Vault Keeper", rarity = "Legendary", weight = 0, level = 100,
		outfit = { shirt = rgb(40, 30, 60), pants = rgb(30, 26, 40), skin = rgb(120, 110, 150) },
		line = "Few have the steel for the Abyss Seal. What I keep is for those who do.",
		sells = { o("obsidian", 1, 160, { stock = 2 }), o("epic_crate", 1, 2000, { chance = 0.25 }) },
		buys = { o("golem_heart", 1, 200), o("warden_core", 1, 200), o("obsidian", 1, 120), o("moonstone", 1, 150) },
		swaps = { swap("obsidian", 2, "moonstone", 1), swap("warden_core", 1, "star_shard", 2), swap("golem_heart", 1, "star_shard", 2), swap("star_shard", 3, "epic_crate", 1, { chance = 0.2 }), swap("moonstone", 2, "mythic_crate", 1, { chance = 0.08, when = "night" }) },
	},
} :: { Kind }) do
	FIXED[k.id] = k
end

local RARITY_COLOUR = { Common = rgb(220, 220, 220), Uncommon = rgb(120, 220, 120), Rare = rgb(150, 130, 255), Legendary = rgb(255, 200, 60) }
Wanderers.RARITY_COLOUR = RARITY_COLOUR

local COUNT = 3
local OFFERS = 3
local REACH = 18
local STAY = { 600, 780 } -- seconds a trader stays put
local LINGER = 120 -- the most they'll wait past that while someone is at their stall

export type Stop = { cf: CFrame, place: string }
type Live = {
	model: Model,
	kind: Kind,
	fixed: boolean,
	sells: { Offer },
	buys: { Offer },
	swaps: { Offer },
	used: { [number]: { [string]: number } }, -- per player: deals taken this restock
	place: string,
	stop: Stop?,
	leaves: number,
}
local live: { [Model]: Live } = {}
local stops: { Stop } = {}
local build: ((Stop, Kind) -> Model?)? = nil
local rng = Random.new()
local started = false

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= 19 or t < 5
end

local function nextRestockAfter(now: number): number
	local period = Config.TraderRestockSeconds
	return (math.floor(now / period) + 1) * period
end
local restockAt = 0

local function pickKind(taken: { [string]: boolean }): Kind?
	local total = 0
	for _, k in KINDS do
		if not taken[k.id] then
			total += k.weight
		end
	end
	if total <= 0 then
		return nil
	end
	local r = rng:NextNumber() * total
	for _, k in KINDS do
		if not taken[k.id] then
			r -= k.weight
			if r <= 0 then
				return k
			end
		end
	end
	return nil
end

-- One restock's worth of a list: the common offers (all of them, or OFFERS at random
-- for a wanderer) plus each rare offer that rolls. Offers for the other half of the
-- day are left out.
local function roll(pool: { Offer }?, all: boolean): { Offer }
	local night = isNight()
	local base, rare = {}, {}
	for _, of in pool or {} do
		if not Items[of.item] or (of.give and not Items[of.give]) then
			continue
		end
		-- Held-back items (Release.lua) aren't bought, sold or swapped yet.
		if not Release.item(of.item) or (of.give and not Release.item(of.give)) then
			continue
		end
		if of.when and (of.when == "night") ~= night then
			continue
		end
		if of.chance then
			if rng:NextNumber() < of.chance then
				table.insert(rare, of)
			end
		else
			table.insert(base, of)
		end
	end
	local out = {}
	if all then
		out = base
	else
		for _ = 1, math.min(OFFERS, #base) do
			table.insert(out, table.remove(base, rng:NextInteger(1, #base)))
		end
	end
	for _, of in rare do
		table.insert(out, of)
	end
	return out
end

local function stockOf(of: Offer, side: string): number
	return of.stock or (if of.chance then STOCK.rare else STOCK[side])
end

-- "item:amount:price:stock:give:giveAmount:rare" joined with commas.
local function encode(list: { Offer }, side: string): string
	local parts = {}
	for _, of in list do
		table.insert(parts, table.concat({ of.item, of.amount, of.price, stockOf(of, side), of.give or "", of.giveAmount or 0, if of.chance then 1 else 0 }, ":"))
	end
	return table.concat(parts, ",")
end

local function minutesLeft(leaves: number): string
	local m = math.max(1, math.ceil((leaves - workspace:GetServerTimeNow()) / 60))
	return "about " .. m .. " more minute" .. (if m == 1 then "" else "s")
end

local function pinRarest()
	local rarest: Live? = nil
	for _, e in live do
		if not e.fixed and (not rarest or e.kind.weight < rarest.kind.weight) then
			rarest = e
		end
	end
	if rarest then
		workspace:SetAttribute("MerchantAt", rarest.model:GetPivot().Position)
		workspace:SetAttribute("MerchantName", rarest.kind.name)
	else
		workspace:SetAttribute("MerchantAt", nil)
		workspace:SetAttribute("MerchantName", nil)
	end
end

-- Rolls fresh stock, clears everyone's used deals, and calls out a rare find.
local function restock(e: Live, announce: boolean)
	e.sells = roll(e.kind.sells, e.fixed)
	e.buys = roll(e.kind.buys, e.fixed)
	e.swaps = roll(e.kind.swaps, e.fixed)
	e.used = {}
	local m = e.model
	for name in m:GetAttributes() do
		if string.sub(name, 1, 5) == "Used_" then
			m:SetAttribute(name, nil)
		end
	end
	m:SetAttribute("Sells", encode(e.sells, "buy"))
	m:SetAttribute("Buys", encode(e.buys, "sell"))
	m:SetAttribute("Swaps", encode(e.swaps, "swap"))
	if not announce then
		return
	end
	for _, list in { e.sells, e.swaps } do
		for _, of in list do
			if of.chance and of.chance <= BANNER_CHANCE then
				local text = "The " .. e.kind.name .. " at " .. e.place .. " has " .. Items[of.item].name .. " in stock until the next restock"
				Remotes.WorldEvent:FireAllClients(text, "trader_rare")
				return
			end
		end
	end
end

-- Sets up one new trader at a free stop, of a kind not already out.
local function arrive(stay: number)
	if not build or #stops == 0 then
		return
	end
	local taken: { [string]: boolean } = {}
	local usedStop: { [Stop]: boolean } = {}
	for _, e in live do
		taken[e.kind.id] = true
		if e.stop then
			usedStop[e.stop] = true
		end
	end
	local kind = pickKind(taken)
	if not kind then
		return
	end
	local free = {}
	for _, st in stops do
		if not usedStop[st] then
			table.insert(free, st)
		end
	end
	if #free == 0 then
		return
	end
	local stop = free[rng:NextInteger(1, #free)]
	local model = build(stop, kind)
	if not model then
		return
	end
	-- Always sent to every player, even far off (the map streams in round you): the big
	-- map pins every wandering trader from where it really stands.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local leaves = workspace:GetServerTimeNow() + stay
	local entry: Live = { model = model, kind = kind, fixed = false, sells = {}, buys = {}, swaps = {}, used = {}, place = stop.place, stop = stop, leaves = leaves }
	model:SetAttribute("TraderKind", kind.name)
	model:SetAttribute("Rarity", kind.rarity)
	model:SetAttribute("Line", kind.line)
	model:SetAttribute("Place", stop.place)
	model:SetAttribute("LeavesAt", leaves)
	model:SetAttribute("Until", minutesLeft(leaves))
	restock(entry, false)
	live[model] = entry
	pinRarest()
	local text = "A " .. kind.rarity .. " " .. kind.name .. " has set up on " .. stop.place .. " for " .. minutesLeft(leaves)
	Remotes.WorldEvent:FireAllClients(text, if kind.rarity == "Rare" or kind.rarity == "Legendary" then "trader_rare" else "trader")
end

local function someoneAt(model: Model): boolean
	local at = model:GetPivot().Position
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - at).Magnitude < REACH then
			return true
		end
	end
	return false
end

-- Once a second: the shared restock clock, then anyone past their time packs up
-- (unless someone is still at their stall, up to LINGER seconds more) and a new one
-- arrives somewhere else.
local function tick()
	local now = workspace:GetServerTimeNow()
	if now >= restockAt then
		restockAt = nextRestockAfter(now)
		workspace:SetAttribute("TraderRestockAt", restockAt)
		for model, e in live do
			if model.Parent then
				restock(e, true)
			end
		end
	end
	for model, e in live do
		if e.fixed then
			if not model.Parent then
				live[model] = nil
			end
			continue
		end
		if now >= e.leaves then
			if now < e.leaves + LINGER and model.Parent and someoneAt(model) then
				continue
			end
			live[model] = nil
			model:Destroy()
			pinRarest()
		elseif model.Parent then
			model:SetAttribute("Until", minutesLeft(e.leaves))
		end
	end
	local n = 0
	for _, e in live do
		if not e.fixed then
			n += 1
		end
	end
	if build and n < COUNT then
		arrive(rng:NextNumber(STAY[1], STAY[2]))
	end
end

local function startClock()
	if started then
		return
	end
	started = true
	restockAt = nextRestockAfter(workspace:GetServerTimeNow())
	workspace:SetAttribute("TraderRestockAt", restockAt)
	task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end)
end

-- A trader who stays put: model is their NPC, kindId one of FIXED, place where they
-- stand (for the rare-stock banner). Returns their name for the prompt.
function Wanderers.addFixed(model: Model, kindId: string, place: string): string
	local kind = FIXED[kindId]
	assert(kind, "no fixed trader kind " .. kindId)
	local entry: Live = { model = model, kind = kind, fixed = true, sells = {}, buys = {}, swaps = {}, used = {}, place = place, stop = nil, leaves = math.huge }
	model:SetAttribute("TraderKind", kind.name)
	model:SetAttribute("Rarity", kind.rarity)
	model:SetAttribute("Line", kind.line)
	model:SetAttribute("Place", place)
	model:SetAttribute("Stays", true)
	restock(entry, false)
	live[model] = entry
	startClock()
	return kind.name
end

function Wanderers.fixedKind(kindId: string): Kind?
	return FIXED[kindId]
end

-- where: the stops; builder(stop, kind) makes the trader's model (an NPC with a
-- "Trade" prompt that opens the "wanderer" panel) at the stop and returns it.
function Wanderers.start(where: { Stop }, builder: (Stop, Kind) -> Model?)
	stops = where
	build = builder
	local folder = workspace:FindFirstChild("Wanderers")
	if folder then
		folder:ClearAllChildren()
	end
	-- The first three leave at staggered times, so they never all go at once.
	for i = 1, COUNT do
		arrive(STAY[1] * i / COUNT + rng:NextNumber(0, 90))
	end
	startClock()
end

local function markUsed(player: Player, e: Live, key: string)
	local mine = e.used[player.UserId] or {}
	e.used[player.UserId] = mine
	mine[key] = (mine[key] or 0) + 1
	local parts = {}
	for k, n in mine do
		table.insert(parts, k .. ":" .. n)
	end
	e.model:SetAttribute("Used_" .. player.UserId, table.concat(parts, ","))
end

-- side "buy": you buy offer #index from them. "sell": you sell them offer #index.
-- "swap": you hand over what swap #index asks for and get its item. item: the item the
-- panel showed for that row (so a restock in between can't swap the deal under you).
function Wanderers.onTrade(player: Player, model: unknown, side: unknown, index: unknown, item: unknown)
	if typeof(model) ~= "Instance" or type(index) ~= "number" or (side ~= "buy" and side ~= "sell" and side ~= "swap") then
		return
	end
	local entry = live[model :: Model]
	if not entry then
		Remotes.Notify:FireClient(player, "They've packed up and moved on", "warn")
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (entry.model:GetPivot().Position - root.Position).Magnitude > REACH then
		Remotes.Notify:FireClient(player, "Get closer to trade", "warn")
		return
	end
	local i = math.floor(index)
	local list = if side == "buy" then entry.sells elseif side == "sell" then entry.buys else entry.swaps
	local offer = list[i]
	if not offer or (item ~= nil and item ~= offer.item) then
		Remotes.Notify:FireClient(player, "Their stock just changed, have another look", "warn")
		return
	end
	local key = string.sub(side :: string, 1, 2) .. i
	local used = (entry.used[player.UserId] or {})[key] or 0
	if used >= stockOf(offer, side :: string) then
		Remotes.Notify:FireClient(player, "Sold out until the next restock", "warn")
		return
	end
	local name = Items[offer.item].name
	if side == "buy" then
		if Inventory.space(player) < offer.amount then
			Remotes.Notify:FireClient(player, "Bag too full!", "warn")
			return
		end
		if not Progression.spendShells(player, offer.price) then
			Remotes.Notify:FireClient(player, "Not enough Shells", "warn")
			return
		end
		Inventory.add(player, offer.item, offer.amount)
		Remotes.Notify:FireClient(player, "Bought " .. offer.amount .. " " .. name, "good")
	elseif side == "sell" then
		if Inventory.count(player, offer.item) < offer.amount then
			Remotes.Notify:FireClient(player, "You need " .. offer.amount .. " " .. name, "warn")
			return
		end
		if Inventory.gearLocked(player, offer.item, offer.amount) then
			Remotes.Notify:FireClient(player, "You can't sell gear you're using in combat", "warn")
			return
		end
		if not Inventory.take(player, offer.item, offer.amount) then
			return
		end
		Progression.addShells(player, offer.price)
		Remotes.Notify:FireClient(player, "Sold " .. offer.amount .. " " .. name .. " for " .. offer.price .. " Shells", "good")
	else
		local give, giveAmount = offer.give :: string, offer.giveAmount :: number
		local giveName = Items[give].name
		if Inventory.count(player, give) < giveAmount then
			Remotes.Notify:FireClient(player, "You need " .. giveAmount .. " " .. giveName, "warn")
			return
		end
		if Inventory.gearLocked(player, give, giveAmount) then
			Remotes.Notify:FireClient(player, "You can't trade gear you're using in combat", "warn")
			return
		end
		if not Inventory.take(player, give, giveAmount) then
			return
		end
		if Inventory.space(player) < offer.amount then
			Inventory.add(player, give, giveAmount)
			Remotes.Notify:FireClient(player, "Bag too full!", "warn")
			return
		end
		Inventory.add(player, offer.item, offer.amount)
		Remotes.Notify:FireClient(player, "Traded " .. giveAmount .. " " .. giveName .. " for " .. offer.amount .. " " .. name, "good")
	end
	local ledger=require(script.Parent.Ledger)
	if side~="buy" and side~="sell" then ledger.transfer(player,offer.give,-offer.giveAmount,"Barter") end
	ledger.transfer(player,offer.item,if side=="sell" then -offer.amount else offer.amount,"Trader")
	markUsed(player, entry, key)
end

Wanderers.KINDS = KINDS
Wanderers.FIXED = FIXED
return Wanderers
