--!strict
-- Keeps the frame rate up on phones: the map has thousands of lights (torches, cave
-- crystals, lanterns) and fires, and drawing all of them every frame cost a lot even
-- when they were half the map away. Only the ones near the camera stay on; the rest
-- switch off on this device until you come close. Checked a couple of times a second,
-- a slice of the list at a time, so the check itself costs next to nothing.
local RunService = game:GetService("RunService")

local Culling = {}

local LIGHT_RANGE = 150 -- lights further than this from the camera are off
local FX_RANGE = 110 -- fires, smoke and sparkles

type Entry = { obj: Instance, part: BasePart?, attach: Attachment?, on: boolean, want: boolean, near: boolean, range: number }
local list: { Entry } = {}
local known: { [Instance]: boolean } = {}

local function holder(obj: Instance): (BasePart?, Attachment?)
	local p = obj.Parent
	if p and p:IsA("BasePart") then
		return p, nil
	elseif p and p:IsA("Attachment") then
		return nil, p
	end
	return nil, nil
end

local function add(obj: Instance)
	if known[obj] then
		return
	end
	local range
	if obj:IsA("Light") then
		range = LIGHT_RANGE
	elseif obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("ParticleEmitter") or obj:IsA("Sparkles") then
		range = FX_RANGE
	else
		return
	end
	-- Things the player carries or wears, and effects made on this device, stay as they are.
	if obj:FindFirstAncestorWhichIsA("Tool") or obj:FindFirstAncestorOfClass("Camera") then
		return
	end
	local part, attach = holder(obj)
	if not part and not attach then
		return
	end
	known[obj] = true
	local o = obj :: any
	local e: Entry = { obj = obj, part = part, attach = attach, on = o.Enabled, want = o.Enabled, near = true, range = range }
	table.insert(list, e)
	-- The game turns some of these on and off (a campfire being lit, a furnace
	-- working): remember what it wants, and only ever hold back the far ones.
	obj:GetPropertyChangedSignal("Enabled"):Connect(function()
		if o.Enabled ~= e.on then
			e.want = o.Enabled
			e.on = o.Enabled
			if e.want and not e.near then
				e.on = false
				o.Enabled = false
			end
		end
	end)
end

local function setNear(e: Entry, near: boolean)
	e.near = near
	local on = e.want and near
	if e.on == on then
		return
	end
	e.on = on
	local o = e.obj :: any
	pcall(function()
		o.Enabled = on
	end)
end

function Culling.start()
	for _, d in workspace:GetDescendants() do
		add(d)
	end
	workspace.DescendantAdded:Connect(function(d)
		task.defer(add, d)
	end)
	local i = 1
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam or #list == 0 then
			return
		end
		local eye = cam.CFrame.Position
		-- About a fifth of the list a frame: the whole map every few frames.
		local n = math.max(200, math.ceil(#list / 5))
		for _ = 1, n do
			if i > #list then
				i = 1
			end
			local e = list[i]
			if not e.obj.Parent then
				known[e.obj] = nil
				list[i] = list[#list]
				list[#list] = nil
			else
				local pos = if e.part then e.part.Position elseif e.attach then e.attach.WorldPosition else nil
				if pos then
					setNear(e, (pos - eye).Magnitude < e.range)
				end
				i += 1
			end
			if #list == 0 then
				break
			end
		end
	end)
end

return Culling
