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
	return {model=model,root=root,pose=pose,chain=chain,frames={},height=if hum.RigType==Enum.HumanoidRigType.R6 then 3 else hum.HipHeight+root.Size.Y/2}
end

local function part(m,sz,cf,color,material)
	local p = Instance.new("Part")
	p.Size,p.CFrame,p.Color,p.Material = sz,cf,color,material
	p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch = true,false,false,false
	p.Parent = m
	return p
end

local compact = false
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
	mist.Rate = if compact then 5 else 11
	-- Forked channel anchored to the bow. Build it once, before the score starts.
	local arc = {}
	local function branch(points,width)
		local last
		for i,point in points do
			local a = Instance.new("Attachment",foam.Parent)
			a.Position = foam.Position+point
			if last then
				local beam = Instance.new("Beam")
				beam.Attachment0,beam.Attachment1 = last,a
				beam.Width0,beam.Width1 = width,width*0.8
				beam.Color = ColorSequence.new(rgb(255,255,255),rgb(146,217,255))
				beam.LightEmission,beam.FaceCamera,beam.Enabled = 1,true,false
				beam.Segments = 1
				beam.Parent = a
				table.insert(arc,beam)
			end
			last=a
		end
	end
	branch({V(0,0,0),V(0.3,1.7,-0.6),V(-0.6,3,-1),V(-0.2,3.3,-0.2),
		V(-1.5,5.5,-1.4),V(-1.1,6.2,-0.6),V(-2,9,-2),V(-5,15,-1),V(-8,36,-8)},0.18)
	branch({V(-1.5,5.5,-1.4),V(-1.1,4.3,-3.1),V(-1.2,3.6,-2.8),V(-2,2.4,-4.7)},0.065)
	local glow = Instance.new("PointLight",foam)
	glow.Range,glow.Color,glow.Brightness = 15,rgb(168,212,255),0
	local fired = false
	return raft,function(t)
		local hit = t-3.04
		if hit<0 then return end
		if not fired then
			fired=true
			for _,b in arc do b.Enabled=true end
			mist:Emit(if compact then 10 else 24)
		end
		if hit>0.17 and arc[1].Enabled then
			for _,b in arc do b.Enabled=false end
		end
		glow.Brightness=5*(1-smooth(hit/0.44))
	end
end

-- Align the animated body's lowest point to the support plane in its local space.
-- Only body parts count, so long accessories cannot lift the character.
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = {workspace.Terrain}
ground.IgnoreWater = true

local function plant(rig,base,rotation,onSand)
	local frames = rig.frames
	frames[rig.root]=rotation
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
-- Do streaming, hierarchy walks and asset fetches behind the loading card.
-- A successful streaming request alone does not imply terrain has arrived.
local prepared = {}
local order = {1,2,4,3}
local thresholds = {80,32,30,72}
local provider = game:GetService("ContentProvider")
function Voyage.requestIslands()
	local input = game:GetService("UserInputService")
	compact = (input.TouchEnabled and not input.KeyboardEnabled) or require(script.Parent.Settings).get("lowDetail")
	if compact then order = {1,2,4} end
	local complete = 0
	for _,i in order do
		task.spawn(function()
			pcall(player.RequestStreamAroundAsync,player,views[i][1],3)
			complete+=1
		end)
	end
	local deadline=os.clock()+0.85
	while complete<#order and os.clock()<deadline do run.Heartbeat:Wait() end
end

local function landReady(i)
	local center = views[i][1]
	local land = 0
	for x=-150,150,75 do
		for z=-150,150,75 do
			if workspace:Raycast(center+V(x,400,z),V(0,-400-center.Y,0),ground) then land += 1 end
		end
	end
	return land >= (if i==2 then 15 else 25)
end

local function inspect(cancelled)
	local nodes = workspace:FindFirstChild("Nodes")
	local areas = {}
	if not nodes then return areas end
	for _,i in order do
		if landReady(i) then areas[i]={trees={},assets={},models={}} end
	end
	local budget = if compact then 0.0018 else 0.0035
	local slice = os.clock()
	for n,node in nodes:GetChildren() do
		if n%32==0 and os.clock()-slice>=budget then
			if cancelled() then return {} end
			run.Heartbeat:Wait()
			slice=os.clock()
		end
		local p = node:FindFirstChildWhichIsA("BasePart",true)
		if not p then continue end
		for i,area in areas do
			if (p.Position-views[i][1]).Magnitude>340 then continue end
			if node.Name=="Tree" or node.Name=="Pine" or node.Name=="Palm" then
				table.insert(area.trees,p)
			end
			-- Preload representative meshes and textures, not thousands of clones.
			local key = node.Name
			if (area.models[key] or 0)<3 then
				area.models[key]=(area.models[key] or 0)+1
				table.insert(area.assets,node)
			end
		end
	end
	for i,area in areas do
		if #area.trees<thresholds[i] then areas[i]=nil continue end
		task.spawn(function()
			local failed=false
			local ok=pcall(function()
				provider:PreloadAsync(area.assets,function(_,status)
					if status~=Enum.AssetFetchStatus.Success then failed=true end
				end)
			end)
			area.loaded = ok and not failed
		end)
	end
	return areas
end

local function cache(i,area)
	local witnesses = {}
	for n=1,12 do
		table.insert(witnesses,area.trees[math.ceil(n*#area.trees/12)])
	end
	prepared[i]=witnesses
end

local function available(i)
	local witnesses = prepared[i]
	if not witnesses then return false end
	-- Check live parts spread across the shot, never the entire Nodes folder.
	for _,p in witnesses do
		if not p:IsDescendantOf(workspace) then return false end
	end
	return true
end

function Voyage.tourReady()
	local count=0
	for _,i in order do
		if available(i) and landReady(i) then count+=1 end
	end
	return count>=3
end

-- Each location gets one slot. Stretch the existing pans instead of replaying
-- them when the device only has one or two islands resident.
local function itinerary()
	local route={}
	for _,i in {2,4,3,1} do
		if available(i) then table.insert(route,i) end
		if #route==3 then break end
	end
	return route
end

local function nextTitle(last)
	local cursor=table.find(order,last) or 0
	for step=1,#order do
		local i=order[(cursor+step-1)%#order+1]
		if i~=last and available(i) then return i end
	end
	return nil
end

-- Keep motion in the same direction on both sides of a cut. A shallow
-- speed ramp carries the eye through it without a stop or an FOV snap.
local function vista(camera,i,u,fast)
	local glide = u+0.034*sin(2*pi*u)
	if not i then
		local a = if fast then -0.82+1.78*glide else 0.92*sin(u*2*pi-1.57)
		local eye = beach+V(28+18*cos(a),15+11*cos(a),60*sin(a))
		local focus = beach+V(-30,5,23*sin(a))
		camera.CFrame = CFrame.lookAt(eye,focus)
		camera.Focus,camera.FieldOfView = P(focus),55
		return
	end
	local v = views[i]
	local sweep = if fast then (if compact then 0.24 else 0.32) else 0.44
	local a = v[4]+(if fast then 0.82 else 0)-glide*sweep
	local arc = sin(pi*u)
	local radius = v[2]*(if fast then 0.91-0.17*glide else 1.03-0.19*glide)
	local height = v[3]*(if fast then 1.04-0.25*glide-0.055*arc else 1.1-0.2*glide)
	local target = v[1]
	local eye = target+V(sin(a)*radius,height,cos(a)*radius)
	local bank = if fast and not compact then 0.014*arc else 0
	camera.CFrame = CFrame.lookAt(eye,target)*A(0,0,bank)
	camera.Focus = P(target)
	camera.FieldOfView = if fast then 60-4*arc else 54-4*glide
end

function Voyage.prime(cancelled)
	local areas = inspect(cancelled)
	if not areas[1] and not cancelled() then
		task.wait(0.24)
		areas = inspect(cancelled)
	end
	local deadline = os.clock()+1.75
	while not cancelled() and os.clock()<deadline do
		local waiting = false
		for _,area in areas do
			if area.loaded==nil then waiting=true break end
		end
		if not waiting then break end
		run.Heartbeat:Wait()
	end
	local camera = workspace.CurrentCamera
	local cf,focus,fov,kind = camera.CFrame,camera.Focus,camera.FieldOfView,camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	for _,i in order do
		if cancelled() then break end
		local area = areas[i]
		if not area or not area.loaded or not landReady(i) then continue end
		-- Draw both ends of the pan under the opaque loader to warm rendering.
		for _,u in {0,1} do
			vista(camera,i,u,true)
			run.RenderStepped:Wait()
			run.RenderStepped:Wait()
		end
		cache(i,area)
	end
	camera.CFrame,camera.Focus,camera.FieldOfView,camera.CameraType=cf,focus,fov,kind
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
	-- A single gradient on the existing cover, no extra scene or blur pass.
	local haze = Instance.new("UIGradient")
	haze.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,rgb(75,128,150)),
		ColorSequenceKeypoint.new(0.48,rgb(173,202,205)),
		ColorSequenceKeypoint.new(0.76,rgb(141,183,195)),
		ColorSequenceKeypoint.new(1,rgb(91,139,164))})
	haze.Rotation,haze.Enabled,haze.Parent = 26,false,shade
	local function dissolve(seconds,ending)
		local width = if compact then 0.245 else 0.205
		local cover = if compact then 0.046 else 0.032
		local distance = math.abs(seconds)
		haze.Enabled = not ending and distance<width
		if haze.Enabled then
			haze.Offset = Vector2.new(seconds*1.85,0)
			shade.BackgroundColor3 = Color3.new(1,1,1)
		elseif ending then
			shade.BackgroundColor3 = rgb(6,18,29)
		end
		shade.BackgroundTransparency = smooth((distance-cover)/(width-cover))
	end
	local bars = frame(layer,"Letterbox",UDim2.fromScale(1,1),UDim2.fromScale(0,0),rgb(0,0,0),2)
	bars.BackgroundTransparency = 1
	for _,y in {0,0.935} do frame(bars,"Matte",UDim2.fromScale(1,0.065),UDim2.fromScale(0,y),rgb(5,12,18),1) end
	local skip = Instance.new("TextButton")
	skip.Name,skip.Text,skip.Font,skip.TextSize = "SkipCutscene","Skip cutscene",Enum.Font.GothamBold,17
	skip.Size,skip.Position,skip.AnchorPoint = UDim2.fromOffset(166,46),UDim2.new(1,-20,0.91,0),Vector2.new(1,1)
	skip.BackgroundColor3,skip.BackgroundTransparency,skip.TextColor3 = rgb(58,44,28),0.18,rgb(255,242,205)
	skip.Parent = bars
	Instance.new("UICorner",skip).CornerRadius = UDim.new(0,10)
	bars.Visible = false
	local clock,index = os.clock(),0
	local playing,stop = false,false
	-- A skipped loader or memory eviction may leave the menu without a tour.
	-- Recheck from the title only. Never move the visible camera to warm a shot.
	task.spawn(function()
		local function cancelled() return closed or playing end
		while not closed do
			task.wait(2)
			if cancelled() or not workspace:GetAttribute("WorldReady") then continue end
			local count = 0
			for _,i in order do
				if available(i) then count+=1 end
			end
			if count>=3 then continue end
			local areas = inspect(cancelled)
			local deadline = os.clock()+3
			while not cancelled() and os.clock()<deadline do
				local pendingAssets = false
				for i,area in areas do
					if area.loaded==nil then pendingAssets=true
					elseif area.loaded and not available(i) and landReady(i) then cache(i,area) end
				end
				if not pendingAssets then break end
				task.wait(0.15)
			end
			task.wait(12)
		end
	end)
	skip.Activated:Connect(function()
		if playing then stop = true end
	end)
	local stage,traveller,survivor,raft,strike,grade
	local shore,shot = beach,nil
	local montage = {}
	local duration = 4.65
	local shotTime = duration
	local coastStart = 0
	local entered = 0
	local function scanAt(t)
		return 25*smooth((t-0.12)/0.76)-52*smooth((t-1.12)/0.86)+24*smooth((t-2.31)/0.64)
	end
	local function scene(t)
		Audio.score(t)
		if t > 3.6 and not survivor and templates.survivor then
			survivor = actor(templates.survivor,"Survivor")
			survivor.model.Parent = stage
			plant(survivor,P(beach),A(-1.48,0,0),true)
		end
		if t < 4.4 then
			local u = smooth(t/4.3)
			local storm = smooth((t-0.65)/2.1)
			local brace = smooth((t-2.32)/0.65)
			local recoil = smooth((t-3.04)/0.29)
			local fall = smooth((t-3.28)/0.81)
			local flash = smooth((t-3.02)/0.055)*(1-smooth((t-3.08)/0.26))
			local swell = sin(t*3.4)*(0.08+0.26*storm)
			local boat = P(sea+V(0,0.74+swell+0.64*recoil-1.15*fall,0))
				*A(0.045*sin(t*2.6)+0.09*storm*sin(t*4)+0.29*recoil-0.6*fall,0,0.07*sin(t*3.1)-0.47*fall)
			raft:PivotTo(boat)
			strike(t)
			local focus = boat.Position+V(0,3.8,0)
			if traveller then
				-- Scan the horizon, follow the gathering storm up, duck, then
				-- counterbalance the deck as it drops beneath the survivor.
				local scan = scanAt(t)
				local balance = sin(t*3.1-0.36)*(1-fall)
				local flinch = smooth((t-3.04)/0.13)*(1-smooth((t-3.17)/0.36))
				local breath = sin(t*3.4)*2.1
				local shield = smooth((t-0.46)/0.75)*(1-smooth((t-2.08)/0.57))
				local crouch = brace*(1-recoil)
				traveller.pose("Neck",4+23*storm-36*brace+19*recoil-10*flinch,scan,4*sin(t*2)-14*fall+4*flinch)
				traveller.pose("Waist",breath-21*crouch+18*recoil,scanAt(t-0.17)*0.45,-4*balance-12*recoil+26*fall)
				for _,s in {-1,1} do
					local side = if s==1 then "Right" else "Left"
					local lift = if s==1 then shield else 0
					local catch = smooth((t-3.07-0.055*s)/0.29)
					local bend = 5+4*s*balance+24*crouch
					traveller.pose(side.."Shoulder",10+78*lift+51*crouch+catch*(36-18*s)+breath,-17*lift+7*s*flinch,s*(10+19*lift+23*brace+37*fall)+5*balance)
					traveller.pose(side.."Elbow",10+63*lift+39*crouch+12*catch+20*flinch,0,0)
					traveller.pose(side.."Wrist",-16*lift+12*flinch-11*fall,5*s*lift,s*(5*balance-9*fall))
					traveller.pose(side.."Hip",bend+7*crouch+recoil*(21+s*17),0,s*(5+8*brace))
					traveller.pose(side.."Knee",-2*bend-recoil*(29+s*14),0,0)
					traveller.pose(side.."Ankle",bend+9*recoil,0,3*balance)
				end
				plant(traveller,boat*P(1.6*fall,0,0.8*fall),A(-0.07*brace,0,-0.56*fall))
				focus = traveller.root.Position+V(0,1.25-0.82*u,0)
				focus = focus:Lerp(boat*V(0,2,-5),0.31*brace*(1-fall))
			end
			local a = -0.42+u*1.96
			local dist = 5.6+u*10+2.8*brace-3*fall
			local eye = sea+V(sin(a)*dist,4.9+u*3.6,-cos(a)*dist)
			camera.CFrame,camera.Focus = CFrame.lookAt(eye,focus)*A(0,0,(0.055*recoil-0.14*fall)*(if compact then 0.6 else 1)),P(focus)
			camera.FieldOfView = 40+12*u+4*recoil
			grade.Brightness,grade.Saturation = -0.15*storm+0.32*flash,-0.45*storm
			grade.TintColor=Color3.new(1-0.26*storm,1-0.12*storm,1)
			shade.BackgroundColor3 = Color3.new()
			shade.BackgroundTransparency = smooth(t/0.28)*(1-smooth((t-3.78)/0.24))
		elseif t < 9.4 then
			if raft.Parent then
				raft.Parent = nil
				grade.TintColor = Color3.new(1,1,1)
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
			local inhale = sin(v*3.35-0.5)
			local settle = smooth((v-2.54)/0.34)*(1-smooth((v-2.88)/0.46))
			local look = 27*smooth((v-0.36)/0.9)-56*smooth((v-1.52)/1.11)+32*smooth((v-2.92)/0.92)
			local kneel = prop*(1-rise)
			local reveal = smooth((v-2.65)/2.35)
			local base = P(shore)*A(0,pi/2,0)
			if survivor then
				survivor.pose("Neck",19*(1-rise)+6*inhale-7*settle,look,-9*kneel+3*inhale)
				survivor.pose("Waist",-16*kneel+3*inhale-6*settle,11*sin((v-0.17)*1.65)*prop,7*kneel-3*settle)
				for _,s in {-1,1} do
					local side = if s==1 then "Right" else "Left"
					local push = smooth((v-0.94-0.19*s)/1.46)
					local reach = smooth((v-0.2-0.1*s)/0.78)*(1-push)
					local release = smooth((v-1.48-0.15*s)/1.15)
					local weight = (5+2*inhale+8*settle)*rise
					local swing = sin((v-1.48)*3.1+s*0.45)*rise*(1-smooth((v-2.72)/1.3))
					survivor.pose(side.."Shoulder",72*(1-push)+9*push+14*swing+2*inhale,-9*s*reach,s*(9+22*(1-rise)+12*settle))
					survivor.pose(side.."Elbow",11+56*(1-prop)+18*kneel+9*swing,0,0)
					survivor.pose(side.."Wrist",-34*reach+8*swing,0,6*s*reach)
					survivor.pose(side.."Hip",(if s==1 then 94 else 32)*kneel+weight,0,s*(6*kneel+3*release))
					survivor.pose(side.."Knee",-(if s==1 then 91 else 113)*kneel-2*weight,0,0)
					survivor.pose(side.."Ankle",17*kneel+weight,0,0)
				end
				plant(survivor,base,A(-1.48*(1-prop)-0.37*kneel,0,0),true)
			end
			local a = -0.91-2.23*smooth(v/4)
			local eye = base*V(sin(a)*(8+10*reveal),2.3+prop+2*rise+17*reveal,-cos(a)*(8+16*reveal))
			local focus = base*V(0,1+prop+1.75*rise+9*reveal,-98*reveal)
			camera.CFrame,camera.Focus = CFrame.lookAt(eye,focus),P(focus)
			camera.FieldOfView = 44+17*reveal
			grade.Brightness,grade.Saturation = 0,0.08
			if v<4.7 then
				shade.BackgroundTransparency = smooth(v/0.57)
			else
				dissolve(v-5,false)
			end
		else
			if index==0 then
				montage=itinerary()
				shotTime=duration/math.max(1,#montage)
			end
			local beat = (t-9.4)/shotTime
			local i = if #montage==0 then math.max(1,index) else math.min(#montage,1+math.floor(beat))
			if index~=i then
				index=i
				entered=t
				shot=montage[i]
				if not available(shot) then
					-- If streaming evicted the next view, finish on one coastal pass.
					shot=nil
					coastStart=(i-1)*shotTime
					table.clear(montage)
				end
			end
			local u = if shot then math.clamp(beat-i+1,0,1)
				else math.clamp((t-9.4-coastStart)/(duration-coastStart),0,1)
			vista(camera,shot,u,true)
			local span = if shot then shotTime else duration-coastStart
			local seconds = if u<0.5 then u*span else (u-1)*span
			-- A late frame can skip the middle of the dissolve. Still hide the
			-- actual camera relocation, then rejoin the score within this shot.
			if u<0.5 then
				local age = t-entered
				seconds=math.min(seconds,age*(1+2*smooth(age/0.18)))
			end
			dissolve(seconds,u>=0.5 and (not shot or index==#montage))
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
		local i = math.floor(t/7.5)+1
		local u = (t%7.5)/7.5
		if i~=index then
			index=i
			shot = nextTitle(shot)
		end
		vista(camera,shot,if shot then u else t/15)
		shade.BackgroundTransparency = smooth(math.min(u,1-u)*16)
	end)
	local function play()
		if playing then return end
		playing,stop,ready = true,false,false
		layer.ZIndex,bars.Visible = 20,true
		shade.BackgroundColor3,shade.BackgroundTransparency = rgb(6,18,29),0
		Voyage.prepare()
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
			raft,strike = setPiece(stage)
			-- Render the staged rig behind the blackout, before the audio clock.
			raft:PivotTo(P(sea))
			camera.CFrame = CFrame.lookAt(sea+V(-2.2,4.9,-5.1),sea+V(0,4,0))
			camera.Focus = P(sea)
			run.RenderStepped:Wait()
			run.RenderStepped:Wait()
			if stop then return end
			Audio.voyage(true)
			clock,index,ready,shot,coastStart = os.clock(),0,true,nil,0
			while not stop and os.clock()-clock<9.4+duration do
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
		haze.Enabled = false
		layer.ZIndex,bars.Visible = -1,false
		shade.BackgroundColor3,shade.BackgroundTransparency = rgb(6,18,29),0
		clock,index,playing = os.clock(),0,false
	end
	return play,function()
		closed = true
		table.clear(prepared)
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
