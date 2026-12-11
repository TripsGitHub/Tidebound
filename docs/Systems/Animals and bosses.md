# Animals and bosses

Files: `src/shared/Animals.lua` (stats and loot), `src/server/Animals.lua` (behaviour), `src/server/Bosses.lua` (boss attacks and lair gates), `src/client/BossBar.lua`.

## Animals (hit one and it runs, then fights back)
| Animal | HP | Damage | Loot (chance) |
|---|---|---|---|
| Crab | 30 | 5 | raw meat 1, raw fish 0-1, stone 0-2, supply crate 1% |
| Goat | 45 | 6 | raw meat 1-2, leather 1-3, silver ore 8% |
| Bog Slime | 50 | 8 | sticky slime 2-4, gold ore 6% |
| Boar | 60 | 8 | raw meat 1-3, leather 1-3, supply crate 2% |
| Turtle | 70 | 5 | raw meat 1-2, raw fish 1-2, leather 1-2, supply crate 5% |
| Wolf | 85 | 12 | raw meat 1-3, leather 2-4, silver ore 15%, supply crate 4% |
| Cave Slime | 90 | 12 | sticky slime 3-5, silver ore 25%, key fragment 12% |
| Cave Crawler | 110 | 15 | leather 1-3, sticky slime 1-3, gold ore 20%, key fragment 35%, rare crate 8% |
| Cinder Beetle | 140 | 18 | stone 3-6, leather 1-2, sunstone 10%, rare crate 6% |

## Bosses (lairs below the Maw, reached from Maw Rock)
Every attack is telegraphed by a dark red circle on the floor. Under half health they speed up.
| Boss | HP | Damage | Attacks | Loot |
|---|---|---|---|---|
| Crawler Queen | 4500 | 32 | pounce, calls Cave Crawlers | Queen Fang, epic crate 1-2, mythic crate 25%, key fragments 1-2, diamonds |
| Crystal Warden | 6500 | 40 | crystal spikes under you, shockwave ring to jump | Warden Core, epic crate 1-2, mythic crate 35%, key fragments 1-2, amethyst |
| Magma Golem | 8500 | 48 | fireballs that leave lava, ground stamp | Golem Heart, epic crate 2, mythic crate 50%, key fragments 1-2, obsidian 2-4, amethyst 50% |
- Boss parts go to the Blacksmith (see [[Traders and shop]]).

## Movement and animation
- The server moves animals (Animals.lua step, 15 Hz, only within 250 studs of a player) and turns them smoothly; bosses are also posed on the server.
- Ordinary animals are drawn by each client (`src/client/AnimalAnim.lua`): each part carries its rest place and limb info as attributes (Rest, Limb, Joint, Side, Front, Sideways, Merged; model ClientAnim, Stride, Biting). The client glides the model after the invisible PivotRoot and swings legs by distance covered.
- Limb names: the first capitalised word of the part name before any "_" (LegBL_Hoof is a leg, grouped with the other LegBL pieces). Wolf and Goat one-piece "Leg" meshes are replaced by four built legs at spawn (SPLIT_LEGS). One-piece legs down the middle (crab, turtle, beetle, crawler) scuttle.

## Lair gates
- A heavy iron gate shuts each lair. One prompt on the lock: hold E with a Maw Key; the key is used up and the gate stays open 60s for everyone. From the lair side the same prompt opens it free. The lever is decoration (no prompt, not solid).
- Maw Key: 3 Key Fragments + 4 Gold Bars (before the 0.85 multiplier), real level 24. Key Fragments drop from Cave Slimes, Cave Crawlers and bosses.

Related: [[World and terrain]], [[Combat and PvP]]

## NPC placement
- Every NPC (WorldBuilder `npcAvatar`) is stood on whatever is really underfoot: a downward ray from 5 studs above the given spot (then 2.5, under a low ceiling) to 6 below, ignoring water, non-colliding parts and the NPC itself. This fixed NPCs sunk into settled sand or raised floors.
