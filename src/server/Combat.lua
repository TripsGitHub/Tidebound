-- Player-vs-player rules, the Island Tribes way.
--  * Hitting a player, or being hit by one, tags you "in combat" for
--    Config.CombatTagSeconds (the InCombat attribute; everyone sees crossed swords
--    over your head and you get a warning over the hotbar).
--  * Leaving while tagged drops your held tool and armour where you stood (Main
--    calls Death.dropGear when Combat.inCombat says so).
--  * Tribe mates can't hurt each other.
--  * Every death goes in the kill feed: "Killer(lvl) [weapon] Victim(lvl)". A
--    player killed by another player with a soul-fed weapon (item.soulFed) drops
--    their Soul. No weapon is soul-fed yet.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Items = require(Shared.Items)
local SpawnProtection = require(script.Parent.SpawnProtection)

local Combat = {}

local tagUntil: { [Player]: number } = {}
-- Who last hurt a player, and with what: { by = Player | string (mob name), item, at }.
local lastHit: { [Player]: { by: any, item: string?, at: number } } = {}

local function setTag(player: Player)
	local untilT = os.clock() + Config.CombatTagSeconds
	tagUntil[player] = untilT
	player:SetAttribute("InCombat", true)
	player:SetAttribute("CombatUntil", workspace:GetServerTimeNow() + Config.CombatTagSeconds)
	task.delay(Config.CombatTagSeconds + 0.05, function()
		if tagUntil[player] == untilT and player.Parent then
			tagUntil[player] = nil
			player:SetAttribute("InCombat", nil)
			player:SetAttribute("CombatUntil", nil)
		end
	end)
end

function Combat.inCombat(player: Player): boolean
	-- The attribute only ever comes from the server (setTag), so it's safe to trust too.
	return (tagUntil[player] or 0) > os.clock() or player:GetAttribute("InCombat") == true
end

-- Where each player last stood, so a combat logger's gear still drops in the
-- right place if their character is already gone by the time PlayerRemoving runs.
local lastPos: { [Player]: Vector3 } = {}
function Combat.lastPosition(player: Player): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else lastPos[player]
end

-- Can attacker hurt victim at all? Returns false and a reason to show the attacker.
function Combat.canHurt(attacker: Player, victim: Player): (boolean, string?)
	if attacker == victim then
		return false
	end
	local tribe = attacker:GetAttribute("Tribe")
	if tribe ~= nil and tribe == victim:GetAttribute("Tribe") then
		return false, "You can't hurt your own tribe"
	end
	if SpawnProtection.isProtected(victim) then
		return false, SpawnProtection.reason(victim)
	end
	return true
end

-- A player hit another player: tag both and remember who did it.
function Combat.playerHit(attacker: Player, victim: Player, itemId: string?)
	SpawnProtection.attacked(attacker)
	setTag(attacker)
	setTag(victim)
	lastHit[victim] = { by = attacker, item = itemId, at = os.clock() }
end

-- A player hit someone else's building: the attacker and the building's owner (if
-- they're in the server) are both put in combat, as if they'd traded blows.
function Combat.buildingHit(attacker: Player, ownerId: number?)
	if ownerId == nil or ownerId == attacker.UserId then
		return
	end
	SpawnProtection.attacked(attacker)
	setTag(attacker)
	local owner = Players:GetPlayerByUserId(ownerId)
	if owner then
		setTag(owner)
	end
end

-- A creature or boss hit a player (for the kill feed only; no combat tag).
function Combat.mobHit(victim: Player, mobName: string)
	local last = lastHit[victim]
	-- A player's recent hit still counts as the kill if a mob finishes you off.
	if last and typeof(last.by) == "Instance" and os.clock() - last.at < Config.CombatTagSeconds then
		return
	end
	lastHit[victim] = { by = mobName, at = os.clock() }
end

-- Called when a player dies. Posts the kill feed line, drops a Soul for a PvP kill,
-- and returns the player who killed them (if one did).
function Combat.onDied(victim: Player, at: Vector3?, spawnDrop: ((string, number, Vector3, Player) -> ())?): Player?
	local last = lastHit[victim]
	lastHit[victim] = nil
	tagUntil[victim] = nil
	victim:SetAttribute("InCombat", nil)
	victim:SetAttribute("CombatUntil", nil)
	local vLevel = victim:GetAttribute("Level") or 1
	if last and os.clock() - last.at < 20 then
		if typeof(last.by) == "Instance" and (last.by :: Player).Parent then
			local killer = last.by :: Player
			Remotes.KillFeed:FireAllClients(killer.DisplayName, killer:GetAttribute("Level") or 1, last.item, victim.DisplayName, vLevel)
			local weapon = last.item and Items[last.item]
			if at and spawnDrop and weapon and weapon.soulFed then
				spawnDrop("soul", 1, at, killer)
			end
			return killer
		elseif type(last.by) == "string" then
			Remotes.KillFeed:FireAllClients(last.by, nil, nil, victim.DisplayName, vLevel)
			return nil
		end
	end
	Remotes.KillFeed:FireAllClients(nil, nil, nil, victim.DisplayName, vLevel)
	return nil
end

function Combat.removePlayer(player: Player)
	tagUntil[player] = nil
	lastHit[player] = nil
	lastPos[player] = nil
	SpawnProtection.removePlayer(player)
end

function Combat.start()
	SpawnProtection.start()
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, player in game:GetService("Players"):GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					lastPos[player] = root.Position
				end
			end
		end
	end)
end

return Combat
