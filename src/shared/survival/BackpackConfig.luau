--!strict

local SurvivalTypes = require(script.Parent:WaitForChild("SurvivalTypes"))

type ArmorSlotId = SurvivalTypes.ArmorSlotId

export type WeaponCatalogEntry = {
	WeaponId: string,
	DisplayName: string,
	ShortCode: string,
	RoleTag: string,
	IsMelee: boolean,
	StarterOwned: boolean,
	AmmoType: string?,
	DamageLabel: number,
	TearLabel: number,
	RangeLabel: string,
}

export type LootMaterialDef = {
	MaterialId: string,
	DisplayName: string,
	Tier: number,
	SellGold: number,
	Description: string,
	OriginKind: ("City" | "Bio")?,
	OriginHint: string?,
}

export type ArmorItemDef = {
	Id: string,
	Slot: ArmorSlotId,
	DisplayName: string,
	Tier: number,
	MitigationPct: number,
	BonusSummary: string,
	StarterOwned: boolean,
	CraftMaterialId: string?,
	CraftMaterialCount: number?,
}

export type BagItemKind = "Weapon" | "Medical" | "Throwable" | "Material"

export type BagConsumable = {
	Id: string,
	Kind: BagItemKind,
	Attribute: string,
}

export type BagStack = {
	Id: string,
	Kind: BagItemKind,
	Count: number,
}

local BackpackConfig = {}

BackpackConfig.MaxHotbarSlots = 5

-- One shared bag: spare weapons, medical items, throwables and loose materials.
-- Hotbar weapons, worn armor and ammo use no slot.
BackpackConfig.BagSlots = 20
BackpackConfig.MaterialStackSize = 5
BackpackConfig.LoudBagSlots = 15
BackpackConfig.BagUsedAttribute = "SurvivalBagUsedSlots"
BackpackConfig.BagCapacityAttribute = "SurvivalBagSlotCapacity"

-- Each of these fits in one slot, because its own carry limit is smaller than a full stack
BackpackConfig.BagConsumables = table.freeze({
	{ Id = "Bandage", Kind = "Medical", Attribute = "MedicalBandageCount" },
	{ Id = "Splint", Kind = "Medical", Attribute = "MedicalSplintCount" },
	{ Id = "FieldMedkit", Kind = "Medical", Attribute = "MedicalMedkitCount" },
	{ Id = "DecoyCan", Kind = "Throwable", Attribute = "SurvivalDecoyCanCount" },
	{ Id = "AcidVial", Kind = "Throwable", Attribute = "SurvivalAcidVialCount" },
	{ Id = "ShockBomb", Kind = "Throwable", Attribute = "ThrowableShockCount" },
}) :: { BagConsumable }

-- Desperate survivor starter loadout: Cleaver + 1 loaded .45 Pistol (12 in mag, 0 reserve); other guns unlock via crafting
BackpackConfig.DefaultHotbar = table.freeze({
	"ScrapCleaverBlade",
	"BlockPistol",
})

BackpackConfig.DefaultReserveWeapons = table.freeze({}) :: { string }

BackpackConfig.AmmoTypesOrder = table.freeze({
	"Light",
	"Shell",
	"Heavy",
	"AntiMateriel",
})

BackpackConfig.AmmoCaps = table.freeze({
	Light = 48,
	Shell = 16,
	Heavy = 15,
	AntiMateriel = 10,
})

BackpackConfig.StarterAmmoReserve = table.freeze({
	Light = 0,
	Shell = 0,
	Heavy = 0,
	AntiMateriel = 0,
})

BackpackConfig.AmmoDisplayNames = table.freeze({
	Light = "LIGHT (.45/9MM)",
	Shell = "12GA SHELLS",
	Heavy = "HEAVY (.308)",
	AntiMateriel = ".50 BMG",
})

-- Anti-softlock Safe Shelter emergency ration granted ONLY when total mag + reserve rounds across all weapons == 0
BackpackConfig.ShelterEmergencyLightAmmo = 6

BackpackConfig.ArmorSlotOrder = table.freeze({
	"Head",
	"Chest",
	"Arms",
	"Legs",
}) :: { ArmorSlotId }

BackpackConfig.ArmorSlotLabels = table.freeze({
	Head = "HEADGEAR",
	Chest = "CHEST RIG",
	Arms = "GAUNTLETS",
	Legs = "GREAVES",
})

BackpackConfig.Weapons = table.freeze({
	ScrapCleaverBlade = table.freeze({
		WeaponId = "ScrapCleaverBlade",
		DisplayName = "SCRAP CLEAVER",
		ShortCode = "CLV",
		RoleTag = "HEAVY BLADE",
		IsMelee = true,
		StarterOwned = true,
		DamageLabel = 15,
		TearLabel = 20,
		RangeLabel = "7.5m",
	}) :: WeaponCatalogEntry,
	TacticalHatchet = table.freeze({
		WeaponId = "TacticalHatchet",
		DisplayName = "TACTICAL HATCHET",
		ShortCode = "HTC",
		RoleTag = "FAST BLADE",
		IsMelee = true,
		StarterOwned = false,
		DamageLabel = 14,
		TearLabel = 24,
		RangeLabel = "6.6m",
	}) :: WeaponCatalogEntry,
	TacticalCombatKnife = table.freeze({
		WeaponId = "TacticalCombatKnife",
		DisplayName = "TACTICAL COMBAT KNIFE",
		ShortCode = "KNF",
		RoleTag = "ULTRA-FAST BLADE",
		IsMelee = true,
		StarterOwned = false,
		DamageLabel = 11,
		TearLabel = 16,
		RangeLabel = "5.6m",
	}) :: WeaponCatalogEntry,
	ScrapGreatHammer = table.freeze({
		WeaponId = "ScrapGreatHammer",
		DisplayName = "SCRAP GREAT HAMMER",
		ShortCode = "GHM",
		RoleTag = "HEAVY ARMOR BREAKER",
		IsMelee = true,
		StarterOwned = false,
		DamageLabel = 24,
		TearLabel = 38,
		RangeLabel = "8.4m",
	}) :: WeaponCatalogEntry,
	BlockSMG = table.freeze({
		WeaponId = "BlockSMG",
		DisplayName = "SMG-9 TACTICAL",
		ShortCode = "SMG",
		RoleTag = "AUTO 9MM",
		IsMelee = false,
		StarterOwned = false,
		AmmoType = "Light",
		DamageLabel = 15,
		TearLabel = 8,
		RangeLabel = "38m",
	}) :: WeaponCatalogEntry,
	BlockShotgun = table.freeze({
		WeaponId = "BlockShotgun",
		DisplayName = "BREACH SHOTGUN",
		ShortCode = "SHT",
		RoleTag = "12G BUCK x6",
		IsMelee = false,
		StarterOwned = false,
		AmmoType = "Shell",
		DamageLabel = 66,
		TearLabel = 35,
		RangeLabel = "32m",
	}) :: WeaponCatalogEntry,
	BlockPistol = table.freeze({
		WeaponId = "BlockPistol",
		DisplayName = "PISTOL .45 ACP",
		ShortCode = "PST",
		RoleTag = "SEMI .45",
		IsMelee = false,
		StarterOwned = true,
		AmmoType = "Light",
		DamageLabel = 25,
		TearLabel = 12,
		RangeLabel = "45m",
	}) :: WeaponCatalogEntry,
	FrontierRifle = table.freeze({
		WeaponId = "FrontierRifle",
		DisplayName = "FRONTIER RIFLE",
		ShortCode = "RFL",
		RoleTag = "MARKSMAN .308",
		IsMelee = false,
		StarterOwned = false,
		AmmoType = "Heavy",
		DamageLabel = 48,
		TearLabel = 28,
		RangeLabel = "95m",
	}) :: WeaponCatalogEntry,
	HeavySniper = table.freeze({
		WeaponId = "HeavySniper",
		DisplayName = "APEX .50 BMG",
		ShortCode = "SNP",
		RoleTag = "ANTI-MATERIEL .50",
		IsMelee = false,
		StarterOwned = false,
		AmmoType = "AntiMateriel",
		DamageLabel = 110,
		TearLabel = 98,
		RangeLabel = "215m",
	}) :: WeaponCatalogEntry,
	Greatsword = table.freeze({
		WeaponId = "Greatsword",
		DisplayName = "SOLARIS BLADE",
		ShortCode = "SLR",
		RoleTag = "GREATSWORD - SOLAR",
		IsMelee = true,
		StarterOwned = false,
		DamageLabel = 29,
		TearLabel = 34,
		RangeLabel = "6.8m",
	}) :: WeaponCatalogEntry,
	Warhammer = table.freeze({
		WeaponId = "Warhammer",
		DisplayName = "FORGEBREAKER",
		ShortCode = "FRG",
		RoleTag = "WARHAMMER - PYRO",
		IsMelee = true,
		StarterOwned = false,
		DamageLabel = 39,
		TearLabel = 45,
		RangeLabel = "6.0m",
	}) :: WeaponCatalogEntry,
	Halberd = table.freeze({
		WeaponId = "Halberd",
		DisplayName = "TEMPEST LANCE",
		ShortCode = "TMP",
		RoleTag = "HALBERD - STORM",
		IsMelee = true,
		StarterOwned = false,
		DamageLabel = 27,
		TearLabel = 31,
		RangeLabel = "8.4m",
	}) :: WeaponCatalogEntry,
	TwinKatanas = table.freeze({
		WeaponId = "TwinKatanas",
		DisplayName = "OVERRIDE TWINS",
		ShortCode = "OVR",
		RoleTag = "DUAL BLADE - ASTRAL",
		IsMelee = true,
		StarterOwned = false,
		DamageLabel = 23,
		TearLabel = 26,
		RangeLabel = "5.4m",
	}) :: WeaponCatalogEntry,
})

BackpackConfig.MaterialsOrder = table.freeze({
	"ScrapReceiver_T1",
	"TemperedSpring_T1",
	"SalvagedPowder_T1",
	"HeavyAlloyBarrel_T2",
	"VocalSac_T1",
	"HoundChitinPlate_T1",
	"AcidGland_T1",
	"StalkerSinew_T1",
	"StalkerTendon_T1",
	"StalkerCore_T1",
	"BehemothCarapace_T2",
	"BehemothHornPlate_T2",
	"AcidGland_T2",
	"CrawlerBileGland_T2",
	"BehemothTendon_T2",
	"BehemothCoreShard_T2",
	"BehemothReactor_T2",
	"VolcanicSlagBarrel_T3",
	"ApexFurnaceCore_T3",
	"DistilledBioResin_R1",
	"MoltenScrapAlloy_R2",
	"RefinedBioPolymer_R2",
	"MoldedWeaponBlank_R2",
	"StabilizedReactorCell_R2",
	"VolcanicAlloyIngot_R3",
})

BackpackConfig.Materials = table.freeze({
	ScrapReceiver_T1 = table.freeze({
		MaterialId = "ScrapReceiver_T1",
		DisplayName = "Scrap Receiver & Parts",
		Tier = 1,
		SellGold = 22,
		Description = "Milled steel receiver housing and pins scavenged from scattered scrap metal piles.",
		OriginKind = "City",
		OriginHint = "Search scattered Scrap Metal Piles across Ring 1 & Ring 2 (outside Safe Shelter, rivers, and Volcanic Ground Zero).",
	}) :: LootMaterialDef,
	TemperedSpring_T1 = table.freeze({
		MaterialId = "TemperedSpring_T1",
		DisplayName = "Tempered Spring Set",
		Tier = 1,
		SellGold = 26,
		Description = "High-tension recoil springs and firing pins recovered from messy scrap metal piles.",
		OriginKind = "City",
		OriginHint = "Search scattered Scrap Metal Piles across Ring 1 & Ring 2 (streets, ruins, and roadside wreckage).",
	}) :: LootMaterialDef,
	SalvagedPowder_T1 = table.freeze({
		MaterialId = "SalvagedPowder_T1",
		DisplayName = "Salvaged Propellant",
		Tier = 1,
		SellGold = 24,
		Description = "Dry nitrocellulose propellant canister scavenged from scattered scrap piles for pressing ammo and acid charges.",
		OriginKind = "City",
		OriginHint = "Search scattered Scrap Metal Piles in Ring 1 & Ring 2 (never spawns underwater, in Volcanic zones, or Safe Shelter).",
	}) :: LootMaterialDef,
	HeavyAlloyBarrel_T2 = table.freeze({
		MaterialId = "HeavyAlloyBarrel_T2",
		DisplayName = "Heavy .50 Barrel Blank",
		Tier = 2,
		SellGold = 64,
		Description = "Thick fluted alloy barrel tube scavenged from high-tier scrap piles in Ring 2 outskirts.",
		OriginKind = "City",
		OriginHint = "Rare drop from scattered Scrap Metal Piles in Ring 2 (Villages, Highway, and Smuggler Gorge dry ground).",
	}) :: LootMaterialDef,
	VocalSac_T1 = table.freeze({
		MaterialId = "VocalSac_T1",
		DisplayName = "Acoustic Baffle Sac",
		Tier = 1,
		SellGold = 30,
		Description = "chambered resonant membrane that absorbs supersonic muzzle blast inside improvised suppressors.",
		OriginKind = "Bio",
		OriginHint = "Melee Clean Tear on Mutant Vocal/Elemental Sac or Ring 2 Bio-Specimen Cache.",
	}) :: LootMaterialDef,
	HoundChitinPlate_T1 = table.freeze({
		MaterialId = "HoundChitinPlate_T1",
		DisplayName = "Hound Chitin Plate",
		Tier = 1,
		SellGold = 26,
		Description = "Dense flank armor plate torn from a Stalker Hound. Used for Breacher Shotgun & Tier-2 Chitin Armor.",
		OriginKind = "Bio",
		OriginHint = "Tear off Comp_LeftArmorPlate / Comp_RightArmorPlate on Stalker Hound (Ring 1).",
	}) :: LootMaterialDef,
	AcidGland_T1 = table.freeze({
		MaterialId = "AcidGland_T1",
		DisplayName = "Intact Acid Gland",
		Tier = 1,
		SellGold = 34,
		Description = "Corrosive gland salvaged via melee Clean Tear. Gunfire ruptures and ruins this organ.",
		OriginKind = "Bio",
		OriginHint = "Melee Clean Tear ONLY on Stalker Hound Comp_AcidSac (shooting detonates & ruins it).",
	}) :: LootMaterialDef,
	StalkerSinew_T1 = table.freeze({
		MaterialId = "StalkerSinew_T1",
		DisplayName = "Stalker Sinew",
		Tier = 1,
		SellGold = 24,
		Description = "Tensile muscle fiber carved from Stalker Hounds. Binds grips, hatchets, and trauma kits.",
		OriginKind = "Bio",
		OriginHint = "Carve dead Stalker Hound corpse [Hold E] in Ring 1 Perimeter.",
	}) :: LootMaterialDef,
	StalkerTendon_T1 = table.freeze({
		MaterialId = "StalkerTendon_T1",
		DisplayName = "Stalker Tendon",
		Tier = 1,
		SellGold = 20,
		Description = "Flexible hind tendon torn during combat. Stabilizes high-caliber rifle bedding.",
		OriginKind = "Bio",
		OriginHint = "Tear Comp_LeftLegTendon / Comp_RightLegTendon on Stalker Hound.",
	}) :: LootMaterialDef,
	StalkerCore_T1 = table.freeze({
		MaterialId = "StalkerCore_T1",
		DisplayName = "Spine Thermal Core",
		Tier = 1,
		SellGold = 42,
		Description = "Thermal spine core recovered from a Stalker Hound.",
		OriginKind = "Bio",
		OriginHint = "Rare drop from exposed Stalker Hound SpineCore.",
	}) :: LootMaterialDef,
	BehemothCarapace_T2 = table.freeze({
		MaterialId = "BehemothCarapace_T2",
		DisplayName = "Behemoth Carapace",
		Tier = 2,
		SellGold = 52,
		Description = "Heavy bastion armor plating torn from an Armored Behemoth.",
		OriginKind = "Bio",
		OriginHint = "Tear shoulder or dorsal ArmorPlate on Armored Behemoth (Ring 2).",
	}) :: LootMaterialDef,
	BehemothHornPlate_T2 = table.freeze({
		MaterialId = "BehemothHornPlate_T2",
		DisplayName = "Behemoth Horn Plate",
		Tier = 2,
		SellGold = 58,
		Description = "Reinforced skull horn plate from an Armored Behemoth.",
		OriginKind = "Bio",
		OriginHint = "Tear Comp_HeadPlate on Armored Behemoth (Ring 2).",
	}) :: LootMaterialDef,
	AcidGland_T2 = table.freeze({
		MaterialId = "AcidGland_T2",
		DisplayName = "Pressurized Acid Sac",
		Tier = 2,
		SellGold = 68,
		Description = "High-pressure dorsal acid sac from an Armored Behemoth.",
		OriginKind = "Bio",
		OriginHint = "Melee Clean Tear ONLY on Armored Behemoth Comp_AcidSac (gunfire ruins it).",
	}) :: LootMaterialDef,
	BehemothTendon_T2 = table.freeze({
		MaterialId = "BehemothTendon_T2",
		DisplayName = "Behemoth Heavy Tendon",
		Tier = 2,
		SellGold = 44,
		Description = "Thick rear tendon torn from an Armored Behemoth.",
		OriginKind = "Bio",
		OriginHint = "Tear hind LegTendon on Armored Behemoth (Ring 2).",
	}) :: LootMaterialDef,
	BehemothCoreShard_T2 = table.freeze({
		MaterialId = "BehemothCoreShard_T2",
		DisplayName = "Behemoth Core Shard",
		Tier = 2,
		SellGold = 85,
		Description = "Rare reactor shard carved from an Armored Behemoth. Crafts Heavy Sniper & Tier-2 Bastion Rig.",
		OriginKind = "Bio",
		OriginHint = "Carve dead Armored Behemoth corpse [Hold E] in Ring 2 Villages.",
	}) :: LootMaterialDef,
	BehemothReactor_T2 = table.freeze({
		MaterialId = "BehemothReactor_T2",
		DisplayName = "Behemoth Reactor Core",
		Tier = 2,
		SellGold = 95,
		Description = "Intact thermal reactor core from an Armored Behemoth.",
		OriginKind = "Bio",
		OriginHint = "High-tier reactor harvest from Armored Behemoth (Ring 2).",
	}) :: LootMaterialDef,
	CrawlerBileGland_T2 = table.freeze({
		MaterialId = "CrawlerBileGland_T2",
		DisplayName = "Crawler Bile Gland",
		Tier = 2,
		SellGold = 72,
		Description = "Corrosive river-sludge gland harvested from a Ciliwung Crawler via melee Clean Tear or corpse carve.",
		OriginKind = "Bio",
		OriginHint = "Melee Clean Tear on Ciliwung Crawler BileSac or Carve corpse [Hold E] along Ciliwung Gorge.",
	}) :: LootMaterialDef,
	VolcanicSlagBarrel_T3 = table.freeze({
		MaterialId = "VolcanicSlagBarrel_T3",
		DisplayName = "Volcanic Slag Barrel",
		Tier = 3,
		SellGold = 145,
		Description = "Superheated basalt-slag armor cylinder torn from Cinder Goliath shoulders. Forges Tier-3 Slag Breaker Helm.",
		OriginKind = "Bio",
		OriginHint = "Tear Comp_LeftArmorPlate / Comp_RightArmorPlate on Cinder Goliath (Ring 3 Ground Zero).",
	}) :: LootMaterialDef,
	ApexFurnaceCore_T3 = table.freeze({
		MaterialId = "ApexFurnaceCore_T3",
		DisplayName = "Apex Furnace Core",
		Tier = 3,
		SellGold = 195,
		Description = "Radiant volcanic reactor heart carved from a Cinder Goliath Apex Boss. Forges Tier-3 Goliath Furnace Rig.",
		OriginKind = "Bio",
		OriginHint = "Carve slain Cinder Goliath Apex Boss corpse [Hold E] inside Ring 3 Ground Zero Crater.",
	}) :: LootMaterialDef,
	DistilledBioResin_R1 = table.freeze({
		MaterialId = "DistilledBioResin_R1",
		DisplayName = "Distilled Bio-Resin",
		Tier = 1,
		SellGold = 42,
		Description = "Stage 1 Distillate extracted from raw Stalker Sinew and Acid Glands. Pour into Molding Press to cast Bio-Polymer.",
		OriginKind = "Bio",
		OriginHint = "Distill raw Stalker Sinew + Acid Gland at the Smelter & Distillery.",
	}) :: LootMaterialDef,
	MoltenScrapAlloy_R2 = table.freeze({
		MaterialId = "MoltenScrapAlloy_R2",
		DisplayName = "Smelted Alloy Charge",
		Tier = 2,
		SellGold = 70,
		Description = "Stage 1 Smelted metal charge from Scrap Receivers and monster plating. Cast in Molding Press into Weapon Blanks.",
		OriginKind = "City",
		OriginHint = "Smelt Scrap Receivers + Chitin/Carapace at the Smelter & Distillery.",
	}) :: LootMaterialDef,
	RefinedBioPolymer_R2 = table.freeze({
		MaterialId = "RefinedBioPolymer_R2",
		DisplayName = "Molded Bio-Polymer",
		Tier = 2,
		SellGold = 68,
		Description = "Stage 2 Mold-cast bio-polymer frame pressed from Distilled Bio-Resin. Used for Weapon Mods and Special Weapons.",
		OriginKind = "Bio",
		OriginHint = "Cast Distilled Bio-Resin inside the Molding Press.",
	}) :: LootMaterialDef,
	MoldedWeaponBlank_R2 = table.freeze({
		MaterialId = "MoldedWeaponBlank_R2",
		DisplayName = "Cast Alloy Weapon Blank",
		Tier = 2,
		SellGold = 92,
		Description = "Stage 2 Mold-cast reinforced blade/receiver blank pressed from Smelted Alloy Charge. Required to forge Special Weapons.",
		OriginKind = "City",
		OriginHint = "Cast Smelted Alloy Charge inside the Molding Press.",
	}) :: LootMaterialDef,
	StabilizedReactorCell_R2 = table.freeze({
		MaterialId = "StabilizedReactorCell_R2",
		DisplayName = "Stabilized Reactor Cell",
		Tier = 2,
		SellGold = 115,
		Description = "Stage 1 Calibrated thermal energy cell distilled from raw Behemoth Core Shards for Special Weapons and Skill Cores.",
		OriginKind = "Bio",
		OriginHint = "Distill raw Behemoth Core Shards at the Smelter & Distillery.",
	}) :: LootMaterialDef,
	VolcanicAlloyIngot_R3 = table.freeze({
		MaterialId = "VolcanicAlloyIngot_R3",
		DisplayName = "Cast Apex Slag Mold",
		Tier = 3,
		SellGold = 185,
		Description = "Stage 2 Mold-cast superheated basalt-alloy ingot cast from Volcanic Slag Barrels for Solaris Blade and Forgebreaker.",
		OriginKind = "Bio",
		OriginHint = "Cast Volcanic Slag Barrel + Smelted Alloy Charge inside the Molding Press.",
	}) :: LootMaterialDef,
})

BackpackConfig.DefaultEquippedArmor = table.freeze({
	Head = "ReconHood_T1",
	Chest = "ShdPatrolVest_T1",
	Arms = "FrontierBracers_T1",
	Legs = "PatrolGreaves_T1",
})

BackpackConfig.ArmorItems = table.freeze({
	-- HEADGEAR
	ReconHood_T1 = table.freeze({
		Id = "ReconHood_T1",
		Slot = "Head",
		DisplayName = "Recon Patrol Hood",
		Tier = 1,
		MitigationPct = 8,
		BonusSummary = "-8% Head Limb & Vitality Damage",
		StarterOwned = true,
	}) :: ArmorItemDef,
	HoundChitinHelm_T2 = table.freeze({
		Id = "HoundChitinHelm_T2",
		Slot = "Head",
		DisplayName = "Hound Chitin Helm",
		Tier = 2,
		MitigationPct = 20,
		BonusSummary = "-20% Head Damage & Headshot Trauma Mitigation",
		StarterOwned = false,
		CraftMaterialId = "HoundChitinPlate_T1",
		CraftMaterialCount = 2,
	}) :: ArmorItemDef,
	SlagBreakerHelm_T3 = table.freeze({
		Id = "SlagBreakerHelm_T3",
		Slot = "Head",
		DisplayName = "Volcanic Slag Helm",
		Tier = 3,
		MitigationPct = 32,
		BonusSummary = "-32% Head Damage & Apex Blast Protection",
		StarterOwned = false,
		CraftMaterialId = "VolcanicSlagBarrel_T3",
		CraftMaterialCount = 2,
	}) :: ArmorItemDef,

	-- CHEST RIG
	ShdPatrolVest_T1 = table.freeze({
		Id = "ShdPatrolVest_T1",
		Slot = "Chest",
		DisplayName = "Tactical Vest",
		Tier = 1,
		MitigationPct = 12,
		BonusSummary = "-12% Torso Limb & Vitality Damage",
		StarterOwned = true,
	}) :: ArmorItemDef,
	BehemothBastionRig_T2 = table.freeze({
		Id = "BehemothBastionRig_T2",
		Slot = "Chest",
		DisplayName = "Behemoth Bastion Rig",
		Tier = 2,
		MitigationPct = 28,
		BonusSummary = "-28% Torso Damage & Heavy Core Protection",
		StarterOwned = false,
		CraftMaterialId = "BehemothCoreShard_T2",
		CraftMaterialCount = 1,
	}) :: ArmorItemDef,
	GoliathFurnaceRig_T3 = table.freeze({
		Id = "GoliathFurnaceRig_T3",
		Slot = "Chest",
		DisplayName = "Goliath Furnace Rig",
		Tier = 3,
		MitigationPct = 38,
		BonusSummary = "-38% Torso Damage & Apex Volcanic Plating",
		StarterOwned = false,
		CraftMaterialId = "ApexFurnaceCore_T3",
		CraftMaterialCount = 1,
	}) :: ArmorItemDef,

	-- GAUNTLETS
	FrontierBracers_T1 = table.freeze({
		Id = "FrontierBracers_T1",
		Slot = "Arms",
		DisplayName = "Frontier Field Bracers",
		Tier = 1,
		MitigationPct = 8,
		BonusSummary = "-8% Left & Right Arm Damage",
		StarterOwned = true,
	}) :: ArmorItemDef,
	StalkerSinewGauntlets_T2 = table.freeze({
		Id = "StalkerSinewGauntlets_T2",
		Slot = "Arms",
		DisplayName = "Stalker Sinew Gauntlets",
		Tier = 2,
		MitigationPct = 20,
		BonusSummary = "-20% Arm Damage & Disarm Protection",
		StarterOwned = false,
		CraftMaterialId = "StalkerSinew_T1",
		CraftMaterialCount = 2,
	}) :: ArmorItemDef,

	-- GREAVES
	PatrolGreaves_T1 = table.freeze({
		Id = "PatrolGreaves_T1",
		Slot = "Legs",
		DisplayName = "Reinforced Greaves",
		Tier = 1,
		MitigationPct = 10,
		BonusSummary = "-10% Left & Right Leg Fracture Damage",
		StarterOwned = true,
	}) :: ArmorItemDef,
	ChitinShinGuards_T2 = table.freeze({
		Id = "ChitinShinGuards_T2",
		Slot = "Legs",
		DisplayName = "Chitin Shin Guards",
		Tier = 2,
		MitigationPct = 24,
		BonusSummary = "-24% Leg Damage & Cripple Resistance",
		StarterOwned = false,
		CraftMaterialId = "HoundChitinPlate_T1",
		CraftMaterialCount = 2,
	}) :: ArmorItemDef,
})

BackpackConfig.ArmorBySlot = table.freeze({
	Head = table.freeze({ "ReconHood_T1", "HoundChitinHelm_T2", "SlagBreakerHelm_T3" }),
	Chest = table.freeze({ "ShdPatrolVest_T1", "BehemothBastionRig_T2", "GoliathFurnaceRig_T3" }),
	Arms = table.freeze({ "FrontierBracers_T1", "StalkerSinewGauntlets_T2" }),
	Legs = table.freeze({ "PatrolGreaves_T1", "ChitinShinGuards_T2" }),
})

function BackpackConfig.GetWeaponEntry(weaponId: string): WeaponCatalogEntry?
	return (BackpackConfig.Weapons :: { [string]: WeaponCatalogEntry })[weaponId]
end

function BackpackConfig.GetMaterialDef(materialId: string): LootMaterialDef?
	return (BackpackConfig.Materials :: { [string]: LootMaterialDef })[materialId]
end

-- Server limits and the bag screen both use this list, so the slots a player sees are the slots that count
function BackpackConfig.BuildBagStacks(
	reserveWeapons: { string },
	unsecuredLoot: { [string]: number },
	getCount: (attribute: string) -> number
): { BagStack }
	local stacks: { BagStack } = {}
	for _, weaponId in reserveWeapons do
		table.insert(stacks, { Id = weaponId, Kind = "Weapon", Count = 1 })
	end
	for _, item in BackpackConfig.BagConsumables do
		local count = getCount(item.Attribute)
		if count > 0 then
			table.insert(stacks, { Id = item.Id, Kind = item.Kind, Count = count })
		end
	end
	for _, materialId in BackpackConfig.MaterialsOrder do
		local left = unsecuredLoot[materialId] or 0
		while left > 0 do
			local count = math.min(left, BackpackConfig.MaterialStackSize)
			table.insert(stacks, { Id = materialId, Kind = "Material", Count = count })
			left -= count
		end
	end
	return stacks
end

function BackpackConfig.GetArmorDef(armorId: string): ArmorItemDef?
	return (BackpackConfig.ArmorItems :: { [string]: ArmorItemDef })[armorId]
end

function BackpackConfig.GetAmmoCap(ammoType: string): number
	local found = (BackpackConfig.AmmoCaps :: { [string]: number })[ammoType]
	return if typeof(found) == "number" then found else 48
end

function BackpackConfig.GetReserveAttrName(ammoType: string): string
	local ATTR = SurvivalTypes.Attributes
	if ammoType == "Shell" then
		return ATTR.ReserveAmmoShell
	elseif ammoType == "Heavy" then
		return ATTR.ReserveAmmoHeavy
	elseif ammoType == "AntiMateriel" then
		return ATTR.ReserveAmmoAntiMateriel
	end
	return ATTR.ReserveAmmoLight
end

return table.freeze(BackpackConfig)
