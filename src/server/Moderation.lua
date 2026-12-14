-- Staff-only review. The server owns evidence, roles and every decision.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Http=game:GetService("HttpService")
local Guard=require(script.Parent.Guard)
local Scene=require(script.Parent.ReplayScene)
local scenes={}
local Moderation={}
local Network=require(script.Parent.StaffNetwork)
local Restitution=require(script.Parent.Restitution)
local StaffRoles=require(script.Parent.StaffRoles)
local studio=Run:IsStudio()
local store=not studio and game:GetService("MemoryStoreService"):GetSortedMap("TideboundReviewV1")
local ttl=14*86400
local cases,limits,locks={},{},{}
local reports={}
local Notify=require(game.ReplicatedStorage.Shared.Remotes).Notify
local function role(p)
	if p:GetAttribute("Admin")==true then return "Admin" end
	if StaffRoles[p.UserId]=="Moderator" then return "Moderator" end
end

local function summarize(c)
	return {id=c.id,name=c.name,uid=c.uid,kind=c.kind,status=c.status,at=c.at,peak=c.peak,priority=c.priority,confirmedBy=c.confirmedBy,overturned=c.overturned}
end

local function record(p,kind,n,peak,detail,actor)
	local c=Guard.snapshot(p)
	c.id=Http:GenerateGUID(false)
	c.at,c.kind,c.n,c.peak,c.detail=os.time(),kind,n,peak,detail
	c.server=if studio then "Studio" else game.JobId
	c.status,c.rev="Open",1
	c.priority=if kind=="Invalid" or kind=="Flood" then "Blocked" elseif c.flags>1 then "Repeated" else "Review"
	c.log={{c.at,actor or "Server","Opened"}}
	cases[c.id]=c
	scenes[c.id]=Guard.scene(p,c.frames)
	local count,oldest=0,nil
	for key,v in cases do
		count+=1
		if not oldest or v.at<cases[oldest].at then oldest=key end
	end
	if count>100 and oldest then cases[oldest]=nil scenes[oldest]=nil end
	if store then
		c.saving=true
		task.spawn(function()
			local copy=table.clone(c)
			copy.saving=nil
			if scenes[c.id] then
				local success,err=pcall(Scene.save,copy,scenes[c.id],ttl)
				if not success then warn("[Review] Scene storage unavailable",err) end
			end
			local ok,saved=pcall(store.SetAsync,store,c.id,copy,ttl,c.at)
			c.saving=nil
			if not ok or not saved then c.localOnly=true warn("[Review] Case held locally",c.id) end
		end)
	else c.localOnly=true end
	for _,staff in Players:GetPlayers() do
		if role(staff) then staff:SetAttribute("ReviewAlert",c.id) end
	end
	return c
end

-- Only allow a fixed reason and a real username. Never store raw chat.
local function bindReports()
	local chat=game:GetService("TextChatService")
	local command=Instance.new("TextChatCommand")
	command.Name="IncidentReport"
	command.PrimaryAlias="/flag"
	command.Triggered:Connect(function(source,text)
		local p=source and Players:GetPlayerByUserId(source.UserId)
		if not p then return end
		local name,reason=text:lower():match("^%S+%s+@?([%w_]+)%s+(%a+)%s*$")
		local target
		for _,other in Players:GetPlayers() do
			if other.Name:lower()==name then target=other break end
		end
		local reasons={movement=true,combat=true,items=true,other=true}
		if not target or target==p or not reasons[reason] then
			Notify:FireClient(p,"Use /flag username movement, combat, items or other","bad")
			return
		end
		if (reports[p] or 0)>os.clock() then
			Notify:FireClient(p,"Please wait before reporting again.","bad")
			return
		end
		reports[p]=os.clock()+90
		record(target,"Report",1,0,reason,p.Name.." #"..p.UserId)
		Notify:FireClient(p,"Sent to staff for review.","good")
	end)
	command.Parent=chat
end

local function queue()
	local byId={}
	local shared=false
	if store then
		local ok,rows=pcall(store.GetRangeAsync,store,Enum.SortDirection.Descending,60)
		if ok then
			shared=true
			for _,row in rows do byId[row.key]=summarize(row.value) end
		end
	end
	for id,c in cases do
		if not byId[id] and (not shared or c.localOnly or c.saving) then byId[id]=summarize(c) end
	end
	local rows={}
	for _,v in byId do table.insert(rows,v) end
	table.sort(rows,function(a,b) return a.at>b.at end)
	return {rows=rows,shared=shared}
end

local function fetch(id)
	local c=cases[id]
	if c and (c.localOnly or c.saving) then return c end
	if store then
		local ok,value=pcall(store.GetAsync,store,id)
		if ok then return value end
	end
end

local function update(c,actor,status)
	local token=Http:GenerateGUID(false)
	local function apply(old)
		if not old or old.rev~=c.rev then return nil end
		local nextCase=table.clone(old)
		nextCase.log=table.clone(old.log)
		table.insert(nextCase.log,{os.time(),actor,status})
		if #nextCase.log>24 then table.remove(nextCase.log,1) end
		if status=="Confirm" then
			nextCase.confirmedBy=if old.overturned then actor else old.confirmedBy or actor
			nextCase.overturned=false
		elseif status=="Overturn" then
			nextCase.overturned=true
		end
		nextCase.status,nextCase.rev,nextCase.token=status,old.rev+1,token
		return nextCase,old.at
	end
	local result
	if c.localOnly then result=apply(cases[c.id])
	elseif store then
		local ok,changed=pcall(store.UpdateAsync,store,c.id,apply,ttl)
		if ok then result=changed end
	end
	if result and result.token==token then
		if cases[c.id] then cases[c.id]=result end
		return result
	end
end

local verdicts={Watch=true,Dismiss=true,Confirm=true,Reopen=true,Overturn=true}
local Sanctions=require(script.Parent.Sanctions)
-- Ban lengths the desk offers. Moderators may only Warn and Kick.
local banLengths={Ban24h=86400,BanAlts24h=86400,Ban3d=3*86400,Ban7d=7*86400,Ban30d=30*86400,BanPerm=-1}
local function decide(p,c,action,revision)
	if not c or c.saving or c.rev~=revision then return {error="Case changed. Refresh before acting."} end
	local last=c.log[#c.log]
	if c.status:sub(1,8)=="Pending " and os.time()-last[1]<120 then return {error="Another action is pending."} end
	local actor=p.Name.." #"..p.UserId
	if StaffRoles[c.uid]=="Owner" and role(p)=="Moderator" then return {error="Protected account."} end
	if verdicts[action] then
		if action=="Overturn" and (role(p)~="Admin" or not c.confirmedBy) then return {error="Only admins can reverse a strike."} end
		if action=="Confirm" and (p.UserId==c.uid or c.status=="Confirm") then return {error="Cannot confirm this case."} end
		local changed=update(c,actor,action)
		if not changed then return {error="Refresh this case."} end
		if action=="Confirm" then
			local target=Players:GetPlayerByUserId(c.uid)
			if target then Notify:FireClient(target,"Strike recorded. Appeal with /appeal "..c.id.." mistake","warn") end
		end
		if action=="Confirm" and c.losses and #c.losses>0 then
			if not Restitution.approve(changed) then
				return {error="Confirmed. Award write failed. Reopen and confirm to retry."}
			end
		end
		return changed
	end
	local staffOnly=action=="Kick" or action=="Warn"
	if not (staffOnly or banLengths[action] or action=="Unban") then return {error="Unknown action."} end
	if not staffOnly and role(p)~="Admin" then return {error="Admin access required."} end
	local target=Players:GetPlayerByUserId(c.uid)
	if c.uid==p.UserId or Sanctions.protected(c.uid) then return {error="Protected account."} end
	if action~="Unban" and action~="Warn" and c.status~="Confirm" then return {error="Confirm the evidence first."} end
	if action=="Kick" and not target then return {error="Player is not in this server."} end
	local pending=update(c,actor,"Pending "..action)
	if not pending then return {error="Could not reserve case. Refresh."} end
	local reason=if c.kind=="Report" then "Reported for "..tostring(c.detail) else "Unfair play ("..tostring(c.kind)..")"
	local ok,applied,message=pcall(function()
		if action=="Kick" then return Sanctions.kick(actor,target,"Removed after staff review",c.id)
		elseif action=="Warn" then return Sanctions.warn(actor,c.uid,c.name,reason,c.id)
		elseif action=="Unban" then return Sanctions.unban(actor,c.uid,c.name,"Lifted after review of case "..c.id)
		else return Sanctions.ban(actor,c.uid,c.name,banLengths[action],reason,c.id,action=="BanAlts24h") end
	end)
	local outcome=if ok and applied then action else "Failed "..action
	local done=update(pending,actor,outcome)
	if not done then
		warn("[Review]",c.id,actor,outcome,message)
		return {error=outcome.." / log update failed. Verify before retrying."}
	end
	if not (ok and applied) then
		done=table.clone(done)
		done.error=tostring(message)
	end
	return done
end

-- Direct actions from the Admin menu's Moderation page (no case needed).
local function direct(p,uid,action,reason,length)
	if type(uid)~="number" or type(action)~="string" then return {error="Pick a player."} end
	if type(reason)~="string" then reason=nil end
	local actor=p.Name.." #"..p.UserId
	local target=Players:GetPlayerByUserId(uid)
	local name=target and target.Name
	if uid==p.UserId then return {error="Not on yourself."} end
	local ok,message
	if action=="Warn" then ok,message=Sanctions.warn(actor,uid,name,reason)
	elseif action=="Kick" then
		if not target then return {error="Player is not in this server."} end
		ok,message=Sanctions.kick(actor,target,reason)
	elseif role(p)~="Admin" then return {error="Admin access required."}
	elseif action=="Ban" then
		local seconds=Sanctions.Durations[length] or Sanctions.parseDuration(length)
		if not seconds then return {error="Pick a ban length."} end
		ok,message=Sanctions.ban(actor,uid,name,seconds,reason)
	elseif action=="Unban" then ok,message=Sanctions.unban(actor,uid,name,reason)
	else return {error="Unknown action."} end
	if not ok then return {error=message} end
	return {done=message,history=Sanctions.history(uid)}
end

local function request(p,op,key,action,rev,...)
	if not role(p) then return nil end
	if op=="Queue" then return queue() end
	if op=="Servers" then return Network.list() end
	if op=="Recent" then return {rows=Sanctions.recent()} end
	if op=="History" then
		local uid,name=key,nil
		if type(key)=="string" then uid,name=Sanctions.resolve(key) end
		if type(uid)~="number" then return {error="Player not found."} end
		local rec=table.clone(Sanctions.history(uid))
		rec.name=name or rec.name
		rec.summary=Sanctions.summary(rec)
		return rec
	end
	if op=="Sanction" then return direct(p,key,action,rev,select(1,...)) end
	if op=="Join" then return Network.join(p,key,action,role) end
	if op=="Live" then
		local list={}
		for _,v in Players:GetPlayers() do
			local s=Guard.snapshot(v)
			local f=s.frames[#s.frames]
			table.insert(list,{name=v.Name,uid=v.UserId,flags=s.flags,speed=if f then f[5] else 0})
		end
		return {rows=list}
	end
	if op=="Player" or op=="Capture" then
		if type(key)~="number" then return end
		local target=Players:GetPlayerByUserId(key)
		if not target then return {error="Player left this server."} end
		if op=="Capture" then
			return record(target,"Staff",1,0,"Manual review",p.Name)
		end
		local snapshot=Guard.snapshot(target)
		snapshot.scene=Guard.scene(target,snapshot.frames)
		snapshot.record=Sanctions.summary(Sanctions.history(target.UserId))
		return snapshot
	end
	if type(key)~="string" or #key~=36 then return end
	local c=fetch(key)
	if op=="Case" then
		if not c then return {error="Case expired or unavailable."} end
		local copy=table.clone(c)
		copy.record=Sanctions.summary(Sanctions.history(c.uid))
		return copy
	end
	if op=="Act" and type(action)=="string" and role(p) then return decide(p,c,action,rev) end
end

local function appeal()
	local lookup=Instance.new("TextChatCommand")
	lookup.Name,lookup.PrimaryAlias="ReviewStrikes","/strikes"
	lookup.Triggered:Connect(function(source)
		local p=source and Players:GetPlayerByUserId(source.UserId)
		if not p or (reports[p] or 0)>os.clock() then return end
		reports[p]=os.clock()+15
		local count=0
		for _,row in queue().rows do
			if row.uid==p.UserId and row.confirmedBy and not row.overturned then
				count+=1
				Notify:FireClient(p,row.status.."   "..row.id.."   /appeal case-id mistake","warn")
				if count>=3 then break end
			end
		end
		if count==0 then Notify:FireClient(p,"No active strikes in the recent review queue.","good") end
	end)
	lookup.Parent=game:GetService("TextChatService")
	local cmd=Instance.new("TextChatCommand")
	cmd.Name,cmd.PrimaryAlias="CaseAppeal","/appeal"
	cmd.Triggered:Connect(function(source,text)
		local p=source and Players:GetPlayerByUserId(source.UserId)
		if not p or (reports[p] or 0)>os.clock() then return end
		reports[p]=os.clock()+10
		local id,reason=text:lower():match("^%S+%s+([%x%-]+)%s+(%a+)%s*$")
		local c=id and #id==36 and fetch(id)
		if not c or c.uid~=p.UserId or c.status:sub(1,8)=="Pending " or not c.confirmedBy or c.overturned or c.status=="Appeal" or not ({lag=true,mistake=true,other=true})[reason] then
			Notify:FireClient(p,"Use /appeal case-id lag, mistake or other for your own strike.","warn")
			return
		end
		local changed=update(c,"Appeal from "..p.Name.." / "..reason,"Appeal")
		if changed then
			Notify:FireClient(p,"Appeal submitted for human review.","good")
			for _,staff in Players:GetPlayers() do if role(staff) then staff:SetAttribute("ReviewAlert","appeal"..id) end end
		end
	end)
	cmd.Parent=game:GetService("TextChatService")
end

local ops={Queue=true,Servers=true,Join=true,Live=true,Case=true,Player=true,Act=true,Capture=true,History=true,Recent=true,Sanction=true}
function Moderation.start()
	Sanctions.start()
	local remote=Instance.new("RemoteFunction")
	remote.Name="TideboundReview"
	remote.OnServerInvoke=function(p,op,...)
		if not role(p) or locks[p] then return end
		if not ops[op] then return end
		local now=os.clock()
		local limit=limits[p] or {}
		limits[p]=limit
		if now<(limit[op] or 0) then return {error="Please wait before refreshing."} end
		if type(op)~="string" or #op>12 then return end
		limit[op]=now+(if op=="Queue" or op=="Servers" or op=="Recent" then 4 elseif op=="Join" then 8 elseif op=="Capture" or op=="Sanction" then 2 else 0.3)
		locks[p]=true
		local ok,result=pcall(request,p,op,...)
		if ok and result and result.id and result.frames then
			result=table.clone(result)
			result.scene=scenes[result.id]
			if not result.scene and result.sceneChunks then
				local loaded,data=pcall(Scene.read,result)
				if loaded then result.scene=data end
			end
		end
		locks[p]=nil
		if ok then return result end
		warn("[Review] request failed",result)
		return {error="Request failed. Refresh."}
	end
	remote.Parent=game:GetService("ReplicatedStorage")
	local function setup(p)
		local function sync() p:SetAttribute("ReviewRole",role(p)) end
		p:GetAttributeChangedSignal("Admin"):Connect(sync)
		sync()
	end
	Players.PlayerAdded:Connect(setup)
	for _,p in Players:GetPlayers() do setup(p) end
	Players.PlayerRemoving:Connect(function(p) limits[p],locks[p],reports[p]=nil,nil,nil end)
	-- Blatant cheating (Guard strikes): open a case and kick or ban by the ladder.
	Guard.start(record,function(p,kinds,n)
		if not p.Parent or Sanctions.protected(p.UserId) then return end
		local step=Sanctions.nextAuto(p.UserId)
		local action=if step==0 then "kick" elseif step==-1 then "permanent ban" else Sanctions.describe(step).." ban"
		local c=record(p,"Auto",n,0,kinds.." / "..action,"Anticheat")
		local ok,message=Sanctions.auto(p,kinds,c.id,step)
		if not ok then warn("[Anticheat]",p.Name,message) end
	end)
	bindReports()
	appeal()
end
return Moderation
