# Combat and PvP

Files: `src/server/Harvest.lua` (every hit), `src/shared/Reach.lua` (reach shared by client and server), `src/server/Combat.lua` (combat tag, tribe safety, kill feed), `src/server/Death.lua` (what drops), `src/server/Inventory.lua` (gear lock, combatOut), `src/client/Combat.lua` (warning and overlay), `src/client/Markers.lua` (damage markers), `src/shared/Config.lua` (numbers).

## Hitting
- Two ways to hit: click on a target (lands if its nearest solid part is in reach) or swing at nothing (contact: hits the nearest thing in front, within about 80 degrees, Config.AimDot 0.2).
- Reach: Config.HitRange 14 (trees, rocks, animals), Config.PvpRange 12 (players), Config.ContactRange 6.5. Matched to Miles's "ideal reach" Island Tribes clip (2026-12-02): a palm chopped from about 13 studs, middle of the player to the trunk's near side. Was 12 / 11 / 5.5.
- Swing rate: Island Tribes swings about every 0.7 to 0.75s holding click with a club (measured from Miles's clip). Melee cooldowns are scaled by Config.MeleeSwingScale 1.15 (was 0.75): sword 0.75s, club 0.69s, harvester and Rock 0.63s, Aqua sword 0.58s. Bows and crossbows keep Config.RangedSwingScale 0.75.
- Click hits do not turn the player to face the target (removed: it snapped the character round).
- Unarmed damage 5 (Config.UnarmedDamage). Tool numbers: [[Items and tiers]].

## Damage against players
- `Config.pvpHit(d, defence) = pvpDamage(d) * (1 - defence * (1 - pierce))`, with `pvpDamage(d) = min(d, 10 + 0.6*d)` and defence already including the set's player lean (it is exactly the vs-players % the HUD shows). `Config.pvpPierce(d) = clamp((d - 16) * 0.5/55, 0, 0.5)`: Stone Sword 5%, Obsidian Sword 44%, Lunar and above 50%, shown in the weapon's inspect line. Replaced the flat 60% armour scale on 2026-12-14 (a Stone Sword was doing 11 to full Obsidian). Same-tier fights land about where they did (Stone 17, Obsidian 25, Lunar 29 a hit); low weapons into high armour now barely scratch (Stone into Obsidian 4.4, Wood into Lunar 1.8).
- Example: Lunar Sword 71 -> 52.6 before armour -> about 24.5 into a full Lunar set (89% x 0.6 = 53% off). Lunar Crossbow 94 -> 66.4 -> about 31.
- Beasts and bosses take the full listed damage.
- Tribe mates can't hurt each other.

## Combat tag
- Hitting or being hit by a player tags both for 15s (Config.CombatTagSeconds); the InCombat attribute shows crossed swords and the red warning over the hotbar: "In combat! Die or log out and you lose every weapon and tool you brought out, plus your armour!"
- In combat you can switch freely. Every weapon or tool (kind "tool", not the Rock) you bring out is recorded in `combatOut`. The record clears when the tag ends.
- Worn armour can't leave your bag at all mid-fight; the last one of anything held or brought out can't be dropped, stored or spent.
- Healing from food is the same in combat as out: 2.4 health a second (Config.CombatHealChunk = Config.HealChunk 1.2 per 0.5s tick).
- Leaving the game while tagged counts as dying (Death.combatLog).

## Death drops (Death.lua)
- Reset and death drop one held copy including the Rock, recorded combat tools and all worn pieces except the bag. Spare copies and backpack contents remain. Lucky gear stays bound.
- Whoever did the most damage gets first pick: 5s plus up to 5s more for rare items (Drops.prioritySeconds).
- Kill feed: "Killer(lvl) [weapon] Victim(lvl)".
- A player killed with a soul-fed weapon drops their Soul. Soul-fed now: the Reaper's swords (`soul_sword` and its upgrades). (The header comment in Combat.lua saying none are soul-fed is out of date.)

## Souls
- Soul: food, heals 16; for 60s food heals twice as much, twice as fast (SoulBoostUntil).
- Eating Souls has a 30s cooldown (Config.SoulCooldown, attributes SoulReadyAt and SoulCooldown); the hotbar slot shows a dark cover draining away and the seconds left.

Related: [[Survival]], [[Inventory and hotbar]], [[Items and tiers]]

## 2026-12-13
The death handler connects before avatar dressing. Noncombat falls below bedrock recover without loss. Combat falls drop at the last recorded ground position. PvE locks travel without adding a PvP logout penalty. Lucky equipment is unequipped and recharges for 30 seconds after spawning.

Boss damage in either direction refreshes the full combat tag. Bags remain equipped on death and combat logout, including Lucky bags.
