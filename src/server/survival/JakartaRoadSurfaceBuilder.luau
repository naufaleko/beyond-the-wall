--!strict

local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local HighwaySplineData = require(SurvivalShared:WaitForChild("HighwaySplineData"))
local JakartaRoadNetworkData = require(SurvivalShared:WaitForChild("JakartaRoadNetworkData"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))

type RoadRecord = JakartaRoadNetworkData.RoadRecord
type RailwayRecord = JakartaRoadNetworkData.RailwayRecord
type TollwaySegment = JakartaRoadNetworkData.TollwaySegment
type ThreeWayJunction = JakartaRoadNetworkData.ThreeWayJunction
type MixedFourWayJunction = JakartaRoadNetworkData.MixedFourWayJunction

type RoadPair = {
	Asphalt: MeshPart,
	Paint: MeshPart,
	PaintOffset: CFrame,
}

type RoadTemplates = {
	Straight12: RoadPair,
	Straight18: RoadPair,
	Straight24: RoadPair,
	Straight32: RoadPair,
	Junction24: RoadPair,
	Junction24x18: RoadPair,
	TJunction24: RoadPair,
	TJunction18: RoadPair,
	TBranch24x18: RoadPair,
	YBranch24: RoadPair,
	YBranch24x18: RoadPair,
	YBranch18: RoadPair,
}

type PathSegment = {
	A: Vector2,
	B: Vector2,
	StartDistance: number,
	Length: number,
}

type ChunkState = {
	Model: Model,
	AreaRoot: Folder,
	Count: number,
}

local JakartaRoadSurfaceBuilder = {}

local ASSET_KEY = "JakartaRoadSurfaceKit_ScultaV4"
local ROAD_ROOT_NAME = "JakartaRoadSurfaceKit_NonToll"
local BUILD_VERSION = 9
local ENABLE_NON_TOLL_ROAD_MESHES = false
local TERRAIN_ASPHALT_VARIANT_NAME = "JakartaTerrainAsphalt"
local STRAIGHT_LENGTH_STUDS = 32.0
local ROAD_DECK_LIFT_STUDS = 0.55
local BRIDGE_ARCH_HEIGHT_STUDS = 16.0
local RAILWAY_SLEEPER_STEP_STUDS = 4.0
local RAILWAY_GAUGE_HALF_STUDS = 2.6
local TOLLWAY_CLEARANCE_STUDS = 30.0
local TOLLWAY_PIER_CLEARANCE_STUDS = 12.0
local JUNCTION_CLEARANCE_STUDS = 34.0
local TJUNCTION_CLEARANCE_STUDS = 28.0
local YBRANCH_CLEARANCE_STUDS = 26.0
local MIN_SEGMENT_STUDS = 1.5
local CORNER_CAP_COS_THRESHOLD = math.cos(math.rad(12.0))
local MAX_ROAD_SLOPE = 0.35
local CHUNK_SIZE_STUDS = 512.0
local MAX_MODULES_PER_CHUNK = 48
local YIELD_EVERY_MODULES = 96

local function findMeshPart(root: Instance, partName: string): MeshPart?
	local found = root:FindFirstChild(partName, true)
	if found and found:IsA("MeshPart") then
		return found
	end
	return nil
end

local function hasRoadTerrain(): boolean
	local serverRoot = ServerScriptService:FindFirstChild("Server")
	local survivalRoot = if serverRoot then serverRoot:FindFirstChild("survival") else nil
	local terrainGrid = if survivalRoot then survivalRoot:FindFirstChild("JakartaTerrainGrid") else nil
	if not terrainGrid or not terrainGrid:IsA("ModuleScript") then
		warn("[JakartaRoadSurfaceBuilder] JakartaTerrainGrid is required to align road modules.")
		return false
	end
	if Workspace.Terrain:CountCells() <= 1000 then
		warn("[JakartaRoadSurfaceBuilder] Terrain is not populated; road placement was not started.")
		return false
	end
	return true
end

local function getRoadPair(root: Instance, moduleName: string): RoadPair?
	local asphalt = findMeshPart(root, moduleName .. "_Asphalt")
	local paint = findMeshPart(root, moduleName .. "_Paint")
	if not asphalt or not paint then
		return nil
	end
	return {
		Asphalt = asphalt,
		Paint = paint,
		PaintOffset = asphalt.CFrame:ToObjectSpace(paint.CFrame),
	}
end

local function resolveTemplates(): RoadTemplates?
	local template = CloudModelLoader.FindTemplate(ASSET_KEY)
	if not template then
		warn(string.format("[JakartaRoadSurfaceBuilder] Road-kit asset '%s' could not be loaded.", ASSET_KEY))
		return nil
	end

	local straight12 = getRoadPair(template, "Straight12")
	local straight18 = getRoadPair(template, "Straight18")
	local straight24 = getRoadPair(template, "Straight24")
	local straight32 = getRoadPair(template, "Straight32")
	local junction24 = getRoadPair(template, "Junction24")
	local junction24x18 = getRoadPair(template, "Junction24x18")
	local tjunction24 = getRoadPair(template, "TJunction24")
	local tjunction18 = getRoadPair(template, "TJunction18")
	local tbranch24x18 = getRoadPair(template, "TBranch24x18")
	local ybranch24 = getRoadPair(template, "YBranch24_25deg")
	local ybranch24x18 = getRoadPair(template, "YBranch24x18_25deg")
	local ybranch18 = getRoadPair(template, "YBranch18_25deg")
	if
		not straight12
		or not straight18
		or not straight24
		or not straight32
		or not junction24
		or not junction24x18
		or not tjunction24
		or not tjunction18
		or not tbranch24x18
		or not ybranch24
		or not ybranch24x18
		or not ybranch18
	then
		warn("[JakartaRoadSurfaceBuilder] The road-kit model is missing a required asphalt or paint MeshPart.")
		return nil
	end

	return {
		Straight12 = straight12,
		Straight18 = straight18,
		Straight24 = straight24,
		Straight32 = straight32,
		Junction24 = junction24,
		Junction24x18 = junction24x18,
		TJunction24 = tjunction24,
		TJunction18 = tjunction18,
		TBranch24x18 = tbranch24x18,
		YBranch24 = ybranch24,
		YBranch24x18 = ybranch24x18,
		YBranch18 = ybranch18,
	}
end

local PbrFolder = Shared:FindFirstChild("PbrSurfaceAppearances")

local function ensureRoadAppearance(part: MeshPart, isCollider: boolean)
	part.Material = Enum.Material.Asphalt
	part.Color = if isCollider then Color3.fromRGB(48, 50, 54) else Color3.fromRGB(220, 215, 198)
	if not part:FindFirstChildOfClass("SurfaceAppearance") and PbrFolder then
		local saName = if isCollider then "JakartaRoadSurfaceKit_Asphalt" else "JakartaRoadSurfaceKit_Paint"
		local tpl = PbrFolder:FindFirstChild(saName)
		if tpl and tpl:IsA("SurfaceAppearance") then
			tpl:Clone().Parent = part
		end
	end
end

local function setRoadPartProperties(part: MeshPart, worldCFrame: CFrame, parent: Model, isCollider: boolean)
	part.Anchored = true
	part.CanCollide = isCollider
	part.CanTouch = false
	part.CanQuery = isCollider
	part.CastShadow = false
	ensureRoadAppearance(part, isCollider)
	part.CFrame = worldCFrame
	part.Parent = parent
end

local function buildPathSegments(points: { Vector2 }): ({ PathSegment }, number)
	local segments: { PathSegment } = {}
	local totalLength = 0.0
	for index = 1, #points - 1 do
		local startPoint = points[index]
		local endPoint = points[index + 1]
		local segmentLength = (endPoint - startPoint).Magnitude
		if segmentLength > 0.01 then
			table.insert(segments, {
				A = startPoint,
				B = endPoint,
				StartDistance = totalLength,
				Length = segmentLength,
			})
			totalLength += segmentLength
		end
	end
	return segments, totalLength
end

local function distanceToSegment(point: Vector2, segment: TollwaySegment): number
	local direction = segment.B - segment.A
	local lengthSquared = direction:Dot(direction)
	if lengthSquared <= 0.0001 then
		return (point - segment.A).Magnitude
	end
	local projection = math.clamp((point - segment.A):Dot(direction) / lengthSquared, 0.0, 1.0)
	return (point - (segment.A + direction * projection)).Magnitude
end

local function isNearTollway(point: Vector2): boolean
	for _, segment in JakartaRoadNetworkData.TollwaySegments do
		-- Skip only at-grade tollways (Layer == 0); roads under viaducts (Layer >= 1) or over tunnels (Layer <= -1) stay built
		if segment.Layer == 0 and distanceToSegment(point, segment) <= TOLLWAY_CLEARANCE_STUDS then
			return true
		end
	end
	for idx, seg in HighwaySplineData.Segments do
		local dx = point.X - seg.Pos.X
		local dz = point.Y - seg.Pos.Z
		local distSq = dx * dx + dz * dz
		if seg.Layer == 0 and not seg.IsBridge then
			if distSq <= TOLLWAY_CLEARANCE_STUDS * TOLLWAY_CLEARANCE_STUDS then
				return true
			end
		elseif (seg.Layer >= 1 or seg.IsBridge) and idx % 2 == 0 then
			if distSq <= TOLLWAY_PIER_CLEARANCE_STUDS * TOLLWAY_PIER_CLEARANCE_STUDS then
				return true
			end
		end
	end
	return false
end

local function isNearJunction(point: Vector2): boolean
	for _, junction in JakartaRoadNetworkData.FourWayJunctions do
		if (point - junction).Magnitude <= JUNCTION_CLEARANCE_STUDS then
			return true
		end
	end
	for _, mj: MixedFourWayJunction in JakartaRoadNetworkData.MixedFourWayJunctions do
		if (point - mj.Pos).Magnitude <= JUNCTION_CLEARANCE_STUDS then
			return true
		end
	end
	for _, tj: ThreeWayJunction in JakartaRoadNetworkData.ThreeWayJunctions do
		if (point - tj.Pos).Magnitude <= TJUNCTION_CLEARANCE_STUDS then
			return true
		end
	end
	for _, yb: ThreeWayJunction in JakartaRoadNetworkData.YBranches do
		if (point - yb.Pos).Magnitude <= YBRANCH_CLEARANCE_STUDS then
			return true
		end
	end
	return false
end

local function findJunctionDirection(junction: Vector2): Vector2
	local bestDir = Vector2.new(0.0, 1.0)
	local bestDistSq = math.huge
	for _, road: RoadRecord in JakartaRoadNetworkData.Roads do
		for index = 1, #road.Points - 1 do
			local a = road.Points[index]
			local b = road.Points[index + 1]
			local ab = b - a
			local lenSq = ab:Dot(ab)
			if lenSq > 0.01 then
				local t = math.clamp((junction - a):Dot(ab) / lenSq, 0.0, 1.0)
				local closest = a + ab * t
				local dSq = (junction - closest):Dot(junction - closest)
				if dSq < bestDistSq then
					bestDistSq = dSq
					bestDir = ab.Unit
				end
			end
		end
	end
	return bestDir
end

local function sampleGroundY(worldX: number, worldZ: number, raycastParams: RaycastParams): number
	local fallbackY = JakartaTerrainData.SampleHeight(worldX, worldZ)
	local originY = math.max(fallbackY + 180.0, 420.0)
	local result = Workspace:Raycast(
		Vector3.new(worldX, originY, worldZ),
		Vector3.new(0.0, -800.0, 0.0),
		raycastParams
	)
	if result and result.Instance == Workspace.Terrain then
		return result.Position.Y
	end
	return fallbackY
end

local function makeRoadCFrame(
	position: Vector2,
	direction: Vector2,
	centerY: number,
	beforeY: number,
	afterY: number,
	sampleDistance: number,
	antiZFightY: number
): CFrame
	local rawSlope = if sampleDistance > 0.01 then (afterY - beforeY) / sampleDistance else 0.0
	local verticalSlope = math.clamp(rawSlope, -MAX_ROAD_SLOPE, MAX_ROAD_SLOPE)
	local forward = Vector3.new(direction.X, verticalSlope, direction.Y).Unit
	local right = Vector3.new(direction.Y, 0.0, -direction.X).Unit
	local up = forward:Cross(right).Unit
	return CFrame.fromMatrix(
		Vector3.new(position.X, centerY + ROAD_DECK_LIFT_STUDS + antiZFightY, position.Y),
		right,
		up,
		forward
	)
end

local function clearTerrainAboveRoad(roadCFrame: CFrame, widthStuds: number, lengthStuds: number)
	-- Carve down to -0.35 studs below deck center so 4-stud terrain voxels never poke through asphalt
	Workspace.Terrain:FillBlock(
		roadCFrame * CFrame.new(0.0, 4.15, 0.0),
		Vector3.new(widthStuds + 6.0, 9.0, lengthStuds + 3.0),
		Enum.Material.Air
	)
end

local function ensureAreaRoadRoot(
	worldAreasRoot: Folder,
	areaName: string,
	areaRoots: { [string]: Folder }
): Folder?
	local cached = areaRoots[areaName]
	if cached then
		return cached
	end

	local area = worldAreasRoot:FindFirstChild(areaName)
	local areaFolder: Folder
	if area and area:IsA("Folder") then
		areaFolder = area
	else
		warn(string.format("[JakartaRoadSurfaceBuilder] Missing area folder '%s'.", areaName))
		return nil
	end

	local roadRoot = Instance.new("Folder")
	roadRoot.Name = ROAD_ROOT_NAME
	roadRoot.Parent = areaFolder
	areaRoots[areaName] = roadRoot
	return roadRoot
end

local function buildIntoWorld(worldAreasRoot: Folder, templates: RoadTemplates): (boolean, number, number)
	for _, areaName in ZoneConfig.AreaFolderOrder do
		local area = worldAreasRoot:FindFirstChild(areaName)
		if area and area:IsA("Folder") then
			local previous = area:FindFirstChild(ROAD_ROOT_NAME)
			if previous then
				previous:Destroy()
			end
		end
	end

	local areaRoots: { [string]: Folder } = {}
	local activeChunks: { [string]: ChunkState } = {}
	local chunkBatchCounts: { [string]: number } = {}
	local raycastParams = RaycastParams.new()
	-- Raycast Terrain only so road heights never snap onto buildings, vehicles, or elevated decks
	raycastParams.FilterType = Enum.RaycastFilterType.Include
	raycastParams.FilterDescendantsInstances = { Workspace.Terrain }
	raycastParams.IgnoreWater = true

	local moduleCount = 0
	local skippedTollway = 0
	local flushedChunks = 0
	local junctionCount = 0

	local function flushChunk(key: string)
		local state = activeChunks[key]
		if state then
			state.Model.Parent = state.AreaRoot
			activeChunks[key] = nil
			flushedChunks += 1
			if flushedChunks % 8 == 0 then
				task.wait()
			end
		end
	end

	local function getChunk(position: Vector2): ChunkState?
		local areaName = ZoneConfig.ResolveAreaFolderForPosition(Vector3.new(position.X, 0.0, position.Y))
		local areaRoot = ensureAreaRoadRoot(worldAreasRoot, areaName, areaRoots)
		if not areaRoot then
			return nil
		end

		local gridX = math.floor(position.X / CHUNK_SIZE_STUDS)
		local gridZ = math.floor(position.Y / CHUNK_SIZE_STUDS)
		local key = string.format("%s_%d_%d", areaName, gridX, gridZ)
		local existing = activeChunks[key]
		if existing and existing.Count < MAX_MODULES_PER_CHUNK then
			return existing
		end
		if existing then
			flushChunk(key)
		end

		local nextBatch = (chunkBatchCounts[key] or 0) + 1
		chunkBatchCounts[key] = nextBatch
		local chunk = Instance.new("Model")
		chunk.Name = string.format("RoadChunk_%d_%d_%02d", gridX, gridZ, nextBatch)
		local state: ChunkState = { Model = chunk, AreaRoot = areaRoot, Count = 0 }
		activeChunks[key] = state
		return state
	end

	local function placePair(
		pair: RoadPair,
		name: string,
		worldCFrame: CFrame,
		position: Vector2,
		targetLengthStuds: number?
	): boolean
		local state = getChunk(position)
		if not state then
			return false
		end

		local lengthScale = if targetLengthStuds then math.max(0.15, targetLengthStuds / STRAIGHT_LENGTH_STUDS) else 1.0
		local asphalt = pair.Asphalt:Clone()
		asphalt.Name = name .. "_Asphalt"
		if targetLengthStuds then
			asphalt.Size = Vector3.new(asphalt.Size.X, asphalt.Size.Y, asphalt.Size.Z * lengthScale)
		end
		setRoadPartProperties(asphalt, worldCFrame, state.Model, true)

		local paint = pair.Paint:Clone()
		paint.Name = name .. "_Paint"
		local paintOffset = pair.PaintOffset
		if targetLengthStuds then
			paint.Size = Vector3.new(paint.Size.X, paint.Size.Y, paint.Size.Z * lengthScale)
			local posOff = paintOffset.Position
			paintOffset = CFrame.new(posOff.X, posOff.Y, posOff.Z * lengthScale) * (paintOffset - posOff)
		end
		setRoadPartProperties(paint, worldCFrame * paintOffset, state.Model, false)
		state.Count += 1
		moduleCount += 1
		return true
	end

	local function placeBridgePier(position: Vector2, deckY: number, groundY: number)
		local pierHeight = math.max(4.0, (deckY - groundY) + 6.0)
		local state = getChunk(position)
		if not state then
			return
		end
		local pier = Instance.new("Part")
		pier.Name = "NonTollBridgePier"
		pier.Anchored = true
		pier.CanCollide = true
		pier.CastShadow = true
		pier.Material = Enum.Material.Concrete
		pier.Color = Color3.fromRGB(142, 145, 148)
		pier.Size = Vector3.new(4.2, pierHeight, 4.2)
		pier.CFrame = CFrame.new(position.X, deckY - pierHeight * 0.5 - 0.16, position.Y)
		pier.Parent = state.Model
	end

	local function placeRoadStrip(
		pair: RoadPair,
		widthStuds: number,
		stripName: string,
		position: Vector2,
		direction: Vector2,
		stripLength: number,
		antiZFightY: number,
		startYOverride: number?,
		endYOverride: number?,
		isBridge: boolean
	): boolean
		local halfSpanLen = stripLength * 0.5
		local beforePos = position - direction * halfSpanLen
		local afterPos = position + direction * halfSpanLen
		local beforeY = if startYOverride then startYOverride else sampleGroundY(beforePos.X, beforePos.Y, raycastParams)
		local afterY = if endYOverride then endYOverride else sampleGroundY(afterPos.X, afterPos.Y, raycastParams)
		local deckBaseY = (beforeY + afterY) * 0.5
		local centerCFrame = makeRoadCFrame(
			position,
			direction,
			deckBaseY,
			beforeY,
			afterY,
			math.max(0.01, stripLength),
			antiZFightY
		)
		if not isBridge then
			clearTerrainAboveRoad(centerCFrame, widthStuds, stripLength)
			local right2D = Vector2.new(direction.Y, -direction.X)
			local halfW = widthStuds * 0.48
			local leftY = sampleGroundY(position.X - right2D.X * halfW, position.Y - right2D.Y * halfW, raycastParams)
			local rightY = sampleGroundY(position.X + right2D.X * halfW, position.Y + right2D.Y * halfW, raycastParams)
			local minSideY = math.min(leftY, rightY)
			if deckBaseY - minSideY >= 2.5 then
				local state = getChunk(position)
				if state then
					local skirtH = (deckBaseY + ROAD_DECK_LIFT_STUDS - minSideY) + 4.0
					local skirt = Instance.new("Part")
					skirt.Name = "NonTollRetainingSkirt"
					skirt.Anchored = true
					skirt.CanCollide = true
					skirt.CastShadow = true
					skirt.Material = Enum.Material.Concrete
					skirt.Color = Color3.fromRGB(116, 118, 122)
					skirt.Size = Vector3.new(widthStuds - 0.5, skirtH, stripLength + 0.2)
					skirt.CFrame = centerCFrame * CFrame.new(0.0, -skirtH * 0.5 - 0.16, 0.0)
					skirt.Parent = state.Model
				end
			end
		end
		return placePair(pair, stripName, centerCFrame, position, stripLength)
	end

	local function placeRailwayStrip(
		railName: string,
		position: Vector2,
		direction: Vector2,
		stripLength: number
	): boolean
		local state = getChunk(position)
		if not state then
			return false
		end
		local halfSpanLen = stripLength * 0.5
		local beforePos = position - direction * halfSpanLen
		local afterPos = position + direction * halfSpanLen
		local beforeY = sampleGroundY(beforePos.X, beforePos.Y, raycastParams)
		local afterY = sampleGroundY(afterPos.X, afterPos.Y, raycastParams)
		local centerY = sampleGroundY(position.X, position.Y, raycastParams)
		local trackCF = makeRoadCFrame(position, direction, centerY, beforeY, afterY, math.max(0.01, stripLength), 0.01)
		clearTerrainAboveRoad(trackCF, 14.0, stripLength)

		local ballast = Instance.new("Part")
		ballast.Name = railName .. "_Ballast"
		ballast.Anchored = true
		ballast.CanCollide = true
		ballast.CastShadow = false
		ballast.Material = Enum.Material.Slate
		ballast.Color = Color3.fromRGB(96, 94, 90)
		ballast.Size = Vector3.new(12.0, 0.5, stripLength + 0.35)
		ballast.CFrame = trackCF
		ballast.Parent = state.Model

		for _, railSign in { -1.0, 1.0 } do
			local rail = Instance.new("Part")
			rail.Name = railName .. "_SteelRail"
			rail.Anchored = true
			rail.CanCollide = true
			rail.CastShadow = false
			rail.Material = Enum.Material.Metal
			rail.Color = Color3.fromRGB(64, 68, 74)
			rail.Size = Vector3.new(0.45, 0.55, stripLength + 0.35)
			rail.CFrame = trackCF * CFrame.new(railSign * RAILWAY_GAUGE_HALF_STUDS, 0.52, 0.0)
			rail.Parent = state.Model
		end

		local sleeperCount = math.max(1, math.floor(stripLength / RAILWAY_SLEEPER_STEP_STUDS))
		for sIdx = 1, sleeperCount do
			local zOff = -halfSpanLen + (sIdx - 0.5) * (stripLength / sleeperCount)
			local sleeper = Instance.new("Part")
			sleeper.Name = railName .. "_Sleeper"
			sleeper.Anchored = true
			sleeper.CanCollide = false
			sleeper.CanQuery = false
			sleeper.CastShadow = false
			sleeper.Material = Enum.Material.Concrete
			sleeper.Color = Color3.fromRGB(130, 126, 118)
			sleeper.Size = Vector3.new(8.2, 0.3, 0.8)
			sleeper.CFrame = trackCF * CFrame.new(0.0, 0.3, zOff)
			sleeper.Parent = state.Model
		end

		state.Count += 1
		moduleCount += 1
		return true
	end

	for _, road: RoadRecord in JakartaRoadNetworkData.Roads do
		local segments, totalLen = buildPathSegments(road.Points)
		local pair = if road.WidthStuds >= 28
			then templates.Straight32
			elseif road.WidthStuds >= 21 then templates.Straight24
			elseif road.WidthStuds >= 15 then templates.Straight18
			else templates.Straight12
		local widthLayerY = if road.WidthStuds >= 28
			then 0.04
			elseif road.WidthStuds >= 21 then 0.03
			elseif road.WidthStuds >= 15 then 0.015
			else 0.0
		local prevDir: Vector2? = nil
		local tileIndex = 0
		local bridgeStartY = 0.0
		local bridgeEndY = 0.0
		if road.IsBridge and #segments > 0 then
			local firstPt = segments[1].A
			local lastPt = segments[#segments].B
			bridgeStartY = sampleGroundY(firstPt.X, firstPt.Y, raycastParams)
			bridgeEndY = sampleGroundY(lastPt.X, lastPt.Y, raycastParams)
		end

		for segIndex, segment in segments do
			local segDir = (segment.B - segment.A).Unit
			if segment.Length >= MIN_SEGMENT_STUDS then
				if not road.IsBridge and prevDir and prevDir:Dot(segDir) < CORNER_CAP_COS_THRESHOLD then
					local capPos = segment.A
					if not isNearTollway(capPos) and not isNearJunction(capPos) then
						local sumDir = prevDir + segDir
						local capDir = if sumDir.Magnitude > 0.01 then sumDir.Unit else segDir
						tileIndex += 1
						local capLen = road.WidthStuds * 0.95
						local capY = sampleGroundY(capPos.X, capPos.Y, raycastParams)
						if not placeRoadStrip(
							pair,
							road.WidthStuds,
							string.format("OSM_%d_CAP_%03d", road.WayId, tileIndex),
							capPos,
							capDir,
							capLen,
							widthLayerY - 0.015,
							capY,
							capY,
							false
						) then
							warn("[JakartaRoadSurfaceBuilder] Stopped because a required WorldAreas folder is missing.")
							return false, moduleCount, junctionCount
						end
					end
				end

				local subCount = math.max(1, math.ceil(segment.Length / STRAIGHT_LENGTH_STUDS))
				local subLen = segment.Length / subCount
				for subIndex = 1, subCount do
					local a0 = (subIndex - 1) / subCount
					local a1 = subIndex / subCount
					local alpha = (subIndex - 0.5) / subCount
					local p0 = segment.A:Lerp(segment.B, a0)
					local p1 = segment.A:Lerp(segment.B, a1)
					local position = segment.A:Lerp(segment.B, alpha)
					local skipGround = (not road.IsBridge) and (isNearTollway(position) or isNearJunction(position))
					if not skipGround then
						tileIndex += 1
						local antiZFightY = widthLayerY + (if moduleCount % 2 == 0 then 0.005 else 0.0)
						local y0: number
						local y1: number
						if road.IsBridge and totalLen > 0.1 then
							local dist0 = segment.StartDistance + segment.Length * a0
							local dist1 = segment.StartDistance + segment.Length * a1
							local t0 = math.clamp(dist0 / totalLen, 0.0, 1.0)
							local t1 = math.clamp(dist1 / totalLen, 0.0, 1.0)
							y0 = bridgeStartY + (bridgeEndY - bridgeStartY) * t0 + BRIDGE_ARCH_HEIGHT_STUDS * math.sin(math.pi * t0)
							y1 = bridgeStartY + (bridgeEndY - bridgeStartY) * t1 + BRIDGE_ARCH_HEIGHT_STUDS * math.sin(math.pi * t1)
							local tMid = (t0 + t1) * 0.5
							if tileIndex % 2 == 1 and tMid > 0.15 and tMid < 0.85 then
								placeBridgePier(position, (y0 + y1) * 0.5, sampleGroundY(position.X, position.Y, raycastParams))
							end
						else
							-- Shared endpoint heights guarantee zero vertical stair-step between consecutive tiles
							y0 = sampleGroundY(p0.X, p0.Y, raycastParams)
							y1 = sampleGroundY(p1.X, p1.Y, raycastParams)
						end
						if not placeRoadStrip(
							pair,
							road.WidthStuds,
							string.format("OSM_%d_%03d_%02d", road.WayId, segIndex, subIndex),
							position,
							segDir,
							subLen + 0.35,
							antiZFightY,
							y0,
							y1,
							road.IsBridge
						) then
							warn("[JakartaRoadSurfaceBuilder] Stopped because a required WorldAreas folder is missing.")
							return false, moduleCount, junctionCount
						end
						if moduleCount % YIELD_EVERY_MODULES == 0 then
							task.wait()
						end
					elseif isNearTollway(position) then
						skippedTollway += 1
					end
				end
				prevDir = segDir
			end
		end
	end

	for _, rail: RailwayRecord in JakartaRoadNetworkData.Railways do
		local segments, _ = buildPathSegments(rail.Points)
		for segIndex, segment in segments do
			if segment.Length >= MIN_SEGMENT_STUDS then
				local railDir = (segment.B - segment.A).Unit
				local subCount = math.max(1, math.ceil(segment.Length / STRAIGHT_LENGTH_STUDS))
				local subLen = segment.Length / subCount
				for subIndex = 1, subCount do
					local alpha = (subIndex - 0.5) / subCount
					local position = segment.A:Lerp(segment.B, alpha)
					if not placeRailwayStrip(
						string.format("RAIL_%d_%03d_%02d", rail.WayId, segIndex, subIndex),
						position,
						railDir,
						subLen
					) then
						warn("[JakartaRoadSurfaceBuilder] Stopped because a required WorldAreas folder is missing.")
						return false, moduleCount, junctionCount
					end
					if moduleCount % YIELD_EVERY_MODULES == 0 then
						task.wait()
					end
				end
			end
		end
	end

	for index, position in JakartaRoadNetworkData.FourWayJunctions do
		if not isNearTollway(position) then
			local junctionDir = findJunctionDirection(position)
			local beforePos = position - junctionDir * 16.0
			local afterPos = position + junctionDir * 16.0
			local beforeY = sampleGroundY(beforePos.X, beforePos.Y, raycastParams)
			local afterY = sampleGroundY(afterPos.X, afterPos.Y, raycastParams)
			local centerY = sampleGroundY(position.X, position.Y, raycastParams)
			local centerCFrame = makeRoadCFrame(
				position,
				junctionDir,
				centerY,
				beforeY,
				afterY,
				32.0,
				0.008
			)
			clearTerrainAboveRoad(centerCFrame, 64.0, 64.0)
			if placePair(templates.Junction24, string.format("Junction_%03d", index), centerCFrame, position) then
				junctionCount += 1
			else
				warn("[JakartaRoadSurfaceBuilder] Stopped because a required WorldAreas folder is missing.")
				return false, moduleCount, junctionCount
			end
		else
			skippedTollway += 1
		end
	end

	for index, tj: ThreeWayJunction in JakartaRoadNetworkData.ThreeWayJunctions do
		if not isNearTollway(tj.Pos) then
			local mainDir = tj.MainDir.Unit
			local right2D = Vector2.new(mainDir.Y, -mainDir.X)
			-- Flip mainDir if +X (right2D) points opposite to the branch arm
			if tj.BranchDir:Dot(right2D) < 0.0 then
				mainDir = -mainDir
			end
			local beforePos = tj.Pos - mainDir * 16.0
			local afterPos = tj.Pos + mainDir * 16.0
			local beforeY = sampleGroundY(beforePos.X, beforePos.Y, raycastParams)
			local afterY = sampleGroundY(afterPos.X, afterPos.Y, raycastParams)
			local centerY = sampleGroundY(tj.Pos.X, tj.Pos.Y, raycastParams)
			local centerCFrame = makeRoadCFrame(
				tj.Pos,
				mainDir,
				centerY,
				beforeY,
				afterY,
				32.0,
				0.045
			)
			clearTerrainAboveRoad(centerCFrame, 64.0, 64.0)
			-- Offset +10 studs for 24-stud main (+11.5 for 18-stud main) to match the T-junction MeshPart bbox center
			local isMain18 = tj.MainWidth < 24 and tj.BranchWidth < 24
			local tPair = if isMain18
				then templates.TJunction18
				elseif tj.BranchWidth >= 24 then templates.TJunction24
				else templates.TBranch24x18
			local xOffset = if isMain18 then 11.5 else 10.0
			local tCFrame = centerCFrame * CFrame.new(xOffset, 0.0, 0.0)
			if placePair(tPair, string.format("TJunction_%03d", index), tCFrame, tj.Pos) then
				junctionCount += 1
			else
				warn("[JakartaRoadSurfaceBuilder] Stopped because a required WorldAreas folder is missing.")
				return false, moduleCount, junctionCount
			end
		else
			skippedTollway += 1
		end
	end

	for index, mj: MixedFourWayJunction in JakartaRoadNetworkData.MixedFourWayJunctions do
		if not isNearTollway(mj.Pos) then
			local mainDir = mj.MainDir.Unit
			local beforePos = mj.Pos - mainDir * 16.0
			local afterPos = mj.Pos + mainDir * 16.0
			local beforeY = sampleGroundY(beforePos.X, beforePos.Y, raycastParams)
			local afterY = sampleGroundY(afterPos.X, afterPos.Y, raycastParams)
			local centerY = sampleGroundY(mj.Pos.X, mj.Pos.Y, raycastParams)
			local centerCFrame = makeRoadCFrame(
				mj.Pos,
				mainDir,
				centerY,
				beforeY,
				afterY,
				32.0,
				0.025
			)
			clearTerrainAboveRoad(centerCFrame, 64.0, 64.0)
			if placePair(templates.Junction24x18, string.format("MixedJunction_%03d", index), centerCFrame, mj.Pos) then
				junctionCount += 1
			else
				warn("[JakartaRoadSurfaceBuilder] Stopped because a required WorldAreas folder is missing.")
				return false, moduleCount, junctionCount
			end
		else
			skippedTollway += 1
		end
	end

	for index, yb: ThreeWayJunction in JakartaRoadNetworkData.YBranches do
		if not isNearTollway(yb.Pos) then
			local mainDir = yb.MainDir.Unit
			local right2D = Vector2.new(mainDir.Y, -mainDir.X)
			local isRightBranch = yb.BranchDir:Dot(right2D) > 0.0
			local beforePos = yb.Pos - mainDir * 16.0
			local afterPos = yb.Pos + mainDir * 16.0
			local beforeY = sampleGroundY(beforePos.X, beforePos.Y, raycastParams)
			local afterY = sampleGroundY(afterPos.X, afterPos.Y, raycastParams)
			local centerY = sampleGroundY(yb.Pos.X, yb.Pos.Y, raycastParams)
			local centerCFrame = makeRoadCFrame(
				yb.Pos,
				mainDir,
				centerY,
				beforeY,
				afterY,
				32.0,
				0.042
			)
			clearTerrainAboveRoad(centerCFrame, 40.0, 58.0)

			local yPair: RoadPair
			local bboxLocalOffset: Vector3
			local extraYaw = 0.0
			if yb.MainWidth >= 24 and yb.BranchWidth >= 24 then
				yPair = templates.YBranch24
				bboxLocalOffset = Vector3.new(5.775, 0.0, 2.13)
				if not isRightBranch then
					extraYaw = -math.rad(25.0)
				end
			elseif yb.MainWidth >= 24 and yb.BranchWidth < 24 then
				if isRightBranch then
					yPair = templates.YBranch24x18
					bboxLocalOffset = Vector3.new(4.42, 0.0, 1.495)
				else
					yPair = templates.YBranch24
					bboxLocalOffset = Vector3.new(5.775, 0.0, 2.13)
					extraYaw = -math.rad(25.0)
				end
			else
				yPair = templates.YBranch18
				bboxLocalOffset = Vector3.new(5.92, 0.0, 1.495)
				if not isRightBranch then
					extraYaw = -math.rad(25.0)
				end
			end

			local yCFrame = centerCFrame * CFrame.Angles(0.0, extraYaw, 0.0) * CFrame.new(bboxLocalOffset)
			if placePair(yPair, string.format("YBranch_%03d", index), yCFrame, yb.Pos) then
				junctionCount += 1
			else
				warn("[JakartaRoadSurfaceBuilder] Stopped because a required WorldAreas folder is missing.")
				return false, moduleCount, junctionCount
			end
		else
			skippedTollway += 1
		end
	end

	local remainingChunkKeys = {}
	for key in activeChunks do
		table.insert(remainingChunkKeys, key)
	end
	for _, key in remainingChunkKeys do
		flushChunk(key)
	end

	worldAreasRoot:SetAttribute("JakartaRoadSurfaceKitVersion", BUILD_VERSION)
	worldAreasRoot:SetAttribute("JakartaRoadSurfaceModuleCount", moduleCount)
	worldAreasRoot:SetAttribute("JakartaRoadSurfaceJunctionCount", junctionCount)
	worldAreasRoot:SetAttribute("JakartaRoadSurfaceTollwaySkips", skippedTollway)
	print(string.format(
		"[JakartaRoadSurfaceBuilder] Built %d road modules, %d marked four-way junctions, skipped %d tollway-adjacent placements.",
		moduleCount,
		junctionCount,
		skippedTollway
	))
	return true, moduleCount, junctionCount
end

local TERRAIN_PBR_SPECS = table.freeze({
	{ Name = TERRAIN_ASPHALT_VARIANT_NAME, Base = Enum.Material.Asphalt, Tile = 16, Color = "120321849076075", Normal = "98198768975332", Rough = "98029470566971" },
	{ Name = "JakartaTerrainGrass", Base = Enum.Material.Grass, Tile = 16, Color = "138817859377254", Normal = "82415840015586", Rough = "116442056636203" },
	{ Name = "JakartaTerrainLeafyGrass", Base = Enum.Material.LeafyGrass, Tile = 16, Color = "84980144017248", Normal = "78786682367380", Rough = "110776485146695" },
	{ Name = "JakartaTerrainGround", Base = Enum.Material.Ground, Tile = 16, Color = "138378949832165", Normal = "128054874027742", Rough = "86010911107667" },
	{ Name = "JakartaTerrainRock", Base = Enum.Material.Rock, Tile = 20, Color = "73383724117846", Normal = "71087035884580", Rough = "139769672646289" },
	{ Name = "JakartaTerrainBasalt", Base = Enum.Material.Basalt, Tile = 20, Color = "116551187646395", Normal = "94932944638413", Rough = "71057407537493" },
	{ Name = "JakartaTerrainMud", Base = Enum.Material.Mud, Tile = 16, Color = "95762904846710", Normal = "86758116447534", Rough = "138690648376835" },
	{ Name = "JakartaTerrainCrackedLava", Base = Enum.Material.CrackedLava, Tile = 20, Color = "80362348195876", Normal = "135406178980012", Rough = "130009349228872" },
})

local function applyAllTerrainPbr()
	-- MaterialVariant.BaseMaterial and SetBaseMaterialOverride require Plugin capability (Edit mode only).
	if RunService:IsRunning() then
		return
	end
	for _, spec in TERRAIN_PBR_SPECS do
		local existing = MaterialService:FindFirstChild(spec.Name)
		local variant: MaterialVariant
		if existing and existing:IsA("MaterialVariant") then
			variant = existing
		else
			variant = Instance.new("MaterialVariant")
			variant.Name = spec.Name
			variant.Parent = MaterialService
		end
		variant.BaseMaterial = spec.Base
		variant.ColorMap = "rbxassetid://" .. spec.Color
		variant.NormalMap = "rbxassetid://" .. spec.Normal
		variant.RoughnessMap = "rbxassetid://" .. spec.Rough
		variant.StudsPerTile = spec.Tile
		variant.MaterialPattern = Enum.MaterialPattern.Organic
		MaterialService:SetBaseMaterialOverride(spec.Base, spec.Name)
	end
end

local function clearRoadFolders(worldAreasRoot: Folder): number
	local removed = 0
	for _, areaName in ZoneConfig.AreaFolderOrder do
		local area = worldAreasRoot:FindFirstChild(areaName)
		if area and area:IsA("Folder") then
			local previous = area:FindFirstChild(ROAD_ROOT_NAME)
			if previous then
				previous:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

function JakartaRoadSurfaceBuilder.BuildInEditor(worldAreasRoot: Folder): (boolean, number, number)
	applyAllTerrainPbr()
	if not ENABLE_NON_TOLL_ROAD_MESHES then
		local removed = clearRoadFolders(worldAreasRoot)
		worldAreasRoot:SetAttribute("JakartaRoadSurfaceKitVersion", BUILD_VERSION)
		worldAreasRoot:SetAttribute("JakartaRoadSurfaceModuleCount", 0)
		worldAreasRoot:SetAttribute("JakartaRoadSurfaceJunctionCount", 0)
		worldAreasRoot:SetAttribute("JakartaRoadSurfaceTollwaySkips", 0)
		print(string.format("[JakartaRoadSurfaceBuilder] Removed %d non-toll road folders; applied Asphalt PBR terrain material.", removed))
		return true, 0, 0
	end
	if not hasRoadTerrain() then
		return false, 0, 0
	end
	local templates = resolveTemplates()
	if not templates then
		return false, 0, 0
	end
	return buildIntoWorld(worldAreasRoot, templates)
end

function JakartaRoadSurfaceBuilder.EnsureBuilt(worldAreasRoot: Folder): (boolean, number, number)
	applyAllTerrainPbr()
	if worldAreasRoot:GetAttribute("JakartaRoadSurfaceKitVersion") == BUILD_VERSION then
		return true, 0, 0
	end
	return JakartaRoadSurfaceBuilder.BuildInEditor(worldAreasRoot)
end

return table.freeze(JakartaRoadSurfaceBuilder)
