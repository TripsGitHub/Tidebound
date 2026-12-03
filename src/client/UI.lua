-- The HUD: XP bar and compass (top), target bar (what you're hitting and its HP),
-- menu buttons, hotbar, Health/Bag/Hunger, pickup prompt, notices, pickup feed,
-- "+XP" popups, build bar, and the Quest Board / Trader panels.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rewards = require(script.Parent.Rewards)
local NpcDialogue = require(script.Parent.NpcDialogue)
local Items = require(Shared.Items)
local QuestList = require(Shared.Quests)
local Recipes = require(Shared.Recipes)
local Release = require(Shared.Release)
local ShopList = require(Shared.Shop)
local StoreList = require(Shared.Store)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local Glyphs = require(script.Parent.Glyphs)
local Favourites = require(script.Parent.Favourites)
local Hover = require(script.Parent.Hover)
local Settings = require(script.Parent.Settings)
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local C = UIKit.Colors
local new, label, button, corner, stroke = UIKit.new, UIKit.label, UIKit.button, UIKit.corner, UIKit.stroke

local player = Players.LocalPlayer
local UI = {}
local rgbAir = Color3.fromRGB(104, 176, 206)

local gui: ScreenGui
local state = { items = {}, equipped = nil, armour = {}, bagSize = Config.BaseBagSize }
local questProgress, questClaimed = {}, {}
local callbacks: any = {}

local hotbar: Frame
local compass: Frame
local compassMarks: { { label: TextLabel, deg: number } } = {}
local targetFrame: Frame
local targetName: TextLabel
local targetFill: Frame
local targetHp: TextLabel
local promptFrame: Frame
local promptName: TextLabel
local promptKeys: Frame
local promptKeyFor = ""
local selectedDrop: Model? = nil -- the drop you clicked; its prompt stays up
local promptTarget: Model? = nil
local popupLayer: Frame
local popup: (string, Color3) -> ()
local lastHit: Model? = nil
local lastHitAt = 0
local noticeList: Frame
local feedList: Frame
local buildBar: Frame
local buildName: TextLabel
local buildStatus: TextLabel
local buildHint: TextLabel
local buildSizeRow: Frame
local xpFill: Frame
local xpText: TextLabel
local levelLeft: TextLabel
local levelRight: TextLabel
local bars = {}
local panels: { [string]: Frame } = {}
local panelLists: { [string]: ScrollingFrame } = {}
local openPanel: string? = nil

UI.root = nil :: ScreenGui?

-- Hotbar -------------------------------------------------------------------------

-- How many hotbar slots you have: more as you level up (Config.HotbarSlots).
function UI.hotbarSize(): number
	return Config.hotbarSlotsFor(Players.LocalPlayer:GetAttribute("Level") or 1)
end

-- Slot -> item for the bar. Your slots stay where you put them (see Favourites.lua):
-- drag from the bag or between slots to arrange them; new tools, food, buildables and
-- crates drop into the first empty slot and stay there.
function UI.hotbarIds(): { [number]: string }
	local size = UI.hotbarSize()
	local ids = {}
	for id, count in state.items do
		local kind = Items[id] and Items[id].kind
		if count > 0 and (kind == "tool" or kind == "food" or kind == "placeable" or kind == "crate") then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return Items[a].order < Items[b].order
	end)
	return Favourites.layout(size, function(id)
		return (state.items[id] or 0) > 0 and Items[id] ~= nil
	end, ids)
end

-- Dragging an item onto the bar ---------------------------------------------------
-- A drag belongs to the one finger or mouse press that started it and follows only
-- that input. It always ends: when that input lifts, or, if the lift is lost (the
-- finger slid off onto another button or out of the window), as soon as the press is
-- seen to be over. On phones a drag starts only after holding still for a moment, so
-- scrolling the bag or swiping the camera never picks an item up.
local slotButtons: { [number]: GuiObject } = {}
type Drag = { id: string, start: Vector2, at: number, ghost: GuiObject?, from: number?, input: InputObject?, touch: boolean }
local drag: Drag? = nil
local dragEndedAt = 0
local TOUCH_HOLD = 0.28 -- seconds a finger rests on an item before it lifts
local TOUCH_SLIP = 14 -- pixels a finger may wander while resting; more is a scroll
local MOUSE_START = 8 -- pixels the mouse moves before the item lifts

function UI.hotbarSlotAt(pos: Vector2): number?
	for i, b in slotButtons do
		if b.Parent then
			local p, sz = b.AbsolutePosition, b.AbsoluteSize
			if pos.X >= p.X - 4 and pos.X <= p.X + sz.X + 4 and pos.Y >= p.Y - 10 and pos.Y <= p.Y + sz.Y + 4 then
				return i
			end
		end
	end
	return nil
end

local function mouseAt(): Vector2
	return UserInputService:GetMouseLocation() - game:GetService("GuiService"):GetGuiInset()
end
-- Where this drag's own pointer is (a touch's position is already in GUI space).
local function dragPos(d: Drag): Vector2
	if d.touch and d.input then
		return Vector2.new(d.input.Position.X, d.input.Position.Y)
	end
	return mouseAt()
end

-- Start dragging an item (from a bag card or a slot). `input` is the press that
-- started it; without one the mouse is assumed.
function UI.beginDrag(id: string, _start: Vector2?, from: number?, input: InputObject?)
	if drag and drag.ghost then
		drag.ghost:Destroy()
	end
	local touch = input ~= nil and input.UserInputType == Enum.UserInputType.Touch
	local d: Drag = { id = id, start = Vector2.zero, at = os.clock(), from = from, input = input, touch = touch }
	d.start = dragPos(d)
	drag = d
end

function UI.justDragged(): boolean
	return os.clock() - dragEndedAt < 0.15
end

-- The dragged item lives on its own unscaled layer, so it sits exactly under the
-- pointer whatever the HUD's scale is.
local dragLayer: ScreenGui? = nil
local function lift(d: Drag)
	if not dragLayer then
		dragLayer = new("ScreenGui", { Name = "HotbarDrag", ResetOnSpawn = false, DisplayOrder = 60, IgnoreGuiInset = false, Parent = player:WaitForChild("PlayerGui") })
	end
	local px = 62
	local slot1 = slotButtons[1]
	if slot1 and slot1.Parent then
		px = slot1.AbsoluteSize.X
	end
	local g = new("Frame", { Parent = dragLayer, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(px, px), BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, ZIndex = 50, Active = false }, { UIKit.round(), stroke(C.star, 3) })
	local vf = Icons.make(d.id, g, UDim2.fromScale(0.82, 0.82), UDim2.fromScale(0.5, 0.5))
	vf.AnchorPoint = Vector2.new(0.5, 0.5)
	vf.ZIndex = 51
	Icons.spin(vf, 1.6)
	-- Lifted with a little pop so you can feel it come off.
	local pop = new("UIScale", { Parent = g, Scale = 0.7 })
	TweenService:Create(pop, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = if d.touch then 1.15 else 1 }):Play()
	d.ghost = g
end

local function finishDrag(d: Drag)
	if drag == d then
		drag = nil
	end
	if not d.ghost then
		return
	end
	d.ghost:Destroy()
	d.ghost = nil
	dragEndedAt = os.clock()
	local at = UI.hotbarSlotAt(dragPos(d))
	if at then
		Favourites.place(d.id, at)
	elseif d.from then
		-- Dragged off the bar: take it out of its slot.
		Favourites.remove(d.id)
	end
end

local function cancelDrag(d: Drag)
	if drag == d then
		drag = nil
	end
	if d.ghost then
		d.ghost:Destroy()
		d.ghost = nil
		dragEndedAt = os.clock()
	end
end

RunService.RenderStepped:Connect(function()
	local d = drag
	if not d then
		return
	end
	-- The press is over even if its "ended" event was swallowed somewhere.
	local over = if d.input then (d.input.UserInputState == Enum.UserInputState.End or d.input.UserInputState == Enum.UserInputState.Cancel) else not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	if d.input and not d.touch and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		over = true
	end
	if over then
		finishDrag(d)
		return
	end
	local pos = dragPos(d)
	if not d.ghost then
		local moved = (pos - d.start).Magnitude
		if d.touch then
			if moved > TOUCH_SLIP then
				cancelDrag(d) -- a scroll or a camera swipe, not a drag
				return
			elseif os.clock() - d.at >= TOUCH_HOLD then
				lift(d)
			end
		elseif moved > MOUSE_START then
			lift(d)
		end
	end
	if d.ghost then
		d.ghost.Position = UDim2.fromOffset(pos.X, pos.Y)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local d = drag
	if not d then
		return
	end
	if input == d.input or (not d.input and input.UserInputType == Enum.UserInputType.MouseButton1) then
		finishDrag(d)
	end
end)

-- The selected slot's background shows what the held item is made of, kept soft so
-- it sits behind the item instead of shouting over it. Every tier has its own look:
--   wood      warm grain with embers drifting up
--   stone     speckled granite with a slow cool sheen
--   silver    brushed metal, bands turning, a crisp glint
--   gold      polished and shiny: a bright hotspot circling, a glint and sparkles
--   sunsteel  molten red-gold that churns, with sparks rising
--   diamond   pale glass cut into facets that turn slowly, hairline cracks, glints
--   amethyst  violet crystal spikes growing from the bottom, shimmering
--   obsidian  black volcanic glass with glowing magma cracks and a glassy sheen
--   lunar     a night sky in glass: facets, a crescent moon orbiting, stars
--   tidecaller deep sea: rising waves and bubbles under a turning gold ring
--   slime     green goo with blobs bubbling up
--   anything else (boss gear, the Rock...) a soft gold glow
local Tiers = require(Shared.Tiers)
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local function loop(obj: Instance, info: TweenInfo, goal)
	TweenService:Create(obj, info, goal):Play()
end
local function spinForever(obj: GuiObject, period: number, dir: number?)
	obj.Rotation = 0
	loop(obj, TweenInfo.new(period, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 * (dir or 1) })
end
local function spinGradient(g: UIGradient, period: number)
	g.Rotation = 0
	loop(g, TweenInfo.new(period, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 })
end
local function pulse(obj: GuiObject, prop: string, to: number, period: number, delay: number?)
	loop(obj, TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, delay or 0), { [prop] = to })
end
local function disc(parent: Instance, colour: Color3, alpha: number, z: number?, scale: number?): Frame
	local s = scale or 1
	return new("Frame", { Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(s, s), BackgroundColor3 = colour, BackgroundTransparency = alpha, BorderSizePixel = 0, ZIndex = z or 2 }, { UIKit.round() })
end
local function dot(parent: Instance, x: number, y: number, px: number, colour: Color3, alpha: number): Frame
	return new("Frame", { Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(px, px), BackgroundColor3 = colour, BackgroundTransparency = alpha, BorderSizePixel = 0, ZIndex = 3 }, { UIKit.round() })
end
-- A thin straight line through (x, y) (slot scale), `len` of the slot long.
local function line(parent: Instance, x: number, y: number, len: number, thick: number, rot: number, colour: Color3, alpha: number): Frame
	return new("Frame", { Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.new(len, 0, 0, thick), Rotation = rot, BackgroundColor3 = colour, BackgroundTransparency = alpha, BorderSizePixel = 0, ZIndex = 3 })
end
local function gradient(parent: Instance, keys: { { number } | any }, rotation: number?): UIGradient
	local seq = {}
	for _, k in keys do
		table.insert(seq, ColorSequenceKeypoint.new(k[1], k[2]))
	end
	return new("UIGradient", { Parent = parent, Color = ColorSequence.new(seq), Rotation = rotation or 0 })
end
-- A bright streak that sweeps across every so often.
local function glint(fx: Instance, colour: Color3, every: number, rot: number?)
	local g = disc(fx, colour, 0, 4)
	local gg = new("UIGradient", {
		Parent = g,
		Rotation = rot or 30,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1) }),
		Offset = Vector2.new(-1, 0),
	})
	loop(gg, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1, false, every), { Offset = Vector2.new(1, 0) })
end
-- A four-point star that flashes on and off.
local function twinkle(fx: Instance, x: number, y: number, px: number, colour: Color3, period: number, delay: number)
	local s = label({ Parent = fx, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(px, px), Text = "✦", TextColor3 = colour, TextScaled = true, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 4 })
	local sc = new("UIScale", { Parent = s, Scale = 0.3 })
	local info = TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, delay)
	loop(s, info, { TextTransparency = 0.05, Rotation = 45 })
	loop(sc, info, { Scale = 1 })
end
-- Little motes that drift up from the bottom and fade, one after another.
local function rising(fx: Frame, colour: Color3, count: number, px: number, period: number)
	for k = 1, count do
		local x = 0.3 + ((k * 0.37) % 0.4)
		local m = dot(fx, x, 0.85, px, colour, 0.1)
		local info = TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1, false, (k - 1) * period / count)
		loop(m, info, { Position = UDim2.fromScale(x + ((k % 2) * 2 - 1) * 0.08, 0.15), BackgroundTransparency = 1 })
	end
end
-- A layer that turns slowly; anything put in it circles the slot's centre.
local function turning(fx: Instance, period: number, dir: number?): Frame
	local f = new("Frame", { Parent = fx, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 })
	spinForever(f, period, dir)
	return f
end
-- A line between two points (slot scale).
local function edge(parent: Instance, x1: number, y1: number, x2: number, y2: number, thick: number, colour: Color3, alpha: number): Frame
	local dx, dy = x2 - x1, y2 - y1
	return line(parent, (x1 + x2) / 2, (y1 + y2) / 2, math.sqrt(dx * dx + dy * dy), thick, math.deg(math.atan2(dy, dx)), colour, alpha)
end
-- A cut gem seen from above, like a brilliant: an eight-sided girdle, a square table
-- in the middle and the facet lines between them. It turns slowly.
local function facets(fx: Instance, colour: Color3, period: number)
	local layer = turning(fx, period)
	local function at(r: number, deg: number): (number, number)
		return 0.5 + math.cos(math.rad(deg)) * r, 0.5 + math.sin(math.rad(deg)) * r
	end
	local R, T = 0.4, 0.19
	for k = 0, 7 do
		local x1, y1 = at(R, k * 45 + 22.5)
		local x2, y2 = at(R, k * 45 + 67.5)
		edge(layer, x1, y1, x2, y2, 2, colour, 0.35)
	end
	for k = 0, 3 do
		local tx, ty = at(T, k * 90 + 45)
		local nx, ny = at(T, k * 90 + 135)
		edge(layer, tx, ty, nx, ny, 2, colour, 0.3)
		for _, off in { -22.5, 22.5 } do
			local ox, oy = at(R, k * 90 + 45 + off)
			edge(layer, tx, ty, ox, oy, 1, colour, 0.55)
		end
	end
	return layer
end
-- Hairline cracks, for things that look like they'd shatter.
local function cracks(fx: Instance, colour: Color3)
	for _, c in { { 0.26, 0.4, 0.14, 35 }, { 0.3, 0.33, 0.08, -50 }, { 0.74, 0.64, 0.12, -30 } } do
		line(fx, c[1], c[2], c[3], 1, c[4], colour, 0.45)
	end
end

local function tierFx(slot: GuiObject, id: string)
	local tier = Tiers.split(id)
	local fx = new("Frame", { Parent = slot, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1, ZIndex = 0 })
	if not tier then
		local glow = disc(fx, C.star, 0.8)
		pulse(glow, "BackgroundTransparency", 0.93, 1.2)
		return
	end
	local style = tier.id
	local plate, accent = tier.plate, tier.accent
	local light = plate:Lerp(WHITE, 0.45)
	local dark = plate:Lerp(BLACK, 0.35)
	local base = disc(fx, WHITE, 0.5, 1)
	if style == "wood" then
		gradient(base, { { 0, dark }, { 0.5, plate }, { 1, dark } }, 90)
		for k = 1, 3 do -- grain
			line(fx, 0.5, 0.25 + k * 0.13, 0.6 - math.abs(k - 2) * 0.15, 1, -6 + k * 4, dark, 0.45)
		end
		rising(fx, Color3.fromRGB(255, 150, 60), 4, 4, 1.8)
	elseif style == "stone" then
		gradient(base, { { 0, dark }, { 1, light } }, 45)
		for k = 1, 14 do -- speckles
			dot(fx, 0.22 + ((k * 0.41) % 0.56), 0.22 + ((k * 0.67) % 0.56), 2 + (k % 3), if k % 2 == 0 then light else dark, 0.35)
		end
		local sheen = disc(fx, WHITE, 0.7)
		spinGradient(gradient(sheen, { { 0, dark }, { 0.5, light }, { 1, dark } }), 7)
	elseif style == "silver" then
		base.BackgroundTransparency = 0.35
		local g = gradient(base, { { 0, dark }, { 0.2, light }, { 0.35, plate }, { 0.5, WHITE }, { 0.65, plate }, { 0.8, light }, { 1, dark } })
		spinGradient(g, 5)
		for k = 1, 4 do -- brushed lines
			line(fx, 0.5, 0.2 + k * 0.12, 0.7, 1, 0, WHITE, 0.75)
		end
		glint(fx, WHITE, 1.6)
	elseif style == "gold" then
		-- Polished: deep and bright bands, a hot white highlight circling the rim,
		-- a glint and a few sparkles.
		base.BackgroundTransparency = 0.25
		spinGradient(gradient(base, { { 0, Color3.fromRGB(150, 96, 30) }, { 0.25, Color3.fromRGB(255, 226, 120) }, { 0.45, Color3.fromRGB(200, 140, 40) }, { 0.6, Color3.fromRGB(255, 244, 190) }, { 0.8, Color3.fromRGB(190, 128, 36) }, { 1, Color3.fromRGB(150, 96, 30) } }), 6)
		local orbit = turning(fx, 3.2)
		local hot = dot(orbit, 0.5, 0.2, 14, WHITE, 0.35)
		new("UIGradient", { Parent = hot, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) })
		glint(fx, WHITE, 1.2, 40)
		twinkle(fx, 0.28, 0.3, 12, WHITE, 0.6, 0.1)
		twinkle(fx, 0.74, 0.68, 10, Color3.fromRGB(255, 240, 180), 0.7, 0.6)
	elseif style == "sunsteel" then
		base.BackgroundTransparency = 0.3
		spinGradient(gradient(base, { { 0, Color3.fromRGB(110, 16, 12) }, { 0.3, plate }, { 0.5, Color3.fromRGB(255, 170, 60) }, { 0.7, plate }, { 1, Color3.fromRGB(110, 16, 12) } }), 3.5)
		local heat = disc(fx, accent, 0.7, 0, 0.75)
		pulse(heat, "BackgroundTransparency", 0.95, 0.5)
		rising(fx, Color3.fromRGB(255, 210, 90), 5, 3, 1.1)
		glint(fx, Color3.fromRGB(255, 230, 160), 1.4)
	elseif style == "diamond" then
		-- Pale glass cut into facets, turning slowly; hairline cracks make it look
		-- like it could shatter, and sharp white glints flash at the points.
		base.BackgroundTransparency = 0.3
		gradient(base, { { 0, Color3.fromRGB(150, 225, 240) }, { 0.5, Color3.fromRGB(60, 160, 200) }, { 1, Color3.fromRGB(190, 245, 255) } }, 60)
		facets(fx, WHITE, 14)
		cracks(fx, WHITE)
		local core = disc(fx, WHITE, 0.85, 0, 0.35)
		pulse(core, "BackgroundTransparency", 0.97, 1.4)
		twinkle(fx, 0.3, 0.26, 14, WHITE, 0.35, 0)
		twinkle(fx, 0.75, 0.4, 11, Color3.fromRGB(210, 255, 255), 0.4, 0.5)
		twinkle(fx, 0.45, 0.78, 12, WHITE, 0.3, 0.9)
		glint(fx, WHITE, 2.2, 60)
	elseif style == "amethyst" then
		base.BackgroundTransparency = 0.45
		gradient(base, { { 0, Color3.fromRGB(60, 20, 100) }, { 1, plate } }, 90)
		-- Crystal spikes fanning up from the bottom.
		for k = -2, 2 do
			local spike = line(fx, 0.5 + k * 0.1, 0.62 - (2 - math.abs(k)) * 0.04, 0.42 - math.abs(k) * 0.06, 6, 90 + k * 14, accent, 0.45)
			pulse(spike, "BackgroundTransparency", 0.75, 0.9, (k + 2) * 0.15)
		end
		local glow = disc(fx, accent, 0.75, 0, 0.8)
		pulse(glow, "BackgroundTransparency", 0.95, 0.8)
		twinkle(fx, 0.7, 0.3, 11, accent, 0.5, 0.2)
	elseif style == "obsidian" then
		base.BackgroundTransparency = 0.2
		gradient(base, { { 0, Color3.fromRGB(10, 10, 16) }, { 0.5, plate }, { 1, Color3.fromRGB(10, 10, 16) } }, 120)
		-- Magma cracks that glow and fade.
		for _, c in { { 0.4, 0.45, 0.4, 30 }, { 0.6, 0.6, 0.34, -40 }, { 0.5, 0.3, 0.2, 80 }, { 0.36, 0.7, 0.18, -10 } } do
			local crack = line(fx, c[1], c[2], c[3], 2, c[4], accent, 0.15)
			pulse(crack, "BackgroundTransparency", 0.7, 0.8, c[1])
		end
		glint(fx, Color3.fromRGB(170, 170, 200), 1.8, 45)
	elseif style == "lunar" then
		-- A night sky in glass: deep teal, slow facets, a crescent moon circling,
		-- stars, and fine cracks.
		base.BackgroundTransparency = 0.15
		gradient(base, { { 0, Color3.fromRGB(8, 30, 48) }, { 0.65, Color3.fromRGB(16, 90, 96) }, { 1, plate } }, 90)
		facets(fx, Color3.fromRGB(220, 255, 240), 20)
		cracks(fx, accent)
		local orbit = turning(fx, 9)
		local moon = dot(orbit, 0.5, 0.2, 14, accent, 0.05)
		dot(moon, 0.72, 0.38, 12, plate:Lerp(BLACK, 0.2), 0)
		for k = 1, 4 do
			twinkle(fx, 0.2 + ((k * 0.43) % 0.6), 0.25 + ((k * 0.29) % 0.5), 9, accent, 0.5 + k * 0.1, k * 0.3)
		end
		local glow = disc(fx, accent, 0.82, 0, 0.6)
		pulse(glow, "BackgroundTransparency", 0.96, 1.6)
	elseif style == "tidecaller" then
		base.BackgroundTransparency = 0.3
		local waves = gradient(base, { { 0, Color3.fromRGB(8, 24, 70) }, { 0.3, plate }, { 0.5, accent }, { 0.7, plate }, { 1, Color3.fromRGB(8, 24, 70) } }, 90)
		waves.Offset = Vector2.new(0, 0.6)
		loop(waves, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset = Vector2.new(0, -0.6) })
		rising(fx, Color3.fromRGB(200, 255, 240), 5, 4, 1.6)
		local ring = turning(fx, 6)
		local r = disc(ring, WHITE, 1, 0, 0.92)
		local st = new("UIStroke", { Parent = r, Color = tier.trim, Thickness = 2, Transparency = 0.1 })
		new("UIGradient", { Parent = st, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 0) }) })
	elseif style == "slime" then
		base.BackgroundTransparency = 0.4
		gradient(base, { { 0, Color3.fromRGB(40, 110, 40) }, { 1, light } }, 90)
		for k = 1, 4 do
			local x = 0.28 + k * 0.11
			local blob = dot(fx, x, 0.75, 8 + (k % 2) * 4, accent, 0.3)
			local info = TweenInfo.new(1.4 + k * 0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1, false, k * 0.3)
			loop(blob, info, { Position = UDim2.fromScale(x, 0.25), BackgroundTransparency = 1, Size = UDim2.fromOffset(16, 16) })
		end
	else
		gradient(base, { { 0, dark }, { 0.5, light }, { 1, dark } })
		if tier.glow then
			local halo = disc(fx, accent, 0.75)
			pulse(halo, "BackgroundTransparency", 0.95, 0.8)
		end
	end
	-- A thin dark ring inside the rim so the colour sits in the slot like a setting.
	new("UIStroke", { Parent = base, Color = dark, Thickness = 1.5, Transparency = 0.35 })
end

local lastSelected: { [string]: boolean } = {}
local SLOT = 66 -- hotbar slot size in pixels

local spinSince: { [string]: number } = {} -- when each held item started turning

-- Each slot is kept between updates and only redrawn when what it shows changes
-- (a different item, picked or not, starred or not). Stack and arrow counts are
-- written straight into the slot. Redrawing every slot on every bag change made the
-- bar twitch (the item pictures take a frame to draw) and, on phones, swallowed taps
-- when the button under the finger was swapped for a new one mid-tap.
type SlotCache = { holder: Frame, face: Frame?, key: string, count: TextLabel?, arrows: TextLabel? }
local slotCache: { [number]: SlotCache } = {}

local function isSelected(id: string?): boolean
	if not id then
		return false
	end
	local item = Items[id]
	return id == state.equipped or (item ~= nil and item.kind == "armour" and state.armour[item.slot] == id)
end

local function slotKey(id: string?): string
	if not id then
		return ""
	end
	return id .. "|" .. tostring(isSelected(id)) .. "|" .. tostring(Favourites.has(id))
end

local function setCounts(entry: SlotCache, id: string?)
	if not id then
		return
	end
	if entry.arrows then
		local arrows = state.items.arrow or 0
		entry.arrows.Text = tostring(arrows)
		entry.arrows.TextColor3 = if arrows > 0 then C.text else C.bad
	end
	if entry.count then
		local n = state.items[id] or 0
		entry.count.Text = if n > 1 then tostring(n) else ""
	end
end

-- Draws one slot's face: the round tan button, the item, its name above and its count.
local function buildFace(entry: SlotCache, i: number, id: string?): Frame
	local item = id and Items[id]
	local selected = isSelected(id)
	local face = new("Frame", { Parent = entry.holder, Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local slot = new("TextButton", {
		Parent = face,
		Name = "Slot",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(SLOT, SLOT),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = if id then UIKit.PANEL_ALPHA else 0.35,
		Text = "",
		AutoButtonColor = id ~= nil,
	}, { UIKit.round(), stroke(if selected then C.star else C.rim, if selected then 3 else 2) })
	-- A soft inner ring and a darker lower half give the slot some depth, like a
	-- carved wooden bowl, instead of a flat disc.
	new("Frame", { Parent = slot, Name = "Bowl", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, ZIndex = 0 }, {
		UIKit.round(),
		new("UIStroke", { Color = C.wood, Thickness = 1, Transparency = 0.6 }),
	})
	slotButtons[i] = slot
	entry.count, entry.arrows = nil, nil
	if not id or not item then
		label({ Parent = slot, Size = UDim2.fromScale(1, 1), Text = tostring(i), TextScaled = false, TextSize = 14, TextTransparency = 0.55 })
		return face
	end
	local icon = Icons.make(id, slot, UDim2.fromScale(0.82, 0.82), UDim2.fromScale(0.09, 0.05))
	if selected then
		-- The held item turns slowly round in its slot, over its tier's effect.
		spinSince[id] = spinSince[id] or os.clock()
		Icons.spin(icon, 1.1, spinSince[id])
		tierFx(slot, id)
	end
	-- Long names shrink to fit the slot so neighbours never overlap.
	local name = label({ Parent = face, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, -2, 0, 16), ZIndex = if selected then 3 else 1, Text = item.name, TextScaled = true, TextStrokeTransparency = 0.4, TextColor3 = if selected then C.star else C.text })
	new("UITextSizeConstraint", { Parent = name, MaxTextSize = 15 })
	if item.ranged then
		-- Bows and crossbows show how many Arrows you have: a small arrow and the count.
		local tag = new("Frame", { Parent = slot, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -1), Size = UDim2.fromOffset(52, 18), BackgroundTransparency = 1, ZIndex = 3 })
		Icons.make("arrow", tag, UDim2.fromOffset(18, 18), UDim2.fromOffset(0, 0))
		entry.arrows = label({ Parent = tag, Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(34, 18), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 15, ZIndex = 3 })
	else
		entry.count = label({ Parent = slot, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -1), Size = UDim2.fromOffset(44, 16), Text = "", TextScaled = false, TextSize = 15, ZIndex = 3 })
	end
	setCounts(entry, id)
	if item.soulBoost then
		-- Soul cooldown: a dark cover over the slot that drains away as it recharges.
		local cover = new("Frame", { Parent = slot, Name = "Cooldown", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 4, Visible = false }, { UIKit.round() })
		local secs = label({ Parent = slot, Size = UDim2.fromScale(1, 1), Text = "", TextScaled = false, TextSize = 16, ZIndex = 5 })
		task.spawn(function()
			while cover.Parent do
				local ready = player:GetAttribute("SoulReadyAt") or 0
				local total = player:GetAttribute("SoulCooldown") or Config.SoulCooldown
				local left = ready - workspace:GetServerTimeNow()
				if left > 0 then
					cover.Visible = true
					cover.Size = UDim2.fromScale(1, math.clamp(left / total, 0, 1))
					secs.Text = tostring(math.ceil(left))
				else
					cover.Visible = false
					secs.Text = ""
				end
				task.wait(0.1)
			end
		end)
	end
	if Favourites.has(id) then
		label({ Parent = slot, Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(14, 14), Text = "★", TextColor3 = C.star, TextScaled = false, TextSize = 13, ZIndex = 3 })
	end
	-- Activated fires for a click and for a tap on phones; a drag that just ended
	-- (dropped on another slot) doesn't count as a tap.
	slot.Activated:Connect(function()
		if not UI.justDragged() then
			callbacks.onSlot(i)
		end
	end)
	slot.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			UI.beginDrag(id, nil, i, input)
		end
	end)
	-- Pop: the slot you just picked jumps up and settles.
	if selected and not lastSelected[id] then
		local scale = new("UIScale", { Parent = slot, Scale = 1.22 })
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	return face
end

local function rebuildHotbar()
	local ids = UI.hotbarIds()
	local size = UI.hotbarSize()
	for i = 1, size do
		local entry = slotCache[i]
		if not entry or not entry.holder.Parent then
			local holder = new("Frame", { Parent = hotbar, Name = "Slot" .. i, LayoutOrder = i, Size = UDim2.fromOffset(SLOT + 8, SLOT + 22), BackgroundTransparency = 1 })
			entry = { holder = holder, face = nil, key = "\0" }
			slotCache[i] = entry
		end
		local id = ids[i]
		local key = slotKey(id)
		if key ~= entry.key then
			-- The old face stays on top for two frames while the new item picture
			-- draws underneath, then goes: the swap is seamless.
			local old = entry.face
			entry.key = key
			entry.face = buildFace(entry, i, id)
			if old then
				old.ZIndex = 5
				old.Name = "Leaving"
				for _, d in old:GetDescendants() do
					if d:IsA("GuiButton") then
						d.Active = false
					end
				end
				task.spawn(function()
					RunService.RenderStepped:Wait()
					RunService.RenderStepped:Wait()
					old:Destroy()
				end)
			end
		else
			setCounts(entry, id)
		end
	end
	for i = size + 1, #slotCache do
		local entry = slotCache[i]
		if entry then
			entry.holder:Destroy()
			slotCache[i] = nil
			slotButtons[i] = nil
		end
	end
	-- Forget the turn of anything no longer held, so picking it again starts fresh.
	for id in spinSince do
		if not isSelected(id) then
			spinSince[id] = nil
		end
	end
	lastSelected = {}
	for _, id in pairs(ids) do
		if isSelected(id) then
			lastSelected[id] = true
		end
	end
end

-- Stat bars ----------------------------------------------------------------------

local function statBar(parent: Instance, order: number, name: string, color: Color3)
	-- Roomy rows with a softer outline: the label, then a wide rounded bar with the
	-- value centred in it.
	local row = new("Frame", { Parent = parent, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 })
	-- Same look as the XP and target bars: square-ish corners, the rim outline, the
	-- panel colour behind, value centred.
	local nameLabel = label({ Parent = row, Size = UDim2.new(0, 70, 1, 0), Text = name, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 17 })
	local back = new("Frame", { Parent = row, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 72, 0.5, 0), Size = UDim2.new(1, -72, 0, 20), BackgroundColor3 = C.cardDark, BackgroundTransparency = UIKit.PANEL_ALPHA, BorderSizePixel = 0 }, { corner(6), stroke(C.rim, 2) })
	local fill = new("Frame", { Parent = back, Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, { corner(6) })
	local text = label({ Parent = back, Size = UDim2.fromScale(1, 1), Text = "", TextScaled = false, TextSize = 15, ZIndex = 2 })
	bars[name] = { fill = fill, text = text, name = nameLabel, back = back }
end

local function setBar(name: string, value: number, max: number, textOverride: string?)
	local b = bars[name]
	if not b then
		return
	end
	local ratio = if max > 0 then math.clamp(value / max, 0, 1) else 0
	UIKit.slideBar(b.fill, ratio)
	b.text.Text = textOverride or tostring(math.ceil(value))
end

-- Food heals slowly (Survival.lua): the health still to come shows as a glowing green
-- stretch past the end of the health bar, with "+N" and a little heart that beats.
local pending: Frame? = nil
local pendingText: TextLabel? = nil
local function healthPending()
	local b = bars.Health
	if not b then
		return
	end
	if not pending then
		local back = b.fill.Parent :: Frame
		pending = new("Frame", { Parent = back, Name = "Healing", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(150, 236, 120), BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = b.fill.ZIndex }, { corner(6) })
		TweenService:Create(pending :: Frame, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.7 }):Play()
		pendingText = label({ Parent = back, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(56, 18), Text = "", TextXAlignment = Enum.TextXAlignment.Right, TextScaled = false, TextSize = 14, TextColor3 = Color3.fromRGB(200, 255, 170), TextStrokeTransparency = 0.4, ZIndex = 10 })
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local pool = player:GetAttribute("HealPool") or 0
	local p = pending :: Frame
	-- Nothing to show when you're already at full health (the food just tops you up).
	if not humanoid or pool <= 0.05 or humanoid.Health >= humanoid.MaxHealth - 0.5 then
		p.Visible = false
		;(pendingText :: TextLabel).Text = ""
		return
	end
	local max = math.max(1, humanoid.MaxHealth)
	local from = math.clamp(humanoid.Health / max, 0, 1)
	local to = math.clamp((humanoid.Health + pool) / max, 0, 1)
	p.Visible = true
	p.Position = UDim2.fromScale(from, 0)
	p.Size = UDim2.fromScale(to - from, 1)
	;(pendingText :: TextLabel).Text = "+" .. math.ceil(math.min(pool, max - humanoid.Health))
end

local function hookCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local function update()
		setBar("Health", humanoid.Health, humanoid.MaxHealth)
		healthPending()
	end
	humanoid.HealthChanged:Connect(update)
	update()
end

local lastLevel, lastXp, lastHunger = nil, nil, nil
local xpCheckQueued = false

-- Level and XP arrive as two attribute changes; wait a moment so both have landed
-- before working out how much XP was gained.
local function queueXpCheck()
	if xpCheckQueued then
		return
	end
	xpCheckQueued = true
	task.delay(0.05, function()
		xpCheckQueued = false
		local level = player:GetAttribute("Level") or 1
		local xp = player:GetAttribute("XP") or 0
		-- Your save loading in isn't levelling up: just take the numbers.
		if not player:GetAttribute("DataLoaded") then
			lastLevel, lastXp = nil, nil
			return
		end
		if lastLevel and lastXp then
			local gained = if level > lastLevel then Config.XpForLevel(lastLevel) - lastXp + xp else xp - lastXp
			-- XP gains show as the green orb over you (Markers.lua), and what a level
			-- unlocks comes as notifications from the server: no popups here.
		end
		lastLevel, lastXp = level, xp
	end)
end

local function updateStats()
	local hunger = player:GetAttribute("Hunger") or Config.MaxHunger
	if lastHunger and hunger > lastHunger + 0.5 then
		UI.heart(math.floor(hunger - lastHunger + 0.5))
	end
	lastHunger = hunger
	setBar("Hunger", hunger, Config.MaxHunger, if hunger <= 0 then "STARVING!" else nil)
	local used, size = player:GetAttribute("BagUsed") or 0, player:GetAttribute("BagSize") or Config.BaseBagSize
	local shown = if used % 1 == 0 then tostring(used) else string.format("%.1f", used)
	setBar("Bag", used, size, if used >= size then "FULL!" else shown .. "/" .. size)
	local level = player:GetAttribute("Level") or 1
	local xp = player:GetAttribute("XP") or 0
	local need = Config.XpForLevel(level)
	queueXpCheck()
	levelLeft.Text = "Lv. " .. level
	levelRight.Text = if level >= Config.MaxLevel then "MAX" else "Lv. " .. (level + 1)
	xpText.Text = if level >= Config.MaxLevel then "" else xp .. " / " .. need .. " XP"
	TweenService:Create(xpFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(if level >= Config.MaxLevel then 1 else math.clamp(xp / need, 0, 1), 1) }):Play()
end

-- Notices and pickup feed --------------------------------------------------------

-- Notices stack upward beside your character: the newest slides in at the bottom
-- and shoves the older ones up out of its way (with a little overshoot), and each
-- one leaves by drifting up and fading out, then the stack settles down into the gap.
local NOTICE_H, NOTICE_GAP, NOTICE_MAX = 40, 6, 5
local notices: { Frame } = {}

local function restack()
	for i, holder in notices do
		local y = -(i - 1) * (NOTICE_H + NOTICE_GAP)
		TweenService:Create(holder, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0), { Position = UDim2.new(0, 0, 1, y) }):Play()
	end
end

local function dismiss(holder: Frame)
	if holder:GetAttribute("Leaving") then
		return
	end
	holder:SetAttribute("Leaving", true)
	local i = table.find(notices, holder)
	if i then
		table.remove(notices, i)
	end
	local fade = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(holder, fade, { Position = holder.Position + UDim2.fromOffset(0, -34) }):Play()
	for _, d in holder:GetDescendants() do
		if d:IsA("Frame") and d.BackgroundTransparency < 1 then
			TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
		elseif d:IsA("TextLabel") then
			TweenService:Create(d, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, fade, { Transparency = 1 }):Play()
		elseif d:IsA("ViewportFrame") then
			TweenService:Create(d, fade, { ImageTransparency = 1, BackgroundTransparency = 1 }):Play()
		end
	end
	restack()
	task.delay(0.5, function()
		holder:Destroy()
	end)
end

function UI.notify(text: string, style: string?, iconItem: string?)
	-- A small tan pill: a darker inner box with bold white words, and the item it's
	-- about (or what you're holding) as an icon on the right. The same message again
	-- just keeps the one already showing up for longer, with a little bump.
	for _, holder in notices do
		if holder:GetAttribute("Text") == text then
			holder:SetAttribute("Born", os.clock())
			local bump = holder:FindFirstChildWhichIsA("UIScale", true)
			if bump then
				bump.Scale = 1.12
				TweenService:Create(bump, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			return
		end
	end
	local holder = new("Frame", { Parent = noticeList, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -24, 1, 18), Size = UDim2.fromOffset(0, NOTICE_H), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1 })
	holder:SetAttribute("Text", text)
	holder:SetAttribute("Born", os.clock())
	local pill = new("Frame", { Parent = holder, Size = UDim2.fromOffset(0, NOTICE_H), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.panel, BackgroundTransparency = 0.05 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 8) }),
		new("UIStroke", { Color = C.wood, Thickness = 2, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }),
	})
	local inner = new("Frame", { Parent = pill, LayoutOrder = 1, Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = if style == "good" then Color3.fromRGB(92, 120, 70) elseif style == "warn" then Color3.fromRGB(140, 78, 56) else C.cardDark }, {
		new("UICorner", { CornerRadius = UDim.new(0, 6) }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
	})
	label({ Parent = inner, Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, Text = text, TextScaled = false, TextSize = 21, Font = Enum.Font.BuilderSansBold, TextColor3 = if style == "good" then Color3.fromRGB(230, 255, 210) else C.text })
	local icon = iconItem or state.equipped
	if icon and Items[icon] then
		local iconHolder = new("Frame", { Parent = pill, LayoutOrder = 2, Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 1 })
		Icons.make(icon, iconHolder, UDim2.fromScale(1, 1))
	end
	local scale = new("UIScale", { Parent = pill, Scale = 0.7 })
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	table.insert(notices, 1, holder)
	while #notices > NOTICE_MAX do
		dismiss(notices[#notices])
	end
	restack()
	task.spawn(function()
		while holder.Parent and not holder:GetAttribute("Leaving") and os.clock() - (holder:GetAttribute("Born") :: number) < 3 do
			task.wait(0.2)
		end
		if holder.Parent then
			dismiss(holder)
		end
	end)
end

-- The wandering merchant has moved: a big gold-edged banner near the top of the
-- screen with a crate icon that slides down, glows for a few seconds and goes.
local merchantBox: Frame? = nil
function UI.merchantBanner(text: string)
	if merchantBox then
		merchantBox:Destroy()
	end
	local box = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Size = UDim2.fromOffset(0, 74), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.wood, BackgroundTransparency = 0.02, ZIndex = 40 }, {
		new("UICorner", { CornerRadius = UDim.new(0, 10) }),
		new("UIStroke", { Color = C.gold, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10) }),
	})
	merchantBox = box
	local iconHolder = new("Frame", { Parent = box, LayoutOrder = 1, Size = UDim2.fromOffset(58, 58), BackgroundColor3 = C.panelDark, ZIndex = 41 }, { new("UICorner", { CornerRadius = UDim.new(0, 8) }) })
	Icons.make("rare_crate", iconHolder, UDim2.fromScale(0.9, 0.9))
	local words = new("Frame", { Parent = box, LayoutOrder = 2, Size = UDim2.fromOffset(0, 58), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 41 }, {
		new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 2) }),
	})
	label({ Parent = words, LayoutOrder = 1, Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, Text = "WANDERING TRADER", TextScaled = false, TextSize = 18, TextColor3 = C.gold, ZIndex = 42 })
	label({ Parent = words, LayoutOrder = 2, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Text = (string.gsub(text, "^The wandering merchant ", "")), TextScaled = false, TextSize = 24, ZIndex = 42 })
	local scale = new("UIScale", { Parent = box, Scale = 0.6 })
	box.Position = UDim2.new(0.5, 0, 0, 60)
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(box, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, 120) }):Play()
	local rim = box:FindFirstChildOfClass("UIStroke") :: UIStroke
	TweenService:Create(rim, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Color = Color3.fromRGB(255, 244, 190) }):Play()
	task.delay(7, function()
		if box.Parent then
			TweenService:Create(scale, TweenInfo.new(0.25), { Scale = 0.7 }):Play()
			for _, d in box:GetDescendants() do
				if d:IsA("TextLabel") then
					TweenService:Create(d, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				end
			end
			TweenService:Create(box, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
			task.wait(0.3)
			box:Destroy()
		end
	end)
end

-- "Level up!" notice: a green header with a tan row for each item that just
-- unlocked. Sits left of centre so it doesn't cover what you're hitting.
local levelUpBox: Frame? = nil
function UI.levelUp(fromLevel: number, toLevel: number)
	if levelUpBox then
		levelUpBox:Destroy()
	end
	local box = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -120, 0.45, 0), Size = UDim2.fromOffset(240, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, {
		new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	levelUpBox = box
	local head = UIKit.block({ Parent = box, LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.good })
	label({ Parent = head, Size = UDim2.fromScale(1, 1), Text = "Level up!  (" .. toLevel .. ")", TextScaled = false, TextSize = 24 })
	local n = 0
	for _, recipe in Recipes do
		if recipe.level > fromLevel and recipe.level <= toLevel then
			n += 1
			local row = UIKit.panel({ Parent = box, LayoutOrder = n, Size = UDim2.new(1, 0, 0, 34) })
			Icons.make(recipe.id, row, UDim2.fromOffset(28, 28), UDim2.fromOffset(4, 3))
			label({ Parent = row, Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -42, 1, 0), Text = "Unlocked " .. Items[recipe.id].name, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 18 })
		end
	end
	task.delay(5, function()
		if levelUpBox == box then
			box:Destroy()
			levelUpBox = nil
		end
	end)
end

-- Eating: the healing itself shows as the green heart badge over you (Markers.lua),
-- the same style as the badges over nameplates, so nothing big in the middle here.
function UI.heart(_amount: number) end

local feedRows: { [string]: TextLabel } = {}
function UI.pickup(itemId: string, amount: number)
	local row = feedRows[itemId]
	if row and row.Parent then
		row:SetAttribute("Amount", (row:GetAttribute("Amount") :: number) + amount)
		row:SetAttribute("Born", os.clock())
	else
		row = label({ Parent = feedList, Size = UDim2.new(1, 0, 0, 22), Text = "", TextXAlignment = Enum.TextXAlignment.Right, TextScaled = false, TextSize = 20 })
		row:SetAttribute("Amount", amount)
		row:SetAttribute("Born", os.clock())
		feedRows[itemId] = row
		task.spawn(function()
			while row.Parent and os.clock() - (row:GetAttribute("Born") :: number) < 2.5 do
				row.Text = "+" .. row:GetAttribute("Amount") .. " " .. Items[itemId].name
				task.wait(0.1)
			end
			row:Destroy()
			if feedRows[itemId] == row then
				feedRows[itemId] = nil
			end
		end)
	end
	row.Text = "+" .. row:GetAttribute("Amount") .. " " .. Items[itemId].name
end

-- Target bar and pickup prompt ----------------------------------------------------

-- Call when you hit something, so its bar stays up for a moment after you look away.
function UI.targetHit(model: Instance)
	if model and model:IsA("Model") then
		lastHit = model
		lastHitAt = os.clock()
	end
end

local function showTarget(name: string?, hp: number?, maxHp: number?)
	if not name or not hp or not maxHp or maxHp <= 0 then
		targetFrame.Visible = false
		return
	end
	targetFrame.Visible = true
	targetName.Text = name
	targetHp.Text = tostring(math.max(0, math.ceil(hp)))
	UIKit.slideBar(targetFill, hp / maxHp)
end

-- A tan pill in the pickup prompt. On keyboards it carries the key in a small box;
-- on touch screens it is just the word.
local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local function promptButton(order: number, key: string, text: string, enabled: boolean, onClick: () -> ())
	local b = new("TextButton", { Parent = promptKeys, LayoutOrder = order, Size = UDim2.fromOffset(if touchOnly then 108 else 124, 36), BackgroundColor3 = C.panel, BackgroundTransparency = if enabled then 0.05 else 0.4, Text = "", AutoButtonColor = enabled }, {
		corner(8),
		stroke(C.rim, 2),
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	if not touchOnly then
		local cap = new("Frame", { Parent = b, LayoutOrder = 1, Size = UDim2.fromOffset(20, 20), BackgroundColor3 = C.cardDark, BorderSizePixel = 0 }, { corner(4) })
		label({ Parent = cap, Size = UDim2.fromScale(1, 1), Text = key, TextScaled = false, TextSize = 14, TextStrokeTransparency = 0.5 })
	end
	label({ Parent = b, LayoutOrder = 2, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Text = text, TextScaled = false, TextSize = 22 })
	if enabled then
		b.MouseButton1Click:Connect(onClick)
	end
	return b
end

local function updateHover()
	local info = Hover.get()
	-- Target bar: whatever you're pointing at that has health, else what you last hit.
	if info.target and info.kind ~= "drop" and info.hp then
		showTarget(info.name, info.hp, info.maxHp)
	elseif lastHit and lastHit.Parent and os.clock() - lastHitAt < 3 and not lastHit:GetAttribute("Depleted") then
		local hum = lastHit:FindFirstChildOfClass("Humanoid")
		local hp = if hum then hum.Health else lastHit:GetAttribute("HP")
		local maxHp = if hum then hum.MaxHealth else lastHit:GetAttribute("MaxHP")
		showTarget(lastHit:GetAttribute("DisplayName") or lastHit.Name, hp, maxHp)
	else
		showTarget(nil)
	end

	-- Pickup prompt over the item: its name, then tan "Pickup" (and "Eat") buttons.
	-- Clicking or tapping a drop selects it, so the prompt stays until you pick it
	-- up, walk away or click something else; hovering shows it too.
	local target, name, inRange = nil, nil, false
	if selectedDrop then
		if selectedDrop.Parent then
			local n, ok, d = Hover.dropInfo(selectedDrop)
			if d <= Config.PickupRange + 4 then
				target, name, inRange = selectedDrop, n, ok
			else
				selectedDrop = nil
			end
		else
			selectedDrop = nil
		end
	end
	if not target and info.target and info.kind == "drop" and info.inRange then
		target, name, inRange = info.target, info.name, true
	end
	if not target then
		-- Nothing pointed at: offer the closest drop in reach.
		local near = Hover.nearestDrop()
		if near then
			local n, ok = Hover.dropInfo(near)
			target, name, inRange = near, n, ok
		end
	end
	if target then
		promptFrame.Visible = true
		promptName.Text = name or ""
		promptTarget = target
		local itemId = target:GetAttribute("ItemId")
		local food = Items[itemId] and Items[itemId].kind == "food"
		local want = (if food then "FE" else "F") .. (if inRange then "" else "-")
		if promptKeyFor ~= want then
			promptKeyFor = want
			for _, c in promptKeys:GetChildren() do
				if c:IsA("GuiObject") then
					c:Destroy()
				end
			end
			promptButton(1, "F", "Pickup", inRange, function()
				if promptTarget then
					callbacks.onPickupDrop(promptTarget)
				end
			end)
			if food then
				promptButton(2, "E", "Eat", inRange, function()
					if promptTarget then
						callbacks.onEatDrop(promptTarget)
					end
				end)
			end
		end
	else
		promptFrame.Visible = false
		promptTarget = nil
	end
end

function UI.selectDrop(model: Model?)
	selectedDrop = model
end

-- Compass ------------------------------------------------------------------------

local COMPASS_PX_PER_DEG = 3.2
local function updateCompass()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local look = cam.CFrame.LookVector
	local heading = math.deg(math.atan2(look.X, -look.Z)) % 360 -- 0 = north (-Z)
	local half = compass.Size.X.Offset / 2
	for _, m in compassMarks do
		local diff = (m.deg - heading + 540) % 360 - 180
		local x = half + diff * COMPASS_PX_PER_DEG
		m.label.Visible = math.abs(diff) * COMPASS_PX_PER_DEG < half - 8
		m.label.Position = UDim2.fromOffset(x, 0)
	end
end

-- "+XP" popups -----------------------------------------------------------------------

popup = function(text: string, color: Color3, orb: boolean?)
	local badge = UIKit.hudText({ Parent = popupLayer, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.72), Size = UDim2.fromOffset(140, 30), Text = text, TextColor3 = color, TextScaled = false, TextSize = 26 })
	if orb then
		-- A small green "XP" orb to the left of the number.
		local o = new("Frame", { Parent = badge, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -34, 0.5, 0), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = C.xp, Rotation = 22.5 }, { corner(7), stroke(Color3.fromRGB(60, 130, 50), 2) })
		label({ Parent = o, Size = UDim2.fromScale(1, 1), Rotation = -22.5, Text = "XP", TextScaled = false, TextSize = 13 })
		TweenService:Create(o, TweenInfo.new(1.1), { BackgroundTransparency = 1 }):Play()
	end
	local rise = TweenService:Create(badge, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = badge.Position - UDim2.fromOffset(0, 60), TextTransparency = 1, TextStrokeTransparency = 1 })
	rise:Play()
	rise.Completed:Connect(function()
		badge:Destroy()
	end)
end
UI.popup = popup

-- Build bar ------------------------------------------------------------------------

-- resizeKind: what [ and ] do for this piece ("size" for surfaces, "height" for
-- bases, nil for the rest); the bar shows matching - and + buttons (for phones too).
function UI.setBuild(itemId: string?, resizeKind: string?)
	buildBar.Visible = itemId ~= nil
	if itemId then
		buildName.Text = Items[itemId].name
		buildSizeRow.Visible = resizeKind ~= nil
		local what = buildSizeRow:FindFirstChild("What") :: TextLabel?
		if what then
			what.Text = if resizeKind == "height" then "Height" else "Size"
		end
		buildHint.Text = "Click to place  ·  R rotate" .. (if resizeKind then "  ·  [ ] " .. resizeKind else "") .. "  ·  X cancel"
	end
end

-- The line under the build bar: what's in the way, or the piece's size or height.
function UI.setBuildStatus(text: string, ok: boolean)
	if buildStatus then
		buildStatus.Text = text
		buildStatus.TextColor3 = if ok then C.text else Color3.fromRGB(255, 150, 140)
	end
end

-- Quest Board / Trader panels ------------------------------------------------------

local function makePanel(name: string, title: string)
	-- A narrow centred panel with a big outlined title and the red X pill under it.
	local frame = UIKit.panel({ Parent = gui, Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(380, 400), Visible = false })
	UIKit.title(frame, title)
	UIKit.closeButton({ Parent = frame, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), TextScaled = false, TextSize = 22 }, function()
		UI.closePanels()
	end)
	local list = new("ScrollingFrame", {
		Parent = frame,
		Size = UDim2.new(1, -16, 1, -48),
		Position = UDim2.fromOffset(8, 42),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.rim,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, { new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
	panels[name] = frame
	panelLists[name] = list
end

local function clear(list: Instance)
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function rebuildQuests()
	local list = panelLists.quests
	clear(list)
	for i, q in ipairs(QuestList) do
		local row = UIKit.block({ Parent = list, LayoutOrder = i, Size = UDim2.new(1, -8, 0, 62) })
		local progress = questProgress[q.id] or 0
		local done, claimed = progress >= q.amount, questClaimed[q.id]
		label({ Parent = row, Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -100, 0, 24), Text = q.title, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 21 })
		label({ Parent = row, Position = UDim2.fromOffset(10, 32), Size = UDim2.new(1, -100, 0, 20), TextScaled = false, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Text = q.text .. "  (" .. progress .. "/" .. q.amount .. ")  ·  " .. q.reward .. " Shells, " .. (q.xp or 0) .. " XP" })
		button({ Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(78, 28), BackgroundColor3 = if claimed then C.cardLocked elseif done then C.good else C.cardDark, Text = if claimed then "Done" elseif done then "Claim" else (progress .. "/" .. q.amount), TextScaled = false, TextSize = 18 }, function()
			if done and not claimed then
				callbacks.onClaim(q.id)
			end
		end)
	end
end

local function rebuildShop()
	local list = panelLists.shop
	clear(list)
	-- Each row: what you give (Shells, red if you can't afford it) | Trade | what you get.
	local shells = player:GetAttribute("Shells") or 0
	local head = new("Frame", { Parent = list, LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 22), BackgroundTransparency = 1 })
	label({ Parent = head, Size = UDim2.new(0.38, 0, 1, 0), Text = "Give", TextScaled = false, TextSize = 20 })
	label({ Parent = head, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.38, 0, 1, 0), Text = "Get", TextScaled = false, TextSize = 20 })
	for i, entry in ShopList do
		local row = UIKit.block({ Parent = list, LayoutOrder = i, Size = UDim2.new(1, -8, 0, 70) })
		local give = new("Frame", { Parent = row, Size = UDim2.new(0.38, 0, 1, 0), BackgroundTransparency = 1 })
		label({ Parent = give, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 14), Text = "Shells", TextScaled = false, TextSize = 13 })
		local coin = new("Frame", { Parent = give, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = C.gold }, { UIKit.round(), stroke(C.edge, 1.5) })
		label({ Parent = coin, Size = UDim2.fromScale(1, 1), Text = "S", TextScaled = false, TextSize = 16 })
		label({ Parent = give, Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 0, 18), Text = tostring(entry.price), TextColor3 = if shells >= entry.price then C.good else C.bad, TextScaled = false, TextSize = 18 })
		button({ Parent = row, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(70, 26), BackgroundColor3 = C.good, Text = "Trade", TextScaled = false, TextSize = 18 }, function()
			callbacks.onBuy(entry.id)
		end)
		local get = new("Frame", { Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.38, 0, 1, 0), BackgroundTransparency = 1 })
		label({ Parent = get, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 14), Text = Items[entry.item].name, TextScaled = false, TextSize = 13 })
		local box = UIKit.block({ Parent = get, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = C.cardDark })
		Icons.make(entry.item, box, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05))
		label({ Parent = box, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, 0), Size = UDim2.fromOffset(30, 16), Text = "x" .. entry.amount, TextXAlignment = Enum.TextXAlignment.Right, TextScaled = false, TextSize = 15, ZIndex = 3 })
	end
end

-- One row of a trader's list: the item, what it costs (have/need), and Make.
local function recipeRow(list: Instance, i: number, recipe)
	local id = recipe.id
	local level = player:GetAttribute("Level") or 1
	local row = UIKit.block({ Parent = list, LayoutOrder = i, Size = UDim2.new(1, -8, 0, 92) })
	local box = UIKit.block({ Parent = row, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = C.cardDark })
	Icons.make(id, box, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05))
	label({ Parent = row, Position = UDim2.fromOffset(64, 4), Size = UDim2.new(1, -150, 0, 22), Text = Items[id].name, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 19 })
	local costs = new("Frame", { Parent = row, Position = UDim2.fromOffset(64, 28), Size = UDim2.new(1, -150, 0, 60), BackgroundTransparency = 1 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local can = level >= recipe.level
	for cid, amount in recipe.cost do
		local have = state.items[cid] or 0
		if have < amount then
			can = false
		end
		local cell = new("Frame", { Parent = costs, Size = UDim2.fromOffset(40, 58), BackgroundTransparency = 1 })
		Icons.make(cid, cell, UDim2.fromOffset(34, 34), UDim2.fromOffset(3, 2))
		label({ Parent = cell, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 16), Text = have .. "/" .. amount, TextScaled = false, TextSize = 13, TextColor3 = if have >= amount then C.good else C.bad })
	end
	button({ Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(74, 30), BackgroundColor3 = if can then C.good else C.cardDark, Text = if level < recipe.level then "Lv " .. recipe.level else "Make", TextScaled = false, TextSize = 18 }, function()
		callbacks.onCraft(id)
	end)
end

-- A trader (Wanderers.lua): what they sell, what they buy and what they swap, read off
-- their model's attributes ("item:amount:price:stock:give:giveAmount:rare,..."), with
-- this player's deals used since the last restock in "Used_<UserId>" ("bu1:2,sw3:1").
local wanderer: Model? = nil
local wandererConn: RBXScriptConnection? = nil
local restockLabel: TextLabel? = nil
type TradeOffer = { item: string, amount: number, price: number, stock: number, give: string?, giveAmount: number, rare: boolean }
local function offers(text: string?): { TradeOffer }
	local out = {}
	for chunk in string.gmatch(text or "", "[^,]+") do
		local bits = string.split(chunk, ":")
		if #bits >= 7 and Items[bits[1]] and (bits[5] == "" or Items[bits[5]]) then
			table.insert(out, {
				item = bits[1],
				amount = tonumber(bits[2]) or 1,
				price = tonumber(bits[3]) or 0,
				stock = tonumber(bits[4]) or 1,
				give = if bits[5] ~= "" then bits[5] else nil,
				giveAmount = tonumber(bits[6]) or 0,
				rare = bits[7] == "1",
			})
		end
	end
	return out
end
local function restockText(): string
	local at = workspace:GetAttribute("TraderRestockAt")
	if type(at) ~= "number" then
		return ""
	end
	local left = math.max(0, math.floor(at - workspace:GetServerTimeNow()))
	return string.format("Restocks in %d:%02d", left // 60, left % 60)
end
local RARITY = { Common = Color3.fromRGB(230, 230, 230), Uncommon = Color3.fromRGB(120, 220, 120), Rare = Color3.fromRGB(170, 150, 255), Legendary = Color3.fromRGB(255, 205, 70) }
local function rebuildWanderer()
	local list = panelLists.wanderer
	clear(list)
	restockLabel = nil
	local m = wanderer
	if not m or not m.Parent then
		return
	end
	local rarity = m:GetAttribute("Rarity") or "Common"
	local stays = m:GetAttribute("Stays") == true
	local title = if stays then tostring(m:GetAttribute("TraderKind")) else rarity .. " " .. tostring(m:GetAttribute("TraderKind"))
	label({ Parent = list, LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 22), Text = title, TextScaled = false, TextSize = 18, TextColor3 = RARITY[rarity] or C.text })
	local line = m:GetAttribute("Line")
	if type(line) == "string" then
		label({ Parent = list, LayoutOrder = 1, Size = UDim2.new(1, -8, 0, 34), Text = line, TextWrapped = true, TextScaled = false, TextSize = 14 })
	end
	local when = if stays then "Always here" else "Here for " .. tostring(m:GetAttribute("Until") or "a while")
	restockLabel = label({ Parent = list, LayoutOrder = 2, Size = UDim2.new(1, -8, 0, 18), Text = when .. "  ·  " .. restockText(), TextScaled = false, TextSize = 14, TextColor3 = C.gold })
	local used: { [string]: number } = {}
	for chunk in string.gmatch(tostring(m:GetAttribute("Used_" .. player.UserId) or ""), "[^,]+") do
		local bits = string.split(chunk, ":")
		used[bits[1]] = tonumber(bits[2]) or 0
	end
	local shells = player:GetAttribute("Shells") or 0
	local order = 3
	local function section(title2: string, side: string, list2: { TradeOffer })
		if #list2 == 0 then
			return
		end
		label({ Parent = list, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 22), Text = title2, TextScaled = false, TextSize = 18, TextColor3 = C.gold })
		order += 1
		for i, of in list2 do
			local row = UIKit.block({ Parent = list, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 56) })
			order += 1
			local box = UIKit.block({ Parent = row, Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = C.cardDark })
			Icons.make(of.item, box, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05))
			local left = of.stock - (used[string.sub(side, 1, 2) .. i] or 0)
			local name = of.amount .. " " .. Items[of.item].name .. (if of.rare then "  (rare)" else "")
			label({ Parent = row, Position = UDim2.fromOffset(62, 4), Size = UDim2.new(1, -170, 0, 20), Text = name, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 16, TextColor3 = if of.rare then C.gold else C.text })
			local ok, sub
			if side == "buy" then
				ok, sub = shells >= of.price, of.price .. " Shells"
			elseif side == "sell" then
				local have = state.items[of.item] or 0
				ok, sub = have >= of.amount, "+" .. of.price .. " Shells  (have " .. have .. ")"
			else
				local have = state.items[of.give :: string] or 0
				ok, sub = have >= of.giveAmount, "for " .. of.giveAmount .. " " .. Items[of.give :: string].name .. "  (have " .. have .. ")"
			end
			label({ Parent = row, Position = UDim2.fromOffset(62, 23), Size = UDim2.new(1, -170, 0, 16), Text = sub, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 14, TextColor3 = if ok then C.good else C.bad })
			label({ Parent = row, Position = UDim2.fromOffset(62, 39), Size = UDim2.new(1, -170, 0, 14), Text = if left > 0 then left .. " left" else "Sold out", TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 12 })
			local can = ok and left > 0
			local verb = if side == "buy" then "Buy" elseif side == "sell" then "Sell" else "Swap"
			button({ Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(84, 30), BackgroundColor3 = if can then C.good else C.cardLocked, Text = if left > 0 then verb else "Sold out", TextScaled = false, TextSize = if left > 0 then 18 else 14 }, function()
				Remotes.WandererTrade:FireServer(m, side, i, of.item)
			end)
		end
	end
	section("For sale", "buy", offers(m:GetAttribute("Sells")))
	section("Buying", "sell", offers(m:GetAttribute("Buys")))
	section("Swaps", "swap", offers(m:GetAttribute("Swaps")))
end

function UI.openWanderer(model: Model?)
	wanderer = model
	if wandererConn then
		wandererConn:Disconnect()
		wandererConn = nil
	end
	if model then
		-- Restocks and your own deals change these attributes: redraw while open.
		wandererConn = model.AttributeChanged:Connect(function(name)
			if openPanel == "wanderer" and wanderer == model and (name == "Sells" or name == "Buys" or name == "Swaps" or name == "Used_" .. player.UserId) then
				rebuildWanderer()
			end
		end)
	end
	UI.openPanel("wanderer")
end

-- The traders who stay put: everything they make, all the time.
local TRADERS = {
	reaper = { title = "The Reaper", line = "Souls for steel. Bring me what the dead leave behind." },
	merchant = { title = "Curio Dealer", line = "Crates and curiosities from far shores. Bring the materials and they're yours." },
	blacksmith = { title = "Blacksmith", line = "Bring the materials and I'll forge what no crafting table can." },
	fish = { title = "The Fish", line = "Blub. Moonstone and treasures from the deep for Aqua gear." },
}
local function traderRebuilder(kind: string)
	return function()
		local list = panelLists[kind]
		clear(list)
		label({ Parent = list, LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 36), Text = TRADERS[kind].line, TextWrapped = true, TextScaled = false, TextSize = 15 })
		local i = 0
		for _, rc in Recipes do
			if (rc.trader == kind or (kind == "merchant" and rc.trader == true)) and Items[rc.id] and Release.item(rc.id) then
				i += 1
				recipeRow(list, i, rc)
			end
		end
	end
end

-- Storage chest: what's inside on top, your bag underneath. Click a stack to move it.
local chest: { model: Model?, contents: { [string]: number }, cap: number } = { model = nil, contents = {}, cap = 0 }

local function sortedIds(map: { [string]: number }): { string }
	local ids = {}
	for id, n in map do
		if Items[id] and n > 0 then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local oa, ob = Items[a].order or 999, Items[b].order or 999
		if oa ~= ob then
			return oa < ob
		end
		return a < b
	end)
	return ids
end

local function stackGrid(list: Instance, order: number, title: string, map: { [string]: number }, empty: string, onClick: (string) -> ())
	label({ Parent = list, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 22), Text = title, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 19 })
	local grid = new("Frame", { Parent = list, LayoutOrder = order + 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, {
		new("UIGridLayout", { CellSize = UDim2.fromOffset(52, 52), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local ids = sortedIds(map)
	if #ids == 0 then
		label({ Parent = list, LayoutOrder = order + 1, Size = UDim2.new(1, -8, 0, 20), Text = empty, TextColor3 = C.textLight, TextScaled = false, TextSize = 15 })
		grid:Destroy()
		return
	end
	for i, id in ids do
		local cell = new("TextButton", { Parent = grid, LayoutOrder = i, Text = "", AutoButtonColor = true, BackgroundColor3 = C.cardDark }, { corner(6), stroke(C.rim, 1.5) })
		Icons.make(id, cell, UDim2.fromScale(0.84, 0.84), UDim2.fromScale(0.08, 0.08))
		label({ Parent = cell, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, 0), Size = UDim2.fromOffset(40, 16), Text = tostring(map[id]), TextXAlignment = Enum.TextXAlignment.Right, TextScaled = false, TextSize = 15, ZIndex = 3 })
		cell.MouseButton1Click:Connect(function()
			onClick(id)
		end)
	end
end

local function rebuildChest()
	local list = panelLists.chest
	clear(list)
	local model = chest.model
	if not model then
		return
	end
	local used = 0
	for _, n in chest.contents do
		used += n
	end
	stackGrid(list, 1, "In the chest  (" .. used .. " / " .. chest.cap .. ")", chest.contents, "Empty. Click items in your bag to store them.", function(id)
		callbacks.onChestMove(model, id, "take")
	end)
	stackGrid(list, 10, "Your bag", state.items, "Your bag is empty.", function(id)
		callbacks.onChestMove(model, id, "put")
	end)
end

-- Settings: sliders and switches, saved as you change them (Settings.lua).
local function settingSlider(list: Instance, order: number, def)
	local row = UIKit.block({ Parent = list, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 54) })
	label({ Parent = row, Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -90, 0, 22), Text = def.label, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 18 })
	local valueText = label({ Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 4), Size = UDim2.fromOffset(70, 22), Text = "", TextXAlignment = Enum.TextXAlignment.Right, TextScaled = false, TextSize = 18 })
	local bar = new("TextButton", { Parent = row, Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 10), BackgroundColor3 = C.cardDark, Text = "", AutoButtonColor = false }, { corner(5), stroke(C.rim, 1.5) })
	local fill = new("Frame", { Parent = bar, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.good, BorderSizePixel = 0 }, { corner(5) })
	local knob = new("Frame", { Parent = bar, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = C.panel, ZIndex = 3 }, { UIKit.round(), stroke(C.edge, 2) })
	local function show(v: number)
		local r = (v - def.min) / (def.max - def.min)
		fill.Size = UDim2.fromScale(r, 1)
		knob.Position = UDim2.fromScale(r, 0.5)
		valueText.Text = tostring(v) .. def.suffix
	end
	show(Settings.get(def.key))
	local function setFrom(x: number)
		local r = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
		local v = def.min + r * (def.max - def.min)
		v = math.floor(v / def.step + 0.5) * def.step
		show(v)
		Settings.set(def.key, v)
	end
	local dragging: InputObject? = nil
	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging or input.UserInputType == Enum.UserInputType.Touch) then
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = nil
		end
	end)
end

local function settingToggle(list: Instance, order: number, def)
	local row = UIKit.block({ Parent = list, LayoutOrder = order, Size = UDim2.new(1, -8, 0, if def.hint then 52 else 40) })
	label({ Parent = row, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -110, 0, 22), Text = def.label, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 18 })
	if def.hint then
		label({ Parent = row, Position = UDim2.fromOffset(12, 29), Size = UDim2.new(1, -110, 0, 16), Text = def.hint, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.textLight, TextScaled = false, TextSize = 13 })
	end
	local on = Settings.get(def.key)
	local pill
	pill = button({ Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(74, 28), BackgroundColor3 = if on then C.good else C.cardDark, Text = if on then "On" else "Off", TextScaled = false, TextSize = 18 }, function()
		on = not on
		Settings.set(def.key, on)
		pill.BackgroundColor3 = if on then C.good else C.cardDark
		pill.Text = if on then "On" else "Off"
	end)
end

local function rebuildSettings()
	local list = panelLists.settings
	clear(list)
	for i, def in Settings.LIST do
		if def.section then
			label({ Parent = list, LayoutOrder = i, Size = UDim2.new(1, -8, 0, 26), Text = def.section, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 21 })
		elseif def.kind == "slider" then
			settingSlider(list, i, def)
		else
			settingToggle(list, i, def)
		end
	end
end

-- The Shop: three tabs. Crates and cosmetics cost Shells; world events cost Robux.
local storeTab = "Crates"
local function rebuildStore()
	local list = panelLists.store
	clear(list)
	local shells = player:GetAttribute("Shells") or 0
	local tabs = new("Frame", { Parent = list, LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 34), BackgroundTransparency = 1 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, name in { "Crates", "Game Passes", "World Events" } do
		button({ Parent = tabs, LayoutOrder = i, Size = UDim2.fromOffset(if name == "Crates" then 100 else 136, 30), BackgroundColor3 = if storeTab == name then C.good else C.cardDark, Text = name, TextScaled = false, TextSize = 17 }, function()
			storeTab = name
			rebuildStore()
		end)
	end
	local function row(order: number, icon: string?, title: string, sub: string, buttonText: string, buttonColor: Color3, onClick: () -> (), height: number?)
		local r = UIKit.block({ Parent = list, LayoutOrder = order, Size = UDim2.new(1, -8, 0, height or 66) })
		local box = UIKit.block({ Parent = r, Position = UDim2.fromOffset(6, 7), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = C.cardDark })
		if icon then
			Icons.make(icon, box, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05))
		else
			-- Not out yet: a drawn padlock where the picture will go.
			local lockBox = Glyphs.holder({ Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 32), ZIndex = box.ZIndex + 1 })
			Glyphs.lock(lockBox, true, Color3.fromRGB(170, 160, 140))
		end
		local x = 66
		label({ Parent = r, Position = UDim2.fromOffset(x, 6), Size = UDim2.new(1, -x - 110, 0, 22), Text = title, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 19 })
		label({ Parent = r, Position = UDim2.fromOffset(x, 30), Size = UDim2.new(1, -x - 110, 0, 32), Text = sub, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextColor3 = C.textLight, TextScaled = false, TextSize = 13 })
		button({ Parent = r, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 18), Size = UDim2.fromOffset(96, 30), BackgroundColor3 = buttonColor, Text = buttonText, TextScaled = false, TextSize = 17 }, onClick)
		return r
	end
	local function comingSoon(order: number, sub: string)
		row(order, nil, "???", sub, "Soon", C.cardDark, function() end)
	end
	if storeTab == "Crates" then
		for i, e in StoreList.CRATES do
			local def = Items.CRATES[e.item]
			local loot = if def then def.loot else {}
			local perRow = 6
			local lines = math.ceil(#loot / perRow)
			local r = row(i, e.item, Items[e.item].name, if def then ("%s crate, %d-%d items. What's inside:"):format(def.rarity, def.rolls[1], def.rolls[2]) else "", e.price .. " Shells", if shells >= e.price then C.good else C.cardDark, function()
				Remotes.StoreBuy:FireServer(e.id)
			end, 76 + lines * 66)
			-- The loot table: every item it can hold, how many, and the chance of each pick.
			local total = 0
			for _, l in loot do
				total += l[4]
			end
			local grid = new("Frame", { Parent = r, Position = UDim2.fromOffset(8, 66), Size = UDim2.new(1, -16, 0, lines * 66), BackgroundTransparency = 1 }, {
				new("UIGridLayout", { CellSize = UDim2.fromOffset(58, 62), CellPadding = UDim2.fromOffset(4, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for j, l in loot do
				local cell = UIKit.block({ Parent = grid, LayoutOrder = j, BackgroundColor3 = C.cardDark })
				Icons.make(l[1], cell, UDim2.fromOffset(34, 34), UDim2.new(0.5, -17, 0, 2))
				local amount = if l[2] == l[3] then tostring(l[2]) else l[2] .. "-" .. l[3]
				label({ Parent = cell, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 13), Text = "x" .. amount, TextScaled = false, TextSize = 12 })
				local pct = l[4] / math.max(total, 0.001) * 100
				label({ Parent = cell, Position = UDim2.fromOffset(0, 47), Size = UDim2.new(1, 0, 0, 13), Text = (if pct < 1 then ("%.1f%%"):format(pct) else ("%d%%"):format(math.floor(pct + 0.5))), TextScaled = false, TextSize = 12, TextColor3 = if pct < 5 then C.gold else C.textLight })
			end
		end
		comingSoon(#StoreList.CRATES + 1, "A new crate is coming soon.")
	elseif storeTab == "Game Passes" then
		label({ Parent = list, LayoutOrder = 1, Size = UDim2.new(1, -8, 0, 30), Text = "Game passes are coming soon.", TextWrapped = true, TextScaled = false, TextSize = 15 })
		for i = 1, 4 do
			comingSoon(1 + i, "Coming soon.")
		end
	else
		label({ Parent = list, LayoutOrder = 1, Size = UDim2.new(1, -8, 0, 34), Text = "Set off an event for the whole server.", TextWrapped = true, TextScaled = false, TextSize = 15 })
		local EVENT_ICON = { event_meteors = "moonstone", event_eruption = "obsidian", event_double_xp = "star_shard" }
		for i, e in StoreList.EVENTS do
			local ready = e.product and e.product > 0
			row(i + 1, EVENT_ICON[e.id], e.name, e.text, if ready then "R$ " .. e.robux else "Soon", if ready then C.good else C.cardDark, function()
				Remotes.StoreBuy:FireServer(e.id)
			end)
		end
		comingSoon(#StoreList.EVENTS + 2, "More events are coming soon.")
	end
end

-- Tribes (T): one wide window with three pages, styled after the tribe screens of
-- the old island games but in Tidebound's driftwood look:
--   list    tribes on this server on the left, the picked one on the right with its
--           banner, members and Join / Ask to join; "Start a tribe" under the list
--   create  name, a banner that shows your colour and letter as you go, colour
--           swatches and R/G/B sliders, a member limit slider, open or invite only
--   mine    your banner and settings on the left (chief: open/invite only, limit),
--           members with level coins on the right (chief: Kick, Make chief), then
--           islanders you can invite
-- The server sends every tribe on each change (Tribes.lua).
local tribeList: { any } = {}
local TRIBE_COLORS = {
	Color3.fromRGB(214, 64, 52), Color3.fromRGB(236, 150, 40), Color3.fromRGB(240, 210, 60), Color3.fromRGB(90, 180, 70),
	Color3.fromRGB(60, 170, 200), Color3.fromRGB(70, 100, 220), Color3.fromRGB(160, 80, 210), Color3.fromRGB(236, 120, 180),
	Color3.fromRGB(120, 72, 44), Color3.fromRGB(46, 120, 96), Color3.fromRGB(110, 20, 70), Color3.fromRGB(230, 230, 220),
}
local newTribe = { name = "", color = TRIBE_COLORS[1], max = 5, open = true }
local tribeView = { page = "list", selected = nil :: string? }

-- One slider drag at a time, shared by every slider in the tribe window, so
-- rebuilding the window never leaves input hooks behind.
local sliderDrag: { input: InputObject, set: (number) -> () }? = nil
UserInputService.InputChanged:Connect(function(input)
	local d = sliderDrag
	if d and (input == d.input or (d.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
		d.set(input.Position.X)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	local d = sliderDrag
	if d and (input == d.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
		sliderDrag = nil
	end
end)

-- A chunky slider: a rounded groove and a round knob that shows the value on it.
local function knobSlider(parent: Instance, props: { [string]: any }, min: number, max: number, value: number, fill: Color3, onChange: (number) -> ())
	local track = new("TextButton", { Parent = parent, Position = props.Position, Size = props.Size, BackgroundColor3 = C.cardDark, Text = "", AutoButtonColor = false }, {
		UIKit.round(),
		new("UIStroke", { Color = C.wood, Thickness = 2 }),
	})
	local bar = new("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = fill, BorderSizePixel = 0 }, { UIKit.round() })
	local kpx = math.max(22, props.Size.Y.Offset + 16)
	local knob = new("Frame", { Parent = track, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(kpx, kpx), BackgroundColor3 = C.wood, ZIndex = 3 }, {
		UIKit.round(),
		new("UIStroke", { Color = C.brass, Thickness = 2 }),
	})
	local num = label({ Parent = knob, Size = UDim2.fromScale(1, 1), Text = "", TextScaled = true, ZIndex = 4 })
	new("UIPadding", { Parent = num, PaddingTop = UDim.new(0.2, 0), PaddingBottom = UDim.new(0.2, 0), PaddingLeft = UDim.new(0.12, 0), PaddingRight = UDim.new(0.12, 0) })
	local function show(v: number)
		local r = (v - min) / math.max(1, max - min)
		bar.Size = UDim2.fromScale(r, 1)
		knob.Position = UDim2.fromScale(r, 0.5)
		num.Text = tostring(v)
	end
	show(value)
	local function setFrom(x: number)
		local r = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local v = math.floor(min + r * (max - min) + 0.5)
		show(v)
		onChange(v)
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliderDrag = { input = input, set = setFrom }
			setFrom(input.Position.X)
		end
	end)
	return track, bar
end

-- A tribe's banner with its first letter on the cloth.
local function tribeBanner(parent: Instance, props: { [string]: any }, colour: Color3, name: string?): Frame
	props.Parent = parent
	local holder = Glyphs.holder(props)
	new("UIAspectRatioConstraint", { Parent = holder, AspectRatio = 0.8 })
	local cloth = Glyphs.banner(holder, colour)
	local letter = if name and #name > 0 then string.upper(string.sub(name, 1, 1)) else ""
	local _, _, v = colour:ToHSV()
	label({ Parent = cloth, Size = UDim2.fromScale(1, 0.8), Position = UDim2.fromScale(0, 0.1), Text = letter, TextScaled = true, TextColor3 = if v > 0.85 and colour.R + colour.G + colour.B > 2.3 then C.wood else C.text, ZIndex = cloth.ZIndex + 2 })
	return holder
end

-- A small tag: "Open" in green or "Invite only" in amber.
local function openTag(parent: Instance, props: { [string]: any }, open: boolean)
	props.BackgroundColor3 = if open then Color3.fromRGB(62, 120, 54) else Color3.fromRGB(150, 96, 40)
	local f = new("Frame", props, { corner(5), new("UIStroke", { Color = C.wood, Thickness = 1.5 }) })
	label({ Parent = f, Size = UDim2.fromScale(1, 1), Text = if open then "Open" else "Invite only", TextScaled = false, TextSize = 14, ZIndex = f.ZIndex + 1 })
	return f
end

local function levelOf(m: any): number
	local p = Players:GetPlayerByUserId(m.id)
	return (p and p:GetAttribute("Level")) or m.level or 1
end

-- One member row: level coin, name, a crown for the chief, then any buttons.
local function memberRow(parent: Instance, order: number, m: any, tint: Color3, buttons: { { text: string, color: Color3, onClick: () -> () } }?)
	local row = new("Frame", { Parent = parent, LayoutOrder = order, Size = UDim2.new(1, -6, 0, 40), BackgroundColor3 = C.card }, {
		corner(6),
		new("UIStroke", { Color = C.wood, Thickness = 1.5, Transparency = 0.4 }),
	})
	new("Frame", { Parent = row, Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = tint, BorderSizePixel = 0 }, { corner(3) })
	UIKit.levelBadge({ Parent = row, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(30, 30), ZIndex = 2 }, levelOf(m))
	local nameX = 50
	if m.chief then
		local crown = Glyphs.holder({ Parent = row, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 48, 0.5, -1), Size = UDim2.fromOffset(20, 18), ZIndex = 2 })
		Glyphs.crown(crown)
		nameX = 72
	end
	label({ Parent = row, Position = UDim2.fromOffset(nameX, 0), Size = UDim2.new(1, -nameX - (#(buttons or {}) * 78) - 8, 1, 0), Text = m.name, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 18, TextColor3 = if m.id == player.UserId then C.star else C.text, TextTruncate = Enum.TextTruncate.AtEnd })
	for i, b in buttons or {} do
		button({ Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8 - (i - 1) * 78, 0.5, 0), Size = UDim2.fromOffset(72, 28), BackgroundColor3 = b.color, Text = b.text, TextScaled = false, TextSize = 15 }, b.onClick)
	end
	return row
end

local function scroller(parent: Instance, props: { [string]: any }): ScrollingFrame
	props.BackgroundTransparency = 1
	props.BorderSizePixel = 0
	props.ScrollBarThickness = 5
	props.ScrollBarImageColor3 = C.rim
	props.AutomaticCanvasSize = Enum.AutomaticSize.Y
	props.CanvasSize = UDim2.new()
	props.Parent = parent
	return new("ScrollingFrame", props, { new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }), new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2) }) })
end

local function bigButton(parent: Instance, props: { [string]: any }, text: string, colour: Color3, onClick: () -> ())
	props.BackgroundColor3 = colour
	props.Text = text
	props.TextScaled = false
	props.TextSize = props.TextSize or 22
	props.Parent = parent
	return button(props, onClick)
end

local function rebuildTribe()
	local frame = panels.tribe
	local body = frame:FindFirstChild("Body")
	if body then
		body:Destroy()
	end
	body = new("Frame", { Parent = frame, Name = "Body", Position = UDim2.fromOffset(16, 30), Size = UDim2.new(1, -32, 1, -44), BackgroundTransparency = 1 })
	local titlePlank = frame:FindFirstChild("TitlePlank")
	local titleLabel = titlePlank and titlePlank:FindFirstChildWhichIsA("TextLabel")
	local mine = player:GetAttribute("Tribe")
	local chief = player:GetAttribute("TribeChief") == true
	local myTribe
	for _, t in tribeList do
		if t.name == mine then
			myTribe = t
		end
	end
	if myTribe then
		tribeView.page = "mine"
	elseif tribeView.page == "mine" then
		tribeView.page = "list"
	end
	if titleLabel then
		titleLabel.Text = if tribeView.page == "create" then "Tribe Creation" elseif myTribe then "Your Tribe" else "Tribes"
	end

	-- Left column and right pane shared by the list and mine pages.
	local left = UIKit.block({ Parent = body, Size = UDim2.new(0, 232, 1, 0), BackgroundColor3 = C.card })
	local right = new("Frame", { Parent = body, Position = UDim2.fromOffset(246, 0), Size = UDim2.new(1, -246, 1, 0), BackgroundTransparency = 1 })

	if tribeView.page == "mine" and myTribe then
		local t = myTribe
		left.Size = UDim2.new(0, 232, 1, 0)
		tribeBanner(left, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(110, 138) }, t.color, t.name)
		label({ Parent = left, Position = UDim2.fromOffset(8, 152), Size = UDim2.new(1, -16, 0, 30), Text = t.name, TextScaled = true })
		label({ Parent = left, Position = UDim2.fromOffset(8, 184), Size = UDim2.new(0.5, -8, 0, 22), Text = #t.members .. " / " .. (t.max or 8), TextScaled = false, TextSize = 20 })
		openTag(left, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 184), Size = UDim2.fromOffset(92, 22) }, t.open == true)
		if chief then
			bigButton(left, { Position = UDim2.fromOffset(12, 216), Size = UDim2.new(1, -24, 0, 32), TextSize = 16 }, if t.open then "Make invite only" else "Open to everyone", C.button, function()
				Remotes.TribeAction:FireServer("settings", { open = not t.open })
			end)
			label({ Parent = left, Position = UDim2.fromOffset(12, 254), Size = UDim2.new(1, -24, 0, 18), Text = "Member limit", TextScaled = false, TextSize = 15 })
			local limit = t.max or 8
			knobSlider(left, { Position = UDim2.fromOffset(24, 280), Size = UDim2.new(1, -48, 0, 12) }, 2, 8, limit, t.color, function(v)
				limit = v
			end)
			-- Send the limit when the drag ends, not on every step.
			local sent = limit
			task.spawn(function()
				while body.Parent do
					if not sliderDrag and limit ~= sent then
						sent = limit
						Remotes.TribeAction:FireServer("settings", { max = limit })
					end
					task.wait(0.2)
				end
			end)
		end
		-- Totem (Tribes.lua sends whether it stands and what it pays).
		-- The chief places it straight from here: no crafting (Tribes.lua action "totem").
		if t.totem ~= nil then
			label({ Parent = left, Position = UDim2.fromOffset(8, 296), Size = UDim2.new(1, -16, 0, 18), Text = if t.totem then "Totem standing" .. (if t.totemPay then ", +" .. t.totemPay .. " Shells a payout" else "") else "No totem placed", TextWrapped = true, TextScaled = false, TextSize = 13, TextColor3 = if t.totem then C.star else C.text })
		end
		if chief and not t.totem then
			bigButton(left, { Position = UDim2.fromOffset(12, 316), Size = UDim2.new(1, -24, 0, 28), TextSize = 16 }, "Place tribe totem", C.good, function()
				Remotes.TribeAction:FireServer("totem")
				UI.closePanels()
			end)
		end
		bigButton(left, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -24, 0, 40) }, "Leave tribe", C.bad, function()
			Remotes.TribeAction:FireServer("leave")
		end)

		-- Right: members inside a border in the tribe's colour, then invites.
		local pane = UIKit.block({ Parent = right, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.card })
		new("UIStroke", { Parent = pane, Color = t.color, Thickness = 4 })
		local list = scroller(pane, { Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20) })
		local order = 0
		local function nextOrder()
			order += 1
			return order
		end
		label({ Parent = list, LayoutOrder = nextOrder(), Size = UDim2.new(1, -6, 0, 26), Text = "Members", TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 21 })
		for _, m in t.members do
			local buttons = nil
			if chief and m.id ~= player.UserId then
				buttons = {
					{ text = "Kick", color = C.bad, onClick = function()
						Remotes.TribeAction:FireServer("kick", m.id)
					end },
					{ text = "Chief", color = C.button, onClick = function()
						Remotes.TribeAction:FireServer("chief", m.id)
					end },
				}
			end
			memberRow(list, nextOrder(), m, t.color, buttons)
		end
		label({ Parent = list, LayoutOrder = nextOrder(), Size = UDim2.new(1, -6, 0, 30), Text = "Invite islanders", TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, TextScaled = false, TextSize = 21 })
		local any = false
		for _, p in Players:GetPlayers() do
			if p ~= player and not p:GetAttribute("Tribe") then
				any = true
				memberRow(list, nextOrder(), { id = p.UserId, name = p.DisplayName, level = p:GetAttribute("Level") or 1 }, C.cardDark, { { text = "Invite", color = C.good, onClick = function()
					Remotes.TribeAction:FireServer("invite", p.UserId)
				end } })
			end
		end
		if not any then
			label({ Parent = list, LayoutOrder = nextOrder(), Size = UDim2.new(1, -6, 0, 22), Text = "Everyone here is already in a tribe.", TextScaled = false, TextSize = 15 })
		end
		label({ Parent = list, LayoutOrder = nextOrder(), Size = UDim2.new(1, -6, 0, 40), Text = "Tribe mates can't hurt each other and can use each other's builds, unless they're locked.", TextWrapped = true, TextScaled = false, TextSize = 14 })
		return
	end

	if tribeView.page == "create" then
		left:Destroy()
		right:Destroy()
		-- Name across the top.
		label({ Parent = body, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 20), Text = "Name", TextScaled = false, TextSize = 18 })
		local nameBox = UIKit.block({ Parent = body, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = C.cardDark })
		local input = new("TextBox", { Parent = nameBox, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = newTribe.name, PlaceholderText = "Name your tribe (3 to 18 letters)", PlaceholderColor3 = C.rim, TextColor3 = C.text, FontFace = UIKit.FontFace, TextSize = 24, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Center })
		-- Banner preview on the left, redrawn as the name or colour changes.
		local previewBox = UIKit.block({ Parent = body, Position = UDim2.fromOffset(0, 78), Size = UDim2.new(0, 190, 1, -136), BackgroundColor3 = C.card })
		local previewName = label({ Parent = previewBox, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -16, 0, 26), Text = "", TextScaled = true })
		local preview: Frame? = nil
		local function redraw()
			if preview then
				preview:Destroy()
			end
			preview = tribeBanner(previewBox, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.new(0, 130, 1, -54) }, newTribe.color, newTribe.name)
			previewName.Text = if #newTribe.name > 0 then newTribe.name else "Your tribe"
		end
		redraw()
		input:GetPropertyChangedSignal("Text"):Connect(function()
			if #input.Text > 18 then
				input.Text = string.sub(input.Text, 1, 18)
			end
			local first = string.sub(newTribe.name, 1, 1)
			newTribe.name = input.Text
			if string.sub(newTribe.name, 1, 1) ~= first then
				redraw()
			else
				previewName.Text = if #newTribe.name > 0 then newTribe.name else "Your tribe"
			end
		end)

		-- Right: colour, member limit, who can join.
		local opts = UIKit.block({ Parent = body, Position = UDim2.fromOffset(204, 78), Size = UDim2.new(1, -204, 1, -136), BackgroundColor3 = C.card })
		label({ Parent = opts, Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, 20), Text = "Colour", TextScaled = false, TextSize = 20 })
		local swatches = new("Frame", { Parent = opts, Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -20, 0, 26), BackgroundTransparency = 1 }, {
			new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local chip = new("Frame", { Parent = opts, Position = UDim2.fromOffset(14, 60), Size = UDim2.fromOffset(66, 70), BackgroundColor3 = newTribe.color }, { corner(8), new("UIStroke", { Color = C.wood, Thickness = 3 }) })
		local function setColour(c: Color3)
			newTribe.color = c
			chip.BackgroundColor3 = c
			redraw()
		end
		for i, col in TRIBE_COLORS do
			local sw = new("TextButton", { Parent = swatches, LayoutOrder = i, Size = UDim2.fromOffset(24, 24), BackgroundColor3 = col, Text = "", AutoButtonColor = false }, { corner(6), new("UIStroke", { Color = C.wood, Thickness = 2 }) })
			UIKit.juice(sw, 1.15)
			sw.Activated:Connect(function()
				newTribe.color = col
				rebuildTribe()
			end)
		end
		-- R, G, B: each groove is filled with its own channel colour.
		local chans = { "R", "G", "B" }
		local tints = { Color3.fromRGB(200, 60, 50), Color3.fromRGB(70, 170, 70), Color3.fromRGB(60, 110, 210) }
		for k = 1, 3 do
			local cur = { math.floor(newTribe.color.R * 255 + 0.5), math.floor(newTribe.color.G * 255 + 0.5), math.floor(newTribe.color.B * 255 + 0.5) }
			knobSlider(opts, { Position = UDim2.fromOffset(108, 74 + (k - 1) * 26), Size = UDim2.new(1, -132, 0, 8) }, 0, 255, cur[k], tints[k], function(v)
				local c = { math.floor(newTribe.color.R * 255 + 0.5), math.floor(newTribe.color.G * 255 + 0.5), math.floor(newTribe.color.B * 255 + 0.5) }
				c[k] = v
				setColour(Color3.fromRGB(c[1], c[2], c[3]))
			end)
			label({ Parent = opts, Position = UDim2.fromOffset(86, 68 + (k - 1) * 26), Size = UDim2.fromOffset(14, 20), Text = chans[k], TextScaled = false, TextSize = 13 })
		end
		label({ Parent = opts, Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 0, 20), Text = "Max members", TextScaled = false, TextSize = 20 })
		knobSlider(opts, { Position = UDim2.fromOffset(40, 174), Size = UDim2.new(1, -80, 0, 12) }, 2, 8, newTribe.max, C.xp, function(v)
			newTribe.max = v
		end)
		label({ Parent = opts, Position = UDim2.fromOffset(0, 194), Size = UDim2.new(1, 0, 0, 20), Text = "Who can join", TextScaled = false, TextSize = 20 })
		for i, o in { { true, "Open to all" }, { false, "Invite only" } } do
			local on = newTribe.open == o[1]
			local b = bigButton(opts, { AnchorPoint = Vector2.new(if i == 1 then 1 else 0, 0), Position = UDim2.new(0.5, if i == 1 then -6 else 6, 0, 218), Size = UDim2.fromOffset(128, 32), TextSize = 16 }, o[2], if on then (if o[1] then Color3.fromRGB(62, 120, 54) else Color3.fromRGB(150, 96, 40)) else C.cardDark, function()
				newTribe.open = o[1]
				rebuildTribe()
			end)
			if on then
				(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = C.star
			end
		end

		-- Bottom: back and create.
		bigButton(body, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(0.5, -8, 0, 46), TextSize = 24 }, "Back to list", C.button, function()
			tribeView.page = "list"
			rebuildTribe()
		end)
		bigButton(body, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.new(0.5, -8, 0, 46), TextSize = 24 }, "Create tribe", C.good, function()
			Remotes.TribeAction:FireServer("create", newTribe.name, newTribe.color, { max = newTribe.max, open = newTribe.open })
		end)
		return
	end

	-- List page: tribes on the left, the picked one on the right.
	label({ Parent = left, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 22), Text = "On this island", TextScaled = false, TextSize = 19 })
	local cards = scroller(left, { Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 1, -96) })
	local picked
	for _, t in tribeList do
		if t.name == tribeView.selected then
			picked = t
		end
	end
	picked = picked or tribeList[1]
	if #tribeList == 0 then
		label({ Parent = cards, Size = UDim2.new(1, -6, 0, 60), Text = "No tribes yet.", TextScaled = false, TextSize = 16 })
	end
	for i, t in tribeList do
		local sel = picked == t
		local card = new("TextButton", { Parent = cards, LayoutOrder = i, Size = UDim2.new(1, -6, 0, 58), BackgroundColor3 = if sel then C.panel else C.cardDark, Text = "", AutoButtonColor = false }, {
			corner(6),
			new("UIStroke", { Color = if sel then C.star else C.wood, Thickness = if sel then 3 else 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
		UIKit.juice(card, 1.03)
		tribeBanner(card, { Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(40, 50) }, t.color, t.name)
		label({ Parent = card, Position = UDim2.fromOffset(52, 4), Size = UDim2.new(1, -58, 0, 26), Text = t.name, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true })
		label({ Parent = card, Position = UDim2.fromOffset(52, 32), Size = UDim2.fromOffset(50, 20), Text = #t.members .. "/" .. (t.max or 8), TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 16 })
		openTag(card, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 32), Size = UDim2.fromOffset(84, 20) }, t.open == true)
		card.Activated:Connect(function()
			tribeView.selected = t.name
			rebuildTribe()
		end)
	end
	bigButton(left, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, 46) }, "Start a tribe", C.good, function()
		tribeView.page = "create"
		rebuildTribe()
	end)

	local pane = UIKit.block({ Parent = right, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.card })
	if not picked then
		tribeBanner(pane, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(120, 150) }, Color3.fromRGB(150, 140, 120), "?")
		label({ Parent = pane, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 206), Size = UDim2.new(1, -40, 0, 60), Text = "No tribes on this island yet. Start one and lead the island.", TextWrapped = true, TextScaled = false, TextSize = 20 })
		return
	end
	new("UIStroke", { Parent = pane, Color = picked.color, Thickness = 4 })
	tribeBanner(pane, { Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(76, 96) }, picked.color, picked.name)
	label({ Parent = pane, Position = UDim2.fromOffset(100, 14), Size = UDim2.new(1, -112, 0, 38), Text = picked.name, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true })
	label({ Parent = pane, Position = UDim2.fromOffset(100, 58), Size = UDim2.fromOffset(110, 26), Text = #picked.members .. " / " .. (picked.max or 8) .. " members", TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 18 })
	openTag(pane, { Position = UDim2.fromOffset(222, 60), Size = UDim2.fromOffset(96, 24) }, picked.open == true)
	local members = scroller(pane, { Position = UDim2.fromOffset(12, 116), Size = UDim2.new(1, -24, 1, -180) })
	for i, m in picked.members do
		memberRow(members, i, m, picked.color, nil)
	end
	local full = #picked.members >= (picked.max or 8)
	bigButton(pane, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -40, 0, 44) }, if full then "Tribe is full" elseif picked.open then "Join tribe" else "Ask to join", if full then C.cardDark elseif picked.open then C.good else C.button, function()
		if not full then
			Remotes.TribeAction:FireServer("request", picked.name)
		end
	end)
end

-- An invite (or, for a chief, someone asking to join): Accept / Decline, top centre,
-- with the tribe's banner.
local function tribePopup(kind: string, tribeName: string, color: Color3, fromName: string, fromId: number?)
	local pop = UIKit.panel({ Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.fromOffset(400, 104), ZIndex = 20 })
	tribeBanner(pop, { Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(46, 58), ZIndex = 21 }, color, tribeName)
	label({ Parent = pop, Position = UDim2.fromOffset(68, 8), Size = UDim2.new(1, -78, 0, 44), Text = if kind == "invite" then fromName .. " invited you to " .. tribeName else fromName .. " wants to join " .. tribeName, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 18, ZIndex = 21 })
	local function close()
		pop:Destroy()
	end
	button({ Parent = pop, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, 26, 1, -10), Size = UDim2.fromOffset(120, 34), BackgroundColor3 = C.good, Text = "Accept", TextScaled = false, TextSize = 18, ZIndex = 21 }, function()
		if kind == "invite" then
			Remotes.TribeAction:FireServer("accept", tribeName)
		else
			Remotes.TribeAction:FireServer("admit", fromId)
		end
		close()
	end)
	button({ Parent = pop, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 38, 1, -10), Size = UDim2.fromOffset(120, 34), BackgroundColor3 = C.bad, Text = "Decline", TextScaled = false, TextSize = 18, ZIndex = 21 }, function()
		if kind == "invite" then
			Remotes.TribeAction:FireServer("decline", tribeName)
		end
		close()
	end)
	task.delay(30, function()
		if pop.Parent then
			close()
		end
	end)
end

local rebuilders = { quests = rebuildQuests, shop = rebuildShop, chest = rebuildChest, wanderer = rebuildWanderer, settings = rebuildSettings, store = rebuildStore, tribe = rebuildTribe }
rebuilders.rewards = function() Rewards.render(panels.rewards, panelLists.rewards) end
for kind in TRADERS do
	rebuilders[kind] = traderRebuilder(kind)
end

-- Opens or refreshes the chest panel; contents == nil closes it (the chest broke).
function UI.showChest(model: Model?, contents: { [string]: number }?, cap: number?)
	if not model or not contents then
		chest.model = nil
		if openPanel == "chest" then
			UI.closePanels()
		end
		return
	end
	chest.model, chest.contents, chest.cap = model, contents, cap or 0
	if openPanel == "chest" then
		rebuildChest()
	else
		UI.openPanel("chest")
	end
end

function UI.openPanel(name: string)
	UI.closePanels()
	if name == "rewards" then Remotes.RewardRequest:FireServer("sync") end
	if panels[name] then
		openPanel = name
		rebuilders[name]()
		panels[name].Visible = true
	end
end

function UI.togglePanel(name: string)
	if openPanel == name then
		UI.closePanels()
	else
		UI.openPanel(name)
	end
end

function UI.closePanels()
	NpcDialogue.close()
	for _, p in panels do
		p.Visible = false
	end
	openPanel = nil
end

local function refreshOpen()
	if openPanel then
		rebuilders[openPanel]()
	end
end

-- Public -----------------------------------------------------------------------

-- Armour readout above the stats: how much of a hit your worn armour blocks from
-- beasts and from other players (the same sums the server uses), with a toast when
-- it changes, like "+8% vs mobs".
local armourBadges: { mob: TextLabel?, player: TextLabel? } = {}
local armourRowRef: Frame? = nil
local lastDefense: { mob: number, player: number }? = nil
local function defenseFor(vs: string): number
	local total = 0
	for _, id in state.armour or {} do
		local item = Items[id]
		if item then
			local mult = if vs == "mob" then item.vsMob elseif vs == "player" then item.vsPlayer else 1
			total += (item.defense or 0) * (mult or 1)
		end
	end
	return math.min(total, 0.9)
end
local function updateArmour()
	local mob, plr = defenseFor("mob"), defenseFor("player")
	if armourBadges.mob then
		armourBadges.mob.Text = math.floor(mob * 100 + 0.5) .. "%"
		armourBadges.player.Text = math.floor(plr * 100 + 0.5) .. "%"
	end
	-- Only worth showing once you're wearing something.
	if armourRowRef then
		armourRowRef.Visible = mob > 0 or plr > 0
	end
	if lastDefense then
		local dm = math.floor((mob - lastDefense.mob) * 100 + 0.5)
		local dp = math.floor((plr - lastDefense.player) * 100 + 0.5)
		if dm ~= 0 or dp ~= 0 then
			local function sign(n)
				return (if n > 0 then "+" else "") .. n .. "%"
			end
			UI.notify(sign(dm) .. " vs mobs  ·  " .. sign(dp) .. " vs players", if dm + dp >= 0 then "good" else "warn")
		end
	end
	lastDefense = { mob = mob, player = plr }
end

function UI.setInventory(items, equipped, armour, bagSize)
	state.items, state.equipped, state.armour, state.bagSize = items, equipped, armour, bagSize
	rebuildHotbar()
	updateArmour()
	refreshOpen()
end

function UI.setQuests(progress, claimed, path)
	questProgress, questClaimed = progress, claimed
	refreshOpen()
	if path then
		require(script.Parent.Tutorial).setPath(path)
		require(script.Parent.Guide).setPath(path)
	end
end

function UI.setRewards(value)
	Rewards.set(value)
	if openPanel == "rewards" then rebuilders.rewards() end
	Rewards.afterSet()
end

-- Top-left menu: carved wooden tiles. Each has its name above, the icon on a tan
-- board set into a dark wood frame with brass nails in the corners, and its key on a
-- small brass tag hanging off the corner. Hover lifts and tilts the tile a touch,
-- pressing sinks it.
local function menuButton(parent: Instance, order: number, text: string, key: string, icon: string, onClick: () -> ())
	local holder = new("Frame", { Parent = parent, LayoutOrder = order, Size = UDim2.fromOffset(66, 76), BackgroundTransparency = 1 })
	label({ Parent = holder, Size = UDim2.new(1, 0, 0, 16), Text = text, TextScaled = false, TextSize = 16 })
	local b = new("TextButton", { Parent = holder, Name = "Menu" .. text, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(54, 54), BackgroundColor3 = C.panel, BackgroundTransparency = 0, Text = "", AutoButtonColor = false }, {
		corner(9),
		new("UIStroke", { Color = C.wood, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 250, 236), Color3.fromRGB(200, 184, 150)) }),
	})
	-- inner stitch line, like the panels
	new("Frame", { Parent = b, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -7, 1, -7), BackgroundTransparency = 1, ZIndex = 1 }, {
		corner(6),
		new("UIStroke", { Color = C.rim, Thickness = 1, Transparency = 0.3 }),
	})
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 } } do
		new("Frame", { Parent = b, AnchorPoint = Vector2.new(c[1], c[2]), Position = UDim2.new(c[1], if c[1] == 0 then 3 else -3, c[2], if c[2] == 0 then 3 else -3), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = C.brass, ZIndex = 2 }, { UIKit.round() })
	end
	local pic = Icons.make(icon, b, UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.1, 0.08))
	pic.ZIndex = 2
	local cap = new("Frame", { Parent = b, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 5, 1, 5), Size = UDim2.fromOffset(19, 19), BackgroundColor3 = C.brass, ZIndex = 3 }, { corner(5), new("UIStroke", { Color = C.wood, Thickness = 2 }) })
	label({ Parent = cap, Size = UDim2.fromScale(1, 1), Text = key, TextScaled = false, TextSize = 13, ZIndex = 3 })
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		cap.Visible = false
	end
	local scale = UIKit.juice(b, 1.08)
	b.MouseEnter:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = -4 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	end)
	b.Activated:Connect(function()
		-- a small bounce so a tap on a phone shows it landed
		scale.Scale = 0.9
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		onClick()
	end)
	return b
end

function UI.init(cb)
	callbacks = cb
	Favourites.Changed:Connect(function()
		if hotbar then
			rebuildHotbar()
		end
	end)
	gui = new("ScreenGui", { Name = "TideboundHUD", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
	UI.root = gui
	UIKit.fitScreen(gui)
	UIKit.setUserScale(Settings.get("uiScale") / 100)
	Settings.Changed:Connect(function(key, value)
		if key == "uiScale" then
			UIKit.setUserScale(value / 100)
		end
	end)

	-- XP bar (top centre): "Lv. 2 [ 21 / 44 XP ] Lv. 3"
	local xpRow = new("Frame", { Parent = gui, Name = "XpBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(420, 26), BackgroundTransparency = 1 })
	levelLeft = label({ Parent = xpRow, Size = UDim2.fromOffset(60, 22), Position = UDim2.fromOffset(0, 2), Text = "Lv. 1", TextScaled = false, TextSize = 22 })
	levelRight = label({ Parent = xpRow, AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(60, 22), Position = UDim2.new(1, 0, 0, 2), Text = "Lv. 2", TextScaled = false, TextSize = 22 })
	local xpBack = new("Frame", { Parent = xpRow, Position = UDim2.fromOffset(66, 3), Size = UDim2.new(1, -132, 0, 20), BackgroundColor3 = C.panel, BackgroundTransparency = UIKit.PANEL_ALPHA }, { corner(6), stroke(C.rim, 2) })
	xpFill = new("Frame", { Parent = xpBack, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.xp, BorderSizePixel = 0 }, { corner(6) })
	xpText = label({ Parent = xpBack, Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 2, TextScaled = false, TextSize = 15 })

	-- Compass strip under the XP bar
	compass = new("Frame", { Parent = gui, Name = "Compass", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 36), Size = UDim2.fromOffset(300, 18), BackgroundTransparency = 1, ClipsDescendants = true })
	for deg = 0, 345, 15 do
		local names = { [0] = "N", [90] = "E", [180] = "S", [270] = "W" }
		local cardinal = names[deg]
		local l = UIKit.hudText({ Parent = compass, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(30, if cardinal then 18 else 13), Text = cardinal or tostring(deg), TextColor3 = if cardinal then C.star else C.textLight })
		table.insert(compassMarks, { label = l, deg = deg })
	end
	new("Frame", { Parent = compass, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(2, 4), BackgroundColor3 = C.textLight, BorderSizePixel = 0 })

	-- Target bar: the name and HP of whatever you're hitting
	targetFrame = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(300, 44), BackgroundTransparency = 1, Visible = false })
	local targetBack = new("Frame", { Parent = targetFrame, Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = C.cardDark, BackgroundTransparency = UIKit.PANEL_ALPHA }, { corner(6), stroke(C.rim, 2) })
	targetFill = new("Frame", { Parent = targetBack, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.xp, BorderSizePixel = 0 }, { corner(6) })
	targetHp = UIKit.hudText({ Parent = targetBack, Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 2, TextScaled = false, TextSize = 18 })
	targetName = UIKit.hudText({ Parent = targetFrame, Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, 18), Text = "", TextScaled = false, TextSize = 16 })

	-- Menu (top left): icon buttons in a row, then the Shells counter
	local menu = new("Frame", { Parent = gui, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(508, 80), BackgroundTransparency = 1 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local inventoryTile = menuButton(menu, 1, "Inventory", "C", "leather_bag", function()
		callbacks.onInventory()
	end)
	menuButton(menu, 2, "Tribe", "T", "icon_tribe", function()
		UI.togglePanel("tribe")
	end)
	menuButton(menu, 3, "Shop", "B", "icon_shop", function()
		UI.togglePanel("store")
	end)
	menuButton(menu, 4, "Settings", "P", "icon_settings", function()
		UI.togglePanel("settings")
	end)
	menuButton(menu, 5, "Quests", "Q", "icon_quests", function()
		callbacks.onMenu("quests")
	end)
	local rewardsTile = menuButton(menu, 6, "Rewards", "Y", "supply_crate", function()
		callbacks.onMenu("rewards")
	end)
	-- Shells: the same carved wooden tile as the menu buttons beside it, with the
	-- shell drawn like their icons (a small 3D model, fitted inside the tile so it
	-- can't clip), and the count on a dark wood tag with a brass edge, like the key
	-- tags. Gaining some pops the tile, counts the number up and floats a "+N" off it.
	local shellsHolder = new("Frame", { Parent = menu, LayoutOrder = 9, Size = UDim2.fromOffset(66, 76), BackgroundTransparency = 1 })
	label({ Parent = shellsHolder, Size = UDim2.new(1, 0, 0, 16), Text = "Shells", TextScaled = false, TextSize = 16 })
	local shellBox = new("Frame", { Parent = shellsHolder, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(54, 54), BackgroundColor3 = C.panel }, {
		corner(9),
		new("UIStroke", { Color = C.wood, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 250, 236), Color3.fromRGB(200, 184, 150)) }),
	})
	new("Frame", { Parent = shellBox, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -7, 1, -7), BackgroundTransparency = 1 }, {
		corner(6),
		new("UIStroke", { Color = C.rim, Thickness = 1, Transparency = 0.3 }),
	})
	for _, c in { { 0, 0 }, { 1, 0 } } do
		new("Frame", { Parent = shellBox, AnchorPoint = Vector2.new(c[1], c[2]), Position = UDim2.new(c[1], if c[1] == 0 then 3 else -3, 0, 3), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = C.brass, ZIndex = 2 }, { UIKit.round() })
	end
	local shellPop = new("UIScale", { Parent = shellBox })
	local shellPic = Icons.make("icon_shells", shellBox, UDim2.fromScale(0.72, 0.72), UDim2.fromScale(0.14, 0.06))
	shellPic.ZIndex = 2
	local plank = new("Frame", { Parent = shellsHolder, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(0, 19), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.wood, ZIndex = 3 }, {
		corner(5),
		new("UIStroke", { Color = C.brass, Thickness = 2 }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
	})
	local shellsLabel = label({ Parent = plank, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = "0", TextScaled = false, TextSize = 15, TextColor3 = C.gold, ZIndex = 4 })
	-- The Rewards panel flies shells into this tile, then the count goes up.
	Rewards.setTargets({ shells = shellBox, bag = inventoryTile, badge = rewardsTile })
	local shownShells = player:GetAttribute("Shells") or 0
	local countTween = 0
	local function gainShells(to: number)
		local from = shownShells
		shownShells = to
		if to <= from or not player:GetAttribute("DataLoaded") then
			shellsLabel.Text = tostring(to)
			return
		end
		countTween += 1
		local mine = countTween
		-- Count up.
		task.spawn(function()
			local t0 = os.clock()
			while mine == countTween do
				local k = math.min(1, (os.clock() - t0) / 0.6)
				shellsLabel.Text = tostring(math.floor(from + (to - from) * (1 - (1 - k) ^ 3) + 0.5))
				if k >= 1 then
					break
				end
				RunService.RenderStepped:Wait()
			end
		end)
		-- Pop.
		shellPop.Scale = 1.45
		TweenService:Create(shellPop, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		-- "+N" floating up and away.
		local plus = UIKit.hudText({ Parent = shellsHolder, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -6, 0, 34), Size = UDim2.fromOffset(80, 22), Text = "+" .. (to - from), TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 22, ZIndex = 5 })
		TweenService:Create(plus, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(1, -6, 0, 4) }):Play()
		for _, d in plus:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6), { TextTransparency = 1 }):Play()
			end
		end
		if plus:IsA("TextLabel") then
			TweenService:Create(plus, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
		task.delay(1.2, function()
			plus:Destroy()
		end)
		-- A ring of little glints round the shell.
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			local spark = new("Frame", { Parent = shellBox, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 4, Rotation = 45 })
			TweenService:Create(spark, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, math.cos(a) * 30, 0.5, math.sin(a) * 30), BackgroundTransparency = 1, Size = UDim2.fromOffset(2, 2) }):Play()
			task.delay(0.55, function()
				spark:Destroy()
			end)
		end
	end

	-- Hotbar (bottom centre)
	hotbar = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(8 * (SLOT + 12), SLOT + 22), BackgroundTransparency = 1 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	-- Stats (bottom right)
	local statsPanel = UIKit.panel({ Parent = gui, Name = "Stats", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10), Size = UDim2.fromOffset(268, 112) })
	local stats = new("Frame", { Parent = statsPanel, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	new("UIPadding", { Parent = stats, PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) })
	new("UIListLayout", { Parent = stats, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center })
	statBar(stats, 1, "Health", C.health)
	statBar(stats, 2, "Bag", C.bag)
	statBar(stats, 3, "Hunger", C.hunger)
	-- Fold button: shrinks the stats to slim bars with no words.
	do
		local folded = false
		local setArrow
		_, setArrow = Glyphs.foldButton({ Parent = statsPanel, Name = "Fold", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(2, 2), Size = UDim2.fromOffset(20, 18), ZIndex = 6 }, 270, function()
			folded = not folded
			statsPanel.Size = UDim2.fromOffset(if folded then 110 else 268, if folded then 64 else 112)
			for _, n in { "Health", "Bag", "Hunger" } do
				local b = bars[n]
				b.name.Visible = not folded
				b.text.Visible = not folded
				b.back.Position = UDim2.new(0, if folded then 0 else 72, 0.5, 0)
				b.back.Size = UDim2.new(1, if folded then 0 else -72, 0, if folded then 10 else 20)
				b.back.Parent.Size = UDim2.new(1, 0, 0, if folded then 12 else 26)
			end
			setArrow(if folded then 90 else 270)
		end)
	end

	-- Air: a row of bubbles above the stats that only shows under water (or while
	-- it refills). Each bubble pops as your air runs down.
	-- Armour badges just above the stats: a shield with a paw (vs mobs) and a shield
	-- with a sword (vs players), each with the % of a hit it blocks.
	local armourRow = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -128), Size = UDim2.fromOffset(268, 28), BackgroundTransparency = 1 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	armourRowRef = armourRow
	armourRow.Visible = false
	for i, spec in { { "mob", "Mobs", Color3.fromRGB(120, 170, 90) }, { "player", "Players", Color3.fromRGB(200, 110, 90) } } do
		local pill = UIKit.panel({ Parent = armourRow, LayoutOrder = i, Size = UDim2.fromOffset(128, 28) })
		local shield = new("Frame", { Parent = pill, Position = UDim2.fromOffset(5, 4), Size = UDim2.fromOffset(18, 20), BackgroundColor3 = spec[3] }, {
			new("UICorner", { CornerRadius = UDim.new(0.45, 0) }),
			new("UIStroke", { Color = C.wood, Thickness = 1.5 }),
		})
		new("Frame", { Parent = shield, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 12), BackgroundColor3 = C.rim, BorderSizePixel = 0 })
		label({ Parent = pill, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(0, 58, 1, 0), Text = "vs " .. spec[2], TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false, TextSize = 13 })
		armourBadges[spec[1]] = label({ Parent = pill, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -7, 0, 0), Size = UDim2.new(0, 40, 1, 0), Text = "0%", TextXAlignment = Enum.TextXAlignment.Right, TextScaled = false, TextSize = 16, TextColor3 = C.gold })
	end

	local airRow = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -160), Size = UDim2.fromOffset(268, 26), BackgroundTransparency = 1, Visible = false }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local bubbles: { Frame } = {}
	for i = 1, 10 do
		bubbles[i] = new("Frame", { Parent = airRow, LayoutOrder = i, Size = UDim2.fromOffset(20, 20), BackgroundColor3 = rgbAir, BackgroundTransparency = 0.15, BorderSizePixel = 0 }, {
			UIKit.round(),
			new("UIStroke", { Color = Color3.fromRGB(230, 248, 255), Thickness = 1.5, Transparency = 0.2 }),
			new("Frame", { Position = UDim2.fromScale(0.2, 0.18), Size = UDim2.fromScale(0.28, 0.28), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0 }, { UIKit.round() }),
		})
	end
	local function updateAir()
		local air, max = player:GetAttribute("Air"), player:GetAttribute("MaxAir")
		if not air or not max or max <= 0 then
			airRow.Visible = false
			return
		end
		airRow.Visible = air < max - 0.05
		local filled = air / max * #bubbles
		for i, b in bubbles do
			local amount = math.clamp(filled - (#bubbles - i), 0, 1)
			b.BackgroundTransparency = 0.15 + (1 - amount) * 0.85
			b.Size = UDim2.fromOffset(10 + 10 * amount, 10 + 10 * amount)
			b.BackgroundColor3 = if air <= 0 then C.bad else rgbAir
		end
	end
	player:GetAttributeChangedSignal("Air"):Connect(updateAir)
	player:GetAttributeChangedSignal("MaxAir"):Connect(updateAir)

	-- Pickup prompt on screen, just above the hotbar: the item's name, then "[F] Pickup"
	-- (and "[E] Eat" for food). Shows for whatever you point at, or the closest drop.
	promptFrame = new("Frame", { Parent = gui, Name = "PickupPrompt", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -128), Size = UDim2.fromOffset(300, 76), BackgroundTransparency = 1, Visible = false })
	promptName = UIKit.hudText({ Parent = promptFrame, Size = UDim2.new(1, 0, 0, 30), Text = "", TextScaled = false, TextSize = 26 })
	promptKeys = new("Frame", { Parent = promptFrame, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	-- Floating "+XP" / "+Hunger" popups
	popupLayer = new("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })

	-- Notices (top centre, below the XP bar)
	-- Notices float just right of your character (screen centre).
	noticeList = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 70, 0.5, 60), Size = UDim2.fromOffset(460, 280), BackgroundTransparency = 1 })

	-- Pickup feed (right middle)
	feedList = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.55, 0), Size = UDim2.fromOffset(220, 160), BackgroundTransparency = 1 }, {
		new("UIListLayout", { Padding = UDim.new(0, 2), VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Right }),
	})

	-- Build bar (top centre while holding a buildable)
	buildBar = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 108), Size = UDim2.fromOffset(300, 70), BackgroundTransparency = 1, Visible = false })
	local nameBox = UIKit.panel({ Parent = buildBar, Size = UDim2.new(1, 0, 0, 34) })
	buildName = label({ Parent = nameBox, Size = UDim2.new(1, -16, 1, -6), Position = UDim2.fromOffset(8, 3), Text = "", TextScaled = false, TextSize = 24 })
	UIKit.closeButton({ Parent = buildBar, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(56, 24), TextScaled = false, TextSize = 20 }, function()
		callbacks.onCancelBuild()
	end)
	buildHint = label({ Parent = buildBar, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 68), Size = UDim2.fromOffset(440, 18), Text = "Click to place  ·  R rotate  ·  X cancel", TextScaled = false, TextSize = 16 })
	buildStatus = label({ Parent = buildBar, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 88), Size = UDim2.fromOffset(440, 18), Text = "", TextScaled = false, TextSize = 16 })
	-- Buttons for the same controls, so phones can rotate and resize too.
	local controls = new("Frame", { Parent = buildBar, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.fromOffset(300, 30), BackgroundTransparency = 1 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	UIKit.button({ Parent = controls, LayoutOrder = 1, Text = "Rotate", Size = UDim2.fromOffset(84, 28), TextScaled = false, TextSize = 16 }, function()
		callbacks.onBuildRotate()
	end)
	buildSizeRow = new("Frame", { Parent = controls, LayoutOrder = 2, Size = UDim2.fromOffset(150, 28), BackgroundTransparency = 1, Visible = false }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	UIKit.button({ Parent = buildSizeRow, LayoutOrder = 1, Text = "-", Size = UDim2.fromOffset(30, 28), TextScaled = false, TextSize = 20 }, function()
		callbacks.onBuildResize(-1)
	end)
	label({ Parent = buildSizeRow, LayoutOrder = 2, Name = "What", Size = UDim2.fromOffset(70, 28), Text = "Size", TextScaled = false, TextSize = 16 })
	UIKit.button({ Parent = buildSizeRow, LayoutOrder = 3, Text = "+", Size = UDim2.fromOffset(30, 28), TextScaled = false, TextSize = 20 }, function()
		callbacks.onBuildResize(1)
	end)

	makePanel("quests", "Quests")
	makePanel("rewards", "Rewards")
	panels.rewards.Size = UDim2.fromOffset(620, 440)
	makePanel("shop", "Trader")
	makePanel("wanderer", "Trader")
	panels.wanderer.Size = UDim2.fromOffset(440, 480)
	-- Walk away from the trader (or they pack up) and the panel closes.
	RunService.Heartbeat:Connect(function()
		if openPanel == "wanderer" then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or not wanderer or not wanderer.Parent or (wanderer:GetPivot().Position - root.Position).Magnitude > 22 then
				UI.closePanels()
			elseif restockLabel and restockLabel.Parent then
				local w = wanderer :: Model
				local when = if w:GetAttribute("Stays") == true then "Always here" else "Here for " .. tostring(w:GetAttribute("Until") or "a while")
				restockLabel.Text = when .. "  ·  " .. restockText()
			end
		end
	end)
	for kind, t in TRADERS do
		makePanel(kind, t.title)
		panels[kind].Size = UDim2.fromOffset(440, 460)
	end
	-- Walk away from a trader and their panel closes.
	RunService.Heartbeat:Connect(function()
		if openPanel and TRADERS[openPanel] then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local at = workspace:GetAttribute("TraderAt_" .. openPanel)
			if not root or typeof(at) ~= "Vector3" or (at - root.Position).Magnitude > 22 then
				UI.closePanels()
			end
		end
	end)
	makePanel("tribe", "Tribes")
	panels.tribe.Size = UDim2.fromOffset(700, 440)
	panelLists.tribe.Visible = false -- the tribe window lays itself out (rebuildTribe)
	Remotes.TribeState.OnClientEvent:Connect(function(list)
		tribeList = list
		-- Not while you're filling in a new tribe (it would drop the name box's focus),
		-- unless the tribe you just made has arrived: then go straight to its page.
		if openPanel == "tribe" and (tribeView.page ~= "create" or player:GetAttribute("Tribe") ~= nil) then
			rebuildTribe()
		end
	end)
	Remotes.TribeInvite.OnClientEvent:Connect(tribePopup)
	for _, attr in { "Tribe", "TribeChief" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			if openPanel == "tribe" then
				rebuildTribe()
			end
		end)
	end
	makePanel("store", "Shop")
	panels.store.Size = UDim2.fromOffset(480, 480)
	for _, attr in { "Cosmetics", "Trail", "Nameplate" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			if openPanel == "store" then
				rebuildStore()
			end
		end)
	end
	makePanel("settings", "Settings")
	panels.settings.Size = UDim2.fromOffset(460, 500)
	makePanel("chest", "Storage Chest")
	-- Walk away from an open chest and it closes.
	RunService.Heartbeat:Connect(function()
		if openPanel == "chest" then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local m = chest.model
			if not m or not m.Parent or not root or (m:GetPivot().Position - root.Position).Magnitude > 16 then
				chest.model = nil
				UI.closePanels()
			end
		end
	end)

	player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
		lastLevel, lastXp = player:GetAttribute("Level") or 1, player:GetAttribute("XP") or 0
	end)
	for _, attr in { "Hunger", "BagUsed", "BagSize", "Level", "XP" } do
		player:GetAttributeChangedSignal(attr):Connect(updateStats)
	end
	player:GetAttributeChangedSignal("Level"):Connect(rebuildHotbar)
	player:GetAttributeChangedSignal("HealPool"):Connect(healthPending)
	player:GetAttributeChangedSignal("Shells"):Connect(function()
		-- Hold the count while reward shells are still flying to the counter.
		if Rewards.shellsHeldFor() > 0 then
			task.spawn(function()
				while Rewards.shellsHeldFor() > 0 do
					task.wait(0.03)
				end
				gainShells(player:GetAttribute("Shells") or 0)
			end)
			return
		end
		gainShells(player:GetAttribute("Shells") or 0)
		refreshOpen()
	end)
	shellsLabel.Text = tostring(shownShells)
	updateStats()
	if player.Character then
		task.spawn(hookCharacter, player.Character)
	end
	player.CharacterAdded:Connect(hookCharacter)
	RunService.RenderStepped:Connect(function()
		updateHover()
		updateCompass()
	end)
	rebuildHotbar()
end

return UI
