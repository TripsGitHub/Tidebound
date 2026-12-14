-- Reconstruct recorded R15 transforms independently of the current world camera.
local Ghost={}
local V=Vector3.new
local P=CFrame.new
local rgb=Color3.fromRGB
local names={"Head","UpperTorso","LowerTorso"}
local sizes={V(1.2,1.15,1.1),V(2,1.45,1),V(1.85,0.55,0.95)}
for _,side in {"Left","Right"} do
	for i,name in {"UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot"} do
		table.insert(names,side..name)
		table.insert(sizes,V(0.84,({1.1,1,0.36,1.22,1.12,0.42})[i],if i==6 then 1.24 else 0.86))
	end
end
local function part(parent,name,size,color,alpha)
	local p=Instance.new("Part")
	p.Name,p.Size,p.Color,p.Transparency=name,size,color,alpha
	p.Anchored,p.CanCollide,p.CastShadow=true,false,false
	p.Material=Enum.Material.SmoothPlastic
	p.Parent=parent
	return p
end
local function decode(root,str)
	local pose={root=root}
	if str then
		for j=1,#names do
			local x,y,z,a,b,c=string.byte(str,6*j-5,6*j)
			if x and x~=33 then
				pose[j]=P(root+V(x-80,y-80,z-80)/10)*CFrame.fromOrientation((a-80)/14,(b-80)/14,(c-80)/14)
			end
		end
	end
	return pose
end
function Ghost.new(parent,frames,scene,subject,uid)
	local view=Instance.new("ViewportFrame")
	view.Name="Ghost"
	view.Size=UDim2.fromScale(1,1)
	view.BackgroundColor3=if scene then rgb(150,196,204) else rgb(48,42,35)
	view.Ambient=rgb(182,189,208)
	view.LightColor=rgb(255,244,195)
	view.Active=true
	view.Parent=parent
	local world=Instance.new("WorldModel",view)
	local cam=Instance.new("Camera",view)
	view.CurrentCamera=cam
	cam.FieldOfView=43
	local body={}
	for i,name in names do
		body[i]=part(world,name,sizes[i],if i==1 then rgb(255,208,119) elseif i>=10 then rgb(108,186,225) else rgb(149,236,224),0.1)
	end
	local face=part(world,"Facing",V(0.67,0.2,0.08),rgb(40,54,70),0)
	local samples={}
	local origin=V(frames[1][2],frames[1][3],frames[1][4])
	local scenery=Instance.new("Folder",world)
	scenery.Name="Location"
	local actors={{name=subject,uid=uid,body=body,face=face,samples=samples,gear=scene and scene.gear}}
	if scene then
		for _,g in scene.ground do
			local p=part(scenery,g[5],V(4,g[4],4),Color3.fromHex(scene.colors[g[5]]),if g[5]=="Water" then 0.73 else 0)
			if g[5]~="Water" then p.Material=Enum.Material[g[5]] end
			p.Position=V(g[1],g[2],g[3])-origin
		end
		for _,s in scene.parts do
			local p=part(scenery,"Structure",V(s[4],s[5],s[6]),Color3.fromHex(s[10]),s[13])
			p.Shape=Enum.PartType[s[12]]
			p.Material=Enum.Material[s[11]]
			p.CFrame=P(V(s[1],s[2],s[3])-origin)*CFrame.fromOrientation(s[7],s[8],s[9])
		end
		local palette={rgb(243,118,73),rgb(168,125,235),rgb(249,194,57),rgb(103,185,83),rgb(238,118,181),rgb(95,130,246)}
		for k,track in scene.tracks do
			local actor={name=track.name,uid=track.uid,body={},samples={},face=face:Clone(),gear=track.gear}
			actor.face.Parent=world
			for j,name in names do
				actor.body[j]=part(world,track.name.." "..name,sizes[j],palette[k],1)
			end
			for _,q in track.points do
				actor.samples[q[1]]=decode(V(q[2],q[3],q[4])-origin,q[5])
				actor.samples[q[1]].held=q[7]
			end
			table.insert(actors,actor)
		end
	end
	for i,f in frames do
		local root=V(f[2],f[3],f[4])-origin
		samples[i]=decode(root,f[15])
		samples[i].held=f[13]
		local foot=root-V(0,f[16] or 3,0)
		if not scene and f[17]~="Air" and i%2==1 then
			part(world,"Ground sample",V(4,0.08,4),rgb(91,126,129),0.38).CFrame=P(foot)
		end
		if i>1 then
			local from=samples[i-1].root
			local len=(root-from).Magnitude
			if len>0.08 and len<120 then
				local color=if f[5]>math.max(16,f[6])*1.65+7 then rgb(255,100,65) else rgb(220,186,113)
				part(world,"Path",V(0.075,0.075,len),color,0.23).CFrame=CFrame.lookAt((root+from)/2,root)
			end
		end
	end
	local yaw,pitch,distance=0.68,0.38,16
	local target=Vector3.zero
	local tags=Instance.new("Frame",parent)
	tags.Name="Names"
	tags.Size=UDim2.fromScale(1,1)
	tags.BackgroundTransparency=1
	tags.ClipsDescendants=true
	local focus,index,alpha=1,1,0
	for k,actor in actors do
		local tag=Instance.new("TextLabel")
		tag.Name="Name"..k
		tag.AnchorPoint=Vector2.new(0.5,1)
		tag.Size=UDim2.fromOffset(160,16)
		tag.BackgroundTransparency=1
		tag.TextStrokeTransparency=0
		tag.TextColor3=actor.body[1].Color:Lerp(Color3.new(1,1,1),0.38)
		tag.TextSize=13
		tag.FontFace=require(script.Parent.UIKit).FontFace
		tag.Text=actor.name
		tag.Parent=tags
		actor.tag=tag
	end
	view:GetPropertyChangedSignal("Visible"):Connect(function() tags.Visible=view.Visible end)
	local combat,project
	if scene and scene.fight then
		combat,project=require(script.Parent.FightReplay).new(world,tags,actors,scene,origin,part)
	end
	local function aim()
		local dir=V(math.sin(yaw)*math.cos(pitch),math.sin(pitch),math.cos(yaw)*math.cos(pitch))
		cam.CFrame=CFrame.lookAt(target+dir*distance,target)
		-- Viewport cameras don't share the screen camera's aspect ratio.
		local size=view.AbsoluteSize
		local aspect=size.Y/math.max(size.X,1)
		if project then project(cam,aspect) end
		for k,actor in actors do
			local head=actor.body[1]
			local v=cam.CFrame:PointToObjectSpace(head.Position+V(0,0.8,0))
			actor.tag.Visible=head.Transparency<1 and v.Z<0 and (k~=focus or not actors[focus].samples[index])
			if actor.tag.Visible then
				local scale=-0.5/(v.Z*math.tan(math.rad(cam.FieldOfView/2)))
				actor.tag.Position=UDim2.fromScale(0.5+v.X*scale*aspect,0.5-v.Y*scale)
			end
		end
	end
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(aim)
	local last
	view.InputBegan:Connect(function(a)
		if a.UserInputType==Enum.UserInputType.MouseButton1 or a.UserInputType==Enum.UserInputType.Touch then last=a.Position end
	end)
	view.InputEnded:Connect(function(a)
		if a.UserInputType==Enum.UserInputType.MouseButton1 or a.UserInputType==Enum.UserInputType.Touch then last=nil end
	end)
	view.MouseLeave:Connect(function() last=nil end)
	view.InputChanged:Connect(function(a)
		if a.UserInputType==Enum.UserInputType.MouseWheel then
			distance=math.clamp(distance-a.Position.Z*2,3,100)
		elseif last then
			local delta=a.Position-last
			yaw-=delta.X*0.013
			pitch=math.clamp(pitch+delta.Y*0.01,-1.1,1.33)
			last=a.Position
		end
		aim()
	end)
	local function draw(i,t)
		index,alpha=i,t
		for k,actor in actors do
			local a=actor.samples[i]
			local b=actor.samples[i+1] or a
			local blend=if a and (b.root-a.root).Magnitude<=32 then t else 0
			if a and (k==1 or k==focus) then target=a.root:Lerp(b.root,blend) end
			for j,p in actor.body do
				p.Transparency=if a and a[j] then 0.08 else 1
				if a and a[j] then p.CFrame=a[j]:Lerp(b[j] or a[j],blend) end
			end
			actor.face.Transparency=if a and a[1] then 0 else 1
			actor.face.CFrame=actor.body[1].CFrame*P(0,0,-0.55)
		end
		local time=frames[i][1]-frames[1][1]+t*((frames[i+1] or frames[i])[1]-frames[i][1])
		if combat then combat(i,time) end
		aim()
		return actors[focus].name,actors[focus].samples[i]~=nil,actors[focus].description
	end
	local function control(action)
		if action=="Focus" then focus=focus%#actors+1
		elseif action=="Above" then yaw,pitch,distance=0,1.55,48
		elseif action=="Orbit" then yaw,pitch,distance=0.68,0.38,16
		elseif action=="Scenery" then
			scenery.Parent=if scenery.Parent==world then parent else world
		end
		return draw(index,alpha)
	end
	return draw,view,control
end
return Ghost
