# History

2026-12-13 - Added Owner and Moderator assignments and labeled staff icons to the Islanders tab list. Assigned Owner to 4365579.

2026-12-13 - Version 1.0 adds a first-view changelog and combat replays with gear changes, attack motion, projectile paths and damage events.

2026-12-13 - Added terrain, anchored scenery, nearby player playback and camera controls to moderation replays. Matched Review to the Admin UI.

2026-12-13 - Added 3D ghost playback, inventory reconciliation, verified loss compensation, strikes, appeals, review statistics and public-server navigation to Admin.

2026-12-13 - Added Play now, server movement and action flags, player reports and a staff review desk with replays and case history.

2026-12-13 - Smoothed island transitions with timed mist, compact camera moves and staggered survivor poses.

2026-12-13 - Fixed repeating island shots on cold joins and enlarged Skip Cutscene.

2026-12-13 - Overlapped island preparation with world building, indexed forest placement and animated the lightning strike that wrecks the raft.

2026-12-13 - Warmed island camera views behind the loading card, moved streaming and terrain checks off the cinematic render path and added a fallback tour.

2026-12-13 - Scored the first voyage and shore reveal, restored skip, added world and frame settling, and made the logo ring and recoil on every click.

2026-12-13 - Shortened the first voyage, grounded avatar poses, checked island streaming and restored HUD colors to the title.

2026-12-13 - Added the first voyage, replay and skip, island title tour, steel logo effects and timed XP announcements and badges.

- 2026-12-13 Closed armor gaps, restored the flooded routes to all three grotto traders and added a two-hand third-person crossbow pose.

- 2026-12-13 Fitted armor, retained bags on death, grounded crops, animated cage birds, restored cave approaches, capped food healing, tagged boss combat and cleaned up loading.

- 2026-12-13 Updated wild crops, armor, diving gear, first-person actions, water and impact effects, physical dragging, death drops, combat travel and the respawn map.

- 2026-12-13 Smoothed first-person tool swaps and added landing response, strafe lean and swing trails. See [[Animation]].

- 2026-12-13 Added first-person hands, action timing, impact dust and adjustable distance blur. See [[Animation]].

- 2026-12-05: Added server-enforced gear requirements allowing one material tier early, inventory level labels, save/level-reset checks, and level-1 Lucky Starter exception. Verified all item boundaries and equip/save enforcement.

- 2026-12-05: Meteor showers now target main named islands instead of landmarks/outposts. Clover, unnamed islets, offshore rocks and the Maw hub are excluded; crowded-island retries stay within the eligible island list.

- 2026-12-05: Fixed daytime meteor purchases immediately deleting their Moonstone ore. Clusters and minimap markers now survive dawn and remain until mined; pins track the landed position. Synced Studio v181.

- 2026-12-05: Polished purchase cards with themed accents, larger reward text/icons, safe image fallback, centered animation, fading dismissal and a Continue button; synced to Studio save v180.

- 2026-12-05: Added server-confirmed purchase reward cards, icon bursts and reward sounds for all shop purchases, plus active-perk indicators in the shop.

- 2026-12-05: Fixed shop lifecycle initialization and commerce persistence; added isolated free Studio purchase testing and the missing Island Selector respawn picker. Live purchase checks remain in place.

- 2026-12-05: Rebuilt every tier's shield with smooth curved surfaces instead of stepped block rows, plus a flatter accent boss and rounded rivets. Preserved attachment orientation; see [[Models]].

- 2026-12-05: Added personal 2x XP pass ID 2111175748 and changed Starter Pack to the confirmed 199 Robux. All five passes and three world events now have purchase IDs.

- 2026-12-05: Configured four gamepass IDs and three world-event product IDs from Miles's Dashboard screenshots. Personal 2x XP ID remains pending; Starter Pack Dashboard price is 199 versus catalog 259, awaiting confirmation.

- 2026-12-05: Matched the Shop to shared UIKit tan panels, text, buttons and close placement; reduced header space on short screens. Added themed shop icons, documented five gamepasses and updated world-event catalog prices. Robux IDs still need configuration.

Newest first. Dates are Miles's time (America/Chicago). Full detail: `git log` on `feature/volcano` (277+ commits since 2026-11-25).

## Published versions
- v170 (2026-12-01 11:05): animation pass (bow draw, bag shrug).
- v168 (2026-12-01 10:57): set 6 everyday item meshes imported (items6.obj into ReplicatedStorage.Models).
- v167 (2026-12-01 10:51): bake 16 rebuilt with grounded NPCs; held-back lock and cryptic traders, big map with pings and notes, relic meshes and effects.
- 2026-12-01 07:15: bake 16 (caves 2 of 33,930 path samples solid, was 204; sliver fill 1,165,395 voxels), slower healing and drowning, trader rework. No errors in a Play test.
- v150 (2026-12-01 00:08): round 6, instant gates, hit-snap fix, totem fixes, Codex fixes, bake 15.
- v142 and v143 (2026-11-30): crack fill (bake 14), boss gate prompt, base corner walls. v143 had the forcefield gate, since replaced.

## 2026-12-03
- Trader Make button fixed: Main.client never passed `onCraft` to `UI.init`, so every press threw "Client.UI:1283: attempt to call a nil value" and nothing was made. See [[Traders and shop]].
- Body no longer drops after a jump or while swinging with a tool in hand: every joint we stopped driving is put back to rest at the start of each frame (`settle`), before any layer blends, so blends can't compound; the fall glide only starts on real drops and lets go on landing; the run crouches less. See [[Animation]]. Not yet checked in Studio.
- Click and E now use the gate or thing under the pointer, not the nearest: with several prompts the one nearest the clicked point wins, the exact prompt goes to the server (Use.lua), and E is bound above the prompts so it only falls back to the nearest when nothing usable is under the pointer (Interact.lua, Hover.hitPosition).
- Hitting someone else's building puts both you and the owner (if online) in combat for CombatTagSeconds (Combat.buildingHit, called from Harvest hitStructure).

## 2026-12-02
- Fix: set 9 gear sat back to front in game (the OBJ import turns the set 180 degrees), now turned to face the NPC. Dialogue portrait paints skin and clothes from BodyColors (the copy has no Humanoid, so it showed grey) and frames by head size (was too close and cropped).
- NPC role gear remodelled as set 9 (`gear9.obj`): 20 sculpted pieces per the concept sheet, fitted per body part; old block gear stays as the fallback until it is imported. See [[Models]].
- NPC dialogue redesign: the NPC stands above a see-through box and fades into it, letter-by-letter voice blips per NPC (Sounds.Voices, own synthesized waves in assets/sounds), punctuation pauses, talking bob. Role gear fixed: it was an Accessory the Humanoid took over, now a welded Model. See [[Traders and shop]], [[Models]].
- Added daily and active-playtime Shell rewards with saved claim flags; Quests (Q) and Rewards (Y) menu buttons; kept spawn Quest Master. All NPCs use portrait/typewriter dialogue and menu choices. Standard R15 NPC avatars now wear original role accessories; `/npcpreview` shows six actual outfits. See [[Rewards]], [[Traders and shop]], [[Models]].
- Fixed floors/roofs blocking replacement walls and gates at their end joints; shared placement/restore checks allow a surface thickness plus 0.3 studs of overlap while still blocking intersections through the middle.
- Fixed base restore losing blocked or over-limit pieces: keep them pending, preserve all survivors through save/retrieve/break, and reserve their build slots (`Building.lua`).
- Fix: "Parent property of Border_Bark is locked" spam when placing a wood base or wall; mesh parts were destroyed along with their temporary model before being moved onto the build (Building meshRow, dressWithMesh).
- Retrieve needs 5 seconds of standing still with an on-screen countdown; moving, getting hurt or combat cancels it. Still refused in combat and within 90 s of a hit.
- Walls and gates 20 studs wide (were 12), bases 60/80/100 (3/4/5 walls a side), surfaces 20 to 80; walls meet end to end instead of overlapping (they phased into each other). Clicking now uses gates, chests and every other prompt from up to 18 studs through server Use.lua, ahead of proximity.
- Interaction cut back to one menu: the floating hover menu and the Remove button are gone; you break your own walls to take them down again (tribe mates still can't hit yours). Click-to-use stays.
- Base Retrieve and Reset moved to the base's information page in the bag (were under the info bar when pointing at the base), warnings kept. Remove for other pieces stays under the info bar.
- Body no longer stays sunk or leaning after a run, pick-up or swing (joints Roblox's idle doesn't drive are put back to rest), and swings no longer dip the body. See [[Animation]].
- Shells counter redone as a wooden menu tile like Inventory/Tribe/Shop/Settings, with a rebuilt 3D shell icon (icon_shells in ItemModels: 13 broad overlapping ribs with rounded lobes, domed and cupped, ridge and groove colours, ears at the hinge; Icons.TILT turns it only 16 degrees so it is not seen edge-on) and the count on a wood tag with a brass edge. Replaces the drawn badge Miles found out of place.
- Totem rework: new 24-stud carved totem (TotemModel.lua, made by docs/previews/totem/totem.py, preview totem.png) with a real icon; no recipe, the chief places it from the tribe page; creating a tribe now lands on your tribe page. See [[Tribes and totems]].
- Loading screen waits for the whole world build, the ground round the spawn, the HUD's images and a steady frame rate, with a Skip loading button after 6 s; Play or Skip before the world is ready holds your spawn until your totem, bed or wash-up spot exists. See [[Performance]].
- Merged PRs 20 to 27 into feature/volcano. Conflicts: tribe list sends both the PR 26 fields (max, open, chief) and the PR 24 ones (island, totem, totemPay); hotbar takes the PR 26 rebuild (Soul cooldown still reads Config); build blocking stays in Structures.blockedBy with the PR 27 torch parts added to its dressing list. Still to do in Studio before publishing: import items7.obj and landmarks8.obj, streaming on, bake extras, Play check.
- Loading and performance: streaming turned on (the whole 265k-piece map was being sent to every player before they could load in), players let in once Clover Island is grown, minimap land and sea floor made once in Studio as bake extras instead of on every server, NPC rigs made once per look and copied. See [[Performance]].
- Totems and tribe respawn: tribe mates wake up at their tribe totem, or with no totem all on one shared island (Tribes.spawnFor); totem tuning moved to Config (TotemPayEvery, TotemStep, TotemCap, TotemSpawnRadius); totems show their tribe and pay on hover and go quiet when their tribe disbands; TribeState carries island, totem and totemPay. See [[Tribes and totems]].
- Building rework (branch claude/project-thread-dd3nxp): 12-stud build grid; bases 60/72/96 so walls fill each side; walls overlap at the ends and gate fill closes the doorway (no cracks); smart wall snapping (base grid lines, wall ends); floors and roofs merged into resizable Surfaces (1x1 to 4x4, roofs migrate); the preview runs the server's in-the-way check and names the blocker; bases on the sea and an optional height (earth footing by default, stilts and steps when raised); a broken base takes everything on it but saves what was standing; Retrieve, Reset and Remove owner buttons with warnings; hover menu and click-to-use before proximity; tool classes (weapon, ranged, harvest) decide who breaks builds; own and tribe builds can't be hit. See [[Building and gates]].
- Animation, grips, reach and hit rate (Miles, round 7 list, matched to his Island Tribes clips): spline-smoothed keys with blend-in and ease-out; new IT-style hold (arm relaxed, tool ahead); new overhead chop and weapon combo; every tool grip checked (bows and crossbows fixed, scythe held upright); reach 14 / PvP 12 / contact 6.5; melee swings about every 0.7s like IT (was 0.41 to 0.49s). See [[Animation]], [[Combat and PvP]].
- UI pass (round 11): tribe window remade (list, Tribe Creation, your tribe pages; drawn banners; colour sliders, member limit, open or invite only), tab list grouped by tribe with tribe colours, banners, level coins and chief crowns, menu buttons as wooden tiles with hover/press, every UIKit.button raised with hover/press (UIKit.juice), Shells counter uses a drawn shell (Glyphs.shell) on a brass badge and a plank, hotbar no longer twitches (slots kept and redrawn only when they change), mobile hotbar taps fixed and drags can no longer get stuck on screen. See [[Tribes and totems]], [[Inventory and hotbar]], [[Mobile]].
- Model pass 2 (branch `claude/project-thread-afrjq1`, not imported yet): Blender set 7, 22 smooth glossy food, crop, slime and seed meshes plus the torch (`items7.obj`); set 8, landmark pieces (`landmarks8.obj`) used by Landmarks.lua in place of blocks. New material endings Marble, Gloss, Goo. See [[Models]].
- Roblox's default Fire and Smoke replaced everywhere by Tidebound flames (`Flames.lua`); round torches. See [[World and terrain]].
- Seagulls: flocks of up to 10, height worked out from everything under their circle so they no longer clip walls or fly low. See [[World and terrain]].

## 2026-12-01
- Balance (Miles, evening list): healing 2.4 health a second (HealChunk 1.2, was 1.5); food heals rebalanced, cooked meat 15 -> 9 heal and 35 -> 30 hunger, green slime 14 -> 9, pink slime 30 -> 24, cooked fish 12 -> 10, smaller cuts to berries, banana, mango, watermelon, fruit salad; Soul cooldown 30s (was 90); recipes x0.75 (was 0.85), low-value ones x0.6. See [[Survival]], [[Crafting, smelting and farming]].
- Starter Rock soft lock fixed: the last Rock can't be dropped, stored, sold or traded, and the hotbar always shows it. See [[Survival]], [[Inventory and hotbar]].
- Map fixes (round 11): pings and notes land where you click (the click had the top bar taken off twice); notes up to 120 characters with 8 icons and 6 colours, open into a card (Edit, Move, Ping, Delete) and expand on mouse hover; right-drag or finger-drag pans; one close button on the big map. See [[Map]].
- Model pass finished: coconut and berries already use detailed block builders; armour, creatures, bosses, trees and coral kept. HANDOFF updated.
- Animation pass: every action checked at its key frames in Play. The bow draw now uses the left hand on the string; putting on a bag hooks the straps at the chest; pose preview takes names with underscores. See [[Animation]].
- Model polish: new Blender set 6 for the rock tool, stone, stick, leaves, leather, raw and cooked meat (`items6.obj`), used by ItemModels with the old meshes as fallback. See [[Models]].
- Relic meshes checked in Studio (docs/previews/relics-studio.jpg): all 15 build from meshes and match the Blender render. Their front (gem, rune glyph, honeycomb) faces +Z in Roblox.
- Relic looks: Blender meshes for every held-back item (set 5) with lights, particles, swing trails and a swing whoosh; new costs that use boss drops and bars. See [[Traders and shop]].
- Big map: tap the map to open it big, drag to look around, pinch or scroll to zoom; pings for your tribe (45s, with a world beacon) and saved, filtered notes. See [[Map]].
- Held back for later (Release.lua): Aqua gear and its three materials, the Blacksmith's and Reaper's gear, and the deep grotto traders. Their traders only say a cryptic line in a speech bubble. As Miles asked.
- NPCs stand on the real ground (they were sunk into sand or raised floors).
- Traders restock on one shared 3 minute clock with limited stock per player, rare and night or day stock with banners, and item-for-item swaps. The spawn, dock and hill traders and the three grotto strangers (now Lv 60, 85, 100) are real traders. See [[Traders and shop]].
- Caves stay open: cave paths are reopened after the crack fill (it was sealing 204 of 33,930 path samples), and ravines are kept out of the crack fill. A sliver fill closes thin gaps under sea-floor overhangs. Bake 16, rebaked and published.
- Drowning slower: 30s of air (was 15), 4 damage a second after (was 10).
- Combat healing set to the same rate as out of combat (3 a second), as Miles asked.
- Food heals 4x slower: 3 health a second out of combat (Config.HealChunk 1.5 per 0.5s, was 6), 1 a second in combat (CombatHealChunk 0.5, was 2).
- Sound extras: F7 sound board, eruption and meteor music and beds, loudness levelling, notice variants, tribe join/leave/invite, Amethyst and Sunstone auras, longer music lists (see [[Audio]]).
- Obsidian vault in `docs/`, linked into Miles's vault; every note rebuilt from the code with exact numbers.
- CLAUDE.md rule 7: Codex for coding jobs, keep the vault current.
- Codex plugin set up; Codex fixed: gate fill restores its own CanQuery, only tools count as brought out, totems restore only for a chief with no other totem, hotbar unlock steps capped at MaxLevel.
- Totem keeps its tribe tag when rebuilt from a save or base move.
- Rebaked (bake 15) and published v150.

## 2026-11-30 (round 6 and gates)
- Levels: cap 100, `floor(10 + 4L + 0.06L^2)`, 2x XP below 10 easing to 1x by 30; rare/epic/mythic crates from 20/50/80.
- More sticks: trees drop 3 to 5, bushes 1 to 2.
- PvP: pvpDamage `min(d, 10 + 0.6d)`, armour counts 60% in PvP, combat heal 2 per tick, every tool a quarter faster, HitRange 12, PvpRange 11, ContactRange 5.5.
- Combat: switch freely in combat, lose everything brought out on death; worn armour locked.
- Hover pickup beats nearest; hotbar ghost stops flicker; DropScale 1.3; no drop dragging on phones.
- Soul cooldown 90s with hotbar fill.
- Tribe Totem added.
- Crack fill: deeper slots (4 to 90 studs), bake 15.
- CLAUDE.md and CODEMAP for token savings.
- Sound pass merged (PR #18): Audio.lua, Sounds.lua.
- Gates: no door model; doorway filled with the gate's own wall; E toggles instantly; stays open until E again.
- Click hits no longer turn the player (snap fix).
- Boss gates: one prompt on the lock, free from the lair side. Base corner walls and torches no longer block each other.
- Crack fill writes voxels directly; runs before the bake is saved (bakes 12 to 14).

## 2026-11-25 to 2026-11-29 (earlier rounds)
- Round 5: click and contact hits, slower early game, themed traders that stay longer, death circle, damage punch, hunger warning.
- Guide: craft spotlight with hints for missing materials.
- Volcano on Ember Isle with eruption plume; obsidian spires.
- Tribes (T), Shop (B), Settings, mobile HUD, soul drops, kill feed, loading and start screens, combat-log drops, admin menu and /wipe.
- Banana plants, ponds, decor settling, animal rigs, culling for frame rate.
- 2026-12-02: scripts/publish.ps1 publishes the saved place through Open Cloud, no Studio UI needed ([[Workflow]]).
- 2026-12-03: Surface music trimmed to calm island pieces (epic and kalimba tracks out). Intense music no longer plays for idle bosses, far-off eruptions or the eruption warning ([[Audio]]).
- 2026-12-03: Rewards panel redesigned: Daily and Playtime tabs, claimable playtime milestones, Supply Crate on day 7 and at 30 minutes, claim celebration (rays, sparks, shells fly to the counter, item pop) and ready dots on the menu ([[Rewards]]).
- 2026-12-14: Anticheat and moderation finished: saved warn, kick and ban records with permanent bans and a join check, /warn /ban /unban /history, Admin > Moderation page, longer bans and Warn on the Review desk, movement setbacks for teleports, wall clips and flying, rate limits on every remote ([[Admin]]).
- 2026-12-14: Staff tags: Owner and Moderator shown in front of the line over the nameplate and as [Owner] / [Moderator] in chat (client/ChatTags.client.lua) ([[Admin]]).
- 2026-12-14: Anticheat now kicks and bans on its own (kick, 1d, 7d, permanent ladder after 3 movement strikes in 60s), flying and platform hacks judged by server raycasts, 30-second staff warning notice, kicks and bans work in Studio test servers ([[Admin]]).
- 2026-12-14: Anti-exploit pass: kill aura checks on player hits (HitCheck.lua), swim and small speed hacks detected, save lock never handed to a stale load, drops and chest deposits settle until the giver has saved (anti-dupe) ([[Admin]]).
- 2026-12-14: Noclip detection (passing through or standing inside solids, setback and strike), /failsave admin command to test the anti-dupe gate ([[Admin]]).
- 2026-12-21: Fixed players stuck on the loading screen: Save.load used the anti-dupe tables before they were declared, so every load errored on live servers and nobody could spawn. Main now lets players in even if loading errors, and leaving no longer errors on leftover respawn tables ([[Admin]]).
