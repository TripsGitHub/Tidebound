-- Pings and notes on the map (the client side is in Minimap.lua).
--   ping  (x, z): shown to you and everyone in your tribe for 45 seconds, in your
--         tribe colour. One every 2 seconds at most.
--   notes ("x;z;text|..."): your own labels on the map, up to 20, 40 characters each.
--         The text is run through Roblox's filter, then saved with your data (player
--         attribute MapNotes, Save.lua) and sent back to you filtered.
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MapMarks = {}

local PING_GAP = 2
local MAX_NOTES = 20
local MAX_TEXT = 40
local LIMIT = 6000 -- studs from the middle of the map
local lastPing: { [Player]: number } = {}

local function filter(player: Player, text: string): string?
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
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
	if type(text) ~= "string" or #text > 2000 then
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
			words = string.sub((string.gsub(words, "[|;\n]", " ")), 1, MAX_TEXT)
			if string.match(words, "%S") then
				local clean = filter(player, words)
				if clean then
					table.insert(out, string.format("%d;%d;%s", math.floor(x), math.floor(z), clean))
				end
			end
		end
	end
	local saved = table.concat(out, "|")
	player:SetAttribute("MapNotes", saved)
	Remotes.MapNotes:FireClient(player, saved)
end

function MapMarks.start()
	Remotes.MapPing.OnServerEvent:Connect(onPing)
	Remotes.MapNotes.OnServerEvent:Connect(onNotes)
	Players.PlayerRemoving:Connect(function(player)
		lastPing[player] = nil
	end)
end

return MapMarks
