--!strict

export type BaseKeyframe = {
	RootY: number,
	RootZ: number,
	RootPitch: number,
	RootYaw: number,
	RootRoll: number,
	WaistPitch: number,
	WaistYaw: number,
	WaistRoll: number,
	NeckPitch: number?,
	NeckYaw: number?,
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
	LWristPitch: number?,
	LWristRoll: number?,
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

local KeyframeMath = {}

function KeyframeMath.rad(deg: number): number
	return math.rad(deg)
end

function KeyframeMath.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function KeyframeMath.quintic(x: number): number
	local t = math.clamp(x, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
end

function KeyframeMath.easeInQuad(x: number): number
	local t = math.clamp(x, 0.0, 1.0)
	return t * t
end

function KeyframeMath.smoothstep01(x: number): number
	local t = math.clamp(x, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
end

-- Fast whip acceleration with weighty snap at impact apex
function KeyframeMath.easeOutExpo(x: number): number
	local t = math.clamp(x, 0.0, 1.0)
	if t >= 1.0 then
		return 1.0
	end
	return 1.0 - (2.0 ^ (-10.0 * t))
end

function KeyframeMath.lerpKey<T>(a: T & BaseKeyframe, b: T & BaseKeyframe, t: number): T
	local lerp = KeyframeMath.lerp
	local out: BaseKeyframe = {
		RootY = lerp(a.RootY, b.RootY, t),
		RootZ = lerp(a.RootZ, b.RootZ, t),
		RootPitch = lerp(a.RootPitch, b.RootPitch, t),
		RootYaw = lerp(a.RootYaw, b.RootYaw, t),
		RootRoll = lerp(a.RootRoll, b.RootRoll, t),
		WaistPitch = lerp(a.WaistPitch, b.WaistPitch, t),
		WaistYaw = lerp(a.WaistYaw, b.WaistYaw, t),
		WaistRoll = lerp(a.WaistRoll, b.WaistRoll, t),
		NeckPitch = if a.NeckPitch ~= nil or b.NeckPitch ~= nil
			then lerp(a.NeckPitch or 0.0, b.NeckPitch or 0.0, t)
			else nil,
		NeckYaw = if a.NeckYaw ~= nil or b.NeckYaw ~= nil
			then lerp(a.NeckYaw or 0.0, b.NeckYaw or 0.0, t)
			else nil,
		RShPitch = lerp(a.RShPitch, b.RShPitch, t),
		RShYaw = lerp(a.RShYaw, b.RShYaw, t),
		RShRoll = lerp(a.RShRoll, b.RShRoll, t),
		RElbow = lerp(a.RElbow, b.RElbow, t),
		RWristPitch = lerp(a.RWristPitch, b.RWristPitch, t),
		RWristRoll = lerp(a.RWristRoll, b.RWristRoll, t),
		LShPitch = lerp(a.LShPitch, b.LShPitch, t),
		LShYaw = lerp(a.LShYaw, b.LShYaw, t),
		LShRoll = lerp(a.LShRoll, b.LShRoll, t),
		LElbow = lerp(a.LElbow, b.LElbow, t),
		LWristPitch = if a.LWristPitch ~= nil or b.LWristPitch ~= nil
			then lerp(a.LWristPitch or 0.0, b.LWristPitch or 0.0, t)
			else nil,
		LWristRoll = if a.LWristRoll ~= nil or b.LWristRoll ~= nil
			then lerp(a.LWristRoll or 0.0, b.LWristRoll or 0.0, t)
			else nil,
		LHipPitch = lerp(a.LHipPitch, b.LHipPitch, t),
		LHipYaw = lerp(a.LHipYaw, b.LHipYaw, t),
		LHipRoll = lerp(a.LHipRoll, b.LHipRoll, t),
		LKnee = lerp(a.LKnee, b.LKnee, t),
		LAnklePitch = lerp(a.LAnklePitch, b.LAnklePitch, t),
		RHipPitch = lerp(a.RHipPitch, b.RHipPitch, t),
		RHipYaw = lerp(a.RHipYaw, b.RHipYaw, t),
		RHipRoll = lerp(a.RHipRoll, b.RHipRoll, t),
		RKnee = lerp(a.RKnee, b.RKnee, t),
		RAnklePitch = lerp(a.RAnklePitch, b.RAnklePitch, t),
	}
	return out :: any
end

-- 3-point explosive sword whip: accelerates hard out of coil into extended MidApex, then snaps through into follow-through
function KeyframeMath.evalWhipArc<T>(coil: T & BaseKeyframe, mid: T & BaseKeyframe, follow: T & BaseKeyframe, u: number): T
	local t = math.clamp(u, 0.0, 1.0)
	if t < 0.44 then
		return KeyframeMath.lerpKey(coil, mid, KeyframeMath.easeInQuad(t / 0.44))
	end
	return KeyframeMath.lerpKey(mid, follow, KeyframeMath.easeOutExpo((t - 0.44) / 0.56))
end

return KeyframeMath
