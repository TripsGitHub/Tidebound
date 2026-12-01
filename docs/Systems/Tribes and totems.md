# Tribes and totems

Files: `src/server/Tribes.lua`, `src/server/Building.lua` (totem), `src/shared/Structures.lua`, `src/shared/Recipes.lua`.

- Press T: start a tribe (name, colour), invite or request, chief can kick or hand over. Attributes on the player: Tribe, TribeColor, TribeChief.
- Tribe Totem: recipe at level 6 (20 logs, 20 stone, 10 leaves); size 4x11x4, 2500 HP.
- Only the chief can place it, one per tribe (TotemTribe attribute on the model, PlacedAt time).
- Payout every 120s to each online member: `min(12, 1 + floor(age/600))` Shells. Breaking it resets the count.
- Saved with the base; restored only if the owner is still chief and the tribe has no other totem.

Related: [[Progression]], [[Building and gates]]
