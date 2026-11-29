-- Wandering traders: travelling NPCs who set up at the islands' points of interest,
-- buy and sell a random handful of things for Shells, and move on as the day turns
-- (dawn, day, dusk, night). Some kinds are rarer than others and carry better goods:
--   Peddler        common     everyday supplies, buys your spare wood and rock
--   Tinker         uncommon   ores, bars, key fragments
--   Star Merchant  rare       sunstone, diamonds, star shards, rare crates
--   Golden Trader  legendary  epic crates, abyss pearls, runes; pays well for the rarest
-- Each kind has its own look. Three are out at once. Rare and legendary arrivals get a
-- banner for everyone; the rarest one out is pinned on the map (MerchantAt).
-- Special traders who never move (Blacksmith, Fish, Reaper, Curio Dealer) are in
-- Traders.lua and stand in secret rooms.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
		id = "peddler", name = "Peddler", rarity = "Common", weight = 60, level = 15,
		outfit = { shirt = rgb(150, 110, 70), pants = rgb(80, 60, 44), skin = rgb(214, 170, 130), hair = 63690008, face = 144075659 },
		cloth = rgb(170, 130, 80),
		sells = { o("cooked_meat", 3, 6), o("log", 10, 8), o("stone", 10, 10), o("sticky_slime", 2, 12), o("berries", 6, 4), o("leather", 2, 10), o("stick", 10, 6), o("cooked_fish", 2, 8), o("coconut", 3, 5) },
		buys = { o("log", 20, 6), o("stone", 20, 7), o("leaves", 20, 4), o("raw_meat", 5, 5), o("berries", 10, 4), o("sticky_slime", 5, 8), o("leather", 3, 8), o("raw_fish", 4, 5) },
	},
	{
		id = "tinker", name = "Tinker", rarity = "Uncommon", weight = 28, level = 30,
		outfit = { shirt = rgb(70, 96, 120), pants = rgb(50, 50, 60), skin = rgb(180, 130, 96), hair = 376548738, face = 7074786 },
		cloth = rgb(80, 120, 150),
		sells = { o("silver_ore", 3, 30), o("gold_ore", 2, 45), o("silver_bar", 2, 40), o("supply_crate", 1, 30), o("leather", 5, 22), o("key_fragment", 1, 60), o("sticky_slime", 6, 30) },
		buys = { o("silver_ore", 5, 30), o("gold_ore", 5, 50), o("silver_bar", 3, 35), o("key_fragment", 1, 40), o("leather", 5, 15), o("gold_bar", 2, 45) },
	},
	{
		id = "star", name = "Star Merchant", rarity = "Rare", weight = 10, level = 50,
		outfit = { shirt = rgb(60, 50, 120), pants = rgb(30, 26, 60), skin = rgb(150, 110, 84), hair = 20573078, face = 86487700 },
		cloth = rgb(90, 70, 170),
		sells = { o("sunstone", 2, 90), o("diamond", 1, 120), o("star_shard", 1, 150), o("rare_crate", 1, 80), o("gold_bar", 2, 70), o("key_fragment", 2, 110) },
		buys = { o("diamond", 1, 70), o("sunstone", 3, 80), o("amethyst", 1, 110), o("gold_bar", 4, 90), o("star_shard", 1, 90) },
	},
	{
		id = "golden", name = "Golden Trader", rarity = "Legendary", weight = 3, level = 80,
		outfit = { shirt = rgb(230, 186, 70), pants = rgb(120, 80, 30), skin = rgb(110, 76, 56), hair = 62234425, face = 144075659 },
		cloth = rgb(240, 200, 80),
		sells = { o("epic_crate", 1, 240), o("abyss_pearl", 1, 300), o("ancient_rune", 1, 300), o("amethyst", 2, 220), o("star_shard", 2, 260) },
		buys = { o("obsidian", 1, 200), o("moonstone", 1, 250), o("golem_heart", 1, 300), o("warden_core", 1, 300), o("queen_fang", 1, 280) },
	},
}
local RARITY_COLOUR = { Common = rgb(220, 220, 220), Uncommon = rgb(120, 220, 120), Rare = rgb(150, 130, 255), Legendary = rgb(255, 200, 60) }
Wanderers.RARITY_COLOUR = RARITY_COLOUR

local PHASES = { { name = "dawn", from = 5 }, { name = "day", from = 11 }, { name = "dusk", from = 17 }, { name = "night", from = 22 } }
local COUNT = 3
local OFFERS = 3
local REACH = 18

export type Stop = { cf: CFrame, place: string }
type Live = { model: Model, kind: Kind, sells: { Offer }, buys: { Offer }, place: string }
local live: { [Model]: Live } = {}
local stops: { Stop } = {}
local build: ((Stop, Kind) -> Model?)? = nil
local rng = Random.new()

local function phaseAt(clock: number): number
	for i = #PHASES, 1, -1 do
		if clock >= PHASES[i].from then
			return i
		end
	end
	return #PHASES
end

-- A weighted pick among the kinds not already out, so the same trader never
-- stands in two places at once.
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

local function relocate(phase: number)
	for model in live do
		model:Destroy()
	end
	table.clear(live)
	-- Anything left over in the folder from an earlier round goes too.
	local folder = workspace:FindFirstChild("Wanderers")
	if folder then
		folder:ClearAllChildren()
	end
	if not build or #stops == 0 then
		return
	end
	local order = table.clone(stops)
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local untilPhase = PHASES[phase % #PHASES + 1].name
	local rarest: Live? = nil
	local taken: { [string]: boolean } = {}
	for i = 1, math.min(COUNT, #order) do
		local kind = pickKind(taken)
		if not kind then
			break
		end
		taken[kind.id] = true
		local stop = order[i]
		local model = build(stop, kind)
		if model then
			local entry: Live = { model = model, kind = kind, sells = pickOffers(kind.sells), buys = pickOffers(kind.buys), place = stop.place }
			model:SetAttribute("TraderKind", kind.name)
			model:SetAttribute("Rarity", kind.rarity)
			model:SetAttribute("Sells", encode(entry.sells))
			model:SetAttribute("Buys", encode(entry.buys))
			model:SetAttribute("Place", stop.place)
			model:SetAttribute("Until", untilPhase)
			live[model] = entry
			if not rarest or kind.weight < rarest.kind.weight then
				rarest = entry
			end
			local text = "A " .. kind.rarity .. " " .. kind.name .. " has set up on " .. stop.place .. " until " .. untilPhase
			Remotes.WorldEvent:FireAllClients(text, if kind.rarity == "Rare" or kind.rarity == "Legendary" then "trader_rare" else "trader")
		end
	end
	if rarest then
		workspace:SetAttribute("MerchantAt", rarest.model:GetPivot().Position)
		workspace:SetAttribute("MerchantName", rarest.kind.name)
	end
end

-- where: the stops; builder(stop, kind) makes the trader's model (an NPC with a
-- "Trade" prompt that opens the "wanderer" panel) at the stop and returns it.
function Wanderers.start(where: { Stop }, builder: (Stop, Kind) -> Model?)
	stops = where
	build = builder
	local current = phaseAt(Lighting.ClockTime)
	relocate(current)
	task.spawn(function()
		while true do
			task.wait(2)
			local p = phaseAt(Lighting.ClockTime)
			if p ~= current then
				current = p
				relocate(p)
			end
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
