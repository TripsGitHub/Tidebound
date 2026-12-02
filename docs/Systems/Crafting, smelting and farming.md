# Crafting, smelting and farming

Files: `src/shared/Recipes.lua`, `src/server/Crafting.lua`, `src/client/InventoryScreen.lua` (press C), `src/server/Smelting.lua`, `src/server/Farming.lua`, `src/shared/Items.lua` (Items.CROPS).

## Crafting
- Press C: craft panel on the left, bag on the right. Tabs: Tools (25 recipes), Armour (25), Buildables (32).
- Crafting checks your level and bag space, takes the materials and gives the item; 8 XP per craft.
- Recipe levels in Recipes.lua are on a 1-20 scale and become real levels via `Config.ScaleLevel` (see [[Items and tiers]]). Every cost is multiplied by 0.75 and rounded up; low-value recipes by 0.6 (Recipes.lua `LOW_VALUE` plus every `_floor`, `_roof`, `_chest` and `_surface`): campfire, torch, ladder, bed, plant box, spike trap, lamp, storage chest, arrows, wood club, wood bow, wood shield, leather bag, wood and stone carts, log raft, wood armour. Examples: Wooden Base 23 logs (was 26), Wooden Wall 6 (was 7), Wooden Floor 4 (was 6), Campfire 2 logs 2 sticks 2 stone.
- Key unlock levels (real): Campfire 1, Wooden Harvester 1, Plant Box 2, Log Raft 2, Wooden Base, Wall and Storage Chest 4, Wooden Gate and Stone Harvester and Stone Sword 6, Stone Base 20 (the Tribe Totem has no recipe: the chief places it from the tribe page), Maw Key 24 (3 Key Fragments, 4 Gold Bars before the 0.75), Large Stone Base 37.
- Recipes with `trader` set can only be made at that trader (see [[Traders and shop]]).

## Smelting (campfires)
- Drop items into a lit fire (within 6 studs). They come back out one at a time:
  silver ore -> silver bar 4s, gold ore -> gold bar 5s, sunstone -> sunsteel bar 6s, raw meat -> cooked meat 3s, raw fish -> cooked fish 2.5s, mushroom -> roast mushroom 2s, potato -> baked potato 3s.
- Fuel: log 40s, stick 12s, leaves 5s, coconut 8s. A new fire starts with 60s, holds at most 600s.
- Different things cook side by side. Each fire shows a fuel bar and one bar per item line.
- Diamond, Amethyst, Obsidian and Moonstone are used raw (no smelting).

## Farming (Plant Box)
- Plant a seed; three growth stages (sprouts, leafy, ripe); harvest gives crop and seeds back.
- Carrot 120s (2-4, seeds 1-2), Potato 150s (2-4, seeds 1-2), Watermelon 240s (1-2, seeds 1-3), Coconut 300s (3-5 coconuts; a coconut is its own seed), Slime 200s (1-2 of green 50 / blue 30 / pink 15 / gold 5 weight, 1 spore back).
- Growth is saved as seconds grown, so time offline neither helps nor hurts. Plant boxes save with the base.

Related: [[Building and gates]], [[Survival]]
