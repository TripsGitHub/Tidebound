-- Animals, drawn smoothly. The server moves each ordinary animal about 15 times a
-- second (server Animals.lua) and that alone looks like snapping from spot to spot,
-- with legs frozen. So every client draws them itself, every frame:
--   * the body glides after where the server says it is (and turns smoothly),
--   * legs step in time with the ground actually covered (no skating), front and
--     back pairs opposite, sideways crab legs lift and drop,
--   * the body bobs with each step and breathes when standing,
--   * the head nods while walking and looks about when idle,
--   * tails sway, and a bite pulls the head back and snaps it forward.
-- Each part's resting place on the body comes from attributes the server set (Rest,
-- Limb, Joint, Side, Front, Sideways). The invisible PivotRoot is never touched here:
-- it is where the server has the animal, and the client reads it as the target.
-- Bosses keep their own server-driven moves.
local RunService = game:GetService("RunService")

local AnimalAnim = {}

type Limb = { part: BasePart, rest: CFrame, kind: string?, joint: Vector3?, side: number, front: boolean, sideways: boolean, merged: boolean }
type Animal = { model: Model, root: BasePart, parts: { Limb }, cf: CFrame?, phase: number, move: number, bite: number, seed: number, stride: number, hop: boolean }

local animals: { [Model]: Animal } = {}
local RANGE = 260 -- studs from the camera: beyond this they're left as the server put them

local function track(model: Model)
	if animals[model] or not model:GetAttribute("ClientAnim") then
		return
	end
	local root = model.PrimaryPart or model:FindFirstChild("PivotRoot") :: BasePart?
	if not root then
		return
	end
	local parts = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= root then
			local rest = p:GetAttribute("Rest")
			if typeof(rest) == "CFrame" then
				table.insert(parts, {
					part = p, rest = rest, kind = p:GetAttribute("Limb"), joint = p:GetAttribute("Joint"),
					side = p:GetAttribute("Side") or 1, front = p:GetAttribute("Front") == true, sideways = p:GetAttribute("Sideways") == true, merged = p:GetAttribute("Merged") == true,
				})
			end
		end
	end
	animals[model] = { model = model, root = root, parts = parts, cf = nil, phase = math.random() * 6, move = 0, bite = 0, seed = math.random() * 10, stride = model:GetAttribute("Stride") or 1.5, hop = string.find(model.Name, "Slime") ~= nil }
end

local function untrack(model: Model)
	animals[model] = nil
end

local list: { BasePart } = {}
local cfs: { CFrame } = {}

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	table.clear(list)
	table.clear(cfs)
	for model, a in animals do
		if not model.Parent then
			animals[model] = nil
			continue
		end
		local target = a.root.CFrame
		if (target.Position - eye).Magnitude > RANGE then
			a.cf = nil
			continue
		end
		-- Glide after the server's position; jump if it's far off (spawned, teleported).
		local prev = a.cf
		if not prev or (prev.Position - target.Position).Magnitude > 20 then
			a.cf = target
			prev = target
		else
			a.cf = prev:Lerp(target, 1 - math.exp(-dt * 11))
		end
		local cf = a.cf :: CFrame
		local flat = (cf.Position - prev.Position) * Vector3.new(1, 0, 1)
		local speed = flat.Magnitude / math.max(dt, 1e-3)
		a.move += ((if speed > 0.5 then 1 else 0) - a.move) * math.min(1, dt * 8)
		a.phase += flat.Magnitude * 2.6 / a.stride
		local biting = model:GetAttribute("Biting") == true
		a.bite += ((if biting then 1 else 0) - a.bite) * math.min(1, dt * (if biting then 6 else 14))
		local m, t, b = a.move, a.phase, a.bite
		-- The whole body: a hop with each step, a slow breath standing still, and a
		-- lean back on the wind-up of a bite.
		local idle = now * 1.6 + a.seed
		local bodyLift = math.abs(math.sin(t)) * 0.16 * m + math.sin(idle) * 0.03 * (1 - m)
		local body = CFrame.new(0, bodyLift, b * 0.25) * CFrame.Angles(math.sin(t * 2) * 0.03 * m - b * 0.12, 0, math.sin(t) * 0.04 * m)
		if a.hop then
			-- Slimes have no legs: they hop along, leaning into it, and wobble standing.
			local hopT = (t * 0.5) % math.pi
			body = CFrame.new(0, math.sin(hopT) * 0.9 * m + math.sin(idle * 1.4) * 0.08, b * 0.4) * CFrame.Angles(-0.12 * m * math.cos(hopT) - b * 0.15, 0, math.sin(idle * 0.9) * 0.04)
		end
		for _, l in a.parts do
			local pose = l.rest
			local kind = l.kind
			if kind == "leg" and l.merged then
				-- Every leg in one piece: a quick scuttle, tucked up a little on each step.
				local p = l.rest.Position
				pose = CFrame.new(p) * CFrame.new(0, math.abs(math.sin(t * 2)) * 0.12 * m, 0) * CFrame.Angles(math.sin(t * 2) * 0.08 * m, math.sin(t * 2 + 1) * 0.1 * m, 0) * CFrame.new(-p) * l.rest
			elseif kind == "leg" or kind == "arm" then
				local swing = math.sin(t + (if l.front == (l.side > 0) then 0 else math.pi)) * 0.55 * m
				if kind == "arm" then
					swing = swing * 0.4 - b * 0.6
				end
				local j = l.joint
				if j then
					local turn = if l.sideways and kind == "leg" then CFrame.Angles(0, 0, swing * 0.8 * l.side) else CFrame.Angles(swing, 0, 0)
					pose = CFrame.new(j) * turn * CFrame.new(-j) * l.rest
				end
				-- Legs stay planted (no body hop) so feet don't leave the ground.
				if kind == "arm" then
					pose = body * pose
				end
			elseif kind == "head" then
				local nod = math.sin(t * 2) * 0.1 * m
				local look = math.sin(now * 0.45 + a.seed) * 0.3 * (1 - m) * (1 - b)
				local p = l.rest.Position
				pose = body * CFrame.new(p) * CFrame.new(0, nod + b * 0.15, -b * 0.55) * CFrame.Angles(-b * 0.25, look, 0) * CFrame.new(-p) * l.rest
			elseif kind == "tail" then
				local j = l.joint or l.rest.Position
				local wag = math.sin(now * (2.5 + m * 3) + a.seed) * (0.25 + m * 0.2)
				pose = body * CFrame.new(j) * CFrame.Angles(0, wag, 0) * CFrame.new(-j) * l.rest
			else
				pose = body * l.rest
			end
			table.insert(list, l.part)
			table.insert(cfs, cf * pose)
		end
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function AnimalAnim.start()
	task.spawn(function()
		local folder = workspace:WaitForChild("Animals", 600)
		if not folder then
			return
		end
		for _, m in folder:GetChildren() do
			if m:IsA("Model") then
				task.spawn(track, m)
			end
		end
		folder.ChildAdded:Connect(function(m)
			if m:IsA("Model") then
				-- Let the whole model (and its attributes) arrive first.
				task.wait()
				track(m)
			end
		end)
		folder.ChildRemoved:Connect(function(m)
			if m:IsA("Model") then
				untrack(m)
			end
		end)
	end)
	RunService.PreRender:Connect(step)
end

return AnimalAnim
