# Tribes and totems

Files: `src/server/Tribes.lua`, `src/client/UI.lua` (tribe panel), `src/server/Building.lua` (totem builder, placement rules, payouts), `src/shared/Structures.lua`, `src/shared/Recipes.lua`.

## Tribes (press T)
- Start a tribe with a name and colour, invite players (30s to accept), ask to join, leave. The chief can kick or hand over the chief role. Max 8 members. Tribes last for the server only.
- Player attributes: Tribe (name), TribeColor, TribeChief (true for the chief).
- Tribe mates can't hurt each other and can use each other's builds unless locked.

## Tribe Totem
- Recipe: real level 12 (written 6), costs log 20, stone 20, leaves 10 before the 0.85 multiplier. Structure 4x11x4, 2500 HP. Carved pole of three faces in the tribe colour, wings, banner and a glowing crown.
- Only the tribe chief can place one, and only one per tribe (TotemTribe attribute on the model).
- Pays every 120s to each online member: `min(12, 1 + floor(age / 600))` Shells, so 1 at first, +1 every 10 minutes it stands, capped at 12. Breaking it resets the count.
- Saved with the chief's base, with its age. Restored only if the owner is still chief and the tribe has no other totem; otherwise kept in the save for later.

Related: [[Building and gates]], [[Progression]]
