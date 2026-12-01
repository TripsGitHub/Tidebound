-- Gates have no door (as in Island Tribes): a shimmering field fills the doorway
-- and is solid to everyone on the server. Here, on each player's own client, the
-- field is switched off for the gates that player may use (their own, or a tribe
-- mate's that isn't locked), so they just walk in and out; for everyone else it
-- stays a wall. Same rule as server/Access.lua.
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local Gates = {}

local function mayUse(model: Instance): boolean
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
	if ownerPlayer then
		return tribe == ownerPlayer:GetAttribute("Tribe")
	end
	return tribe == model:GetAttribute("OwnerTribe")
end

local watched: { [Model]: boolean } = {}

local function refresh(model: Model)
	local barrier = model:FindFirstChild("GateBarrier")
	if barrier and barrier:IsA("BasePart") then
		local open = mayUse(model)
		barrier.CanCollide = not open
		-- Your own gates read as open: the field is fainter.
		barrier.Transparency = if open then 0.55 else 0.2
	end
end

local function watch(model: Instance)
	if not model:IsA("Model") or watched[model] then
		return
	end
	if not model:FindFirstChild("GateBarrier") then
		return
	end
	watched[model] = true
	refresh(model)
	for _, name in { "Locked", "OwnerId", "OwnerTribe" } do
		model:GetAttributeChangedSignal(name):Connect(function()
			refresh(model)
		end)
	end
	model.AncestryChanged:Connect(function()
		if not model.Parent then
			watched[model] = nil
		end
	end)
end

local function refreshAll()
	for model in watched do
		refresh(model)
	end
end

function Gates.start()
	local structures = workspace:WaitForChild("Structures")
	for _, m in structures:GetChildren() do
		task.defer(watch, m)
	end
	structures.ChildAdded:Connect(function(m)
		-- Parts can stream in a moment after the model itself.
		task.wait(0.3)
		watch(m)
		task.wait(1)
		watch(m)
		if watched[m :: Model] then
			refresh(m :: Model)
		end
	end)
	-- Joining or leaving a tribe (yours or a gate owner's) changes who may pass.
	player:GetAttributeChangedSignal("Tribe"):Connect(refreshAll)
	local function hookPlayer(p: Player)
		p:GetAttributeChangedSignal("Tribe"):Connect(refreshAll)
	end
	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end
	Players.PlayerAdded:Connect(function(p)
		hookPlayer(p)
		refreshAll()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshAll)
	end)
	-- A safety net: re-check every few seconds (streaming, late attributes).
	task.spawn(function()
		while true do
			task.wait(3)
			for _, m in structures:GetChildren() do
				watch(m)
			end
			refreshAll()
		end
	end)
end

return Gates
