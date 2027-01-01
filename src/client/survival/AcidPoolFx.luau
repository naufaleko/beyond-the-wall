--!strict
-- Client-only toxic liquid that drapes over the ground: the surface is raycast on
-- a polar grid, then skinned with triangles (two WedgeParts each).
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local MonsterConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival"):WaitForChild("MonsterConfig"))

local RING_AT = { 0.22, 0.44, 0.66, 0.87, 1.0 } -- thin last band = dark wet rim
local SECTORS = 24
local STEP_UP, MAX_DROP = 3, 5
local LIFT = 0.1
local BODY = Color3.fromRGB(92, 200, 30)
local RIM = Color3.fromRGB(42, 88, 20)

local rng = Random.new()

local AcidPoolFx = {}

local function rayParams(): RaycastParams
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local monsters = Workspace:FindFirstChild(MonsterConfig.FolderName)
	if monsters then
		table.insert(ignore, monsters)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return params
end

local function wedge(parent: Instance, color: Color3, size: Vector3, cf: CFrame): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Material = Enum.Material.SmoothPlastic
	w.Reflectance = 0.18
	w.Transparency = 1
	w.Color = color
	w.Size = size
	w.CFrame = cf
	w.Parent = parent
	return w
end

local function triangle(parent: Instance, color: Color3, a: Vector3, b: Vector3, c: Vector3): { WedgePart }
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Cross(ac).Magnitude < 0.1 then
		return {} -- collapsed against a wall or ledge
	end
	-- make BC the longest edge
	if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then
		a, c = c, a
	elseif ac:Dot(ac) > bc:Dot(bc) then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	return {
		wedge(parent, color, Vector3.new(0.05, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back)),
		wedge(parent, color, Vector3.new(0.05, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back)),
	}
end

-- What to skip, or nil when the hit is static world geometry
local function movable(part: BasePart): Instance?
	if part:IsA("Terrain") then
		return nil
	end
	local creature: Instance? = nil
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("AnimationController") then
			creature = model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	if creature then
		return creature
	end
	local root = part.AssemblyRootPart
	return if root and not root.Anchored then part else nil
end

-- Raycast that passes through monsters, NPCs and loose parts
local function cast(params: RaycastParams, from: Vector3, dir: Vector3): RaycastResult?
	for _ = 1, 16 do
		local hit = Workspace:Raycast(from, dir, params)
		if not hit then
			return nil
		end
		local skip = movable(hit.Instance)
		if not skip then
			return hit
		end
		params:AddToFilter(skip)
	end
	return nil
end

-- Only big static surfaces stop the liquid; poles and crates just sit in it
local function isWall(part: BasePart): boolean
	if part:IsA("Terrain") then
		return true
	end
	local size = part.Size
	local middle = size.X + size.Y + size.Z - math.max(size.X, size.Y, size.Z) - math.min(size.X, size.Y, size.Z)
	return middle >= 6
end

-- Walk outward from the center so the liquid follows slopes and stops at walls and cliffs
local function spoke(params: RaycastParams, center: Vector3, angle: number, reach: number, rings: { number }): { Vector3 }
	local out: { Vector3 } = {}
	local ground = center
	local lifted = center + Vector3.new(0, LIFT, 0)
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local blocked = false
	for r, frac in rings do
		if not blocked then
			local flat = center + dir * (reach * frac)
			local from = ground + Vector3.new(0, STEP_UP, 0)
			local wall = cast(params, from, Vector3.new(flat.X - from.X, 0, flat.Z - from.Z))
			if wall and wall.Normal.Y < 0.35 and isWall(wall.Instance) then
				flat = wall.Position - dir * 0.15
				blocked = true
			end
			local hit = cast(params, Vector3.new(flat.X, from.Y, flat.Z), Vector3.new(0, -(STEP_UP + MAX_DROP), 0))
			if hit then
				ground = hit.Position
				lifted = ground + hit.Normal * LIFT
			else
				blocked = true
			end
		end
		out[r] = lifted
	end
	return out
end

-- Smooth animated liquid: one EditableMesh with per-vertex color and alpha
local MESH_RINGS = { 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.88, 0.94, 1.0 }
local MESH_SEGMENTS = 40
local DEEP = Color3.fromRGB(14, 52, 6)
local TOXIC = Color3.fromRGB(86, 204, 16)
local HOT = Color3.fromRGB(214, 255, 66)
local FOAM = Color3.fromRGB(176, 232, 84)
local STAIN = Color3.fromRGB(20, 34, 10)

local function buildLiquid(folder: Instance, params: RaycastParams, center: Vector3, seed: number, radius: number, sec: number): () -> Vector3
	local mesh: any = AssetService:CreateEditableMesh()
	assert(mesh, "EditableMesh memory full")
	local verts: { any } = {}
	local function vertex(target: Vector3, f: number, ring: number)
		local v = { id = mesh:AddVertex(target), color = mesh:AddColor(TOXIC, 1), target = target, f = f, ring = ring }
		table.insert(verts, v)
		return v
	end
	local function face(a, b, c)
		mesh:SetFaceColors(mesh:AddTriangle(a.id, b.id, c.id), { a.color, b.color, c.color })
	end

	local middle = vertex(Vector3.new(0, 0.26, 0), 0, 0)
	local spokes = {}
	for s = 1, MESH_SEGMENTS do
		local angle = s / MESH_SEGMENTS * math.pi * 2
		local cx, cz = math.cos(angle), math.sin(angle)
		local n = math.noise(cx * 1.7 + seed, cz * 1.7, seed) * 0.45 + math.noise(cx * 5, cz * 5 + seed, seed) * 0.2
		local points = spoke(params, center, angle, radius * math.clamp(0.85 + n, 0.6, 1.05), MESH_RINGS)
		spokes[s] = {}
		for r, f in MESH_RINGS do
			-- thick in the middle, thin at the edge
			spokes[s][r] = vertex(points[r] - center + Vector3.new(0, 0.16 * (1 - f ^ 4) - 0.06, 0), f, r)
		end
	end
	for s = 1, MESH_SEGMENTS do
		local here, nextS = spokes[s], spokes[s % MESH_SEGMENTS + 1]
		face(middle, nextS[1], here[1])
		for r = 2, #MESH_RINGS do
			face(here[r - 1], nextS[r], here[r])
			face(here[r - 1], nextS[r - 1], nextS[r])
		end
	end

	local offset = mesh:GetCenter()
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
	part.Name = "AcidLiquid"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.DoubleSided = true
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = 0.2
	part.Transparency = 0.02
	part.Color = Color3.new(1, 1, 1)
	part.CFrame = CFrame.new(center + offset)
	part.Parent = folder

	local ripples: { { x: number, z: number, t: number } } = {}
	local born = os.clock()
	local function draw(now: number)
		local age = now - born
		local spread = 1 - (1 - math.min(age / 0.45, 1)) ^ 3
		local dry = math.clamp((age - (sec - 1.5)) / 1.5, 0, 1)
		for _, v in verts do
			local x, z = v.target.X, v.target.Z
			-- warped noise gives slow swirls with bright veins
			local wx = x * 0.28 + math.noise(x * 0.2, z * 0.2, now * 0.25) * 1.6
			local wz = z * 0.28 + math.noise(z * 0.2, x * 0.2, now * 0.25 + 7) * 1.6
			local color = DEEP:Lerp(TOXIC, math.clamp(0.55 + math.noise(wx + seed, wz, now * 0.18) * 1.4, 0, 1))
			local vein = math.clamp(1 - math.abs(math.noise(wx * 1.7, wz * 1.7 + seed, now * 0.3)) * 6, 0, 1)
			color = color:Lerp(HOT, vein * 0.85)
			local wave = math.sin(x * 1.3 + now * 2.2) * math.cos(z * 1.1 - now * 1.7) * 0.035
			for _, rip in ripples do
				local t = now - rip.t
				if t > 0 and t < 0.9 then
					local d = math.sqrt((x - rip.x) ^ 2 + (z - rip.z) ^ 2) - t * 3.5
					if math.abs(d) < 0.8 then
						local k = math.cos(d * 4) * (1 - t / 0.9) * (1 - math.abs(d) / 0.8)
						wave += k * 0.16
						color = color:Lerp(HOT, math.max(k, 0))
					end
				end
			end
			local alpha = 0.94
			if v.ring == #MESH_RINGS then
				color, alpha, wave = STAIN, 0.35, 0
			elseif v.ring == #MESH_RINGS - 1 then
				color = color:Lerp(FOAM, 0.75)
			end
			mesh:SetPosition(v.id, Vector3.new(x * spread, v.target.Y + wave, z * spread))
			mesh:SetColor(v.color, color)
			mesh:SetColorAlpha(v.color, alpha * math.clamp(1 - dry * 1.8 + (1 - v.f) * 0.8, 0, 1))
		end
	end

	draw(born)
	local acc = 0
	local conn = RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= 1 / 20 then
			acc = 0
			draw(os.clock())
		end
	end)
	folder.Destroying:Once(function()
		conn:Disconnect()
		mesh:Destroy()
	end)

	-- each sample also schedules a ripple for when the bubble there pops
	return function(): Vector3
		local v
		repeat
			v = verts[rng:NextInteger(1, #verts)]
		until v.f <= 0.8
		table.insert(ripples, { x = v.target.X, z = v.target.Z, t = os.clock() + 0.5 })
		if #ripples > 6 then
			table.remove(ripples, 1)
		end
		return center + v.target
	end
end

-- Builds the pool inside `folder`; returns a sampler for random points on the liquid
function AcidPoolFx.spawn(folder: Instance, pos: Vector3, radius: number, sec: number): () -> Vector3
	local params = rayParams()
	local hit = cast(params, pos + Vector3.new(0, 2, 0), Vector3.new(0, -30, 0))
	local center = if hit then hit.Position else pos

	local seed = rng:NextNumber(0, 100)
	local ok, result = pcall(buildLiquid, folder, params, center, seed, radius, sec)
	if ok then
		return result
	end
	warn("[AcidPoolFx] EditableMesh failed, using fallback effect: " .. tostring(result))
	local spokes: { { Vector3 } } = {}
	for s = 1, SECTORS do
		local angle = s / SECTORS * math.pi * 2
		-- noise sampled on a circle so the outline is irregular but closes cleanly
		local n = math.noise(math.cos(angle) * 1.7 + seed, math.sin(angle) * 1.7, seed)
		spokes[s] = spoke(params, center, angle, radius * math.clamp(0.85 + n * 0.45, 0.6, 1.05), RING_AT)
	end

	local faces: { { Vector3 } } = {}
	local top = center + Vector3.new(0, LIFT, 0)
	for r = 1, #RING_AT do
		local parts: { WedgePart } = {}
		local color = if r == #RING_AT then RIM else BODY
		local function add(a: Vector3, b: Vector3, c: Vector3)
			local made = triangle(folder, color, a, b, c)
			if #made > 0 then
				table.insert(faces, { a, b, c })
				table.move(made, 1, #made, #parts + 1, parts)
			end
		end
		for s = 1, SECTORS do
			local here, nextS = spokes[s], spokes[s % SECTORS + 1]
			if r == 1 then
				add(top, here[1], nextS[1])
			else
				add(here[r - 1], here[r], nextS[r])
				add(here[r - 1], nextS[r], nextS[r - 1])
			end
		end
		-- spread outward on impact, then dry up from the edge inward
		local function fade(delaySec: number, duration: number, goal: number)
			task.delay(delaySec, function()
				for _, p in parts do
					TweenService:Create(p, TweenInfo.new(duration), { Transparency = goal }):Play()
				end
			end)
		end
		fade((r - 1) * 0.06, 0.15, 0.08)
		fade(math.max(0.5, sec - 1.5) + (#RING_AT - r) * 0.25, 0.5, 1)
	end

	return function(): Vector3
		if #faces == 0 then
			return top
		end
		local f = faces[rng:NextInteger(1, #faces)]
		local u, v = rng:NextNumber(), rng:NextNumber()
		if u + v > 1 then
			u, v = 1 - u, 1 - v
		end
		return f[1] + (f[2] - f[1]) * u + (f[3] - f[1]) * v
	end
end

return AcidPoolFx
