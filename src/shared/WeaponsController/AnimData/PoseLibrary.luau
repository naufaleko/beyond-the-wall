--!strict
--!nonstrict
-- Pose definitions, weapon grip matrices, variants, timings, and R15 bone lists for AnimData.
local PoseLibrary = {}

PoseLibrary.EASE_ON = "outgoing"
PoseLibrary.TIMING = { blendIn = 0.105, blendInChain = 0.095, blendInSlam = 0.11, blendOut = 0.22, comboCancel = 0.68, inputBuffer = 0.35, hitstopRate = 0.08, holdIdle = 0.88, holdSprint = 0.42, holdAir = 0.22 }
PoseLibrary.READY = {
	READY_2H = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 40, RShYaw = -24, RShRoll = 24, RElbow = 42, RWristPitch = 6, RWristRoll = -8, LShPitch = 36, LShYaw = 28, LShRoll = -26, LElbow = 54, LWristPitch = 4, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
	READY_HEAVY = { RootY = -0.1, RootZ = 0.04, RootPitch = -5, RootYaw = -16, RootRoll = -2, WaistPitch = -5, WaistYaw = -12, WaistRoll = -2, NeckPitch = 4, NeckYaw = 26, RShPitch = 34, RShYaw = -30, RShRoll = 28, RElbow = 36, RWristPitch = 2, RWristRoll = -10, LShPitch = 28, LShYaw = 22, LShRoll = -28, LElbow = 48, LWristPitch = 0, LWristRoll = 10, LHipPitch = 20, LHipYaw = -10, LHipRoll = -10, LKnee = -30, LAnklePitch = 12, RHipPitch = -12, RHipYaw = 12, RHipRoll = 10, RKnee = -20, RAnklePitch = 14 },
	READY_POLE = { RootY = -0.09, RootZ = 0.02, RootPitch = -5, RootYaw = -22, RootRoll = -2, WaistPitch = -4, WaistYaw = -14, WaistRoll = 0, NeckPitch = 4, NeckYaw = 34, RShPitch = 26, RShYaw = -34, RShRoll = 22, RElbow = 50, RWristPitch = 18, RWristRoll = 0, LShPitch = 48, LShYaw = 20, LShRoll = -18, LElbow = 42, LWristPitch = 12, LWristRoll = 8, LHipPitch = 22, LHipYaw = -12, LHipRoll = -10, LKnee = -32, LAnklePitch = 14, RHipPitch = -14, RHipYaw = 14, RHipRoll = 10, RKnee = -22, RAnklePitch = 16 },
	READY_TWIN = { RootY = -0.12, RootZ = 0.02, RootPitch = -8, RootYaw = -10, RootRoll = 0, WaistPitch = -6, WaistYaw = -8, WaistRoll = 0, NeckPitch = 6, NeckYaw = 16, RShPitch = 32, RShYaw = -24, RShRoll = 30, RElbow = 48, RWristPitch = 10, RWristRoll = -12, LShPitch = 32, LShYaw = 24, LShRoll = -30, LElbow = 48, LWristPitch = 10, LWristRoll = 12, LHipPitch = 22, LHipYaw = -10, LHipRoll = -12, LKnee = -34, LAnklePitch = 16, RHipPitch = -14, RHipYaw = 14, RHipRoll = 12, RKnee = -24, RAnklePitch = 18 },
	["READY_2H@Greatsword"] = { RootX = 0, RootY = -0.22, RootZ = -0, RootYaw = -18, RootPitch = -2.7, RootRoll = -0, WaistYaw = -4, WaistPitch = -3.3, WaistRoll = -0, NeckYaw = 18.7, NeckPitch = 3.6, NeckRoll = 0, LHipPitch = 44.33, LHipYaw = 19.7, LHipRoll = -20.25, LKnee = -46.07, LAnklePitch = 7.87, LAnkleYaw = -8.13, LAnkleRoll = 2.01, RHipPitch = 20.19, RHipYaw = -16.3, RHipRoll = 17.56, RKnee = -46.06, RAnklePitch = 29.47, RAnkleYaw = 4.37, RAnkleRoll = -12.74, RShPitch = 30.13, RShYaw = 73.06, RShRoll = 11.23, RElbow = 49.62, RWristPitch = 20.39, RWristYaw = -1.86, RWristRoll = 44.68, LShPitch = 24.69, LShYaw = -70.62, LShRoll = -12.63, LElbow = 43.99, LWristPitch = -4.61, LWristYaw = -2.34, LWristRoll = 35.19 },
	["READY_HEAVY@Warhammer"] = { RootX = 0, RootY = -0.4, RootZ = 0.05, RootYaw = -42, RootPitch = -6.3, RootRoll = -0, WaistYaw = -10, WaistPitch = -7.7, WaistRoll = -0, NeckYaw = 44.2, NeckPitch = 8.4, NeckRoll = 0, LHipPitch = 83, LHipYaw = 35.3, LHipRoll = -71.81, LKnee = -71.53, LAnklePitch = 22.39, LAnkleYaw = -40.08, LAnkleRoll = -0.22, RHipPitch = 41.53, RHipYaw = -0.7, RHipRoll = 9.07, RKnee = -66.43, RAnklePitch = 29.84, RAnkleYaw = 5.12, RAnkleRoll = -11.06, RShPitch = 79.27, RShYaw = 60.42, RShRoll = -30.71, RElbow = 20.38, RWristPitch = 85.3, RWristYaw = -80.23, RWristRoll = -90.4, LShPitch = 59.73, LShYaw = -77.04, LShRoll = -15.94, LElbow = 21.12, LWristPitch = -3.59, LWristYaw = -1.87, LWristRoll = 21.64 },
	["READY_2H@Warhammer"] = { RootX = 0, RootY = -0.4, RootZ = 0.05, RootYaw = -42, RootPitch = -6.3, RootRoll = -0, WaistYaw = -10, WaistPitch = -7.7, WaistRoll = -0, NeckYaw = 44.2, NeckPitch = 8.4, NeckRoll = 0, LHipPitch = 83, LHipYaw = 35.3, LHipRoll = -71.81, LKnee = -71.53, LAnklePitch = 22.39, LAnkleYaw = -40.08, LAnkleRoll = -0.22, RHipPitch = 41.53, RHipYaw = -0.7, RHipRoll = 9.07, RKnee = -66.43, RAnklePitch = 29.84, RAnkleYaw = 5.12, RAnkleRoll = -11.06, RShPitch = 79.27, RShYaw = 60.42, RShRoll = -30.71, RElbow = 20.38, RWristPitch = 85.3, RWristYaw = -80.23, RWristRoll = -90.4, LShPitch = 59.73, LShYaw = -77.04, LShRoll = -15.94, LElbow = 21.12, LWristPitch = -3.59, LWristYaw = -1.87, LWristRoll = 21.64 },
	["READY_POLE@Halberd"] = { RootX = 0, RootY = -0.24, RootZ = -0, RootYaw = -34, RootPitch = -2.25, RootRoll = -0, WaistYaw = -8, WaistPitch = -2.75, WaistRoll = -0, NeckYaw = 35.7, NeckPitch = 3, NeckRoll = 0, LHipPitch = 48.56, LHipYaw = 30.1, LHipRoll = -35, LKnee = -52.35, LAnklePitch = 15.17, LAnkleYaw = -14.41, LAnkleRoll = 4.68, RHipPitch = 26.55, RHipYaw = -5.9, RHipRoll = 14.5, RKnee = -50.31, RAnklePitch = 26.2, RAnkleYaw = 5.46, RAnkleRoll = -12.01, RShPitch = 5.21, RShYaw = 63.46, RShRoll = -3.85, RElbow = 88.92, RWristPitch = -27.67, RWristYaw = 7.75, RWristRoll = 15.08, LShPitch = 32.9, LShYaw = -10.9, LShRoll = -7.77, LElbow = 80.73, LWristPitch = 6.13, LWristYaw = 1.24, LWristRoll = 11.93 },
	["READY_2H@Halberd"] = { RootX = 0, RootY = -0.24, RootZ = -0, RootYaw = -34, RootPitch = -2.25, RootRoll = -0, WaistYaw = -8, WaistPitch = -2.75, WaistRoll = -0, NeckYaw = 35.7, NeckPitch = 3, NeckRoll = 0, LHipPitch = 48.56, LHipYaw = 30.1, LHipRoll = -35, LKnee = -52.35, LAnklePitch = 15.17, LAnkleYaw = -14.41, LAnkleRoll = 4.68, RHipPitch = 26.55, RHipYaw = -5.9, RHipRoll = 14.5, RKnee = -50.31, RAnklePitch = 26.2, RAnkleYaw = 5.46, RAnkleRoll = -12.01, RShPitch = 5.21, RShYaw = 63.46, RShRoll = -3.85, RElbow = 88.92, RWristPitch = -27.67, RWristYaw = 7.75, RWristRoll = 15.08, LShPitch = 32.9, LShYaw = -10.9, LShRoll = -7.77, LElbow = 80.73, LWristPitch = 6.13, LWristYaw = 1.24, LWristRoll = 11.93 },
	["READY_TWIN@TwinKatanas"] = { RootX = 0.0, RootY = -0.14, RootZ = 0.0, RootYaw = -6.0, RootPitch = -4.0, RootRoll = 0.0, WaistYaw = -2.0, WaistPitch = -4.0, WaistRoll = 0.0, NeckYaw = 8.0, NeckPitch = 6.0, NeckRoll = 0.0, LHipPitch = 22.0, LHipYaw = -8.0, LHipRoll = -6.0, LKnee = -30.0, LAnklePitch = 11.0, LAnkleYaw = 0.0, LAnkleRoll = 0.0, RHipPitch = 4.0, RHipYaw = 8.0, RHipRoll = 6.0, RKnee = -22.0, RAnklePitch = 22.0, RAnkleYaw = 0.0, RAnkleRoll = 0.0, RShPitch = 10.0, RShYaw = -6.0, RShRoll = 8.0, RElbow = 74.0, RWristPitch = 0.0, RWristYaw = 0.0, RWristRoll = 0.0, LShPitch = 10.0, LShYaw = 6.0, LShRoll = -8.0, LElbow = 74.0, LWristPitch = 0.0, LWristYaw = 0.0, LWristRoll = 0.0 },
	["READY_2H@TwinKatanas"] = { RootX = 0.0, RootY = -0.14, RootZ = 0.0, RootYaw = -6.0, RootPitch = -4.0, RootRoll = 0.0, WaistYaw = -2.0, WaistPitch = -4.0, WaistRoll = 0.0, NeckYaw = 8.0, NeckPitch = 6.0, NeckRoll = 0.0, LHipPitch = 22.0, LHipYaw = -8.0, LHipRoll = -6.0, LKnee = -30.0, LAnklePitch = 11.0, LAnkleYaw = 0.0, LAnkleRoll = 0.0, RHipPitch = 4.0, RHipYaw = 8.0, RHipRoll = 6.0, RKnee = -22.0, RAnklePitch = 22.0, RAnkleYaw = 0.0, RAnkleRoll = 0.0, RShPitch = 10.0, RShYaw = -6.0, RShRoll = 8.0, RElbow = 74.0, RWristPitch = 0.0, RWristYaw = 0.0, RWristRoll = 0.0, LShPitch = 10.0, LShYaw = 6.0, LShRoll = -8.0, LElbow = 74.0, LWristPitch = 0.0, LWristYaw = 0.0, LWristRoll = 0.0 },
}
PoseLibrary.HOLD = {
	HOLD_GS = { WaistPitch = -4, WaistYaw = -14, NeckPitch = 2, NeckYaw = 14, RShPitch = 38, RShYaw = -28, RShRoll = 26, RElbow = 38, RWristPitch = -10, RWristRoll = -12, LShPitch = 18, LShYaw = 22, LShRoll = -22, LElbow = 44, LWristPitch = 0, LWristRoll = 8 },
	HOLD_WH = { WaistPitch = -3, WaistYaw = -16, WaistRoll = 2, NeckPitch = 2, NeckYaw = 16, RShPitch = 32, RShYaw = -34, RShRoll = 32, RElbow = 32, RWristPitch = -6, RWristRoll = -14, LShPitch = 14, LShYaw = 18, LShRoll = -24, LElbow = 42, LWristPitch = 0, LWristRoll = 8 },
	HOLD_HB = { WaistPitch = -3, WaistYaw = -18, WaistRoll = 0, NeckPitch = 2, NeckYaw = 18, RShPitch = 28, RShYaw = -34, RShRoll = 24, RElbow = 48, RWristPitch = -14, RWristRoll = -6, LShPitch = 26, LShYaw = 22, LShRoll = -22, LElbow = 44, LWristPitch = 4, LWristRoll = 10 },
	HOLD_TK = { WaistPitch = -4, WaistYaw = -6, WaistRoll = 0, NeckPitch = 3, NeckYaw = 6, RShPitch = 26, RShYaw = -26, RShRoll = 30, RElbow = 46, RWristPitch = -8, RWristRoll = -10, LShPitch = 26, LShYaw = 26, LShRoll = -30, LElbow = 46, LWristPitch = -8, LWristRoll = 10 },
	["HOLD_GS@Greatsword"] = { WaistYaw = -4, WaistPitch = -3.3, WaistRoll = -0, NeckYaw = 18.7, NeckPitch = 3.6, NeckRoll = 0, RShPitch = 30.13, RShYaw = 73.06, RShRoll = 11.23, RElbow = 49.62, RWristPitch = 20.39, RWristYaw = -1.86, RWristRoll = 44.68, LShPitch = 24.69, LShYaw = -70.62, LShRoll = -12.63, LElbow = 43.99, LWristPitch = -4.61, LWristYaw = -2.34, LWristRoll = 35.19 },
	["HOLD_WH@Warhammer"] = { WaistYaw = -10, WaistPitch = -7.7, WaistRoll = -0, NeckYaw = 44.2, NeckPitch = 8.4, NeckRoll = 0, RShPitch = 79.27, RShYaw = 60.42, RShRoll = -30.71, RElbow = 20.38, RWristPitch = 85.3, RWristYaw = -80.23, RWristRoll = -90.4, LShPitch = 59.73, LShYaw = -77.04, LShRoll = -15.94, LElbow = 21.12, LWristPitch = -3.59, LWristYaw = -1.87, LWristRoll = 21.64 },
	["HOLD_HB@Halberd"] = { WaistYaw = -8, WaistPitch = -2.75, WaistRoll = -0, NeckYaw = 35.7, NeckPitch = 3, NeckRoll = 0, RShPitch = 5.21, RShYaw = 63.46, RShRoll = -3.85, RElbow = 88.92, RWristPitch = -27.67, RWristYaw = 7.75, RWristRoll = 15.08, LShPitch = 32.9, LShYaw = -10.9, LShRoll = -7.77, LElbow = 80.73, LWristPitch = 6.13, LWristYaw = 1.24, LWristRoll = 11.93 },
	["HOLD_TK@TwinKatanas"] = { WaistYaw = -2.0, WaistPitch = -4.0, WaistRoll = 0.0, NeckYaw = 8.0, NeckPitch = 6.0, NeckRoll = 0.0, RShPitch = 10.0, RShYaw = -6.0, RShRoll = 8.0, RElbow = 74.0, RWristPitch = 0.0, RWristYaw = 0.0, RWristRoll = 0.0, LShPitch = 10.0, LShYaw = 6.0, LShRoll = -8.0, LElbow = 74.0, LWristPitch = 0.0, LWristYaw = 0.0, LWristRoll = 0.0 },
}
PoseLibrary.SPECIALS = {
	Greatsword = { slamLiftVel = 24, slamRadius = 15, slamCooldown = 2.4 },
	Warhammer = { slamLiftVel = 26, slamRadius = 19.5, slamCooldown = 2.8 },
	Halberd = { slamLiftVel = 28, slamRadius = 16.5, slamCooldown = 2.2 },
	TwinKatanas = { slamLiftVel = 30, slamRadius = 13.5, slamCooldown = 1.9 },
}
PoseLibrary.COMBOS = {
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

-- Versi per senjata (beban + 2 tangan). Muat dengan AnimData.addFrames(require(...AnimFrames_<senjata>)).
-- WAJIB: Tool.Grip harus sama dengan ini, kalau tidak arah mata senjata & tangan kiri meleset.
PoseLibrary.TOOL_GRIP = {
	Greatsword = CFrame.new(-0.000000, -0.000000, -0.000000, 0.000000, -0.788011, -0.615661, -0.104528, 0.612289, -0.783694, 0.994522, 0.064354, -0.082370),
	Warhammer = CFrame.new(-0.034733, -0.035617, -0.005006, 0.000000, -0.719340, -0.694658, -0.139173, 0.687898, -0.712339, 0.990268, 0.096678, -0.100113),
	Halberd = CFrame.new(-0.039401, -0.030614, -0.003218, 0.000000, -0.615661, -0.788011, -0.104528, 0.783694, -0.612289, 0.994522, 0.082370, -0.064354),
	TwinKatanas = CFrame.new(0.000000, 0.000000, 0.000000, 0.000000, 0.000000, 1.000000, 0.000000, 1.000000, 0.000000, -1.000000, 0.000000, 0.000000),
}
PoseLibrary.VARIANTS = {
	Greatsword = { READY_2H = "READY_2H@Greatsword", HOLD_GS = "HOLD_GS@Greatsword", GS_1 = "GS_1@Greatsword", GS_2 = "GS_2@Greatsword", GS_3 = "GS_3@Greatsword", GROUND_SLAM = "GROUND_SLAM@Greatsword", AIR_DIVE = "AIR_DIVE@Greatsword", IDLE = "IDLE@Greatsword", WALK = "WALK@Greatsword" },
	Warhammer = { READY_HEAVY = "READY_HEAVY@Warhammer", READY_2H = "READY_2H@Warhammer", HOLD_WH = "HOLD_WH@Warhammer", WH_1 = "WH_1@Warhammer", WH_2 = "WH_2@Warhammer", WH_3 = "WH_3@Warhammer", GROUND_SLAM = "GROUND_SLAM@Warhammer", AIR_DIVE = "AIR_DIVE@Warhammer" },
	Halberd = { READY_POLE = "READY_POLE@Halberd", READY_2H = "READY_2H@Halberd", HOLD_HB = "HOLD_HB@Halberd", HB_1 = "HB_1@Halberd", HB_2 = "HB_2@Halberd", HB_3 = "HB_3@Halberd", GROUND_SLAM = "GROUND_SLAM@Halberd", AIR_DIVE = "AIR_DIVE@Halberd" },
	TwinKatanas = { READY_TWIN = "READY_TWIN@TwinKatanas", READY_2H = "READY_2H@TwinKatanas", HOLD_TK = "HOLD_TK@TwinKatanas", TK_1 = "TK_1@TwinKatanas", TK_2 = "TK_2@TwinKatanas", TK_3 = "TK_3@TwinKatanas", GROUND_SLAM = "GROUND_SLAM@TwinKatanas", AIR_DIVE = "AIR_DIVE@TwinKatanas" },
}
-- Senjata 2 tangan: hold weight harus penuh, kalau di-blend tangan kiri lepas dari gagang.
PoseLibrary.HOLD_WEIGHT_2H = { idle = 1, sprint = 1, air = 1 }

PoseLibrary.BONES = {
	"Root", "Waist", "Neck",
	"RightShoulder", "RightElbow", "RightWrist",
	"LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "RightAnkle",
	"LeftHip", "LeftKnee", "LeftAnkle",
}

PoseLibrary.LOWER_BODY = {
	Root = true,
	RightHip = true, RightKnee = true, RightAnkle = true,
	LeftHip = true, LeftKnee = true, LeftAnkle = true,
}

PoseLibrary.HOLD_POSES = {
	Greatsword = PoseLibrary.HOLD["HOLD_GS@Greatsword"] or PoseLibrary.HOLD.HOLD_GS,
	Warhammer = PoseLibrary.HOLD["HOLD_WH@Warhammer"] or PoseLibrary.HOLD.HOLD_WH,
	Halberd = PoseLibrary.HOLD["HOLD_HB@Halberd"] or PoseLibrary.HOLD.HOLD_HB,
	TwinKatanas = PoseLibrary.HOLD["HOLD_TK@TwinKatanas"] or PoseLibrary.HOLD.HOLD_TK,
}

return PoseLibrary
