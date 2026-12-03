# Admin

Files: `src/server/Admin.lua` (chat commands), `src/client/AdminMenu.lua` (the menu).

- Who: everyone in a Studio playtest; in live servers only the game's owner (or group owner) and UserIds in `ADMINS`. Miles wants it creator-only.
- Chat commands start with / (or ;): `/cmds`, `/tp <island|cave|deep|ember|route n|player>`, `/bring`, `/where` (prints your position: use it to report crack spots), `/speed [n]`, `/jump [n]`, `/give <item> [n]` (`/give list`), `/level <n>`, `/shells <n>`, `/heal`, `/day`, `/night`, `/time <h>`, `/erupt`, `/meteor`, `/god`, `/invis`, `/kill`, `/kick`, `/respawn [player]`, `/mob <kind> [n]` (`/mob list`), `/cleardrops`, `/wipe <player|UserId>` (needs "confirm").
- Admin menu: the Admin button or F4. Every island, every command as buttons, free cam, spectating, live player list, admin NPC teleports.
- `/npcpreview` places Quest Master, Farmer, Blacksmith, Pearl Diver, Curio Dealer and Reaper outfit previews nearby, with portrait dialogue. They expire after 180 seconds; `/npcpreview clear` removes them immediately. Uses the same avatar/outfit builder as real NPCs.
- From the Studio command bar in Play: `Remotes.AdminRun:FireServer('give id n')` (see [[Workflow]]).

Related: [[Workflow]]
