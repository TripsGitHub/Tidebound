# Map

Files: `src/client/Minimap.lua` (the map on screen, big map, pings, notes), `src/server/Minimap.lua` (publishes ReplicatedStorage.MapData once the world is built), `src/server/MapMarks.lua` (pings and notes on the server), `src/client/Mobile.lua` (moves the corner map top right on phones).

## Corner map
- Meteor pins remain while their Moonstone Cluster exists, including across dawn. Server updates each pin to the landed ore position and removes it only on depletion/destruction (or a failed landing). Fixed 2026-12-05 alongside daytime meteor ore cleanup.
- 210 px square, bottom left (top right on phones). Above ground: islands from MapData.Land, names, landmarks, an arrow for you, wandering trader pins (rarity colour, rim arrow when off the map). Underground it dives into the cave map, which only shows what your light has reached (90 studs).
- Zoom: scroll over it or the + and - buttons (0.5x to 3.25x). Hide it with the x button or M; the "Map [M]" tab brings it back.

## Big map
- Tap or click the corner map, or its [ ] button, to open it big in the middle of the screen (82% of the shorter screen side) over a dark backdrop. Close with the red X (top right), Escape, or a tap on the backdrop. The corner map's own hide button is put away while the map is big, so there is only one close button.
- Look around: drag with the left or right mouse button, or hold and drag a finger. Only the finger that started on the map moves it (the thumbstick finger doesn't). "Back to me" re-centres. Scroll, + and -, or pinch to zoom.
- Click positions: `pointOf` in Minimap.lua reads the mouse as `GetMouseLocation() - GetGuiInset()` (same as UI.lua) and a finger as its touch position. The old code took the top bar inset off `input.Position` a second time, so pings and notes landed north of the click (fixed 2026-12-01).

## Pings
- Click an empty spot, then "Ping here" (or "Ping" on a note's card). The server (MapMarks) allows one every 2 seconds and sends it to you and everyone in your tribe, in your tribe colour (yellow with no tribe). Positions up to 20,000 studs from the middle are accepted.
- A ping is a pulsing ring with your name on the map (kept on the rim when off the view) and a beam in the world with your name and the distance. It lasts 45 seconds.

## Notes
- Click an empty spot, then "Add note": the editor has the text (up to 120 characters, with a counter), 8 icons (pin, star, home, fight, danger, loot, ore, flag; drawn in Glyphs.lua) and 6 colours. Up to 20 notes.
- On the map a note shows its icon and its first 16 characters. Resting the mouse on it, or opening it, expands the label to the whole text.
- Click a note to open its card: the whole text, Edit (text, icon, colour), Move (then click where it should go; Escape cancels), Ping, Delete, Close. A click on the map away from an open card closes it.
- Notes are yours only. The server runs the text through Roblox's filter (cached per player, so re-saving doesn't filter every note again) and saves them with your data (`mapNotes` in Save.lua, under 4,000 characters; player attribute MapNotes, "x;z;text;icon;colour|..."). Old notes saved as "x;z;text" load as a cream pin.

Related: [[World and terrain]], [[Mobile]], [[Tribes and totems]], [[Saving]]

## 2026-12-13
After Config.RespawnDelay, PlacePicker shows home beds, Clover Island and Random respawn. Island Selector adds all mapped destinations. Random and timeout use the server spawn list. Both guide and pass trips require five uninterrupted seconds, with a countdown using server time. Movement, damage, PvE and PvP interrupt travel.
