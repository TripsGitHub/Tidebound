-- Staff view. All access and actions are independently authorized by the server.
local Players=game:GetService("Players")
local player=Players.LocalPlayer
local input=game:GetService("UserInputService")
local run=game:GetService("RunService")
local remote=game.ReplicatedStorage:WaitForChild("TideboundReview")
local gui=Instance.new("ScreenGui")
gui.Name="CaseDesk"
gui.ResetOnSpawn=false
gui.DisplayOrder=30
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.Parent=player:WaitForChild("PlayerGui")
local kit=require(script.Parent.UIKit)
local C=kit.Colors
local ink,panel,plank,sand,gold,leaf,red=C.barBack,C.panelDark,C.plank,C.text,C.star,C.xp,C.bad
local Ghost=require(script.Parent.GhostReplay)
local Fight=require(script.Parent.FightReplay)
local function box(parent,name,x,y,w,h,color,label,callback)
	local props={Parent=parent,Name=name,Size=UDim2.fromOffset(w,h),Position=UDim2.fromOffset(x,y)}
	if label~=nil then
		props.Text=label
		props.TextSize=16
		props.TextTruncate=Enum.TextTruncate.AtEnd
		if callback then
			props.BackgroundColor3=if color==plank then C.button else color
			return kit.button(props,callback)
		end
		props.TextXAlignment=Enum.TextXAlignment.Left
		return kit.label(props)
	end
	local o=Instance.new("Frame")
	o.Name=name
	o.Size=UDim2.fromOffset(w,h)
	o.Position=UDim2.fromOffset(x,y)
	o.BorderSizePixel=0
	o.BackgroundColor3=color or ink
	o.BackgroundTransparency=if color then 0 else 1
	if color and h>8 then Instance.new("UICorner",o).CornerRadius=UDim.new(0,6) end
	o.Parent=parent
	return o
end
local function label(parent,name,x,y,w,text)
	return box(parent,name,x,y,w,23,nil,text)
end
local window=kit.panel({Parent=gui,Name="Desk",Size=UDim2.fromOffset(910,562)})
window.AnchorPoint=Vector2.new(0.5,0.5)
window.Position=UDim2.fromScale(0.5,0.5)
window.Visible=false
window.Active=true
local scale=Instance.new("UIScale",window)
local mini=false
local function fit()
	local v=workspace.CurrentCamera.ViewportSize
	scale.Scale=math.min(1,(v.X-16)/910,(v.Y-54)/562)*(if mini then 0.68 else 1)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()
kit.title(window,"Review")
local handle=box(window,"DragBar",10,-14,773,58,nil)
handle.ZIndex=4
local notice=label(handle,"Status",6,37,752,"Drag the title to move")
local drag,start,center
handle.Active=true
handle.InputBegan:Connect(function(a)
	if a.UserInputType==Enum.UserInputType.MouseButton1 or a.UserInputType==Enum.UserInputType.Touch then
		drag,start,center=a,a.Position,window.AbsolutePosition+window.AbsoluteSize/2
	end
end)
input.InputEnded:Connect(function(a) if a==drag then drag=nil end end)
input.InputChanged:Connect(function(a)
	if not drag or not window.Visible then return end
	if a~=drag and (drag.UserInputType~=Enum.UserInputType.MouseButton1 or a.UserInputType~=Enum.UserInputType.MouseMovement) then return end
	local delta=a.Position-start
	local v=gui.AbsoluteSize
	local half=window.AbsoluteSize/2
	window.Position=UDim2.fromOffset(math.clamp(center.X+delta.X,half.X,math.max(half.X,v.X-half.X)),math.clamp(center.Y+delta.Y,half.Y,math.max(half.Y,v.Y-half.Y)))
end)
box(window,"Size",793,8,52,32,plank,"Size",function()
	mini=not mini
	fit()
	if not mini then window.Position=UDim2.fromScale(0.5,0.5) end
end)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() window.Position=UDim2.fromScale(0.5,0.5) fit() end)
local list=Instance.new("ScrollingFrame")
list.Size=UDim2.fromOffset(244,447)
list.Position=UDim2.fromOffset(14,97)
list.BackgroundTransparency=1
list.BorderSizePixel=0
list.ScrollBarThickness=5
list.ScrollBarImageColor3=C.wood
list.Parent=window
local detail=kit.block({Parent=window,Name="Detail",Position=UDim2.fromOffset(270,48),Size=UDim2.fromOffset(626,498),BackgroundColor3=panel})
local tabs={}
local page="Queue"
local previous,updated=nil,-10
local search=Instance.new("TextBox")
search.Name="Search"
search.Position=UDim2.fromOffset(14,130)
search.Size=UDim2.fromOffset(234,29)
search.PlaceholderText="Name, ID, flag or status"
search.Text=""
search.TextSize=14
search.FontFace=kit.FontFace
search.PlaceholderColor3=C.rim
search.TextColor3=sand
search.BackgroundColor3=C.cardDark
search.ClearTextOnFocus=false
search.Parent=window
Instance.new("UICorner",search).CornerRadius=UDim.new(0,5)
list.Position=UDim2.fromOffset(14,130)
list.Position=UDim2.fromOffset(12,166)
list.Size=UDim2.fromOffset(248,381)
local function filter()
	local y=0
	for _,b in list:GetChildren() do
		local terms=b:GetAttribute("Search")
		if terms then
			b.Visible=terms:find(search.Text:lower(),1,true)~=nil
			if b.Visible then b.Position=UDim2.fromOffset(3,y+3) y+=60 end
		end
	end
	list.CanvasPosition=Vector2.zero
	list.CanvasSize=UDim2.fromOffset(0,y)
end
search:GetPropertyChangedSignal("Text"):Connect(filter)
local load,show
local busy=false
local playback,watching
local function stopWatch()
	if watching then
		local own=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if own then workspace.CurrentCamera.CameraSubject=own end
		watching=nil
	end
end
local function ask(...)
	if busy then return end
	busy=true
	local ok,response=pcall(remote.InvokeServer,remote,...)
	busy=false
	if not ok or not response or response.error then
		notice.Text=if ok and response then response.error else "Review unavailable"
		return
	end
	return response
end

local function replay(c)
	local frames=c.frames
	local n=#frames
	if n==0 then label(detail,"Empty",16,112,570,"No movement recorded yet.") return end
	local plot=box(detail,"Track",16,88,342,196,ink)
	local left,right,top,bottom=math.huge,-math.huge,math.huge,-math.huge
	for _,f in frames do
		left,right=math.min(left,f[2]),math.max(right,f[2])
		top,bottom=math.min(top,f[4]),math.max(bottom,f[4])
	end
	local k=math.min(310/math.max(12,right-left),166/math.max(12,bottom-top))
	local function coords(f)
		return 171+(f[2]-(left+right)/2)*k,98+(f[4]-(top+bottom)/2)*k
	end
	for _,f in frames do
		local x,y=coords(f)
		local color=if f[11] then plank elseif f[5]>math.max(f[6],16)*1.65+7 then red else leaf
		box(plot,"Sample",x-2,y-2,5,5,color)
	end
	label(plot,"Scale",10,2,314,"NORTH     /     "..math.ceil(310/k).." studs across").TextColor3=gold
	local cursor=box(plot,"Marker",0,0,11,11,gold)
	local stats={}
	for i=1,7 do stats[i]=label(detail,"Stat"..i,372,88+27*(i-1),242,"") end
	local track=box(detail,"Timeline",16,298,342,14,ink)
	local progress=box(track,"Elapsed",0,0,1,14,gold)
	local render,viewport
	if frames[1][15] then
		local control
		render,viewport,control=Ghost.new(plot,frames,c.scene,c.name,c.uid)
		local controls=box(detail,"Camera",21,253,332,28,nil)
		controls.ZIndex=3
		local focus,above,hide
		local function identify(name,present,gear)
			focus.Text=if present then name else name.." (away)"
			if gear and present then focus:SetAttribute("Gear",gear) end
		end
		focus=box(controls,"Focus",0,0,155,26,plank,c.name,function()
			identify(control("Focus"))
		end)
		focus.Visible=c.scene~=nil and (#c.scene.tracks>0 or c.scene.gear~=nil)
		local info=label(detail,"Loadout",23,121,325,"")
		info.ZIndex=5
		info.BackgroundTransparency=0.1
		info.BackgroundColor3=C.cardDark
		info.Size=UDim2.fromOffset(325,65)
		info.TextWrapped=true
		info.Visible=false
		focus.MouseEnter:Connect(function() info.Visible=true end)
		focus.MouseLeave:Connect(function() info.Visible=false end)
		focus:GetAttributeChangedSignal("Gear"):Connect(function() info.Text=focus:GetAttribute("Gear") end)
		above=box(controls,"Angle",162,0,75,26,plank,"Above",function()
			control(above.Text)
			above.Text=if above.Text=="Above" then "Orbit" else "Above"
		end)
		if c.scene then
			hide=box(controls,"Scenery",244,0,88,26,plank,"Hide land",function()
				control("Scenery")
				hide.Text=if hide.Text=="Hide land" then "Show land" else "Hide land"
			end)
		end
		local animate=render
		render=function(i,t) identify(animate(i,t)) end
		local caption=label(detail,"Coverage",24,93,234,if c.scene then
			(#c.scene.tracks.." nearby"..(if c.scene.partial then "   •   Partial scene" else "   •   Scene at capture")) else "Movement only")
		caption.ZIndex=3
		local switch
		switch=box(detail,"ViewMode",270,93,82,25,plank,"Map",function()
			viewport.Visible=not viewport.Visible
			controls.Visible=viewport.Visible
			caption.Visible=viewport.Visible
			switch.Text=if viewport.Visible then "Map" else "3D"
		end)
		switch.ZIndex=4
	end
	local duration=frames[n][1]-frames[1][1]
	for _,e in (c.scene and c.scene.fight) or {} do
		local tickMark=box(track,"Event",0,0,3,14,if e.kind=="Hit" then red else sand)
		tickMark.Position=UDim2.fromScale(e.time/math.max(duration,0.001),0)
		tickMark.ZIndex=2
	end
	local function draw(i,alpha)
		local f=frames[i]
		if render then render(i,alpha or 0) end
		local x,y=coords(f)
		cursor.Position=UDim2.fromOffset(x-5,y-5)
		local elapsed=f[1]-frames[1][1]+(alpha or 0)*((frames[i+1] or f)[1]-f[1])
		progress.Size=UDim2.fromScale(elapsed/math.max(duration,0.001),1)
		stats[1].Text=string.format("%.1f s   /   %s",f[1]-frames[n][1],f[9])
		stats[2].Text=string.format("%.1f studs/s   •   walk %.1f",f[5],f[6])
		stats[3].Text=string.format("XYZ   %.1f   %.1f   %.1f",f[2],f[3],f[4])
		stats[4].Text=string.format("%.0f HP   •   %d ms ping",f[7],f[8])
		stats[5].Text=(f[13] or "-").."   /   "..f[10]
		stats[6].Text=if f[11] then "Movement exempt" elseif f[12] then "In combat" else "On foot"
		stats[7].Text=string.format("%d/%d   •   vertical %.1f/s",i,n,f[14] or 0)
	end
	local start=0
	local index=n
	local playing=false
	local play
	local function pause()
		playing=false
		play.Text="Replay"
	end
	play=box(detail,"Replay",372,292,110,30,leaf,"Replay",function()
		if playing then pause() else
			if index==n then index=1 end
			start=os.clock()-(frames[index][1]-frames[1][1])
			playing=true
			play.Text="Pause"
		end
	end)
	local function seek(pos)
		pause()
		local fraction=math.clamp((pos-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
		index=math.round(fraction*(n-1))+1
		draw(index)
	end
	track.Active=true
	track.InputBegan:Connect(function(a)
		if a.UserInputType==Enum.UserInputType.MouseButton1 or a.UserInputType==Enum.UserInputType.Touch then seek(a.Position.X) end
	end)
	for _,dir in {-1,1} do
		box(detail,"Step"..dir,if dir<0 then 490 else 552,292,56,30,plank,if dir<0 then "<" else ">",function()
			pause()
			index=math.clamp(index+dir,1,n)
			draw(index)
		end)
	end
	draw(index)
	playback=run.Heartbeat:Connect(function()
		if not playing then return end
		local time=os.clock()-start+frames[1][1]
		index=1
		while index<n and frames[index+1][1]<=time do index+=1 end
		local a=frames[index][1]
		local b=frames[index+1] and frames[index+1][1] or a+1
		draw(index,math.clamp((time-a)/math.max(0.01,b-a),0,1))
		if index==n then pause() end
	end)
	return function(time)
		pause()
		index=1
		while index<n and frames[index+1][1]-frames[1][1]<=time do index+=1 end
		local f=frames[index]
		draw(index,math.clamp((time-(f[1]-frames[1][1]))/math.max(0.001,(frames[index+1] or f)[1]-f[1]),0,1))
	end
end

local function clear()
	stopWatch()
	if playback then playback:Disconnect() playback=nil end
	detail:ClearAllChildren()
end
local function when(t)
	return os.date("!%m/%d %H:%M",t).." UTC"
end
show=function(c)
	if not c or not window.Visible then return end
	clear()
	local id=c.id
	if c.job and not c.here then
		label(detail,"Remote",20,20,588,c.name.."   /   #"..c.uid)
		label(detail,"Server",20,55,588,"Public server   "..c.job)
		label(detail,"Info",20,92,588,"Join their server to inspect live movement or spectate.")
		local armed=0
		box(detail,"Join",20,130,230,42,leaf,"Join player’s server",function()
			if os.clock()>armed then armed=os.clock()+5 notice.Text="Press again to travel to "..c.name.."’s server" return end
			armed=0
			if ask("Join",c.job,c.uid) then notice.Text="Joining server..." end
		end)
		return
	end
	label(detail,"Player",16,9,595,c.name.."    #"..c.uid.."    /    "..c.age.." days old    /    "..c.seconds.."s in session"..(if c.record then "    /    "..c.record else "")).TextColor3=gold
	label(detail,"Signal",16,34,595,if id then string.format("%s   •   %s   •   %d observations   •   peak %s   •   %s",c.status,c.kind,c.n,c.peak,c.detail) else "Live snapshot   /   "..c.flags.." flags this session")
	label(detail,"Origin",16,57,595,if id then when(c.at).."   /   "..c.server else "Select the player again to refresh their last 16 seconds.")
	local jump=replay(c)
	local history=Instance.new("ScrollingFrame")
	history.Name="History"
	history.BackgroundTransparency=1
	history.BorderSizePixel=0
	history.ScrollBarThickness=4
	history.Size=UDim2.fromOffset(596,70)
	history.Position=UDim2.fromOffset(16,329)
	history.Parent=detail
	local lines=0
	local function row(text)
		label(history,"Entry",0,lines*23,586,text)
		lines+=1
	end
	if jump and c.scene and c.scene.fight then
		for i=#c.scene.fight,1,-1 do
			local e=c.scene.fight[i]
			local entry=Instance.new("TextButton",history)
			entry.Name="CombatEvent"
			entry.BackgroundTransparency=1
			entry.Position=UDim2.fromOffset(0,lines*23)
			entry.Size=UDim2.fromOffset(585,23)
			entry.TextXAlignment=Enum.TextXAlignment.Left
			entry.FontFace=kit.FontFace
			entry.TextSize=14
			entry.TextColor3=if e.damage then gold else sand
			entry.TextStrokeTransparency=0.25
			entry.TextTruncate=Enum.TextTruncate.AtEnd
			entry.Text=string.format("%.2fs   %s",e.time,Fight.describe(e))
			entry.Activated:Connect(function() jump(e.time) end)
			lines+=1
		end
	end
	if id then
		row("Case   "..id)
		for i=#c.log,1,-1 do
			local a=c.log[i]
			row(when(a[1]).."   "..a[2].."   /   "..a[3])
		end
	end
	for i=#c.events,1,-1 do
		local e=c.events[i]
		row(when(e[1]).."   "..e[2].."   "..e[3].."   "..e[4])
	end
	for _,loss in c.losses or {} do row("Verified loot from #"..loss.uid.."   /   "..loss.item.."   /   25 Shells") end
	for i=#(c.ledger or {}),1,-1 do
		local l=c.ledger[i]
		row(when(l[1]).."   "..l[2].."   "..l[3].."   "..string.format("%+d",l[4]).."   /   balance "..l[5])
	end
	history.CanvasSize=UDim2.fromOffset(0,lines*23)
	if c.confirmedBy and not c.overturned and player:GetAttribute("ReviewRole")=="Admin" then
		local armed=0
		box(detail,"Overturn",470,50,136,30,red,"Reverse strike",function()
			if os.clock()>armed then armed=os.clock()+5 notice.Text="Press again to reverse strike. Unban separately." return end
			show(ask("Act",id,"Overturn",c.rev))
		end)
	end
	box(detail,"WatchLive",16,410,135,32,plank,"Spectate",function()
		if watching then stopWatch() notice.Text="Camera restored" return end
		local target=Players:GetPlayerByUserId(c.uid)
		local hum=target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			watching=target
			workspace.CurrentCamera.CameraSubject=hum
			notice.Text="Watching "..c.name.."   /   select Spectate again to return"
		else notice.Text="Player unavailable in this server" end
	end)
	if not id then
		box(detail,"Capture",160,410,176,32,leaf,"Save evidence",function() show(ask("Capture",c.uid)) end)
		return
	end
	local confirmed,expiry
	local function act(name,caption,x,y,w,danger)
		box(detail,name,x,y,w,32,if danger then red else plank,caption,function()
			if danger and (confirmed~=name or os.clock()>expiry) then
				confirmed,expiry=name,os.clock()+5
				notice.Text="Press again within 5s   /   "..caption.."   /   "..c.name
				if name=="Confirm" and #(c.losses or {})>0 then
					notice.Text="Confirm strike and reimburse verified losses up to "..(#c.losses*25).." Shells? Press again."
				end
				return
			end
			confirmed=nil
			local result=ask("Act",id,name,c.rev)
			if result then previous=nil notice.Text=result.name.."   /   "..result.status.."   /   Refresh to update queue" show(result) end
		end)
	end
	act("Watch","Watch",160,410,95)
	act("Dismiss","Dismiss",263,410,102)
	act("Confirm","Confirm",373,410,106,true)
	act("Reopen","Reopen",487,410,121)
	act("Warn","Warn",16,451,70,true)
	act("Kick","Kick",92,451,70,true)
	if player:GetAttribute("ReviewRole")=="Admin" then
		act("Ban24h","24h",168,451,70,true)
		act("Ban7d","7d",244,451,60,true)
		act("Ban30d","30d",310,451,64,true)
		act("BanPerm","Perm",380,451,70,true)
		act("BanAlts24h","24h+alts",456,451,70,true)
		act("Unban","Unban",532,451,78,true)
	end
end

load=function(mode)
	local shared=mode=="Stats" or mode=="Queue"
	local result
	if shared and previous and os.clock()-updated<4 then
		result=previous
	else
		result=ask(if mode=="Stats" then "Queue" else mode)
		if result and shared then previous,updated=result,os.clock() end
	end
	if not result or not window.Visible then return end
	page=mode
	for name,b in tabs do b.BackgroundColor3=if name==mode then C.plank else C.button end
	list:ClearAllChildren()
	list.CanvasPosition=Vector2.zero
	notice.Text=if mode=="Live" then "Live server   /   select a player to inspect" elseif result.shared then "Recent cases   /   14 day retention" else "Local cases only   /   Studio or storage offline"
	if mode=="Servers" then notice.Text=if result.shared then "Public servers   /   select a player" else "Current server only   /   public roster unavailable" end
	if mode=="Stats" then
		clear()
		local strikes,stats={},{}
		local total,confirmed,reversed,appeals=0,0,0,0
		for _,c in result.rows do
			total+=1
			if c.status=="Appeal" then appeals+=1 end
			if c.confirmedBy then
				confirmed+=1
				local v=stats[c.confirmedBy] or {0,0}
				stats[c.confirmedBy]=v
				v[1]+=1
				if c.overturned then
					reversed+=1
					v[2]+=1
				else
					strikes[c.name]=(strikes[c.name] or 0)+1
				end
			end
		end
		notice.Text="Recent cases   /   reversals are a proxy for false positives"
		label(detail,"Metrics",16,15,594,string.format("%d cases   /   %d confirmed   /   %d reversed   /   %d appeals",total,confirmed,reversed,appeals))
		local rows=Instance.new("ScrollingFrame",detail)
		rows.Position,rows.Size=UDim2.fromOffset(16,52),UDim2.fromOffset(594,420)
		rows.BackgroundTransparency,rows.ScrollBarThickness=1,5
		local y=0
		local function line(t) label(rows,"Metric",0,y,575,t) y+=28 end
		line("Moderator    /    Confirmed    /    Reversed    /    Reversal rate")
		for who,v in stats do line(string.format("%s    /    %d    /    %d    /    %.1f%%",who,v[1],v[2],100*v[2]/v[1])) end
		line("Active strikes by player")
		for who,n in strikes do line(who.."    /    "..n) end
		rows.CanvasSize=UDim2.fromOffset(0,y)
	end
	for i,item in result.rows do
		local text=if item.id then item.name.."   /   "..item.kind.."\n"..item.status.."   •   "..when(item.at)
			elseif item.job then item.name.."\n"..(if item.here then "This server" else "Server "..item.job:sub(1,8)) else item.name.."\n"..item.speed.." studs/s   •   "..item.flags.." flags"
		local b=box(list,"Row"..i,0,(i-1)*58,234,52,if item.status=="Open" then C.plank else C.card,text,function()
			if item.job and not item.here then show(item) else show(ask(if item.id then "Case" else "Player",item.id or item.uid)) end
		end)
		b.TextSize=15
		b:SetAttribute("Search",(text.." "..item.uid.." "..(item.id or "")):lower())
	end
	if #result.rows==0 then label(list,"Empty",8,8,220,"No cases yet") end
	filter()
end
for i,mode in {"Queue","Live","Servers","Stats"} do
	local b=box(window,mode,14+(i-1)%2*123,48+math.floor((i-1)/2)*41,116,34,plank,if i==1 then "Cases" else mode,function() load(mode) end)
	b.TextSize=18
	tabs[mode]=b
end
search.Size=UDim2.fromOffset(163,29)
local refresh=box(window,"Refresh",184,130,70,29,plank,"Refresh",function() load(page) end)
refresh.TextSize=13
local access=false
local function toggle()
	if not player:GetAttribute("ReviewRole") then return end
	window.Visible=not window.Visible
	if window.Visible then
		if not access then window.Visible=false return end
		clear()
		kit.title(detail,"Case review",64)
		label(detail,"Hint",48,114,536,"Choose a case or select a player from Live.").TextSize=21
		label(detail,"Info",48,156,536,"Drag to orbit. Scroll to zoom. Click a name to follow the next player.")
		label(detail,"Help",48,188,536,"Check ping, travel and knockback before confirming a strike.")
		load(page)
	else clear() end
end
local open=Instance.new("BindableEvent")
open.Name="Open"
open.Event:Connect(toggle)
open.Parent=gui
kit.closeButton({Parent=window,Name="Close",Position=UDim2.fromOffset(854,8),Size=UDim2.fromOffset(40,32)},toggle)
local function visible()
	access=player:GetAttribute("ReviewRole")~=nil and player:GetAttribute("Playing")==true and not player.PlayerGui:FindFirstChild("Loading")
	if not access then window.Visible=false clear() end
end
player:GetAttributeChangedSignal("ReviewRole"):Connect(visible)
player:GetAttributeChangedSignal("Playing"):Connect(visible)
player.PlayerGui.ChildRemoved:Connect(function(c) if c.Name=="Loading" then visible() end end)
input.InputBegan:Connect(function(a,used)
	if not used and a.KeyCode==Enum.KeyCode.F6 and access then toggle() end
end)
visible()
