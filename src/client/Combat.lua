-- The combat HUD, the Island Tribes way:
--  * "You are in combat! If you log out you will lose your equipped items!" in red
--    over the hotbar while you're tagged (the InCombat attribute, set by the server).
--  * The kill feed, middle left: "Killer(lvl) [weapon] Victim(lvl)".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)

local Combat = {}

local C = UIKit.Colors
local new = UIKit.new
local player = Players.LocalPlayer
local RED = Color3.fromRGB(255, 60, 50)
local FEED_LIFE = 8
local FEED_MAX = 5

local feed: Frame

local function nameText(name: string, level: number?): string
	return if level then name .. "(" .. level .. ")" else name
end

local feedCount = 0
local function addFeedLine(killer: string?, killerLevel: number?, weapon: string?, victim: string, victimLevel: number?)
	feedCount += 1
	local row = new("Frame", { Parent = feed, Size = UDim2.fromOffset(16, 26), BackgroundColor3 = Color3.fromRGB(20, 14, 10), BackgroundTransparency = 0.45, LayoutOrder = -feedCount }, {
		UIKit.corner(6),
		new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- Explicit widths: AutomaticSize doesn't see the label's text (shadowText keeps
	-- the label's own text transparent and draws copies inside it).
	local width = 16
	local function word(text: string, order: number, colour: Color3?)
		local w = TextService:GetTextSize(text, 16, UIKit.Font, Vector2.new(1000, 40)).X + 4
		width += w + 6
		row.Size = UDim2.fromOffset(width, 26)
		UIKit.label({ Parent = row, LayoutOrder = order, Size = UDim2.fromOffset(w, 22), Text = text, TextScaled = false, TextSize = 16, TextColor3 = colour or C.text })
	end
	local mine = player.DisplayName
	if killer then
		word(nameText(killer, killerLevel), 1, if killer == mine then C.star else nil)
		local icon = new("Frame", { Parent = row, LayoutOrder = 2, Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1 })
		width += 30
		if weapon then
			Icons.make(weapon, icon, UDim2.fromScale(1, 1))
		else
			-- Killed by a creature or with bare hands: the crossed swords.
			local id = Config.Icons.hitSwords
			if id ~= 0 then
				new("ImageLabel", { Parent = icon, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "rbxassetid://" .. id })
			else
				UIKit.label({ Parent = icon, Size = UDim2.fromScale(1, 1), Text = "X", TextColor3 = RED })
			end
		end
		word(nameText(victim, victimLevel), 3, if victim == mine then C.star else nil)
	else
		word(nameText(victim, victimLevel) .. " died", 1, if victim == mine then C.star else nil)
	end
	-- Keep only the newest few.
	local rows = {}
	for _, r in feed:GetChildren() do
		if r:IsA("Frame") then
			table.insert(rows, r)
		end
	end
	table.sort(rows, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = FEED_MAX + 1, #rows do
		rows[i]:Destroy()
	end
	task.delay(FEED_LIFE, function()
		if row.Parent then
			local info = TweenInfo.new(0.5)
			TweenService:Create(row, info, { BackgroundTransparency = 1 }):Play()
			for _, d in row:GetDescendants() do
				if d:IsA("TextLabel") then
					TweenService:Create(d, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				elseif d:IsA("ImageLabel") then
					TweenService:Create(d, info, { ImageTransparency = 1 }):Play()
				elseif d:IsA("ViewportFrame") then
					TweenService:Create(d, info, { ImageTransparency = 1 }):Play()
				end
			end
			task.wait(0.55)
			row:Destroy()
		end
	end)
end

function Combat.init(root: ScreenGui)
	-- Warning over the hotbar while you're in combat.
	local warning = UIKit.label({ Parent = root, Name = "CombatWarning", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(640, 24), Text = "You are in combat! If you log out you will lose your equipped items!", TextScaled = false, TextSize = 20, TextColor3 = RED, TextStrokeColor3 = Color3.fromRGB(40, 6, 4), Visible = false })
	local function refresh()
		warning.Visible = player:GetAttribute("InCombat") == true
	end
	refresh()
	player:GetAttributeChangedSignal("InCombat"):Connect(refresh)
	-- The warning pulses so it catches the eye.
	-- (On the visible copy: the label's own TextTransparency is kept at 1 by shadowText.)
	local face = warning:FindFirstChild("Face") :: TextLabel?
	local shadow = warning:FindFirstChild("Shadow") :: TextLabel?
	RunService.Heartbeat:Connect(function()
		if warning.Visible and face and shadow then
			local a = 0.15 + 0.15 * math.sin(os.clock() * 6)
			face.TextTransparency = a
			shadow.TextTransparency = 1 - (1 - a) * 0.6
		end
	end)

	-- Kill feed, left side, just right of the quest card (newest on top).
	feed = new("Frame", { Parent = root, Name = "KillFeed", Position = UDim2.fromOffset(360, 164), Size = UDim2.fromOffset(360, 160), BackgroundTransparency = 1 }, {
		new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Remotes.KillFeed.OnClientEvent:Connect(function(...)
		if require(script.Parent.Settings).get("killFeed") then
			addFeedLine(...)
		end
	end)
end

return Combat
