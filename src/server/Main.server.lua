-- Server entry point. Builds the world and connects every system together.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Config)

local Systems = script.Parent
local WorldBuilder = require(Systems.WorldBuilder)
local Inventory = require(Systems.Inventory)
local Progression = require(Systems.Progression)
local Quests = require(Systems.Quests)
local Rewards = require(Systems.Rewards)
local Harvest = require(Systems.Harvest)
local Survival = require(Systems.Survival)
local Rafts = require(Systems.Rafts)
local Crafting = require(Systems.Crafting)
local Building = require(Systems.Building)
local Death = require(Systems.Death)
local Shop = require(Systems.Shop)
local Drops = require(Systems.Drops)
local Save = require(Systems.Save)
local Store = require(Systems.Store)
local Events = require(Systems.Events)
local Oxygen = require(Systems.Oxygen)
local Avatar = require(Systems.Avatar)
local Admin = require(Systems.Admin)
local Combat = require(Systems.Combat)
local Tribes = require(Systems.Tribes)
local Travel = require(Systems.Travel)
local Guard = require(Systems.Guard)

-- Characters are spawned by hand (see onPlayerAdded), once the world exists and the
-- player's save has loaded; otherwise they drop in at the map's centre before the
-- spawn point is built. Also set in default.project.json.
Players.CharacterAutoLoads = false

-- Players are let in as soon as the islands and their trees are up (SpawnReady);
-- the caves, camps and map finish building around them, instead of everyone
-- staring at a loading screen for the whole build.
task.spawn(function()
	local ok, err = pcall(WorldBuilder.build)
	if not ok then
		warn("[World] build failed: " .. tostring(err))
		workspace:SetAttribute("SpawnReady", true) -- never leave players stuck loading
		workspace:SetAttribute("WorldReady", true)
	end
end)
while not workspace:GetAttribute("SpawnReady") do
	workspace:GetAttributeChangedSignal("SpawnReady"):Wait()
end
Survival.start()
require(Systems.Smelting).start()
Rafts.start()
require(Systems.Farming).start()
Save.start()
Events.start()
Oxygen.start()
Admin.start()
require(Systems.Moderation).start()
Combat.start()
Travel.start()

-- Ore is counted when it's mined (Harvest.lua), everything else when picked up.
local ORE_ITEMS = {}
for _, ore in require(game:GetService("ReplicatedStorage").Shared.Ores) do
	ORE_ITEMS[ore.item] = true
end
Drops.setPickupCallback(function(player, itemId, amount)
	if not ORE_ITEMS[itemId] then
		Quests.record(player, "gather", itemId, amount)
	end
end)


local function onCharacterAdded(player: Player, character: Model)
	Guard.grace(player,10)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Once(function()
		if player.Character ~= character then return end
		Travel.close(player)
		task.delay(Config.RespawnDelay, function()
			if not player.Parent or player.Character ~= character then return end
			Travel.onDied(player)
			local deadline = os.clock() + require(Shared.Places).DeathChoiceSeconds
			while player.Parent and Travel.choosing(player) and os.clock() < deadline do task.wait(0.1) end
			Travel.close(player)
			if player.Parent and player.Character == character then Avatar.load(player) end
		end)
		Death.onDied(player, character)
	end)
	Inventory.onRespawn(player, character)
	task.spawn(Avatar.dress, player, character)
	Survival.reset(player)
	if not player:GetAttribute("ReceivedStarterRock") and Inventory.count(player, "rock") == 0 then
		Inventory.add(player, "rock", 1, true)
	end
	player:SetAttribute("ReceivedStarterRock", true)
	character:WaitForChild("RightHand", 5)
	character:WaitForChild("UpperTorso", 2)
	if humanoid.Health <= 0 then return end
	Inventory.reapplyAppearance(player)
	-- Wake up at your bed, if you've slept in one and it's still standing.
	-- An island picked on the map while dead (Travel.lua: Island Selector pass).
	local selected = Travel.takeSpawn(player)
	if selected then
		task.defer(function()
			if character.Parent then
				pcall(player.RequestStreamAroundAsync, player, selected, 5)
				character:PivotTo(CFrame.new(selected))
			end
		end)
	end
	local bedAt = if selected then nil else player:GetAttribute("BedAt")
	if typeof(bedAt) == "Vector3" then
		local bed = nil
		for _, s in workspace.Structures:GetChildren() do
			if s:GetAttribute("StructureType") == "Bed" and (s:GetPivot().Position - bedAt).Magnitude < 8 then
				bed = s
				break
			end
		end
		if bed then
			task.defer(function()
				local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					pcall(player.RequestStreamAroundAsync, player, bedAt, 5) -- the ground arrives first
					character:PivotTo(CFrame.new(bedAt))
				end
			end)
		else
			player:SetAttribute("BedAt", nil)
		end
	end
	-- No bed: tribe mates wake up at their tribe totem, or all on their tribe's
	-- island (Tribes.spawnFor). Otherwise, past the first five Tribe Path steps (the
	-- guided start on Clover Island), you wash up somewhere new each time: a random
	-- spot on one of the other islands.
	if not selected and player:GetAttribute("BedAt") == nil then
		local pastStart = Quests.pathIndex(player) > 5
		local at, place = Tribes.spawnFor(player, WorldBuilder.SpawnSpots, pastStart)
		if not at and pastStart and #WorldBuilder.SpawnSpots > 0 then
			local pick = WorldBuilder.SpawnSpots[math.random(1, #WorldBuilder.SpawnSpots)]
			at, place = pick.at, pick.place
		end
		if at then
			task.defer(function()
				if character.Parent then
					pcall(player.RequestStreamAroundAsync, player, at, 5) -- the ground arrives first
					character:PivotTo(CFrame.new(at))
					Remotes.Notify:FireClient(player, if place == "your tribe totem" then "You woke up at your tribe totem" else "You washed up on " .. place, "good")
				end
			end)
		end
	end
	if not Inventory.getEquipped(player) and Inventory.count(player, "rock") > 0 and not player:GetAttribute("HasSpawned") then
		Inventory.setEquipped(player, "rock")
	end
	player:SetAttribute("HasSpawned", true)

end

-- Clover and its ground exist at SpawnReady. Other spawns need the full world.
local function spawnWhenReady(player: Player)
	local t = os.clock()
	local home = not player:GetAttribute("BedAt") and not player:GetAttribute("Tribe") and Quests.pathIndex(player)<=5
	while not workspace:GetAttribute("WorldReady") and os.clock() - t < 180 do
		if home and workspace:GetAttribute("SpawnReady") and workspace:FindFirstChild("TideboundSpawn") then break end
		if not player.Parent then return end
		task.wait(0.25)
	end
	player.ReplicationFocus = nil
	if player.Parent and not player.Character then
		Avatar.load(player)
	end
end

-- Nobody spawns until they press Play on the start screen (client Loading.client.lua).
local waitingToPlay: { [Player]: boolean } = {}
local function letIn(player: Player)
	player:SetAttribute("Playing", true)
	if not waitingToPlay[player] then
		return -- not set up yet: onPlayerAdded spawns them when it gets there
	end
	waitingToPlay[player] = nil
	task.spawn(spawnWhenReady, player)
end
Remotes.Play.OnServerEvent:Connect(Guard.protect("Play", letIn))

local function onPlayerAdded(player: Player)
	Avatar.prepareIntro(player)
	-- Keep the camera close enough that the world (and nameplates) stay readable.
	player.CameraMaxZoomDistance = 45
	Inventory.init(player)
	Progression.init(player)
	Quests.init(player)
	Rewards.init(player)
	-- Load their save before the character is set up, so they spawn with their gear.
	Store.init(player)
	-- An error in there must not stop them spawning: without PlayReady they'd sit on
	-- the loading screen for good.
	local loadedOk, canSave = xpcall(Save.load, function(err)
		warn("[Save] load errored for " .. player.Name .. ": " .. debug.traceback(tostring(err)))
	end, player)
	if not loadedOk then
		canSave = false
		player:SetAttribute("DataLoaded", true)
		Remotes.Notify:FireClient(player, "Something went wrong loading your progress. Please rejoin.", "warn")
	end
	task.spawn(Store.ready, player, canSave)
	Rewards.start(player)
	if not player.Parent then
		return
	end
	player:SetAttribute("PlayReady",true)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	elseif player:GetAttribute("Playing") then
		task.spawn(spawnWhenReady, player)
	else
		-- Wait on the start screen until they press Play (Remotes.Play below). The
		-- world streams in round the spawn meanwhile, for the menu camera.
		waitingToPlay[player] = true
		player.ReplicationFocus = workspace:FindFirstChild("TideboundSpawn") :: BasePart?
		task.delay(900, letIn, player) -- never leave anyone stuck on the menu
	end
	task.delay(1, function()
		Inventory.sync(player)
		Quests.sync(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	-- Combat logging: leave while in combat and your held tool and armour stay
	-- behind on the ground (before the save, so you don't keep them).
	if Death.combatLog(player) then
		Remotes.WorldEvent:FireAllClients(player.DisplayName .. " logged out in combat and dropped their gear!")
	end
	waitingToPlay[player] = nil
	Save.leave(player) -- snapshots first, so this must come before removePlayer
	Store.removePlayer(player)
	Crafting.removePlayer(player)
	Inventory.removePlayer(player)
	Quests.removePlayer(player)
	Rewards.removePlayer(player)
	Harvest.removePlayer(player)
	Combat.removePlayer(player)
	Survival.removePlayer(player)
	Rafts.removePlayer(player)
end)

-- Requests from clients. Every handler double-checks what it's given.
Remotes.Hit.OnServerEvent:Connect(Guard.protect("Hit", Harvest.onHit))
Remotes.Craft.OnServerEvent:Connect(Guard.protect("Craft", Crafting.onCraft))
Remotes.Eat.OnServerEvent:Connect(function(player, itemId)
	if not Guard.allow(player,"Eat",itemId) then return end
	if type(itemId) == "string" and Items[itemId] and Items[itemId].kind == "raft" then
		Rafts.launch(player, itemId)
	else
		Survival.eat(player, itemId)
	end
end)
Remotes.Place.OnServerEvent:Connect(Guard.protect("Place", Building.onPlace))
Remotes.BaseAction.OnServerEvent:Connect(Guard.protect("BaseAction", Building.onBaseAction))
Remotes.Use.OnServerEvent:Connect(Guard.protect("Use", require(script.Parent.Use).onUse))
Remotes.HotbarLayout.OnServerEvent:Connect(function(player, text)
	if not Guard.allow(player, "HotbarLayout") then return end
	if type(text) == "string" and #text < 800 then
		player:SetAttribute("HotbarLayout", text)
	end
end)
do
	Remotes.StoreBuy.OnServerEvent:Connect(Guard.protect("StoreBuy", Store.onBuy))
	Remotes.StoreWear.OnServerEvent:Connect(Guard.protect("StoreWear", Store.onWear))
	Store.start()
	Tribes.start()
	require(script.Parent.MapMarks).start()
end
Remotes.SaveSettings.OnServerEvent:Connect(function(player, text)
	if not Guard.allow(player, "SaveSettings") then return end
	if type(text) == "string" and #text < 1500 then
		player:SetAttribute("Settings", text)
	end
end)
Remotes.CancelBuild.OnServerEvent:Connect(Guard.protect("CancelBuild", Crafting.cancelBuild))
Remotes.ClaimQuest.OnServerEvent:Connect(Guard.protect("ClaimQuest", Quests.claim))
Remotes.RewardRequest.OnServerEvent:Connect(Guard.protect("RewardRequest", Rewards.request))
Remotes.Buy.OnServerEvent:Connect(Guard.protect("Buy", Shop.onBuy))
Remotes.WandererTrade.OnServerEvent:Connect(Guard.protect("WandererTrade", require(Systems.Wanderers).onTrade))
Remotes.PickUp.OnServerEvent:Connect(Guard.protect("PickUp", Drops.pickUp))
Remotes.ToggleLock.OnServerEvent:Connect(Guard.protect("ToggleLock", Building.toggleLock))
Remotes.Drop.OnServerEvent:Connect(Guard.protect("Drop", Drops.dropFromBag))
Remotes.EatDrop.OnServerEvent:Connect(function(player, drop)
	if not Guard.allow(player,"EatDrop",drop) then return end
	Drops.eat(player, drop, Survival.consume)
end)
Remotes.Wear.OnServerEvent:Connect(function(player, itemId)
	if not Guard.allow(player,"Wear",itemId) then return end
	if type(itemId) == "string" then
		Inventory.toggleWear(player, itemId)
	end
end)
Remotes.Equip.OnServerEvent:Connect(function(player, itemId)
	if not Guard.allow(player,"Equip",itemId) then return end
	if itemId == nil then
		Inventory.setEquipped(player, nil)
	elseif type(itemId) == "string" and Items[itemId] then
		Inventory.setEquipped(player, itemId)
	end
end)
