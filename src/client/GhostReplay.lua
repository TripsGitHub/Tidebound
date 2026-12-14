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
function Ghost.new(parent,frames)
	local view=Instance.new("ViewportFrame")
	view.Name="Ghost"
	view.Size=UDim2.fromScale(1,1)
	view.BackgroundColor3=rgb(26,42,48)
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
	for i,f in frames do
		local root=V(f[2],f[3],f[4])-origin
		local pose={root=root}
		samples[i]=pose
		local str=f[15]
		if str then
			for j=1,#names do
				local x,y,z,a,b,c=string.byte(str,6*j-5,6*j)
				if x and x~=33 then
					pose[j]=P(root+V(x-80,y-80,z-80)/10)*CFrame.fromOrientation((a-80)/14,(b-80)/14,(c-80)/14)
				end
			end
		end
		local foot=root-V(0,f[16] or 3,0)
		if f[17]~="Air" and i%2==1 then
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
	local yaw,pitch,distance=0.68,0.28,11
	local target=Vector3.zero
	local function aim()
		local dir=V(math.sin(yaw)*math.cos(pitch),math.sin(pitch),math.cos(yaw)*math.cos(pitch))
		cam.CFrame=CFrame.lookAt(target+dir*distance,target)
	end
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
			distance=math.clamp(distance-a.Position.Z,6,60)
		elseif last then
			local delta=a.Position-last
			yaw-=delta.X*0.013
			pitch=math.clamp(pitch+delta.Y*0.01,-1.1,1.33)
			last=a.Position
		end
		aim()
	end)
	return function(i,t)
		local a,b=samples[i],samples[i+1] or samples[i]
		if (b.root-a.root).Magnitude>32 then t=0 end
		target=a.root:Lerp(b.root,t)
		for j,p in body do
			p.Transparency=if a[j] then 0.1 else 1
			if a[j] then p.CFrame=a[j]:Lerp(b[j] or a[j],t) end
		end
		face.Transparency=if a[1] then 0 else 1
		face.CFrame=body[1].CFrame*P(0,0,-0.55)
		aim()
	end,view
end
return Ghost
