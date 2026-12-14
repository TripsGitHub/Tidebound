# Admin

Files: `src/server/Admin.lua` (chat commands), `src/client/AdminMenu.lua` (the menu).

- Who: everyone in a Studio playtest; in live servers only the game's owner (or group owner) and UserIds in `ADMINS`. Miles wants it creator-only.
- Chat commands start with / (or ;): `/cmds`, `/tp <island|cave|deep|ember|route n|player>`, `/bring`, `/where` (prints your position: use it to report crack spots), `/speed [n]`, `/jump [n]`, `/give <item> [n]` (`/give list`), `/level <n>`, `/shells <n>`, `/heal`, `/day`, `/night`, `/time <h>`, `/erupt`, `/meteor`, `/god`, `/invis`, `/kill`, `/kick`, `/respawn [player]`, `/mob <kind> [n]` (`/mob list`), `/cleardrops`, `/wipe <player|UserId>` (needs "confirm").
- Admin menu: the Admin button or F4. Every island, every command as buttons, free cam, spectating, live player list, admin NPC teleports.
- `/npcpreview` places all 18 NPC roles nearby, six to a row,, with portrait dialogue. They expire after 180 seconds; `/npcpreview clear` removes them immediately. Uses the same avatar/outfit builder as real NPCs.
- From the Studio command bar in Play: `Remotes.AdminRun:FireServer('give id n')` (see [[Workflow]]).

Related: [[Workflow]]

## Review desk
Open Review or F6 after entering the game. Admins have access automatically. Add trusted user IDs to reviewers in server/Moderation.lua for case review and kicks without admin commands. Studio grants admin to all testers and disables enforcement. The server authorizes every request.

- Live lists players in this server. Select one for a snapshot, Spectate to follow, or Save evidence to open a case. Select again to refresh. Spectate depends on character streaming.
- Cases loads up to 60 recent shared incidents plus local fallback records. Search by player, account or case ID, signal or state. Review + means a local incident arrived.
- A replay is a top-down position trace of up to 64 server observations at roughly 4 Hz, ending at capture. Select a point on the timeline, step, or replay. Check vertical speed, held item, action, ping, state and exemptions. This is not video. A request does not establish that an action succeeded.
- Anyone can report with /flag username movement in modern chat. Other categories are combat, items and other. One report per 90 seconds per reporter. No arbitrary chat is stored.
- Watch, Dismiss, Confirm and Reopen update the revision and staff history. Check lag, vehicles, knockback and recent travel. Confirm only after corroboration. A second press within five seconds is needed for enforcement. Kicks require the player in the current server. Only admins can apply a 24-hour universe ban or unban. Enable the experience Ban API before use. The separate suspected-alts option asks Roblox to extend a ban. Account age is context only. No local identity matching or device blocks.
- Shared cases use MemoryStore with 14-day expiry after the last write. Studio and failed writes use up to 100 local records. Refresh before acting. For older restrictions use Creator Dashboard. Keep an appeal channel available.
- Guard.lua limits bursts and rejects non-finite numeric inputs on covered actions. It records repeated rejected reach, impossible displacement, excess speed, unsupported hovering and solid crossings. Only staff can sanction. Register future server teleports with Guard.grace. Review thresholds with real traffic before increasing enforcement.
