# Inventory and hotbar

Files: `src/server/Inventory.lua`, `src/client/UI.lua`, `src/client/Main.client.lua`, `src/client/Hover.lua`, `src/server/Drops.lua`.

- Hotbar rebuild keeps the old slots in a HotbarGhost overlay for 3 frames, so switching doesn't flicker.
- Pickup: the drop under the mouse wins; pointing at an out-of-range drop picks nothing; otherwise the nearest drop in reach.
- Drops are drawn at DropScale 1.3 (smaller than before).
- Gear lock rules: see [[Combat and PvP]].

Related: [[Mobile]]
