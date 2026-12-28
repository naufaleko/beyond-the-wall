--!strict

export type LimbName =
	"Head"
	| "UpperTorso"
	| "LowerTorso"
	| "LeftUpperArm"
	| "LeftLowerArm"
	| "LeftHand"
	| "RightUpperArm"
	| "RightLowerArm"
	| "RightHand"
	| "LeftUpperLeg"
	| "LeftLowerLeg"
	| "LeftFoot"
	| "RightUpperLeg"
	| "RightLowerLeg"
	| "RightFoot"

export type LimbStatus = "Healthy" | "Injured" | "Critical" | "Broken"

export type LimbRegion = "Head" | "Torso" | "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"

export type LimbLayoutRect = {
	X: number,
	Y: number,
	W: number,
	H: number,
}

export type LimbDefinition = {
	Name: LimbName,
	DisplayName: string,
	ShortLabel: string,
	JointName: string,
	Region: LimbRegion,
	MaxHealth: number,
	Layout: LimbLayoutRect,
}

export type LimbHealthEntry = {
	Health: number,
	MaxHealth: number,
	Status: LimbStatus,
}

export type CharacterLimbState = { [LimbName]: LimbHealthEntry }

return nil
