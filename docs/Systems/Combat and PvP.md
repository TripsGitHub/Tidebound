# Combat and PvP

Files: `src/server/Harvest.lua` (every hit), `src/shared/Reach.lua` (reach shared by client and server), `src/server/Combat.lua` (combat tag, tribe safety, kill feed), `src/server/Death.lua` (what drops), `src/server/Inventory.lua` (gear lock, combatOut), `src/client/Combat.lua` (warning and overlay), `src/client/Markers.lua` (damage markers), `src/shared/Config.lua` (numbers).

## Hitting
- Two ways to hit: click on a target (lands if its nearest solid part is in reach) or swing at nothing (contact: hits the nearest thing in front, within about 80 degrees, Config.AimDot 0.2).
- Reach: Config.HitRange 12 (trees, rocks, animals), Config.PvpRange 11 (players), Config.ContactRange 5.5.
- Click hits do not turn the player to face the target (removed: it snapped the character round).
- Unarmed damage 5 (Config.UnarmedDamage). Tool numbers: [[Items and tiers]].

## Damage against players
- `Config.pvpDamage(d) = min(d, 10 + 0.6*d)`, then times `(1 - defence * 0.6)` (Config.PvpArmourScale), where defence already includes the set's player lean.
- Example: Lunar Sword 71 -> 52.6 before armour -> about 24.5 into a full Lunar set (89% x 0.6 = 53% off). Lunar Crossbow 94 -> 66.4 -> about 31.
- Beasts and bosses take the full listed damage.
- Tribe mates can't hurt each other.

## Combat tag
- Hitting or being hit by a player tags both for 15s (Config.CombatTagSeconds); the InCombat attribute shows crossed swords and the red warning over the hotbar: "In combat! Die or log out and you lose every weapon and tool you brought out, plus your armour!"
- In combat you can switch freely. Every weapon or tool (kind "tool", not the Rock) you bring out is recorded in `combatOut`. The record clears when the tag ends.
- Worn armour can't leave your bag at all mid-fight; the last one of anything held or brought out can't be dropped, stored or spent.
- Healing from food in combat: Config.CombatHealChunk 0.5 per 0.5s tick, 1 health a second (out of combat Config.HealChunk 1.5, 3 a second).
- Leaving the game while tagged counts as dying (Death.combatLog).

## Death drops (Death.lua)
- Drops the held tool, every tool brought out this fight, and worn armour (not the bag, not the Rock). The rest of the bag stays with you.
- Whoever did the most damage gets first pick: 5s plus up to 5s more for rare items (Drops.prioritySeconds).
- Kill feed: "Killer(lvl) [weapon] Victim(lvl)".
- A player killed with a soul-fed weapon drops their Soul. Soul-fed now: the Reaper's swords (`soul_sword` and its upgrades). (The header comment in Combat.lua saying none are soul-fed is out of date.)

## Souls
- Soul: food, heals 16; for 60s food heals twice as much, twice as fast (SoulBoostUntil).
- Eating Souls has a 90s cooldown (Config.SoulCooldown, attributes SoulReadyAt and SoulCooldown); the hotbar slot shows a dark cover draining away and the seconds left.

Related: [[Survival]], [[Inventory and hotbar]], [[Items and tiers]]
