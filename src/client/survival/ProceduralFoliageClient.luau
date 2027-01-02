--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local ForestBiomeConfig = require(SurvivalShared:WaitForChild("ForestBiomeConfig"))
local HighwaySplineData = require(SurvivalShared:WaitForChild("HighwaySplineData"))
local JakartaRoadNetworkData = require(SurvivalShared:WaitForChild("JakartaRoadNetworkData"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))

local UiFolder = script.Parent.Parent:WaitForChild("ui")
local PerformanceTierClient = require(UiFolder:WaitForChild("PerformanceTierClient"))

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
type ActiveChunk = {
	Key: string,
	CX: number,
	CZ: number,
	CenterX: number,
	CenterZ: number,
	Folder: Folder,
}

export type ProceduralFoliageClient = {
	Destroy: (self: ProceduralFoliageClient) -> (),
}

local ProceduralFoliageClient = {}
ProceduralFoliageClient.__index = ProceduralFoliageClient

local CLIENT_FOLDER_NAME = "ClientProceduralFoliage"
local STEP_INTERVAL_SEC = 0.35
local GRID_CELL_SIZE = 128.0
local WATER_CEILING = JakartaTerrainData.WaterLevelStuds + ForestBiomeConfig.PlacementRules.MinHeightAboveWaterStuds

local function gridKey(cx: number, cz: number): number
	return (cx + 1024) * 2048 + (cz + 1024)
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

local function buildRoadExclusionIndex(): ({ [number]: { Segment2D } }, { [number]: { Circle2D } })
	local segGrid: { [number]: { Segment2D } } = {}
	local cirGrid: { [number]: { Circle2D } } = {}

	local function insertSegment(ax: number, az: number, bx: number, bz: number, clearance: number)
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
				local k = gridKey(cx, cz)
				local bucket = segGrid[k]
				if not bucket then
					bucket = {}
					segGrid[k] = bucket
				end
				table.insert(bucket, seg)
			end
		end
	end

	local function insertCircle(x: number, z: number, radius: number)
		local c: Circle2D = { X = x, Z = z, RadiusSq = radius * radius }
		local minCX = math.floor((x - radius) / GRID_CELL_SIZE)
		local maxCX = math.floor((x + radius) / GRID_CELL_SIZE)
		local minCZ = math.floor((z - radius) / GRID_CELL_SIZE)
		local maxCZ = math.floor((z + radius) / GRID_CELL_SIZE)
		for cx = minCX, maxCX do
			for cz = minCZ, maxCZ do
				local k = gridKey(cx, cz)
				local bucket = cirGrid[k]
				if not bucket then
					bucket = {}
					cirGrid[k] = bucket
				end
				table.insert(bucket, c)
			end
		end
	end

	for _, road in JakartaRoadNetworkData.Roads do
		local halfW = (road.WidthStuds or 16.0) * 0.5 + 8.0
		local pts = road.Points
		for i = 1, #pts - 1 do
			local a = pts[i]
			local b = pts[i + 1]
			insertSegment(a.X, a.Y, b.X, b.Y, halfW)
		end
	end

	for _, rail in JakartaRoadNetworkData.Railways do
		local pts = rail.Points
		for i = 1, #pts - 1 do
			local a = pts[i]
			local b = pts[i + 1]
			insertSegment(a.X, a.Y, b.X, b.Y, 12.0)
		end
	end

	for _, toll in JakartaRoadNetworkData.TollwaySegments do
		insertSegment(toll.A.X, toll.A.Y, toll.B.X, toll.B.Y, 32.0)
	end

	for _, seg in HighwaySplineData.Segments do
		insertCircle(seg.Pos.X, seg.Pos.Z, 34.0)
	end

	return segGrid, cirGrid
end

local function configureClientFoliage(clone: Model)
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.CastShadow = false
			desc.Massless = true
		end
	end
end

local function buildNormalAlignedCFrame(pos: Vector3, normal: Vector3, yawRad: number, normalBlend: number): CFrame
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

local function getFocusPosition(): Vector3?
	local lp = Players.LocalPlayer
	if lp and lp.Character then
		local hrp = lp.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position
		end
	end
	local cam = Workspace.CurrentCamera
	if cam then
		return cam.CFrame.Position
	end
	return nil
end

function ProceduralFoliageClient.new(): ProceduralFoliageClient
	local self = setmetatable({}, ProceduralFoliageClient)

	local destroyed = false
	local activeChunks: { [string]: ActiveChunk } = {}
	local segGrid, cirGrid = buildRoadExclusionIndex()

	local existingRoot = Workspace:FindFirstChild(CLIENT_FOLDER_NAME)
	if existingRoot then
		existingRoot:Destroy()
	end
	local rootFolder = Instance.new("Folder")
	rootFolder.Name = CLIENT_FOLDER_NAME
	rootFolder.Parent = Workspace

	local packRoot: Instance? = ReplicatedStorage:FindFirstChild(ForestBiomeConfig.PackFolderName)
	local templateCache: { [string]: Model } = {}

	local function getTemplate(spec: WeightedAssetSpec): Model?
		local cacheKey = spec.Folder .. "/" .. spec.Name
		local cached = templateCache[cacheKey]
		if cached then
			return cached
		end
		if not packRoot then
			packRoot = ReplicatedStorage:FindFirstChild(ForestBiomeConfig.PackFolderName)
		end
		if not packRoot then
			return nil
		end
		local folder = packRoot:FindFirstChild(spec.Folder)
		if not folder then
			return nil
		end
		local tmpl = folder:FindFirstChild(spec.Name)
		if tmpl and tmpl:IsA("Model") then
			templateCache[cacheKey] = tmpl
			return tmpl
		end
		return nil
	end

	local function isNearRoad(x: number, z: number): boolean
		local k = gridKey(math.floor(x / GRID_CELL_SIZE), math.floor(z / GRID_CELL_SIZE))
		local segs = segGrid[k]
		if segs then
			for _, s in segs do
				if distToSegmentSq(x, z, s) < s.ClearanceSq then
					return true
				end
			end
		end
		local circles = cirGrid[k]
		if circles then
			for _, c in circles do
				local dx = x - c.X
				local dz = z - c.Z
				if (dx * dx + dz * dz) < c.RadiusSq then
					return true
				end
			end
		end
		return false
	end

	local function getBudget()
		local presetId = PerformanceTierClient.GetPresetId()
		return ForestBiomeConfig.ClientPerfBudgets[presetId] or ForestBiomeConfig.ClientPerfBudgets.Balanced
	end

	local function clearAllChunks()
		for k, ch in activeChunks do
			ch.Folder:Destroy()
			activeChunks[k] = nil
		end
	end

	local terrainParams = RaycastParams.new()
	terrainParams.FilterType = Enum.RaycastFilterType.Include
	terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
	terrainParams.IgnoreWater = false

	local obstructionParams = RaycastParams.new()
	obstructionParams.FilterType = Enum.RaycastFilterType.Exclude
	obstructionParams.IgnoreWater = true

	local function refreshObstructionFilter()
		local excludeList: { Instance } = { Workspace.Terrain, rootFolder }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(excludeList, p.Character)
			end
		end
		obstructionParams.FilterDescendantsInstances = excludeList
	end

	local function populateClientChunk(cx: number, cz: number, refY: number, densityScale: number): ActiveChunk
		local chunkSize = ForestBiomeConfig.ClientChunkSize
		local folder = Instance.new("Folder")
		folder.Name = string.format("FChunk_%d_%d", cx, cz)

		local minX = cx * chunkSize
		local maxX = minX + chunkSize
		local minZ = cz * chunkSize
		local maxZ = minZ + chunkSize

		local function fillLayer(
			layerSalt: number,
			cellSize: number,
			palette: { WeightedAssetSpec },
			isRock: boolean,
			normalBlend: number
		)
			local gx0 = math.floor(minX / cellSize)
			local gx1 = math.floor((maxX - 0.01) / cellSize)
			local gz0 = math.floor(minZ / cellSize)
			local gz1 = math.floor((maxZ - 0.01) / cellSize)

			for gx = gx0, gx1 do
				for gz = gz0, gz1 do
					local rng = Random.new(ForestBiomeConfig.HashCellSeed(layerSalt, gx, gz))
					local wx = (gx + rng:NextNumber(0.12, 0.88)) * cellSize
					local wz = (gz + rng:NextNumber(0.12, 0.88)) * cellSize

					local biomeId = ForestBiomeConfig.EvaluateBiome(wx, wz)
					if biomeId == "None" then
						continue
					end
					local biome = ForestBiomeConfig.GetBiomeSpec(biomeId)
					local baseDensity = if isRock then biome.RockDensity * 0.65 else biome.FoliageDensity
					local mask = ForestBiomeConfig.SampleForestMask(wx, wz)
					local chance = baseDensity * densityScale * (0.28 + mask * 0.72)
					if rng:NextNumber() > chance then
						continue
					end
					if isNearRoad(wx, wz) then
						continue
					end

					local hit = Workspace:Raycast(Vector3.new(wx, refY + 130.0, wz), Vector3.new(0, -320.0, 0), terrainParams)
					if not hit or hit.Instance ~= Workspace.Terrain then
						continue
					end
					if hit.Material == Enum.Material.Water or hit.Position.Y <= WATER_CEILING or hit.Position.Y > biome.MaxAltitudeStuds then
						continue
					end
					if not ForestBiomeConfig.IsAllowedTerrainMaterial(hit.Material, isRock) then
						continue
					end

					local maxSlopeDeg = if isRock
						then ForestBiomeConfig.PlacementRules.MaxRockSlopeDeg
						else ForestBiomeConfig.PlacementRules.MaxFoliageSlopeDeg
					if not ForestBiomeConfig.IsSlopeValid(hit.Normal, maxSlopeDeg) then
						continue
					end
					if ForestBiomeConfig.IsInOrUnderWater(hit.Position) then
						continue
					end

					-- Skip indoor floors or covered bridge decks
					local obHit = Workspace:Raycast(Vector3.new(wx, hit.Position.Y + 26.0, wz), Vector3.new(0, -25.0, 0), obstructionParams)
					if obHit then
						continue
					end

					local spec = ForestBiomeConfig.PickWeighted(palette, rng)
					local tmpl = getTemplate(spec)
					if not tmpl then
						continue
					end

					local clone = tmpl:Clone()
					local scale = rng:NextNumber(spec.ScaleMin, spec.ScaleMax)
					if math.abs(scale - 1.0) > 0.01 then
						clone:ScaleTo(scale)
					end
					local yawRad = rng:NextNumber(0, math.pi * 2.0)
					local plantedPos = Vector3.new(wx, hit.Position.Y - spec.SinkStuds * scale, wz)
					clone:PivotTo(buildNormalAlignedCFrame(plantedPos, hit.Normal, yawRad, normalBlend))
					configureClientFoliage(clone)
					clone.Parent = folder
				end
			end
		end

		fillLayer(404, ForestBiomeConfig.ClientFoliageCellSize, ForestBiomeConfig.ClientFoliagePalette, false, 0.35)
		fillLayer(505, ForestBiomeConfig.ClientSmallRockCellSize, ForestBiomeConfig.ClientSmallRockPalette, true, 0.45)

		folder.Parent = rootFolder
		local key = string.format("%d_%d", cx, cz)
		return {
			Key = key,
			CX = cx,
			CZ = cz,
			CenterX = minX + chunkSize * 0.5,
			CenterZ = minZ + chunkSize * 0.5,
			Folder = folder,
		}
	end

	local unsubscribePerf = PerformanceTierClient.OnChanged(function()
		if not destroyed then
			clearAllChunks()
		end
	end)

	task.spawn(function()
		local lp = Players.LocalPlayer
		if lp then
			lp:SetAttribute("SurvivalFoliageReady", false)
			lp:SetAttribute("SurvivalFoliageLoaded", 0)
			lp:SetAttribute("SurvivalFoliageTotal", 0)
		end

		while not destroyed do
			local isInitialLoading = lp ~= nil and lp:GetAttribute("SurvivalLoadingActive") == true
			local focusPos = getFocusPosition()
			if focusPos and Workspace.Terrain:CountCells() > 1000 then
				local budget = getBudget()
				local chunkSize = ForestBiomeConfig.ClientChunkSize
				local despawnSq = budget.DespawnRadiusStuds * budget.DespawnRadiusStuds
				local streamSq = budget.StreamRadiusStuds * budget.StreamRadiusStuds

				-- 1. Despawn distant chunks
				for key, ch in activeChunks do
					local dx = ch.CenterX - focusPos.X
					local dz = ch.CenterZ - focusPos.Z
					if (dx * dx + dz * dz) > despawnSq then
						ch.Folder:Destroy()
						activeChunks[key] = nil
					end
				end

				-- 2. Stream in missing nearby chunks (nearest first, capped per step to avoid frame spikes)
				local rChunks = math.ceil(budget.StreamRadiusStuds / chunkSize)
				local centerCX = math.floor(focusPos.X / chunkSize)
				local centerCZ = math.floor(focusPos.Z / chunkSize)
				local pending: { { CX: number, CZ: number, DistSq: number } } = {}
				local totalInRange = 0

				for dcx = -rChunks, rChunks do
					for dcz = -rChunks, rChunks do
						local cx = centerCX + dcx
						local cz = centerCZ + dcz
						local key = string.format("%d_%d", cx, cz)
						local midX = (cx + 0.5) * chunkSize
						local midZ = (cz + 0.5) * chunkSize
						local dx = midX - focusPos.X
						local dz = midZ - focusPos.Z
						local distSq = dx * dx + dz * dz
						if distSq <= streamSq then
							totalInRange += 1
							if not activeChunks[key] then
								table.insert(pending, { CX = cx, CZ = cz, DistSq = distSq })
							end
						end
					end
				end

				if #pending > 0 then
					table.sort(pending, function(a, b)
						return a.DistSq < b.DistSq
					end)
					refreshObstructionFilter()
					local stepCap = if isInitialLoading then math.max(budget.MaxChunksPerStep, 6) else budget.MaxChunksPerStep
					local limit = math.min(#pending, stepCap)
					for i = 1, limit do
						if destroyed then
							break
						end
						local target = pending[i]
						local chunk = populateClientChunk(target.CX, target.CZ, focusPos.Y, budget.DensityScale)
						activeChunks[chunk.Key] = chunk
						if lp then
							local loadedNow = math.max(0, totalInRange - (#pending - i))
							lp:SetAttribute("SurvivalFoliageTotal", totalInRange)
							lp:SetAttribute("SurvivalFoliageLoaded", loadedNow)
							lp:SetAttribute("SurvivalFoliageReady", loadedNow >= totalInRange)
						end
						task.wait()
					end
				elseif lp then
					lp:SetAttribute("SurvivalFoliageTotal", totalInRange)
					lp:SetAttribute("SurvivalFoliageLoaded", totalInRange)
					lp:SetAttribute("SurvivalFoliageReady", true)
				end
			end
			task.wait(if isInitialLoading then 0.05 else STEP_INTERVAL_SEC)
		end
	end)

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		unsubscribePerf()
		clearAllChunks()
		if rootFolder.Parent then
			rootFolder:Destroy()
		end
	end

	return (self :: any) :: ProceduralFoliageClient
end

return ProceduralFoliageClient
