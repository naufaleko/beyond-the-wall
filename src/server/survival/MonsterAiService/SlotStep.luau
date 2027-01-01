--!strict

local Lighting = game:GetService("Lighting")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local ProceduralMonsterAnim = require(SurvivalShared:WaitForChild("ProceduralMonsterAnim"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))
local MonsterComponentService = require(script.Parent.Parent:WaitForChild("MonsterComponentService"))
local MonsterRigBuilder = require(script.Parent.Parent:WaitForChild("MonsterRigBuilder"))

local Types = require(script.Parent.Types)
local WorldHelpers = require(script.Parent.WorldHelpers)
local SmartNavFactory = require(script.Parent.SmartNav)
local KitCommonFactory = require(script.Parent.KitCommon)
local HoundKitFactory = require(script.Parent.HoundKit)
local AlphaKitFactory = require(script.Parent.AlphaKit)
local LurkerKitFactory = require(script.Parent.LurkerKit)
local CrawlerKitFactory = require(script.Parent.CrawlerKit)
local BehemothKitFactory = require(script.Parent.BehemothKit)

type BuiltMonsterRig = Types.BuiltMonsterRig
type LimbName = Types.LimbName
type MonsterRuntime = Types.MonsterRuntime
type MonsterSlot = Types.MonsterSlot
type ServiceState = Types.ServiceState

local ATTR = WorldHelpers.ATTR
local WENDIGO_POSE_ATTR = WorldHelpers.WENDIGO_POSE_ATTR
local WENDIGO_ENRAGE_ATTR = WorldHelpers.WENDIGO_ENRAGE_ATTR
local MELEE_HIT_LIMBS = WorldHelpers.MELEE_HIT_LIMBS
local SLAM_CHARGE_LIMBS = WorldHelpers.SLAM_CHARGE_LIMBS
local REGEN_IDLE_DELAY_SEC = WorldHelpers.REGEN_IDLE_DELAY_SEC
local REGEN_PER_SEC = WorldHelpers.REGEN_PER_SEC

return function(state: ServiceState, wh: any, vfx: any)
local smartNav = SmartNavFactory(state, wh)

local function isDevSlot(slot: MonsterSlot): boolean
	return string.sub(slot.SlotId, 1, 4) == "Dev_"
end

local function setAlertState(slot: MonsterSlot, alertState: string)
	local rig = slot.Rig
	if rig and rig.Model.Parent and rig.Model:GetAttribute("MonsterAlertState") ~= alertState then
		rig.Model:SetAttribute("MonsterAlertState", alertState)
	end
end

local function setPatrolHabitAttribute(slot: MonsterSlot, habitName: string)
	if slot.LastHabitAttr == habitName then
		return
	end
	slot.LastHabitAttr = habitName
	local rig = slot.Rig
	if rig and rig.Model.Parent then
		rig.Model:SetAttribute(ATTR.MonsterPatrolHabit, habitName)
	end
end

local function pickPatrolPoint(slot: MonsterSlot): Vector3
	local effRadius = math.max(26.0, slot.PatrolRadius)
	local bestCandidate = slot.HomePosition
	local bestDist = -1.0
	local isDevSpawn = string.sub(slot.SlotId, 1, 4) == "Dev_"

	for attempt = 1, 10 do
		local stepArc = math.rad(115.0 + math.random() * 90.0)
		local candidateAngle = slot.PatrolAngle + stepArc + (attempt - 1) * 0.45
		local radial = effRadius * (0.76 + math.random() * 0.22)
		local candidate = slot.HomePosition + Vector3.new(math.cos(candidateAngle) * radial, 0, math.sin(candidateAngle) * radial)
		if isDevSpawn or not wh.isInsideOrNearShelter(candidate) then
			local segDist = Vector3.new(candidate.X - slot.Position.X, 0, candidate.Z - slot.Position.Z).Magnitude
			if segDist >= 22.0 then
				slot.PatrolAngle = candidateAngle % (math.pi * 2.0)
				return candidate
			elseif segDist > bestDist then
				bestDist = segDist
				bestCandidate = candidate
				slot.PatrolAngle = candidateAngle % (math.pi * 2.0)
			end
		end
	end
	return bestCandidate
end

local function applySlotPose(slot: MonsterSlot, nowClock: number, nowServer: number, speedRatio: number)
	local rig = slot.Rig
	local rt = slot.Runtime
	if not rig or not rt or not rig.Model.Parent then
		return
	end

	local bodyPitch = 0.0
	local bodyRoll = 0.0
	local collapseRatio = 0.0
	local coilBackOffset = Vector3.zero
	local windupFrac = if slot.PhaseDuration > 0.05
		then math.clamp((nowClock - slot.PhaseStartAt) / slot.PhaseDuration, 0.0, 1.0)
		else 0.0
	local easeCoil = 1.0 - (1.0 - windupFrac) * (1.0 - windupFrac)

	local desiredMode: MonsterRigBuilder.MonsterPhysicsMode = "ActiveWalk"
	local leftBroken = rt.Components.LeftLegTendon ~= nil and rt.Components.LeftLegTendon.Broken
	local rightBroken = rt.Components.RightLegTendon ~= nil and rt.Components.RightLegTendon.Broken
	local isCollapsedNow = rt.Alive and (nowServer < rt.CollapseUntil)
	if rig.Model:GetAttribute("LegCollapsed") ~= isCollapsedNow then
		rig.Model:SetAttribute("LegCollapsed", isCollapsedNow)
	end

	if not rt.Alive then
		collapseRatio = 1.0
		desiredMode = "FullRagdoll"
	elseif isCollapsedNow then
		collapseRatio = if slot.Species.Id == "CinderGoliath" then 0.45 else 0.90
		desiredMode = if slot.Species.Id == "CinderGoliath" then "Stumble" else "FullRagdoll"
	elseif nowServer < rt.StaggeredUntil then
		desiredMode = "Stumble"
		bodyPitch = math.rad(-10)
		bodyRoll = math.sin(nowServer * 20.0) * math.rad(11)
	elseif slot.Phase == "TelegraphMelee" then
		local isSlam = slot.Species.MeleeLungeSpeed <= 1.0
		bodyPitch = math.rad(if isSlam then (16 * easeCoil) else (-6 * easeCoil))
		coilBackOffset = Vector3.new(0, 0.0, (if rig.IsBipedal then 0.65 else 1.15) * easeCoil)
	elseif slot.Phase == "Lunging" or slot.Phase == "SlashCombo2" then
		bodyPitch = math.rad(-8)
	elseif slot.Phase == "TelegraphPounce" then
		coilBackOffset = Vector3.new(0, 0.0, 1.15 * easeCoil)
	elseif slot.Phase == "TelegraphCharge" then
		bodyPitch = math.rad(-8 * easeCoil)
		coilBackOffset = Vector3.new(0, 0.0, 1.65 * easeCoil)
	elseif slot.Phase == "Charging" then
		bodyPitch = math.rad(-6)
	elseif slot.Phase == "TelegraphSpit" then
		bodyPitch = math.rad(14 * easeCoil)
		coilBackOffset = Vector3.new(0, 0.0, 0.85 * easeCoil)
	end

	if rt.Alive and nowClock < slot.FallRagdollUntil then
		desiredMode = "FullRagdoll"
	end

	if rt.Alive and rig.PhysicsMode == "FullRagdoll" and desiredMode ~= "FullRagdoll" then
		local landed = rig.LowerTorso.Position
		if not wh.isInsideOrNearShelter(landed) then
			local gy = wh.sampleGroundY(landed, slot.Position.Y - rig.HipHeight)
			slot.Position = Vector3.new(landed.X, gy + rig.HipHeight, landed.Z)
		end
	end

	local rootCF = CFrame.new(slot.Position) * CFrame.Angles(0, slot.Yaw, 0) * CFrame.new(coilBackOffset)
	local actualMoveSpeed = speedRatio * slot.Species.MoveSpeed
	if not rt.Alive or desiredMode == "FullRagdoll" then
		actualMoveSpeed = 0.0
	end
	if math.abs(actualMoveSpeed - slot.LastReplicatedSpeed) > 0.15 or (actualMoveSpeed == 0.0 and slot.LastReplicatedSpeed ~= 0.0) then
		slot.LastReplicatedSpeed = actualMoveSpeed
		rig.Model:SetAttribute(ATTR.MonsterMoveSpeed, actualMoveSpeed)
	end

	MonsterRigBuilder.ApplyPose(
		rig,
		rootCF,
		slot.StridePhase,
		speedRatio,
		bodyPitch,
		bodyRoll,
		collapseRatio,
		rt.Crippled,
		desiredMode,
		leftBroken,
		rightBroken
	)
end

local function emitAggroSfxIfDue(slot: MonsterSlot, rig: BuiltMonsterRig, nowClock: number)
	local bundle = state.RemotesRef
	if bundle and (nowClock - slot.LastAggroSfxAt) >= 6.0 then
		slot.LastAggroSfxAt = nowClock
		bundle.MonsterEvent:FireAllClients("Aggro", rig.Model, rig.HeadPivot.Position, slot.Species.Id)
	end
end

local lastKnownTargetPos: { [MonsterSlot]: Vector3 } = {}
local lastSeenTargetAt: { [MonsterSlot]: number } = {}

-- Every switch into Chase needs this, otherwise a target behind cover counts as lost on the next step
local function rememberTargetPos(slot: MonsterSlot, targetPos: Vector3, nowClock: number)
	lastKnownTargetPos[slot] = targetPos
	lastSeenTargetAt[slot] = nowClock
end

local function spawnMonsterInSlot(slot: MonsterSlot)
	if slot.RandomSpawnRadius > 1.0 then
		slot.HomePosition = wh.pickRandomizedSpawnPosition(slot.AnchorPosition, slot.RandomSpawnRadius, slot.Species, slot.AreaPool)
	end
	local groundY = wh.sampleGroundY(slot.HomePosition, slot.HomePosition.Y)
	local startYaw = math.random() * math.pi * 2
	local hipHeight = MonsterRigBuilder.GetHipHeight(slot.Species)
	local startPos = Vector3.new(slot.HomePosition.X, groundY + hipHeight, slot.HomePosition.Z)
	local tempCF = CFrame.new(startPos) * CFrame.Angles(0, startYaw, 0)
	local rig = MonsterRigBuilder.Build(slot.Species, slot.SlotId, tempCF)
	startPos = Vector3.new(slot.HomePosition.X, groundY + rig.HipHeight, slot.HomePosition.Z)

	rig.Model.Parent = wh.getMonsterFolder()
	pcall(function()
		rig.Root:SetNetworkOwner(nil)
		rig.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end)
	rig.Root.AssemblyLinearVelocity = Vector3.zero
	rig.Root.AssemblyAngularVelocity = Vector3.zero
	local nowClock = os.clock()

	slot.Rig = rig
	slot.Position = startPos
	slot.Yaw = startYaw
	slot.StridePhase = 0.0
	slot.CurrentMoveSpeed = 0.0
	slot.LastReplicatedSpeed = -1.0
	slot.Phase = "Patrol"
	slot.TargetPlayer = nil
	slot.PatrolAngle = math.random() * math.pi * 2.0
	slot.PatrolPlan = { pickPatrolPoint(slot), pickPatrolPoint(slot), pickPatrolPoint(slot) }
	slot.PatrolGoal = slot.PatrolPlan[1]
	table.remove(slot.PatrolPlan, 1)
	table.insert(slot.TrailPoints, Vector3.new(startPos.X, groundY, startPos.Z))
	slot.NextTrailRecordAt = nowClock + 0.8
	rig.Model:SetAttribute("TrackTrailCount", 1)
	rig.Model:SetAttribute("TrackTrail_1", Vector3.new(startPos.X, groundY, startPos.Z))
	rig.Model:SetAttribute("TrackGoalPos", slot.PatrolGoal)
	rig.Model:SetAttribute("TrackNextPos1", slot.PatrolPlan[1])
	rig.Model:SetAttribute("TrackNextPos2", slot.PatrolPlan[2])
	rig.Model:SetAttribute("MonsterAlertState", "None")
	slot.PatrolWaiting = false
	slot.PatrolWaitUntil = 0.0
	slot.LastHabitAttr = ""
	setPatrolHabitAttribute(slot, "None")
	vfx.setWendigoPose(slot, "None")
	slot.PhaseStartAt = nowClock
	slot.PhaseDuration = 0.0
	slot.PhaseEndAt = 0.0
	slot.AimLocked = false
	slot.LockedSpitPos = startPos
	slot.PounceStartPos = startPos
	slot.PounceGoalPos = startPos
	slot.NextMeleeAt = 0.0
	slot.NextChargeAt = 0.0
	slot.NextSpitAt = 0.0
	slot.NextPounceAt = 0.0
	slot.NextShriekAt = nowClock + 4.0
	slot.NextTailLashAt = 0.0
	slot.Enraged = false
	slot.LungeDir = Vector3.new(0, 0, -1)
	slot.FallRagdollUntil = 0.0
	slot.PendingFallDamage = 0.0
	table.clear(slot.HitPlayersThisAttack)
	table.clear(slot.EvadedPlayersThisAttack)
	slot.LastCombatAt = nowClock
	slot.LastAggroSfxAt = -20.0
	slot.AlertExpiresAt = 0.0
	slot.AlertLeashBonus = 0.0
	slot.CorpseExpireAt = nil
	slot.RespawnAt = nil

	slot.Runtime = MonsterComponentService.RegisterMonster(
		rig,
		slot.Species,
		slot.SlotId,
		function(_model: Model, _killer: Player?)
			slot.Phase = "Dead"
			slot.TargetPlayer = nil
			vfx.syncWendigoOverdriveVfx(slot, false)
			vfx.broadcastTelegraphCancel(slot)
			applySlotPose(slot, os.clock(), Workspace:GetServerTimeNow(), 0.0)
			slot.CorpseExpireAt = os.clock() + slot.Species.CorpseLifetimeSec
		end,
		function(_model: Model, attacker: Player?)
			local nowHit = os.clock()
			slot.LastCombatAt = nowHit
			local aiMode = rig.Model:GetAttribute("DevAiMode")
			if attacker and (aiMode == nil or aiMode == "Hostile") and (slot.Phase == "Patrol" or slot.Phase == "Return") then
				local ok, attackerHrp = wh.isValidPlayerTarget(attacker, isDevSlot(slot))
				if ok and attackerHrp then
					slot.TargetPlayer = attacker
					slot.Phase = "Chase"
					rememberTargetPos(slot, attackerHrp.Position, nowHit)
					emitAggroSfxIfDue(slot, rig, nowHit)
				end
			end
		end
	)

	applySlotPose(slot, nowClock, Workspace:GetServerTimeNow(), 0.0)
end

local function isPlayerActivelyScentBleeding(player: Player, nowServer: number): boolean
	local char = player.Character
	if not char then
		return false
	end
	if char:GetAttribute(LimbConfig.IsBleedingAttribute) ~= true then
		return false
	end
	local adrenUntil = char:GetAttribute(ATTR.AdrenalineSuppressUntil)
	if typeof(adrenUntil) == "number" and nowServer < adrenUntil then
		return false
	end
	return true
end

local function getEffectiveLeashRange(slot: MonsterSlot, nowClock: number): number
	if nowClock < slot.AlertExpiresAt then
		return math.min(MonsterConfig.MaxAcousticLeashStuds, slot.Species.LeashRange + slot.AlertLeashBonus)
	end
	return slot.Species.LeashRange
end

local MEMORY_HOLD_SEC = 7.0
local PACK_ALERT_RADIUS = 52.0

local function hasLineOfSight(slot: MonsterSlot, targetHrp: BasePart): boolean
	local rig = slot.Rig
	if not rig then
		return false
	end
	local eyeOffsetY = math.max(1.6, rig.HipHeight * 0.55 + 0.55)
	local origin = slot.Position + Vector3.new(0, eyeOffsetY, 0)
	local baseDelta = targetHrp.Position - origin
	if baseDelta.Magnitude < 1.2 then
		return true
	end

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
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(excludes, p.Character)
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true

	-- Check head/upper-chest first so slopes, curbs, and low cover do not falsely blind monsters
	local highDelta = (targetHrp.Position + Vector3.new(0, 1.75, 0)) - origin
	local hitHigh = Workspace:Raycast(origin, highDelta, params)
	if not hitHigh or not (hitHigh.Instance == Workspace.Terrain or hitHigh.Instance.CanCollide) then
		return true
	end
	local hitMid = Workspace:Raycast(origin, baseDelta + Vector3.new(0, 0.25, 0), params)
	if not hitMid or not (hitMid.Instance == Workspace.Terrain or hitMid.Instance.CanCollide) then
		return true
	end
	return false
end

local function computeHearingRange(player: Player, hrp: BasePart, isProne: boolean, isCrouching: boolean): number
	local vel = hrp.AssemblyLinearVelocity
	local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	if isProne then
		return if horizSpeed > 1.5 then 5.0 else 3.2
	elseif isCrouching then
		return if horizSpeed > 4.0 then 9.5 else 5.5
	end
	if horizSpeed >= 13.5 then
		return 38.0
	elseif horizSpeed >= 4.5 then
		return 18.0
	end
	return 8.5
end

-- What a blind species can hear of this player right now, in studs
local function blindHearingRange(slot: MonsterSlot, player: Player, hrp: BasePart): number
	local char = player.Character
	local isProne = char ~= nil and char:GetAttribute("SurvivalProneToggled") == true
	local isCrouching = char ~= nil and char:GetAttribute(ATTR.IsWalkToggled) == true
	local kit = MonsterConfig.LurkerKit
	local range = computeHearingRange(player, hrp, isProne, isCrouching) * kit.HearMult * wh.getSenseMult(slot)
	-- Freezing has to hide the player from a hunter without eyes, or beating the sonar is worth nothing
	if hrp.AssemblyLinearVelocity.Magnitude < kit.Sonar.StillSpeed then
		return math.min(range, kit.StillHeardStuds)
	end
	return range
end

local function alertNearbyPack(sourceSlot: MonsterSlot, target: Player, targetPos: Vector3, nowClock: number)
	for _, other in state.Slots do
		if other == sourceSlot or not other.Rig or not other.Runtime or not other.Runtime.Alive then
			continue
		end
		local otherMode = other.Rig.Model:GetAttribute("DevAiMode")
		if otherMode == "FreezeStill" or otherMode == "PassivePatrol" then
			continue
		end
		if other.Phase ~= "Patrol" and other.Phase ~= "Return" then
			continue
		end
		if (other.Position - sourceSlot.Position).Magnitude <= PACK_ALERT_RADIUS then
			local ok = wh.isValidPlayerTarget(target, isDevSlot(other))
			if ok then
				other.TargetPlayer = target
				other.TargetNpc = nil
				other.Phase = "Chase"
				other.PatrolWaiting = false
				setPatrolHabitAttribute(other, "None")
				other.LastCombatAt = nowClock
				other.AlertExpiresAt = math.max(other.AlertExpiresAt, nowClock + 8.0)
				other.AlertLeashBonus = math.max(other.AlertLeashBonus, 36.0)
				rememberTargetPos(other, targetPos, nowClock)
				emitAggroSfxIfDue(other, other.Rig, nowClock)
			end
		end
	end
end

local function computeLeadAimPos(slot: MonsterSlot, hrp: BasePart, leadSec: number): Vector3
	local vel = hrp.AssemblyLinearVelocity
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local offset = flatVel * leadSec
	if offset.Magnitude > 6.5 then
		offset = offset.Unit * 6.5
	end
	return hrp.Position + offset
end

local function findNearestTarget(slot: MonsterSlot): (Player?, BasePart?, number)
	local nowClock = os.clock()
	local nowServer = Workspace:GetServerTimeNow()
	local effectiveLeash = getEffectiveLeashRange(slot, nowClock)
	local allowShelter = isDevSlot(slot)
	local rt = slot.Runtime
	if rt and rt.LastAttacker then
		local ok, hrp = wh.isValidPlayerTarget(rt.LastAttacker, allowShelter)
		if ok and hrp then
			local dist = (hrp.Position - slot.Position).Magnitude
			if dist <= effectiveLeash then
				return rt.LastAttacker, hrp, dist
			end
		end
	end

	local bestPlayer: Player? = nil
	local bestHrp: BasePart? = nil
	local bestScoreDist = math.huge
	local tracksBloodScent = slot.Species.Id == "StalkerHound" or slot.Species.Id == "NocturnalAlphaHound"
	local isNightPhase = Lighting:GetAttribute(DayNightConfig.Attributes.DayPhase) == "Night"
	local fwd = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
	local senseMult = wh.getSenseMult(slot)

	for _, player in Players:GetPlayers() do
		local ok, hrp = wh.isValidPlayerTarget(player, allowShelter)
		if ok and hrp then
			local toPlayer = hrp.Position - slot.Position
			local dist = toPlayer.Magnitude
			local scentMult = if tracksBloodScent and isPlayerActivelyScentBleeding(player, nowServer)
				then MonsterConfig.BloodScentAggroMult
				else 1.0
			local flashlightOn = player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true
			local stealthMult = if isNightPhase and not flashlightOn and not slot.Species.BlindAcousticOnly
				then DayNightConfig.FlashlightOffNightStealthMult
				else 1.0
			local isProne = player.Character ~= nil and player.Character:GetAttribute("SurvivalProneToggled") == true
			local isCrouching = player.Character ~= nil and player.Character:GetAttribute(ATTR.IsWalkToggled) == true
			local crouchMult = if isProne then 0.35 elseif isCrouching then 0.52 else 1.0

			-- 360-deg hearing & close-proximity sense catches approaching/flanking players even behind the monster
			local hearRange = computeHearingRange(player, hrp, isProne, isCrouching) * senseMult
			local closeSenseRange = (if isProne then 4.5 elseif isCrouching then 8.5 else 14.0) * senseMult
			local hasLos = if dist <= math.max(slot.Species.AggroRange * scentMult, closeSenseRange)
				then (slot.Species.BlindAcousticOnly or scentMult > 1.0 or hasLineOfSight(slot, hrp))
				else false
			local heardOrClose = dist <= hearRange or dist <= 6.5 or (dist <= closeSenseRange and hasLos)

			-- Directional FOV vision cone (full range in front, reduced peripheral; heightened during Return)
			local flatTo = Vector3.new(toPlayer.X, 0, toPlayer.Z)
			local facingDot = if flatTo.Magnitude > 0.1 then flatTo.Unit:Dot(fwd) else 1.0
			local fovMult = if slot.Species.BlindAcousticOnly or scentMult > 1.0
				then 1.0
				elseif facingDot >= 0.20 then 1.0
				elseif facingDot >= -0.35 then 0.72
				elseif slot.Phase == "Return" then 0.45
				else 0.0

			local maxVisualDetect = slot.Species.AggroRange * scentMult * stealthMult * crouchMult * fovMult * senseMult
			local detectedBySight = (dist < maxVisualDetect) and hasLos

			if slot.Species.BlindAcousticOnly then
				heardOrClose = dist <= math.max(6.5, blindHearingRange(slot, player, hrp))
				detectedBySight = false
			end

			if (heardOrClose or detectedBySight) and dist < bestScoreDist then
				bestScoreDist = dist
				bestPlayer = player
				bestHrp = hrp
				if scentMult > 1.0 and dist > slot.Species.AggroRange then
					slot.AlertExpiresAt = math.max(slot.AlertExpiresAt, nowClock + 9.0)
					slot.AlertLeashBonus = math.max(slot.AlertLeashBonus, dist + 32.0)
				end
			end
		end
	end
	return bestPlayer, bestHrp, bestScoreDist
end

local function turnToward(currentYaw: number, deltaXZ: Vector3, turnRateRad: number, dt: number): number
	if deltaXZ.Magnitude < 0.05 then
		return currentYaw
	end
	local desired = math.atan2(-deltaXZ.X, -deltaXZ.Z)
	local diff = ((desired - currentYaw + math.pi) % (math.pi * 2)) - math.pi
	local maxStep = turnRateRad * dt
	return currentYaw + math.clamp(diff, -maxStep, maxStep)
end

local MIN_WALKABLE_NORMAL_Y = smartNav.MIN_WALKABLE_NORMAL_Y

local function resolvePathMoveDir(slot: MonsterSlot, goalPos: Vector3, nowClock: number): Vector3
	return smartNav.resolvePathDir(slot, goalPos, nowClock)
end

local function moveSlotAlong(slot: MonsterSlot, dirXZ: Vector3, speed: number, dt: number, ignoreOthers: boolean?): boolean
	local rig = slot.Rig
	if not rig or dirXZ.Magnitude < 1e-4 then
		return false
	end

	local sepVec = Vector3.zero
	for _, other in state.Slots do
		if not ignoreOthers and other ~= slot and other.Rig and other.Runtime and other.Runtime.Alive then
			local diff = Vector3.new(slot.Position.X - other.Position.X, 0, slot.Position.Z - other.Position.Z)
			local minSep = 3.2 * (slot.Species.Scale + other.Species.Scale)
			local d = diff.Magnitude
			if d < minSep then
				local pushDir = if d > 0.05 then (diff / d) else Vector3.new(1, 0, 0)
				sepVec += pushDir * ((minSep - d) / minSep) * 0.85
			end
		end
	end

	local moveDir = (dirXZ.Unit + sepVec)
	local safeDir = if moveDir.Magnitude > 1e-4 then moveDir.Unit else dirXZ.Unit
	local stepDist = speed * dt
	local currentGroundY = slot.Position.Y - rig.HipHeight
	local maxStepUp = math.max(3.5, rig.HipHeight * 0.85)

	local isDevSpawn = string.sub(slot.SlotId, 1, 4) == "Dev_"
	local craterCenter = JakartaTerrainData.Anchors.Ring3CraterCenter
	local arenaRadius = craterCenter.Radius + 36.0
	local isCinderArenaSupport = rig.Model:GetAttribute("CinderGoliathSupport") == true
	local restrictFromCinderArena = slot.Species.DangerRing >= 3
		and slot.Species.Id ~= "CinderGoliath"
		and not isCinderArenaSupport
	local obstacleParams = smartNav.buildObstacleRaycastParams()
	local bodyClearance = math.clamp(slot.Species.Scale * 1.25, 1.0, 2.4)
	local function tryStep(candDir: Vector3): (Vector3?, number?)
		if candDir.Magnitude < 1e-4 then
			return nil, nil
		end
		local unitDir = candDir.Unit
		-- Block moving deeper into waist-high/wall props while still allowing monsters to exit overlaps.
		if smartNav.probeHorizontalObstacle(slot, slot.Position, unitDir, stepDist + bodyClearance, obstacleParams, false) then
			return nil, nil
		end
		local candPos = slot.Position + candDir * stepDist
		if not isDevSpawn and wh.isInsideOrNearShelter(candPos) then
			return nil, nil
		end
		local toArena = Vector3.new(candPos.X - craterCenter.X, 0.0, candPos.Z - craterCenter.Z)
		if restrictFromCinderArena and toArena.Magnitude < arenaRadius then
			return nil, nil
		end
		local nearCraterRim = slot.Species.DangerRing >= 3
			and toArena.Magnitude < arenaRadius + 220.0
		local gy, hitNormal
		if nearCraterRim then
			gy, hitNormal = wh.sampleGroundHit(candPos, currentGroundY)
		else
			gy, hitNormal = wh.sampleGroundHit(candPos, currentGroundY, maxStepUp + 1.5)
		end
		if (gy - currentGroundY) > maxStepUp then
			return nil, nil
		end
		if gy > (currentGroundY + 0.35) and hitNormal.Y < MIN_WALKABLE_NORMAL_Y then
			return nil, nil
		end
		return candPos, gy
	end

	local chosenPos, groundY = tryStep(safeDir)
	if not chosenPos then
		-- Wall-slide along X or Z when blocked by a steep cliff or building wall.
		chosenPos, groundY = tryStep(Vector3.new(safeDir.X, 0, 0))
		if not chosenPos then
			chosenPos, groundY = tryStep(Vector3.new(0, 0, safeDir.Z))
		end
	end
	if not chosenPos or not groundY then
		return false
	end
	local fallDrop = currentGroundY - groundY
	if fallDrop >= 16.0 and slot.PendingFallDamage <= 0.0 then
		slot.PendingFallDamage = math.min(slot.Species.MaxHealth * 0.25, (fallDrop - 12.0) * 2.5)
		slot.FallRagdollUntil = os.clock() + 1.0
		slot.Position = Vector3.new(chosenPos.X, currentGroundY + rig.HipHeight, chosenPos.Z)
		MonsterRigBuilder.SetPhysicsMode(
			rig,
			"FullRagdoll",
			rig.CrippledLeft,
			rig.CrippledRight
		)
		rig.Model:PivotTo(CFrame.new(slot.Position) * CFrame.Angles(0.0, slot.Yaw, 0.0))
		slot.CurrentMoveSpeed = 0.0
		return true
	end
	slot.Position = Vector3.new(chosenPos.X, groundY + rig.HipHeight, chosenPos.Z)
	local strideLen = if rig.IsBipedal
		then math.clamp(7.8 + speed * 0.24, 8.2, 13.5)
		else ProceduralMonsterAnim.GetStrideLengthStuds(slot.Species.Id, speed)
	slot.StridePhase = (slot.StridePhase + (speed / strideLen) * math.pi * 2.0 * dt) % (math.pi * 2.0)
	return true
end

-- A howl sends Hounds at prey they have not seen themselves
local function joinHunt(slot: MonsterSlot, player: Player, targetPos: Vector3, nowClock: number)
	if slot.Phase ~= "Patrol" and slot.Phase ~= "Return" then
		return
	end
	slot.TargetPlayer = player
	slot.Phase = "Chase"
	slot.PatrolWaiting = false
	setPatrolHabitAttribute(slot, "None")
	slot.LastCombatAt = nowClock
	rememberTargetPos(slot, targetPos, nowClock)
	slot.AlertExpiresAt = nowClock + MonsterConfig.GunshotInvestigateHoldSec
	slot.AlertLeashBonus = math.max(slot.AlertLeashBonus, (targetPos - slot.HomePosition).Magnitude + 36.0)
end

local kitCommon = KitCommonFactory(state, wh, vfx, moveSlotAlong, turnToward)
local speciesKits: { [string]: any } = {
	StalkerHound = HoundKitFactory(wh, vfx, kitCommon, moveSlotAlong),
	NocturnalAlphaHound = AlphaKitFactory(state, vfx, kitCommon, moveSlotAlong, turnToward, joinHunt),
	RukoLurker = LurkerKitFactory(state, wh, vfx, kitCommon, moveSlotAlong, turnToward, hasLineOfSight, rememberTargetPos),
	CiliwungCrawler = CrawlerKitFactory(wh, vfx, kitCommon, moveSlotAlong, turnToward),
	ArmoredBehemoth = BehemothKitFactory(wh, vfx, kitCommon, smartNav, moveSlotAlong, turnToward),
}

local function syncFrenzyAttribute(slot: MonsterSlot, nowClock: number)
	local rig = slot.Rig
	local frenzied = kitCommon.isFrenzied(slot, nowClock)
	if rig and (rig.Model:GetAttribute("MonsterFrenzied") == true) ~= frenzied then
		rig.Model:SetAttribute("MonsterFrenzied", if frenzied then true else nil)
	end
end

local strafeDirBySlot: { [MonsterSlot]: number } = {}
local strafeFlipAtBySlot: { [MonsterSlot]: number } = {}

-- Head-first locomotion: 12-dir context steering around obstacles/slopes/cliffs, pivot in place on sharp turns, move strictly along curFwd
local function steerAndMoveHeadFirst(
	slot: MonsterSlot,
	navDir: Vector3,
	desiredSpeed: number,
	turnRate: number,
	accel: number,
	decel: number,
	dt: number,
	nowClock: number
): (boolean, number)
	if navDir.Magnitude < 1e-4 then
		slot.CurrentMoveSpeed = math.max(0.0, slot.CurrentMoveSpeed - decel * dt)
		smartNav.updateStuckMonitor(slot, false, nowClock)
		return true, slot.CurrentMoveSpeed / slot.Species.MoveSpeed
	end
	local targetDir = smartNav.computeContextSteerDir(slot, navDir, dt, nowClock)
	local curFwdBefore = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
	local alignBefore = curFwdBefore:Dot(targetDir)
	local effTurnRate = if alignBefore < 0.50 then (turnRate * 1.35) else turnRate
	slot.Yaw = turnToward(slot.Yaw, targetDir, effTurnRate, dt)

	local curFwd = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
	local alignDot = curFwd:Dot(targetDir)

	if alignDot < 0.50 then
		-- Pivot in place head-first so TurnL/TurnR plays cleanly without sideways sliding
		smartNav.updateStuckMonitor(slot, false, nowClock)
		slot.CurrentMoveSpeed = math.max(0.0, slot.CurrentMoveSpeed - decel * 1.35 * dt)
		if slot.CurrentMoveSpeed > 0.35 then
			moveSlotAlong(slot, curFwd, slot.CurrentMoveSpeed, dt)
		end
		return true, slot.CurrentMoveSpeed / slot.Species.MoveSpeed
	end

	smartNav.updateStuckMonitor(slot, desiredSpeed > 1.0, nowClock)

	local curveScale = math.clamp((alignDot - 0.35) / 0.55, 0.28, 1.0)
	local targetSpd = desiredSpeed * curveScale
	local rate = if targetSpd >= slot.CurrentMoveSpeed then accel else decel
	local deltaSpd = targetSpd - slot.CurrentMoveSpeed
	local maxStep = rate * dt
	slot.CurrentMoveSpeed += math.clamp(deltaSpd, -maxStep, maxStep)

	local moved = moveSlotAlong(slot, curFwd, math.max(0.5, slot.CurrentMoveSpeed), dt)
	return moved, slot.CurrentMoveSpeed / slot.Species.MoveSpeed
end

local function computeSafePounceGoal(startPos: Vector3, dirXZ: Vector3, desiredDist: number, hipHeight: number, allowSafeShelter: boolean?): (Vector3, number)
	local safeDist = 0.0
	local steps = 8
	local startGroundY = startPos.Y - hipHeight
	local maxStepUp = math.max(4.5, hipHeight * 1.1)
	for i = 1, steps do
		local d = (i / steps) * desiredDist
		local testXZ = startPos + dirXZ * d
		if allowSafeShelter ~= true and wh.isInsideOrNearShelter(testXZ) then
			break
		end
		local gy = wh.sampleGroundY(testXZ, startGroundY)
		if (gy - startGroundY) > maxStepUp then
			break
		end
		safeDist = d
	end
	if safeDist < 5.0 then
		return startPos, 0.0
	end
	local finalXZ = startPos + dirXZ * safeDist
	local gy = wh.sampleGroundY(finalXZ, startPos.Y - hipHeight)
	return Vector3.new(finalXZ.X, gy + hipHeight, finalXZ.Z), safeDist
end

local function executeBehemothGroundSlam(slot: MonsterSlot)
	local rig = slot.Rig
	if not rig then
		return
	end
	local isGoliath = slot.Species.Id == "CinderGoliath"
	local groundPos = Vector3.new(slot.Position.X, slot.Position.Y - rig.HipHeight, slot.Position.Z)
	vfx.spawnGroundSlamVfx(
		groundPos,
		slot.Species.MeleeRadiusStuds,
		if isGoliath then Color3.fromRGB(255, 110, 24) else nil
	)
	if state.RemotesRef then
		state.RemotesRef.MonsterEvent:FireAllClients("AttackImpact", rig.Model, groundPos, "GroundSlam")
	end

	local rawBroken = rig.Model:GetAttribute("BrokenShoulderCount")
	local brokenShoulders = if isGoliath and typeof(rawBroken) == "number" then rawBroken else 0
	local slamDmg = if isGoliath
		then math.max(1.0, slot.Species.MeleeDamage - brokenShoulders * MonsterConfig.GoliathSlamLossPerShoulder)
		else slot.Species.MeleeDamage

	table.clear(slot.EvadedPlayersThisAttack)
	local allowShelter = isDevSlot(slot)
	for _, player in Players:GetPlayers() do
		local ok, hrp = wh.isValidPlayerTarget(player, allowShelter)
		if ok and hrp and player.Character then
			local flat = Vector3.new(hrp.Position.X - slot.Position.X, 0, hrp.Position.Z - slot.Position.Z)
			if flat.Magnitude <= slot.Species.MeleeRadiusStuds then
				vfx.applyPlayerTrauma(
					player.Character,
					slot.Position,
					SLAM_CHARGE_LIMBS,
					slamDmg,
					slot.Species.MeleeLimbDamage,
					slot.Species.MeleeBleedRate,
					slot.Species.MeleeKnockbackMassMult,
					true,
					"Melee",
					slot.EvadedPlayersThisAttack
				)
			end
		end
	end
end

local function isValidBanditTarget(npcModel: Model?): (boolean, BasePart?)
	if not npcModel or not npcModel.Parent or npcModel:GetAttribute("BanditScavenger") ~= true then
		return false, nil
	end
	local hum = npcModel:FindFirstChildOfClass("Humanoid")
	local hrp = npcModel:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return false, nil
	end
	return true, hrp
end

local function findNearestBanditTarget(slot: MonsterSlot): (Model?, BasePart?, number)
	local bestNpc: Model? = nil
	local bestHrp: BasePart? = nil
	local bestDist = slot.Species.AggroRange * 0.85
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("BanditScavenger") == true then
			local ok, hrp = isValidBanditTarget(child)
			if ok and hrp then
				local d = (hrp.Position - slot.Position).Magnitude
				if d < bestDist and hasLineOfSight(slot, hrp) then
					bestDist = d
					bestNpc = child
					bestHrp = hrp
				end
			end
		end
	end
	return bestNpc, bestHrp, bestDist
end

local function damageBanditIfInReach(slot: MonsterSlot, reachStuds: number, dmgScale: number)
	local npc = slot.TargetNpc
	local ok, hrp = isValidBanditTarget(npc)
	if not ok or not hrp or not npc then
		return
	end
	local now = os.clock()
	local lastHit = npc:GetAttribute("LastMonsterHitAt")
	if typeof(lastHit) == "number" and (now - lastHit) < 0.45 then
		return
	end
	local delta = hrp.Position - slot.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if flat.Magnitude <= reachStuds and math.abs(delta.Y) <= 6.5 then
		npc:SetAttribute("LastMonsterHitAt", now)
		local hum = npc:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum:TakeDamage(slot.Species.MeleeDamage * dmgScale * 0.75)
		end
	end
end

local function sweepWendigoScytheClaws(slot: MonsterSlot, reachStuds: number, dmgScale: number)
	local fwd = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
	local allowShelter = isDevSlot(slot)
	for _, player in Players:GetPlayers() do
		if slot.HitPlayersThisAttack[player] then
			continue
		end
		local ok, hrp = wh.isValidPlayerTarget(player, allowShelter)
		if ok and hrp and player.Character then
			local delta = hrp.Position - slot.Position
			local flat = Vector3.new(delta.X, 0, delta.Z)
			local d = flat.Magnitude
			local inFront = if d > 0.1 then (flat.Unit:Dot(fwd) >= -0.20) else true
			if d <= reachStuds and math.abs(delta.Y) <= 6.5 and inFront then
				slot.HitPlayersThisAttack[player] = true
				vfx.applyPlayerTrauma(
					player.Character,
					slot.Position,
					MELEE_HIT_LIMBS,
					slot.Species.MeleeDamage * dmgScale,
					slot.Species.MeleeLimbDamage * dmgScale,
					slot.Species.MeleeBleedRate,
					slot.Species.MeleeKnockbackMassMult,
					false,
					"Melee",
					slot.EvadedPlayersThisAttack
				)
			end
		end
	end
	damageBanditIfInReach(slot, reachStuds, dmgScale)
end

local function advancePatrolGoal(slot: MonsterSlot): Vector3
	if #slot.PatrolPlan > 0 then
		local nxt = table.remove(slot.PatrolPlan, 1) :: Vector3
		table.insert(slot.PatrolPlan, pickPatrolPoint(slot))
		return nxt
	end
	slot.PatrolPlan = { pickPatrolPoint(slot), pickPatrolPoint(slot) }
	return pickPatrolPoint(slot)
end

local function stepSlot(slot: MonsterSlot, dt: number, nowClock: number, nowServer: number)
	local speciesKit = speciesKits[slot.Species.Id]
	if speciesKit then
		speciesKit.maintain(slot, nowClock)
		syncFrenzyAttribute(slot, nowClock)
	end
	if slot.Phase == "Dead" then
		if slot.CorpseExpireAt and nowClock >= slot.CorpseExpireAt then
			if slot.Rig then
				if slot.Rig.Model.Parent then
					MonsterComponentService.UnregisterMonster(slot.Rig.Model)
				end
				MonsterRigBuilder.Destroy(slot.Rig)
			end
			slot.Rig = nil
			slot.Runtime = nil
			slot.CorpseExpireAt = nil
			if string.sub(slot.SlotId, 1, 4) ~= "Dev_" and string.sub(slot.SlotId, 1, 4) ~= "Enc_" then
				slot.RespawnAt = nowClock + slot.Species.RespawnSec
			end
		elseif slot.RespawnAt and nowClock >= slot.RespawnAt then
			spawnMonsterInSlot(slot)
		end
		return
	end

	local rig = slot.Rig
	local rt = slot.Runtime
	if not rig or not rt or not rt.Alive or not rig.Model.Parent then
		return
	end

	if nowClock < slot.FallRagdollUntil then
		slot.CurrentMoveSpeed = 0.0
		applySlotPose(slot, nowClock, nowServer, 0.0)
		return
	elseif slot.PendingFallDamage > 0.0 then
		local landed = rig.LowerTorso.Position
		local groundY = wh.sampleGroundY(landed, slot.Position.Y - rig.HipHeight)
		local verticalSpeed = math.abs(rig.LowerTorso.AssemblyLinearVelocity.Y)
		if landed.Y - groundY > math.max(5.0, rig.HipHeight * 0.55) or verticalSpeed > 8.0 then
			slot.FallRagdollUntil = nowClock + 0.35
			applySlotPose(slot, nowClock, nowServer, 0.0)
			return
		end

		slot.Position = Vector3.new(landed.X, groundY + rig.HipHeight, landed.Z)
		local damage = slot.PendingFallDamage
		slot.PendingFallDamage = 0.0
		MonsterComponentService.ApplyHit(
			nil,
			rig.Model,
			rig.LowerTorso,
			damage,
			damage * 0.6,
			0.25,
			1.0,
			landed,
			Vector3.yAxis
		)
		if not rt.Alive then
			applySlotPose(slot, nowClock, nowServer, 0.0)
			return
		end
	end

	local isGoliath = slot.Species.Id == "CinderGoliath"
	local isBehemoth = slot.Species.Id == "ArmoredBehemoth" or isGoliath
	local isBipedalWendigo = rig.IsBipedal and not isBehemoth
	local coreBroken = wh.isSpineCoreBroken(rt)

	-- Passive: Containment Breach Overdrive (<35% HP on Bipedal Wendigo while Comp_SpineCore is intact)
	local shouldEnrage = isBipedalWendigo and (rt.Health <= rt.MaxHealth * 0.35) and not coreBroken
	vfx.syncWendigoOverdriveVfx(slot, shouldEnrage)
	local overdriveSpeedMult = if slot.Enraged then 1.22 elseif kitCommon.isFrenzied(slot, nowClock) then MonsterConfig.FrenzySpeedMult else 1.0
	local cdMult = if slot.Enraged then 0.78 else 1.0

	-- Stagger or Tendon Collapse cleanly interrupts all active attack telegraphs & mid-air pounces
	if nowServer < rt.StaggeredUntil then
		if
			slot.Phase ~= "Patrol"
			and slot.Phase ~= "Chase"
			and slot.Phase ~= "Return"
		then
			slot.Phase = "Chase"
			vfx.broadcastTelegraphCancel(slot)
		end
		applySlotPose(slot, nowClock, nowServer, 0.0)
		return
	end

	local moveSpeed = slot.Species.MoveSpeed * overdriveSpeedMult * (if rt.Crippled then slot.Species.CrippledSpeedMult else 1.0)
	local patrolBaseSpeed = slot.Species.PatrolSpeed * (if rt.Crippled then slot.Species.CrippledSpeedMult else 1.0)
	local speedRatio = 0.0
	local bundle = state.RemotesRef

	local devAiMode = rig.Model:GetAttribute("DevAiMode")
	if devAiMode == "FreezeStill" then
		slot.TargetPlayer = nil
		slot.Phase = "Patrol"
		slot.CurrentMoveSpeed = 0.0
		setPatrolHabitAttribute(slot, "None")
		vfx.setWendigoPose(slot, "None")
		applySlotPose(slot, nowClock, nowServer, 0.0)
		return
	end

	local kitOwnsPhase, kitSpeedRatio = false, 0.0
	if speciesKit then
		kitOwnsPhase, kitSpeedRatio = speciesKit.step(slot, dt, nowClock, nowServer)
	end
	if kitOwnsPhase then
		speedRatio = kitSpeedRatio
	elseif slot.Phase == "Patrol" then
		vfx.setWendigoPose(slot, "None")
		vfx.setActionPose(slot, "None")
		local target, targetHrp = nil, nil
		if devAiMode ~= "PassivePatrol" then
			target, targetHrp = findNearestTarget(slot)
		end
		if target and targetHrp then
			slot.TargetPlayer = target
			slot.TargetNpc = nil
			slot.Phase = "Chase"
			slot.PatrolWaiting = false
			setPatrolHabitAttribute(slot, "None")
			slot.LastCombatAt = nowClock
			rememberTargetPos(slot, targetHrp.Position, nowClock)
			emitAggroSfxIfDue(slot, rig, nowClock)
			alertNearbyPack(slot, target, targetHrp.Position, nowClock)
			return
		end
		if devAiMode ~= "PassivePatrol" then
			local banditNpc = findNearestBanditTarget(slot)
			if banditNpc then
				slot.TargetPlayer = nil
				slot.TargetNpc = banditNpc
				slot.Phase = "Chase"
				slot.PatrolWaiting = false
				setPatrolHabitAttribute(slot, "None")
				slot.LastCombatAt = nowClock
				emitAggroSfxIfDue(slot, rig, nowClock)
				return
			end
		end

		if rt.Health < rt.MaxHealth and (nowClock - slot.LastCombatAt) >= REGEN_IDLE_DELAY_SEC then
			rt.Health = math.min(rt.MaxHealth, rt.Health + REGEN_PER_SEC * dt)
			rig.Model:SetAttribute(ATTR.MonsterHealth, math.floor(rt.Health + 0.5))
			if rig.Humanoid.Parent then
				rig.Humanoid.Health = rt.Health
			end
		end

		if slot.PatrolWaiting then
			local decel = if isBehemoth then 12.0 else 16.0
			slot.CurrentMoveSpeed = math.max(0.0, slot.CurrentMoveSpeed - decel * dt)
			setPatrolHabitAttribute(slot, if isBehemoth then "HeavyScan" else "Sniff")
			if slot.CurrentMoveSpeed > 0.15 then
				local fwd = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
				moveSlotAlong(slot, fwd, slot.CurrentMoveSpeed, dt)
				speedRatio = slot.CurrentMoveSpeed / slot.Species.MoveSpeed
			end
			if nowClock >= slot.PatrolWaitUntil then
				slot.PatrolWaiting = false
				slot.PatrolGoal = advancePatrolGoal(slot)
				setPatrolHabitAttribute(slot, "None")
			end
		else
			setPatrolHabitAttribute(slot, "None")
			local toGoal = Vector3.new(slot.PatrolGoal.X - slot.Position.X, 0, slot.PatrolGoal.Z - slot.Position.Z)
			local distToGoal = toGoal.Magnitude
			if distToGoal <= 2.4 then
				slot.PatrolWaiting = true
				slot.PatrolWaitUntil = nowClock + (1.5 + math.random() * 1.0)
				setPatrolHabitAttribute(slot, if isBehemoth then "HeavyScan" else "Sniff")
			else
				local navDir = resolvePathMoveDir(slot, slot.PatrolGoal, nowClock)
				local turnRate = if speciesKit and isBehemoth then 1.8 elseif isBehemoth then 2.35 else 3.30
				local brakeMult = math.clamp(distToGoal / 5.2, 0.36, 1.0)
				local desiredPatrolSpd = patrolBaseSpeed * brakeMult
				local accel = if isBehemoth then 10.5 else 15.0
				local decel = if isBehemoth then 12.0 else 16.5
				local moved, ratio = steerAndMoveHeadFirst(slot, navDir, desiredPatrolSpd, turnRate, accel, decel, dt, nowClock)
				if moved then
					speedRatio = ratio
				else
					slot.PatrolGoal = advancePatrolGoal(slot)
				end
			end
		end
	elseif slot.Phase == "Return" then
		setPatrolHabitAttribute(slot, "None")
		vfx.setWendigoPose(slot, "None")
		vfx.setActionPose(slot, "None")
		if devAiMode ~= "PassivePatrol" then
			local reTarget, reHrp, reDist = findNearestTarget(slot)
			local retHomeDist = (slot.Position - slot.HomePosition).Magnitude
			local retLeash = getEffectiveLeashRange(slot, nowClock)
			-- Prevent Return <-> Chase flip-flop at leash edge unless player is close or attacked
			local attacked = rt.LastAttacker ~= nil and reTarget == rt.LastAttacker
			if reTarget and reHrp and (retHomeDist <= retLeash * 1.15 or reDist <= 22.0 or attacked) then
				slot.TargetPlayer = reTarget
				slot.TargetNpc = nil
				slot.Phase = "Chase"
				slot.LastCombatAt = nowClock
				rememberTargetPos(slot, reHrp.Position, nowClock)
				emitAggroSfxIfDue(slot, rig, nowClock)
				alertNearbyPack(slot, reTarget, reHrp.Position, nowClock)
				return
			end
		end
		local toHome = Vector3.new(slot.HomePosition.X - slot.Position.X, 0, slot.HomePosition.Z - slot.Position.Z)
		if toHome.Magnitude <= 6.0 then
			slot.Phase = "Patrol"
			slot.PatrolWaiting = false
			slot.PatrolGoal = advancePatrolGoal(slot)
			slot.TargetPlayer = nil
			rt.LastAttacker = nil
		else
			local navDir = resolvePathMoveDir(slot, slot.HomePosition, nowClock)
			local retTurnRate = if speciesKit and isBehemoth then 2.2 elseif isBehemoth then 3.4 else 4.5
			local moved, ratio = steerAndMoveHeadFirst(slot, navDir, moveSpeed * 0.78, retTurnRate, 18.0, 18.0, dt, nowClock)
			if moved then
				speedRatio = ratio
			end
		end
	elseif slot.Phase == "Chase" then
		setPatrolHabitAttribute(slot, "None")
		vfx.setWendigoPose(slot, "None")
		if isGoliath then
			local slamHoldUntil = rig.Model:GetAttribute("SlamPoseHoldUntil")
			if typeof(slamHoldUntil) ~= "number" or nowClock >= slamHoldUntil then
				vfx.setActionPose(slot, "None")
			end
		end
		local allowShelter = isDevSlot(slot)
		local ok, hrp = wh.isValidPlayerTarget(slot.TargetPlayer, allowShelter)
		if not ok or not hrp then
			local nextT, nextHrp = findNearestTarget(slot)
			if nextT and nextHrp then
				slot.TargetPlayer = nextT
				slot.TargetNpc = nil
				hrp = nextHrp
				ok = true
			else
				slot.TargetPlayer = nil
				local npcOk, npcHrp = isValidBanditTarget(slot.TargetNpc)
				if not npcOk or not npcHrp then
					local foundNpc, foundHrp = findNearestBanditTarget(slot)
					slot.TargetNpc = foundNpc
					npcOk = foundNpc ~= nil and foundHrp ~= nil
					npcHrp = foundHrp
				end
				ok = npcOk
				hrp = npcHrp
			end
		end

		local homeDist = (slot.Position - slot.HomePosition).Magnitude
		local effectiveLeash = getEffectiveLeashRange(slot, nowClock)
		local targetDist = if hrp then (hrp.Position - slot.Position).Magnitude else math.huge
		local hasDirectSight = if ok and hrp then hasLineOfSight(slot, hrp) else false
		if slot.Species.BlindAcousticOnly and slot.TargetPlayer and hrp then
			if targetDist <= blindHearingRange(slot, slot.TargetPlayer, hrp) then
				slot.HeardUntil = math.max(slot.HeardUntil or 0.0, nowClock + MonsterConfig.LurkerKit.HearHoldSec)
			end
			hasDirectSight = hasDirectSight and nowClock < (slot.HeardUntil or 0.0)
		end
		-- Extend chase persistence while the monster has direct line of sight on open ground
		local chaseLeashLimit = if hasDirectSight then (effectiveLeash * 1.45) else (effectiveLeash * 1.15)
		local maxChaseSeparation = if hasDirectSight
			then math.max(slot.Species.AggroRange * 2.4, effectiveLeash * 1.35, 130.0)
			else math.max(slot.Species.AggroRange * 1.65, 88.0)
		if nowClock < slot.AlertExpiresAt then
			maxChaseSeparation = math.max(maxChaseSeparation, chaseLeashLimit)
		end
		if not ok or not hrp or homeDist > chaseLeashLimit or targetDist > maxChaseSeparation then
			slot.TargetPlayer = nil
			slot.TargetNpc = nil
			rt.LastAttacker = nil
			lastKnownTargetPos[slot] = nil
			slot.AlertExpiresAt = 0.0
			slot.AlertLeashBonus = 0.0
			slot.Phase = "Return"
			setAlertState(slot, "None")
			vfx.broadcastTelegraphCancel(slot)
			applySlotPose(slot, nowClock, nowServer, 0.0)
			return
		end

		slot.LastCombatAt = nowClock
		local targetVel = hrp.AssemblyLinearVelocity
		local targetMovingNear = targetDist <= 10.0 and Vector3.new(targetVel.X, 0, targetVel.Z).Magnitude > 3.5
		local canTrackLive = hasDirectSight or targetMovingNear or targetDist <= 7.0
		if canTrackLive then
			rememberTargetPos(slot, hrp.Position, nowClock)
			setAlertState(slot, if hasDirectSight then "Spotted" else "Searching")
		else
			setAlertState(slot, "Searching")
			local seenAt = lastSeenTargetAt[slot] or 0.0
			local lkp = lastKnownTargetPos[slot]
			local reachedLkp = lkp ~= nil and Vector3.new(lkp.X - slot.Position.X, 0, lkp.Z - slot.Position.Z).Magnitude <= 4.5
			local memoryExpired = (nowClock - seenAt) > MEMORY_HOLD_SEC and nowClock >= slot.AlertExpiresAt
			if (memoryExpired or reachedLkp) and speciesKit and speciesKit.lost and speciesKit.lost(slot, nowClock) then
				applySlotPose(slot, nowClock, nowServer, 0.0)
				return
			end
			if memoryExpired or reachedLkp then
				slot.TargetPlayer = nil
				slot.TargetNpc = nil
				rt.LastAttacker = nil
				lastKnownTargetPos[slot] = nil
				slot.Phase = "Return"
				setAlertState(slot, "None")
				vfx.broadcastTelegraphCancel(slot)
				applySlotPose(slot, nowClock, nowServer, 0.0)
				return
			end
		end

		local chaseGoalPos = if canTrackLive then hrp.Position else (lastKnownTargetPos[slot] or hrp.Position)
		local toTarget = Vector3.new(chaseGoalPos.X - slot.Position.X, 0, chaseGoalPos.Z - slot.Position.Z)
		local dist = toTarget.Magnitude
		local dirXZ = if dist > 0.1 then toTarget.Unit else Vector3.new(0, 0, -1)
		local curFwd = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
		local facingDot = dirXZ:Dot(curFwd)

		-- Check Anti-Flank 180 Tail Sweep (requires direct LOS so monsters never attack through walls/ridges)
		local tailReach = if isGoliath then 13.0 else 9.5
		local kitHandled, kitRatio = false, 0.0
		if speciesKit then
			kitHandled, kitRatio = speciesKit.chase(slot, {
				TargetHrp = hrp,
				DirXZ = dirXZ,
				Dist = dist,
				HasDirectSight = hasDirectSight,
				Dt = dt,
				NowClock = nowClock,
				NowServer = nowServer,
			})
		end
		if kitHandled then
			speedRatio = kitRatio
		elseif hasDirectSight and (isBipedalWendigo or isGoliath) and dist <= tailReach and facingDot < -0.08 and nowClock >= slot.NextTailLashAt then
			local windup = if isGoliath then 0.56 else 0.48
			slot.Phase = "TelegraphTailLash"
			slot.PhaseStartAt = nowClock
			slot.PhaseDuration = windup
			slot.PhaseEndAt = nowClock + windup
			slot.AimLocked = true
			if isGoliath then
				vfx.setActionPose(slot, "TailWhip")
			else
				vfx.setWendigoPose(slot, "WireLashWindup")
				vfx.startWireTailChargeVfx(slot, windup)
			end
			vfx.setTelegraphAttribute(slot, "Melee")
			if bundle then
				bundle.MonsterEvent:FireAllClients("Telegraph", rig.Model, slot.Position, "Melee", windup, {
					TargetUserId = if slot.TargetPlayer then slot.TargetPlayer.UserId else 0,
					Direction = -curFwd,
					TargetPos = slot.Position,
					Duration = windup,
					DodgeFlashSec = MonsterConfig.DodgeFlashWindowSec,
					Range = tailReach,
					Width = tailReach * 2.0,
					IsGroundSlam = true,
					ServerStartAt = nowServer,
					Locked = true,
				})
			end
			applySlotPose(slot, nowClock, nowServer, 0.0)
			return
		end

		local effAttackRange = slot.Species.AttackRange + (if isBipedalWendigo then 2.4 else 0.0)

		-- 1. Heavy Charge: CinderGoliath MoltenSlagCharge (disabled when LegTendons crippled!)
		local maxChargeDist = if isGoliath then 42.0 else 36.0
		if
			hasDirectSight
			and not speciesKit
			and slot.Species.ChargeSpeed
			and not rt.Crippled
			and dist >= 14.0
			and dist <= maxChargeDist
			and nowClock >= slot.NextChargeAt
		then
			local windup = slot.Species.ChargeWindupSec or 1.15
			local leadPos = computeLeadAimPos(slot, hrp, 0.28)
			local toLead = Vector3.new(leadPos.X - slot.Position.X, 0, leadPos.Z - slot.Position.Z)
			local chargeDir = if toLead.Magnitude > 0.1 then toLead.Unit else dirXZ
			slot.Yaw = math.atan2(-chargeDir.X, -chargeDir.Z)
			slot.Phase = "TelegraphCharge"
			slot.PhaseStartAt = nowClock
			slot.PhaseDuration = windup
			slot.PhaseEndAt = nowClock + windup
			slot.AimLocked = true
			slot.LungeDir = chargeDir
			if isGoliath then
				vfx.setActionPose(slot, "MoltenSlagCharge")
			end
			vfx.setTelegraphAttribute(slot, "Charge")
			if bundle then
				local chargeRange = (slot.Species.ChargeSpeed or 34.0) * (slot.Species.ChargeDurationSec or 1.05)
				bundle.MonsterEvent:FireAllClients("Telegraph", rig.Model, slot.Position, "Charge", windup, {
					TargetUserId = if slot.TargetPlayer then slot.TargetPlayer.UserId else 0,
					Direction = chargeDir,
					TargetPos = leadPos,
					Duration = windup,
					DodgeFlashSec = MonsterConfig.DodgeFlashWindowSec,
					Range = chargeRange,
					Width = MonsterConfig.ChargeHitWidthStuds,
					IsGroundSlam = false,
					ServerStartAt = nowServer,
					Locked = true,
				})
			end

		-- 2. Bipedal Wendigo: Quad-Crawl Sprint -> Overhead Pounce (disabled if Leg Tendons broken!)
		elseif
			hasDirectSight
			and isBipedalWendigo
			and not rt.Crippled
			and dist >= 12.0
			and dist <= 28.0
			and nowClock >= slot.NextPounceAt
		then
			local leadPos = computeLeadAimPos(slot, hrp, 0.26)
			local toLead = Vector3.new(leadPos.X - slot.Position.X, 0, leadPos.Z - slot.Position.Z)
			local pounceDir = if toLead.Magnitude > 0.1 then toLead.Unit else dirXZ
			local pounceGoal, safeLeapDist = computeSafePounceGoal(slot.Position, pounceDir, math.min(toLead.Magnitude + 1.2, 24.5), rig.HipHeight, isDevSlot(slot))
			if safeLeapDist >= 8.0 then
				local windup = 0.72
				slot.Yaw = math.atan2(-pounceDir.X, -pounceDir.Z)
				slot.Phase = "TelegraphPounce"
				slot.PhaseStartAt = nowClock
				slot.PhaseDuration = windup
				slot.PhaseEndAt = nowClock + windup
				slot.AimLocked = true
				slot.LungeDir = pounceDir
				slot.PounceStartPos = slot.Position
				slot.PounceGoalPos = pounceGoal
				vfx.setWendigoPose(slot, "PounceCrawlWindup")
				vfx.setTelegraphAttribute(slot, "Charge")
				if bundle then
					bundle.MonsterEvent:FireAllClients("Telegraph", rig.Model, slot.Position, "Charge", windup, {
						TargetUserId = if slot.TargetPlayer then slot.TargetPlayer.UserId else 0,
						Direction = pounceDir,
						TargetPos = pounceGoal,
						Duration = windup,
						DodgeFlashSec = MonsterConfig.DodgeFlashWindowSec,
						Range = safeLeapDist + 3.5,
						Width = 7.4,
						IsGroundSlam = false,
						ServerStartAt = nowServer,
						Locked = true,
					})
				end
			else
				slot.NextPounceAt = nowClock + 2.5
			end

		-- 3. Bipedal Wendigo: "It's Hungry" Shriek & Twin-Chimney Exhaust Blackout (disabled if Comp_SpineCore broken!)
		elseif
			hasDirectSight
			and isBipedalWendigo
			and not coreBroken
			and dist >= 6.5
			and dist <= 22.0
			and nowClock >= slot.NextShriekAt
		then
			local windup = 0.76
			slot.Yaw = math.atan2(-dirXZ.X, -dirXZ.Z)
			slot.Phase = "TelegraphShriek"
			slot.PhaseStartAt = nowClock
			slot.PhaseDuration = windup
			slot.PhaseEndAt = nowClock + windup
			slot.AimLocked = true
			vfx.setWendigoPose(slot, "ShriekRoar")
			vfx.setTelegraphAttribute(slot, "Melee")
			emitAggroSfxIfDue(slot, rig, nowClock - 6.0)
			if bundle then
				bundle.MonsterEvent:FireAllClients("Telegraph", rig.Model, slot.Position, "Melee", windup, {
					TargetUserId = if slot.TargetPlayer then slot.TargetPlayer.UserId else 0,
					Direction = dirXZ,
					TargetPos = slot.Position,
					Duration = windup,
					DodgeFlashSec = MonsterConfig.DodgeFlashWindowSec,
					Range = 10.5,
					Width = 21.0,
					IsGroundSlam = true,
					ServerStartAt = nowServer,
					Locked = true,
				})
			end

		-- 4. Melee Attack: Wendigo 2-Hit Alternating Scythe-Rake OR Behemoth GroundSlam
		elseif not speciesKit and hasDirectSight and dist <= effAttackRange and nowClock >= slot.NextMeleeAt then
			local windup = slot.Species.MeleeWindupSec
			local isGroundSlam = slot.Species.MeleeLungeSpeed <= 1.0
			local lungeRange = if isGroundSlam
				then slot.Species.MeleeRadiusStuds
				elseif isBipedalWendigo
				then (slot.Species.MeleeLungeSpeed * 0.44 + 8.2)
				else (slot.Species.MeleeLungeSpeed * (if rt.Crippled then 0.22 else 0.34) + slot.Species.MeleeRadiusStuds * 0.45)

			slot.Yaw = math.atan2(-dirXZ.X, -dirXZ.Z)
			slot.Phase = "TelegraphMelee"
			slot.PhaseStartAt = nowClock
			slot.PhaseDuration = windup
			slot.PhaseEndAt = nowClock + windup
			slot.AimLocked = true
			slot.LungeDir = dirXZ
			if isBipedalWendigo then
				vfx.setWendigoPose(slot, "RakeWindup")
			elseif isGoliath then
				vfx.setActionPose(slot, "WindupVolcanicSlam")
			end
			vfx.setTelegraphAttribute(slot, "Melee")
			if bundle then
				bundle.MonsterEvent:FireAllClients("Telegraph", rig.Model, slot.Position, "Melee", windup, {
					TargetUserId = if slot.TargetPlayer then slot.TargetPlayer.UserId else 0,
					Direction = dirXZ,
					TargetPos = hrp.Position,
					Duration = windup,
					DodgeFlashSec = MonsterConfig.DodgeFlashWindowSec,
					Range = lungeRange,
					Width = if isGroundSlam then slot.Species.MeleeRadiusStuds * 2.0 elseif isBipedalWendigo then 8.4 else 6.2,
					IsGroundSlam = isGroundSlam,
					ServerStartAt = nowServer,
					Locked = true,
				})
			end

		-- 5. Corrupted Bile Mortar (3-Glob Cluster on Bipedal Wendigo) / Acid Spit (disabled if Comp_AcidSac popped!)
		elseif
			not speciesKit
			and hasDirectSight
			and not rt.SacDestroyed
			and dist >= slot.Species.SpitMinRange
			and dist <= slot.Species.SpitMaxRange
			and nowClock >= slot.NextSpitAt
		then
			local windup = slot.Species.SpitWindupSec
			local leadSpit = computeLeadAimPos(slot, hrp, 0.30)
			local spitGroundY = wh.sampleGroundY(leadSpit, hrp.Position.Y - 2.5)
			local spitTarget = Vector3.new(leadSpit.X, spitGroundY + 0.12, leadSpit.Z)
			slot.Yaw = math.atan2(-dirXZ.X, -dirXZ.Z)
			slot.Phase = "TelegraphSpit"
			slot.PhaseStartAt = nowClock
			slot.PhaseDuration = windup
			slot.PhaseEndAt = nowClock + windup
			slot.AimLocked = true
			slot.LockedSpitPos = spitTarget
			if isBipedalWendigo then
				vfx.setWendigoPose(slot, "BileMortarWindup")
			elseif isGoliath then
				vfx.setActionPose(slot, "FurnaceVentEruption")
			end
			vfx.setTelegraphAttribute(slot, "Spit")
			vfx.startSpitChargeVfx(slot, windup)
			if bundle then
				bundle.MonsterEvent:FireAllClients("Telegraph", rig.Model, slot.Position, "Spit", windup, {
					TargetUserId = if slot.TargetPlayer then slot.TargetPlayer.UserId else 0,
					Direction = dirXZ,
					TargetPos = spitTarget,
					Duration = windup,
					DodgeFlashSec = MonsterConfig.DodgeFlashWindowSec,
					Range = slot.Species.SpitSplashRadius,
					Width = slot.Species.SpitSplashRadius * (if isBipedalWendigo or isGoliath then 2.8 else 2.0),
					IsGroundSlam = false,
					ServerStartAt = nowServer,
					Locked = true,
				})
			end
		elseif dist > effAttackRange * 0.68 then
			local chaseAccel = if isBehemoth then 16.0 else 24.0
			local chaseTurnRate = if isGoliath then 3.8 elseif isBehemoth then 2.4 else 5.6
			local navDir = resolvePathMoveDir(slot, chaseGoalPos, nowClock)
			local moved, ratio = steerAndMoveHeadFirst(slot, navDir, moveSpeed, chaseTurnRate, chaseAccel, chaseAccel, dt, nowClock)
			if moved then
				speedRatio = ratio
			elseif canTrackLive then
				-- Only sidestep laterally when the player is directly visible
				local sideL = Vector3.new(-navDir.Z, 0, navDir.X)
				local sideR = Vector3.new(navDir.Z, 0, -navDir.X)
				local stepSpd = math.max(2.0, slot.CurrentMoveSpeed * 0.75)
				if moveSlotAlong(slot, sideL, stepSpd, dt) or moveSlotAlong(slot, sideR, stepSpd, dt) then
					speedRatio = stepSpd / slot.Species.MoveSpeed
					slot.NextPathComputeAt = math.min(slot.NextPathComputeAt, nowClock + 0.15)
				else
					slot.CurrentMoveSpeed = 0.0
				end
			else
				slot.CurrentMoveSpeed = 0.0
				slot.NextPathComputeAt = math.min(slot.NextPathComputeAt, nowClock + 0.15)
			end
		elseif canTrackLive and dist > 3.2 then
			-- Tactical combat sidestep while facing a visible player between attack cooldowns
			local flipAt = strafeFlipAtBySlot[slot] or 0.0
			if nowClock >= flipAt or strafeDirBySlot[slot] == nil then
				strafeDirBySlot[slot] = if math.random() < 0.5 then -1 else 1
				strafeFlipAtBySlot[slot] = nowClock + 2.2 + math.random() * 1.4
			end
			slot.Yaw = turnToward(slot.Yaw, dirXZ, if isGoliath then 3.8 else 5.8, dt)
			local strafeSign = strafeDirBySlot[slot] or 1
			local sideVec = Vector3.new(-dirXZ.Z * strafeSign, 0, dirXZ.X * strafeSign)
			local strafeSpd = patrolBaseSpeed * 0.68
			slot.CurrentMoveSpeed += math.clamp(strafeSpd - slot.CurrentMoveSpeed, -16.0 * dt, 16.0 * dt)
			if moveSlotAlong(slot, sideVec, math.max(1.2, slot.CurrentMoveSpeed), dt) then
				speedRatio = slot.CurrentMoveSpeed / slot.Species.MoveSpeed
			else
				strafeDirBySlot[slot] = -strafeSign
				slot.CurrentMoveSpeed = 0.0
			end
		else
			slot.CurrentMoveSpeed = math.max(0.0, slot.CurrentMoveSpeed - 20.0 * dt)
		end

	elseif slot.Phase == "TelegraphMelee" then
		slot.CurrentMoveSpeed = 0.0
		if nowClock >= slot.PhaseEndAt then
			if slot.Species.MeleeLungeSpeed > 1.0 then
				table.clear(slot.HitPlayersThisAttack)
				table.clear(slot.EvadedPlayersThisAttack)
				slot.Phase = "Lunging"
				slot.PhaseEndAt = nowClock + (if isBipedalWendigo then 0.25 else (if rt.Crippled then 0.22 else 0.34))
				slot.NextMeleeAt = nowClock + slot.Species.MeleeCooldownSec * cdMult
				vfx.setTelegraphAttribute(slot, "Lunging")
				if isBipedalWendigo then
					vfx.setWendigoPose(slot, "RakeSlashLeft")
					vfx.spawnWendigoClawArcVfx(slot.Position, slot.Yaw, true, slot.Enraged)
				end
				if bundle then
					bundle.MonsterEvent:FireAllClients("AttackImpact", rig.Model, rig.HeadPivot.Position, "BiteSnap")
				end
			else
				if isGoliath then
					vfx.setActionPose(slot, "VolcanicGroundSlam")
					rig.Model:SetAttribute("SlamPoseHoldUntil", nowClock + 0.36)
				end
				executeBehemothGroundSlam(slot)
				slot.NextMeleeAt = nowClock + slot.Species.MeleeCooldownSec
				slot.Phase = "Chase"
				vfx.setTelegraphAttribute(slot, "None")
			end
		end

	elseif slot.Phase == "Lunging" then
		local leftPlatePenalty = if isBipedalWendigo and wh.isShoulderPlateBroken(rt, true) then 0.82 else 1.0
		local lungeSpeed = slot.Species.MeleeLungeSpeed * leftPlatePenalty * (if rt.Crippled then 0.55 else 1.0)
		if moveSlotAlong(slot, slot.LungeDir, lungeSpeed, dt) then
			speedRatio = 1.3
			if isBipedalWendigo then
				sweepWendigoScytheClaws(slot, 8.2 * leftPlatePenalty, 0.82 * leftPlatePenalty)
			else
				local allowShelter = isDevSlot(slot)
				for _, player in Players:GetPlayers() do
					if slot.HitPlayersThisAttack[player] then
						continue
					end
					local ok, hrp = wh.isValidPlayerTarget(player, allowShelter)
					if ok and hrp and player.Character then
						if (hrp.Position - slot.Position).Magnitude <= slot.Species.MeleeRadiusStuds then
							slot.HitPlayersThisAttack[player] = true
							vfx.applyPlayerTrauma(
								player.Character,
								slot.Position,
								MELEE_HIT_LIMBS,
								slot.Species.MeleeDamage,
								slot.Species.MeleeLimbDamage,
								slot.Species.MeleeBleedRate,
								slot.Species.MeleeKnockbackMassMult,
								false,
								"Melee",
								slot.EvadedPlayersThisAttack
							)
						end
					end
				end
				damageBanditIfInReach(slot, slot.Species.MeleeRadiusStuds, 1.0)
			end
		else
			slot.PhaseEndAt = nowClock
		end

		if nowClock >= slot.PhaseEndAt then
			if isBipedalWendigo then
				-- Chain immediately into Strike 2: Right 7-Stud Claw Cross-Sweep!
				table.clear(slot.HitPlayersThisAttack)
				table.clear(slot.EvadedPlayersThisAttack)
				slot.Phase = "SlashCombo2"
				slot.PhaseStartAt = nowClock
				slot.PhaseDuration = 0.26
				slot.PhaseEndAt = nowClock + 0.26
				vfx.setWendigoPose(slot, "RakeSlashRight")
				vfx.spawnWendigoClawArcVfx(slot.Position, slot.Yaw, false, slot.Enraged)
				if bundle then
					bundle.MonsterEvent:FireAllClients("AttackImpact", rig.Model, rig.HeadPivot.Position, "BiteSnap")
				end
			else
				slot.Phase = "Chase"
				vfx.setTelegraphAttribute(slot, "None")
			end
		end

	elseif slot.Phase == "SlashCombo2" then
		local rightPlatePenalty = if wh.isShoulderPlateBroken(rt, false) then 0.82 else 1.0
		local comboSpeed = slot.Species.MeleeLungeSpeed * 0.72 * rightPlatePenalty * (if rt.Crippled then 0.55 else 1.0)
		if moveSlotAlong(slot, slot.LungeDir, comboSpeed, dt) then
			speedRatio = 1.2
			sweepWendigoScytheClaws(slot, 8.4 * rightPlatePenalty, 0.85 * rightPlatePenalty)
		end
		if nowClock >= slot.PhaseEndAt then
			slot.Phase = "Chase"
			vfx.setWendigoPose(slot, "None")
			vfx.setTelegraphAttribute(slot, "None")
		end

	elseif slot.Phase == "TelegraphPounce" then
		slot.CurrentMoveSpeed = 0.0
		if rt.Crippled then
			slot.Phase = "Chase"
			vfx.broadcastTelegraphCancel(slot)
			applySlotPose(slot, nowClock, nowServer, 0.0)
			return
		end
		if nowClock >= slot.PhaseEndAt then
			table.clear(slot.HitPlayersThisAttack)
			table.clear(slot.EvadedPlayersThisAttack)
			local flightDur = 0.52
			slot.Phase = "Pouncing"
			slot.PhaseStartAt = nowClock
			slot.PhaseDuration = flightDur
			slot.PhaseEndAt = nowClock + flightDur
			slot.NextPounceAt = nowClock + 7.4 * cdMult
			vfx.setWendigoPose(slot, "PounceAirborne")
			vfx.setTelegraphAttribute(slot, "Charging")
		end

	elseif slot.Phase == "Pouncing" then
		local frac = math.clamp((nowClock - slot.PhaseStartAt) / math.max(0.1, slot.PhaseDuration), 0.0, 1.0)
		local nextXZ = slot.PounceStartPos:Lerp(slot.PounceGoalPos, frac)
		if not isDevSlot(slot) and wh.isInsideOrNearShelter(nextXZ) then
			frac = 1.0
		else
			local gy = wh.sampleGroundY(nextXZ, slot.PounceGoalPos.Y - rig.HipHeight)
			local arcLift = math.sin(math.pi * frac) * 3.45
			slot.Position = Vector3.new(nextXZ.X, gy + rig.HipHeight + arcLift, nextXZ.Z)
		end
		if frac >= 0.78 then
			vfx.setWendigoPose(slot, "PounceSlam")
		end
		speedRatio = 1.35

		if frac >= 1.0 or nowClock >= slot.PhaseEndAt then
			vfx.snapSlotToGround(slot)
			local groundPos = Vector3.new(slot.Position.X, slot.Position.Y - rig.HipHeight, slot.Position.Z)
			vfx.spawnGroundSlamVfx(groundPos, 6.8, Color3.fromRGB(110, 255, 72))
			if bundle then
				bundle.MonsterEvent:FireAllClients("AttackImpact", rig.Model, groundPos, "GroundSlam")
			end
			local allowShelter = isDevSlot(slot)
			for _, player in Players:GetPlayers() do
				local ok, hrp = wh.isValidPlayerTarget(player, allowShelter)
				if ok and hrp and player.Character then
					local flat = Vector3.new(hrp.Position.X - slot.Position.X, 0, hrp.Position.Z - slot.Position.Z)
					if flat.Magnitude <= 6.8 then
						vfx.applyPlayerTrauma(
							player.Character,
							slot.Position,
							SLAM_CHARGE_LIMBS,
							slot.Species.MeleeDamage * 1.25,
							slot.Species.MeleeLimbDamage * 1.25,
							slot.Species.MeleeBleedRate + 1.0,
							slot.Species.MeleeKnockbackMassMult * 1.35,
							true,
							"Charge",
							slot.EvadedPlayersThisAttack
						)
					end
				end
			end
			slot.Phase = "Chase"
			vfx.setWendigoPose(slot, "None")
			vfx.setTelegraphAttribute(slot, "None")
		end

	elseif slot.Phase == "TelegraphShriek" then
		slot.CurrentMoveSpeed = 0.0
		if coreBroken then
			slot.Phase = "Chase"
			vfx.broadcastTelegraphCancel(slot)
			applySlotPose(slot, nowClock, nowServer, 0.0)
			return
		end
		if nowClock >= slot.PhaseEndAt then
			local groundPos = Vector3.new(slot.Position.X, slot.Position.Y - rig.HipHeight, slot.Position.Z)
			vfx.spawnExhaustBlackoutCloud(rig, groundPos, 17.5)
			table.clear(slot.EvadedPlayersThisAttack)
			local allowShelter = isDevSlot(slot)
			for _, player in Players:GetPlayers() do
				local ok, hrp = wh.isValidPlayerTarget(player, allowShelter)
				if ok and hrp and player.Character then
					if (hrp.Position - slot.Position).Magnitude <= 10.5 then
						vfx.applyPlayerTrauma(
							player.Character,
							slot.Position,
							MELEE_HIT_LIMBS,
							math.max(6.0, slot.Species.MeleeDamage * 0.42),
							slot.Species.MeleeLimbDamage * 0.50,
							0.0,
							9.5,
							true,
							"Melee",
							slot.EvadedPlayersThisAttack
						)
					end
				end
			end
			slot.NextShriekAt = nowClock + 16.5 * cdMult
			slot.Phase = "Chase"
			vfx.setWendigoPose(slot, "None")
			vfx.setTelegraphAttribute(slot, "None")
		end

	elseif slot.Phase == "TelegraphTailLash" then
		slot.CurrentMoveSpeed = 0.0
		local rem = slot.PhaseEndAt - nowClock
		if not isGoliath and rem <= 0.14 then
			vfx.setWendigoPose(slot, "WireLashSpin")
		end
		if nowClock >= slot.PhaseEndAt then
			vfx.clearSpitChargeVfx(slot)
			local tailReach = if isGoliath then 13.5 else 9.5
			if isGoliath then
				local groundPos = Vector3.new(slot.Position.X, slot.Position.Y - rig.HipHeight, slot.Position.Z)
				vfx.spawnGroundSlamVfx(groundPos, tailReach, Color3.fromRGB(255, 110, 24))
			else
				vfx.spawnWireLashShockVfx(slot.Position, tailReach)
			end
			if bundle then
				bundle.MonsterEvent:FireAllClients("AttackImpact", rig.Model, slot.Position, "GroundSlam")
			end
			table.clear(slot.EvadedPlayersThisAttack)
			local fwd = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
			local allowShelter = isDevSlot(slot)
			for _, player in Players:GetPlayers() do
				local ok, hrp = wh.isValidPlayerTarget(player, allowShelter)
				if ok and hrp and player.Character then
					local flat = Vector3.new(hrp.Position.X - slot.Position.X, 0, hrp.Position.Z - slot.Position.Z)
					local d = flat.Magnitude
					local dotFwd = if d > 0.1 then flat.Unit:Dot(fwd) else -1.0
					if d <= tailReach and dotFwd <= 0.35 then
						vfx.applyPlayerTrauma(
							player.Character,
							slot.Position,
							SLAM_CHARGE_LIMBS,
							slot.Species.MeleeDamage * 0.85,
							slot.Species.MeleeLimbDamage,
							if isGoliath then 2.4 else 1.2,
							if isGoliath then 22.0 else 16.0,
							true,
							"Melee",
							slot.EvadedPlayersThisAttack
						)
					end
				end
			end
			slot.NextTailLashAt = nowClock + (if isGoliath then 8.5 else 7.5) * cdMult
			slot.Phase = "Chase"
			vfx.setWendigoPose(slot, "None")
			vfx.setActionPose(slot, "None")
			vfx.setTelegraphAttribute(slot, "None")
		end

	elseif slot.Phase == "TelegraphCharge" then
		slot.CurrentMoveSpeed = 0.0
		if rt.Crippled then
			slot.Phase = "Chase"
			vfx.broadcastTelegraphCancel(slot)
			applySlotPose(slot, nowClock, nowServer, 0.0)
			return
		end
		slot.StridePhase += dt * 15.0
		speedRatio = 0.35
		if nowClock >= slot.PhaseEndAt then
			table.clear(slot.HitPlayersThisAttack)
			table.clear(slot.EvadedPlayersThisAttack)
			slot.Phase = "Charging"
			slot.PhaseEndAt = nowClock + (slot.Species.ChargeDurationSec or 1.05)
			slot.NextChargeAt = nowClock + (slot.Species.ChargeCooldownSec or 5.6)
			vfx.setTelegraphAttribute(slot, "Charging")
		end

	elseif slot.Phase == "Charging" then
		local chargeSpeed = slot.Species.ChargeSpeed or 34.0
		if moveSlotAlong(slot, slot.LungeDir, chargeSpeed, dt) then
			speedRatio = 1.4
			local allowShelter = isDevSlot(slot)
			for _, player in Players:GetPlayers() do
				if slot.HitPlayersThisAttack[player] then
					continue
				end
				local ok, hrp = wh.isValidPlayerTarget(player, allowShelter)
				if ok and hrp and player.Character then
					if (hrp.Position - slot.Position).Magnitude <= MonsterConfig.ChargeHitWidthStuds then
						slot.HitPlayersThisAttack[player] = true
						if bundle then
							bundle.MonsterEvent:FireAllClients("AttackImpact", rig.Model, hrp.Position, "HornImpact")
						end
						vfx.applyPlayerTrauma(
							player.Character,
							slot.Position,
							SLAM_CHARGE_LIMBS,
							slot.Species.ChargeDamage or slot.Species.MeleeDamage,
							slot.Species.ChargeLimbDamage or slot.Species.MeleeLimbDamage,
							3.0,
							slot.Species.ChargeKnockbackMassMult or 24.0,
							true,
							"Charge",
							slot.EvadedPlayersThisAttack
						)
					end
				end
			end
		else
			slot.PhaseEndAt = nowClock
		end
		if nowClock >= slot.PhaseEndAt then
			slot.Phase = "Chase"
			vfx.setActionPose(slot, "None")
			vfx.setTelegraphAttribute(slot, "None")
		end

	elseif slot.Phase == "TelegraphSpit" then
		slot.CurrentMoveSpeed = 0.0
		if rt.SacDestroyed then
			slot.Phase = "Chase"
			vfx.broadcastTelegraphCancel(slot)
			applySlotPose(slot, nowClock, nowServer, 0.0)
			return
		end
		if nowClock >= slot.PhaseEndAt then
			local baseAim = slot.LockedSpitPos + Vector3.new(0, 0.65, 0)
			if isBipedalWendigo or isGoliath then
				-- 3-Glob Cluster Salvo (Wendigo Corrupted Bile Mortar OR CinderGoliath Furnace Vent Eruption)
				local spreadSide = if isGoliath then 6.2 else 3.8
				local rightVec = Vector3.new(math.cos(slot.Yaw), 0, -math.sin(slot.Yaw))
				local fwdVec = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
				vfx.spawnAcidGlob(slot, baseAim, if isGoliath then 1.0 else 0.85)
				vfx.spawnAcidGlob(slot, baseAim + rightVec * spreadSide + fwdVec * 1.6, if isGoliath then 0.82 else 0.65)
				vfx.spawnAcidGlob(slot, baseAim - rightVec * spreadSide - fwdVec * 1.4, if isGoliath then 0.82 else 0.65)
			else
				vfx.spawnAcidGlob(slot, baseAim, 1.0)
			end
			slot.NextSpitAt = nowClock + slot.Species.SpitCooldownSec * cdMult
			slot.Phase = "Chase"
			vfx.setWendigoPose(slot, "None")
			vfx.setActionPose(slot, "None")
			vfx.setTelegraphAttribute(slot, "None")
		end
	end

	if nowClock >= slot.NextTrailRecordAt then
		slot.NextTrailRecordAt = nowClock + 1.15
		local groundFoot = Vector3.new(slot.Position.X, slot.Position.Y - rig.HipHeight, slot.Position.Z)
		local lastPt = slot.TrailPoints[#slot.TrailPoints]
		if not lastPt or (groundFoot - lastPt).Magnitude >= 6.0 then
			table.insert(slot.TrailPoints, groundFoot)
			if #slot.TrailPoints > 6 then
				table.remove(slot.TrailPoints, 1)
			end
			rig.Model:SetAttribute("TrackTrailCount", #slot.TrailPoints)
			for idx, pt in slot.TrailPoints do
				rig.Model:SetAttribute("TrackTrail_" .. tostring(idx), pt)
			end
		end
		local goalPos = if slot.TargetPlayer and slot.TargetPlayer.Character and slot.TargetPlayer.Character:FindFirstChild("HumanoidRootPart")
			then (slot.TargetPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart).Position
			elseif slot.Phase == "Return" then slot.HomePosition
			else slot.PatrolGoal
		rig.Model:SetAttribute("TrackGoalPos", goalPos)
		local nextPos1 = goalPos
		local nextPos2 = goalPos
		if slot.TargetPlayer == nil and slot.Phase == "Patrol" then
			if slot.PatrolPlan[1] then
				nextPos1 = slot.PatrolPlan[1]
			end
			if slot.PatrolPlan[2] then
				nextPos2 = slot.PatrolPlan[2]
			end
		elseif slot.PathIndex <= #slot.PathWaypoints then
			nextPos1 = slot.PathWaypoints[slot.PathIndex]
			nextPos2 = slot.PathWaypoints[slot.PathIndex + 1] or goalPos
		end
		rig.Model:SetAttribute("TrackNextPos1", nextPos1)
		rig.Model:SetAttribute("TrackNextPos2", nextPos2)
		rig.Model:SetAttribute("TrackFwdDir", Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw)))
		if slot.TargetPlayer == nil then
			setAlertState(slot, "None")
		end
	end

	applySlotPose(slot, nowClock, nowServer, speedRatio)
end


	return {
		setPatrolHabitAttribute = setPatrolHabitAttribute,
		applySlotPose = applySlotPose,
		emitAggroSfxIfDue = emitAggroSfxIfDue,
		rememberTargetPos = rememberTargetPos,
		spawnMonsterInSlot = spawnMonsterInSlot,
		stepSlot = stepSlot,
	}
end
