-- The traders. You bring every material; they do the work.
-- The wandering merchant sells crates and the rare crate-only materials. They move through the day: dawn, day, dusk and night each
-- find them on a different island, with a different few things on offer.
--   workspace attributes (for the client): MerchantPlace (island), MerchantStock
--   ("id,id,id,id"), MerchantUntil (the phase that ends their stay, e.g. "dusk").
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Recipes = require(Shared.Recipes)
local Remotes = require(Shared.Remotes)

local Traders = {}

export type Spot = { cf: CFrame, place: string }

local PHASES = {
	{ name = "dawn", from = 5 },
	{ name = "day", from = 11 },
	{ name = "dusk", from = 17 },
	{ name = "night", from = 22 },
}
local STOCK_SIZE = 4
local REACH = 18

local list: { string } = {}
local traderOf: { [string]: any } = {}
for _, r in Recipes do
	if r.trader == true then
		table.insert(list, r.id)
	end
	if r.trader then
		traderOf[r.id] = r.trader
	end
end

-- The traders who stay put: the Reaper, the Blacksmith and the Fish. Each makes only
-- the recipes whose trader is their kind, all the time.
Traders.NAMES = { reaper = "the Reaper", blacksmith = "the Blacksmith", fish = "the Fish" }
local stations: { [string]: { BasePart } } = {}
function Traders.addStation(kind: string, at: BasePart)
	stations[kind] = stations[kind] or {}
	table.insert(stations[kind], at)
	workspace:SetAttribute("TraderAt_" .. kind, at.Position)
end

local merchant: Model? = nil
local spots: { Spot } = {}
local stock: { [string]: boolean } = {}
local cycle = 0

local function phaseAt(clock: number): number
	for i = #PHASES, 1, -1 do
		if clock >= PHASES[i].from then
			return i
		end
	end
	return #PHASES -- before dawn: still night
end

local function moveTo(phase: number)
	if not merchant or #spots == 0 then
		return
	end
	cycle += 1
	local spot = spots[(cycle - 1) % #spots + 1]
	merchant:PivotTo(spot.cf)
	-- Four things this stop, rotating through everything so each comes round often.
	table.clear(stock)
	local ids = {}
	for j = 0, STOCK_SIZE - 1 do
		local id = list[((cycle - 1) * STOCK_SIZE + j) % #list + 1]
		if not stock[id] then
			stock[id] = true
			table.insert(ids, id)
		end
	end
	local nextPhase = PHASES[phase % #PHASES + 1].name
	workspace:SetAttribute("MerchantPlace", spot.place)
	workspace:SetAttribute("MerchantStock", table.concat(ids, ","))
	workspace:SetAttribute("MerchantUntil", nextPhase)
	workspace:SetAttribute("MerchantAt", spot.cf.Position)
	-- Every sighting goes in the chat and gets a big banner (client: WorldEvent "merchant").
	Remotes.WorldEvent:FireAllClients("The wandering merchant has set up on " .. spot.place .. " until " .. nextPhase, "merchant")
end

-- spots: where the merchant can stand. model: the merchant and their stall, built
-- by WorldBuilder (pivot at the ground in front of the stall).
function Traders.start(model: Model, where: { Spot })
	merchant = model
	spots = where
	if #spots == 0 or #list == 0 then
		return
	end
	-- Shuffle the route once per server so it isn't the same every game.
	local rng = Random.new()
	for i = #spots, 2, -1 do
		local j = rng:NextInteger(1, i)
		spots[i], spots[j] = spots[j], spots[i]
	end
	local current = phaseAt(Lighting.ClockTime)
	moveTo(current)
	task.spawn(function()
		while true do
			task.wait(2)
			local p = phaseAt(Lighting.ClockTime)
			if p ~= current then
				current = p
				moveTo(p)
			end
		end
	end)
end

-- May this player make this recipe here, right now?
function Traders.canCraft(player: Player, recipeId: string): (boolean, string?)
	local kind = traderOf[recipeId]
	if type(kind) == "string" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, at in stations[kind] or {} do
			if root and (at.Position - root.Position).Magnitude <= REACH then
				return true, nil
			end
		end
		return false, "Bring the materials to " .. (Traders.NAMES[kind] or "the trader")
	end
	if not stock[recipeId] then
		return false, "The merchant isn't offering that right now. Check back at " .. (workspace:GetAttribute("MerchantUntil") or "the next stop")
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not merchant or not root or (merchant:GetPivot().Position - root.Position).Magnitude > REACH then
		return false, "Bring the materials to the wandering merchant on " .. (workspace:GetAttribute("MerchantPlace") or "one of the islands")
	end
	return true, nil
end

Traders.players = Players
return Traders
