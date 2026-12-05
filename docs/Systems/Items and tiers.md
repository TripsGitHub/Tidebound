# Items and tiers

- Gear equip limits (2026-12-05): `GearAccess.lua` permits one material tier ahead of the player's crafting progression (`Config.GearTierAllowance = 1`). Equip levels: Wood/Stone 1, Silver 6, Gold 16, Sunsteel 28, Diamond 43, Amethyst 48, Obsidian 65, Lunar 71, Aqua 84. Applies to tools, weapons, armour, shields and bags; crafting requirements stay unchanged. Non-material specialist/relic gear uses its recipe's material band. Lucky Starter gear remains usable at level 1.

Files: `src/shared/Items.lua` (every item), `src/shared/Tiers.lua` (tier list and colours), `src/shared/Ores.lua`, `src/shared/Recipes.lua`, `src/shared/ItemModels.lua` (3D models), `src/shared/ArmourModels.lua`.

## Tiers (rank order)
| Rank | Tier | Ore | Mined from | Gear level* | Sword dmg | Harvester dmg | Set defence |
|---|---|---|---|---|---|---|---|
| 1 | Wood | - | trees | 1 | 16 | 8 | 15% |
| 2 | Stone | stone | boulders | 6 to 12 | 22 | 11 | 24% |
| 3 | Silver | Silver Ore | Silver Vein (power 3) | 16 | 29 | 14 | 34% |
| 4 | Gold | Gold Ore | Gold Vein (power 4) | 28 | 36 | 17 | 43% |
| 5 | Sunsteel | Sunstone | Sunstone Vein (power 5) | 43 | 43 | 20 | 52% |
| 6 | Diamond | Diamond | Diamond Cluster (power 6) | 48 | 50 | 23 | 61% |
| 7 | Amethyst | Amethyst | Amethyst Geode (power 7) | 65 | 57 | 26 | 71% |
| 8 | Obsidian | Obsidian | Obsidian Spire (power 8), eruptions only | 71 | 64 | 29 | 80% |
| 9 | Lunar | Moonstone | Moonstone Cluster (power 9), meteor showers only | 84 | 71 | 32 | 89% |
| 10 | Aqua (id `tidecaller`, mythic) | - | made by the Fish trader | - | 130 | 35 | 91% |
Extra tier: Slime (armour only, 30% set, strong vs beasts, weak vs players).
*Real level = `Config.ScaleLevel(recipe level)`; recipes are written on a 1-20 scale (`floor(1 + (L-1)^1.5 + 0.5)`: 7->16, 10->28, 13->43, 14->48, 17->65, 18->71, 20->84). Some pieces in a tier need the next step up.

- Sword damage: rank 1 is 16, else `22 + 7*(rank-2)`. Harvester damage `8 + 3*(rank-1)`; gather power wood/stone = rank+1, plant = max(2, rank), slime = rank.
- Set defence: `0.15 + 0.74*(rank-1)/8` (Aqua 0.91), split across helmet, body, legs, boots and shield by share. Total worn defence is capped at 92% (Inventory.defense).
- `Items.ARMOUR_VS` leans each set vs mobs and players: wood 1.0/0.95, stone 1.05/0.95, silver 1.0/1.03, gold 0.97/1.05, sunsteel 1.05/0.97, diamond 1.02/1.02, amethyst 0.97/1.06, obsidian 1.04/1.06, lunar 1.0/1.0, Aqua 1.0/0.92, slime 1.6/0.5.
- Cooldowns: at the end of Items.lua melee tools are multiplied by Config.MeleeSwingScale (1.15, Island Tribes pace) and bows/crossbows by Config.RangedSwingScale (0.75). Sword 0.65 -> 0.75s, club 0.6 -> 0.69s, harvester 0.55 -> 0.63s, Aqua sword 0.5 -> 0.58s.
- Bows and crossbows (`Items.BOWS`, damage / range / arrow speed / cooldown before the 0.75): wood 14/160/110/0.9, silver 22/180/130/0.9, gold 30/200/150/0.85, sunsteel 38/220/170/0.85, diamond 48/250/200/1.0, amethyst 68/290/240/0.95, obsidian 80/310/260/0.95, lunar 94/340/290/0.9. From Diamond up they are crossbows. Each shot uses one Arrow.
- Lunar gear is heavy (Appearance.lua): each worn piece or held Lunar tool costs 0.6 walk speed and 2.2 jump power. Bags never weigh you down.
- Tool classes (`item.class`, set at the end of Items.lua): weapon (slash swing), ranged (bows), harvest (rock, harvesters). `breaksBuilds` is true for weapon and ranged; see [[Building and gates]].
- Slots: head, body, legs, feet, shield, bag.
- Bags (`bagSize`): no bag 60 (Config.BaseBagSize), Leather Bag 100, Explorer Pack 160, Silver 200, Gold 250, Sunsteel 310, Diamond 380, Amethyst 550, Obsidian 650, Lunar 800, Aqua 1200, Warden Pack 1000.
- Trader gear: see [[Traders and shop]]. Boss parts: see [[Animals and bosses]].

Related: [[Combat and PvP]], [[Crafting, smelting and farming]]
