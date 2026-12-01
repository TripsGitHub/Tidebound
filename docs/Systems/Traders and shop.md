# Traders and shop

Files: `src/server/Traders.lua` (special traders), `src/server/Wanderers.lua` (wandering traders), `src/shared/Shop.lua` + `src/server/Shop.lua` (supply trader), `src/shared/Store.lua` + `src/server/Store.lua` (the Shop menu, key B), `src/client/CrateOpen.lua`.

## Special traders (never move; stand in secret rooms; you bring every material)
- The Reaper: Soul Sword (54 dmg, real level 48), Soul Sword II (68), Soul Reaver (82), Reaper's Scythe (90). All soul-fed. Upgrades cost the previous sword plus Souls (4, 10, 20) and late ore.
- The Blacksmith: Ember Cleaver (72 dmg, obsidian and sunstone), Fang Blade (110 dmg, Queen Fang), Warden Pack (bag 1000, Warden Core), Golem Harvester (40 dmg, Golem Heart), Titan Harvester (34 dmg, diamond, obsidian, moonstone).
- The Fish: Aqua (tidecaller) gear, the mythic tier (sword 130 dmg, set 91%, made for beasts not PvP).
- The Curio Dealer: crates (rare, epic, mythic) and crate-only materials (Star Shard, Abyss Pearl, Ancient Rune).

## Wandering traders (Wanderers.lua)
- Buy and sell a random handful for Shells; set up at points of interest; move on after about 10 to 13 minutes, never while someone stands at the stall. Three out at once, never two of a kind.
- Kinds: Pleb Trader (common: wood, sticks, rock, leaves, berries), Fisher (common: fish, coconuts, slime), Farmer (common: seeds, vegetables, fruit), Hunter (uncommon: leather, meat, bows, arrows), Ore Trader (uncommon: ores, bars, key fragments, supply crates), Star Merchant (rare: sunstone, diamonds, star shards, rare crates), Rich Trader (legendary: epic crates, abyss pearls, runes). Rare and legendary arrivals get a banner for everyone and the rarest is pinned on the map.

## Supply trader (Shop.lua)
- Cooked meat x3 for 6 Shells, logs x10 for 8, stone x10 for 10, sticky slime x2 for 12.

## Shop menu (B)
- Crates for Shells: supply 150, rare 700, epic 2400, mythic 7500. Crates open on the crate screen (CrateOpen.lua).
- Cosmetics: none (removed for now; Store.COSMETICS is empty but the save fields stay).
- Robux world events: see [[World events]].

Related: [[Items and tiers]], [[Animals and bosses]]
