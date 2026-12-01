# Models

Files: `assets/models/` (OBJ sets and the Blender scripts in `blender/`, see its README), `src/shared/Meshes.lua` (builds a Model from the MeshParts in ReplicatedStorage.Models), `src/shared/MeshColors.lua` (generated part colours), `src/shared/ItemModels.lua` (held and dropped items), `src/shared/ArmourModels.lua`, `src/shared/RelicFx.lua` (relic lights, particles, trails).

## Sets
- `tidebound_models.obj`: sets 1 to 4 (trees, rocks, animals, bosses, coral, camps, armour and tier tools, bags, the first items).
- `relics.obj`: set 5, the held-back endgame items and the Aqua armour style. See [[Traders and shop]].
- `items6.obj`: set 6, polished everyday items under new `item_*` names: rock (a knapped hand-axe), stone (two river stones with moss), stick (bent branch with a knot, twig and leaves), leaves (three broad leaves with midribs), leather (rolled hide tied with cord), raw and cooked meat (drumsticks with fat bands or grill marks). Preview: `docs/previews/items6.png`.
- ItemModels `ITEM_MESHES` names the mesh per item; `old` is the earlier mesh, used until the new set is imported. With neither in the place, the block builders in ItemModels are used.

## How Studio shows them
- Each MeshPart is named `<model>__<Part>`; a `Bounds` part sets the origin and is not built.
- In Roblox the Blender front (-Y) faces +Z: the relic gem, rune glyph and Aqua chest honeycomb face +Z.
- Material names ending in `Glow` become Neon, `Gem` clear glass (Meshes.lua).
- The command bar caches modules: clone ReplicatedStorage.Shared before requiring ItemModels to preview new meshes (see [[Workflow]]).

## Review (model polish pass, 2026-12-01)
- Rendered every mesh in `tidebound_models.obj` as a contact sheet and checked each.
- Reworked so far: rock, stone, stick, leaves, leather, raw meat, cooked meat (set 6). Imported and checked in Studio, published in v168.
- Coconut and berries in game are the detailed block builders in ItemModels (hairy nut with three eyes; three speckled berries with a leaf), not the rough set 2 meshes, so they were kept.
- Armour sets, bags, tier tools, creatures, bosses, trees and coral on the contact sheet read cleanly and were kept.
