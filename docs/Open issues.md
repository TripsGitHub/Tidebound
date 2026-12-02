# Open issues

Last checked 2026-12-01.

## Waiting on Miles
- Crossbows vs swords: he asked for crossbows to be close to swords. Per hit they already match or beat swords from Diamond up (Lunar crossbow 94 vs Lunar sword 71) but fire slower (0.68s vs 0.49s). Confirm whether he wants them faster, stronger or left alone.
- Playtest v150: round 6, gates, totems, combat gear loss, soul cooldown. Nobody has played through these yet.

## To check
- Performance (see [[Performance]]): after the streaming change, check on a phone that distant islands still look right, nothing is missing near you, and teleports and respawns land on solid ground. Banana palms (344 pieces each) and server-moved animals are the next biggest costs.
- Totems and tribe respawn (2026-12-02): needs a two-player test. Start a tribe, place a totem (chief, level 12 real), die and check both wake at the totem; break it and check both wash up on the same island; watch the payout rise past 1 after 10 minutes.
- Building rework (2026-12-02) is untested in Studio: wall snapping on bases and off them, surfaces on wall tops, bases on the sea and raised (stilts, steps), base break saving its pieces, Retrieve/Reset/Remove, hover menu and click-to-use. Old saved bases were built on 56/68/92 plates with 12-stud walls: their pieces come back on the new 60/80/100 plates but off the new 20-stud grid, and old walls may clash with each other there.
- UI pass 2026-12-02 (tribe window, tab list, menu buttons, Shells badge, hotbar, mobile drag) was written without a Studio run: check the tribe window pages and the drawn banner, shell and crown look right at phone and desktop sizes.
- Import `items7.obj` and `landmarks8.obj` into ReplicatedStorage.Models (see [[Models]]) and check the food, torch and landmarks in Play. Judge the Marble look on the fruit; tune in Meshes.lua or set7.py roles.
- Seagull heights and Flames in Play (flame size per torch, smoke not too thick at night).
- Cracks: bake 15 filled 4,227 columns. Any left: stand on it, `/where`, fix in WorldSettle or the terrain code, bump `WorldBake.VERSION`, rebake.
- Sounds were picked without being heard; swap any that sound wrong (Sounds.lua).
- Stale comments: Combat.lua header says no weapon is soul-fed (the Reaper swords are); Events.lua header says eruptions every 10-15 minutes and meteors most nights (Config says 15-25 minutes and 6% of nights); Config comment on LevelRewards says no crates until 30 (crates start at 20).
- Robux world events need developer product ids in Store.EVENTS (`product = 0`).
- Cosmetics are empty (Store.COSMETICS); the shop only sells crates.
- Test leftovers in Miles's save: a wooden base, gates and a Maw Key were added while testing.

## Not started
- Nothing else open from Miles's lists as of round 6.

See [[History]] for what's done.
