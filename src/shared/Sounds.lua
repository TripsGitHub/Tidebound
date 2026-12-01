--!strict
-- Every sound in the game: music, ambience and effects (played by client Audio.lua).
--
-- All of these come from Roblox's own licensed libraries in the Creator Store, free
-- to use in any Roblox experience: APM Music (creator "APMOfficial"), Pro Sound
-- Effects (creator "ProSoundEffects") and Roblox's own UI sounds (creator "Roblox").
-- To swap one, find a sound in Studio's Toolbox > Audio, copy its id and paste it
-- here. Several ids in a list = one is picked at random each time.
--
-- In Studio (or as an admin) press F7 in game for the sound board: every track and
-- sound listed, click one to hear it.
--
-- Volumes are 0..1 before the player's Music / Ambience / Sound effects sliders.
-- Audio.lua also evens out loudness by ear as sounds play (LevelRange).

local Sounds = {}

-- How far the automatic levelling may turn one clip down or up.
Sounds.LevelRange = { 0.45, 2.2 }

-- Music -------------------------------------------------------------------------
-- Calm moods play one piece, then a silence (MusicGap), then another. Combat,
-- Boss and the world events loop until the moment is over, then calm returns.
Sounds.MusicVolume = 1
Sounds.MusicGap = { 45, 110 } -- seconds of quiet between calm pieces
Sounds.MusicMaxSeconds = 170 -- a calm piece fades out after this long at most
Sounds.BossMusicRange = 170 -- studs from a living boss before its music starts

type Track = { id: number, name: string, volume: number?, loop: boolean?, maxLength: number? }

Sounds.Music = {
	-- The start screen.
	Title = {
		{ id = 9038610088, name = "A Heroic Legend", volume = 0.5, loop = true },
	},
	-- Daytime on the green and sandy islands: melodic adventure pieces.
	Tropical = {
		{ id = 1845459235, name = "Ocean Voyage", volume = 0.45 },
		{ id = 9048220027, name = "Ocean Voyage (world)", volume = 0.45 },
		{ id = 1840637615, name = "Island Paradise", volume = 0.45 },
		{ id = 1842303945, name = "Paradise Island (lush)", volume = 0.45 },
		{ id = 9042496567, name = "Celtic Dreamworld A", volume = 0.45 },
		{ id = 9042295159, name = "Spirit Warmth", volume = 0.45 },
		{ id = 9042293789, name = "Beginnings", volume = 0.45 },
		{ id = 1847247829, name = "Kalimba Mood A", volume = 0.45 },
		{ id = 1845379555, name = "Heroes Of Discovery", volume = 0.45 },
		{ id = 1841164922, name = "New World Discovery (c)", volume = 0.45 },
		{ id = 1841593944, name = "Enchanted Kingdom a", volume = 0.45 },
	},
	-- Night anywhere without its own night music.
	Night = {
		{ id = 9045933593, name = "The Night Sky", volume = 0.45 },
		{ id = 9048135297, name = "Night Sky (b)", volume = 0.45 },
		{ id = 1840201434, name = "Crystal Forest", volume = 0.45 },
		{ id = 1839883317, name = "Mystical Nature", volume = 0.45 },
		{ id = 9040437938, name = "Ancient Mystical Oasis A", volume = 0.45 },
		{ id = 9042294497, name = "Round About Now (No Percussion)", volume = 0.45 },
	},
	Frost = {
		{ id = 1837101228, name = "Aurora", volume = 0.45 },
		{ id = 137903174969334, name = "Frozen Landscape C", volume = 0.45 },
		{ id = 1844634116, name = "Frozen Planet", volume = 0.45 },
	},
	Ember = {
		{ id = 1847008221, name = "Volcanic Lava B", volume = 0.45 },
		{ id = 1836031777, name = "Volcano", volume = 0.45 },
		{ id = 1836855069, name = "Blue Volcano", volume = 0.45 },
	},
	Marsh = {
		{ id = 1840347319, name = "Swamp Heat", volume = 0.45 },
		{ id = 1847455564, name = "Swamp Fever", volume = 0.45 },
		{ id = 1841595283, name = "Haunted Forest d", volume = 0.45 },
	},
	Cave = {
		{ id = 1847608911, name = "Crystal Cave", volume = 0.5 },
		{ id = 1841594242, name = "Lair of the Wizard a", volume = 0.45 },
		{ id = 1844613568, name = "Cave Ghost", volume = 0.45 },
	},
	-- Fighting (you're combat-tagged). Calm music comes back after.
	Combat = {
		{ id = 1838617399, name = "Drums Of War", volume = 0.45 },
		{ id = 1843011412, name = "War Drums Of The North (Loop)", volume = 0.45 },
		{ id = 1847683499, name = "Running Faster A", volume = 0.45 },
		{ id = 1837222909, name = "Heroic Battle", volume = 0.45 },
		{ id = 1839999913, name = "Jungle Drums (b)", volume = 0.45 },
	},
	-- Near a living boss.
	Boss = {
		{ id = 1843379790, name = "Dragons", volume = 0.5 },
		{ id = 1845108839, name = "Battle Of Wonderland", volume = 0.5 },
		{ id = 1838617255, name = "Final Destruction", volume = 0.5 },
		{ id = 136589058650858, name = "Last Judgment", volume = 0.5 },
	},
	-- World events.
	EventEruption = {
		{ id = 1837843851, name = "Eruption", volume = 0.5 },
		{ id = 1837843587, name = "Fuel to the Fire", volume = 0.5 },
		{ id = 1841041703, name = "Impending Disaster (a)", volume = 0.5 },
		{ id = 135452325199113, name = "Inferno Fantastical A", volume = 0.5 },
	},
	EventMeteor = {
		{ id = 1841460294, name = "Celestial Aurora", volume = 0.5 },
		{ id = 140608090409101, name = "Gathering Of The Cosmic Swarm", volume = 0.5 },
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
	-- World events (loud on the island it's on, quieter everywhere else).
	EventEruption = { id = 9112795571, name = "Hollow Rumble 2", volume = 0.6 },
	EventMeteor = { id = 9125986076, name = "Sparkle Tone Constant High End Shimmer Spark 2", volume = 0.25 },
	-- Ore auras (see OreAuras below); not world beds.
	AuraMoonstone = { id = 9125986239, name = "Sparkle Tone Constant High End Shimmer Spark 1", volume = 0.5 },
	AuraObsidian = { id = 9112823199, name = "Lava Rumble 2", volume = 0.6, speed = 1.1 },
	AuraAmethyst = { id = 9125636599, name = "Magic Glow Constant Pulsing Warbled Hum Ring 2", volume = 0.4 },
	AuraSunstone = { id = 9119807687, name = "Synthesized Tones Energy Hum 2", volume = 0.3 },
	-- Not a bed: loops while your health is under a quarter.
	Heartbeat = { id = 9043365727, name = "HEARTBEAT 01 96BPM", volume = 0.5 },
} :: { [string]: Bed }
-- Loops that aren't world beds (Audio.lua plays these itself).
Sounds.AmbienceIsLoopOnly = {
	Heartbeat = true,
	AuraMoonstone = true,
	AuraObsidian = true,
	AuraAmethyst = true,
	AuraSunstone = true,
} :: { [string]: boolean }

-- Structures that hum where they stand: StructureType -> an Ambience key.
-- (No campfire crackle in the licensed libraries yet; add one here when found.)
Sounds.StructureLoops = {} :: { [string]: string }

-- Special ores hum where they stand (NodeType -> loop, how far it carries, and an
-- occasional one-shot on top when you're close).
Sounds.OreAuras = {
	MoonstoneCluster = { loop = "AuraMoonstone", range = 70, sparkle = "OreSparkle" },
	ObsidianSpire = { loop = "AuraObsidian", range = 60, sparkle = "OreCrackle" },
	AmethystGeode = { loop = "AuraAmethyst", range = 50, sparkle = "OreSparkle" },
	SunstoneVein = { loop = "AuraSunstone", range = 45 },
} :: { [string]: { loop: string, range: number?, sparkle: string? } }

-- Effects -----------------------------------------------------------------------
-- ids: picked at random. pitch: random playback speed range. range: studs before
-- it fades out. gap: shortest time between two of the same. stopAfter: cut a long
-- clip short (with a quick fade). layer: another effect played with it.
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
	-- Hits, by what you hit (HitByMaterial below). Short and punchy.
	HitWood = { ids = { 9125380872, 9125380870, 9113225986 }, volume = 0.55, pitch = { 0.95, 1.1 }, range = 120, stopAfter = 0.6 },
	HitStone = { ids = { 9125869504, 9125869495, 9125871199 }, volume = 0.55, pitch = { 0.95, 1.1 }, range = 120, stopAfter = 0.6 },
	HitMetal = { ids = { 9125362690, 9113133597, 9125361676 }, volume = 0.45, pitch = { 0.95, 1.1 }, range = 120, stopAfter = 0.7 },
	HitCrystal = { ids = { 9114603669, 9114603580 }, volume = 0.5, pitch = { 1.1, 1.3 }, range = 120, stopAfter = 0.6, layer = "CrystalTing" },
	CrystalTing = { ids = { 9126073001 }, volume = 0.25, pitch = { 0.9, 1.2 }, range = 120, stopAfter = 0.8 },
	HitPlant = { ids = { 9113582284, 9119232904, 9113581977 }, volume = 0.5, pitch = { 0.95, 1.15 }, range = 90 },
	HitSlime = { ids = { 9119990452, 9119990528 }, volume = 0.55, pitch = { 0.9, 1.15 }, range = 90 },
	HitCreature = { ids = { 9113502506, 9113518407 }, volume = 0.5, pitch = { 1, 1.15 }, range = 100, layer = "PunchThump" },
	HitPlayer = { ids = { 9113322770, 9113322399 }, volume = 0.5, pitch = { 1, 1.15 }, range = 100, stopAfter = 0.5, layer = "PunchThump" },
	PunchThump = { ids = { 9114078861, 9114080709 }, volume = 0.45, pitch = { 1.4, 1.6 }, range = 100, stopAfter = 0.4 },
	HitWoodStructure = { ids = { 9120888980, 9120888847 }, volume = 0.55, range = 120 },
	-- When a node is used up (BreakByMaterial below).
	TreeFall = { ids = { 9117898125, 9117898308 }, volume = 0.6, pitch = { 0.95, 1.05 }, range = 220, stopAfter = 4, gap = 0.5 },
	RockBreak = { ids = { 9125869797, 9118585978 }, volume = 0.65, pitch = { 0.85, 1 }, range = 180, gap = 0.3 },
	MetalBreak = { ids = { 9113447467 }, volume = 0.6, pitch = { 0.8, 0.9 }, range = 180, gap = 0.3, layer = "RockBreak" },
	CrystalBreak = { ids = { 9114858583, 9114858588 }, volume = 0.6, pitch = { 1, 1.2 }, range = 180, gap = 0.3, layer = "CrystalTing" },
	PlantBreak = { ids = { 9120258937, 9120258724 }, volume = 0.5, range = 120, stopAfter = 1.5, gap = 0.3 },
	Pickup = { ids = { 9113241598, 9113241463 }, volume = 0.4, pitch = { 1, 1.15 }, gap = 0.08 },

	-- Combat
	Swing = { ids = { 12222200, 9126229255 }, volume = 0.35, pitch = { 0.9, 1.15 }, range = 60 },
	BowShot = { ids = { 9113161406, 9113160887 }, volume = 0.45, range = 100 },
	Hurt = { ids = { 9114029789 }, volume = 0.4, pitch = { 0.95, 1.1 }, gap = 0.6, layer = "PunchThump" },
	Kill = { ids = { 1840271220 }, volume = 0.5, stopAfter = 3, gap = 1 },
	Death = { ids = { 1836741188 }, volume = 0.6, gap = 2, length = 14 },

	-- Crafting, building and things
	Craft = { ids = { 9120888847, 9120801590 }, volume = 0.5, pitch = { 0.95, 1.1 }, layer = "CraftDing" },
	CraftDing = { ids = { 9126073001 }, volume = 0.2, pitch = { 1, 1.1 }, stopAfter = 0.8 },
	BuildWood = { ids = { 9113225986, 9120888980 }, volume = 0.6, pitch = { 0.85, 1 }, range = 120 },
	BuildStone = { ids = { 9118634451 }, volume = 0.6, pitch = { 0.85, 1 }, range = 120 },
	Equip = { ids = { 9113837941 }, volume = 0.3, pitch = { 1, 1.2 }, stopAfter = 0.5, gap = 0.15 },
	Eat = { ids = { 9113138343, 9113959343, 9113959332 }, volume = 0.5, pitch = { 0.95, 1.15 }, gap = 0.3 },
	Splash = { ids = { 9125703162, 9125702439, 9125702803 }, volume = 0.5, range = 90, gap = 0.4 },
	ChestOpen = { ids = { 9120873380, 9120873624 }, volume = 0.5 },
	Hit = { ids = { 9120873199 }, volume = 0.5 }, -- the crate-opening screen
	Coins = { ids = { 127645268874265 }, volume = 0.45, gap = 0.2 },
	Buy = { ids = { 127645268874265 }, volume = 0.45, pitch = { 0.8, 0.85 }, gap = 0.2 },

	-- Stings (played over the music)
	LevelUp = { ids = { 9116395089 }, volume = 0.6, pitch = { 1, 1 }, gap = 1 },
	QuestComplete = { ids = { 1836473422 }, volume = 0.5, pitch = { 1, 1 }, stopAfter = 6, gap = 1 },
	TribeCreate = { ids = { 9113891133 }, volume = 0.6, pitch = { 1, 1 }, stopAfter = 4, gap = 2 },
	TribeJoin = { ids = { 9113892365 }, volume = 0.6, pitch = { 1, 1 }, gap = 2 },
	EruptionWarning = { ids = { 9048840285 }, volume = 0.7, pitch = { 1, 1 }, length = 14, gap = 5 },
	MeteorShower = { ids = { 9119447936 }, volume = 0.6, pitch = { 1, 1 }, gap = 5 },
	BossHorn = { ids = { 1845411462 }, volume = 0.6, pitch = { 1, 1 }, length = 12, gap = 5 },

	-- Interface and notices (NoticeSounds below picks one per message)
	Click = { ids = { 15675032796 }, volume = 0.35, pitch = { 0.97, 1.03 }, gap = 0.05 },
	PanelOpen = { ids = { 15675037413 }, volume = 0.35, pitch = { 0.97, 1.03 } },
	NoticeWarn = { ids = { 17208353912 }, volume = 0.45, pitch = { 0.98, 1.02 }, gap = 0.25 },
	NoticeGood = { ids = { 17208361335 }, volume = 0.4, pitch = { 0.98, 1.02 }, gap = 0.25 },
	NoticeInfo = { ids = { 17208372272 }, volume = 0.4, pitch = { 0.98, 1.02 }, gap = 0.25 },
	BagFull = { ids = { 9113822335, 9113822269 }, volume = 0.5, gap = 0.4, layer = "NoticeWarn" },
	Locked = { ids = { 9116324156 }, volume = 0.45, stopAfter = 0.7, gap = 0.4, layer = "NoticeWarn" },
	NotEnough = { ids = { 17208353912 }, volume = 0.45, pitch = { 0.8, 0.85 }, gap = 0.25 },
	TribeLeave = { ids = { 17208353912 }, volume = 0.45, pitch = { 0.75, 0.8 }, gap = 0.5 },
	TribeInvite = { ids = { 17208361335 }, volume = 0.45, pitch = { 1.1, 1.15 }, gap = 0.5 },
	TraderArrives = { ids = { 9119447936 }, volume = 0.35, pitch = { 1.1, 1.2 }, gap = 3 },

	-- Voices (Greetings below picks the pitch per person)
	VoiceShort = { ids = { 9043352328 }, volume = 0.5, gap = 0.5 },
	VoiceLong = { ids = { 9043352093 }, volume = 0.5, stopAfter = 1.4, gap = 0.5 },

	-- World events
	Rumble = { ids = { 9112795463 }, volume = 0.7, stopAfter = 6, gap = 2 },
	Eruption = { ids = { 9120769331 }, volume = 1, pitch = { 0.7, 0.8 }, near = 80, range = 2500, gap = 1 },
	Boom = { ids = { 9120769331 }, volume = 0.9, pitch = { 0.85, 1 }, near = 60, range = 1500, gap = 0.3 },
	SmallImpact = { ids = { 9125869797 }, volume = 0.6, pitch = { 0.7, 0.9 }, range = 300 },
	FireballWhoosh = { ids = { 12222095 }, volume = 0.5, range = 400, gap = 0.2 },
	MeteorWhoosh = { ids = { 9125647212, 9125646918 }, volume = 0.7, pitch = { 0.6, 0.75 }, near = 80, range = 1500, gap = 0.3 },
	OreSparkle = { ids = { 9126073001, 9126073318 }, volume = 0.25, pitch = { 0.9, 1.3 }, range = 50, gap = 0.5 },
	OreCrackle = { ids = { 9125869138 }, volume = 0.3, pitch = { 0.6, 0.8 }, range = 50, gap = 0.5 },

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

-- What things are made of ----------------------------------------------------------
-- Ores use their look in shared Ores.lua (metal or crystal). Other nodes match on
-- NodeType (first match wins; anything else is stone).
Sounds.NodeMaterials = {
	{ "Pine", "wood" },
	{ "Palm", "wood" },
	{ "Tree", "wood" },
	{ "Sunfruit", "wood" },
	{ "Bush", "plant" },
	{ "Crop", "plant" },
	{ "Wild", "plant" },
	{ "Slime", "slime" },
	{ "Crystal", "crystal" },
}
-- Structures match on StructureType (lower case); anything else is wood.
Sounds.StructureMaterials = {
	{ "stone", "stone" },
	{ "metal", "metal" },
	{ "iron", "metal" },
}
Sounds.HitByMaterial = {
	wood = "HitWood",
	stone = "HitStone",
	metal = "HitMetal",
	crystal = "HitCrystal",
	plant = "HitPlant",
	slime = "HitSlime",
	creature = "HitCreature",
	player = "HitPlayer",
} :: { [string]: string }
Sounds.BreakByMaterial = {
	wood = "TreeFall",
	stone = "RockBreak",
	metal = "MetalBreak",
	crystal = "CrystalBreak",
	plant = "PlantBreak",
} :: { [string]: string }

-- Notices: the first rule whose words appear in the message (and whose style
-- matches, if it has one) picks the sound. Anything else: NoticeWarn / Good / Info.
Sounds.NoticeSounds = {
	{ match = "crafted", sound = "Craft" },
	{ match = "refunded", sound = "NoticeInfo" },
	{ match = "too full", sound = "BagFull" },
	{ match = "bag", style = "warn", sound = "BagFull" },
	{ match = "reach level", sound = "Locked" },
	{ match = "level", style = "warn", sound = "Locked" },
	{ match = "locked", sound = "Locked" },
	{ match = "not enough", sound = "NotEnough" },
	{ match = "can't afford", sound = "NotEnough" },
} :: { { match: string, style: string?, sound: string } }

-- Talking to someone (the panel they open, or a wandering trader's name): which
-- voice clip and how high or low it's pitched, so each sounds like their own person.
Sounds.Greetings = {
	default = { sound = "VoiceShort", pitch = { 1, 1.1 } },
	quests = { sound = "VoiceLong", pitch = { 0.85, 0.9 } }, -- the Quest Master
	shop = { sound = "VoiceShort", pitch = { 1.05, 1.15 } }, -- traders
	reaper = { sound = "VoiceLong", pitch = { 0.6, 0.65 } },
	blacksmith = { sound = "VoiceShort", pitch = { 0.75, 0.8 } },
	fish = { sound = "VoiceShort", pitch = { 1.35, 1.45 } },
	merchant = { sound = "VoiceLong", pitch = { 1.1, 1.15 } }, -- the Curio Dealer
	["Pleb Trader"] = { sound = "VoiceShort", pitch = { 1.15, 1.25 } },
	Fisher = { sound = "VoiceShort", pitch = { 0.95, 1 } },
	Farmer = { sound = "VoiceLong", pitch = { 0.9, 0.95 } },
	Hunter = { sound = "VoiceShort", pitch = { 0.8, 0.85 } },
	["Ore Trader"] = { sound = "VoiceLong", pitch = { 0.75, 0.8 } },
	["Star Merchant"] = { sound = "VoiceLong", pitch = { 1.25, 1.3 } },
	["Rich Trader"] = { sound = "VoiceLong", pitch = { 0.95, 1 } },
} :: { [string]: { sound: string, pitch: { number } } }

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
