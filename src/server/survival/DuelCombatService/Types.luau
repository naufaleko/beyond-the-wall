--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

export type CharacterRemoteBundle = CharacterRemotes.RemoteBundle
export type CombatHooks = SurvivalTypes.CombatHooks
export type GuardDirection = DuelConfig.GuardDirection
export type DuelDodgeDir = DuelConfig.DuelDodgeDir
export type LimbName = LimbTypes.LimbName
export type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
export type BulletImpactPayload = WeaponConfig.BulletImpactPayload

export type ActiveDuelAttack = {
	Id: number,
	Target: Model?,
	Direction: GuardDirection,
	IsHeavy: boolean,
	StartAt: number,
	Duration: number,
	ImpactAt: number,
	ParryStartAt: number,
	ParryEndAt: number,
	Resolved: boolean,
	ParryCounterBonus: boolean,
	IsSpamDir: boolean,
	Unblockable: boolean,
}

export type FighterState = {
	Model: Model,
	Player: Player?,
	Guard: GuardDirection,
	LastGuardSwitchAt: number,
	LockedTarget: Model?,
	Stamina: number,
	LastReplicatedStamina: number,
	IsOos: boolean,
	LastStaminaSpendAt: number,
	DodgeIFrameUntil: number,
	LastDodgeAt: number,
	LastDodgeStage: number,
	LastParryAttemptAt: number,
	ParryInvulnUntil: number,
	BufferedParryDir: GuardDirection?,
	BufferedParryAttackId: number,
	BufferedParryUntil: number,
	StaggeredUntil: number,
	GuardLockedUntil: number,
	AttackCooldownUntil: number,
	ExhaustStumbleUntil: number,
	ExhaustBreathPauseUntil: number,
	ExhaustOpen: boolean,
	ExhaustForcedStumble: boolean,
	ExhaustStumbleSeq: number,
	ComboCount: number,
	LastComboHitAt: number,
	ComboTarget: Model?,
	LastAttackDir: GuardDirection?,
	LastAttackDirAt: number,
	ParryCounterUntil: number,
	ParryCounterTarget: Model?,
	ActiveAttack: ActiveDuelAttack?,
	IsSprinting: boolean,
	IsWalkToggled: boolean,
	LastSprintDrainAt: number,
}

export type ServiceState = {
	CombatHooks: CombatHooks,
	Fighters: { [Model]: FighterState },
	SurvivalRemotesRef: SurvivalRemoteBundle?,
	CharRemotesRef: CharacterRemoteBundle?,
	AttackSeq: number,
}

return {}
