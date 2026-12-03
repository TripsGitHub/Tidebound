-- What isn't out yet. The traders and gear here are in the game but held back: their
-- items can't be found, rolled, made or traded, and their traders only say a cryptic
-- line. Set a line to false to release it.
--   aqua        Aqua (tidecaller) gear and its three materials: Star Shard, Abyss
--               Pearl, Ancient Rune (also out of crates and every trader's stock)
--   blacksmith  the Blacksmith's forged gear (Ember Cleaver, Fang Blade, Warden Pack,
--               Golem Harvester, Titan Harvester)
--   reaper      the Reaper's soul swords (Soul Sword I and II, Soul Reaver, Scythe)
--   deep        the Drowned Hermit's and Vault Keeper's trades in the deep grottos
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Recipes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Recipes"))

local Release = {}

Release.LOCKED = { aqua = true, blacksmith = true, reaper = true, deep = true }

-- Which lock each held-back trader is under (fish makes Aqua gear).
local TRADER_LOCK = { fish = "aqua", blacksmith = "blacksmith", reaper = "reaper", hermit = "deep", keeper = "deep" }

-- What a held-back trader says instead of trading.
Release.CRYPTIC = {
	fish = "Blub... the deep is still waking. Come back when the tide turns.",
	blacksmith = "The forge is cold for now. When the mountain stirs, I will have work for you.",
	reaper = "Not yet. The dead are still being counted. I will find you when it is time.",
	hermit = "The tide sealed this place long ago. You cracked it. Interesting... but what I keep is not for you. Not yet.",
	keeper = "Few have the steel for the Abyss Seal. What lies deeper is not ready for you yet.",
}

local lockOf: { [string]: string } = { star_shard = "aqua", abyss_pearl = "aqua", ancient_rune = "aqua" }
for _, r in Recipes do
	if type(r.trader) == "string" and TRADER_LOCK[r.trader] then
		lockOf[r.id] = TRADER_LOCK[r.trader]
	end
end

-- Is this item out (can be found, made and traded)?
function Release.item(id: string): boolean
	local lock = lockOf[id] or (if string.sub(id, 1, 11) == "tidecaller_" then "aqua" else nil)
	return not (lock and Release.LOCKED[lock])
end

-- Does this trader trade yet? (Only the held-back ones can say no.)
function Release.trader(kind: string): boolean
	local lock = TRADER_LOCK[kind]
	return not (lock and Release.LOCKED[lock])
end

return Release
