# Audio

Files: `src/client/Audio.lua` (what plays when), `src/shared/Sounds.lua` (every id, volume, pitch). Hooks: `UI.notify` -> `Audio.notify`, `Main` -> `Audio.hitLocal` / `Audio.eat` / own bow shot, `Effects.sound` and `Effects.swing` -> `Audio.play`.

- All audio is licensed Creator Store audio (APMOfficial, ProSoundEffects, Roblox). Picked from names and APM genre tags, not by ear.
- F7 in Studio (or as an admin): sound board listing every track and sound; click to hear. Use it to vet tracks.
- Music: calm piece per area (Tropical, Night, Frost, Ember, Marsh, Cave), 45 to 110 s quiet between. Combat tag, a boss in range, or a world event (EventEruption, EventMeteor) loops until over, then calm returns. Owner wants melodic music on the surface, not ambient beds; liked Crystal Cave. Removed for sounding cheap: Marimba Paradise, Paradise Falls, Tropical Breeze, Morning Spirit.
- Ambience beds fade by ground, height, caves, time of day; event beds during eruption and meteor showers; muffled under water.
- Hits: one sound per material (wood, stone, metal ore, crystal ore, plant, slime, creature, player); creature and player hits are punchy (hit + pitched thump). Your own hits and eating play on click, not on the server reply. All effects preloaded.
- Loudness levelling: the first plays of each 2D clip and track are measured (PlaybackLoudness) and later plays scaled toward the median (Sounds.LevelRange).
- Notices pick a sound by their words (Sounds.NoticeSounds): bag full, level locked, not enough, crafted, else warn / good / info.
- Tribe create / join / leave / invite, NPC voices pitched per person (Sounds.Greetings, APM mumbling clips; no licensed "hey" exists), ore auras (Moonstone, Obsidian, Amethyst, Sunstone hum and sparkle).
- No licensed campfire crackle found yet.
