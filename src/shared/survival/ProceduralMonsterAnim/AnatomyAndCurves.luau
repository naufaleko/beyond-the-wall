--!strict

local Types = require(script.Parent.Types)

type KeyPoint = Types.KeyPoint
type LegJointOffsets = Types.LegJointOffsets
type SpeciesAnatomy = Types.SpeciesAnatomy
type GaitTimingInfo = Types.GaitTimingInfo
type LegAnimJoints = Types.LegAnimJoints

local AnatomyAndCurves = {}

local function makeLegOffsets(hip: Vector3, knee: Vector3, ankle: Vector3, soleHeight: number): LegJointOffsets
	local v1 = knee - hip
	local v2 = ankle - knee
	local l1 = math.sqrt(v1.Y * v1.Y + v1.Z * v1.Z)
	local l2 = math.sqrt(v2.Y * v2.Y + v2.Z * v2.Z)
	return table.freeze({
		Hip = hip,
		Knee = knee,
		Ankle = ankle,
		SoleHeight = soleHeight,
		RestReach = l1 + l2,
	})
end

-- Exact anatomical joint coordinates matching MonsterRigBuilder JOINT_SPECS and Blender mesh sole heights
local ANATOMY_SPECS: { [string]: SpeciesAnatomy } = table.freeze({
	StalkerHound = table.freeze({
		HipHeight = 2.60,
		Waist = Vector3.new(0.0, 0.05, 0.25),
		FL = makeLegOffsets(Vector3.new(-1.18, -0.14, -1.48), Vector3.new(-1.22, -1.26, -1.24), Vector3.new(-1.22, -2.14, -1.56), 0.431),
		FR = makeLegOffsets(Vector3.new(1.18, -0.14, -1.48), Vector3.new(1.22, -1.26, -1.24), Vector3.new(1.22, -2.14, -1.56), 0.431),
		RL = makeLegOffsets(Vector3.new(-1.12, -0.12, 1.52), Vector3.new(-1.16, -1.22, 1.08), Vector3.new(-1.16, -2.08, 1.68), 0.492),
		RR = makeLegOffsets(Vector3.new(1.12, -0.12, 1.52), Vector3.new(1.16, -1.22, 1.08), Vector3.new(1.16, -2.08, 1.68), 0.492),
	}),
	NocturnalAlphaHound = table.freeze({
		HipHeight = 2.964,
		Waist = Vector3.new(0.0, 0.057, 0.285),
		FL = makeLegOffsets(Vector3.new(-1.3452, -0.1596, -1.6872), Vector3.new(-1.3908, -1.4364, -1.4136), Vector3.new(-1.3908, -2.4396, -1.7784), 0.491),
		FR = makeLegOffsets(Vector3.new(1.3452, -0.1596, -1.6872), Vector3.new(1.3908, -1.4364, -1.4136), Vector3.new(1.3908, -2.4396, -1.7784), 0.491),
		RL = makeLegOffsets(Vector3.new(-1.2768, -0.1368, 1.7328), Vector3.new(-1.3224, -1.3908, 1.2312), Vector3.new(-1.3224, -2.3712, 1.9152), 0.561),
		RR = makeLegOffsets(Vector3.new(1.2768, -0.1368, 1.7328), Vector3.new(1.3224, -1.3908, 1.2312), Vector3.new(1.3224, -2.3712, 1.9152), 0.561),
	}),
	RukoLurker = table.freeze({
		HipHeight = 2.60,
		Waist = Vector3.new(0.0, 0.04, 0.26),
		FL = makeLegOffsets(Vector3.new(-1.26, 0.02, -1.44), Vector3.new(-1.38, -1.24, -1.08), Vector3.new(-1.30, -2.22, -1.48), 0.38),
		FR = makeLegOffsets(Vector3.new(1.26, 0.02, -1.44), Vector3.new(1.38, -1.24, -1.08), Vector3.new(1.30, -2.22, -1.48), 0.38),
		RL = makeLegOffsets(Vector3.new(-1.02, -0.10, 1.56), Vector3.new(-1.12, -1.18, 0.96), Vector3.new(-1.12, -2.06, 1.76), 0.54),
		RR = makeLegOffsets(Vector3.new(1.02, -0.10, 1.56), Vector3.new(1.12, -1.18, 0.96), Vector3.new(1.12, -2.06, 1.76), 0.54),
	}),
	CiliwungCrawler = table.freeze({
		HipHeight = 1.90,
		Waist = Vector3.new(0.0, -0.02, 0.24),
		FL = makeLegOffsets(Vector3.new(-1.24, -0.14, -1.34), Vector3.new(-1.90, -0.86, -1.10), Vector3.new(-1.76, -1.58, -1.38), 0.32),
		FR = makeLegOffsets(Vector3.new(1.24, -0.14, -1.34), Vector3.new(1.90, -0.86, -1.10), Vector3.new(1.76, -1.58, -1.38), 0.32),
		RL = makeLegOffsets(Vector3.new(-1.14, -0.16, 1.68), Vector3.new(-1.82, -0.86, 1.32), Vector3.new(-1.70, -1.58, 1.84), 0.32),
		RR = makeLegOffsets(Vector3.new(1.14, -0.16, 1.68), Vector3.new(1.82, -0.86, 1.32), Vector3.new(1.70, -1.58, 1.84), 0.32),
	}),
	ArmoredBehemoth = table.freeze({
		HipHeight = 4.30,
		Waist = Vector3.new(0.0, 0.099, 0.528),
		FL = makeLegOffsets(Vector3.new(-2.838, -0.264, -2.772), Vector3.new(-2.937, -2.112, -2.343), Vector3.new(-2.937, -3.498, -2.739), 0.742),
		FR = makeLegOffsets(Vector3.new(2.838, -0.264, -2.772), Vector3.new(2.937, -2.112, -2.343), Vector3.new(2.937, -3.498, -2.739), 0.742),
		RL = makeLegOffsets(Vector3.new(-2.673, -0.231, 2.772), Vector3.new(-2.772, -2.046, 2.046), Vector3.new(-2.772, -3.399, 2.871), 0.841),
		RR = makeLegOffsets(Vector3.new(2.673, -0.231, 2.772), Vector3.new(2.772, -2.046, 2.046), Vector3.new(2.772, -3.399, 2.871), 0.841),
	}),
	CinderGoliath = table.freeze({
		HipHeight = 5.70,
		Waist = Vector3.new(0.0, 0.45, 0.45),
		FL = makeLegOffsets(Vector3.new(-2.62, 2.75, -2.15), Vector3.new(-3.06, -0.95, -1.85), Vector3.new(-2.88, -4.55, -2.55), 1.15),
		FR = makeLegOffsets(Vector3.new(2.62, 2.75, -2.15), Vector3.new(3.06, -0.95, -1.85), Vector3.new(2.88, -4.55, -2.55), 1.15),
		RL = makeLegOffsets(Vector3.new(-1.92, -0.65, 2.15), Vector3.new(-2.12, -2.95, 1.65), Vector3.new(-2.08, -4.85, 2.45), 0.85),
		RR = makeLegOffsets(Vector3.new(1.92, -0.65, 2.15), Vector3.new(2.12, -2.95, 1.65), Vector3.new(2.08, -4.85, 2.45), 0.85),
	}),
})

local function kf(pts: { { number } }): { KeyPoint }
	local out: { KeyPoint } = {}
	for _, p in pts do
		table.insert(out, { U = p[1], V = p[2] })
	end
	return table.freeze(out)
end

function AnatomyAndCurves.samplePeriodic(keys: { KeyPoint }, uRaw: number): number
	local u = uRaw % 1.0
	local n = #keys
	for i = 1, n do
		local k0 = keys[i]
		local k1 = keys[(i % n) + 1]
		local u0 = k0.U
		local u1 = k1.U
		local uu = u
		if i == n then
			u1 += 1.0
			if uu < u0 then
				uu += 1.0
			end
		end
		if uu >= u0 and uu <= u1 then
			local span = math.max(1e-6, u1 - u0)
			local t = (uu - u0) / span
			local s = t * t * (3.0 - 2.0 * t)
			return k0.V + (k1.V - k0.V) * s
		end
	end
	return keys[1].V
end

local function lerpAngleCycle(a: number, b: number, alpha: number): number
	local diff = ((b - a + 0.5) % 1.0) - 0.5
	return (a + diff * alpha) % 1.0
end

local HOUND_WALK_F_HIP = kf({ { 0.00, 26.0 }, { 0.31, 1.0 }, { 0.62, -24.0 }, { 0.78, 16.0 }, { 0.92, 29.0 } })
local HOUND_WALK_F_KNEE = kf({ { 0.00, -4.0 }, { 0.31, -6.0 }, { 0.62, 4.0 }, { 0.78, -58.0 }, { 0.92, -14.0 } })
local HOUND_WALK_F_PAW = kf({ { 0.00, 2.0 }, { 0.46, 0.0 }, { 0.62, -16.0 }, { 0.76, -40.0 }, { 0.91, 9.0 } })

local HOUND_WALK_R_HIP = kf({ { 0.00, 25.0 }, { 0.31, 0.0 }, { 0.62, -26.0 }, { 0.79, 18.0 }, { 0.93, 27.0 } })
local HOUND_WALK_R_KNEE = kf({ { 0.00, -5.0 }, { 0.31, -8.0 }, { 0.62, 16.0 }, { 0.79, -50.0 }, { 0.93, -10.0 } })
local HOUND_WALK_R_PAW = kf({ { 0.00, 2.0 }, { 0.46, 0.0 }, { 0.62, -18.0 }, { 0.78, -36.0 }, { 0.92, 7.0 } })

local BEH_WALK_F_HIP = kf({ { 0.00, 22.0 }, { 0.14, 15.0 }, { 0.38, -1.0 }, { 0.70, -21.0 }, { 0.84, 8.0 }, { 0.94, 24.0 } })
local BEH_WALK_F_KNEE = kf({ { 0.00, -4.0 }, { 0.14, 8.0 }, { 0.42, -3.0 }, { 0.70, 5.0 }, { 0.84, -46.0 }, { 0.94, -12.0 } })
local BEH_WALK_F_PAW = kf({ { 0.00, 0.0 }, { 0.54, 0.0 }, { 0.70, -14.0 }, { 0.83, -36.0 }, { 0.94, 6.0 } })

local BEH_WALK_R_HIP = kf({ { 0.00, 21.0 }, { 0.16, 13.0 }, { 0.40, -2.0 }, { 0.70, -22.0 }, { 0.85, 10.0 }, { 0.95, 22.0 } })
local BEH_WALK_R_KNEE = kf({ { 0.00, -6.0 }, { 0.16, -12.0 }, { 0.46, -4.0 }, { 0.70, 14.0 }, { 0.85, -42.0 }, { 0.95, -10.0 } })
local BEH_WALK_R_PAW = kf({ { 0.00, 0.0 }, { 0.54, 0.0 }, { 0.70, -16.0 }, { 0.84, -32.0 }, { 0.95, 5.0 } })

local TROT_F_HIP = kf({ { 0.00, 31.0 }, { 0.24, 0.0 }, { 0.48, -28.0 }, { 0.70, 14.0 }, { 0.88, 34.0 } })
local TROT_F_KNEE = kf({ { 0.00, -5.0 }, { 0.24, 5.0 }, { 0.48, 4.0 }, { 0.70, -66.0 }, { 0.88, -14.0 } })
local TROT_F_PAW = kf({ { 0.00, 2.0 }, { 0.36, 0.0 }, { 0.48, -18.0 }, { 0.68, -42.0 }, { 0.88, 10.0 } })

local TROT_R_HIP = kf({ { 0.00, 29.0 }, { 0.24, -1.0 }, { 0.48, -30.0 }, { 0.72, 16.0 }, { 0.89, 31.0 } })
local TROT_R_KNEE = kf({ { 0.00, -6.0 }, { 0.24, -10.0 }, { 0.48, 20.0 }, { 0.72, -56.0 }, { 0.89, -10.0 } })
local TROT_R_PAW = kf({ { 0.00, 2.0 }, { 0.36, 0.0 }, { 0.48, -20.0 }, { 0.70, -38.0 }, { 0.89, 8.0 } })

AnatomyAndCurves.HOUND_ROOT_Y = kf({ { 0.00, 0.16 }, { 0.18, 0.32 }, { 0.38, 0.46 }, { 0.58, 0.10 }, { 0.78, 0.04 }, { 0.92, 0.12 } })
AnatomyAndCurves.HOUND_ROOT_PITCH = kf({ { 0.00, 8.0 }, { 0.22, 11.0 }, { 0.45, -4.0 }, { 0.68, -9.0 }, { 0.86, 2.0 } })
AnatomyAndCurves.HOUND_WAIST_PITCH = kf({ { 0.00, -22.0 }, { 0.22, 12.0 }, { 0.44, 17.0 }, { 0.68, -6.0 }, { 0.88, -18.0 } })
AnatomyAndCurves.HOUND_HEAD_WORLD = kf({ { 0.00, 3.0 }, { 0.24, 7.0 }, { 0.50, -3.0 }, { 0.78, 2.0 } })
AnatomyAndCurves.HOUND_TAIL_PITCH = kf({ { 0.00, -8.0 }, { 0.28, -2.0 }, { 0.56, -16.0 }, { 0.82, -12.0 } })

local HOUND_GAL_F_HIP = kf({ { 0.00, 38.0 }, { 0.18, -4.0 }, { 0.34, -32.0 }, { 0.56, 8.0 }, { 0.78, 48.0 }, { 0.92, 44.0 } })
local HOUND_GAL_F_KNEE = kf({ { 0.00, -6.0 }, { 0.18, 4.0 }, { 0.34, -8.0 }, { 0.56, -72.0 }, { 0.78, -28.0 }, { 0.92, -4.0 } })
local HOUND_GAL_F_PAW = kf({ { 0.00, 4.0 }, { 0.24, 0.0 }, { 0.34, -20.0 }, { 0.56, -44.0 }, { 0.82, 12.0 } })

local HOUND_GAL_R_HIP = kf({ { 0.00, 36.0 }, { 0.18, -6.0 }, { 0.34, -48.0 }, { 0.58, -18.0 }, { 0.80, 28.0 }, { 0.93, 40.0 } })
local HOUND_GAL_R_KNEE = kf({ { 0.00, -10.0 }, { 0.18, 6.0 }, { 0.34, 28.0 }, { 0.58, -52.0 }, { 0.80, -36.0 }, { 0.93, -12.0 } })
local HOUND_GAL_R_PAW = kf({ { 0.00, 2.0 }, { 0.22, 0.0 }, { 0.34, -26.0 }, { 0.58, -38.0 }, { 0.84, 8.0 } })

AnatomyAndCurves.BEH_ROOT_Y = kf({ { 0.00, 0.12 }, { 0.20, 0.38 }, { 0.42, 0.44 }, { 0.64, 0.04 }, { 0.82, -0.06 } })
AnatomyAndCurves.BEH_ROOT_PITCH = kf({ { 0.00, 7.0 }, { 0.24, 10.0 }, { 0.48, -6.0 }, { 0.70, -8.0 }, { 0.88, 3.0 } })
AnatomyAndCurves.BEH_WAIST_PITCH = kf({ { 0.00, -16.0 }, { 0.24, 14.0 }, { 0.46, 10.0 }, { 0.70, -8.0 }, { 0.88, -16.0 } })
AnatomyAndCurves.BEH_HEAD_WORLD = kf({ { 0.00, -6.0 }, { 0.26, -3.0 }, { 0.54, -11.0 }, { 0.80, -7.0 } })
AnatomyAndCurves.BEH_TAIL_PITCH = kf({ { 0.00, -12.0 }, { 0.30, -4.0 }, { 0.60, -18.0 }, { 0.86, -10.0 } })

local BEH_GAL_F_HIP = kf({ { 0.00, 34.0 }, { 0.18, -2.0 }, { 0.36, -28.0 }, { 0.58, 12.0 }, { 0.80, 42.0 }, { 0.93, 38.0 } })
local BEH_GAL_F_KNEE = kf({ { 0.00, -4.0 }, { 0.18, 8.0 }, { 0.36, -6.0 }, { 0.58, -74.0 }, { 0.80, -24.0 }, { 0.93, -4.0 } })
local BEH_GAL_F_PAW = kf({ { 0.00, 2.0 }, { 0.24, 0.0 }, { 0.36, -18.0 }, { 0.58, -40.0 }, { 0.84, 8.0 } })

local BEH_GAL_R_HIP = kf({ { 0.00, 32.0 }, { 0.18, -6.0 }, { 0.36, -46.0 }, { 0.60, -14.0 }, { 0.82, 26.0 }, { 0.94, 34.0 } })
local BEH_GAL_R_KNEE = kf({ { 0.00, -8.0 }, { 0.18, 6.0 }, { 0.36, 26.0 }, { 0.60, -50.0 }, { 0.82, -28.0 }, { 0.94, -10.0 } })
local BEH_GAL_R_PAW = kf({ { 0.00, 2.0 }, { 0.24, 0.0 }, { 0.36, -24.0 }, { 0.60, -34.0 }, { 0.85, 6.0 } })

AnatomyAndCurves.BEH_WALK_WEIGHT_Y = kf({
	{ 0.00, -0.16 },
	{ 0.14, -0.09 },
	{ 0.24, -0.28 },
	{ 0.34, -0.22 },
	{ 0.46, -0.10 },
	{ 0.56, -0.16 },
	{ 0.66, -0.09 },
	{ 0.74, -0.28 },
	{ 0.84, -0.22 },
	{ 0.95, -0.10 },
})

function AnatomyAndCurves.writeSmoothed(ac: AnimationConstraint?, targetCF: CFrame, alpha: number)
	if ac and ac.Parent and ac.Enabled then
		if alpha >= 0.999 then
			ac.Transform = targetCF
		else
			ac.Transform = ac.Transform:Lerp(targetCF, alpha)
		end
	end
end

function AnatomyAndCurves.writeLegSmoothed(leg: LegAnimJoints, hipCF: CFrame, kneeCF: CFrame, ankleCF: CFrame, alpha: number)
	AnatomyAndCurves.writeSmoothed(leg.Hip, hipCF, alpha)
	AnatomyAndCurves.writeSmoothed(leg.Knee, kneeCF, alpha)
	AnatomyAndCurves.writeSmoothed(leg.Ankle, ankleCF, alpha)
end

function AnatomyAndCurves.makePlantedLeg(
	hipDeg: number,
	kneeDeg: number,
	toeDeg: number,
	parentPitchRad: number,
	isRear: boolean,
	splayDeg: number
): (CFrame, CFrame, CFrame)
	local crouchDropRad = if (not isRear and parentPitchRad < 0.0) then -parentPitchRad else 0.0
	local h = math.rad(hipDeg) + crouchDropRad * 1.25
	local k = math.rad(kneeDeg) - crouchDropRad * 1.80
	local a = -(parentPitchRad + h + k) + math.rad(toeDeg)
	return CFrame.Angles(h, 0, math.rad(splayDeg)),
		CFrame.Angles(k, 0, 0),
		CFrame.Angles(a, 0, 0)
end

-- Exact 2-bone analytical sagittal IK preserving bind-pose elbow-back (front stance) and stifle-forward (rear)
function AnatomyAndCurves.solveSagittal2BoneIK(
	jOff: LegJointOffsets,
	targetInHip: Vector3,
	splayRad: number,
	kneeForward: boolean
): (number, number)
	local unSplayed = CFrame.Angles(0, 0, -splayRad):PointToObjectSpace(targetInHip)
	local ty = unSplayed.Y
	local tz = unSplayed.Z

	local v1 = jOff.Knee - jOff.Hip
	local v2 = jOff.Ankle - jOff.Knee
	local l1 = math.sqrt(v1.Y * v1.Y + v1.Z * v1.Z)
	local l2 = math.sqrt(v2.Y * v2.Y + v2.Z * v2.Z)
	local alpha1 = math.atan2(-v1.Z, -v1.Y)
	local alpha2 = math.atan2(-v2.Z, -v2.Y)

	local rawD = math.sqrt(ty * ty + tz * tz)
	local minD = math.abs(l1 - l2) + 0.04
	local maxD = (l1 + l2) * 0.992
	local d = math.clamp(rawD, minD, maxD)
	local phi = math.atan2(-tz, -ty)

	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	local cosB = math.clamp((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0)
	local angA = math.acos(cosA)
	local ext = math.pi - math.acos(cosB)

	local theta1: number
	local theta2: number
	if kneeForward then
		theta1 = phi + angA
		theta2 = theta1 - ext
	else
		theta1 = phi - angA
		theta2 = theta1 + ext
	end

	local hRad = theta1 - alpha1
	local kRad = (theta2 - alpha2) - hRad
	return math.clamp(hRad, math.rad(-68.0), math.rad(68.0)),
		math.clamp(kRad, math.rad(-82.0), math.rad(78.0))
end

function AnatomyAndCurves.getAnatomySpec(speciesId: string): SpeciesAnatomy
	return ANATOMY_SPECS[speciesId] or ANATOMY_SPECS.StalkerHound
end

function AnatomyAndCurves.getGaitTiming(
	speciesId: string,
	speedStuds: number,
	walkRef: number,
	runRef: number,
	teleState: string?,
	crippled: boolean?
): GaitTimingInfo
	local isGoliath = speciesId == "CinderGoliath"
	local isBehemoth = speciesId == "ArmoredBehemoth" or isGoliath
	local isCrawler = speciesId == "CiliwungCrawler"
	local isRuko = speciesId == "RukoLurker"
	local safeSpeed = math.max(0.0, speedStuds)
	local wRef = math.max(4.0, walkRef)
	local rRef = math.max(wRef + 3.5, runRef)
	local midSpeed = wRef + (rRef - wRef) * 0.46

	local moveWeight = math.clamp((safeSpeed - 0.25) / 1.8, 0.0, 1.0)
	local trotAlpha = math.clamp((safeSpeed - (wRef + 0.75)) / math.max(1.8, midSpeed - wRef), 0.0, 1.0)
	local gallopAlpha = math.clamp((safeSpeed - midSpeed) / math.max(2.0, rRef - midSpeed - 0.8), 0.0, 1.0)

	if teleState == "Charging" or teleState == "Lunging" then
		moveWeight = 1.0
		trotAlpha = 1.0
		gallopAlpha = 1.0
	end
	if crippled then
		gallopAlpha *= 0.35
	end

	local walkStride = if isGoliath then 5.40 elseif isBehemoth then 4.30 elseif isCrawler then 2.55 elseif isRuko then 2.75 else 2.85
	local trotStride = if isGoliath then 8.80 elseif isBehemoth then 7.00 elseif isCrawler then 4.20 elseif isRuko then 4.75 else 4.90
	local galStride = if isGoliath then 13.80 elseif isBehemoth then 11.40 elseif isCrawler then 6.20 elseif isRuko then 8.10 else 8.60
	local stride12 = walkStride + (trotStride - walkStride) * trotAlpha
	local strideLen = stride12 + (galStride - stride12) * gallopAlpha

	local walkDuty = if isGoliath then 0.72 elseif isBehemoth then 0.70 elseif isCrawler then 0.68 else 0.62
	local trotDuty = if isBehemoth then 0.52 elseif isCrawler then 0.56 else 0.48
	local galDuty = if isBehemoth then 0.36 elseif isCrawler then 0.44 else 0.34
	local duty12 = walkDuty + (trotDuty - walkDuty) * trotAlpha
	local stanceDuty = duty12 + (galDuty - duty12) * gallopAlpha

	local wFL = if isBehemoth then 0.24 else 0.20
	local wFR = if isBehemoth then 0.74 else 0.70
	local fl12 = lerpAngleCycle(wFL, 0.50, trotAlpha)
	local fr12 = lerpAngleCycle(wFR, 0.00, trotAlpha)
	local rl12 = 0.00
	local rr12 = 0.50

	local galRR = if isBehemoth then 0.14 else 0.12
	local galFL = if isBehemoth then 0.46 else 0.48
	local galFR = if isBehemoth then 0.62 else 0.60

	local tier: "Idle" | "Walk" | "Trot" | "Gallop" = "Idle"
	if moveWeight >= 0.15 then
		if gallopAlpha >= 0.50 then
			tier = "Gallop"
		elseif trotAlpha >= 0.45 then
			tier = "Trot"
		else
			tier = "Walk"
		end
	end

	return {
		StrideLength = strideLen,
		GaitTier = tier,
		MoveWeight = moveWeight,
		TrotAlpha = trotAlpha,
		GallopAlpha = gallopAlpha,
		StanceDuty = stanceDuty,
		LegOffsets = {
			FL = lerpAngleCycle(fl12, galFL, gallopAlpha),
			FR = lerpAngleCycle(fr12, galFR, gallopAlpha),
			RL = lerpAngleCycle(rl12, 0.00, gallopAlpha),
			RR = lerpAngleCycle(rr12, galRR, gallopAlpha),
		},
	}
end

function AnatomyAndCurves.getStrideLengthStuds(speciesId: string, speedStuds: number): number
	local isBehemoth = speciesId == "ArmoredBehemoth"
	local wRef = if isBehemoth then 4.8 else 5.6
	local rRef = if isBehemoth then 13.5 else 17.5
	return AnatomyAndCurves.getGaitTiming(speciesId, speedStuds, wRef, rRef, "None", false).StrideLength
end

function AnatomyAndCurves.evalCurveLeg(
	uLeg: number,
	isRear: boolean,
	isBehemoth: boolean,
	walkAmp: number,
	trotAlpha: number,
	gallopAlpha: number
): (number, number, number)
	local sample = AnatomyAndCurves.samplePeriodic
	local wHipKeys = if isBehemoth
		then (if isRear then BEH_WALK_R_HIP else BEH_WALK_F_HIP)
		else (if isRear then HOUND_WALK_R_HIP else HOUND_WALK_F_HIP)
	local wKneeKeys = if isBehemoth
		then (if isRear then BEH_WALK_R_KNEE else BEH_WALK_F_KNEE)
		else (if isRear then HOUND_WALK_R_KNEE else HOUND_WALK_F_KNEE)
	local wPawKeys = if isBehemoth
		then (if isRear then BEH_WALK_R_PAW else BEH_WALK_F_PAW)
		else (if isRear then HOUND_WALK_R_PAW else HOUND_WALK_F_PAW)

	local wH = sample(wHipKeys, uLeg) * walkAmp
	local wK = sample(wKneeKeys, uLeg) * walkAmp
	local wP = sample(wPawKeys, uLeg) * walkAmp

	local tH = sample(if isRear then TROT_R_HIP else TROT_F_HIP, uLeg)
	local tK = sample(if isRear then TROT_R_KNEE else TROT_F_KNEE, uLeg)
	local tP = sample(if isRear then TROT_R_PAW else TROT_F_PAW, uLeg)

	local gH = sample(
		if isBehemoth
			then (if isRear then BEH_GAL_R_HIP else BEH_GAL_F_HIP)
			else (if isRear then HOUND_GAL_R_HIP else HOUND_GAL_F_HIP),
		uLeg
	)
	local gK = sample(
		if isBehemoth
			then (if isRear then BEH_GAL_R_KNEE else BEH_GAL_F_KNEE)
			else (if isRear then HOUND_GAL_R_KNEE else HOUND_GAL_F_KNEE),
		uLeg
	)
	local gP = sample(
		if isBehemoth
			then (if isRear then BEH_GAL_R_PAW else BEH_GAL_F_PAW)
			else (if isRear then HOUND_GAL_R_PAW else HOUND_GAL_F_PAW),
		uLeg
	)

	local h12 = wH + (tH - wH) * trotAlpha
	local k12 = wK + (tK - wK) * trotAlpha
	local p12 = wP + (tP - wP) * trotAlpha

	return h12 + (gH - h12) * gallopAlpha,
		k12 + (gK - k12) * gallopAlpha,
		p12 + (gP - p12) * gallopAlpha
end

return AnatomyAndCurves
