-- Using things by pointing at them. There is one interaction menu: the game's own
-- prompt board over a gate, chest, cart, plant box or trader (Prompts.lua). On top of
-- that, clicking (or tapping) a thing you can use does its main action (opens your
-- gate, opens the chest) instead of swinging at it; somebody else's gate or chest
-- still takes the hit, so raiding works as before. E does the same for the thing
-- under the pointer, and only falls back to the nearest prompt when there's none.
-- Your base's Retrieve and Reset are on the base's information page in the bag
-- (InventoryScreen.lua, Interact.baseAction), each behind a warning; Retrieve then
-- needs 5 seconds of standing still, with a countdown here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

-- A tribe mate's build (my hits never land on it). My own builds I can still break.
function Interact.isFriendly(model: Model): boolean
	local owner = model:GetAttribute("OwnerId")
	if owner == nil or owner == player.UserId then
		return false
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
	-- Clicking wins over proximity: the thing you point at is used, whichever prompt
	-- happens to be nearest, and from a little further than its prompt reaches (the
	-- server does it through Use.lua when its prompt isn't up).
	-- A model can hold several (a base with two gates): use the one nearest the
	-- point clicked, not the first or the nearest to the player.
	local at = Hover.hitPosition()
	local best: ProximityPrompt?, bestD = nil, math.huge
	for _, prompt in list do
		if prompt.Name ~= "LockPrompt" and prompt.Name ~= "PackPrompt" then
			local parent = prompt.Parent
			local pos = if parent and parent:IsA("BasePart") then parent.Position elseif parent and parent:IsA("Attachment") then parent.WorldPosition else nil
			local d = if at and pos then (pos - at).Magnitude else 0
			if d < bestD - 0.01 then
				best, bestD = prompt, d
			end
		end
	end
	if not best then
		return false
	end
	if not (Prompts.shown[best] and Prompts.fire(best)) then
		Remotes.Use:FireServer(model, best)
	end
	return true
end

-- Base options (warning dialogs) -------------------------------------------------

local gui: Instance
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

-- Retrieve or Reset your base, after a warning (the buttons on the base's
-- information page, InventoryScreen.lua).
function Interact.baseAction(action: string)
	if action == "retrieve" then
		confirm("Retrieve your base?", "Stand still for 5 seconds and your base and everything built on it are packed up. The base goes back in your bag; walls, chests (with what's in them) and the rest are saved and come back when you place it again, anywhere. Not in a fight or right after your base was hit; moving or getting hurt cancels it.", "Retrieve", function()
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
	-- E (and the other prompt keys) also go to what the pointer is on, ahead of the
	-- nearest prompt; with nothing usable under the pointer the key passes through to
	-- the nearest prompt as usual. Bound above the prompts' own key handling.
	local CAS = game:GetService("ContextActionService")
	CAS:BindActionAtPriority("UseHovered", function(_, state)
		if state == Enum.UserInputState.Begin and Interact.click() then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value + 100, Enum.KeyCode.E)
	-- Packing up a base: a countdown in the middle of the screen while you stand
	-- still (server Building.lua sets RetrieveUntil; moving or getting hurt cancels).
	local box = UIKit.panel({ Parent = root, Name = "RetrieveCountdown", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(300, 64), Visible = false })
	local text = label({ Parent = box, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 30), Text = "", TextScaled = false, TextSize = 22 })
	label({ Parent = box, Position = UDim2.fromOffset(10, 36), Size = UDim2.new(1, -20, 0, 20), Text = "Stand still. Moving or getting hit cancels it", TextScaled = false, TextSize = 14 })
	game:GetService("RunService").RenderStepped:Connect(function()
		local untilAt = player:GetAttribute("RetrieveUntil")
		if type(untilAt) == "number" then
			local left = math.max(0, untilAt - workspace:GetServerTimeNow())
			text.Text = string.format("Packing up your base: %.1f", left)
			box.Visible = true
		elseif box.Visible then
			box.Visible = false
		end
	end)
end

return Interact
