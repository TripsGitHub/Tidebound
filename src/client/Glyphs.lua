-- Little hand-drawn icons made of plain frames (no emoji or symbol characters, so
-- they look the same on every device): arrows, locks, a skull, a gate, a ring, a
-- trader's sack, a chevron. Each function draws into `parent` (a Frame you size and
-- place) and scales with it, because every piece is sized in fractions of it.
local Glyphs = {}

local function part(parent: Instance, props: { [string]: any }, round: number?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	for k, v in props do
		(f :: any)[k] = v
	end
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(round, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function z(parent: GuiObject, add: number): number
	return parent.ZIndex + add
end

local DARK = Color3.fromRGB(40, 30, 20)

-- A clean triangle pointing down, filling the bottom of `parent` (its width), with
-- the apex at the bottom edge. A square turned 45 degrees inside a CanvasGroup that
-- shows only its lower half: crisp straight edges at any size, no rough overlaps.
local function triangle(parent: GuiObject, widthScale: number, raise: number, colour: Color3, zi: number, alpha: number?): CanvasGroup
	local canvas = Instance.new("CanvasGroup")
	canvas.BackgroundTransparency = 1
	canvas.BorderSizePixel = 0
	canvas.AnchorPoint = Vector2.new(0.5, 1)
	canvas.Position = UDim2.fromScale(0.5, 1 - raise)
	canvas.Size = UDim2.fromScale(widthScale, 1)
	canvas.ZIndex = zi
	canvas.GroupTransparency = alpha or 0
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 2 -- a right-angled head: twice as wide as it is tall
	ar.DominantAxis = Enum.DominantAxis.Width
	ar.Parent = canvas
	canvas.Parent = parent
	local sq = Instance.new("Frame")
	sq.BorderSizePixel = 0
	sq.AnchorPoint = Vector2.new(0.5, 0.5)
	sq.Position = UDim2.fromScale(0.5, 0)
	sq.Size = UDim2.fromScale(0.7071, 0.7071 * 2)
	sq.Rotation = 45
	sq.BackgroundColor3 = colour
	sq.ZIndex = zi
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.08, 0)
	c.Parent = sq
	sq.Parent = canvas
	return canvas
end

-- A bold arrow pointing down, in the game's carved-wood style: a soft shadow, a dark
-- outline, the fill, and a light bevel down one side. Rotate `parent` to point it
-- another way (90 = left, 180 = up, 270 = right).
function Glyphs.arrow(parent: GuiObject, colour: Color3, edge: Color3?)
	local e = edge or DARK
	local light = colour:Lerp(Color3.new(1, 1, 1), 0.45)
	-- shadow
	local shadow = Instance.new("Frame")
	shadow.BackgroundTransparency = 1
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Position = UDim2.fromScale(0.05, 0.05)
	shadow.ZIndex = z(parent, 1)
	shadow.Parent = parent
	part(shadow, { Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromScale(0.42, 0.58), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, ZIndex = z(parent, 1) }, 0.25)
	triangle(shadow, 1, 0, Color3.new(0, 0, 0), z(parent, 1), 0.6)
	-- outline
	part(parent, { Position = UDim2.fromScale(0.5, 0.31), Size = UDim2.fromScale(0.44, 0.6), BackgroundColor3 = e, ZIndex = z(parent, 2) }, 0.3)
	triangle(parent, 1, 0, e, z(parent, 2))
	-- fill
	part(parent, { Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromScale(0.3, 0.54), BackgroundColor3 = colour, ZIndex = z(parent, 3) }, 0.3)
	triangle(parent, 0.78, 0.075, colour, z(parent, 3))
	-- bevel: a lighter strip down the left of the shaft
	part(parent, { Position = UDim2.fromScale(0.42, 0.3), Size = UDim2.fromScale(0.08, 0.42), BackgroundColor3 = light, ZIndex = z(parent, 4) }, 0.5)
end

-- Just the head of an arrow, for small buttons where a shaft would be a smudge.
function Glyphs.point(parent: GuiObject, colour: Color3, edge: Color3?)
	local e = edge or DARK
	local holder = Glyphs.holder({ Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(1, 0.75), ZIndex = parent.ZIndex })
	triangle(holder, 1, 0, e, z(parent, 1))
	triangle(holder, 0.7, 0.1, colour, z(parent, 2))
end

-- A padlock, shut or open.
function Glyphs.lock(parent: GuiObject, locked: boolean, colour: Color3?, edge: Color3?)
	local col = colour or Color3.fromRGB(246, 200, 72)
	local e = edge or DARK
	local shackle = part(parent, {
		Position = if locked then UDim2.fromScale(0.5, 0.34) else UDim2.fromScale(0.64, 0.24),
		Size = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z(parent, 1),
	}, 0.5)
	local s = Instance.new("UIStroke")
	s.Color = e
	s.Thickness = math.max(2, parent.AbsoluteSize.X * 0.12)
	s.Parent = shackle
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		s.Thickness = math.max(2, parent.AbsoluteSize.X * 0.12)
	end)
	local body = part(parent, { Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromScale(0.78, 0.52), BackgroundColor3 = col, ZIndex = z(parent, 2) }, 0.18)
	local bs = Instance.new("UIStroke")
	bs.Color = e
	bs.Thickness = 1.5
	bs.Parent = body
	part(body, { Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.24, 0.32), SizeConstraint = Enum.SizeConstraint.RelativeXY, BackgroundColor3 = e, ZIndex = z(parent, 3) }, 0.5)
	part(body, { Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.1, 0.34), BackgroundColor3 = e, ZIndex = z(parent, 3) })
end

-- A skull (bosses).
function Glyphs.skull(parent: GuiObject, colour: Color3?)
	local col = colour or Color3.fromRGB(236, 230, 214)
	part(parent, { Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.84, 0.76), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.7, 0.62), BackgroundColor3 = col, ZIndex = z(parent, 2) }, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromScale(0.5, 0.3), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.25)
	part(parent, { Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.fromScale(0.38, 0.22), BackgroundColor3 = col, ZIndex = z(parent, 2) }, 0.2)
	for _, x in { 0.34, 0.66 } do
		part(parent, { Position = UDim2.fromScale(x, 0.44), Size = UDim2.fromScale(0.2, 0.2), BackgroundColor3 = DARK, ZIndex = z(parent, 3) }, 0.5)
	end
	part(parent, { Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.08, 0.1), BackgroundColor3 = DARK, ZIndex = z(parent, 3) })
end

-- A gate (boss gates): a stone arch with bars.
function Glyphs.gate(parent: GuiObject, colour: Color3?)
	local col = colour or Color3.fromRGB(214, 140, 52)
	part(parent, { Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.9, 0.86), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.3)
	part(parent, { Position = UDim2.fromScale(0.5, 0.54), Size = UDim2.fromScale(0.72, 0.7), BackgroundColor3 = col, ZIndex = z(parent, 2) }, 0.3)
	for _, x in { 0.32, 0.5, 0.68 } do
		part(parent, { Position = UDim2.fromScale(x, 0.58), Size = UDim2.fromScale(0.08, 0.62), BackgroundColor3 = DARK, ZIndex = z(parent, 3) })
	end
	part(parent, { Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(0.62, 0.07), BackgroundColor3 = DARK, ZIndex = z(parent, 3) })
end

-- A ring with a dot (the Maw, places of note).
function Glyphs.ring(parent: GuiObject, colour: Color3)
	part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.74, 0.74), BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.44), BackgroundColor3 = DARK, ZIndex = z(parent, 3) }, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.22, 0.22), BackgroundColor3 = colour, ZIndex = z(parent, 4) }, 0.5)
end

-- A chevron pointing up (cave exits; the player's own marker, rotated to face).
function Glyphs.chevron(parent: GuiObject, colour: Color3, edge: Color3?)
	local e = edge or DARK
	for pass = 1, 2 do
		local grow = if pass == 1 then 0.1 else 0
		local col = if pass == 1 then e else colour
		local zi = z(parent, pass)
		part(parent, { Position = UDim2.fromScale(0.34, 0.5), Size = UDim2.fromScale(0.26 + grow, 0.78 + grow), Rotation = 28, BackgroundColor3 = col, ZIndex = zi }, 0.4)
		part(parent, { Position = UDim2.fromScale(0.66, 0.5), Size = UDim2.fromScale(0.26 + grow, 0.78 + grow), Rotation = -28, BackgroundColor3 = col, ZIndex = zi }, 0.4)
	end
end

-- A tied trader's sack in the trader's rarity colour.
function Glyphs.sack(parent: GuiObject, colour: Color3)
	part(parent, { Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.86, 0.72), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.7, 0.58), BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.5, 0.28), Rotation = 0, BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.3)
	part(parent, { Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.36, 0.16), BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.3)
	part(parent, { Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromScale(0.42, 0.08), BackgroundColor3 = DARK, ZIndex = z(parent, 3) })
end

-- A little heart (healing).
function Glyphs.heart(parent: GuiObject, colour: Color3)
	for _, x in { 0.33, 0.67 } do
		part(parent, { Position = UDim2.fromScale(x, 0.36), Size = UDim2.fromScale(0.44, 0.44), BackgroundColor3 = colour, ZIndex = z(parent, 1) }, 0.5)
	end
	part(parent, { Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(0.5, 0.5), Rotation = 45, BackgroundColor3 = colour, ZIndex = z(parent, 1) }, 0.1)
end

-- A scallop shell (the Shells money): a fan of rounded ribs from a hinge, with the
-- two little ears at the hinge. Drawn flat so it reads at any size, unlike a turning
-- 3D model, which clipped and smeared in the small HUD circle.
function Glyphs.shell(parent: GuiObject, colour: Color3?, rib: Color3?)
	local a = colour or Color3.fromRGB(252, 204, 160)
	local b = rib or Color3.fromRGB(238, 146, 108)
	local hingeY, len = 0.84, 0.66
	for pass = 1, 2 do
		for k = -3, 3 do
			local ang = math.rad(k * 21)
			local l = len * (1 - math.abs(k) * 0.05) + (if pass == 1 then 0.06 else 0)
			local w = (if pass == 1 then 0.25 else 0.19)
			part(parent, {
				Position = UDim2.fromScale(0.5 + math.sin(ang) * l / 2, hingeY - math.cos(ang) * l / 2),
				Size = UDim2.fromScale(w, l),
				Rotation = k * 21,
				BackgroundColor3 = if pass == 1 then DARK else (if k % 2 == 0 then a else b),
				ZIndex = z(parent, pass),
			}, 0.5)
		end
	end
	-- ears at the hinge
	part(parent, { Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromScale(0.44, 0.16), BackgroundColor3 = DARK, ZIndex = z(parent, 3) }, 0.3)
	part(parent, { Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromScale(0.36, 0.09), BackgroundColor3 = a, ZIndex = z(parent, 4) }, 0.3)
	-- a little shine on the top rib
	part(parent, { Position = UDim2.fromScale(0.45, 0.3), Size = UDim2.fromScale(0.07, 0.14), Rotation = -10, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.35, ZIndex = z(parent, 4) }, 0.5)
end

-- A small crown (tribe chiefs).
function Glyphs.crown(parent: GuiObject, colour: Color3?)
	local col = colour or Color3.fromRGB(250, 214, 90)
	for pass = 1, 2 do
		local grow = if pass == 1 then 0.1 else 0
		local c = if pass == 1 then DARK else col
		local zi = z(parent, pass)
		part(parent, { Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromScale(0.8 + grow, 0.3 + grow), BackgroundColor3 = c, ZIndex = zi }, 0.15)
		for _, x in { 0.2, 0.5, 0.8 } do
			part(parent, { Position = UDim2.fromScale(x, if x == 0.5 then 0.42 else 0.48), Size = UDim2.fromScale(0.26 + grow, 0.26 + grow), Rotation = 45, BackgroundColor3 = c, ZIndex = zi }, 0.12)
		end
	end
	part(parent, { Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromScale(0.14, 0.14), BackgroundColor3 = Color3.fromRGB(214, 64, 52), ZIndex = z(parent, 3) }, 0.5)
end

-- A tribe banner: a cloth in the tribe's colour hanging from a crossbar on a pole,
-- with a swallowtail and two darker bands. Returns the cloth so the caller can put
-- the tribe's letter on it.
function Glyphs.banner(parent: GuiObject, colour: Color3): Frame
	local h, s, v = colour:ToHSV()
	local dark = Color3.fromHSV(h, s, v * 0.62)
	local wood = Color3.fromRGB(96, 64, 36)
	-- pole and crossbar
	part(parent, { Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.86, 0.06), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.8, 0.035), BackgroundColor3 = wood, ZIndex = z(parent, 2) }, 0.5)
	for _, x in { 0.08, 0.92 } do
		part(parent, { Position = UDim2.fromScale(x, 0.06), Size = UDim2.fromScale(0.07, 0.07), BackgroundColor3 = Color3.fromRGB(214, 172, 86), ZIndex = z(parent, 3) }, 0.5)
	end
	-- the cloth
	local cloth = part(parent, { Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.72, 0.62), BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.04)
	local st = Instance.new("UIStroke")
	st.Color = DARK
	st.Thickness = 2
	st.Parent = cloth
	for _, y in { 0.1, 0.9 } do
		part(cloth, { Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(1, 0.07), BackgroundColor3 = dark, ZIndex = z(parent, 3) })
	end
	-- swallowtail: two points hanging from the bottom
	for _, x in { 0.32, 0.68 } do
		local tail = Instance.new("Frame")
		tail.BackgroundTransparency = 1
		tail.AnchorPoint = Vector2.new(0.5, 0)
		tail.Position = UDim2.fromScale(x, 0.705)
		tail.Size = UDim2.fromScale(0.36, 0.2)
		tail.ZIndex = z(parent, 2)
		tail.Parent = parent
		triangle(tail, 1, 0, DARK, z(parent, 1))
		local inner = Instance.new("Frame")
		inner.BackgroundTransparency = 1
		inner.AnchorPoint = Vector2.new(0.5, 0)
		inner.Position = UDim2.fromScale(0.5, -0.05)
		inner.Size = UDim2.fromScale(0.8, 0.85)
		inner.ZIndex = z(parent, 2)
		inner.Parent = tail
		triangle(inner, 1, 0, colour, z(parent, 2))
	end
	return cloth
end

-- A small wooden button with a drawn arrow on it, for folding a panel away. `rotation`
-- points the arrow (0 down, 90 left, 180 up, 270 right); call the returned setter to
-- turn it later.
function Glyphs.foldButton(props: { [string]: any }, rotation: number, onClick: () -> ()): (TextButton, (number) -> ())
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = true
	b.BackgroundColor3 = Color3.fromRGB(78, 52, 30)
	b.BackgroundTransparency = 0.15
	b.BorderSizePixel = 0
	for k, v in props do
		(b :: any)[k] = v
	end
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = b
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(236, 224, 190)
	st.Thickness = 1
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = b
	local holder = Glyphs.holder({ Parent = b, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.6, 0.6), SizeConstraint = Enum.SizeConstraint.RelativeYY, Rotation = rotation, ZIndex = b.ZIndex })
	Glyphs.point(holder, Color3.fromRGB(255, 236, 170))
	b.Activated:Connect(onClick)
	return b, function(r: number)
		holder.Rotation = r
	end
end

-- Map note icons: a star, a hut, crossed swords, a gem, a flag.
function Glyphs.star(parent: GuiObject, colour: Color3)
	for _, rot in { 0, 45 } do
		part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.74, 0.74), Rotation = rot, BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.12)
	end
	for _, rot in { 0, 45 } do
		part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.56, 0.56), Rotation = rot, BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.12)
	end
	part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.2, 0.2), BackgroundColor3 = DARK, ZIndex = z(parent, 3) }, 0.5)
end

function Glyphs.house(parent: GuiObject, colour: Color3)
	part(parent, { Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromScale(0.74, 0.56), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.1)
	part(parent, { Position = UDim2.fromScale(0.5, 0.69), Size = UDim2.fromScale(0.58, 0.42), BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.08)
	local roof = triangle(parent, 1, 0.5, DARK, z(parent, 3))
	roof.Rotation = 180
	roof.Position = UDim2.fromScale(0.5, 0.48)
	roof.Size = UDim2.fromScale(0.98, 0.5)
	part(parent, { Position = UDim2.fromScale(0.5, 0.79), Size = UDim2.fromScale(0.18, 0.24), BackgroundColor3 = DARK, ZIndex = z(parent, 3) }, 0.2)
end

function Glyphs.swords(parent: GuiObject, colour: Color3)
	for _, rot in { 45, -45 } do
		part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.2, 0.96), Rotation = rot, BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.4)
	end
	for _, rot in { 45, -45 } do
		part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.1, 0.84), Rotation = rot, BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.4)
	end
	for _, at in { { 0.26, 0.74, 45 }, { 0.74, 0.74, -45 } } do
		part(parent, { Position = UDim2.fromScale(at[1], at[2]), Size = UDim2.fromScale(0.34, 0.12), Rotation = at[3], BackgroundColor3 = DARK, ZIndex = z(parent, 3) }, 0.4)
	end
end

function Glyphs.gem(parent: GuiObject, colour: Color3)
	part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7), Rotation = 45, BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.12)
	part(parent, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.52, 0.52), Rotation = 45, BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.1)
	part(parent, { Position = UDim2.fromScale(0.42, 0.4), Size = UDim2.fromScale(0.14, 0.14), Rotation = 45, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.3, ZIndex = z(parent, 3) }, 0.2)
end

function Glyphs.flag(parent: GuiObject, colour: Color3)
	part(parent, { Position = UDim2.fromScale(0.3, 0.5), Size = UDim2.fromScale(0.14, 0.92), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.4)
	part(parent, { Position = UDim2.fromScale(0.58, 0.34), Size = UDim2.fromScale(0.6, 0.48), BackgroundColor3 = DARK, ZIndex = z(parent, 1) }, 0.12)
	part(parent, { Position = UDim2.fromScale(0.58, 0.34), Size = UDim2.fromScale(0.46, 0.34), BackgroundColor3 = colour, ZIndex = z(parent, 2) }, 0.1)
end

-- A blank frame to draw a glyph into.
function Glyphs.holder(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	return f
end

return Glyphs
