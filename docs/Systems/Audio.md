# Audio

Files: `src/shared/Sounds.lua` (every sound id and volume), `src/client/Audio.lua` (plays them), `src/client/Settings.lua` (Music, Ambience, Sound effects sliders). Added in PR #18.

- Sources: Roblox's licensed Creator Store libraries (APM Music, Pro Sound Effects, Roblox UI sounds). Free in any experience. No Island Tribes audio.
- Music moods: Title, Tropical, Night, Frost, Ember, Marsh, Cave, Combat, Boss, EventEruption, EventMeteor, plus a fallback list. Calm pieces play once, then a short silence (MusicGap). Combat, Boss and the event moods loop while the moment lasts (eruption 75s from the blast, only within 900 studs of it; the warning is a sting only; meteor shower for its sky time). Boss music starts within 170 studs of a boss that has been hit, or 60 studs of an untouched one. Combat music is PvP only (the InCombat tag). Tropical (surface) is calm melodic island pieces only; nothing epic or tense.
- Biome by nearest island (BiomeNames); more than 700 studs from any island counts as open sea (Tropical).
- Ambience layers (sea surf and more) and effects (chop, hit stone, hit flesh, pickup, tree fall, UI).
- To swap a sound: Toolbox > Audio in Studio, copy the id, paste into Sounds.lua. A list of ids means one is picked at random.
- The sounds were chosen without being heard; swap any that sound wrong (see [[Open issues]]).
- F7 in Studio (or as an admin): sound board listing every track and sound; click a row to hear it. The way to vet tracks.
- Loudness levelling: the first 3 plays of each flat (2D) clip and track are measured (PlaybackLoudness) and later plays scaled toward the median, within Sounds.LevelRange.
- World events: eruption warning gong, meteor shower chime, boss/lair horn; event beds EventEruption (rumble, loud on Ember) and EventMeteor (shimmer).
- Notices: Sounds.NoticeSounds picks bag full, level locked, not enough by words; else red / green / plain. Tribe join, leave and invite sounds (founding has its own sting).
- Ore auras: Moonstone, Obsidian, Amethyst, Sunstone.

## NPC voices
- The dialogue box types each line with voice blips: `Sounds.Voices` gives each named NPC a wave, pitch, talking speed and optional echo; anyone unlisted gets the default voice at a pitch from their name (`Audio.voiceFor`, `Audio.voiceBlip`).
- Waves are our own synthesized blips, `assets/sounds/voice_*.wav` (remake with `make_voices.py`). Upload in Studio and paste ids into `Sounds.VoiceWaves`; while an id is 0 the Roblox UI blip (`Sfx.NpcBlip`) stands in with an effect.

## First voyage
Audio.score follows the camera clock. Impending Disaster, wind, heartbeat, rumble and a rush build to silence at 4.02 seconds. Surf fades in at 4.4 seconds with a 5.2-second offset into the recording. Celestial Aurora enters at 6.4 seconds. Skip and completion release the mix to title music. Logo strikes reuse six overlapping pairs of HitMetal voices with no click cooldown.

The raft rush starts at 2.57 seconds and thunder hits with the bolt at 3.04 seconds, fading to silence by the blackout.
