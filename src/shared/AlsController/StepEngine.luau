--!strict
-- Mode 1 procedural alternating bipedal foot-stepping gait engine.
local GaitMath = require(script.Parent:WaitForChild('GaitMath'))
local GaitCalibrator = require(script.Parent:WaitForChild('GaitCalibrator'))
local wrapRad = GaitMath.wrapRad
local lerp = GaitMath.lerp
local lerpAngle = GaitMath.lerpAngle
local smoothstep = GaitMath.smoothstep

local StepEngine = {}

function StepEngine.step(self, dt, state)
	if self.destroyed or not self.ready then
		if not self.ready and not self.destroyed then
			GaitCalibrator.calibrate(self)
		end
		return
	end

	local gc = self.cfg
	local airborne = state.airborne
	local crouching = state.crouching
	local prone = state.prone == true
	local sprinting = state.sprinting
	local flatVel = state.flatVel
	local speed = flatVel.Magnitude
	local moveDir = state.moveDir
	local slopeGrade = state.slopeGrade or 0
	local leanPitch = state.leanPitch or 0
	local bankRoll = state.bankRoll or 0
	local warpYaw = state.warpYaw or 0
	local steering = moveDir.Magnitude > 0.1

	local rootCF = self.hrp.CFrame
	local rootRight = rootCF.RightVector
	local rootYaw = GaitCalibrator.getRootYaw(self)
	local baseFloorY = GaitCalibrator.getBaseFloorY(self)

	-- Smoothly release leg IKControl while airborne or prone so stance clips own poses cleanly.
	local targetIKWeight = if airborne or prone then 0 else 1
	local ikRate = if airborne or prone then 28.0 else 16.0
	self.ikWeight = lerp(self.ikWeight, targetIKWeight, 1 - math.exp(-ikRate * dt))

	if (airborne or prone) and self.ikWeight < 0.04 then
		for _, leg in self.legs do
			leg.stepping = false
			leg.initialized = false
			if leg.ik then
				leg.ik.Weight = 0
				leg.ik.Enabled = false
			end
		end
		GaitCalibrator.setLegLimitsRelaxed(self, false)
		self.pelvisDropY = lerp(self.pelvisDropY, 0, 1 - math.exp(-10 * dt))
		self.pelvisShiftX = lerp(self.pelvisShiftX, 0, 1 - math.exp(-10 * dt))
		self.pelvisBobY = lerp(self.pelvisBobY, 0, 1 - math.exp(-10 * dt))
		self.pelvisRoll = lerp(self.pelvisRoll, 0, 1 - math.exp(-10 * dt))
		self.rootAtt.CFrame = self.origRootAttCF * CFrame.new(0, self.pelvisDropY, 0)
		return
	end

	-- Snap feet cleanly on activation, landing, or genuine teleport.
	local leftLeg = self.legs.Left
	local rightLeg = self.legs.Right
	local needSnap = (not leftLeg.initialized) or (not rightLeg.initialized)
	if not needSnap then
		local lDist = (leftLeg.currentPos - rootCF.Position).Magnitude
		local rDist = (rightLeg.currentPos - rootCF.Position).Magnitude
		if lDist > self.avgLegLen * 2.6 or rDist > self.avgLegLen * 2.6 then
			needSnap = true
		end
	end
	if needSnap then
		GaitCalibrator.snapFeetToGround(self, rootCF, rootRight, rootYaw, baseFloorY)
	end

	-- Relax leg BallSocket limits only while actively driving IKControl (prevents clamping on steep steps).
	GaitCalibrator.setLegLimitsRelaxed(self, self.ikWeight > 0.05)

	-- Advance alternating bipedal gait cycle (0..1: Left swings 0..0.48, Right swings 0.50..0.98).
	local ordered = { leftLeg, rightLeg }
	local estDur = GaitCalibrator.estimateStepDuration(self, speed, slopeGrade, crouching)
	local isLocomoting = steering or speed > 1.2

	if isLocomoting then
		-- Keep cycle strictly alternating so Left and Right can never bunny-hop together at any FPS.
		local prevCycle = self.gaitPhase
		local cycleRate = 1.0 / (estDur * 2.15)
		local newCycle = (prevCycle + dt * cycleRate) % 1.0
		self.gaitPhase = newCycle

		local swingSpan = if sprinting and speed > 17.5 then 0.56 else 0.46
		local phases = {
			{ leg = leftLeg,  startC = 0.0 },
			{ leg = rightLeg, startC = 0.5 },
		}
		for _, p in phases do
			local leg = p.leg
			local rel = (newCycle - p.startC) % 1.0
			local inSwing = rel < swingSpan
			if inSwing then
				local targetT = math.clamp(rel / swingSpan, 0, 1)
				if not leg.stepping then
					local idealPos, idealNormal, idealYaw = GaitCalibrator.computeIdealStepTarget(self, 
						leg, rootCF, rootRight, rootYaw, flatVel, moveDir, baseFloorY, slopeGrade, crouching, estDur * (1 - targetT)
					)
					GaitCalibrator.startStep(self, leg, idealPos, idealNormal, idealYaw, speed, slopeGrade, crouching, baseFloorY)
				end
				leg.stepT = targetT
				local remTime = estDur * (1 - leg.stepT)
				if leg.stepT < 0.65 then
					local idealPos, idealNormal, idealYaw = GaitCalibrator.computeIdealStepTarget(self, 
						leg, rootCF, rootRight, rootYaw, flatVel, moveDir, baseFloorY, slopeGrade, crouching, remTime
					)
					local redirA = 1 - math.exp(-16 * dt)
					leg.targetPos = leg.targetPos:Lerp(idealPos, redirA)
					leg.targetNormal = leg.targetNormal:Lerp(idealNormal, redirA).Unit
					leg.targetYaw = lerpAngle(leg.targetYaw, idealYaw, redirA)
					if leg.stepT < 0.35 then
						leg.midObstY = math.max(leg.midObstY, GaitCalibrator.probeObstaclePeak(self, leg.startPos, leg.targetPos, baseFloorY))
					end
				end

				local t = leg.stepT
				local h = smoothstep(t)
				local xz = leg.startPos:Lerp(leg.targetPos, h)
				local baseY = lerp(leg.startPos.Y, leg.targetPos.Y, h)
				-- Peak slightly early (t^0.82) so toe climbs straight past stair risers before sweeping forward.
				local arcT = math.pow(t, 0.82)
				local arcBump = math.sin(math.pi * arcT)
				local obstClear = math.max(0, leg.midObstY - baseY)
				local curY = baseY + (obstClear * 0.9 + leg.liftHeight) * arcBump

				leg.currentPos = Vector3.new(xz.X, curY, xz.Z)
				leg.currentNormal = leg.startNormal:Lerp(leg.targetNormal, h).Unit
				leg.currentYaw = lerpAngle(leg.startYaw, leg.targetYaw, h)

				local heelScale = if leg.stepGrade > 0.2 then 0.35 else 1.0
				local pitchFactor = -math.sin(math.pi * 2 * t)
				leg.currentPitch = math.rad(13 * math.clamp(speed / 12, 0.25, 1.0)) * pitchFactor * (if pitchFactor > 0 then heelScale else 1.0)
			else
				if leg.stepping then
					-- Touch down cleanly right at the end of swing window.
					leg.stepping = false
					leg.stepT = 0
					leg.plantedPos = leg.targetPos
					leg.plantedNormal = leg.targetNormal
					leg.plantedYaw = leg.targetYaw
				end
				-- Keep planted foot locked in world space (zero sliding during stance).
				leg.currentPos = leg.plantedPos
				leg.currentNormal = leg.plantedNormal
				leg.currentYaw = leg.plantedYaw
				leg.currentPitch = 0
			end
		end
	else
		-- Idle: finish any in-progress step, then take one clean settling step per foot if offset/rotated.
		local triggerDist = gc.idleStepDist or 0.32
		for _, leg in ordered do
			local other = if leg.side == 'Left' then rightLeg else leftLeg
			if leg.stepping then
				leg.stepT = math.min(1, leg.stepT + dt / math.max(leg.stepDur, 0.14))
				local t = leg.stepT
				local h = smoothstep(t)
				local xz = leg.startPos:Lerp(leg.targetPos, h)
				local baseY = lerp(leg.startPos.Y, leg.targetPos.Y, h)
				local curY = baseY + leg.liftHeight * math.sin(math.pi * t)
				leg.currentPos = Vector3.new(xz.X, curY, xz.Z)
				leg.currentNormal = leg.startNormal:Lerp(leg.targetNormal, h).Unit
				leg.currentYaw = lerpAngle(leg.startYaw, leg.targetYaw, h)
				leg.currentPitch = 0
				if leg.stepT >= 1 then
					leg.stepping = false
					leg.stepT = 0
					leg.plantedPos = leg.targetPos
					leg.plantedNormal = leg.targetNormal
					leg.plantedYaw = leg.targetYaw
					leg.currentPos = leg.plantedPos
					leg.currentNormal = leg.plantedNormal
					leg.currentYaw = leg.plantedYaw
				end
			else
				leg.currentPos = leg.plantedPos
				leg.currentNormal = leg.plantedNormal
				leg.currentYaw = leg.plantedYaw
				leg.currentPitch = 0
				if not other.stepping then
					local restPos = GaitCalibrator.computeRestWorldPos(self, leg, rootCF, rootRight)
					local flatDist = Vector3.new(leg.plantedPos.X - restPos.X, 0, leg.plantedPos.Z - restPos.Z).Magnitude
					local yawDiff = math.abs(wrapRad(rootYaw - leg.plantedYaw))
					local preferThisFoot = (self.lastStepSide ~= leg.side) or (flatDist > triggerDist * 1.6)
					if (flatDist > triggerDist and preferThisFoot) or yawDiff > math.rad(32) then
						local idealPos, idealNormal, idealYaw = GaitCalibrator.computeIdealStepTarget(self, 
							leg, rootCF, rootRight, rootYaw, Vector3.zero, Vector3.zero, baseFloorY, slopeGrade, crouching, 0.2
						)
						GaitCalibrator.startStep(self, leg, idealPos, idealNormal, idealYaw, 0, slopeGrade, crouching, baseFloorY)
					end
				end
			end
		end
	end

	-- Compute dynamic crouch amount and overdamped landing compression spring.
	local targetCrouch = if crouching then 1 else 0
	self.crouchAmt = lerp(self.crouchAmt, targetCrouch, 1 - math.exp(-10 * dt))
	local springK = 140
	local springD = 18
	self.springVelY += (-springK * self.springY - springD * self.springVelY) * dt
	self.springY = math.clamp(self.springY + self.springVelY * dt, -0.85, 0.35)

	-- Dynamic pelvis height: zero ducking on flat ground! Drop only for genuinely planted feet needing extra reach.
	local reqDrop = 0
	local avgGroundNormal = Vector3.zero
	for _, leg in ordered do
		if not leg.stepping then
			local undroppedHip = (rootCF * self.origRootAttCF * leg.hipAtt.CFrame).Position
			local dx = leg.currentPos.X - undroppedHip.X
			local dz = leg.currentPos.Z - undroppedHip.Z
			-- Cap horizontal term so a momentarily trailing foot never forces a deep squat on flat ground.
			local horiz = math.min(dx * dx + dz * dz, (self.avgLegLen * 0.44) ^ 2)
			local safeReach = self.maxLegReach * 0.985
			local targetReachY = math.sqrt(math.max(0.05, safeReach * safeReach - horiz))
			local verticalDist = undroppedHip.Y - leg.currentPos.Y
			if verticalDist > targetReachY then
				local needed = verticalDist - targetReachY
				if needed > reqDrop then
					reqDrop = needed
				end
			end
		end
		avgGroundNormal += leg.currentNormal
	end

	local maxSlopeDrop = math.min(self.avgLegLen * 0.28, 0.78)
	reqDrop = math.clamp(reqDrop, 0, maxSlopeDrop)
	local crouchDrop = self.crouchDropMax * self.crouchAmt

	-- Subtle hip twist + bob driven continuously from gaitPhase (0.00 when idle!).
	local swingBob = 0
	local lateralShift = 0
	local gaitRoll = 0
	local gaitYaw = 0
	local speedNorm = math.clamp(speed / 15.5, 0, 1.4)
	if isLocomoting then
		local ph = 2 * math.pi * self.gaitPhase
		swingBob = -math.abs(math.sin(ph)) * 0.09 * math.clamp(speedNorm, 0.25, 1.35)
		lateralShift = math.sin(ph) * 0.095 * math.clamp(speedNorm, 0.3, 1.0)
		gaitRoll = math.rad(-3.0) * math.sin(ph) * speedNorm
		gaitYaw = math.rad(-5.0) * math.cos(ph) * speedNorm
	end

	if avgGroundNormal.Magnitude > 1e-3 then
		self.smoothedGroundNormal = self.smoothedGroundNormal:Lerp(avgGroundNormal.Unit, 1 - math.exp(-9 * dt))
	end
	local localGroundN = rootCF:VectorToObjectSpace(self.smoothedGroundNormal)
	local terrainRoll = math.clamp(-localGroundN.X * math.rad(10), -math.rad(10), math.rad(10))

	local targetDropY = -(reqDrop + crouchDrop) + self.springY
	local pelvisA = 1 - math.exp(-15 * dt)
	self.pelvisDropY = lerp(self.pelvisDropY, targetDropY, pelvisA)
	self.pelvisShiftX = lerp(self.pelvisShiftX, lateralShift, 1 - math.exp(-11 * dt))
	self.pelvisBobY = lerp(self.pelvisBobY, swingBob, 1 - math.exp(-16 * dt))
	self.pelvisRoll = lerp(self.pelvisRoll, gaitRoll + terrainRoll * 0.55, 1 - math.exp(-11 * dt))
	self.pelvisYawTwist = lerp(self.pelvisYawTwist, gaitYaw, 1 - math.exp(-12 * dt))

	self.rootAtt.CFrame = self.origRootAttCF * CFrame.new(self.pelvisShiftX, self.pelvisDropY + self.pelvisBobY, 0)

	-- Write world-space foot targets with orthonormal surface alignment + subtle natural toe-out.
	for _, leg in ordered do
		if leg.ik and leg.targetAtt then
			local yawCF = CFrame.Angles(0, leg.currentYaw, 0)
			local footRightRef = yawCF.RightVector
			local footFwdRef = yawCF.LookVector
			local n = leg.currentNormal
			local footFwd = n:Cross(footRightRef)
			if footFwd.Magnitude < 1e-3 then
				footFwd = footFwdRef
			else
				footFwd = footFwd.Unit
			end
			local alignedRight = footFwd:Cross(n).Unit
			local toeOut = math.rad(leg.side == 'Left' and 5 or -5)
			local targetCF = CFrame.fromMatrix(leg.currentPos, alignedRight, n, -footFwd)
				* CFrame.Angles(leg.currentPitch, toeOut, 0)

			leg.targetAtt.WorldCFrame = targetCF
			leg.ik.Weight = self.ikWeight
			leg.ik.Enabled = (self.ikWeight > 0.01)
		end
	end

	-- Apply unified upper-body counter-twist, lean, crouch lean, bank, and gaze stabilization.
	local totalPitch = leanPitch + (-0.14 * self.crouchAmt)
	GaitMath.applyJointDelta(self, 'Root', self.joints.Root, CFrame.Angles(totalPitch * 0.28, warpYaw + self.pelvisYawTwist, bankRoll * 0.45 + self.pelvisRoll))
	GaitMath.applyJointDelta(self, 'Waist', self.joints.Waist, CFrame.Angles(totalPitch * 0.72, -warpYaw * 0.75 - self.pelvisYawTwist * 1.4, bankRoll * 0.55 - self.pelvisRoll * 0.7))
	GaitMath.applyJointDelta(self, 'Neck', self.joints.Neck, CFrame.Angles(-totalPitch * 0.48, -warpYaw * 0.22 + self.pelvisYawTwist * 0.55, -bankRoll * 0.55 - self.pelvisRoll * 0.25))

	-- Smooth continuous sinusoidal arm swing, pelvis yaw twist, and bob locked directly to gaitPhase.
	local targetSwing = 0
	if isLocomoting then
		-- Cycle 0.0 -> 0.5 swings Left leg forward => Left arm goes +1 -> -1, Right arm -1 -> +1.
		targetSwing = math.cos(2 * math.pi * self.gaitPhase)
	end
	local movingRatio = if steering or speed > 0.8 then math.clamp(speed / 15.5, 0.25, 1.45) else 0
	local targetAmp = if crouching
		then math.rad(14) * movingRatio
		elseif sprinting
			then math.rad(48) * math.clamp(speed / 20.0, 0.6, 1.15)
			else math.rad(30) * movingRatio
	if slopeGrade > 0.12 then
		targetAmp *= lerp(1.0, 1.24, math.clamp(slopeGrade / 0.62, 0, 1))
	end
	local targetFlare = math.rad(4)
	if math.abs(slopeGrade) > 0.12 then
		local slopeT = math.clamp(math.abs(slopeGrade) / 0.62, 0, 1)
		targetFlare += math.rad(if slopeGrade > 0 then 11 * slopeT else 15 * slopeT)
	end
	if crouching then
		targetFlare *= 0.6
	end

	self.armSwingPhase = lerp(self.armSwingPhase, targetSwing, 1 - math.exp(-15 * dt))
	self.armAmp = lerp(self.armAmp, targetAmp, 1 - math.exp(-9 * dt))
	self.armFlare = lerp(self.armFlare, targetFlare, 1 - math.exp(-8 * dt))

	-- Positive +X rotation swings hanging -Y arm toward -Z forward.
	local lShoulderX = self.armSwingPhase * self.armAmp + math.max(0, slopeGrade) * math.rad(12) * (if movingRatio > 0.1 then 1 else 0)
	local rShoulderX = -self.armSwingPhase * self.armAmp + math.max(0, slopeGrade) * math.rad(12) * (if movingRatio > 0.1 then 1 else 0)
	local elbowBase = math.rad(if crouching then 34 elseif sprinting then 72 else 30) * math.clamp(movingRatio, 0.18, 1.0)
	local lElbowX = elbowBase + math.max(0, lShoulderX) * 0.45
	local rElbowX = elbowBase + math.max(0, rShoulderX) * 0.45

	GaitMath.applyJointDelta(self, 'LeftShoulder', self.joints.LeftShoulder, CFrame.Angles(lShoulderX, 0, -self.armFlare))
	GaitMath.applyJointDelta(self, 'RightShoulder', self.joints.RightShoulder, CFrame.Angles(rShoulderX, 0, self.armFlare))
	GaitMath.applyJointDelta(self, 'LeftElbow', self.joints.LeftElbow, CFrame.Angles(lElbowX, 0, 0))
	GaitMath.applyJointDelta(self, 'RightElbow', self.joints.RightElbow, CFrame.Angles(rElbowX, 0, 0))
end

return StepEngine
