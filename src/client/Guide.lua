-- First-time help. A new player (Tribe Path step 1, nothing done yet) gets a welcome
-- card, and for the first ten steps of the Tribe Path the thing to do next is
-- pointed out:
--   * gathering and hunting steps: the nearest tree / boulder / boar glows, with a
--     bouncing arrow over it
--   * crafting steps: the screen dims round the Inventory button with an arrow
--     ("Open your Inventory"); once it's open the recipe's page flips open by itself
--     and the dimming moves to its Craft button
--   * placing / wearing what you crafted: a short line telling you how
-- When step 10 is done a card congratulates you (the server pays a Shells bonus) and
-- you're on your own; the Tribe Path card keeps showing each step after that.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NodeDefs = require(Shared.Nodes)
local QuestList = require(Shared.Quests)
local Items = require(Shared.Items)
local UIKit = require(script.Parent.UIKit)
local Glyphs = require(script.Parent.Glyphs)
local InventoryScreen = require(script.Parent.InventoryScreen)
local Recipes = require(Shared.Recipes)

local Guide = {}
local player = Players.LocalPlayer
local C = UIKit.Colors
local GUIDED = 10
local GOLD = Color3.fromRGB(255, 220, 90)

local step: number? = nil
local progress = 0
local hud: ScreenGui? = nil

-- World pointer: a highlight and a bouncing arrow over the target.
local highlight = Instance.new("Highlight")
highlight.FillColor = Color3.fromRGB(255, 230, 120)
highlight.FillTransparency = 0.75
highlight.OutlineColor = Color3.fromRGB(255, 240, 160)
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
local arrow = Instance.new("BillboardGui")
arrow.Name = "GuideArrow"
arrow.AlwaysOnTop = true
arrow.Size = UDim2.fromOffset(160, 84)
arrow.LightInfluence = 0
arrow.MaxDistance = 400
arrow.ResetOnSpawn = false -- lives in PlayerGui, so it must survive a respawn
local arrowText = UIKit.label({ Parent = arrow, Size = UDim2.new(1, 0, 0, 24), Text = "", TextScaled = false, TextSize = 18, TextColor3 = Color3.fromRGB(255, 236, 140) })
local arrowHead = Glyphs.holder({ Parent = arrow, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26), Size = UDim2.fromOffset(40, 46) })
Glyphs.arrow(arrowHead, GOLD)

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function nearest(folderName: string, ok: (Model) -> boolean): Model?
	local r = root()
	local folder = workspace:FindFirstChild(folderName)
	if not r or not folder then
		return nil
	end
	local best, bestD = nil, 250
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and ok(m) then
			local d = (m:GetPivot().Position - r.Position).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

local function isTree(m: Model): boolean
	local def = NodeDefs[m:GetAttribute("NodeType")]
	return def ~= nil and def.material == "wood" and not m:GetAttribute("Depleted")
end
local function isBoulder(m: Model): boolean
	return m:GetAttribute("NodeType") == "Boulder" and not m:GetAttribute("Depleted")
end
local function isBoar(m: Model): boolean
	return m:GetAttribute("AnimalType") == "Boar"
end

local function point(target: Model?, words: string)
	highlight.Adornee = target
	highlight.Parent = if target then workspace.CurrentCamera else nil
	local part = target and (target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true))
	arrow.Adornee = part
	arrow.Parent = if part then player:FindFirstChildOfClass("PlayerGui") else nil
	if target then
		local _, size = target:GetBoundingBox()
		arrow.StudsOffsetWorldSpace = Vector3.new(0, math.min(size.Y, 30) / 2 + 3, 0)
	end
	arrowText.Text = words
end

-- Screen spotlight: everything dims except a rounded hole round one button, with a
-- gold ring, a bouncing arrow and a line of text. Clicks still go through.
local spotGui = Instance.new("ScreenGui")
spotGui.Name = "GuideSpotlight"
spotGui.ResetOnSpawn = false
spotGui.DisplayOrder = 90
spotGui.Enabled = false
local hole = Instance.new("Frame")
hole.BackgroundTransparency = 1
hole.BorderSizePixel = 0
hole.Parent = spotGui
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = hole
	local shade = Instance.new("UIStroke")
	shade.Color = Color3.new(0, 0, 0)
	shade.Transparency = 0.45
	shade.Thickness = 4000
	shade.Parent = hole
end
local ring = Instance.new("Frame")
ring.BackgroundTransparency = 1
ring.Size = UDim2.new(1, 8, 1, 8)
ring.Position = UDim2.fromOffset(-4, -4)
ring.Parent = hole
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = ring
	local s = Instance.new("UIStroke")
	s.Color = GOLD
	s.Thickness = 4
	s.Parent = ring
	TweenService:Create(s, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.7 }):Play()
end
local spotArrow = Glyphs.holder({ Parent = spotGui, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(44, 52) })
Glyphs.arrow(spotArrow, GOLD)
local spotText = UIKit.label({ Parent = spotGui, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(620, 28), Text = "", TextScaled = false, TextSize = 21, TextColor3 = Color3.fromRGB(255, 240, 170) })

local function spotlight(target: GuiObject?, words: string)
	if not target or not target.Visible or target.AbsoluteSize.X < 2 then
		spotGui.Enabled = false
		return
	end
	local owner = target:FindFirstAncestorWhichIsA("ScreenGui")
	spotGui.IgnoreGuiInset = owner ~= nil and owner.IgnoreGuiInset
	spotGui.Parent = player:FindFirstChildOfClass("PlayerGui")
	spotGui.Enabled = true
	local pos, size = target.AbsolutePosition, target.AbsoluteSize
	hole.Position = UDim2.fromOffset(pos.X - 4, pos.Y - 4)
	hole.Size = UDim2.fromOffset(size.X + 8, size.Y + 8)
	local screen = spotGui.AbsoluteSize
	local cx = pos.X + size.X / 2
	local bob = 6 * math.sin(os.clock() * 5)
	-- The words sit centred under/over the target, but never off the edge of the screen.
	local x = math.clamp(cx - 310, 10, math.max(10, screen.X - 630))
	if pos.Y + size.Y / 2 < screen.Y / 2 then
		-- Target near the top: arrow under it pointing up, words under the arrow.
		spotArrow.Rotation = 180
		spotArrow.Position = UDim2.fromOffset(cx, pos.Y + size.Y + 38 + bob)
		spotText.Position = UDim2.fromOffset(x, pos.Y + size.Y + 82)
	else
		spotArrow.Rotation = 0
		spotArrow.Position = UDim2.fromOffset(cx, pos.Y - 38 + bob)
		spotText.Position = UDim2.fromOffset(x, pos.Y - 82)
	end
	spotText.Text = words
end

-- A plain hint line under the quest card's spot, for "now place it" kinds of steps.
local hintLabel: TextLabel? = nil
local function hint(words: string?)
	if not hud then
		return
	end
	if not hintLabel then
		hintLabel = UIKit.label({ Parent = hud, Name = "GuideHint", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(520, 28), Text = "", TextScaled = false, TextSize = 20, TextColor3 = Color3.fromRGB(255, 240, 170), ZIndex = 30 })
	end
	local l = hintLabel :: TextLabel
	l.Visible = words ~= nil
	l.Text = words or ""
end

local function card(title: string, body: string, buttonText: string)
	if not hud then
		return
	end
	local panel = UIKit.panel({ Parent = hud, Name = "GuideCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(430, 220), ZIndex = 40 })
	local scale = UIKit.new("UIScale", { Parent = panel, Scale = 0.6 })
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	UIKit.label({ Parent = panel, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 30), Text = title, TextScaled = false, TextSize = 24, ZIndex = 41 })
	UIKit.label({ Parent = panel, Position = UDim2.fromOffset(20, 52), Size = UDim2.new(1, -40, 0, 104), Text = body, TextWrapped = true, TextScaled = false, TextSize = 16, ZIndex = 41 })
	local go = UIKit.new("TextButton", { Parent = panel, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(190, 38), BackgroundColor3 = C.good, Text = buttonText, TextColor3 = Color3.new(1, 1, 1), TextSize = 22, FontFace = UIKit.FontFace, TextStrokeTransparency = 0.3, ZIndex = 42 }, {
		UIKit.new("UICorner", { CornerRadius = UDim.new(0, 8) }),
	})
	go.Activated:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0 }):Play()
		task.delay(0.16, function()
			panel:Destroy()
		end)
	end)
end

local function welcome()
	card(
		"Welcome to Tidebound, " .. player.DisplayName .. "!",
		"The tide has washed you up on Clover Island with nothing but a rock. Gather, craft and build your way up, and follow the Tribe Path (top left). We'll show you the first few steps.",
		"Let's go!"
	)
end

local function graduate()
	card(
		"You've got the hang of it!",
		"You've finished the first ten steps of the Tribe Path. Here's a bonus of " .. (QuestList.GRADUATE_SHELLS or 0) .. " Shells. From here you're on your own: keep following the Tribe Path for bigger rewards, and explore the other islands.",
		"Keep going!"
	)
end

function Guide.setPath(path)
	if type(path) ~= "table" then
		return
	end
	local before = step
	step = path.index or 1
	progress = path.progress or 0
	if before == nil and step == 1 and progress == 0 then
		task.delay(1.5, welcome)
	end
	if before and before <= GUIDED and (step :: number) > GUIDED then
		task.delay(0.8, graduate)
	end
end

-- What a crafted item still needs once it's in your bag.
local AFTER_CRAFT = {
	campfire = "Pick the Campfire on your hotbar, then click the ground to place it",
	wood_base = "Pick the Wooden Base on your hotbar, then click the ground to place it",
	leather_bag = "Open your Inventory (C) and press Equip on the Leather Bag to wear it",
}

function Guide.start(parent: ScreenGui)
	hud = parent
	local lastScan = 0
	local openedFor: string? = nil -- the recipe page we flipped open this time the bag was opened
	local wasOpen = false
	RunService.Heartbeat:Connect(function()
		local s = step
		if not s or s > GUIDED or (hud and hud:GetAttribute("Minimised")) then
			point(nil, "")
			spotlight(nil, "")
			hint(nil)
			return
		end
		local def = QuestList.PATH[s]
		local isOpen = InventoryScreen.isOpen()
		if not isOpen then
			openedFor = nil
		end
		if def and def.type == "craft" and def.item then
			local have = InventoryScreen.count(def.item) > 0
			if have and AFTER_CRAFT[def.item] then
				point(nil, "")
				spotlight(nil, "")
				hint(AFTER_CRAFT[def.item])
				return
			end
			local name = Items[def.item] and Items[def.item].name or "it"
			-- Not enough to craft it yet: no dimming or forced screens. Say what's
			-- missing and point at where it comes from instead.
			if not have then
				local missing, first = {}, nil
				for _, r in Recipes do
					if r.id == def.item and not r.trader then
						for id, amount in r.cost do
							local short = amount - InventoryScreen.count(id)
							if short > 0 then
								local nm = Items[id] and Items[id].name or id
								if short > 1 and not string.find(nm, "s$") then
									nm ..= "s"
								end
								table.insert(missing, short .. " more " .. nm)
								first = first or id
							end
						end
						break
					end
				end
				if #missing > 0 then
					spotlight(nil, "")
					wasOpen = isOpen
					hint("Gather " .. table.concat(missing, ", ") .. " to craft a " .. name)
					if os.clock() - lastScan > 0.5 then
						lastScan = os.clock()
						if first == "stone" then
							point(nearest("Nodes", isBoulder), "Hit the boulder!")
						elseif first == "log" or first == "stick" or first == "leaves" then
							point(nearest("Nodes", isTree), "Hit the tree!")
						elseif first == "leather" or first == "raw_meat" then
							point(nearest("Animals", isBoar), "Hunt the boar!")
						else
							point(nil, "")
						end
					end
					arrowHead.Position = UDim2.new(0.5, 0, 0, 26 + 6 * math.sin(os.clock() * 5))
					return
				end
			end
			hint(nil)
			point(nil, "")
			if not isOpen then
				spotlight(hud and hud:FindFirstChild("MenuInventory", true) :: GuiObject?, "Open your Inventory to craft a " .. name)
			else
				if not wasOpen or openedFor ~= def.item then
					openedFor = def.item
					InventoryScreen.openRecipe(def.item)
				end
				if InventoryScreen.detailFor == def.item and InventoryScreen.detailCraft then
					spotlight(InventoryScreen.detailCraft, "Press Craft!")
				else
					spotlight(InventoryScreen.cardCraft(def.item), "Craft the " .. name)
				end
			end
			wasOpen = isOpen
			return
		end
		wasOpen = isOpen
		spotlight(nil, "")
		hint(nil)
		-- Bob the arrow.
		arrowHead.Position = UDim2.new(0.5, 0, 0, 26 + 6 * math.sin(os.clock() * 5))
		if os.clock() - lastScan < 0.5 then
			return
		end
		lastScan = os.clock()
		if def and def.type == "gather" and def.item == "log" then
			point(nearest("Nodes", isTree), "Hit the tree!")
		elseif def and def.type == "gather" and def.item == "stone" then
			point(nearest("Nodes", isBoulder), "Hit the boulder!")
		elseif def and def.type == "hunt" and def.item == "Boar" then
			point(nearest("Animals", isBoar), "Hunt the boar!")
		else
			point(nil, "")
		end
	end)
end

return Guide
