-- Purchases, permanent Shell unlocks and saved receipt deduplication.
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local Players = game:GetService("Players")
local STUDIO_TEST = game:GetService("RunService"):IsStudio()
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Items = require(Shared.Items)
local Catalog = require(Shared.Store)
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)
local Progression = require(script.Parent.Progression)
local Store = {}
local states, busy, lastRequest, policies = {}, {}, {}, {}

function Store.init(player)
	states[player] = { unlocks = {}, receipts = {}, starterGranted = false }
	player:SetAttribute("StudioShopTest", STUDIO_TEST)
	player:SetAttribute("CommerceReady", false)
	for _, e in Catalog.PASSES do player:SetAttribute("Pass_" .. e.id, false) end
end
function Store.load(player, saved)
	local s = states[player]
	if not s or type(saved) ~= "table" then return end
	for _, e in Catalog.PASSES do
		if type(saved.unlocks) == "table" and saved.unlocks[e.id] == true then
			s.unlocks[e.id] = true
			player:SetAttribute("Pass_" .. e.id, true)
		end
	end
	s.starterGranted = saved.starterGranted == true
	if type(saved.receipts) == "table" then
		for id, value in saved.receipts do
			if type(id) == "string" and value == true then s.receipts[id] = true end
		end
	end
end
function Store.export(player)
	local s = states[player]
	return s and { unlocks = table.clone(s.unlocks), receipts = table.clone(s.receipts), starterGranted = s.starterGranted }
end
local function save(player) return require(script.Parent.Save).save(player) end
local function notify(player, message) Remotes.Notify:FireClient(player, message, "warn") end
local function celebrate(player, e, shells)
	Remotes.StoreResult:FireClient(player, { id = e.id, title = e.name .. (if e.pass ~= nil then " unlocked!" elseif e.item then " received!" else " started!"), shells = shells or 0, item = e.item or (if e.id == "starter_pack" then "starter_crate" else nil), amount = 1, icon = e.icon })
end
local function grantStarter(player)
	local s = states[player]
	if s.starterGranted then return false end
	-- Flag, fixed currency grant and crate all share one save snapshot.
	s.starterGranted = true
	Progression.addShells(player, Catalog.StarterShells, true)
	Inventory.add(player, "starter_crate", 1, true)
	return true
end
local function grantPass(player, e, shellPurchase)
	if shellPurchase then states[player].unlocks[e.id] = true end
	player:SetAttribute("Pass_" .. e.id, true)
	local starter = e.id == "starter_pack" and grantStarter(player)
	Inventory.sync(player)
	return if starter then Catalog.StarterShells else 0
end
local function ownsPass(player, e)
	if STUDIO_TEST then return true, states[player] and states[player].unlocks[e.id] == true end
	if e.pass <= 0 then return true, false end
	local ok, result = pcall(function()
		-- Permanent inventory grants must never be unlocked by a free trial.
		if e.id == "starter_pack" then return MarketplaceService:GetPassOwnershipAsync(player.UserId, e.pass).Owned end
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, e.pass)
	end)
	return ok, result == true
end
function Store.refresh(player)
	for _, e in Catalog.PASSES do
		local ok, have = ownsPass(player, e)
		local s = states[player]
		if not s or not player.Parent then return end
		if ok then
			player:SetAttribute("Pass_" .. e.id, s.unlocks[e.id] == true or have)
			if have and e.id == "starter_pack" and player:GetAttribute("CommerceReady") and grantStarter(player) then
				save(player)
				celebrate(player, e, Catalog.StarterShells)
			end
		end
	end
	Inventory.sync(player)
end
function Store.ready(player, canSave)
	player:SetAttribute("CommerceReady", canSave == true)
	player:SetAttribute("CommerceUnavailable", canSave ~= true)
	if STUDIO_TEST then
		policies[player] = true
		player:SetAttribute("ShopRandomAllowed", true)
		return
	end
	Store.refresh(player)
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	if not player.Parent then return end
	policies[player] = ok and policy.ArePaidRandomItemsRestricted == false
	player:SetAttribute("ShopRandomAllowed", policies[player] == true)
end
local function runEvent(id, buyer)
	local Events = require(script.Parent.Events)
	if id == "event_meteors" then task.spawn(Events.meteorShower)
	elseif id == "event_eruption" then task.spawn(Events.erupt, true)
	elseif id == "event_double_xp" then
		local now = workspace:GetServerTimeNow()
		workspace:SetAttribute("DoubleXpUntil", math.max(now, workspace:GetAttribute("DoubleXpUntil") or 0) + 900)
		Remotes.WorldEvent:FireAllClients(buyer.DisplayName .. " boosted server XP for 15 more minutes!", "double_xp")
		return
	end
	Remotes.WorldEvent:FireAllClients(buyer.DisplayName .. " started " .. Catalog.find(id).name .. "!")
end
local function grant(player, e, shellPurchase)
	if e.pass ~= nil then return grantPass(player, e, shellPurchase) end
	if e.item then Inventory.add(player, e.item, 1, true) else runEvent(e.id, player) end
	return 0
end
local function available(player, e)
	if not player:GetAttribute("CommerceReady") then notify(player, "Purchases need a loaded, writable save. Try again shortly."); return false end
	if e.item and policies[player] ~= true then notify(player, "Random crate purchases are unavailable for this account."); return false end
	if e.product ~= nil and not e.item and not workspace:GetAttribute("WorldReady") then notify(player, "The islands are still loading. Try again shortly."); return false end
	return true
end
function Store.onBuy(player, id, currency)
	if type(id) ~= "string" or (currency ~= "shells" and currency ~= "robux") then return end
	local e, s = Catalog.find(id), states[player]
	if not e or not s or busy[player] or os.clock() - (lastRequest[player] or -math.huge) < 0.4 then return end
	lastRequest[player] = os.clock()
	if not available(player, e) then return end
	busy[player] = true
	local ok, err = pcall(function()
		if e.pass ~= nil then
			local checked, owns = ownsPass(player, e)
			if not checked then notify(player, "Couldn't check ownership. Please try again."); return end
			if s.unlocks[id] or owns or (id == "starter_pack" and s.starterGranted) then
				if owns then grantPass(player, e, false); save(player) end
				notify(player, "You already own " .. e.name .. ".")
				return
			end
		end
		if not player.Parent then return end
		if STUDIO_TEST and currency == "robux" then
			local shells = grant(player, e, true)
			celebrate(player, e, shells)
		elseif currency == "shells" then
			if not Progression.spendShells(player, e.price) then notify(player, "Not enough Shells."); return end
			local shells = grant(player, e, true)
			celebrate(player, e, shells)
			if not save(player) then notify(player, "Purchase applied; saving will retry. Please stay connected.") end
		elseif e.pass and e.pass > 0 then MarketplaceService:PromptGamePassPurchase(player, e.pass)
		elseif e.product and e.product > 0 then MarketplaceService:PromptProductPurchase(player, e.product)
		else notify(player, "Robux checkout isn't available yet. You can buy this with Shells.") end
	end)
	busy[player] = nil
	if not ok then warn("[Store] " .. tostring(err)); notify(player, "Purchase could not finish. Please try again.") end
end
function Store.onWear() end -- legacy remote; no cosmetics currently sold
function Store.processReceipt(info)
	local retry = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local s = player and states[player]
	if not s or not player:GetAttribute("CommerceReady") or busy[player] then return retry end
	local e
	for _, list in { Catalog.CRATES, Catalog.EVENTS } do
		for _, entry in list do if entry.product > 0 and entry.product == info.ProductId then e = entry end end
	end
	if not e or (not e.item and not workspace:GetAttribute("WorldReady")) then return retry end
	busy[player] = true
	local ok, result = pcall(function()
		if not s.receipts[info.PurchaseId] then
			grant(player, e, false)
			s.receipts[info.PurchaseId] = true
			celebrate(player, e, 0)
		end
		-- Acknowledge payment only after the grant and receipt ID are durable.
		return if save(player) then Enum.ProductPurchaseDecision.PurchaseGranted else retry
	end)
	busy[player] = nil
	if not ok then warn("[Store receipt] " .. tostring(result)); return retry end
	return result
end
function Store.start()
	MarketplaceService.ProcessReceipt = Store.processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, success)
		if not success or not states[player] then return end
		for _, e in Catalog.PASSES do
			if e.pass > 0 and e.pass == passId then
				local ok, owns = ownsPass(player, e)
				if ok and owns and states[player] and player:GetAttribute("CommerceReady") then
					local shells = grantPass(player, e, false)
					save(player)
					celebrate(player, e, shells)
				end
				break
			end
		end
	end)
	-- Refresh runtime pass access; Shell unlocks alone are persisted.
	task.spawn(function()
		while true do
			task.wait(60)
			for player in states do task.spawn(Store.refresh, player) end
		end
	end)
end
function Store.removePlayer(player)
	states[player], busy[player], lastRequest[player], policies[player] = nil, nil, nil, nil
end
Store.runEvent = runEvent
return Store
