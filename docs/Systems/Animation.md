# Animation

Files: `src/client/Anim.lua` (all player animation, code-driven, no uploaded assets), `src/client/Effects.lua` (swing trails, hit shakes, the relic whoosh), creature motion in `src/server/Animals.lua`.

## How it works
- Every client sets each R15 joint's Transform each frame (PreSimulation), so it works on Motor6Ds and on the Avatar Joint Upgrade's AnimationConstraints.
- Idle, jump, climb use Roblox's defaults. Running on the ground (`runPose`), gliding when falling, and swimming are Tidebound's own and fade in over the default.
- Holding a tool keeps the right arm out in front (`HOLD`).
- One-off actions (`Anim.play(character, name)`): `swing` (overhead chop), `slash` and `slashBack` (the two-hit weapon combo), `shoot` (bow), `eat`, `place`, `pickup`, `draw`, `stow`, and `dress_head`, `dress_body`, `dress_legs`, `dress_feet`, `dress_bag` when armour or a bag goes on.
- Reactions on top of everything: `land` (scaled by fall speed) and `hurt`.
- Arm joints in an action are absolute; torso, legs and RootPos add on top of the walk, so you can chop while walking.

## Checking a pose in Studio
In Play, set the character's `PosePreview` attribute to `name@time`, for example `slash@0.15` or `dress_bag@0.26`, and the pose holds at that moment. Clear the attribute to stop.

## Review (animation polish pass, 2026-12-01)
Every action was held at its key frames in Play and checked from the front.
- Fixed: the bow draw only moved the bow arm; the left hand now comes to the string, draws it to the cheek and flicks open on the release.
- Fixed: putting on a bag pushed the hands down by the hips; the thumbs now hook the straps at the chest and the shrug hitches it up.
- Fixed: `PosePreview` did not accept names with underscores (the dress animations).
- Looked right as they were: chop, both slashes, eat, place, pickup, draw, stow, helmet, chestplate, leggings, boots.
