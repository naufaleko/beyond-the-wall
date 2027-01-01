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
local StumbleBalance = require(script.Parent.StumbleBalance)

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
local quintic01 = Helpers.quintic01

return function(ActiveRagdollController: ActiveRagdollControllerImpl)
function ActiveRagdollController:_applyImmediatePreset(mode: RagdollMode)
	local preset = RagdollConfig.Presets[mode]
	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	self.IsActiveWalkLimpTuned = false
	self:_setCrawlState(false)

	if mode ~= "FullRagdoll" then
		self:_exitSoftLimitRagdoll()
	end

	if mode ~= "ActiveWalk" or RagdollConfig.SoftRootSwayEnabled then
		self:_ensureRootNoCollision()
	end

	local isDeadOrDying = self.Character:GetAttribute(LimbConfig.IsDeadAttribute) == true
		or self.Character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
	self.WasShieldBreakUpperTuned = false

	if mode == "FullRagdoll" then
		if isDeadOrDying then
			table.clear(self.BulletTouchedJoints)
			for _, joint in self.Joints do
				joint.LastAppliedOffset = CFrame.identity
				joint.LastWrittenTransform = nil
				joint.WasAbsoluteOverride = false
			end
		else
			self:_clearProceduralTransforms()
		end
	elseif mode == "Stumble" then
		if not self.FootIK and rootPart and self.LowerTorso then
			self.FootIK = ProceduralFootIK.new(self.Character, rootPart, self.LowerTorso)
		end
		if not self.UpperTorso then
			local ut = self.Character:FindFirstChild("UpperTorso")
			self.UpperTorso = if ut and ut:IsA("BasePart") then ut else nil
		end
		if not self.LeftFoot then
			local lf = self.Character:FindFirstChild("LeftFoot")
			self.LeftFoot = if lf and lf:IsA("BasePart") then lf else nil
		end
		if not self.RightFoot then
			local rf = self.Character:FindFirstChild("RightFoot")
			self.RightFoot = if rf and rf:IsA("BasePart") then rf else nil
		end
		if self.FootIK then
			self.FootIK:Reset()
		end
		self.SpringRollPos = 0.0
		self.SpringRollVel = 0.0
		self.SpringPitchPos = 0.0
		self.SpringPitchVel = 0.0
		self.PainLevel = 0.0
		self.FatigueLevel = 0.0
		self.BuckleTimer = 0.0
		self.BreathPhase = 0.0
		self.Balance = StumbleBalance.NewState()
		self.StumbleIntent = Vector3.zero
		self.WindmillPhase = math.random() * math.pi * 2.0
		if rootPart and rootPart.Parent then
			-- Momentum carries over: a runner who loses footing keeps falling forward
			StumbleBalance.Push(self.Balance, rootPart.AssemblyLinearVelocity * (0.40 / self:_getAvatarLegScale()))
		end
		if os.clock() <= self.PendingStumbleKickUntil then
			StumbleBalance.Push(self.Balance, self.PendingStumblePush)
			self.SpringRollVel = math.clamp(self.PendingStumbleRollKick, -4.5, 4.5)
			self.SpringPitchVel = math.clamp(self.PendingStumblePitchKick, -4.5, 4.5)
		end
		self.PendingStumbleRollKick = 0.0
		self.PendingStumblePitchKick = 0.0
		self.PendingStumblePush = Vector3.zero
		self.PendingStumbleKickUntil = 0.0
		self.PelvisBouncePos = 0.0
		self.PelvisBounceVel = 0.0
		self.SmoothedHipTwist = 0.0
		self.CatchStepCooldown = 0.12
	end

	if self.IsLocalOwner then
		if humanoid and humanoid.Health > 0 then
			if mode ~= "Stumble" then
				humanoid.WalkSpeed = self.OriginalWalkSpeed
			end
			if mode == "FullRagdoll" and not self.IsCrawling then
				humanoid.HipHeight = self.OriginalHipHeight
			end
		end

		if rootPart and rootPart.Parent then
			rootPart.CanCollide = if preset.DisableRootPartCollision then false else self.OriginalRootCanCollide
		end
	end

	local useSoftLimitRagdoll = mode == "FullRagdoll" and self.IsLocalOwner
	if useSoftLimitRagdoll then
		local muscleMode = self:_resolveSoftLimitMuscleMode(self.PendingSoftLimitMode)
		self.PendingSoftLimitMode = nil
		self:_enterSoftLimitRagdoll(muscleMode)
	end

	for _, joint in self.Joints do
		if not useSoftLimitRagdoll then
			local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp = self:_resolveJointParams(mode, joint)
			self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
		end

		if self.IsLocalOwner and joint.Part.Parent then
			if joint.Part:GetAttribute("LimbSevered") == true then
				joint.Part.CanCollide = false
			elseif joint.Group ~= "Root" then
				joint.Part.CanCollide = if preset.EnableLimbCollisions then true else joint.OriginalCanCollide
			else
				-- Guarantee LowerTorso floor collision while HumanoidRootPart collision is off
				joint.Part.CanCollide = if preset.DisableRootPartCollision then true else joint.OriginalCanCollide
			end
		end
	end

	if preset.HumanoidPhysicsState then
		self:_applyHumanoidPhysicsState(true)
	end

	if mode == "FullRagdoll" and isDeadOrDying and not useSoftLimitRagdoll then
		local deadScale = if self.Character:GetAttribute(LimbConfig.IsDeadAttribute) == true then 0.0 else 1.0
		self:_holdCurrentDeadPose(deadScale)
	end

	-- Activate ngesot crawl when standing is impossible (both legs 0 HP or any leg severed)
	if (mode == "ActiveWalk" or mode == "Stumble") and self:_requiresCrawl() then
		self:_setCrawlState(true)
	elseif mode == "ActiveWalk" and self.EffectiveLimpSide ~= "None" then
		self:_setActiveWalkLimpTuning(true)
	end
	self:_syncJumpPermission()
	if self.OnStatusChanged then
		self.OnStatusChanged()
	end
end

function ActiveRagdollController:_sanitizeVelocities()
	local maxLinear = RagdollConfig.MaxSafeLinearSpeed
	local maxAngular = RagdollConfig.MaxSafeAngularSpeed

	local rootPart = self.RootPart
	if rootPart and rootPart.Parent then
		local lin = rootPart.AssemblyLinearVelocity
		if not isFiniteVector(lin) then
			rootPart.AssemblyLinearVelocity = Vector3.zero
		elseif lin.Magnitude > maxLinear then
			rootPart.AssemblyLinearVelocity = lin.Unit * maxLinear
		end

		local ang = rootPart.AssemblyAngularVelocity
		if not isFiniteVector(ang) then
			rootPart.AssemblyAngularVelocity = Vector3.zero
		elseif ang.Magnitude > maxAngular then
			rootPart.AssemblyAngularVelocity = ang.Unit * maxAngular
		end
	end

	for _, part in self.BodyParts do
		if not part.Parent then
			continue
		end

		local lin = part.AssemblyLinearVelocity
		if not isFiniteVector(lin) then
			part.AssemblyLinearVelocity = Vector3.zero
		elseif lin.Magnitude > maxLinear then
			part.AssemblyLinearVelocity = lin.Unit * maxLinear
		end

		local ang = part.AssemblyAngularVelocity
		if not isFiniteVector(ang) then
			part.AssemblyAngularVelocity = Vector3.zero
		elseif ang.Magnitude > maxAngular then
			part.AssemblyAngularVelocity = ang.Unit * maxAngular
		end
	end
end

-- Someone standing over a body (the rescuer after a drag) is not a floor; waking up on top of them launches the body
local function castWakeupFloor(origin: Vector3, baseParams: RaycastParams): RaycastResult?
	local castParams = baseParams
	for _ = 1, 5 do
		local hit = Workspace:Raycast(origin, Vector3.new(0.0, -10.0, 0.0), castParams)
		if not hit then
			return nil
		end
		local owner: Model? = nil
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		while model do
			if model:FindFirstChildOfClass("Humanoid") then
				owner = model
				break
			end
			model = model:FindFirstAncestorOfClass("Model")
		end
		if not owner then
			return hit
		end
		local nextParams = RaycastParams.new()
		nextParams.FilterType = Enum.RaycastFilterType.Exclude
		nextParams.FilterDescendantsInstances = castParams.FilterDescendantsInstances
		nextParams.CollisionGroup = baseParams.CollisionGroup
		nextParams.RespectCanCollide = baseParams.RespectCanCollide
		nextParams.IgnoreWater = baseParams.IgnoreWater
		nextParams:AddToFilter(owner)
		castParams = nextParams
	end
	return nil
end

function ActiveRagdollController:_stepRecovery(dt: number)
	self.RecoveryElapsed += dt
	local targetMode = self.RecoveryTargetMode
	local humanoid = self.Humanoid
	local rootPart = self.RootPart
	local bothBroken = self:_requiresCrawl()

	-- Fast torque settle when leaving Stumble (already upright on feet)
	if not self.IsRecoveringFromRagdoll then
		local expAlpha = 1.0 - math.exp(-10.0 * dt)
		self.RecoveryAlpha = math.clamp(self.RecoveryAlpha + (1.0 - self.RecoveryAlpha) * expAlpha, 0.0, 1.0)

		if self.RecoveryElapsed >= 0.30 or self.RecoveryAlpha >= 0.96 then
			self.InternalState = targetMode
			self.RecoveryAlpha = 1.0
			self.RecoveryElapsed = 0.0
			if self.IsLocalOwner and self.Character:GetAttribute("ActiveRagdollRecovering") == true then
				self.Character:SetAttribute("ActiveRagdollRecovering", false)
			end
			self.OverLeanElapsed = 0.0
			self.SupportFailureElapsed = 0.0
			self.PostRecoveryGraceTimer = 0.65
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			if self.FootIK then
				self.FootIK:Reset()
			end
			if self.IsLocalOwner and humanoid and humanoid.Health > 0 and not self.AlsOwnsAutoRotate then
				humanoid.AutoRotate = self.OriginalAutoRotate
			end
			self:_clearProceduralTransforms()
			self:_applyImmediatePreset(targetMode)
			return
		end

		for _, joint in self.Joints do
			if joint.Group == "Root" then
				continue
			end
			local _, targetTorque, targetForce, targetAngStr, targetAngDamp, targetLinStr, targetLinDamp =
				self:_resolveJointParams("ActiveWalk", joint)
			self:_writeConstraintTuning(
				joint,
				false,
				joint.CurrentTorque + (targetTorque - joint.CurrentTorque) * expAlpha,
				joint.CurrentForce + (targetForce - joint.CurrentForce) * expAlpha,
				joint.CurrentAngularStrength + (targetAngStr - joint.CurrentAngularStrength) * expAlpha,
				joint.CurrentAngularDamping + (targetAngDamp - joint.CurrentAngularDamping) * expAlpha,
				joint.CurrentLinearStrength + (targetLinStr - joint.CurrentLinearStrength) * expAlpha,
				joint.CurrentLinearDamping + (targetLinDamp - joint.CurrentLinearDamping) * expAlpha
			)
		end
		return
	end

	-- Dual quintic floor-getup: runs procedural joint poses on both Owner and Observers (Transform does not replicate in Roblox)
	local duration = math.max(self.RecoveryDuration, 0.5)
	local t = math.clamp(self.RecoveryElapsed / duration, 0.0, 1.0)
	self.RecoveryAlpha = t

	if not self.FootIK and rootPart and self.LowerTorso then
		self.FootIK = ProceduralFootIK.new(self.Character, rootPart, self.LowerTorso)
	end

	local faceUp = self.WakeupFaceUp
	local r = self.WakeupRollDir
	local leadSide = -r
	local trailSide = r

	local p1: number
	local p2: number
	local p3: number
	local p4 = quintic01((t - 0.76) / 0.24)
	if faceUp then
		p1 = quintic01(t / 0.30)
		p2 = quintic01((t - 0.28) / 0.26)
		p3 = quintic01((t - 0.52) / 0.24)
	else
		p1 = quintic01(t / 0.28)
		p2 = quintic01((t - 0.26) / 0.26)
		p3 = quintic01((t - 0.50) / 0.26)
	end

	local rootHalfY = if rootPart and rootPart.Parent then rootPart.Size.Y * 0.5 else 1.0
	local targetHipHeight = if bothBroken then RagdollConfig.Crawl.HipHeight else self.OriginalHipHeight
	local standHeight = targetHipHeight + rootHalfY

	local floorY = if rootPart and rootPart.Parent then self.WakeupStartY - standHeight * 0.4 else 0.0
	local floorNormal = Vector3.yAxis
	if rootPart and rootPart.Parent then
		local floorHit = castWakeupFloor(rootPart.Position + Vector3.new(0.0, 3.0, 0.0), self.FloorRayParams)
		if floorHit then
			floorY = floorHit.Position.Y
			floorNormal = floorHit.Normal
		end
	end

	local startRelY = math.clamp(self.WakeupStartY - floorY, 0.45, standHeight)
	local midHeight = math.max(1.06, startRelY + (if faceUp then 0.30 else 0.22))
	local crouchHeight = if bothBroken then standHeight else math.max(1.90, standHeight * 0.64)

	local animatedHeight: number
	local rootWorldRot: CFrame
	local rot0 = self.WakeupStartWorldRot
	local rotStand = self.WakeupUprightRot

	if bothBroken then
		-- Dedicated crawl-prep root path: roll from back/side onto belly first, stay low on floor, then align into Crawl
		local lowHeight = math.min(standHeight, math.max(0.76, startRelY * 0.85))
		if faceUp then
			local rotSide = self.WakeupUprightRot * CFrame.Angles(0.06, r * 0.22, r * 1.48)
			local rotProne = self.WakeupUprightRot * CFrame.Angles(-0.22, r * 0.08, 0.0)
			if t < 0.36 then
				local u = quintic01(t / 0.36)
				animatedHeight = startRelY + (lowHeight - startRelY) * u
				rootWorldRot = rot0:Lerp(rotSide, u)
			elseif t < 0.58 then
				local u = quintic01((t - 0.36) / 0.22)
				animatedHeight = lowHeight + (standHeight * 0.86 - lowHeight) * u
				rootWorldRot = rotSide:Lerp(rotProne, u)
			elseif t < 0.76 then
				local u = quintic01((t - 0.58) / 0.18)
				animatedHeight = standHeight * 0.86 + (standHeight - standHeight * 0.86) * u
				rootWorldRot = rotProne:Lerp(rotStand, u)
			else
				animatedHeight = standHeight
				rootWorldRot = rotStand
			end
		else
			local rotProne = self.WakeupUprightRot * CFrame.Angles(-0.28, r * 0.06, 0.0)
			if t < 0.42 then
				local u = quintic01(t / 0.42)
				animatedHeight = startRelY + (lowHeight - startRelY) * u
				rootWorldRot = rot0:Lerp(rotProne, u)
			elseif t < 0.76 then
				local u = quintic01((t - 0.42) / 0.34)
				animatedHeight = lowHeight + (standHeight - lowHeight) * u
				rootWorldRot = rotProne:Lerp(rotStand, u)
			else
				animatedHeight = standHeight
				rootWorldRot = rotStand
			end
		end
	elseif faceUp then
		-- TELENTANG: sit up onto hip/prop-hand (+0.56 rad), shift forward onto planted feet (-0.24 rad), stand fully upright by t=0.76
		local rotSit = self.WakeupUprightRot * CFrame.Angles(0.56, r * 0.24, r * 0.18)
		local rotCrouch = self.WakeupUprightRot * CFrame.Angles(-0.24, r * 0.06, 0.0)
		if t < 0.30 then
			animatedHeight = startRelY + (midHeight - startRelY) * p1
			rootWorldRot = rot0:Lerp(rotSit, p1)
		elseif t < 0.54 then
			animatedHeight = midHeight + (crouchHeight - midHeight) * p2
			rootWorldRot = rotSit:Lerp(rotCrouch, p2)
		elseif t < 0.76 then
			animatedHeight = crouchHeight + (standHeight - crouchHeight) * p3
			rootWorldRot = rotCrouch:Lerp(rotStand, p3)
		else
			animatedHeight = standHeight
			rootWorldRot = rotStand
		end
	else
		-- TENGKUREP: roll chest down onto palms (-1.02 rad), push up into sprinter lunge (-0.34 rad), stand fully upright by t=0.76
		local rotPush = self.WakeupUprightRot * CFrame.Angles(-1.02, r * 0.14, r * 0.18)
		local rotCrouch = self.WakeupUprightRot * CFrame.Angles(-0.34, r * 0.06, 0.0)
		if t < 0.28 then
			animatedHeight = startRelY + (midHeight - startRelY) * p1
			rootWorldRot = rot0:Lerp(rotPush, p1)
		elseif t < 0.52 then
			animatedHeight = midHeight + (crouchHeight - midHeight) * p2
			rootWorldRot = rotPush:Lerp(rotCrouch, p2)
		elseif t < 0.76 then
			animatedHeight = crouchHeight + (standHeight - crouchHeight) * p3
			rootWorldRot = rotCrouch:Lerp(rotStand, p3)
		else
			animatedHeight = standHeight
			rootWorldRot = rotStand
		end
	end

	local finishThreshold = if self.IsLocalPlayer and not bothBroken and targetMode == "ActiveWalk" then 0.76 else 1.0
	if self.IsLocalOwner and humanoid and humanoid.Health > 0 then
		if t < 0.76 then
			humanoid.WalkSpeed = 0.0
			humanoid.AutoRotate = false
			if rootPart and rootPart.Parent then
				rootPart.Anchored = false
				rootPart.CanCollide = false
				local targetPos = Vector3.new(self.WakeupAnchorXZ.X, floorY + animatedHeight, self.WakeupAnchorXZ.Z)
				self:_ensureWakeupAligners(targetPos, rootWorldRot)
			end
		else
			if not self.WakeupAnimateRestored then
				self.WakeupAnimateRestored = true
				self:_clearWakeupAligners()
				if rootPart and rootPart.Parent then
					rootPart.Anchored = false
					rootPart.CanCollide = self.OriginalRootCanCollide
					rootPart.AssemblyLinearVelocity = Vector3.zero
					rootPart.AssemblyAngularVelocity = Vector3.zero
				end
				for _, joint in self.Joints do
					if joint.Part.Parent then
						joint.Part.CanCollide = if joint.Part:GetAttribute("LimbSevered") == true then false else joint.OriginalCanCollide
					end
				end
				humanoid.PlatformStand = false
				humanoid.HipHeight = targetHipHeight
				humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Landed, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Running, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
				self:_syncJumpPermission()
				if not bothBroken then
					self:_setAnimateScriptEnabled(true)
				end
				humanoid:ChangeState(Enum.HumanoidStateType.Running)
			end

			humanoid.HipHeight = targetHipHeight
			local walkRamp = quintic01((t - 0.80) / 0.20)
			local targetSpeed = if bothBroken then RagdollConfig.Crawl.BaseWalkSpeed else self.OriginalWalkSpeed
			humanoid.WalkSpeed = targetSpeed * walkRamp
			humanoid.AutoRotate = self.OriginalAutoRotate
		end
	end

	-- Ease limp ragdoll springs over t=0..0.14, then drive all joints kinematically for t=0.14..0.84 so every limb animates cleanly
	if t < 0.14 then
		local gather = quintic01(t / 0.14)
		for _, joint in self.Joints do
			if joint.Group == "Root" then
				continue
			elseif joint.Group == "Core" then
				self:_writeConstraintTuning(joint, false, 45 + 3455 * gather, 10000, 35 + 2365 * gather, 14 + 206 * gather, 10000, 400)
			elseif joint.Group == "UpperLimbs" then
				local armIsKin, armT, armF, armAS, armAD, armLS, armLD = nil, nil, nil, nil, nil, nil, nil
				if self.HitReaction then
					armIsKin, armT, armF, armAS, armAD, armLS, armLD = self.HitReaction:GetArmJointOverride(joint.Constraint.Name)
				end
				if armIsKin ~= nil and armT ~= nil and armF ~= nil and armAS ~= nil and armAD ~= nil and armLS ~= nil and armLD ~= nil then
					self:_writeConstraintTuning(joint, armIsKin, armT, armF, armAS, armAD, armLS, armLD)
				else
					self:_writeConstraintTuning(joint, false, 35 + 2465 * gather, 8000, 28 + 1772 * gather, 12 + 168 * gather, 8000, 300)
				end
			elseif joint.Group == "LowerLimbs" then
				self:_writeConstraintTuning(joint, false, 45 + 3455 * gather, 12000, 35 + 2365 * gather, 14 + 206 * gather, 12000, 450)
			end
		end
	elseif t < 0.84 then
		if not self.WakeupJointsKinematic then
			self.WakeupJointsKinematic = true
			for _, joint in self.Joints do
				if joint.Group == "Root" then
					continue
				end
				if joint.Group == "UpperLimbs" and self.HitReaction then
					local armIsKin, armT, armF, armAS, armAD, armLS, armLD = self.HitReaction:GetArmJointOverride(joint.Constraint.Name)
					if armIsKin ~= nil and armT ~= nil and armF ~= nil and armAS ~= nil and armAD ~= nil and armLS ~= nil and armLD ~= nil then
						self:_writeConstraintTuning(joint, armIsKin, armT, armF, armAS, armAD, armLS, armLD)
						continue
					end
				end
				self:_writeConstraintTuning(joint, true, 12000, 12000, 10000, 500, 12000, 500)
			end
		end
	elseif self.WakeupJointsKinematic and not bothBroken then
		self.WakeupJointsKinematic = false
		for _, joint in self.Joints do
			if joint.Group == "Root" then
				continue
			end
			local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
				self:_resolveJointParams(targetMode, joint)
			self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
		end
	end

	if t >= finishThreshold then
		self:_clearWakeupAligners()
		self.IsRecoveringFromRagdoll = false
		self.WakeupJointsKinematic = false
		self.WakeupAnimateRestored = false
		self.InternalState = targetMode
		self.RecoveryAlpha = 1.0
		self.RecoveryElapsed = 0.0
		if self.IsLocalOwner and self.Character:GetAttribute("ActiveRagdollRecovering") == true then
			self.Character:SetAttribute("ActiveRagdollRecovering", false)
		end
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
		self.SpringRollPos = 0.0
		self.SpringRollVel = 0.0
		self.SpringPitchPos = 0.0
		self.SpringPitchVel = 0.0
		self.PelvisBouncePos = 0.0
		self.PelvisBounceVel = 0.0
		self.SmoothedLeanForward = 0.0
		self.SmoothedLeanRight = 0.0
		self.SmoothedDanger = 0.0
		self.PostRecoveryGraceTimer = math.max(RagdollConfig.PostRecoveryGraceTime, 2.6)
		if self.IsLocalOwner then
			if rootPart and rootPart.Parent then
				rootPart.Anchored = false
				rootPart.CanCollide = self.OriginalRootCanCollide
				rootPart.AssemblyLinearVelocity = Vector3.zero
				rootPart.AssemblyAngularVelocity = Vector3.zero
			end
			if humanoid and humanoid.Health > 0 then
				if not bothBroken then
					self:_setAnimateScriptEnabled(true)
				end
				humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
				humanoid.PlatformStand = false
				humanoid.HipHeight = targetHipHeight
				humanoid.AutoRotate = self.OriginalAutoRotate
				humanoid.WalkSpeed = if bothBroken then RagdollConfig.Crawl.BaseWalkSpeed else self.OriginalWalkSpeed
				if humanoid:GetState() ~= Enum.HumanoidStateType.Running then
					humanoid:ChangeState(Enum.HumanoidStateType.Running)
				end
			end
		end
		if not bothBroken then
			self:_clearProceduralTransforms()
			if self.FootIK then
				self.FootIK:Reset()
			end
		end
		self.IsCatchStepping = false
		self.CatchStepHoldTimer = 0.0
		self:_applyImmediatePreset(targetMode)
		return
	end

	if bothBroken then
		-- Dedicated 3-phase Prepare-to-Crawl animation: (1) roll onto stomach/gather elbows, (2) forearm pushup off floor, (3) lock into Crawl stance
		local cp1 = quintic01(t / 0.38)
		local cp2 = quintic01((t - 0.34) / 0.34)
		local cp3 = quintic01((t - 0.66) / 0.34)
		local joints = self.JointsByName
		local leftArmWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(-1)
		local rightArmWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(1)
		local painTremor = math.sin(t * 26.0) * 0.020 * (1.0 - cp3 * 0.6)

		-- Root smoothly settles into exact _stepCrawlMotion idle pelvis pitch & drop
		local pelvisDrop = (RagdollConfig.Crawl.PelvisDropStuds + 0.04) * cp2
		local hipPitch = -0.18 * cp1 * (1.0 - cp2) - 0.42 * cp2
		local hipYaw = if faceUp then r * 0.22 * cp1 * (1.0 - cp2) else 0.0
		local hipRoll = (if faceUp then r * 0.26 * cp1 * (1.0 - cp2) else 0.0) - 0.08 * cp3
		local crawlRootCF = CFrame.new(0.0, -pelvisDrop, 0.0) * CFrame.Angles(hipPitch, hipYaw, hipRoll)

		-- Upper body: twist shoulders during face-up roll -> heave chest on forearms -> settle into strained crawl idle
		local waistPitch: number
		local waistYaw: number
		local waistRoll: number
		local neckPitch: number
		local neckYaw: number
		local neckRoll: number
		if faceUp then
			waistPitch = -0.26 * cp1 * (1.0 - cp2) - 0.64 * cp2 * (1.0 - cp3) - 0.80 * cp3
			waistYaw = r * 0.48 * cp1 * (1.0 - cp2) + r * 0.14 * cp2 * (1.0 - cp3) - 0.14 * cp3
			waistRoll = r * 0.32 * cp1 * (1.0 - cp2) - 0.16 * cp3 + painTremor
			neckPitch = -0.22 * cp1 * (1.0 - cp2) + 0.42 * cp2 * (1.0 - cp3) + 0.24 * cp3
			neckYaw = r * 0.42 * cp1 * (1.0 - cp2)
			neckRoll = -0.22 * cp3 + painTremor
		else
			waistPitch = -0.34 * cp1 * (1.0 - cp2) - 0.62 * cp2 * (1.0 - cp3) - 0.80 * cp3
			waistYaw = r * 0.14 * cp1 * (1.0 - cp2) - 0.14 * cp3
			waistRoll = r * 0.10 * cp1 * (1.0 - cp2) - 0.16 * cp3 + painTremor
			neckPitch = 0.18 * cp1 * (1.0 - cp2) + 0.44 * cp2 * (1.0 - cp3) + 0.24 * cp3
			neckYaw = r * 0.14 * cp1 * (1.0 - cp2)
			neckRoll = -0.22 * cp3 + painTremor
		end

		self:_blendOverlayAbsolute(joints.Root, crawlRootCF, cp1)
		self:_blendOverlayAbsolute(joints.Waist, CFrame.Angles(waistPitch, waistYaw, waistRoll), cp1)
		self:_blendOverlayAbsolute(joints.Neck, CFrame.Angles(neckPitch, neckYaw, neckRoll), cp1)

		-- Arms: reach across to roll (face-up) or tuck elbows under chest (face-down) -> push up -> settle into exact Crawl idle arms
		local lShPitch = (if faceUp then (if r == 1 then 1.15 else 0.35) else 0.78) * (1.0 - cp3) + 0.64 * cp3
		local lShYaw = (if faceUp then (if r == 1 then -0.85 else -0.20) else -0.35) * (1.0 - cp3) - 0.60 * cp3
		local lShRoll = 0.18 * (1.0 - cp3) + 0.25 * cp3
		local lElbow = (1.15 * cp1 * (1.0 - cp3)) + 1.46 * cp3
		local lWrist = -0.22 * (1.0 - cp3) + 0.24 * cp3

		local rShPitch = (if faceUp then (if r == -1 then 1.15 else 0.45) else 0.88) * (1.0 - cp3) + 1.36 * cp3
		local rShYaw = (if faceUp then (if r == -1 then 0.85 else 0.20) else 0.22) * (1.0 - cp3) + 0.14 * cp3
		local rShRoll = 0.24 * (1.0 - cp3) + 0.34 * cp3
		local rElbow = (1.10 * cp1 * (1.0 - cp3)) + 0.72 * cp3
		local rWrist = -0.35 * (1.0 - cp3) - 0.58 * cp3

		if leftArmWounded then
			self:_blendOverlayAbsolute(joints.LeftShoulder, CFrame.Angles(0.18, 0.0, -0.14), cp1)
			self:_blendOverlayAbsolute(joints.LeftElbow, CFrame.Angles(0.52, 0.0, 0.0), cp1)
			self:_blendOverlayAbsolute(joints.LeftWrist, CFrame.Angles(0.10, 0.0, 0.0), cp1)
		else
			self:_blendOverlayAbsolute(joints.LeftShoulder, CFrame.Angles(lShPitch, lShYaw, lShRoll), cp1)
			self:_blendOverlayAbsolute(joints.LeftElbow, CFrame.Angles(lElbow, 0.0, 0.0), cp1)
			self:_blendOverlayAbsolute(joints.LeftWrist, CFrame.Angles(lWrist, 0.0, 0.0), cp1)
		end

		if rightArmWounded then
			self:_blendOverlayAbsolute(joints.RightShoulder, CFrame.Angles(0.18, 0.0, 0.14), cp1)
			self:_blendOverlayAbsolute(joints.RightElbow, CFrame.Angles(0.52, 0.0, 0.0), cp1)
			self:_blendOverlayAbsolute(joints.RightWrist, CFrame.Angles(0.10, 0.0, 0.0), cp1)
		else
			self:_blendOverlayAbsolute(joints.RightShoulder, CFrame.Angles(rShPitch, rShYaw, rShRoll), cp1)
			self:_blendOverlayAbsolute(joints.RightElbow, CFrame.Angles(rElbow, 0.0, 0.0), cp1)
			self:_blendOverlayAbsolute(joints.RightWrist, CFrame.Angles(rWrist, 0.0, 0.0), cp1)
		end

		-- Plant healthy propping palm(s) onto the floor via World ArmIK during the mid forearm pushup (t = 0.36..0.78)
		local floorPropAlpha = math.sin(math.clamp((t - 0.34) / 0.44, 0.0, 1.0) * math.pi)
		if floorPropAlpha > 0.04 and rootPart and rootPart.Parent then
			if not self.ArmIK then
				self.ArmIK = ProceduralArmIK.new(self.Character)
			end
			local armIK = self.ArmIK
			if armIK then
				local plantFrame = CFrame.new(rootPart.Position.X, floorY, rootPart.Position.Z) * self.WakeupUprightRot
				if not rightArmWounded then
					local rFloorPos = plantFrame:PointToWorldSpace(Vector3.new(0.86, 0.0, -1.28))
					local rSh, rEl, rWr = armIK:SolveWorldReach(1, rFloorPos, floorNormal, painTremor)
					if rSh and rEl and rWr then
						self:_blendOverlayAbsolute(joints.RightShoulder, rSh, floorPropAlpha * 0.72)
						self:_blendOverlayAbsolute(joints.RightElbow, rEl, floorPropAlpha * 0.72)
						self:_blendOverlayAbsolute(joints.RightWrist, rWr, floorPropAlpha * 0.72)
					end
				end
				if not leftArmWounded then
					local lFloorPos = plantFrame:PointToWorldSpace(Vector3.new(-0.82, 0.0, -0.95))
					local lSh, lEl, lWr = armIK:SolveWorldReach(-1, lFloorPos, floorNormal, painTremor)
					if lSh and lEl and lWr then
						self:_blendOverlayAbsolute(joints.LeftShoulder, lSh, floorPropAlpha * 0.58)
						self:_blendOverlayAbsolute(joints.LeftElbow, lEl, floorPropAlpha * 0.58)
						self:_blendOverlayAbsolute(joints.LeftWrist, lWr, floorPropAlpha * 0.58)
					end
				end
			end
		end

		-- Keep intact/broken trailing leg(s) pinned flush on floor matching _stepCrawlMotion
		local footIK = self.FootIK
		if footIK then
			local crawlLegs = footIK:StepCrawl(crawlRootCF, 0.0, 0.0, 0.0)
			self:_blendOverlayAbsolute(joints.LeftHip, crawlLegs.LeftHip, cp1)
			self:_blendOverlayAbsolute(joints.LeftKnee, crawlLegs.LeftKnee, cp1)
			self:_blendOverlayAbsolute(joints.LeftAnkle, crawlLegs.LeftAnkle, cp1)
			self:_blendOverlayAbsolute(joints.RightHip, crawlLegs.RightHip, cp1)
			self:_blendOverlayAbsolute(joints.RightKnee, crawlLegs.RightKnee, cp1)
			self:_blendOverlayAbsolute(joints.RightAnkle, crawlLegs.RightAnkle, cp1)
		else
			self:_blendOverlayAbsolute(joints.LeftHip, CFrame.Angles(-1.18, 0.08, -0.22), cp1)
			self:_blendOverlayAbsolute(joints.RightHip, CFrame.Angles(-1.18, -0.08, 0.22), cp1)
			self:_blendOverlayAbsolute(joints.LeftKnee, CFrame.Angles(-0.18, 0.0, 0.0), cp1)
			self:_blendOverlayAbsolute(joints.RightKnee, CFrame.Angles(-0.18, 0.0, 0.0), cp1)
			self:_blendOverlayAbsolute(joints.LeftAnkle, CFrame.Angles(-0.75, 0.0, 0.14), cp1)
			self:_blendOverlayAbsolute(joints.RightAnkle, CFrame.Angles(-0.75, 0.0, -0.14), cp1)
		end
		return
	end

	local poseBlend = 1.0 - p4
	local hipSwayX = if bothBroken
		then 0.0
		else (-r * 0.08 * math.sin(p2 * math.pi) + leadSide * 0.07 * math.sin(p3 * math.pi)) * (1.0 - p4)
	local rootTargetCF = CFrame.new(hipSwayX, 0.0, 0.0)

	local waistPitch: number
	local waistYaw: number
	local waistRoll: number
	local neckPitch: number
	local neckYaw: number
	local leftShPitch: number
	local rightShPitch: number
	local leftShRoll: number
	local rightShRoll: number
	local leftElbow: number
	local rightElbow: number

	local armLowerScale = 1.0 - p4
	if faceUp then
		-- TELENTANG upper body: crisp ab-crunch + torso twist toward rear hip prop, free arm reaches forward
		waistPitch = (-0.46 * p1 * (1.0 - p2) - 0.28 * p2 * (1.0 - p3)) * armLowerScale
		waistYaw = (r * 0.30 * p1 * (1.0 - p2) + r * 0.12 * p2 * (1.0 - p3)) * armLowerScale
		waistRoll = (r * 0.16 * p1 * (1.0 - p2)) * armLowerScale
		neckPitch = (-0.34 * p1 * (1.0 - p2) + 0.20 * p2 * (1.0 - p3)) * armLowerScale
		neckYaw = (-r * 0.22 * p1 * (1.0 - p2)) * armLowerScale

		local reachFwd = 1.05 * p1 * (1.0 - p3) + 0.22 * math.sin(p3 * math.pi)
		local propSideSign = if r == 1 and self.Character:FindFirstChildOfClass("Tool") ~= nil then -1 else r
		leftShPitch = (if propSideSign == -1 then -0.42 * p1 * (1.0 - p2) else reachFwd) * armLowerScale
		rightShPitch = (if propSideSign == 1 then -0.42 * p1 * (1.0 - p2) else reachFwd) * armLowerScale
		leftShRoll = -(0.16 + 0.18 * p1 * (1.0 - p3)) * armLowerScale
		rightShRoll = (0.16 + 0.18 * p1 * (1.0 - p3)) * armLowerScale
		leftElbow = (0.58 * (1.0 - p3) + 0.22 * p3) * armLowerScale
		rightElbow = (0.58 * (1.0 - p3) + 0.22 * p3) * armLowerScale
	else
		-- TENGKUREP upper body: gather elbows under shoulders -> chest lifts looking ahead -> stand
		waistPitch = (-0.22 * p1 * (1.0 - p3) - 0.24 * p2 * (1.0 - p3)) * armLowerScale
		waistYaw = (r * 0.20 * p1 * (1.0 - p2) - r * 0.08 * p2 * (1.0 - p3)) * armLowerScale
		waistRoll = (r * 0.12 * p1 * (1.0 - p2)) * armLowerScale
		neckPitch = (0.38 * math.sin(math.clamp((t - 0.14) / 0.56, 0.0, 1.0) * math.pi)) * armLowerScale
		neckYaw = (r * 0.24 * p1 * (1.0 - p2)) * armLowerScale

		leftShPitch = (0.44 * p1 * (1.0 - p2) + 0.18 * math.sin(p3 * math.pi)) * armLowerScale
		rightShPitch = (0.40 * p1 * (1.0 - p2) + 0.16 * math.sin(p3 * math.pi)) * armLowerScale
		leftShRoll = -(0.18 + 0.16 * math.sin(p3 * math.pi)) * armLowerScale
		rightShRoll = (0.18 + 0.16 * math.sin(p3 * math.pi)) * armLowerScale
		leftElbow = (0.88 * (1.0 - p3) + 0.26 * p3) * armLowerScale
		rightElbow = (0.84 * (1.0 - p3) + 0.26 * p3) * armLowerScale
	end

	local leftArmWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(-1)
	local rightArmWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(1)

	local joints = self.JointsByName
	self:_blendOverlayAbsolute(joints.Root, rootTargetCF, poseBlend)
	self:_blendOverlayAbsolute(joints.Waist, CFrame.Angles(waistPitch, waistYaw, waistRoll), poseBlend)
	self:_blendOverlayAbsolute(joints.Neck, CFrame.Angles(neckPitch, neckYaw, -waistRoll * 0.4), poseBlend)
	if leftArmWounded then
		self:_blendOverlayAbsolute(joints.LeftShoulder, CFrame.Angles(0.18, 0.0, -0.14), poseBlend)
		self:_blendOverlayAbsolute(joints.LeftElbow, CFrame.Angles(0.52, 0.0, 0.0), poseBlend)
		self:_blendOverlayAbsolute(joints.LeftWrist, CFrame.Angles(0.10, 0.0, 0.0), poseBlend)
	else
		self:_blendOverlayAbsolute(joints.LeftShoulder, CFrame.Angles(leftShPitch, -0.10 * armLowerScale, leftShRoll), poseBlend)
		self:_blendOverlayAbsolute(joints.LeftElbow, CFrame.Angles(leftElbow, 0.0, 0.0), poseBlend)
		self:_blendOverlayAbsolute(joints.LeftWrist, CFrame.Angles(-0.16 * armLowerScale, 0.0, 0.0), poseBlend)
	end
	if rightArmWounded then
		self:_blendOverlayAbsolute(joints.RightShoulder, CFrame.Angles(0.18, 0.0, 0.14), poseBlend)
		self:_blendOverlayAbsolute(joints.RightElbow, CFrame.Angles(0.52, 0.0, 0.0), poseBlend)
		self:_blendOverlayAbsolute(joints.RightWrist, CFrame.Angles(0.10, 0.0, 0.0), poseBlend)
	else
		self:_blendOverlayAbsolute(joints.RightShoulder, CFrame.Angles(rightShPitch, 0.10 * armLowerScale, rightShRoll), poseBlend)
		self:_blendOverlayAbsolute(joints.RightElbow, CFrame.Angles(rightElbow, 0.0, 0.0), poseBlend)
		self:_blendOverlayAbsolute(joints.RightWrist, CFrame.Angles(-0.16 * armLowerScale, 0.0, 0.0), poseBlend)
	end

	-- Early leg tuck -> exact grounded SolveWorldFoot placement onto floorY
	local tuckScale = 1.0 - p3
	local tuckLeadHip = if faceUp
		then CFrame.Angles(0.95 * tuckScale, 0.0, leadSide * 0.16 * tuckScale)
		else CFrame.Angles(0.60 * tuckScale, 0.0, leadSide * 0.12 * tuckScale)
	local tuckLeadKnee = if faceUp
		then CFrame.Angles(-1.45 * tuckScale, 0.0, 0.0)
		else CFrame.Angles(-1.12 * tuckScale, 0.0, 0.0)
	local tuckLeadAnkle = CFrame.Angles(0.18 * tuckScale, 0.0, 0.0)
	local tuckTrailHip = if faceUp
		then CFrame.Angles(0.55 * tuckScale, 0.0, trailSide * 0.14 * tuckScale)
		else CFrame.Angles(0.22 * tuckScale, 0.0, trailSide * 0.08 * tuckScale)
	local tuckTrailKnee = if faceUp
		then CFrame.Angles(-1.15 * tuckScale, 0.0, 0.0)
		else CFrame.Angles(-0.82 * tuckScale, 0.0, 0.0)
	local tuckTrailAnkle = CFrame.Angles(-0.22 * tuckScale, 0.0, 0.0)

	local lHipCF = if leadSide == -1 then tuckLeadHip else tuckTrailHip
	local lKneeCF = if leadSide == -1 then tuckLeadKnee else tuckTrailKnee
	local lAnkleCF = if leadSide == -1 then tuckLeadAnkle else tuckTrailAnkle
	local rHipCF = if leadSide == 1 then tuckLeadHip else tuckTrailHip
	local rKneeCF = if leadSide == 1 then tuckLeadKnee else tuckTrailKnee
	local rAnkleCF = if leadSide == 1 then tuckLeadAnkle else tuckTrailAnkle

	local footIK = self.FootIK
	if bothBroken then
		local brokenHip = CFrame.Angles(-1.05 * p2, 0.0, 0.0)
		local brokenKnee = CFrame.Angles(-0.22 * p2, 0.0, 0.0)
		local brokenAnkle = CFrame.Angles(-0.50 * p2, 0.0, 0.0)
		lHipCF, lKneeCF, lAnkleCF = brokenHip, brokenKnee, brokenAnkle
		rHipCF, rKneeCF, rAnkleCF = brokenHip, brokenKnee, brokenAnkle
	elseif footIK and rootPart and rootPart.Parent and t >= 0.12 then
		local footIKBlend = quintic01((t - 0.12) / 0.16)
		local liveRootCF = rootPart.CFrame
		local plantFrame = CFrame.new(liveRootCF.Position.X, floorY, liveRootCF.Position.Z) * self.WakeupUprightRot
		local lookFlat = self.WakeupUprightRot.LookVector
		local rightFlat = self.WakeupUprightRot.RightVector

		local leadWorldSpot: Vector3
		local trailWorldSpot: Vector3
		local trailToePitch: number
		if faceUp then
			-- TELENTANG: healthy foot plants straight in front while back leg sweeps from in-front under hips
			local leadZ = -0.74 * (1.0 - p3) - 0.04 * p3
			local trailZ = -0.35 * p1 * (1.0 - p2) + 0.56 * p2 * (1.0 - p3) + 0.06 * p3
			leadWorldSpot = plantFrame:PointToWorldSpace(Vector3.new(leadSide * 0.56, 0.0, leadZ))
			trailWorldSpot = plantFrame:PointToWorldSpace(Vector3.new(trailSide * 0.64, 0.0, trailZ))
			trailToePitch = -0.22 * p2 * (1.0 - p3)
		else
			-- TENGKUREP: front lunge foot steps forward beside chest while back foot drives behind
			local leadZ = -0.78 * (1.0 - p3) - 0.04 * p3
			local trailZ = 0.76 * (1.0 - p3) + 0.06 * p3
			leadWorldSpot = plantFrame:PointToWorldSpace(Vector3.new(leadSide * 0.58, 0.0, leadZ))
			trailWorldSpot = plantFrame:PointToWorldSpace(Vector3.new(trailSide * 0.58, 0.0, trailZ))
			trailToePitch = -0.34 * (1.0 - p3)
		end

		local leadIkHip, leadIkKnee, leadIkAnkle = footIK:SolveWorldFoot(
			leadSide,
			liveRootCF,
			rootTargetCF,
			leadWorldSpot,
			floorNormal,
			lookFlat,
			rightFlat,
			0.0
		)
		local trailIkHip, trailIkKnee, trailIkAnkle = footIK:SolveWorldFoot(
			trailSide,
			liveRootCF,
			rootTargetCF,
			trailWorldSpot,
			floorNormal,
			lookFlat,
			rightFlat,
			trailToePitch
		)

		if leadSide == -1 then
			lHipCF = lHipCF:Lerp(leadIkHip, footIKBlend)
			lKneeCF = lKneeCF:Lerp(leadIkKnee, footIKBlend)
			lAnkleCF = lAnkleCF:Lerp(leadIkAnkle, footIKBlend)
			rHipCF = rHipCF:Lerp(trailIkHip, footIKBlend)
			rKneeCF = rKneeCF:Lerp(trailIkKnee, footIKBlend)
			rAnkleCF = rAnkleCF:Lerp(trailIkAnkle, footIKBlend)
		else
			rHipCF = rHipCF:Lerp(leadIkHip, footIKBlend)
			rKneeCF = rKneeCF:Lerp(leadIkKnee, footIKBlend)
			rAnkleCF = rAnkleCF:Lerp(leadIkAnkle, footIKBlend)
			lHipCF = lHipCF:Lerp(trailIkHip, footIKBlend)
			lKneeCF = lKneeCF:Lerp(trailIkKnee, footIKBlend)
			lAnkleCF = lAnkleCF:Lerp(trailIkAnkle, footIKBlend)
		end
	end

	self:_blendOverlayAbsolute(joints.LeftHip, lHipCF, poseBlend)
	self:_blendOverlayAbsolute(joints.RightHip, rHipCF, poseBlend)
	self:_blendOverlayAbsolute(joints.LeftKnee, lKneeCF, poseBlend)
	self:_blendOverlayAbsolute(joints.RightKnee, rKneeCF, poseBlend)
	self:_blendOverlayAbsolute(joints.LeftAnkle, lAnkleCF, poseBlend)
	self:_blendOverlayAbsolute(joints.RightAnkle, rAnkleCF, poseBlend)

	-- Floor hand contact: TELENTANG props ONE palm behind hip (t=0.08..0.56), TENGKUREP plants BOTH palms forward (t=0.14..0.56)
	local floorBraceBlend = if faceUp
		then quintic01((t - 0.08) / 0.12) * (1.0 - quintic01((t - 0.44) / 0.14))
		else quintic01((t - 0.14) / 0.12) * (1.0 - quintic01((t - 0.46) / 0.14))
	self.WakeupFloorBraceBlend = floorBraceBlend
	self.WakeupPropSide = 0
	if floorBraceBlend > 0.02 and rootPart and rootPart.Parent then
		local armIK = self.ArmIK
		if not armIK and self.Character.Parent then
			armIK = ProceduralArmIK.new(self.Character)
			self.ArmIK = armIK
		end
		if armIK then
			local holdingTool = self.Character:FindFirstChildOfClass("Tool") ~= nil
			local plantFrame = CFrame.new(rootPart.Position.X, floorY, rootPart.Position.Z) * self.WakeupUprightRot
			if faceUp then
				-- Rear hip-prop hand on the floor behind & beside hip (prefer unwounded, free arm)
				local propSide = r
				if propSide == 1 and (holdingTool or rightArmWounded) then
					propSide = if not leftArmWounded then -1 else 0
				elseif propSide == -1 and leftArmWounded then
					propSide = if not holdingTool and not rightArmWounded then 1 else 0
				end
				self.WakeupPropSide = propSide
				if propSide ~= 0 then
					local propSpot = plantFrame:PointToWorldSpace(Vector3.new(propSide * 0.92, 0.0, 0.60 - 0.32 * p2))
					local pSh, pEl, pWr = armIK:SolveWorldReach(propSide, propSpot, floorNormal, 0.0, 0.45)
					if pSh and pEl and pWr then
						if propSide == -1 then
							self:_blendOverlayAbsolute(joints.LeftShoulder, pSh, floorBraceBlend * poseBlend)
							self:_blendOverlayAbsolute(joints.LeftElbow, pEl, floorBraceBlend * poseBlend)
							self:_blendOverlayAbsolute(joints.LeftWrist, pWr, floorBraceBlend * poseBlend)
						else
							self:_blendOverlayAbsolute(joints.RightShoulder, pSh, floorBraceBlend * poseBlend)
							self:_blendOverlayAbsolute(joints.RightElbow, pEl, floorBraceBlend * poseBlend)
							self:_blendOverlayAbsolute(joints.RightWrist, pWr, floorBraceBlend * poseBlend)
						end
					end
				end
			else
				local leftSpot = plantFrame:PointToWorldSpace(Vector3.new(-0.96, 0.0, -0.88 + 0.30 * p2))
				local rightSpot = plantFrame:PointToWorldSpace(Vector3.new(0.96, 0.0, -0.78 + 0.30 * p2))

				if not leftArmWounded then
					local lSh, lEl, lWr = armIK:SolveWorldReach(-1, leftSpot, floorNormal, 0.0, -0.95)
					if lSh and lEl and lWr then
						self:_blendOverlayAbsolute(joints.LeftShoulder, lSh, floorBraceBlend * poseBlend)
						self:_blendOverlayAbsolute(joints.LeftElbow, lEl, floorBraceBlend * poseBlend)
						self:_blendOverlayAbsolute(joints.LeftWrist, lWr, floorBraceBlend * poseBlend)
					end
				end
				if not holdingTool and not rightArmWounded then
					local rSh, rEl, rWr = armIK:SolveWorldReach(1, rightSpot, floorNormal, 0.0, -0.95)
					if rSh and rEl and rWr then
						self:_blendOverlayAbsolute(joints.RightShoulder, rSh, floorBraceBlend * poseBlend)
						self:_blendOverlayAbsolute(joints.RightElbow, rEl, floorBraceBlend * poseBlend)
						self:_blendOverlayAbsolute(joints.RightWrist, rWr, floorBraceBlend * poseBlend)
					end
				end
			end
		end
	end
end

function ActiveRagdollController:_triggerBalanceCollapse(reason: string, fallDir: Vector3, addLinearImpulse: boolean)
	local returnMode = self.CurrentMode
	self.OverLeanElapsed = 0.0
	self.SupportFailureElapsed = 0.0
	self:SetMode("FullRagdoll")
	self.IsAutoFallRagdoll = true
	self.AutoFallElapsed = 0.0
	self.AutoFallReturnMode = if returnMode == "FullRagdoll" then "ActiveWalk" else returnMode

	local rootPart = self.RootPart
	if rootPart and rootPart.Parent and fallDir.Magnitude > 0.05 then
		local torqueAxis = Vector3.yAxis:Cross(fallDir.Unit)
		rootPart:ApplyAngularImpulse(torqueAxis * (rootPart.AssemblyMass * 3.6))
		if addLinearImpulse then
			rootPart:ApplyImpulse(fallDir.Unit * (rootPart.AssemblyMass * 2.4))
		end
	end

	local callback = self.OnAutoModeChanged
	if callback then
		callback("FullRagdoll", reason)
	end
end

function ActiveRagdollController:_evaluateOverLean(dt: number): boolean
	local cfg = RagdollConfig.OverLean
	if not cfg.Enabled then
		return false
	end

	-- Exempt seated/driving characters so vehicle tilt or bumps never trigger Over-lean FullRagdoll
	local hum = self.Humanoid
	if
		(hum ~= nil and (hum.Sit or hum.SeatPart ~= nil))
		or self.Character:GetAttribute("IsDrivingVehicle") == true
	then
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
		return false
	end

	-- Exempt active finishers, grounded crouches/kneels, body carries, special weapon attacks/dives, and Stage 2 dive-rolls
	local overLeanAction = self.Character:GetAttribute(SURVIVAL_ATTR.DownedActorAction)
	local weaponOverrideW = self.Character:GetAttribute("WeaponOverrideWeight")
	local specialWeaponActive = self.Character:GetAttribute("WeaponAttacking") == true
		or (typeof(weaponOverrideW) == "number" and weaponOverrideW > 0.15)
	if
		self.FinisherActive
		or self.CarveMonsterActive
		or specialWeaponActive
		or self.Character:GetAttribute("SurvivalProneToggled") == true
		or self.Character:GetAttribute(SURVIVAL_ATTR.IsCarrying) == true
		or overLeanAction == "Revive"
		or overLeanAction == "Rob"
		or overLeanAction == "Reattach"
		or overLeanAction == "CarryPickUp"
		or self:_isBlenderCombatAnimActive("Med_ApplySplint")
		or self:_isBlenderCombatAnimActive("Limb_ReattachSelf")
		or self:_isBlenderCombatAnimActive("Limb_ReattachAlly")
		or self:_isBlenderCombatAnimActive("Carry_PickUp")
		or self:_isBlenderCombatAnimActive("Duel_ShieldBreakStumble")
		or (self.DuelDodgeStage == 2 and self.DuelDodgeDir ~= "None" and self.DuelDodgeElapsed < self.DuelDodgeDuration)
	then
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
		return false
	end

	-- Allow character time to finish standing up and planting feet after recovering from FullRagdoll or Finisher
	if self.PostRecoveryGraceTimer > 0.0 then
		self.PostRecoveryGraceTimer = math.max(0.0, self.PostRecoveryGraceTimer - dt)
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
		return false
	end

	local torso = self.UpperTorso or self.RootPart
	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if not torso or not torso.Parent or not rootPart or not rootPart.Parent then
		return false
	end

	local upVector = torso.CFrame.UpVector
	local upDot = math.clamp(upVector:Dot(Vector3.yAxis), -1.0, 1.0)
	local tiltAngleDeg = math.deg(math.acos(upDot))

	-- Crawling torso is intentionally hunched ~46 deg low over floor; only collapse if actually flipped over
	if self.IsCrawling then
		self.SupportFailureElapsed = 0.0
		if tiltAngleDeg >= 105.0 then
			self.OverLeanElapsed += dt
			if self.OverLeanElapsed >= 0.30 then
				self:_triggerBalanceCollapse("Flipped while crawling", Vector3.zero, false)
				return true
			end
		else
			self.OverLeanElapsed = math.max(0.0, self.OverLeanElapsed - dt * 3.0)
		end
		return false
	end

	local isGrounded = self:_isCharacterGrounded()
	if isGrounded and not self.WasGroundedLastStep then
		self.LandingGraceTimer = cfg.LandingGraceTime
	elseif isGrounded then
		self.LandingGraceTimer = math.max(0.0, self.LandingGraceTimer - dt)
	end
	self.WasGroundedLastStep = isGrounded

	local inStumble = self.InternalState == "Stumble"
	local inLimp = (not inStumble) and (self.EffectiveLimpSide ~= "None")
	local healthyLegs = math.min(self.LeftLegStrength, self.RightLegStrength) > cfg.CriticalSupportStrengthThreshold
	local torsoShielded = self.HitReaction ~= nil
		and self.HitReaction:ShouldShieldStandingStability(self.InternalState, self.LeftLegStrength, self.RightLegStrength)
	local angleLimit = if inStumble
		then cfg.RagdollAngleDeg
		elseif inLimp then cfg.LimpRagdollAngleDeg
		else cfg.ActiveWalkRagdollAngleDeg
	if torsoShielded then
		angleLimit = math.max(angleLimit, 68.0)
	end
	local instantAngleLimit = if inStumble
		then cfg.InstantRagdollAngleDeg
		elseif inLimp then cfg.LimpInstantRagdollAngleDeg
		else cfg.ActiveWalkInstantAngleDeg
	if torsoShielded then
		instantAngleLimit = math.max(instantAngleLimit, 78.0)
	end
	local angleGrace = if inLimp then cfg.LimpGraceTime else cfg.GraceTime

	local angleCollapse = false
	if self.IsFreefalling then
		-- Let Roblox Humanoid Freefall handle normal jumps and drops; only collapse mid-air on an extreme flip
		if tiltAngleDeg >= 85.0 then
			angleCollapse = true
		else
			self.OverLeanElapsed = math.max(0.0, self.OverLeanElapsed - dt * 3.0)
		end
	elseif tiltAngleDeg >= instantAngleLimit then
		angleCollapse = true
	elseif tiltAngleDeg >= angleLimit then
		self.OverLeanElapsed += dt
		if self.OverLeanElapsed >= angleGrace then
			angleCollapse = true
		end
	else
		-- Decay timer rapidly on upright frames so normal wobbles never accumulate into false falls
		self.OverLeanElapsed = math.max(0.0, self.OverLeanElapsed - dt * 2.5)
	end

	-- CoM-vs-foot support collapse uses leg health strength; skip while Torso Shield holds chest-shot stability above 25% vitality
	local supportCollapse = false
	local unsupportedDist = 0.0
	local supportFallDir = Vector3.zero
	local loadedStrength = 1.0
	local hasCriticalWeakLegInActiveWalk = (not inStumble) and not healthyLegs

	if
		cfg.SupportFailureEnabled
		and isGrounded
		and self.LandingGraceTimer <= 0.0
		and not torsoShielded
		and (not inStumble)
		and (inLimp or hasCriticalWeakLegInActiveWalk)
	then
		local minTiltNeeded = if hasCriticalWeakLegInActiveWalk
			then cfg.CriticalActiveWalkMinTiltDeg
			else cfg.LimpSupportMinTiltDeg
		if tiltAngleDeg >= minTiltNeeded then
			local leftFoot = self.LeftFoot
			local rightFoot = self.RightFoot
			if (not leftFoot or not leftFoot.Parent) and self.Character.Parent then
				local lf = self.Character:FindFirstChild("LeftFoot")
				leftFoot = if lf and lf:IsA("BasePart") then lf else nil
				self.LeftFoot = leftFoot
			end
			if (not rightFoot or not rightFoot.Parent) and self.Character.Parent then
				local rf = self.Character:FindFirstChild("RightFoot")
				rightFoot = if rf and rf:IsA("BasePart") then rf else nil
				self.RightFoot = rightFoot
			end

			if leftFoot and leftFoot.Parent and rightFoot and rightFoot.Parent then
				local com = rootPart.AssemblyCenterOfMass
				local rootXZ = Vector3.new(rootPart.Position.X, 0.0, rootPart.Position.Z)
				local comXZ = Vector3.new(com.X, 0.0, com.Z)
				local leftXZ = Vector3.new(leftFoot.Position.X, 0.0, leftFoot.Position.Z)
				local rightXZ = Vector3.new(rightFoot.Position.X, 0.0, rightFoot.Position.Z)

				local seg = rightXZ - leftXZ
				local segLenSq = seg:Dot(seg)
				local footAlpha = if segLenSq > 1e-4 then math.clamp((rootXZ - leftXZ):Dot(seg) / segLenSq, 0.0, 1.0) else 0.5
				local closestRootXZ = leftXZ + seg * footAlpha
				local comAlpha = if segLenSq > 1e-4 then math.clamp((comXZ - leftXZ):Dot(seg) / segLenSq, 0.0, 1.0) else 0.5
				local closestComXZ = leftXZ + seg * comAlpha

				-- Require BOTH feet to be genuinely separated from Root/CoM so hunching in pain never false-ragdolls
				local rootDiffXZ = rootXZ - closestRootXZ
				local comDiffXZ = comXZ - closestComXZ
				local rootOffset = rootDiffXZ.Magnitude
				local comOffset = comDiffXZ.Magnitude
				local diffXZ = if rootOffset < comOffset then rootDiffXZ else comDiffXZ
				local staticOffset = math.min(rootOffset, comOffset)
				local vel = rootPart.AssemblyLinearVelocity
				local velXZ = Vector3.new(vel.X, 0.0, vel.Z)

				-- Strip intentional steering velocity so striding forward never false-triggers at foot-crossing frames
				local unintentionalVelXZ = velXZ
				if self:_isIntentionalSteering(velXZ.Magnitude) and humanoid and humanoid.MoveDirection.Magnitude > 0.05 then
					local moveFlat = Vector3.new(humanoid.MoveDirection.X, 0.0, humanoid.MoveDirection.Z)
					if moveFlat.Magnitude > 0.01 then
						local wishDir = moveFlat.Unit
						local alongWish = math.max(0.0, velXZ:Dot(wishDir))
						unintentionalVelXZ = velXZ - wishDir * alongWish
					end
				end

				local outwardSpeed = 0.0
				if staticOffset > 0.05 then
					supportFallDir = diffXZ / staticOffset
					outwardSpeed = math.max(0.0, unintentionalVelXZ:Dot(supportFallDir))
				end
				unsupportedDist = staticOffset + outwardSpeed * cfg.SupportVelocityLookahead

				loadedStrength = (1.0 - footAlpha) * self.LeftLegStrength + footAlpha * self.RightLegStrength
				local capFactor = cfg.MinLegSupportScale + (1.0 - cfg.MinLegSupportScale) * loadedStrength
				local sustainLimit: number? = nil
				local instantLimit: number? = nil

				if loadedStrength <= cfg.CriticalSupportStrengthThreshold then
					sustainLimit = cfg.CriticalActiveWalkSupportRadius
					instantLimit = cfg.CriticalActiveWalkSupportRadius * 1.38
				elseif inLimp then
					sustainLimit = cfg.LimpSupportRadius * capFactor
					instantLimit = cfg.LimpInstantSupportRadius * capFactor
				end

				if sustainLimit and instantLimit then
					if unsupportedDist >= instantLimit then
						supportCollapse = true
					elseif unsupportedDist >= sustainLimit then
						self.SupportFailureElapsed += dt
						if self.SupportFailureElapsed >= cfg.SupportGraceTime then
							supportCollapse = true
						end
					else
						self.SupportFailureElapsed = math.max(0.0, self.SupportFailureElapsed - dt * 3.0)
					end
				else
					self.SupportFailureElapsed = math.max(0.0, self.SupportFailureElapsed - dt * 3.0)
				end
			end
		else
			self.SupportFailureElapsed = math.max(0.0, self.SupportFailureElapsed - dt * 4.0)
		end
	else
		self.SupportFailureElapsed = math.max(0.0, self.SupportFailureElapsed - dt * 4.0)
	end

	-- Stumble falls when its own balancer says the legs lost the race, not on foot distance (catch steps overshoot it)
	local balanceCollapse = inStumble and isGrounded and not torsoShielded and self.Balance.IsLost
	if balanceCollapse and self.Balance.Capture.Magnitude > 0.05 then
		supportCollapse = true
		supportFallDir = self.Balance.Capture.Unit
	end

	if not angleCollapse and not supportCollapse then
		return false
	end

	local leanHoriz = Vector3.new(upVector.X, 0.0, upVector.Z)
	local fallDir = if supportCollapse and supportFallDir.Magnitude > 0.05
		then supportFallDir
		elseif leanHoriz.Magnitude > 0.05 then leanHoriz.Unit
		else Vector3.zero

	local reason = if balanceCollapse
		then "Lost balance"
		elseif supportCollapse and not angleCollapse then string.format("Leg strength %.0f%% buckled (%.2f st)", loadedStrength * 100.0, unsupportedDist)
		else string.format("Over-lean %.0f deg", tiltAngleDeg)

	self:_triggerBalanceCollapse(reason, fallDir, supportCollapse)
	return true
end

function ActiveRagdollController:_stepAutoFallRecovery(dt: number)
	local cfg = RagdollConfig.OverLean
	if not cfg.AutoRecoverEnabled then
		return
	end

	local humanoid = self.Humanoid
	if not humanoid or humanoid.Health <= 0 then
		self.RagdollElapsed = 0.0
		self.RagdollSettledElapsed = 0.0
		return
	end

	local char = self.Character
	local carriedBy = char:GetAttribute(SURVIVAL_ATTR.BeingCarriedBy)
	local treatedBy = char:GetAttribute(SURVIVAL_ATTR.BeingTreatedBy)
	local isBlockedBySurvival = char:GetAttribute(LimbConfig.IsDeadAttribute) == true
		or char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or (typeof(carriedBy) == "string" and carriedBy ~= "")
		or (typeof(treatedBy) == "string" and treatedBy ~= "")
	if isBlockedBySurvival or (self.HitReaction and not self.HitReaction:CanAutoRecover()) then
		self.RagdollElapsed = 0.0
		self.RagdollSettledElapsed = 0.0
		return
	end

	local bodyRef = self.LowerTorso or self.UpperTorso or self.RootPart
	local vel = if bodyRef and bodyRef.Parent then bodyRef.AssemblyLinearVelocity else Vector3.zero
	local speed = vel.Magnitude

	self.RagdollElapsed += dt
	if self.IsAutoFallRagdoll then
		self.AutoFallElapsed += dt
	end

	if speed <= RagdollConfig.RecoverySettleSpeed then
		self.RagdollSettledElapsed += dt
	else
		self.RagdollSettledElapsed = 0.0
	end

	local bothBroken = self:_requiresCrawl()
	local isManualRagdoll = self.SoftLimitState ~= nil and self.SoftLimitState.mode == "Manual"
	local recoverDelay = if bothBroken
		then RagdollConfig.Crawl.CollapseRecoverDelay
		elseif isManualRagdoll then cfg.ManualAutoRecoverDelay
		else cfg.AutoRecoverDelay

	local settledReady = self.RagdollSettledElapsed >= recoverDelay
	-- Anti-stuck fallback if slope micro-jitter keeps speed slightly above settle threshold while grounded.
	local maxTimeReady = self.RagdollElapsed >= cfg.MaxRagdollDuration
		and speed <= 10.0
		and math.abs(vel.Y) <= 4.0
	if not settledReady and not maxTimeReady then
		return
	end

	local vitRatio = char:GetAttribute(LimbConfig.VitalityRatioAttribute)
	local isLowHp = typeof(vitRatio) == "number" and vitRatio <= LimbConfig.LowHpStumbleThresholdRatio
	local nowSrv = Workspace:GetServerTimeNow()
	local painAttr = char:GetAttribute(SURVIVAL_ATTR.PainStumbleUntil)
	local inPain = typeof(painAttr) == "number" and nowSrv < painAttr
	local exhAttr = char:GetAttribute(SURVIVAL_ATTR.DuelExhaustUntil)
	local inExhaust = typeof(exhAttr) == "number" and nowSrv < exhAttr
	local hasLegLimp = self.EffectiveLimpSide ~= "None"
		or self.HealthLeftBroken
		or self.HealthRightBroken
		or self.HealthLeftSevered
		or self.HealthRightSevered

	local targetMode: RagdollMode
	if bothBroken then
		targetMode = "ActiveWalk"
	elseif self.IsAutoFallRagdoll then
		targetMode = self.AutoFallReturnMode
		-- Promote AutoFall recovery from Stumble -> ActiveWalk if the character is healthy and no longer in Exhaust Shield Break
		if targetMode == "Stumble" and not isLowHp and not inPain and not inExhaust and not hasLegLimp then
			targetMode = "ActiveWalk"
		end
	elseif isLowHp or inPain or inExhaust then
		targetMode = "Stumble"
	else
		targetMode = "ActiveWalk"
	end

	self.IsAutoFallRagdoll = false
	self.AutoFallElapsed = 0.0
	self.RagdollElapsed = 0.0
	self.RagdollSettledElapsed = 0.0
	self:SetMode(targetMode)

	local callback = self.OnAutoModeChanged
	if callback then
		local reason = if bothBroken then "Ngesot (legs broken)" else "Auto-recovered"
		callback(targetMode, reason)
	end
end

function ActiveRagdollController:_stepPreSimulation(dt: number)
	if self.IsDestroyed or not self.Initialized then
		return
	end

	if self:_updateObserverLod(dt) then
		return
	end
	if self.ObserverHalfRateAccumDt > 0.0 then
		dt = math.min(dt + self.ObserverHalfRateAccumDt, 0.1)
		self.ObserverHalfRateAccumDt = 0.0
	end

	self.StepFrameId += 1

	-- Pause balance/ragdoll/locomotion forces while seated in a vehicle so the driver never fights vehicle physics
	local seatedHum = self.Humanoid
	local isSeated = (seatedHum ~= nil and (seatedHum.Sit or seatedHum.SeatPart ~= nil))
		or self.Character:GetAttribute("IsDrivingVehicle") == true
	self:_updateStumbleUpright(
		self.InternalState == "Stumble"
			and not isSeated
			and not self.IsCrawling
			and seatedHum ~= nil
			and seatedHum.Health > 0
	)
	if isSeated then
		self.IsFreefalling = false
		self.FreefallElapsed = 0.0
		self.FreefallPeakDownSpeed = 0.0
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
		return
	end

	self.EnvProbeTimer -= dt
	local runProbe = self.EnvProbeTimer <= 0.0
	if runProbe then
		self.EnvProbeTimer = RagdollConfig.Euphoria.ProbeInterval
	end

	if self.IsLocalOwner then
		self:_sanitizeVelocities()
	end
	self:_updateLocomotionTelemetry(dt)

	-- Expire bullet micro-stagger CatchStep in healthy ActiveWalk so AutoRotate & camera steering never stay permanently locked
	if
		self.IsCatchStepping
		and (
			self.InternalState ~= "Stumble"
			and not (self.IsActiveWalkLimpTuned and self.EffectiveLimpSide ~= "None")
		)
	then
		self.CatchStepHoldTimer -= dt
		if self.CatchStepHoldTimer <= 0.0 or self.InternalState ~= "ActiveWalk" or self:_hasActiveBlenderWorldOverride() then
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			local hum = self.Humanoid
			if self.IsLocalOwner and hum and hum.Parent and hum.Health > 0 then
				if not self.AlsOwnsAutoRotate then
					hum.AutoRotate = self.OriginalAutoRotate
				end
				if self.OwnerMode == "ServerNPC" then
					hum:Move(Vector3.zero, false)
				end
			end
		end
	end

	if self.IsLocalOwner and (self.IsCrawling or self.EffectiveLimpSide ~= "None") and self.Humanoid and self.Humanoid.Jump then
		self.Humanoid.Jump = false
	end

	local state = self.InternalState
	if state == "Recovering" then
		self:_stepRecovery(dt)
	elseif state == "FullRagdoll" then
		if self.IsLocalOwner then
			self:_stepAutoFallRecovery(dt)
		end
	elseif state == "Stumble" or state == "ActiveWalk" then
		local triggeredHighFall = false
		if self.IsLocalOwner and self.IsFreefalling and not self.IsCrawling then
			local rootPart = self.RootPart
			if rootPart and rootPart.Parent then
				self.FreefallElapsed += dt
				local vel = rootPart.AssemblyLinearVelocity
				local downSpeed = math.max(0.0, -vel.Y)
				self.FreefallPeakDownSpeed = math.max(self.FreefallPeakDownSpeed, downSpeed)
				local dropHeight = math.max(0.0, self.FreefallStartY - rootPart.Position.Y)
				local euphCfg = RagdollConfig.Euphoria
				local inPlungeGrace = (self.MeleeSwingActive and self.MeleeComboIndex == 5)
					or os.clock() <= self.MeleePlungeLandGraceUntil
				local midAirDropThreshold = if inPlungeGrace
					then euphCfg.MidAirRagdollDrop + 6.0
					else euphCfg.MidAirRagdollDrop
				local isProne = self.Character:GetAttribute("SurvivalProneToggled") == true
				local weaponOverrideW = self.Character:GetAttribute("WeaponOverrideWeight")
				local specialWeaponActive = self.Character:GetAttribute("WeaponAttacking") == true
					or (typeof(weaponOverrideW) == "number" and weaponOverrideW > 0.15)
				if not isProne and not specialWeaponActive and dropHeight >= midAirDropThreshold and downSpeed >= euphCfg.MidAirRagdollSpeed then
					local flatVel = Vector3.new(vel.X, 0.0, vel.Z)
					local fallDir = if flatVel.Magnitude > 1.0 then flatVel.Unit else Vector3.zero
					self:_triggerBalanceCollapse(string.format("High fall (%.1f st)", dropHeight), fallDir, false)
					triggeredHighFall = true
				end
			end
		end

		if not triggeredHighFall then
			local worldBlenderOverride = not self.IsCrawling and self:_hasLowerBodyWorldOverride()
			if worldBlenderOverride then
				if not self.WasBlenderWorldSuppressingLocomotion then
					self.WasBlenderWorldSuppressingLocomotion = true
					self:_clearProceduralTransforms()
				end
				if self.IsLocalOwner then
					self:_evaluateOverLean(dt)
				end
			else
				self.WasBlenderWorldSuppressingLocomotion = false
				if state == "Stumble" then
					if not self.IsLocalOwner or not self:_evaluateOverLean(dt) then
						if self.IsCrawling then
							self:_stepCrawlMotion(dt)
						else
							self:_stepDrunkStumbleMotion(dt)
						end
					end
				else
					if not self.IsLocalOwner or not self:_evaluateOverLean(dt) then
						if self.IsCrawling then
							self:_stepCrawlMotion(dt)
						elseif self.IsActiveWalkLimpTuned and self.EffectiveLimpSide ~= "None" then
							self:_stepLimpMotion(dt)
						elseif self.IsLocalOwner then
							self:_stepActiveWalkMotion(dt)
						end
					end
				end
			end
		end
	end

	self:_updateSoftLimitTuning(dt)

	if self:_stepBeingDraggedLimp() then
		return
	end

	-- Keep patient completely still while being Revived or having a severed limb reattached (unanchored, velocity damped)
	local treatedAttr = self.Character:GetAttribute(SURVIVAL_ATTR.BeingTreatedBy)
	local isBeingTreated = typeof(treatedAttr) == "string" and treatedAttr ~= ""
	if isBeingTreated then
		self.WasTreatmentFrozen = true
		if self.IsLocalOwner then
			if self.Humanoid and self.Humanoid.Health > 0 then
				self.Humanoid.WalkSpeed = 0.0
			end
			local damp = math.exp(-12.0 * dt)
			if self.RootPart and self.RootPart.Parent and not self.RootPart.Anchored then
				local v = self.RootPart.AssemblyLinearVelocity
				self.RootPart.AssemblyLinearVelocity = Vector3.new(v.X * damp, math.min(v.Y, 0.0), v.Z * damp)
				self.RootPart.AssemblyAngularVelocity *= damp
			end
			if self.InternalState == "FullRagdoll" and self.UpperTorso and self.UpperTorso.Parent and not self.UpperTorso.Anchored then
				local tv = self.UpperTorso.AssemblyLinearVelocity
				self.UpperTorso.AssemblyLinearVelocity = Vector3.new(tv.X * damp, math.min(tv.Y, 0.0), tv.Z * damp)
				self.UpperTorso.AssemblyAngularVelocity *= damp
			end
		end
	elseif self.WasTreatmentFrozen then
		self.WasTreatmentFrozen = false
		if self.IsLocalOwner and self.Humanoid and self.Humanoid.Health > 0 and self.InternalState ~= "Recovering" then
			self.Humanoid.WalkSpeed = if self.IsCrawling then RagdollConfig.Crawl.BaseWalkSpeed else self.OriginalWalkSpeed
		end
	end

	local worldActionActive = self:_stepProceduralWorldActions(dt)
	self:_stepAlsLocomotionLayer(dt)
	if worldActionActive then
		if not self.FinisherActive and self.BlenderStanceMode ~= "None" then
			self:_stopBlenderStanceLayer(0.08)
		end
	else
		self:_stepWeaponAim(dt)
	end
	self:_stepAlsPostWeaponPass(dt, worldActionActive)
	self:_stepCatchFallAndAirborne(dt, runProbe)
	self:_stepWallBrace(dt, runProbe)
	if self.HitReaction then
		self.HitReaction:Step(dt)
	end
	self:_releaseBulletOnlyJoints()
	if self.InternalState == "FullRagdoll" and self.SoftLimitState ~= nil then
		self:_stepSoftLimitRagdoll(dt)
	end
end

function ActiveRagdollController:_beginFloorRecovery(mode: RagdollMode, fromCrawl: boolean)
	-- Restore original BallSocket friction, constraint properties, and HRP alignment before sampling wakeup start pose.
	self:_exitSoftLimitRagdoll()

	local bothBroken = (not fromCrawl) and self:_requiresCrawl()
	local torsoRef = self.UpperTorso or self.RootPart
	local rootPart = self.RootPart

	self.IsRecoveringFromRagdoll = true
	self.WakeupJointsKinematic = false
	self.WakeupAnimateRestored = false
	self.WakeupFloorBraceBlend = 0.0
	self.WakeupPropSide = 0

	if not self.IsLocalOwner then
		-- Read ServerNPC replicated wakeup parameters when present so Client Observers match exact faceUp/roll/heading
		local repFaceUp = self.Character:GetAttribute(WAKEUP_FACE_UP_ATTR)
		local repRollDir = self.Character:GetAttribute(WAKEUP_ROLL_DIR_ATTR)
		local repDur = self.Character:GetAttribute(WAKEUP_DURATION_ATTR)
		local repYaw = self.Character:GetAttribute(WAKEUP_YAW_ATTR)
		local repSeq = self.Character:GetAttribute(WAKEUP_SEQ_ATTR)
		if typeof(repSeq) == "number" and repSeq > self.LastSeenWakeupSeq then
			self.LastSeenWakeupSeq = repSeq
		end

		if fromCrawl then
			self.WakeupFaceUp = false
		elseif typeof(repFaceUp) == "boolean" then
			self.WakeupFaceUp = repFaceUp
		else
			self.WakeupFaceUp = if torsoRef and torsoRef.Parent
				then torsoRef.CFrame.LookVector.Y >= 0.0
				else false
		end

		local maxLegInj = math.max(self.EffectiveLeftInjury, self.EffectiveRightInjury)
		local traumaScale = if self.HitReaction then self.HitReaction:GetRecoveryDurationScale() else 1.0
		if typeof(repDur) == "number" and repDur >= 0.5 then
			self.RecoveryDuration = repDur
		else
			self.RecoveryDuration = if bothBroken
				then (if self.WakeupFaceUp then 1.38 else 1.12)
				else math.clamp(1.55 * (1.0 + maxLegInj * 0.16) * traumaScale, 1.55, 2.15)
		end

		if typeof(repYaw) == "number" then
			self.WakeupUprightRot = CFrame.Angles(0.0, repYaw, 0.0)
		else
			local rawDir = if fromCrawl and rootPart and rootPart.Parent
				then rootPart.CFrame.LookVector
				elseif torsoRef and torsoRef.Parent
				then (if self.WakeupFaceUp then -torsoRef.CFrame.UpVector else torsoRef.CFrame.UpVector)
				else Vector3.new(0.0, 0.0, -1.0)
			local flatDir = Vector3.new(rawDir.X, 0.0, rawDir.Z)
			if flatDir.Magnitude < 0.15 and rootPart and rootPart.Parent then
				local rLook = rootPart.CFrame.LookVector
				flatDir = Vector3.new(rLook.X, 0.0, rLook.Z)
			end
			local yawDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else Vector3.new(0.0, 0.0, -1.0)
			self.WakeupUprightRot = CFrame.lookAt(Vector3.zero, yawDir, Vector3.yAxis)
		end

		self.WakeupStartWorldRot = if rootPart and rootPart.Parent then rootPart.CFrame.Rotation else self.WakeupUprightRot
		self.WakeupStartY = if rootPart and rootPart.Parent then rootPart.Position.Y else 3.0
		self.WakeupAnchorXZ = if rootPart and rootPart.Parent
			then Vector3.new(rootPart.Position.X, 0.0, rootPart.Position.Z)
			else Vector3.zero

		if repRollDir == -1 or repRollDir == 1 then
			self.WakeupRollDir = repRollDir
		elseif self.EffectiveLeftInjury > self.EffectiveRightInjury + 0.05 then
			self.WakeupRollDir = -1
		elseif self.EffectiveRightInjury > self.EffectiveLeftInjury + 0.05 then
			self.WakeupRollDir = 1
		else
			local localRightY = (self.WakeupUprightRot:Inverse() * self.WakeupStartWorldRot).RightVector.Y
			self.WakeupRollDir = if localRightY >= 0.0 then -1 else 1
		end
	else
		self.WakeupFaceUp = if fromCrawl
			then false
			elseif torsoRef and torsoRef.Parent then torsoRef.CFrame.LookVector.Y >= 0.0
			else false

		local maxLegInj = math.max(self.EffectiveLeftInjury, self.EffectiveRightInjury)
		local traumaScale = if self.HitReaction then self.HitReaction:GetRecoveryDurationScale() else 1.0
		self.RecoveryDuration = if bothBroken
			then (if self.WakeupFaceUp then 1.38 else 1.12)
			else math.clamp(1.55 * (1.0 + maxLegInj * 0.16) * traumaScale, 1.55, 2.15)

		local rawDir = if fromCrawl and rootPart and rootPart.Parent
			then rootPart.CFrame.LookVector
			elseif torsoRef and torsoRef.Parent
			then (if self.WakeupFaceUp then -torsoRef.CFrame.UpVector else torsoRef.CFrame.UpVector)
			else Vector3.new(0.0, 0.0, -1.0)
		local flatDir = Vector3.new(rawDir.X, 0.0, rawDir.Z)
		if flatDir.Magnitude < 0.15 and rootPart and rootPart.Parent then
			local rLook = rootPart.CFrame.LookVector
			flatDir = Vector3.new(rLook.X, 0.0, rLook.Z)
		end
		local yawDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else Vector3.new(0.0, 0.0, -1.0)
		self.WakeupUprightRot = CFrame.lookAt(Vector3.zero, yawDir, Vector3.yAxis)
		local wakeupYaw = math.atan2(-yawDir.X, -yawDir.Z)

		if fromCrawl then
			-- Crawling characters start flat prone on their belly so the push-up lifts naturally off the floor
			self.WakeupStartWorldRot = self.WakeupUprightRot * CFrame.Angles(-1.12, 0.0, 0.0)
			local crawlFloorY = if rootPart and rootPart.Parent then rootPart.Position.Y - 1.0 else 0.0
			if rootPart and rootPart.Parent then
				local floorHit = castWakeupFloor(rootPart.Position + Vector3.new(0.0, 3.0, 0.0), self.FloorRayParams)
				if floorHit then
					crawlFloorY = floorHit.Position.Y
				end
			end
			self.WakeupStartY = crawlFloorY + 0.85
		else
			self.WakeupStartWorldRot = if rootPart and rootPart.Parent
				then rootPart.CFrame.Rotation
				else self.WakeupUprightRot
			self.WakeupStartY = if rootPart and rootPart.Parent then rootPart.Position.Y else 3.0
		end

		self.WakeupAnchorXZ = if rootPart and rootPart.Parent
			then Vector3.new(rootPart.Position.X, 0.0, rootPart.Position.Z)
			else Vector3.zero

		-- Plant the healthier leg forward as the weight-bearing sprinter lunge leg (leadSide = -WakeupRollDir)
		if self.EffectiveLeftInjury > self.EffectiveRightInjury + 0.05 then
			self.WakeupRollDir = -1
		elseif self.EffectiveRightInjury > self.EffectiveLeftInjury + 0.05 then
			self.WakeupRollDir = 1
		else
			local localRightY = (self.WakeupUprightRot:Inverse() * self.WakeupStartWorldRot).RightVector.Y
			self.WakeupRollDir = if localRightY >= 0.0 then -1 else 1
		end

		if self.OwnerMode == "ServerNPC" then
			local prevSeq = self.Character:GetAttribute(WAKEUP_SEQ_ATTR)
			local nextSeq = (if typeof(prevSeq) == "number" then prevSeq else 0) + 1
			self.LastSeenWakeupSeq = nextSeq
			self.Character:SetAttribute(WAKEUP_FACE_UP_ATTR, self.WakeupFaceUp)
			self.Character:SetAttribute(WAKEUP_ROLL_DIR_ATTR, self.WakeupRollDir)
			self.Character:SetAttribute(WAKEUP_DURATION_ATTR, self.RecoveryDuration)
			self.Character:SetAttribute(WAKEUP_YAW_ATTR, wakeupYaw)
			self.Character:SetAttribute(WAKEUP_SEQ_ATTR, nextSeq)
		end

		if fromCrawl then
			self:_applyHumanoidPhysicsState(true)
		end

		if rootPart and rootPart.Parent then
			-- Keep HRP unanchored and driven via AlignPosition + AlignOrientation for smooth 60 FPS replication
			rootPart.Anchored = false
			rootPart.CanCollide = false
			rootPart.AssemblyAngularVelocity = Vector3.zero
			rootPart.AssemblyLinearVelocity = Vector3.zero
			local startPos = if fromCrawl
				then Vector3.new(self.WakeupAnchorXZ.X, self.WakeupStartY, self.WakeupAnchorXZ.Z)
				else rootPart.Position
			self:_ensureWakeupAligners(startPos, self.WakeupStartWorldRot)
			for _, joint in self.Joints do
				if joint.Group ~= "Root" and joint.Part.Parent then
					joint.Part.CanCollide = false
				end
			end
		end

		local hum = self.Humanoid
		if hum and hum.Health > 0 then
			hum.WalkSpeed = 0.0
			hum.AutoRotate = false
		end
	end

	self.RecoveryTargetMode = mode
	self.InternalState = "Recovering"
	self.RecoveryAlpha = 0.0
	self.RecoveryElapsed = 0.0
	if self.IsLocalOwner and self.Character:GetAttribute("ActiveRagdollRecovering") ~= true then
		self.Character:SetAttribute("ActiveRagdollRecovering", true)
	end
	if self.OnStatusChanged then
		self.OnStatusChanged()
	end
end

end
