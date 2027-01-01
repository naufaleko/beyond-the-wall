--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))

local MonsterAiService = require(script.Parent:WaitForChild("MonsterAiService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type ActiveEncounter = {
	SlotId: string,
	SpeciesId: string,
	SpawnPos: Vector3,
	CinderBossSlotId: string?,
	IsCinderGoliathSupport: boolean?,
}

local EncounterSpawnerService = {}

local started = false
local activeEncounters: { [string]: ActiveEncounter } = {}
local tickAccumulator = 0.0
local encRng = Random.new()
local maxDynamicEncounters = DayNightConfig.MaxDynamicEncounters or 8
local targetEncounterCap = encRng:NextInteger(math.max(4, math.floor(maxDynamicEncounters * 0.65)), maxDynamicEncounters)
local targetAlphaCap = encRng:NextInteger(2, DayNightConfig.MaxDynamicAlphaHounds)
local nextWaveRerollAt = 0.0
local cinderSupportStageByBoss: { [string]: number } = {}
local cinderSupportReadyAtByBoss: { [string]: number } = {}

type WeightedSpecies = { SpeciesId: string, Weight: number, PatrolRadius: number }

local craterCenter = JakartaTerrainData.Anchors.Ring3CraterCenter
local cinderArenaRadius = craterCenter.Radius + 36.0

local function isInsideCinderArena(pos: Vector3): boolean
	local offset = Vector3.new(pos.X - craterCenter.X, 0.0, pos.Z - craterCenter.Z)
	return offset.Magnitude < cinderArenaRadius
end

local ZONE_SPECIES_WEIGHTS: { [string]: { WeightedSpecies } } = table.freeze({
	Ring1Perimeter = table.freeze({
		{ SpeciesId = "RukoLurker", Weight = 40, PatrolRadius = 24.0 },
		{ SpeciesId = "StalkerHound", Weight = 35, PatrolRadius = 28.0 },
		{ SpeciesId = "WendigoWalker", Weight = 15, PatrolRadius = 32.0 },
		{ SpeciesId = "CiliwungCrawler", Weight = 10, PatrolRadius = 28.0 },
	}),
	Ring2Villages = table.freeze({
		{ SpeciesId = "RukoLurker", Weight = 25, PatrolRadius = 26.0 },
		{ SpeciesId = "WendigoWalker", Weight = 25, PatrolRadius = 34.0 },
		{ SpeciesId = "StalkerHound", Weight = 20, PatrolRadius = 30.0 },
		{ SpeciesId = "ArmoredBehemoth", Weight = 15, PatrolRadius = 36.0 },
		{ SpeciesId = "CiliwungCrawler", Weight = 15, PatrolRadius = 28.0 },
	}),
	SmugglerCamp = table.freeze({
		{ SpeciesId = "RukoLurker", Weight = 30, PatrolRadius = 24.0 },
		{ SpeciesId = "WendigoWalker", Weight = 25, PatrolRadius = 32.0 },
		{ SpeciesId = "CiliwungCrawler", Weight = 25, PatrolRadius = 28.0 },
		{ SpeciesId = "StalkerHound", Weight = 20, PatrolRadius = 28.0 },
	}),
	Ring3GroundZero = table.freeze({
		{ SpeciesId = "ArmoredBehemoth", Weight = 40, PatrolRadius = 38.0 },
		{ SpeciesId = "WendigoWalker", Weight = 35, PatrolRadius = 36.0 },
		{ SpeciesId = "RukoLurker", Weight = 25, PatrolRadius = 26.0 },
	}),
})

local function pickSpeciesForZone(zoneId: string): WeightedSpecies
	local pool = ZONE_SPECIES_WEIGHTS[zoneId] or ZONE_SPECIES_WEIGHTS.Ring1Perimeter
	local totalWeight = 0
	for _, entry in pool do
		totalWeight += entry.Weight
	end
	local roll = encRng:NextNumber(0, totalWeight)
	local accum = 0
	for _, entry in pool do
		accum += entry.Weight
		if roll <= accum then
			return entry
		end
	end
	return pool[1]
end

local BLOCKED_SPAWN_NAME_PARTS = {
	"Tollway",
	"Overpass",
	"Underpass",
	"TunnelBox",
	"TrenchWall",
	"TapalKuda",
	"CiliwungBridge",
	"CrossGirder",
	"Highway",
	"PierT",
}

local function isBlockedInfrastructure(inst: Instance?): boolean
	local cur: Instance? = inst
	local depth = 0
	while cur and cur ~= Workspace and depth < 4 do
		local name = cur.Name
		for _, part in BLOCKED_SPAWN_NAME_PARTS do
			if string.find(name, part, 1, true) ~= nil then
				return true
			end
		end
		cur = cur.Parent
		depth += 1
	end
	return false
end

local function buildSpawnRaycastParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludes: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(excludes, p.Character)
		end
	end
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	return params
end

local function sampleClearSpawnGround(pos: Vector3): (number?, boolean)
	local params = buildSpawnRaycastParams()
	local origin = Vector3.new(pos.X, pos.Y + 48, pos.Z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -140, 0), params)
	local groundY: number
	local groundInst: Instance? = nil
	if hit then
		if hit.Normal.Y < 0.72 then
			return nil, false
		end
		groundInst = hit.Instance
		groundY = hit.Position.Y
	else
		groundY = JakartaTerrainData.SampleHeight(pos.X, pos.Z)
	end

	-- Reject spawns under highway overpasses, tunnels, or low ceilings where tall monsters get stuck.
	local ceilingHit = Workspace:Raycast(Vector3.new(pos.X, groundY + 1.5, pos.Z), Vector3.new(0, 26.0, 0), params)
	if ceilingHit and ceilingHit.Instance.CanCollide then
		if ceilingHit.Distance < 24.0 or isBlockedInfrastructure(ceilingHit.Instance) then
			return nil, false
		end
	end
	if isBlockedInfrastructure(groundInst) and ceilingHit then
		return nil, false
	end

	-- Require horizontal clearance in 4 directions so monsters never spawn inside pillars or walls.
	local chestPos = Vector3.new(pos.X, groundY + 3.0, pos.Z)
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local wallHit = Workspace:Raycast(chestPos, dir * 6.5, params)
		if wallHit and wallHit.Instance.CanCollide then
			return nil, false
		end
	end

	return groundY, true
end

local function sampleGroundY(pos: Vector3): number
	local params = buildSpawnRaycastParams()
	local origin = Vector3.new(pos.X, pos.Y + 48, pos.Z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -140, 0), params)
	if hit then
		return hit.Position.Y
	end
	return JakartaTerrainData.SampleHeight(pos.X, pos.Z)
end

local function minDistanceToAnyPlayer(pos: Vector3): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			local d = (hrp.Position - pos).Magnitude
			if d < best then
				best = d
			end
		end
	end
	return best
end

local function minDistanceToAnyMonster(pos: Vector3): number
	local best = math.huge
	for _, enc in activeEncounters do
		local d = (enc.SpawnPos - pos).Magnitude
		if d < best then
			best = d
		end
	end
	local monsterFolder = Workspace:FindFirstChild("SurvivalMonsters")
	local containers: { Instance } = { Workspace }
	if monsterFolder then
		table.insert(containers, monsterFolder)
	end
	for _, container in containers do
		for _, child in container:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("IsMonster") == true and child:GetAttribute("MonsterAlive") ~= false then
				local mPos = child:GetPivot().Position
				local d = (mPos - pos).Magnitude
				if d < best then
					best = d
				end
			end
		end
	end
	return best
end

local function pickSpawnPosNearPlayer(anchorPos: Vector3): Vector3?
	local minSpacing = DayNightConfig.MinMonsterSpacingStuds or 95.0
	for _ = 1, 18 do
		local angle = math.random() * math.pi * 2
		local dist = DayNightConfig.SpawnMinDistStuds
			+ math.random() * (DayNightConfig.SpawnMaxDistStuds - DayNightConfig.SpawnMinDistStuds)
		local candX = anchorPos.X + math.cos(angle) * dist
		local candZ = anchorPos.Z + math.sin(angle) * dist
		local candProbe = Vector3.new(candX, anchorPos.Y, candZ)
		local zone = ZoneService.GetZoneAt(candProbe)
		-- Allow Ring 1 Perimeter spawns (WatchtowerProtected is for PvP crime flags, not blocking Ring 1 monsters).
		if zone.Id ~= "SafeShelter" then
			local gy, isClear = sampleClearSpawnGround(candProbe)
			if isClear and gy then
				local worldPos = Vector3.new(candX, gy + 2.8, candZ)
				if not isInsideCinderArena(worldPos)
					and minDistanceToAnyPlayer(worldPos) >= DayNightConfig.SpawnMinDistStuds * 0.85
					and minDistanceToAnyMonster(worldPos) >= minSpacing
				then
					return worldPos
				end
			end
		end
	end
	return nil
end

local function pickCinderSupportSpawn(bossPos: Vector3): (Vector3?, number?)
	for _ = 1, 8 do
		local angle = encRng:NextNumber(0.0, math.pi * 2.0)
		local radius = encRng:NextNumber(46.0, 68.0)
		local x = bossPos.X + math.cos(angle) * radius
		local z = bossPos.Z + math.sin(angle) * radius
		local probe = Vector3.new(x, bossPos.Y, z)
		local groundY = sampleGroundY(probe)
		local spawnPos = Vector3.new(x, groundY + 2.8, z)
		if isInsideCinderArena(spawnPos) and minDistanceToAnyPlayer(spawnPos) >= 12.0 then
			local toBoss = Vector3.new(bossPos.X - x, 0.0, bossPos.Z - z)
			local yaw = math.atan2(-toBoss.X, -toBoss.Z)
			return spawnPos, yaw
		end
	end
	return nil, nil
end

local function countCinderSupports(bossSlotId: string): number
	local count = 0
	for _, enc in activeEncounters do
		if enc.IsCinderGoliathSupport and enc.CinderBossSlotId == bossSlotId then
			count += 1
		end
	end
	return count
end

local function stepCinderSupportWaves()
	local nowClock = os.clock()
	for _, boss in MonsterAiService.GetCinderGoliathStates() do
		local stage = cinderSupportStageByBoss[boss.SlotId] or 0
		if not boss.Alive then
			cinderSupportStageByBoss[boss.SlotId] = 0
			cinderSupportReadyAtByBoss[boss.SlotId] = 0.0
			continue
		end

		local threshold = if stage == 0 then 0.70 elseif stage == 1 then 0.35 else 0.0
		if stage >= 2 or boss.HealthFraction > threshold or nowClock < (cinderSupportReadyAtByBoss[boss.SlotId] or 0.0) then
			continue
		end

		if minDistanceToAnyPlayer(boss.Position) > DayNightConfig.DespawnDistStuds then
			continue
		end
		if countCinderSupports(boss.SlotId) >= 2 then
			cinderSupportStageByBoss[boss.SlotId] = stage + 1
			cinderSupportReadyAtByBoss[boss.SlotId] = nowClock + 28.0
			continue
		end

		local spawnPos, yaw = pickCinderSupportSpawn(boss.Position)
		if not spawnPos or not yaw then
			continue
		end
		local speciesId = if stage == 0 then "WendigoWalker" else "RukoLurker"
		local patrolRadius = if stage == 0 then 28.0 else 24.0
		local slotId = MonsterAiService.SpawnEncounterMonster(speciesId, spawnPos, yaw, patrolRadius, true)
		if not slotId then
			continue
		end
		activeEncounters[slotId] = {
			SlotId = slotId,
			SpeciesId = speciesId,
			SpawnPos = spawnPos,
			CinderBossSlotId = boss.SlotId,
			IsCinderGoliathSupport = true,
		}

		cinderSupportStageByBoss[boss.SlotId] = stage + 1
		cinderSupportReadyAtByBoss[boss.SlotId] = nowClock + 28.0
	end
end

local function stepSpawner()
	local nowClock = os.clock()
	if nowClock >= nextWaveRerollAt then
		nextWaveRerollAt = nowClock + encRng:NextNumber(40.0, 65.0)
		targetEncounterCap = encRng:NextInteger(math.max(4, math.floor(maxDynamicEncounters * 0.65)), maxDynamicEncounters)
		targetAlphaCap = encRng:NextInteger(1, DayNightConfig.MaxDynamicAlphaHounds)
	end
	local isNight = Lighting:GetAttribute(DayNightConfig.Attributes.DayPhase) == "Night"

	-- Reconcile active encounter slots with MonsterAiService & despawn distant ones (> 390 studs)
	local liveMap: { [string]: Vector3 } = {}
	for _, rec in MonsterAiService.GetActiveEncounterPositions() do
		liveMap[rec.SlotId] = rec.Position
	end

	local generalCount = 0
	local alphaCount = 0
	for slotId, enc in activeEncounters do
		local livePos = liveMap[slotId]
		if not livePos then
			activeEncounters[slotId] = nil
			continue
		end
		local nearestDist = minDistanceToAnyPlayer(livePos)
		local expiredDayAlpha = (enc.SpeciesId == "NocturnalAlphaHound") and not isNight and nearestDist > 75.0
		if nearestDist > DayNightConfig.DespawnDistStuds or expiredDayAlpha then
			MonsterAiService.DespawnEncounterMonster(slotId)
			activeEncounters[slotId] = nil
		else
			if enc.SpeciesId == "NocturnalAlphaHound" then
				alphaCount += 1
			else
				generalCount += 1
			end
		end
	end
	stepCinderSupportWaves()

	-- Pick eligible players outside SafeShelter to populate ring encounters
	local roamers: { BasePart } = {}
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hrp and hrp:IsA("BasePart") and hum and hum.Health > 0 then
			if ZoneService.GetZoneAt(hrp.Position).Id ~= "SafeShelter" then
				table.insert(roamers, hrp)
			end
		end
	end

	if #roamers == 0 then
		return
	end

	-- Spawn at most 1 well-spaced monster per tick so encounters trickle in naturally instead of clumping.
	local spawnBudget = math.min(1, math.max(0, targetEncounterCap - generalCount))
	for _ = 1, spawnBudget do
		local anchor = roamers[math.random(1, #roamers)]
		local pos = pickSpawnPosNearPlayer(anchor.Position)
		if pos then
			local spawnZone = ZoneService.GetZoneAt(pos)
			local chosen = pickSpeciesForZone(spawnZone.Id)
			local slotId = MonsterAiService.SpawnEncounterMonster(chosen.SpeciesId, pos, math.random() * math.pi * 2, chosen.PatrolRadius)
			if slotId then
				activeEncounters[slotId] = {
					SlotId = slotId,
					SpeciesId = chosen.SpeciesId,
					SpawnPos = pos,
					CinderBossSlotId = nil,
					IsCinderGoliathSupport = false,
				}
			end
		end
	end

	local anchor = roamers[math.random(1, #roamers)]

	if isNight and alphaCount < targetAlphaCap then
		local pos = pickSpawnPosNearPlayer(anchor.Position)
		if pos then
			local slotId = MonsterAiService.SpawnEncounterMonster("NocturnalAlphaHound", pos, math.random() * math.pi * 2, 28.0)
			if slotId then
				activeEncounters[slotId] = {
					SlotId = slotId,
					SpeciesId = "NocturnalAlphaHound",
					SpawnPos = pos,
					CinderBossSlotId = nil,
					IsCinderGoliathSupport = false,
				}
			end
		end
	end
end

function EncounterSpawnerService.Start()
	if started then
		return
	end
	started = true
	-- Trigger initial encounter wave quickly once a player steps outside Safe Shelter.
	tickAccumulator = math.max(0.0, DayNightConfig.SpawnerTickSec - 1.5)

	RunService.Heartbeat:Connect(function(dt: number)
		tickAccumulator += dt
		if tickAccumulator < DayNightConfig.SpawnerTickSec then
			return
		end
		tickAccumulator = 0.0
		stepSpawner()
	end)
end

return EncounterSpawnerService
