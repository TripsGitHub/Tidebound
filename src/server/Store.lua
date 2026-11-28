-- The Shop: crates and cosmetics for Shells, world events for Robux (shared Store.lua).
--   player attributes: Cosmetics ("id,id"), Trail (cosmetic id), Nameplate (style).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local StoreList = require(Shared.Store)
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)
local Progression = require(script.Parent.Progression)

local Store = {}

local function owned(player: Player): { [string]: boolean }
	local set = {}
	for id in string.gmatch(player:GetAttribute("Cosmetics") or "", "[^,]+") do
		set[id] = true
	end
	return set
end

function Store.onBuy(player: Player, id: unknown)
	if type(id) ~= "string" then
		return
	end
	local e = StoreList.find(id)
	if not e then
		return
	end
	if e.item then
		if Inventory.space(player) < 1 then
			Remotes.Notify:FireClient(player, "Bag too full!", "warn")
			return
		end
		if not Progression.spendShells(player, e.price) then
			Remotes.Notify:FireClient(player, "Not enough Shells", "warn")
			return
		end
		Inventory.add(player, e.item, 1)
		Remotes.Notify:FireClient(player, "Bought a " .. Items[e.item].name .. ". Open it from your bag!", "good")
	elseif e.kind then
		local have = owned(player)
		if have[id] then
			return
		end
		if not Progression.spendShells(player, e.price) then
			Remotes.Notify:FireClient(player, "Not enough Shells", "warn")
			return
		end
		have[id] = true
		local list = {}
		for k in have do
			table.insert(list, k)
		end
		player:SetAttribute("Cosmetics", table.concat(list, ","))
		Remotes.Notify:FireClient(player, "Unlocked " .. e.name .. "!", "good")
		Store.onWear(player, id)
	elseif e.robux then
		if e.product and e.product > 0 then
			MarketplaceService:PromptProductPurchase(player, e.product)
		else
			Remotes.Notify:FireClient(player, e.name .. " isn't on sale yet", "warn")
		end
	end
end

-- Wear a cosmetic you own; wearing the one you have on takes it off.
function Store.onWear(player: Player, id: unknown)
	if type(id) ~= "string" then
		return
	end
	local e = StoreList.find(id)
	if not e or not e.kind or not owned(player)[id] then
		return
	end
	if e.kind == "trail" then
		player:SetAttribute("Trail", if player:GetAttribute("Trail") == id then nil else id)
	elseif e.kind == "nameplate" then
		player:SetAttribute("Nameplate", if player:GetAttribute("Nameplate") == e.style then nil else e.style)
	end
end

-- World events bought with Robux.
local function runEvent(id: string, buyer: Player)
	local Events = require(script.Parent.Events)
	if id == "event_meteors" then
		task.spawn(Events.meteorShower)
	elseif id == "event_eruption" then
		task.spawn(Events.erupt)
	elseif id == "event_double_xp" then
		local now = workspace:GetServerTimeNow()
		local from = math.max(now, workspace:GetAttribute("DoubleXpUntil") or 0)
		workspace:SetAttribute("DoubleXpUntil", from + 15 * 60)
	end
	Remotes.WorldEvent:FireAllClients(buyer.DisplayName .. " started a " .. (StoreList.find(id) :: any).name .. "!")
end

function Store.start()
	MarketplaceService.ProcessReceipt = function(info)
		local player = Players:GetPlayerByUserId(info.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		for _, e in StoreList.EVENTS do
			if e.product == info.ProductId and e.product > 0 then
				runEvent(e.id, player)
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

Store.runEvent = runEvent
return Store
