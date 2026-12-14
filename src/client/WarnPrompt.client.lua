-- A staff warning (server/Sanctions.lua): a notice in the middle of the screen that
-- stays for 30 seconds and can't be closed early, saying that carrying on means a ban.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local C = UIKit.Colors
local new, label = UIKit.new, UIKit.label

local SECONDS = 30
local player = Players.LocalPlayer
local showing = 0 -- a newer warning replaces the one on screen

Remotes.StaffWarning.OnClientEvent:Connect(function(reason: any, total: any)
	showing += 1
	local me = showing
	local old = player.PlayerGui:FindFirstChild("StaffWarning")
	if old then
		old:Destroy()
	end
	local gui = new("ScreenGui", { Name = "StaffWarning", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 200, Parent = player.PlayerGui })
	-- Shade over the whole screen so it can't be missed or clicked through.
	new("TextButton", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.4, Text = "", AutoButtonColor = false, Modal = true })
	local card = UIKit.panel({ Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(480, 260), ZIndex = 2 })
	label({ Parent = card, Text = "Staff warning", Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 34), TextSize = 30, TextScaled = false, TextColor3 = C.bad, ZIndex = 3 })
	label({
		Parent = card,
		Text = "Reason: " .. tostring(reason or "Please play fair"),
		Position = UDim2.fromOffset(24, 62),
		Size = UDim2.new(1, -48, 0, 50),
		TextWrapped = true,
		TextScaled = false,
		TextSize = 18,
		ZIndex = 3,
	})
	local count = if type(total) == "number" and total > 1 then "This is warning " .. total .. " on your record. " else ""
	label({
		Parent = card,
		Text = count .. "If you continue, you will be banned.",
		Position = UDim2.fromOffset(24, 116),
		Size = UDim2.new(1, -48, 0, 50),
		TextWrapped = true,
		TextScaled = false,
		TextSize = 18,
		TextColor3 = C.warn,
		ZIndex = 3,
	})
	local timer = label({ Parent = card, Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(300, 26), TextSize = 16, TextScaled = false, ZIndex = 3 })
	for left = SECONDS, 1, -1 do
		if showing ~= me or not gui.Parent then
			return
		end
		timer.Text = "This closes in " .. left .. "s"
		task.wait(1)
	end
	if showing == me then
		gui:Destroy()
	end
end)
