--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))

export type LimbName = LimbTypes.LimbName
export type LimbRegion = LimbTypes.LimbRegion
export type CharacterLimbState = LimbTypes.CharacterLimbState
export type DeathObserver = (victimChar: Model, lastAttacker: Player?, lastAttackAt: number) -> ()

export type AttackerRecord = {
	Player: Player,
	At: number,
}

export type TraumaState = {
	Vitality: number,
	VitalityFloor: number,
	BleedRate: number,
	IsBleeding: boolean,
	IsAgonyCurl: boolean,
	IsMortallyDying: boolean,
	IsDead: boolean,
	MortalTimer: number,
	ActiveWoundLimb: LimbName?,
	ActiveWoundOffset: Vector3,
	ActiveWoundNormal: Vector3,
}

export type SavedDecalState = {
	Decal: Decal,
	Transparency: number,
}

export type SavedAccessoryPart = {
	Part: BasePart,
	Transparency: number,
	CanQuery: boolean,
	CanTouch: boolean,
	WrapLayer: WrapLayer?,
	WrapLayerEnabled: boolean,
	DetachedAccessory: Accessory?,
}

export type SavedLimbVisual = {
	Part: BasePart,
	Transparency: number,
	CanQuery: boolean,
	CanTouch: boolean,
	Massless: boolean,
	Decals: { SavedDecalState },
	Accessories: { SavedAccessoryPart },
}

export type SeveredCloneEntry = {
	SourcePart: BasePart,
	AttachedAccessories: { BasePart },
}

export type ServiceState = {
	DownedStateAttribute: string,
	CharacterStates: { [Model]: CharacterLimbState },
	TraumaStates: { [Model]: TraumaState },
	SeveredByCharacter: { [Model]: { [string]: SavedLimbVisual } },
	SeveredDebrisByCharacter: { [Model]: { Model } },
	SeveredPieceSeq: number,
	StumpsByCharacter: { [Model]: { Instance } },
	WoundEffectsByCharacter: { [Model]: { Attachment } },
	LastAttackers: { [Model]: AttackerRecord },
	DeathNotified: { [Model]: boolean },
	DeathObservers: { DeathObserver },
	SyncTraumaAttributes: (character: Model, trauma: TraumaState) -> (),
	GetOrCreateDebrisFolder: () -> Folder,
	KillCharacterNaturally: (character: Model) -> boolean,
}

return {}
