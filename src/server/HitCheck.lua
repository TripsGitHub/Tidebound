-- Extra checks on melee hits against players, against kill aura and remote replays
-- (SimpleSpy-style scripts that fire the Hit remote at whoever is near). Reach and the
-- swing cooldown are already checked in Harvest.onHit. A hit is refused when:
--   * the target is behind the attacker (more than about 100 degrees off their facing),
--   * a solid anchored wall is between them,
--   * the target is past touching range and the aim point sent with the hit isn't on
--     (or near) the target's body. Swinging without pointing only reaches what the
--     tool touches; clicking further needs the pointer on them.
-- Refused hits are "Aura" signals; repeated ones open a case and count as strikes
-- (Guard.lua), which can kick or ban automatically.
-- Honest limit: a script that turns the character, aims at the body and waits out the
-- cooldown makes hits a fast, accurate human could make. Those can only be caught by
-- reports and the review desk replays.
local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Reach = require(game:GetService("ReplicatedStorage").Shared.Reach)
local Guard = require(script.Parent.Guard)

local HitCheck = {}

local AIM_SLACK = 6 -- studs: the target moves between the attacker's screen and the server
local recent: any = setmetatable({}, { __mode = "k" })

local params = RaycastParams.new()
params.RespectCanCollide = true

function HitCheck.player(attacker: Player, root: BasePart, target: Model, aim: unknown): boolean
	local distance, point = Reach.nearest(target, root.Position)
	-- Behind you.
	if Reach.facing(root, point) < -0.2 then
		Guard.signal(attacker, "Aura", 1, "hit behind")
		return false
	end
	-- Through a wall: head to the nearest point on the target.
	local from = root.Position + Vector3.new(0, 1.5, 0)
	params.FilterDescendantsInstances = { attacker.Character :: Instance, target }
	local hit = workspace:Raycast(from, point - from, params)
	if hit and hit.Instance:IsA("BasePart") and hit.Instance.Anchored and hit.Instance.CanCollide and hit.Instance.Transparency < 0.9 then
		Guard.signal(attacker, "Aura", 1, "hit through " .. hit.Instance.Name)
		return false
	end
	-- Past touching range: the pointer must be on them.
	if distance > Config.ContactRange + 4 then
		local onTarget = typeof(aim) == "Vector3" and (Reach.nearest(target, aim :: Vector3)) <= AIM_SLACK
		if not onTarget then
			Guard.signal(attacker, "Aura", 1, "aim off target")
			return false
		end
	end
	-- Many different victims in a few seconds is aura-like; it's recorded, not refused.
	local victim = Players:GetPlayerFromCharacter(target)
	local list = recent[attacker] or {}
	recent[attacker] = list
	local now = os.clock()
	table.insert(list, { now, victim :: Player })
	while list[1] and now - list[1][1] > 3 do
		table.remove(list, 1)
	end
	local seen, distinct = {}, 0
	for _, e in list do
		if e[2] and not seen[e[2]] then
			seen[e[2]] = true
			distinct += 1
		end
	end
	if distinct >= 3 then
		Guard.signal(attacker, "Aura", distinct, "hit " .. distinct .. " players in 3s")
	end
	return true
end

return HitCheck
