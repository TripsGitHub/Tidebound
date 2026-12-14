-- Hunger. It drains over time, food refills it, and an empty bar hurts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Release = require(Shared.Release)
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)
local Drops = require(script.Parent.Drops)

local Survival = {}
local lastEat: { [Player]: number } = {}

function Survival.reset(player: Player)
	player:SetAttribute("Hunger", Config.MaxHunger)
	player:SetAttribute("HealPool", 0)
	player:SetAttribute("SoulBoostUntil", nil)
end

function Survival.soulBoosted(player: Player): boolean
	return (player:GetAttribute("SoulBoostUntil") or 0) > workspace:GetServerTimeNow()
end

-- Applies a food's effect. Returns true if the player could eat.
function Survival.consume(player: Player, itemId: string): boolean
	local item = Items[itemId]
	if not item or item.kind ~= "food" then
		return false
	end
	local now = os.clock()
	if (lastEat[player] or 0) + 0.5 > now then
		return false
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	-- Souls have a cooldown (shown filling on the hotbar slot, see UI.lua).
	if item.soulBoost then
		local ready = player:GetAttribute("SoulReadyAt") or 0
		local t = workspace:GetServerTimeNow()
		if t < ready then
			Remotes.Notify:FireClient(player, string.format("You can eat another Soul in %ds", math.ceil(ready - t)), "warn")
			return false
		end
		player:SetAttribute("SoulReadyAt", t + Config.SoulCooldown)
		player:SetAttribute("SoulCooldown", Config.SoulCooldown)
	end
	lastEat[player] = now
	local hunger = player:GetAttribute("Hunger") or 0
	player:SetAttribute("Hunger", math.min(Config.MaxHunger, hunger + (item.hunger or 0)))
	if item.soulBoost then
		-- A Soul: for a while, food heals twice as much and pays out twice as fast.
		player:SetAttribute("SoulBoostUntil", workspace:GetServerTimeNow() + item.soulBoost)
		Remotes.Notify:FireClient(player, "Soul consumed: food heals twice as much, twice as fast for " .. item.soulBoost .. "s", "good")
	end
	if item.heal then
		-- Food heals in fast chunks rather than all at once: it goes into a pool that
		-- pays out HEAL_CHUNK every HEAL_TICK seconds (see Survival.start).
		local boost = if Survival.soulBoosted(player) then 2 else 1
		player:SetAttribute("HealPool", math.min(math.max(0, humanoid.MaxHealth - humanoid.Health), (player:GetAttribute("HealPool") or 0) + item.heal * Config.FoodHealScale * boost))
	end
	if item.hurt then
		humanoid:TakeDamage(item.hurt)
	end
	return true
end

-- Opens a crate of any rarity: a few random stacks from its own loot table (see
-- Items.CRATES), weighted towards the common lines. The client plays the opening
-- screen with what came out. Anything that doesn't fit in the bag lands on the ground.
local function openCrate(player: Player, crateId: string)
	local crate = Items.CRATES[crateId]
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or player:GetAttribute("DataLoaded") ~= true then return end
	local now = os.clock()
	if not crate or (lastEat[player] or 0) + 1.2 > now or not Inventory.take(player, crateId, 1) then
		return
	end
	lastEat[player] = now
	local total = 0
	-- Held-back items (Release.lua) never come out of a crate.
	local loot = {}
	for _, e in crate.loot do
		if Release.item(e[1]) then
			table.insert(loot, e)
			total += e[4]
		end
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local got: { [string]: number } = {}
	local order = {}
	if crate.guaranteed then
		for _, e in crate.loot do
			got[e[1]] = e[2]
			table.insert(order, e[1])
		end
	end
	for _ = 1, math.random(crate.rolls[1], crate.rolls[2]) do
		local roll = math.random() * total
		for _, e in loot do
			roll -= e[4]
			if roll <= 0 then
				if not got[e[1]] then
					table.insert(order, e[1])
				end
				got[e[1]] = (got[e[1]] or 0) + math.random(e[2], e[3])
				break
			end
		end
	end
	local shown = {}
	for _, id in order do
		local amount = got[id]
		local added = Inventory.add(player, id, amount, crate.guaranteed == true)
		if added < amount and root then
			Drops.spawn(id, amount - added, root.Position + Vector3.new(0, 2, 0))
		end
		table.insert(shown, { id, amount })
	end
	if crate.guaranteed then Inventory.autoEquipLucky(player) end
	Remotes.CrateOpened:FireClient(player, crateId, shown)
end

-- Eat from the bag (or open a crate).
function Survival.eat(player: Player, itemId: unknown)
	if type(itemId) ~= "string" or Inventory.count(player, itemId) <= 0 then
		return
	end
	if Items[itemId] and Items[itemId].kind == "crate" then
		openCrate(player, itemId)
		return
	end
	if Survival.consume(player, itemId) then
		Inventory.take(player, itemId, 1)
	end
end

function Survival.removePlayer(player: Player)
	lastEat[player] = nil
end

-- Food heals in slow chunks: HEAL_CHUNK health every HEAL_TICK seconds until the
-- eaten amount is used up. There is no passive regeneration at all (Roblox's default
-- "Health" script is replaced by an empty one below), so running away doesn't heal
-- you: eating does.
local HEAL_CHUNK = Config.HealChunk
local HEAL_TICK = 0.5

function Survival.start()
	local StarterPlayer = game:GetService("StarterPlayer")
	local scripts = StarterPlayer:FindFirstChild("StarterCharacterScripts")
	if scripts and not scripts:FindFirstChild("Health") then
		local stub = Instance.new("Script")
		stub.Name = "Health" -- an empty script with this name stops Roblox adding its regen
		stub.Parent = scripts
	end
	local function noRegen(character: Model)
		task.defer(function()
			local regen = character:FindFirstChild("Health")
			if regen and regen:IsA("Script") then
				regen:Destroy()
			end
		end)
	end
	local function watchPlayer(player: Player)
		player.CharacterAdded:Connect(noRegen)
		if player.Character then
			noRegen(player.Character)
		end
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	-- Safety net: anyone who slips under the world (below the bedrock) is put back at
	-- the spawn instead of falling forever.
	task.spawn(function()
		while true do
			task.wait(0.1)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local hum = character and character:FindFirstChildOfClass("Humanoid")
				local root = hum and hum.RootPart
				if not character or not hum or not root or hum.Health <= 0 then continue end
				if root.Position.Y < -410 then
					if player:GetAttribute("InCombat") or (player:GetAttribute("MobCombatUntil") or 0) > workspace:GetServerTimeNow() then
						hum.Health = 0
						continue
					end
					local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
					local to = if spawn then spawn.Position + Vector3.new(0, 5, 0) else Vector3.new(0, 60, 0)
					root.AssemblyLinearVelocity = Vector3.zero
					require(script.Parent.Guard).grace(player,3)
					player.Character:PivotTo(CFrame.new(to))
					Remotes.Notify:FireClient(player, "Returned to shore after falling out of the world", "warn")
				elseif hum.FloorMaterial ~= Enum.Material.Air then
					local last = character:GetAttribute("LastSafeAt")
					if not last or (root.Position - last).Magnitude > 6 then character:SetAttribute("LastSafeAt", root.Position) end
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(HEAL_TICK)
			for _, player in Players:GetPlayers() do
				local pool = player:GetAttribute("HealPool") or 0
				if pool > 0 then
					local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if not humanoid or humanoid.Health <= 0 then
						player:SetAttribute("HealPool", 0)
					else
						local room = math.max(0, humanoid.MaxHealth - humanoid.Health)
						pool = math.min(pool, room)
						local chunk = if player:GetAttribute("InCombat") then Config.CombatHealChunk else HEAL_CHUNK
						local step = math.min(pool, chunk * (if Survival.soulBoosted(player) then 2 else 1), room)
						humanoid.Health += step
						-- A full bar stops the trickle: the rest of the food is wasted.
						local left = if room - step <= 0.01 then 0 else pool - step
						player:SetAttribute("HealPool", if left < 0.01 then 0 else left)
					end
				end
			end
		end
	end)
	local starvingSince: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(p)
		starvingSince[p] = nil
	end)
	task.spawn(function()
		while true do
			local dt = task.wait(1)
			for _, player in Players:GetPlayers() do
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 then
					local before = player:GetAttribute("Hunger") or 0
					local hunger = math.max(0, before - Config.HungerDrainPerSecond * dt)
					player:SetAttribute("Hunger", hunger)
					-- Warnings on the way down: getting hungry, then starving.
					local low = Config.MaxHunger * 0.2
					if before > low and hunger <= low then
						Remotes.Notify:FireClient(player, "You're getting hungry. Eat something soon.", "warn")
					end
					if before > 0 and hunger <= 0 then
						Remotes.Notify:FireClient(player, "You're starving! Eat now or you'll start losing health in " .. Config.StarveGrace .. " seconds.", "warn")
					end
					if (starvingSince[player] or 0) <= Config.StarveGrace and (starvingSince[player] or 0) + dt > Config.StarveGrace and hunger <= 0 then
						Remotes.Notify:FireClient(player, "Starving: you're losing health. Eat something!", "warn")
					end
					if hunger <= 0 then
						-- A slow, steady drain, after a short grace, so an empty bar is a
						-- warning to go and eat rather than a quick death.
						local since = (starvingSince[player] or 0) + dt
						starvingSince[player] = since
						if since > Config.StarveGrace then
							humanoid:TakeDamage(humanoid.MaxHealth * Config.StarveDamagePerSecond / 100 * dt)
						end
					else
						starvingSince[player] = nil
					end
				end
			end
		end
	end)
end

return Survival
