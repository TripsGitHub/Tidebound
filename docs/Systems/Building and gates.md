# Building and gates

Files: `src/server/Building.lua` (place, check, build, base break/retrieve/reset/remove, save, rebuild, totem payouts), `src/shared/Structures.lua` (sizes, HP, build grid, the shared "in the way" check), `src/client/BuildMode.lua` (preview and snapping), `src/client/Interact.lua` (hover menu, click-to-use, owner buttons), `src/server/Access.lua`, `src/client/Locks.lua`, `src/server/Chests.lua`.

## Build grid
- One cell = 12 studs = one wall length (`Structures.CELL`). Bases, surfaces and wall snapping all use it.
- Bases are a whole number of walls a side: Wooden 60x60 (5 walls, 1500 HP), Stone 72x72 (6, 4000 HP), Large Stone 96x96 (8, 7000 HP). (Were 56/68/92, which left a gap at the end of every side.)

## Placing
- Hold a buildable: see-through preview, green or red outline. The preview runs the same check as the server (`Structures.blockedBy`), so red means the server says no too; the build bar says why ("Stone Wall is in the way", "Too far away", "Only a base can go on the water").
- Build bar (top centre): name, X cancel, key hints, status line, and Rotate / - / + buttons for phones. Keys: R rotate, [ ] size (surfaces) or height (bases), X cancel. Reach 36 studs (Config.BuildRange). Nobody builds within 25 studs of spawn.
- Walls and gates on a base or surface snap onto its grid lines, turned to the nearest line (R not needed there). Off a base they snap to the end of a wall or gate you aim near (straight on or round the corner, within 7 studs), else free with R.
- Walls and gates are built half their thickness longer at each end (`Structures.buildSize`), so neighbours overlap and corners close: no cracks. Wall cores are no longer shrunk along their length. The gate fill now fills the whole 6x11 doorway (it left a 0.6 slit each side).
- Surfaces (floors and roofs are one piece now, item ids `<tier>_floor`, names "<Tier> Surface"): 1x1 to 4x4 cells, 2x2 (24x24) by default; a 1x1 or 2x2 uses one item, 3x3 uses 3, 4x4 uses 4 (`Structures.costFor`). HP `hp * max(1, n*n/4)`. They snap to a base's grid, sit on top of walls you aim at (an upper floor or a roof) on the wall's grid, or go flush beside another surface. Old `<tier>_roof` items and saved roofs turn into the same tier's surface (`Items.LEGACY`). Roof recipes removed.
- What blocks: other builds in the piece's box (base dressing never does: CornerTorch, Post, Plinth, Step, Brace). Trees and rocks only block pieces on bare ground, at their foot. Surfaces and anything standing on a build only clash with builds (this was the constant "Something is in the way"). Surfaces may tuck 1.5 studs over a wall's thickness.
- Trees and rocks never grow back inside a base footprint (Harvest.respawnLater removes them).

## Bases
- One per player. Everything built on your base is saved with it (up to 250 pieces, Config.MaxStructures) and comes back when you place a base again. Up to 120 pieces away from your base, not saved (Config.MaxLooseStructures).
- Height: [ ] picks 0 to 5 steps of 4 studs (`Structures.BASE_LIFT_STEP/MAX`). At 0 it sits on the highest ground under it on an earth (wood) or slate (stone) footing ("Plinth"), not stilts. Raised, or over the sea, it stands on stilts (posts to the ground or sea floor, braces) with steps down on the side facing whoever placed it.
- Bases can go on the sea: just above it (Config.SeaLevel + 1.5) plus the lift. Only bases go on water; everything else goes on the base.
- Broken base: everything on it goes down with it, and every piece still standing is kept in your save (chest contents too, nothing spills) and comes back on your next base (`watchBase`).
- Base options are on the base's information page (open the base in the bag's craft list; Interact.baseAction, Remotes.BaseAction), shown while that base is placed:
  - Retrieve (with a warning): packs the base into your bag and saves everything on it; place it again anywhere to get it all back. Reset (with a warning): destroys everything built on the base, not refunded; chest contents go to your bag; the plate stays. You must be within half the base's width plus 40 studs of it.
  - Pointing at any other piece of yours shows Remove under the info bar at the top: back into your bag (a surface refunds what it cost), chest contents too.
  - None work in a fight or within 90 s of any of your builds being hit (`RAID_LOCK`, the `HitAt` attribute set by Harvest.hitStructure).
- When you leave, your pieces are removed (they're in your save).

## Pieces and HP
- Walls 12x24: Wood 300 HP, Stone 900, then by tier `900 * (1 + (rank-2)*0.55)`: Silver 1395, Gold 1890, Sunsteel 2385, Diamond 2880, Amethyst 3375, Obsidian 3870, Lunar 4365.
- Gates: Wood 250, Stone 760, ore gates 0.85x their wall (Silver 1185 to Lunar 3710).
- Surfaces: `220 * (1 + (rank-1)*0.5)` per 2x2.
- Chests: Storage Chest 400 items, 260 HP; ore chests `260 + rank*220` HP and `400 + (rank-2)*150` items. Only the owner (and tribe, unless locked) opens it; contents are saved with the base; breaking spills them.
- Others: Campfire 120 HP, Plant Box 220, Torch 40, Lamp 90, Bed 150, Spike Trap 160, Ladder 120 (22 tall), Tribe Totem 2500.

## Breaking builds
- Only weapons and bows break builds: `Items` sets `class` on every tool ("weapon" for slash swings: swords, clubs, Fang Blade, Soul swords, Reaper's Scythe, Ember Cleaver; "ranged" for bows and crossbows; "harvest" for the rock and harvesters) and `breaksBuilds`. Cave seals use the same rule (the club, scythe and cleaver used to be refused there).
- Your own and your tribe's builds never take your hits (use Remove instead); the client doesn't even swing at them.

## Using things (Interact.lua)
- Rest the mouse on anything with actions within 18 studs (Config.InteractRange): a menu pops up over it with each action as a button; out-of-reach ones are greyed "(closer)". Its floating prompt board is hidden meanwhile (Prompts.suppress).
- Click or tap something you can use and it does its main action (E prompt) instead of swinging. Someone else's gate or chest you can't use still takes the hit. E still works for the nearest prompt.

## Gates (Building.gateBuilder, setupGate)
- No door model: a frame (two jambs and a header) plus `GateFill`, a wall piece of the gate's own tier filling the doorway.
- E on the GatePrompt (no hold, 12 studs) or a click toggles it instantly: the fill goes invisible, non-solid and unclickable, or comes back. Stays open until someone uses it again. Attributes: Open, DoorClosed.
- Who may use it: owner, plus tribe mates unless locked (Access.canUse). Lock and Unlock prompt only the owner sees (Locks.lua). Lockable: chests, carts, gates, plant boxes.
- Boss gates are different: see [[Animals and bosses]].

Related: [[Tribes and totems]], [[Crafting, smelting and farming]], [[Saving]]
