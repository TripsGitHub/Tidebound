-- Server-confirmed shop rewards: queued reveal cards, icon bursts and clear benefits.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Catalog = require(Shared.Store)
local ShopIcons = require(Shared.ShopIcons)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local Audio = require(script.Parent.Audio)
local C = UIKit.Colors
local Feedback = {}
local queue, running, gui = {}, false, nil

local BENEFITS = {
	starter_pack = "+2,500 Shells and a Lucky Crate in your bag",
	double_shells = "2x earned Shells is now active",
	double_xp = "2x earned XP is now active",
	double_bag = "Your carrying capacity is now doubled",
	island_selector = "Choose your shore the next time you respawn",
	event_meteors = "A Meteor Shower has started for this server",
	event_eruption = "An Eruption has started on Ember Isle",
	event_double_xp = "+15 minutes of 2x XP for everyone in this server",
}

local function tween(object, duration, properties, style)
	local animation = TweenService:Create(object, TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties)
	animation:Play()
	return animation
end

local function reveal(info)
	local entry = Catalog.find(info.id)
	if not entry then return end
	local root = UIKit.new("Frame", { Parent = gui, Name = "PurchaseReward", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromOffset(420, 186), BackgroundTransparency = 1 })
	local fit = UIKit.new("UIScale", { Parent = root })
	local function resize()
		fit.Scale = math.min(1, gui.AbsoluteSize.X / 460, gui.AbsoluteSize.Y / 300)
	end
	resize()
	local connection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	local card = UIKit.panel({ Parent = root, Name = "RewardCard", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.04 })
	local pop = UIKit.new("UIScale", { Parent = card, Scale = 0.8 })
	tween(pop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	UIKit.new("UIStroke", { Parent = card, Color = C.gold, Thickness = 2 })
	local art = UIKit.block({ Parent = card, Name = "RewardIcon", Position = UDim2.fromOffset(16, 38), Size = UDim2.fromOffset(88, 88), BackgroundColor3 = C.cardDark })
	if ShopIcons[info.id] then
		UIKit.new("ImageLabel", { Parent = art, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = ShopIcons[info.id], ScaleType = Enum.ScaleType.Fit }, { UIKit.corner(6) })
	else
		Icons.make(entry.icon or entry.item, art, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05))
	end
	local function label(value, y, height, size, color)
		return UIKit.label({ Parent = card, Position = UDim2.fromOffset(118, y), Size = UDim2.fromOffset(284, height), Text = value, TextSize = size, TextScaled = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color or C.text })
	end
	local testing = Players.LocalPlayer:GetAttribute("StudioShopTest")
	label(if testing then "TEST PURCHASE COMPLETE" else "PURCHASE COMPLETE", 12, 20, 11, C.gold)
	label(entry.name, 36, 48, 22)
	label(BENEFITS[info.id] or "Added to your bag. Open it from your inventory.", 86, 48, 14)
	label(if entry.pass ~= nil then "UNLOCKED" elseif entry.item then "DELIVERED" else "EVENT ACTIVE", 141, 22, 13, C.good)
	-- A short, bounded burst; all particles belong to this card and are cleaned up.
	for i = 1, 12 do
		local angle = i / 12 * math.pi * 2
		local spark = UIKit.new("Frame", { Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(60, 82), Size = UDim2.fromOffset(6, 6), Rotation = 45, BackgroundColor3 = if i % 2 == 0 then C.gold else C.rim, BorderSizePixel = 0, ZIndex = 10 })
		tween(spark, 0.65, { Position = UDim2.fromOffset(60 + math.cos(angle) * 100, 82 + math.sin(angle) * 100), BackgroundTransparency = 1, Size = UDim2.fromOffset(2, 2) })
	end
	Audio.play("RewardClaim")
	local progress = UIKit.new("Frame", { Parent = card, Position = UDim2.new(0, 8, 1, -7), Size = UDim2.new(1, -16, 0, 3), BackgroundColor3 = C.gold, BorderSizePixel = 0 })
	tween(progress, 3.5, { Size = UDim2.fromOffset(0, 3) })
	local dismissed = false
	UIKit.button({ Parent = card, Text = "X", Position = UDim2.fromOffset(12, 142), Size = UDim2.fromOffset(32, 28), BackgroundColor3 = C.bad }, function() dismissed = true end)
	local untilTime = os.clock() + 3.5
	repeat task.wait(0.1) until dismissed or os.clock() >= untilTime
	tween(root, 0.18, { Position = UDim2.fromScale(0.5, -0.3) }).Completed:Wait()
	connection:Disconnect()
	root:Destroy()
end

function Feedback.start()
	if gui then return end
	gui = UIKit.new("ScreenGui", { Name = "PurchaseFeedback", ResetOnSpawn = false, DisplayOrder = 110, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui:SetAttribute("ShowOnTitle", true)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Remotes.StoreResult.OnClientEvent:Connect(function(info)
		if type(info) ~= "table" or not Catalog.find(info.id) then return end
		table.insert(queue, info)
		if running then return end
		running = true
		task.spawn(function()
			while #queue > 0 do
				local ok, err = pcall(reveal, table.remove(queue, 1))
				if not ok then warn("[PurchaseFeedback] " .. tostring(err)) end
			end
			running = false
		end)
	end)
end

return Feedback
