-- Keeps new players and fresh respawns from being spawn-killed by other players.
--  * New-player protection: until you reach Config.NewPlayerProtection.untilLevel,
--    or have played Config.NewPlayerProtection.minutes with it on (whichever comes
--    first), other players can't hurt you. The minutes left are saved, so leaving
--    and rejoining doesn't reset them.
--  * Respawn shield: for Config.RespawnShieldSeconds after every spawn, nobody can
--    hurt you, so campers can't kill you the moment you wake up.
--  * Either one ends the moment you hit another player or someone's building:
--    you can't hide behind it while you fight. Ending new-player protection that
--    way is for good.
--  * Only other players are blocked. Beasts, bosses, hunger and drowning still hurt.
--  * Shown to everyone as a shield badge over your head (the Protected attribute,
--    see client Nameplates.lua), and to you as a line over the hotbar with the time
--    left (client Combat.lua).
-- Attributes on the Player (server-set, the client only reads them):
--   Protected        true while either kind of protection is on
--   ProtectedUntil   server time new-player protection runs out (if nothing else ends it first)
--   ShieldUntil      server time the respawn shield runs out
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local SpawnProtection = {}

local P = Config.NewPlayerProtection
-- Seconds of new-player protection each player has left (0 = over for good).
local left: { [Player]: number } = {}
-- Bumped whenever a respawn shield starts or ends, so an old timer can't end a new one.
local shieldGen: { [Player]: number } = {}

local function newbieOn(player: Player): boolean
	return (left[player] or 0) > 0
end

local function shieldOn(player: Player): boolean
	local untilT = player:GetAttribute("ShieldUntil")
	return type(untilT) == "number" and untilT > workspace:GetServerTimeNow()
end

local function refresh(player: Player)
	local newbie = newbieOn(player)
	player:SetAttribute("ProtectedUntil", if newbie then workspace:GetServerTimeNow() + left[player] else nil)
	player:SetAttribute("Protected", if newbie or shieldOn(player) then true else nil)
end

local function endNewbie(player: Player, why: string?)
	if not newbieOn(player) then
		return
	end
	left[player] = 0
	refresh(player)
	if why then
		Remotes.Notify:FireClient(player, why, "warn")
	end
end

local function endShield(player: Player)
	shieldGen[player] = (shieldGen[player] or 0) + 1
	player:SetAttribute("ShieldUntil", nil)
	refresh(player)
end

-- Can other players hurt this player right now?
function SpawnProtection.isProtected(player: Player): boolean
	return newbieOn(player) or shieldOn(player)
end

-- The line shown to someone who tries to hit a protected player.
function SpawnProtection.reason(victim: Player): string
	if newbieOn(victim) then
		return victim.DisplayName .. " is a new player and can't be attacked yet"
	end
	return victim.DisplayName .. " just respawned and can't be attacked yet"
end

-- The player hit another player or someone's building: their protection ends.
function SpawnProtection.attacked(player: Player)
	if shieldOn(player) then
		endShield(player)
	end
	endNewbie(player, "You attacked, so your new-player protection is gone. Other players can fight back now!")
end

-- For saving: seconds of new-player protection left (0 once it's over).
function SpawnProtection.export(player: Player): number?
	return left[player]
end

-- Starts a player's protection once their save has loaded. `saved` is what export
-- gave last time (nil for a brand new player, or a save from before this existed).
-- Only the first call counts (Save calls it with the save, Main again for everyone).
function SpawnProtection.load(player: Player, saved: any)
	if left[player] ~= nil or not player.Parent then
		return
	end
	local secs = P.minutes * 60
	if type(saved) == "number" and saved == saved then
		secs = math.clamp(saved, 0, P.minutes * 60)
	end
	if (player:GetAttribute("Level") or 1) >= P.untilLevel then
		secs = 0
	end
	left[player] = secs
	refresh(player)
	if secs > 0 then
		Remotes.Notify:FireClient(player, "New-player protection: other players can't hurt you until level " .. P.untilLevel .. ", or for " .. math.ceil(secs / 60) .. " minutes. Attacking anyone ends it.", "good")
	end
end

local function startShield(player: Player)
	if Config.RespawnShieldSeconds <= 0 then
		return
	end
	shieldGen[player] = (shieldGen[player] or 0) + 1
	local gen = shieldGen[player]
	player:SetAttribute("ShieldUntil", workspace:GetServerTimeNow() + Config.RespawnShieldSeconds)
	refresh(player)
	task.delay(Config.RespawnShieldSeconds + 0.05, function()
		if shieldGen[player] == gen and player.Parent then
			endShield(player)
		end
	end)
end

function SpawnProtection.removePlayer(player: Player)
	left[player] = nil
	shieldGen[player] = nil
end

function SpawnProtection.start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			startShield(player)
		end)
		if player.Character then
			startShield(player)
		end
		-- Hitting the level ends new-player protection.
		player:GetAttributeChangedSignal("Level"):Connect(function()
			if newbieOn(player) and (player:GetAttribute("Level") or 1) >= P.untilLevel then
				endNewbie(player, "You reached level " .. P.untilLevel .. ": your new-player protection has worn off. Watch out for other players!")
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
	-- The clock only runs while you're in the game.
	task.spawn(function()
		local TICK = 5
		while true do
			task.wait(TICK)
			for player, secs in left do
				if secs > 0 and player.Parent then
					left[player] = math.max(0, secs - TICK)
					if left[player] <= 0 then
						left[player] = 1 -- so endNewbie sees it on and tells them
						endNewbie(player, "Your new-player protection has worn off. Watch out for other players!")
					end
				end
			end
		end
	end)
end

return SpawnProtection
