-- Keep evidence separate from gameplay and the compact moderation queue.
local Tape={}
local gear=setmetatable({},{__mode="k"})
local events={}
local function point(v)
	if typeof(v)~="Vector3" or not (v.Magnitude<1e7) then return nil end
	return {v.X,v.Y,v.Z}
end

function Tape.sample(frame,armour)
	local ids={}
	for _,id in armour do table.insert(ids,id) end
	table.sort(ids)
	gear[frame]=table.concat(ids,",")
end

local function remember(player,event)
	if not player then return end
	local list=events[player.UserId] or {}
	events[player.UserId]=list
	if #list>=96 then table.remove(list,1) end
	table.insert(list,event)
end

function Tape.attack(p,item,contact,from,speed)
	remember(p,{time=os.clock(),kind=if from then "Shot" else "Swing",actor=p.UserId,
		name=p.Name,item=item or "-",at=point(contact),from=point(from),speed=speed})
end

function Tape.hit(p,victim,item,at,before,after,mob)
	local damage=before-math.max(0,after)
	if not (damage>0 and damage<1e8) then return end
	local e={time=os.clock(),kind="Hit",actor=p.UserId,name=p.Name,
		target=if victim then victim.Name else mob,victim=if victim then victim.UserId else nil,
		item=item or "-",at=point(at),damage=damage,hp=math.max(0,after)}
	remember(p,e)
	remember(victim,e)
end

game:GetService("Players").PlayerRemoving:Connect(function(p)
	local uid=p.UserId
	local list=events[uid]
	task.delay(18,function() if events[uid]==list then events[uid]=nil end end)
end)

function Tape.attach(scene,p,frames,joined,others)
	if #frames==0 then return end
	local begin=joined+frames[1][1]
	local finish=joined+frames[#frames][1]
	local seen={}
	scene.fight={}
	local function add(track,uid,source,points)
		track.gear={}
		local previous
		local active={}
		for i,q in points do
			local index=if points==frames then i else q[1]
			local f=if points==frames then q else source[q[8]]
			if points~=frames then q[8]=nil end
			active[index]=true
			local code=gear[f] or ""
			if code~=previous then
				table.insert(track.gear,{index,code})
				previous=code
			end
		end
		for _,e in events[uid] or {} do
			if seen[e] or e.time<begin-0.05 or e.time>finish+0.32 then continue end
			local index=#frames
			while index>1 and joined+frames[index][1]>e.time do index-=1 end
			if not active[index] and not active[index+1] then continue end
			seen[e]=true
			local copy=table.clone(e)
			copy.time=math.clamp(e.time-begin,0,finish-begin)
			table.insert(scene.fight,copy)
		end
	end
	add(scene,p.UserId,frames,frames)
	for _,track in scene.tracks do
		local source=others[track.source].frames
		track.source=nil
		add(track,track.uid,source,track.points)
	end
	table.sort(scene.fight,function(a,b) return a.time<b.time end)
end
return Tape
