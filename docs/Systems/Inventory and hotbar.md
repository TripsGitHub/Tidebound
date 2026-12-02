# Inventory and hotbar

Files: `src/server/Inventory.lua` (bag, held item, worn armour; server-side so it can't be faked), `src/client/InventoryScreen.lua` (press C), `src/client/UI.lua` (hotbar and HUD), `src/client/Favourites.lua` (hotbar layout), `src/client/Hover.lua` (what you point at), `src/client/Main.client.lua` (input, tryPickup), `src/server/Drops.lua` (items on the ground).

## Bag and gear
- Bag space: 60 with no bag, more with each bag (see [[Items and tiers]]). Ten Arrows take one space.
- Holding: any tool, food or placeable you have; not resources or armour. Combat rules on holding and dropping: [[Combat and PvP]].

## Hotbar
- 5 slots at the start, more with level (see [[Progression]]). Drag an item from the bag onto a slot, or star it, to pin it; drag slot to slot to swap. Slots stay empty until you fill them.
- Rebuilding the hotbar keeps the old slots in a HotbarGhost overlay for 3 frames so switching items never flickers.
- The held item spins in its slot; each tier has its own selection effect.
- The Rock always has a slot: it can't be dragged off the bar, and if its slot is beyond the current bar size or every slot is full it shows in the first empty slot, or else the last.
- Soul slot shows the Soul cooldown (see [[Combat and PvP]]).

## Drops
- Items on the ground last 180s (Config.DropLifetime); loot sacks 300s. Drawn at 1.3x the icon model (Config.DropScale).
- F picks up, E eats food. Pickup range 18 studs (Config.PickupRange).
- Pickup order: the drop under the mouse always wins. If you point at a drop that's out of reach, nothing else is picked up. With nothing pointed at, the nearest drop in reach.
- Drops reserved for a killer or top damager can't be taken by others for 5 to 10s.
- On touch-only devices drops can't be dragged (DragDetectors switched off), see [[Mobile]].

Related: [[Combat and PvP]], [[Mobile]]
