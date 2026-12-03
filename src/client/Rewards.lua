-- Rewards panel: daily claim track and automatically paid active-play milestones.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local C = UIKit.Colors
local Rewards = {}
local state
function Rewards.set(value) state = value end
function Rewards.render(list)
	for _, child in list:GetChildren() do if child:IsA("GuiObject") then child:Destroy() end end
	local function text(parent, value, y, height, size)
		return UIKit.label({ Parent = parent, Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, height), Text = value, TextWrapped = true, TextScaled = false, TextSize = size or 16, TextXAlignment = Enum.TextXAlignment.Left })
	end
	if not state then text(list, "Loading rewards...", 0, 40); return end
	local daily = UIKit.block({ Parent = list, LayoutOrder = 1, Size = UDim2.new(1, -8, 0, 122) })
	local nextDay = if state.dailyReady then state.cycle % #Config.Rewards.Daily + 1 else state.cycle
	text(daily, "Daily reward - Day " .. nextDay, 6, 26, 21)
	text(daily, "Missing a day keeps your progress. Claim all seven, then start again.", 34, 42)
	UIKit.button({ Parent = daily, Position = UDim2.fromOffset(10, 82), Size = UDim2.new(1, -20, 0, 30), Text = if state.dailyReady then "Claim " .. Config.Rewards.Daily[nextDay] .. " Shells" else "Claimed today", TextSize = 18, TextScaled = false, BackgroundColor3 = if state.dailyReady then C.good else C.cardLocked }, function()
		if state.dailyReady then Remotes.RewardRequest:FireServer("daily") end
	end)
	for i, amount in Config.Rewards.Daily do
		local row = UIKit.block({ Parent = list, LayoutOrder = 1 + i, Size = UDim2.new(1, -8, 0, 30) })
		text(row, "Day " .. i .. "    " .. amount .. " Shells" .. (if i <= state.cycle and not (state.dailyReady and state.cycle == #Config.Rewards.Daily) then "    Claimed" else ""), 2, 26)
	end
	local info = UIKit.block({ Parent = list, LayoutOrder = 10, Size = UDim2.new(1, -8, 0, 76) })
	text(info, "Playtime rewards", 4, 26, 21)
	text(info, "Active play counts across visits today. Rewards are granted automatically; idle time pauses progress.", 31, 42, 14)
	for i, reward in Config.Rewards.Playtime do
		local row = UIKit.block({ Parent = list, LayoutOrder = 10 + i, Size = UDim2.new(1, -8, 0, 50) })
		local done = state.claimed[tostring(i)]
		text(row, reward.seconds / 60 .. " minutes - " .. reward.shells .. " Shells", 2, 24, 18)
		text(row, if done then "Received" else math.floor(math.min(state.seconds, reward.seconds) / 60) .. " / " .. reward.seconds / 60 .. " minutes", 26, 20, 14)
	end
	local footer = UIKit.block({ Parent = list, LayoutOrder = 20, Size = UDim2.new(1, -8, 0, 42) })
	local left = math.max(0, state.resetAt - os.time())
	text(footer, "Daily reset in " .. math.floor(left / 3600) .. "h " .. math.floor(left % 3600 / 60) .. "m (00:00 UTC)", 4, 34, 14)
end
return Rewards
