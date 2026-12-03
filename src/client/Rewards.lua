-- Rewards panel: two tabs, Daily (a seven-day track) and Playtime (three milestones
-- of active play, claimed by hand). Built once per tab and state change, then kept
-- live by a ticker (countdowns, the playtime bar, pulsing "ready" tiles), so the
-- server's five-second syncs never rebuild it mid-animation.
-- Claiming is the payoff: the tile pops and gets stamped, gold rays turn behind it,
-- sparks burst out, "+25 Shells" punches in, and shells fly up into the Shells
-- counter one by one with rising coin ticks (the counter waits for them to land).
-- A bonus item pops out big, wobbles, and drops into the Inventory button.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Items = require(Shared.Items)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local Glyphs = require(script.Parent.Glyphs)
local Audio = require(script.Parent.Audio)
local C = UIKit.Colors
local new, label = UIKit.new, UIKit.label

local Rewards = {}
local state, syncedAt = nil, 0
local targets: { [string]: GuiObject } = {}
local holdUntil = 0
local tab = "Daily"
local ui: any = nil
local pending: { kind: string, index: number }? = nil
local GOLD_GLOW = Color3.fromRGB(255, 214, 110)
local DAILY = Config.Rewards.Daily
local PLAY = Config.Rewards.Playtime

local function tween(obj: Instance, t: number, props, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, delay: number?)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out, 0, false, delay or 0), props)
	tw:Play()
	return tw
end

-- State helpers --------------------------------------------------------------------

-- The day the track is on: the one you can claim now, or the one you claimed today.
local function trackDay(): number
	return if state.dailyReady then state.cycle % #DAILY + 1 else math.max(1, state.cycle)
end
local function dayClaimed(i: number): boolean
	if state.dailyReady then
		return state.cycle < #DAILY and i <= state.cycle -- a finished week starts over clean
	end
	return i <= state.cycle
end
local function playSeconds(): number
	local extra = if state.active then math.min(os.clock() - syncedAt, 6) else 0
	return math.min(state.seconds + extra, PLAY[#PLAY].seconds)
end
local function playClaimed(i: number): boolean
	return state.claimed[tostring(i)] == true
end
local function playReady(i: number): boolean
	return not playClaimed(i) and state.seconds >= PLAY[i].seconds
end
local function readyCount(which: string?): number
	if not state then
		return 0
	end
	local n = 0
	if (which == nil or which == "Daily") and state.dailyReady then
		n += 1
	end
	if which == nil or which == "Playtime" then
		for i in PLAY do
			if playReady(i) then
				n += 1
			end
		end
	end
	return n
end
local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 3600 then
		return ("%dh %02dm"):format(seconds // 3600, seconds % 3600 // 60)
	end
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end
local function bonusOf(kind: string, i: number)
	if kind == "daily" then
		return Config.Rewards.DailyItems[i]
	end
	local r = PLAY[i]
	return r and r.item and { item = r.item, amount = r.amount or 1 }
end

-- Small drawn pieces ---------------------------------------------------------------

-- A red dot with a count, for the menu tile and the tabs.
local function dot(parent: GuiObject, z: number)
	local d = new("Frame", { Parent = parent, Name = "ReadyDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = C.bad, Visible = false, ZIndex = z }, {
		UIKit.round(),
		new("UIStroke", { Color = C.wood, Thickness = 2 }),
	})
	label({ Parent = d, Name = "N", Size = UDim2.fromScale(1, 1), Text = "1", TextScaled = false, TextSize = 13, ZIndex = z + 1 })
	return d
end
local function setDot(d: Frame?, n: number)
	if not d then
		return
	end
	d.Visible = n > 0
	local l = d:FindFirstChild("N") :: TextLabel
	l.Text = tostring(n)
end

-- A green round stamp with a drawn tick.
local function stamp(parent: GuiObject, size: number, z: number): Frame
	local s = new("Frame", { Parent = parent, Name = "Stamp", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.good, ZIndex = z }, {
		UIKit.round(),
		new("UIStroke", { Color = C.wood, Thickness = 2 }),
		new("UIScale", { Name = "Pop" }),
	})
	local w = math.max(3, math.floor(size * 0.13))
	new("Frame", { Parent = s, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.36, 0.58), Size = UDim2.new(0, w, 0.32, 0), Rotation = -45, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = z + 1 }, { UIKit.round() })
	new("Frame", { Parent = s, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.57, 0.47), Size = UDim2.new(0, w, 0.56, 0), Rotation = 40, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = z + 1 }, { UIKit.round() })
	return s
end

-- A flat scallop, the Shells money.
local function shellGlyph(parent: GuiObject, size: number, pos: UDim2, z: number): Frame
	local h = Glyphs.holder({ AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(size, size), ZIndex = z })
	h.Parent = parent
	Glyphs.shell(h)
	return h
end

-- The picture of a reward: the 3D item if there is a bonus, else the Shells scallop.
local function rewardIcon(parent: GuiObject, kind: string, i: number, size: number, y: number, spin: boolean): Instance
	local bonus = bonusOf(kind, i)
	local box = new("Frame", { Parent = parent, Name = "Pic", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = parent.ZIndex + 1 })
	if bonus then
		local vf = Icons.make(bonus.item, box, UDim2.fromScale(1, 1))
		vf.ZIndex = box.ZIndex
		if spin then
			Icons.wobble(vf)
		end
		-- a small shell tucked in the corner: shells come too
		shellGlyph(box, math.floor(size * 0.42), UDim2.fromScale(0.86, 0.84), box.ZIndex + 2)
	else
		local vf = Icons.make("icon_shells", box, UDim2.fromScale(1, 1))
		vf.ZIndex = box.ZIndex
		if spin then
			Icons.wobble(vf)
		end
	end
	return box
end

-- A wooden plaque with a big green Claim button and a soft gold glow that breathes.
local function claimButton(parent: GuiObject, props, onClick: () -> ())
	local glow = new("Frame", { Parent = parent, Name = "Glow", AnchorPoint = props.AnchorPoint, Position = props.Position, Size = props.Size + UDim2.fromOffset(14, 14), BackgroundColor3 = GOLD_GLOW, BackgroundTransparency = 0.5, ZIndex = (props.ZIndex or 3) - 1 }, { UIKit.corner(12) })
	glow.Position = props.Position + UDim2.fromOffset((props.AnchorPoint.X - 0.5) * 14, (props.AnchorPoint.Y - 0.5) * 14)
	props.BackgroundColor3 = C.good
	props.TextScaled = false
	local b = UIKit.button(props, onClick)
	b.ClipsDescendants = true
	-- a shine that sweeps across now and then
	local shine = new("Frame", { Parent = b, Name = "Shine", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.3, 0.5), Size = UDim2.new(0, 22, 2, 0), Rotation = 20, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = b.ZIndex })
	table.insert(ui.pulses, function(t)
		local k = (t % 2.2) / 0.7
		shine.Position = UDim2.fromScale(-0.3 + math.min(k, 1) * 1.6, 0.5)
		glow.BackgroundTransparency = 0.45 + math.sin(t * 4) * 0.2
	end)
	return b
end

-- Claim ---------------------------------------------------------------------------

local function claim(kind: string, index: number, button: GuiButton?)
	if pending then
		return
	end
	pending = { kind = kind, index = index }
	holdUntil = os.clock() + 1.5 -- keep the counter still until the shells land
	Audio.play("Click")
	if button then
		button.Active = false
		button.Text = "..."
	end
	Remotes.RewardRequest:FireServer(kind, index)
	task.delay(2, function()
		pending = nil
	end)
end

-- Panel ---------------------------------------------------------------------------

local TAB_NAMES = { "Daily", "Playtime" }

local function buildDaily(body: Frame)
	local today = trackDay()
	label({ Parent = body, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 20), Text = "Log in each day for a bigger reward. Missing a day keeps your streak.", TextScaled = false, TextSize = 15, ZIndex = 3 })
	-- The week: seven tiles.
	local W, GAP = 78, 6
	local row = new("Frame", { Parent = body, Position = UDim2.new(0.5, -(W * 7 + GAP * 6) / 2, 0, 30), Size = UDim2.fromOffset(W * 7 + GAP * 6, 116), BackgroundTransparency = 1, ZIndex = 3 })
	for i, amount in DAILY do
		local claimed, ready = dayClaimed(i), state.dailyReady and i == today
		local isNext = not state.dailyReady and i == today % #DAILY + 1
		local big = Config.Rewards.DailyItems[i] ~= nil
		local tile = new("Frame", {
			Parent = row, Name = "Day" .. i, Position = UDim2.fromOffset((i - 1) * (W + GAP), 0), Size = UDim2.fromOffset(W, 116),
			BackgroundColor3 = if claimed then C.cardLocked elseif big then C.plank else C.card, ZIndex = 4,
		}, {
			UIKit.corner(8),
			new("UIStroke", { Name = "Edge", Color = if ready then C.gold elseif big then C.brass else C.wood, Thickness = if ready then 3 else 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			new("UIScale", { Name = "Pop" }),
		})
		if ready then
			local glow = new("Frame", { Parent = row, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((i - 1) * (W + GAP) + W / 2, 58), Size = UDim2.fromOffset(W + 16, 132), BackgroundColor3 = GOLD_GLOW, ZIndex = 3 }, { UIKit.corner(12) })
			local pop = tile:FindFirstChild("Pop") :: UIScale
			table.insert(ui.pulses, function(t)
				glow.BackgroundTransparency = 0.5 + math.sin(t * 4) * 0.2
				pop.Scale = 1 + math.sin(t * 4) * 0.035
			end)
		end
		label({ Parent = tile, Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 18), Text = if ready then "Today" elseif isNext then "Tomorrow" else "Day " .. i, TextColor3 = if ready then C.gold else C.text, TextScaled = false, TextSize = if isNext then 13 else 16, ZIndex = 5 })
		local pic = rewardIcon(tile, "daily", i, 50, 26, ready) :: Frame
		label({ Parent = tile, Position = UDim2.fromOffset(0, 82), Size = UDim2.new(1, 0, 0, 22), Text = "+" .. amount, TextColor3 = C.gold, TextScaled = false, TextSize = 20, ZIndex = 5 })
		if claimed then
			for _, d in pic:GetDescendants() do
				if d:IsA("ViewportFrame") then
					d.ImageTransparency = 0.45
				end
			end
			stamp(tile, 34, 8).Position = UDim2.fromScale(0.5, 0.42)
		end
		ui.sources["daily" .. i] = tile
	end
	-- Today's reward, up close.
	local card = UIKit.block({ Parent = body, Position = UDim2.fromOffset(0, 160), Size = UDim2.new(1, 0, 0, 132), ZIndex = 3 })
	local picBox = UIKit.block({ Parent = card, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(108, 108), BackgroundColor3 = C.cardDark, ZIndex = 4 })
	rewardIcon(picBox, "daily", if state.dailyReady then today else today % #DAILY + 1, 92, 8, true)
	local showDay = if state.dailyReady then today else today % #DAILY + 1
	local bonus = Config.Rewards.DailyItems[showDay]
	label({ Parent = card, Position = UDim2.fromOffset(136, 14), Size = UDim2.new(1, -350, 0, 22), Text = if state.dailyReady then "Day " .. showDay .. " reward" else "Tomorrow: Day " .. showDay, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 20, ZIndex = 5 })
	label({ Parent = card, Position = UDim2.fromOffset(136, 42), Size = UDim2.new(1, -350, 0, 32), Text = DAILY[showDay] .. " Shells", TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 30, ZIndex = 5 })
	label({ Parent = card, Position = UDim2.fromOffset(136, 80), Size = UDim2.new(1, -350, 0, 36), Text = if bonus then "+ " .. Items[bonus.item].name .. (if bonus.amount > 1 then " x" .. bonus.amount else "") else "Day 7 also gives a " .. Items[Config.Rewards.DailyItems[7].item].name .. ".", TextColor3 = if bonus then C.star else C.textLight, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextScaled = false, TextSize = if bonus then 18 else 14, ZIndex = 5 })
	if state.dailyReady then
		claimButton(card, { Parent = card, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0), Size = UDim2.fromOffset(190, 58), Text = "Claim", TextSize = 28, ZIndex = 6 }, function()
			claim("daily", today, nil)
		end)
	else
		local wait = UIKit.block({ Parent = card, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0), Size = UDim2.fromOffset(190, 70), BackgroundColor3 = C.wood, ZIndex = 5 })
		new("UIStroke", { Parent = wait, Color = C.brass, Thickness = 2 })
		label({ Parent = wait, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 18), Text = "Claimed today", TextScaled = false, TextSize = 16, ZIndex = 6 })
		local count = label({ Parent = wait, Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 28), Text = "", TextColor3 = C.gold, TextScaled = false, TextSize = 24, ZIndex = 6 })
		table.insert(ui.live, function()
			count.Text = "Next in " .. clock(state.resetAt - os.time())
		end)
	end
	local foot = label({ Parent = body, Position = UDim2.fromOffset(0, 300), Size = UDim2.new(1, 0, 0, 18), Text = "", TextColor3 = C.textLight, TextScaled = false, TextSize = 14, ZIndex = 3 })
	table.insert(ui.live, function()
		foot.Text = "Streak: " .. (if state.dailyReady then state.cycle % #DAILY else state.cycle) .. " of 7 days.  New day in " .. clock(state.resetAt - os.time()) ..  " (" .. DateTime.fromUnixTimestamp(state.resetAt):FormatLocalTime("LT", "en-us") .. " your time)."
	end)
end

local function buildPlaytime(body: Frame)
	local last = PLAY[#PLAY].seconds
	-- Header: today's active play, and the rule.
	label({ Parent = body, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0.5, 0, 0, 30), Text = "Played today", TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 22, ZIndex = 3 })
	local played = label({ Parent = body, Position = UDim2.fromOffset(150, 0), Size = UDim2.fromOffset(120, 30), Text = "", TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 26, ZIndex = 3 })
	local status = label({ Parent = body, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.new(0.5, 0, 0, 20), Text = "", TextXAlignment = Enum.TextXAlignment.Right, TextScaled = false, TextSize = 15, ZIndex = 3 })
	-- The track: one bar for the whole day, a notch at each milestone.
	local bar = new("Frame", { Parent = body, Position = UDim2.fromOffset(10, 48), Size = UDim2.new(1, -20, 0, 18), BackgroundColor3 = C.barBack, ZIndex = 3 }, { UIKit.corner(9), new("UIStroke", { Color = C.wood, Thickness = 2 }) })
	local fill = new("Frame", { Parent = bar, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.xp, BorderSizePixel = 0, ZIndex = 4 }, {
		UIKit.corner(9),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 200, 180)) }),
	})
	for i, r in PLAY do
		local x = r.seconds / last
		local ready, done = playReady(i), playClaimed(i)
		local notch = new("Frame", { Parent = bar, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.5), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = if done then C.good elseif ready then C.gold else C.cardDark, ZIndex = 6 }, {
			UIKit.round(),
			new("UIStroke", { Color = C.wood, Thickness = 2 }),
		})
		if i == #PLAY then
			notch.AnchorPoint = Vector2.new(1, 0.5)
			notch.Position = UDim2.new(1, 6, 0.5, 0)
		end
		label({ Parent = notch, Size = UDim2.fromScale(1, 1), Text = tostring(r.seconds // 60), TextScaled = false, TextSize = 13, ZIndex = 7 })
	end
	table.insert(ui.live, function()
		local s = playSeconds()
		played.Text = clock(s)
		fill.Size = UDim2.fromScale(s / last, 1)
		status.Text = if s >= last then "All done for today" elseif state.active then "Counting while you play" else "Paused: move to keep counting"
		status.TextColor3 = if state.active or s >= last then C.text else C.warn
	end)
	-- The three milestones.
	local CW, GAP = 186, 17
	for i, r in PLAY do
		local ready, done = playReady(i), playClaimed(i)
		local card = new("Frame", {
			Parent = body, Name = "Play" .. i, Position = UDim2.fromOffset((i - 1) * (CW + GAP), 84), Size = UDim2.fromOffset(CW, 206),
			BackgroundColor3 = if done then C.cardLocked else C.card, ZIndex = 4,
		}, {
			UIKit.corner(8),
			new("UIStroke", { Color = if ready then C.gold else C.wood, Thickness = if ready then 3 else 2 }),
			new("UIScale", { Name = "Pop" }),
		})
		if ready then
			local glow = new("Frame", { Parent = body, Position = UDim2.fromOffset((i - 1) * (CW + GAP) - 7, 77), Size = UDim2.fromOffset(CW + 14, 220), BackgroundColor3 = GOLD_GLOW, ZIndex = 3 }, { UIKit.corner(12) })
			table.insert(ui.pulses, function(t)
				glow.BackgroundTransparency = 0.5 + math.sin(t * 4) * 0.2
			end)
		end
		label({ Parent = card, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 22), Text = r.seconds // 60 .. " minutes", TextScaled = false, TextSize = 20, ZIndex = 5 })
		local picBack = UIKit.block({ Parent = card, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 36), Size = UDim2.fromOffset(84, 84), BackgroundColor3 = C.cardDark, ZIndex = 5 })
		rewardIcon(picBack, "playtime", i, 72, 6, ready)
		label({ Parent = card, Position = UDim2.fromOffset(0, 124), Size = UDim2.new(1, 0, 0, 22), Text = "+" .. r.shells .. " Shells", TextColor3 = C.gold, TextScaled = false, TextSize = 20, ZIndex = 5 })
		if r.item then
			label({ Parent = card, Position = UDim2.fromOffset(0, 146), Size = UDim2.new(1, 0, 0, 16), Text = "+ " .. Items[r.item].name, TextColor3 = C.star, TextScaled = false, TextSize = 14, ZIndex = 5 })
		end
		if done then
			stamp(card, 44, 8).Position = UDim2.new(0.5, 0, 0, 78)
			label({ Parent = card, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, 20), Text = "Claimed", TextColor3 = C.textLight, TextScaled = false, TextSize = 17, ZIndex = 5 })
		elseif ready then
			local b
			b = claimButton(card, { Parent = card, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(150, 36), Text = "Claim", TextSize = 20, ZIndex = 7 }, function()
				claim("playtime", i, b)
			end)
		else
			local mini = new("Frame", { Parent = card, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -28, 0, 22), BackgroundColor3 = C.barBack, ZIndex = 5 }, { UIKit.corner(6) })
			local mfill = new("Frame", { Parent = mini, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.xp, BorderSizePixel = 0, ZIndex = 6 }, { UIKit.corner(6) })
			local left = label({ Parent = mini, Size = UDim2.fromScale(1, 1), Text = "", TextScaled = false, TextSize = 14, ZIndex = 7 })
			table.insert(ui.live, function()
				local s = playSeconds()
				mfill.Size = UDim2.fromScale(math.clamp(s / r.seconds, 0, 1), 1)
				left.Text = clock(r.seconds - s) .. " left"
			end)
		end
		ui.sources["playtime" .. i] = card
	end
	local foot = label({ Parent = body, Position = UDim2.fromOffset(0, 300), Size = UDim2.new(1, 0, 0, 18), Text = "", TextColor3 = C.textLight, TextScaled = false, TextSize = 14, ZIndex = 3 })
	table.insert(ui.live, function()
		foot.Text = "Resets in " .. clock(state.resetAt - os.time()) .. ". Rewards you reach but forget are paid at the reset."
	end)
end

local function signature(): string
	local parts = { tab, state.cycle, tostring(state.dailyReady) }
	for i in PLAY do
		table.insert(parts, if playClaimed(i) then "c" elseif playReady(i) then "r" else "-")
	end
	return table.concat(parts, "|")
end

local function buildBody()
	ui.body:ClearAllChildren()
	ui.pulses, ui.live, ui.sources = {}, {}, {}
	if tab == "Daily" then
		buildDaily(ui.body)
	else
		buildPlaytime(ui.body)
	end
	for name, b in ui.tabs do
		b.BackgroundColor3 = if name == tab then C.plank else C.cardDark
		b.TextColor3 = if name == tab then C.gold else C.text
	end
	ui.signature = signature()
end

local function buildChrome(panel: Frame)
	ui = { panel = panel, tabs = {}, dots = {}, pulses = {}, live = {}, sources = {} }
	local row = new("Frame", { Parent = panel, Name = "Tabs", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(340, 38), BackgroundTransparency = 1, ZIndex = 3 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, name in TAB_NAMES do
		local b = UIKit.button({ Parent = row, LayoutOrder = i, Size = UDim2.fromOffset(150, 36), Text = name, TextScaled = false, TextSize = 20, ZIndex = 4 }, function()
			if tab ~= name then
				tab = name
				Audio.play("Click")
				buildBody()
			end
		end)
		ui.tabs[name] = b
		ui.dots[name] = dot(b, 6)
	end
	ui.body = new("Frame", { Parent = panel, Name = "RewardsBody", Position = UDim2.fromOffset(16, 80), Size = UDim2.new(1, -32, 1, -92), BackgroundTransparency = 1, ZIndex = 3 })
	local t0 = os.clock()
	local lastLive = 0
	ui.conn = RunService.Heartbeat:Connect(function()
		if not panel.Parent then
			ui.conn:Disconnect()
			return
		end
		if not panel.Visible or not state then
			return
		end
		local t = os.clock() - t0
		for _, f in ui.pulses do
			f(t)
		end
		if t - lastLive >= 0.25 then
			lastLive = t
			for _, f in ui.live do
				f()
			end
		end
	end)
end

function Rewards.render(panel: Frame, list: Instance?)
	if list and (list :: GuiObject).Visible then
		(list :: GuiObject).Visible = false
	end
	if not ui or ui.panel ~= panel then
		buildChrome(panel)
	end
	if not state then
		return
	end
	if ui.signature ~= signature() then
		buildBody()
	end
	for _, f in ui.live do
		f()
	end
	setDot(ui.dots.Daily, readyCount("Daily"))
	setDot(ui.dots.Playtime, readyCount("Playtime"))
end

-- Celebration -----------------------------------------------------------------------

local fxGui: ScreenGui? = nil
local function fxLayer(): ScreenGui
	if not fxGui or not fxGui.Parent then
		fxGui = new("ScreenGui", { Name = "RewardFx", ResetOnSpawn = false, DisplayOrder = 45, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	end
	return fxGui :: ScreenGui
end
local function centreOf(g: GuiObject): Vector2
	return g.AbsolutePosition + g.AbsoluteSize / 2
end
local function fadeAll(root: Instance, t: number, delay: number)
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, t, { TextTransparency = 1 }, nil, nil, delay)
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			tween(d, t, { BackgroundTransparency = 1 }, nil, nil, delay)
		elseif d:IsA("ViewportFrame") then
			tween(d, t, { ImageTransparency = 1 }, nil, nil, delay)
		elseif d:IsA("UIStroke") then
			tween(d, t, { Transparency = 1 }, nil, nil, delay)
		end
	end
end

local function celebrate(source: GuiObject, info)
	local gui = fxLayer()
	local k = UIKit.screenScale()
	local at = centreOf(source)
	local size = source.AbsoluteSize
	Audio.play("RewardClaim")

	-- The tile itself: a squash and a big bounce, then the stamp slams on.
	local pop = source:FindFirstChild("Pop") :: UIScale?
	if pop then
		pop.Scale = 1.3
		tween(pop, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	local st = source:FindFirstChild("Stamp")
	local stPop = st and st:FindFirstChild("Pop") :: UIScale?
	if stPop then
		stPop.Scale = 2.4
		tween(stPop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back, nil, 0.12)
	end

	-- A white flash over the tile.
	local flash = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.15, ZIndex = 5 }, { UIKit.corner(8) })
	tween(flash, 0.35, { BackgroundTransparency = 1, Size = UDim2.fromOffset(size.X * 1.15, size.Y * 1.15) })

	-- Gold rays turning slowly behind it.
	local L = 200 * k
	local rays = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(L * 2, L * 2), BackgroundTransparency = 1, ZIndex = 1 })
	for i = 0, 7 do
		new("Frame", { Parent = rays, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 26 * k, 1, 0), Rotation = i * 22.5, BackgroundColor3 = GOLD_GLOW, BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 1 }, {
			new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 1) }) }),
		})
	end
	local rayScale = new("UIScale", { Parent = rays, Scale = 0.3 })
	tween(rayScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(rays, 1.6, { Rotation = 70 }, Enum.EasingStyle.Linear)
	for _, r in rays:GetChildren() do
		if r:IsA("Frame") then
			tween(r, 0.6, { BackgroundTransparency = 1 }, nil, nil, 1)
		end
	end

	-- A ring that bursts outwards.
	local ring = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(size.Y * 0.6, size.Y * 0.6), BackgroundTransparency = 1, ZIndex = 4 }, { UIKit.round() })
	local ringLine = new("UIStroke", { Parent = ring, Color = C.gold, Thickness = 6 * k })
	tween(ring, 0.55, { Size = UDim2.fromOffset(size.Y * 2.6, size.Y * 2.6) })
	tween(ringLine, 0.55, { Transparency = 1, Thickness = 1 })

	-- Sparks: little gold and cream diamonds thrown out, falling and fading.
	local sparks = {}
	for _ = 1, 26 do
		local a = math.random() * math.pi * 2
		local speed = (220 + math.random() * 320) * k
		local s = (6 + math.random() * 7) * k
		local f = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(s, s), Rotation = 45, BackgroundColor3 = if math.random() < 0.6 then C.gold else Color3.fromRGB(255, 248, 225), BorderSizePixel = 0, ZIndex = 6 })
		table.insert(sparks, { f = f, p = at, v = Vector2.new(math.cos(a), math.sin(a) - 0.6) * speed, spin = (math.random() - 0.5) * 720, life = 0.8 + math.random() * 0.5 })
	end
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		local alive = false
		for _, s in sparks do
			if t < s.life then
				alive = true
				s.v += Vector2.new(0, 900 * k * dt)
				s.v *= 1 - 1.5 * dt
				s.p += s.v * dt
				s.f.Position = UDim2.fromOffset(s.p.X, s.p.Y)
				s.f.Rotation += s.spin * dt
				s.f.BackgroundTransparency = math.clamp((t / s.life - 0.55) / 0.45, 0, 1)
			elseif s.f.Parent then
				s.f:Destroy()
			end
		end
		if not alive then
			conn:Disconnect()
		end
	end)

	-- "+25 Shells" punches in above the tile and drifts up.
	local amount = label({ Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y - size.Y * 0.62), Size = UDim2.fromOffset(260 * k, 44 * k), Text = "+" .. info.shells .. " Shells", TextColor3 = C.gold, TextScaled = false, TextSize = math.floor(38 * k), ZIndex = 8 })
	local amountScale = new("UIScale", { Parent = amount, Scale = 0.2 })
	tween(amountScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(amount, 1.4, { Position = UDim2.fromOffset(at.X, at.Y - size.Y * 0.62 - 46 * k) }, Enum.EasingStyle.Quad, nil, 0.3)
	tween(amount, 0.4, { TextTransparency = 1 }, nil, nil, 1.3)

	-- Shells fly up into the counter. It waits until the first one lands.
	local target = targets.shells
	local flyTime = 0.6
	if target and target.Parent then
		local goal = centreOf(target)
		local n = math.clamp(math.floor(info.shells / 5), 5, 14)
		holdUntil = os.clock() + 0.25 + flyTime
		for i = 1, n do
			task.delay(0.03 * i, function()
				local coin = shellGlyph(gui, 30 * k, UDim2.fromOffset(at.X, at.Y), 7)
				local a = math.random() * math.pi * 2
				local burst = at + Vector2.new(math.cos(a), math.sin(a)) * (40 + math.random() * 50) * k
				tween(coin, 0.25, { Position = UDim2.fromOffset(burst.X, burst.Y) }, Enum.EasingStyle.Quad)
				task.wait(0.25)
				-- curve up and over to the counter
				local ctrl = Vector2.new((burst.X + goal.X) / 2 + (math.random() - 0.5) * 120 * k, math.min(burst.Y, goal.Y) - 80 * k)
				local start = os.clock()
				while true do
					local u = math.min(1, (os.clock() - start) / flyTime)
					local e = u * u
					local p = (1 - e) ^ 2 * burst + 2 * (1 - e) * e * ctrl + e * e * goal
					coin.Position = UDim2.fromOffset(p.X, p.Y)
					coin.Size = UDim2.fromOffset(30 * k * (1 - 0.35 * e), 30 * k * (1 - 0.35 * e))
					if u >= 1 then
						break
					end
					RunService.RenderStepped:Wait()
				end
				coin:Destroy()
				local s = Audio.play("RewardCoin")
				if s then
					s.PlaybackSpeed = 1 + math.min(i, 12) * 0.045
				end
			end)
		end
	else
		holdUntil = 0
	end

	-- A bonus item: pops out big with a wobble, then drops into the Inventory button.
	if info.item and Items[info.item] then
		task.delay(0.35, function()
			Audio.play("RewardItem")
			local S = 120 * k
			local holder = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y - 10 * k), Size = UDim2.fromOffset(S, S), BackgroundTransparency = 1, ZIndex = 9 })
			local glow = new("Frame", { Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.15, 1.15), BackgroundColor3 = GOLD_GLOW, BackgroundTransparency = 0.35, ZIndex = 9 }, { UIKit.round() })
			local vf = Icons.make(info.item, holder, UDim2.fromScale(1, 1))
			vf.ZIndex = 10
			Icons.wobble(vf)
			local name = label({ Parent = holder, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(240 * k, 28 * k), Text = Items[info.item].name .. (if (info.amount or 1) > 1 then " x" .. info.amount else ""), TextColor3 = C.star, TextScaled = false, TextSize = math.floor(24 * k), ZIndex = 11 })
			local sc = new("UIScale", { Parent = holder, Scale = 0 })
			holder.Rotation = -18
			tween(sc, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
			tween(holder, 0.6, { Rotation = 0 }, Enum.EasingStyle.Elastic)
			task.wait(1.1)
			local bag = targets.bag
			if bag and bag.Parent then
				local goal = centreOf(bag)
				name:Destroy()
				glow:Destroy()
				tween(holder, 0.5, { Position = UDim2.fromOffset(goal.X, goal.Y), Rotation = 25 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				tween(sc, 0.5, { Scale = 0.3 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.wait(0.5)
				local juice = bag:FindFirstChild("Juice") :: UIScale?
				if juice then
					juice.Scale = 1.3
					tween(juice, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
				end
				Audio.play("Pickup")
			else
				fadeAll(holder, 0.4, 0)
				task.wait(0.4)
			end
			holder:Destroy()
		end)
	end

	task.delay(2.2, function()
		flash:Destroy()
		rays:Destroy()
		ring:Destroy()
		amount:Destroy()
	end)
end

-- API -------------------------------------------------------------------------------

function Rewards.set(value)
	state = value
	syncedAt = os.clock()
end

-- After the panel has been redrawn for new state: the menu dot, and the celebration
-- for a claim the server just paid (on the freshly drawn, now claimed, tile).
function Rewards.afterSet()
	if not state then
		return
	end
	setDot(targets.badgeDot, readyCount())
	local info = state.claim
	state.claim = nil
	if info then
		pending = nil
		local source = ui and ui.sources[info.kind .. info.index]
		if source and ui.panel.Visible then
			celebrate(source, info)
		else
			holdUntil = 0
		end
	end
end

function Rewards.setTargets(t)
	targets = t
	if t.badge then
		local d = dot(t.badge, 6)
		d.Position = UDim2.new(1, -2, 0, 2)
		targets.badgeDot = d
		-- a little bob so it gets noticed
		local base = d.Position
		task.spawn(function()
			while d.Parent do
				if d.Visible then
					tween(d, 0.35, { Position = base - UDim2.fromOffset(0, 4) }, Enum.EasingStyle.Quad)
					task.wait(0.35)
					tween(d, 0.35, { Position = base }, Enum.EasingStyle.Bounce)
					task.wait(1.6)
				else
					task.wait(0.5)
				end
			end
		end)
	end
end

-- How long the Shells counter should wait before counting up (shells still in flight).
function Rewards.shellsHeldFor(): number
	return math.max(0, holdUntil - os.clock())
end

return Rewards
