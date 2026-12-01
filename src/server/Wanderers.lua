-- Wandering traders: travelling NPCs who set up at the islands' points of interest,
-- buy and sell a random handful of things for Shells from their own line of trade,
-- and move on after a good while (about 10 to 13 minutes each, one at a time, never
-- while someone is standing at their stall). Kinds, commonest first:
--   Pleb Trader     common     scraps: wood, sticks, rock, leaves, berries
--   Fisher          common     fish, coconuts, slime
--   Farmer          common     seeds, vegetables, fruit
--   Hunter          uncommon   leather, meat, bows and arrows
--   Ore Trader      uncommon   ores, bars, key fragments, supply crates
--   Star Merchant   rare       sunstone, diamonds, star shards, rare crates
--   Rich Trader     legendary  epic crates, abyss pearls, runes; pays well for the rarest
-- Each kind has its own look. Three are out at once, never two of the same kind.
-- Rare and legendary arrivals get a banner for everyone; the rarest one out is
-- pinned on the map (MerchantAt).
-- Special traders who never move (Blacksmith, Fish, Reaper, Curio Dealer) are in
-- Traders.lua and stand in secret rooms.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)
local Progression = require(script.Parent.Progression)

local Wanderers = {}

type Offer = { item: string, amount: number, price: number }
type Kind = {
	id: string,
	name: string,
	rarity: string,
	weight: number,
	level: number,
	outfit: { shirt: Color3, pants: Color3, skin: Color3, hair: number?, face: number? },
	cloth: Color3,
	sells: { Offer },
	buys: { Offer },
}

local rgb = Color3.fromRGB
local function o(item: string, amount: number, price: number): Offer
	return { item = item, amount = amount, price = price }
end

local KINDS: { Kind } = {
	{
		id = "pleb", name = "Pleb Trader", rarity = "Common", weight = 30, level = 8,
		outfit = { shirt = rgb(128, 110, 88), pants = rgb(84, 70, 56), skin = rgb(214, 170, 130), hair = 63690008, face = 144075659 },
		cloth = rgb(140, 120, 96),
		sells = { o("log", 10, 12), o("stick", 10, 8), o("stone", 10, 14), o("leaves", 12, 6), o("berries", 6, 6), o("coconut", 3, 8) },
		buys = { o("log", 20, 3), o("stone", 20, 4), o("leaves", 20, 2), o("stick", 15, 2), o("berries", 10, 2) },
	},
	{
		id = "fisher", name = "Fisher", rarity = "Common", weight = 20, level = 18,
		outfit = { shirt = rgb(70, 110, 140), pants = rgb(60, 70, 80), skin = rgb(200, 150, 110), hair = 376548738, face = 7074786 },
		cloth = rgb(70, 130, 170),
		sells = { o("cooked_fish", 2, 10), o("raw_fish", 3, 8), o("coconut", 3, 8), o("sticky_slime", 2, 14), o("aqua_mask", 1, 60) },
		buys = { o("raw_fish", 4, 4), o("cooked_fish", 3, 5), o("coconut", 5, 3), o("sticky_slime", 5, 6) },
	},
	{
		id = "farmer", name = "Farmer", rarity = "Common", weight = 18, level = 20,
		outfit = { shirt = rgb(110, 140, 70), pants = rgb(90, 70, 46), skin = rgb(220, 176, 136), hair = 62234425, face = 144075659 },
		cloth = rgb(130, 160, 80),
		sells = { o("carrot_seeds", 3, 10), o("potato_seeds", 3, 10), o("watermelon_seeds", 2, 18), o("banana", 4, 8), o("mango", 3, 10), o("baked_potato", 2, 10) },
		buys = { o("carrot", 6, 4), o("potato", 6, 4), o("watermelon", 2, 6), o("banana", 6, 3), o("sunfruit", 4, 4) },
	},
	{
		id = "hunter", name = "Hunter", rarity = "Uncommon", weight = 14, level = 30,
		outfit = { shirt = rgb(96, 74, 50), pants = rgb(60, 70, 44), skin = rgb(180, 130, 96), hair = 20573078, face = 86487700 },
		cloth = rgb(120, 86, 54),
		sells = { o("leather", 3, 16), o("cooked_meat", 4, 12), o("arrow", 20, 18), o("wood_bow", 1, 40), o("raw_meat", 4, 8) },
		buys = { o("leather", 5, 8), o("raw_meat", 5, 4), o("queen_fang", 1, 120), o("cooked_meat", 4, 5) },
	},
	{
		id = "ore", name = "Ore Trader", rarity = "Uncommon", weight = 12, level = 40,
		outfit = { shirt = rgb(70, 76, 90), pants = rgb(50, 50, 60), skin = rgb(170, 124, 92), hair = 376548738, face = 7074786 },
		cloth = rgb(90, 100, 120),
		sells = { o("silver_ore", 3, 40), o("gold_ore", 2, 60), o("silver_bar", 2, 55), o("supply_crate", 1, 160), o("key_fragment", 1, 90) },
		buys = { o("silver_ore", 5, 15), o("gold_ore", 5, 25), o("silver_bar", 3, 18), o("key_fragment", 1, 20), o("gold_bar", 2, 22) },
	},
	{
		id = "star", name = "Star Merchant", rarity = "Rare", weight = 5, level = 60,
		outfit = { shirt = rgb(60, 50, 120), pants = rgb(30, 26, 60), skin = rgb(150, 110, 84), hair = 20573078, face = 86487700 },
		cloth = rgb(90, 70, 170),
		sells = { o("sunstone", 2, 140), o("diamond", 1, 180), o("star_shard", 1, 260), o("rare_crate", 1, 650), o("gold_bar", 2, 110) },
		buys = { o("diamond", 1, 40), o("sunstone", 3, 45), o("amethyst", 1, 60), o("gold_bar", 4, 45), o("star_shard", 1, 50) },
	},
	{
		id = "rich", name = "Rich Trader", rarity = "Legendary", weight = 2, level = 90,
		outfit = { shirt = rgb(230, 186, 70), pants = rgb(120, 80, 30), skin = rgb(110, 76, 56), hair = 62234425, face = 144075659 },
		cloth = rgb(240, 200, 80),
		sells = { o("epic_crate", 1, 2200), o("abyss_pearl", 1, 500), o("ancient_rune", 1, 500), o("amethyst", 2, 360), o("star_shard", 2, 480) },
		buys = { o("obsidian", 1, 110), o("moonstone", 1, 140), o("golem_heart", 1, 180), o("warden_core", 1, 180), o("queen_fang", 1, 160) },
	},
}
local RARITY_COLOUR = { Common = rgb(220, 220, 220), Uncommon = rgb(120, 220, 120), Rare = rgb(150, 130, 255), Legendary = rgb(255, 200, 60) }
Wanderers.RARITY_COLOUR = RARITY_COLOUR

local COUNT = 3
local OFFERS = 3
local REACH = 18
local STAY = { 600, 780 } -- seconds a trader stays put
local LINGER = 120 -- the most they'll wait past that while someone is at their stall

export type Stop = { cf: CFrame, place: string }
type Live = { model: Model, kind: Kind, sells: { Offer }, buys: { Offer }, place: string, stop: Stop, leaves: number }
local live: { [Model]: Live } = {}
local stops: { Stop } = {}
local build: ((Stop, Kind) -> Model?)? = nil
local rng = Random.new()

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

local function pickOffers(pool: { Offer }): { Offer }
	local copy = table.clone(pool)
	local out = {}
	for _ = 1, math.min(OFFERS, #copy) do
		local i = rng:NextInteger(1, #copy)
		if Items[copy[i].item] then
			table.insert(out, copy[i])
		end
		table.remove(copy, i)
	end
	return out
end

local function encode(list: { Offer }): string
	local parts = {}
	for _, of in list do
		table.insert(parts, of.item .. ":" .. of.amount .. ":" .. of.price)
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
		if not rarest or e.kind.weight < rarest.kind.weight then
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

-- Sets up one new trader at a free stop, of a kind not already out.
local function arrive(stay: number)
	if not build or #stops == 0 then
		return
	end
	local taken: { [string]: boolean } = {}
	local usedStop: { [Stop]: boolean } = {}
	for _, e in live do
		taken[e.kind.id] = true
		usedStop[e.stop] = true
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
	local leaves = workspace:GetServerTimeNow() + stay
	local entry: Live = { model = model, kind = kind, sells = pickOffers(kind.sells), buys = pickOffers(kind.buys), place = stop.place, stop = stop, leaves = leaves }
	model:SetAttribute("TraderKind", kind.name)
	model:SetAttribute("Rarity", kind.rarity)
	model:SetAttribute("Sells", encode(entry.sells))
	model:SetAttribute("Buys", encode(entry.buys))
	model:SetAttribute("Place", stop.place)
	model:SetAttribute("LeavesAt", leaves)
	model:SetAttribute("Until", minutesLeft(leaves))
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

-- Once a second: anyone past their time packs up (unless someone is still at their
-- stall, up to LINGER seconds more) and a new one arrives somewhere else.
local function tick()
	local now = workspace:GetServerTimeNow()
	for model, e in live do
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
	for _ in live do
		n += 1
	end
	if n < COUNT then
		arrive(rng:NextNumber(STAY[1], STAY[2]))
	end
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
	task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end)
end

-- side "buy": you buy offer #index from them. side "sell": you sell them offer #index.
function Wanderers.onTrade(player: Player, model: unknown, side: unknown, index: unknown)
	if typeof(model) ~= "Instance" or type(index) ~= "number" or (side ~= "buy" and side ~= "sell") then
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
	local list = if side == "buy" then entry.sells else entry.buys
	local offer = list[math.floor(index)]
	if not offer then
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
	else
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
	end
end

Wanderers.KINDS = KINDS
return Wanderers
