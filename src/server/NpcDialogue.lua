-- Every NPC speaks through the player's RPG dialogue panel, with a nearby,
-- living-player check before sending its portrait, greeting and available action.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Use = require(script.Parent.Use)
local NpcDialogue = {}
local GREETINGS = {
	quests = "Welcome ashore. There is always work to do and another island to discover. What brings you here?",
	blacksmith = "A good blade starts with good materials. Bring yours to my forge and we will make something that lasts.",
	reaper = "Every soul carries a story. Bring me yours, and I will give them a sharper ending.",
	fish = "The sea keeps its finest treasures deep below. Show me what you have brought back.",
	merchant = "Curiosities, sealed crates, and the promise of something unusual. Take a look.",
}
function NpcDialogue.bind(npc: Model, panel: string?, target: Model?, name: string?, line: string?)
	local root = npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChild("Head")
	if not root then return end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = "TalkPrompt", "Talk", name or npc.Name
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 10, false
	prompt.Parent = root
	local last = setmetatable({}, { __mode = "k" })
	Use.bind(prompt, function(player)
		local character = player.Character
		local pr = character and character:FindFirstChild("HumanoidRootPart")
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not npc:IsDescendantOf(workspace) or not pr or not hum or hum.Health <= 0 or (pr.Position - root.Position).Magnitude > 22 then return end
		if os.clock() - (last[player] or -math.huge) < 0.5 then return end
		last[player] = os.clock()
		player:SetAttribute("RewardActiveAt", os.clock())
		local source = target or npc
		Remotes.NpcDialogue:FireClient(player, npc, {
			name = name or npc:GetAttribute("NpcName") or npc.Name,
			line = line or source:GetAttribute("Line") or GREETINGS[panel] or "Welcome, traveler. What can I help you with?",
			panel = panel, target = source,
		})
	end)
end
return NpcDialogue
