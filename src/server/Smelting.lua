-- Smelting at campfires, the survival-tribe way: drop raw ore (or raw meat) into a
-- lit fire and it comes back out as bars (or cooked meat) one at a time. Drop logs,
-- sticks or leaves in to keep it burning. Different things cook side by side (gold
-- and silver in together both work at once). Every fire shows a bar for its fuel and
-- one for each thing in it: how far along the current piece is and how many are left.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Config = require(Shared.Config)
local Drops = require(script.Parent.Drops)

local Smelting = {}

-- What a fire turns things into, and how many seconds each piece takes.
Smelting.RECIPES = {
	silver_ore = { out = "silver_bar", time = 4 },
	gold_ore = { out = "gold_bar", time = 5 },
	sunstone = { out = "sunsteel_bar", time = 6 },
	raw_meat = { out = "cooked_meat", time = 3 },
	raw_fish = { out = "cooked_fish", time = 2.5 },
	mushroom = { out = "roast_mushroom", time = 2 },
	potato = { out = "baked_potato", time = 3 },
}
-- Seconds of burning each fuel adds.
Smelting.FUEL = { log = 40, stick = 12, leaves = 5, coconut = 8 }
local START_FUEL = 60 -- a freshly built fire
local MAX_FUEL = 600
local REACH = 6 -- how close to the fire a dropped item must land

type Line = { id: string, owners: { number }, progress: number, fill: Frame, text: TextLabel }
type Fire = { model: Model, core: BasePart, lines: { Line }, gui: BillboardGui, fuelFill: Frame, fuelText: TextLabel }
local fires: { [Model]: Fire } = {}

local function bar(parent: Instance, y: number, colour: Color3): (Frame, TextLabel)
	local back = Instance.new("Frame")
	back.Position = UDim2.new(0, 0, 0, y)
	back.Size = UDim2.new(1, 0, 0, 16)
	back.BackgroundColor3 = Color3.fromRGB(40, 28, 20)
	back.BackgroundTransparency = 0.15
	back.BorderSizePixel = 0
	back.Parent = parent
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(236, 214, 170)
	stroke.Thickness = 1.5
	stroke.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = colour
	fill.BorderSizePixel = 0
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.fromRGB(255, 248, 232)
	text.TextStrokeTransparency = 0.3
	text.Font = Enum.Font.GothamBold
	text.TextSize = 12
	text.ZIndex = 2
	text.Parent = back
	return fill, text
end

local function watch(model: Model)
	if fires[model] or model.Name ~= "Campfire" then
		return
	end
	local core = model:FindFirstChild("Core") :: BasePart?
	if not core then
		return
	end
	if model:GetAttribute("Fuel") == nil then
		model:SetAttribute("Fuel", START_FUEL)
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "FireBars"
	gui.Size = UDim2.fromOffset(150, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	gui.MaxDistance = 40
	gui.LightInfluence = 0
	gui.Parent = core
	local fuelFill, fuelText = bar(gui, 0, Color3.fromRGB(255, 150, 60))
	fires[model] = { model = model, core = core, lines = {}, gui = gui, fuelFill = fuelFill, fuelText = fuelText }
	model.Destroying:Connect(function()
		local f = fires[model]
		fires[model] = nil
		-- Anything still waiting in the fire comes back out raw.
		if f then
			for _, line in f.lines do
				Drops.spawn(line.id, #line.owners, core.Position + Vector3.new(0, 2, 0))
			end
		end
	end)
end

local function setLit(f: Fire, lit: boolean)
	for _, d in f.core:GetChildren() do
		if d:IsA("Fire") or d:IsA("PointLight") then
			d.Enabled = lit
		end
	end
end

local function step(f: Fire, dt: number)
	local fuel = f.model:GetAttribute("Fuel") or 0
	local pos = f.core.Position
	-- Pull in anything dropped into the fire.
	local folder = workspace:FindFirstChild("Drops")
	if folder then
		for _, drop in folder:GetChildren() do
			local id = drop:GetAttribute("ItemId")
			if id and drop:IsA("Model") and (drop:GetPivot().Position - pos).Magnitude < REACH then
				local amount = drop:GetAttribute("Amount") or 1
				if Smelting.FUEL[id] then
					fuel = math.min(MAX_FUEL, fuel + Smelting.FUEL[id] * amount)
					drop:Destroy()
				elseif Smelting.RECIPES[id] then
					local line: Line? = nil
					for _, l in f.lines do
						if l.id == id then
							line = l
						end
					end
					if not line then
						local fill, text = bar(f.gui, 0, Color3.fromRGB(236, 236, 240))
						line = { id = id, owners = {}, progress = 0, fill = fill, text = text }
						table.insert(f.lines, line :: Line)
					end
					local l = line :: any
					l.given = l.given or {}
					for _ = 1, amount do
						table.insert(l.owners, drop:GetAttribute("DroppedBy") or 0)
						-- Anti-dupe: the output stays settling while the input was (Drops.markGiven).
						table.insert(l.given, { drop:GetAttribute("GivenBy") or false, drop:GetAttribute("GivenAt") or 0 })
					end
					drop:Destroy()
				end
			end
		end
	end
	-- Burn: the fire goes down whether or not it's working, like a real fire.
	fuel = math.max(0, fuel - dt)
	if fuel > 0 then
		for i = #f.lines, 1, -1 do
			local line = f.lines[i]
			local r = Smelting.RECIPES[line.id]
			line.progress += dt / r.time
			if line.progress >= 1 then
				line.progress = 0
				local ownerId = table.remove(line.owners, 1)
				local given = (line :: any).given and table.remove((line :: any).given, 1)
				-- XP for smelting, more for rarer ore, to whoever dropped it in.
				local owner = ownerId and ownerId ~= 0 and game:GetService("Players"):GetPlayerByUserId(ownerId)
				local xp = Config.SmeltXp[line.id]
				if owner and xp then
					require(script.Parent.Progression).addXp(owner, xp)
					local Quests = require(script.Parent.Quests)
					Quests.record(owner, "smelt", line.id, 1)
				end
				local a = math.random() * math.pi * 2
				local out = Drops.spawn(r.out, 1, pos + Vector3.new(math.cos(a) * 3.5, 2, math.sin(a) * 3.5), Vector3.new(math.cos(a), 0.5, math.sin(a)))
				if out and given and given[1] then
					out:SetAttribute("GivenBy", given[1])
					out:SetAttribute("GivenAt", given[2])
				end
				if #line.owners == 0 then
					line.fill.Parent:Destroy()
					table.remove(f.lines, i)
				end
			end
		end
	end
	f.model:SetAttribute("Fuel", fuel)
	setLit(f, fuel > 0)

	-- The bars: fuel on top, then one per thing cooking.
	f.fuelFill.Size = UDim2.fromScale(math.clamp(fuel / 120, 0, 1), 1)
	f.fuelText.Text = if fuel > 0 then string.format("Fire  %ds", math.ceil(fuel)) else "Out: drop wood in"
	f.gui.Size = UDim2.fromOffset(170, 18 + 22 * #f.lines)
	f.gui.StudsOffsetWorldSpace = Vector3.new(0, 6 + 0.5 * #f.lines, 0)
	for i, line in f.lines do
		local back = line.fill.Parent :: Frame
		back.Position = UDim2.fromOffset(0, 22 * i)
		line.fill.Size = UDim2.fromScale(math.clamp(line.progress, 0, 1), 1)
		line.text.Text = string.format("%s  %d left", Items[Smelting.RECIPES[line.id].out].name, #line.owners)
	end
end

function Smelting.start()
	local function hookFolder(folder: Instance)
		for _, m in folder:GetChildren() do
			if m:IsA("Model") then
				watch(m)
			end
		end
		folder.ChildAdded:Connect(function(m)
			if m:IsA("Model") then
				task.defer(watch, m)
			end
		end)
	end
	task.spawn(function()
		hookFolder(workspace:WaitForChild("Structures"))
	end)
	task.spawn(function()
		while true do
			local dt = task.wait(0.25)
			for _, f in fires do
				step(f, dt)
			end
		end
	end)
end

return Smelting
