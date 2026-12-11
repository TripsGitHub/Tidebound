-- Places you can travel to, and the rules for getting there. One list feeds every
-- "pick a place on the map" screen (client PlacePicker.lua, server Travel.lua):
-- choosing where to wake up after dying, choosing your home among your beds, the
-- Island Selector pass and the island guides who ferry you between islands.
local Places = {}

-- Island Selector pass: travel from anywhere, out of combat, every HopCooldown
-- seconds. You stand still for HopChannel seconds first; moving or being hit stops it.
Places.HopCooldown = 300
Places.HopChannel = 3
-- Island guides (free for everyone): one trip every GuideCooldown seconds.
Places.GuideCooldown = 60
-- How long the dead get to choose before waking at their usual spot.
Places.DeathChoiceSeconds = 20

-- danger: 1 calm .. 5 deadly. theme: which island guide sails there (GUIDES below).
Places.ISLANDS = {
	{ name = "Clover Island", theme = "hills", danger = 1, colour = Color3.fromRGB(126, 176, 84), blurb = "Where everyone washes up. Gentle animals, starter trees and stone, and the Quest Master." },
	{ name = "Driftwood Cay", theme = "shore", danger = 1, colour = Color3.fromRGB(206, 178, 120), blurb = "A small cay next to Clover, full of food. A quiet place to stock up." },
	{ name = "Banana Isle", theme = "shore", danger = 1, colour = Color3.fromRGB(240, 206, 74), blurb = "Banana palms and fresh ponds. Boars inland, crabs and turtles on the sand." },
	{ name = "Coral Atoll", theme = "shore", danger = 2, colour = Color3.fromRGB(96, 200, 196), blurb = "Palms in a ring round a calm lagoon. Good fishing and shells on the beach." },
	{ name = "Pine Hills", theme = "hills", danger = 2, colour = Color3.fromRGB(88, 140, 78), blurb = "Rolling forest hills. Plenty of wood, and wolves between the trees." },
	{ name = "Stone Shelf", theme = "hills", danger = 2, colour = Color3.fromRGB(150, 146, 134), blurb = "Bare rock terraces with silver and gold veins out in the open." },
	{ name = "Tide Isle", theme = "shore", danger = 3, colour = Color3.fromRGB(72, 150, 176), blurb = "The big middle island. A bit of everything, and the place where tribes clash." },
	{ name = "Slime Marsh", theme = "marsh", danger = 3, colour = Color3.fromRGB(122, 160, 70), blurb = "A sticky bog where slimes gather. Bring a weapon and something to carry goo." },
	{ name = "Silver Crags", theme = "frost", danger = 3, colour = Color3.fromRGB(176, 190, 206), blurb = "Sharp cliffs streaked with silver. Wolf packs hunt along the ridges." },
	{ name = "Gold Mesa", theme = "ember", danger = 3, colour = Color3.fromRGB(222, 170, 72), blurb = "Sun-baked terraces with gold in the rock. Bring a Silver Harvester." },
	{ name = "Frost Isle", theme = "frost", danger = 4, colour = Color3.fromRGB(196, 222, 236), blurb = "Snow, ice and hungry wolves. Silver and gold veins for the brave." },
	{ name = "Old Ruins", theme = "marsh", danger = 4, colour = Color3.fromRGB(150, 128, 102), blurb = "Crumbled stone far to the north. Old secrets, and things that guard them." },
	{ name = "Ember Isle", theme = "ember", danger = 5, colour = Color3.fromRGB(232, 106, 56), blurb = "Late game. Cinder Beetles, obsidian and a volcano that can erupt at any time." },
}

Places.DANGER = { "Calm", "Easy", "Wild", "Harsh", "Deadly" }
Places.DANGER_COLOUR = {
	Color3.fromRGB(120, 210, 120), Color3.fromRGB(170, 214, 100), Color3.fromRGB(240, 200, 80),
	Color3.fromRGB(240, 140, 70), Color3.fromRGB(230, 80, 70),
}

-- Island guides: each stands on one island and sails only to islands of its theme.
Places.GUIDES = {
	{ name = "Shore Guide", theme = "shore", at = "Clover Island", colour = Color3.fromRGB(70, 150, 190), line = "Sand, palms and calm water. I can row you to any of the shore islands." },
	{ name = "Hill Guide", theme = "hills", at = "Tide Isle", colour = Color3.fromRGB(96, 140, 70), line = "Forest and stone, that's my trade. Where in the hills are you headed?" },
	{ name = "Frost Guide", theme = "frost", at = "Pine Hills", colour = Color3.fromRGB(160, 196, 226), line = "Wrap up warm. I know the cold waters up north better than anyone." },
	{ name = "Ember Guide", theme = "ember", at = "Stone Shelf", colour = Color3.fromRGB(214, 100, 50), line = "Heat and gold. Only fools and miners go where I sail. Which are you?" },
	{ name = "Marsh Guide", theme = "marsh", at = "Tide Isle", colour = Color3.fromRGB(110, 130, 70), line = "Bogs and old stones. Mind your step once we land." },
}

function Places.island(name: string)
	for _, isl in Places.ISLANDS do
		if isl.name == name then
			return isl
		end
	end
	return nil
end

return Places
