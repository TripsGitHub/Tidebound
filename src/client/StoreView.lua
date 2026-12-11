-- The Shop: fixed navigation, readable item cards and expandable crate odds.
-- Uses the existing catalog and purchase remote; unreleased passes stay previews.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Store)
local Items = require(Shared.Items)
local Release = require(Shared.Release)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local ShopIcons = require(Shared.ShopIcons)
local new = UIKit.new
local StoreView = {}
local sessions = setmetatable({}, { __mode = "k" })
local C = UIKit.Colors
local P = {
	back = C.panel, card = C.card, inset = C.cardDark,
	cream = C.text, muted = C.textLight, gold = C.gold,
	green = C.good, rim = C.rim,
}
local TINTS = { Color3.fromRGB(161, 184, 155), Color3.fromRGB(119, 176, 198), Color3.fromRGB(182, 143, 204), Color3.fromRGB(225, 180, 93) }
local THEMES = {
	starter_pack = Color3.fromRGB(115, 194, 126), double_shells = Color3.fromRGB(113, 207, 188),
	double_xp = Color3.fromRGB(188, 153, 227), double_bag = Color3.fromRGB(119, 167, 228),
	island_selector = Color3.fromRGB(106, 199, 194), event_eruption = Color3.fromRGB(236, 142, 91),
	event_meteors = Color3.fromRGB(125, 203, 231), event_double_xp = Color3.fromRGB(236, 194, 102),
}

local function number(n)
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function text(parent, value, x, y, width, height, size, color)
	return UIKit.label({ Parent = parent, Position = UDim2.fromOffset(x, y), Size = width or UDim2.new(1, -x - 14, 0, height), Text = value, TextSize = size or 15, TextScaled = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextColor3 = color or P.cream })
end

local function box(parent, name, size, position, color)
	return UIKit.block({ Parent = parent, Name = name, Size = size, Position = position or UDim2.new(), BackgroundColor3 = color or P.card, BorderSizePixel = 0 })
end

local function action(parent, name, caption, size, position, enabled, onClick)
	local b = UIKit.button({ Parent = parent, Name = name, Size = size, Position = position, Text = caption, TextSize = 15, TextScaled = false, TextColor3 = if enabled then P.cream else P.muted, BackgroundColor3 = if enabled then P.green else P.inset }, function()
		if enabled then onClick() end
	end)
	b.Selectable = enabled
	return b
end

local function clear(parent)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then child:Destroy() end
	end
end

local function eligibleLoot(def)
	local loot, total = {}, 0
	for _, entry in (def and def.loot) or {} do
		if Release.item(entry[1]) then
			table.insert(loot, entry)
			total += entry[4]
		end
	end
	return loot, total
end

function StoreView.render(panel, player)
	local s = sessions[panel]
	if not s then
		s = { tab = "Crates", expanded = nil, confirm = nil, pending = nil }
		sessions[panel] = s
		panel.BackgroundColor3 = P.back
		panel.BackgroundTransparency = UIKit.PANEL_ALPHA
		panel.Position = UDim2.fromScale(0.5, 0.5)
		local scale = new("UIScale", { Parent = panel, Name = "ShopScale" })
		local function fit()
			local cam = workspace.CurrentCamera
			if not cam then return end
			local v = cam.ViewportSize
			scale.Scale = 1 / UIKit.screenScale()
			panel.Size = UDim2.fromOffset(math.min(680, v.X - 32), math.min(610, v.Y - 80))
		end
		fit()
		local fitConnection = panel.Parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		local screenFit = panel.Parent:FindFirstChild("ScreenFit")
		local scaleConnection = screenFit and screenFit:GetPropertyChangedSignal("Scale"):Connect(fit)
		panel.Destroying:Connect(function()
			fitConnection:Disconnect()
			if scaleConnection then scaleConnection:Disconnect() end
		end)
		panel:GetPropertyChangedSignal("Visible"):Connect(function()
			if not panel.Visible then s.confirm = nil end
		end)
		s.body = box(panel, "ShopBody", UDim2.new(1, -24, 1, -48), UDim2.fromOffset(12, 36), P.back)
		s.body.BackgroundTransparency = 1
		s.header = box(s.body, "Header", UDim2.new(1, 0, 0, 66), nil, P.back)
		s.tabs = box(s.body, "Categories", UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 72), P.inset)
		s.hint = text(s.body, "", 2, 123, UDim2.new(1, -4, 0, 36), 36, 13, P.muted)
		s.list = new("ScrollingFrame", { Parent = s.body, Name = "Products", Position = UDim2.fromOffset(0, 166), Size = UDim2.new(1, 0, 1, -166), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = P.gold, ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, {
			new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 8) }),
		})
		panel:GetPropertyChangedSignal("Size"):Connect(function() StoreView.render(panel, player) end)
	end
	local scroll = s.list.CanvasPosition
	clear(s.header)
	clear(s.tabs)
	clear(s.list)
	local compact = panel.Size.X.Offset < 520
	local short = panel.Size.Y.Offset < 420
	s.header.Visible = not short
	s.header.BackgroundTransparency = 1
	local tabY = if short then 0 else 68
	s.tabs.Position = UDim2.fromOffset(0, tabY)
	s.hint.Position = UDim2.fromOffset(2, tabY + 48)
	local listY = tabY + 88
	s.list.Position = UDim2.fromOffset(0, listY)
	s.list.Size = UDim2.new(1, 0, 1, -listY)
	local shells = player:GetAttribute("Shells") or 0
	Icons.make("icon_shells", s.header, UDim2.fromOffset(32, 32), UDim2.fromOffset(2, 4))
	text(s.header, number(shells) .. " Shells", 42, 4, nil, 32, 18)
	local perks = {}
	for _, perk in { { "double_shells", "2x Shells" }, { "double_xp", "2x XP" }, { "double_bag", "2x Bag" }, { "island_selector", "Island travel" } } do
		if player:GetAttribute("Pass_" .. perk[1]) then table.insert(perks, perk[2]) end
	end
	text(s.header, if #perks > 0 then "Active: " .. table.concat(perks, " / ") else "Your unlocked perks will appear here", 2, 40, nil, 22, if compact then 10 else 12)
	for i, name in { "Crates", "Game Passes", "World Events" } do
		local selected = s.tab == name
		local b = action(s.tabs, name, name, UDim2.new(1 / 3, -6, 1, -8), UDim2.new((i - 1) / 3, 3, 0, 4), true, function()
			s.tab, s.expanded, s.confirm = name, nil, nil
			s.list.CanvasPosition = Vector2.zero
			StoreView.render(panel, player)
		end)
		b.TextSize = if compact then 12 else 15
		b.BackgroundColor3 = if selected then C.panelDark else P.inset
		b.TextColor3 = if selected then P.gold else P.cream
	end
	s.hint.Text = if s.tab == "Crates" then "Buy with Shells. Open from your bag. View contents for drop chances." elseif s.tab == "Game Passes" then "Permanent perks for your adventures." else "Start an event for everyone in this server. Each purchase triggers an event."
	if player:GetAttribute("StudioShopTest") then s.hint.Text = "Studio test: free purchases. Rewards reset when you stop Play." end
	local entries = if s.tab == "Crates" then Catalog.CRATES elseif s.tab == "Game Passes" then Catalog.PASSES else Catalog.EVENTS
	for i, e in entries do
		local crate = s.tab == "Crates"
		local pass = s.tab == "Game Passes"
		local owned = pass and player:GetAttribute("Pass_" .. e.id) == true
		local def = crate and Items.CRATES[e.item]
		local loot, total = eligibleLoot(def)
		local expanded = crate and s.expanded == e.id
		local confirming = s.confirm == e.id
		local tint = THEMES[e.id] or TINTS[i] or P.gold
		local base = if compact then 202 else 162
		local detailsHeight = if expanded then 38 + #loot * 42 else 0
		local card = box(s.list, e.id, UDim2.new(1, 0, 0, base + detailsHeight), nil, P.card)
		card.LayoutOrder = i
		new("UIStroke", { Parent = card, Color = P.rim, Thickness = 1 })
		box(card, "Rarity", UDim2.new(0, 3, 1, -20), UDim2.fromOffset(0, 10), tint)
		local iconSize = if compact then 64 else 88
		local well = box(card, "Preview", UDim2.fromOffset(iconSize, iconSize), UDim2.fromOffset(14, 16), P.inset)
		if ShopIcons[e.id] then
			new("ImageLabel", { Parent = well, Name = "ShopIcon", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = ShopIcons[e.id], ScaleType = Enum.ScaleType.Fit }, { UIKit.corner(8) })
		else
			Icons.make(e.icon or e.item, well, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05))
		end
		local x = iconSize + 28
		local badge = if owned then (if e.id == "starter_pack" then "CLAIMED" else "ACTIVE") elseif crate then string.upper(def and def.rarity or "CRATE") elseif pass then "PERMANENT PERK" else "SERVER EVENT"
		text(card, badge, x, 12, nil, 18, 10, tint)
		text(card, e.name, x, 32, nil, if compact then 42 else 28, if compact then 17 else 21)
		local description = if confirming then "Spend " .. number(e.price) .. " Shells on this crate?" elseif crate then ("%d-%d random stacks. Delivered to your bag."):format(def.rolls[1], def.rolls[2]) else e.text
		text(card, description, if compact then 14 else x, if compact then 88 else 63, nil, if compact then 52 else 46, 13, if confirming then P.gold else P.muted)
		local ready = crate or (if pass then (e.pass or 0) > 0 else (e.product or 0) > 0)
		local currency = if crate then "shells" else "robux"
		local reason
		if owned then reason = "Owned"
		elseif not ready then reason = "Coming soon"
		elseif player:GetAttribute("CommerceUnavailable") then reason = "Save unavailable"
		elseif not player:GetAttribute("CommerceReady") then reason = "Shop loading"
		elseif crate and player:GetAttribute("ShopRandomAllowed") ~= true then reason = "Unavailable"
		elseif crate and shells < e.price then reason = "Need " .. number(e.price - shells) .. " more"
		elseif s.pending == e.id then reason = "Requested..." end
		local price = if crate then number(e.price) .. " Shells" else tostring(e.robux) .. " Robux"
		local y = base - 52
		local buttonWidth = if compact then 158 else 190
		if crate then
			action(card, "Contents", if expanded then "Hide contents" else "View contents", UDim2.new(1, -buttonWidth - 40, 0, 40), UDim2.fromOffset(14, y), true, function()
				s.expanded = if expanded then nil else e.id
				s.confirm = nil
				StoreView.render(panel, player)
			end)
		else
			text(card, if owned then "Unlocked" else price, 14, y, UDim2.new(1, -buttonWidth - 40, 0, 40), 40, 15, P.gold)
		end
		local caption = reason or (if not crate and player:GetAttribute("StudioShopTest") then "Test purchase" elseif confirming then "Confirm purchase" else price)
		action(card, "Purchase", caption, UDim2.fromOffset(buttonWidth, 40), UDim2.new(1, -buttonWidth - 14, 0, y), reason == nil, function()
			if not confirming and crate then
				s.confirm = e.id
				StoreView.render(panel, player)
			else
				s.confirm, s.pending = nil, e.id
				Remotes.StoreBuy:FireServer(e.id, currency)
				StoreView.render(panel, player)
				task.delay(1.5, function()
					if s.pending == e.id then s.pending = nil end
					if panel.Parent and panel.Visible then StoreView.render(panel, player) end
				end)
			end
		end)
		if expanded then
			local details = box(card, "ContentsList", UDim2.new(1, -28, 0, detailsHeight - 8), UDim2.fromOffset(14, base), P.inset)
			text(details, "CONTENTS  /  CHANCE PER DRAW", 10, 4, nil, 24, 10, P.gold)
			for j, entry in loot do
				local item = Items[entry[1]]
				local rowY = 30 + (j - 1) * 42
				Icons.make(entry[1], details, UDim2.fromOffset(34, 34), UDim2.fromOffset(6, rowY))
				local amount = if entry[2] == entry[3] then tostring(entry[2]) else entry[2] .. "-" .. entry[3]
				text(details, (item and item.name or entry[1]) .. "  x" .. amount, 46, rowY, UDim2.new(1, -112, 0, 36), 36, 12)
				local chance = entry[4] / math.max(total, 0.001) * 100
				local odds = text(details, ("%.1f%%"):format(chance), 0, rowY, UDim2.fromOffset(58, 36), 36, 12, tint)
				odds.Position = UDim2.new(1, -66, 0, rowY)
				odds.TextXAlignment = Enum.TextXAlignment.Right
			end
		end
	end
	s.list.CanvasPosition = scroll
end

return StoreView
