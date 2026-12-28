--!strict

export type SoundBusName =
	"SG_Weapons"
	| "SG_MeleeDuel"
	| "SG_Monsters"
	| "SG_Vitals"
	| "SG_UI"
	| "SG_Ambience"

export type RollOffPreset = {
	Min: number,
	Max: number,
}

local SoundAssets = {}

SoundAssets.BusList = table.freeze({
	"SG_Weapons",
	"SG_MeleeDuel",
	"SG_Monsters",
	"SG_Vitals",
	"SG_UI",
	"SG_Ambience",
}) :: { SoundBusName }

SoundAssets.BusDefaultVolumes = table.freeze({
	SG_Weapons = 1.0,
	SG_MeleeDuel = 1.0,
	SG_Monsters = 0.55,
	SG_Vitals = 1.0,
	SG_UI = 1.0,
	SG_Ambience = 1.0,
})

-- Open frontier PvPvE requires gunfire to carry across zones (240 studs) while reload foley stays intimate
SoundAssets.RollOff = table.freeze({
	Gunfire = table.freeze({ Min = 20, Max = 240 }) :: RollOffPreset,
	MonsterHeavy = table.freeze({ Min = 12, Max = 115 }) :: RollOffPreset,
	MonsterMedium = table.freeze({ Min = 10, Max = 80 }) :: RollOffPreset,
	CombatClose = table.freeze({ Min = 14, Max = 78 }) :: RollOffPreset,
	LootDrop = table.freeze({ Min = 10, Max = 68 }) :: RollOffPreset,
	FoleyClose = table.freeze({ Min = 8, Max = 48 }) :: RollOffPreset,
	TacticalFoley = table.freeze({ Min = 8, Max = 44 }) :: RollOffPreset,
})

-- Pre-verified in Studio (IsLoaded == true, TimeLength > 0) to guarantee zero broken or private audio assets
SoundAssets.Ids = table.freeze({
	Swish = "rbxassetid://9119749145",
	HeavyWhoosh = "rbxassetid://9119736978",
	MetalHitA = "rbxassetid://9119746598",
	MetalHitB = "rbxassetid://9119746751",
	MetalImpact = "rbxassetid://9119747120",
	MetalDuel = "rbxassetid://9119746597",
	SteelDraw = "rbxassetid://9119742466",
	SteelShift = "rbxassetid://9119747260",
	ShieldBreakMetal = "rbxassetid://9119727131",
	FleshSlashA = "rbxassetid://9114485305",
	FleshSlashB = "rbxassetid://9114485293",
	FleshSlashC = "rbxassetid://9114484779",
	FleshSlashD = "rbxassetid://9114484999",
	FleshStabA = "rbxassetid://9114486900",
	FleshStabB = "rbxassetid://9114487171",
	SquishyBoneA = "rbxassetid://9119559518",
	SquishyBoneB = "rbxassetid://9119560180",
	BoneCrack = "rbxassetid://9113542363",
	BootKickA = "rbxassetid://9113531458",
	BootKickB = "rbxassetid://9113531280",
	BodyImpact = "rbxassetid://9113524242",
	BodyThudHeavy = "rbxassetid://9117970193",
	BodyThudCrack = "rbxassetid://9117971499",

	HeartbeatLoop = "rbxassetid://9043365993",
	EkgBeep = "rbxasset://sounds/electronicpingshort.wav",
	BreathExhale = "rbxassetid://9113585960",
	BreathGasp = "rbxassetid://9114556203",

	PistolFireA = "rbxassetid://9117396996",
	PistolFireB = "rbxassetid://9117402631",
	ShotgunFireCore = "rbxassetid://136216209294970",
	ShotgunFireHeavyA = "rbxassetid://9112912106",
	ShotgunFireHeavyB = "rbxassetid://9118174539",
	SMGFireA = "rbxassetid://9114692006",
	SMGFireB = "rbxassetid://9114694481",
	GunMechSnap = "rbxassetid://9119135796",
	GunOutdoorTail = "rbxassetid://9112910397",
	FinisherGunExec = "rbxassetid://9112912106",
	GunDryFire = "rbxassetid://103900362811995",
	GunEquip = "rbxassetid://9113215550",
	GunLatchClick = "rbxassetid://9116320625",
	GunMagOut = "rbxassetid://70864271923977",
	GunMagIn = "rbxassetid://9117396156",
	GunMagSlap = "rbxassetid://119741603094824",
	GunShellInsert = "rbxassetid://128059899217728",
	GunSlideRack = "rbxassetid://123026044968461",
	GunBoltSlap = "rbxassetid://128692614156118",
	ShotgunPumpBack = "rbxassetid://110716393748016",
	ShotgunPumpForward = "rbxassetid://120806763706176",
	GunTacticalTopUp = "rbxassetid://9117396464",
	ShellCasingDrop = "rbxassetid://9113631437",

	BulletHitFleshA = "rbxassetid://108077049514411",
	BulletHitFleshB = "rbxassetid://95492961747033",
	BulletHitFleshC = "rbxassetid://3092866899",
	BulletClothTapA = "rbxassetid://9113534712",
	BulletClothTapB = "rbxassetid://9113534372",
	BulletClothTapC = "rbxassetid://9113534325",
	BulletVestCoat = "rbxassetid://9119313397",
	BulletHitHeadshotLatch = "rbxassetid://9116728377",
	BulletHitMetal = "rbxassetid://9113634061",
	BulletMetalPingA = "rbxassetid://7842407284",
	BulletMetalPingB = "rbxassetid://7842407959",
	BulletHitMetalScatter = "rbxassetid://9116684884",
	BulletHitDirtStoneA = "rbxassetid://9118598279",
	BulletHitDirtStoneB = "rbxassetid://9118598469",
	BulletDirtCrispA = "rbxassetid://74179101862675",
	BulletDirtCrispB = "rbxassetid://72423161893546",
	BulletHitPlaster = "rbxassetid://9120483953",
	BulletHitWood = "rbxassetid://9125992732",
	BulletWoodSnap = "rbxassetid://9120962232",

	HitTorsoRibcage = "rbxassetid://9118167346",
	HitTorsoGutA = "rbxassetid://9114482141",
	HitTorsoGutB = "rbxassetid://9114482300",
	HitTorsoForceful = "rbxassetid://9113510182",
	HitLimbNarrowA = "rbxassetid://9113516204",
	HitLimbNarrowB = "rbxassetid://9113516192",
	HitLimbMetalFlesh = "rbxassetid://9113515107",
	ShotgunConcussSubA = "rbxassetid://9116973350",
	ShotgunConcussSubB = "rbxassetid://9116973593",
	ShotgunGoreBurst = "rbxassetid://9120572959",
	ShotgunDebrisBlast = "rbxassetid://9114086657",
	DownedEkgFlatline = "rbxassetid://172905796",

	MonsterFocusScan = "rbxassetid://9125981390",
	MonsterFocusWhoosh = "rbxassetid://9119736978",
	MonsterDodgeFlash = "rbxassetid://9119436411",
	MonsterPerfectDodge = "rbxassetid://9119749145",
	MonsterWeaponArmClunk = "rbxassetid://9116545827",
	MonsterDeflect = "rbxassetid://9116713490",
	MonsterBodyHit = "rbxassetid://9117970193",
	MonsterPartTear = "rbxassetid://9116547480",
	MonsterPartTearHeavy = "rbxassetid://9116546594",
	MonsterWeakpointCrit = "rbxassetid://9119991930",
	MonsterAcidDetonate = "rbxassetid://9119991629",
	MonsterAcidSpit = "rbxassetid://9119991930",
	MonsterAcidSplash = "rbxassetid://9119991629",
	MonsterLegCripple = "rbxassetid://9113542363",
	MonsterCarve = "rbxassetid://9114485293",

	HoundAggro = "rbxassetid://9120788137",
	HoundTelegraphMelee = "rbxassetid://9120788992",
	HoundTelegraphSpit = "rbxassetid://9120788992",
	HoundBiteSnap = "rbxassetid://9125467298",
	HoundTeethSnap = "rbxassetid://9119055432",
	HoundDeath = "rbxassetid://9120788137",
	HoundFootstepFront = "rbxassetid://9125467584",
	HoundFootstepRear = "rbxassetid://9125467704",

	BehemothAggro = "rbxassetid://9117733732",
	BehemothBellow = "rbxassetid://9113627540",
	BehemothTelegraphMelee = "rbxassetid://9117733910",
	BehemothTelegraphCharge = "rbxassetid://9113630137",
	BehemothScrapeDirt = "rbxassetid://9118617342",
	BehemothTelegraphSpit = "rbxassetid://9113636490",
	BehemothGroanShort = "rbxassetid://9113636491",
	BehemothGroundSlam = "rbxassetid://9118612665",
	BehemothHornImpact = "rbxassetid://9116546594",
	BehemothDeath = "rbxassetid://9113980319",
	BehemothFootstepHeavy = "rbxassetid://9125965053",
	BehemothArmorClank = "rbxassetid://9125682925",

	MedGauzeTearA = "rbxassetid://9113827551",
	MedGauzeTearB = "rbxassetid://9113827415",
	MedClothCinch = "rbxassetid://9113836933",
	MedVelcroStrapA = "rbxassetid://9113826891",
	MedVelcroStrapB = "rbxassetid://9113826866",
	MedSplintWood = "rbxassetid://9125407240",
	MedCaseLatch = "rbxassetid://9125700984",
	MedZipperFast = "rbxassetid://9121004042",
	MedAutoinjectStim = "rbxassetid://76630444692350",
	MedAirBurstShort = "rbxassetid://9113418284",
	MedSurgicalStapler = "rbxassetid://9113075730",
	MedPneumaticSnap = "rbxassetid://9117052450",

	TraumaBoneFracture = "rbxassetid://9113542694",
	TraumaCartilageRip = "rbxassetid://9113734636",

	FoleySatchelRummageA = "rbxassetid://9113241615",
	FoleySatchelRummageB = "rbxassetid://9113242193",
	FoleyCoinsPouch = "rbxassetid://9113849162",
	FoleyChainRattle = "rbxassetid://9113760542",
	FoleyGearBuckles = "rbxassetid://9113468621",

	LootScrapDropA = "rbxassetid://9116760774",
	LootScrapDropB = "rbxassetid://9116755129",
	LootScrapGrab = "rbxassetid://9113759193",
})

return table.freeze(SoundAssets)
