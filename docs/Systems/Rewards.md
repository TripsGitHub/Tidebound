# Daily and playtime rewards

Files: `src/server/Rewards.lua` (server clock, validation and payouts), `src/client/Rewards.lua` (panel), `src/shared/Config.lua` (`Config.Rewards`), `src/server/Save.lua` (`rewards` save field).

- Rewards button in the top-left menu, shortcut Y. Quests has its own button, shortcut Q.
- Seven daily claims: 15, 20, 25, 30, 40, 50, 75 Shells. One claim per UTC calendar day; missed days preserve the track. After claim seven, the next day's claim starts at one again.
- Active play milestones: 10/20/30 minutes pay 10/20/30 Shells automatically, once each per UTC day. No manual playtime claim and no bag-space dependency.
- Server checks movement and gameplay activity every 5 seconds. Reading/crafting grace is 120 seconds after activity; start screen, death and unattended joins do not accrue time. Progress caps at 30 minutes.
- Reconnects preserve today's seconds and paid milestones. UTC midnight resets playtime and makes another daily claim available. Daily-track progress stays.
- Claims are disabled while the initial save loads. Payout and claim flag update together without yielding; flags and currency use the same normal save snapshot/session lock. Normal autosave/leave/shutdown durability applies.
- Verified with a Luau harness: loading guard, duplicate daily claims, reconnects, missed days, track wrap, timed payouts and cap, UTC rollover, idle/death and malformed fields. Studio UI/visual playtest remains for Miles.

Related: [[Saving]], [[Quests and guide]], [[Progression]]
