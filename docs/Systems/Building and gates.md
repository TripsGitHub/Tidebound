# Building and gates

Files: `src/server/Building.lua` (place, snap, check, build, save, rebuild, totem payouts), `src/shared/Structures.lua` (sizes and HP), `src/client/BuildMode.lua` (preview), `src/server/Access.lua`, `src/client/Locks.lua`, `src/server/Chests.lua`.

## Placing
- Hold a buildable: see-through preview, green or red outline, snaps to a 2-stud grid (Config.GridSize); R rotates, click places. Reach 36 studs (Config.BuildRange). Nobody builds within 25 studs of spawn.
- Bases: one per player. Wooden 56x56 (1500 HP), Stone 68x68 (4000 HP), Large Stone 92x92 (7000 HP). Everything built on your base is saved with it (up to 250 pieces, Config.MaxStructures) and comes back when you place a base again. Up to 120 pieces away from your base, not saved (Config.MaxLooseStructures).
- `blocked()` ignores dressing parts (CornerTorch, CornerTorchHead, Post); a wall or gate's ends may overlap another wall's thickness, so corners join.
- When you leave, your pieces are removed (they're in your save).

## Pieces and HP
- Walls 12x24: Wood 300 HP, Stone 900, then by tier `900 * (1 + (rank-2)*0.55)`: Silver 1395, Gold 1890, Sunsteel 2385, Diamond 2880, Amethyst 3375, Obsidian 3870, Lunar 4365.
- Gates: Wood 250, Stone 760, ore gates 0.85x their wall (Silver 1185 to Lunar 3710).
- Floors and roofs 12x12 for every tier: floor `220 * (1 + (rank-1)*0.5)`, roof `200 * (...)`. Put them on the ground, a base, or on top of walls.
- Chests: Storage Chest 400 items, 260 HP; ore chests `260 + rank*220` HP and `400 + (rank-2)*150` items. Only the owner (and tribe, unless locked) opens it; contents are saved with the base; breaking spills them.
- Others: Campfire 120 HP, Plant Box 220, Torch 40, Lamp 90, Bed 150, Spike Trap 160, Ladder 120 (22 tall), Tribe Totem 2500.
- Tier walls are plated per piece (rows and columns sized to each piece); stone wall boulders stay inside the ends.

## Gates (Building.gateBuilder, setupGate)
- No door model: a frame (two jambs and a header) plus `GateFill`, a wall piece of the gate's own tier filling the doorway.
- E on the GatePrompt (no hold) toggles it instantly: the fill goes invisible, non-solid and unclickable, or comes back with its saved transparency, collision and query. No animation. Stays open until someone presses E again. Attributes: Open, DoorClosed.
- Who may use it: owner, plus tribe mates unless locked (Access.canUse). Lock and Unlock prompt only the owner sees (Locks.lua). Lockable: chests, carts, gates, plant boxes.
- Boss gates are different: see [[Animals and bosses]].

Related: [[Tribes and totems]], [[Crafting, smelting and farming]]
