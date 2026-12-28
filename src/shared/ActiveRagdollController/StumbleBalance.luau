--!strict
-- Cause-driven stumble tuning: pain and fatigue shape the reaction instead of random sway

export type Profile = {
	Stiffness: number,
	RollDamping: number,
	PitchDamping: number,
	SwayGain: number,
	ArmGain: number,
	HunchRad: number,
	HeadDroopRad: number,
	BreathRad: number,
	BreathHz: number,
	BuckleInterval: number,
	BuckleKick: number,
	SpeedScale: number,
}

local StumbleBalance = {}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- pain and fatigue are 0..1
function StumbleBalance.GetProfile(pain: number, fatigue: number): Profile
	local p = math.clamp(pain, 0.0, 1.0)
	local f = math.clamp(fatigue, 0.0, 1.0)
	local worst = math.max(p, f)
	return {
		-- Pain tenses the body (fast, jerky); fatigue drains it (slow, heavy)
		Stiffness = math.clamp(26.0 + 8.0 * p - 12.0 * f, 12.0, 36.0),
		RollDamping = lerp(5.6, 4.8, worst),
		PitchDamping = lerp(6.2, 5.4, worst),
		SwayGain = 0.25 + 0.20 * f,
		ArmGain = math.clamp(0.8 + 0.3 * p - 0.55 * f, 0.25, 1.1),
		HunchRad = 0.16 * p + 0.22 * f,
		HeadDroopRad = 0.08 * p + 0.28 * f,
		BreathRad = 0.015 + 0.055 * f,
		BreathHz = 0.35 + 0.45 * f,
		BuckleInterval = lerp(2.4, 0.8, worst),
		BuckleKick = 0.5 + 1.1 * worst,
		SpeedScale = math.clamp(1.0 - 0.25 * p - 0.45 * f, 0.4, 1.0),
	}
end

-- Semi-implicit Euler keeps the spring stable at the 30 Hz dt cap
function StumbleBalance.Spring(
	pos: number,
	vel: number,
	target: number,
	stiffness: number,
	damping: number,
	dt: number
): (number, number)
	local nextVel = math.clamp(vel + ((target - pos) * stiffness - vel * damping) * dt, -4.5, 4.5)
	local nextPos = math.clamp(pos + nextVel * dt, -0.75, 0.75)
	return nextPos, nextVel
end

-- localPush is the push direction in root space; returns roll and pitch velocity kicks
function StumbleBalance.HitKick(localPush: Vector3, strength: number): (number, number)
	local flat = Vector3.new(localPush.X, 0.0, localPush.Z)
	if flat.Magnitude < 0.01 then
		return 0.0, 0.0
	end
	local dir = flat.Unit
	return -dir.X * strength, dir.Z * strength
end

return StumbleBalance
