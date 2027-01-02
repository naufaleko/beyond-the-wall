--!strict

export type ZoneId =
	"SafeShelter"
	| "Ring1Perimeter"
	| "Ring2Villages"
	| "Ring3GroundZero"
	| "SmugglerCamp"

export type ZoneDefinition = {
	Id: ZoneId,
	DisplayName: string,
	ShortLabel: string,
	DangerRing: number,
	Priority: number,
	PvpEnabled: boolean,
	WatchtowerProtected: boolean,
	PassiveHealRate: number,
	RefillsMedical: boolean,
	AllowsPerkSwap: boolean,
	BadgeColor: Color3,
}

export type MasteryTrack = "Breaker" | "Medic" | "Scout" | "Warden" | "Artisan"

export type AgentStatId = "VIT" | "END" | "STR" | "PRC" | "AGI" | "RES" | "COM" | "TAC"

export type AgentStatAllocation = {
	VIT: number,
	END: number,
	STR: number,
	PRC: number,
	AGI: number,
	RES: number,
	COM: number,
	TAC: number,
}

export type WeaponCalibrationId = "Standard" | "Lightweight" | "ArmorCracker" | "Stabilized" | "Overcharged"

export type ArmorSlotId = "Head" | "Chest" | "Arms" | "Legs"

export type WeaponModSlot = "Muzzle" | "Optic" | "Core"

export type WeaponModLoadout = {
	Muzzle: string?,
	Optic: string?,
	Core: string?,
}

export type BackpackSnapshot = {
	HotbarWeapons: { string },
	ReserveWeapons: { string },
	AmmoReserve: { [string]: number },
	OwnedWeapons: { [string]: boolean },
	MonsterLoot: { [string]: number },
	UnsecuredLoot: { [string]: number }?,
	EquippedArmor: { [ArmorSlotId]: string },
	OwnedArmor: { [string]: boolean },
	WeaponUpgrades: { [string]: number }?,
	WeaponCalibrations: { [string]: WeaponCalibrationId }?,
	OwnedWeaponMods: { [string]: boolean }?,
	WeaponMods: { [string]: WeaponModLoadout }?,
}

export type MasteryTrackProgress = {
	Level: number,
	Xp: number,
	NextLevelXp: number,
}

export type MasterySnapshot = {
	Tracks: { [MasteryTrack]: MasteryTrackProgress },
	ActivePerks: { string },
	UnlockedNodes: { string }?,
	MasteryPointsAvailable: number?,
	MasteryPointsTotal: number?,
	AgentLevel: number,
	AgentXp: number,
	AgentNextXp: number,
	StatPointsAvailable: number,
	StatPointsTotal: number,
	Stats: AgentStatAllocation,
}

export type MasteryBonuses = {
	TearPowerMult: number,
	ReviveSpeedMult: number,
	SplintHealBonus: number,
	FocusRangeMult: number,
	BountyGoldMult: number,
	CarveBonusChance: number,
	ReloadSpeedMult: number,
	CoreStaggerMult: number,
	MedkitHealsBrokenLegs: boolean,
	TrackScanner: boolean,
	ShockwaveSmash: boolean,
	AdrenalineTriage: boolean,
	WardenMomentum: boolean,
	SalvageRecycler: boolean,
	GunRecoilMult: number,
	CoreCritBonusMult: number,
	BanditDamageReduction: number,
	MedCapacityBonus: number,
	ArmorEfficiencyMult: number,
	MaxVitalityAdd: number,
	BleedResistMult: number,
	MaxStaminaAdd: number,
	FractureResistMult: number,
	MeleeDamageMult: number,
	WeakpointDamageMult: number,
	MoveSpeedMult: number,
	DodgeStaminaMult: number,
	-- Overhaul Mastery Crafting, Modular & Special Skill bonuses
	ForgeCostMult: number,
	UpgradeCostMult: number,
	AmmoYieldMult: number,
	RefineDoubleChance: number,
	FreeCraftRefundChance: number,
	SkillCorePotencyMult: number,
	SkillCooldownMult: number,
	SkillBlastRadiusMult: number,
	PostureBreakMult: number,
	CanCraftRing2Special: boolean,
	CanCraftRing3Special: boolean,
	CanCraftWeaponMods: boolean,
	CanCraftSkillCores: boolean,
	CanProcessRaw: boolean,
	-- Expanded 8-stat scaling & 5/10/15/20 Breakpoint modifiers
	StaminaRegenMult: number,
	SprintStaminaMult: number,
	HeavyAttackDamageMult: number,
	WeaponSwapSpeedMult: number,
	ThrowablePowerMult: number,
	StumbleResistMult: number,
	BlockPostureDamageMult: number,
	RagdollRecoverySpeedMult: number,
	NoiseRadiusMult: number,
	FieldActionSpeedMult: number,
	UnsecuredBagBonus: number,
	LimbHealthMult: number,
	MedHealMult: number,
	ArmorPierceBonus: number,
	DodgeRollIFrameAdd: number,
	BpVitLastStand: boolean,
	BpVitUndying: boolean,
	BpEndInjuredRegen: boolean,
	BpEndSecondWind: boolean,
	BpStrMicroStumble: boolean,
	BpStrColossus: boolean,
	BpPrcExposedMark: boolean,
	BpPrcDeadeye: boolean,
	BpAgiPerfectDodgeHaste: boolean,
	BpAgiPhantomStep: boolean,
	BpResPlateCdReset: boolean,
	BpResOverdrivePulse: boolean,
	BpComParryRefill: boolean,
	BpComUnshakeable: boolean,
	BpTacGhostQuartermaster: boolean,
}

export type MedicalItemId = "Bandage" | "Splint" | "FieldMedkit"

export type MedicalItemDef = {
	Id: MedicalItemId,
	DisplayName: string,
	HotkeyLabel: string,
	StartingCount: number,
	MaxCount: number,
	CooldownSec: number,
	AllyRangeStuds: number,
	VitalityRestore: number,
	LimbHealAmount: number,
	StopsBleeding: boolean,
	HealsBrokenLegs: boolean,
	MedicXpReward: number,
}

export type MedicalCounts = {
	Bandage: number,
	Splint: number,
	FieldMedkit: number,
}

export type DownedState = "None" | "Crawl" | "AgonyCurl"

export type DownedAction = "Revive" | "Carry" | "Drop" | "Rob" | "Execute"

export type CrimeKind = "Assault" | "Robbery" | "Murder"

export type CrimeState = {
	WantedLevel: number,
	BountyGold: number,
	GoldBalance: number,
	IsOutlaw: boolean,
}

export type WitnessAlertPayload = {
	AlertId: string,
	SuspectName: string,
	SuspectUserId: number,
	CrimeKind: CrimeKind,
	DurationSec: number,
}

export type CombatHooks = {
	IsPvpAllowed: ((attackerChar: Model, victimChar: Model) -> boolean)?,
	OnAttackLanded: ((attacker: Player, victimChar: Model, damage: number, isLethal: boolean) -> ())?,
	GetReloadSpeedMult: ((player: Player) -> number)?,
	GetReserveAmmo: ((player: Player, ammoType: string) -> number)?,
	ConsumeReserveAmmo: ((player: Player, ammoType: string, requested: number) -> number)?,
	OnGunshotNoise: ((shooter: Player, origin: Vector3, radiusStuds: number, weaponId: string) -> ())?,
	OnCloseMeleeHitShooter: ((victimChar: Model, attackerPos: Vector3) -> ())?,
	TryGrazeBulletOnGuard: ((victimChar: Model, shooterPos: Vector3, ammoType: string) -> (boolean, number))?,
}

export type GuardDirection = "Left" | "Top" | "Right"

export type DuelActionKind =
	"LockOn"
	| "Unlock"
	| "Guard"
	| "Attack"
	| "Parry"
	| "Dodge"
	| "QuickDodge"
	| "SprintState"
	| "WalkToggle"

export type DuelEventKind =
	"AttackStart"
	| "BlockClash"
	| "ParrySuccess"
	| "DodgeEvade"
	| "AttackHit"
	| "StaminaSync"

export type MonsterSpeciesId =
	"StalkerHound"
	| "NocturnalAlphaHound"
	| "RukoLurker"
	| "CiliwungCrawler"
	| "WendigoWalker"
	| "ArmoredBehemoth"
	| "CinderGoliath"

export type MonsterComponentKind = "ArmorPlate" | "WeakpointCore" | "ElementalSac" | "LegTendon"

export type MonsterHitOutcome = "Body" | "Deflect" | "Tear" | "Crit" | "Detonate" | "Cripple"

export type MonsterEventKind =
	"HitFeedback"
	| "PartTorn"
	| "SacDetonate"
	| "LegCripple"
	| "Telegraph"
	| "TelegraphCancel"
	| "PerfectDodge"
	| "Aggro"
	| "AttackImpact"
	| "SlamFx"
	| "AcidSpit"
	| "AcidSplash"
	| "MonsterDeath"
	| "Carved"
	| "DropPicked"
	| "PartyScanShare"

export type DownedEventKind =
	"FinisherStart"
	| "FinisherImpact"
	| "FinisherHeal"
	| "FinisherCancel"
	| "Revived"
	| "Robbed"

export type CharacterLoopAudioKind = "None" | "Revive" | "CarveMonster" | "Rob" | "Reattach"

export type SurvivalRemoteBundle = {
	Folder: Folder,
	ZoneChanged: RemoteEvent,
	MasterySync: RemoteEvent,
	EquipPerksRequest: RemoteEvent,
	MedicalUse: RemoteEvent,
	ReloadRequest: RemoteEvent,
	MeleeSwing: RemoteEvent,
	MeleeVisual: RemoteEvent,
	DuelAction: RemoteEvent,
	DuelEvent: RemoteEvent,
	DownedInteract: RemoteEvent,
	LimbReattach: RemoteEvent,
	WitnessAlert: RemoteEvent,
	ReportBandit: RemoteEvent,
	BountySync: RemoteEvent,
	SurvivalToast: RemoteEvent,
	MonsterScan: RemoteEvent,
	MonsterEvent: RemoteEvent,
	StatAdjustRequest: RemoteEvent,
	BackpackAction: RemoteEvent,
	BackpackSync: RemoteEvent,
	TerminalState: RemoteEvent?,
	DevToolsAction: RemoteEvent?,
	ProfileSettingsSync: RemoteEvent?,
}

export type SavedSettingsData = {
	PerfPreset: string,
	Sensitivity: number,
	CombatSfx: number,
	AmbienceSfx: number,
}

export type SavedWorldResume = {
	X: number,
	Y: number,
	Z: number,
	Yaw: number,
}

export type SavedBodyData = {
	Vitality: number,
	VitalityFloor: number,
	LimbHealth: { [string]: number },
	SeveredLimbs: { string },
}

local SurvivalTypes = {}

-- Canonical attribute keys shared across server services and client UI/VFX
SurvivalTypes.Attributes = table.freeze({
	CurrentZone = "SurvivalZoneId",
	DangerRing = "SurvivalDangerRing",
	WantedLevel = "SurvivalWantedLevel",
	BountyGold = "SurvivalBountyGold",
	GoldBalance = "SurvivalGoldBalance",
	IsCarrying = "SurvivalIsCarrying",
	CarryingTargetName = "SurvivalCarryingTarget",
	CarryArmSide = "SurvivalCarryArmSide",
	BeingCarriedBy = "SurvivalBeingCarriedBy",
	BeingTreatedBy = "SurvivalBeingTreatedBy",
	PainStumbleUntil = "SurvivalPainStumbleUntil",
	DownedLockOwner = "SurvivalDownedLockOwner",
	BleedOutSec = "SurvivalBleedOutSec",
	LastReviveGivenAt = "SurvivalLastReviveGivenAt",
	DownedState = "SurvivalDownedState",
	DownedRobbed = "SurvivalDownedRobbed",
	DownedActorAction = "SurvivalDownedActorAction",
	FinisherActive = "SurvivalFinisherActive",
	MeleeHand = "SurvivalMeleeHand",
	GuardBroken = "SurvivalGuardBroken",
	CarryingLimbRegion = "SurvivalCarryingLimbRegion",
	CarryingLimbOwnerName = "SurvivalCarryingLimbOwner",
	CarryingLimbRootPart = "SurvivalCarryingLimbRoot",
	CarryingLimbExpiresAt = "SurvivalCarryingLimbExpires",
	SeveredPieceId = "SeveredPieceId",
	SeveredPieceRegion = "SeveredPieceRegion",
	SeveredPieceRootLimb = "SeveredPieceRootLimb",
	SeveredPieceOwnerName = "SeveredPieceOwnerName",
	SeveredPieceExpiresAt = "SeveredPieceExpiresAt",
	SeveredPieceHeldBy = "SeveredPieceHeldBy",
	AmmoInMag = "AmmoInMag",
	IsReloading = "IsReloading",
	MedicalBandageCount = "MedicalBandageCount",
	MedicalSplintCount = "MedicalSplintCount",
	MedicalMedkitCount = "MedicalMedkitCount",
	MedicalActionItem = "SurvivalMedicalActionItem",
	MedicalActionEndsAt = "SurvivalMedicalActionEndsAt",
	MedicalActionSeq = "SurvivalMedicalActionSeq",
	CarvingMonster = "SurvivalCarvingMonster",
	PartyId = "SurvivalPartyId",
	DuelGuard = "SurvivalDuelGuard",
	DuelStamina = "SurvivalDuelStamina",
	DuelOos = "SurvivalDuelOos",
	DuelExhaustUntil = "SurvivalDuelExhaustUntil",
	DuelLockedOn = "SurvivalDuelLockedOn",
	IsDuelistNpc = "SurvivalIsDuelistNpc",
	IsMonster = "IsMonster",
	MonsterId = "MonsterId",
	MonsterSpecies = "MonsterSpecies",
	MonsterDisplayName = "MonsterDisplayName",
	MonsterDangerRing = "MonsterDangerRing",
	MonsterZoneLabel = "MonsterZoneLabel",
	MonsterHealth = "MonsterHealth",
	MonsterMaxHealth = "MonsterMaxHealth",
	MonsterAlive = "MonsterAlive",
	MonsterArmorIntact = "MonsterArmorIntact",
	MonsterArmorTotal = "MonsterArmorTotal",
	MonsterCoreExposed = "MonsterCoreExposed",
	MonsterSacDestroyed = "MonsterSacDestroyed",
	MonsterTendonsIntact = "MonsterTendonsIntact",
	MonsterTendonsTotal = "MonsterTendonsTotal",
	MonsterCrippled = "MonsterCrippled",
	MonsterStaggeredUntil = "MonsterStaggeredUntil",
	MonsterTelegraphState = "MonsterTelegraphState",
	MonsterMoveSpeed = "MonsterMoveSpeed",
	MonsterSlowUntil = "MonsterSlowUntil",
	MonsterPatrolHabit = "MonsterPatrolHabit",
	MonsterComponentId = "MonsterComponentId",
	MonsterComponentKind = "MonsterComponentKind",
	MonsterComponentHp = "MonsterComponentHp",
	MonsterComponentMaxHp = "MonsterComponentMaxHp",
	MonsterComponentBroken = "MonsterComponentBroken",
	MonsterDropMaterialId = "MonsterDropMaterialId",
	MonsterDropTier = "MonsterDropTier",
	PerfectDodgeUntil = "SurvivalPerfectDodgeUntil",
	IsSprinting = "SurvivalIsSprinting",
	IsWalkToggled = "SurvivalIsWalkToggled",
	AgentLevel = "SurvivalAgentLevel",
	AgentXp = "SurvivalAgentXp",
	AgentNextXp = "SurvivalAgentNextXp",
	MaxVitality = "SurvivalMaxVitality",
	MaxStamina = "SurvivalMaxStamina",
	ArmorMitigationHead = "SurvivalArmorMitHead",
	ArmorMitigationChest = "SurvivalArmorMitChest",
	ArmorMitigationArms = "SurvivalArmorMitArms",
	ArmorMitigationLegs = "SurvivalArmorMitLegs",
	ArmorTotalPct = "SurvivalArmorTotalPct",
	GunRecoilMult = "SurvivalGunRecoilMult",
	ReserveAmmoLight = "ReserveAmmoLight",
	ReserveAmmoShell = "ReserveAmmoShell",
	ReserveAmmoHeavy = "ReserveAmmoHeavy",
	ReserveAmmoAntiMateriel = "ReserveAmmoAntiMateriel",
	AdrenalineSuppressUntil = "SurvivalAdrenalineUntil",
	LeftArmHealthRatio = "SurvivalLeftArmRatio",
	InMenuTerminal = "SurvivalInMenuTerminal",
	RightArmHealthRatio = "SurvivalRightArmRatio",
	CqbAimPunchSeq = "SurvivalCqbAimPunchSeq",
	UnsecuredSalvageCount = "SurvivalUnsecuredSalvageCount",
	SprintGearClank = "SurvivalSprintGearClank",
	SuppressorShots = "SurvivalSuppressorShots",
	ThrowableDecoyCount = "SurvivalDecoyCanCount",
	ThrowableAcidCount = "SurvivalAcidVialCount",
	ActiveThrowableKind = "SurvivalActiveThrowable",
	PryingSalvageEndsAt = "SurvivalPryingEndsAt",
	MonsterAcidSoftenedUntil = "MonsterAcidSoftenedUntil",
	SalvageCacheId = "SalvageCacheId",
	SalvageCacheDepletedUntil = "SalvageCacheDepletedUntil",
	IsSalvageCache = "IsSalvageCache",
	IsArtisanWorkbench = "IsArtisanWorkbench",
	CombatTagEndsAt = "SurvivalCombatTagEndsAt",
	ProfileLoaded = "SurvivalProfileLoaded",
	ProfileStoreScope = "SurvivalProfileScope",
	ResumePos = "SurvivalResumePos",
	LoadingActive = "SurvivalLoadingActive",
})

return table.freeze(SurvivalTypes)
