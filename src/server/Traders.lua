-- The special traders. You bring every material; they do the work. They never move:
-- each stands in a secret room (WorldBuilder puts them there), so they're worth
-- finding once and easy to come back to.
--   the Reaper, the Blacksmith, the Fish: the recipes whose trader is their kind
--   the Curio Dealer ("merchant"): crates and the rare crate-only materials (trader = true)
-- Wandering traders who move about and buy and sell for Shells are in Wanderers.lua.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Recipes = require(Shared.Recipes)
local Release = require(Shared.Release)

local Traders = {}

local REACH = 18

local traderOf: { [string]: string } = {}
for _, r in Recipes do
	if r.trader == true then
		traderOf[r.id] = "merchant"
	elseif r.trader then
		traderOf[r.id] = r.trader
	end
end

-- Where each special trader stands.
Traders.NAMES = { reaper = "the Reaper", blacksmith = "the Blacksmith", fish = "the Fish", merchant = "the Curio Dealer" }
local stations: { [string]: { BasePart } } = {}
function Traders.addStation(kind: string, at: BasePart)
	stations[kind] = stations[kind] or {}
	table.insert(stations[kind], at)
	workspace:SetAttribute("TraderAt_" .. kind, at.Position)
end

-- May this player make this recipe here, right now?
function Traders.canCraft(player: Player, recipeId: string): (boolean, string?)
	local kind = traderOf[recipeId]
	if not kind then
		return true, nil
	end
	if not Release.item(recipeId) then
		return false, "Not yet"
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, at in stations[kind] or {} do
		if root and (at.Position - root.Position).Magnitude <= REACH then
			return true, nil
		end
	end
	return false, "Bring the materials to " .. (Traders.NAMES[kind] or "the trader")
end

Traders.players = Players
return Traders
