# Traders and shop

Files: `src/server/Traders.lua` (special traders), `src/server/Wanderers.lua` (every Shell and swap trader, and restocks), `src/client/UI.lua` (rebuildWanderer, the trader panel), `src/shared/Shop.lua` + `src/server/Shop.lua` (old supply list, unused by NPCs), `src/shared/Store.lua` + `src/server/Store.lua` (the Shop menu, key B), `src/client/CrateOpen.lua`.

## Held back (Release.lua)
- `src/shared/Release.lua` holds back what isn't out yet. `Release.LOCKED`: aqua, blacksmith, reaper, deep (all true as of 2026-12-01). Set one to false to release it.
- aqua: Aqua (tidecaller_*) gear plus Star Shard, Abyss Pearl and Ancient Rune. They never come out of crates (Survival.openCrate skips them), never show in any trader's stock (Wanderers roll skips offers that give or take them), and the Curio Dealer no longer lists the three materials.
- blacksmith and reaper: every recipe whose trader is blacksmith or reaper is locked (Traders.canCraft says "Not yet").
- deep: the Drowned Hermit and Vault Keeper don't trade.
- All NPCs use Talk and the RPG dialogue panel (`src/server/NpcDialogue.lua`, `src/client/NpcDialogue.lua`): the NPC shown chest-up above a see-through dialogue box that their lower half fades into (copied from the actual avatar, without its Humanoid), rising entrance, typewriter text with per-NPC voice blips and punctuation pauses (click to skip), role-specific greeting, menu choice, more information and Goodbye. Conversations close on death, walking over 22 studs away, NPC departure or opening another panel.
- Locked traders (Fish, Blacksmith, Reaper, Drowned Hermit, Vault Keeper) show `Release.CRYPTIC` in that panel with no trade choice. No overhead speech bubble. Release locks still apply.
- Fixed and wandering traders offer Let's trade, opening their existing buy/sell/swap panels; special traders open their material trade panels. All transactions retain their server-side range/material/stock checks. Spawn Quest Master offers Show quests.

## Special traders (never move; stand in secret rooms; you bring every material)
Held back for now (see above): only the Curio Dealer trades, and only crates. Costs as of 2026-12-01, for when they open:
- The Reaper: Soul Sword (diamond 6, sunstone 4, soul 2), Soul Sword II (Soul Sword, soul 6, amethyst 6), Soul Reaver (Soul Sword II, soul 14, obsidian 6, Queen's Fang), Reaper's Scythe (Soul Reaver, soul 25, moonstone 6, Warden Core). All soul-fed.
- The Blacksmith: Ember Cleaver (obsidian 10, sunstone 8, gold bar 4), Fang Blade (Queen's Fang, diamond 6, gold bar 3, leather 4), Warden Pack (Warden Core, amethyst 4, leather 12), Golem Harvester (Golem Heart, obsidian 8, sunsteel bar 4), Titan Harvester (diamond 8, obsidian 6, moonstone 4, sunsteel bar 4).
- The Fish: Aqua (tidecaller) gear, the mythic tier. Moonstone plus star shards, abyss pearls and ancient runes; the sword also takes a Warden Core, the harvester a Queen's Fang, the chest a Golem Heart.
- The Curio Dealer: crates (rare, epic, mythic). The crate-only materials it used to make (Star Shard: moonstone 4, sunstone 6, diamond 2; Abyss Pearl: moonstone 6, amethyst 3, obsidian 4; Ancient Rune: obsidian 8, key fragment 3) are held back.

## Relic looks (Blender set 5, RelicFx.lua)
- Every held-back item has a Blender mesh (`assets/models/relics.obj`, see the models README): soul swords with a glowing edge and wings that grow per upgrade, a crescent scythe, a cleaver with a molten crack, a curved fang blade, a basalt pick with lava veins, a diamond-headed hammer, a crystal-topped Warden Pack, a star crystal cluster, a black pearl in a shell, a rune tablet, and an Aqua armour style (scale chest, fin-crested helmet, gold trim) with a trident harvester.
- In hand and on the ground (RelicFx.lua): a soft light and particles in the relic's colour (soul wisps, embers, motes, sparkles, bubbles for Aqua); weapons and harvesters leave a glowing trail on each swing and add a high whoosh (Sounds `RelicSwing`).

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
- Purchase visual polish (2026-12-05): centered responsive reward cards, larger title/benefit text, 112px icon with a 3D fallback until the image loads, theme-colored accent/status strip, centered pop-in and fade-out, Continue button and 4.5-second reading time. Existing tan UIKit frame and reward sound remain. This supersedes the earlier 3.5-second card layout.
- Purchase feedback (2026-12-05): `src/client/PurchaseFeedback.lua` listens to server-confirmed StoreResult grants for every shop pass, crate and world event. Queued tan reward cards pop in with the item icon, a short gold burst, reward sound, exact benefit and Unlocked/Delivered/Event Active status; dismiss manually or after 3.5 seconds. Studio confirmations are marked as tests. Shop header lists active perks; pass cards show Active or Claimed.
- 2026-12-05: Fixed stuck loading by connecting Store.init/ready/removePlayer to the player lifecycle. Save now restores/exports commerce state. Studio uses free `Test purchase` buttons for passes and world events, the real grant functions, and fresh session-only player data; no live save reads/writes or Marketplace charges. Stop/start Play to reset purchases. Published servers retain ownership, receipt and writable-save checks; failed saves show `Save unavailable` rather than permanent loading.
- Updated 2026-12-05: `src/client/StoreView.lua` uses shared UIKit tan panels, card colors, Merriweather text, standard corners and the common close button. Compact Shell balance header hides in short windows to leave room for products. Categories, expandable crate odds and themed uploaded icons remain; icon IDs are in `src/shared/ShopIcons.lua`, source PNGs in `assets/shop-icons/`.
- Gamepass catalog (Robux): Lucky Starter Pack 199 (2,500 Shells and guaranteed Lucky Crate, once per player); 2x Shells 299; 2x XP 299; 2x Bag Space 299; Island Selector 599. Personal XP stacks with server XP for 4x. Configured pass IDs: Starter Pack 2108922997; 2x Shells 2110645836; 2x Bag Space 2110979798; Island Selector 2109468693. Personal 2x XP 2111175748. All five pass IDs are configured. Starter Pack price confirmed at 199 Robux by Miles; purchase flow still needs a live test.
- Crates for Shells: supply 150, rare 700, epic 2400, mythic 7500. Crates open on the crate screen (CrateOpen.lua).
- Cosmetics: none (removed for now; Store.COSMETICS is empty but the save fields stay).
- Robux world events: see [[World events]].

Related: [[Items and tiers]], [[Animals and bosses]]

## Make button (2026-12-03)
A trader's recipe rows (`UI.lua` `recipeRow`) call `callbacks.onCraft`, which `Main.client.lua` now passes to `UI.init` (fires `Remotes.Craft`; the server checks `Traders.canCraft`). It was missing, so the button threw "Client.UI:1283: attempt to call a nil value" on every press.
