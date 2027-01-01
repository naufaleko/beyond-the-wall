--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local MonsterComponentService = require(script.Parent.Parent:WaitForChild("MonsterComponentService"))
local MonsterRigBuilder = require(script.Parent.Parent:WaitForChild("MonsterRigBuilder"))

export type BuiltMonsterRig = MonsterRigBuilder.BuiltMonsterRig
export type LimbName = LimbTypes.LimbName
export type MonsterRuntime = MonsterComponentService.MonsterRuntime
export type MonsterSpeciesDef = MonsterConfig.MonsterSpeciesDef
export type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type BuiltMonsterRig = MonsterRigBuilder.BuiltMonsterRig
export type LimbName = LimbTypes.LimbName
export type MonsterRuntime = MonsterComponentService.MonsterRuntime
export type MonsterSpeciesDef = MonsterConfig.MonsterSpeciesDef
export type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type AiPhase =
	"Patrol"
	| "Chase"
	| "TelegraphMelee"
	| "Lunging"
	| "SlashCombo2"
	| "TelegraphPounce"
	| "Pouncing"
	| "TelegraphShriek"
	| "TelegraphTailLash"
	| "TelegraphCharge"
	| "Charging"
	| "TelegraphSpit"
	| "HoundBiteWindup"
	| "HoundBite"
	| "HoundGrabWindup"
	| "HoundGrab"
	| "HoundDrag"
	| "HoundAcidWindup"
	| "HoundAcidRun"
	| "HoundRecover"
	| "AlphaClaws"
	| "AlphaLeapWindup"
	| "AlphaLeap"
	| "AlphaPin"
	| "AlphaHowlWindup"
	| "AlphaHowl"
	| "AlphaRecover"
	| "LurkerClaws"
	| "LurkerSonarWindup"
	| "LurkerSonar"
	| "LurkerScreamWindup"
	| "LurkerScream"
	| "LurkerGrabWindup"
	| "LurkerGrab"
	| "LurkerHold"
	| "LurkerRecover"
	| "CrawlerSweep"
	| "CrawlerCoil"
	| "CrawlerSnap"
	| "CrawlerRoll"
	| "CrawlerBile"
	| "CrawlerRecover"
	| "BehemothGore"
	| "BehemothStomp"
	| "BehemothPaw"
	| "BehemothCharge"
	| "BehemothSkid"
	| "BehemothCrash"
	| "BehemothRecover"
	| "Return"
	| "Dead"

export type MonsterSlot = {
	SlotId: string,
	Species: MonsterSpeciesDef,
	AnchorPosition: Vector3,
	AreaPool: { Vector3 }?,
	RandomSpawnRadius: number,
	HomePosition: Vector3,
	PatrolRadius: number,
	Rig: BuiltMonsterRig?,
	Runtime: MonsterRuntime?,
	Phase: AiPhase,
	Position: Vector3,
	Yaw: number,
	StridePhase: number,
	CurrentMoveSpeed: number,
	LastReplicatedSpeed: number,
	TargetPlayer: Player?,
	TargetNpc: Model?,
	PatrolGoal: Vector3,
	PatrolPlan: { Vector3 },
	PatrolAngle: number,
	PathWaypoints: { Vector3 },
	PathIndex: number,
	NextPathComputeAt: number,
	LastPathGoal: Vector3?,
	TrailPoints: { Vector3 },
	NextTrailRecordAt: number,
	PatrolWaiting: boolean,
	PatrolWaitUntil: number,
	LastHabitAttr: string,
	PhaseStartAt: number,
	PhaseDuration: number,
	PhaseEndAt: number,
	AimLocked: boolean,
	LockedSpitPos: Vector3,
	PounceStartPos: Vector3,
	PounceGoalPos: Vector3,
	NextMeleeAt: number,
	NextChargeAt: number,
	NextSpitAt: number,
	NextPounceAt: number,
	NextShriekAt: number,
	NextTailLashAt: number,
	Enraged: boolean,
	FrenzyUntil: number?,
	HeardUntil: number?,
	LungeDir: Vector3,
	FallRagdollUntil: number,
	PendingFallDamage: number,
	HitPlayersThisAttack: { [Player]: boolean },
	EvadedPlayersThisAttack: { [Player]: boolean },
	LastCombatAt: number,
	LastAggroSfxAt: number,
	AlertExpiresAt: number,
	AlertLeashBonus: number,
	CorpseExpireAt: number?,
	RespawnAt: number?,
}

export type GlobClot = {
	Part: Part,
	Mesh: SpecialMesh,
	BaseScale: Vector3,
	OrbitRadius: number,
	AxialZ: number,
	SpinSpeed: number,
	Phase: number,
}

export type AcidProjectile = {
	Model: Model,
	Part: Part,
	CoreMesh: SpecialMesh,
	Membrane: Part,
	MembraneMesh: SpecialMesh,
	Light: PointLight,
	Trail: Trail,
	Emitters: { ParticleEmitter },
	Clots: { GlobClot },
	BaseDiameter: number,
	BaseColor: Color3,
	SpawnedAt: number,
	Position: Vector3,
	Velocity: Vector3,
	Damage: number,
	LimbDamage: number,
	BleedRate: number,
	SplashRadius: number,
	ExpiresAt: number,
	PoolSec: number?,
	OnLanded: ((Vector3) -> ())?,
}

export type AcidGlobOptions = {
	Speed: number,
	SplashRadius: number,
	PoolSec: number,
	OnLanded: (Vector3) -> (),
}

export type BlisterNode = {
	Shell: Part,
	ShellMesh: SpecialMesh,
	Core: Part,
	CoreMesh: SpecialMesh,
	PopAttachment: Attachment,
	PopEmitter: ParticleEmitter,
}

export type ServiceState = {
	RemotesRef: SurvivalRemoteBundle?,
	MonsterFolder: Folder?,
	Slots: { MonsterSlot },
	AcidProjectiles: { AcidProjectile },
}

return {}
