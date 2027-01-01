--!strict
--!native

-- Refits a two-handed sword clip to any R15 body. Clips are baked on one rig, so on narrower shoulders
-- or longer arms the raw joint angles cross the hands. All positions are in UpperTorso space.
local TwoHandGripSolver = {}

export type ArmRig = {
	Shoulder: Vector3,
	Upper: Vector3,
	Lower: Vector3,
	Wrist: Vector3,
	Grip: Vector3,
}

export type BodyRig = {
	Right: ArmRig,
	Left: ArmRig,
	-- Right hand to tool: RightGripAttachment.CFrame * Tool.Grip:Inverse()
	HandToTool: CFrame,
	TorsoCenter: Vector3,
	TorsoHalf: Vector3,
	HandHalfDepth: number,
	HandAlongHandle: number,
}

export type ArmPose = { Shoulder: CFrame, Elbow: CFrame, Wrist: CFrame }

-- Must match R15_BONES in assets/blender/R15CombatRig/build_r15_pilot_anims.py
local REF_HALF_WIDTH = 1.32
local REF_UPPER = Vector3.new(0.0, -0.97, 0.0)
local REF_LOWER = Vector3.new(0.0, -0.77, 0.0)
local REF_FIST = Vector3.new(0.0, -0.34, 0.0)
local REF_REACH = 1.74
local REF_LEFT_GRIP = Vector3.new(0.0, -0.55, 0.0)
local REACH_LIMIT = 0.98

local function refArm(side: number, pose: ArmPose): (CFrame, CFrame, Vector3, Vector3)
	local shoulder = Vector3.new(REF_HALF_WIDTH * side, 0.0, 0.0)
	local upper = pose.Shoulder.Rotation
	local lower = upper * pose.Elbow.Rotation
	local hand = lower * pose.Wrist.Rotation
	local wrist = shoulder + upper * REF_UPPER + lower * REF_LOWER
	return upper, hand, wrist + hand * REF_FIST, wrist - shoulder
end

local function solveArm(arm: ArmRig, wrist: Vector3, hand: CFrame, refUpper: CFrame, refReach: Vector3): ArmPose
	local u, l = arm.Upper, arm.Lower
	local toWrist = wrist - arm.Shoulder
	local dist = math.clamp(toWrist.Magnitude, 0.35, (u.Magnitude + l.Magnitude) * 0.995)
	local dir = toWrist.Unit

	-- The elbow is one hinge on X, so its angle follows from the shoulder to wrist distance
	local a = u.Y * l.Y + u.Z * l.Z
	local b = u.Z * l.Y - u.Y * l.Z
	local c = (dist * dist - u:Dot(u) - l:Dot(l)) * 0.5 - u.X * l.X
	local bend = math.atan2(b, a) + math.acos(math.clamp(c / math.sqrt(a * a + b * b), -1.0, 1.0))
	local elbow = CFrame.Angles(bend, 0.0, 0.0)

	-- Keep the elbow on the side the clip had it
	local swing = CFrame.fromRotationBetweenVectors(refReach.Unit, dir)
	local pole = swing * refUpper.ZVector
	pole = (pole - dir * pole:Dot(dir)).Unit
	local localDir = (u + elbow * l).Unit
	local localPole = Vector3.zAxis - localDir * localDir.Z
	localPole = localPole.Unit
	local from = CFrame.fromMatrix(Vector3.zero, localDir, localPole)
	local upper = CFrame.fromMatrix(Vector3.zero, dir, pole) * from:Inverse()
	return { Shoulder = upper, Elbow = elbow, Wrist = (upper * elbow):Inverse() * hand }
end

function TwoHandGripSolver.ReadBody(character: Model, tool: Tool): BodyRig?
	local function part(name: string): BasePart?
		local p = character:FindFirstChild(name)
		return if p and p:IsA("BasePart") then p else nil
	end
	local function at(p: BasePart, name: string): Vector3?
		local a = p:FindFirstChild(name)
		return if a and a:IsA("Attachment") then a.Position else nil
	end
	local torso = part("UpperTorso")
	local rightHand = part("RightHand")
	local gripAtt = if rightHand then rightHand:FindFirstChild("RightGripAttachment") else nil
	if not torso or not rightHand or not gripAtt or not gripAtt:IsA("Attachment") then
		return nil
	end

	local function arm(side: string): ArmRig?
		local upper, lower, hand = part(side .. "UpperArm"), part(side .. "LowerArm"), part(side .. "Hand")
		if not upper or not lower or not hand then
			return nil
		end
		local shoulder = at(torso, side .. "ShoulderRigAttachment")
		local s, e1 = at(upper, side .. "ShoulderRigAttachment"), at(upper, side .. "ElbowRigAttachment")
		local e2, w1 = at(lower, side .. "ElbowRigAttachment"), at(lower, side .. "WristRigAttachment")
		local w2, grip = at(hand, side .. "WristRigAttachment"), at(hand, side .. "GripAttachment")
		if not shoulder or not s or not e1 or not e2 or not w1 or not w2 or not grip then
			return nil
		end
		return { Shoulder = shoulder, Upper = e1 - s, Lower = w1 - e2, Wrist = w2, Grip = grip }
	end
	local right, left = arm("Right"), arm("Left")
	if not right or not left then
		return nil
	end
	return {
		Right = right,
		Left = left,
		HandToTool = gripAtt.CFrame * tool.Grip:Inverse(),
		TorsoCenter = Vector3.zero,
		TorsoHalf = torso.Size * 0.5,
		HandHalfDepth = rightHand.Size.Z * 0.5,
		HandAlongHandle = rightHand.Size.Z,
	}
end

-- Returns both arms and how closely the clip itself has the left hand on the handle, from 0 to 1.
function TwoHandGripSolver.Solve(body: BodyRig, rightPose: ArmPose, leftPose: ArmPose): (ArmPose, ArmPose, number)
	local rUpper, rHand, rFist, rReach = refArm(1.0, rightPose)
	local lUpper, lHand, lFist, lReach = refArm(-1.0, leftPose)
	local toolRot = rHand * body.HandToTool.Rotation
	local gap = (lFist - (rFist + toolRot * REF_LEFT_GRIP)).Magnitude
	local t = math.clamp((gap - 0.2) / 0.5, 0.0, 1.0)
	local weight = 1.0 - t * t * (3.0 - 2.0 * t)

	local r, l = body.Right, body.Left
	local mid = (r.Shoulder + l.Shoulder) * 0.5
	local halfWidth = math.abs(r.Shoulder.X - l.Shoulder.X) * 0.5
	local reach = r.Upper.Magnitude + r.Lower.Magnitude
	local scale = reach / REF_REACH
	local grip = mid + Vector3.new(rFist.X * halfWidth / REF_HALF_WIDTH, rFist.Y * scale, rFist.Z * scale)
	local spacing = math.clamp(body.HandAlongHandle * 0.75, 0.5, 0.78)
	local toLeft = toolRot * Vector3.new(0.0, -spacing, 0.0)

	-- Below the shoulders both fists have to stay in front of the chest
	local push = 0.0
	local frontZ = body.TorsoCenter.Z - body.TorsoHalf.Z - body.HandHalfDepth * 0.7
	for _, p in { grip, grip + toLeft } do
		local low = math.clamp((mid.Y + 0.6 - p.Y) / 0.4, 0.0, 1.0)
		local inside = math.clamp((body.TorsoHalf.X + 0.35 - math.abs(p.X)) / 0.35, 0.0, 1.0)
		push = math.max(push, low * inside * math.max(0.0, p.Z - frontZ))
	end
	grip -= Vector3.new(0.0, 0.0, push)

	local rWristOffset = rHand * (r.Wrist - body.HandToTool.Position)
	local lWristOffset = toLeft + lHand * (l.Wrist - l.Grip)
	for _ = 1, 10 do
		local moved = 0.0
		for i, arm in { r, l } do
			local d = grip + (if i == 1 then rWristOffset else lWristOffset) - arm.Shoulder
			local over = d.Magnitude - (arm.Upper.Magnitude + arm.Lower.Magnitude) * REACH_LIMIT
			if over > 0.0 then
				grip -= d.Unit * over
				moved += over
			end
		end
		if moved < 1e-3 then
			break
		end
	end

	return solveArm(r, grip + rWristOffset, rHand, rUpper, rReach),
		solveArm(l, grip + lWristOffset, lHand, lUpper, lReach),
		weight
end

return table.freeze(TwoHandGripSolver)
