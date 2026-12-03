-- Daily claim track and active playtime rewards. The server owns the clock,
-- payouts and saved claim flags; reconnecting never resets today's progress.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Progression = require(script.Parent.Progression)
local Rewards = {}
local data, sessions = {}, {}
local function today() return math.floor(os.time() / 86400) end
local function whole(value, default, maximum)
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return default end
	return math.clamp(math.floor(value), 0, maximum)
end
local function current(player)
	local d = data[player]
	if d and d.day ~= today() then
		d.day, d.seconds, d.claimed = today(), 0, {}
	end
	return d
end
function Rewards.init(player)
	data[player] = { cycle = 0, lastDay = -1, day = today(), seconds = 0, claimed = {} }
	sessions[player] = { ready = false, activeAt = -math.huge, tickAt = os.clock(), requestAt = -math.huge }
end
function Rewards.load(player, saved)
	if type(saved) ~= "table" then return end
	local d = data[player]
	d.cycle = whole(saved.cycle, 0, #Config.Rewards.Daily)
	d.lastDay = whole(saved.lastDay, 0, today())
	if saved.day == today() then
		d.seconds = whole(saved.seconds, 0, Config.Rewards.Playtime[#Config.Rewards.Playtime].seconds)
		for i in Config.Rewards.Playtime do
			-- String keys survive DataStore JSON round trips without sparse arrays.
			d.claimed[tostring(i)] = type(saved.claimed) == "table" and saved.claimed[tostring(i)] == true or nil
		end
	end
end
function Rewards.sync(player)
	local d = current(player)
	if d and player.Parent then
		Remotes.RewardState:FireClient(player, { cycle = d.cycle, dailyReady = d.lastDay < today(), seconds = d.seconds, claimed = d.claimed, resetAt = (today() + 1) * 86400 })
	end
end
function Rewards.start(player)
	local s = sessions[player]
	if s then s.ready, s.tickAt = true, os.clock() end
	Rewards.sync(player)
end
function Rewards.request(player, action)
	local s = sessions[player]
	if not s or not s.ready or (action ~= "daily" and os.clock() - s.requestAt < 0.5) then return end
	if action ~= "daily" and action ~= "sync" then return end
	s.requestAt = os.clock()
	local d = current(player)
	if action == "daily" and d.lastDay < today() then
		d.cycle = d.cycle % #Config.Rewards.Daily + 1
		d.lastDay = today() -- mark first; no yielding between the flag and payout
		local amount = Config.Rewards.Daily[d.cycle]
		Progression.addShells(player, amount)
		Remotes.Notify:FireClient(player, "Daily reward: +" .. amount .. " Shells", "good")
	end
	Rewards.sync(player)
end
function Rewards.export(player)
	local d = current(player)
	if not d then return nil end
	return { cycle = d.cycle, lastDay = d.lastDay, day = d.day, seconds = math.floor(d.seconds), claimed = table.clone(d.claimed) }
end
function Rewards.removePlayer(player) data[player], sessions[player] = nil, nil end
-- Only server-observed movement or gameplay counts. Idle grace permits reading,
-- crafting and trading without paying for an unattended session indefinitely.
function Rewards.step(player, now)
	local s = sessions[player]
	if not s or not s.ready then return end
	local d = current(player)
	local elapsed = math.clamp(now - s.tickAt, 0, 10)
	s.tickAt = now
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if player:GetAttribute("Playing") and root and hum and hum.Health > 0 then
		if s.position and (root.Position - s.position).Magnitude > 0.5 then s.activeAt = now end
		s.position = root.Position
		local actionAt = player:GetAttribute("RewardActiveAt")
		if type(actionAt) == "number" then s.activeAt = math.max(s.activeAt, actionAt) end
		if now - s.activeAt <= Config.Rewards.IdleGrace then
			d.seconds = math.min(d.seconds + elapsed, Config.Rewards.Playtime[#Config.Rewards.Playtime].seconds)
		end
	else
		s.position, s.activeAt = nil, -math.huge
	end
	for i, reward in Config.Rewards.Playtime do
		local key = tostring(i)
		if d.seconds >= reward.seconds and not d.claimed[key] then
			d.claimed[key] = true
			Progression.addShells(player, reward.shells)
			Remotes.Notify:FireClient(player, "Playtime reward: +" .. reward.shells .. " Shells", "good")
		end
	end
	Rewards.sync(player)
end
task.spawn(function()
	while true do
		task.wait(5)
		for _, player in Players:GetPlayers() do Rewards.step(player, os.clock()) end
	end
end)
return Rewards
