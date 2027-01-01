--!strict

export type RecipeCategory = "special" | "weapons" | "smelt" | "mold" | "ammo" | "gadgets"

export type RecipeOutputKind = "UnlockWeapon" | "GrantAmmo" | "GrantSuppressor" | "GrantThrowable" | "GrantMedkit" | "GrantMaterial"

export type ThrowableKind = "DecoyCan" | "AcidVial" | "ShockBomb"

export type WeaponModSlot = "Muzzle" | "Optic" | "Core"

export type WeaponModDef = {
	Id: string,
	Slot: WeaponModSlot,
	AppliesTo: "Firearm" | "Melee" | "All",
	DisplayName: string,
	Summary: string,
	ElementTag: string?,
	ElementColor: Color3?,
	DamageAdd: number,
	TearAdd: number,
	NoiseDelta: number,
	RecoilMultDelta: number,
	MagCapBonusPct: number,
	CooldownMultDelta: number,
	StaminaRefundOnHit: number,
	RequiredPerkId: string?,
	ArtisanXp: number,
	Costs: { [string]: number },
}

export type WorkbenchRecipeDef = {
	Id: string,
	DisplayName: string,
	Category: RecipeCategory,
	RoleTag: string,
	Summary: string,
	OutputLabel: string,
	OutputKind: RecipeOutputKind,
	PermanentHoldForge: boolean,
	SupportsBatch: boolean?,
	RequiredPerkId: string?,
	TargetWeaponId: string?,
	OutputMaterialId: string?,
	AmmoType: string?,
	AmmoAmount: number?,
	ThrowableKind: ThrowableKind?,
	GrantCount: number?,
	ArtisanXp: number,
	Costs: { [string]: number },
}

export type SalvageDropEntry = {
	MaterialId: string,
	Weight: number,
	MinQty: number,
	MaxQty: number,
}

export type WeaponUpgradeTierDef = {
	Tier: number,
	Title: string,
	Summary: string,
	DamageMult: number,
	TearMult: number,
	ArmorPierceBonus: number,
	SpeedMult: number,
	ArtisanXp: number,
	Costs: { [string]: number },
}

export type WeaponCalibrationId = "Standard" | "Lightweight" | "ArmorCracker" | "Stabilized" | "Overcharged"

export type WeaponCalibrationDef = {
	Id: WeaponCalibrationId,
	DisplayName: string,
	RoleTag: string,
	ProsLabel: string,
	ConsLabel: string,
	DamageMult: number,
	TearMult: number,
	ArmorPierceBonus: number,
	SpeedMult: number,
	RecoilMultDelta: number,
	StaminaCostMult: number,
	WeakpointMult: number,
	PostureBreakMult: number,
	MagCapMult: number,
	SkillPotencyMult: number,
	SkillCooldownMultDelta: number,
	GoldCost: number,
	ArtisanXp: number,
	Costs: { [string]: number },
}

local WorkbenchConfig = {}

-- Workspace folder & remote names (self-registered under SurvivalSystemRemotes so zero remote-table conflicts occur)
WorkbenchConfig.WorldFolderName = "SurvivalCraftingWorld"
WorkbenchConfig.SalvageCacheFolderName = "SurvivalSalvageCaches"
WorkbenchConfig.DroppedSatchelFolderName = "DroppedSalvageSatchels"
WorkbenchConfig.SalvageCacheTag = "SurvivalSalvageCache"
WorkbenchConfig.WorkbenchTag = "SurvivalArtisanWorkbench"

WorkbenchConfig.Remotes = table.freeze({
	WorkbenchAction = "WorkbenchAction",
	WorkbenchSync = "WorkbenchSync",
	ThrowableAction = "ThrowableAction",
	ThrowableEvent = "ThrowableEvent",
})

-- 3D Blender prop dimensions & ground-origin CFrame offsets from batch2_workbench_metrics.json
WorkbenchConfig.BenchColliderSize = Vector3.new(8.6, 3.1, 3.3)
WorkbenchConfig.BenchVisualOffset = Vector3.new(0.34, 3.35, -0.053)
WorkbenchConfig.CrateColliderSize = Vector3.new(3.46, 1.92, 2.38)
WorkbenchConfig.CrateVisualOffset = Vector3.new(0.0, 0.96, -0.04)
WorkbenchConfig.WorkbenchInteractRangeStuds = 13.5

-- Scouting Focus Scan [C], Hold [E] Cache Pry, and Unsecured Salvage Extraction rules
WorkbenchConfig.GearClankNoiseRadiusStuds = 42.0
WorkbenchConfig.GearClankIntervalSec = 1.35

WorkbenchConfig.CratePryHoldSec = 2.0
WorkbenchConfig.CratePryNoiseRadiusStuds = 24.0
WorkbenchConfig.CrateRespawnSec = 85.0
WorkbenchConfig.DroppedSatchelLifetimeSec = 150.0
WorkbenchConfig.FocusEchoRangeStuds = 125.0
WorkbenchConfig.FocusEchoDurationSec = 7.5
WorkbenchConfig.HoldToForgeDurationSec = 0.90

-- Improvised Suppressor & 1-Slot Contextual Throwables ([Q] / Mobile Throw)
WorkbenchConfig.SuppressorMaxShots = 12
WorkbenchConfig.SuppressorQuietRadiusStuds = 28.0
WorkbenchConfig.SuppressorCompatibleWeapons = table.freeze({
	BlockPistol = true,
	BlockSMG = true,
})

-- Effectively uncapped; 9999 only keeps saved values sane
WorkbenchConfig.ThrowableCaps = table.freeze({
	DecoyCan = 9999,
	AcidVial = 9999,
	ShockBomb = 9999,
})

WorkbenchConfig.ThrowCooldownSec = 0.85
WorkbenchConfig.DecoyThrowSpeed = 50.0
WorkbenchConfig.DecoyLureRadiusStuds = 78.0
WorkbenchConfig.AcidThrowSpeed = 46.0
WorkbenchConfig.AcidSplashRadiusStuds = 11.5
WorkbenchConfig.AcidArmorTearDamage = 58.0
WorkbenchConfig.AcidBodyDamage = 24.0
WorkbenchConfig.AcidSoftenDurationSec = 10.0
WorkbenchConfig.AcidSoftenTearMult = 1.45

-- Lingering acid pool
WorkbenchConfig.AcidPoolDurationSec = 8.0
WorkbenchConfig.AcidPoolTickSec = 0.75
WorkbenchConfig.AcidTickVitalityDamage = 3.0
WorkbenchConfig.AcidTickLimbDamage = 4.0

-- Stormburst Bomb (electromagnetic blast)
WorkbenchConfig.ShockThrowSpeed = 46.0
WorkbenchConfig.ShockRadiusStuds = 16.0
WorkbenchConfig.ShockDamage = 18.0
WorkbenchConfig.ShockLaunchSpeed = 70.0
WorkbenchConfig.ShockRagdollSec = 3.5
WorkbenchConfig.ShockMonsterStunSec = 3.5
WorkbenchConfig.ShockPartTearChance = 0.5
WorkbenchConfig.ShockCountAttribute = "ThrowableShockCount"

-- false = the thrower is immune to their own acid and shock
WorkbenchConfig.ThrowableSelfDamage = true

WorkbenchConfig.CategoriesOrder = table.freeze({
	"special",
	"weapons",
	"smelt",
	"mold",
	"ammo",
	"gadgets",
}) :: { RecipeCategory }

WorkbenchConfig.CategoryLabels = table.freeze({
	special = "[1] Special Weapons",
	weapons = "[2] Firearms & Blades",
	smelt = "[3] Smelt & Distill",
	mold = "[4] Mold Casting",
	ammo = "[5] Ammo & Tools",
	gadgets = "[5] Tactical Tools",
})

WorkbenchConfig.RecipesOrder = table.freeze({
	"Craft_TwinKatanas",
	"Craft_Halberd",
	"Craft_Greatsword",
	"Craft_Warhammer",
	"Craft_TacticalCombatKnife",
	"Craft_TacticalHatchet",
	"Craft_ScrapGreatHammer",
	"Craft_BlockSMG",
	"Craft_BlockShotgun",
	"Craft_FrontierRifle",
	"Craft_HeavySniper",
	"Smelt_BioResin",
	"Smelt_AlloyCharge",
	"Process_ReactorCell",
	"Mold_BioPolymer",
	"Mold_WeaponBlank",
	"Mold_VolcanicIngot",
	"Craft_AmmoLight12",
	"Craft_AmmoShell6",
	"Craft_AmmoHeavy5",
	"Craft_AmmoBmg3",
	"Craft_Suppressor",
	"Craft_AcidVial",
	"Craft_ShockBomb",
	"Craft_DecoyCan",
	"Craft_FieldMedkit",
})

WorkbenchConfig.Recipes = table.freeze({
	Craft_TwinKatanas = table.freeze({
		Id = "Craft_TwinKatanas",
		DisplayName = "OVERRIDE TWINS",
		Category = "special",
		RoleTag = "Dual Astral Blades (23 DMG, 26 Tear, 5.4m)",
		Summary = "Stage 3 Forge: Assemble from Molded Weapon Blank, Molded Bio-Polymer, and Stabilized Reactor Cell. Requires Alloy Blueprints.",
		OutputLabel = "Permanent Special Weapon",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		RequiredPerkId = "AlloyBlueprints",
		TargetWeaponId = "TwinKatanas",
		ArtisanXp = 110,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 2,
			RefinedBioPolymer_R2 = 2,
			StabilizedReactorCell_R2 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_Halberd = table.freeze({
		Id = "Craft_Halberd",
		DisplayName = "TEMPEST LANCE",
		Category = "special",
		RoleTag = "Storm Halberd (27 DMG, 31 Tear, 8.4m)",
		Summary = "Stage 3 Forge: Assemble from Molded Weapon Blanks, Molded Bio-Polymer, and Stabilized Reactor Cells. Requires Alloy Blueprints.",
		OutputLabel = "Permanent Special Weapon",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		RequiredPerkId = "AlloyBlueprints",
		TargetWeaponId = "Halberd",
		ArtisanXp = 120,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 2,
			RefinedBioPolymer_R2 = 1,
			StabilizedReactorCell_R2 = 2,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_Greatsword = table.freeze({
		Id = "Craft_Greatsword",
		DisplayName = "SOLARIS BLADE",
		Category = "special",
		RoleTag = "Apex Solar Greatsword (29 DMG, 34 Tear, 6.8m)",
		Summary = "Stage 3 Apex Forge: Assemble from Cast Apex Slag Mold, Molded Weapon Blank, Reactor Cell, and Apex Furnace Core.",
		OutputLabel = "Permanent Apex Special",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		RequiredPerkId = "ApexSchematic",
		TargetWeaponId = "Greatsword",
		ArtisanXp = 165,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 1,
			StabilizedReactorCell_R2 = 1,
			VolcanicAlloyIngot_R3 = 1,
			ApexFurnaceCore_T3 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_Warhammer = table.freeze({
		Id = "Craft_Warhammer",
		DisplayName = "FORGEBREAKER",
		Category = "special",
		RoleTag = "Apex Pyro Warhammer (39 DMG, 45 Tear, 6.0m)",
		Summary = "Stage 3 Apex Forge: Assemble from 2 Cast Apex Slag Molds, Molded Weapon Blank, and Apex Furnace Core.",
		OutputLabel = "Permanent Apex Special",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		RequiredPerkId = "ApexSchematic",
		TargetWeaponId = "Warhammer",
		ArtisanXp = 180,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 1,
			VolcanicAlloyIngot_R3 = 2,
			ApexFurnaceCore_T3 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Smelt_BioResin = table.freeze({
		Id = "Smelt_BioResin",
		DisplayName = "Distill Bio-Resin",
		Category = "smelt",
		RoleTag = "Stage 1 Distill (Raw Organ -> Resin)",
		Summary = "Distills raw Stalker Sinew and Acid Glands into liquid Bio-Resin ready for the Molding Press.",
		OutputLabel = "+1 Distilled Bio-Resin",
		OutputKind = "GrantMaterial",
		PermanentHoldForge = false,
		SupportsBatch = true,
		OutputMaterialId = "DistilledBioResin_R1",
		GrantCount = 1,
		ArtisanXp = 18,
		Costs = table.freeze({
			StalkerSinew_T1 = 2,
			AcidGland_T1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Smelt_AlloyCharge = table.freeze({
		Id = "Smelt_AlloyCharge",
		DisplayName = "Smelt Alloy Charge",
		Category = "smelt",
		RoleTag = "Stage 1 Smelt (Raw Scrap + Chitin -> Alloy)",
		Summary = "Smelts Scrap Receivers and Hound Chitin Plates into molten alloy charge ready for the Molding Press.",
		OutputLabel = "+1 Smelted Alloy Charge",
		OutputKind = "GrantMaterial",
		PermanentHoldForge = false,
		SupportsBatch = true,
		OutputMaterialId = "MoltenScrapAlloy_R2",
		GrantCount = 1,
		ArtisanXp = 24,
		Costs = table.freeze({
			ScrapReceiver_T1 = 2,
			HoundChitinPlate_T1 = 2,
		}),
	}) :: WorkbenchRecipeDef,

	Process_ReactorCell = table.freeze({
		Id = "Process_ReactorCell",
		DisplayName = "Distill Reactor Cell",
		Category = "smelt",
		RoleTag = "Stage 1 Distill (Core Shard -> Reactor Cell)",
		Summary = "Distills and stabilizes raw Behemoth Core Shards into Reactor Cells for Special Weapons and Skill Cores.",
		OutputLabel = "+1 Stabilized Reactor Cell",
		OutputKind = "GrantMaterial",
		PermanentHoldForge = false,
		SupportsBatch = true,
		OutputMaterialId = "StabilizedReactorCell_R2",
		GrantCount = 1,
		ArtisanXp = 34,
		Costs = table.freeze({
			BehemothCoreShard_T2 = 1,
			SalvagedPowder_T1 = 2,
		}),
	}) :: WorkbenchRecipeDef,

	Mold_BioPolymer = table.freeze({
		Id = "Mold_BioPolymer",
		DisplayName = "Cast Bio-Polymer Mold",
		Category = "mold",
		RoleTag = "Stage 2 Mold Cast (Resin -> Bio-Polymer)",
		Summary = "Presses Distilled Bio-Resin into a cured Molded Bio-Polymer block for Silencers, Optics, and Special Weapons.",
		OutputLabel = "+1 Molded Bio-Polymer",
		OutputKind = "GrantMaterial",
		PermanentHoldForge = false,
		SupportsBatch = true,
		OutputMaterialId = "RefinedBioPolymer_R2",
		GrantCount = 1,
		ArtisanXp = 22,
		Costs = table.freeze({
			DistilledBioResin_R1 = 1,
			TemperedSpring_T1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Mold_WeaponBlank = table.freeze({
		Id = "Mold_WeaponBlank",
		DisplayName = "Cast Alloy Weapon Blank",
		Category = "mold",
		RoleTag = "Stage 2 Mold Cast (Alloy -> Weapon Blank)",
		Summary = "Pours Smelted Alloy Charge into a precision weapon mold to form a reinforced blade/receiver blank.",
		OutputLabel = "+1 Cast Alloy Weapon Blank",
		OutputKind = "GrantMaterial",
		PermanentHoldForge = false,
		SupportsBatch = true,
		OutputMaterialId = "MoldedWeaponBlank_R2",
		GrantCount = 1,
		ArtisanXp = 30,
		Costs = table.freeze({
			MoltenScrapAlloy_R2 = 1,
			TemperedSpring_T1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Mold_VolcanicIngot = table.freeze({
		Id = "Mold_VolcanicIngot",
		DisplayName = "Cast Apex Slag Mold",
		Category = "mold",
		RoleTag = "Stage 2 Apex Mold (Slag + Alloy -> Apex Mold)",
		Summary = "Casts raw Cinder Goliath Volcanic Slag with Smelted Alloy Charge into an Apex Slag Mold for Solaris & Forgebreaker.",
		OutputLabel = "+1 Cast Apex Slag Mold",
		OutputKind = "GrantMaterial",
		PermanentHoldForge = false,
		SupportsBatch = true,
		OutputMaterialId = "VolcanicAlloyIngot_R3",
		GrantCount = 1,
		ArtisanXp = 54,
		Costs = table.freeze({
			VolcanicSlagBarrel_T3 = 1,
			MoltenScrapAlloy_R2 = 1,
		}),
	}) :: WorkbenchRecipeDef,
	Craft_TacticalCombatKnife = table.freeze({
		Id = "Craft_TacticalCombatKnife",
		DisplayName = "Tactical Combat Knife",
		Category = "weapons",
		RoleTag = "Ultra-Fast Bleed Blade (1.15 Bleed, 1.4x Weakpoint, 0.34s)",
		Summary = "Stage 3 Forge: Assemble from Smelted Alloy Charge and Distilled Bio-Resin for rapid close-quarters combos and deep arterial bleed.",
		OutputLabel = "Permanent Weapon Unlock",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		TargetWeaponId = "TacticalCombatKnife",
		ArtisanXp = 40,
		Costs = table.freeze({
			MoltenScrapAlloy_R2 = 1,
			DistilledBioResin_R1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_TacticalHatchet = table.freeze({
		Id = "Craft_TacticalHatchet",
		DisplayName = "Tactical Hatchet",
		Category = "weapons",
		RoleTag = "Fast Tear Blade (24 Tear, 0.44s swing)",
		Summary = "Stage 3 Forge: Assemble from a Cast Alloy Weapon Blank and Distilled Bio-Resin to sever monster components cleanly.",
		OutputLabel = "Permanent Weapon Unlock",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		TargetWeaponId = "TacticalHatchet",
		ArtisanXp = 50,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 1,
			DistilledBioResin_R1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_ScrapGreatHammer = table.freeze({
		Id = "Craft_ScrapGreatHammer",
		DisplayName = "Scrap Great Hammer",
		Category = "weapons",
		RoleTag = "Heavy Armor Breaker (38 Tear, 24 Limb DMG, 8.4m)",
		Summary = "Stage 3 Forge: Assemble from Cast Alloy Weapon Blanks, Smelted Alloy Charge, and Molded Bio-Polymer. Shatters monster armor plates with crushing stagger.",
		OutputLabel = "Permanent Weapon Unlock",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		TargetWeaponId = "ScrapGreatHammer",
		ArtisanXp = 85,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 2,
			MoltenScrapAlloy_R2 = 1,
			RefinedBioPolymer_R2 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_BlockSMG = table.freeze({
		Id = "Craft_BlockSMG",
		DisplayName = "Scrap Compact SMG",
		Category = "weapons",
		RoleTag = "9mm Auto Crowd Shredder (24 mag, 135m noise)",
		Summary = "Stage 3 Forge: Assemble from a Cast Alloy Weapon Blank, Smelted Alloy Charge, and Distilled Bio-Resin. Compatible with Improvised Suppressor.",
		OutputLabel = "Permanent Weapon Unlock",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		TargetWeaponId = "BlockSMG",
		ArtisanXp = 65,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 1,
			MoltenScrapAlloy_R2 = 1,
			DistilledBioResin_R1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_BlockShotgun = table.freeze({
		Id = "Craft_BlockShotgun",
		DisplayName = "Scrap Breacher Shotgun",
		Category = "weapons",
		RoleTag = "12G Point-Blank Stopper (6 shell, 210m noise)",
		Summary = "Stage 3 Forge: Assemble from Cast Alloy Weapon Blanks and Smelted Alloy Charge. Shatters armor and severs limbs at point-blank range.",
		OutputLabel = "Permanent Weapon Unlock",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		TargetWeaponId = "BlockShotgun",
		ArtisanXp = 75,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 2,
			MoltenScrapAlloy_R2 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_FrontierRifle = table.freeze({
		Id = "Craft_FrontierRifle",
		DisplayName = "Frontier Rifle .308",
		Category = "weapons",
		RoleTag = "Precision Weakpoint Rifle (8 mag, 215m noise)",
		Summary = "Stage 3 Forge: Assemble from Cast Alloy Weapon Blanks and Molded Bio-Polymer. Tuned to punish exposed thermal WeakpointCore organs.",
		OutputLabel = "Permanent Weapon Unlock",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		TargetWeaponId = "FrontierRifle",
		ArtisanXp = 90,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 2,
			RefinedBioPolymer_R2 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_HeavySniper = table.freeze({
		Id = "Craft_HeavySniper",
		DisplayName = "APEX .50 BMG",
		Category = "weapons",
		RoleTag = "Anti-Materiel 6x Scope (5 mag, 98 Tear)",
		Summary = "Stage 3 Forge: Assemble from Cast Alloy Weapon Blanks, Molded Bio-Polymer, and a Stabilized Reactor Cell to strip monster armor plating in a single round.",
		OutputLabel = "Permanent Weapon Unlock",
		OutputKind = "UnlockWeapon",
		PermanentHoldForge = true,
		TargetWeaponId = "HeavySniper",
		ArtisanXp = 125,
		Costs = table.freeze({
			MoldedWeaponBlank_R2 = 2,
			RefinedBioPolymer_R2 = 2,
			StabilizedReactorCell_R2 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_AmmoLight12 = table.freeze({
		Id = "Craft_AmmoLight12",
		DisplayName = "Light Ammo Pack (+12)",
		Category = "ammo",
		RoleTag = ".45 ACP / 9mm Rounds (Cap 48)",
		Summary = "Presses +12 Light rounds into your reserve pouch for BlockPistol and BlockSMG.",
		OutputLabel = "+12 Light Reserve",
		OutputKind = "GrantAmmo",
		PermanentHoldForge = false,
		AmmoType = "Light",
		AmmoAmount = 12,
		ArtisanXp = 18,
		Costs = table.freeze({
			ScrapReceiver_T1 = 1,
			SalvagedPowder_T1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_AmmoShell6 = table.freeze({
		Id = "Craft_AmmoShell6",
		DisplayName = "12G Buckshot Pack (+6)",
		Category = "ammo",
		RoleTag = "12-Gauge Shells (Cap 16)",
		Summary = "Loads +6 heavy 12-Gauge buckshot shells into your reserve pouch for BlockShotgun.",
		OutputLabel = "+6 Shell Reserve",
		OutputKind = "GrantAmmo",
		PermanentHoldForge = false,
		AmmoType = "Shell",
		AmmoAmount = 6,
		ArtisanXp = 22,
		Costs = table.freeze({
			ScrapReceiver_T1 = 1,
			SalvagedPowder_T1 = 2,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_AmmoHeavy5 = table.freeze({
		Id = "Craft_AmmoHeavy5",
		DisplayName = ".308 Heavy Pack (+5)",
		Category = "ammo",
		RoleTag = ".308 Rifle Cartridges (Cap 15)",
		Summary = "Loads +5 high-velocity .308 cartridges into your reserve pouch for FrontierRifle.",
		OutputLabel = "+5 Heavy Reserve",
		OutputKind = "GrantAmmo",
		PermanentHoldForge = false,
		AmmoType = "Heavy",
		AmmoAmount = 5,
		ArtisanXp = 24,
		Costs = table.freeze({
			TemperedSpring_T1 = 1,
			SalvagedPowder_T1 = 2,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_AmmoBmg3 = table.freeze({
		Id = "Craft_AmmoBmg3",
		DisplayName = ".50 BMG Match Pack (+3)",
		Category = "ammo",
		RoleTag = ".50 Anti-Materiel Rounds (Cap 10)",
		Summary = "Precision-loads +3 heavy .50 BMG armor-piercing rounds for APEX .50 BMG.",
		OutputLabel = "+3 .50 BMG Reserve",
		OutputKind = "GrantAmmo",
		PermanentHoldForge = false,
		AmmoType = "AntiMateriel",
		AmmoAmount = 3,
		ArtisanXp = 32,
		Costs = table.freeze({
			HeavyAlloyBarrel_T2 = 1,
			SalvagedPowder_T1 = 2,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_Suppressor = table.freeze({
		Id = "Craft_Suppressor",
		DisplayName = "Improvised Suppressor",
		Category = "gadgets",
		RoleTag = "12 Quiet Shots (90/135m -> 28m noise)",
		Summary = "Baffled bio-membrane muzzle suppressor for BlockPistol and BlockSMG. Burns out after 12 shots.",
		OutputLabel = "12/12 Suppressed Shots",
		OutputKind = "GrantSuppressor",
		PermanentHoldForge = false,
		GrantCount = 12,
		ArtisanXp = 28,
		Costs = table.freeze({
			ScrapReceiver_T1 = 1,
			VocalSac_T1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_AcidVial = table.freeze({
		Id = "Craft_AcidVial",
		DisplayName = "Acid Vial Bomb (+1)",
		Category = "gadgets",
		RoleTag = "Throwable [4] Armor Softener (Cap 2)",
		Summary = "Leaves a toxic pool for 8 seconds that burns anyone inside, strips armor and boosts melee Tear.",
		OutputLabel = "+1 Acid Vial [4]",
		OutputKind = "GrantThrowable",
		PermanentHoldForge = false,
		ThrowableKind = "AcidVial",
		GrantCount = 1,
		ArtisanXp = 26,
		Costs = table.freeze({
			AcidGland_T1 = 1,
			SalvagedPowder_T1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_ShockBomb = table.freeze({
		Id = "Craft_ShockBomb",
		DisplayName = "Stormburst Bomb (+1)",
		Category = "gadgets",
		RoleTag = "Throwable [G] EMP Blast (Cap 2)",
		Summary = "Electromagnetic burst that hurls and ragdolls people and staggers monsters.",
		OutputLabel = "+1 Stormburst Bomb",
		OutputKind = "GrantThrowable",
		PermanentHoldForge = false,
		ThrowableKind = "ShockBomb",
		GrantCount = 1,
		ArtisanXp = 32,
		Costs = table.freeze({
			VocalSac_T1 = 1,
			SalvagedPowder_T1 = 2,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_DecoyCan = table.freeze({
		Id = "Craft_DecoyCan",
		DisplayName = "Acoustic Decoy Can (+2)",
		Category = "gadgets",
		RoleTag = "Throwable [4] Sound Lure (Cap 3)",
		Summary = "Weighted tin rattle that pulls patrolling monsters toward its landing point without revealing you.",
		OutputLabel = "+2 Decoy Cans [4]",
		OutputKind = "GrantThrowable",
		PermanentHoldForge = false,
		ThrowableKind = "DecoyCan",
		GrantCount = 2,
		ArtisanXp = 14,
		Costs = table.freeze({
			ScrapReceiver_T1 = 1,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_FieldMedkit = table.freeze({
		Id = "Craft_FieldMedkit",
		DisplayName = "Field Medkit (+1)",
		Category = "gadgets",
		RoleTag = "Full Trauma Kit [J] (Cap 4)",
		Summary = "Restores Vitality and treats every intact limb. Never handed out free at Shelter stations.",
		OutputLabel = "+1 Field Medkit",
		OutputKind = "GrantMedkit",
		PermanentHoldForge = false,
		GrantCount = 1,
		ArtisanXp = 26,
		Costs = table.freeze({
			StalkerSinew_T1 = 1,
			AcidGland_T1 = 1,
		}),
	}) :: WorkbenchRecipeDef,
})

WorkbenchConfig.DropTablesByRing = table.freeze({
	[1] = table.freeze({
		{ MaterialId = "ScrapReceiver_T1", Weight = 42, MinQty = 1, MaxQty = 2 },
		{ MaterialId = "SalvagedPowder_T1", Weight = 32, MinQty = 1, MaxQty = 2 },
		{ MaterialId = "TemperedSpring_T1", Weight = 20, MinQty = 1, MaxQty = 1 },
		{ MaterialId = "VocalSac_T1", Weight = 6, MinQty = 1, MaxQty = 1 },
	}) :: { SalvageDropEntry },
	[2] = table.freeze({
		{ MaterialId = "ScrapReceiver_T1", Weight = 28, MinQty = 1, MaxQty = 2 },
		{ MaterialId = "TemperedSpring_T1", Weight = 28, MinQty = 1, MaxQty = 2 },
		{ MaterialId = "SalvagedPowder_T1", Weight = 24, MinQty = 1, MaxQty = 2 },
		{ MaterialId = "VocalSac_T1", Weight = 12, MinQty = 1, MaxQty = 1 },
		{ MaterialId = "HeavyAlloyBarrel_T2", Weight = 8, MinQty = 1, MaxQty = 1 },
	}) :: { SalvageDropEntry },
	[3] = table.freeze({
		{ MaterialId = "HeavyAlloyBarrel_T2", Weight = 34, MinQty = 1, MaxQty = 2 },
		{ MaterialId = "TemperedSpring_T1", Weight = 26, MinQty = 1, MaxQty = 2 },
		{ MaterialId = "SalvagedPowder_T1", Weight = 24, MinQty = 2, MaxQty = 3 },
		{ MaterialId = "VocalSac_T1", Weight = 16, MinQty = 1, MaxQty = 2 },
	}) :: { SalvageDropEntry },
})

WorkbenchConfig.MaxWeaponUpgradeTier = 3

WorkbenchConfig.WeaponUpgradeTiers = table.freeze({
	[1] = table.freeze({
		Tier = 1,
		Title = "Tier I: Field Tuned",
		Summary = "+12% Damage, +15% Tear, +10 Pierce, +8% Handling Speed",
		DamageMult = 1.12,
		TearMult = 1.15,
		ArmorPierceBonus = 10,
		SpeedMult = 1.08,
		ArtisanXp = 25,
		Costs = table.freeze({
			ScrapReceiver_T1 = 2,
			StalkerSinew_T1 = 1,
		}),
	}) :: WeaponUpgradeTierDef,
	[2] = table.freeze({
		Tier = 2,
		Title = "Tier II: Bio-Etched",
		Summary = "+24% Damage, +32% Tear, +22 Pierce, +16% Handling Speed",
		DamageMult = 1.24,
		TearMult = 1.32,
		ArmorPierceBonus = 22,
		SpeedMult = 1.16,
		ArtisanXp = 45,
		Costs = table.freeze({
			TemperedSpring_T1 = 2,
			AcidGland_T1 = 2,
			StalkerTendon_T1 = 1,
		}),
	}) :: WeaponUpgradeTierDef,
	[3] = table.freeze({
		Tier = 3,
		Title = "Tier III: Gore-Forged",
		Summary = "+38% Damage, +55% Tear, +36 Pierce, +25% Handling Speed",
		DamageMult = 1.38,
		TearMult = 1.55,
		ArmorPierceBonus = 36,
		SpeedMult = 1.25,
		ArtisanXp = 80,
		Costs = table.freeze({
			HeavyAlloyBarrel_T2 = 1,
			BehemothHornPlate_T2 = 1,
			BehemothCoreShard_T2 = 1,
		}),
	}) :: WeaponUpgradeTierDef,
})

WorkbenchConfig.WeaponModsOrder = table.freeze({
	-- Firearm Muzzle
	"Silencer",
	"Compensator",
	"ApexSuppressor",
	-- Firearm Optic / Rail
	"TacticalScope",
	"ThermalOptic",
	"ExtendedMag",
	-- Melee Edge / Head
	"SerratedEdge",
	"WeightedPommel",
	-- Melee Grip / Hilt
	"KineticGrip",
	"ServoHilt",
	-- Skill Cores [V]
	"SolarCore",
	"PyroCore",
	"StormCore",
	"AstralCore",
	"ImpactCore",
})

WorkbenchConfig.WeaponMods = table.freeze({
	Silencer = table.freeze({
		Id = "Silencer",
		Slot = "Muzzle",
		AppliesTo = "Firearm",
		DisplayName = "Tactical Silencer",
		Summary = "Permanent -65% gunshot noise radius and damped muzzle flash.",
		DamageAdd = 0,
		TearAdd = 0,
		NoiseDelta = -120,
		RecoilMultDelta = -0.05,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "ModularRailworks",
		ArtisanXp = 36,
		Costs = table.freeze({
			RefinedBioPolymer_R2 = 1,
			VocalSac_T1 = 1,
		}),
	}) :: WeaponModDef,
	Compensator = table.freeze({
		Id = "Compensator",
		Slot = "Muzzle",
		AppliesTo = "Firearm",
		DisplayName = "Heavy Brake Compensator",
		Summary = "+4 Damage, +6 Armor Tear, and -22% gun recoil.",
		DamageAdd = 4,
		TearAdd = 6,
		NoiseDelta = 20,
		RecoilMultDelta = -0.22,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "ModularRailworks",
		ArtisanXp = 42,
		Costs = table.freeze({
			ScrapReceiver_T1 = 2,
			RefinedBioPolymer_R2 = 1,
		}),
	}) :: WeaponModDef,
	ApexSuppressor = table.freeze({
		Id = "ApexSuppressor",
		Slot = "Muzzle",
		AppliesTo = "Firearm",
		DisplayName = "Bio-Baffle Apex Silencer",
		Summary = "Permanent -175m gunshot noise, +3 Damage, +8 Armor Tear.",
		DamageAdd = 3,
		TearAdd = 8,
		NoiseDelta = -175,
		RecoilMultDelta = -0.10,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "ModularRailworks",
		ArtisanXp = 65,
		Costs = table.freeze({
			RefinedBioPolymer_R2 = 2,
			StabilizedReactorCell_R2 = 1,
		}),
	}) :: WeaponModDef,
	TacticalScope = table.freeze({
		Id = "TacticalScope",
		Slot = "Optic",
		AppliesTo = "Firearm",
		DisplayName = "2.5x Tactical Scope",
		Summary = "+6 Weakpoint Damage, +2 Armor Tear, and -15% ADS recoil.",
		DamageAdd = 6,
		TearAdd = 2,
		NoiseDelta = 0,
		RecoilMultDelta = -0.15,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "ModularRailworks",
		ArtisanXp = 40,
		Costs = table.freeze({
			TemperedSpring_T1 = 2,
			RefinedBioPolymer_R2 = 1,
		}),
	}) :: WeaponModDef,
	ThermalOptic = table.freeze({
		Id = "ThermalOptic",
		Slot = "Optic",
		AppliesTo = "Firearm",
		DisplayName = "Thermal Optic",
		Summary = "+10 Damage, +4 Armor Tear, and steady core tracking.",
		DamageAdd = 10,
		TearAdd = 4,
		NoiseDelta = 0,
		RecoilMultDelta = -0.12,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "CoreChambering",
		ArtisanXp = 64,
		Costs = table.freeze({
			StabilizedReactorCell_R2 = 2,
		}),
	}) :: WeaponModDef,
	ExtendedMag = table.freeze({
		Id = "ExtendedMag",
		Slot = "Optic",
		AppliesTo = "Firearm",
		DisplayName = "Extended Drum Mag",
		Summary = "+35% magazine capacity and +2 Damage per round.",
		DamageAdd = 2,
		TearAdd = 0,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0.35,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "ModularRailworks",
		ArtisanXp = 44,
		Costs = table.freeze({
			ScrapReceiver_T1 = 2,
			RefinedBioPolymer_R2 = 1,
		}),
	}) :: WeaponModDef,
	SerratedEdge = table.freeze({
		Id = "SerratedEdge",
		Slot = "Muzzle",
		AppliesTo = "Melee",
		DisplayName = "Serrated Monofilament Edge",
		Summary = "+4 Damage and +10 Armor Tear on melee swings.",
		DamageAdd = 4,
		TearAdd = 10,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "ModularRailworks",
		ArtisanXp = 40,
		Costs = table.freeze({
			RefinedBioPolymer_R2 = 1,
			HoundChitinPlate_T1 = 2,
		}),
	}) :: WeaponModDef,
	WeightedPommel = table.freeze({
		Id = "WeightedPommel",
		Slot = "Muzzle",
		AppliesTo = "Melee",
		DisplayName = "Slag Weighted Head",
		Summary = "+8 Damage and +14 Armor Tear for heavy posture breaks.",
		DamageAdd = 8,
		TearAdd = 14,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "ModularRailworks",
		ArtisanXp = 62,
		Costs = table.freeze({
			VolcanicAlloyIngot_R3 = 1,
		}),
	}) :: WeaponModDef,
	KineticGrip = table.freeze({
		Id = "KineticGrip",
		Slot = "Optic",
		AppliesTo = "Melee",
		DisplayName = "Kinetic Dampener Grip",
		Summary = "+3 Damage, +2 Tear, and +8 Stamina refunded on clean hits.",
		DamageAdd = 3,
		TearAdd = 2,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = -0.06,
		StaminaRefundOnHit = 8,
		RequiredPerkId = "ModularRailworks",
		ArtisanXp = 38,
		Costs = table.freeze({
			RefinedBioPolymer_R2 = 1,
			StalkerTendon_T1 = 2,
		}),
	}) :: WeaponModDef,
	ServoHilt = table.freeze({
		Id = "ServoHilt",
		Slot = "Optic",
		AppliesTo = "Melee",
		DisplayName = "Hydraulic Servo Hilt",
		Summary = "+8 Heavy Damage, +6 Armor Tear, and -10% Skill [V] cooldown.",
		DamageAdd = 8,
		TearAdd = 6,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = -0.10,
		StaminaRefundOnHit = 6,
		RequiredPerkId = "CoreChambering",
		ArtisanXp = 58,
		Costs = table.freeze({
			RefinedBioPolymer_R2 = 1,
			StabilizedReactorCell_R2 = 1,
		}),
	}) :: WeaponModDef,
	SolarCore = table.freeze({
		Id = "SolarCore",
		Slot = "Core",
		AppliesTo = "All",
		DisplayName = "Solar Core",
		Summary = "Skill [V] channels Solar heat: +6 Damage, +8 Armor Tear.",
		ElementTag = "SOLAR",
		ElementColor = Color3.fromRGB(246, 116, 32),
		DamageAdd = 6,
		TearAdd = 8,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = -0.05,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "CoreChambering",
		ArtisanXp = 65,
		Costs = table.freeze({
			StabilizedReactorCell_R2 = 1,
			StalkerCore_T1 = 1,
		}),
	}) :: WeaponModDef,
	PyroCore = table.freeze({
		Id = "PyroCore",
		Slot = "Core",
		AppliesTo = "All",
		DisplayName = "Pyro Core",
		Summary = "Skill [V] ignites volcanic blasts: +10 Damage, +12 Armor Tear.",
		ElementTag = "PYRO",
		ElementColor = Color3.fromRGB(255, 68, 34),
		DamageAdd = 10,
		TearAdd = 12,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "CoreChambering",
		ArtisanXp = 85,
		Costs = table.freeze({
			VolcanicAlloyIngot_R3 = 1,
			StabilizedReactorCell_R2 = 1,
		}),
	}) :: WeaponModDef,
	StormCore = table.freeze({
		Id = "StormCore",
		Slot = "Core",
		AppliesTo = "All",
		DisplayName = "Storm Core",
		Summary = "Skill [V] overclocks arc lightning: -20% cooldown, +5 Damage, +6 Tear.",
		ElementTag = "STORM",
		ElementColor = Color3.fromRGB(86, 212, 255),
		DamageAdd = 5,
		TearAdd = 6,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = -0.20,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "CoreChambering",
		ArtisanXp = 65,
		Costs = table.freeze({
			StabilizedReactorCell_R2 = 1,
			CrawlerBileGland_T2 = 1,
		}),
	}) :: WeaponModDef,
	AstralCore = table.freeze({
		Id = "AstralCore",
		Slot = "Core",
		AppliesTo = "All",
		DisplayName = "Astral Core",
		Summary = "Skill [V] restores +25 Stamina on hit, +4 Damage, -10% cooldown.",
		ElementTag = "ASTRAL",
		ElementColor = Color3.fromRGB(176, 124, 255),
		DamageAdd = 4,
		TearAdd = 5,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = -0.10,
		StaminaRefundOnHit = 25,
		RequiredPerkId = "CoreChambering",
		ArtisanXp = 75,
		Costs = table.freeze({
			StabilizedReactorCell_R2 = 2,
		}),
	}) :: WeaponModDef,
	ImpactCore = table.freeze({
		Id = "ImpactCore",
		Slot = "Core",
		AppliesTo = "All",
		DisplayName = "Impact Core",
		Summary = "Reinforces kinetic shock: +7 Damage and +15 Armor Tear on strikes.",
		ElementTag = "IMPACT",
		ElementColor = Color3.fromRGB(56, 228, 164),
		DamageAdd = 7,
		TearAdd = 15,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = -0.05,
		StaminaRefundOnHit = 0,
		RequiredPerkId = "CoreChambering",
		ArtisanXp = 65,
		Costs = table.freeze({
			RefinedBioPolymer_R2 = 2,
			StabilizedReactorCell_R2 = 1,
		}),
	}) :: WeaponModDef,
})

function WorkbenchConfig.GetWeaponMod(modId: string): WeaponModDef?
	return (WorkbenchConfig.WeaponMods :: { [string]: WeaponModDef })[modId]
end

export type EvaluatedModBonuses = {
	DamageAdd: number,
	TearAdd: number,
	NoiseDelta: number,
	RecoilMultDelta: number,
	MagCapBonusPct: number,
	CooldownMultDelta: number,
	StaminaRefundOnHit: number,
	CoreElementTag: string?,
}

function WorkbenchConfig.EvaluateToolModBonuses(tool: Instance?): EvaluatedModBonuses
	local out: EvaluatedModBonuses = {
		DamageAdd = 0,
		TearAdd = 0,
		NoiseDelta = 0,
		RecoilMultDelta = 0,
		MagCapBonusPct = 0,
		CooldownMultDelta = 0,
		StaminaRefundOnHit = 0,
		CoreElementTag = nil,
	}
	if not tool then
		return out
	end
	for _, attrName in { "WeaponMod_Muzzle", "WeaponMod_Optic", "WeaponMod_Core" } do
		local raw = tool:GetAttribute(attrName)
		if typeof(raw) == "string" and raw ~= "" then
			local def = WorkbenchConfig.GetWeaponMod(raw)
			if def then
				out.DamageAdd += def.DamageAdd
				out.TearAdd += def.TearAdd
				out.NoiseDelta += def.NoiseDelta
				out.RecoilMultDelta += def.RecoilMultDelta
				out.MagCapBonusPct += def.MagCapBonusPct
				out.CooldownMultDelta += def.CooldownMultDelta
				out.StaminaRefundOnHit += def.StaminaRefundOnHit
				if def.Slot == "Core" and def.ElementTag then
					out.CoreElementTag = def.ElementTag
				end
			end
		end
	end
	return out
end

function WorkbenchConfig.GetWeaponUpgradeTier(tier: number): WeaponUpgradeTierDef?
	return (WorkbenchConfig.WeaponUpgradeTiers :: { [number]: WeaponUpgradeTierDef })[tier]
end

WorkbenchConfig.CalibrationGoldCost = 60

WorkbenchConfig.WeaponCalibrationsOrder = table.freeze({
	"Standard",
	"Lightweight",
	"ArmorCracker",
	"Stabilized",
	"Overcharged",
}) :: { WeaponCalibrationId }

WorkbenchConfig.WeaponCalibrations = table.freeze({
	Standard = table.freeze({
		Id = "Standard",
		DisplayName = "Standard Factory",
		RoleTag = "Balanced",
		ProsLabel = "Factory baseline balance",
		ConsLabel = "No trade-off penalty",
		DamageMult = 1.0,
		TearMult = 1.0,
		ArmorPierceBonus = 0,
		SpeedMult = 1.0,
		RecoilMultDelta = 0.0,
		StaminaCostMult = 1.0,
		WeakpointMult = 1.0,
		PostureBreakMult = 1.0,
		MagCapMult = 1.0,
		SkillPotencyMult = 1.0,
		SkillCooldownMultDelta = 0.0,
		GoldCost = 0,
		ArtisanXp = 0,
		Costs = table.freeze({}),
	}) :: WeaponCalibrationDef,
	Lightweight = table.freeze({
		Id = "Lightweight",
		DisplayName = "Lightweight Frame",
		RoleTag = "Skirmisher",
		ProsLabel = "+18% Speed, -15% Recoil & Stamina",
		ConsLabel = "-10% Base Damage",
		DamageMult = 0.90,
		TearMult = 1.0,
		ArmorPierceBonus = 0,
		SpeedMult = 1.18,
		RecoilMultDelta = -0.15,
		StaminaCostMult = 0.85,
		WeakpointMult = 1.0,
		PostureBreakMult = 1.0,
		MagCapMult = 1.0,
		SkillPotencyMult = 1.0,
		SkillCooldownMultDelta = 0.0,
		GoldCost = 60,
		ArtisanXp = 20,
		Costs = table.freeze({
			TemperedSpring_T1 = 1,
			StalkerSinew_T1 = 1,
		}),
	}) :: WeaponCalibrationDef,
	ArmorCracker = table.freeze({
		Id = "ArmorCracker",
		DisplayName = "Armor-Cracker",
		RoleTag = "Breaker",
		ProsLabel = "+28% Armor Tear, +15 Armor Pierce",
		ConsLabel = "-12% Speed, +15% Recoil & Stamina",
		DamageMult = 1.0,
		TearMult = 1.28,
		ArmorPierceBonus = 15,
		SpeedMult = 0.88,
		RecoilMultDelta = 0.15,
		StaminaCostMult = 1.15,
		WeakpointMult = 1.0,
		PostureBreakMult = 1.10,
		MagCapMult = 1.0,
		SkillPotencyMult = 1.0,
		SkillCooldownMultDelta = 0.0,
		GoldCost = 60,
		ArtisanXp = 22,
		Costs = table.freeze({
			ScrapReceiver_T1 = 2,
			AcidGland_T1 = 1,
		}),
	}) :: WeaponCalibrationDef,
	Stabilized = table.freeze({
		Id = "Stabilized",
		DisplayName = "Stabilized Precision",
		RoleTag = "Marksman / Duelist",
		ProsLabel = "-28% Recoil, +18% Weakpoint, +20% Posture",
		ConsLabel = "-12% Mag Cap, -8% Body Damage",
		DamageMult = 0.92,
		TearMult = 1.0,
		ArmorPierceBonus = 6,
		SpeedMult = 1.0,
		RecoilMultDelta = -0.28,
		StaminaCostMult = 1.0,
		WeakpointMult = 1.18,
		PostureBreakMult = 1.20,
		MagCapMult = 0.88,
		SkillPotencyMult = 1.0,
		SkillCooldownMultDelta = 0.0,
		GoldCost = 60,
		ArtisanXp = 22,
		Costs = table.freeze({
			ScrapReceiver_T1 = 1,
			TemperedSpring_T1 = 2,
		}),
	}) :: WeaponCalibrationDef,
	Overcharged = table.freeze({
		Id = "Overcharged",
		DisplayName = "Overcharged Conduit",
		RoleTag = "Resonator",
		ProsLabel = "+25% Skill [V] Potency, -15% Skill CD",
		ConsLabel = "-10% Base Damage, +18% Stamina Cost",
		DamageMult = 0.90,
		TearMult = 1.0,
		ArmorPierceBonus = 0,
		SpeedMult = 1.0,
		RecoilMultDelta = 0.0,
		StaminaCostMult = 1.18,
		WeakpointMult = 1.0,
		PostureBreakMult = 1.0,
		MagCapMult = 1.0,
		SkillPotencyMult = 1.25,
		SkillCooldownMultDelta = -0.15,
		GoldCost = 60,
		ArtisanXp = 25,
		Costs = table.freeze({
			SalvagedPowder_T1 = 2,
			TemperedSpring_T1 = 1,
		}),
	}) :: WeaponCalibrationDef,
})

function WorkbenchConfig.GetWeaponCalibration(calId: string?): WeaponCalibrationDef
	if typeof(calId) == "string" then
		local found = (WorkbenchConfig.WeaponCalibrations :: { [string]: WeaponCalibrationDef })[calId]
		if found then
			return found
		end
	end
	return WorkbenchConfig.WeaponCalibrations.Standard
end

function WorkbenchConfig.IsValidCalibration(calId: unknown): boolean
	return typeof(calId) == "string" and (WorkbenchConfig.WeaponCalibrations :: { [string]: WeaponCalibrationDef })[calId] ~= nil
end

function WorkbenchConfig.EvaluateToolCalibration(tool: Instance?): WeaponCalibrationDef
	if not tool then
		return WorkbenchConfig.WeaponCalibrations.Standard
	end
	local raw = tool:GetAttribute("WeaponCalibration")
	return WorkbenchConfig.GetWeaponCalibration(if typeof(raw) == "string" then raw else nil)
end

function WorkbenchConfig.GetRecipe(recipeId: string): WorkbenchRecipeDef?
	return (WorkbenchConfig.Recipes :: { [string]: WorkbenchRecipeDef })[recipeId]
end

return table.freeze(WorkbenchConfig)
