--!strict
-- Melee reach, shared by the client (what you can hit) and the server (what it lets
-- you hit), so both agree. Distances are to the nearest solid bit of the target (a
-- tree's trunk, a rock, a body), so a wide canopy or a swinging tool doesn't count.
local Config = require(script.Parent.Config)

local Reach = {}

-- The nearest point of a part's box to pos.
local function closestOn(part: BasePart, pos: Vector3): Vector3
	local local_ = part.CFrame:PointToObjectSpace(pos)
	local h = part.Size / 2
	local c = Vector3.new(math.clamp(local_.X, -h.X, h.X), math.clamp(local_.Y, -h.Y, h.Y), math.clamp(local_.Z, -h.Z, h.Z))
	return part.CFrame:PointToWorldSpace(c)
end

-- Distance from pos to the nearest real part of the model, and that point.
-- Invisible helper parts, effects and held tools are skipped.
function Reach.nearest(model: Model, pos: Vector3): (number, Vector3)
	local best, bestPoint = math.huge, model:GetPivot().Position
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 and not d:FindFirstAncestorWhichIsA("Tool") and not d:FindFirstAncestorWhichIsA("Accessory") then
			local p = closestOn(d, pos)
			local dist = (p - pos).Magnitude
			if dist < best then
				best, bestPoint = dist, p
			end
		end
	end
	if best == math.huge then
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			bestPoint = root.Position
		end
		best = (bestPoint - pos).Magnitude
	end
	return best, bestPoint
end

-- How far in front of root a point is: 1 dead ahead, 0 to the side, -1 behind.
function Reach.facing(root: BasePart, point: Vector3): number
	local to = point - root.Position
	to = Vector3.new(to.X, 0, to.Z)
	if to.Magnitude < 1.2 then
		return 1 -- right on top of you counts as in front
	end
	return root.CFrame.LookVector:Dot(to.Unit)
end

-- The range for a kind of target. mode "contact" is what a swinging tool touches;
-- anything else is a click on the target.
function Reach.range(kind: string?, mode: string?): number
	if mode == "contact" then
		return Config.ContactRange
	elseif kind == "player" then
		return Config.PvpRange
	end
	return Config.HitRange
end

-- Can root hit this model? A click only needs reach (you turn to face it); a
-- contact hit also has to be in front of you. slack adds a little room (the
-- server allows for lag).
function Reach.ok(root: BasePart, model: Model, kind: string?, slack: number?, mode: string?): boolean
	local s = slack or 0
	local dist, point = Reach.nearest(model, root.Position)
	if dist > Reach.range(kind, mode) + s then
		return false
	end
	if mode == "contact" then
		return Reach.facing(root, point) >= Config.AimDot - s * 0.1
	end
	return true
end

return Reach
