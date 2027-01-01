--!strict
--!native

local Types = require(script.Parent.Types)
local LegSolver = require(script.Parent.LegSolver)

type LegChain = Types.LegChain
type HealthyTerrainIKResult = Types.HealthyTerrainIKResult
type ProceduralFootIK = Types.ProceduralFootIK

local GROUND_Y_SNAP_THRESHOLD = 0.01
local GROUND_Y_JUMP_THRESHOLD = 2.0
local GROUND_Y_LERP_RATE = 16.0

local TerrainFootIK = {}

local function getSoleToAnkleLocal(leg: LegChain): Vector3
	return Vector3.new(
		leg.AnkleAttach1.Position.X,
		leg.FootPart.Size.Y * 0.5 + leg.AnkleAttach1.Position.Y,
		leg.AnkleAttach1.Position.Z
	)
end

-- ALS v4 healthy terrain foot locking & slope pelvis drop computed from pure current-frame FK (zero 1-frame feedback)
function TerrainFootIK.stepHealthyTerrainIK(
	self: ProceduralFootIK,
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
	local safeDt = math.clamp(dt, 1.0 / 240.0, 0.10)
	self.DragFilterVersion = LegSolver.filterDraggedBodies(self.RayParams, self.Character, self.DragFilterVersion)
	local legScale = self:GetLegScale()
	local rootCF = self.RootPart.CFrame
	local baseRootWorldRot = (rootCF * self.RootAttach0.CFrame * baseRootTransform).Rotation
	local wantIdlePlant = if isGrounded then math.clamp(idlePlantTarget or 0.0, 0.0, 1.0) else 0.0
	if not isGrounded then
		self.WasIdlePlanting = false
		local decay = 1.0 - math.exp(-14.0 * safeDt)
		self.SmoothedPelvisOffsetY += (0.0 - self.SmoothedPelvisOffsetY) * decay
		self.SmoothedIdlePlantAlpha += (0.0 - self.SmoothedIdlePlantAlpha) * decay
		self.SmoothedIdleFloatGap += (0.0 - self.SmoothedIdleFloatGap) * decay
		if math.abs(self.SmoothedPelvisOffsetY) < 0.003 then
			self.SmoothedPelvisOffsetY = 0.0
		end
		if self.SmoothedIdlePlantAlpha < 0.004 then
			self.SmoothedIdlePlantAlpha = 0.0
		end
		if self.SmoothedIdleFloatGap < 0.002 then
			self.SmoothedIdleFloatGap = 0.0
		end
		self.LeftLeg.TerrainIsLocked = false
		self.RightLeg.TerrainIsLocked = false
		self.LeftLeg.TerrainLockedPart = nil
		self.RightLeg.TerrainLockedPart = nil
		self.LeftLeg.TerrainLockAlpha += (0.0 - self.LeftLeg.TerrainLockAlpha) * decay
		self.RightLeg.TerrainLockAlpha += (0.0 - self.RightLeg.TerrainLockAlpha) * decay
		self.LeftLeg.TerrainIkAlpha += (0.0 - self.LeftLeg.TerrainIkAlpha) * decay
		self.RightLeg.TerrainIkAlpha += (0.0 - self.RightLeg.TerrainIkAlpha) * decay
		local airLocalDelta = baseRootWorldRot:VectorToObjectSpace(Vector3.new(0.0, self.SmoothedPelvisOffsetY, 0.0))
		return {
			Applied = math.abs(self.SmoothedPelvisOffsetY) > 0.003,
			PelvisOffsetY = self.SmoothedPelvisOffsetY,
			LocalPelvisDelta = airLocalDelta,
			LeftBlend = 0.0,
			RightBlend = 0.0,
			LeftHip = leftHipBase,
			LeftKnee = leftKneeBase,
			LeftAnkle = leftAnkleBase,
			RightHip = rightHipBase,
			RightKnee = rightKneeBase,
			RightAnkle = rightAnkleBase,
		}
	end

	local enteringIdlePlant = (wantIdlePlant >= 0.5) and not self.WasIdlePlanting
	self.WasIdlePlanting = wantIdlePlant >= 0.5

	local idleRate = if wantIdlePlant > self.SmoothedIdlePlantAlpha then 14.0 else 28.0
	self.SmoothedIdlePlantAlpha += (wantIdlePlant - self.SmoothedIdlePlantAlpha) * (1.0 - math.exp(-idleRate * safeDt))
	if self.SmoothedIdlePlantAlpha < 0.004 then
		self.SmoothedIdlePlantAlpha = 0.0
	elseif self.SmoothedIdlePlantAlpha > 0.996 then
		self.SmoothedIdlePlantAlpha = 1.0
	end
	local idleAlpha = self.SmoothedIdlePlantAlpha

	local rootPos = rootCF.Position
	local baseLowerTorsoCF = rootCF * self.RootAttach0.CFrame * baseRootTransform * self.RootAttach1.CFrame:Inverse()
	local rightFlat, lookFlat = LegSolver.buildFlatBasis(baseLowerTorsoCF)

	local scaledLockH = lockHeightThresh * legScale
	local scaledUnlockH = unlockHeightThresh * legScale
	local scaledMaxDrift = maxLockDrift * legScale
	local scaledMaxDrop = maxPelvisDrop * legScale
	local scaledTeleportDist = LegSolver.TELEPORT_RESET_DIST * math.max(legScale, 0.75)

	local function evalFkChain(leg: LegChain, hipB: CFrame, kneeB: CFrame, ankleB: CFrame)
		local hipSocketCF = baseLowerTorsoCF * leg.HipAttach0.CFrame
		local upperCF = hipSocketCF * hipB * leg.HipAttach1.CFrame:Inverse()
		local lowerCF = upperCF * leg.KneeAttach0.CFrame * kneeB * leg.KneeAttach1.CFrame:Inverse()
		local footCF = lowerCF * leg.AnkleAttach0.CFrame * ankleB * leg.AnkleAttach1.CFrame:Inverse()
		local solePos = (footCF * CFrame.new(0.0, -leg.FootPart.Size.Y * 0.5, 0.0)).Position
		return upperCF, footCF, solePos
	end

	local lUpperCF, lFootCF, lSole = evalFkChain(self.LeftLeg, leftHipBase, leftKneeBase, leftAnkleBase)
	local rUpperCF, rFootCF, rSole = evalFkChain(self.RightLeg, rightHipBase, rightKneeBase, rightAnkleBase)

	-- Self-calibrate FK stance sole reach below RootPart so animLift == 0 at stance on every avatar height/package
	local curMinSoleRelY = math.min(lSole.Y - rootPos.Y, rSole.Y - rootPos.Y)
	if not self.FkStanceCalibrated then
		self.SmoothedFkStanceReachY = curMinSoleRelY
		self.FkStanceCalibrated = true
	else
		local calRate = if curMinSoleRelY < self.SmoothedFkStanceReachY then 18.0 else 2.6
		self.SmoothedFkStanceReachY += (curMinSoleRelY - self.SmoothedFkStanceReachY) * (1.0 - math.exp(-calRate * safeDt))
	end
	local fkFloorY = rootPos.Y + self.SmoothedFkStanceReachY

	local function evalAnimatedFoot(leg: LegChain, upperCF: CFrame, footCF: CFrame, solePos: Vector3)
		local animLift = math.max(0.0, solePos.Y - fkFloorY)
		local rawXZ = Vector3.new(solePos.X, 0.0, solePos.Z)
		local footLookFlat = Vector3.new(footCF.LookVector.X, 0.0, footCF.LookVector.Z)
		local rawHeading = if footLookFlat.Magnitude > 0.05 then footLookFlat.Unit else lookFlat

		-- Follow moving platforms/convoys cleanly when standing on a dynamic BasePart
		local lockedPart = leg.TerrainLockedPart
		if lockedPart and lockedPart.Parent then
			local pcf = lockedPart.CFrame
			local wPos = pcf:PointToWorldSpace(leg.TerrainLockedPartLocalPos)
			leg.TerrainLockedXZ = Vector3.new(wPos.X, 0.0, wPos.Z)
			local wHead = pcf:VectorToWorldSpace(leg.TerrainLockedPartLocalHeading)
			local wHeadFlat = Vector3.new(wHead.X, 0.0, wHead.Z)
			if wHeadFlat.Magnitude > 0.05 then
				leg.TerrainLockedHeading = wHeadFlat.Unit
			end
		else
			leg.TerrainLockedPart = nil
		end

		if enteringIdlePlant then
			leg.TerrainIsLocked = true
			leg.TerrainLockedXZ = rawXZ
			leg.TerrainLockedHeading = rawHeading
			leg.TerrainLockedPart = nil
		end

		local driftLimit = if idleAlpha >= 0.25
			then 0.28 * legScale
			elseif planarSpeed < 1.2 * legScale then math.min(scaledMaxDrift, 0.52 * legScale)
			else scaledMaxDrift
		local drift = (rawXZ - leg.TerrainLockedXZ).Magnitude
		if drift > scaledTeleportDist then
			leg.TerrainIsLocked = false
			leg.TerrainLockAlpha = 0.0
			leg.TerrainLockedXZ = rawXZ
			leg.TerrainLockedHeading = rawHeading
			leg.TerrainLockedPart = nil
		end

		local lockHeightGate = if idleAlpha >= 0.25 then math.max(scaledLockH, 0.28 * legScale) else scaledLockH
		local headingCos = rawHeading:Dot(leg.TerrainLockedHeading)
		local reanchored = enteringIdlePlant
		if not leg.TerrainIsLocked then
			if animLift <= lockHeightGate then
				leg.TerrainIsLocked = true
				leg.TerrainLockedXZ = rawXZ
				leg.TerrainLockedHeading = rawHeading
				reanchored = true
			end
		elseif (idleAlpha < 0.5 and animLift >= scaledUnlockH) or drift > driftLimit or headingCos < 0.898 then
			if idleAlpha >= 0.5 then
				local glide = 1.0 - math.exp(-14.0 * safeDt)
				leg.TerrainLockedXZ = leg.TerrainLockedXZ:Lerp(rawXZ, glide)
				local gHead = leg.TerrainLockedHeading:Lerp(rawHeading, glide)
				leg.TerrainLockedHeading = if gHead.Magnitude > 0.05 then gHead.Unit else rawHeading
				reanchored = true
			else
				leg.TerrainIsLocked = false
				leg.TerrainLockedPart = nil
			end
		end

		local lockTarget = if leg.TerrainIsLocked then 1.0 else 0.0
		local lockRate = if lockTarget > leg.TerrainLockAlpha then 26.0 else 16.0
		leg.TerrainLockAlpha += (lockTarget - leg.TerrainLockAlpha) * (1.0 - math.exp(-lockRate * safeDt))
		if leg.TerrainLockAlpha < 0.004 then
			leg.TerrainLockAlpha = 0.0
		elseif leg.TerrainLockAlpha > 0.996 then
			leg.TerrainLockAlpha = 1.0
		end

		local effectiveXZ = rawXZ:Lerp(leg.TerrainLockedXZ, leg.TerrainLockAlpha)
		local hitPos, hitNormal, hitOk, supportPart =
			LegSolver.sampleEnvironmentGround(self.RayParams, effectiveXZ, rootPos.Y, nominalFloorY, legScale)
		if hitOk then
			local prevY = leg.SmoothedGroundY
			if not prevY or math.abs(hitPos.Y - prevY) > GROUND_Y_JUMP_THRESHOLD then
				leg.SmoothedGroundY = hitPos.Y
			elseif math.abs(hitPos.Y - prevY) >= GROUND_Y_SNAP_THRESHOLD then
				leg.SmoothedGroundY = prevY + (hitPos.Y - prevY) * (1.0 - math.exp(-GROUND_Y_LERP_RATE * safeDt))
			end
			hitPos = Vector3.new(hitPos.X, leg.SmoothedGroundY :: number, hitPos.Z)
		else
			leg.SmoothedGroundY = nil
		end
		if leg.TerrainIsLocked and hitOk and (reanchored or leg.TerrainLockedPart ~= supportPart) then
			LegSolver.syncLockedPlatformAnchor(leg, hitPos.Y, supportPart)
		end
		local deltaY = if hitOk then (hitPos.Y - nominalFloorY) else 0.0
		local blendedHeading = rawHeading:Lerp(leg.TerrainLockedHeading, leg.TerrainLockAlpha * idleAlpha)
		local footHeading = if blendedHeading.Magnitude > 0.05 then blendedHeading.Unit else rawHeading
		local footRight = footHeading:Cross(Vector3.yAxis)
		footRight = if footRight.Magnitude > 0.05 then footRight.Unit else rightFlat

		local kneePoleWorld = (upperCF * leg.KneeAttach0.CFrame).LookVector
		local animToePitch = math.asin(math.clamp(footCF.LookVector.Y, -0.75, 0.75))
		return animLift, effectiveXZ, hitPos, hitNormal, hitOk, deltaY, footHeading, footRight, kneePoleWorld, animToePitch
	end

	local lLift, lXZ, lHitPos, lNormal, lHitOk, lDeltaY, lHeading, lRight, lPoleW, lToePitch =
		evalAnimatedFoot(self.LeftLeg, lUpperCF, lFootCF, lSole)
	local rLift, rXZ, rHitPos, rNormal, rHitOk, rDeltaY, rHeading, rRight, rPoleW, rToePitch =
		evalAnimatedFoot(self.RightLeg, rUpperCF, rFootCF, rSole)

	local footGroundSpread = if lHitOk and rHitOk then math.abs(lHitPos.Y - rHitPos.Y) else 0.0
	local minNormalY = math.min(if lHitOk then lNormal.Y else 1.0, if rHitOk then rNormal.Y else 1.0)
	local maxFloorRise = math.max(if lHitOk then lDeltaY else 0.0, if rHitOk then rDeltaY else 0.0)
	-- Hysteresis stops the terrain layer toggling every frame near the thresholds
	local keep = if self.WasUnevenTerrain then 0.65 else 1.0
	local isUnevenTerrain = footGroundSpread > (0.032 * legScale * keep)
		or minNormalY < (if self.WasUnevenTerrain then 0.995 else 0.992)
		or maxFloorRise > (0.24 * legScale * keep)
	self.WasUnevenTerrain = isUnevenTerrain

	local minDeltaY = 0.0
	if isUnevenTerrain then
		if lHitOk and rHitOk then
			minDeltaY = math.min(lDeltaY, rDeltaY, -footGroundSpread * 0.85)
		elseif lHitOk then
			minDeltaY = lDeltaY
		elseif rHitOk then
			minDeltaY = rDeltaY
		end
	end
	local terrainPelvisY = if minDeltaY < (-0.03 * legScale)
		then math.clamp(minDeltaY, -scaledMaxDrop, 0.0)
		else 0.0

	local function computeIdleLegDropNeeded(
		leg: LegChain,
		fkSole: Vector3,
		effXZ: Vector3,
		hitPos: Vector3,
		hitNormal: Vector3,
		hitOk: boolean,
		footHeading: Vector3,
		footRight: Vector3
	): number
		if not hitOk then
			return 0.0
		end
		local vertFloat = math.max(0.0, fkSole.Y - hitPos.Y)
		local hipSocketCF = baseLowerTorsoCF * leg.HipAttach0.CFrame
		local hipPos0 = hipSocketCF.Position
		local plantedRot = LegSolver.buildFootWorldRot(hitNormal, footHeading, footRight, leg.SideSign, 0.0, hipSocketCF.RightVector)
		local plantedAnkle = Vector3.new(effXZ.X, hitPos.Y, effXZ.Z) + plantedRot:VectorToWorldSpace(getSoleToAnkleLocal(leg))
		local dx = hipPos0.X - plantedAnkle.X
		local dz = hipPos0.Z - plantedAnkle.Z
		local horizSq = dx * dx + dz * dz
		local maxComfortSq = LegSolver.computeLegMaxComfortSq(leg)
		local maxVertSpan = math.sqrt(math.max(0.04, maxComfortSq - horizSq))
		local chordDrop = math.max(0.0, (hipPos0.Y - plantedAnkle.Y) - maxVertSpan)
		return math.max(vertFloat, chordDrop)
	end

	local rawIdleFloatGap = math.max(
		computeIdleLegDropNeeded(self.LeftLeg, lSole, lXZ, lHitPos, lNormal, lHitOk, lHeading, lRight),
		computeIdleLegDropNeeded(self.RightLeg, rSole, rXZ, rHitPos, rNormal, rHitOk, rHeading, rRight)
	)
	local maxIdleDrop = math.max(scaledMaxDrop, 1.45 * legScale)
	if idleAlpha > 0.01 then
		local slack = (0.022 * legScale) * math.clamp(rawIdleFloatGap / math.max(0.012 * legScale, 1e-3), 0.0, 1.0)
		local desiredGapEnv = rawIdleFloatGap + slack
		local gapDiff = desiredGapEnv - self.SmoothedIdleFloatGap
		local gapRate = if gapDiff > 0.0
			then 18.0
			elseif math.abs(gapDiff) > 0.068 * legScale then 10.0
			else 0.6
		self.SmoothedIdleFloatGap += gapDiff * (1.0 - math.exp(-gapRate * safeDt))
	else
		self.SmoothedIdleFloatGap += (0.0 - self.SmoothedIdleFloatGap) * (1.0 - math.exp(-16.0 * safeDt))
		if self.SmoothedIdleFloatGap < 0.002 then
			self.SmoothedIdleFloatGap = 0.0
		end
	end
	local idlePelvisY = -math.clamp(self.SmoothedIdleFloatGap * idleAlpha, 0.0, maxIdleDrop)
	local targetPelvisY = math.min(terrainPelvisY, idlePelvisY)

	local releaseFast = (wantIdlePlant == 0.0) and not isUnevenTerrain
	local pelvisRate = if targetPelvisY < self.SmoothedPelvisOffsetY
		then 15.0
		elseif releaseFast then 26.0
		else 11.0
	self.SmoothedPelvisOffsetY += (targetPelvisY - self.SmoothedPelvisOffsetY) * (1.0 - math.exp(-pelvisRate * safeDt))
	if math.abs(targetPelvisY) < 0.002 and math.abs(self.SmoothedPelvisOffsetY) < 0.003 then
		self.SmoothedPelvisOffsetY = 0.0
	end
	local pelvisY = self.SmoothedPelvisOffsetY
	local localPelvisDelta = baseRootWorldRot:VectorToObjectSpace(Vector3.new(0.0, pelvisY, 0.0))

	local shiftedLowerTorsoCF = rootCF
		* self.RootAttach0.CFrame
		* (baseRootTransform * CFrame.new(localPelvisDelta))
		* self.RootAttach1.CFrame:Inverse()

	local function solveTerrainLeg(
		leg: LegChain,
		hipB: CFrame,
		kneeB: CFrame,
		ankleB: CFrame,
		animSole: Vector3,
		animLift: number,
		effXZ: Vector3,
		hitPos: Vector3,
		hitNormal: Vector3,
		hitOk: boolean,
		deltaY: number,
		footHeading: Vector3,
		footRight: Vector3,
		poleWorld: Vector3,
		animToePitch: number
	): (CFrame, CFrame, CFrame, number)
		local effLift = animLift * (1.0 - idleAlpha)
		local targetAlpha = 0.0
		if hitOk then
			local terrainTarget = 0.0
			if isUnevenTerrain or math.abs(terrainPelvisY) > 0.004 then
				local spreadDemand = math.clamp((footGroundSpread - 0.028 * legScale) / (0.10 * legScale), 0.0, 1.0)
				local deltaDemand = math.clamp((math.abs(deltaY) - 0.04 * legScale) / (0.14 * legScale), 0.0, 1.0)
				local slopeDemand = math.clamp((0.994 - hitNormal.Y) / 0.035, 0.0, 1.0)
				local pelvisDemand = math.clamp(math.abs(terrainPelvisY) / (0.07 * legScale), 0.0, 1.0)
				local terrainDemand = math.max(spreadDemand, deltaDemand, slopeDemand, pelvisDemand)
				local stanceContact = 1.0 - math.clamp((effLift - 0.08 * legScale) / (0.42 * legScale), 0.0, 1.0)
				local clipPenetration = (hitPos.Y + effLift) - (animSole.Y + pelvisY + 0.035 * legScale)
				local uphillClipDemand = math.clamp(clipPenetration / (0.11 * legScale), 0.0, 1.0)
				terrainTarget = math.clamp(math.max(terrainDemand * (0.35 + 0.65 * stanceContact), uphillClipDemand), 0.0, 1.0)
			end
			targetAlpha = math.max(terrainTarget, idleAlpha)
		end

		local alphaRate = if targetAlpha > leg.TerrainIkAlpha
			then 18.0
			elseif releaseFast then 28.0
			else 14.0
		leg.TerrainIkAlpha += (targetAlpha - leg.TerrainIkAlpha) * (1.0 - math.exp(-alphaRate * safeDt))
		if leg.TerrainIkAlpha < 0.004 then
			leg.TerrainIkAlpha = 0.0
			return hipB, kneeB, ankleB, 0.0
		end

		local stanceContact = math.max(idleAlpha, 1.0 - math.clamp((effLift - 0.08 * legScale) / (0.42 * legScale), 0.0, 1.0))
		local hipWorldCF = shiftedLowerTorsoCF * leg.HipAttach0.CFrame
		local safeNormal = if hitNormal.Magnitude > 0.01 then hitNormal.Unit else Vector3.yAxis
		local plantedSoleY = hitPos.Y + effLift
		local freeSwingSoleY = math.max(animSole.Y + pelvisY, plantedSoleY)
		local desiredSoleY = freeSwingSoleY + (plantedSoleY - freeSwingSoleY) * stanceContact
		local footGroundPos = Vector3.new(effXZ.X, desiredSoleY, effXZ.Z)
		local blendedNormal = Vector3.yAxis:Lerp(safeNormal, stanceContact)
		blendedNormal = if blendedNormal.Magnitude > 0.01 then blendedNormal.Unit else Vector3.yAxis
		local swingToePitch = animToePitch * (1.0 - stanceContact)

		local desiredFootWorldRot = LegSolver.buildFootWorldRot(
			blendedNormal,
			footHeading,
			footRight,
			leg.SideSign,
			0.0,
			hipWorldCF.RightVector
		)
		local pitchedFootRot = desiredFootWorldRot * CFrame.Angles(swingToePitch, 0.0, 0.0)
		local targetAnklePos = footGroundPos + pitchedFootRot:VectorToWorldSpace(getSoleToAnkleLocal(leg))
		local poleLocal = hipWorldCF:VectorToObjectSpace(poleWorld)

		local ikHip, ikKnee, ikAnkle = LegSolver.solveTwoBoneLegExact(
			leg,
			hipWorldCF,
			targetAnklePos,
			blendedNormal,
			footHeading,
			footRight,
			swingToePitch,
			poleLocal,
			nil,
			0.0
		)
		return ikHip, ikKnee, ikAnkle, math.clamp(leg.TerrainIkAlpha, 0.0, 1.0)
	end

	local lHip, lKnee, lAnkle, lBlend = solveTerrainLeg(
		self.LeftLeg,
		leftHipBase,
		leftKneeBase,
		leftAnkleBase,
		lSole,
		lLift,
		lXZ,
		lHitPos,
		lNormal,
		lHitOk,
		lDeltaY,
		lHeading,
		lRight,
		lPoleW,
		lToePitch
	)
	local rHip, rKnee, rAnkle, rBlend = solveTerrainLeg(
		self.RightLeg,
		rightHipBase,
		rightKneeBase,
		rightAnkleBase,
		rSole,
		rLift,
		rXZ,
		rHitPos,
		rNormal,
		rHitOk,
		rDeltaY,
		rHeading,
		rRight,
		rPoleW,
		rToePitch
	)

	local anyApplied = math.abs(pelvisY) > 0.003 or lBlend > 0.004 or rBlend > 0.004
	return {
		Applied = anyApplied,
		PelvisOffsetY = pelvisY,
		LocalPelvisDelta = localPelvisDelta,
		LeftBlend = lBlend,
		RightBlend = rBlend,
		LeftHip = lHip,
		LeftKnee = lKnee,
		LeftAnkle = lAnkle,
		RightHip = rHip,
		RightKnee = rKnee,
		RightAnkle = rAnkle,
	}
end

return TerrainFootIK
