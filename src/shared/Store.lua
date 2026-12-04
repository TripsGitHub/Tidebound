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

-- World events for Robux: one purchase sets the event off for the whole server.
Store.EVENTS = {
	{ id = "event_meteors", name = "Meteor Shower", text = "Meteors fall on points of interest now, leaving Moonstone.", robux = 49, product = 0 },
	{ id = "event_eruption", name = "Eruption", text = "Ember Isle erupts now, throwing out Obsidian Spires.", robux = 49, product = 0 },
	{ id = "event_double_xp", name = "Double XP (15 min)", text = "Everyone on the server gets double XP for 15 minutes.", robux = 99, product = 0 },
}

function Store.find(id: string)
	for _, list in { Store.CRATES, Store.COSMETICS, Store.EVENTS } do
		for _, e in list do
			if e.id == id then
				return e
			end
		end
	end
	return nil
end

return Store
