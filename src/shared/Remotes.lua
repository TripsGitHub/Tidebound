-- The messages the client and server send each other.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	-- server -> client
	"Inventory", -- (items, equippedTool, armour, bagSize)
	"Notify", -- (text, style?) style: "warn" | "good" | nil
	"WorldEvent", -- (text) posted in everyone's chat as a server message
	"PickedUp", -- (itemId, amount) shows in the pickup feed
	"QuestState", -- (progress, claimed)
	"RewardState", -- daily track and server-counted playtime progress
	"NpcDialogue", -- (npc, {name, line, panel?, target?}) RPG conversation
	"OpenPanel", -- (panelName) "quests" | "shop"
	"Swing", -- (character)
	"HitFeedback", -- (target)
	"Marker", -- (position, amount, kind, itemId?) kind: "hit" | "harvest" damage you dealt
	"WorldFx", -- (kind, ...) big event effects: "quake", "sky", "bomb", "ejecta", "meteor", "impact", "flake"
	"ChestState", -- (chestModel, contents | nil) open/refresh the chest panel; nil closes it
	"Arrow", -- (character, from, to, hit) an arrow flying from a bow
	"RaftState", -- (raftModel | nil) you're sitting on a raft (for the steer hint)
	"AdminState", -- (state) admin menu: islands, players, mobs (admins only)
	"CrateOpened", -- (crateId, { {itemId, amount} }) plays the crate-opening screen
	"KillFeed", -- (killer, killerLevel?, weaponId?, victim, victimLevel) a line in the kill feed
	"TribeState", -- ({ {name, color, max, open, chief, members = { {id, name, level, chief} } } }) every tribe on the server
	"StaffWarning", -- (reason, totalWarnings) a staff warning: a 30-second notice (client/WarnPrompt.client.lua)
	"TribeInvite", -- (kind "invite" | "request", tribeName, color, fromName, fromId?) a popup to answer
	-- client -> server
	"Hit", -- (target)
	"Equip", -- (itemId or nil) hold a tool/food/placeable
	"Wear", -- (itemId) put on / take off armour
	"Craft", -- (recipeId)
	"Eat", -- (itemId)
	"Drop", -- (itemId)
	"PickUp", -- (dropModel)
	"EatDrop", -- (dropModel)
	"Place", -- (itemId, position, rotation, tiles?, lift?) tiles: surface size in cells; lift: base height steps
	"BaseAction", -- ("retrieve" | "reset") your base
	"Use", -- (model, promptName?) clicked a thing: do its action (server Use.lua)
	"CancelBuild", -- () put the buildable away; refunds it if it was just crafted
	"ClaimQuest", -- (questId)
	"RewardRequest", -- ("daily" | "sync") server validates claims
	"Buy", -- (shopEntryId)
	"ChestMove", -- (chestModel, itemId, "put" | "take") move a whole stack
	"Launch", -- (itemId) put a raft in the water in front of you
	"AdminRun", -- (commandText) a command from the admin menu, e.g. "tp Tide Isle"
	"ToggleLock", -- (structureModel) the owner locks / unlocks their build
	"MapPing", -- client -> server (x, z) drop a ping; server -> client (fromName, x, z, colour) show one (you and your tribe)
	"MapNotes", -- client -> server (text) your map notes "x;z;text|..."; server -> client (text) them filtered, saved with your data
	"HotbarLayout", -- (text) your pinned hotbar slots, "id,id,,id", saved with your data
	"SaveSettings", -- (json) your settings (client Settings.lua), saved with your data
	"StoreBuy", -- (storeId, "shells" | "robux") server-priced purchase
	"StoreResult", -- server -> client: confirmed purchase celebration
	"RespawnIsland", -- server -> client: choices; client -> server: chosen island
	"StoreWear", -- (cosmeticId) wear / take off a cosmetic you own
	"WandererTrade", -- (traderModel, "buy" | "sell" | "swap", index, item) trade with a trader (Wanderers.lua)
	"Play", -- () pressed Play on the start screen: spawn me (Main.server.lua)
	"ReadUpdate",
	"TribeAction", -- (action, a?, b?, c?) create(name, colour, {max, open})/invite/accept/decline/request/admit/leave/kick/chief/settings({open?, max?}) (Tribes.lua)
}

local folder: Folder
if RunService:IsServer() or not RunService:IsRunning() then -- (edit mode: the map bake)
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in NAMES do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local Remotes = {}
for _, name in NAMES do
	Remotes[name] = folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
