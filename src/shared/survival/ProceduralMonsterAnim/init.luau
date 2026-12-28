--!strict

-- Shared biomechanical quadruped locomotion & 2-bone analytical leg IK solver.

local Types = require(script.Types)
local AnatomyAndCurves = require(script.AnatomyAndCurves)

export type LegAnimJoints = Types.LegAnimJoints
export type QuadrupedAnimRig = Types.QuadrupedAnimRig
export type WorldFootPin = Types.WorldFootPin
export type WorldFootPinSet = Types.WorldFootPinSet
export type QuadrupedAnimInput = Types.QuadrupedAnimInput
export type LegJointOffsets = Types.LegJointOffsets
export type SpeciesAnatomy = Types.SpeciesAnatomy
export type GaitTimingInfo = Types.GaitTimingInfo

local ProceduralMonsterAnim = {}
local TAU = math.pi * 2.0

ProceduralMonsterAnim.GetAnatomySpec = AnatomyAndCurves.getAnatomySpec
ProceduralMonsterAnim.GetGaitTiming = AnatomyAndCurves.getGaitTiming
ProceduralMonsterAnim.GetStrideLengthStuds = AnatomyAndCurves.getStrideLengthStuds

function ProceduralMonsterAnim.StepQuadrupedTransforms(joints: QuadrupedAnimRig, input: QuadrupedAnimInput)
	local dt = math.clamp(input.Dt or (1 / 60), 1 / 240, 0.1)
	local blendAlpha = math.clamp(dt * 20.0, 0.14, 1.0)

	local t = input.IdleClock
	local u = (input.StridePhase / TAU) % 1.0
	local isGoliath = input.SpeciesId == "CinderGoliath"
	local isBehemoth = input.SpeciesId == "ArmoredBehemoth" or isGoliath
	local isCrawler = input.SpeciesId == "CiliwungCrawler"
	local isRuko = input.SpeciesId == "RukoLurker"
	local deafened = input.Deafened == true
	local actionPose = input.ActionPose or "None"
	local legCollapsed = input.LegCollapsed == true
	local anatomy = AnatomyAndCurves.getAnatomySpec(input.SpeciesId)
	local speed = math.max(0.0, input.MoveSpeedStuds)
	local walkRef = math.max(4.0, input.WalkSpeedRef)
	local runRef = math.max(walkRef + 3.5, input.RunSpeedRef)
	local tele = input.TelegraphState
	local teleEnv = math.clamp(input.TelegraphElapsed / 0.26, 0.0, 1.0)
	local anyCrippled = input.CrippledLeft or input.CrippledRight
	local yawRate = math.clamp(input.YawRateRad or 0.0, -4.5, 4.5)
	local idleHabit = input.IdleHabit or "None"

	local gait = AnatomyAndCurves.getGaitTiming(
		input.SpeciesId,
		speed,
		walkRef,
		runRef,
		tele,
		anyCrippled
	)
	local moveWeight = gait.MoveWeight
	local trotAlpha = gait.TrotAlpha
	local gallopAlpha = gait.GallopAlpha
	local walkAmp = math.clamp(speed / walkRef, 0.65, 1.15) * (if anyCrippled then 0.80 else 1.0)
	local idleWeight = 1.0 - moveWeight

	local breathRate = if isBehemoth then 1.85 else 3.20
	local breathWave = math.sin(t * breathRate)
	local scanWave = math.sin(t * (if isBehemoth then 0.90 else 1.65)) + 0.32 * math.sin(t * 2.45)

	local walkRootY: number
	local walkRootPitchDeg: number
	local walkRootYawDeg = 0.0
	local walkWaistPitchDeg: number
	local walkHeadWorldDeg: number
	local walkTailPitchDeg: number
	local walkRootRollDeg: number
	local walkSpineYawDeg: number
	local walkSpineRollDeg: number

	if isGoliath then
		walkRootY = (-math.abs(math.cos(u * TAU)) * 0.26 - 0.08) * walkAmp
		walkRootPitchDeg = 2.4 + math.sin((u - 0.08) * TAU * 2.0) * 3.0 * walkAmp
		walkRootYawDeg = math.sin(u * TAU) * 3.2 * walkAmp
		walkWaistPitchDeg = math.cos((u - 0.08) * TAU * 2.0) * 3.4 * walkAmp
		walkHeadWorldDeg = -4.5 + math.sin((u - 0.14) * TAU * 2.0) * 5.0 * walkAmp
		walkTailPitchDeg = -8.0 + math.sin((u - 0.20) * TAU * 2.0) * 6.5
		walkRootRollDeg = math.sin(u * TAU) * 6.4 * walkAmp
		walkSpineYawDeg = -math.sin(u * TAU) * 5.2 * walkAmp
		walkSpineRollDeg = math.cos(u * TAU) * 5.8 * walkAmp
	elseif isBehemoth then
		walkRootY = AnatomyAndCurves.samplePeriodic(AnatomyAndCurves.BEH_WALK_WEIGHT_Y, u) * walkAmp
		walkRootPitchDeg = math.sin((u - 0.10) * TAU * 2.0) * 2.8 * walkAmp
		walkWaistPitchDeg = math.cos((u - 0.08) * TAU * 2.0) * 3.6 * walkAmp
		walkHeadWorldDeg = -6.5 + math.sin((u - 0.16) * TAU * 2.0) * 6.2 * walkAmp
		walkTailPitchDeg = -13.0 + math.sin((u - 0.22) * TAU * 2.0) * 5.5
		walkRootRollDeg = math.sin((u - 0.24) * TAU) * 5.2 * walkAmp
		walkSpineYawDeg = math.sin((u - 0.18) * TAU) * 4.2 * walkAmp
		walkSpineRollDeg = math.cos((u - 0.24) * TAU) * 5.4 * walkAmp
	elseif isCrawler then
		walkRootY = (-0.08 + math.sin(u * TAU * 2.0) * 0.04) * walkAmp
		walkRootPitchDeg = math.sin(u * TAU * 2.0) * 1.4 * walkAmp
		walkRootYawDeg = math.sin(u * TAU) * 8.0 * walkAmp
		walkWaistPitchDeg = math.cos(u * TAU * 2.0) * 1.8 * walkAmp
		walkHeadWorldDeg = -4.0 + math.sin((u - 0.10) * TAU * 2.0) * 2.4 * walkAmp
		walkTailPitchDeg = -6.0 + math.sin((u - 0.18) * TAU * 2.0) * 4.0
		walkRootRollDeg = math.cos(u * TAU) * 3.0 * walkAmp
		walkSpineYawDeg = -math.sin(u * TAU) * 11.5 * walkAmp
		walkSpineRollDeg = math.cos(u * TAU) * 2.6 * walkAmp
	elseif isRuko then
		walkRootY = (-0.16 + math.sin((u - 0.06) * TAU * 2.0) * 0.08) * walkAmp
		walkRootPitchDeg = -3.4 + math.sin(u * TAU * 2.0) * 2.8 * walkAmp
		walkWaistPitchDeg = 3.5 + math.cos(u * TAU * 2.0) * 4.2 * walkAmp
		walkHeadWorldDeg = -6.0 + math.sin((u - 0.12) * TAU * 2.0) * 3.8 * walkAmp
		walkTailPitchDeg = -8.0 + math.sin((u - 0.18) * TAU * 2.0) * 7.0
		walkRootRollDeg = math.sin((u - 0.20) * TAU) * 3.2 * walkAmp
		walkSpineYawDeg = math.sin(u * TAU) * 6.8 * walkAmp
		walkSpineRollDeg = math.cos((u - 0.20) * TAU) * 3.2 * walkAmp
	else
		walkRootY = (-0.12 + math.sin((u - 0.06) * TAU * 2.0) * 0.07) * walkAmp
		walkRootPitchDeg = math.sin(u * TAU * 2.0) * 2.5 * walkAmp
		walkWaistPitchDeg = -2.0 + math.cos(u * TAU * 2.0) * 4.0 * walkAmp
		walkHeadWorldDeg = -7.5 + math.sin((u - 0.12) * TAU * 2.0) * 4.6 * walkAmp
		walkTailPitchDeg = -11.0 + math.sin((u - 0.18) * TAU * 2.0) * 7.5
		walkRootRollDeg = math.sin((u - 0.20) * TAU) * 4.0 * walkAmp
		walkSpineYawDeg = math.sin(u * TAU) * 6.2 * walkAmp
		walkSpineRollDeg = math.cos((u - 0.20) * TAU) * 3.6 * walkAmp
	end

	local trotBounce = math.abs(math.sin(u * TAU))
	local trotRootY = if isBehemoth then (-0.18 + trotBounce * 0.20) else (-0.11 + trotBounce * 0.16)
	local trotRootPitchDeg = math.sin(u * TAU * 2.0) * (if isBehemoth then 3.2 else 3.0)
	local trotWaistPitchDeg = math.cos(u * TAU * 2.0) * (if isBehemoth then 4.5 else 5.2)
	local trotHeadWorldDeg = if isBehemoth
		then (-7.0 + math.sin((u - 0.12) * TAU * 2.0) * 4.8)
		else (-3.5 + math.sin((u - 0.10) * TAU * 2.0) * 3.8)
	local trotTailPitchDeg = -8.0 + math.sin(u * TAU * 2.0) * 6.5

	local sample = AnatomyAndCurves.samplePeriodic
	local galRootY = sample(if isBehemoth then AnatomyAndCurves.BEH_ROOT_Y else AnatomyAndCurves.HOUND_ROOT_Y, u)
	local galRootPitchDeg = sample(if isBehemoth then AnatomyAndCurves.BEH_ROOT_PITCH else AnatomyAndCurves.HOUND_ROOT_PITCH, u)
	local galWaistPitchDeg = sample(if isBehemoth then AnatomyAndCurves.BEH_WAIST_PITCH else AnatomyAndCurves.HOUND_WAIST_PITCH, u)
	local galHeadWorldDeg = sample(if isBehemoth then AnatomyAndCurves.BEH_HEAD_WORLD else AnatomyAndCurves.HOUND_HEAD_WORLD, u)
	local galTailPitchDeg = sample(if isBehemoth then AnatomyAndCurves.BEH_TAIL_PITCH else AnatomyAndCurves.HOUND_TAIL_PITCH, u)

	local ry12 = walkRootY + (trotRootY - walkRootY) * trotAlpha
	local rp12 = walkRootPitchDeg + (trotRootPitchDeg - walkRootPitchDeg) * trotAlpha
	local wp12 = walkWaistPitchDeg + (trotWaistPitchDeg - walkWaistPitchDeg) * trotAlpha
	local hw12 = walkHeadWorldDeg + (trotHeadWorldDeg - walkHeadWorldDeg) * trotAlpha
	local tp12 = walkTailPitchDeg + (trotTailPitchDeg - walkTailPitchDeg) * trotAlpha

	local locoRootY = ry12 + (galRootY - ry12) * gallopAlpha
	local locoRootPitchDeg = rp12 + (galRootPitchDeg - rp12) * gallopAlpha
	local locoWaistPitchDeg = wp12 + (galWaistPitchDeg - wp12) * gallopAlpha
	local locoHeadWorldDeg = hw12 + (galHeadWorldDeg - hw12) * gallopAlpha
	local locoTailPitchDeg = tp12 + (galTailPitchDeg - tp12) * gallopAlpha

	local turnNorm = math.clamp(yawRate / 2.6, -1.0, 1.0)
	local turnSpineYawDeg = turnNorm * (if isBehemoth then 7.0 else 10.0) * math.max(0.35, moveWeight)
	local turnHeadLeadYawDeg = turnNorm * (if isBehemoth then 10.0 else 15.0) * math.max(0.45, moveWeight)
	local turnBankRollDeg = -turnNorm * (if isBehemoth then 3.8 else 6.0) * moveWeight
	local turnTailTrailYawDeg = -turnNorm * (if isBehemoth then 10.0 else 15.0) * math.max(0.35, moveWeight)

	local idleHeadPitchDeg = breathWave * (if isBehemoth then 2.6 else 3.8)
	local idleWaistPitchDeg = breathWave * (if isBehemoth then 2.4 else 3.4)
	local idleNeckYawDeg = scanWave * (if isBehemoth then 8.0 else 13.5)
	if idleWeight > 0.05 then
		if idleHabit == "Sniff" and not isBehemoth then
			local sniffFlutter = math.sin(t * 11.5) * 2.2
			idleWaistPitchDeg = -6.5 + breathWave * 2.0
			idleHeadPitchDeg = -18.5 + sniffFlutter
			idleNeckYawDeg = math.sin(t * 2.8) * 18.0
		elseif idleHabit == "HeavyScan" and isBehemoth then
			idleWaistPitchDeg = 3.0 + breathWave * 3.2
			idleHeadPitchDeg = -3.0 + math.sin(t * 1.4) * 6.5
			idleNeckYawDeg = math.sin(t * 1.65) * 16.0
		end
	end

	local rootY = locoRootY * moveWeight
	local rootPitchRad = math.rad(locoRootPitchDeg * moveWeight)
	local rootYawRad = math.rad(walkRootYawDeg * moveWeight * (1.0 - gallopAlpha * 0.45))
	local rootRollRad = math.rad(walkRootRollDeg * moveWeight * (1.0 - gallopAlpha * 0.65) + turnBankRollDeg)

	local waistPitchRad = math.rad(idleWaistPitchDeg * idleWeight + locoWaistPitchDeg * moveWeight)
	local spineYawRad = math.rad(walkSpineYawDeg * moveWeight * (1.0 - gallopAlpha * 0.60) + turnSpineYawDeg)
	local spineRollRad = math.rad(walkSpineRollDeg * moveWeight * (1.0 - gallopAlpha * 0.55))

	local rukoEchoYawDeg = 0.0
	local rukoEchoRollDeg = 0.0
	if isRuko then
		rukoEchoYawDeg = if deafened
			then math.sin(t * 19.0) * 19.5
			else math.sin(t * 2.8) * 15.0 * (1.0 - 0.45 * moveWeight)
		rukoEchoRollDeg = if deafened
			then math.cos(t * 17.0) * 12.5
			else math.sin(t * 1.9) * 7.0
	end

	local desiredHeadWorldRad = math.rad(idleHeadPitchDeg * idleWeight + locoHeadWorldDeg * moveWeight)
	local neckYawRad = math.rad(
		idleNeckYawDeg * idleWeight
			+ rukoEchoYawDeg
			+ (if isBehemoth then math.sin((u - 0.18) * TAU) * 3.8 elseif isCrawler then -walkRootYawDeg * 0.75 * moveWeight else 0.0)
			+ turnHeadLeadYawDeg
	) - spineYawRad * 0.55
	local neckRollRad = math.sin(t * 1.5) * math.rad(if isBehemoth then 2.2 else 3.8) * idleWeight
		+ math.rad(rukoEchoRollDeg)
		- spineRollRad * 0.60

	local tailPitchRad = math.rad((-10.0 + math.cos(t * 1.8) * 4.5) * idleWeight + locoTailPitchDeg * moveWeight)
	local tailYawRad = math.rad(
		math.sin(t * (if isBehemoth then 1.25 else 2.5)) * (if isBehemoth then 11.0 else 21.0) * idleWeight
			+ math.sin((u - (if isCrawler then 0.22 else 0.15)) * TAU) * (if isBehemoth then 11.5 elseif isCrawler then 24.0 else 19.0) * moveWeight * (1.0 - gallopAlpha * 0.45)
			+ turnTailTrailYawDeg
	)

	local goliathSpecialPose = isGoliath
		and (
			legCollapsed
			or actionPose == "KneelCollapse"
			or actionPose == "WindupVolcanicSlam"
			or actionPose == "VolcanicGroundSlam"
			or actionPose == "FurnaceVentEruption"
			or actionPose == "TailWhip"
		)
	local isStationaryTele = tele == "Melee" or tele == "Charge" or tele == "Spit" or goliathSpecialPose
	local rootZ = 0.0
	if isGoliath and (legCollapsed or actionPose == "KneelCollapse") then
		rootY = -1.45
		rootZ = 0.35
		rootPitchRad = 0.28
		rootRollRad = -0.18
		desiredHeadWorldRad = -0.36
		neckYawRad = math.sin(t * 10.0) * 0.14
		neckRollRad = 0.15
	elseif isGoliath and actionPose == "VolcanicGroundSlam" then
		rootY = -0.85
		rootZ = -0.35
		rootPitchRad = -0.34
		desiredHeadWorldRad = -0.32
	elseif isGoliath and actionPose == "TailWhip" then
		spineYawRad = 0.55
		tailPitchRad = 0.08
		tailYawRad = 1.35
	elseif isGoliath and (actionPose == "WindupVolcanicSlam" or tele == "Melee") then
		rootY = 1.35 * teleEnv
		rootZ = 0.45 * teleEnv
		rootPitchRad = 0.58 * teleEnv
		waistPitchRad = 0.14 * teleEnv
		desiredHeadWorldRad = 0.72 * teleEnv
		tailPitchRad = -0.22 * teleEnv
	elseif isGoliath and (actionPose == "FurnaceVentEruption" or tele == "Spit") then
		rootY = 0.45 * teleEnv
		rootZ = 0.18 * teleEnv
		rootPitchRad = 0.34 * teleEnv
		desiredHeadWorldRad = 0.62 * teleEnv
		neckYawRad = math.sin(t * 24.0) * 0.08 * teleEnv
	elseif tele == "Melee" then
		rootY = 0.0
		rootPitchRad = 0.0
		if isBehemoth then
			waistPitchRad = waistPitchRad * (1.0 - teleEnv) + math.rad(24.0) * teleEnv
			desiredHeadWorldRad = desiredHeadWorldRad * (1.0 - teleEnv) + math.rad(30.0) * teleEnv
			tailPitchRad = -math.rad(14.0) * teleEnv
		elseif isCrawler then
			rootY = -0.08 * teleEnv
			waistPitchRad = waistPitchRad * (1.0 - teleEnv) - math.rad(10.0) * teleEnv
			desiredHeadWorldRad = desiredHeadWorldRad * (1.0 - teleEnv) + math.rad(16.0) * teleEnv
			neckRollRad = math.rad(8.0) * teleEnv
			tailYawRad = math.sin(t * 12.0) * math.rad(24.0) * teleEnv
		else
			waistPitchRad = waistPitchRad * (1.0 - teleEnv) - math.rad(14.0) * teleEnv
			desiredHeadWorldRad = desiredHeadWorldRad * (1.0 - teleEnv) + math.rad(8.0) * teleEnv
			neckYawRad = math.sin(t * 20.0) * math.rad(3.0) * teleEnv
			tailPitchRad = -math.rad(20.0) * teleEnv
			tailYawRad = math.sin(t * 16.0) * math.rad(14.0) * teleEnv
		end
	elseif tele == "Charge" then
		rootY = if isGoliath then -0.42 * teleEnv else 0.0
		rootZ = if isGoliath then -0.25 * teleEnv else 0.0
		rootPitchRad = if isGoliath then -0.26 * teleEnv else 0.0
		waistPitchRad = -math.rad(6.0) * teleEnv + math.sin(t * 6.2) * math.rad(2.2)
		desiredHeadWorldRad = -math.rad(if isGoliath then 24.0 else 14.0) * teleEnv + math.sin(t * 6.2) * math.rad(3.0)
		neckYawRad = 0.0
		tailPitchRad = -math.rad(14.0)
		tailYawRad = math.sin(t * 8.0) * math.rad(14.0)
	elseif tele == "Spit" then
		rootY = if isRuko then 0.14 * teleEnv elseif isCrawler then 0.16 * teleEnv else 0.0
		rootPitchRad = if isRuko or isCrawler then math.rad(12.0) * teleEnv else 0.0
		local heave = math.sin(t * 15.0) * math.rad(4.5)
		waistPitchRad = math.rad(12.0) * teleEnv + heave
		desiredHeadWorldRad = math.rad(if isRuko then 33.0 elseif isCrawler then 22.0 else 28.0) * teleEnv - heave * 0.6
		if isRuko then
			neckYawRad = math.sin(t * 28.0) * math.rad(4.6) * teleEnv
		end
		tailPitchRad = math.rad(6.0) * teleEnv
	elseif tele == "Charging" or tele == "Lunging" then
		if isGoliath then
			rootY = -0.42
			rootZ = -0.25
			rootPitchRad = -0.26
		elseif isCrawler then
			rootY = -0.30
			rootPitchRad = -math.rad(4.5)
			rootYawRad = math.sin(t * 20.0) * math.rad(6.5)
			spineYawRad = -math.sin(t * 20.0) * math.rad(9.0)
			tailYawRad = math.sin(t * 24.0) * math.rad(28.0)
		end
		desiredHeadWorldRad = -math.rad(if isGoliath then 22.0 else 12.0)
		neckYawRad = 0.0
	end

	local frontParentPitchRad = rootPitchRad + waistPitchRad + input.BodyPitchRad
	local rearParentPitchRad = rootPitchRad + input.BodyPitchRad
	local neckPitchRad = math.clamp(desiredHeadWorldRad - (rootPitchRad + waistPitchRad), math.rad(-36.0), math.rad(36.0))

	local rootTarget = CFrame.new(0, rootY, rootZ) * CFrame.Angles(rootPitchRad, rootYawRad, rootRollRad)
	local waistTarget = CFrame.Angles(waistPitchRad, spineYawRad, spineRollRad)

	if joints.Root and joints.Root.Parent and joints.Root.Enabled and joints.Root.IsKinematic then
		AnatomyAndCurves.writeSmoothed(joints.Root, rootTarget, blendAlpha)
	end
	AnatomyAndCurves.writeSmoothed(joints.Waist, waistTarget, blendAlpha)
	AnatomyAndCurves.writeSmoothed(joints.Neck, CFrame.Angles(neckPitchRad, neckYawRad, neckRollRad), blendAlpha)
	AnatomyAndCurves.writeSmoothed(joints.Tail, CFrame.Angles(tailPitchRad, tailYawRad, 0), blendAlpha)

	local ltOriginWorldCF: CFrame? = nil
	local utOriginWorldCF: CFrame? = nil
	if input.RootWorldCF then
		local ltCF = input.RootWorldCF * rootTarget
		ltOriginWorldCF = ltCF
		utOriginWorldCF = ltCF * CFrame.new(anatomy.Waist) * waistTarget * CFrame.new(-anatomy.Waist)
	end

	local flH, flK, flA = CFrame.identity, CFrame.identity, CFrame.identity
	local frH, frK, frA = CFrame.identity, CFrame.identity, CFrame.identity
	local rlH, rlK, rlA = CFrame.identity, CFrame.identity, CFrame.identity
	local rrH, rrK, rrA = CFrame.identity, CFrame.identity, CFrame.identity

	local splayFront = math.rad(if isBehemoth then 4.0 else 2.5)
	local splayRear = math.rad(if isBehemoth then 3.5 else 2.0)
	local makePlantedLeg = AnatomyAndCurves.makePlantedLeg

	if isGoliath and (legCollapsed or actionPose == "KneelCollapse") then
		flH = CFrame.Angles(0.18, 0, -splayFront)
		flK = CFrame.Angles(-0.35, 0, 0)
		flA = CFrame.Angles(0.16, 0, 0)
		frH = CFrame.Angles(0.18, 0, splayFront)
		frK = CFrame.Angles(-0.35, 0, 0)
		frA = CFrame.Angles(0.16, 0, 0)
		rlH = CFrame.Angles(0.65, 0, -splayRear)
		rlK = CFrame.Angles(-0.95, 0, 0)
		rlA = CFrame.Angles(0.30, 0, 0)
		rrH = CFrame.Angles(0.65, 0, splayRear)
		rrK = CFrame.Angles(-0.95, 0, 0)
		rrA = CFrame.Angles(0.30, 0, 0)
	elseif isGoliath and actionPose == "VolcanicGroundSlam" then
		flH = CFrame.Angles(-0.38, 0, -0.10)
		flK = CFrame.Angles(-0.14, 0, 0)
		flA = CFrame.Angles(0.22, 0, 0)
		frH = CFrame.Angles(-0.38, 0, 0.10)
		frK = CFrame.Angles(-0.14, 0, 0)
		frA = CFrame.Angles(0.22, 0, 0)
		rlH, rlK, rlA = makePlantedLeg(12.0, -18.0, 0.0, rearParentPitchRad, true, -4.0)
		rrH, rrK, rrA = makePlantedLeg(12.0, -18.0, 0.0, rearParentPitchRad, true, 4.0)
	elseif isGoliath and (actionPose == "WindupVolcanicSlam" or (isStationaryTele and tele == "Melee" and actionPose ~= "TailWhip")) then
		flH = CFrame.Angles(1.75 * teleEnv, 0, -0.28 * teleEnv)
		flK = CFrame.Angles(0.35 * teleEnv, 0, 0)
		flA = CFrame.Angles(-0.18 * teleEnv, 0, 0)
		frH = CFrame.Angles(1.75 * teleEnv, 0, 0.28 * teleEnv)
		frK = CFrame.Angles(0.35 * teleEnv, 0, 0)
		frA = CFrame.Angles(-0.18 * teleEnv, 0, 0)
		rlH = CFrame.Angles(-0.52 * teleEnv, 0, -splayRear)
		rlK = CFrame.Angles(-0.18 * teleEnv, 0, 0)
		rlA = CFrame.Angles(0.12 * teleEnv, 0, 0)
		rrH = CFrame.Angles(-0.52 * teleEnv, 0, splayRear)
		rrK = CFrame.Angles(-0.18 * teleEnv, 0, 0)
		rrA = CFrame.Angles(0.12 * teleEnv, 0, 0)
	elseif isGoliath and (actionPose == "FurnaceVentEruption" or (isStationaryTele and tele == "Spit")) then
		flH = CFrame.Angles(0.32 * teleEnv, 0, -0.45 * teleEnv)
		flK = CFrame.Angles(-0.24 * teleEnv, 0, 0)
		flA = CFrame.Angles(0.10 * teleEnv, 0, 0)
		frH = CFrame.Angles(0.32 * teleEnv, 0, 0.45 * teleEnv)
		frK = CFrame.Angles(-0.24 * teleEnv, 0, 0)
		frA = CFrame.Angles(0.10 * teleEnv, 0, 0)
		rlH, rlK, rlA = makePlantedLeg(-8.0 * teleEnv, -12.0 * teleEnv, 0.0, rearParentPitchRad, true, -4.0)
		rrH, rrK, rrA = makePlantedLeg(-8.0 * teleEnv, -12.0 * teleEnv, 0.0, rearParentPitchRad, true, 4.0)
	elseif isStationaryTele and tele == "Melee" and isBehemoth then
		local clawWave = math.sin(t * 7.0) * 5.0
		flH, flK, flA = makePlantedLeg(42.0 * teleEnv + clawWave, -44.0 * teleEnv, -14.0 * teleEnv, frontParentPitchRad, false, -7.0 * teleEnv)
		frH, frK, frA = makePlantedLeg(42.0 * teleEnv - clawWave, -44.0 * teleEnv, -14.0 * teleEnv, frontParentPitchRad, false, 7.0 * teleEnv)
		rlH, rlK, rlA = makePlantedLeg(-10.0 * teleEnv, -12.0 * teleEnv, 0.0, rearParentPitchRad, true, -4.0)
		rrH, rrK, rrA = makePlantedLeg(-10.0 * teleEnv, -12.0 * teleEnv, 0.0, rearParentPitchRad, true, 4.0)
	elseif isStationaryTele and tele == "Melee" and not isBehemoth then
		flH, flK, flA = makePlantedLeg(18.0 * teleEnv, -28.0 * teleEnv, 0.0, frontParentPitchRad, false, -4.5)
		frH, frK, frA = makePlantedLeg(18.0 * teleEnv, -28.0 * teleEnv, 0.0, frontParentPitchRad, false, 4.5)
		rlH, rlK, rlA = makePlantedLeg(14.0 * teleEnv, -30.0 * teleEnv, 0.0, rearParentPitchRad, true, -3.5)
		rrH, rrK, rrA = makePlantedLeg(14.0 * teleEnv, -30.0 * teleEnv, 0.0, rearParentPitchRad, true, 3.5)
	elseif isStationaryTele and tele == "Charge" then
		local pawPh = t * 6.2
		local pawLift = math.max(0.0, math.cos(pawPh))
		local braceRock = math.sin(pawPh) * 2.5
		flH, flK, flA = makePlantedLeg(8.0 + braceRock, -10.0, 0.0, frontParentPitchRad, false, -5.5)
		local frHipDeg = math.sin(pawPh) * 24.0 + pawLift * 14.0
		local frKneeDeg = -pawLift * 52.0 - 6.0
		frH, frK, frA = makePlantedLeg(frHipDeg, frKneeDeg, -pawLift * 18.0, frontParentPitchRad, false, 5.5)
		rlH, rlK, rlA = makePlantedLeg(-6.0 - braceRock * 0.5, -6.0, 0.0, rearParentPitchRad, true, -4.0)
		rrH, rrK, rrA = makePlantedLeg(-4.0 + braceRock * 0.5, -6.0, 0.0, rearParentPitchRad, true, 4.0)
	else
		local shiftDeg = math.sin(t * (if isBehemoth then 1.05 else 1.55)) * (if isBehemoth then 2.4 else 3.5)
		local breatheDeg = breathWave * (if isBehemoth then 2.0 else 3.4)
		local pins = input.WorldFootPins

		local function solveSingleLeg(
			phaseOff: number,
			isRear: boolean,
			jOff: Types.LegJointOffsets,
			parentOriginCF: CFrame?,
			parentPitch: number,
			splayRad: number,
			idleH: number,
			idleK: number,
			pin: WorldFootPin?
		): (CFrame, CFrame, CFrame)
			local uLeg = (u + phaseOff) % 1.0
			local cH, cK, cPaw = AnatomyAndCurves.evalCurveLeg(uLeg, isRear, isBehemoth, walkAmp, trotAlpha, gallopAlpha)

			local hRad = math.rad(idleH * idleWeight + cH * moveWeight)
			local kRad = math.rad(idleK * idleWeight + cK * moveWeight)
			local pawPitchRad = math.rad(cPaw * moveWeight)

			local swingS = 0.0
			if pin then
				swingS = math.clamp(pin.SwingAlpha, 0.0, 1.0)
			elseif moveWeight > 0.05 and uLeg >= gait.StanceDuty then
				swingS = math.clamp((uLeg - gait.StanceDuty) / math.max(0.08, 1.0 - gait.StanceDuty), 0.0, 1.0)
			end
			local aerialBell = math.sin(swingS * math.pi)

			if pin and parentOriginCF and pin.PinWeight > 0.01 then
				local hipWorldCF = parentOriginCF * CFrame.new(jOff.Hip)
				local localTarget = hipWorldCF:PointToObjectSpace(pin.AnkleWorldPos)
				local ikH, ikK = AnatomyAndCurves.solveSagittal2BoneIK(jOff, localTarget, splayRad, isRear)

				local w = math.clamp(pin.PinWeight, 0.0, 1.0)
				hRad = hRad + (ikH - hRad) * w
				kRad = kRad + (ikK - kRad) * w

				if swingS > 0.001 then
					local droopDeg = if swingS < 0.74
						then -math.sin((swingS / 0.74) * math.pi * 0.88) * (if isBehemoth then 40.0 else 48.0)
						else math.sin(((swingS - 0.74) / 0.26) * math.pi) * (if isBehemoth then 7.0 else 10.0)
					pawPitchRad = math.rad(droopDeg)
				else
					pawPitchRad += pin.GroundSlopePitchRad
				end
			end

			local flatCompWeight = 1.0 - aerialBell * 0.82
			local aRad = -(parentPitch + hRad + kRad) * flatCompWeight + pawPitchRad
			aRad = math.clamp(aRad, math.rad(-54.0), math.rad(54.0))

			local hipYawRad = 0.0
			local hipRollExtra = 0.0
			if isCrawler and moveWeight > 0.02 then
				local rowSide = if splayRad < 0 then -1.0 else 1.0
				hipYawRad = rowSide * math.sin(uLeg * TAU) * math.rad(24.0) * moveWeight
				hipRollExtra = rowSide * aerialBell * math.rad(12.0) * moveWeight
			end

			return CFrame.Angles(hRad, hipYawRad, splayRad + hipRollExtra),
				CFrame.Angles(kRad, 0, 0),
				CFrame.Angles(aRad, 0, 0)
		end

		flH, flK, flA = solveSingleLeg(
			gait.LegOffsets.FL,
			false,
			anatomy.FL,
			utOriginWorldCF,
			frontParentPitchRad,
			-splayFront,
			shiftDeg,
			-3.5 - breatheDeg,
			if pins then pins.FL else nil
		)
		frH, frK, frA = solveSingleLeg(
			gait.LegOffsets.FR,
			false,
			anatomy.FR,
			utOriginWorldCF,
			frontParentPitchRad,
			splayFront,
			-shiftDeg,
			-3.5 + breatheDeg * 0.5,
			if pins then pins.FR else nil
		)
		rlH, rlK, rlA = solveSingleLeg(
			gait.LegOffsets.RL,
			true,
			anatomy.RL,
			ltOriginWorldCF,
			rearParentPitchRad,
			-splayRear,
			-shiftDeg * 0.6,
			-3.5 - breatheDeg * 0.6,
			if pins then pins.RL else nil
		)
		rrH, rrK, rrA = solveSingleLeg(
			gait.LegOffsets.RR,
			true,
			anatomy.RR,
			ltOriginWorldCF,
			rearParentPitchRad,
			splayRear,
			shiftDeg * 0.6,
			-3.5 + breatheDeg * 0.6,
			if pins then pins.RR else nil
		)
	end

	if input.CrippledLeft then
		rlH = CFrame.Angles(math.rad(-26.0), 0, -splayRear)
		rlK = CFrame.Angles(math.rad(-18.0), 0, 0)
		rlA = CFrame.Angles(math.rad(24.0), 0, 0)
	end
	if input.CrippledRight then
		rrH = CFrame.Angles(math.rad(-26.0), 0, splayRear)
		rrK = CFrame.Angles(math.rad(-18.0), 0, 0)
		rrA = CFrame.Angles(math.rad(24.0), 0, 0)
	end

	local legAlpha = if input.WorldFootPins ~= nil and not isStationaryTele
		then 1.0
		else blendAlpha

	AnatomyAndCurves.writeLegSmoothed(joints.FL, flH, flK, flA, legAlpha)
	AnatomyAndCurves.writeLegSmoothed(joints.FR, frH, frK, frA, legAlpha)
	AnatomyAndCurves.writeLegSmoothed(joints.RL, rlH, rlK, rlA, legAlpha)
	AnatomyAndCurves.writeLegSmoothed(joints.RR, rrH, rrK, rrA, legAlpha)
end

return table.freeze(ProceduralMonsterAnim)
