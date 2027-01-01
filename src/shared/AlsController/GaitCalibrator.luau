--!strict
-- Rig dimension calibration, AJU leg limit toggling, terrain probing, and step target planning.
local GaitMath = require(script.Parent:WaitForChild('GaitMath'))
local LegSolver = require(script.Parent.Parent:WaitForChild('ProceduralFootIK'):WaitForChild('LegSolver'))
local UP = GaitMath.UP
local lerp = GaitMath.lerp
local groundCast = GaitMath.groundCast

-- Leg length the gait thresholds were tuned on; bodyScale stretches them to every other avatar
local REFERENCE_LEG_LEN = 2.9

local GaitCalibrator = {}

function GaitCalibrator.calibrate(self)
	if self.ready or self.destroyed then return end
	local lt = self.character:FindFirstChild('LowerTorso')
	if not lt then return end

	local leftParts = {
		hip = self.character:FindFirstChild('LeftUpperLeg'),
		knee = self.character:FindFirstChild('LeftLowerLeg'),
		foot = self.character:FindFirstChild('LeftFoot'),
	}
	local rightParts = {
		hip = self.character:FindFirstChild('RightUpperLeg'),
		knee = self.character:FindFirstChild('RightLowerLeg'),
		foot = self.character:FindFirstChild('RightFoot'),
	}
	if not (leftParts.hip and leftParts.knee and leftParts.foot and rightParts.hip and rightParts.knee and rightParts.foot) then
		return
	end

	-- Require AJU joints so we know the rig finished replicating.
	if not (leftParts.hip:FindFirstChild('LeftHip') and rightParts.hip:FindFirstChild('RightHip')) then
		return
	end

	self.joints.Root = self.character:FindFirstChild('Root', true)
	self.joints.Waist = self.character:FindFirstChild('Waist', true)
	self.joints.Neck = self.character:FindFirstChild('Neck', true)
	self.joints.LeftShoulder = self.character:FindFirstChild('LeftShoulder', true)
	self.joints.RightShoulder = self.character:FindFirstChild('RightShoulder', true)
	self.joints.LeftElbow = self.character:FindFirstChild('LeftElbow', true)
	self.joints.RightElbow = self.character:FindFirstChild('RightElbow', true)
	self.rootAC = lt:FindFirstChild('Root')

	self.lowerTorso = lt
	self.hipHeight = math.max(0.1, self.humanoid.HipHeight)
	self.hrpHalfY = self.hrp.Size.Y * 0.5

	local totalLegSum = 0
	local totalReachSum = 0
	local halfHipX = 0
	local footHalfYSum = 0
	local footWidthSum = 0
	local footLenSum = 0

	table.clear(self.legBalls)

	for _, side in { 'Left', 'Right' } do
		local sideSign = if side == 'Left' then -1 else 1
		local parts = if side == 'Left' then leftParts else rightParts
		local hLT = lt:FindFirstChild(side .. 'HipRigAttachment')
		local hUL = parts.hip:FindFirstChild(side .. 'HipRigAttachment')
		local kUL = parts.hip:FindFirstChild(side .. 'KneeRigAttachment')
		local kLL = parts.knee:FindFirstChild(side .. 'KneeRigAttachment')
		local aLL = parts.knee:FindFirstChild(side .. 'AnkleRigAttachment')
		local aFT = parts.foot:FindFirstChild(side .. 'AnkleRigAttachment')
		local fAtt = parts.foot:FindFirstChild(side .. 'FootAttachment')
		if not (hLT and hUL and kUL and kLL and aLL and aFT and fAtt) then
			return
		end
		local chain = LegSolver.buildLegChain(self.character, side)
		if not chain then
			return
		end

		local l1 = (hUL.Position - kUL.Position).Magnitude
		local l2 = (kLL.Position - aLL.Position).Magnitude
		local fH = (aFT.Position - fAtt.Position).Magnitude
		local fullLen = l1 + l2 + fH
		totalLegSum += fullLen
		totalReachSum += (l1 + l2)
		halfHipX = math.max(halfHipX, math.abs(hLT.Position.X))
		footHalfYSum += parts.foot.Size.Y * 0.5
		footWidthSum += parts.foot.Size.X
		footLenSum += parts.foot.Size.Z

		-- Store AJU leg BallSockets so limits can be relaxed only during active IKControl stepping.
		for _, bsName in { side .. 'HipBallSocket', side .. 'KneeBallSocket', side .. 'AnkleBallSocket' } do
			local bs = self.character:FindFirstChild(bsName, true)
			if bs and bs:IsA('BallSocketConstraint') then
				table.insert(self.legBalls, bs)
			end
		end

		-- World-space target on Terrain avoids moving-parent feedback loops.
		local targetAtt = Instance.new('Attachment')
		targetAtt.Name = self.character.Name .. '_' .. side .. 'GaitTarget'
		targetAtt.Parent = workspace.Terrain

		-- Far-forward knee pole on HRP at knee height locks the IK bend plane so Idle hip sway never swings the knees laterally
		local poleAtt = Instance.new('Attachment')
		poleAtt.Name = side .. 'GaitKneePole'
		poleAtt.Position = Vector3.new(sideSign * math.max(0.55, halfHipX * 1.35), -1.5, -20.0)
		poleAtt.Parent = self.hrp

		local ik = Instance.new('IKControl')
		ik.Name = side .. 'FootGaitIK'
		ik.Type = Enum.IKControlType.Transform
		ik.ChainRoot = parts.hip
		ik.EndEffector = parts.foot
		ik.Target = targetAtt
		ik.Pole = poleAtt
		ik.Priority = 15
		ik.SmoothTime = 0
		ik.Weight = 0
		ik.Enabled = false
		ik.Parent = self.humanoid

		self.legs[side] = {
			side = side,
			sign = sideSign,
			parts = parts,
			chain = chain,
			jointBase = {},
			jointWritten = {},
			hipAtt = hLT,
			hipAC = parts.hip:FindFirstChild(side .. 'Hip'),
			kneeAC = parts.knee:FindFirstChild(side .. 'Knee'),
			ankleAC = parts.foot:FindFirstChild(side .. 'Ankle'),
			retargetGroundY = nil,
			retargetNormal = UP,
			stanceLocked = false,
			stanceLockXZ = Vector3.zero,
			idleLocked = false,
			idleLockXZ = Vector3.zero,
			idleLockYaw = 0,
			idleFootFwd = nil,
			idlePlantAlpha = 0,
			prevAnimLift = 0,
			liftDescending = false,
			lastStepFX = -10,
			l1 = l1,
			l2 = l2,
			footHeight = fH,
			footHalfY = parts.foot.Size.Y * 0.5,
			fullLen = fullLen,
			ik = ik,
			targetAtt = targetAtt,
			poleAtt = poleAtt,
			plantedPos = Vector3.zero,
			plantedNormal = UP,
			plantedYaw = 0,
			currentPos = Vector3.zero,
			currentNormal = UP,
			currentYaw = 0,
			currentPitch = 0,
			stepping = false,
			stepT = 0,
			stepDur = 0.24,
			startPos = Vector3.zero,
			startNormal = UP,
			startYaw = 0,
			targetPos = Vector3.zero,
			targetNormal = UP,
			targetYaw = 0,
			liftHeight = 0.35,
			midObstY = -math.huge,
			stepGrade = 0,
			initialized = false,
		}
	end

	self.avgLegLen = totalLegSum * 0.5
	self.maxLegReach = (totalReachSum * 0.5) * 0.985
	self.crouchDropMax = self.avgLegLen * 0.34
	self.bodyScale = self.avgLegLen / REFERENCE_LEG_LEN
	self.stanceWidth = math.max(halfHipX * 1.32, 0.48 * self.bodyScale)
	self.footHalfY = footHalfYSum * 0.5
	local avgFootW = footWidthSum * 0.5
	local avgFootL = footLenSum * 0.5
	self.sensorSize = Vector3.new(math.max(0.25, avgFootW * 0.62), 0.08, math.max(0.25, avgFootL * 0.52))
	self.ready = true
end

-- Avatars can be rescaled after spawn, so re-read the rig instead of trusting the first calibration
function GaitCalibrator.refreshMetrics(self)
	local now = os.clock()
	if now - (self.lastMetricsClock or -10) < 0.5 then return end
	self.lastMetricsClock = now
	local legSum, reachSum, footHalfSum = 0, 0, 0
	for _, leg in self.legs do
		local chain = leg.chain
		LegSolver.refreshLegMetrics(chain)
		leg.l1 = chain.ThighLength
		leg.l2 = chain.ShinLength
		leg.footHalfY = chain.FootPart.Size.Y * 0.5
		leg.fullLen = leg.l1 + leg.l2 + chain.SoleOffset
		legSum += leg.fullLen
		reachSum += leg.l1 + leg.l2
		footHalfSum += leg.footHalfY
	end
	self.hipHeight = math.max(0.1, self.humanoid.HipHeight)
	self.hrpHalfY = self.hrp.Size.Y * 0.5
	self.avgLegLen = legSum * 0.5
	self.maxLegReach = reachSum * 0.5 * 0.985
	self.crouchDropMax = self.avgLegLen * 0.34
	self.footHalfY = footHalfSum * 0.5
	self.bodyScale = self.avgLegLen / REFERENCE_LEG_LEN
end

function GaitCalibrator.setLegLimitsRelaxed(self, relaxed)
	if self.limitsRelaxed == relaxed then return end
	self.limitsRelaxed = relaxed
	local enabled = not relaxed
	for _, bs in self.legBalls do
		if bs.Parent then
			bs.LimitsEnabled = enabled
		end
	end
end

function GaitCalibrator.getRootYaw(self)
	local look = self.hrp.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

function GaitCalibrator.getBaseFloorY(self)
	return self.hrp.Position.Y - (self.hipHeight + self.hrpHalfY)
end

function GaitCalibrator.probeGround(self, worldXZ, baseFloorY, travelDir)
	self.dragFilterVersion = LegSolver.filterDraggedBodies(self.rayParams, self.character, self.dragFilterVersion or 0)
	local startY = self.hrp.Position.Y + self.avgLegLen * 0.78
	local castDist = self.avgLegLen * 2.35
	local maxStepY = baseFloorY + self.avgLegLen * 0.72
	local origin = Vector3.new(worldXZ.X, startY, worldXZ.Z)

	local hit = groundCast(origin, castDist, self.sensorSize, self.rayParams)
		if hit and hit.Position.Y <= maxStepY then
			-- If landing directly on a vertical stair riser or boulder side, nudge slightly to find a flat tread/top.
			if hit.Normal.Y < 0.70 and travelDir and travelDir.Magnitude > 0.1 then
				for _, nudge in { 0.32, -0.30 } do
					local p2 = Vector3.new(worldXZ.X + travelDir.X * nudge, startY, worldXZ.Z + travelDir.Z * nudge)
					local h2 = groundCast(p2, castDist, self.sensorSize, self.rayParams)
					if h2 and h2.Normal.Y >= 0.72 and h2.Position.Y <= maxStepY then
						return Vector3.new(p2.X, h2.Position.Y, p2.Z), h2.Normal.Unit, h2.Material
					end
				end
			end
			-- Keep the queried XZ: a blockcast contact point wanders across the box face every frame
			return Vector3.new(worldXZ.X, hit.Position.Y, worldXZ.Z), hit.Normal.Unit, hit.Material
		end

		-- Fallback raycast directly beneath if Blockcast clipped an overhead ledge.
		local rHit = groundCast(Vector3.new(worldXZ.X, baseFloorY + self.avgLegLen * 0.65, worldXZ.Z), self.avgLegLen * 1.9, nil, self.rayParams)
		if rHit and rHit.Position.Y <= maxStepY then
			return rHit.Position, rHit.Normal.Unit, rHit.Material
		end

		return Vector3.new(worldXZ.X, baseFloorY, worldXZ.Z), UP, Enum.Material.Plastic
end

function GaitCalibrator.probeObstaclePeak(self, a, b, baseFloorY)
	local maxY = math.max(a.Y, b.Y)
	local maxAllowedY = maxY + self.avgLegLen * 0.45
	local startY = math.max(self.hrp.Position.Y + self.avgLegLen * 0.78, maxY + 1.2)
	local castDist = (startY - math.min(a.Y, b.Y)) + 0.6
	for _, frac in { 0.30, 0.50, 0.70 } do
		local p = a:Lerp(b, frac)
		local hit = groundCast(Vector3.new(p.X, startY, p.Z), castDist, nil, self.rayParams)
		if hit and hit.Position.Y > maxY and hit.Position.Y <= maxAllowedY and hit.Position.Y >= baseFloorY - 2.0 then
			maxY = hit.Position.Y
		end
	end
	return maxY
end

function GaitCalibrator.computeRestWorldPos(self, leg, rootCF, rootRight)
	local center = rootCF.Position + rootRight * (leg.sign * self.stanceWidth)
	return Vector3.new(center.X, self.hrp.Position.Y, center.Z)
end

function GaitCalibrator.computeIdealStepTarget(self, leg, rootCF, rootRight, rootYaw, flatVel, moveDir, baseFloorY, slopeGrade, crouching, swingLeadTime)
	local gc = self.cfg
	local speed = flatVel.Magnitude
	local restPos = GaitCalibrator.computeRestWorldPos(self, leg, rootCF, rootRight)
	local travelDir = if speed > 0.5 then flatVel.Unit else (if moveDir.Magnitude > 0.1 then moveDir.Unit else rootCF.LookVector)
	travelDir = Vector3.new(travelDir.X, 0, travelDir.Z)
	if travelDir.Magnitude > 1e-3 then
		travelDir = travelDir.Unit
	else
		travelDir = Vector3.new(0, 0, -1)
	end

	-- Predict where the hip will be when the swing finishes so feet land AHEAD instead of behind at any FPS/speed.
	local estDur = GaitCalibrator.estimateStepDuration(self, speed, slopeGrade, crouching)
	local predictTime = math.clamp(swingLeadTime or estDur, 0, 0.28)
	local travelPredict = if speed < 0.65 then Vector3.zero else flatVel * (predictTime * 0.85)

	local halfStride = if speed < 0.65 then 0 else math.clamp(speed * estDur * (gc.strideLeadFactor or 0.45), 0.35, self.avgLegLen * (gc.maxStrideRatio or 0.46))
	if slopeGrade > 0.05 then
		local t = math.clamp(slopeGrade / 0.62, 0, 1)
		halfStride *= lerp(1.0, gc.uphillStrideScale or 0.72, t)
	elseif slopeGrade < -0.05 then
		local t = math.clamp(-slopeGrade / 0.62, 0, 1)
		halfStride *= lerp(1.0, gc.downhillStrideScale or 0.86, t)
	end
	if crouching then
		halfStride *= (gc.crouchStrideScale or 0.78)
	end

	-- Clamp total forward reach from current restPos so legs never overshoot past anatomical reach on steep lag spikes.
	local forwardOffset = travelPredict + travelDir * halfStride
	local maxTargetOffset = self.avgLegLen * (if crouching then 0.68 else 0.88)
	if forwardOffset.Magnitude > maxTargetOffset then
		forwardOffset = forwardOffset.Unit * maxTargetOffset
	end

	local targetXZ = restPos + forwardOffset
	-- Enforce lateral separation relative to the body centerline so legs never cross during rapid A-D-A-D.
	local relFromCenter = targetXZ - rootCF.Position
	local lat = relFromCenter:Dot(rootRight)
	local minLat = self.stanceWidth * 0.60
	if leg.sign < 0 and lat > -minLat then
		targetXZ += rootRight * (-minLat - lat)
	elseif leg.sign > 0 and lat < minLat then
		targetXZ += rootRight * (minLat - lat)
	end

	local hitPos, hitNormal = GaitCalibrator.probeGround(self, targetXZ, baseFloorY, travelDir)
	local solePos = hitPos + hitNormal * (leg.footHalfY + 0.02)
	return solePos, hitNormal, rootYaw
end

function GaitCalibrator.snapFeetToGround(self, rootCF, rootRight, rootYaw, baseFloorY)
	for _, side in { 'Left', 'Right' } do
		local leg = self.legs[side]
		if not leg then continue end
		local restPos = GaitCalibrator.computeRestWorldPos(self, leg, rootCF, rootRight)
		local hitPos, hitNormal = GaitCalibrator.probeGround(self, restPos, baseFloorY, nil)
		local solePos = hitPos + hitNormal * (leg.footHalfY + 0.02)
		leg.plantedPos = solePos
		leg.plantedNormal = hitNormal
		leg.plantedYaw = rootYaw
		leg.currentPos = solePos
		leg.currentNormal = hitNormal
		leg.currentYaw = rootYaw
		leg.currentPitch = 0
		leg.stepping = false
		leg.stepT = 0
		leg.initialized = true
	end
end

function GaitCalibrator.estimateStepDuration(self, speed, slopeGrade, crouching)
	local gc = self.cfg
	if speed < 0.8 then
		return 0.20
	end
	-- Shorten swing time smoothly as speed rises so alternating feet keep up cleanly without trailing.
	local t = math.clamp((speed - 6.0) / 16.0, 0, 1)
	local dur = lerp(gc.maxStepDur or 0.22, gc.minStepDur or 0.13, t)
	if slopeGrade > 0.15 then
		dur *= lerp(1.0, 0.86, math.clamp(slopeGrade / 0.62, 0, 1))
	end
	if crouching then
		dur = math.clamp(dur * 1.12, 0.17, 0.26)
	end
	return dur
end

function GaitCalibrator.startStep(self, leg, targetPos, targetNormal, targetYaw, speed, slopeGrade, crouching, baseFloorY)
	local gc = self.cfg
	leg.stepping = true
	leg.stepT = 0
	leg.startPos = leg.currentPos
	leg.startNormal = leg.currentNormal
	leg.startYaw = leg.currentYaw
	leg.targetPos = targetPos
	leg.targetNormal = targetNormal
	leg.targetYaw = targetYaw
	leg.stepGrade = slopeGrade

	local stepYDiff = targetPos.Y - leg.startPos.Y
	leg.stepDur = GaitCalibrator.estimateStepDuration(self, speed, slopeGrade, crouching)

	-- Probe terrain/stairs/boulders along the path so the foot clears risers instead of clipping through them.
	leg.midObstY = GaitCalibrator.probeObstaclePeak(self, leg.startPos, leg.targetPos, baseFloorY)
	local lift = (gc.baseStepLift or 0.24) + math.clamp(speed * 0.022, 0, 0.36)
	if stepYDiff > 0.25 then
		lift += math.clamp(stepYDiff * 0.22, 0, 0.35)
	end
	if slopeGrade > 0.15 then
		lift += math.clamp(slopeGrade * 0.30, 0, 0.22)
	end
	if crouching then
		lift += 0.10
	end
	leg.liftHeight = math.clamp(lift, 0.22, 0.95)
	self.lastStepSide = leg.side
	self.stepCount += 1
end

return GaitCalibrator
