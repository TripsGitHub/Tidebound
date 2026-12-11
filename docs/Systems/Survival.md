# Survival

- Waking up after dying is picked on the map (Travel.lua + client PlacePicker.lua, places in shared Places.lua). Every bed you own is a home. The map shows when there is a choice: two or more homes, or the Island Selector pass (adds all 13 islands in Places.ISLANDS). "Usual spawn" skips it. The server waits up to Places.DeathChoiceSeconds after the respawn delay. An island pick overrides bed and tribe spawn for that respawn; a home pick becomes your home.
- Travel (2026-12-11): Island Selector owners press G or the Travel button over the minimap to pick any island or home on the map, every Places.HopCooldown (300 s), never while combat tagged; they hold still for Places.HopChannel (3 s) and moving or taking damage cancels. Island guides (Places.GUIDES: Shore, Hill, Frost, Ember, Marsh) stand on islands in workspace.Guides; "Where to?" opens the map with the islands of their theme, free, one trip per Places.GuideCooldown (60 s). Landings are WorldBuilder.TravelSpots (one flat spot per island; Clover lands at the spawn).

Files: `src/server/Survival.lua` (hunger, eating, heal pool), `src/server/Oxygen.lua` (air), `src/server/Death.lua`, `src/client/Respawn.lua`, `src/shared/Config.lua`.

## Hunger
- Max 100 (Config.MaxHunger), drains 1/8 per second: full to empty in about 13 minutes.
- Empty: after 20s grace (Config.StarveGrace) you lose 0.4% of max health per second, about 4 minutes to die.

## Eating and healing
- No passive regeneration. Food heals 1.5x its listed heal (Config.FoodHealScale) into a heal pool (HealPool attribute, capped at max health).
- The pool pays out every 0.5s: 1.2 health a tick (Config.HealChunk), 2.4 a second, the same in and out of combat (Config.CombatHealChunk = HealChunk). A Soul doubles it. A full health bar stops the trickle and the rest of the pool is wasted.
- Food heals (listed, before the 1.5x): berries 3, coconut 5, banana 6, mango 7, sunfruit 8, mushroom 2, roast mushroom 8, cooked fish 10, cooked meat 9 (hunger 30), fruit salad 22, banana bread 18, carrot 4, potato 2, baked potato 10, watermelon 9, green slime 9, blue slime 4, pink slime 24, golden slime 45, Soul 16. Meat was cut hardest (was 15) because it is the easiest big heal.
- 0.5s minimum between bites. Some food hurts (item.hurt).
- Souls: see [[Combat and PvP]].

## Air
- 30s of air under water with no gear (Config.BaseAir); refills 6x faster than it drains; once it's gone, drowning does 4 damage a second (Config.DrownDamagePerSecond), so a full 100 health lasts 25s more. Head gear adds air: Diving Mask (aqua_mask, the level 15 reward) +30s, Pearl Diving Helm +75s.

## Death and respawn
- Respawn after 6s (Config.RespawnDelay): a sand-coloured circle closes in while the server respawns you.
- Drops: see [[Combat and PvP]].
- The Rock never leaves you: `Inventory.gearLocked` refuses to drop, store, sell, trade or spend the last Rock, every respawn gives one back if missing, and the hotbar always shows it (Favourites.layout puts it in the first empty slot, or the last slot, if it has no visible slot).

Related: [[Combat and PvP]], [[Crafting, smelting and farming]]
