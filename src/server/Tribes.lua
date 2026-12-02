-- Tribes, the Island Tribes way: start one with a name and a colour, invite players
-- (they accept or decline), ask to join one, leave, and the chief can kick or hand
-- over the chief's role. Tribe mates can't hurt each other (Combat.canHurt) and can
-- use each other's builds unless locked (Access.lua). Tribes last for the server.
--   player attributes: Tribe (name), TribeColor (Color3), TribeChief (true for the chief)
--   TribeState (server -> all): the list of tribes, sent on every change
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Tribes = {}

Tribes.COLORS = {
	Color3.fromRGB(214, 64, 52), Color3.fromRGB(236, 150, 40), Color3.fromRGB(240, 210, 60), Color3.fromRGB(90, 180, 70),
	Color3.fromRGB(60, 170, 200), Color3.fromRGB(70, 100, 220), Color3.fromRGB(160, 80, 210), Color3.fromRGB(236, 120, 180),
}
local MAX_MEMBERS = 8 -- the most a chief can set
local MIN_MEMBERS = 2
local INVITE_SECONDS = 30

-- max: the member limit the chief picked (2 to 8). open: anyone may join straight
-- away; otherwise players ask and the chief lets them in, or the chief invites.
type Tribe = { name: string, color: Color3, chief: Player, members: { Player }, max: number, open: boolean }
local tribes: { [string]: Tribe } = {}
local invites: { [Player]: { [string]: number } } = {} -- invited player -> tribe -> expiry
local requests: { [string]: { [Player]: number } } = {} -- tribe -> asking player -> expiry

local function tribeOf(player: Player): Tribe?
	local name = player:GetAttribute("Tribe")
	return name and tribes[name] or nil
end

local function broadcast()
	local list = {}
	for _, t in tribes do
		local members = {}
		for _, m in t.members do
			table.insert(members, { id = m.UserId, name = m.DisplayName, level = m:GetAttribute("Level") or 1, chief = m == t.chief })
		end
		table.insert(list, { name = t.name, color = t.color, members = members, max = t.max, open = t.open, chief = t.chief.UserId })
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	Remotes.TribeState:FireAllClients(list)
end

local function setMember(player: Player, t: Tribe?)
	player:SetAttribute("Tribe", t and t.name or nil)
	player:SetAttribute("TribeColor", t and t.color or nil)
	player:SetAttribute("TribeChief", if t and t.chief == player then true else nil)
end

local function join(player: Player, t: Tribe)
	table.insert(t.members, player)
	setMember(player, t)
	for _, m in t.members do
		Remotes.Notify:FireClient(m, player.DisplayName .. " joined " .. t.name, "good")
	end
	if invites[player] then
		invites[player] = nil
	end
	broadcast()
end

local function leave(player: Player, why: string?)
	local t = tribeOf(player)
	if not t then
		return
	end
	local i = table.find(t.members, player)
	if i then
		table.remove(t.members, i)
	end
	setMember(player, nil)
	if #t.members == 0 then
		tribes[t.name] = nil
		requests[t.name] = nil
	else
		if t.chief == player then
			t.chief = t.members[1]
			setMember(t.chief, t)
			Remotes.Notify:FireClient(t.chief, "You are now the chief of " .. t.name, "good")
		end
		for _, m in t.members do
			Remotes.Notify:FireClient(m, player.DisplayName .. " " .. (why or "left") .. " the tribe", "warn")
		end
	end
	broadcast()
end

local function filtered(player: Player, text: string): string?
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return nil
	end
	return result
end

local function byId(id: any): Player?
	return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
end

local actions = {}

-- A colour from the client: one of the swatches (a number) or a mixed colour
-- (Color3). Very dark colours are lifted so the name stays readable on it.
local function pickColor(c: any): Color3
	if typeof(c) == "Color3" then
		local h, s, v = c:ToHSV()
		return Color3.fromHSV(h, math.clamp(s, 0, 1), math.clamp(v, 0.25, 1))
	end
	return Tribes.COLORS[if type(c) == "number" then math.clamp(math.floor(c), 1, #Tribes.COLORS) else 1]
end

function actions.create(player: Player, name: any, colorIndex: any, opts: any)
	if tribeOf(player) then
		Remotes.Notify:FireClient(player, "Leave your tribe first", "warn")
		return
	end
	if type(name) ~= "string" then
		return
	end
	name = string.gsub(name, "^%s+", "")
	name = string.gsub(name, "%s+$", "")
	if #name < 3 or #name > 18 then
		Remotes.Notify:FireClient(player, "Tribe names are 3 to 18 letters", "warn")
		return
	end
	local clean = filtered(player, name)
	if not clean or string.find(clean, "#") then
		Remotes.Notify:FireClient(player, "Try another name", "warn")
		return
	end
	if tribes[clean] then
		Remotes.Notify:FireClient(player, "There's already a tribe called " .. clean, "warn")
		return
	end
	local color = pickColor(colorIndex)
	local max = MAX_MEMBERS
	local open = false
	if type(opts) == "table" then
		if type(opts.max) == "number" and opts.max == opts.max then
			max = math.clamp(math.floor(opts.max), MIN_MEMBERS, MAX_MEMBERS)
		end
		open = opts.open == true
	end
	local t: Tribe = { name = clean, color = color, chief = player, members = {}, max = max, open = open }
	tribes[clean] = t
	join(player, t)
	Remotes.WorldEvent:FireAllClients(player.DisplayName .. " founded the tribe " .. clean .. "!")
end

function actions.invite(player: Player, targetId: any)
	local t = tribeOf(player)
	local target = byId(targetId)
	if not t or not target or target == player then
		return
	end
	if tribeOf(target) then
		Remotes.Notify:FireClient(player, target.DisplayName .. " is already in a tribe", "warn")
		return
	end
	if #t.members >= t.max then
		Remotes.Notify:FireClient(player, "Your tribe is full (" .. t.max .. ")", "warn")
		return
	end
	invites[target] = invites[target] or {}
	invites[target][t.name] = os.clock() + INVITE_SECONDS
	Remotes.TribeInvite:FireClient(target, "invite", t.name, t.color, player.DisplayName)
	Remotes.Notify:FireClient(player, "Invited " .. target.DisplayName, "good")
end

function actions.accept(player: Player, tribeName: any)
	local t = type(tribeName) == "string" and tribes[tribeName]
	local until_ = invites[player] and invites[player][tribeName]
	if not t or not until_ or until_ < os.clock() or tribeOf(player) then
		Remotes.Notify:FireClient(player, "That invite has run out", "warn")
		return
	end
	if #t.members >= t.max then
		Remotes.Notify:FireClient(player, t.name .. " is full", "warn")
		return
	end
	join(player, t)
end

function actions.decline(player: Player, tribeName: any)
	if invites[player] and type(tribeName) == "string" then
		invites[player][tribeName] = nil
	end
end

-- Ask to join: the chief gets the request and can let you in.
function actions.request(player: Player, tribeName: any)
	local t = type(tribeName) == "string" and tribes[tribeName]
	if not t or tribeOf(player) then
		return
	end
	if #t.members >= t.max then
		Remotes.Notify:FireClient(player, t.name .. " is full", "warn")
		return
	end
	-- Open tribes take you straight in.
	if t.open then
		join(player, t)
		return
	end
	requests[t.name] = requests[t.name] or {}
	requests[t.name][player] = os.clock() + INVITE_SECONDS
	Remotes.TribeInvite:FireClient(t.chief, "request", t.name, t.color, player.DisplayName, player.UserId)
	Remotes.Notify:FireClient(player, "Asked to join " .. t.name, "good")
end

function actions.admit(player: Player, targetId: any)
	local t = tribeOf(player)
	local target = byId(targetId)
	if not t or t.chief ~= player or not target then
		return
	end
	local until_ = requests[t.name] and requests[t.name][target]
	if not until_ or until_ < os.clock() or tribeOf(target) then
		return
	end
	requests[t.name][target] = nil
	if #t.members < t.max then
		join(target, t)
	end
end

-- The chief's settings after founding: open or invite only, and the member limit
-- (never below how many are in it now).
function actions.settings(player: Player, opts: any)
	local t = tribeOf(player)
	if not t or t.chief ~= player or type(opts) ~= "table" then
		return
	end
	if type(opts.open) == "boolean" then
		t.open = opts.open
	end
	if type(opts.max) == "number" and opts.max == opts.max then
		t.max = math.clamp(math.floor(opts.max), math.max(MIN_MEMBERS, #t.members), MAX_MEMBERS)
	end
	broadcast()
end

function actions.leave(player: Player)
	leave(player)
end

function actions.kick(player: Player, targetId: any)
	local t = tribeOf(player)
	local target = byId(targetId)
	if not t or t.chief ~= player or not target or target == player or tribeOf(target) ~= t then
		return
	end
	Remotes.Notify:FireClient(target, "You were removed from " .. t.name, "warn")
	leave(target, "was removed from")
end

function actions.chief(player: Player, targetId: any)
	local t = tribeOf(player)
	local target = byId(targetId)
	if not t or t.chief ~= player or not target or tribeOf(target) ~= t then
		return
	end
	t.chief = target
	setMember(player, t)
	setMember(target, t)
	for _, m in t.members do
		Remotes.Notify:FireClient(m, target.DisplayName .. " is now chief of " .. t.name, "good")
	end
	broadcast()
end

function Tribes.start()
	Remotes.TribeAction.OnServerEvent:Connect(function(player, action, a, b, c)
		local f = type(action) == "string" and actions[action]
		if f then
			f(player, a, b, c)
		end
	end)
	Players.PlayerAdded:Connect(function()
		task.delay(3, broadcast)
	end)
	Players.PlayerRemoving:Connect(function(player)
		leave(player, "left the game and")
		invites[player] = nil
	end)
end

Tribes.leave = leave
return Tribes
