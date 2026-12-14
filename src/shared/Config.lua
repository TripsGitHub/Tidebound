-- Tuning numbers for the whole game. Change a value here and press Play to try it.
local Config = {}

-- Survival (hunger is the only survival stat for now)
Config.MaxHunger = 100
Config.HungerDrainPerSecond = 1 / 8 -- full to empty in about 13 minutes
Config.StarveDamagePerSecond = 0.4 -- percent of max health a second: an empty bar takes about 4 minutes to kill you
Config.StarveGrace = 20 -- seconds of empty hunger before it starts to hurt
Config.FoodHealScale = 1.5 -- food heals this much more than its listed heal (no passive regen)

-- Carrying
Config.BaseBagSize = 60 -- how many items you can carry with no bag equipped

-- Reach
-- Two ways to hit, like Island Tribes:
--  * Click: point at a tree, rock, animal or player and click. It lands as long as
--    the nearest solid part of it is within reach; you turn to face it as you swing.
--  * Contact: swing without pointing at anything and your tool hits whatever it
--    touches: the nearest thing right in front of you.
-- Matched to Island Tribes (Miles's "ideal reach" clip, 2026-12-01): you chop a palm
-- from about 13 studs away, measured from your middle to the trunk's nearest side.
Config.HitRange = 14 -- click reach (studs) to a tree, rock or animal's nearest part
Config.PvpRange = 12 -- click reach to another player's body
Config.ContactRange = 6.5 -- what your swinging tool touches
Config.AimDot = 0.2 -- contact hits only land in front of you (about 80 degrees either side)
Config.HeldScale = 1.3 -- tools in your hand are drawn this much bigger
-- Swing rate, matched to Island Tribes (Miles's clips, 2026-12-01): holding click
-- with a club swings about every 0.7 to 0.75 seconds. Every melee tool's cooldown in
-- Items.lua is multiplied by MeleeSwingScale (a sword 0.65 -> 0.75s, a club
-- 0.6 -> 0.69s, a harvester 0.55 -> 0.63s); bows and crossbows by RangedSwingScale.
Config.MeleeSwingScale = 1.15
Config.RangedSwingScale = 0.75
Config.PickupRange = 18 -- how far you can pick up dropped items from
Config.BuildRange = 36 -- how far away you can place a structure
Config.SeaLevel = 0 -- the top of the sea (WorldBuilder fills water up to y = 0); bases can float on it
Config.InteractRange = 18 -- how far away a click (or tap) uses a thing: gates, chests, traders (Interact.lua, Use.lua)
Config.GridSize = 2 -- structures snap to this grid
Config.MaxStructures = 250 -- per player; saved and rebuilt when you come back
Config.MaxLooseStructures = 120 -- per player, built away from their base (not saved)
Config.ChestCapacity = 400 -- items one storage chest holds
Config.SpawnNoBuildRadius = 25 -- nobody can build right on top of the spawn

-- Drops
Config.DropScale = 1.3 -- items on the ground are drawn this much bigger than their icon model
Config.DropLifetime = 180 -- seconds before an item on the ground disappears
Config.LootSackLifetime = 300

-- Combat
Config.UnarmedDamage = 5
-- Against players, weapon damage is flattened a little so the best gear can't
-- one-shot (a 71-damage Lunar Sword does 52 before armour). Beasts and bosses still
-- take the full listed damage.
function Config.pvpDamage(damage: number): number
	return math.min(damage, 10 + damage * 0.6)
end
-- Armour blocks exactly the % it shows against players, but stronger weapons pierce
-- part of it, so a low-tier blade barely scratches end-game armour while end-game
-- weapons still beat it. Pierce grows with the weapon's listed damage: none at 16
-- (Wood Sword), about 5% for a Stone Sword, up to 50% at a Lunar Sword (71) and above.
Config.PvpPierceFrom = 16
Config.PvpPiercePerDamage = 0.5 / 55
Config.PvpPierceMax = 0.5
function Config.pvpPierce(damage: number): number
	return math.clamp((damage - Config.PvpPierceFrom) * Config.PvpPiercePerDamage, 0, Config.PvpPierceMax)
end
-- Share of a PvP hit that gets through `defense` (the victim's armour vs players).
function Config.pvpHit(damage: number, defense: number): number
	return Config.pvpDamage(damage) * (1 - defense * (1 - Config.pvpPierce(damage)))
end
Config.SoulCooldown = 30 -- seconds between eating Souls
-- Food heals over time from a pool, one chunk every 0.5s (Survival.lua): 1.2 a tick is
-- 2.4 health a second (an empty 100 bar takes about 40 seconds). Same rate in and out
-- of combat.
Config.HealChunk = 1.2
Config.CombatHealChunk = Config.HealChunk
-- Combat (Island Tribes rules): hitting or being hit by a player tags you "in combat"
-- for CombatTagSeconds. Leaving the game while tagged drops your held tool and armour
-- where you stood.
Config.CombatTagSeconds = 15
Config.RespawnDelay = 6 -- seconds from dying to washing ashore (the screen circles shut meanwhile)
-- Flat icons drawn for the damage markers and the in-combat badge (assets/icons,
-- uploaded to Roblox). 0 = not uploaded yet: a drawn stand-in is used instead.
Config.Icons = {
	hitSwords = 120427740248404,
	hurtHeart = 71170189163229,
	healHeart = 120268828857820,
}
Config.BaseAir = 30 -- seconds of air under water with no diving gear (masks add more)
Config.AirRefillRate = 6 -- air comes back this many times faster than it runs out
Config.DrownDamagePerSecond = 4 -- once air runs out: a full 100 health lasts 25s

-- Progression
-- Levels run to 100. Early levels come every minute or two, and the gaps grow
-- gently (level 50 to 51 is about four times level 10 to 11, not dozens of times).
Config.MaxLevel = 100
Config.GearTierAllowance = 1 -- found gear may be equipped one material tier early
function Config.XpForLevel(level: number): number
	-- XP needed to go from `level` to `level + 1`.
	return math.floor(10 + level * 4 + level * level * 0.06)
end
-- Bonus XP while you're new: double up to level 10, easing back to normal by 30.
function Config.XpBonus(level: number): number
	if level < 10 then
		return 2
	elseif level < 30 then
		return 1 + (30 - level) / 20
	end
	return 1
end
-- XP for each piece a campfire smelts, by what goes in (rarer ore, more XP).
Config.SmeltXp = { silver_ore = 10, gold_ore = 18, sunstone = 30, raw_meat = 3, raw_fish = 3, mushroom = 2, potato = 2 }
function Config.ScaleLevel(level: number): number
	-- Recipes and ores are written on a 1-20 scale: spread over levels 1-85, leaving
	-- the last levels for the very end. Wood 1-5, stone about 8-15.
	if level <= 1 then
		return 1
	end
	return math.floor(1 + (level - 1) ^ 1.5 + 0.5)
end

-- Items you get for reaching a level: a little help early on, no crates until 30.
-- From level 30: a crate every 10 levels, plus a few Shells every level (Progression).
Config.LevelRewards = {
	[3] = { berries = 3 },
	[6] = { cooked_meat = 2 },
	[10] = { leather = 2 },
	[15] = { aqua_mask = 1 },
}
-- Which crate a level-up hands out: the loot matches the level you reached, so early
-- crates hold early materials and late crates hold late ones.
function Config.crateForLevel(level: number): string
	if level >= 80 then
		return "mythic_crate"
	elseif level >= 50 then
		return "epic_crate"
	elseif level >= 20 then
		return "rare_crate"
	end
	return "supply_crate"
end
function Config.rewardsFor(level: number): { [string]: number }
	local listed = Config.LevelRewards[level] or {}
	local r = {}
	for id, n in listed do
		-- "supply_crate" in the table means "the crate for this level".
		local key = if id == "supply_crate" then Config.crateForLevel(level) else id
		r[key] = (r[key] or 0) + n
	end
	if level >= 20 and level % 10 == 0 then
		local crate = Config.crateForLevel(level)
		r[crate] = (r[crate] or 0) + 1
	end
	return r
end
-- Shells for reaching a level: none for the first few, then a quarter of the level.
function Config.levelShells(level: number): number
	return math.floor(level / 3) + 2
end
-- Hotbar slots grow with your level: 5 to start, up to 10.
Config.HotbarSlots = { { 1, 5 }, { 25, 6 }, { 60, 7 }, { 100, 8 }, { 150, 9 }, { 200, 10 } }
function Config.hotbarSlotsFor(level: number): number
	local n = 5
	for _, step in Config.HotbarSlots do
		if level >= math.min(step[1], Config.MaxLevel) then
			n = step[2]
		end
	end
	return n
end
Config.XpPerCraft = 8

-- World
Config.DayLengthSeconds = 720 -- one full day/night cycle (12 minutes)
-- Every trader restocks at once on this clock (Wanderers.lua): 180s is four restocks a
-- day, so at least one always lands at night (night-only stock).
Config.TraderRestockSeconds = 180
Config.FreshDaySeconds = 480 -- a new server stays at 9 in the morning this long before time moves

-- Optional assets. Paste an id like "rbxassetid://1234567890" to turn one on.
-- Animations must be published from your own Roblox account (see README).
Config.Animations = {
	Swing = "",
}
-- Sounds now live in shared Sounds.lua (music, ambience and effects); a name here
-- that Sounds.lua doesn't have still plays.
Config.Sounds = {
	ChopWood = "",
	HitStone = "",
	HitFlesh = "",
	Pickup = "",
	TreeFall = "",
}

-- The loading and start screens (client Loading.client.lua): the logo and the key
-- art (assets/ui/title_logo.png and loading_art.png, uploaded as images). "" falls
-- back to a text logo and a plain gradient.
Config.TitleLogo = "rbxassetid://78301573550116"
Config.LoadingArt = "rbxassetid://103818707287428"

Config.StartingShells = 0

-- World events (see src/server/Events.lua). Times are in seconds.
-- Aim: one event is worth sailing over for (a good haul for whoever shows up), but
-- not so much that a single eruption or shower sets a player up for good.
Config.Events = {
	EruptionEvery = { 900, 1500 }, -- Ember Isle erupts every 15-25 minutes, leaving Obsidian
	EruptionWarning = 20, -- rumbling before it blows
	EruptionSpires = { 6, 9 }, -- Obsidian Spires thrown out of the crater onto the slopes
	EruptionLasts = 360, -- unmined spires crumble after this long
	-- A spire left alone cracks and sheds flakes of obsidian: one every SpireFlakeEvery
	-- seconds, up to SpireFlakes, each adding SpireFlakeOre to what it gives when it
	-- breaks. Break it straight away for the base 2-4; wait the full time for about
	-- three times that (if nobody else gets there first).
	SpireFlakeEvery = 45,
	SpireFlakes = 6,
	SpireFlakeOre = { 1, 2 },
	LavaBombs = 60, -- molten rocks rained over the island as it blows
	LavaBombObsidian = 0.3, -- chance each one leaves 1-2 Obsidian where it lands
	MeteorChance = 0.08, -- chance each night brings a meteor shower (Moonstone): much rarer than eruptions
	Meteors = { 2, 4 }, -- each lands at a random point of interest (landmark or outpost)
	MeteorLoot = 3, -- a meteor's Moonstone Cluster gives this many times a normal one (6-12)
}

-- Tribe Totem (Building.lua payout loop, Tribes.spawnFor). Every TotemPayEvery
-- seconds each online tribe member gets min(TotemCap, 1 + floor(age / TotemStep))
-- Shells, so the longer it stands the more it pays. Breaking it starts the count over.
Config.TotemPayEvery = 120
Config.TotemStep = 600
Config.TotemCap = 12
Config.TotemSpawnRadius = 10 -- tribe mates wake up this far (give or take) from their totem

-- Daily claims advance without losing progress on missed days. Playtime is per UTC
-- day, across sessions, and pauses after two minutes without server-seen activity.
-- Playtime milestones are claimed by hand in the Rewards panel; unclaimed ones are
-- paid automatically when the day rolls over. DailyItems / item: a bonus item on top.
Config.Rewards = {
	Daily = { 15, 20, 25, 30, 40, 50, 75 },
	DailyItems = { [7] = { item = "supply_crate", amount = 1 } },
	Playtime = { { seconds = 600, shells = 10 }, { seconds = 1200, shells = 20 }, { seconds = 1800, shells = 30, item = "supply_crate", amount = 1 } },
	IdleGrace = 120,
}

return Config
