--!nonstrict
-- AnimData (digenerate forge_anims.py). activeStart/End, waveAt, impactAt, dst = fraksi 0..1 dari dur.
-- keys[].t = detik.
local AnimData = {}

AnimData.EASE_ON = "outgoing"
AnimData.TIMING = { blendIn = 0.105, blendInChain = 0.095, blendInSlam = 0.11, blendOut = 0.22, comboCancel = 0.68, inputBuffer = 0.35, hitstopRate = 0.08, holdIdle = 0.88, holdSprint = 0.42, holdAir = 0.22 }
AnimData.READY = {
	READY_2H = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
	READY_HEAVY = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 34, RShYaw = -30, RShRoll = 28, RElbow = 36, RWristPitch = 2, RWristRoll = -10, LShPitch = 28, LShYaw = 22, LShRoll = -28, LElbow = 48, LWristPitch = 0, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
	READY_POLE = { RootY = -0.09, RootZ = 0.02, RootPitch = -5, RootYaw = -22, RootRoll = -2, WaistPitch = -4, WaistYaw = -14, WaistRoll = 0, NeckPitch = 4, NeckYaw = 34, RShPitch = 26, RShYaw = -34, RShRoll = 22, RElbow = 50, RWristPitch = 18, RWristRoll = 0, LShPitch = 48, LShYaw = 20, LShRoll = -18, LElbow = 42, LWristPitch = 12, LWristRoll = 8, LHipPitch = 22, LHipYaw = -12, LHipRoll = -10, LKnee = -32, LAnklePitch = 14, RHipPitch = -14, RHipYaw = 14, RHipRoll = 10, RKnee = -22, RAnklePitch = 16 },
	READY_TWIN = { RootY = -0.12, RootZ = 0.02, RootPitch = -8, RootYaw = -10, RootRoll = 0, WaistPitch = -6, WaistYaw = -8, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 32, RShYaw = -24, RShRoll = 30, RElbow = 48, RWristPitch = 10, RWristRoll = -12, LShPitch = 32, LShYaw = 24, LShRoll = -30, LElbow = 48, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
}
AnimData.HOLD = {
	HOLD_GS = { WaistPitch = -4, WaistYaw = -14, NeckPitch = 2, NeckYaw = 14, RShPitch = 38, RShYaw = -28, RShRoll = 26, RElbow = 38, RWristPitch = -10, RWristRoll = -12, LShPitch = 18, LShYaw = 22, LShRoll = -22, LElbow = 44, LWristPitch = 0, LWristRoll = 8 },
	HOLD_WH = { WaistPitch = -3, WaistYaw = -16, WaistRoll = 2, NeckPitch = 2, NeckYaw = 16, RShPitch = 32, RShYaw = -34, RShRoll = 32, RElbow = 32, RWristPitch = -6, RWristRoll = -14, LShPitch = 14, LShYaw = 18, LShRoll = -24, LElbow = 42, LWristPitch = 0, LWristRoll = 8 },
	HOLD_HB = { WaistPitch = -3, WaistYaw = -18, WaistRoll = 0, NeckPitch = 2, NeckYaw = 18, RShPitch = 28, RShYaw = -34, RShRoll = 24, RElbow = 48, RWristPitch = -14, RWristRoll = -6, LShPitch = 26, LShYaw = 22, LShRoll = -22, LElbow = 44, LWristPitch = 4, LWristRoll = 10 },
	HOLD_TK = { WaistPitch = -4, WaistYaw = -6, WaistRoll = 0, NeckPitch = 3, NeckYaw = 6, RShPitch = 26, RShYaw = -26, RShRoll = 30, RElbow = 46, RWristPitch = -8, RWristRoll = -10, LShPitch = 26, LShYaw = 26, LShRoll = -30, LElbow = 46, LWristPitch = -8, LWristRoll = 10 },
}
AnimData.SPECIALS = {
	Greatsword = { slamLiftVel = 24, slamRadius = 15, slamCooldown = 2.4 },
	Warhammer = { slamLiftVel = 26, slamRadius = 19.5, slamCooldown = 2.8 },
	Halberd = { slamLiftVel = 28, slamRadius = 16.5, slamCooldown = 2.2 },
	TwinKatanas = { slamLiftVel = 30, slamRadius = 13.5, slamCooldown = 1.9 },
}
AnimData.COMBOS = {
	Greatsword = {
		"GS_1",
		"GS_2",
		"GS_3",
	},
	Warhammer = {
		"WH_1",
		"WH_2",
		"WH_3",
	},
	Halberd = {
		"HB_1",
		"HB_2",
		"HB_3",
	},
	TwinKatanas = {
		"TK_1",
		"TK_2",
		"TK_3",
	},
}
AnimData.CLIPS = {
	GS_1 = {
		dur = 0.62,
		ready = "READY_2H",
		fullBody = false,
		fullBodyWhenIdle = true,
		damage = 24,
		knockback = 28,
		upLift = 7,
		reaction = "stagger",
		activeStart = 0.28,
		activeEnd = 0.58,
		waveAt = 0.36,
		lunge = 18,
		hitstop = 0.05,
		shake = 0.42,
		wavePitch = -18,
		waveRoll = -32,
		waveRadius = 6.4,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
			{
				t = 0.16,
				ease = "snap",
				pose = { RootY = -0.18, RootZ = 0.12, RootPitch = 8, RootYaw = -58, RootRoll = -2, WaistPitch = 8, WaistYaw = -38, WaistRoll = -2, NeckPitch = 4, NeckYaw = 78, RShPitch = 118, RShYaw = -58, RShRoll = 38, RElbow = 42, RWristPitch = -18, RWristRoll = -8, LShPitch = 98, LShYaw = 52, LShRoll = -30, LElbow = 56, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -36, LAnklePitch = 12, RHipPitch = -24, RHipYaw = 12, RHipRoll = 10, RKnee = -30, RAnklePitch = 14 },
			},
			{
				t = 0.28,
				ease = "out",
				pose = { RootY = -0.26, RootZ = -0.3, RootPitch = -18, RootYaw = 48, RootRoll = -2, WaistPitch = -16, WaistYaw = 34, WaistRoll = -2, NeckPitch = 12, NeckYaw = -62, RShPitch = 46, RShYaw = 44, RShRoll = 22, RElbow = 16, RWristPitch = 36, RWristRoll = -8, LShPitch = 42, LShYaw = 52, LShRoll = -14, LElbow = 28, LWristPitch = 4, LWristRoll = 10, LHipPitch = 44, LHipYaw = -10, LHipRoll = -10, LKnee = -56, LAnklePitch = 12, RHipPitch = -32, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
			{
				t = 0.42,
				ease = "smooth",
				pose = { RootY = -0.22, RootZ = -0.24, RootPitch = -14, RootYaw = 56, RootRoll = -2, WaistPitch = -12, WaistYaw = 40, WaistRoll = -2, NeckPitch = 10, NeckYaw = -72, RShPitch = 30, RShYaw = 62, RShRoll = 18, RElbow = 22, RWristPitch = 26, RWristRoll = -8, LShPitch = 26, LShYaw = 66, LShRoll = -18, LElbow = 36, LWristPitch = 4, LWristRoll = 10, LHipPitch = 38, LHipYaw = -10, LHipRoll = -10, LKnee = -48, LAnklePitch = 12, RHipPitch = -26, RHipYaw = 12, RHipRoll = 10, RKnee = -18, RAnklePitch = 14 },
			},
			{
				t = 0.62,
				ease = "smooth",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
		},
	},
	GS_2 = {
		dur = 0.64,
		ready = "READY_2H",
		fullBody = false,
		fullBodyWhenIdle = true,
		damage = 26,
		knockback = 32,
		upLift = 9,
		reaction = "stagger",
		activeStart = 0.26,
		activeEnd = 0.58,
		waveAt = 0.35,
		lunge = 20,
		hitstop = 0.055,
		shake = 0.48,
		wavePitch = 12,
		waveRoll = 36,
		waveRadius = 6.8,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = 44, RootRoll = -2, WaistPitch = -5, WaistYaw = 30, WaistRoll = -2, NeckPitch = 4, NeckYaw = -58, RShPitch = 36, RShYaw = 56, RShRoll = 24, RElbow = 26, RWristPitch = 6, RWristRoll = -8, LShPitch = 34, LShYaw = 60, LShRoll = -26, LElbow = 34, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
			{
				t = 0.16,
				ease = "snap",
				pose = { RootY = -0.24, RootZ = 0.06, RootPitch = -6, RootYaw = 66, RootRoll = -2, WaistPitch = -8, WaistYaw = 42, WaistRoll = -2, NeckPitch = 4, NeckYaw = -84, RShPitch = 18, RShYaw = 72, RShRoll = 12, RElbow = 36, RWristPitch = 28, RWristRoll = -8, LShPitch = 22, LShYaw = 70, LShRoll = -16, LElbow = 42, LWristPitch = 4, LWristRoll = 10, LHipPitch = 34, LHipYaw = -10, LHipRoll = -10, LKnee = -48, LAnklePitch = 12, RHipPitch = -24, RHipYaw = 12, RHipRoll = 10, RKnee = -24, RAnklePitch = 14 },
			},
			{
				t = 0.29,
				ease = "out",
				pose = { RootY = -0.16, RootZ = -0.28, RootPitch = 10, RootYaw = -54, RootRoll = -2, WaistPitch = 8, WaistYaw = -38, WaistRoll = -2, NeckPitch = -4, NeckYaw = 70, RShPitch = 112, RShYaw = -42, RShRoll = 44, RElbow = 16, RWristPitch = -20, RWristRoll = -8, LShPitch = 102, LShYaw = 36, LShRoll = -28, LElbow = 28, LWristPitch = 4, LWristRoll = 10, LHipPitch = 26, LHipYaw = -10, LHipRoll = -10, LKnee = -34, LAnklePitch = 12, RHipPitch = 28, RHipYaw = 12, RHipRoll = 10, RKnee = -38, RAnklePitch = 14 },
			},
			{
				t = 0.44,
				ease = "smooth",
				pose = { RootY = -0.14, RootZ = -0.2, RootPitch = 6, RootYaw = -62, RootRoll = -2, WaistPitch = 6, WaistYaw = -44, WaistRoll = -2, NeckPitch = 4, NeckYaw = 80, RShPitch = 122, RShYaw = -54, RShRoll = 48, RElbow = 24, RWristPitch = -28, RWristRoll = -8, LShPitch = 112, LShYaw = 44, LShRoll = -30, LElbow = 34, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -28, LAnklePitch = 12, RHipPitch = 22, RHipYaw = 12, RHipRoll = 10, RKnee = -32, RAnklePitch = 14 },
			},
			{
				t = 0.64,
				ease = "smooth",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
		},
	},
	GS_3 = {
		dur = 0.78,
		ready = "READY_2H",
		fullBody = true,
		fullBodyWhenIdle = true,
		damage = 38,
		knockback = 50,
		upLift = 16,
		reaction = "ragdoll",
		activeStart = 0.36,
		activeEnd = 0.62,
		waveAt = 0.44,
		lunge = 24,
		hitstop = 0.075,
		shake = 0.72,
		wavePitch = -8,
		waveRoll = -86,
		waveRadius = 7.4,
		groundSlam = 0.76,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
			{
				t = 0.22,
				ease = "in",
				pose = { RootY = 0.14, RootZ = 0.12, RootPitch = 18, RootYaw = -8, RootRoll = -2, WaistPitch = 22, WaistYaw = -6, WaistRoll = -2, NeckPitch = -16, NeckYaw = 10, RShPitch = 162, RShYaw = -16, RShRoll = 14, RElbow = 28, RWristPitch = -30, RWristRoll = -8, LShPitch = 158, LShYaw = 16, LShRoll = -14, LElbow = 28, LWristPitch = -28, LWristRoll = 10, LHipPitch = 24, LHipYaw = -10, LHipRoll = -10, LKnee = -42, LAnklePitch = 12, RHipPitch = -22, RHipYaw = 12, RHipRoll = 10, RKnee = -40, RAnklePitch = 14 },
			},
			{
				t = 0.38,
				ease = "out",
				pose = { RootY = -0.62, RootZ = -0.38, RootPitch = -32, RootYaw = 14, RootRoll = -2, WaistPitch = -28, WaistYaw = 10, WaistRoll = -2, NeckPitch = 28, NeckYaw = -18, RShPitch = 28, RShYaw = 10, RShRoll = 12, RElbow = 16, RWristPitch = 48, RWristRoll = -8, LShPitch = 32, LShYaw = -10, LShRoll = -12, LElbow = 20, LWristPitch = 44, LWristRoll = 10, LHipPitch = 62, LHipYaw = -10, LHipRoll = -10, LKnee = -86, LAnklePitch = 28, RHipPitch = -34, RHipYaw = 12, RHipRoll = 10, RKnee = -64, RAnklePitch = 30 },
			},
			{
				t = 0.56,
				ease = "smooth",
				pose = { RootY = -0.56, RootZ = -0.32, RootPitch = -26, RootYaw = 12, RootRoll = -2, WaistPitch = -22, WaistYaw = 8, WaistRoll = -2, NeckPitch = 22, NeckYaw = -14, RShPitch = 26, RShYaw = 8, RShRoll = 12, RElbow = 20, RWristPitch = 42, RWristRoll = -8, LShPitch = 30, LShYaw = -8, LShRoll = -12, LElbow = 24, LWristPitch = 38, LWristRoll = 10, LHipPitch = 56, LHipYaw = -10, LHipRoll = -10, LKnee = -78, LAnklePitch = 12, RHipPitch = -28, RHipYaw = 12, RHipRoll = 10, RKnee = -56, RAnklePitch = 14 },
			},
			{
				t = 0.78,
				ease = "smooth",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
		},
	},
	WH_1 = {
		dur = 0.72,
		ready = "READY_HEAVY",
		fullBody = false,
		fullBodyWhenIdle = true,
		damage = 30,
		knockback = 44,
		upLift = 11,
		reaction = "stagger",
		activeStart = 0.3,
		activeEnd = 0.62,
		waveAt = 0.4,
		lunge = 16,
		hitstop = 0.065,
		shake = 0.58,
		wavePitch = -10,
		waveRoll = -14,
		waveRadius = 5.9,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 34, RShYaw = -30, RShRoll = 28, RElbow = 36, RWristPitch = 2, RWristRoll = -10, LShPitch = 28, LShYaw = 22, LShRoll = -28, LElbow = 48, LWristPitch = 0, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
			{
				t = 0.22,
				ease = "snap",
				pose = { RootY = -0.22, RootZ = 0.18, RootPitch = 10, RootYaw = -72, RootRoll = -2, WaistPitch = 8, WaistYaw = -44, WaistRoll = -2, NeckPitch = 4, NeckYaw = 90, RShPitch = 76, RShYaw = -68, RShRoll = 56, RElbow = 36, RWristPitch = -16, RWristRoll = -10, LShPitch = 72, LShYaw = 52, LShRoll = -32, LElbow = 46, LWristPitch = 0, LWristRoll = 10, LHipPitch = 26, LHipYaw = -10, LHipRoll = -10, LKnee = -44, LAnklePitch = 12, RHipPitch = -28, RHipYaw = 12, RHipRoll = 10, RKnee = -36, RAnklePitch = 14 },
			},
			{
				t = 0.36,
				ease = "out",
				pose = { RootY = -0.34, RootZ = -0.36, RootPitch = -20, RootYaw = 58, RootRoll = -2, WaistPitch = -18, WaistYaw = 42, WaistRoll = -2, NeckPitch = 16, NeckYaw = -74, RShPitch = 62, RShYaw = 52, RShRoll = 28, RElbow = 14, RWristPitch = 38, RWristRoll = -10, LShPitch = 58, LShYaw = 56, LShRoll = -16, LElbow = 22, LWristPitch = 0, LWristRoll = 10, LHipPitch = 50, LHipYaw = -10, LHipRoll = -10, LKnee = -68, LAnklePitch = 12, RHipPitch = -36, RHipYaw = 12, RHipRoll = 10, RKnee = -24, RAnklePitch = 14 },
			},
			{
				t = 0.52,
				ease = "smooth",
				pose = { RootY = -0.28, RootZ = -0.3, RootPitch = -16, RootYaw = 66, RootRoll = -2, WaistPitch = -14, WaistYaw = 48, WaistRoll = -2, NeckPitch = 4, NeckYaw = -82, RShPitch = 48, RShYaw = 68, RShRoll = 20, RElbow = 18, RWristPitch = 30, RWristRoll = -10, LShPitch = 44, LShYaw = 70, LShRoll = -18, LElbow = 28, LWristPitch = 0, LWristRoll = 10, LHipPitch = 44, LHipYaw = -10, LHipRoll = -10, LKnee = -58, LAnklePitch = 12, RHipPitch = -30, RHipYaw = 12, RHipRoll = 10, RKnee = -22, RAnklePitch = 14 },
			},
			{
				t = 0.72,
				ease = "smooth",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 34, RShYaw = -30, RShRoll = 28, RElbow = 36, RWristPitch = 2, RWristRoll = -10, LShPitch = 28, LShYaw = 22, LShRoll = -28, LElbow = 48, LWristPitch = 0, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
		},
	},
	WH_2 = {
		dur = 0.74,
		ready = "READY_HEAVY",
		fullBody = false,
		fullBodyWhenIdle = true,
		damage = 34,
		knockback = 50,
		upLift = 14,
		reaction = "ragdoll",
		activeStart = 0.28,
		activeEnd = 0.6,
		waveAt = 0.39,
		lunge = 18,
		hitstop = 0.07,
		shake = 0.65,
		wavePitch = 8,
		waveRoll = 26,
		waveRadius = 6.2,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = 52, RootRoll = -2, WaistPitch = -5, WaistYaw = 34, WaistRoll = -2, NeckPitch = 4, NeckYaw = -66, RShPitch = 48, RShYaw = 64, RShRoll = 28, RElbow = 36, RWristPitch = 2, RWristRoll = -10, LShPitch = 44, LShYaw = 66, LShRoll = -28, LElbow = 48, LWristPitch = 0, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
			{
				t = 0.2,
				ease = "snap",
				pose = { RootY = -0.3, RootZ = 0.14, RootPitch = -14, RootYaw = 74, RootRoll = -2, WaistPitch = -16, WaistYaw = 48, WaistRoll = -2, NeckPitch = 4, NeckYaw = -90, RShPitch = 26, RShYaw = 76, RShRoll = 20, RElbow = 28, RWristPitch = 22, RWristRoll = -10, LShPitch = 30, LShYaw = 74, LShRoll = -18, LElbow = 36, LWristPitch = 0, LWristRoll = 10, LHipPitch = 40, LHipYaw = -10, LHipRoll = -10, LKnee = -56, LAnklePitch = 12, RHipPitch = -30, RHipYaw = 12, RHipRoll = 10, RKnee = -28, RAnklePitch = 14 },
			},
			{
				t = 0.35,
				ease = "out",
				pose = { RootY = -0.22, RootZ = -0.34, RootPitch = 12, RootYaw = -64, RootRoll = -2, WaistPitch = 10, WaistYaw = -46, WaistRoll = -2, NeckPitch = 4, NeckYaw = 80, RShPitch = 126, RShYaw = -48, RShRoll = 48, RElbow = 12, RWristPitch = -26, RWristRoll = -10, LShPitch = 116, LShYaw = 38, LShRoll = -28, LElbow = 22, LWristPitch = 0, LWristRoll = 10, LHipPitch = 30, LHipYaw = -10, LHipRoll = -10, LKnee = -40, LAnklePitch = 12, RHipPitch = 38, RHipYaw = 12, RHipRoll = 10, RKnee = -50, RAnklePitch = 14 },
			},
			{
				t = 0.52,
				ease = "smooth",
				pose = { RootY = -0.18, RootZ = -0.24, RootPitch = 6, RootYaw = -72, RootRoll = -2, WaistPitch = 4, WaistYaw = -50, WaistRoll = -2, NeckPitch = 4, NeckYaw = 86, RShPitch = 132, RShYaw = -58, RShRoll = 52, RElbow = 22, RWristPitch = -32, RWristRoll = -10, LShPitch = 122, LShYaw = 46, LShRoll = -30, LElbow = 30, LWristPitch = 0, LWristRoll = 10, LHipPitch = 26, LHipYaw = -10, LHipRoll = -10, LKnee = -36, LAnklePitch = 12, RHipPitch = 28, RHipYaw = 12, RHipRoll = 10, RKnee = -38, RAnklePitch = 14 },
			},
			{
				t = 0.74,
				ease = "smooth",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 34, RShYaw = -30, RShRoll = 28, RElbow = 36, RWristPitch = 2, RWristRoll = -10, LShPitch = 28, LShYaw = 22, LShRoll = -28, LElbow = 48, LWristPitch = 0, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
		},
	},
	WH_3 = {
		dur = 0.9,
		ready = "READY_HEAVY",
		fullBody = true,
		fullBodyWhenIdle = true,
		damage = 52,
		knockback = 68,
		upLift = 20,
		reaction = "ragdoll",
		activeStart = 0.38,
		activeEnd = 0.66,
		waveAt = 0.48,
		lunge = 22,
		hitstop = 0.085,
		shake = 0.92,
		wavePitch = 0,
		waveRoll = -90,
		waveRadius = 6.8,
		groundSlam = 0.96,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 34, RShYaw = -30, RShRoll = 28, RElbow = 36, RWristPitch = 2, RWristRoll = -10, LShPitch = 28, LShYaw = 22, LShRoll = -28, LElbow = 48, LWristPitch = 0, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
			{
				t = 0.28,
				ease = "in",
				pose = { RootY = 0.22, RootZ = 0.18, RootPitch = 26, RootYaw = -10, RootRoll = -2, WaistPitch = 30, WaistYaw = -6, WaistRoll = -2, NeckPitch = -22, NeckYaw = 12, RShPitch = 172, RShYaw = -14, RShRoll = 10, RElbow = 24, RWristPitch = -36, RWristRoll = -10, LShPitch = 168, LShYaw = 14, LShRoll = -10, LElbow = 24, LWristPitch = -34, LWristRoll = 10, LHipPitch = 28, LHipYaw = -10, LHipRoll = -10, LKnee = -48, LAnklePitch = 12, RHipPitch = -26, RHipYaw = 12, RHipRoll = 10, RKnee = -46, RAnklePitch = 14 },
			},
			{
				t = 0.46,
				ease = "out",
				pose = { RootY = -0.78, RootZ = -0.46, RootPitch = -38, RootYaw = 10, RootRoll = -2, WaistPitch = -34, WaistYaw = 8, WaistRoll = -2, NeckPitch = 34, NeckYaw = -12, RShPitch = 18, RShYaw = 8, RShRoll = 10, RElbow = 14, RWristPitch = 54, RWristRoll = -10, LShPitch = 22, LShYaw = -8, LShRoll = -10, LElbow = 18, LWristPitch = 50, LWristRoll = 10, LHipPitch = 74, LHipYaw = -10, LHipRoll = -10, LKnee = -102, LAnklePitch = 32, RHipPitch = -42, RHipYaw = 12, RHipRoll = 10, RKnee = -78, RAnklePitch = 34 },
			},
			{
				t = 0.68,
				ease = "smooth",
				pose = { RootY = -0.7, RootZ = -0.38, RootPitch = -32, RootYaw = 8, RootRoll = -2, WaistPitch = -28, WaistYaw = 6, WaistRoll = -2, NeckPitch = 28, NeckYaw = -10, RShPitch = 18, RShYaw = 6, RShRoll = 10, RElbow = 18, RWristPitch = 48, RWristRoll = -10, LShPitch = 22, LShYaw = -6, LShRoll = -10, LElbow = 22, LWristPitch = 44, LWristRoll = 10, LHipPitch = 68, LHipYaw = -10, LHipRoll = -10, LKnee = -94, LAnklePitch = 12, RHipPitch = -36, RHipYaw = 12, RHipRoll = 10, RKnee = -70, RAnklePitch = 14 },
			},
			{
				t = 0.9,
				ease = "smooth",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 34, RShYaw = -30, RShRoll = 28, RElbow = 36, RWristPitch = 2, RWristRoll = -10, LShPitch = 28, LShYaw = 22, LShRoll = -28, LElbow = 48, LWristPitch = 0, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
		},
	},
	HB_1 = {
		dur = 0.56,
		ready = "READY_POLE",
		fullBody = false,
		fullBodyWhenIdle = true,
		damage = 22,
		knockback = 30,
		upLift = 8,
		reaction = "stagger",
		activeStart = 0.26,
		activeEnd = 0.6,
		waveAt = 0.36,
		lunge = 28,
		hitstop = 0.045,
		shake = 0.38,
		isThrust = true,
		waveRadius = 5.6,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.09, RootZ = 0.02, RootPitch = -5, RootYaw = -22, RootRoll = -2, WaistPitch = -4, WaistYaw = -14, WaistRoll = 0, NeckPitch = 4, NeckYaw = 34, RShPitch = 26, RShYaw = -34, RShRoll = 22, RElbow = 50, RWristPitch = 18, RWristRoll = 0, LShPitch = 48, LShYaw = 20, LShRoll = -18, LElbow = 42, LWristPitch = 12, LWristRoll = 8, LHipPitch = 22, LHipYaw = -12, LHipRoll = -10, LKnee = -32, LAnklePitch = 14, RHipPitch = -14, RHipYaw = 14, RHipRoll = 10, RKnee = -22, RAnklePitch = 16 },
			},
			{
				t = 0.14,
				ease = "snap",
				pose = { RootY = -0.16, RootZ = 0.2, RootPitch = -4, RootYaw = -46, RootRoll = -2, WaistPitch = -6, WaistYaw = -28, WaistRoll = 0, NeckPitch = 4, NeckYaw = 68, RShPitch = 22, RShYaw = -58, RShRoll = 26, RElbow = 84, RWristPitch = 36, RWristRoll = 0, LShPitch = 44, LShYaw = 38, LShRoll = -18, LElbow = 52, LWristPitch = 12, LWristRoll = 8, LHipPitch = 20, LHipYaw = -12, LHipRoll = -10, LKnee = -34, LAnklePitch = 14, RHipPitch = -24, RHipYaw = 14, RHipRoll = 10, RKnee = -34, RAnklePitch = 16 },
			},
			{
				t = 0.26,
				ease = "out",
				pose = { RootY = -0.28, RootZ = -0.42, RootPitch = -24, RootYaw = 28, RootRoll = -2, WaistPitch = -22, WaistYaw = 22, WaistRoll = 0, NeckPitch = 16, NeckYaw = -44, RShPitch = 92, RShYaw = -8, RShRoll = 8, RElbow = 10, RWristPitch = 48, RWristRoll = 0, LShPitch = 76, LShYaw = 28, LShRoll = -16, LElbow = 36, LWristPitch = 28, LWristRoll = 8, LHipPitch = 52, LHipYaw = -12, LHipRoll = -10, LKnee = -68, LAnklePitch = 14, RHipPitch = -42, RHipYaw = 14, RHipRoll = 10, RKnee = -18, RAnklePitch = 16 },
			},
			{
				t = 0.39,
				ease = "smooth",
				pose = { RootY = -0.24, RootZ = -0.34, RootPitch = -18, RootYaw = 24, RootRoll = -2, WaistPitch = -16, WaistYaw = 18, WaistRoll = 0, NeckPitch = 4, NeckYaw = -38, RShPitch = 86, RShYaw = -10, RShRoll = 10, RElbow = 16, RWristPitch = 42, RWristRoll = 0, LShPitch = 70, LShYaw = 24, LShRoll = -14, LElbow = 40, LWristPitch = 12, LWristRoll = 8, LHipPitch = 44, LHipYaw = -12, LHipRoll = -10, LKnee = -58, LAnklePitch = 14, RHipPitch = -34, RHipYaw = 14, RHipRoll = 10, RKnee = -18, RAnklePitch = 16 },
			},
			{
				t = 0.56,
				ease = "smooth",
				pose = { RootY = -0.09, RootZ = 0.02, RootPitch = -5, RootYaw = -22, RootRoll = -2, WaistPitch = -4, WaistYaw = -14, WaistRoll = 0, NeckPitch = 4, NeckYaw = 34, RShPitch = 26, RShYaw = -34, RShRoll = 22, RElbow = 50, RWristPitch = 18, RWristRoll = 0, LShPitch = 48, LShYaw = 20, LShRoll = -18, LElbow = 42, LWristPitch = 12, LWristRoll = 8, LHipPitch = 22, LHipYaw = -12, LHipRoll = -10, LKnee = -32, LAnklePitch = 14, RHipPitch = -14, RHipYaw = 14, RHipRoll = 10, RKnee = -22, RAnklePitch = 16 },
			},
		},
	},
	HB_2 = {
		dur = 0.62,
		ready = "READY_POLE",
		fullBody = false,
		fullBodyWhenIdle = true,
		damage = 24,
		knockback = 34,
		upLift = 9,
		reaction = "stagger",
		activeStart = 0.26,
		activeEnd = 0.6,
		waveAt = 0.38,
		lunge = 18,
		hitstop = 0.05,
		shake = 0.44,
		wavePitch = -6,
		waveRoll = -10,
		waveRadius = 8,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.09, RootZ = 0.02, RootPitch = -5, RootYaw = -22, RootRoll = -2, WaistPitch = -4, WaistYaw = -14, WaistRoll = 0, NeckPitch = 4, NeckYaw = 34, RShPitch = 26, RShYaw = -34, RShRoll = 22, RElbow = 50, RWristPitch = 18, RWristRoll = 0, LShPitch = 48, LShYaw = 20, LShRoll = -18, LElbow = 42, LWristPitch = 12, LWristRoll = 8, LHipPitch = 22, LHipYaw = -12, LHipRoll = -10, LKnee = -32, LAnklePitch = 14, RHipPitch = -14, RHipYaw = 14, RHipRoll = 10, RKnee = -22, RAnklePitch = 16 },
			},
			{
				t = 0.16,
				ease = "snap",
				pose = { RootY = -0.2, RootZ = 0.1, RootPitch = -8, RootYaw = 56, RootRoll = -2, WaistPitch = -8, WaistYaw = 38, WaistRoll = 0, NeckPitch = 4, NeckYaw = -78, RShPitch = 54, RShYaw = 52, RShRoll = 18, RElbow = 28, RWristPitch = 22, RWristRoll = 0, LShPitch = 48, LShYaw = 56, LShRoll = -22, LElbow = 34, LWristPitch = 12, LWristRoll = 8, LHipPitch = 32, LHipYaw = -12, LHipRoll = -10, LKnee = -46, LAnklePitch = 14, RHipPitch = -20, RHipYaw = 14, RHipRoll = 10, RKnee = -28, RAnklePitch = 16 },
			},
			{
				t = 0.3,
				ease = "out",
				pose = { RootY = -0.22, RootZ = -0.26, RootPitch = -14, RootYaw = -62, RootRoll = -2, WaistPitch = -12, WaistYaw = -44, WaistRoll = 0, NeckPitch = 4, NeckYaw = 82, RShPitch = 68, RShYaw = -64, RShRoll = 48, RElbow = 14, RWristPitch = 18, RWristRoll = 0, LShPitch = 56, LShYaw = 22, LShRoll = -30, LElbow = 28, LWristPitch = 12, LWristRoll = 8, LHipPitch = 36, LHipYaw = -12, LHipRoll = -10, LKnee = -50, LAnklePitch = 14, RHipPitch = 26, RHipYaw = 14, RHipRoll = 10, RKnee = -36, RAnklePitch = 16 },
			},
			{
				t = 0.45,
				ease = "smooth",
				pose = { RootY = -0.18, RootZ = -0.18, RootPitch = -10, RootYaw = -68, RootRoll = -2, WaistPitch = -10, WaistYaw = -48, WaistRoll = 0, NeckPitch = 4, NeckYaw = 86, RShPitch = 62, RShYaw = -70, RShRoll = 52, RElbow = 22, RWristPitch = 12, RWristRoll = 0, LShPitch = 50, LShYaw = 28, LShRoll = -32, LElbow = 34, LWristPitch = 12, LWristRoll = 8, LHipPitch = 28, LHipYaw = -12, LHipRoll = -10, LKnee = -40, LAnklePitch = 14, RHipPitch = 20, RHipYaw = 14, RHipRoll = 10, RKnee = -30, RAnklePitch = 16 },
			},
			{
				t = 0.62,
				ease = "smooth",
				pose = { RootY = -0.09, RootZ = 0.02, RootPitch = -5, RootYaw = -22, RootRoll = -2, WaistPitch = -4, WaistYaw = -14, WaistRoll = 0, NeckPitch = 4, NeckYaw = 34, RShPitch = 26, RShYaw = -34, RShRoll = 22, RElbow = 50, RWristPitch = 18, RWristRoll = 0, LShPitch = 48, LShYaw = 20, LShRoll = -18, LElbow = 42, LWristPitch = 12, LWristRoll = 8, LHipPitch = 22, LHipYaw = -12, LHipRoll = -10, LKnee = -32, LAnklePitch = 14, RHipPitch = -14, RHipYaw = 14, RHipRoll = 10, RKnee = -22, RAnklePitch = 16 },
			},
		},
	},
	HB_3 = {
		dur = 0.76,
		ready = "READY_POLE",
		fullBody = true,
		fullBodyWhenIdle = true,
		damage = 36,
		knockback = 48,
		upLift = 15,
		reaction = "ragdoll",
		activeStart = 0.32,
		activeEnd = 0.64,
		waveAt = 0.42,
		lunge = 26,
		hitstop = 0.065,
		shake = 0.64,
		wavePitch = 14,
		waveRoll = 28,
		waveRadius = 8.6,
		groundSlam = 0.66,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.09, RootZ = 0.02, RootPitch = -5, RootYaw = -22, RootRoll = -2, WaistPitch = -4, WaistYaw = -14, WaistRoll = 0, NeckPitch = 4, NeckYaw = 34, RShPitch = 26, RShYaw = -34, RShRoll = 22, RElbow = 50, RWristPitch = 18, RWristRoll = 0, LShPitch = 48, LShYaw = 20, LShRoll = -18, LElbow = 42, LWristPitch = 12, LWristRoll = 8, LHipPitch = 22, LHipYaw = -12, LHipRoll = -10, LKnee = -32, LAnklePitch = 14, RHipPitch = -14, RHipYaw = 14, RHipRoll = 10, RKnee = -22, RAnklePitch = 16 },
			},
			{
				t = 0.2,
				ease = "in",
				pose = { RootY = 0.16, RootZ = 0.1, RootPitch = 16, RootYaw = -42, RootRoll = -2, WaistPitch = 18, WaistYaw = -32, WaistRoll = 0, NeckPitch = 4, NeckYaw = 60, RShPitch = 156, RShYaw = -28, RShRoll = 26, RElbow = 24, RWristPitch = -26, RWristRoll = 0, LShPitch = 148, LShYaw = 28, LShRoll = -22, LElbow = 28, LWristPitch = 12, LWristRoll = 8, LHipPitch = 26, LHipYaw = -12, LHipRoll = -10, LKnee = -44, LAnklePitch = 14, RHipPitch = -22, RHipYaw = 14, RHipRoll = 10, RKnee = -42, RAnklePitch = 16 },
			},
			{
				t = 0.36,
				ease = "out",
				pose = { RootY = -0.52, RootZ = -0.42, RootPitch = -30, RootYaw = 32, RootRoll = -2, WaistPitch = -26, WaistYaw = 26, WaistRoll = 0, NeckPitch = 22, NeckYaw = -46, RShPitch = 38, RShYaw = 36, RShRoll = 18, RElbow = 16, RWristPitch = 44, RWristRoll = 0, LShPitch = 34, LShYaw = 32, LShRoll = -14, LElbow = 22, LWristPitch = 12, LWristRoll = 8, LHipPitch = 58, LHipYaw = -12, LHipRoll = -10, LKnee = -82, LAnklePitch = 14, RHipPitch = -36, RHipYaw = 14, RHipRoll = 10, RKnee = -56, RAnklePitch = 16 },
			},
			{
				t = 0.54,
				ease = "smooth",
				pose = { RootY = -0.46, RootZ = -0.34, RootPitch = -24, RootYaw = 28, RootRoll = -2, WaistPitch = -20, WaistYaw = 22, WaistRoll = 0, NeckPitch = 4, NeckYaw = -40, RShPitch = 34, RShYaw = 34, RShRoll = 18, RElbow = 20, RWristPitch = 38, RWristRoll = 0, LShPitch = 30, LShYaw = 28, LShRoll = -14, LElbow = 26, LWristPitch = 12, LWristRoll = 8, LHipPitch = 50, LHipYaw = -12, LHipRoll = -10, LKnee = -74, LAnklePitch = 14, RHipPitch = -30, RHipYaw = 14, RHipRoll = 10, RKnee = -48, RAnklePitch = 16 },
			},
			{
				t = 0.76,
				ease = "smooth",
				pose = { RootY = -0.09, RootZ = 0.02, RootPitch = -5, RootYaw = -22, RootRoll = -2, WaistPitch = -4, WaistYaw = -14, WaistRoll = 0, NeckPitch = 4, NeckYaw = 34, RShPitch = 26, RShYaw = -34, RShRoll = 22, RElbow = 50, RWristPitch = 18, RWristRoll = 0, LShPitch = 48, LShYaw = 20, LShRoll = -18, LElbow = 42, LWristPitch = 12, LWristRoll = 8, LHipPitch = 22, LHipYaw = -12, LHipRoll = -10, LKnee = -32, LAnklePitch = 14, RHipPitch = -14, RHipYaw = 14, RHipRoll = 10, RKnee = -22, RAnklePitch = 16 },
			},
		},
	},
	TK_1 = {
		dur = 0.44,
		ready = "READY_TWIN",
		fullBody = false,
		fullBodyWhenIdle = true,
		damage = 18,
		knockback = 22,
		upLift = 6,
		reaction = "stagger",
		activeStart = 0.24,
		activeEnd = 0.62,
		waveAt = 0.36,
		lunge = 24,
		hitstop = 0.038,
		shake = 0.32,
		dualWave = true,
		wavePitch = -14,
		waveRoll = -38,
		waveRadius = 5.2,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.12, RootZ = 0.02, RootPitch = -8, RootYaw = -10, RootRoll = 0, WaistPitch = -6, WaistYaw = -8, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 32, RShYaw = -24, RShRoll = 30, RElbow = 48, RWristPitch = 10, RWristRoll = -12, LShPitch = 32, LShYaw = 24, LShRoll = -30, LElbow = 48, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
			},
			{
				t = 0.11,
				ease = "snap",
				pose = { RootY = -0.22, RootZ = 0.06, RootPitch = 4, RootYaw = -8, RootRoll = 0, WaistPitch = 4, WaistYaw = -6, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 76, RShYaw = -68, RShRoll = 58, RElbow = 48, RWristPitch = -14, RWristRoll = -12, LShPitch = 76, LShYaw = 68, LShRoll = -58, LElbow = 48, LWristPitch = -14, LWristRoll = 12, LHipPitch = 30, LHipYaw = -10, LHipRoll = -12, LKnee = -44, LAnklePitch = 16, RHipPitch = -18, RHipYaw = 14, RHipRoll = 12, RKnee = -30, RAnklePitch = 18 },
			},
			{
				t = 0.22,
				ease = "out",
				pose = { RootY = -0.28, RootZ = -0.32, RootPitch = -22, RootYaw = 12, RootRoll = 0, WaistPitch = -20, WaistYaw = 8, WaistRoll = 0, NeckPitch = 16, NeckYaw = -16, RShPitch = 62, RShYaw = 52, RShRoll = 22, RElbow = 24, RWristPitch = 32, RWristRoll = -12, LShPitch = 58, LShYaw = -54, LShRoll = -22, LElbow = 24, LWristPitch = 32, LWristRoll = 12, LHipPitch = 48, LHipYaw = -10, LHipRoll = -12, LKnee = -66, LAnklePitch = 16, RHipPitch = -32, RHipYaw = 14, RHipRoll = 12, RKnee = -20, RAnklePitch = 18 },
			},
			{
				t = 0.32,
				ease = "smooth",
				pose = { RootY = -0.24, RootZ = -0.24, RootPitch = -16, RootYaw = 10, RootRoll = 0, WaistPitch = -14, WaistYaw = 6, WaistRoll = 0, NeckPitch = 14, NeckYaw = 16, RShPitch = 54, RShYaw = 62, RShRoll = 20, RElbow = 30, RWristPitch = 10, RWristRoll = -12, LShPitch = 50, LShYaw = -62, LShRoll = -20, LElbow = 30, LWristPitch = 10, LWristRoll = 12, LHipPitch = 42, LHipYaw = -10, LHipRoll = -12, LKnee = -56, LAnklePitch = 16, RHipPitch = -26, RHipYaw = 14, RHipRoll = 12, RKnee = -20, RAnklePitch = 18 },
			},
			{
				t = 0.44,
				ease = "smooth",
				pose = { RootY = -0.12, RootZ = 0.02, RootPitch = -8, RootYaw = -10, RootRoll = 0, WaistPitch = -6, WaistYaw = -8, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 32, RShYaw = -24, RShRoll = 30, RElbow = 48, RWristPitch = 10, RWristRoll = -12, LShPitch = 32, LShYaw = 24, LShRoll = -30, LElbow = 48, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
			},
		},
	},
	TK_2 = {
		dur = 0.46,
		ready = "READY_TWIN",
		fullBody = false,
		fullBodyWhenIdle = true,
		damage = 20,
		knockback = 26,
		upLift = 7,
		reaction = "stagger",
		activeStart = 0.24,
		activeEnd = 0.64,
		waveAt = 0.36,
		lunge = 26,
		hitstop = 0.042,
		shake = 0.36,
		dualWave = true,
		wavePitch = 10,
		waveRoll = 36,
		waveRadius = 5.6,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.12, RootZ = 0.02, RootPitch = -8, RootYaw = -10, RootRoll = 0, WaistPitch = -6, WaistYaw = -8, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 32, RShYaw = -24, RShRoll = 30, RElbow = 48, RWristPitch = 10, RWristRoll = -12, LShPitch = 32, LShYaw = 24, LShRoll = -30, LElbow = 48, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
			},
			{
				t = 0.11,
				ease = "snap",
				pose = { RootY = -0.28, RootZ = 0.04, RootPitch = -16, RootYaw = 10, RootRoll = 0, WaistPitch = -16, WaistYaw = 8, WaistRoll = 0, NeckPitch = 14, NeckYaw = 16, RShPitch = 58, RShYaw = 56, RShRoll = 18, RElbow = 32, RWristPitch = 10, RWristRoll = -12, LShPitch = 58, LShYaw = -56, LShRoll = -18, LElbow = 32, LWristPitch = 10, LWristRoll = 12, LHipPitch = 36, LHipYaw = -10, LHipRoll = -12, LKnee = -52, LAnklePitch = 16, RHipPitch = -22, RHipYaw = 14, RHipRoll = 12, RKnee = -30, RAnklePitch = 18 },
			},
			{
				t = 0.22,
				ease = "out",
				pose = { RootY = -0.16, RootZ = -0.3, RootPitch = 8, RootYaw = -12, RootRoll = 0, WaistPitch = 8, WaistYaw = -8, WaistRoll = 0, NeckPitch = -4, NeckYaw = 14, RShPitch = 92, RShYaw = -74, RShRoll = 66, RElbow = 16, RWristPitch = -18, RWristRoll = -12, LShPitch = 92, LShYaw = 74, LShRoll = -66, LElbow = 16, LWristPitch = -18, LWristRoll = 12, LHipPitch = 28, LHipYaw = -10, LHipRoll = -12, LKnee = -36, LAnklePitch = 16, RHipPitch = 26, RHipYaw = 14, RHipRoll = 12, RKnee = -40, RAnklePitch = 18 },
			},
			{
				t = 0.34,
				ease = "smooth",
				pose = { RootY = -0.16, RootZ = -0.2, RootPitch = 4, RootYaw = -8, RootRoll = 0, WaistPitch = 4, WaistYaw = -6, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 98, RShYaw = -82, RShRoll = 70, RElbow = 22, RWristPitch = 10, RWristRoll = -12, LShPitch = 98, LShYaw = 82, LShRoll = -70, LElbow = 22, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
			},
			{
				t = 0.46,
				ease = "smooth",
				pose = { RootY = -0.12, RootZ = 0.02, RootPitch = -8, RootYaw = -10, RootRoll = 0, WaistPitch = -6, WaistYaw = -8, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 32, RShYaw = -24, RShRoll = 30, RElbow = 48, RWristPitch = 10, RWristRoll = -12, LShPitch = 32, LShYaw = 24, LShRoll = -30, LElbow = 48, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
			},
		},
	},
	TK_3 = {
		dur = 0.62,
		ready = "READY_TWIN",
		fullBody = true,
		fullBodyWhenIdle = true,
		damage = 30,
		knockback = 42,
		upLift = 14,
		reaction = "ragdoll",
		activeStart = 0.2,
		activeEnd = 0.72,
		waveAt = 0.34,
		lunge = 32,
		hitstop = 0.055,
		shake = 0.56,
		dualWave = true,
		wavePitch = -6,
		waveRoll = -48,
		waveRadius = 6.2,
		groundSlam = 0.6,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.12, RootZ = 0.02, RootPitch = -8, RootYaw = -10, RootRoll = 0, WaistPitch = -6, WaistYaw = -8, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 32, RShYaw = -24, RShRoll = 30, RElbow = 48, RWristPitch = 10, RWristRoll = -12, LShPitch = 32, LShYaw = 24, LShRoll = -30, LElbow = 48, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
			},
			{
				t = 0.14,
				ease = "linear",
				pose = { RootY = -0.32, RootZ = -0.06, RootPitch = -12, RootYaw = -82, RootRoll = 0, WaistPitch = -10, WaistYaw = -46, WaistRoll = 0, NeckPitch = 6, NeckYaw = 88, RShPitch = 86, RShYaw = -72, RShRoll = 62, RElbow = 26, RWristPitch = 10, RWristRoll = -12, LShPitch = 82, LShYaw = 72, LShRoll = -62, LElbow = 26, LWristPitch = 10, LWristRoll = 12, LHipPitch = 36, LHipYaw = -10, LHipRoll = -12, LKnee = -56, LAnklePitch = 16, RHipPitch = -26, RHipYaw = 14, RHipRoll = 12, RKnee = -38, RAnklePitch = 18 },
			},
			{
				t = 0.28,
				ease = "out",
				pose = { RootY = -0.36, RootZ = -0.32, RootPitch = -20, RootYaw = 78, RootRoll = 0, WaistPitch = -16, WaistYaw = 44, WaistRoll = 0, NeckPitch = 6, NeckYaw = -84, RShPitch = 92, RShYaw = -82, RShRoll = 68, RElbow = 14, RWristPitch = 10, RWristRoll = -12, LShPitch = 92, LShYaw = 82, LShRoll = -68, LElbow = 14, LWristPitch = 10, LWristRoll = 12, LHipPitch = 44, LHipYaw = -10, LHipRoll = -12, LKnee = -64, LAnklePitch = 16, RHipPitch = -28, RHipYaw = 14, RHipRoll = 12, RKnee = -34, RAnklePitch = 18 },
			},
			{
				t = 0.42,
				ease = "smooth",
				pose = { RootY = -0.5, RootZ = -0.38, RootPitch = -28, RootYaw = 24, RootRoll = 0, WaistPitch = -24, WaistYaw = 18, WaistRoll = 0, NeckPitch = 22, NeckYaw = -32, RShPitch = 32, RShYaw = 44, RShRoll = 26, RElbow = 20, RWristPitch = 36, RWristRoll = -12, LShPitch = 32, LShYaw = -44, LShRoll = -26, LElbow = 20, LWristPitch = 36, LWristRoll = 12, LHipPitch = 58, LHipYaw = -10, LHipRoll = -12, LKnee = -82, LAnklePitch = 16, RHipPitch = -32, RHipYaw = 14, RHipRoll = 12, RKnee = -58, RAnklePitch = 18 },
			},
			{
				t = 0.62,
				ease = "smooth",
				pose = { RootY = -0.12, RootZ = 0.02, RootPitch = -8, RootYaw = -10, RootRoll = 0, WaistPitch = -6, WaistYaw = -8, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 32, RShYaw = -24, RShRoll = 30, RElbow = 48, RWristPitch = 10, RWristRoll = -12, LShPitch = 32, LShYaw = 24, LShRoll = -30, LElbow = 48, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
			},
		},
	},
	GROUND_SLAM = {
		dur = 0.96,
		ready = "READY_2H",
		fullBody = true,
		jumpAt = 0.15,
		activeStart = 0.44,
		impactAt = 0.58,
		activeEnd = 0.72,
		keys = {
			{
				t = 0,
				ease = "antic",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
			{
				t = 0.14,
				ease = "snap",
				pose = { RootY = -0.58, RootZ = 0.04, RootPitch = -16, RootYaw = 0, RootRoll = 0, WaistPitch = -12, WaistYaw = 0, WaistRoll = 0, NeckPitch = 10, NeckYaw = 0, RShPitch = 20, RShYaw = -16, RShRoll = 24, RElbow = 40, RWristPitch = 6, RWristRoll = -8, LShPitch = 20, LShYaw = 16, LShRoll = -24, LElbow = 40, LWristPitch = 4, LWristRoll = 10, LHipPitch = 62, LHipYaw = -10, LHipRoll = -8, LKnee = -94, LAnklePitch = 32, RHipPitch = 44, RHipYaw = 12, RHipRoll = 8, RKnee = -86, RAnklePitch = 40 },
			},
			{
				t = 0.36,
				ease = "in",
				pose = { RootY = 0.38, RootZ = 0, RootPitch = 14, RootYaw = 0, RootRoll = 0, WaistPitch = 22, WaistYaw = 0, WaistRoll = 0, NeckPitch = -16, NeckYaw = 0, RShPitch = 170, RShYaw = -14, RShRoll = 12, RElbow = 24, RWristPitch = -32, RWristRoll = -8, LShPitch = 166, LShYaw = 14, LShRoll = -12, LElbow = 24, LWristPitch = -30, LWristRoll = 10, LHipPitch = 34, LHipYaw = -10, LHipRoll = -10, LKnee = -72, LAnklePitch = 12, RHipPitch = -10, RHipYaw = 12, RHipRoll = 10, RKnee = -60, RAnklePitch = 14 },
			},
			{
				t = 0.56,
				ease = "out",
				pose = { RootY = -0.88, RootZ = -0.36, RootPitch = -34, RootYaw = 0, RootRoll = 0, WaistPitch = -30, WaistYaw = 0, WaistRoll = 0, NeckPitch = 30, NeckYaw = 0, RShPitch = 24, RShYaw = 8, RShRoll = 10, RElbow = 14, RWristPitch = 50, RWristRoll = -8, LShPitch = 28, LShYaw = -8, LShRoll = -10, LElbow = 18, LWristPitch = 46, LWristRoll = 10, LHipPitch = 78, LHipYaw = -10, LHipRoll = -10, LKnee = -114, LAnklePitch = 34, RHipPitch = -24, RHipYaw = 12, RHipRoll = 10, RKnee = -88, RAnklePitch = 34 },
			},
			{
				t = 0.76,
				ease = "smooth",
				pose = { RootY = -0.78, RootZ = -0.36, RootPitch = -30, RootYaw = 0, RootRoll = 0, WaistPitch = -26, WaistYaw = 0, WaistRoll = 0, NeckPitch = 30, NeckYaw = 0, RShPitch = 24, RShYaw = 8, RShRoll = 10, RElbow = 14, RWristPitch = 44, RWristRoll = -8, LShPitch = 28, LShYaw = -8, LShRoll = -10, LElbow = 18, LWristPitch = 40, LWristRoll = 10, LHipPitch = 72, LHipYaw = -10, LHipRoll = -10, LKnee = -106, LAnklePitch = 34, RHipPitch = -24, RHipYaw = 12, RHipRoll = 10, RKnee = -82, RAnklePitch = 34 },
			},
			{
				t = 0.96,
				ease = "smooth",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
		},
	},
	AIR_DIVE = {
		dur = 0.68,
		ready = "READY_2H",
		fullBody = true,
		holdAt = 0.24,
		landStart = 0.29,
		impactAt = 0.4,
		plungeSpeed = -68,
		keys = {
			{
				t = 0,
				ease = "linear",
				pose = { RootY = 0, RootZ = 0, RootPitch = -20, RootYaw = 0, RootRoll = 0, WaistPitch = 8, WaistYaw = 0, WaistRoll = 0, NeckPitch = 12, NeckYaw = 0, RShPitch = 164, RShYaw = -12, RShRoll = 10, RElbow = 22, RWristPitch = -30, RWristRoll = -8, LShPitch = 160, LShYaw = 12, LShRoll = -10, LElbow = 22, LWristPitch = -28, LWristRoll = 10, LHipPitch = 42, LHipYaw = -10, LHipRoll = -10, LKnee = -76, LAnklePitch = 16, RHipPitch = 12, RHipYaw = 12, RHipRoll = 10, RKnee = -60, RAnklePitch = 18 },
			},
			{
				t = 0.24,
				ease = "linear",
				pose = { RootY = 0, RootZ = 0, RootPitch = -20, RootYaw = 0, RootRoll = 0, WaistPitch = 8, WaistYaw = 0, WaistRoll = 0, NeckPitch = 12, NeckYaw = 0, RShPitch = 164, RShYaw = -12, RShRoll = 10, RElbow = 22, RWristPitch = -30, RWristRoll = -8, LShPitch = 160, LShYaw = 12, LShRoll = -10, LElbow = 22, LWristPitch = -28, LWristRoll = 10, LHipPitch = 42, LHipYaw = -10, LHipRoll = -10, LKnee = -76, LAnklePitch = 16, RHipPitch = 12, RHipYaw = 12, RHipRoll = 10, RKnee = -60, RAnklePitch = 18 },
			},
			{
				t = 0.29,
				ease = "in",
				pose = { RootY = 0, RootZ = 0, RootPitch = -20, RootYaw = 0, RootRoll = 0, WaistPitch = 8, WaistYaw = 0, WaistRoll = 0, NeckPitch = 12, NeckYaw = 0, RShPitch = 164, RShYaw = -12, RShRoll = 10, RElbow = 22, RWristPitch = -30, RWristRoll = -8, LShPitch = 160, LShYaw = 12, LShRoll = -10, LElbow = 22, LWristPitch = -28, LWristRoll = 10, LHipPitch = 42, LHipYaw = -10, LHipRoll = -10, LKnee = -76, LAnklePitch = 16, RHipPitch = 12, RHipYaw = 12, RHipRoll = 10, RKnee = -60, RAnklePitch = 18 },
			},
			{
				t = 0.4,
				ease = "smooth",
				pose = { RootY = -0.92, RootZ = -0.36, RootPitch = -36, RootYaw = 0, RootRoll = 0, WaistPitch = -32, WaistYaw = 0, WaistRoll = 0, NeckPitch = 32, NeckYaw = 0, RShPitch = 22, RShYaw = 8, RShRoll = 10, RElbow = 14, RWristPitch = 52, RWristRoll = -8, LShPitch = 26, LShYaw = -8, LShRoll = -10, LElbow = 18, LWristPitch = 48, LWristRoll = 10, LHipPitch = 82, LHipYaw = -10, LHipRoll = -10, LKnee = -118, LAnklePitch = 36, RHipPitch = -24, RHipYaw = 12, RHipRoll = 10, RKnee = -92, RAnklePitch = 36 },
			},
			{
				t = 0.68,
				ease = "smooth",
				pose = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
			},
		},
	},
}

local function ease(name, t)
	if name == "antic" then return t * t * (2.6 * t - 1.6)
	elseif name == "snap" then return 1 - (1 - t) ^ 3.2
	elseif name == "in" then return t ^ 3
	elseif name == "out" then return 1 - (1 - t) ^ 2.6
	elseif name == "smooth" then return t * t * (3 - 2 * t) end
	return t
end

-- p = 0..1 dari durasi clip. Hasil: tabel pose (derajat / stud)
function AnimData.sample(clipName, p)
	local clip = AnimData.CLIPS[clipName]
	local keys = clip.keys
	local t = math.clamp(p, 0, 1) * clip.dur
	local i = 1
	while i < #keys - 1 and t >= keys[i + 1].t do i += 1 end
	local a, b = keys[i], keys[i + 1]
	local u = ease(AnimData.EASE_ON == "outgoing" and a.ease or b.ease, math.min((t - a.t) / (b.t - a.t), 1))
	local pose = {}
	for _, src in { a.pose, b.pose } do
		for k in src do
			local x, y = a.pose[k] or 0, b.pose[k] or 0
			pose[k] = x + (y - x) * u
		end
	end
	for _, k in { "RElbow", "LElbow" } do if pose[k] then pose[k] = math.max(pose[k], 3) end end
	for _, k in { "RKnee", "LKnee" } do if pose[k] then pose[k] = math.min(pose[k], -2) end end
	return pose
end

-- Pose -> CFrame untuk AnimationConstraint.Transform (15 joint)
function AnimData.poseToTransforms(pose)
	local function g(k) return math.rad(pose[k] or 0) end
	local function xyz(n) return CFrame.Angles(g(n .. "Pitch"), g(n .. "Yaw"), g(n .. "Roll")) end
	local function shoulder(n)
		return CFrame.Angles(0, g(n .. "Yaw"), 0) * CFrame.Angles(0, 0, g(n .. "Roll")) * CFrame.Angles(g(n .. "Pitch"), 0, 0)
	end
	local out = {
		Root = CFrame.new(pose.RootX or 0, pose.RootY or 0, pose.RootZ or 0) * xyz("Root"),
		Waist = xyz("Waist"),
		Neck = xyz("Neck"),
	}
	for side, s in { Right = "R", Left = "L" } do
		out[side .. "Shoulder"] = shoulder(s .. "Sh")
		out[side .. "Elbow"] = CFrame.Angles(g(s .. "Elbow"), 0, 0)
		out[side .. "Wrist"] = xyz(s .. "Wrist")
		out[side .. "Hip"] = xyz(s .. "Hip")
		out[side .. "Knee"] = CFrame.Angles(g(s .. "Knee"), 0, 0)
		out[side .. "Ankle"] = xyz(s .. "Ankle")
	end
	return out
end

return AnimData
