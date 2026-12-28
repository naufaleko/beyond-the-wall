--!strict

-- Pure procedural R15 AnimationConstraint poses for For Honor-inspired Multi-Hit Finishers, Approach, Drag-Carry, Limb Carry, and Kneel

local KeyframeMath = require(script.Parent.KeyframeMath)
local Types = require(script.Types)
local Poses = require(script.Poses)

export type FinisherStyle = Types.FinisherStyle
export type KneelActionKind = Types.KneelActionKind
export type DragCarryTuning = Types.DragCarryTuning
export type ActionPose = Types.ActionPose
type Keyframe = Types.Keyframe

local rad = KeyframeMath.rad
local lerp = KeyframeMath.lerp
local quintic = KeyframeMath.quintic
local smoothstep01 = KeyframeMath.smoothstep01
local easeOutExpo = KeyframeMath.easeOutExpo
local lerpKey = KeyframeMath.lerpKey
local evalWhipArc = KeyframeMath.evalWhipArc

local ProceduralActionAnim = {}

local DEFAULT_DRAG_CARRY_TUNING: DragCarryTuning = table.freeze({
	ShoulderPitchDeg = -48.0,
	MaxTorque = 300.0,
	AngularStrength = 780.0,
})

local liveDragCarryTuning: DragCarryTuning = {
	ShoulderPitchDeg = DEFAULT_DRAG_CARRY_TUNING.ShoulderPitchDeg,
	MaxTorque = DEFAULT_DRAG_CARRY_TUNING.MaxTorque,
	AngularStrength = DEFAULT_DRAG_CARRY_TUNING.AngularStrength,
}

function ProceduralActionAnim.GetDragCarryDefaults(): DragCarryTuning
	return DEFAULT_DRAG_CARRY_TUNING
end

function ProceduralActionAnim.GetDragCarryTuning(): DragCarryTuning
	return liveDragCarryTuning
end

function ProceduralActionAnim.SetDragCarryTuning(
	shoulderPitchDeg: number?,
	maxTorque: number?,
	angularStrength: number?
): DragCarryTuning
	if typeof(shoulderPitchDeg) == "number" and shoulderPitchDeg == shoulderPitchDeg then
		liveDragCarryTuning.ShoulderPitchDeg = math.clamp(shoulderPitchDeg, -90.0, 30.0)
	end
	if typeof(maxTorque) == "number" and maxTorque == maxTorque then
		liveDragCarryTuning.MaxTorque = math.clamp(maxTorque, 50.0, 8000.0)
	end
	if typeof(angularStrength) == "number" and angularStrength == angularStrength then
		liveDragCarryTuning.AngularStrength = math.clamp(angularStrength, 20.0, 4000.0)
	end
	return liveDragCarryTuning
end

function ProceduralActionAnim.ResetDragCarryTuning(): DragCarryTuning
	liveDragCarryTuning.ShoulderPitchDeg = DEFAULT_DRAG_CARRY_TUNING.ShoulderPitchDeg
	liveDragCarryTuning.MaxTorque = DEFAULT_DRAG_CARRY_TUNING.MaxTorque
	liveDragCarryTuning.AngularStrength = DEFAULT_DRAG_CARRY_TUNING.AngularStrength
	return liveDragCarryTuning
end

local function mirrorLeft(kf: Keyframe): Keyframe
	return {
		RootY = kf.RootY,
		RootZ = kf.RootZ,
		RootPitch = kf.RootPitch,
		RootYaw = -kf.RootYaw,
		RootRoll = -kf.RootRoll,
		WaistPitch = kf.WaistPitch,
		WaistYaw = -kf.WaistYaw,
		WaistRoll = -kf.WaistRoll,
		NeckPitch = kf.NeckPitch,
		NeckYaw = -kf.NeckYaw,
		RShPitch = kf.LShPitch,
		RShYaw = -kf.LShYaw,
		RShRoll = -kf.LShRoll,
		RElbow = kf.LElbow,
		RWristPitch = kf.LWristPitch,
		RWristRoll = -kf.LWristRoll,
		LShPitch = kf.RShPitch,
		LShYaw = -kf.RShYaw,
		LShRoll = -kf.RShRoll,
		LElbow = kf.RElbow,
		LWristPitch = kf.RWristPitch,
		LWristRoll = -kf.RWristRoll,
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
	}
end

local function toActionPose(k: Keyframe, legBlend: number): ActionPose
	return {
		RootOffset = CFrame.new(0.0, k.RootY, k.RootZ) * CFrame.Angles(k.RootPitch, k.RootYaw, k.RootRoll),
		WaistOffset = CFrame.Angles(k.WaistPitch, k.WaistYaw, k.WaistRoll),
		NeckOffset = CFrame.Angles(k.NeckPitch, k.NeckYaw, 0.0),
		RightShoulder = CFrame.Angles(0.0, k.RShYaw, k.RShRoll) * CFrame.Angles(k.RShPitch, 0.0, 0.0),
		RightElbow = CFrame.Angles(math.clamp(k.RElbow, 0.06, 1.85), 0.0, 0.0),
		RightWrist = CFrame.Angles(k.RWristPitch, 0.0, k.RWristRoll),
		LeftShoulder = CFrame.Angles(0.0, k.LShYaw, k.LShRoll) * CFrame.Angles(k.LShPitch, 0.0, 0.0),
		LeftElbow = CFrame.Angles(math.clamp(k.LElbow, 0.06, 1.85), 0.0, 0.0),
		LeftWrist = CFrame.Angles(k.LWristPitch, 0.0, k.LWristRoll),
		LeftHip = CFrame.Angles(k.LHipPitch, k.LHipYaw, k.LHipRoll),
		LeftKnee = CFrame.Angles(math.min(-0.04, k.LKnee), 0.0, 0.0),
		LeftAnkle = CFrame.Angles(k.LAnklePitch, 0.0, -k.LHipRoll * 0.5),
		RightHip = CFrame.Angles(k.RHipPitch, k.RHipYaw, k.RHipRoll),
		RightKnee = CFrame.Angles(math.min(-0.04, k.RKnee), 0.0, 0.0),
		RightAnkle = CFrame.Angles(k.RAnklePitch, 0.0, -k.RHipRoll * 0.5),
		LegBlend = math.clamp(legBlend, 0.0, 1.0),
	}
end

function ProceduralActionAnim.EvaluateFinisherApproach(
	clock: number,
	style: FinisherStyle,
	leftHanded: boolean,
	planarSpeed: number
): ActionPose
	local stride = math.sin(clock * 11.0) * math.clamp(planarSpeed / 12.0, 0.0, 1.0)
	local k = table.clone(Poses.NEUTRAL_STAND)
	k.RootPitch = rad(-10)
	k.WaistPitch = rad(-10)
	k.NeckPitch = rad(-18)
	if style == "GunExec" then
		k.RShPitch = rad(66) + stride * rad(4)
		k.RShYaw = rad(6)
		k.RElbow = rad(18)
		k.LShPitch = rad(24) - stride * rad(10)
		k.LElbow = rad(44)
	elseif
		style == "BladeDecap"
		or style == "BladeImpale"
		or style == "Blade"
		or style == "BladeTripleSlash"
		or style == "BladeGuillotine"
		or style == "BladePommelCleave"
	then
		k = table.clone(Poses.BLADE_APPROACH_READY)
		k.RShPitch += stride * rad(6)
		k.LShPitch -= stride * rad(10)
		if leftHanded then
			k = mirrorLeft(k)
		end
	else
		k.RShPitch = rad(28) - stride * rad(12)
		k.RElbow = rad(48)
		k.LShPitch = rad(28) + stride * rad(12)
		k.LElbow = rad(48)
	end
	local legBlend = 1.0 - math.clamp((planarSpeed - 0.6) / 2.6, 0.0, 1.0)
	return toActionPose(k, legBlend)
end

function ProceduralActionAnim.EvaluateFinisher(
	alpha: number,
	style: FinisherStyle,
	leftHanded: boolean,
	aimDownPitchRad: number?
): ActionPose
	local a = math.clamp(alpha, 0.0, 1.0)
	local k: Keyframe
	if style == "BladeDecap" then
		if a < 0.24 then
			k = lerpKey(Poses.BLADE_APPROACH_READY, Poses.DECAP_COIL, quintic(a / 0.24))
		elseif a < 0.40 then
			k = lerpKey(Poses.DECAP_COIL, Poses.DECAP_PEAK, smoothstep01((a - 0.24) / 0.16))
		elseif a < 0.54 then
			k = evalWhipArc(Poses.DECAP_PEAK, Poses.DECAP_MID, Poses.DECAP_CLEAVE, (a - 0.40) / 0.14)
		elseif a < 0.72 then
			local holdT = smoothstep01((a - 0.54) / 0.18)
			k = lerpKey(Poses.DECAP_CLEAVE, Poses.DECAP_SETTLE, holdT)
			local shake = math.sin((a - 0.54) * 105.0) * 0.018 * (1.0 - holdT)
			k.WaistYaw += shake
			k.RShYaw += shake * 1.3
		elseif a < 0.88 then
			k = lerpKey(Poses.DECAP_SETTLE, Poses.BLADE_FIN_PULLOUT, quintic((a - 0.72) / 0.16))
		else
			k = lerpKey(Poses.BLADE_FIN_PULLOUT, Poses.NEUTRAL_STAND, quintic((a - 0.88) / 0.12))
		end
		if leftHanded then
			k = mirrorLeft(k)
		end
	elseif style == "Blade" or style == "BladeImpale" then
		if a < 0.15 then
			k = lerpKey(Poses.BLADE_APPROACH_READY, Poses.IMPALE_FLIP_TOSS, quintic(a / 0.15))
		elseif a < 0.30 then
			k = lerpKey(Poses.IMPALE_FLIP_TOSS, Poses.IMPALE_CHAMBER_REVERSE, quintic((a - 0.15) / 0.15))
		elseif a < 0.41 then
			k = evalWhipArc(Poses.IMPALE_CHAMBER_REVERSE, Poses.IMPALE_PLUNGE_MID, Poses.BLADE_FIN_PLUNGE, (a - 0.30) / 0.11)
		elseif a < 0.52 then
			local shake = math.sin((a - 0.41) * 110.0) * 0.020
			k = table.clone(Poses.BLADE_FIN_PLUNGE)
			k.WaistPitch += shake
			k.RShPitch += shake * 1.3
		elseif a < 0.67 then
			k = lerpKey(Poses.BLADE_FIN_PLUNGE, Poses.IMPALE_BOOT_PLANT, quintic((a - 0.52) / 0.15))
		elseif a < 0.78 then
			k = lerpKey(Poses.IMPALE_BOOT_PLANT, Poses.IMPALE_BOOT_RIP_KICK, easeOutExpo((a - 0.67) / 0.11))
		elseif a < 0.88 then
			k = lerpKey(Poses.IMPALE_BOOT_RIP_KICK, Poses.BLADE_FIN_PULLOUT, quintic((a - 0.78) / 0.10))
		else
			k = lerpKey(Poses.BLADE_FIN_PULLOUT, Poses.NEUTRAL_STAND, quintic((a - 0.88) / 0.12))
		end
		if leftHanded then
			k = mirrorLeft(k)
		end
	elseif style == "BladeTripleSlash" then
		if a < 0.15 then
			k = lerpKey(Poses.BLADE_APPROACH_READY, Poses.TRIPLE_COIL_1, quintic(a / 0.15))
		elseif a < 0.25 then
			k = evalWhipArc(Poses.TRIPLE_COIL_1, Poses.TRIPLE_MID_1, Poses.TRIPLE_SLASH_1, (a - 0.15) / 0.10)
		elseif a < 0.37 then
			k = lerpKey(Poses.TRIPLE_SLASH_1, Poses.TRIPLE_COIL_2, quintic((a - 0.25) / 0.12))
		elseif a < 0.49 then
			k = evalWhipArc(Poses.TRIPLE_COIL_2, Poses.TRIPLE_MID_2, Poses.TRIPLE_SLASH_2_BACKHAND, (a - 0.37) / 0.12)
		elseif a < 0.65 then
			k = lerpKey(Poses.TRIPLE_SLASH_2_BACKHAND, Poses.DECAP_PEAK, quintic((a - 0.49) / 0.16))
		elseif a < 0.77 then
			k = evalWhipArc(Poses.DECAP_PEAK, Poses.DECAP_MID, Poses.DECAP_CLEAVE, (a - 0.65) / 0.12)
		elseif a < 0.89 then
			local holdT = smoothstep01((a - 0.77) / 0.12)
			k = lerpKey(Poses.DECAP_CLEAVE, Poses.DECAP_SETTLE, holdT)
			local shake = math.sin((a - 0.77) * 95.0) * 0.018 * (1.0 - holdT)
			k.WaistYaw += shake
			k.RShYaw += shake * 1.2
		else
			k = lerpKey(Poses.DECAP_SETTLE, Poses.NEUTRAL_STAND, quintic((a - 0.89) / 0.11))
		end
		if leftHanded then
			k = mirrorLeft(k)
		end
	elseif style == "BladeGuillotine" then
		if a < 0.32 then
			k = lerpKey(Poses.BLADE_APPROACH_READY, Poses.GUILLOTINE_RAISE, quintic(a / 0.32))
		elseif a < 0.45 then
			k = lerpKey(Poses.GUILLOTINE_RAISE, Poses.GUILLOTINE_PEAK, smoothstep01((a - 0.32) / 0.13))
		elseif a < 0.56 then
			k = evalWhipArc(Poses.GUILLOTINE_PEAK, Poses.GUILLOTINE_MID, Poses.GUILLOTINE_SLAM, (a - 0.45) / 0.11)
		elseif a < 0.69 then
			local shake = math.sin((a - 0.56) * 115.0) * 0.022
			k = table.clone(Poses.GUILLOTINE_SLAM)
			k.WaistPitch += shake
			k.RShPitch += shake * 1.3
		elseif a < 0.81 then
			k = evalWhipArc(Poses.GUILLOTINE_SLAM, Poses.GUILLOTINE_RIP_MID, Poses.GUILLOTINE_RIP_SIDE, (a - 0.69) / 0.12)
		else
			k = lerpKey(Poses.GUILLOTINE_RIP_SIDE, Poses.NEUTRAL_STAND, quintic((a - 0.81) / 0.19))
		end
		if leftHanded then
			k = mirrorLeft(k)
		end
	elseif style == "BladePommelCleave" then
		if a < 0.22 then
			k = lerpKey(Poses.BLADE_APPROACH_READY, Poses.POMMEL_CHAMBER, quintic(a / 0.22))
		elseif a < 0.34 then
			k = lerpKey(Poses.POMMEL_CHAMBER, Poses.POMMEL_BASH, easeOutExpo((a - 0.22) / 0.12))
		elseif a < 0.42 then
			local jolt = math.sin((a - 0.34) * 90.0) * 0.018
			k = table.clone(Poses.POMMEL_BASH)
			k.WaistPitch += jolt
		elseif a < 0.58 then
			k = lerpKey(Poses.POMMEL_BASH, Poses.DECAP_PEAK, quintic((a - 0.42) / 0.16))
		elseif a < 0.71 then
			k = evalWhipArc(Poses.DECAP_PEAK, Poses.DECAP_MID, Poses.DECAP_CLEAVE, (a - 0.58) / 0.13)
		elseif a < 0.85 then
			local holdT = smoothstep01((a - 0.71) / 0.14)
			k = lerpKey(Poses.DECAP_CLEAVE, Poses.DECAP_SETTLE, holdT)
			local shake = math.sin((a - 0.71) * 100.0) * 0.018 * (1.0 - holdT)
			k.WaistYaw += shake
		else
			k = lerpKey(Poses.DECAP_SETTLE, Poses.NEUTRAL_STAND, quintic((a - 0.85) / 0.15))
		end
		if leftHanded then
			k = mirrorLeft(k)
		end
	elseif style == "GunExec" then
		local aimTarget = table.clone(Poses.GUN_EXEC_AIM)
		local downPitch = math.clamp(aimDownPitchRad or rad(-48), rad(-78), rad(-12))
		aimTarget.RShPitch = math.pi * 0.5 + downPitch
		aimTarget.NeckPitch = math.clamp(downPitch * 0.72, rad(-48), rad(-14))

		local recoilPose = table.clone(aimTarget)
		recoilPose.RShPitch = aimTarget.RShPitch + rad(24)
		recoilPose.RElbow = rad(32)
		recoilPose.RWristPitch = rad(-20)
		recoilPose.WaistPitch = aimTarget.WaistPitch + rad(7)
		recoilPose.NeckPitch = aimTarget.NeckPitch + rad(6)

		if a < 0.34 then
			k = lerpKey(Poses.NEUTRAL_STAND, aimTarget, quintic(a / 0.34))
		elseif a < 0.50 then
			k = aimTarget
		elseif a < 0.62 then
			k = lerpKey(aimTarget, recoilPose, easeOutExpo((a - 0.50) / 0.12))
		elseif a < 0.78 then
			k = lerpKey(recoilPose, aimTarget, quintic((a - 0.62) / 0.16))
		else
			k = lerpKey(aimTarget, Poses.NEUTRAL_STAND, quintic((a - 0.78) / 0.22))
		end
	elseif style == "UnarmedPuntKick" then
		if a < 0.42 then
			k = lerpKey(Poses.NEUTRAL_STAND, Poses.PUNT_WINDUP, quintic(a / 0.42))
		elseif a < 0.55 then
			k = lerpKey(Poses.PUNT_WINDUP, Poses.PUNT_STRIKE, easeOutExpo((a - 0.42) / 0.13))
		elseif a < 0.76 then
			k = lerpKey(Poses.PUNT_STRIKE, Poses.PUNT_FOLLOWTHROUGH, quintic((a - 0.55) / 0.21))
		else
			k = lerpKey(Poses.PUNT_FOLLOWTHROUGH, Poses.NEUTRAL_STAND, quintic((a - 0.76) / 0.24))
		end
	else
		if a < 0.24 then
			k = lerpKey(Poses.NEUTRAL_STAND, Poses.STOMP_CHAMBER, quintic(a / 0.24))
		elseif a < 0.35 then
			k = lerpKey(Poses.STOMP_CHAMBER, Poses.STOMP_IMPACT, easeOutExpo((a - 0.24) / 0.11))
		elseif a < 0.42 then
			local crunch1 = math.sin((a - 0.35) * 90.0) * 0.018
			k = table.clone(Poses.STOMP_IMPACT)
			k.RootY -= math.abs(crunch1) * 0.4
		elseif a < 0.62 then
			k = lerpKey(Poses.STOMP_IMPACT, Poses.STOMP_HIGH_CHAMBER_2, quintic((a - 0.42) / 0.20))
		elseif a < 0.73 then
			k = lerpKey(Poses.STOMP_HIGH_CHAMBER_2, Poses.STOMP_FINAL_CRUSH, easeOutExpo((a - 0.62) / 0.11))
		elseif a < 0.86 then
			local crunch2 = math.sin((a - 0.73) * 105.0) * 0.024
			k = table.clone(Poses.STOMP_FINAL_CRUSH)
			k.RootY -= math.abs(crunch2) * 0.5
			k.WaistPitch += crunch2
		else
			k = lerpKey(Poses.STOMP_FINAL_CRUSH, Poses.NEUTRAL_STAND, quintic((a - 0.86) / 0.14))
		end
	end
	return toActionPose(k, 1.0)
end

function ProceduralActionAnim.EvaluateHoldLimb(clock: number, planarSpeed: number): ActionPose
	local k = table.clone(Poses.HOLD_LIMB_BASE)
	local moveFactor = math.clamp(planarSpeed / 12.0, 0.0, 1.0)
	local bob = math.sin(clock * 8.0) * moveFactor
	k.RShPitch += bob * rad(5)
	k.RElbow += bob * rad(6)
	k.LShPitch -= bob * rad(14)
	k.WaistRoll += math.cos(clock * 4.0) * rad(3) * moveFactor
	local legBlend = 1.0 - math.clamp((planarSpeed - 0.8) / 3.0, 0.0, 1.0)
	return toActionPose(k, legBlend)
end

function ProceduralActionAnim.EvaluateDragCarry(clock: number, planarSpeed: number, leftHanded: boolean?): ActionPose
	local k = table.clone(Poses.DRAG_CARRY_IDLE)
	k.RShPitch = rad(liveDragCarryTuning.ShoulderPitchDeg)
	local moveFactor = math.clamp(planarSpeed / 8.5, 0.0, 1.0)
	local heave = math.sin(clock * 6.4) * moveFactor
	local sway = math.cos(clock * 3.2) * (0.35 + 0.65 * moveFactor)

	k.RootY = lerp(-0.18, -0.10, moveFactor) + heave * 0.05
	k.RootPitch += rad(-6) * moveFactor + heave * rad(4)
	k.RootRoll += sway * rad(5)
	k.WaistPitch += rad(-6) * moveFactor - heave * rad(4)
	k.WaistYaw += sway * rad(6)
	k.RShPitch += heave * rad(8)
	k.LShPitch -= heave * rad(10)
	k.RElbow += (0.5 + 0.5 * heave) * rad(8)
	k.LElbow += (0.5 - 0.5 * heave) * rad(12)

	if leftHanded == true then
		k = mirrorLeft(k)
	end

	local legBlend = 1.0 - math.clamp((planarSpeed - 0.8) / 3.2, 0.0, 1.0)
	return toActionPose(k, legBlend)
end

function ProceduralActionAnim.EvaluateKneelAction(clock: number, kind: KneelActionKind): ActionPose
	local k = table.clone(Poses.KNEEL_BASE)
	if kind == "Revive" then
		local pulse = math.sin(clock * 5.2)
		local wrap = math.cos(clock * 2.6)
		k.WaistPitch += pulse * rad(5)
		k.RShPitch += pulse * rad(12)
		k.LShPitch -= pulse * rad(10)
		k.RShYaw += wrap * rad(10)
		k.LShYaw -= wrap * rad(10)
		k.RElbow += (0.5 + 0.5 * pulse) * rad(16)
		k.LElbow += (0.5 - 0.5 * pulse) * rad(16)
	elseif kind == "Reattach" then
		local stitch = math.sin(clock * 8.4)
		local brace = math.cos(clock * 4.2)
		k.WaistPitch += rad(-6) + stitch * rad(3)
		k.RShPitch += rad(6) + stitch * rad(14)
		k.LShPitch += rad(8) - stitch * rad(6)
		k.RShYaw += brace * rad(12)
		k.LShYaw -= brace * rad(8)
		k.RElbow += (0.5 + 0.5 * stitch) * rad(20)
		k.LElbow += rad(12)
	else
		local rummage = math.sin(clock * 11.5)
		local shift = math.cos(clock * 5.75)
		k.WaistYaw += shift * rad(10)
		k.NeckYaw -= shift * rad(8)
		k.RShPitch += rummage * rad(16)
		k.LShPitch -= rummage * rad(16)
		k.RShYaw += shift * rad(14)
		k.LShYaw += shift * rad(14)
		k.RElbow += (0.5 - 0.5 * rummage) * rad(20)
		k.LElbow += (0.5 + 0.5 * rummage) * rad(20)
	end
	return toActionPose(k, 1.0)
end

return table.freeze(ProceduralActionAnim)
