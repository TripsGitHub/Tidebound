# Tribes and totems

Files: `src/server/Tribes.lua`, `src/client/UI.lua` (tribe panel), `src/server/Building.lua` (totem builder, placement rules, payouts), `src/shared/Structures.lua`, `src/shared/Recipes.lua`.

## Tribes (press T)
- Start a tribe with a name, a colour (12 swatches or R/G/B sliders, any Color3; very dark colours are lifted to value 0.25), a member limit (2 to 8, default 5) and open or invite only. Invite players (30s to accept), ask to join, leave. Open tribes take a joiner straight in; invite-only ones send the chief a request. The chief can kick, hand over the chief role, and change open/invite only and the limit (`settings` action, never below the current count). Tribes last for the server only.
- Tribe window (T), `rebuildTribe` in UI.lua, 700x440, three pages: list (tribe cards left, picked tribe right in a border of its colour, Join / Ask to join / full), create ("Tribe Creation": name, live banner preview, colour, max members, who can join, Back to list / Create tribe), mine (banner, count, open tag, chief settings, totem line if the server sends `totem`, Leave; members with level coins and a crown for the chief, Kick / Chief, then Invite islanders). Banners are drawn with Glyphs.banner (cloth in the tribe colour, swallowtail, the first letter).
- Tab list (PlayerList.lua): grouped by tribe. Each tribe has a header in its colour with a small banner, name and count; members have a colour stripe, a level coin (UIKit.levelBadge: wood under 25, silver 25-49, gold 50-74, red-gold 75+), name (yours gold) and a crown for the chief. No tribe last.
- Player attributes: Tribe (name), TribeColor, TribeChief (true for the chief).
- Tribe mates can't hurt each other and can use each other's builds unless locked.

## Tribe Totem
- Recipe: real level 12 (written 6), costs log 20, stone 20, leaves 10 before the 0.85 multiplier. Structure 4x11x4, 2500 HP. Carved pole of three faces in the tribe colour, wings, banner and a glowing crown.
- Only the tribe chief can place one, and only one per tribe (TotemTribe attribute on the model).
- Pays every 120s to each online member: `min(12, 1 + floor(age / 600))` Shells, so 1 at first, +1 every 10 minutes it stands, capped at 12. Breaking it resets the count.
- Saved with the chief's base, with its age. Restored only if the owner is still chief and the tribe has no other totem; otherwise kept in the save for later.

Related: [[Building and gates]], [[Progression]]
