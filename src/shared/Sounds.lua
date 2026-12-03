--!strict
-- Every sound in the game: music, ambience and effects (played by client Audio.lua).
--
-- All of these come from Roblox's own licensed libraries in the Creator Store, free
-- to use in any Roblox experience: APM Music (creator "APMOfficial"), Pro Sound
-- Effects (creator "ProSoundEffects") and Roblox's own UI sounds (creator "Roblox").
-- To swap one, find a sound in Studio's Toolbox > Audio, copy its id and paste it
-- here. Several ids in a list = one is picked at random each time.
--
-- Volumes are 0..1 before the player's Music / Ambience / Sound effects sliders.

local Sounds = {}

-- In Studio (or as an admin) press F7 in game for the sound board: every track and
-- sound listed, click one to hear it.

-- Audio.lua evens out loudness as clips play; how far it may turn one down or up.
Sounds.LevelRange = { 0.45, 2.2 }

-- Music -------------------------------------------------------------------------
-- Calm moods play one piece, then a silence (MusicGap), then another, like a
-- survival game. Combat, Boss and Event loop until the moment is over.
Sounds.MusicVolume = 1
Sounds.MusicGap = { 20, 45 } -- seconds of quiet between calm pieces
Sounds.MusicMaxSeconds = 210 -- a calm piece fades out after this long at most
Sounds.BossMusicRange = 170 -- studs from a boss that is fighting (hurt) before its music starts
Sounds.BossCloseRange = 60 -- an untouched boss only starts its music this close
Sounds.EventMusicRange = 900 -- studs from an eruption before its music takes over

type Track = { id: number, name: string, volume: number?, loop: boolean?, maxLength: number? }

Sounds.Music = {
	-- The start screen.
	Title = {
		{ id = 1837779548, name = "Ancient Myths", volume = 0.55, loop = true },
	},
	-- Daytime on the green and sandy islands.
	Tropical = {
		-- Calm, melodic island pieces: easygoing, never epic or tense. Anything
		-- dramatic belongs to Combat, Boss or an event, not to a quiet day.
		{ id = 9047993541, name = "At The Cliffs", volume = 0.4 },
		{ id = 9047992265, name = "Around The World", volume = 0.4 },
		{ id = 9047995144, name = "Trace And Trail", volume = 0.4 },
		{ id = 1845459235, name = "Ocean Voyage", volume = 0.45 },
		{ id = 9048220027, name = "Ocean Voyage (world)", volume = 0.45 },
		{ id = 1840637615, name = "Island Paradise", volume = 0.45 },
		{ id = 1842303945, name = "Paradise Island (lush)", volume = 0.45 },
		{ id = 9042295159, name = "Spirit Warmth", volume = 0.45 },
		{ id = 9042293789, name = "Beginnings", volume = 0.45 },
	},
	-- Night anywhere without its own night music.
	Night = {
		{ id = 9043326195, name = "Exploration (Alternate) A", volume = 0.4 },
		{ id = 9043326223, name = "Exploration (Alternate) B", volume = 0.4 },
		{ id = 94194106798335, name = "Call of the Canyon (No Percussion)", volume = 0.4 },
		{ id = 9040437938, name = "Ancient Mystical Oasis A", volume = 0.4 },
		{ id = 9045933593, name = "The Night Sky", volume = 0.45 },
		{ id = 9048135297, name = "Night Sky (b)", volume = 0.45 },
		{ id = 1840201434, name = "Crystal Forest", volume = 0.45 },
		{ id = 1839883317, name = "Mystical Nature", volume = 0.45 },
	},
	Frost = {
		{ id = 137903174969334, name = "Frozen Landscape C", volume = 0.45 },
		{ id = 1844634116, name = "Frozen Planet", volume = 0.45 },
		{ id = 1837101228, name = "Aurora", volume = 0.45 },
	},
	Ember = {
		{ id = 1836031777, name = "Volcano", volume = 0.4 },
		{ id = 1836855069, name = "Blue Volcano", volume = 0.4 },
		{ id = 1843349274, name = "Volcano (alt)", volume = 0.4 },
		{ id = 1847008221, name = "Volcanic Lava B", volume = 0.45 },
	},
	Marsh = {
		{ id = 1840347319, name = "Swamp Heat", volume = 0.4 },
		{ id = 1847455564, name = "Swamp Fever", volume = 0.4 },
		{ id = 1841595283, name = "Haunted Forest d", volume = 0.45 },
	},
	Cave = {
		{ id = 1847608911, name = "Crystal Cave", volume = 0.45 },
		{ id = 1844613568, name = "Cave Ghost", volume = 0.45 },
		{ id = 1841594242, name = "Lair of the Wizard a", volume = 0.45 },
	},
	-- Fighting (you're combat-tagged).
	Combat = {
		{ id = 1839999913, name = "Jungle Drums (b)", volume = 0.45 },
		{ id = 1840000617, name = "Danger in the Woods (a 60)", volume = 0.45 },
		{ id = 1839999280, name = "Jungle Chase (b)", volume = 0.45 },
		{ id = 1836923513, name = "Struggle for Survival", volume = 0.45 },
		{ id = 1838617399, name = "Drums Of War", volume = 0.45 },
		{ id = 1843011412, name = "War Drums Of The North (Loop)", volume = 0.45 },
		{ id = 1847683499, name = "Running Faster A", volume = 0.45 },
		{ id = 1837222909, name = "Heroic Battle", volume = 0.45 },
	},
	-- Near a living boss.
	Boss = {
		{ id = 9047427003, name = "Drums of Battle (Alternate 1)", volume = 0.5 },
		{ id = 1837301451, name = "Epic Battle Simulator", volume = 0.5 },
		{ id = 136589058650858, name = "Last Judgment", volume = 0.5 },
		{ id = 1843379790, name = "Dragons", volume = 0.5 },
		{ id = 1845108839, name = "Battle Of Wonderland", volume = 0.5 },
		{ id = 1838617255, name = "Final Destruction", volume = 0.5 },
	},
	-- World events: each has its own music while it lasts.
	EventEruption = {
		{ id = 1837843851, name = "Eruption", volume = 0.5 },
		{ id = 1837843587, name = "Fuel to the Fire", volume = 0.5 },
		{ id = 1841041703, name = "Impending Disaster (a)", volume = 0.5 },
		{ id = 135452325199113, name = "Inferno Fantastical A", volume = 0.5 },
		{ id = 1847792341, name = "Fight For Survival A", volume = 0.45 },
	},
	EventMeteor = {
		{ id = 1841460294, name = "Celestial Aurora", volume = 0.5 },
		{ id = 9045934037, name = "The Night Sky (Underscore)", volume = 0.5 },
	},
} :: { [string]: { Track } }

-- A mood with no tracks of its own borrows these.
Sounds.MusicFallback = {
	FrostNight = "Frost",
	EmberNight = "Ember",
	MarshNight = "Marsh",
	Title = "Tropical",
} :: { [string]: string }

-- Which island you're nearest decides the biome (when the ground underfoot
-- doesn't already: snow and ice = Frost, basalt and lava = Ember, mud = Marsh).
-- Matched against the island names on the map, case-insensitive.
Sounds.BiomeNames = {
	{ "Frost", "Frost" },
	{ "Snow", "Frost" },
	{ "Ice", "Frost" },
	{ "Ember", "Ember" },
	{ "Volcan", "Ember" },
	{ "Marsh", "Marsh" },
	{ "Slime", "Marsh" },
	{ "Bog", "Marsh" },
	{ "Isle", "Tropical" },
	{ "Island", "Tropical" },
	{ "Hills", "Tropical" },
	{ "Shelf", "Tropical" },
	{ "Cay", "Tropical" },
	{ "Atoll", "Tropical" },
	{ "Key", "Tropical" },
}
Sounds.BiomeRadius = 700 -- further than this from any island: open sea (Tropical)

-- Ambience ----------------------------------------------------------------------
-- Looping beds. Audio.lua fades each between 0 and its volume here.
type Bed = { id: number, name: string, volume: number?, speed: number? }
Sounds.Ambience = {
	Sea = { id = 9119677305, name = "Surf Ocean Wave Impact On Zuma Beach 4", volume = 0.35 },
	Wind = { id = 9114057128, name = "Desert Wind Whistley Light Gusts 2", volume = 0.3 },
	Trees = { id = 9116258071, name = "Leaves Rustle Wind Blowing Through Trees 1", volume = 0.18 },
	Birds = { id = 9114892930, name = "Jungle Birds Ambience 3", volume = 0.25 },
	Insects = { id = 9112764573, name = "Crickets Night 3", volume = 0.3 },
	Frogs = { id = 9112786110, name = "Frogs And Insects 2", volume = 0.3 },
	Lava = { id = 9112823197, name = "Lava Rumble 1", volume = 0.45 },
	Blizzard = { id = 9114057128, name = "Desert Wind Whistley Light Gusts 2 (slowed)", volume = 0.5, speed = 0.8 },
	Cave = { id = 9113731969, name = "Cave Presence Constant Eerie Musical Hum 4", volume = 0.3 },
	CaveDrips = { id = 9126190860, name = "Water Drips Into Filled Bowl Cave Water Drop", volume = 0.25 },
	Underwater = { id = 9112889917, name = "Underwater Ambience 1", volume = 0.5 },
	-- Ore auras: loop around a special ore while you're near it (OreAuras below).
	MoonstoneAura = { id = 9116390863, name = "Magic Glow Constant Distant Ringing Chimes 1", volume = 0.45 },
	ObsidianAura = { id = 9119807688, name = "Synthesized Tones Energy Hum Undulating 1 (slowed)", volume = 0.4, speed = 0.6 },
	-- World events (loud on the island it's on, quieter everywhere else).
	EventEruption = { id = 9112795571, name = "Hollow Rumble 2", volume = 0.6 },
	EventMeteor = { id = 9125986076, name = "Sparkle Tone Constant High End Shimmer Spark 2", volume = 0.25 },
	AmethystAura = { id = 9125636599, name = "Magic Glow Constant Pulsing Warbled Hum Ring 2", volume = 0.4 },
	SunstoneAura = { id = 9119807687, name = "Synthesized Tones Energy Hum 2", volume = 0.3 },
	-- Not a bed: loops while your health is under a quarter.
	Heartbeat = { id = 9043365727, name = "HEARTBEAT 01 96BPM", volume = 0.5 },
} :: { [string]: Bed }
-- Loops that aren't world beds (Audio.lua plays these itself).
Sounds.AmbienceIsLoopOnly = { Heartbeat = true, MoonstoneAura = true, ObsidianAura = true, AmethystAura = true, SunstoneAura = true } :: { [string]: boolean }

-- Structures that hum where they stand: StructureType -> an Ambience key.
-- (No campfire crackle in the licensed libraries yet; add one here when found.)
Sounds.StructureLoops = {} :: { [string]: string }

-- Effects -----------------------------------------------------------------------
-- ids: picked at random. pitch: random playback speed range. range: studs before
-- it fades out. gap: shortest time between two of the same. stopAfter: cut a long
-- clip short (with a quick fade). group: "Effects" (default) or "Music".
type Sfx = {
	ids: { number },
	volume: number?,
	pitch: { number }?,
	range: number?,
	near: number?,
	gap: number?,
	stopAfter: number?,
	length: number?,
	start: number?,
	group: string?,
	layer: string?,
}
Sounds.Sfx = {
	-- Gathering
	ChopWood = { ids = { 9113225979, 9113225986, 9113225985 }, volume = 0.5, pitch = { 0.9, 1.1 }, range = 120 },
	-- Hits are short and punchy, all at one loudness (0.5) so none jumps out.
	HitStone = { ids = { 9118630399, 9118631050, 9118607563, 9125869504 }, volume = 0.5, pitch = { 0.95, 1.1 }, range = 120, gap = 0.05 },
	HitMetal = { ids = { 9125362690, 9113133597, 9125672726 }, volume = 0.4, pitch = { 1, 1.15 }, range = 120, stopAfter = 0.7, gap = 0.05 },
	HitCrystal = { ids = { 9116394545, 9116394876, 9116394756 }, volume = 0.5, pitch = { 0.95, 1.15 }, range = 120, stopAfter = 1.2, gap = 0.05 },
	HitBush = { ids = { 9114515381, 9114515384, 9114515375 }, volume = 0.5, pitch = { 1, 1.2 }, range = 80, stopAfter = 0.5, gap = 0.05 },
	HitSlime = { ids = { 9125703162, 9125702439 }, volume = 0.5, range = 80 },
	TreeFall = { ids = { 9117898125, 9117898308 }, volume = 0.6, pitch = { 0.95, 1.05 }, range = 220, stopAfter = 4, gap = 0.5 },
	RockBreak = { ids = { 9125869797, 9118585978 }, volume = 0.65, pitch = { 0.85, 1 }, range = 180, gap = 0.3 },
	Pickup = { ids = { 9113837381 }, volume = 0.35, pitch = { 1.05, 1.25 }, stopAfter = 0.6, gap = 0.08 },

	-- Combat
	Swing = { ids = { 12222200, 9126229255 }, volume = 0.35, pitch = { 0.9, 1.15 }, range = 60 },
	-- A relic's swing (RelicFx.lua) adds a high, airy whoosh over the normal one.
	RelicSwing = { ids = { 12222095 }, volume = 0.22, pitch = { 1.35, 1.6 }, range = 60, gap = 0.1 },
	-- Players and creatures: a cartoon punch, not a realistic body thud.
	HitFlesh = { ids = { 9117969687, 9117969717, 9117970193, 9117969878, 9117969892, 9117969990 }, volume = 0.5, pitch = { 0.95, 1.1 }, range = 100, gap = 0.05 },
	HitWoodStructure = { ids = { 9120888980, 9120888847 }, volume = 0.5, range = 120, gap = 0.05 },
	BowShot = { ids = { 9113161406, 9113160887 }, volume = 0.45, range = 100 },
	Hurt = { ids = { 9117970227, 9117969584 }, volume = 0.45, pitch = { 0.7, 0.8 }, gap = 0.4 },
	Kill = { ids = { 1840271220 }, volume = 0.5, stopAfter = 3, gap = 1 },
	Death = { ids = { 1836741188 }, volume = 0.6, gap = 2, length = 14 },

	-- Crafting, building and things
	Craft = { ids = { 9120888847, 9120801590 }, volume = 0.5, pitch = { 0.95, 1.1 } },
	BuildWood = { ids = { 9113225986, 9120888980 }, volume = 0.6, pitch = { 0.85, 1 }, range = 120 },
	BuildStone = { ids = { 9118634451 }, volume = 0.6, pitch = { 0.85, 1 }, range = 120 },
	Equip = { ids = { 9113837941 }, volume = 0.3, pitch = { 1, 1.2 }, stopAfter = 0.5, gap = 0.15 },
	Eat = { ids = { 9113660664, 9113660780, 9113138343 }, volume = 0.5, pitch = { 1, 1.15 }, gap = 0.2, stopAfter = 0.8 },
	Splash = { ids = { 9125703162, 9125702439, 9125702803 }, volume = 0.5, range = 90, gap = 0.4 },
	ChestOpen = { ids = { 9120873380, 9120873624 }, volume = 0.5 },
	Hit = { ids = { 9120873199 }, volume = 0.5 }, -- the crate-opening screen
	Coins = { ids = { 127645268874265 }, volume = 0.45, gap = 0.2 },
	Buy = { ids = { 127645268874265 }, volume = 0.45, pitch = { 0.8, 0.85 }, gap = 0.2 },

	-- Stings (played over the music)
	LevelUp = { ids = { 9116395089 }, volume = 0.6, pitch = { 1, 1 }, gap = 1 },
	TribeFounded = { ids = { 85130118995016 }, volume = 0.55, pitch = { 1, 1 }, gap = 2 },
	OreSparkle = { ids = { 9116420454, 9116420641, 9116420445 }, volume = 0.35, pitch = { 0.95, 1.15 }, range = 60, stopAfter = 2.5, gap = 1 },
	TribeJoin = { ids = { 9113892365 }, volume = 0.6, pitch = { 1, 1 }, gap = 2 },
	EruptionWarning = { ids = { 9048840285 }, volume = 0.7, pitch = { 1, 1 }, length = 14, gap = 5 },
	MeteorShower = { ids = { 9119447936 }, volume = 0.6, pitch = { 1, 1 }, gap = 5 },
	BossHorn = { ids = { 1845411462 }, volume = 0.6, pitch = { 1, 1 }, length = 12, gap = 5 },
	-- Rewards panel: a bright sting on claim, then a coin tick for each shell that
	-- lands on the counter (Rewards.lua raises the pitch as they land).
	RewardClaim = { ids = { 9116395089 }, volume = 0.55, pitch = { 1.12, 1.12 }, gap = 0.4 },
	RewardCoin = { ids = { 127645268874265 }, volume = 0.3, pitch = { 1, 1 }, gap = 0.03, stopAfter = 0.5 },
	RewardItem = { ids = { 9120873380, 9120873624 }, volume = 0.5, gap = 0.4 },
	QuestComplete = { ids = { 1836473422 }, volume = 0.5, pitch = { 1, 1 }, stopAfter = 6, gap = 1 },

	-- Interface
	Click = { ids = { 15675032796 }, volume = 0.35, pitch = { 0.97, 1.03 }, gap = 0.05 },
	PanelOpen = { ids = { 15675037413 }, volume = 0.35, pitch = { 0.97, 1.03 } },
	Error = { ids = { 17208353912 }, volume = 0.5, pitch = { 1, 1 }, gap = 0.3 }, -- red notification
	NotifyGood = { ids = { 17208361335 }, volume = 0.4, pitch = { 1, 1 }, gap = 0.3 }, -- green notification
	NotifyInfo = { ids = { 17208372272 }, volume = 0.35, pitch = { 1, 1 }, gap = 0.3 }, -- plain notification
	WorldNews = { ids = { 17208372272 }, volume = 0.4, pitch = { 0.85, 0.85 }, gap = 0.5 }, -- a server-wide announcement
	BagFull = { ids = { 9113822335, 9113822269 }, volume = 0.5, gap = 0.4, layer = "Error" },
	Locked = { ids = { 9116324156 }, volume = 0.45, stopAfter = 0.7, gap = 0.4, layer = "Error" },
	NotEnough = { ids = { 17208353912 }, volume = 0.5, pitch = { 0.8, 0.85 }, gap = 0.3 },
	TribeLeave = { ids = { 17208353912 }, volume = 0.45, pitch = { 0.75, 0.8 }, gap = 0.5 },
	TribeInvite = { ids = { 17208361335 }, volume = 0.45, pitch = { 1.1, 1.15 }, gap = 0.5 },
	-- An NPC greets you: a few quick babble blips, pitched to that NPC (Audio.greet).
	NpcBlip = { ids = { 15675055424 }, volume = 0.4, pitch = { 1, 1 }, gap = 0.04, stopAfter = 0.25 },

	-- World events
	Rumble = { ids = { 9112795463 }, volume = 0.7, stopAfter = 6, gap = 2 },
	Eruption = { ids = { 9120769331 }, volume = 1, pitch = { 0.7, 0.8 }, near = 80, range = 2500, gap = 1 },
	Boom = { ids = { 9120769331 }, volume = 0.9, pitch = { 0.85, 1 }, near = 60, range = 1500, gap = 0.3 },
	SmallImpact = { ids = { 9125869797 }, volume = 0.6, pitch = { 0.7, 0.9 }, range = 300 },
	FireballWhoosh = { ids = { 12222095 }, volume = 0.5, range = 400, gap = 0.2 },
	MeteorWhoosh = { ids = { 9120698415, 9120697823 }, volume = 0.6, pitch = { 0.7, 0.9 }, near = 60, range = 1500, gap = 0.3 },

	-- Wildlife calls (AnimalCalls below)
	BoarGrunt = { ids = { 9117344600, 9117352464 }, volume = 0.5, range = 70, gap = 1.5 },
	BoarSqueal = { ids = { 9117369876 }, volume = 0.5, range = 90, stopAfter = 1.5, gap = 0.8 },
	GoatBleat = { ids = { 9113443288, 9113443291 }, volume = 0.45, range = 70, gap = 2 },
	GoatHurt = { ids = { 9113442867 }, volume = 0.5, range = 80, gap = 0.8 },
	WolfHowl = { ids = { 9120789309, 9120789596 }, volume = 0.45, range = 200, gap = 30, length = 11 },
	CrabClick = { ids = { 9113957586, 9125467664 }, volume = 0.4, range = 50, gap = 2 },
	CrawlerHiss = { ids = { 9125471823 }, volume = 0.5, range = 80, gap = 3 },
	BeetleBuzz = { ids = { 9113977177 }, volume = 0.4, range = 60, gap = 3 },
	BossRoar = { ids = { 9113980319, 9113980480 }, volume = 0.8, pitch = { 0.7, 0.85 }, range = 250, gap = 8 },
} :: { [string]: Sfx }

-- NPC voices -------------------------------------------------------------------
-- Talking blips for the dialogue box (client NpcDialogue.lua): one blip per letter or
-- two, like an old RPG. Waves are our own synthesized blips (assets/sounds/voice_*.wav,
-- made by assets/sounds/make_voices.py). Upload them in Studio (Asset Manager >
-- Bulk Import) and paste each id here; while an id is 0 the voice uses the Roblox UI
-- blip (Sfx.NpcBlip) with an effect standing in for the wave's character.
--   plain: square wave, clear and classic.   soft: triangle, gentle and round.
--   gruff: buzzy saw, low and rough.         bubbly: a quick rising "bloop".
Sounds.VoiceWaves = { plain = 0, soft = 0, gruff = 0, bubbly = 0 }

-- pitch: playback speed (1 = the wave as made). rate: seconds per letter (smaller is
-- faster talk). echo: a cave-like reverb. volume: 0..1. An NPC not listed gets the
-- default voice at its own pitch, worked out from its name.
Sounds.Voices = {
	default = { wave = "plain", pitch = 1, rate = 0.032, volume = 0.3 },
	["Quest Master"] = { wave = "plain", pitch = 0.92, rate = 0.033 },
	["Supply Trader"] = { wave = "soft", pitch = 1.12, rate = 0.03 },
	["Dock Trader"] = { wave = "plain", pitch = 0.82, rate = 0.034 },
	["Hill Trader"] = { wave = "gruff", pitch = 0.95, rate = 0.034 },
	["Pleb Trader"] = { wave = "plain", pitch = 1.22, rate = 0.026 },
	["Fisher"] = { wave = "soft", pitch = 0.88, rate = 0.036 },
	["Farmer"] = { wave = "soft", pitch = 1.02, rate = 0.035 },
	["Hunter"] = { wave = "gruff", pitch = 1.1, rate = 0.03 },
	["Ore Trader"] = { wave = "gruff", pitch = 0.85, rate = 0.036 },
	["Star Merchant"] = { wave = "bubbly", pitch = 1.3, rate = 0.03 },
	["Rich Trader"] = { wave = "plain", pitch = 1.05, rate = 0.042 },
	["Pearl Diver"] = { wave = "bubbly", pitch = 1.12, rate = 0.03 },
	["Drowned Hermit"] = { wave = "bubbly", pitch = 0.7, rate = 0.046, echo = true },
	["Vault Keeper"] = { wave = "gruff", pitch = 0.72, rate = 0.044, echo = true },
	["Reaper"] = { wave = "gruff", pitch = 0.58, rate = 0.052, echo = true },
	["Blacksmith"] = { wave = "gruff", pitch = 0.78, rate = 0.036 },
	["Fish"] = { wave = "bubbly", pitch = 1.5, rate = 0.026 },
	["Curio Dealer"] = { wave = "soft", pitch = 1.35, rate = 0.03, echo = true },
}

-- What a node sounds like when hit, matched on its NodeType (first match wins).
Sounds.NodeHits = {
	{ "Pine", "ChopWood" },
	{ "Palm", "ChopWood" },
	{ "Tree", "ChopWood" },
	{ "Sunfruit", "ChopWood" },
	{ "Bush", "HitBush" },
	{ "Crop", "HitBush" },
	{ "Wild", "HitBush" },
	{ "Slime", "HitSlime" },
	{ "Moonstone", "HitCrystal" },
	{ "Amethyst", "HitCrystal" },
	{ "Diamond", "HitCrystal" },
	{ "Crystal", "HitCrystal" },
	{ "Vein", "HitMetal" },
	-- everything else (boulders, spires, seals): HitStone
}

-- Special ores hum while you're near one: NodeType (substring) -> Ambience key.
-- OreAuraRange: studs before it starts; the closest one sets the loudness.
Sounds.OreAuras = {
	{ "Moonstone", "MoonstoneAura" },
	{ "Obsidian", "ObsidianAura" },
	{ "Amethyst", "AmethystAura" },
	{ "Sunstone", "SunstoneAura" },
}
Sounds.OreAuraRange = 45

-- Notices: the first rule whose words appear in the message (and whose style
-- matches, if it has one) picks the sound. Anything else: Error / NotifyGood / NotifyInfo.
Sounds.NoticeSounds = {
	{ match = "too full", sound = "BagFull" },
	{ match = "bag", style = "warn", sound = "BagFull" },
	{ match = "reach level", sound = "Locked" },
	{ match = "level", style = "warn", sound = "Locked" },
	{ match = "locked", sound = "Locked" },
	{ match = "not enough", sound = "NotEnough" },
	{ match = "can't afford", sound = "NotEnough" },
} :: { { match: string, style: string?, sound: string } }

-- Animal noises now and then when one is near you (AnimalType -> Sfx).
Sounds.AnimalCalls = {
	Boar = "BoarGrunt",
	Goat = "GoatBleat",
	Wolf = "WolfHowl",
	Crab = "CrabClick",
	CaveCrawler = "CrawlerHiss",
	CinderBeetle = "BeetleBuzz",
	CrawlerQueen = "BossRoar",
	CrystalWarden = "BossRoar",
	MagmaGolem = "BossRoar",
} :: { [string]: string }

-- An extra yelp when you hit one (AnimalType -> Sfx), on top of the hit.
Sounds.AnimalHurt = {
	Boar = "BoarSqueal",
	Goat = "GoatHurt",
} :: { [string]: string }

return Sounds
