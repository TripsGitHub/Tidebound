-- The Shop (menu button, key B): crates for Shells, and world events
-- for Robux. Robux items need a developer product made on the Creator Dashboard:
-- put its id in `product` below (0 = not set up yet, the button says "Soon").
local Store = {}

-- Crates for Shells (opened from the bag like any crate).
Store.CRATES = {
	{ id = "buy_supply", item = "supply_crate", price = 150 },
	{ id = "buy_rare", item = "rare_crate", price = 700 },
	{ id = "buy_epic", item = "epic_crate", price = 2400 },
	{ id = "buy_mythic", item = "mythic_crate", price = 7500 },
}

-- Cosmetics: none yet (designed later). Kept so the Shop code and saves still work.
Store.COSMETICS = {}

-- Permanent perks: Shell purchases unlock the same benefit in this game's save.
-- pass/product = 0 keeps Robux checkout disabled until the real asset exists.
Store.PASSES = {
	{ id = "starter_pack", name = "Lucky Starter Pack", text = "2,500 Shells + a guaranteed Lucky Crate: 10 Golden Slime and a full permanent Lucky Silver set. Once per player.", icon = "starter_crate", price = 25000, robux = 199, pass = 2108922997, tag = "START STRONG" },
	{ id = "double_shells", name = "2x Shells", text = "Double earned Shells from quests, rewards, levels and trading. Purchase grants stay fixed.", icon = "icon_shells", price = 60000, robux = 299, pass = 2110645836, tag = "PERMANENT" },
	{ id = "double_xp", name = "2x XP", text = "Double all earned XP. Stacks with server Double XP for 4x XP.", icon = "star_shard", price = 45000, robux = 299, pass = 2111175748, tag = "LEVEL FASTER" },
	{ id = "double_bag", name = "2x Bag Space", text = "Double your carrying capacity, including every bag you equip.", icon = "silver_bag", price = 40000, robux = 299, pass = 2110979798, tag = "CARRY MORE" },
	{ id = "island_selector", name = "Island Selector", text = "Travel to any of 13 islands or your homes from the map, every 5 minutes (G). Pick any island when you respawn, including Frost, Ember and the Ruins.", icon = "icon_tribe", price = 35000, robux = 599, pass = 2109468693, tag = "CHOOSE YOUR SHORE" },
}
Store.LuckyCooldown = 30
Store.StarterShells = 2500

for i, e in Store.CRATES do
	e.product = 0
	e.robux = ({ 9, 39, 99, 249 })[i]
	e.icon = e.item
	e.name = ({ "Supply Crate", "Rare Crate", "Epic Crate", "Mythic Crate" })[i]
end

-- World events for Robux: one purchase sets the event off for the whole server.
Store.EVENTS = {
	{ id = "event_meteors", name = "Meteor Shower", text = "Rain Moonstone meteors across the server. Every purchase adds another shower!", icon = "moonstone", price = 6000, robux = 299, product = 3739977625, tag = "SERVER CHAOS" },
	{ id = "event_eruption", name = "Eruption", text = "Make Ember Isle erupt with Obsidian Spires. Eruptions can overlap!", icon = "obsidian", price = 6000, robux = 199, product = 3739977512, tag = "SERVER CHAOS" },
	{ id = "event_double_xp", name = "Server 2x XP", text = "Add 15 minutes of double XP for everyone. Stacks in duration; personal 2x XP becomes 4x.", icon = "star_shard", price = 12000, robux = 99, product = 3739977750, tag = "15 MORE MINUTES" },
}

function Store.find(id: string)
	for _, list in { Store.CRATES, Store.PASSES, Store.COSMETICS, Store.EVENTS } do
		for _, e in list do
			if e.id == id then
				return e
			end
		end
	end
	return nil
end

return Store
