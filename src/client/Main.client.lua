-- Client entry point: input, and wiring the HUD, inventory screen, hover info,
-- effects and build preview to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Remotes = require(Shared.Remotes)

local Client = script.Parent
local UI = require(Client.UI)
local NpcDialogue = require(Client.NpcDialogue)
local InventoryScreen = require(Client.InventoryScreen)
local Effects = require(Client.Effects)
local BuildMode = require(Client.BuildMode)
local Tutorial = require(Client.Tutorial)
local Pointer = require(Client.Pointer)
local Hover = require(Client.Hover)
local Anim = require(Client.Anim)
local Audio = require(Client.Audio)
local Locks = require(Client.Locks)
local Nameplates = require(Client.Nameplates)
local Minimap = require(Client.Minimap)
local Interact = require(Client.Interact)

local player = Players.LocalPlayer
local equipped: string? = nil
local holdingClick = false
local holdingPickup = false
local nextSwing = 0
local nextPickup = 0
local touchStarts: { [InputObject]: { pos: Vector3, at: number, moved: boolean, holding: boolean? } } = {}

local function hold(itemId: string?)
	Remotes.Equip:FireServer(itemId)
end

local function equipSlot(index: number)
	local id = UI.hotbarIds()[index]
	local item = id and Items[id]
	if not item then
		return
	end
	if item.kind == "armour" then
		-- Armour on the hotbar: click to put it on or take it off.
		Remotes.Wear:FireServer(id)
	elseif item.kind == "raft" then
		Remotes.Eat:FireServer(id) -- launches it at the shore
	elseif item.kind == "food" or item.kind == "crate" then
		-- Food heals straight from the hotbar; crates open.
		Remotes.Eat:FireServer(id)
		if item.kind == "food" then
			Audio.ate()
		end
		Tutorial.flag("ate")
		Anim.play(player.Character, "eat", nil, id)
	else
		hold(if id == equipped then nil else id)
	end
end

UI.init({
	onMenu = function(name)
		InventoryScreen.close()
		UI.togglePanel(name)
	end,
	onSlot = equipSlot,
	onClaim = function(id)
		Remotes.ClaimQuest:FireServer(id)
	end,
	onBuy = function(id)
		Remotes.Buy:FireServer(id)
	end,
	-- A trader's Make button (UI recipeRow). It was missing here, so every press threw
	-- "attempt to call a nil value" at UI:1283 and nothing was made.
	onCraft = function(id)
		Remotes.Craft:FireServer(id)
	end,
	onChestMove = function(model, id, dir)
		Remotes.ChestMove:FireServer(model, id, dir)
	end,
	onInventory = function()
		UI.closePanels()
		InventoryScreen.toggle()
	end,
	onCancelBuild = function()
		Remotes.CancelBuild:FireServer()
	end,
	onBuildRotate = function()
		BuildMode.rotate()
	end,
	onBuildResize = function(step)
		BuildMode.resize(step)
	end,
	onPickupDrop = function(target)
		Remotes.PickUp:FireServer(target)
		UI.selectDrop(nil)
	end,
	onEatDrop = function(target)
		Remotes.EatDrop:FireServer(target)
		Audio.ate()
		Anim.play(player.Character, "eat", nil, target:GetAttribute("ItemId"))
		UI.selectDrop(nil)
	end,
})
task.spawn(Tutorial.start, UI.root :: ScreenGui)
InventoryScreen.init(UI.root :: ScreenGui, {
	onCraft = function(id)
		Remotes.Craft:FireServer(id)
	end,
	onWear = function(id)
		Remotes.Wear:FireServer(id)
	end,
	onHold = hold,
	onEat = function(id)
		Remotes.Eat:FireServer(id)
		if Items[id] and Items[id].kind == "food" then
			Audio.ate()
		end
		if Items[id] and Items[id].kind ~= "raft" then
			Tutorial.flag("ate")
			Anim.play(player.Character, "eat", nil, id)
		end
	end,
	onDrop = function(id)
		Remotes.Drop:FireServer(id)
	end,
})
Hover.start()
BuildMode.onStatus = UI.setBuildStatus
require(script.Parent.Prompts).start()
require(script.Parent.Sea).start()
require(script.Parent.Ambience).start()
require(script.Parent.Wildlife).start()
require(script.Parent.Vehicles).start()
Anim.start()
task.spawn(Locks.start)
task.spawn(require(Client.Mobile).noDropDrag)
Nameplates.start()
Minimap.init(UI.root :: ScreenGui)
Interact.init(UI.root :: ScreenGui)
require(script.Parent.BossBar).init(UI.root :: ScreenGui)
require(script.Parent.PlayerList).init(UI.root :: ScreenGui)
require(script.Parent.Markers).start()
require(script.Parent.Combat).init(UI.root :: ScreenGui)
require(script.Parent.AdminMenu).init(UI.root :: ScreenGui)
require(script.Parent.CrateOpen).init()
require(script.Parent.Settings).start()
require(script.Parent.Audio).start()
require(script.Parent.PurchaseFeedback).start()
require(script.Parent.Mobile).start(UI.root :: ScreenGui)
require(script.Parent.HudToggle).init(UI.root :: ScreenGui)
require(script.Parent.CameraTurn).start()
require(script.Parent.Culling).start()
require(script.Parent.Respawn).start()
require(script.Parent.PlacePicker).start()
require(script.Parent.Guide).start(UI.root :: ScreenGui)
Effects.startAmbient()

-- Swinging -----------------------------------------------------------------------

local function trySwing()
	local item = equipped and Items[equipped]
	if not item or item.kind ~= "tool" then
		return
	end
	local now = os.clock()
	if now < nextSwing then
		return
	end
	nextSwing = now + item.cooldown
	local info = Hover.get()
	if item.ranged then
		local target = if info.target and (info.kind == "animal" or info.kind == "player") then info.target else nil
		local exclude: { Instance } = { workspace.CurrentCamera }
		if player.Character then
			table.insert(exclude, player.Character)
		end
		local hit = Pointer.cast(exclude, 400)
		local ray = Pointer.ray()
		Remotes.Hit:FireServer(target, if hit then hit.Position else ray.Origin + ray.Direction * 400)
		if target then
			UI.targetHit(target)
			Audio.localHit(target)
		end
		return
	end
	local target = if info.target and info.kind ~= "drop" and info.kind ~= "structure" and info.inRange and Hover.aimOk(info.target, info.kind) then info.target else nil
	if not target and info.target and info.kind == "structure" and info.inRange and not Interact.isFriendly(info.target) then
		target = info.target -- structures only when you point right at them (never your own or your tribe's)
	end
	if not target then
		-- Not pointing at anything in reach: the tool hits whatever it touches.
		target = Hover.nearestTarget()
	end
	if target then
		local hit = Pointer.cast({ workspace.CurrentCamera, player.Character }, 40)
		Remotes.Hit:FireServer(target, hit and hit.Position)
		UI.targetHit(target)
		Audio.localHit(target)
	elseif player.Character then
		-- Swinging at nothing still swings.
		task.spawn(Effects.swing, player.Character)
	end
end

local function primaryAction()
	local item = equipped and Items[equipped]
	if not item then
		return
	end
	if item.kind == "tool" then
		holdingClick = true
		trySwing()
	elseif item.kind == "raft" then
		Remotes.Eat:FireServer(equipped)
	elseif item.kind == "food" or item.kind == "crate" then
		Remotes.Eat:FireServer(equipped)
		if item.kind == "food" then
			Audio.ate()
		end
		Tutorial.flag("ate")
		Anim.play(player.Character, "eat", nil, equipped)
	elseif item.kind == "placeable" then
		BuildMode.tryPlace()
		Tutorial.flag("placed")
	end
end

-- Picking up ------------------------------------------------------------------------

local function tryPickup()
	local now = os.clock()
	if now < nextPickup then
		return
	end
	nextPickup = now + 0.15
	-- Whatever's under the mouse always wins; only with no drop under the mouse at
	-- all does the nearest thing in reach get picked up instead.
	local info = Hover.get()
	if info.kind == "drop" and info.target and not info.inRange then
		-- Pointing at a drop that's a bit too far: pick nothing else up instead.
		return
	end
	local target = Hover.dropUnderMouse() or Hover.nearestDrop()
	if target then
		Remotes.PickUp:FireServer(target)
	end
end

local function tryEatDrop()
	local info = Hover.get()
	if info.kind == "drop" and info.inRange and info.target then
		local itemId = info.target:GetAttribute("ItemId")
		if Items[itemId] and Items[itemId].kind == "food" then
			Remotes.EatDrop:FireServer(info.target)
			Audio.ate()
			Anim.play(player.Character, "eat", nil, itemId)
		end
	end
end

-- Input -----------------------------------------------------------------------------

local KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
	[Enum.KeyCode.Zero] = 10,
}

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		-- A finger on the screen is often turning the camera, so it only acts once we
		-- know it's a tap (lifted quickly without sliding) or a still hold (keeps
		-- swinging). See the touch watcher below.
		touchStarts[input] = { pos = input.Position, at = os.clock(), moved = false }
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		Pointer.setTouch(nil)
		-- Clicking a dropped item pops up its pickup prompt instead of swinging.
		Hover.refresh()
		local info = Hover.get()
		if info.kind == "drop" and info.target and info.inRange then
			UI.selectDrop(info.target)
			return
		end
		UI.selectDrop(nil)
		-- Pointing at something you can use (your gate, a chest, a trader): click
		-- uses it instead of swinging.
		if Interact.click() then
			return
		end
		primaryAction()
	elseif KEYS[input.KeyCode] then
		equipSlot(KEYS[input.KeyCode])
	elseif input.KeyCode == Enum.KeyCode.C then
		InventoryScreen.toggle()
		UI.closePanels()
	elseif input.KeyCode == Enum.KeyCode.P then
		InventoryScreen.close()
		UI.togglePanel("settings")
	elseif input.KeyCode == Enum.KeyCode.T then
		InventoryScreen.close()
		UI.togglePanel("tribe")
	elseif input.KeyCode == Enum.KeyCode.B then
		InventoryScreen.close()
		UI.togglePanel("store")
	elseif input.KeyCode == Enum.KeyCode.Q then
		InventoryScreen.close()
		UI.togglePanel("quests")
	elseif input.KeyCode == Enum.KeyCode.Y then
		InventoryScreen.close()
		UI.togglePanel("rewards")
	elseif input.KeyCode == Enum.KeyCode.F then
		holdingPickup = true
		tryPickup()
	elseif input.KeyCode == Enum.KeyCode.E then
		tryEatDrop()
	elseif input.KeyCode == Enum.KeyCode.R then
		BuildMode.rotate()
	elseif input.KeyCode == Enum.KeyCode.RightBracket then
		BuildMode.resize(1)
	elseif input.KeyCode == Enum.KeyCode.LeftBracket then
		BuildMode.resize(-1)
	elseif input.KeyCode == Enum.KeyCode.X and BuildMode.current() then
		Remotes.CancelBuild:FireServer()
	elseif input.KeyCode == Enum.KeyCode.Escape then
		InventoryScreen.close()
		UI.closePanels()
	end
end)

-- A tap (or the start of a still hold) on the world: the same as a click.
local function touchAct(pos: Vector3, hold: boolean)
	Pointer.setTouch(pos)
	Hover.refresh()
	local info = Hover.get()
	if info.kind == "drop" and info.target and info.inRange then
		UI.selectDrop(info.target)
		return
	end
	UI.selectDrop(nil)
	if not hold and Interact.click() then
		return
	end
	primaryAction()
	if not hold then
		holdingClick = false -- a tap is one swing
	end
end

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		local t = touchStarts[input]
		touchStarts[input] = nil
		if t and not t.moved and not t.holding and os.clock() - t.at < 0.35 then
			touchAct(t.pos, false)
		end
		if t and t.holding then
			holdingClick = false
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		holdingClick = false
	elseif input.KeyCode == Enum.KeyCode.F then
		holdingPickup = false
	end
end)

UserInputService.TouchMoved:Connect(function(input)
	local t = touchStarts[input]
	if t and not t.holding and (Vector2.new(input.Position.X, input.Position.Y) - Vector2.new(t.pos.X, t.pos.Y)).Magnitude > 14 then
		t.moved = true -- a camera drag, not a tap
	end
	if t and t.holding then
		Pointer.setTouch(input.Position)
	end
end)

-- A finger held still for a moment starts swinging (and keeps going while held).
RunService.Heartbeat:Connect(function()
	for _, t in touchStarts do
		if not t.moved and not t.holding and os.clock() - t.at >= 0.35 then
			t.holding = true
			touchAct(t.pos, true)
		end
	end
end)

-- Hold the mouse to keep swinging; hold F to vacuum up nearby drops.
RunService.Heartbeat:Connect(function()
	if holdingClick then
		trySwing()
	end
	if holdingPickup then
		tryPickup()
	end
end)

-- From the server -------------------------------------------------------------------

Remotes.Inventory.OnClientEvent:Connect(function(items, newEquipped, armour, bagSize)
	-- Just crafted a buildable: close the bag so you can place it straight away.
	if newEquipped and newEquipped ~= equipped and Items[newEquipped] and Items[newEquipped].kind == "placeable" and InventoryScreen.isOpen() then
		InventoryScreen.close()
	end
	equipped = newEquipped
	UI.setInventory(items, newEquipped, armour, bagSize)
	InventoryScreen.set(items, newEquipped, armour)
	Tutorial.update(items, newEquipped)
	BuildMode.setItem(newEquipped)
	UI.setBuild(BuildMode.current(), BuildMode.resizeKind())
end)
Remotes.Notify.OnClientEvent:Connect(UI.notify)
-- World events (eruptions, meteors, boss gates and kills) also go in the chat for everyone.
-- Each kind of event gets its own colour and tag, so you can tell them apart at a glance.
local EVENT_STYLE = {
	eruption = { "#FF7A3C", "Eruption", "#FFD2B8" },
	meteor = { "#B98CFF", "Meteor", "#E4D4FF" },
	boss = { "#FF4D5E", "Boss", "#FFC9CE" },
	lair = { "#E8B04A", "Lair", "#FFE9BF" },
	world = { "#F6C848", "World", "#FFFFFF" },
	merchant = { "#FFC83C", "Merchant", "#FFF1C4" },
}
local function chatLog(text: string, kind: string?)
	local TextChatService = game:GetService("TextChatService")
	local channels = TextChatService:WaitForChild("TextChannels", 30)
	local general = channels and channels:WaitForChild("RBXGeneral", 30) :: TextChannel?
	if general then
		local style = EVENT_STYLE[kind or "world"] or EVENT_STYLE.world
		local safe = string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
		general:DisplaySystemMessage(string.format('<font color="%s"><b>[%s]</b></font> <font color="%s">%s</font>', style[1], style[2], style[3], safe))
	end
end
Remotes.WorldEvent.OnClientEvent:Connect(function(text: string, kind: string?)
	-- Wandering traders moving on: a notification (and a banner for the rare ones)
	-- and a pin on the map, not a line in the chat.
	if kind == "trader" or kind == "trader_rare" then
		UI.notify(text, "good")
		if kind == "trader_rare" then
			UI.merchantBanner(text)
		end
		return
	end
	if kind == "merchant" then
		UI.merchantBanner(text)
	end
	task.spawn(chatLog, text, kind)
end)
-- Joining with wandering traders already out: log where the rarest one is.
task.spawn(function()
	local name = workspace:GetAttribute("MerchantName")
	local folder = workspace:WaitForChild("Wanderers", 600)
	if name and folder then
		for _, m in folder:GetChildren() do
			if m:GetAttribute("TraderKind") == name and m:GetAttribute("Place") then
				task.wait(12) -- after the start screen
				UI.notify("A " .. tostring(m:GetAttribute("Rarity")) .. " " .. name .. " is on " .. tostring(m:GetAttribute("Place")) .. " for " .. tostring(m:GetAttribute("Until")) .. " (see your map)", "good")
				break
			end
		end
	end
end)
Remotes.PickedUp.OnClientEvent:Connect(function(itemId, amount)
	UI.pickup(itemId, amount)
	Effects.sound("Pickup")
	if not Anim.isPlaying(player.Character) then
		Anim.play(player.Character, "pickup")
	end
end)
Remotes.HitFeedback.OnClientEvent:Connect(function(...)
	Effects.hit(...)
end)
Remotes.WorldFx.OnClientEvent:Connect(Effects.worldFx)
Remotes.QuestState.OnClientEvent:Connect(UI.setQuests)
Remotes.RewardState.OnClientEvent:Connect(UI.setRewards)
Remotes.NpcDialogue.OnClientEvent:Connect(function(npc, info)
	InventoryScreen.close()
	UI.closePanels()
	NpcDialogue.open(npc, info, function(name, target)
		if name == "wanderer" then UI.openWanderer(target) else UI.openPanel(name) end
	end)
end)
Remotes.ChestState.OnClientEvent:Connect(function(model, contents, cap)
	if model and contents then
		InventoryScreen.close()
	end
	UI.showChest(model, contents, cap)
end)
Remotes.OpenPanel.OnClientEvent:Connect(function(name, model)
	InventoryScreen.close()
	if name == "wanderer" then
		UI.openWanderer(model)
		return
	end
	UI.openPanel(name)
	if name == "quests" then
		Tutorial.flag("quests")
	end
end)
Remotes.Arrow.OnClientEvent:Connect(Effects.arrow)
Remotes.Swing.OnClientEvent:Connect(function(character, contact)
	if character then
		task.spawn(Effects.swing, character, contact)
	end
end)

