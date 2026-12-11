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
	island_selector = "Press G or the Travel button to sail anywhere on the map",
	event_meteors = "A Meteor Shower has started for this server",
	event_eruption = "An Eruption has started on Ember Isle",
	event_double_xp = "+15 minutes of 2x XP for everyone in this server",
}

local function tween(object, duration, properties, style)
	local animation = TweenService:Create(object, TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties)
	animation:Play()
	return animation
end

local ACCENTS = {
	double_shells = Color3.fromRGB(102, 206, 177), double_xp = Color3.fromRGB(190, 150, 238),
	double_bag = Color3.fromRGB(113, 169, 235), starter_pack = Color3.fromRGB(137, 204, 105),
	island_selector = Color3.fromRGB(104, 208, 195), event_eruption = Color3.fromRGB(244, 147, 83),
	event_meteors = Color3.fromRGB(130, 201, 240), event_double_xp = C.gold,
}

local function reveal(info)
	local entry = Catalog.find(info.id)
	if not entry then return end
	local accent = ACCENTS[info.id] or C.gold
	local root = UIKit.new("CanvasGroup", { Parent = gui, Name = "PurchaseReward", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(480, 230), BackgroundTransparency = 1, GroupTransparency = 1 })
	local fit = UIKit.new("UIScale", { Parent = root })
	local function resize()
		fit.Scale = math.min(1, (gui.AbsoluteSize.X - 24) / 480, (gui.AbsoluteSize.Y - 24) / 230)
	end
	resize()
	local connection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	UIKit.new("Frame", { Parent = root, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -6), BackgroundColor3 = C.wood, BackgroundTransparency = 0.5, BorderSizePixel = 0 }, { UIKit.corner(8) })
	local card = UIKit.panel({ Parent = root, Name = "RewardCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -8, 1, -12), BackgroundTransparency = 0.02, ZIndex = 2 })
	local pop = UIKit.new("UIScale", { Parent = card, Scale = 0.92 })
	tween(root, 0.2, { GroupTransparency = 0 })
	tween(pop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	UIKit.new("Frame", { Parent = card, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 3), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 3 })
	local art = UIKit.block({ Parent = card, Name = "RewardIcon", Position = UDim2.fromOffset(20, 45), Size = UDim2.fromOffset(112, 112), BackgroundColor3 = C.cardDark, ZIndex = 3 })
	local fallback = Icons.make(entry.icon or entry.item, art, UDim2.fromScale(0.84, 0.84), UDim2.fromScale(0.08, 0.08))
	fallback.ZIndex = 4
	if ShopIcons[info.id] then
		local picture = UIKit.new("ImageLabel", { Parent = art, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = ShopIcons[info.id], ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Visible = false }, { UIKit.corner(6) })
		local function loaded()
			picture.Visible = picture.IsLoaded
			fallback.Visible = not picture.IsLoaded
		end
		picture:GetPropertyChangedSignal("IsLoaded"):Connect(loaded)
		loaded()
	end
	local function label(value, y, height, size, color)
		return UIKit.label({ Parent = card, Position = UDim2.fromOffset(150, y), Size = UDim2.fromOffset(296, height), Text = value, TextSize = size, TextScaled = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color or C.text, ZIndex = 4 })
	end
	local testing = Players.LocalPlayer:GetAttribute("StudioShopTest")
	label(if testing then "TEST PURCHASE COMPLETE" else "PURCHASE COMPLETE", 25, 20, 12, C.rim)
	label(entry.name, 49, 52, 25)
	label(BENEFITS[info.id] or "Added to your bag. Open it from your inventory.", 104, 58, 16)
	local status = UIKit.block({ Parent = card, Position = UDim2.fromOffset(20, 174), Size = UDim2.fromOffset(262, 28), BackgroundColor3 = C.cardDark, ZIndex = 3 })
	UIKit.label({ Parent = status, Size = UDim2.fromScale(1, 1), Text = if entry.pass ~= nil then "PERK UNLOCKED" elseif entry.item then "ADDED TO YOUR BAG" else "SERVER EVENT STARTED", TextSize = 12, TextScaled = false, TextColor3 = accent, ZIndex = 4 })
	-- A short, bounded burst; all particles belong to this card and are cleaned up.
	for i = 1, 12 do
		local angle = i / 12 * math.pi * 2
		local spark = UIKit.new("Frame", { Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(76, 101), Size = UDim2.fromOffset(6, 6), Rotation = 45, BackgroundColor3 = if i % 2 == 0 then accent else C.rim, BorderSizePixel = 0, ZIndex = 10 })
		tween(spark, 0.65, { Position = UDim2.fromOffset(76 + math.cos(angle) * 64, 101 + math.sin(angle) * 64), BackgroundTransparency = 1, Size = UDim2.fromOffset(2, 2) })
	end
	Audio.play("RewardClaim")
	local progress = UIKit.new("Frame", { Parent = card, Position = UDim2.new(0, 8, 1, -7), Size = UDim2.new(1, -16, 0, 3), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 4 })
	tween(progress, 4.5, { Size = UDim2.fromOffset(0, 3) })
	local dismissed = false
	UIKit.button({ Parent = card, Text = "Continue", Position = UDim2.fromOffset(300, 171), Size = UDim2.fromOffset(146, 34), BackgroundColor3 = C.good, TextSize = 16, TextScaled = false, ZIndex = 4 }, function() dismissed = true end)
	local untilTime = os.clock() + 4.5
	repeat task.wait(0.1) until dismissed or os.clock() >= untilTime
	tween(root, 0.2, { GroupTransparency = 1, Position = UDim2.fromScale(0.5, 0.47) }).Completed:Wait()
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
				if not ok then
					for _, child in gui:GetChildren() do child:Destroy() end
					warn("[PurchaseFeedback] " .. tostring(err))
				end
			end
			running = false
		end)
	end)
end

return Feedback
