-- Pings and notes on the map (the client side is in Minimap.lua).
--   ping  (x, z): shown to you and everyone in your tribe for 45 seconds, in your
--         tribe colour. One every 2 seconds at most.
--   notes ("x;z;text;icon;colour|..."): your own labels on the map, up to 20, 120
--         characters each, with an icon key (pin, star, home, fight, danger, loot, ore,
--         flag) and a colour number (1 to 6). Old saves without icon and colour load
--         as a cream pin.
--         The text is run through Roblox's filter, then saved with your data (player
--         attribute MapNotes, Save.lua) and sent back to you filtered.
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MapMarks = {}

local PING_GAP = 2
local MAX_NOTES = 20
local MAX_TEXT = 120
local ICONS = { pin = true, star = true, home = true, fight = true, danger = true, loot = true, ore = true, flag = true }
local COLOURS = 6
local LIMIT = 20000 -- studs from the middle of the map
local filtered: { [Player]: { [string]: string } } = {} -- text already run through the filter
local lastPing: { [Player]: number } = {}

local function filter(player: Player, text: string): string?
	local cache = filtered[player]
	if not cache then
		cache = {}
		filtered[player] = cache
	end
	if cache[text] then
		return cache[text]
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if ok then
		cache[text] = result
		cache[result] = result -- the filtered text comes back on the next save
		return result
	end
	return nil
end

local function onPing(player: Player, x: unknown, z: unknown)
	if type(x) ~= "number" or type(z) ~= "number" or x ~= x or z ~= z or math.abs(x) > LIMIT or math.abs(z) > LIMIT then
		return
	end
	local now = os.clock()
	if (lastPing[player] or 0) + PING_GAP > now then
		return
	end
	lastPing[player] = now
	local tribe = player:GetAttribute("Tribe")
	local colour = player:GetAttribute("TribeColor")
	if typeof(colour) ~= "Color3" then
		colour = Color3.fromRGB(255, 214, 90)
	end
	for _, other in Players:GetPlayers() do
		if other == player or (tribe and other:GetAttribute("Tribe") == tribe) then
			Remotes.MapPing:FireClient(other, player.DisplayName, x, z, colour)
		end
	end
end

local function onNotes(player: Player, text: unknown)
	if type(text) ~= "string" or #text > 4000 then
		return
	end
	local out = {}
	for chunk in string.gmatch(text, "[^|]+") do
		if #out >= MAX_NOTES then
			break
		end
		local bits = string.split(chunk, ";")
		local x, z = tonumber(bits[1]), tonumber(bits[2])
		local words = bits[3]
		if x and z and words and math.abs(x) <= LIMIT and math.abs(z) <= LIMIT then
			words = (string.gsub(words, "[|;\n\r]", " "))
			local cut = utf8.offset(words, MAX_TEXT + 1)
			if cut and cut <= #words then
				words = string.sub(words, 1, cut - 1)
			end
			local icon = if bits[4] and ICONS[bits[4]] then bits[4] else "pin"
			local colour = math.clamp(math.floor(tonumber(bits[5]) or 1), 1, COLOURS)
			if string.match(words, "%S") then
				local clean = filter(player, words)
				if clean then
					clean = (string.gsub(clean, "[|;\n\r]", " "))
					table.insert(out, string.format("%d;%d;%s;%s;%d", math.floor(x), math.floor(z), clean, icon, colour))
				end
			end
		end
	end
	local saved = table.concat(out, "|")
	player:SetAttribute("MapNotes", saved)
	Remotes.MapNotes:FireClient(player, saved)
end

function MapMarks.start()
	Remotes.MapPing.OnServerEvent:Connect(require(script.Parent.Guard).protect("MapPing", onPing))
	Remotes.MapNotes.OnServerEvent:Connect(require(script.Parent.Guard).protect("MapNotes", onNotes))
	Players.PlayerRemoving:Connect(function(player)
		lastPing[player] = nil
		filtered[player] = nil
	end)
end

return MapMarks
