# Admin

### Combat playback

New cases and Live snapshots show held tools and worn armor for each recorded player. Click the name to change focus and hover for the loadout. Pale timeline ticks are accepted swings or shots. Red ticks are damage. Click a combat log entry to pause at that event. Hit entries show the target, health lost and remaining HP. Shots use the item at launch even if the player equips something else before impact.

FightTape records up to 96 recent events per player, including player hits on animals. The log uses server events and measured HP changes. Arm motion between poses, projectile travel and impact positions are reconstructions. Only tracked players have rigs. Older recordings have no combat metadata.

Files: `src/server/Admin.lua` (chat commands), `src/client/AdminMenu.lua` (the menu).

- Full admin access goes to the assigned Owner (4365579), the game or group owner, and IDs in `ADMINS`. Studio also grants test access. Only explicit assignments in `src/server/StaffRoles.lua` receive public role badges.
- Chat commands start with / (or ;): `/cmds`, `/tp <island|cave|deep|ember|route n|player>`, `/bring`, `/where` (prints your position: use it to report crack spots), `/speed [n]`, `/jump [n]`, `/give <item> [n]` (`/give list`), `/level <n>`, `/shells <n>`, `/heal`, `/day`, `/night`, `/time <h>`, `/erupt`, `/meteor`, `/god`, `/invis`, `/kill`, `/kick`, `/respawn [player]`, `/mob <kind> [n]` (`/mob list`), `/cleardrops`, `/wipe <player|UserId>` (needs "confirm").
- Admin menu: the Admin button or F4. Every island, every command as buttons, free cam, spectating, live player list, admin NPC teleports.
- `/npcpreview` places all 18 NPC roles nearby, six to a row,, with portrait dialogue. They expire after 180 seconds; `/npcpreview clear` removes them immediately. Uses the same avatar/outfit builder as real NPCs.
- From the Studio command bar in Play: `Remotes.AdminRun:FireServer('give id n')` (see [[Workflow]]).

Related: [[Workflow]]

## Review desk
Open Admin > Review or press F6 after entering the game. Admins have access automatically. Add trusted IDs as `[userId] = "Moderator",` in server/StaffRoles.lua for case review and kicks without live admin commands, bans or strike reversals. No moderators are assigned initially. Studio grants admin to all testers and disables enforcement. The server authorizes every request.

- Live lists players in this server. Select one for a snapshot, Spectate to follow, or Save evidence to open a case. Select again to refresh. Spectate depends on character streaming.
- Cases loads up to 60 recent shared incidents plus local fallback records. Search by player, account or case ID, signal or state. Review + means a local incident arrived.
- Replays interpolate 15 R15 body parts from up to 64 observations at roughly 4 Hz. Drag to orbit, scroll to zoom, choose Above or Orbit, click the name to cycle tracked players, or hide land to see through roofs. If the selected player is away, the camera returns to the subject. Map shows the subject's trail. Scrub or step to compare speed, item, ping, state and exemptions. A request does not establish that an action succeeded.
- ReplayScene samples the original server at case creation or Live inspection. It includes up to six closest players within 72 studs during the recording, including recent departures, matched by server sample time. Scenery is static at capture. Terrain uses 4-stud voxel columns and anchored parts use simplified shapes. Moving objects, destroyed structures and changes during the clip cannot be reconstructed. Partial scene marks capture limits. Compressed chunks expire alongside cases after 14 days. Older cases and missing scene chunks fall back to movement evidence.
- Anyone can report with /flag username movement in modern chat. Other categories are combat, items and other. One report per 90 seconds per reporter. No arbitrary chat is stored.
- Watch, Dismiss, Confirm and Reopen update the revision and staff history. Check lag, vehicles, knockback and recent travel. Confirm only after corroboration. A second press within five seconds is needed for enforcement. Kicks require the player in the current server. Only admins can apply a 24-hour universe ban or unban. Enable the experience Ban API before use. The separate suspected-alts option asks Roblox to extend a ban. Account age is context only. No local identity matching or device blocks.
- Shared cases use MemoryStore with 14-day expiry after the last write. Studio and failed writes use up to 100 local records. Refresh before acting. For older restrictions use Creator Dashboard. Keep an appeal channel available.
- Guard.lua limits bursts and rejects non-finite numeric inputs on covered actions. It records repeated rejected reach, impossible displacement, excess speed, unsupported hovering and solid crossings. Only staff can sanction. Register future server teleports with Guard.grace. Review thresholds with real traffic before increasing enforcement.

### Review tools
Drag the wood header to move the desk or use Size for a smaller view. Servers lists current players and up to 100 recent public servers in this place. The roster refreshes every 18 seconds and expires after 60 seconds. Select a remote player and press Join player's server twice to travel. Combat prevents transfer. Private and reserved servers do not publish rosters. Studio only lists local players.

Stats counts confirmations, reversals, pending appeals and active strikes in the loaded queue. A reversal rate cannot establish a moderator's actual error rate. Players use /strikes for up to three recent active strikes and /appeal case-id lag, mistake or other for review. Use Reverse strike to remove a strike after review. Unban remains separate. An in-game appeal is unavailable while a player cannot join.

Check inventory history and verified loot before confirming. Confirmation authorizes 25 Shells per qualifying loss for up to four losses recorded in the previous 120 seconds. Only items actually removed at death and picked up by the credited PvP killer qualify. IgnoreSpace grants and legitimate trades can also produce spikes, so corroborate flags.
