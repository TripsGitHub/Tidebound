local Shared=game.ReplicatedStorage.Shared
local release=require(Shared.UpdateNotes)
local remote=require(Shared.Remotes).ReadUpdate
local kit=require(script.Parent.UIKit)
local C=kit.Colors
local player=game.Players.LocalPlayer
local shown=false
local Log={}

local function open(onClose)
	local screen=Instance.new("ScreenGui")
	screen.Name="ChangeLog"
	screen.ResetOnSpawn=false
	screen.DisplayOrder=110
	screen.IgnoreGuiInset=true
	screen.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
	screen:SetAttribute("ShowOnTitle",true)
	local shade=Instance.new("TextButton",screen)
	shade.Name="Shade"
	shade.Size=UDim2.fromScale(1,1)
	shade.BackgroundColor3=C.edge
	shade.BackgroundTransparency=0.32
	shade.AutoButtonColor=false
	shade.Text=""
	shade.Modal=true
	local panel=kit.panel({Parent=shade,Name="Notes",AnchorPoint=Vector2.new(0.5,0.5),
		Position=UDim2.fromScale(0.5,0.51),Size=UDim2.new(0.91,0,0.84,0)})
	kit.new("UISizeConstraint",{Parent=panel,MaxSize=Vector2.new(536,488)})
	kit.title(panel,"Tidebound  v"..release.version)
	local scroll=kit.new("ScrollingFrame",{Parent=panel,Name="Updates",Position=UDim2.fromOffset(16,36),
		Size=UDim2.new(1,-32,1,-100),BackgroundTransparency=1,BorderSizePixel=0,
		ScrollBarImageColor3=C.wood,ScrollBarThickness=5,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
	kit.new("UIListLayout",{Parent=scroll,SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,8)})
	kit.label({Parent=scroll,Text=release.title,TextSize=22,Size=UDim2.new(1,-10,0,30),LayoutOrder=0})
	for i,note in release.notes do
		local row=kit.block({Parent=scroll,LayoutOrder=i,Size=UDim2.new(1,-10,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundColor3=C.card})
		kit.new("UIPadding",{Parent=row,PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12),PaddingTop=UDim.new(0,8),PaddingBottom=UDim.new(0,10)})
		kit.label({Parent=row,Text=note[1],TextColor3=C.star,TextSize=17,TextXAlignment=Enum.TextXAlignment.Left,Size=UDim2.new(1,0,0,22)})
		kit.new("TextLabel",{Parent=row,Position=UDim2.fromOffset(0,25),Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,
			BackgroundTransparency=1,Text=note[2],TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,
			TextSize=15,FontFace=kit.FontFace,TextColor3=C.text,TextStrokeColor3=C.edge,TextStrokeTransparency=0.24})
	end
	kit.button({Parent=panel,Name="Continue",Text="Continue",AnchorPoint=Vector2.new(0.5,1),Position=UDim2.new(0.5,0,1,-12),
		Size=UDim2.fromOffset(172,38),TextSize=19,BackgroundColor3=C.xp},function()
		screen:Destroy()
		onClose()
	end)
	screen.Parent=player.PlayerGui
	shown=true
	task.spawn(function()
		while player.Parent and not player:GetAttribute("DataLoaded") do task.wait(0.15) end
		if player.Parent and (player:GetAttribute("ReadUpdate") or 0)<release.number then remote:FireServer(release.number) end
	end)
end

local function pending()
	return not shown and player:GetAttribute("DataLoaded") and (player:GetAttribute("ReadUpdate") or 0)<release.number
end
function Log.title(title,replay,begin,finish)
	replay.Position=UDim2.new(0.5,-78,0.635,66)
	replay.Size=UDim2.fromOffset(150,35)
	local button=kit.button({Parent=title,Name="ChangeLog",Text="Changelog  v"..release.version,
		AnchorPoint=Vector2.new(0.5,0),Position=UDim2.new(0.5,78,0.635,66),Size=UDim2.fromOffset(142,35),
		BackgroundColor3=C.plank,TextSize=15},function()
		if begin() then open(finish) end
	end)
	task.spawn(function()
		while button.Parent and not shown do
			if title.Visible and pending() and begin() then open(finish) break end
			task.wait(0.18)
		end
	end)
end
function Log.afterSpawn()
	if shown then return end
	while player.Parent and not player:GetAttribute("DataLoaded") do task.wait(0.2) end
	if pending() then open(function() end) end
end
return Log
