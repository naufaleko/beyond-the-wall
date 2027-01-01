--!strict

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local ProceduralMonsterAnim = require(SurvivalShared:WaitForChild("ProceduralMonsterAnim"))
local MonsterAlsAnimator = require(script.Parent:WaitForChild("MonsterAlsAnimator"))
local Types = require(script.Parent.Types)
local JointSpecs = require(script.Parent.JointSpecs)

type BuiltMonsterRig = Types.BuiltMonsterRig
local ATTR = JointSpecs.ATTR
local WENDIGO_POSE_ATTR = JointSpecs.WENDIGO_POSE_ATTR
local WENDIGO_ENRAGE_ATTR = JointSpecs.WENDIGO_ENRAGE_ATTR

return function(activeRigs: { [BuiltMonsterRig]: boolean })
	local alsControllers: { [BuiltMonsterRig]: MonsterAlsAnimator.MonsterAlsController } = {}
	local lastYawByRig: { [BuiltMonsterRig]: number } = {}
	local lastYawAtByRig: { [BuiltMonsterRig]: number } = {}
	local preSimBound = false

local function dampTransform(ac: AnimationConstraint?, targetCF: CFrame, alpha: number)
	if not ac then
		return
	end
	ac.Transform = ac.Transform:Lerp(targetCF, alpha)
end

-- Dedicated 2-Legged Digitigrade & Long-Arm Procedural Animator for Bipedal Wendigo Walker V6.0
local function stepBipedalWendigoTransforms(
	rig: BuiltMonsterRig,
	dt: number,
	wendigoPose: string,
	poseElapsed: number,
	idleHabit: string,
	enraged: boolean
)
	local joints = rig.AnimJoints
	local t = rig.IdleClock
	local phase = rig.StridePhase
	local moveAlpha = math.clamp(rig.MoveSpeedStuds / math.max(1.0, rig.WalkSpeedRef), 0.0, 1.0)
	local runAlpha = math.clamp(
		(rig.MoveSpeedStuds - rig.WalkSpeedRef) / math.max(1.0, rig.RunSpeedRef - rig.WalkSpeedRef),
		0.0,
		1.0
	)
	local blendAlpha = 1.0 - math.exp(-18.0 * dt)
	local fastAlpha = 1.0 - math.exp(-26.0 * dt)

	-- 1. Base Breathing, Twitchy Wendigo Head-Cocking & 2-Legged Digitigrade Stalking Gait
	local breathRate = if enraged then 4.2 else 2.3
	local breath = math.sin(t * breathRate)
	local eerieTwitch = math.sin(t * 7.3) * math.pow(math.max(0.0, math.sin(t * 1.37)), 8.0)

	-- 2-legged weight shift: RL is at phase, RR is at phase + pi
	local phiL = phase
	local phiR = phase + math.pi
	local sinL, cosL = math.sin(phiL), math.cos(phiL)
	local sinR, cosR = math.sin(phiR), math.cos(phiR)

	-- Pelvis bob (2 steps per 2*pi cycle) + lateral hip weight shift over the planted stance foot
	local bobY = (-math.cos(phase * 2.0) * (0.11 + 0.14 * runAlpha) - 0.14 * runAlpha) * moveAlpha
		+ breath * 0.04 * (1.0 - moveAlpha * 0.5)
	local swayX = math.cos(phase) * (0.13 + 0.05 * runAlpha) * moveAlpha
	local rootPitch = rig.BodyPitchRad - (0.06 + 0.14 * runAlpha) * moveAlpha
	local rootYaw = math.sin(phase) * (0.06 + 0.04 * runAlpha) * moveAlpha
	local rootRoll = rig.BodyRollRad - math.cos(phase) * 0.05 * moveAlpha

	local waistPitch = -0.08 - 0.22 * runAlpha * moveAlpha + breath * 0.045
	local waistYaw = -math.sin(phase) * (0.16 + 0.10 * runAlpha) * moveAlpha
	local waistRoll = math.cos(phase) * 0.05 * moveAlpha

	local neckPitch = 0.06 + 0.20 * runAlpha * moveAlpha - breath * 0.04
	local neckYaw = -waistYaw * 0.65 + eerieTwitch * 0.22
	local neckRoll = math.sin(t * 1.6) * 0.07 + eerieTwitch * 0.34
	if idleHabit == "Sniff" and moveAlpha < 0.2 then
		waistPitch -= 0.24
		neckPitch -= 0.18
		neckYaw += math.sin(t * 2.8) * 0.38
		neckRoll += 0.24 * math.sin(t * 1.9)
	end

	local tailPitch = -0.10 - 0.24 * moveAlpha + math.sin(t * 2.7) * 0.08
	local tailYaw = math.sin(phase - 0.6) * 0.28 * moveAlpha + math.sin(t * 2.1) * 0.14

	-- Bipedal Digitigrade Legs (RL & RR): rx > 0 swings thigh forward (-Z), rx < 0 tucks shin up-back (+Z)
	local strideHipAmp = (0.52 + 0.30 * runAlpha) * moveAlpha
	local liftL = math.max(0.0, cosL) * moveAlpha
	local liftR = math.max(0.0, cosR) * moveAlpha
	local limpL = if rig.CrippledLeft then 0.48 else 1.0
	local limpR = if rig.CrippledRight then 0.48 else 1.0

	local rlHipCF = CFrame.Angles(sinL * strideHipAmp * limpL, 0, -0.03)
	local rlKneeCF = CFrame.Angles((-0.68 * liftL + 0.22 * math.max(0.0, sinL) * moveAlpha) * limpL, 0, 0)
	local rlAnkleCF = CFrame.Angles((0.46 * liftL - sinL * strideHipAmp * 0.52) * limpL, 0, 0)

	local rrHipCF = CFrame.Angles(sinR * strideHipAmp * limpR, 0, 0.03)
	local rrKneeCF = CFrame.Angles((-0.68 * liftR + 0.22 * math.max(0.0, sinR) * moveAlpha) * limpR, 0, 0)
	local rrAnkleCF = CFrame.Angles((0.46 * liftR - sinR * strideHipAmp * 0.52) * limpR, 0, 0)

	-- Extra-Long 7-Stud Wendigo Arms (FL & FR): counter-swing opposing the legs!
	-- FL swings forward with RR (sinR); FR swings forward with RL (sinL)
	local armSwingAmp = (0.36 + 0.34 * runAlpha) * moveAlpha
	local flArmPitch = sinR * armSwingAmp + 0.06 + breath * 0.04
	local frArmPitch = sinL * armSwingAmp + 0.06 + breath * 0.04
	if enraged then
		flArmPitch += 0.14
		frArmPitch += 0.14
	end

	local flHipCF = CFrame.Angles(flArmPitch, 0.05, -0.10 - 0.08 * runAlpha)
	local flKneeCF = CFrame.Angles(0.18 + 0.24 * math.max(0.0, sinR) * moveAlpha + 0.12 * runAlpha, 0, -0.04)
	local flAnkleCF = CFrame.Angles(-0.14 + math.sin(t * 3.1) * 0.08, 0, 0.06)

	local frHipCF = CFrame.Angles(frArmPitch, -0.05, 0.10 + 0.08 * runAlpha)
	local frKneeCF = CFrame.Angles(0.18 + 0.24 * math.max(0.0, sinL) * moveAlpha + 0.12 * runAlpha, 0, 0.04)
	local frAnkleCF = CFrame.Angles(-0.14 + math.sin(t * 3.1 + 1.4) * 0.08, 0, -0.06)

	-- 2. Skill & Attack Pose Overrides (Bipedal Combat Kit)
	local useFastLerp = false

	if wendigoPose == "RakeWindup" then
		useFastLerp = true
		local e = math.clamp(poseElapsed / 0.45, 0.0, 1.0)
		waistPitch = 0.10 * e
		waistYaw = -0.54 * e
		neckPitch = -0.10 * e
		neckYaw = 0.42 * e
		-- Left 7-stud claw arm raises high and wide out to the left ready to scythe across
		flHipCF = CFrame.Angles(1.08 * e, 0.30 * e, -0.78 * e)
		flKneeCF = CFrame.Angles(0.52 * e, 0, -0.22 * e)
		flAnkleCF = CFrame.Angles(-0.28 * e, 0, 0.18 * e)
		-- Right claw arm coils back for the 2nd hit
		frHipCF = CFrame.Angles(-0.42 * e, -0.24 * e, 0.44 * e)
		frKneeCF = CFrame.Angles(0.64 * e, 0, 0.15 * e)
	elseif wendigoPose == "RakeSlashLeft" then
		useFastLerp = true
		bobY = -0.22
		waistPitch = -0.34
		waistYaw = 0.68
		waistRoll = -0.14
		neckPitch = 0.18
		neckYaw = -0.45
		-- Violent Left Claw horizontal scythe sweep across chest!
		flHipCF = CFrame.Angles(0.74, -0.62, 0.64)
		flKneeCF = CFrame.Angles(0.18, 0, 0.12)
		flAnkleCF = CFrame.Angles(0.24, 0, 0.28)
		-- Right Claw simultaneously cocks high and wide on the right for Strike 2!
		frHipCF = CFrame.Angles(1.12, -0.32, 0.82)
		frKneeCF = CFrame.Angles(0.50, 0, 0.22)
	elseif wendigoPose == "RakeSlashRight" then
		useFastLerp = true
		bobY = -0.26
		waistPitch = -0.38
		waistYaw = -0.72
		waistRoll = 0.16
		neckPitch = 0.22
		neckYaw = 0.48
		-- Violent Right Claw cross-sweep!
		frHipCF = CFrame.Angles(0.78, 0.64, -0.66)
		frKneeCF = CFrame.Angles(0.16, 0, -0.12)
		frAnkleCF = CFrame.Angles(0.26, 0, -0.28)
		-- Left arm trails back wide
		flHipCF = CFrame.Angles(-0.48, 0.20, -0.52)
		flKneeCF = CFrame.Angles(0.35, 0, 0)
	elseif wendigoPose == "PounceCrawlWindup" then
		useFastLerp = true
		local e = math.clamp(poseElapsed / 0.65, 0.0, 1.0)
		-- Drops onto all fours like a feral beast coiling to leap!
		bobY = -1.32 * e
		rootPitch = -0.34 * e
		waistPitch = -0.58 * e
		neckPitch = 0.72 * e
		flHipCF = CFrame.Angles(0.72 * e, 0, -0.24 * e)
		flKneeCF = CFrame.Angles(0.28 * e, 0, 0)
		frHipCF = CFrame.Angles(0.72 * e, 0, 0.24 * e)
		frKneeCF = CFrame.Angles(0.28 * e, 0, 0)
		rlHipCF = CFrame.Angles(0.78 * e, 0, -0.08 * e)
		rlKneeCF = CFrame.Angles(-0.92 * e, 0, 0)
		rlAnkleCF = CFrame.Angles(0.55 * e, 0, 0)
		rrHipCF = CFrame.Angles(0.78 * e, 0, 0.08 * e)
		rrKneeCF = CFrame.Angles(-0.92 * e, 0, 0)
		rrAnkleCF = CFrame.Angles(0.55 * e, 0, 0)
	elseif wendigoPose == "PounceAirborne" then
		useFastLerp = true
		-- Mid-air predatory leap: both 7-stud arms raised high overhead ready to slam down!
		bobY = 0.15
		rootPitch = -0.18
		waistPitch = 0.14
		neckPitch = -0.22
		flHipCF = CFrame.Angles(1.62, 0.18, -0.52)
		flKneeCF = CFrame.Angles(0.36, 0, -0.12)
		flAnkleCF = CFrame.Angles(0.32, 0, 0)
		frHipCF = CFrame.Angles(1.62, -0.18, 0.52)
		frKneeCF = CFrame.Angles(0.36, 0, 0.12)
		frAnkleCF = CFrame.Angles(0.32, 0, 0)
		rlHipCF = CFrame.Angles(-0.52, 0, -0.06)
		rlKneeCF = CFrame.Angles(-0.44, 0, 0)
		rrHipCF = CFrame.Angles(-0.52, 0, 0.06)
		rrKneeCF = CFrame.Angles(-0.44, 0, 0)
	elseif wendigoPose == "PounceSlam" then
		useFastLerp = true
		-- Crashing double-claw slam into the ground!
		bobY = -0.95
		rootPitch = -0.26
		waistPitch = -0.52
		neckPitch = 0.35
		flHipCF = CFrame.Angles(0.82, -0.15, -0.18)
		flKneeCF = CFrame.Angles(0.12, 0, 0)
		frHipCF = CFrame.Angles(0.82, 0.15, 0.18)
		frKneeCF = CFrame.Angles(0.12, 0, 0)
		rlHipCF = CFrame.Angles(0.64, 0, -0.08)
		rlKneeCF = CFrame.Angles(-0.74, 0, 0)
		rrHipCF = CFrame.Angles(0.64, 0, 0.08)
		rrKneeCF = CFrame.Angles(-0.74, 0, 0)
	elseif wendigoPose == "ShriekRoar" then
		useFastLerp = true
		local vib = math.sin(t * 34.0) * 0.035
		-- Classic towering Wendigo horror shriek: chest arched out, skull & antlers thrown skyward, long arms spread wide!
		bobY = 0.22
		waistPitch = 0.36
		neckPitch = 0.64 + vib
		neckRoll = vib * 1.5
		flHipCF = CFrame.Angles(-0.32, 0.25, -0.86)
		flKneeCF = CFrame.Angles(0.34, 0, -0.18)
		flAnkleCF = CFrame.Angles(-0.35, 0, 0.22)
		frHipCF = CFrame.Angles(-0.32, -0.25, 0.86)
		frKneeCF = CFrame.Angles(0.34, 0, 0.18)
		frAnkleCF = CFrame.Angles(-0.35, 0, -0.22)
	elseif wendigoPose == "BileMortarWindup" then
		useFastLerp = true
		local e = math.clamp(poseElapsed / 0.55, 0.0, 1.0)
		local heave = math.sin(poseElapsed * 18.0) * 0.08
		bobY = -0.25 * e
		waistPitch = (0.24 + heave) * e
		neckPitch = (0.34 - heave) * e
		flHipCF = CFrame.Angles(-0.22 * e, 0, -0.48 * e)
		frHipCF = CFrame.Angles(-0.22 * e, 0, 0.48 * e)
	elseif wendigoPose == "WireLashWindup" then
		useFastLerp = true
		waistYaw = -0.52
		neckYaw = -0.58
		tailPitch = 0.48
		tailYaw = -0.78
	elseif wendigoPose == "WireLashSpin" then
		useFastLerp = true
		waistPitch = -0.20
		waistYaw = 0.82
		neckYaw = 0.44
		tailPitch = 0.22
		tailYaw = 1.05
		flHipCF = CFrame.Angles(0.35, 0, -0.62)
		frHipCF = CFrame.Angles(-0.35, 0, 0.62)
	end

	local a = if useFastLerp then fastAlpha else blendAlpha
	dampTransform(
		joints.Root,
		CFrame.new(swayX, bobY, 0) * CFrame.Angles(rootPitch, rootYaw, rootRoll),
		a
	)
	dampTransform(joints.Waist, CFrame.Angles(waistPitch, waistYaw, waistRoll), a)
	dampTransform(joints.Neck, CFrame.Angles(neckPitch, neckYaw, neckRoll), a)
	dampTransform(joints.Tail, CFrame.Angles(tailPitch, tailYaw, 0), a)

	dampTransform(joints.FL.Hip, flHipCF, a)
	dampTransform(joints.FL.Knee, flKneeCF, a)
	dampTransform(joints.FL.Ankle, flAnkleCF, a)

	dampTransform(joints.FR.Hip, frHipCF, a)
	dampTransform(joints.FR.Knee, frKneeCF, a)
	dampTransform(joints.FR.Ankle, frAnkleCF, a)

	dampTransform(joints.RL.Hip, rlHipCF, a)
	dampTransform(joints.RL.Knee, rlKneeCF, a)
	dampTransform(joints.RL.Ankle, rlAnkleCF, a)

	dampTransform(joints.RR.Hip, rrHipCF, a)
	dampTransform(joints.RR.Knee, rrKneeCF, a)
	dampTransform(joints.RR.Ankle, rrAnkleCF, a)
end

-- Centralized RunService.PreSimulation stepper for constraint-driven joint transforms.
local function ensurePreSimulationLoop()
	if preSimBound then
		return
	end
	preSimBound = true

	RunService.PreSimulation:Connect(function(dt: number)
		local safeDt = math.clamp(dt, 1 / 240, 0.1)
		local now = os.clock()
		for rig in activeRigs do
			if not rig.Model.Parent or not rig.Root.Parent then
				activeRigs[rig] = nil
				alsControllers[rig] = nil
				lastYawByRig[rig] = nil
				lastYawAtByRig[rig] = nil
				if rig.GoalAttachment.Parent then
					rig.GoalAttachment:Destroy()
				end
				continue
			end

			if rig.IsCustomTemplate or rig.PhysicsMode == "FullRagdoll" then
				local als = alsControllers[rig]
				if als and als.IsReady then
					MonsterAlsAnimator.StopAll(als)
				end
				continue
			end

			local als = alsControllers[rig]
			if not als then
				local animator = rig.Humanoid:FindFirstChildOfClass("Animator")
				if animator then
					als = MonsterAlsAnimator.Create(animator, rig.SpeciesId, rig.IsBipedal)
					alsControllers[rig] = als
					rig.Model:SetAttribute("MonsterAlsActive", als.IsReady)
				end
			end

			rig.IdleClock += safeDt
			local lookVec = rig.Root.CFrame.LookVector
			local curYaw = math.atan2(-lookVec.X, -lookVec.Z)
			local prevYaw = lastYawByRig[rig] or curYaw
			local yawDiff = ((curYaw - prevYaw + math.pi) % (math.pi * 2)) - math.pi
			lastYawByRig[rig] = curYaw
			-- Real time, because on a slow server the step passed in is shorter than the frame that turned the body
			local yawDt = math.max(now - (lastYawAtByRig[rig] or now - safeDt), 1 / 240)
			lastYawAtByRig[rig] = now
			local yawRate = math.clamp(yawDiff / yawDt, -9.0, 9.0)

			local teleAttr = rig.Model:GetAttribute(ATTR.MonsterTelegraphState)
			local teleState = if typeof(teleAttr) == "string" then teleAttr else "None"
			if teleState ~= rig.LastTelegraph then
				rig.LastTelegraph = teleState
				rig.TelegraphStartClock = now
			end
			local habitAttr = rig.Model:GetAttribute(ATTR.MonsterPatrolHabit)
			local idleHabit = if typeof(habitAttr) == "string" then habitAttr else "None"

			local rawPose = rig.Model:GetAttribute(WENDIGO_POSE_ATTR)
			local wendigoPose = if typeof(rawPose) == "string" then rawPose else "None"
			if wendigoPose ~= rig.LastWendigoPose then
				rig.LastWendigoPose = wendigoPose
				rig.WendigoPoseStartClock = now
			end
			local rawActionPose = rig.Model:GetAttribute("ActionPose")
			local actionPose = if typeof(rawActionPose) == "string" then rawActionPose else "None"

			if als and als.IsReady then
				local speedAttr = rig.Model:GetAttribute(ATTR.MonsterMoveSpeed)
				local curSpeed = if typeof(speedAttr) == "number" then speedAttr else rig.MoveSpeedStuds
				local isAlive = rig.Model:GetAttribute(ATTR.MonsterAlive) ~= false
				local rawStagUntil = rig.Model:GetAttribute(ATTR.MonsterStaggeredUntil)
				local isAttrStaggered = typeof(rawStagUntil) == "number" and rawStagUntil > Workspace:GetServerTimeNow()
				local isStaggered = rig.PhysicsMode == "Stumble"
					or rig.Model:GetAttribute("LegCollapsed") == true
					or isAttrStaggered
				MonsterAlsAnimator.Step(
					als,
					curSpeed,
					rig.WalkSpeedRef,
					rig.RunSpeedRef,
					yawRate,
					teleState,
					wendigoPose,
					actionPose,
					isStaggered,
					not isAlive
				)
				continue
			end

			if rig.IsBipedal then
				local enraged = rig.Model:GetAttribute(WENDIGO_ENRAGE_ATTR) == true
				stepBipedalWendigoTransforms(
					rig,
					safeDt,
					wendigoPose,
					math.max(0.0, now - rig.WendigoPoseStartClock),
					idleHabit,
					enraged
				)
			else
				ProceduralMonsterAnim.StepQuadrupedTransforms(rig.AnimJoints, {
					SpeciesId = rig.SpeciesId,
					Dt = safeDt,
					IdleClock = rig.IdleClock,
					StridePhase = rig.StridePhase,
					MoveSpeedStuds = rig.MoveSpeedStuds,
					WalkSpeedRef = rig.WalkSpeedRef,
					RunSpeedRef = rig.RunSpeedRef,
					TelegraphState = teleState,
					TelegraphElapsed = math.max(0.0, now - rig.TelegraphStartClock),
					BodyPitchRad = rig.BodyPitchRad,
					BodyRollRad = rig.BodyRollRad,
					CrippledLeft = rig.CrippledLeft,
					CrippledRight = rig.CrippledRight,
					IdleHabit = idleHabit,
					Deafened = rig.Model:GetAttribute("Deafened") == true,
					ActionPose = actionPose,
					LegCollapsed = rig.Model:GetAttribute("LegCollapsed") == true,
				})
			end
		end
	end)
end


	return {
		ensurePreSimulationLoop = ensurePreSimulationLoop,
	}
end
