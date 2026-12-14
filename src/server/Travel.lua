-- Going places, always picked on the map (client PlacePicker.lua). One remote,
-- Remotes.RespawnIsland, carries it all:
--   server -> client  { id, title, subtitle, confirm, skip, seconds, places }  open the map
--   server -> client  { fade = true }                                           a quick fade as you go
--   client -> server  (offerId, placeId | nil)                                  the pick (nil = skip / close)
--   client -> server  ("hop")                                                   Island Selector: travel now
--   client -> server  ("ferry", guideNpc)                                       talk-to-guide: where to?
--
-- Who gets which map:
--   dying      every bed you own is a home you can wake at; Island Selector owners
--              can also pick any island (Places.ISLANDS). Shown when there's a choice.
--   your bed   with two or more beds, pick which one is home (where you wake up).
--   the pass   Island Selector: from anywhere, out of combat, every Places.HopCooldown
--              seconds, after standing still for Places.HopChannel seconds.
--   guides     free for everyone: each guide sails to the islands of its theme.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Places = require(Shared.Places)

local Travel = {}

type Place = { id: string, name: string, at: Vector3, kind: string, blurb: string?, danger: number?, colour: Color3?, current: boolean?, bed: Model? }
type Offer = { id: number, places: { [string]: Place }, onPick: (Place?) -> (), done: boolean }

local offers: { [Player]: Offer } = {}
local nextId = 0
local spawnChoice: { [Player]: Vector3 } = {}

local function worldBuilder()
	return require(script.Parent.WorldBuilder)
end

local function cloverAt(): Vector3?
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	return spawn and spawn.Position + Vector3.new(0, 4, 0)
end

local function landingOf(name: string): Vector3?
	if name == "Clover Island" then
		return cloverAt()
	end
	return worldBuilder().TravelSpots[name]
end

-- The island a point is on (closest landing), for naming beds.
local function islandNear(p: Vector3): string
	local best, bestD = "the sea", math.huge
	for _, info in Places.ISLANDS do
		local at = landingOf(info.name)
		if at then
			local d = (Vector3.new(at.X, 0, at.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude
			if d < bestD then
				best, bestD = info.name, d
			end
		end
	end
	return best
end

function Travel.islands(theme: string?): { Place }
	local list = {}
	for _, info in Places.ISLANDS do
		local at = landingOf(info.name)
		if at and (theme == nil or info.theme == theme) then
			table.insert(list, { id = "isle:" .. info.name, name = info.name, at = at, kind = "island", blurb = info.blurb, danger = info.danger, colour = info.colour })
		end
	end
	return list
end

-- Every bed you own (rebuilt with your base when you come back) is a home.
function Travel.homes(player: Player): { Place }
	local list, count = {}, {}
	local home = player:GetAttribute("BedAt")
	local structures = workspace:FindFirstChild("Structures")
	for _, s in (if structures then structures:GetChildren() else {}) do
		if s:GetAttribute("StructureType") == "Bed" and s:GetAttribute("OwnerId") == player.UserId then
			local core = s:FindFirstChild("Core") :: BasePart?
			local at = (if core then core.Position else s:GetPivot().Position) + Vector3.new(0, 4, 0)
			local isle = islandNear(at)
			count[isle] = (count[isle] or 0) + 1
			table.insert(list, {
				id = "bed:" .. #list + 1, name = "Home on " .. isle .. (if count[isle] > 1 then " " .. count[isle] else ""), at = at, kind = "home", bed = s,
				blurb = "Your bed. You wake up at your home when you die.", current = typeof(home) == "Vector3" and (home - at).Magnitude < 8,
			})
		end
	end
	return list
end

local function inCombat(player: Player)
	return player:GetAttribute("InCombat") or (player:GetAttribute("MobCombatUntil") or 0) > workspace:GetServerTimeNow()
end

local function travel(player: Player, place: Place): boolean
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not character or not hum or not root or hum.Health <= 0 or inCombat(player) or player:GetAttribute("TravelUntil") then return false end
	local from, health = root.Position, hum.Health
	local function valid()
		return player.Parent and character.Parent and player.Character == character and hum.RootPart == root
			and hum.Health >= health and not inCombat(player)
			and (root.Position - from).Magnitude < 0.65 and hum.MoveDirection.Magnitude < 0.05
	end
	local deadline = workspace:GetServerTimeNow() + Places.HopChannel
	player:SetAttribute("TravelUntil", deadline)
	task.spawn(function() pcall(player.RequestStreamAroundAsync, player, place.at, 5) end)
	while valid() and workspace:GetServerTimeNow() < deadline do task.wait(0.05) end
	player:SetAttribute("TravelUntil", nil)
	if not valid() then
		if player.Parent then Remotes.Notify:FireClient(player, "Travel cancelled", "warn") end
		return false
	end
	Remotes.RespawnIsland:FireClient(player, { fade = true })
	hum.Sit = false
	require(script.Parent.Guard).grace(player,3)
	character:PivotTo(CFrame.new(place.at))
	return true
end

function Travel.offer(player: Player, spec: { [string]: any }, places: { Place }, onPick: (Place?) -> ())
	nextId += 1
	local offer: Offer = { id = nextId, places = {}, onPick = onPick, done = false }
	local sent = {}
	for _, p in places do
		offer.places[p.id] = p
		table.insert(sent, { id = p.id, name = p.name, x = p.at.X, z = p.at.Z, kind = p.kind, blurb = p.blurb, danger = p.danger, colour = p.colour, current = p.current })
	end
	local old = offers[player]
	if old and not old.done then
		old.done = true
		task.spawn(old.onPick, nil)
	end
	offers[player] = offer
	Remotes.RespawnIsland:FireClient(player, {
		id = offer.id, title = spec.title, subtitle = spec.subtitle, confirm = spec.confirm, skip = spec.skip,
		seconds = spec.seconds, select = spec.select, places = sent,
	})
	return offer
end

local function hasPass(player: Player): boolean
	return player:GetAttribute("Pass_island_selector") == true
end

local function alive(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return nil, nil, nil
	end
	return character, root, hum
end

-- Island Selector: stand still for a moment, then go.
local function hop(player: Player)
	if player:GetAttribute("TravelUntil") or not hasPass(player) then
		return
	end
	local _, root, hum = alive(player)
	if not root or not hum then
		return
	end
	if inCombat(player) then
		Remotes.Notify:FireClient(player, "You can't travel while in combat", "warn")
		return
	end
	local ready = player:GetAttribute("HopReadyAt") or 0
	if os.time() < ready then
		local left = ready - os.time()
		Remotes.Notify:FireClient(player, "Island Selector ready in " .. (if left >= 60 then math.ceil(left / 60) .. " min" else left .. "s"), "warn")
		return
	end
	local places = Travel.islands(nil)
	for _, h in Travel.homes(player) do
		table.insert(places, h)
	end
	Travel.offer(player, {
		title = "Island Selector", subtitle = "Pick any island or one of your homes. Hold still for " .. Places.HopChannel .. " seconds after choosing.",
		confirm = "Travel here",
	}, places, function(place)
		if not place then
			return
		end
		local _, r, h = alive(player)
		if not r or not h or inCombat(player) then
			return
		end
		if not travel(player, place) then return end
		player:SetAttribute("HopReadyAt", os.time() + Places.HopCooldown)
		Remotes.Notify:FireClient(player, "You arrived at " .. place.name, "good")
	end)
end

-- Island guides: free trips to the islands of their theme.
local function ferry(player: Player, npc: unknown)
	if typeof(npc) ~= "Instance" or not (npc :: Instance):IsA("Model") then
		return
	end
	if player:GetAttribute("TravelUntil") then return end
	local guide = npc :: Model
	local guides = workspace:FindFirstChild("Guides")
	local theme = guide:GetAttribute("GuideTheme")
	if not guides or not guide:IsDescendantOf(guides) or type(theme) ~= "string" then
		return
	end
	local _, root = alive(player)
	if not root or (root.Position - guide:GetPivot().Position).Magnitude > 22 then
		return
	end
	if inCombat(player) then
		Remotes.Notify:FireClient(player, "Lose the fight first, then we'll sail", "warn")
		return
	end
	local ready = player:GetAttribute("GuideReadyAt") or 0
	if os.time() < ready then
		Remotes.Notify:FireClient(player, "The boat is still coming back (" .. (ready - os.time()) .. "s)", "warn")
		return
	end
	local here = islandNear(guide:GetPivot().Position)
	local places = {}
	for _, p in Travel.islands(theme) do
		if p.name ~= here then
			table.insert(places, p)
		end
	end
	Travel.offer(player, {
		title = guide.Name, subtitle = "Free trips to the " .. theme .. " islands. Pick one on the map.", confirm = "Sail there",
	}, places, function(place)
		if not place then
			return
		end
		local _, r = alive(player)
		if not r or (r.Position - guide:GetPivot().Position).Magnitude > 30 or inCombat(player) then
			return
		end
		if not travel(player, place) then return end
		player:SetAttribute("GuideReadyAt", os.time() + Places.GuideCooldown)
		Remotes.Notify:FireClient(player, "The " .. guide.Name .. " drops you on " .. place.name, "good")
	end)
end

-- Using one of your beds: with several, pick which is home on the map.
function Travel.useBed(player: Player, bed: Model, at: Vector3)
	local homes = Travel.homes(player)
	if #homes <= 1 then
		player:SetAttribute("BedAt", at)
		Remotes.Notify:FireClient(player, "This is your home now. You'll wake up here when you die", "good")
		return
	end
	local select = nil
	for _, h in homes do
		if h.bed == bed then
			select = h.id
		end
	end
	Travel.offer(player, { title = "Choose your home", subtitle = "You wake up at your home when you die. Build more beds to add homes.", confirm = "Make this home", select = select }, homes, function(place)
		if place then
			player:SetAttribute("BedAt", place.at)
			Remotes.Notify:FireClient(player, place.name .. " is your home now", "good")
		end
	end)
end

-- Dying: offer homes (and islands, with the pass) if there's a real choice.
-- Returns true if the player is choosing; Travel.choosing(player) says when done.
function Travel.onDied(player: Player): boolean
	Travel.close(player) -- a map left open while alive (travel, a guide) goes away
	local homes = Travel.homes(player)
	local places = homes
	if hasPass(player) then
		for _, p in Travel.islands(nil) do
			table.insert(places, p)
		end
	else
		local at = cloverAt()
		if at then table.insert(places, {id="clover", name="Clover Island", at=at, kind="island"}) end
	end
	Travel.offer(player, {
		title = "Choose where you wake up", subtitle = "Choose a marked location or try a random shore.",
		confirm = "Wake up here", skip = "Random respawn", seconds = Places.DeathChoiceSeconds,
	}, places, function(place)
		if not place then
			local spots = worldBuilder().SpawnSpots
			if #spots > 0 then spawnChoice[player] = spots[math.random(#spots)].at else spawnChoice[player] = cloverAt() end
			return
		end
		if place.kind == "home" then
			player:SetAttribute("BedAt", place.at)
		else
			spawnChoice[player] = place.at
		end
	end)
	return true
end

function Travel.choosing(player: Player): boolean
	local offer = offers[player]
	return offer ~= nil and not offer.done
end

-- Stop waiting on an open map (the death choice ran out of time).
function Travel.close(player: Player)
	local offer = offers[player]
	if offer and not offer.done then
		offer.done = true
		offer.onPick(nil)
	end
end

-- Where the death choice says to wake up (an island), once.
function Travel.takeSpawn(player: Player): Vector3?
	local at = spawnChoice[player]
	spawnChoice[player] = nil
	return at
end

function Travel.start()
	Remotes.RespawnIsland.OnServerEvent:Connect(function(player, a, b)
		if not require(script.Parent.Guard).allow(player,"Travel",a,b) then return end
		if a == "hop" then
			hop(player)
			return
		elseif a == "ferry" then
			ferry(player, b)
			return
		end
		local offer = offers[player]
		if not offer or offer.done or a ~= offer.id then
			return
		end
		offer.done = true
		local place = if type(b) == "string" then offer.places[b] else nil
		offer.onPick(place)
	end)
	Players.PlayerRemoving:Connect(function(player)
		offers[player] = nil
		spawnChoice[player] = nil
	end)
end

return Travel
