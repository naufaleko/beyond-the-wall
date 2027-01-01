--!strict
--!native

local Types = require(script.Types)
local LegSolver = require(script.LegSolver)
local TerrainFootIK = require(script.TerrainFootIK)

export type LimpStepProfile = Types.LimpStepProfile
export type LegIKTransforms = Types.LegIKTransforms
export type CrawlLegTransforms = Types.CrawlLegTransforms
export type HealthyTerrainIKResult = Types.HealthyTerrainIKResult
export type ProceduralFootIKImpl = Types.ProceduralFootIKImpl
export type ProceduralFootIK = Types.ProceduralFootIK

type LegChain = Types.LegChain

local ProceduralFootIK = {} :: ProceduralFootIKImpl
ProceduralFootIK.__index = ProceduralFootIK

-- Added outside each hip socket, so wide and narrow pelvises both get a natural stance
local STANCE_BEYOND_HIP = 0.19
local DANGER_STANCE_EXTRA_WIDTH = 0.24
local STEP_TRIGGER_IDLE = 0.78
local STEP_TRIGGER_MOVING = 0.80
local STEP_LEAD_TIME = 0.19
local MAX_STEP_LEAD = 1.15
local OVERSTRETCH_EMERGENCY_DIST = 2.05
local VELOCITY_SMOOTH_RATE = 10.0
-- Ground checks flicker for a frame or two, especially on replicated NPCs
local AIRBORNE_GRACE = 0.15
local AIR_LEG_EXTENSION = 0.90

function ProceduralFootIK.new(character: Model, rootPart: BasePart, lowerTorso: BasePart): ProceduralFootIK?
	local rootJoint = lowerTorso:FindFirstChild("Root")
	if not rootJoint or not rootJoint:IsA("AnimationConstraint") then
		return nil
	end
	if not rootJoint.Attachment0 or not rootJoint.Attachment1 then
		return nil
	end

	local leftLeg = LegSolver.buildLegChain(character, "Left")
	local rightLeg = LegSolver.buildLegChain(character, "Right")
	if not leftLeg or not rightLeg then
		return nil
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local initScale = 0.5 * (LegSolver.refreshLegMetrics(leftLeg) + LegSolver.refreshLegMetrics(rightLeg))
	local self = setmetatable({
		Character = character,
		RootPart = rootPart,
		LowerTorso = lowerTorso,
		RootAttach0 = rootJoint.Attachment0,
		RootAttach1 = rootJoint.Attachment1,
		LeftLeg = leftLeg,
		RightLeg = rightLeg,
		RayParams = rayParams,
		SmoothedPelvisOffsetY = 0.0,
		SmoothedIdlePlantAlpha = 0.0,
		SmoothedIdleFloatGap = 0.0,
		WasIdlePlanting = false,
		SmoothedFkStanceReachY = -(leftLeg.ThighLength + leftLeg.ShinLength + leftLeg.SoleOffset),
		FkStanceCalibrated = false,
		SmoothedVelXZ = Vector3.zero,
		AirTime = 0.0,
		StandLift = 0.0,
		DragFilterVersion = 0,
		WasUnevenTerrain = false,
		LiveLegScale = initScale,
		LastMetricsRefreshClock = os.clock(),
	}, ProceduralFootIK)

	return self
end

-- Throttle attachment vector reads to 2Hz instead of 120 reads/sec per character while catching scale changes
function ProceduralFootIK:GetLegScale(): number
	local now = os.clock()
	if (now - self.LastMetricsRefreshClock) >= 0.50 then
		self.LastMetricsRefreshClock = now
		self.LiveLegScale = 0.5 * (LegSolver.refreshLegMetrics(self.LeftLeg) + LegSolver.refreshLegMetrics(self.RightLeg))
	end
	return self.LiveLegScale
end

local function resetLegTerrainState(leg: LegChain, rootXZ: Vector3)
	leg.TerrainIsLocked = false
	leg.TerrainLockAlpha = 0.0
	leg.TerrainIkAlpha = 0.0
	leg.SmoothedGroundY = nil
	leg.TerrainLockedXZ = rootXZ
	leg.TerrainLockedHeading = -Vector3.zAxis
	leg.TerrainLockedPart = nil
end

function ProceduralFootIK:ResetTerrainState()
	self.LastMetricsRefreshClock = -10.0
	local rootXZ = if self.RootPart and self.RootPart.Parent
		then Vector3.new(self.RootPart.Position.X, 0.0, self.RootPart.Position.Z)
		else Vector3.zero
	resetLegTerrainState(self.LeftLeg, rootXZ)
	resetLegTerrainState(self.RightLeg, rootXZ)
	self.SmoothedPelvisOffsetY = 0.0
	self.SmoothedIdlePlantAlpha = 0.0
	self.SmoothedIdleFloatGap = 0.0
	self.WasIdlePlanting = false
end

function ProceduralFootIK:Reset()
	self.LeftLeg.Initialized = false
	self.LeftLeg.IsStepping = false
	self.LeftLeg.StepProgress = 0.0
	self.RightLeg.Initialized = false
	self.RightLeg.IsStepping = false
	self.RightLeg.StepProgress = 0.0
	self:ResetTerrainState()
	self.FkStanceCalibrated = false
	self.SmoothedVelXZ = Vector3.zero
	self.AirTime = 0.0
	self.StandLift = 0.0
end

-- Root centre to sole for this exact avatar; Humanoid.HipHeight already carries its body scale
function ProceduralFootIK:_getStandHeight(): number
	local humanoid = self.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.HipHeight > 0.05 then
		return humanoid.HipHeight + self.RootPart.Size.Y * 0.5
	end
	return LegSolver.RAY_FALLBACK_BELOW_ROOT * math.max(self.LiveLegScale, 0.5)
end

-- Loose limbs hang their weight on the root, so Humanoid rides lower than its standing height in ragdoll modes.
-- Returns how far to raise the pelvis so the legs stand instead of squatting.
function ProceduralFootIK:GetStandLift(dt: number, isGrounded: boolean): number
	local target = 0.0
	if isGrounded and self.LeftLeg.Initialized and self.RightLeg.Initialized then
		local floorY = 0.5 * (self.LeftLeg.PlantedPos.Y + self.RightLeg.PlantedPos.Y)
		local sag = self:_getStandHeight() - (self.RootPart.Position.Y - floorY)
		target = math.clamp(sag, 0.0, 0.30 * (self.LeftLeg.ThighLength + self.LeftLeg.ShinLength))
	end
	self.StandLift += (target - self.StandLift) * (1.0 - math.exp(-12.0 * dt))
	return self.StandLift
end

function ProceduralFootIK:_sampleFoothold(xzPos: Vector3, refY: number): (Vector3, Vector3, boolean)
	self.DragFilterVersion = LegSolver.filterDraggedBodies(self.RayParams, self.Character, self.DragFilterVersion)
	local s = math.max(self.LiveLegScale, 0.5)
	local origin = Vector3.new(xzPos.X, refY + LegSolver.RAY_ORIGIN_ABOVE_ROOT * s, xzPos.Z)
	local standHeight = self:_getStandHeight()
	local supportY = self.RootPart.Position.Y - standHeight
	local castDist = math.max(LegSolver.RAY_CAST_DIST * s, LegSolver.RAY_ORIGIN_ABOVE_ROOT * s + standHeight * 1.4)
	local result = LegSolver.raycastSolidFloor(origin, castDist, self.RayParams, supportY)
	if result then
		return result.Position, result.Normal, true
	end
	return Vector3.new(xzPos.X, supportY, xzPos.Z), Vector3.yAxis, false
end

function ProceduralFootIK:_updateLegFoothold(
	leg: LegChain,
	otherLeg: LegChain,
	dt: number,
	rootPos: Vector3,
	rightFlat: Vector3,
	lookFlat: Vector3,
	velXZ: Vector3,
	isGrounded: boolean,
	danger: number,
	downhillDir: Vector3,
	slopeAngleDeg: number,
	legInjury: number,
	otherInjury: number,
	jitterScale: number,
	captureBias: Vector3
): (Vector3, Vector3, boolean)
	local scale = math.clamp(self.LiveLegScale, 0.50, 2.20)
	local hipHalfWidth = math.max(math.abs(leg.HipAttach0.Position.X), 0.12 * scale)
	local stanceHalfWidth = hipHalfWidth
		+ (STANCE_BEYOND_HIP + danger * DANGER_STANCE_EXTRA_WIDTH + legInjury * 0.16) * scale
	local speed = velXZ.Magnitude
	local reliefBias = math.max(0.0, otherInjury - legInjury)
	local leadScale = if legInjury > 0.0 then (1.0 - legInjury * 0.78) else (1.0 + reliefBias * 0.16)
	local leadDist = math.min(speed * STEP_LEAD_TIME, MAX_STEP_LEAD * scale) * math.clamp(leadScale, 0.16, 1.20)
	local leadVec = if speed > 0.3 then velXZ.Unit * leadDist else Vector3.zero

	local idleUnloadBias = if speed < 1.0 and legInjury > otherInjury
		then (lookFlat * ((legInjury - otherInjury) * 0.36 * scale))
			+ (rightFlat * (leg.SideSign * 0.10 * scale * (legInjury - otherInjury)))
		else Vector3.zero

	local slopeBias = if slopeAngleDeg >= 12.0 and downhillDir.Magnitude > 0.01
		then downhillDir * (math.clamp((slopeAngleDeg - 10.0) * 0.015, 0.0, 0.35) * scale)
		else Vector3.zero

	local function keepOnOwnSide(xz: Vector3): Vector3
		local minSide = hipHalfWidth * 0.85
		local side = (xz - rootPos):Dot(rightFlat) * leg.SideSign
		return if side < minSide then xz + rightFlat * (leg.SideSign * (minSide - side)) else xz
	end

	local restXZ = rootPos + (rightFlat * (leg.SideSign * stanceHalfWidth)) + idleUnloadBias
	local idealXZ = restXZ + leadVec + slopeBias + captureBias
	local groundPos, groundNormal = self:_sampleFoothold(idealXZ, rootPos.Y)

	-- A missed ray while the Humanoid stands (ledge, odd collision) keeps the leg at standing height
	if not isGrounded then
		leg.IsStepping = false
		leg.StepProgress = 0.0
		local hipDrop = self.RootAttach0.Position.Y - self.RootAttach1.Position.Y + leg.HipAttach0.Position.Y
		local hangLength = (leg.ThighLength + leg.ShinLength) * AIR_LEG_EXTENSION + leg.SoleOffset
		local airTarget = restXZ + Vector3.new(0.0, hipDrop - hangLength, 0.0)
		-- Carry the target with the body, or a fast fall leaves the feet behind and folds the knees
		leg.PlantedPos += self.RootPart.AssemblyLinearVelocity * dt
		leg.PlantedPos = leg.PlantedPos:Lerp(airTarget, 1.0 - math.exp(-10.0 * dt))
		leg.PlantedNormal = Vector3.yAxis
		leg.Initialized = false
		return leg.PlantedPos + Vector3.new(0.0, leg.SoleOffset, 0.0), Vector3.yAxis, false
	end

	local teleportDist = LegSolver.TELEPORT_RESET_DIST * math.max(scale, 0.75)
	if not leg.Initialized then
		-- Start from where the foot really is so entering stumble does not pop it
		local footPos, footNormal, footHit = self:_sampleFoothold(leg.FootPart.Position, rootPos.Y)
		if footHit and (footPos - groundPos).Magnitude <= teleportDist then
			leg.PlantedPos = footPos
			leg.PlantedNormal = footNormal
			leg.IsStepping = false
			leg.StepProgress = 0.0
			leg.Initialized = true
		end
	end

	if not leg.Initialized or (leg.PlantedPos - groundPos).Magnitude > teleportDist then
		leg.PlantedPos = groundPos
		leg.PlantedNormal = groundNormal
		leg.IsStepping = false
		leg.StepProgress = 0.0
		leg.Initialized = true
		return groundPos + groundNormal * leg.SoleOffset, groundNormal, false
	end

	local justPlanted = false

	if leg.IsStepping then
		if leg.StepProgress < 0.55 then
			-- Retargeting must respect the midline too, or the landed foot steps again at once
			local newPos, newNormal, newHit = self:_sampleFoothold(keepOnOwnSide(idealXZ), rootPos.Y)
			if newHit then
				local alpha = 1.0 - math.exp(-14.0 * dt)
				leg.StepTargetPos = leg.StepTargetPos:Lerp(newPos, alpha)
				leg.StepTargetNormal = leg.StepTargetNormal:Lerp(newNormal, alpha)
			end
		end

		leg.StepProgress = math.min(1.0, leg.StepProgress + dt / math.max(leg.StepDuration, 0.08))
		local s = leg.StepProgress
		local eased = s * s * (3.0 - 2.0 * s)

		local lerpedPos = leg.StepStartPos:Lerp(leg.StepTargetPos, eased)
		local arcLift = math.sin(s * math.pi) ^ 2 * leg.StepArcHeight
		local lerpedNormal = leg.StepStartNormal:Lerp(leg.StepTargetNormal, eased)
		local footPos = lerpedPos + Vector3.new(0.0, arcLift, 0.0)

		if leg.StepProgress >= 1.0 then
			leg.IsStepping = false
			leg.StepProgress = 0.0
			leg.PlantedPos = leg.StepTargetPos
			leg.PlantedNormal = leg.StepTargetNormal
			justPlanted = true
		end

		return footPos + lerpedNormal * leg.SoleOffset, lerpedNormal, justPlanted
	end

	local relFromIdeal = leg.PlantedPos - groundPos
	local horizErr = Vector3.new(relFromIdeal.X, 0.0, relFromIdeal.Z).Magnitude
	local relFromRest = leg.PlantedPos - restXZ
	local distFromRest = Vector3.new(relFromRest.X, 0.0, relFromRest.Z).Magnitude

	local relFromRoot = leg.PlantedPos - rootPos
	local localSidePos = relFromRoot:Dot(rightFlat) * leg.SideSign
	local crossedMidline = localSidePos < (0.12 * scale)

	local baseTrigger = (if speed > 2.5 then STEP_TRIGGER_MOVING else STEP_TRIGGER_IDLE) * scale
	local triggerDist = baseTrigger * (1.0 - reliefBias * 0.42) * (1.0 - legInjury * 0.22)
	local canOverlapEmergency = distFromRest >= (OVERSTRETCH_EMERGENCY_DIST * scale)
		or (crossedMidline and (not otherLeg.IsStepping or otherLeg.StepProgress >= 0.65))

	if (horizErr >= triggerDist or crossedMidline) and (not otherLeg.IsStepping or canOverlapEmergency) then
		local jitterSide = (math.random() * 2.0 - 1.0) * 0.14 * scale * jitterScale
		local jitterFwd = (math.random() * 2.0 - 1.0) * 0.12 * scale * jitterScale
		local targetCandidateXZ = keepOnOwnSide(idealXZ + rightFlat * jitterSide + lookFlat * jitterFwd)

		local targetPos, targetNormal = self:_sampleFoothold(targetCandidateXZ, rootPos.Y)
		local heightDiff = math.max(0.0, targetPos.Y - leg.PlantedPos.Y)

		local baseDur = math.clamp(0.28 - (speed / math.max(scale, 0.5)) * 0.011, 0.15, 0.28)
		local limpDurScale = (1.0 + legInjury * 0.45) * (1.0 - reliefBias * 0.24)
		local baseArc = math.clamp((0.30 + (speed / math.max(scale, 0.5)) * 0.018) * scale + heightDiff * 0.55, 0.24 * scale, 0.62 * scale)
		local limpArcScale = if legInjury > 0.0
			then math.max(0.14, 1.0 - legInjury * 0.72)
			else (1.0 + reliefBias * 0.18)

		leg.IsStepping = true
		leg.StepProgress = 0.0
		leg.StepStartPos = leg.PlantedPos
		leg.StepStartNormal = leg.PlantedNormal
		leg.StepTargetPos = targetPos
		leg.StepTargetNormal = targetNormal
		leg.StepDuration = math.clamp(baseDur * limpDurScale, 0.11, 0.46)
		leg.StepArcHeight = math.max(0.06 * scale, baseArc * limpArcScale)
	end

	return leg.PlantedPos + leg.PlantedNormal * leg.SoleOffset, leg.PlantedNormal, false
end

local function computeStepFootPose(
	leg: LegChain,
	ankleTarget: Vector3,
	normal: Vector3,
	legInjury: number,
	swingArc: number,
	standUnload: number
): (Vector3, number)
	if leg.IsStepping then
		local toe = (-math.sin(leg.StepProgress * math.pi * 2.0) * 0.14 * (1.0 - legInjury * 0.65))
			- (legInjury * 0.28 * swingArc)
		return ankleTarget, toe
	elseif standUnload > 0.02 then
		return ankleTarget + normal * (standUnload * 0.13), -(standUnload * 0.24)
	end
	return ankleTarget, 0.0
end

function ProceduralFootIK:Step(
	dt: number,
	rootTransform: CFrame,
	isGrounded: boolean,
	danger: number,
	downhillDir: Vector3,
	slopeAngleDeg: number,
	limpProfile: LimpStepProfile?,
	captureOffset: Vector3?
): LegIKTransforms
	local leftInjury = if limpProfile then math.clamp(limpProfile.LeftInjury, 0.0, 1.0) else 0.0
	local rightInjury = if limpProfile then math.clamp(limpProfile.RightInjury, 0.0, 1.0) else 0.0
	local jitterScale = if limpProfile then math.clamp(limpProfile.JitterScale, 0.0, 1.0) else 1.0
	self:GetLegScale()

	-- Reach toward the point where a planted foot would stop the fall
	local captureBias = Vector3.zero
	if captureOffset and captureOffset.Magnitude > 0.05 then
		captureBias = captureOffset.Unit * math.min(captureOffset.Magnitude * 0.35, 0.55 * self.LiveLegScale)
	end

	local rootCF = self.RootPart.CFrame
	local rootPos = rootCF.Position
	local vel = self.RootPart.AssemblyLinearVelocity
	local rawVelXZ = Vector3.new(vel.X, 0.0, vel.Z)
	self.SmoothedVelXZ = self.SmoothedVelXZ:Lerp(rawVelXZ, 1.0 - math.exp(-VELOCITY_SMOOTH_RATE * dt))
	local velXZ = self.SmoothedVelXZ
	self.AirTime = if isGrounded then 0.0 else self.AirTime + dt
	isGrounded = self.AirTime < AIRBORNE_GRACE
	local rightFlat, lookFlat = LegSolver.buildFlatBasis(rootCF)

	local leftAnkleTarget, leftNormal, leftPlanted = self:_updateLegFoothold(
		self.LeftLeg,
		self.RightLeg,
		dt,
		rootPos,
		rightFlat,
		lookFlat,
		velXZ,
		isGrounded,
		danger,
		downhillDir,
		slopeAngleDeg,
		leftInjury,
		rightInjury,
		jitterScale,
		captureBias
	)

	local rightAnkleTarget, rightNormal, rightPlanted = self:_updateLegFoothold(
		self.RightLeg,
		self.LeftLeg,
		dt,
		rootPos,
		rightFlat,
		lookFlat,
		velXZ,
		isGrounded,
		danger,
		downhillDir,
		slopeAngleDeg,
		rightInjury,
		leftInjury,
		jitterScale,
		captureBias
	)

	local leftSwingArc = if self.LeftLeg.IsStepping then math.sin(self.LeftLeg.StepProgress * math.pi) else 0.0
	local rightSwingArc = if self.RightLeg.IsStepping then math.sin(self.RightLeg.StepProgress * math.pi) else 0.0

	local standFade = if isGrounded then (1.0 - math.clamp(velXZ.Magnitude / 1.1, 0.0, 1.0)) else 0.0
	local leftUnload = math.max(0.0, leftInjury - rightInjury) * standFade
	local rightUnload = math.max(0.0, rightInjury - leftInjury) * standFade

	local leftSolvedTarget, leftSwingToe =
		computeStepFootPose(self.LeftLeg, leftAnkleTarget, leftNormal, leftInjury, leftSwingArc, leftUnload)
	local rightSolvedTarget, rightSwingToe =
		computeStepFootPose(self.RightLeg, rightAnkleTarget, rightNormal, rightInjury, rightSwingArc, rightUnload)

	local lowerTorsoCF = rootCF * self.RootAttach0.CFrame * rootTransform * self.RootAttach1.CFrame:Inverse()
	local leftHipWorldCF = lowerTorsoCF * self.LeftLeg.HipAttach0.CFrame
	local rightHipWorldCF = lowerTorsoCF * self.RightLeg.HipAttach0.CFrame

	local lHip, lKnee, lAnkle = LegSolver.solveTwoBoneLegExact(
		self.LeftLeg,
		leftHipWorldCF,
		leftSolvedTarget,
		leftNormal,
		lookFlat,
		rightFlat,
		leftSwingToe
	)

	local rHip, rKnee, rAnkle = LegSolver.solveTwoBoneLegExact(
		self.RightLeg,
		rightHipWorldCF,
		rightSolvedTarget,
		rightNormal,
		lookFlat,
		rightFlat,
		rightSwingToe
	)

	local justPlantedSide = 0
	if leftPlanted then
		justPlantedSide = -1
	elseif rightPlanted then
		justPlantedSide = 1
	end

	local leftFwd = (leftSolvedTarget - rootPos):Dot(lookFlat)
	local rightFwd = (rightSolvedTarget - rootPos):Dot(lookFlat)
	local hipTwistBias = math.clamp((rightFwd - leftFwd) * 0.10, -0.18, 0.18)

	return {
		LeftHip = lHip,
		LeftKnee = lKnee,
		LeftAnkle = lAnkle,
		RightHip = rHip,
		RightKnee = rKnee,
		RightAnkle = rAnkle,
		JustPlantedSide = justPlantedSide,
		SteppingWeight = math.max(leftSwingArc, rightSwingArc),
		LeftIsStepping = self.LeftLeg.IsStepping,
		RightIsStepping = self.RightLeg.IsStepping,
		LeftSwingArc = leftSwingArc,
		RightSwingArc = rightSwingArc,
		HipTwistBias = hipTwistBias,
	}
end

function ProceduralFootIK:StepCrawl(
	rootTransform: CFrame,
	crawlPhase: number,
	moveBlend: number,
	yawRate: number
): CrawlLegTransforms
	local scale = math.clamp(self:GetLegScale(), 0.50, 2.20)
	local rootCF = self.RootPart.CFrame
	local rightFlat, lookFlat = LegSolver.buildFlatBasis(rootCF)

	local lowerTorsoCF = rootCF * self.RootAttach0.CFrame * rootTransform * self.RootAttach1.CFrame:Inverse()
	local turnWhip = math.clamp(yawRate * 0.28, -0.45, 0.45) * scale

	local function solveCrawlSide(leg: LegChain, sidePhaseOffset: number): (CFrame, CFrame, CFrame)
		local hipWorldCF = lowerTorsoCF * leg.HipAttach0.CFrame
		local hipPos = hipWorldCF.Position
		local totalLen = leg.ThighLength + leg.ShinLength

		local dragWave = math.sin(crawlPhase + sidePhaseOffset) * moveBlend
		local limpQuiver = math.sin(crawlPhase * 3.0 + sidePhaseOffset * 1.7) * 0.018 * moveBlend
		local trailDist = totalLen * (0.90 - dragWave * 0.065)
		local splayDist = leg.SideSign * (0.35 + dragWave * 0.085) * scale

		local targetXZ = hipPos - (lookFlat * trailDist) + (rightFlat * (splayDist + turnWhip))
		local ankleGround, _, hitAnkle = self:_sampleFoothold(targetXZ, hipPos.Y)
		local midXZ = (hipPos + targetXZ) * 0.5
		local kneeGround, _, hitKnee = self:_sampleFoothold(midXZ, hipPos.Y)

		local minAnkleY = if hitAnkle then ankleGround.Y + math.max(leg.SoleOffset + 0.16 * scale, 0.38 * scale) else hipPos.Y - 0.20 * scale
		local minKneeY = if hitKnee then kneeGround.Y + 0.44 * scale else hipPos.Y - 0.15 * scale
		local targetY = math.max(minAnkleY, minKneeY * 2.0 - hipPos.Y + 0.14 * scale)
		local targetWorldPos = Vector3.new(targetXZ.X, targetY, targetXZ.Z)

		local poleWorld = ((-Vector3.yAxis * 0.34) + (rightFlat * (leg.SideSign * 0.94))).Unit
		local poleLocal = hipWorldCF:VectorToObjectSpace(poleWorld)
		local relaxedAnkle = CFrame.Angles(
			-0.86 + dragWave * 0.08 + limpQuiver,
			leg.SideSign * 0.08,
			leg.SideSign * (0.17 + dragWave * 0.07)
		)

		return LegSolver.solveTwoBoneLegExact(
			leg,
			hipWorldCF,
			targetWorldPos,
			Vector3.yAxis,
			lookFlat,
			rightFlat,
			0.0,
			poleLocal,
			relaxedAnkle
		)
	end

	local lHip, lKnee, lAnkle = solveCrawlSide(self.LeftLeg, 0.0)
	local rHip, rKnee, rAnkle = solveCrawlSide(self.RightLeg, math.pi * 0.92)

	return {
		LeftHip = lHip,
		LeftKnee = lKnee,
		LeftAnkle = lAnkle,
		RightHip = rHip,
		RightKnee = rKnee,
		RightAnkle = rAnkle,
	}
end

function ProceduralFootIK:SolveWorldFoot(
	sideSign: number,
	rootWorldCF: CFrame,
	rootTransform: CFrame,
	footGroundPos: Vector3,
	floorNormal: Vector3,
	facingLookFlat: Vector3,
	facingRightFlat: Vector3,
	toePitchRad: number?
): (CFrame, CFrame, CFrame)
	local leg = if sideSign == -1 then self.LeftLeg else self.RightLeg
	self:GetLegScale()
	local lowerTorsoCF = rootWorldCF * self.RootAttach0.CFrame * rootTransform * self.RootAttach1.CFrame:Inverse()
	local hipWorldCF = lowerTorsoCF * leg.HipAttach0.CFrame
	local safeNormal = if floorNormal.Magnitude > 0.01 then floorNormal.Unit else Vector3.yAxis
	local targetAnklePos = footGroundPos + safeNormal * leg.SoleOffset

	local poleWorld = (facingLookFlat * 0.92 + facingRightFlat * (leg.SideSign * 0.24) + Vector3.yAxis * 0.14).Unit
	local poleLocal = hipWorldCF:VectorToObjectSpace(poleWorld)

	return LegSolver.solveTwoBoneLegExact(
		leg,
		hipWorldCF,
		targetAnklePos,
		safeNormal,
		facingLookFlat,
		facingRightFlat,
		toePitchRad or 0.0,
		poleLocal,
		nil
	)
end

function ProceduralFootIK:StepHealthyTerrainIK(
	dt: number,
	nominalFloorY: number,
	baseRootTransform: CFrame,
	leftHipBase: CFrame,
	leftKneeBase: CFrame,
	leftAnkleBase: CFrame,
	rightHipBase: CFrame,
	rightKneeBase: CFrame,
	rightAnkleBase: CFrame,
	isGrounded: boolean,
	planarSpeed: number,
	maxPelvisDrop: number,
	lockHeightThresh: number,
	unlockHeightThresh: number,
	maxLockDrift: number,
	idlePlantTarget: number?
): HealthyTerrainIKResult
	return TerrainFootIK.stepHealthyTerrainIK(
		self,
		dt,
		nominalFloorY,
		baseRootTransform,
		leftHipBase,
		leftKneeBase,
		leftAnkleBase,
		rightHipBase,
		rightKneeBase,
		rightAnkleBase,
		isGrounded,
		planarSpeed,
		maxPelvisDrop,
		lockHeightThresh,
		unlockHeightThresh,
		maxLockDrift,
		idlePlantTarget
	)
end

return ProceduralFootIK
