-- The combat HUD, the Island Tribes way:
--  * "You are in combat! If you log out you will lose your equipped items!" in red
--    over the hotbar while you're tagged (the InCombat attribute, set by the server).
--  * The kill feed, middle left: "Killer(lvl) [weapon] Victim(lvl)".
--  * A combat overlay while you're tagged: a red, heartbeat-pulsing vignette and a
--    harsher, desaturated picture, stronger the lower your health is. It eases off
--    over the last seconds of the tag.
--  * Whenever you take damage, in combat or not: a red punch at the screen edges
--    and a quick jolt of the camera.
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

-- The in-combat overlay (see the header). Its own ScreenGui, under the HUD.
local function startOverlay()
	local gui = new("ScreenGui", { Name = "CombatOverlay", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = -1, Parent = player:WaitForChild("PlayerGui") })
	-- Four edge strips, red at the screen edge fading to clear inwards. They overlap in
	-- the corners, which darkens them like a real vignette.
	local edges: { Frame } = {}
	local function edge(anchor: Vector2, pos: UDim2, size: UDim2, rotation: number)
		local f = new("Frame", { Parent = gui, AnchorPoint = anchor, Position = pos, Size = size, BackgroundColor3 = Color3.fromRGB(150, 6, 4), BorderSizePixel = 0, BackgroundTransparency = 1 }, {
			new("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.55), NumberSequenceKeypoint.new(1, 1) }) }),
		})
		table.insert(edges, f)
	end
	edge(Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.3, 1), 0) -- left
	edge(Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.3, 1), 180) -- right
	edge(Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.32), 90) -- top
	edge(Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.32), -90) -- bottom
	-- A full-screen red wash for the hit flash.
	local flash = new("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(200, 20, 10), BorderSizePixel = 0, BackgroundTransparency = 1 })
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "CombatGrade"
	cc.Parent = workspace.CurrentCamera

	local level, hitFlash, lastHealth = 0, 0, nil :: number?
	local punch = 0
	-- The jolt: a small kick of the camera that dies away in a fraction of a second.
	RunService:BindToRenderStep("HitPunch", Enum.RenderPriority.Camera.Value + 2, function(dt)
		if punch <= 0.01 then
			punch = 0
			return
		end
		local cam = workspace.CurrentCamera
		local a = punch * 0.035
		cam.CFrame = cam.CFrame * CFrame.Angles((math.random() - 0.5) * a, (math.random() - 0.5) * a, (math.random() - 0.5) * a * 0.6)
		punch = math.max(0, punch - dt * 4)
	end)
	local function watch(character: Model)
		local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if not hum then
			return
		end
		lastHealth = hum.Health
		hum.HealthChanged:Connect(function(h)
			-- Any hit (a player, a beast, a fall, starving): a red punch at the screen
			-- edges and a quick jolt of the camera, harder for bigger hits.
			if lastHealth and h < lastHealth - 0.5 and h > 0 then
				local share = (lastHealth - h) / math.max(1, hum.MaxHealth)
				hitFlash = math.min(1, hitFlash + 0.45 + share * 2)
				punch = math.min(1, punch + 0.35 + share * 3)
			end
			lastHealth = h
		end)
	end
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(watch)

	RunService.RenderStepped:Connect(function(dt)
		local target = 0
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local low = if hum and hum.MaxHealth > 0 then 1 - math.clamp(hum.Health / hum.MaxHealth, 0, 1) else 0
		if player:GetAttribute("InCombat") and hum and hum.Health > 0 then
			target = 0.6 + 0.4 * low
			-- Ease off over the last 3 seconds of the tag.
			local untilT = player:GetAttribute("CombatUntil")
			if type(untilT) == "number" then
				target *= math.clamp((untilT - workspace:GetServerTimeNow()) / 3, 0, 1)
			end
		end
		level += (target - level) * math.min(1, dt * (if target > level then 6 else 2))
		hitFlash = math.max(0, hitFlash - dt * 2.5)
		if level < 0.01 and hitFlash < 0.01 then
			gui.Enabled = false
			cc.Enabled = false
			return
		end
		gui.Enabled = true
		cc.Enabled = true
		-- Heartbeat: a double thump that speeds up as your health drops.
		local rate = 1.2 + 1.3 * low
		local phase = (os.clock() * rate) % 1
		local beat = math.max(math.exp(-((phase - 0.05) / 0.06) ^ 2), 0.6 * math.exp(-((phase - 0.3) / 0.07) ^ 2))
		local strength = level * (0.55 + 0.45 * beat) + hitFlash * 0.75
		for _, f in edges do
			f.BackgroundTransparency = 1 - math.clamp(strength, 0, 0.95)
		end
		flash.BackgroundTransparency = 1 - hitFlash * 0.22
		cc.Saturation = -0.35 * level
		cc.Contrast = 0.15 * level
		cc.Brightness = -0.03 * level
		cc.TintColor = Color3.new(1, 1 - 0.1 * level - 0.08 * hitFlash, 1 - 0.13 * level - 0.1 * hitFlash)
	end)
end

function Combat.init(root: ScreenGui)
	task.spawn(startOverlay)
	-- Warning over the hotbar while you're in combat.
	local warning = UIKit.label({ Parent = root, Name = "CombatWarning", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(780, 24), Text = "In combat! Die or log out and you lose every weapon and tool you brought out, plus your armour!", TextScaled = false, TextSize = 20, TextColor3 = RED, TextStrokeColor3 = Color3.fromRGB(40, 6, 4), Visible = false })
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

	-- While other players can't hurt you (server SpawnProtection.lua): a calm green
	-- line in the same spot, with the time left. Hidden if a combat warning shows.
	local protLine = UIKit.label({ Parent = root, Name = "ProtectionLine", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(780, 22), Text = "", TextScaled = false, TextSize = 18, TextColor3 = Color3.fromRGB(170, 236, 150), Visible = false })
	local P = Config.NewPlayerProtection
	task.spawn(function()
		while true do
			local now = workspace:GetServerTimeNow()
			local newbieUntil, shieldUntil = player:GetAttribute("ProtectedUntil"), player:GetAttribute("ShieldUntil")
			local text = nil
			if type(newbieUntil) == "number" and newbieUntil > now then
				text = string.format("New-player protection: %d min left or until level %d. Attacking anyone ends it.", math.ceil((newbieUntil - now) / 60), P.untilLevel)
			elseif type(shieldUntil) == "number" and shieldUntil > now then
				text = string.format("Respawn shield: %ds. Attacking ends it.", math.ceil(shieldUntil - now))
			end
			protLine.Visible = text ~= nil and player:GetAttribute("Protected") == true and not warning.Visible
			if text and protLine.Text ~= text then
				protLine.Text = text
			end
			task.wait(0.5)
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
