-- Our own player list in place of Roblox's (which has an invite button we don't
-- want). A driftwood-framed board in the top right, grouped by tribe (see below).
-- Clicking the header folds it to just the header; Tab (or the little arrow) hides
-- the whole board, leaving a small sign in the corner to bring it back.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)
local Glyphs = require(script.Parent.Glyphs)

local PlayerList = {}

local C = UIKit.Colors
local new = UIKit.new
local ROW = 26

local board: Frame
local list: Frame
local header: TextButton
local rows: { [Player]: Frame } = {}
local open = true
local watching: { [Player]: { RBXScriptConnection } } = {}

local function hideCore()
	-- SetCoreGuiEnabled can fail if the core scripts haven't loaded yet: retry.
	for _ = 1, 20 do
		-- Roblox's own red health bar (top right when hurt) goes too: ours is in the
		-- stats panel and on the nameplate.
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false) then
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)
			return
		end
		task.wait(0.5)
	end
end

-- The board groups islanders by tribe: each tribe gets a header in its colour with a
-- small banner, its name and how many are here, and its members sit under it with a
-- stripe of the tribe colour; islanders with no tribe come last. Each row: a level
-- coin (its metal climbs with level, see UIKit.levelBadge), the name (yours in gold),
-- and a crown for a chief.
local headers: { [string]: Frame } = {}
local levelSetters: { [Frame]: (number) -> () } = setmetatable({}, { __mode = "k" }) :: any
local WIDTH = 250

local function tribeOf(plr: Player): (string?, Color3?)
	local t = plr:GetAttribute("Tribe")
	local c = plr:GetAttribute("TribeColor")
	if type(t) == "string" and t ~= "" then
		return t, if typeof(c) == "Color3" then c else C.cardDark
	end
	return nil, nil
end

local function tribeHeader(name: string, colour: Color3): Frame
	local h = headers[name]
	if not h then
		h = new("Frame", { Parent = list, Name = "Tribe_" .. name, Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = colour, BackgroundTransparency = 0.15 }, {
			UIKit.corner(5),
			new("UIStroke", { Color = C.wood, Thickness = 1.5 }),
			new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.15), NumberSequenceKeypoint.new(1, 0.7) }) }),
		})
		local flag = Glyphs.holder({ Parent = h, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.fromOffset(16, 20), ZIndex = 2 })
		Glyphs.banner(flag, colour)
		UIKit.label({ Parent = h, Name = "Title", Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -60, 1, 0), Text = name, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2 })
		UIKit.label({ Parent = h, Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.fromOffset(40, 22), Text = "", TextXAlignment = Enum.TextXAlignment.Right, TextScaled = false, TextSize = 14, ZIndex = 2 })
		headers[name] = h
	end
	h.BackgroundColor3 = colour
	return h
end

local function resize()
	local n = 0
	for _ in rows do
		n += 1
	end
	local height = 0
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			height += c.Size.Y.Offset + 2
		end
	end
	list.Visible = open
	board.Size = UDim2.fromOffset(WIDTH, 40 + (if open then height + 6 else 0))
	header.Text = "Islanders  " .. n
end

-- Tribes in order of their strongest member, members by level; no tribe last.
local function sortRows()
	local groups: { [string]: { Player } } = {}
	local solo: { Player } = {}
	for plr in rows do
		local t = tribeOf(plr)
		if t then
			groups[t] = groups[t] or {}
			table.insert(groups[t], plr)
		else
			table.insert(solo, plr)
		end
	end
	local function byLevel(a: Player, b: Player)
		local la, lb = a:GetAttribute("Level") or 1, b:GetAttribute("Level") or 1
		if la ~= lb then
			return la > lb
		end
		return a.DisplayName:lower() < b.DisplayName:lower()
	end
	local names = {}
	for name, members in groups do
		table.sort(members, byLevel)
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		local la, lb = groups[a][1]:GetAttribute("Level") or 1, groups[b][1]:GetAttribute("Level") or 1
		if la ~= lb then
			return la > lb
		end
		return a < b
	end)
	table.sort(solo, byLevel)
	local order = 0
	for _, name in names do
		local members = groups[name]
		local _, colour = tribeOf(members[1])
		local h = tribeHeader(name, colour :: Color3)
		order += 1
		h.LayoutOrder = order
		h.Visible = true;
		(h:FindFirstChild("Count") :: TextLabel).Text = tostring(#members)
		for _, plr in members do
			order += 1
			rows[plr].LayoutOrder = order
		end
	end
	for name, h in headers do
		if not groups[name] then
			h:Destroy()
			headers[name] = nil
		end
	end
	for _, plr in solo do
		order += 1
		rows[plr].LayoutOrder = order
	end
	resize()
end

local function staffBadge(row: Frame, role: string?)
	local badge = row:FindFirstChild("StaffBadge")
	if badge and badge:GetAttribute("Role") ~= role then
		badge:Destroy()
		badge = nil
	end
	local name = row:FindFirstChild("Name_") :: TextLabel
	local chief = row.Crown.Visible
	local right = if chief then 29 else 5
	if role ~= "Owner" and role ~= "Moderator" then
		name.Size = UDim2.new(1, -38 - right, 1, 0)
		return
	end
	local owner = role == "Owner"
	local width = if owner then 68 else 95
	name.Size = UDim2.new(1, -42 - right - width, 1, 0)
	if not badge then
		local tint = if owner then Color3.fromRGB(255,211,95) else Color3.fromRGB(116,218,255)
		local tag = UIKit.block({Parent=row, Name="StaffBadge", AnchorPoint=Vector2.new(1,0.5),
			Size=UDim2.fromOffset(width,20), BackgroundColor3=C.barBack, ZIndex=2})
		tag:SetAttribute("Role",role)
		local icon = Glyphs.holder({Parent=tag,Name=if owner then "Star" else "Gem",
			Position=UDim2.fromOffset(2,1),Size=UDim2.fromOffset(18,18),ZIndex=3})
		if owner then Glyphs.star(icon,tint) else Glyphs.gem(icon,tint) end
		UIKit.label({Parent=tag,Name="Role",Text=role,Position=UDim2.fromOffset(19,0),
			Size=UDim2.new(1,-21,1,0),TextSize=12,TextScaled=false,TextColor3=tint,ZIndex=3})
		badge = tag
	end
	(badge :: Frame).Position = UDim2.new(1,-right,0.5,0)
end

local function fill(plr: Player)
	local row = rows[plr]
	if not row then
		return
	end
	local level = plr:GetAttribute("Level") or 1
	local _, colour = tribeOf(plr)
	local setLevel = levelSetters[row]
	if setLevel then
		setLevel(level)
	end
	row.Name_.Text = plr.DisplayName
	row.Name_.TextColor3 = if plr == Players.LocalPlayer then C.star else C.text
	row.Stripe.Visible = colour ~= nil
	row.Stripe.BackgroundColor3 = colour or C.cardDark
	row.Crown.Visible = colour ~= nil and plr:GetAttribute("TribeChief") == true
	staffBadge(row,plr:GetAttribute("StaffRole"))
	sortRows()
end


local function add(plr: Player)
	if rows[plr] then
		return
	end
	local row = new("Frame", { Parent = list, Name = plr.Name, Size = UDim2.new(1, 0, 0, ROW), BackgroundColor3 = C.cardDark, BackgroundTransparency = 0.45 }, { UIKit.corner(4) })
	new("Frame", { Parent = row, Name = "Stripe", Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.cardDark, BorderSizePixel = 0, Visible = false }, { UIKit.corner(2) })
	local _, setLevel = UIKit.levelBadge({ Parent = row, Name = "Badge", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(ROW - 4, ROW - 4), ZIndex = 2 }, plr:GetAttribute("Level") or 1)
	levelSetters[row] = setLevel
	UIKit.label({ Parent = row, Name = "Name_", Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -66, 1, 0), Text = plr.DisplayName, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd })
	local crown = Glyphs.holder({ Parent = row, Name = "Crown", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(20, 17), Visible = false, ZIndex = 2 })
	Glyphs.crown(crown)
	rows[plr] = row
	local function refill()
		fill(plr)
	end
	watching[plr] = {}
	for _, attr in { "Level", "Tribe", "TribeColor", "TribeChief", "StaffRole" } do
		table.insert(watching[plr], plr:GetAttributeChangedSignal(attr):Connect(refill))
	end
	fill(plr)
end

local function remove(plr: Player)
	if rows[plr] then
		rows[plr]:Destroy()
		rows[plr] = nil
	end
	for _, c in watching[plr] or {} do
		c:Disconnect()
	end
	watching[plr] = nil
	sortRows()
end

function PlayerList.init(gui: ScreenGui)
	task.spawn(hideCore)
	board = UIKit.panel({ Parent = gui, Name = "PlayerList", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 52), Size = UDim2.fromOffset(WIDTH, 40) })
	board.ClipsDescendants = false
	header = UIKit.textButton({ Parent = board, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 26), Text = "Islanders", TextScaled = false, TextSize = 18 }, function()
		open = not open
		resize()
	end)
	list = new("Frame", { Parent = board, Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 1, -42), BackgroundTransparency = 1 }, {
		new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for _, plr in Players:GetPlayers() do
		add(plr)
	end
	-- Hide the whole board (Tab or the arrow), with a small sign left to bring it back.
	local hidden = false
	local inv = gui:FindFirstChild("Inventory")
	local sign = UIKit.textButton({ Parent = gui, Name = "PlayerListTab", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 52), Size = UDim2.fromOffset(112, 26), Text = "      Islanders", TextScaled = false, TextSize = 15, Visible = false }, function()
		PlayerList.setHidden(false)
	end)
	sign.BackgroundColor3 = C.wood
	sign.BackgroundTransparency = 0.15
	UIKit.corner(6).Parent = sign
	local signArrow = Glyphs.holder({ Parent = sign, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(14, 16), Rotation = 90, ZIndex = sign.ZIndex + 1 })
	Glyphs.arrow(signArrow, C.gold)
	local function apply()
		local invOpen = inv ~= nil and (inv :: GuiObject).Visible
		board.Visible = not hidden and not invOpen
		sign.Visible = hidden and not invOpen
	end
	function PlayerList.setHidden(h: boolean)
		hidden = h
		apply()
	end
	Glyphs.foldButton({ Parent = board, Name = "Hide", Position = UDim2.fromOffset(6, 9), Size = UDim2.fromOffset(20, 18), ZIndex = 5 }, 270, function()
		PlayerList.setHidden(true)
	end)
	if inv then
		inv:GetPropertyChangedSignal("Visible"):Connect(apply)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(remove)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.Tab then
			PlayerList.setHidden(not hidden)
		end
	end)
end

return PlayerList
