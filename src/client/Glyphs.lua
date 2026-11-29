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

-- A bold arrow pointing down; rotate `parent` to point it any other way (90 = left,
-- 180 = up, 270 = right).
function Glyphs.arrow(parent: GuiObject, colour: Color3, edge: Color3?)
	local e = edge or DARK
	-- Outline first (a touch bigger), then the fill on top.
	for pass = 1, 2 do
		local grow = if pass == 1 then 0.08 else 0
		local col = if pass == 1 then e else colour
		local zi = z(parent, pass)
		part(parent, { Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.26 + grow, 0.56 + grow), BackgroundColor3 = col, ZIndex = zi }, 0.2)
		part(parent, { Position = UDim2.fromScale(0.33, 0.66), Size = UDim2.fromScale(0.5 + grow, 0.2 + grow), Rotation = 45, BackgroundColor3 = col, ZIndex = zi }, 0.5)
		part(parent, { Position = UDim2.fromScale(0.67, 0.66), Size = UDim2.fromScale(0.5 + grow, 0.2 + grow), Rotation = -45, BackgroundColor3 = col, ZIndex = zi }, 0.5)
	end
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
	local holder = Glyphs.holder({ Parent = b, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.7), Rotation = rotation, ZIndex = b.ZIndex })
	Glyphs.arrow(holder, Color3.fromRGB(255, 236, 170))
	b.Activated:Connect(onClick)
	return b, function(r: number)
		holder.Rotation = r
	end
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
