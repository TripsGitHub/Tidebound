# Models

Files: `assets/models/` (OBJ sets and the Blender scripts in `blender/`, see its README), `src/shared/Meshes.lua` (builds a Model from the MeshParts in ReplicatedStorage.Models), `src/shared/MeshColors.lua` (generated part colours), `src/shared/ItemModels.lua` (held and dropped items), `src/shared/ArmourModels.lua`, `src/shared/RelicFx.lua` (relic lights, particles, trails).

## Sets

- 2026-12-05 shield update (`ItemModels.lua`): replaced 20 stacked rectangular strips with continuous shallow oval sphere meshes for the rim and inset wooden face. Smaller flattened accent boss and rounded rivets; all tier colors and the forearm pivot remain. Applies to held shields, dropped models and inventory previews without a mesh upload. Syntax checked; owner visual playtest pending.
NPCs keep ordinary Roblox R15 avatars. `src/server/NpcOutfits.lua` adds original welded role wearables for all 18 named roles: hats/hoods, satchels/packs, aprons, goggles, headlamps, tools, shoulder guards and clasps. They sit in a plain `RoleOutfit` Model welded to the body (an `Accessory` gets taken over by the Humanoid and never showed). These are code-built wearables, not imported UGC or replacement bodies. Existing hair/face selections remain; avatar creation retries with a default description if catalog assets fail. NPC bodies and wearables do not obstruct players. Preview six actual outfits and portraits with `/npcpreview`; `/npcpreview clear` removes them (also expire after 180 seconds). Generated outfit sheets are concepts, not Studio captures.

- `tidebound_models.obj`: sets 1 to 4 (trees, rocks, animals, bosses, coral, camps, armour and tier tools, bags, the first items).
- `relics.obj`: set 5, the held-back endgame items and the Aqua armour style. See [[Traders and shop]].
- `items6.obj`: set 6, polished everyday items under new `item_*` names: rock (a knapped hand-axe), stone (two river stones with moss), stick (bent branch with a knot, twig and leaves), leaves (three broad leaves with midribs), leather (rolled hide tied with cord), raw and cooked meat (drumsticks with fat bands or grill marks). Preview: `docs/previews/items6.png`.
- `items7.obj`: set 7 (`blender/set7.py`), smooth glossy food and crops in the Island Tribes style (rounded, smooth shaded, with UVs): berries, coconut, banana, mango, sunfruit, watermelon, carrot, potato, baked potato, mushroom and roast mushroom, raw and cooked fish, fruit salad, banana bread, the three seed piles, the four slimes and the torch (`item_*`). Preview: `docs/previews/items7.png`.
- `landmarks8.obj`: set 8 (`blender/set8.py`), landmark pieces for Landmarks.lua: `lm_standing_stone` (Standing Stones, Tide Stones), `lm_well_stone` (Old Well ring), `lm_ice_spire` (Ice Crown), `lm_toadstool` (Toadstool Sink, cap recoloured green or purple), `lm_column` and `lm_column_broken` (Sunken Temple), `lm_bark` (Hollow Stump wall, concave side to the ring centre), `lm_pillar` (Maw Shrine, own dark foot). `piece()` in Landmarks.lua fits each to the block it replaces (same Size and CFrame) and keeps the block if the mesh is missing. Preview: `docs/previews/landmarks8.png`.
- ItemModels `ITEM_MESHES` names the mesh per item; `old` is the earlier mesh, used until the new set is imported. With neither in the place, the block builders in ItemModels are used.

## Set 9: NPC role gear (imported 2026-12-02, 84 MeshParts in ReplicatedStorage.Models)
- `gear9.obj` (`blender/set9.py`): 20 soft, sculpted wearables for the blocky R15 NPCs: flat cap, straw hat, wide hat, hood, goggles, miner helmet, scarf, satchel, scroll, belt, bib apron, leather apron, hammer, diving tank, rope coil, wicker basket, backpack, quiver, cape, mantle. Each is centred on its body part with a Bounds box (like armour), so NpcOutfits fits it to the NPC's part size. Roles: `Main`, `Gem`, `Lens`, `Pocket` are recoloured per NPC (`NpcOutfits.GEAR`). Preview: `docs/previews/gear9.png`, `gear9-back.png`.
- Import: Home > Import `assets/models/gear9.obj` (Scale Unit: Stud, Anchored), move its MeshParts into ReplicatedStorage.Models, save. Until then NPCs keep the old block gear.

## How Studio shows them
- Each MeshPart is named `<model>__<Part>`; a `Bounds` part sets the origin and is not built.
- In Roblox the Blender front (-Y) faces +Z: the relic gem, rune glyph and Aqua chest honeycomb face +Z.
- Material names ending in `Glow` become Neon, `Gem` clear glass, `Marble` the Marble material with Reflectance 0.06 (polished fruit skin), `Gloss` SmoothPlastic with Reflectance 0.12 (wet shine), `Goo` glass at 0.18 transparency (slimes) (Meshes.lua).
- The command bar caches modules: clone ReplicatedStorage.Shared before requiring ItemModels to preview new meshes (see [[Workflow]]).

## Review (model polish pass, 2026-12-01)
- Rendered every mesh in `tidebound_models.obj` as a contact sheet and checked each.
- Reworked so far: rock, stone, stick, leaves, leather, raw meat, cooked meat (set 6). Imported and checked in Studio, published in v168.
- Coconut and berries in game are the detailed block builders in ItemModels (hairy nut with three eyes; three speckled berries with a leaf), not the rough set 2 meshes, so they were kept.
- Armour sets, bags, tier tools, creatures, bosses, trees and coral on the contact sheet read cleanly and were kept.

## Set 7 and 8 import (2026-12-02, not imported yet)
- Home > Import `assets/models/items7.obj`, then `assets/models/landmarks8.obj` (Scale Unit: Stud, Anchored). Move their MeshParts into ReplicatedStorage.Models and save. Until then the game keeps the block builders.
- Check in Play: food in the bag and on the ground (the Marble skin should look polished, not stony; if too pale, lower Reflectance or switch a role to `Gloss` in set7.py), torch in hand, each landmark on its island (Admin teleports).

## 2026-12-13
Wild patches use the same imported carrot, watermelon and potato meshes as drops, with procedural fallbacks. The armor front is local -Z in both the inventory and on the rig. Diving masks and pearl helms use the same lens, rim and strap geometry when worn and dropped.

Wild patches use ellipsoid soil and leaf meshes. Unsupported crops are removed on settle. Armor is sized from visible bounds with fitted leg lining. Ambient cages have domed brass ribs and a tagged perch for the local Wildlife songbird.

Armor uses solid chest, sleeve, cuff and crown backing beneath the curved meshes. Avatar.hideUnder clears classic shirt and pants templates by slot and restores them on removal, including when the outfit finishes loading after armor.
