# Models

Low-poly models for Tidebound, generated with Blender's Python API (`blender/`).
Sizes are in studs, scaled against a 5.5-stud Roblox player. Each model is split
into one object per colour (e.g. `Trunk`, `Leaves1`) so the game can colour and tint them.

## Importing into Studio
1. Home tab > Import, pick `tidebound_models.obj`. Each part comes in as its own MeshPart
   named `<model>__<Part>` (the OBJ has one group per part).
2. Scale Unit: Stud. Tick Anchored.
3. Rename the imported model to `Models` and move it to ReplicatedStorage (next to Shared,
   not inside it, since Rojo manages Shared). Save the place.

The game builds every model from those parts (`src/shared/Meshes.lua`) and colours them
from `src/shared/MeshColors.lua`. If the folder is missing it falls back to block models.

After changing a model: re-run `blender/combine.py`, then `python3 assets/models/blender/colors.py`
from the repo root, and re-import.

## Rebuilding
`pip install bpy`, then `python3 blender/set1.py` (trees, rocks, club) or
`python3 blender/set2.py world|items` (boar, building pieces, campfire, slime pool, dropped items),
`python3 blender/set3.py` (armour, swords, harvesters and bags; `PREVIEW=1` also renders the sheets
in `docs/previews/armour/`).

## Armour and tiered tools (set 3)
Armour, swords and harvesters come in four styles: wood, stone, metal and crystal. All ten tiers
(`src/shared/Tiers.lua`) reuse their style's meshes, and the game recolours each part by its name:
`Plate`, `Trim`, `Accent`, `Strap` (and `Handle`, which stays wood).

These models have an invisible `Bounds` part centred on their origin. `Meshes.build` measures
from it and leaves it out:
- Armour pieces are centred on the body part they're worn on, and modelled for the R15 sizes in
  `src/shared/ArmourModels.lua`, so they stretch to fit any R15 avatar.
- Swords and harvesters have the grip at the origin. Bags are centred.

## Creatures, bosses and props (set 4)
`python3 blender/set4.py` (`PREVIEW=1` also renders `docs/previews/set4.png`): wolf, goat, crab,
turtle, cave crawler, cinder beetle, bog slime, the three bosses, Skull Rock, the big sign and the
tent. Creature parts are named by what the game animates (`Leg`, `Arm`, `Fist`, `Claw`,
`Mandible`, `Head`, `Snout`, `Eye`, `Ear`, `Horn`, `Tail`); a part that shares a role with a
different colour gets the colour added (`EyeEyeDark`) and still animates by its first word.

## Relics (set 5)
`python3 blender/set5.py` (`PREVIEW=1` also renders `/tmp/models/relics.png`, copied to `docs/previews/relics.png`),
then `python3 blender/combine5.py` writes `/tmp/models/relics.obj`; copy it and its `.mtl` to `assets/models/` and run
`python3 assets/models/blender/colors.py` (it reads both OBJ files). The held-back endgame items (see `src/shared/Release.lua`):
the Reaper's soul swords and scythe, the Blacksmith's Ember Cleaver, Fang Blade, Titan and Golem Harvesters and Warden Pack,
the three Aqua materials, and the Aqua (tidecaller) armour and harvester as their own style `aqua` (Tiers `meshStyle`).
Relic part materials ending in `Glow` become Neon in the game, `Gem` clear glass (Meshes.lua).
Import `relics.obj` on its own (Home > Import), then move its MeshParts into ReplicatedStorage.Models.
Until it is imported the game keeps the old block models.

## Everyday items (set 6)
`python3 blender/set6.py` (`PREVIEW=1` renders `/tmp/models/items6.png`, copied to `docs/previews/items6.png`), then
`SRC=/tmp/models/out6 DEST=/tmp/models/items6.obj python3 blender/combine5.py`; copy `items6.obj` and `.mtl` here and run
`colors.py` (it reads all three OBJ files). Polished replacements for the rough set 1 and 2 items, under new names so the
old meshes stay: `item_rock` (a knapped hand-axe), `item_stone` (two river stones with moss), `item_stick` (a bent branch
with a knot, a forked twig and leaves), `item_leaves` (three broad leaves with midribs), `item_leather` (a rolled hide
tied with cord), `item_raw_meat` and `item_cooked_meat` (drumsticks: fat bands or grill marks). ItemModels uses them and
falls back to the old mesh (`old`) until `items6.obj` is imported (Home > Import, then move its MeshParts into
ReplicatedStorage.Models).
