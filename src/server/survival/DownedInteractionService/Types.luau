--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

export type CharacterRemoteBundle = CharacterRemotes.RemoteBundle
export type DownedAction = SurvivalTypes.DownedAction
export type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type DownedSession = {
	Character: Model,
	Anchor: BasePart,
	Robbed: boolean,
}

export type ActiveHold = {
	Action: DownedAction,
	Victim: Model,
	StartedAt: number,
	IsMobile: boolean,
}

export type CarrySession = {
	Rescuer: Player,
	RescuerChar: Model,
	Victim: Model,
	Instances: { Instance },
	SavedGroups: { [BasePart]: string },
	SavedPhysProps: { [BasePart]: PhysicalProperties? },
	PrevWalkSpeed: number,
	AppliedWalkSpeed: number,
}

export type FinisherSession = {
	Actor: Player,
	ActorChar: Model,
	Victim: Model,
	PrevWalkSpeed: number,
	AppliedWalkSpeed: number,
	NoCollides: { NoCollisionConstraint },
	EndsAt: number,
}

export type ServiceState = {
	Sessions: { [Model]: DownedSession },
	ActiveHolds: { [Player]: ActiveHold },
	CarriesByRescuer: { [Player]: CarrySession },
	CarriedVictims: { [Model]: CarrySession },
	FinishersByActor: { [Player]: FinisherSession },
	FinisherVictims: { [Model]: FinisherSession },
	LastFinisherStyleByActor: { [Player]: string },
	Remotes: SurvivalRemoteBundle?,
	CharRemotesRef: CharacterRemoteBundle?,
}

return {}
