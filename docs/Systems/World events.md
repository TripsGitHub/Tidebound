# World events

Files: `src/server/Events.lua`, `src/shared/Config.lua` (Config.Events), `src/shared/Store.lua` (paid events).

- Eruption: every 15 to 25 minutes (EruptionEvery 900-1500s) Ember Isle rumbles for 20s, then 4 to 6 Obsidian Spires burst out of its slopes. Unmined spires crumble after 300s. The only source of Obsidian.
- Meteor shower: at the start of each night there is a 6% chance (MeteorChance 0.06) of 1 to 2 meteors onto main named islands, leaving Moonstone Clusters that remain until mined (including daytime purchases and across dawn). The only source of Moonstone. (The comment in Events.lua saying "most nights" is out of date.)
- Event nodes are tagged Temporary: breaking them removes them instead of regrowing.
- Test now: chat `/erupt` or `/meteor`, or in the server command bar `require(game.ServerScriptService.Server.Events).erupt()` / `.meteorShower()`.
- Robux events (Store.EVENTS, updated 2026-12-05): Meteor Shower 299, Eruption 199, Server 2x XP 15 min 99. Configured developer product IDs: Meteor Shower 3739977625; Eruption 3739977512; Server 2x XP 3739977750. IDs supplied from Creator Dashboard on 2026-12-05; purchase flow still needs a live test.

Related: [[Items and tiers]], [[Traders and shop]]

- 2026-12-05 landing rule: showers use island-wide node placement on named islands only. Clover remains protected; unnamed islands, offshore rocks (`ring=false`) and the Maw hub are excluded. No landmark/outpost targeting or fallback. If a chosen island is crowded, try other eligible islands. Announcements and minimap labels use the island name.
