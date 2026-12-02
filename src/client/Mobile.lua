-- Phones and tablets: a layout that keeps clear of the thumbstick and jump button, a
-- big Pick up button (hold it to sweep up everything in reach), an Eat button for
-- food on the ground, an Interact button for the nearest prompt (traders, chests,
-- gates: the things a keyboard opens with E), and optional auto pick-up (Settings).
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
			if Settings.get("autoPickupOn") then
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
	-- Interact: works the nearest prompt, held for as long as you hold it.
	local Prompts = require(script.Parent.Prompts)
	local actBtn = roundButton("Interact", "Talk", -180, Color3.fromRGB(122, 64, 190))
	local actLabel = label({ Parent = actBtn, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(70, 30), Text = "E", TextScaled = false, TextSize = 26 })
	local actName = actBtn:FindFirstChildWhichIsA("TextLabel") :: TextLabel?
	local holdingPrompt: ProximityPrompt? = nil
	actBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			local p = Prompts.nearest()
			if p then
				holdingPrompt = p
				p:InputHoldBegin()
			end
		end
	end)
	actBtn.InputEnded:Connect(function(input)
		if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and holdingPrompt then
			holdingPrompt:InputHoldEnd()
			holdingPrompt = nil
		end
	end)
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
		local p = Prompts.nearest()
		actBtn.Visible = p ~= nil
		if p then
			local words = if p.ActionText ~= "" then p.ActionText else "Use"
			if actName and actName.Text ~= words then
				actName.Text = words
			end
		end
		_ = actLabel
	end)
end

-- On touch screens, dragging a dropped item with a finger could leave it stuck in
-- mid-air under the screen, so drops can't be dragged there: tap them to pick up.
function Mobile.noDropDrag()
	local UIS = game:GetService("UserInputService")
	if not UIS.TouchEnabled or UIS.KeyboardEnabled then
		return
	end
	local function off(d: Instance)
		if d:IsA("DragDetector") then
			d.Enabled = false
		end
	end
	local drops = workspace:WaitForChild("Drops", 600)
	if not drops then
		return
	end
	for _, d in drops:GetDescendants() do
		off(d)
	end
	drops.DescendantAdded:Connect(off)
end

return Mobile
