--!strict

-- Full-body procedural melee stances (Root + Legs + Torso + Arms + Neck), Free-Flow dash coil, Heavy Slam, 360 Whirlwind, and momentum curves

local KeyframeMath = require(script.Parent.KeyframeMath)
local Types = require(script.Types)
local FreeFlowPoses = require(script.FreeFlowPoses)
local DuelPoses = require(script.DuelPoses)

export type MeleeAttackKind = Types.MeleeAttackKind
export type MeleeEvalInput = Types.MeleeEvalInput
export type MeleePose = Types.MeleePose
type Keyframe = Types.Keyframe
type DuelAttackSpec = Types.DuelAttackSpec

local ProceduralMeleeAnim = {}

ProceduralMeleeAnim.DefaultSwingDuration = 0.46
ProceduralMeleeAnim.RunningSlashSpeedThreshold = 10.0
ProceduralMeleeAnim.ComboHoldDuration = 0.62
ProceduralMeleeAnim.ComboHoldFadeDuration = 0.26
ProceduralMeleeAnim.LandDipDuration = 0.24

local rad = KeyframeMath.rad
local quintic = KeyframeMath.quintic
local easeInQuad = KeyframeMath.easeInQuad
local smoothstep01 = KeyframeMath.smoothstep01
local easeOutExpo = KeyframeMath.easeOutExpo
local lerp = KeyframeMath.lerp
local lerpKey = KeyframeMath.lerpKey

local makePeakLoad = DuelPoses.makePeakLoad
local makeSettle = DuelPoses.makeSettle
local blendDuelGuardKey = DuelPoses.blendDuelGuardKey
local getDuelGuardKey = DuelPoses.getDuelGuardKey
local getDuelAttackSpec = DuelPoses.getDuelAttackSpec

local STAND_GUARD = FreeFlowPoses.STAND_GUARD
local WALK_GUARD = FreeFlowPoses.WALK_GUARD
local SPRINT_GUARD = FreeFlowPoses.SPRINT_GUARD
local JUMP_RISE = FreeFlowPoses.JUMP_RISE
local JUMP_FALL = FreeFlowPoses.JUMP_FALL
local COMBO_1_HOLD = FreeFlowPoses.COMBO_1_HOLD
local COMBO_2_HOLD = FreeFlowPoses.COMBO_2_HOLD
local COMBO_1_WINDUP = FreeFlowPoses.COMBO_1_WINDUP
local COMBO_1_SLASH = FreeFlowPoses.COMBO_1_SLASH
local COMBO_2_WINDUP = FreeFlowPoses.COMBO_2_WINDUP
local COMBO_2_SLASH = FreeFlowPoses.COMBO_2_SLASH
local COMBO_3_WINDUP = FreeFlowPoses.COMBO_3_WINDUP
local COMBO_3_SLASH = FreeFlowPoses.COMBO_3_SLASH
local RUN_SLASH_WINDUP = FreeFlowPoses.RUN_SLASH_WINDUP
local RUN_SLASH_IMPACT = FreeFlowPoses.RUN_SLASH_IMPACT
local JUMP_SLASH_WINDUP = FreeFlowPoses.JUMP_SLASH_WINDUP
local JUMP_SLASH_SLAM = FreeFlowPoses.JUMP_SLASH_SLAM
local FREEFLOW_DASH_COIL = FreeFlowPoses.FREEFLOW_DASH_COIL
local HEAVY_SLAM_WINDUP = FreeFlowPoses.HEAVY_SLAM_WINDUP
local HEAVY_SLAM_IMPACT = FreeFlowPoses.HEAVY_SLAM_IMPACT
local WHIRLWIND_COIL = FreeFlowPoses.WHIRLWIND_COIL
local WHIRLWIND_SPIN_END = FreeFlowPoses.WHIRLWIND_SPIN_END
local DUEL_BLOCK_RECOIL = FreeFlowPoses.DUEL_BLOCK_RECOIL
local DUEL_PARRY_RIPOSTE = FreeFlowPoses.DUEL_PARRY_RIPOSTE
local DUEL_PARRIED_STAGGER = FreeFlowPoses.DUEL_PARRIED_STAGGER
local DUEL_TOP_3_MID = DuelPoses.DUEL_TOP_3_MID
-- Shared single source of truth so animation whip, audio whoosh, and blade slash VFX fire on the exact same frame
function ProceduralMeleeAnim.GetDuelWhipStartRatio(isHeavy: boolean, comboStep: number, isRiposte: boolean?): number
	if isRiposte == true then
		return if isHeavy then 0.52 else 0.46
	end
	if isHeavy then
		return if comboStep == 2 then 0.58 else 0.62
	end
	return if comboStep == 2 then 0.54 else 0.58
end

function ProceduralMeleeAnim.GetDuelRecoveryTailSec(isHeavy: boolean): number
	return if isHeavy then 0.32 else 0.26
end

-- Forward step-in momentum speed (studs/s) synced to the explosive whip window (with rear plant on Heavy / Hit 3)
function ProceduralMeleeAnim.EvaluateDuelMomentumSpeed(comboStep: number, attackAlpha: number, isHeavy: boolean): number
	if attackAlpha <= 0.0 or attackAlpha >= 0.92 then
		return 0.0
	end
	if (isHeavy or comboStep >= 3) and attackAlpha >= 0.08 and attackAlpha < 0.30 then
		local bu = (attackAlpha - 0.08) / 0.22
		return -math.sin(bu * math.pi) * 2.2
	end
	local whipStart = ProceduralMeleeAnim.GetDuelWhipStartRatio(isHeavy, comboStep, false)
	local startA = whipStart - 0.04
	local endA = if isHeavy then 0.86 else 0.84
	if attackAlpha < startA or attackAlpha > endA then
		return 0.0
	end
	local u = (attackAlpha - startA) / math.max(endA - startA, 0.05)
	local peak = if isHeavy
		then 19.5
		elseif comboStep >= 3 then 21.0
		elseif comboStep == 2 then 15.5
		else 11.5
	return (math.sin(u * math.pi) ^ 0.68) * peak
end

-- Returns signed forward drive speed (studs/s) along attack direction for real combo momentum & impact
function ProceduralMeleeAnim.EvaluateMomentumSpeed(comboIndex: number, swingAlpha: number, isAirborne: boolean): number
	if swingAlpha <= 0.0 or swingAlpha >= 1.0 then
		return 0.0
	end

	if comboIndex == 7 then
		-- 360 Whirlwind Cleave: spinning forward drift through surrounding enemies
		if swingAlpha >= 0.14 and swingAlpha < 0.64 then
			local u = (swingAlpha - 0.14) / 0.50
			return (math.sin(u * math.pi) ^ 0.70) * 18.0
		end
		return 0.0
	elseif comboIndex == 6 then
		-- Heavy Overhead Slam: heavy rear plant -> crushing forward leap-slam
		if swingAlpha >= 0.04 and swingAlpha < 0.24 then
			local u = (swingAlpha - 0.04) / 0.20
			return -math.sin(u * math.pi) * 3.2
		elseif swingAlpha >= 0.24 and swingAlpha < 0.58 then
			local u = (swingAlpha - 0.24) / 0.34
			return (math.sin(u * math.pi) ^ 0.62) * 28.0
		end
		return 0.0
	elseif comboIndex == 5 then
		-- Jump Plunging Cleave: forward air-arc surge -> brief grounded follow-through skid
		if swingAlpha >= 0.16 and swingAlpha < 0.56 then
			local u = (swingAlpha - 0.16) / 0.40
			local peak = if isAirborne then 18.0 else 12.0
			return math.sin(u * math.pi) ^ 0.70 * peak
		end
		return 0.0
	elseif comboIndex == 4 then
		-- Running Dash-Slash: explosive forward cleave surge
		if swingAlpha >= 0.12 and swingAlpha < 0.54 then
			local u = (swingAlpha - 0.12) / 0.42
			return (math.sin(u * math.pi) ^ 0.65) * 30.0
		end
		return 0.0
	elseif comboIndex == 3 then
		-- Heavy Overhead Finisher: anticipation back-brace -> massive forward leap-slam
		if swingAlpha >= 0.05 and swingAlpha < 0.22 then
			local u = (swingAlpha - 0.05) / 0.17
			return -math.sin(u * math.pi) * 2.6
		elseif swingAlpha >= 0.22 and swingAlpha < 0.56 then
			local u = (swingAlpha - 0.22) / 0.34
			return (math.sin(u * math.pi) ^ 0.65) * 27.0
		end
		return 0.0
	elseif comboIndex == 2 then
		-- Hit 2 Backhand Rip: sweeping forward pivot step
		if swingAlpha >= 0.14 and swingAlpha < 0.50 then
			local u = (swingAlpha - 0.14) / 0.36
			return (math.sin(u * math.pi) ^ 0.70) * 21.5
		end
		return 0.0
	else
		-- Hit 1 Diagonal Cleave: subtle foot plant -> punchy forward step-in
		if swingAlpha >= 0.05 and swingAlpha < 0.17 then
			local u = (swingAlpha - 0.05) / 0.12
			return -math.sin(u * math.pi) * 1.6
		elseif swingAlpha >= 0.17 and swingAlpha < 0.50 then
			local u = (swingAlpha - 0.17) / 0.33
			return (math.sin(u * math.pi) ^ 0.70) * 19.5
		end
		return 0.0
	end
end

local function buildLocomotionStance(input: MeleeEvalInput): Keyframe
	local strafeRatio = math.clamp(input.RightSpeed / 14.0, -1.0, 1.0)

	if input.IsAirborne then
		-- Blend rising leap -> descending fall poise smoothly from VerticalSpeed
		local fallBlend = math.clamp((10.0 - input.VerticalSpeed) / 28.0, 0.0, 1.0)
		local air = lerpKey(JUMP_RISE, JUMP_FALL, quintic(fallBlend))
		return {
			RootY = air.RootY,
			RootZ = air.RootZ,
			RootPitch = air.RootPitch,
			RootYaw = air.RootYaw - strafeRatio * rad(8),
			RootRoll = air.RootRoll + strafeRatio * rad(9),
			WaistPitch = air.WaistPitch,
			WaistYaw = air.WaistYaw - strafeRatio * rad(6),
			WaistRoll = air.WaistRoll + strafeRatio * rad(6),
			RShPitch = air.RShPitch,
			RShYaw = air.RShYaw - strafeRatio * rad(8),
			RShRoll = air.RShRoll + strafeRatio * rad(6),
			RElbow = air.RElbow,
			RWristPitch = air.RWristPitch,
			RWristRoll = air.RWristRoll,
			LShPitch = air.LShPitch,
			LShYaw = air.LShYaw,
			LShRoll = air.LShRoll,
			LElbow = air.LElbow,
			LHipPitch = air.LHipPitch,
			LHipYaw = air.LHipYaw,
			LHipRoll = air.LHipRoll,
			LKnee = air.LKnee,
			LAnklePitch = air.LAnklePitch,
			RHipPitch = air.RHipPitch,
			RHipYaw = air.RHipYaw,
			RHipRoll = air.RHipRoll,
			RKnee = air.RKnee,
			RAnklePitch = air.RAnklePitch,
		}
	end

	local speed = math.max(0.0, input.PlanarSpeed)
	local walkBlend = math.clamp((speed - 1.5) / 7.5, 0.0, 1.0)
	local sprintBlend = math.clamp((speed - 9.5) / 6.5, 0.0, 1.0)

	local stance = lerpKey(STAND_GUARD, WALK_GUARD, quintic(walkBlend))
	if sprintBlend > 0.001 then
		stance = lerpKey(stance, SPRINT_GUARD, quintic(sprintBlend))
	end

	local clock = input.IdleClock
	local breath = math.sin(clock * 2.3) * 0.032 * (1.0 - walkBlend * 0.6)
	local strideFreq = lerp(6.8, 10.6, sprintBlend)
	local strideAmp = walkBlend * lerp(0.09, 0.16, sprintBlend)
	local strideWave = math.sin(clock * strideFreq) * strideAmp
	local strideCos = math.cos(clock * strideFreq) * strideAmp
	local backpedal = math.clamp(-input.ForwardSpeed / 12.0, 0.0, 1.0)

	-- Shock-absorbing crouch squash immediately after landing from a jump
	local landDip = math.clamp(input.LandDipAlpha, 0.0, 1.0)
	local landRootY = -0.32 * landDip
	local landPitch = rad(-12) * landDip
	local landKnee = rad(-28) * landDip

	return {
		RootY = stance.RootY + breath * 0.65 - math.abs(strideCos) * 0.25 + landRootY,
		RootZ = stance.RootZ - landDip * 0.14,
		RootPitch = stance.RootPitch + backpedal * rad(8) + landPitch,
		RootYaw = stance.RootYaw + strideWave * 0.45 - strafeRatio * rad(6),
		RootRoll = stance.RootRoll + strafeRatio * rad(7),
		WaistPitch = stance.WaistPitch + breath * 0.4 + backpedal * rad(10) + landPitch * 0.7,
		WaistYaw = stance.WaistYaw + strideWave * 0.55 - strafeRatio * rad(7),
		WaistRoll = stance.WaistRoll + strafeRatio * rad(6),
		RShPitch = stance.RShPitch + breath + strideWave * 1.15 - landDip * rad(16),
		RShYaw = stance.RShYaw - strideCos * 0.55 - strafeRatio * rad(10),
		RShRoll = stance.RShRoll + breath * 0.5 + strafeRatio * rad(8),
		RElbow = stance.RElbow - strideWave * 0.55 + landDip * rad(14),
		RWristPitch = stance.RWristPitch - strideCos * 0.40,
		RWristRoll = stance.RWristRoll + strafeRatio * rad(6),
		LShPitch = stance.LShPitch - strideWave * 1.35 + landDip * rad(12),
		LShYaw = stance.LShYaw + strideWave * 0.40,
		LShRoll = stance.LShRoll,
		LElbow = stance.LElbow + math.max(0.0, -strideWave) * 0.75 + landDip * rad(14),
		LHipPitch = stance.LHipPitch + landDip * rad(18),
		LHipYaw = stance.LHipYaw,
		LHipRoll = stance.LHipRoll,
		LKnee = stance.LKnee + landKnee,
		LAnklePitch = stance.LAnklePitch + landDip * rad(10),
		RHipPitch = stance.RHipPitch + landDip * rad(14),
		RHipYaw = stance.RHipYaw,
		RHipRoll = stance.RHipRoll,
		RKnee = stance.RKnee + landKnee,
		RAnklePitch = stance.RAnklePitch + landDip * rad(12),
	}
end

local function getHoldKey(holdIndex: number): Keyframe?
	if holdIndex == 1 then
		return COMBO_1_HOLD
	elseif holdIndex == 2 then
		return COMBO_2_HOLD
	end
	return nil
end

-- Cross-chest pass pose played briefly when switching ScrapCleaverBlade between RightHand and LeftHand
local HAND_SWAP_MID: Keyframe = {
	RootY = -0.18,
	RootZ = 0.04,
	RootPitch = rad(-6),
	RootYaw = rad(0),
	RootRoll = rad(0),
	WaistPitch = rad(-8),
	WaistYaw = rad(0),
	WaistRoll = rad(0),
	RShPitch = rad(64),
	RShYaw = rad(-42),
	RShRoll = rad(-14),
	RElbow = rad(96),
	RWristPitch = rad(-12),
	RWristRoll = rad(-18),
	LShPitch = rad(68),
	LShYaw = rad(42),
	LShRoll = rad(14),
	LElbow = rad(98),
	LHipPitch = rad(18),
	LHipYaw = rad(-8),
	LHipRoll = rad(-8),
	LKnee = rad(-26),
	LAnklePitch = rad(10),
	RHipPitch = rad(18),
	RHipYaw = rad(8),
	RHipRoll = rad(8),
	RKnee = rad(-26),
	RAnklePitch = rad(10),
}

-- Dedicated Duel Counter-Attack (Riposte) poses: Light Lunge-Thrust & Heavy Executioner Counter-Cleave
local DUEL_RIPOSTE_LIGHT_WINDUP: Keyframe = {
	RootY = -0.20,
	RootZ = 0.22,
	RootPitch = rad(-4),
	RootYaw = rad(-30),
	RootRoll = rad(-6),
	WaistPitch = rad(-4),
	WaistYaw = rad(-24),
	WaistRoll = rad(-4),
	RShPitch = rad(44),
	RShYaw = rad(-26),
	RShRoll = rad(28),
	RElbow = rad(102),
	RWristPitch = rad(-44),
	RWristRoll = rad(-12),
	LShPitch = rad(46),
	LShYaw = rad(26),
	LShRoll = rad(-14),
	LElbow = rad(66),
	LHipPitch = rad(30),
	LHipYaw = rad(8),
	LHipRoll = rad(-10),
	LKnee = rad(-46),
	LAnklePitch = rad(14),
	RHipPitch = rad(-20),
	RHipYaw = rad(-10),
	RHipRoll = rad(12),
	RKnee = rad(-32),
	RAnklePitch = rad(30),
}

local DUEL_RIPOSTE_LIGHT_THRUST: Keyframe = {
	RootY = -0.34,
	RootZ = -0.58,
	RootPitch = rad(-18),
	RootYaw = rad(36),
	RootRoll = rad(8),
	WaistPitch = rad(-16),
	WaistYaw = rad(32),
	WaistRoll = rad(6),
	RShPitch = rad(96),
	RShYaw = rad(12),
	RShRoll = rad(-6),
	RElbow = rad(10),
	RWristPitch = rad(-78),
	RWristRoll = rad(-8),
	LShPitch = rad(-34),
	LShYaw = rad(-26),
	LShRoll = rad(-24),
	LElbow = rad(20),
	LHipPitch = rad(58),
	LHipYaw = rad(6),
	LHipRoll = rad(-12),
	LKnee = rad(-76),
	LAnklePitch = rad(22),
	RHipPitch = rad(-32),
	RHipYaw = rad(-10),
	RHipRoll = rad(14),
	RKnee = rad(-28),
	RAnklePitch = rad(42),
}

local DUEL_RIPOSTE_HEAVY_WINDUP: Keyframe = {
	RootY = -0.06,
	RootZ = 0.30,
	RootPitch = rad(14),
	RootYaw = rad(-38),
	RootRoll = rad(-8),
	WaistPitch = rad(16),
	WaistYaw = rad(-30),
	WaistRoll = rad(-8),
	RShPitch = rad(168),
	RShYaw = rad(-24),
	RShRoll = rad(24),
	RElbow = rad(82),
	RWristPitch = rad(26),
	RWristRoll = rad(14),
	LShPitch = rad(126),
	LShYaw = rad(32),
	LShRoll = rad(-14),
	LElbow = rad(68),
	LHipPitch = rad(18),
	LHipYaw = rad(6),
	LHipRoll = rad(-10),
	LKnee = rad(-28),
	LAnklePitch = rad(10),
	RHipPitch = rad(-14),
	RHipYaw = rad(-10),
	RHipRoll = rad(12),
	RKnee = rad(-22),
	RAnklePitch = rad(24),
}

local DUEL_RIPOSTE_HEAVY_CLEAVE: Keyframe = {
	RootY = -0.48,
	RootZ = -0.62,
	RootPitch = rad(-22),
	RootYaw = rad(36),
	RootRoll = rad(8),
	WaistPitch = rad(-26),
	WaistYaw = rad(32),
	WaistRoll = rad(8),
	RShPitch = rad(18),
	RShYaw = rad(44),
	RShRoll = rad(-18),
	RElbow = rad(10),
	RWristPitch = rad(-56),
	RWristRoll = rad(-22),
	LShPitch = rad(-36),
	LShYaw = rad(-24),
	LShRoll = rad(-22),
	LElbow = rad(24),
	LHipPitch = rad(62),
	LHipYaw = rad(8),
	LHipRoll = rad(-12),
	LKnee = rad(-84),
	LAnklePitch = rad(26),
	RHipPitch = rad(-34),
	RHipYaw = rad(-12),
	RHipRoll = rad(14),
	RKnee = rad(-40),
	RAnklePitch = rad(46),
}

local function mirrorKeyframeForLeftHand(kf: Keyframe): (Keyframe, number, number)
	return {
		RootY = kf.RootY,
		RootZ = kf.RootZ,
		RootPitch = kf.RootPitch,
		RootYaw = -kf.RootYaw,
		RootRoll = -kf.RootRoll,
		WaistPitch = kf.WaistPitch,
		WaistYaw = -kf.WaistYaw,
		WaistRoll = -kf.WaistRoll,
		RShPitch = kf.LShPitch,
		RShYaw = -kf.LShYaw,
		RShRoll = -kf.LShRoll,
		RElbow = kf.LElbow,
		RWristPitch = 0.0,
		RWristRoll = 0.0,
		LShPitch = kf.RShPitch,
		LShYaw = -kf.RShYaw,
		LShRoll = -kf.RShRoll,
		LElbow = kf.RElbow,
		LHipPitch = kf.RHipPitch,
		LHipYaw = -kf.RHipYaw,
		LHipRoll = -kf.RHipRoll,
		LKnee = kf.RKnee,
		LAnklePitch = kf.RAnklePitch,
		RHipPitch = kf.LHipPitch,
		RHipYaw = -kf.LHipYaw,
		RHipRoll = -kf.LHipRoll,
		RKnee = kf.LKnee,
		RAnklePitch = kf.LAnklePitch,
	}, kf.RWristPitch, -kf.RWristRoll
end

local function flipHorizontalDir(dir: string?): string?
	if dir == "Left" then
		return "Right"
	elseif dir == "Right" then
		return "Left"
	end
	return dir
end

function ProceduralMeleeAnim.EvaluatePose(input: MeleeEvalInput): MeleePose
	local isLeftHanded = input.Handedness == "Left"
	local baseStance = buildLocomotionStance(input)

	local effectiveDuelGuard = if isLeftHanded then flipHorizontalDir(input.DuelGuard) else input.DuelGuard
	local effectiveDuelAttackDir = if isLeftHanded then flipHorizontalDir(input.DuelAttackDir) else input.DuelAttackDir

	local activeBase = baseStance
	local holdKey = if not input.IsAirborne and not input.DuelLocked then getHoldKey(input.HoldComboIndex) else nil
	if input.DuelLocked and not input.IsAirborne then
		local guardPose: Keyframe
		local gw = input.DuelGuardWeights
		if gw then
			local wl = if isLeftHanded then gw.Right else gw.Left
			local wr = if isLeftHanded then gw.Left else gw.Right
			guardPose = blendDuelGuardKey(wl, gw.Top, wr)
		else
			guardPose = getDuelGuardKey(effectiveDuelGuard)
		end
		local duelBreath = math.sin(input.IdleClock * 2.5) * 0.025
		local strafeBias = math.clamp(input.RightSpeed / 12.0, -1.0, 1.0)
		local orientedStrafe = if isLeftHanded then -strafeBias else strafeBias
		activeBase = table.clone(guardPose)
		activeBase.RootY = guardPose.RootY + duelBreath
		activeBase.RootRoll = guardPose.RootRoll + orientedStrafe * rad(8)
		activeBase.WaistRoll = guardPose.WaistRoll + orientedStrafe * rad(6)
	elseif holdKey and input.HoldBlend > 0.005 then
		activeBase = lerpKey(baseStance, holdKey, quintic(input.HoldBlend))
	end

	local k = activeBase
	local swingActive = false
	local dashAlpha = math.clamp(input.DashAlpha or 0.0, 0.0, 1.0)
	local handSwapAlpha = math.clamp(input.HandSwapAlpha or 0.0, 0.0, 1.0)
	local overrideLeft = isLeftHanded
		or handSwapAlpha > 0.02
		or input.IsAirborne
		or input.DuelLocked == true
		or dashAlpha > 0.05
		or input.PlanarSpeed >= 9.5
		or input.LandDipAlpha > 0.08
		or (holdKey ~= nil and input.HoldBlend > 0.15)

	local duelDodgeAlpha = math.clamp(input.DuelDodgeAlpha or 0.0, 0.0, 1.0)
	local duelReactionAlpha = math.clamp(input.DuelReactionAlpha or 0.0, 0.0, 1.0)

	if duelDodgeAlpha > 0.02 and input.DuelDodgeDir and input.DuelDodgeDir ~= "None" then
		-- Stage 1: Athletic sidestep; Stage 2: Deep evasive roll/dive crouch with wider roll/pitch
		swingActive = true
		overrideLeft = true
		local env = math.sin(duelDodgeAlpha * math.pi)
		local isRoll = input.DuelDodgeStage == 2
		local dodgePose = table.clone(activeBase)
		dodgePose.RootY = activeBase.RootY - (if isRoll then 0.62 else 0.24) * env
		local effectiveDodge = if isLeftHanded then flipHorizontalDir(input.DuelDodgeDir) else input.DuelDodgeDir
		if effectiveDodge == "Left" then
			dodgePose.RootRoll = activeBase.RootRoll - rad(if isRoll then 38 else 20) * env
			dodgePose.WaistRoll = activeBase.WaistRoll - rad(if isRoll then 26 else 14) * env
		elseif effectiveDodge == "Right" then
			dodgePose.RootRoll = activeBase.RootRoll + rad(if isRoll then 38 else 20) * env
			dodgePose.WaistRoll = activeBase.WaistRoll + rad(if isRoll then 26 else 14) * env
		elseif effectiveDodge == "Forward" then
			dodgePose.RootZ = activeBase.RootZ - (if isRoll then 0.45 else 0.22) * env
			dodgePose.RootPitch = activeBase.RootPitch - rad(if isRoll then 38 else 16) * env
		else
			dodgePose.RootZ = activeBase.RootZ + (if isRoll then 0.50 else 0.30) * env
			dodgePose.RootPitch = activeBase.RootPitch + rad(if isRoll then 32 else 14) * env
		end
		k = dodgePose
	elseif duelReactionAlpha > 0.02 and input.DuelReactionKind and input.DuelReactionKind ~= "None" then
		swingActive = true
		overrideLeft = true
		local peak = if input.DuelReactionKind == "ParryRiposte" then 0.14 else 0.22
		local env = if duelReactionAlpha < peak
			then easeOutExpo(duelReactionAlpha / peak)
			else (1.0 - quintic((duelReactionAlpha - peak) / (1.0 - peak)))
		local reactTarget = if input.DuelReactionKind == "ParryRiposte"
			then DUEL_PARRY_RIPOSTE
			elseif input.DuelReactionKind == "ParriedStagger" then DUEL_PARRIED_STAGGER
			else DUEL_BLOCK_RECOIL
		k = lerpKey(activeBase, reactTarget, env)
	elseif input.DuelAttackActive and input.DuelAttackAlpha ~= nil and input.DuelAttackAlpha >= 0.0 then
		-- 4-phase Free-Flow-grade Duel strike: Crisp Coil -> Taut PeakLoad -> Explosive 3-Point Whip -> Impact Hold -> Calm Recovery Tail
		swingActive = true
		overrideLeft = true
		local a = input.DuelAttackAlpha
		local isHeavy = input.DuelAttackHeavy == true
		local tailRatio = math.max(input.DuelAttackTailRatio or 0.38, 0.22)
		local recoveryEnd = 1.0 + tailRatio

		-- Blend smoothly from the previous hit's follow-through when chaining combo hits directly
		local startPose = activeBase
		local chainW = math.clamp(input.DuelChainWeight or 0.0, 0.0, 1.0)
		if chainW > 0.01 and input.DuelChainFromDir ~= nil then
			local prevDir = if isLeftHanded then flipHorizontalDir(input.DuelChainFromDir) else input.DuelChainFromDir
			local prevSpec = getDuelAttackSpec(prevDir, input.DuelChainFromHeavy == true, input.DuelChainFromStep or 1)
			startPose = lerpKey(activeBase, prevSpec.Settle, chainW)
		end

		if input.DuelAttackRiposte == true then
			if isHeavy then
				local wKey = table.clone(DUEL_RIPOSTE_HEAVY_WINDUP)
				local mKey = table.clone(DUEL_TOP_3_MID)
				local sKey = table.clone(DUEL_RIPOSTE_HEAVY_CLEAVE)
				if effectiveDuelAttackDir == "Left" then
					wKey.RShYaw = rad(38)
					mKey.RShYaw = rad(-6)
					mKey.RShPitch = rad(84)
					sKey.RShYaw = rad(-48)
					sKey.RootYaw = rad(-30)
					sKey.WaistYaw = rad(-26)
				elseif effectiveDuelAttackDir == "Right" then
					wKey.RShYaw = rad(-40)
					mKey.RShYaw = rad(6)
					mKey.RShPitch = rad(82)
					sKey.RShYaw = rad(48)
				end
				local peakW = makePeakLoad(wKey, 0.06, rad(-4), rad(4), rad(-3), rad(6), rad(8))
				local settleS = makeSettle(sKey, rad(3), rad(3), rad(-4), rad(-4))
				local whipStart = ProceduralMeleeAnim.GetDuelWhipStartRatio(true, 3, true)
				local slashEnd = 0.78
				local holdEnd = 0.95
				if a < 0.24 then
					k = lerpKey(startPose, wKey, quintic(a / 0.24))
				elseif a < whipStart then
					k = lerpKey(wKey, peakW, smoothstep01((a - 0.24) / (whipStart - 0.24)))
				elseif a < slashEnd then
					local u = (a - whipStart) / (slashEnd - whipStart)
					if u < 0.45 then
						k = lerpKey(peakW, mKey, easeInQuad(u / 0.45))
					else
						k = lerpKey(mKey, sKey, easeOutExpo((u - 0.45) / 0.55))
					end
				elseif a < holdEnd then
					k = lerpKey(sKey, settleS, smoothstep01((a - slashEnd) / (holdEnd - slashEnd)))
				else
					k = lerpKey(settleS, activeBase, quintic((a - holdEnd) / math.max(recoveryEnd - holdEnd, 0.15)))
				end
			else
				local wKey = table.clone(DUEL_RIPOSTE_LIGHT_WINDUP)
				local sKey = table.clone(DUEL_RIPOSTE_LIGHT_THRUST)
				if effectiveDuelAttackDir == "Left" then
					sKey.RShYaw = rad(24)
					sKey.RWristRoll = rad(-22)
				elseif effectiveDuelAttackDir == "Right" then
					sKey.RShYaw = rad(-14)
					sKey.RWristRoll = rad(20)
				else
					sKey.RShPitch = rad(104)
				end
				local peakW = makePeakLoad(wKey, 0.06, rad(-4), rad(-2), rad(-3), rad(6), rad(6))
				local settleS = makeSettle(sKey, rad(3), rad(2), rad(-2), rad(-4))
				local whipStart = ProceduralMeleeAnim.GetDuelWhipStartRatio(false, 1, true)
				local slashEnd = 0.76
				local holdEnd = 0.94
				if a < 0.20 then
					k = lerpKey(startPose, wKey, quintic(a / 0.20))
				elseif a < whipStart then
					k = lerpKey(wKey, peakW, smoothstep01((a - 0.20) / (whipStart - 0.20)))
				elseif a < slashEnd then
					k = lerpKey(peakW, sKey, easeOutExpo((a - whipStart) / (slashEnd - whipStart)))
				elseif a < holdEnd then
					k = lerpKey(sKey, settleS, smoothstep01((a - slashEnd) / (holdEnd - slashEnd)))
				else
					k = lerpKey(settleS, activeBase, quintic((a - holdEnd) / math.max(recoveryEnd - holdEnd, 0.15)))
				end
			end
		else
			local comboStep = if typeof(input.DuelAttackComboStep) == "number" then input.DuelAttackComboStep else 1
			local spec = getDuelAttackSpec(effectiveDuelAttackDir, isHeavy, comboStep)
			local coilEnd = if isHeavy then 0.24 else 0.22
			local whipStart = ProceduralMeleeAnim.GetDuelWhipStartRatio(isHeavy, comboStep, false)
			local slashEnd = if isHeavy then 0.80 else 0.78
			local holdEnd = if isHeavy then 0.96 else 0.95

			if a < coilEnd then
				k = lerpKey(startPose, spec.Coil, quintic(a / coilEnd))
			elseif a < whipStart then
				-- Taut muscular anticipation draw while defender reads direction & times Parry
				k = lerpKey(spec.Coil, spec.PeakLoad, smoothstep01((a - coilEnd) / math.max(whipStart - coilEnd, 0.05)))
			elseif a < slashEnd then
				-- Explosive Free-Flow-speed whip through MidApex (clean outer arc, zero chest clipping)
				local u = (a - whipStart) / math.max(slashEnd - whipStart, 0.05)
				if u < 0.45 then
					k = lerpKey(spec.PeakLoad, spec.MidApex, easeInQuad(u / 0.45))
				else
					k = lerpKey(spec.MidApex, spec.FollowThrough, easeOutExpo((u - 0.45) / 0.55))
				end
			elseif a < holdEnd then
				-- Weighty impact follow-through hold right across server ImpactRatio (0.90/0.92) & OnHitStop
				k = lerpKey(spec.FollowThrough, spec.Settle, smoothstep01((a - slashEnd) / math.max(holdEnd - slashEnd, 0.05)))
			else
				-- Calm natural return to Guard Stance across the extended post-impact recovery tail
				k = lerpKey(spec.Settle, activeBase, quintic((a - holdEnd) / math.max(recoveryEnd - holdEnd, 0.15)))
			end
		end
	elseif dashAlpha > 0.02 then
		-- Predatory low gap-closer lunge pose while rocketing into Free-Flow target
		swingActive = true
		k = lerpKey(activeBase, FREEFLOW_DASH_COIL, quintic(dashAlpha))
	elseif input.SwingActive and input.SwingAlpha >= 0.0 and input.SwingAlpha < 1.0 then
		swingActive = true
		overrideLeft = true
		local a = input.SwingAlpha
		local combo = input.ComboIndex

		-- Each swing uses 4 phases: windup coil -> explosive easeOutExpo whip -> brief impact apex hold -> recovery
		if combo == 7 then
			if a < 0.16 then
				k = lerpKey(baseStance, WHIRLWIND_COIL, quintic(a / 0.16))
			elseif a < 0.64 then
				local spinT = (a - 0.16) / 0.48
				local easedSpin = spinT * spinT * (3.0 - 2.0 * spinT)
				k = lerpKey(WHIRLWIND_COIL, WHIRLWIND_SPIN_END, easedSpin)
			elseif a < 0.72 then
				k = WHIRLWIND_SPIN_END
			else
				-- Continue forward modulo 360 into baseStance so hips settle smoothly without unwinding backwards
				local settleTarget = table.clone(baseStance)
				settleTarget.RootYaw = baseStance.RootYaw + math.pi * 2.0
				k = lerpKey(WHIRLWIND_SPIN_END, settleTarget, quintic((a - 0.72) / 0.28))
			end
		elseif combo == 6 then
			if a < 0.28 then
				k = lerpKey(baseStance, HEAVY_SLAM_WINDUP, quintic(a / 0.28))
			elseif a < 0.50 then
				k = lerpKey(HEAVY_SLAM_WINDUP, HEAVY_SLAM_IMPACT, easeOutExpo((a - 0.28) / 0.22))
			elseif a < 0.66 then
				k = HEAVY_SLAM_IMPACT
			else
				k = lerpKey(HEAVY_SLAM_IMPACT, baseStance, quintic((a - 0.66) / 0.34))
			end
		elseif combo == 5 then
			if a < 0.22 then
				k = lerpKey(baseStance, JUMP_SLASH_WINDUP, quintic(a / 0.22))
			elseif a < 0.48 then
				k = lerpKey(JUMP_SLASH_WINDUP, JUMP_SLASH_SLAM, easeOutExpo((a - 0.22) / 0.26))
			elseif a < 0.60 then
				k = JUMP_SLASH_SLAM
			else
				k = lerpKey(JUMP_SLASH_SLAM, baseStance, quintic((a - 0.60) / 0.40))
			end
		elseif combo == 4 then
			if a < 0.18 then
				k = lerpKey(baseStance, RUN_SLASH_WINDUP, quintic(a / 0.18))
			elseif a < 0.42 then
				k = lerpKey(RUN_SLASH_WINDUP, RUN_SLASH_IMPACT, easeOutExpo((a - 0.18) / 0.24))
			elseif a < 0.52 then
				k = RUN_SLASH_IMPACT
			else
				k = lerpKey(RUN_SLASH_IMPACT, COMBO_1_HOLD, quintic((a - 0.52) / 0.48))
			end
		elseif combo == 2 then
			local startPose = lerpKey(baseStance, COMBO_1_HOLD, 0.84)
			if a < 0.18 then
				k = lerpKey(startPose, COMBO_2_WINDUP, quintic(a / 0.18))
			elseif a < 0.42 then
				k = lerpKey(COMBO_2_WINDUP, COMBO_2_SLASH, easeOutExpo((a - 0.18) / 0.24))
			elseif a < 0.52 then
				k = COMBO_2_SLASH
			else
				k = lerpKey(COMBO_2_SLASH, COMBO_2_HOLD, quintic((a - 0.52) / 0.48))
			end
		elseif combo == 3 then
			local startPose = lerpKey(baseStance, COMBO_2_HOLD, 0.80)
			if a < 0.25 then
				k = lerpKey(startPose, COMBO_3_WINDUP, quintic(a / 0.25))
			elseif a < 0.48 then
				k = lerpKey(COMBO_3_WINDUP, COMBO_3_SLASH, easeOutExpo((a - 0.25) / 0.23))
			elseif a < 0.60 then
				k = COMBO_3_SLASH
			else
				k = lerpKey(COMBO_3_SLASH, baseStance, quintic((a - 0.60) / 0.40))
			end
		else
			if a < 0.20 then
				k = lerpKey(baseStance, COMBO_1_WINDUP, quintic(a / 0.20))
			elseif a < 0.44 then
				k = lerpKey(COMBO_1_WINDUP, COMBO_1_SLASH, easeOutExpo((a - 0.20) / 0.24))
			elseif a < 0.54 then
				k = COMBO_1_SLASH
			else
				k = lerpKey(COMBO_1_SLASH, COMBO_1_HOLD, quintic((a - 0.54) / 0.46))
			end
		end
	end

	-- Full leg stance when standing, airborne, or Free-Flow dashing; yield smoothly to real running legs on ground
	local legBlend: number
	if input.IsAirborne or dashAlpha > 0.08 or (swingActive and input.ComboIndex == 5) then
		legBlend = if dashAlpha > 0.08 and not input.IsAirborne then math.max(0.82, dashAlpha) else 1.0
	else
		local moveFade = 1.0 - math.clamp((input.PlanarSpeed - 1.2) / 4.8, 0.0, 1.0)
		local speedRatio = math.clamp(input.PlanarSpeed / 16.0, 0.0, 1.0)
		local landBoost = input.LandDipAlpha * lerp(0.85, 0.45, speedRatio)
		-- Smoothly fade planted lunge legs in/out (zero 1-frame leg or pelvis Y teleport while strafing)
		local riposteBrace = 0.0
		if input.DuelAttackActive and input.DuelAttackRiposte == true and input.DuelAttackAlpha ~= nil then
			local a = input.DuelAttackAlpha
			local fadeIn = quintic((a - 0.08) / 0.18)
			local fadeOut = 1.0 - quintic((a - 0.90) / 0.32)
			riposteBrace = 0.88 * fadeIn * fadeOut
		end
		local duelComboStep = if typeof(input.DuelAttackComboStep) == "number" then input.DuelAttackComboStep else 1
		local duelComboBrace = 0.0
		if input.DuelAttackActive and input.DuelAttackAlpha ~= nil then
			local a = input.DuelAttackAlpha
			local maxBrace = if input.DuelAttackHeavy == true or duelComboStep >= 3
				then 0.78
				elseif duelComboStep == 2 then 0.62
				else 0.48
			local fadeIn = quintic((a - 0.14) / 0.26)
			local fadeOut = 1.0 - quintic((a - 0.92) / 0.34)
			duelComboBrace = maxBrace * fadeIn * fadeOut
		end
		local strikeBrace = if swingActive and input.ComboIndex ~= 4 and input.SwingAlpha >= 0.16 and input.SwingAlpha <= 0.68
			then (if input.ComboIndex >= 6 then 0.85 else 0.65)
			else 0.0
		legBlend = math.clamp(math.max(moveFade, landBoost, strikeBrace, riposteBrace, duelComboBrace), 0.0, 1.0)
	end

	-- Prevent deep pelvis crouches from sinking straight running feet into the floor when legBlend fades down
	local rootY = k.RootY
	local rootZ = k.RootZ
	if not input.IsAirborne and legBlend < 0.999 then
		local runSafeRootY = math.clamp(k.RootY * 0.36, -0.14, 0.08)
		rootY = lerp(runSafeRootY, k.RootY, legBlend)
		rootZ = k.RootZ * lerp(0.70, 1.0, legBlend)
	end

	local leftWristPitch = 0.0
	local leftWristRoll = 0.0
	if isLeftHanded then
		k, leftWristPitch, leftWristRoll = mirrorKeyframeForLeftHand(k)
	end

	-- Overlay smooth cross-chest weapon hand-swap arc when switching between right and left hands
	if handSwapAlpha > 0.01 and handSwapAlpha < 0.99 then
		local swapEnv = math.sin(handSwapAlpha * math.pi)
		k = lerpKey(k, HAND_SWAP_MID, swapEnv * 0.92)
		leftWristPitch = lerp(leftWristPitch, rad(-10), swapEnv)
		leftWristRoll = lerp(leftWristRoll, rad(14), swapEnv)
	end

	-- Keep eyes locked forward onto the target; wrap totalYaw into [-pi, pi] so 360 Whirlwind never twists the neck backwards
	local wrappedRootYaw = math.atan2(math.sin(k.RootYaw), math.cos(k.RootYaw))
	local totalYaw = wrappedRootYaw + k.WaistYaw
	local totalPitch = k.RootPitch + k.WaistPitch
	local totalRoll = k.RootRoll + k.WaistRoll
	local neckPitch = math.clamp(-totalPitch * 0.52, rad(-20), rad(20))
	local neckYaw = math.clamp(-totalYaw * 0.74, rad(-38), rad(38))
	local neckRoll = math.clamp(-totalRoll * 0.55, rad(-14), rad(14))

	return {
		RootOffset = CFrame.new(0.0, rootY, rootZ) * CFrame.Angles(k.RootPitch, k.RootYaw, k.RootRoll),
		WaistOffset = CFrame.Angles(k.WaistPitch, k.WaistYaw, k.WaistRoll),
		NeckOffset = CFrame.Angles(neckPitch, neckYaw, neckRoll),
		RightShoulder = CFrame.Angles(0.0, k.RShYaw, k.RShRoll) * CFrame.Angles(k.RShPitch, 0.0, 0.0),
		RightElbow = CFrame.Angles(math.clamp(k.RElbow, 0.08, 1.72), 0.0, 0.0),
		RightWrist = CFrame.Angles(k.RWristPitch, 0.0, k.RWristRoll),
		LeftShoulder = CFrame.Angles(0.0, k.LShYaw, k.LShRoll) * CFrame.Angles(k.LShPitch, 0.0, 0.0),
		LeftElbow = CFrame.Angles(math.clamp(k.LElbow, 0.08, 1.72), 0.0, 0.0),
		LeftWrist = CFrame.Angles(leftWristPitch, 0.0, leftWristRoll),
		LeftHip = CFrame.Angles(k.LHipPitch, k.LHipYaw, k.LHipRoll),
		LeftKnee = CFrame.Angles(math.min(-0.04, k.LKnee), 0.0, 0.0),
		LeftAnkle = CFrame.Angles(k.LAnklePitch, 0.0, -k.LHipRoll * 0.60),
		RightHip = CFrame.Angles(k.RHipPitch, k.RHipYaw, k.RHipRoll),
		RightKnee = CFrame.Angles(math.min(-0.04, k.RKnee), 0.0, 0.0),
		RightAnkle = CFrame.Angles(k.RAnklePitch, 0.0, -k.RHipRoll * 0.60),
		LegBlend = legBlend,
		OverrideLeftArm = overrideLeft,
		SwingActive = swingActive,
	}
end

return table.freeze(ProceduralMeleeAnim)

