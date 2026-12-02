# Tribes and totems

Files: `src/server/Tribes.lua` (tribes, tribe respawn), `src/client/UI.lua` (tribe panel), `src/client/PlayerList.lua` (tab list), `src/server/Building.lua` (totem builder, placement rules, payouts), `src/server/Main.server.lua` (respawn order), `src/shared/Config.lua` (Totem* tuning), `src/shared/Structures.lua`, `src/shared/Recipes.lua`.

## Tribes (press T)
- Player attributes (read these for the tab list, nameplates and anything tribe-coloured): Tribe (name, filtered), TribeColor (Color3), TribeChief (true for the chief), plus Level. Cleared when the player leaves the tribe.
- TribeState (server to all clients) entry per tribe: name, color, members {id, name, level, chief}, max, open, chief (UserId), island (the tribe's shared island, nil until picked), totem (true while it stands), totemPay (Shells per payout).
- Start a tribe with a name, a colour (12 swatches or R/G/B sliders, any Color3; very dark colours are lifted to value 0.25), a member limit (2 to 8, default 5) and open or invite only. Invite players (30s to accept), ask to join, leave. Open tribes take a joiner straight in; invite-only ones send the chief a request. The chief can kick, hand over the chief role, and change open/invite only and the limit (`settings` action, never below the current count). Tribes last for the server only.
- Tribe window (T), `rebuildTribe` in UI.lua, 700x440, three pages: list (tribe cards left, picked tribe right in a border of its colour, Join / Ask to join / full), create ("Tribe Creation": name, live banner preview, colour, max members, who can join, Back to list / Create tribe), mine (banner, count, open tag, chief settings, totem line if the server sends `totem`, Leave; members with level coins and a crown for the chief, Kick / Chief, then Invite islanders). Banners are drawn with Glyphs.banner (cloth in the tribe colour, swallowtail, the first letter).
- Tab list (PlayerList.lua): grouped by tribe. Each tribe has a header in its colour with a small banner, name and count; members have a colour stripe, a level coin (UIKit.levelBadge: wood under 25, silver 25-49, gold 50-74, red-gold 75+), name (yours gold) and a crown for the chief. No tribe last.
- Tribe mates can't hurt each other and can use each other's builds unless locked.

## Tribe Totem
- Recipe: real level 12 (written 6), costs log 20, stone 20, leaves 10 before the 0.85 multiplier. Structure 4x11x4, 2500 HP. Carved pole of three faces in the tribe colour, wings, banner and a glowing crown.
- Only the tribe chief can place one, and only one per tribe (TotemTribe attribute on the model).
- Pays every Config.TotemPayEvery (120s) to each online member: `min(Config.TotemCap, 1 + floor(age / Config.TotemStep))` Shells, so 1 at first, +1 every 600s it stands, capped at 12. Breaking it resets the count. The payout loop ticks every 5s and keeps per-totem attributes: TotemPay, NextPay (os.time), DisplayName "<Tribe> Totem (+N Shells)" shown on hover ("..., max)" at the cap; "Tribe Totem (no tribe)" when its tribe is gone).
- When a tribe's last member leaves, its totem loses TotemTribe and stops paying, so a new tribe with the same name can't inherit it.
- Members get "Your tribe totem is gone" when it is broken or removed.
- Saved with the chief's base, with its age. Restored only if the owner is still chief and the tribe has no other totem; otherwise kept in the save for later. Tribes last for the server only, so after rejoining the chief must start a tribe again before the totem comes back.

## Respawn (Main.server.lua onCharacterAdded, Tribes.spawnFor)
Order after dying:
1. Your bed, if you slept in one and it still stands.
2. Your tribe totem, if it stands: a clear spot about Config.TotemSpawnRadius (10, give or take 2) from it, level with its foot (within 6 studs), not water, 7 studs of head room; tries 12 directions, else on top of the totem. "You woke up at your tribe totem".
3. No totem: all tribe mates wash up on one shared island. The first mate to need it picks a random WorldBuilder.SpawnSpots island (kept for the server, told to the tribe); mates land within 3 studs of that island's spot. Only past Tribe Path step 5, like the normal random spawn.
4. Otherwise the normal spawn: Clover Island in the guided start, then a random island.

Related: [[Building and gates]], [[Progression]]
