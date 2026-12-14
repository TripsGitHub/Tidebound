# Animation

### Version 1.0

Loading offers Changelog beside Replay cutscene. ChangeLog opens once after the first voyage or title arrival, with an after-spawn fallback for Play now. Edit shared/UpdateNotes.lua for new notes, version text and release number. Keep the separate Release module for trader and item availability.

Appearance and FightReplay share GearFit for grip angles, armor, shields and bags. The review viewport reconstructs swings and shots from accepted actions on top of the sampled poses.

Files: `src/client/Anim.lua` (all player animation, code-driven, no uploaded assets), `src/client/Effects.lua` (swing trails, hit shakes, the relic whoosh), creature motion in `src/server/Animals.lua`.

## How it works
- Every client sets each R15 joint's Transform each frame (PreSimulation), so it works on Motor6Ds and on the Avatar Joint Upgrade's AnimationConstraints.
- Idle, jump, climb use Roblox's defaults. Running on the ground (`runPose`), gliding when falling, and swimming are Tidebound's own and fade in over the default.
- Holding a tool (`HOLD`), Island Tribes style: the right arm hangs relaxed, a little forward and out (shoulder 12, elbow 18), and the tool points ahead from the fist, angled out to the right. The arm breathes with the idle and swings a little with your stride.
- Grips: `Appearance.setTool` turns each tool in the fist by its kind (`GRIPS`: slash, chop, shoot; `GRIP_FOR` for single items). See "Grips" below.
- One-off actions (`Anim.play(character, name)`): `swing` (overhead chop), `slash` and `slashBack` (the two-hit weapon combo), `shoot` (bow), `eat`, `place`, `pickup`, `draw`, `stow`, and `dress_head`, `dress_body`, `dress_legs`, `dress_feet`, `dress_bag` when armour or a bag goes on.
- Reactions `land` and `hurt` are defined but not played (see the sinking fix note).
- Arm joints in an action are absolute; torso, legs and RootPos add on top of the walk, so you can chop while walking.

## Smoothness (2026-12-02)
Miles: animations weren't smooth and looked "too AI". Fixed in `Anim.lua`:
- Keys are joined by a Catmull-Rom spline (speed carries through each key) instead of easing to a stop at every key. `stop = true` on a key pauses there (the hang at the top of a wind-up).
- A new action blends in over 0.08s (`BLEND_IN`) from wherever the arm is, so swinging again mid-swing, or right after drawing, never snaps the arm.
- Joints an action or the hold lets go of ease back into Roblox's animation over 0.18s (`FADE_OUT`) instead of snapping.
- Body sinking fix (2026-12-02, Miles: "the player shifts downward for some animations"): Roblox's idle doesn't drive every joint (the Root among them), so a joint we stopped driving kept our last Transform, and blending from it compounded. After a run, pick-up or swing the body could stay lowered and leaning. `apply` now remembers what it wrote (`written`): when Roblox wrote nothing over it, blends start from rest, and `release` puts any joint nobody drove this frame back to rest. The swings no longer dip the body (their RootPos keys were removed); only crouching actions (pick-up, landing, leggings, boots) lower it.

- Sinking fix, round 2 (2026-12-03, Miles: "when you jump or hold an item it shifts the player down"): the 2026-12-02 fix only reset stale joints in some paths. A second layer in the same frame (run then glide, or run then a fade) treated our own write as "Roblox wrote nothing" and threw it away, and stale values could still be blended on. Now `settle` runs at the start of every frame, before any layer: any joint still holding our last write goes back to rest, so each frame starts from Roblox's pose only, and every layer blends over what is on the joint at that moment. `release` is gone (settle covers it). Also: the fall glide (Root tipped 38 degrees forward) now needs 0.9s in the air and a fall faster than 35 studs/s, and lets go within a few frames of landing (it used to start near the end of ordinary jumps onto lower ground and linger half a second after landing, which looked like a drop); the run's RootPos is +0.04 to +0.18 (was -0.22 to +0.10, which pushed the feet up to 0.33 studs into the ground at each footfall; now they meet it). Before/after preview: `docs/previews/anim4/jump.gif` (made by `sim.py` there, a Python port of the layers in `step`).
- Note: the `land` and `hurt` reactions are set in `step` but never sampled, so they don't play. Left as is.

## Swings (2026-12-02, matched to Miles's Island Tribes clips)
- `swing` (harvesters, Rock): overhead chop. Up behind the head by 0.12s, holds a beat, strikes straight down in front at 0.2s, follows through, back to the hold at 0.5s.
- `slash` (clubs, swords): IT's big chop. Up high on the right (0.13s), over and down across the body to the left hip (0.22 to 0.3s), back at 0.55s.
- `slashBack`: the combo's second hit. Wind up over the left shoulder, backhand out to the right.
- Key angles were solved for tool directions taken from the footage (`docs/previews/anim3/ik.py`) and checked in preview renders: `docs/previews/anim3/swings.gif` (30fps, front and behind).

## Grips (2026-12-02)
Every tool shape checked at hold, wind-up, strike and follow-through: `docs/previews/anim3/grips.jpg`.
- slash { yaw -35, tilt -105, roll 90 }: clubs, all swords, Soul Sword line, Ember Cleaver, Fang Blade. Level ahead, angled out, edge leading the chop.
- chop { -25, -110, 0 }: harvesters (all tiers, Titan, Golem) and the Rock. Head edge faces down the swing.
- shoot { 0, -90, 0 }: bows and crossbows. Fixed: the old grip (tilt 0) laid the bow along the arm when aiming; now the bow stands upright with the string towards you and the crossbow points at the target.
- reaper_scythe { -20, -55, 90 }: stands upright at your side like a staff, blade forward at the top (it pointed straight out and dragged its blade before).

## Checking a pose in Studio
In Play, set the character's `PosePreview` attribute to `name@time`, for example `slash@0.15` or `dress_bag@0.26`, and the pose holds at that moment. Clear the attribute to stop.

## Review (animation polish pass, 2026-12-01)
Every action was held at its key frames in Play and checked from the front.
- Fixed: the bow draw only moved the bow arm; the left hand now comes to the string, draws it to the cheek and flicks open on the release.
- Fixed: putting on a bag pushed the hands down by the hips; the thumbs now hook the straps at the chest and the shrug hitches it up.
- Fixed: `PosePreview` did not accept names with underscores (the dress animations).
- Looked right as they were: chop, both slashes, eat, place, pickup, draw, stow, helmet, chestplate, leggings, boots.

## First person
Zoom all the way in to see local R15 hand and forearm copies. FirstPerson.lua uses Anim action time for strikes, draws, shooting, eating and reaches. It scales held geometry with the original grip and applies breathing, stride and turn sway only to the hands. Camera settings save the hands toggle and distance blur (20% default, zero disables). Low detail disables distance blur and impact dust and chips.
Tool swaps preserve motion. First-person hands lean into strafes, damp walking during actions and spring back after falls. Swing trails use sea-glass or relic colors and respect low detail.

## 2026-12-13
Melee uses a surface point checked by Harvest for first-person wrist alignment and material effects. The visible strike arrives around 0.21 seconds. Gameplay damage stays server-side. Hand poses now include swimming, climbing, reaching, placing and holding food. Ambience uses camera immersion for bubbles and droplets, wind and cloud cover for drifting particles.

Third-person crossbows use the two-handed carry and crossbowShot poses in Anim. The off hand supports the stock through sighting, recoil and recovery. Ordinary bows and camera hands keep the original shoot action.

## First voyage
Loading.client runs Voyage before the title for new profiles. Replay uses the same client-only raft, cut to black and Clover beach sequence. Voyage solves preview joints and grounds each pose against the deck or sand. Up to three distinct islands share the last 4.65 seconds. If none qualify, the camera makes one continuous coastal pass. Skip Cutscene is 166 by 46 pixels. Title buttons use the HUD purple, green and sand palette. Avatar.prepareIntro supplies ShoreAppearance for the survivor. The real character spawns on Play. Skip and natural completion both remove the set and resume the island tour.

Voyage.steel restarts the logo recoil and polish sweep on every activation and reuses nine sparks at the contact point.

Voyage uses eased island passes with a short covered cut. Two staged frames precede the camera and score clock. Keep streaming requests and bulk scene queries out of TitleCamera.

The castaway watches the sky darken and braces. A forked bolt hits the bow at 3.04 s, the deck pitches and the castaway slips into the blackout. Compact mode reduces spray.

Title pans rotate to the next available island after the intro. No intro route repeats an island.

The 14.05-second voyage keeps its storm strike and wake-up cues. The castaway leads with the head and follows with the torso, arms and wrists. On shore, the hands release at different times and the knees settle as the survivor stands. Island pans travel in one direction with a mist dissolve.
