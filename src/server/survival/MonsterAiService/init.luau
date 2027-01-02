--!strict

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))
local MonsterRigBuilder = require(script.Parent:WaitForChild("MonsterRigBuilder"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

local Types = require(script.Types)
local WorldHelpers = require(script.WorldHelpers)
local ATTR = WorldHelpers.ATTR

type MonsterSpeciesDef = Types.MonsterSpeciesDef
type MonsterSlot = Types.MonsterSlot
type SurvivalRemoteBundle = Types.SurvivalRemoteBundle

local MonsterAiService = {}

local serviceState: Types.ServiceState = {
	RemotesRef = nil,
	MonsterFolder = nil,
	Slots = {},
	AcidProjectiles = {},
}
local started = false

local wh = WorldHelpers.bind(serviceState)
local vfx = require(script.VfxAndProjectiles)(serviceState, wh)
local slotStep = require(script.SlotStep)(serviceState, wh, vfx)

local spawnRng = wh.spawnRng
local SPECIES_AREA_POOLS = wh.SPECIES_AREA_POOLS
local getMonsterFolder = wh.getMonsterFolder
local setPatrolHabitAttribute = slotStep.setPatrolHabitAttribute
local emitAggroSfxIfDue = slotStep.emitAggroSfxIfDue
local applySlotPose = slotStep.applySlotPose
local rememberTargetPos = slotStep.rememberTargetPos
local broadcastTelegraphCancel = vfx.broadcastTelegraphCancel

local function registerSlot(
	slotId: string,
	species: MonsterSpeciesDef,
	homePos: Vector3,
	patrolRadius: number,
	randomSpawnRadius: number?,
	areaPool: { Vector3 }?,
	startActive: boolean?
): MonsterSlot
	local scatterRadius = randomSpawnRadius or 0.0
	local shouldSpawn = if startActive == nil then true else startActive
	local initialHome = if shouldSpawn and scatterRadius > 1.0
		then wh.pickRandomizedSpawnPosition(homePos, scatterRadius, species, areaPool)
		else homePos
	local slot: MonsterSlot = {
		SlotId = slotId,
		Species = species,
		AnchorPosition = homePos,
		AreaPool = areaPool,
		RandomSpawnRadius = scatterRadius,
		HomePosition = initialHome,
		PatrolRadius = patrolRadius,
		Rig = nil,
		Runtime = nil,
		Phase = if shouldSpawn then "Patrol" else "Dead",
		Position = initialHome,
		Yaw = 0.0,
		StridePhase = 0.0,
		CurrentMoveSpeed = 0.0,
		LastReplicatedSpeed = -1.0,
		TargetPlayer = nil,
		TargetNpc = nil,
		PatrolGoal = initialHome,
		PatrolPlan = {},
		PatrolAngle = 0.0,
		PathWaypoints = {},
		PathIndex = 1,
		NextPathComputeAt = 0.0,
		LastPathGoal = nil,
		TrailPoints = {},
		NextTrailRecordAt = 0.0,
		PatrolWaiting = false,
		PatrolWaitUntil = 0.0,
		LastHabitAttr = "",
		PhaseStartAt = 0.0,
		PhaseDuration = 0.0,
		PhaseEndAt = 0.0,
		AimLocked = false,
		LockedSpitPos = initialHome,
		PounceStartPos = initialHome,
		PounceGoalPos = initialHome,
		NextMeleeAt = 0.0,
		NextChargeAt = 0.0,
		NextSpitAt = 0.0,
		NextPounceAt = 0.0,
		NextShriekAt = 0.0,
		NextTailLashAt = 0.0,
		Enraged = false,
		LungeDir = Vector3.new(0, 0, -1),
		FallRagdollUntil = 0.0,
		PendingFallDamage = 0.0,
		HitPlayersThisAttack = {},
		EvadedPlayersThisAttack = {},
		LastCombatAt = os.clock(),
		LastAggroSfxAt = -20.0,
		AlertExpiresAt = 0.0,
		AlertLeashBonus = 0.0,
		CorpseExpireAt = nil,
		RespawnAt = nil,
	}
	table.insert(serviceState.Slots, slot)
	if shouldSpawn then
		slotStep.spawnMonsterInSlot(slot)
	end
	return slot
end

local mapSlotsBySpecies: { [string]: { MonsterSlot } } = {}
local nextPopulationRerollAt = 0.0

local function computeTargetActive(maxCount: number): number
	if maxCount <= 1 then
		return maxCount
	end
	local isNight = Lighting:GetAttribute(DayNightConfig.Attributes.DayPhase) == "Night"
	if isNight then
		return maxCount
	end
	local minDay = math.max(1, math.ceil(maxCount * 0.80))
	return spawnRng:NextInteger(minDay, maxCount)
end

local function rerollSpeciesPopulations()
	for _, speciesSlots in mapSlotsBySpecies do
		local maxCount = #speciesSlots
		if maxCount <= 1 then
			continue
		end
		local targetActive = computeTargetActive(maxCount)
		local activeOrPending: { MonsterSlot } = {}
		local dormant: { MonsterSlot } = {}
		for _, sl in speciesSlots do
			if sl.Rig ~= nil or sl.RespawnAt ~= nil then
				table.insert(activeOrPending, sl)
			else
				table.insert(dormant, sl)
			end
		end
		local curCount = #activeOrPending
		if curCount < targetActive and #dormant > 0 then
			for i = #dormant, 2, -1 do
				local j = spawnRng:NextInteger(1, i)
				dormant[i], dormant[j] = dormant[j], dormant[i]
			end
			local need = math.min(targetActive - curCount, #dormant)
			for i = 1, need do
				slotStep.spawnMonsterInSlot(dormant[i])
			end
		elseif curCount > targetActive then
			-- Trim only queued respawns so live fights are never despawned mid-combat
			for _, sl in activeOrPending do
				if curCount <= targetActive then
					break
				end
				if sl.Rig == nil and sl.RespawnAt ~= nil then
					sl.RespawnAt = nil
					curCount -= 1
				end
			end
		end
	end
end

function MonsterAiService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	serviceState.RemotesRef = survivalRemotes
	getMonsterFolder()

	local customMarkers = CollectionService:GetTagged(MonsterConfig.SpawnMarkerTag)
	local spawnedCustom = 0
	for idx, inst in customMarkers do
		if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
			local rawSpecies = inst:GetAttribute(ATTR.MonsterSpecies)
			local species = if typeof(rawSpecies) == "string" then MonsterConfig.GetSpecies(rawSpecies) else nil
			if species then
				local patrolAttr = inst:GetAttribute("PatrolRadius")
				local defaultRadius = if species.Id == "ArmoredBehemoth" then 32.0 else 28.0
				local patrolRadius = if typeof(patrolAttr) == "number" and patrolAttr >= 24.0 then patrolAttr else defaultRadius
				local scatterRadius = if species.Id == "CiliwungCrawler" then 45.0 elseif species.DangerRing >= 3 then 70.0 else 85.0
				registerSlot("Marker_" .. tostring(idx), species, inst.Position, patrolRadius, scatterRadius)
				spawnedCustom += 1
			end
		end
	end

	if spawnedCustom == 0 then
		local origin = wh.findOriginPosition()
		local hasJakartaTerrain = Workspace.Terrain:CountCells() > 1000
		local groupedBySpecies: { [string]: { MonsterConfig.MonsterSpawnPoint } } = {}
		for _, sp in MonsterConfig.SpawnPoints do
			local list = groupedBySpecies[sp.SpeciesId]
			if not list then
				list = {}
				groupedBySpecies[sp.SpeciesId] = list
			end
			table.insert(list, sp)
		end

		for speciesId, list in groupedBySpecies do
			local species = MonsterConfig.GetSpecies(speciesId)
			if not species then
				continue
			end
			local maxCount = #list
			local targetActive = computeTargetActive(maxCount)
			-- Shuffle serviceState.Slots so different area serviceState.Slots activate across server runs
			local shuffled = table.clone(list)
			for i = #shuffled, 2, -1 do
				local j = spawnRng:NextInteger(1, i)
				shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
			end
			local pool = nil
			local scatterRadius = if species.Id == "CinderGoliath" then 0.0 elseif species.Id == "CiliwungCrawler" then 55.0 elseif species.DangerRing >= 3 then 85.0 else 65.0
			local registeredList: { MonsterSlot } = {}
			for idx, sp in shuffled do
				local homePos = if hasJakartaTerrain and sp.WorldPos
					then Vector3.new(
						sp.WorldPos.X,
						wh.sampleGroundY(sp.WorldPos, JakartaTerrainData.SampleHeight(sp.WorldPos.X, sp.WorldPos.Z)),
						sp.WorldPos.Z
					)
					else (origin + sp.Offset)
				local startActive = idx <= targetActive
				local sl = registerSlot(sp.Id, species, homePos, sp.PatrolRadius, scatterRadius, pool, startActive)
				table.insert(registeredList, sl)
			end
			mapSlotsBySpecies[speciesId] = registeredList
		end
		nextPopulationRerollAt = os.clock() + spawnRng:NextNumber(48.0, 75.0)
	end

	local lastStepErrAt = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		local clampedDt = math.min(dt, 0.08)
		local nowClock = os.clock()
		local nowServer = Workspace:GetServerTimeNow()
		if nextPopulationRerollAt > 0 and nowClock >= nextPopulationRerollAt then
			nextPopulationRerollAt = nowClock + spawnRng:NextNumber(48.0, 75.0)
			rerollSpeciesPopulations()
		end
		for _, slot in serviceState.Slots do
			local ok, err = pcall(slotStep.stepSlot, slot, clampedDt, nowClock, nowServer)
			if not ok and (nowClock - lastStepErrAt) >= 3.0 then
				lastStepErrAt = nowClock
				warn(string.format("[MonsterAiService] stepSlot error (%s): %s", slot.SlotId, tostring(err)))
			end
		end
		vfx.stepAcidProjectiles(clampedDt, nowClock)
	end)
end

function MonsterAiService.NotifyGunshotNoise(shooter: Player, noiseOrigin: Vector3, radiusStuds: number, _weaponId: string)
	if radiusStuds <= 0 or not shooter.Parent then
		return
	end
	local okShooter, shooterHrp = wh.isValidPlayerTarget(shooter)
	if not okShooter or not shooterHrp then
		return
	end
	if ZoneService.GetZoneAt(noiseOrigin).Id == "SafeShelter" then
		return
	end

	local nowClock = os.clock()
	local lurkerShriekOrigins: { Vector3 } = {}
	for _, slot in serviceState.Slots do
		local rig = slot.Rig
		local rt = slot.Runtime
		if not rig or not rt or not rt.Alive then
			continue
		end
		if slot.Phase == "Chase" and slot.TargetPlayer == shooter then
			if (noiseOrigin - slot.Position).Magnitude <= radiusStuds * wh.getSenseMult(slot) then
				if slot.Species.BlindAcousticOnly then
					slot.HeardUntil = math.max(slot.HeardUntil or 0.0, nowClock + MonsterConfig.LurkerKit.ShotHeardSec)
				end
				-- A hunter on a long detour must not turn around while the prey still gives itself away
				local homeToShooter = (shooterHrp.Position - slot.HomePosition).Magnitude
				if homeToShooter <= MonsterConfig.MaxAcousticLeashStuds then
					slot.AlertExpiresAt = math.max(slot.AlertExpiresAt, nowClock + MonsterConfig.GunshotInvestigateHoldSec)
					slot.AlertLeashBonus = math.max(slot.AlertLeashBonus, homeToShooter + 36.0)
				end
				rememberTargetPos(slot, noiseOrigin, nowClock)
			end
		end
		if slot.Phase == "Patrol" or slot.Phase == "Return" then
			local dist = (noiseOrigin - slot.Position).Magnitude
			if dist <= radiusStuds * wh.getSenseMult(slot) then
				local homeToShooter = (shooterHrp.Position - slot.HomePosition).Magnitude
				if homeToShooter <= MonsterConfig.MaxAcousticLeashStuds then
					slot.TargetPlayer = shooter
					slot.Phase = "Chase"
					slot.PatrolWaiting = false
					setPatrolHabitAttribute(slot, "None")
					slot.LastCombatAt = nowClock
					rememberTargetPos(slot, noiseOrigin, nowClock)
					slot.AlertExpiresAt = nowClock + MonsterConfig.GunshotInvestigateHoldSec
					slot.AlertLeashBonus = math.max(slot.AlertLeashBonus, homeToShooter + 36.0)
					emitAggroSfxIfDue(slot, rig, nowClock)
					if slot.Species.AlertHoundsOnLoudShot then
						rig.Model:SetAttribute("AcousticShriekAt", Workspace:GetServerTimeNow())
						table.insert(lurkerShriekOrigins, slot.Position)
					end
				end
			end
		end
	end

	-- RukoLurker shriek pulls nearby Hounds into hunting the loud shooter
	if #lurkerShriekOrigins > 0 then
		for _, shriekPos in lurkerShriekOrigins do
			for _, slot in serviceState.Slots do
				local rig = slot.Rig
				local rt = slot.Runtime
				if not rig or not rt or not rt.Alive then
					continue
				end
				if (slot.Species.Id == "StalkerHound" or slot.Species.Id == "NocturnalAlphaHound")
					and (slot.Phase == "Patrol" or slot.Phase == "Return")
				then
					if (shriekPos - slot.Position).Magnitude <= 110.0 then
						local homeToShooter = (shooterHrp.Position - slot.HomePosition).Magnitude
						if homeToShooter <= MonsterConfig.MaxAcousticLeashStuds + 40.0 then
							slot.TargetPlayer = shooter
							slot.Phase = "Chase"
							slot.PatrolWaiting = false
							setPatrolHabitAttribute(slot, "None")
							slot.LastCombatAt = nowClock
							rememberTargetPos(slot, noiseOrigin, nowClock)
							slot.AlertExpiresAt = nowClock + MonsterConfig.GunshotInvestigateHoldSec
							slot.AlertLeashBonus = math.max(slot.AlertLeashBonus, homeToShooter + 48.0)
							emitAggroSfxIfDue(slot, rig, nowClock)
						end
					end
				end
			end
		end
	end
end

function MonsterAiService.NotifyDecoyLure(lurePos: Vector3, radiusStuds: number): number
	if radiusStuds <= 0 or wh.isInsideOrNearShelter(lurePos) then
		return 0
	end
	local lured = 0
	local nowClock = os.clock()
	for _, slot in serviceState.Slots do
		local rig = slot.Rig
		local rt = slot.Runtime
		if not rig or not rt or not rt.Alive then
			continue
		end
		local dist = (lurePos - slot.Position).Magnitude
		if dist > radiusStuds then
			continue
		end
		local homeToLure = (lurePos - slot.HomePosition).Magnitude
		if homeToLure > MonsterConfig.MaxAcousticLeashStuds then
			continue
		end
		if slot.Phase == "Patrol" or slot.Phase == "Return" then
			local gy = wh.sampleGroundY(lurePos, slot.Position.Y - rig.HipHeight)
			slot.Phase = "Patrol"
			slot.TargetPlayer = nil
			slot.PatrolWaiting = false
			slot.PatrolGoal = Vector3.new(lurePos.X, gy + rig.HipHeight, lurePos.Z)
			slot.AlertExpiresAt = nowClock + 12.0
			slot.AlertLeashBonus = math.max(slot.AlertLeashBonus, homeToLure + 24.0)
			setPatrolHabitAttribute(slot, "None")
			emitAggroSfxIfDue(slot, rig, nowClock)
			lured += 1
		end
	end
	return lured
end

local devMonsterSeq = 0

function MonsterAiService.SpawnDevMonster(speciesId: string, spawnPos: Vector3, yawRad: number, aiMode: string): Model?
	local species = MonsterConfig.GetSpecies(speciesId)
	if not species then
		return nil
	end
	local normalizedMode = if aiMode == "FreezeStill" or aiMode == "PassivePatrol" then aiMode else "Hostile"
	devMonsterSeq += 1
	local slotId = string.format("Dev_%s_%d", speciesId, devMonsterSeq)
	local slot: MonsterSlot = {
		SlotId = slotId,
		Species = species,
		AnchorPosition = spawnPos,
		AreaPool = nil,
		RandomSpawnRadius = 0.0,
		HomePosition = spawnPos,
		PatrolRadius = 14.0,
		Rig = nil,
		Runtime = nil,
		Position = spawnPos,
		Yaw = yawRad,
		StridePhase = 0.0,
		CurrentMoveSpeed = 0.0,
		LastReplicatedSpeed = -1.0,
		Phase = "Patrol",
		TargetPlayer = nil,
		TargetNpc = nil,
		PatrolAngle = 0.0,
		PatrolGoal = spawnPos,
		PatrolPlan = {},
		PathWaypoints = {},
		PathIndex = 1,
		NextPathComputeAt = 0.0,
		LastPathGoal = nil,
		TrailPoints = {},
		NextTrailRecordAt = 0.0,
		PatrolWaiting = normalizedMode == "FreezeStill",
		PatrolWaitUntil = if normalizedMode == "FreezeStill" then (os.clock() + 9999.0) else 0.0,
		LastHabitAttr = "",
		PhaseStartAt = os.clock(),
		PhaseDuration = 0.0,
		PhaseEndAt = 0.0,
		AimLocked = false,
		LockedSpitPos = spawnPos,
		PounceStartPos = spawnPos,
		PounceGoalPos = spawnPos,
		NextMeleeAt = 0.0,
		NextChargeAt = 0.0,
		NextSpitAt = 0.0,
		NextPounceAt = 0.0,
		NextShriekAt = 0.0,
		NextTailLashAt = 0.0,
		Enraged = false,
		LungeDir = Vector3.new(0, 0, -1),
		FallRagdollUntil = 0.0,
		PendingFallDamage = 0.0,
		HitPlayersThisAttack = {},
		EvadedPlayersThisAttack = {},
		LastCombatAt = os.clock(),
		LastAggroSfxAt = -20.0,
		AlertExpiresAt = 0.0,
		AlertLeashBonus = 0.0,
		CorpseExpireAt = nil,
		RespawnAt = nil,
	}
	slotStep.spawnMonsterInSlot(slot)
	local rig = slot.Rig
	if rig and rig.Model then
		rig.Model:SetAttribute("DevSpawnedMonster", true)
		rig.Model:SetAttribute("DevAiMode", normalizedMode)
		slot.Yaw = yawRad
		applySlotPose(slot, os.clock(), Workspace:GetServerTimeNow(), 0.0)
	end
	table.insert(serviceState.Slots, slot)
	return if rig then rig.Model else nil
end

function MonsterAiService.ClearDevMonsters(): number
	local removed = 0
	for i = #serviceState.Slots, 1, -1 do
		local slot = serviceState.Slots[i]
		local rig = slot.Rig
		if string.sub(slot.SlotId, 1, 4) == "Dev_" or (rig and rig.Model and rig.Model:GetAttribute("DevSpawnedMonster") == true) then
			broadcastTelegraphCancel(slot)
			if rig and rig.Model then
				MonsterComponentService.UnregisterMonster(rig.Model)
				rig.Model:Destroy()
			end
			table.remove(serviceState.Slots, i)
			removed += 1
		end
	end
	return removed
end

local encMonsterSeq = 0

function MonsterAiService.SpawnEncounterMonster(
	speciesId: string,
	spawnPos: Vector3,
	yawRad: number,
	patrolRadius: number?,
	isCinderGoliathSupport: boolean?
): (string?, Model?)
	local species = MonsterConfig.GetSpecies(speciesId)
	if not species then
		return nil, nil
	end
	encMonsterSeq += 1
	local slotId = string.format("Enc_%s_%d", speciesId, encMonsterSeq)
	local slot: MonsterSlot = {
		SlotId = slotId,
		Species = species,
		AnchorPosition = spawnPos,
		AreaPool = nil,
		RandomSpawnRadius = 0.0,
		HomePosition = spawnPos,
		PatrolRadius = patrolRadius or 24.0,
		Rig = nil,
		Runtime = nil,
		Position = spawnPos,
		Yaw = yawRad,
		StridePhase = 0.0,
		CurrentMoveSpeed = 0.0,
		LastReplicatedSpeed = -1.0,
		Phase = "Patrol",
		TargetPlayer = nil,
		TargetNpc = nil,
		PatrolAngle = math.random() * math.pi * 2,
		PatrolGoal = spawnPos,
		PatrolPlan = {},
		PathWaypoints = {},
		PathIndex = 1,
		NextPathComputeAt = 0.0,
		LastPathGoal = nil,
		TrailPoints = {},
		NextTrailRecordAt = 0.0,
		PatrolWaiting = false,
		PatrolWaitUntil = 0.0,
		LastHabitAttr = "",
		PhaseStartAt = os.clock(),
		PhaseDuration = 0.0,
		PhaseEndAt = 0.0,
		AimLocked = false,
		LockedSpitPos = spawnPos,
		PounceStartPos = spawnPos,
		PounceGoalPos = spawnPos,
		NextMeleeAt = 0.0,
		NextChargeAt = 0.0,
		NextSpitAt = 0.0,
		NextPounceAt = 0.0,
		NextShriekAt = 0.0,
		NextTailLashAt = 0.0,
		Enraged = false,
		LungeDir = Vector3.new(0, 0, -1),
		FallRagdollUntil = 0.0,
		PendingFallDamage = 0.0,
		HitPlayersThisAttack = {},
		EvadedPlayersThisAttack = {},
		LastCombatAt = os.clock(),
		LastAggroSfxAt = -20.0,
		AlertExpiresAt = 0.0,
		AlertLeashBonus = 0.0,
		CorpseExpireAt = nil,
		RespawnAt = nil,
	}
	slotStep.spawnMonsterInSlot(slot)
	local rig = slot.Rig
	if rig and rig.Model then
		rig.Model:SetAttribute("DynamicEncounter", true)
		rig.Model:SetAttribute("CinderGoliathSupport", isCinderGoliathSupport == true)
		slot.Yaw = yawRad
		applySlotPose(slot, os.clock(), Workspace:GetServerTimeNow(), 0.0)
	end
	table.insert(serviceState.Slots, slot)
	return slotId, if rig then rig.Model else nil
end

function MonsterAiService.DespawnEncounterMonster(slotId: string): boolean
	for i = #serviceState.Slots, 1, -1 do
		local slot = serviceState.Slots[i]
		if slot.SlotId == slotId then
			broadcastTelegraphCancel(slot)
			local rig = slot.Rig
			if rig and rig.Model then
				MonsterComponentService.UnregisterMonster(rig.Model)
				rig.Model:Destroy()
			end
			table.remove(serviceState.Slots, i)
			return true
		end
	end
	return false
end

function MonsterAiService.GetActiveEncounterPositions(): { { SlotId: string, Position: Vector3, Alive: boolean } }
	local list = {}
	for _, slot in serviceState.Slots do
		if string.sub(slot.SlotId, 1, 4) == "Enc_" then
			local rt = slot.Runtime
			table.insert(list, {
				SlotId = slot.SlotId,
				Position = slot.Position,
				Alive = rt ~= nil and rt.Alive,
			})
		end
	end
	return list
end

function MonsterAiService.GetCinderGoliathStates(): {
	{ SlotId: string, Position: Vector3, Alive: boolean, HealthFraction: number }
}
	local list = {}
	for _, slot in serviceState.Slots do
		if slot.Species.Id ~= "CinderGoliath" then
			continue
		end
		local rt = slot.Runtime
		table.insert(list, {
			SlotId = slot.SlotId,
			Position = slot.Position,
			Alive = rt ~= nil and rt.Alive,
			HealthFraction = if rt and rt.Alive then rt.Health / math.max(rt.MaxHealth, 1.0) else 0.0,
		})
	end
	return list
end

function MonsterAiService.SpawnMonster(speciesId: string, spawnCF: CFrame): Model?
	local _, yawRad, _ = spawnCF:ToOrientation()
	return MonsterAiService.SpawnDevMonster(speciesId, spawnCF.Position, yawRad, "Hostile")
end

-- Ragdolls every monster in range and throws it; the slot resumes from where the body lands
function MonsterAiService.LaunchRadial(
	origin: Vector3,
	radiusStuds: number,
	ragdollSec: number,
	velocityAt: (Vector3) -> Vector3,
	immediate: boolean?
)
	for _, slot in serviceState.Slots do
		local rig = slot.Rig
		if not rig or not rig.Model.Parent then
			continue
		end
		local position = rig.LowerTorso.Position
		if (position - origin).Magnitude > radiusStuds + rig.HipHeight then
			continue
		end
		slot.FallRagdollUntil = os.clock() + ragdollSec
		local velocity = velocityAt(position) * (if slot.Species.Id == "CinderGoliath" then 0.5 else 1.0)
		local function applyLaunchVelocity()
			if not rig.Model.Parent then
				return
			end
			for _, part in rig.Model:GetDescendants() do
				if part:IsA("BasePart") and not part.Anchored then
					pcall(function()
						part:SetNetworkOwner(nil)
					end)
					part.AssemblyLinearVelocity = velocity
				end
			end
		end
		if immediate then
			-- Switch immediately to FullRagdoll so high-speed vehicle impacts launch on frame 0
			MonsterRigBuilder.SetPhysicsMode(
				rig,
				"FullRagdoll",
				rig.CrippledLeft,
				rig.CrippledRight
			)
			applyLaunchVelocity()
			task.defer(applyLaunchVelocity)
		else
			-- Wait for the AI step to switch the rig to FullRagdoll, otherwise AlignPosition cancels the launch
			task.delay(0.15, applyLaunchVelocity)
		end
	end
end

function MonsterAiService.ReportNoise(noiseOrigin: Vector3, radiusStuds: number, shooter: Player?)
	if shooter and shooter.Parent then
		MonsterAiService.NotifyGunshotNoise(shooter, noiseOrigin, radiusStuds, "External")
	end
end

function MonsterAiService.ApplyHit(
	monsterModel: Model,
	hitPart: BasePart?,
	baseDamage: number,
	ctx: {
		Attacker: Player?,
		DamageType: string?,
		IsCleanTear: boolean?,
		HitPosition: Vector3?,
	}?
): number
	local attacker = if ctx then ctx.Attacker else nil
	local isCleanTear = if ctx and (ctx.IsCleanTear == true or ctx.DamageType == "CleanTear") then true else false
	local tearPower = if isCleanTear then baseDamage * 1.45 else baseDamage * 0.6
	local hitPos = if ctx and ctx.HitPosition then ctx.HitPosition elseif hitPart then hitPart.Position else Vector3.zero
	local res = MonsterComponentService.ApplyHit(
		attacker,
		monsterModel,
		hitPart,
		baseDamage,
		tearPower,
		0.25,
		1.0,
		hitPos,
		Vector3.new(0, 1, 0),
		if ctx then ctx.DamageType else nil
	)
	return if res then res.DamageDealt else 0
end

return MonsterAiService
