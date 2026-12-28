--!strict

local Shared = script.Parent.Parent
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local ProceduralArmIK = require(Shared:WaitForChild("ProceduralArmIK"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

export type RagdollMode = RagdollConfig.RagdollMode
export type InternalState = RagdollConfig.InternalState
export type JointGroup = RagdollConfig.JointGroup
export type BulletImpactPayload = WeaponConfig.BulletImpactPayload

export type StumbleModifiers = {
	SwayScale: number,
	DriftScale: number,
	SpeedScale: number,
	ExhaustDip: number,
	AllowIdleStagger: boolean,
}

export type HitReactionHost = {
	Character: Model,
	IsLocalOwner: boolean,
	GetInternalState: () -> InternalState,
	GetCurrentMode: () -> RagdollMode,
	GetRecoveryAlpha: () -> number,
	IsRecoveringFromRagdoll: () -> boolean,
	IsCrawling: () -> boolean,
	GetWakeupFloorBraceInfo: () -> (boolean, boolean, number, number),
	GetWallBraceTarget: () -> (boolean, Vector3, number),
	GetWeaponAimPitch: () -> number?,
	GetRootPart: () -> BasePart?,
	GetUpperTorso: () -> BasePart?,
	GetHumanoid: () -> Humanoid?,
	GetArmIK: () -> ProceduralArmIK.ProceduralArmIK?,
	ApplyOverlayOffset: (jointName: string, offset: CFrame) -> (),
	BlendOverlayAbsolute: (jointName: string, target: CFrame, alpha: number) -> (),
	WriteGroupTuning: (
		group: JointGroup,
		sideFilter: number?,
		isKinematic: boolean,
		maxTorque: number,
		maxForce: number,
		angStrength: number,
		angDamping: number,
		linStrength: number,
		linDamping: number
	) -> (),
	RestoreDefaultJointTuning: (groupFilter: JointGroup?) -> (),
	ResetArmTransforms: (sideSign: number) -> (),
	RequestModeChange: (mode: RagdollMode, reason: string, autoReturnMode: RagdollMode?) -> (),
	TriggerMicroStaggerStep: (worldDir: Vector3, duration: number, speed: number) -> (),
	AddSpringKick: (rollVel: number, pitchVel: number, bounceVel: number) -> (),
	AddStumbleImpulse: (worldPush: Vector3, strength: number) -> (),
	NotifyStatusChanged: () -> (),
	ReleaseUnusedOverlays: () -> (),
	HoldCurrentDeadPose: (dampingScale: number) -> (),
}

export type HitReactionControllerImpl = {
	__index: HitReactionControllerImpl,
	new: (host: HitReactionHost) -> HitReactionController,
	TriggerForCharacter: (
		character: Model,
		limbName: string,
		bulletDir: Vector3,
		hitPos: Vector3,
		shooterPos: Vector3?,
		impactPayload: BulletImpactPayload?
	) -> (),
	TriggerStumbleImpulse: (character: Model, worldPush: Vector3, strength: number) -> (),
	Initialize: (self: HitReactionController) -> (),
	Destroy: (self: HitReactionController) -> (),
	TriggerBulletHit: (
		self: HitReactionController,
		limbName: string,
		bulletDir: Vector3,
		hitPos: Vector3,
		shooterPos: Vector3?,
		impactPayload: BulletImpactPayload?
	) -> (),
	OnModeChanged: (self: HitReactionController, newMode: RagdollMode, previousState: InternalState) -> (),
	Step: (self: HitReactionController, dt: number) -> (),
	GetArmJointOverride: (
		self: HitReactionController,
		constraintName: string
	) -> (boolean?, number?, number?, number?, number?, number?, number?),
	IsArmWounded: (self: HitReactionController, sideSign: number) -> boolean,
	RefreshArmInjuryState: (self: HitReactionController) -> (),
	GetBusyArms: (self: HitReactionController) -> (boolean, boolean),
	IsSuppressedForCatchFall: (self: HitReactionController) -> boolean,
	ShouldShieldStandingStability: (
		self: HitReactionController,
		internalState: InternalState,
		leftLegStrength: number,
		rightLegStrength: number
	) -> boolean,
	GetStumbleModifiers: (self: HitReactionController, hasLimp: boolean) -> StumbleModifiers,
	GetLimpSpeedScale: (self: HitReactionController) -> number,
	GetRecoveryDurationScale: (self: HitReactionController) -> number,
	CanAutoRecover: (self: HitReactionController) -> boolean,
	GetVitalityState: (self: HitReactionController) -> (number, boolean, boolean, boolean),
	_bindListeners: (self: HitReactionController) -> (),
	_syncTraumaFromAttributes: (self: HitReactionController) -> (),
	_refreshArmInjuryState: (self: HitReactionController) -> (),
	_stepImpactRecoil: (self: HitReactionController, dt: number, state: InternalState) -> boolean,
	_stepMortalCollapse: (self: HitReactionController, dt: number) -> boolean,
	_stepGroundAgonyOrWrithe: (self: HitReactionController, dt: number, state: InternalState) -> boolean,
	_stepStandingWoundClutch: (self: HitReactionController, dt: number, state: InternalState) -> boolean,
	_stepGazeLookAt: (self: HitReactionController, dt: number, state: InternalState) -> boolean,
	_pickClutchArms: (self: HitReactionController, woundLimb: string) -> (number, number),
	_applyArmReach: (
		self: HitReactionController,
		sideSign: number,
		woundPart: BasePart,
		woundLimb: string,
		alpha: number,
		shiver: number
	) -> boolean,
}

export type HitReactionController = typeof(setmetatable(
	{} :: {
		Host: HitReactionHost,
		Character: Model,
		IsLocalOwner: boolean,
		Connections: { RBXScriptConnection },
		TrackedArmParts: { [BasePart]: boolean },
		Initialized: boolean,
		IsDestroyed: boolean,
		Clock: number,

		VitalityRatio: number,
		IsBleeding: boolean,
		IsAgonyCurling: boolean,
		IsMortallyDying: boolean,
		IsDead: boolean,
		ActiveWoundLimb: string?,
		ActiveWoundOffset: Vector3,
		ActiveWoundNormal: Vector3,

		LeftArmWounded: boolean,
		RightArmWounded: boolean,
		LeftArmStrength: number,
		RightArmStrength: number,

		TorsoShieldTimer: number,
		ImpactTimer: number,
		ImpactDuration: number,
		ImpactLocalDir: Vector3,
		ImpactRegion: string,
		ImpactSideSign: number,
		ImpactHitBack: boolean,

		WoundClutchBlend: number,
		ClutchPrimarySide: number,
		ClutchSecondarySide: number,
		MortalFadeElapsed: number,
		GroundTorquesModified: boolean,
		HeadshotForcedGround: boolean,

		GazeThreatTimer: number,
		GazeThreatWorldPos: Vector3?,
		GazeSmoothedYaw: number,
		GazeSmoothedPitch: number,
	},
	{} :: HitReactionControllerImpl
))

return {}
