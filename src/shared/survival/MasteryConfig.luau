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
	Parents: { string }?,
	PosX: number,
	PosY: number,
	IconKey: string,
	CostMP: number,
	IsKeystone: boolean?,
	IsMinor: boolean?,
	-- Combat & Survival modifiers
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
	MeleeDamageAdd: number?,
	WeakpointDamageAdd: number?,
	MoveSpeedAdd: number?,
	DodgeStaminaDelta: number?,
	-- Crafting, Modular & Special Skill modifiers
	ForgeCostMultDelta: number?,
	UpgradeCostMultDelta: number?,
	AmmoYieldAdd: number?,
	RefineDoubleChanceAdd: number?,
	FreeCraftRefundAdd: number?,
	SkillCorePotencyAdd: number?,
	SkillCooldownMultDelta: number?,
	SkillBlastRadiusAdd: number?,
	PostureBreakAdd: number?,
	CanCraftRing2Special: boolean?,
	CanCraftRing3Special: boolean?,
	CanCraftWeaponMods: boolean?,
	CanCraftSkillCores: boolean?,
	CanProcessRaw: boolean?,
}

export type StatBreakpointDef = {
	Threshold: number,
	Title: string,
	Description: string,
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
MasteryConfig.MaxActivePerks = 2 -- Max equipped Tier 3 Diamond Keystones

-- Strict build budget (~65 SP at endgame) with Soft Cap at 12 and Hard Cap at 20
MasteryConfig.StarterStatPoints = 5
MasteryConfig.StatPointsPerAgentLevel = 1
MasteryConfig.AgentMaxLevelBonusStatPoints = 1
MasteryConfig.TrackLevelsPerStatPoint = 3
MasteryConfig.StatPointsPerMasteryLevel = 0 -- Legacy alias kept for UI compatibility
MasteryConfig.MaxPointsPerStat = 20
MasteryConfig.SoftCapThreshold = 12
MasteryConfig.PostSoftCapScale = 0.55
MasteryConfig.RespecGoldCost = 150
MasteryConfig.BreakpointThresholds = table.freeze({ 5, 10, 15, 20 })

-- Global Mastery Point (MP) pool economy for unlocking 70-node talent web
MasteryConfig.StarterMasteryPoints = 3
MasteryConfig.MasteryPointsPerAgentLevel = 1
MasteryConfig.MasteryPointsPerTrackLevel = 1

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

MasteryConfig.TrackBranches = table.freeze({
	Artisan = table.freeze({ "WEAPON FORGING", "CORE & MODDING", "REFINERY & AMMO" }),
	Breaker = table.freeze({ "ARMOR SHATTER", "SPECIAL SKILLS", "POISE CRUSHER" }),
	Scout = table.freeze({ "RECON & STEALTH", "OPTICS & CRIT", "BALLISTICS" }),
	Medic = table.freeze({ "FIELD TRIAGE", "BIO-STIM", "TRAUMA SURGEON" }),
	Warden = table.freeze({ "BOUNTY HUNTER", "DUEL PARRY", "BASTION GUARD" }),
})

MasteryConfig.StatOrder = table.freeze({
	"VIT",
	"END",
	"STR",
	"PRC",
	"AGI",
	"RES",
	"COM",
	"TAC",
}) :: { AgentStatId }

MasteryConfig.StatSet = table.freeze({
	VIT = true,
	END = true,
	STR = true,
	PRC = true,
	AGI = true,
	RES = true,
	COM = true,
	TAC = true,
})

MasteryConfig.StatDefinitions = table.freeze({
	VIT = table.freeze({
		Id = "VIT",
		DisplayName = "Vitality",
		ShortCode = "VIT",
		PerPointSummary = "+4 Max Vitality & -2.5% Bleed Rate",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	END = table.freeze({
		Id = "END",
		DisplayName = "Endurance",
		ShortCode = "END",
		PerPointSummary = "+5 Max Stamina & -2.2% Limb Fracture DMG",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	STR = table.freeze({
		Id = "STR",
		DisplayName = "Strength",
		ShortCode = "STR",
		PerPointSummary = "+3.5% Melee DMG & +3.5% Armor Tear",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	PRC = table.freeze({
		Id = "PRC",
		DisplayName = "Precision",
		ShortCode = "PRC",
		PerPointSummary = "+3.5% Weakpoint Crit & +2% Reload Speed",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	AGI = table.freeze({
		Id = "AGI",
		DisplayName = "Agility",
		ShortCode = "AGI",
		PerPointSummary = "+1.8% Move/Sprint Speed & -2.5% Dodge Stamina",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	RES = table.freeze({
		Id = "RES",
		DisplayName = "Resonance",
		ShortCode = "RES",
		PerPointSummary = "+3.5% Skill [V] Potency & -1.8% Skill CD",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	COM = table.freeze({
		Id = "COM",
		DisplayName = "Composure",
		ShortCode = "COM",
		PerPointSummary = "+3.5% Stumble Resist & -2% Block Posture DMG",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
	TAC = table.freeze({
		Id = "TAC",
		DisplayName = "Tactics",
		ShortCode = "TAC",
		PerPointSummary = "-2.2% Stealth Noise & +2.5% Field Action Speed",
		MaxPoints = MasteryConfig.MaxPointsPerStat,
	}) :: StatDefinition,
})

MasteryConfig.StatBreakpoints = table.freeze({
	VIT = table.freeze({
		table.freeze({ Threshold = 5, Title = "Field Conditioning", Description = "+10% Bandage and Medkit healing potency." }),
		table.freeze({ Threshold = 10, Title = "Last Stand", Description = "At critical vitality, arterial bleed pauses for 3s." }),
		table.freeze({ Threshold = 15, Title = "Reinforced Frame", Description = "+15% max Limb HP (harder to fracture or sever)." }),
		table.freeze({ Threshold = 20, Title = "Undying", Description = "1x per 90s survive lethal damage at 15 Vitality." }),
	}) :: { StatBreakpointDef },
	END = table.freeze({
		table.freeze({ Threshold = 5, Title = "Steady Breath", Description = "+12% passive Stamina regeneration rate." }),
		table.freeze({ Threshold = 10, Title = "Marathon Stride", Description = "-15% Sprint stamina drain." }),
		table.freeze({ Threshold = 15, Title = "Iron Lung", Description = "Keep 45% Stamina regen even while limping or bleeding." }),
		table.freeze({ Threshold = 20, Title = "Second Wind", Description = "-40% recovery delay after exhausting Stamina." }),
	}) :: { StatBreakpointDef },
	STR = table.freeze({
		table.freeze({ Threshold = 5, Title = "Crushing Weight", Description = "+10% Heavy Attack melee damage." }),
		table.freeze({ Threshold = 10, Title = "Bone Rattler", Description = "Heavy Attacks inflict stronger ragdoll micro-stumble." }),
		table.freeze({ Threshold = 15, Title = "Guard Crusher", Description = "+15% Guard Posture Break against blocking foes." }),
		table.freeze({ Threshold = 20, Title = "Colossus", Description = "Shattering a monster Armor Plate refunds +25 Stamina." }),
	}) :: { StatBreakpointDef },
	PRC = table.freeze({
		table.freeze({ Threshold = 5, Title = "Steady Barrel", Description = "-10% firearm recoil kick." }),
		table.freeze({ Threshold = 10, Title = "Exposed Mark", Description = "3 Weakpoint hits mark target (+15% DMG and Tear for 4s)." }),
		table.freeze({ Threshold = 15, Title = "Surgical Pierce", Description = "+20 Armor Pierce on Weakpoint strikes and shots." }),
		table.freeze({ Threshold = 20, Title = "Deadeye", Description = "25% chance Weakpoint hits refund ammo or melee cooldown." }),
	}) :: { StatBreakpointDef },
	AGI = table.freeze({
		table.freeze({ Threshold = 5, Title = "Quick Draw", Description = "+8% weapon swap and handling speed." }),
		table.freeze({ Threshold = 10, Title = "Counter Haste", Description = "Perfect Dodge grants +12% Attack/Reload speed for 3s." }),
		table.freeze({ Threshold = 15, Title = "Evasive Roll", Description = "+0.08s invulnerability frames on Stage 2 Dodge Roll." }),
		table.freeze({ Threshold = 20, Title = "Phantom Step", Description = "Perfect Dodge refills +20 Stamina and trims Skill [V] CD by 2s." }),
	}) :: { StatBreakpointDef },
	RES = table.freeze({
		table.freeze({ Threshold = 5, Title = "Volatile Charge", Description = "+12% Throwable damage and blast radius." }),
		table.freeze({ Threshold = 10, Title = "Shatter Conduit", Description = "Breaking an Armor Plate trims remaining Skill [V] CD by 25%." }),
		table.freeze({ Threshold = 15, Title = "Resonant Surge", Description = "+18% Skill [V] blast radius and Elemental Core bonus." }),
		table.freeze({ Threshold = 20, Title = "Overdrive", Description = "Skill [V] casts emit an extra kinetic stagger pulse." }),
	}) :: { StatBreakpointDef },
	COM = table.freeze({
		table.freeze({ Threshold = 5, Title = "Anchored Guard", Description = "-15% Posture damage taken while blocking." }),
		table.freeze({ Threshold = 10, Title = "Deflect Poise", Description = "Successful Parry refills +18 Stamina and extends stagger." }),
		table.freeze({ Threshold = 15, Title = "Quick Recovery", Description = "Recover from Ragdoll and Stumble 30% faster." }),
		table.freeze({ Threshold = 20, Title = "Unshakeable", Description = "Light hyper-armor during Heavy Attack windups." }),
	}) :: { StatBreakpointDef },
	TAC = table.freeze({
		table.freeze({ Threshold = 5, Title = "Long-Range Ping", Description = "+18% Focus Scan [C] detection range." }),
		table.freeze({ Threshold = 10, Title = "Muffled Rig", Description = "-25% Gear Clank and footstep noise radius." }),
		table.freeze({ Threshold = 15, Title = "Rapid Fieldcraft", Description = "+25% Bandage, Splint, Revive, and Carve speed." }),
		table.freeze({ Threshold = 20, Title = "Ghost Quartermaster", Description = "+3 bag slots and +15% Carve drop chance." }),
	}) :: { StatBreakpointDef },
})

-- Normalized 0..1 coordinates for the 14-node 3-branch + cross-link web layout
local P_ROOT = { 0.50, 0.09 }
local P_L1, P_M1, P_R1 = { 0.19, 0.25 }, { 0.50, 0.25 }, { 0.81, 0.25 }
local P_L2, P_LM, P_MR, P_R2 = { 0.11, 0.45 }, { 0.35, 0.45 }, { 0.65, 0.45 }, { 0.89, 0.45 }
local P_L3, P_M3, P_R3 = { 0.19, 0.66 }, { 0.50, 0.66 }, { 0.81, 0.66 }
local P_KL, P_KM, P_KR = { 0.19, 0.86 }, { 0.50, 0.86 }, { 0.81, 0.86 }

local function node(def: PerkDefinition): PerkDefinition
	if def.Parents == nil then
		if def.PrerequisitePerkId then
			def.Parents = table.freeze({ def.PrerequisitePerkId })
		else
			def.Parents = table.freeze({})
		end
	else
		def.Parents = table.freeze(def.Parents)
		if def.PrerequisitePerkId == nil and #def.Parents > 0 then
			def.PrerequisitePerkId = def.Parents[1]
		end
	end
	return table.freeze(def)
end

-- 70-Node Hybrid MMORPG Talent Web (14 nodes x 5 Frontier disciplines)
-- Preserves all 20 legacy perk IDs for zero-regression compatibility across combat/medical/world services
MasteryConfig.Perks = table.freeze({
	-- ======================== ARTISAN (14 NODES) ========================
	PrecisionCarve = node({
		Id = "PrecisionCarve", Track = "Artisan", Tier = 1, NodeCode = "ART-0", UnlockLevel = 1,
		PosX = P_ROOT[1], PosY = P_ROOT[2], IconKey = "hammer", CostMP = 1,
		DisplayName = "Precision Carve",
		Description = "+25% chance for bonus raw monster parts when carving.",
		CarveBonusAdd = 0.25,
	}),
	AlloyBlueprints = node({
		Id = "AlloyBlueprints", Track = "Artisan", Tier = 2, NodeCode = "ART-F1", UnlockLevel = 2,
		Parents = { "PrecisionCarve" }, PosX = P_L1[1], PosY = P_L1[2], IconKey = "anvil", CostMP = 1,
		DisplayName = "Alloy Blueprints",
		Description = "Unlocks Ring 2 Special Weapons (Override Twins, Tempest Lance) and -15% forge material cost.",
		ForgeCostMultDelta = -0.15, CanCraftRing2Special = true,
	}),
	ModularRailworks = node({
		Id = "ModularRailworks", Track = "Artisan", Tier = 2, NodeCode = "ART-C1", UnlockLevel = 2,
		Parents = { "PrecisionCarve" }, PosX = P_M1[1], PosY = P_M1[2], IconKey = "gear", CostMP = 1,
		DisplayName = "Modular Railworks",
		Description = "Unlocks Firearm Silencer, Tactical Scope, and Melee Edge attachment crafting.",
		CanCraftWeaponMods = true,
	}),
	SalvageRecycler = node({
		Id = "SalvageRecycler", Track = "Artisan", Tier = 2, NodeCode = "ART-R1", UnlockLevel = 2,
		Parents = { "PrecisionCarve" }, PosX = P_R1[1], PosY = P_R1[2], IconKey = "recycle", CostMP = 1,
		DisplayName = "Salvage Recycler",
		Description = "Unlocks Raw Monster Processing press, +30% crate salvage bonus, and +1 Med Pouch cap.",
		MedCapacityBonusAdd = 1, SalvageRecycler = true, CanProcessRaw = true,
	}),
	ApexSchematic = node({
		Id = "ApexSchematic", Track = "Artisan", Tier = 2, NodeCode = "ART-F2", UnlockLevel = 4,
		Parents = { "AlloyBlueprints" }, PosX = P_L2[1], PosY = P_L2[2], IconKey = "flame", CostMP = 1,
		DisplayName = "Apex Schematic",
		Description = "Unlocks Ring 3 Apex Special Weapons (Solaris Blade, Forgebreaker).",
		CanCraftRing3Special = true,
	}),
	CoreChambering = node({
		Id = "CoreChambering", Track = "Artisan", Tier = 2, NodeCode = "ART-FC", UnlockLevel = 4,
		Parents = { "AlloyBlueprints", "ModularRailworks" }, PosX = P_LM[1], PosY = P_LM[2], IconKey = "gem", CostMP = 1, IsMinor = true,
		DisplayName = "Core Chambering",
		Description = "Synergy: Unlocks Solar, Pyro, Storm, Astral, and Impact Skill Core [V] crafting.",
		CanCraftSkillCores = true,
	}),
	CatalystPress = node({
		Id = "CatalystPress", Track = "Artisan", Tier = 2, NodeCode = "ART-CR", UnlockLevel = 4,
		Parents = { "ModularRailworks", "SalvageRecycler" }, PosX = P_MR[1], PosY = P_MR[2], IconKey = "bolt", CostMP = 1, IsMinor = true,
		DisplayName = "Catalyst Press",
		Description = "Synergy: 25% chance to double refined output when processing raw monster parts.",
		RefineDoubleChanceAdd = 0.25,
	}),
	MunitionsPress = node({
		Id = "MunitionsPress", Track = "Artisan", Tier = 2, NodeCode = "ART-R2", UnlockLevel = 4,
		Parents = { "SalvageRecycler" }, PosX = P_R2[1], PosY = P_R2[2], IconKey = "ammo", CostMP = 1,
		DisplayName = "Munitions Press",
		Description = "+25% bonus ammo output on Workbench batch crafting.",
		AmmoYieldAdd = 0.25,
	}),
	MasterTempering = node({
		Id = "MasterTempering", Track = "Artisan", Tier = 2, NodeCode = "ART-F3", UnlockLevel = 6,
		Parents = { "ApexSchematic", "CoreChambering" }, PosX = P_L3[1], PosY = P_L3[2], IconKey = "sword", CostMP = 1,
		DisplayName = "Master Tempering",
		Description = "+8% melee damage and +10% armor Tear on forged weapons.",
		MeleeDamageAdd = 0.08, TearPowerAdd = 0.10,
	}),
	HarmonicResonance = node({
		Id = "HarmonicResonance", Track = "Artisan", Tier = 2, NodeCode = "ART-C3", UnlockLevel = 6,
		Parents = { "CoreChambering", "CatalystPress" }, PosX = P_M3[1], PosY = P_M3[2], IconKey = "star", CostMP = 1,
		DisplayName = "Harmonic Resonance",
		Description = "Reduces Special Skill [V] cooldown by 12% across all weapons.",
		SkillCooldownMultDelta = -0.12,
	}),
	FieldPouches = node({
		Id = "FieldPouches", Track = "Artisan", Tier = 2, NodeCode = "ART-R3", UnlockLevel = 6,
		Parents = { "CatalystPress", "MunitionsPress" }, PosX = P_R3[1], PosY = P_R3[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Field Pouches",
		Description = "+2 max pouch capacity for Bandages and Splints.",
		MedCapacityBonusAdd = 2,
	}),
	GrandForgemaster = node({
		Id = "GrandForgemaster", Track = "Artisan", Tier = 3, NodeCode = "KEY-AF", UnlockLevel = 8,
		Parents = { "MasterTempering" }, PosX = P_KL[1], PosY = P_KL[2], IconKey = "crown", CostMP = 2, IsKeystone = true,
		DisplayName = "Grand Forgemaster",
		Description = "Keystone: Frame Upgrades cost -25% and all weapons gain +15% TearPower.",
		UpgradeCostMultDelta = -0.25, TearPowerAdd = 0.15,
	}),
	ArcaneResonator = node({
		Id = "ArcaneResonator", Track = "Artisan", Tier = 3, NodeCode = "KEY-AC", UnlockLevel = 8,
		Parents = { "HarmonicResonance" }, PosX = P_KM[1], PosY = P_KM[2], IconKey = "gem", CostMP = 2, IsKeystone = true,
		DisplayName = "Arcane Resonator",
		Description = "Keystone: Equipped Skill Cores [V] gain +30% elemental potency and +15% blast radius.",
		SkillCorePotencyAdd = 0.30, SkillBlastRadiusAdd = 0.15,
	}),
	MasterArmorsmith = node({
		Id = "MasterArmorsmith", Track = "Artisan", Tier = 3, NodeCode = "KEY-AR", UnlockLevel = 8,
		Parents = { "FieldPouches" }, PosX = P_KR[1], PosY = P_KR[2], IconKey = "shield", CostMP = 2, IsKeystone = true,
		DisplayName = "Master Armorsmith",
		Description = "Keystone: +15% Regional Armor effectiveness, +20% carve bonus, and 25% free craft refund.",
		ArmorEfficiencyAdd = 0.15, CarveBonusAdd = 0.20, FreeCraftRefundAdd = 0.25,
	}),

	-- ======================== BREAKER (14 NODES) ========================
	ArmorShatter = node({
		Id = "ArmorShatter", Track = "Breaker", Tier = 1, NodeCode = "BRK-0", UnlockLevel = 1,
		PosX = P_ROOT[1], PosY = P_ROOT[2], IconKey = "hammer", CostMP = 1,
		DisplayName = "Armor Shatter",
		Description = "+25% TearPower against monster armor plates.",
		TearPowerAdd = 0.25,
	}),
	ShockwaveSmash = node({
		Id = "ShockwaveSmash", Track = "Breaker", Tier = 2, NodeCode = "BRK-1L", UnlockLevel = 2,
		Parents = { "ArmorShatter" }, PosX = P_L1[1], PosY = P_L1[2], IconKey = "bolt", CostMP = 1,
		DisplayName = "Shockwave Smash",
		Description = "Breaking armor triggers a shockwave (+0.85s stagger & +18 blast DMG) and +20% TearPower.",
		TearPowerAdd = 0.20, ShockwaveSmash = true,
	}),
	CleavingMomentum = node({
		Id = "CleavingMomentum", Track = "Breaker", Tier = 2, NodeCode = "BRK-1M", UnlockLevel = 2,
		Parents = { "ArmorShatter" }, PosX = P_M1[1], PosY = P_M1[2], IconKey = "flame", CostMP = 1,
		DisplayName = "Cleaving Momentum",
		Description = "+10% melee damage and -12% dodge stamina drain.",
		MeleeDamageAdd = 0.10, DodgeStaminaDelta = -0.12,
	}),
	ConcussiveImpact = node({
		Id = "ConcussiveImpact", Track = "Breaker", Tier = 2, NodeCode = "BRK-1R", UnlockLevel = 2,
		Parents = { "ArmorShatter" }, PosX = P_R1[1], PosY = P_R1[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Concussive Impact",
		Description = "+20% Core stagger duration and +15% TearPower.",
		TearPowerAdd = 0.15, CoreStaggerAdd = 0.20,
	}),
	CarapaceRend = node({
		Id = "CarapaceRend", Track = "Breaker", Tier = 2, NodeCode = "BRK-2L", UnlockLevel = 4,
		Parents = { "ShockwaveSmash" }, PosX = P_L2[1], PosY = P_L2[2], IconKey = "skull", CostMP = 1,
		DisplayName = "Carapace Rend",
		Description = "+20% TearPower against heavy Ring 2 and Ring 3 armor plates.",
		TearPowerAdd = 0.20,
	}),
	SunderingArc = node({
		Id = "SunderingArc", Track = "Breaker", Tier = 2, NodeCode = "BRK-LM", UnlockLevel = 4,
		Parents = { "ShockwaveSmash", "CleavingMomentum" }, PosX = P_LM[1], PosY = P_LM[2], IconKey = "sword", CostMP = 1, IsMinor = true,
		DisplayName = "Sundering Arc",
		Description = "Synergy: Special Skill [V] gains +20% potency and +10% armor tear.",
		SkillCorePotencyAdd = 0.20, TearPowerAdd = 0.10,
	}),
	UnstoppableSwing = node({
		Id = "UnstoppableSwing", Track = "Breaker", Tier = 2, NodeCode = "BRK-MR", UnlockLevel = 4,
		Parents = { "CleavingMomentum", "ConcussiveImpact" }, PosX = P_MR[1], PosY = P_MR[2], IconKey = "bolt", CostMP = 1, IsMinor = true,
		DisplayName = "Unstoppable Swing",
		Description = "Synergy: +12% melee damage and +15% posture break.",
		MeleeDamageAdd = 0.12, PostureBreakAdd = 0.15,
	}),
	PoiseCrusher = node({
		Id = "PoiseCrusher", Track = "Breaker", Tier = 2, NodeCode = "BRK-2R", UnlockLevel = 4,
		Parents = { "ConcussiveImpact" }, PosX = P_R2[1], PosY = P_R2[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Poise Crusher",
		Description = "+22% guard posture break in duels and boss fights.",
		PostureBreakAdd = 0.22,
	}),
	ExposedPunish = node({
		Id = "ExposedPunish", Track = "Breaker", Tier = 2, NodeCode = "BRK-3L", UnlockLevel = 6,
		Parents = { "CarapaceRend", "SunderingArc" }, PosX = P_L3[1], PosY = P_L3[2], IconKey = "hammer", CostMP = 1,
		DisplayName = "Exposed Punish",
		Description = "+18% critical damage against exposed monster weakpoint cores.",
		CoreCritBonusAdd = 0.18,
	}),
	OverchargedSlam = node({
		Id = "OverchargedSlam", Track = "Breaker", Tier = 2, NodeCode = "BRK-3M", UnlockLevel = 6,
		Parents = { "SunderingArc", "UnstoppableSwing" }, PosX = P_M3[1], PosY = P_M3[2], IconKey = "flame", CostMP = 1,
		DisplayName = "Overcharged Slam",
		Description = "Special Skill [V] blast radius +20% and cooldown -8%.",
		SkillBlastRadiusAdd = 0.20, SkillCooldownMultDelta = -0.08,
	}),
	ExecutionerEdge = node({
		Id = "ExecutionerEdge", Track = "Breaker", Tier = 2, NodeCode = "BRK-3R", UnlockLevel = 6,
		Parents = { "UnstoppableSwing", "PoiseCrusher" }, PosX = P_R3[1], PosY = P_R3[2], IconKey = "skull", CostMP = 1,
		DisplayName = "Executioner",
		Description = "+15% melee damage and +15% core stagger duration.",
		MeleeDamageAdd = 0.15, CoreStaggerAdd = 0.15,
	}),
	TitanBreaker = node({
		Id = "TitanBreaker", Track = "Breaker", Tier = 3, NodeCode = "KEY-BL", UnlockLevel = 8,
		Parents = { "ExposedPunish" }, PosX = P_KL[1], PosY = P_KL[2], IconKey = "crown", CostMP = 2, IsKeystone = true,
		DisplayName = "Titan Breaker",
		Description = "Keystone: +40% TearPower and +25% Core stagger duration.",
		TearPowerAdd = 0.40, CoreStaggerAdd = 0.25,
	}),
	SeismicOverdrive = node({
		Id = "SeismicOverdrive", Track = "Breaker", Tier = 3, NodeCode = "KEY-BM", UnlockLevel = 8,
		Parents = { "OverchargedSlam" }, PosX = P_KM[1], PosY = P_KM[2], IconKey = "star", CostMP = 2, IsKeystone = true,
		DisplayName = "Seismic Overdrive",
		Description = "Keystone: Special Skill [V] gains +35% damage potency and +25% blast radius.",
		SkillCorePotencyAdd = 0.35, SkillBlastRadiusAdd = 0.25,
	}),
	JuggernautKey = node({
		Id = "JuggernautKey", Track = "Breaker", Tier = 3, NodeCode = "KEY-BR", UnlockLevel = 8,
		Parents = { "ExecutionerEdge" }, PosX = P_KR[1], PosY = P_KR[2], IconKey = "shield", CostMP = 2, IsKeystone = true,
		DisplayName = "Juggernaut",
		Description = "Keystone: +30% posture break, +18% melee damage, and +10% armor efficiency.",
		PostureBreakAdd = 0.30, MeleeDamageAdd = 0.18, ArmorEfficiencyAdd = 0.10,
	}),

	-- ======================== SCOUT (14 NODES) ========================
	TrailSense = node({
		Id = "TrailSense", Track = "Scout", Tier = 1, NodeCode = "SCT-0", UnlockLevel = 1,
		PosX = P_ROOT[1], PosY = P_ROOT[2], IconKey = "eye", CostMP = 1,
		DisplayName = "Trail Sense",
		Description = "+30% Focus Scan range and +12% weapon reload speed.",
		FocusRangeAdd = 0.30, ReloadSpeedAdd = 0.12,
	}),
	TrackScanner = node({
		Id = "TrackScanner", Track = "Scout", Tier = 2, NodeCode = "SCT-1L", UnlockLevel = 2,
		Parents = { "TrailSense" }, PosX = P_L1[1], PosY = P_L1[2], IconKey = "eye", CostMP = 1,
		DisplayName = "Track Scanner",
		Description = "Shows monster trails on Focus Scan, shares weakpoints to Party, and +20% scan range.",
		FocusRangeAdd = 0.20, TrackScanner = true,
	}),
	OpticCalibration = node({
		Id = "OpticCalibration", Track = "Scout", Tier = 2, NodeCode = "SCT-1M", UnlockLevel = 2,
		Parents = { "TrailSense" }, PosX = P_M1[1], PosY = P_M1[2], IconKey = "target", CostMP = 1,
		DisplayName = "Optic Calibration",
		Description = "+15% weakpoint critical damage with scoped firearms.",
		WeakpointDamageAdd = 0.15,
	}),
	BallisticFocus = node({
		Id = "BallisticFocus", Track = "Scout", Tier = 2, NodeCode = "SCT-1R", UnlockLevel = 2,
		Parents = { "TrailSense" }, PosX = P_R1[1], PosY = P_R1[2], IconKey = "ammo", CostMP = 1,
		DisplayName = "Ballistic Focus",
		Description = "-22% gun recoil and +15% weapon reload speed.",
		GunRecoilMultDelta = -0.22, ReloadSpeedAdd = 0.15,
	}),
	SilentStalker = node({
		Id = "SilentStalker", Track = "Scout", Tier = 2, NodeCode = "SCT-2L", UnlockLevel = 4,
		Parents = { "TrackScanner" }, PosX = P_L2[1], PosY = P_L2[2], IconKey = "bolt", CostMP = 1,
		DisplayName = "Silent Stalker",
		Description = "+8% movement speed and -15% dodge stamina cost.",
		MoveSpeedAdd = 0.08, DodgeStaminaDelta = -0.15,
	}),
	SuppressedLethality = node({
		Id = "SuppressedLethality", Track = "Scout", Tier = 2, NodeCode = "SCT-LM", UnlockLevel = 4,
		Parents = { "TrackScanner", "OpticCalibration" }, PosX = P_LM[1], PosY = P_LM[2], IconKey = "target", CostMP = 1, IsMinor = true,
		DisplayName = "Suppressed Lethality",
		Description = "Synergy: +15% weakpoint damage and +15% Focus Scan range.",
		WeakpointDamageAdd = 0.15, FocusRangeAdd = 0.15,
	}),
	MatchBarrel = node({
		Id = "MatchBarrel", Track = "Scout", Tier = 2, NodeCode = "SCT-MR", UnlockLevel = 4,
		Parents = { "OpticCalibration", "BallisticFocus" }, PosX = P_MR[1], PosY = P_MR[2], IconKey = "gear", CostMP = 1, IsMinor = true,
		DisplayName = "Match Barrel",
		Description = "Synergy: -10% recoil and +12% armor TearPower.",
		GunRecoilMultDelta = -0.10, TearPowerAdd = 0.12,
	}),
	QuickMag = node({
		Id = "QuickMag", Track = "Scout", Tier = 2, NodeCode = "SCT-2R", UnlockLevel = 4,
		Parents = { "BallisticFocus" }, PosX = P_R2[1], PosY = P_R2[2], IconKey = "ammo", CostMP = 1,
		DisplayName = "Quick Mag",
		Description = "+20% reload speed across all firearms.",
		ReloadSpeedAdd = 0.20,
	}),
	HunterMark = node({
		Id = "HunterMark", Track = "Scout", Tier = 2, NodeCode = "SCT-3L", UnlockLevel = 6,
		Parents = { "SilentStalker", "SuppressedLethality" }, PosX = P_L3[1], PosY = P_L3[2], IconKey = "eye", CostMP = 1,
		DisplayName = "Hunter Mark",
		Description = "+25% Focus Scan range and +12% core crit bonus.",
		FocusRangeAdd = 0.25, CoreCritBonusAdd = 0.12,
	}),
	Heartseeker = node({
		Id = "Heartseeker", Track = "Scout", Tier = 2, NodeCode = "SCT-3M", UnlockLevel = 6,
		Parents = { "SuppressedLethality", "MatchBarrel" }, PosX = P_M3[1], PosY = P_M3[2], IconKey = "target", CostMP = 1,
		DisplayName = "Heartseeker",
		Description = "+20% critical damage against exposed thermal cores.",
		CoreCritBonusAdd = 0.20,
	}),
	DeadeyeRhythm = node({
		Id = "DeadeyeRhythm", Track = "Scout", Tier = 2, NodeCode = "SCT-3R", UnlockLevel = 6,
		Parents = { "MatchBarrel", "QuickMag" }, PosX = P_R3[1], PosY = P_R3[2], IconKey = "bolt", CostMP = 1,
		DisplayName = "Deadeye Rhythm",
		Description = "-15% recoil and +15% reload speed.",
		GunRecoilMultDelta = -0.15, ReloadSpeedAdd = 0.15,
	}),
	ApexPathfinder = node({
		Id = "ApexPathfinder", Track = "Scout", Tier = 3, NodeCode = "KEY-SL", UnlockLevel = 8,
		Parents = { "HunterMark" }, PosX = P_KL[1], PosY = P_KL[2], IconKey = "star", CostMP = 2, IsKeystone = true,
		DisplayName = "Apex Pathfinder",
		Description = "Keystone: +40% Focus Scan range, +12% move speed, and +18% weakpoint damage.",
		FocusRangeAdd = 0.40, MoveSpeedAdd = 0.12, WeakpointDamageAdd = 0.18,
	}),
	WeakpointHunter = node({
		Id = "WeakpointHunter", Track = "Scout", Tier = 3, NodeCode = "KEY-SM", UnlockLevel = 8,
		Parents = { "Heartseeker" }, PosX = P_KM[1], PosY = P_KM[2], IconKey = "crown", CostMP = 2, IsKeystone = true,
		DisplayName = "Weakpoint Hunter",
		Description = "Keystone: +25% Critical damage against exposed monster cores & headshots.",
		CoreCritBonusAdd = 0.25, FocusRangeAdd = 0.25,
	}),
	LeadStorm = node({
		Id = "LeadStorm", Track = "Scout", Tier = 3, NodeCode = "KEY-SR", UnlockLevel = 8,
		Parents = { "DeadeyeRhythm" }, PosX = P_KR[1], PosY = P_KR[2], IconKey = "ammo", CostMP = 2, IsKeystone = true,
		DisplayName = "Lead Storm",
		Description = "Keystone: +30% reload speed and -20% recoil on all automatic and marksman guns.",
		ReloadSpeedAdd = 0.30, GunRecoilMultDelta = -0.20,
	}),

	-- ======================== MEDIC (14 NODES) ========================
	CombatTriage = node({
		Id = "CombatTriage", Track = "Medic", Tier = 1, NodeCode = "MED-0", UnlockLevel = 1,
		PosX = P_ROOT[1], PosY = P_ROOT[2], IconKey = "cross", CostMP = 1,
		DisplayName = "Combat Triage",
		Description = "Revive downed allies 1.8x faster and stop bleeding immediately.",
		ReviveSpeedAdd = 0.80,
	}),
	AdrenalineTriage = node({
		Id = "AdrenalineTriage", Track = "Medic", Tier = 2, NodeCode = "MED-1L", UnlockLevel = 2,
		Parents = { "CombatTriage" }, PosX = P_L1[1], PosY = P_L1[2], IconKey = "bolt", CostMP = 1,
		DisplayName = "Adrenaline Triage",
		Description = "Reviving an ally restores +35 Stamina to both players and adds +30% Revive speed.",
		ReviveSpeedAdd = 0.30, AdrenalineTriage = true,
	}),
	BioStabilizer = node({
		Id = "BioStabilizer", Track = "Medic", Tier = 2, NodeCode = "MED-1M", UnlockLevel = 2,
		Parents = { "CombatTriage" }, PosX = P_M1[1], PosY = P_M1[2], IconKey = "recycle", CostMP = 1,
		DisplayName = "Bio-Stabilizer",
		Description = "+15 bonus Splint limb heal and +1 Med Pouch capacity.",
		SplintHealAdd = 15, MedCapacityBonusAdd = 1,
	}),
	BoneSetter = node({
		Id = "BoneSetter", Track = "Medic", Tier = 2, NodeCode = "MED-1R", UnlockLevel = 2,
		Parents = { "CombatTriage" }, PosX = P_R1[1], PosY = P_R1[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Bone Setter",
		Description = "Splints restore +25 bonus limb health.",
		SplintHealAdd = 25,
	}),
	RapidTourniquet = node({
		Id = "RapidTourniquet", Track = "Medic", Tier = 2, NodeCode = "MED-2L", UnlockLevel = 4,
		Parents = { "AdrenalineTriage" }, PosX = P_L2[1], PosY = P_L2[2], IconKey = "cross", CostMP = 1,
		DisplayName = "Rapid Tourniquet",
		Description = "+25% faster revive speed and +1 Med Pouch capacity.",
		ReviveSpeedAdd = 0.25, MedCapacityBonusAdd = 1,
	}),
	CombatStim = node({
		Id = "CombatStim", Track = "Medic", Tier = 2, NodeCode = "MED-LM", UnlockLevel = 4,
		Parents = { "AdrenalineTriage", "BioStabilizer" }, PosX = P_LM[1], PosY = P_LM[2], IconKey = "bolt", CostMP = 1, IsMinor = true,
		DisplayName = "Combat Stim",
		Description = "Synergy: +6% movement speed and -10% dodge stamina drain.",
		MoveSpeedAdd = 0.06, DodgeStaminaDelta = -0.10,
	}),
	CleanReattach = node({
		Id = "CleanReattach", Track = "Medic", Tier = 2, NodeCode = "MED-MR", UnlockLevel = 4,
		Parents = { "BioStabilizer", "BoneSetter" }, PosX = P_MR[1], PosY = P_MR[2], IconKey = "gem", CostMP = 1, IsMinor = true,
		DisplayName = "Clean Reattach",
		Description = "Synergy: +20 bonus splint limb heal and +20% revive speed.",
		SplintHealAdd = 20, ReviveSpeedAdd = 0.20,
	}),
	TraumaPadding = node({
		Id = "TraumaPadding", Track = "Medic", Tier = 2, NodeCode = "MED-2R", UnlockLevel = 4,
		Parents = { "BoneSetter" }, PosX = P_R2[1], PosY = P_R2[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Trauma Padding",
		Description = "+10% Regional Armor effectiveness against limb fractures.",
		ArmorEfficiencyAdd = 0.10,
	}),
	RescueDash = node({
		Id = "RescueDash", Track = "Medic", Tier = 2, NodeCode = "MED-3L", UnlockLevel = 6,
		Parents = { "RapidTourniquet", "CombatStim" }, PosX = P_L3[1], PosY = P_L3[2], IconKey = "cross", CostMP = 1,
		DisplayName = "Rescue Dash",
		Description = "+8% movement speed and +25% revive speed.",
		MoveSpeedAdd = 0.08, ReviveSpeedAdd = 0.25,
	}),
	VitalitySurge = node({
		Id = "VitalitySurge", Track = "Medic", Tier = 2, NodeCode = "MED-3M", UnlockLevel = 6,
		Parents = { "CombatStim", "CleanReattach" }, PosX = P_M3[1], PosY = P_M3[2], IconKey = "star", CostMP = 1,
		DisplayName = "Vitality Surge",
		Description = "+2 Med Pouch capacity and +20 Splint limb heal.",
		MedCapacityBonusAdd = 2, SplintHealAdd = 20,
	}),
	SkeletalBrace = node({
		Id = "SkeletalBrace", Track = "Medic", Tier = 2, NodeCode = "MED-3R", UnlockLevel = 6,
		Parents = { "CleanReattach", "TraumaPadding" }, PosX = P_R3[1], PosY = P_R3[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Skeletal Brace",
		Description = "+12% Regional Armor effectiveness and +25 Splint heal.",
		ArmorEfficiencyAdd = 0.12, SplintHealAdd = 25,
	}),
	CombatLifesaver = node({
		Id = "CombatLifesaver", Track = "Medic", Tier = 3, NodeCode = "KEY-ML", UnlockLevel = 8,
		Parents = { "RescueDash" }, PosX = P_KL[1], PosY = P_KL[2], IconKey = "star", CostMP = 2, IsKeystone = true,
		DisplayName = "Combat Lifesaver",
		Description = "Keystone: +60% Revive speed and +10% movement speed.",
		ReviveSpeedAdd = 0.60, MoveSpeedAdd = 0.10,
	}),
	NanoMedAura = node({
		Id = "NanoMedAura", Track = "Medic", Tier = 3, NodeCode = "KEY-MM", UnlockLevel = 8,
		Parents = { "VitalitySurge" }, PosX = P_KM[1], PosY = P_KM[2], IconKey = "gem", CostMP = 2, IsKeystone = true,
		DisplayName = "Nano-Med Aura",
		Description = "Keystone: +3 Med Pouch capacity, +35 Splint heal, and +10% Armor efficiency.",
		MedCapacityBonusAdd = 3, SplintHealAdd = 35, ArmorEfficiencyAdd = 0.10,
	}),
	FieldSurgeon = node({
		Id = "FieldSurgeon", Track = "Medic", Tier = 3, NodeCode = "KEY-MR", UnlockLevel = 8,
		Parents = { "SkeletalBrace" }, PosX = P_KR[1], PosY = P_KR[2], IconKey = "crown", CostMP = 2, IsKeystone = true,
		DisplayName = "Field Surgeon",
		Description = "Keystone: Field Medkits heal broken legs and +40% Revive speed.",
		ReviveSpeedAdd = 0.40, MedkitHealsBrokenLegs = true,
	}),

	-- ======================== WARDEN (14 NODES) ========================
	BountyLicense = node({
		Id = "BountyLicense", Track = "Warden", Tier = 1, NodeCode = "WRD-0", UnlockLevel = 1,
		PosX = P_ROOT[1], PosY = P_ROOT[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Bounty License",
		Description = "+25% Gold payout from Wanted Bandit bounties and Convoys.",
		BountyGoldAdd = 0.25,
	}),
	WardenMomentum = node({
		Id = "WardenMomentum", Track = "Warden", Tier = 2, NodeCode = "WRD-1L", UnlockLevel = 2,
		Parents = { "BountyLicense" }, PosX = P_L1[1], PosY = P_L1[2], IconKey = "bolt", CostMP = 1,
		DisplayName = "Warden Momentum",
		Description = "+20% Bounty Gold, -10% Bandit damage taken, and +25 Stamina on takedowns.",
		BountyGoldAdd = 0.20, BanditDamageReductionAdd = 0.10, WardenMomentum = true,
	}),
	IronBulwark = node({
		Id = "IronBulwark", Track = "Warden", Tier = 2, NodeCode = "WRD-1M", UnlockLevel = 2,
		Parents = { "BountyLicense" }, PosX = P_M1[1], PosY = P_M1[2], IconKey = "sword", CostMP = 1,
		DisplayName = "Iron Bulwark",
		Description = "+15% duel posture break and -10% dodge stamina cost.",
		PostureBreakAdd = 0.15, DodgeStaminaDelta = -0.10,
	}),
	Peacekeeper = node({
		Id = "Peacekeeper", Track = "Warden", Tier = 2, NodeCode = "WRD-1R", UnlockLevel = 2,
		Parents = { "BountyLicense" }, PosX = P_R1[1], PosY = P_R1[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Peacekeeper",
		Description = "-15% incoming damage from Wanted Rogue agents and Bandits.",
		BanditDamageReductionAdd = 0.15,
	}),
	ConvoyIntercept = node({
		Id = "ConvoyIntercept", Track = "Warden", Tier = 2, NodeCode = "WRD-2L", UnlockLevel = 4,
		Parents = { "WardenMomentum" }, PosX = P_L2[1], PosY = P_L2[2], IconKey = "anvil", CostMP = 1,
		DisplayName = "Convoy Intercept",
		Description = "+25% Gold payout from Convoys and +15% salvage carve bonus.",
		BountyGoldAdd = 0.25, CarveBonusAdd = 0.15,
	}),
	RiposteEdge = node({
		Id = "RiposteEdge", Track = "Warden", Tier = 2, NodeCode = "WRD-LM", UnlockLevel = 4,
		Parents = { "WardenMomentum", "IronBulwark" }, PosX = P_LM[1], PosY = P_LM[2], IconKey = "sword", CostMP = 1, IsMinor = true,
		DisplayName = "Riposte Edge",
		Description = "Synergy: +12% melee damage and +15% posture break.",
		MeleeDamageAdd = 0.12, PostureBreakAdd = 0.15,
	}),
	StalwartStance = node({
		Id = "StalwartStance", Track = "Warden", Tier = 2, NodeCode = "WRD-MR", UnlockLevel = 4,
		Parents = { "IronBulwark", "Peacekeeper" }, PosX = P_MR[1], PosY = P_MR[2], IconKey = "shield", CostMP = 1, IsMinor = true,
		DisplayName = "Stalwart Stance",
		Description = "Synergy: -10% Rogue/Bandit damage and +8% Armor efficiency.",
		BanditDamageReductionAdd = 0.10, ArmorEfficiencyAdd = 0.08,
	}),
	RiotPlating = node({
		Id = "RiotPlating", Track = "Warden", Tier = 2, NodeCode = "WRD-2R", UnlockLevel = 4,
		Parents = { "Peacekeeper" }, PosX = P_R2[1], PosY = P_R2[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Riot Plating",
		Description = "+12% Regional Armor effectiveness.",
		ArmorEfficiencyAdd = 0.12,
	}),
	WantedTracker = node({
		Id = "WantedTracker", Track = "Warden", Tier = 2, NodeCode = "WRD-3L", UnlockLevel = 6,
		Parents = { "ConvoyIntercept", "RiposteEdge" }, PosX = P_L3[1], PosY = P_L3[2], IconKey = "skull", CostMP = 1,
		DisplayName = "Wanted Tracker",
		Description = "+30% Gold payout and +15% Focus Scan range.",
		BountyGoldAdd = 0.30, FocusRangeAdd = 0.15,
	}),
	DeflectFlow = node({
		Id = "DeflectFlow", Track = "Warden", Tier = 2, NodeCode = "WRD-3M", UnlockLevel = 6,
		Parents = { "RiposteEdge", "StalwartStance" }, PosX = P_M3[1], PosY = P_M3[2], IconKey = "bolt", CostMP = 1,
		DisplayName = "Deflect Flow",
		Description = "Reduces Special Skill [V] cooldown by 12% and -12% dodge stamina.",
		SkillCooldownMultDelta = -0.12, DodgeStaminaDelta = -0.12,
	}),
	UnbreakableWill = node({
		Id = "UnbreakableWill", Track = "Warden", Tier = 2, NodeCode = "WRD-3R", UnlockLevel = 6,
		Parents = { "StalwartStance", "RiotPlating" }, PosX = P_R3[1], PosY = P_R3[2], IconKey = "shield", CostMP = 1,
		DisplayName = "Unbreakable",
		Description = "-12% Bandit damage taken and +12% Regional Armor effectiveness.",
		BanditDamageReductionAdd = 0.12, ArmorEfficiencyAdd = 0.12,
	}),
	HighMarshal = node({
		Id = "HighMarshal", Track = "Warden", Tier = 3, NodeCode = "KEY-WL", UnlockLevel = 8,
		Parents = { "WantedTracker" }, PosX = P_KL[1], PosY = P_KL[2], IconKey = "crown", CostMP = 2, IsKeystone = true,
		DisplayName = "High Marshal",
		Description = "Keystone: +45% Gold payout and -20% Rogue/Bandit damage taken.",
		BountyGoldAdd = 0.45, BanditDamageReductionAdd = 0.20,
	}),
	SentinelCounter = node({
		Id = "SentinelCounter", Track = "Warden", Tier = 3, NodeCode = "KEY-WM", UnlockLevel = 8,
		Parents = { "DeflectFlow" }, PosX = P_KM[1], PosY = P_KM[2], IconKey = "star", CostMP = 2, IsKeystone = true,
		DisplayName = "Sentinel Counter",
		Description = "Keystone: +25% melee damage, +25% posture break, and -15% Skill [V] cooldown.",
		MeleeDamageAdd = 0.25, PostureBreakAdd = 0.25, SkillCooldownMultDelta = -0.15,
	}),
	AegisProtocol = node({
		Id = "AegisProtocol", Track = "Warden", Tier = 3, NodeCode = "KEY-WR", UnlockLevel = 8,
		Parents = { "UnbreakableWill" }, PosX = P_KR[1], PosY = P_KR[2], IconKey = "shield", CostMP = 2, IsKeystone = true,
		DisplayName = "Aegis Protocol",
		Description = "Keystone: +25% Regional Armor effectiveness and -20% Rogue/Bandit damage taken.",
		ArmorEfficiencyAdd = 0.25, BanditDamageReductionAdd = 0.20,
	}),
})

MasteryConfig.TreeByTrack = table.freeze({
	Artisan = table.freeze({
		"PrecisionCarve",
		"AlloyBlueprints", "ModularRailworks", "SalvageRecycler",
		"ApexSchematic", "CoreChambering", "CatalystPress", "MunitionsPress",
		"MasterTempering", "HarmonicResonance", "FieldPouches",
		"GrandForgemaster", "ArcaneResonator", "MasterArmorsmith",
	}),
	Breaker = table.freeze({
		"ArmorShatter",
		"ShockwaveSmash", "CleavingMomentum", "ConcussiveImpact",
		"CarapaceRend", "SunderingArc", "UnstoppableSwing", "PoiseCrusher",
		"ExposedPunish", "OverchargedSlam", "ExecutionerEdge",
		"TitanBreaker", "SeismicOverdrive", "JuggernautKey",
	}),
	Scout = table.freeze({
		"TrailSense",
		"TrackScanner", "OpticCalibration", "BallisticFocus",
		"SilentStalker", "SuppressedLethality", "MatchBarrel", "QuickMag",
		"HunterMark", "Heartseeker", "DeadeyeRhythm",
		"ApexPathfinder", "WeakpointHunter", "LeadStorm",
	}),
	Medic = table.freeze({
		"CombatTriage",
		"AdrenalineTriage", "BioStabilizer", "BoneSetter",
		"RapidTourniquet", "CombatStim", "CleanReattach", "TraumaPadding",
		"RescueDash", "VitalitySurge", "SkeletalBrace",
		"CombatLifesaver", "NanoMedAura", "FieldSurgeon",
	}),
	Warden = table.freeze({
		"BountyLicense",
		"WardenMomentum", "IronBulwark", "Peacekeeper",
		"ConvoyIntercept", "RiposteEdge", "StalwartStance", "RiotPlating",
		"WantedTracker", "DeflectFlow", "UnbreakableWill",
		"HighMarshal", "SentinelCounter", "AegisProtocol",
	}),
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

function MasteryConfig.GetEffectiveStatPoints(rawPoints: number): number
	local clamped = math.clamp(math.floor(rawPoints or 0), 0, MasteryConfig.MaxPointsPerStat)
	if clamped <= MasteryConfig.SoftCapThreshold then
		return clamped
	end
	return MasteryConfig.SoftCapThreshold + (clamped - MasteryConfig.SoftCapThreshold) * MasteryConfig.PostSoftCapScale
end

function MasteryConfig.CreateDefaultStats(): AgentStatAllocation
	return {
		VIT = 0,
		END = 0,
		STR = 0,
		PRC = 0,
		AGI = 0,
		RES = 0,
		COM = 0,
		TAC = 0,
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
		ForgeCostMult = 1.0,
		UpgradeCostMult = 1.0,
		AmmoYieldMult = 1.0,
		RefineDoubleChance = 0.0,
		FreeCraftRefundChance = 0.0,
		SkillCorePotencyMult = 1.0,
		SkillCooldownMult = 1.0,
		SkillBlastRadiusMult = 1.0,
		PostureBreakMult = 1.0,
		CanCraftRing2Special = false,
		CanCraftRing3Special = false,
		CanCraftWeaponMods = false,
		CanCraftSkillCores = false,
		CanProcessRaw = false,
		StaminaRegenMult = 1.0,
		SprintStaminaMult = 1.0,
		HeavyAttackDamageMult = 1.0,
		WeaponSwapSpeedMult = 1.0,
		ThrowablePowerMult = 1.0,
		StumbleResistMult = 1.0,
		BlockPostureDamageMult = 1.0,
		RagdollRecoverySpeedMult = 1.0,
		NoiseRadiusMult = 1.0,
		FieldActionSpeedMult = 1.0,
		UnsecuredBagBonus = 0,
		LimbHealthMult = 1.0,
		MedHealMult = 1.0,
		ArmorPierceBonus = 0,
		DodgeRollIFrameAdd = 0.0,
		BpVitLastStand = false,
		BpVitUndying = false,
		BpEndInjuredRegen = false,
		BpEndSecondWind = false,
		BpStrMicroStumble = false,
		BpStrColossus = false,
		BpPrcExposedMark = false,
		BpPrcDeadeye = false,
		BpAgiPerfectDodgeHaste = false,
		BpAgiPhantomStep = false,
		BpResPlateCdReset = false,
		BpResOverdrivePulse = false,
		BpComParryRefill = false,
		BpComUnshakeable = false,
		BpTacGhostQuartermaster = false,
	}
end

function MasteryConfig.ApplyStatsToBonuses(bonuses: MasteryBonuses, stats: AgentStatAllocation)
	local vitRaw = math.clamp(math.floor(stats.VIT or 0), 0, MasteryConfig.MaxPointsPerStat)
	local endRaw = math.clamp(math.floor(stats.END or 0), 0, MasteryConfig.MaxPointsPerStat)
	local strRaw = math.clamp(math.floor(stats.STR or 0), 0, MasteryConfig.MaxPointsPerStat)
	local prcRaw = math.clamp(math.floor(stats.PRC or 0), 0, MasteryConfig.MaxPointsPerStat)
	local agiRaw = math.clamp(math.floor(stats.AGI or 0), 0, MasteryConfig.MaxPointsPerStat)
	local resRaw = math.clamp(math.floor(stats.RES or 0), 0, MasteryConfig.MaxPointsPerStat)
	local comRaw = math.clamp(math.floor(stats.COM or 0), 0, MasteryConfig.MaxPointsPerStat)
	local tacRaw = math.clamp(math.floor(stats.TAC or 0), 0, MasteryConfig.MaxPointsPerStat)

	local vit = MasteryConfig.GetEffectiveStatPoints(vitRaw)
	local endu = MasteryConfig.GetEffectiveStatPoints(endRaw)
	local str = MasteryConfig.GetEffectiveStatPoints(strRaw)
	local prc = MasteryConfig.GetEffectiveStatPoints(prcRaw)
	local agi = MasteryConfig.GetEffectiveStatPoints(agiRaw)
	local res = MasteryConfig.GetEffectiveStatPoints(resRaw)
	local com = MasteryConfig.GetEffectiveStatPoints(comRaw)
	local tac = MasteryConfig.GetEffectiveStatPoints(tacRaw)

	-- Continuous per-point scaling (full up to Soft Cap 12, 55% from 13..20)
	bonuses.MaxVitalityAdd += vit * 4.0
	bonuses.BleedResistMult *= math.clamp(1.0 - vit * 0.025, 0.45, 1.0)
	bonuses.MaxStaminaAdd += endu * 5.0
	bonuses.FractureResistMult *= math.clamp(1.0 - endu * 0.022, 0.55, 1.0)
	bonuses.MeleeDamageMult += str * 0.035
	bonuses.TearPowerMult += str * 0.035
	bonuses.WeakpointDamageMult += prc * 0.035
	bonuses.ReloadSpeedMult += prc * 0.02
	bonuses.MoveSpeedMult += agi * 0.018
	bonuses.DodgeStaminaMult *= math.clamp(1.0 - agi * 0.025, 0.50, 1.0)
	bonuses.SkillCorePotencyMult += res * 0.035
	bonuses.SkillCooldownMult = math.clamp(bonuses.SkillCooldownMult - res * 0.018, 0.45, 1.0)
	bonuses.StumbleResistMult += com * 0.035
	bonuses.BlockPostureDamageMult = math.clamp(bonuses.BlockPostureDamageMult - com * 0.02, 0.45, 1.0)
	bonuses.NoiseRadiusMult = math.clamp(bonuses.NoiseRadiusMult - tac * 0.022, 0.40, 1.0)
	bonuses.FieldActionSpeedMult += tac * 0.025

	-- Breakpoints: VIT (5/10/15/20)
	if vitRaw >= 5 then
		bonuses.MedHealMult += 0.10
	end
	if vitRaw >= 10 then
		bonuses.BpVitLastStand = true
	end
	if vitRaw >= 15 then
		bonuses.LimbHealthMult += 0.15
	end
	if vitRaw >= 20 then
		bonuses.BpVitUndying = true
	end

	-- Breakpoints: END (5/10/15/20)
	if endRaw >= 5 then
		bonuses.StaminaRegenMult += 0.12
	end
	if endRaw >= 10 then
		bonuses.SprintStaminaMult = math.clamp(bonuses.SprintStaminaMult - 0.15, 0.50, 1.0)
	end
	if endRaw >= 15 then
		bonuses.BpEndInjuredRegen = true
	end
	if endRaw >= 20 then
		bonuses.BpEndSecondWind = true
	end

	-- Breakpoints: STR (5/10/15/20)
	if strRaw >= 5 then
		bonuses.HeavyAttackDamageMult += 0.10
	end
	if strRaw >= 10 then
		bonuses.BpStrMicroStumble = true
	end
	if strRaw >= 15 then
		bonuses.PostureBreakMult += 0.15
	end
	if strRaw >= 20 then
		bonuses.BpStrColossus = true
	end

	-- Breakpoints: PRC (5/10/15/20)
	if prcRaw >= 5 then
		bonuses.GunRecoilMult = math.clamp(bonuses.GunRecoilMult - 0.10, 0.35, 1.5)
	end
	if prcRaw >= 10 then
		bonuses.BpPrcExposedMark = true
	end
	if prcRaw >= 15 then
		bonuses.ArmorPierceBonus += 20
	end
	if prcRaw >= 20 then
		bonuses.BpPrcDeadeye = true
	end

	-- Breakpoints: AGI (5/10/15/20)
	if agiRaw >= 5 then
		bonuses.WeaponSwapSpeedMult += 0.08
	end
	if agiRaw >= 10 then
		bonuses.BpAgiPerfectDodgeHaste = true
	end
	if agiRaw >= 15 then
		bonuses.DodgeRollIFrameAdd += 0.08
	end
	if agiRaw >= 20 then
		bonuses.BpAgiPhantomStep = true
	end

	-- Breakpoints: RES (5/10/15/20)
	if resRaw >= 5 then
		bonuses.ThrowablePowerMult += 0.12
	end
	if resRaw >= 10 then
		bonuses.BpResPlateCdReset = true
	end
	if resRaw >= 15 then
		bonuses.SkillBlastRadiusMult += 0.18
	end
	if resRaw >= 20 then
		bonuses.BpResOverdrivePulse = true
	end

	-- Breakpoints: COM (5/10/15/20)
	if comRaw >= 5 then
		bonuses.BlockPostureDamageMult = math.clamp(bonuses.BlockPostureDamageMult - 0.15, 0.40, 1.0)
	end
	if comRaw >= 10 then
		bonuses.BpComParryRefill = true
	end
	if comRaw >= 15 then
		bonuses.RagdollRecoverySpeedMult += 0.30
	end
	if comRaw >= 20 then
		bonuses.BpComUnshakeable = true
	end

	-- Breakpoints: TAC (5/10/15/20)
	if tacRaw >= 5 then
		bonuses.FocusRangeMult += 0.18
	end
	if tacRaw >= 10 then
		bonuses.NoiseRadiusMult = math.clamp(bonuses.NoiseRadiusMult - 0.25, 0.35, 1.0)
	end
	if tacRaw >= 15 then
		bonuses.FieldActionSpeedMult += 0.25
		bonuses.ReviveSpeedMult += 0.25
	end
	if tacRaw >= 20 then
		bonuses.UnsecuredBagBonus += 3
		bonuses.CarveBonusChance += 0.15
		bonuses.BpTacGhostQuartermaster = true
	end
end

return table.freeze(MasteryConfig)
