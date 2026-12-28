--!strict
local Config = {
	enabled = true,
	speeds = {
		prone = 4.5,
		crouch = 7.2,
		walk = 9.5, -- default movement speed (calm walk)
		jog = 15.5,
		sprint = 22.0, -- hold LeftShift to sprint
		accelRate = 8.5,
	},
	stopBrake = {
		sprintMinSpeed = 12.0, -- trigger StopPlant + long braking slide above this speed
		sprintDecelRate = 5.6, -- ~0.42s coast from 22 -> 0
		walkDecelRate = 18.0, -- crisp ~0.10s settle so A-D taps never slide sideways
	},
	blend = {
		weightRate = 12.0,
		minWeight = 0.001,
		moveDeadzone = 0.6,
	},
	lean = {
		accelPitchGain = 0.0055,
		sprintExtraPitch = -0.07,
		turnBankGain = 0.038,
		slopePitchGain = 0.72,
		downhillPitchGain = 0.48,
		maxPitch = 0.30,
		maxBank = 0.18,
		smoothRate = 10.0,
	},
	slope = {
		maxSlopeAngle = 50,
		refDeg = 38,
		uphillMinScale = 0.56,
		downhillMaxScale = 1.14,
		uphillAccelRate = 6.5,
		smoothRate = 10.0,
	},
	warp = {
		maxDeg = 36,
		smoothRate = 13.0,
	},
	turnInPlace = {
		thresholdDeg = 65, -- waist + neck lead first before triggering a discrete 90-deg step turn
		stepDeg = 90,
		stepDuration = 0.50, -- matches Clips.Turn_L90 / Turn_R90 (0.52s)
		settlePause = 0.12, -- brief planted beat between steps during continuous 360 camera spin
		holdStart = 0.14, -- waist anticipates before feet leave the ground
		holdEnd = 0.82, -- feet lock firmly in place for final plant settle
	},
	cameraLock = {
		enabled = false,
		rootFollowRate = 10.0, -- smooth HRP yaw tracking while moving (enables side-step & back-step)
		smoothRate = 11.0, -- waist-up aim tracking smoothness
		maxAimYawDeg = 82, -- combined Waist + Neck horizontal look limit (covers full lead before 65-deg step)
		maxAimPitchDeg = 42, -- combined Waist + Neck vertical look limit
		waistYawShare = 0.56,
		waistPitchShare = 0.38,
		strafeSpeedScale = 0.92,
		backSpeedScale = 0.85,
	},
	pivot = {
		dotThreshold = -0.35, -- sharp reversal threshold (e.g. W -> S, A -> D, diagonal flip)
		minSpeed = 6.0,
		speedDip = 0.34, -- crisp plant weight on rapid A-D / W-S reversals to kill sideways skating
		recoverRate = 12.0,
		cooldown = 0.22,
	},
	footsteps = {
		enabled = true,
		volumeScale = 1.0,
	},
	stopPlant = {
		minPeakSpeed = 12.5,
		brakeSpeed = 2.0,
		cooldown = 0.65,
	},
	terrain = {
		enabled = true,
		maxPelvisDrop = 0,
		rayLen = 4.2,
		smoothRate = 14.0,
	},
	camera = {
		crouchOffsetY = -1.15,
		proneOffsetY = -2.15,
		smoothRate = 10.0,
	},
	proceduralGait = {
		enabled = true,
		-- 'full' = animation + FK ground IK retargeting (Mode 2)
		-- 'procedural' = pure procedural 180-deg stepping gait
		retargetMode = 'full',
		strideLeadFactor = 0.58,
		maxStrideRatio = 0.54,
		uphillStrideScale = 0.72,
		downhillStrideScale = 0.86,
		crouchStrideScale = 0.78,
		minStepDur = 0.125,
		maxStepDur = 0.24,
		baseStepLift = 0.26,
		idleStepDist = 0.36,
	},
	motionMatching = {
		enabled = true, -- searches all 18 Blender ALS clips using live FK pose + trajectory
		samplesPerClip = 16,
		searchInterval = 0.08,
		trajAccelRate = 9.0,
		transitionFade = 0.14,
		fastFade = 0.06,
		wTrajVel = 1.45,
		wFace = 35.0,
		wCrouch = 120.0,
		wFootPos = 2.8,
		wFootVel = 0.08,
		wHandPos = 0.65,
		stayBias = 26.0,
	},
}
return Config
