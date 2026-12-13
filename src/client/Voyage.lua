-- The cast and set are local to the menu. Never load or move the live character.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local Audio = require(script.Parent.Audio)
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local V, P, A, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local sin, cos, pi = math.sin, math.cos, math.pi
local sea = V(155,0,2110)
local beach = V(52,4.55,1926)
local Voyage = {}
local templates, pending = {}, {}
local closed = false

local function smooth(x)
	x = math.clamp(x,0,1)
	return x*x*(3-2*x)
end

local function frame(parent, name, size, pos, color, z)
	local f = Instance.new("Frame")
	f.Name, f.Size, f.Position = name, size, pos
	f.BackgroundColor3, f.BorderSizePixel, f.ZIndex = color,0,z
	f.Parent = parent
	return f
end

function Voyage.steel(logo)
	local button = Instance.new("TextButton")
	button.Name, button.Text, button.BackgroundTransparency = "Strike","",1
	button.Size, button.ZIndex = UDim2.fromScale(1,1),logo.ZIndex+2
	button.Parent = logo
	local size = logo.Size
	local shine = Instance.new("UIGradient")
	shine.Name,shine.Rotation = "PolishedSteel",19
	shine.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,Color3.new(1,1,1)),
		ColorSequenceKeypoint.new(0.32,Color3.new(1,1,1)),
		ColorSequenceKeypoint.new(0.43,rgb(105,132,169)),
		ColorSequenceKeypoint.new(0.485,rgb(213,239,255)),
		ColorSequenceKeypoint.new(0.51,rgb(255,255,255)),
		ColorSequenceKeypoint.new(0.55,rgb(151,179,217)),
		ColorSequenceKeypoint.new(0.59,rgb(236,249,255)),
		ColorSequenceKeypoint.new(0.67,Color3.new(1,1,1)),
		ColorSequenceKeypoint.new(1,Color3.new(1,1,1))})
	shine.Offset = Vector2.new(-1,0)
	shine.Parent = logo
	local function scale(k)
		return UDim2.new(size.X.Scale*k,size.X.Offset*k,size.Y.Scale*k,size.Y.Offset*k)
	end
	local hit = tween:Create(logo,TweenInfo.new(0.045,Enum.EasingStyle.Quad),{Size=scale(0.945)})
	local recoil = tween:Create(logo,TweenInfo.new(0.12,Enum.EasingStyle.Quad),{Size=scale(1.022)})
	local settle = tween:Create(logo,TweenInfo.new(0.19,Enum.EasingStyle.Sine),{Size=size})
	local polish = tween:Create(shine,TweenInfo.new(0.44,Enum.EasingStyle.Sine),{Offset=Vector2.new(1,0)})
	hit.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then recoil:Play() end
	end)
	recoil.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then settle:Play() end
	end)
	local sparks = {}
	for i=1,9 do
		local spark = frame(logo,"Steel",UDim2.fromOffset(1,1),UDim2.fromScale(0.5,0.5),
			if i%3==0 then rgb(255,201,107) else rgb(227,248,255),button.ZIndex+1)
		spark.AnchorPoint,spark.BackgroundTransparency = Vector2.new(0.5,0.5),1
		sparks[i] = spark
	end
	button.Activated:Connect(function(input)
		Audio.strikeLogo()
		hit:Cancel()
		recoil:Cancel()
		settle:Cancel()
		polish:Cancel()
		logo.Size = size
		shine.Offset = Vector2.new(-0.85,0)
		hit:Play()
		polish:Play()
		local x,y = 0.5,0.5
		if input and (input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch) then
			x = math.clamp((input.Position.X-button.AbsolutePosition.X)/math.max(1,button.AbsoluteSize.X),0,1)
			y = math.clamp((input.Position.Y-button.AbsolutePosition.Y)/math.max(1,button.AbsoluteSize.Y),0,1)
		end
		local radius = math.clamp(logo.AbsoluteSize.X*0.13,28,114)
		for i,spark in sparks do
			local a = i*2.4+math.random()*0.52
			local distance = radius*(0.5+math.random()*0.66)
			spark.Rotation,spark.BackgroundTransparency = math.deg(a),0
			spark.Position,spark.Size = UDim2.fromScale(x,y),UDim2.fromOffset(distance*0.26,2)
			tween:Create(spark,TweenInfo.new(0.19+math.random()*0.16,Enum.EasingStyle.Quart),{
				Position=UDim2.new(x,distance*cos(a),y,distance*sin(a)),BackgroundTransparency=1,Size=UDim2.fromOffset(1,1)}):Play()
		end
	end)
end

function Voyage.warm()
	Audio.prepareVoyage()
	for _,at in {sea,beach} do
		task.spawn(pcall,player.RequestStreamAroundAsync,player,at,5)
	end
end

function Voyage.prepare()
	for _,key in {"traveller","survivor"} do
		if pending[key] or templates[key] then continue end
		pending[key] = true
		task.spawn(function()
			local ok, rig = pcall(function()
				if key == "traveller" then
					return Players:CreateHumanoidModelFromUserIdAsync(player.UserId)
				end
				local d = player:WaitForChild("ShoreAppearance",8)
				assert(d,"Missing shore appearance")
				local m = Players:CreateHumanoidModelFromDescriptionAsync(d,Enum.HumanoidRigType.R15)
				local tint = d:GetAttribute("HideColor")
				local shirt = Instance.new("Shirt",m)
				shirt.ShirtTemplate = "rbxassetid://"..d:GetAttribute("ShirtImage")
				shirt.Color3 = tint:Lerp(Color3.new(1,1,1),0.05)
				local pants = Instance.new("Pants",m)
				pants.PantsTemplate = "rbxassetid://"..d:GetAttribute("PantsImage")
				pants.Color3 = tint:Lerp(Color3.new(),0.12)
				return m
			end)
			pending[key] = nil
			if not ok then warn("[Voyage]",key,rig) return end
			if closed then rig:Destroy() return end
			rig.Archivable = true
			templates[key] = rig
		end)
	end
end

local function actor(template,name)
	if not template then return nil end
	local model = template:Clone()
	model.Name = name
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.AutoRotate = false
	local joints,links = {},{}
	-- Solve the preview skeleton before drawing it, independent of physics ticks.
	hum.EvaluateStateMachine = false
	for _,d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide,d.CanQuery,d.CanTouch = false,false,false
		elseif d:IsA("AnimationConstraint") or d:IsA("Motor6D") then
			joints[d.Name:gsub(" ","")] = d
			local a,b,c0,c1
			if d:IsA("AnimationConstraint") then
				if not d.Attachment0 or not d.Attachment1 then continue end
				a,b = d.Attachment0.Parent,d.Attachment1.Parent
				c0,c1 = d.Attachment0.CFrame,d.Attachment1.CFrame
			else
				a,b,c0,c1 = d.Part0,d.Part1,d.C0,d.C1
			end
			if a and b and a.Parent==model and b.Parent==model then
				links[a] = links[a] or {}
				table.insert(links[a],{b,c0,c1:Inverse(),d})
			end
		elseif d:IsA("BaseScript") then d:Destroy() end
	end
	local chain = {}
	local function connect(p)
		p.Anchored = true
		for _,link in links[p] or {} do
			local child,c0,c1,motor = table.unpack(link)
			motor.Enabled = false
			table.insert(chain,{parent=p,part=child,c0=c0,c1=c1,joint=motor})
			connect(child)
		end
	end
	connect(model.HumanoidRootPart)
	local function pose(j,x,y,z)
		local motor = joints[j]
		if motor then motor.Transform = A(math.rad(x),math.rad(y),math.rad(z)) end
	end
	local root = model.HumanoidRootPart
	return {model=model,root=root,pose=pose,chain=chain,height=if hum.RigType==Enum.HumanoidRigType.R6 then 3 else hum.HipHeight+root.Size.Y/2}
end

local function part(m,sz,cf,color,material)
	local p = Instance.new("Part")
	p.Size,p.CFrame,p.Color,p.Material = sz,cf,color,material
	p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch = true,false,false,false
	p.Parent = m
	return p
end

local function setPiece(parent)
	local raft = Instance.new("Model")
	raft.Name = "Castaway"
	local wood = Enum.Material.Wood
	for i=-4,4 do
		part(raft,V(0.94,0.38,12.5-0.22*math.abs(i)),P(i*0.97,-0.19,0),rgb(138+i*4,89+i*3,52),wood)
	end
	for _,z in {-4.5,4.5} do
		part(raft,V(9.1,0.55,0.6),P(0,-0.53,z),rgb(79,46,27),wood)
		for _,x in {-3.75,3.75} do
			for i=-1,1 do part(raft,V(1.04,0.96,0.09),P(x,-0.43,z+i*0.14),rgb(208,173,105),Enum.Material.Fabric) end
		end
	end
	for _,x in {-4.15,4.15} do
		for _,z in {-5,0,5} do part(raft,V(0.22,1.4,0.22),P(x,0.56,z),rgb(90,51,31),wood) end
		part(raft,V(0.11,0.11,10),P(x,1,0),rgb(208,173,105),Enum.Material.Fabric)
	end
	raft.WorldPivot = CFrame.identity
	raft.Parent = parent
	local foam = Instance.new("Attachment",raft:GetChildren()[5])
	foam.Position = V(0,0,-5)
	local mist = Instance.new("ParticleEmitter",foam)
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(rgb(201,245,255))
	mist.Lifetime,mist.Speed = NumberRange.new(0.6,1.1),NumberRange.new(4,8)
	mist.Size,mist.Transparency = NumberSequence.new(1,4),NumberSequence.new(0.46,1)
	mist.SpreadAngle,mist.Rate = Vector2.new(60,60),16
	return raft,mist
end

-- Align the animated body's lowest point to the support plane in its local space.
-- Only body parts count, so long accessories cannot lift the character.
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = {workspace.Terrain}
ground.IgnoreWater = true

local function plant(rig,base,rotation,onSand)
	local frames = {[rig.root]=rotation}
	local low = math.huge
	for _,link in rig.chain do
		local part = link.part
		local cf = frames[link.parent]*link.c0*link.joint.Transform*link.c1
		frames[part] = cf
		local half = part.Size*0.5
		local extent = math.abs(cf.RightVector.Y)*half.X + math.abs(cf.UpVector.Y)*half.Y + math.abs(cf.LookVector.Y)*half.Z
		local bottom = cf.Y-extent
		if onSand and bottom < low+1.2 then
			local hit = workspace:Raycast(base*V(cf.X,8,cf.Z),V(0,-16,0),ground)
			if hit then bottom -= hit.Position.Y-base.Y end
		end
		low = math.min(low,bottom)
	end
	local origin = base*P(0,if low==math.huge then rig.height else -low-0.04,0)
	for part,cf in frames do part.CFrame = origin*cf end
end

-- Focus points on the built map. Stream the next view before fading through navy.
local views = {
	{V(0,28,1530),356,104,0.42,"Clover Island"},
	{V(874,7,1380),300,90,2.2,"Coral Atoll"},
	{V(-874,61,-1219),344,94,0.4,"Frost Isle"},
	{V(-1450,32,485),328,98,-0.8,"Pine Hills"},
}
local function stream(at)
	task.spawn(pcall, player.RequestStreamAroundAsync, player, at, 5)
end
-- A completed streaming request alone does not guarantee the forest is present.
local function populated(i)
	local nodes = workspace:FindFirstChild("Nodes")
	if not nodes then return false end
	local center = views[i][1]
	-- Coral's lagoon leaves ten of these samples underwater. Solid islands
	-- should have land across the entire frame, including the far ridge.
	local land = 0
	for x=-150,150,75 do
		for z=-150,150,75 do
			if workspace:Raycast(center+V(x,400,z),V(0,-400-center.Y,0),ground) then land += 1 end
		end
	end
	if land < (if i==2 then 15 else 24) then return false end
	local count = 0
	for _,node in nodes:GetChildren() do
		if node.Name ~= "Palm" and node.Name ~= "Tree" and node.Name ~= "Pine" then continue end
		local p = node:FindFirstChildWhichIsA("BasePart",true)
		if p and (p.Position-center).Magnitude < 340 then
			count += 1
			if count >= 10 then return true end
		end
	end
	return false
end

local function choose(preferred,last)
	local checked = {}
	for _,i in {preferred,4,2,3,1} do
		if i~=last and not checked[i] and populated(i) then return i end
		checked[i] = true
	end
	return 1
end

local function vista(camera,i,u,fast)
	local v = views[i]
	local sweep = if fast then 0.34 else 0.44
	local a = v[4]+(if fast then 0.82 else 0)+u*sweep*(if i%2==0 then -1 else 1)
	local radius = v[2]*(if fast then 0.91-0.23*u else 1.03-0.19*u)
	local target = v[1]
	local eye = target+V(sin(a)*radius,v[3]*(if fast then 1.08-0.33*u else 1.1-0.2*u),cos(a)*radius)
	camera.CFrame = CFrame.lookAt(eye,target)
	camera.Focus = P(target)
	camera.FieldOfView = if fast then 64-12*u else 54-4*u
end

function Voyage.new(gui)
	local camera = workspace.CurrentCamera
	local savedFov = camera.FieldOfView
	-- Keep unfinished distant cells behind sea mist while the world streams.
	-- Restore weather ownership before the gameplay camera takes over.
	local lighting = game:GetService("Lighting")
	local near,far,tint = lighting.FogStart,lighting.FogEnd,lighting.FogColor
	local atmosphere = lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then atmosphere.Parent = nil end
	lighting.FogStart,lighting.FogEnd,lighting.FogColor = 285,590,rgb(174,204,220)
	local weather = lighting.ChildAdded:Connect(function(child)
		if child:IsA("Atmosphere") then
			atmosphere = child
			child.Parent = nil
		end
	end)
	local layer = frame(gui,"Voyage",UDim2.fromScale(1,1),UDim2.fromScale(0,0),rgb(6,18,29),-1)
	layer.BackgroundTransparency = 1
	local shade = frame(layer,"Dissolve",UDim2.fromScale(1,1),UDim2.fromScale(0,0),rgb(6,18,29),1)
	shade.BackgroundTransparency = 1
	local bars = frame(layer,"Letterbox",UDim2.fromScale(1,1),UDim2.fromScale(0,0),rgb(0,0,0),2)
	bars.BackgroundTransparency = 1
	for _,y in {0,0.935} do frame(bars,"Matte",UDim2.fromScale(1,0.065),UDim2.fromScale(0,y),rgb(5,12,18),1) end
	local skip = Instance.new("TextButton")
	skip.Name,skip.Text,skip.Font,skip.TextSize = "SkipCutscene","Skip cutscene",Enum.Font.GothamBold,15
	skip.Size,skip.Position,skip.AnchorPoint = UDim2.fromOffset(148,38),UDim2.new(1,-20,0.91,0),Vector2.new(1,1)
	skip.BackgroundColor3,skip.BackgroundTransparency,skip.TextColor3 = rgb(58,44,28),0.18,rgb(255,242,205)
	skip.Parent = bars
	Instance.new("UICorner",skip).CornerRadius = UDim.new(0,10)
	bars.Visible = false
	local clock,index = os.clock(),0
	local playing,stop = false,false
	skip.Activated:Connect(function()
		if playing then stop = true end
	end)
	local stage,traveller,survivor,raft,mist,grade
	local shore,shot = beach,1
	local montage = {2,4,3}
	local shotTime = 1.55
	local function scene(t)
		Audio.score(t)
		if t > 3.6 and not survivor and templates.survivor then
			survivor = actor(templates.survivor,"Survivor")
			survivor.model.Parent = stage
			plant(survivor,P(beach),A(-1.48,0,0),true)
		end
		if t < 4.4 then
			local u = smooth(t/4.3)
			local recoil = smooth((t-3.1)/0.75)
			local boat = P(sea+V(0,0.62+sin(t*2)*0.14,0))*A(0.028*sin(t*1.8),0,0.048*sin(t*1.36))
			raft:PivotTo(boat)
			local focus = boat.Position+V(0,3.8,0)
			if traveller then
				local scan = 32*smooth((t-0.3)/0.9)-71*smooth((t-1.48)/1.12)+32*recoil
				local shield = smooth((t-0.45)/0.85)*(1-smooth((t-2.2)/0.78))
				traveller.pose("Neck",4+6*shield+16*recoil,scan,4*sin(t*2))
				traveller.pose("Waist",3*sin(t*2)+10*recoil,scan*0.42,-6*recoil)
				for _,s in {-1,1} do
					local side = if s==1 then "Right" else "Left"
					local lift = if s==1 then shield else 0
					traveller.pose(side.."Shoulder",8+68*lift+recoil*(37-16*s),-12*lift,s*(8+23*lift+33*recoil))
					traveller.pose(side.."Elbow",12+72*lift+28*recoil,0,0)
					traveller.pose(side.."Hip",18*recoil,0,s*4)
					traveller.pose(side.."Knee",-36*recoil,0,0)
				end
				plant(traveller,boat,CFrame.identity)
				focus = traveller.root.Position+V(0,1.25-0.82*u,0)
			end
			local a = -0.42+u*1.76
			local dist = 5.6+u*10
			local eye = sea+V(sin(a)*dist,4.9+u*3.6,-cos(a)*dist)
			camera.CFrame,camera.Focus = CFrame.lookAt(eye,focus),P(focus)
			camera.FieldOfView = 40+12*u
			grade.Brightness,grade.Saturation = -0.14*recoil,-0.38*recoil
			shade.BackgroundColor3 = Color3.new()
			shade.BackgroundTransparency = smooth(t/0.28)*(1-smooth((t-3.78)/0.24))
		elseif t < 9.4 then
			if raft.Parent then
				raft.Parent = nil
				if traveller then traveller.model.Parent = nil end
				survivor = survivor or actor(templates.survivor or templates.traveller,"Survivor")
				if survivor then survivor.model.Parent = stage end
				local hit = workspace:Raycast(beach+V(0,18,0),V(0,-36,0),ground)
				shore = if hit then hit.Position else beach
				-- Surf enters from silence with the shore reveal.
			end
			local v = t-4.4
			local prop = smooth((v-0.25)/1.1)
			local rise = smooth((v-1.32)/1.55)
			local kneel = prop*(1-rise)
			local reveal = smooth((v-2.65)/2.35)
			local base = P(shore)*A(0,pi/2,0)
			if survivor then
				survivor.pose("Neck",24*(1-rise)+7*sin(v*2),31*sin(v*1.65)*prop,-9*kneel)
				survivor.pose("Waist",-16*kneel,12*sin(v*1.5)*prop,5*kneel)
				for _,s in {-1,1} do
					local side = if s==1 then "Right" else "Left"
					local push = smooth((v-0.9-0.2*s)/1.5)
					survivor.pose(side.."Shoulder",72*(1-push)+9*push,0,s*(9+22*(1-rise)))
					survivor.pose(side.."Elbow",12+56*(1-prop)+24*kneel,0,0)
					survivor.pose(side.."Hip",(if s==1 then 94 else 32)*kneel,0,s*6*kneel)
					survivor.pose(side.."Knee",-(if s==1 then 91 else 113)*kneel,0,0)
					survivor.pose(side.."Ankle",17*kneel,0,0)
				end
				plant(survivor,base,A(-1.48*(1-prop)-0.37*kneel,0,0),true)
			end
			local a = -0.91-2.23*smooth(v/4)
			local eye = base*V(sin(a)*(8+10*reveal),2.3+prop+2*rise+17*reveal,-cos(a)*(8+16*reveal))
			local focus = base*V(0,1+prop+1.75*rise+9*reveal,-98*reveal)
			camera.CFrame,camera.Focus = CFrame.lookAt(eye,focus),P(focus)
			camera.FieldOfView = 44+17*reveal
			grade.Brightness,grade.Saturation = 0,0.08
			shade.BackgroundTransparency = smooth(v/0.57)*(1-smooth((v-4.86)/0.14))
		else
			local beat = (t-9.4)/shotTime
			local i = math.min(#montage,1+math.floor(beat))
			local u = math.clamp(beat-i+1,0,1)
			if index~=i then
				index=i
				shot=choose(montage[i],shot)
			end
			vista(camera,shot,u,true)
			shade.BackgroundTransparency = smooth(math.min(u,1-u)*14)
		end
	end
	local ready = false
	run:BindToRenderStep("TitleCamera",Enum.RenderPriority.Camera.Value+1,function()
		camera.CameraType = Enum.CameraType.Scriptable
		if playing then
			if ready and not stop then
				local ok,err = pcall(scene,os.clock()-clock)
				if not ok then warn("[Voyage]",err) stop=true end
			end
			return
		end
		local t = os.clock()-clock
		local i = math.floor(t/7.5)%#views+1
		local u = (t%7.5)/7.5
		if i~=index then
			index=i
			shot = if i==1 then 1 else choose(i,shot)
			stream(views[i][1])
			stream(views[i%#views+1][1])
		end
		vista(camera,shot,u)
		shade.BackgroundTransparency = smooth(math.min(u,1-u)*14)
	end)
	local function play()
		if playing then return end
		playing,stop,ready = true,false,false
		layer.ZIndex,bars.Visible = 20,true
		shade.BackgroundColor3,shade.BackgroundTransparency = rgb(6,18,29),0
		Voyage.prepare()
		stream(sea)
		stream(beach)
		local ok,err = pcall(function()
			local deadline = os.clock()+2
			while pending.traveller and os.clock()<deadline and not stop do task.wait() end
			if stop then return end
			stage = Instance.new("Folder",workspace)
			stage.Name = "VoyageSet"
			grade = Instance.new("ColorCorrectionEffect",camera)
			traveller = actor(templates.traveller or templates.survivor,"Traveller")
			survivor = actor(templates.survivor,"Survivor")
			if survivor then
				survivor.model.Parent = stage
				plant(survivor,P(beach),A(-1.48,0,0),true)
			end
			if traveller then
				traveller.model.Parent = stage
				plant(traveller,P(sea),CFrame.identity)
			end
			raft,mist = setPiece(stage)
			Audio.voyage(true)
			clock,index,ready = os.clock(),0,true
			local nextView = 1
			while not stop and os.clock()-clock<9.4+#montage*shotTime do
				if nextView<=#montage and os.clock()-clock>0.55+nextView*1.35 then
					stream(views[montage[nextView]][1])
					nextView += 1
				end
				task.wait()
			end
		end)
		if not ok then warn("[Voyage]",err) end
		if ready then Audio.voyage(false) end
		ready = false
		if traveller then traveller.model:Destroy() end
		if survivor then survivor.model:Destroy() end
		if raft then raft:Destroy() end
		if stage then stage:Destroy() end
		if grade then grade:Destroy() end
		layer.ZIndex,bars.Visible = -1,false
		shade.BackgroundColor3,shade.BackgroundTransparency = rgb(6,18,29),0
		clock,index,playing = os.clock(),0,false
	end
	return play,function()
		closed = true
		Audio.releaseVoyage()
		run:UnbindFromRenderStep("TitleCamera")
		weather:Disconnect()
		lighting.FogStart,lighting.FogEnd,lighting.FogColor = near,far,tint
		if atmosphere and not lighting:FindFirstChildOfClass("Atmosphere") then atmosphere.Parent = lighting end
		camera.FieldOfView = savedFov
		for _,rig in templates do rig:Destroy() end
		layer:Destroy()
	end
end

return Voyage
