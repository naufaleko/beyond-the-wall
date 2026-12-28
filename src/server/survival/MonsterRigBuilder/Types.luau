--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local ProceduralMonsterAnim = require(SurvivalShared:WaitForChild("ProceduralMonsterAnim"))

type QuadrupedAnimRig = ProceduralMonsterAnim.QuadrupedAnimRig

export type MonsterPhysicsMode = "ActiveWalk" | "Stumble" | "FullRagdoll"

export type MonsterLegChain = {
	UpperLeg: BasePart,
	LowerLeg: BasePart,
	Foot: BasePart,
	HipAnim: AnimationConstraint,
	KneeAnim: AnimationConstraint,
	AnkleAnim: AnimationConstraint,
	HipSocket: BallSocketConstraint,
	KneeSocket: BallSocketConstraint,
	AnkleSocket: BallSocketConstraint,
}

export type BuiltMonsterRig = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	UpperTorso: BasePart,
	LowerTorso: BasePart,
	HeadPivot: BasePart,
	TailPivot: BasePart,
	GoalAttachment: Attachment,
	AlignPos: AlignPosition,
	AlignOri: AlignOrientation,
	RootAnim: AnimationConstraint,
	RootSocket: BallSocketConstraint,
	WaistAnim: AnimationConstraint?,
	WaistSocket: BallSocketConstraint?,
	NeckAnim: AnimationConstraint?,
	NeckSocket: BallSocketConstraint?,
	TailAnim: AnimationConstraint?,
	TailSocket: BallSocketConstraint?,
	Legs: {
		FL: MonsterLegChain?,
		FR: MonsterLegChain?,
		RL: MonsterLegChain?,
		RR: MonsterLegChain?,
	},
	AnimJoints: QuadrupedAnimRig,
	SpeciesId: string,
	IsBipedal: boolean,
	WalkSpeedRef: number,
	RunSpeedRef: number,
	MoveSpeedStuds: number,
	IdleClock: number,
	LastTelegraph: string,
	TelegraphStartClock: number,
	LastWendigoPose: string,
	WendigoPoseStartClock: number,
	BodyParts: { BasePart },
	VisorPart: BasePart?,
	CorePart: BasePart?,
	CoreLight: PointLight?,
	ComponentParts: { [string]: BasePart },
	ComponentWelds: { [string]: WeldConstraint },
	HipHeight: number,
	IsCustomTemplate: boolean,
	PhysicsMode: MonsterPhysicsMode,
	StridePhase: number,
	SpeedRatio: number,
	BodyPitchRad: number,
	BodyRollRad: number,
	CrippledLeft: boolean,
	CrippledRight: boolean,
}


export type SpeciesJointSpec = {
	IsBipedal: boolean,
	HipHeight: number,
	UpperTorsoBlenderCenter: Vector3,
	Waist: Vector3,
	Neck: Vector3,
	TailJoint: Vector3,
	FL: { Hip: Vector3, Knee: Vector3, Ankle: Vector3 },
	FR: { Hip: Vector3, Knee: Vector3, Ankle: Vector3 },
	RL: { Hip: Vector3, Knee: Vector3, Ankle: Vector3 },
	RR: { Hip: Vector3, Knee: Vector3, Ankle: Vector3 },
}

return {}
