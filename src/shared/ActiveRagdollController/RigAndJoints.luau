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
local Muscle = require(script.Parent.Muscle)
local SoftLimitRig = require(script.Parent.SoftLimitRig)

type RagdollMode = Types.RagdollMode
type InternalState = Types.InternalState
type JointGroup = Types.JointGroup
type JointGroupTuning = Types.JointGroupTuning
type LimpSide = Types.LimpSide
type ControllerOwnerMode = Types.ControllerOwnerMode
type MuscleMode = Types.MuscleMode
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

local function resolveBallSocketConstraint(constraint: AnimationConstraint): BallSocketConstraint?
	local parent = constraint.Parent
	local attachment0 = constraint.Attachment0
	local attachment1 = constraint.Attachment1
	if not parent or not attachment0 or not attachment1 then
		return nil
	end

	for _, child in parent:GetChildren() do
		if child:IsA("BallSocketConstraint")
			and child.Attachment0 == attachment0
			and child.Attachment1 == attachment1
		then
			return child
		end
	end
	return nil
end

local function computeLimitRamp(currentDeg: number, limitDeg: number, startZoneFraction: number): number
	if limitDeg <= 0.0 or startZoneFraction <= 0.0 then
		return 0.0
	end
	local startDeg = limitDeg * (1.0 - math.clamp(startZoneFraction, 0.01, 0.95))
	local rampRange = math.max(limitDeg - startDeg, 0.001)
	return math.clamp((currentDeg - startDeg) / rampRange, 0.0, 1.0)
end

local function resolveSoftLimitRamp(joint: TrackedJoint): number
	local socket = joint.Socket
	local attachment0 = joint.Constraint.Attachment0
	local attachment1 = joint.Constraint.Attachment1
	if not socket or not socket.LimitsEnabled or not attachment0 or not attachment1 then
		return 0.0
	end

	local relative = attachment0.WorldCFrame:ToObjectSpace(attachment1.WorldCFrame)
	local _, totalAngle = relative:ToAxisAngle()
	local coneRamp = computeLimitRamp(
		math.deg(totalAngle),
		socket.UpperAngle,
		RagdollConfig.SoftLimit.StartZoneFraction
	)

	if not socket.TwistLimitsEnabled then
		return coneRamp
	end

	local _, _, twistAngle = relative:ToEulerAnglesYXZ()
	local twistDeg = math.deg(math.abs(twistAngle))
	local twistLimit = math.max(socket.TwistUpperAngle, -socket.TwistLowerAngle)
	local twistRamp = computeLimitRamp(
		twistDeg,
		twistLimit,
		RagdollConfig.SoftLimit.StartZoneFraction
	)
	return math.max(coneRamp, twistRamp)
end

return function(ActiveRagdollController: ActiveRagdollControllerImpl)
function ActiveRagdollController:_waitForRigReady(): boolean
	local character = self.Character
	local deadline = os.clock() + RagdollConfig.SpawnWaitTimeout

	if not RigUtils.WaitForWorkspaceParent(character, RagdollConfig.SpawnWaitTimeout) or self.IsDestroyed then
		return false
	end

	local remaining = math.max(deadline - os.clock(), 0.1)
	local humanoid = character:WaitForChild("Humanoid", remaining)
	if self.IsDestroyed or not humanoid or not humanoid:IsA("Humanoid") then
		return false
	end

	remaining = math.max(deadline - os.clock(), 0.1)
	local rootPart = character:WaitForChild("HumanoidRootPart", remaining)
	local lowerTorso = character:WaitForChild("LowerTorso", remaining)
	if
		self.IsDestroyed
		or not rootPart
		or not rootPart:IsA("BasePart")
		or not lowerTorso
		or not lowerTorso:IsA("BasePart")
	then
		return false
	end

	remaining = math.max(deadline - os.clock(), 0.1)
	local rootJoint = lowerTorso:WaitForChild("Root", remaining)
	if self.IsDestroyed or not rootJoint or not rootJoint:IsA("AnimationConstraint") then
		warn(
			"[ActiveRagdollController] LowerTorso.Root is not an AnimationConstraint on "
				.. character.Name
				.. ". Ensure StarterPlayer.AvatarJointUpgrade is Enabled."
		)
		return false
	end

	self.Humanoid = humanoid
	self.RootPart = rootPart
	self.LowerTorso = lowerTorso
	local upperTorso = character:FindFirstChild("UpperTorso")
	self.UpperTorso = if upperTorso and upperTorso:IsA("BasePart") then upperTorso else nil
	local leftFoot = character:FindFirstChild("LeftFoot")
	self.LeftFoot = if leftFoot and leftFoot:IsA("BasePart") then leftFoot else nil
	local rightFoot = character:FindFirstChild("RightFoot")
	self.RightFoot = if rightFoot and rightFoot:IsA("BasePart") then rightFoot else nil
	self.FootIK = ProceduralFootIK.new(character, rootPart, lowerTorso)
	self.ArmIK = ProceduralArmIK.new(character)
	self.OriginalRootCanCollide = rootPart.CanCollide
	local isDummyChar = character:GetAttribute("IsDummy") == true
	self.OriginalAutoRotate = if isDummyChar then false else true
	if self.IsLocalOwner and not isDummyChar and not humanoid.AutoRotate then
		humanoid.AutoRotate = true
	end
	self.OriginalWalkSpeed = humanoid.WalkSpeed
	self.OriginalHipHeight = humanoid.HipHeight

	local sessionAttr = character:GetAttribute(RagdollConfig.SessionAttributeName)
	if typeof(sessionAttr) == "number" then
		self.SessionId = sessionAttr
	end

	-- Fallback-apply anatomical part weights only on local owned character
	if self.IsLocalOwner and character:GetAttribute(RagdollConfig.PhysicalWeightsAttributeName) ~= true then
		RagdollConfig.ApplyBodyWeights(character)
	end

	self:_probeBetaProperties(rootJoint)
	return true
end

function ActiveRagdollController:_probeBetaProperties(constraint: AnimationConstraint)
	if self.BetaProbed then
		return
	end
	self.BetaProbed = true

	self.BetaSupport = {
		AngularStrength = probeProperty(constraint, "AngularStrength"),
		AngularDamping = probeProperty(constraint, "AngularDamping"),
		LinearStrength = probeProperty(constraint, "LinearStrength"),
		LinearDamping = probeProperty(constraint, "LinearDamping"),
	}
end

function ActiveRagdollController:_ensureRootNoCollision(): boolean
	if not self.IsLocalOwner then
		return true
	end
	local rootPart = self.RootPart
	local lowerTorso = self.LowerTorso
	if not rootPart or not lowerTorso then
		return false
	end

	local suffix = if self.OwnerMode == "ServerNPC" then "" else "_Client"
	local collector: { NoCollisionConstraint }? = if self.OwnerMode == "LocalPlayer"
		then self.ClientFallbackNoCollides
		else nil
	RigUtils.EnsureCharacterNoCollisions(self.Character, rootPart, lowerTorso, suffix, collector)
	return true
end

function ActiveRagdollController:_registerConstraint(constraint: AnimationConstraint)
	if self.IsDestroyed or self.Joints[constraint] then
		return
	end

	local limbPart = resolveJointPart(constraint)
	-- Ignore cosmetic/accessory sub-part constraints (e.g. SHDShoulderLampArm under UpperTorso) that are not direct R15 limbs.
	if not limbPart or limbPart.Parent ~= self.Character then
		return
	end

	local group = resolveJointGroup(constraint, limbPart)
	local legSide = resolveJointLegSide(constraint, limbPart)
	local walkTuning = self:_getEffectiveTuning("ActiveWalk", group)

	local tracked: TrackedJoint = {
		Constraint = constraint,
		Socket = resolveBallSocketConstraint(constraint),
		Part = limbPart,
		Group = group,
		LegSide = legSide,
		OriginalIsKinematic = constraint.IsKinematic,
		OriginalMaxTorque = if constraint.MaxTorque > 0 then constraint.MaxTorque else walkTuning.MaxTorque,
		OriginalMaxForce = if constraint.MaxForce > 0 then constraint.MaxForce else walkTuning.MaxForce,
		OriginalCanCollide = limbPart.CanCollide,
		CurrentIsKinematic = constraint.IsKinematic,
		CurrentTorque = walkTuning.MaxTorque,
		CurrentForce = walkTuning.MaxForce,
		CurrentAngularStrength = walkTuning.AngularStrength,
		CurrentAngularDamping = walkTuning.AngularDamping,
		CurrentLinearStrength = walkTuning.LinearStrength,
		CurrentLinearDamping = walkTuning.LinearDamping,
		BaseTorque = walkTuning.MaxTorque,
		BaseForce = walkTuning.MaxForce,
		BaseAngularStrength = walkTuning.AngularStrength,
		BaseAngularDamping = walkTuning.AngularDamping,
		BaseLinearStrength = walkTuning.LinearStrength,
		BaseLinearDamping = walkTuning.LinearDamping,
		SoftLimitRamp = 0.0,
		LastAppliedOffset = CFrame.identity,
		LastWrittenTransform = nil,
		WasAbsoluteOverride = false,
		LastStepFrameId = 0,
	}

	self.Joints[constraint] = tracked
	if not self.JointsByName[constraint.Name] then
		self.JointsByName[constraint.Name] = tracked
	end

	if not table.find(self.BodyParts, limbPart) then
		table.insert(self.BodyParts, limbPart)
	end

	-- Apply active mode immediately if this joint arrived after initial scan (custom/streamed rig)
	if self.Initialized then
		local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
			self:_resolveJointParams(self.CurrentMode, tracked)
		local preset = RagdollConfig.Presets[self.CurrentMode]
		self:_writeConstraintTuning(tracked, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
		if group ~= "Root" then
			limbPart.CanCollide = if limbPart:GetAttribute("LimbSevered") == true
				then false
				elseif preset.EnableLimbCollisions then true
				else tracked.OriginalCanCollide
		end
	end
end


function ActiveRagdollController:_resolveJointParams(
	mode: RagdollMode,
	joint: TrackedJoint
): (boolean, number, number, number, number, number, number)
	if mode ~= "FullRagdoll" and joint.Group == "UpperLimbs" and self.HitReaction then
		local isKin, mT, mF, aS, aD, lS, lD = self.HitReaction:GetArmJointOverride(joint.Constraint.Name)
		if isKin ~= nil and mT ~= nil and mF ~= nil and aS ~= nil and aD ~= nil and lS ~= nil and lD ~= nil then
			return isKin, mT, mF, aS, aD, lS, lD
		end
	end

	-- Keep upper body firm during Blender Duel_ShieldBreakStumble while Root & Legs run physical Euphoria Stumble
	if mode == "Stumble" and (joint.Group == "Core" or joint.Group == "UpperLimbs") and self:_isBlenderCombatAnimActive("Duel_ShieldBreakStumble") then
		local sbTuning = if joint.Group == "Core"
			then RagdollConfig.Presets.ActiveWalk.Core
			else RagdollConfig.Presets.ActiveWalk.UpperLimbs
		return sbTuning.IsKinematic,
			sbTuning.MaxTorque,
			sbTuning.MaxForce,
			sbTuning.AngularStrength,
			sbTuning.AngularDamping,
			sbTuning.LinearStrength,
			sbTuning.LinearDamping
	end

	-- Keep ONLY active weapon arm and Neck firm/kinematic while stumbling with a Tool equipped so Waist stays free to stumble naturally
	if mode == "Stumble" and self.Character:FindFirstChildOfClass("Tool") ~= nil then
		local activeArmSide = if self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left" then -1 else 1
		if joint.Group == "UpperLimbs" and isArmJointOnSide(joint.Constraint.Name, activeArmSide) then
			local aimTuning = RagdollConfig.Presets.ActiveWalk.UpperLimbs
			return aimTuning.IsKinematic,
				aimTuning.MaxTorque,
				aimTuning.MaxForce,
				aimTuning.AngularStrength,
				aimTuning.AngularDamping,
				aimTuning.LinearStrength,
				aimTuning.LinearDamping
		elseif joint.Constraint.Name == "Neck" then
			local headTuning = RagdollConfig.Presets.ActiveWalk.Core
			return headTuning.IsKinematic,
				headTuning.MaxTorque,
				headTuning.MaxForce,
				headTuning.AngularStrength,
				headTuning.AngularDamping,
				headTuning.LinearStrength,
				headTuning.LinearDamping
		end
	end

	local tuning = if mode == "ActiveWalk" and self.IsActiveWalkLimpTuned and joint.Group ~= "Root"
		then RagdollConfig.Limp[joint.Group]
		else self:_getEffectiveTuning(mode, joint.Group)

	local maxTorque = tuning.MaxTorque
	local angStrength = tuning.AngularStrength
	local angDamping = tuning.AngularDamping

	-- In physics-driven Stumble, scale each leg's joint strength directly by that leg's remaining HP capacity
	if mode == "Stumble" and joint.LegSide ~= 0 then
		local legStrength = if joint.LegSide == -1 then self.LeftLegStrength else self.RightLegStrength
		local scale = 0.22 + 0.78 * legStrength
		maxTorque *= scale
		angStrength *= scale
		angDamping *= (0.45 + 0.55 * scale)
	end

	return tuning.IsKinematic, maxTorque, tuning.MaxForce, angStrength, angDamping, tuning.LinearStrength, tuning.LinearDamping
end

function ActiveRagdollController:_getEffectiveTuning(mode: RagdollMode, group: JointGroup): JointGroupTuning
	if group == "Root" and mode ~= "FullRagdoll" and RagdollConfig.SoftRootSwayEnabled then
		if self:_ensureRootNoCollision() then
			return RagdollConfig.SoftRootSwayTuning
		end
	end

	local preset = RagdollConfig.Presets[mode]
	return preset[group]
end

function ActiveRagdollController:_writeConstraintTuning(
	joint: TrackedJoint,
	isKinematic: boolean,
	maxTorque: number,
	maxForce: number,
	angStrength: number,
	angDamping: number,
	linStrength: number,
	linDamping: number
)
	local constraint = joint.Constraint
	if not constraint.Parent then
		return
	end

	-- Guardrail: Root never drops to 0 torque or 0 force in any mode
	local safeTorque = if joint.Group == "Root" then math.max(maxTorque, 1000) else math.max(maxTorque, 0)
	local safeForce = if joint.Group == "Root" then math.max(maxForce, 50000) else math.max(maxForce, 1000)
	local beta = self.BetaSupport
	-- Anti-explosion guardrail: Beta soft-constraint damping is dimensionless zeta (~1.0 = critical), legacy PD uses larger gains
	local minAngDamp = if beta.AngularDamping then 0.05 else 1.0
	local minLinDamp = if beta.LinearDamping then 0.05 else 10.0
	local safeAngDamping = if safeTorque > 0 then math.max(angDamping, minAngDamp) else angDamping
	local safeLinDamping = if safeForce > 0 then math.max(linDamping, minLinDamp) else linDamping

	joint.BaseTorque = maxTorque
	joint.BaseForce = maxForce
	joint.BaseAngularStrength = angStrength
	joint.BaseAngularDamping = angDamping
	joint.BaseLinearStrength = linStrength
	joint.BaseLinearDamping = linDamping

	local softLimit = RagdollConfig.SoftLimit
	local ramp = if softLimit.Enabled and not isKinematic then joint.SoftLimitRamp else 0.0
	local torqueWithRamp = safeTorque * (1.0 + ramp * (softLimit.TorqueMultiplier - 1.0))
	local angStrengthWithRamp = angStrength * (1.0 + ramp * (softLimit.StrengthMultiplier - 1.0))
	local angDampingWithRamp = safeAngDamping * (1.0 + ramp * (softLimit.DampingMultiplier - 1.0))
	local clampedLinStrength = linStrength
	local clampedLinDamping = safeLinDamping

	-- Normalized Beta soft-constraint gains become solver-unstable above 1.0 (60 Hz) on active non-kinematic joints.
	if not isKinematic then
		if beta.AngularStrength then
			angStrengthWithRamp = math.clamp(angStrengthWithRamp, 0.0, 1.0)
		end
		if beta.AngularDamping then
			angDampingWithRamp = math.clamp(angDampingWithRamp, minAngDamp, 1.0)
		end
		if beta.LinearStrength then
			clampedLinStrength = math.clamp(clampedLinStrength, 0.0, 1.0)
		end
		if beta.LinearDamping then
			clampedLinDamping = math.clamp(clampedLinDamping, minLinDamp, 1.0)
		end
	end

	constraint.IsKinematic = isKinematic
	constraint.MaxTorque = torqueWithRamp
	constraint.MaxForce = safeForce

	local dynamicConstraint = constraint :: any
	if beta.AngularStrength then
		dynamicConstraint.AngularStrength = angStrengthWithRamp
	end
	if beta.AngularDamping then
		dynamicConstraint.AngularDamping = angDampingWithRamp
	end
	if beta.LinearStrength then
		dynamicConstraint.LinearStrength = clampedLinStrength
	end
	if beta.LinearDamping then
		dynamicConstraint.LinearDamping = clampedLinDamping
	end

	joint.CurrentIsKinematic = isKinematic
	joint.CurrentTorque = torqueWithRamp
	joint.CurrentForce = safeForce
	joint.CurrentAngularStrength = angStrengthWithRamp
	joint.CurrentAngularDamping = angDampingWithRamp
	joint.CurrentLinearStrength = clampedLinStrength
	joint.CurrentLinearDamping = clampedLinDamping
end

function ActiveRagdollController:_updateSoftLimitTuning(dt: number)
	if self.SoftLimitState ~= nil then
		return
	end
	if not RagdollConfig.SoftLimit.Enabled then
		return
	end

	local smoothingAlpha = 1.0 - math.exp(-RagdollConfig.SoftLimit.SmoothingRate * math.max(dt, 0.0))
	for _, joint in self.Joints do
		local targetRamp = if joint.CurrentIsKinematic then 0.0 else resolveSoftLimitRamp(joint)
		joint.SoftLimitRamp += (targetRamp - joint.SoftLimitRamp) * smoothingAlpha
		if math.abs(targetRamp - joint.SoftLimitRamp) < 0.001 then
			joint.SoftLimitRamp = targetRamp
		end

		self:_writeConstraintTuning(
			joint,
			joint.CurrentIsKinematic,
			joint.BaseTorque,
			joint.BaseForce,
			joint.BaseAngularStrength,
			joint.BaseAngularDamping,
			joint.BaseLinearStrength,
			joint.BaseLinearDamping
		)
	end
end

function ActiveRagdollController:_resolveSoftLimitMuscleMode(explicitMode: MuscleMode?): MuscleMode
	local humanoid = self.Humanoid
	if
		self.Character:GetAttribute(LimbConfig.IsDeadAttribute) == true
		or self.Character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or (humanoid ~= nil and humanoid.Health <= 0)
	then
		return "Dead"
	end
	if explicitMode == "Manual" or explicitMode == "Impact" or explicitMode == "Dead" then
		return explicitMode
	end
	if self.IsAutoFallRagdoll then
		return "Impact"
	end
	local triggerAttr = self.Character:GetAttribute("ActiveRagdollTrigger")
	if triggerAttr == "Manual" or triggerAttr == "Impact" or triggerAttr == "Dead" then
		return triggerAttr :: MuscleMode
	end
	return "Impact"
end

function ActiveRagdollController:_enterSoftLimitRagdoll(muscleMode: MuscleMode)
	if not self.IsLocalOwner then
		return
	end

	local existing = self.SoftLimitState
	if existing then
		if existing.mode == muscleMode then
			return
		end
		local prevMuscle = existing.muscle
		existing.mode = muscleMode
		existing.enterTime = os.clock()
		if muscleMode == "Dead" and prevMuscle > 0 then
			existing.deathMuscleFrom = prevMuscle
			existing.muscle = prevMuscle
		else
			existing.deathMuscleFrom = nil
			existing.muscle = Muscle.strength(muscleMode, 0)
		end
		return
	end

	local joints, rootAc = SoftLimitRig.collect(self.Character)
	local initialMuscle = Muscle.strength(muscleMode, 0)
	local saved = SoftLimitRig.enter(self.Character, joints, rootAc, initialMuscle, self.BetaSupport)
	self.SoftLimitState = {
		character = self.Character,
		joints = joints,
		rootAc = rootAc,
		saved = saved,
		mode = muscleMode,
		enterTime = os.clock(),
		muscle = initialMuscle,
		deathMuscleFrom = nil,
		betaSupport = self.BetaSupport,
	}
end

function ActiveRagdollController:_exitSoftLimitRagdoll()
	local state = self.SoftLimitState
	if not state then
		return
	end
	self.SoftLimitState = nil

	if not self.IsLocalOwner then
		return
	end

	-- Match HRP transform to live LowerTorso before Root becomes kinematic again so exit/recovery never pops.
	local rootPart = self.RootPart
	local lowerTorso = self.LowerTorso
	if rootPart and rootPart.Parent and lowerTorso and lowerTorso.Parent and not rootPart.Anchored then
		-- LowerTorso can be stale right after physics ownership moves (drag drop); following it would teleport the body
		if (lowerTorso.Position - rootPart.Position).Magnitude <= 3.0 * math.max(rootPart.Size.Y / 2.0, 1.0) then
			rootPart.CFrame = lowerTorso.CFrame
		end
	end

	SoftLimitRig.exit(state.saved)
end

function ActiveRagdollController:_stepSoftLimitRagdoll(dt: number)
	if not self.IsLocalOwner then
		return
	end
	local state = self.SoftLimitState
	if not state then
		return
	end

	local humanoid = self.Humanoid
	local isDeadNow = self.Character:GetAttribute(LimbConfig.IsDeadAttribute) == true
		or self.Character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or (humanoid ~= nil and humanoid.Health <= 0)
	if isDeadNow and state.mode ~= "Dead" then
		local prevMuscle = state.muscle
		state.mode = "Dead"
		state.enterTime = os.clock()
		if prevMuscle > 0 then
			state.deathMuscleFrom = prevMuscle
		else
			state.deathMuscleFrom = nil
		end
	end

	local poseOverrideJoints: { [string]: boolean }? = nil
	if state.mode ~= "Dead" then
		for joint in self.BulletTouchedJoints do
			if joint.LastStepFrameId == self.StepFrameId then
				if not poseOverrideJoints then
					poseOverrideJoints = {}
				end
				(poseOverrideJoints :: { [string]: boolean })[joint.Constraint.Name] = true
			end
		end
	end

	SoftLimitRig.step(state, dt, poseOverrideJoints)
end

function ActiveRagdollController:_setAnimateScriptEnabled(enabled: boolean)
	if not self.IsLocalOwner then
		return
	end
	-- Treatment A: keep stock Roblox Animate permanently disabled while ALS owns locomotion (only restore on Destroy)
	local alsOverride = RagdollConfig.AlsLocomotion.Enabled
		and RagdollConfig.AlsLocomotion.OverrideAnimateScript
		and not self.IsDestroyed
	local effectiveEnabled = if alsOverride then false else enabled

	local animate = self.Character:FindFirstChild("Animate")
	if animate and animate:IsA("BaseScript") then
		if not effectiveEnabled then
			if animate.Enabled then
				animate.Enabled = false
				self.AnimateDisabledByRagdoll = true
			end
		elseif self.AnimateDisabledByRagdoll then
			self.AnimateDisabledByRagdoll = false
			animate.Enabled = true
		end
	elseif effectiveEnabled then
		self.AnimateDisabledByRagdoll = false
	end

	if not effectiveEnabled then
		local animator = self:_getAnimator()
		if animator then
			-- Shared.AlsController owns Idle/Movement tracks for the local player and is not in BlenderOwnedTrackSet
			local alsOwnsLocomotion = self.IsLocalPlayer and self.Character:GetAttribute("ALSStance") ~= nil
			for _, playing in animator:GetPlayingAnimationTracks() do
				if not self.BlenderOwnedTrackSet[playing] then
					local prio = playing.Priority
					local isStoppablePrio = if alsOwnsLocomotion
						then prio == Enum.AnimationPriority.Core
						else (
							prio == Enum.AnimationPriority.Core
							or prio == Enum.AnimationPriority.Idle
							or prio == Enum.AnimationPriority.Movement
						)
					if isStoppablePrio then
						pcall(function()
							playing:Stop(0.05)
						end)
					end
				end
			end
		end
	end
end

function ActiveRagdollController:_applyHumanoidPhysicsState(enabled: boolean)
	if not self.IsLocalOwner then
		return
	end
	local humanoid = self.Humanoid
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	if enabled then
		humanoid.AutoRotate = false
		humanoid:Move(Vector3.zero, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Running, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Landed, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)

		self:_setAnimateScriptEnabled(false)
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			local instantStop = self.Character:GetAttribute(LimbConfig.IsDeadAttribute) == true
				or self.Character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
			local fadeSec = if instantStop then 0.0 else 0.10
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(fadeSec)
			end
		end
	else
		-- Keep FallingDown and Ragdoll disabled during GettingUp so Humanoid never stalls flat on the floor
		humanoid.PlatformStand = false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Landed, true)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Running, true)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
		self:_syncJumpPermission()
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

function ActiveRagdollController:_ensureWakeupAligners(targetPos: Vector3, targetRot: CFrame)
	local rootPart = self.RootPart
	if not rootPart or not rootPart.Parent then
		return
	end

	local rootAtt: Attachment? = nil
	local rootJoint = self.JointsByName.Root
	if rootJoint and rootJoint.Constraint.Attachment0 and rootJoint.Constraint.Attachment0.Parent == rootPart then
		rootAtt = rootJoint.Constraint.Attachment0
	else
		local existing = rootPart:FindFirstChild("RootAttachment")
		if existing and existing:IsA("Attachment") then
			rootAtt = existing
		else
			rootAtt = rootPart:FindFirstChildOfClass("Attachment")
		end
	end
	if not rootAtt then
		return
	end

	-- Unanchored AlignPosition + AlignOrientation smoothly drive HRP at 60 FPS without anchored replication jitter
	local alignPos = self.WakeupAlignPos
	if not alignPos or not alignPos.Parent then
		alignPos = Instance.new("AlignPosition")
		alignPos.Name = "ActiveRagdollWakeupAlignPos"
		alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
		alignPos.Attachment0 = rootAtt
		alignPos.RigidityEnabled = false
		alignPos.MaxForce = 80000
		alignPos.MaxVelocity = 24
		alignPos.Responsiveness = 32
		alignPos.Parent = rootPart
		self.WakeupAlignPos = alignPos
	end
	alignPos.Position = targetPos

	local alignOri = self.WakeupAlignOri
	if not alignOri or not alignOri.Parent then
		alignOri = Instance.new("AlignOrientation")
		alignOri.Name = "ActiveRagdollWakeupAlignOri"
		alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
		alignOri.Attachment0 = rootAtt
		alignOri.RigidityEnabled = false
		alignOri.MaxTorque = 80000
		alignOri.MaxAngularVelocity = 16
		alignOri.Responsiveness = 28
		alignOri.Parent = rootPart
		self.WakeupAlignOri = alignOri
	end
	alignOri.CFrame = targetRot
end

function ActiveRagdollController:_clearWakeupAligners()
	if self.WakeupAlignPos then
		self.WakeupAlignPos:Destroy()
		self.WakeupAlignPos = nil
	end
	if self.WakeupAlignOri then
		self.WakeupAlignOri:Destroy()
		self.WakeupAlignOri = nil
	end
end

-- Avatar Joint Upgrade (AJU) native IKControls mounted under Humanoid (honors native BallSocketConstraint limits)
function ActiveRagdollController:_ensureAjuHeadLookIK(): (IKControl?, Attachment?)
	local hum = self.Humanoid
	local terrain = Workspace.Terrain
	if not hum or not hum.Parent or not terrain or not hum:FindFirstChildOfClass("Animator") then
		return nil, nil
	end
	local upper = self.Character:FindFirstChild("UpperTorso")
	local head = self.Character:FindFirstChild("Head")
	if not upper or not upper:IsA("BasePart") or not head or not head:IsA("BasePart") or head:GetAttribute("LimbSevered") == true then
		return nil, nil
	end
	if not self.AjuHeadTargetAtt or not self.AjuHeadTargetAtt.Parent then
		local att = Instance.new("Attachment")
		att.Name = "AJU_IKHeadTarget"
		att.Parent = terrain
		self.AjuHeadTargetAtt = att
	end
	if not self.AjuHeadLookIK or not self.AjuHeadLookIK.Parent then
		local ik = Instance.new("IKControl")
		ik.Name = "AJU_HeadLookIK"
		ik.Type = Enum.IKControlType.LookAt
		ik.ChainRoot = upper
		ik.EndEffector = head
		ik.Target = self.AjuHeadTargetAtt
		ik.Weight = 0.0
		ik.SmoothTime = 0.08
		ik.Priority = 4
		ik.Enabled = false
		ik.Parent = hum
		self.AjuHeadLookIK = ik
	end
	return self.AjuHeadLookIK, self.AjuHeadTargetAtt
end

function ActiveRagdollController:_ensureAjuHandIK(leftHanded: boolean): (IKControl?, Attachment?)
	local hum = self.Humanoid
	local terrain = Workspace.Terrain
	if not hum or not hum.Parent or not terrain or not hum:FindFirstChildOfClass("Animator") then
		return nil, nil
	end
	local rootName = if leftHanded then "LeftUpperArm" else "RightUpperArm"
	local handName = if leftHanded then "LeftHand" else "RightHand"
	local chainRoot = self.Character:FindFirstChild(rootName)
	local endEff = self.Character:FindFirstChild(handName)
	if
		not chainRoot
		or not chainRoot:IsA("BasePart")
		or not endEff
		or not endEff:IsA("BasePart")
		or chainRoot:GetAttribute("LimbSevered") == true
		or endEff:GetAttribute("LimbSevered") == true
	then
		return nil, nil
	end
	if not self.AjuHandTargetAtt or not self.AjuHandTargetAtt.Parent then
		local att = Instance.new("Attachment")
		att.Name = "AJU_IKHandTarget"
		att.Parent = terrain
		self.AjuHandTargetAtt = att
	end
	if not self.AjuHandIK or not self.AjuHandIK.Parent then
		local ik = Instance.new("IKControl")
		ik.Name = "AJU_FinisherHandIK"
		ik.Type = Enum.IKControlType.Position
		ik.Target = self.AjuHandTargetAtt
		ik.Weight = 0.0
		ik.SmoothTime = 0.045
		ik.Priority = 10
		ik.Enabled = false
		ik.Parent = hum
		self.AjuHandIK = ik
	end
	local ik = self.AjuHandIK :: IKControl
	ik.ChainRoot = chainRoot
	ik.EndEffector = endEff
	return ik, self.AjuHandTargetAtt
end

function ActiveRagdollController:_ensureAjuFootIK(): (IKControl?, Attachment?)
	local hum = self.Humanoid
	local terrain = Workspace.Terrain
	if not hum or not hum.Parent or not terrain or not hum:FindFirstChildOfClass("Animator") then
		return nil, nil
	end
	local chainRoot = self.Character:FindFirstChild("RightUpperLeg")
	local endEff = self.Character:FindFirstChild("RightFoot")
	if
		not chainRoot
		or not chainRoot:IsA("BasePart")
		or not endEff
		or not endEff:IsA("BasePart")
		or chainRoot:GetAttribute("LimbSevered") == true
		or endEff:GetAttribute("LimbSevered") == true
	then
		return nil, nil
	end
	if not self.AjuFootTargetAtt or not self.AjuFootTargetAtt.Parent then
		local att = Instance.new("Attachment")
		att.Name = "AJU_IKFootTarget"
		att.Parent = terrain
		self.AjuFootTargetAtt = att
	end
	if not self.AjuFootIK or not self.AjuFootIK.Parent then
		local ik = Instance.new("IKControl")
		ik.Name = "AJU_FinisherFootIK"
		ik.Type = Enum.IKControlType.Position
		ik.ChainRoot = chainRoot
		ik.EndEffector = endEff
		ik.Target = self.AjuFootTargetAtt
		ik.Weight = 0.0
		ik.SmoothTime = 0.045
		ik.Priority = 10
		ik.Enabled = false
		ik.Parent = hum
		self.AjuFootIK = ik
	end
	return self.AjuFootIK, self.AjuFootTargetAtt
end

function ActiveRagdollController:_disableAjuIKControls()
	if self.AjuHeadLookIK then
		self.AjuHeadLookIK.Weight = 0.0
		self.AjuHeadLookIK.Enabled = false
	end
	if self.AjuHandIK then
		self.AjuHandIK.Weight = 0.0
		self.AjuHandIK.Enabled = false
	end
	if self.AjuFootIK then
		self.AjuFootIK.Weight = 0.0
		self.AjuFootIK.Enabled = false
	end
end

function ActiveRagdollController:_cleanupAjuIKControls()
	if self.AjuHeadLookIK then
		self.AjuHeadLookIK:Destroy()
		self.AjuHeadLookIK = nil
	end
	if self.AjuHeadTargetAtt then
		self.AjuHeadTargetAtt:Destroy()
		self.AjuHeadTargetAtt = nil
	end
	if self.AjuHandIK then
		self.AjuHandIK:Destroy()
		self.AjuHandIK = nil
	end
	if self.AjuHandTargetAtt then
		self.AjuHandTargetAtt:Destroy()
		self.AjuHandTargetAtt = nil
	end
	if self.AjuFootIK then
		self.AjuFootIK:Destroy()
		self.AjuFootIK = nil
	end
	if self.AjuFootTargetAtt then
		self.AjuFootTargetAtt:Destroy()
		self.AjuFootTargetAtt = nil
	end
end

end
