# World and terrain

Files: `src/server/WorldBuilder.lua`, `src/server/WorldBake.lua`, `src/server/WorldSettle.lua`, `src/server/Caves.lua`, `src/server/Grottos.lua`.

- The map is baked in Studio and saved in the place; WorldBake.VERSION is 15. Changing it needs a rebake (see [[Workflow]]).
- Islands, forests, caves (tunnels, pockets, secret rooms, ravines, shafts, crystal caves), grottos, camps and outposts, volcano on Ember Isle with eruption.
- Crack fill (WorldSettle.fillCracks): heightfield at step 4; fills slots deeper than 4 and shallower than 90 studs with even sides; skips 34 studs around cave entrances, exits and shaft tops; writes voxels directly. Runs before the bake is saved.
- Settle pass sets decor and nodes back on the ground after carving.

Related: [[Open issues]]
