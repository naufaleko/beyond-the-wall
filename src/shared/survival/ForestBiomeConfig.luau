--!strict

local JakartaTerrainData = require(script.Parent:WaitForChild("JakartaTerrainData"))
local ZoneConfig = require(script.Parent:WaitForChild("ZoneConfig"))

export type ForestBiomeId = "None" | "Ring1Perimeter" | "Ring2Forest" | "SmugglerGorge" | "Ring3Outer"

export type WeightedAssetSpec = {
	Folder: string,
	Name: string,
	Weight: number,
	ScaleMin: number,
	ScaleMax: number,
	SinkStuds: number,
}

export type BiomeSpec = {
	Id: ForestBiomeId,
	TreeDensity: number,
	RockDensity: number,
	LogDensity: number,
	FoliageDensity: number,
	MaxAltitudeStuds: number,
	MinTreeSlopeY: number,
	MinRockSlopeY: number,
	MinFoliageSlopeY: number,
}

local ForestBiomeConfig = {}

ForestBiomeConfig.PackFolderName = "SinanjayaNaturePack"
ForestBiomeConfig.WorldSeed = 20261229
ForestBiomeConfig.BuildVersion = 13

-- Global placement rules enforced uniformly across server forest and client streaming foliage
ForestBiomeConfig.PlacementRules = table.freeze({
	-- Strict max terrain slope angles (degrees from flat horizontal)
	MaxTreeSlopeDeg = 28.0,
	MaxFoliageSlopeDeg = 32.0,
	MaxLogSlopeDeg = 22.0,
	MaxRockSlopeDeg = 42.0,
	-- Minimum clearance above global river water plane (studs)
	MinHeightAboveWaterStuds = 4.0,
	-- Voxel height above ground checked for submerged/local water pools
	UnderwaterCheckHeightStuds = 6.0,
})

-- Server spawns collidable Trees, Mossy Logs, and Boulders in 512-stud chunks synced via StreamingEnabled
ForestBiomeConfig.ServerChunkSize = 512.0
ForestBiomeConfig.ServerTreeCellSize = 24.0
ForestBiomeConfig.ServerRockCellSize = 64.0
ForestBiomeConfig.ServerLogCellSize = 128.0

-- Client streams non-collidable Bushes, Ferns, Grass, Vines, Wildflowers, and Small Rocks locally around the player
ForestBiomeConfig.ClientChunkSize = 128.0
ForestBiomeConfig.ClientFoliageCellSize = 26.0
ForestBiomeConfig.ClientSmallRockCellSize = 48.0

ForestBiomeConfig.ClientPerfBudgets = table.freeze({
	Low = table.freeze({
		StreamRadiusStuds = 160.0,
		DespawnRadiusStuds = 200.0,
		DensityScale = 0.55,
		MaxChunksPerStep = 2,
	}),
	Balanced = table.freeze({
		StreamRadiusStuds = 240.0,
		DespawnRadiusStuds = 290.0,
		DensityScale = 0.85,
		MaxChunksPerStep = 3,
	}),
	High = table.freeze({
		StreamRadiusStuds = 320.0,
		DespawnRadiusStuds = 380.0,
		DensityScale = 1.0,
		MaxChunksPerStep = 4,
	}),
})

-- 3-tier client distance culling for pre-baked/server ProceduralForest (Trees, Boulders, Mossy Logs)
-- Tier 1 (0..CollisionRadius): Full render + collision + cast shadows
-- Tier 2 (CollisionRadius..RenderRadius): Render silhouette only (CanCollide=false, CastShadow=false)
-- Tier 3 (> RenderRadius + Hysteresis): Stashed outside Workspace locally (0 draw calls, 0 triangles)
ForestBiomeConfig.CullingTiers = table.freeze({
	Low = table.freeze({
		CollisionRadiusStuds = 220.0,
		RenderRadiusStuds = 650.0,
		HysteresisStuds = 40.0,
		MaxOpsPerStep = 28,
	}),
	Balanced = table.freeze({
		CollisionRadiusStuds = 320.0,
		RenderRadiusStuds = 950.0,
		HysteresisStuds = 45.0,
		MaxOpsPerStep = 36,
	}),
	High = table.freeze({
		CollisionRadiusStuds = 440.0,
		RenderRadiusStuds = 1350.0,
		HysteresisStuds = 50.0,
		MaxOpsPerStep = 48,
	}),
})

ForestBiomeConfig.Biomes = table.freeze({
	None = table.freeze({
		Id = "None",
		TreeDensity = 0.0,
		RockDensity = 0.0,
		LogDensity = 0.0,
		FoliageDensity = 0.0,
		MaxAltitudeStuds = 0.0,
		MinTreeSlopeY = 1.0,
		MinRockSlopeY = 1.0,
		MinFoliageSlopeY = 1.0,
	}) :: BiomeSpec,
	Ring1Perimeter = table.freeze({
		Id = "Ring1Perimeter",
		TreeDensity = 0.84,
		RockDensity = 0.48,
		LogDensity = 0.24,
		FoliageDensity = 0.78,
		MaxAltitudeStuds = 260.0,
		MinTreeSlopeY = 0.70,
		MinRockSlopeY = 0.54,
		MinFoliageSlopeY = 0.65,
	}) :: BiomeSpec,
	Ring2Forest = table.freeze({
		Id = "Ring2Forest",
		TreeDensity = 1.0,
		RockDensity = 0.68,
		LogDensity = 0.42,
		FoliageDensity = 1.0,
		MaxAltitudeStuds = 260.0,
		MinTreeSlopeY = 0.68,
		MinRockSlopeY = 0.50,
		MinFoliageSlopeY = 0.62,
	}) :: BiomeSpec,
	SmugglerGorge = table.freeze({
		Id = "SmugglerGorge",
		TreeDensity = 1.0,
		RockDensity = 0.85,
		LogDensity = 0.48,
		FoliageDensity = 1.0,
		MaxAltitudeStuds = 240.0,
		MinTreeSlopeY = 0.66,
		MinRockSlopeY = 0.48,
		MinFoliageSlopeY = 0.60,
	}) :: BiomeSpec,
	Ring3Outer = table.freeze({
		Id = "Ring3Outer",
		TreeDensity = 0.52,
		RockDensity = 0.85,
		LogDensity = 0.18,
		FoliageDensity = 0.40,
		MaxAltitudeStuds = 215.0,
		MinTreeSlopeY = 0.72,
		MinRockSlopeY = 0.48,
		MinFoliageSlopeY = 0.66,
	}) :: BiomeSpec,
})

ForestBiomeConfig.TreePalette = table.freeze({
	table.freeze({ Folder = "Trees", Name = "Pine_Med_Tree1", Weight = 42, ScaleMin = 1.05, ScaleMax = 1.95, SinkStuds = 2.0 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Trees", Name = "Pine_Tree1", Weight = 32, ScaleMin = 0.56, ScaleMax = 1.08, SinkStuds = 2.6 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Trees", Name = "Pine_Tree2", Weight = 26, ScaleMin = 0.58, ScaleMax = 1.10, SinkStuds = 2.6 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Trees", Name = "NewPohonPart2", Weight = 16, ScaleMin = 0.52, ScaleMax = 0.85, SinkStuds = 2.5 }) :: WeightedAssetSpec,
})

ForestBiomeConfig.LogPalette = table.freeze({
	table.freeze({ Folder = "Logs", Name = "AI Generated Mossy Tree Log", Weight = 10, ScaleMin = 0.75, ScaleMax = 1.25, SinkStuds = 0.65 }) :: WeightedAssetSpec,
})

ForestBiomeConfig.ServerRockPalette = table.freeze({
	table.freeze({ Folder = "Rocks", Name = "MediumBoulderVar01", Weight = 24, ScaleMin = 0.38, ScaleMax = 0.82, SinkStuds = 1.6 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "MediumMossBoulder01", Weight = 22, ScaleMin = 0.55, ScaleMax = 1.15, SinkStuds = 1.4 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "LargeMossBoulderVar01", Weight = 12, ScaleMin = 0.55, ScaleMax = 1.10, SinkStuds = 1.8 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Boulder_02", Weight = 10, ScaleMin = 0.36, ScaleMax = 0.72, SinkStuds = 1.6 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Big Rock 1", Weight = 8, ScaleMin = 0.65, ScaleMax = 1.25, SinkStuds = 1.1 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Big Rock 2", Weight = 8, ScaleMin = 0.75, ScaleMax = 1.35, SinkStuds = 1.1 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Big Rock 3", Weight = 8, ScaleMin = 0.65, ScaleMax = 1.25, SinkStuds = 1.1 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Mid Rock 1", Weight = 10, ScaleMin = 0.95, ScaleMax = 1.75, SinkStuds = 0.7 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Mid Rock 2", Weight = 10, ScaleMin = 1.15, ScaleMax = 2.00, SinkStuds = 0.7 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Mid Rock 5", Weight = 8, ScaleMin = 1.00, ScaleMax = 1.75, SinkStuds = 0.7 }) :: WeightedAssetSpec,
})

ForestBiomeConfig.ClientFoliagePalette = table.freeze({
	-- Bushes (calibrated to ~3.5-7.5 studs height for R15 cover and stealth)
	table.freeze({ Folder = "Bushes", Name = "RS_Bush2", Weight = 18, ScaleMin = 0.62, ScaleMax = 1.05, SinkStuds = 0.35 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Bushes", Name = "RS_Bush3", Weight = 14, ScaleMin = 0.45, ScaleMax = 0.78, SinkStuds = 0.35 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Bushes", Name = "Bush", Weight = 14, ScaleMin = 0.48, ScaleMax = 0.82, SinkStuds = 0.35 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Bushes", Name = "Bush_02", Weight = 12, ScaleMin = 0.45, ScaleMax = 0.75, SinkStuds = 0.35 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Bushes", Name = "Bush_03", Weight = 10, ScaleMin = 0.50, ScaleMax = 0.85, SinkStuds = 0.35 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Bushes", Name = "Bush_04", Weight = 10, ScaleMin = 0.70, ScaleMax = 1.15, SinkStuds = 0.35 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Bushes", Name = "White Flower Bush", Weight = 8, ScaleMin = 0.60, ScaleMax = 1.00, SinkStuds = 0.30 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Bushes", Name = "Realistic bush with flowers", Weight = 10, ScaleMin = 1.15, ScaleMax = 1.85, SinkStuds = 0.25 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Bushes", Name = "bramble001a", Weight = 5, ScaleMin = 0.42, ScaleMax = 0.72, SinkStuds = 0.45 }) :: WeightedAssetSpec,
	-- Ferns and grass (calibrated to ~1.5-5.5 studs height)
	table.freeze({ Folder = "FernsAndGrass", Name = "Fern", Weight = 18, ScaleMin = 0.65, ScaleMax = 1.15, SinkStuds = 0.25 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "FernsAndGrass", Name = "Fern_02", Weight = 16, ScaleMin = 0.18, ScaleMax = 0.34, SinkStuds = 0.25 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "FernsAndGrass", Name = "Fern_03", Weight = 14, ScaleMin = 0.80, ScaleMax = 1.35, SinkStuds = 0.25 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "FernsAndGrass", Name = "Fern_04", Weight = 12, ScaleMin = 0.75, ScaleMax = 1.25, SinkStuds = 0.25 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "FernsAndGrass", Name = "Grass", Weight = 14, ScaleMin = 1.10, ScaleMax = 1.85, SinkStuds = 0.15 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "FernsAndGrass", Name = "GrassPlants", Weight = 12, ScaleMin = 0.95, ScaleMax = 1.60, SinkStuds = 0.15 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "FernsAndGrass", Name = "grass02fix_", Weight = 10, ScaleMin = 1.30, ScaleMax = 2.20, SinkStuds = 0.15 }) :: WeightedAssetSpec,
	-- Vines, swamp plants, wildflowers
	table.freeze({ Folder = "VinesAndPlants", Name = "Swamp Plant", Weight = 8, ScaleMin = 0.75, ScaleMax = 1.25, SinkStuds = 0.25 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "VinesAndPlants", Name = "Swamp Plant_02", Weight = 8, ScaleMin = 0.48, ScaleMax = 0.82, SinkStuds = 0.25 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "VinesAndPlants", Name = "Wildflower02", Weight = 10, ScaleMin = 0.75, ScaleMax = 1.25, SinkStuds = 0.20 }) :: WeightedAssetSpec,
})

ForestBiomeConfig.ClientSmallRockPalette = table.freeze({
	table.freeze({ Folder = "Rocks", Name = "Small Rock 1", Weight = 14, ScaleMin = 0.75, ScaleMax = 1.45, SinkStuds = 0.35 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Small Rock 2", Weight = 14, ScaleMin = 0.75, ScaleMax = 1.45, SinkStuds = 0.25 }) :: WeightedAssetSpec,
	table.freeze({ Folder = "Rocks", Name = "Small Rock 3", Weight = 12, ScaleMin = 0.85, ScaleMax = 1.55, SinkStuds = 0.30 }) :: WeightedAssetSpec,
})

local Workspace = game:GetService("Workspace")

-- Foliage (trees, logs, bushes, ferns, grass, vines) may ONLY grow on grass surfaces; never on bare Ground, Mud, or Rock
local ORGANIC_TERRAIN_MATERIALS: { [Enum.Material]: boolean } = table.freeze({
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
})

local ROCK_TERRAIN_MATERIALS: { [Enum.Material]: boolean } = table.freeze({
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Mud] = true,
	[Enum.Material.Rock] = true,
	[Enum.Material.Slate] = true,
	[Enum.Material.Sandstone] = true,
	[Enum.Material.Limestone] = true,
	[Enum.Material.Sand] = true,
})

local CRATER_CENTER_X = JakartaTerrainData.Anchors.Ring3CraterCenter.X
local CRATER_CENTER_Z = JakartaTerrainData.Anchors.Ring3CraterCenter.Z
local CRATER_EXCLUSION_RADIUS_SQ = 580.0 * 580.0
local SHELTER_WALL_BUFFER_SQ = 34.0 * 34.0

local function isNearSafeShelterWall(x: number, z: number): boolean
	if x < -2060.0 or x > 220.0 or z < 2600.0 or z > 4096.0 then
		return false
	end
	local poly = ZoneConfig.SafeShelterPolygon
	local n = #poly
	for i = 1, n do
		local a = poly[i]
		local b = poly[(i % n) + 1]
		local dx = b.X - a.X
		local dz = b.Y - a.Y
		local lsq = dx * dx + dz * dz
		local t = if lsq < 1e-6 then 0.0 else math.clamp(((x - a.X) * dx + (z - a.Y) * dz) / lsq, 0.0, 1.0)
		local rx = x - (a.X + t * dx)
		local rz = z - (a.Y + t * dz)
		if (rx * rx + rz * rz) < SHELTER_WALL_BUFFER_SQ then
			return true
		end
	end
	return false
end

local function isInsideExcludedAnchor(x: number, z: number): boolean
	for key, anchor in JakartaTerrainData.Anchors do
		local dx = x - anchor.X
		local dz = z - anchor.Z
		local clearRadius = if key == "Ring3CraterCenter"
			then 580.0
			elseif key == "SmugglerCamp" then 72.0
			elseif key == "Ring3CraterRim" then 76.0
			else anchor.Radius * 0.85
		if (dx * dx + dz * dz) < (clearRadius * clearRadius) then
			return true
		end
	end
	return false
end

function ForestBiomeConfig.EvaluateBiome(x: number, z: number): ForestBiomeId
	local halfBound = JakartaTerrainData.HalfSizeStuds - 96.0
	if math.abs(x) > halfBound or math.abs(z) > halfBound then
		return "None"
	end
	if ZoneConfig.IsInsideSafeShelterPolygon(x, z) or isNearSafeShelterWall(x, z) then
		return "None"
	end
	if isInsideExcludedAnchor(x, z) then
		return "None"
	end

	-- Exclude active volcano caldera floor and inner crater walls
	local cdx = x - CRATER_CENTER_X
	local cdz = z - CRATER_CENTER_Z
	if (cdx * cdx + cdz * cdz) < CRATER_EXCLUSION_RADIUS_SQ then
		return "None"
	end

	-- Eastern Ciliwung river gorge and SmugglerCamp valley
	if x >= 1320.0 and z >= -850.0 and z <= 1550.0 then
		return "SmugglerGorge"
	end
	if z < -1400.0 then
		return "Ring3Outer"
	end
	if z < 750.0 then
		return "Ring2Forest"
	end
	return "Ring1Perimeter"
end

function ForestBiomeConfig.GetBiomeSpec(biomeId: ForestBiomeId): BiomeSpec
	return ForestBiomeConfig.Biomes[biomeId] or ForestBiomeConfig.Biomes.None
end

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
end

-- Domain-warped 3-octave fBM with Hermite smoothing for organic groves, feathered edges, and natural clearings
function ForestBiomeConfig.SampleForestMask(x: number, z: number): number
	local warpX = math.noise(x * 0.0012 + 31.7, z * 0.0012 - 19.4, 2.13) * 140.0
	local warpZ = math.noise(x * 0.0012 - 47.2, z * 0.0012 + 53.8, 4.79) * 140.0
	local wx = x + warpX
	local wz = z + warpZ

	local nMacro = math.noise(wx * 0.0014 + 17.3, wz * 0.0014 - 41.9, 0.37)
	local nGrove = math.noise(wx * 0.0042 - 9.1, wz * 0.0042 + 23.4, 1.71)
	local nEdge = math.noise(wx * 0.0110 + 5.6, wz * 0.0110 - 12.8, 3.29)

	local raw = 0.56 + nMacro * 0.48 + nGrove * 0.28 + nEdge * 0.12
	return smoothstep(0.18, 0.82, raw)
end

function ForestBiomeConfig.IsAllowedTerrainMaterial(mat: Enum.Material, isRock: boolean): boolean
	if mat == Enum.Material.Water then
		return false
	end
	if isRock then
		return ROCK_TERRAIN_MATERIALS[mat] == true
	end
	return ORGANIC_TERRAIN_MATERIALS[mat] == true
end

function ForestBiomeConfig.IsSlopeValid(normal: Vector3, maxSlopeDeg: number): boolean
	local minUpY = math.cos(math.rad(maxSlopeDeg))
	return normal.Y >= minUpY
end

-- Checks both global water plane and local Terrain water voxels at/above pos so nothing ever spawns in or under water
function ForestBiomeConfig.IsInOrUnderWater(pos: Vector3): boolean
	if pos.Y <= (JakartaTerrainData.WaterLevelStuds + ForestBiomeConfig.PlacementRules.MinHeightAboveWaterStuds) then
		return true
	end
	local checkH = ForestBiomeConfig.PlacementRules.UnderwaterCheckHeightStuds
	local reg = Region3.new(
		Vector3.new(pos.X - 2.0, pos.Y - 1.0, pos.Z - 2.0),
		Vector3.new(pos.X + 2.0, pos.Y + checkH, pos.Z + 2.0)
	):ExpandToGrid(4)
	local ok, mats = pcall(function()
		return Workspace.Terrain:ReadVoxels(reg, 4)
	end)
	if not ok or not mats then
		return false
	end
	local size = mats.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if mats[x][y][z] == Enum.Material.Water then
					return true
				end
			end
		end
	end
	return false
end

function ForestBiomeConfig.PickWeighted(palette: { WeightedAssetSpec }, rng: Random): WeightedAssetSpec
	local total = 0
	for _, spec in palette do
		total += spec.Weight
	end
	local roll = rng:NextNumber(0, total)
	local acc = 0
	for _, spec in palette do
		acc += spec.Weight
		if roll <= acc then
			return spec
		end
	end
	return palette[#palette]
end

function ForestBiomeConfig.HashCellSeed(layerSalt: number, gx: number, gz: number): number
	-- Deterministic integer hash safe within Luau 32-bit Random seed range
	local h = (gx * 73856093) + (gz * 19349663) + (layerSalt * 83492791) + ForestBiomeConfig.WorldSeed
	return math.abs(h) % 2147483647
end

return table.freeze(ForestBiomeConfig)
