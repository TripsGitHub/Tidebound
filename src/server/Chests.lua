-- Storage chests: a placeable box that holds items. Only its owner can open it.
-- What's inside is kept here (not in attributes, so nobody else can read it) and
-- saved with the base (Building.export). Breaking a chest spills its items.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)
local Drops = require(script.Parent.Drops)
local Access = require(script.Parent.Access)

local Chests = {}

local REACH = 14
local contents: { [Model]: { [string]: number } } = {}
local viewers: { [Model]: { [Player]: boolean } } = {}

local function total(box: { [string]: number }): number
	local n = 0
	for _, c in box do
		n += c
	end
	return n
end

local function core(model: Model): BasePart?
	return model.PrimaryPart
end

local function near(player: Player, model: Model): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local c = core(model)
	return root ~= nil and c ~= nil and model.Parent ~= nil and (root.Position - c.Position).Magnitude <= REACH
end

local function canOpen(player: Player, model: Model): boolean
	return Access.canUse(player, model)
end

local function send(player: Player, model: Model)
	Remotes.ChestState:FireClient(player, model, contents[model] or {}, model:GetAttribute("Capacity") or Config.ChestCapacity)
end

local function refreshViewers(model: Model)
	for p in viewers[model] or {} do
		if p.Parent and near(p, model) then
			send(p, model)
		else
			viewers[model][p] = nil
		end
	end
end

-- Called by Building when a chest is built (or rebuilt from a save).
function Chests.setup(model: Model, saved: any)
	local box: { [string]: number } = {}
	if type(saved) == "table" then
		for id, n in saved do
			if type(id) == "string" and Items[id] and type(n) == "number" and n > 0 then
				box[id] = math.floor(n)
			end
		end
	end
	contents[model] = box
	viewers[model] = {}
	local c = core(model)
	if c then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open"
		prompt.ObjectText = model:GetAttribute("DisplayName") or "Storage Chest"
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = c
		require(script.Parent.Use).bind(prompt, function(player)
			if not canOpen(player, model) then
				Remotes.Notify:FireClient(player, if model:GetAttribute("Locked") then "That chest is locked" else "That chest isn't yours", "warn")
				return
			end
			viewers[model][player] = true
			send(player, model)
		end)
	end
	model.Destroying:Connect(function()
		local box2 = contents[model]
		local at = if c then c.Position else model:GetPivot().Position
		contents[model] = nil
		for p in viewers[model] or {} do
			if p.Parent then
				Remotes.ChestState:FireClient(p, nil)
			end
		end
		viewers[model] = nil
		-- Broken open: everything inside spills out (not when its owner just left).
		if box2 and not model:GetAttribute("Despawn") then
			for id, n in box2 do
				Drops.spawn(id, n, at + Vector3.new(0, 2, 0))
			end
		end
	end)
end

-- Empties a chest (or cart) and returns what was in it, closing it for anyone
-- looking in. Used when a cart is packed up.
function Chests.takeAll(model: Model): { [string]: number }
	local box = contents[model] or {}
	contents[model] = {}
	for p in viewers[model] or {} do
		if p.Parent then
			Remotes.ChestState:FireClient(p, nil)
		end
	end
	if viewers[model] then
		table.clear(viewers[model])
	end
	return box
end

function Chests.export(model: Model): { [string]: number }?
	local box = contents[model]
	if not box or next(box) == nil then
		return nil
	end
	local copy = {}
	for id, n in box do
		copy[id] = n
	end
	return copy
end

-- Anti-dupe (see Drops.markGiven): items put in someone else's chest can't be taken
-- out by anyone but the giver until the giver's save after the deposit succeeds.
local given: { [Model]: { { uid: number, at: number, id: string, n: number } } } = setmetatable({}, { __mode = "k" }) :: any
local function settlingCount(m: Model, taker: Player, itemId: string): number
	local list = given[m]
	if not list then
		return 0
	end
	local Save = require(script.Parent.Save)
	local held = 0
	for i = #list, 1, -1 do
		local g = list[i]
		if Save.cleared(g.uid, g.at) then
			table.remove(list, i)
		elseif g.id == itemId and g.uid ~= taker.UserId then
			held += g.n
		end
	end
	return held
end

function Chests.onMove(player: Player, model: unknown, itemId: unknown, dir: unknown)
	if typeof(model) ~= "Instance" or not (model :: Instance):IsA("Model") or type(itemId) ~= "string" or not Items[itemId] then
		return
	end
	local m = model :: Model
	local box = contents[m]
	if not box or not canOpen(player, m) or not near(player, m) then
		return
	end
	if dir == "put" then
		local have = Inventory.count(player, itemId)
		local n = math.min(have, (model:GetAttribute("Capacity") or Config.ChestCapacity) - total(box))
		if n <= 0 then
			Remotes.Notify:FireClient(player, if have > 0 then "The chest is full" else "You don't have that", "warn")
		elseif Inventory.gearLocked(player, itemId, n) then
			return
		elseif Inventory.take(player, itemId, n) then
			box[itemId] = (box[itemId] or 0) + n
			require(script.Parent.Ledger).transfer(player,itemId,-n,"Deposit")
			if m:GetAttribute("OwnerId") ~= player.UserId then
				given[m] = given[m] or {}
				table.insert(given[m], { uid = player.UserId, at = os.clock(), id = itemId, n = n })
				require(script.Parent.Save).soon(player)
			end
		end
	elseif dir == "take" then
		local held = settlingCount(m, player, itemId)
		local n = math.max(0, (box[itemId] or 0) - held)
		if held > 0 and n == 0 then
			Remotes.Notify:FireClient(player, "Still settling... try again in a few seconds", "warn")
		end
		if n > 0 then
			local added = Inventory.add(player, itemId, n)
			if added <= 0 then
				Remotes.Notify:FireClient(player, "Your bag is full", "warn")
			end
			local left = (box[itemId] or 0) - math.max(added, 0)
			box[itemId] = if left > 0 then left else nil
			if added>0 then require(script.Parent.Ledger).transfer(player,itemId,added,"Withdraw") end
			-- The chest is saved with its owner's base: save them soon so it can't roll back.
			local owner = added > 0 and game:GetService("Players"):GetPlayerByUserId(m:GetAttribute("OwnerId") or 0)
			if owner and owner ~= player then require(script.Parent.Save).soon(owner) end
		end
	end
	viewers[m][player] = true
	refreshViewers(m)
end

function Chests.removePlayer(player: Player)
	for _, v in viewers do
		v[player] = nil
	end
end

Remotes.ChestMove.OnServerEvent:Connect(require(script.Parent.Guard).protect("ChestMove",Chests.onMove))
game:GetService("Players").PlayerRemoving:Connect(Chests.removePlayer)

return Chests
