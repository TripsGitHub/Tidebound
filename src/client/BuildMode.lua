-- While you hold a buildable: a see-through preview with a green (fits) or red (no)
-- outline. R rotates, [ and ] change a surface's size or a base's height, click places.
--
-- Snapping (all on the 20-stud build grid, one cell = one wall length):
-- * Walls and gates on a base or a surface snap onto its grid lines, turned to
--   whichever line you aim nearest, so a row of walls fills a side exactly and inner
--   walls meet the outer ones. Off a base they snap to the end of a wall you aim near:
--   straight on, or round the corner. Anywhere else they go where you aim.
-- * Surfaces (floors and roofs) snap to the grid of the base under them, sit on top
--   of walls you aim at (an upper floor or a roof), or go flush beside another surface.
-- * Bases show at the height they'll really go: on the highest ground under them, on
--   the sea, plus the lift you picked.
-- The preview runs the server's own "in the way" check, so red means the server will
-- say no too, and the build bar says why.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Structures = require(Shared.Structures)
local Remotes = require(Shared.Remotes)
local Pointer = require(script.Parent.Pointer)
local Anim = require(script.Parent.Anim)

local CELL = Structures.CELL
local player = Players.LocalPlayer
local BuildMode = {}

local ghost: Part? = nil
local outline: SelectionBox? = nil
local currentItem: string? = nil
local rotation = 0
local valid = false
local tiles = Structures.SURFACE_DEFAULT -- surfaces: cells a side ([ and ])
local lift = 0 -- bases: height steps ([ and ])
local status = ""

-- Called with (text, ok) whenever the build bar's status line should change.
BuildMode.onStatus = nil :: ((string, boolean) -> ())?

function BuildMode.current(): string?
	return currentItem
end

local function itemDef()
	local item = currentItem and Items[currentItem]
	return item, item and Structures[item.structure]
end

function BuildMode.setItem(itemId: string?)
	local item = itemId and Items[itemId]
	if item and item.kind == "placeable" then
		if currentItem == itemId and ghost then
			return
		end
		BuildMode.setItem(nil)
		currentItem = itemId
		local g = Instance.new("Part")
		g.Name = "BuildGhost"
		g.Anchored = true
		g.CanCollide = false
		g.CanQuery = false
		g.CanTouch = false
		g.Material = Enum.Material.SmoothPlastic
		g.Transparency = 0.65
		g.Size = Structures.sizeFor(item.structure, tiles)
		g.Parent = workspace.CurrentCamera
		local box = Instance.new("SelectionBox")
		box.Adornee = g
		box.LineThickness = 0.08
		box.Parent = g
		ghost, outline = g, box
	else
		currentItem = nil
		if ghost then
			ghost:Destroy()
		end
		ghost, outline = nil, nil
	end
end

function BuildMode.rotate()
	rotation = (rotation + 90) % 360
end

-- [ and ]: a surface's size, or a base's height.
function BuildMode.resize(step: number)
	local item = itemDef()
	if not item or not ghost then
		return
	end
	if Structures.isSurface(item.structure) then
		tiles = math.clamp(tiles + step, Structures.SURFACE_MIN, Structures.SURFACE_MAX)
		ghost.Size = Structures.sizeFor(item.structure, tiles)
	elseif Structures.isBase(item.structure) then
		lift = math.clamp(lift + step, 0, Structures.BASE_LIFT_MAX)
	end
end

-- What [ and ] do for the item in hand ("size", "height" or nil), for the build bar.
function BuildMode.resizeKind(): string?
	local item = itemDef()
	if item and Structures.isSurface(item.structure) then
		return "size"
	elseif item and Structures.isBase(item.structure) then
		return "height"
	end
	return nil
end

function BuildMode.tiles(): number
	return tiles
end

function BuildMode.tryPlace()
	if ghost and currentItem and valid then
		local bottom = ghost.Position - Vector3.new(0, ghost.Size.Y / 2, 0)
		local _, ry = ghost.CFrame:ToOrientation()
		Remotes.Place:FireServer(currentItem, bottom, math.deg(ry), tiles, lift)
		Anim.play(Players.LocalPlayer.Character, "place")
	end
end

-- Helpers ---------------------------------------------------------------------------

local function structuresFolder(): Instance?
	return workspace:FindFirstChild("Structures")
end

-- The build a part belongs to (a model directly in workspace.Structures).
local function buildOf(inst: Instance?): Model?
	local folder = structuresFolder()
	while inst and folder and inst.Parent and inst.Parent ~= folder do
		inst = inst.Parent
	end
	if inst and folder and inst.Parent == folder and inst:IsA("Model") then
		return inst
	end
	return nil
end

-- A build's core with only its turn (no tilt), at the core's centre.
local function flatFrame(core: BasePart): CFrame
	local _, ry = core.CFrame:ToOrientation()
	return CFrame.new(core.Position) * CFrame.Angles(0, ry, 0)
end

-- Nearest grid line / cell centre along one axis of a platform `half` wide.
local function lineNear(v: number, half: number): number
	local n = math.max(1, math.round(half * 2 / CELL))
	local k = math.clamp(math.round((v + half) / CELL), 0, n)
	return -half + k * CELL
end
local function centreNear(v: number, half: number, cells: number): number
	local n = math.max(1, math.round(half * 2 / CELL))
	if cells >= n then
		return 0
	end
	local k = math.clamp(math.round((v + half) / CELL - cells / 2), 0, n - cells)
	return -half + (k + cells / 2) * CELL
end

-- A base or surface under (or right beside) the point you aim at, to snap to.
local function platformAt(p: Vector3): (Model?, BasePart?)
	local folder = structuresFolder()
	local best, bestCore, bestD = nil, nil, math.huge
	for _, m in if folder then folder:GetChildren() else {} do
		local st = m:GetAttribute("StructureType")
		local core = m:IsA("Model") and m.PrimaryPart
		if st and core and (Structures.isBase(st) or Structures.isSurface(st)) then
			local rel = flatFrame(core):PointToObjectSpace(p)
			local top = core.Size.Y / 2
			if math.abs(rel.X) <= core.Size.X / 2 + 3 and math.abs(rel.Z) <= core.Size.Z / 2 + 3 and math.abs(rel.Y - top) < 3 then
				local d = math.abs(rel.Y - top) + Vector2.new(rel.X, rel.Z).Magnitude * 0.01
				if d < bestD then
					best, bestCore, bestD = m, core, d
				end
			end
		end
	end
	return best, bestCore
end

-- The ground under a base's footprint, the same way the server finds it.
local function groundUnder(cf: CFrame, size: Vector3, from: number, params: RaycastParams): (number?, boolean)
	local best: number? = nil
	local water = false
	for i = 0, 4 do
		for k = 0, 4 do
			local p = cf:PointToWorldSpace(Vector3.new((i / 4 - 0.5) * size.X, 0, (k / 4 - 0.5) * size.Z))
			local hit = workspace:Raycast(Vector3.new(p.X, from, p.Z), Vector3.new(0, -(from - Config.SeaLevel + 140), 0), params)
			if hit and hit.Material == Enum.Material.Water then
				water = true
			elseif hit then
				best = if best then math.max(best, hit.Position.Y) else hit.Position.Y
			end
		end
	end
	return best, water
end

local function hasBase(): boolean
	local folder = structuresFolder()
	for _, m in if folder then folder:GetChildren() else {} do
		local st = m:GetAttribute("StructureType")
		if st and Structures.isBase(st) and m:GetAttribute("OwnerId") == player.UserId then
			return true
		end
	end
	return false
end

-- Snapping --------------------------------------------------------------------------

-- Walls and gates: onto a base's (or surface's) grid lines, or onto the end of a
-- wall nearby. Returns the frame and whether it stands on a build, or nil.
local function snapWall(hitPos: Vector3, size: Vector3): (CFrame?, boolean)
	local platform, core = platformAt(hitPos)
	if platform and core then
		local f = flatFrame(core)
		local half = core.Size.X / 2
		local rel = f:PointToObjectSpace(hitPos)
		local top = core.Position.Y + core.Size.Y / 2
		local zl, xc = lineNear(rel.Z, half), centreNear(rel.X, half, 1)
		local xl, zc = lineNear(rel.X, half), centreNear(rel.Z, half, 1)
		local p, turn
		if math.abs(rel.Z - zl) <= math.abs(rel.X - xl) then
			p, turn = Vector3.new(xc, 0, zl), 0
		else
			p, turn = Vector3.new(xl, 0, zc), math.pi / 2
		end
		local w = f:PointToWorldSpace(p)
		local _, ry = f:ToOrientation()
		return CFrame.new(w.X, top + size.Y / 2, w.Z) * CFrame.Angles(0, ry + turn, 0), true
	end
	-- Off a base: snap to the end of a wall or gate you aim near.
	local folder = structuresFolder()
	local best, bestD = nil, 10
	for _, m in if folder then folder:GetChildren() else {} do
		local st = m:GetAttribute("StructureType")
		local sdef = st and Structures[st]
		local wcore = m:IsA("Model") and m.PrimaryPart
		if sdef and wcore and (sdef.wall or sdef.gate) and (wcore.Position - hitPos).Magnitude < 40 then
			local f = flatFrame(wcore)
			local rel = f:PointToObjectSpace(hitPos)
			local bottom = wcore.Position.Y - sdef.size.Y / 2
			if hitPos.Y > bottom - 4 and hitPos.Y < bottom + sdef.size.Y + 2 then
				local L = sdef.size.X
				local spots = {
					{ Vector3.new(L, 0, 0), 0 },
					{ Vector3.new(-L, 0, 0), 0 },
					{ Vector3.new(L / 2, 0, L / 2), math.pi / 2 },
					{ Vector3.new(L / 2, 0, -L / 2), math.pi / 2 },
					{ Vector3.new(-L / 2, 0, L / 2), math.pi / 2 },
					{ Vector3.new(-L / 2, 0, -L / 2), math.pi / 2 },
				}
				for _, s in spots do
					local d = (Vector3.new(rel.X, 0, rel.Z) - s[1]).Magnitude
					if d < bestD then
						local w = f:PointToWorldSpace(s[1])
						local _, ry = f:ToOrientation()
						best, bestD = CFrame.new(w.X, bottom + size.Y / 2, w.Z) * CFrame.Angles(0, ry + s[2], 0), d
					end
				end
			end
		end
	end
	if best then
		return best, true
	end
	return nil, false
end

-- Surfaces: on top of walls (an upper floor or a roof), on a base's grid, or flush
-- beside another surface. Returns the frame and whether it stands on a build, or nil.
local function snapSurface(hit: RaycastResult, size: Vector3, n: number): (CFrame?, boolean)
	local m = buildOf(hit.Instance)
	local st = m and m:GetAttribute("StructureType")
	local sdef = st and Structures[st]
	local core = m and m.PrimaryPart
	if sdef and core then
		local f = flatFrame(core)
		local _, ry = f:ToOrientation()
		local rel = f:PointToObjectSpace(hit.Position)
		local top = core.Position.Y + core.Size.Y / 2
		if (sdef.wall or sdef.gate) and hit.Position.Y > top - 1.6 then
			-- On top of a wall: the wall's own grid (its line is a cell edge, its ends
			-- are cell corners), on the side you aim at.
			local L = sdef.size.X
			local wallTop = core.Position.Y - sdef.size.Y / 2 + sdef.size.Y
			local sideZ = if math.abs(rel.Z) > 0.05 then math.sign(rel.Z) else (if f:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position).Z > 0 then -1 else 1)
			local x = -L / 2 + (math.round((rel.X + L / 2) / CELL - n / 2) + n / 2) * CELL
			local p = f:PointToWorldSpace(Vector3.new(x, 0, sideZ * n * CELL / 2))
			return CFrame.new(p.X, wallTop + size.Y / 2, p.Z) * CFrame.Angles(0, ry, 0), true
		elseif Structures.isBase(st) and hit.Position.Y > top - 0.6 then
			local half = core.Size.X / 2
			local p = f:PointToWorldSpace(Vector3.new(centreNear(rel.X, half, n), 0, centreNear(rel.Z, half, n)))
			return CFrame.new(p.X, top + size.Y / 2, p.Z) * CFrame.Angles(0, ry, 0), true
		elseif sdef.tile then
			-- Beside another surface, flush and at the same height, lined up with its grid.
			local half = core.Size.X / 2
			local bottom = core.Position.Y - core.Size.Y / 2
			local off
			if math.abs(rel.X) >= math.abs(rel.Z) then
				off = Vector3.new(math.sign(rel.X) * (half + n * CELL / 2), 0, -half + (math.round((rel.Z + half) / CELL - n / 2) + n / 2) * CELL)
			else
				off = Vector3.new(-half + (math.round((rel.X + half) / CELL - n / 2) + n / 2) * CELL, 0, math.sign(rel.Z) * (half + n * CELL / 2))
			end
			local p = f:PointToWorldSpace(off)
			return CFrame.new(p.X, bottom + size.Y / 2, p.Z) * CFrame.Angles(0, ry, 0), true
		end
	end
	-- Aimed at the ground on or beside a base: its grid.
	local platform, pcore = platformAt(hit.Position)
	if platform and pcore and Structures.isBase(platform:GetAttribute("StructureType")) then
		local f = flatFrame(pcore)
		local _, ry = f:ToOrientation()
		local rel = f:PointToObjectSpace(hit.Position)
		local half = pcore.Size.X / 2
		local top = pcore.Position.Y + pcore.Size.Y / 2
		local p = f:PointToWorldSpace(Vector3.new(centreNear(rel.X, half, n), 0, centreNear(rel.Z, half, n)))
		return CFrame.new(p.X, top + size.Y / 2, p.Z) * CFrame.Angles(0, ry, 0), true
	end
	return nil, false
end

local function setStatus(text: string, ok: boolean)
	if text ~= status then
		status = text
		if BuildMode.onStatus then
			BuildMode.onStatus(text, ok)
		end
	end
end

-- Every frame ----------------------------------------------------------------------

RunService.RenderStepped:Connect(function()
	if not ghost or not outline then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local exclude: { Instance } = { workspace.CurrentCamera }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	for _, name in { "Nodes", "Drops", "Animals" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(exclude, f)
		end
	end
	local hit = Pointer.cast(exclude, 120)
	if not hit then
		ghost.Transparency = 1
		outline.Visible = false
		valid = false
		setStatus("Aim at the ground", false)
		return
	end
	local item, def = itemDef()
	if not item or not def then
		return
	end
	local size = ghost.Size
	local isBase = Structures.isBase(item.structure)
	local wallLike = def.wall == true or def.gate == true
	local surface = def.tile == true
	local snapped = Structures.snap(hit.Position)
	local cf = CFrame.new(snapped.X, hit.Position.Y + size.Y / 2, snapped.Z) * CFrame.Angles(0, math.rad(rotation), 0)
	local onBuild = buildOf(hit.Instance) ~= nil
	local why: string? = nil

	if isBase then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = exclude
		local flat = CFrame.new(snapped.X, 0, snapped.Z) * CFrame.Angles(0, math.rad(rotation), 0)
		local ground, water = groundUnder(flat, size, hit.Position.Y + 40, params)
		local y = ground
		if water then
			y = math.max(y or -math.huge, Config.SeaLevel + 1.5)
		end
		if y then
			cf = CFrame.new(snapped.X, y + lift * Structures.BASE_LIFT_STEP + size.Y / 2, snapped.Z) * CFrame.Angles(0, math.rad(rotation), 0)
		else
			why = "Can't build there"
		end
		if hasBase() then
			why = "You already have a base: Retrieve it to move it"
		end
	elseif wallLike then
		local at, on = snapWall(hit.Position, size)
		if at then
			cf, onBuild = at, on
		end
	elseif surface then
		local at, on = snapSurface(hit, size, tiles)
		if at then
			cf, onBuild = at, on
		end
	elseif item.structure == "Ladder" and hit.Normal.Y < 0.5 then
		-- Aimed at a wall or a cliff: stand the ladder against it, facing out, feet on
		-- the ground below. (Snapping it to the grid like everything else pushed it
		-- half into the wall, and aiming high left it hanging; neither could be climbed.)
		local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
		n = if n.Magnitude > 0.05 then n.Unit else Vector3.zAxis
		local rot = Structures.snapRotation(math.deg(math.atan2(-n.X, -n.Z)))
		local facing = CFrame.Angles(0, math.rad(rot), 0)
		local out = -facing.LookVector
		if out:Dot(n) < 0 then
			out = -out
		end
		local at = hit.Position + out * 1.05
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = exclude
		local down = workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -60, 0), params)
		local y = if down then down.Position.Y else hit.Position.Y - size.Y / 2
		cf = CFrame.new(at.X, y + size.Y / 2, at.Z) * facing
		onBuild = down ~= nil and buildOf(down.Instance) ~= nil
	end

	ghost.CFrame = cf
	if not why and (ghost.Position - root.Position).Magnitude > Config.BuildRange + size.X / 2 then
		why = "Too far away"
	end
	if not why and not isBase and not onBuild and hit.Material == Enum.Material.Water then
		why = "Only a base can go on the water"
	end
	local spawnPoint = workspace:FindFirstChild("TideboundSpawn") :: BasePart?
	if not why and spawnPoint and (cf.Position - spawnPoint.Position).Magnitude < Config.SpawnNoBuildRadius then
		why = "Too close to the spawn"
	end
	if not why then
		local thing = Structures.blockedBy(cf, size, { structuresOnly = isBase or onBuild or surface, wallLike = wallLike, inset = if surface then 1.5 else nil })
		if thing then
			why = if isBase then "Too close to someone else's build" else Structures.blockedText(thing)
		end
	end
	valid = why == nil
	local color = if valid then Color3.fromRGB(90, 220, 90) else Color3.fromRGB(230, 70, 60)
	ghost.Transparency = 0.65
	ghost.Color = color
	outline.Visible = true
	outline.Color3 = color
	outline.SurfaceColor3 = color

	local info
	if surface then
		local cost = Structures.costFor(item.structure, tiles)
		info = size.X .. " x " .. size.Z .. " studs, uses " .. cost
	elseif isBase then
		info = if lift == 0 then "On the ground" else "Raised " .. lift * Structures.BASE_LIFT_STEP .. " studs on stilts"
	else
		info = ""
	end
	setStatus(if why then why else info, valid)
end)

return BuildMode
