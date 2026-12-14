# Performance and loading

Files: `default.project.json` (streaming settings), `src/server/WorldBake.lua` (bake and extras), `src/server/WorldBuilder.lua` (build stages, SpawnReady, NPC rigs), `src/server/Minimap.lua`, `src/server/SeaFloor.lua`, `src/client/Loading.client.lua`, `src/client/Settings.lua`, `src/client/Culling.lua`.

## Measured 2026-12-02 (Studio Play, Miles's PC, before these changes)
- Workspace held 265,054 instances: 210,462 parts, 5,138 lights, 2,229 particle emitters/fires/smoke.
- By folder: Nodes 136,390 (Banana palms alone 64,411 for 187 plants, 344 each), Seabed 74,481 (sea grass 24,426, seaweed 20,238, fish 15,626), CaveLights 25,631, Animals 8,062, Decor 5,464, Ambient 2,398, Camps 2,339, Grottos 2,061, Structures 1,611.
- StreamingEnabled was OFF: every player downloaded all of that plus the whole terrain before the game counted as loaded, and every part the server built during the first minute was sent to everyone too. This was most of the 2 minute join on a new server, and why phones ran poorly (the whole map sat in their memory).
- Server build (workspace attribute `BuildTimes`, total 54.9 s): islands 0.4, forests 6.9, caves 1.2, sea floor 11.4, grottos 3.6, lava 0.1, cave dressing 2.2, landmarks and camps under 1, scenes 9.1, map 14.9, animals 0.3, settle 4.4. Live servers are slower than this PC.

## What changed (2026-12-02)
- Streaming ON: `StreamingEnabled` true, `StreamingTargetRadius` 2048, `StreamingMinRadius` 128, `StreamingIntegrityMode` MinimumRadiusPause (in `default.project.json`; set the same in Studio, see [[Workflow]]). Players only receive what is round them; Roblox lowers the radius by itself on low-memory phones. MinimumRadiusPause holds a player still for a moment after a teleport until the ground has arrived, so nobody falls through.
- Streaming rules for code: Folders and Model shells (Default mode) are sent on join, their parts stream in. Never assume a far part exists on the client. Wandering traders are `Persistent` (the big map pins them from anywhere). Sea-floor decor models (coral, kelp, sea grass, starfish, reef meshes) and fish schools are `Atomic` (sent whole, only when near). Low detail now also applies to decor that streams in later (Settings.lua).
- Players are let in (`SpawnReady`) as soon as Clover Island's trees and rocks are grown, not after every island's.
- Bake extras (`WorldBake.extra` / `WorldBake.bakeExtras`): the minimap's land picture (`MapLand`) and the sea-floor dressing (`Seabed`) only read the baked terrain, so they are made once in Studio and kept in `ServerStorage.WorldBake.Extras` (attribute Version = `WorldBake.VERSION`). A server copies them (about 26 s of the build saved on this PC). With no extras for the current version, the server makes them itself as before. `bakeInStudio` now makes them at the end of every rebake.
- NPC rigs: `Players:CreateHumanoidModelFromDescription` waits on Roblox's asset servers, so each hair and face pair is made once and cloned and recoloured after that (WorldBuilder `npcRig`).
- Client waits for the Wanderers folder raised to 600 s (Minimap, Main), since players are in long before the scenes stage makes it.

## Loading screen (2026-12-02, after Miles said it finished too early)
- With streaming the old screen let you through as soon as Clover was grown, so the start screen stuttered while the server kept building and the map kept arriving, and pressing Play early dropped you on Clover Island before your totem or wash-up spots existed.
- Loading.client.lua shows server progress, warms island views, then checks frame stability. See the Voyage timings below.
- Play now queues entry immediately and bypasses the intro, title and optional island warm-up. The server signals PlayReady after player initialization. Clover entries can use SpawnReady, while bed, tribe and later spawns wait for WorldReady.
- Main.server.lua `spawnWhenReady`: Play (or the 900 s menu timeout) only spawns you once `WorldReady` is set (3 min cap), so an early Play or Skip still wakes you at your bed, totem or a spawn spot. The after-Play screen says "The islands are still forming.." meanwhile.
- Teleports on spawn (bed, totem, spawn spots) call `RequestStreamAroundAsync` first so the ground is there.

## Still heavy (ideas, not done)
- Banana palms: 344 instances each (BananaPlant.lua). Fewer leaf pieces would cut 50k+ instances on the server.
- Animals are moved by the server with PivotTo at 15 Hz, which replicates every part of every animal near a player.
- Forests (6.9 s) and scenes (9.1 s) are still built live on each server.

Related: [[World and terrain]], [[Mobile]], [[Workflow]]

Loading keeps the island art and sun. The stage and percent are above a slim progress track, with Skip in the upper right.

Voyage preloads avatar templates and streams upcoming island views. After SpawnReady, the server signals IslandGrowthReady and IslandTerrainReady. The loader overlaps HUD and island preparation with world building, sharing a 24-second timeout across the two signals. WorldReady still gates non-starter spawns. The cadence check accepts steady low frame rates and caps at three seconds. Skip loading bypasses these waits. Audio and the opening locations warm up behind the loading card. Distant shots check tree counts and terrain coverage, falling back to nearby views. Local fog masks streaming edges until Play restores the atmosphere and camera.

After forest growth, mobile touch devices without keyboards and low-detail clients request three nearby regions. Other clients also request Frost. Allow up to four seconds to check loaded terrain and vegetation, fetch sample assets per node type and render both ends of qualified pans behind the card. The render callback only checks cached live parts. The tour omits incomplete islands and uses the beach if none qualify. After a skipped load or eviction, the title retries off the render path. Streaming can still evict scenery on constrained devices.

WorldBuilder.populate uses a per-island grid of 36-stud cells for spacing queries. Each candidate still uses full 3D distance in the relevant cells. Small clusters use the original list.

Loading rechecks island availability after IslandTerrainReady and allows up to three seconds for retries behind the card. A late stream no longer forces the same beach view on every cut.

The island dissolve reuses the existing cover with one gradient. Compact mode reduces camera travel, omits bank and allows a wider covered interval. The first frame after a late island cut stays covered without extending the audio clock.
