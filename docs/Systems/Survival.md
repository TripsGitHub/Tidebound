# Survival

Files: `src/server/Survival.lua` (hunger, eating, heal pool), `src/server/Oxygen.lua` (air), `src/server/Death.lua`, `src/client/Respawn.lua`, `src/shared/Config.lua`.

## Hunger
- Max 100 (Config.MaxHunger), drains 1/8 per second: full to empty in about 13 minutes.
- Empty: after 20s grace (Config.StarveGrace) you lose 0.4% of max health per second, about 4 minutes to die.

## Eating and healing
- No passive regeneration. Food heals 1.5x its listed heal (Config.FoodHealScale) into a heal pool (HealPool attribute, capped at max health).
- The pool pays out every 0.5s: 1.5 health a tick (Config.HealChunk), 3 a second, the same in and out of combat (Config.CombatHealChunk = HealChunk). A Soul doubles it. A full health bar stops the trickle and the rest of the pool is wasted.
- 0.5s minimum between bites. Some food hurts (item.hurt).
- Souls: see [[Combat and PvP]].

## Air
- 30s of air under water with no gear (Config.BaseAir); refills 6x faster than it drains; once it's gone, drowning does 4 damage a second (Config.DrownDamagePerSecond), so a full 100 health lasts 25s more. Head gear adds air: Diving Mask (aqua_mask, the level 15 reward) +30s, Pearl Diving Helm +75s.

## Death and respawn
- Respawn after 6s (Config.RespawnDelay): a sand-coloured circle closes in while the server respawns you.
- Drops: see [[Combat and PvP]].

Related: [[Combat and PvP]], [[Crafting, smelting and farming]]
