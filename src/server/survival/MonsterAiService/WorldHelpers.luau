--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))
local ServerRoot = script.Parent.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local ZoneService = require(script.Parent.Parent:WaitForChild("ZoneService"))
local Types = require(script.Parent.Types)

type LimbName = Types.LimbName
type MonsterRuntime = Types.MonsterRuntime
type MonsterSpeciesDef = Types.MonsterSpeciesDef
type ServiceState = Types.ServiceState

local ATTR = SurvivalTypes.Attributes
local WENDIGO_POSE_ATTR = "WendigoAnimPose"
local WENDIGO_ENRAGE_ATTR = "WendigoEnraged"

local MELEE_HIT_LIMBS: { LimbName } = table.freeze({
	"UpperTorso",
	"LeftUpperArm",
	"RightUpperArm",
	"LeftUpperLeg",
	"RightUpperLeg",
})
local SLAM_CHARGE_LIMBS: { LimbName } = table.freeze({
	"UpperTorso",
	"LowerTorso",
	"LeftUpperLeg",
	"RightUpperLeg",
})

local SHELTER_BUFFER_STUDS = 7.5
local REGEN_IDLE_DELAY_SEC = 14.0
local REGEN_PER_SEC = 18.0
local ACID_GRAVITY = 32.0

local VISOR_IDLE = Color3.fromRGB(255, 168, 54)
local VISOR_GOLIATH_IDLE = Color3.fromRGB(255, 130, 32)
local VISOR_GOLIATH_MAGMA = Color3.fromRGB(255, 84, 18)
local VISOR_WENDIGO_IDLE = Color3.fromRGB(230, 38, 34)
local VISOR_WENDIGO_OVERDRIVE = Color3.fromRGB(255, 78, 22)
local VISOR_MELEE = Color3.fromRGB(255, 42, 56)
local VISOR_SHRIEK = Color3.fromRGB(255, 118, 24)
local VISOR_SPIT = Color3.fromRGB(148, 248, 56)
local VISOR_DEAD = Color3.fromRGB(52, 56, 62)


local SHELTER_BUFFER_STUDS = 7.5
local REGEN_IDLE_DELAY_SEC = 14.0
local REGEN_PER_SEC = 18.0
local ACID_GRAVITY = 32.0

local WorldHelpers = {
	ATTR = ATTR,
	WENDIGO_POSE_ATTR = WENDIGO_POSE_ATTR,
	WENDIGO_ENRAGE_ATTR = WENDIGO_ENRAGE_ATTR,
	MELEE_HIT_LIMBS = MELEE_HIT_LIMBS,
	SLAM_CHARGE_LIMBS = SLAM_CHARGE_LIMBS,
	SHELTER_BUFFER_STUDS = SHELTER_BUFFER_STUDS,
	REGEN_IDLE_DELAY_SEC = REGEN_IDLE_DELAY_SEC,
	REGEN_PER_SEC = REGEN_PER_SEC,
	ACID_GRAVITY = ACID_GRAVITY,
	VISOR_IDLE = VISOR_IDLE,
	VISOR_GOLIATH_IDLE = VISOR_GOLIATH_IDLE,
	VISOR_GOLIATH_MAGMA = VISOR_GOLIATH_MAGMA,
	VISOR_WENDIGO_IDLE = VISOR_WENDIGO_IDLE,
	VISOR_WENDIGO_OVERDRIVE = VISOR_WENDIGO_OVERDRIVE,
	VISOR_MELEE = VISOR_MELEE,
	VISOR_SHRIEK = VISOR_SHRIEK,
	VISOR_SPIT = VISOR_SPIT,
	VISOR_DEAD = VISOR_DEAD,
}

function WorldHelpers.bind(state: ServiceState)
local function getMonsterFolder(): Folder
	local existing = state.MonsterFolder
	if existing and existing.Parent == Workspace then
		return existing
	end
	local found = Workspace:FindFirstChild(MonsterConfig.FolderName)
	if found and found:IsA("Folder") then
		state.MonsterFolder = found
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = MonsterConfig.FolderName
	folder.Parent = Workspace
	state.MonsterFolder = folder
	return folder
end

local function findOriginPosition(): Vector3
	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		return spawnLoc.Position
	end
	for _, desc in Workspace:GetDescendants() do
		if desc:IsA("SpawnLocation") then
			return desc.Position
		end
	end
	return Vector3.new(0, 1, 0)
end

local function sampleGroundHit(worldXZ: Vector3, fallbackY: number, maxStartOffset: number?): (number, Vector3)
	local excludes: { Instance } = {}
	local mFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
	if mFolder then
		table.insert(excludes, mFolder)
	end
	local dFolder = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
	if dFolder then
		table.insert(excludes, dFolder)
	end
	local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zFolder then
		table.insert(excludes, zFolder)
	end
	local debris = Workspace:FindFirstChild("SeveredLimbDebris")
	if debris then
		table.insert(excludes, debris)
	end

	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(excludes, player.Character)
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true

	local originY = if maxStartOffset
		then (fallbackY + maxStartOffset)
		else math.max(fallbackY + 180.0, 420.0)
	local rayLen = if maxStartOffset then -(maxStartOffset + 24.0) else -560.0
	local origin = Vector3.new(worldXZ.X, originY, worldXZ.Z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, rayLen, 0), params)
	if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide) then
		return hit.Position.Y, hit.Normal
	end
	if Workspace.Terrain:CountCells() > 1000 then
		return JakartaTerrainData.SampleHeight(worldXZ.X, worldXZ.Z), Vector3.new(0, 1, 0)
	end
	return fallbackY, Vector3.new(0, 1, 0)
end

local function sampleGroundY(worldXZ: Vector3, fallbackY: number): number
	local y = sampleGroundHit(worldXZ, fallbackY)
	return y
end

local spawnRng = Random.new()

local SPECIES_AREA_POOLS: { [string]: { Vector3 } } = table.freeze({
	StalkerHound = table.freeze({
		Vector3.new(-70, 84, 2480),
		Vector3.new(80, 84, 2475),
		Vector3.new(-2650, 82, 2380),
		Vector3.new(-1150, 74, 2120),
		Vector3.new(2680, 62, 2240),
		Vector3.new(42, 44, 1756),
		Vector3.new(-3120, 68, -460),
		Vector3.new(1680, 44, -920),
	}),
	RukoLurker = table.freeze({
		Vector3.new(-2420, 86, 2540),
		Vector3.new(-980, 72, 1780),
		Vector3.new(1480, 48, 2260),
		Vector3.new(2920, 56, 2980),
		Vector3.new(-1620, 68, 420),
		Vector3.new(420, 48, -240),
		Vector3.new(2940, 46, 480),
	}),
	WendigoWalker = table.freeze({
		Vector3.new(-1680, 78, 1460),
		Vector3.new(-160, 74, 2280),
		Vector3.new(190, 72, 2200),
		Vector3.new(2740, 52, 1360),
		Vector3.new(-2120, 64, -180),
		Vector3.new(-540, 54, -520),
		Vector3.new(1420, 42, 240),
		Vector3.new(-3240, 56, -1950),
		Vector3.new(2480, 58, -3120),
	}),
	ArmoredBehemoth = table.freeze({
		Vector3.new(-2840, 62, 180),
		Vector3.new(-218, 64, 146),
		Vector3.new(968, 52, -396),
		Vector3.new(2860, 48, -280),
		Vector3.new(-1580, 58, -740),
		Vector3.new(-1420, 48, -1720),
		Vector3.new(1380, 46, -1840),
	}),
	CiliwungCrawler = table.freeze({
		Vector3.new(1740, 18, 2960),
		Vector3.new(1865, 20, 1785),
		Vector3.new(3480, 26, 2860),
		Vector3.new(2105, -10, 645),
		Vector3.new(2280, -8, -420),
	}),
	CinderGoliath = table.freeze({
		Vector3.new(-220, -10, -2565),
		Vector3.new(-2150, 46, -2420),
		Vector3.new(1920, 52, -2380),
		Vector3.new(-2850, 64, -3360),
		Vector3.new(640, 42, -3180),
	}),
})

local function pickRandomizedSpawnPosition(
	anchorPos: Vector3,
	maxScatterRadius: number,
	species: MonsterSpeciesDef,
	areaPool: { Vector3 }?
): Vector3
	if maxScatterRadius <= 1.0 then
		return anchorPos
	end

	local hasJakartaTerrain = Workspace.Terrain:CountCells() > 1000
	local excludes: { Instance } = {}
	local mFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
	if mFolder then
		table.insert(excludes, mFolder)
	end
	local dFolder = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
	if dFolder then
		table.insert(excludes, dFolder)
	end
	local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zFolder then
		table.insert(excludes, zFolder)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(excludes, player.Character)
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = species.Id ~= "CiliwungCrawler"

	local minR = math.min(20.0, maxScatterRadius * 0.25)
	for _ = 1, 18 do
		local chosenAnchor = anchorPos
		local angle = spawnRng:NextNumber(0.0, math.pi * 2.0)
		local dist = spawnRng:NextNumber(minR, maxScatterRadius)
		local candX = chosenAnchor.X + math.cos(angle) * dist
		local candZ = chosenAnchor.Z + math.sin(angle) * dist
		local probe = Vector3.new(candX, chosenAnchor.Y, candZ)

		local zone = ZoneService.GetZoneAt(probe)
		if zone.Id == "SafeShelter" or zone.WatchtowerProtected then
			continue
		end

		local terrainY = if hasJakartaTerrain then JakartaTerrainData.SampleHeight(candX, candZ) else chosenAnchor.Y
		local originY = math.max(terrainY + 180.0, 420.0)
		local hit = Workspace:Raycast(Vector3.new(candX, originY, candZ), Vector3.new(0, -560, 0), params)
		if not hit then
			continue
		end
		if hit.Normal.Y < 0.72 then
			continue
		end
		-- Reject tall building roofs when spawning ground monsters
		if hit.Instance ~= Workspace.Terrain and hasJakartaTerrain and math.abs(hit.Position.Y - terrainY) > 14.0 then
			continue
		end

		local candPos = Vector3.new(candX, hit.Position.Y, candZ)
		local tooCloseToPlayer = false
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") and (hrp.Position - candPos).Magnitude < 32.0 then
				tooCloseToPlayer = true
				break
			end
		end
		if not tooCloseToPlayer then
			return candPos
		end
	end

	return anchorPos
end

local function isInsideOrNearShelter(pos: Vector3): boolean
	if ZoneService.GetZoneAt(pos).Id == "SafeShelter" then
		return true
	end
	for _, off in {
		Vector3.new(SHELTER_BUFFER_STUDS, 0, 0),
		Vector3.new(-SHELTER_BUFFER_STUDS, 0, 0),
		Vector3.new(0, 0, SHELTER_BUFFER_STUDS),
		Vector3.new(0, 0, -SHELTER_BUFFER_STUDS),
	} do
		if ZoneService.GetZoneAt(pos + off).Id == "SafeShelter" then
			return true
		end
	end
	return false
end

local function isValidPlayerTarget(player: Player?, allowSafeShelter: boolean?): (boolean, BasePart?)
	if not player or not player.Parent then
		return false, nil
	end
	local char = player.Character
	if not char or not char:IsDescendantOf(Workspace) then
		return false, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false, nil
	end
	if char:GetAttribute(LimbConfig.IsDeadAttribute) == true or LimbHealthService.IsDowned(char) then
		return false, nil
	end
	if allowSafeShelter ~= true and ZoneService.IsInSafeShelter(char) then
		return false, nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return false, nil
	end
	return true, hrp
end

local function isSpineCoreBroken(rt: MonsterRuntime): boolean
	local sc = rt.Components.SpineCore
	if sc and sc.Broken then
		return true
	end
	local rc = rt.Components.ReactorCore
	if rc and rc.Broken then
		return true
	end
	return false
end

local function isShoulderPlateBroken(rt: MonsterRuntime, isLeft: boolean): boolean
	local key = if isLeft then "LeftArmorPlate" else "RightArmorPlate"
	local comp = rt.Components[key]
	return comp ~= nil and comp.Broken
end


	return {
		spawnRng = spawnRng,
		SPECIES_AREA_POOLS = SPECIES_AREA_POOLS,
		getMonsterFolder = getMonsterFolder,
		findOriginPosition = findOriginPosition,
		sampleGroundY = sampleGroundY,
		sampleGroundHit = sampleGroundHit,
		pickRandomizedSpawnPosition = pickRandomizedSpawnPosition,
		isInsideOrNearShelter = isInsideOrNearShelter,
		isValidPlayerTarget = isValidPlayerTarget,
		isSpineCoreBroken = isSpineCoreBroken,
		isShoulderPlateBroken = isShoulderPlateBroken,
	}
end

return WorldHelpers
