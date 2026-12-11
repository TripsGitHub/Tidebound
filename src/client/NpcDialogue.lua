-- RPG conversations. The NPC stands in a window above the dialogue box, shown from
-- the chest up, and fades out into a see-through box that covers their lower half.
-- Text types out letter by letter with that NPC's own voice blips (Sounds.Voices),
-- pausing on punctuation, and the portrait bobs as they talk. Click the box to show
-- the whole line. Closes on death or walking away.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIKit = require(script.Parent.UIKit)
local Audio = require(script.Parent.Audio)
local C = UIKit.Colors
local Dialogue = {}
local screen, activeNpc, heartbeat
local generation = 0

-- Box and portrait sizes, in the 1280x720 pixels the HUD is tuned for.
local BOX_W, BOX_H = 700, 190
local PORTRAIT = 300 -- square window the NPC stands in
local OVERLAP = 96 -- how far the NPC reaches down behind the box

function Dialogue.close()
	generation += 1
	if heartbeat then heartbeat:Disconnect(); heartbeat = nil end
	if screen then screen:Destroy(); screen = nil end
	activeNpc = nil
end
function Dialogue.isOpen() return screen ~= nil end

-- A still copy of the NPC as the client sees it right now: their real body colours,
-- hair, face and role gear, every part anchored where it stands.
local function portraitCopy(npc: Model): Model?
	local archivable = npc.Archivable
	npc.Archivable = true
	local ok, clone = pcall(function() return npc:Clone() end)
	npc.Archivable = archivable
	if not ok or not clone then return nil end
	-- Skin and clothes colours come from BodyColors, which only a Humanoid applies;
	-- the copy has none, so paint the body parts with them directly.
	local colours = npc:FindFirstChildOfClass("BodyColors")
	if colours then
		for _, part in clone:GetChildren() do
			if part:IsA("BasePart") then
				local n = part.Name
				if n == "Head" then part.Color = colours.HeadColor3
				elseif string.find(n, "Torso") then part.Color = colours.TorsoColor3
				elseif string.find(n, "LeftArm") or string.find(n, "LeftHand") then part.Color = colours.LeftArmColor3
				elseif string.find(n, "RightArm") or string.find(n, "RightHand") then part.Color = colours.RightArmColor3
				elseif string.find(n, "LeftLeg") or string.find(n, "LeftFoot") then part.Color = colours.LeftLegColor3
				elseif string.find(n, "RightLeg") or string.find(n, "RightFoot") then part.Color = colours.RightLegColor3 end
			end
		end
	end
	for _, child in clone:GetDescendants() do
		if child:IsA("LuaSourceContainer") or child:IsA("ProximityPrompt") or child:IsA("BillboardGui") or child:IsA("Sound") or child:IsA("ParticleEmitter") then
			child:Destroy()
		elseif child:IsA("Humanoid") then
			-- Kept: the default head's skin tone is drawn through the Humanoid, so
			-- without it the face came out grey. No name or health bar over it.
			child.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			child.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		elseif child:IsA("BasePart") then
			child.Anchored, child.CanCollide = true, false
		end
	end
	return clone
end

function Dialogue.open(npc, info, onChoose)
	Dialogue.close()
	if typeof(npc) ~= "Instance" or not npc:IsA("Model") or not npc.Parent then return end
	activeNpc = npc
	local token = generation
	local voice = Audio.voiceFor(info.name, npc)
	screen = UIKit.new("ScreenGui", { Name = "NpcDialogue", ResetOnSpawn = false, DisplayOrder = 40, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local scale = UIKit.new("UIScale", { Parent = screen, Scale = UIKit.screenScale() })

	-- Everything hangs off one holder at the bottom middle of the screen.
	local holder = UIKit.new("Frame", { Parent = screen, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 60), Size = UDim2.fromOffset(BOX_W, BOX_H + PORTRAIT - OVERLAP), BackgroundTransparency = 1 })
	local group = UIKit.new("Frame", { Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })

	-- The NPC, behind the box. Bright at the head, fading out towards the box.
	local viewport = UIKit.new("ViewportFrame", {
		Parent = group, Name = "Portrait", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(PORTRAIT, PORTRAIT),
		BackgroundTransparency = 1, ZIndex = 1,
		Ambient = Color3.fromRGB(190, 180, 170), LightColor = Color3.fromRGB(255, 237, 207), LightDirection = Vector3.new(-0.6, -1, -1.6),
	}, {
		UIKit.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0), NumberSequenceKeypoint.new(0.78, 0.45), NumberSequenceKeypoint.new(1, 0.85),
		}) }),
	})
	-- A soft light behind their head so dark outfits don't vanish into the world.
	UIKit.new("Frame", { Parent = group, Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, PORTRAIT * 0.4), Size = UDim2.fromOffset(PORTRAIT * 0.9, PORTRAIT * 0.9), BackgroundColor3 = C.panel, BackgroundTransparency = 0, ZIndex = 0 }, {
		UIKit.round(),
		UIKit.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.6, 0.85), NumberSequenceKeypoint.new(1, 1) }) }),
	})
	local world = Instance.new("WorldModel", viewport)
	local camera = Instance.new("Camera", viewport)
	viewport.CurrentCamera = camera
	local clone = portraitCopy(npc)
	local baseCam = CFrame.new()
	if clone then
		clone.Parent = world
		clone:PivotTo(CFrame.new())
		local head = clone:FindFirstChild("Head") :: BasePart?
		-- Frame by the head's size so big or small avatars fit the same way: head,
		-- hat and chest in the window, the rest fading behind the box.
		local h = if head then math.max(head.Size.Y, 1) else 1.2
		local focus = if head then head.Position - Vector3.new(0, h * 0.75, 0) else clone:GetPivot().Position + Vector3.new(0, 1.2, 0)
		camera.FieldOfView = 34
		-- In front of them (they face -Z after PivotTo), a little to their right and
		-- above: a three-quarter view reads better than flat on.
		baseCam = CFrame.lookAt(focus + Vector3.new(1.6, 0.5, -8.2) * (h / 1.2), focus)
		camera.CFrame = baseCam
	end

	-- The dialogue box: dark and see-through, so the NPC shows through it.
	local box = UIKit.new("Frame", {
		Parent = group, Name = "Box", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(BOX_W, BOX_H),
		BackgroundColor3 = Color3.fromRGB(28, 20, 13), BackgroundTransparency = 0.28, ZIndex = 2,
	}, {
		UIKit.corner(8),
		UIKit.new("UIStroke", { Color = C.rim, Thickness = 3, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		UIKit.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.18, 0) }),
	})
	UIKit.new("Frame", { Parent = box, Name = "Inner", Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10), BackgroundTransparency = 1, ZIndex = 2 }, {
		UIKit.corner(5), UIKit.new("UIStroke", { Color = C.wood, Thickness = 2, Transparency = 0.2 }),
	})

	-- Their name on a plank across the box's top-left corner.
	local plank = UIKit.new("Frame", { Parent = box, Name = "NamePlank", Position = UDim2.fromOffset(22, -20), Size = UDim2.fromOffset(0, 36), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.plank, ZIndex = 4 }, {
		UIKit.corner(4),
		UIKit.new("UIStroke", { Color = C.wood, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		UIKit.new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }),
	})
	UIKit.label({ Parent = plank, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = info.name, TextScaled = false, TextSize = 22, TextColor3 = C.gold, ZIndex = 5 })

	local speech = UIKit.new("TextButton", {
		Parent = box, Name = "Speech", Position = UDim2.fromOffset(28, 28), Size = UDim2.new(1, -56, 0, 96), BackgroundTransparency = 1, ZIndex = 4,
		Text = info.line, TextColor3 = C.text, TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 0.5,
		FontFace = UIKit.FontFace, TextSize = 21, LineHeight = 1.1, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, AutoButtonColor = false, MaxVisibleGraphemes = 0,
	})
	-- A little bouncing arrow once the line has finished typing.
	local more = UIKit.label({ Parent = box, Name = "More", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -26, 0, 108), Size = UDim2.fromOffset(18, 16), Text = "▼", TextScaled = false, TextSize = 14, TextColor3 = C.gold, Visible = false, ZIndex = 4 })

	UIKit.closeButton({ Parent = box, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, -13), Size = UDim2.fromOffset(28, 26), ZIndex = 5 }, Dialogue.close)

	-- Talking: each blip nudges the camera so the NPC bobs with their words.
	local talkKick = 0
	local revision = 0
	local typing = false
	local function say(line: string)
		revision += 1
		local turn = revision
		speech.Text, speech.MaxVisibleGraphemes = line, 0
		more.Visible = false
		typing = true
		task.spawn(function()
			local rate = voice.rate or 0.032
			local every = math.max(1, math.ceil(0.055 / rate)) -- at most ~18 blips a second
			local sinceBlip = every
			local n = 0
			for _, code in utf8.codes(line) do
				if generation ~= token or revision ~= turn or speech.MaxVisibleGraphemes == -1 then break end
				n += 1
				speech.MaxVisibleGraphemes = n
				local ch = utf8.char(code)
				if string.match(ch, "%w") then
					sinceBlip += 1
					if sinceBlip >= every then
						sinceBlip = 0
						Audio.voiceBlip(voice)
						talkKick = 1
					end
				else
					sinceBlip = every -- the first letter of every word always speaks
				end
				local pause = rate
				if ch == "." or ch == "!" or ch == "?" then pause = rate * 9
				elseif ch == "," or ch == ";" or ch == ":" then pause = rate * 5 end
				task.wait(pause)
			end
			if revision == turn and generation == token then
				speech.MaxVisibleGraphemes = -1
				typing = false
				more.Visible = true
			end
		end)
	end
	speech.Activated:Connect(function()
		if typing then speech.MaxVisibleGraphemes = -1 end
	end)

	local options = UIKit.new("Frame", { Parent = box, Name = "Options", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 22, 1, -16), Size = UDim2.new(1, -44, 0, 34), BackgroundTransparency = 1, ZIndex = 4 }, {
		UIKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local function option(label, order, callback, color)
		UIKit.button({ Parent = options, LayoutOrder = order, Size = UDim2.fromOffset(170, 34), Text = label, TextSize = 18, TextScaled = false, ZIndex = 5, BackgroundColor3 = color }, function()
			Audio.play("Click")
			callback()
		end)
	end
	if info.panel then
		option(if info.panel == "quests" then "Show quests" elseif info.panel == "travel" then "Where to?" else "Let's trade", 1, function()
			Dialogue.close()
			if info.panel == "travel" then
				-- Island guides: the server opens the map with their islands (Travel.lua).
				require(game:GetService("ReplicatedStorage").Shared.Remotes).RespawnIsland:FireServer("ferry", info.target)
				return
			end
			onChoose(info.panel, info.target)
		end, C.good)
	end
	option(if info.panel == "quests" then "Any advice?" else "Tell me more", 2, function()
		say(if info.panel == "quests" then "Follow the Tribe Path to learn the islands. Quests and Rewards are also in your menu buttons, wherever your travels take you."
			elseif info.panel == "travel" then "Each guide sails to the islands of one theme. The trip is free, but the boat needs a minute to come back."
			elseif info.panel == "wanderer" then "I buy, sell and swap supplies. My stock refreshes regularly, and some goods only arrive by day or by night."
			elseif info.panel then "Bring every material listed in the trade menu. You must stay near me to complete a trade."
			else "My work is not ready yet. There are other traders across the islands who can help you on your journey.")
	end)
	option("Goodbye", 3, Dialogue.close)

	-- Rise up, then start talking.
	TweenService:Create(holder, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 1, -14) }):Play()
	task.delay(0.12, function()
		if generation == token then say(info.line) end
	end)

	local started = os.clock()
	heartbeat = RunService.Heartbeat:Connect(function(dt)
		local cameraNow = workspace.CurrentCamera
		if cameraNow then scale.Scale = math.min(UIKit.screenScale(), cameraNow.ViewportSize.X / (BOX_W + 40), cameraNow.ViewportSize.Y / (BOX_H + PORTRAIT - OVERLAP + 60)) end
		-- Idle breathing, plus a small hop on each blip.
		local t = os.clock() - started
		talkKick = math.max(0, talkKick - dt * 9)
		camera.CFrame = baseCam * CFrame.new(0, -math.sin(t * 2.2) * 0.04 - talkKick * 0.07, 0)
		if more.Visible then more.Position = UDim2.new(1, -26, 0, 108 + math.floor(math.abs(math.sin(t * 5)) * 4)) end
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not activeNpc or not activeNpc:IsDescendantOf(workspace) or not root or not hum or hum.Health <= 0 or (root.Position - activeNpc:GetPivot().Position).Magnitude > 22 then Dialogue.close() end
	end)
end
return Dialogue
