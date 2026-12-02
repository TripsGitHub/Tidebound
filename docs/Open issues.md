# Open issues

Last checked 2026-12-01.

## Waiting on Miles
- Crossbows vs swords: he asked for crossbows to be close to swords. Per hit they already match or beat swords from Diamond up (Lunar crossbow 94 vs Lunar sword 71) but fire slower (0.68s vs 0.49s). Confirm whether he wants them faster, stronger or left alone.
- Playtest v150: round 6, gates, totems, combat gear loss, soul cooldown. Nobody has played through these yet.

## To check
- Building rework (2026-12-02) is untested in Studio: wall snapping on bases and off them, surfaces on wall tops, bases on the sea and raised (stilts, steps), base break saving its pieces, Retrieve/Reset/Remove, hover menu and click-to-use. Old saved bases were built on 56/68/92 plates: their pieces come back on the new 60/72/96 plates but 2-12 studs in from the edge, off the new grid.
- Cracks: bake 15 filled 4,227 columns. Any left: stand on it, `/where`, fix in WorldSettle or the terrain code, bump `WorldBake.VERSION`, rebake.
- Sounds were picked without being heard; swap any that sound wrong (Sounds.lua).
- Stale comments: Combat.lua header says no weapon is soul-fed (the Reaper swords are); Events.lua header says eruptions every 10-15 minutes and meteors most nights (Config says 15-25 minutes and 6% of nights); Config comment on LevelRewards says no crates until 30 (crates start at 20).
- Robux world events need developer product ids in Store.EVENTS (`product = 0`).
- Cosmetics are empty (Store.COSMETICS); the shop only sells crates.
- Test leftovers in Miles's save: a wooden base, gates and a Maw Key were added while testing.

## Not started
- Nothing else open from Miles's lists as of round 6.

See [[History]] for what's done.
