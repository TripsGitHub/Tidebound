-- Interaction prompts in the game's own style, replacing Roblox's default
-- ProximityPrompt look everywhere (chests, traders, quest boards, gates, ...).
-- Every prompt is switched to Style Custom on this client, and when one is in
-- range we draw a tan panel over the object: a cream key cap with the key, the
-- action in bold white, the object's name above it, and a fill that sweeps
-- across the panel while a hold prompt is held.
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local UIKit = require(script.Parent.UIKit)
local Glyphs = require(script.Parent.Glyphs)

local C = UIKit.Colors
local new = UIKit.new

local Prompts = {}

-- The prompts showing right now (for the phone Interact button, Mobile.lua).
Prompts.shown = {} :: { [ProximityPrompt]: boolean }

-- The showing prompt nearest the player, if any.
function Prompts.nearest(): ProximityPrompt?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local best, bestD = nil, math.huge
	for prompt in Prompts.shown do
		local parent = prompt.Parent
		local pos = if parent and parent:IsA("BasePart") then parent.Position elseif parent and parent:IsA("Attachment") then parent.WorldPosition elseif parent and parent:IsA("Model") then parent:GetPivot().Position else nil
		if pos and prompt.Enabled then
			local d = (pos - root.Position).Magnitude
			if d < bestD then
				best, bestD = prompt, d
			end
		end
	end
	return best
end

local function keyText(prompt: ProximityPrompt): string
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "X"
	end
	local key = prompt.KeyboardKeyCode
	local s = UserInputService:GetStringForKeyCode(key)
	if s == nil or s == "" then
		s = key.Name
	end
	return string.upper(s)
end

-- Prompts on the same thing (a cart's Ride, Open and Lock) share one board and stack
-- in a neat column, nearest key first, instead of drifting over each other.
local ORDER = { E = 1, F = 2, G = 3, R = 4, L = 9 }
type Group = { board: BillboardGui, list: Frame, count: number }
local groups: { [Instance]: Group } = {}

-- The whole build a prompt belongs to: the outermost model under its folder, so a
-- cart's seat (its own little model) still stacks with the cart's Open and Lock.
local function groupKey(prompt: ProximityPrompt): Instance?
	local p = prompt.Parent
	local best: Instance? = nil
	local at = p
	while at and at ~= workspace and at ~= game do
		if at:IsA("Model") then
			best = at
		end
		at = at.Parent
	end
	return best or p
end

local ROW_H = 58

-- The interaction menu (Interact.lua) shows this model's actions itself: hide its
-- floating board meanwhile so the same buttons don't show twice.
local suppressed: Instance? = nil
function Prompts.suppress(model: Instance?)
	if suppressed == model then
		return
	end
	suppressed = model
	for key, g in groups do
		if g.board.Parent then
			g.board.Enabled = not (model ~= nil and (key == model or key:IsDescendantOf(model)))
		end
	end
end

-- The prompts on a model (shown or not), E first, for the interaction menu.
function Prompts.on(model: Instance): { ProximityPrompt }
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Enabled and d.Style == Enum.ProximityPromptStyle.Custom then
			table.insert(list, d)
		end
	end
	table.sort(list, function(a, b)
		local ka, kb = ORDER[a.KeyboardKeyCode.Name] or 5, ORDER[b.KeyboardKeyCode.Name] or 5
		if ka ~= kb then
			return ka < kb
		end
		return a.ActionText < b.ActionText
	end)
	return list
end

-- Fires a prompt as if its key were pressed (it must be in range and showing).
function Prompts.fire(prompt: ProximityPrompt): boolean
	if not prompt.Enabled or not Prompts.shown[prompt] then
		return false
	end
	prompt:InputHoldBegin()
	if prompt.HoldDuration <= 0 then
		task.defer(function()
			prompt:InputHoldEnd()
		end)
	else
		task.delay(prompt.HoldDuration + 0.05, function()
			prompt:InputHoldEnd()
		end)
	end
	return true
end

local function where(inst: Instance?): Vector3?
	if inst and inst:IsA("BasePart") then
		return inst.Position
	elseif inst and inst:IsA("Attachment") then
		return inst.WorldPosition
	elseif inst and inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return nil
end

local function groupFor(prompt: ProximityPrompt, gui: Instance): Group
	local key = groupKey(prompt) :: Instance
	local g = groups[key]
	-- A big model with prompts far apart: those get boards of their own.
	if g and g.board.Parent then
		local a, b = where(g.board.Adornee), where(prompt.Parent)
		if a and b and (a - b).Magnitude > 10 then
			key = prompt.Parent :: Instance
			g = groups[key]
		end
	end
	if g and g.board.Parent then
		return g
	end
	local board = new("BillboardGui", {
		Name = "TideboundPrompt",
		AlwaysOnTop = true,
		Size = UDim2.fromOffset(320, ROW_H),
		SizeOffset = Vector2.new(0, 0.5), -- the column grows upwards from the object
		StudsOffset = Vector3.new(0, 1.5, 0),
		LightInfluence = 0,
		ResetOnSpawn = false,
		Active = true, -- a billboard only passes clicks and taps to its buttons when Active
		ClipsDescendants = false,
		Adornee = prompt.Parent,
		Parent = gui,
	})
	local list = new("Frame", { Parent = board, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
	})
	g = { board = board, list = list, count = 0 }
	groups[key] = g
	if suppressed and (key == suppressed or key:IsDescendantOf(suppressed)) then
		board.Enabled = false
	end
	return g
end

local function build(prompt: ProximityPrompt, gui: Instance)
	local group = groupFor(prompt, gui)
	group.count += 1
	group.board.Size = UDim2.fromOffset(320, group.count * (ROW_H + 2))
	local key = keyText(prompt)
	local row = new("Frame", { Parent = group.list, LayoutOrder = -(ORDER[key] or 5), Size = UDim2.new(1, 0, 0, ROW_H), BackgroundTransparency = 1 })
	local panel = new("TextButton", {
		Parent = row,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -3),
		Size = UDim2.fromOffset(60, 52),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.panel,
		BackgroundTransparency = UIKit.PANEL_ALPHA,
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, { UIKit.corner(8), UIKit.stroke(C.rim, 2) })
	new("UIPadding", { Parent = panel, PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 14) })
	new("UIListLayout", { Parent = panel, FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder })

	-- Hold progress: a green strip under the panel that fills while held.
	local holdBack = new("Frame", { Parent = row, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(120, 5), BackgroundColor3 = C.barBack, BorderSizePixel = 0, Visible = prompt.HoldDuration > 0, ZIndex = 3 }, { UIKit.corner(3) })
	local holdFill = new("Frame", { Parent = holdBack, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.good, BorderSizePixel = 0, ZIndex = 3 }, { UIKit.corner(3) })

	local cap = new("Frame", { Parent = panel, LayoutOrder = 1, Size = UDim2.fromOffset(36, 36), BackgroundColor3 = C.rim, BorderSizePixel = 0, ZIndex = 2 }, {
		UIKit.corner(6),
		UIKit.stroke(C.edge, 2),
	})
	local keyLabel = new("TextLabel", {
		Parent = cap,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = UIKit.FontFace,
		TextSize = 20,
		TextColor3 = C.edge,
		Text = key,
		ZIndex = 3,
	})
	local words = new("Frame", { Parent = panel, LayoutOrder = 2, Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 2 }, {
		new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- The small line on top: a drawn padlock (shut or open) for lockable builds, then
	-- the object's name.
	local objectRow = new("Frame", { Parent = words, LayoutOrder = 1, Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 2 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local lockIcon: Frame? = nil
	local objectLabel = UIKit.hudText({ Parent = objectRow, LayoutOrder = 2, Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, Text = prompt.ObjectText, TextScaled = false, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2 })
	objectLabel.TextColor3 = C.rim
	local actionLabel = UIKit.hudText({ Parent = words, LayoutOrder = 2, Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, Text = prompt.ActionText, TextScaled = false, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2 })

	local lastLock = nil
	local function refresh()
		objectLabel.Text = prompt.ObjectText
		objectRow.Visible = prompt.ObjectText ~= ""
		actionLabel.Text = if prompt.HoldDuration > 0 then "Hold  " .. prompt.ActionText else prompt.ActionText
		keyLabel.Text = keyText(prompt)
		holdBack.Visible = prompt.HoldDuration > 0
		holdBack.Size = UDim2.fromOffset(math.max(60, panel.AbsoluteSize.X - 16), 5)
		local lock = prompt:GetAttribute("LockState")
		if lock ~= lastLock then
			lastLock = lock
			if lockIcon then
				lockIcon:Destroy()
				lockIcon = nil
			end
			if lock then
				local icon = Glyphs.holder({ Parent = objectRow, LayoutOrder = 1, Size = UDim2.fromOffset(14, 15), ZIndex = 3 })
				Glyphs.lock(icon, lock == "locked")
				lockIcon = icon
			end
		end
	end
	refresh()
	local conns = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(refresh),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(refresh),
		prompt:GetAttributeChangedSignal("LockState"):Connect(refresh),
		panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh),
	}

	-- Clicking or tapping the panel works just like pressing its key: a tap fires it,
	-- and holding the mouse or finger on a hold prompt fills it.
	local holding = false
	local function press()
		if holding or not prompt.Enabled then
			return
		end
		holding = true
		prompt:InputHoldBegin()
		if prompt.HoldDuration <= 0 then
			task.defer(function()
				if holding then
					holding = false
					prompt:InputHoldEnd()
				end
			end)
		end
	end
	local function release()
		if holding then
			holding = false
			prompt:InputHoldEnd()
		end
	end
	conns[#conns + 1] = panel.MouseButton1Down:Connect(press)
	conns[#conns + 1] = panel.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			press()
		end
	end)
	conns[#conns + 1] = UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			release()
		end
	end)

	local tween: Tween? = nil
	conns[#conns + 1] = prompt.PromptButtonHoldBegan:Connect(function()
		if tween then
			tween:Cancel()
		end
		holdFill.Size = UDim2.fromScale(0, 1)
		tween = TweenService:Create(holdFill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		tween:Play()
	end)
	conns[#conns + 1] = prompt.PromptButtonHoldEnded:Connect(function()
		if tween then
			tween:Cancel()
			tween = nil
		end
		holdFill.Size = UDim2.fromScale(0, 1)
	end)
	conns[#conns + 1] = prompt.Triggered:Connect(function()
		-- A quick pop so the press reads.
		cap.Size = UDim2.fromOffset(30, 30)
		TweenService:Create(cap, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(36, 36) }):Play()
	end)

	-- Grow in.
	panel.Size = UDim2.fromOffset(40, 40)
	TweenService:Create(panel, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(60, 52) }):Play()

	return function()
		release()
		for _, c in conns do
			c:Disconnect()
		end
		row:Destroy()
		group.count -= 1
		if group.count <= 0 then
			group.board:Destroy()
			for k, v in groups do
				if v == group then
					groups[k] = nil
				end
			end
		else
			group.board.Size = UDim2.fromOffset(320, group.count * (ROW_H + 2))
		end
	end
end

local function customise(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		inst.Style = Enum.ProximityPromptStyle.Custom
		-- A tuft of grass, a fence post or the lip of a slope between you and the
		-- thing used to hide its prompt entirely: being close enough is enough.
		inst.RequiresLineOfSight = false
		-- Packing up a cart is for its owner only: nobody else sees that prompt.
		if inst.Name == "PackPrompt" then
			local model = inst:FindFirstAncestorWhichIsA("Model")
			if model and model:GetAttribute("OwnerId") ~= Players.LocalPlayer.UserId then
				inst.Enabled = false
			end
		end
	end
end

function Prompts.start()
	-- A plain folder, not a ScreenGui: a billboard nested inside a ScreenGui draws but
	-- never gets clicks, which is why tapping the panel used to do nothing.
	local gui = Instance.new("Folder")
	gui.Name = "Prompts"
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Respawning can clear the PlayerGui: put the folder back whenever it's gone, so
	-- prompts never just stop appearing after a death.
	local function ensure(): Instance
		if not gui.Parent then
			gui = Instance.new("Folder")
			gui.Name = "Prompts"
			gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
			for k in groups do
				groups[k] = nil
			end
		end
		return gui
	end
	for _, d in workspace:GetDescendants() do
		customise(d)
	end
	workspace.DescendantAdded:Connect(customise)
	ProximityPromptService.MaxPromptsVisible = 24

	local open: { [ProximityPrompt]: () -> () } = {}
	-- If the folder goes (a respawn), redraw every prompt that's still showing.
	local function watchFolder(folder: Instance)
		folder.AncestryChanged:Connect(function()
			if folder.Parent then
				return
			end
			task.defer(function()
				local f = ensure()
				watchFolder(f)
				for prompt, close in open do
					close()
					open[prompt] = build(prompt, f)
				end
			end)
		end)
	end
	watchFolder(gui)
	ProximityPromptService.PromptShown:Connect(function(prompt, _inputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		if open[prompt] then
			open[prompt]()
		end
		open[prompt] = build(prompt, ensure())
		Prompts.shown[prompt] = true
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		Prompts.shown[prompt] = nil
		local close = open[prompt]
		if close then
			open[prompt] = nil
			close()
		end
	end)
end

return Prompts
