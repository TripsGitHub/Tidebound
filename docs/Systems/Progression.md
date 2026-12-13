# Progression

Files: `src/server/Progression.lua` (Level, XP, Shells attributes), `src/shared/Config.lua`, `src/shared/Recipes.lua`, `src/server/Quests.lua`.

- MaxLevel 100. XP to go from L to L+1: `floor(10 + 4L + 0.06L^2)` (level 10: 56, level 50: 360).
- New-player bonus (Config.XpBonus): 2x below level 10, easing from 2x to 1x between 10 and 30.
- XP sources: breaking nodes (each node's `xp`), crafting (Config.XpPerCraft 8), smelting (Config.SmeltXp: silver ore 10, gold ore 18, sunstone 30, raw meat 3, raw fish 3, mushroom 2, potato 2), hunting, quests.
- Recipe and ore levels are written on a 1-20 scale and spread to real levels with `Config.ScaleLevel`; see [[Items and tiers]].

## Level-up rewards (Config.rewardsFor)
- Items: level 3 berries x3, level 6 cooked meat x2, level 10 leather x2, level 15 Aqua Mask.
- A crate at every level from 20 that is a multiple of 10: rare (20 to 49), epic (50 to 79), mythic (80 and up).
- Shells every level: `floor(level/3) + 2`.
- StartingShells 0.

## Hotbar slots
- 5 at the start, 6 at level 25, 7 at 60, and at level 100 the 100, 150 and 200 steps all count, so level 100 gets 10 (Config.HotbarSlots, capped at MaxLevel).

Related: [[Quests and guide]], [[Tribes and totems]]

XpBoost tracks DoubleXpUntil on the server clock and Pass_double_xp. The server event announces the buyer. HUD and nameplates show 2x, or 4x while both multipliers apply.
