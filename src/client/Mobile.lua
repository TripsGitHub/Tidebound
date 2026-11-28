-- Phones and tablets: a layout that keeps clear of the thumbstick and jump button, a
-- big Pick up button (hold it to sweep up everything in reach), an Eat button for
-- food on the ground, and auto pick-up (Settings) as you walk over things.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local Hover = require(script.Parent.Hover)
local Settings = require(script.Parent.Settings)

local Mobile = {}
local player = Players.LocalPlayer
local C = UIKit.Colors
local new, label = UIKit.new, UIKit.label

Mobile.touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- Can I take this drop now? (Not one I just dropped, not one held for someone else.)
local function mine(d: Model): boolean
	if d:GetAttribute("DroppedBy") == player.UserId then
		return false
	end
	local owner = d:GetAttribute("OwnerId")
	if owner and owner ~= player.UserId and (d:GetAttribute("OwnerUntil") or 0) > workspace:GetServerTimeNow() then
		return false
	end
	return true
end

-- Moves the HUD round the touch controls: map and stats top right, the player list
-- tucked away, the Admin button under the quest card.
local function relayout(hud: ScreenGui)
	local function find(name: string): GuiObject?
		return hud:FindFirstChild(name, true) :: GuiObject?
	end
	local map = find("Minimap")
	if map then
		map.AnchorPoint = Vector2.new(1, 0)
		map.Position = UDim2.new(1, -10, 0, 8)
	end
	local tab = find("MapTab")
	if tab then
		tab.AnchorPoint = Vector2.new(1, 0)
		tab.Position = UDim2.new(1, -10, 0, 8)
	end
	local stats = find("Stats")
	if stats then
		stats.AnchorPoint = Vector2.new(1, 0)
		stats.Position = UDim2.new(1, -10, 0, 228)
	end
	local list = find("PlayerList")
	if list then
		list.Visible = false
	end
	local admin = find("AdminButton")
	if admin then
		admin.AnchorPoint = Vector2.new(0, 0)
		admin.Position = UDim2.new(0, 12, 0, 270)
	end
end

function Mobile.start(hud: ScreenGui)
	-- Auto pick-up works everywhere; it's on by default on touch screens only.
	local tried: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	task.spawn(function()
		while true do
			task.wait(0.25)
			if Settings.get("autoPickup") then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local drops = workspace:FindFirstChild("Drops")
				if root and drops then
					local now = os.clock()
					for _, d in drops:GetChildren() do
						if d:IsA("Model") and (tried[d] or 0) < now and mine(d) and (d:GetPivot().Position - root.Position).Magnitude < 7 then
							tried[d] = now + 2
							Remotes.PickUp:FireServer(d)
							break
						end
					end
				end
			end
		end
	end)

	if not Mobile.touch then
		return
	end
	relayout(hud)

	-- The action buttons live in their own screen (no HUD scaling), sized in real
	-- pixels and placed just left of Roblox's jump button.
	local gui = new("ScreenGui", { Name = "TideboundTouch", ResetOnSpawn = false, DisplayOrder = 5, Parent = player:WaitForChild("PlayerGui") })
	local pad = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -150, 1, -30), Size = UDim2.fromOffset(84, 180), BackgroundTransparency = 1 })
	local function roundButton(name: string, text: string, y: number, color: Color3): (TextButton, Frame)
		local b = new("TextButton", { Parent = pad, Name = name, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, y), Size = UDim2.fromOffset(78, 78), BackgroundColor3 = color, BackgroundTransparency = 0.15, Text = "", AutoButtonColor = true, Visible = false }, {
			UIKit.round(),
			UIKit.stroke(C.edge, 3),
		})
		local iconBox = new("Frame", { Parent = b, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1 })
		label({ Parent = b, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(74, 22), Text = text, TextScaled = false, TextSize = 17 })
		return b, iconBox
	end
	local pickBtn, pickIcon = roundButton("PickUp", "Pick up", 0, C.panel)
	local eatBtn, eatIcon = roundButton("Eat", "Eat", -90, C.good)
	local shownFor: { [Frame]: string } = {}
	local function setIcon(box: Frame, itemId: string)
		if shownFor[box] == itemId then
			return
		end
		shownFor[box] = itemId
		for _, c in box:GetChildren() do
			c:Destroy()
		end
		Icons.make(itemId, box, UDim2.fromScale(1, 1))
	end

	-- Hold Pick up to keep sweeping up whatever's in reach.
	local holding = false
	pickBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			holding = true
			task.spawn(function()
				while holding do
					local d = Hover.nearestDrop()
					if d then
						Remotes.PickUp:FireServer(d)
					end
					task.wait(0.18)
				end
			end)
		end
	end)
	pickBtn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			holding = false
		end
	end)
	eatBtn.MouseButton1Click:Connect(function()
		local d = Hover.nearestDrop()
		if d and Items[d:GetAttribute("ItemId")] and Items[d:GetAttribute("ItemId")].kind == "food" then
			Remotes.EatDrop:FireServer(d)
		end
	end)

	RunService.Heartbeat:Connect(function()
		-- Sit just left of the jump button wherever Roblox has put it.
		local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
		local jump = touchGui and touchGui:FindFirstChild("JumpButton", true) :: GuiObject?
		if jump and jump.AbsoluteSize.X > 0 then
			local screen = gui.AbsoluteSize
			local right = screen.X - jump.AbsolutePosition.X + 10
			local bottom = screen.Y - (jump.AbsolutePosition.Y + jump.AbsoluteSize.Y)
			pad.Position = UDim2.new(1, -right, 1, -bottom)
		end
		local d = Hover.nearestDrop()
		local id = d and d:GetAttribute("ItemId")
		pickBtn.Visible = id ~= nil
		eatBtn.Visible = id ~= nil and Items[id] ~= nil and Items[id].kind == "food"
		if id and Items[id] then
			setIcon(pickIcon, id)
			if eatBtn.Visible then
				setIcon(eatIcon, id)
			end
		end
		if not pickBtn.Visible then
			holding = false
		end
	end)
end

return Mobile
