# Map

Files: `src/client/Minimap.lua` (the map on screen, big map, pings, notes), `src/server/Minimap.lua` (publishes ReplicatedStorage.MapData once the world is built), `src/server/MapMarks.lua` (pings and notes on the server), `src/client/Mobile.lua` (moves the corner map top right on phones).

## Corner map
- 210 px square, bottom left (top right on phones). Above ground: islands from MapData.Land, names, landmarks, an arrow for you, wandering trader pins (rarity colour, rim arrow when off the map). Underground it dives into the cave map, which only shows what your light has reached (90 studs).
- Zoom: scroll over it or the + and - buttons (0.5x to 3.25x). Hide it with the x button or M; the "Map [M]" tab brings it back.

## Big map
- Tap or click the corner map, or its [ ] button, to open it big in the middle of the screen (82% of the shorter screen side) over a dark backdrop. Close with X, Escape, or a tap on the backdrop.
- Drag to look around (the view stops following you); "Back to me" re-centres. Scroll or pinch to zoom. Your arrow stays where you are, on the rim if you're off the view.

## Pings
- Tap a spot on the big map, then "Ping here". The server (MapMarks) allows one every 2 seconds and sends it to you and everyone in your tribe, in your tribe colour (yellow with no tribe).
- A ping is a pulsing ring with your name on the map (kept on the rim when off the view) and a beam in the world with your name and the distance. It lasts 45 seconds.

## Notes
- Tap a spot, type up to 40 characters, "Save note". Tap near a note to change or remove it. Up to 20 notes.
- Notes are yours only. The server runs the text through Roblox's filter and saves them with your data (`mapNotes` in Save.lua, player attribute MapNotes, "x;z;text|...").

Related: [[World and terrain]], [[Mobile]], [[Tribes and totems]], [[Saving]]
