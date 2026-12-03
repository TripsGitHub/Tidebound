-- Click to use. Every action prompt on a build or in the world (gates, chests, plant
-- boxes, carts, rafts, beds, traders, boards, boss gates) is bound here as well as to
-- its ProximityPrompt, so clicking or tapping the thing does the same as its key,
-- from a little further than the prompt reaches, and whichever prompt is nearest
-- doesn't matter (client/Interact.lua sends Remotes.Use). Each handler still checks
-- who may use it (Access.canUse and friends).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Use = {}

local handlers: { [ProximityPrompt]: (Player) -> () } = setmetatable({}, { __mode = "k" }) :: any

-- Use instead of prompt.Triggered:Connect(fn).
function Use.bind(prompt: ProximityPrompt, fn: (Player) -> ()): RBXScriptConnection
	handlers[prompt] = fn
	return prompt.Triggered:Connect(fn)
end

local ORDER = { E = 1, F = 2, G = 3, R = 4 }
local SKIP = { LockPrompt = true, PackPrompt = true }

function Use.onUse(player: Player, target: unknown, promptName: unknown)
	if typeof(target) ~= "Instance" or not (target :: Instance):IsA("Model") or not (target :: Instance):IsDescendantOf(workspace) then
		return
	end
	local model = target :: Model
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	-- Close enough: within reach of the nearest point of the thing.
	local cf, size = model:GetBoundingBox()
	local rel = cf:PointToObjectSpace(root.Position)
	local half = size / 2
	local closest = Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z))
	if (rel - closest).Magnitude > Config.InteractRange + 4 then
		return
	end
	local best: ProximityPrompt? = nil
	-- The exact prompt clicked (a base can have several gates).
	if typeof(promptName) == "Instance" and (promptName :: Instance):IsA("ProximityPrompt") then
		local p = promptName :: ProximityPrompt
		if p:IsDescendantOf(model) and p.Enabled and handlers[p] and not SKIP[p.Name] then
			handlers[p](player)
		end
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Enabled and handlers[d] and not SKIP[d.Name] then
			if type(promptName) == "string" and d.Name == promptName then
				best = d
				break
			end
			if not best or (ORDER[d.KeyboardKeyCode.Name] or 5) < (ORDER[best.KeyboardKeyCode.Name] or 5) then
				best = d
			end
		end
	end
	if best then
		handlers[best](player)
	end
end

return Use
