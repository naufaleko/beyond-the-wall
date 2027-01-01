--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local ForestBiomeConfig = require(SurvivalShared:WaitForChild("ForestBiomeConfig"))
local HighwaySplineData = require(SurvivalShared:WaitForChild("HighwaySplineData"))
local JakartaRoadNetworkData = require(SurvivalShared:WaitForChild("JakartaRoadNetworkData"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local JakartaCityLayout = require(script.Parent:WaitForChild("JakartaCityLayout"))

type WeightedAssetSpec = ForestBiomeConfig.WeightedAssetSpec
type Segment2D = {
	AX: number,
	AZ: number,
	BX: number,
	BZ: number,
	ClearanceSq: number,
}
type Circle2D = {
	X: number,
	Z: number,
	RadiusSq: number,
}

local ProceduralForestService = {}

local FOREST_FOLDER_NAME = "ProceduralForest"
local HIDDEN_STASH_NAME = "__EditorHiddenForest"
local VERSION_ATTR = "ProceduralForestVersion"
local GRID_CELL_SIZE = 128.0
local YIELD_EVERY_SPAWNS = 48

local spatialSegments: { [number]: { Segment2D } }? = nil
local spatialCircles: { [number]: { Circle2D } }? = nil
local buildingInProgress = false

local function cellKey(cx: number, cz: number): number
	return (cx + 1024) * 2048 + (cz + 1024)
end

local function insertSegment(grid: { [number]: { Segment2D } }, ax: number, az: number, bx: number, bz: number, clearance: number)
	local seg: Segment2D = {
		AX = ax,
		AZ = az,
		BX = bx,
		BZ = bz,
		ClearanceSq = clearance * clearance,
	}
	local minCX = math.floor((math.min(ax, bx) - clearance) / GRID_CELL_SIZE)
	local maxCX = math.floor((math.max(ax, bx) + clearance) / GRID_CELL_SIZE)
	local minCZ = math.floor((math.min(az, bz) - clearance) / GRID_CELL_SIZE)
	local maxCZ = math.floor((math.max(az, bz) + clearance) / GRID_CELL_SIZE)
	for cx = minCX, maxCX do
		for cz = minCZ, maxCZ do
			local k = cellKey(cx, cz)
			local bucket = grid[k]
			if not bucket then
				bucket = {}
				grid[k] = bucket
			end
			table.insert(bucket, seg)
		end
	end
end

local function insertCircle(grid: { [number]: { Circle2D } }, x: number, z: number, radius: number)
	local circle: Circle2D = {
		X = x,
		Z = z,
		RadiusSq = radius * radius,
	}
	local minCX = math.floor((x - radius) / GRID_CELL_SIZE)
	local maxCX = math.floor((x + radius) / GRID_CELL_SIZE)
	local minCZ = math.floor((z - radius) / GRID_CELL_SIZE)
	local maxCZ = math.floor((z + radius) / GRID_CELL_SIZE)
	for cx = minCX, maxCX do
		for cz = minCZ, maxCZ do
			local k = cellKey(cx, cz)
			local bucket = grid[k]
			if not bucket then
				bucket = {}
				grid[k] = bucket
			end
			table.insert(bucket, circle)
		end
	end
end

local function ensureSpatialExclusionIndex()
	if spatialSegments and spatialCircles then
		return
	end
	local segGrid: { [number]: { Segment2D } } = {}
	local cirGrid: { [number]: { Circle2D } } = {}

	for _, road in JakartaRoadNetworkData.Roads do
		local halfW = (road.WidthStuds or 16.0) * 0.5 + 15.0
		local pts = road.Points
		for i = 1, #pts - 1 do
			local a = pts[i]
			local b = pts[i + 1]
			insertSegment(segGrid, a.X, a.Y, b.X, b.Y, halfW)
		end
	end

	for _, rail in JakartaRoadNetworkData.Railways do
		local pts = rail.Points
		for i = 1, #pts - 1 do
			local a = pts[i]
			local b = pts[i + 1]
			insertSegment(segGrid, a.X, a.Y, b.X, b.Y, 18.0)
		end
	end

	for _, toll in JakartaRoadNetworkData.TollwaySegments do
		insertSegment(segGrid, toll.A.X, toll.A.Y, toll.B.X, toll.B.Y, 40.0)
	end

	for _, seg in HighwaySplineData.Segments do
		insertCircle(cirGrid, seg.Pos.X, seg.Pos.Z, 42.0)
	end

	for _, s in JakartaCityLayout.Structures do
		local rad = if string.find(s.Key, "Tower", 1, true)
			then 42.0
			elseif string.find(s.Key, "MidOffice", 1, true) then 34.0
			elseif string.find(s.Key, "Tropical", 1, true) then 14.0
			else 26.0
		insertCircle(cirGrid, s.Pos.X, s.Pos.Z, rad)
	end

	for _, b in JakartaCityLayout.Bridges do
		insertCircle(cirGrid, b.Pos.X, b.Pos.Z, 52.0)
	end

	spatialSegments = segGrid
	spatialCircles = cirGrid
end

local function distToSegmentSq(px: number, pz: number, s: Segment2D): number
	local dx = s.BX - s.AX
	local dz = s.BZ - s.AZ
	local lsq = dx * dx + dz * dz
	if lsq < 1e-6 then
		local rx = px - s.AX
		local rz = pz - s.AZ
		return rx * rx + rz * rz
	end
	local t = math.clamp(((px - s.AX) * dx + (pz - s.AZ) * dz) / lsq, 0.0, 1.0)
	local rx = px - (s.AX + t * dx)
	local rz = pz - (s.AZ + t * dz)
	return rx * rx + rz * rz
end

local function isBlockedByInfrastructure(x: number, z: number, extraMargin: number): boolean
	local segGrid = spatialSegments
	local cirGrid = spatialCircles
	if not segGrid or not cirGrid then
		return false
	end
	local k = cellKey(math.floor(x / GRID_CELL_SIZE), math.floor(z / GRID_CELL_SIZE))
	local segs = segGrid[k]
	if segs then
		for _, s in segs do
			local limitSq = if extraMargin > 0
				then (math.sqrt(s.ClearanceSq) + extraMargin) ^ 2
				else s.ClearanceSq
			if distToSegmentSq(x, z, s) < limitSq then
				return true
			end
		end
	end
	local circles = cirGrid[k]
	if circles then
		for _, c in circles do
			local limitSq = if extraMargin > 0
				then (math.sqrt(c.RadiusSq) + extraMargin) ^ 2
				else c.RadiusSq
			local dx = x - c.X
			local dz = z - c.Z
			if (dx * dx + dz * dz) < limitSq then
				return true
			end
		end
	end
	return false
end

local function resolveTemplate(packRoot: Instance, spec: WeightedAssetSpec): Model?
	local folder = packRoot:FindFirstChild(spec.Folder)
	if not folder then
		return nil
	end
	local tmpl = folder:FindFirstChild(spec.Name)
	if tmpl and tmpl:IsA("Model") then
		return tmpl
	end
	return nil
end

local function configureSpawnedProp(clone: Model, kind: "Tree" | "Rock" | "Log")
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanTouch = false
			desc.Massless = false
			if kind == "Tree" then
				local lowName = string.lower(desc.Name)
				local isLeaf = string.find(lowName, "leaf", 1, true) ~= nil
					or string.find(lowName, "leaves", 1, true) ~= nil
					or string.find(lowName, "daun", 1, true) ~= nil
					or string.find(lowName, "foliage", 1, true) ~= nil
					or string.find(lowName, "canopy", 1, true) ~= nil
					or lowName == "batang" -- Broadleaf NewPohonPart2 uses Box fidelity (60x58x60) which creates invisible walls
					or desc.Material == Enum.Material.Grass
					or desc.Material == Enum.Material.LeafyGrass
				-- Keep canopy non-collidable so camera, projectiles, and characters never snag on high branches
				desc.CanCollide = not isLeaf
				desc.CanQuery = not isLeaf
				desc.CastShadow = true
			elseif kind == "Rock" then
				desc.CanCollide = true
				desc.CanQuery = true
				desc.CastShadow = (desc.Size.Magnitude >= 10.0)
			else
				desc.CanCollide = true
				desc.CanQuery = true
				desc.CastShadow = true
			end
		end
	end
end

local function buildTiltCFrame(pos: Vector3, normal: Vector3, yawRad: number, normalBlend: number): CFrame
	if normalBlend <= 0.001 then
		return CFrame.new(pos) * CFrame.Angles(0, yawRad, 0)
	end
	local blendedUp = Vector3.yAxis:Lerp(normal.Unit, normalBlend).Unit
	local rawForward = Vector3.new(math.sin(yawRad), 0, math.cos(yawRad))
	local right = rawForward:Cross(blendedUp)
	if right.Magnitude < 1e-4 then
		right = Vector3.xAxis
	else
		right = right.Unit
	end
	-- Right-handed basis: right x up = back (+Z), guaranteeing det = +1.0
	local back = right:Cross(blendedUp).Unit
	return CFrame.fromMatrix(pos, right, blendedUp, back)
end

local function clearExistingForestFolders(worldAreasRoot: Folder)
	for _, areaName in ZoneConfig.AreaFolderOrder do
		local areaFolder = worldAreasRoot:FindFirstChild(areaName)
		if areaFolder then
			local oldForest = areaFolder:FindFirstChild(FOREST_FOLDER_NAME)
			if oldForest then
				oldForest:Destroy()
			end
		end
	end
	local rootOld = worldAreasRoot:FindFirstChild(FOREST_FOLDER_NAME)
	if rootOld then
		rootOld:Destroy()
	end
end

local function populateForestBody(worldAreasRoot: Folder)
	if Workspace.Terrain:CountCells() <= 1000 then
		warn("[ProceduralForestService] Terrain is not populated yet; forest generation skipped.")
		return
	end

	local packRoot = ReplicatedStorage:FindFirstChild(ForestBiomeConfig.PackFolderName)
	if not packRoot then
		warn(string.format("[ProceduralForestService] Missing ReplicatedStorage.%s.", ForestBiomeConfig.PackFolderName))
		return
	end

	ensureSpatialExclusionIndex()
	clearExistingForestFolders(worldAreasRoot)

	local areaForestFolders: { [string]: Folder } = {}
	for _, areaName in ZoneConfig.AreaFolderOrder do
		local areaFolder = ZoneConfig.EnsureAreaFolder(Workspace, areaName)
		local forestFolder = Instance.new("Folder")
		forestFolder.Name = FOREST_FOLDER_NAME
		forestFolder.Parent = areaFolder
		areaForestFolders[areaName] = forestFolder
	end

	local chunkModels: { [string]: Model } = {}
	local function getOrCreateChunkModel(worldPos: Vector3): Model
		local areaName = ZoneConfig.ResolveAreaFolderForPosition(worldPos)
		local cx = math.floor(worldPos.X / ForestBiomeConfig.ServerChunkSize)
		local cz = math.floor(worldPos.Z / ForestBiomeConfig.ServerChunkSize)
		local key = string.format("%s_%d_%d", areaName, cx, cz)
		local existing = chunkModels[key]
		if existing then
			return existing
		end
		local chunkModel = Instance.new("Model")
		chunkModel.Name = string.format("ForestChunk_%d_%d", cx, cz)
		chunkModel.Parent = areaForestFolders[areaName] or worldAreasRoot
		chunkModels[key] = chunkModel
		return chunkModel
	end

	local terrainParams = RaycastParams.new()
	terrainParams.FilterType = Enum.RaycastFilterType.Include
	terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
	terrainParams.IgnoreWater = false

	local obstructionParams = RaycastParams.new()
	obstructionParams.FilterType = Enum.RaycastFilterType.Exclude
	obstructionParams.FilterDescendantsInstances = { Workspace.Terrain }
	obstructionParams.IgnoreWater = true

	local halfBound = JakartaTerrainData.HalfSizeStuds - 112.0
	local waterCeiling = JakartaTerrainData.WaterLevelStuds + ForestBiomeConfig.PlacementRules.MinHeightAboveWaterStuds

	local spawnedTrees = 0
	local spawnedRocks = 0
	local spawnedLogs = 0
	local totalSpawned = 0

	local function spawnLayer(
		kind: "Tree" | "Rock" | "Log",
		layerSalt: number,
		cellSize: number,
		palette: { WeightedAssetSpec },
		extraClearance: number,
		normalBlend: number
	)
		local minCell = math.floor(-halfBound / cellSize)
		local maxCell = math.floor(halfBound / cellSize)
		local isRock = (kind == "Rock")

		for gx = minCell, maxCell do
			if not worldAreasRoot.Parent then
				return
			end
			for gz = minCell, maxCell do
				local rng = Random.new(ForestBiomeConfig.HashCellSeed(layerSalt, gx, gz))
				local wx = (gx + rng:NextNumber(0.14, 0.86)) * cellSize
				local wz = (gz + rng:NextNumber(0.14, 0.86)) * cellSize

				local biomeId = ForestBiomeConfig.EvaluateBiome(wx, wz)
				if biomeId == "None" then
					continue
				end
				local biome = ForestBiomeConfig.GetBiomeSpec(biomeId)

				local density = if kind == "Tree"
					then biome.TreeDensity
					elseif kind == "Rock" then biome.RockDensity
					else biome.LogDensity

				if density <= 0.0 then
					continue
				end

				local mask = ForestBiomeConfig.SampleForestMask(wx, wz)
				local chance = if kind == "Tree"
					then density * math.clamp(0.26 + mask * 0.88, 0.0, 1.0)
					elseif kind == "Rock" then density * (0.28 + mask * 0.62)
					else density * math.clamp((mask - 0.22) * 1.25, 0.0, 1.0)

				if rng:NextNumber() > chance then
					continue
				end
				if isBlockedByInfrastructure(wx, wz, extraClearance) then
					continue
				end

				local approxY = JakartaTerrainData.SampleHeight(wx, wz)
				if approxY <= waterCeiling or approxY > biome.MaxAltitudeStuds then
					continue
				end

				local rayOrigin = Vector3.new(wx, approxY + 90.0, wz)
				local hit = Workspace:Raycast(rayOrigin, Vector3.new(0, -210.0, 0), terrainParams)
				if not hit or hit.Instance ~= Workspace.Terrain then
					continue
				end
				if hit.Material == Enum.Material.Water or hit.Position.Y <= waterCeiling or hit.Position.Y > biome.MaxAltitudeStuds then
					continue
				end
				if not ForestBiomeConfig.IsAllowedTerrainMaterial(hit.Material, isRock) then
					continue
				end

				local maxSlopeDeg = if kind == "Tree"
					then ForestBiomeConfig.PlacementRules.MaxTreeSlopeDeg
					elseif kind == "Rock" then ForestBiomeConfig.PlacementRules.MaxRockSlopeDeg
					else ForestBiomeConfig.PlacementRules.MaxLogSlopeDeg
				if not ForestBiomeConfig.IsSlopeValid(hit.Normal, maxSlopeDeg) then
					continue
				end
				if ForestBiomeConfig.IsInOrUnderWater(hit.Position) then
					continue
				end

				-- Avoid clipping into prebuilt buildings, walls, bridges, or tollway decks
				local obHit = Workspace:Raycast(Vector3.new(wx, hit.Position.Y + 42.0, wz), Vector3.new(0, -40.5, 0), obstructionParams)
				if obHit then
					continue
				end

				local spec = ForestBiomeConfig.PickWeighted(palette, rng)
				local tmpl = resolveTemplate(packRoot, spec)
				if not tmpl then
					continue
				end

				local clone = tmpl:Clone()
				-- Taller mature pines grow inside dense grove cores; younger shorter pines feather out at clearing edges
				local sizeT = if kind == "Tree"
					then math.clamp(mask * 0.45 + rng:NextNumber(0.0, 0.72) - 0.08, 0.0, 1.0)
					else rng:NextNumber(0.0, 1.0)
				local scale = spec.ScaleMin + (spec.ScaleMax - spec.ScaleMin) * sizeT
				if math.abs(scale - 1.0) > 0.01 then
					clone:ScaleTo(scale)
				end

				local yawRad = rng:NextNumber(0, math.pi * 2.0)
				local plantedPos = Vector3.new(wx, hit.Position.Y - spec.SinkStuds * scale, wz)
				local targetCF = buildTiltCFrame(plantedPos, hit.Normal, yawRad, normalBlend)
				if kind == "Tree" then
					-- Subtle organic lean (+-4.5 deg) so pines look natural instead of stiff vertical poles
					local leanX = math.rad(rng:NextNumber(-4.5, 4.5))
					local leanZ = math.rad(rng:NextNumber(-4.5, 4.5))
					targetCF = targetCF * CFrame.Angles(leanX, 0, leanZ)
				elseif kind == "Rock" then
					local tiltX = math.rad(rng:NextNumber(-14.0, 14.0))
					local tiltZ = math.rad(rng:NextNumber(-14.0, 14.0))
					targetCF = targetCF * CFrame.Angles(tiltX, 0, tiltZ)
				end
				clone:PivotTo(targetCF)
				configureSpawnedProp(clone, kind)

				local chunkModel = getOrCreateChunkModel(plantedPos)
				clone.Parent = chunkModel

				totalSpawned += 1
				if kind == "Tree" then
					spawnedTrees += 1
				elseif kind == "Rock" then
					spawnedRocks += 1
				else
					spawnedLogs += 1
				end

				if totalSpawned % YIELD_EVERY_SPAWNS == 0 then
					task.wait()
				end
			end
		end
	end

	spawnLayer("Tree", 101, ForestBiomeConfig.ServerTreeCellSize, ForestBiomeConfig.TreePalette, 6.0, 0.0)
	spawnLayer("Rock", 202, ForestBiomeConfig.ServerRockCellSize, ForestBiomeConfig.ServerRockPalette, 4.0, 0.42)
	spawnLayer("Log", 303, ForestBiomeConfig.ServerLogCellSize, ForestBiomeConfig.LogPalette, 5.0, 0.55)

	worldAreasRoot:SetAttribute(VERSION_ATTR, ForestBiomeConfig.BuildVersion)
	print(string.format(
		"[ProceduralForestService] Built %d pine/spruce trees, %d boulders/rocks, and %d mossy logs across %d chunks.",
		spawnedTrees,
		spawnedRocks,
		spawnedLogs,
		(function()
			local n = 0
			for _ in chunkModels do
				n += 1
			end
			return n
		end)()
	))
end

-- Restores any forest/tree containers stashed in ServerStorage.__EditorHiddenForest by the Studio Hide Trees plugin
function ProceduralForestService.RestoreEditorHiddenForest(worldAreasRoot: Folder): number
	local stash = ServerStorage:FindFirstChild(HIDDEN_STASH_NAME)
	if not stash then
		return 0
	end
	local restored = 0
	for _, entry in stash:GetChildren() do
		if entry:IsA("Folder") and entry.Name ~= FOREST_FOLDER_NAME then
			local targetArea = ZoneConfig.EnsureAreaFolder(Workspace, entry.Name)
			for _, child in entry:GetChildren() do
				child.Parent = targetArea
				restored += 1
			end
		else
			entry.Parent = worldAreasRoot
			restored += 1
		end
	end
	stash:Destroy()
	if restored > 0 then
		print(string.format("[ProceduralForestService] Auto-restored %d editor-hidden forest containers back to Workspace.WorldAreas.", restored))
	end
	return restored
end

function ProceduralForestService.BuildInEditor(worldAreasRoot: Folder): Folder
	if buildingInProgress then
		return worldAreasRoot
	end
	buildingInProgress = true
	ProceduralForestService.RestoreEditorHiddenForest(worldAreasRoot)
	local ok, err = pcall(populateForestBody, worldAreasRoot)
	buildingInProgress = false
	if not ok then
		warn("[ProceduralForestService] BuildInEditor failed: " .. tostring(err))
	end
	return worldAreasRoot
end

function ProceduralForestService.EnsureBuilt(worldAreasRoot: Folder)
	ProceduralForestService.RestoreEditorHiddenForest(worldAreasRoot)
	if buildingInProgress then
		return
	end
	if worldAreasRoot:GetAttribute(VERSION_ATTR) == ForestBiomeConfig.BuildVersion then
		return
	end
	buildingInProgress = true
	task.spawn(function()
		local ok, err = pcall(populateForestBody, worldAreasRoot)
		buildingInProgress = false
		if not ok then
			warn("[ProceduralForestService] EnsureBuilt failed: " .. tostring(err))
		end
	end)
end

return table.freeze(ProceduralForestService)
