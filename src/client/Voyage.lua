-- The cast and set are local to the menu. Never load or move the live character.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local V, P, A, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local sin, cos, pi = math.sin, math.cos, math.pi
local sea = V(155,0,2110)
local beach = V(58,2.05,1942)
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
	local last = -1
	button.Activated:Connect(function()
		if os.clock()-last < 0.7 then return end
		last = os.clock()
		task.spawn(function() require(script.Parent.Audio).play("HitMetal",nil,0.7) end)
		local shine = Instance.new("UIGradient")
		shine.Rotation = 22
		shine.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0,Color3.new(1,1,1)),ColorSequenceKeypoint.new(0.32,rgb(96,120,146)),
			ColorSequenceKeypoint.new(0.47,rgb(224,246,255)),ColorSequenceKeypoint.new(0.55,rgb(255,255,255)),
			ColorSequenceKeypoint.new(0.63,rgb(93,121,147)),ColorSequenceKeypoint.new(1,Color3.new(1,1,1))})
		shine.Offset = Vector2.new(-1,0)
		shine.Parent = logo
		tween:Create(shine,TweenInfo.new(0.62,Enum.EasingStyle.Sine),{Offset=Vector2.new(1,0)}):Play()
		game:GetService("Debris"):AddItem(shine,0.65)
		for i=1,14 do
			local a = i*2.4
			local spark = frame(logo,"Steel",UDim2.fromOffset(12,2),UDim2.fromScale(0.5,0.52),rgb(214,242,255),button.ZIndex+1)
			spark.Rotation = math.deg(a)
			tween:Create(spark,TweenInfo.new(0.42,Enum.EasingStyle.Quart),{
				Position=UDim2.fromScale(0.5+0.51*cos(a),0.52+0.64*sin(a)),BackgroundTransparency=1,Size=UDim2.fromOffset(2,1)}):Play()
			game:GetService("Debris"):AddItem(spark,0.5)
		end
	end)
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
	local joints = {}
	for _,d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide,d.CanQuery,d.CanTouch = false,false,false
		elseif d:IsA("AnimationConstraint") or d:IsA("Motor6D") then
			joints[d.Name:gsub(" ","")] = d
		elseif d:IsA("BaseScript") then d:Destroy() end
	end
	local function pose(j,x,y,z)
		local motor = joints[j]
		if motor then motor.Transform = A(math.rad(x),math.rad(y),math.rad(z)) end
	end
	local root = model.HumanoidRootPart
	return {model=model,root=root,pose=pose,height=if hum.RigType==Enum.HumanoidRigType.R6 then 3 else hum.HipHeight+root.Size.Y/2}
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
	local crest = Instance.new("Model")
	crest.Name = "Breaker"
	-- A continuous rising face with a curling lip and windblown spindrift.
	local function swell(size,pos,c,roll)
		local p = part(crest,size,P(pos)*A(0,0,roll),c,Enum.Material.SmoothPlastic)
		p.CastShadow = false
		Instance.new("SpecialMesh",p).MeshType = Enum.MeshType.Sphere
		return p
	end
	swell(V(20,12,115),V(-8,-0.6,0),rgb(17,89,109),0.23)
	swell(V(10,15,108),V(-4,0.6,0),rgb(24,118,130),-0.18)
	swell(V(7,4,101),V(-1.6,6.2,0),rgb(47,151,156),0.14)
	for i=-10,10 do
		local z = i*4
		local h = 7.8 - z*z*0.0013 + sin(i*1.7)*0.22
		local lip = swell(V(2.6+sin(i),1.1,11),V(0.1+sin(i*0.8)*0.5,h,z),rgb(174,221,219),0.08)
		local spray = mist:Clone()
		spray.Rate,spray.Acceleration = 36,V(15,-26,0)
		spray.Size = NumberSequence.new(2,6)
		spray.Speed = NumberRange.new(3,11)
		spray.Parent = lip
	end
	crest.WorldPivot = CFrame.identity
	return raft,mist,crest
end

-- Focus points on the built map. Stream the next view before fading through navy.
local views = {
	{V(0,28,1530),356,104,0.42,"Clover Island"},
	{V(874,7,1380),300,90,2.2,"Coral Atoll"},
	{V(-874,61,-1219),344,94,0.4,"Frost Isle"},
	{V(2064,190,-2196),360,120,2.6,"Ember Isle"},
	{V(-1450,32,485),328,98,-0.8,"Pine Hills"},
}
local function stream(at)
	task.spawn(pcall, player.RequestStreamAroundAsync, player, at, 5)
end
local function vista(camera,i,u)
	local v = views[i]
	local a = v[4]+u*0.52
	local radius = v[2]*(1.08-0.18*u)
	local target = v[1]
	local eye = target+V(sin(a)*radius,v[3]*(1.1-0.2*u),cos(a)*radius)
	camera.CFrame = CFrame.lookAt(eye,target)
	camera.Focus = P(target)
	camera.FieldOfView = 54-4*u
end

function Voyage.new(gui)
	local camera = workspace.CurrentCamera
	local savedFov = camera.FieldOfView
	-- Extend the horizon through gaps between streamed terrain cells.
	local horizon = part(camera,V(2048,0.2,2048),P(0,-5,0),rgb(93,142,135),Enum.Material.Neon)
	horizon.CastShadow = false
	Instance.new("BlockMesh",horizon).Scale = V(6,1,6)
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
	skip.BackgroundColor3,skip.BackgroundTransparency,skip.TextColor3 = rgb(10,31,42),0.18,rgb(255,242,205)
	skip.Parent = bars
	Instance.new("UICorner",skip).CornerRadius = UDim.new(0,10)
	bars.Visible = false
	local clock,index = os.clock(),0
	local playing,stop = false,false
	local stage,traveller,survivor,raft,mist,grade,crest
	local function scene(t)
		if t<6.7 then
			local u = smooth(t/6.6)
			local surge = smooth((t-4.6)/1.8)
			if t > 3.8 then
				if not crest.Parent then
					crest.Parent = stage
					task.spawn(function() require(script.Parent.Audio).play("Splash",nil,1) end)
				end
				local approach = math.clamp((t-3.8)/2.55,0,1)
				crest:PivotTo(P(sea+V(-34+40*approach, -9+10*smooth(approach*1.45),0))*A(0,0.12,-0.25*surge))
			end
			local boat = P(sea+V(0,0.6+sin(t*2)*0.21+surge*1.2,0))*A(0.045*sin(t*1.8)-0.5*surge,0,0.055*sin(t*1.36)+0.66*surge)
			raft:PivotTo(boat)
			local look = 36*smooth((t-0.6)/1.2)-74*smooth((t-2.2)/1.6)+46*surge
			local focus = boat.Position+V(0,3.8,0)
			if traveller then
				traveller.root.CFrame = boat*P(0,traveller.height,0)
				traveller.pose("Neck",6*sin(t*1.7)+13*surge,look,4*sin(t))
				traveller.pose("Waist",4*sin(t*2),look*0.42,-12*surge)
				for _,s in {-1,1} do
					local side = if s==1 then "Right" else "Left"
					traveller.pose(side.."Shoulder",12+9*sin(t*2+s)+43*surge,0,s*(9+64*surge))
					traveller.pose(side.."Elbow",14+28*surge,0,0)
				end
				focus = traveller.root.Position+V(0,1.25-0.82*u,0)
			end
			local a = -0.42+u*2.13
			local dist = 5.3+u*14
			local eye = sea+V(sin(a)*dist,4.9+u*5.4,-cos(a)*dist)
			camera.CFrame = CFrame.lookAt(eye,focus)*A(0,0,0.09*surge)
			camera.Focus = P(focus)
			camera.FieldOfView = 39+14*u
			grade.Brightness = -0.22*surge+0.21*math.exp(-((t-5.55)^2)/0.012)
			grade.Saturation = -0.38*surge
			mist.Rate = 16+230*surge
			mist.Speed = NumberRange.new(5+surge*13,9+surge*19)
			shade.BackgroundColor3 = rgb(211,245,249)
			shade.BackgroundTransparency = 1-smooth((t-6.05)/0.61)
		elseif t<15 then
			if raft.Parent then
				raft.Parent = nil
				crest.Parent = nil
				if traveller then traveller.model.Parent = nil end
				if survivor then survivor.model.Parent = stage end
			end
			local v = t-6.7
			local rise = smooth((v-0.8)/3.3)
			local reveal = smooth((v-3.4)/4.9)
			local base = P(beach)*A(0,pi/2,0)
			if survivor then
				local bend = sin(rise*pi)
				survivor.root.CFrame = base*P(0,0.72+(survivor.height-0.72)*rise-0.46*bend,0)*A(-1.43*(1-rise),0,0)
				survivor.pose("Neck",20*(1-rise),23*sin(v*1.4)*smooth(v/2),0)
				survivor.pose("Waist",12*bend,0,0)
				for _,s in {-1,1} do
					local side = if s==1 then "Right" else "Left"
					survivor.pose(side.."Shoulder",64*(1-rise),0,s*(34-27*rise))
					survivor.pose(side.."Elbow",43*bend,0,0)
					survivor.pose(side.."Hip",(if s==1 then 54 else 20)*bend,0,0)
					survivor.pose(side.."Knee",-64*bend,0,0)
				end
			end
			local a = -1.12-2.12*smooth(v/7)
			local eye = base*V(sin(a)*(8+10*reveal),2.4+3.1*rise+25*reveal,-cos(a)*(8+16*reveal))
			local focus = base*V(0,1.2+2.5*rise+15*reveal,-130*reveal)
			camera.CFrame,camera.Focus = CFrame.lookAt(eye,focus),P(focus)
			camera.FieldOfView = 43+14*reveal
			grade.Brightness,grade.Saturation = 0.03,0.15
			shade.BackgroundTransparency = smooth(v/1.1)
			if v>6.9 then
				shade.BackgroundColor3 = rgb(6,18,29)
				shade.BackgroundTransparency = 1-smooth((v-7.5)/0.8)
			end
		else
			local i = math.min(3,1+math.floor((t-15)/4.6))
			local u = ((t-15)%4.6)/4.6
			vista(camera,i+1,u)
			if index~=i then index=i stream(views[if i==3 then 1 else i+2][1]) end
			shade.BackgroundTransparency = smooth(math.min(u,1-u)*7)
		end
	end
	skip.Activated:Connect(function() stop=true end)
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
		local i = math.floor(t/13)%#views+1
		local u = (t%13)/13
		if i~=index then
			index=i
			stream(views[i][1])
			stream(views[i%#views+1][1])
		end
		vista(camera,i,u)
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
			local deadline = os.clock()+6
			while (pending.traveller or pending.survivor) and os.clock()<deadline and not stop do task.wait() end
			if stop then return end
			stage = Instance.new("Folder",workspace)
			stage.Name = "VoyageSet"
			grade = Instance.new("ColorCorrectionEffect",camera)
			traveller = actor(templates.traveller or templates.survivor,"Traveller")
			survivor = actor(templates.survivor or templates.traveller,"Survivor")
			if traveller then traveller.model.Parent = stage end
			raft,mist,crest = setPiece(stage)
			clock,index,ready = os.clock(),0,true
			local requested = false
			while not stop and os.clock()-clock<28.8 do
				if not requested and os.clock()-clock>9 then requested=true stream(views[2][1]) end
				task.wait()
			end
		end)
		if not ok then warn("[Voyage]",err) end
		ready = false
		if traveller then traveller.model:Destroy() end
		if survivor then survivor.model:Destroy() end
		if raft then raft:Destroy() end
		if crest then crest:Destroy() end
		if stage then stage:Destroy() end
		if grade then grade:Destroy() end
		layer.ZIndex,bars.Visible = -1,false
		shade.BackgroundColor3,shade.BackgroundTransparency = rgb(6,18,29),0
		clock,index,playing = os.clock(),0,false
	end
	return play,function()
		closed = true
		run:UnbindFromRenderStep("TitleCamera")
		horizon:Destroy()
		camera.FieldOfView = savedFov
		for _,rig in templates do rig:Destroy() end
		layer:Destroy()
	end
end

return Voyage
