local Players=game:GetService("Players")
local Teleport=game:GetService("TeleportService")
local service=game:GetService("MemoryStoreService")
local public=not game:GetService("RunService"):IsStudio() and game.PrivateServerId=="" and game.JobId~=""
local directory=public and service:GetSortedMap("ReviewServers1")
local Network={}
local function roster()
	local rows={}
	for _,p in Players:GetPlayers() do
		table.insert(rows,{name=p.Name,uid=p.UserId})
	end
	return {place=game.PlaceId,at=os.time(),rows=rows}
end
local function valid(s)
	return s and s.place==game.PlaceId and os.time()-s.at<60
end
function Network.list()
	local rows={}
	local function append(id,s)
		for _,row in s.rows do
			table.insert(rows,{uid=row.uid,name=row.name,job=id,here=id==game.JobId})
		end
	end
	append(game.JobId,roster())
	local shared=false
	if directory then
		local ok,list=pcall(directory.GetRangeAsync,directory,Enum.SortDirection.Descending,100)
		if ok then
			shared=true
			for _,entry in list do
				if entry.key~=game.JobId and valid(entry.value) then append(entry.key,entry.value) end
			end
		end
	end
	return {rows=rows,shared=shared}
end
function Network.join(p,job,uid,role)
	if not directory or type(job)~="string" or #job~=36 or job==game.JobId then return {error="Public live servers only."} end
	local ok,s=pcall(directory.GetAsync,directory,job)
	if ok and valid(s) then
		for _,v in s.rows do
			if v.uid==uid and role(p) and p.Parent then
				if p:GetAttribute("InCombat") or (p:GetAttribute("MobCombatUntil") or 0)>workspace:GetServerTimeNow() then
					return {error="Finish combat before joining another server."}
				end
				local options=Instance.new("TeleportOptions")
				options.ServerInstanceId=job
				local sent=pcall(Teleport.TeleportAsync,Teleport,game.PlaceId,{p},options)
				if sent then return {sent=true} end
				return {error="Server unavailable or full. Refresh Servers."}
			end
		end
	end
	return {error="Roster changed. Refresh Servers."}
end
if directory then
	local closing=false
	game:BindToClose(function()
		closing=true
		pcall(directory.RemoveAsync,directory,game.JobId)
	end)
	task.spawn(function()
		while not closing do
			pcall(directory.SetAsync,directory,game.JobId,roster(),60,os.time())
			task.wait(18)
		end
	end)
end
return Network
