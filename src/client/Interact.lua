-- Pointing at things you can use.
--
-- * Hover menu: rest the mouse on anything with actions (a gate, chest, cart, plant
--   box, trader, quest board...) within reach and a small menu pops up over it with
--   each action as a button ([E] Open, [L] Lock...). It stays while the mouse is on
--   the thing or on the menu. Actions you're too far away for are greyed out.
-- * Click first: clicking (or tapping) a thing you can use does its main action
--   (opens your gate, opens the chest) instead of swinging at it. Somebody else's
--   locked gate or chest still takes the hit, so raiding works as before. Proximity
--   keys (E) still work for whatever is nearest.
-- * Your own builds: pointing at one shows owner buttons under the info bar at the
--   top: Remove (take a piece back into your bag). Your base's Retrieve and Reset are
--   on the base's information page in the bag (InventoryScreen.lua, Interact.baseAction).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Structures = require(Shared.Structures)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local Hover = require(script.Parent.Hover)
local Prompts = require(script.Parent.Prompts)
local BuildMode = require(script.Parent.BuildMode)

local C = UIKit.Colors
local new, label, button = UIKit.new, UIKit.label, UIKit.button
local player = Players.LocalPlayer
local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local Interact = {}

local IGNORE = { Drops = true, Nodes = true, Animals = true, LootSacks = true }

-- The thing a part belongs to that has actions: the outermost model above it (so a
-- cart's seat counts as the cart), skipping characters, drops and the like.
local promptCache: { [Model]: { at: number, list: { ProximityPrompt } } } = setmetatable({}, { __mode = "k" }) :: any
local function promptsOf(model: Model): { ProximityPrompt }
	local c = promptCache[model]
	if c and os.clock() - c.at < 0.5 then
		return c.list
	end
	local list = Prompts.on(model)
	promptCache[model] = { at = os.clock(), list = list }
	return list
end

-- A build is the whole model in workspace.Structures; anything else (a trader, a
-- quest board) is the nearest model above the part that has actions.
local function thingAt(inst: Instance?): Model?
	local structures = workspace:FindFirstChild("Structures")
	local inner: Model? = nil
	while inst and inst ~= workspace and inst ~= game do
		if inst.Parent == workspace and IGNORE[inst.Name] then
			return nil
		end
		if inst:IsA("Model") then
			if Players:GetPlayerFromCharacter(inst) then
				return nil
			end
			if structures and inst.Parent == structures then
				return inst
			end
			if not inner and #promptsOf(inst) > 0 then
				inner = inst
			end
		end
		inst = inst.Parent
	end
	return inner
end

local function distanceTo(model: Model): number
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return math.huge
	end
	local cf, size = model:GetBoundingBox()
	local rel = cf:PointToObjectSpace(root.Position)
	local half = size / 2
	local closest = Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z))
	return (rel - closest).Magnitude
end

-- May I use this build (it's mine, or my tribe's and not locked)? Things that aren't
-- builds (traders, boards) are for everyone.
function Interact.canUse(model: Model): boolean
	local owner = model:GetAttribute("OwnerId")
	if owner == nil or owner == player.UserId then
		return true
	end
	if model:GetAttribute("Locked") then
		return false
	end
	local tribe = player:GetAttribute("Tribe")
	if tribe == nil then
		return false
	end
	local ownerPlayer = Players:GetPlayerByUserId(owner)
	return tribe == (if ownerPlayer then ownerPlayer:GetAttribute("Tribe") else model:GetAttribute("OwnerTribe"))
end

-- Mine or my tribe's (my hits never land on it).
function Interact.isFriendly(model: Model): boolean
	local owner = model:GetAttribute("OwnerId")
	if owner == nil then
		return false
	end
	if owner == player.UserId then
		return true
	end
	local tribe = player:GetAttribute("Tribe")
	local ownerPlayer = Players:GetPlayerByUserId(owner)
	return tribe ~= nil and tribe == (if ownerPlayer then ownerPlayer:GetAttribute("Tribe") else model:GetAttribute("OwnerTribe"))
end

-- What the pointer is on, if it has actions and is within reach.
local function hovered(): (Model?, { ProximityPrompt })
	local model = thingAt(Hover.hitInstance())
	if not model then
		return nil, {}
	end
	local list = promptsOf(model)
	if #list == 0 or distanceTo(model) > Config.InteractRange then
		return nil, {}
	end
	return model, list
end

-- Clicked or tapped the world: if it's something I can use, do its main action and
-- report true (no swing). Called by Main before swinging.
function Interact.click(): boolean
	if BuildMode.current() then
		return false
	end
	local model, list = hovered()
	if not model or not Interact.canUse(model) then
		return false
	end
	for _, prompt in list do
		if Prompts.shown[prompt] and prompt.Name ~= "LockPrompt" and prompt.Name ~= "PackPrompt" then
			return Prompts.fire(prompt)
		end
	end
	return false
end

-- Hover menu -----------------------------------------------------------------------

local gui: Instance
local menu: Frame
local menuTitle: TextLabel
local menuList: Frame
local menuModel: Model? = nil
local menuSig = ""
local overMenu = false
local lastOn = 0
local restModel: Model? = nil
local restSince = 0

local function keyText(prompt: ProximityPrompt): string
	local s = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	if s == nil or s == "" then
		s = prompt.KeyboardKeyCode.Name
	end
	return string.upper(s)
end

local function rebuildMenu(model: Model, list: { ProximityPrompt })
	for _, c in menuList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	menuTitle.Text = tostring(model:GetAttribute("DisplayName") or model.Name)
	for i, prompt in list do
		local ok = Prompts.shown[prompt] == true
		local text = (if prompt.HoldDuration > 0 then "Hold  " else "") .. prompt.ActionText
		local row = new("TextButton", {
			Parent = menuList,
			LayoutOrder = i,
			Size = UDim2.fromOffset(176, 34),
			BackgroundColor3 = if ok then C.cardDark else C.cardLocked,
			BackgroundTransparency = if ok then 0 else 0.3,
			AutoButtonColor = ok,
			Text = "",
		}, { UIKit.corner(6), UIKit.stroke(C.wood, 2) })
		if not touchOnly then
			local cap = new("Frame", { Parent = row, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = C.rim }, { UIKit.corner(4), UIKit.stroke(C.edge, 1.5) })
			new("TextLabel", { Parent = cap, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, FontFace = UIKit.FontFace, TextSize = 14, TextColor3 = C.edge, Text = keyText(prompt) })
		end
		label({ Parent = row, Position = UDim2.fromOffset(if touchOnly then 8 else 34, 0), Size = UDim2.new(1, if touchOnly then -16 else -40, 1, 0), Text = if ok then text else text .. " (closer)", TextScaled = false, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = if ok then 0 else 0.35 })
		if ok then
			row.MouseButton1Click:Connect(function()
				Prompts.fire(prompt)
			end)
		end
	end
	menu.Size = UDim2.fromOffset(192, 40 + #list * 38)
end

local function signature(list: { ProximityPrompt }): string
	local parts = {}
	for _, p in list do
		table.insert(parts, p.ActionText .. (if Prompts.shown[p] then "1" else "0"))
	end
	return table.concat(parts, "|")
end

local function updateMenu()
	local now = os.clock()
	local model, list = hovered()
	if BuildMode.current() then
		model = nil
	end
	-- Only once the pointer rests on a thing for a moment, so sweeping the camera
	-- past chests doesn't flash menus.
	if model ~= restModel then
		restModel, restSince = model, now
	end
	if model and now - restSince >= 0.12 then
		lastOn = now
		if model ~= menuModel then
			menuModel = model
			menuSig = ""
		end
	elseif menuModel and not overMenu and now - lastOn > 0.5 then
		menuModel = nil
	end
	if menuModel and (not menuModel.Parent or distanceTo(menuModel) > Config.InteractRange + 2) then
		menuModel = nil
	end
	Prompts.suppress(menuModel)
	if not menuModel then
		menu.Visible = false
		return
	end
	if model ~= menuModel then
		list = promptsOf(menuModel)
	end
	local sig = signature(list)
	if sig ~= menuSig then
		menuSig = sig
		rebuildMenu(menuModel, list)
	end
	-- Float over the thing, kept on screen.
	local camera = workspace.CurrentCamera
	local cf, size = menuModel:GetBoundingBox()
	local top = cf.Position + Vector3.new(0, math.min(size.Y / 2, 8) + 1, 0)
	local screen, onScreen = camera:WorldToViewportPoint(top)
	if not onScreen then
		menu.Visible = false
		return
	end
	local scale = UIKit.screenScale()
	local view = camera.ViewportSize
	local inset = game:GetService("GuiService"):GetGuiInset()
	local w, h = menu.Size.X.Offset * scale, menu.Size.Y.Offset * scale
	local x = math.clamp(screen.X - w / 2, 8, view.X - w - 8) / scale
	local y = math.clamp(screen.Y - inset.Y - h - 6, 8, view.Y - h - 8) / scale
	menu.Position = UDim2.fromOffset(x, y)
	menu.Visible = true
end

-- Owner bar ------------------------------------------------------------------------

local ownerBar: Frame
local ownerModel: Model? = nil
local ownerKind = ""
local ownerUntil = 0
local confirmOpen = false

local function confirm(title: string, body: string, yes: string, onYes: () -> ())
	if confirmOpen then
		return
	end
	confirmOpen = true
	local shade = new("TextButton", { Parent = gui, Name = "BaseConfirm", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false, ZIndex = 60 })
	local card = UIKit.panel({ Parent = shade, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 230), ZIndex = 61 })
	label({ Parent = card, Text = title, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 30), TextSize = 26, TextScaled = false, TextColor3 = C.bad, ZIndex = 62 })
	label({ Parent = card, Text = body, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 104), TextWrapped = true, TextScaled = false, TextSize = 16, ZIndex = 62 })
	local function close()
		confirmOpen = false
		shade:Destroy()
	end
	button({ Parent = card, Text = "Cancel", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -16), Size = UDim2.fromOffset(150, 38), BackgroundColor3 = C.button, TextSize = 18, TextScaled = false, ZIndex = 62 }, close)
	button({ Parent = card, Text = yes, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -16), Size = UDim2.fromOffset(150, 38), BackgroundColor3 = C.bad, TextSize = 18, TextScaled = false, ZIndex = 62 }, function()
		close()
		onYes()
	end)
end

local function ownerButton(order: number, text: string, colour: Color3, onClick: () -> ())
	return button({ Parent = ownerBar, LayoutOrder = order, Text = text, Size = UDim2.fromOffset(104, 30), BackgroundColor3 = colour, TextScaled = false, TextSize = 16 }, onClick)
end

local function setOwner(model: Model?)
	local kind = ""
	if model then
		local st = model:GetAttribute("StructureType")
		kind = if st and Structures.isBase(st) then "" else "piece"
	end
	if model == ownerModel and kind == ownerKind then
		return
	end
	ownerModel, ownerKind = model, kind
	for _, c in ownerBar:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if kind == "piece" then
		local target = model
		ownerButton(1, "Remove", C.button, function()
			Remotes.BaseAction:FireServer("remove", target)
			ownerUntil = 0
		end)
	end
end

local function updateOwner()
	local now = os.clock()
	local info = Hover.get()
	local t = info.target
	if not BuildMode.current() and t and info.kind == "structure" and t:GetAttribute("OwnerId") == player.UserId and distanceTo(t) <= Config.InteractRange + 4 then
		setOwner(t)
		ownerUntil = now + 4
	elseif ownerModel and (now > ownerUntil or not ownerModel.Parent or BuildMode.current()) then
		setOwner(nil)
	end
	ownerBar.Visible = ownerModel ~= nil and ownerKind ~= ""
end

-- Retrieve or Reset your base, after a warning (the buttons on the base's
-- information page, InventoryScreen.lua).
function Interact.baseAction(action: string)
	if action == "retrieve" then
		confirm("Retrieve your base?", "Your base and everything built on it are packed up. The base goes back in your bag; walls, chests (with what's in them) and the rest are saved and come back when you place it again, anywhere. You can't do this in a fight or right after your base was hit.", "Retrieve", function()
			Remotes.BaseAction:FireServer("retrieve")
		end)
	elseif action == "reset" then
		confirm("Reset your base?", "Everything built on your base is destroyed for good and NOT refunded. Chest contents come back to your bag. The base plate stays. This can't be undone.", "Yes, reset", function()
			Remotes.BaseAction:FireServer("reset")
		end)
	end
end

-- Is this base item the one I have placed right now?
function Interact.myBaseOut(itemId: string): boolean
	local folder = workspace:FindFirstChild("Structures")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:GetAttribute("OwnerId") == player.UserId and m:GetAttribute("ItemId") == itemId then
			local st = m:GetAttribute("StructureType")
			if st and Structures.isBase(st) then
				return true
			end
		end
	end
	return false
end

function Interact.init(root: ScreenGui)
	gui = root
	menu = UIKit.panel({ Parent = root, Name = "InteractMenu", Size = UDim2.fromOffset(192, 80), Visible = false, ZIndex = 20 })
	menuTitle = label({ Parent = menu, Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 24), Text = "", TextScaled = false, TextSize = 18, ZIndex = 21 })
	menuList = new("Frame", { Parent = menu, Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 1, -40), BackgroundTransparency = 1, ZIndex = 21 }, {
		new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
	menu.MouseEnter:Connect(function()
		overMenu = true
	end)
	menu.MouseLeave:Connect(function()
		overMenu = false
		lastOn = os.clock()
	end)
	-- Under the info bar at the top (UI.lua's target bar).
	ownerBar = new("Frame", { Parent = root, Name = "OwnerBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), Size = UDim2.fromOffset(240, 32), BackgroundTransparency = 1, Visible = false }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	RunService.RenderStepped:Connect(function()
		updateMenu()
		updateOwner()
	end)
end

return Interact
