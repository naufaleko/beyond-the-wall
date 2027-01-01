--!strict

export type MuscleMode = "Manual" | "Impact" | "Dead"

export type CurveConfig = {
	k: number,
	tauMax: number,
	minTorque: number,
	maxX: number,
	softMargin: number,
	minSoftSwingDeg: number,
	attackRate: number,
	releaseRate: number,
}

export type MuscleProfile = {
	start: number,
	floor: number,
	decaySec: number,
}

export type SoftLimitLimits = {
	swing: number,
	twistMin: number,
	twistMax: number,
	nbpTwist: number?,
	softMargin: number?,
	minSoftSwing: number?,
}

local SoftLimitConfig = {}

SoftLimitConfig.curve = table.freeze({
	k = 60,
	tauMax = 1200,
	minTorque = 2,
	maxX = 0.94,
	softMargin = 0.9,
	minSoftSwingDeg = 18,
	attackRate = 18,
	releaseRate = 8,
}) :: CurveConfig

-- Multiplies BallSocketConstraint.MaxFrictionTorque during ragdoll to damp floor jitter.
SoftLimitConfig.frictionMultiplier = 1.4

-- Relaxed neutral pose (NBP) twist about joint X axis in degrees; clamped inside BallSocket bounds on collect.
SoftLimitConfig.nbpTwistDeg = table.freeze({
	Elbow = 25,
	Knee = -25,
	Hip = 10,
	Waist = -8,
	Neck = 0,
}) :: { [string]: number }

-- Heavier joints receive a stiffer soft-limit curve.
SoftLimitConfig.jointScale = table.freeze({
	Hip = 1.4,
	Waist = 1.8,
	Shoulder = 1.1,
	Knee = 1.0,
	Elbow = 0.8,
	Wrist = 0.5,
	Ankle = 0.5,
	Neck = 0.9,
}) :: { [string]: number }

-- Base active muscle torque per joint when muscle strength = 1.0.
SoftLimitConfig.muscleStrength = table.freeze({
	Waist = 110,
	Hip = 85,
	Shoulder = 55,
	Knee = 60,
	Elbow = 40,
	Neck = 45,
	Wrist = 18,
	Ankle = 20,
}) :: { [string]: number }

-- Muscle strength decay curve per trigger: linear from start to floor over decaySec.
SoftLimitConfig.muscleProfiles = table.freeze({
	Manual = table.freeze({ start = 1.0, floor = 0.85, decaySec = 2.5 }),
	Impact = table.freeze({ start = 1.0, floor = 0.15, decaySec = 2.0 }),
	Dead = table.freeze({ start = 0.0, floor = 0.0, decaySec = 0.0 }),
}) :: { [MuscleMode]: MuscleProfile }

SoftLimitConfig.root = table.freeze({
	maxForce = 100000,
})

-- Smoothstep decay duration when transitioning into Dead from an active ragdoll muscle level.
SoftLimitConfig.deathDecaySec = 0.35

function SoftLimitConfig.baseName(jointName: string): string
	local stripped = string.gsub(jointName, "^Left", "")
	stripped = string.gsub(stripped, "^Right", "")
	return stripped
end

return SoftLimitConfig
