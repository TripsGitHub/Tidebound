# Building and gates

Files: `src/server/Building.lua`, `src/shared/Structures.lua`, `src/shared/Tiers.lua`, `src/shared/Recipes.lua`.

- Place a base plate first; pieces snap to it and are saved with it (Building.export / rebuildOn).
- `blocked()` ignores decoration parts (CornerTorch, CornerTorchHead, Post); walls and gates may overlap another wall's thickness at the ends.
- Tier walls (wood to lunar): plates laid out in rows and columns per piece; stone wall boulders stay inside the ends.
- Gates: frame (jambs and header) plus a GateFill model that is a wall piece of the same tier filling the doorway. E (GatePrompt, no hold) toggles the fill's transparency and collision instantly. Stays open until E again. Access.canUse decides who can.
- Boss gates (Bosses.lua): one prompt on the lock; a Maw Key opens it; free from the lair side.

Related: [[Tribes and totems]], [[World and terrain]]
