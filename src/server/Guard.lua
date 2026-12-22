-- Server observations. Movement evidence never issues a punishment; staff decide
-- sanctions. Impossible moves (teleports, walking through solid walls, long flights)
-- are undone instead: the character is put back where it last stood legitimately.
-- Set Guard.SETBACK = false to go back to recording only.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Guard = {}
Guard.SETBACK = true
local HOVER_SETBACK = 6 -- seconds unsupported in the air before a flyer is put down
local Tape=require(script.Parent.FightTape)
local sessions = {}
local departed = {}
local notify
local pending
local inventory
local function session(p)
	local s = sessions[p]
	if not s then
		s = {frames={},windows={},limits={},events={},grace=os.clock()+6,joined=os.clock(),flags=0}
		sessions[p]=s
	end
	return s
end

function Guard.grace(p,seconds)
	local s=session(p)
	s.grace=math.max(s.grace,os.clock()+seconds)
	if seconds>=10 then s.frames={} end
	s.last=nil
	s.safe=nil
	s.trail=nil
	s.air=0
	s.windows={}
end

-- Put the character back on its last trusted spot. Returns true if it moved them.
local function setback(p,s,c,root)
	if not Guard.SETBACK or not s.safe or not root.Parent then return false end
	if os.clock()<(s.nextSetback or 0) then return false end
	s.nextSetback=os.clock()+0.5
	root.AssemblyLinearVelocity=Vector3.zero
	c:PivotTo(CFrame.new(s.safe)*root.CFrame.Rotation)
	s.last,s.air=s.safe,0
	return true
end

local function finite(n)
	return n==n and math.abs(n)<math.huge
end

local function number(n)
	return math.round(n*10)/10
end

-- Automatic enforcement. Each movement signal that fills its window (and each time a
-- flyer has to be put down) is a strike; AUTO_STRIKES strikes inside AUTO_WINDOW
-- seconds hands the player to Moderation, which kicks or bans them (Sanctions.auto).
-- Set Guard.AUTO = false to go back to staff-only decisions.
Guard.AUTO = true
local AUTO_KINDS={Speed=true,Hover=true,Displacement=true,Wall=true,Aura=true}
local AUTO_STRIKES,AUTO_WINDOW=3,60
local punish
local function strike(p,s,kind)
	if not Guard.AUTO or not punish or s.punished then return end
	local now=os.clock()
	local list=s.strikes or {}
	s.strikes=list
	table.insert(list,{now,kind})
	while list[1] and now-list[1][1]>AUTO_WINDOW do table.remove(list,1) end
	if #list>=AUTO_STRIKES then
		s.punished=true
		local seen,names={},{}
		for _,v in list do
			if not seen[v[2]] then seen[v[2]]=true table.insert(names,v[2]) end
		end
		task.spawn(punish,p,table.concat(names,", "),#list)
	end
end

local thresholds={Aura=6,Wall=3,Inventory=1,Trading=1,Supply=1,Speed=6, Hover=6, Displacement=2, Reach=5, Flood=8, Invalid=3}
function Guard.signal(p,kind,value,detail)
	if not p.Parent then return end
	local s=session(p)
	local now=os.clock()
	local w=s.windows[kind]
	if not w or now-w.start>10 then
		w={start=now,n=0,peak=0}
		s.windows[kind]=w
	end
	w.n+=1
	w.peak=math.max(w.peak,value)
	if w.n==1 or w.n==thresholds[kind] then
		table.insert(s.events,{os.time(),kind,number(value),detail})
		if #s.events>16 then table.remove(s.events,1) end
	end
	if w.n==thresholds[kind] and AUTO_KINDS[kind] then strike(p,s,kind) end
	if notify and w.n>=thresholds[kind] and now>=(s.nextFlag or 0) then
		s.flags+=1
		s.nextFlag=now+30
		if pending then
			table.insert(pending,{p,kind,w.n,number(w.peak),detail})
		else notify(p,kind,w.n,number(w.peak),detail) end
	end
end

-- Requests per second each action may average (bursts up to twice that). Anything
-- not listed gets 8. Chatty UI saves get less: nothing sends them that often.
local rates={Hit=14,Use=10,Place=12,PickUp=20,Equip=14,HotbarLayout=6,SaveSettings=4,MapNotes=4,MapPing=3,TribeAction=4,Play=2,ReadUpdate=1,StoreBuy=3,Travel=3}
function Guard.allow(p,name,...)
	if not p.Parent then return false end
	local s=session(p)
	local now=os.clock()
	local rate=rates[name] or 8
	local b=s.limits[name] or {tokens=rate*2,time=now}
	s.limits[name]=b
	b.tokens=math.min(rate*2,b.tokens+(now-b.time)*rate)
	b.time=now
	if b.tokens<1 then
		Guard.signal(p,"Flood",rate,name)
		return false
	end
	b.tokens-=1
	local count=select("#",...)
	if count>10 then Guard.signal(p,"Invalid",count,name) return false end
	for i=1,count do
		local arg=select(i,...)
		local k=typeof(arg)
		if (k=="number" and not finite(arg)) or (k=="Vector3" and not finite(arg.Magnitude))
			or (k=="string" and #arg>256) then
			Guard.signal(p,"Invalid",1,name)
			return false
		end
	end
	s.action=name
	return true
end

function Guard.protect(name,fn)
	return function(p,...)
		if Guard.allow(p,name,...) then return fn(p,...) end
	end
end

-- Six printable bytes per limb. Position is relative to the recorded root.
local limbs={"Head","UpperTorso","LowerTorso"}
for _,side in {"Left","Right"} do
	for _,name in {"UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot"} do
		table.insert(limbs,side..name)
	end
end
local function pack(n,scale)
	return math.clamp(math.round(n*scale)+80,35,125)
end
local function pose(c,origin)
	local chunks={}
	for i,name in limbs do
		local part=c:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local cf=part.CFrame
			local pos=cf.Position-origin
			local a,b,d=cf:ToOrientation()
			chunks[i]=string.char(pack(pos.X,10),pack(pos.Y,10),pack(pos.Z,10),pack(a,14),pack(b,14),pack(d,14))
		else chunks[i]="!!!!!!" end
	end
	return table.concat(chunks)
end

-- Is there terrain water around this point? (Rays that start inside water don't hit it.)
local function inWater(pos)
	local region=Region3.new(pos-Vector3.new(3,4,3),pos+Vector3.new(3,2,3)):ExpandToGrid(4)
	local ok,materials=pcall(workspace.Terrain.ReadVoxels,workspace.Terrain,region,4)
	if not ok then return false end
	local size=materials.Size
	for x=1,size.X do for y=1,size.Y do for z=1,size.Z do
		if materials[x][y][z]==Enum.Material.Water then return true end
	end end end
	return false
end

-- Noclip. Is the core of the body inside a solid anchored part or solid terrain?
-- The box is smaller than the root, so brushing a wall or tree isn't "inside".
local overlap=OverlapParams.new()
overlap.RespectCanCollide=true
local function solidAt(c,cf)
	overlap.FilterDescendantsInstances={c}
	for _,part in workspace:GetPartBoundsInBox(cf,Vector3.new(1,1.4,0.5),overlap) do
		if part:IsA("BasePart") and part.Anchored and part.CanCollide and part~=workspace.Terrain then return part end
	end
	local pos=cf.Position
	local ok,materials,occupancy=pcall(workspace.Terrain.ReadVoxels,workspace.Terrain,
		Region3.new(pos-Vector3.new(0.5,0.5,0.5),pos+Vector3.new(0.5,0.5,0.5)):ExpandToGrid(4),4)
	if ok and materials.Size.X>0 then
		local m=materials[1][1][1]
		if m~=Enum.Material.Air and m~=Enum.Material.Water and occupancy[1][1][1]>0.95 then return workspace.Terrain end
	end
	return nil
end

-- Did the body pass through a solid part between two samples? Rays both ways, so a
-- start point that is already inside a wall (where a one-way ray sees nothing) still counts.
local function crossed(from,to,params)
	local delta=to-from
	if delta.Magnitude<0.5 then return nil end
	for _,ray in {{from,delta},{to,-delta}} do
		local hit=workspace:Raycast(ray[1],ray[2],params)
		if hit and hit.Instance~=workspace.Terrain and hit.Instance:IsA("BasePart") and hit.Instance.Anchored
			and hit.Instance.CanCollide and hit.Distance+0.6<delta.Magnitude then
			return hit.Instance
		end
	end
	return nil
end

local function sample(p,s,now)
	local c=p.Character
	local root=c and c:FindFirstChild("HumanoidRootPart")
	local hum=c and c:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health<=0 then s.last=nil return end
	local pos=root.Position
	if not finite(pos.Magnitude) then Guard.signal(p,"Invalid",1,"position") return end
	local dt=now-(s.time or now)
	local delta=pos-(s.last or pos)
	local flat=Vector3.new(delta.X,0,delta.Z).Magnitude
	local speed=if dt>0 then flat/dt else 0
	local state=hum:GetState().Name
	local ping=math.round(p:GetNetworkPing()*1000)
	-- The humanoid state comes from the client, so Swimming and Climbing are not
	-- exemptions any more (swim hacks just claimed Swimming). Swimming really in water
	-- is checked like walking; Climbing only skips the hover check, next to a wall.
	local exempt=now<s.grace or not s.last or dt>0.7 or ping>350 or root.Anchored
		or hum.SeatPart~=nil or state=="Dead"
	local allowed=math.max(16,hum.WalkSpeed)
	local limit=allowed*1.65+7
	local tool=inventory and inventory.getEquipped(p) or "-"
	local frame={number(now-s.joined),number(pos.X),number(pos.Y),number(pos.Z),number(speed),
		number(allowed),number(hum.Health),ping,state,s.action or "-",exempt,p:GetAttribute("InCombat")==true,tool,number(delta.Y/math.max(dt,0.001)),pose(c,pos),number(hum.HipHeight+root.Size.Y/2),hum.FloorMaterial.Name}
	Tape.sample(frame,inventory.getArmour(p))
	local frames=s.frames
	if #frames>=64 then table.remove(frames,1) end
	table.insert(frames,frame)
	s.action=nil
	local moved=false
	if not exempt and dt>0 then
		if flat>math.max(72,limit*dt*3) then
			Guard.signal(p,"Displacement",flat,"studs between samples")
			moved=setback(p,s,c,root)
		elseif speed>limit then
			Guard.signal(p,"Speed",speed,"horizontal studs/s")
		end
		-- Small, steady speed boosts: the average over the last 3 seconds. Knockback and
		-- lag spikes are short, so they barely move a 3-second average.
		local trail=s.trail or {}
		s.trail=trail
		table.insert(trail,{now,pos})
		while trail[1] and now-trail[1][1]>3 do table.remove(trail,1) end
		local first=trail[1]
		local span=now-first[1]
		if span>=2.5 then
			local d=pos-first[2]
			local avg=0
			for i=2,#trail do
				local a,b=trail[i-1][2],trail[i][2]
				avg+=Vector3.new(b.X-a.X,0,b.Z-a.Z).Magnitude
			end
			avg/=span
			local cap=allowed*(if p:GetAttribute("InCombat") then 1.35 else 1.2)+1.5
			if avg>cap and Vector3.new(d.X,0,d.Z).Magnitude>cap*span*0.8 then
				Guard.signal(p,"Speed",avg,"sustained 3s average")
			end
		end
		local params=s.params
		if not params then
			params=RaycastParams.new()
			params.RespectCanCollide=true
			s.params=params
		end
		params.FilterDescendantsInstances={c}
		-- Noclip: moved through a solid, or moved into one. Being built over while
		-- standing still only pushes you out (no signal).
		local through=delta.Magnitude<45 and crossed(s.last,pos,params)
		local inside=solidAt(c,root.CFrame)
		if through then
			Guard.signal(p,"Wall",delta.Magnitude,"passed through "..through.Name)
			if setback(p,s,c,root) then moved=true strike(p,s,"Wall") end
		elseif inside then
			if delta.Magnitude>=0.5 then Guard.signal(p,"Wall",delta.Magnitude,"inside "..inside.Name) end
			if setback(p,s,c,root) and delta.Magnitude>=0.5 then moved=true strike(p,s,"Wall") elseif s.safe then moved=true end
		end
		s.inside=inside~=nil
		-- Unsupported: nothing solid (or water) under the feet on the server, and not
		-- falling. FloorMaterial is ignored: it comes from the client, and a client-made
		-- platform (float/platform hacks) only exists there. Jumps hang for under a second.
		local climbing=state=="Climbing" and workspace:Raycast(pos,root.CFrame.LookVector*3,params)
		if delta.Y/dt>-8 and not climbing and not workspace:Raycast(pos,Vector3.new(0,-11,0),params) and not inWater(pos) then
			s.air=(s.air or 0)+dt
			if s.air>3 then Guard.signal(p,"Hover",s.air,"seconds unsupported") end
			if s.air>HOVER_SETBACK and setback(p,s,c,root) then
				moved=true
				strike(p,s,"Hover")
			end
		else s.air=0 end
	else s.air=0 s.trail=nil end
	if moved then s.time=now return end
	-- A trusted spot: standing on something, at a believable pace, not exempt.
	-- Ground is checked on the server, so a client-made platform never counts.
	if not exempt and speed<=limit and s.params and not s.inside
		and workspace:Raycast(pos,Vector3.new(0,-(hum.HipHeight+root.Size.Y/2+2.5),0),s.params) then
		s.safe=pos
	elseif exempt and (now<s.grace or root.Anchored or hum.SeatPart) then
		s.safe=nil
	end
	s.last,s.time=pos,now
end

function Guard.scene(p,frames)
	local others={}
	for player,s in sessions do
		if player~=p then
			table.insert(others,{uid=player.UserId,name=player.Name,joined=s.joined,frames=s.frames})
		end
	end
	for uid,s in departed do if uid~=p.UserId then table.insert(others,s) end end
	local ok,result=pcall(require(script.Parent.ReplayScene).capture,frames,session(p).joined,others)
	if ok then
		local attached,err=pcall(Tape.attach,result,p,frames,session(p).joined,others)
		if not attached then warn("[Review] Combat unavailable",err) end
		return result
	end
	warn("[Review] Scene unavailable",result)
end

function Guard.snapshot(p)
	local s=session(p)
	return {ledger=require(script.Parent.Ledger).history(p),losses=require(script.Parent.Restitution).evidence(p),uid=p.UserId,name=p.Name,age=p.AccountAge,seconds=math.floor(os.clock()-s.joined),
		flags=s.flags,frames=table.clone(s.frames),events=table.clone(s.events)}
end

function Guard.start(callback,onPunish)
	notify=callback
	punish=onPunish
	inventory=require(script.Parent.Inventory)
	Players.PlayerRemoving:Connect(function(p)
		local s=sessions[p]
		sessions[p]=nil
		if not s then return end
		local uid=p.UserId
		local recent={uid=uid,name=p.Name,joined=s.joined,frames=s.frames}
		departed[uid]=recent
		task.delay(17,function() if departed[uid]==recent then departed[uid]=nil end end)
	end)
	local last=0
	Run.Heartbeat:Connect(function()
		local now=os.clock()
		if now-last<0.25 then return end
		last=now
		local batch={}
		pending=batch
		for _,p in Players:GetPlayers() do sample(p,session(p),now) end
		pending=nil
		for _,args in batch do notify(table.unpack(args)) end
	end)
end
return Guard
