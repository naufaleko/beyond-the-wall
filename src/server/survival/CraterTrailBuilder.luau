--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CraterTravelConfig = require(Shared:WaitForChild("survival"):WaitForChild("CraterTravelConfig"))

type Bank = { Cut: number, Fill: number }
type Sample = { Position: Vector3, Bank: Bank }
type Column = { X: number, Z: number, Distance: number, HalfWidth: number, Height: number, Bank: Bank, IsOpenSide: boolean }
type ColumnMap = { [string]: Column }

local CraterTrailBuilder = {}

local HALF_WIDTH = CraterTravelConfig.TrailHalfWidth
local VOXEL = 4
local TILE_COLUMNS = 32
local REACH_STUDS = 24.0
local SAMPLES_PER_POINT = 8
-- The mountain is a hollow shell a few studs thick, so the rock around the road has to be filled in
local BACKING_DEPTH_STUDS = 20.0
-- Terrain draws its surface half a voxel above the height its occupancy describes
local SURFACE_OFFSET = VOXEL * 0.5
local LANTERN_SPACING_STUDS = 72.0
local ROAD_MATERIAL = Enum.Material.Ground
local FILL_MATERIAL = Enum.Material.Basalt
-- Rise per stud beside the road. The crater wall needs near-vertical cuts, the open slope gets soft banks
local SLOPE_BANK: Bank = { Cut = 1.6, Fill = 1.1 }
local WALL_BANK: Bank = { Cut = 10.0, Fill = 6.0 }
local CRATER_CENTER = Vector2.new(-220.0, -2610.0)

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { Workspace.Terrain }

local function terrainY(x: number, z: number): number?
	local hit = Workspace:Raycast(Vector3.new(x, 900.0, z), Vector3.new(0, -1600.0, 0), terrainOnly)
	return if hit then hit.Position.Y else nil
end

local function catmullRom(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: number): Vector3
	return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t)
end

local function samplePath(): { Sample }
	local points: { Vector3 } = {}
	table.move(CraterTravelConfig.HairpinPoints, 1, #CraterTravelConfig.HairpinPoints, 1, points)
	local hairpinCount = #points
	table.move(CraterTravelConfig.SpiralPoints, 1, #CraterTravelConfig.SpiralPoints, hairpinCount + 1, points)

	local samples: { Sample } = {}
	for i = 1, #points - 1 do
		local before = points[math.max(i - 1, 1)]
		local after = points[math.min(i + 2, #points)]
		local bank = if i <= hairpinCount then SLOPE_BANK else WALL_BANK
		for k = 0, SAMPLES_PER_POINT - 1 do
			table.insert(samples, {
				Position = catmullRom(before, points[i], points[i + 1], after, k / SAMPLES_PER_POINT),
				Bank = bank,
			})
		end
	end
	table.insert(samples, { Position = points[#points], Bank = WALL_BANK })
	return samples
end

-- True when the place was saved with the trail already carved
local function isCarved(): boolean
	local points = CraterTravelConfig.SpiralPoints
	for _, index in { 12, 30, 50 } do
		local p = points[index]
		local y = terrainY(p.X, p.Z)
		if not y or math.abs(y - p.Y) > 2.5 then
			return false
		end
	end
	return true
end

-- Records the closest road segment for every terrain column around it
local function markSegment(columns: ColumnMap, a: Vector3, b: Vector3, halfWidth: number, bank: Bank)
	local reach = halfWidth + REACH_STUDS
	local flatA, flatB = Vector2.new(a.X, a.Z), Vector2.new(b.X, b.Z)
	local delta = flatB - flatA
	local lengthSq = delta:Dot(delta)
	for ix = math.floor((math.min(a.X, b.X) - reach) / VOXEL), math.floor((math.max(a.X, b.X) + reach) / VOXEL) do
		for iz = math.floor((math.min(a.Z, b.Z) - reach) / VOXEL), math.floor((math.max(a.Z, b.Z) + reach) / VOXEL) do
			local center = Vector2.new((ix + 0.5) * VOXEL, (iz + 0.5) * VOXEL)
			local t = if lengthSq > 0 then math.clamp((center - flatA):Dot(delta) / lengthSq, 0.0, 1.0) else 0.0
			local nearest = flatA + delta * t
			local distance = (center - nearest).Magnitude
			if distance > reach then
				continue
			end
			local key = ix .. "," .. iz
			local known = columns[key]
			if not known or distance - halfWidth < known.Distance - known.HalfWidth then
				columns[key] = {
					X = ix,
					Z = iz,
					Distance = distance,
					HalfWidth = halfWidth,
					Height = a.Y + (b.Y - a.Y) * t,
					Bank = bank,
					IsOpenSide = bank == WALL_BANK
						and (center - CRATER_CENTER).Magnitude < (nearest - CRATER_CENTER).Magnitude,
				}
			end
		end
	end
end

local function carve(columns: ColumnMap)
	type Edit = { Column: Column, From: number, To: number, IsRoad: boolean }
	local tiles: { [string]: { Edit } } = {}
	local counter = 0
	-- Reads every height before the first write, so neighbouring tiles do not affect each other
	for _, column in columns do
		counter += 1
		if counter % 1500 == 0 then
			task.wait()
		end
		local from = terrainY((column.X + 0.5) * VOXEL, (column.Z + 0.5) * VOXEL)
		if not from then
			continue
		end
		local beside = math.max(column.Distance - column.HalfWidth, 0.0)
		-- No rock may stay between the road and the crater, or the road turns into a trench
		local cut = if column.IsOpenSide then 0.0 else column.Bank.Cut
		local to = math.clamp(from, column.Height - beside * column.Bank.Fill, column.Height + beside * cut)
		local isRoad = beside <= 0.0
		if isRoad or to > column.Height - BACKING_DEPTH_STUDS then
			local key = math.floor(column.X / TILE_COLUMNS) .. "," .. math.floor(column.Z / TILE_COLUMNS)
			local tile = tiles[key]
			if not tile then
				tile = {}
				tiles[key] = tile
			end
			table.insert(tile, { Column = column, From = from, To = to, IsRoad = isRoad })
		end
	end

	local terrain = Workspace.Terrain
	for _, tile in tiles do
		local minX, minZ, maxX, maxZ = math.huge, math.huge, -math.huge, -math.huge
		local low, high = math.huge, -math.huge
		for _, edit in tile do
			minX, maxX = math.min(minX, edit.Column.X), math.max(maxX, edit.Column.X)
			minZ, maxZ = math.min(minZ, edit.Column.Z), math.max(maxZ, edit.Column.Z)
			low = math.min(low, edit.From, edit.To, edit.Column.Height - BACKING_DEPTH_STUDS)
			high = math.max(high, edit.From, edit.To)
		end
		local minY = math.floor((low - 12.0) / VOXEL)
		local maxY = math.ceil((high + 12.0) / VOXEL)
		local region = Region3.new(
			Vector3.new(minX, minY, minZ) * VOXEL,
			Vector3.new(maxX + 1, maxY, maxZ + 1) * VOXEL
		)
		local materials, occupancies = terrain:ReadVoxels(region, VOXEL)
		for _, edit in tile do
			local x = edit.Column.X - minX + 1
			local z = edit.Column.Z - minZ + 1
			for y = 1, maxY - minY do
				local bottom = (minY + y - 1) * VOXEL
				local target = math.clamp((edit.To - SURFACE_OFFSET - bottom) / VOXEL, 0.0, 1.0)
				local occupancy = occupancies[x][y][z]
				local material = materials[x][y][z]
				if edit.IsRoad then
					-- Also closes small holes under the road
					occupancy = if bottom > edit.To - 10.0 then target else occupancy
				elseif edit.To < edit.From - 0.05 then
					occupancy = math.min(occupancy, target)
				elseif edit.To > edit.From + 0.05 then
					occupancy = math.max(occupancy, target)
				end
				if target >= 1.0 and bottom + VOXEL * 2 < edit.To and bottom > edit.Column.Height - BACKING_DEPTH_STUDS then
					occupancy = 1.0
				end
				if occupancy < 0.004 then
					occupancy = 0.0
					material = Enum.Material.Air
				-- A thin top voxel shows the material of the voxel below it, so both get painted
				elseif edit.IsRoad and bottom > edit.To - 11.0 then
					material = ROAD_MATERIAL
				elseif material == Enum.Material.Air then
					material = FILL_MATERIAL
				end
				occupancies[x][y][z] = occupancy
				materials[x][y][z] = material
			end
		end
		terrain:WriteVoxels(region, VOXEL, materials, occupancies)
		task.wait()
	end
end

local function buildLanterns(samples: { Sample })
	local model = Instance.new("Model")
	model.Name = "CraterTrailLanterns"
	local travelled = LANTERN_SPACING_STUDS
	for i = 2, #samples - 1 do
		local p = samples[i].Position
		travelled += (p - samples[i - 1].Position).Magnitude
		if travelled < LANTERN_SPACING_STUDS then
			continue
		end
		travelled = 0.0
		local tangent = samples[i + 1].Position - samples[i - 1].Position
		local side = Vector3.new(-tangent.Z, 0.0, tangent.X).Unit
		-- Lanterns mark the open edge, which is the side where the ground drops
		local leftY = terrainY(p.X + side.X * 13.0, p.Z + side.Z * 13.0) or p.Y
		local rightY = terrainY(p.X - side.X * 13.0, p.Z - side.Z * 13.0) or p.Y
		if rightY < leftY then
			side = -side
		end
		local base = p + side * (HALF_WIDTH - 1.0)
		local y = terrainY(base.X, base.Z) or p.Y

		local post = Instance.new("Part")
		post.Name = "LanternPost"
		post.Size = Vector3.new(0.4, 5.0, 0.4)
		post.CFrame = CFrame.new(base.X, y + 2.0, base.Z)
		post.Color = Color3.fromRGB(46, 42, 40)
		post.Material = Enum.Material.Metal
		post.Anchored = true
		post.Parent = model

		local lamp = Instance.new("Part")
		lamp.Name = "LanternLamp"
		lamp.Size = Vector3.new(0.8, 0.8, 0.8)
		lamp.CFrame = CFrame.new(base.X, y + 4.8, base.Z)
		lamp.Color = Color3.fromRGB(255, 176, 84)
		lamp.Material = Enum.Material.Neon
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.CastShadow = false
		lamp.Parent = model

		local light = Instance.new("PointLight")
		light.Color = lamp.Color
		light.Range = 20
		light.Brightness = 1.4
		light.Shadows = false
		light.Parent = lamp
	end
	model.Parent = Workspace
end

function CraterTrailBuilder.EnsureBuilt()
	local samples = samplePath()
	if not isCarved() then
		local columns: ColumnMap = {}
		for i = 1, #samples - 1 do
			markSegment(columns, samples[i].Position, samples[i + 1].Position, HALF_WIDTH, samples[i].Bank)
			if i % 60 == 0 then
				task.wait()
			end
		end
		local portalXZ = CraterTravelConfig.PortalXZ
		local portalY = terrainY(portalXZ.X, portalXZ.Y)
		if portalY then
			local portal = Vector3.new(portalXZ.X, portalY, portalXZ.Y)
			markSegment(columns, portal, portal, CraterTravelConfig.PortalRadius + 2.0, SLOPE_BANK)
		end
		carve(columns)
	end
	buildLanterns(samples)
end

return CraterTrailBuilder
