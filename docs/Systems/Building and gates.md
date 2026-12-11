# Building and gates

Files: `src/server/Building.lua` (place, check, build, base break/retrieve/reset/remove, save, rebuild, totem payouts), `src/shared/Structures.lua` (sizes, HP, build grid, the shared "in the way" check), `src/client/BuildMode.lua` (preview and snapping), `src/client/Interact.lua` (hover menu, click-to-use, owner buttons), `src/server/Access.lua`, `src/client/Locks.lua`, `src/server/Chests.lua`.

## Build grid
- One cell = 20 studs = one wall length (`Structures.CELL`). Bases, surfaces and wall snapping all use it.
- Bases are a whole number of walls a side: Wooden 60x60 (3 walls, 1500 HP), Stone 80x80 (4, 4000 HP), Large Stone 100x100 (5, 7000 HP). (Were 56/68/92, which left a gap at the end of every side; then 60/72/96 with 12-stud walls; walls widened to 20 on 2026-12-02.)

## Placing
- Hold a buildable: see-through preview, green or red outline. The preview runs the same check as the server (`Structures.blockedBy`), so red means the server says no too; the build bar says why ("Stone Wall is in the way", "Too far away", "Only a base can go on the water").
- Build bar (top centre): name, X cancel, key hints, status line, and Rotate / - / + buttons for phones. Keys: R rotate, [ ] size (surfaces) or height (bases), X cancel. Reach 36 studs (Config.BuildRange). Nobody builds within 25 studs of spawn.
- Walls and gates on a base or surface snap onto its grid lines, turned to the nearest line (R not needed there). Off a base they snap to the end of a wall or gate you aim near (straight on or round the corner, within 10 studs), else free with R.
- Walls and gates are exactly one cell (20 studs) long and meet end to end: no overlap (they used to phase into each other), no gap. Wall cores are not shrunk along their length. The gate fill fills the whole 6x11 doorway. Wood walls use two copies of the palisade mesh side by side (`meshRow`) so the logs aren't stretched.
- Surfaces (floors and roofs are one piece now, item ids `<tier>_floor`, names "<Tier> Surface"): 1x1 to 4x4 cells (20 to 80 studs), 1x1 by default; a 1x1 or 2x2 uses one item, 3x3 uses 3, 4x4 uses 4 (`Structures.costFor`). HP `hp * max(1, n*n/4)`. They snap to a base's grid, sit on top of walls you aim at (an upper floor or a roof) on the wall's grid, or go flush beside another surface. Old `<tier>_roof` items and saved roofs turn into the same tier's surface (`Items.LEGACY`). Roof recipes removed.
- What blocks: other builds in the piece's box (base dressing never does: CornerTorch, Post, Plinth, Step, Brace). Trees and rocks only block pieces on bare ground, at their foot. Surfaces and anything standing on a build only clash with builds (this was the constant "Something is in the way"). Surfaces may tuck 1.5 studs over a wall's thickness.
- Trees and rocks never grow back inside a base footprint (Harvest.respawnLater removes them).
- Wall/gate placement and restoration allow floor/roof joints to overlap their ends by one surface thickness plus 0.3 studs. This lets replacements fit beneath existing roofs after floors were added; surfaces crossing the middle and other walls still block (`Structures.blockedBy`, shared by preview and server).

## Bases
- One per player. Everything built on your base is saved with it (up to 250 pieces, Config.MaxStructures) and comes back when you place a base again. Up to 120 pieces away from your base, not saved (Config.MaxLooseStructures).
- Height: [ ] picks 0 to 5 steps of 4 studs (`Structures.BASE_LIFT_STEP/MAX`). At 0 it sits on the highest ground under it on an earth (wood) or slate (stone) footing ("Plinth"), not stilts. Raised, or over the sea, it stands on stilts (posts to the ground or sea floor, braces) with steps down on the side facing whoever placed it.
- Bases can go on the sea: just above it (Config.SeaLevel + 1.5) plus the lift. Only bases go on water; everything else goes on the base.
- Broken base: everything on it goes down with it, and every piece still standing is kept in your save (chest contents too, nothing spills) and comes back on your next base (`watchBase`).
- Rebuilding keeps blocked pieces and pieces over the placement limit saved for the next base. Pending pieces count toward the 250-piece building limit; saving and packing never truncate existing survivors. Breaking an individual piece removes only that piece from the next save.
- Base options are on the base's information page (open the base in the bag's craft list; Interact.baseAction, Remotes.BaseAction), shown while that base is placed:
  - Retrieve (with a warning, then 5 seconds standing still with a countdown; moving 1.5 studs, losing health or a fight cancels it, `RETRIEVE_WAIT`): packs the base into your bag and saves everything on it; place it again anywhere to get it all back. Reset (with a warning): destroys everything built on the base, not refunded; chest contents go to your bag; the plate stays. You must be within half the base's width plus 40 studs of it.
  - None work in a fight or within 90 s of any of your builds being hit (`RAID_LOCK`, the `HitAt` attribute set by Harvest.hitStructure).
  - Hitting a build that isn't yours puts you and its owner (if online) in combat (`Combat.buildingHit`).
- When you leave, your pieces are removed (they're in your save).

## Pieces and HP
- Walls 20x24: Wood 300 HP, Stone 900, then by tier `900 * (1 + (rank-2)*0.55)`: Silver 1395, Gold 1890, Sunsteel 2385, Diamond 2880, Amethyst 3375, Obsidian 3870, Lunar 4365.
- Gates: Wood 250, Stone 760, ore gates 0.85x their wall (Silver 1185 to Lunar 3710).
- Surfaces: `220 * (1 + (rank-1)*0.5)` per 2x2.
- Chests: Storage Chest 400 items, 260 HP; ore chests `260 + rank*220` HP and `400 + (rank-2)*150` items. Only the owner (and tribe, unless locked) opens it; contents are saved with the base; breaking spills them.
- Others: Campfire 120 HP, Plant Box 220, Torch 40, Lamp 90, Bed 150, Spike Trap 160, Ladder 120 (22 tall), Tribe Totem 2500.
- Beds are homes: build as many as you like, anywhere you can build. Placing one makes it home. Its "Homes" prompt opens the map to pick which of your beds is home (Travel.useBed); you wake there after dying.
- Ladders aimed at a wall or cliff stand flush against it (turned to the nearest 90 degrees), facing out, with their feet on the ground below (BuildMode).

## Breaking builds
- Only weapons and bows break builds: `Items` sets `class` on every tool ("weapon" for slash swings: swords, clubs, Fang Blade, Soul swords, Reaper's Scythe, Ember Cleaver; "ranged" for bows and crossbows; "harvest" for the rock and harvesters) and `breaksBuilds`. Cave seals use the same rule.
- Take your own walls down by breaking them (there is no Remove button). Your tribe mates' builds never take your hits.

## Using things (Interact.lua)
- One interaction menu: the prompt board over a gate, chest, cart, plant box or trader (Prompts.lua). The separate hover menu and the Remove bar were taken out (2026-12-02, Miles: two menus).
- Clicking wins over proximity: click or tap something you can use (within 18 studs, Config.InteractRange) and it does its main action instead of swinging, whichever prompt is nearest and even past its prompt's reach. If the prompt isn't up, the client sends Remotes.Use and the server runs the same handler (`src/server/Use.lua`: every gate, chest, plant box, cart, raft, bed, trader, board and boss-gate prompt is bound with `Use.bind`). Someone else's gate or chest you can't use still takes the hit. E goes to the thing under the pointer too, and only falls back to the nearest prompt when nothing usable is under it. With several prompts on one model, the one nearest the clicked point is used, and that exact prompt is sent to the server.

## Gates (Building.gateBuilder, setupGate)
- No door model: a frame (two jambs and a header) plus `GateFill`, a wall piece of the gate's own tier filling the doorway.
- E on the GatePrompt (no hold, 12 studs) or a click toggles it instantly: the fill goes invisible, non-solid and unclickable, or comes back. Stays open until someone uses it again. Attributes: Open, DoorClosed.
- Who may use it: owner, plus tribe mates unless locked (Access.canUse). Lock and Unlock prompt only the owner sees (Locks.lua). Lockable: chests, carts, gates, plant boxes.
- Boss gates are different: see [[Animals and bosses]].

Related: [[Tribes and totems]], [[Crafting, smelting and farming]], [[Saving]]
