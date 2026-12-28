--!strict

local SurvivalTypes = require(script.Parent:WaitForChild("SurvivalTypes"))

type MasteryTrack = SurvivalTypes.MasteryTrack
type MasteryBonuses = SurvivalTypes.MasteryBonuses
type AgentStatId = SurvivalTypes.AgentStatId
type AgentStatAllocation = SurvivalTypes.AgentStatAllocation

export type PerkDefinition = {
	Id: string,
	Track: MasteryTrack,
	Tier: number,
	NodeCode: string,
	UnlockLevel: number,
	DisplayName: string,
	Description: string,
	PrerequisitePerkId: string?,
	TearPowerAdd: number?,
	ReviveSpeedAdd: number?,
	SplintHealAdd: number?,
	FocusRangeAdd: number?,
	BountyGoldAdd: number?,
	CarveBonusAdd: number?,
	ReloadSpeedAdd: number?,
	CoreStaggerAdd: number?,
	MedkitHealsBrokenLegs: boolean?,
	TrackScanner: boolean?,
	ShockwaveSmash: boolean?,
	AdrenalineTriage: boolean?,
	WardenMomentum: boolean?,
	SalvageRecycler: boolean?,
	GunRecoilMultDelta: number?,
	CoreCritBonusAdd: number?,
	BanditDamageReductionAdd: number?,
	MedCapacityBonusAdd: number?,
	ArmorEfficiencyAdd: number?,
}

export type StatDefinition = {
	Id: AgentStatId,
	DisplayName: string,
	ShortCode: string,
	PerPointSummary: string,
	MaxPoints: number,
}

local MasteryConfig = {}

MasteryConfig.MaxLevel = 20
MasteryConfig.MaxAgentLevel = 30
MasteryConfig.MaxActivePerks = 2

-- Stat point progression economy: 5 starter SP + 2 SP per Agent Level + 2 SP per Mastery Track Level
MasteryConfig.StarterStatPoints = 5
MasteryConfig.StatPointsPerAgentLevel = 2
MasteryConfig.StatPointsPerMasteryLevel = 2
MasteryConfig.MaxPointsPerStat = 15

MasteryConfig.TrackList = table.freeze({
	"Breaker",
	"Medic",
	"Scout",
	"Warden",
	"Artisan",
}) :: { MasteryTrack }

MasteryConfig.TrackSet = table.freeze({
	Breaker = true,
	Medic = true,
	Scout = true,
	Warden = true,
	Artisan = true,
})

MasteryConfig.StatOrder = table.freeze({
	"VIT",
	"END",
	"STR",
	"PRC",
	"AGI",
}) :: { AgentStatId }

MasteryConfig.StatSet = table.freeze({
	VIT = true,
	END = true,
	STR = true,
	PRC = true,
	AGI = true,
})

MasteryConfig.StatDefinitions = table.freeze({
	VIT = table.freeze({
		Id = "VIT",
		DisplayName = "Vitality",
		ShortCode = "VIT",
		PerPointSummary = "+4 Max Vitality & -3% Bleed Rate",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	END = table.freeze({
		Id = "END",
		DisplayName = "Endurance",
		ShortCode = "END",
		PerPointSummary = "+5 Max Stamina & -2.5% Limb Fracture DMG",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	STR = table.freeze({
		Id = "STR",
		DisplayName = "Strength",
		ShortCode = "STR",
		PerPointSummary = "+4% Melee Damage & +4% Armor TearPower",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	PRC = table.freeze({
		Id = "PRC",
		DisplayName = "Precision",
		ShortCode = "PRC",
		PerPointSummary = "+4% Weakpoint Crit & +2% Reload Speed",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	AGI = table.freeze({
		Id = "AGI",
		DisplayName = "Agility",
		ShortCode = "AGI",
		PerPointSummary = "+2% Move/Sprint Speed & -3% Dodge Stamina",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
})

-- 15-node 3-Tier Connected Mastery Skill Tree across all 5 Frontier disciplines
MasteryConfig.Perks = table.freeze({
	-- BREAKER BRANCH (Tier I -> II -> III)
	ArmorShatter = table.freeze({
		Id = "ArmorShatter",
		Track = "Breaker",
		Tier = 1,
		NodeCode = "BRK-I",
		UnlockLevel = 1,
		DisplayName = "Armor Shatter",
		Description = "+25% TearPower against monster armor plates.",
		TearPowerAdd = 0.25,
	}) :: PerkDefinition,
	ShockwaveSmash = table.freeze({
		Id = "ShockwaveSmash",
		Track = "Breaker",
		Tier = 2,
		NodeCode = "BRK-SHK",
		UnlockLevel = 2,
		PrerequisitePerkId = "ArmorShatter",
		DisplayName = "Shockwave Smash",
		Description = "Breaking any monster armor or tendon triggers a shockwave (+0.85s stagger & +18 blast DMG) and +20% TearPower.",
		TearPowerAdd = 0.20,
		ShockwaveSmash = true,
	}) :: PerkDefinition,
	ConcussiveImpact = table.freeze({
		Id = "ConcussiveImpact",
		Track = "Breaker",
		Tier = 2,
		NodeCode = "BRK-II",
		UnlockLevel = 3,
		PrerequisitePerkId = "ArmorShatter",
		DisplayName = "Concussive Impact",
		Description = "+20% Core stagger duration & +15% TearPower.",
		TearPowerAdd = 0.15,
		CoreStaggerAdd = 0.20,
	}) :: PerkDefinition,
	TitanBreaker = table.freeze({
		Id = "TitanBreaker",
		Track = "Breaker",
		Tier = 3,
		NodeCode = "BRK-III",
		UnlockLevel = 5,
		PrerequisitePerkId = "ConcussiveImpact",
		DisplayName = "Titan Breaker",
		Description = "Keystone: +40% TearPower & +25% Core stagger duration.",
		TearPowerAdd = 0.40,
		CoreStaggerAdd = 0.25,
	}) :: PerkDefinition,

	-- MEDIC BRANCH (Tier I -> II -> III)
	CombatTriage = table.freeze({
		Id = "CombatTriage",
		Track = "Medic",
		Tier = 1,
		NodeCode = "MED-I",
		UnlockLevel = 1,
		DisplayName = "Combat Triage",
		Description = "Revive downed allies 1.8x faster and stop bleeding immediately.",
		ReviveSpeedAdd = 0.80,
	}) :: PerkDefinition,
	AdrenalineTriage = table.freeze({
		Id = "AdrenalineTriage",
		Track = "Medic",
		Tier = 2,
		NodeCode = "MED-AUR",
		UnlockLevel = 2,
		PrerequisitePerkId = "CombatTriage",
		DisplayName = "Adrenaline Triage",
		Description = "Reviving an ally restores +35 Stamina to both players and adds +30% Revive speed.",
		ReviveSpeedAdd = 0.30,
		AdrenalineTriage = true,
	}) :: PerkDefinition,
	BoneSetter = table.freeze({
		Id = "BoneSetter",
		Track = "Medic",
		Tier = 2,
		NodeCode = "MED-II",
		UnlockLevel = 3,
		PrerequisitePerkId = "CombatTriage",
		DisplayName = "Bone Setter",
		Description = "Splints restore +25 bonus limb health.",
		SplintHealAdd = 25,
	}) :: PerkDefinition,
	FieldSurgeon = table.freeze({
		Id = "FieldSurgeon",
		Track = "Medic",
		Tier = 3,
		NodeCode = "MED-III",
		UnlockLevel = 5,
		PrerequisitePerkId = "BoneSetter",
		DisplayName = "Field Surgeon",
		Description = "Keystone: Field Medkits heal broken legs and +40% Revive speed.",
		ReviveSpeedAdd = 0.40,
		MedkitHealsBrokenLegs = true,
	}) :: PerkDefinition,

	-- SCOUT BRANCH (Tier I -> II -> III)
	TrailSense = table.freeze({
		Id = "TrailSense",
		Track = "Scout",
		Tier = 1,
		NodeCode = "SCT-I",
		UnlockLevel = 1,
		DisplayName = "Trail Sense",
		Description = "+30% Focus Scan range and +12% weapon reload speed.",
		FocusRangeAdd = 0.30,
		ReloadSpeedAdd = 0.12,
	}) :: PerkDefinition,
	TrackScanner = table.freeze({
		Id = "TrackScanner",
		Track = "Scout",
		Tier = 2,
		NodeCode = "SCT-TRK",
		UnlockLevel = 2,
		PrerequisitePerkId = "TrailSense",
		DisplayName = "Track Scanner",
		Description = "Shows blinking monster movement trails and target paths on Focus Scan, shares monster weakpoint glow to Party, and earns Scout Assist XP on party kills.",
		FocusRangeAdd = 0.20,
		TrackScanner = true,
	}) :: PerkDefinition,
	BallisticFocus = table.freeze({
		Id = "BallisticFocus",
		Track = "Scout",
		Tier = 2,
		NodeCode = "SCT-II",
		UnlockLevel = 3,
		PrerequisitePerkId = "TrailSense",
		DisplayName = "Ballistic Focus",
		Description = "-22% gun recoil and +15% weapon reload speed.",
		GunRecoilMultDelta = -0.22,
		ReloadSpeedAdd = 0.15,
	}) :: PerkDefinition,
	WeakpointHunter = table.freeze({
		Id = "WeakpointHunter",
		Track = "Scout",
		Tier = 3,
		NodeCode = "SCT-III",
		UnlockLevel = 5,
		PrerequisitePerkId = "BallisticFocus",
		DisplayName = "Weakpoint Hunter",
		Description = "Keystone: +25% Critical damage against exposed monster cores & headshots.",
		CoreCritBonusAdd = 0.25,
		FocusRangeAdd = 0.25,
	}) :: PerkDefinition,

	-- WARDEN BRANCH (Tier I -> II -> III)
	BountyLicense = table.freeze({
		Id = "BountyLicense",
		Track = "Warden",
		Tier = 1,
		NodeCode = "WRD-I",
		UnlockLevel = 1,
		DisplayName = "Bounty License",
		Description = "+25% Gold payout from Wanted Bandit bounties and Convoys.",
		BountyGoldAdd = 0.25,
	}) :: PerkDefinition,
	WardenMomentum = table.freeze({
		Id = "WardenMomentum",
		Track = "Warden",
		Tier = 2,
		NodeCode = "WRD-SEN",
		UnlockLevel = 2,
		PrerequisitePerkId = "BountyLicense",
		DisplayName = "Warden Momentum",
		Description = "Grants +20% Bounty Gold, -10% Bandit damage taken, and restores +25 Stamina on Bandit/Rogue takedowns.",
		BountyGoldAdd = 0.20,
		BanditDamageReductionAdd = 0.10,
		WardenMomentum = true,
	}) :: PerkDefinition,
	Peacekeeper = table.freeze({
		Id = "Peacekeeper",
		Track = "Warden",
		Tier = 2,
		NodeCode = "WRD-II",
		UnlockLevel = 3,
		PrerequisitePerkId = "BountyLicense",
		DisplayName = "Peacekeeper",
		Description = "-15% incoming damage from Wanted Rogue agents and Bandits.",
		BanditDamageReductionAdd = 0.15,
	}) :: PerkDefinition,
	HighMarshal = table.freeze({
		Id = "HighMarshal",
		Track = "Warden",
		Tier = 3,
		NodeCode = "WRD-III",
		UnlockLevel = 5,
		PrerequisitePerkId = "Peacekeeper",
		DisplayName = "High Marshal",
		Description = "Keystone: +45% Gold payout and -20% Rogue/Bandit damage taken.",
		BountyGoldAdd = 0.45,
		BanditDamageReductionAdd = 0.20,
	}) :: PerkDefinition,

	-- ARTISAN BRANCH (Tier I -> II -> III)
	PrecisionCarve = table.freeze({
		Id = "PrecisionCarve",
		Track = "Artisan",
		Tier = 1,
		NodeCode = "ART-I",
		UnlockLevel = 1,
		DisplayName = "Precision Carve",
		Description = "+25% chance for a bonus monster part when carving.",
		CarveBonusAdd = 0.25,
	}) :: PerkDefinition,
	SalvageRecycler = table.freeze({
		Id = "SalvageRecycler",
		Track = "Artisan",
		Tier = 2,
		NodeCode = "ART-SLV",
		UnlockLevel = 2,
		PrerequisitePerkId = "PrecisionCarve",
		DisplayName = "Salvage Recycler",
		Description = "+30% chance to extract bonus materials from Salvage Crates and +1 Med Pouch capacity.",
		MedCapacityBonusAdd = 1,
		SalvageRecycler = true,
	}) :: PerkDefinition,
	FieldPouches = table.freeze({
		Id = "FieldPouches",
		Track = "Artisan",
		Tier = 2,
		NodeCode = "ART-II",
		UnlockLevel = 3,
		PrerequisitePerkId = "PrecisionCarve",
		DisplayName = "Field Pouches",
		Description = "+2 max pouch capacity for Bandages and Splints.",
		MedCapacityBonusAdd = 2,
	}) :: PerkDefinition,
	MasterArmorsmith = table.freeze({
		Id = "MasterArmorsmith",
		Track = "Artisan",
		Tier = 3,
		NodeCode = "ART-III",
		UnlockLevel = 5,
		PrerequisitePerkId = "FieldPouches",
		DisplayName = "Master Armorsmith",
		Description = "Keystone: +15% bonus effectiveness to all equipped Regional Armor.",
		ArmorEfficiencyAdd = 0.15,
		CarveBonusAdd = 0.20,
	}) :: PerkDefinition,
})

MasteryConfig.TreeByTrack = table.freeze({
	Breaker = table.freeze({ "ArmorShatter", "ShockwaveSmash", "ConcussiveImpact", "TitanBreaker" }),
	Medic = table.freeze({ "CombatTriage", "AdrenalineTriage", "BoneSetter", "FieldSurgeon" }),
	Scout = table.freeze({ "TrailSense", "TrackScanner", "BallisticFocus", "WeakpointHunter" }),
	Warden = table.freeze({ "BountyLicense", "WardenMomentum", "Peacekeeper", "HighMarshal" }),
	Artisan = table.freeze({ "PrecisionCarve", "SalvageRecycler", "FieldPouches", "MasterArmorsmith" }),
})

function MasteryConfig.IsValidTrack(value: unknown): boolean
	return typeof(value) == "string" and (MasteryConfig.TrackSet :: { [string]: boolean })[value] == true
end

function MasteryConfig.IsValidStat(value: unknown): boolean
	return typeof(value) == "string" and (MasteryConfig.StatSet :: { [string]: boolean })[value] == true
end

function MasteryConfig.GetXpForNextLevel(level: number): number
	local clamped = math.clamp(math.floor(level), 1, MasteryConfig.MaxLevel)
	return 100 + (clamped - 1) * 65
end

function MasteryConfig.GetAgentXpForNextLevel(agentLevel: number): number
	local clamped = math.clamp(math.floor(agentLevel), 1, MasteryConfig.MaxAgentLevel)
	return 120 + (clamped - 1) * 75
end

function MasteryConfig.CreateDefaultStats(): AgentStatAllocation
	return {
		VIT = 0,
		END = 0,
		STR = 0,
		PRC = 0,
		AGI = 0,
	}
end

function MasteryConfig.CreateDefaultBonuses(): MasteryBonuses
	return {
		TearPowerMult = 1.0,
		ReviveSpeedMult = 1.0,
		SplintHealBonus = 0.0,
		FocusRangeMult = 1.0,
		BountyGoldMult = 1.0,
		CarveBonusChance = 0.0,
		ReloadSpeedMult = 1.0,
		CoreStaggerMult = 1.0,
		MedkitHealsBrokenLegs = false,
		TrackScanner = false,
		ShockwaveSmash = false,
		AdrenalineTriage = false,
		WardenMomentum = false,
		SalvageRecycler = false,
		GunRecoilMult = 1.0,
		CoreCritBonusMult = 1.0,
		BanditDamageReduction = 0.0,
		MedCapacityBonus = 0,
		ArmorEfficiencyMult = 1.0,
		MaxVitalityAdd = 0.0,
		BleedResistMult = 1.0,
		MaxStaminaAdd = 0.0,
		FractureResistMult = 1.0,
		MeleeDamageMult = 1.0,
		WeakpointDamageMult = 1.0,
		MoveSpeedMult = 1.0,
		DodgeStaminaMult = 1.0,
	}
end

function MasteryConfig.ApplyStatsToBonuses(bonuses: MasteryBonuses, stats: AgentStatAllocation)
	local vit = math.clamp(stats.VIT or 0, 0, MasteryConfig.MaxPointsPerStat)
	local endu = math.clamp(stats.END or 0, 0, MasteryConfig.MaxPointsPerStat)
	local str = math.clamp(stats.STR or 0, 0, MasteryConfig.MaxPointsPerStat)
	local prc = math.clamp(stats.PRC or 0, 0, MasteryConfig.MaxPointsPerStat)
	local agi = math.clamp(stats.AGI or 0, 0, MasteryConfig.MaxPointsPerStat)

	bonuses.MaxVitalityAdd += vit * 4.0
	bonuses.BleedResistMult *= math.clamp(1.0 - vit * 0.03, 0.45, 1.0)
	bonuses.MaxStaminaAdd += endu * 5.0
	bonuses.FractureResistMult *= math.clamp(1.0 - endu * 0.025, 0.55, 1.0)
	bonuses.MeleeDamageMult += str * 0.04
	bonuses.TearPowerMult += str * 0.04
	bonuses.WeakpointDamageMult += prc * 0.04
	bonuses.ReloadSpeedMult += prc * 0.02
	bonuses.MoveSpeedMult += agi * 0.02
	bonuses.DodgeStaminaMult *= math.clamp(1.0 - agi * 0.03, 0.55, 1.0)
end

return table.freeze(MasteryConfig)
