--!strict
--!native

local SoftLimitConfig = require(script.Parent.SoftLimitConfig)

export type MuscleMode = SoftLimitConfig.MuscleMode

local Muscle = {}

function Muscle.strength(mode: MuscleMode, elapsed: number): number
	local p = SoftLimitConfig.muscleProfiles[mode] or SoftLimitConfig.muscleProfiles.Impact
	if p.decaySec <= 0 then
		return p.floor
	end
	local t = math.clamp(elapsed / p.decaySec, 0, 1)
	return p.start + (p.floor - p.start) * t
end

function Muscle.torque(baseName: string, strength: number): number
	local s = SoftLimitConfig.muscleStrength[baseName] or 35
	return s * math.max(0, strength)
end

return Muscle
