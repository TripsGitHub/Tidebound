-- Kicks, warnings and bans that last. Every staff action is written to the player's
-- moderation record (a DataStore keyed by UserId), so history survives the 14-day
-- review cases and server restarts. Bans are enforced twice: by Roblox's Ban API
-- (Players:BanAsync, works in published servers with no setting) and by this record, which is
-- checked on join, so a ban still holds if the Ban API is off or the call failed.
-- A ban made while the player is in another server kicks them there too (MessagingService).
-- Studio keeps records in memory only. Kicks and bans still work there (a banned test
-- player is kicked and kept out until the Studio server stops); only the Roblox Ban
-- API call is skipped, because it is not available in Studio.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local DataStores = game:GetService("DataStoreService")
local Messaging = game:GetService("MessagingService")
local StaffRoles = require(script.Parent.StaffRoles)

local Sanctions = {}

local studio = Run:IsStudio()
local TOPIC = "TideboundSanctions1"
local MAX_LOG = 40 -- entries kept per player
local MAX_RECENT = 60 -- entries in the shared "recent actions" list

local store: DataStore? = nil
if not studio then
	local ok, result = pcall(DataStores.GetDataStore, DataStores, "TideboundModeration1")
	if ok then
		store = result
	else
		warn("[Sanctions] DataStore unavailable, records stay in this server: " .. tostring(result))
	end
end
local memory: { [string]: any } = {} -- Studio, or a fallback when the DataStore is down

-- Ban lengths staff can pick, in seconds. -1 is permanent (same as the Ban API).
Sanctions.Durations = {
	["1h"] = 3600,
	["1d"] = 86400,
	["3d"] = 3 * 86400,
	["7d"] = 7 * 86400,
	["30d"] = 30 * 86400,
	perm = -1,
}

-- "3d", "12h", "90m", "perm" -> seconds; nil when it isn't a length.
function Sanctions.parseDuration(text: string?): number?
	if type(text) ~= "string" then
		return nil
	end
	text = text:lower()
	if text == "perm" or text == "permanent" or text == "forever" then
		return -1
	end
	local n, unit = text:match("^(%d+)([mhdw])$")
	n = tonumber(n)
	if not n or n <= 0 then
		return nil
	end
	local seconds = n * ({ m = 60, h = 3600, d = 86400, w = 604800 })[unit]
	return math.min(seconds, 365 * 86400)
end

function Sanctions.describe(seconds: number): string
	if seconds < 0 then
		return "permanent"
	elseif seconds % 86400 == 0 then
		return (seconds // 86400) .. "d"
	elseif seconds % 3600 == 0 then
		return (seconds // 3600) .. "h"
	end
	return math.max(1, seconds // 60) .. "m"
end

local function key(uid: number): string
	return "u" .. uid
end

local function blank(uid: number)
	return { uid = uid, log = {}, ban = nil, warns = 0, kicks = 0 }
end

-- Read-modify-write on one record. fn changes the record in place.
local function edit(name: string, fn: (any) -> ()): (boolean, any)
	local function apply(old)
		local rec = if type(old) == "table" then old else nil
		fn(rec)
		return rec
	end
	if store then
		local result
		local ok, err = pcall(function()
			result = (store :: DataStore):UpdateAsync(name, function(old)
				local rec = if type(old) == "table" then old else {}
				fn(rec)
				return rec
			end)
		end)
		if ok then
			memory[name] = result
			return true, result
		end
		warn("[Sanctions] Write failed for " .. name .. ": " .. tostring(err))
		return false, nil
	end
	local rec = memory[name] or {}
	apply(rec)
	memory[name] = rec
	return true, rec
end

local function read(name: string): any
	if store then
		local ok, value = pcall((store :: DataStore).GetAsync, store :: DataStore, name)
		if ok then
			memory[name] = value
			return value
		end
		warn("[Sanctions] Read failed for " .. name .. ": " .. tostring(value))
	end
	return memory[name]
end

function Sanctions.history(uid: number): any
	local rec = read(key(uid))
	if type(rec) ~= "table" or not rec.log then
		return blank(uid)
	end
	return rec
end

-- The ban that is in force now, or nil.
function Sanctions.activeBan(rec: any): any
	local ban = type(rec) == "table" and rec.ban
	if type(ban) ~= "table" then
		return nil
	end
	if ban.untilAt == -1 or (type(ban.untilAt) == "number" and ban.untilAt > os.time()) then
		return ban
	end
	return nil
end

local function banMessage(ban: any): string
	local length = if ban.untilAt == -1
		then "permanently"
		else "until " .. os.date("!%Y-%m-%d %H:%M UTC", ban.untilAt)
	local text = "You are banned from Tidebound " .. length .. ". Reason: " .. tostring(ban.reason or "Unfair play")
	if ban.case then
		text ..= ". Case " .. tostring(ban.case)
	end
	return text
end

local function addLog(rec: any, uid: number, entry: any)
	rec.uid = uid
	rec.log = rec.log or {}
	table.insert(rec.log, entry)
	while #rec.log > MAX_LOG do
		table.remove(rec.log, 1)
	end
end

local function remember(entry: any, uid: number, name: string?)
	local row = table.clone(entry)
	row.uid, row.name = uid, name
	task.spawn(edit, "_recent", function(rec)
		rec.rows = rec.rows or {}
		table.insert(rec.rows, 1, row)
		while #rec.rows > MAX_RECENT do
			table.remove(rec.rows)
		end
	end)
end

function Sanctions.recent(): { any }
	local rec = read("_recent")
	return if type(rec) == "table" and type(rec.rows) == "table" then rec.rows else {}
end

-- Staff and the owner can't be sanctioned by anyone.
function Sanctions.protected(uid: number): boolean
	if StaffRoles[uid] then
		return true
	end
	-- Studio makes every tester an admin; only real staff stay protected there.
	local target = not studio and Players:GetPlayerByUserId(uid)
	return target ~= nil and target ~= false and (target:GetAttribute("Admin") == true or target:GetAttribute("ReviewRole") ~= nil)
end

local function clean(text: any, fallback: string): string
	if type(text) ~= "string" then
		return fallback
	end
	text = text:gsub("[%c]", " "):sub(1, 120)
	return if text:match("%S") then text else fallback
end

-- Cross-server: kick the player wherever they are.
local function broadcast(uid: number, message: string)
	if studio then
		return
	end
	pcall(Messaging.PublishAsync, Messaging, TOPIC, { uid = uid, message = message })
end

-- actor is "Name #UserId". Returns ok, message.
function Sanctions.kick(actor: string, target: Player, reason: string?, case: string?): (boolean, string)
	if Sanctions.protected(target.UserId) then
		return false, "Protected account."
	end
	reason = clean(reason, "Removed by staff")
	local entry = { at = os.time(), kind = "Kick", by = actor, reason = reason, case = case }
	edit(key(target.UserId), function(rec)
		addLog(rec, target.UserId, entry)
		rec.kicks = (rec.kicks or 0) + 1
	end)
	remember(entry, target.UserId, target.Name)
	target:Kick(reason .. (if case then ". Case " .. case else ""))
	return true, "Kicked " .. target.Name
end

function Sanctions.warn(actor: string, uid: number, name: string?, reason: string?, case: string?): (boolean, string)
	if Sanctions.protected(uid) then
		return false, "Protected account."
	end
	reason = clean(reason, "Please play fair")
	local entry = { at = os.time(), kind = "Warn", by = actor, reason = reason, case = case }
	local ok, rec = edit(key(uid), function(rec)
		addLog(rec, uid, entry)
		rec.warns = (rec.warns or 0) + 1
	end)
	if not ok then
		return false, "Could not save the warning. Try again."
	end
	remember(entry, uid, name)
	local target = Players:GetPlayerByUserId(uid)
	if target then
		local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
		-- A 30-second notice they have to read (client/WarnPrompt.client.lua).
		Remotes.StaffWarning:FireClient(target, reason, rec and rec.warns or 1)
	end
	return true, "Warned " .. (name or tostring(uid)) .. " (" .. tostring(rec and rec.warns or 1) .. " total)"
end

-- seconds: a length from Durations or parseDuration (-1 is permanent).
-- alts: ask Roblox to extend the ban to suspected alt accounts.
function Sanctions.ban(actor: string, uid: number, name: string?, seconds: number, reason: string?, case: string?, alts: boolean?): (boolean, string)
	if Sanctions.protected(uid) then
		return false, "Protected account."
	end
	if seconds == 0 or (seconds > 0 and seconds < 60) then
		return false, "Pick a ban length."
	end
	reason = clean(reason, "Unfair play")
	local now = os.time()
	local ban = { at = now, untilAt = if seconds < 0 then -1 else now + seconds, reason = reason, by = actor, case = case }
	local entry = { at = now, kind = "Ban", length = Sanctions.describe(seconds), by = actor, reason = reason, case = case, alts = alts == true }
	local ok = edit(key(uid), function(rec)
		addLog(rec, uid, entry)
		rec.ban = ban
	end)
	if not ok then
		return false, "Could not save the ban. Nothing was applied."
	end
	remember(entry, uid, name)
	local message = banMessage(ban)
	local target = Players:GetPlayerByUserId(uid)
	if target then
		target:Kick(message)
	end
	if studio then
		return true, "Banned " .. (name or tostring(uid)) .. " (" .. entry.length .. ", Studio: this server only)"
	end
	local applied, err = pcall(Players.BanAsync, Players, {
		UserIds = { uid },
		Duration = seconds,
		ApplyToUniverse = true,
		ExcludeAltAccounts = alts ~= true,
		DisplayReason = reason .. (if case then ". Case " .. case else ""),
		PrivateReason = actor .. (if case then " / case " .. case else "") .. " / " .. reason,
	})
	broadcast(uid, message)
	if not applied then
		warn("[Sanctions] BanAsync failed, the join check still enforces it: " .. tostring(err))
		return true, "Banned " .. (name or tostring(uid)) .. " (" .. entry.length .. "). Roblox Ban API failed; the join check enforces it."
	end
	return true, "Banned " .. (name or tostring(uid)) .. " (" .. entry.length .. ")"
end

function Sanctions.unban(actor: string, uid: number, name: string?, reason: string?): (boolean, string)
	local entry = { at = os.time(), kind = "Unban", by = actor, reason = clean(reason, "Lifted by staff") }
	local ok = edit(key(uid), function(rec)
		addLog(rec, uid, entry)
		rec.ban = nil
	end)
	if not ok then
		return false, "Could not save the unban. Try again."
	end
	remember(entry, uid, name)
	if studio then
		return true, "Recorded unban."
	end
	local applied, err = pcall(Players.UnbanAsync, Players, { UserIds = { uid }, ApplyToUniverse = true })
	if not applied then
		warn("[Sanctions] UnbanAsync failed: " .. tostring(err))
		return true, "Lifted the record ban. Roblox Ban API failed: check the Creator Dashboard."
	end
	return true, "Unbanned " .. (name or tostring(uid))
end

-- Automatic enforcement from the anticheat (Guard.lua). Each automatic action on a
-- player's record raises the next one: kick, 1 day, 7 days, then permanent. Only
-- automatic actions in the last 30 days count, so one old mistake fades.
Sanctions.AUTO_LADDER = { 0, 86400, 7 * 86400, -1 } -- 0 is a kick
Sanctions.AUTO_ACTOR = "Anticheat"

function Sanctions.nextAuto(uid: number): number
	local rec = Sanctions.history(uid)
	local recent = 0
	for _, e in rec.log or {} do
		if e.by == Sanctions.AUTO_ACTOR and (e.kind == "Kick" or e.kind == "Ban") and os.time() - (e.at or 0) < 30 * 86400 then
			recent += 1
		end
	end
	local ladder = Sanctions.AUTO_LADDER
	return ladder[math.min(recent + 1, #ladder)]
end

function Sanctions.auto(target: Player, reason: string, case: string?, step: number?): (boolean, string)
	if Sanctions.protected(target.UserId) then
		return false, "Protected account (staff are never removed automatically)."
	end
	step = step or Sanctions.nextAuto(target.UserId)
	if step == 0 then
		return Sanctions.kick(Sanctions.AUTO_ACTOR, target, "Removed by the anticheat: " .. reason, case)
	end
	return Sanctions.ban(Sanctions.AUTO_ACTOR, target.UserId, target.Name, step :: number, "Anticheat: " .. reason, case)
end

-- A short line for staff: "2 warns, 1 kick, banned 3d (case ...)".
function Sanctions.summary(rec: any): string
	if type(rec) ~= "table" then
		return "Clean record"
	end
	local parts = {}
	if (rec.warns or 0) > 0 then
		table.insert(parts, rec.warns .. (if rec.warns == 1 then " warn" else " warns"))
	end
	if (rec.kicks or 0) > 0 then
		table.insert(parts, rec.kicks .. (if rec.kicks == 1 then " kick" else " kicks"))
	end
	local bans = 0
	for _, e in rec.log or {} do
		if e.kind == "Ban" then
			bans += 1
		end
	end
	if bans > 0 then
		table.insert(parts, bans .. (if bans == 1 then " ban" else " bans"))
	end
	local active = Sanctions.activeBan(rec)
	if active then
		table.insert(parts, if active.untilAt == -1 then "BANNED permanently" else "BANNED until " .. os.date("!%m-%d %H:%M UTC", active.untilAt))
	end
	return if #parts > 0 then table.concat(parts, ", ") else "Clean record"
end

-- Finds a UserId from an online name, a UserId, or (online lookup) any username.
function Sanctions.resolve(text: string?): (number?, string?)
	if type(text) ~= "string" or text == "" then
		return nil, nil
	end
	local lower = text:lower():gsub("^@", "")
	for _, p in Players:GetPlayers() do
		if p.Name:lower() == lower or p.DisplayName:lower() == lower then
			return p.UserId, p.Name
		end
	end
	-- A shortened name only counts when exactly one player matches it.
	local match
	for _, p in Players:GetPlayers() do
		if #lower >= 3 and p.Name:lower():sub(1, #lower) == lower then
			if match then
				return nil, nil
			end
			match = p
		end
	end
	if match then
		return match.UserId, match.Name
	end
	local id = tonumber(text)
	if id and id > 0 and id % 1 == 0 then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, id)
		return id, if ok then name else nil
	end
	if lower:match("^[%w_]+$") then
		local ok, uid = pcall(Players.GetUserIdFromNameAsync, Players, lower)
		if ok and uid then
			return uid, lower
		end
	end
	return nil, nil
end

function Sanctions.start()
	local function check(player: Player)
		if Sanctions.protected(player.UserId) then
			return
		end
		local ban = Sanctions.activeBan(read(key(player.UserId)))
		if ban and player.Parent then
			player:Kick(banMessage(ban))
		end
	end
	Players.PlayerAdded:Connect(check)
	for _, p in Players:GetPlayers() do
		task.spawn(check, p)
	end
	if not studio then
		pcall(function()
			Messaging:SubscribeAsync(TOPIC, function(msg)
				local data = msg.Data
				if type(data) ~= "table" or type(data.uid) ~= "number" then
					return
				end
				memory[key(data.uid)] = nil
				local target = Players:GetPlayerByUserId(data.uid)
				if target then
					target:Kick(tostring(data.message or "Removed by staff"))
				end
			end)
		end)
	end
end

return Sanctions
