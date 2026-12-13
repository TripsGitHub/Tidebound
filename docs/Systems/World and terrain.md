# World and terrain

Files: `src/server/WorldBuilder.lua` (builds everything, island list), `src/server/CloverIsland.lua`, `src/server/IslandFields.lua` (island shapes), `src/server/MapScale.lua`, `src/server/Caves.lua`, `src/server/Grottos.lua`, `src/server/SeaFloor.lua`, `src/server/Landmarks.lua`, `src/server/Camps.lua`, `src/server/Outposts.lua`, `src/server/Ambient.lua`, `src/server/Rugged.lua`, `src/server/WorldSettle.lua`, `src/server/WorldBake.lua`, `src/server/Minimap.lua`, `src/client/Ambience.lua` (lighting by time of day).

## Map
- Islands are drawn at 1x and built 4x wider and 1.5x taller (MapScale.H 4, V 1.5); Clover is about 880 studs across. Sea surface at y = 0.
- Named islands (WorldBuilder island list, x/z before scale): Clover Island (spawn, south), Pine Hills, Stone Shelf (Deep Vault and Hollow caves), Frost Isle, Slime Marsh, Ember Isle (late game, volcano, far north-east), Driftwood Cay (food by spawn), Coral Atoll (palms round a lagoon), Silver Crags (silver, wolves), Gold Mesa (gold terraces), Old Ruins (far north), Skull Key, Gull Rock, Banana Isle (banana plants and ponds), Tide Isle (big middle island), Maw Rock (way down to the Maw boss lairs).
- Nameless isles 1 to 8, each with one hand-built outpost: stone circle, ruined tower, dock market, hill trader, hermit, lighthouse, shipwreck, fishing hut. Plus wild islands (forest, lagoon, rock, meadow, mesa, crescent, lakes, jungle, dunes, highland).
- Camps and outposts on: Pine Hills, Stone Shelf, Coral Atoll, Banana Isle, Tide Isle, Isles 1 to 8. Day and night: 12 minutes a cycle (Config.DayLengthSeconds 720); a new server holds 9 am for 480s.

## Caves (Caves.lua)
- Every island has a cave mouth (ring of pale fang rocks). Upper Chamber about 32 studs down (silver, gold), Lower Chamber about 64 down (gold, sunstone, first crystals), Root Cavern about 100 down in the Deep Network linking every island.
- Side branches: dead ends, crawlways to pockets with rare ore (diamond lower, amethyst deep only), secret rooms (special traders stand in some).
- Other exits: a second exit inside each island's landmark, and ravines in the sea floor between islands (swim up the water shaft).
- Latest bake log: 403 tunnels, 81 pockets, 8 secret rooms, 8 ravines, 7 landmark exits, 13 shafts, 4 crystal caves, 185 cave squeezes reopened.
- Grottos under the open sea: Pearl Grotto, Drowned Hollow, Abyssal Vault.

## Bake (WorldBake.lua)
- All terrain (islands, sea floor, caves, grottos) is baked once in Studio and saved in the place; servers only lay parts (trees, ores, props, NPCs) on top. Current `WorldBake.VERSION` is 16 (baked and published 2026-12-01). Bake 16 log: crack fill 4,210 columns, sliver fill 1,165,395 voxels, 80 cave path bits reopened after the fill; in Play 2 of 33,930 cave path samples are solid (was 204).
- Bump VERSION whenever terrain code changes, then rebake (command in [[Workflow]]).
- Bake extras (`ServerStorage.WorldBake.Extras`): the minimap land picture and the sea-floor dressing, made at the end of every rebake (or by `WorldBake.bakeExtras()`), copied by servers instead of rebuilt. See [[Performance]].

## Settle and crack fill (WorldSettle.lua)
- After carving, everything is set back on the ground (decor, nodes, landmarks).
- `fillCracks(extent, keep)`: a height field every 4 studs from raycasts; a slot whose rim is 4 to 90 studs above the floor, with sides within 20 studs of each other, is filled solid by writing voxels directly. Skips 34 studs round cave mouths, exits and shaft tops. Runs before the bake is saved. Bake 15 filled 4,227 cracked columns.
- After the crack fill, `reopenCavePaths(network)` in WorldBuilder digs open any cave path sample the fill sealed (the fill used to run after the reopen pass and sealed 204 of 33,930 samples). Ravines (points every 24 studs plus the shaft) are in the keep list.
- `fillSlivers(extent, keep, caveSamples, wideKeep)`: reads 64 stud blocks of voxels (4 stud) from -200 to 4, and any 1 to 3 voxel open run with solid above and below is filled with the material below (sand if that is water or air). Stays 17 studs from cave samples, 34 from keep points and 110 from grottos (`Grottos.sites`). Prints "[Settle] filled N voxels of thin gaps under the sea". The crack fill and sliver fill run in a pcall that warns on failure.
- Audit: `WorldSettle.cracks(2600, 16, 4)` lists what's left.

## Fire, smoke and seagulls (2026-12-02)
- Flames: `src/shared/Flames.lua` replaces every Roblox Fire and Smoke object (campfires, torches, base corner torches, torch posts, braziers, forge, spirit torches, cave torches, the Magma Golem, boss fireballs and braziers, meteors, the Smoking Vent). `Flames.add(part, { size, colour, tip, smoke, embers })` adds a soft bright core, an orange body, embers and a curl of smoke on an attachment that points straight up from the top of the part; size is about the flame height (torch 2.25, campfire 6.75). `Flames.smoke(part, ...)` is a soft smoke column. Culling and low detail switch them off like any emitter.
- Torches: the placed Torch (Building.lua) is a round stake with cord wraps, an iron cup, a cloth ball and a glowing ember (`torchHead`), on an invisible core; base corner torches use the same head. Props.torchPost is round with a cup and coal; cave torches have a round ember.
- Seagulls (client, Wildlife.lua): up to 10 in daytime (`MAX_GULLS`), spawned in flocks of 2 to 4 within 70 studs. Each circles (radius 22 to 50) at a height 16 to 28 studs above the highest thing under its circle and a ring 6 studs outside it (terrain, trees, rocks, buildings; invisible parts ignored; never below sea level 0). Two or three gulls' heights are re-checked every 2 seconds, so new walls lift them; they climb fast and sink slowly. Bodies and wings are smooth ovals (sphere SpecialMesh).

Related: [[World events]], [[Animals and bosses]], [[Open issues]]

After terrain generation and crack filling, Caves.openSqueezes restores the baked mouth and exit paths plus the secret-room approach branches and thresholds. Barrier and plug buffers stay in place.

Grottos.build clears then floods the current bubble-to-chamber route on live terrain even with a baked seabed. The dry chamber and original seal positions remain. Tested Pearl Diver, Drowned Hermit and Vault Keeper routes with a 2.5-stud radius terrain sweep.
