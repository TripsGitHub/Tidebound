# Inventory and hotbar

Files: `src/server/Inventory.lua` (bag, held item, worn armour; server-side so it can't be faked), `src/client/InventoryScreen.lua` (press C), `src/client/UI.lua` (hotbar and HUD), `src/client/Favourites.lua` (hotbar layout), `src/client/Hover.lua` (what you point at), `src/client/Main.client.lua` (input, tryPickup), `src/server/Drops.lua` (items on the ground).

## Bag and gear
- Advanced gear may be equipped one material tier early; inventory shows `Level N` while locked. Server checks both holding and wearing, saved equipment, and level resets. Over-level gear remains in the bag but is unequipped (including bags; excess contents are retained). Progression loads before inventory so eligible saved gear is restored correctly. See [[Items and tiers]].
- Bag space: 60 with no bag, more with each bag (see [[Items and tiers]]). Ten Arrows take one space.
- Holding: any tool, food or placeable you have; not resources or armour. Combat rules on holding and dropping: [[Combat and PvP]].

## Hotbar
- 5 slots at the start, more with level (see [[Progression]]). Drag an item from the bag onto a slot, or star it, to pin it; drag slot to slot to swap. Slots stay empty until you fill them.
- Slots are kept between updates (slotCache in UI.lua). A slot is redrawn only when its item, picked state or star changes; stack and arrow counts are written in place. When a slot is redrawn the old face stays on top for 2 frames while the new item picture draws. (The old full rebuild with a HotbarGhost overlay twitched because the ghost used scaled positions twice, and on phones it swapped the button under the finger mid-tap.)
- Dragging (UI.beginDrag with the InputObject): follows only the press that started it and always ends when that press ends (checked every frame, so a lost "ended" event can't leave the item stuck on screen). Mouse: lifts after 8px. Touch: lifts after resting 0.28s within 14px; moving more first is a scroll or camera swipe and cancels. Slots use Activated, so taps on phones equip.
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

## 2026-12-13
Ordinary drops sleep under engine physics. Left drag uses a camera-facing plane and releases back to gravity. Souls still float. A starter rock is granted only on first spawn of a session if missing. After death no spare is automatically equipped.

Death preserves the worn bag, capacity and bag contents. Other worn equipment follows [[Combat and PvP]].

Ledger tracks expected counts independently from the live item table. It reconciles at inventory boundaries, rejects invalid quantities, caps permanent gear and tracks chest and trader movement. Supply bursts and rapid reversals are review signals. The latest 24 entries appear in Review.
