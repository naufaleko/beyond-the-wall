--!strict

-- Single source of truth for Casual 5-Pillar Duel (Guard, Attack, Parry, Dodge, Shield Break) & 7-10 Hit Meta
export type GuardDirection = "Left" | "Top" | "Right"
export type DuelAttackType = "Light" | "Heavy"
export type DuelReactionKind = "None" | "BlockRecoil" | "ParryRiposte" | "ParriedStagger" | "ShieldBreakStumble"
export type DuelDodgeDir = "None" | "Left" | "Right" | "Back" | "Forward"

local DuelConfig = {}

DuelConfig.Directions = table.freeze({ "Left", "Top", "Right" }) :: { GuardDirection }

DuelConfig.LockOn = table.freeze({
	MaxAcquireRangeStuds = 26.0,
	MaxMaintainRangeStuds = 34.0,
	EngageReachStuds = 8.4,
	CloseInStepDistanceStuds = 4.4,
	-- Natural 1-step forward walk-in before swinging when locked-on slightly out of comfortable blade reach
	StepInTriggerDistStuds = 6.6,
	StepInStopDistStuds = 5.6,
	StepInMaxSec = 0.26,
	StrafeWalkSpeed = 10.5,
	OosWalkSpeed = 7.6,
})

DuelConfig.Locomotion = table.freeze({
	WalkSpeed = 8.5,
	JogSpeed = 16.0,
	SprintSpeed = 22.0,
})

-- Casual-friendly readable Duel timings tuned for Roblox multiplayer latency (60-150ms)
DuelConfig.Timing = table.freeze({
	LightDurationSec = 0.64,
	HeavyDurationSec = 0.94,
	-- VisualImpactRatio = exact moment enemy blade crosses guard & contracting ring touches outer arc
	LightVisualImpactRatio = 0.78,
	HeavyVisualImpactRatio = 0.80,
	-- Server ImpactRatio stays live past VisualImpactRatio so normal Roblox ping never drops crisp Parries
	LightImpactRatio = 0.90,
	HeavyImpactRatio = 0.92,
	LightParryStartRatio = 0.34,
	LightParryEndRatio = 0.90,
	HeavyParryStartRatio = 0.38,
	HeavyParryEndRatio = 0.92,
	-- Casual-friendly server lag grace + early input buffer so slightly early Parry taps connect reliably
	ParryLagCompensationSec = 0.14,
	ParryBufferLeadSec = 0.28,
	AutoParryGraceSec = 0.38,
	-- Clean 1-tier Parry stagger & simple counter follow-up window (no complex 2-tier Riposte rules)
	ParryStaggerMinSec = 0.65,
	ParryStaggerMaxSec = 0.92,
	ParryCounterWindowSec = 1.15,
	ParryCounterSpeedMult = 0.88,
	-- 2-state Stamina: Shield Break Stumble refills smoothly 0% -> 100% (~2.02s total) then immediately restores full combat
	ExhaustBreathPauseSec = 0.20,
	ExhaustStumbleSec = 2.02,
	ExhaustKnockbackMassMult = 11.5,
	BlockRecoilDurationSec = 0.22,
	PostAttackGuardLockSec = 0.14,
	PostAttackChainDelaySec = 0.08,
	-- Brief breather after Hit 3 Combo Finisher pushback so fights return cleanly to neutral instead of 100-0 loops
	ComboFinisherResetDelaySec = 0.22,
	StumbleComboChainDelaySec = 0.06,
	BlockedLightRecoverySec = 0.30,
	BlockedHeavyRecoverySec = 0.24,
	FreeFlowDeflectRecoilCooldownSec = 0.38,
	ComboWindowSec = 2.4,
	ComboChainSpeedMult = 0.92,
	SameDirSpamWindowSec = 2.4,
	ParryAttemptCooldownSec = 0.16,
	DodgeDurationSec = 0.34,
	DodgeIFrameDurationSec = 0.28,
	DodgeCooldownSec = 0.52,
	DodgeSpeedStuds = 38.0,
	-- 2-Stage Quick Dodge combo: press Dodge again within 0.20s..0.78s to chain into a Long Evasive Roll
	DodgeChainMinSec = 0.20,
	DodgeChainWindowSec = 0.78,
	RollDodgeDurationSec = 0.44,
	RollDodgeIFrameSec = 0.38,
	RollDodgeCooldownSec = 0.78,
	RollDodgeSpeedStuds = 50.0,
	GuardSwitchCooldownSec = 0.025,
})

DuelConfig.Stamina = table.freeze({
	Max = 100.0,
	LowEnergyThreshold = 30.0,
	RegenPerSec = 24.0,
	-- Smooth 0% -> 100% refill during Shield Break (~0.20s pause + 1.82s refill = ~2.02s total, zero 50-99% Winded limbo)
	ExhaustRechargePerSec = 55.0,
	RegenDelaySec = 1.25,
	LightCost = 14.0,
	HeavyCost = 22.0,
	DodgeCost = 14.0,
	RollDodgeCost = 22.0,
	SameDirSpamStaminaMult = 1.35,
	BlockLightChipCost = 8.0,
	BlockHeavyChipCost = 15.0,
	-- Extra attacker energy burn when attacks bounce off a solid Block
	AttackerBlockedLightDrain = 6.0,
	AttackerBlockedHeavyDrain = 10.0,
	ParriedPenaltyCost = 26.0,
	ParryRewardStamina = 20.0,
	-- Sprint drains stamina smoothly down to a 2.0 floor without triggering ShieldBreakStumble self-stun
	SprintDrainPerSec = 11.0,
	SprintMinStartStamina = 12.0,
	SprintStopFloorStamina = 2.0,
	SprintRegenDelaySec = 0.85,
})

DuelConfig.Damage = table.freeze({
	-- 7-10 hit TTK (~3 flowing combos to Down/KO from 100 Vitality) so fights reward guard reads & directional mix-ups
	LightLimbDamage = 18.0,
	LightVitalityDamage = 8.0,
	LightBleedRate = 0.6,
	HeavyLimbDamage = 28.0,
	HeavyVitalityDamage = 13.0,
	HeavyBleedRate = 1.0,
	ParryCounterBonusMult = 1.15,
	Combo2BonusMult = 1.00,
	Combo3PlusBonusMult = 1.10,
	SameDirSpamDamageMult = 0.80,
	TopHeadWeakpointMult = 1.15,
	DuelArmTraumaMult = 1.15,
	-- Unlocked Free-Flow swings against an alert blade-armed human front/side deflect into 30% glancing damage
	FreeFlowDeflectDamageMult = 0.30,
	FreeFlowDeflectFacingDot = 0.15,
	FreeFlowDeflectRecoilMassMult = 8.0,
})

DuelConfig.BulletGraze = table.freeze({
	Enabled = true,
	FacingDotThreshold = 0.25,
	DamageMultiplier = 0.32,
	StaminaCostLight = 15.0,
	CqbStuffRangeStuds = 5.5,
})

-- Mirror helper: when facing opponent head-on, attacker's Left strike lands on defender's Right side (and vice versa)
function DuelConfig.MirrorDirection(dir: GuardDirection): GuardDirection
	if dir == "Left" then
		return "Right"
	elseif dir == "Right" then
		return "Left"
	end
	return "Top"
end

function DuelConfig.IsValidDirection(raw: unknown): boolean
	return raw == "Left" or raw == "Top" or raw == "Right"
end

-- Linearly scale stagger windows from minVal (100% fresh energy) up to maxVal (0% exhausted)
function DuelConfig.ScaleByFatigue(minVal: number, maxVal: number, stamina: number): number
	local ratio = math.clamp(stamina / math.max(DuelConfig.Stamina.Max, 1.0), 0.0, 1.0)
	local fatigue = 1.0 - ratio
	return minVal + (maxVal - minVal) * fatigue
end

-- Map incoming strike direction (in defender's frame) directly to 15-Limb anatomy
function DuelConfig.PickTargetLimb(defenderIncomingDir: GuardDirection, isHeavy: boolean): string
	if defenderIncomingDir == "Top" then
		return if isHeavy then "Head" else "UpperTorso"
	elseif defenderIncomingDir == "Left" then
		return if isHeavy then "LeftUpperArm" else "LeftLowerArm"
	else
		return if isHeavy then "RightUpperArm" else "RightLowerArm"
	end
end

return table.freeze(DuelConfig)
