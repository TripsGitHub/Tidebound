-- Saving: each player's bag, worn armour, held item, level, XP, Shells and quests are
-- kept in a DataStore between visits.
--
--   * Loads when the player joins, before they can do anything.
--   * Saves every few minutes, when they leave, and when the server shuts down.
--   * Retries with a growing wait when Roblox's save service is busy or down.
--   * A session lock stops two servers writing the same player at once (for example
--     when someone rejoins straight into a new server before the old one has saved).
--   * If the data can't be loaded, that session is NOT saved, so a hiccup can never
--     wipe someone's progress. The player is told saving is off for this visit.
--
-- In Studio, saving only works when "Enable Studio Access to API Services" is turned on
-- (Game Settings > Security). Without it you play normally and nothing is saved.
-- Quest progress and claimed rewards are saved too, so rewards can't be claimed twice.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Inventory = require(script.Parent.Inventory)
local Progression = require(script.Parent.Progression)
local Quests = require(script.Parent.Quests)
local Rewards = require(script.Parent.Rewards)
local Building = require(script.Parent.Building)

local Save = {}

local STORE_NAME = "TideboundPlayers_v1"
local VERSION = 1
local AUTOSAVE_SECONDS = 120
local LOCK_STALE_SECONDS = 180 -- a lock older than this belongs to a server that died (autosave refreshes it every 120s)
local RETRIES = 4

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[Save] DataStore unavailable, progress won't be saved: " .. tostring(result))
	end
end

-- Players whose data loaded correctly this session. Only they are ever saved.
local loaded: { [Player]: boolean } = {}
local saving: { [Player]: boolean } = {}

local function key(userId: number): string
	return "player_" .. userId
end

-- Runs fn, retrying with 1s, 2s, 4s... waits. Returns ok, result.
local function retry(label: string, fn: () -> any): (boolean, any)
	local wait = 1
	local lastErr
	for attempt = 1, RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		local msg = tostring(result)
		if string.find(msg, "StudioAccessToApisNotAllowed") or string.find(msg, "API access") or string.find(msg, "publish") then
			-- Studio without API access (or an unpublished place): retrying won't help.
			warn("[Save] Saving is off: turn on Game Settings > Security > Enable Studio Access to API Services")
			store = nil
			return false, result
		end
		warn(string.format("[Save] %s failed (try %d/%d): %s", label, attempt, RETRIES, msg))
		if attempt < RETRIES then
			task.wait(wait)
			wait *= 2
		end
	end
	return false, lastErr
end

local function snapshot(player: Player): { [string]: any }?
	local inv = Inventory.export(player)
	if not inv then
		return nil
	end
	local prog = Progression.export(player)
	return {
		v = VERSION,
		readUpdate = player:GetAttribute("ReadUpdate") or 0,
		items = inv.items,
		reviewReceipts=require(script.Parent.Restitution).export(player),
		armour = inv.armour,
		equipped = inv.equipped,
		level = prog.level,
		xp = prog.xp,
		shells = prog.shells,
		quests = Quests.export(player),
		rewards = Rewards.export(player),
		commerce = require(script.Parent.Store).export(player),
		base = Building.export(player),
		hotbar = player:GetAttribute("HotbarLayout"),
		mapNotes = player:GetAttribute("MapNotes"),
		settings = player:GetAttribute("Settings"),
		cosmetics = player:GetAttribute("Cosmetics"),
		trail = player:GetAttribute("Trail"),
		nameplate = player:GetAttribute("Nameplate"),
	}
end

-- The anti-dupe gate's records (Save.cleared below). Declared above Save.load, which
-- fills them in: declared any lower, load errors and nobody can spawn.
local savedThrough: { [number]: number } = {} -- UserId -> os.clock() of the newest saved snapshot
local persisted: { [number]: boolean } = {} -- UserId -> their data loads and saves on this server

-- Loads the player's save into Inventory and Progression (call after their init).
-- Yields. Returns true if the player is now saving normally.
function Save.load(player: Player): boolean
	if RunService:IsStudio() and player:GetAttribute("StudioShopTest") then
		player:SetAttribute("DataLoaded", true)
		return true -- isolated test session: never load or lock a live save
	end
	task.delay(20, function()
		if player.Parent and not player:GetAttribute("DataLoaded") then
			player:SetAttribute("DataLoaded", true) -- saving is off; stop waiting
		end
	end)
	if not store then
		player:SetAttribute("DataLoaded", true)
		Remotes.Notify:FireClient(player, "Saving is off on this server", "warn")
		return false
	end
	local jobId = if game.JobId ~= "" then game.JobId else "studio"
	local data
	-- Take the lock. If another live server holds it, wait for that server's leave
	-- save to finish. Never take over a live lock: loading the older copy while the
	-- last server is still saving is how drop-and-rejoin duping works. Only a lock
	-- left by a dead server (no refresh for LOCK_STALE_SECONDS) is taken over.
	local stillLocked = false
	for wait = 1, 10 do
		if not store then
			Remotes.Notify:FireClient(player, "Saving is off on this server", "warn")
			return false
		end
		local blocked = false
		local ok, result = retry("load " .. player.UserId, function()
			return (store :: DataStore):UpdateAsync(key(player.UserId), function(old)
				old = if type(old) == "table" then old else {}
				local lock = old.lock
				if
					type(lock) == "table"
					and lock.job ~= jobId
					and type(lock.time) == "number"
					and os.time() - lock.time < LOCK_STALE_SECONDS
				then
					blocked = true
					return nil -- leave it alone; try again shortly
				end
				old.lock = { job = jobId, time = os.time() }
				return old
			end)
		end)
		if not ok then
			Remotes.Notify:FireClient(player, "Couldn't load your progress - saving is off this visit", "warn")
			return false
		end
		if not blocked then
			data = result
			break
		end
		stillLocked = wait == 10
		if not stillLocked then
			task.wait(3)
		end
	end
	if stillLocked then
		if player.Parent then
			player:Kick("Your last server is still saving your progress. Please rejoin in a minute.")
		end
		return false
	end
	if not player.Parent then
		return false
	end
	player:SetAttribute("FirstVoyage", not (type(data) == "table" and data.v ~= nil))
	if type(data) == "table" and data.v then
		if type(data.readUpdate)=="number" then player:SetAttribute("ReadUpdate",data.readUpdate) end
		Progression.load(player, data)
		Inventory.load(player, data)
		Quests.load(player, data.quests)
		Rewards.load(player, data.rewards)
		require(script.Parent.Store).load(player, data.commerce)
		if type(data.mapNotes) == "string" and #data.mapNotes < 4000 then
			player:SetAttribute("MapNotes", data.mapNotes)
		end
		if type(data.hotbar) == "string" and #data.hotbar < 800 then
			player:SetAttribute("HotbarLayout", data.hotbar)
		end
		if type(data.settings) == "string" and #data.settings < 1500 then
			player:SetAttribute("Settings", data.settings)
		end
		if type(data.cosmetics) == "string" and #data.cosmetics < 1000 then
			player:SetAttribute("Cosmetics", data.cosmetics)
		end
		-- A worn trail or nameplate style only comes back if the Shop still sells it
		-- (the test cosmetics were taken out, so old ones fall back to the plain plank).
		local StoreDefs = require(game:GetService("ReplicatedStorage").Shared.Store)
		if type(data.trail) == "string" and StoreDefs.find(data.trail) then
			player:SetAttribute("Trail", data.trail)
		end
		if type(data.nameplate) == "string" then
			for _, c in StoreDefs.COSMETICS do
				if c.kind == "nameplate" and c.style == data.nameplate then
					player:SetAttribute("Nameplate", data.nameplate)
				end
			end
		end
		if data.base then
			Building.load(player, data.base)
		end
	end
	loaded[player] = true
	persisted[player.UserId] = true
	savedThrough[player.UserId] = os.clock()
	require(script.Parent.Restitution).load(player,if type(data)=="table" then data.reviewReceipts else nil)
	player:SetAttribute("DataLoaded", true)
	return true
end

-- Writes the player's current state. `release` also gives up the session lock (when
-- they leave). Yields; safe to call while another save for them is running.
-- Anti-dupe gate. Anything a player hands to someone else (a drop, a death drop, a
-- deposit in another player's chest) only becomes theirs once the giver's save
-- written after the handover has succeeded. If the giver's saves are failing (or they
-- left and the leave save failed), the copy in their save still has the item, so the
-- handed-over copy must not be taken by anyone else.
local lastWrite: { [number]: number } = {}
local soon: { [Player]: boolean } = {}

-- Testing the anti-dupe gate: admins can make their own saves fail (/failsave).
Save.forceFail = {} :: { [number]: boolean }

function Save.cleared(userId: number, since: number): boolean
	if Save.forceFail[userId] then
		return false
	end
	if not store or not persisted[userId] then
		return true -- nothing of theirs is saved, so nothing can come back
	end
	return (savedThrough[userId] or -math.huge) >= since
end

-- Save shortly (a DataStore key takes one write every 6 seconds).
function Save.soon(player: Player)
	if soon[player] or not loaded[player] then
		return
	end
	soon[player] = true
	local delay = math.max(0, (lastWrite[player.UserId] or -math.huge) + 6.2 - os.clock())
	task.delay(delay, function()
		soon[player] = nil
		if player.Parent then
			Save.save(player)
		end
	end)
end

function Save.save(player: Player, release: boolean?, state: { [string]: any }?): boolean
	if RunService:IsStudio() and player:GetAttribute("StudioShopTest") then return true end
	if not store or not loaded[player] then
		return false
	end
	local stamp = os.clock()
	local data = state or snapshot(player)
	if not data then
		return false
	end
	while saving[player] do
		task.wait(0.2)
	end
	if state == nil then
		-- Waited behind another save: take a fresh snapshot so it covers everything up to now.
		stamp = os.clock()
		data = snapshot(player) or data
	end
	lastWrite[player.UserId] = os.clock()
	if Save.forceFail[player.UserId] then
		warn("[Save] /failsave is on for " .. player.Name .. ": this save is treated as failed")
		return false
	end
	saving[player] = true
	local jobId = if game.JobId ~= "" then game.JobId else "studio"
	local lostLock = false
	local ok = retry("save " .. player.UserId, function()
		return (store :: DataStore):UpdateAsync(key(player.UserId), function(old)
			local lock = type(old) == "table" and old.lock
			if type(lock) == "table" and lock.job ~= jobId then
				lostLock = true -- a newer server has this player now; don't overwrite it
				return nil
			end
			data.lock = if release then nil else { job = jobId, time = os.time() }
			return data
		end)
	end)
	saving[player] = nil
	if ok and not lostLock then
		savedThrough[player.UserId] = math.max(savedThrough[player.UserId] or -math.huge, stamp)
	end
	if lostLock then
		loaded[player] = nil
		warn("[Save] " .. player.Name .. " is active on another server; stopped saving here")
	end
	return ok and not lostLock
end

-- Call from PlayerRemoving BEFORE the player's inventory is cleared. Takes a snapshot
-- right away, then saves it in the background.
function Save.leave(player: Player)
	if not loaded[player] then
		return
	end
	local state = snapshot(player)
	task.spawn(function()
		Save.save(player, true, state)
		loaded[player] = nil
	end)
end

-- Wipes a player's save for good (the admin "Reset progress" option). The player, if
-- they're on this server, stops being saved first, so nothing writes their old state
-- back; the caller then kicks them and they start fresh when they rejoin. Offline
-- players can be reset by UserId too, unless they're playing on another server right
-- now (that server would just save over the reset). Yields. Returns ok, message.
function Save.reset(userId: number, player: Player?): (boolean, string)
	if player then
		loaded[player] = nil
		while saving[player] do
			task.wait(0.2)
		end
	end
	if not store then
		return true, "saving is off on this server, so there was no save to wipe"
	end
	local jobId = if game.JobId ~= "" then game.JobId else "studio"
	local busy = false
	local ok = retry("reset " .. userId, function()
		return (store :: DataStore):UpdateAsync(key(userId), function(old)
			local lock = type(old) == "table" and old.lock
			if
				not player
				and type(lock) == "table"
				and lock.job ~= jobId
				and type(lock.time) == "number"
				and os.time() - lock.time < LOCK_STALE_SECONDS
			then
				busy = true
				return nil
			end
			-- No version number, so the next load treats them as a brand new player.
			return { resetAt = os.time() }
		end)
	end)
	if busy then
		return false, "they're playing on another server right now. Reset them from that server"
	end
	if not ok then
		return false, "couldn't reach Roblox's save service. Try again in a minute"
	end
	return true, "their save was wiped"
end

function Save.start()
	local release=require(Shared.UpdateNotes)
	Remotes.ReadUpdate.OnServerEvent:Connect(function(player,number)
		if not require(script.Parent.Guard).allow(player,"ReadUpdate") then return end
		if number==release.number and player:GetAttribute("DataLoaded") and (player:GetAttribute("ReadUpdate") or 0)<number then
			player:SetAttribute("ReadUpdate",number)
		end
	end)
	-- Autosave, spread out so every player isn't saved in the same second.
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			local list = Players:GetPlayers()
			for _, player in list do
				if loaded[player] and player.Parent then
					task.spawn(Save.save, player)
					task.wait(math.min(2, AUTOSAVE_SECONDS / math.max(#list, 1) / 2))
				end
			end
		end
	end)

	-- Server shutting down: save everyone still here (Roblox allows about 30 seconds).
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			if loaded[player] then
				pending += 1
				task.spawn(function()
					Save.save(player, true)
					pending -= 1
				end)
			end
		end
		local started = os.clock()
		while (pending > 0 or next(saving) ~= nil) and os.clock() - started < 25 do
			task.wait(0.2)
		end
		if RunService:IsStudio() then
			task.wait(0.5)
		end
	end)
end

return Save
