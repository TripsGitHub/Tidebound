# Daily and playtime rewards

Files: `src/server/Rewards.lua` (server clock, validation and payouts), `src/client/Rewards.lua` (panel), `src/shared/Config.lua` (`Config.Rewards`), `src/server/Save.lua` (`rewards` save field).

- Rewards button in the top-left menu, shortcut Y. Quests has its own button, shortcut Q.
- Panel: two tabs, Daily (seven day tiles plus a big "today" card with Claim or a countdown) and Playtime (today's active-play bar with notches, three milestone cards with Claim, progress or a Claimed stamp). Built per tab/state change and kept live by a ticker, so 5 s syncs never rebuild it mid-animation. Red count dots on the Rewards menu tile and on each tab show what's claimable.
- Claim feedback (client `celebrate`): tile pop and stamp slam, white flash, turning gold rays, burst ring, 26 falling sparks, "+N Shells" punch-in, shells fly in an arc into the Shells counter with rising coin ticks (the counter holds via `Rewards.shellsHeldFor()` until they land), and a bonus item pops out big, wobbles, then drops into the Inventory button. Sounds: `RewardClaim`, `RewardCoin`, `RewardItem` in Sounds.lua.
- Seven daily claims: 15, 20, 25, 30, 40, 50, 75 Shells; day 7 also gives a Supply Crate (`Config.Rewards.DailyItems`). One claim per UTC calendar day; missed days preserve the track. After claim seven, the next day's claim starts at one again.
- Active play milestones: 10/20/30 minutes give 10/20/30 Shells (30 min also a Supply Crate), claimed by hand with `RewardRequest("playtime", i)`. A notice says when one is ready. Anything reached but unclaimed at UTC midnight (or found in an older save) goes to `owed` and is paid automatically. Bonus items ignore bag space.
- Server checks movement and gameplay activity every 5 seconds. Reading/crafting grace is 120 seconds after activity; start screen, death and unattended joins do not accrue time. Progress caps at 30 minutes.
- Reconnects preserve today's seconds and paid milestones. UTC midnight resets playtime and makes another daily claim available. Daily-track progress stays.
- Claims are disabled while the initial save loads. Payout and claim flag update together without yielding; flags and currency use the same normal save snapshot/session lock. Normal autosave/leave/shutdown durability applies.
- Verified with a Luau harness: loading guard, duplicate daily claims, reconnects, missed days, track wrap, timed payouts and cap, UTC rollover, idle/death and malformed fields. Studio UI/visual playtest remains for Miles.

Related: [[Saving]], [[Quests and guide]], [[Progression]]
