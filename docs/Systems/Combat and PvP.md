# Combat and PvP

Files: `src/server/Harvest.lua` (hits), `src/server/Combat.lua` (combat tag, kill feed), `src/server/Death.lua` (drops), `src/server/Inventory.lua` (gear lock), `src/client/Combat.lua` (warning, overlay), `src/shared/Config.lua` (numbers).

- Ranges: HitRange 12, PvpRange 11, ContactRange 5.5. Click hits don't turn the player.
- PvP damage: `min(d, 10 + d*0.6)`, then times (1 - defense*0.6) (PvpArmourScale).
- Tool cooldowns are 0.75x of their listed values.
- Healing in combat: CombatHealChunk 2 per tick (slower than out of combat).
- InCombat attribute set by Combat.lua; while set, the warning shows over the hotbar.
- In combat you can switch freely; every tool brought out is recorded (Inventory combatOut). Die before the fight ends and you drop all of them plus worn armour. Leaving in combat counts as dying.
- Worn armour can't leave your bag during a fight.
- Souls: PvP kills drop a Soul; eating one has a 90s cooldown (SoulReadyAt, SoulCooldown attributes).
- Swords by tier rank r: `22 + 7*(r-2)` damage. Bows/crossbows: Items.BOWS (crossbows from Diamond).

Related: [[Inventory and hotbar]], [[Progression]]
