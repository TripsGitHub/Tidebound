# Progression

Files: `src/server/Progression.lua`, `src/shared/Config.lua`, `src/shared/Recipes.lua`.

- MaxLevel 100. XP per level: `floor(10 + level*4 + level^2*0.06)`.
- XP bonus: 2x under level 10, easing to 1x by level 30.
- Level-up Shells: `floor(level/3) + 2`.
- Crates: rare from 20, epic 50, mythic 80; one every 10 levels from 20.
- Hotbar slots unlock by level (Config.HotbarSlots, capped at MaxLevel).
- New-player guide: craft spotlight steps with hints for missing materials.

Related: [[Tribes and totems]], [[Traders and shop]]
