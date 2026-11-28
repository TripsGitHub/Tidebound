-- The Shop (menu button, key B): crates and cosmetics for Shells, and world events
-- for Robux. Robux items need a developer product made on the Creator Dashboard:
-- put its id in `product` below (0 = not set up yet, the button says "Soon").
local Store = {}

-- Crates for Shells (opened from the bag like any crate).
Store.CRATES = {
	{ id = "buy_supply", item = "supply_crate", price = 25 },
	{ id = "buy_rare", item = "rare_crate", price = 90 },
	{ id = "buy_epic", item = "epic_crate", price = 260 },
	{ id = "buy_mythic", item = "mythic_crate", price = 720 },
}

-- Cosmetics for Shells: bought once, kept for good, worn from this screen.
--   trail: the colour of the streak your swing leaves.
--   nameplate: the look of the plank over your head (Nameplates.lua STYLES).
Store.COSMETICS = {
	{ id = "trail_ember", kind = "trail", name = "Ember Trail", color = Color3.fromRGB(255, 130, 50), price = 120 },
	{ id = "trail_frost", kind = "trail", name = "Frost Trail", color = Color3.fromRGB(150, 225, 255), price = 120 },
	{ id = "trail_void", kind = "trail", name = "Void Trail", color = Color3.fromRGB(170, 90, 255), price = 200 },
	{ id = "trail_gold", kind = "trail", name = "Golden Trail", color = Color3.fromRGB(255, 210, 70), price = 300 },
	{ id = "trail_soul", kind = "trail", name = "Soul Trail", color = Color3.fromRGB(120, 255, 230), price = 450 },
	{ id = "plate_driftwood", kind = "nameplate", name = "Driftwood Nameplate", style = "driftwood", price = 150 },
	{ id = "plate_frost", kind = "nameplate", name = "Frost Nameplate", style = "frost", price = 250 },
	{ id = "plate_ember", kind = "nameplate", name = "Ember Nameplate", style = "ember", price = 350 },
}

-- World events for Robux: one purchase sets the event off for the whole server.
Store.EVENTS = {
	{ id = "event_meteors", name = "Meteor Shower", text = "Meteors fall on the outer islands now, leaving Moonstone.", robux = 49, product = 0 },
	{ id = "event_eruption", name = "Eruption", text = "Ember Isle erupts now, pushing up Obsidian Spires.", robux = 49, product = 0 },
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
