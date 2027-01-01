--!strict
--!native

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent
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

local Types = require(script.Types)
local Helpers = require(script.Helpers)
local StumbleBalance = require(script.StumbleBalance)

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

export type RagdollMode = Types.RagdollMode
export type InternalState = Types.InternalState
export type JointGroup = Types.JointGroup
export type JointGroupTuning = Types.JointGroupTuning
export type LimpSide = Types.LimpSide
export type ControllerOwnerMode = Types.ControllerOwnerMode
export type MuscleMode = Types.MuscleMode

local ActiveRagdollController = {} :: ActiveRagdollControllerImpl
ActiveRagdollController.__index = ActiveRagdollController

require(script.RigAndJoints)(ActiveRagdollController)
require(script.BlenderCombatLayer)(ActiveRagdollController)
require(script.WorldActionsAndAim)(ActiveRagdollController)
require(script.LocomotionAndBalance)(ActiveRagdollController)
require(script.AlsLocomotionLayer)(ActiveRagdollController)
require(script.InjuryAndStumble)(ActiveRagdollController)
require(script.RecoveryAndSim)(ActiveRagdollController)
require(script.ObserverPose)(ActiveRagdollController)

function ActiveRagdollController.new(
	character: Model,
	ownerModeOrLocal: (boolean | ControllerOwnerMode)?
): ActiveRagdollController
	local ownerMode: ControllerOwnerMode = if ownerModeOrLocal == "ServerNPC"
		then "ServerNPC"
		elseif ownerModeOrLocal == "Observer" or ownerModeOrLocal == false then "Observer"
		else "LocalPlayer"
	local hasPhysicsAuthority = ownerMode == "LocalPlayer" or ownerMode == "ServerNPC"

	local floorRayParams = RaycastParams.new()
	floorRayParams.FilterType = Enum.RaycastFilterType.Exclude
	floorRayParams.FilterDescendantsInstances = { character }
	floorRayParams.IgnoreWater = true

	local self = setmetatable({
		Character = character,
		OwnerMode = ownerMode,
		IsLocalPlayer = ownerMode == "LocalPlayer",
		IsLocalOwner = hasPhysicsAuthority,
		Humanoid = nil,
		RootPart = nil,
		LowerTorso = nil,
		UpperTorso = nil,
		LeftFoot = nil,
		RightFoot = nil,
		Joints = {},
		JointsByName = {},
		BodyParts = {},
		BetaSupport = {
			AngularStrength = false,
			AngularDamping = false,
			LinearStrength = false,
			LinearDamping = false,
		},
		BetaProbed = false,
		OriginalRootCanCollide = true,
		OriginalAutoRotate = true,
		OriginalWalkSpeed = 16.0,
		OriginalHipHeight = 2.0,
		ClientFallbackNoCollides = {},
		CurrentMode = "ActiveWalk" :: RagdollMode,
		InternalState = "ActiveWalk" :: InternalState,
		SoftLimitState = nil,
		PendingSoftLimitMode = nil,
		RecoveryTargetMode = "ActiveWalk" :: RagdollMode,
		RecoveryAlpha = 1.0,
		RecoveryElapsed = 0.0,
		RecoveryDuration = 1.15,
		IsRecoveringFromRagdoll = false,
		WakeupFaceUp = false,
		WakeupJointsKinematic = false,
		AnimateDisabledByRagdoll = false,
		WakeupAnimateRestored = false,
		WakeupUprightRot = CFrame.identity,
		WakeupStartWorldRot = CFrame.identity,
		WakeupStartY = 0.0,
		WakeupAnchorXZ = Vector3.zero,
		WakeupRollDir = 1,
		WakeupFloorBraceBlend = 0.0,
		WakeupPropSide = 1,
		WakeupAlignPos = nil,
		WakeupAlignOri = nil,
		StumbleUprightAlign = nil,
		LastSeenWakeupSeq = 0,
		HitReaction = nil,
		PostRecoveryGraceTimer = 0.0,
		OverLeanElapsed = 0.0,
		SupportFailureElapsed = 0.0,
		LandingGraceTimer = 0.0,
		WasGroundedLastStep = true,
		AutoFallElapsed = 0.0,
		RagdollElapsed = 0.0,
		RagdollSettledElapsed = 0.0,
		IsAutoFallRagdoll = false,
		AutoFallReturnMode = "Stumble" :: RagdollMode,
		OnAutoModeChanged = nil,
		MotionClock = math.random() * 10.0,
		PrevLocalVel = Vector3.zero,
		SmoothedLocalVel = Vector3.zero,
		SmoothedLocalAccel = Vector3.zero,
		SmoothedYawRate = 0.0,
		SmoothedPitch = 0.0,
		SmoothedBank = 0.0,
		SmoothedLeanForward = 0.0,
		SmoothedLeanRight = 0.0,
		SmoothedDanger = 0.0,
		FloorRayParams = floorRayParams,
		FootIK = nil,
		ArmIK = nil,
		NoiseSeed = math.random() * 100.0,
		SpringRollPos = 0.0,
		SpringRollVel = 0.0,
		SpringPitchPos = 0.0,
		SpringPitchVel = 0.0,
		PainLevel = 0.0,
		FatigueLevel = 0.0,
		BuckleTimer = 0.0,
		BreathPhase = 0.0,
		PendingStumbleRollKick = 0.0,
		PendingStumblePitchKick = 0.0,
		PendingStumblePush = Vector3.zero,
		PendingStumbleKickUntil = 0.0,
		PelvisBouncePos = 0.0,
		PelvisBounceVel = 0.0,
		SmoothedHipTwist = 0.0,
		Balance = StumbleBalance.NewState(),
		StumbleIntent = Vector3.zero,
		ObserverPoseBlend = 0.0,
		ObserverShownPose = {},
		WindmillPhase = 0.0,
		SimulatedLimp = "None" :: LimpSide,
		HealthLeftInjury = 0.0,
		HealthRightInjury = 0.0,
		HealthLeftBroken = false,
		HealthRightBroken = false,
		HealthLeftSevered = false,
		HealthRightSevered = false,
		EffectiveLeftInjury = 0.0,
		EffectiveRightInjury = 0.0,
		LeftLegStrength = 1.0,
		RightLegStrength = 1.0,
		EffectiveLimpSide = "None" :: LimpSide,
		IsActiveWalkLimpTuned = false,
		IsCrawling = false,
		CrawlPhase = 0.0,
		CrawlClock = 0.0,
		CrawlMoveBlend = 0.0,
		CrawlSmoothedSurge = 0.0,
		CrawlSmoothedArm = 0.0,
		LimpSmoothedLoad = 0.0,
		LimpTripCooldown = 1.8,
		LimpTripTimer = 0.0,
		LimpTripDir = 1,
		LimpTrackedParts = {},
		OnLimpChanged = nil,
		OnStatusChanged = nil,
		IsCatchStepping = false,
		CatchStepHoldTimer = 0.0,
		CatchStepDuration = 0.5,
		CatchStepCooldown = 0.35,
		CatchStepSpeed = 6.2,
		CatchStepDir = Vector3.zero,
		WasPlayerSteering = false,
		StepFrameId = 0,
		BulletTouchedJoints = {},
		WeaponAimPitch = nil,
		WeaponLoco = {
			AdsActive = false,
			AdsAlpha = 0.0,
			TriggerActive = false,
			CombatLingerRemaining = 0.0,
			CombatReadyAlpha = 0.0,
			MoveAlpha = 0.0,
			JogAlpha = 0.0,
			LateralWave = 0.0,
			VerticalWave = 0.0,
			FallbackPhase = 0.0,
			HipSignalEnv = 0.0,
			PrevHeadingLook = Vector3.new(0.0, 0.0, -1.0),
			PrevAimPitch = 0.0,
			TurnLagYaw = 0.0,
			TurnLagPitch = 0.0,
			RemoteAimPitch = nil,
		},
		WeaponRecoilElapsed = 1.0,
		WeaponRecoilDuration = 0.20,
		WeaponRecoilStrength = 0.0,
		MeleeIdleClock = 0.0,
		MeleeSwingElapsed = 1.0,
		MeleeSwingDuration = ProceduralMeleeAnim.DefaultSwingDuration,
		MeleeComboIndex = 1,
		MeleeSwingActive = false,
		MeleeHoldComboIndex = 0,
		MeleeHoldElapsed = 99.0,
		MeleeLungeApplied = false,
		MeleeWasAirborne = false,
		MeleeAirTime = 0.0,
		MeleeLandDipElapsed = 99.0,
		MeleePlungeLandGraceUntil = 0.0,
		MeleeSwingDir = Vector3.new(0.0, 0.0, -1.0),
		MeleeHitStopRemaining = 0.0,
		MeleeDashTarget = nil,
		MeleeDashActive = false,
		MeleeDashElapsed = 0.0,
		MeleeDashDuration = 0.0,
		MeleeDashStopDist = 4.2,
		DuelLocked = false,
		DuelLockTarget = nil,
		DuelGuard = "Top",
		DuelGuardWeightLeft = 0.0,
		DuelGuardWeightTop = 1.0,
		DuelGuardWeightRight = 0.0,
		DuelAttackActive = false,
		DuelStanceAlpha = 0.0,
		DuelAttackDir = "Top",
		DuelAttackHeavy = false,
		DuelAttackRiposte = false,
		DuelAttackComboStep = 1,
		DuelAttackTarget = nil,
		DuelAttackElapsed = 0.0,
		DuelAttackClock = 0.0,
		DuelAttackDuration = 0.52,
		DuelAttackRecoveryTail = 0.26,
		DuelChainFromDir = nil,
		DuelChainFromHeavy = false,
		DuelChainFromStep = 1,
		DuelChainWeight = 0.0,
		DuelReactionKind = "None",
		DuelReactionElapsed = 99.0,
		DuelReactionDuration = 0.25,
		DuelDodgeDir = "None",
		DuelDodgeElapsed = 99.0,
		DuelDodgeDuration = 0.34,
		DuelDodgeStage = 1,
		WasHoldingMeleeBlade = false,
		WasHoldingFirearm = false,
		FirearmEquippedName = "",
		FirearmDrawElapsed = 99.0,
		FirearmPumpElapsed = 99.0,
		FirearmReloadElapsed = 0.0,
		ActionClock = 0.0,
		WasProceduralWorldAction = false,
		CarryArmTorqueSide = 0,
		WasTreatmentFrozen = false,
		FinisherActive = false,
		FinisherStyle = "Blade",
		FinisherTarget = nil,
		FinisherElapsed = 0.0,
		FinisherDuration = MedicalConfig.Finisher.DurationSec,
		FinisherImpactDelay = MedicalConfig.Finisher.ImpactDelaySec,
		FinisherApproachSec = 0.0,
		FinisherTargetPartName = "UpperTorso",
		FinisherNextHitIdx = 1,
		FinisherHitStopRemaining = 0.0,
		AjuHeadLookIK = nil,
		AjuHeadTargetAtt = nil,
		AjuHandIK = nil,
		AjuHandTargetAtt = nil,
		AjuFootIK = nil,
		AjuFootTargetAtt = nil,
		BlenderAnimTracks = {},
		BlenderAnimFolder = nil,
		BlenderOwnedTrackSet = {},
		BlenderRelaxedBallSockets = {},
		BlenderActiveTrack = nil,
		BlenderActiveClipKey = nil,
		BlenderActiveSpeed = 1.0,
		BlenderActiveFrozen = false,
		BlenderActiveTrackOwned = false,
		BlenderCombatPhysicsActive = false,
		BlenderFinisherClipStarted = false,
		BlenderPendingFreeFlowCombo = 0,
		BlenderStanceTracks = {},
		BlenderStanceWeights = {},
		BlenderStanceMode = "None",
		BlenderStanceHandLeft = false,
		WorldLeftArmYieldRemaining = 0.0,
		WorldOverlayActionKey = "",
		BlenderOverlayTrack = nil,
		BlenderWorldLoopTrack = nil,
		BlenderWorldLoopKey = nil,
		BlenderWorldLoopOwned = false,
		BlenderWorldLoopLeftHanded = false,
		WasCarryingBody = false,
		CarryPickUpRemaining = 0.0,
		WasCarryPickUpHold = false,
		WasReattachActionActive = false,
		LocalCancelledDownedAction = "",
		DownedApproachAction = "",
		DownedApproachTarget = nil,
		DownedApproachStartedAt = 0.0,
		DownedApproachArrived = false,
		DownedApproachDroveMove = false,
		WasShieldBreakUpperTuned = false,
		CarveMonsterActive = false,
		CarveCleaverProp = nil,
		ActiveMedicalSeq = 0,
		LastCancelledMedicalSeq = 0,
		WasWorldSpeedModified = false,
		WasBlenderWorldSuppressingLocomotion = false,
		HiddenToolParts = {},
		OnMedicalCancelled = nil,
		LastMeleeHand = if character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left" then "Left" else "Right",
		MeleeHandSwapElapsed = 99.0,
		ObserverLodTimer = math.random() * RagdollConfig.Euphoria.ObserverLodCheckInterval,
		ObserverLodSleeping = false,
		ObserverLodBucket = Helpers.allocObserverLodBucket(),
		ObserverLastCamDist = -1.0,
		ObserverHalfRateAccumDt = 0.0,
		EnvProbeTimer = math.random() * RagdollConfig.Euphoria.ProbeInterval,
		WallBraceActive = false,
		WallBraceSide = 0,
		WallBraceBlend = 0.0,
		WallBraceWorldPos = Vector3.zero,
		WallBraceWorldNormal = Vector3.zAxis,
		WallBracePart = nil,
		CatchFallActive = false,
		CatchFallBlend = 0.0,
		CatchFallTargetPos = Vector3.zero,
		CatchFallTargetNormal = Vector3.yAxis,
		CatchFallHasImpact = false,
		CatchFallTouchedTorques = false,
		IsFreefalling = false,
		FreefallStartY = 0.0,
		FreefallElapsed = 0.0,
		FreefallPeakDownSpeed = 0.0,
		AlsLoopTracks = {},
		AlsLoopWeights = {},
		AlsTransitionTrack = nil,
		AlsTransitionKey = "",
		AlsTransitionRemaining = 0.0,
		AlsRotationMode = "VelocityDirection" :: "VelocityDirection" | "LookingDirection",
		AlsGaitName = "Idle" :: "Idle" | "Walk" | "Jog" | "Sprint" | "Airborne",
		AlsControllingRootYaw = false,
		AlsOwnsAutoRotate = false,
		AlsShiftLockSprintOverride = false,
		AlsLockedIdleActive = false,
		AlsLockedIdleYaw = 0.0,
		AlsTurnActive = false,
		AlsTurnStartYaw = 0.0,
		AlsTurnTargetYaw = 0.0,
		AlsTurnElapsed = 0.0,
		AlsTurnDuration = 0.52,
		AlsPeakMoveSpeed = 0.0,
		AlsStopPlantCooldownUntil = 0.0,
		AlsWasAirborne = false,
		AlsAirborneElapsed = 0.0,
		AlsSmoothedWarpYaw = 0.0,
		AlsObserver = nil,
		AlsLeanPitch = 0.0,
		AlsBankRoll = 0.0,
		AlsSprintAlpha = 0.0,
		AlsPrevRootYaw = 0.0,
		AlsRootYawInitialized = false,
		AlsSmoothedRootTurnSpeed = 0.0,
		RenderStepBindingName = "AJU_EuphoriaStep_" .. tostring(math.floor(os.clock() * 1000)) .. "_" .. tostring(math.random(1000, 9999)),
		IsRenderStepBound = false,
		SessionId = nil,
		Initialized = false,
		IsDestroyed = false,
		Connections = {},
	}, ActiveRagdollController)

	return self
end


function ActiveRagdollController:SetMode(mode: RagdollMode, muscleMode: MuscleMode?)
	if self.IsDestroyed or not self.Initialized then
		return
	end

	if not RagdollConfig.Presets[mode] then
		return
	end

	if mode == "FullRagdoll" and muscleMode ~= nil then
		self.PendingSoftLimitMode = muscleMode
	elseif mode ~= "FullRagdoll" then
		self.PendingSoftLimitMode = nil
	end

	-- Keep mortally dying and dead characters locked in Physics FullRagdoll until respawn
	if
		mode ~= "FullRagdoll"
		and (
			self.Character:GetAttribute(LimbConfig.IsDeadAttribute) == true
			or self.Character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		)
	then
		return
	end

	local previousState = self.InternalState

	-- Do not restart an in-progress wakeup when receiving duplicate ActiveWalk/Reset signals
	if previousState == "Recovering" and mode ~= "FullRagdoll" then
		self.CurrentMode = mode
		self.RecoveryTargetMode = mode
		return
	end

	local keepCrawlAutoRecover = mode == "FullRagdoll"
		and previousState == "FullRagdoll"
		and self.IsAutoFallRagdoll
		and self:_requiresCrawl()

	self.CurrentMode = mode
	if mode ~= "Stumble" then
		-- Release before any fall impulse lands, or the upright hold would swallow it
		self:_updateStumbleUpright(false)
		self.PendingStumbleRollKick = 0.0
		self.PendingStumblePitchKick = 0.0
		self.PendingStumblePush = Vector3.zero
		self.PendingStumbleKickUntil = 0.0
	end
	if mode ~= "ActiveWalk" then
		local keepWorldInStumble = mode == "Stumble"
			and (self.CarveMonsterActive or self.Character:GetAttribute(SURVIVAL_ATTR.CarvingMonster) == true)
		if not keepWorldInStumble then
			self:_stopBlenderWorldLoopTrack(0.06)
			self:_setCarveCleaverPropActive(false)
			self:_setEquippedToolHidden(false)
			self.WasWorldSpeedModified = false
		end
		self:_stopAlsLocomotionLayer(0.06)
		self:_stopBlenderStanceLayer(0.06)
		local keepShieldBreakTrack = mode == "Stumble" and self.BlenderActiveClipKey == "Duel_ShieldBreakStumble"
		if not keepShieldBreakTrack then
			self:_stopBlenderCombatAnim(0.06)
		end
		self:_restoreRelaxedBallSockets()
		self.BlenderCombatPhysicsActive = false
	end
	if not keepCrawlAutoRecover then
		self.IsAutoFallRagdoll = false
		self.AutoFallElapsed = 0.0
	end
	if mode ~= "FullRagdoll" or previousState ~= "FullRagdoll" then
		self.RagdollElapsed = 0.0
		self.RagdollSettledElapsed = 0.0
	end
	self.OverLeanElapsed = 0.0
	self.SupportFailureElapsed = 0.0
	self.WallBraceActive = false
	self.WallBracePart = nil
	self.WallBraceBlend = 0.0
	self.CatchFallActive = false
	self.CatchFallBlend = 0.0
	self.CatchFallHasImpact = false
	self.CatchFallTouchedTorques = false
	self.IsFreefalling = false
	self.FreefallElapsed = 0.0
	self.FreefallPeakDownSpeed = 0.0
	if self.HitReaction then
		self.HitReaction:OnModeChanged(mode, previousState)
	end

	if (previousState == "Stumble" or (previousState == "ActiveWalk" and self.IsActiveWalkLimpTuned)) and mode ~= previousState then
		self:_clearProceduralTransforms()
		if self.IsLocalOwner and self.Humanoid and self.Humanoid.Health > 0 then
			self.Humanoid.WalkSpeed = self.OriginalWalkSpeed
			self.Humanoid.AutoRotate = self.OriginalAutoRotate
			if self.IsCatchStepping then
				self.Humanoid:Move(Vector3.zero, false)
			end
		end
		self.IsCatchStepping = false
		self.CatchStepHoldTimer = 0.0
	end

	local fromRagdoll = previousState == "FullRagdoll" and mode ~= "FullRagdoll"
	local fromStumble = previousState == "Stumble" and mode == "ActiveWalk"
	local needsRecovery = fromRagdoll or fromStumble

	if fromRagdoll then
		self:_beginFloorRecovery(mode, false)
		return
	end

	if needsRecovery then
		self.IsRecoveringFromRagdoll = false
		self.WakeupJointsKinematic = false
		self.WakeupAnimateRestored = false
		self.WakeupFloorBraceBlend = 0.0
		self.WakeupPropSide = 0
		self.RecoveryDuration = 0.30

		if self.IsLocalOwner then
			local rootPart = self.RootPart
			if rootPart and rootPart.Parent then
				self:_clearWakeupAligners()
				rootPart.Anchored = false
				rootPart.CanCollide = self.OriginalRootCanCollide
			end
			for _, joint in self.Joints do
				if joint.Part.Parent then
					joint.Part.CanCollide = if joint.Part:GetAttribute("LimbSevered") == true then false else joint.OriginalCanCollide
				end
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
		return
	end

	self:_clearWakeupAligners()
	if self.IsLocalOwner then
		local rootPart = self.RootPart
		if rootPart and rootPart.Parent then
			rootPart.Anchored = false
		end
	end

	self.IsRecoveringFromRagdoll = false
	self.WakeupJointsKinematic = false
	self.WakeupAnimateRestored = false
	self.RecoveryTargetMode = mode
	self.InternalState = mode
	self.RecoveryAlpha = if mode == "ActiveWalk" then 1.0 else 0.0
	self.RecoveryElapsed = 0.0
	if self.IsLocalOwner and self.Character:GetAttribute("ActiveRagdollRecovering") == true then
		self.Character:SetAttribute("ActiveRagdollRecovering", false)
	end
	self:_applyImmediatePreset(mode)
end

function ActiveRagdollController:SetAutoModeCallback(callback: ((mode: RagdollMode, reason: string) -> ())?)
	self.OnAutoModeChanged = callback
end

-- Hit strength 3.0 (a close pistol round) becomes a shove worth roughly three catch steps
local PUSH_SPEED_PER_STRENGTH = 1.7

function ActiveRagdollController:AddStumbleImpulse(worldPush: Vector3, strength: number)
	local root = self.RootPart
	if not root then
		return
	end
	local rollKick, pitchKick = StumbleBalance.HitKick(root.CFrame:VectorToObjectSpace(worldPush), strength)
	local push = Vector3.new(worldPush.X, 0.0, worldPush.Z)
	push = if push.Magnitude > 0.01 then push.Unit * (strength * PUSH_SPEED_PER_STRENGTH) else Vector3.zero
	if self.InternalState == "Stumble" then
		StumbleBalance.Push(self.Balance, push)
	end
	if self.InternalState == "Stumble" or (self.InternalState == "ActiveWalk" and self.IsActiveWalkLimpTuned) then
		self.SpringRollVel = math.clamp(self.SpringRollVel + rollKick, -4.5, 4.5)
		self.SpringPitchVel = math.clamp(self.SpringPitchVel + pitchKick, -4.5, 4.5)
	else
		-- Preserve directional kick when deferred SetMode("Stumble") fires right after a hit
		self.PendingStumbleRollKick = math.clamp(self.PendingStumbleRollKick + rollKick, -4.5, 4.5)
		self.PendingStumblePitchKick = math.clamp(self.PendingStumblePitchKick + pitchKick, -4.5, 4.5)
		self.PendingStumblePush += push
		self.PendingStumbleKickUntil = os.clock() + 0.25
	end
end

function ActiveRagdollController:GetMode(): RagdollMode
	return self.CurrentMode
end

function ActiveRagdollController:GetInternalState(): InternalState
	return self.InternalState
end

function ActiveRagdollController:GetRecoveryAlpha(): number
	return self.RecoveryAlpha
end

function ActiveRagdollController:GetIsCrawling(): boolean
	return self.IsCrawling
end

function ActiveRagdollController:GetIsCatchStepping(): boolean
	return self.IsCatchStepping
end

function ActiveRagdollController:IsAlsControllingRootYaw(): boolean
	return self.AlsControllingRootYaw
end

function ActiveRagdollController:GetAlsActiveState(): (string, string, number)
	return self.AlsRotationMode, self.AlsGaitName, self.AlsSmoothedWarpYaw
end

function ActiveRagdollController:GetVitalityState(): (number, boolean, boolean, boolean)
	if self.HitReaction then
		return self.HitReaction:GetVitalityState()
	end
	return 1.0, false, false, false
end

function ActiveRagdollController:GetSessionId(): number?
	return self.SessionId
end

function ActiveRagdollController:SetSimulatedLimp(side: LimpSide)
	if self.IsDestroyed then
		return
	end
	self.SimulatedLimp = side
	self:_refreshLegInjuryState("Simulated limp: " .. side)
end

function ActiveRagdollController:CycleSimulatedLimp(): LimpSide
	local current = self.SimulatedLimp
	local nextIndex = 1
	for i, side in LIMP_CYCLE_ORDER do
		if side == current then
			nextIndex = (i % #LIMP_CYCLE_ORDER) + 1
			break
		end
	end
	local nextSide = LIMP_CYCLE_ORDER[nextIndex]
	self:SetSimulatedLimp(nextSide)
	return nextSide
end

function ActiveRagdollController:GetLimpState(): (LimpSide, number, number)
	return self.EffectiveLimpSide, self.EffectiveLeftInjury, self.EffectiveRightInjury
end

function ActiveRagdollController:SetLimpChangedCallback(callback: ((side: LimpSide, reason: string) -> ())?)
	self.OnLimpChanged = callback
end

function ActiveRagdollController:SetStatusChangedCallback(callback: (() -> ())?)
	self.OnStatusChanged = callback
end

function ActiveRagdollController:Initialize(): boolean
	if self.IsDestroyed or self.Initialized then
		return self.Initialized
	end

	if not self:_waitForRigReady() then
		return false
	end

	self:_ensureRootNoCollision()

	for _, descendant in self.Character:GetDescendants() do
		if descendant:IsA("AnimationConstraint") then
			self:_registerConstraint(descendant)
		end
	end

	self.Initialized = true
	local initialSimAttr = self.Character:GetAttribute(RagdollConfig.SimulatedLimpAttributeName)
	if
		initialSimAttr == "None"
		or initialSimAttr == "Left"
		or initialSimAttr == "Right"
		or initialSimAttr == "Both"
	then
		self.SimulatedLimp = initialSimAttr :: LimpSide
	end

	self:_applyImmediatePreset("ActiveWalk")
	self:_setAnimateScriptEnabled(false)
	self:_bindLegHealthListeners()
	self:_refreshLegInjuryState(nil)
	self:_preloadBlenderCombatAnims()

	local hitReaction = HitReactionController.new({
		Character = self.Character,
		IsLocalOwner = self.IsLocalOwner,
		GetInternalState = function(): InternalState
			return self.InternalState
		end,
		GetCurrentMode = function(): RagdollMode
			return self.CurrentMode
		end,
		GetRecoveryAlpha = function(): number
			return self.RecoveryAlpha
		end,
		IsRecoveringFromRagdoll = function(): boolean
			return self.IsRecoveringFromRagdoll
		end,
		IsCrawling = function(): boolean
			return self.IsCrawling
		end,
		GetWakeupFloorBraceInfo = function(): (boolean, boolean, number, number)
			return self.RecoveryAlpha < 0.76, self.WakeupFaceUp, self.WakeupPropSide, self.WakeupFloorBraceBlend
		end,
		GetWallBraceTarget = function(): (boolean, Vector3, number)
			return self.WallBraceActive, self.WallBraceWorldPos, self.WallBraceBlend
		end,
		GetWeaponAimPitch = function(): number?
			return self.WeaponAimPitch
		end,
		GetRootPart = function(): BasePart?
			return self.RootPart
		end,
		GetUpperTorso = function(): BasePart?
			return self.UpperTorso
		end,
		GetHumanoid = function(): Humanoid?
			return self.Humanoid
		end,
		GetArmIK = function(): ProceduralArmIK.ProceduralArmIK?
			if not self.ArmIK and self.Character.Parent then
				self.ArmIK = ProceduralArmIK.new(self.Character)
			end
			return self.ArmIK
		end,
		ApplyOverlayOffset = function(jointName: string, offset: CFrame)
			self:_applyOverlayOffset(self.JointsByName[jointName], offset)
		end,
		BlendOverlayAbsolute = function(jointName: string, target: CFrame, alpha: number)
			self:_blendOverlayAbsolute(self.JointsByName[jointName], target, alpha)
		end,
		WriteGroupTuning = function(
			group: JointGroup,
			sideFilter: number?,
			isKinematic: boolean,
			maxTorque: number,
			maxForce: number,
			angStrength: number,
			angDamping: number,
			linStrength: number,
			linDamping: number
		)
			if group == "Root" then
				return
			end
			-- Keep SoftLimit + Muscle in charge of MaxForce=0 and torque curves during FullRagdoll.
			if self.SoftLimitState ~= nil and self.InternalState == "FullRagdoll" then
				return
			end
			for _, joint in self.Joints do
				if joint.Group ~= group then
					continue
				end
				if sideFilter ~= nil then
					if group == "UpperLimbs" and not isArmJointOnSide(joint.Constraint.Name, sideFilter) then
						continue
					elseif group == "LowerLimbs" and joint.LegSide ~= sideFilter then
						continue
					end
				end
				self:_writeConstraintTuning(
					joint,
					isKinematic,
					maxTorque,
					maxForce,
					angStrength,
					angDamping,
					linStrength,
					linDamping
				)
			end
		end,
		RestoreDefaultJointTuning = function(groupFilter: JointGroup?)
			-- Never overwrite wakeup kinematic/gather tuning mid-recovery or active SoftLimit FullRagdoll constraints.
			if self.InternalState == "Recovering" or (self.SoftLimitState ~= nil and self.InternalState == "FullRagdoll") then
				return
			end
			for _, joint in self.Joints do
				if joint.Group == "Root" then
					continue
				end
				if groupFilter ~= nil and joint.Group ~= groupFilter then
					continue
				end
				local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
					self:_resolveJointParams(self.CurrentMode, joint)
				self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
			end
		end,
		ResetArmTransforms = function(sideSign: number)
			local names = if sideSign == -1
				then { "LeftShoulder", "LeftElbow", "LeftWrist" }
				else { "RightShoulder", "RightElbow", "RightWrist" }
			for _, name in names do
				local joint = self.JointsByName[name]
				if joint and joint.Constraint.Parent then
					joint.Constraint.Transform = CFrame.identity
				end
			end
		end,
		RequestModeChange = function(mode: RagdollMode, reason: string, autoReturnMode: RagdollMode?)
			self:SetMode(mode)
			if mode == "FullRagdoll" and autoReturnMode ~= nil then
				self.IsAutoFallRagdoll = true
				self.AutoFallElapsed = 0.0
				self.AutoFallReturnMode = autoReturnMode
			end
			if self.OnAutoModeChanged then
				self.OnAutoModeChanged(mode, reason)
			end
		end,
		TriggerMicroStaggerStep = function(worldDir: Vector3, duration: number, speed: number)
			if not self.IsLocalOwner or worldDir.Magnitude < 0.05 then
				return
			end
			-- The Stumble balancer already steps after the same hit
			if self.InternalState == "Stumble" then
				return
			end
			-- Do not hijack Humanoid:Move while LocalPlayer is actively steering WASD.
			if self.OwnerMode == "LocalPlayer" and isPlayerSteering() then
				return
			end
			self.IsCatchStepping = true
			self.CatchStepDir = worldDir.Unit
			self.CatchStepDuration = duration
			self.CatchStepHoldTimer = duration
			self.CatchStepSpeed = speed
			local hum = self.Humanoid
			if hum and hum.Health > 0 then
				hum.AutoRotate = false
				hum:Move(self.CatchStepDir, false)
			end
		end,
		AddSpringKick = function(rollVel: number, pitchVel: number, bounceVel: number)
			self.SpringRollVel = math.clamp(self.SpringRollVel + rollVel, -4.5, 4.5)
			self.SpringPitchVel = math.clamp(self.SpringPitchVel + pitchVel, -4.5, 4.5)
			self.PelvisBounceVel = math.clamp(self.PelvisBounceVel + bounceVel, -3.0, 3.0)
		end,
		AddStumbleImpulse = function(worldPush: Vector3, strength: number)
			self:AddStumbleImpulse(worldPush, strength)
		end,
		NotifyStatusChanged = function()
			if self.OnStatusChanged then
				self.OnStatusChanged()
			end
		end,
		ReleaseUnusedOverlays = function()
			self:_releaseBulletOnlyJoints()
		end,
		HoldCurrentDeadPose = function(dampingScale: number)
			self:_holdCurrentDeadPose(dampingScale)
		end,
	})
	self.HitReaction = hitReaction
	hitReaction:Initialize()

	local function refreshAimToolTuning()
		if self.IsDestroyed or not self.Initialized then
			return
		end
		-- Immediately re-evaluate armed sword-arm grip threshold when equipping or sheathing a Tool
		if self.HitReaction then
			self.HitReaction:RefreshArmInjuryState()
		end
		if self.InternalState ~= "Stumble" then
			return
		end
		for _, joint in self.Joints do
			if joint.Constraint.Name == "Neck" or (joint.Group == "UpperLimbs" and isArmJointOnSide(joint.Constraint.Name, 1)) then
				local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
					self:_resolveJointParams("Stumble", joint)
				self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
			end
		end
	end

	table.insert(
		self.Connections,
		self.Character.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Tool") then
				refreshAimToolTuning()
			elseif child.Name == "Animate" and child:IsA("BaseScript") then
				self:_setAnimateScriptEnabled(false)
			end
		end)
	)

	table.insert(
		self.Connections,
		self.Character.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Tool") then
				if IS_CLIENT and self.HiddenToolParts then
					for part in self.HiddenToolParts do
						if not part.Parent or part:IsDescendantOf(child) then
							part.LocalTransparencyModifier = 0.0
							self.HiddenToolParts[part] = nil
						end
					end
				end
				refreshAimToolTuning()
			end
		end)
	)

	table.insert(
		self.Connections,
		self.Character.DescendantAdded:Connect(function(descendant: Instance)
			if not self.IsDestroyed and descendant:IsA("AnimationConstraint") then
				self:_registerConstraint(descendant)
			end
		end)
	)

	table.insert(
		self.Connections,
		self.Character:GetAttributeChangedSignal(RagdollConfig.SessionAttributeName):Connect(function()
			local sessionAttr = self.Character:GetAttribute(RagdollConfig.SessionAttributeName)
			if typeof(sessionAttr) == "number" then
				self.SessionId = sessionAttr
			end
		end)
	)

	table.insert(
		self.Connections,
		self.Character:GetAttributeChangedSignal(RagdollConfig.SimulatedLimpAttributeName):Connect(function()
			if self.IsDestroyed then
				return
			end
			local simAttr = self.Character:GetAttribute(RagdollConfig.SimulatedLimpAttributeName)
			if simAttr == "None" or simAttr == "Left" or simAttr == "Right" or simAttr == "Both" then
				local typedSim = simAttr :: LimpSide
				if self.SimulatedLimp ~= typedSim then
					self:SetSimulatedLimp(typedSim)
				end
			end
		end)
	)

	table.insert(
		self.Connections,
		self.Character:GetAttributeChangedSignal("SurvivalAdrenalineUntil"):Connect(function()
			if self.IsDestroyed then
				return
			end
			self:_setActiveWalkLimpTuning(self.SimulatedLimp ~= "None")
			local adrenUntil = self.Character:GetAttribute("SurvivalAdrenalineUntil")
			if typeof(adrenUntil) == "number" then
				local rem = adrenUntil - Workspace:GetServerTimeNow()
				if rem > 0.0 then
					task.delay(rem + 0.05, function()
						if not self.IsDestroyed and self.Character.Parent ~= nil then
							self:_setActiveWalkLimpTuning(self.SimulatedLimp ~= "None")
						end
					end)
				end
			end
		end)
	)

	if not self.IsLocalOwner then
		local initSeq = self.Character:GetAttribute(WAKEUP_SEQ_ATTR)
		if typeof(initSeq) == "number" then
			self.LastSeenWakeupSeq = initSeq
		end
		table.insert(
			self.Connections,
			self.Character:GetAttributeChangedSignal(WAKEUP_SEQ_ATTR):Connect(function()
				if self.IsDestroyed or not self.Initialized then
					return
				end
				local nextSeq = self.Character:GetAttribute(WAKEUP_SEQ_ATTR)
				if typeof(nextSeq) ~= "number" or nextSeq <= self.LastSeenWakeupSeq then
					return
				end
				self.LastSeenWakeupSeq = nextSeq
				if self.InternalState == "Recovering" and self.IsRecoveringFromRagdoll and self.RecoveryElapsed < 0.25 then
					-- Sync authoritative ServerNPC wakeup heading/faceUp/rollDir if ActiveRagdollMode arrived before wakeup attributes
					local repFaceUp = self.Character:GetAttribute(WAKEUP_FACE_UP_ATTR)
					local repRollDir = self.Character:GetAttribute(WAKEUP_ROLL_DIR_ATTR)
					local repDur = self.Character:GetAttribute(WAKEUP_DURATION_ATTR)
					local repYaw = self.Character:GetAttribute(WAKEUP_YAW_ATTR)
					if typeof(repFaceUp) == "boolean" then
						self.WakeupFaceUp = repFaceUp
					end
					if repRollDir == -1 or repRollDir == 1 then
						self.WakeupRollDir = repRollDir
					end
					if typeof(repDur) == "number" and repDur >= 0.5 then
						self.RecoveryDuration = repDur
					end
					if typeof(repYaw) == "number" then
						self.WakeupUprightRot = CFrame.Angles(0.0, repYaw, 0.0)
					end
				elseif self.InternalState ~= "Recovering" and self.CurrentMode ~= "FullRagdoll" then
					local wasCrawling = self.IsCrawling
					self.IsCrawling = false
					self:_beginFloorRecovery(self.CurrentMode, wasCrawling)
				end
			end)
		)
	end

	table.insert(
		self.Connections,
		RunService.PreSimulation:Connect(function(dt: number)
			self:_stepPreSimulation(dt)
		end)
	)

	-- After network interpolation and right before drawing, so replicated limb updates never show through
	if self.OwnerMode == "Observer" and IS_CLIENT then
		table.insert(
			self.Connections,
			RunService.PreRender:Connect(function(dt: number)
				if not self.IsDestroyed and self.Initialized then
					self:_stepObserverPose(dt)
				end
			end)
		)
	end

	-- LocalPlayer drives catch-stepping after PlayerModule in RenderStep; ServerNPC steps catch moves cleanly on Heartbeat
	if self.OwnerMode == "LocalPlayer" and IS_CLIENT then
		RunService:BindToRenderStep(self.RenderStepBindingName, Enum.RenderPriority.Character.Value + 1, function()
			if self.IsDestroyed or not self.Initialized then
				return
			end
			local inStumble = self.InternalState == "Stumble"
			local allowCatchMove = inStumble or (self.InternalState == "ActiveWalk" and self.IsActiveWalkLimpTuned)
			local steering = isPlayerSteering()
			local hum = self.Humanoid
			if inStumble then
				-- PlayerModule has just written this frame's input, before the catch step overwrites it below
				self.StumbleIntent = if steering and hum then hum.MoveDirection else Vector3.zero
			end
			if allowCatchMove and self.IsCatchStepping and (inStumble or not steering) then
				if hum and hum.Health > 0 then
					hum:Move(self.CatchStepDir, false)
				end
			end
		end)
		self.IsRenderStepBound = true
	elseif self.OwnerMode == "ServerNPC" then
		table.insert(
			self.Connections,
			RunService.Heartbeat:Connect(function()
				if self.IsDestroyed or not self.Initialized then
					return
				end
				local allowCatchMove = self.InternalState == "Stumble"
					or (self.InternalState == "ActiveWalk" and self.IsActiveWalkLimpTuned)
				if allowCatchMove and self.IsCatchStepping then
					local hum = self.Humanoid
					if hum and hum.Health > 0 then
						hum:Move(self.CatchStepDir, false)
					end
				end
			end)
		)
	end

	local humanoid = self.Humanoid
	if humanoid then
		if self.IsLocalOwner then
			table.insert(
				self.Connections,
				humanoid.StateChanged:Connect(function(_oldState: Enum.HumanoidStateType, newState: Enum.HumanoidStateType)
					if self.IsDestroyed or not self.Initialized then
						return
					end

					if newState == Enum.HumanoidStateType.Freefall then
						self.IsFreefalling = true
						self.FreefallElapsed = 0.0
						self.FreefallPeakDownSpeed = 0.0
						local rootPart = self.RootPart
						self.FreefallStartY = if rootPart and rootPart.Parent then rootPart.Position.Y else 0.0
					elseif newState == Enum.HumanoidStateType.Landed then
						local rootPart = self.RootPart
						if
							self.IsFreefalling
							and (self.InternalState == "ActiveWalk" or self.InternalState == "Stumble")
							and not self.IsCrawling
							and rootPart
							and rootPart.Parent
						then
							local vel = rootPart.AssemblyLinearVelocity
							local dropHeight = math.max(0.0, self.FreefallStartY - rootPart.Position.Y)
							local peakSpeed = math.max(self.FreefallPeakDownSpeed, math.max(0.0, -vel.Y))
							local cfg = RagdollConfig.Euphoria
							local isUnstable = (self.InternalState == "Stumble")
								or (self.EffectiveLimpSide ~= "None")
							local hardDrop = if isUnstable then cfg.HardLandDropStumble else cfg.HardLandDropWalk
							local hardSpeed = if isUnstable then cfg.HardLandSpeedStumble else cfg.HardLandSpeedWalk
							local inPlungeGrace = (self.MeleeSwingActive and self.MeleeComboIndex == 5)
								or os.clock() <= self.MeleePlungeLandGraceUntil
							-- Plunging cleave velocity is intentional; only collapse on genuine cliff drops
							local shouldHardLand = if inPlungeGrace
								then dropHeight >= (hardDrop + 6.0)
								else (dropHeight >= hardDrop or (dropHeight >= 4.0 and peakSpeed >= hardSpeed))
							local isProne = self.Character:GetAttribute("SurvivalProneToggled") == true
							local weaponOverrideW = self.Character:GetAttribute("WeaponOverrideWeight")
							local specialWeaponActive = self.Character:GetAttribute("WeaponAttacking") == true
								or (typeof(weaponOverrideW) == "number" and weaponOverrideW > 0.15)
							if shouldHardLand and not isProne and not specialWeaponActive then
								local flatVel = Vector3.new(vel.X, 0.0, vel.Z)
								local fallDir = if flatVel.Magnitude > 1.0 then flatVel.Unit else Vector3.zero
								self:_triggerBalanceCollapse(string.format("Hard landing (%.1f st)", dropHeight), fallDir, false)
							elseif inPlungeGrace then
								self.MeleeLandDipElapsed = 0.0
							end
						end
						self.IsFreefalling = false
						self.FreefallElapsed = 0.0
						self.FreefallPeakDownSpeed = 0.0
					elseif
						newState == Enum.HumanoidStateType.Running
						or newState == Enum.HumanoidStateType.RunningNoPhysics
						or newState == Enum.HumanoidStateType.Climbing
						or newState == Enum.HumanoidStateType.Swimming
						or newState == Enum.HumanoidStateType.Seated
						or newState == Enum.HumanoidStateType.GettingUp
						or newState == Enum.HumanoidStateType.Physics
					then
						self.IsFreefalling = false
						self.FreefallElapsed = 0.0
						self.FreefallPeakDownSpeed = 0.0
					end
				end)
			)
		end

		table.insert(
			self.Connections,
			humanoid.Died:Connect(function()
				self:Destroy()
			end)
		)
	end

	table.insert(
		self.Connections,
		self.Character.AncestryChanged:Connect(function(_, newParent: Instance?)
			if newParent == nil then
				self:Destroy()
			end
		end)
	)

	table.insert(
		self.Connections,
		self.Character.Destroying:Connect(function()
			self:Destroy()
		end)
	)

	return true
end

-- Fallback for external Health=0 kills: disable non-Root AnimationConstraints and keep AJU's native BallSocket limits untouched
local function applyDeadCorpsePhysics(character: Model, applyHumanoid: boolean)
	if not character.Parent then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and applyHumanoid then
		humanoid.AutoRotate = false
		humanoid.PlatformStand = true
		local animate = character:FindFirstChild("Animate")
		if animate and animate:IsA("BaseScript") then
			animate.Enabled = false
		end
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0.0)
			end
			if humanoid.Health <= 0 then
				animator:Destroy()
			end
		end
	end

	local function applyNativeBallSocketRagdoll()
		if not character.Parent then
			return
		end
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if rootPart and rootPart:IsA("BasePart") then
			rootPart.Anchored = false
			rootPart.CanCollide = false
			rootPart.Massless = true
		end

		for _, child in character:GetChildren() do
			if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
				child.Anchored = false
				child.CanCollide = child:GetAttribute("LimbSevered") ~= true
			end
		end

		for _, desc in character:GetDescendants() do
			if desc:IsA("AnimationConstraint") then
				local parentPart = desc.Parent
				local isRootJoint = desc.Name == "Root" and parentPart ~= nil and parentPart.Name == "LowerTorso"
				if isRootJoint then
					desc.Enabled = true
					desc.IsKinematic = true
					desc.MaxTorque = 100000
					desc.MaxForce = 100000
				else
					desc.IsKinematic = false
					desc.Enabled = false
				end
			elseif desc:IsA("BallSocketConstraint") then
				desc.Enabled = true
			end
		end
	end

	applyNativeBallSocketRagdoll()
	task.defer(applyNativeBallSocketRagdoll)
	task.delay(0.06, applyNativeBallSocketRagdoll)

	if applyHumanoid and IS_CLIENT then
		print(string.format(
			"[DEBUG-RESET][CLIENT] Health=0 fallback fired on %s | state=%s hp=%.1f isDead=%s",
			character.Name,
			if humanoid then humanoid:GetState().Name else "nil",
			if humanoid then humanoid.Health else -1,
			tostring(character:GetAttribute(LimbConfig.IsDeadAttribute))
		))
	end
end

function ActiveRagdollController:Destroy()
	if self.IsDestroyed then
		return
	end
	self.IsDestroyed = true
	self.Initialized = false
	if self.AlsObserver then
		self.AlsObserver:destroy()
		self.AlsObserver = nil
	end
	if self.HitReaction then
		self.HitReaction:Destroy()
		self.HitReaction = nil
	end

	if self.IsRenderStepBound then
		self.IsRenderStepBound = false
		RunService:UnbindFromRenderStep(self.RenderStepBindingName)
	end

	if self.Connections then
		for _, conn in self.Connections do
			conn:Disconnect()
		end
		table.clear(self.Connections)
	end

	if self.StumbleUprightAlign then
		local uprightAttachment = self.StumbleUprightAlign.Attachment0
		if uprightAttachment then
			uprightAttachment:Destroy()
		end
		self.StumbleUprightAlign:Destroy()
		self.StumbleUprightAlign = nil
	end
	self:_clearWakeupAligners()
	self:_resetDownedApproachState()
	if self.BlenderOverlayTrack and self.BlenderOverlayTrack.IsPlaying then
		pcall(function()
			(self.BlenderOverlayTrack :: AnimationTrack):Stop(0.0)
		end)
	end
	self.BlenderOverlayTrack = nil
	self:_stopBlenderWorldLoopTrack(0.0)
	if self.CarveCleaverProp then
		self.CarveCleaverProp:Destroy()
		self.CarveCleaverProp = nil
	end
	if self.HiddenToolParts then
		for part in self.HiddenToolParts do
			if part.Parent then
				part.LocalTransparencyModifier = 0.0
			end
		end
		table.clear(self.HiddenToolParts)
	end
	if self.IsLocalOwner and IS_CLIENT and self.Character and self.Character.Parent then
		self.Character:SetAttribute("LocalCarvingMonster", false)
		if self.Character:GetAttribute("ActiveRagdollRecovering") == true then
			self.Character:SetAttribute("ActiveRagdollRecovering", false)
		end
	end
	self:_stopAlsLocomotionLayer(0.0)
	self:_stopBlenderStanceLayer(0.0)
	self:_stopBlenderCombatAnim(0.0)
	self:_restoreRelaxedBallSockets()
	if self.BlenderAnimTracks then
		table.clear(self.BlenderAnimTracks)
	end
	if self.BlenderOwnedTrackSet then
		table.clear(self.BlenderOwnedTrackSet)
	end
	if self.BlenderStanceTracks then
		table.clear(self.BlenderStanceTracks)
	end
	if self.BlenderStanceWeights then
		table.clear(self.BlenderStanceWeights)
	end
	if self.BlenderAnimFolder then
		self.BlenderAnimFolder:Destroy()
		self.BlenderAnimFolder = nil
	end
	self:_cleanupAjuIKControls()

	local character = self.Character
	local humanoid = self.Humanoid
	local isAlive = humanoid ~= nil and humanoid.Parent ~= nil and humanoid.Health > 0

	if isAlive then
		self:_exitSoftLimitRagdoll()
		self:_clearProceduralTransforms()

		if self.IsLocalOwner then
			local rootPart = self.RootPart
			if rootPart and rootPart.Parent then
				rootPart.Anchored = false
				rootPart.CanCollide = self.OriginalRootCanCollide
			end

			if humanoid then
				if self.IsCatchStepping then
					humanoid:Move(Vector3.zero, false)
				end
				humanoid.AutoRotate = self.OriginalAutoRotate
				humanoid.WalkSpeed = self.OriginalWalkSpeed
				humanoid.HipHeight = self.OriginalHipHeight
				humanoid.PlatformStand = false
				self:_setAnimateScriptEnabled(true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Running, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Landed, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)

				if self.Joints then
					for _, joint in self.Joints do
						if joint.Part.Parent then
							joint.Part.CanCollide = joint.OriginalCanCollide
						end
					end
				end
			end
		end

		if self.ClientFallbackNoCollides then
			for _, fallback in self.ClientFallbackNoCollides do
				fallback:Destroy()
			end
		end
	elseif character and character.Parent then
		self.SoftLimitState = nil
		if self.IsLocalOwner then
			self:_setAnimateScriptEnabled(false)
		end
		applyDeadCorpsePhysics(character, self.IsLocalOwner)
	end

	if self.ClientFallbackNoCollides then
		table.clear(self.ClientFallbackNoCollides)
	end
	if self.Joints then
		table.clear(self.Joints)
	end
	if self.JointsByName then
		table.clear(self.JointsByName)
	end
	if self.BodyParts then
		table.clear(self.BodyParts)
	end
	if self.LimpTrackedParts then
		table.clear(self.LimpTrackedParts)
	end
	if self.BulletTouchedJoints then
		table.clear(self.BulletTouchedJoints)
	end
	self.OnLimpChanged = nil
	self.OnAutoModeChanged = nil
	self.OnStatusChanged = nil
	self.OnMedicalCancelled = nil
end


return ActiveRagdollController
