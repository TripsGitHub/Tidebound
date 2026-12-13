-- Shared clock for the HUD and every overhead XP badge.
local player = game:GetService("Players").LocalPlayer
local tween = game:GetService("TweenService")
local remotes = require(game.ReplicatedStorage.Shared.Remotes)
local signal = Instance.new("BindableEvent")
local Boost = {changed = signal.Event}
local gold = Color3.fromRGB(255,218,116)
local ink = Color3.fromRGB(33,42,56)

local function remaining()
	return math.max(0,(workspace:GetAttribute("DoubleXpUntil") or 0)-workspace:GetServerTimeNow())
end

function Boost.multiplier(plr)
	local x = if remaining()>0 then 2 else 1
	if plr:GetAttribute("Pass_double_xp") then x *= 2 end
	return if x > 1 then x else 0
end

local function card(parent, size)
	local box = Instance.new("Frame")
	box.Size = size
	box.BackgroundColor3 = ink
	box.BorderSizePixel = 0
	box.Parent = parent
	Instance.new("UICorner",box).CornerRadius = UDim.new(0,8)
	local rim = Instance.new("UIStroke",box)
	rim.Color, rim.Thickness = gold, 2
	return box
end

local function words(box, value, color, y, height)
	local label = Instance.new("TextLabel")
	label.Font = Enum.Font.GothamBold
	label.Position = UDim2.new(0,5,y,0)
	label.Size = UDim2.new(1,-10,height,0)
	label.BackgroundTransparency = 1
	label.Text, label.TextColor3, label.TextScaled = value,color,true
	label.Parent = box
	return label
end

local notice
remotes.WorldEvent.OnClientEvent:Connect(function(message,kind)
	if kind ~= "double_xp" then return end
	if notice then notice:Destroy() end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ServerBoost"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 110
	gui:SetAttribute("ShowOnTitle",true)
	gui.Parent = player.PlayerGui
	notice = gui
	local box = card(gui,UDim2.new(0.86,0,0,72))
	Instance.new("UISizeConstraint",box).MaxSize = Vector2.new(480,72)
	box.AnchorPoint = Vector2.new(0.5,0)
	box.Position = UDim2.fromScale(0.5,0.10)
	words(box,"SERVER BOOST   /   2x XP",gold,0.12,0.29)
	words(box,message,Color3.new(1,1,1),0.5,0.32)
	local scale = Instance.new("UIScale",box)
	scale.Scale = 0.3
	tween:Create(scale,TweenInfo.new(0.42,Enum.EasingStyle.Back),{Scale=1}):Play()
	task.delay(4.8,function()
		if not gui.Parent then return end
		tween:Create(box,TweenInfo.new(0.35,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{Position=UDim2.new(0.5,0,0,-110)}):Play()
		game:GetService("Debris"):AddItem(gui,0.4)
	end)
end)

function Boost.attach(row,refresh)
	local box = card(row,UDim2.fromOffset(69,28))
	box.Name = "XPBoost"
	box.LayoutOrder = -1
	local title = words(box,"",gold,0.02,0.55)
	local timer = words(box,"",Color3.new(1,1,1),0.55,0.41)
	local function update()
		local x = Boost.multiplier(player)
		box.Visible = x > 0
		title.Text = x.."x XP"
		local seconds = math.ceil(remaining())
		timer.Text = if seconds > 0 then string.format("%d:%02d",math.floor(seconds/60),seconds%60) else "PASS"
	end
	local function changed()
		update()
		refresh()
	end
	signal.Event:Connect(changed)
	player:GetAttributeChangedSignal("Pass_double_xp"):Connect(changed)
	task.spawn(function()
		while row.Parent do
			update()
			task.wait(1)
		end
	end)
end

local function reschedule()
	local deadline = workspace:GetAttribute("DoubleXpUntil")
	signal:Fire()
	if remaining()>0 then
		task.delay(remaining()+0.05,function()
			if deadline == workspace:GetAttribute("DoubleXpUntil") then reschedule() end
		end)
	end
end
workspace:GetAttributeChangedSignal("DoubleXpUntil"):Connect(reschedule)
reschedule()
return Boost
