-- Deterministic overlays indexed by server time, including when stepping backwards.
local Shared=game.ReplicatedStorage.Shared
local Fit=require(Shared.GearFit)
local Items=require(Shared.Items)
local Fight={}
local function itemName(id)
	return if Items[id] then Items[id].name else id or "-"
end
function Fight.describe(event)
	if event.kind=="Hit" then
		return string.format("%s hit %s with %s   −%.1f HP   (%.1f left)",event.name,event.target,itemName(event.item),event.damage,event.hp)
	end
	return event.name..(if event.kind=="Shot" then " fired " else " swung ")..itemName(event.item)
end

local function equip(actor,code,held)
	local rig=actor.rig
	local function bind(model,limb)
		for _,p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored=true
				p.CanCollide=false
				p.CastShadow=false
			end
		end
		table.insert(actor.links,{model,limb,limb.CFrame:ToObjectSpace(model:GetPivot())})
	end
	if actor.gearCode~=code or actor.held~=held then
		actor.gearCode,actor.held=code,held
		actor.links={}
		if actor.folder then actor.folder:Destroy() end
		actor.folder=Instance.new("Folder",rig)
		actor.folder.Name="Equipment"
		local armour,labels={},{}
		for _,id in string.split(code,",") do
			local def=Items[id]
			if def and def.slot then armour[def.slot]=id table.insert(labels,def.name) end
		end
		actor.description=itemName(held).."   •   "..(if #labels>0 then table.concat(labels,", ") else "No armor")
		Fit.armour(rig,armour,actor.folder,bind)
		if Items[held] and Items[held].kind=="tool" then
			local tool=Fit.tool(held,rig.RightHand)
			tool.Parent=actor.folder
			bind(tool,rig.RightHand)
		end
	end
	for _,link in actor.links do link[1]:PivotTo(link[2].CFrame*link[3]) end
end

local function animate(actor,attack,elapsed,origin)
	local arm=actor.body[10]
	local at=attack.at and Vector3.new(table.unpack(attack.at))-origin
	local pivot=arm.CFrame*CFrame.new(0,arm.Size.Y/2,0)
	local delta=if at then at-pivot.Position else pivot.LookVector
	if delta.Magnitude<0.01 then return end
	local aim=CFrame.lookAt(pivot.Position,pivot.Position+delta.Unit)
	local shot=attack.kind=="Shot"
	local swing=math.clamp((elapsed+0.15)/0.24,0,1)
	local strength=math.clamp(math.min((elapsed+0.19)/0.14,(0.32-elapsed)/0.25),0,1)
	local slash=Items[attack.item] and Items[attack.item].swing=="slash"
	local arc=if shot then CFrame.Angles(0.08*math.max(0,1-math.abs(elapsed)/0.1),0,0)
		elseif slash then CFrame.Angles(0.3-swing*0.45,(swing-0.6)*2.2,0)
		else CFrame.Angles(1.22-swing*1.65,0,0)
	local turn=pivot:Lerp(aim*arc*CFrame.Angles(math.pi/2,0,0),strength)*pivot:Inverse()
	for i=10,12 do actor.body[i].CFrame=turn*actor.body[i].CFrame end
	if shot then
		local left=actor.body[4]
		local base=left.CFrame*CFrame.new(0,left.Size.Y/2,0)
		local support=base:Lerp(CFrame.lookAt(base.Position,base.Position+delta.Unit+aim.RightVector*0.55)*CFrame.Angles(1.25,0,0),strength)*base:Inverse()
		for i=4,6 do actor.body[i].CFrame=support*actor.body[i].CFrame end
	end
end

function Fight.new(world,tags,actors,scene,origin,part)
	local byId={}
	for _,actor in actors do
		actor.rig=Instance.new("Model",world)
		actor.rig.Name=actor.name
		for i,p in actor.body do
			p.Name=actors[1].body[i].Name
			p.Parent=actor.rig
		end
		byId[actor.uid]=actor
		actor.actions={}
	end
	local effects={}
	for _,e in scene.fight do
		local actor=byId[e.actor]
		if actor and e.kind~="Hit" then table.insert(actor.actions,e) end
		if not e.at or e.kind=="Swing" then continue end
		local target=Vector3.new(table.unpack(e.at))-origin
		local fx={event=e,target=target}
		if e.kind=="Hit" then
			local label=Instance.new("TextLabel",tags)
			label.Name="Damage"
			label.AnchorPoint=Vector2.new(0.5,1)
			label.BackgroundTransparency=1
			label.Size=UDim2.fromOffset(155,23)
			label.TextColor3=Color3.fromRGB(255,125,91)
			label.TextStrokeTransparency=0
			label.TextSize=17
			label.FontFace=require(script.Parent.UIKit).FontFace
			label.Text=string.format("−%.1f  %s",e.damage,if e.hp<=0 then "KO" else "")
			fx.label=label
			fx.p=part(world,"Impact",Vector3.one,Color3.fromRGB(255,140,69),1)
			fx.p.Shape=Enum.PartType.Ball
		elseif e.from and e.speed then
			fx.from=Vector3.new(table.unpack(e.from))-origin
			fx.duration=math.max(0.01,(target-fx.from).Magnitude/e.speed)
			fx.p=part(world,"Shot",Vector3.new(0.09,0.09,1.7),Color3.fromRGB(255,226,128),1)
		end
		if fx.p then fx.p.Material=Enum.Material.Neon table.insert(effects,fx) end
	end
	return function(index,time)
		for _,actor in actors do
			local pose=actor.samples[index]
			if not pose then
				if actor.folder then actor.folder.Parent=tags end
				continue
			end
			if actor.folder then actor.folder.Parent=actor.rig end
			local held=pose.held or "-"
			for _,e in actor.actions do
				local dt=time-e.time
				if dt>=-0.19 and dt<=0.32 then
					animate(actor,e,dt,origin)
					held=e.item
					break
				end
			end
			local code=""
			for _,entry in actor.gear or {} do
				if entry[1]>index then break end
				code=entry[2]
			end
			equip(actor,code,held)
		end
		for _,fx in effects do
			local dt=time-fx.event.time
			local p=fx.p
			p.Transparency=1
			if fx.label then
				fx.float=if dt>=0 and dt<0.85 then fx.target+Vector3.yAxis*(1+dt*2.5) else nil
				if dt>=0 and dt<0.22 then
					p.Position=fx.target
					p.Size=Vector3.one*(0.5+dt*5)
					p.Transparency=0.25+dt*3
				end
			elseif dt>=0 and dt<fx.duration and (fx.target-fx.from).Magnitude>0.01 then
				p.CFrame=CFrame.lookAt(fx.from:Lerp(fx.target,dt/fx.duration),fx.target)
				p.Transparency=0
			end
		end
	end,function(cam,aspect)
		for _,fx in effects do
			if not fx.label then continue end
			local v=fx.float and cam.CFrame:PointToObjectSpace(fx.float)
			fx.label.Visible=v~=nil and v.Z<0
			if fx.label.Visible then
				local scale=-0.5/(v.Z*math.tan(math.rad(cam.FieldOfView/2)))
				fx.label.Position=UDim2.fromScale(0.5+v.X*scale*aspect,0.5-v.Y*scale)
			end
		end
	end
end
return Fight
