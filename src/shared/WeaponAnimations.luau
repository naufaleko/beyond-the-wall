--!strict

-- Registry of Blender 5.2 R15 combat & world animations uploaded via official Roblox Open Cloud Assets API
export type BlenderAnimClipSpec = {
	Key: string,
	RightAssetId: number,
	LeftAssetId: number,
	BaseDurationSec: number,
	Looped: boolean,
	Priority: Enum.AnimationPriority,
	FadeInSec: number,
	FadeOutSec: number,
	HasRecoveryTail: boolean,
	DrivesLowerBody: boolean,
}

local WeaponAnimations = {}

local CLIPS: { [string]: BlenderAnimClipSpec } = table.freeze({
	ALS_FallLoop = table.freeze({
		Key = "ALS_FallLoop",
		RightAssetId = 103603217898076,
		LeftAssetId = 103603217898076,
		BaseDurationSec = 0.80,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.10,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Idle = table.freeze({
		Key = "ALS_Idle",
		RightAssetId = 109188277848034,
		LeftAssetId = 109188277848034,
		BaseDurationSec = 1.80,
		Looped = true,
		Priority = Enum.AnimationPriority.Idle,
		FadeInSec = 0.14,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Crouch_Idle = table.freeze({
		Key = "ALS_Crouch_Idle",
		RightAssetId = 107468320454045,
		LeftAssetId = 107468320454045,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.16,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Crouch_Walk_F = table.freeze({
		Key = "ALS_Crouch_Walk_F",
		RightAssetId = 131674678074047,
		LeftAssetId = 131674678074047,
		BaseDurationSec = 0.80,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.16,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Crouch_Walk_B = table.freeze({
		Key = "ALS_Crouch_Walk_B",
		RightAssetId = 107805094614416,
		LeftAssetId = 107805094614416,
		BaseDurationSec = 0.80,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.16,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Crouch_Walk_L = table.freeze({
		Key = "ALS_Crouch_Walk_L",
		RightAssetId = 135667939068916,
		LeftAssetId = 135667939068916,
		BaseDurationSec = 0.76,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.16,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Crouch_Walk_R = table.freeze({
		Key = "ALS_Crouch_Walk_R",
		RightAssetId = 96489557701139,
		LeftAssetId = 96489557701139,
		BaseDurationSec = 0.76,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.16,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Prone_Idle = table.freeze({
		Key = "ALS_Prone_Idle",
		RightAssetId = 102010825639566,
		LeftAssetId = 102010825639566,
		BaseDurationSec = 1.80,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.18,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Prone_Crawl_F = table.freeze({
		Key = "ALS_Prone_Crawl_F",
		RightAssetId = 115881317244914,
		LeftAssetId = 115881317244914,
		BaseDurationSec = 1.00,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.18,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Prone_Crawl_B = table.freeze({
		Key = "ALS_Prone_Crawl_B",
		RightAssetId = 94344302797858,
		LeftAssetId = 94344302797858,
		BaseDurationSec = 1.00,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.18,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_JumpStart = table.freeze({
		Key = "ALS_JumpStart",
		RightAssetId = 102606681720279,
		LeftAssetId = 102606681720279,
		BaseDurationSec = 0.36,
		Looped = false,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.04,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Land = table.freeze({
		Key = "ALS_Land",
		RightAssetId = 123714485152372,
		LeftAssetId = 123714485152372,
		BaseDurationSec = 0.36,
		Looped = false,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.03,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Run_Bwd = table.freeze({
		Key = "ALS_Run_Bwd",
		RightAssetId = 129683510353145,
		LeftAssetId = 129683510353145,
		BaseDurationSec = 0.76,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.10,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Run_Fwd = table.freeze({
		Key = "ALS_Run_Fwd",
		RightAssetId = 132551330645700,
		LeftAssetId = 132551330645700,
		BaseDurationSec = 0.72,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.10,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Sprint_Fwd = table.freeze({
		Key = "ALS_Sprint_Fwd",
		RightAssetId = 91144517589584,
		LeftAssetId = 91144517589584,
		BaseDurationSec = 0.58,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.10,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_StopPlant = table.freeze({
		Key = "ALS_StopPlant",
		RightAssetId = 94064742530939,
		LeftAssetId = 94064742530939,
		BaseDurationSec = 0.42,
		Looped = false,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.05,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Strafe_L = table.freeze({
		Key = "ALS_Strafe_L",
		RightAssetId = 139927769500497,
		LeftAssetId = 139927769500497,
		BaseDurationSec = 0.74,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.10,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Strafe_R = table.freeze({
		Key = "ALS_Strafe_R",
		RightAssetId = 79231142874548,
		LeftAssetId = 79231142874548,
		BaseDurationSec = 0.74,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.10,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_TurnInPlace_L90 = table.freeze({
		Key = "ALS_TurnInPlace_L90",
		RightAssetId = 95720911232344,
		LeftAssetId = 95720911232344,
		BaseDurationSec = 0.52,
		Looped = false,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.06,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_TurnInPlace_R90 = table.freeze({
		Key = "ALS_TurnInPlace_R90",
		RightAssetId = 119324248017188,
		LeftAssetId = 119324248017188,
		BaseDurationSec = 0.52,
		Looped = false,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.06,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	ALS_Walk_Fwd = table.freeze({
		Key = "ALS_Walk_Fwd",
		RightAssetId = 80322231097347,
		LeftAssetId = 80322231097347,
		BaseDurationSec = 1.04,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.12,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Carry_PickUp = table.freeze({
		Key = "Carry_PickUp",
		RightAssetId = 80528098601414,
		LeftAssetId = 117182650153780,
		BaseDurationSec = 0.70,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.06,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Carry_WalkLoop = table.freeze({
		Key = "Carry_WalkLoop",
		RightAssetId = 101543869322061,
		LeftAssetId = 126661165190944,
		BaseDurationSec = 1.10,
		Looped = true,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.10,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DodgeRoll_Back = table.freeze({
		Key = "DodgeRoll_Back",
		RightAssetId = 99662031073357,
		LeftAssetId = 0,
		BaseDurationSec = 0.44,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DodgeRoll_Forward = table.freeze({
		Key = "DodgeRoll_Forward",
		RightAssetId = 139847893960207,
		LeftAssetId = 0,
		BaseDurationSec = 0.44,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DodgeRoll_Left = table.freeze({
		Key = "DodgeRoll_Left",
		RightAssetId = 102300322943371,
		LeftAssetId = 0,
		BaseDurationSec = 0.44,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DodgeRoll_Right = table.freeze({
		Key = "DodgeRoll_Right",
		RightAssetId = 89140060119395,
		LeftAssetId = 0,
		BaseDurationSec = 0.44,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Downed_ReviveKneel = table.freeze({
		Key = "Downed_ReviveKneel",
		RightAssetId = 101468171826921,
		LeftAssetId = 101468171826921,
		BaseDurationSec = 1.80,
		Looped = true,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.10,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Downed_RobSearch = table.freeze({
		Key = "Downed_RobSearch",
		RightAssetId = 113467021468622,
		LeftAssetId = 113467021468622,
		BaseDurationSec = 1.50,
		Looped = true,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DuelAttack_Left_1 = table.freeze({
		Key = "DuelAttack_Left_1",
		RightAssetId = 88385244167230,
		LeftAssetId = 128955642980237,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Left_2 = table.freeze({
		Key = "DuelAttack_Left_2",
		RightAssetId = 129362441887909,
		LeftAssetId = 109340414770062,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Left_3 = table.freeze({
		Key = "DuelAttack_Left_3",
		RightAssetId = 79484131488058,
		LeftAssetId = 114406372884643,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Left_Heavy = table.freeze({
		Key = "DuelAttack_Left_Heavy",
		RightAssetId = 92777574483981,
		LeftAssetId = 98690911339650,
		BaseDurationSec = 1.26,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Right_1 = table.freeze({
		Key = "DuelAttack_Right_1",
		RightAssetId = 104629258236635,
		LeftAssetId = 111925880417124,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Right_2 = table.freeze({
		Key = "DuelAttack_Right_2",
		RightAssetId = 80246033642720,
		LeftAssetId = 96610600125482,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Right_3 = table.freeze({
		Key = "DuelAttack_Right_3",
		RightAssetId = 126854271940414,
		LeftAssetId = 103105360049926,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Right_Heavy = table.freeze({
		Key = "DuelAttack_Right_Heavy",
		RightAssetId = 118199356746894,
		LeftAssetId = 103103304295296,
		BaseDurationSec = 1.26,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Top_1 = table.freeze({
		Key = "DuelAttack_Top_1",
		RightAssetId = 78554626479291,
		LeftAssetId = 133488354293905,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Top_2 = table.freeze({
		Key = "DuelAttack_Top_2",
		RightAssetId = 104964011151221,
		LeftAssetId = 121142649708719,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Top_3 = table.freeze({
		Key = "DuelAttack_Top_3",
		RightAssetId = 123259563338165,
		LeftAssetId = 100739346928603,
		BaseDurationSec = 0.90,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelAttack_Top_Heavy = table.freeze({
		Key = "DuelAttack_Top_Heavy",
		RightAssetId = 125286111073352,
		LeftAssetId = 93463908845550,
		BaseDurationSec = 1.26,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = true,
		DrivesLowerBody = false,
	}),
	DuelDodge_Back = table.freeze({
		Key = "DuelDodge_Back",
		RightAssetId = 94381007331847,
		LeftAssetId = 94381007331847,
		BaseDurationSec = 0.42,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DuelDodge_Forward = table.freeze({
		Key = "DuelDodge_Forward",
		RightAssetId = 85082789374996,
		LeftAssetId = 85082789374996,
		BaseDurationSec = 0.42,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DuelDodge_Left = table.freeze({
		Key = "DuelDodge_Left",
		RightAssetId = 97640900609007,
		LeftAssetId = 97640900609007,
		BaseDurationSec = 0.42,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DuelDodge_Right = table.freeze({
		Key = "DuelDodge_Right",
		RightAssetId = 135343975815208,
		LeftAssetId = 135343975815208,
		BaseDurationSec = 0.42,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	DuelGuard_Left = table.freeze({
		Key = "DuelGuard_Left",
		RightAssetId = 137677965105835,
		LeftAssetId = 118243908092643,
		BaseDurationSec = 1.40,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	DuelGuard_Right = table.freeze({
		Key = "DuelGuard_Right",
		RightAssetId = 104609633924268,
		LeftAssetId = 83450125597026,
		BaseDurationSec = 1.40,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	DuelGuard_Top = table.freeze({
		Key = "DuelGuard_Top",
		RightAssetId = 134034239596840,
		LeftAssetId = 85691323004221,
		BaseDurationSec = 1.40,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	DuelReact_BlockRecoil = table.freeze({
		Key = "DuelReact_BlockRecoil",
		RightAssetId = 72516720198127,
		LeftAssetId = 76132079387435,
		BaseDurationSec = 0.36,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	DuelReact_ParriedStagger = table.freeze({
		Key = "DuelReact_ParriedStagger",
		RightAssetId = 107378498277577,
		LeftAssetId = 102779813031215,
		BaseDurationSec = 0.78,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	DuelReact_ParryDeflect = table.freeze({
		Key = "DuelReact_ParryDeflect",
		RightAssetId = 121154378529417,
		LeftAssetId = 71612540405801,
		BaseDurationSec = 0.40,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.03,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	DuelRiposte_Heavy = table.freeze({
		Key = "DuelRiposte_Heavy",
		RightAssetId = 100195441471313,
		LeftAssetId = 98574679469708,
		BaseDurationSec = 0.84,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.05,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	DuelRiposte_Light = table.freeze({
		Key = "DuelRiposte_Light",
		RightAssetId = 95493010883545,
		LeftAssetId = 82337390342074,
		BaseDurationSec = 0.56,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.04,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Duel_ShieldBreakStumble = table.freeze({
		Key = "Duel_ShieldBreakStumble",
		RightAssetId = 81563482708476,
		LeftAssetId = 95660634720127,
		BaseDurationSec = 2.02,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Finisher_BladeDecap = table.freeze({
		Key = "Finisher_BladeDecap",
		RightAssetId = 134051761328190,
		LeftAssetId = 133901995232616,
		BaseDurationSec = 1.24,
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Finisher_BladeGuillotine = table.freeze({
		Key = "Finisher_BladeGuillotine",
		RightAssetId = 74431114355665,
		LeftAssetId = 101405257385857,
		BaseDurationSec = 1.92,
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Finisher_BladeImpale = table.freeze({
		Key = "Finisher_BladeImpale",
		RightAssetId = 106712891631999,
		LeftAssetId = 100266439045294,
		BaseDurationSec = 1.78,
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Finisher_BladePommelCleave = table.freeze({
		Key = "Finisher_BladePommelCleave",
		RightAssetId = 79550282207428,
		LeftAssetId = 76578022611632,
		BaseDurationSec = 1.68,
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Finisher_BladeTripleSlash = table.freeze({
		Key = "Finisher_BladeTripleSlash",
		RightAssetId = 126516335939735,
		LeftAssetId = 119335639730433,
		BaseDurationSec = 2.05,
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Finisher_GunExec = table.freeze({
		Key = "Finisher_GunExec",
		RightAssetId = 81409772271786,
		LeftAssetId = 119534939862454,
		BaseDurationSec = 1.10,
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeInSec = 0.06,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Finisher_UnarmedDoubleStomp = table.freeze({
		Key = "Finisher_UnarmedDoubleStomp",
		RightAssetId = 124700462801586,
		LeftAssetId = 0,
		BaseDurationSec = 1.74,
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Finisher_UnarmedPuntKick = table.freeze({
		Key = "Finisher_UnarmedPuntKick",
		RightAssetId = 126190594824205,
		LeftAssetId = 0,
		BaseDurationSec = 1.52,
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	FreeFlow_HeavySlam = table.freeze({
		Key = "FreeFlow_HeavySlam",
		RightAssetId = 105130128748618,
		LeftAssetId = 116553739068421,
		BaseDurationSec = 0.82,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	FreeFlow_HeavyWhirlwind = table.freeze({
		Key = "FreeFlow_HeavyWhirlwind",
		RightAssetId = 138421776699267,
		LeftAssetId = 125096219393195,
		BaseDurationSec = 0.84,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	FreeFlow_JumpPlunge = table.freeze({
		Key = "FreeFlow_JumpPlunge",
		RightAssetId = 111181678094043,
		LeftAssetId = 134313582730876,
		BaseDurationSec = 0.68,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.05,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	FreeFlow_RunningSlash = table.freeze({
		Key = "FreeFlow_RunningSlash",
		RightAssetId = 99900035305754,
		LeftAssetId = 101973651337245,
		BaseDurationSec = 0.56,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.05,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	FreeFlow_Slash_1 = table.freeze({
		Key = "FreeFlow_Slash_1",
		RightAssetId = 82833056004261,
		LeftAssetId = 79865081306974,
		BaseDurationSec = 0.54,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.05,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	FreeFlow_Slash_2 = table.freeze({
		Key = "FreeFlow_Slash_2",
		RightAssetId = 85979969090317,
		LeftAssetId = 101454487957952,
		BaseDurationSec = 0.54,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.05,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	FreeFlow_Slash_3 = table.freeze({
		Key = "FreeFlow_Slash_3",
		RightAssetId = 80607641604687,
		LeftAssetId = 85232658833031,
		BaseDurationSec = 0.64,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.05,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Gun_EquipDraw = table.freeze({
		Key = "Gun_EquipDraw",
		RightAssetId = 129658452401003,
		LeftAssetId = 129658452401003,
		BaseDurationSec = 0.35,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.03,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Hunt_CarveMonster = table.freeze({
		Key = "Hunt_CarveMonster",
		RightAssetId = 73090279745973,
		LeftAssetId = 73090279745973,
		BaseDurationSec = 1.80,
		Looped = true,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.10,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Hunt_FocusScanPulse = table.freeze({
		Key = "Hunt_FocusScanPulse",
		RightAssetId = 115166249367047,
		LeftAssetId = 115166249367047,
		BaseDurationSec = 0.55,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Hunt_PickUpDrop = table.freeze({
		Key = "Hunt_PickUpDrop",
		RightAssetId = 132270859285745,
		LeftAssetId = 132270859285745,
		BaseDurationSec = 0.35,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.03,
		FadeOutSec = 0.09,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Limb_ReattachAlly = table.freeze({
		Key = "Limb_ReattachAlly",
		RightAssetId = 112147781648063,
		LeftAssetId = 112147781648063,
		BaseDurationSec = 1.35,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.06,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Limb_ReattachSelf = table.freeze({
		Key = "Limb_ReattachSelf",
		RightAssetId = 77828794390421,
		LeftAssetId = 111486700080130,
		BaseDurationSec = 1.65,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Med_ApplyBandage = table.freeze({
		Key = "Med_ApplyBandage",
		RightAssetId = 84252858023523,
		LeftAssetId = 84252858023523,
		BaseDurationSec = 1.60,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Med_ApplySplint = table.freeze({
		Key = "Med_ApplySplint",
		RightAssetId = 70736368865966,
		LeftAssetId = 70736368865966,
		BaseDurationSec = 2.00,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Med_UseMedkit = table.freeze({
		Key = "Med_UseMedkit",
		RightAssetId = 107130582158503,
		LeftAssetId = 107130582158503,
		BaseDurationSec = 2.40,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Melee_HandSwap_LtoR = table.freeze({
		Key = "Melee_HandSwap_LtoR",
		RightAssetId = 140323831953107,
		LeftAssetId = 140323831953107,
		BaseDurationSec = 0.42,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.08,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Melee_HandSwap_RtoL = table.freeze({
		Key = "Melee_HandSwap_RtoL",
		RightAssetId = 98631694937325,
		LeftAssetId = 98631694937325,
		BaseDurationSec = 0.42,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.04,
		FadeOutSec = 0.08,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Melee_IdleGuard = table.freeze({
		Key = "Melee_IdleGuard",
		RightAssetId = 77008884951846,
		LeftAssetId = 124688631942136,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.14,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Melee_RunSprint = table.freeze({
		Key = "Melee_RunSprint",
		RightAssetId = 131560265875383,
		LeftAssetId = 113108778550687,
		BaseDurationSec = 0.72,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Pistol_FireRecoil = table.freeze({
		Key = "Pistol_FireRecoil",
		RightAssetId = 75390852757921,
		LeftAssetId = 75390852757921,
		BaseDurationSec = 0.22,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.02,
		FadeOutSec = 0.08,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Pistol_IdleAim = table.freeze({
		Key = "Pistol_IdleAim",
		RightAssetId = 85009920834736,
		LeftAssetId = 85009920834736,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.14,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Pistol_Reload = table.freeze({
		Key = "Pistol_Reload",
		RightAssetId = 124044316931734,
		LeftAssetId = 124044316931734,
		BaseDurationSec = 1.55,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Prone_Rifle_Crawl = table.freeze({
		Key = "Prone_Rifle_Crawl",
		RightAssetId = 99512672720465,
		LeftAssetId = 99512672720465,
		BaseDurationSec = 1.00,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.18,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Prone_Rifle_IdleAim = table.freeze({
		Key = "Prone_Rifle_IdleAim",
		RightAssetId = 77829122728866,
		LeftAssetId = 77829122728866,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Movement,
		FadeInSec = 0.18,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	SMG_FireRecoil = table.freeze({
		Key = "SMG_FireRecoil",
		RightAssetId = 89074011887855,
		LeftAssetId = 89074011887855,
		BaseDurationSec = 0.18,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.02,
		FadeOutSec = 0.06,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Rifle_FireRecoil = table.freeze({
		Key = "Rifle_FireRecoil",
		RightAssetId = 85726465823562,
		LeftAssetId = 85726465823562,
		BaseDurationSec = 0.28,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.02,
		FadeOutSec = 0.08,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Rifle_IdleAim = table.freeze({
		Key = "Rifle_IdleAim",
		RightAssetId = 95329154338777,
		LeftAssetId = 95329154338777,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.14,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Rifle_Reload = table.freeze({
		Key = "Rifle_Reload",
		RightAssetId = 98653969843203,
		LeftAssetId = 98653969843203,
		BaseDurationSec = 2.15,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	SMG_IdleAim = table.freeze({
		Key = "SMG_IdleAim",
		RightAssetId = 74706665799609,
		LeftAssetId = 74706665799609,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.14,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	SMG_Reload = table.freeze({
		Key = "SMG_Reload",
		RightAssetId = 121307428806652,
		LeftAssetId = 121307428806652,
		BaseDurationSec = 1.95,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Shotgun_FirePump = table.freeze({
		Key = "Shotgun_FirePump",
		RightAssetId = 129238667459849,
		LeftAssetId = 129238667459849,
		BaseDurationSec = 0.85,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.02,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Shotgun_IdleAim = table.freeze({
		Key = "Shotgun_IdleAim",
		RightAssetId = 73822841151016,
		LeftAssetId = 73822841151016,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.14,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Shotgun_Reload = table.freeze({
		Key = "Shotgun_Reload",
		RightAssetId = 94468999239165,
		LeftAssetId = 94468999239165,
		BaseDurationSec = 2.40,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Stance_StandToCrouch = table.freeze({
		Key = "Stance_StandToCrouch",
		RightAssetId = 123892436730777,
		LeftAssetId = 123892436730777,
		BaseDurationSec = 0.28,
		Looped = false,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.06,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Stance_CrouchToStand = table.freeze({
		Key = "Stance_CrouchToStand",
		RightAssetId = 98366687603896,
		LeftAssetId = 98366687603896,
		BaseDurationSec = 0.28,
		Looped = false,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.06,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Stance_StandToProne = table.freeze({
		Key = "Stance_StandToProne",
		RightAssetId = 112301914288866,
		LeftAssetId = 112301914288866,
		BaseDurationSec = 0.44,
		Looped = false,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.06,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Stance_ProneToStand = table.freeze({
		Key = "Stance_ProneToStand",
		RightAssetId = 70654501700828,
		LeftAssetId = 70654501700828,
		BaseDurationSec = 0.48,
		Looped = false,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.06,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Stance_CrouchToProne = table.freeze({
		Key = "Stance_CrouchToProne",
		RightAssetId = 85130371775443,
		LeftAssetId = 85130371775443,
		BaseDurationSec = 0.36,
		Looped = false,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.06,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Stance_ProneToCrouch = table.freeze({
		Key = "Stance_ProneToCrouch",
		RightAssetId = 99304340499571,
		LeftAssetId = 99304340499571,
		BaseDurationSec = 0.38,
		Looped = false,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.06,
		FadeOutSec = 0.10,
		HasRecoveryTail = false,
		DrivesLowerBody = true,
	}),
	Sniper_FireBolt = table.freeze({
		Key = "Sniper_FireBolt",
		RightAssetId = 94179016211628,
		LeftAssetId = 94179016211628,
		BaseDurationSec = 1.20,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.02,
		FadeOutSec = 0.12,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Sniper_IdleAim = table.freeze({
		Key = "Sniper_IdleAim",
		RightAssetId = 86374130309899,
		LeftAssetId = 86374130309899,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.16,
		FadeOutSec = 0.16,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	Sniper_Reload = table.freeze({
		Key = "Sniper_Reload",
		RightAssetId = 72802010938951,
		LeftAssetId = 72802010938951,
		BaseDurationSec = 2.60,
		Looped = false,
		Priority = Enum.AnimationPriority.Action2,
		FadeInSec = 0.08,
		FadeOutSec = 0.14,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	GS_DuelAttack_Left = table.freeze({
		Key = "GS_DuelAttack_Left",
		RightAssetId = 88139576613904,
		LeftAssetId = 88139576613904,
		BaseDurationSec = 1.12,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.18,
		HasRecoveryTail = true,
		DrivesLowerBody = true,
	}),
	GS_DuelAttack_Left_Heavy = table.freeze({
		Key = "GS_DuelAttack_Left_Heavy",
		RightAssetId = 83203865735661,
		LeftAssetId = 83203865735661,
		BaseDurationSec = 1.58,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.18,
		HasRecoveryTail = true,
		DrivesLowerBody = true,
	}),
	GS_DuelAttack_Right = table.freeze({
		Key = "GS_DuelAttack_Right",
		RightAssetId = 132214021390615,
		LeftAssetId = 132214021390615,
		BaseDurationSec = 1.12,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.18,
		HasRecoveryTail = true,
		DrivesLowerBody = true,
	}),
	GS_DuelAttack_Right_Heavy = table.freeze({
		Key = "GS_DuelAttack_Right_Heavy",
		RightAssetId = 91610011356785,
		LeftAssetId = 91610011356785,
		BaseDurationSec = 1.58,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.18,
		HasRecoveryTail = true,
		DrivesLowerBody = true,
	}),
	GS_DuelAttack_Top = table.freeze({
		Key = "GS_DuelAttack_Top",
		RightAssetId = 96242384041804,
		LeftAssetId = 96242384041804,
		BaseDurationSec = 1.12,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.18,
		HasRecoveryTail = true,
		DrivesLowerBody = true,
	}),
	GS_DuelAttack_Top_Heavy = table.freeze({
		Key = "GS_DuelAttack_Top_Heavy",
		RightAssetId = 87055102452294,
		LeftAssetId = 87055102452294,
		BaseDurationSec = 1.58,
		Looped = false,
		Priority = Enum.AnimationPriority.Action3,
		FadeInSec = 0.06,
		FadeOutSec = 0.18,
		HasRecoveryTail = true,
		DrivesLowerBody = true,
	}),
	GS_DuelGuard_Left = table.freeze({
		Key = "GS_DuelGuard_Left",
		RightAssetId = 104088637254706,
		LeftAssetId = 104088637254706,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	GS_DuelGuard_Right = table.freeze({
		Key = "GS_DuelGuard_Right",
		RightAssetId = 109494772231800,
		LeftAssetId = 109494772231800,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	GS_DuelGuard_Top = table.freeze({
		Key = "GS_DuelGuard_Top",
		RightAssetId = 140162955949267,
		LeftAssetId = 140162955949267,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	GS_DuelStance_Left = table.freeze({
		Key = "GS_DuelStance_Left",
		RightAssetId = 82982530393201,
		LeftAssetId = 82982530393201,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	GS_DuelStance_Right = table.freeze({
		Key = "GS_DuelStance_Right",
		RightAssetId = 136412950490662,
		LeftAssetId = 136412950490662,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
	GS_DuelStance_Top = table.freeze({
		Key = "GS_DuelStance_Top",
		RightAssetId = 130789241095847,
		LeftAssetId = 130789241095847,
		BaseDurationSec = 1.60,
		Looped = true,
		Priority = Enum.AnimationPriority.Action,
		FadeInSec = 0.12,
		FadeOutSec = 0.18,
		HasRecoveryTail = false,
		DrivesLowerBody = false,
	}),
})

-- Weapons with their own duel guards and attacks. The value is the clip key prefix.
local DUEL_CLIP_PREFIX: { [string]: string } = table.freeze({
	Greatsword = "GS_",
})

WeaponAnimations.Clips = CLIPS

function WeaponAnimations.GetClip(key: string): BlenderAnimClipSpec?
	return CLIPS[key]
end

function WeaponAnimations.GetFinisherClip(style: string): BlenderAnimClipSpec?
	return CLIPS["Finisher_" .. style]
end

function WeaponAnimations.HasOwnDuelClips(weaponId: string): boolean
	return DUEL_CLIP_PREFIX[weaponId] ~= nil
end

function WeaponAnimations.GetDuelGuardClip(dir: string, weaponId: string?): BlenderAnimClipSpec?
	local prefix = if weaponId then DUEL_CLIP_PREFIX[weaponId] else nil
	if prefix then
		return CLIPS[prefix .. "DuelGuard_" .. dir]
	end
	if dir == "Top" then
		return CLIPS.DuelGuard_Top
	elseif dir == "Left" then
		return CLIPS.DuelGuard_Left
	elseif dir == "Right" then
		return CLIPS.DuelGuard_Right
	end
	return nil
end

-- Hips and legs of the guard, apart from it so walking can take them over. Only weapons with their own duel clips have one.
function WeaponAnimations.GetDuelStanceClip(dir: string, weaponId: string?): BlenderAnimClipSpec?
	local prefix = if weaponId then DUEL_CLIP_PREFIX[weaponId] else nil
	return if prefix then CLIPS[prefix .. "DuelStance_" .. dir] else nil
end

function WeaponAnimations.GetDuelAttackClip(
	dir: string,
	isHeavy: boolean,
	isRiposte: boolean,
	comboStep: number,
	weaponId: string?
): BlenderAnimClipSpec?
	local prefix = if weaponId then DUEL_CLIP_PREFIX[weaponId] else nil
	if prefix then
		local ownDir = if dir == "Left" or dir == "Right" then dir else "Top"
		return CLIPS[prefix .. "DuelAttack_" .. ownDir .. (if isHeavy then "_Heavy" else "")]
	end
	if isRiposte then
		return if isHeavy then CLIPS.DuelRiposte_Heavy else CLIPS.DuelRiposte_Light
	end
	local safeDir = if dir == "Left" or dir == "Top" or dir == "Right" then dir else "Top"
	if isHeavy then
		return CLIPS["DuelAttack_" .. safeDir .. "_Heavy"]
	end
	local step = math.clamp(math.floor(comboStep), 1, 3)
	return CLIPS["DuelAttack_" .. safeDir .. "_" .. tostring(step)]
end

function WeaponAnimations.GetDuelReactionClip(kind: string): BlenderAnimClipSpec?
	if kind == "BlockRecoil" then
		return CLIPS.DuelReact_BlockRecoil
	elseif kind == "ParryRiposte" then
		return CLIPS.DuelReact_ParryDeflect
	elseif kind == "ParriedStagger" then
		return CLIPS.DuelReact_ParriedStagger
	elseif kind == "ShieldBreakStumble" then
		return CLIPS.Duel_ShieldBreakStumble
	end
	return nil
end

function WeaponAnimations.GetDuelDodgeClip(dodgeDir: string): BlenderAnimClipSpec?
	if dodgeDir == "Left" or dodgeDir == "Right" or dodgeDir == "Back" or dodgeDir == "Forward" then
		return CLIPS["DuelDodge_" .. dodgeDir]
	end
	return nil
end

function WeaponAnimations.GetDodgeRollClip(dodgeDir: string): BlenderAnimClipSpec?
	if dodgeDir == "Left" or dodgeDir == "Right" or dodgeDir == "Back" or dodgeDir == "Forward" then
		return CLIPS["DodgeRoll_" .. dodgeDir]
	end
	return nil
end

function WeaponAnimations.GetFreeFlowAttackClip(comboIndex: number): BlenderAnimClipSpec?
	if comboIndex == 1 then
		return CLIPS.FreeFlow_Slash_1
	elseif comboIndex == 2 then
		return CLIPS.FreeFlow_Slash_2
	elseif comboIndex == 3 then
		return CLIPS.FreeFlow_Slash_3
	elseif comboIndex == 4 then
		return CLIPS.FreeFlow_RunningSlash
	elseif comboIndex == 5 then
		return CLIPS.FreeFlow_JumpPlunge
	elseif comboIndex == 6 then
		return CLIPS.FreeFlow_HeavySlam
	elseif comboIndex == 7 then
		return CLIPS.FreeFlow_HeavyWhirlwind
	end
	return nil
end

function WeaponAnimations.GetFirearmIdleClip(weaponId: string): BlenderAnimClipSpec?
	if weaponId == "BlockShotgun" then
		return CLIPS.Shotgun_IdleAim
	elseif weaponId == "FrontierRifle" then
		return CLIPS.Rifle_IdleAim
	elseif weaponId == "HeavySniper" then
		return CLIPS.Sniper_IdleAim
	elseif weaponId == "BlockSMG" then
		return CLIPS.SMG_IdleAim
	elseif weaponId == "BlockPistol" then
		return CLIPS.Pistol_IdleAim
	end
	return nil
end

function WeaponAnimations.GetFirearmFireClip(weaponId: string): BlenderAnimClipSpec?
	if weaponId == "BlockShotgun" then
		return CLIPS.Shotgun_FirePump
	elseif weaponId == "FrontierRifle" then
		return CLIPS.Rifle_FireRecoil
	elseif weaponId == "HeavySniper" then
		return CLIPS.Sniper_FireBolt
	elseif weaponId == "BlockSMG" then
		return CLIPS.SMG_FireRecoil
	elseif weaponId == "BlockPistol" then
		return CLIPS.Pistol_FireRecoil
	end
	return nil
end

function WeaponAnimations.GetFirearmReloadClip(weaponId: string): BlenderAnimClipSpec?
	if weaponId == "BlockShotgun" then
		return CLIPS.Shotgun_Reload
	elseif weaponId == "FrontierRifle" then
		return CLIPS.Rifle_Reload
	elseif weaponId == "HeavySniper" then
		return CLIPS.Sniper_Reload
	elseif weaponId == "BlockSMG" then
		return CLIPS.SMG_Reload
	elseif weaponId == "BlockPistol" then
		return CLIPS.Pistol_Reload
	end
	return nil
end

function WeaponAnimations.GetFirearmEquipClip(): BlenderAnimClipSpec?
	return CLIPS.Gun_EquipDraw
end

function WeaponAnimations.GetMedicalClip(itemId: string): BlenderAnimClipSpec?
	if itemId == "Bandage" then
		return CLIPS.Med_ApplyBandage
	elseif itemId == "Splint" then
		return CLIPS.Med_ApplySplint
	elseif itemId == "FieldMedkit" then
		return CLIPS.Med_UseMedkit
	end
	return nil
end

function WeaponAnimations.GetSurvivalWorldClip(actionKey: string): BlenderAnimClipSpec?
	if actionKey == "FocusScan" then
		return CLIPS.Hunt_FocusScanPulse
	elseif actionKey == "PickUpDrop" then
		return CLIPS.Hunt_PickUpDrop
	elseif actionKey == "CarveMonster" then
		return CLIPS.Hunt_CarveMonster
	end
	return nil
end

function WeaponAnimations.GetDownedLoopClip(actionKind: string): BlenderAnimClipSpec?
	if actionKind == "Revive" then
		return CLIPS.Downed_ReviveKneel
	elseif actionKind == "Rob" then
		return CLIPS.Downed_RobSearch
	end
	return nil
end

function WeaponAnimations.GetCarryClip(stage: string): BlenderAnimClipSpec?
	if stage == "PickUp" then
		return CLIPS.Carry_PickUp
	elseif stage == "WalkLoop" then
		return CLIPS.Carry_WalkLoop
	end
	return nil
end

function WeaponAnimations.GetLimbReattachClip(isSelf: boolean): BlenderAnimClipSpec?
	return if isSelf then CLIPS.Limb_ReattachSelf else CLIPS.Limb_ReattachAlly
end

function WeaponAnimations.GetMeleeHandSwapClip(toLeftHand: boolean): BlenderAnimClipSpec?
	return if toLeftHand then CLIPS.Melee_HandSwap_RtoL else CLIPS.Melee_HandSwap_LtoR
end

function WeaponAnimations.GetAlsClip(alsKey: string): BlenderAnimClipSpec?
	return CLIPS["ALS_" .. alsKey] or CLIPS[alsKey]
end

function WeaponAnimations.ResolveAssetId(clip: BlenderAnimClipSpec, leftHanded: boolean): number
	local id = if leftHanded and clip.LeftAssetId > 0 then clip.LeftAssetId else clip.RightAssetId
	if typeof(id) == "number" and id > 0 then
		return id
	end
	return 0
end

return table.freeze(WeaponAnimations)
