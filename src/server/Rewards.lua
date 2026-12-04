-- Daily claim track and active playtime rewards. The server owns the clock,
-- payouts and saved claim flags; reconnecting never resets today's progress.
-- Playtime milestones fill up on their own but are claimed by hand in the Rewards
-- panel (that's the fun part). Anything reached but left unclaimed when the UTC day
-- rolls over is paid automatically, so nobody loses what they earned.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Progression = require(script.Parent.Progression)
local Inventory = require(script.Parent.Inventory)
local Rewards = {}
local data, sessions = {}, {}
local function today() return math.floor(os.time() / 86400) end
local function whole(value, default, maximum)
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return default end
	return math.clamp(math.floor(value), 0, maximum)
end
local function lastSeconds() return Config.Rewards.Playtime[#Config.Rewards.Playtime].seconds end
-- Shells reached but never claimed for a finished day.
local function unclaimed(seconds, claimed)
	local owed = 0
	for i, reward in Config.Rewards.Playtime do
		if seconds >= reward.seconds and not claimed[tostring(i)] then owed += reward.shells end
	end
	return owed
end
local function current(player)
	local d = data[player]
	if d and d.day ~= today() then
		d.owed += unclaimed(d.seconds, d.claimed)
		d.day, d.seconds, d.claimed = today(), 0, {}
		local s = sessions[player]
		if s then s.told = {} end
	end
	return d
end
local function payOwed(player, d)
	if d.owed > 0 and player.Parent then
		Progression.addShells(player, d.owed)
		Remotes.Notify:FireClient(player, "Unclaimed playtime rewards: +" .. d.owed .. " Shells", "good")
		d.owed = 0
	end
end
function Rewards.init(player)
	data[player] = { cycle = 0, lastDay = -1, day = today(), seconds = 0, claimed = {}, owed = 0 }
	sessions[player] = { ready = false, activeAt = -math.huge, tickAt = os.clock(), requestAt = -math.huge, told = {} }
end
function Rewards.load(player, saved)
	if type(saved) ~= "table" then return end
	local d = data[player]
	d.cycle = whole(saved.cycle, 0, #Config.Rewards.Daily)
	d.lastDay = whole(saved.lastDay, 0, today())
	local claimed, seconds = {}, whole(saved.seconds, 0, lastSeconds())
	for i in Config.Rewards.Playtime do
		-- String keys survive DataStore JSON round trips without sparse arrays.
		claimed[tostring(i)] = type(saved.claimed) == "table" and saved.claimed[tostring(i)] == true or nil
	end
	d.owed = whole(saved.owed, 0, 100000)
	if saved.day == today() then
		d.seconds, d.claimed = seconds, claimed
	else
		d.owed += unclaimed(seconds, claimed) -- reached on an earlier day, paid on start
	end
end
function Rewards.sync(player, claim)
	local d = current(player)
	local s = sessions[player]
	if d and player.Parent then
		Remotes.RewardState:FireClient(player, {
			cycle = d.cycle, dailyReady = d.lastDay < today(), seconds = d.seconds, claimed = d.claimed,
			resetAt = (today() + 1) * 86400, active = s ~= nil and os.clock() - s.activeAt <= Config.Rewards.IdleGrace,
			claim = claim,
		})
	end
end
function Rewards.start(player)
	local s = sessions[player]
	local d = data[player]
	if s then s.ready, s.tickAt = true, os.clock() end
	if d then
		payOwed(player, d)
		if d.lastDay < today() then Remotes.Notify:FireClient(player, "Your daily reward is ready. Open Rewards (Y) to claim it.", "good") end
	end
	Rewards.sync(player)
end
local function give(player, shells, bonus)
	Progression.addShells(player, shells)
	if bonus then Inventory.add(player, bonus.item, bonus.amount, true) end
end
-- action: "sync" | "daily" | "playtime" (index = which milestone)
function Rewards.request(player, action, index)
	local s = sessions[player]
	if not s or not s.ready or os.clock() - s.requestAt < 0.3 then return end
	if action ~= "daily" and action ~= "sync" and action ~= "playtime" then return end
	s.requestAt = os.clock()
	local d = current(player)
	local claim
	if action == "daily" and d.lastDay < today() then
		d.cycle = d.cycle % #Config.Rewards.Daily + 1
		d.lastDay = today() -- mark first; no yielding between the flag and payout
		local bonus = Config.Rewards.DailyItems[d.cycle]
		give(player, Config.Rewards.Daily[d.cycle], bonus)
		claim = { kind = "daily", index = d.cycle, shells = Config.Rewards.Daily[d.cycle], item = bonus and bonus.item, amount = bonus and bonus.amount }
	elseif action == "playtime" and type(index) == "number" and index == index then
		local reward = Config.Rewards.Playtime[math.floor(index)]
		local key = tostring(math.floor(index))
		if reward and d.seconds >= reward.seconds and not d.claimed[key] then
			d.claimed[key] = true
			give(player, reward.shells, reward.item and { item = reward.item, amount = reward.amount or 1 })
			claim = { kind = "playtime", index = math.floor(index), shells = reward.shells, item = reward.item, amount = reward.item and (reward.amount or 1) }
		end
	end
	Rewards.sync(player, claim)
end
function Rewards.export(player)
	local d = current(player)
	if not d then return nil end
	return { cycle = d.cycle, lastDay = d.lastDay, day = d.day, seconds = math.floor(d.seconds), claimed = table.clone(d.claimed), owed = d.owed }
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
	payOwed(player, d)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if player:GetAttribute("Playing") and root and hum and hum.Health > 0 then
		if s.position and (root.Position - s.position).Magnitude > 0.5 then s.activeAt = now end
		s.position = root.Position
		local actionAt = player:GetAttribute("RewardActiveAt")
		if type(actionAt) == "number" then s.activeAt = math.max(s.activeAt, actionAt) end
		if now - s.activeAt <= Config.Rewards.IdleGrace then
			d.seconds = math.min(d.seconds + elapsed, lastSeconds())
		end
	else
		s.position, s.activeAt = nil, -math.huge
	end
	for i, reward in Config.Rewards.Playtime do
		local key = tostring(i)
		if d.seconds >= reward.seconds and not d.claimed[key] and not s.told[key] then
			s.told[key] = true
			Remotes.Notify:FireClient(player, reward.seconds // 60 .. " minute reward ready. Open Rewards (Y) to claim it.", "good")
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
