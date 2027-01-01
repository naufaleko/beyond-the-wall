--!strict
--!native

local Workspace = game:GetService("Workspace")
local Types = require(script.Parent.Types)

type LegChain = Types.LegChain

local LegSolver = {}

LegSolver.RAY_ORIGIN_ABOVE_ROOT = 1.6
LegSolver.RAY_CAST_DIST = 7.2
LegSolver.RAY_FALLBACK_BELOW_ROOT = 2.6
LegSolver.TELEPORT_RESET_DIST = 6.0
local SUPPORT_TOLERANCE = 0.5

function LegSolver.buildFlatBasis(cf: CFrame): (Vector3, Vector3)
	local rightFlat = Vector3.new(cf.RightVector.X, 0.0, cf.RightVector.Z)
	rightFlat = if rightFlat.Magnitude > 0.01 then rightFlat.Unit else Vector3.xAxis
	local lookFlat = Vector3.new(cf.LookVector.X, 0.0, cf.LookVector.Z)
	lookFlat = if lookFlat.Magnitude > 0.01 then lookFlat.Unit else -Vector3.zAxis
	return rightFlat, lookFlat
end

function LegSolver.buildLegChain(character: Model, side: "Left" | "Right"): LegChain?
	local sideSign = if side == "Left" then -1 else 1
	local upperLeg = character:FindFirstChild(side .. "UpperLeg")
	local lowerLeg = character:FindFirstChild(side .. "LowerLeg")
	local foot = character:FindFirstChild(side .. "Foot")
	if
		not upperLeg
		or not upperLeg:IsA("BasePart")
		or not lowerLeg
		or not lowerLeg:IsA("BasePart")
		or not foot
		or not foot:IsA("BasePart")
	then
		return nil
	end

	local hipConstraint = upperLeg:FindFirstChild(side .. "Hip")
	local kneeConstraint = lowerLeg:FindFirstChild(side .. "Knee")
	local ankleConstraint = foot:FindFirstChild(side .. "Ankle")
	if
		not hipConstraint
		or not hipConstraint:IsA("AnimationConstraint")
		or not kneeConstraint
		or not kneeConstraint:IsA("AnimationConstraint")
		or not ankleConstraint
		or not ankleConstraint:IsA("AnimationConstraint")
	then
		return nil
	end

	local hipA0 = hipConstraint.Attachment0
	local hipA1 = hipConstraint.Attachment1
	local kneeA0 = kneeConstraint.Attachment0
	local kneeA1 = kneeConstraint.Attachment1
	local ankleA0 = ankleConstraint.Attachment0
	local ankleA1 = ankleConstraint.Attachment1
	if not hipA0 or not hipA1 or not kneeA0 or not kneeA1 or not ankleA0 or not ankleA1 then
		return nil
	end

	local thighLen = (kneeA0.Position - hipA1.Position).Magnitude
	local shinLen = (ankleA0.Position - kneeA1.Position).Magnitude
	local soleOffset = math.max(0.06, (foot.Size.Y * 0.5) + ankleA1.Position.Y)

	return {
		SideSign = sideSign,
		FootPart = foot,
		HipAttach0 = hipA0,
		HipAttach1 = hipA1,
		KneeAttach0 = kneeA0,
		KneeAttach1 = kneeA1,
		AnkleAttach0 = ankleA0,
		AnkleAttach1 = ankleA1,
		ThighLength = if thighLen > 0.05 then thighLen else 1.15,
		ShinLength = if shinLen > 0.05 then shinLen else 1.15,
		SoleOffset = soleOffset,
		PlantedPos = foot.Position,
		PlantedNormal = Vector3.yAxis,
		IsStepping = false,
		StepProgress = 0.0,
		StepDuration = 0.22,
		StepArcHeight = 0.36,
		StepStartPos = foot.Position,
		StepStartNormal = Vector3.yAxis,
		StepTargetPos = foot.Position,
		StepTargetNormal = Vector3.yAxis,
		Initialized = false,
		TerrainLockedXZ = Vector3.new(foot.Position.X, 0.0, foot.Position.Z),
		TerrainLockedHeading = -Vector3.zAxis,
		TerrainLockedPart = nil,
		TerrainLockedPartLocalPos = Vector3.zero,
		TerrainLockedPartLocalHeading = -Vector3.zAxis,
		TerrainIsLocked = false,
		TerrainLockAlpha = 0.0,
		TerrainIkAlpha = 0.0,
		SmoothedGroundY = nil,
	}
end

local draggedBodies: { Model } = {}
local draggedVersion = 0
local draggedScanAt = -1.0
local DRAGGED_SCAN_INTERVAL = 0.15

-- Every body currently being dragged. One scan is shared by all characters so each leg solver stays cheap.
local function getDraggedBodies(): ({ Model }, number)
	local now = os.clock()
	if now - draggedScanAt < DRAGGED_SCAN_INTERVAL then
		return draggedBodies, draggedVersion
	end
	draggedScanAt = now
	local found: { Model } = {}
	for _, child in workspace:GetChildren() do
		if child:IsA("Model") then
			local carriedBy = child:GetAttribute("SurvivalBeingCarriedBy")
			if typeof(carriedBy) == "string" and carriedBy ~= "" then
				table.insert(found, child)
			end
		end
	end
	local changed = #found ~= #draggedBodies
	for idx, body in found do
		changed = changed or draggedBodies[idx] ~= body
	end
	if changed then
		draggedBodies = found
		draggedVersion += 1
	end
	return draggedBodies, draggedVersion
end

-- Feet must never treat a dragged body as floor. Returns the version to pass back on the next call.
function LegSolver.filterDraggedBodies(rayParams: RaycastParams, character: Model, seenVersion: number): number
	local bodies, version = getDraggedBodies()
	if version == seenVersion then
		return seenVersion
	end
	local filters: { Instance } = { character }
	for _, body in bodies do
		if body ~= character then
			table.insert(filters, body)
		end
	end
	rayParams.FilterDescendantsInstances = filters
	return version
end

-- Faded or invisible parts are usually hitboxes, so prefer a visible floor below them.
-- They still count when the Humanoid itself is standing on them (supportY) or nothing else is there.
function LegSolver.raycastSolidFloor(
	origin: Vector3,
	maxDist: number,
	rayParams: RaycastParams,
	supportY: number?
): RaycastResult?
	local params = rayParams
	local fadedHit: RaycastResult? = nil
	for _ = 1, 4 do
		local hit = Workspace:Raycast(origin, Vector3.new(0.0, -maxDist, 0.0), params)
		if not hit then
			break
		end
		local inst = hit.Instance
		if inst == Workspace.Terrain or (inst.CanCollide and inst.Transparency < 0.8) then
			return hit
		end
		if inst.CanCollide then
			if supportY and math.abs(hit.Position.Y - supportY) <= SUPPORT_TOLERANCE then
				return hit
			end
			fadedHit = hit
		end
		-- Exclude the part instead of restarting below it: a ray that starts inside Terrain never hits it
		local nextParams = RaycastParams.new()
		nextParams.FilterType = Enum.RaycastFilterType.Exclude
		nextParams.FilterDescendantsInstances = params.FilterDescendantsInstances
		nextParams.IgnoreWater = params.IgnoreWater
		nextParams.RespectCanCollide = params.RespectCanCollide
		nextParams.CollisionGroup = params.CollisionGroup
		nextParams:AddToFilter(inst)
		params = nextParams
	end
	return fadedHit
end

function LegSolver.refreshLegMetrics(leg: LegChain): number
	local hipA1 = leg.HipAttach1
	local kneeA0 = leg.KneeAttach0
	local kneeA1 = leg.KneeAttach1
	local ankleA0 = leg.AnkleAttach0
	local ankleA1 = leg.AnkleAttach1
	local foot = leg.FootPart
	if hipA1.Parent and kneeA0.Parent and kneeA1.Parent and ankleA0.Parent and ankleA1.Parent and foot.Parent then
		local thighLen = (kneeA0.Position - hipA1.Position).Magnitude
		local shinLen = (ankleA0.Position - kneeA1.Position).Magnitude
		if thighLen > 0.05 then
			leg.ThighLength = thighLen
		end
		if shinLen > 0.05 then
			leg.ShinLength = shinLen
		end
		leg.SoleOffset = math.max(0.06, (foot.Size.Y * 0.5) + ankleA1.Position.Y)
	end
	return math.clamp((leg.ThighLength + leg.ShinLength) / 2.25, 0.45, 2.50)
end

function LegSolver.buildFootWorldRot(
	floorNormal: Vector3,
	facingLookFlat: Vector3,
	facingRightFlat: Vector3,
	sideSign: number,
	toeOutBias: number,
	fallbackRightWorld: Vector3
): CFrame
	local footUp = if floorNormal.Magnitude > 0.01 then floorNormal.Unit else Vector3.yAxis
	local rawLook = facingLookFlat + facingRightFlat * (sideSign * toeOutBias)
	local toedOutLook = if rawLook.Magnitude > 1e-4 then rawLook.Unit else -Vector3.zAxis
	local footRight = toedOutLook:Cross(footUp)
	if footRight.Magnitude <= 1e-4 then
		local orthoFallback = fallbackRightWorld - footUp * fallbackRightWorld:Dot(footUp)
		if orthoFallback.Magnitude > 1e-4 then
			footRight = orthoFallback.Unit
		else
			local axisRef = if math.abs(footUp.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
			footRight = (axisRef - footUp * axisRef:Dot(footUp)).Unit
		end
	else
		footRight = footRight.Unit
	end
	local footBack = footRight:Cross(footUp)
	return CFrame.fromMatrix(Vector3.zero, footRight, footUp, footBack)
end

local function computeLegOffsetGeometry(leg: LegChain): (CFrame, CFrame, Vector3, Vector3, number, number, number, number)
	local c1 = leg.HipAttach1.CFrame:Inverse() * leg.KneeAttach0.CFrame
	local c2 = leg.KneeAttach1.CFrame:Inverse() * leg.AnkleAttach0.CFrame
	local v1 = c1.Position
	local v1InKneeSpace = c1.Rotation:PointToObjectSpace(v1)
	local v2 = c2.Position

	local baseSq = (v1InKneeSpace.X + v2.X) * (v1InKneeSpace.X + v2.X)
		+ v1InKneeSpace.Y * v1InKneeSpace.Y
		+ v1InKneeSpace.Z * v1InKneeSpace.Z
		+ v2.Y * v2.Y
		+ v2.Z * v2.Z
	local coeffA = 2.0 * (v1InKneeSpace.Y * v2.Y + v1InKneeSpace.Z * v2.Z)
	local coeffB = 2.0 * (v1InKneeSpace.Z * v2.Y - v1InKneeSpace.Y * v2.Z)
	local amp = math.sqrt(coeffA * coeffA + coeffB * coeffB)
	return c1, c2, v1, v2, baseSq, coeffA, coeffB, amp
end

function LegSolver.computeLegMaxComfortSq(leg: LegChain): number
	local _, _, _, _, baseSq, _, _, amp = computeLegOffsetGeometry(leg)
	return math.max(0.08, baseSq + amp * 0.985)
end

-- Exact 3D attachment-offset-aware 2-bone solver so scaled/Rthro/Woman/Boy rigs blend with zero lateral knee pop
function LegSolver.solveTwoBoneLegExact(
	leg: LegChain,
	hipSocketWorldCF: CFrame,
	targetAnkleWorldPos: Vector3,
	floorNormal: Vector3,
	facingLookFlat: Vector3,
	facingRightFlat: Vector3,
	swingToePitch: number,
	poleLocalOverride: Vector3?,
	ankleLocalOverride: CFrame?,
	toeOutBias: number?
): (CFrame, CFrame, CFrame)
	local localTarget = hipSocketWorldCF:PointToObjectSpace(targetAnkleWorldPos)
	local rawDist = localTarget.Magnitude
	local targetUnit = if rawDist > 0.04 then localTarget / rawDist else Vector3.new(0.0, -1.0, 0.0)

	local c1, c2, v1, v2, baseSq, coeffA, coeffB, amp = computeLegOffsetGeometry(leg)
	local phi = math.atan2(coeffB, math.max(coeffA, 1e-4))

	local minSq = math.max(0.02, baseSq - amp * 0.985)
	local maxSq = math.max(minSq + 0.01, baseSq + amp * 0.998)
	-- Ease into full extension: the knee angle changes infinitely fast at the hard limit
	local maxDist = math.sqrt(maxSq)
	local softStart = maxDist * 0.98
	local softRange = maxDist - softStart
	local reach = if rawDist > softStart
		then softStart + softRange * (1.0 - math.exp(-(rawDist - softStart) / softRange))
		else rawDist
	local clampedSq = math.clamp(reach * reach, minSq, maxSq)
	local cosVal = math.clamp((clampedSq - baseSq) / math.max(amp, 1e-4), -0.995, 0.9995)
	local kneeAngle = math.clamp(phi - math.acos(cosVal), -2.55, -0.02)
	local kneeTransform = CFrame.Angles(kneeAngle, 0.0, 0.0)

	local ankleInHipOut = v1 + c1.Rotation:VectorToWorldSpace(kneeTransform:VectorToWorldSpace(v2))
	local outLen = ankleInHipOut.Magnitude
	local uOut = if outLen > 1e-4 then ankleInHipOut / outLen else Vector3.new(0.0, -1.0, 0.0)

	-- Project the knee hinge forward axis (-Z in KneeAttach0 space) perpendicular to uOut so lateral v1.X rigs never twist near full extension
	local kneeHingeFwd = c1.Rotation:VectorToWorldSpace(Vector3.new(0.0, 0.0, -1.0))
	local kneeFwdRef = kneeHingeFwd - uOut * kneeHingeFwd:Dot(uOut)
	if kneeFwdRef.Magnitude < 1e-4 then
		kneeFwdRef = Vector3.new(0.0, 0.0, -1.0) - uOut * (-uOut.Z)
	end
	local rOut = kneeFwdRef:Cross(uOut)
	rOut = if rOut.Magnitude > 1e-4 then rOut.Unit else Vector3.xAxis
	local frameOut = CFrame.fromMatrix(Vector3.zero, rOut, -uOut, rOut:Cross(-uOut))

	local poleDir = if poleLocalOverride and poleLocalOverride.Magnitude > 1e-4
		then poleLocalOverride.Unit
		else Vector3.new(leg.SideSign * 0.14, 0.0, -1.0).Unit
	local poleProj = poleDir - targetUnit * poleDir:Dot(targetUnit)
	local rTarget = poleProj:Cross(targetUnit)
	rTarget = if rTarget.Magnitude > 1e-4 then rTarget.Unit else Vector3.xAxis
	local frameTarget = CFrame.fromMatrix(Vector3.zero, rTarget, -targetUnit, rTarget:Cross(-targetUnit))

	local hipTransform = frameTarget * frameOut:Inverse()

	local ankleTransform: CFrame
	if ankleLocalOverride then
		ankleTransform = ankleLocalOverride
	else
		local ankleSocketWorldRot = (hipSocketWorldCF * hipTransform * c1 * kneeTransform * c2).Rotation
		local outBias = if typeof(toeOutBias) == "number" then toeOutBias else 0.12
		local desiredFootWorldRot = LegSolver.buildFootWorldRot(
			floorNormal,
			facingLookFlat,
			facingRightFlat,
			leg.SideSign,
			outBias,
			hipSocketWorldCF.RightVector
		)
		ankleTransform = ankleSocketWorldRot:Inverse()
			* desiredFootWorldRot
			* CFrame.Angles(swingToePitch, 0.0, 0.0)
			* leg.AnkleAttach1.CFrame.Rotation
	end

	return hipTransform, kneeTransform, ankleTransform
end

function LegSolver.sampleEnvironmentGround(
	rayParams: RaycastParams,
	xzPos: Vector3,
	rootY: number,
	fallbackY: number,
	legScale: number
): (Vector3, Vector3, boolean, BasePart?)
	local s = math.max(legScale, 0.5)
	local origin = Vector3.new(xzPos.X, rootY + LegSolver.RAY_ORIGIN_ABOVE_ROOT * s, xzPos.Z)
	local hit = LegSolver.raycastSolidFloor(origin, LegSolver.RAY_CAST_DIST * s, rayParams, fallbackY)
	if hit and hit.Instance.CanCollide and hit.Normal.Y >= 0.45 then
		local model = hit.Instance:FindFirstAncestorWhichIsA("Model")
		if not model or model:FindFirstChildOfClass("Humanoid") == nil then
			local supportPart: BasePart? = if not hit.Instance:IsA("Terrain") and hit.Instance:IsA("BasePart")
				then hit.Instance
				else nil
			return hit.Position, hit.Normal, true, supportPart
		end
	end
	return Vector3.new(xzPos.X, fallbackY, xzPos.Z), Vector3.yAxis, false, nil
end

function LegSolver.syncLockedPlatformAnchor(leg: LegChain, worldY: number, supportPart: BasePart?)
	leg.TerrainLockedPart = supportPart
	if supportPart then
		local cf = supportPart.CFrame
		leg.TerrainLockedPartLocalPos = cf:PointToObjectSpace(Vector3.new(leg.TerrainLockedXZ.X, worldY, leg.TerrainLockedXZ.Z))
		leg.TerrainLockedPartLocalHeading = cf:VectorToObjectSpace(leg.TerrainLockedHeading)
	end
end

return LegSolver
