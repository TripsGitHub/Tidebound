# Survival

- 2026-12-05: Island Selector owners receive a shore picker on death (usual spawn, Clover and available WorldBuilder safe spawn spots). Server validates choices against its own list and ownership. After the normal respawn delay it waits up to 20 more seconds for a choice, then uses usual spawning. Selected shores override bed/tribe for that respawn only.

Files: `src/server/Survival.lua` (hunger, eating, heal pool), `src/server/Oxygen.lua` (air), `src/server/Death.lua`, `src/client/Respawn.lua`, `src/shared/Config.lua`.

## Hunger
- Max 100 (Config.MaxHunger), drains 1/8 per second: full to empty in about 13 minutes.
- Empty: after 20s grace (Config.StarveGrace) you lose 0.4% of max health per second, about 4 minutes to die.

## Eating and healing
- No passive regeneration. Food heals 1.5x its listed heal (Config.FoodHealScale) into a heal pool (HealPool attribute, capped at missing health).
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

At 99/100 HP, Golden Slime can queue only 1 HP. Subsequent damage cannot unlock leftover healing.
