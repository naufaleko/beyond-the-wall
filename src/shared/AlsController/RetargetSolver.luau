--!strict
-- Mode 2 FK terrain retarget solver (reads raw Animator pose and aligns feet to slope/stairs).
local GaitMath = require(script.Parent:WaitForChild('GaitMath'))
local GaitCalibrator = require(script.Parent:WaitForChild('GaitCalibrator'))
local StopSteps = require(script.Parent:WaitForChild('StopSteps'))
local LegSolver = require(script.Parent.Parent:WaitForChild('ProceduralFootIK'):WaitForChild('LegSolver'))
local UP = GaitMath.UP
local wrapRad = GaitMath.wrapRad
local lerp = GaitMath.lerp

local RetargetSolver = {}

-- Animator may skip a frame; without this our own solved pose would be read back as the animation
local function readAnimated(leg, key, joint)
	local current = joint.Transform
	local written = leg.jointWritten[key]
	if written and current:FuzzyEq(written, 1e-5) then
		return leg.jointBase[key]
	end
	leg.jointBase[key] = current
	return current
end

local function writeJoint(leg, key, joint, solved, weight)
	joint.Transform = if weight >= 0.999 then solved else leg.jointBase[key]:Lerp(solved, weight)
	leg.jointWritten[key] = joint.Transform
end

-- Closed-form solve on this avatar's own joints. IKControl accepted a spun thigh with a backwards knee
-- because the sole still reached its target; here the knee can only fold the anatomical way.
local function solveLeg(leg, hipSocketCF, targetCF, ankleLocal, kneeDir, weight)
	local chain = leg.chain
	local hipT, kneeT = LegSolver.solveTwoBoneLegExact(
		chain,
		hipSocketCF,
		targetCF:PointToWorldSpace(ankleLocal),
		UP,
		kneeDir,
		kneeDir:Cross(UP),
		0,
		hipSocketCF:VectorToObjectSpace(kneeDir)
	)
	local upperCF = hipSocketCF * hipT * chain.HipAttach1.CFrame:Inverse()
	local lowerCF = upperCF * chain.KneeAttach0.CFrame * kneeT * chain.KneeAttach1.CFrame:Inverse()
	local ankleSocket = lowerCF * chain.AnkleAttach0.CFrame
	local ankleT = ankleSocket.Rotation:Inverse() * targetCF.Rotation * chain.AnkleAttach1.CFrame.Rotation
	writeJoint(leg, 'Hip', leg.hipAC, hipT, weight)
	writeJoint(leg, 'Knee', leg.kneeAC, kneeT, weight)
	writeJoint(leg, 'Ankle', leg.ankleAC, ankleT, weight)
end

-- Mode 2: read raw un-IK'd Animator pose via Forward Kinematics on PreSimulation,
-- then retarget each animated foot onto real terrain height and slope normal (zero feedback loop).
function RetargetSolver.stepRetarget(self, dt, state)
	if self.destroyed or not self.ready then
		if not self.ready and not self.destroyed then
			GaitCalibrator.calibrate(self)
		end
		return
	end

	GaitCalibrator.refreshMetrics(self)
	local scale = self.bodyScale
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
		self.stopPlan = nil
		self.stopWasBraking = false
		for _, leg in self.legs do
			leg.retargetGroundY = nil
			leg.retargetNormal = UP
			leg.stanceLocked = false
			leg.idleLocked = false
			leg.idleFootFwd = nil
			leg.idlePlantAlpha = 0
			leg.drawnFootLocal = nil
			leg.stopRelease = nil
			leg.gaitOffset = nil
			leg.stanceSpent = false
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
	-- A duel clip authors hips and feet itself: pinning the pelvis or the idle plant would erase its stance
	local combatStance = state.combatStance == true and not airborne and not prone
	-- During Idle plant, stabilize LowerTorso pelvis sway so IK-locked feet never cause knees to swing left-right,
	-- while keeping upper-body Idle breathing intact via Waist.
	local idlePelvisBlend = if (not combatStance and not airborne and not crouching and not prone and wepW < 0.08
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
	local fkByLeg: { [any]: { animFootCF: CFrame, animLift: number, kneeDir: Vector3 } } = {}
	local minCrouchLift = math.huge
	for _, leg in ordered do
		local hAC, kAC, aAC = leg.hipAC, leg.kneeAC, leg.ankleAC
		if not (hAC and kAC and aAC and hAC.Attachment0 and hAC.Attachment1 and kAC.Attachment0 and kAC.Attachment1 and aAC.Attachment0 and aAC.Attachment1) then
			continue
		end
		local ulCF = ltAnimCF * hAC.Attachment0.CFrame * readAnimated(leg, 'Hip', hAC) * hAC.Attachment1.CFrame:Inverse()
		local llCF = ulCF * kAC.Attachment0.CFrame * readAnimated(leg, 'Knee', kAC) * kAC.Attachment1.CFrame:Inverse()
		local animFootCF = llCF * aAC.Attachment0.CFrame * readAnimated(leg, 'Ankle', aAC) * aAC.Attachment1.CFrame:Inverse()
		local animSoleY = animFootCF.Position.Y - leg.footHalfY
		local animLift = math.max(0, animSoleY - baseFloorY)
		fkByLeg[leg] = { animFootCF = animFootCF, animLift = animLift, kneeDir = (ulCF * kAC.Attachment0.CFrame).LookVector }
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

	-- Solved before physics: a grounded foot is aimed back by what the body travels this frame
	local rootVel = self.hrp.AssemblyLinearVelocity
	local frameTravel = Vector3.new(rootVel.X, 0, rootVel.Z) * dt
	local stopPlan = StopSteps.update(self, dt, state, rootCF, ltAnimCF, fkByLeg)

	for _, leg in ordered do
		local fk = fkByLeg[leg]
		if not fk then
			continue
		end
		local animFootCF = fk.animFootCF
		local animLift = math.max(0, fk.animLift - crouchLiftOffset)
		local probePos = animFootCF.Position
		local stopFoot = if stopPlan then stopPlan.feet[leg] else nil
		if stopFoot then
			animLift = stopFoot.lift
			probePos = Vector3.new(stopFoot.pos.X, probePos.Y, stopFoot.pos.Z)
		elseif leg.stopRelease then
			local release = leg.stopRelease
			if not release.offset then
				release.offset = release.pos - Vector3.new(probePos.X, 0, probePos.Z)
				release.liftOffset = release.lift - animLift
			end
			local fade = math.exp(-16 * dt)
			release.offset *= fade
			release.liftOffset *= fade
			probePos += release.offset
			animLift = math.max(0, animLift + release.liftOffset)
			if release.offset.Magnitude < 0.01 then
				leg.stopRelease = nil
			end
		elseif leg.gaitOffset then
			probePos += leg.gaitOffset
		end

		local hitPos, hitNormal, hitMaterial = GaitCalibrator.probeGround(self, probePos, baseFloorY, travelDir)
		-- Trigger custom material footstep SFX/dust on touchdown crossing or local valley with alternating leg pacing.
		if stopFoot then
			if stopFoot.landed then
				stopFoot.landed = false
				leg.lastStepFX = os.clock()
				self.lastGlobalStepFX = leg.lastStepFX
				if state.onStep then
					state.onStep(hitPos, hitNormal, hitMaterial, math.clamp(speed / 11.5, 0.35, 0.92), leg.side)
				end
			end
		elseif not airborne and wepW < 0.40 and speed >= 1.5 and state.onStep then
			local prevLift = leg.prevAnimLift or 0
			local falling = animLift < (prevLift - 0.01 * scale)
			local crossedDown = prevLift > 0.19 * scale and animLift <= 0.13 * scale
			local hitValley = leg.liftDescending and animLift > prevLift and prevLift <= 0.30 * scale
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
		if stopPlan and stopFoot then
			lockX += stopPlan.frameShift.X
			lockZ += stopPlan.frameShift.Z
		end
		local isIdlePlant = not stopFoot
			and (not airborne)
			and not combatStance
			and wepW < 0.08
			and (state.idle == true or (speed < 0.35 and not state.turning and state.activeClip ~= 'Turn_L90' and state.activeClip ~= 'Turn_R90' and state.activeClip ~= 'StopPlant'))
		if not isIdlePlant then
			allIdlePlant = false
		end
		local rootYawNow = GaitCalibrator.getRootYaw(self)

		local gaitLock = false
		if stopFoot then
			leg.stanceLocked = false
			leg.gaitOffset = nil
			leg.idleLocked = false
			leg.idleFootFwd = stopFoot.yawFwd
			leg.idlePlantAlpha = stopFoot.blend
		elseif isIdlePlant then
			leg.stanceLocked = false
			leg.gaitOffset = nil
			local undropHip = (ltAnimCF * leg.hipAtt.CFrame).Position
			if leg.idleLocked then
				local dxH = leg.idleLockXZ.X - undropHip.X
				local dzH = leg.idleLockXZ.Z - undropHip.Z
				local yawDrift = math.abs(wrapRad(rootYawNow - leg.idleLockYaw))
				if (dxH * dxH + dzH * dzH) > (0.65 * scale) ^ 2 or yawDrift > math.rad(16) then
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
			local isStopBrake = not combatStance and ((state.activeClip == 'StopPlant') or (state.braking == true and speed > 1.2))
			-- Never glue feet behind the pelvis during sprint-stop braking (avoids Michael Jackson forward-lean drag)
			local useStanceLock = (not airborne)
				and (not isStopBrake)
				and (if combatStance then state.combatSwing == true else (state.activeClip == 'Strafe_L' or state.activeClip == 'Strafe_R' or state.activeClip == 'Walk_Bwd' or state.activeClip == 'Walk_Fwd'))
			if isStopBrake then
				leg.stanceLocked = false
				-- Bias the lead braking foot slightly ahead of the torso along travelDir so it plants in front to absorb momentum
				local toFoot = Vector3.new(hitPos.X - ltAnimCF.Position.X, 0, hitPos.Z - ltAnimCF.Position.Z)
				if toFoot:Dot(travelDir) >= -0.05 then
					local braceFwd = math.clamp(speed * 0.035, 0, 0.55 * scale)
					lockX = hitPos.X + travelDir.X * braceFwd
					lockZ = hitPos.Z + travelDir.Z * braceFwd
				end
			elseif useStanceLock and not combatStance then
				gaitLock = true
			elseif useStanceLock then
				local lockLift = 0.09 * scale
				local unlockLift = 0.11 * scale
				local maxDrift = 1.35 * scale
				if animLift <= lockLift then
					if not leg.stanceLocked then
						leg.stanceLocked = true
						-- Lock where the foot is drawn, not where the clip has it, or it jumps on touchdown
						leg.stanceLockXZ = Vector3.new(hitPos.X, 0, hitPos.Z) + (if combatStance then leg.combatOffset or Vector3.zero else Vector3.zero)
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

		-- Walking covers more ground than the clip's stride: hold a grounded foot until the leg runs out of reach,
		-- then lift it and let it catch up with the clip
		local catchUpLift = 0
		if gaitLock and not leg.stopRelease then
			local shown = Vector3.new(hitPos.X, 0, hitPos.Z) + frameTravel
			if animLift > 0.11 * scale then
				leg.stanceLocked = false
				leg.stanceSpent = false
			elseif animLift <= 0.09 * scale and not leg.stanceLocked and not leg.stanceSpent then
				leg.stanceLocked = true
				leg.stanceLockXZ = shown
			end
			if leg.stanceLocked then
				local hip = (ltAnimCF * leg.hipAtt.CFrame).Position
				local fromHip = leg.stanceLockXZ - Vector3.new(hip.X, 0, hip.Z)
				if fromHip:Dot(travelDir) < -1.0 * scale or fromHip.Magnitude > 1.35 * scale then
					leg.stanceLocked = false
					leg.stanceSpent = true
				end
			end
		elseif gaitLock then
			leg.stanceLocked = false
		end
		if gaitLock and leg.stanceLocked then
			lockX = leg.stanceLockXZ.X - frameTravel.X
			lockZ = leg.stanceLockXZ.Z - frameTravel.Z
			leg.gaitOffset = Vector3.new(lockX - animFootCF.Position.X, 0, lockZ - animFootCF.Position.Z)
		elseif leg.gaitOffset then
			local offset = leg.gaitOffset * math.exp(-14 * dt)
			leg.gaitOffset = if offset.Magnitude > 0.01 then offset else nil
			lockX = animFootCF.Position.X + offset.X
			lockZ = animFootCF.Position.Z + offset.Z
			catchUpLift = math.min(offset.Magnitude * 0.35, 0.3 * scale)
		end

		-- The real lunge is rarely as long as the authored one, so a released foot glides back to the clip instead of jumping
		if combatStance then
			if leg.stanceLocked then
				leg.combatOffset = Vector3.new(lockX - animFootCF.Position.X, 0, lockZ - animFootCF.Position.Z)
			else
				local offset = (leg.combatOffset or Vector3.zero) * math.exp(-14 * dt)
				leg.combatOffset = offset
				lockX += offset.X
				lockZ += offset.Z
			end
		else
			leg.combatOffset = nil
		end

		local pa = leg.idlePlantAlpha
		local effLift = if stopFoot then animLift else (animLift + catchUpLift) * (1 - pa)
		local solePad = 0.015 * scale * (1 - pa)
		local targetPos = Vector3.new(lockX, leg.retargetGroundY + effLift, lockZ) + gN * (leg.footHalfY + solePad)

		-- Preserve the animator's exact foot pitch/yaw while moving; seat sole flush on gN when idle-planted.
		local tiltAxis = UP:Cross(gN)
		local slopeRot = CFrame.identity
		if tiltAxis.Magnitude > 1e-3 then
			local tiltAngle = math.acos(math.clamp(UP:Dot(gN), -1, 1))
			local alignBlend = math.clamp(1 - effLift / (0.85 * scale), 0.35, 1.0)
			slopeRot = CFrame.fromAxisAngle(tiltAxis.Unit, tiltAngle * alignBlend)
		end
		-- During a stop the clip's foot angle belongs to a foot that is somewhere else, so start from the drawn one
		local animRot = if stopFoot then stopFoot.startRot else slopeRot * animFootCF.Rotation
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
		if animLift < 0.45 * scale then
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
				local needed = (verticalDist - targetReachY) * math.clamp((0.45 * scale - animLift) / (0.2 * scale), 0, 1)
				if needed > reqDrop then
					reqDrop = needed
				end
			end
		end

		avgNormal += gN
		minGroundY = math.min(minGroundY, leg.retargetGroundY)
		maxGroundY = math.max(maxGroundY, leg.retargetGroundY)
		table.insert(solved, { leg = leg, targetCF = targetCF, ankleLocal = ankleLocal, kneeDir = fk.kneeDir })
	end

	-- Update overdamped landing spring and pelvis drop (never adds crouch on flat standing).
	local springK, springD = 140, 18
	self.springVelY += (-springK * self.springY - springD * self.springVelY) * dt
	self.springY = math.clamp(self.springY + self.springVelY * dt, -0.85 * scale, 0.35 * scale)

	local maxSlopeDrop = self.avgLegLen * 0.36
	reqDrop = math.clamp(reqDrop, 0, maxSlopeDrop)
	local targetDropY = -reqDrop + self.springY
	self.pelvisDropY = lerp(self.pelvisDropY, targetDropY, 1 - math.exp(-16 * dt))

	if avgNormal.Magnitude > 1e-3 then
		self.smoothedGroundNormal = self.smoothedGroundNormal:Lerp(avgNormal.Unit, 1 - math.exp(-10 * dt))
	end
	self.rootAtt.CFrame = self.origRootAttCF * CFrame.new(0, self.pelvisDropY, 0)

	local droppedTorsoCF = rootCF * self.rootAtt.CFrame * rawRootT * rootAC.Attachment1.CFrame:Inverse()
	local bodyFwd = Vector3.new(rootCF.LookVector.X, 0, rootCF.LookVector.Z)
	bodyFwd = if bodyFwd.Magnitude > 1e-3 then bodyFwd.Unit else Vector3.new(0, 0, -1)
	for _, entry in solved do
		local leg = entry.leg
		if self.ikWeight > 0.01 then
			-- Soft-limit the reach: the knee angle changes too fast when the leg is almost straight
			local targetCF = entry.targetCF
			local hipPos = (droppedTorsoCF * leg.hipAtt.CFrame).Position
			local anklePos = targetCF:PointToWorldSpace(entry.ankleLocal)
			local toAnkle = anklePos - hipPos
			local dist = toAnkle.Magnitude
			local maxLen = leg.l1 + leg.l2
			local softStart = maxLen * 0.968
			if dist > softStart then
				local softRange = maxLen * 0.988 - softStart
				local reach = softStart + softRange * (1 - math.exp(-(dist - softStart) / softRange))
				targetCF += toAnkle.Unit * (reach - dist)
			end
			if leg.ik and leg.ik.Enabled then
				leg.ik.Weight = 0
				leg.ik.Enabled = false
			end
			-- Moving: bend where the animation bends. Planted: knees follow the toes, halfway back to the body.
			local kneeDir = entry.kneeDir
			local pa = leg.idlePlantAlpha
			if pa > 0.01 and leg.idleFootFwd then
				kneeDir = kneeDir:Lerp((bodyFwd + leg.idleFootFwd).Unit, pa)
			end
			-- A knee pointing behind the body is never a real pose
			local behind = kneeDir:Dot(bodyFwd)
			if behind < 0 and kneeDir.Y < 0.5 then
				kneeDir -= bodyFwd * (behind * 2)
			end
			kneeDir = if kneeDir.Magnitude > 1e-3 then kneeDir.Unit else bodyFwd
			leg.drawnFootLocal = rootCF:ToObjectSpace(targetCF)
			solveLeg(leg, droppedTorsoCF * leg.hipAtt.CFrame, targetCF, entry.ankleLocal, kneeDir, self.ikWeight)
		end
	end

	if state.legsOnly then
		return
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
