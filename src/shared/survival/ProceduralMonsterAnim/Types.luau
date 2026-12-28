--!strict

export type LegAnimJoints = {
	Hip: AnimationConstraint?,
	Knee: AnimationConstraint?,
	Ankle: AnimationConstraint?,
}

export type QuadrupedAnimRig = {
	Root: AnimationConstraint?,
	Waist: AnimationConstraint?,
	Neck: AnimationConstraint?,
	Tail: AnimationConstraint?,
	FL: LegAnimJoints,
	FR: LegAnimJoints,
	RL: LegAnimJoints,
	RR: LegAnimJoints,
}

export type WorldFootPin = {
	AnkleWorldPos: Vector3,
	SwingAlpha: number,
	GroundSlopePitchRad: number,
	PinWeight: number,
}

export type WorldFootPinSet = {
	FL: WorldFootPin?,
	FR: WorldFootPin?,
	RL: WorldFootPin?,
	RR: WorldFootPin?,
}

export type QuadrupedAnimInput = {
	SpeciesId: string,
	Dt: number,
	IdleClock: number,
	StridePhase: number,
	MoveSpeedStuds: number,
	WalkSpeedRef: number,
	RunSpeedRef: number,
	TelegraphState: string,
	TelegraphElapsed: number,
	BodyPitchRad: number,
	BodyRollRad: number,
	CrippledLeft: boolean,
	CrippledRight: boolean,
	YawRateRad: number?,
	IdleHabit: string?,
	Deafened: boolean?,
	ActionPose: string?,
	LegCollapsed: boolean?,
	RootWorldCF: CFrame?,
	WorldFootPins: WorldFootPinSet?,
}

export type LegJointOffsets = {
	Hip: Vector3,
	Knee: Vector3,
	Ankle: Vector3,
	SoleHeight: number,
	RestReach: number,
}

export type SpeciesAnatomy = {
	HipHeight: number,
	Waist: Vector3,
	FL: LegJointOffsets,
	FR: LegJointOffsets,
	RL: LegJointOffsets,
	RR: LegJointOffsets,
}

export type GaitTimingInfo = {
	StrideLength: number,
	GaitTier: "Idle" | "Walk" | "Trot" | "Gallop",
	MoveWeight: number,
	TrotAlpha: number,
	GallopAlpha: number,
	StanceDuty: number,
	LegOffsets: {
		FL: number,
		FR: number,
		RL: number,
		RR: number,
	},
}

export type KeyPoint = { U: number, V: number }

return {}
