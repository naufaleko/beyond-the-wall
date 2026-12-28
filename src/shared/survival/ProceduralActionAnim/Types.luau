--!strict

export type FinisherStyle =
	"Blade"
	| "BladeDecap"
	| "BladeImpale"
	| "BladeTripleSlash"
	| "BladeGuillotine"
	| "BladePommelCleave"
	| "GunExec"
	| "Unarmed"
	| "UnarmedDoubleStomp"
	| "UnarmedPuntKick"
export type KneelActionKind = "Revive" | "Rob" | "Reattach"

export type DragCarryTuning = {
	ShoulderPitchDeg: number,
	MaxTorque: number,
	AngularStrength: number,
}

export type ActionPose = {
	RootOffset: CFrame,
	WaistOffset: CFrame,
	NeckOffset: CFrame,
	RightShoulder: CFrame,
	RightElbow: CFrame,
	RightWrist: CFrame,
	LeftShoulder: CFrame,
	LeftElbow: CFrame,
	LeftWrist: CFrame,
	LeftHip: CFrame,
	LeftKnee: CFrame,
	LeftAnkle: CFrame,
	RightHip: CFrame,
	RightKnee: CFrame,
	RightAnkle: CFrame,
	LegBlend: number,
}

export type Keyframe = {
	RootY: number,
	RootZ: number,
	RootPitch: number,
	RootYaw: number,
	RootRoll: number,
	WaistPitch: number,
	WaistYaw: number,
	WaistRoll: number,
	NeckPitch: number,
	NeckYaw: number,
	RShPitch: number,
	RShYaw: number,
	RShRoll: number,
	RElbow: number,
	RWristPitch: number,
	RWristRoll: number,
	LShPitch: number,
	LShYaw: number,
	LShRoll: number,
	LElbow: number,
	LWristPitch: number,
	LWristRoll: number,
	LHipPitch: number,
	LHipYaw: number,
	LHipRoll: number,
	LKnee: number,
	LAnklePitch: number,
	RHipPitch: number,
	RHipYaw: number,
	RHipRoll: number,
	RKnee: number,
	RAnklePitch: number,
}

return {}
