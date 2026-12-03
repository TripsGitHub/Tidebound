# Animation

Files: `src/client/Anim.lua` (all player animation, code-driven, no uploaded assets), `src/client/Effects.lua` (swing trails, hit shakes, the relic whoosh), creature motion in `src/server/Animals.lua`.

## How it works
- Every client sets each R15 joint's Transform each frame (PreSimulation), so it works on Motor6Ds and on the Avatar Joint Upgrade's AnimationConstraints.
- Idle, jump, climb use Roblox's defaults. Running on the ground (`runPose`), gliding when falling, and swimming are Tidebound's own and fade in over the default.
- Holding a tool (`HOLD`), Island Tribes style: the right arm hangs relaxed, a little forward and out (shoulder 12, elbow 18), and the tool points ahead from the fist, angled out to the right. The arm breathes with the idle and swings a little with your stride.
- Grips: `Appearance.setTool` turns each tool in the fist by its kind (`GRIPS`: slash, chop, shoot; `GRIP_FOR` for single items). See "Grips" below.
- One-off actions (`Anim.play(character, name)`): `swing` (overhead chop), `slash` and `slashBack` (the two-hit weapon combo), `shoot` (bow), `eat`, `place`, `pickup`, `draw`, `stow`, and `dress_head`, `dress_body`, `dress_legs`, `dress_feet`, `dress_bag` when armour or a bag goes on.
- Reactions on top of everything: `land` (scaled by fall speed) and `hurt`.
- Arm joints in an action are absolute; torso, legs and RootPos add on top of the walk, so you can chop while walking.

## Smoothness (2026-12-02)
Miles: animations weren't smooth and looked "too AI". Fixed in `Anim.lua`:
- Keys are joined by a Catmull-Rom spline (speed carries through each key) instead of easing to a stop at every key. `stop = true` on a key pauses there (the hang at the top of a wind-up).
- A new action blends in over 0.08s (`BLEND_IN`) from wherever the arm is, so swinging again mid-swing, or right after drawing, never snaps the arm.
- Joints an action or the hold lets go of ease back into Roblox's animation over 0.18s (`FADE_OUT`) instead of snapping.
- Body sinking fix (2026-12-02, Miles: "the player shifts downward for some animations"): Roblox's idle doesn't drive every joint (the Root among them), so a joint we stopped driving kept our last Transform, and blending from it compounded. After a run, pick-up or swing the body could stay lowered and leaning. `apply` now remembers what it wrote (`written`): when Roblox wrote nothing over it, blends start from rest, and `release` puts any joint nobody drove this frame back to rest. The swings no longer dip the body (their RootPos keys were removed); only crouching actions (pick-up, landing, leggings, boots) lower it.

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
