--!strict
--!native

export type ArmRig = {
	SideSign: number,
	UpperTorso: BasePart,
	ShoulderAttach0: Attachment,
	ShoulderAttach1: Attachment,
	ElbowAttach0: Attachment,
	ElbowAttach1: Attachment,
	WristAttach0: Attachment,
	WristAttach1: Attachment,
	GripAttach: Attachment?,
	UpperArmLength: number,
	ForearmLength: number,
	HandPalmOffset: number,
}

export type ProceduralArmIKImpl = {
	__index: ProceduralArmIKImpl,
	new: (character: Model) -> ProceduralArmIK?,
	SolveReach: (
		self: ProceduralArmIK,
		sideSign: number,
		woundPart: BasePart,
		localOffset: Vector3,
		localNormal: Vector3,
		shiverRad: number
	) -> (CFrame?, CFrame?, CFrame?),
	SolveWorldReach: (
		self: ProceduralArmIK,
		sideSign: number,
		worldTargetPos: Vector3,
		worldSurfaceNormal: Vector3?,
		shiverRad: number?,
		wristPitchOverride: number?
	) -> (CFrame?, CFrame?, CFrame?),
	SolveGripInTorso: (
		self: ProceduralArmIK,
		sideSign: number,
		targetGripInTorso: CFrame,
		elbowPoleInSh: Vector3?
	) -> (CFrame?, CFrame?, CFrame?, CFrame?),
}

export type ProceduralArmIK = typeof(setmetatable(
	{} :: {
		Character: Model,
		UpperTorso: BasePart,
		LeftArm: ArmRig?,
		RightArm: ArmRig?,
	},
	{} :: ProceduralArmIKImpl
))

local ProceduralArmIK = {} :: ProceduralArmIKImpl
ProceduralArmIK.__index = ProceduralArmIK

local FALLBACK_GRIP_ATT_CF = CFrame.new(0.0, -0.175, 0.0) * CFrame.Angles(-math.pi * 0.5, 0.0, 0.0)

local function buildArmRig(character: Model, upperTorso: BasePart, side: "Left" | "Right", sideSign: number): ArmRig?
	local upperArm = character:FindFirstChild(side .. "UpperArm")
	local lowerArm = character:FindFirstChild(side .. "LowerArm")
	local hand = character:FindFirstChild(side .. "Hand")
	if
		not upperArm
		or not upperArm:IsA("BasePart")
		or not lowerArm
		or not lowerArm:IsA("BasePart")
		or not hand
		or not hand:IsA("BasePart")
	then
		return nil
	end

	local shoulder = upperArm:FindFirstChild(side .. "Shoulder")
	local elbow = lowerArm:FindFirstChild(side .. "Elbow")
	local wrist = hand:FindFirstChild(side .. "Wrist")
	if
		not shoulder
		or not shoulder:IsA("AnimationConstraint")
		or not elbow
		or not elbow:IsA("AnimationConstraint")
		or not wrist
		or not wrist:IsA("AnimationConstraint")
	then
		return nil
	end

	local shA0 = shoulder.Attachment0
	local shA1 = shoulder.Attachment1
	local elA0 = elbow.Attachment0
	local elA1 = elbow.Attachment1
	local wrA0 = wrist.Attachment0
	local wrA1 = wrist.Attachment1
	if not shA0 or not shA1 or not elA0 or not elA1 or not wrA0 or not wrA1 then
		return nil
	end

	local gripInst = hand:FindFirstChild(side .. "GripAttachment")
	local gripAtt = if gripInst and gripInst:IsA("Attachment") then gripInst else nil

	local upperLen = (elA0.Position - shA1.Position).Magnitude
	local forearmLen = (wrA0.Position - elA1.Position).Magnitude
	local palmOffset = math.max(0.16, math.abs(wrA1.Position.Y) + hand.Size.Y * 0.25)

	return {
		SideSign = sideSign,
		UpperTorso = upperTorso,
		ShoulderAttach0 = shA0,
		ShoulderAttach1 = shA1,
		ElbowAttach0 = elA0,
		ElbowAttach1 = elA1,
		WristAttach0 = wrA0,
		WristAttach1 = wrA1,
		GripAttach = gripAtt,
		UpperArmLength = if upperLen > 0.1 then upperLen else 0.98,
		ForearmLength = if forearmLen > 0.1 then forearmLen else 0.94,
		HandPalmOffset = palmOffset,
	}
end

-- Exact 2-bone solver accounting for real R15 lateral ShoulderAttach1 -> ElbowAttach0 offset
local function solveWristInShoulder(
	rig: ArmRig,
	localWristTarget: Vector3,
	elbowPoleOverride: Vector3?,
	shiverRad: number
): (CFrame?, CFrame?)
	local rawDist = localWristTarget.Magnitude
	if rawDist < 0.04 then
		return nil, nil
	end

	local shA1 = rig.ShoulderAttach1
	local elA0 = rig.ElbowAttach0
	local elA1 = rig.ElbowAttach1
	local wrA0 = rig.WristAttach0
	if not shA1.Parent or not elA0.Parent or not elA1.Parent or not wrA0.Parent then
		return nil, nil
	end

	local v1 = shA1.CFrame:PointToObjectSpace(elA0.Position)
	local v2 = elA1.CFrame:PointToObjectSpace(wrA0.Position)
	local v1Sq = v1:Dot(v1)
	local v2Sq = v2:Dot(v2)
	local l2 = math.sqrt(v2Sq)

	local maxVec = Vector3.new(v1.X + v2.X, v1.Y - l2, v1.Z)
	local minVec = Vector3.new(v1.X + v2.X, v1.Y + l2 * 0.86, v1.Z)
	local maxReach = math.max(0.25, maxVec.Magnitude - 0.012)
	local minReach = math.max(0.12, math.min(maxReach - 0.05, minVec.Magnitude))
	local clampedDist = math.clamp(rawDist, minReach, maxReach)

	-- |v1 + Rx(theta)*v2|^2 = |v1|^2 + |v2|^2 + A*cos(theta) + B*sin(theta)
	local coeffA = 2.0 * (v1.Y * v2.Y + v1.Z * v2.Z)
	local coeffB = 2.0 * (-v1.Y * v2.Z + v1.Z * v2.Y)
	local amp = math.sqrt(coeffA * coeffA + coeffB * coeffB)
	local phi = math.atan2(coeffB, math.max(coeffA, 1e-4))
	local cosVal = math.clamp((clampedDist * clampedDist - v1Sq - v2Sq) / math.max(amp, 1e-4), -0.96, 0.996)
	local theta = math.clamp(phi + math.acos(cosVal) - shiverRad * 0.4, 0.08, 2.48)

	local elCF = CFrame.Angles(theta, 0.0, 0.0)
	local laInUpper = elA0.CFrame * elCF * elA1.CFrame:Inverse()
	local wrPosInUpper = laInUpper:PointToWorldSpace(wrA0.Position)
	local wArm = shA1.CFrame:PointToObjectSpace(wrPosInUpper)
	local wArmLen = wArm.Magnitude
	if wArmLen < 1e-4 then
		return nil, nil
	end

	local sideSign = rig.SideSign
	local uTgt = localWristTarget / rawDist
	local elbowPole: Vector3
	if elbowPoleOverride and elbowPoleOverride.Magnitude > 1e-3 then
		elbowPole = elbowPoleOverride.Unit
	else
		local crossRatio = math.clamp((-(uTgt.X * sideSign) + 0.15) / 0.70, 0.0, 1.0)
		local poleX = sideSign * (0.86 - 0.14 * crossRatio)
		local poleY: number
		local poleZ: number
		if uTgt.Y > 0.35 then
			poleY = -0.82
			poleZ = -0.35
		elseif uTgt.Z > 0.35 and (uTgt.X * sideSign) >= 0.20 then
			poleX = sideSign * 0.90
			poleY = -0.48
			poleZ = 0.45
		else
			poleY = -0.56
			poleZ = -0.32 - 0.56 * crossRatio
		end
		elbowPole = Vector3.new(poleX, poleY, poleZ).Unit
	end

	local uArm = wArm / wArmLen
	local eArmRaw = v1 - uArm * v1:Dot(uArm)
	local eArm = if eArmRaw.Magnitude > 1e-4 then eArmRaw.Unit else Vector3.new(sideSign, 0.0, 0.0)
	local mArm = CFrame.fromMatrix(Vector3.zero, eArm, uArm, eArm:Cross(uArm).Unit)

	local eTgtRaw = elbowPole - uTgt * elbowPole:Dot(uTgt)
	local eTgt = if eTgtRaw.Magnitude > 1e-4 then eTgtRaw.Unit else Vector3.new(sideSign, 0.0, 0.0)
	local mTgt = CFrame.fromMatrix(Vector3.zero, eTgt, uTgt, eTgt:Cross(uTgt).Unit)

	local shCF = mTgt * mArm:Inverse()
	if math.abs(shiverRad) > 1e-4 then
		shCF *= CFrame.Angles(shiverRad * 0.5, 0.0, shiverRad * 0.35)
	end
	return shCF, elCF
end

local function solveLocalArm(
	rig: ArmRig,
	localTarget: Vector3,
	shiverRad: number,
	wristPitchOverride: number?
): (CFrame?, CFrame?, CFrame?)
	local shCF, elCF = solveWristInShoulder(rig, localTarget, nil, shiverRad)
	if not shCF or not elCF then
		return nil, nil, nil
	end
	local wristPitch = wristPitchOverride or 0.24
	local wristTransform = CFrame.Angles(wristPitch, 0.0, -rig.SideSign * 0.12)
	return shCF, elCF, wristTransform
end

function ProceduralArmIK.new(character: Model): ProceduralArmIK?
	local upperTorso = character:FindFirstChild("UpperTorso")
	if not upperTorso or not upperTorso:IsA("BasePart") then
		return nil
	end

	local leftArm = buildArmRig(character, upperTorso, "Left", -1)
	local rightArm = buildArmRig(character, upperTorso, "Right", 1)
	if not leftArm and not rightArm then
		return nil
	end

	return setmetatable({
		Character = character,
		UpperTorso = upperTorso,
		LeftArm = leftArm,
		RightArm = rightArm,
	}, ProceduralArmIK)
end

-- Exact 6-DOF analytical solver placing RightGripAttachment / LeftGripAttachment onto targetGripInTorso
function ProceduralArmIK:SolveGripInTorso(
	sideSign: number,
	targetGripInTorso: CFrame,
	elbowPoleInSh: Vector3?
): (CFrame?, CFrame?, CFrame?, CFrame?)
	local rig = if sideSign == -1 then self.LeftArm else self.RightArm
	if not rig or not self.UpperTorso.Parent then
		return nil, nil, nil, nil
	end

	local shA0 = rig.ShoulderAttach0
	local shA1 = rig.ShoulderAttach1
	local elA0 = rig.ElbowAttach0
	local elA1 = rig.ElbowAttach1
	local wrA0 = rig.WristAttach0
	local wrA1 = rig.WristAttach1
	if not shA0.Parent or not shA1.Parent or not elA0.Parent or not elA1.Parent or not wrA0.Parent or not wrA1.Parent then
		return nil, nil, nil, nil
	end

	local gripAtt = rig.GripAttach
	local gripCF = if gripAtt and gripAtt.Parent then gripAtt.CFrame else FALLBACK_GRIP_ATT_CF

	local handInTorsoDesired = targetGripInTorso * gripCF:Inverse()
	local wristTargetInTorso = (handInTorsoDesired * wrA1.CFrame).Position
	local localWristTarget = shA0.CFrame:PointToObjectSpace(wristTargetInTorso)

	local shCF, elCF = solveWristInShoulder(rig, localWristTarget, elbowPoleInSh, 0.0)
	if not shCF or not elCF then
		return nil, nil, nil, nil
	end

	local uaInTorso = shA0.CFrame * shCF * shA1.CFrame:Inverse()
	local laInTorso = uaInTorso * elA0.CFrame * elCF * elA1.CFrame:Inverse()
	local wrSocketInTorso = laInTorso * wrA0.CFrame
	local wrCF = wrSocketInTorso.Rotation:Inverse() * handInTorsoDesired.Rotation * wrA1.CFrame.Rotation

	local handActualInTorso = wrSocketInTorso * wrCF * wrA1.CFrame:Inverse()
	local actualGripInTorso = handActualInTorso * gripCF
	return shCF, elCF, wrCF, actualGripInTorso
end

-- Analytical 2-Bone Arm IK onto a part-local wound coordinate
function ProceduralArmIK:SolveReach(
	sideSign: number,
	woundPart: BasePart,
	localOffset: Vector3,
	localNormal: Vector3,
	shiverRad: number
): (CFrame?, CFrame?, CFrame?)
	local rig = if sideSign == -1 then self.LeftArm else self.RightArm
	if not rig or not woundPart.Parent or not self.UpperTorso.Parent then
		return nil, nil, nil
	end

	local safeNormal = if localNormal.Magnitude > 0.05 then localNormal.Unit else Vector3.new(0.0, 0.0, -1.0)
	local surfacePointLocal = localOffset + safeNormal * (rig.HandPalmOffset + 0.06)

	local torsoLocal: Vector3
	if woundPart == self.UpperTorso then
		torsoLocal = surfacePointLocal
	else
		local worldTarget = woundPart.CFrame:PointToWorldSpace(surfacePointLocal)
		torsoLocal = self.UpperTorso.CFrame:PointToObjectSpace(worldTarget)
	end

	local torsoSize = self.UpperTorso.Size
	local halfW = torsoSize.X * 0.5
	local halfH = torsoSize.Y * 0.5
	local halfD = torsoSize.Z * 0.5
	local withinTorsoBand = torsoLocal.Y > -(halfH + 0.85) and torsoLocal.Y < (halfH + 0.45)
	local isSameSideBack = torsoLocal.Z > 0.08 and (torsoLocal.X * sideSign) >= (halfW * 0.72)
	if withinTorsoBand and not isSameSideBack and (torsoLocal.X * sideSign) < (halfW * 0.95) then
		local crossFrac = math.clamp((halfW * 0.75 - torsoLocal.X * sideSign) / math.max(halfW * 1.45, 0.25), 0.0, 1.0)
		local minFrontZ = -(halfD + 0.22 + 0.18 * crossFrac)
		if torsoLocal.Z > minFrontZ then
			torsoLocal = Vector3.new(torsoLocal.X, torsoLocal.Y, minFrontZ)
		end
	end

	local localTarget = rig.ShoulderAttach0.CFrame:PointToObjectSpace(torsoLocal)
	if (torsoLocal.X * sideSign) < 0.0 then
		local comfortReach = (rig.UpperArmLength + rig.ForearmLength) * 0.86
		if localTarget.Magnitude > comfortReach then
			localTarget = localTarget.Unit * comfortReach
		end
	end

	return solveLocalArm(rig, localTarget, shiverRad, 0.24)
end

-- Analytical 2-Bone Arm IK onto a world-space wall or floor contact point
function ProceduralArmIK:SolveWorldReach(
	sideSign: number,
	worldTargetPos: Vector3,
	worldSurfaceNormal: Vector3?,
	shiverRad: number?,
	wristPitchOverride: number?
): (CFrame?, CFrame?, CFrame?)
	local rig = if sideSign == -1 then self.LeftArm else self.RightArm
	if not rig or not self.UpperTorso.Parent then
		return nil, nil, nil
	end

	local adjustedWorldTarget = worldTargetPos
	if worldSurfaceNormal and worldSurfaceNormal.Magnitude > 0.05 then
		adjustedWorldTarget += worldSurfaceNormal.Unit * (rig.HandPalmOffset + 0.04)
	end

	local shoulderSocketWorldCF = self.UpperTorso.CFrame * rig.ShoulderAttach0.CFrame
	local localTarget = shoulderSocketWorldCF:PointToObjectSpace(adjustedWorldTarget)
	return solveLocalArm(rig, localTarget, shiverRad or 0.0, wristPitchOverride or -0.78)
end

return ProceduralArmIK
