# Mobile

Files: `src/client/Mobile.lua`, `src/client/UI.lua`, `src/client/HudToggle.lua`, `src/client/Culling.lua`.

- Layout keeps clear of the thumbstick and jump button; HUD scales down on phones; map and stats sit top right.
- Big Pick up button (hold it to sweep up everything in reach), an Eat button, an Interact button; tap to hit, hold to keep swinging.
- Hide UI button tucks away the quest card, map, XP bar, compass, player list, kill feed and admin button.
- Hotbar taps use Activated and slots are not rebuilt under the finger; dragging an item needs a short hold (see [[Inventory and hotbar]]). Menu key tags are hidden on touch.
- Drops can't be dragged on touch-only devices (Mobile.noDropDrag), which stopped dragged items freezing in mid-air.
- Culling switches off far lights, fires and sparkles to keep the frame rate up.
- Nameplates scale with distance; camera zoom is limited.

Related: [[Inventory and hotbar]]
