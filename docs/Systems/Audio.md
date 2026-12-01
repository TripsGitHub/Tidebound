# Audio

Files: `src/shared/Sounds.lua` (every sound id and volume), `src/client/Audio.lua` (plays them), `src/client/Settings.lua` (Music, Ambience, Sound effects sliders). Added in PR #18.

- Sources: Roblox's licensed Creator Store libraries (APM Music, Pro Sound Effects, Roblox UI sounds). Free in any experience. No Island Tribes audio.
- Music moods: Title, Tropical, Night, Frost, Ember, Marsh, Cave, Combat, Boss, Event, plus a fallback list. Calm pieces play once, then 60 to 150s of silence (MusicGap); a calm piece fades after 150s at most. Combat, Boss and Event loop while the moment lasts. Boss music starts within 170 studs of a living boss.
- Biome by nearest island (BiomeNames); more than 700 studs from any island counts as open sea (Tropical).
- Ambience layers (sea surf and more) and effects (chop, hit stone, hit flesh, pickup, tree fall, UI).
- To swap a sound: Toolbox > Audio in Studio, copy the id, paste into Sounds.lua. A list of ids means one is picked at random.
- The sounds were chosen without being heard; swap any that sound wrong (see [[Open issues]]).
