# Traders and shop

Files: `src/server/Traders.lua` (special traders), `src/server/Wanderers.lua` (every Shell and swap trader, and restocks), `src/client/UI.lua` (rebuildWanderer, the trader panel), `src/shared/Shop.lua` + `src/server/Shop.lua` (old supply list, unused by NPCs), `src/shared/Store.lua` + `src/server/Store.lua` (the Shop menu, key B), `src/client/CrateOpen.lua`.

## Held back (Release.lua)
- `src/shared/Release.lua` holds back what isn't out yet. `Release.LOCKED`: aqua, blacksmith, reaper, deep (all true as of 2026-12-01). Set one to false to release it.
- aqua: Aqua (tidecaller_*) gear plus Star Shard, Abyss Pearl and Ancient Rune. They never come out of crates (Survival.openCrate skips them), never show in any trader's stock (Wanderers roll skips offers that give or take them), and the Curio Dealer no longer lists the three materials.
- blacksmith and reaper: every recipe whose trader is blacksmith or reaper is locked (Traders.canCraft says "Not yet").
- deep: the Drowned Hermit and Vault Keeper don't trade.
- Locked traders (Fish, Blacksmith, Reaper, Drowned Hermit, Vault Keeper) get a Talk prompt instead of Trade. Talking shows their cryptic line (`Release.CRYPTIC`) in your notices and in a speech bubble over their head for about 5 seconds (WorldBuilder `crypticTalk`).

## Special traders (never move; stand in secret rooms; you bring every material)
- The Reaper: Soul Sword (54 dmg, real level 48), Soul Sword II (68), Soul Reaver (82), Reaper's Scythe (90). All soul-fed. Upgrades cost the previous sword plus Souls (4, 10, 20) and late ore.
- The Blacksmith: Ember Cleaver (72 dmg, obsidian and sunstone), Fang Blade (110 dmg, Queen Fang), Warden Pack (bag 1000, Warden Core), Golem Harvester (40 dmg, Golem Heart), Titan Harvester (34 dmg, diamond, obsidian, moonstone).
- The Fish: Aqua (tidecaller) gear, the mythic tier (sword 130 dmg, set 91%, made for beasts not PvP).
- The Curio Dealer: crates (rare, epic, mythic) and crate-only materials (Star Shard, Abyss Pearl, Ancient Rune).

## Stock and restocks (Wanderers.lua, all Shell and swap traders)
- One shared clock: every trader restocks at once every `Config.TraderRestockSeconds` (180s, four times a 12 minute day, so one always lands at night). The panel shows "Restocks in m:ss". Workspace attribute `TraderRestockAt`.
- Three kinds of deal: they sell for Shells ("For sale"), they buy for Shells ("Buying"), and swaps (item for item, no Shells).
- Limited stock per player per restock: 5 buys, 4 sells, 2 swaps, 1 for a rare offer, unless the offer sets `stock`. Then "Sold out" until the next restock. Tracked on the trader model as `Used_<UserId>` ("bu1:2,sw3:1").
- Rare offers (`chance`) roll on only some restocks and are marked "(rare)" in gold. One with chance 0.2 or lower gets a banner for everyone when it rolls.
- Time offers (`when = "night"` or `"day"`) only roll at a restock in that half of the day (night is 19:00 to 05:00).
- Model attributes: `Sells`, `Buys`, `Swaps` ("item:amount:price:stock:give:giveAmount:rare"), `TraderKind`, `Rarity`, `Line` (greeting), `Stays` (fixed traders), `Until` (wanderers). Trades go through `Remotes.WandererTrade(model, "buy"|"sell"|"swap", index, item)`; the item guards against a restock in between.

## Wandering traders (Wanderers.lua, KINDS)
- Show 3 random common offers per list plus whatever rare stock rolls; set up at points of interest; move on after about 10 to 13 minutes, never while someone stands at the stall. Three out at once, never two of a kind.
- Kinds (weight, level): Pleb Trader (common 30, Lv 8: wood, sticks, rock, leaves, berries; rare storage chest; swaps logs and rock), Fisher (common 20, Lv 18: fish, coconuts, slime; rare diving mask; night abyss pearl), Farmer (common 18, Lv 20: seeds, vegetables, fruit; day bulk melon seeds; swaps crops for seeds), Hunter (uncommon 14, Lv 30: leather, meat, bows, arrows; rare leather bag; swaps leather for arrows), Ore Trader (uncommon 12, Lv 40: ores, bars, supply crates; rare key fragment; swaps silver ore for gold ore), Star Merchant (rare 5, Lv 60: sunstone, diamonds, star shards, rare crates; night star shards; swaps gems up), Rich Trader (legendary 2, Lv 90: epic crates, abyss pearls, runes; rare mythic crate 7500; pays well for boss drops). Rare and legendary arrivals get a banner and the rarest is pinned on the map.

## Traders who stay put (Wanderers.lua, FIXED; placed by WorldBuilder `merchant()`)
- Supply Trader (spawn stall, Lv 20): cooked meat, logs, rock, slime, berries; rare leather bag and supply crate; buys logs, rock, leaves; swaps raw meat and raw fish for cooked.
- Dock Trader (dock outpost, Lv 35): fish, coconuts, log raft; rare diving mask and sail raft; night Pearl Diving Helm; buys fish, slime, rare abyss pearl; swaps logs for a raft.
- Hill Trader (hill outpost, Lv 45): silver ore, rock, leather, arrows; rare gold ore and key fragment; night diamond; buys ore, leather, meat; swaps leather for a leather bag.
- Pearl Diver (Pearl Grotto, Lv 60): diving masks, fish, slime; rare Pearl Diving Helm; night abyss pearl; buys pearls, sunstone, diamonds; swaps 2 abyss pearls for a Pearl Diving Helm.
- Drowned Hermit (Drowned Hollow, Lv 85; held back, see above): mostly swaps up the gem ladder (4 sunstone for a diamond, 3 diamonds for an amethyst, 3 amethyst for an ancient rune, a queen fang for 2 key fragments; night abyss pearl for a moonstone).
- Vault Keeper (Abyssal Vault, Lv 100; held back, see above): obsidian, rare epic crate; buys boss drops; swaps obsidian for moonstone, boss hearts and cores for star shards, rare star shards for an epic crate, night moonstone for a mythic crate.
- `merchant()` is skipped while baking in Studio (it checks RunService:IsRunning).

## Shop menu (B)
- Crates for Shells: supply 150, rare 700, epic 2400, mythic 7500. Crates open on the crate screen (CrateOpen.lua).
- Cosmetics: none (removed for now; Store.COSMETICS is empty but the save fields stay).
- Robux world events: see [[World events]].

Related: [[Items and tiers]], [[Animals and bosses]]
