-- Who is an admin, kept by UserId in a DataStore so it lasts between servers and visits.
--
-- Two kinds of admin:
--   * Head admins can use the admin menu AND give or take admin from other people.
--     They are: everyone in a Studio playtest, the game's owner (or the owning group's
--     owner), the UserIds in HEAD_ADMINS below, and the accounts in SEED_NAMES.
--   * Admins (given from the menu's Admins tab, or /admin <player>) can use the admin
--     menu and commands, but can't give or take admin.
--
-- Everything is checked here on the server; the client only ever asks. Names are only
-- used to find a UserId once, when admin is given: after that it's the UserId that
-- counts, so a player renaming themselves (or someone taking an old name) changes
-- nothing.
--
-- Other servers pick up a change within REFRESH_SECONDS.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local AdminList = {}

-- Head admins by UserId (find one in a profile's URL: roblox.com/users/<UserId>/profile).
local HEAD_ADMINS: { number } = {
	4365579, -- icemaster3148
}

-- Head admins by username. Each name is looked up ONCE, the first time a live server
-- starts after it's added, and its UserId is pinned in the DataStore; from then on the
-- name is never looked up again, so a later rename (or someone else taking the name)
-- can't move it. To be exact, put the UserId in HEAD_ADMINS instead.
local SEED_NAMES: { string } = {}

local STORE_NAME = "TideboundAdmins_v1"
local KEY = "admins"
local REFRESH_SECONDS = 60

export type Grant = { name: string, by: number?, at: number?, head: boolean? }
type Data = { grants: { [string]: Grant }, seeded: { [string]: number } }

local store: DataStore? = nil
local data: Data = { grants = {}, seeded = {} }
local loaded = false
local changed = Instance.new("BindableEvent")
AdminList.Changed = changed.Event -- fires after the list changes (any server)

do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[Admins] DataStore unavailable, given admins won't load: " .. tostring(result))
	end
end

local function clean(raw: any): Data
	local out: Data = { grants = {}, seeded = {} }
	if type(raw) ~= "table" then
		return out
	end
	for id, g in if type(raw.grants) == "table" then raw.grants else {} do
		if tonumber(id) and type(g) == "table" then
			out.grants[tostring(id)] = { name = tostring(g.name or id), by = tonumber(g.by), at = tonumber(g.at), head = g.head == true }
		end
	end
	for name, id in if type(raw.seeded) == "table" then raw.seeded else {} do
		if type(name) == "string" and tonumber(id) then
			out.seeded[name:lower()] = tonumber(id) :: number
		end
	end
	return out
end

-- Changes the stored list with fn (run inside UpdateAsync, so servers can't clobber
-- each other), then keeps the result. Returns true if it saved.
local function update(fn: (Data) -> ()): (boolean, string?)
	if not store then
		-- No DataStore (Studio without API access): keep it for this server only.
		fn(data)
		changed:Fire()
		return true, "not saved: no DataStore here"
	end
	local result
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(KEY, function(old)
			local d = clean(old)
			fn(d)
			result = d
			return d
		end)
	end)
	if not ok then
		warn("[Admins] Save failed: " .. tostring(err))
		return false, tostring(err)
	end
	data = result
	changed:Fire()
	return true, nil
end

local function refresh()
	if not store then
		return
	end
	local ok, raw = pcall(function()
		return (store :: DataStore):GetAsync(KEY)
	end)
	if ok then
		data = clean(raw)
		loaded = true
		changed:Fire()
	else
		warn("[Admins] Load failed: " .. tostring(raw))
	end
end

local function isOwner(player: Player): boolean
	if RunService:IsStudio() or table.find(HEAD_ADMINS, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
	return ok and rank >= 255
end

-- Can use the admin menu and commands.
function AdminList.isAdmin(player: Player): boolean
	return isOwner(player) or data.grants[tostring(player.UserId)] ~= nil
end

-- Can give and take admin.
function AdminList.isHead(player: Player): boolean
	if isOwner(player) then
		return true
	end
	local g = data.grants[tostring(player.UserId)]
	return g ~= nil and g.head == true
end

-- Everyone given admin, for the menu.
function AdminList.list(): { { userId: number, name: string, head: boolean, by: number?, at: number? } }
	local out = {}
	for id, g in data.grants do
		table.insert(out, { userId = tonumber(id) :: number, name = g.name, head = g.head == true, by = g.by, at = g.at })
	end
	table.sort(out, function(a, b)
		return a.name:lower() < b.name:lower()
	end)
	return out
end

-- Finds a UserId from an online player, a UserId, or an exact username (any server).
-- Returns userId, current username.
function AdminList.resolve(text: string): (number?, string?)
	text = text:gsub("^@", "")
	local id = tonumber(text)
	if id and id > 0 and id == math.floor(id) then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, id)
		return id, if ok then name else tostring(id)
	end
	for _, p in Players:GetPlayers() do
		if p.Name:lower() == text:lower() then
			return p.UserId, p.Name
		end
	end
	local ok, found = pcall(Players.GetUserIdFromNameAsync, Players, text)
	if ok and found then
		local okName, name = pcall(Players.GetNameFromUserIdAsync, Players, found)
		return found, if okName then name else text
	end
	return nil, nil
end

-- by gives admin to userId. Only head admins may. Returns ok, message.
function AdminList.grant(by: Player, userId: number, name: string): (boolean, string)
	if not AdminList.isHead(by) then
		return false, "Only head admins can give admin"
	end
	if data.grants[tostring(userId)] then
		return false, name .. " is already an admin"
	end
	local ok, err = update(function(d)
		d.grants[tostring(userId)] = d.grants[tostring(userId)] or { name = name, by = by.UserId, at = os.time() }
	end)
	if not ok then
		return false, "Couldn't save, try again: " .. tostring(err)
	end
	return true, name .. " is now an admin" .. (if err then " (" .. err .. ")" else "")
end

-- by takes admin from userId. Only head admins may, and never from a head admin.
function AdminList.revoke(by: Player, userId: number): (boolean, string)
	if not AdminList.isHead(by) then
		return false, "Only head admins can take admin away"
	end
	local g = data.grants[tostring(userId)]
	if not g then
		return false, "That player isn't a given admin (owners and Studio can't be removed here)"
	end
	if g.head then
		return false, g.name .. " is a head admin: take them out of SEED_NAMES in AdminList.lua"
	end
	local ok, err = update(function(d)
		local cur = d.grants[tostring(userId)]
		if cur and not cur.head then
			d.grants[tostring(userId)] = nil
		end
	end)
	if not ok then
		return false, "Couldn't save, try again: " .. tostring(err)
	end
	return true, g.name .. " is no longer an admin"
end

-- Pins each SEED_NAMES account as a head admin, by UserId, the first time only.
local function seed()
	for _, name in SEED_NAMES do
		local lower = name:lower()
		if data.seeded[lower] == nil then
			local ok, id = pcall(Players.GetUserIdFromNameAsync, Players, name)
			if ok and id then
				update(function(d)
					if d.seeded[lower] == nil then
						d.seeded[lower] = id
						d.grants[tostring(id)] = { name = name, at = os.time(), head = true }
					end
				end)
				print(("[Admins] %s is head admin as UserId %d"):format(name, id))
			else
				warn("[Admins] Couldn't look up " .. name .. ": " .. tostring(id))
			end
		end
	end
end

function AdminList.start()
	refresh()
	if not store then
		-- Studio without API access: everyone here is a head admin anyway.
		loaded = true
	end
	task.spawn(function()
		while true do
			if loaded and store then
				seed() -- does nothing once every name is pinned
			end
			task.wait(REFRESH_SECONDS)
			refresh()
		end
	end)
end

function AdminList.loaded(): boolean
	return loaded
end

return AdminList
