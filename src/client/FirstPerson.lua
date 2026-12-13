-- Camera-only R15 copies. Keep the replicated rig and aim completely untouched.
local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local Settings = require(script.Parent.Settings)
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Items = require(shared.Items)
local ItemModels = require(shared.ItemModels)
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

-- Fade a narrow ribbon from the outermost visible piece toward the grip.
local function wake(palm, tip, tint)
	local outer, inner = Instance.new("Attachment"), Instance.new("Attachment")
	outer.Position = tip
	inner.Position = tip * 0.78
	outer.Parent, inner.Parent = palm, palm
	local trail = Instance.new("Trail")
	trail.Enabled = false
	trail.Attachment0, trail.Attachment1 = outer, inner
	trail.Color = ColorSequence.new(tint, Color3.fromRGB(224, 255, 248))
	trail.LightEmission = 0.65
	trail.Transparency = NumberSequence.new(0.46, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime = 0.085
	trail.FaceCamera = true
	trail.Parent = palm
	return trail
end

local function arm(hand, lower, item, food)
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
	local tip = Vector3.zero
	local tint = Color3.fromRGB(84, 220, 208)
	sleeve.CFrame = pos(0, (palm.Size.Y + sleeve.Size.Y) / 2 - 0.04, 0)
	if food then
		local snack = ItemModels.build(food)
		local size = snack:GetExtentsSize()
		snack:ScaleTo(1.05/math.max(size.X,size.Y,size.Z,0.01))
		snack:PivotTo(pos(0,-0.52,-0.16)*rot(-0.85,0,0))
		for _, p in snack:GetDescendants() do
			if p:IsA("BasePart") then copy(p, model) end
		end
		snack:Destroy()
	elseif item then
		for _, source in item:GetDescendants() do
			if source:IsA("BasePart") then
				local part = copy(source, model)
				if part then
					part.CFrame = hand.CFrame:ToObjectSpace(source.CFrame)
					if part.Transparency < 0.9 and part.Position.Magnitude > tip.Magnitude then
						tip = part.Position
					end
				end
			end
		end
	end
	model.WorldPivot = CFrame.identity
	model:ScaleTo(0.53)
	local relic = item and item:FindFirstChild("RelicTrail", true)
	if relic and relic:IsA("Trail") then tint = relic.Color.Keypoints[1].Value end
	return model, if tip.Magnitude > 0.3 then wake(palm, tip * 0.53, tint) else nil, tip * 0.53
end

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t*t*(3 - 2*t)
end

local function gesture(name, t)
	local lift = math.sin(math.pi * math.clamp(t, 0, 1))^2
	local left, right = CFrame.identity, CFrame.identity
	if name == "swing" or name == "slash" or name == "slashBack" then
		local chop = name == "swing"
		local back = name == "slashBack"
		local cut = ease((t-0.205)/0.19)
		local wind = ease(t/0.22)*(1-cut)
		local hit = cut*(1-ease((t-0.46)/0.52))
		local follow = ease((t-0.43)/0.16)*(1-ease((t-0.59)/0.41))
		local side = if back then -1 else 1
		local x = (if back then -1.18 else 0.19)*wind - 0.48*hit
			+ (if chop then -0.1 else -side*0.62)*follow
		right = pos(x, 0.42*wind + 0.23*hit - 0.27*follow, 0.14*wind - 0.69*hit)
			* rot(0.73*wind - 0.98*hit - 0.45*follow, side*(0.53*follow - 0.32*wind), side*(0.62*wind - 0.39*hit))
		left = pos(0.15*wind - 0.14*hit, 0.1*wind - 0.15*hit, -0.19*wind + 0.12*hit)*rot(0.1*wind,0,0.2*hit)
	elseif name == "shoot" then
		right = pos(-0.37*lift, 0.21*lift, -0.33*lift)
		left = pos(0.55*lift, 0.24*lift, 0.15*lift)
	elseif name == "pickup" or name == "place" then
		local reach = ease(t/0.44)*(1-ease((t-0.52)/0.48))
		local press = math.sin(math.pi*ease((t-0.3)/0.43))
		left = pos(0.38*reach,-0.15*press,-0.57*reach)*rot(-0.48*reach,0,0.44*reach)
		right = pos(-0.26*lift,-0.17*press,-0.38*lift)*rot(-0.32*press,0,-0.26*lift)
	elseif name == "eat" then
		left = pos(0.22*lift,0.09*lift,-0.12*lift)*rot(0,0,0.36*lift)
		right = pos(-0.44*lift, 0.31*lift, 0.42*lift) * rot(0.72*lift, -0.18*lift, -0.35*lift)
	elseif name == "draw" or name == "stow" then
		local dip = if name == "draw" then 1 - ease(t) else lift
		right = pos(0.09*dip, -0.48*dip, 0.12*dip) * rot(-0.52*dip, 0, -0.18*dip)
	elseif name ~= "" then
		left = pos(0.32*lift, 0.12*lift, -0.36*lift)
	end
	return left, right
end

return function(action)
	local left, right, owner, held, previous, added, removed, shownFood
	local phase, speed, bounce = 0, 0, 0
	local trail, fallSpeed, tip = nil, 0, Vector3.zero
	local stroke = 0
	local compression, momentum, lean, strideWeight = 0, 0, 0, 1
	local sway = Vector3.zero
	local lPose, rPose = CFrame.identity, CFrame.identity
	local dirty = false
	local function refresh()
		dirty = true
	end
	local function clear()
		trail = nil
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
		local name, t, contact, useId = action(char)
		local food = if useId and Items[useId] and Items[useId].kind == "food" then useId else nil
		if dirty or shownFood ~= food or owner ~= char or held ~= item or left.Parent ~= cam then
			local entering = owner ~= char or left.Parent ~= cam
			local lastView = previous
			clear()
			local lh, rh = char:FindFirstChild("LeftHand"), char:FindFirstChild("RightHand")
			local la, ra = char:FindFirstChild("LeftLowerArm"), char:FindFirstChild("RightLowerArm")
			if not (lh and rh and la and ra) then return end
			left = arm(lh, la)
			shownFood = food
			right, trail, tip = arm(rh, ra, item, food)
			if not left or not right then clear() return end
			left.Parent, right.Parent = cam, cam
			owner, held, dirty = char, item, false
			if item then
				added = item.DescendantAdded:Connect(refresh)
				removed = item.DescendantRemoving:Connect(refresh)
			end
			if entering then
				lPose, rPose = pos(0,-0.28,0), pos(0,-0.28,0)
				sway, bounce, speed, lean = Vector3.zero, 0, 0, 0
				compression, momentum, fallSpeed = 0, 0, 0
			else
				previous = lastView
			end
		end

		local cf = cam.CFrame
		local delta = (previous or cf):ToObjectSpace(cf).LookVector
		previous = cf
		local alpha = 1 - math.exp(-13*dt)
		local rate = delta * (-0.026/math.max(dt, 0.001))
		sway = sway:Lerp(Vector3.new(math.clamp(rate.X,-0.1,0.1), math.clamp(rate.Y,-0.08,0.08), 0), alpha)
		local velocity = root.AssemblyLinearVelocity
		local lateral = cf:VectorToObjectSpace(velocity).X
		lean += (math.clamp(lateral/16, -1, 1) - lean)*alpha
		if hum.FloorMaterial == Enum.Material.Air then
			fallSpeed = math.max(0, -velocity.Y)
		else
			momentum += math.clamp((fallSpeed - 10)/45, 0, 1)*5
			fallSpeed = 0
		end
		-- Exact damped spring step keeps landing recovery stable across frame rates.
		local decay = math.exp(-12*dt)
		local c, s = math.cos(16*dt), math.sin(16*dt)
		local v = (momentum + 12*compression)/16
		local nextCompression = decay*(compression*c + v*s)
		momentum = 16*decay*(v*c - compression*s) - 12*nextCompression
		compression = nextCompression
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
		base *= pos(-0.06*lean, -compression, 0) * rot(-compression*0.85, 0, 0.06*lean + sway.X*0.7)
		local l, r = gesture(name, t)
		local state = hum:GetState()
		local swim = state == Enum.HumanoidStateType.Swimming
		local climb = state == Enum.HumanoidStateType.Climbing
		if name == "" and (swim or climb) then
			local motion = math.clamp(velocity.Magnitude/10,0,1)
			stroke += dt*(if swim then 1.6 + motion*3.4 else velocity.Y*0.68)
			local function reach(side)
				local s, c = side*math.sin(stroke), side*math.cos(stroke)
				if climb then
					return pos(-side*0.14,0.39+0.42*s,-0.2-0.16*c)*rot(-0.58+0.21*c,0,-side*0.26)
				end
				local power = 0.32+0.68*motion
				return pos(-side*(0.14+0.26*c),0.18+0.17*s*power,-0.18-0.49*c*power)
					*rot(-0.38+0.34*s,side*0.26*c,side*0.57*s*power)
			end
			l,r = reach(-1),reach(1)
		end
		strideWeight += ((if name == "" then 1 else 0.38) - strideWeight)*alpha
		if trail then
			local cutting = name == "swing" or name == "slash" or name == "slashBack"
			trail.Enabled = cutting and t > 0.24 and t < 0.56 and not Settings.get("lowDetail")
		end
		local blend = 1 - math.exp(-34*dt)
		lPose, rPose = lPose:Lerp(l,blend), rPose:Lerp(r,blend)
		for side = -1, 1, 2 do
			local model = if side == 1 then right else left
			local pose = if side == 1 then rPose else lPose
			local step = stride*side*strideWeight
			local frame = base * pos(side*0.66*scale*width, -0.53*scale + step*0.046, -1.38 + step*0.1)
				* pose * rot(1.94 + step*0.09 + breath*0.8, side*0.36, step*0.055)
			-- Aim the visible tip along the server contact ray during the strike.
			if side == 1 and contact and tip.Magnitude > 0.12 and t > 0.21 and t < 0.62 then
				local ray = cf:PointToObjectSpace(contact)
				if ray.Z < -0.1 then
					local point = cf:PointToWorldSpace(ray*math.min(1,(2.03+tip.Magnitude)/-ray.Z))
					local offset = frame:PointToObjectSpace(point)
					if offset.Magnitude > 0.05 then
						local weight = ease((t-0.21)/0.17)*(1-ease((t-0.45)/0.17))
						local axis = tip.Unit:Cross(offset.Unit)
						local turn = if axis.Magnitude > 0.0001 then CFrame.fromAxisAngle(axis.Unit, tip:Angle(offset)) else CFrame.identity
						frame *= CFrame.identity:Lerp(turn,weight)
					end
				end
			end
			model:PivotTo(frame)
		end
	end)
end
