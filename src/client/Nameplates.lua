-- Overhead nameplates: a lashed wooden plank, like a sign hammered together on the
-- beach. The player's level sits on a carved bone token at the left end, the name is
-- burnt into the plank in big cream letters, and a smaller line above it holds a title
-- or tribe name. Replaces Roblox's default name display.
--
-- Built for cosmetics later: a plate style is chosen by the player's "Nameplate"
-- attribute (one of STYLES), and the line above by "Title" / "Tribe".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIKit = require(script.Parent.UIKit)

local new = UIKit.new
local rgb = Color3.fromRGB

local Nameplates = {}

-- Plates keep a fixed pixel size on screen by default, so when you zoom out they
-- dwarf the character. Shrink them with camera distance instead: full size up
-- close, down to about 40% far away.
local W, H = 230, 100
local XpBoost = require(script.Parent.XpBoost)
local plates: { [BillboardGui]: { head: BasePart, scale: UIScale } } = {}
local function plateScale(dist: number): number
	-- Shrinks with distance like the world does, so a far plate never dwarfs its owner.
	return math.clamp(24 / math.max(dist, 1), 0.12, 1)
end

-- plank, darker edge, rope lashings, token, token rim, name colour
local STYLES = {
	plank = { plank = rgb(150, 104, 64), edge = rgb(84, 56, 34), rope = rgb(214, 190, 136), token = rgb(236, 226, 200), tokenRim = rgb(120, 96, 70), name = rgb(255, 242, 214) },
	driftwood = { plank = rgb(170, 160, 146), edge = rgb(96, 90, 82), rope = rgb(120, 180, 170), token = rgb(250, 226, 200), tokenRim = rgb(110, 150, 150), name = rgb(255, 255, 250) },
	ember = { plank = rgb(46, 40, 44), edge = rgb(20, 18, 20), rope = rgb(255, 120, 50), token = rgb(255, 170, 80), tokenRim = rgb(120, 40, 20), name = rgb(255, 210, 160) },
	frost = { plank = rgb(120, 160, 190), edge = rgb(60, 90, 120), rope = rgb(230, 244, 255), token = rgb(236, 248, 255), tokenRim = rgb(90, 140, 180), name = rgb(255, 255, 255) },
}

local function text(props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = UIKit.FontFace,
		TextScaled = false,
		TextStrokeTransparency = 1,
	})
	for k, v in props do
		if k ~= "Parent" then
			(l :: any)[k] = v
		end
	end
	new("UIStroke", { Parent = l, Color = rgb(30, 20, 12), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
	l.Parent = props.Parent
	return l
end

-- owner: the Player (or, for an NPC, its own model) whose attributes drive the plate.
local function attach(plr: any, character: Model, displayName: string?, npc: boolean?)
	local head = character:WaitForChild("Head", 10) :: BasePart?
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not head or not humanoid then
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local old = head:FindFirstChild("TideboundNameplate")
	if old then
		old:Destroy()
	end

	local gui = new("BillboardGui", {
		Name = "TideboundNameplate",
		Adornee = head,
		Size = UDim2.fromOffset(W, H),
		StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0),
		AlwaysOnTop = false,
		MaxDistance = 75,
		LightInfluence = 0,
		Parent = head,
	})
	plates[gui] = { head = head, scale = new("UIScale", { Parent = gui, Scale = 1 }) }
	gui.Destroying:Connect(function()
		plates[gui] = nil
	end)

	-- The line above the plank: title or tribe (empty until there is one).
	local over = text({ Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0, 16), Text = "", TextSize = 13, TextColor3 = rgb(250, 214, 90) })

	-- The plank: sized to the name, tilted a hair so it looks nailed up by hand.
	local plank = new("Frame", {
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		Rotation = -1.5,
		BorderSizePixel = 0,
	}, {
		new("UICorner", { CornerRadius = UDim.new(0, 6) }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 30), PaddingRight = UDim.new(0, 13) }),
	})
	local rim = new("UIStroke", { Parent = plank, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	-- Wood grain: two faint lines along the plank.
	local grain = {}
	for i, y in { 0.32, 0.7 } do
		grain[i] = new("Frame", { Parent = plank, Position = UDim2.new(0, -27, y, 0), Size = UDim2.new(1, 38, 0, 2), BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 1 })
	end
	local name = text({ Parent = plank, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Text = displayName or plr.DisplayName, TextSize = 18, ZIndex = 3 })
	-- Short names still get a full-length plank (and so a full-length health bar).
	new("UISizeConstraint", { Parent = name, MinSize = Vector2.new(110, 0) })

	-- Rope lashings at both ends.
	local ropes = {}
	for i, side in { 0, 1 } do
		ropes[i] = new("Frame", { Parent = plank, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(side, if side == 0 then -20 else 8, 0.5, 0), Size = UDim2.fromOffset(4, 36), BorderSizePixel = 0, ZIndex = 2 }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	end

	-- The level token: a carved bone disc hanging over the left end.
	local token = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(36, 36), BorderSizePixel = 0, ZIndex = 4 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	local tokenRim = new("UIStroke", { Parent = token, Thickness = 2 })
	local level = text({ Parent = token, Size = UDim2.fromScale(1, 1), Text = "1", TextSize = 19, ZIndex = 5 })
	-- Digits read far better in a heavy sans than in the serif, so the level uses one,
	-- white on the dark token with a thick outline.
	level.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	level.TextColor3 = rgb(255, 255, 255)
	local levelStroke = level:FindFirstChildOfClass("UIStroke")
	if levelStroke then
		levelStroke.Thickness = 2.5
		levelStroke.Color = rgb(20, 12, 6)
	end

	-- NPCs get the same plank, plus a speech-bubble badge on the right end, so you can
	-- tell at a glance it's someone to talk to.
	if npc then
		local badge = new("Frame", { Parent = plank, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 2, 0.5, 0), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = rgb(250, 214, 90), BorderSizePixel = 0, ZIndex = 4 }, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			new("UIStroke", { Color = rgb(84, 56, 34), Thickness = 2 }),
		})
		-- A drawn speech bubble: a round body and a small tail.
		new("Frame", { Parent = badge, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(15, 11), BackgroundColor3 = rgb(84, 56, 34), BorderSizePixel = 0, ZIndex = 5 }, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		new("Frame", { Parent = badge, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.36, 0.7), Size = UDim2.fromOffset(5, 5), Rotation = 45, BackgroundColor3 = rgb(84, 56, 34), BorderSizePixel = 0, ZIndex = 5 })
		for k = -1, 1 do
			new("Frame", { Parent = badge, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, k * 4, 0.45, 0), Size = UDim2.fromOffset(2.5, 2.5), BackgroundColor3 = rgb(250, 214, 90), BorderSizePixel = 0, ZIndex = 6 }, {
				new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			})
		end
		local pad = plank:FindFirstChildOfClass("UIPadding")
		if pad then
			pad.PaddingRight = UDim.new(0, 30)
		end
	end

	-- Health: a thin line along the top edge of the plank, always there, that
	-- shrinks as the player is hurt. Same neutral grey-brown as the stats bar.
	local hpBack = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -44), Size = UDim2.fromOffset(120, 5), Rotation = -1.5, BackgroundColor3 = UIKit.Colors.barBack, BorderSizePixel = 0, Visible = not npc, ZIndex = 6 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		new("UIStroke", { Color = rgb(28, 22, 16), Thickness = 1.5 }),
	})
	local hpFill = new("Frame", { Parent = hpBack, Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.Colors.health:Lerp(Color3.new(1, 1, 1), 0.15), BorderSizePixel = 0, ZIndex = 7 }, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	local function showHealth()
		local h = humanoid :: Humanoid
		local frac = math.clamp(h.Health / math.max(h.MaxHealth, 1), 0, 1)
		UIKit.slideBar(hpFill, frac)
	end
	showHealth()

	local function place()
		-- Keep the token on the plank's left end whatever the name's length.
		local fit = gui:FindFirstChildOfClass("UIScale")
		local w = plank.AbsoluteSize.X / (if fit and fit.Scale > 0 then fit.Scale else 1)
		token.Position = UDim2.new(0.5, -w / 2 + 5, 1, -11)
		hpBack.Size = UDim2.fromOffset(math.max(w - 30, 20), 5)
		hpBack.Position = UDim2.new(0.5, 14, 1, -44)
	end

	local function restyle()
		local s = STYLES[plr:GetAttribute("Nameplate") or "plank"] or STYLES.plank
		plank.BackgroundColor3 = s.plank
		rim.Color = s.edge
		for _, g in grain do
			g.BackgroundColor3 = s.edge
		end
		for _, r in ropes do
			r.BackgroundColor3 = s.rope
		end
		token.BackgroundColor3 = s.edge
		tokenRim.Color = s.token
		tokenRim.Thickness = 2.5
		name.TextColor3 = s.name
		local tribe, title = plr:GetAttribute("Tribe"), plr:GetAttribute("Title")
		local line = if tribe and title then "[" .. tribe .. "] " .. title elseif tribe then "[" .. tribe .. "]" else (title or "")
		local tc = plr:GetAttribute("TribeColor")
		over.TextColor3 = if tribe and typeof(tc) == "Color3" then tc:Lerp(Color3.new(1, 1, 1), 0.25) else rgb(250, 214, 90)
		-- Staff (server/StaffRoles.lua) get their role in front, in its own colour.
		local role = plr:GetAttribute("StaffRole")
		if role == "Owner" or role == "Moderator" then
			local escaped = line:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
			local colour = if role == "Owner" then "#FFC83C" else "#6EC8FF"
			over.RichText = true
			over.Text = '<font color="' .. colour .. '">' .. role .. "</font>" .. (if line ~= "" then "  " .. escaped else "")
		else
			over.RichText = false
			over.Text = line
		end
	end
	local function refresh()
		level.Text = tostring(plr:GetAttribute("Level") or 1)
	end
	refresh()
	restyle()
	-- Armour badges over the plate, seen by everyone: a blue shield for how much of a
	-- player's hit it blocks and a green slime for a mob's. Hidden with no armour on.
	local badgeRow = new("Frame", { Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(220, 34), BackgroundTransparency = 1, Visible = false }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local function pctLabel(parent: Instance)
		local pill = new("Frame", { Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(34, 14), BackgroundColor3 = rgb(236, 236, 236), BorderSizePixel = 0, ZIndex = 9 }, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			new("UIStroke", { Color = rgb(30, 30, 30), Thickness = 1.5 }),
		})
		local l = new("TextLabel", { Parent = pill, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "0%", TextScaled = true, TextColor3 = rgb(20, 20, 20), FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold), ZIndex = 10 })
		return l
	end
	-- Shield badges, smooth (no turned squares, which come out jagged on a
	-- billboard): a flat top with a gently rounded top edge and a deep U-shaped
	-- bottom, a thick dark outline and a lit left half. The player shield is drawn
	-- in the material of the armour you wear; the mob one stays green.
	local function shieldShape(parent: Instance, fill: Color3, edge: Color3)
		local light = fill:Lerp(Color3.new(1, 1, 1), 0.3)
		local parts = {}
		local function grad(f: Frame)
			new("UIGradient", { Parent = f, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, light), ColorSequenceKeypoint.new(0.5, light), ColorSequenceKeypoint.new(0.501, fill), ColorSequenceKeypoint.new(1, fill) }) })
		end
		for layer = 1, 2 do
			local pad = if layer == 1 then 4 else 0
			local col = if layer == 1 then edge else Color3.new(1, 1, 1)
			local z = 5 + layer
			-- Top: a wide band with small rounded corners.
			local top = new("Frame", { Parent = parent, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2 - pad / 2), Size = UDim2.fromOffset(28 + pad, 14 + pad), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = z }, {
				new("UICorner", { CornerRadius = UDim.new(0, 4) }),
			})
			-- Bottom: a tall rounded body that narrows into the U.
			local body = new("Frame", { Parent = parent, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6 - pad / 2), Size = UDim2.fromOffset(28 + pad, 26 + pad), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = z }, {
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			})
			if layer == 2 then
				grad(top)
				grad(body)
				table.insert(parts, top)
				table.insert(parts, body)
			end
		end
		return parts
	end
	-- In combat: flat red crossed swords over the head, seen by everyone.
	local combatBadge = new("Frame", { Parent = badgeRow, LayoutOrder = 0, Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, Visible = false })
	local swordsId = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")).Icons.hitSwords
	if swordsId ~= 0 then
		new("ImageLabel", { Parent = combatBadge, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "rbxassetid://" .. swordsId, ZIndex = 8 })
	else
		new("TextLabel", { Parent = combatBadge, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "X", TextScaled = true, TextColor3 = rgb(236, 50, 42), TextStrokeTransparency = 0, FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy), ZIndex = 8 })
	end
	local shield = new("Frame", { Parent = badgeRow, LayoutOrder = 1, Size = UDim2.fromOffset(34, 36), BackgroundTransparency = 1 })
	local shieldParts = shieldShape(shield, rgb(38, 112, 226), rgb(12, 30, 72))
	local vsPlayer = pctLabel(shield)
	local slime = new("Frame", { Parent = badgeRow, LayoutOrder = 2, Size = UDim2.fromOffset(34, 36), BackgroundTransparency = 1 })
	shieldShape(slime, rgb(58, 160, 52), rgb(14, 50, 14))
	local vsMob = pctLabel(slime)
	local TiersMod = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Tiers"))
	local function tintShield()
		local tier = TiersMod.get(plr:GetAttribute("ArmourTier") or "")
		local fill = if tier then tier.plate else rgb(38, 112, 226)
		local light = fill:Lerp(Color3.new(1, 1, 1), 0.3)
		for _, f in shieldParts do
			local g = f:FindFirstChildOfClass("UIGradient")
			if g then
				g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, light), ColorSequenceKeypoint.new(0.5, light), ColorSequenceKeypoint.new(0.501, fill), ColorSequenceKeypoint.new(1, fill) })
			end
		end
	end
	tintShield()
	plr:GetAttributeChangedSignal("ArmourTier"):Connect(tintShield)
	-- Stat add-ons: one round badge per active booster, next to the armour badges.
	-- Each reads a player attribute holding a percentage; nil or 0 hides it. New
	-- boosters only need a line here (and the server setting the attribute).
	local BOOSTS = {
		{ attr = "XP", glyph = "XP", fill = rgb(211,145,43), edge = rgb(97,53,20), sign = "" },
		{ attr = "BoostSpeed", glyph = ">>", fill = rgb(250, 196, 40), edge = rgb(110, 70, 10), sign = "+" },
		{ attr = "BoostDamage", glyph = "X", fill = rgb(230, 60, 50), edge = rgb(90, 16, 12), sign = "+" },
		{ attr = "BoostRegen", glyph = "+", fill = rgb(90, 200, 90), edge = rgb(20, 70, 20), sign = "+" },
		{ attr = "Heavy", glyph = "kg", fill = rgb(130, 130, 140), edge = rgb(40, 40, 46), sign = "-" },
	}
	local boostBadges = {}
	for i, b in BOOSTS do
		local holder = new("Frame", { Parent = badgeRow, LayoutOrder = 2 + i, Size = UDim2.fromOffset(32, 34), BackgroundTransparency = 1, Visible = false })
		-- A smooth rounded tile with a dark rim and a lit left half.
		new("Frame", { Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 13), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = b.edge, BorderSizePixel = 0, ZIndex = 6 }, { new("UICorner", { CornerRadius = UDim.new(0, 8) }) })
		local gem = new("Frame", { Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 13), Size = UDim2.fromOffset(23, 23), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 7 }, {
			new("UICorner", { CornerRadius = UDim.new(0, 6) }),
			new("UIGradient", { Rotation = 0, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, b.fill:Lerp(Color3.new(1, 1, 1), 0.3)), ColorSequenceKeypoint.new(0.5, b.fill:Lerp(Color3.new(1, 1, 1), 0.3)), ColorSequenceKeypoint.new(0.501, b.fill), ColorSequenceKeypoint.new(1, b.fill) }) }),
		})
		local disc = new("Frame", { Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 13), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, ZIndex = 8 })
		local _ = gem
		new("TextLabel", { Parent = disc, Size = UDim2.fromScale(1, 0.9), BackgroundTransparency = 1, Text = b.glyph, TextScaled = true, TextColor3 = rgb(255, 255, 255), TextStrokeTransparency = 0.3, FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy), ZIndex = 8 })
		local pill = pctLabel(holder)
		pill.Parent.Position = UDim2.fromScale(0.5, 0.82)
		boostBadges[i] = { holder = holder, label = pill, spec = b }
	end
	local function armour()
		local m, p = plr:GetAttribute("DefMob") or 0, plr:GetAttribute("DefPlayer") or 0
		local anyBoost = false
		for _, bb in boostBadges do
			local v = if bb.spec.attr == "XP" and not npc then XpBoost.multiplier(plr) else plr:GetAttribute(bb.spec.attr)
			local on = type(v) == "number" and v ~= 0
			bb.holder.Visible = on
			if on then
				anyBoost = true
				bb.label.Text = if bb.spec.attr == "XP" then tostring(v) .. "x" else bb.spec.sign .. tostring(math.abs(v)) .. "%"
			end
		end
		shield.Visible, slime.Visible = m > 0 or p > 0, m > 0 or p > 0
		local fighting = plr:GetAttribute("InCombat") == true
		combatBadge.Visible = fighting
		badgeRow.Visible = not npc and (m > 0 or p > 0 or anyBoost or fighting)
		local function fmt(n: number)
			return (if n == math.floor(n) then tostring(n) else string.format("%.1f", n)) .. "%"
		end
		vsPlayer.Text, vsMob.Text = fmt(p), fmt(m)
	end
	armour()
	over.Position = UDim2.new(0.5, 0, 0, 36)

	local conns = {
		XpBoost.changed:Connect(armour),
		plr:GetAttributeChangedSignal("Pass_double_xp"):Connect(armour),
		plr:GetAttributeChangedSignal("DefMob"):Connect(armour),
		plr:GetAttributeChangedSignal("DefPlayer"):Connect(armour),
		plr:GetAttributeChangedSignal("BoostSpeed"):Connect(armour),
		plr:GetAttributeChangedSignal("BoostDamage"):Connect(armour),
		plr:GetAttributeChangedSignal("BoostRegen"):Connect(armour),
		plr:GetAttributeChangedSignal("Heavy"):Connect(armour),
		plr:GetAttributeChangedSignal("InCombat"):Connect(armour),
		plr:GetAttributeChangedSignal("Level"):Connect(refresh),
		plr:GetAttributeChangedSignal("Nameplate"):Connect(restyle),
		plr:GetAttributeChangedSignal("Title"):Connect(restyle),
		plr:GetAttributeChangedSignal("StaffRole"):Connect(restyle),
		plr:GetAttributeChangedSignal("Tribe"):Connect(restyle),
		plr:GetAttributeChangedSignal("TribeColor"):Connect(restyle),
		plank:GetPropertyChangedSignal("AbsoluteSize"):Connect(place),
		humanoid.HealthChanged:Connect(showHealth),
	}
	place()
	gui.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
end

local function watch(plr: Player)
	if plr.Character then
		task.spawn(attach, plr, plr.Character)
	end
	plr.CharacterAdded:Connect(function(character)
		attach(plr, character)
	end)
end

local function watchNpc(model: Instance)
	if model:IsA("Model") then
		task.spawn(attach, model, model, model:GetAttribute("NpcName") or model.Name, true)
	end
end

function Nameplates.start()
	local CollectionService = game:GetService("CollectionService")
	for _, m in CollectionService:GetTagged("NPC") do
		watchNpc(m)
	end
	CollectionService:GetInstanceAddedSignal("NPC"):Connect(watchNpc)
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local eye = cam.CFrame.Position
		for gui, p in plates do
			if not gui.Parent then
				plates[gui] = nil
				continue
			end
			local s = plateScale((p.head.Position - eye).Magnitude)
			if math.abs(p.scale.Scale - s) > 0.01 then
				p.scale.Scale = s
				gui.Size = UDim2.fromOffset(W * s, H * s)
			end
		end
	end)
	for _, plr in Players:GetPlayers() do
		watch(plr)
	end
	Players.PlayerAdded:Connect(watch)
end

return Nameplates
