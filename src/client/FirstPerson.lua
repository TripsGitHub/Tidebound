-- Camera-only R15 copies. Keep the replicated rig and aim completely untouched.
local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local Settings = require(script.Parent.Settings)
local pos, rot = CFrame.new, CFrame.Angles

local function copy(source, model)
	local part = source:Clone()
	if not part then return end
	for _, child in part:GetChildren() do
		if not (child:IsA("DataModelMesh") or child:IsA("SurfaceAppearance")
			or child:IsA("Decal")) then
			child:Destroy()
		end
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.LocalTransparencyModifier = 0
	part.Parent = model
	return part
end

local function arm(hand, lower, item)
	local model = Instance.new("Model")
	model.Name = hand.Name .. "View"
	local palm = copy(hand, model)
	local sleeve = copy(lower, model)
	if not palm or not sleeve then
		model:Destroy()
		return nil
	end
	-- Assemble in hand space before scaling so the existing grip stays intact.
	palm.CFrame = CFrame.identity
	sleeve.CFrame = pos(0, (palm.Size.Y + sleeve.Size.Y) / 2 - 0.04, 0)
	if item then
		for _, source in item:GetDescendants() do
			if source:IsA("BasePart") then
				local part = copy(source, model)
				if part then part.CFrame = hand.CFrame:ToObjectSpace(source.CFrame) end
			end
		end
	end
	model.WorldPivot = CFrame.identity
	model:ScaleTo(0.53)
	return model
end

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t*t*(3 - 2*t)
end

local function gesture(name, t)
	local lift = math.sin(math.pi * math.clamp(t, 0, 1))^2
	local left, right = CFrame.identity, CFrame.identity
	if name == "swing" or name == "slash" or name == "slashBack" then
		local cut = ease((t - 0.24) / 0.22)
		local wind = ease(t / 0.24) * (1 - cut)
		local hit = cut * (1 - ease((t - 0.52) / 0.48))
		local side = if name == "slashBack" then -1 else 1
		local chop = name == "swing"
		local x = if chop then -0.34*hit else side*(0.16*wind - 0.83*hit) - 0.32*(wind + hit)
		right = pos(x, 0.26*wind - 0.09*hit, 0.16*wind - 0.42*hit)
			* rot(0.48*wind - (if chop then 1.1 else 0.58)*hit, side*0.48*hit, side*0.38*hit)
		left = pos(-0.08*lift, -0.11*lift, 0)
	elseif name == "shoot" then
		right = pos(-0.37*lift, 0.21*lift, -0.33*lift)
		left = pos(0.55*lift, 0.24*lift, 0.15*lift)
	elseif name == "eat" then
		right = pos(-0.44*lift, 0.31*lift, 0.42*lift) * rot(0.6*lift, 0, 0)
	elseif name == "draw" or name == "stow" then
		right = pos(0, -0.58*lift, 0) * rot(-0.55*lift, 0, 0)
	elseif name ~= "" then
		left = pos(0.32*lift, 0.12*lift, -0.36*lift)
	end
	return left, right
end

return function(action)
	local left, right, owner, held, previous, added, removed
	local phase, speed, bounce = 0, 0, 0
	local sway = Vector3.zero
	local lPose, rPose = CFrame.identity, CFrame.identity
	local dirty = false
	local function refresh()
		dirty = true
	end
	local function clear()
		if added then added:Disconnect() removed:Disconnect() added = nil end
		if left then left:Destroy() end
		if right then right:Destroy() end
		left, right, owner, held, previous = nil, nil, nil, nil, nil
	end

	RunService:BindToRenderStep("TideboundHands", Enum.RenderPriority.Camera.Value + 5, function(dt)
		local cam, char = workspace.CurrentCamera, player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = hum and hum.RootPart
		if not cam or not root or hum.Health <= 0 or cam.CameraSubject ~= hum
			or cam.CameraType == Enum.CameraType.Scriptable or not Settings.get("hands")
			or (cam.Focus.Position - cam.CFrame.Position).Magnitude >= 1 then
			if owner then clear() end
			return
		end
		local item = char:FindFirstChild("HeldItem")
		if dirty or owner ~= char or held ~= item or left.Parent ~= cam then
			clear()
			local lh, rh = char:FindFirstChild("LeftHand"), char:FindFirstChild("RightHand")
			local la, ra = char:FindFirstChild("LeftLowerArm"), char:FindFirstChild("RightLowerArm")
			if not (lh and rh and la and ra) then return end
			left, right = arm(lh, la), arm(rh, ra, item)
			if not left or not right then clear() return end
			left.Parent, right.Parent = cam, cam
			owner, held, dirty = char, item, false
			if item then
				added = item.DescendantAdded:Connect(refresh)
				removed = item.DescendantRemoving:Connect(refresh)
			end
			lPose, rPose = pos(0,-0.28,0), pos(0,-0.28,0)
			sway, bounce = Vector3.zero, 0
		end

		local cf = cam.CFrame
		local delta = (previous or cf):ToObjectSpace(cf).LookVector
		previous = cf
		local alpha = 1 - math.exp(-13*dt)
		sway = sway:Lerp(delta * (-0.04/math.max(dt, 0.001)), alpha)
		local velocity = root.AssemblyLinearVelocity
		local pace = if hum.FloorMaterial == Enum.Material.Air then 0
			else math.min(Vector3.new(velocity.X,0,velocity.Z).Magnitude/16, 1.5)
		speed += (pace - speed)*alpha
		bounce += (math.clamp(-velocity.Y*0.004,-0.11,0.11) - bounce)*alpha
		phase += dt*(5 + 4*speed)
		local stride = math.sin(phase)*speed
		local breath = 0.016*math.sin(os.clock()*2.2)
		local y = breath + bounce + 0.026*speed*math.cos(phase*2)
		local scale = math.tan(math.rad(cam.FieldOfView/2))/math.tan(math.rad(31))
		local width = math.min(1, cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1))
		local base = cf * pos(math.clamp(sway.X,-0.1,0.1), y + math.clamp(sway.Y,-0.08,0.08), 0)
		local l, r = gesture(action(char))
		local blend = 1 - math.exp(-34*dt)
		lPose, rPose = lPose:Lerp(l,blend), rPose:Lerp(r,blend)
		for side = -1, 1, 2 do
			local model = if side == 1 then right else left
			local pose = if side == 1 then rPose else lPose
			local step = stride*side
			model:PivotTo(base * pos(side*0.66*scale*width, -0.53*scale + step*0.046, -1.38 + step*0.1)
				* pose * rot(1.94 + step*0.09, side*0.36, 0))
		end
	end)
end
