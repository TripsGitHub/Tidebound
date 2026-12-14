-- Only gear actually debited at death and then picked up by the PvP killer qualifies.
local R={}
local studio=game:GetService("RunService"):IsStudio()
local data=not studio and game:GetService("DataStoreService"):GetDataStore("ReviewAwards1")
local channel=game:GetService("MessagingService")
local players=game:GetService("Players")
local guid=game:GetService("HttpService")
local pending=setmetatable({},{__mode="k"})
local losses=setmetatable({},{__mode="k"})
local receipts=setmetatable({},{__mode="k"})
local test={}
local topic="ReviewAward1"
local lifetime=30*86400
function R.track(victim,killer,models)
	if not killer or victim==killer then return end
	for _,model in models do
		pending[model]={uid=victim.UserId,killer=killer.UserId,id=guid:GenerateGUID(false),item=model:GetAttribute("ItemId")}
	end
end
function R.pickup(p,model)
	local info=pending[model]
	pending[model]=nil
	if info and info.killer==p.UserId then
		local list=losses[p] or {}
		losses[p]=list
		info.at=os.time()
		table.insert(list,info)
		if #list>12 then table.remove(list,1) end
	end
end
function R.evidence(p)
	local out={}
	local list=losses[p] or {}
	for i=#list,1,-1 do
		if os.time()-list[i].at<=120 then table.insert(out,list[i]) end
		if #out==4 then break end
	end
	return out
end
function R.export(p)
	return table.clone(receipts[p] or {})
end
local function deliver(p)
	local seen=receipts[p]
	if not seen then return end
	local key=tostring(p.UserId)
	local inbox=test[key]
	if data then
		local ok,found=pcall(data.GetAsync,data,key)
		if not ok then return end
		inbox=found
	end
	if not p.Parent or receipts[p]~=seen then return end
	for id,award in inbox or {} do
		if not seen[id] and os.time()-award.at<lifetime then
			seen[id]=os.time()
			p:SetAttribute("Shells",(p:GetAttribute("Shells") or 0)+award.amount)
			require(game.ReplicatedStorage.Shared.Remotes).Notify:FireClient(p,"Staff restored "..award.amount.." Shells for verified gear loss.","good")
		end
	end
end
function R.load(p,saved)
	local seen={}
	for id,at in saved or {} do
		if os.time()-at<lifetime+86400 then seen[id]=at end
	end
	receipts[p]=seen
	task.spawn(deliver,p)
end
function R.approve(c)
	local byVictim={}
	for _,loss in c.losses or {} do
		if loss.killer==c.uid and loss.uid~=c.uid and os.time()-loss.at<14*86400 then
			byVictim[loss.uid]=byVictim[loss.uid] or {}
			table.insert(byVictim[loss.uid],loss)
		end
	end
	for uid,list in byVictim do
		local key=tostring(uid)
		local function apply(old)
			local inbox=old or {}
			for id,award in inbox do if os.time()-award.at>=lifetime then inbox[id]=nil end end
			for _,loss in list do
				inbox[loss.id]=inbox[loss.id] or {at=os.time(),amount=25,caseId=c.id}
			end
			return inbox
		end
		if data then
			local ok=pcall(data.UpdateAsync,data,key,apply)
			if not ok then return false end
			task.spawn(pcall,channel.PublishAsync,channel,topic,uid)
		else test[key]=apply(test[key]) end
		local victim=players:GetPlayerByUserId(uid)
		if victim then task.delay(6,deliver,victim) end
	end
	return true
end
if data then
	task.spawn(function()
		pcall(channel.SubscribeAsync,channel,topic,function(msg)
			local p=players:GetPlayerByUserId(msg.Data)
			if p then task.delay(6,deliver,p) end
		end)
	end)
end
return R
