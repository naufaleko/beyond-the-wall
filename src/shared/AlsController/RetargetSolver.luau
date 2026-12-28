--!strict
-- Mode 2 FK terrain retarget solver (reads raw Animator pose and aligns feet to slope/stairs).
local GaitMath = require(script.Parent:WaitForChild('GaitMath'))
local GaitCalibrator = require(script.Parent:WaitForChild('GaitCalibrator'))
local UP = GaitMath.UP
local wrapRad = GaitMath.wrapRad
local lerp = GaitMath.lerp

local RetargetSolver = {}

-- Mode 2: read raw un-IK'd Animator pose via Forward Kinematics on PreSimulation,
-- then retarget each animated foot onto real terrain height and slope normal (zero feedback loop).
function RetargetSolver.stepRetarget(self, dt, state)
	if self.destroyed or not self.ready then
		if not self.ready and not self.destroyed then
			GaitCalibrator.calibrate(self)
		end
		return
	end

	local airborne = state.airborne
	local crouching = state.crouching
	local prone = state.prone == true
	local moveDir = state.moveDir
	local flatVel = state.flatVel
	local speed = flatVel.Magnitude
	local leanPitch = state.leanPitch or 0
	local bankRoll = state.bankRoll or 0
	local warpYaw = state.warpYaw or 0
	local rootCF = self.hrp.CFrame
	local baseFloorY = GaitCalibrator.getBaseFloorY(self)

	-- Release IK smoothly while airborne, prone, or during committed weapon animations.
	local wepW = math.clamp(state.weaponOverride or 0, 0, 1)
	local targetIKWeight = if airborne or prone then 0 else math.clamp(1 - wepW, 0, 1)
	local ikRate = if airborne or prone or wepW > 0.1 then 26.0 else 14.0
	self.ikWeight = lerp(self.ikWeight, targetIKWeight, 1 - math.exp(-ikRate * dt))

	if (airborne or prone) and self.ikWeight < 0.04 then
		for _, leg in self.legs do
			leg.retargetGroundY = nil
			leg.retargetNormal = UP
			leg.stanceLocked = false
			leg.idleLocked = false
			leg.idleFootFwd = nil
			leg.idlePlantAlpha = 0
			if leg.ik then
				leg.ik.Weight = 0
				leg.ik.Enabled = false
			end
		end
		GaitCalibrator.setLegLimitsRelaxed(self, false)
		self.pelvisDropY = lerp(self.pelvisDropY, 0, 1 - math.exp(-10 * dt))
		self.pelvisRoll = lerp(self.pelvisRoll, 0, 1 - math.exp(-10 * dt))
		self.rootAtt.CFrame = self.origRootAttCF * CFrame.new(0, self.pelvisDropY, 0)
		return
	end

	GaitCalibrator.setLegLimitsRelaxed(self, self.ikWeight > 0.05)

	local rootAC = self.rootAC
	if not (rootAC and rootAC.IsKinematic and rootAC.Attachment1) then
		return
	end

	-- Compute raw animated LowerTorso transform (undropped) so pelvis drop never corrupts FK probing.
	local rawRootT = rootAC.Transform
	-- During Idle plant, stabilize LowerTorso pelvis sway so IK-locked feet never cause knees to swing left-right,
	-- while keeping upper-body Idle breathing intact via Waist.
	local idlePelvisBlend = if (not airborne and not crouching and not prone and wepW < 0.08
		and (state.idle == true or (speed < 0.35 and not state.turning and state.activeClip ~= 'Turn_L90' and state.activeClip ~= 'Turn_R90' and state.activeClip ~= 'StopPlant')))
		then 1.0
		else 0.0
	self.idlePelvisStab = lerp(self.idlePelvisStab or 0, idlePelvisBlend, 1 - math.exp(-10 * dt))
	if self.idlePelvisStab > 0.01 then
		local st = self.idlePelvisStab
		-- Keep LowerTorso rock-steady over IK-planted feet while Waist/UpperTorso/Arms keep full Idle breathing
		local stabRootT = rawRootT:Lerp(CFrame.identity, st)
		rootAC.Transform = stabRootT
		rawRootT = stabRootT
	end
	local ltAnimCF = rootCF * self.origRootAttCF * rawRootT * rootAC.Attachment1.CFrame:Inverse()
	local travelDir = if speed > 0.6 then flatVel.Unit else (if moveDir.Magnitude > 0.1 then moveDir.Unit else rootCF.LookVector)
	travelDir = Vector3.new(travelDir.X, 0, travelDir.Z)
	travelDir = if travelDir.Magnitude > 1e-3 then travelDir.Unit else Vector3.new(0, 0, -1)

	local ordered = { self.legs.Left, self.legs.Right }
	local solved = {}
	local reqDrop = 0
	local avgNormal = Vector3.zero
	local allIdlePlant = true
	local minGroundY = math.huge
	local maxGroundY = -math.huge

	-- Pre-compute animated foot FK transforms so crouching can remove any shared floating lift across both legs.
	local fkByLeg: { [any]: { animFootCF: CFrame, animLift: number } } = {}
	local minCrouchLift = math.huge
	for _, leg in ordered do
		local hAC, kAC, aAC = leg.hipAC, leg.kneeAC, leg.ankleAC
		if not (hAC and kAC and aAC and hAC.Attachment0 and hAC.Attachment1 and kAC.Attachment0 and kAC.Attachment1 and aAC.Attachment0 and aAC.Attachment1) then
			continue
		end
		local ulCF = ltAnimCF * hAC.Attachment0.CFrame * hAC.Transform * hAC.Attachment1.CFrame:Inverse()
		local llCF = ulCF * kAC.Attachment0.CFrame * kAC.Transform * kAC.Attachment1.CFrame:Inverse()
		local animFootCF = llCF * aAC.Attachment0.CFrame * aAC.Transform * aAC.Attachment1.CFrame:Inverse()
		local animSoleY = animFootCF.Position.Y - leg.footHalfY
		local animLift = math.max(0, animSoleY - baseFloorY)
		fkByLeg[leg] = { animFootCF = animFootCF, animLift = animLift }
		if crouching and animLift < minCrouchLift then
			minCrouchLift = animLift
		end
	end
	local crouchLiftOffset = if crouching and minCrouchLift < math.huge and minCrouchLift > 0.02
		then math.min(minCrouchLift, self.crouchDropMax)
		else 0
	if crouchLiftOffset > reqDrop then
		reqDrop = crouchLiftOffset
	end

	for _, leg in ordered do
		local fk = fkByLeg[leg]
		if not fk then
			continue
		end
		local animFootCF = fk.animFootCF
		local animLift = math.max(0, fk.animLift - crouchLiftOffset)

		local hitPos, hitNormal, hitMaterial = GaitCalibrator.probeGround(self, animFootCF.Position, baseFloorY, travelDir)
		-- Trigger custom material footstep SFX/dust on touchdown crossing or local valley with alternating leg pacing.
		if not airborne and wepW < 0.40 and speed >= 1.5 and state.onStep then
			local prevLift = leg.prevAnimLift or 0
			local falling = animLift < (prevLift - 0.01)
			local crossedDown = prevLift > 0.19 and animLift <= 0.13
			local hitValley = leg.liftDescending and animLift > prevLift and prevLift <= 0.30
			local minLegGap = if state.sprinting then 0.24 else 0.32
			local minGlobalGap = if state.sprinting then 0.16 else 0.24
			local now = os.clock()
			if (crossedDown or hitValley)
				and (now - (leg.lastStepFX or -10)) >= minLegGap
				and (now - (self.lastGlobalStepFX or -10)) >= minGlobalGap
			then
				leg.lastStepFX = now
				self.lastGlobalStepFX = now
				local intensity = if crouching then 0.40 elseif state.sprinting then 1.22 else math.clamp(speed / 11.5, 0.52, 0.92)
				state.onStep(hitPos, hitNormal, hitMaterial, intensity, leg.side)
			end
			leg.liftDescending = falling
		end
		leg.prevAnimLift = animLift
		-- Climb up onto higher stair risers fast so toes clear edges; ease gently when stepping down.
		if leg.retargetGroundY == nil or math.abs(hitPos.Y - leg.retargetGroundY) > 2.2 then
			leg.retargetGroundY = hitPos.Y
		else
			local yRate = if hitPos.Y > leg.retargetGroundY then 28.0 else 16.0
			leg.retargetGroundY = lerp(leg.retargetGroundY, hitPos.Y, 1 - math.exp(-yRate * dt))
		end
		leg.retargetNormal = leg.retargetNormal:Lerp(hitNormal, 1 - math.exp(-16 * dt)).Unit

		local gN = leg.retargetNormal
		local lockX, lockZ = hitPos.X, hitPos.Z
		local isIdlePlant = (not airborne)
			and wepW < 0.08
			and (state.idle == true or (speed < 0.35 and not state.turning and state.activeClip ~= 'Turn_L90' and state.activeClip ~= 'Turn_R90' and state.activeClip ~= 'StopPlant'))
		if not isIdlePlant then
			allIdlePlant = false
		end
		local rootYawNow = GaitCalibrator.getRootYaw(self)

		if isIdlePlant then
			leg.stanceLocked = false
			local undropHip = (ltAnimCF * leg.hipAtt.CFrame).Position
			if leg.idleLocked then
				local dxH = leg.idleLockXZ.X - undropHip.X
				local dzH = leg.idleLockXZ.Z - undropHip.Z
				local yawDrift = math.abs(wrapRad(rootYawNow - leg.idleLockYaw))
				if (dxH * dxH + dzH * dzH) > (0.65 * 0.65) or yawDrift > math.rad(16) then
					leg.idleLocked = false
				end
			end
			if not leg.idleLocked then
				leg.idleLocked = true
				leg.idleLockXZ = Vector3.new(hitPos.X, 0, hitPos.Z)
				leg.idleLockYaw = rootYawNow
				local fwdFlat = Vector3.new(animFootCF.LookVector.X, 0, animFootCF.LookVector.Z)
				leg.idleFootFwd = if fwdFlat.Magnitude > 1e-3 then fwdFlat.Unit else Vector3.new(rootCF.LookVector.X, 0, rootCF.LookVector.Z).Unit
			end
			lockX = leg.idleLockXZ.X
			lockZ = leg.idleLockXZ.Z
			-- Re-probe surface Y at the locked XZ so standing on moving/updating floors never floats.
			local lockedHit, lockedN = GaitCalibrator.probeGround(self, Vector3.new(lockX, animFootCF.Position.Y, lockZ), baseFloorY, travelDir)
			leg.retargetGroundY = lockedHit.Y
			gN = gN:Lerp(lockedN, 1 - math.exp(-20 * dt)).Unit
			leg.retargetNormal = gN
			leg.idlePlantAlpha = lerp(leg.idlePlantAlpha, 1, 1 - math.exp(-14 * dt))
		else
			leg.idleLocked = false
			leg.idleFootFwd = nil
			leg.idlePlantAlpha = lerp(leg.idlePlantAlpha, 0, 1 - math.exp(-22 * dt))
			local isStopBrake = (state.activeClip == 'StopPlant') or (state.braking == true and speed > 1.2)
			-- Never glue feet behind the pelvis during sprint-stop braking (avoids Michael Jackson forward-lean drag)
			local useStanceLock = (not airborne)
				and (not isStopBrake)
				and (state.activeClip == 'Strafe_L' or state.activeClip == 'Strafe_R' or state.activeClip == 'Walk_Bwd')
			if isStopBrake then
				leg.stanceLocked = false
				-- Bias the lead braking foot slightly ahead of the torso along travelDir so it plants in front to absorb momentum
				local toFoot = Vector3.new(hitPos.X - ltAnimCF.Position.X, 0, hitPos.Z - ltAnimCF.Position.Z)
				if toFoot:Dot(travelDir) >= -0.05 then
					local braceFwd = math.clamp(speed * 0.035, 0, 0.55)
					lockX = hitPos.X + travelDir.X * braceFwd
					lockZ = hitPos.Z + travelDir.Z * braceFwd
				end
			elseif useStanceLock then
				local lockLift = 0.09
				local unlockLift = 0.11
				local maxDrift = 1.35
				if animLift <= lockLift then
					if not leg.stanceLocked then
						leg.stanceLocked = true
						leg.stanceLockXZ = Vector3.new(hitPos.X, 0, hitPos.Z)
					end
					local undropHip = (ltAnimCF * leg.hipAtt.CFrame).Position
					local driftSq = (leg.stanceLockXZ.X - undropHip.X)^2 + (leg.stanceLockXZ.Z - undropHip.Z)^2
					if driftSq > maxDrift * maxDrift then
						leg.stanceLocked = false
					else
						lockX = leg.stanceLockXZ.X
						lockZ = leg.stanceLockXZ.Z
					end
				elseif animLift > unlockLift then
					leg.stanceLocked = false
				end
			else
				leg.stanceLocked = false
			end
		end

		local pa = leg.idlePlantAlpha
		local effLift = animLift * (1 - pa)
		local solePad = 0.015 * (1 - pa)
		local targetPos = Vector3.new(lockX, leg.retargetGroundY + effLift, lockZ) + gN * (leg.footHalfY + solePad)

		-- Preserve the animator's exact foot pitch/yaw while moving; seat sole flush on gN when idle-planted.
		local tiltAxis = UP:Cross(gN)
		local slopeRot = CFrame.identity
		if tiltAxis.Magnitude > 1e-3 then
			local tiltAngle = math.acos(math.clamp(UP:Dot(gN), -1, 1))
			local alignBlend = math.clamp(1 - effLift / 0.85, 0.35, 1.0)
			slopeRot = CFrame.fromAxisAngle(tiltAxis.Unit, tiltAngle * alignBlend)
		end
		local animRot = slopeRot * animFootCF.Rotation
		local footRot = animRot
		if pa > 0.01 and leg.idleFootFwd then
			local refFwd = leg.idleFootFwd
			local flatRight = refFwd:Cross(gN)
			if flatRight.Magnitude > 1e-3 then
				flatRight = flatRight.Unit
				local alignedFwd = gN:Cross(flatRight).Unit
				local flatCF = CFrame.fromMatrix(Vector3.zero, flatRight, gN, -alignedFwd)
				footRot = animRot:Lerp(flatCF, pa)
			end
		end
		local targetCF = CFrame.new(targetPos) * footRot

		local ankleLocal = leg.ankleAC.Attachment1.CFrame.Position

		-- Drop pelvis only when a near-planted foot must reach lower ground (zero ducking on flat ground).
		if animLift < 0.45 then
			local undroppedHip = (ltAnimCF * leg.hipAtt.CFrame).Position
			-- Leg reach ends at the ankle, not at the foot center
			local anklePos = targetCF:PointToWorldSpace(ankleLocal)
			local dx = anklePos.X - undroppedHip.X
			local dz = anklePos.Z - undroppedHip.Z
			local horizSq = math.min(dx * dx + dz * dz, (self.avgLegLen * 0.44) ^ 2)
			local safeReach = self.maxLegReach * 0.978
			local targetReachY = math.sqrt(math.max(0.05, safeReach * safeReach - horizSq))
			local verticalDist = undroppedHip.Y - anklePos.Y
			if verticalDist > targetReachY then
				-- Fade with foot lift so the pelvis does not pop as a foot leaves the ground
				local needed = (verticalDist - targetReachY) * math.clamp((0.45 - animLift) / 0.2, 0, 1)
				if needed > reqDrop then
					reqDrop = needed
				end
			end
		end

		avgNormal += gN
		minGroundY = math.min(minGroundY, leg.retargetGroundY)
		maxGroundY = math.max(maxGroundY, leg.retargetGroundY)
		table.insert(solved, { leg = leg, targetCF = targetCF, ankleLocal = ankleLocal })
	end

	-- Update overdamped landing spring and pelvis drop (never adds crouch on flat standing).
	local springK, springD = 140, 18
	self.springVelY += (-springK * self.springY - springD * self.springVelY) * dt
	self.springY = math.clamp(self.springY + self.springVelY * dt, -0.85, 0.35)

	local maxSlopeDrop = math.min(self.avgLegLen * 0.36, 1.10)
	reqDrop = math.clamp(reqDrop, 0, maxSlopeDrop)
	local targetDropY = -reqDrop + self.springY
	self.pelvisDropY = lerp(self.pelvisDropY, targetDropY, 1 - math.exp(-16 * dt))

	if avgNormal.Magnitude > 1e-3 then
		self.smoothedGroundNormal = self.smoothedGroundNormal:Lerp(avgNormal.Unit, 1 - math.exp(-10 * dt))
	end
	self.rootAtt.CFrame = self.origRootAttCF * CFrame.new(0, self.pelvisDropY, 0)

	for _, entry in solved do
		local leg = entry.leg
		if leg.ik and leg.targetAtt then
			-- Soft-limit the reach: IKControl snaps the knee when the leg is almost straight
			local targetCF = entry.targetCF
			local hipPos = (ltAnimCF * leg.hipAtt.CFrame).Position + Vector3.new(0, self.pelvisDropY, 0)
			local anklePos = targetCF:PointToWorldSpace(entry.ankleLocal)
			local toAnkle = anklePos - hipPos
			local dist = toAnkle.Magnitude
			local maxLen = leg.l1 + leg.l2
			-- Keep legs slightly below full extension (~97%) so IKControl stays natural without hitting straight-leg singularity
			local softStart = maxLen * 0.968
			if dist > softStart then
				local softRange = maxLen * 0.988 - softStart
				local reach = softStart + softRange * (1 - math.exp(-(dist - softStart) / softRange))
				targetCF += toAnkle.Unit * (reach - dist)
			end
			leg.targetAtt.WorldCFrame = targetCF
			if leg.poleAtt then
				-- Align knee pole cleanly over the planted foot's lateral X so knees point naturally over toes
				local footLocal = rootCF:PointToObjectSpace(targetCF.Position)
				leg.poleAtt.Position = Vector3.new(footLocal.X, -1.5, -20.0)
			end
			leg.ik.Weight = self.ikWeight
			leg.ik.Enabled = (self.ikWeight > 0.01)
		end
	end

	-- Leave Root and arms 100% driven by the animation; smoothly fade aim-offset + lean during weapon combat.
	local torsoScale = math.clamp(1 - wepW, 0, 1)
	local totalPitch = (leanPitch + (if crouching then -0.10 else 0)) * torsoScale
	local aimYaw = (state.aimYaw or 0) * torsoScale
	local aimPitch = (state.aimPitch or 0) * torsoScale
	if state.firearmUpperLock then
		-- Pre-multiply world-vertical yaw onto Waist so chest, shoulders, arms, gun, and head rotate together onto camera.
		local preYaw = if math.abs(aimYaw) > 1e-4 then CFrame.Angles(0, aimYaw, 0) else nil
		GaitMath.applyJointDelta(self, 'Waist', self.joints.Waist, CFrame.fromEulerAnglesYXZ(totalPitch * 0.65, 0, bankRoll * 0.55 * torsoScale), preYaw)
		GaitMath.applyJointDelta(self, 'Neck', self.joints.Neck, CFrame.fromEulerAnglesYXZ(-totalPitch * 0.45, 0, -bankRoll * 0.45 * torsoScale))
	else
		local wyShare = state.waistYawShare or 0.52
		local wpShare = state.waistPitchShare or 0.38
		local waistYaw = (-warpYaw * 0.55) * torsoScale + aimYaw * wyShare
		local waistPitch = totalPitch * 0.80 + aimPitch * wpShare
		local neckYaw = (-warpYaw * 0.25) * torsoScale + aimYaw * (1 - wyShare)
		local neckPitch = -totalPitch * 0.45 + aimPitch * (1 - wpShare)
		GaitMath.applyJointDelta(self, 'Waist', self.joints.Waist, CFrame.fromEulerAnglesYXZ(waistPitch, waistYaw, bankRoll * 0.70 * torsoScale))
		GaitMath.applyJointDelta(self, 'Neck', self.joints.Neck, CFrame.fromEulerAnglesYXZ(neckPitch, neckYaw, -bankRoll * 0.50 * torsoScale))
	end
end

return RetargetSolver
