--!strict
--!native

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local PerformanceConfig = require(Shared:WaitForChild("PerformanceConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local ProceduralArmIK = require(Shared:WaitForChild("ProceduralArmIK"))
local ProceduralFootIK = require(Shared:WaitForChild("ProceduralFootIK"))
local WeaponAnimations = require(Shared:WaitForChild("WeaponAnimations"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local ProceduralActionAnim = require(SurvivalShared:WaitForChild("ProceduralActionAnim"))
local ProceduralMeleeAnim = require(SurvivalShared:WaitForChild("ProceduralMeleeAnim"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local Types = require(script.Parent.Types)
local Helpers = require(script.Parent.Helpers)

type RagdollMode = Types.RagdollMode
type InternalState = Types.InternalState
type JointGroup = Types.JointGroup
type JointGroupTuning = Types.JointGroupTuning
type LimpSide = Types.LimpSide
type ControllerOwnerMode = Types.ControllerOwnerMode
type BetaFeatureSupport = Types.BetaFeatureSupport
type TrackedJoint = Types.TrackedJoint
type ActiveRagdollControllerImpl = Types.ActiveRagdollControllerImpl
type ActiveRagdollController = Types.ActiveRagdollController

local SURVIVAL_ATTR = Helpers.SURVIVAL_ATTR
local WAKEUP_FACE_UP_ATTR = Helpers.WAKEUP_FACE_UP_ATTR
local WAKEUP_ROLL_DIR_ATTR = Helpers.WAKEUP_ROLL_DIR_ATTR
local WAKEUP_DURATION_ATTR = Helpers.WAKEUP_DURATION_ATTR
local WAKEUP_YAW_ATTR = Helpers.WAKEUP_YAW_ATTR
local WAKEUP_SEQ_ATTR = Helpers.WAKEUP_SEQ_ATTR
local LEFT_ARM_PARTS = Helpers.LEFT_ARM_PARTS
local RIGHT_ARM_PARTS = Helpers.RIGHT_ARM_PARTS
local IS_CLIENT = Helpers.IS_CLIENT
local LIMP_CYCLE_ORDER = Helpers.LIMP_CYCLE_ORDER
local ALS_LOOP_CLIP_KEYS = Helpers.ALS_LOOP_CLIP_KEYS
local LOWER_BODY_ACTION_URL_SET = Helpers.LOWER_BODY_ACTION_URL_SET

local getClientPerfSpec = Helpers.getClientPerfSpec
local isClientRobloxShiftLocked = Helpers.isClientRobloxShiftLocked
local isTerminalScanTrack = Helpers.isTerminalScanTrack
local resolveStanceClipKey = Helpers.resolveStanceClipKey
local wrapAngleRad = Helpers.wrapAngleRad
local shortestAngleDelta = Helpers.shortestAngleDelta
local yawFromFlatVector = Helpers.yawFromFlatVector
local resolveJointLegSide = Helpers.resolveJointLegSide
local computeWorstPartHealthRatio = Helpers.computeWorstPartHealthRatio
local hasAnySeveredPart = Helpers.hasAnySeveredPart
local computeLegHealthInjury = Helpers.computeLegHealthInjury
local isPlayerSteering = Helpers.isPlayerSteering
local isFiniteNumber = Helpers.isFiniteNumber
local isFiniteVector = Helpers.isFiniteVector
local isSameCFrame = Helpers.isSameCFrame
local sampleOrganicWave = Helpers.sampleOrganicWave
local resolveJointPart = Helpers.resolveJointPart
local resolveJointGroup = Helpers.resolveJointGroup
local probeProperty = Helpers.probeProperty
local isArmJointOnSide = Helpers.isArmJointOnSide
local isTacticalDownedAction = Helpers.isTacticalDownedAction

return function(ActiveRagdollController: ActiveRagdollControllerImpl)
local function isValidEnvironmentSurface(result: RaycastResult?): boolean
	if not result then
		return false
	end
	local inst = result.Instance
	if not inst.CanCollide then
		return false
	end
	local model = inst:FindFirstAncestorWhichIsA("Model")
	if model and model:FindFirstChildOfClass("Humanoid") ~= nil then
		return false
	end
	return true
end

function ActiveRagdollController:_updateObserverLod(dt: number): boolean
	if self.OwnerMode ~= "Observer" or not IS_CLIENT then
		return false
	end

	local cfg = RagdollConfig.Euphoria
	local perfSpec = getClientPerfSpec()
	self.ObserverLodTimer -= dt
	if self.ObserverLodTimer <= 0.0 or self.ObserverLastCamDist < 0.0 then
		self.ObserverLodTimer = cfg.ObserverLodCheckInterval
		local camera = Workspace.CurrentCamera
		local rootPart = self.RootPart
		if camera and rootPart and rootPart.Parent then
			local dist = (camera.CFrame.Position - rootPart.Position).Magnitude
			self.ObserverLastCamDist = dist
			local shouldSleep = dist > perfSpec.ObserverSleepDist
			if shouldSleep and not self.ObserverLodSleeping then
				self.ObserverLodSleeping = true
				self.ObserverHalfRateAccumDt = 0.0
				self:_stopBlenderWorldLoopTrack(0.0)
				self:_setCarveCleaverPropActive(false)
				self:_setEquippedToolHidden(false)
				self:_clearProceduralTransforms()
			elseif not shouldSleep and self.ObserverLodSleeping then
				self.ObserverLodSleeping = false
			end
		end
	end

	if self.ObserverLodSleeping then
		return true
	end

	-- 30 Hz interleaving for mid-range ActiveWalk observers while holding cached procedural offsets against 60 Hz Animator overwrites
	if
		self.InternalState == "ActiveWalk"
		and not self.IsCrawling
		and not self.FinisherActive
		and not (self.IsActiveWalkLimpTuned and self.EffectiveLimpSide ~= "None")
		and self.ObserverLastCamDist > perfSpec.ObserverHalfRateDist
		and ((Helpers.getObserverLodFrameCounter() + self.ObserverLodBucket) % 2 ~= 0)
	then
		self.ObserverHalfRateAccumDt += dt
		for joint in self.BulletTouchedJoints do
			local constraint = joint.Constraint
			if constraint.Parent then
				if joint.WasAbsoluteOverride then
					constraint.Transform = joint.LastAppliedOffset
					joint.LastWrittenTransform = joint.LastAppliedOffset
				else
					local baseCF = self:_readJointBaseTransform(joint)
					local finalCF = baseCF * joint.LastAppliedOffset
					constraint.Transform = finalCF
					joint.LastWrittenTransform = finalCF
				end
			end
		end
		return true
	end

	return false
end

function ActiveRagdollController:_stepCatchFallAndAirborne(dt: number, runProbe: boolean)
	local cfg = RagdollConfig.Euphoria
	local suppressed = self.HitReaction ~= nil and self.HitReaction:IsSuppressedForCatchFall()
	if self.InternalState ~= "FullRagdoll" or suppressed then
		self.CatchFallActive = false
		self.CatchFallBlend = 0.0
		self.CatchFallHasImpact = false
		self.CatchFallTouchedTorques = false
		return
	end

	local rootPart = self.RootPart
	if not rootPart or not rootPart.Parent then
		return
	end

	local vel = rootPart.AssemblyLinearVelocity
	local speed = vel.Magnitude
	local torsoRef = self.UpperTorso or rootPart

	if runProbe then
		if speed >= cfg.CatchFallMinSpeed and vel.Y <= -6.0 then
			local predDir = (vel.Unit * 0.35 + Vector3.new(0.0, -1.0, 0.0)).Unit
			local impactProbe = Workspace:Raycast(rootPart.Position, predDir * cfg.CatchFallGroundProbeDist, self.FloorRayParams)
			if isValidEnvironmentSurface(impactProbe) then
				local res = impactProbe :: RaycastResult
				self.CatchFallHasImpact = true
				self.CatchFallTargetPos = res.Position
				self.CatchFallTargetNormal = res.Normal
			else
				self.CatchFallHasImpact = false
			end
		else
			self.CatchFallHasImpact = false
		end
	end

	-- Only brace gently with hands when tumbling face-forward toward a fast surface impact
	local facingImpact = speed > 1.0 and torsoRef.CFrame.LookVector:Dot(vel / speed) > 0.32
	local wantsBrace = self.CatchFallHasImpact
		and vel.Y <= -6.0
		and speed >= cfg.CatchFallMinSpeed
		and facingImpact

	self.CatchFallActive = wantsBrace

	local rate = if wantsBrace then 9.0 else 6.0
	local targetBlend = if wantsBrace then 1.0 else 0.0
	self.CatchFallBlend += (targetBlend - self.CatchFallBlend) * (1.0 - math.exp(-rate * dt))

	if self.CatchFallBlend <= 0.01 then
		self.CatchFallBlend = 0.0
		if self.CatchFallTouchedTorques then
			self.CatchFallTouchedTorques = false
			if self.InternalState == "FullRagdoll" then
				local corePreset = RagdollConfig.Presets.FullRagdoll.Core
				local upperPreset = RagdollConfig.Presets.FullRagdoll.UpperLimbs
				for _, joint in self.Joints do
					if joint.Group == "Core" then
						self:_writeConstraintTuning(joint, false, corePreset.MaxTorque, corePreset.MaxForce, corePreset.AngularStrength, corePreset.AngularDamping, corePreset.LinearStrength, corePreset.LinearDamping)
					elseif joint.Group == "UpperLimbs" then
						self:_writeConstraintTuning(joint, false, upperPreset.MaxTorque, upperPreset.MaxForce, upperPreset.AngularStrength, upperPreset.AngularDamping, upperPreset.LinearStrength, upperPreset.LinearDamping)
					end
				end
			end
		end
		return
	end

	local blend = self.CatchFallBlend
	self.CatchFallTouchedTorques = true

	local leftBusy, rightBusy = false, self.Character:FindFirstChildOfClass("Tool") ~= nil
	if self.HitReaction then
		leftBusy, rightBusy = self.HitReaction:GetBusyArms()
	end
	local useLeftArm = not leftBusy
	local useRightArm = not rightBusy

	for _, joint in self.Joints do
		if joint.Group == "Core" then
			self:_writeConstraintTuning(joint, false, 28 + 14 * blend, 10000, 16 + 12 * blend, 10 + 4 * blend, 10000, 350)
		elseif joint.Group == "UpperLimbs" then
			local isLeft = isArmJointOnSide(joint.Constraint.Name, -1)
			local isRight = isArmJointOnSide(joint.Constraint.Name, 1)
			if (isLeft and useLeftArm) or (isRight and useRightArm) then
				self:_writeConstraintTuning(joint, false, 12 + 36 * blend, 6000, 8 + 26 * blend, 6 + 6 * blend, 6000, 200)
			end
		end
	end

	local joints = self.JointsByName
	self.MotionClock += dt
	self:_blendOverlayAbsolute(joints.Neck, CFrame.Angles(-0.24 * blend, 0.0, 0.0), blend)

	local armIK = self.ArmIK
	if not armIK and self.Character.Parent then
		armIK = ProceduralArmIK.new(self.Character)
		self.ArmIK = armIK
	end

	if armIK and self.CatchFallHasImpact then
		local normal = if self.CatchFallTargetNormal.Magnitude > 0.05 then self.CatchFallTargetNormal.Unit else Vector3.yAxis
		local rawRight = torsoRef.CFrame.RightVector
		local tangentRight = rawRight - normal * rawRight:Dot(normal)
		local spreadDir = if tangentRight.Magnitude > 0.05 then tangentRight.Unit else Vector3.xAxis
		local shiver = math.sin(self.MotionClock * 18.0) * 0.018
		local armBlend = blend * 0.72

		if useLeftArm then
			local lSh, lEl, lWr = armIK:SolveWorldReach(-1, self.CatchFallTargetPos - spreadDir * 0.56, normal, shiver, -0.78)
			if lSh and lEl and lWr then
				self:_blendOverlayAbsolute(joints.LeftShoulder, lSh, armBlend)
				self:_blendOverlayAbsolute(joints.LeftElbow, lEl, armBlend)
				self:_blendOverlayAbsolute(joints.LeftWrist, lWr, armBlend)
			end
		end
		if useRightArm then
			local rSh, rEl, rWr = armIK:SolveWorldReach(1, self.CatchFallTargetPos + spreadDir * 0.56, normal, -shiver, -0.78)
			if rSh and rEl and rWr then
				self:_blendOverlayAbsolute(joints.RightShoulder, rSh, armBlend)
				self:_blendOverlayAbsolute(joints.RightElbow, rEl, armBlend)
				self:_blendOverlayAbsolute(joints.RightWrist, rWr, armBlend)
			end
		end
	end
end

function ActiveRagdollController:_stepWallBrace(dt: number, runProbe: boolean)
	local cfg = RagdollConfig.Euphoria
	local state = self.InternalState
	local isBleeding = false
	if self.HitReaction then
		local _, bleed = self.HitReaction:GetVitalityState()
		isBleeding = bleed
	end
	local wantsCheck = not self.IsCrawling
		and (
			state == "Stumble"
			or (state == "ActiveWalk" and (self.IsActiveWalkLimpTuned or isBleeding))
		)

	local upperTorso = self.UpperTorso
	local rootPart = self.RootPart
	if not wantsCheck or not upperTorso or not upperTorso.Parent or not rootPart or not rootPart.Parent then
		self.WallBraceActive = false
		self.WallBracePart = nil
		self.WallBraceSide = 0
		self.WallBraceBlend = 0.0
		return
	end

	local leftBusy, rightBusy = false, self.Character:FindFirstChildOfClass("Tool") ~= nil
	if self.HitReaction then
		leftBusy, rightBusy = self.HitReaction:GetBusyArms()
	end

	if runProbe then
		if self.WallBraceActive then
			local side = self.WallBraceSide
			local sideBusy = (side == -1 and leftBusy) or (side == 1 and rightBusy)
			local wallPart = self.WallBracePart
			local dist = (upperTorso.Position - self.WallBraceWorldPos).Magnitude
			local toWall = self.WallBraceWorldPos - upperTorso.Position
			local onSameSide = toWall:Dot(upperTorso.CFrame.RightVector * side) > -0.2
			if sideBusy or not wallPart or not wallPart.Parent or dist > cfg.WallDetachDistance or not onSameSide then
				self.WallBraceActive = false
				self.WallBracePart = nil
			end
		end

		if not self.WallBraceActive then
			local probeOrigin = upperTorso.Position + Vector3.new(0.0, 0.15, 0.0)
			local torsoRight = upperTorso.CFrame.RightVector
			local torsoLook = upperTorso.CFrame.LookVector
			local bestSide = 0
			local bestScore = math.huge
			local bestResult: RaycastResult? = nil

			for _, side in { -1, 1 } do
				local isBusy = (side == -1 and leftBusy) or (side == 1 and rightBusy)
				if not isBusy then
					local probeDir = (torsoRight * (side * 0.90) + torsoLook * 0.44).Unit
					local res = Workspace:Raycast(probeOrigin, probeDir * cfg.WallProbeDistance, self.FloorRayParams)
					if isValidEnvironmentSurface(res) then
						local hit = res :: RaycastResult
						if math.abs(hit.Normal.Y) < 0.45 then
							-- Prefer the wall the torso is leaning toward
							local leanBias = math.max(0.0, self.SpringRollPos * side) * 0.65
							local score = hit.Distance - leanBias
							if score < bestScore then
								bestScore = score
								bestSide = side
								bestResult = hit
							end
						end
					end
				end
			end

			if bestResult and bestSide ~= 0 then
				local hit = bestResult :: RaycastResult
				self.WallBraceActive = true
				self.WallBraceSide = bestSide
				self.WallBraceWorldPos = hit.Position
				self.WallBraceWorldNormal = hit.Normal
				self.WallBracePart = hit.Instance
			end
		end
	end

	local blendRate = if self.WallBraceActive then 10.0 else 7.0
	local targetBlend = if self.WallBraceActive then 1.0 else 0.0
	self.WallBraceBlend += (targetBlend - self.WallBraceBlend) * (1.0 - math.exp(-blendRate * dt))

	if self.WallBraceBlend <= 0.01 then
		self.WallBraceBlend = 0.0
		if self.WallBraceSide ~= 0 then
			local prevSide = self.WallBraceSide
			self.WallBraceSide = 0
			if state == "Stumble" then
				for _, joint in self.Joints do
					if joint.Group == "UpperLimbs" and isArmJointOnSide(joint.Constraint.Name, prevSide) then
						local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
							self:_resolveJointParams(self.CurrentMode, joint)
						self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
					end
				end
			end
		end
		return
	end

	local armIK = self.ArmIK
	if not armIK and self.Character.Parent then
		armIK = ProceduralArmIK.new(self.Character)
		self.ArmIK = armIK
	end

	local side = self.WallBraceSide
	if armIK and side ~= 0 then
		local tremor = math.sin(self.MotionClock * 18.0) * 0.018 * self.WallBraceBlend
		local shCF, elCF, wrCF = armIK:SolveWorldReach(side, self.WallBraceWorldPos, self.WallBraceWorldNormal, tremor, -0.82)
		local joints = self.JointsByName
		if shCF and elCF and wrCF then
			if side == -1 then
				self:_blendOverlayAbsolute(joints.LeftShoulder, shCF, self.WallBraceBlend)
				self:_blendOverlayAbsolute(joints.LeftElbow, elCF, self.WallBraceBlend)
				self:_blendOverlayAbsolute(joints.LeftWrist, wrCF, self.WallBraceBlend)
			else
				self:_blendOverlayAbsolute(joints.RightShoulder, shCF, self.WallBraceBlend)
				self:_blendOverlayAbsolute(joints.RightElbow, elCF, self.WallBraceBlend)
				self:_blendOverlayAbsolute(joints.RightWrist, wrCF, self.WallBraceBlend)
			end
		end

		if state == "Stumble" then
			local upperPreset = RagdollConfig.Presets.Stumble.UpperLimbs
			local wallAngStr = if self.BetaSupport.AngularStrength then 0.78 else 230
			local wallAngDamp = if self.BetaSupport.AngularDamping then 0.90 else 32
			for _, joint in self.Joints do
				if joint.Group == "UpperLimbs" and isArmJointOnSide(joint.Constraint.Name, side) then
					self:_writeConstraintTuning(
						joint,
						false,
						310,
						upperPreset.MaxForce,
						wallAngStr,
						wallAngDamp,
						upperPreset.LinearStrength,
						upperPreset.LinearDamping
					)
				end
			end
		end

		-- Apply gentle wall push-off stabilization when leaning or drifting into the braced surface
		if self.IsLocalOwner and self.WallBraceActive and self.WallBraceBlend > 0.35 then
			local flatNormal = Vector3.new(self.WallBraceWorldNormal.X, 0.0, self.WallBraceWorldNormal.Z)
			if flatNormal.Magnitude > 0.05 then
				local normUnit = flatNormal.Unit
				local intoWallSpeed = -rootPart.AssemblyLinearVelocity:Dot(normUnit)
				if intoWallSpeed > 0.2 then
					local pushImpulse = normUnit * (rootPart.AssemblyMass * cfg.WallPushStrength * math.min(dt, 0.05))
					rootPart:ApplyImpulse(pushImpulse)
				end
				if (self.SpringRollVel * side) > 0.0 then
					self.SpringRollVel *= math.exp(-7.5 * math.min(dt, 0.05))
				end
			end
		end
	end
end

function ActiveRagdollController:_clearProceduralTransforms()
	for _, joint in self.Joints do
		local constraint = joint.Constraint
		if constraint.Parent and joint.LastWrittenTransform then
			if joint.WasAbsoluteOverride then
				constraint.Transform = CFrame.identity
			elseif isSameCFrame(constraint.Transform, joint.LastWrittenTransform) then
				constraint.Transform = constraint.Transform * joint.LastAppliedOffset:Inverse()
			end
		end
		joint.LastAppliedOffset = CFrame.identity
		joint.LastWrittenTransform = nil
		joint.WasAbsoluteOverride = false
		joint.LastStepFrameId = 0
	end
	table.clear(self.BulletTouchedJoints)
end

function ActiveRagdollController:_isIntentionalSteering(planarSpeed: number): boolean
	if self.OwnerMode == "LocalPlayer" then
		return isPlayerSteering()
	elseif self.OwnerMode == "ServerNPC" then
		local hum = self.Humanoid
		return (not self.IsCatchStepping) and hum ~= nil and hum.MoveDirection.Magnitude > 0.08
	else
		return planarSpeed > 0.45
	end
end

function ActiveRagdollController:_isCharacterGrounded(): boolean
	local humanoid = self.Humanoid
	if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
		return true
	end
	if self.IsLocalOwner then
		return false
	end

	-- Non-owner Observers may not receive FloorMaterial cleanly for server-owned NPCs; verify via short floor raycast
	local rootPart = self.RootPart
	if not rootPart or not rootPart.Parent then
		return false
	end
	if math.abs(rootPart.AssemblyLinearVelocity.Y) > 6.5 then
		return false
	end
	local hipHeight = if humanoid then math.max(humanoid.HipHeight, 0.45) else 2.0
	local probeDist = hipHeight + (rootPart.Size.Y * 0.5) + 1.35
	local hit = Workspace:Raycast(rootPart.Position, Vector3.new(0.0, -probeDist, 0.0), self.FloorRayParams)
	return hit ~= nil
end

function ActiveRagdollController:_updateLocomotionTelemetry(dt: number)
	local rootPart = self.RootPart
	if not rootPart or not rootPart.Parent then
		return
	end

	local safeDt = math.max(dt, 1.0 / 240.0)
	local worldVel = rootPart.AssemblyLinearVelocity
	local flatVel = Vector3.new(worldVel.X, 0.0, worldVel.Z)
	local localVel = rootPart.CFrame:VectorToObjectSpace(flatVel)
	local rawAccel = (localVel - self.PrevLocalVel) / safeDt
	self.PrevLocalVel = localVel

	local smoothAlpha = 1.0 - math.exp(-RagdollConfig.WalkMotion.SmoothingRate * dt)
	self.SmoothedLocalVel = self.SmoothedLocalVel:Lerp(localVel, smoothAlpha)
	self.SmoothedLocalAccel = self.SmoothedLocalAccel:Lerp(rawAccel, smoothAlpha)

	local yawRate = rootPart.AssemblyAngularVelocity.Y
	self.SmoothedYawRate += (yawRate - self.SmoothedYawRate) * smoothAlpha
end

function ActiveRagdollController:_sampleFloorSlope(): (number, Vector3)
	local rootPart = self.RootPart
	if not rootPart or not rootPart.Parent then
		return 0.0, Vector3.zero
	end

	local result = Workspace:Raycast(rootPart.Position, Vector3.new(0.0, -6.5, 0.0), self.FloorRayParams)
	if not result then
		return 0.0, Vector3.zero
	end

	local normal = result.Normal
	local upDot = math.clamp(normal:Dot(Vector3.yAxis), -1.0, 1.0)
	local slopeAngleDeg = math.deg(math.acos(upDot))

	local downhillFlat = Vector3.new(normal.X, 0.0, normal.Z)
	if downhillFlat.Magnitude > 0.01 then
		return slopeAngleDeg, downhillFlat.Unit
	end

	return slopeAngleDeg, Vector3.zero
end

function ActiveRagdollController:_applySlopeGravityAndLean(
	dt: number,
	isGrounded: boolean,
	slopePullScale: number
): (number, Vector3, number, number)
	local slopeCfg = RagdollConfig.SlopePhysics
	local rootPart = self.RootPart
	if not slopeCfg.Enabled or not isGrounded or not rootPart or not rootPart.Parent then
		return 0.0, Vector3.zero, 0.0, 0.0
	end

	local slopeAngleDeg, downhillDir = self:_sampleFloorSlope()
	if slopeAngleDeg < slopeCfg.MinSlopeAngleDeg or downhillDir.Magnitude <= 0.01 then
		return slopeAngleDeg, downhillDir, 0.0, 0.0
	end

	local slopeRad = math.rad(slopeAngleDeg)
	if self.IsLocalOwner then
		local gravityPull = downhillDir * (math.sin(slopeRad) * slopeCfg.DownhillPullStrength * slopePullScale * rootPart.AssemblyMass * dt)
		rootPart:ApplyImpulse(gravityPull)
	end

	-- Project downhill direction into local space (+Z = backward downhill -> +X backward pitch; +X = right -> -Z right roll)
	local localDownhill = rootPart.CFrame:VectorToObjectSpace(downhillDir)
	local slopeLeanPitch = math.clamp(localDownhill.Z * slopeRad * slopeCfg.SlopeLeanGain * slopePullScale, -0.55, 0.55)
	local slopeLeanRoll = math.clamp(-localDownhill.X * slopeRad * slopeCfg.SlopeLeanGain * slopePullScale, -0.55, 0.55)
	return slopeAngleDeg, downhillDir, slopeLeanPitch, slopeLeanRoll
end

function ActiveRagdollController:_stepEuphoriaCatchAndDrift(
	dt: number,
	isGrounded: boolean,
	isMoving: boolean,
	playerSteering: boolean,
	slopeAngleDeg: number,
	downhillDir: Vector3,
	targetTorsoRoll: number,
	targetTorsoPitch: number,
	swayRollForDrift: number,
	driftStrength: number,
	brakingMinSpeed: number,
	enableIdleStagger: boolean
): number?
	if not self.IsLocalOwner then
		return nil
	end

	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return nil
	end

	-- Apply lateral weave/miring impulse while actively steering on solid ground
	if playerSteering and isMoving and isGrounded and driftStrength > 0.0 then
		local driftImpulse = rootPart.CFrame.RightVector * (-swayRollForDrift * driftStrength * rootPart.AssemblyMass * dt)
		rootPart:ApplyImpulse(driftImpulse)
	end

	local function restoreAutoRotateIfAllowed()
		local externalOwner = self.DuelLocked
			or self.Character:GetAttribute(SURVIVAL_ATTR.DuelLockedOn) == true
			or self.WasHoldingFirearm
			or self.WeaponAimPitch ~= nil
			or self.AlsOwnsAutoRotate
		if not externalOwner then
			humanoid.AutoRotate = self.OriginalAutoRotate
		end
	end

	local bal = RagdollConfig.ActiveBalance
	local slopeCfg = RagdollConfig.SlopePhysics
	if not bal.Enabled or not isGrounded then
		if self.IsCatchStepping then
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			restoreAutoRotateIfAllowed()
			humanoid:Move(Vector3.zero, false)
		end
		return nil
	end

	if playerSteering then
		self.WasPlayerSteering = true
		if self.IsCatchStepping then
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			restoreAutoRotateIfAllowed()
		end
		return nil
	end

	local vel = rootPart.AssemblyLinearVelocity
	local velXZ = Vector3.new(vel.X, 0.0, vel.Z)
	local velSpeed = velXZ.Magnitude
	local leftFoot = self.LeftFoot
	local rightFoot = self.RightFoot
	local footMid = if leftFoot and leftFoot.Parent and rightFoot and rightFoot.Parent
		then (leftFoot.Position + rightFoot.Position) * 0.5
		else rootPart.Position - Vector3.new(0.0, 2.5, 0.0)

	local com = rootPart.AssemblyCenterOfMass
	local captureOffset = Vector3.new(
		(com.X - footMid.X) + vel.X * bal.CaptureVelocityWeight,
		0.0,
		(com.Z - footMid.Z) + vel.Z * bal.CaptureVelocityWeight
	)
	local captureDist = captureOffset.Magnitude
	local onSteepSlope = slopeCfg.Enabled
		and slopeAngleDeg >= slopeCfg.SlopeStepThresholdDeg
		and downhillDir.Magnitude > 0.01

	if onSteepSlope then
		self.CatchStepDir = downhillDir
		self.CatchStepDuration = 0.45
		self.CatchStepHoldTimer = 0.25
		self.CatchStepSpeed = math.clamp(slopeAngleDeg * 0.34, 4.5, 11.5)
		self.IsCatchStepping = true
		humanoid.AutoRotate = false
	elseif self.WasPlayerSteering and velSpeed >= brakingMinSpeed then
		-- Braking overshoot steps right after stopping momentum while unstable
		local scatter = (math.random() * 2.0 - 1.0) * 0.32
		local c = math.cos(scatter)
		local s = math.sin(scatter)
		local dir = velXZ.Unit
		self.CatchStepDir = Vector3.new(dir.X * c - dir.Z * s, 0.0, dir.X * s + dir.Z * c).Unit
		self.CatchStepDuration = bal.BrakingOvershootDuration
		self.CatchStepHoldTimer = bal.BrakingOvershootDuration
		self.CatchStepSpeed = math.clamp(velSpeed * 0.72, 3.8, 9.5)
		self.CatchStepCooldown = bal.BalanceStepCooldownMin
		self.IsCatchStepping = true
		humanoid.AutoRotate = false
	end
	self.WasPlayerSteering = false

	if self.IsCatchStepping then
		self.CatchStepHoldTimer -= dt
		local prog = math.clamp(1.0 - self.CatchStepHoldTimer / math.max(self.CatchStepDuration, 0.05), 0.0, 1.0)
		local envelope = if onSteepSlope then 1.0 else (0.42 + 0.58 * math.sin(prog * math.pi))
		local catchSpeed = math.max(2.6, self.CatchStepSpeed * envelope)
		humanoid.AutoRotate = false

		-- Hard timeout prevents CatchStep from trapping rotation/movement when captureDist stays above stop threshold.
		if not onSteepSlope and self.CatchStepHoldTimer <= 0.0 and (captureDist <= bal.CatchStepStopStuds or self.CatchStepHoldTimer <= -0.22) then
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			restoreAutoRotateIfAllowed()
			humanoid:Move(Vector3.zero, false)
		end
		return catchSpeed
	end

	self.CatchStepCooldown = math.max(0.0, self.CatchStepCooldown - dt)
	local isHoldingAim = self.WasHoldingFirearm or self.WeaponAimPitch ~= nil
	local painUntilAttr = self.Character:GetAttribute(SURVIVAL_ATTR.PainStumbleUntil)
	local inNpcPainPause = self.OwnerMode == "ServerNPC"
		and typeof(painUntilAttr) == "number"
		and Workspace:GetServerTimeNow() < painUntilAttr

	if captureDist >= bal.CatchStepStartStuds then
		self.CatchStepDir = captureOffset.Unit
		self.CatchStepDuration = bal.CatchStepMinHold + 0.15
		self.CatchStepHoldTimer = self.CatchStepDuration
		self.CatchStepSpeed = bal.BalanceStepSpeed * 1.25
		self.CatchStepCooldown = bal.BalanceStepCooldownMin
		self.IsCatchStepping = true
		humanoid.AutoRotate = false
	elseif enableIdleStagger and not isHoldingAim and not inNpcPainPause and self.CatchStepCooldown <= 0.0 and self.PostRecoveryGraceTimer <= 0.8 then
		local rightFlat = Vector3.new(rootPart.CFrame.RightVector.X, 0.0, rootPart.CFrame.RightVector.Z)
		local lookFlat = Vector3.new(rootPart.CFrame.LookVector.X, 0.0, rootPart.CFrame.LookVector.Z)
		if rightFlat.Magnitude > 0.01 and lookFlat.Magnitude > 0.01 then
			rightFlat = rightFlat.Unit
			lookFlat = lookFlat.Unit
			local leanDirXZ = (-rightFlat * targetTorsoRoll) + (-lookFlat * targetTorsoPitch)
			if leanDirXZ.Magnitude >= bal.IdleStepLeanThresholdRad then
				self.CatchStepDir = leanDirXZ.Unit
				local dur = bal.BalanceStepDurationMin
					+ math.random() * (bal.BalanceStepDurationMax - bal.BalanceStepDurationMin)
				self.CatchStepDuration = dur
				self.CatchStepHoldTimer = dur
				self.CatchStepSpeed = bal.BalanceStepSpeed * (0.85 + 0.35 * math.random())
				self.CatchStepCooldown = bal.BalanceStepCooldownMin
					+ math.random() * (bal.BalanceStepCooldownMax - bal.BalanceStepCooldownMin)
				self.IsCatchStepping = true
				humanoid.AutoRotate = false
			end
		end
	end

	return nil
end

function ActiveRagdollController:_stepActiveWalkMotion(dt: number)
	local cfg = RagdollConfig.WalkMotion
	if not cfg.Enabled or not self.IsLocalOwner then
		return
	end

	local humanoid = self.Humanoid
	local isSteering = humanoid ~= nil and humanoid.MoveDirection.Magnitude >= 0.05
	local forwardSpeed = -self.SmoothedLocalVel.Z
	local speedRatio = math.clamp(forwardSpeed / math.max(self.OriginalWalkSpeed, 1.0), -0.4, 1.15)
	local forwardAccel = -self.SmoothedLocalAccel.Z

	local targetPitch = 0.0
	local targetBank = 0.0
	-- Monotonic settle straight to 0 when player stops moving (zero backward whiplash / spring bounce)
	if isSteering then
		targetPitch = math.clamp(
			-(speedRatio * cfg.ForwardLeanRad) - (forwardAccel * cfg.AccelPitchGain),
			-0.12,
			0.04
		)
		targetBank = math.clamp(self.SmoothedYawRate * math.abs(speedRatio) * cfg.TurnBankRad, -0.14, 0.14)
	end

	-- Leave Root/Waist/Neck Transform untouched whenever Blender Animator tracks or AlsController own the rig
	if
		(self.BlenderActiveTrack ~= nil and self.BlenderActiveTrack.IsPlaying)
		or (self.BlenderWorldLoopTrack ~= nil and self.BlenderWorldLoopTrack.IsPlaying)
		or (self.BlenderOverlayTrack ~= nil and self.BlenderOverlayTrack.IsPlaying)
		or self.BlenderStanceMode ~= "None"
		or RagdollConfig.AlsLocomotion.Enabled
		or self.Character:GetAttribute("ALSStance") ~= nil
	then
		self.SmoothedPitch = 0.0
		self.SmoothedBank = 0.0
		local joints = self.JointsByName
		for _, j in { joints.Root, joints.Waist, joints.Neck } do
			if j then
				j.LastAppliedOffset = CFrame.identity
				j.LastWrittenTransform = nil
				j.WasAbsoluteOverride = false
			end
		end
		return
	elseif self.WasHoldingMeleeBlade then
		targetPitch = 0.0
		targetBank *= 0.35
	end

	if humanoid and humanoid.FloorMaterial == Enum.Material.Air then
		targetPitch *= 0.35
		targetBank *= 0.35
	end

	local settleRate = if isSteering then cfg.SmoothingRate else 12.0
	local alpha = 1.0 - math.exp(-settleRate * dt)
	self.SmoothedPitch += (targetPitch - self.SmoothedPitch) * alpha
	self.SmoothedBank += (targetBank - self.SmoothedBank) * alpha
	if not isSteering and math.abs(self.SmoothedPitch) < 0.0015 then
		self.SmoothedPitch = 0.0
	end
	if not isSteering and math.abs(self.SmoothedBank) < 0.0015 then
		self.SmoothedBank = 0.0
	end

	local joints = self.JointsByName
	self:_applyTransformOffset(joints.Root, CFrame.Angles(self.SmoothedPitch * 0.35, 0, self.SmoothedBank * 0.55))
	self:_applyTransformOffset(joints.Waist, CFrame.Angles(self.SmoothedPitch * 0.65, 0, self.SmoothedBank * 0.45))
	self:_applyTransformOffset(joints.Neck, CFrame.Angles(-self.SmoothedPitch * 0.45, 0, -self.SmoothedBank * 0.55))
end

end
