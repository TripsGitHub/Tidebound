# Saving

The title changelog records the highest opened UpdateNotes.number as readUpdate in the normal profile snapshot. ReadUpdate accepts only the current release number after DataLoaded. Increment the number for each release. Studio shop tests and servers without saving cannot remember views across visits.

- 2026-12-05: Load progression before inventory, allowing equipment to be checked against the restored level. Over-level saved equipment is retained as inventory but not held/worn.

- 2026-12-05: Commerce state (Shell unlocks, starter grant flag, receipt IDs) now participates in save snapshots and loading. Studio shop tests skip live player load/lock/save entirely, including autosaves and leaving; test inventory and progress are discarded when Play stops.

Files: `src/server/Save.lua`, `src/server/Building.lua` (Building.export / load / rebuildOn), `src/server/Chests.lua`, `src/server/Farming.lua`, `src/client/Settings.lua`.

- DataStore `TideboundPlayers_v1` (save format VERSION 1). Saves the bag, worn armour, held item, level, XP, Shells, quest progress and claimed rewards, settings, and the base.
- Loads on join before the player can act. Autosaves every 120s, on leave, and on server shutdown. Retries 4 times with a growing wait.
- Session lock stops two servers writing one player; a lock older than 300s is treated as dead.
- If loading fails, that session is not saved (so a hiccup can't wipe progress) and the player is told.
- Base: every piece on your base (up to 250) with position, rotation, surface size (`t`), HP, lock, chest and plant box contents, totem age. On rejoin you're told to craft and place a base to bring them back; pieces that don't fit or can't be restored yet stay in the save. A broken or retrieved base keeps everything that was standing on it in the save the same way.
- Admin `/wipe <player|UserId>` resets a save for good (asks for "confirm").
- `rewards`: seven-claim daily-track position and last UTC claim day, plus today's active seconds and paid playtime milestones. Saved with Shells in the same snapshot; old saves initialize empty. See [[Rewards]].
- Restore collisions and the placement limit never discard saved builds: unrestored pieces remain pending, with their contents and attributes, and count toward new-placement capacity. Export and packing preserve all existing entries instead of truncating survivors at 250.
- Studio: needs "Enable Studio Access to API Services" or nothing saves.

Related: [[Building and gates]], [[Admin]]
- `mapNotes`: your map notes, "x;z;text|..." (filtered), see [[Map]].

Restitution credits are keyed by loss ID, valid for 30 days and delivered on notification or profile load. Receipts travel with the saved Shell balance. The system stores awards separately from the case queue. Studio uses a local test inbox.
