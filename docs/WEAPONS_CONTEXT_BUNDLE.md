# Weapons System Context Bundle (Beyond the Wall / Test-map)

Generated: `2026-12-27 20:52` from local `src/` (`44` active weapon `.luau` files embedded verbatim, `781,131` bytes / `16,076` lines).

Use this single self-contained file as complete context to redesign, balance, debug, or rewrite **all weapon systems** (5 Firearms + 2 Standard Melee Blades + 4 Special Melee Weapons + Weapon Dock UI + Server Authority + AnimData + VFX/SFX) without breaking integration with `AlsController`, `ActiveRagdollController`, `DuelCombatService`, `MonsterComponentService`, and `LimbHealthService`.

---

## 1. Quick Briefing for the Receiving Agent

- **Target platform & stack**: Roblox Luau (`--!strict`), R15 AJU character rig using **`AnimationConstraint`** (zero `Motor6D`, zero `.C0/.C1`, zero `MaxTorque = 0`, zero `HumanoidRootPart.Anchored = true` on living characters).
- **Three weapon systems coexist cleanly** (11 weapons total):
  1. **Firearms (5)**: `BlockPistol`, `BlockSMG`, `BlockShotgun`, `FrontierRifle`, `HeavySniper` (`WeaponConfig` + `PistolService` + `PistolClient`). Tagged with `IsBallisticGun = true` and `ShdFirearmEquipped = true`.
  2. **Standard Melee Blades (2)**: `ScrapCleaverBlade`, `TacticalHatchet` (`MeleeConfig` + `MeleeService` + `MeleeClient`). Tagged with `IsMeleeBlade = true`.
  3. **Special Melee Weapons (4)**: `Greatsword` (Solaris Blade), `Warhammer` (Forgebreaker), `Halberd` (Tempest Lance), `TwinKatanas` (Override Twins) (`WeaponsController` + `WeaponService` + `WeaponClient`). Tagged with `WeaponId` (NO `IsMeleeBlade` so `MeleeClient` never double-swings).
- **Duel Lock-On Integration**: Use `MeleeConfig.IsDuelBlade(tool)` (covers both standard melee and 4 special melee). `WeaponsController` checks both `DuelLockedOn` and `SurvivalDuelLockedOn`. Parrying a heavy special weapon in `DuelCombatService` still opens a counter window but drains heavy defender stamina (`Warhammer = 38`, `Greatsword/Halberd = 26`, `TwinKatanas = 14`).
- **Stumble / Stagger / Knockback**: Heavy special hits/slams/skills call `MonsterComponentService.ApplyHit` on the closest intact `MonsterComponentId` part (`8.5` studs) + set `MonsterStaggeredUntil` + local `part.Mass` impulse. On players/NPCs (`LimbHealthTracked`), triggers brief `Stumble` (`0.50s-0.70s` auto-recovering to `ActiveWalk`) or `FullRagdoll` on heavy finishers/slams + directional velocity along swing vector.
- **AirDive (`Space + E`) Ragdoll Exemption**: `ActiveRagdollController` exempts `WeaponAttacking == true` or `WeaponOverrideWeight > 0.15` in `_evaluateOverLean`, `High fall`, and `Hard landing`.
- **Infinite Ammo (Dev Console)**: `DevToolsConsoleClient` (`WEAP` tab) toggles player attribute `DevInfiniteAmmo` via `SurvivalBootstrap` (`ToggleInfiniteAmmo`). Bypassed in `BackpackService.ConsumeReserveAmmo`, `PistolService`, and `PistolClient` (renders emerald `INF`).
- **UI Dock**: Fixed bottom-center **Option 2 Split Focus Dock** (`ShdWeaponStripPcLayout` PC + `ShdWeaponStripClient` Mobile) with fixed slots `1..6`, procedural weapon silhouette icons (`ShdUiTheme.CreateWeaponGlyph`), merged `WeaponHud` combo diamonds & skill `[E]` cooldown bar, and red `EMPTY` state.
- **Excluded legacy/dead files**: `ShdWeaponStripMobileLayout.luau` (dead copy, unused), `DummyArena.luau` & `DummyReaction.luau` (`DummyArena.boot()` skipped in city map).
- **Studio-only non-script assets** (protected by `$ignoreUnknownInstances: true` in `default.project.json`): `StarterPack.{Solaris Blade, Forgebreaker, Tempest Lance, Override Twins}`, `ReplicatedStorage.WeaponTemplates.OffhandKatana`, `ReplicatedStorage.Inputs.WeaponContext`.
- **External files NOT embedded in full**: `WeaponAnimations.luau`, `ProceduralMeleeAnim/*`, `BackpackService.luau`, `DuelCombatService/*`, `DuelClient/*`, `DevToolsConsoleClient.luau`, `SurvivalBootstrap.luau`, `ShdUiTheme.luau`.

---

## 2. Architecture & Frame Order

```text
RunService.PreSimulation (Client)
  -> AlsController:step(dt)
     -> LocomotionStep reads WeaponAttacking || DuelActionLocked
     -> ClipMixer reads AnimBridge.getOverrideWeight(character) -> RetargetSolver
     -> ClipMixer calls AnimBridge.applyAfterALS(character, stepDt)
        -> IF DuelLockedOn == true OR SurvivalDuelLockedOn == true: Duel pose handler
        -> ELSE: WeaponsController PoseDriver.applyAnimPose(self, dt)

Remotes:
  CharacterSystemRemotes : PistolFire, PistolVisual, BulletHit
  SurvivalSystemRemotes  : ReloadRequest, MeleeSwing, MeleeVisual, DuelAction, DuelEvent, DevToolsAction
  WeaponRemotes          : WeaponHit, WeaponSlam, WeaponSkill, WeaponVFXBroadcast
```

---

## 3. Attributes Used by Embedded Weapon Modules (Auto-Extracted)

- **Written (`:SetAttribute`)**: `ActiveReloadDuration`, `AmmoInMag`, `AmmoType`, `ArmorPierce`, `BladeLengthStuds`, `BleedRate`, `BleedRateArm`, `BleedRateHead`, `BleedRateLeg`, `BleedRateTorso`, `BodyRecoil`, `CameraShake`, `CanDismember`, `CloseRangeDamageMult`, `CloseRangeStuds`, `ComboWindowSec`, `ConeHalfAngleDeg`, `CooldownSec`, `DirectScope`, `DismemberRangeStuds`, `DismemberRequiresZeroHp`, `DismemberThrowSpeed`, `EquippedWeapon`, `FireRate`, `FocusSettleSec`, `FovPunchDeg`, `HeadshotInstantRagdoll`, `HeadshotRagdollMaxStuds`, `HeadshotThrowPower`, `ImpactArm`, `ImpactHead`, `ImpactLeg`, `ImpactRagdoll`, `ImpactTorso`, `IsAutomatic`, `IsReloading`, `KnockbackSpeed`, `LastAttackType`, `LastHitBladeP`, `LastHitDist`, `LastHitPart`, `LastHitShape`, `LastHitTarget`, `LastServerDmg`, `LastServerDmgWeapon`, `LastSwingSfxP`, `LastSwingSfxT`, `LastTacticalTopUpSeq`, `LimbDamage`, `LimbDamageArm`, `LimbDamageHead`, `LimbDamageLeg`, `LimbDamageTorso`, `MagSize`, `MaxDropoffRangeStuds`, `MaxRange`, `MinRangeDamageMult`, `MonsterStaggeredUntil`, `MoveSpreadAddDeg`, `NoiseRadiusStuds`, `OptimalRangeStuds`, `PelletCount`, `RangeStuds`, `RecoilPitchDeg`, `RecoilYawDeg`, `ReloadTime`, `ScopeFov`, `ShdFirearmEquipped`, `ShdHoldingBreath`, `ShdHudWeaponPulseAt`, `ShdIsAiming`, `ShdReloadPendingUntil`, `ShdScopeTargetFov`, `ShdScopeZoomActive`, `ShdTriggerHeld`, `SpreadDeg`, `StaggerStepDuration`, `StaggerStepSpeed`, `TearPower`, `TwoHandedLongGun`, `VitalityDamage`, `VitalityDamageArm`, `VitalityDamageHead`, `VitalityDamageLeg`, `VitalityDamageTorso`, `WeakpointBonusMult`, `WeakpointMult`, `WeaponAttacking`, `WeaponComboStep`, `WeaponId`, `WeaponOverrideWeight`, `WeaponRecoilTick`, `WeaponRecoilVy`, `WeaponSlamGraceUntil`, `WeaponSlamReadyAt`
- **Read (`:GetAttribute` / `:GetAttributeChangedSignal`)**: `ActiveRagdollMode`, `ActiveReloadDuration`, `AlsManualRootYaw`, `BackpackManagedLoadout`, `BladeLengthStuds`, `DevInfiniteAmmo`, `DuelLockedOn`, `EquippedWeapon`, `HotbarSlotIndex`, `IsBallisticGun`, `IsInjuryNPC`, `IsMonster`, `LastTacticalTopUpSeq`, `LimbHealth`, `LimbHealthTracked`, `LimbMaxHealth`, `LimbSevered`, `LocalCarvingMonster`, `LocalMedicalCancelledSeq`, `MobileHoldBreath`, `MonsterAlive`, `MonsterComponentBroken`, `MonsterComponentHp`, `MonsterComponentId`, `MonsterStaggeredUntil`, `RagdollStaggering`, `RagdollState`, `ShdHoldingBreath`, `ShdIsAiming`, `ShdModalOpen`, `ShdScopeBlend`, `ShdScopeZoomActive`, `ShdTerminalOpen`, `ShdTriggerHeld`, `SurvivalDownedState`, `SurvivalDuelLockedOn`, `SurvivalProneToggled`, `WeaponComboStep`, `WeaponId`, `WeaponOverrideWeight`, `WeaponRecoilTick`, `WeaponSlamReadyAt`, `WeaponUpgradeTier`

---

## 4. Table of Contents (44 Embedded Files)

| # | File Path | Bytes | Lines |
|---:|---|---:|---:|
| 1 | `src/shared/WeaponConfig.luau` | 21,956 | 687 |
| 2 | `src/shared/WeaponAssets.luau` | 14,602 | 321 |
| 3 | `src/shared/survival/MeleeConfig.luau` | 8,295 | 249 |
| 4 | `src/shared/survival/BackpackConfig.luau` | 17,470 | 580 |
| 5 | `src/shared/WeaponsController/AnimBridge.luau` | 1,211 | 46 |
| 6 | `src/shared/WeaponsController/AnimData/AnimFrames_Greatsword.luau` | 83,292 | 479 |
| 7 | `src/shared/WeaponsController/AnimData/AnimFrames_Halberd.luau` | 47,208 | 258 |
| 8 | `src/shared/WeaponsController/AnimData/AnimFrames_TwinKatanas.luau` | 30,501 | 179 |
| 9 | `src/shared/WeaponsController/AnimData/AnimFrames_Warhammer.luau` | 61,984 | 334 |
| 10 | `src/shared/WeaponsController/AnimData/ClipTable.luau` | 43,626 | 643 |
| 11 | `src/shared/WeaponsController/AnimData/init.luau` | 773 | 32 |
| 12 | `src/shared/WeaponsController/AnimData/PoseLibrary.luau` | 13,438 | 99 |
| 13 | `src/shared/WeaponsController/AnimData/Sampler.luau` | 4,892 | 131 |
| 14 | `src/shared/WeaponsController/AttackRunner.luau` | 18,335 | 480 |
| 15 | `src/shared/WeaponsController/Audio.luau` | 5,856 | 168 |
| 16 | `src/shared/WeaponsController/Config.luau` | 10,437 | 320 |
| 17 | `src/shared/WeaponsController/Feel.luau` | 3,487 | 100 |
| 18 | `src/shared/WeaponsController/HitDetector.luau` | 8,593 | 219 |
| 19 | `src/shared/WeaponsController/init.luau` | 8,970 | 299 |
| 20 | `src/shared/WeaponsController/OffhandManager.luau` | 2,020 | 61 |
| 21 | `src/shared/WeaponsController/PoseDriver.luau` | 12,319 | 330 |
| 22 | `src/shared/WeaponsController/SkillMath.luau` | 1,205 | 38 |
| 23 | `src/shared/WeaponsController/Vfx/GroundSlamFX.luau` | 31,727 | 781 |
| 24 | `src/shared/WeaponsController/Vfx/init.luau` | 1,015 | 29 |
| 25 | `src/shared/WeaponsController/Vfx/Primitives.luau` | 13,282 | 395 |
| 26 | `src/shared/WeaponsController/Vfx/SkillFX.luau` | 17,478 | 407 |
| 27 | `src/shared/WeaponsController/Vfx/SlashAndHitFX.luau` | 10,208 | 256 |
| 28 | `src/shared/WeaponsController/WeaponSkills.luau` | 7,163 | 205 |
| 29 | `src/server/PistolService/init.luau` | 37,643 | 1011 |
| 30 | `src/server/PistolService/WeaponBuilder.luau` | 14,205 | 409 |
| 31 | `src/server/survival/MeleeService/init.luau` | 30,873 | 890 |
| 32 | `src/server/survival/MeleeService/WeaponBuilder.luau` | 8,634 | 248 |
| 33 | `src/server/WeaponService/init.server.luau` | 1,052 | 34 |
| 34 | `src/server/WeaponService/CombatHandlers.luau` | 9,564 | 216 |
| 35 | `src/server/WeaponService/SkillHandlers.luau` | 10,457 | 248 |
| 36 | `src/client/PistolClient/BallisticFx.luau` | 9,681 | 273 |
| 37 | `src/client/PistolClient/init.luau` | 54,563 | 1551 |
| 38 | `src/client/PistolClient/ReticleHud.luau` | 13,949 | 437 |
| 39 | `src/client/survival/MeleeClient/init.luau` | 15,340 | 471 |
| 40 | `src/client/survival/MeleeClient/Vfx.luau` | 8,263 | 224 |
| 41 | `src/client/WeaponClient.client.luau` | 4,239 | 112 |
| 42 | `src/client/ui/WeaponHud.luau` | 5,736 | 178 |
| 43 | `src/client/ui/ShdWeaponStripClient.luau` | 34,630 | 1050 |
| 44 | `src/client/ui/weapons/ShdWeaponStripPcLayout.luau` | 20,959 | 598 |

---

## 5. Verbatim Source Code

### `src/shared/WeaponConfig.luau` (687 lines)

```luau
--!strict

local Shared = script.Parent
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))

type LimbRegion = LimbTypes.LimbRegion

export type WeaponStats = {
	WeaponId: string,
	FireRate: number,
	MaxRange: number,
	IsAutomatic: boolean,
	PelletCount: number,
	SpreadDeg: number,
	HeadshotInstantRagdoll: boolean,

	-- Point-blank dismemberment (detaches Head/Arm/Leg + downstream chain into physical flying debris)
	CanDismember: boolean,
	DismemberRangeStuds: number,
	DismemberRequiresZeroHp: boolean,
	DismemberThrowSpeed: number,

	-- Distance curve: <= CloseRangeStuds uses CloseRangeDamageMult, lerps to 1.0 at OptimalRangeStuds,
	-- then drops smoothly to MinRangeDamageMult at MaxDropoffRangeStuds
	CloseRangeStuds: number,
	CloseRangeDamageMult: number,
	OptimalRangeStuds: number,
	MaxDropoffRangeStuds: number,
	MinRangeDamageMult: number,

	LimbDamageHead: number,
	LimbDamageTorso: number,
	LimbDamageArm: number,
	LimbDamageLeg: number,

	VitalityDamageHead: number,
	VitalityDamageTorso: number,
	VitalityDamageArm: number,
	VitalityDamageLeg: number,

	BleedRateHead: number,
	BleedRateTorso: number,
	BleedRateArm: number,
	BleedRateLeg: number,

	ImpactHead: number,
	ImpactTorso: number,
	ImpactArm: number,
	ImpactLeg: number,
	ImpactRagdoll: number,
	StaggerStepSpeed: number,
	StaggerStepDuration: number,
	HeadshotThrowPower: number,

	RecoilPitchDeg: number,
	RecoilYawDeg: number,
	CameraShake: number,
	FovPunchDeg: number,
	BodyRecoil: number,

	-- Phase 1 magazine/reload & Phase 2 HZD armor-tear attributes (live-editable in Studio Properties)
	TearPower: number,
	ArmorPierce: number,
	WeakpointMult: number,
	MagSize: number,
	ReloadTime: number,
	AmmoType: string,
	DirectScope: boolean,
	ScopeFov: number,
	NoiseRadiusStuds: number,
	MoveSpreadAddDeg: number,
	FocusSettleSec: number,
	HeadshotRagdollMaxStuds: number,
	TwoHandedLongGun: boolean,
}

export type BulletImpactPayload = {
	ImpactScale: number,
	RagdollImpactScale: number,
	StepSpeed: number,
	StepDuration: number,
	HeadshotThrowPower: number,
	HeadshotInstantRagdoll: boolean,
	DistanceMultiplier: number,
	PreserveActiveWalk: boolean?,
}

export type EvaluatedShot = {
	DistanceStuds: number,
	DistanceMultiplier: number,
	LimbDamage: number,
	VitalityDamage: number,
	BleedRate: number,
	Impact: BulletImpactPayload,
}

local WeaponConfig = {}

WeaponConfig.BallisticTagAttribute = "IsBallisticGun"
WeaponConfig.DefaultWeaponId = "BlockPistol"

WeaponConfig.Presets = table.freeze({
	BlockPistol = table.freeze({
		WeaponId = "BlockPistol",
		FireRate = 0.22,
		MaxRange = 500,
		IsAutomatic = false,
		PelletCount = 1,
		SpreadDeg = 0.25,
		HeadshotInstantRagdoll = true,

		CanDismember = false,
		DismemberRangeStuds = 0,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 20,

		CloseRangeStuds = 12,
		CloseRangeDamageMult = 1.35,
		OptimalRangeStuds = 45,
		MaxDropoffRangeStuds = 180,
		MinRangeDamageMult = 0.35,

		LimbDamageHead = 30,
		LimbDamageTorso = 25,
		LimbDamageArm = 22,
		LimbDamageLeg = 25,

		VitalityDamageHead = 42,
		VitalityDamageTorso = 11,
		VitalityDamageArm = 7,
		VitalityDamageLeg = 10,

		BleedRateHead = 10.0,
		BleedRateTorso = 1.4,
		BleedRateArm = 0.9,
		BleedRateLeg = 1.6,

		ImpactHead = 12.0,
		ImpactTorso = 4.5,
		ImpactArm = 9.0,
		ImpactLeg = 6.5,
		ImpactRagdoll = 17.0,
		StaggerStepSpeed = 5.2,
		StaggerStepDuration = 0.22,
		HeadshotThrowPower = 4.4,

		RecoilPitchDeg = 1.45,
		RecoilYawDeg = 0.45,
		CameraShake = 0.28,
		FovPunchDeg = 1.4,
		BodyRecoil = 0.75,

		TearPower = 12,
		ArmorPierce = 10,
		WeakpointMult = 2.2,
		MagSize = 12,
		ReloadTime = 1.55,
		AmmoType = "Light",
		DirectScope = false,
		ScopeFov = 54.0,
		NoiseRadiusStuds = 90.0,
		MoveSpreadAddDeg = 2.4,
		FocusSettleSec = 0.34,
		HeadshotRagdollMaxStuds = 12.0,
		TwoHandedLongGun = false,
	}) :: WeaponStats,

	BlockShotgun = table.freeze({
		WeaponId = "BlockShotgun",
		FireRate = 0.85,
		MaxRange = 260,
		IsAutomatic = false,
		PelletCount = 6,
		SpreadDeg = 4.2,
		HeadshotInstantRagdoll = true,

		-- Point-blank shotgun blast (< 10.5 studs) severs outright; out to 22 studs requires 0 limb HP
		CanDismember = true,
		DismemberRangeStuds = 22,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 34,

		CloseRangeStuds = 14,
		CloseRangeDamageMult = 1.65,
		OptimalRangeStuds = 32,
		MaxDropoffRangeStuds = 110,
		MinRangeDamageMult = 0.22,

		-- Per-pellet damage (6 pellets total)
		LimbDamageHead = 14,
		LimbDamageTorso = 11,
		LimbDamageArm = 11,
		LimbDamageLeg = 12,

		VitalityDamageHead = 16,
		VitalityDamageTorso = 4.5,
		VitalityDamageArm = 3.0,
		VitalityDamageLeg = 4.0,

		BleedRateHead = 3.5,
		BleedRateTorso = 0.65,
		BleedRateArm = 0.45,
		BleedRateLeg = 0.70,

		ImpactHead = 18.0,
		ImpactTorso = 7.2,
		ImpactArm = 13.0,
		ImpactLeg = 9.5,
		ImpactRagdoll = 24.0,
		StaggerStepSpeed = 6.4,
		StaggerStepDuration = 0.28,
		HeadshotThrowPower = 6.2,

		RecoilPitchDeg = 3.40,
		RecoilYawDeg = 1.10,
		CameraShake = 0.85,
		FovPunchDeg = 3.8,
		BodyRecoil = 1.45,

		TearPower = 35,
		ArmorPierce = 15,
		WeakpointMult = 2.0,
		MagSize = 6,
		ReloadTime = 2.40,
		AmmoType = "Shell",
		DirectScope = false,
		ScopeFov = 54.0,
		NoiseRadiusStuds = 210.0,
		MoveSpreadAddDeg = 1.8,
		FocusSettleSec = 0.30,
		HeadshotRagdollMaxStuds = 22.0,
		TwoHandedLongGun = true,
	}) :: WeaponStats,

	BlockSMG = table.freeze({
		WeaponId = "BlockSMG",
		FireRate = 0.085,
		MaxRange = 360,
		IsAutomatic = true,
		PelletCount = 1,
		SpreadDeg = 1.5,
		HeadshotInstantRagdoll = true,

		-- High fire-rate point-blank spray shreds off Head/Arm/Leg once limb HP hits 0 within 18 studs
		CanDismember = true,
		DismemberRangeStuds = 18,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 24,

		CloseRangeStuds = 12,
		CloseRangeDamageMult = 1.40,
		OptimalRangeStuds = 38,
		MaxDropoffRangeStuds = 140,
		MinRangeDamageMult = 0.30,

		LimbDamageHead = 20,
		LimbDamageTorso = 15,
		LimbDamageArm = 16,
		LimbDamageLeg = 16,

		VitalityDamageHead = 26,
		VitalityDamageTorso = 6.5,
		VitalityDamageArm = 4.0,
		VitalityDamageLeg = 5.5,

		BleedRateHead = 6.5,
		BleedRateTorso = 0.9,
		BleedRateArm = 0.6,
		BleedRateLeg = 1.0,

		ImpactHead = 10.5,
		ImpactTorso = 3.8,
		ImpactArm = 7.5,
		ImpactLeg = 5.5,
		ImpactRagdoll = 14.0,
		StaggerStepSpeed = 4.6,
		StaggerStepDuration = 0.18,
		HeadshotThrowPower = 3.8,

		RecoilPitchDeg = 0.95,
		RecoilYawDeg = 0.55,
		CameraShake = 0.18,
		FovPunchDeg = 0.85,
		BodyRecoil = 0.48,

		TearPower = 8,
		ArmorPierce = 8,
		WeakpointMult = 1.8,
		MagSize = 28,
		ReloadTime = 1.95,
		AmmoType = "Light",
		DirectScope = false,
		ScopeFov = 54.0,
		NoiseRadiusStuds = 135.0,
		MoveSpreadAddDeg = 3.1,
		FocusSettleSec = 0.35,
		HeadshotRagdollMaxStuds = 12.0,
		TwoHandedLongGun = true,
	}) :: WeaponStats,

	FrontierRifle = table.freeze({
		WeaponId = "FrontierRifle",
		FireRate = 0.52,
		MaxRange = 640,
		IsAutomatic = false,
		PelletCount = 1,
		SpreadDeg = 0.12,
		HeadshotInstantRagdoll = true,

		CanDismember = true,
		DismemberRangeStuds = 36,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 28,

		CloseRangeStuds = 18,
		CloseRangeDamageMult = 1.15,
		OptimalRangeStuds = 95,
		MaxDropoffRangeStuds = 280,
		MinRangeDamageMult = 0.55,

		LimbDamageHead = 54,
		LimbDamageTorso = 36,
		LimbDamageArm = 32,
		LimbDamageLeg = 34,

		VitalityDamageHead = 62,
		VitalityDamageTorso = 24,
		VitalityDamageArm = 14,
		VitalityDamageLeg = 18,

		BleedRateHead = 14.0,
		BleedRateTorso = 2.6,
		BleedRateArm = 1.8,
		BleedRateLeg = 2.4,

		ImpactHead = 16.5,
		ImpactTorso = 6.8,
		ImpactArm = 11.5,
		ImpactLeg = 8.8,
		ImpactRagdoll = 22.0,
		StaggerStepSpeed = 6.0,
		StaggerStepDuration = 0.26,
		HeadshotThrowPower = 5.8,

		RecoilPitchDeg = 2.35,
		RecoilYawDeg = 0.65,
		CameraShake = 0.55,
		FovPunchDeg = 2.4,
		BodyRecoil = 1.10,

		TearPower = 28,
		ArmorPierce = 34,
		WeakpointMult = 2.6,
		MagSize = 8,
		ReloadTime = 2.15,
		AmmoType = "Heavy",
		DirectScope = false,
		ScopeFov = 46.0,
		NoiseRadiusStuds = 215.0,
		MoveSpreadAddDeg = 3.8,
		FocusSettleSec = 0.42,
		HeadshotRagdollMaxStuds = 95.0,
		TwoHandedLongGun = true,
	}) :: WeaponStats,

	HeavySniper = table.freeze({
		WeaponId = "HeavySniper",
		FireRate = 1.25,
		MaxRange = 760,
		IsAutomatic = false,
		PelletCount = 1,
		SpreadDeg = 0.0,
		HeadshotInstantRagdoll = true,

		-- High-caliber .50 BMG anti-materiel round severs any non-torso limb once its HP reaches 0 across full range
		CanDismember = true,
		DismemberRangeStuds = 760,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 38,

		CloseRangeStuds = 24,
		CloseRangeDamageMult = 1.05,
		OptimalRangeStuds = 220,
		MaxDropoffRangeStuds = 620,
		MinRangeDamageMult = 0.78,

		LimbDamageHead = 110,
		LimbDamageTorso = 78,
		LimbDamageArm = 72,
		LimbDamageLeg = 76,

		VitalityDamageHead = 125,
		VitalityDamageTorso = 64,
		VitalityDamageArm = 34,
		VitalityDamageLeg = 42,

		BleedRateHead = 20.0,
		BleedRateTorso = 5.5,
		BleedRateArm = 4.0,
		BleedRateLeg = 4.8,

		ImpactHead = 26.0,
		ImpactTorso = 12.5,
		ImpactArm = 18.0,
		ImpactLeg = 15.0,
		ImpactRagdoll = 32.0,
		StaggerStepSpeed = 7.4,
		StaggerStepDuration = 0.34,
		HeadshotThrowPower = 8.5,

		RecoilPitchDeg = 4.20,
		RecoilYawDeg = 0.85,
		CameraShake = 0.95,
		FovPunchDeg = 2.8,
		BodyRecoil = 1.65,

		TearPower = 98,
		ArmorPierce = 72,
		WeakpointMult = 2.8,
		MagSize = 5,
		ReloadTime = 2.65,
		AmmoType = "AntiMateriel",
		DirectScope = true,
		ScopeFov = 16.0,
		NoiseRadiusStuds = 240.0,
		MoveSpreadAddDeg = 5.0,
		FocusSettleSec = 0.48,
		HeadshotRagdollMaxStuds = 760.0,
		TwoHandedLongGun = true,
	}) :: WeaponStats,
})

local function readNumberAttr(tool: Tool, attrName: string, fallback: number, minVal: number?): number
	local raw = tool:GetAttribute(attrName)
	local val = if typeof(raw) == "number" and raw == raw and math.abs(raw) < math.huge then raw else fallback
	if minVal ~= nil then
		return math.max(minVal, val)
	end
	return val
end

local function readBoolAttr(tool: Tool, attrName: string, fallback: boolean): boolean
	local raw = tool:GetAttribute(attrName)
	if typeof(raw) == "boolean" then
		return raw
	end
	return fallback
end

local function readStringAttr(tool: Tool, attrName: string, fallback: string): string
	local raw = tool:GetAttribute(attrName)
	if typeof(raw) == "string" and raw ~= "" then
		return raw
	end
	return fallback
end

function WeaponConfig.IsBallisticGun(instance: Instance?): boolean
	if not instance or not instance:IsA("Tool") then
		return false
	end
	return instance:GetAttribute(WeaponConfig.BallisticTagAttribute) == true
		or instance.Name == WeaponConfig.DefaultWeaponId
end

function WeaponConfig.GetPreset(presetName: string?): WeaponStats
	if presetName then
		local found = (WeaponConfig.Presets :: { [string]: WeaponStats })[presetName]
		if found then
			return found
		end
	end
	return WeaponConfig.Presets.BlockPistol
end

-- Stamp all tunable weapon stats directly onto a Tool so they can be inspected or edited live in Studio Properties
function WeaponConfig.ApplyAttributesToTool(tool: Tool, presetName: string?)
	local stats = WeaponConfig.GetPreset(presetName or tool.Name)
	tool:SetAttribute(WeaponConfig.BallisticTagAttribute, true)
	tool:SetAttribute("WeaponId", stats.WeaponId)
	tool:SetAttribute("FireRate", stats.FireRate)
	tool:SetAttribute("MaxRange", stats.MaxRange)
	tool:SetAttribute("IsAutomatic", stats.IsAutomatic)
	tool:SetAttribute("PelletCount", stats.PelletCount)
	tool:SetAttribute("SpreadDeg", stats.SpreadDeg)
	tool:SetAttribute("HeadshotInstantRagdoll", stats.HeadshotInstantRagdoll)

	tool:SetAttribute("CanDismember", stats.CanDismember)
	tool:SetAttribute("DismemberRangeStuds", stats.DismemberRangeStuds)
	tool:SetAttribute("DismemberRequiresZeroHp", stats.DismemberRequiresZeroHp)
	tool:SetAttribute("DismemberThrowSpeed", stats.DismemberThrowSpeed)

	tool:SetAttribute("CloseRangeStuds", stats.CloseRangeStuds)
	tool:SetAttribute("CloseRangeDamageMult", stats.CloseRangeDamageMult)
	tool:SetAttribute("OptimalRangeStuds", stats.OptimalRangeStuds)
	tool:SetAttribute("MaxDropoffRangeStuds", stats.MaxDropoffRangeStuds)
	tool:SetAttribute("MinRangeDamageMult", stats.MinRangeDamageMult)

	tool:SetAttribute("LimbDamageHead", stats.LimbDamageHead)
	tool:SetAttribute("LimbDamageTorso", stats.LimbDamageTorso)
	tool:SetAttribute("LimbDamageArm", stats.LimbDamageArm)
	tool:SetAttribute("LimbDamageLeg", stats.LimbDamageLeg)

	tool:SetAttribute("VitalityDamageHead", stats.VitalityDamageHead)
	tool:SetAttribute("VitalityDamageTorso", stats.VitalityDamageTorso)
	tool:SetAttribute("VitalityDamageArm", stats.VitalityDamageArm)
	tool:SetAttribute("VitalityDamageLeg", stats.VitalityDamageLeg)

	tool:SetAttribute("BleedRateHead", stats.BleedRateHead)
	tool:SetAttribute("BleedRateTorso", stats.BleedRateTorso)
	tool:SetAttribute("BleedRateArm", stats.BleedRateArm)
	tool:SetAttribute("BleedRateLeg", stats.BleedRateLeg)

	tool:SetAttribute("ImpactHead", stats.ImpactHead)
	tool:SetAttribute("ImpactTorso", stats.ImpactTorso)
	tool:SetAttribute("ImpactArm", stats.ImpactArm)
	tool:SetAttribute("ImpactLeg", stats.ImpactLeg)
	tool:SetAttribute("ImpactRagdoll", stats.ImpactRagdoll)
	tool:SetAttribute("StaggerStepSpeed", stats.StaggerStepSpeed)
	tool:SetAttribute("StaggerStepDuration", stats.StaggerStepDuration)
	tool:SetAttribute("HeadshotThrowPower", stats.HeadshotThrowPower)

	tool:SetAttribute("RecoilPitchDeg", stats.RecoilPitchDeg)
	tool:SetAttribute("RecoilYawDeg", stats.RecoilYawDeg)
	tool:SetAttribute("CameraShake", stats.CameraShake)
	tool:SetAttribute("FovPunchDeg", stats.FovPunchDeg)
	tool:SetAttribute("BodyRecoil", stats.BodyRecoil)

	tool:SetAttribute("TearPower", stats.TearPower)
	tool:SetAttribute("ArmorPierce", stats.ArmorPierce)
	tool:SetAttribute("WeakpointMult", stats.WeakpointMult)
	tool:SetAttribute("MagSize", stats.MagSize)
	tool:SetAttribute("ReloadTime", stats.ReloadTime)
	tool:SetAttribute("AmmoType", stats.AmmoType)
	tool:SetAttribute("DirectScope", stats.DirectScope)
	tool:SetAttribute("ScopeFov", stats.ScopeFov)
	tool:SetAttribute("NoiseRadiusStuds", stats.NoiseRadiusStuds)
	tool:SetAttribute("MoveSpreadAddDeg", stats.MoveSpreadAddDeg)
	tool:SetAttribute("FocusSettleSec", stats.FocusSettleSec)
	tool:SetAttribute("HeadshotRagdollMaxStuds", stats.HeadshotRagdollMaxStuds)
	tool:SetAttribute("TwoHandedLongGun", stats.TwoHandedLongGun)
	tool:SetAttribute("AmmoInMag", stats.MagSize)
	tool:SetAttribute("IsReloading", false)
end

-- Read live stats from Tool attributes (falls back to matching preset or BlockPistol for any unset attribute)
function WeaponConfig.ReadFromTool(tool: Tool): WeaponStats
	local idAttr = tool:GetAttribute("WeaponId")
	local base = WeaponConfig.GetPreset(if typeof(idAttr) == "string" then idAttr else tool.Name)

	return {
		WeaponId = readStringAttr(tool, "WeaponId", base.WeaponId),
		FireRate = readNumberAttr(tool, "FireRate", base.FireRate, 0.04),
		MaxRange = readNumberAttr(tool, "MaxRange", base.MaxRange, 10),
		IsAutomatic = readBoolAttr(tool, "IsAutomatic", base.IsAutomatic),
		PelletCount = math.clamp(math.floor(readNumberAttr(tool, "PelletCount", base.PelletCount, 1) + 0.5), 1, 16),
		SpreadDeg = readNumberAttr(tool, "SpreadDeg", base.SpreadDeg, 0),
		HeadshotInstantRagdoll = readBoolAttr(tool, "HeadshotInstantRagdoll", base.HeadshotInstantRagdoll),

		CanDismember = readBoolAttr(tool, "CanDismember", base.CanDismember),
		DismemberRangeStuds = readNumberAttr(tool, "DismemberRangeStuds", base.DismemberRangeStuds, 0),
		DismemberRequiresZeroHp = readBoolAttr(tool, "DismemberRequiresZeroHp", base.DismemberRequiresZeroHp),
		DismemberThrowSpeed = readNumberAttr(tool, "DismemberThrowSpeed", base.DismemberThrowSpeed, 4),

		CloseRangeStuds = readNumberAttr(tool, "CloseRangeStuds", base.CloseRangeStuds, 0),
		CloseRangeDamageMult = readNumberAttr(tool, "CloseRangeDamageMult", base.CloseRangeDamageMult, 0.1),
		OptimalRangeStuds = readNumberAttr(tool, "OptimalRangeStuds", base.OptimalRangeStuds, 1),
		MaxDropoffRangeStuds = readNumberAttr(tool, "MaxDropoffRangeStuds", base.MaxDropoffRangeStuds, 2),
		MinRangeDamageMult = readNumberAttr(tool, "MinRangeDamageMult", base.MinRangeDamageMult, 0.05),

		LimbDamageHead = readNumberAttr(tool, "LimbDamageHead", base.LimbDamageHead, 0),
		LimbDamageTorso = readNumberAttr(tool, "LimbDamageTorso", base.LimbDamageTorso, 0),
		LimbDamageArm = readNumberAttr(tool, "LimbDamageArm", base.LimbDamageArm, 0),
		LimbDamageLeg = readNumberAttr(tool, "LimbDamageLeg", base.LimbDamageLeg, 0),

		VitalityDamageHead = readNumberAttr(tool, "VitalityDamageHead", base.VitalityDamageHead, 0),
		VitalityDamageTorso = readNumberAttr(tool, "VitalityDamageTorso", base.VitalityDamageTorso, 0),
		VitalityDamageArm = readNumberAttr(tool, "VitalityDamageArm", base.VitalityDamageArm, 0),
		VitalityDamageLeg = readNumberAttr(tool, "VitalityDamageLeg", base.VitalityDamageLeg, 0),

		BleedRateHead = readNumberAttr(tool, "BleedRateHead", base.BleedRateHead, 0),
		BleedRateTorso = readNumberAttr(tool, "BleedRateTorso", base.BleedRateTorso, 0),
		BleedRateArm = readNumberAttr(tool, "BleedRateArm", base.BleedRateArm, 0),
		BleedRateLeg = readNumberAttr(tool, "BleedRateLeg", base.BleedRateLeg, 0),

		ImpactHead = readNumberAttr(tool, "ImpactHead", base.ImpactHead, 0),
		ImpactTorso = readNumberAttr(tool, "ImpactTorso", base.ImpactTorso, 0),
		ImpactArm = readNumberAttr(tool, "ImpactArm", base.ImpactArm, 0),
		ImpactLeg = readNumberAttr(tool, "ImpactLeg", base.ImpactLeg, 0),
		ImpactRagdoll = readNumberAttr(tool, "ImpactRagdoll", base.ImpactRagdoll, 0),
		StaggerStepSpeed = readNumberAttr(tool, "StaggerStepSpeed", base.StaggerStepSpeed, 0),
		StaggerStepDuration = readNumberAttr(tool, "StaggerStepDuration", base.StaggerStepDuration, 0),
		HeadshotThrowPower = readNumberAttr(tool, "HeadshotThrowPower", base.HeadshotThrowPower, 0),

		RecoilPitchDeg = readNumberAttr(tool, "RecoilPitchDeg", base.RecoilPitchDeg, 0),
		RecoilYawDeg = readNumberAttr(tool, "RecoilYawDeg", base.RecoilYawDeg, 0),
		CameraShake = readNumberAttr(tool, "CameraShake", base.CameraShake, 0),
		FovPunchDeg = readNumberAttr(tool, "FovPunchDeg", base.FovPunchDeg, 0),
		BodyRecoil = readNumberAttr(tool, "BodyRecoil", base.BodyRecoil, 0),

		TearPower = readNumberAttr(tool, "TearPower", base.TearPower, 0),
		ArmorPierce = math.clamp(readNumberAttr(tool, "ArmorPierce", base.ArmorPierce, 0), 0, 95),
		WeakpointMult = readNumberAttr(tool, "WeakpointMult", base.WeakpointMult, 1.0),
		MagSize = math.max(1, math.floor(readNumberAttr(tool, "MagSize", base.MagSize, 1) + 0.5)),
		ReloadTime = readNumberAttr(tool, "ReloadTime", base.ReloadTime, 0.25),
		AmmoType = readStringAttr(tool, "AmmoType", base.AmmoType),
		DirectScope = readBoolAttr(tool, "DirectScope", base.DirectScope),
		ScopeFov = math.clamp(readNumberAttr(tool, "ScopeFov", base.ScopeFov, 10.0), 10.0, 68.0),
		NoiseRadiusStuds = readNumberAttr(tool, "NoiseRadiusStuds", base.NoiseRadiusStuds, 10.0),
		MoveSpreadAddDeg = readNumberAttr(tool, "MoveSpreadAddDeg", base.MoveSpreadAddDeg, 0.0),
		FocusSettleSec = readNumberAttr(tool, "FocusSettleSec", base.FocusSettleSec, 0.05),
		HeadshotRagdollMaxStuds = readNumberAttr(tool, "HeadshotRagdollMaxStuds", base.HeadshotRagdollMaxStuds, 0.0),
		TwoHandedLongGun = readBoolAttr(tool, "TwoHandedLongGun", base.TwoHandedLongGun),
	}
end

function WeaponConfig.ComputeDistanceMultiplier(stats: WeaponStats, distanceStuds: number): number
	local dist = math.max(0.0, distanceStuds)
	local closeDist = math.max(0.0, stats.CloseRangeStuds)
	local optimalDist = math.max(closeDist + 0.01, stats.OptimalRangeStuds)
	local maxDropDist = math.max(optimalDist + 0.01, stats.MaxDropoffRangeStuds)

	if dist <= closeDist then
		return stats.CloseRangeDamageMult
	elseif dist <= optimalDist then
		local t = (dist - closeDist) / (optimalDist - closeDist)
		return stats.CloseRangeDamageMult + (1.0 - stats.CloseRangeDamageMult) * t
	elseif dist <= maxDropDist then
		local t = (dist - optimalDist) / (maxDropDist - optimalDist)
		return 1.0 + (stats.MinRangeDamageMult - 1.0) * t
	else
		return stats.MinRangeDamageMult
	end
end

function WeaponConfig.EvaluateShot(stats: WeaponStats, region: LimbRegion, distanceStuds: number): EvaluatedShot
	local distMult = WeaponConfig.ComputeDistanceMultiplier(stats, distanceStuds)
	-- Keep a mild floor on physical impact scaling so long-range hits still produce a visible flinch
	local impactMult = math.clamp(distMult, 0.45, 1.55)

	local baseLimbDmg: number
	local baseVitDmg: number
	local baseBleed: number
	local baseImpact: number

	if region == "Head" then
		baseLimbDmg = stats.LimbDamageHead
		baseVitDmg = stats.VitalityDamageHead
		baseBleed = stats.BleedRateHead
		baseImpact = stats.ImpactHead
	elseif region == "Torso" then
		baseLimbDmg = stats.LimbDamageTorso
		baseVitDmg = stats.VitalityDamageTorso
		baseBleed = stats.BleedRateTorso
		baseImpact = stats.ImpactTorso
	elseif region == "LeftArm" or region == "RightArm" then
		baseLimbDmg = stats.LimbDamageArm
		baseVitDmg = stats.VitalityDamageArm
		baseBleed = stats.BleedRateArm
		baseImpact = stats.ImpactArm
	else
		baseLimbDmg = stats.LimbDamageLeg
		baseVitDmg = stats.VitalityDamageLeg
		baseBleed = stats.BleedRateLeg
		baseImpact = stats.ImpactLeg
	end

	return {
		DistanceStuds = distanceStuds,
		DistanceMultiplier = distMult,
		LimbDamage = baseLimbDmg * distMult,
		VitalityDamage = baseVitDmg * distMult,
		BleedRate = baseBleed * distMult,
		Impact = {
			ImpactScale = baseImpact * impactMult,
			RagdollImpactScale = stats.ImpactRagdoll * impactMult,
			StepSpeed = stats.StaggerStepSpeed * math.clamp(0.75 + 0.25 * distMult, 0.70, 1.35),
			StepDuration = stats.StaggerStepDuration,
			HeadshotThrowPower = stats.HeadshotThrowPower * impactMult,
			HeadshotInstantRagdoll = stats.HeadshotInstantRagdoll,
			DistanceMultiplier = distMult,
		},
	}
end

return WeaponConfig
```

### `src/shared/WeaponAssets.luau` (321 lines)

```luau
--!strict

-- Registry of Blender-built 3D models and 1024x1024 4-map PBR decals/images uploaded via official Roblox Open Cloud Assets API
local WeaponAssets: { [string]: number } = table.freeze({
	-- Melee Weapons + 1K 4-Map PBR Family (ScrapCleaverBlade)
	ScrapCleaverBlade = 96378223391388,
	ScrapCleaverBlade_AlbedoDecal = 139280139738043,
	ScrapCleaverBlade_NormalDecal = 103150105542198,
	ScrapCleaverBlade_MetalnessDecal = 107575484938523,
	ScrapCleaverBlade_RoughnessDecal = 128568355163274,
	ScrapCleaverBlade_AlbedoImage = 113488359905038,
	ScrapCleaverBlade_NormalImage = 96887019911881,
	ScrapCleaverBlade_MetalnessImage = 102143405175944,
	ScrapCleaverBlade_RoughnessImage = 85861419873150,

	-- Batch 1: P0 Firearms + 1K 4-Map PBR Family (Firearms)
	Firearms_AlbedoDecal = 115749398196701,
	Firearms_NormalDecal = 120638686961079,
	Firearms_MetalnessDecal = 110453548448488,
	Firearms_RoughnessDecal = 132183195831077,
	Firearms_AlbedoImage = 140561880285144,
	Firearms_NormalImage = 108481747134550,
	Firearms_MetalnessImage = 121272864091898,
	Firearms_RoughnessImage = 132977187097146,
	BlockPistol = 102111606933806,
	BlockPistol_AlbedoDecal = 115749398196701,
	BlockShotgun = 131789510234403,
	BlockShotgun_AlbedoDecal = 115749398196701,
	BlockSMG = 110322293730882,
	BlockSMG_AlbedoDecal = 115749398196701,
	FrontierRifle = 77688601597528,
	FrontierRifle_AlbedoDecal = 115749398196701,

	-- Batch 2: Mutated Gore-Beast + Scrap Armor Monsters + 1K 4-Map PBR Families (MutantBeast & MonsterCarveDrops)
	MutantBeast_AlbedoDecal = 88650542877817,
	MutantBeast_NormalDecal = 87366863804243,
	MutantBeast_MetalnessDecal = 120031729463276,
	MutantBeast_RoughnessDecal = 108948793399736,
	MutantBeast_AlbedoImage = 112830457500264,
	MutantBeast_NormalImage = 113313847570865,
	MutantBeast_MetalnessImage = 106827585358960,
	MutantBeast_RoughnessImage = 107118856491934,
	MutantBeast_EmissiveImage = 79988957061012,
	Monsters_AlbedoDecal = 88650542877817,

	StalkerHound = 97788370748354,
	NocturnalAlphaHound = 97788370748354,
	RukoLurker = 79811236468443,
	CiliwungCrawler = 93963233873830,
	WendigoWalker = 133653860321144,
	CinderGoliath = 136827188118387,
	RukoLurker_AlbedoDecal = 116870233889385,
	RukoLurker_NormalDecal = 84803486368171,
	RukoLurker_MetalnessDecal = 102181428262975,
	RukoLurker_RoughnessDecal = 134709383039936,
	RukoLurker_EmissiveDecal = 120878499899897,
	RukoLurker_AlbedoImage = 74369587676729,
	RukoLurker_NormalImage = 139016028726341,
	RukoLurker_MetalnessImage = 112987042950711,
	RukoLurker_RoughnessImage = 84283743968260,
	RukoLurker_EmissiveImage = 94695840444396,
	CiliwungCrawler_AlbedoDecal = 104207486054998,
	CiliwungCrawler_NormalDecal = 104962408450766,
	CiliwungCrawler_MetalnessDecal = 119810246007883,
	CiliwungCrawler_RoughnessDecal = 97285881816459,
	CiliwungCrawler_EmissiveDecal = 132605997175741,
	CiliwungCrawler_AlbedoImage = 137129534903381,
	CiliwungCrawler_NormalImage = 121313483066413,
	CiliwungCrawler_MetalnessImage = 133564206518488,
	CiliwungCrawler_RoughnessImage = 93126002496570,
	CiliwungCrawler_EmissiveImage = 132538480811943,
	WendigoWalker_AlbedoDecal = 95091300483690,
	WendigoWalker_NormalDecal = 130179234543348,
	WendigoWalker_MetalnessDecal = 133653418213540,
	WendigoWalker_RoughnessDecal = 100744408568936,
	WendigoWalker_EmissiveDecal = 94556116574945,
	WendigoWalker_AlbedoImage = 106314655690153,
	WendigoWalker_NormalImage = 104571491510005,
	WendigoWalker_MetalnessImage = 100490873597213,
	WendigoWalker_RoughnessImage = 125586360146946,
	WendigoWalker_EmissiveImage = 119608642641141,
	CinderGoliath_AlbedoDecal = 103602226035945,
	CinderGoliath_NormalDecal = 109373195647282,
	CinderGoliath_MetalnessDecal = 77050973703689,
	CinderGoliath_RoughnessDecal = 120881157717700,
	CinderGoliath_EmissiveDecal = 101984886164585,
	CinderGoliath_AlbedoImage = 103879254922446,
	CinderGoliath_NormalImage = 139845539072996,
	CinderGoliath_MetalnessImage = 121350589900585,
	CinderGoliath_RoughnessImage = 104068362996896,
	CinderGoliath_EmissiveImage = 121851898233233,
	StalkerHound_AlbedoDecal = 116675686268340,
	StalkerHound_AlbedoImage = 105597803976081,
	StalkerHound_NormalImage = 80898992951197,
	StalkerHound_MetalnessImage = 70985391272481,
	StalkerHound_RoughnessImage = 102766973512832,
	StalkerHound_EmissiveImage = 124830959984338,

	ArmoredBehemoth = 105020996822356,
	ArmoredBehemoth_AlbedoImage = 111548781375990,
	ArmoredBehemoth_NormalImage = 101712767123734,
	ArmoredBehemoth_MetalnessImage = 99740205336917,
	ArmoredBehemoth_RoughnessImage = 74512087094731,
	ArmoredBehemoth_EmissiveImage = 75137422276023,

	MonsterCarveDrops_AlbedoDecal = 134717095210438,
	MonsterCarveDrops_NormalDecal = 70944500606679,
	MonsterCarveDrops_MetalnessDecal = 101890903789629,
	MonsterCarveDrops_RoughnessDecal = 90954625193941,
	MonsterCarveDrops_AlbedoImage = 128767948485651,
	MonsterCarveDrops_NormalImage = 86299961752012,
	MonsterCarveDrops_MetalnessImage = 104653501743028,
	MonsterCarveDrops_RoughnessImage = 122152006263052,
	MonsterCarveDrops_EmissiveImage = 107644930963268,
	StalkerSinew_T1 = 98590049117700,
	VocalSac_T1 = 90303018250675,
	StalkerSinew_T1_AlbedoDecal = 134717095210438,
	BehemothCoreShard_T2 = 137089339572500,
	CrawlerBileGland_T2 = 136778105472049,
	BehemothCoreShard_T2_AlbedoDecal = 134717095210438,
	ApexFurnaceCore_T3 = 89473663788344,
	VolcanicSlagBarrel_T3 = 126605518342029,

	-- Batch 3A: P1 Medical Items + 1K 4-Map PBR Family (MedicalGear)
	MedicalGear_AlbedoDecal = 112270127923901,
	MedicalGear_NormalDecal = 79546164109455,
	MedicalGear_MetalnessDecal = 121380136807332,
	MedicalGear_RoughnessDecal = 134232941369515,
	MedicalGear_AlbedoImage = 83340250142029,
	MedicalGear_NormalImage = 125690289714707,
	MedicalGear_MetalnessImage = 90696211490497,
	MedicalGear_RoughnessImage = 116107575972343,
	Bandage = 95335218109194,
	Bandage_AlbedoDecal = 112270127923901,
	Splint = 88011880158375,
	Splint_AlbedoDecal = 112270127923901,
	FieldMedkit = 85821825489912,
	FieldMedkit_AlbedoDecal = 112270127923901,

	-- Batch 3B & 4: Frontier & SafeShelter Compound + 1K 4-Map PBR Family (FrontierFort)
	FrontierFort_AlbedoDecal = 85565382175908,
	FrontierFort_NormalDecal = 128842786213723,
	FrontierFort_MetalnessDecal = 93954840407100,
	FrontierFort_RoughnessDecal = 124438309173119,
	FrontierFort_AlbedoImage = 127143276341186,
	FrontierFort_NormalImage = 75330249218411,
	FrontierFort_MetalnessImage = 85228149263977,
	FrontierFort_RoughnessImage = 101927698324404,
	FrontierFort_EmissiveImage = 90598721008080,
	IronWallGate = 103633704192120,
	IronWallGate_AlbedoDecal = 85565382175908,
	WatchtowerPost_Gate = 107662259127131,
	WatchtowerPost_Gate_AlbedoDecal = 85565382175908,
	IronWall_Segment = 92371916775105,
	IronWall_Segment_AlbedoDecal = 85565382175908,
	IronWall_CornerBastion = 128346755122572,
	IronWall_CornerBastion_AlbedoDecal = 85565382175908,
	ShelterMedicalStation = 128261255822867,
	ShelterMedicalStation_AlbedoDecal = 85565382175908,
	PerkBench = 95997060551902,
	PerkBench_AlbedoDecal = 85565382175908,
	ConvoyDropOffBoard = 100940582989302,
	ConvoyDropOffBoard_AlbedoDecal = 85565382175908,
	ArtisanWorkbench = 81241047408698,
	ArtisanWorkbench_AlbedoDecal = 85565382175908,
	SalvageCrate = 79749705776695,
	SalvageCrate_AlbedoDecal = 85565382175908,

	-- Batch 4: South Jakarta Rocks/Cliffs & Burlap Dummy Kit + 1K 4-Map PBR Family (JakartaRock)
	JakartaRock_AlbedoDecal = 115407646829500,
	JakartaRock_NormalDecal = 135966769698366,
	JakartaRock_MetalnessDecal = 74415865706426,
	JakartaRock_RoughnessDecal = 138450025066566,
	JakartaRock_AlbedoImage = 93576889511386,
	JakartaRock_NormalImage = 94633019474700,
	JakartaRock_MetalnessImage = 95303677442274,
	JakartaRock_RoughnessImage = 133832701790834,
	CiliwungCliffWall = 108712069915199,
	CiliwungCliffWall_AlbedoDecal = 115407646829500,
	TropicalRockOutcrop = 118715919295252,
	TropicalRockOutcrop_AlbedoDecal = 115407646829500,
	CraterBasaltSpire = 115528740980118,
	CraterBasaltSpire_AlbedoDecal = 115407646829500,
	DummyHeadSack = 86258260030137,
	DummyHeadSack_AlbedoDecal = 115407646829500,
	DummyTorsoPad = 97937615008656,
	DummyTorsoPad_AlbedoDecal = 115407646829500,

	-- Batch 5 (Milestone 2A): South Jakarta High-Rise Offices + 1K 4-Map PBR Family (JakartaHighrise)
	JakartaHighrise_AlbedoImage = 81170079444679,
	JakartaHighrise_NormalImage = 92318918161144,
	JakartaHighrise_MetalnessImage = 80023939815728,
	JakartaHighrise_RoughnessImage = 100473091125343,
	SimatupangGlassTower = 71349412867628,
	SimatupangMidOffice = 129753706119644,

	-- Batch 5 (Milestone 2A): Ciliwung 3D Bridges, Highway Gantries & Street Cover + 1K 4-Map PBR Family (JakartaInfrastructure)
	JakartaInfrastructure_AlbedoImage = 133207609184991,
	JakartaInfrastructure_NormalImage = 73160237655980,
	JakartaInfrastructure_MetalnessImage = 81652075012180,
	JakartaInfrastructure_RoughnessImage = 101943370930266,
	-- Sculta v2 bridge: 3 MeshParts (Asphalt, Concrete, Steel), each with its own 1K maps.
	-- Asphalt/Concrete albedo use Decal-derived images because their Image uploads 502 on the texture CDN.
	CiliwungHighwayBridge = 130259533459908,
	CiliwungHighwayBridge_Asphalt_AlbedoImage = 93094436732556,
	CiliwungHighwayBridge_Concrete_AlbedoImage = 108778985278067,
	CiliwungHighwayBridge_Steel_AlbedoImage = 118005517580140,
	CondetSuspensionFootbridge = 99754656289019,
	JakartaHighwaySignGantry = 99001475531636,
	WreckedTacticalPickup = 131931789775869,
	WreckedJakartaMinibus = 110397508869869,
	JakartaJerseyBarrier = 90786929393289,

	-- P1: Non-toll Jakarta road surface kit prototype + 1K PBR maps
	JakartaRoadSurfaceKit_ScultaTest = 93711664511207,
	JakartaRoadSurfaceKit_ScultaV2 = 112603791610904,
	JakartaRoadSurfaceKit_ScultaV3 = 125351752620313,
	JakartaRoadSurfaceKit_ScultaV4 = 92191681546430,
	JakartaRoadSurfaceKit_Asphalt_AlbedoImage = 120321849076075,
	JakartaRoadSurfaceKit_Asphalt_NormalImage = 98198768975332,
	JakartaRoadSurfaceKit_Asphalt_RoughnessImage = 98029470566971,
	JakartaRoadSurfaceKit_Paint_AlbedoImage = 87932443178839,
	JakartaRoadSurfaceKit_Paint_NormalImage = 122931601739792,
	JakartaRoadSurfaceKit_Paint_RoughnessImage = 116327727512271,
	JakartaRoadSurfaceKit_Asphalt_AlbedoDecal = 96008490805568,
	JakartaRoadSurfaceKit_Paint_AlbedoDecal = 105864260874101,

	-- Batch 6 (Milestone 2B): South Jakarta Ruko, Breached Kampung Houses & Gang Portals + 1K 4-Map PBR (JakartaKampungRuko)
	JakartaKampungRuko_AlbedoImage = 116725133509966,
	JakartaKampungRuko_NormalImage = 85654620154760,
	JakartaKampungRuko_MetalnessImage = 115248535980990,
	JakartaKampungRuko_RoughnessImage = 127834334724229,
	RukoRollingDoor_Enterable = 116043711431226,
	RukoRowBlock_Closed = 108749544253324,
	KampungHouse_Breached = 102815002260223,
	KampungClusterBlock = 137176915368797,
	JakartaKampungPortal = 86197696123278,

	-- Batch 7 (Milestone 2C): SmugglerCamp Outlaw Set, Tropical Banyan/Underbrush Foliage & Ring 3 Scorched Shells (JakartaFoliageAndCamp)
	JakartaFoliageAndCamp_AlbedoImage = 103508854604422,
	JakartaFoliageAndCamp_NormalImage = 97278247929050,
	JakartaFoliageAndCamp_MetalnessImage = 76636559617729,
	JakartaFoliageAndCamp_RoughnessImage = 140652574989248,
	JakartaFoliageAndCamp_EmissiveImage = 70652772007521,
	SmugglerTarpCanopy = 89417245359070,
	ContrabandCrateStack = 115196139430128,
	BurningOilDrum = 97815382350296,
	OutlawBountyBoard = 140359348929290,
	TropicalBanyanTree = 134326269089309,
	TropicalBanyanTree_V2 = 134808427395984,
	TropicalTrembesi_V3 = 125836964921517,
	TropicalKapokPalm_V4 = 106377208793199,
	TropicalUnderbrushCluster = 95775244765429,
	TropicalUnderbrush_V2 = 89531969425925,
	TropicalUnderbrush_V3 = 131986328396010,
	TropicalUnderbrush_V4 = 115919148803055,
	KampungHouse_V2 = 131186302245924,
	KampungHouse_V3 = 80156714004018,
	KampungHouse_V4 = 115272734952326,
	Ruko_V2 = 90824441620965,
	SimatupangTower_V2 = 105166652462363,
	SimatupangTower_V3 = 78037929163942,
	SimatupangMidOffice_V2 = 72381165267908,
	SimatupangMidOffice_V3 = 103141284475312,
	Ring3ScorchedShell = 122913512236565,

	-- Batch 8 (Survival Horror Balancing Batch 3): Bandit Scavenger Outfit
	BanditHeadMask = 94700667530004,
	BanditChestRig = 131345744736434,

	-- Batch 9 (TB Simatupang JORR 1:1 Modular Tollway)
	JakartaTollway_AlbedoDecal = 108074245138264,
	JakartaTollway_AlbedoImage = 94202554123741,
	JakartaTollway_NormalImage = 114330189239163,
	JakartaTollway_MetalnessImage = 105433459906409,
	JakartaTollway_RoughnessImage = 83374888566294,
	TollwayDeck_Straight32 = 74118574926625,
	TollwayElevated_PierT = 99316619201219,
	TollwayRetainingWall_32 = 125264369255588,
	TollwaySoundBarrier_16 = 136445377718074,
	TollwayTwinLamp_PJU = 103435409589323,
	TollwayGuardrail_WBeam16 = 94071338172119,
	TollwayTollGate_GTO = 76197229499459,
	TollwayPedestrianJPO_Bridge = 120933143500570,
	TollwayVMS_Gantry = 123567028203559,
	TollwayKM_Post = 70401051785416,

	-- Batch 10 (South Jakarta 6-Site Street View & DEMNAS 8m Corridor Structures, 1:1 Stud Scale)
	UnderpassPortal_TwinChevron = 104531086582981,
	TrenchWall_CurvedPrecast32 = 105812263329341,
	TunnelBox_Interior32 = 94353359781740,
	CiliwungBridge_Parapet32 = 139733268272704,
	Overpass_CrossGirder_TPier = 78155967773539,
	TapalKuda_CurvedRamp_Seg = 88707236291061,
	TollwayMedian_DualJersey32 = 119613438008293,

	-- Batch 11: 1K Seamless Terrain PBR Overrides (MaterialService MaterialVariants)
	JakartaTerrain_Grass_AlbedoImage = 138817859377254,
	JakartaTerrain_Grass_NormalImage = 82415840015586,
	JakartaTerrain_Grass_RoughnessImage = 116442056636203,
	JakartaTerrain_LeafyGrass_AlbedoImage = 84980144017248,
	JakartaTerrain_LeafyGrass_NormalImage = 78786682367380,
	JakartaTerrain_LeafyGrass_RoughnessImage = 110776485146695,
	JakartaTerrain_Ground_AlbedoImage = 138378949832165,
	JakartaTerrain_Ground_NormalImage = 128054874027742,
	JakartaTerrain_Ground_RoughnessImage = 86010911107667,
	JakartaTerrain_Rock_AlbedoImage = 73383724117846,
	JakartaTerrain_Rock_NormalImage = 71087035884580,
	JakartaTerrain_Rock_RoughnessImage = 139769672646289,
	JakartaTerrain_Basalt_AlbedoImage = 116551187646395,
	JakartaTerrain_Basalt_NormalImage = 94932944638413,
	JakartaTerrain_Basalt_RoughnessImage = 71057407537493,
	JakartaTerrain_Mud_AlbedoImage = 95762904846710,
	JakartaTerrain_Mud_NormalImage = 86758116447534,
	JakartaTerrain_Mud_RoughnessImage = 138690648376835,
	JakartaTerrain_CrackedLava_AlbedoImage = 80362348195876,
	JakartaTerrain_CrackedLava_NormalImage = 135406178980012,
	JakartaTerrain_CrackedLava_RoughnessImage = 130009349228872,
})

return WeaponAssets
```

### `src/shared/survival/MeleeConfig.luau` (249 lines)

```luau
--!strict

export type MeleeAttackMode = "Quick" | "HeavySlam" | "HeavyWhirlwind"

export type FreeFlowSettings = {
	DetectionRangeStuds: number,
	InputDotThreshold: number,
	CameraDotThreshold: number,
	QuickStopDistanceStuds: number,
	HeavyStopDistanceStuds: number,
	MinDashTriggerStuds: number,
	DashSpeedStuds: number,
	MinDashTimeSec: number,
	MaxDashTimeSec: number,
	HeavyCooldownMult: number,
	HeavySlamDamageMult: number,
	HeavyWhirlwindDamageMult: number,
	HeavyKnockbackMult: number,
	WhirlwindRangeBonusStuds: number,
	WhirlwindMaxTargets: number,
}

export type MeleeWeaponStats = {
	WeaponId: string,
	DisplayName: string,
	BladeLengthStuds: number,
	LimbDamage: number,
	VitalityDamage: number,
	BleedRate: number,
	RangeStuds: number,
	ConeHalfAngleDeg: number,
	CooldownSec: number,
	ComboWindowSec: number,
	ComboMultipliers: { number },
	TearPower: number,
	WeakpointBonusMult: number,
	KnockbackSpeed: number,
}

local MeleeConfig = {}

MeleeConfig.MeleeTagAttribute = "IsMeleeBlade"
MeleeConfig.DefaultWeaponId = "ScrapCleaverBlade"

-- Free-Flow targeting, gap-closer dash, and Heavy Slam / 360 Whirlwind parameters
MeleeConfig.FreeFlow = table.freeze({
	DetectionRangeStuds = 22.0,
	InputDotThreshold = 0.15,
	CameraDotThreshold = 0.45,
	QuickStopDistanceStuds = 4.2,
	HeavyStopDistanceStuds = 3.8,
	MinDashTriggerStuds = 1.0,
	DashSpeedStuds = 54.0,
	MinDashTimeSec = 0.12,
	MaxDashTimeSec = 0.28,
	HeavyCooldownMult = 1.42,
	HeavySlamDamageMult = 1.45,
	HeavyWhirlwindDamageMult = 1.25,
	HeavyKnockbackMult = 1.75,
	WhirlwindRangeBonusStuds = 1.5,
	WhirlwindMaxTargets = 6,
}) :: FreeFlowSettings

-- Attack speed scales purely from blade length (no physical part mass): shorter blades swing faster, longer blades slower
MeleeConfig.LengthSpeedScaling = table.freeze({
	ReferenceLengthStuds = 3.0,
	DurationSlopePerStud = 0.14,
	MinDurationMult = 0.68,
	MaxDurationMult = 1.55,
})

MeleeConfig.Presets = table.freeze({
	ScrapCleaverBlade = table.freeze({
		WeaponId = "ScrapCleaverBlade",
		DisplayName = "Scrap Cleaver Blade",
		BladeLengthStuds = 3.0,
		LimbDamage = 15,
		VitalityDamage = 7,
		BleedRate = 0.5,
		RangeStuds = 7.5,
		ConeHalfAngleDeg = 48,
		CooldownSec = 0.56,
		ComboWindowSec = 1.4,
		ComboMultipliers = table.freeze({ 1.0, 1.0, 1.10 }),
		TearPower = 20,
		WeakpointBonusMult = 1.15,
		KnockbackSpeed = 6.5,
	}) :: MeleeWeaponStats,

	TacticalHatchet = table.freeze({
		WeaponId = "TacticalHatchet",
		DisplayName = "Tactical Hatchet",
		BladeLengthStuds = 2.15,
		LimbDamage = 14,
		VitalityDamage = 7,
		BleedRate = 0.75,
		RangeStuds = 6.6,
		ConeHalfAngleDeg = 44,
		CooldownSec = 0.44,
		ComboWindowSec = 1.35,
		ComboMultipliers = table.freeze({ 1.0, 1.05, 1.18 }),
		TearPower = 24,
		WeakpointBonusMult = 1.25,
		KnockbackSpeed = 5.8,
	}) :: MeleeWeaponStats,
})

local function readNumberAttr(tool: Tool, attrName: string, fallback: number, minVal: number?): number
	local raw = tool:GetAttribute(attrName)
	local val = if typeof(raw) == "number" and raw == raw and math.abs(raw) < math.huge then raw else fallback
	if minVal ~= nil then
		return math.max(minVal, val)
	end
	return val
end

local function readStringAttr(tool: Tool, attrName: string, fallback: string): string
	local raw = tool:GetAttribute(attrName)
	if typeof(raw) == "string" and raw ~= "" then
		return raw
	end
	return fallback
end

local SPECIAL_MELEE_IDS: { [string]: boolean } = table.freeze({
	Greatsword = true,
	Warhammer = true,
	Halberd = true,
	TwinKatanas = true,
})

function MeleeConfig.IsMeleeBlade(instance: Instance?): boolean
	if not instance or not instance:IsA("Tool") then
		return false
	end
	return instance:GetAttribute(MeleeConfig.MeleeTagAttribute) == true
		or instance.Name == MeleeConfig.DefaultWeaponId
end

function MeleeConfig.IsSpecialMeleeBlade(instance: Instance?): boolean
	if not instance or not instance:IsA("Tool") then
		return false
	end
	if instance:GetAttribute("IsBallisticGun") == true then
		return false
	end
	local wId = instance:GetAttribute("WeaponId")
	return typeof(wId) == "string" and SPECIAL_MELEE_IDS[wId] == true
end

-- True for both standard melee blades and the 4 special melee weapons (used by Duel lock-on & mobile clusters).
function MeleeConfig.IsDuelBlade(instance: Instance?): boolean
	return MeleeConfig.IsMeleeBlade(instance) or MeleeConfig.IsSpecialMeleeBlade(instance)
end

function MeleeConfig.GetPreset(presetId: string?): MeleeWeaponStats
	if presetId then
		local found = (MeleeConfig.Presets :: { [string]: MeleeWeaponStats })[presetId]
		if found then
			return found
		end
	end
	return MeleeConfig.Presets.ScrapCleaverBlade
end

function MeleeConfig.MeasureToolBladeLength(tool: Tool): number?
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return nil
	end
	local handlePos = handle.Position
	local maxReach = 0.0
	for _, desc in tool:GetDescendants() do
		if desc:IsA("BasePart") and desc ~= handle then
			local halfSpan = 0.5 * math.max(desc.Size.X, desc.Size.Y, desc.Size.Z)
			local reach = (desc.Position - handlePos).Magnitude + halfSpan
			if reach > maxReach then
				maxReach = reach
			end
		end
	end
	if maxReach <= 0.6 then
		return nil
	end
	return math.clamp(maxReach - 0.50, 0.8, 10.0)
end

function MeleeConfig.GetLengthDurationMult(bladeLengthStuds: number): number
	local cfg = MeleeConfig.LengthSpeedScaling
	local raw = 1.0 + (bladeLengthStuds - cfg.ReferenceLengthStuds) * cfg.DurationSlopePerStud
	return math.clamp(raw, cfg.MinDurationMult, cfg.MaxDurationMult)
end

function MeleeConfig.GetEffectiveCooldown(stats: MeleeWeaponStats): number
	return stats.CooldownSec * MeleeConfig.GetLengthDurationMult(stats.BladeLengthStuds)
end

function MeleeConfig.ApplyAttributesToTool(tool: Tool, presetId: string?)
	local stats = MeleeConfig.GetPreset(presetId or tool.Name)
	tool:SetAttribute(MeleeConfig.MeleeTagAttribute, true)
	tool:SetAttribute("WeaponId", stats.WeaponId)
	tool:SetAttribute("BladeLengthStuds", stats.BladeLengthStuds)
	tool:SetAttribute("LimbDamage", stats.LimbDamage)
	tool:SetAttribute("VitalityDamage", stats.VitalityDamage)
	tool:SetAttribute("BleedRate", stats.BleedRate)
	tool:SetAttribute("RangeStuds", stats.RangeStuds)
	tool:SetAttribute("ConeHalfAngleDeg", stats.ConeHalfAngleDeg)
	tool:SetAttribute("CooldownSec", stats.CooldownSec)
	tool:SetAttribute("ComboWindowSec", stats.ComboWindowSec)
	tool:SetAttribute("TearPower", stats.TearPower)
	tool:SetAttribute("WeakpointBonusMult", stats.WeakpointBonusMult)
	tool:SetAttribute("KnockbackSpeed", stats.KnockbackSpeed)
end

function MeleeConfig.ReadFromTool(tool: Tool): MeleeWeaponStats
	local idAttr = tool:GetAttribute("WeaponId")
	local base = MeleeConfig.GetPreset(if typeof(idAttr) == "string" then idAttr else tool.Name)
	local rawLenAttr = tool:GetAttribute("BladeLengthStuds")
	local bladeLen = if typeof(rawLenAttr) == "number" and rawLenAttr == rawLenAttr and rawLenAttr > 0
		then math.clamp(rawLenAttr, 0.8, 10.0)
		else (MeleeConfig.MeasureToolBladeLength(tool) or base.BladeLengthStuds)
	return {
		WeaponId = readStringAttr(tool, "WeaponId", base.WeaponId),
		DisplayName = base.DisplayName,
		BladeLengthStuds = bladeLen,
		LimbDamage = readNumberAttr(tool, "LimbDamage", base.LimbDamage, 0),
		VitalityDamage = readNumberAttr(tool, "VitalityDamage", base.VitalityDamage, 0),
		BleedRate = readNumberAttr(tool, "BleedRate", base.BleedRate, 0),
		RangeStuds = readNumberAttr(tool, "RangeStuds", base.RangeStuds, 2.0),
		ConeHalfAngleDeg = readNumberAttr(tool, "ConeHalfAngleDeg", base.ConeHalfAngleDeg, 10.0),
		CooldownSec = readNumberAttr(tool, "CooldownSec", base.CooldownSec, 0.2),
		ComboWindowSec = readNumberAttr(tool, "ComboWindowSec", base.ComboWindowSec, 0.5),
		ComboMultipliers = base.ComboMultipliers,
		TearPower = readNumberAttr(tool, "TearPower", base.TearPower, 0),
		WeakpointBonusMult = readNumberAttr(tool, "WeakpointBonusMult", base.WeakpointBonusMult, 1.0),
		KnockbackSpeed = readNumberAttr(tool, "KnockbackSpeed", base.KnockbackSpeed, 0),
	}
end

function MeleeConfig.GetToolAttackDurationMult(tool: Tool?): number
	if not tool then
		return 1.0
	end
	local stats = MeleeConfig.ReadFromTool(tool)
	return MeleeConfig.GetLengthDurationMult(stats.BladeLengthStuds)
end

return table.freeze(MeleeConfig)
```

### `src/shared/survival/BackpackConfig.luau` (580 lines)

```luau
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

local BackpackConfig = {}

BackpackConfig.MaxHotbarSlots = 3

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
		RoleTag = "GREATSWORD // SOLAR",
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
		RoleTag = "WARHAMMER // PYRO",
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
		RoleTag = "HALBERD // STORM",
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
		RoleTag = "DUAL BLADE // ASTRAL",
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
})

BackpackConfig.Materials = table.freeze({
	ScrapReceiver_T1 = table.freeze({
		MaterialId = "ScrapReceiver_T1",
		DisplayName = "Scrap Receiver & Parts",
		Tier = 1,
		SellGold = 22,
		Description = "Milled steel receiver housing and pins pried from urban salvage crates.",
		OriginKind = "City",
		OriginHint = "Focus Scan [C] Salvage Crate: Ruko Pasar Minggu, Wrecked Pickup, or Bandit Rob.",
	}) :: LootMaterialDef,
	TemperedSpring_T1 = table.freeze({
		MaterialId = "TemperedSpring_T1",
		DisplayName = "Tempered Spring Set",
		Tier = 1,
		SellGold = 26,
		Description = "High-tension recoil springs and firing pins recovered from city caches.",
		OriginKind = "City",
		OriginHint = "Focus Scan [C] Salvage Crate: Breached Kampung 2F Houses & Wrecked Minibus.",
	}) :: LootMaterialDef,
	SalvagedPowder_T1 = table.freeze({
		MaterialId = "SalvagedPowder_T1",
		DisplayName = "Salvaged Propellant",
		Tier = 1,
		SellGold = 24,
		Description = "Dry nitrocellulose propellant canister used for pressing ammunition and acid charges.",
		OriginKind = "City",
		OriginHint = "Focus Scan [C] Salvage Crate: Contraband Bridge Crates & Tactical Pickups.",
	}) :: LootMaterialDef,
	HeavyAlloyBarrel_T2 = table.freeze({
		MaterialId = "HeavyAlloyBarrel_T2",
		DisplayName = "Heavy .50 Barrel Blank",
		Tier = 2,
		SellGold = 64,
		Description = "Thick fluted alloy barrel tube salvaged from military convoy wrecks in high-danger rings.",
		OriginKind = "City",
		OriginHint = "Focus Scan [C] High-Risk Crate: Ring 2 Highway Bridges & Ring 3 Scorched Shells.",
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
		DisplayName = "SHD Tactical Vest",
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
```

### `src/shared/WeaponsController/AnimBridge.luau` (46 lines)

```luau
--!strict
-- Deterministic execution bridge so weapon animations & ready stances always apply cleanly
-- right after ALS + ProceduralGait on the exact same PreSimulation frame (zero race, zero fighting).
local AnimBridge = {}

local handlers = setmetatable({}, { __mode = 'k' })
local duelHandlers = setmetatable({}, { __mode = 'k' })

function AnimBridge.register(character, fn)
	handlers[character] = fn
end

function AnimBridge.unregister(character, fn)
	if not fn or handlers[character] == fn then
		handlers[character] = nil
	end
end

function AnimBridge.registerDuel(character, fn)
	duelHandlers[character] = fn
end

function AnimBridge.unregisterDuel(character, fn)
	if not fn or duelHandlers[character] == fn then
		duelHandlers[character] = nil
	end
end

function AnimBridge.getOverrideWeight(character)
	return math.clamp(character:GetAttribute('WeaponOverrideWeight') or 0, 0, 1)
end

function AnimBridge.applyAfterALS(character, dt)
	local dfn = duelHandlers[character]
	if dfn and (character:GetAttribute('DuelLockedOn') == true or character:GetAttribute('SurvivalDuelLockedOn') == true) then
		dfn(dt)
		return
	end
	local fn = handlers[character]
	if fn then
		fn(dt)
	end
end

return AnimBridge
```

### `src/shared/WeaponsController/AnimData/AnimFrames_Greatsword.luau` (479 lines)

```luau
--!strict
-- Frame 60 fps untuk Greatsword (digenerate). k = nama joint, v = nilai per frame.
return {
["GS_1@Greatsword"] = { base = "GS_1", dur = 0.6944, set = {activeStart = 0.396, activeEnd = 0.618, waveAt = 0.455, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootRoll","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistRoll","WaistYaw"}, v = {
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,0,0,-0.22,-18,0,-3.3,-0,-4},
{7.7,2.4,-8.5,43.9,44.3,-21,20.2,-45.9,23.9,-12.1,-71.2,-4.7,35.7,-2.4,3.3,20,29.7,-12.3,4.5,50.4,20.9,17.4,-15.8,-47.2,30.3,11.3,73.7,21.8,42.5,-3.3,-2.5,-0.1,0.011,-0.222,-18.8,0.01,-3.1,-0.1,-4.8},
{7.2,3.3,-9.4,44,44.3,-23.1,21.5,-45.5,22.8,-11.8,-72,-4.7,36.6,-2.4,2.6,23.6,30.3,-11.1,4.9,51.5,22.7,16.9,-14.5,-50,30.3,11.7,74.5,24.2,38.9,-5.4,-2,-0.4,0.039,-0.228,-20.8,0.038,-2.4,-0.4,-6.9},
{6.4,4.8,-10.7,45.4,44,-26,23.5,-44.5,20.4,-12.4,-73,-4.7,39.8,-2.2,1.6,28.8,31,-9.3,5.2,52.8,24.9,15.9,-12.5,-53.6,30,12.5,75.8,29.4,33.5,-9.4,-1.2,-0.9,0.081,-0.237,-23.8,0.078,-1.5,-0.9,-10},
{5.3,6.8,-12.1,50.6,43.4,-29.3,25.8,-42.8,15.1,-14.7,-73.5,-4,49.8,-1.1,0.4,35.1,31.6,-7,5.2,53.2,27.2,14.3,-10.2,-57.4,30.4,13.9,78,38.8,29,-14.2,-0.3,-1.4,0.131,-0.248,-27.4,0.126,-0.4,-1.4,-13.8},
{3.7,9,-13.2,62.1,42,-32.3,28.4,-40.2,6.2,-17.6,-72.3,-2.7,68.3,2,-0.9,41.8,31.9,-4.4,4.9,50.2,29.3,12.1,-7.6,-60.8,34.2,15.9,81.1,51.4,29.2,-16.8,0.7,-2,0.186,-0.26,-31.3,0.179,0.9,-2,-17.9},
{1.9,11.5,-13.7,79.3,39.8,-34.6,30.9,-36.6,-4.3,-21.1,-68.8,-0.8,84.6,6.8,-2.3,48.6,32.1,-1.9,4.3,43.4,31,9.7,-5.1,-63.8,41.8,18.4,83.6,65.8,33.2,-16.7,1.7,-2.6,0.24,-0.271,-35.2,0.231,2.1,-2.6,-21.9},
{-0.2,13.9,-13.6,96.5,36.7,-35.7,33.2,-32.2,-11.7,-26,-64.1,1.1,90,11.8,-3.5,54.7,32.2,0.5,3.4,36.7,32.3,7.2,-2.8,-66,50.2,19.6,83.5,77.9,36.7,-16.1,2.6,-3.2,0.289,-0.282,-38.7,0.278,3.2,-3.2,-25.6},
{-2.3,16.1,-12.9,108.6,33,-35.6,35,-27.4,-13.8,-30.6,-58.7,2.3,90,15.8,-4.4,59.6,32.1,2.3,2.5,33.5,33.2,5,-1,-67.6,57.6,18,81.6,83.9,37.2,-16.2,3.3,-3.6,0.329,-0.291,-41.6,0.316,4.1,-3.6,-28.6},
{-4.2,17.6,-12,116.4,29.7,-34.9,36.2,-23.4,-12.5,-34,-54.2,2.8,90,18.6,-5.1,62.9,32.1,3.5,1.9,34.2,33.7,3.5,0.2,-68.6,62.7,15.2,79.7,85.2,32.4,-20.4,3.8,-3.9,0.355,-0.296,-43.4,0.341,4.6,-3.9,-30.5},
{-4.9,18.2,-11.6,120.8,28.4,-34.5,36.7,-21.8,-10.5,-36.3,-52,2.9,90,20.4,-5.3,64,32.1,4,1.7,36.5,33.9,3,0.7,-68.9,65.7,11.8,77.8,85.3,22.5,-30.8,4,-4,0.364,-0.298,-44.1,0.35,4.8,-4,-31.2},
{-4.4,18.3,-11.9,120.8,28.7,-35.1,37.1,-22.4,-9.3,-37.6,-50.8,2.7,89.9,20.8,-5.3,65,32,4,1.6,34.6,34.2,2.7,1.1,-69.1,68.7,6.4,76.4,84,19.1,-32.6,4,-4,0.364,-0.301,-44.7,0.35,4.8,-4,-31.7},
{-3.4,18.7,-12.4,119.9,29.5,-36.5,37.9,-23.6,-9.1,-38.4,-49.5,2.6,89.9,20.7,-5.3,67.1,31.9,4,1.4,28.6,34.8,2.1,1.9,-69.7,72.1,1.6,77.2,81.8,28,-20,4,-4,0.364,-0.306,-46.1,0.35,4.8,-4,-32.9},
{-2.4,19,-12.9,122.4,30.3,-37.9,38.9,-24.8,-9.1,-38.9,-48.4,2.8,89.9,21.5,-5.3,69.3,31.8,4,1.2,23.5,35.5,1.4,2.9,-70.2,74.7,1.5,79.6,81.7,37.6,-10.4,4,-4,0.364,-0.312,-47.5,0.35,4.8,-4,-34.1},
{-1.7,19.3,-13.2,125.1,30.8,-38.8,39.5,-25.5,-8.7,-39.5,-47.3,3,89.9,22.5,-5.3,70.8,31.7,4,1.1,21.2,35.9,1,3.5,-70.6,75.9,4.8,81.1,83.1,42.7,-8.1,4,-4,0.364,-0.316,-48.4,0.35,4.8,-4,-34.9},
{1.6,17.4,-16.1,124.4,37.4,-42.4,37.9,-32.8,-7.6,-42.2,-44.3,2.8,89.9,23.3,-4.5,67.9,32.9,2.9,1.8,22.8,35.7,2.5,1.9,-71.2,75.5,8.1,80.9,84.3,45.6,-2.9,3.4,-3.6,0.345,-0.325,-46.1,0.317,4.2,-3.6,-33.9},
{10.7,9.9,-23.1,118.2,54.5,-46.9,30.3,-54.2,-0.1,-49.4,-40.2,0.4,84.8,25.9,-1,53,38.8,-3.3,4.9,37,33.8,10.6,-5.7,-72.5,70.5,10.7,79.3,78.8,46.5,10.4,0.7,-1.9,0.251,-0.372,-34.3,0.162,0.9,-1.9,-28.1},
{18.1,3.8,-20.4,106.3,60.9,-36.5,20.5,-69.5,16.8,-58.2,-40.5,-5.4,70.4,30.7,3.5,32.6,45.9,-12,7.3,66.9,29.6,20.4,-15.5,-71.3,62.2,11.5,76.8,55.6,47.2,27.3,-2.6,-0.2,0.129,-0.434,-19.3,-0.027,-3.2,-0.2,-19},
{23.4,0.3,-9.5,92.4,62.4,-17.2,10.6,-78.3,36,-63,-47.6,-12,54.1,34.2,7.8,8.9,51.8,-20.6,6.8,97.3,23.9,28.7,-25.4,-67,58.8,16.1,73.6,12.5,58.5,36.6,-5.8,0.2,0.003,-0.502,-4,-0.198,-7.1,0.2,-6.4},
{27.4,-1.9,6.1,79.4,65.7,7.3,-0.2,-83.8,49.4,-65,-57.4,-17,43.4,34.6,12.3,-18.5,55.1,-27.2,1.2,116.1,13,31.1,-36.2,-56.8,61.3,26.9,68.3,-32.5,78.9,33,-9.2,0.1,-0.137,-0.58,12.7,-0.372,-11.3,0.1,9.1},
{29.1,-2.4,19.5,70.1,71.4,26.7,-7.8,-86.7,52.6,-65.3,-66.2,-19.7,39.7,32.7,15.4,-37.6,55.1,-26.9,-8.7,124.4,-1.8,22.9,-40.1,-45.5,60.3,26.3,65.3,-52.3,89.7,24.7,-11.6,0,-0.239,-0.64,24.3,-0.479,-14.1,-0,19.9},
{28.8,-1.6,31,65,78.5,41.9,-12.4,-88.5,47.4,-61.7,-73.3,-20.7,40.9,29.9,17.3,-49,55.3,-24.9,-15.7,126.4,-11.8,16,-40.1,-38.6,51.3,10.5,65.3,-45.8,90.3,16.5,-12.9,0,-0.309,-0.688,31.3,-0.52,-15.8,-0,26.3},
{26.2,1.1,42.3,64.8,86.7,55.6,-15.3,-89.7,40,-56.1,-76.8,-20.2,44.3,27.5,18.3,-56.3,56,-23.8,-19.5,123,-16.8,12.6,-40.1,-35.6,41.1,0.8,62.1,-27.7,90.2,3,-13.7,0,-0.358,-0.724,35.8,-0.528,-16.8,-0,30.4},
{20.5,7.2,53.5,68.1,95.8,68.8,-17.4,-89.9,31.9,-50,-77.3,-18.8,48.9,25.4,18.8,-61.4,56.4,-22.7,-22,113.5,-20.3,10,-40.1,-33.5,32.5,2.7,58.3,-2,90.1,-14.2,-14.1,0,-0.387,-0.744,39,-0.525,-17.3,-0,33.2},
{19,10,55,68.4,97.8,71.8,-18.9,-89.3,24.3,-42.7,-78.7,-18.1,51.7,23.4,19,-65.1,56.2,-21.4,-23.5,99.5,-23.5,7.3,-40.1,-30.8,25.5,6,56.1,27,89.9,-32,-14.2,0,-0.398,-0.746,41.4,-0.522,-17.4,-0,35.2},
{17.7,10.8,54.4,63.9,97.8,71.8,-19.6,-88.1,20.9,-36.5,-81.4,-18.6,50.7,21.9,18.7,-66.6,56,-20.6,-23.8,85.1,-24.3,6.1,-40.1,-30.2,22.9,6.2,52.5,49.9,88.9,-50.5,-14,0,-0.391,-0.736,42.5,-0.51,-17.1,-0,35.9},
{15,11.7,54.2,59.3,98.1,71.8,-19.8,-86.3,21.7,-33.4,-83.8,-19.4,46.9,21.5,18.1,-66.9,55.8,-20,-23.5,74.9,-23.6,5.8,-40.1,-30.8,24.4,4.3,48.4,64.2,88.1,-67.1,-13.6,0,-0.373,-0.716,42.8,-0.491,-16.6,-0,35.9},
{14.2,10.3,50.5,59.5,95.4,68.1,-19.9,-83.9,21.6,-32.4,-83.4,-19.4,44.4,21.7,17.3,-66.8,55.6,-19.2,-23,66.9,-22.6,5.6,-40.1,-31.6,28.7,2.6,47.2,73.2,89,-77.3,-12.9,0,-0.349,-0.689,43,-0.467,-15.8,-0,35.7},
{13.7,8.6,45.4,66,91.7,63,-20.3,-80.9,17.5,-31.4,-79.7,-17.8,46.9,21.5,16.4,-67.4,55.1,-18.2,-22.7,57.2,-22.1,4.9,-40.1,-31.9,35.8,1.8,50.4,79.1,89.9,-80.4,-12.3,0,-0.323,-0.659,43.6,-0.438,-15,-0,35.8},
{12.8,8.6,44,74.7,90.8,61.9,-20.7,-79.4,11.6,-28.7,-76.4,-15.3,52.2,21.1,16,-68.2,54.8,-17.5,-22.8,48.7,-22.3,4.1,-40.1,-31.6,41.4,4.5,56.8,82.7,89.5,-80.8,-12,0,-0.312,-0.646,44.2,-0.425,-14.6,-0,36.1},
{12.1,9.4,44.9,78.5,91.8,63.2,-21.1,-79.2,7.7,-25.1,-76.2,-13.8,55,20.3,16,-69.1,54.7,-17.2,-23,43.6,-23.1,3.4,-40.1,-31,41.5,12.9,65.4,84.5,88.2,-81.1,-12,0,-0.312,-0.646,44.8,-0.425,-14.6,-0,36.6},
{11,10.7,46.3,74.3,93.2,65.2,-21.6,-79,8.3,-22.7,-77.4,-13.9,52.9,18.8,16,-70.4,54.7,-16.7,-23.5,38.4,-24.2,2.3,-40.1,-30,35.7,25.5,76.7,80.5,87.1,-81,-12,0,-0.312,-0.646,45.6,-0.425,-14.6,-0,37.2},
{9.7,12.2,47.8,66.3,94.9,67.4,-22.2,-78.7,12.7,-21.1,-77.8,-13.4,48.1,15.8,16,-71.7,54.6,-16.3,-23.8,34.1,-25.3,1.3,-40.1,-29,27.5,36.6,87.9,67.1,82.5,-80.7,-12,0,-0.312,-0.646,46.4,-0.425,-14.6,-0,37.9},
{8.6,13.4,49,58.3,96.2,69.1,-22.6,-78.6,18,-18.5,-76.9,-11.2,43.1,10.5,16,-72.6,54.5,-15.9,-24.1,34.6,-26.1,0.5,-40.1,-28.3,22.4,38.7,91.7,48,68.7,-77,-12,0,-0.312,-0.646,47,-0.425,-14.6,-0,38.4},
{8.8,13,48.5,49.7,95.7,68.5,-22.5,-78.4,22,-14.9,-77,-8.4,38.6,4.4,15.9,-72.5,54.5,-15.9,-24.1,38.3,-25.9,0.6,-40.1,-28.5,22.1,30.3,87.8,27.4,49.9,-63,-11.9,0,-0.311,-0.644,46.9,-0.423,-14.6,-0,38.4},
{13.4,5.5,37.4,42.7,84.9,54,-19.6,-76.8,23.6,-11.6,-78.6,-6.5,36,-0.2,15.1,-66.3,54.1,-17.9,-21.3,41.1,-19,6.2,-40.1,-33.8,24.2,17.3,82.4,11.3,35.8,-41.1,-11.3,0,-0.29,-0.616,42.5,-0.395,-13.8,-0,35.5},
{15.3,0.1,24.4,40.6,73.1,36.1,-14,-73.5,23.7,-9.7,-78.5,-5.5,35.6,-2.3,13.4,-54.2,52.3,-21.4,-14.4,42.6,-7,15.8,-40.1,-41.4,26.2,9.6,79.4,5.4,29.9,-23.3,-10.1,0,-0.248,-0.559,33.9,-0.338,-12.3,-0,29.9},
{15.1,-2.4,13.2,41.6,63.9,19.4,-6.7,-69.3,23.3,-9.5,-76.3,-5.1,35.9,-2.6,11.3,-38.4,49.1,-24.4,-3.4,44.4,6.9,26.2,-40.1,-47.5,26.8,9,79.1,8.8,30,-14.1,-8.5,0,-0.195,-0.486,22.7,-0.265,-10.4,-0,22.5},
{13.8,-2.8,4.2,42.9,57.1,4.8,1.2,-64.1,22.9,-10.1,-74,-4.9,36.2,-2.5,9,-21.3,44.8,-22.7,3,47.4,15.5,28.9,-34.8,-50.6,27.1,10.2,78.5,16.1,32.7,-9.7,-6.8,0,-0.136,-0.406,10.4,-0.186,-8.3,-0,14.6},
{12,-1.7,-2.3,43.6,52,-7,8.8,-58.2,22.8,-10.7,-72.7,-4.8,36.3,-2.4,6.8,-4.9,39.3,-18.8,4.6,50,18.8,25.5,-27.2,-50.7,28.6,10.9,76.6,21.4,36.1,-7.2,-5.1,0,-0.08,-0.33,-1.2,-0.11,-6.2,-0,7},
{9.9,0.1,-6.2,43.8,47.9,-15.2,15,-52,23,-11.1,-72,-4.7,36.1,-2.4,5,8.5,34,-15.3,4.8,51.2,20,21.2,-21,-48.8,30,11,75,23.1,38.9,-5.7,-3.7,0,-0.035,-0.267,-10.8,-0.047,-4.6,-0,0.7},
{8.3,1.6,-7.9,43.9,45,-19.5,18.9,-47.2,23.6,-11.7,-71.4,-4.7,35.8,-2.4,3.8,16.9,30.3,-13.2,4.5,50.8,20.2,18.2,-17.1,-46.6,30.4,11,74,22.4,41.5,-4.2,-2.9,0,-0.006,-0.228,-16.7,-0.008,-3.5,-0,-3.2},
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,0,0,-0.22,-18,0,-3.3,-0,-4},
}},
["GS_2@Greatsword"] = { base = "GS_2", dur = 0.7168, set = {activeStart = 0.379, activeEnd = 0.62, waveAt = 0.45, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,0,-0.22,-18,0,-3.3,-4},
{8.1,1.4,-7.8,43.6,45.7,-19.3,18.6,-47.8,26.1,-13.6,-70.1,-4.6,34.3,-2.4,3.9,16.3,30.7,-13.3,4.7,48.2,21,18.7,-17.4,-47.7,30.6,12.3,72.5,16.9,50.2,1.9,-2.9,-0.011,-0.235,-16.4,0,-3.6,-2.9},
{8.6,-0.3,-6.6,42.6,49.1,-16,15.7,-51.8,28.2,-14.8,-69.6,-4.7,32.8,-2.4,4.8,9.9,33.7,-14.8,5.8,46.2,23.3,21.9,-20.3,-51.6,31.8,14.6,72.6,10.3,59.9,6.2,-3.6,-0.042,-0.276,-11.9,0,-4.4,0.3},
{8.8,-2.2,-3.7,41,53.5,-10.2,11.5,-56.5,32.7,-16.9,-69,-4.8,30,-2.5,6,0.4,38,-17.3,7.6,43,26.5,27.4,-24.5,-56.7,32.3,22.5,75,-4.5,75.1,7.4,-4.5,-0.086,-0.336,-5.3,0,-5.5,4.8},
{8.4,-3.8,1.3,42.8,58.4,-1.5,6.3,-60.8,38.6,-18.7,-68.9,-4.2,28.3,-2.2,7.5,-11,42.9,-20.9,10.3,48.4,30.5,35.3,-29.7,-61.9,21.3,38,85.3,-30.9,87.1,0.3,-5.6,-0.14,-0.408,2.6,0,-6.9,10.3},
{7.3,-4.4,8.2,49,64,9.3,0.7,-64.1,43,-18.9,-70.9,-2.7,28.8,-1.4,9.1,-23.4,48,-25.7,13.8,67.8,35.7,46,-35.3,-66.3,-1.6,52.2,101,-61.4,90.5,-6.2,-6.9,-0.198,-0.487,11.2,0,-8.4,16.3},
{5.2,-3.2,16.8,49,70.7,21.7,-4.8,-66.5,48.6,-19.1,-73.5,-2.2,25.4,-1,10.8,-35.6,52.7,-31.3,17.2,86.2,41.5,58.2,-40.1,-69.6,-19.5,57.1,109.3,-80.5,90.5,-0.8,-8.1,-0.256,-0.564,19.7,0,-9.9,22.2},
{1.9,0.1,26.4,36.8,78.8,34.9,-9.8,-68.1,58.1,-21.1,-75.3,-3.7,15.9,-1.3,12.2,-46.8,55.6,-33.2,10.2,95,37.1,57.6,-40.1,-71.6,-29.5,56.2,110.2,-85.5,90.3,10.3,-9.2,-0.308,-0.635,27.4,0,-11.2,27.6},
{-3.3,6.4,36.3,22.7,88.3,48.2,-13.9,-69.2,66.5,-23.5,-76.4,-4.9,6.1,-1.6,13.4,-55.9,57.8,-34,3,97.1,31.6,54.7,-40.1,-72.4,-35.6,54.9,110.3,-85.7,90.2,18.7,-10.1,-0.351,-0.693,33.7,0,-12.3,32},
{-10.5,15.4,44.8,15.2,97.9,60,-16.7,-69.8,71.4,-25.4,-76.1,-4.9,0.1,-1.6,14.2,-62,59.3,-34.1,-2.4,95.8,27,51.8,-40.1,-72.6,-37.4,55.8,110.3,-85.8,89.9,25.9,-10.7,-0.38,-0.731,37.9,0,-13,35},
{-15.2,21.1,48.5,13.7,102.7,65.4,-17.6,-70.1,75.5,-26.9,-74.3,-4.4,-2.6,-1.6,14.5,-64.1,59.8,-34,-4.4,96.1,25.3,50.6,-40.1,-72.6,-38.7,60.3,110.3,-85.8,87.1,34.4,-10.9,-0.39,-0.745,39.4,0,-13.3,36},
{-17,23.5,49.6,14.9,104.4,67.3,-17.9,-70.3,76.1,-27,-75.4,-3.9,-2,-1.6,14.5,-65,60.1,-33.9,-5,103.3,24.7,50,-40.1,-72.8,-39.3,59.7,108.8,-85.6,76.2,33,-10.9,-0.39,-0.751,39.9,0,-13.3,36.5},
{-21.9,29.8,52.2,17.5,108.7,71.8,-18.6,-70.8,70.9,-25.5,-80.5,-3.3,2.5,-1.5,14.5,-66.9,60.9,-33.6,-6.5,113.6,23.2,48.8,-40.1,-73.2,-38.6,50,107,-85.5,62.1,17,-10.9,-0.39,-0.763,41,0,-13.3,37.7},
{-20.7,30.4,51.4,21.3,109,71.8,-19.4,-71.3,64.7,-25.1,-84.4,-2.4,7.9,-1.4,14.5,-69,61.7,-33.2,-8.1,118.5,21.6,47.4,-40.1,-73.5,-38.9,42.5,108.1,-85.6,56.1,3.3,-10.9,-0.39,-0.776,42.2,0,-13.3,39},
{-19.8,30.8,50.7,25,109.1,71.8,-20,-71.8,60.6,-26.2,-85.7,-1.4,11.9,-1.2,14.5,-70.7,62.4,-32.9,-9.4,118,20.4,46.3,-40.1,-73.8,-39,40.3,109.8,-85.6,56.6,-1.6,-10.9,-0.39,-0.787,43.1,0,-13.3,40},
{-19.7,30.9,50.7,27.9,109.2,71.8,-20,-72.1,57.8,-27.8,-86.4,-0.6,15,-1,14.5,-70.7,62.6,-32.9,-9.4,117.8,20.3,46.1,-40.1,-74,-37.5,38.8,110.1,-85.5,57.3,-1.5,-10.9,-0.387,-0.789,43.1,-0.002,-13.3,40},
{-7.7,18.2,45.5,30.5,100.7,60.6,-16.1,-76.6,56,-30.5,-86.6,0.8,18.4,-0.4,14.4,-60.6,63,-33.3,-3.4,120.5,25,49.2,-40.1,-74.9,-35.6,36.8,110.1,-85.3,57.5,5.9,-10.8,-0.334,-0.771,37,-0.054,-13.2,34.3},
{10.7,3.2,28,33.6,85.1,36,-9.4,-82.4,53.9,-33.4,-86.3,3.2,24,0.7,13.8,-43.8,62.9,-33.3,5.2,122,30,51.3,-40.1,-74.6,-32.7,34.8,110.1,-85.2,58.4,14.8,-10.3,-0.245,-0.729,26.8,-0.139,-12.6,24.7},
{20.5,-1.4,12.5,35.8,74.3,15.3,-2.7,-85.2,50.9,-33.5,-86.2,5,29.2,1.6,12.3,-27,60.8,-31.2,9,117.2,28.3,46.2,-38.7,-71,-29.2,34.1,110,-85,62.1,15.3,-9.2,-0.16,-0.664,16.5,-0.224,-11.3,15.2},
{28,-0.7,-1.9,35.1,63.5,-5,4.9,-84,48.1,-31.7,-87.2,4.9,30.9,1.5,9.8,-7.9,55.4,-25.2,4,108.5,17.4,31.2,-31.1,-62.7,-26.6,33.3,110,-84.1,68.8,10.9,-7.3,-0.067,-0.564,4.7,-0.325,-9,4.6},
{32.6,3.8,-10.4,33.4,53.3,-19.7,12.5,-78.5,45.5,-30.6,-88.9,4.2,30.9,1,7,10.6,49.1,-21.4,1.5,100.2,9.5,22.6,-23.5,-53.1,-24.1,31.3,110,-83.3,77.6,9.1,-5.3,0.026,-0.462,-6.9,-0.413,-6.4,-5.6},
{33.9,8.2,-12.8,32.5,45.2,-27.4,18.5,-71.4,43.6,-30,-89.9,3.6,31.3,0.6,4.6,25,44.4,-19.1,0.8,93.8,5.8,18.9,-17.5,-47,-22.2,30.5,110,-84.2,85.7,7,-3.4,0.105,-0.386,-16.2,-0.449,-4.2,-13.2},
{32.6,11.9,-12.5,32.2,37.7,-31.1,23.9,-63.1,42.9,-29.8,-90.2,2.8,31.2,0.1,2.2,37,41,-16.9,0.9,90.3,4.6,16.9,-12.1,-44,-21.6,31.4,110,-85.1,89.5,2.7,-1.6,0.181,-0.326,-24.4,-0.444,-2,-19.1},
{29.8,14.8,-10.6,31.9,30.1,-31.7,28.5,-54.2,43.2,-30.3,-90.2,2.2,29.6,-0.3,-0,46.9,38.4,-14.9,1.2,89.3,4.5,15.6,-7.5,-42.7,-22.2,33.9,110.1,-85.2,90.2,-1.4,0,0.25,-0.276,-31.5,-0.418,0,-23.7},
{26.3,16.8,-8.1,30.8,22.5,-30.1,32.2,-45.1,44.8,-32,-89.9,1.3,25.4,-0.7,-1.9,54.8,36.5,-13.3,1.4,90.7,4.7,14.6,-3.8,-42,-25.1,38.6,110.2,-85.3,90.2,-6.5,1.4,0.305,-0.238,-37.2,-0.387,1.8,-27.3},
{23.1,18,-5.8,41.2,15.8,-27.5,34.8,-37.3,39.8,-32.9,-85.5,4.4,26.3,1.7,-3.2,60.5,35,-12.3,1.6,80.5,4.8,14.1,-1.2,-41.4,-19.1,47.3,110.1,-85.3,88.9,-15,2.4,0.34,-0.213,-41.2,-0.366,2.9,-30},
{21,18.6,-4.7,67.6,12.3,-25.9,36.1,-32.9,25.3,-31.3,-75.6,13.3,37,8.3,-3.9,63.4,34.4,-11.7,1.7,48.5,5.3,13.8,0.1,-41.7,3.5,59.6,110,-85.1,84.3,-24.5,2.9,0.356,-0.201,-43.2,-0.348,3.5,-31.4},
{20.2,18.8,-4.5,86.1,11.6,-25.8,36.6,-31.8,15.3,-29.5,-68.6,20.1,45.8,13.3,-4.2,64.6,34.4,-11.4,2,19.4,6.3,13.6,0.6,-42.8,23,68,110,-85.1,78.7,-31.1,3.1,0.359,-0.199,-44,-0.329,3.8,-31.9},
{19.8,18.8,-4.8,89.9,12.4,-26.4,36.9,-32,13.1,-28.8,-66.7,22,48,14.8,-4.4,65.1,34.6,-11,2.3,7.8,7.6,13.4,0.9,-44.3,31.6,69.9,107.9,-85.2,76.8,-35.4,3.3,0.358,-0.201,-44.4,-0.307,4.1,-32.2},
{18.9,19,-5,91.2,12.6,-26.8,37.3,-31.6,11.8,-27.7,-65.9,22.9,49,15.4,-4.8,66.1,34.6,-10.5,2.6,4.1,9.1,13,1.3,-46,39.7,68.4,102.1,-85.3,79.6,-39.2,3.6,0.358,-0.202,-45.1,-0.278,4.4,-32.7},
{17.4,19.3,-4.7,92.8,11.2,-26.2,38.2,-29.2,9.8,-26.2,-65,24.2,50.8,16.3,-5.3,68,34.4,-9.9,2.8,3.1,10.3,12.6,2.2,-47.2,47.1,65.6,96.1,-85.3,84.3,-44.8,4,0.364,-0.199,-46.4,-0.25,4.8,-33.6},
{17.4,19.4,-4.6,95.1,10.9,-26.1,38.4,-29,8.2,-25.1,-63.4,25.7,52.9,17.6,-5.3,68.6,34.3,-9.9,2.9,4.8,10.5,12.6,2.4,-47.3,51.8,63.8,91.9,-85,87.6,-52.1,4,0.364,-0.199,-46.8,-0.25,4.8,-33.9},
{17.4,19.5,-4.4,98.7,10.3,-25.8,39,-28.5,8.9,-25.1,-61.2,26.3,53.5,18.7,-5.3,69.8,34.1,-10,3,10.7,10.9,12.6,3,-47.5,54.2,66.1,88.3,-80,87.7,-57.7,4,0.364,-0.199,-47.6,-0.25,4.8,-34.5},
{17.4,19.6,-4.1,99.6,9.6,-25.5,39.6,-28,12.6,-24.8,-59.1,24.2,51.9,18.1,-5.3,71.1,34,-10.1,3.1,18.9,11.4,12.5,3.6,-47.8,54.1,69.4,85,-67.5,87.7,-59.4,4,0.364,-0.199,-48.5,-0.25,4.8,-35.1},
{17.4,19.7,-3.9,93,9,-25.3,40,-27.5,18.2,-23,-58.4,18.3,48.3,14.5,-5.3,72.2,33.8,-10.1,3.2,26.7,11.7,12.5,4,-48,52.1,65.5,80.6,-53.2,89.2,-54.7,4,0.364,-0.199,-49.3,-0.25,4.8,-35.7},
{17.4,19.8,-3.6,78.3,8.6,-25,40.1,-27.3,23.8,-20,-60.6,9.7,43.3,8.5,-5.3,72.8,33.7,-10.2,3.2,34.4,11.9,12.5,4.3,-48.1,49.2,52,73.4,-38.7,90.3,-41.9,4,0.364,-0.199,-49.6,-0.25,4.8,-35.9},
{17.9,19.3,-4.7,61.3,11.5,-26.6,39.5,-29.5,27,-17,-64.9,1.9,38.5,2.6,-5,70.8,33.6,-10.1,3.2,41.5,12.2,12.4,3.5,-48,45.4,33.9,66,-21.7,89.9,-24.1,3.7,0.351,-0.199,-48.5,-0.241,4.5,-34.8},
{18.6,17.7,-7,49.4,19,-30,37.2,-35.2,27.4,-15,-68.3,-2.7,35.5,-0.9,-4,64.8,33.1,-10.1,3.2,46.7,12.9,12.3,1.2,-47.8,41.3,18.7,62.4,-4.9,85.3,-8.2,3,0.31,-0.202,-45,-0.213,3.6,-31.2},
{18.2,15,-9.7,44.5,27.4,-32.3,33.9,-40.9,26.7,-14,-69.7,-4.3,34.3,-2.1,-2.5,56.1,32.3,-10.2,3.2,49.6,14.1,12.4,-2.1,-47.5,37.6,11.2,63.4,7.9,74.3,1,1.9,0.252,-0.205,-39.9,-0.173,2.3,-26.1},
{16.6,11.5,-11.4,43.8,34.5,-32.1,30.1,-45,25.4,-13.5,-70,-4.6,34.7,-2.3,-0.9,46,31.5,-10.6,3.3,51.5,15.5,13,-5.9,-47.1,34.6,10.8,67.7,17.2,59.2,2.4,0.7,0.184,-0.209,-34,-0.126,0.8,-20.2},
{14,7.8,-11.4,44.2,39.4,-29.2,26.3,-47,23.8,-12.8,-70.3,-4.6,35.7,-2.3,0.8,36,30.7,-11.2,3.6,53,17.1,14.2,-9.7,-46.7,32.4,12.4,72.1,23.5,46.1,-0.4,-0.6,0.116,-0.213,-28.1,-0.08,-0.7,-14.2},
{11.1,4.7,-10.2,44.1,42.4,-25.2,23,-47.2,23.4,-12.1,-70.9,-4.7,35.9,-2.3,2.2,27.3,30.1,-11.9,3.9,52.4,18.6,15.7,-13,-46.4,31.4,12.3,73.7,24,41.9,-2.4,-1.6,0.058,-0.217,-23,-0.04,-2,-9.1},
{8.8,2.7,-8.8,43.9,43.9,-21.7,20.6,-46.5,23.9,-12.1,-71.1,-4.7,35.6,-2.4,3.2,21.1,29.6,-12.5,4.2,50.8,19.7,17,-15.4,-46.2,30.7,11.5,73.6,21.9,43,-2.6,-2.4,0.016,-0.219,-19.4,-0.011,-2.9,-5.4},
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.4,-12.4,-70.9,-4.6,35.4,-2.3,3.6,18.7,29.5,-12.7,4.4,50,20.2,17.6,-16.3,-46.1,30.3,11.2,73.3,21,43.9,-2.4,-2.7,0,-0.22,-18,-0,-3.3,-4},
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,0,-0.22,-18,0,-3.3,-4},
}},
["GS_3@Greatsword"] = { base = "GS_3", dur = 0.8736, set = {activeStart = 0.393, waveAt = 0.452, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,-0.22,-18,0,-3.3,-4},
{9.2,1.7,-9,43.9,47,-21.5,19.7,-49.8,25.1,-13,-70.5,-4.6,35,-2.3,3.6,18.4,31.5,-12.9,5.2,49.2,22.6,18.6,-16.3,-50.3,30.3,11.3,72.7,19.5,46.2,-1.1,-2.7,-0.249,-17.9,0.008,-3.3,-3.7},
{11.7,0.9,-11.4,43.9,53.2,-24.5,19.6,-58,25.4,-13.2,-70.4,-4.6,34.8,-2.3,3.6,17.8,36.1,-13.2,7.3,49,28.2,21.4,-16.4,-59.9,30.9,11.3,72,18.1,48.2,-0.9,-2.7,-0.324,-17.8,0.03,-3.3,-3.1},
{14,-0.6,-14.7,44.4,61,-28.6,19.4,-67.3,25.3,-13.2,-70.6,-4.5,35.2,-2.3,3.4,16.8,41.2,-13.7,10.4,49.7,34.9,25.2,-16.6,-70.9,32.2,10.8,70.3,17.5,48.7,-3.2,-2.6,-0.424,-17.6,0.061,-3.1,-2.2},
{15,-2.8,-18.4,46.4,68.8,-33.1,19.2,-75.6,24.7,-13.2,-70.8,-4.2,36.7,-2,3.2,15.8,45.7,-14.1,14.3,51.6,41.6,29.7,-16.8,-81,34.5,10.4,67.4,16.7,47,-8.5,-2.4,-0.529,-17.2,0.098,-2.9,-1.3},
{14.7,-5.3,-21.6,51,75.4,-36.9,19,-81.6,25,-14.1,-69.4,-3.4,38.5,-1.3,2.7,14.8,49.1,-14.2,18.4,53.4,47.2,34.4,-17,-89.1,38.7,11.2,63.5,12.2,46.8,-13.8,-2,-0.619,-16.9,0.135,-2.5,-0.6},
{13.4,-7.2,-23.1,57.9,79,-38.7,18.7,-84.5,26.6,-16,-66.3,-2.1,40.5,-0.2,2,14.1,50.7,-14,21.6,54.7,51,37.9,-17.3,-94,44.4,12.6,59.8,4.8,48,-18.2,-1.5,-0.675,-16.5,0.17,-1.8,-0.1},
{11.8,-7.3,-21.9,66,78.2,-37.2,18.4,-83.3,28.3,-17.8,-62.5,-0.5,42.4,1.2,0.9,13.7,50.3,-13.1,22.2,55.2,51.7,38.5,-17.6,-94.6,50.8,13.6,57.5,-1.7,49.2,-22,-0.7,-0.677,-16,0.2,-0.9,-0},
{9.6,-5.7,-18.5,72.8,73.1,-32.8,18,-77.9,29.4,-18.7,-59.2,1,43.7,2.5,-0.7,13.5,47.7,-11.8,20.5,54.4,49.5,36.5,-18,-91.4,56.7,14.1,56.7,-5.5,51.3,-23.7,0.5,-0.629,-15.4,0.233,0.6,-0.4},
{6,-3.7,-14.1,75.3,65.2,-27.1,17.5,-69,30,-19,-57.1,1.5,43.7,3,-2.8,13.4,43.7,-10.2,17.3,53.4,45.1,33,-18.5,-85.3,59.6,14.3,56.4,-4,54.1,-21.7,2.1,-0.546,-14.7,0.268,2.6,-1.1},
{0.8,-1.8,-9.9,73.1,55.2,-21.4,17,-56.6,30.9,-19.4,-55.1,1.1,41.9,2.6,-5.1,13.5,38.7,-8.8,13.8,53.1,39.1,29,-19,-76.8,59.6,15.5,56.5,3.8,57.6,-14,3.8,-0.443,-13.9,0.304,4.7,-2},
{-6.5,-0.3,-6.3,67,43.6,-16,16.5,-40.4,34.7,-20.9,-51.9,-0.2,37.4,1.8,-7.3,13.6,33,-7.7,10.5,52.3,32.3,25,-19.5,-66.6,58.6,19.1,57,17.2,61.4,0.4,5.5,-0.333,-13.1,0.337,6.7,-2.9},
{-18.7,1,-3,56.9,27.4,-10.2,16.1,-14.4,43.5,-23.8,-48.3,-2.1,29.6,0.8,-9.4,13.7,27.1,-6.8,7.6,50.6,25,21.3,-19.9,-55.5,57.8,25.1,56.8,32.6,64,16.9,7,-0.231,-12.4,0.366,8.6,-3.7},
{-23.7,1.3,-1.9,45.1,20,-7.8,15.7,-3.6,55.6,-27,-46.3,-4,20.2,0,-10.9,13.8,21.5,-6.3,5.5,49.5,18.4,18.3,-20.3,-45,58.5,31.4,54.3,44.7,64.3,28,8.2,-0.151,-11.9,0.387,10,-4.4},
{-23.5,1.2,-1.8,36.3,19,-7.5,15.6,-3.6,65.6,-29.1,-45.3,-5.2,12.9,-0.3,-11.8,13.9,17.8,-6,4.2,48.7,13.9,16.4,-20.4,-37.8,60.6,36.4,51.1,51.7,63,32,8.8,-0.105,-11.6,0.399,10.8,-4.8},
{-23.4,1.2,-1.8,32.2,18.9,-7.5,15.6,-3.6,70.9,-30.2,-44.6,-5.6,9.3,-0.4,-11.9,14.1,17.3,-6,4.1,47,13.4,16.2,-20.4,-37,63,39.5,49,55.5,61.9,32.7,8.9,-0.1,-11.8,0.4,10.9,-4.9},
{-23.3,1.4,-1.9,29.9,18.8,-7.7,16.1,-3.6,73.6,-30.7,-43.9,-5.8,7.3,-0.4,-11.9,15,17.5,-5.9,4.3,44.4,14.1,16.3,-19.9,-37.8,65.3,41.2,47.7,58,61.5,32.2,8.9,-0.104,-12.5,0.4,10.9,-5.2},
{-23.1,1.4,-1.9,27.8,18.8,-7.8,16.2,-3.6,75.9,-31.1,-43.5,-6,5.6,-0.4,-11.8,15.3,17.3,-6,4.2,43,13.7,16.2,-19.8,-37.3,67.1,42.3,46.6,59.5,61.3,32.2,8.8,-0.096,-12.7,0.393,10.8,-5.3},
{-0,-0,0,26.8,18.5,-7,15,-3.6,78.7,-31.8,-45.5,-5.9,4.6,-0.4,-9.8,12.7,8.2,-7.6,0.7,56.2,-2,10.8,-21,-12.6,63.8,42.3,45.3,53.2,58.2,35,7.4,0.075,-10.8,0.253,9,-4.2},
{-0,-0,0,27.8,18.6,-5.7,12.8,-3.6,79.9,-32.7,-51.8,-5.6,5.5,-0.4,-5.7,8.2,-0,-0,0,86.3,-9.9,8.3,-23.2,-3.6,53.8,39.3,45.5,34.2,52.1,39.9,4.3,0.313,-7.4,0.013,5.3,-2.3},
{-0,-0,0,33,32.9,-7.2,10.5,-29.2,77.4,-33.5,-60.2,-4.6,9.6,-0.2,-0.3,3.7,-0,-0,0,111.2,-12.2,7.4,-25.5,-3.6,49.9,35.1,48.4,3.3,52.2,38.9,0.2,0.422,-3.8,-0.224,0.2,-0.5},
{-0,-0,0,40.1,50.5,-9.4,8.8,-58.7,74.9,-35.8,-68,-3.1,13.5,0.2,5.9,0.8,-0,-0,0,121.2,-13.4,6.9,-27.2,-3.6,62.3,33.1,49.9,-35,58.7,28.3,-4.4,0.245,-1.2,-0.367,-5.4,0.2},
{-0,-0,0,42.9,67.6,-12.2,7.5,-84.5,74.9,-40.8,-72.7,-1.9,13.1,0.6,12.6,-0.8,-0,-0,0,121.3,9.7,20.2,-28.5,-45.8,80.7,32.4,47.9,-62,61.9,18.2,-9.4,-0.166,0.7,-0.436,-11.5,0.2},
{-0,-0,0,44.6,87.5,-17.7,5.9,-113.5,73.8,-46.2,-74.2,-0.6,11.3,0.9,22.3,-2.7,74,-33.2,5.7,120,27.9,39.9,-30.1,-81.3,88.4,33.3,46.6,-70.4,62.7,13.6,-16.7,-0.813,3.2,-0.512,-20.4,0},
{52.1,2.7,-18,49.5,96.3,-22.8,5,-126.8,68.8,-50,-75.4,0.7,11.5,1.3,27.6,-3.9,86.2,-42.7,6.1,122.7,30.9,49.6,-31,-91.4,83.6,34.8,47.9,-72.2,65.3,8.7,-20.7,-1.15,4.6,-0.562,-25.3,-0},
{52,2.6,-17.9,68.4,96.3,-22.7,5,-126.7,43.8,-43.5,-72.5,6.9,25.9,3.8,27.6,-3.9,86.2,-42.7,6.1,108.8,31,49.7,-31,-91.4,52,10.2,61.4,-50.9,67.2,-0.9,-20.7,-1.148,4.6,-0.561,-25.3,-0},
{52.4,2.1,-20.4,66.8,99.7,-25.2,5,-129.9,34.2,-38.9,-74.4,6.8,29.4,3.6,28.4,-3.9,88.7,-45.5,7.1,94.6,32.7,53.2,-31,-94.2,46.4,-1.6,56.7,-43,60.6,-8.1,-21.3,-1.202,4.6,-0.558,-26,-0},
{52.6,0.9,-24.7,69.1,104.8,-29.6,5,-134.3,30.2,-37.1,-74.2,7.6,31.5,4,29.5,-3.9,92.2,-49.9,8.7,91.8,35.1,58.5,-31,-97.8,44.4,-0.4,58.2,-36.1,60.7,-6.2,-22.1,-1.275,4.6,-0.554,-27,-0},
{52.2,0.4,-25.6,70.9,106.1,-30.6,5,-135.1,27.3,-35.5,-74.3,8.2,33.2,4.3,29.7,-3.9,93,-51.1,9.3,89.9,35.9,60.1,-31,-98.7,42.6,1.6,60.1,-33.1,65,-4.4,-22.3,-1.291,4.6,-0.55,-27.2,-0},
{51.9,0.8,-23.5,72.1,104.3,-28.5,5,-133.4,24.9,-34.2,-74.4,8.6,34.5,4.5,29.2,-3.9,91.7,-49.5,9.1,87,35.5,58.5,-31,-97.7,41.7,2.5,60.9,-30.9,68.1,-4.5,-21.9,-1.262,4.6,-0.546,-26.8,-0},
{51.3,1.5,-20.4,72.3,101.1,-25.2,5,-130.2,23.2,-33.2,-74.3,8.8,35.2,4.5,28.4,-3.9,89.3,-46.5,8.4,83.2,34.4,55.2,-31,-95.5,41.9,2.5,60.6,-29.3,69.7,-6,-21.3,-1.209,4.6,-0.541,-26,-0},
{50.4,2,-17.7,72.1,97.7,-22.4,5,-126.7,22.1,-32.5,-74.1,8.8,35.5,4.5,27.5,-3.9,86.7,-43.6,7.7,79.5,33.1,51.9,-31,-93.1,42.4,2.2,60.1,-27.8,70.4,-7.4,-20.6,-1.152,4.6,-0.537,-25.2,-0},
{49.6,2.2,-15.8,71.7,95.2,-20.5,5,-123.9,21.2,-31.9,-73.9,8.7,35.6,4.4,26.8,-3.9,84.6,-41.5,7.1,76.2,32.1,49.4,-31,-91,43,1.9,59.6,-26.4,70.6,-8.3,-20.1,-1.107,4.6,-0.533,-24.5,-0},
{48.9,2.3,-14.9,71.6,93.8,-19.5,5,-122.2,20.4,-31.2,-73.9,8.7,35.9,4.4,26.3,-3.9,83.4,-40.3,6.8,73.8,31.5,48.1,-31,-89.8,43.5,1.5,59.3,-25.1,70.4,-9,-19.7,-1.081,4.6,-0.53,-24.1,-0},
{48.7,2.3,-14.6,72.1,93.4,-19.2,5,-121.7,19.5,-30.4,-74,8.8,36.4,4.5,26.2,-3.9,83,-40,6.9,72.4,31.5,47.8,-31,-89.5,44,1,58.9,-23.8,69.5,-9.8,-19.6,-1.074,4.6,-0.527,-24,-0},
{48.7,2.2,-14.8,73,93.9,-19.4,5,-122.1,18.7,-29.8,-74,9.1,36.9,4.7,26.3,-3.9,83.4,-40.3,7.1,71.8,31.9,48.4,-31,-90,44.5,0.5,58.7,-22.3,68.2,-10.7,-19.7,-1.08,4.6,-0.525,-24.1,-0},
{48.8,2.1,-15.3,74,94.8,-20,5,-123,18.1,-29.3,-73.8,9.4,37.4,4.9,26.5,-3.9,84.1,-41.1,7.4,71.6,32.4,49.3,-31,-90.8,44.9,0.3,58.7,-20.9,66.9,-11.5,-19.9,-1.095,4.6,-0.525,-24.3,0},
{48.6,1.7,-16.5,74.4,95.8,-21.5,5.3,-123.7,17.7,-28.8,-73.9,9.5,37.7,4.9,26.6,-3.6,84.6,-41.9,8.4,70.4,33.7,50.7,-30.7,-92,45.2,1,59,-21.5,67.5,-11.6,-19.9,-1.104,4.1,-0.516,-24.4,0},
{47.8,1,-18.5,73.7,96.6,-24,6,-123.5,17.6,-28.1,-74.3,9.3,37.7,4.8,26.3,-2.7,84.5,-42.5,10.1,67.3,35.8,52.2,-30,-93.4,45.6,3,59.5,-25.3,70.8,-10.8,-19.7,-1.101,3.1,-0.496,-24.1,0.1},
{46.4,-0,-20.9,73.8,97,-27.1,7,-122.6,18,-27.5,-73.7,9.1,37.8,4.7,25.8,-1.5,83.7,-42.6,12.3,65.4,38.3,53.4,-29,-94.5,46.6,3.5,59.4,-26.2,70.3,-11.8,-19.3,-1.084,1.6,-0.468,-23.6,0.2},
{44.6,-1.1,-23.2,73.3,97,-30.5,8.2,-120.8,18.9,-26.5,-72.3,8.3,38,4.5,25,-0,82.2,-41.9,14.5,64,40.8,53.9,-27.8,-95.4,47.2,2.9,58.7,-23.1,65.8,-14.3,-18.7,-1.055,-0.3,-0.433,-22.9,0.3},
{42.5,-2.2,-25.4,69.2,96.5,-33.6,9.5,-118.4,20.6,-23.8,-71.4,6.1,37.9,3.4,23.9,1.6,79.9,-40.2,16.3,59.6,42.8,53.2,-26.5,-95.7,46.3,4.1,58.4,-20.5,64.1,-15.7,-18,-1.015,-2.3,-0.395,-21.9,0.3},
{40.3,-3.1,-27.1,62.6,95.6,-36.4,10.8,-115.4,23,-20.1,-70.8,2.8,37.5,1.7,22.7,3.4,77,-37.8,17.5,54.2,44.3,51.4,-25.2,-95.4,44.4,5.8,58.5,-16,62.8,-16.6,-17,-0.969,-4.3,-0.355,-20.8,0.4},
{38,-3.7,-28,55.4,94.2,-38.3,12.1,-111.9,25.4,-16.8,-70.6,-0.5,36.7,0,21.4,5.1,73.6,-34.9,17.8,49.8,45,48.7,-23.9,-94.4,42.4,7.1,58.8,-9.3,60.1,-17.2,-16.1,-0.917,-6.3,-0.315,-19.6,0.3},
{35.8,-3.9,-28.2,49.4,92.1,-39.3,13.2,-108.1,27.1,-14.4,-71.2,-2.8,35.6,-1.3,20,6.7,69.9,-31.9,17.4,46.9,45,45.5,-22.8,-92.9,40.4,8.2,60,-3.2,57.9,-16.3,-15,-0.863,-8.1,-0.277,-18.3,0.2},
{33.9,-3.7,-27.3,45.7,89.4,-39.1,14.2,-104,27.6,-13.3,-71.6,-4,34.7,-2,18.6,8.2,66.2,-29,16.5,45.9,44.3,42.1,-21.8,-90.6,38.4,8.7,62,2.1,55.9,-14.4,-13.9,-0.806,-9.5,-0.244,-17,-0.1},
{31.4,-3,-25.1,44,84.9,-37.5,15.1,-98.3,27.3,-13,-71.5,-4.5,34.3,-2.3,16.6,9.8,61.6,-25.7,14.8,45.9,42.5,37.9,-20.9,-86.9,36,8.8,64.6,6.7,53.8,-11.7,-12.5,-0.73,-11,-0.207,-15.2,-0.5},
{28.2,-2,-21.9,43.5,78.6,-34.7,16.1,-90.7,26.6,-13,-71.2,-4.6,34.3,-2.4,14.2,11.6,55.9,-22.2,12.6,46.4,39.7,33.1,-19.9,-81.4,33.5,8.9,67.4,10.8,51.7,-8.7,-10.6,-0.635,-12.5,-0.165,-13,-1.1},
{24.3,-0.9,-18.4,43.5,71.1,-31.4,17.1,-81.6,26,-12.9,-71,-4.6,34.5,-2.4,11.5,13.5,49.6,-19.1,10.3,47.1,35.9,28.5,-18.9,-74.4,31.8,9.5,69.7,13.9,49.7,-5.9,-8.6,-0.53,-14,-0.121,-10.5,-1.8},
{19.8,0.1,-14.9,43.7,63.2,-28,18,-71.5,25.6,-13,-70.7,-4.6,34.7,-2.4,8.8,15.3,43.4,-16.6,8.2,47.9,31.5,24.5,-18,-66.5,30.8,10.2,71.2,16.3,48.1,-3.7,-6.6,-0.426,-15.4,-0.079,-8.1,-2.5},
{15.1,1,-11.8,43.9,55.4,-24.7,18.8,-61.3,25.3,-13,-70.5,-4.6,34.9,-2.3,6.5,16.8,37.5,-14.7,6.5,48.5,27,21.2,-17.2,-58.3,30.2,10.8,72.1,18.1,46.9,-2.2,-4.9,-0.333,-16.6,-0.043,-5.9,-3.2},
{10.8,1.6,-9.5,44,48.7,-22,19.4,-52.3,25.1,-13,-70.4,-4.6,35,-2.3,4.7,18,32.6,-13.4,5.2,48.9,22.9,18.9,-16.6,-51,30,11.1,72.7,19.2,46.1,-1.5,-3.5,-0.263,-17.5,-0.016,-4.3,-3.7},
{8.2,2,-8.3,44,44.8,-20.4,19.7,-46.7,24.9,-12.8,-70.5,-4.6,35.1,-2.3,3.7,18.6,29.8,-12.8,4.4,49.3,20.5,17.7,-16.3,-46.6,30,11.3,72.9,19.9,45.4,-1.5,-2.8,-0.224,-18,-0.001,-3.4,-4},
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,-0.22,-18,0,-3.3,-4},
}},
["GROUND_SLAM@Greatsword"] = { base = "GROUND_SLAM", dur = 1.0752, set = {activeStart = 0.477, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,-0.22,-18,0,-3.3,-4},
{9.3,1.6,-9.1,43.9,47.8,-21.3,19.3,-50.4,25.4,-13.2,-70.3,-4.6,34.8,-2.3,4.2,18,32,-13,5.2,48.9,22.9,18.7,-16.7,-50.6,30.2,11.5,72.6,18.8,47.3,-0.2,-3.1,-0.254,-17.3,0.005,-3.8,-3.8},
{12.2,0.3,-11.5,43.7,56.3,-23.8,18.1,-60.3,26,-13.6,-70.1,-4.6,34.4,-2.3,5.7,16.1,37.8,-13.8,7.4,48.5,29.5,22.1,-17.9,-61.2,30.7,11.6,71.9,17.2,50.3,1,-4.3,-0.345,-15.5,0.017,-5.3,-3.4},
{14.7,-1.8,-14.3,43.5,67.2,-26.2,16.4,-71.9,26.8,-14,-69.9,-4.6,33.9,-2.4,8,13.4,45.2,-15.2,11.1,48.4,38,27.9,-19.6,-74.1,31.7,11.2,70.6,14.7,55.3,2.2,-6,-0.476,-12.9,0.036,-7.3,-2.9},
{15.8,-4.5,-16.6,43.3,78.7,-27.8,14.4,-82.9,27.5,-14.2,-70,-4.6,33.6,-2.4,10.5,10.2,53.2,-17.5,17.1,48.7,47.6,36.8,-21.6,-87,33.2,10.7,68.6,10.2,63.6,3.4,-7.9,-0.628,-9.8,0.057,-9.7,-2.2},
{15.4,-7.3,-17.3,44.8,89.8,-27.8,12.3,-92.3,27.3,-13.8,-70.3,-4.4,34.4,-2.2,13.2,6.9,61.5,-21.7,27,51.6,58.6,50.6,-23.7,-98.9,34.3,10.2,66.6,3.1,74.6,3.9,-9.9,-0.785,-6.7,0.079,-12.1,-1.5},
{13.9,-9.4,-16.2,50.1,99.4,-26.1,10.5,-99.5,26.4,-13.6,-69.7,-3.4,37.2,-1.4,15.7,3.9,72.2,-29.4,43.2,59,72,71.8,-25.5,-108.9,33.7,9.6,65.2,-4.2,84,3.3,-11.7,-0.928,-3.8,0.099,-14.3,-0.8},
{12.2,-10.3,-14.1,58.7,106.8,-23.5,9,-104.3,25.9,-14.1,-67.9,-1.8,40.9,0,17.6,1.6,81.6,-29.8,41.6,70.1,72,71.8,-27,-116.3,32.6,9,64.6,-8,87.2,1.4,-13.2,-1.042,-1.5,0.114,-16.1,-0.3},
{10.9,-10.4,-12.4,67.5,111.1,-21.6,8.1,-106.8,26.2,-14.7,-66.3,-0.1,44,1.6,18.7,0.2,87.2,-30.4,40.5,81.3,71.7,71.8,-27.9,-120.4,32.3,8.9,64.3,-8,84.7,-1.8,-14,-1.108,-0.2,0.124,-17.1,-0},
{10.8,-10.3,-12.1,72.8,111.4,-21.2,8,-107,26.6,-14.9,-65.7,1,45.8,2.6,18.8,0,87.8,-30.5,40.4,88.7,71.6,71.8,-28,-120.8,32.5,8.8,63.8,-6.1,80.3,-5.5,-14.1,-1.112,0,0.124,-17.2,-0},
{12,-9.7,-12,74.1,109,-20.8,8,-106.5,26.3,-14.5,-66.1,1.3,46.4,2.9,17.8,0,85.4,-30.1,40.5,91.2,71.2,71.8,-28,-118.8,32.2,8.6,62.8,-4,77.1,-8.6,-13.4,-1.059,0,0.117,-16.3,-0},
{14.2,-8.5,-11.7,73.5,104.5,-20,8,-105.5,25.5,-14,-66.5,1.2,46.4,2.7,16.1,0,81.1,-29.6,40.7,90.8,70.4,71.8,-28,-114.9,31.6,8.4,61.8,-2.4,76.4,-10.9,-12.1,-0.961,0,0.103,-14.7,-0},
{-0,-0,0,72.6,98.2,-18.8,8,-103.7,24.6,-13.7,-66.7,1,46.3,2.5,13.6,0,-0,-0,0,89.1,69,71.8,-28,-109.3,30.8,8.5,61.3,-0.2,77.6,-12.7,-10.2,-0.827,0,0.084,-12.5,-0},
{-0,-0,0,72.2,90.6,-17.4,8,-101.1,23.4,-13.7,-66.7,1,46.5,2.5,10.7,0,-0,-0,0,87.2,61.7,62.9,-28,-102.3,29.7,9.3,61.8,3.1,80.7,-13.5,-8,-0.664,0,0.061,-9.8,-0},
{-0,-0,0,72.9,82.1,-15.8,8,-97.7,21.7,-14.2,-66.8,1.2,47.3,2.6,7.5,0,-0,-0,0,86.5,50.3,48.9,-28,-93.9,28.4,10.3,63.7,5.6,85.3,-11.2,-5.6,-0.482,0,0.036,-6.8,-0},
{-0,-0,0,74.6,73.1,-14.1,8,-93.3,19.9,-14.9,-67.2,1.6,48.6,2.9,4,0,-0,-0,0,88.6,40.2,38.9,-28,-84.2,26.9,10.5,66.9,5.3,88.9,-3.2,-3,-0.289,0,0.009,-3.7,-0},
{-0,-0,0,75.1,64,-12.4,8,-88.2,19.6,-15.9,-66.9,1.8,48.8,3,0.5,0,-0,-0,0,91.7,30.3,30.9,-28,-73.3,25.9,9.7,70.4,3.4,90.2,13.4,-0.4,-0.094,0,-0.018,-0.5,-0},
{-0,-0,0,70.5,55.2,-10.9,8,-82.6,24.1,-17.9,-64.9,0.9,44.8,2.3,-2.9,0,-0,-0,0,92.4,20.2,24.2,-28,-61.1,26.4,9.1,71.3,3.3,90.2,35.3,2.2,0.094,0,-0.045,2.6,-0},
{-0,-0,0,59.8,46.9,-9.5,8,-76.7,33.8,-21.1,-63.3,-1.2,36.3,0.9,-6,0,-0,-0,0,91.3,9.8,18.2,-28,-47.3,27.6,9.4,68.3,5.3,90.1,53.2,4.5,0.269,0,-0.069,5.5,-0},
{-0,-0,0,48.5,39.6,-8.4,8,-70.9,44,-24,-63.1,-3.2,27.4,-0.1,-8.7,0,-0,-0,0,89.5,-1.7,12.4,-28,-30.9,29.4,10.1,63.7,7,90,62.3,6.6,0.421,0,-0.09,8,-0},
{-0,-0,0,42.9,33.6,-7.5,8,-65.7,50.2,-25.9,-62.6,-4.1,22.5,-0.6,-10.9,0,-0,-0,0,89.5,-18.8,4.4,-28,-3.6,29.2,15.3,61.6,10.9,85.4,60.6,8.2,0.543,0,-0.107,10,-0},
{-0,-0,0,41.6,29.3,-6.9,8,-61.8,53.6,-27.1,-61.3,-4.3,20.4,-0.6,-12.4,0,-0,-0,0,92.4,-19.8,4.2,-28,-3.6,25.1,27.6,62.2,19.7,73.8,48.4,9.3,0.628,0,-0.119,11.4,-0},
{-0,-0,0,39.7,27.3,-6.6,8,-59.9,57.2,-28.3,-60,-4.5,18.1,-0.7,-13.2,0,-0,-0,0,94.3,-20.3,4.1,-28,-3.6,22.2,38.5,61.9,28.4,64.3,36.6,9.9,0.667,0,-0.125,12.1,-0},
{-0,-0,0,36.2,26.9,-6.5,8,-59.2,61.5,-29.5,-58.9,-4.9,14.8,-0.8,-13.2,0,-0,-0,0,93.1,-20.3,4.1,-28,-3.6,23.8,43.1,59.4,32,62,32.5,9.9,0.674,0,-0.125,12.1,-0},
{-0,-0,0,32.3,25.9,-6.3,8,-57.3,65.3,-30.6,-58.2,-5.4,11.6,-0.9,-13.2,0,-0,-0,0,90.8,-20.2,4.1,-28,-3.6,27.3,44.5,56.8,31.9,63.1,32.7,9.9,0.691,0,-0.125,12.1,-0},
{-0,-0,0,28.9,24.9,-6.1,8,-55.5,68.2,-31.3,-57.7,-5.7,9,-1,-13.2,0,-0,-0,0,89.1,-20.1,4,-28,-3.6,30.3,45,54.7,31.3,64.1,32.7,9.9,0.706,0,-0.125,12.1,-0},
{-0,-0,0,26.4,24.7,-6,8,-54.7,70.8,-32,-57.3,-5.9,6.8,-1,-13,0,-0,-0,0,88.2,-20,4,-28,-3.6,32.8,46.1,52.8,31.1,64.3,32.1,9.8,0.707,0,-0.127,12,-0},
{-0,-0,0,24.8,26.1,-5.9,8,-51.8,73.8,-32.7,-56.4,-5.9,4.9,-1,-11.2,0,-0,-0,0,87.8,-19.3,4.2,-28,-3.6,35.9,47.9,50.3,31.3,64,31.8,8.4,0.673,0,-0.145,10.3,-0},
{-0,-0,0,26.2,28.7,-5.8,8,-47.3,77.8,-33.9,-57.7,-5.2,3.9,-0.9,-7.8,0,-0,-0,0,96.4,-18,4.4,-28,-3.6,44.7,49,45.3,19.5,60.7,31.4,5.8,0.6,0,-0.18,7.1,-0},
{-0,-0,0,30.8,32.8,-5.9,8,-43.7,81.6,-36.4,-63,-3.7,4.2,-0.8,-3.4,0,-0,-0,0,114.2,-16.4,4.7,-28,-3.6,61.9,47.2,39,-11.1,54.7,29.4,2.6,0.489,0,-0.224,3.1,-0},
{-0,-0,0,34.9,39.1,-6.4,8,-44.8,82.4,-41.4,-67.2,-2.1,3.9,-0.7,1.3,0,-0,-0,0,121,-14.8,5.1,-28,-3.6,79.1,43.2,36.5,-39.1,51.2,24.7,-1,0.343,0,-0.27,-1.2,-0},
{-0,-0,0,38.1,48.2,-7.7,8,-53.4,81.3,-48.4,-68.1,-0.9,1.2,-0.6,5.8,0,-0,-0,0,114.6,-13.6,5.6,-28,-3.6,90.8,38.6,37.1,-53.7,50.4,18.7,-4.4,0.162,0,-0.312,-5.3,-0},
{-0,-0,0,40.3,58.1,-9.7,8,-66.7,80.7,-52.2,-68.6,-0.7,-0.4,-0.4,9.7,0,-0,-0,0,108.6,-13.2,6,-28,-3.6,97.1,35.2,37.6,-61.6,50,13.3,-7.3,-0.038,0,-0.347,-8.9,-0},
{-0,-0,0,41.1,68.3,-12.5,8,-81.6,80.2,-52.1,-69.8,-0.4,2.2,-0.4,13.4,0,-0,-0,0,107.1,10.1,18.9,-28,-44.3,98.7,34.4,37.4,-66,50.4,9.3,-10.1,-0.264,0,-0.38,-12.3,-0},
{-0,-0,0,42.1,79.5,-17.2,8,-98.4,79.7,-53.2,-70,0.1,4.8,-0.4,17.9,0,60,-24.7,4,108.5,23.4,29.7,-28,-67.9,97.5,35.8,36.9,-68.5,51,6.4,-13.4,-0.549,0,-0.417,-16.4,-0},
{44.1,-0.3,-19.7,43.7,92.9,-26.6,8,-117.2,79.3,-59,-67.9,0.4,5.7,-0.3,23.8,0,76.9,-36.1,9.6,112.9,34.5,44.9,-28,-88.1,91,38.4,37.8,-70.6,51.9,2.1,-17.9,-0.921,0,-0.468,-21.9,-0},
{49.6,-0.7,-29.2,45.2,101,-36.4,8,-127.5,78.7,-69.8,-63.6,0.6,7.5,-0.3,27.6,0,86.3,-46,12.9,121.1,39.5,56,-28,-96.7,76.8,40.6,40.8,-72.7,54.2,-5.4,-20.7,-1.15,0,-0.5,-25.3,-0},
{49.5,-0.8,-29.2,62.9,101.1,-36.4,8,-127.4,68,-90.1,-46.9,4.7,43.5,2.6,27.6,0,86.3,-46,13,99.2,39.6,56.2,-28,-96.8,56.3,25.8,55.1,-56.1,59.3,-15.7,-20.7,-1.15,0,-0.498,-25.3,-0},
{49.3,-2.1,-32.7,62,104.4,-40.1,8,-130.1,68.3,-90.4,-43.3,4.5,52.5,1.9,28.2,0,88.7,-49.1,14.7,84,41.6,60.2,-28,-99.2,60.8,18.3,53,-55,56.4,-22.8,-21.1,-1.195,0,-0.496,-25.8,-0},
{47.3,-6.3,-41,62.5,111.3,-48.8,8,-135,67.9,-90.2,-42.6,4.7,59.3,1.8,29.3,0,93.6,-56.4,18.8,80.9,45.9,69.4,-28,-103.2,61.4,19.4,54,-50.6,57.3,-21.8,-22,-1.278,0,-0.492,-26.9,-0},
{45.8,-8.5,-43.9,64.1,113.7,-52.1,8,-136.3,67.5,-90.1,-41.9,4.9,64.3,1.9,29.6,0,95.3,-58.4,19.8,79.6,46.9,71.8,-28,-104.5,61.5,20.3,55.5,-47.6,59.3,-20.9,-22.2,-1.302,0,-0.488,-27.1,-0},
{46.4,-7,-40.9,64.7,111.8,-48.8,8,-135,67.3,-90.1,-41.4,5.1,68.7,1.8,29.1,0,94.1,-57.5,20.1,77.5,47.1,71.3,-28,-103.9,62,20.2,56.1,-46,60.4,-21.3,-21.8,-1.28,0,-0.483,-26.7,-0},
{47.4,-4.4,-35.6,64.5,108,-43.2,8,-132.1,67.2,-90.1,-41.1,5,72.1,1.4,28.2,0,91.3,-53.1,18,74.3,44.8,66,-28,-102,63.1,19.1,56,-45.4,60.5,-22.6,-21.2,-1.232,0,-0.477,-25.9,-0},
{47.6,-2.6,-30.9,63.8,104,-38.3,8,-128.9,67.2,-90.2,-40.9,4.9,74.8,0.9,27.2,0,88.4,-49,16.1,70.6,42.7,61.1,-28,-99.7,64.7,17.9,55.7,-44.9,60,-24,-20.4,-1.179,0,-0.472,-25,-0},
{47.3,-1.6,-27.7,63.2,101,-35,8,-126.2,67.3,-90.2,-40.6,4.9,76.9,0.5,26.4,0,86.1,-46.1,14.9,67.2,41.2,57.8,-28,-97.8,66.1,16.9,55.3,-44.4,59.5,-25,-19.8,-1.136,0,-0.467,-24.2,-0},
{46.9,-1.2,-26.1,62.7,99.4,-33.3,8,-124.6,67.5,-90.2,-40.4,4.8,78.2,0.3,25.9,0,84.9,-44.6,14.3,65.1,40.4,56.1,-28,-96.8,67,16.4,55.2,-44,59.1,-25.5,-19.4,-1.111,0,-0.462,-23.7,-0},
{46.5,-1.2,-25.6,62.5,99,-32.8,8,-124.1,67.5,-90.1,-40.3,4.8,79,0.2,25.7,0,84.6,-44.3,14.4,63.9,40.4,55.8,-28,-96.6,67.5,16.1,55.1,-43.9,58.9,-25.9,-19.2,-1.104,0,-0.458,-23.5,-0},
{46.3,-1.5,-26,62.3,99.6,-33.2,8,-124.5,67.6,-90.1,-40.3,4.7,79.7,0,25.7,0,85,-44.8,14.9,63,41,56.7,-28,-97.2,67.9,15.8,55,-44,58.8,-26.2,-19.2,-1.111,0,-0.454,-23.5,-0},
{46.2,-1.9,-26.9,62.2,100.7,-34.1,8,-125.4,67.6,-90.1,-40.3,4.7,80,-0,25.8,0,85.9,-45.9,15.7,62.5,41.8,58.2,-28,-98.1,68.1,15.7,55,-44,58.7,-26.4,-19.4,-1.126,0,-0.452,-23.7,-0},
{46.1,-2.4,-27.8,61.7,101.9,-35.1,8,-126.4,64,-85.7,-44.1,4.3,79.6,-0,26,0,86.8,-47.1,16.4,61.4,42.6,59.8,-28,-99,68.1,16.1,54.9,-44.2,59.2,-25.7,-19.5,-1.142,0,-0.45,-23.8,-0},
{46,-2.7,-28.6,60.3,102.7,-36,8,-127,53.1,-70.8,-54.4,3.2,77,0,26.2,0,87.4,-47.9,17,59.4,43.2,60.9,-28,-99.6,64.9,15.9,55.4,-41.5,60.2,-23.8,-19.6,-1.152,-0,-0.449,-24,-0},
{45.4,-2.9,-28.7,58,102.3,-36.3,8.3,-126.1,40,-49.9,-64.6,1.3,69.8,0,25.8,0.5,86.7,-47.3,17.5,57.6,43.7,60.6,-27.7,-99.6,56.3,13.4,57.2,-31.5,60.7,-21.1,-19.3,-1.138,-0.4,-0.439,-23.6,-0.1},
{44.2,-3,-28,54.7,100.5,-35.9,8.8,-123.6,32,-32.7,-68.9,-0.8,58.2,-0.4,24.8,1.3,84.6,-45.1,17.8,54.7,43.8,58.7,-27.2,-98.7,47,10.6,59.4,-18.6,60.4,-18.4,-18.6,-1.098,-1.2,-0.419,-22.7,-0.3},
{42.5,-2.8,-26.8,50.9,97.5,-35.2,9.6,-119.7,29.1,-22.2,-70,-2.5,46.8,-1.1,23.3,2.5,81.1,-41.6,17.6,50.9,43.5,55.3,-26.4,-97.1,41.9,9.6,60.8,-8.5,59,-16.1,-17.5,-1.036,-2.4,-0.39,-21.4,-0.5},
{40.2,-2.6,-25.3,47.5,93.7,-34.3,10.5,-114.6,28.2,-16.4,-70.8,-3.6,39.2,-1.7,21.5,4,76.7,-37.5,16.9,48.1,42.8,50.9,-25.5,-94.6,39.3,9.6,62.2,-1.2,56.7,-14.1,-16.1,-0.959,-3.8,-0.355,-19.7,-0.8},
{37.5,-2.3,-23.6,45.1,89.2,-33.2,11.5,-108.7,27.6,-13.8,-71.2,-4.3,35.4,-2.1,19.4,5.6,71.5,-33.1,15.8,46.8,41.5,46,-24.5,-91.3,37.3,9.9,64.2,4.3,54.4,-11.7,-14.5,-0.872,-5.4,-0.314,-17.8,-1.2},
{34.5,-1.9,-21.7,44,84.2,-32,12.7,-102,27.2,-13.2,-71.1,-4.5,34.3,-2.3,17.2,7.4,66,-28.9,14.3,46.8,39.9,41.1,-23.3,-87.2,35.3,10.1,66.4,8.5,52.4,-9.1,-12.9,-0.779,-7.2,-0.271,-15.7,-1.6},
{31.2,-1.4,-19.8,43.7,78.9,-30.7,13.8,-94.7,26.6,-13.3,-70.8,-4.6,34.3,-2.3,14.9,9.3,60.2,-25.1,12.7,47.3,37.8,36.3,-22.2,-82.5,33.4,10.2,68.5,11.9,50.5,-6.6,-11.2,-0.685,-9,-0.226,-13.6,-2},
{27.6,-0.8,-17.7,43.7,73.3,-29.3,15,-87.1,26,-13.2,-70.7,-4.6,34.5,-2.3,12.6,11.2,54.5,-21.9,11,47.8,35.4,31.9,-21,-77.1,31.9,10.4,70.2,14.6,49,-4.7,-9.5,-0.591,-10.8,-0.181,-11.6,-2.4},
{23.8,-0.3,-15.7,43.8,67.5,-27.7,16.1,-79.1,25.6,-13.1,-70.6,-4.6,34.8,-2.3,10.5,13,49,-19.2,9.3,48.3,32.7,28.1,-19.9,-71.3,31,10.6,71.3,16.6,47.7,-3.3,-7.8,-0.502,-12.5,-0.138,-9.6,-2.8},
{20,0.3,-13.6,43.9,61.7,-26,17.2,-71.1,25.3,-13,-70.5,-4.6,34.9,-2.3,8.5,14.6,43.7,-17,7.9,48.7,29.8,24.8,-18.8,-65.2,30.4,10.9,72.1,18.2,46.7,-2.4,-6.4,-0.421,-14.1,-0.098,-7.8,-3.1},
{16.2,0.9,-11.8,44,56.1,-24.2,18.1,-63.2,25,-12.9,-70.5,-4.6,35,-2.3,6.7,16.1,38.9,-15.3,6.6,49.1,26.8,22.1,-17.9,-59.2,30.1,11,72.6,19.2,45.9,-2,-5,-0.349,-15.5,-0.062,-6.2,-3.4},
{12.7,1.4,-10.2,44,51.1,-22.5,18.8,-56,24.9,-12.8,-70.6,-4.6,35.1,-2.3,5.3,17.3,34.7,-14.1,5.6,49.3,24,19.9,-17.2,-53.6,30.1,11.2,72.8,19.9,45.3,-1.8,-4,-0.289,-16.7,-0.034,-4.8,-3.7},
{9.8,1.8,-8.9,44,47,-21.2,19.4,-50.1,24.8,-12.7,-70.6,-4.6,35.2,-2.3,4.2,18.2,31.5,-13.2,4.8,49.5,21.7,18.5,-16.6,-49.1,30.1,11.2,73,20.1,45.1,-1.7,-3.2,-0.247,-17.5,-0.013,-3.9,-3.9},
{8.1,2,-8.2,44,44.7,-20.4,19.7,-46.6,24.7,-12.7,-70.6,-4.6,35.2,-2.3,3.7,18.6,29.7,-12.8,4.4,49.6,20.4,17.7,-16.3,-46.4,30.1,11.2,73,20.3,44.9,-1.8,-2.8,-0.223,-17.9,-0.002,-3.4,-4},
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,-0.22,-18,0,-3.3,-4},
}},
["AIR_DIVE@Greatsword"] = { base = "AIR_DIVE", dur = 0.7616, set = {}, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,29,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.5,41,52.5,-8.5,28.9,58.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,28.9,80.4,-9.3,8,-97.7,93.5,-33,-64.3,83,89.8,-80,10.2,0,-0,-0,0,126.4,64,71.8,-28,-116.5,68.6,41.1,52.4,-8.6,28.7,57.7,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,28.8,80.4,-9.3,8,-97.7,93.6,-33.1,-64.2,83,89.8,-79.9,10.2,0,-0,-0,0,126.6,64,71.8,-28,-116.5,68.9,41.3,51.8,-8.7,27.9,56.1,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,28.7,80.4,-9.3,8,-97.7,93.7,-33.1,-64.2,83,89.7,-79.9,10.2,0,-0,-0,0,126.8,64,71.8,-28,-116.5,69.4,41.5,51.2,-8.8,26.8,54.2,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,28.7,80.4,-9.3,8,-97.7,93.7,-33.1,-64.1,83,89.7,-79.9,10.2,0,-0,-0,0,126.8,64,71.8,-28,-116.5,69.6,41.6,50.8,-8.7,26.1,53.2,-7.6,0.108,0,0,-9.3,-0},
{-0,-0,0,28.7,80,-9.2,8,-96.4,93.8,-33.1,-64.1,83.1,89.6,-80,10.2,0,-0,-0,0,126.8,63.9,70.6,-28,-115.3,69.7,41.6,50.7,-8.5,25.9,53,-7.7,0.115,0,0.004,-9.4,-0},
{-0,-0,0,28.6,78.3,-9,8,-90.5,93.7,-33.2,-64.1,83,88.9,-80,10.5,0,-0,-0,0,126.8,60,60.1,-28,-109.9,69.9,41.6,50.6,-8.7,25.9,52.8,-7.9,0.142,0,0.019,-9.7,-0},
{-0,-0,0,28.2,75.5,-8.6,8,-81.6,93.5,-33.4,-64.2,82.5,87.1,-79.9,11.1,0,-0,-0,0,126.3,55.6,49.8,-28,-101.4,71,40.9,50.5,-11.8,27.4,51.7,-8.3,0.171,0,0.038,-10.2,-0},
{-0,-0,0,28.2,72.3,-8.2,8,-71.7,92.6,-34.4,-64.4,81.6,84.9,-79.7,12,0,-0,-0,0,124.1,50.8,41.5,-28,-91.4,74.9,39.3,49.4,-20.1,32.2,47.8,-9,0.184,0,0.052,-11,-0},
{-0,-0,0,29.5,69.8,-7.9,8,-63.4,91.4,-36.5,-64.3,80.9,82.6,-78.9,13.2,0,-0,-0,0,119.1,46.4,35.8,-28,-82.1,82.3,37.5,46.3,-31.7,39.2,40,-9.9,0.163,0,0.052,-12.1,-0},
{-0,-0,0,32.1,69.9,-8.3,8,-60.6,90.4,-39.7,-63.7,80.5,79.9,-78.1,14.7,0,-0,-0,0,111.2,43.4,32.9,-28,-76.1,91.7,35.8,42,-41.9,45,29.9,-11,0.091,0,0.031,-13.5,-0},
{-0,-0,0,39.2,73.9,-9.6,8,-66.5,89.9,-42.5,-60.5,81.5,76.2,-76.7,16.5,0,-0,-0,0,97.9,43.2,33.8,-28,-76.2,101.4,36,38.8,-46.6,49,20.2,-12.4,-0.046,0,-0.017,-15.1,-0},
{-0,-0,0,50.4,80.7,-11.9,8,-78.4,90.4,-43.7,-54.1,83.8,71.7,-73.7,18.6,0,-0,-0,0,79.9,45,38,-28,-81.4,111,39,36.4,-44.6,52.2,11.6,-13.9,-0.236,0,-0.088,-17,-0},
{-0,-0,0,59.6,88.9,-15.8,8,-94,91.1,-45.3,-47.9,85,68.2,-70.5,21.1,0,-0,-0,0,68.3,47.3,45.2,-28,-89.2,118.4,43.6,31.9,-42,54.9,2,-15.8,-0.49,0,-0.185,-19.3,-0},
{-0,-0,0,65.9,97.8,-23.3,8,-112.1,91.3,-48.8,-42.5,85,65.7,-67.7,24.4,0,-0,-0,0,65.5,48.1,55,-28,-96.7,121.6,47.9,26.9,-43.4,56.8,-9.3,-18.3,-0.831,0,-0.316,-22.4,-0},
{44.9,-3.1,-28,71.6,104.3,-35.4,8,-126.5,89.4,-52.9,-37.4,85,63.4,-64.3,27.6,0,87.5,-48.2,18.2,62.9,45.7,62.2,-28,-100.2,119.1,49.1,27.1,-48.5,56.1,-22.6,-20.7,-1.15,0,-0.437,-25.3,-0},
{44.8,-3.2,-28,78,104.4,-35.3,8,-126.5,83.5,-57.5,-32.6,85,60.4,-59.5,27.6,0,87.6,-48.3,18.4,58.6,46,62.4,-28,-100.4,108.4,47,34.5,-57.2,52.4,-39.3,-20.7,-1.15,0,-0.435,-25.3,-0},
{44.3,-3.9,-28.9,90.8,105.8,-36.3,8,-127.4,71.1,-70.7,-27.3,85,55,-44.6,27.8,0,88.7,-49.8,19.6,61.9,47.3,64.6,-28,-101.4,83.7,43.7,51.5,-66.7,48.2,-57.3,-20.9,-1.165,0,-0.431,-25.5,-0},
{42.1,-8.6,-36.3,93,113.7,-44.5,8,-132.8,71.6,-71.6,-28,85,54.3,-43.7,29.3,0,95.2,-56.1,22.5,66.1,50.3,71.8,-28,-106.3,82.9,46.3,52.6,-66.6,51.1,-56.9,-22,-1.261,0,-0.425,-26.9,-0},
{40,-11.5,-39.4,93.6,117.1,-48.1,8,-134.7,71.8,-71.8,-28.3,85,54,-43.3,29.8,0,97.5,-56.6,21.9,67.2,49.9,71.8,-28,-108.2,82.7,46.9,53.1,-66.9,52.8,-56.7,-22.4,-1.295,0,-0.418,-27.3,-0},
{40.3,-10.6,-37.6,93.8,116.1,-46.1,8,-133.7,71.8,-72,-28.3,85,53.9,-43,29.6,0,96.8,-56.1,22.4,67.5,50.4,71.8,-28,-107.9,82.4,46.9,53.3,-67.3,53.3,-57.1,-22.2,-1.281,0,-0.412,-27.1,-0},
{41.3,-8,-33.5,93.8,112.7,-41.6,8,-131.1,71.7,-72.1,-28.2,85,54,-42.6,28.9,0,94.4,-55.1,23.5,67.2,51.4,71.8,-28,-106.2,81.9,46.5,53.4,-68.2,53,-57.9,-21.7,-1.238,0,-0.406,-26.5,-0},
{42,-5.7,-29.6,93.6,108.9,-37.3,8,-128.1,71.5,-72.2,-28,85,54.2,-42.1,28.2,0,91.3,-54,24.6,66.7,52.4,71.8,-28,-104,81.4,46.1,53.4,-69.4,52.2,-58.8,-21.1,-1.188,0,-0.402,-25.8,-0},
{42.2,-4.3,-26.9,93.3,105.8,-34.3,8,-125.6,71,-72.3,-28.2,85,54.3,-41.3,27.5,0,88.3,-49.6,21.7,66.3,49.6,66.1,-28,-102,80.5,45.1,54,-70.8,51.5,-58.5,-20.6,-1.146,0,-0.4,-25.2,-0},
{42.1,-3.6,-25.3,92.2,103.5,-32.7,8.1,-123.6,69.2,-71.6,-30.3,82.8,53.7,-39.1,26.9,0.2,86.1,-46.8,20.1,65.8,48,62.5,-27.9,-100.5,79.4,41.9,55.7,-71.5,51.5,-55.9,-20.2,-1.112,-0.2,-0.396,-24.7,-0},
{41.1,-3.3,-24.5,90.1,100.9,-32.2,8.6,-120.6,64.1,-66.6,-36.6,73.8,51.4,-33.1,25.7,1,83.2,-43.5,19.3,64.1,47,58.9,-27.4,-98.9,78.9,34.9,57.6,-69.8,52.7,-50.4,-19.3,-1.063,-1,-0.379,-23.6,-0.2},
{39.4,-3.2,-24,87.8,97.7,-32.3,9.5,-116.5,56.2,-54.1,-46.3,56,47.1,-22.5,24.1,2.4,79.4,-39.8,18.7,60.7,46.2,54.9,-26.5,-97,79.5,24.6,59.3,-64.8,54.9,-42.7,-18,-1,-2.3,-0.349,-22,-0.5},
{37.1,-3.2,-23.5,77.2,93.8,-32.5,10.6,-111.5,45.3,-35.5,-56.7,30.7,41.3,-11.1,22,4.1,74.6,-35.4,17.8,55,45.2,50.1,-25.4,-94.5,70.2,15.4,60.9,-45.9,56.1,-31.3,-16.5,-0.923,-4,-0.311,-20.1,-0.9},
{34.4,-2.9,-22.5,57,89.1,-32.3,11.9,-105.3,33.4,-20,-65.8,6.9,36.4,-4.3,19.5,6.2,69.1,-30.8,16.3,48.7,43.5,44.8,-24.1,-90.9,49.4,11.2,63,-14.2,54.8,-18.2,-14.6,-0.833,-6,-0.267,-17.9,-1.3},
{31.2,-2.3,-20.9,45.1,83.3,-31.6,13.3,-97.9,27.7,-14,-70.2,-3.5,34.4,-2.5,16.8,8.4,62.8,-26.4,14.3,46.2,41.2,39.1,-22.7,-86.1,36.7,10.5,65.8,5.4,52.5,-10.2,-12.6,-0.733,-8.1,-0.22,-15.4,-1.8},
{27.6,-1.6,-18.8,43.7,76.7,-30.2,14.7,-89.5,26.8,-13.3,-70.7,-4.5,34.2,-2.4,14,10.7,56.3,-22.4,12.1,46.9,38.1,33.6,-21.3,-80.1,33.8,10.6,68.6,11.3,50.4,-6.6,-10.5,-0.626,-10.3,-0.172,-12.8,-2.3},
{23.6,-0.7,-16.3,43.7,69.5,-28.3,16,-80.2,26,-13.2,-70.6,-4.6,34.5,-2.3,11.2,12.8,49.7,-19.2,9.9,47.8,34.5,28.7,-20,-73,31.7,10.7,70.7,15.1,48.5,-4.1,-8.4,-0.518,-12.4,-0.125,-10.3,-2.7},
{19.2,0.2,-13.7,43.8,62.1,-26.1,17.3,-70.5,25.4,-13.1,-70.5,-4.6,34.8,-2.3,8.7,14.8,43.3,-16.6,7.9,48.5,30.5,24.6,-18.7,-65.4,30.6,10.9,71.9,17.6,47.1,-2.6,-6.5,-0.418,-14.3,-0.083,-7.9,-3.2},
{14.9,1,-11.4,43.9,55,-23.9,18.3,-61.1,25.1,-13,-70.5,-4.6,35,-2.3,6.5,16.5,37.6,-14.8,6.3,49,26.5,21.4,-17.7,-57.9,30.2,11.1,72.6,19,46,-1.9,-4.8,-0.332,-15.9,-0.047,-5.9,-3.5},
{11.1,1.6,-9.5,44,49.1,-21.9,19.1,-52.8,24.9,-12.8,-70.6,-4.6,35.1,-2.3,4.8,17.8,33,-13.6,5.2,49.3,23,19.1,-16.9,-51.3,30.1,11.2,72.9,19.8,45.4,-1.7,-3.6,-0.267,-17.1,-0.02,-4.4,-3.8},
{8.5,1.9,-8.4,44,45.2,-20.5,19.6,-47.3,24.8,-12.8,-70.6,-4.6,35.1,-2.3,3.8,18.5,30.1,-12.9,4.5,49.4,20.7,17.8,-16.4,-47,30.1,11.3,73,20.1,45.2,-1.6,-2.9,-0.228,-17.8,-0.004,-3.5,-4},
{7.9,2,-8.1,44,44.3,-20.2,19.7,-46.1,24.7,-12.6,-70.6,-4.6,35.2,-2.3,3.6,18.7,29.5,-12.7,4.4,49.6,20.2,17.6,-16.3,-46.1,30.1,11.2,73.1,20.4,44.7,-1.9,-2.7,-0.22,-18,0,-3.3,-4},
}},
["IDLE@Greatsword"] = { base = false, dur = 2.4, set = {loop = true, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootRoll","RootX","RootY","RootYaw","WaistPitch","WaistRoll","WaistYaw"}, v = {
{8.4,5.4,-4.7,14,29.6,-14.1,13.9,-33,4,-9,-14,6,20.5,-3.7,0.7,89.4,15.2,4.9,-12.1,-32.1,87.8,38.2,-100.2,32.3,-90.2,-65.5,-3.6,1,0.07,-0.1,-6,-4.4,1,-1},
{8.3,5.4,-4.6,14.1,29.5,-14,13.9,-32.7,4.1,-9,-14,6,20.3,-3.7,0.7,89.4,15,4.9,-12.1,-31.9,87.9,38.3,-100.2,32.3,-90.2,-65.5,-3.6,1,0.07,-0.099,-6,-4.4,1,-1},
{8.2,5.4,-4.6,14.2,29.3,-14,13.9,-32.4,4.2,-9,-14,6,20.2,-3.7,0.6,89.3,14.9,4.8,-12.1,-31.6,88,38.4,-100.2,32.3,-90.2,-65.5,-3.5,1,0.07,-0.097,-6,-4.3,1,-1.1},
{8,5.4,-4.6,14.3,29.1,-13.9,13.9,-32.2,4.3,-9,-14,6.1,20.1,-3.7,0.6,89.3,14.7,4.8,-12.1,-31.3,88.1,38.5,-100.2,32.3,-90.2,-65.5,-3.5,1,0.07,-0.096,-6,-4.3,1,-1.1},
{7.9,5.4,-4.5,14.3,28.9,-13.9,13.9,-31.9,4.3,-9,-14,6.1,19.9,-3.7,0.6,89.3,14.5,4.8,-12.1,-31.1,88.2,38.5,-100.2,32.3,-90.2,-65.5,-3.5,1,0.07,-0.095,-6,-4.2,1,-1.2},
{7.8,5.4,-4.5,14.4,28.7,-13.8,13.9,-31.6,4.4,-9,-14,6.1,19.8,-3.7,0.6,89.3,14.4,4.7,-12.1,-30.8,88.4,38.6,-100.2,32.3,-90.2,-65.4,-3.4,1,0.07,-0.094,-6,-4.2,1,-1.2},
{7.7,5.4,-4.4,14.5,28.6,-13.8,13.9,-31.4,4.5,-9,-14,6.2,19.7,-3.7,0.6,89.3,14.2,4.7,-12.1,-30.5,88.4,38.7,-100.2,32.3,-90.2,-65.4,-3.4,1,0.07,-0.092,-6,-4.2,1,-1.3},
{7.5,5.4,-4.4,14.6,28.4,-13.7,13.9,-31.1,4.6,-9,-14,6.2,19.5,-3.7,0.6,89.2,14,4.7,-12.1,-30.2,88.6,38.8,-100.2,32.3,-90.2,-65.4,-3.4,1,0.07,-0.091,-6,-4.1,1,-1.3},
{7.4,5.4,-4.4,14.7,28.2,-13.7,13.9,-30.8,4.7,-9,-14,6.2,19.4,-3.7,0.6,89.2,13.9,4.6,-12.1,-30,88.7,38.8,-100.2,32.3,-90.2,-65.4,-3.4,1,0.07,-0.09,-6,-4.1,1,-1.3},
{7.3,5.4,-4.3,14.8,28,-13.6,13.9,-30.6,4.8,-9,-14,6.3,19.3,-3.7,0.6,89.2,13.7,4.6,-12.1,-29.7,88.8,38.9,-100.2,32.3,-90.2,-65.3,-3.3,1,0.07,-0.089,-6,-4.1,1,-1.4},
{7.2,5.4,-4.3,14.8,27.8,-13.6,13.9,-30.3,4.8,-9,-14,6.3,19.1,-3.7,0.6,89.2,13.6,4.6,-12.1,-29.5,88.9,39,-100.2,32.3,-90.2,-65.3,-3.3,1,0.07,-0.087,-6,-4,1,-1.4},
{7.1,5.4,-4.2,14.9,27.7,-13.5,13.9,-30.1,4.9,-9,-14,6.3,19,-3.7,0.6,89.1,13.4,4.6,-12.1,-29.2,89,39.1,-100.2,32.3,-90.2,-65.3,-3.3,1,0.07,-0.086,-6,-4,1,-1.5},
{6.9,5.4,-4.2,15,27.5,-13.5,13.9,-29.8,5,-9,-14,6.4,18.9,-3.7,0.5,89.1,13.2,4.5,-12.1,-28.9,89.1,39.1,-100.2,32.3,-90.2,-65.3,-3.2,1,0.07,-0.085,-6,-4,1,-1.5},
{6.8,5.4,-4.2,15.1,27.3,-13.4,13.9,-29.6,5.1,-9,-14,6.4,18.8,-3.7,0.5,89.1,13.1,4.5,-12.1,-28.7,89.2,39.2,-100.2,32.3,-90.2,-65.3,-3.2,1,0.07,-0.084,-6,-3.9,1,-1.5},
{6.7,5.4,-4.1,15.1,27.2,-13.4,13.9,-29.3,5.1,-9,-14,6.4,18.6,-3.7,0.5,89.1,12.9,4.5,-12.1,-28.4,89.3,39.3,-100.2,32.3,-90.2,-65.3,-3.2,1,0.07,-0.083,-6,-3.9,1,-1.6},
{6.6,5.4,-4.1,15.2,27,-13.3,13.9,-29.1,5.2,-9,-14,6.5,18.5,-3.7,0.5,89,12.8,4.4,-12.1,-28.2,89.4,39.4,-100.2,32.3,-90.2,-65.2,-3.2,1,0.07,-0.082,-6,-3.9,1,-1.6},
{6.5,5.4,-4.1,15.3,26.9,-13.3,13.9,-28.8,5.3,-9,-14,6.5,18.4,-3.7,0.5,89,12.6,4.4,-12.1,-28,89.5,39.4,-100.2,32.3,-90.2,-65.2,-3.1,1,0.07,-0.081,-6,-3.8,1,-1.6},
{6.4,5.4,-4,15.4,26.7,-13.2,13.9,-28.6,5.4,-9,-14,6.5,18.3,-3.7,0.5,89,12.5,4.4,-12.1,-27.7,89.6,39.5,-100.2,32.3,-90.2,-65.2,-3.1,1,0.07,-0.08,-6,-3.8,1,-1.7},
{6.3,5.4,-4,15.4,26.6,-13.2,13.9,-28.4,5.4,-9,-14,6.6,18.2,-3.7,0.5,88.9,12.4,4.4,-12.1,-27.5,89.7,39.5,-100.2,32.4,-90.2,-65.2,-3.1,1,0.07,-0.079,-6,-3.8,1,-1.7},
{6.2,5.4,-4,15.5,26.4,-13.2,13.9,-28.2,5.5,-9,-14,6.6,18.1,-3.7,0.5,88.9,12.2,4.3,-12.1,-27.3,89.8,39.6,-100.2,32.4,-90.2,-65.2,-3.1,1,0.07,-0.078,-6,-3.8,1,-1.7},
{6.1,5.4,-4,15.5,26.3,-13.1,13.9,-28,5.5,-9,-14,6.6,18,-3.7,0.5,88.9,12.1,4.3,-12.1,-27.1,89.9,39.6,-100.2,32.4,-90.2,-65.2,-3,1,0.07,-0.077,-6,-3.7,1,-1.8},
{6,5.4,-3.9,15.6,26.2,-13.1,13.9,-27.8,5.6,-9,-14,6.6,17.9,-3.7,0.5,88.9,12,4.3,-12.1,-26.9,90,39.7,-100.2,32.4,-90.2,-65.1,-3,1,0.07,-0.076,-6,-3.7,1,-1.8},
{5.9,5.4,-3.9,15.6,26,-13.1,13.9,-27.6,5.6,-9,-14,6.6,17.8,-3.7,0.5,88.8,11.9,4.3,-12.1,-26.7,90,39.7,-100.2,32.4,-90.2,-65.1,-3,1,0.07,-0.075,-6,-3.7,1,-1.8},
{5.8,5.4,-3.9,15.7,25.9,-13,13.9,-27.4,5.7,-9,-14,6.7,17.7,-3.7,0.5,88.8,11.8,4.3,-12.1,-26.5,90.1,39.8,-100.2,32.4,-90.2,-65.1,-3,1,0.07,-0.075,-6,-3.7,1,-1.8},
{5.7,5.4,-3.9,15.7,25.8,-13,13.9,-27.3,5.7,-9,-14,6.7,17.6,-3.7,0.4,88.8,11.7,4.2,-12.1,-26.4,90.2,39.8,-100.2,32.4,-90.2,-65.1,-3,1,0.07,-0.074,-6,-3.6,1,-1.9},
{5.7,5.4,-3.8,15.8,25.7,-13,13.9,-27.1,5.8,-9,-14,6.7,17.5,-3.7,0.4,88.7,11.6,4.2,-12.1,-26.2,90.3,39.9,-100.2,32.4,-90.2,-65.1,-3,1,0.07,-0.073,-6,-3.6,1,-1.9},
{5.6,5.5,-3.8,15.8,25.6,-12.9,13.9,-27,5.8,-9,-14,6.7,17.4,-3.7,0.4,88.7,11.5,4.2,-12.1,-26.1,90.3,39.9,-100.2,32.4,-90.2,-65.1,-2.9,1,0.07,-0.073,-6,-3.6,1,-1.9},
{5.5,5.5,-3.8,15.8,25.5,-12.9,13.9,-26.8,5.8,-9,-14,6.7,17.4,-3.7,0.4,88.7,11.4,4.2,-12.1,-25.9,90.4,40,-100.2,32.4,-90.2,-65.1,-2.9,1,0.07,-0.072,-6,-3.6,1,-1.9},
{5.5,5.5,-3.8,15.9,25.5,-12.9,13.9,-26.7,5.9,-9,-14,6.7,17.3,-3.7,0.4,88.7,11.3,4.2,-12.1,-25.8,90.4,40,-100.2,32.5,-90.2,-65,-2.9,1,0.07,-0.072,-6,-3.6,1,-1.9},
{5.4,5.5,-3.8,15.9,25.4,-12.9,13.9,-26.6,5.9,-9,-14,6.8,17.3,-3.7,0.4,88.6,11.3,4.2,-12.1,-25.7,90.5,40,-100.2,32.5,-90.2,-65,-2.9,1,0.07,-0.071,-6,-3.6,1,-2},
{5.4,5.5,-3.8,15.9,25.3,-12.9,13.9,-26.5,5.9,-9,-14,6.8,17.2,-3.7,0.4,88.6,11.2,4.2,-12.1,-25.6,90.6,40.1,-100.2,32.5,-90.2,-65,-2.9,1,0.07,-0.071,-6,-3.5,1,-2},
{5.4,5.5,-3.8,16,25.3,-12.8,13.9,-26.5,6,-9,-14,6.8,17.2,-3.7,0.4,88.6,11.2,4.2,-12.1,-25.5,90.6,40.1,-100.2,32.5,-90.2,-65,-2.9,1,0.07,-0.071,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.4,6,-9,-14,6.8,17.1,-3.7,0.4,88.5,11.1,4.1,-12.1,-25.5,90.7,40.1,-100.2,32.5,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.3,6,-9,-14,6.8,17.1,-3.7,0.4,88.5,11.1,4.1,-12.1,-25.4,90.7,40.1,-100.2,32.5,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.3,6,-9,-14,6.8,17.1,-3.7,0.4,88.5,11.1,4.1,-12.1,-25.4,90.7,40.1,-100.2,32.5,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.3,6,-9,-14,6.8,17.1,-3.7,0.4,88.3,11.1,4.1,-12.1,-25.4,90.8,40.1,-100.2,32.7,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.3,6,-9,-14,6.8,17.1,-3.7,0.4,88.2,11.1,4.1,-12.1,-25.4,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.3,6,-9,-14,6.8,17.1,-3.7,0.4,88.2,11.1,4.1,-12.1,-25.4,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.3,6,-9,-14,6.8,17.1,-3.7,0.4,88.2,11.1,4.1,-12.1,-25.4,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.3,6,-9,-14,6.8,17.1,-3.7,0.4,88.2,11.1,4.1,-12.1,-25.4,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.3,5.5,-3.7,16,25.2,-12.8,13.9,-26.4,6,-9,-14,6.8,17.1,-3.7,0.4,88.2,11.1,4.1,-12.1,-25.5,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.07,-6,-3.5,1,-2},
{5.4,5.5,-3.8,16,25.3,-12.8,13.9,-26.5,6,-9,-14,6.8,17.2,-3.7,0.4,88.2,11.2,4.2,-12.1,-25.5,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.071,-6,-3.5,1,-2},
{5.4,5.5,-3.8,15.9,25.3,-12.9,13.9,-26.5,5.9,-9,-14,6.8,17.2,-3.7,0.4,88.2,11.2,4.2,-12.1,-25.6,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.071,-6,-3.5,1,-2},
{5.4,5.5,-3.8,15.9,25.4,-12.9,13.9,-26.6,5.9,-9,-14,6.8,17.3,-3.7,0.4,88.2,11.3,4.2,-12.1,-25.7,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.071,-6,-3.6,1,-2},
{5.5,5.5,-3.8,15.9,25.5,-12.9,13.9,-26.7,5.9,-9,-14,6.7,17.3,-3.7,0.4,88.2,11.3,4.2,-12.1,-25.8,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.072,-6,-3.6,1,-1.9},
{5.5,5.5,-3.8,15.8,25.5,-12.9,13.9,-26.8,5.8,-9,-14,6.7,17.4,-3.7,0.4,88.2,11.4,4.2,-12.1,-25.9,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.072,-6,-3.6,1,-1.9},
{5.6,5.5,-3.8,15.8,25.6,-12.9,13.9,-27,5.8,-9,-14,6.7,17.4,-3.7,0.4,88.2,11.5,4.2,-12.1,-26.1,90.9,40.1,-100.2,32.8,-90.2,-65,-2.9,1,0.07,-0.073,-6,-3.6,1,-1.9},
{5.7,5.4,-3.8,15.8,25.7,-13,13.9,-27.1,5.8,-9,-14,6.7,17.5,-3.7,0.4,88.2,11.6,4.2,-12.1,-26.2,90.9,40.1,-100.2,32.8,-90.2,-65,-3,1,0.07,-0.073,-6,-3.6,1,-1.9},
{5.7,5.4,-3.9,15.7,25.8,-13,13.9,-27.3,5.7,-9,-14,6.7,17.6,-3.7,0.4,88.2,11.7,4.2,-12.1,-26.4,90.9,40.1,-100.2,32.8,-90.2,-65,-3,1,0.07,-0.074,-6,-3.6,1,-1.9},
{5.8,5.4,-3.9,15.7,25.9,-13,13.9,-27.4,5.7,-9,-14,6.7,17.7,-3.7,0.5,88.2,11.8,4.3,-12.1,-26.5,90.9,40.1,-100.2,32.8,-90.2,-65,-3,1,0.07,-0.075,-6,-3.7,1,-1.8},
{5.9,5.4,-3.9,15.6,26,-13.1,13.9,-27.6,5.6,-9,-14,6.6,17.8,-3.7,0.5,88.2,11.9,4.3,-12.1,-26.7,90.9,40.1,-100.2,32.8,-90.2,-65,-3,1,0.07,-0.075,-6,-3.7,1,-1.8},
{6,5.4,-3.9,15.6,26.2,-13.1,13.9,-27.8,5.6,-9,-14,6.6,17.9,-3.7,0.5,88.2,12,4.3,-12.1,-26.9,90.9,40.1,-100.2,32.8,-90.2,-65,-3,1,0.07,-0.076,-6,-3.7,1,-1.8},
{6.1,5.4,-4,15.5,26.3,-13.1,13.9,-28,5.5,-9,-14,6.6,18,-3.7,0.5,88.2,12.1,4.3,-12.1,-27.1,90.9,40.1,-100.2,32.8,-90.2,-65,-3,1,0.07,-0.077,-6,-3.7,1,-1.8},
{6.2,5.4,-4,15.5,26.4,-13.2,13.9,-28.2,5.5,-9,-14,6.6,18.1,-3.7,0.5,88.2,12.2,4.3,-12.1,-27.3,90.8,40.1,-100.3,32.8,-90.2,-65,-3.1,1,0.07,-0.078,-6,-3.8,1,-1.7},
{6.3,5.4,-4,15.4,26.6,-13.2,13.9,-28.4,5.4,-9,-14,6.6,18.2,-3.7,0.5,88.1,12.4,4.4,-12.1,-27.5,90.4,39.8,-100.2,32.9,-90.2,-65.1,-3.1,1,0.07,-0.079,-6,-3.8,1,-1.7},
{6.4,5.4,-4,15.4,26.7,-13.2,13.9,-28.6,5.4,-9,-14,6.5,18.3,-3.7,0.5,88.1,12.5,4.4,-12.1,-27.7,90.2,39.6,-100.2,33,-90.2,-65.1,-3.1,1,0.07,-0.08,-6,-3.8,1,-1.7},
{6.5,5.4,-4.1,15.3,26.9,-13.3,13.9,-28.8,5.3,-9,-14,6.5,18.4,-3.7,0.5,88.1,12.6,4.4,-12.1,-28,90.2,39.6,-100.2,33,-90.2,-65.1,-3.1,1,0.07,-0.081,-6,-3.8,1,-1.6},
{6.6,5.4,-4.1,15.2,27,-13.3,13.9,-29.1,5.2,-9,-14,6.5,18.5,-3.7,0.5,88.1,12.8,4.4,-12.1,-28.2,90.2,39.6,-100.2,33,-90.2,-65.1,-3.2,1,0.07,-0.082,-6,-3.9,1,-1.6},
{6.7,5.4,-4.1,15.1,27.2,-13.4,13.9,-29.3,5.1,-9,-14,6.4,18.6,-3.7,0.5,88.1,12.9,4.5,-12.1,-28.4,90.2,39.6,-100.2,33,-90.2,-65.1,-3.2,1,0.07,-0.083,-6,-3.9,1,-1.6},
{6.8,5.4,-4.2,15.1,27.3,-13.4,13.9,-29.6,5.1,-9,-14,6.4,18.8,-3.7,0.5,88.1,13.1,4.5,-12.1,-28.7,90.2,39.6,-100.2,33,-90.2,-65.1,-3.2,1,0.07,-0.084,-6,-3.9,1,-1.5},
{6.9,5.4,-4.2,15,27.5,-13.5,13.9,-29.8,5,-9,-14,6.4,18.9,-3.7,0.5,88.1,13.2,4.5,-12.1,-28.9,90.2,39.6,-100.3,33,-90.2,-65.1,-3.2,1,0.07,-0.085,-6,-4,1,-1.5},
{7.1,5.4,-4.2,14.9,27.7,-13.5,13.9,-30.1,4.9,-9,-14,6.3,19,-3.7,0.6,88.1,13.4,4.6,-12.1,-29.2,89.9,39.4,-100.2,33,-90.2,-65.1,-3.3,1,0.07,-0.086,-6,-4,1,-1.5},
{7.2,5.4,-4.3,14.8,27.8,-13.6,13.9,-30.3,4.8,-9,-14,6.3,19.1,-3.7,0.6,88.1,13.6,4.6,-12.1,-29.5,89.6,39.2,-100.3,33,-90.2,-65.2,-3.3,1,0.07,-0.087,-6,-4,1,-1.4},
{7.3,5.4,-4.3,14.8,28,-13.6,13.9,-30.6,4.8,-9,-14,6.3,19.3,-3.7,0.6,88.1,13.7,4.6,-12.1,-29.7,89.6,39.2,-100.3,33,-90.2,-65.2,-3.3,1,0.07,-0.089,-6,-4.1,1,-1.4},
{7.4,5.4,-4.4,14.7,28.2,-13.7,13.9,-30.8,4.7,-9,-14,6.2,19.4,-3.7,0.6,88.1,13.9,4.6,-12.1,-30,89.6,39.2,-100.3,33,-90.2,-65.2,-3.4,1,0.07,-0.09,-6,-4.1,1,-1.3},
{7.5,5.4,-4.4,14.6,28.4,-13.7,13.9,-31.1,4.6,-9,-14,6.2,19.5,-3.7,0.6,88.1,14,4.7,-12.1,-30.2,89.3,38.9,-100.2,33.1,-90.1,-65.3,-3.4,1,0.07,-0.091,-6,-4.1,1,-1.3},
{7.7,5.4,-4.4,14.5,28.6,-13.8,13.9,-31.4,4.5,-9,-14,6.2,19.7,-3.7,0.6,88.1,14.2,4.7,-12.1,-30.5,89.3,38.9,-100.2,33.1,-90.1,-65.3,-3.4,1,0.07,-0.092,-6,-4.2,1,-1.3},
{7.8,5.4,-4.5,14.4,28.7,-13.8,13.9,-31.6,4.4,-9,-14,6.1,19.8,-3.7,0.6,88.1,14.4,4.7,-12.1,-30.8,89.3,38.9,-100.2,33.1,-90.1,-65.3,-3.4,1,0.07,-0.094,-6,-4.2,1,-1.2},
{7.9,5.4,-4.5,14.3,28.9,-13.9,13.9,-31.9,4.3,-9,-14,6.1,19.9,-3.7,0.6,88.1,14.5,4.8,-12.1,-31.1,89.3,38.9,-100.2,33.1,-90.1,-65.3,-3.5,1,0.07,-0.095,-6,-4.2,1,-1.2},
{8,5.4,-4.6,14.3,29.1,-13.9,13.9,-32.2,4.3,-9,-14,6.1,20.1,-3.7,0.6,88.1,14.7,4.8,-12.1,-31.3,89.3,38.9,-100.2,33.1,-90.1,-65.3,-3.5,1,0.07,-0.096,-6,-4.3,1,-1.1},
{8.2,5.4,-4.6,14.2,29.3,-14,13.9,-32.4,4.2,-9,-14,6,20.2,-3.7,0.6,88.1,14.9,4.8,-12.1,-31.6,89.3,38.9,-100.2,33.1,-90.1,-65.3,-3.5,1,0.07,-0.097,-6,-4.3,1,-1.1},
{8.3,5.4,-4.6,14.1,29.5,-14,13.9,-32.7,4.1,-9,-14,6,20.3,-3.7,0.7,88.1,15,4.9,-12.1,-31.9,88.9,38.7,-100.2,33.1,-90.2,-65.3,-3.6,1,0.07,-0.099,-6,-4.4,1,-1},
{8.4,5.4,-4.7,14,29.6,-14.1,13.9,-33,4,-9,-14,6,20.5,-3.7,0.7,88.2,15.2,4.9,-12.1,-32.1,88.6,38.4,-100.3,33.1,-90.2,-65.4,-3.6,1,0.07,-0.1,-6,-4.4,1,-1},
{8.5,5.4,-4.7,13.9,29.8,-14.1,13.9,-33.2,3.9,-9,-14,5.9,20.6,-3.7,0.7,88.2,15.4,4.9,-12.1,-32.4,88.6,38.4,-100.3,33.1,-90.2,-65.4,-3.6,1,0.07,-0.101,-6,-4.4,1,-1},
{8.7,5.4,-4.8,13.8,30,-14.2,13.9,-33.5,3.8,-9,-14,5.9,20.7,-3.7,0.7,88.2,15.5,4.9,-12.1,-32.6,88.6,38.4,-100.3,33.1,-90.2,-65.4,-3.7,1,0.07,-0.103,-6,-4.5,1,-0.9},
{8.8,5.4,-4.8,13.7,30.2,-14.3,13.9,-33.7,3.7,-9,-14,5.8,20.9,-3.7,0.7,88.3,15.7,5,-12.1,-32.9,88.2,38.2,-100.3,33.1,-90.1,-65.5,-3.7,1,0.07,-0.104,-6,-4.5,1,-0.9},
{8.9,5.4,-4.8,13.7,30.4,-14.3,13.9,-34,3.7,-9,-14,5.8,21,-3.7,0.7,88.3,15.9,5,-12.1,-33.2,88.2,38.2,-100.3,33.1,-90.1,-65.5,-3.7,1,0.07,-0.105,-6,-4.6,1,-0.8},
{9,5.4,-4.9,13.6,30.5,-14.4,13.9,-34.2,3.6,-9,-14,5.8,21.1,-3.7,0.7,88.3,16,5,-12.1,-33.4,88.2,38.2,-100.3,33.1,-90.1,-65.5,-3.8,1,0.07,-0.106,-6,-4.6,1,-0.8},
{9.1,5.4,-4.9,13.5,30.7,-14.4,13.9,-34.5,3.5,-9,-14,5.7,21.2,-3.7,0.7,88.3,16.2,5.1,-12.1,-33.7,88.2,38.2,-100.3,33.1,-90.1,-65.5,-3.8,1,0.07,-0.108,-6,-4.6,1,-0.7},
{9.2,5.4,-4.9,13.4,30.9,-14.5,13.9,-34.7,3.4,-9,-14,5.7,21.4,-3.7,0.7,88.3,16.3,5.1,-12.1,-33.9,88.2,38.2,-100.3,33.1,-90.1,-65.5,-3.8,1,0.07,-0.109,-6,-4.7,1,-0.7},
{9.3,5.4,-5,13.3,31,-14.5,13.9,-35,3.3,-9,-14,5.7,21.5,-3.7,0.7,88.4,16.5,5.1,-12.1,-34.1,87.8,37.9,-100.3,33,-90.2,-65.5,-3.8,1,0.07,-0.11,-6,-4.7,1,-0.7},
{9.5,5.4,-5,13.2,31.2,-14.5,13.9,-35.2,3.2,-9,-14,5.6,21.6,-3.7,0.8,88.4,16.6,5.1,-12.1,-34.4,87.8,37.9,-100.3,33,-90.2,-65.5,-3.9,1,0.07,-0.111,-6,-4.7,1,-0.6},
{9.6,5.4,-5.1,13.2,31.4,-14.6,13.9,-35.4,3.2,-9,-14,5.6,21.7,-3.7,0.8,88.5,16.8,5.2,-12.1,-34.6,87.4,37.6,-100.3,33,-90.1,-65.6,-3.9,1,0.07,-0.113,-6,-4.8,1,-0.6},
{9.7,5.4,-5.1,13.1,31.5,-14.6,13.9,-35.6,3.1,-9,-14,5.6,21.8,-3.7,0.8,88.5,16.9,5.2,-12.1,-34.8,87.4,37.6,-100.3,33,-90.1,-65.6,-3.9,1,0.07,-0.114,-6,-4.8,1,-0.5},
{9.8,5.4,-5.1,13,31.7,-14.7,13.9,-35.9,3,-9,-14,5.5,21.9,-3.7,0.8,88.5,17,5.2,-12.1,-35,87.4,37.6,-100.3,33,-90.1,-65.6,-4,1,0.07,-0.115,-6,-4.8,1,-0.5},
{9.9,5.4,-5.2,12.9,31.8,-14.7,13.9,-36.1,2.9,-9,-14,5.5,22,-3.7,0.8,88.5,17.2,5.2,-12.1,-35.2,87.3,37.6,-100.3,33,-90.1,-65.6,-4,1,0.07,-0.116,-6,-4.9,1,-0.5},
{9.9,5.4,-5.2,12.9,31.9,-14.8,13.9,-36.3,2.9,-9,-14,5.5,22.1,-3.7,0.8,88.6,17.3,5.3,-12.1,-35.4,87,37.4,-100.3,33,-90.2,-65.7,-4,1,0.07,-0.117,-6,-4.9,1,-0.4},
{10,5.4,-5.2,12.8,32.1,-14.8,13.9,-36.5,2.8,-9,-14,5.4,22.2,-3.7,0.8,88.8,17.4,5.3,-12.1,-35.6,86.8,37.3,-100.2,32.9,-90.2,-65.7,-4,1,0.07,-0.118,-6,-4.9,1,-0.4},
{10.1,5.4,-5.3,12.7,32.2,-14.9,13.9,-36.6,2.7,-9,-14,5.4,22.3,-3.7,0.8,88.8,17.5,5.3,-12.1,-35.8,86.8,37.3,-100.2,32.9,-90.2,-65.7,-4.1,1,0.07,-0.119,-6,-5,1,-0.4},
{10.2,5.4,-5.3,12.6,32.3,-14.9,13.9,-36.8,2.6,-9,-14,5.4,22.4,-3.7,0.8,88.8,17.7,5.3,-12.1,-36,86.8,37.3,-100.2,32.9,-90.2,-65.7,-4.1,1,0.07,-0.12,-6,-5,1,-0.3},
{10.3,5.4,-5.3,12.6,32.5,-14.9,13.9,-37,2.6,-9,-14,5.3,22.5,-3.8,0.8,88.8,17.8,5.3,-12.1,-36.2,86.8,37.3,-100.2,32.9,-90.2,-65.7,-4.1,1,0.07,-0.121,-6,-5,1,-0.3},
{10.4,5.4,-5.3,12.5,32.6,-15,13.9,-37.1,2.5,-9,-14,5.3,22.6,-3.8,0.8,88.9,17.9,5.4,-12.1,-36.3,86.6,37.1,-100.3,32.8,-90.2,-65.7,-4.1,1,0.07,-0.122,-6,-5,1,-0.3},
{10.4,5.4,-5.4,12.5,32.7,-15,13.9,-37.3,2.5,-9,-14,5.3,22.7,-3.8,0.8,88.9,18,5.4,-12.1,-36.5,86.6,37.1,-100.3,32.8,-90.2,-65.7,-4.2,1,0.07,-0.123,-6,-5.1,1,-0.2},
{10.5,5.4,-5.4,12.4,32.8,-15,13.9,-37.4,2.4,-9,-14,5.3,22.7,-3.8,0.9,88.9,18.1,5.4,-12.1,-36.6,86.6,37.1,-100.3,32.8,-90.2,-65.7,-4.2,1,0.07,-0.124,-6,-5.1,1,-0.2},
{10.6,5.4,-5.4,12.4,32.9,-15.1,13.9,-37.6,2.4,-9,-14,5.3,22.8,-3.8,0.9,88.9,18.1,5.4,-12.1,-36.8,86.6,37.1,-100.3,32.8,-90.2,-65.7,-4.2,1,0.07,-0.125,-6,-5.1,1,-0.2},
{10.6,5.4,-5.4,12.3,33,-15.1,13.9,-37.7,2.3,-9,-14,5.2,22.9,-3.8,0.9,88.9,18.2,5.4,-12.1,-36.9,86.6,37.1,-100.3,32.8,-90.2,-65.7,-4.2,1,0.07,-0.125,-6,-5.1,1,-0.2},
{10.7,5.3,-5.5,12.3,33.1,-15.1,13.9,-37.8,2.3,-9,-14,5.2,22.9,-3.8,0.9,89.1,18.3,5.4,-12.1,-37,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.2,1,0.07,-0.126,-6,-5.2,1,-0.1},
{10.7,5.3,-5.5,12.2,33.1,-15.1,13.9,-37.9,2.2,-9,-14,5.2,23,-3.8,0.9,89.1,18.4,5.5,-12.1,-37.1,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.2,1,0.07,-0.127,-6,-5.2,1,-0.1},
{10.8,5.3,-5.5,12.2,33.2,-15.2,13.9,-38,2.2,-9,-14,5.2,23,-3.8,0.9,89.1,18.4,5.5,-12.1,-37.2,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.127,-6,-5.2,1,-0.1},
{10.8,5.3,-5.5,12.2,33.3,-15.2,13.9,-38.1,2.2,-9,-14,5.2,23.1,-3.8,0.9,89.1,18.5,5.5,-12.1,-37.3,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.128,-6,-5.2,1,-0.1},
{10.9,5.3,-5.5,12.1,33.3,-15.2,13.9,-38.2,2.1,-9,-14,5.2,23.1,-3.8,0.9,89.1,18.6,5.5,-12.1,-37.4,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.128,-6,-5.2,1,-0.1},
{10.9,5.3,-5.5,12.1,33.4,-15.2,13.9,-38.3,2.1,-9,-14,5.1,23.2,-3.8,0.9,89.1,18.6,5.5,-12.1,-37.5,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.129,-6,-5.2,1,-0},
{10.9,5.3,-5.5,12.1,33.4,-15.2,13.9,-38.4,2.1,-9,-14,5.1,23.2,-3.8,0.9,89.1,18.6,5.5,-12.1,-37.5,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.129,-6,-5.3,1,-0},
{10.9,5.3,-5.6,12,33.5,-15.2,13.9,-38.4,2,-9,-14,5.1,23.2,-3.8,0.9,89.1,18.7,5.5,-12.1,-37.6,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.129,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.5,-15.2,13.9,-38.4,2,-9,-14,5.1,23.2,-3.8,0.9,89.1,18.7,5.5,-12.1,-37.6,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.5,-15.3,13.9,-38.5,2,-9,-14,5.1,23.3,-3.8,0.9,89.1,18.7,5.5,-12.1,-37.7,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.5,-15.3,13.9,-38.5,2,-9,-14,5.1,23.3,-3.8,0.9,89.1,18.7,5.5,-12.1,-37.7,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.6,-15.3,13.9,-38.5,2,-9,-14,5.1,23.3,-3.8,0.9,89.1,18.8,5.5,-12.1,-37.7,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.6,-15.3,13.9,-38.5,2,-9,-14,5.1,23.3,-3.8,0.9,89.1,18.8,5.5,-12.1,-37.7,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.6,-15.3,13.9,-38.5,2,-9,-14,5.1,23.3,-3.8,0.9,89.1,18.8,5.5,-12.1,-37.7,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.5,-15.3,13.9,-38.5,2,-9,-14,5.1,23.3,-3.8,0.9,89.1,18.7,5.5,-12.1,-37.7,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.5,-15.3,13.9,-38.5,2,-9,-14,5.1,23.3,-3.8,0.9,89.1,18.7,5.5,-12.1,-37.7,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{11,5.3,-5.6,12,33.5,-15.2,13.9,-38.4,2,-9,-14,5.1,23.2,-3.8,0.9,89.1,18.7,5.5,-12.1,-37.6,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.13,-6,-5.3,1,-0},
{10.9,5.3,-5.6,12,33.5,-15.2,13.9,-38.4,2,-9,-14,5.1,23.2,-3.8,0.9,89.1,18.7,5.5,-12.1,-37.6,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.129,-6,-5.3,1,-0},
{10.9,5.3,-5.5,12.1,33.4,-15.2,13.9,-38.4,2.1,-9,-14,5.1,23.2,-3.8,0.9,89.1,18.6,5.5,-12.1,-37.5,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.129,-6,-5.3,1,-0},
{10.9,5.3,-5.5,12.1,33.4,-15.2,13.9,-38.3,2.1,-9,-14,5.1,23.2,-3.8,0.9,89.1,18.6,5.5,-12.1,-37.5,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.129,-6,-5.2,1,-0},
{10.9,5.3,-5.5,12.1,33.3,-15.2,13.9,-38.2,2.1,-9,-14,5.2,23.1,-3.8,0.9,89.1,18.6,5.5,-12.1,-37.4,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.128,-6,-5.2,1,-0.1},
{10.8,5.3,-5.5,12.2,33.3,-15.2,13.9,-38.1,2.2,-9,-14,5.2,23.1,-3.8,0.9,89.1,18.5,5.5,-12.1,-37.3,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.128,-6,-5.2,1,-0.1},
{10.8,5.3,-5.5,12.2,33.2,-15.2,13.9,-38,2.2,-9,-14,5.2,23,-3.8,0.9,89.1,18.4,5.5,-12.1,-37.2,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.3,1,0.07,-0.127,-6,-5.2,1,-0.1},
{10.7,5.3,-5.5,12.2,33.1,-15.1,13.9,-37.9,2.2,-9,-14,5.2,23,-3.8,0.9,89.1,18.4,5.5,-12.1,-37.1,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.2,1,0.07,-0.127,-6,-5.2,1,-0.1},
{10.7,5.3,-5.5,12.3,33.1,-15.1,13.9,-37.8,2.3,-9,-14,5.2,22.9,-3.8,0.9,89.1,18.3,5.4,-12.1,-37,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.2,1,0.07,-0.126,-6,-5.2,1,-0.1},
{10.6,5.4,-5.4,12.3,33,-15.1,13.9,-37.7,2.3,-9,-14,5.2,22.9,-3.8,0.9,89.1,18.2,5.4,-12.1,-36.9,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.2,1,0.07,-0.125,-6,-5.1,1,-0.2},
{10.6,5.4,-5.4,12.4,32.9,-15.1,13.9,-37.6,2.4,-9,-14,5.3,22.8,-3.8,0.9,89.1,18.1,5.4,-12.1,-36.8,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.2,1,0.07,-0.125,-6,-5.1,1,-0.2},
{10.5,5.4,-5.4,12.4,32.8,-15,13.9,-37.4,2.4,-9,-14,5.3,22.7,-3.8,0.9,89.1,18.1,5.4,-12.1,-36.6,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.2,1,0.07,-0.124,-6,-5.1,1,-0.2},
{10.4,5.4,-5.4,12.5,32.7,-15,13.9,-37.3,2.5,-9,-14,5.3,22.7,-3.8,0.8,89.1,18,5.4,-12.1,-36.5,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.2,1,0.07,-0.123,-6,-5.1,1,-0.2},
{10.4,5.4,-5.3,12.5,32.6,-15,13.9,-37.1,2.5,-9,-14,5.3,22.6,-3.8,0.8,89.1,17.9,5.4,-12.1,-36.3,86.2,36.8,-100.2,32.6,-90.2,-65.8,-4.1,1,0.07,-0.122,-6,-5,1,-0.3},
{10.3,5.4,-5.3,12.6,32.5,-14.9,13.9,-37,2.6,-9,-14,5.3,22.5,-3.8,0.8,89.1,17.8,5.3,-12.1,-36.2,86.3,36.8,-100.2,32.6,-90.2,-65.8,-4.1,1,0.07,-0.121,-6,-5,1,-0.3},
{10.2,5.4,-5.3,12.6,32.3,-14.9,13.9,-36.8,2.6,-9,-14,5.4,22.4,-3.7,0.8,89.2,17.7,5.3,-12.1,-36,86.4,36.9,-100.3,32.6,-90.2,-65.8,-4.1,1,0.07,-0.12,-6,-5,1,-0.3},
{10.1,5.4,-5.3,12.7,32.2,-14.9,13.9,-36.6,2.7,-9,-14,5.4,22.3,-3.7,0.8,89.2,17.5,5.3,-12.1,-35.8,86.5,37,-100.3,32.5,-90.2,-65.8,-4.1,1,0.07,-0.119,-6,-5,1,-0.4},
{10,5.4,-5.2,12.8,32.1,-14.8,13.9,-36.5,2.8,-9,-14,5.4,22.2,-3.7,0.8,89.2,17.4,5.3,-12.1,-35.6,86.5,37,-100.3,32.5,-90.2,-65.8,-4,1,0.07,-0.118,-6,-4.9,1,-0.4},
{9.9,5.4,-5.2,12.9,31.9,-14.8,13.9,-36.3,2.9,-9,-14,5.5,22.1,-3.7,0.8,89.3,17.3,5.3,-12.1,-35.4,86.6,37.1,-100.3,32.5,-90.2,-65.8,-4,1,0.07,-0.117,-6,-4.9,1,-0.4},
{9.9,5.4,-5.2,12.9,31.8,-14.7,13.9,-36.1,2.9,-9,-14,5.5,22,-3.7,0.8,89.3,17.2,5.2,-12.1,-35.2,86.7,37.1,-100.3,32.5,-90.2,-65.8,-4,1,0.07,-0.116,-6,-4.9,1,-0.5},
{9.8,5.4,-5.1,13,31.7,-14.7,13.9,-35.9,3,-9,-14,5.5,21.9,-3.7,0.8,89.3,17,5.2,-12.1,-35,86.8,37.2,-100.3,32.4,-90.2,-65.8,-4,1,0.07,-0.115,-6,-4.8,1,-0.5},
{9.7,5.4,-5.1,13.1,31.5,-14.6,13.9,-35.6,3.1,-9,-14,5.6,21.8,-3.7,0.8,89.3,16.9,5.2,-12.1,-34.8,86.8,37.3,-100.3,32.4,-90.2,-65.8,-3.9,1,0.07,-0.114,-6,-4.8,1,-0.5},
{9.6,5.4,-5.1,13.2,31.4,-14.6,13.9,-35.4,3.2,-9,-14,5.6,21.7,-3.7,0.8,89.3,16.8,5.2,-12.1,-34.6,86.9,37.4,-100.3,32.4,-90.2,-65.7,-3.9,1,0.07,-0.113,-6,-4.8,1,-0.6},
{9.5,5.4,-5,13.2,31.2,-14.5,13.9,-35.2,3.2,-9,-14,5.6,21.6,-3.7,0.8,89.3,16.6,5.1,-12.1,-34.4,87,37.5,-100.3,32.4,-90.2,-65.7,-3.9,1,0.07,-0.111,-6,-4.7,1,-0.6},
{9.3,5.4,-5,13.3,31,-14.5,13.9,-35,3.3,-9,-14,5.7,21.5,-3.7,0.7,89.3,16.5,5.1,-12.1,-34.1,87.1,37.5,-100.2,32.4,-90.2,-65.7,-3.8,1,0.07,-0.11,-6,-4.7,1,-0.7},
{9.2,5.4,-4.9,13.4,30.9,-14.5,13.9,-34.7,3.4,-9,-14,5.7,21.4,-3.7,0.7,89.3,16.3,5.1,-12.1,-33.9,87.2,37.7,-100.3,32.4,-90.2,-65.7,-3.8,1,0.07,-0.109,-6,-4.7,1,-0.7},
{9.1,5.4,-4.9,13.5,30.7,-14.4,13.9,-34.5,3.5,-9,-14,5.7,21.2,-3.7,0.7,89.3,16.2,5.1,-12.1,-33.7,87.3,37.8,-100.3,32.4,-90.2,-65.6,-3.8,1,0.07,-0.108,-6,-4.6,1,-0.7},
{9,5.4,-4.9,13.6,30.5,-14.4,13.9,-34.2,3.6,-9,-14,5.8,21.1,-3.7,0.7,89.3,16,5,-12.1,-33.4,87.4,37.8,-100.3,32.4,-90.2,-65.6,-3.8,1,0.07,-0.106,-6,-4.6,1,-0.8},
{8.9,5.4,-4.8,13.7,30.4,-14.3,13.9,-34,3.7,-9,-14,5.8,21,-3.7,0.7,89.3,15.9,5,-12.1,-33.2,87.4,37.9,-100.2,32.4,-90.2,-65.6,-3.7,1,0.07,-0.105,-6,-4.6,1,-0.8},
{8.8,5.4,-4.8,13.7,30.2,-14.3,13.9,-33.7,3.7,-9,-14,5.8,20.9,-3.7,0.7,89.3,15.7,5,-12.1,-32.9,87.6,38,-100.2,32.4,-90.2,-65.6,-3.7,1,0.07,-0.104,-6,-4.5,1,-0.9},
{8.7,5.4,-4.8,13.8,30,-14.2,13.9,-33.5,3.8,-9,-14,5.9,20.7,-3.7,0.7,89.3,15.5,4.9,-12.1,-32.6,87.7,38.1,-100.2,32.4,-90.2,-65.6,-3.7,1,0.07,-0.103,-6,-4.5,1,-0.9},
{8.5,5.4,-4.7,13.9,29.8,-14.1,13.9,-33.2,3.9,-9,-14,5.9,20.6,-3.7,0.7,89.3,15.4,4.9,-12.1,-32.4,87.7,38.1,-100.2,32.4,-90.2,-65.5,-3.6,1,0.07,-0.101,-6,-4.4,1,-1},
{8.4,5.4,-4.7,14,29.6,-14.1,13.9,-33,4,-9,-14,6,20.5,-3.7,0.7,89.4,15.2,4.9,-12.1,-32.1,87.8,38.2,-100.2,32.3,-90.2,-65.5,-3.6,1,0.07,-0.1,-6,-4.4,1,-1},
}},
["WALK@Greatsword"] = { base = false, dur = 1, set = {loop = true, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootRoll","RootX","RootY","RootYaw","WaistPitch","WaistRoll","WaistYaw"}, v = {
{8.3,-0.3,-3.6,20,52.6,-8.1,7.3,-55.7,-20,-9,-14,-3.4,46.2,-4.2,0.7,86.5,14.4,4.2,-1.8,-55.8,86.3,15.9,-100.4,26.8,-90.1,-67.6,-4.7,-0,-0,-0.33,-5,-5.8,-0,9},
{10.3,-0.4,-3.2,20,51.9,-7.5,7.2,-57,-19.9,-9,-14,-3.4,49,-4.9,1,86.5,16.6,5.1,-1.8,-60.8,86.3,16,-100.4,26.8,-90.1,-67.7,-4.7,-0.1,-0.011,-0.329,-5,-5.7,-0.1,9},
{12.1,-0.6,-2.7,20,50.9,-6.9,7.2,-57.9,-19.5,-9,-14,-3.3,51.3,-5.5,1.4,87.3,18.8,6,-1.8,-65.3,85.9,16.3,-100.3,26.3,-90.2,-67.7,-4.6,-0.3,-0.023,-0.325,-4.9,-5.7,-0.3,8.8},
{13.7,-0.7,-2.2,20,49.6,-6.1,7.1,-58.4,-18.8,-9,-14,-3.2,-0,-0,0,88,21,6.9,-1.9,-69.5,85.7,16.7,-100.3,26,-90.1,-67.7,-4.5,-0.4,-0.034,-0.319,-4.8,-5.5,-0.4,8.6},
{15.1,-0.8,-1.7,20,48.1,-5.3,7,-58.6,-17.9,-9,-14,-3.1,-0,-0,0,88.5,23.2,7.9,-2,-73.4,85.7,17.4,-100.3,25.7,-90.2,-67.7,-4.4,-0.5,-0.045,-0.31,-4.6,-5.3,-0.5,8.2},
{16.4,-1,-1.1,20,46.4,-4.4,6.8,-58.3,-16.8,-9,-14,-2.9,-0,-0,0,89.1,25.6,8.9,-2.2,-76.9,85.8,18.1,-100.3,25.4,-90.2,-67.7,-4.2,-0.6,-0.055,-0.3,-4.3,-5.1,-0.6,7.8},
{17.5,-1.2,-0.7,20,44.5,-3.5,6.6,-57.9,-15.4,-9,-14,-2.8,-0,-0,0,89.6,28,9.9,-2.4,-80,86,18.8,-100.3,25.3,-90.1,-67.7,-3.9,-0.7,-0.065,-0.289,-4,-4.8,-0.7,7.3},
{18.5,-1.3,-0.2,20,42.5,-2.7,6.4,-57.1,-13.8,-9,-14,-2.5,-0,-0,0,89.8,30.4,10.9,-2.6,-82.9,86.5,19.7,-100.3,25.2,-90.2,-67.6,-3.7,-0.8,-0.074,-0.276,-3.7,-4.5,-0.8,6.7},
{19.4,-1.5,0.2,20,40.4,-1.9,6.2,-56.3,-12.1,-9,-14,-2.3,-0,-0,0,90,33,11.9,-2.8,-85.4,87,20.6,-100.3,25.3,-90.1,-67.5,-3.5,-0.9,-0.082,-0.264,-3.3,-4.3,-0.9,6},
{20.3,-1.7,0.5,20,38.4,-1.1,5.9,-55.3,-10.1,-9,-14,-2,-0,-0,0,90,35.6,12.9,-3.1,-87.5,87.7,21.5,-100.3,25.3,-90.2,-67.4,-3.3,-1,-0.089,-0.251,-2.9,-4,-1,5.3},
{21,-1.8,0.8,20,36.4,-0.4,5.6,-54.3,-8,-9,-14,-1.7,-0,-0,0,89.9,38.2,13.9,-3.4,-89.4,88.6,22.3,-100.3,25.6,-90.1,-67.3,-3,-1.1,-0.095,-0.24,-2.5,-3.7,-1.1,4.5},
{21.8,-1.9,0.9,20,34.4,0.2,5.3,-53.4,-5.8,-9,-14,-1.4,-0,-0,0,89.7,40.9,14.8,-3.7,-90.9,89.5,22.8,-100.3,25.5,-90.2,-67.2,-2.8,-1.1,-0.1,-0.23,-2,-3.5,-1.1,3.7},
{22.7,-2,1.1,20,32.6,0.7,5,-52.6,-3.4,-9,-14,-1.1,-0,-0,0,89.3,43.6,15.6,-4,-92.1,90.6,23.5,-100.3,25.9,-90.1,-67,-2.7,-1.2,-0.105,-0.221,-1.5,-3.3,-1.2,2.8},
{23.6,-2,1.2,20,31,1.1,4.7,-51.9,-1,-9,-14,-0.7,-0,-0,0,89,46.3,16.3,-4.3,-92.9,91.5,24,-100.3,25.9,-90.2,-67,-2.6,-1.2,-0.108,-0.215,-1,-3.1,-1.2,1.9},
{24.5,-2.1,1.2,20,29.5,1.5,4.3,-51.5,1.5,-9,-14,-0.4,-0,-0,0,88.3,49,17,-4.7,-93.4,92.6,24.4,-100.3,26.5,-90.1,-66.8,-2.5,-1.2,-0.109,-0.211,-0.5,-3.1,-1.2,0.9},
{25.6,-2,1.2,20,28.2,1.7,4,-51.4,4,-9,-14,-0,-0,-0,0,87.5,51.5,17.4,-5,-93.6,93.6,24.7,-100.2,26.8,-90.2,-66.7,-2.5,-1.2,-0.11,-0.21,-0,-3,-1.2,0},
{26.9,-1.9,1.2,21.3,27.1,1.8,3.7,-51.5,6.5,-9,-14,0.4,-0,-0,0,86.7,53.9,17.8,-5.3,-93.4,94.5,24.9,-100.2,27.4,-90.2,-66.6,-2.5,-1.2,-0.109,-0.211,0.5,-3.1,-1.2,-0.9},
{28.2,-1.8,1.1,22.5,26.2,1.9,3.3,-51.9,9,-9,-14,0.7,-0,-0,0,86.7,56.1,18,-5.7,-92.9,94.5,24.9,-100.2,27.4,-90.2,-66.6,-2.6,-1.2,-0.108,-0.215,1,-3.1,-1.2,-1.9},
{29.7,-1.6,1,23.7,25.5,1.9,3,-52.5,11.4,-9,-14,1.1,-0,-0,0,86.4,58.1,18,-6,-92,95.2,25,-100.2,27.5,-90.2,-66.5,-2.7,-1.2,-0.105,-0.221,1.5,-3.3,-1.2,-2.8},
{31.3,-1.4,0.9,24.9,24.8,1.8,2.7,-53.3,13.8,-9,-14,1.4,-0,-0,0,86.4,59.9,17.9,-6.3,-90.8,95.2,25,-100.2,27.5,-90.2,-66.5,-2.8,-1.1,-0.1,-0.23,2,-3.5,-1.1,-3.7},
{32.9,-1.1,0.8,26,24.3,1.6,2.4,-54.2,16,-9,-14,1.7,-0,-0,0,86.4,61.3,17.7,-6.6,-89.3,95.2,25,-100.2,27.5,-90.2,-66.5,-3,-1.1,-0.095,-0.24,2.5,-3.7,-1.1,-4.5},
{34.6,-0.8,0.7,27.1,23.8,1.3,2.1,-55.2,18.1,-9,-14,2,-0,-0,0,86.4,62.4,17.3,-6.9,-87.4,95.2,25,-100.2,27.5,-90.2,-66.5,-3.3,-1,-0.089,-0.251,2.9,-4,-1,-5.3},
{36.3,-0.4,0.5,28,23.3,1,1.8,-56.1,20.1,-9,-14,2.3,-0,-0,0,86.4,63.1,16.7,-7.2,-85.2,95.2,25,-100.2,27.5,-90.2,-66.6,-3.5,-0.9,-0.082,-0.264,3.3,-4.3,-0.9,-6},
{38,0,0.3,28.9,22.7,0.6,1.6,-57,21.8,-9,-14,2.5,-0,-0,0,85.7,63.4,16,-7.4,-82.7,94.5,25.3,-100.2,28.6,-90.1,-66.7,-3.7,-0.8,-0.074,-0.276,3.7,-4.5,-0.8,-6.7},
{39.6,0.5,0.2,29.7,22,0.1,1.4,-57.7,23.4,-9,-14,2.8,-0,-0,0,85.7,63.3,15.2,-7.6,-79.9,94.4,25.4,-100.2,28.6,-90.2,-66.7,-3.9,-0.7,-0.065,-0.289,4,-4.8,-0.7,-7.3},
{41.1,1,-0,30.4,21.2,-0.4,1.2,-58.2,24.8,-9,-14,2.9,-0,-0,0,85.5,62.7,14.3,-7.8,-76.7,92.9,26,-100.2,29.7,-90.1,-66.8,-4.2,-0.6,-0.055,-0.3,4.3,-5.1,-0.6,-7.8},
{42.5,1.6,-0.2,31,20.3,-1,1,-58.5,25.9,-9,-14,3.1,-0,-0,0,85.6,61.7,13.3,-8,-73.2,91.6,26.8,-100.2,30.2,-90.2,-66.7,-4.4,-0.5,-0.045,-0.31,4.6,-5.3,-0.5,-8.2},
{43.8,2.1,-0.3,31.4,19.1,-1.7,0.9,-58.4,26.8,-9,-14,3.2,-0,-0,0,85.8,60.2,12.3,-8.1,-69.3,90.3,27.7,-100.2,30.8,-90.2,-66.8,-4.5,-0.4,-0.034,-0.319,4.8,-5.5,-0.4,-8.6},
{44.8,2.7,-0.5,31.7,17.7,-2.3,0.8,-58,27.5,-9,-14,3.3,12.4,0.5,5.6,86.3,58.2,11.1,-8.2,-65.2,89,28.5,-100.3,31.3,-90.2,-66.9,-4.6,-0.3,-0.023,-0.325,4.9,-5.7,-0.3,-8.8},
{45.7,3.3,-0.6,31.9,16.1,-3,0.8,-57.1,27.9,-9,-14,3.4,10.3,0.6,4.7,86.7,55.8,9.9,-8.2,-60.6,87.8,29.3,-100.3,31.6,-90.2,-66.9,-4.7,-0.1,-0.011,-0.329,5,-5.7,-0.1,-9},
{46.3,3.9,-0.6,32,14.3,-3.7,0.8,-55.8,28,-9,-14,3.4,8.3,0.7,3.7,87.3,52.8,8.7,-8.2,-55.7,86.6,30.2,-100.2,31.9,-90.1,-66.9,-4.7,-0,-0,-0.33,5,-5.8,-0,-9},
{49,4.5,-0.9,31.9,16.5,-4.5,0.8,-60.8,27.9,-9,-14,3.4,10.3,0.8,3.3,87.7,52.1,8.1,-8.2,-57,85.6,31,-100.2,32.1,-90.1,-67,-4.7,0.1,0.011,-0.329,5,-5.7,0.1,-9},
{51.4,5.1,-1.3,31.7,18.7,-5.3,0.8,-65.3,27.5,-9,-14,3.3,12.1,0.9,2.8,88.2,51.1,7.4,-8.2,-57.9,84.7,31.8,-100.2,32.4,-90.1,-67,-4.6,0.3,0.023,-0.325,4.9,-5.7,0.3,-8.8},
{-0,-0,0,31.4,20.9,-6.2,0.9,-69.5,26.8,-9,-14,3.2,13.7,1,2.3,88.6,49.7,6.7,-8.1,-58.4,83.8,32.6,-100.2,32.5,-90.1,-66.9,-4.5,0.4,0.034,-0.319,4.8,-5.5,0.4,-8.6},
{-0,-0,0,31,23.1,-7.1,1,-73.4,25.9,-9,-14,3.1,15.2,1.1,1.8,89.4,48.2,5.8,-8,-58.6,82.8,33.9,-100.2,32.5,-90.2,-66.7,-4.4,0.5,0.045,-0.31,4.6,-5.3,0.5,-8.2},
{-0,-0,0,30.4,25.4,-8.1,1.2,-76.9,24.8,-9,-14,2.9,16.4,1.3,1.3,90.2,46.5,5,-7.8,-58.3,82,34.9,-100.2,32.3,-90.2,-66.5,-4.2,0.6,0.055,-0.3,4.3,-5.1,0.6,-7.8},
{-0,-0,0,29.7,27.8,-9,1.4,-80,23.4,-9,-14,2.8,17.6,1.4,0.8,90.2,44.6,4.1,-7.6,-57.9,82,35,-100.2,32.3,-90.2,-66.5,-3.9,0.7,0.065,-0.289,4,-4.8,0.7,-7.3},
{-0,-0,0,28.9,30.3,-10,1.6,-82.9,21.8,-9,-14,2.5,18.6,1.5,0.3,91,42.5,3.2,-7.4,-57.1,81.5,35.7,-100.2,32.1,-90.1,-66.4,-3.7,0.8,0.074,-0.276,3.7,-4.5,0.8,-6.7},
{-0,-0,0,28,32.8,-11,1.8,-85.4,20.1,-9,-14,2.3,19.5,1.7,-0.1,91,40.5,2.4,-7.2,-56.3,81.5,35.7,-100.2,32.1,-90.1,-66.4,-3.5,0.9,0.082,-0.264,3.3,-4.3,0.9,-6},
{-0,-0,0,27.1,35.4,-11.9,2.1,-87.5,18.1,-9,-14,2,20.3,1.8,-0.4,91,38.4,1.6,-6.9,-55.3,81.5,35.7,-100.2,32.1,-90.1,-66.4,-3.3,1,0.089,-0.251,2.9,-4,1,-5.3},
{-0,-0,0,26,38,-12.9,2.4,-89.4,16,-9,-14,1.7,21.1,1.9,-0.6,91,36.4,0.9,-6.6,-54.3,81.5,35.7,-100.2,32.1,-90.1,-66.4,-3,1.1,0.095,-0.24,2.5,-3.7,1.1,-4.5},
{-0,-0,0,24.9,40.7,-13.7,2.7,-90.9,13.8,-9,-14,1.4,21.9,2,-0.8,91,34.4,0.3,-6.3,-53.4,82.1,35.5,-100.3,31.7,-90.2,-66.2,-2.8,1.1,0.1,-0.23,2,-3.5,1.1,-3.7},
{-0,-0,0,23.7,43.4,-14.5,3,-92.1,11.4,-9,-14,1.1,22.7,2.1,-1,90.9,32.6,-0.2,-6,-52.6,82.6,34.9,-100.2,31.4,-90.1,-66.2,-2.7,1.2,0.105,-0.221,1.5,-3.3,1.2,-2.8},
{-0,-0,0,22.5,46.1,-15.2,3.3,-92.9,9,-9,-14,0.7,23.6,2.1,-1,90.9,31,-0.6,-5.7,-51.9,82.8,34.7,-100.3,31.4,-90.2,-66.2,-2.6,1.2,0.108,-0.215,1,-3.1,1.2,-1.9},
{-0,-0,0,21.3,48.7,-15.8,3.7,-93.4,6.5,-9,-14,0.4,24.6,2.1,-1.1,90.4,29.5,-1,-5.3,-51.5,83.6,33.5,-100.3,31.1,-90.1,-66.2,-2.5,1.2,0.109,-0.211,0.5,-3.1,1.2,-0.9},
{-0,-0,0,20,51.2,-16.3,4,-93.6,4,-9,-14,0,25.7,2,-1.1,89.8,28.2,-1.2,-5,-51.4,84.4,32.1,-100.3,30.8,-90.2,-66.3,-2.5,1.2,0.11,-0.21,0,-3,1.2,-0},
{-0,-0,0,20,53.6,-16.7,4.3,-93.4,1.5,-9,-14,-0.4,26.9,1.9,-1,89.2,27.1,-1.4,-4.7,-51.5,85.1,30.7,-100.3,30.5,-90.2,-66.4,-2.5,1.2,0.109,-0.211,-0.5,-3.1,1.2,0.9},
{-0,-0,0,20,55.8,-16.9,4.7,-92.9,-1,-9,-14,-0.7,28.3,1.8,-1,88.5,26.2,-1.4,-4.3,-51.9,85.8,29.2,-100.3,30.4,-90.2,-66.5,-2.6,1.2,0.108,-0.215,-1,-3.1,1.2,1.9},
{-0,-0,0,20,57.8,-16.9,5,-92,-3.4,-9,-14,-1.1,29.7,1.6,-0.9,87.8,25.4,-1.4,-4,-52.5,86.4,27.7,-100.3,30.2,-90.2,-66.6,-2.7,1.2,0.105,-0.221,-1.5,-3.3,1.2,2.8},
{-0,-0,0,20,59.5,-16.8,5.3,-90.8,-5.8,-9,-14,-1.4,31.3,1.3,-0.8,87.2,24.8,-1.3,-3.7,-53.3,86.9,26.2,-100.3,30,-90.2,-66.7,-2.8,1.1,0.1,-0.23,-2,-3.5,1.1,3.7},
{-0,-0,0,20,61,-16.6,5.6,-89.3,-8,-9,-14,-1.7,33,1,-0.7,86.5,24.3,-1.1,-3.4,-54.2,87.4,24.5,-100.3,29.8,-90.2,-66.8,-3,1.1,0.095,-0.24,-2.5,-3.7,1.1,4.5},
{-0,-0,0,20,62.1,-16.2,5.9,-87.4,-10.1,-9,-14,-2,34.6,0.7,-0.5,86,23.8,-0.8,-3.1,-55.2,87.6,23.1,-100.3,29.6,-90.2,-67,-3.3,1,0.089,-0.251,-2.9,-4,1,5.3},
{-0,-0,0,20,62.8,-15.7,6.2,-85.2,-12.1,-9,-14,-2.3,36.3,0.3,-0.4,85.6,23.3,-0.5,-2.8,-56.1,87.9,21.6,-100.3,29.3,-90.2,-67,-3.5,0.9,0.082,-0.264,-3.3,-4.3,0.9,6},
{-0,-0,0,20,63.1,-15.1,6.4,-82.7,-13.8,-9,-14,-2.5,38,-0.2,-0.2,85.3,22.7,-0,-2.6,-57,88,20.4,-100.4,29.1,-90.2,-67.2,-3.7,0.8,0.074,-0.276,-3.7,-4.5,0.8,6.7},
{-0,-0,0,20,63,-14.3,6.6,-79.9,-15.4,-9,-14,-2.8,39.6,-0.7,-0,85.2,22,0.5,-2.4,-57.7,88,19.1,-100.3,28.8,-90.1,-67.2,-3.9,0.7,0.065,-0.289,-4,-4.8,0.7,7.3},
{-0,-0,0,20,62.5,-13.5,6.8,-76.7,-16.8,-9,-14,-2.9,41.1,-1.2,0.1,85,21.2,1,-2.2,-58.2,87.9,18.3,-100.3,28.6,-90.2,-67.3,-4.2,0.6,0.055,-0.3,-4.3,-5.1,0.6,7.8},
{-0,-0,0,20,61.5,-12.5,7,-73.2,-17.9,-9,-14,-3.1,42.5,-1.8,0.3,85.2,20.3,1.6,-2,-58.5,87.7,17.3,-100.3,28.2,-90.1,-67.4,-4.4,0.5,0.045,-0.31,-4.6,-5.3,0.5,8.2},
{-0,-0,0,20,60,-11.5,7.1,-69.3,-18.8,-9,-14,-3.2,43.7,-2.4,0.5,85.1,19.2,2.2,-1.9,-58.4,87.7,17.2,-100.3,28.1,-90.1,-67.4,-4.5,0.4,0.034,-0.319,-4.8,-5.5,0.4,8.6},
{12.5,-0.1,-5.5,20,58,-10.4,7.2,-65.2,-19.5,-9,-14,-3.3,44.8,-3,0.6,85.2,17.8,2.9,-1.8,-58,87.2,16.6,-100.3,27.9,-90.2,-67.5,-4.6,0.3,0.023,-0.325,-4.9,-5.7,0.3,8.8},
{10.4,-0.2,-4.5,20,55.6,-9.3,7.2,-60.6,-19.9,-9,-14,-3.4,45.6,-3.7,0.6,85.2,16.2,3.5,-1.8,-57.1,87.2,16.6,-100.3,27.9,-90.2,-67.5,-4.7,0.1,0.011,-0.329,-5,-5.7,0.1,9},
{8.3,-0.3,-3.6,20,52.6,-8.1,7.3,-55.7,-20,-9,-14,-3.4,46.2,-4.2,0.7,86.5,14.4,4.2,-1.8,-55.8,86.3,15.9,-100.4,26.8,-90.1,-67.6,-4.7,-0,-0,-0.33,-5,-5.8,-0,9},
}},
}
```

### `src/shared/WeaponsController/AnimData/AnimFrames_Halberd.luau` (258 lines)

```luau
--!strict
-- Frame 60 fps untuk Halberd (digenerate). k = nama joint, v = nilai per frame.
return {
["HB_1@Halberd"] = { base = "HB_1", dur = 0.616, set = {activeStart = 0.381, activeEnd = 0.645, waveAt = 0.462, isThrust = false, waveRadius = 8.0, wavePitch = -6, waveRoll = -14, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
{15.4,5.3,-15.8,80.7,49.8,-37.6,31,-52.8,34.2,-8,-12.2,6.1,11.9,1.2,2.9,38,26.5,-11.3,5.4,88.3,27.6,13.6,-5,-51.9,4.7,3,63.2,-27.9,22.7,15.1,-2.105,0.013,-0.247,-35.362,0.017,-3.3,-9.2},
{15.7,7,-19.7,81.2,53.4,-44.9,33.5,-53.8,37.1,-8.6,-13.9,6.1,11.9,1.2,2.6,44,27.2,-9.5,4.8,85.6,30.3,10.8,-2.5,-55.7,5.1,9.7,65.5,-30.3,39.1,22.3,-1.856,0.002,-0.267,-38.953,0.078,-4.3,-12.5},
{15.7,9.2,-26.5,82.2,60.2,-57.2,37.1,-54.3,43.2,-9.6,-13.3,6.2,11,1.3,2.2,52.7,27.8,-6.9,3.4,75.6,33.7,6.1,1.1,-60.2,9.1,19.4,77,-37.7,65.4,17.3,-1.504,-0.122,-0.294,-44.028,0.102,-3.6,-17.3},
{15.6,12,-34,75.6,68.4,-71.8,40.1,-53.8,55.6,-12.1,-13,4.5,7.8,1.2,1.6,62.8,28.3,-3.9,0.9,54.1,37.4,-0.2,5.2,-64.6,17.6,35.8,95.5,-42.9,85.1,-8.4,-1.1,-0.238,-0.326,-48.855,-0.089,-2.7,-22.8},
{16.9,17.9,-28.8,52.8,62.2,-71.8,40.1,-51.7,73.7,-18.6,-20.4,0.5,0.8,1.1,1.1,73.1,28.5,-1,-2.6,29.5,41.1,-7.6,9.4,-68.3,25.8,51.2,107.6,-41.5,90.5,-38.7,-0.696,-0.046,-0.36,-50.219,-0.348,-1.9,-28.4},
{15.9,23.7,-23.7,25.7,55.8,-71.8,40.1,-48.3,85.7,-25.2,-32.7,-2.3,-8,1.2,0.7,75,28.6,1.3,-6.6,16.4,44.6,-15.1,13.4,-71.1,30.5,54.6,110.3,-44.5,90.4,-59.5,-0.344,0.335,-0.39,-48.381,-0.285,-1.1,-33.6},
{14.9,28.7,-15.1,9.8,45.1,-66.3,40.1,-44.2,86.2,-27.1,-43,-2.6,-13.7,1.3,0.3,75,28.6,3.1,-10.4,15.3,47.6,-21.7,16.5,-73,32,48.8,110.3,-52.7,90.2,-71.2,-0.095,0.51,-0.414,-45.538,0.046,-0.4,-37.8},
{14,31.5,-8.6,4.5,36.7,-61.1,40.1,-41,84.7,-27.2,-47.7,-2,-15.5,1.1,0,75,28.6,4,-12.9,16.7,49.6,-26,18.4,-74.1,31.9,44.9,110.2,-57.6,90.1,-75.3,-0,0.467,-0.429,-43.47,0.301,-0,-40.3},
{13.9,32.1,-7,3.2,34.7,-59.9,40.1,-40.3,83.1,-27.7,-43.9,-1.9,-16.2,1.1,0,75,28.5,4.2,-13.5,28.3,50.2,-27.1,18.8,-74.3,31.3,36.5,102.9,-37,82.2,-70.4,0,0.442,-0.433,-43.39,0.35,-0,-40.9},
{14.4,32.9,-4.4,2.9,31.8,-58,40.1,-40.2,79,-27.5,-36.7,-2.3,-16.7,1.2,0,75,28.2,3.9,-14.3,52.1,51.4,-28.7,19.9,-74.7,28.6,19.3,87.5,10.8,64.7,-61.6,0,0.442,-0.438,-42.426,0.35,-0,-42},
{15.2,34,-0.5,2.9,27.4,-55.1,40.1,-39.9,76,-26.5,-35.4,-2.6,-16.4,1.3,0,75,27.8,3.3,-15.6,65.7,53.5,-31.2,21.5,-75.3,24.3,9.1,78.2,43.2,53.6,-61,0,0.442,-0.447,-40.889,0.35,-0,-43.7},
{15.7,34.8,2.8,3,23.6,-52.5,40.1,-39.6,74.7,-25.4,-37.5,-2.7,-15.7,1.3,0,75,27.3,2.8,-16.9,66.7,55.4,-33.6,22.9,-75.8,21.3,8.4,76.7,52.3,52.5,-65.5,0,0.442,-0.455,-39.493,0.35,-0,-45.2},
{16.2,35,3.5,3.2,23,-52.1,40.1,-39.9,74.3,-24.8,-38.5,-2.6,-15.1,1.2,0,75,27.3,2.6,-17.2,66.9,55.9,-34.2,23.3,-76.1,20.4,8.4,76.6,56.9,54.3,-66.1,-0,0.441,-0.458,-39.115,0.348,-0,-45.6},
{24.9,29.5,-18,3.7,49.3,-71.8,40.1,-55.1,76.9,-25.7,-42.5,-2.4,-14.8,1.2,1.1,75,32.2,1.2,-10.8,63.9,50.7,-22.6,17.5,-79,26.5,9.8,79.7,63.2,64.6,-51.7,-0.8,0.397,-0.477,-42.496,0.249,-1,-41.7},
{39.8,18.6,-31.6,3.8,62.7,-71.8,40.1,-72.3,82.2,-27.7,-50.7,-2.5,-14.2,1.1,3,73.2,41.6,-3.9,-0.2,55.6,42.6,-2.5,6.2,-82.3,40.2,13,85.5,72.6,81.9,-22.9,-2.2,0.312,-0.514,-45.853,0.066,-2.7,-33.6},
{33.5,8.9,-44,3.3,76.7,-71.8,29.7,-82.4,84.5,-27.7,-59.4,-2.8,-13.9,1.1,5,48.3,51.2,-12,6.9,49.5,34.1,15.4,-6.3,-81.6,48.9,14.3,88.8,78.1,90.2,-1.2,-3.7,0.222,-0.555,-33.3,-0.122,-4.6,-23.5},
{23.3,1.6,-27.9,3.9,73.7,-42.4,17.2,-84.7,83.1,-25.6,-67.9,-3.4,-12.7,1.1,6.8,21.4,58.9,-19.3,6.7,50.1,23.7,25.2,-18.8,-75.8,49,14.4,90.2,78.7,90.2,12.5,-5.1,0.144,-0.599,-14.1,-0.288,-6.2,-11},
{9.3,0.3,-4.8,6.5,74.7,-7.6,3.5,-77.4,81.2,-24.3,-75.4,-4.1,-7.5,1,8.6,-9.1,62.7,-22.7,0,54.4,6.9,23.6,-32.5,-62.7,45.7,15.9,92.3,77.2,90.2,25,-6.4,0.06,-0.648,6.8,-0.452,-7.8,3.9},
{-2.5,3.9,12.2,8.9,78.1,18.1,-7.5,-67.6,80.4,-24.9,-78.3,-5,-3.1,0.9,9.4,-33.5,60.7,-21.1,-8.2,58.6,-13.3,11,-40.1,-45.7,41.1,17.3,94.4,74.4,90.2,30.5,-7,-0.036,-0.676,23.8,-0.548,-8.6,15.5},
{-10.8,9.2,26,9.5,84.4,39.7,-16.4,-61.3,80.6,-25.6,-77.6,-4.9,-2.5,0.8,9.3,-52.8,54.1,-17.3,-16.4,61.8,-35.2,-5.7,-40.1,-24.4,36.9,17.4,95.9,72.1,90.3,29.3,-7,-0.154,-0.685,37.481,-0.578,-8.6,24.5},
{-21.2,20.3,40.5,8.9,97.3,63,-23.9,-57.4,81.1,-24.6,-76.4,-3.1,-4,0.6,8.8,-68.7,45.5,-17.2,-19.6,63.7,-55,-20.4,-40.1,-3.6,34.2,17.2,96.8,71.1,90.3,27.1,-6.6,-0.274,-0.682,44.709,-0.572,-8.1,31.8},
{-20.5,23.3,43,7.1,99.9,71.8,-29.9,-53.9,81.6,-24.3,-74.6,-1.6,-6.7,0.3,8.1,-75,46.9,-16.3,-22.7,64.6,-59.8,-25.6,-40.1,-3.6,32.6,17.3,97.3,72,90.3,23.3,-6.1,-0.371,-0.673,44.304,-0.554,-7.4,37.3},
{-15.7,18.5,40.2,4.7,95.1,71.8,-34.2,-49.3,81.8,-26.8,-70.5,-0.8,-9.3,-0,7.4,-75,47.8,-15.4,-24.4,64.7,-63.2,-30,-40.1,-3.6,31.4,17.6,97.2,74.2,90.3,15.4,-5.6,-0.429,-0.66,42.398,-0.539,-6.8,40.8},
{-14.7,15.1,38.4,3.3,91.7,71.8,-36.8,-44.7,81.5,-30.7,-64.6,0.1,-9.5,-0.2,6.7,-75,47.9,-14.9,-25.2,64.1,-64.9,-32.5,-40.1,-3.6,31,18.3,96.1,77,90.2,5.1,-5,-0.457,-0.643,41.452,-0.517,-6.2,42.3},
{-16.7,12.6,37.3,3,89.1,71.8,-38.5,-39.2,80.7,-34,-59.4,0.7,-9.2,-0.4,5.9,-75,47.5,-14.6,-25.7,62.1,-65.7,-34,-40.1,-3.6,32.1,19,94.6,80.8,90.2,-3.9,-4.4,-0.471,-0.623,41.33,-0.489,-5.4,42.7},
{-21.1,9.7,36.1,3.1,86.3,71.8,-40,-31.4,79.8,-36.6,-55.6,0.1,-10.8,-0.3,4.9,-75,46.9,-14.2,-26.2,59.1,-66.1,-35.3,-40.1,-3.6,34.9,18.9,92.7,84,90.2,-11.2,-3.7,-0.481,-0.598,41.449,-0.454,-4.5,42.8},
{-30.5,3.5,34,5.2,81,71.8,-40.1,-17.8,78.7,-37.6,-51.1,-0.5,-11.6,-0.1,3.7,-75,46.2,-13.8,-26.9,55.2,-67,-37.3,-40.1,-3.6,39.3,17.7,90.1,85,90.1,-18.9,-2.8,-0.497,-0.567,41.387,-0.411,-3.4,43.1},
{-38.3,-5.4,29,15.1,70.9,69,-40.1,-3.6,76,-33.6,-43.7,-0.6,-8.8,0.5,2.6,-75,45.8,-13.5,-27.7,50,-68.2,-39.7,-40.1,-3.6,46.2,12.2,86.4,78.9,83.4,-28.6,-2,-0.52,-0.54,40.673,-0.375,-2.4,44},
{-38.2,-5.7,28.7,32,70.9,69.3,-40.1,-3.6,72.1,-26,-36.1,-0.5,-3.8,0.9,2.6,-75,46,-13.3,-27.7,47.8,-68.6,-40.4,-40.1,-3.6,52.5,1.7,82.6,62,66.2,-35.6,-2,-0.52,-0.54,40.201,-0.375,-2.4,44.5},
{-38,-6.3,28.1,49,70.7,69.9,-40.1,-3.6,66.4,-20,-32.1,0.6,1.7,1.1,2.6,-75,46.3,-13,-27.8,56.6,-69.3,-41.6,-40.1,-3.6,48.2,-5.9,79.2,36.9,45.4,-35,-2,-0.52,-0.54,34.049,-0.375,-2.4,45.2},
{-37.7,-6.9,27.4,64.2,70.4,70.4,-40.1,-3.6,57.8,-15.9,-29.9,2.7,7.1,1.1,2.6,-75,46.7,-12.6,-28,73.9,-70,-43,-40.1,-3.6,34.6,-8,75.1,8.1,27.2,-30.2,-2,-0.52,-0.54,18.776,-0.375,-2.4,46.1},
{-37.5,-7.4,26.8,75.3,70.1,70.8,-40.1,-3.6,49.3,-12.8,-27.1,4.7,10.8,1.1,2.6,-75,47,-12.3,-28,86.8,-70.6,-44.1,-40.1,-3.6,22.6,-9.7,70.6,-12.9,16.4,-20.9,-2,-0.52,-0.54,-2.246,-0.375,-2.4,46.8},
{-37.4,-7.7,26.6,80.3,70,71,-40.1,-3.6,42.2,-10.3,-22.5,5.8,12.4,1.2,2.6,-75,47.1,-12.2,-28.1,91.3,-70.9,-44.6,-40.1,-3.6,13.7,-11.8,66.7,-21.6,12.1,-9.3,-2,-0.52,-0.54,-25.842,-0.375,-2.4,47.1},
{-36.1,-6,24.7,81.6,60.1,54,-36.8,-3.6,36.8,-8.6,-16.3,6.3,12.5,1.3,2.7,-75,41.5,-14.6,-26.2,91.2,-59,-28.6,-40.1,-3.6,8.4,-11.5,64.7,-25.4,10.1,-2.7,-2.031,-0.52,-0.495,-41.067,0.167,-4.5,38.9},
{-10.6,-5.5,12.5,81.4,52.5,20.8,-9.2,-38,33.8,-7.9,-12,6.3,12.1,1.3,2.8,-39.2,38.3,-22.4,-8.1,90.1,-10.7,15,-40.1,-30.6,6.3,-9.4,64,-27.3,9.9,0.7,-2.1,0.26,-0.39,-42.073,0.189,-4.7,19.6},
{9.1,-0.9,-7.3,81,49.1,-18.1,18.3,-52.9,32.8,-7.8,-10.8,6.2,12,1.3,2.9,13.2,33.1,-16.7,6.5,89.6,22.1,23.3,-17.7,-51.3,5.2,-6.8,63.6,-27.6,11.7,4.1,-2.169,0,-0.285,-36.893,-0.097,-4.9,0.3},
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
}},
["HB_2@Halberd"] = { base = "HB_2", dur = 0.682, set = {activeStart = 0.374, activeEnd = 0.642, waveAt = 0.475, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
{14.5,3.6,-13.4,79.7,48.6,-32.1,28,-53,33.4,-7.7,-12.2,5.8,11.9,1.2,3,31.7,27.4,-12.6,5.8,88.7,26.3,16.1,-8,-51,4.2,0.6,63.3,-28.1,20.8,12.8,-1.7,-0.013,-0.248,-41.2,-0.002,-3.3,-6.5},
{12.6,0.9,-10,76.5,48.7,-24.1,22.4,-54.2,34.7,-7.5,-15.4,4.9,11.6,1,3.1,20.8,30.5,-14.2,6.7,88.6,25.5,20.3,-13.6,-52.5,2,2.5,64.3,-29.6,32.2,17.6,-1.73,-0.039,-0.27,-35.885,-0.031,-4.8,-2.4},
{9.2,-2.1,-4.3,67.1,49.1,-12,14.1,-54.2,40,-7.4,-23.2,2.7,10,0.7,3.2,4.9,34.6,-17,7.4,88.7,23.9,26,-21.9,-53.4,-1.6,1.8,68.1,-35,56.1,18.8,-1.809,-0.018,-0.302,-21.872,-0.103,-5.4,3.6},
{4.5,-4.4,3.1,49.5,50.4,2.4,4.1,-52.3,52.3,-8.9,-33.1,-0.8,5.4,0.5,3.3,-14.3,38.5,-20.7,6.8,91.9,20.7,31.4,-31.9,-52.2,-6.8,6.9,77.9,-47.8,81.1,6,-1.921,0.109,-0.341,-2.061,-0.129,-5.6,10.8},
{-1,-5.2,11.3,29.4,53.5,17.8,-6.7,-48.6,67.5,-12.2,-39.9,-3.5,-1.4,0.5,3.5,-35,41,-23.2,0.8,98.7,12.2,30.5,-40.1,-48,-15.9,20.4,93.4,-62.8,90.4,-18.7,-2.05,0.239,-0.382,20.65,0.017,-5.8,18.6},
{-6.8,-4.1,19.7,16.4,59.4,33.8,-17.3,-44.6,76.9,-14.8,-43.3,-4.6,-6.6,0.5,3.6,-55.5,42,-21.1,-14.7,103.5,-5.8,16.7,-40.1,-40,-24.9,29.6,105.3,-71.7,90.2,-36.2,-2.179,0.165,-0.424,42.859,0.261,-6.1,26.3},
{-12.7,0.1,29.6,11.7,70.6,51.8,-27,-41.6,79.6,-16.1,-45.1,-4.6,-9.5,0.5,3.8,-74.1,41.4,-17.8,-25.7,105,-24.2,1.6,-40.1,-27.4,-28,30.9,108.9,-76.4,90.1,-41.3,-2.291,-0.104,-0.461,48.842,0.357,-6.3,33.3},
{-18.5,9.4,40.1,9.8,87.3,71.8,-34.9,-40.5,80.1,-17.1,-46.2,-4,-11.5,0.3,3.9,-75,33.8,-16.1,-30,106.2,-47.4,-16.5,-40.1,-3.6,-27.7,30.3,109.1,-80.3,90.1,-42.7,-2.37,-0.349,-0.492,45.169,0.24,-5.8,39},
{-10.8,7.4,36.1,8.6,84.4,71.8,-40,-40.7,80.5,-17.9,-46.9,-3.6,-12.4,0.1,3.9,-75,36.7,-14.7,-32.6,107,-52.2,-22.2,-40.1,-3.6,-27.5,30,109.2,-82.6,90,-43.5,-2.4,-0.452,-0.512,41.777,0.068,-4.2,42.8},
{-9,5.8,34.5,7.6,82.9,71.8,-40.1,-40.9,80.3,-18.2,-46.9,-3.4,-12.5,-0,4,-75,37.6,-14.2,-33.4,108,-53.8,-24.1,-40.1,-3.6,-26.9,29.7,108.6,-83,88.2,-43.2,-3,-0.468,-0.518,40.476,0,-3.6,44},
{-8.3,5.4,33.8,5.9,82.6,71.8,-40.1,-41.2,80.4,-18.5,-46.9,-3.2,-12.7,-0.1,4,-75,38,-13.9,-33.6,109,-54.4,-25,-40.1,-3.6,-26.3,29.3,107.7,-83.2,86.3,-42.4,-3,-0.468,-0.523,39.735,0,-3.6,44.8},
{-6.8,4.5,32.3,4.3,81.7,71.8,-40.1,-41.9,81.6,-19.3,-47.4,-2.8,-12.9,-0.2,4,-75,38.9,-13.3,-34.1,108,-55.7,-26.9,-40.1,-3.6,-26.4,29.2,108.2,-84.4,88.2,-43.4,-3,-0.468,-0.532,38.329,0,-3.6,46.3},
{-5.2,3.5,30.7,3.3,80.8,71.8,-40.1,-42.7,82.6,-20.3,-47.9,-2.3,-13.2,-0.4,4,-75,39.9,-12.7,-34.6,106.3,-57.1,-29,-40.1,-3.6,-27,29.8,109.5,-85.2,90.2,-45.1,-3,-0.468,-0.542,36.71,0,-3.6,48},
{-4.2,2.8,29.7,2.8,80.2,71.8,-40.1,-43.3,82.9,-21,-48,-1.9,-13.4,-0.5,4,-75,40.5,-12.3,-34.9,105.4,-58.1,-30.3,-40.1,-3.6,-27.2,30.3,110.1,-85.3,90.2,-45.7,-3,-0.468,-0.549,35.651,0,-3.6,49.1},
{-3.9,4.7,31,2.8,81.9,71.8,-40.1,-44.8,82.5,-21.2,-47.5,-2,-13.7,-0.6,4.1,-75,40.4,-12.4,-34,105.4,-57.5,-29.5,-40.1,-3.6,-27.6,30.6,110,-85.2,89.1,-44.5,-3.1,-0.455,-0.553,36.499,-0.01,-3.7,48.2},
{-6.1,14,38.5,2.9,90.7,71.8,-36.6,-54.1,80.4,-21.1,-44.3,-2.8,-14.7,-0.4,4.8,-75,42.8,-13,-29.9,104.8,-48.8,-20.6,-40.1,-9.8,-27.7,31.9,109.9,-85.1,82.9,-39.5,-3.6,-0.379,-0.575,42.012,-0.068,-4.4,41.9},
{-3.5,11.8,38.6,3,88.3,60.3,-24.2,-67.5,76.9,-21.8,-37.4,-4.6,-17.8,0.2,5.9,-69.7,55.2,-15.5,-23,102,-21.7,1.4,-40.1,-39.9,-25.9,34.6,110,-85.1,72.7,-32,-4.4,-0.269,-0.605,45.015,-0.154,-5.4,32.4},
{13.7,2.2,20.9,3.1,74.1,31.2,-12.7,-79.3,74.2,-23.3,-29.6,-8.7,-25,2.4,6.7,-45.9,59.3,-22.2,-9.2,98,2.1,22.6,-40.1,-59.4,-21.9,37.1,110.1,-85.2,65.5,-24.9,-5.1,-0.164,-0.631,31.9,-0.24,-6.2,22.1},
{27.7,0.3,3.4,3.2,67.7,4.5,-1.2,-89.8,72.6,-25.2,-21.6,-21,-43.5,13.3,7.6,-20.4,61.7,-28,14.4,94.7,34.8,49.2,-37.2,-79,-16.4,38.7,110,-85.1,62.8,-17.2,-5.7,-0.059,-0.659,14.1,-0.345,-7,9.9},
{40.4,4.4,-16.3,3.1,64.9,-25.2,10.5,-96.3,71.4,-27.8,-14.9,-41.8,-70,35.2,8.4,6,57,-18.9,22.7,93.5,51.8,46.3,-25.5,-92.2,-11.2,39.2,110.1,-85.1,62.6,-9.8,-6.3,0.05,-0.683,-3.9,-0.449,-7.7,-3.2},
{49.8,13.7,-33.9,3,66.5,-53.7,20.4,-96.9,71,-30.2,-11.6,-60.8,-86.6,57.7,8.5,28.1,48.1,-6.9,13.7,94,56.9,25.6,-15.6,-96,-8,38.4,110.1,-85.2,63.9,-6.9,-6.4,0.15,-0.691,-19.1,-0.506,-7.8,-14},
{57.8,23.4,-41.1,3,67,-71.8,28.8,-93.2,71.2,-31.5,-10.7,-71.8,-90,72.6,8.1,46.6,40.2,0.2,0.2,94.4,59.3,4.1,-7.2,-94.3,-6.6,37.2,110.1,-85.2,65.3,-7.5,-6,0.246,-0.679,-32,-0.512,-7.4,-22.8},
{61.2,28.3,-32.9,2.9,57.6,-71.8,36.2,-86.7,71,-31.6,-10.1,-76.9,-90,78.9,7.2,62.7,33,4,-12.2,94.6,61.7,-14.4,0.2,-89.9,-5.9,36.3,110.1,-85.2,65.8,-8,-5.4,0.337,-0.655,-41.852,-0.489,-6.6,-30.5},
{57.9,32.2,-25.8,2.9,50.1,-71.8,40.1,-78.9,70.4,-29.4,-10.6,-79.4,-90,80,6.2,75,26.3,5.5,-21.8,94.5,64.2,-28.9,6.5,-84.4,-5.7,34.8,110.1,-85.2,66.8,-8.5,-4.6,0.416,-0.628,-43.769,-0.454,-5.7,-36.6},
{51,33.2,-13.7,3.2,38,-63.4,40.1,-71.2,70,-24.2,-14.9,-81,-89.8,80,5.2,75,20.5,5.6,-28.6,94,66.8,-39.7,11.6,-79.1,-6.1,31.8,110.1,-85.2,70.5,-10.5,-3.9,0.472,-0.603,-41.949,-0.423,-4.8,-41.1},
{48.5,31,-0.8,4.4,23.5,-49.2,40.1,-65.3,71,-18.5,-23.2,-79.8,-88.1,80,4.4,75,16.4,5.1,-32.5,93.6,68.8,-46.4,15.1,-75.2,-7.8,29,110,-85.2,75.9,-14.2,-3.3,0.501,-0.583,-40.404,-0.398,-4,-43.5},
{46.7,29.8,5.2,7.5,16.3,-42.2,40.1,-61.2,73.5,-15.4,-31.2,-72.7,-81,80,3.6,75,13.7,4.9,-33.9,93.1,69.5,-49.4,17.3,-72.3,-10.1,27.9,110,-85.1,80.7,-18.4,-2.7,0.512,-0.564,-40.014,-0.374,-3.3,-44.2},
{44.9,28.8,8.9,11.6,11.7,-37.4,40.1,-57.8,76.1,-15,-35.4,-59.8,-68.1,79.9,2.8,75,11.8,4.8,-33.9,92.5,69.3,-50.7,18.8,-69.8,-12.7,27.9,109.9,-85.1,83.9,-22.7,-2.1,0.512,-0.544,-40.372,-0.346,-2.6,-44},
{42.6,27.8,12.8,15,6.5,-32.1,40.1,-53.6,77.4,-15.1,-37,-45.4,-53.7,79.8,1.8,75,9.6,4.9,-33.6,92.3,68.8,-51.8,20.7,-66.7,-15.6,28.4,109.7,-85.1,85.6,-27,-1.4,0.511,-0.519,-40.91,-0.311,-1.7,-43.6},
{39.1,26.7,18.1,16.5,-1.7,-24.4,40.1,-46.3,72.8,-13,-36.3,-30.1,-37.9,74.2,0.5,75,6.4,5.1,-33.6,83.9,68.6,-54,23.5,-62.1,-15.7,29.1,110,-85.4,87.6,-25.5,-0.4,0.516,-0.488,-40.976,-0.267,-0.5,-43.7},
{37.5,26.2,20.6,17.6,-5.8,-20.7,40.1,-42.4,61.7,-9,-33.3,-15.7,-22.3,59.9,0,75,4.9,5.1,-34,65.9,68.9,-55.5,25,-60,-12,30.1,110.8,-85.9,90.3,-16.8,0,0.52,-0.475,-40.638,-0.25,-0,-44.1},
{37.5,25.8,21.7,24.4,-7.4,-19.2,40.1,-41.5,51.8,-6.3,-29.9,-7.4,-11.5,43.3,0,75,4.3,4.5,-34.8,56.2,70.1,-57.1,25.7,-59.8,-9.2,31.7,111.2,-86,91.4,-9.9,0,0.52,-0.475,-39.973,-0.25,-0,-44.8},
{37.5,25.3,23.2,41.4,-9.5,-17.2,40.1,-40.2,47.5,-6.5,-29,-2.8,-2.7,26.7,0,75,3.4,3.5,-36.1,66.9,71.8,-59.3,26.7,-59.6,-3.2,23.1,101,-68.8,72,-14.7,0,0.52,-0.475,-39.213,-0.25,-0,-45.6},
{37.5,24.9,24.5,62.3,-11.5,-15.3,40.1,-38.9,47.2,-8.7,-31,1.8,6.1,12.3,0,75,2.5,2.5,-37.4,87.6,73.8,-61.7,27.7,-59.3,8.3,1.7,80.1,-35.6,30.4,-26.8,0,0.52,-0.475,-38.444,-0.25,-0,-46.4},
{37.5,24.5,25.4,75,-12.9,-14,40.1,-38,45.8,-10.2,-30.7,4.6,11.2,4.3,0,75,1.9,1.7,-38.4,96.9,75.2,-63.4,28.4,-59.1,14.6,-12.2,68.2,-21.7,5.7,-28.4,0,0.52,-0.475,-37.863,-0.25,-0,-47},
{37.5,24.7,24.5,79.9,-10.9,-15.6,40.1,-39.2,43,-10.2,-26.7,5.7,12.8,1.7,0.1,75,3,2.4,-36.6,95.8,73.3,-60.8,27.8,-59.5,14.9,-14.6,67.1,-25.4,5.6,-19,-0,0.475,-0.471,-38.426,-0.306,-0.1,-46.3},
{36.4,25.8,14.3,82.4,6.6,-29.6,40.1,-48.4,41.4,-10,-22.4,6.3,12.9,1.3,0.5,75,10,4.6,-24.3,94.7,61.4,-42.4,22.3,-62.3,14.2,-13.8,67,-27.1,9.8,-9.9,-0.229,-0.005,-0.433,-44.341,-0.473,-0.9,-40},
{32.8,23.3,-6.5,83.4,33.7,-49.1,40.1,-56.5,39.3,-9.4,-17.7,6.7,12.6,1.4,1.3,75,17.4,2.4,-10.1,93,49.6,-19.8,13.5,-64.1,11.7,-11.2,66.1,-27.3,11.6,-3,-0.774,-0.325,-0.373,-51.628,0.016,-2.2,-30},
{25.5,14,-25.3,82.8,55.7,-59.2,40.1,-58.2,35.8,-8.5,-12.9,6.6,12.2,1.3,2.1,58.4,23.1,-3.6,0.8,91.1,39.4,-0.2,4.1,-61.3,8,-8.3,64.6,-27.6,11.2,1.6,-1.426,0.032,-0.308,-49.334,0.165,-3.5,-19.4},
{18.1,6.8,-17.4,81.6,50.4,-41.2,32.8,-54.7,33.4,-7.9,-10.8,6.3,12,1.3,2.8,41.8,25.8,-9.7,5.1,89.8,30.5,11.4,-3.2,-54.3,5.9,-6.2,63.8,-28,12.2,4.6,-1.971,0.045,-0.258,-38.649,0.002,-3.8,-11},
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
}},
["HB_3@Halberd"] = { base = "HB_3", dur = 0.836, set = {activeStart = 0.385, waveAt = 0.461, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
{16.8,5.1,-16.6,80.8,51.4,-38.7,31,-55.1,33.8,-7.9,-11.8,6.1,12,1.2,3.2,38,27.4,-11.8,5.7,88.6,28.3,14.1,-5,-53.3,4.9,1.2,63.2,-27.8,20.1,13,-2.3,0.012,-0.262,-35.197,0.003,-3.8,-9.3},
{20.5,6.2,-23.8,81,59.7,-50.3,33.5,-61.7,35.8,-8.3,-13.4,6.1,12,1.2,3.6,44.1,30.3,-11.3,6,88.2,32.6,12.5,-2.5,-60.4,5,5.5,63.4,-28.1,27.4,18.4,-2.557,0.022,-0.319,-38.282,0.038,-6,-12.7},
{25.7,6.8,-38.2,78.4,75,-71.8,36.9,-69.5,40.1,-9.2,-18.5,5.3,11.6,1.1,4.2,52.6,33.7,-10.5,5.7,87,38,9.5,0.9,-69,5.5,6.8,66.4,-31,45.2,21.2,-2.908,-0.046,-0.4,-42.501,0.075,-7,-17.5},
{39.3,10.4,-34.4,64,70.9,-71.8,40.1,-76.8,48.8,-11,-29.2,2.1,8.2,0.9,4.9,62.3,36.9,-9.8,4.4,87,43.6,5,4.8,-77.6,5,4,70.9,-38.1,71.2,17.1,-3.292,-0.135,-0.491,-46.514,-0.026,-8.2,-22.8},
{49,15.6,-29.5,37.8,65.5,-71.8,40.1,-82.5,61.5,-15.2,-39.4,1.6,-0.9,0.4,5.6,71.7,39.6,-9.2,2,73.6,48.9,-0.7,8.5,-85.2,10.6,11,80.5,-44.8,87.4,-8.4,-3.643,-0.038,-0.579,-47.798,-0.183,-9.3,-28.1},
{56,20.4,-24.9,15.6,60.2,-71.8,40.1,-86.4,72.3,-20.8,-44.6,6.1,-10.6,-0.3,6.1,75,41.7,-8.9,-0.9,43.2,53.5,-6.5,11.7,-91,23.8,30.2,97.8,-50.2,90.5,-50.7,-3.9,0.161,-0.654,-46.649,-0.161,-10.2,-32.5},
{59.7,23.5,-21.8,5.6,56.5,-71.8,40.1,-88.5,77.4,-23.8,-48.5,6.8,-14.6,-0.2,6.5,75,42.9,-8.8,-3.3,27,56.6,-10.9,13.7,-94.6,29.8,39.7,108.2,-56.2,90.2,-74.2,-4,0.251,-0.702,-45.386,-0.038,-6.9,-35.3},
{60.6,24.3,-21,3.4,55.5,-71.8,40.1,-88.9,79.3,-25,-47.6,4.6,-15.3,0.4,6.6,75,43.1,-8.8,-4,40.6,57.4,-12.1,14.3,-95.4,27,31.9,102,-37.2,83.1,-68.9,-5,0.26,-0.713,-46.725,0,-6.1,-36},
{61,25,-20,3.6,54.6,-71.8,40.1,-89.2,80.5,-26,-43,4,-15.9,0.5,6.6,75,42.8,-9,-4.6,68.5,58.4,-13.3,15,-95.9,20.8,16.5,87.2,12.4,68,-54.9,-5,0.26,-0.721,-46.186,0,-6.1,-36.8},
{61.7,26.2,-18.3,3.4,53,-71.8,40.1,-89.6,80.8,-25.7,-43.3,3.2,-15.3,0.6,6.6,75,42.3,-9.4,-5.7,84.6,60.2,-15.5,16.3,-96.7,12.8,8,79.4,48.1,58.1,-51.2,-5,0.26,-0.734,-45.244,0,-6.1,-38.1},
{62.2,27.3,-16.7,3.1,51.4,-71.8,40.1,-89.9,80.3,-24.7,-45.9,2.2,-13.9,0.9,6.6,75,41.8,-9.9,-6.9,86.9,62,-17.9,17.6,-97.4,7.8,6.7,79,58.4,55.6,-54.8,-5,0.26,-0.747,-44.222,0,-6.1,-39.4},
{62.5,28,-15.7,3.1,50.5,-71.8,40.1,-90.1,80.2,-24.1,-47.2,1.1,-13.5,1,6.6,75,41.5,-10.2,-7.7,88,63.2,-19.5,18.4,-97.8,5.8,5.9,79.1,61.8,54.6,-55.3,-5,0.26,-0.755,-43.48,0,-6.1,-40.3},
{63.5,25.6,-18.6,3.1,53.6,-71.8,40.1,-91.7,82.4,-23.8,-49.6,0.6,-14.1,1,6.6,75,42.4,-10.1,-5.2,81.3,61.4,-15,16.2,-98,14.8,8.7,81.9,66.6,63.3,-43,-4.4,0.241,-0.755,-44.535,-0.019,-6.5,-38.3},
{60.9,12.7,-31.9,3,68.8,-71.8,40.1,-95.9,85.8,-23,-56,0.7,-15.1,0.7,6.3,70.6,46.3,-10.9,4.7,64.8,55,2.9,6.7,-97.5,35.8,14.9,87.2,75,81,-15.3,-4.174,0.149,-0.742,-51.058,-0.072,-8.5,-29.7},
{34.5,-4.9,-44.1,2.9,87.1,-71.8,30.4,-94.5,85.9,-21.7,-64,0.2,-15.4,0.9,5.9,45.3,50.3,-14.5,13.9,52,49,22.3,-5.6,-93.9,49.2,17.3,90,80.9,90,6.6,-3.555,0.038,-0.698,-55.66,-0.06,-9.9,-18.8},
{22.1,-3.5,-25.8,3,75.8,-42.6,20.6,-85.6,84.1,-20.4,-67.6,-0.4,-14.7,1,5.3,25.1,50.4,-17.3,15.8,47.2,42.8,31.8,-15.4,-85.4,50.9,16.3,90.1,83.5,90.2,12.6,-2.629,-0,-0.605,-52.331,-0.003,-8.9,-10.1},
{-0,-0,0,3,67.2,-24.8,15.3,-78.7,83.1,-19.9,-67.1,-0.2,-14.4,0.7,4.6,14.3,-0,-0,0,45.3,41.5,36.2,-20.7,-83.3,49.3,15.9,90.3,84.9,90.2,11.6,-1.485,0.015,-0.432,-45.138,0.011,-7.7,-5.6},
{-0,-0,0,3,61.6,-15.9,11.7,-71.9,82.4,-19.2,-66.9,-0.2,-13.8,0.3,3.8,7.2,-0,-0,0,44.7,42.8,39.8,-24.3,-84.4,46,15.8,91,85.2,90.2,11,-0.21,0.018,-0.193,-37.104,-0.009,-6.3,-2.9},
{-0,-0,0,3,56.7,-11.1,9.3,-65.5,81.8,-17.4,-68.8,-0.8,-13.1,0.2,2.7,2.7,-0,-0,0,45.4,42.9,41.1,-26.7,-84.4,41.2,16.3,92.9,85.3,90.1,14.1,1.11,-0.003,0.048,-28.796,-0.014,-4.5,-1.2},
{-0,-0,0,3.1,52.2,-8.4,7.9,-60.1,81.4,-15.5,-71.7,-1.1,-12.4,0.1,1.2,-0.2,-0,-0,0,47,38,38,-28.1,-79.5,35.3,17.5,95.8,85.3,90.1,19,2.385,0.002,0.229,-20.762,0.001,-1.9,0.1},
{-0,-0,0,3.1,45.4,-7.6,8,-53.2,81,-15,-72.9,-0.6,-11.4,-0.3,-2.1,-0.6,-0,-0,0,47.9,23,27.5,-28,-62.5,30.4,18.3,98.2,85.4,90.2,21,3.529,0.032,0.382,-13.555,-0.01,3.5,0.7},
{-0,-0,0,3.1,37.3,-7.8,9.3,-45.4,80.3,-16.5,-70.5,-0.1,-11.4,-0.6,-6.2,1.3,-0,-0,0,44.8,-1.6,14.4,-26.7,-28.4,29.4,17.5,98,85.3,90.2,16.6,4.455,0.051,0.513,-7.725,-0.058,10,0.6},
{-0,-0,0,4.4,32.9,-8.4,10.7,-42.7,82.1,-18.9,-63.9,-0.1,-13.1,-0.7,-8.7,3.4,-0,-0,0,38.9,-18.6,8.2,-25.3,-3.6,32,18.8,96.7,85.1,89.3,7.1,5.074,0.035,0.558,-3.823,-0.128,10.2,0.2},
{-0,-0,0,8.4,37.7,-10,10.9,-51.8,92.2,-20.1,-55.6,0.4,-14.7,-0.9,-7.4,3.9,-0,-0,0,48.7,-19.7,8.3,-25.1,-3.6,28.7,28.5,96.2,70.5,88.3,-4.6,5.3,-0.007,0.458,-2.4,-0.199,7,-0},
{-0,-0,0,16.3,48.3,-12.2,10.2,-67.1,106.6,-21.1,-50,1.6,-13.8,-1.2,-2.5,2.8,-0,-0,0,79,-19.5,8.1,-25.8,-3.6,20.4,39.4,94.7,29.2,89.2,-12.4,1.6,-0.037,0.233,4.7,-0.265,2.7,-0},
{-0,-0,0,23.6,61.7,-14.5,8.8,-84.4,118,-24.9,-47.2,2.5,-9.7,-1.4,4.9,1.1,-0,-0,0,102.6,2.3,18.6,-27.2,-41,19.2,40.2,93.5,-14.4,90.1,-7.5,-3.2,-0.038,-0.1,5,-0.342,-5,-0},
{-0,-0,0,23.5,77.2,-16.7,7,-103.4,127.5,-29.7,-44.7,1.8,-6.3,-1.3,15.2,-1.3,-0,-0,0,110.3,19.5,31.4,-29,-69.5,24.1,36.1,94.2,-37.1,90.3,2.4,-10.9,-0.015,-0.555,3.5,-0.445,-14.4,-0},
{50.6,3.1,-14.5,19.7,91.1,-19.2,5,-121.1,134.9,-32.2,-44.2,0.5,-6.1,-1.2,26.4,-3.9,81.8,-38.6,4.7,112.4,28.4,44.6,-31,-86.6,28.4,35.5,95.6,-45.5,90.4,6.5,-19.8,-0,-1.058,4.6,-0.562,-24.2,-0},
{50.4,3.1,-14.4,6.6,91,-19.1,5,-121,115.4,-30.9,-39.4,-2.3,-7.1,-0.8,26.3,-3.9,81.8,-38.5,4.8,100.6,28.5,44.6,-31,-86.6,28.6,18.8,84.7,-28.8,90,-4,-19.7,0,-1.056,4.6,-0.561,-24.1,-0},
{50.5,2.9,-15,2.9,92.4,-19.7,5,-122.2,89.1,-25.5,-41.9,-5.7,-5.3,-0.5,26.6,-3.9,82.8,-39.5,5.3,90.4,29.4,46,-31,-88,17.2,11.7,87.2,-13.3,90,-25.5,-19.9,0,-1.077,4.6,-0.556,-24.3,-0},
{51,2.5,-16.9,3,95.8,-21.6,5,-125.4,85.6,-24.6,-43.4,-5.9,-5.3,-0.5,27.4,-3.9,85.4,-42,6.5,89,31.5,49.4,-31,-91.1,14.9,14.2,88.2,-5,90.1,-30.5,-20.5,0,-1.128,4.6,-0.55,-25.1,-0},
{50.7,2.3,-17.2,3.2,96.6,-21.9,5,-125.9,85.8,-24.6,-43.3,-5.7,-5.6,-0.5,27.4,-3.9,85.9,-42.7,7,89,32.2,50.5,-31,-92,14.5,15.1,88.5,-2.7,90.1,-31,-20.5,0,-1.138,4.6,-0.544,-25.1,-0},
{50,2.2,-16.3,3.1,95.4,-21,5,-124.5,85.5,-24.3,-43.3,-5.7,-5.8,-0.5,26.7,-3.9,85,-41.8,7,88.5,31.8,49.6,-31,-91.2,14.2,15.7,88.8,-0.1,90.1,-32,-20.1,0,-1.116,4.6,-0.537,-24.5,-0},
{49,2.3,-14.9,3,93.1,-19.5,5,-122.1,84.6,-23.7,-43.3,-5.7,-6.1,-0.5,25.8,-3.9,83.2,-40,6.6,87.7,30.8,47.7,-31,-89.5,13.7,16.2,89.3,4.4,90,-33.7,-19.4,0,-1.078,4.6,-0.531,-23.7,-0},
{48.2,2.5,-13.6,3.1,90.8,-18.2,5,-119.6,83.9,-23.1,-43.1,-5.7,-6.4,-0.5,24.9,-3.9,81.3,-38.3,6.1,87.6,29.6,45.6,-31,-87.5,12.3,16.3,89,14.8,86.8,-36.3,-18.7,0,-1.038,4.6,-0.527,-22.8,-0},
{47.5,2.5,-12.7,3.9,89,-17.3,5,-117.7,84.4,-23.1,-43.9,-5.4,-6.7,-0.5,24.3,-3.9,79.8,-37,5.6,88.2,28.6,44,-31,-85.9,9.1,14,85.7,38.2,73,-43.8,-18.2,0,-1.008,4.6,-0.525,-22.3,-0},
{47,2.5,-12.7,5.7,87.7,-17.4,5.2,-116.2,85,-23,-46.4,-4.7,-6.7,-0.5,23.8,-3.5,78.6,-36.2,5.6,86.3,28.3,43,-30.8,-84.9,6.6,9,79.5,66.6,51.2,-59,-17.8,0,-0.984,4.2,-0.52,-21.8,-0.1},
{45.9,2.1,-14,9.8,86.4,-19.4,6.2,-114.2,83.2,-22,-48.5,-3.9,-5.8,-0.4,22.9,-2,76.8,-35.4,6.5,81.6,29.2,42.5,-29.8,-84.5,7.5,4.5,74.6,82,34.9,-73.5,-17.1,0,-0.951,2.8,-0.5,-21,-0.4},
{44.5,1.5,-16.1,19,85.1,-22.7,7.7,-111.6,78.1,-19.8,-48.4,-2.6,-3.5,-0.1,21.6,0.4,74.4,-34.3,7.9,78.6,30.8,42,-28.3,-84.4,9.5,2.3,72.9,79.7,24.2,-79.6,-16.2,0,-0.908,0.4,-0.468,-19.8,-0.9},
{42.5,0.9,-18.7,33.9,83.5,-26.8,9.7,-108.4,70,-17,-46.1,-0.9,0.7,0.3,20.1,3.5,71.2,-32.7,9.4,79.1,32.5,40.9,-26.3,-84.1,10.3,1.4,72.8,62.1,10.7,-80.3,-15.1,0,-0.855,-2.7,-0.426,-18.4,-1.5},
{40.2,0.4,-21.2,50.7,81.6,-31,12.1,-104.3,60.8,-14.5,-42.1,0.9,5.5,0.6,18.3,7.2,67.1,-30.3,10.6,82.3,34,38.9,-23.9,-83.2,10.8,-0,72.6,35.1,-3.6,-76.4,-13.7,0,-0.792,-6.2,-0.377,-16.8,-2.3},
{37.5,0.1,-23,65.8,79.2,-34.9,14.6,-99.3,52.1,-12.4,-36.4,3,9.7,0.8,16.2,11.3,62.1,-27.4,11.1,87.5,34.9,35.8,-21.4,-81.3,12,-5.1,70.3,5.3,-11.4,-61,-12.2,0,-0.719,-10.2,-0.324,-14.9,-3.1},
{34.5,0.2,-24,76,76.1,-37.9,17.3,-93.5,44.1,-10.4,-28.1,4.9,12.1,1,14,15.5,56.6,-24.3,10.9,92.1,35,32,-18.7,-78.4,13,-11.5,66.4,-20,-10.1,-37.5,-10.5,0,-0.64,-14.3,-0.268,-12.9,-3.9},
{31.3,0.6,-23.8,80,72.3,-39.7,20,-86.8,38.1,-8.7,-19.5,5.8,12.5,1.2,11.8,19.7,50.7,-21.2,10.1,93.1,34.4,28,-16,-74.5,11,-12.1,64,-30.5,-2,-16.8,-8.8,0,-0.559,-18.4,-0.212,-10.8,-4.8},
{27.9,1.3,-22.6,80.6,67.8,-40.2,22.5,-79.7,34.5,-7.9,-14.1,6,12.2,1.2,9.5,23.7,44.8,-18.5,9,91.4,33.2,24.2,-13.5,-69.8,7,-8.2,63,-29.6,6.7,-2.6,-7.2,0,-0.478,-22.3,-0.158,-8.7,-5.6},
{24.5,2.2,-20.8,80.5,62.9,-39.7,24.9,-72.3,33.1,-7.7,-12,6.1,12.1,1.2,7.5,27.5,39.2,-16.2,7.9,90,31.7,20.8,-11.1,-64.7,5.2,-5.8,63,-28,11.6,4.1,-5.6,0,-0.403,-26,-0.109,-6.9,-6.3},
{21.2,3.1,-18.6,80.6,57.9,-38.5,26.9,-65.2,32.9,-7.7,-11.4,6.1,12,1.2,5.7,30.7,34.3,-14.4,6.9,89.4,29.9,18.2,-9.1,-59.6,5.1,-4.7,63.4,-27.8,14.1,6.4,-4.3,0,-0.339,-29.1,-0.067,-5.3,-7},
{18.3,3.9,-16.6,80.6,53.4,-36.9,28.5,-59,32.9,-7.7,-11.1,6.1,12,1.2,4.3,33.2,30.2,-13.2,6.2,89.1,28.3,16.2,-7.5,-55.1,5.1,-4,63.5,-27.8,15.2,7.6,-3.3,0,-0.288,-31.6,-0.033,-4,-7.5},
{16.2,4.4,-15.1,80.7,50.1,-35.6,29.6,-54.4,32.9,-7.7,-11,6.1,11.9,1.2,3.4,34.9,27.4,-12.3,5.7,89,27.1,15,-6.4,-51.8,5.1,-3.8,63.5,-27.7,15.4,7.9,-2.5,0,-0.254,-33.3,-0.01,-3.1,-7.8},
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.4,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.2,7.8,-2.3,0,-0.24,-34,-0,-2.8,-8},
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
}},
["GROUND_SLAM@Halberd"] = { base = "GROUND_SLAM", dur = 1.056, set = {activeStart = 0.474, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
{16,4,-15.9,80.3,51.8,-36.4,29.2,-55.7,33.3,-7.7,-11.8,6,11.9,1.2,3.5,34.3,28.3,-12.1,5.9,88.7,28.4,15.2,-6.8,-53.8,4.8,-0.1,63.2,-28,19.1,11.7,-2.613,-0.001,-0.268,-32.41,0.005,-4.1,-7.7},
{17.5,2.1,-19.3,79.2,59.8,-39.3,27,-63.6,33.8,-7.7,-13.1,5.7,11.9,1.1,5,30.7,33.4,-12.6,7.3,88.5,32.9,17.4,-9,-62.1,4.4,2.2,63.3,-28.6,23.3,14.5,-3.7,-0.014,-0.343,-28.219,0.011,-8.3,-6.9},
{18.2,-1.1,-23,76.7,69.6,-41.4,23.7,-72.9,35.1,-7.6,-16,5,11.7,1,7.1,25.4,40.1,-13.4,9.7,88.4,39,21.6,-12.3,-72.6,4,3.1,64.2,-30.3,31,16.7,-5.238,-0.035,-0.451,-22.293,-0.008,-11.8,-5.7},
{17.6,-4.8,-24.6,70.5,79,-40.6,20,-81.7,38.7,-7.3,-22.8,3.4,10.9,0.7,9.5,19.3,47.4,-15,13.8,87.6,45.9,28.6,-16,-83.4,3.6,2.5,67.4,-34.8,49.1,16.9,-7,-0.015,-0.576,-15.5,-0.055,-15.8,-4.3},
{16.1,-7.7,-22.9,58.6,87,-36.3,16.1,-88.9,46.3,-8.3,-32.7,0.4,7.8,0.5,12,13.1,55,-17.6,20.2,87.2,53.6,38.9,-19.9,-93.4,2.7,1.9,71.5,-41.4,73.6,13.2,-8.763,0.059,-0.704,-8.707,-0.053,-20,-2.9},
{14.4,-8.8,-18.7,41.8,93.5,-29.6,12.5,-94.1,60.5,-12.4,-40.4,-2.4,0.4,0.7,14.2,7.3,62.6,-21.9,30.2,75.9,62.7,53.9,-23.5,-101.9,5.7,13.5,82.5,-52.3,88,-9.8,-10.3,0.095,-0.822,-2.781,0.027,-23.7,-1.6},
{12.8,-8.3,-13.8,24.3,98.4,-22.9,9.8,-97.4,77.7,-18.1,-44.7,-3,-7.8,0.8,16,2.9,71.4,-28.4,42.9,49.7,72.6,71.8,-26.2,-108.2,14.9,36.2,101,-66.7,90.4,-50.9,-11.388,0.056,-0.913,1.41,0.101,-22.4,-0.6},
{11.6,-7.5,-10.6,12.7,101.2,-18.6,8.2,-98.9,87.4,-22.2,-47.9,-2.2,-11.7,0.7,17,0.3,76.7,-28.6,41.3,32.8,72.1,71.8,-27.8,-111.6,22.1,46.9,109.4,-76.6,90.1,-73.6,-11.8,0.007,-0.965,3,0.124,-16.6,-0.1},
{11.6,-7.3,-10.2,8.6,101.3,-17.9,8,-99,89.3,-23.6,-48.5,-1.9,-12.9,0.6,17,0,77.1,-28.6,41.1,23.4,71.9,71.8,-28,-111.7,26.7,44.9,106.7,-82.5,90.2,-72.5,-12.8,0,-0.965,0,0.124,-15.6,-0},
{12.6,-6.8,-10.1,6.7,99.1,-17.6,8,-98.5,89.4,-23.5,-46.5,-1.9,-13.9,0.6,16.1,0,75,-28.5,41.1,9.5,71.3,71.8,-28,-109.7,32.2,42.5,103.9,-85.9,90.7,-66.5,-12.1,0,-0.914,0,0.116,-14.7,-0},
{14.4,-6,-9.8,4.8,95.1,-17,8,-97.6,89.7,-23.6,-45,-1.9,-14.3,0.5,14.4,0,71.1,-28.4,41.2,2.5,70.1,71.8,-28,-105.9,34.8,41.6,102.9,-86.3,91,-63,-10.8,0,-0.82,0,0.102,-13.2,-0},
{-0,-0,0,3.6,89.5,-16.1,8,-96,90,-23.9,-44.6,-1.7,-14.2,0.4,12,0,-0,-0,0,2.4,61.7,60.6,-28,-100.6,34.7,41.4,102.9,-86.3,91,-62.3,-9,0,-0.693,0,0.083,-11,-0},
{-0,-0,0,3.2,82.8,-15.1,8,-93.8,90.1,-24,-44.6,-1.6,-14.1,0.3,9.2,0,-0,-0,0,2.4,52.4,49.6,-28,-93.9,34.6,41.3,102.9,-86.3,91,-62.2,-6.9,0,-0.541,0,0.059,-8.4,-0},
{-0,-0,0,3.2,75.3,-13.8,8,-90.8,90.9,-25.5,-45.2,-1.2,-13.7,-0.1,6,0,-0,-0,0,2.3,43.4,40.8,-28,-85.8,35.6,42,102.2,-86.4,91.1,-64,-4.5,0,-0.371,0,0.033,-5.5,-0},
{-0,-0,0,3.1,67.3,-12.5,8,-87.1,93.1,-28.8,-48,-0.7,-12.9,-1.3,2.7,0,-0,-0,0,2.2,34.4,33.4,-28,-76.6,32.9,44.4,103.2,-86.7,91.4,-70.4,-2.1,0,-0.192,0,0.006,-2.5,-0},
{-0,-0,0,3.8,59.1,-11.2,8,-82.8,97.7,-30.1,-51.7,-1.2,-11.9,-2.8,-0.6,0,-0,-0,0,2,25.2,26.9,-28,-66.1,24.3,50.7,107.4,-87.1,92,-78,0.4,0,-0.012,0,-0.021,0.5,-0},
{-0,-0,0,6.1,51.2,-10,8,-78,104.7,-26.1,-54.7,-1.7,-10.4,-3.9,-3.8,0,-0,-0,0,1.6,15.6,21.2,-28,-54.3,19.2,60.9,110.3,-87.8,92.9,-81.3,2.9,0,0.162,0,-0.048,3.5,-0},
{-0,-0,0,8.5,43.9,-8.9,8,-73,110.5,-18.7,-59.2,-1.4,-8.8,-4.4,-6.8,0,-0,-0,0,1.3,5.5,15.8,-28,-40.7,19.3,69.9,110.7,-88.5,93.6,-81.8,5.1,0,0.321,0,-0.072,6.2,-0},
{-0,-0,0,9.3,37.4,-8,8,-68.2,113.4,-12.1,-63.8,-0.9,-7.4,-4.7,-9.3,0,-0,-0,0,1.2,-6.3,10.1,-28,-23.5,19.7,74.3,110.8,-88.8,94,-82,7,0,0.459,0,-0.093,8.5,-0},
{-0,-0,0,10,32.2,-7.2,8,-64.1,114.5,-8.6,-65.9,-0.7,-6.1,-4.8,-11.3,0,-0,-0,0,1.5,-19,4.3,-28,-3.6,21.8,75.6,110.8,-88.3,93.6,-81.6,8.5,0,0.568,0,-0.109,10.4,-0},
{-0,-0,0,10.5,28.7,-6.8,8,-61.1,118.1,-6.9,-64.4,-0.5,-5.8,-4.8,-12.7,0,-0,-0,0,6.6,-19.9,4.2,-28,-3.6,25.5,77.6,110.7,-86.9,92.4,-76.1,9.5,0,0.64,0,-0.121,11.6,-0},
{-0,-0,0,12.2,27.2,-6.6,8,-59.8,129.9,-7.2,-60.7,0,-6.5,-4.9,-13.2,0,-0,-0,0,23.1,-20.3,4.1,-28,-3.6,24.8,82.4,108,-65.9,91.3,-55.6,9.9,0,0.669,0,-0.125,12.1,-0},
{-0,-0,0,16,26.7,-6.5,8,-58.8,144.5,-11.3,-57.8,1,-6,-5,-13.2,0,-0,-0,0,41.7,-20.2,4.1,-28,-3.6,19.2,85.8,102.2,-21.4,89.9,-26.9,9.9,0,0.678,0,-0.125,12.1,-0},
{-0,-0,0,16.1,25.5,-6.2,8,-56.6,152.6,-17,-55.7,1,-4.1,-5,-13.2,0,-0,-0,0,48.2,-20.1,4,-28,-3.6,15.4,85.5,98.2,8.5,88.3,-10.7,9.9,0,0.697,0,-0.125,12.1,-0},
{-0,-0,0,12.3,24.6,-6,8,-55.1,156,-20.6,-52.9,-0,-2,-5,-13.2,0,-0,-0,0,46.3,-20.1,4,-28,-3.6,15,85.1,97.3,16.1,87.4,-7.3,9.9,0,0.709,0,-0.125,12.1,-0},
{-0,-0,0,8.6,25.2,-6,8,-53.8,159.3,-22.7,-50.2,-1,-0.2,-5,-12.4,0,-0,-0,0,43.9,-19.8,4.1,-28,-3.6,15.6,86.7,97.3,19.1,87.2,-6.7,9.3,0,0.695,0,-0.133,11.4,-0},
{-0,-0,0,5.5,27.2,-5.9,8,-50.2,163.1,-24.8,-47.4,-2.4,2.8,-5,-9.9,0,-0,-0,0,42.1,-18.9,4.3,-28,-3.6,16.5,88.9,97.6,20.3,87.3,-6.5,7.4,0,0.642,0,-0.16,9.1,-0},
{-0,-0,0,3.5,30.5,-5.9,8,-46,166.2,-26.1,-42.7,-4.6,6.4,-5.1,-6.1,0,-0,-0,0,42.5,-17.5,4.6,-28,-3.6,18,90,98.4,18.8,88,-7.8,4.6,0,0.552,0,-0.199,5.6,-0},
{-0,-0,0,3,35.3,-6.1,8,-44.1,166.4,-26,-36.3,-6.3,7,-5.2,-1.7,0,-0,-0,0,48.5,-16,4.9,-28,-3.6,19.9,90.2,99.2,11.6,88.9,-14,1.3,0,0.427,0,-0.244,1.6,-0},
{-0,-0,0,3,42.4,-6.9,8,-47.8,163.7,-25.4,-30,-6.5,4.6,-5.2,2.8,0,-0,-0,0,60.4,-14.6,5.3,-28,-3.6,21.5,90.2,99.7,-1.6,89.2,-25.9,-2.1,0,0.269,0,-0.289,-2.6,-0},
{-0,-0,0,3,51.7,-8.4,8,-58.4,160.7,-25.5,-25.1,-5.9,2.5,-5.1,6.9,0,-0,-0,0,72.8,-13.8,5.7,-28,-3.6,22.5,90.2,99.6,-15.2,88.3,-38.2,-5.2,0,0.084,0,-0.327,-6.3,-0},
{-0,-0,0,2.9,61,-10.6,8,-71.6,158.7,-25.9,-22,-5.4,1.9,-5,10.5,0,-0,-0,0,80.5,-2.3,11.8,-28,-23.5,22.8,90.2,99.3,-23.8,86.9,-45.9,-7.8,0,-0.114,0,-0.36,-9.6,-0},
{-0,-0,0,3.1,70.9,-13.7,8,-86.4,157,-27.7,-21.3,-4.9,0.8,-4.9,14.2,0,-0,-0,0,86,14,22,-28,-52,22.3,90.2,98.1,-27.4,87.1,-48.9,-10.7,0,-0.348,0,-0.393,-13.1,-0},
{-0,-0,0,3.4,82,-19,8,-103.2,154.9,-31.2,-22.5,-4,-2,-4.8,19,0,64.5,-27.2,5.2,93,26,33.2,-28,-73.5,21,90.1,95.5,-28.7,89,-49.5,-14.2,0,-0.648,0,-0.435,-17.4,-0},
{47.9,0.3,-23.5,3.2,95.3,-30.6,8,-122,148.3,-34.1,-22.3,-3.6,-4.4,-4.7,25.4,0,81.5,-40.6,10.7,98.4,36.1,49.6,-28,-92.1,18.8,80.3,93.8,-28.2,90.1,-45.3,-19.1,0,-1.043,0,-0.491,-23.3,-0},
{49.4,0.3,-25.9,2.3,97.3,-33.1,8,-124.5,132.2,-36.4,-18.5,-4.4,-4.7,-4.6,26.4,0,83.8,-43.1,11.4,100.9,37.3,52.4,-28,-94.2,14,50.9,94.7,-24.5,90.1,-32.5,-19.8,0,-1.101,0,-0.499,-24.2,-0},
{49.2,0.2,-25.9,2.9,97.4,-33.1,8,-124.5,83.7,-22.4,-40.5,-8.2,-2.4,-4.6,26.3,0,83.8,-43.1,11.6,85.5,37.4,52.5,-28,-94.3,13.4,18.5,90.7,-7.7,90.1,-37.8,-19.7,0,-1.101,0,-0.497,-24.1,-0},
{49.3,-1.3,-30.4,3.4,102.3,-37.7,8,-128.4,84.3,-22.5,-41,-7.8,-2.7,-4.6,27.5,0,87.3,-47.2,13.8,86.1,40.4,57.8,-28,-97.9,13.9,18,89.9,-7.5,90.1,-36.1,-20.6,0,-1.167,0,-0.494,-25.2,-0},
{48.9,-2.2,-32.1,4.5,104.2,-39.5,8,-129.8,85.8,-22.9,-40.7,-7.5,-3.1,-4.6,27.9,0,88.6,-49,15,87.9,41.7,60.3,-28,-99.3,13.6,17.8,90.1,-6,90.1,-34.2,-20.9,0,-1.19,0,-0.49,-25.5,-0},
{48.6,-2,-30.9,4.7,103.3,-38.3,8,-128.9,86,-22.9,-40.8,-7.2,-3.4,-4.6,27.5,0,88,-48.2,14.9,88.7,41.5,59.5,-28,-98.9,13.2,17.7,90.1,-4.9,90.1,-33.8,-20.6,0,-1.176,0,-0.485,-25.2,-0},
{48.2,-1.2,-28.2,4.2,100.7,-35.4,8,-126.6,85.1,-22.7,-41.4,-7.1,-3.6,-4.6,26.7,0,86.1,-45.9,14,88.3,40.2,56.9,-28,-97.3,12.9,17.7,90.1,-4.1,90.1,-34.8,-20,0,-1.14,0,-0.48,-24.4,-0},
{47.7,-0.5,-25.3,3.6,97.7,-32.4,8,-123.8,84.1,-22.3,-41.9,-7.1,-3.9,-4.5,25.7,0,83.8,-43.3,12.9,87.4,38.7,53.8,-28,-95.2,12.8,17.8,90,-3.4,90.1,-36,-19.3,0,-1.095,0,-0.475,-23.5,-0},
{47,0,-23,3.3,95,-30.1,8,-121.2,83.5,-22.1,-41.8,-7,-4.1,-4.5,24.8,0,81.8,-41.1,12,87.5,37.3,51.2,-28,-93.3,12.3,17.7,89.5,0.7,88,-37.4,-18.6,0,-1.054,0,-0.469,-22.7,-0},
{46.3,0.3,-21.5,3.8,93.1,-28.5,8,-119.3,83.7,-22.2,-41,-6.8,-4.5,-4.5,24.1,0,80.3,-39.7,11.4,88.6,36.4,49.5,-28,-91.9,10.3,16.3,87,17.6,78.3,-42.4,-18.1,0,-1.025,0,-0.464,-22.1,-0},
{45.8,0.4,-20.8,4.4,92.2,-27.7,8,-118.3,84.6,-22.2,-40.9,-6.5,-4.7,-4.5,23.7,0,79.6,-38.9,11.2,89.3,36,48.7,-28,-91.2,7.1,13.7,82.6,42.5,63.9,-51.3,-17.7,0,-1.009,0,-0.46,-21.7,-0},
{45.5,0.3,-20.6,4.1,92.1,-27.5,8,-118,84.1,-21.4,-42.1,-6.4,-4.6,-4.5,23.5,0,79.4,-38.8,11.3,88.4,36.1,48.7,-28,-91.2,4.9,11.3,79.4,57.7,55.4,-58.2,-17.6,0,-1.005,0,-0.456,-21.5,-0},
{45.4,0.2,-20.7,4.3,92.4,-27.7,8,-118.2,82.9,-20.6,-42.9,-5.9,-4.6,-4.3,23.5,0,79.7,-39.1,11.6,87.1,36.5,49.2,-28,-91.6,4.5,9.9,78.2,61.3,52.8,-61,-17.6,0,-1.01,0,-0.453,-21.5,-0},
{45.4,0,-21.1,7.4,93,-28.1,8,-118.7,81.1,-19.6,-42.9,-4.9,-4,-3.9,23.6,0,80.1,-39.5,12,86.9,36.9,49.9,-28,-92.2,5,8.6,77.3,59.3,49.7,-61.5,-17.7,0,-1.018,0,-0.451,-21.6,-0},
{45.4,-0.1,-21.5,18.8,93.6,-28.5,8,-119.2,75.6,-17.4,-42.3,-3.3,-1.9,-2.8,23.8,0,80.6,-40,12.3,88.6,37.3,50.5,-28,-92.7,6.1,4.9,75.1,46.7,39.2,-59.9,-17.8,-0,-1.026,0,-0.45,-21.8,-0},
{45.1,-0.3,-22.2,37,93.6,-29.5,8.4,-118.9,66.7,-14.6,-40.8,-1.6,1.8,-1,23.6,0.6,80.2,-39.8,12.7,91.7,37.8,50.5,-27.6,-92.9,8.1,-1.3,71.5,23.4,21.2,-55.7,-15.4,-0.044,-1.02,5.2,-0.441,-23.8,-0.1},
{44.2,-0.7,-23.5,52,92.6,-31.5,9.3,-117.1,58.9,-12.7,-38.5,-0.2,5.4,0.1,22.7,2,78.4,-38.6,13.4,94.1,38.5,49.5,-26.7,-92.5,10.1,-6.7,68.2,2.5,6.8,-49.8,-15.138,-0.148,-0.99,4.271,-0.398,-28.6,-0.5},
{42.8,-1.1,-25,61.8,90.9,-34,10.6,-114.1,52.8,-11.6,-35.9,1.3,8.5,0.4,21.4,4.2,75.4,-36.4,13.9,95.3,39,47.3,-25.4,-91.5,11.5,-10.1,66.4,-10.7,0.5,-42.9,-14.415,-0.269,-0.941,1.704,-0.292,-34.9,-0.9},
{40.9,-1.3,-26.4,69.4,88.5,-36.7,12.3,-110.1,47.2,-10.4,-33.2,3,11,0.6,19.8,7,71.3,-33.5,14.1,95.8,39.2,44.2,-23.7,-89.8,12.6,-12.5,65.4,-19.6,-1.2,-35.3,-13.322,-0.341,-0.877,-2.175,-0.119,-33,-1.6},
{38.6,-1.4,-27.3,74.7,85.6,-39.2,14.3,-105.2,42.6,-9.2,-29.4,4.3,12.4,0.9,17.8,10.3,66.5,-30.1,13.8,95.6,39,40.3,-21.7,-87.3,13.1,-14,64.8,-25.9,-0.7,-27.8,-11.952,-0.312,-0.803,-7.037,0.074,-29.7,-2.3},
{36.1,-1.1,-27.6,78,82.2,-41.2,16.5,-99.6,39.7,-8.6,-24.3,5.2,12.7,1,15.7,13.8,61.1,-26.6,13.1,95.1,38.4,36,-19.5,-84.1,12.8,-14.4,64.9,-30.2,0.9,-20.9,-10.397,-0.181,-0.723,-12.555,0.208,-26.2,-3.1},
{33.4,-0.6,-27.1,80.1,78.3,-42.5,18.8,-93.3,37.7,-8.4,-19.1,5.8,12.5,1.2,13.6,17.5,55.5,-23.4,11.9,94.5,37.5,31.6,-17.2,-80.2,12.1,-13.7,65.1,-32.9,2.8,-14.7,-8.75,-0.016,-0.64,-18.4,0.229,-22.6,-3.9},
{30.5,0.2,-25.9,81,73.9,-42.9,21.1,-86.7,35.8,-8.1,-15.1,6.1,12.3,1.2,11.4,21.1,49.8,-20.4,10.6,93.2,36.1,27.5,-14.9,-75.7,10.1,-11.7,64.4,-32.7,4.3,-8.5,-7.103,0.101,-0.559,-24.245,0.153,-19,-4.7},
{27.5,1.1,-24,81.2,69.1,-42.4,23.3,-79.8,33.9,-7.9,-12.4,6.2,12.1,1.3,9.4,24.7,44.3,-18,9.3,91.1,34.5,23.8,-12.7,-70.8,7.2,-9.1,63,-30,5.5,-2.6,-5.548,0.13,-0.481,-29.763,0.049,-15.6,-5.5},
{24.4,2.1,-21.7,81.1,64,-41.2,25.3,-72.8,33,-7.8,-11.1,6.2,12,1.3,7.5,28,39.2,-15.9,8.1,89.9,32.6,20.6,-10.7,-65.6,5.8,-7.6,62.6,-28.3,7,0.8,-4.178,0.095,-0.409,-34.625,-0.021,-12.4,-6.3},
{21.4,3,-19.3,81,59,-39.5,27.1,-66,32.7,-7.8,-10.6,6.2,12,1.3,5.8,30.9,34.5,-14.4,7.1,89.6,30.7,18.1,-8.9,-60.5,5.6,-7.2,63,-28.1,8.8,2.3,-3.085,0.046,-0.346,-38.504,-0.04,-9.7,-6.9},
{18.6,3.8,-17.1,81,54.3,-37.6,28.5,-59.8,32.6,-7.8,-10.4,6.2,11.9,1.3,4.5,33.2,30.6,-13.2,6.3,89.3,28.9,16.3,-7.5,-55.9,5.5,-6.8,63.3,-28,10.2,3.4,-2.362,0.014,-0.295,-41.071,-0.029,-6,-7.4},
{16.4,4.4,-15.4,80.9,50.7,-36,29.6,-55.1,32.6,-7.8,-10.4,6.2,11.9,1.2,3.5,34.8,27.8,-12.4,5.7,89.2,27.4,15.1,-6.4,-52.4,5.5,-6.4,63.4,-27.9,11.2,4.2,-2.1,0.002,-0.259,-42,-0.011,-3.7,-7.8},
{15.3,4.7,-14.5,80.8,48.7,-35.1,30.1,-52.6,32.7,-7.8,-10.5,6.2,11.9,1.2,3,35.6,26.3,-12,5.5,89.1,26.6,14.5,-5.9,-50.5,5.4,-5.6,63.5,-27.8,12.6,5.4,-2.2,0,-0.241,-34.6,-0.001,-2.8,-8},
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
}},
["AIR_DIVE@Halberd"] = { base = "AIR_DIVE", dur = 0.748, set = {}, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{-0,-0,0,18.1,79.6,-9.3,8,-97.7,193,-31.5,5.5,84.8,90,-80,9.2,0,-0,-0,0,44.2,63.2,71.8,-28,-116.5,101.4,19.5,65,33.1,12.4,76,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,17.8,79.6,-9.3,8,-97.7,193.3,-31.5,5.5,84.8,90,-80,9.2,0,-0,-0,0,44.3,63.2,71.8,-28,-116.5,101.4,19.6,64.9,32.9,12.1,75.4,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,17,79.6,-9.3,8,-97.7,194,-31.4,5.7,84.8,90,-80,9.2,0,-0,-0,0,44.6,63.2,71.8,-28,-116.5,101.3,20,64.6,32.4,11.5,74,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,16.4,79.6,-9.3,8,-97.7,194.5,-31.3,5.9,84.7,89.9,-80,9.2,0,-0,-0,0,44.8,63.2,71.8,-28,-116.5,101.3,20.2,64.4,31.9,10.9,72.9,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,15.9,79.6,-9.3,8,-97.7,194.9,-31.3,6,84.7,89.9,-80,9.2,0,-0,-0,0,45,63.2,71.8,-28,-116.5,101.3,20.4,64.3,31.6,10.6,72.2,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,14.8,79.6,-9.3,8,-97.7,195.8,-31.1,6.3,84.7,89.9,-80,9.2,0,-0,-0,0,45.5,63.2,71.8,-28,-116.5,101.2,20.7,64,31,9.9,70.9,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,13.6,79.6,-9.3,8,-97.7,196.9,-31,6.6,84.7,89.9,-79.9,9.2,0,-0,-0,0,46.1,63.2,71.8,-28,-116.5,101,21.1,63.6,30.3,9.2,69.5,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,13,79.6,-9.3,8,-97.7,197.4,-30.9,6.8,84.7,89.9,-80,9.2,0,-0,-0,0,46.4,63.2,71.8,-28,-116.5,101,21.3,63.5,30,8.9,68.9,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,13,79.6,-9.3,8,-97.7,197.4,-30.9,6.8,84.7,89.9,-80,9.2,0,-0,-0,0,46.4,63.2,71.8,-28,-116.5,101,21.3,63.5,30,8.9,68.9,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,13,79.6,-9.3,8,-97.7,197.4,-30.9,6.8,84.7,89.9,-80,9.2,0,-0,-0,0,46.4,63.2,71.8,-28,-116.5,101,21.3,63.5,30,8.9,68.9,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,13,79.6,-9.3,8,-97.7,197.4,-30.9,6.8,84.7,89.9,-80,9.2,0,-0,-0,0,46.4,63.2,71.8,-28,-116.5,101,21.3,63.5,30,8.9,68.9,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,12.6,79.6,-9.3,8,-97.7,197.8,-30.9,6.9,84.7,89.9,-80,9.2,0,-0,-0,0,46.6,63.2,71.8,-28,-116.5,100.9,21.4,63.3,29.8,8.7,68.6,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,11.5,79.6,-9.3,8,-97.7,198.8,-30.8,7.2,84.7,89.9,-80,9.2,0,-0,-0,0,47.2,63.2,71.8,-28,-116.5,100.9,21.8,62.9,29.4,8.3,67.8,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,10.6,79.6,-9.3,8,-97.7,199.6,-30.8,7.4,84.7,89.9,-80,9.2,0,-0,-0,0,47.6,63.2,71.8,-28,-116.5,100.8,22,62.6,29,8,67.2,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,10.4,79.6,-9.3,8,-97.7,199.8,-30.8,7.5,84.7,89.8,-80,9.2,0,-0,-0,0,47.7,63.2,71.8,-28,-116.5,100.8,22.1,62.5,28.9,8,67.1,-6.9,0,0.108,0,0,-8.5,-0},
{-0,-0,0,10.4,79.2,-9.2,8,-96.2,199.8,-30.8,7.5,84.7,89.8,-80,9.3,0,-0,-0,0,47.7,62.8,70,-28,-115.1,100.8,22.1,62.5,28.9,8,67.1,-7,0,0.116,0,0.004,-8.5,-0},
{-0,-0,0,10.4,77.3,-9,8,-90.1,199.8,-30.8,7.5,84.7,89.8,-80.1,9.5,0,-0,-0,0,47.7,58.8,59.4,-28,-109.4,100.8,22,62.5,28.9,8,67.1,-7.1,0,0.143,0,0.02,-8.7,-0},
{-0,-0,0,8.5,74.4,-8.6,8,-81.1,199.6,-30.4,7.9,84.7,89.8,-80.2,9.9,0,-0,-0,0,47.3,54.2,49.2,-28,-100.7,100.5,21.1,63.8,27,9.4,67.2,-7.4,0,0.172,0,0.039,-9.1,-0},
{-0,-0,0,4.9,71.1,-8.2,8,-71.2,197.5,-29.5,10,84.7,89.8,-80.2,10.7,0,-0,-0,0,46.3,49.3,41,-28,-90.7,99.3,17.5,67.8,19.1,16,67.5,-8,0,0.182,0,0.052,-9.8,-0},
{-0,-0,0,3.1,68.7,-8,8,-63.2,192.3,-28.5,13.7,84.8,89.8,-80.1,11.8,0,-0,-0,0,45.4,44.9,35.4,-28,-81.4,97.1,13.6,72.7,4.5,30.2,65.6,-8.9,0,0.157,0,0.051,-10.8,-0},
{-0,-0,0,3,69.1,-8.4,8,-61.1,185.9,-28.5,16.5,84.9,89.7,-80.2,13.4,0,-0,-0,0,48.8,42.1,32.9,-28,-75.8,91.2,16.3,75.4,-14.1,50,54,-10,0,0.078,0,0.028,-12.3,-0},
{-0,-0,0,3,73.6,-9.8,8,-67.8,180.4,-29.6,17.5,84.9,89.3,-80.1,15.4,0,-0,-0,0,57.8,42.1,34.1,-28,-76.5,82,25.8,76.5,-31.1,67.9,34.1,-11.5,0,-0.065,0,-0.024,-14.1,-0},
{-0,-0,0,3.4,80.6,-12.3,8,-80.2,176.8,-30.9,17.6,84.8,87.9,-80,17.7,0,-0,-0,0,66.4,44.2,38.5,-28,-82.1,74.9,34.3,78,-41.1,76.9,17.3,-13.3,0,-0.262,0,-0.099,-16.2,-0},
{-0,-0,0,4.1,89.2,-16.4,8,-96.1,174.2,-32.3,17.1,84.8,86.1,-80.1,20.7,0,-0,-0,0,72.3,46.6,45.9,-28,-89.8,70.8,38.7,79.6,-45.6,79.7,7.3,-15.5,0,-0.528,0,-0.202,-19,-0},
{-0,-0,0,3.9,98.3,-24.8,8,-114.5,172.1,-35,16.7,84.3,84.8,-80,24.8,0,-0,-0,0,77.2,47.1,55.6,-28,-97,66.5,40,80.4,-46.5,81.3,1.9,-18.6,0,-0.885,0,-0.341,-22.7,-0},
{44.9,-2.7,-26.9,2.8,103.3,-34.2,8,-125.5,169.6,-39.7,16.7,82.9,83.5,-79.7,27.6,0,86.6,-47,17.4,83.9,45.1,60.5,-28,-99.4,58.6,39.8,80.9,-44.2,83.3,-2,-20.7,0,-1.133,0,-0.437,-25.3,-0},
{44.7,-2.6,-26.5,3,103,-33.8,8,-125.1,143.8,-84.2,26.3,78.9,84.8,-72.9,27.4,0,86.3,-46.6,17.4,87.3,45,60.3,-28,-99.3,21.6,15,89.6,-16.8,90.1,-22.3,-20.5,0,-1.128,0,-0.434,-25.1,-0},
{44.2,-3.9,-28.8,2.9,105.9,-36.3,8,-127.3,142.9,-90.5,26.9,78.8,84.3,-69.3,28,0,88.7,-49.9,19.8,85.8,47.5,64.8,-28,-101.4,18.9,16.2,90.3,-13.2,90.1,-28.2,-21,0,-1.165,0,-0.429,-25.6,-0},
{43.4,-5.4,-31,3.2,108.7,-38.6,8,-129.1,142.7,-89.7,26.7,78.6,83.9,-69.3,28.4,0,91.1,-53.5,22.6,93.3,50.3,69.8,-28,-103.4,11.6,15.2,87.7,17.8,70.4,-35.8,-21.3,0,-1.198,0,-0.423,-26.1,-0},
{43,-5.3,-30.2,3.9,108.3,-37.9,8,-128.6,143.4,-89.1,25.6,78.5,83.4,-69.1,28.1,0,90.8,-53.2,22.8,94.2,50.5,69.7,-28,-103.4,6.5,14.3,84.3,39.7,57.1,-46.8,-21.1,0,-1.19,0,-0.417,-25.8,-0},
{42.9,-4.3,-27.8,4.2,105.7,-35.3,8,-126.5,143.8,-89.7,24.8,78.4,82.9,-68.1,27.3,0,88.6,-50,21.2,94.6,48.7,66,-28,-102,3.5,13.2,82.1,50.4,50.1,-53.3,-20.4,0,-1.156,0,-0.41,-25,-0},
{42.7,-3.1,-25.1,4,102.5,-32.4,8,-123.7,143.9,-90.3,24.4,78.3,82.4,-66.4,26.2,0,85.9,-46.4,19.2,94.2,46.4,61.6,-28,-99.9,2.8,12.8,81.1,53.4,48.1,-56,-19.7,0,-1.112,0,-0.405,-24.1,-0},
{42.4,-2.3,-22.9,3.8,99.6,-30.1,8,-121.2,143.5,-90.4,24.2,78,81.8,-64.4,25.4,0,83.6,-43.6,17.5,93.4,44.5,57.9,-28,-97.9,3.3,12.8,80.5,54.6,47.4,-57.5,-19,0,-1.072,0,-0.401,-23.3,-0},
{42.2,-1.8,-21.7,6.2,97.8,-28.8,8,-119.6,137.7,-90.4,19.9,72.3,77.1,-59.4,24.8,0,82.2,-41.9,16.4,92.8,43.2,55.7,-28,-96.5,4.2,11.6,79.2,51.7,43.9,-58.7,-18.6,-0,-1.046,0,-0.4,-22.8,-0},
{41.7,-1.8,-22,14.2,96.2,-29.4,8.5,-117.8,113.8,-77.7,0.8,53.1,60.2,-46.9,24.1,0.8,80.3,-40.3,16.1,92.2,42.7,53.7,-27.5,-95.5,6.2,7.2,75.6,38.9,32.1,-59.7,-14.7,-0.057,-1.015,7.6,-0.386,-25.5,-0.2},
{40.6,-2.2,-23.7,29.1,94.2,-32.1,9.8,-114.9,79.4,-46.7,-25.4,26.3,34.3,-28,22.8,3,77.2,-37.7,16.2,91.4,42.7,50.9,-26.2,-94.2,8.7,0.7,70.6,18,14.6,-59,-14.35,-0.182,-0.966,6.298,-0.319,-32.2,-0.7},
{38.9,-2.6,-26,48,91.8,-35.9,11.7,-111,58,-21,-35.6,8.5,16.1,-10.7,21,6.1,72.9,-34.3,16.2,91.9,42.7,47.1,-24.3,-92.5,10.5,-4.9,67.1,-2.1,1.2,-53.5,-13.4,-0.291,-0.901,2.764,-0.161,-35,-1.4},
{36.7,-2.8,-28.1,63.9,88.8,-39.9,14.1,-106,48.8,-11.7,-32.8,3.7,11.4,-1.8,18.8,9.9,67.4,-30.3,15.5,93.4,42.2,42.2,-21.9,-89.9,11.8,-9.2,65.1,-17.4,-4.6,-42.8,-12,-0.285,-0.822,-2.444,0.048,-31.3,-2.2},
{34.2,-2.4,-29.2,73.6,85,-43.1,16.7,-99.8,42.3,-9.1,-27.6,4.3,12.1,0.6,16.3,14.1,61.1,-26.1,14.2,94.2,41.2,36.6,-19.3,-86.1,12.6,-12.2,64,-27.7,-4.9,-30.4,-10.3,-0.147,-0.732,-8.768,0.192,-27.2,-3.2},
{31.5,-1.5,-28.7,78.6,80.2,-44.8,19.5,-92.6,38.4,-8.4,-21,5.4,12.5,1.1,13.6,18.6,54.4,-22.2,12.4,94.2,39.5,31,-16.5,-81.2,12.3,-13.1,64.1,-33,-1.9,-19.7,-8.45,0.025,-0.635,-15.65,0.19,-22.7,-4.2},
{28.4,-0.2,-26.8,80.6,74.3,-44.7,22.2,-84.5,35.7,-8.1,-15.5,6,12.3,1.2,11,23,47.6,-18.9,10.5,93,37.2,25.8,-13.8,-75.2,10.3,-11.6,63.9,-33.2,1.8,-10.6,-6.6,0.112,-0.536,-22.532,0.088,-18.3,-5.1},
{25.1,1.3,-23.7,81.1,67.5,-43.1,24.8,-75.8,33.7,-7.8,-12.1,6.2,12.1,1.3,8.4,27.1,41.1,-16.3,8.7,90.9,34.5,21.6,-11.2,-68.6,7.3,-9,62.9,-30.2,4.6,-3,-4.9,0.097,-0.442,-28.856,-0.005,-14,-6.1},
{21.6,2.7,-20.2,81.1,60.6,-40.5,27,-67.2,32.7,-7.7,-10.7,6.2,12,1.3,6.2,30.6,35.2,-14.4,7.3,89.7,31.6,18.3,-9,-61.9,5.8,-7.4,62.7,-28.4,7.3,1.2,-3.5,0.044,-0.359,-34.064,-0.036,-10.3,-6.9},
{18.3,3.8,-17.1,81,54.4,-37.8,28.7,-59.6,32.6,-7.8,-10.4,6.2,11.9,1.3,4.4,33.4,30.4,-13,6.3,89.4,29,16.1,-7.3,-55.9,5.6,-6.9,63.2,-28.1,9.7,3,-2.55,0.01,-0.294,-37.598,-0.024,-5.8,-7.5},
{16,4.5,-15.1,80.9,50,-35.7,29.8,-54.1,32.6,-7.8,-10.5,6.2,11.9,1.2,3.3,35.2,27.2,-12.2,5.6,89.2,27.2,14.9,-6.2,-51.6,5.4,-5.9,63.4,-27.9,11.9,4.9,-2.2,0.001,-0.252,-38.9,-0.006,-3.4,-7.9},
{15.2,4.7,-14.4,80.7,48.6,-35,30.1,-52.3,32.9,-7.8,-10.9,6.1,11.9,1.2,3,35.7,26.2,-12,5.5,88.9,26.6,14.5,-5.9,-50.3,5.2,-3.8,63.5,-27.7,15.1,7.7,-2.2,0,-0.24,-34,0,-2.8,-8},
}},
}
```

### `src/shared/WeaponsController/AnimData/AnimFrames_TwinKatanas.luau` (179 lines)

```luau
--!strict
-- Frame 60 fps untuk TwinKatanas (regenerated upright grip + natural elbows). k = nama joint, v = nilai per frame.
return {
["TK_1@TwinKatanas"] = { base = "TK_1", dur = 0.3608, set = {activeStart = 0.303, activeEnd = 0.623, waveAt = 0.404, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{-0.4,1.2,-3.4,48.8,37.2,-10.1,12.5,-31.8,20.5,-23,-0,13.7,26.9,13.9,5.3,8,25.5,-12,1.8,47.7,12.5,15.2,-23.5,-33.4,20.1,26,6,15,-35.5,-16.7,-4,-0.151,-7,0,-4.8,-2.4},
{0.6,0.6,-4.3,53.2,43.9,-11.1,12,-38.9,21.1,-29.1,-2,21.7,37,24.1,5.8,7,30.7,-12.5,3.8,52.3,19.8,18.9,-24,-44.6,20.2,31.7,7.3,23.3,-43.2,-27.8,-4.3,-0.213,-6.1,0.044,-5.3,-2.1},
{-0.4,-0.9,-5.5,61.2,56.6,-12.3,10.7,-49.8,22.4,-41.4,-7.5,40.7,53.9,41.2,6.9,4.7,39.2,-13.5,9.1,61.1,33.6,27.5,-25.3,-63.5,21.5,43.8,12.8,42.6,-55.9,-44.3,-5.2,-0.356,-4.1,0.144,-6.3,-1.4},
{-4.6,-2.6,-5.7,69.3,68.3,-12,9.2,-56.4,33.8,-45.9,-3.2,57.2,62,52.5,8.2,2.1,46.2,-14.9,17.7,69.5,48.2,39.8,-26.8,-79.8,33.7,48.2,7.8,58.1,-62,-53.7,-6.1,-0.516,-1.9,0.257,-7.5,-0.6},
{-9.1,-3.5,-5,72.4,75.3,-10.9,8.2,-58.5,53.2,-39.2,7.7,62,62,54.9,9.1,0.3,50.2,-16.1,27.5,72.5,60.2,52.5,-27.8,-89.7,53.4,40.5,-5.6,62,-62,-55,-6.8,-0.628,-0.3,0.336,-8.3,-0.1},
{-9.7,-3.7,-4.9,72.4,77.1,-10.8,8,-59.6,68.3,-32.8,14.3,62,62,55,9.2,0,51.4,-16.5,30.8,72.5,63.5,56.6,-28,-92.2,68.6,33.2,-13.9,62,-61.8,-55,-6.9,-0.658,0,0.35,-8.5,-0},
{-9.1,-4,-5.1,72.5,79,-11.2,8,-62.1,76.1,-31.5,15.8,62,62,55,9.2,0,52.8,-17.3,33.8,72.5,65.9,60.1,-28,-94.3,76.2,31.4,-15.6,62,-61.6,-55,-6.9,-0.687,0,0.347,-8.5,-0},
{-9,-4.3,-4.5,72.4,78.9,-10.5,8,-62.2,70.4,-35.7,3.8,62,62,55,9,0,58.2,-23.6,26.6,72.4,53.5,54.4,-28,-90.7,71.2,34,-2.4,62,-61.3,-55,-6.8,-0.689,0,0.158,-8.3,-0},
{-7.9,-4.7,-3.6,72.4,79.5,-9.6,8,-64,46.3,-38.5,-29.1,62,62,55,8.9,0,62.3,-28.9,13.4,72.4,32.3,43.2,-28,-80.6,51.9,34.8,32.1,62,-60.3,-55,-6.7,-0.7,0,-0.155,-8.2,-0},
{-4.2,-5,-3.6,72.3,82,-9.8,8,-69.6,18.4,-30.3,-63.3,57.3,62,55,9.7,0,63.3,-30.5,5.7,72.3,19,36.4,-28,-72,30.5,25.9,66.1,56.1,-59.9,-55,-7.2,-0.725,0,-0.364,-8.9,-0},
{2.7,-5.2,-5.1,69.8,86.3,-11.6,8,-79.4,6.2,-15.1,-76.1,35.1,62,55,11.5,0,65,-31.7,3.2,67,15.2,35,-28,-69.8,20.6,13.3,78.2,30.8,-61.1,-55,-8.6,-0.77,0,-0.459,-10.5,-0},
{5,-5.2,-5.6,57.8,87.5,-12.2,8,-82.2,12.1,-20.4,-72.7,-8.5,40.8,43.5,12.4,0,65.2,-32,2.1,51.4,13.7,34.1,-28,-68.5,23,21,77,-13.6,-39.7,-42.7,-9.3,-0.782,0,-0.495,-11.4,-0},
{4.5,-5.1,-5.5,38.5,87.3,-12,8,-81.3,27.2,-45.4,-66.6,-48.4,7.3,18.1,12.7,0,64.8,-31.7,2.2,33.7,14.1,33.9,-28,-68.2,30.6,43.9,73.3,-50.3,-4.5,-15.5,-9.5,-0.774,0,-0.489,-11.6,-0},
{3.5,-5,-5.2,26.4,86.7,-11.7,8,-79.5,42,-53.1,-62.5,-62,5.7,0.5,13.1,0,64.2,-31.3,2.5,24,15,33.8,-28,-68,38.3,48.2,69.5,-62,-1.3,3.3,-9.8,-0.759,0,-0.476,-12,-0},
{3.1,-5,-5.1,22.4,86.3,-11.5,8,-78.6,50.3,-48.4,-62,-62,20.3,-5.1,13,0,63.9,-31.1,2.6,20.4,15.2,33.8,-28,-68,42.1,42.3,69,-62,-13.1,9.1,-9.7,-0.752,0,-0.469,-11.9,-0},
{2,-4.9,-4.8,19.3,85.3,-11.2,8,-77.1,54.4,-47.3,-62.2,-62,28.3,-8.1,12.4,0,63.6,-30.9,3,18.1,15.6,34,-28,-68.3,43.3,41,69.8,-62,-17.9,12,-9.3,-0.743,0,-0.452,-11.3,-0},
{1.2,-4.9,-4.7,17.6,84.5,-11,8,-75.9,56.9,-45.5,-60.8,-62,34,-10.1,11.9,0,63.3,-30.7,3.3,17.6,15.9,34.1,-28,-68.5,44,39.5,69,-62,-21.5,13.6,-8.9,-0.735,0,-0.439,-10.9,-0},
{1.8,-4.7,-5,25.6,82.6,-11.3,8.2,-74.8,49.5,-38.3,-54.1,-57.6,31.2,-12.5,11.6,0.4,62,-29.8,3.7,25.3,16.7,33.7,-27.8,-68.1,38,34.2,61.9,-57.3,-19.6,16.4,-8.7,-0.707,-0.3,-0.417,-10.6,-0.1},
{3.8,-3.7,-5.8,45.2,74.9,-12.3,9.1,-69.8,29.8,-25.1,-37.2,-40.9,20,-14.3,10.3,1.9,56.4,-26,4.8,43.9,18.9,31.3,-26.9,-65.3,23.1,24.1,42.7,-39.8,-13.6,19,-7.7,-0.593,-1.7,-0.332,-9.4,-0.6},
{4.9,-1.9,-6,62.6,63.4,-12.7,10.3,-60.6,13.8,-15,-16.2,-17.9,10,-11.2,8.5,4.1,47.3,-20.7,4.8,61.7,19.7,26.6,-25.7,-58.5,11.7,15.5,19.1,-16.5,-8.6,14.7,-6.4,-0.436,-3.6,-0.214,-7.8,-1.2},
{3.7,-0.1,-5,70.3,50.5,-11.9,11.5,-47.9,9.8,-10.4,-2.2,-4,4.9,-4.7,6.8,6.2,36.7,-15.7,3.6,70.3,17.6,20.9,-24.5,-47.8,9.6,10.7,3.4,-3.2,-5.2,5.9,-5.1,-0.282,-5.4,-0.098,-6.2,-1.9},
{0.7,1,-3.8,72.7,39.9,-10.5,12.3,-35.3,10.1,-8.5,3.6,-0.4,2,-0.8,5.5,7.6,27.8,-12.7,2.2,72.8,13.8,16.3,-23.7,-36.5,10.1,8.5,-3.2,-0.2,-2.2,1,-4.2,-0.174,-6.7,-0.017,-5.1,-2.3},
{-0.4,1.2,-3.4,74,37.2,-10.1,12.5,-31.8,10,-8,6,0,0,0,5.3,8,25.5,-12,1.8,74,12.5,15.2,-23.5,-33.4,10,8,-6,0,0,0,-4,-0.151,-7,0,-4.8,-2.4},
}},
["TK_2@TwinKatanas"] = { base = "TK_2", dur = 0.3772, set = {activeStart = 0.309, activeEnd = 0.645, waveAt = 0.41, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{-0.4,1.2,-3.4,45.7,37.2,-10.1,12.5,-31.8,34.5,29.9,35.6,14.8,-60.4,-35.3,5.3,8,25.5,-12,1.8,45.1,12.5,15.2,-23.5,-33.4,35.9,-24,-27.8,11.5,56.3,29.7,-4,-0.151,-7,0,-4.8,-2.4},
{5,0.8,-4.9,48.1,46.4,-12,12,-45,34.4,30.4,31.4,17.4,-61.4,-43.7,6.9,7,32.7,-13.6,3.6,47.6,19.3,19.3,-24,-45.4,34.2,-24.9,-25.1,14.8,58.8,39,-5.2,-0.234,-6.1,-0.016,-6.3,-2.1},
{12.4,-0.3,-7.9,52.1,63.1,-15.2,10.7,-66,36.3,20.4,27,19.3,-61.9,-51.8,10.7,4.7,45.7,-17.9,8.1,51.2,30.7,28.6,-25.3,-64.9,33.7,-16.9,-22,18.1,61.1,50,-8,-0.426,-4.1,-0.051,-9.8,-1.4},
{16.7,-1.9,-10.7,56.8,79.2,-17.8,9.2,-83.3,51.9,-8.8,24.5,9.2,-62,-55,14.9,2.1,58.2,-24.8,14.5,54.6,40.8,41,-26.8,-80.7,42.1,10.3,-15.9,10.3,62,54.9,-11.2,-0.64,-1.9,-0.091,-13.7,-0.6},
{18,-3.3,-12.3,58.8,90,-19.1,8.2,-93.3,83.2,-44.3,25.7,-12.7,-62,-55,17.9,0.3,67.1,-32.1,20.5,54.2,47.6,52.5,-27.8,-89.6,61.9,47.9,-6.5,-11.5,62,54.9,-13.4,-0.793,-0.3,-0.12,-16.4,-0.1},
{18.2,-3.7,-12.7,55.5,92.5,-19.5,8,-95.7,109,-65.6,27.9,-30.1,-62,-54.9,18.5,0,69.4,-34.3,22.5,48.8,49.4,56,-28,-91.8,79.8,74.3,1.4,-32.4,62,51.7,-13.9,-0.83,0,-0.125,-16.9,-0},
{18.6,-4.3,-13.6,47.3,94.8,-20.6,8,-98.3,122.4,-75.3,27.5,-43.3,-62,-49.9,18.5,0,71.8,-36.7,25.3,39.5,51.8,60.2,-28,-94.3,89.3,83.7,6.6,-47.9,62,41.5,-13.9,-0.869,0,-0.125,-16.9,-0},
{21.5,-2.5,-13.4,35.6,88.7,-20.1,8,-96.1,126.9,-82.3,25.8,-56.3,-62,-36.4,17.1,0,67.8,-33.4,17,28.8,41.5,49.9,-28,-86.8,92.3,85,9.1,-58.7,62,27.9,-12.8,-0.803,0,-0.183,-15.7,-0},
{25.8,1.3,-10.9,25.2,71.8,-17.2,8,-86.5,109.6,-58,16.2,-61.8,-43.2,-17.4,13.3,0,57,-27.4,4,22.2,19.2,32,-28,-64.1,82.8,58.8,9.8,-62,43.3,13.1,-9.9,-0.614,0,-0.324,-12.2,-0},
{24.1,2.8,-6.6,22.8,53.9,-12.6,8,-70.5,74.4,-2.2,2.3,-60.8,-4.3,-0.2,8.8,0,41.7,-22.3,-3.1,23.6,-3.5,17.8,-28,-33.3,63.7,4.3,6.8,-60.8,4.5,-1.5,-6.6,-0.387,0,-0.446,-8.1,-0},
{-0,-0,0,28.2,47.9,-9.9,8,-69.7,51.2,27.2,6.7,-57.8,18.5,6.6,3.2,0,-0,-0,0,29.7,2.7,24.2,-28,-54.5,49.7,-25.3,-6,-57.9,-18.3,-7.5,-2.4,-0.089,0,-0.528,-2.9,-0},
{-0,-0,0,34.3,44.9,-7.9,8,-71.3,46.3,26.3,23.6,-55.5,23,6.3,-1.5,0,-0,-0,0,35,6.9,30.3,-28,-70.8,45.8,-25.2,-23,-55.5,-23,-7,1.1,0.162,0,-0.577,1.4,-0},
{-0,-0,0,37.7,42.9,-7.4,8,-71.6,49,25.5,34.3,-54.9,26.1,5.7,-3.6,0,-0,-0,0,38.1,5.7,30.8,-28,-72.8,48.7,-24.8,-33.9,-54.7,-26.3,-6.3,2.7,0.266,0,-0.584,3.3,-0},
{-0,-0,0,39.6,42.1,-7.6,8,-72.1,54.6,27.6,38.7,-54.1,26,5.7,-4.5,0,-0,-0,0,39.8,3.5,29.7,-28,-70.4,54.5,-27.5,-38.3,-53.9,-26.9,-5.9,3.4,0.302,0,-0.569,4.1,-0},
{-0,-0,0,40.2,41.3,-8.1,8,-72.8,60.1,22.6,42.6,-53.1,10,10,-5.4,0,-0,-0,0,40.5,0.3,27.8,-28,-66.3,60.3,-23.9,-42.2,-52.8,-12.5,-9.4,4,0.335,0,-0.543,4.9,-0},
{-0,-0,0,40.4,40.6,-8.4,8,-73.7,68.7,15.5,46.9,-53.3,-14.3,17.9,-6.2,-0,-0,-0,0,41,-2.3,26.5,-28,-63.3,69.6,-18.9,-45.9,-52.9,8.9,-15.9,4.7,0.369,0,-0.524,5.7,0},
{-0,-0,0,38.9,48.9,-10.7,7.8,-78.5,79.8,20.3,51.3,-56.2,-29.5,25.4,-0.9,-0.3,-0,-0,0,39.5,1.2,26.8,-28.2,-61.2,81.3,-24.3,-49.9,-55.8,23.5,-22.9,0.7,0.067,0.2,-0.498,0.8,0.1},
{-0,-0,0,43.1,60,-14,7.8,-83.4,83.8,28.5,51.7,-49.4,-27,36.6,6.6,-0.4,-0,-0,0,43.3,6.6,27.1,-28.2,-57.8,84.9,-30.4,-50.8,-48.9,24.6,-35.4,-5,-0.349,0.3,-0.45,-6.1,0.1},
{27.8,1.9,-10,57.7,66.4,-16.4,8.1,-84.9,67.9,29.9,45,-29.3,-10.4,45.2,10.9,0.2,54.6,-26.2,1.7,57.6,12.3,28.2,-27.9,-57.9,68.2,-29.7,-43.9,-28.9,9.8,-45.2,-8.2,-0.577,-0.1,-0.389,-10,-0},
{25.4,1.3,-10.8,68.2,68,-17.7,9,-83.5,37.9,21.3,37.5,-13,-7.7,38.1,11.2,1.8,54.9,-25.7,5,67.6,20,31.2,-27,-64.1,37.2,-20.6,-36.2,-14,7.1,-38.4,-8.4,-0.571,-1.5,-0.299,-10.3,-0.5},
{19.3,0.9,-8.9,71.4,61.8,-16.3,10.3,-72.3,18.6,6.9,25.4,-2.8,-9.9,19.9,9.7,4,48.1,-21.1,5.7,70.9,22.5,28,-25.7,-60.8,17.2,-6.6,-25,-4.8,10,-20.6,-7.3,-0.453,-3.5,-0.188,-8.9,-1.2},
{10.9,1,-6.2,72.8,51.2,-13.6,11.5,-55.1,13.1,-3.7,12.9,1.6,-4.4,5.8,7.5,6.1,37.8,-16,4.2,72.6,19.7,21.9,-24.5,-50.2,12.2,3.5,-13.2,0.4,4.9,-6.4,-5.6,-0.299,-5.4,-0.084,-6.8,-1.9},
{2.1,1.2,-4,73.1,40.3,-10.9,12.3,-37.1,10.8,-7.6,8,0.6,-1.6,0.9,5.7,7.6,28.1,-12.7,2.3,73,14.3,16.5,-23.7,-37.2,10.7,7.5,-8.2,0.4,2,-1,-4.3,-0.178,-6.7,-0.014,-5.2,-2.3},
{-0.4,1.2,-3.4,74,37.2,-10.1,12.5,-31.8,10,-8,6,0,0,0,5.3,8,25.5,-12,1.8,74,12.5,15.2,-23.5,-33.4,10,8,-6,0,0,0,-4,-0.151,-7,0,-4.8,-2.4},
}},
["TK_3@TwinKatanas"] = { base = "TK_3", dur = 0.5084, set = {activeStart = 0.276, waveAt = 0.394, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{-0.4,1.2,-3.4,48.8,37.2,-10.1,12.5,-31.8,21.4,-21.7,1.3,12.9,24.2,12.6,5.3,8,25.5,-12,1.8,45.1,12.5,15.2,-23.5,-33.4,35.2,-32,-33.2,15.5,59.8,37.3,-4,0,-0.151,-7,0,-4.8,-2.4},
{-1.2,0.4,-2.7,52.3,44.4,-7.1,7.9,-38,25.5,-20.2,-2,18.8,31.7,19.7,6.2,1.7,33.2,-14.1,2.8,49,15.5,19.4,-28.1,-42.3,34.4,-31.6,-43.9,21.4,61.4,43.4,-4.7,0,-0.226,0.1,0,-5.7,-2.1},
{-7.2,0.6,2.8,59,57.2,4.6,-2.3,-43.8,33.9,-20.3,-8.8,34.9,46.3,35.2,8.4,-12.4,47.1,-19.2,3.7,54.7,18.3,28.4,-38.3,-54.8,35.9,-32.1,-61.8,36.1,62,51.4,-6.3,0,-0.394,15.9,0,-7.7,-1.3},
{-18.3,5.4,12,67,70,21.3,-13,-41.5,46.2,-19.2,-16,54.2,58.5,50,10.6,-27.1,59.1,-18.6,-8.4,58.7,9.4,23.4,-40.1,-61.2,41.2,-28,-73.1,47.3,62,55,-8,0,-0.57,32.4,0,-9.7,-0.5},
{-26.9,10.5,17.7,71.4,77.9,31.8,-19,-36.9,56.3,-14.5,-20.7,61.9,62,55,11.8,-35.3,65.8,-15.6,-16.3,63.4,1.9,16.5,-40.1,-62.6,49.9,-25.8,-75,53.1,62,55,-8.9,0,-0.667,41.5,0,-10.9,-0},
{-27.7,11.5,18.7,72.1,79.4,33.5,-19.8,-36.9,62,-11.2,-23,62,62,55,11.9,-36.4,66.8,-14.9,-17.3,69.9,1,15.4,-40.1,-62.9,60.6,-31.1,-75,59.2,62,55,-8.9,0,-0.68,42.8,0,-10.9,-0},
{-29.1,13.5,20.5,72.1,82.4,36.9,-21.4,-37.3,64.8,-10.7,-24.1,62,62,55,11.9,-38.4,68.6,-13.7,-19,72.7,-0.6,13.6,-40.1,-63.5,70.3,-35,-75,62,62,55,-8.9,0,-0.703,45.2,0,-10.9,-0},
{-27.8,13.4,20.2,72.1,82.6,36.2,-20.7,-39.3,65,-10.1,-22.2,62,62,55,11.7,-37.6,68.5,-14.5,-18.2,72.5,0.4,14.8,-40.1,-64.4,75.1,-35,-75,62,62,55,-8.4,0,-0.706,42.1,0,-11.2,-0},
{-12.2,5.6,10.7,72.3,76.8,17.7,-9.2,-55.6,64.2,-8.8,-18,62,62,55,10.4,-22.6,63.3,-24.3,-1,62.3,18.4,34.5,-40.1,-70.8,70.5,-35,-66.3,33.5,40.2,41.8,-3.3,0,-0.663,0.7,0,-14,-0},
{3.6,-0.7,-3.5,72.5,72.1,-6.8,4.5,-69.1,64.5,-8,-17.5,62,62,55,8.5,-4.6,56.7,-25.1,12.8,42,33.4,42,-31.5,-75.5,63.1,-35,-50.4,-25.9,-7.3,11.4,0,0,-0.593,-58.2,0,-14.2,-0},
{15,-2.2,-9.5,72.7,71.4,-16.8,9.9,-79.4,65.3,-8,-21.1,62,61.9,55,7.2,2.5,-0,-0,0,30.9,41.7,42.4,-26.1,-84.6,62.9,-35,-47,-59.4,-37.2,-9.3,0,0,-0.51,-106.6,0,-12.1,-0},
{-0,-0,0,72.8,72.6,-15.8,9.6,-95.3,65.2,-8.1,-24.1,62,61.9,55,6.2,2.1,-0,-0,0,28.5,57.7,57.3,-26.4,-105.2,64.9,-35,-54,-62,-41.7,-11.8,0,0,-0.4,-153.1,0,-10.3,-0},
{-0,-0,0,72.9,71.4,-10.7,8.1,-103.6,64.8,-8.3,-24.7,62,61.8,55,5.4,0.1,-0,-0,0,26.8,68.3,71.8,-27.9,-117.2,64.6,-35,-57.7,-62,-41.8,-10.1,0,0,-0.313,160.8,0,-9,-0},
{-0,-0,0,72.9,69.9,-10.8,8,-97.2,64.4,-7.9,-24.3,62,61.8,55,5.4,0,-0,-0,0,26.3,61.6,62.6,-28,-109.6,63.9,-35,-58.8,-62,-43.2,-8.9,0,0,-0.306,113.8,0,-9,-0},
{-0,-0,0,72.9,65.9,-11.2,8,-78,63,-6.1,-23.9,62,60,55,5.9,0,-0,-0,0,25.9,42.4,42.5,-28,-86.5,63.4,-35,-59.6,-62,-48.7,-8.3,0,0,-0.354,65.7,0,-9.9,-0},
{2.6,-0.2,-4.7,72.8,56.5,-9.9,8,-54.3,57.6,-4.5,-24.4,62,55.6,55,5.5,0,43.7,-18.6,6.8,27.8,23.2,28.6,-28,-59.1,62.9,-35,-55.3,-60.2,-55.9,-10.3,-1.6,0,-0.371,27.9,0,-7.5,-0},
{-7.2,0.6,-3.2,72.4,42.6,-7.9,8,-33.9,44.1,-10.7,-28.9,61.9,54.3,55,1.2,0,34.2,-17,2.7,34.5,10,21.5,-28,-41.8,67,-35,-36.4,-53.9,-60.6,-13.8,-0.7,0.003,-0.256,8.9,0.018,-1.2,-0},
{-20.2,1.2,-1.3,72.2,21.1,-4.9,8,-3.6,29.7,-28.7,-39.3,61.3,58.5,55,-4,0,13.9,-14.3,-2.1,41.1,-14.9,8.9,-28,-3.6,81.9,-35,-4.4,-49.1,-62,-10.7,2.8,0.001,-0.108,2.5,0.03,3.8,-0},
{-10.6,1.2,-2,72.1,29.4,-6.2,8,-20,23.3,-44.2,-48.1,56.3,61.6,55,-2.2,0,23.3,-15.6,-1.1,42.3,-6.7,13.2,-28,-19,101.6,-35,24.3,-52.5,-62,-1.6,1.6,0.001,-0.158,-1.4,-0.038,2,-0},
{11.5,0.8,-5.7,71.8,56.2,-11.2,8,-62.2,18.8,-45.4,-47.9,44.6,61.9,55,6.1,0,44,-20.7,2.8,40.5,12.7,24.7,-28,-50.6,114,-35,39.5,-59.1,-62,5.3,-4.5,0.004,-0.389,-1.4,-0.176,-5.8,-0},
{32.1,0.5,-14.5,72.2,84.1,-21.1,8,-99.6,22.2,-14.7,-51,25.7,61.9,55,20.1,0,65.8,-32.1,6.3,37.1,27.4,38.4,-28,-74.7,111.5,-35,40.7,-61.7,-62,-16.1,-15,0,-0.776,-0,-0.398,-18.4,-0},
{35.1,0.3,-16.9,70.8,88.5,-23.7,8,-105.1,17.5,15.6,-47.9,4,62,55,22.5,0,69.1,-34.5,6.7,35.3,29.2,40.8,-28,-77.8,77.1,-35,31.5,-52.9,-62,-34.6,-16.8,-0,-0.846,0,-0.433,-20.6,-0},
{34.4,0.1,-16.9,48.7,89,-23.7,8,-105,9.1,-12.5,-29.4,-41.4,17,39.4,22.4,0,69.4,-34.6,7.3,23,30.1,41.5,-28,-78.7,58.2,-0.8,11.5,-62,-16.4,-20,-16.8,-0,-0.849,0,-0.421,-20.5,-0},
{33.6,-0,-16.4,47.9,88.5,-23.1,8,-103.9,15.1,-15.1,-22.6,-49.2,13.6,30.7,21.9,0,68.9,-34.2,7.5,23.4,30.4,41.4,-28,-78.6,56,0.9,7.9,-62,-12.3,-15.2,-16.5,-0,-0.837,0,-0.408,-20.1,-0},
{32.9,0,-15.8,47.4,87.6,-22.5,8,-102.7,19.1,-14.3,-16,-53.6,11.2,22.9,21.6,0,68.1,-33.7,7.5,27.4,30.1,40.9,-28,-77.9,49.1,1,5.4,-60.1,-9.7,-11.5,-16.2,-0,-0.822,0,-0.4,-19.8,-0},
{31.9,0.1,-15,49.2,85.3,-21.7,8.2,-100.1,16.1,-9.6,-8.5,-48.7,7.7,14.3,20.7,0.3,66.4,-32.3,7.4,38.1,29.8,39.6,-27.8,-76.6,31.8,1.3,3.3,-51.1,-7.4,-8,-15.5,-0,-0.785,-0.3,-0.384,-19,-0.1},
{28.3,0.3,-12.8,54.6,78.8,-19.8,8.9,-91.9,8.2,-5.7,-1.3,-33.8,3.7,6.7,18.1,1.5,60.9,-28.3,7.4,51.4,29.2,36,-27.1,-72.9,12.5,3.2,0.8,-34.3,-4.8,-4.1,-13.6,-0,-0.677,-1.4,-0.322,-16.6,-0.5},
{22.6,0.4,-10.1,61.6,69.4,-17.4,9.9,-79.5,4.7,-5.5,3,-17.7,1.3,2.5,14.5,3.3,52.7,-23,6.7,61.3,27.3,30.6,-26.1,-66.2,5,5.5,-1.7,-17.6,-2.6,-1.1,-10.9,-0,-0.53,-2.9,-0.234,-13.3,-1},
{15.4,0.7,-7.4,67.9,58.4,-14.8,10.9,-64.2,6.9,-6.9,4.9,-6.7,0.4,0.9,10.8,5.2,43.1,-18,5.1,67.8,23.4,24.6,-25.1,-56.3,6.9,7.2,-3.6,-6.6,-1.5,-0.1,-8.1,-0,-0.375,-4.5,-0.14,-9.9,-1.6},
{7.4,1,-5.1,71.5,47.2,-12.3,11.9,-47.7,9.4,-7.8,5.8,-1.5,0.1,0.3,7.5,6.8,33.5,-14.3,3.3,71.5,18,19.2,-24.1,-44.6,9.4,7.9,-4.8,-1.5,-0.9,0.1,-5.6,-0,-0.242,-6,-0.058,-6.9,-2.1},
{0.7,1.2,-3.7,72.9,38.6,-10.4,12.4,-34.1,10.1,-8.1,6,-0.1,0,0.1,5.6,7.8,26.6,-12.3,2,72.9,13.3,15.7,-23.6,-35,10.1,8,-5.4,-0.1,-0.5,0,-4.2,-0,-0.162,-6.8,-0.007,-5.1,-2.4},
{-0.4,1.2,-3.4,74,37.2,-10.1,12.5,-31.8,10,-8,6,0,0,0,5.3,8,25.5,-12,1.8,74,12.5,15.2,-23.5,-33.4,10,8,-6,0,0,0,-4,0,-0.151,-7,0,-4.8,-2.4},
}},
["GROUND_SLAM@TwinKatanas"] = { base = "GROUND_SLAM", dur = 0.7872, set = {activeStart = 0.463, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{-0.4,1.2,-3.4,51.2,37.2,-10.1,12.5,-31.8,-19.4,-42.4,-53.9,48,62,38,5.3,8,25.5,-12,1.8,46.2,12.5,15.2,-23.5,-33.4,30.6,-35,-47.4,29.4,62,41.7,-4,-0.151,-7,0,-4.8,-2.4},
{1.6,1,-4.1,51.8,41.7,-11,12.2,-37.7,-18.6,-42.3,-53.9,47.8,62,40.6,5.9,7.5,29,-12.5,2.9,46.2,16.6,17.3,-23.8,-40,30,-35,-48.1,28.6,62,43.5,-4.4,-0.19,-6.5,0.008,-5.4,-2.3},
{4.8,0.2,-5.6,53.2,51.6,-12.7,11.5,-49.4,-16.7,-41.8,-53.5,47.3,62,46.2,7.6,6.2,36.2,-13.9,5.5,46.5,25.2,22.4,-24.5,-53.4,28.8,-35,-49.7,26.7,62,47.2,-5.7,-0.288,-5.4,0.027,-7,-1.9},
{6.7,-1,-7.2,55.3,63.2,-14.3,10.6,-61.1,-13,-39.2,-51.6,44.9,62,52.5,9.8,4.5,44.2,-16.1,9.8,47.4,35.1,29.8,-25.4,-67.5,26.5,-35,-52.6,23.3,62,51.8,-7.4,-0.42,-4,0.054,-9,-1.4},
{6.9,-2.4,-8.3,56.5,74.3,-15.2,9.6,-70.7,-7,-34.3,-44.3,32.9,58.5,55,12.2,2.8,51.6,-19.2,16,46.4,45.1,39.4,-26.4,-80,30.1,-35,-45.1,5.7,39.3,45.5,-9.1,-0.56,-2.4,0.082,-11.2,-0.8},
{5.8,-3.7,-8.6,54.8,83.4,-15.4,8.7,-77.3,0.2,-31.7,-31.7,9.4,48.1,53.6,14.2,1.2,58,-23.2,24,42.6,54.6,50.9,-27.3,-89.6,42,-32.6,-25.8,-26.6,-4,25.8,-10.7,-0.683,-1.1,0.106,-13.1,-0.4},
{4.6,-4.4,-8.6,52.1,89,-15.3,8.1,-80.9,7.3,-30.9,-21.3,-12.2,36.3,49.3,15.6,0.2,62.7,-27.1,31.9,40.1,62.2,61.5,-27.9,-95.3,50.9,-26.5,-15.3,-46.2,-20.9,10.9,-11.7,-0.762,-0.2,0.122,-14.3,-0.1},
{4.5,-4.5,-8.5,50.8,89.9,-15.2,8,-81.5,15.2,-28,-14.7,-25.5,29.1,43.2,15.7,0,63.7,-28,33.6,39.5,63.7,63.9,-28,-96.3,53.7,-21,-13.7,-50.6,-15.4,4.7,-11.8,-0.772,0,0.124,-14.4,-0},
{5.9,-4.2,-8.4,49.2,87.7,-14.9,8,-81.7,26,-20.4,-7.6,-35.5,24.5,35,14.5,0,61.7,-26,29.6,39.2,59.6,58.7,-28,-94,55.1,-17.9,-11.7,-52.4,-12.2,-0,-10.9,-0.712,0,0.113,-13.3,-0},
{-0,-0,0,46.3,83.3,-14.5,8,-81.7,38.6,-8.2,0.4,-43.8,19.2,24.8,12.2,0,58.5,-23,23.6,39.2,52.7,50.9,-28,-89.5,55.6,-16.3,-10.1,-52.7,-9.7,-4.2,-9.2,-0.594,0,0.092,-11.2,-0},
{-0,-0,0,44,77.1,-13.7,8,-81.3,48.3,3.8,6.1,-47.4,12.9,17.7,9.1,0,-0,-0,0,40,44.4,42.6,-28,-82.9,56.2,-17,-9.5,-51,-6.7,-7.6,-6.8,-0.435,0,0.064,-8.3,-0},
{-0,-0,0,44.6,69.6,-12.7,8,-80.1,54.3,13.1,8.2,-43.3,5.6,15.1,5.4,0,-0,-0,0,42.7,35.4,34.9,-28,-74.6,58,-20,-9.2,-44.8,-2.2,-9.9,-4.1,-0.249,0,0.031,-5,-0},
{-0,-0,0,48.5,61.3,-11.6,8,-78.1,59.3,20.6,8.1,-31.1,-3.1,12.1,1.5,0,-0,-0,0,47.6,25.8,27.9,-28,-64.5,61.1,-24.2,-8,-31.7,4.7,-9.2,-1.1,-0.05,0,-0.004,-1.4,-0},
{-0,-0,0,53.1,52.8,-10.3,8,-75.3,64.4,25.9,5.7,-15.3,-11.8,5.7,-2.4,0,-0,-0,0,52.7,15.7,21.6,-28,-52.7,65.3,-27.8,-5.2,-15.5,12.4,-4,1.8,0.146,0,-0.039,2.2,-0},
{-0,-0,0,55.8,44.8,-9.1,8,-71.9,69.3,29.9,3.6,-3.6,-24.9,-2.5,-5.9,0,-0,-0,0,55.6,5,15.7,-28,-39,69.8,-30.7,-3,-3.7,25.2,3.4,4.5,0.326,0,-0.071,5.5,-0},
{-0,-0,0,56.3,38,-8.1,8,-68.6,73.3,33.5,3.8,2,-44.6,-9.2,-8.9,0,-0,-0,0,56.3,-6.9,9.9,-28,-22.1,73.7,-33.7,-3.1,2.1,45,9.7,6.7,0.475,0,-0.098,8.1,-0},
{-0,-0,0,56,33.1,-7.4,8,-65.9,76.5,35,3.8,4.5,-58.7,-13.6,-11,0,-0,-0,0,56,-18.9,4.3,-28,-3.6,76.9,-35,-3,4.7,58.8,14.1,8.2,0.579,0,-0.117,10,-0},
{-0,-0,0,55.7,30.9,-7.1,8,-64.6,78.7,35,2.7,5.5,-62,-15.9,-11.9,0,-0,-0,0,55.7,-19.5,4.2,-28,-3.6,79.1,-35,-1.9,5.7,62,16.5,8.9,0.625,0,-0.125,10.9,-0},
{-0,-0,0,55.5,29.6,-6.9,8,-62.3,80.3,35,1.8,5.8,-62,-17,-11.9,0,-0,-0,0,55.5,-19.4,4.1,-28,-3.6,80.7,-35,-0.9,6,62,17.7,8.9,0.647,0,-0.125,10.9,-0},
{-0,-0,0,54.9,28.8,-6.6,8,-60.3,83.5,35,-0,5.4,-62,-18.8,-11.8,0,-0,-0,0,54.9,-19.2,4.1,-28,-3.6,83.9,-35,1.1,5.6,62,19.6,8.8,0.661,0,-0.126,10.8,-0},
{-0,-0,0,53.7,31.1,-6.6,8,-57.9,90.4,35,-3.6,1.7,-62,-23.3,-9.6,0,-0,-0,0,53.5,-18.4,4.2,-28,-3.6,90.9,-33.4,4.4,1.3,62,23.1,7.2,0.609,0,-0.145,8.8,-0},
{-0,-0,0,49.6,35.4,-6.6,8,-54.2,101,26.1,-1.1,-12.2,-62,-21.5,-5.6,0,-0,-0,0,48.6,-16.9,4.5,-28,-3.6,102.2,-21.1,0.3,-14.7,62,17.7,4.2,0.502,0,-0.179,5.2,-0},
{-0,-0,0,40.9,41.1,-6.8,8,-51.6,113.9,1.3,19.1,-36.6,-62,-3,-0.7,0,-0,-0,0,38.7,-15.1,4.9,-28,-3.6,116.5,4.3,-22.1,-40.1,62,-2.9,0.5,0.353,0,-0.223,0.6,-0},
{-0,-0,0,30.4,48.5,-7.7,8,-54.3,127.3,-23.9,49.4,-56.2,-62,16.3,4.2,0,-0,-0,0,28,-13.6,5.5,-28,-3.6,129.7,26.8,-52,-57.7,62,-19.6,-3.2,0.174,0,-0.266,-3.9,-0},
{-0,-0,0,22.2,57.1,-9.4,8,-63.3,135.3,-38.2,69.6,-62,-62,23.1,8.4,0,-0,-0,0,20.6,-13,6.3,-28,-3.6,136.6,38.9,-70.3,-62,62,-23.8,-6.3,-0.016,0,-0.302,-7.7,-0},
{-0,-0,0,17.9,66.1,-11.9,8,-75.3,135,-49.8,75,-62,-62,24.5,12.2,0,-0,-0,0,17,7.5,17.7,-28,-39,135.4,49.9,-74.2,-62,62,-24.6,-9.2,-0.223,0,-0.336,-11.2,-0},
{-0,-0,0,16,76.8,-16.2,8,-89.9,131.6,-63.4,75,-62,-62,24.3,17,0,55.1,-24.4,2.9,14.9,20.2,28.1,-28,-61,130.5,63.1,-71.8,-62,62,-24.4,-12.8,-0.495,0,-0.378,-15.6,-0},
{35.5,0.2,-17.5,11.9,90.4,-24.3,8,-106.2,120.9,-85,61.5,-62,-62,18.4,23.8,0,70,-35.1,7,10.4,30.6,41.6,-28,-78.8,112,85,-51,-62,62,-19,-17.8,-0.864,0,-0.437,-21.8,-0},
{35.5,-0,-17.8,10.6,91.1,-24.7,8,-106.9,113.5,-85,50.2,-62,-61.8,6.3,23.9,0,70.5,-35.5,7.3,10,31.1,42.3,-28,-79.6,104.6,85,-40.7,-62,62,-6.7,-17.9,-0.874,0,-0.436,-21.9,-0},
{35.4,-0.3,-18.2,10.2,92,-25,8,-107.6,105.4,-85,40.9,-62,-39.5,5.6,24,0,71.2,-36,7.9,10,32,43.3,-28,-80.7,96.8,85,-32.2,-62,40.6,-6.1,-18,-0.886,0,-0.431,-22,-0},
{34.9,-0.3,-18,10.1,91.8,-24.8,8,-107.2,100.8,-85,35.2,-62,-20.4,4.3,23.8,0,71,-35.9,8.1,10,32.2,43.4,-28,-80.8,92.5,85,-27,-62,21.6,-4.8,-17.9,-0.882,0,-0.424,-21.8,-0},
{34.3,-0.3,-17.4,10.1,91,-24.2,8,-106.1,96.5,-85,30.6,-62,-4.9,2.9,23.3,0,70.4,-35.4,8.1,10.1,32,43,-28,-80.3,88.6,85,-22.8,-62,6.1,-3.5,-17.5,-0.867,0,-0.415,-21.4,-0},
{33.5,-0.2,-16.7,10.1,89.7,-23.4,8,-104.5,92.1,-84.9,26.4,-62,7.5,1.6,22.7,0,69.4,-34.7,8,10,31.6,42.2,-28,-79.5,84.7,85,-19,-62,-6.4,-2.1,-17.1,-0.847,0,-0.406,-20.8,-0},
{32.7,-0.1,-15.9,10.1,88.4,-22.6,8,-103,86.4,-82.1,21.3,-62,18.5,0.1,22.1,0,68.4,-33.9,7.8,10,31.1,41.4,-28,-78.5,80,81.9,-14.7,-62,-17.5,-0.6,-16.6,-0.827,0,-0.397,-20.3,-0},
{32,-0.1,-15.4,10,87.4,-22,8,-101.6,77.8,-71.6,13.6,-62,27.5,-1,21.6,0,67.6,-33.3,7.7,10,30.7,40.8,-28,-77.8,73.2,69.9,-8.6,-62,-26.5,0.3,-16.2,-0.81,0,-0.388,-19.8,-0},
{31.5,-0,-15,10.6,86.7,-21.6,8,-100.7,67.4,-53.8,4.5,-62,32.2,0.4,21.2,0,67,-32.9,7.7,10.8,30.5,40.4,-28,-77.3,64.7,50.4,-1.2,-62,-31.4,-1.6,-15.9,-0.798,0,-0.381,-19.5,-0},
{31.2,-0.1,-14.8,13,86.3,-21.4,8,-100.2,59.8,-36.7,-2,-62,31,4.2,21,0,66.8,-32.7,7.7,13.6,30.4,40.3,-28,-77.2,58.6,32.7,3.6,-62,-31.3,-5.5,-15.8,-0.792,0,-0.377,-19.3,-0},
{31.1,-0.1,-14.8,18.9,86.4,-21.4,8,-100.2,53.1,-24.7,-4.5,-61.5,25.3,7.1,21,0,66.8,-32.7,7.8,19.8,30.5,40.4,-28,-77.3,52.6,20.8,5.1,-61.4,-26.6,-7.9,-15.7,-0.792,0,-0.375,-19.2,-0},
{30.6,-0.1,-14.5,29.2,85.5,-21.2,8.1,-99.1,42,-15.5,-4.6,-58.3,17.3,7.8,20.6,0.2,66.1,-32.1,7.9,29.9,30.7,40,-27.9,-77,41.7,12.3,5,-58.1,-19.3,-7.8,-15.5,-0.778,-0.2,-0.365,-18.9,-0.1},
{29.2,-0,-13.6,41.5,82.8,-20.5,8.4,-95.8,26.1,-8.7,-3.1,-49,9.6,6.8,19.5,0.8,63.9,-30.4,8.1,41.8,30.7,38.6,-27.6,-75.8,25.9,6.8,3.7,-48.6,-11.9,-6.2,-14.6,-0.734,-0.7,-0.338,-17.9,-0.2},
{26.9,0.1,-12.4,52.1,78.6,-19.4,8.9,-90.6,11.7,-5.5,-0.4,-35.1,4.2,4.8,17.8,1.7,60.3,-27.8,8,52.2,30.3,36.2,-27.1,-73.3,11.5,5.1,1.6,-34.7,-6.3,-3.6,-13.4,-0.665,-1.4,-0.297,-16.4,-0.5},
{23.9,0.2,-10.9,59.2,73.2,-18.1,9.5,-83.6,5.1,-5.5,2.1,-22.4,1.8,2.8,15.8,2.7,55.7,-24.7,7.6,59.1,29.3,33,-26.5,-69.6,4.9,5.8,-0.5,-22.1,-3.5,-1.4,-11.8,-0.581,-2.4,-0.248,-14.5,-0.8},
{20.2,0.4,-9.3,64,66.8,-16.7,10.2,-75.3,5.2,-6.3,3.7,-12.8,0.9,1.5,13.5,3.8,50.2,-21.4,6.7,63.9,27.4,29.3,-25.8,-64.5,4.9,6.8,-2.1,-12.7,-2.3,-0.2,-10.1,-0.487,-3.4,-0.194,-12.4,-1.2},
{15.8,0.5,-7.7,68.2,60,-15.2,10.8,-65.9,7.3,-7.1,4.8,-6.1,0.5,0.8,11.2,5,44.2,-18.4,5.5,68.1,24.7,25.5,-25.2,-58.2,7.1,7.4,-3.4,-6.1,-1.6,0.2,-8.4,-0.393,-4.4,-0.139,-10.2,-1.5},
{11.1,0.8,-6.2,70.9,52.9,-13.6,11.5,-55.8,9,-7.7,5.5,-2.3,0.2,0.3,9,6.1,38.2,-15.9,4.3,70.9,21.3,21.9,-24.5,-51,8.9,7.9,-4.3,-2.3,-1.2,0.2,-6.8,-0.305,-5.3,-0.088,-8.3,-1.8},
{6.3,1,-4.9,72.2,46.1,-12.1,12,-45.7,9.9,-8,5.8,-0.6,0.1,0.2,7.2,7,32.5,-13.9,3.1,72.1,17.7,18.7,-24,-43.6,9.9,8,-4.9,-0.6,-0.9,0.1,-5.4,-0.23,-6.1,-0.046,-6.6,-2.1},
{2.1,1.1,-3.9,72.6,40.4,-10.8,12.3,-36.9,10.2,-8.1,5.9,-0,0.1,0.1,5.9,7.6,28,-12.6,2.3,72.6,14.4,16.4,-23.7,-37.1,10.3,8.1,-5.4,-0,-0.5,0,-4.4,-0.177,-6.7,-0.015,-5.4,-2.3},
{-0.3,1.2,-3.5,73.1,37.3,-10.1,12.5,-32,10.1,-8.1,6,0.1,0,0,5.3,7.9,25.6,-12.1,1.9,73.1,12.6,15.2,-23.5,-33.5,10.2,8.1,-5.8,0.1,-0.1,0,-4,-0.152,-6.9,-0.001,-4.9,-2.4},
{-0.4,1.2,-3.4,74,37.2,-10.1,12.5,-31.8,10,-8,6,0,0,0,5.3,8,25.5,-12,1.8,74,12.5,15.2,-23.5,-33.4,10,8,-6,0,0,0,-4,-0.151,-7,0,-4.8,-2.4},
}},
["AIR_DIVE@TwinKatanas"] = { base = "AIR_DIVE", dur = 0.5576, set = {}, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{-0,-0,0,50.5,79.6,-9.3,8,-97.7,132.1,13.6,3.5,-20.7,7.9,4.6,9.2,0,-0,-0,0,50.6,63.2,71.8,-28,-116.5,132,-13.4,-3.3,-20.6,-7.4,-4.5,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,50.5,79.6,-9.3,8,-97.7,132.1,13.6,3.5,-20.7,7.9,4.6,9.2,0,-0,-0,0,50.6,63.2,71.8,-28,-116.5,132,-13.4,-3.3,-20.6,-7.4,-4.5,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,50.5,79.6,-9.3,8,-97.7,132.1,13.6,3.5,-20.7,7.9,4.6,9.2,0,-0,-0,0,50.6,63.2,71.8,-28,-116.5,132,-13.4,-3.3,-20.6,-7.4,-4.5,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,50.5,79.6,-9.3,8,-97.7,132.1,13.6,3.5,-20.7,7.9,4.6,9.2,0,-0,-0,0,50.6,63.2,71.8,-28,-116.5,132,-13.4,-3.3,-20.6,-7.4,-4.5,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,50.5,79.6,-9.3,8,-97.7,132.1,13.6,3.5,-20.7,7.9,4.6,9.2,0,-0,-0,0,50.6,63.2,71.8,-28,-116.5,132,-13.4,-3.3,-20.6,-7.4,-4.5,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,50.5,79.6,-9.3,8,-97.7,132.1,13.6,3.5,-20.7,7.9,4.6,9.2,0,-0,-0,0,50.6,63.2,71.8,-28,-116.5,132,-13.4,-3.3,-20.6,-7.4,-4.5,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,50.5,79.6,-9.3,8,-97.7,132.1,13.3,3.4,-20.5,8.7,4.6,9.2,0,-0,-0,0,50.6,63.2,71.8,-28,-116.5,132,-13.1,-3.3,-20.5,-8.1,-4.6,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,50.6,79.6,-9.3,8,-97.7,132.1,14.6,3.6,-20.3,5.7,4.4,9.2,0,-0,-0,0,50.6,63.2,71.8,-28,-116.5,132.1,-14.4,-3.5,-20.3,-3.9,-4.3,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,50.1,79.6,-9.3,8,-97.7,132.1,19.6,4.9,-20.4,-11.4,3.4,9.2,0,-0,-0,0,50.1,63.2,71.8,-28,-116.5,132.2,-19.6,-4.8,-20.4,15.6,-3.2,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,48.9,79.6,-9.3,8,-97.7,132.3,25.5,6.6,-20.9,-38.5,2.1,9.2,0,-0,-0,0,48.9,63.2,71.8,-28,-116.5,132.5,-25.5,-6.1,-20.8,42.7,-1.7,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,47.8,79.6,-9.3,8,-97.7,132.7,28.2,7.4,-21.2,-57.1,1.4,9.2,0,-0,-0,0,47.9,63.2,71.8,-28,-116.5,132.9,-28.3,-6.6,-21,58.6,-0.7,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,47.4,79.6,-9.3,8,-97.7,132.9,28.6,7.5,-21.2,-62,1.2,9.2,0,-0,-0,0,47.6,63.2,71.8,-28,-116.5,133,-28.8,-6.6,-21,62,-0.4,-6.9,0.108,0,0,-8.5,-0},
{-0,-0,0,46.9,79.1,-9.2,8,-95.7,132.2,27.4,7.8,-21.8,-62,0.7,9.3,0,-0,-0,0,47.1,62.3,68.6,-28,-114.5,132.4,-27.5,-6.7,-21.5,62,0.2,-6.9,0.117,0,0.006,-8.5,-0},
{-0,-0,0,44.7,76.6,-8.9,8,-87.6,129.1,22.4,12.2,-25.4,-62,1.5,9.4,0,-0,-0,0,44.9,57.1,55.4,-28,-106.6,129.4,-22.6,-10.5,-25,62,-0.1,-7.1,0.141,0,0.027,-8.6,-0},
{-0,-0,0,39.6,72.8,-8.5,8,-76.3,128.2,9.5,28.2,-38.2,-62,9.3,9.9,0,-0,-0,0,40,51.2,44,-28,-95,128.4,-10.2,-25.8,-37.7,62,-7.5,-7.5,0.154,0,0.046,-9.1,-0},
{-0,-0,0,31.2,69.6,-8.3,8,-66.2,134.3,-9.3,52.9,-54.9,-62,21.1,11,0,-0,-0,0,31.8,45.1,36.3,-28,-83.1,134.2,8.5,-51,-54.7,62,-19.6,-8.3,0.123,0,0.046,-10.1,-0},
{-0,-0,0,23,69.9,-8.9,8,-63.7,139.1,-26.1,70.4,-62,-62,27.3,12.9,0,-0,-0,0,23.4,40.9,33.1,-28,-75.7,138.9,25.6,-69.7,-62,62,-26.7,-9.7,0.02,0,0.008,-11.8,-0},
{-0,-0,0,18.6,75.2,-11,8,-72,137.5,-39.2,75,-62,-62,28.3,15.5,0,-0,-0,0,18.9,40.1,35,-28,-76.3,137.3,39,-74.9,-62,62,-28.2,-11.6,-0.163,0,-0.072,-14.2,-0},
{-0,-0,0,16.8,83.3,-15,8,-86.8,134.2,-51,75,-62,-62,27.5,19.1,0,-0,-0,0,16.9,39.9,40,-28,-80.7,134.1,51,-74.8,-62,62,-27.5,-14.3,-0.434,0,-0.195,-17.5,-0},
{32,-1,-16.6,15.5,92.9,-23.4,8,-105,129.5,-78.5,74.9,-62,-62,22.2,24.5,0,70.7,-35.3,10.1,13.5,36.1,44.8,-28,-82.7,123.2,77.9,-65,-62,62,-22.3,-18.3,-0.839,0,-0.379,-22.4,-0},
{33.4,-1,-17.9,11.3,94.2,-24.8,8,-107.1,110.1,-85,47.1,-62,-62,4.7,25.1,0,71.7,-36.5,9.8,10.3,35.7,45.4,-28,-83,101.8,85,-38.2,-62,62,-5.2,-18.8,-0.89,0,-0.397,-23,-0},
{32.9,-1.3,-18,10.2,94.7,-24.9,8,-107.3,103.4,-85,39.8,-62,-61.9,4.3,25,0,72.1,-36.8,10.5,10.2,36.5,46.3,-28,-83.9,95.2,85,-31.6,-62,62,-4.8,-18.7,-0.897,0,-0.388,-22.9,-0},
{32.2,-1.3,-17.5,10.1,94.1,-24.4,8,-106.3,91.3,-72.4,26.2,-62,-19.2,2.6,24.4,0,71.6,-36.4,10.7,10,36.6,46.2,-28,-83.8,86.9,75.6,-21.6,-62,21.3,-2.5,-18.3,-0.886,0,-0.376,-22.4,-0},
{31.3,-1.2,-16.7,10.5,92.7,-23.5,8,-104.7,75.6,-48.1,10.1,-62,10.2,2.9,23.7,0,70.6,-35.6,10.6,10.4,36.2,45.5,-28,-83,76.1,51.7,-10.2,-62,-11.9,-0.3,-17.8,-0.865,0,-0.364,-21.7,-0},
{30.6,-1,-15.9,12,91.2,-22.7,8,-103,65.5,-28.8,-0.5,-62,20.5,6.6,23,0,69.5,-34.7,10.3,11.5,35.6,44.5,-28,-82,67.6,29.8,-1.5,-62,-25.5,-3.1,-17.2,-0.842,0,-0.355,-21.1,-0},
{30.1,-0.9,-15.4,14.4,90.2,-22.1,8,-101.8,61.5,-20.5,-4.3,-62,19.7,10.1,22.5,0,68.7,-34,10,13.7,35,43.7,-28,-81.1,63,19.1,2.9,-61.9,-25.2,-7.3,-16.9,-0.826,0,-0.35,-20.7,-0},
{29.5,-0.7,-14.8,19.7,88.4,-21.6,8.1,-100,54.7,-15,-5.3,-61.2,15.9,10.8,21.9,0.2,67.3,-32.9,9.8,19.2,34.5,42.5,-27.9,-80,55.7,13.1,4.6,-61,-21,-8.7,-16.4,-0.799,-0.2,-0.34,-20.1,-0.1},
{27.7,-0.5,-13.5,32.1,83.9,-20.4,8.6,-94.9,38.8,-9.7,-4,-54.5,10.3,9.1,20.1,1,63.8,-30.1,9.5,31.9,33.6,39.7,-27.4,-77.4,39.2,8.5,4.3,-54.1,-14.4,-7.2,-15.1,-0.73,-0.9,-0.305,-18.5,-0.3},
{24.7,-0.2,-11.8,48.2,77.5,-18.9,9.2,-87.3,18.9,-6.2,-1.1,-38.5,4.7,5.9,17.6,2.2,58.5,-26.3,8.7,48.1,32.1,35.6,-26.8,-73.2,18.8,6,2.4,-38.1,-7.6,-4.1,-13.2,-0.631,-1.9,-0.254,-16.2,-0.7},
{20.6,0.1,-9.8,59.9,69.6,-17.2,10,-77.6,8.3,-5.7,1.9,-20.7,1.6,3,14.7,3.6,51.9,-22.2,7.5,59.8,29.5,30.8,-26,-67.1,8,6,-0,-20.5,-3.6,-1.3,-11,-0.517,-3.1,-0.193,-13.5,-1.1},
{15.6,0.4,-7.8,66.8,60.9,-15.3,10.8,-66.2,7.6,-6.8,4.1,-8.5,0.6,1.2,11.6,5,44.5,-18.4,5.8,66.6,25.8,25.9,-25.2,-59.2,7.4,7.1,-2.4,-8.5,-2,-0.1,-8.7,-0.399,-4.4,-0.131,-10.7,-1.5},
{10,0.7,-6,70.7,51.9,-13.3,11.6,-53.9,9.2,-7.7,5.4,-2.5,0.2,0.4,8.9,6.3,37.1,-15.4,4.2,70.6,21.3,21.3,-24.4,-50.1,9.1,7.8,-4.1,-2.5,-1.3,0.1,-6.6,-0.291,-5.5,-0.073,-8.1,-1.9},
{4.3,1,-4.5,72.3,43.6,-11.5,12.2,-41.8,10,-8,5.8,-0.4,0.1,0.1,6.7,7.3,30.5,-13.3,2.8,72.2,16.5,17.7,-23.8,-40.8,10.1,8,-4.9,-0.4,-0.9,0,-5,-0.205,-6.4,-0.028,-6.1,-2.2},
{0.2,1.2,-3.6,73,38,-10.3,12.5,-33,10.2,-8.1,5.9,0,0.2,0,5.4,7.9,26.1,-12.2,2,73,13,15.4,-23.5,-34.3,10.2,8,-5.5,0,-0.5,0,-4.1,-0.157,-6.9,-0.003,-5,-2.4},
{-0.4,1.2,-3.4,74,37.2,-10.1,12.5,-31.8,10,-8,6,0,0,0,5.3,8,25.5,-12,1.8,74,12.5,15.2,-23.5,-33.4,10,8,-6,0,0,0,-4,-0.151,-7,0,-4.8,-2.4},
}},
}
```

### `src/shared/WeaponsController/AnimData/AnimFrames_Warhammer.luau` (334 lines)

```luau
--!strict
-- Frame 60 fps untuk Warhammer (digenerate). k = nama joint, v = nilai per frame.
return {
["WH_1@Warhammer"] = { base = "WH_1", dur = 0.936, set = {activeStart = 0.4, activeEnd = 0.664, waveAt = 0.506, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootRoll","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistRoll","WaistYaw"}, v = {
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,0,0,-0.4,-42,0.05,-7.7,-0,-10},
{22.8,-0.4,-40.3,21.4,83.2,-71.8,35,-72.4,60.4,-16.2,-77,-3.5,21.5,-1.8,8.3,44.6,31.2,-10.6,5,16.7,42.2,8.8,-1,-68.5,77.7,-33.4,60.3,83,-87.3,-79.7,-6.3,0,0.018,-0.415,-41.6,0.059,-7.7,-0,-10.9},
{23.6,-0.8,-40.9,22.5,83.7,-71.8,34.3,-74.5,62.4,-16.8,-76.1,-3.2,21.1,-1.7,8.2,45.4,34.3,-9.4,4.6,11.2,43.6,8.2,-1.7,-73,74.3,-33.5,58.2,79.4,-82.8,-76.1,-6.2,0,0.06,-0.452,-40.5,0.079,-7.5,-0,-12.9},
{24.2,-1.4,-41.6,24.8,84.4,-71.8,33.5,-76.6,66.3,-17.7,-72.1,-2.7,20.4,-1.5,8.1,46.4,37.7,-7.8,4,5.5,45,7.4,-2.5,-78,68.3,-32,52.6,74.1,-72.8,-66.4,-6.1,0,0.11,-0.495,-39.2,0.103,-7.4,-0,-15.4},
{24.4,-2,-42.2,27.9,85.1,-71.8,32.8,-78.2,71.6,-17.9,-63.2,-2,18.7,-1.3,8,47.3,40.6,-6.4,3.3,2.9,46.1,6.5,-3.2,-82,63.8,-33.6,45.9,70.5,-51.7,-46,-6,0,0.153,-0.533,-38.1,0.123,-7.3,0,-17.5},
{24.2,-3,-42.9,29,86.2,-71.8,31.9,-79.8,77.6,-16.5,-51.1,-1.6,15.3,-1.3,7.9,47.7,43.5,-5,2.6,2.6,46.9,5.6,-4.1,-85.7,66.9,-35.2,47.6,67.3,-16.1,-15.7,-6,0.1,0.193,-0.572,-36.8,0.142,-7.3,0.1,-19.4},
{23.6,-4.1,-43.7,25.9,87.3,-71.8,31,-81.2,82.9,-14.6,-40.4,-2.2,9.8,-1.4,7.9,48.1,46.3,-3.5,1.6,2.6,47.7,4.6,-5,-89.2,73.8,-28.8,58.2,57,23.1,6.1,-5.9,0.1,0.234,-0.611,-35.4,0.16,-7.3,0.1,-21.2},
{23,-4.7,-44.1,19.1,87.8,-71.8,30.5,-81.8,84.8,-13.7,-33.7,-3.2,3.3,-1.5,7.8,49.1,48.2,-1.9,0.6,2.7,48.2,3.2,-5.5,-91.7,75.4,-19.8,64.2,43.1,42.7,6.7,-5.8,0.1,0.27,-0.64,-34.7,0.178,-7.1,0.1,-23.1},
{23.2,-3.8,-43.7,11.6,86.9,-71.8,30.9,-81.2,84.1,-13.9,-29.5,-3.8,-2.9,-1.5,7.4,51.1,48.9,-0.5,-0.6,2.9,48.5,1.4,-5.1,-92.9,72.6,-16,62.2,34.1,37.8,-2.9,-5.5,-0.1,0.299,-0.651,-35.2,0.197,-6.7,-0.1,-24.9},
{24,-1.6,-42.8,7.4,84.6,-71.8,32,-79.4,84.3,-14.7,-26.2,-3.7,-7,-1.5,6.7,54.2,48.4,1,-1.9,3,48.7,-1,-4,-93.2,70.3,-14.9,59.4,30.4,23.7,-13.6,-5,-0.4,0.326,-0.65,-36.9,0.219,-6.1,-0.4,-26.9},
{25,1.6,-41.3,6.8,81.3,-71.8,33.5,-76.7,85.8,-15.4,-24,-3.4,-8.6,-1.5,5.9,58.1,47.4,2.4,-3.3,3,48.9,-3.6,-2.5,-92.8,69.5,-14.3,57.9,29.5,10.5,-24,-4.4,-0.9,0.352,-0.639,-39.3,0.243,-5.4,-0.9,-29.1},
{25.7,5.2,-39.6,7.2,77.5,-71.8,35.4,-73.3,87.5,-15.9,-23,-3.1,-9.2,-1.6,4.9,62.4,45.9,3.6,-4.7,3,48.9,-6.2,-0.6,-91.9,69.4,-14.3,57.1,29.2,1.3,-31.4,-3.7,-1.4,0.376,-0.622,-42.1,0.268,-4.5,-1.4,-31.3},
{25.7,8.8,-37.8,7,73.6,-71.8,37.4,-69.5,88.6,-16.3,-22.6,-3,-9.8,-1.6,4,66.8,44.2,4.7,-5.8,2.9,48.9,-8.6,1.4,-90.7,69.5,-14.2,57.1,29.2,-1.4,-33.5,-3,-1.9,0.397,-0.602,-45.2,0.292,-3.7,-1.9,-33.4},
{25,12,-36,5.7,70,-71.8,39.2,-65.4,88.9,-16.8,-23.3,-2.8,-10.5,-1.6,3.1,70.8,42.6,5.5,-6.7,3.1,48.8,-10.6,3.2,-89.4,69.6,-14.7,57.3,30.6,1.3,-31.7,-2.3,-2.3,0.414,-0.581,-48.1,0.313,-2.8,-2.3,-35.2},
{23.3,14.8,-34.4,4.1,67,-71.8,40.1,-61.7,88.5,-17.1,-25.9,-2.6,-11.1,-1.7,2.3,74.2,41.2,6.1,-7.3,3.2,48.6,-12.2,4.9,-88.2,69.6,-16.1,57.6,34.5,7.1,-28.2,-1.8,-2.8,0.428,-0.562,-50.6,0.331,-2.2,-2.8,-36.8},
{21.2,17,-33,3.3,64.8,-71.8,40.1,-58.8,88.1,-17.3,-30.1,-2.3,-11.3,-1.8,1.8,75,40.1,6.5,-7.7,3.1,48.5,-13.2,6,-87.2,69.7,-17.1,58.7,42.3,16,-23.5,-1.4,-3,0.437,-0.548,-52.4,0.343,-1.7,-3,-37.8},
{20,18,-32.3,3.1,63.7,-71.8,40.1,-57.2,88.2,-17.5,-35.2,-2.2,-11.3,-1.8,1.5,75,39.6,6.6,-7.9,2.9,48.4,-13.7,6.6,-86.7,71.8,-16.2,61.7,52.5,30.1,-18.7,-1.2,-3.2,0.442,-0.541,-53.3,0.35,-1.4,-3.2,-38.4},
{20.1,18.3,-32.1,3.1,63.4,-71.8,40.1,-57.2,88.9,-17.8,-39.5,-2.1,-11,-1.8,1.5,75,39.5,6.6,-8,2.8,48.5,-13.9,6.8,-86.8,76.6,-14.4,65.8,60.7,45.7,-14.8,-1.1,-3.2,0.442,-0.541,-53.6,0.35,-1.4,-3.2,-38.6},
{21,19,-31.4,3.2,62.6,-71.8,40.1,-57.6,89.4,-18,-42.5,-2.2,-10.7,-1.8,1.5,75,39.4,6.6,-8.4,2.8,49.1,-14.7,7.4,-87.2,80.5,-13.5,68.5,62.5,58,-9.6,-1.1,-3.2,0.442,-0.546,-54.4,0.35,-1.4,-3.2,-39.3},
{22.1,20.1,-30.4,3.4,61.5,-71.8,40.1,-58.1,89.4,-18.1,-44.5,-2.1,-10.5,-1.8,1.5,75,39.3,6.5,-9,2.8,49.9,-15.8,8.2,-87.7,82.2,-12.4,70.1,60.7,66.7,-4.4,-1.1,-3.2,0.442,-0.554,-55.7,0.35,-1.4,-3.2,-40.4},
{23.2,21.2,-29.4,4,60.3,-71.8,40.1,-58.6,89.9,-18.6,-45,-1.9,-10.8,-1.9,1.5,75,39.2,6.4,-9.7,2.9,50.8,-17,9.1,-88.3,82.9,-10.3,71.1,62.5,69.6,-3.9,-1.1,-3.2,0.442,-0.562,-57,0.35,-1.4,-3.2,-41.5},
{24.1,22.1,-28.5,4.4,59.3,-71.8,40.1,-59.1,90.8,-19,-44.1,-1.6,-11.3,-1.9,1.5,75,39.1,6.3,-10.3,2.9,51.5,-18.1,9.8,-88.8,82.3,-7.4,71.5,67.2,67.2,-7.9,-1.1,-3.2,0.442,-0.569,-58.1,0.35,-1.4,-3.2,-42.5},
{24.5,22.5,-28,4.4,58.8,-71.8,40.1,-59.3,91.4,-19.2,-43.5,-1.6,-11.7,-1.9,1.5,75,39,6.2,-10.6,2.9,51.9,-18.7,10.1,-89,81.6,-5.2,71.5,72.7,64.8,-12,-1.1,-3.2,0.442,-0.572,-58.7,0.35,-1.4,-3.2,-43},
{29.8,15.3,-33.2,3.8,66.2,-71.8,40.1,-67.2,91.2,-19.4,-48.2,-1.7,-11.2,-1.9,2.4,75,41.6,4,-6.7,4.2,49.9,-11.6,5.8,-89.9,82.7,-4.9,71.9,79,67.6,-5.8,-1.8,-2.1,0.392,-0.585,-52,0.289,-2.2,-2.1,-38.9},
{21.3,-5.5,-46.1,4.7,87.5,-71.8,28.1,-83.7,89.1,-19.2,-59.5,-1.4,-8.1,-1.9,5,47.8,50.2,-5.6,4.1,9.5,43,9.5,-7.9,-89.9,84,-5.9,71.4,83.6,74.9,14.1,-3.7,1.4,0.23,-0.626,-30.9,0.102,-4.6,1.4,-25.4},
{19.2,-7.3,-36.9,9.5,85.1,-51.6,17,-90.4,83.7,-19.5,-70.4,-0.3,-0.8,-1.8,6.2,23,56.1,-15.4,9,18.7,35.6,23.6,-19,-85.9,81.5,-7.5,67,85.1,80,35.7,-4.7,3.8,0.089,-0.656,-13.9,-0.035,-5.7,3.8,-13.1},
{23.5,-5.3,-17.1,15.6,76.1,-24.1,8.9,-92.6,76.7,-22.5,-75.9,0.9,6.5,-1.7,5.7,2.8,58.7,-22.7,8.5,23.2,26.2,29.8,-27.1,-78.9,78.1,-9.9,59.1,85.1,82.9,49.6,-4.3,5.1,-0.03,-0.672,-1.4,-0.12,-5.3,5.1,-1.9},
{24.4,-5.7,-2.8,19.2,72.6,-3.9,1.9,-93.2,71.3,-26.7,-78.1,1.5,8.4,-1.7,4.8,-15.4,58.5,-27.4,5.5,21.6,15.7,30.4,-34.1,-70.3,77.1,-11.7,53.8,85,86.5,54.7,-3.6,6,-0.142,-0.686,9.4,-0.183,-4.4,6,8.7},
{23.8,-5.8,9.2,21.6,72.7,13.2,-4.4,-93.2,65.8,-29.1,-80.6,1.6,7,-1.9,4.6,-30.8,57.1,-30.5,3.3,28.6,9.1,30.5,-40.1,-64.3,73.1,-11.1,55.6,85.1,89.3,53.3,-3.4,6.4,-0.239,-0.703,19,-0.227,-4.2,6.4,17.2},
{21.8,-4.5,21.3,24.1,76.4,30.2,-10,-92.8,59.8,-31.7,-84.2,0.9,6.5,-2.2,5.3,-43.4,55.7,-31.1,-2.3,45.4,7.8,30.5,-40.1,-64.4,63.5,-6.1,62,84.9,90,50.6,-4,6.5,-0.324,-0.727,27.7,-0.254,-4.8,6.5,23.4},
{16.9,0.2,35.6,26.9,84.2,49.5,-15.1,-91.8,54.9,-37,-88.3,0.4,6.1,-2.3,6.5,-54.1,53.7,-33.7,-4.2,63.2,13.3,37.6,-40.1,-67.8,50.2,4.9,72,83.2,90.1,50.6,-4.9,6.2,-0.402,-0.753,35.6,-0.266,-5.9,6.2,28.1},
{5.6,13.8,51.7,30.3,97.4,71.8,-19.6,-90.5,51.4,-42.6,-91.7,0.3,5,-2.1,7.8,-63,50.4,-37.6,-2.6,78.7,21.8,49.2,-40.1,-70.7,35.1,16.6,85.1,79,90.2,51.8,-5.8,5.7,-0.469,-0.779,42.4,-0.266,-7.1,5.7,31.7},
{10.8,12.8,48.9,33.1,95.8,71.8,-23.3,-88.9,49.6,-46.8,-93.5,-0.8,3.2,-2,8.8,-70.4,46.3,-41.3,1.3,86.8,30.1,61.6,-40.1,-71.7,23.8,22.3,94.7,74.6,90.3,51.6,-6.6,5.1,-0.522,-0.801,48.2,-0.258,-8,5.1,34.6},
{14.7,11.8,46.7,34.1,94.1,71.8,-26.3,-87.3,48.9,-49.3,-94,-2.3,-0.4,-2.1,9.2,-75,43.1,-43.6,2.7,88.2,33.6,68.4,-40.1,-70.8,18.2,23.1,98.1,71.5,90.3,49.5,-6.9,4.6,-0.56,-0.815,52.8,-0.243,-8.5,4.6,36.9},
{16.8,11.3,45.1,31.2,92.8,71.8,-28.3,-85.8,50.2,-52,-92.7,-2.7,-5.6,-2.2,9.4,-75,41,-44.8,2.9,88,34.8,71.8,-40.1,-69.8,15.5,22.3,97.5,69.3,90.2,43.1,-7,4.1,-0.581,-0.823,55.9,-0.225,-8.6,4.1,38.4},
{17.4,11.3,44.1,22.2,92.2,71.8,-29.7,-84.2,52.4,-58.2,-89.7,-1.8,-10.3,-2.1,9.3,-75,40.2,-45.2,1.4,86.1,33.9,71.8,-40.1,-69.4,15,22.5,93.7,69,90.1,29.1,-7,3.6,-0.591,-0.828,58,-0.201,-8.5,3.6,39.1},
{16.7,11.7,43.4,12,92,71.8,-30.6,-82.4,53.1,-66.2,-87.4,-1.2,-13.4,-1.8,9.1,-75,40.1,-45.2,0.4,82.1,33.5,71.8,-40.1,-69.6,15.5,25.2,89.8,71.9,90,13.6,-6.8,3.1,-0.594,-0.829,59.4,-0.173,-8.3,3.1,39.4},
{15.4,12.3,42.8,6.3,92,71.8,-31.4,-80.2,51.7,-71.3,-85.5,-1.9,-15.1,-1.5,8.8,-75,40.3,-45.1,-0.5,75.5,33.2,71.8,-40.1,-70,18.7,28.3,86.9,77.7,90,1.1,-6.6,2.5,-0.592,-0.83,60.7,-0.14,-8,2.5,39.5},
{13.8,13,42.1,3.8,91.9,71.8,-32.3,-77.6,49.6,-74.6,-83.2,-2.1,-15.6,-1.5,8.4,-75,40.4,-44.9,-1.4,67.9,32.9,71.8,-40.1,-70.5,25.3,29.7,83.1,83.1,90,-10.1,-6.3,1.9,-0.59,-0.831,62.1,-0.102,-7.7,1.9,39.7},
{12.4,13.3,41.1,3,91.5,71.8,-33.6,-74.5,48.1,-77.9,-81.7,-1.9,-15.8,-1.6,8,-75,40.1,-45.1,-2.8,64.2,32.2,71.8,-40.1,-70.5,30.4,30.6,80.1,85.1,90,-16.8,-6,1.1,-0.59,-0.832,64,-0.058,-7.3,1.1,40},
{11.6,13,39.9,3,90.5,71.8,-35.4,-70.6,47.2,-81.5,-80.6,-2.1,-15.7,-1.6,7.6,-75,38.7,-45.8,-4.9,61.4,30.8,71.8,-40.1,-69.7,35.3,31.1,78,85.2,89.9,-20.7,-5.7,0.2,-0.596,-0.836,66.7,-0.009,-7,0.2,40.6},
{10.3,13.7,40,3.1,91.1,71.8,-35.2,-69.8,45.3,-84.7,-78,-2.3,-14.4,-1.7,7.7,-75,39.8,-45.4,-4.8,49.2,31.2,71.8,-40.1,-70.6,47.7,24.8,73.7,85.2,82.5,-29.5,-5.8,0,-0.589,-0.834,66.4,-0,-7.1,-0,40.2},
{5.6,16.6,41.3,3.7,93.9,71.8,-33.3,-69.6,41.4,-76,-74.2,-3.2,-8.3,-1.8,8.3,-75,44.4,-43.4,-2.9,26.2,33.6,71.8,-40.1,-74,53.4,12.9,70.3,81.9,54.5,-49.2,-6.2,0,-0.557,-0.823,63.5,-0.001,-7.6,-0,38},
{-1.3,20.4,43.4,5.3,97.8,71.8,-30.3,-69.5,36.4,-55,-70,-4.9,3.3,-2,9,-75,49.9,-40.8,0,8,37,71.8,-40.1,-77.9,40.1,8.2,72.5,71.5,17.5,-71.7,-6.7,0,-0.509,-0.805,58.9,-0.002,-8.2,-0,34.7},
{-9.3,24.3,45.9,10.7,101.8,71.8,-26.4,-69.6,35.8,-40.3,-63.3,-5.5,15.5,-2.1,9.8,-71.1,54.5,-38.6,3.8,2.7,40.5,71.8,-40.1,-80.5,28.8,9.1,74.8,53.7,-12.9,-80.9,-7.4,0,-0.451,-0.782,53,-0.003,-9,-0,30.6},
{-17.2,27.3,49,18.7,105.1,71.8,-22.1,-70.1,40.9,-32.5,-56.5,-4.8,24.3,-2,10.7,-61.6,57.3,-37.1,8.1,2.5,43.6,71.8,-40.1,-81.4,27.8,8,71.7,37.2,-38.8,-80.8,-8,0,-0.389,-0.757,46.3,-0.004,-9.8,-0,26.2},
{-9.1,14.9,42.1,20.8,95.7,58.1,-17.5,-70.9,47.1,-26.9,-55,-4.4,24.9,-2.1,11.4,-51.8,58.5,-36.6,12.6,2.3,46,71.8,-40.1,-80.5,30.4,4.8,66,33.2,-51.1,-80.6,-8.6,0,-0.328,-0.729,39.2,-0.003,-10.5,-0,21.8},
{-0.7,5.7,31.3,19,86,42.2,-12.8,-71.9,51.6,-25.1,-56.6,-4.4,21,-2.2,11.9,-42.1,59.8,-34.2,12,2.1,42.2,64,-40.1,-78.8,35.1,0.8,60.2,37.8,-50.6,-79.6,-9,0,-0.274,-0.7,31.9,-0.002,-10.9,-0,17.6},
{3.9,1.4,23,19.1,80.4,30.1,-8.2,-72.9,55.3,-23.2,-60.7,-4.1,19.3,-2.1,12.1,-33.2,60,-33.4,15.4,1.9,42.8,62,-40.1,-77.5,38.1,-2.6,58,46.9,-55.5,-78.9,-9.1,0,-0.231,-0.673,25,0,-11.1,-0,14.1},
{7.5,-1.6,15.4,20.3,76.3,18.7,-3.3,-74.1,58.9,-20,-67.2,-3.7,19.7,-1.9,11.9,-24.2,59.2,-33.4,22.5,1.7,47.9,64.5,-39.3,-77.3,39.5,-4.9,60.1,59.3,-67.7,-80,-9,0,-0.198,-0.642,17.4,0.005,-10.9,-0,11.1},
{10.8,-3.6,7.6,21.3,73.1,7,2.2,-75.2,60.8,-18.1,-71.4,-3.5,20.3,-1.9,11.4,-14.5,55.6,-28.9,20.9,1.5,45.9,55.5,-33.8,-77.8,40.9,-5.7,61.8,66.6,-75.6,-79.8,-8.6,0,-0.17,-0.608,9,0.011,-10.5,-0,8.1},
{13.6,-4.7,-0.1,22,71.2,-4.9,7.8,-76,61.7,-17.6,-73.2,-3.4,20.7,-1.8,10.8,-4.6,51.2,-24.5,19.5,4.1,45.3,47.2,-28.2,-77.9,49.3,-8.5,62.6,71.1,-79.9,-78.6,-8.1,0,-0.144,-0.572,0.3,0.018,-9.9,-0,5.1},
{15.9,-4.9,-7.6,22.6,70.6,-16.7,13.3,-76.5,62.6,-17.3,-74.5,-3.2,20.9,-1.7,10.3,5.1,46.8,-20.6,16.9,10.2,44.3,38.8,-22.7,-77,65.1,-15.4,63.7,77.4,-85.2,-79.3,-7.7,0,-0.117,-0.538,-8.2,0.025,-9.4,-0,2.2},
{17.9,-4.3,-16.6,22.3,71.6,-31,19.6,-76.3,62.1,-16.9,-75.5,-3.3,21.1,-1.8,9.7,16.3,42.1,-17,13.4,15.1,43,29.3,-16.4,-74.9,74.4,-20.5,64,81.8,-88.6,-80.2,-7.3,0,-0.084,-0.498,-17.9,0.032,-8.9,-0,-1.3},
{19.5,-2.9,-27.5,21.8,75.4,-48.7,26.6,-75.1,61.1,-16.5,-76.3,-3.4,21.4,-1.8,9.1,28.6,36.7,-13.8,9.6,16.8,42.1,19.8,-9.4,-71.7,76.2,-24.9,62.8,83.2,-89.1,-80,-6.9,0,-0.047,-0.455,-28.6,0.04,-8.4,-0,-5.1},
{19.5,-2.1,-39.6,21.5,83.5,-68.2,32.4,-73,60.4,-16.2,-77,-3.5,21.5,-1.8,8.6,39,32.2,-11.9,6.6,17.2,41.7,12.5,-3.6,-68.3,77.2,-30.8,61.2,83.2,-88.1,-79.9,-6.5,0,-0.016,-0.418,-37.5,0.047,-7.9,-0,-8.4},
{22.3,-0.3,-40.1,21.2,83.1,-71.8,35.2,-71.6,60,-16,-77.2,-3.6,21.6,-1.9,8.4,44.1,29.9,-11.1,5.2,18.3,41.5,9.1,-0.8,-66.5,78.2,-32.8,60.7,83.9,-88.5,-80.2,-6.3,0,-0,-0.4,-41.9,0.05,-7.7,-0,-10},
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,0,0,-0.4,-42,0.05,-7.7,-0,-10},
}},
["WH_2@Warhammer"] = { base = "WH_2", dur = 0.962, set = {activeStart = 0.381, activeEnd = 0.64, waveAt = 0.489, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootX","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,0,-0.4,-42,0.05,-7.7,-10},
{21.3,-1.3,-40.9,21.1,84.3,-71.8,34.4,-72.4,59.7,-16,-77.1,-3.6,21.6,-1.9,8.5,42.3,30.6,-11.4,5.6,20.5,41.8,10.2,-1.6,-67.3,79.5,-31,60.6,85.3,-90.4,-80.4,-6.4,-0.007,-0.409,-40.5,0.049,-7.8,-9.2},
{19.6,-3.1,-39.6,21.1,84.3,-67.6,31.8,-74.4,59.8,-16.1,-77,-3.6,21.6,-1.9,8.9,37.1,32.8,-12.3,7.2,21.5,42.6,13.6,-4.2,-69.6,80.4,-30.8,61.2,85.4,-90.4,-80.4,-6.7,-0.027,-0.433,-36.6,0.047,-8.2,-7},
{20,-4,-31.6,21.3,79.6,-54.8,28,-76.9,60.4,-16.4,-76.4,-3.5,21.3,-1.8,9.5,29.4,36,-13.8,9.7,24.8,43.8,18.9,-8,-72.8,82.3,-28,63.6,85.5,-90.5,-80.6,-7.1,-0.056,-0.469,-30.8,0.044,-8.7,-3.8},
{19.8,-5.3,-23.5,22.1,76.7,-41.6,23.4,-79.3,62.6,-17.3,-74.3,-3.3,20.4,-1.8,10.1,20.1,39.9,-16.1,13.1,34,45.5,26.3,-12.6,-76.2,81.8,-16.1,68.5,85.6,-90.6,-80.9,-7.6,-0.092,-0.513,-23.7,0.04,-9.3,0},
{18.9,-6.4,-15,23.1,75.5,-28.5,18.4,-81,66.9,-18.5,-71,-3,18.5,-1.7,10.8,10,44.2,-19.3,17.6,49.1,47.9,35.4,-17.6,-79.3,75.1,5.2,72.9,85.7,-90.7,-81.2,-8.1,-0.13,-0.56,-16,0.035,-9.9,4.2},
{17.6,-6.8,-6.6,22.3,75.5,-15.9,13.4,-82,72.3,-19.7,-68.6,-2.9,14.9,-1.7,11.6,-0.1,48.5,-23.3,22.9,60.5,51.3,46.3,-22.6,-82,68.4,22.8,74.2,85.8,-90.7,-81.7,-8.7,-0.168,-0.608,-8.3,0.031,-10.6,8.4},
{15.9,-6.6,1.2,19.7,76.7,-4.5,8.8,-82.5,76.2,-20.4,-69.1,-3.2,11,-1.7,12.2,-9.4,52.9,-28.3,29.4,62.5,56.2,58.9,-27.2,-83.8,67.1,24.6,74.2,85.5,-85.7,-82.2,-9.2,-0.204,-0.651,-1.3,0.027,-11.2,12.3},
{14,-5.7,8.2,18.6,78.5,5.5,4.8,-82.5,78.9,-21,-71.2,-3.2,9,-1.7,12.8,-17.5,57.8,-33.7,36,60.1,61.9,71.8,-31.2,-85,68.5,13.7,74.6,85.2,-70.7,-82.4,-9.6,-0.234,-0.689,4.9,0.023,-11.7,15.7},
{11.3,-3.7,16.4,19.3,81.7,16.9,0.4,-82.3,81.5,-22,-71.9,-2.8,7.9,-1.7,13.4,-26.5,63.9,-35.3,31,58.6,57.6,71.8,-35.6,-85.8,70.1,3.8,74.8,85.1,-54.7,-82,-10.1,-0.269,-0.731,11.8,0.02,-12.3,19.4},
{7,0.4,26.1,19.6,87,30.2,-4.5,-81.9,83.1,-23.7,-71.6,-2.5,6.5,-1.6,14.2,-36.4,69.3,-37.4,25.3,58.5,52.5,71.8,-40.1,-86,70.9,0.5,74.6,85.2,-47.4,-81.3,-10.6,-0.306,-0.778,19.3,0.015,-13,23.5},
{-0.2,8.5,37.3,19.4,95.4,45.6,-9.4,-81.4,83.3,-25.7,-71.5,-2.1,5.2,-1.5,14.9,-46.3,69.4,-39.9,18.3,58.6,47.4,71.8,-40.1,-85.5,71,0.1,74.4,85.2,-45.9,-81,-11.1,-0.344,-0.824,26.8,0.011,-13.6,27.7},
{-16.6,28,50.3,19.3,109.7,65.6,-14,-80.9,83.2,-26.7,-71.3,-1.7,4.2,-1.3,15.5,-55.5,68.1,-42.1,12,57.8,42.7,71.8,-40.1,-84.4,71.5,-0.5,74.3,85.2,-45.5,-80.9,-11.6,-0.379,-0.867,33.8,0.007,-14.2,31.5},
{-20,37.3,51,19.1,114.7,71.8,-17.8,-80.6,82.9,-27.2,-71.2,-1.4,2.4,-1.2,16.1,-63.3,66.4,-42.9,5,55.5,36.9,69,-40.1,-82.9,72.8,-1.7,74.8,85.2,-46.3,-81.2,-12.1,-0.408,-0.904,39.7,0.004,-14.7,34.7},
{-15.5,37.1,48.9,17.9,114.3,71.8,-20.6,-80.5,82.2,-27.5,-71.4,-1.6,0.2,-1.2,16.5,-68.9,67.2,-40,-5.3,51.9,26.5,58.1,-40.1,-81.6,75,-2.9,76.2,85.3,-49.9,-82.2,-12.4,-0.43,-0.93,44,0.001,-15.1,37.1},
{-13,36.9,47.9,13.2,113.9,71.8,-22,-80.4,74.5,-25.5,-71.2,-2.5,-2.5,-1,16.7,-71.8,67.9,-38.6,-9.8,64.8,21.9,53.4,-40.1,-80.8,49.2,-1.5,85.5,42.7,-19.6,-70.2,-12.5,-0.441,-0.944,46.2,0,-15.3,38.3},
{-12.6,36.9,47.7,6.3,113.9,71.8,-22.3,-80.5,59.9,-22.2,-69.6,-3.7,-5.6,-0.6,16.7,-72.3,68,-38.4,-10.4,96,21.2,52.8,-40.1,-80.7,-6.2,2.9,102.2,-42.6,48.4,-43.8,-12.5,-0.442,-0.947,46.5,0,-15.3,38.5},
{-11.8,37.1,47.3,3.1,114,71.8,-22.7,-80.8,52.3,-21.8,-67.2,-4.1,-7.6,-0.4,16.7,-73.6,68.6,-38,-11.7,117.8,19.9,51.5,-40.1,-80.9,-34.5,6.8,109.2,-82.8,77.1,-33.5,-12.5,-0.442,-0.956,47.3,0,-15.3,39.3},
{-10.6,37.5,46.6,3.1,114.1,71.8,-23.4,-81.3,51.8,-23.3,-65.2,-4,-8.3,-0.4,16.7,-75,69.4,-37.4,-13.5,128.6,18,49.5,-40.1,-81,-34.4,9.9,107.8,-80.1,63.4,-41,-12.5,-0.442,-0.969,48.3,0,-15.3,40.3},
{-9.2,37.8,45.9,3,114.2,71.8,-24.2,-81.8,51.6,-23.7,-64.6,-3.8,-8.7,-0.5,16.7,-75,70.3,-36.7,-15.4,133.8,16,47.5,-40.1,-81.2,-34.9,12.1,108.9,-82.5,56.1,-44.7,-12.5,-0.442,-0.983,49.5,0,-15.3,41.5},
{-8,38,45.4,3.1,114.3,71.8,-24.8,-82.2,51.7,-23.4,-65.2,-3.5,-9,-0.5,16.7,-75,71.1,-36.1,-16.9,130.1,14.4,45.8,-40.1,-81.3,-35.6,10.9,110.2,-85.2,61.9,-41.1,-12.5,-0.442,-0.995,50.5,0,-15.3,42.4},
{-7.4,38.2,45.1,3.2,114.3,71.8,-25.1,-82.4,51.7,-22.8,-66.2,-3.3,-9.3,-0.6,16.7,-75,71.5,-35.8,-17.7,122.3,13.5,44.8,-40.1,-81.4,-36.6,7.3,110.5,-85.5,74.7,-33.1,-12.5,-0.442,-1.001,51,0,-15.3,43},
{-9.7,39.1,46.2,3,115.4,71.8,-23.2,-84.1,48.8,-21.4,-65.7,-3.6,-9.4,-0.5,16.7,-75,71.4,-37.2,-13.4,117.1,17.8,49.2,-40.1,-82.8,-39.3,4.5,110.5,-85.5,82.2,-23.3,-12.5,-0.42,-0.994,48,-0.015,-15.3,40.7},
{-17,40.2,52.2,2.8,117.4,71.8,-15.2,-90.5,40.5,-18.4,-62.1,-5.7,-8.4,-0.2,16.4,-57,71.8,-43.3,6.8,115.5,37.1,68.5,-40.1,-86.6,-43.9,3.6,110.4,-85.1,82.9,-9.5,-12.3,-0.331,-0.954,35.7,-0.08,-15,31.4},
{14.2,6,30.5,2.8,94.2,36.4,-6.8,-95.6,28.8,-15.1,-55.6,-11,-5.7,0.2,15.1,-37.4,73.7,-43.2,19,113.7,45.1,71.8,-40.1,-86.9,-47.4,4.4,110.3,-84,83.9,7.1,-11.3,-0.23,-0.888,22.8,-0.153,-13.8,21.2},
{25.9,-1.5,9.6,2.9,79.6,9.9,0.1,-96.3,19.9,-13.2,-49.3,-27.3,6.2,-4.8,12.2,-20.4,67.6,-36,15.6,109,36.3,55.7,-35.9,-81.9,-45.9,10.8,110.3,-79.1,80.7,23.8,-9.2,-0.138,-0.786,12.1,-0.228,-11.2,11.9},
{32.3,-0.5,-6,3,67.5,-11,6.9,-92.7,17.6,-11.2,-46,-54.5,28.9,-18.2,8.5,-3.5,61.3,-27.4,7.8,96.7,23.1,36.6,-29.1,-73.6,-35.6,20.4,110.3,-70.7,72.6,38.4,-6.4,-0.042,-0.664,1.7,-0.308,-7.8,2.4},
{34.7,4,-14.3,3.1,58.1,-24.6,13,-86,19.7,-11.3,-44.1,-74,46.6,-30.5,5.1,11.6,55.8,-22.5,4.5,76.5,15.3,27,-23,-65.6,-17.1,24.3,110.2,-65.4,70,41.8,-3.8,0.049,-0.556,-7.7,-0.368,-4.6,-5.9},
{33.6,8.6,-18.2,3.8,52.3,-33.3,18.2,-78.4,22.7,-16.3,-41.9,-81.4,54,-38.2,2.5,23.9,51.8,-19.4,3.2,58.2,11.3,22,-17.8,-60.4,-0.5,24.7,110.1,-65.5,73.8,35.3,-1.9,0.134,-0.477,-15.7,-0.397,-2.3,-12.4},
{30,12.7,-19.7,5.9,47.3,-39.2,23,-69.2,25.1,-21.5,-40.6,-84.3,59.6,-45.9,0.3,35,48.4,-16.7,2.4,50.9,8.4,18.6,-13,-56.1,6.5,26.1,110.2,-68.6,78.6,29.4,-0.2,0.218,-0.408,-23.1,-0.408,-0.3,-18.1},
{24.9,16.5,-19.1,10,41.8,-42.1,27.3,-58.6,28,-27,-39.4,-85,66.2,-54.3,-1.7,44.6,45.6,-14.4,2,45.1,6.4,16.3,-8.7,-52.6,11.3,29.4,110.1,-70.9,82,24.9,1.2,0.298,-0.351,-29.6,-0.407,1.5,-22.9},
{19,19.8,-16.5,15.8,34.7,-42.1,31,-46.9,32.1,-36,-36.9,-85.1,73.1,-61,-3.4,53,43.4,-12.6,1.7,34.1,5.1,14.7,-5,-50.3,19.3,36.1,109.9,-70.1,82.6,20.3,2.5,0.369,-0.306,-35.4,-0.397,3.1,-27},
{12.8,22.7,-12.5,22.3,25.8,-39.5,34.3,-34.4,35.9,-45.2,-34.1,-85,78.8,-65.5,-4.9,60.1,42.1,-11.1,1.7,26.3,4.8,13.9,-1.7,-49.5,24.8,42.6,109.8,-69,83.1,16.7,3.7,0.427,-0.276,-40.4,-0.381,4.5,-30.3},
{7.1,24.9,-8.4,28.7,16.2,-35.2,36.9,-22.5,38.9,-52.7,-32.4,-85,83.2,-68.8,-6.1,65.7,41.8,-10.2,1.9,23.5,5.5,13.4,0.9,-50.3,26.4,46.4,109.6,-68.4,85.9,12.7,4.6,0.469,-0.262,-44.4,-0.361,5.6,-32.9},
{2.3,26.3,-5.5,33,8.5,-31.4,38.6,-12.7,43.2,-59.6,-32.8,-83.5,84.3,-71.3,-6.9,69.2,42.2,-9.5,2.3,25.2,6.9,13,2.6,-52.6,24.5,49,109.6,-68.4,89,7.2,5.2,0.495,-0.263,-47.1,-0.337,6.4,-34.4},
{-0.5,27.3,-4.2,34.1,4.6,-29.7,39.8,-7.6,50.2,-68.8,-35.1,-77.9,79,-74,-7.6,71.6,43.1,-8.9,2.8,34.6,9,12.6,3.8,-55.9,17.3,52.5,109.9,-72.2,90.2,1.1,5.7,0.51,-0.275,-49,-0.308,6.9,-35.2},
{0,28.2,-4.2,34,5.6,-31.1,40.1,-9.4,56.2,-79.8,-37.1,-69.3,69.8,-77.3,-8.1,73.3,44.4,-8.2,3.3,45.5,11.7,12,4.8,-59.9,9.3,56.7,110,-77.8,90.2,-3.4,6.1,0.52,-0.296,-50.5,-0.273,7.4,-35.7},
{1,29.1,-4.3,34.3,7.2,-33,40.1,-12.2,58.5,-87,-38,-62.6,62.6,-79.6,-8.7,75,45.7,-7.4,3.8,50.8,14.7,11.2,6,-64.4,5,59.2,109.9,-81.3,90.3,-5.5,6.5,0.53,-0.321,-52.2,-0.233,7.9,-36.2},
{0.2,30.5,-2.8,34.7,5.7,-33,40.1,-11.5,59,-89.6,-38.3,-60.1,59.7,-80.1,-9.4,75,46.9,-6.2,4.1,52.3,17.9,9.9,7.4,-69.1,3.6,60.2,109.9,-82.8,90.4,-6,7.1,0.545,-0.349,-54.5,-0.185,8.6,-37},
{-4.2,32.6,1.5,35.2,-2.3,-29,40.1,-3.6,59.4,-90.2,-38.7,-59.3,58.4,-80.1,-10.5,75,47.8,-4.6,4.2,53.3,21.2,7.9,9.5,-73.7,2.5,60.7,110,-83.6,90.4,-6.4,7.8,0.57,-0.376,-57.7,-0.13,9.6,-38.3},
{-4.1,32.9,1.9,36,-2.7,-28.8,40.1,-3.6,59.9,-90.3,-39.2,-58.6,56.7,-80.1,-10.6,75,47.8,-4.5,4.2,54.4,21.6,7.7,9.9,-74.1,1.4,60.9,110,-84.1,90.5,-7.2,7.9,0.572,-0.378,-58.2,-0.125,9.7,-38.6},
{-3.9,33,2.5,37.1,-3.4,-28.4,40.1,-3.6,60.7,-90.4,-40.2,-56,51,-80.1,-10.6,75,47.7,-4.6,4.2,57.1,22,7.6,10.3,-74.2,-1.4,60.7,110,-84.2,90.5,-9.7,7.9,0.572,-0.378,-58.9,-0.125,9.7,-39},
{-3.5,33.2,3.3,38.1,-4.3,-27.9,40.1,-3.6,61.8,-90.4,-41.6,-51.5,41.7,-80.1,-10.6,75,47.5,-4.7,4.3,61.4,22.4,7.5,10.9,-74.4,-5.9,60.2,110.1,-84.5,90.5,-13.3,7.9,0.572,-0.378,-59.8,-0.125,9.7,-39.6},
{-3.2,33.4,4.1,38.5,-5.2,-27.3,40.1,-3.6,61.4,-90.4,-42.2,-49.2,36.9,-80.1,-10.6,75,47.3,-4.8,4.4,67.8,22.9,7.3,11.4,-74.6,-6,59.9,107.6,-77.6,83,-18.5,7.9,0.572,-0.378,-60.7,-0.125,9.7,-40.2},
{-2.9,33.6,4.8,38.4,-6,-26.8,40.1,-3.6,58.2,-90.3,-43.1,-49.6,38.6,-77.8,-10.6,75,47.1,-4.9,4.4,77.4,23.3,7.1,12,-74.7,2,58.2,98.2,-59.1,62.7,-28.3,7.9,0.572,-0.378,-61.5,-0.125,9.7,-40.7},
{-2.7,33.7,5.3,35.3,-6.5,-26.5,40.1,-3.6,54,-88.5,-45.6,-45.3,37.8,-67.8,-10.6,75,47,-5,4.5,79,23.6,7,12.3,-74.8,13.7,55.2,86,-42.6,44.4,-35.7,7.9,0.572,-0.378,-62,-0.125,9.7,-41},
{-2.7,33.7,5.3,28.4,-6.5,-26.5,40.1,-3.6,51.3,-82,-47.5,-33,30,-49,-10.5,75,46.9,-5,4.5,63.4,23.7,7,12.3,-74.8,25.4,52.4,78.7,-32,36.4,-34.8,7.9,0.57,-0.378,-62,-0.124,9.6,-41},
{-3,33,4.7,22.4,-5.1,-27,40.1,-3.6,52.1,-70.5,-45.8,-19.2,20.1,-28.2,-9.8,75,46.3,-5.1,4.4,38.1,24.4,6.7,11.8,-74.7,39.8,42.8,71.2,-13.3,25.8,-32.9,7.4,0.549,-0.379,-61.3,-0.118,9,-39.9},
{5.7,31.2,-2.4,24.1,12,-38,40.1,-22.1,59.9,-52.7,-44.6,-9.1,15.1,-12.8,-8.5,75,45.2,-5.3,4.3,16.7,25.8,6.3,10.9,-74.4,54.7,18.6,61.2,18,-2.5,-41.1,6.4,0.51,-0.38,-59.9,-0.106,7.8,-37.7},
{10.6,28.6,-9.8,30.1,26.2,-47.4,40.1,-33.5,70,-32.3,-50.6,-3.4,16.3,-4.7,-6.7,75,43.6,-5.7,4.2,6.4,27.6,5.9,9.7,-73.9,62.4,-7.3,56.9,46.6,-40.2,-57.6,5.1,0.457,-0.382,-58,-0.09,6.2,-34.8},
{14.2,25,-18.9,30.7,41.3,-57.7,40.1,-42.9,72.5,-20.9,-60,-1.8,18.7,-1.9,-4.7,74.1,41.7,-6.2,4.1,3.4,29.7,5.6,8.3,-73.3,64.6,-19.5,56.7,60.4,-62.5,-66.8,3.5,0.394,-0.385,-55.8,-0.071,4.3,-31.4},
{16.3,20.2,-30.5,27.5,58.5,-70.4,40.1,-50.7,69.5,-18.5,-67.1,-2.1,19.8,-1.5,-2.4,68.9,39.7,-6.9,4.1,3.2,31.9,5.6,6.7,-72.4,66.5,-24.2,56.3,66.6,-70.2,-68.7,1.8,0.325,-0.387,-53.4,-0.05,2.2,-27.7},
{20.4,15.2,-33.8,25.1,65,-71.8,40.1,-57.1,66.5,-18.1,-71.6,-2.6,20.4,-1.5,-0.1,63.6,37.6,-7.7,4.1,5.1,34.1,5.8,5.1,-71.4,69.3,-28.6,56.6,71.8,-75.4,-71.5,0,0.255,-0.39,-50.9,-0.028,0,-23.9},
{22.9,10.7,-35.7,23.4,70,-71.8,39.6,-62.1,64.2,-17.5,-74.4,-3,20.8,-1.7,2.2,58.4,35.5,-8.5,4.3,8.5,36.2,6.3,3.6,-70.2,72.6,-32.1,58,76,-79.6,-74.8,-1.7,0.187,-0.393,-48.5,-0.007,-2,-20.1},
{23.5,6.9,-37.2,22.3,74.5,-71.8,38.1,-65.9,62.2,-16.8,-76.1,-3.3,21.1,-1.8,4.3,53.6,33.6,-9.3,4.5,12.1,38,7,2.1,-69.1,75.3,-34.1,59.5,79.3,-83.1,-77.8,-3.2,0.124,-0.395,-46.4,0.012,-3.9,-16.7},
{23.4,3.8,-38.4,21.6,78.2,-71.8,36.9,-68.6,60.9,-16.4,-76.8,-3.5,21.4,-1.8,6.1,49.6,32,-10,4.7,15,39.6,7.8,0.9,-68,77,-34.6,60.4,81.5,-85.6,-79.7,-4.5,0.071,-0.397,-44.5,0.028,-5.6,-13.8},
{22.9,1.5,-39.4,21.3,81,-71.8,36,-70.4,60.1,-16.1,-77.1,-3.5,21.6,-1.8,7.4,46.5,30.8,-10.6,4.9,17.2,40.7,8.5,-0,-67.1,78.1,-33.8,60.8,83.2,-87.6,-80.4,-5.6,0.03,-0.399,-43.1,0.041,-6.8,-11.6},
{22.5,0.1,-40,21.1,82.6,-71.8,35.4,-71.3,59.8,-16,-77.2,-3.6,21.7,-1.9,8.2,44.6,30,-11,5.1,19,41.4,9,-0.6,-66.6,78.8,-32.3,60.7,84.5,-89.2,-80.4,-6.2,0.006,-0.4,-42.2,0.048,-7.5,-10.3},
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,0,-0.4,-42,0.05,-7.7,-10},
}},
["WH_3@Warhammer"] = { base = "WH_3", dur = 1.17, set = {activeStart = 0.42, waveAt = 0.492, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,-0.4,-42,0.05,-7.7,-10},
{22.3,-0.8,-40.4,21.3,83.5,-71.8,34.9,-72.4,60.3,-16.2,-76.8,-3.5,21.4,-1.8,8.3,43.4,30.6,-11.1,5.4,22.5,42,9.6,-1.1,-67.7,80.1,-28,60.1,85.9,-91.1,-79.3,-6.2,-0.411,-41.4,0.053,-7.6,-9.7},
{21.7,-2.2,-41.4,21.5,85,-71.8,33.8,-74.6,61,-16.5,-76.5,-3.5,21.2,-1.8,7.9,41.4,32.6,-11.2,6.4,24.1,43.2,11.2,-2.2,-71,80.6,-25.4,59.9,86.1,-91.3,-78.3,-6,-0.44,-39.7,0.06,-7.3,-9},
{20.5,-4.6,-42.7,21.9,87.1,-71.8,32.1,-77.6,62.1,-16.8,-76.1,-3.3,20.8,-1.8,7.4,38.3,35.5,-11.4,7.9,25.7,44.9,13.8,-3.9,-75.5,80.6,-21.2,60.1,86,-91.3,-77,-5.6,-0.483,-37.1,0.071,-6.8,-7.9},
{18.3,-7.7,-44.3,22.7,89.8,-71.8,30.1,-80.9,64.2,-17.5,-75,-3.1,20.2,-1.7,6.7,34.5,38.9,-11.7,10,27.3,46.9,17.3,-5.9,-80.6,80,-12.4,61.4,85.9,-91.1,-76.1,-5.1,-0.534,-34,0.085,-6.2,-6.6},
{15.1,-11.3,-45.6,24.2,92.6,-71.6,27.8,-84.1,68.1,-18.1,-72.9,-2.7,19.2,-1.6,5.9,30.4,42.4,-12.1,12.7,26.4,48.9,21.7,-8.2,-85.8,77.8,3.4,66.5,85.6,-90.9,-76.3,-4.5,-0.588,-30.5,0.102,-5.5,-5.2},
{15,-11.7,-41.2,26.2,90.6,-64.6,25.5,-86.8,73.5,-18.5,-70.6,-2.3,17.5,-1.5,5.1,26.1,45.8,-12.6,15.9,22.9,50.8,26.7,-10.5,-90.5,73.3,23.1,75.2,85.5,-90.7,-77.8,-3.8,-0.641,-26.9,0.12,-4.6,-3.8},
{14.7,-11.7,-36.7,26.5,89,-57.8,23.2,-88.7,78.4,-19.2,-68.9,-2.2,13.7,-1.4,4.1,21.9,48.8,-13.3,19.3,21.8,52.6,32,-12.8,-94.5,67.5,37.7,82,85.6,-90.7,-79.8,-3.1,-0.687,-23.4,0.138,-3.8,-2.4},
{14.1,-11.3,-32.4,24.7,87.3,-51.4,21.2,-89.7,81.7,-20.3,-68.4,-2.6,9,-1.5,3.2,18.3,51.2,-13.9,22.5,22.6,54.1,37.1,-14.8,-97.4,63.4,44,85.1,85.7,-90.8,-80.9,-2.4,-0.722,-20.3,0.157,-2.9,-1.2},
{13.4,-10.6,-28.4,22.5,85.5,-45.7,19.5,-89.7,84.5,-21.1,-68.6,-3,5.8,-1.5,2.2,15.4,52.8,-14.4,25,24.8,55,41,-16.5,-99.1,61.9,49.3,85.5,86.1,-91.2,-80.6,-1.7,-0.742,-17.7,0.175,-2,-0.4},
{12.6,-9.5,-25,21.1,83.2,-41,18.4,-88.4,86.5,-22,-69.2,-3,4.5,-1.5,1.3,13.5,53.2,-14.4,26,30.7,55,42.9,-17.6,-99.2,59.5,58.9,85.2,87.1,-92.3,-77.4,-1,-0.74,-15.9,0.191,-1.2,0.1},
{11.5,-8.1,-21.7,21.2,79.8,-36.5,17.5,-85.6,84.7,-23.8,-71,-2.7,5.7,-1.5,0.3,12.3,52.4,-13.9,25.4,37.7,53.8,42.8,-18.5,-97.8,52,67.9,88.8,87.8,-93.1,-70.2,-0.2,-0.718,-14.7,0.208,-0.3,0.2},
{10,-6.6,-18.4,23,75.5,-32.2,16.9,-81.4,80.2,-26.2,-73.4,-2,8.5,-1.4,-0.9,11.5,50.7,-13,23.7,42,51.6,41.2,-19.1,-95.1,40,72.6,97.8,87.6,-93.2,-62.6,0.7,-0.679,-13.6,0.228,0.8,0.1},
{8,-5.1,-15.4,24.8,70.5,-28.1,16.4,-76,76.5,-28.5,-75.1,-1.4,10.4,-1.2,-2.2,11.1,48.3,-12,21.3,43.7,48.7,38.7,-19.6,-91.3,29.9,74.2,106.3,87.3,-93,-58.2,1.7,-0.626,-12.9,0.249,2,-0.2},
{5.4,-3.8,-12.6,25.8,64.8,-24.4,16,-69.5,74.5,-30.3,-75.8,-1.1,10.9,-1.2,-3.6,11,45.3,-10.9,18.6,44,45.2,35.7,-20,-86.6,25.9,74,109.8,87.2,-92.9,-56.8,2.7,-0.563,-12.3,0.271,3.3,-0.7},
{2.3,-2.6,-10.2,21.9,58.7,-21.1,15.7,-61.7,77.3,-31.7,-65.4,-1.2,6.2,-1.1,-5,11.1,42,-9.8,16,53.7,41.2,32.5,-20.3,-81,20.2,66.2,101.2,65.9,-59,-52.7,3.7,-0.494,-11.9,0.293,4.6,-1.2},
{-1.5,-1.6,-8,12.4,52,-18.1,15.6,-52.8,87.1,-32.5,-44,-1.8,-4,-1,-6.4,11.4,38.3,-8.9,13.4,78.1,37,29.4,-20.4,-74.9,7.6,50.1,83.3,21.5,11.1,-41.7,4.8,-0.422,-11.6,0.315,5.8,-1.8},
{-6.1,-0.7,-6.1,5.6,44.6,-15.2,15.5,-42.3,97.6,-33.3,-33.6,-1.8,-10.7,-1.2,-7.7,11.8,34.5,-8.1,11.1,92.2,32.6,26.4,-20.5,-68.2,2.9,38.9,75.3,-0.1,54.3,-28.1,5.8,-0.351,-11.5,0.336,7.1,-2.5},
{-12,0.2,-4.3,3.7,36.3,-12.4,15.4,-29.4,105.2,-33.7,-34.5,-1.6,-12.4,-1.3,-8.9,12.3,30.6,-7.4,9.1,84.4,28.2,23.7,-20.6,-61.3,12,35.6,76.4,7.9,67,-15.6,6.7,-0.284,-11.4,0.354,8.2,-3.1},
{-22.8,1.1,-2.2,4,23,-8.5,15.4,-6.8,111.8,-33.9,-36.6,-1.6,-12.8,-1.3,-10,12.8,26.7,-6.9,7.4,70.4,23.9,21.3,-20.6,-54.5,20.8,36.8,76.1,21.3,73.8,-3.8,7.5,-0.223,-11.4,0.37,9.1,-3.7},
{-24,1.2,-1.9,7.9,20.3,-7.8,15.5,-3.6,115.6,-33.9,-40.2,-0.9,-12,-1.5,-10.8,13.3,23.2,-6.5,6,58.1,19.9,19.3,-20.5,-48,26.3,42.3,74.1,33.9,75.7,5.6,8.1,-0.173,-11.5,0.384,9.9,-4.2},
{-23.7,1.2,-1.8,13.4,19.6,-7.6,15.5,-3.6,114.6,-32.7,-45,-0.2,-10,-1.5,-11.4,13.7,20.3,-6.2,5,46.8,16.7,17.7,-20.5,-42.6,32.7,50.2,71,44.3,77.6,10.4,8.6,-0.135,-11.5,0.393,10.5,-4.5},
{-23.6,1.2,-1.8,15.2,19.1,-7.5,15.5,-3.6,111.9,-30.8,-49.5,-0.4,-9,-1.5,-11.8,13.9,18.4,-6,4.4,37.8,14.6,16.8,-20.5,-39.1,37.5,57.1,68.4,54.3,78,11,8.9,-0.113,-11.6,0.399,10.8,-4.8},
{-23.5,1.2,-1.8,14.7,19,-7.5,15.6,-3.6,110.7,-29.3,-51.9,-0.9,-9.7,-1.3,-11.9,14,18,-6,4.3,32.1,14.2,16.6,-20.4,-38.4,39.2,61.4,67.4,64,75,9.3,8.9,-0.108,-11.6,0.4,10.9,-4.8},
{-23.4,1.3,-1.8,13.9,19,-7.7,15.9,-3.6,110.9,-28.3,-52.7,-1.2,-10.6,-1.2,-11.9,14.7,18.2,-5.9,4.5,26,14.7,16.7,-20.1,-39,41.1,64,66.9,68.7,74.4,8.8,8.9,-0.111,-12.2,0.4,10.9,-5.1},
{-23.3,1.4,-1.9,13.1,18.9,-7.8,16.3,-3.6,111.4,-26.8,-53.5,-1.4,-10.9,-1.2,-11.9,15.4,18.3,-5.9,4.6,17.8,15.2,16.8,-19.7,-39.7,45,66,66.1,67.5,79.5,10.9,8.9,-0.114,-12.7,0.4,10.9,-5.4},
{-22.8,1.4,-1.8,13.9,18.7,-7.6,15.9,-3.6,111.7,-25.1,-54.5,-1.2,-10.2,-1.2,-11.4,14.6,16.6,-6.5,3.6,11.3,11.4,15.5,-20.1,-34.1,48.5,68.5,65.3,65.4,84.5,12.6,8.5,-0.073,-12.2,0.358,10.4,-5},
{-0,-0,0,18,18.3,-6.6,14.5,-3.6,111.3,-24.3,-54.9,-0.2,-7.6,-1.4,-9.1,11.6,5.1,-8.2,-0.3,7.8,-7.8,8.9,-21.5,-3.6,51.2,73.1,63.5,63.7,87.6,12.9,6.8,0.065,-10,0.193,8.3,-3.7},
{-0,-0,0,25.7,18.4,-5.4,12.5,-3.6,110,-25.3,-53.9,1.6,-4,-1.5,-5.2,7.5,-0,-0,0,6.2,-10.5,8.2,-23.5,-3.6,52.9,80.5,61,61.9,89.6,12.2,3.9,0.194,-6.9,-0.028,4.8,-1.9},
{-0,-0,0,35.4,31.5,-6.7,10.4,-26.6,108.7,-28.7,-50.6,3.5,-0.7,-1.5,0,3.5,-0,-0,0,10.4,-12.5,7.4,-25.6,-3.6,50.7,87.7,60.7,58.6,90.4,10.6,-0,0.202,-3.7,-0.236,-0,-0.4},
{-0,-0,0,44.6,50.7,-9.3,8.8,-58.7,108.2,-34.9,-44.8,4.7,1.3,-1.5,6.2,0.8,-0,-0,0,28.8,-13.6,7.1,-27.2,-3.6,42.9,90.6,61.5,47.7,90.5,9.1,-4.7,0.003,-1.2,-0.367,-5.7,0.2},
{-0,-0,0,49.8,69.5,-12.6,7.4,-87.2,108.2,-41.1,-41.5,4.7,0.5,-1.5,13.6,-0.9,50.9,-21.5,1.4,61.6,14.3,23.6,-28.6,-54.2,34.4,89.6,58.8,26,90.5,5.6,-10.2,-0.386,0.9,-0.439,-12.5,0.2},
{47.4,1.8,-14.7,51.8,91.7,-19.7,5.5,-119.7,108.8,-42,-44.8,3.3,-1.7,-1.5,24.7,-3.3,80.1,-37.6,6.3,88.7,29.9,44.9,-30.5,-86.8,39.3,84.2,54.2,-1.5,90.3,0.2,-18.5,-0.998,3.8,-0.534,-22.7,0},
{52.1,2.7,-18,51.9,96.3,-22.8,5,-126.8,110.9,-36.5,-51.1,1.7,-2.7,-1.4,27.6,-3.9,86.2,-42.7,6.1,95.4,30.9,49.7,-31,-91.4,56.5,75.9,52.6,-23.7,89.3,-5,-20.7,-1.15,4.6,-0.562,-25.3,-0},
{52.1,2.7,-18,47.1,96.4,-22.8,5,-126.8,112.8,-28,-58.6,0.2,-2.4,-1.3,27.6,-3.9,86.2,-42.7,6.1,96,31,49.7,-31,-91.4,64.1,70.8,54.7,-33.7,88.7,-11.5,-20.7,-1.15,4.6,-0.562,-25.3,-0},
{52,2.6,-18,37.5,96.4,-22.8,5,-126.8,113.8,-19,-67.4,-0.9,-1.4,-1.3,27.6,-3.9,86.2,-42.8,6.2,102.1,31.1,49.8,-31,-91.5,58.7,69.2,59,-36.4,90.1,-20,-20.7,-1.15,4.6,-0.56,-25.3,-0},
{51.9,2.6,-17.9,16.2,96.5,-22.7,5,-126.8,116.8,-14.6,-57.7,-2.4,-10,-1.4,27.6,-3.9,86.3,-42.8,6.3,99.8,31.2,49.9,-31,-91.6,39.8,67.1,63,-16.6,90,-32.5,-20.7,-1.15,4.6,-0.559,-25.3,-0},
{52.6,1.8,-21.7,8.8,101.1,-26.5,5,-131.3,109.1,-5.9,-42.6,-3.6,-12.6,-1.1,28.5,-3.9,89.8,-46.8,7.5,85.6,33.2,54.7,-31,-95.3,27,65,61.8,-5.9,52.4,-52.4,-21.4,-1.225,4.6,-0.557,-26.1,-0},
{51.8,-2.2,-33.5,7.1,111.6,-38.7,5,-140.2,108.4,-4.9,-41.3,-3.9,-12.8,-1,30.3,-3.9,96.7,-56.7,10.4,84.7,37.2,66.1,-31,-101.8,24.6,67.5,61.2,-5.6,43.7,-58.9,-22.7,-1.377,4.6,-0.555,-27.8,-0},
{49.8,-5.3,-39.2,7.8,115.8,-44.8,5,-142.9,110.7,-6.6,-43.3,-3.6,-12.3,-1.1,30.9,-3.9,99.1,-60.9,11.9,90,39,71.2,-31,-103.7,25.9,68.2,58.4,-4.5,48.6,-57.8,-23.2,-1.425,4.6,-0.553,-28.3,-0},
{51,-3.1,-34.6,7.9,112.9,-40,5,-140.8,111.5,-7.4,-44.2,-3.5,-12.2,-1.1,30.5,-3.9,97.5,-58.1,11.3,92.3,38.2,68.1,-31,-102.5,26.3,68.5,57.2,-3.5,50.7,-57.6,-22.9,-1.389,4.6,-0.55,-27.9,-0},
{52,-0,-26.6,7.5,106.8,-31.6,5,-135.9,111.4,-7.4,-44.1,-3.7,-12.2,-1,29.5,-3.9,93.7,-52.1,9.7,92.2,36.1,61.3,-31,-99.4,25.9,68.2,57.4,-2.8,50.5,-57.8,-22.1,-1.304,4.6,-0.548,-27,-0},
{51.5,1.6,-20.4,6.4,100.7,-25.2,5,-130.1,111,-6.9,-43.8,-4,-12.4,-0.9,28.3,-3.9,89.2,-46.3,8.1,90.9,33.9,54.7,-31,-95.2,24.8,67.2,58.3,-1.9,49.2,-58.2,-21.2,-1.207,4.6,-0.545,-25.9,-0},
{50.4,2.3,-16.6,5,96,-21.4,5,-125.1,110.2,-6,-43,-4.3,-12.7,-0.7,27.3,-3.9,85.3,-42.1,6.9,88.9,32,49.8,-31,-91.4,23.1,65.8,59.9,-1,47,-58.4,-20.5,-1.125,4.6,-0.543,-25,-0},
{49.5,2.6,-14.7,3.6,93.3,-19.4,5,-122,109.1,-5.3,-42.2,-4.4,-12.8,-0.7,26.7,-3.9,83,-39.8,6.2,86.6,30.9,47.1,-31,-88.9,21.3,64.5,61.9,-0.8,44.7,-58.1,-20,-1.076,4.6,-0.54,-24.5,-0},
{49.1,2.6,-14.2,3,92.5,-18.9,5,-121,108.3,-4.7,-41.7,-4.4,-13,-0.6,26.5,-3.9,82.3,-39.2,6.1,85.1,30.7,46.4,-31,-88.2,20,64,63.4,-1.4,43.4,-57.7,-19.9,-1.06,4.6,-0.538,-24.3,-0},
{49.1,2.5,-14.6,2.9,93.3,-19.2,5,-121.7,107.8,-4.2,-41.3,-4.4,-13.1,-0.6,26.7,-3.9,82.9,-39.8,6.4,84.1,31.2,47.3,-31,-89.1,19.2,64,64.4,-1.9,42.8,-57.4,-20,-1.073,4.6,-0.535,-24.4,-0},
{49.4,2.3,-15.5,2.9,95,-20.2,5,-123.5,107.5,-4.1,-41.2,-4.4,-13.1,-0.6,27,-3.9,84.3,-41.2,7.1,83.8,32.2,49.1,-31,-90.7,18.9,64,64.8,-2.2,42.6,-57.3,-20.3,-1.101,4.6,-0.533,-24.8,-0},
{49.7,2,-16.7,2.9,97,-21.4,5,-125.4,107.5,-4.1,-41.2,-4.3,-13.1,-0.6,27.4,-3.9,85.8,-42.8,7.7,83.8,33.3,51.2,-31,-92.4,18.9,64.2,64.8,-2.4,42.5,-57.3,-20.5,-1.132,4.6,-0.531,-25.1,-0},
{49.9,1.7,-17.7,3,98.6,-22.5,5,-126.9,107.5,-4.2,-41.2,-4,-13,-0.6,27.7,-3.9,87.1,-44.2,8.3,84,34.1,53,-31,-93.8,18.8,64.5,64.8,-3.1,42.4,-57.3,-20.8,-1.158,4.6,-0.529,-25.4,-0},
{50,1.5,-18.4,3,99.6,-23.2,5,-127.8,107.6,-4.3,-41.2,-3.8,-13,-0.7,27.9,-3.9,87.9,-45.1,8.8,84.2,34.7,54.1,-31,-94.7,18.7,65,64.8,-3.9,42.1,-57.5,-20.9,-1.173,4.6,-0.528,-25.6,-0},
{49.9,1.4,-18.5,3,99.9,-23.3,5,-128.1,107.5,-4.3,-41.2,-3.6,-12.9,-0.8,27.9,-3.9,88.1,-45.4,8.9,84.3,35,54.6,-31,-95,18.6,65.1,64.7,-4.2,41.7,-57.6,-20.9,-1.177,4.6,-0.527,-25.6,-0},
{49.8,1.4,-18.3,3.1,99.7,-23.1,5,-127.8,107.2,-4.1,-41,-3.5,-12.5,-0.8,27.9,-3.9,87.9,-45.2,8.9,84.1,34.9,54.4,-31,-94.8,18.7,64.9,64.5,-4.1,40.8,-58.1,-20.9,-1.173,4.6,-0.526,-25.6,-0},
{49.7,1.5,-17.9,3.6,99.2,-22.7,5,-127.3,106,-3.9,-40.4,-3.4,-11.2,-0.9,27.8,-3.9,87.5,-44.7,8.8,82.8,34.7,53.8,-31,-94.4,19.3,63.4,63.7,-2.4,37.8,-59.5,-20.8,-1.165,4.6,-0.525,-25.5,-0},
{49.6,1.6,-17.5,5.4,98.7,-22.3,5,-126.7,102.9,-4.1,-39.5,-3.2,-8.2,-1,27.7,-3.9,87.1,-44.2,8.6,78.7,34.5,53.2,-31,-94,22.1,58.3,60.8,2.5,29,-62.8,-20.7,-1.155,4.6,-0.525,-25.4,0},
{49.1,1.5,-17.4,8.4,98.2,-22.3,5.1,-125.9,95.7,-5.8,-39.6,-3,-3.4,-1.2,27.4,-3.8,86.5,-43.8,8.9,68.9,34.8,53.1,-30.9,-93.8,27.4,41.7,56.9,12.7,11.5,-69.2,-20.5,-1.143,4.4,-0.518,-25.1,0.1},
{47.9,1,-17.8,12.1,97.9,-23,5.5,-124.8,86.1,-9.3,-43.1,-3,2.4,-1.4,26.9,-3.5,85.8,-43.6,10.1,52.2,36.1,53.5,-30.5,-94.2,35.4,15.3,54.9,27.9,-13,-76.3,-20.2,-1.125,3.8,-0.5,-24.6,0.3},
{46.4,0.2,-18.8,16.4,97.8,-24.4,6.2,-123.4,79.3,-13.3,-49.5,-3,7.9,-1.6,26.1,-2.8,84.9,-43.3,11.9,31.7,38,54.4,-29.8,-94.9,46.1,-3,54.5,42.7,-37.4,-79.9,-19.6,-1.103,2.8,-0.473,-24,0.5},
{44.5,-0.7,-20.2,19.7,97.6,-26.5,7,-121.7,75.2,-16.6,-56,-2.9,11.7,-1.7,25.3,-1.9,83.8,-42.9,14.1,14.7,40.3,55.3,-29,-95.8,57.8,-13.1,55.2,53.5,-55.2,-80.4,-18.9,-1.077,1.5,-0.439,-23.1,0.7},
{42.4,-1.9,-22.1,20.8,97.4,-29.3,8.1,-119.8,72.2,-18.5,-61.4,-3,13.8,-1.7,24.2,-0.6,82.2,-42,16.4,5.8,42.8,55.7,-27.9,-96.6,68.4,-23.5,57.2,61.2,-65.5,-80.7,-18.2,-1.047,-0.2,-0.4,-22.2,0.9},
{40.2,-3.1,-24.5,21.4,97.1,-32.7,9.4,-117.5,69.8,-19.3,-64.8,-3.1,15.3,-1.8,23.1,1.1,80.1,-40.5,18.5,3.1,45,55.3,-26.6,-97.1,73.5,-29.9,58.5,65.6,-70.4,-80.9,-17.3,-1.012,-2.1,-0.36,-21.2,0.9},
{38,-4.3,-27.1,22,96.7,-36.6,10.9,-115,67.8,-19.3,-67,-3.1,16.9,-1.7,21.9,3.1,77.3,-38.2,19.9,2.8,46.7,53.7,-25.1,-97.3,73.8,-31.2,58.9,68.2,-72.9,-81,-16.4,-0.972,-4.5,-0.318,-20.1,0.8},
{35.9,-5.5,-30.1,22.4,96.2,-41,12.6,-112.2,66.3,-19,-68.7,-3.1,18.1,-1.7,20.7,5.7,73.9,-35.2,20.4,3,47.8,50.9,-23.4,-96.9,73,-31,58.9,70.3,-74.9,-80.9,-15.5,-0.928,-7.1,-0.278,-19,0.4},
{34,-6.5,-33.4,22.6,95.8,-46,14.5,-109.2,65.1,-18.5,-70.4,-3.1,19.1,-1.7,19.5,8.7,70,-31.9,20.1,4.1,48.2,47,-21.5,-95.8,72.3,-30.1,59.5,72.3,-76.9,-80.8,-14.6,-0.881,-10,-0.241,-17.8,-0.2},
{31.8,-7.5,-37.8,22.8,95.5,-52.8,17.1,-105.5,64,-18.1,-72,-3.1,20,-1.7,18,13,64.8,-27.9,18.7,6.4,48.1,41.5,-18.9,-93.8,72.2,-28.9,60.8,74.4,-79.4,-80.9,-13.5,-0.82,-14,-0.203,-16.5,-1.3},
{29.2,-8.5,-43,22.8,95.8,-60.9,20.1,-100.9,63.3,-17.6,-73.5,-3.2,20.6,-1.7,16.4,18.2,58.8,-23.8,16.4,8.8,47.5,35,-15.9,-90.7,71.8,-26.1,62.1,76.6,-82.2,-80.7,-12.3,-0.75,-18.7,-0.161,-15.1,-2.8},
{26.1,-9.5,-48.1,22.6,96.9,-69.3,23.3,-95.9,62.5,-17.2,-74.8,-3.2,21,-1.7,14.8,23.7,52.8,-20.2,13.9,11.6,46.7,28.6,-12.7,-87,72.1,-23.1,63.2,79.1,-85.3,-80.2,-11.1,-0.678,-23.5,-0.119,-13.6,-4.3},
{25.5,-7.9,-47.8,22.2,94.6,-71.8,26.4,-90.5,61.7,-16.8,-75.8,-3.3,21.3,-1.8,13.2,29,46.9,-17.2,11.4,14.7,45.8,22.8,-9.6,-82.6,74.1,-22.4,63.8,81.7,-88.1,-80.2,-9.9,-0.606,-28.3,-0.076,-12.1,-5.8},
{25.2,-4.7,-44.6,21.8,89.8,-71.8,30.1,-83.3,61,-16.5,-76.4,-3.4,21.4,-1.8,11.2,35.3,39.8,-14.2,8.5,16.5,44.3,16.5,-5.9,-76.6,75.9,-25.6,62.9,82.9,-88.7,-80.1,-8.4,-0.52,-34,-0.023,-10.2,-7.6},
{23.8,-1.8,-41.7,21.5,85.4,-71.8,33.5,-75.9,60.5,-16.2,-77,-3.5,21.6,-1.8,9.4,41.1,33.4,-12.1,6.2,17,42.6,11.5,-2.5,-70.3,77,-30.8,61.2,83,-87.9,-79.8,-7,-0.442,-39.2,0.024,-8.6,-9.1},
{22.4,-0.3,-40.1,21.3,83.1,-71.8,35.2,-71.7,60,-16,-77.2,-3.5,21.6,-1.9,8.4,44.1,30,-11.1,5.2,18.3,41.6,9.1,-0.8,-66.6,78.2,-32.6,60.7,83.8,-88.5,-80.1,-6.3,-0.401,-41.9,0.049,-7.7,-10},
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,-0.4,-42,0.05,-7.7,-10},
}},
["GROUND_SLAM@Warhammer"] = { base = "GROUND_SLAM", dur = 1.248, set = {activeStart = 0.48, }, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,-0.4,-42,0.05,-7.7,-10},
{22.6,-1.9,-41.1,21.3,85,-71.8,34.1,-74.3,60.1,-16.1,-77.2,-3.5,21.6,-1.8,8.9,42.3,31.9,-11.2,5.7,17.6,43,10.2,-1.9,-69.6,78.2,-33.6,60.4,83.5,-87.8,-80.1,-6.7,-0.432,-40.2,0.053,-8.1,-9.6},
{22,-6.6,-43.6,21.8,90.2,-71.8,31.3,-80.7,61.3,-16.5,-77.1,-3.4,21.4,-1.8,10.1,37.6,37,-11.8,7.6,14.6,46.6,13.8,-4.7,-77.2,76.5,-35.2,58.9,81.4,-85,-77.7,-7.6,-0.511,-35.8,0.061,-9.2,-8.5},
{18.5,-13.6,-46.4,23.2,97.5,-71.8,27.5,-87.9,63.6,-17.1,-76.4,-3.1,21.1,-1.7,11.7,31.5,43.5,-12.9,11,10.6,51.3,19.8,-8.5,-86.2,73.2,-35.7,54.7,78.6,-80.1,-71.3,-8.7,-0.615,-29.9,0.072,-10.7,-7.1},
{12.3,-21.6,-48.5,25.2,105.1,-71.8,23.6,-94.1,66.7,-17.7,-74.2,-2.6,20.8,-1.5,13.2,25.3,50,-14.5,15.9,6.4,56.1,28,-12.4,-94.5,68.7,-37.1,47.8,76.5,-71.9,-61,-9.9,-0.721,-24,0.082,-12.1,-5.7},
{8.8,-25.2,-46.5,27.3,109.1,-67.8,20.4,-98.4,69.8,-18.1,-70.3,-2.1,20.2,-1.3,14.6,20,55.7,-16.8,22,4.4,60.9,37.4,-15.6,-101.2,64.9,-39.2,40.2,78.3,-58.1,-46.1,-11,-0.81,-19,0.091,-13.4,-4.5},
{11.3,-21.3,-36.3,29,108.7,-53.7,16.6,-102.6,73.1,-18,-64.2,-1.7,18.9,-1.2,16.2,14,63.1,-21.3,33.1,5.9,68.2,53.2,-19.4,-108.3,63.8,-40.4,37.1,82.9,-36.9,-24.4,-12.1,-0.913,-13.3,0.101,-14.8,-3.2},
{11.9,-17.4,-25.8,30.2,110.3,-39.6,12.8,-105.9,76.6,-17.4,-56.8,-1.3,16.8,-1.2,17.8,7.7,74.9,-28.5,45.8,6.9,76,71.8,-23.2,-115.2,68,-40.4,42.5,83.9,-11.5,2,-13.3,-1.019,-7.3,0.112,-16.3,-1.7},
{11.1,-13.6,-17.1,29.9,112.7,-28.1,9.6,-107.9,79.7,-16.8,-50.1,-1.2,13.7,-1.2,19.1,2.7,85,-29.9,42.2,4.5,73.5,71.8,-26.4,-120.3,76.3,-39.1,52.6,74.7,15,22.7,-14.3,-1.105,-2.5,0.12,-17.5,-0.6},
{10.3,-11.3,-12.7,26,114.3,-22.2,8.1,-108.7,81.7,-16.4,-44.8,-2,9.2,-1.2,19.7,0.1,90.2,-30.9,40.2,2.7,71.9,71.8,-27.9,-122.8,82.1,-35.8,60,56.9,38.3,29.6,-14.8,-1.148,-0.1,0.125,-18.1,-0},
{10.6,-11,-12.5,19.8,113.7,-21.9,8,-108.6,81.6,-16,-42.2,-3.4,4.7,-1.3,19.5,0,89.7,-30.8,40.2,2.7,71.8,71.8,-28,-122.4,81,-31.9,61.2,43.5,51.5,26.5,-14.6,-1.135,0,0.123,-17.8,-0},
{12,-10.2,-12.4,15.3,110.9,-21.4,8,-108,80.5,-15.5,-41.9,-4.4,2,-1.4,18.4,0,87,-30.4,40.4,2.7,71.4,71.8,-28,-120.1,77.6,-29.5,60,39,56,22.3,-13.8,-1.076,0,0.115,-16.9,-0},
{14.2,-9,-12.1,12.9,106.3,-20.6,8,-106.9,79.8,-15,-42.3,-5,0.3,-1.4,16.6,0,82.7,-29.8,40.6,2.7,70.6,71.8,-28,-116.2,75.6,-28.4,59.5,38,57.4,19.7,-12.5,-0.979,0,0.101,-15.2,-0},
{-0,-0,0,10.4,100.2,-19.4,8,-105.2,79.3,-14.5,-43,-5.3,-1.9,-1.4,14.3,0,-0,-0,0,2.7,69.3,71.8,-28,-111,73.9,-27.3,59.1,38.2,58.4,17.2,-10.7,-0.851,0,0.084,-13.1,-0},
{-0,-0,0,8.3,93,-18,8,-102.8,79.1,-14.4,-43.8,-5.1,-4,-1.4,11.6,0,-0,-0,0,2.7,65.4,68.1,-28,-104.4,72.7,-26.2,59,38.7,59.2,15.2,-8.7,-0.699,0,0.063,-10.6,-0},
{-0,-0,0,6.6,85,-16.4,8,-99.6,79.2,-14.4,-44.9,-4.5,-6.2,-1.5,8.5,0,-0,-0,0,2.7,53.6,52.6,-28,-96.7,72.1,-25.6,59,39.6,60.6,14.5,-6.4,-0.53,0,0.04,-7.8,-0},
{-0,-0,0,4.4,76.5,-14.8,8,-95.6,79.5,-14.2,-46.8,-3.1,-9.3,-1.8,5.3,0,-0,-0,0,2.6,43.8,42.2,-28,-88,71.4,-24.7,59.4,41,63.9,14.4,-4,-0.351,0,0.015,-4.8,-0},
{-0,-0,0,3.2,67.9,-13.2,8,-91,80,-13.8,-48.9,-1.7,-11,-2,2,0,-0,-0,0,2.6,34.5,34.1,-28,-78.2,71,-22.9,60.4,42.5,69,14.9,-1.5,-0.17,0,-0.01,-1.8,-0},
{-0,-0,0,3.5,59.5,-11.6,8,-85.8,81.4,-13.9,-52,-0.9,-10.8,-2.1,-1.2,0,-0,-0,0,2.7,25.1,27.4,-28,-67.3,69.4,-17.7,62.2,45.8,76.7,17.6,0.9,0.009,0,-0.034,1.1,-0},
{-0,-0,0,6.7,51.5,-10.3,8,-80.3,84.4,-14.8,-58.2,-0.3,-10,-2.1,-4.3,0,-0,-0,0,3.5,15.7,21.5,-28,-55.3,64.2,-9.2,64,52,85.1,25.7,3.2,0.178,0,-0.057,3.9,-0},
{-0,-0,0,16.1,44.1,-9.1,8,-74.7,86,-16.8,-65.5,1.6,-6.9,-2.1,-7.1,0,-0,-0,0,9.5,5.7,16.1,-28,-41.7,56.5,-1.6,63.8,55.6,89.3,38,5.3,0.331,0,-0.078,6.5,-0},
{-0,-0,0,27.4,37.7,-8.1,8,-69.4,84.3,-19.4,-70.2,4.4,-1.7,-2.1,-9.4,0,-0,-0,0,21.3,-5.6,10.5,-28,-25.1,49.7,4.4,60.7,52.5,89.9,47.6,7.1,0.462,0,-0.096,8.7,-0},
{-0,-0,0,33,32.5,-7.3,8,-64.8,82.3,-20.2,-71.5,5.6,1.9,-2.1,-11.3,0,-0,-0,0,31.4,-19,4.3,-28,-3.6,46.8,9.1,56.3,47.2,89.7,52,8.5,0.566,0,-0.111,10.4,-0},
{-0,-0,0,34.1,28.9,-6.8,8,-61.4,81.8,-19.3,-71.7,5.2,2.4,-2.1,-12.6,0,-0,-0,0,36,-19.9,4.2,-28,-3.6,48.3,9.6,51.6,43.3,89.7,55.4,9.4,0.636,0,-0.12,11.5,-0},
{-0,-0,0,33.7,27.3,-6.6,8,-59.8,82.1,-18,-72,4.4,1.2,-2.1,-13.2,0,-0,-0,0,36.5,-20.3,4.1,-28,-3.6,52.1,5.1,46.9,40.9,89.9,60.3,9.9,0.668,0,-0.125,12.1,-0},
{-0,-0,0,33,27,-6.5,8,-59.3,82.9,-16.7,-72.1,3.6,-0.2,-2.1,-13.2,0,-0,-0,0,34.2,-20.3,4.1,-28,-3.6,57,-1.5,43.3,40.4,90.1,65.5,9.9,0.673,0,-0.125,12.1,-0},
{-0,-0,0,32.9,26.2,-6.4,8,-57.9,83.9,-15,-72.1,2.9,-1.6,-2,-13.2,0,-0,-0,0,31.3,-20.2,4.1,-28,-3.6,60.9,-3.7,42.5,41.8,88.7,67,9.9,0.686,0,-0.125,12.1,-0},
{-0,-0,0,33.2,25.2,-6.2,8,-56.2,84.9,-13.3,-72.1,2.3,-2.5,-2,-13.2,0,-0,-0,0,29.5,-20.1,4,-28,-3.6,61.8,2,44.2,45.3,85.3,62.8,9.9,0.7,0,-0.125,12.1,-0},
{-0,-0,0,33.6,24.7,-6,8,-55.1,85.6,-12.1,-72,1.8,-2.8,-2,-13.2,0,-0,-0,0,29.5,-20.1,4,-28,-3.6,58.7,13.9,47.3,53,78.3,53.7,9.9,0.709,0,-0.125,12.1,-0},
{-0,-0,0,33.9,25,-6,8,-54.1,86.6,-11.5,-71.8,1.4,-2.9,-2,-12.7,0,-0,-0,0,31.5,-19.9,4.1,-28,-3.6,52.8,28.5,51,63.9,68.2,41.9,9.5,0.701,0,-0.13,11.6,-0},
{-0,-0,0,33.2,26.6,-5.9,8,-50.9,87.9,-12.1,-71.4,1,-2.9,-1.9,-10.5,0,-0,-0,0,32.9,-19,4.2,-28,-3.6,49.6,38.6,52.4,71.2,61.7,34.4,7.9,0.66,0,-0.152,9.6,-0},
{-0,-0,0,31.8,29.3,-5.8,8,-46.7,89.6,-13.8,-70.9,0.4,-2.7,-1.9,-7.2,0,-0,-0,0,32,-17.7,4.5,-28,-3.6,51.2,43.9,50.8,74.1,60.2,32,5.4,0.588,0,-0.185,6.6,-0},
{-0,-0,0,30.6,33.1,-5.9,8,-43.7,91.8,-15.9,-70,0,-2.3,-1.9,-3.1,0,-0,-0,0,29.6,-16.2,4.8,-28,-3.6,56,48.5,48.1,75.8,60.2,30.5,2.3,0.485,0,-0.226,2.8,-0},
{-0,-0,0,30,38.8,-6.4,8,-44.5,94.8,-16.8,-68.8,-0.2,-2.2,-1.9,1.3,0,-0,-0,0,26.9,-14.7,5.1,-28,-3.6,64,51.7,44.8,75.6,61.1,28.4,-1,0.352,0,-0.268,-1.2,-0},
{-0,-0,0,34.8,46.8,-7.4,8,-51.6,99.6,-14,-67.7,0.1,-2.3,-1.9,5.4,0,-0,-0,0,26.3,-13.5,5.5,-28,-3.6,75.3,52,41.7,64.7,60.9,25.7,-4.1,0.192,0,-0.307,-5,-0},
{-0,-0,0,48.7,55.9,-9.2,8,-63.2,103.9,-12.4,-64.6,1,-1.9,-1.9,9,0,-0,-0,0,31.9,-13.1,5.9,-28,-3.6,83.7,50.9,43.2,38.6,61.4,23.9,-6.8,0.013,0,-0.339,-8.3,-0},
{-0,-0,0,55.5,64.8,-11.4,8,-76.1,111.7,-18.7,-54.6,1.5,-2.2,-2,12.3,0,-0,-0,0,44.6,4.6,15.3,-28,-34.4,85.8,50.5,50.6,7.1,65.5,20.4,-9.2,-0.18,0,-0.368,-11.3,-0},
{-0,-0,0,44.5,74.4,-14.7,8,-90.5,126.3,-26.6,-42.6,0.8,-3.4,-2.1,15.9,0,52.9,-21.6,2.1,60.1,17.9,24.5,-28,-57.7,87.9,51.7,53.8,-20.4,68.1,11.6,-11.9,-0.41,0,-0.399,-14.6,-0},
{-0,-0,0,30.9,85.1,-20.3,8,-106.4,137.9,-29.6,-39.3,-0.5,-3.8,-2,20.4,0,67.1,-28.7,6.3,72,28.6,35.6,-28,-77.1,93.3,55.9,47.5,-37.4,66.9,0.7,-15.3,-0.699,0,-0.437,-18.7,-0},
{47.8,-0.5,-25.2,23.4,98.1,-32.3,8,-123.9,142.7,-30.3,-41.9,-1.6,-4,-2,26.3,0,83,-42.1,11.7,78.4,37.8,51.8,-28,-93.9,98.9,60.5,39.1,-43.7,65.7,-7.2,-19.7,-1.068,0,-0.488,-24.1,-0},
{49.6,-0.7,-29.2,17.2,101,-36.4,8,-127.5,144.4,-31.3,-43.4,-2.1,-4.3,-2,27.6,0,86.3,-46,12.9,84.6,39.5,56,-28,-96.8,98.5,64.2,34.5,-44.4,68.2,-13.8,-20.7,-1.15,0,-0.5,-25.3,-0},
{49.5,-0.8,-29.2,9.9,101.1,-36.4,8,-127.4,143.5,-32.5,-42.7,-2.7,-5,-1.9,27.6,0,86.3,-46,13,95.4,39.6,56.2,-28,-96.8,89.4,72.2,30.9,-39.7,76.5,-25.4,-20.7,-1.15,0,-0.498,-25.3,-0},
{49.3,-0.9,-29.1,3.5,101.2,-36.4,8,-127.4,139.6,-33,-39.8,-3.4,-6.6,-1.8,27.6,0,86.4,-46.1,13.2,108.9,39.8,56.4,-28,-97,74.9,86.7,25.3,-27.6,90,-43.4,-20.7,-1.15,0,-0.496,-25.3,-0},
{49.1,-1,-29.1,3,101.4,-36.3,8,-127.4,121.3,-33.8,-36.1,-7.1,-2.5,-1.6,27.6,0,86.4,-46.2,13.4,106.6,40.1,56.6,-28,-97.1,56,72.3,82.4,-73.6,90.1,-81.8,-20.7,-1.15,0,-0.493,-25.3,-0},
{48.5,-3.3,-34.8,3,106.6,-42.3,8,-131.6,117.7,-34.7,-36.8,-8,-0.2,-1.6,28.4,0,90.3,-51.4,16.3,104.8,43.2,63.3,-28,-100.8,58,67.4,81.6,-74.6,90,-81.9,-21.3,-1.22,0,-0.489,-26,-0},
{36.2,-21.3,-56.8,4.4,121.7,-66.9,8,-140.4,118.4,-34,-37.1,-8.1,1.4,-1.6,30.2,0,99.5,-59.9,18.1,104.4,45.1,71.8,-28,-107.6,57.6,69.4,81.9,-75.2,89.9,-81.7,-22.7,-1.374,0,-0.485,-27.7,-0},
{29.9,-30.3,-59.8,5.4,125.9,-71.8,8,-143.1,118.2,-33.8,-37.4,-8.3,3.5,-1.6,30.8,0,102.3,-60.9,16.8,103.9,43.9,71.8,-28,-109.8,57.4,70,82.2,-76.7,89.2,-81.7,-23.1,-1.423,0,-0.481,-28.2,-0},
{30.6,-27.6,-59.6,6.2,124.3,-70.9,8,-141.1,117.6,-33.5,-37.6,-8.6,5.4,-1.6,30.3,0,100.6,-60,17.9,103.3,45,71.8,-28,-108.7,57.4,69.8,82.3,-79.3,87,-81.7,-22.8,-1.389,0,-0.477,-27.8,-0},
{44.2,-9.7,-43.6,6.6,114.6,-51.9,8,-136.3,116.8,-33.3,-37.6,-9.1,7.1,-1.7,29.3,0,96,-58.1,20.2,102.6,47.2,71.8,-28,-105.5,57.7,69,82.3,-82.4,84.2,-81.7,-22,-1.305,0,-0.472,-26.9,-0},
{46.9,-3.9,-33.1,6.7,106.8,-40.6,8,-130.5,116.4,-33.2,-37.4,-9.6,8.5,-1.7,28.1,0,90.2,-51.5,17.9,101.8,44.9,64.6,-28,-101.4,57.9,68.4,82.3,-84.5,82.1,-81.7,-21.1,-1.208,0,-0.468,-25.8,-0},
{46.9,-1.6,-27.1,6.9,101.2,-34.3,8,-125.6,116.2,-32.8,-37.1,-10.1,9.9,-1.8,27.1,0,85.7,-45.6,14.9,101.1,41.9,57.4,-28,-97.6,58,68,82.5,-85.1,81,-81.8,-20.3,-1.127,0,-0.464,-24.9,-0},
{46.4,-0.7,-24.1,7,98.1,-31.2,8,-122.5,116.1,-32.4,-36.8,-10.7,11.4,-1.9,26.5,0,83.1,-42.6,13.5,100.5,40.3,53.7,-28,-95.2,58.1,67.8,82.6,-85.2,80.5,-81.8,-19.9,-1.078,0,-0.46,-24.3,-0},
{46,-0.6,-23.2,7.3,97.3,-30.3,8,-121.5,116,-32.1,-36.4,-11.2,13,-2.1,26.3,0,82.4,-41.8,13.2,100,40,52.8,-28,-94.5,58.2,67.5,82.6,-85.2,80.1,-81.8,-19.7,-1.063,0,-0.457,-24.1,-0},
{45.9,-0.8,-23.8,7.8,98.2,-30.9,8,-122.2,115.9,-31.8,-36.1,-11.7,14.4,-2.2,26.4,0,83,-42.6,13.8,99.5,40.7,54,-28,-95.3,58.4,67.4,82.6,-85.1,79.8,-81.8,-19.8,-1.075,0,-0.454,-24.2,-0},
{46,-1.4,-25.3,8.2,100.1,-32.5,8,-123.8,115.7,-31.6,-35.8,-11.9,15.4,-2.3,26.8,0,84.5,-44.3,14.9,99.5,41.9,56.3,-28,-96.9,58.7,67.2,82.5,-85.1,79.4,-81.8,-20.1,-1.102,0,-0.452,-24.5,-0},
{45.9,-2.2,-27.1,9.4,102.2,-34.4,8,-125.7,115.2,-30.6,-35,-12.3,17.2,-2.4,27.1,0,86.2,-46.4,16.2,101.4,43.3,59.1,-28,-98.6,59.2,66.6,81.6,-83.9,79,-81.9,-20.3,-1.132,0,-0.451,-24.9,-0},
{45.9,-2.9,-28.8,12,103.9,-36.1,8,-127.2,113.9,-28.4,-33.7,-12.4,19.7,-2.5,27.4,0,87.7,-48.2,17.3,104.6,44.4,61.5,-28,-99.9,59.9,65.3,80.5,-80.1,79.5,-82.1,-20.6,-1.157,0,-0.45,-25.1,-0},
{45.5,-3.6,-30.5,16.6,104.9,-38.1,8.3,-127.7,111.1,-24.6,-32.8,-11.8,22.2,-2.4,27.4,0.4,88.1,-49.1,18.3,104.2,45.4,62.7,-27.7,-100.6,60.8,63.8,80.2,-74.7,80.8,-82.2,-20.6,-1.164,-0.4,-0.445,-25.1,-0.1},
{44.6,-4.5,-33,23.6,104.9,-41.3,9.1,-126.8,106.6,-18.9,-32.1,-9.8,24.2,-2,26.9,1.8,87.1,-48.4,19.5,99,46.5,62.4,-26.9,-100.9,62.4,62.2,80.8,-69.2,81.1,-82.2,-20.2,-1.146,-1.7,-0.43,-24.6,-0.4},
{43.3,-5.5,-35.9,32.5,104.3,-45.3,10.4,-124.7,100.8,-11.8,-31.2,-6.5,24.9,-1.2,26,3.8,84.7,-46.1,20.3,92.1,47.3,60.2,-25.6,-100.6,64.5,60.2,81.5,-64.5,79.1,-82.3,-19.5,-1.107,-3.6,-0.407,-23.8,-0.9},
{41.5,-6.5,-39,33.3,103.5,-49.7,12,-121.7,88.1,-11.6,-31.6,-4,21.4,-0.8,24.7,6.4,81.1,-42.7,20.7,66.8,47.8,56.7,-24,-99.7,64.2,45.2,75.5,-40.9,57,-73.3,-18.6,-1.055,-6.1,-0.378,-22.7,-1.4},
{39.3,-7.6,-42.3,22.9,102.7,-54.6,13.8,-118.3,68.7,-20.9,-37.9,-4,15.6,-1.5,23.4,9.3,76.9,-38.8,20.4,24.4,48.1,52.3,-22.2,-98.5,57.5,14,59.5,6.6,13.1,-53.9,-17.5,-0.996,-8.9,-0.344,-21.4,-2.1},
{36.9,-8.7,-45.7,17.4,102.3,-59.8,15.7,-114.7,58.8,-26.1,-48.6,-4.2,14.6,-2,22,12.5,72.4,-34.8,19.7,3,48.1,47.5,-20.3,-96.9,49.2,-8.3,45.4,40.8,-18.6,-42.5,-16.5,-0.936,-11.9,-0.309,-20.1,-2.8},
{34.2,-10.1,-49.2,20.7,102.4,-65.3,17.6,-111.1,61.1,-24.1,-56.6,-3.4,16.9,-1.8,20.6,15.6,67.9,-31.1,18.7,2.4,48,42.9,-18.4,-95.1,47.4,-16.5,38.8,54.4,-34.2,-43.2,-15.4,-0.879,-14.8,-0.273,-18.9,-3.5},
{31,-11.9,-53.1,24.2,103.4,-71.1,19.5,-107.7,65.2,-21,-62.4,-2.7,18.7,-1.6,19.3,18.6,63.8,-28,17.5,2.5,47.9,38.6,-16.5,-93.3,51.1,-22.6,36.9,63.6,-48.2,-47.6,-14.5,-0.827,-17.7,-0.239,-17.7,-4.2},
{30.8,-11.2,-52.3,25.8,101.7,-71.8,21.2,-104.6,66.8,-19,-67.8,-2.5,20.1,-1.5,18.1,21.3,60.2,-25.4,16.3,2.6,47.7,34.9,-14.8,-91.6,55.8,-27,39.2,69.4,-59.5,-52.9,-13.6,-0.783,-20.3,-0.209,-16.6,-4.8},
{30.8,-10.2,-51,26,99.9,-71.8,22.7,-101.8,66.9,-18.2,-71.8,-2.4,20.8,-1.4,17.1,23.8,56.9,-23.2,15.1,3,47.5,31.6,-13.3,-89.8,59.8,-28.5,43.5,72.3,-67.7,-57.4,-12.8,-0.743,-22.6,-0.181,-15.7,-5.4},
{30.7,-9,-49.6,25.5,97.7,-71.8,24.4,-98.5,66.5,-17.7,-74.3,-2.6,21.1,-1.5,15.9,26.6,53.3,-21,13.7,4.1,47.2,28,-11.6,-87.6,62.9,-28.4,47.7,73.9,-73.4,-61,-11.9,-0.698,-25.3,-0.149,-14.6,-6},
{30.3,-7.7,-48,24.8,95.3,-71.8,26.3,-94.6,65.7,-17.4,-75.7,-2.7,21.2,-1.5,14.7,29.6,49.3,-18.8,12.1,6.1,46.7,24.2,-9.7,-84.8,65.7,-28.7,51.1,75.2,-77.2,-64.5,-11,-0.648,-28.1,-0.115,-13.4,-6.7},
{29.5,-6.2,-46.3,24,92.8,-71.8,28.2,-90.4,64.6,-17.2,-76.5,-2.9,21.3,-1.6,13.3,32.7,45.3,-16.8,10.5,8.3,45.9,20.5,-7.8,-81.7,68.4,-29.8,53.6,76.7,-79.9,-68.2,-10,-0.597,-31.1,-0.08,-12.2,-7.4},
{28.3,-4.7,-44.7,23.1,90.3,-71.8,30,-86,63.3,-16.9,-76.9,-3.1,21.4,-1.7,12.1,35.7,41.3,-15.1,8.9,10.7,45,17.2,-6,-78.2,71.4,-31.6,56,78.4,-82.1,-72,-9,-0.546,-33.9,-0.046,-11.1,-8.1},
{26.8,-3.3,-43.2,22.3,87.9,-71.8,31.7,-81.6,62,-16.6,-77.2,-3.3,21.4,-1.8,10.9,38.4,37.6,-13.6,7.6,13.1,44.1,14.3,-4.3,-74.7,74.2,-33.1,58.2,80.1,-84.1,-75.8,-8.2,-0.499,-36.5,-0.015,-10,-8.7},
{25.2,-2,-41.9,21.7,85.9,-71.8,33.2,-77.6,60.9,-16.3,-77.2,-3.4,21.5,-1.8,9.9,40.8,34.4,-12.5,6.5,15.3,43.1,12,-2.8,-71.5,76.3,-34,59.7,81.7,-85.9,-78.7,-7.4,-0.458,-38.8,0.012,-9,-9.2},
{23.7,-1,-40.9,21.3,84.3,-71.8,34.4,-74.3,60.2,-16.1,-77.2,-3.5,21.6,-1.8,9.1,42.7,31.9,-11.7,5.7,17,42.3,10.4,-1.6,-68.8,77.7,-33.8,60.6,83,-87.4,-80.1,-6.8,-0.426,-40.6,0.033,-8.3,-9.7},
{22.7,-0.4,-40.3,21.2,83.3,-71.8,35.1,-72.2,59.9,-16,-77.2,-3.6,21.7,-1.9,8.6,43.8,30.3,-11.2,5.3,18.6,41.7,9.4,-0.9,-67,78.5,-32.7,60.7,84.2,-88.8,-80.4,-6.4,-0.406,-41.7,0.046,-7.8,-9.9},
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,-0.4,-42,0.05,-7.7,-10},
}},
["AIR_DIVE@Warhammer"] = { base = "AIR_DIVE", dur = 0.884, set = {}, k = {"LAnklePitch","LAnkleRoll","LAnkleYaw","LElbow","LHipPitch","LHipRoll","LHipYaw","LKnee","LShPitch","LShRoll","LShYaw","LWristPitch","LWristRoll","LWristYaw","NeckPitch","NeckYaw","RAnklePitch","RAnkleRoll","RAnkleYaw","RElbow","RHipPitch","RHipRoll","RHipYaw","RKnee","RShPitch","RShRoll","RShYaw","RWristPitch","RWristRoll","RWristYaw","RootPitch","RootY","RootYaw","RootZ","WaistPitch","WaistYaw"}, v = {
{-0,-0,0,39.7,80.7,-9.2,8,-97.6,76.5,-40.5,-73.9,85,86.5,-79.7,10.6,0,-0,-0,0,54.2,64.4,71.8,-28,-116.5,62.6,49.4,27.9,85,-31.6,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.8,80.7,-9.2,8,-97.6,76.1,-41.2,-73.9,85,85.7,-79.9,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.5,49.7,27.9,85,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.4,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.9,85,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.4,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.9,-41.4,-73.9,85,85.3,-80,10.6,0,-0,-0,0,54.3,64.4,71.8,-28,-116.5,62.4,49.8,27.8,84.9,-31.8,-41,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.9,80.7,-9.2,8,-97.6,75.8,-41.7,-74,85,85.2,-80,10.6,0,-0,-0,0,54.1,64.4,71.8,-28,-116.5,62.5,51.4,27.6,85,-32.6,-42.1,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,40.1,80.7,-9.2,8,-97.6,75.4,-42.4,-74,85,84.7,-80.1,10.6,0,-0,-0,0,52.3,64.4,71.8,-28,-116.5,63.3,59.8,26.3,85,-37,-47.1,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,40.2,80.7,-9.2,8,-97.6,75.2,-42.9,-73.9,85,84.3,-80.1,10.6,0,-0,-0,0,48.2,64.4,71.8,-28,-116.5,65,75.2,25.3,85,-46.7,-55.4,-8,0.108,0,0,-9.7,-0},
{-0,-0,0,39.8,80.3,-9.2,8,-96,75.3,-43.2,-73.8,85,84.2,-80.1,10.7,0,-0,-0,0,44.1,64.1,70,-28,-115.1,66.2,87.1,26.4,82.9,-58.4,-61.3,-8,0.117,0,0.005,-9.8,-0},
{-0,-0,0,39.7,78.7,-9,8,-90.5,75.1,-44.3,-73.6,84.9,83.8,-80.2,11.1,0,-0,-0,0,42.3,60.5,60.2,-28,-109.9,66.6,90.5,27.9,77.3,-68.7,-63.2,-8.3,0.142,0,0.019,-10.1,-0},
{-0,-0,0,39.7,76.2,-8.6,8,-82.3,74.9,-45.9,-73.4,84.9,83.5,-80.2,11.7,0,-0,-0,0,41.8,56.5,50.6,-28,-102.2,66.6,90.4,28.4,71,-76.5,-63.6,-8.7,0.169,0,0.036,-10.7,-0},
{-0,-0,0,39.5,73.3,-8.2,8,-73.2,75.1,-47.8,-72.9,84.9,83.4,-80.2,12.5,0,-0,-0,0,41.8,52.2,42.7,-28,-93.1,66.5,90.3,28.6,66,-82.1,-63.9,-9.4,0.184,0,0.05,-11.5,-0},
{-0,-0,0,39.2,70.8,-7.9,8,-65.1,75.9,-47.9,-72.4,84.9,83.5,-80.1,13.6,0,-0,-0,0,42.3,48.1,37,-28,-84.2,66.2,90.3,28.7,61.6,-86.8,-65,-10.2,0.172,0,0.054,-12.5,-0},
{-0,-0,0,39,70,-8,8,-60.6,77.9,-44.5,-72,84.8,84,-80.1,14.9,0,-0,-0,0,43.7,44.8,33.5,-28,-77.6,66.1,90.2,28.7,58.3,-89.4,-68.1,-11.2,0.122,0,0.041,-13.7,-0},
{-0,-0,0,40.1,72.2,-8.8,8,-62.7,80.5,-37,-71.7,84.8,83.8,-80.1,16.4,0,-0,-0,0,43.7,43.6,33,-28,-75.3,67,90,29.3,56.6,-90.1,-73.5,-12.3,0.023,0,0.008,-15.1,-0},
{-0,-0,0,43.4,77.3,-10.5,8,-71.3,82,-29.1,-71.3,84.9,82.5,-80,18.1,0,-0,-0,0,44.4,44.4,35.4,-28,-78.1,63.9,84.6,36.3,52,-90.2,-79,-13.6,-0.126,0,-0.047,-16.6,-0},
{-0,-0,0,46.2,83.8,-13,8,-83.5,82.7,-26.1,-71,84.9,81.9,-80,19.9,0,-0,-0,0,53.2,46.3,40.2,-28,-84,53.8,70.2,49,38.4,-90.2,-81.2,-14.9,-0.317,0,-0.119,-18.3,-0},
{-0,-0,0,53.9,91.3,-17.1,8,-98.1,82.2,-22.9,-71.5,84.9,80.3,-79.9,22.2,0,-0,-0,0,65,48,47.3,-28,-91.1,46.8,54.8,58.4,16.5,-89.8,-81.1,-16.6,-0.563,0,-0.213,-20.3,-0},
{-0,-0,0,68.7,99,-24.7,8,-114.4,80,-17.1,-72.4,84.9,76.6,-79.7,25.1,0,-0,-0,0,70.5,48.1,56.3,-28,-97.5,46.5,46.5,63.9,-5.3,-89.5,-80.7,-18.8,-0.88,0,-0.334,-23,-0},
{44.9,-3.1,-28,77.2,104.3,-35.4,8,-126.5,78.9,-13.8,-72.3,84.9,74.9,-79.9,27.6,0,87.5,-48.2,18.2,73.9,45.7,62.2,-28,-100.2,45,42.4,67.5,-18.5,-89.9,-80.4,-20.7,-1.15,0,-0.437,-25.3,-0},
{44.8,-3.2,-28,76.8,104.4,-35.3,8,-126.5,79.4,-13,-71.3,84.9,76.5,-80,27.6,0,87.6,-48.3,18.4,78.5,45.9,62.4,-28,-100.3,41.4,38.6,69.3,-24,-90.2,-80.4,-20.7,-1.15,0,-0.436,-25.3,-0},
{44.5,-3.3,-27.9,72.9,104.6,-35.3,8,-126.5,81.3,-12.3,-70.2,83.5,81.1,-80.1,27.6,0,87.7,-48.5,18.7,80.6,46.3,62.8,-28,-100.5,40.5,34.4,68.9,-25.2,-90.2,-80.4,-20.7,-1.15,0,-0.432,-25.3,-0},
{44.2,-3.5,-27.8,64,104.8,-35.2,8,-126.4,86.1,-11.3,-68.4,79.6,90,-80.1,27.6,0,87.8,-48.7,19.2,80.4,46.8,63.3,-28,-100.8,43.3,28.3,65.7,-23.6,-90.2,-80.3,-20.7,-1.15,0,-0.427,-25.3,-0},
{43.8,-3.7,-27.7,17.6,105.1,-35.1,8,-126.3,95.4,-3.9,-57.6,84.9,89.9,-80.4,27.6,0,87.9,-48.9,19.7,41.8,47.4,63.9,-28,-101.1,60.1,-8.8,60.1,8.6,-82.5,-78.2,-20.7,-1.15,0,-0.422,-25.3,-0},
{39.3,-12.6,-40.5,12.3,117.8,-49.4,8,-135.2,92.9,-1.1,-53.1,84.3,90,-80.1,29.5,0,98.2,-56.8,21.7,31.6,49.3,71.8,-28,-108.7,61.8,-15.2,58,6.9,-85.1,-80.5,-22.1,-1.306,0,-0.416,-27,-0},
{25,-31.6,-54.1,11.6,129.1,-67.3,8,-140.5,93,-1.1,-52.8,84,90,-80.1,30.7,0,104.1,-58.9,19.3,28,47,71.8,-28,-113,62.9,-15,57.8,6.4,-88,-80.2,-23,-1.403,0,-0.411,-28.1,-0},
{24.7,-31.7,-53.6,11.1,129.4,-67,8,-140.5,92.9,-1,-52.4,83.8,90,-80.1,30.7,0,104.3,-58.8,19.4,25.2,47.2,71.8,-28,-113.3,64,-15.2,57.6,6.7,-89,-80.1,-23,-1.404,0,-0.407,-28.1,-0},
{35.6,-17.2,-43.7,10.5,121.9,-53.5,8,-136.9,92.8,-0.8,-52.1,83.6,90,-80.1,29.9,0,100.7,-57.2,21.2,23.6,49,71.8,-28,-110.9,64.5,-15.9,57.3,6.8,-89.2,-80.2,-22.4,-1.34,0,-0.403,-27.4,-0},
{40.6,-8.8,-34.3,9,113.7,-42.5,8,-131.7,92.8,-0.7,-51.9,83.7,90,-80.1,28.8,0,95.3,-55.2,23.4,21.2,51.2,71.8,-28,-107,65.8,-17.7,57.1,7.3,-89.8,-80.3,-21.6,-1.249,0,-0.401,-26.4,-0},
{42.1,-4.9,-28,6.7,107.1,-35.6,8,-126.7,93.3,-0.9,-51.8,84.2,89.9,-80.1,27.8,0,89.6,-51.5,23,16.9,50.9,68.6,-28,-103,68.8,-20.4,57.1,9.3,-90.1,-80.4,-20.8,-1.164,-0,-0.4,-25.5,-0},
{41.8,-3.6,-25.9,4.6,102.6,-33.6,8.6,-122.3,93.6,-1.1,-51.7,84.6,89.3,-80.1,26.7,0.9,84.6,-45.2,19.7,13.1,47.7,60.6,-27.4,-99.8,71.3,-22.5,57.1,11.3,-90.1,-80.4,-20,-1.09,-0.9,-0.391,-24.4,-0.2},
{40.8,-3.7,-27.3,3.5,100,-35.9,9.9,-118.8,93.4,-1.5,-51.3,83.9,87.3,-80.2,25.4,3,80.5,-41.1,18.9,10.2,46.9,55.7,-26.1,-97.8,72.7,-23.8,56.7,12.1,-90.1,-80.3,-19.1,-1.027,-2.9,-0.369,-23.3,-0.7},
{39.3,-4.7,-31.1,3.2,99.1,-41.2,11.7,-116.1,92.6,-2.6,-50.7,79.3,81.8,-80.2,24.2,6,77,-38.1,19.1,7,47.3,52.2,-24.3,-97,74.2,-25,56.3,12.9,-89.6,-80.3,-18.1,-0.978,-5.7,-0.339,-22.1,-1.4},
{37.2,-6.5,-36.6,5.3,99.7,-48.7,13.9,-113.9,90.1,-6.9,-50.5,58.6,61.4,-68.4,22.9,9.5,73.5,-35.2,19.6,4.2,48.3,49.1,-22.1,-96.7,75.3,-25.4,56.3,18.9,-85,-80.4,-17.2,-0.938,-9,-0.304,-21,-2.1},
{34.3,-9.3,-43.5,12.1,101.7,-58,16.1,-111.8,84.3,-13.5,-51.8,24.4,30.9,-38.4,21.6,13.2,69.9,-32.3,19.7,3,49.3,45.5,-19.9,-96.4,74.1,-22.5,57,32.4,-77,-80.6,-16.2,-0.9,-12.5,-0.266,-19.8,-3},
{29.7,-13.5,-51.6,21.4,105,-68.7,18.4,-109.4,77.5,-17.3,-56.9,3.4,17.4,-12.4,20.2,16.8,66,-29.1,19.1,2.9,49.9,41.5,-17.6,-95.7,68.8,-12.5,60.2,48.7,-75.1,-80.7,-15.2,-0.861,-16,-0.229,-18.6,-3.8},
{29,-14.2,-52.7,27.1,104.4,-71.8,20.5,-106.7,72.6,-17.9,-64.5,-1.1,19.1,-3.1,19,20.2,62.1,-26.2,17.9,3.3,50,37.2,-15.5,-94.3,62.4,1.2,66.2,63.1,-81.2,-79.7,-14.2,-0.818,-19.2,-0.195,-17.4,-4.6},
{29.8,-12.8,-51.3,27.6,102.1,-71.8,22.2,-103.7,69.9,-18,-70.5,-2,20.5,-1.5,17.8,23.1,58.4,-23.6,16.4,5.2,49.7,33.3,-13.8,-92.5,61,7.8,70.3,72,-87.4,-77,-13.3,-0.775,-21.9,-0.165,-16.3,-5.2},
{30,-11,-49.7,26.2,99.4,-71.8,24.2,-99.8,67.8,-17.8,-73.3,-2.4,20.8,-1.4,16.4,26.2,54.1,-21,14.4,8.5,48.9,28.8,-11.8,-89.6,64.5,4.6,70,76.4,-89.8,-75.6,-12.3,-0.72,-24.9,-0.133,-15,-5.9},
{29.7,-8.8,-47.9,24.5,96.2,-71.8,26.3,-95,65.5,-17.7,-74.2,-2.8,20.9,-1.6,14.8,29.7,49.3,-18.4,12.3,11.9,47.8,24.1,-9.7,-85.9,68.7,-3,67.9,79.5,-90.1,-77.3,-11.1,-0.657,-28.2,-0.098,-13.6,-6.7},
{28.8,-6.7,-46.1,23.4,92.9,-71.8,28.5,-89.8,63.9,-17.4,-74.9,-3,21,-1.7,13.2,33.2,44.5,-16.2,10.2,12.6,46.4,19.7,-7.5,-81.6,71,-14.2,63.7,80.3,-87.8,-77.1,-9.9,-0.592,-31.5,-0.062,-12.1,-7.5},
{27.3,-4.6,-44.3,23,89.8,-71.8,30.6,-84.4,63.3,-17.1,-76.1,-3.1,21.2,-1.7,11.7,36.6,39.9,-14.3,8.4,11.3,45,16,-5.4,-77.2,71.7,-26.7,58.7,79.2,-83.9,-74.5,-8.8,-0.53,-34.7,-0.028,-10.8,-8.3},
{25.7,-2.9,-42.6,22.3,87.1,-71.8,32.4,-79.5,62.2,-16.6,-76.9,-3.3,21.4,-1.7,10.4,39.5,35.9,-12.9,7,12.5,43.7,13,-3.6,-73.1,73.9,-33.2,58,79.8,-83.7,-75.7,-7.8,-0.477,-37.6,0.003,-9.5,-8.9},
{24.1,-1.5,-41.3,21.6,84.9,-71.8,33.9,-75.4,60.8,-16.3,-77.1,-3.5,21.5,-1.8,9.4,42,32.7,-11.9,6,15.4,42.6,10.9,-2.1,-69.7,76.6,-34.2,59.9,81.9,-86,-79.1,-7,-0.436,-39.9,0.027,-8.6,-9.5},
{22.9,-0.6,-40.4,21.3,83.5,-71.8,34.9,-72.6,60,-16,-77.2,-3.5,21.6,-1.9,8.7,43.6,30.6,-11.3,5.3,17.5,41.8,9.6,-1.1,-67.3,78,-33.7,60.7,83.4,-87.8,-80.3,-6.5,-0.41,-41.4,0.044,-7.9,-9.9},
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.8,-16,-77.2,-3.6,21.7,-1.9,8.4,44.2,29.8,-11.1,5.1,19.1,41.5,9.1,-0.7,-66.4,78.8,-32.3,60.7,84.5,-89.2,-80.4,-6.3,-0.4,-42,0.05,-7.7,-10},
{22.4,-0.2,-40.1,21.1,83,-71.8,35.3,-71.5,59.7,-15.9,-77,-3.6,21.6,-1.9,8.4,44.2,29.8,-11.1,5.1,20.4,41.5,9.1,-0.7,-66.4,79.3,-30.7,60.4,85.3,-90.4,-80.2,-6.3,-0.4,-42,0.05,-7.7,-10},
}},
}
```

### `src/shared/WeaponsController/AnimData/ClipTable.luau` (643 lines)

```luau
--!strict
--!nonstrict
-- Base keyframe clip table for AnimData (augmented at boot by AnimFrames_* modules).
local CLIPS = {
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

return CLIPS
```

### `src/shared/WeaponsController/AnimData/init.luau` (32 lines)

```luau
--!strict
--!nonstrict
-- Thin assembler for modular weapon animation data (AnimDataModules.{PoseLibrary, ClipTable, Sampler}).
local PoseLibrary = require(script:WaitForChild("PoseLibrary"))
local ClipTable = require(script:WaitForChild("ClipTable"))
local Sampler = require(script:WaitForChild("Sampler"))

local AnimData = {}
for k, v in PoseLibrary do
	AnimData[k] = v
end
AnimData.CLIPS = ClipTable

Sampler.attach(AnimData)

local weaponFolder = script
if weaponFolder then
	for _, modName in {
		"AnimFrames_Greatsword",
		"AnimFrames_Warhammer",
		"AnimFrames_Halberd",
		"AnimFrames_TwinKatanas",
	} do
		local mod = weaponFolder:FindFirstChild(modName)
		if mod and mod:IsA("ModuleScript") then
			AnimData.addFrames(require(mod))
		end
	end
end

return AnimData
```

### `src/shared/WeaponsController/AnimData/PoseLibrary.luau` (99 lines)

```luau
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
```

### `src/shared/WeaponsController/AnimData/Sampler.luau` (131 lines)

```luau
--!strict
--!nonstrict
-- Easing, variant resolution, 60 FPS frame loader, and R15 CFrame pose sampler for AnimData.
local Sampler = {}

local function ease(name, t)
	if name == "antic" then return t * t * (2.6 * t - 1.6)
	elseif name == "snap" then return 1 - (1 - t) ^ 3.2
	elseif name == "in" then return t ^ 3
	elseif name == "out" then return 1 - (1 - t) ^ 2.6
	elseif name == "smooth" then return t * t * (3 - 2 * t) end
	return t
end

function Sampler.attach(AnimData)
	function AnimData.resolve(weaponId, name)
		local v = AnimData.VARIANTS[weaponId]
		return v and v[name] or name
	end

	function AnimData.addFrames(module)
		for name, frames in module do
			local clip = if frames.base then table.clone(AnimData.CLIPS[frames.base]) else {}
			clip.frames = frames
			if frames.dur then clip.dur = frames.dur end
			if frames.set then
				for key, value in frames.set do clip[key] = value end
			end
			AnimData.CLIPS[name] = clip
		end
	end

	-- p = 0..1 dari durasi clip. Hasil: tabel pose (derajat / stud)
	function AnimData.sample(clipName, p)
		local clip = AnimData.CLIPS[clipName]
		if not clip then return nil end
		local keys = clip.keys
		local t = math.clamp(p, 0, 1) * clip.dur
		local frames = clip.frames
		if frames then
			local nFrames = #frames.v
			if nFrames == 0 then return {} end
			if nFrames == 1 then
				local single = {}
				for n, k in frames.k do single[k] = frames.v[1][n] end
				if clip.gripComp then single._gripComp = clip.gripComp end
				return single
			end
			local j = math.clamp(math.floor(t * 60) + 1, 1, nFrames - 1)
			local t0, t1 = (j - 1) / 60, math.min(j / 60, clip.dur)
			local span = t1 - t0
			local w = if span > 1e-6 then math.clamp((t - t0) / span, 0, 1) else 0
			local out = {}
			for n, k in frames.k do
				local x = frames.v[j][n]
				local d = frames.v[j + 1][n] - x
				if k == "RootYaw" or k == "RootPitch" or k == "RootRoll" then
					d = (d + 180) % 360 - 180
				end
				out[k] = x + d * w
			end
			-- Quaternion slerp for Root avoids Euler gimbal wobble and +-180 deg flip snaps.
			local r0p, r0y, r0r = 0, 0, 0
			local r1p, r1y, r1r = 0, 0, 0
			for n, k in frames.k do
				if k == "RootPitch" then r0p, r1p = frames.v[j][n], frames.v[j + 1][n]
				elseif k == "RootYaw" then r0y, r1y = frames.v[j][n], frames.v[j + 1][n]
				elseif k == "RootRoll" then r0r, r1r = frames.v[j][n], frames.v[j + 1][n] end
			end
			local q0 = CFrame.Angles(math.rad(r0p), math.rad(r0y), math.rad(r0r))
			local q1 = CFrame.Angles(math.rad(r1p), math.rad(r1y), math.rad(r1r))
			out._rootRotCF = q0:Lerp(q1, w)
			if clip.gripComp then out._gripComp = clip.gripComp end
			return out
		end
		local i = 1
		while i < #keys - 1 and t >= keys[i + 1].t do i += 1 end
		local a, b = keys[i], keys[i + 1]
		local span = b.t - a.t
		local u = if span > 1e-6 then ease(AnimData.EASE_ON == "outgoing" and a.ease or b.ease, math.clamp((t - a.t) / span, 0, 1)) else 0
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
	function AnimData.poseToTransforms(pose, outTable)
		local function g(k) return math.rad(pose[k] or 0) end
		local function xyz(n) return CFrame.Angles(g(n .. "Pitch"), g(n .. "Yaw"), g(n .. "Roll")) end
		local function shoulder(n)
			return CFrame.Angles(0, g(n .. "Yaw"), 0) * CFrame.Angles(0, 0, g(n .. "Roll")) * CFrame.Angles(g(n .. "Pitch"), 0, 0)
		end
		local out = outTable or {}
		local rootRot = pose._rootRotCF or xyz("Root")
		out.Root = CFrame.new(pose.RootX or 0, pose.RootY or 0, pose.RootZ or 0) * rootRot
		out.Waist = xyz("Waist")
		out.Neck = xyz("Neck")
		local gc = pose._gripComp
		for side, s in { Right = "R", Left = "L" } do
			out[side .. "Shoulder"] = shoulder(s .. "Sh")
			out[side .. "Elbow"] = CFrame.Angles(g(s .. "Elbow"), 0, 0)
			local wr = xyz(s .. "Wrist")
			out[side .. "Wrist"] = if gc then wr * gc else wr
			out[side .. "Hip"] = xyz(s .. "Hip")
			out[side .. "Knee"] = CFrame.Angles(g(s .. "Knee"), 0, 0)
			out[side .. "Ankle"] = xyz(s .. "Ankle")
		end
		return out
	end

	function AnimData.sampleClip(clipName, timeSec, outTable, weapon)
		local resolved = if AnimData.CLIPS[clipName] then clipName else AnimData.resolve(weapon, clipName)
		local clip = AnimData.CLIPS[resolved]
		if not clip then return outTable or {} end
		local dur = math.max(clip.dur or 0, 1e-4)
		local p = math.clamp((timeSec or 0) / dur, 0, 1)
		local pose = AnimData.sample(resolved, p)
		if not pose then return outTable or {} end
		return AnimData.poseToTransforms(pose, outTable)
	end
end

return Sampler
```

### `src/shared/WeaponsController/AttackRunner.luau` (480 lines)

```luau
--!strict
-- Combo progression, Ground Slam, Air Dive, lunge decay, and active attack step logic.
local WeaponsFolder = script.Parent
local Config = require(WeaponsFolder:WaitForChild('Config'))
local VFX = require(WeaponsFolder:WaitForChild('Vfx'))
local Audio = require(WeaponsFolder:WaitForChild('Audio'))
local AnimData = require(WeaponsFolder:WaitForChild('AnimData'))

local OffhandManager = require(script.Parent:WaitForChild('OffhandManager'))
local HitDetector = require(script.Parent:WaitForChild('HitDetector'))
local PoseDriver = require(script.Parent:WaitForChild('PoseDriver'))

local Feel = require(WeaponsFolder:WaitForChild('Feel'))

local WeaponSkills = require(script.Parent:WaitForChild('WeaponSkills'))


local AttackRunner = {}

function AttackRunner.finishAttack(self, softBlendOut)
	WeaponSkills.cleanup(self)
	if softBlendOut and self.attacking then
		local isMoving = self.humanoid.MoveDirection.Magnitude > 0.12
		PoseDriver.beginBlendOut(self, if isMoving then 0.28 else 0.26)
	else
		self.blendOutActive = false
		self.overrideWeight = 0
		self.lowerBodyBlend = 0
		self.lastAttackLowerBlend = 0
		self.character:SetAttribute('WeaponOverrideWeight', 0)
	end
	self.attacking = false
	self.bufferedCombo = false
	self.attackKind = nil
	self.attackSpec = nil
	self.animClipName = nil
	self.turnTargetDir = nil
	self.turnBlendActive = false
	self.prevBlade = nil
	self.prevOffBlade = nil
	self.lungeSpeed = 0
	self.hitstopUntil = 0
	if self.lungeLV then self.lungeLV.Enabled = false end
	OffhandManager.setTrails(self, false)
	self.character:SetAttribute('WeaponAttacking', false)
end

function AttackRunner.cancelAttack(self)
	AttackRunner.finishAttack(self, false)
end

function AttackRunner.isAirborne(self)
	local st = self.humanoid:GetState()
	return (self.humanoid.FloorMaterial == Enum.Material.Air)
		or (st == Enum.HumanoidStateType.Jumping)
		or (st == Enum.HumanoidStateType.Freefall)
end

function AttackRunner.raycastFloor(self, origin, dist)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl = { self.character }
	local vfx = workspace:FindFirstChild('WeaponVFX')
	if vfx then table.insert(excl, vfx) end
	local arena = workspace:FindFirstChild('CombatTestArena')
	if arena then table.insert(excl, arena) end
	params.FilterDescendantsInstances = excl
	return workspace:Raycast(origin, Vector3.new(0, -(dist or 14), 0), params)
end

function AttackRunner.fireGroundSlam(self, scale, hitOverride)
	local wCfg = self.weaponCfg
	if not wCfg then return end
	local hit = hitOverride or AttackRunner.raycastFloor(self, self.hrp.Position + self.hrp.CFrame.LookVector * 2.8 + Vector3.new(0, 2, 0), 16)
	local pos, norm, mat, col, inst
	if hit then
		pos = hit.Position
		norm = hit.Normal
		mat = hit.Material
		inst = hit.Instance
		col = if hit.Instance:IsA('BasePart') then hit.Instance.Color else Color3.fromRGB(130, 130, 128)
	else
		pos = self.hrp.Position + self.hrp.CFrame.LookVector * 2.6 - Vector3.new(0, 2.8, 0)
		norm = Vector3.yAxis
		mat = Enum.Material.Concrete
		col = Color3.fromRGB(140, 140, 140)
	end

	VFX.spawnGroundSlam(pos, norm, mat, col, wCfg, scale, inst)
	if self.weaponId == 'Warhammer' then
		VFX.lavaCracks(pos, norm, (wCfg.slamRadius or 19) * scale * 0.8, wCfg)
	end
	VFX.addShake(0.85 * math.clamp(scale, 0.7, 1.8))
	VFX.addKick(Vector3.new(0, -1, 0), 0.8 * math.clamp(scale, 0.7, 1.6))
	VFX.spawnElementBurst(pos + Vector3.new(0, 0.6, 0), wCfg, 1.8 * math.clamp(scale, 0.6, 1.6))
	Audio.playSlam(pos, scale)

	if self.attacking and (self.attackKind == 'dive' or self.attackKind == 'slam') then
		self.character:SetAttribute('WeaponSlamGraceUntil', os.clock() + 0.9)
	end

	self.character:SetAttribute('WeaponRecoilVy', -math.clamp(28 * scale, 18, 52))
	self.character:SetAttribute('WeaponRecoilTick', (self.character:GetAttribute('WeaponRecoilTick') or 0) + 1)

	if self.slamRemote then
		self.slamRemote:FireServer(self.weaponId, pos, norm, mat.Name, scale)
	end
end

function AttackRunner.getFaceDirection(self)
	local cam = workspace.CurrentCamera
	local look = if cam then cam.CFrame.LookVector else self.hrp.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(self.hrp.CFrame.LookVector.X, 0, self.hrp.CFrame.LookVector.Z)
	end
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

function AttackRunner.alignFacingToDir(self, dir)
	local yaw = math.atan2(-dir.X, -dir.Z)
	self.hrp.CFrame = CFrame.new(self.hrp.Position) * CFrame.Angles(0, yaw, 0)
end

function AttackRunner.startComboStep(self)
	local now = os.clock()
	if now > self.comboResetAt then
		self.comboStep = 0
	end
	self.comboStep = (self.comboStep % #self.weaponCfg.combos) + 1
	local spec = self.weaponCfg.combos[self.comboStep]
	local resolvedKey = AnimData.resolve(self.weaponId, spec.animKey)
	local clip = AnimData.CLIPS[resolvedKey]
	if not clip then return end

	local dir = AttackRunner.getFaceDirection(self)
	local moving = self.humanoid.MoveDirection.Magnitude > 0.15
	-- Smoothly rotate facing during windup instead of snapping HRP yaw in 1 frame.
	self.turnTargetDir = dir
	self.turnBlendActive = true

	local isChained = self.attacking
	self.attacking = true
	self.bufferedCombo = false
	self.attackKind = 'combo'
	self.attackSpec = spec
	self.animClipName = resolvedKey
	self.animTime = 0
	self.animDur = spec.dur or clip.dur or clip.duration
	self.comboResetAt = now + self.animDur + Config.comboResetSec
	self.attackWindupFired = false
	self.attackSwingSfxFired = false
	self.attackWaveFired = false
	self.attackImpactFired = false
	self.prevBlade = nil
	self.prevOffBlade = nil
	table.clear(self.hitTargets)

	self.lungeDir = dir
	-- Movement is locked during attacks, so apply full per-attack lunge even when WASD is held.
	local lungeMul = 1.0
	-- Damp lunge when an enemy is already pressed right in front so we don't overshoot past them.
	local nearOverlap = OverlapParams.new()
	nearOverlap.FilterType = Enum.RaycastFilterType.Exclude
	nearOverlap.FilterDescendantsInstances = { self.character }
	local closeCheck = workspace:GetPartBoundsInRadius(self.hrp.Position + dir * 1.8, 2.4, nearOverlap)
	for _, p in closeCheck do
		local m = p:FindFirstAncestorOfClass('Model')
		if m and m ~= self.character and m:FindFirstChildOfClass('Humanoid') then
			lungeMul *= 0.22
			break
		end
	end
	self.lungeSpeed = (spec.lungeVel or 16) * lungeMul

	local useFull = true
	local bIn = if isChained then math.min(0.095, self.animDur * 0.16) else math.min(0.11, self.animDur * 0.18)
	PoseDriver.beginBlendIn(self, bIn, useFull)

	if self.weaponId == 'Warhammer' then -- passive: cannot be knocked over mid-swing
		self.character:SetAttribute('WeaponSlamGraceUntil', now + self.animDur)
	end

	self.character:SetAttribute('WeaponAttacking', true)
	self.character:SetAttribute('WeaponComboStep', self.comboStep)
	self.character:SetAttribute('LastAttackType', spec.name)
	self.character:SetAttribute('LastSwingSfxP', -1)
	self.character:SetAttribute('LastSwingSfxT', -1)
end

local function isRagdollBlocked(character)
	local activeMode = character:GetAttribute('ActiveRagdollMode')
	if activeMode ~= nil and activeMode ~= 'ActiveWalk' then
		return true
	end
	local ragState = character:GetAttribute('RagdollState')
	if ragState ~= nil and ragState ~= 'ActiveWalk' then
		return true
	end
	if character:GetAttribute('RagdollStaggering') == true then
		return true
	end
	local downed = character:GetAttribute('SurvivalDownedState')
	if type(downed) == 'string' and downed ~= '' and downed ~= 'None' then
		return true
	end
	return false
end

function AttackRunner.tryPrimaryAttack(self)
	if not self.weaponCfg or self.destroyed then return end
	if self.character:GetAttribute('DuelLockedOn') == true or self.character:GetAttribute('SurvivalDuelLockedOn') == true then return end
	if self.character:GetAttribute('SurvivalProneToggled') == true then return end
	if os.clock() < self.equipGraceUntil then return end
	if not self.equippedTool or self.equippedTool.Parent ~= self.character then return end
	if isRagdollBlocked(self.character) then return end

	if self.attacking then
		if self.attackKind == 'combo' then
			local p = self.animTime / math.max(0.05, self.animDur)
			local cancelAt = (self.attackSpec and self.attackSpec.comboCancelAt) or Config.comboCancelAt or 0.68
			if p >= cancelAt then
				AttackRunner.startComboStep(self)
			elseif p >= 0.35 then
				self.bufferedCombo = true
			end
		end
		return
	end

	if PoseDriver.isAirborne(self.humanoid) then
		AttackRunner.startAirDive(self)
		return
	end
	AttackRunner.startComboStep(self)
end

function AttackRunner.tryGroundSlam(self)
	if not self.weaponCfg or self.destroyed then return end
	if self.character:GetAttribute('DuelLockedOn') == true or self.character:GetAttribute('SurvivalDuelLockedOn') == true then return end
	if self.character:GetAttribute('SurvivalProneToggled') == true then return end
	if isRagdollBlocked(self.character) then return end
	if self.attacking then return end

	if PoseDriver.isAirborne(self.humanoid) then
		AttackRunner.startAirDive(self)
		return
	end

	local now = os.clock()
	self.skillReady = self.skillReady or {}
	if now < (self.skillReady[self.weaponId] or 0) then return end
	self.slamCooldownEnd = now + self.weaponCfg.slamCooldown
	self.skillReady[self.weaponId] = self.slamCooldownEnd
	self.character:SetAttribute('WeaponSlamReadyAt', self.slamCooldownEnd)

	if self.weaponCfg.skill and self.weaponCfg.skill.kind ~= 'groundSlam' then
		if not self.equippedTool or self.equippedTool.Parent ~= self.character then return end
		local aim = AttackRunner.getFaceDirection(self)
		AttackRunner.alignFacingToDir(self, aim)
		WeaponSkills.start(self, aim)
		return
	end

	local sa = Config.sharedAnims.GroundSlam
	local dir = AttackRunner.getFaceDirection(self)
	AttackRunner.alignFacingToDir(self, dir)

	self.attacking = true
	self.bufferedCombo = false
	self.attackKind = 'slam'
	self.attackSpec = sa
	self.animClipName = AnimData.resolve(self.weaponId, sa.animKey)
	local slamClip = self.animClipName and AnimData.CLIPS[self.animClipName]
	self.animTime = 0
	self.animDur = (slamClip and slamClip.dur) or sa.dur
	self.attackWindupFired = false
	self.attackSwingSfxFired = false
	self.attackJumpFired = false
	self.attackImpactFired = false
	self.prevBlade = nil
	table.clear(self.hitTargets)
	self.character:SetAttribute('WeaponSlamGraceUntil', now + 1.4)

	self.lungeDir = dir
	self.lungeSpeed = 14.0
	PoseDriver.beginBlendIn(self, 0.11, true)

	self.character:SetAttribute('WeaponAttacking', true)
	self.character:SetAttribute('LastAttackType', 'GroundSlam')
	Audio.playWindup(self.hrp.Position, self.weaponCfg.mass)
end

function AttackRunner.startAirDive(self)
	if not self.weaponCfg or self.attacking then return end
	local now = os.clock()
	local da = Config.sharedAnims.AirDive
	local dir = AttackRunner.getFaceDirection(self)
	AttackRunner.alignFacingToDir(self, dir)

	self.attacking = true
	self.bufferedCombo = false
	self.attackKind = 'dive'
	self.attackSpec = da
	self.animClipName = AnimData.resolve(self.weaponId, da.animKey)
	local diveClip = self.animClipName and AnimData.CLIPS[self.animClipName]
	self.animTime = 0
	self.animDur = (diveClip and diveClip.dur) or da.dur
	self.diveLanded = false
	self.attackImpactFired = false
	self.diveStartY = self.hrp.Position.Y
	self.divePeakY = self.diveStartY
	self.character:SetAttribute('WeaponSlamGraceUntil', now + 2.8)
	self.lungeDir = dir
	self.lungeSpeed = 12.0
	PoseDriver.beginBlendIn(self, 0.10, true)
	OffhandManager.setTrails(self, true)

	self.character:SetAttribute('WeaponAttacking', true)
	self.character:SetAttribute('LastAttackType', 'AirDiveSlam')
	Audio.playSwing(self.hrp.Position, 'energy', self.weaponCfg.mass)
end

function AttackRunner.step(self, stepDt)
	local inHitstop = (self.hitstopUntil > 0 and os.clock() < self.hitstopUntil)
	if self.hitstopUntil > 0 and not inHitstop then
		self.hitstopUntil = 0
	end

	-- Decay damped lunge velocity smoothly.
	if self.lungeSpeed > 0.5 and self.attacking then
		if not inHitstop then
			self.lungeSpeed *= math.exp(-7.5 * stepDt)
		end
		if self.lungeLV then
			-- The body stops with the blade during hitstop.
			local v = if inHitstop then 0 else self.lungeSpeed
			self.lungeLV.PlaneVelocity = Vector2.new(self.lungeDir.X * v, self.lungeDir.Z * v)
			self.lungeLV.Enabled = true
		end
	elseif self.lungeLV and self.lungeLV.Enabled then
		self.lungeSpeed = 0
		self.lungeLV.Enabled = false
	end

	if self.attacking and self.attackSpec then
		local advDt = if inHitstop then stepDt * Feel.hitstopAnimRate else stepDt

		if self.attackKind == 'combo' then
			local now_p = self.animTime / math.max(0.05, self.animDur)
			self.animTime += advDt * Feel.swingSpeed(self.attackSpec, now_p, self.weaponCfg.mass)
			local p = math.clamp(self.animTime / math.max(0.05, self.animDur), 0, 1)
			local spec = self.attackSpec

			-- Smoothly turn HRP toward attack direction during windup instead of 1-frame snap.
			if self.turnBlendActive and self.turnTargetDir and p < 0.55 then
				local targetYaw = math.atan2(-self.turnTargetDir.X, -self.turnTargetDir.Z)
				local targetCF = CFrame.new(self.hrp.Position) * CFrame.Angles(0, targetYaw, 0)
				local turnRate = if self.humanoid.MoveDirection.Magnitude > 0.12 then 14.0 else 20.0
				local alpha = 1 - math.exp(-turnRate * advDt)
				self.hrp.CFrame = self.hrp.CFrame:Lerp(targetCF, alpha)
				local dot = self.hrp.CFrame.LookVector:Dot(self.turnTargetDir)
				if dot > 0.996 then
					self.turnBlendActive = false
				end
			end

			if spec.windupAt and not self.attackWindupFired and p >= spec.windupAt then
				self.attackWindupFired = true
				Audio.playWindup(self.hrp.Position, self.weaponCfg.mass)
			end
			local swingAt = spec.swingAt or math.max(0.02, (spec.activeStart or 0.25) - 0.04)
			if not self.attackSwingSfxFired and p >= swingAt then
				self.attackSwingSfxFired = true
				Audio.playSwing(self.hrp.Position, spec.swingBank, self.weaponCfg.mass)
				self.character:SetAttribute('LastSwingSfxP', math.floor(p * 1000 + 0.5) / 1000)
				self.character:SetAttribute('LastSwingSfxT', math.floor(self.animTime * 1000 + 0.5) / 1000)
			end

			local inActive = p >= spec.activeStart and p <= spec.activeEnd
			OffhandManager.setTrails(self, inActive)
			if not self.attackWaveFired and p >= (spec.waveAt or spec.activeStart) then
				self.attackWaveFired = true
				VFX.spawnSlashWave(self.hrp.CFrame, self.weaponCfg, spec, 1.0)
				if spec.groundSlamScale then
					AttackRunner.fireGroundSlam(self, spec.groundSlamScale)
				end
			end
			if inActive and not inHitstop then
				self.prevBlade = HitDetector.sweepBlade(self, self.equippedTool, 'Handle', self.prevBlade)
				if self.offhandModel then
					self.prevOffBlade = HitDetector.sweepBlade(self, self.offhandModel, 'OffhandHandle', self.prevOffBlade)
				end
			else
				self.prevBlade = nil
				self.prevOffBlade = nil
			end

			local cancelAt = spec.comboCancelAt or Config.comboCancelAt or 0.68
			local walkExitAt = spec.walkExitAt or math.max((spec.activeEnd or 0.6) + 0.06, 0.82)
			local holdingMove = self.humanoid.MoveDirection.Magnitude > 0.15
			if self.bufferedCombo and p >= cancelAt then
				AttackRunner.startComboStep(self)
			elseif not self.bufferedCombo and holdingMove and p >= walkExitAt then
				AttackRunner.finishAttack(self, true)
			elseif self.animTime >= self.animDur then
				AttackRunner.finishAttack(self, true)
			end

		elseif self.attackKind == 'slam' then
			self.animTime += advDt
			local p = math.clamp(self.animTime / math.max(0.05, self.animDur), 0, 1)
			local sa = self.attackSpec
			local slamClip = self.animClipName and AnimData.CLIPS[self.animClipName]
			local activeStart = (slamClip and slamClip.activeStart) or sa.activeStart
			local swingAt = math.max(0.02, activeStart - 0.04)
			local impactAt = math.max(sa.impactAt, activeStart + 0.10)
			if not self.attackSwingSfxFired and p >= swingAt then
				self.attackSwingSfxFired = true
				Audio.playSwing(self.hrp.Position, 'energy', self.weaponCfg.mass)
			end
			OffhandManager.setTrails(self, p >= 0.18 and p <= sa.activeEnd + 0.08)
			if not self.attackJumpFired and p >= sa.jumpAt then
				self.attackJumpFired = true
				local v = self.hrp.AssemblyLinearVelocity
				self.hrp.AssemblyLinearVelocity = Vector3.new(v.X, self.weaponCfg.slamLiftVel or 24, v.Z)
			end
			if p >= activeStart and not self.attackImpactFired then
				local v = self.hrp.AssemblyLinearVelocity
				if v.Y > -42 then
					self.hrp.AssemblyLinearVelocity = Vector3.new(v.X, -48, v.Z)
				end
			end
			if not self.attackImpactFired and p >= impactAt then
				self.attackImpactFired = true
				AttackRunner.fireGroundSlam(self, 1.0)
			end
			if self.animTime >= self.animDur then
				AttackRunner.finishAttack(self, true)
			end

		elseif self.attackKind == 'dive' then
			local da = self.attackSpec
			if not self.diveLanded then
				-- Hold mid-air plunge pose cleanly while rocketing downward!
				self.animTime = math.min(da.holdAt or 0.24, self.animTime + advDt)
				self.divePeakY = math.max(self.divePeakY, self.hrp.Position.Y)
				local v = self.hrp.AssemblyLinearVelocity
				self.hrp.AssemblyLinearVelocity = Vector3.new(v.X * 0.9, -Config.airDiveSpeed, v.Z * 0.9)
				local hit = AttackRunner.raycastFloor(self, self.hrp.Position, 4.2)
				if (hit or not PoseDriver.isAirborne(self.humanoid)) and self.animTime >= 0.10 then
					self.diveLanded = true
					self.animTime = da.landStart or 0.29
					local dropH = math.max(0, self.divePeakY - self.hrp.Position.Y)
					local diveScale = math.clamp(0.95 + dropH / 20.0, 0.95, 2.15)
					if self.weaponId ~= 'Warhammer' then diveScale *= 0.6 end -- big craters are the hammer's identity
					self.character:SetAttribute('WeaponSlamGraceUntil', os.clock() + 0.9)
					self.attackImpactFired = true
					AttackRunner.fireGroundSlam(self, diveScale, hit)
					OffhandManager.setTrails(self, false)
				end
			else
				self.animTime += advDt
				if self.animTime >= self.animDur then
					AttackRunner.finishAttack(self, true)
				end
			end

		elseif self.attackKind == 'wskill' then
			if WeaponSkills.step(self, if inHitstop then stepDt * Feel.hitstopAnimRate else stepDt) then
				AttackRunner.finishAttack(self, true)
			end

		end
	end
end

return AttackRunner
```

### `src/shared/WeaponsController/Audio.luau` (168 lines)

```luau
--!strict
-- 3D positional weapon SFX powered by Roblox Audio API (AudioPlayer -> Wire -> AudioEmitter).
local Debris = game:GetService('Debris')
local SoundService = game:GetService('SoundService')
local Config = require(script.Parent.Config)

pcall(function()
	SoundService.DefaultListenerLocation = Enum.ListenerLocation.Camera
end)

local Audio = {}
local lastPick = {}

local function pick(list, key)
	if not list or #list == 0 then return nil end
	if #list == 1 then return list[1] end
	local prev = lastPick[key]
	local idx = math.random(1, #list)
	if idx == prev then
		idx = (idx % #list) + 1
	end
	lastPick[key] = idx
	return list[idx]
end

local function spawnOneShot(position, assetId, volume, speed, lifetime)
	if not assetId then return end
	local anchor = Instance.new('Attachment')
	anchor.Name = 'WeaponSFX'
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain

	local emitter = Instance.new('AudioEmitter')
	emitter.Parent = anchor
	pcall(function()
		emitter:SetDistanceAttenuation({ [0] = 1, [32] = 0.65, [95] = 0 })
	end)

	local player = Instance.new('AudioPlayer')
	player.Volume = volume or 0.9
	player.PlaybackSpeed = speed or 1.0
	player.Looping = false
	local okAsset = pcall(function()
		player.Asset = assetId
	end)
	if not okAsset then
		pcall(function()
			player.AssetId = assetId
		end)
	end
	player.Parent = anchor

	local wire = Instance.new('Wire')
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = anchor

	pcall(function()
		player:Play()
	end)
	Debris:AddItem(anchor, lifetime or 2.8)
end

-- Subtle heavy air-shift / heave played as heavy weapons coil into windup.
function Audio.playWindup(position, mass)
	local m = mass or 16
	if m < 14 then return end
	local id = pick(Config.sfx.swing.heavy, 'windup_heavy')
	local pitch = math.clamp(0.76 - (m - 14) * 0.010, 0.54, 0.76) * (0.96 + math.random() * 0.08)
	local vol = math.clamp(0.22 + (m - 14) * 0.006, 0.22, 0.34)
	spawnOneShot(position, id, vol, pitch, 1.8)
end

function Audio.playSwing(position, bank, mass)
	local m = mass or 16
	local list = Config.sfx.swing[bank or 'heavy'] or Config.sfx.swing.heavy
	local id = pick(list, 'swing_' .. (bank or 'heavy'))
	local pitch = math.clamp(1.18 - m * 0.013, 0.68, 1.24) * (0.95 + math.random() * 0.10)
	local vol = if bank == 'energy' then 0.88 else math.clamp(0.90 + (m - 14) * 0.008, 0.88, 1.08)
	spawnOneShot(position, id, vol, pitch, 2.2)

	-- Add low-end air-tear body layer on heavy weapons or energy finishers so weight reads clearly.
	if bank == 'energy' then
		local eId = pick(Config.sfx.swing.heavy, 'swing_layer')
		spawnOneShot(position, eId, 0.56, pitch * 0.86, 2.2)
	elseif m >= 17 then
		local subId = pick(Config.sfx.swing.heavy, 'swing_weight_sub')
		spawnOneShot(position, subId, 0.48, pitch * 0.76, 2.2)
	end
end

function Audio.playHit(position, element, heavy)
	local bank = if element == 'Arc Shock' or element == 'Astral Override' then 'shock'
		elseif heavy then 'heavy' else 'metal'
	local list = Config.sfx.hit[bank] or Config.sfx.hit.metal
	local id = pick(list, 'hit_' .. bank)
	spawnOneShot(position, id, if heavy then 1.15 else 0.92, 0.92 + math.random() * 0.18, 2.4)
	-- Low body thud under every hit: the part that makes it feel like it landed.
	spawnOneShot(position, pick(Config.sfx.slam.deep, 'hit_thud'), if heavy then 0.9 else 0.5, if heavy then 1.25 else 1.6, 2.2)
	if heavy then
		local subId = pick(Config.sfx.hit.metal, 'hit_metal_sub')
		spawnOneShot(position, subId, 0.58, 0.78 + math.random() * 0.12, 2.2)
	end
end

-- Rising charge: a low rumble, pulses that speed up and climb in pitch, and a cue at full power.
function Audio.chargeLoop(part)
	local RunService = game:GetService('RunService')
	local bank = Config.sfx.charge
	local level, clock, full, alive = 0, 0, false, true
	local conn
	local function stop()
		if not alive then return end
		alive = false
		conn:Disconnect()
	end
	spawnOneShot(part.Position, pick(bank.rumble, 'charge_rumble'), 0.55, 0.55, 2.0)
	conn = RunService.Heartbeat:Connect(function(dt)
		if not part.Parent then stop() return end
		clock -= dt
		if clock <= 0 then
			clock = 0.3 - 0.18 * level
			spawnOneShot(part.Position, pick(bank.pulse, 'charge_pulse'), 0.3 + 0.45 * level, 0.6 + 0.85 * level, 1.0)
		end
		if level >= 1 and not full then
			full = true
			spawnOneShot(part.Position, pick(bank.full, 'charge_full'), 1.0, 1.7, 1.6)
		end
	end)
	return function(x) level = math.clamp(x, 0, 1) end, stop
end

-- Blade on blade (Duel block): the metal ring without the body thud.
function Audio.playClash(position, heavy)
	local id = pick(Config.sfx.hit.metal, 'clash_metal')
	spawnOneShot(position, id, if heavy then 1.15 else 0.92, if heavy then 0.84 else 1.05, 2.4)
	if heavy then
		spawnOneShot(position, pick(Config.sfx.hit.heavy, 'clash_heavy'), 0.6, 0.9 + math.random() * 0.1, 2.2)
	end
end

-- Duel parry: a high, bright ring that cannot be mistaken for a block.
function Audio.playParry(position)
	spawnOneShot(position, pick(Config.sfx.hit.metal, 'parry_metal'), 1.15, 1.32 + math.random() * 0.08, 2.4)
	spawnOneShot(position, pick(Config.sfx.charge.full, 'parry_ring'), 0.9, 1.7, 1.6)
end

function Audio.playShieldBreak(position)
	Audio.playHit(position, nil, true)
	Audio.playSlam(position, 0.8)
end

function Audio.playSlam(position, scale)
	local s = math.clamp(scale or 1.0, 0.5, 2.2)
	local rockId = pick(Config.sfx.slam.rock, 'slam_rock')
	local deepId = pick(Config.sfx.slam.deep, 'slam_deep')
	spawnOneShot(position, rockId, math.min(1.4, 0.95 * s), math.clamp(1.06 - s * 0.10, 0.72, 1.12), 3.4)
	spawnOneShot(position, deepId, math.min(1.25, 0.80 * s), math.clamp(0.96 - s * 0.08, 0.68, 1.06), 3.4)
end

function Audio.playEquip(position)
	local id = pick(Config.sfx.equip, 'equip')
	spawnOneShot(position, id, 0.65, 0.96 + math.random() * 0.08, 1.8)
end

return Audio
```

### `src/shared/WeaponsController/Config.luau` (320 lines)

```luau
--!strict
-- Horizon Zero Dawn 4-weapon arsenal config.
-- Action slices map straight onto native-framerate Blender R15 AnimData clips.
-- bladeBox values are measured in Handle local space to match the actual damaging blade/head mesh.
local Config = {}

Config.comboResetSec = 1.15
Config.comboCancelAt = 0.68
Config.maxHitDistance = 24.0
Config.airMinHeight = 3.2
Config.airDiveSpeed = 68.0

Config.sfx = {
	charge = { -- Solar Cleave Wave; swap these ids for dedicated charge sounds if you have them
		rumble = { 'rbxassetid://90824877888776' },
		pulse = { 'rbxassetid://74193161598489' },
		full = { 'rbxassetid://18260214352' },
	},
	swing = {
		light = { 'rbxassetid://125132253621935', 'rbxassetid://83806095187200', 'rbxassetid://128510681311942' },
		heavy = { 'rbxassetid://86486417683002', 'rbxassetid://99790434580216', 'rbxassetid://125132253621935' },
		energy = { 'rbxassetid://74193161598489', 'rbxassetid://83448953239236' },
	},
	hit = {
		metal = { 'rbxassetid://93864237211566', 'rbxassetid://133511054265823', 'rbxassetid://9116460378' },
		heavy = { 'rbxassetid://92178341570447', 'rbxassetid://132791159657030', 'rbxassetid://106664009292467' },
		shock = { 'rbxassetid://18260214352', 'rbxassetid://83448953239236' },
	},
	slam = {
		rock = { 'rbxassetid://102973039996139', 'rbxassetid://108718140641031', 'rbxassetid://107670829150182' },
		deep = { 'rbxassetid://90824877888776', 'rbxassetid://92106197787768', 'rbxassetid://106664009292467' },
	},
	equip = {
		'rbxassetid://123481357235946',
		'rbxassetid://98344425042567',
	},
}

Config.sharedAnims = {
	GroundSlam = {
		animKey = 'GROUND_SLAM',
		dur = 0.96,
		jumpAt = 0.15,
		windupAt = 0.04,
		swingAt = 0.40,
		activeStart = 0.44,
		impactAt = 0.58,
		activeEnd = 0.72,
	},
	AirDive = {
		animKey = 'AIR_DIVE',
		dur = 0.68,
		holdAt = 0.24,
		landStart = 0.29,
		impactAt = 0.40,
	},
}

Config.weapons = {
	Greatsword = {
		displayName = 'Solaris Blade',
		archetype = 'Carja Greatsword',
		element = 'Solar Plasma',
		primaryColor = Color3.fromRGB(255, 174, 42),
		coreColor = Color3.fromRGB(255, 240, 178),
		secondaryColor = Color3.fromRGB(235, 108, 22),
		mass = 18.0, -- kg-equivalent momentum factor
		reach = 6.8,
		frontRadius = 8.2,
		frontHalfAngleDeg = 76,
		closeRange = 4.5,
		bladeBox = {
			base = Vector3.new(0, 0.70, 0),
			tip = Vector3.new(0, 6.10, 0),
			width = 1.85,
			thickness = 0.80,
			substeps = 8,
		},
		slamRadius = 15.0,
		slamCooldown = 6.0, -- cooldown of the E skill
		skill = { name = 'Solar Cleave Wave', kind = 'solarWave', chargeTime = 1.1, minCharge = 0.2, speed = 75, minRange = 14, range = 34, minWidth = 7, width = 13, minDamage = 26, damage = 56 },
		slamLiftVel = 24.0,
		slamImpulse = 48.0,
		slamDamage = 36,
		slamCraterWedges = 10,
		slamDebrisCount = 16,
		combos = {
			{
				name = 'Solar Cleave',
				animKey = 'GS_1', dur = 0.6944,
				windupAt = 0.05, swingAt = 0.346,
				activeStart = 0.396, activeEnd = 0.618, waveAt = 0.455,
				comboCancelAt = 0.68, walkExitAt = 0.72,
				wavePitch = -18, waveRoll = -32, waveRadius = 6.4, waveArcDeg = 162,
				lungeVel = 18.0, damage = 24, knockback = 28.0, upLift = 7.0,
				hitstop = 0.05, shake = 0.42, swingBank = 'heavy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Reverse Arc',
				animKey = 'GS_2', dur = 0.7168,
				windupAt = 0.04, swingAt = 0.329,
				activeStart = 0.379, activeEnd = 0.62, waveAt = 0.45,
				walkExitAt = 0.72,
				wavePitch = 10, waveRoll = 26, waveRadius = 7.5, waveArcDeg = 156,
				lungeVel = 20.0, damage = 26, knockback = 32.0, upLift = 9.0,
				hitstop = 0.055, shake = 0.48, swingBank = 'heavy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Sunfall Finisher',
				animKey = 'GS_3', dur = 0.8736,
				windupAt = 0.05, swingAt = 0.343,
				activeStart = 0.393, activeEnd = 0.62, waveAt = 0.452,
				walkExitAt = 0.78,
				wavePitch = -8, waveRoll = -86, waveRadius = 8.0, waveArcDeg = 148,
				lungeVel = 24.0, damage = 38, knockback = 50.0, upLift = 16.0,
				hitstop = 0.075, shake = 0.72, swingBank = 'energy', ragdollKind = 'ragdoll',
				fullBody = true,
			},
		},
	},

	Warhammer = {
		displayName = 'Forgebreaker',
		archetype = 'Blaze Warhammer',
		element = 'Molten Blaze',
		primaryColor = Color3.fromRGB(255, 86, 26),
		coreColor = Color3.fromRGB(255, 226, 128),
		secondaryColor = Color3.fromRGB(190, 40, 14),
		mass = 30.0,
		reach = 6.0,
		frontRadius = 7.2,
		frontHalfAngleDeg = 72,
		closeRange = 4.5,
		bladeBox = {
			base = Vector3.new(0, 3.20, 0),
			tip = Vector3.new(0, 5.55, 0),
			width = 3.25,
			thickness = 2.00,
			substeps = 7,
		},
		slamRadius = 19.5,
		slamCooldown = 4.0, -- cooldown of the E skill
		skill = { name = 'Ground Slam', kind = 'groundSlam' },
		slamLiftVel = 26.0,
		slamImpulse = 66.0,
		slamDamage = 48,
		slamCraterWedges = 12,
		slamDebrisCount = 22,
		combos = {
			{
				name = 'Anvil Sweep',
				animKey = 'WH_1', dur = 0.936,
				windupAt = 0.05, swingAt = 0.35,
				activeStart = 0.4, activeEnd = 0.664, waveAt = 0.506,
				walkExitAt = 0.74,
				wavePitch = -10, waveRoll = -14, waveRadius = 5.9,
				lungeVel = 16.0, damage = 30, knockback = 44.0, upLift = 11.0,
				hitstop = 0.065, shake = 0.58, swingBank = 'heavy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Furnace Bash',
				animKey = 'WH_2', dur = 0.962,
				windupAt = 0.05, swingAt = 0.331,
				activeStart = 0.381, activeEnd = 0.64, waveAt = 0.489,
				walkExitAt = 0.74,
				wavePitch = 8, waveRoll = 26, waveRadius = 6.2,
				lungeVel = 18.0, damage = 34, knockback = 50.0, upLift = 14.0,
				hitstop = 0.07, shake = 0.65, swingBank = 'heavy', ragdollKind = 'ragdoll',
				fullBody = false,
			},
			{
				name = 'Crater Breaker',
				animKey = 'WH_3', dur = 1.17,
				windupAt = 0.06, swingAt = 0.37,
				activeStart = 0.42, activeEnd = 0.66, waveAt = 0.492,
				walkExitAt = 0.80,
				wavePitch = 0, waveRoll = -90, waveRadius = 6.8,
				lungeVel = 22.0, damage = 52, knockback = 68.0, upLift = 20.0,
				hitstop = 0.085, shake = 0.92, swingBank = 'heavy', ragdollKind = 'ragdoll',
				fullBody = true, groundSlamScale = 0.96,
			},
		},
	},

	Halberd = {
		displayName = 'Tempest Lance',
		archetype = 'Stormbird Halberd',
		element = 'Arc Shock',
		primaryColor = Color3.fromRGB(40, 232, 255),
		coreColor = Color3.fromRGB(224, 252, 255),
		secondaryColor = Color3.fromRGB(24, 128, 255),
		mass = 15.0,
		reach = 8.4,
		frontRadius = 9.0,
		frontHalfAngleDeg = 70,
		closeRange = 4.5,
		bladeBox = {
			base = Vector3.new(0, 2.95, 0),
			tip = Vector3.new(0, 6.70, 0),
			width = 2.55,
			thickness = 1.15,
			substeps = 8,
		},
		slamRadius = 16.5,
		slamCooldown = 5.0, -- cooldown of the E skill
		skill = { name = 'Storm Charge', kind = 'stormCharge', windup = 0.18, dashTime = 0.3, recover = 0.3, range = 26, width = 6.5, damage = 28, shockDamage = 10 },
		slamLiftVel = 28.0,
		slamImpulse = 44.0,
		slamDamage = 34,
		slamCraterWedges = 11,
		slamDebrisCount = 14,
		combos = {
			{
				name = 'Storm Thrust',
				animKey = 'HB_1', dur = 0.616,
				windupAt = 0.04, swingAt = 0.331,
				activeStart = 0.381, activeEnd = 0.645, waveAt = 0.462,
				walkExitAt = 0.72,
				wavePitch = -6, waveRoll = -14, waveRadius = 8.0, isThrust = false,
				lungeVel = 28.0, damage = 22, knockback = 30.0, upLift = 8.0,
				hitstop = 0.045, shake = 0.38, swingBank = 'energy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Gale Sweep',
				animKey = 'HB_2', dur = 0.682,
				windupAt = 0.04, swingAt = 0.324,
				activeStart = 0.374, activeEnd = 0.642, waveAt = 0.475,
				walkExitAt = 0.72,
				wavePitch = -6, waveRoll = -10, waveRadius = 8.0,
				lungeVel = 18.0, damage = 24, knockback = 34.0, upLift = 9.0,
				hitstop = 0.05, shake = 0.44, swingBank = 'energy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Skybreaker Arc',
				animKey = 'HB_3', dur = 0.836,
				windupAt = 0.05, swingAt = 0.335,
				activeStart = 0.385, activeEnd = 0.64, waveAt = 0.461,
				walkExitAt = 0.76,
				wavePitch = 14, waveRoll = 28, waveRadius = 8.6,
				lungeVel = 26.0, damage = 36, knockback = 48.0, upLift = 15.0,
				hitstop = 0.065, shake = 0.64, swingBank = 'energy', ragdollKind = 'ragdoll',
				fullBody = true,
			},
		},
	},

	TwinKatanas = {
		displayName = 'Override Twins',
		archetype = 'Dual Override Blades',
		element = 'Astral Override',
		primaryColor = Color3.fromRGB(184, 76, 255),
		coreColor = Color3.fromRGB(255, 206, 255),
		secondaryColor = Color3.fromRGB(255, 76, 178),
		mass = 11.0,
		reach = 5.4,
		frontRadius = 6.5,
		frontHalfAngleDeg = 72,
		closeRange = 4.2,
		bladeBox = {
			base = Vector3.new(0, 0.55, 0),
			tip = Vector3.new(0, 4.18, 0),
			width = 0.90,
			thickness = 0.55,
			substeps = 7,
		},
		slamRadius = 13.5,
		slamCooldown = 4.5, -- cooldown of the E skill
		skill = { name = 'Phase Step', kind = 'phaseStep', windup = 0.1, dashTime = 0.16, recover = 0.14, detonate = 0.5, range = 18, width = 7, damage = 34 },
		slamLiftVel = 30.0,
		slamImpulse = 40.0,
		slamDamage = 32,
		slamCraterWedges = 9,
		slamDebrisCount = 12,
		isDualWield = true,
		combos = {
			{
				name = 'Cross Rend',
				animKey = 'TK_1', dur = 0.3608,
				swingAt = 0.253,
				activeStart = 0.303, activeEnd = 0.623, waveAt = 0.404,
				walkExitAt = 0.72,
				wavePitch = -14, waveRoll = -38, waveRadius = 5.2, dualWave = true,
				lungeVel = 24.0, damage = 18, knockback = 22.0, upLift = 6.0,
				hitstop = 0.038, shake = 0.32, swingBank = 'light', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Twin Reave',
				animKey = 'TK_2', dur = 0.3772,
				swingAt = 0.259,
				activeStart = 0.309, activeEnd = 0.645, waveAt = 0.41,
				walkExitAt = 0.72,
				wavePitch = 10, waveRoll = 36, waveRadius = 5.6, dualWave = true,
				lungeVel = 26.0, damage = 20, knockback = 26.0, upLift = 7.0,
				hitstop = 0.042, shake = 0.36, swingBank = 'light', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Override Spiral',
				animKey = 'TK_3', dur = 0.5084,
				swingAt = 0.226,
				activeStart = 0.276, activeEnd = 0.72, waveAt = 0.394,
				walkExitAt = 0.78,
				wavePitch = -6, waveRoll = -48, waveRadius = 6.2, dualWave = true,
				lungeVel = 32.0, damage = 30, knockback = 42.0, upLift = 14.0,
				hitstop = 0.055, shake = 0.56, swingBank = 'energy', ragdollKind = 'ragdoll',
				fullBody = true,
			},
		},
	},
}

return Config
```

### `src/shared/WeaponsController/Feel.luau` (100 lines)

```luau
--!strict
-- Combat "weight" helpers shared by Weapons and Duel (client side).
-- Tune everything about impact strength here.
local Debris = game:GetService('Debris')
local TweenService = game:GetService('TweenService')

local Primitives = require(script.Parent:WaitForChild('Vfx'):WaitForChild('Primitives'))

local Feel = {}

Feel.swingRate = {
	windup = 0.82, -- slower coil: the player reads the weight
	strike = 1.32, -- fast release through the active frames
	recover = 0.92, -- heavy settle afterwards
}
Feel.hitstopAnimRate = 0.02

-- Playback speed multiplier for a swing at normalized time p.
function Feel.swingSpeed(spec, p, mass)
	local heft = math.clamp(((mass or 16) - 11) / 19, 0, 1) -- 0 = katana, 1 = warhammer
	local strikeFrom = (spec.activeStart or 0.35) - 0.07
	local strikeTo = spec.activeEnd or 0.62
	local r = Feel.swingRate
	if p < strikeFrom then
		return r.windup - 0.08 * heft
	elseif p <= strikeTo then
		return r.strike + 0.10 * heft
	end
	return r.recover - 0.10 * heft
end

-- Duel attacks reuse the free-mode baked clips. The server decides when the hit lands,
-- so clip time is remapped to put blade contact just before that moment.
Feel.duel = {
	light = { contact = 0.86, whip = 0.18, tail = 0.24 },
	heavy = { contact = 0.88, whip = 0.16, tail = 0.36 },
}

function Feel.duelTiming(isHeavy)
	return if isHeavy then Feel.duel.heavy else Feel.duel.light
end

-- Total visual length, including the recovery that outlasts the server's attack window.
function Feel.duelAnimLength(dur, isHeavy)
	return dur + Feel.duelTiming(isHeavy).tail
end

function Feel.duelClipTime(clip, elapsed, dur, isHeavy)
	local t = Feel.duelTiming(isHeavy)
	local coilAt = math.max(0, (clip.activeStart or 0.35) - 0.07) * clip.dur
	local contactAt = (clip.waveAt or clip.activeStart or 0.45) * clip.dur
	local endAt = 0.9 * clip.dur
	local x = elapsed / math.max(dur, 0.05)
	local whipFrom = t.contact - t.whip
	if x < whipFrom then -- coil, easing into a held top
		local u = math.clamp(x / whipFrom, 0, 1)
		return coilAt * (1 - (1 - u) ^ 2)
	elseif x < t.contact then -- accelerate into the hit
		local u = (x - whipFrom) / t.whip
		return coilAt + (contactAt - coilAt) * u ^ 1.6
	end
	local contactSec = t.contact * dur
	local u = math.clamp((elapsed - contactSec) / (Feel.duelAnimLength(dur, isHeavy) - contactSec), 0, 1)
	return contactAt + (endAt - contactAt) * (1 - (1 - u) ^ 2)
end

-- Hitstop length for one confirmed hit.
function Feel.hitstop(base, heavy)
	if (base or 0) <= 0 then return 0 end
	return math.min(0.17, base * 1.55 + (if heavy then 0.028 else 0.012))
end

function Feel.flashTarget(model, color, duration)
	if not model or not model.Parent then return end
	local old = model:FindFirstChild('CombatHitFlash')
	if old then old:Destroy() end
	local h = Instance.new('Highlight')
	h.Name = 'CombatHitFlash'
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.FillColor = Color3.new(1, 1, 1)
	h.FillTransparency = 0.1
	h.OutlineColor = color
	h.OutlineTransparency = 0
	h.Parent = model
	TweenService:Create(h, TweenInfo.new(duration or 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		FillColor = color,
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(h, (duration or 0.22) + 0.05)
end

-- Camera response for the player who lands or receives a hit. worldDir = direction of the blow.
function Feel.impact(worldDir, strength)
	Primitives.addShake(strength)
	Primitives.addKick(worldDir, strength)
end

return Feel
```

### `src/shared/WeaponsController/HitDetector.luau` (219 lines)

```luau
--!strict
-- Swept oriented blade box, 3-edge raycast, and front-hemisphere hit detection for WeaponController.
local VFX = require(script.Parent:WaitForChild('Vfx'))
local Audio = require(script.Parent:WaitForChild('Audio'))

local Feel = require(script.Parent:WaitForChild('Feel'))

local HitDetector = {}

local function resolveTargetModel(part: Instance?, selfChar: Model): Model?
	local cur: Instance? = part
	while cur and cur ~= workspace do
		if cur:IsA('Model') and cur ~= selfChar then
			if cur:FindFirstChildOfClass('Humanoid') ~= nil
				or cur:GetAttribute('IsMonster') == true
				or cur:GetAttribute('LimbHealthTracked') == true
			then
				return cur
			end
		end
		cur = cur.Parent
	end
	return nil
end

local function closestPointOnSegment(pt, a, b)
	local ab = b - a
	local lenSq = ab:Dot(ab)
	if lenSq < 1e-6 then return a end
	local t = math.clamp((pt - a):Dot(ab) / lenSq, 0, 1)
	return a + ab * t
end

function HitDetector.sweepBlade(self, container, handleName, prevState)
	if not container then return nil end
	local handle = container:FindFirstChild(handleName)
	if not handle then return nil end
	local bb = self.weaponCfg and self.weaponCfg.bladeBox
	local bAtt = handle:FindFirstChild('HitboxBase')
	local tAtt = handle:FindFirstChild('HitboxTip')

	local baseLocal, tipLocal, width, thickness, samples
	if bb then
		baseLocal = bb.base
		tipLocal = bb.tip
		width = bb.width or 1.2
		thickness = bb.thickness or 0.5
		samples = bb.substeps or 5
	elseif bAtt and tAtt then
		baseLocal = bAtt.Position
		tipLocal = tAtt.Position
		width = 1.0
		thickness = 0.5
		samples = 5
	else
		return nil
	end

	local hCF = handle.CFrame
	local curBase = hCF:PointToWorldSpace(baseLocal)
	local curTip = hCF:PointToWorldSpace(tipLocal)
	local midLocal = (baseLocal + tipLocal) * 0.5
	local bladeLen = math.max(0.5, (tipLocal - baseLocal).Magnitude)
	local curBoxCF = hCF * CFrame.new(midLocal)
	local boxSize = Vector3.new(width, bladeLen, thickness)

	local excl = { self.character }
	local vfx = workspace:FindFirstChild('WeaponVFX')
	if vfx then table.insert(excl, vfx) end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excl
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = excl

	local spec = self.attackSpec
	local edgeOffset = width * 0.42
	local edgeOffsets = { 0, -edgeOffset, edgeOffset }
	local shapeTag = string.format('%.2fx%.2fx%.2f', boxSize.X, boxSize.Y, boxSize.Z)

	local function tryConfirmHit(model, part, hitPos, hitNormal)
		if not model or model == self.character or self.hitTargets[model] then return end
		if model:FindFirstChildOfClass('Humanoid') == nil
			and model:GetAttribute('IsMonster') ~= true
			and model:GetAttribute('LimbHealthTracked') ~= true
		then
			return
		end
		if part and part:IsA('BasePart') and not part.CanQuery then return end
		self.hitTargets[model] = true
		local tHrp = model:FindFirstChild('HumanoidRootPart')
		local dist = if tHrp then (tHrp.Position - self.hrp.Position).Magnitude else (hitPos - self.hrp.Position).Magnitude
		self.character:SetAttribute('LastHitPart', part and part.Name or 'unknown')
		self.character:SetAttribute('LastHitDist', math.floor(dist * 100 + 0.5) / 100)
		self.character:SetAttribute('LastHitShape', shapeTag)
		self.character:SetAttribute('LastHitBladeP', math.floor((self.animTime / math.max(0.05, self.animDur)) * 1000 + 0.5) / 1000)
		HitDetector.registerTargetHit(self, model, hitPos, hitNormal, spec)
	end

	local curHand = hCF.Position

	-- Pass 1: oriented box sweeps matching the physical blade/head geometry.
	for i = 0, samples do
		local f = i / samples
		local stepBoxCF = if prevState then prevState.boxCF:Lerp(curBoxCF, f) else curBoxCF
		local pHand = if prevState and prevState.hand then prevState.hand:Lerp(curHand, f) else curHand
		local p0 = if prevState then prevState.base:Lerp(curBase, f) else curBase
		local p1 = if prevState then prevState.tip:Lerp(curTip, f) else curTip

		local parts = workspace:GetPartBoundsInBox(stepBoxCF, boxSize, overlap)
		for _, p in parts do
			if p.CanQuery and not p:FindFirstAncestorOfClass('Accessory') then
				local model = resolveTargetModel(p, self.character)
				if model and not self.hitTargets[model] then
					local bladePt = closestPointOnSegment(p.Position, p0, p1)
					local normalVec = bladePt - p.Position
					local hitNormal = if normalVec.Magnitude > 1e-3 then normalVec.Unit else (p.Position - self.hrp.Position).Unit
					local hitPos = p.Position:Lerp(bladePt, 0.5)
					tryConfirmHit(model, p, hitPos, hitNormal)
				end
			end
		end

		-- Pass 2: 3-edge raycasts from handle origin to tip prevent tunneling & inner-grip misses.
		local seg = p1 - pHand
		if seg.Magnitude > 0.1 then
			local rightVec = stepBoxCF.RightVector
			for _, ox in edgeOffsets do
				local shift = rightVec * ox
				local hit = workspace:Raycast(pHand + shift, seg, rayParams)
				if hit and hit.Instance and not hit.Instance:FindFirstAncestorOfClass('Accessory') then
					local model = resolveTargetModel(hit.Instance, self.character)
					tryConfirmHit(model, hit.Instance, hit.Position, hit.Normal)
				end
			end
		end
	end

	-- Pass 3: Front-hemisphere point-blank + wide forward cleave check.
	-- Ensures enemies pressed against the player or standing inside the broad front swing arc always register,
	-- while rejecting enemies behind or far out to the side.
	local wCfg = self.weaponCfg
	local closeRange = (wCfg and wCfg.closeRange) or 4.5
	local frontRadius = (wCfg and wCfg.frontRadius) or ((wCfg and wCfg.reach or 6.5) + 1.0)
	local halfAngleDeg = if spec and spec.isThrust then 28 else ((wCfg and wCfg.frontHalfAngleDeg) or 74)
	local minDot = math.cos(math.rad(halfAngleDeg))
	local hrpPos = self.hrp.Position
	local fwdLook = self.hrp.CFrame.LookVector
	local fwdFlat = Vector3.new(fwdLook.X, 0, fwdLook.Z)
	fwdFlat = if fwdFlat.Magnitude > 1e-3 then fwdFlat.Unit else Vector3.new(0, 0, -1)

	local arcCenter = hrpPos + fwdFlat * (frontRadius * 0.42)
	local arcParts = workspace:GetPartBoundsInRadius(arcCenter, frontRadius * 0.78, overlap)
	for _, p in arcParts do
		if p.CanQuery and not p:FindFirstAncestorOfClass('Accessory') then
			local model = resolveTargetModel(p, self.character)
			if model and not self.hitTargets[model] then
				local tHum = model:FindFirstChildOfClass('Humanoid')
				local tHrp = model:FindFirstChild('HumanoidRootPart') or model.PrimaryPart
				local isAlive = (tHum ~= nil and tHum.Health > 0) or model:GetAttribute('MonsterAlive') == true
				if isAlive and tHrp then
					local delta = tHrp.Position - hrpPos
					local dy = math.abs(delta.Y)
					local flat = Vector3.new(delta.X, 0, delta.Z)
					local flatDist = flat.Magnitude
					if dy <= 4.4 then
						local dot = if flatDist > 0.05 then flat.Unit:Dot(fwdFlat) else 1.0
						local isPointBlank = (flatDist <= closeRange and dot >= -0.10)
						local isFrontArc = (flatDist <= frontRadius and dot >= minDot)
						if isPointBlank or isFrontArc then
							local bladePt = closestPointOnSegment(tHrp.Position, curBase, curTip)
							local hitPos = tHrp.Position:Lerp(bladePt, 0.35)
							local hitNormal = if flatDist > 0.05 then -flat.Unit else -fwdFlat
							tryConfirmHit(model, p, hitPos, hitNormal)
						end
					end
				end
			end
		end
	end

	return { hand = curHand, base = curBase, tip = curTip, boxCF = curBoxCF }
end

function HitDetector.registerTargetHit(self, targetModel, hitPos, hitNormal, spec)
	local heavy = (spec.ragdollKind == 'ragdoll') or (self.weaponCfg.mass >= 22)
	VFX.spawnHitFX(hitPos, hitNormal, self.weaponCfg, heavy)
	Audio.playHit(hitPos, self.weaponCfg.element, heavy)

	local stop = Feel.hitstop(spec.hitstop, heavy)
	if stop > 0 then
		self.hitstopUntil = math.max(self.hitstopUntil, os.clock() + stop)
	end
	Feel.flashTarget(targetModel, self.weaponCfg.primaryColor, stop + 0.16)
	Feel.impact(targetModel:GetPivot().Position - self.hrp.Position, (spec.shake or 0.4) * (if heavy then 1.25 else 1.0))

	local dir = (targetModel:GetPivot().Position - self.hrp.Position)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	flatDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else self.hrp.CFrame.LookVector

	self.character:SetAttribute('LastHitTarget', targetModel.Name)
	if self.hitRemote then
		self.hitRemote:FireServer(
			self.weaponId,
			targetModel,
			hitPos,
			flatDir,
			spec.damage or 20,
			spec.knockback or 28,
			spec.upLift or 8,
			spec.ragdollKind or 'stagger'
		)
	end
end

return HitDetector
```

### `src/shared/WeaponsController/init.luau` (299 lines)

```luau
--!strict
-- Thin orchestrator for modular Horizon weapon combat (ControllerModules.*).
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')

local WeaponsFolder = script
local Config = require(WeaponsFolder.Config)
local Audio = require(WeaponsFolder.Audio)
local AnimBridge = require(WeaponsFolder.AnimBridge)

local OffhandManager = require(script:WaitForChild('OffhandManager'))
local PoseDriver = require(script:WaitForChild('PoseDriver'))
local AttackRunner = require(script:WaitForChild('AttackRunner'))
local WeaponSkills = require(script:WaitForChild('WeaponSkills'))

local WeaponController = {}
WeaponController.__index = WeaponController

local function isRagdollBlocked(character)
	local activeMode = character:GetAttribute('ActiveRagdollMode')
	if activeMode ~= nil and activeMode ~= 'ActiveWalk' then
		return true
	end
	local ragState = character:GetAttribute('RagdollState')
	if ragState ~= nil and ragState ~= 'ActiveWalk' then
		return true
	end
	if character:GetAttribute('RagdollStaggering') == true then
		return true
	end
	local downed = character:GetAttribute('SurvivalDownedState')
	if type(downed) == 'string' and downed ~= '' and downed ~= 'None' then
		return true
	end
	return false
end

local function getRemotes()
	local f = ReplicatedStorage:WaitForChild('WeaponRemotes', 10)
	if not f then return nil, nil, nil end
	return f:WaitForChild('WeaponHit', 5), f:WaitForChild('WeaponSlam', 5), f:WaitForChild('WeaponVFXBroadcast', 5)
end

function WeaponController.new(character)
	local self = setmetatable({}, WeaponController)
	self.character = character
	self.humanoid = character:WaitForChild('Humanoid')
	self.hrp = character:WaitForChild('HumanoidRootPart')
	self.player = Players.LocalPlayer

	self.conns = {}
	self.toolConns = {}
	self.equippedTool = nil
	self.weaponId = nil
	self.weaponCfg = nil
	self.offhandModel = nil

	self.comboStep = 0
	self.comboResetAt = 0
	self.bufferedCombo = false
	self.attacking = false
	self.attackKind = nil -- 'combo' | 'slam' | 'dive'
	self.attackSpec = nil
	self.animClipName = nil
	self.animTime = 0
	self.animDur = 0
	self.attackWindupFired = false
	self.attackSwingSfxFired = false
	self.attackWaveFired = false
	self.attackJumpFired = false
	self.attackImpactFired = false
	self.diveLanded = false
	self.diveStartY = 0
	self.divePeakY = 0
	self.hitTargets = {}
	self.hitstopUntil = 0
	self.slamCooldownEnd = 0
	self.equipGraceUntil = 0
	self.prevBlade = nil
	self.prevOffBlade = nil
	self.destroyed = false

	-- Animation blending state (smooth pose-to-pose transitions with zero snapping).
	self.joints = {}
	self.lastPose = {}
	self.blendFromPose = {}
	self.sampleBuf = {}
	self.holdBuf = {}
	self.holdWalkBuf = {}
	self.holdWalkMask = nil
	self.holdWalkAlpha = 0
	self.carryIdleClip = nil
	self.carryWalkClip = nil
	self.carryTime = 0
	self.carryWalkTime = 0
	self.blendInElapsed = 0
	self.blendInDur = 0.10
	self.blendOutActive = false
	self.blendOutElapsed = 0
	self.blendOutDur = 0.22
	self.blendOutFromPose = {}
	self.overrideWeight = 0
	self.holdWeight = 0
	self.curFullBody = false
	self.lastAttackFullBody = false
	self.lowerBodyBlend = 0
	self.lastAttackLowerBlend = 0
	self.turnTargetDir = nil
	self.turnBlendActive = false

	PoseDriver.collectJoints(self)

	-- Short damped impulse actuator for authentic attack lunge & air-dive plunge.
	local rootAtt = self.hrp:FindFirstChild('RootRigAttachment')
	self.lungeLV = nil
	if rootAtt then
		local lv = Instance.new('LinearVelocity')
		lv.Name = 'WeaponLungeVelocity'
		lv.Attachment0 = rootAtt
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.xAxis
		lv.SecondaryTangentAxis = Vector3.zAxis
		lv.MaxForce = 60000
		lv.PlaneVelocity = Vector2.zero
		lv.Enabled = false
		lv.Parent = self.hrp
		self.lungeLV = lv
	end
	self.lungeDir = Vector3.zero
	self.lungeSpeed = 0

	self.hitRemote, self.slamRemote, self.vfxRemote = getRemotes()
	local remoteFolder = ReplicatedStorage:WaitForChild('WeaponRemotes', 10)
	self.skillRemote = remoteFolder and remoteFolder:WaitForChild('WeaponSkill', 5)
	self.inputCtx = nil
	local inputs = ReplicatedStorage:FindFirstChild('Inputs')
	if inputs then
		self.inputCtx = inputs:FindFirstChild('WeaponContext')
	end

	self.bridgeFn = function(dt)
		PoseDriver.applyAnimPose(self, dt)
	end
	AnimBridge.register(character, self.bridgeFn)
	character:SetAttribute('WeaponOverrideWeight', 0)

	self:bindEvents()
	return self
end

function WeaponController:onToolEquipped(tool)
	local wId = tool:GetAttribute('WeaponId')
	local cfg = wId and Config.weapons[wId]
	if not cfg then return end
	if self.equippedTool == tool then return end

	AttackRunner.cancelAttack(self)
	self.equippedTool = tool
	self.weaponId = wId
	self.weaponCfg = cfg
	self.comboStep = 0
	self.comboResetAt = 0
	self.equipGraceUntil = os.clock() + 0.08

	PoseDriver.setupToolPoses(self, wId)

	if cfg.isDualWield then
		OffhandManager.attachOffhand(self, tool)
	else
		OffhandManager.clearOffhand(self)
	end

	if self.inputCtx then self.inputCtx.Enabled = true end
	self.character:SetAttribute('EquippedWeapon', wId)
	self.character:SetAttribute('WeaponComboStep', 0)
	-- Each weapon keeps its own E cooldown, so swapping does not reset it.
	self.slamCooldownEnd = (self.skillReady and self.skillReady[wId]) or 0
	self.character:SetAttribute('WeaponSlamReadyAt', self.slamCooldownEnd)
	Audio.playEquip(self.hrp.Position)
end

function WeaponController:onToolUnequipped(tool)
	if self.equippedTool ~= tool then return end
	AttackRunner.cancelAttack(self)
	OffhandManager.clearOffhand(self)
	self.equippedTool = nil
	self.weaponId = nil
	self.weaponCfg = nil
	PoseDriver.clearToolPoses(self)
	if self.inputCtx then self.inputCtx.Enabled = false end
	self.character:SetAttribute('EquippedWeapon', nil)
	self.character:SetAttribute('WeaponComboStep', 0)
end

function WeaponController:tryPrimaryAttack()
	AttackRunner.tryPrimaryAttack(self)
end

function WeaponController:tryGroundSlam()
	AttackRunner.tryGroundSlam(self)
end

function WeaponController:faceCamera()
	local dir = AttackRunner.getFaceDirection(self)
	AttackRunner.alignFacingToDir(self, dir)
	return dir
end


function WeaponController:step(dt)
	if self.destroyed or not self.character.Parent or self.humanoid.Health <= 0 then return end
	local stepDt = math.min(dt, 0.05)
	if isRagdollBlocked(self.character) then
		if self.attacking then AttackRunner.cancelAttack(self) end
		return
	end
	AttackRunner.step(self, stepDt)
end

function WeaponController:hookTool(tool)
	if not tool:IsA('Tool') or self.toolConns[tool] then return end
	if not tool:GetAttribute('WeaponId') or tool:GetAttribute('IsBallisticGun') == true then return end
	local conns = {}
	table.insert(conns, tool.Equipped:Connect(function()
		self:onToolEquipped(tool)
	end))
	table.insert(conns, tool.Unequipped:Connect(function()
		self:onToolUnequipped(tool)
	end))
	self.toolConns[tool] = conns
	if tool.Parent == self.character then
		self:onToolEquipped(tool)
	end
end

function WeaponController:bindEvents()
	table.insert(self.conns, self.character.ChildAdded:Connect(function(ch)
		self:hookTool(ch)
	end))
	local bp = self.player and self.player:FindFirstChildOfClass('Backpack')
	if bp then
		table.insert(self.conns, bp.ChildAdded:Connect(function(ch)
			self:hookTool(ch)
		end))
		for _, ch in bp:GetChildren() do
			self:hookTool(ch)
		end
	end
	for _, ch in self.character:GetChildren() do
		self:hookTool(ch)
	end

	if self.inputCtx then
		local atk = self.inputCtx:FindFirstChild('PrimaryAttack')
		if atk and atk:IsA('InputAction') then
			table.insert(self.conns, atk.Pressed:Connect(function()
				if UserInputService:GetFocusedTextBox() then return end
				self:tryPrimaryAttack()
			end))
		end
		local slm = self.inputCtx:FindFirstChild('GroundSlam')
		if slm and slm:IsA('InputAction') then
			table.insert(self.conns, slm.Pressed:Connect(function()
				if UserInputService:GetFocusedTextBox() then return end
				self:tryGroundSlam()
			end))
			table.insert(self.conns, slm.Released:Connect(function()
				WeaponSkills.release(self)
			end))
		end
	end

	table.insert(self.conns, RunService.PreSimulation:Connect(function(dt)
		self:step(dt)
	end))
end

function WeaponController:destroy()
	self.destroyed = true
	AnimBridge.unregister(self.character, self.bridgeFn)
	self.character:SetAttribute('WeaponOverrideWeight', 0)
	AttackRunner.cancelAttack(self)
	OffhandManager.clearOffhand(self)
	if self.inputCtx then self.inputCtx.Enabled = false end
	if self.lungeLV then self.lungeLV:Destroy(); self.lungeLV = nil end
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	for _, list in self.toolConns do
		for _, c in list do c:Disconnect() end
	end
	table.clear(self.toolConns)
end

return WeaponController
```

### `src/shared/WeaponsController/OffhandManager.luau` (61 lines)

```luau
--!strict
-- Offhand katana weld/cleanup and weapon trail toggling helpers for WeaponController.
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local VFX = require(script.Parent:WaitForChild('Vfx'))

local OffhandManager = {}

function OffhandManager.clearOffhand(self)
	if self.offhandModel then
		self.offhandModel:Destroy()
		self.offhandModel = nil
	end
end

function OffhandManager.attachOffhand(self, tool)
	OffhandManager.clearOffhand(self)
	-- Read from ReplicatedStorage.WeaponTemplates so the unwelded offhand model never drops from StarterPack into the void.
	local templates = ReplicatedStorage:FindFirstChild('WeaponTemplates')
	local src = tool:FindFirstChild('OffhandKatana') or (templates and templates:FindFirstChild('OffhandKatana'))
	if not src then return end
	local leftHand = self.character:FindFirstChild('LeftHand') or self.character:FindFirstChild('LeftLowerArm')
	if not leftHand then return end

	local clone = src:Clone()
	clone.Name = 'EquippedOffhandKatana'
	local offHandle = clone:FindFirstChild('OffhandHandle')
	if not offHandle then
		clone:Destroy()
		return
	end
	clone.PrimaryPart = offHandle
	-- Exact RightGrip parity on LeftGripAttachment with mirrored X/roll angle.
	local leftGripAtt = leftHand:FindFirstChild('LeftGripAttachment')
	local baseCF = if leftGripAtt then leftGripAtt.WorldCFrame else leftHand.CFrame * CFrame.Angles(math.rad(-90), 0, 0)
	clone:PivotTo(baseCF * tool.Grip:Inverse())
	for _, p in clone:GetDescendants() do
		if p:IsA('BasePart') then
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
		end
	end
	clone.Parent = self.character
	local w = Instance.new('WeldConstraint')
	w.Part0 = leftHand
	w.Part1 = offHandle
	w.Parent = offHandle
	self.offhandModel = clone
end

function OffhandManager.setTrails(self, enabled)
	VFX.setTrailsEnabled(self.equippedTool, enabled)
	if self.offhandModel then
		VFX.setTrailsEnabled(self.offhandModel, enabled)
	end
end

return OffhandManager
```

### `src/shared/WeaponsController/PoseDriver.luau` (330 lines)

```luau
--!strict
-- Joint collection, pose capture, cubic crossfade blending, carry loops, and PreSimulation pose driver.
local WeaponsFolder = script.Parent
local AnimData = require(WeaponsFolder:WaitForChild('AnimData'))


local PoseDriver = {}

local function easeInOutCubic(t)
	t = math.clamp(t, 0, 1)
	if t < 0.5 then
		return 4 * t * t * t
	end
	local f = -2 * t + 2
	return 1 - (f * f * f) * 0.5
end

function PoseDriver.isAirborne(humanoid)
	local st = humanoid:GetState()
	return (humanoid.FloorMaterial == Enum.Material.Air)
		or (st == Enum.HumanoidStateType.Jumping)
		or (st == Enum.HumanoidStateType.Freefall)
end

function PoseDriver.collectJoints(self)
	for _, b in AnimData.BONES do
		local j = self.character:FindFirstChild(b, true)
		if j and j:IsA('AnimationConstraint') then
			self.joints[b] = j
		end
	end
	if not self.joints.RightShoulder then
		task.spawn(function()
			local t0 = os.clock()
			while not self.destroyed and os.clock() - t0 < 4 do
				local okAll = true
				for _, b in AnimData.BONES do
					if not self.joints[b] then
						local j = self.character:FindFirstChild(b, true)
						if j and j:IsA('AnimationConstraint') then
							self.joints[b] = j
						else
							okAll = false
						end
					end
				end
				if okAll then break end
				task.wait(0.1)
			end
		end)
	end
end

function PoseDriver.captureLivePose(self, outTable)
	for _, b in AnimData.BONES do
		local j = self.joints[b]
		if j and j.Parent and j.IsKinematic then
			outTable[b] = j.Transform
		else
			outTable[b] = CFrame.identity
		end
	end
end

function PoseDriver.beginBlendIn(self, dur, fullBody)
	PoseDriver.captureLivePose(self, self.blendFromPose)
	self.blendInElapsed = 0
	self.blendInDur = dur or 0.12
	self.blendOutActive = false
	self.curFullBody = fullBody == true
	self.lastAttackFullBody = self.curFullBody
	self.lowerBodyBlend = if fullBody == true then 1.0 else (self.overrideWeight or 0.0)
	self.lastAttackLowerBlend = self.lowerBodyBlend
end

function PoseDriver.beginBlendOut(self, dur)
	for _, b in AnimData.BONES do
		self.blendOutFromPose[b] = self.lastPose[b] or (self.joints[b] and self.joints[b].Transform) or CFrame.identity
	end
	self.lastAttackLowerBlend = self.lowerBodyBlend
	self.blendOutActive = true
	self.blendOutElapsed = 0
	self.blendOutDur = dur or 0.26
end

function PoseDriver.setupToolPoses(self, wId)
	table.clear(self.holdBuf)
	local readyKey = ({ Greatsword = 'READY_2H', Warhammer = 'READY_HEAVY', Halberd = 'READY_POLE', TwinKatanas = 'READY_TWIN' })[wId]
	local readyName = readyKey and AnimData.resolve(wId, readyKey)
	local readyPose = (readyName and AnimData.READY and AnimData.READY[readyName]) or AnimData.HOLD_POSES[wId]
	if readyPose then
		AnimData.poseToTransforms(readyPose, self.holdBuf)
	end
	table.clear(self.holdWalkBuf)
	local hwp = AnimData.HOLD_WALK_POSES and AnimData.HOLD_WALK_POSES[wId]
	if hwp then
		AnimData.poseToTransforms(hwp, self.holdWalkBuf)
		self.holdWalkMask = AnimData.HOLD_WALK_BONES and AnimData.HOLD_WALK_BONES[wId] or nil
	else
		-- Default mask keeps upper body locked on weapon while releasing legs to ALS on movement.
		local hp = AnimData.HOLD_POSES[wId] or readyPose
		if hp then
			AnimData.poseToTransforms(hp, self.holdWalkBuf)
			-- Preserve READY torso orientation when walking hands Root back to ALS, keeping heavy weapons trailing behind.
			if readyPose and self.holdWalkBuf.Waist then
				local ry = math.rad(readyPose.RootYaw or 0)
				local rp = math.rad(readyPose.RootPitch or 0)
				local rr = math.rad(readyPose.RootRoll or 0)
				self.holdWalkBuf.Waist = CFrame.Angles(rp, ry, rr) * self.holdWalkBuf.Waist
			end
		end
		self.holdWalkMask = {
			Waist = true, Neck = true,
			RightShoulder = true, RightElbow = true, RightWrist = true,
			LeftShoulder = true, LeftElbow = true, LeftWrist = true,
		}
	end
	self.holdWalkAlpha = 0
	self.carryTime = 0
	self.carryWalkTime = 0
	local idleName = AnimData.VARIANTS and AnimData.VARIANTS[wId] and AnimData.VARIANTS[wId].IDLE
	local walkName = AnimData.VARIANTS and AnimData.VARIANTS[wId] and AnimData.VARIANTS[wId].WALK
	self.carryIdleClip = if idleName and AnimData.CLIPS[idleName] and AnimData.CLIPS[idleName].frames then idleName else nil
	self.carryWalkClip = if walkName and AnimData.CLIPS[walkName] and AnimData.CLIPS[walkName].frames then walkName else nil
	if self.carryIdleClip then
		AnimData.sampleClip(self.carryIdleClip, 0, self.holdBuf, wId)
	end
	if self.carryWalkClip then
		AnimData.sampleClip(self.carryWalkClip, 0, self.sampleBuf, wId)
		for _, b in AnimData.BONES do
			if not AnimData.LOWER_BODY[b] then
				self.holdWalkBuf[b] = self.sampleBuf[b]
			end
		end
		-- Keep left arm and legs driven by ALS while moving.
		self.holdWalkMask = {
			Waist = true, Neck = true,
			RightShoulder = true, RightElbow = true, RightWrist = true,
		}
	end
end

function PoseDriver.clearToolPoses(self)
	self.holdWeight = 0
	self.holdWalkMask = nil
	self.carryIdleClip = nil
	self.carryWalkClip = nil
	self.carryTime = 0
	self.carryWalkTime = 0
end

-- Runs deterministically right after ALS + ProceduralGait on the exact same PreSimulation frame!
function PoseDriver.applyAnimPose(self, dt)
	if self.destroyed or not self.character.Parent or self.humanoid.Health <= 0 then return end
	if self.character:GetAttribute('DuelLockedOn') == true or self.character:GetAttribute('SurvivalDuelLockedOn') == true then return end
	local activeMode = self.character:GetAttribute('ActiveRagdollMode')
	local ragState = self.character:GetAttribute('RagdollState')
	local downed = self.character:GetAttribute('SurvivalDownedState')
	local blocked = (activeMode ~= nil and activeMode ~= 'ActiveWalk')
		or (ragState ~= nil and ragState ~= 'ActiveWalk')
		or self.character:GetAttribute('RagdollStaggering') == true
		or (type(downed) == 'string' and downed ~= '' and downed ~= 'None')
	if blocked then
		self.overrideWeight = 0
		self.holdWeight = 0
		self.character:SetAttribute('WeaponOverrideWeight', 0)
		return
	end

	local stepDt = math.min(dt, 0.05)

	-- Keep locomotion carry alpha live even during attacks so blend-out lands on the true state.
	local targetHold = 0
	local hasWalkHold = self.holdWalkMask ~= nil
	local vel = self.hrp.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local moveMag = self.humanoid.MoveDirection.Magnitude
	local isMoving = (moveMag > 0.12) or (flatSpeed > 1.8 and not self.attacking)
	local targetWalkAlpha = if hasWalkHold and (moveMag > 0.12 or (flatSpeed > 1.8 and not self.attacking)) then 1 else 0
	self.holdWalkAlpha += (targetWalkAlpha - self.holdWalkAlpha) * (1 - math.exp(-7.5 * stepDt))
	if self.equippedTool and self.weaponId and AnimData.HOLD_POSES[self.weaponId] then
		if hasWalkHold then
			targetHold = if PoseDriver.isAirborne(self.humanoid) then 0.35 else 1.0
		elseif AnimData.HOLD_WEIGHT_2H then
			-- Exported holds keep arms locked to weapon grip at full weight so the off-hand stays seated.
			local movingFast = moveMag > 0.2 and flatSpeed > 14
			targetHold = if PoseDriver.isAirborne(self.humanoid) then AnimData.HOLD_WEIGHT_2H.air
				elseif movingFast then AnimData.HOLD_WEIGHT_2H.sprint
				else AnimData.HOLD_WEIGHT_2H.idle
		else
			local movingFast = moveMag > 0.2 and flatSpeed > 14
			targetHold = if PoseDriver.isAirborne(self.humanoid) then 0.22 elseif movingFast then 0.42 else 0.88
		end
	end
	if self.character:GetAttribute('SurvivalProneToggled') == true then
		targetHold = 0
	end
	self.holdWeight += (targetHold - self.holdWeight) * (1 - math.exp(-7.5 * stepDt))

	-- Advance looping shoulder-carry clips outside attacks so blend-out lands on live carry pose.
	if not self.attacking then
		if self.carryIdleClip then
			local ic = AnimData.CLIPS[self.carryIdleClip]
			if ic and ic.dur and ic.dur > 0 then
				self.carryTime = (self.carryTime + stepDt) % ic.dur
				AnimData.sampleClip(self.carryIdleClip, self.carryTime, self.holdBuf, self.weaponId)
			end
		end
		if self.carryWalkClip then
			local wc = AnimData.CLIPS[self.carryWalkClip]
			if wc and wc.dur and wc.dur > 0 then
				self.carryWalkTime = (self.carryWalkTime + stepDt) % wc.dur
				AnimData.sampleClip(self.carryWalkClip, self.carryWalkTime, self.sampleBuf, self.weaponId)
				for _, b in AnimData.BONES do
					if not AnimData.LOWER_BODY[b] then
						self.holdWalkBuf[b] = self.sampleBuf[b]
					end
				end
			end
		end
	end

	-- 1. Active combat clip (smooth easeInOutCubic blend-in + continuous lower-body walk blend).
	if self.attacking and self.animClipName then
		AnimData.sampleClip(self.animClipName, self.animTime, self.sampleBuf, self.weaponId)
		local inAlpha = if self.blendInDur > 1e-4 then easeInOutCubic(self.blendInElapsed / self.blendInDur) else 1
		if self.blendInElapsed < self.blendInDur then
			self.blendInElapsed += stepDt
		end
		-- Keep full-body v3 footwork/steps active on every attack, even when holding WASD.
		local targetLower = 1.0
		self.lowerBodyBlend += (targetLower - self.lowerBodyBlend) * (1 - math.exp(-10.0 * stepDt))
		self.overrideWeight = inAlpha * self.lowerBodyBlend
		self.lastAttackFullBody = (self.lowerBodyBlend > 0.35)
		self.character:SetAttribute('WeaponOverrideWeight', self.overrideWeight)

		for _, b in AnimData.BONES do
			local j = self.joints[b]
			local targetCF = self.sampleBuf[b]
			if j and j.Parent and j.IsKinematic and targetCF then
				local liveCF = j.Transform
				if AnimData.LOWER_BODY[b] then
					-- Blend from captured pre-attack/chained leg pose to avoid flashing ALS walk between combos.
					local fromCF = self.blendFromPose[b] or liveCF
					j.Transform = fromCF:Lerp(targetCF, inAlpha * self.lowerBodyBlend)
				else
					local fromCF = self.blendFromPose[b] or liveCF
					j.Transform = fromCF:Lerp(targetCF, inAlpha)
				end
				self.lastPose[b] = j.Transform
			end
		end
		return
	end

	-- 2. Smooth blend-out after attack finishes (returns gracefully to ready/walk hold or ALS!).
	if self.blendOutActive then
		self.blendOutElapsed += stepDt
		local u = math.clamp(self.blendOutElapsed / math.max(0.05, self.blendOutDur), 0, 1)
		local e = easeInOutCubic(u)
		local remain = 1 - e
		local lbRemain = (self.lastAttackLowerBlend or 0) * remain
		self.lowerBodyBlend = lbRemain
		self.overrideWeight = lbRemain
		self.character:SetAttribute('WeaponOverrideWeight', self.overrideWeight)

		for _, b in AnimData.BONES do
			local j = self.joints[b]
			if j and j.Parent and j.IsKinematic then
				local baseCF = j.Transform
				local holdCF = self.holdBuf[b]
				if holdCF and self.holdWeight > 0.01 then
					if self.holdWalkMask and self.holdWalkAlpha > 0.01 then
						if self.holdWalkMask[b] and self.holdWalkBuf[b] then
							baseCF = baseCF:Lerp(holdCF:Lerp(self.holdWalkBuf[b], self.holdWalkAlpha), self.holdWeight)
						else
							baseCF = baseCF:Lerp(holdCF, self.holdWeight * (1 - self.holdWalkAlpha))
						end
					else
						baseCF = baseCF:Lerp(holdCF, self.holdWeight)
					end
				end
				local fromCF = self.blendOutFromPose[b] or baseCF
				if AnimData.LOWER_BODY[b] then
					j.Transform = baseCF:Lerp(fromCF, lbRemain)
				else
					j.Transform = fromCF:Lerp(baseCF, e)
				end
				self.lastPose[b] = j.Transform
			end
		end
		if u >= 1 then
			self.blendOutActive = false
			self.overrideWeight = 0
			self.lowerBodyBlend = 0
			self.lastAttackLowerBlend = 0
			self.character:SetAttribute('WeaponOverrideWeight', 0)
		end
		return
	end

	-- 3. Calm athletic weapon carry hold (crossfades idle <-> walk carry when defined; keeps ALS legs & free arm alive).
	self.overrideWeight = 0
	self.character:SetAttribute('WeaponOverrideWeight', 0)
	if self.holdWeight > 0.01 and self.equippedTool then
		local wa = self.holdWalkAlpha
		for b, holdCF in self.holdBuf do
			local j = self.joints[b]
			if j and j.Parent and j.IsKinematic then
				local w = self.holdWeight
				if self.holdWalkMask and wa > 0.01 then
					if self.holdWalkMask[b] and self.holdWalkBuf[b] then
						local blended = holdCF:Lerp(self.holdWalkBuf[b], wa)
						j.Transform = j.Transform:Lerp(blended, w)
					else
						-- Fade non-masked bones (e.g. left arm on 1H shoulder carry) cleanly back to ALS swing
						j.Transform = j.Transform:Lerp(holdCF, w * (1 - wa))
					end
				else
					j.Transform = j.Transform:Lerp(holdCF, w)
				end
				self.lastPose[b] = j.Transform
			end
		end
	end
end

return PoseDriver
```

### `src/shared/WeaponsController/SkillMath.luau` (38 lines)

```luau
--!strict
-- Rules shared by the client prediction and the server, so both agree on reach.
local SkillMath = {}

function SkillMath.solarWave(sk, charge)
	local c = math.clamp(charge or 0, 0, 1)
	return {
		range = sk.minRange + (sk.range - sk.minRange) * c,
		width = sk.minWidth + (sk.width - sk.minWidth) * c,
		damage = sk.minDamage + (sk.damage - sk.minDamage) * c,
		knockback = 30 + 35 * c,
	}
end

-- Distance along dir until solid scenery. Characters are ignored.
function SkillMath.clearRange(origin, dir, maxRange)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local excluded = {}
	local vfx = workspace:FindFirstChild('WeaponVFX')
	if vfx then table.insert(excluded, vfx) end
	for _ = 1, 12 do
		params.FilterDescendantsInstances = excluded
		local hit = workspace:Raycast(origin, dir * maxRange, params)
		if not hit then return maxRange end
		local model = hit.Instance:FindFirstAncestorOfClass('Model')
		if model and model:FindFirstChildOfClass('Humanoid') then
			table.insert(excluded, model)
		else
			return math.max(0, (hit.Position - origin).Magnitude - 2)
		end
	end
	return maxRange
end

return SkillMath
```

### `src/shared/WeaponsController/Vfx/GroundSlamFX.luau` (781 lines)

```luau
--!strict
-- Scripted ground-textured seismic ripple crater VFX (slab rings, fissures, shockwaves, rubble, dust).
local Debris = game:GetService('Debris')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')

local Primitives = require(script.Parent:WaitForChild('Primitives'))
local vfxFolder = Primitives.vfxFolder
local makeVFXPart = Primitives.makeVFXPart
local orthonormalFrameFromNormal = Primitives.orthonormalFrameFromNormal
local gatherGroundTextures = Primitives.gatherGroundTextures
local applyGroundStyle = Primitives.applyGroundStyle

local GroundSlamFX = {}

-- Set true buat HP kentang: batu lebih sederhana, part jauh lebih sedikit.
GroundSlamFX.LowDetail = false

local WHITE_FACES = { Enum.NormalId.Right, Enum.NormalId.Left }

-- Warna & material bagian dalam batu yang kelihatan setelah tanah pecah.
local function innerLayer(mat, col)
	if mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass or mat == Enum.Material.Ground or mat == Enum.Material.Mud then
		return Enum.Material.Ground, Color3.fromRGB(92, 66, 46)
	elseif mat == Enum.Material.Sand or mat == Enum.Material.Sandstone then
		return Enum.Material.Sandstone, col:Lerp(Color3.fromRGB(112, 82, 52), 0.45)
	elseif mat == Enum.Material.Snow or mat == Enum.Material.Ice or mat == Enum.Material.Glacier then
		return Enum.Material.Glacier, col:Lerp(Color3.fromRGB(96, 132, 166), 0.45)
	end
	return Enum.Material.Slate, col:Lerp(Color3.fromRGB(30, 28, 30), 0.45)
end

local function newRock()
	return { parts = {}, offsets = {}, textures = {} }
end

local function addPiece(rock, style, size, offset, isTop, shade, className)
	local mat = if isTop then style.mat else style.inMat
	local col = if isTop then style.col else style.inCol
	col = col:Lerp(Color3.new(0, 0, 0), shade)
	local part = makeVFXPart(size, offset, col, mat, nil, 0, className)
	if isTop then
		if style.variant ~= '' then part.MaterialVariant = style.variant end
		part.Reflectance = style.reflectance
	end
	part.Parent = style.parent
	table.insert(rock.parts, part)
	table.insert(rock.offsets, offset)
	return part
end

local function addTexture(rock, style, part, face)
	for _, src in style.texList do
		local t = Instance.new('Texture')
		t.Texture = src.Texture
		t.Color3 = src.Color3
		t.StudsPerTileU = src.StudsPerTileU
		t.StudsPerTileV = src.StudsPerTileV
		t.Transparency = src.Transparency
		t.OffsetStudsU = math.random() * 8
		t.OffsetStudsV = math.random() * 8
		t.Face = face
		t.Parent = part
		table.insert(rock.textures, t)
	end
end

-- Satu permukaan segitiga = dua WedgePart. `center` dipakai buat menentukan sisi luar.
local function addTriangle(rock, style, a, b, c, center, isTop, shade)
	local outward = (b - a):Cross(c - a)
	if outward.Magnitude < 1e-4 then return end
	outward = outward.Unit
	if outward:Dot((a + b + c) / 3 - center) < 0 then outward = -outward end

	-- pastikan bc adalah sisi terpanjang
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b

	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local thick = style.thick
	local inset = outward * (-thick * 0.5)

	local halves = {
		{ Vector3.new(thick, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2 + inset, right, up, back) },
		{ Vector3.new(thick, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2 + inset, -right, up, -back) },
	}
	for _, half in halves do
		local cf = half[2]
		local part = addPiece(rock, style, half[1], cf, isTop, shade, 'WedgePart')
		if isTop then
			addTexture(rock, style, part, WHITE_FACES[if cf.RightVector:Dot(outward) >= 0 then 1 else 2])
		end
	end
end

local function rand(a, b)
	return a + (b - a) * math.random()
end

-- Bongkahan bersegi: alas lebar, puncak patah miring, sisi tidak rata.
-- sides = jumlah sudut (3..6), peak = tinggi ujung runcing relatif terhadap h.
local function buildRock(style, w, h, d, sides, peak, darken)
	local rock = newRock()
	local bottom, top = {}, {}
	local slope = rand(0.1, 0.35) * h
	for i = 1, sides do
		local ang = (i + rand(-0.28, 0.28)) / sides * math.pi * 2 + math.pi / sides
		local x, z = math.cos(ang), math.sin(ang)
		local kb, kt = rand(0.56, 0.72), rand(0.42, 0.68)
		bottom[i] = Vector3.new(x * w * kb, -h * 0.5, z * d * kb)
		top[i] = Vector3.new(x * w * kt, h * 0.5 + rand(-0.22, 0.18) * h - z * slope, z * d * kt)
	end
	local apex = Vector3.new(rand(-0.18, 0.18) * w, h * (0.5 + peak), rand(-0.22, 0.12) * d)
	local center = Vector3.zero
	local waist = nil
	if sides >= 5 then
		waist = {}
		for i = 1, sides do
			local mid = top[i] + (bottom[i] - top[i]) * rand(0.2, 0.42)
			local bulge = rand(0.85, 1.45)
			waist[i] = Vector3.new(mid.X * bulge, mid.Y, mid.Z * bulge)
		end
	end

	for i = 1, sides do
		local j = i % sides + 1
		addTriangle(rock, style, top[i], top[j], apex, center, true, darken + rand(0, 0.14))
		local shade = rand(0, 0.28) -- tiap sisi beda terang biar faset-nya kebaca
		if waist then
			-- kerak tipis warna tanah asli di atas, lapisan dalam bergerigi di bawahnya
			addTriangle(rock, style, waist[i], waist[j], top[j], center, true, darken + 0.3)
			addTriangle(rock, style, waist[i], top[j], top[i], center, true, darken + 0.38)
			addTriangle(rock, style, bottom[i], bottom[j], waist[j], center, false, shade)
			addTriangle(rock, style, bottom[i], waist[j], waist[i], center, false, shade + 0.1)
		else
			addTriangle(rock, style, bottom[i], bottom[j], top[j], center, false, shade)
			addTriangle(rock, style, bottom[i], top[j], top[i], center, false, shade + 0.05)
		end
	end
	-- isi tengah supaya tidak tembus pandang di sambungan
	addPiece(rock, style, Vector3.new(w, h * 1.5, d) * (if sides >= 5 then 0.55 else 0.32), CFrame.new(0, -h * 0.12, 0), false, 0.3)
	return rock
end

-- Serpihan runcing empat sisi (cuma 8 wedge), buat puing & cincin luar.
local function buildShard(style, w, h, d, darken, topChance)
	local rock = newRock()
	local v = {
		Vector3.new(rand(-0.15, 0.15) * w, h * 0.62, rand(-0.15, 0.15) * d),
		Vector3.new(-w * rand(0.45, 0.65), -h * 0.35, d * rand(0.3, 0.55)),
		Vector3.new(w * rand(0.45, 0.65), -h * rand(0.25, 0.45), d * rand(0.25, 0.5)),
		Vector3.new(rand(-0.2, 0.2) * w, -h * rand(0.3, 0.5), -d * rand(0.45, 0.65)),
	}
	local center = (v[1] + v[2] + v[3] + v[4]) / 4
	for i, face in { { 1, 2, 3 }, { 1, 3, 4 }, { 1, 4, 2 }, { 2, 4, 3 } } do
		addTriangle(rock, style, v[face[1]], v[face[2]], v[face[3]], center, i == 1 or math.random() < topChance, darken + rand(0, 0.22))
	end
	addPiece(rock, style, Vector3.new(w * 0.3, h * 0.3, d * 0.3), CFrame.new(center), false, 0.3)
	return rock
end

-- Gabungkan `child` ke `rock` dengan posisi lokal `at`.
local function attachRock(rock, child, at)
	for i, part in child.parts do
		table.insert(rock.parts, part)
		table.insert(rock.offsets, at * child.offsets[i])
	end
	table.move(child.textures, 1, #child.textures, #rock.textures + 1, rock.textures)
end

local function moveRock(rock, cf)
	local cfs = table.create(#rock.parts)
	for i, offset in rock.offsets do
		cfs[i] = cf * offset
	end
	workspace:BulkMoveTo(rock.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function fadeRock(rock, alpha)
	for _, part in rock.parts do
		part.Transparency = alpha
	end
	for _, t in rock.textures do
		t.Transparency = math.max(t.Transparency, alpha)
	end
end

-- Tata letak retakan di bidang tanah (x, z). Tiap node: posisi, jarak tempuh d, dan setengah lebar w.
local function buildCrackPaths(radius, angles, sc, low)
	local paths, mains = {}, {}
	local function node(x, z, d, w)
		return { x = x, z = z, d = d, w = w }
	end

	-- ranting: jalan zig-zag dari satu node ke arah tertentu
	local function branch(from, heading, length, width, steps, kind)
		local nodes = { node(from.x, from.z, from.d, width) }
		local x, z, d = from.x, from.z, from.d
		for k = 1, steps do
			local step = length / steps * rand(0.7, 1.3)
			local h = heading + (if k % 2 == 0 then -1 else 1) * rand(0.2, 0.65)
			x += math.cos(h) * step
			z += math.sin(h) * step
			d += step
			nodes[k + 1] = node(x, z, d, width * (1 - k / steps))
		end
		table.insert(paths, { nodes = nodes, kind = kind })
		return nodes
	end

	local steps = if low then 5 else 8
	for i, ang in angles do
		local length = radius * rand(0.85, 1.22)
		local nodes = { node(0, 0, 0, 0.34 * sc) }
		local side = if math.random() < 0.5 then 1 else -1
		for k = 1, steps do
			local f = k / steps
			local r = length * f * (if k < steps then rand(0.93, 1.07) else 1)
			side = -side
			local a = ang + side * rand(0.25, 1) * math.min(0.22, 0.95 * sc / r)
			local x, z = math.cos(a) * r, math.sin(a) * r
			local prev = nodes[k]
			local d = prev.d + math.sqrt((x - prev.x) ^ 2 + (z - prev.z) ^ 2)
			nodes[k + 1] = node(x, z, d, 0.34 * sc * (1 - f) ^ 0.7)
		end
		mains[i] = nodes
		table.insert(paths, { nodes = nodes, kind = 'main' })

		for b = 1, if low then 1 else 3 do
			local k = math.min(steps, 1 + b * 2 - math.random(0, 1))
			local from, prev = nodes[k], nodes[k - 1] or nodes[k]
			local heading = math.atan2(from.z - prev.z, from.x - prev.x)
			if k == 1 then heading = ang end
			local turn = (if b % 2 == 0 then -1 else 1) * rand(0.6, 1.15)
			local twig = branch(from, heading + turn, radius * rand(0.16, 0.34), from.w * 0.65, 4, 'branch')
			if not low and math.random() < 0.6 then
				branch(twig[3], heading + turn * rand(1.5, 2.1), radius * rand(0.07, 0.14), twig[3].w * 0.7, 2, 'twig')
			end
		end
	end

	-- retakan melingkar putus-putus yang menyambung antar retakan utama
	for _, frac in if low then { 0.55 } else { 0.34, 0.66 } do
		local k = math.clamp(math.floor(frac * steps) + 1, 2, steps)
		for i, nodes in mains do
			if math.random() < 0.3 then continue end
			local a, b = nodes[k], mains[i % #mains + 1][k]
			local link = { node(a.x, a.z, a.d, a.w * 0.45) }
			for s = 1, 3 do
				local t = s / 4
				local x, z = a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t
				local len = math.max(0.1, math.sqrt(x * x + z * z))
				local push = 1 + (math.sin(t * math.pi) * 0.12) + rand(-0.07, 0.07)
				local target = math.sqrt(a.x * a.x + a.z * a.z) * push
				link[s + 1] = node(x / len * target, z / len * target, a.d + (b.d - a.d) * t + math.sin(t * math.pi) * 2, a.w * 0.3)
			end
			link[5] = node(b.x, b.z, b.d, b.w * 0.45)
			table.insert(paths, { nodes = link, kind = 'link' })
		end
	end
	return paths
end

-- Lapisan retakan, dari bawah ke atas: bibir gelap, pendar, lava, inti putih panas.
local CRACK_LAYERS = {
	{ name = 'lip', width = 4.2, height = 0.07, alpha = 0.15, bright = 1, emit = 0 },
	{ name = 'halo', width = 7.0, height = 0.085, alpha = 0.82, bright = 3, emit = 1 },
	{ name = 'lava', width = 2.0, height = 0.10, alpha = 0.05, bright = 3.5, emit = 1 },
	{ name = 'core', width = 0.7, height = 0.115, alpha = 0.0, bright = 8, emit = 1 },
}

GroundSlamFX._buildCrackPaths = buildCrackPaths
GroundSlamFX._buildRock = buildRock
GroundSlamFX._buildShard = buildShard

-- Spawns purely scripted Roblox Ground-Textured Seismic Ripple Crater:
-- concentric staggered ground-textured slab waves erupting outward, recessed dark basin,
-- organic zig-zag glowing fissure veins, flat multi-segment shockwave ring, angular
-- ground-textured rubble wedges, dust wave ring, and bounce lighting.
function GroundSlamFX.spawnGroundSlam(hitPos, groundNormal, groundMat, groundCol, wCfg, scale, groundInst)
	local sc = math.clamp(scale or 1.0, 0.55, 2.2)
	local radius = (wCfg.slamRadius or 15.0) * sc
	local randYaw = math.random() * math.pi * 2
	local baseCF = orthonormalFrameFromNormal(hitPos, groundNormal, Vector3.new(0, 0, -1)) * CFrame.Angles(0, randYaw, 0)
	local texList = gatherGroundTextures(groundInst)
	local matVariant = if groundInst and groundInst:IsA('BasePart') then groundInst.MaterialVariant else ''
	local reflectance = if groundInst and groundInst:IsA('BasePart') then groundInst.Reflectance else 0
	local effMat = if groundInst and groundInst:IsA('BasePart') then groundInst.Material else (groundMat or Enum.Material.Slate)
	local effCol = if groundInst and groundInst:IsA('BasePart') then groundInst.Color else (groundCol or Color3.fromRGB(110, 110, 114))
	local isMetal = (effMat == Enum.Material.Metal or effMat == Enum.Material.DiamondPlate or effMat == Enum.Material.CorrodedMetal)

	local crater = Instance.new('Model')
	crater.Name = 'GroundSlamRipple'
	crater.Parent = vfxFolder

	-- 1. Sunken inner impact basin disc matching exact ground texture (darkened slightly for depth)
	local basinSz = Vector3.new(0.06, radius * 0.72, radius * 0.72)
	local basin = makeVFXPart(
		basinSz, baseCF * CFrame.new(0, 0.025, 0) * CFrame.Angles(0, 0, math.pi / 2),
		effCol, effMat, Enum.PartType.Cylinder, 0.06
	)
	applyGroundStyle(basin, effMat, effCol, matVariant, reflectance, texList, 0.50, false)
	basin.Parent = crater
	task.delay(2.2, function()
		if basin.Parent then
			TweenService:Create(basin, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
			for _, t in basin:GetChildren() do
				if t:IsA('Texture') then
					TweenService:Create(t, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
				end
			end
		end
	end)

	-- 2. Cincin bongkahan: pahlawan di dalam, bongkahan sedang, lalu serpihan luar
	local inMat, inCol = innerLayer(effMat, effCol)
	local style = {
		mat = effMat, col = effCol, inMat = inMat, inCol = inCol,
		variant = matVariant, reflectance = reflectance, texList = texList,
		thick = 0.06 * sc, parent = crater,
	}
	local low = GroundSlamFX.LowDetail

	local ripples = {}
	local function addRing(kind, count, rFrac, widthMul, depthMul, thickness, liftMax, tiltDeg, delayBase, holdSec, darken)
		local r = radius * rFrac
		local arcW = (2 * math.pi * r / count)
		for i = 1, count do
			local a = ((i - 1) / count) * math.pi * 2 + (math.random() - 0.5) * (0.34 / count)
			local big = rand(0.8, 1.25) -- ukuran tidak seragam
			local w = arcW * widthMul * big
			local d = depthMul * sc * big
			local h = thickness * sc * rand(0.8, 1.3)

			local rock
			if kind == 'hero' then
				rock = buildRock(style, w, h, d, if low then 3 else 5, rand(0.15, 0.55), darken)
				-- taring batu yang nongol dari belakang bongkahan
				local fang = buildShard(style, w * 0.42, h * rand(1.2, 1.9), d * 0.35, darken + 0.08, 0.15)
				attachRock(rock, fang, CFrame.new(rand(-0.4, 0.4) * w, h * 0.3, d * rand(0.25, 0.45)) * CFrame.Angles(rand(0.1, 0.45), rand(-1, 1), rand(-0.35, 0.35)))
			elseif kind == 'mid' then
				rock = if low then buildShard(style, w, h * 1.5, d, darken, 0.3) else buildRock(style, w, h, d, 3, rand(0.1, 0.45), darken)
			else
				rock = buildShard(style, w, h * rand(1.3, 2.0), d * 0.75, darken, 0.35)
			end
			if kind ~= 'outer' and not low then
				for _ = 1, 2 do -- kerikil nempel di kaki bongkahan
					local s = rand(0.18, 0.42) * sc
					addPiece(rock, style, Vector3.new(s, s * 0.7, s * 1.2),
						CFrame.new(rand(-0.6, 0.6) * w, -h * 0.1, (if math.random() < 0.5 then -1 else 1) * d * rand(0.5, 0.72))
							* CFrame.Angles(rand(0, 6), rand(0, 6), rand(0, 6)),
						math.random() < 0.4, rand(0, 0.25))
				end
			end

			local radial = Vector3.new(math.cos(a), 0, math.sin(a))
			local yaw = math.atan2(radial.X, radial.Z)
			local slotCF = baseCF * CFrame.new(radial * (r + rand(-0.35, 0.35) * sc)) * CFrame.Angles(0, yaw, 0)
			local yawJitter = (math.random() - 0.5) * math.rad(26)
			local rollJitter = (math.random() - 0.5) * math.rad(20)
			local startY = -h * 1.8
			moveRock(rock, slotCF * CFrame.new(0, startY, 0))

			table.insert(ripples, {
				rock = rock,
				slotCF = slotCF,
				startY = startY,
				peakLift = liftMax * sc * rand(0.8, 1.2),
				peakTilt = math.rad(tiltDeg * rand(0.75, 1.3)),
				yawJitter = yawJitter,
				rollJitter = rollJitter,
				start = os.clock() + math.random() * 0.035,
				riseDur = 0.17 + rFrac * 0.06,
				holdDur = holdSec,
				sinkDur = if holdSec > 0.5 then 0.95 else 0.5,
				settleAsRim = (holdSec > 0.5),
			})
		end
	end

	-- cincin luar dibuat belakangan supaya beban spawn tidak numpuk di satu frame
	local innerCount = math.clamp(math.floor(wCfg.slamCraterWedges or 10), 8, 11)
	addRing('hero', innerCount, 0.40, 1.02, 2.6, 1.6, 1.25, -34, 0.00, 1.95, 0.08)
	task.delay(0.07, function()
		if crater.Parent then addRing('mid', innerCount + 3, 0.69, 1.0, 2.0, 1.0, 0.75, -24, 0.07, 0.3, 0.04) end
	end)
	task.delay(0.15, function()
		if crater.Parent then addRing('outer', innerCount + 6, 1.00, 0.85, 1.8, 0.75, 0.42, -18, 0.15, 0.16, 0) end
	end)

	-- Lantai retak: lempengan segitiga miring di dalam kawah
	local crackCount = if low then 6 else 9
	local crackAngles = {}
	for i = 1, crackCount do
		crackAngles[i] = (i + rand(-0.18, 0.18)) / crackCount * math.pi * 2
	end

	local plateRock = newRock()
	for i = 1, crackCount do
		local margin = math.pi * 2 / crackCount * 0.17
		local a0 = crackAngles[i] + margin
		local a1 = crackAngles[i % crackCount + 1] + (if i == crackCount then math.pi * 2 else 0) - margin
		local r0, r1 = radius * rand(0.05, 0.12), radius * rand(0.24, 0.33)
		local p0 = Vector3.new(math.cos((a0 + a1) / 2) * r0, 0.06, math.sin((a0 + a1) / 2) * r0)
		local p1 = Vector3.new(math.cos(a0) * r1, rand(0.15, 0.7) * sc, math.sin(a0) * r1)
		local p2 = Vector3.new(math.cos(a1) * r1, rand(0.15, 0.7) * sc, math.sin(a1) * r1)
		addTriangle(plateRock, style, p0, p1, p2, (p0 + p1 + p2) / 3 - Vector3.yAxis, true, rand(0.15, 0.4))
	end
	moveRock(plateRock, baseCF)
	task.delay(2.3, function()
		Primitives.animate(1.0, function(u)
			if not crater.Parent then return end
			moveRock(plateRock, baseCF * CFrame.new(0, -1.1 * sc * u * u, 0))
			fadeRock(plateRock, u)
		end)
	end)

	-- 3. Retakan magma: merambat dari pusat, berdenyut, lalu mendingin
	local crackHolder = Primitives.newHolder(baseCF, 3.8)
	local lipColor = effCol:Lerp(Color3.new(0, 0, 0), 0.82)
	local layerColor = { lip = lipColor, halo = wCfg.primaryColor, lava = wCfg.primaryColor, core = wCfg.coreColor }
	local strips, emberNodes = {}, {}

	for _, path in buildCrackPaths(radius, crackAngles, sc, low) do
		local nodes = path.nodes
		for _, layer in CRACK_LAYERS do
			-- ranting kecil cukup dua lapis biar hemat
			if path.kind ~= 'main' and (layer.name == 'halo' or layer.name == 'lip') and (low or path.kind ~= 'branch') then
				continue
			end
			local atts = {}
			for i, n in nodes do
				local prev, nxt = nodes[i - 1] or n, nodes[i + 1] or n
				local tangent = Vector3.new(nxt.x - prev.x, 0, nxt.z - prev.z).Unit
				local att = Instance.new('Attachment')
				att.CFrame = CFrame.fromMatrix(Vector3.new(n.x, layer.height, n.z), tangent, Vector3.yAxis:Cross(tangent))
				att.Parent = crackHolder
				atts[i] = att
			end
			for i = 1, #nodes - 1 do
				local beam = Instance.new('Beam')
				beam.Attachment0, beam.Attachment1 = atts[i], atts[i + 1]
				beam.FaceCamera = false
				beam.Segments = 1
				beam.Color = ColorSequence.new(layerColor[layer.name])
				beam.LightEmission = layer.emit
				beam.LightInfluence = 1 - layer.emit
				beam.Brightness = layer.bright
				beam.Width0, beam.Width1 = 0, 0
				beam.Transparency = NumberSequence.new(layer.alpha)
				beam.Parent = crackHolder
				table.insert(strips, { beam = beam, layer = layer, a = nodes[i], b = nodes[i + 1] })
			end
		end
		if path.kind == 'main' then
			table.insert(emberNodes, nodes[3])
			table.insert(emberNodes, nodes[5])
		end
	end

	local emitters = {}
	for _, n in emberNodes do
		local att = Instance.new('Attachment')
		att.Position = Vector3.new(n.x, 0.2, n.z)
		att.Parent = crackHolder
		local e = Primitives.newEmitter(att, {
			color = ColorSequence.new(wCfg.coreColor, wCfg.primaryColor),
			size = NumberSequence.new(0.2 * sc, 0),
			lifetime = NumberRange.new(0.4, 1.0),
			speed = NumberRange.new(1.5, 5),
			spread = Vector2.new(35, 35),
			accel = Vector3.new(0, 5, 0),
			drag = 1.5,
		})
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = if low then 3 else 6
		table.insert(emitters, e)
	end

	-- genangan magma di titik tumbukan
	local pool = makeVFXPart(
		Vector3.new(0.05, 1, 1), baseCF * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2),
		wCfg.coreColor, Enum.Material.Neon, Enum.PartType.Cylinder, 0.1
	)
	pool.Parent = crackHolder
	local glow = Instance.new('PointLight')
	glow.Color = wCfg.primaryColor
	glow.Range = math.min(30, radius)
	glow.Parent = pool

	local LIFE, COOL_AT = 3.3, 1.7
	local reach = radius * 1.7
	Primitives.animate(LIFE, function(u)
		local t = u * LIFE
		local front = reach * Primitives.easeOut(math.min(1, t / 0.32), 2)
		local cool = math.clamp((t - COOL_AT) / (LIFE - COOL_AT), 0, 1)

		-- lebar: ujung rambatan lancip, plus gelombang panas yang mengalir ke luar
		local function widthAt(n, layer)
			local grow = math.clamp((front - n.d) / 2.5, 0, 1)
			local wave = 0
			if layer.name ~= 'lip' then
				wave = math.max(0, math.sin(n.d * 0.75 - t * 11)) ^ 4 * 0.8 + math.noise(n.d * 1.7, t * 7) * 0.45
				wave -= cool * 0.5
			end
			return n.w * layer.width * grow * math.max(0, 1 + wave)
		end

		local fade = {}
		for _, layer in CRACK_LAYERS do
			local f = if layer.name == 'lip' then math.clamp((cool - 0.6) / 0.4, 0, 1) else cool * cool
			fade[layer.name] = NumberSequence.new(layer.alpha + (1 - layer.alpha) * f)
		end
		local hot = math.min(1, cool * 1.6)
		local color = {
			core = ColorSequence.new(wCfg.coreColor:Lerp(wCfg.primaryColor, hot)),
			lava = ColorSequence.new(wCfg.primaryColor:Lerp(wCfg.secondaryColor, hot)),
			halo = ColorSequence.new(wCfg.primaryColor:Lerp(wCfg.secondaryColor, hot)),
		}

		for _, s in strips do
			local name = s.layer.name
			s.beam.Width0 = widthAt(s.a, s.layer)
			s.beam.Width1 = widthAt(s.b, s.layer)
			if cool > 0 then -- warna & transparansi baru berubah saat mendingin
				s.beam.Transparency = fade[name]
				if color[name] then s.beam.Color = color[name] end
			end
		end

		if t > COOL_AT then
			for _, e in emitters do
				e.Rate = 0
			end
		end

		local flicker = 1 + math.noise(t * 9, 3.3) * 0.5
		local size = radius * 0.2 * Primitives.easeOut(math.min(1, t / 0.2)) * (1 - cool) * flicker
		pool.Size = Vector3.new(0.05, size, size)
		pool.Transparency = 0.1 + 0.9 * cool
		glow.Brightness = 3 * flicker * (1 - cool)
	end)

	-- 4. Shockwave berlapis: cincin mulus, kilat inti, pilar cahaya, garis energi naik
	local up = baseCF.UpVector
	Primitives.shockRing(baseCF * CFrame.new(0, 0.3, 0), 1.5 * sc, radius * 1.2, 3.2 * sc, wCfg.primaryColor, 0.45, 4)
	Primitives.shockRing(baseCF * CFrame.new(0, 0.4, 0), 1.0 * sc, radius * 1.05, 0.7 * sc, wCfg.coreColor, 0.34, 8)
	task.delay(0.09, function()
		Primitives.shockRing(baseCF * CFrame.new(0, 0.9, 0), 1.2 * sc, radius * 1.55, 1.1 * sc, wCfg.coreColor, 0.55, 3)
	end)

	local burstHolder = Primitives.newHolder(baseCF, 1.2)
	local flash = makeVFXPart(Vector3.one * sc, baseCF, wCfg.coreColor, Enum.Material.Neon, Enum.PartType.Ball, 0)
	flash.Parent = crater
	Primitives.animate(0.18, function(u)
		flash.Size = Vector3.one * (2 + radius * 0.6 * Primitives.easeOut(u)) * sc
		flash.Transparency = 0.1 + 0.9 * u
	end, function()
		flash:Destroy()
	end)

	local pillar = Primitives.newStreak(burstHolder, wCfg.primaryColor, 3)
	local pillarCore = Primitives.newStreak(burstHolder, wCfg.coreColor, 7)
	Primitives.animate(0.5, function(u)
		local top = Vector3.new(0, radius * 1.15 * Primitives.easeOut(u, 4), 0)
		local thin = (1 - u) ^ 2
		pillar(Vector3.zero, top, 5.5 * sc * thin, 1.0 * sc * thin, 0.35 + 0.65 * u)
		pillarCore(Vector3.zero, top, 1.8 * sc * thin, 0.1, u)
	end)

	local lines = {}
	for i = 1, 14 do
		local a = math.random() * math.pi * 2
		local dist = radius * (0.2 + math.random() * 0.65)
		lines[i] = {
			base = Vector3.new(math.cos(a) * dist, 0, math.sin(a) * dist),
			height = (3 + math.random() * 6) * sc,
			lag = math.random() * 0.3,
			draw = Primitives.newStreak(burstHolder, if i % 3 == 0 then wCfg.coreColor else wCfg.primaryColor, 5),
		}
	end
	Primitives.animate(0.65, function(u)
		for _, l in lines do
			local v = math.clamp((u - l.lag) / (1 - l.lag), 0, 1)
			local y1 = l.height * Primitives.easeOut(v)
			local y0 = l.height * v * v
			l.draw(l.base + Vector3.new(0, y0, 0), l.base + Vector3.new(0, y1, 0), 0, 0.22 * sc * (1 - v), if v <= 0 then 1 else v * v)
		end
	end)

	Primitives.screenFlash(hitPos, wCfg.primaryColor, math.min(1.2, sc), radius * 5)

	-- 5. Puing: serpihan batu beneran, beberapa bongkah besar dengan jejak debu
	local debrisCount = math.clamp(math.floor((wCfg.slamDebrisCount or 14) * math.min(1.4, sc)), 10, 22)
	if low then debrisCount = 10 end
	local chunks = {}
	for i = 1, debrisCount do
		local big = i <= 4
		local s = (if big then rand(1.1, 1.7) else rand(0.45, 0.95)) * sc
		local rock = if big and not low
			then buildRock(style, s, s * 0.7, s * 1.1, 4, rand(0.15, 0.4), rand(0.05, 0.2))
			else buildShard(style, s, s * rand(0.8, 1.3), s, rand(0.05, 0.25), 0.3)

		local ang = math.random() * math.pi * 2
		local radial = baseCF.RightVector * math.cos(ang) + baseCF.LookVector * math.sin(ang)
		local startPos = hitPos + groundNormal * (0.4 + math.random() * 0.6) + radial * (1.1 + math.random() * 1.8)
		moveRock(rock, CFrame.new(startPos))

		if big or i % 4 == 0 then
			local host = rock.parts[#rock.parts]
			local a0 = Instance.new('Attachment'); a0.Position = Vector3.new(0, s * 0.3, 0); a0.Parent = host
			local a1 = Instance.new('Attachment'); a1.Position = Vector3.new(0, -s * 0.3, 0); a1.Parent = host
			local trail = Instance.new('Trail')
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(effCol:Lerp(Color3.new(1, 1, 1), 0.3))
			trail.Transparency = NumberSequence.new(0.45, 1)
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Lifetime = 0.22
			trail.Parent = host
		end

		local heft = if big then 0.72 else 1
		table.insert(chunks, {
			rock = rock, pos = startPos,
			vel = (radial * rand(10, 25) + groundNormal * rand(18, 34)) * math.sqrt(sc) * heft,
			rot = Vector3.new(rand(-10, 10), rand(-10, 10), rand(-10, 10)) * heft,
			ang = Vector3.new(rand(0, 6), rand(0, 6), rand(0, 6)),
			rest = s * 0.3,
			life = rand(1.3, 2.1),
		})
	end

	-- Satu loop Heartbeat menggerakkan semua bongkahan & puing
	local t0 = os.clock()
	local animConn
	animConn = RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local elapsed = now - t0

		for _, r in ripples do
			local localT = now - r.start
			if r.done or localT < 0 then continue end
			local y, tilt, fade = r.peakLift, r.peakTilt, 0
			if localT < r.riseDur then
				-- nyembul cepat dengan sedikit overshoot
				local u = localT / r.riseDur - 1
				local e = 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2
				y = r.startY + (r.peakLift - r.startY) * e
				tilt = r.peakTilt * e
			elseif localT < r.riseDur + r.holdDur then
				if r.settled then continue end
				if r.settleAsRim then
					local after = localT - r.riseDur
					tilt = r.peakTilt + math.sin(after * 38) * math.exp(-after * 9) * 0.07
					r.settled = after > 0.6
				end
			elseif localT < r.riseDur + r.holdDur + r.sinkDur then
				local u = (localT - r.riseDur - r.holdDur) / r.sinkDur
				local e = u * u * (3 - 2 * u)
				y = r.peakLift + (r.startY - r.peakLift) * e
				tilt = r.peakTilt * (1 - e * 0.7)
				fade = math.clamp((u - 0.45) / 0.55, 0, 1)
			else
				r.done = true
				fadeRock(r.rock, 1)
				continue
			end
			moveRock(r.rock, r.slotCF * CFrame.new(0, y, 0) * CFrame.Angles(tilt, r.yawJitter, r.rollJitter))
			if fade > 0 then fadeRock(r.rock, fade) end
		end

		for _, ch in chunks do
			if ch.done then continue end
			if elapsed >= ch.life then
				ch.done = true
				for _, part in ch.rock.parts do
					part:Destroy()
				end
				continue
			end
			ch.vel += Vector3.new(0, -68 * dt, 0)
			ch.pos += ch.vel * dt
			local height = (ch.pos - hitPos):Dot(up)
			if height < ch.rest then
				ch.pos += up * (ch.rest - height)
				local vn = ch.vel:Dot(up)
				ch.vel = (ch.vel - up * vn) * 0.52 + up * math.abs(vn) * 0.34
				ch.rot *= 0.6
			end
			ch.ang += ch.rot * dt
			moveRock(ch.rock, CFrame.new(ch.pos) * CFrame.Angles(ch.ang.X, ch.ang.Y, ch.ang.Z))
			if elapsed > ch.life * 0.65 then
				fadeRock(ch.rock, math.clamp((elapsed - ch.life * 0.65) / (ch.life * 0.35), 0, 1))
			end
		end

		if elapsed > 4.2 then
			animConn:Disconnect()
		end
	end)

	-- 6. Ground-tinted dust wave + ember sparks + warm bounce light
	local att = Instance.new('Attachment')
	att.WorldPosition = hitPos + groundNormal * 0.35
	att.Parent = workspace.Terrain

	local dust = Instance.new('ParticleEmitter')
	dust.Texture = 'rbxasset://textures/particles/smoke_main.dds'
	dust.Color = ColorSequence.new(effCol:Lerp(Color3.new(0.86, 0.86, 0.86), 0.35), wCfg.primaryColor)
	dust.LightEmission = 0.20
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8 * sc), NumberSequenceKeypoint.new(0.45, 5.2 * sc), NumberSequenceKeypoint.new(1, 7.6 * sc) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(0.55, 0.64), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(0.6, 1.15)
	dust.Speed = NumberRange.new(14 * sc, 30 * sc)
	dust.SpreadAngle = Vector2.new(84, 84)
	dust.Drag = 4.2; dust.Acceleration = Vector3.new(0, 4.5, 0)
	dust.Rotation = NumberRange.new(0, 360); dust.RotSpeed = NumberRange.new(-90, 90); dust.Rate = 0
	dust.Parent = att
	dust:Emit(math.floor(20 * math.min(1.6, sc)))

	local sparks = Instance.new('ParticleEmitter')
	sparks.Texture = 'rbxasset://textures/particles/sparkles_main.dds'
	sparks.Color = ColorSequence.new(wCfg.coreColor, wCfg.primaryColor)
	sparks.LightEmission = 1; sparks.LightInfluence = 0; sparks.Brightness = 4.0
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.44 * sc), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	sparks.Lifetime = NumberRange.new(0.35, 0.85)
	sparks.Speed = NumberRange.new(20 * sc, 44 * sc)
	sparks.SpreadAngle = Vector2.new(72, 72)
	sparks.Drag = 2.8; sparks.Acceleration = Vector3.new(0, -34, 0); sparks.Rate = 0
	sparks.Parent = att
	sparks:Emit(math.floor(28 * math.min(1.6, sc)))

	Primitives.flashLight(att, wCfg.primaryColor, 7.0 * sc, math.min(48, radius * 2), 0.7)

	-- Gelombang debu yang benar-benar menyebar keluar dari pusat
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		local radial = Vector3.new(math.cos(a), 0, math.sin(a))
		local puffHolder = Primitives.newHolder(baseCF * CFrame.lookAt(radial * radius * 0.3 + Vector3.new(0, 0.6, 0), radial * radius + Vector3.new(0, 0.6, 0)), 1.6)
		Primitives.newEmitter(puffHolder, {
			texture = 'rbxasset://textures/particles/smoke_main.dds',
			color = ColorSequence.new(effCol:Lerp(Color3.new(0.86, 0.86, 0.86), 0.35)),
			size = NumberSequence.new(1.6 * sc, 5.5 * sc),
			transparency = NumberSequence.new(0.4, 1),
			lifetime = NumberRange.new(0.55, 1.0),
			speed = NumberRange.new(radius * 1.6, radius * 2.6),
			spread = Vector2.new(14, 8),
			drag = 4.5,
			emission = 0,
			influence = 1,
			brightness = 1,
		}):Emit(3)
	end

	local embers = Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor),
		size = NumberSequence.new(0.3 * sc, 0),
		lifetime = NumberRange.new(0.8, 1.5),
		speed = NumberRange.new(3, 11 * sc),
		spread = Vector2.new(180, 180),
		accel = Vector3.new(0, 7, 0),
		drag = 2,
	})
	embers:Emit(math.floor(24 * math.min(1.6, sc)))

	Debris:AddItem(att, 1.9)
	Debris:AddItem(crater, 4.4)
end

return GroundSlamFX
```

### `src/shared/WeaponsController/Vfx/init.luau` (29 lines)

```luau
--!strict
-- Thin facade for modular Horizon weapon VFX (VFXModules.{Primitives, SlashAndHitFX, GroundSlamFX}).
local SkillFX = require(script:WaitForChild('SkillFX'))
local Primitives = require(script:WaitForChild('Primitives'))
local SlashAndHitFX = require(script:WaitForChild('SlashAndHitFX'))
local GroundSlamFX = require(script:WaitForChild('GroundSlamFX'))

local VFX = {}

VFX.addShake = Primitives.addShake
VFX.addKick = Primitives.addKick
function VFX.spawnElementBurst(pos, wCfg, power)
	local holder = Primitives.newHolder(CFrame.new(pos), 1.0)
	SlashAndHitFX.elementBurst(holder, wCfg, Vector3.zero, power or 1)
end
VFX.setTrailsEnabled = Primitives.setTrailsEnabled
VFX.spawnSlashWave = SlashAndHitFX.spawnSlashWave
VFX.spawnHitFX = SlashAndHitFX.spawnHitFX
VFX.spawnGroundSlam = GroundSlamFX.spawnGroundSlam

VFX.chargeAura = SkillFX.chargeAura
VFX.solarWave = SkillFX.solarWave
VFX.lavaCracks = SkillFX.lavaCracks
VFX.stormCharge = SkillFX.stormCharge
VFX.phaseStep = SkillFX.phaseStep

return VFX
```

### `src/shared/WeaponsController/Vfx/Primitives.luau` (395 lines)

```luau
--!strict
-- Shared VFX folder, camera shake loop, trail toggle, part builder, and ground material cloning helpers.
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')

local Primitives = {}

local vfxFolder = workspace:FindFirstChild('WeaponVFX')
if not vfxFolder then
	vfxFolder = Instance.new('Folder')
	vfxFolder.Name = 'WeaponVFX'
	vfxFolder.Parent = workspace
end
Primitives.vfxFolder = vfxFolder

local shakeAmp = 0
local shakeTime = 0
local shakeBound = false
local kickOffset = Vector3.zero
local fovPunch = 0
local fovApplied = 0
local fovWritten = nil

local function ensureShakeLoop()
	if shakeBound then return end
	shakeBound = true
	RunService:BindToRenderStep('WeaponVFXShake', Enum.RenderPriority.Camera.Value + 1, function(dt)
		local cam = workspace.CurrentCamera
		if not cam then return end

		-- FOV punch is additive, so a camera script that rewrites FOV each frame stays in charge.
		fovPunch *= math.exp(-11 * dt)
		if fovPunch < 0.05 then fovPunch = 0 end
		if fovPunch > 0 or fovApplied ~= 0 then
			local base = cam.FieldOfView
			if fovWritten and math.abs(base - fovWritten) < 1e-3 then
				base -= fovApplied
			end
			cam.FieldOfView = base - fovPunch
			fovWritten = cam.FieldOfView
			fovApplied = -fovPunch
		end

		kickOffset *= math.exp(-14 * dt)
		if shakeAmp <= 0.004 then
			shakeAmp = 0
		end
		if shakeAmp == 0 and kickOffset.Magnitude < 0.005 then
			return
		end
		shakeTime += dt * 30
		shakeAmp *= math.exp(-8 * dt)
		local ox = math.noise(shakeTime, 0.37) * 2.0 * shakeAmp
		local oy = math.noise(shakeTime, 7.91) * 2.0 * shakeAmp
		local rz = math.noise(shakeTime, 13.53) * 0.09 * shakeAmp
		local localKick = cam.CFrame:VectorToObjectSpace(kickOffset)
		cam.CFrame = cam.CFrame * CFrame.new(localKick + Vector3.new(ox, oy, 0)) * CFrame.Angles(0, 0, rz)
	end)
end

function Primitives.addShake(amount)
	shakeAmp = math.min(1.6, shakeAmp + (amount or 0.4))
	ensureShakeLoop()
end

-- Short shove of the camera along the blow plus a quick zoom-in.
function Primitives.addKick(worldDir, strength)
	local s = math.clamp(strength or 0.4, 0, 1.4)
	if worldDir and worldDir.Magnitude > 0.01 then
		kickOffset = worldDir.Unit * (0.55 * s)
	end
	fovPunch = math.max(fovPunch, 7 * s)
	ensureShakeLoop()
end

function Primitives.setTrailsEnabled(tool, enabled)
	if not tool then return end
	for _, desc in tool:GetDescendants() do
		if desc:IsA('Trail') and (desc.Name == 'SwooshOuter' or desc.Name == 'SwooshInner') then
			desc.Enabled = enabled
			if enabled then
				desc.Lifetime = math.max(desc.Lifetime, 0.24)
				desc.LightEmission = 1
				desc.Brightness = math.max(desc.Brightness, 4)
			end
		end
	end
end

local function makeVFXPart(size, cf, color, material, shape, transparency, className)
	local p = Instance.new(className or 'Part')
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Neon
	if shape and p:IsA('Part') then p.Shape = shape end
	p.Transparency = transparency or 0
	p.Parent = vfxFolder
	return p
end

local function orthonormalFrameFromNormal(pos, normal, fwdHint)
	local up = if normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local fwd = fwdHint or Vector3.new(0, 0, -1)
	local right = fwd:Cross(up)
	if right.Magnitude < 0.01 then
		right = Vector3.xAxis:Cross(up)
	end
	right = right.Unit
	local realFwd = up:Cross(right).Unit
	return CFrame.fromMatrix(pos, right, up, -realFwd)
end

-- Clone exact floor surface styling (material, variant, color, and Texture children) onto slabs/rubble.
local function gatherGroundTextures(hitInst)
	local texList = {}
	if hitInst and hitInst:IsA('BasePart') then
		for _, ch in hitInst:GetChildren() do
			if ch:IsA('Texture') then
				table.insert(texList, ch)
			end
		end
	end
	return texList
end

local function applyGroundStyle(part, groundMat, groundCol, matVariant, reflectance, texList, darken, includeSides)
	local mat = groundMat or Enum.Material.Slate
	local col = groundCol or Color3.fromRGB(110, 110, 114)
	if darken and darken > 0 then
		col = col:Lerp(Color3.fromRGB(22, 24, 28), darken)
	end
	part.Material = mat
	part.Color = col
	if matVariant and matVariant ~= '' then
		part.MaterialVariant = matVariant
	end
	part.Reflectance = reflectance or 0
	if texList and #texList > 0 then
		local faces = if includeSides then { Enum.NormalId.Top, Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } else { Enum.NormalId.Top }
		local uOff = math.random() * 8
		local vOff = math.random() * 8
		for _, src in texList do
			for _, face in faces do
				local t = Instance.new('Texture')
				t.Texture = src.Texture
				t.Color3 = src.Color3
				t.StudsPerTileU = src.StudsPerTileU
				t.StudsPerTileV = src.StudsPerTileV
				t.Transparency = if face == Enum.NormalId.Top then src.Transparency else math.min(0.92, src.Transparency + 0.08)
				t.OffsetStudsU = uOff
				t.OffsetStudsV = vOff
				t.Face = face
				t.Parent = part
			end
		end
	end
end

-- ===== Toolkit animasi =====

-- Panggil fn(u, dt) tiap frame dengan u dari 0 sampai 1, lalu onDone.
function Primitives.animate(duration, fn, onDone)
	local elapsed = 0
	local conn
	fn(0, 0)
	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		local u = math.min(1, elapsed / duration)
		fn(u, dt)
		if u >= 1 then
			conn:Disconnect()
			if onDone then onDone() end
		end
	end)
end

function Primitives.easeOut(u, power)
	return 1 - (1 - u) ^ (power or 3)
end

-- Part tak terlihat sebagai induk attachment/beam. Semua posisi anak bersifat lokal.
function Primitives.newHolder(cf, lifetime)
	local holder = makeVFXPart(Vector3.new(0.05, 0.05, 0.05), cf, Color3.new(), Enum.Material.SmoothPlastic, nil, 1)
	holder.Name = 'VFXHolder'
	Debris:AddItem(holder, lifetime)
	return holder
end

local function newBeam(holder, a0, a1, color, brightness)
	local beam = Instance.new('Beam')
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(color)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = brightness or 3
	beam.Segments = 10
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = holder
	return beam
end

local function newAttachment(holder, pos)
	local att = Instance.new('Attachment')
	att.Position = pos or Vector3.zero
	att.Parent = holder
	return att
end

-- Garis cahaya lurus yang selalu menghadap kamera. set(dari, ke, lebarAwal, lebarAkhir, transparansi)
function Primitives.newStreak(holder, color, brightness)
	local a0, a1 = newAttachment(holder), newAttachment(holder)
	local beam = newBeam(holder, a0, a1, color, brightness)
	beam.FaceCamera = true
	return function(from, to, w0, w1, alpha)
		a0.Position, a1.Position = from, to
		beam.Width0, beam.Width1 = w0, w1
		beam.Transparency = NumberSequence.new(math.clamp(alpha, 0, 1))
	end
end

-- Busur/cincin mulus dari Beam bezier.
-- draw(frame, radius, sudutAwal, sweep, widthFn(x), alphaFn(x)) dengan x = 0..1 sepanjang busur.
function Primitives.newRibbon(holder, segments, color, brightness)
	local atts, beams = {}, {}
	for i = 1, segments + 1 do
		atts[i] = newAttachment(holder)
	end
	for i = 1, segments do
		beams[i] = newBeam(holder, atts[i], atts[i + 1], color, brightness)
		beams[i].FaceCamera = false
	end
	return function(frame, radius, startAngle, sweep, widthFn, alphaFn)
		local sign = if sweep < 0 then -1 else 1
		local handle = 4 / 3 * math.tan(math.abs(sweep) / segments / 4)
		local radii, widths = {}, {}
		for i = 1, segments + 1 do
			local x = (i - 1) / segments
			local a = startAngle + sweep * x
			widths[i] = math.max(0, widthFn(x))
			radii[i] = math.max(0.05, radius - widths[i] * 0.5) -- tepi luar tetap bulat
			local radial = frame:VectorToWorldSpace(Vector3.new(-math.sin(a), 0, -math.cos(a)))
			local tangent = frame:VectorToWorldSpace(Vector3.new(-math.cos(a), 0, math.sin(a))) * sign
			atts[i].CFrame = CFrame.fromMatrix(frame.Position + radial * radii[i], tangent, radial)
		end
		for i = 1, segments do
			local beam = beams[i]
			beam.Width0, beam.Width1 = widths[i], widths[i + 1]
			beam.CurveSize0, beam.CurveSize1 = handle * radii[i], handle * radii[i + 1]
			beam.Transparency = NumberSequence.new(
				math.clamp(alphaFn((i - 1) / segments), 0, 1),
				math.clamp(alphaFn(i / segments), 0, 1)
			)
		end
	end
end

-- Sabetan bulan sabit 3 lapis (glow, badan, tepi panas) yang menyapu lalu ekornya menyusul.
-- opts: frame, radius, span (radian), dir (1/-1), width, color, core, duration, travel (Vector3 lokal holder)
function Primitives.slashArc(holderCF, opts)
	local duration = opts.duration or 0.3
	local holder = Primitives.newHolder(holderCF, duration + 0.6)
	local frame = opts.frame or CFrame.identity
	local radius, width = opts.radius, opts.width
	local dir = opts.dir or 1
	local span = opts.span

	local glow = Primitives.newRibbon(holder, 9, opts.color, 2)
	local body = Primitives.newRibbon(holder, 9, opts.color, 4)
	local edge = Primitives.newRibbon(holder, 9, opts.core, 7)

	local tipAtt = newAttachment(holder)
	local embers = Primitives.newEmitter(tipAtt, {
		color = ColorSequence.new(opts.core, opts.color),
		size = NumberSequence.new(0.28, 0),
		lifetime = NumberRange.new(0.15, 0.35),
		speed = NumberRange.new(2, 9),
		spread = Vector2.new(180, 180),
		drag = 5,
	})
	embers.Rate = 90

	Primitives.animate(duration, function(u)
		local head = Primitives.easeOut(math.min(1, u / 0.45), 3)
		local tail = math.clamp((u - 0.15) / 0.85, 0, 1) ^ 1.6
		local visible = math.max(0.001, head - tail)
		local a0 = -dir * span * 0.5 + dir * span * tail
		local sweep = dir * span * visible
		local fade = math.clamp((u - 0.55) / 0.45, 0, 1)
		local travel = (opts.travel or Vector3.zero) * Primitives.easeOut(u, 2)
		local f = CFrame.new(travel) * frame

		local function profile(x) -- paling tebal dekat ujung depan
			return math.sin(math.pi * x ^ 1.7)
		end
		local function layer(draw, r, w, base)
			draw(f, r, a0, sweep, function(x)
				return w * profile(x) * (1 - fade * 0.6)
			end, function(x)
				local alpha = base + (1 - base) * (1 - x) ^ 2
				return alpha + (1 - alpha) * fade
			end)
		end
		layer(glow, radius * 1.1, width * 2.1, 0.72)
		layer(body, radius, width, 0.12)
		layer(edge, radius * 1.015, width * 0.28, 0)

		local a = a0 + sweep
		tipAtt.Position = f * Vector3.new(-math.sin(a) * radius, 0, -math.cos(a) * radius)
		if u > 0.5 then embers.Rate = 0 end
	end)
end

-- Cincin kejut yang mengembang. Sumbu Y lokal frame = normal cincin.
function Primitives.shockRing(cf, r0, r1, width, color, duration, brightness)
	local holder = Primitives.newHolder(cf, duration + 0.1)
	local draw = Primitives.newRibbon(holder, 12, color, brightness or 4)
	Primitives.animate(duration, function(u)
		local e = Primitives.easeOut(u, 4)
		local w = width * (1 - u) + 0.05
		draw(CFrame.identity, r0 + (r1 - r0) * e, 0, math.pi * 2, function()
			return w
		end, function()
			return u * u
		end)
	end)
end

-- ParticleEmitter dengan default yang masuk akal. streak = true bikin percikan memanjang searah gerak.
function Primitives.newEmitter(parent, o)
	local e = Instance.new('ParticleEmitter')
	e.Texture = o.texture or 'rbxasset://textures/particles/sparkles_main.dds'
	e.Color = o.color
	e.Size = o.size
	e.Transparency = o.transparency or NumberSequence.new(0, 1)
	e.Lifetime = o.lifetime
	e.Speed = o.speed
	e.SpreadAngle = o.spread or Vector2.new(180, 180)
	e.Drag = o.drag or 3
	e.Acceleration = o.accel or Vector3.zero
	e.LightEmission = o.emission or 1
	e.LightInfluence = o.influence or 0
	e.Brightness = o.brightness or 4
	e.Rotation = NumberRange.new(0, 360)
	if o.streak then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Rotation = NumberRange.new(0)
		e.Squash = NumberSequence.new(1.8, 0.4)
	end
	e.Rate = 0
	e.Parent = parent
	return e
end

function Primitives.flashLight(parent, color, brightness, range, duration)
	local light = Instance.new('PointLight')
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Parent = parent
	TweenService:Create(light, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
	Debris:AddItem(light, duration)
end

-- Kilatan layar singkat, melemah sesuai jarak kamera. Hanya berefek di client.
function Primitives.screenFlash(pos, color, strength, maxDist)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local falloff = 1 - math.clamp((cam.CFrame.Position - pos).Magnitude / (maxDist or 60), 0, 1)
	if falloff <= 0 then return end
	local cc = Instance.new('ColorCorrectionEffect')
	cc.Brightness = 0.22 * strength * falloff
	cc.Contrast = 0.25 * strength * falloff
	cc.TintColor = Color3.new(1, 1, 1):Lerp(color, 0.25 * falloff)
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.18), { Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
	Debris:AddItem(cc, 0.2)
end

Primitives.makeVFXPart = makeVFXPart
Primitives.orthonormalFrameFromNormal = orthonormalFrameFromNormal
Primitives.gatherGroundTextures = gatherGroundTextures
Primitives.applyGroundStyle = applyGroundStyle

return Primitives
```

### `src/shared/WeaponsController/Vfx/SkillFX.luau` (407 lines)

```luau
--!strict
-- Signature visuals for each weapon's E skill. All procedural, no extra assets.
local Debris = game:GetService('Debris')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')

local Primitives = require(script.Parent:WaitForChild('Primitives'))
local SlashAndHitFX = require(script.Parent:WaitForChild('SlashAndHitFX'))
local GroundSlamFX = require(script.Parent:WaitForChild('GroundSlamFX'))

local SkillFX = {}
local rng = Random.new()

local function groundAt(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl = { Primitives.vfxFolder }
	local arena = workspace:FindFirstChild('CombatTestArena')
	if arena then table.insert(excl, arena) end
	for _, plr in game:GetService('Players'):GetPlayers() do
		if plr.Character then table.insert(excl, plr.Character) end
	end
	params.FilterDescendantsInstances = excl
	return workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -14, 0), params)
end

-- Flat glowing strip on the floor that cools to black, then fades.
local function groundStrip(from, to, width, color, hold)
	local delta = to - from
	if delta.Magnitude < 0.05 then return end
	local part = Primitives.makeVFXPart(Vector3.new(width, 0.08, delta.Magnitude), CFrame.lookAt((from + to) / 2, to), color, Enum.Material.Neon, nil, 0.05)
	TweenService:Create(part, TweenInfo.new(hold, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = Color3.fromRGB(24, 18, 16) }):Play()
	TweenService:Create(part, TweenInfo.new(0.7, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, hold), { Transparency = 1 }):Play()
	Debris:AddItem(part, hold + 0.75)
end

local SMOKE = 'rbxasset://textures/particles/smoke_main.dds'

-- Greatsword charge: embers drawn in, a turning sun ring underfoot, rising heat, a flare at full power.
function SkillFX.chargeAura(hrp, wCfg)
	local holder = Primitives.newHolder(hrp.CFrame, 8)
	local feet = Primitives.newHolder(hrp.CFrame, 8)
	local light = Instance.new('PointLight')
	light.Color = wCfg.primaryColor
	light.Range = 10
	light.Brightness = 1
	light.Parent = holder
	local att = Instance.new('Attachment')
	att.Position = Vector3.new(0, -3, 0)
	att.Parent = holder
	local rising = Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.28, 0),
		lifetime = NumberRange.new(0.4, 0.8), speed = NumberRange.new(5, 11), accel = Vector3.new(0, 12, 0), brightness = 7,
	})
	local rings = {
		{ draw = Primitives.newRibbon(feet, 14, wCfg.primaryColor, 6), r = 4.2, w = 0.22, speed = 2.2 },
		{ draw = Primitives.newRibbon(feet, 14, wCfg.coreColor, 8), r = 2.9, w = 0.12, speed = -3.4 },
	}
	local level, clock, spin, full, alive = 0, 0, 0, false, true
	local conn
	local function stop()
		if not alive then return end
		alive = false
		conn:Disconnect()
		holder:Destroy()
		feet:Destroy()
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		if not hrp.Parent or not holder.Parent or not feet.Parent then stop() return end
		holder.CFrame = hrp.CFrame * CFrame.new(0.6, 1.4, 0.4)
		feet.CFrame = CFrame.new(hrp.Position - Vector3.new(0, 2.85, 0))
		light.Brightness = 1 + 6 * level
		light.Range = 10 + 12 * level
		spin += dt * (0.6 + 1.8 * level)
		for _, ring in rings do
			-- three broken arcs per ring so the rotation is visible
			local frame = CFrame.Angles(0, spin * ring.speed, 0)
			ring.draw(frame, ring.r * (0.6 + 0.4 * level), 0, math.pi * (0.7 + 1.25 * level), function(x)
				return ring.w * (0.4 + level) * math.sin(math.pi * x)
			end, function()
				return 0.55 - 0.5 * level
			end)
		end
		clock -= dt
		if clock <= 0 then
			clock = 0.07 - 0.045 * level
			rising:Emit(1 + math.floor(level * 3))
			local dir = rng:NextUnitVector()
			local far = dir * (3 + 3.5 * level)
			local draw = Primitives.newStreak(holder, if rng:NextNumber() > 0.5 then wCfg.coreColor else wCfg.primaryColor, 7)
			Primitives.animate(0.2, function(u)
				draw(far * (1 - u), far * math.max(0, 1 - u * 1.6), 0.05, 0.12 + 0.2 * level, 1 - u)
			end)
		end
		if level >= 1 and not full then
			full = true
			Primitives.shockRing(feet.CFrame, 1, 8, 0.8, wCfg.coreColor, 0.35, 8)
			Primitives.flashLight(holder, wCfg.coreColor, 10, 22, 0.3)
		end
	end)
	return function(x) level = math.clamp(x, 0, 1) end, stop
end

-- Short-lived solid prop that fades out.
local function prop(size, cf, color, material, life, fade)
	local part = Primitives.makeVFXPart(size, cf, color, material, nil, 0)
	TweenService:Create(part, TweenInfo.new(fade, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, life), { Transparency = 1 }):Play()
	Debris:AddItem(part, life + fade + 0.05)
	return part
end

-- One stretch of burnt floor: charred slabs, a glowing fissure with branches, rubble, flames and smoke.
local function scorch(from, to, width, wCfg, floorColor, floorMaterial)
	local low = GroundSlamFX.LowDetail
	local delta = to - from
	if delta.Magnitude < 0.2 then return end
	local dir = delta.Unit
	local side = dir:Cross(Vector3.yAxis).Unit
	local mid = (from + to) / 2
	local look = CFrame.lookAt(mid, mid + dir)

	for i = 1, if low then 1 else 3 do
		local offset = side * rng:NextNumber(-0.3, 0.3) * width + dir * rng:NextNumber(-1, 1)
		prop(Vector3.new(width * rng:NextNumber(0.22, 0.45), 0.05 + i * 0.004, delta.Magnitude * rng:NextNumber(0.6, 1.1)),
			(look + offset) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0),
			Color3.fromRGB(26, 20, 17):Lerp(floorColor, 0.12), Enum.Material.Slate, 3.2, 1.0)
	end

	local lift = Vector3.new(0, 0.07, 0)
	local prev = from + lift
	local steps = if low then 2 else 3
	for i = 1, steps do
		local point = from + delta * (i / steps) + lift
		if i < steps then point += side * rng:NextNumber(-0.6, 0.6) end
		groundStrip(prev, point, width * rng:NextNumber(0.06, 0.11), wCfg.coreColor:Lerp(wCfg.primaryColor, 0.5), 1.9)
		if not low or i == 1 then
			local branch = point + side * (if rng:NextNumber() > 0.5 then 1 else -1) * width * rng:NextNumber(0.22, 0.45) + dir * rng:NextNumber(0.4, 1.6)
			groundStrip(point, branch, 0.16, wCfg.primaryColor, 1.4)
		end
		prev = point
	end

	-- broken lips of floor shoved up along both edges, plus loose chips that hop and land
	for _, sgn in { -1, 1 } do
		local s = rng:NextNumber(0.35, 0.8)
		local rest = mid + side * sgn * width * rng:NextNumber(0.18, 0.3) + Vector3.new(0, s * 0.18, 0)
		local rock = prop(Vector3.new(s, s * 0.55, s * 1.4),
			CFrame.lookAt(rest, rest + dir) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.6, 0.6), sgn * rng:NextNumber(0.3, 0.9)),
			floorColor:Lerp(Color3.new(0, 0, 0), 0.35), floorMaterial, 2.4, 0.8)
		if not low then
			local c = rng:NextNumber(0.18, 0.34)
			local start = mid + Vector3.new(0, 0.2, 0)
			local chip = prop(Vector3.new(c, c, c), CFrame.new(start), rock.Color, floorMaterial, 1.4, 0.5)
			local land = start + side * sgn * rng:NextNumber(2, 5) + dir * rng:NextNumber(-1, 2.5)
			local height = rng:NextNumber(1.5, 3.8)
			Primitives.animate(0.5, function(u)
				if chip.Parent then
					chip.CFrame = CFrame.new(start:Lerp(land, u) + Vector3.new(0, 4 * height * u * (1 - u), 0)) * CFrame.Angles(u * 9, u * 7, 0)
				end
			end)
		end
	end

	local holder = Primitives.newHolder(CFrame.new(mid), 2.6)
	local att = Instance.new('Attachment')
	att.Position = Vector3.new(0, 0.2, 0)
	att.Parent = holder
	local flames = Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.9, 0),
		transparency = NumberSequence.new(0.1, 1), lifetime = NumberRange.new(0.3, 0.6), speed = NumberRange.new(3, 8),
		accel = Vector3.new(0, 14, 0), brightness = 5,
	})
	local smoke = Primitives.newEmitter(att, {
		texture = SMOKE, color = ColorSequence.new(Color3.fromRGB(58, 46, 40)), size = NumberSequence.new(1.0, 3.6),
		transparency = NumberSequence.new(0.55, 1), lifetime = NumberRange.new(0.7, 1.3), speed = NumberRange.new(2, 4),
		emission = 0, brightness = 1,
	})
	flames:Emit(if low then 4 else 9)
	smoke:Emit(if low then 1 else 3)
	for i = 1, if low then 2 else 5 do
		task.delay(i * 0.22, function()
			if holder.Parent then flames:Emit(if low then 1 else math.max(1, 5 - i)) end
		end)
	end
end

-- Greatsword: a huge upright crescent with flame tongues and a spinning core, tearing up the floor.
function SkillFX.solarWave(origin, dir, range, width, duration, wCfg, charge)
	local power = math.clamp(charge or 0, 0, 1)
	local low = GroundSlamFX.LowDetail
	local frame = CFrame.lookAt(origin, origin + dir)
	local holder = Primitives.newHolder(frame, duration + 0.6)
	local upright = CFrame.Angles(0, 0, math.rad(78))
	local radius = width * 0.6
	local span = math.rad(170)

	-- back-to-front: soft heat, red rim, gold body, white edge, inner echo crescent
	local layers = {
		{ draw = Primitives.newRibbon(holder, 14, wCfg.secondaryColor, 2), r = 1.22, w = 0.75, a = 0.7, z = 0.9 },
		{ draw = Primitives.newRibbon(holder, 14, wCfg.secondaryColor, 4), r = 1.1, w = 0.48, a = 0.3, z = 0.4 },
		{ draw = Primitives.newRibbon(holder, 14, wCfg.primaryColor, 6), r = 1.0, w = 0.32, a = 0.05, z = 0 },
		{ draw = Primitives.newRibbon(holder, 14, wCfg.coreColor, 10), r = 0.98, w = 0.11, a = 0, z = -0.1 },
		{ draw = Primitives.newRibbon(holder, 12, wCfg.primaryColor, 5), r = 0.66, w = 0.1, a = 0.3, z = 1.4 },
	}
	local tongues = {}
	for i = 1, if low then 4 else 9 do
		tongues[i] = { draw = Primitives.newStreak(holder, if i % 2 == 0 then wCfg.primaryColor else wCfg.secondaryColor, 6),
			at = (i - 0.5) / (if low then 4 else 9), len = rng:NextNumber(0.5, 1.2), phase = rng:NextNumber(0, 6) }
	end

	local embers = Instance.new('Attachment')
	embers.Parent = holder
	local sparks = Primitives.newEmitter(embers, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.42, 0),
		lifetime = NumberRange.new(0.25, 0.6), speed = NumberRange.new(6, 18), drag = 3, brightness = 8,
	})

	local lastGround = nil
	local nextScorch = 0
	local clock = 0
	Primitives.animate(duration, function(u)
		if not holder.Parent then return end
		local travelled = range * u
		holder.CFrame = frame + dir * travelled
		local fade = math.clamp((u - 0.7) / 0.3, 0, 1)
		clock += 1
		for _, l in layers do
			l.draw(upright + Vector3.new(0, 0, l.z), radius * l.r, -span / 2, span, function(x)
				local flicker = 1 + 0.14 * math.sin(x * 17 + clock * 0.9)
				return radius * l.w * math.sin(math.pi * x) * flicker * (1 - fade * 0.5)
			end, function()
				return l.a + (1 - l.a) * fade
			end)
		end
		for _, t in tongues do
			local ang = -span / 2 + span * t.at
			local rim = upright:VectorToWorldSpace(Vector3.new(math.sin(ang), 0, -math.cos(ang))) * radius
			local wave = math.sin(clock * 0.8 + t.phase)
			local tail = rim * (1.08 + 0.08 * wave) + Vector3.new(0, 0, radius * t.len * (0.6 + 0.3 * wave))
			t.draw(rim, tail, 0.6 * (0.5 + power) * (1 - fade), 0.02, 0.15 + 0.85 * fade)
		end
		embers.Position = upright:VectorToWorldSpace(Vector3.new(rng:NextNumber(-1, 1) * radius, 0, -radius * 0.55))
		sparks:Emit(if low then 1 else 2 + math.floor(power * 3))

		if travelled >= nextScorch or u >= 1 then
			nextScorch = travelled + (if low then 4.5 else 2.6)
			local hit = groundAt(origin + dir * travelled)
			if hit then
				local p = hit.Position + Vector3.new(0, 0.04, 0)
				local color = if hit.Instance:IsA('Terrain') then Color3.fromRGB(96, 86, 70) else hit.Instance.Color
				if lastGround and math.abs(p.Y - lastGround.Y) < 3 then
					scorch(lastGround, p, width * (0.75 + 0.25 * power), wCfg, color, hit.Material)
				end
				lastGround = p
			else
				lastGround = nil
			end
		end
	end, function()
		-- the wave bursts where it dies
		local finish = origin + dir * range
		local burst = Primitives.newHolder(CFrame.new(finish), 1.2)
		SlashAndHitFX.elementBurst(burst, wCfg, Vector3.zero, 1.4 + power)
		Primitives.flashLight(burst, wCfg.coreColor, 9, 26, 0.35)
		local hit = groundAt(finish)
		if hit then
			Primitives.shockRing(CFrame.new(hit.Position + Vector3.new(0, 0.2, 0)), 1, width * (0.8 + 0.4 * power), 1.1, wCfg.primaryColor, 0.35, 6)
			if power >= 0.6 then SkillFX.lavaCracks(hit.Position, hit.Normal, width * 0.75, wCfg) end
		end
	end)
	Primitives.flashLight(holder, wCfg.primaryColor, 8, 26, duration)
end

-- Warhammer: branching lava cracks that cool down.
function SkillFX.lavaCracks(pos, normal, radius, wCfg)
	local low = GroundSlamFX.LowDetail
	local up = if normal and normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local base = Primitives.orthonormalFrameFromNormal(pos + up * 0.12, up, Vector3.zAxis)
	local arms = if low then 5 else 9
	local segs = if low then 3 else 5
	for i = 1, arms do
		local ang = i / arms * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local from = base.Position
		local len = radius * rng:NextNumber(0.55, 1.0) / segs
		for s = 1, segs do
			ang += rng:NextNumber(-0.55, 0.55)
			local to = from + base:VectorToWorldSpace(Vector3.new(math.cos(ang), 0, math.sin(ang))) * len
			local width = 0.75 * (1 - (s - 1) / segs) + 0.12
			local a, b = from, to
			task.delay((s - 1) * 0.025, groundStrip, a, b, width, if s <= 2 then wCfg.coreColor:Lerp(wCfg.primaryColor, 0.6) else wCfg.primaryColor, 2.2)
			from = to
		end
	end
	local holder = Primitives.newHolder(CFrame.new(pos + up), 2.4)
	Primitives.flashLight(holder, wCfg.primaryColor, 7, radius * 1.6, 2.2)
end

-- Halberd: piercing cone, a zig-zag bolt along the whole path, then a late crackle.
function SkillFX.stormCharge(from, to, duration, wCfg)
	local delta = to - from
	if delta.Magnitude < 0.5 then return end
	local dir = delta.Unit
	local holder = Primitives.newHolder(CFrame.new(from), duration + 1.4)
	local lance = Primitives.newStreak(holder, wCfg.primaryColor, 6)
	local core = Primitives.newStreak(holder, wCfg.coreColor, 10)
	Primitives.animate(duration + 0.2, function(u)
		local t = math.min(1, u * (duration + 0.2) / duration)
		local tip = delta * t + dir * 5
		local tail = delta * math.max(0, t - 0.55)
		local fade = math.clamp((u - 0.7) / 0.3, 0, 1)
		lance(tail, tip, 2.6 * (1 - fade), 0.1, 0.25 + 0.75 * fade)
		core(tail, tip, 0.7 * (1 - fade), 0.05, fade)
	end)
	for i = 1, 3 do
		task.delay(duration * i / 3, function()
			local at = from + delta * (i / 3)
			Primitives.shockRing(CFrame.lookAt(at, at + dir) * CFrame.Angles(math.pi / 2, 0, 0), 0.5, 5.5 - i, 0.6, wCfg.coreColor, 0.3)
		end)
	end
	local function zigzag(width, life)
		if not holder.Parent then return end
		local side = dir:Cross(Vector3.yAxis)
		local prev = Vector3.zero
		local n = math.max(4, math.floor(delta.Magnitude / 3))
		for i = 1, n do
			local point = delta * (i / n)
			if i < n then
				point += side * rng:NextNumber(-1.5, 1.5) + Vector3.new(0, rng:NextNumber(-1.2, 1.2), 0)
			end
			local draw = Primitives.newStreak(holder, wCfg.coreColor, 9)
			local a = prev
			Primitives.animate(life, function(u)
				local flicker = if u < 1 and rng:NextNumber() < 0.3 then 0.8 else u * u
				draw(a, point, width, width * 0.7, flicker)
			end)
			prev = point
		end
	end
	zigzag(0.3, 0.45)
	task.delay(duration + 0.25, function()
		zigzag(0.45, 0.2)
		for i = 1, 4 do
			SlashAndHitFX.elementBurst(Primitives.newHolder(CFrame.new(from + delta * (i / 4)), 1.0), wCfg, Vector3.zero, 0.8)
		end
	end)
end

-- Frozen translucent copy of the character's body.
local function afterImage(character, color, life)
	for _, part in character:GetChildren() do
		if part:IsA('BasePart') and part.Name ~= 'HumanoidRootPart' and part.Transparency < 1 then
			local ghost = part:Clone()
			if not ghost then continue end
			for _, child in ghost:GetChildren() do
				if not child:IsA('SpecialMesh') then child:Destroy() end
			end
			if ghost:IsA('MeshPart') then ghost.TextureID = '' end
			ghost.Anchored = true
			ghost.CanCollide = false
			ghost.CanQuery = false
			ghost.CanTouch = false
			ghost.CastShadow = false
			ghost.Material = Enum.Material.Neon
			ghost.Color = color
			ghost.Transparency = 0.45
			ghost.CFrame = part.CFrame
			ghost.Parent = Primitives.vfxFolder
			TweenService:Create(ghost, TweenInfo.new(life), { Transparency = 1 }):Play()
			Debris:AddItem(ghost, life + 0.05)
		end
	end
end

-- Katana: after-images during the dash, hanging cut lines, then all of them shatter together.
function SkillFX.phaseStep(character, from, to, dashTime, delayAfter, wCfg)
	if character then
		for i = 0, 3 do
			task.delay(dashTime * i / 4, afterImage, character, if i % 2 == 0 then wCfg.primaryColor else wCfg.secondaryColor, 0.45)
		end
	end
	local delta = to - from
	local holder = Primitives.newHolder(CFrame.new(from), dashTime + delayAfter + 0.8)
	local cuts = {}
	for i = 1, 7 do
		local mid = delta * ((i - 0.5) / 7)
		local axis = rng:NextUnitVector() * 3.2
		local draw = Primitives.newStreak(holder, wCfg.coreColor, 8)
		cuts[i] = { mid = mid, axis = axis }
		task.delay(dashTime * i / 7, draw, mid - axis, mid + axis, 0.02, 0.08, 0.35)
		task.delay(dashTime + delayAfter, function()
			if not holder.Parent then return end
			Primitives.animate(0.22, function(u)
				local k = 1 + 0.8 * Primitives.easeOut(u)
				draw(mid - axis * k, mid + axis * k, 0.05, 0.9 * (1 - u), u * u)
			end)
		end)
	end
	task.delay(dashTime + delayAfter, function()
		for _, c in cuts do
			SlashAndHitFX.elementBurst(Primitives.newHolder(CFrame.new(from + c.mid), 1.0), wCfg, Vector3.zero, 0.6)
		end
		Primitives.screenFlash(to, wCfg.primaryColor, 0.6)
	end)
end

return SkillFX
```

### `src/shared/WeaponsController/Vfx/SlashAndHitFX.luau` (256 lines)

```luau
--!strict
-- Scripted crescent slash waves, thrust shock cones, and target hit sparks/rings.
local Debris = game:GetService('Debris')

local Primitives = require(script.Parent:WaitForChild('Primitives'))
local makeVFXPart = Primitives.makeVFXPart
local easeOut = Primitives.easeOut
local orthonormalFrameFromNormal = Primitives.orthonormalFrameFromNormal

local SlashAndHitFX = {}

local SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local rng = Random.new()

-- Jagged lightning polyline between two local points.
local function bolt(holder, color, from, to, jitter, width, duration)
	local pts = { from }
	for i = 1, 3 do
		pts[#pts + 1] = from:Lerp(to, i / 4) + rng:NextUnitVector() * jitter
	end
	pts[#pts + 1] = to
	for i = 1, #pts - 1 do
		local draw = Primitives.newStreak(holder, color, 8)
		Primitives.animate(duration, function(u)
			draw(pts[i], pts[i + 1], width * (1 - u), width * 0.6 * (1 - u), u * u)
		end)
	end
end

-- Element signature: what makes each weapon's effects recognisable.
local function elementBurst(holder, wCfg, pos, power)
	local att = Instance.new('Attachment')
	att.Position = pos or Vector3.zero
	att.Parent = holder
	local element = wCfg.element
	local function emit(count, props)
		Primitives.newEmitter(att, props):Emit(math.max(1, math.floor(count * power)))
	end
	if element == 'Solar Plasma' then
		emit(16, { color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.34, 0),
			lifetime = NumberRange.new(0.35, 0.8), speed = NumberRange.new(4, 14), accel = Vector3.new(0, 16, 0), brightness = 7 })
	elseif element == 'Molten Blaze' then
		emit(20, { color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.3, 0.06),
			lifetime = NumberRange.new(0.4, 0.75), speed = NumberRange.new(12, 30), accel = Vector3.new(0, -70, 0), drag = 1, streak = true, brightness = 8 })
		emit(5, { texture = SMOKE, color = ColorSequence.new(Color3.fromRGB(70, 48, 40)), size = NumberSequence.new(1.2, 3.4),
			transparency = NumberSequence.new(0.45, 1), lifetime = NumberRange.new(0.4, 0.8), speed = NumberRange.new(2, 6), emission = 0, brightness = 1 })
	elseif element == 'Arc Shock' then
		for _ = 1, math.max(2, math.floor(4 * power)) do
			local p = att.Position
			bolt(holder, wCfg.coreColor, p, p + rng:NextUnitVector() * (2.2 + 2.0 * power), 0.7, 0.16, 0.14)
		end
	else -- Astral Override
		emit(14, { color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.5, 0),
			lifetime = NumberRange.new(0.25, 0.55), speed = NumberRange.new(8, 22), drag = 7, brightness = 7 })
	end
end
SlashAndHitFX.elementBurst = elementBurst

-- Thin speed lines that trail the blade path.
local function speedLines(originCF, wCfg, rot, radius, span, sweepDir, sc)
	local holder = Primitives.newHolder(originCF * CFrame.new(0, 0.5, -0.75), 0.6)
	for i = 1, 5 do
		local draw = Primitives.newRibbon(holder, 6, if i % 2 == 0 then wCfg.coreColor else wCfg.primaryColor, 6)
		local r = radius * (0.68 + rng:NextNumber() * 0.55)
		local lag = 0.04 + rng:NextNumber() * 0.16
		local lift = CFrame.new(0, (rng:NextNumber() - 0.5) * 0.9 * sc, 0)
		Primitives.animate(0.3, function(u)
			local v = math.clamp((u - lag) / (1 - lag), 0, 1)
			local head = Primitives.easeOut(math.min(1, v / 0.5), 3)
			local tail = math.clamp((v - 0.1) / 0.9, 0, 1) ^ 1.3
			local start = -sweepDir * span * 0.5 + sweepDir * span * tail
			draw(rot * lift, r, start, sweepDir * span * math.max(0.001, head - tail), function(x)
				return 0.11 * sc * math.sin(math.pi * x)
			end, function()
				return if v <= 0 then 1 else v * v
			end)
		end)
	end
end

-- Crescent slash wave (atau twin crossed arcs / tusukan dengan cincin sonik).
function SlashAndHitFX.spawnSlashWave(originCF, wCfg, comboSpec, scale)
	local sc = scale or 1.0
	local radius = (comboSpec.waveRadius or 6.0) * sc
	local primary = wCfg.primaryColor
	local core = wCfg.coreColor

	if comboSpec.isThrust then
		local base = originCF * CFrame.new(0.15, 0.45, -3.2)
		local holder = Primitives.newHolder(base, 0.5)
		local reach = radius * 2.2
		local lance = Primitives.newStreak(holder, primary, 3)
		local hot = Primitives.newStreak(holder, core, 8)
		local strands = {}
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2 + math.random()
			strands[i] = {
				offset = Vector3.new(math.cos(a), math.sin(a), 0) * (0.5 + math.random() * 0.9) * sc,
				lag = math.random() * 0.25,
				draw = Primitives.newStreak(holder, if i % 2 == 0 then core else primary, 4),
			}
		end
		Primitives.animate(0.3, function(u)
			local tip = Vector3.new(0, 0, -reach * easeOut(math.min(1, u / 0.4), 4))
			local tail = Vector3.new(0, 0, -reach * u * u)
			local thin = 1 - u
			lance(tail, tip, 0.1, 1.3 * sc * thin, 0.3 + 0.7 * u)
			hot(tail, tip, 0.05, 0.42 * sc * thin, u * u)
			for _, st in strands do
				local v = math.clamp((u - st.lag) / (1 - st.lag), 0, 1)
				local z = -reach * easeOut(v, 2)
				st.draw(st.offset + Vector3.new(0, 0, z + 2.4 * sc), st.offset * (1 + v * 0.5) + Vector3.new(0, 0, z), 0, 0.14 * sc, if v <= 0 then 1 else v)
			end
		end)
		for i = 1, 3 do
			task.delay((i - 1) * 0.04, function()
				local cf = base * CFrame.new(0, 0, -i * 2.1 * sc) * CFrame.Angles(math.pi / 2, 0, 0)
				Primitives.shockRing(cf, 0.3 * sc, (3.4 - i * 0.6) * sc, 0.55 * sc, if i == 1 then core else primary, 0.24)
			end)
		end
		Primitives.flashLight(holder, primary, 3, 14, 0.25)
		return
	end

	local roll = math.rad(comboSpec.waveRoll or -24)
	local pitch = math.rad(comboSpec.wavePitch or -12)
	local span = math.rad(comboSpec.waveArcDeg or 154)
	local dir = if roll < 0 then 1 else -1

	local function spawnArc(rot, sizeMul, sweepDir)
		Primitives.slashArc(originCF * CFrame.new(0, 0.5, -0.75), {
			frame = rot,
			radius = radius * 0.95 * sizeMul,
			span = span,
			dir = sweepDir,
			width = 2.6 * sc * sizeMul,
			color = primary,
			core = core,
			duration = 0.3,
			travel = Vector3.new(0, 0, -4.5 * sc),
		})
		-- Delayed, wider, darker echo gives the swing a visible wake.
		task.delay(0.045, Primitives.slashArc, originCF * CFrame.new(0, 0.5, -0.75), {
			frame = rot,
			radius = radius * 1.14 * sizeMul,
			span = span * 0.9,
			dir = sweepDir,
			width = 1.5 * sc * sizeMul,
			color = wCfg.secondaryColor,
			core = primary,
			duration = 0.42,
			travel = Vector3.new(0, 0, -6.0 * sc),
		})
		speedLines(originCF, wCfg, rot, radius * sizeMul, span, sweepDir, sc)
	end

	spawnArc(CFrame.Angles(pitch, 0, roll), 1.0, dir)
	if comboSpec.dualWave then
		task.delay(0.05, spawnArc, CFrame.Angles(-pitch, 0, -roll), 0.92, -dir)
	end

	local tipHolder = Primitives.newHolder(originCF * CFrame.new(0, 0.5, -radius * 0.9), 0.9)
	elementBurst(tipHolder, wCfg, Vector3.zero, 0.6)
	Primitives.flashLight(tipHolder, primary, 2.5, 13, 0.22)

	if comboSpec.groundSlamScale then -- finisher: full circular shockwave at the feet
		Primitives.shockRing(originCF * CFrame.new(0, -2.4, -1.5), 1.0, radius * 1.5, 1.1 * sc, primary, 0.35, 5)
	end
end

-- Percikan garis, kilat inti, bintang impact, dan cincin ganda saat kena target.
function SlashAndHitFX.spawnHitFX(hitPos, normal, wCfg, heavy)
	local sc = if heavy then 1.45 else 1.0
	local n = if normal and normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local holder = Primitives.newHolder(CFrame.new(hitPos), 1.2)

	-- Long white-hot cut line through the contact point, readable even at a distance.
	local cam = workspace.CurrentCamera
	local right = if cam then cam.CFrame.RightVector else Vector3.xAxis
	local up = if cam then cam.CFrame.UpVector else Vector3.yAxis
	local ang = math.rad(rng:NextNumber(-55, 55))
	local axis = right * math.cos(ang) + up * math.sin(ang)
	local cutGlow = Primitives.newStreak(holder, wCfg.primaryColor, 5)
	local cutCore = Primitives.newStreak(holder, Color3.new(1, 1, 1), 10)
	Primitives.animate(0.2, function(u)
		local half = axis * (1.2 + 3.6 * easeOut(u, 4)) * sc
		local thin = (1 - u) ^ 1.5
		cutGlow(-half, half, 0, 0.85 * sc * thin, u)
		cutCore(-half * 0.8, half * 0.8, 0.02, 0.28 * sc * thin, u * u)
	end)
	elementBurst(holder, wCfg, Vector3.zero, if heavy then 1.3 else 0.8)

	-- Dust puff pushed along the surface normal.
	local puff = Instance.new('Attachment')
	puff.Parent = holder
	Primitives.newEmitter(puff, {
		texture = SMOKE,
		color = ColorSequence.new(Color3.fromRGB(196, 188, 176)),
		size = NumberSequence.new(0.6 * sc, 2.6 * sc),
		transparency = NumberSequence.new(0.55, 1),
		lifetime = NumberRange.new(0.2, 0.42),
		speed = NumberRange.new(5, 13),
		emission = 0.2,
		brightness = 1,
	}):Emit(if heavy then 9 else 5)

	local att = Instance.new('Attachment')
	att.Parent = holder
	Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.primaryColor),
		size = NumberSequence.new(0.55 * sc, 0),
		lifetime = NumberRange.new(0.14, 0.38),
		speed = NumberRange.new(26 * sc, 58 * sc),
		drag = 6,
		accel = Vector3.new(0, -30, 0),
		brightness = 6,
		streak = true,
	}):Emit(if heavy then 30 else 18)

	local core = makeVFXPart(Vector3.one * 0.6 * sc, CFrame.new(hitPos), wCfg.coreColor, Enum.Material.Neon, Enum.PartType.Ball, 0)
	core.Parent = holder
	Primitives.animate(0.12, function(u)
		core.Size = Vector3.one * (0.6 + 2.0 * easeOut(u)) * sc
		core.Transparency = u
	end)

	local spikes = {}
	local count = if heavy then 11 else 7
	for i = 1, count do
		spikes[i] = {
			dir = (rng:NextUnitVector() + n * 0.6).Unit,
			len = (2.6 + math.random() * 3.0) * sc,
			draw = Primitives.newStreak(holder, if i % 2 == 0 then wCfg.primaryColor else wCfg.coreColor, 7),
		}
	end
	Primitives.animate(0.17, function(u)
		for _, s in spikes do
			s.draw(s.dir * s.len * u * u, s.dir * s.len * easeOut(u, 4), 0.34 * sc * (1 - u), 0, u * u)
		end
	end)

	local ringCF = orthonormalFrameFromNormal(hitPos, n, Vector3.zAxis)
	Primitives.shockRing(ringCF, 0.3 * sc, 3.2 * sc, 0.7 * sc, wCfg.coreColor, 0.22, 6)
	task.delay(0.05, function()
		Primitives.shockRing(ringCF, 0.3 * sc, 4.6 * sc, 0.3 * sc, wCfg.primaryColor, 0.28)
	end)

	Primitives.flashLight(holder, wCfg.primaryColor, 5 * sc, 12 * sc, 0.2)
	if heavy then
		Primitives.screenFlash(hitPos, wCfg.primaryColor, 0.7)
	end
end

return SlashAndHitFX
```

### `src/shared/WeaponsController/WeaponSkills.luau` (205 lines)

```luau
--!strict
-- Client side of the E skills for Greatsword, Halberd and Twin Katanas.
-- The Warhammer keeps the Ground Slam in AttackRunner. Damage for these three is decided by the server.
local WeaponsFolder = script.Parent
local AnimData = require(WeaponsFolder:WaitForChild('AnimData'))
local VFX = require(WeaponsFolder:WaitForChild('Vfx'))
local Audio = require(WeaponsFolder:WaitForChild('Audio'))
local Feel = require(WeaponsFolder:WaitForChild('Feel'))
local SkillMath = require(WeaponsFolder:WaitForChild('SkillMath'))

local OffhandManager = require(script.Parent:WaitForChild('OffhandManager'))
local PoseDriver = require(script.Parent:WaitForChild('PoseDriver'))

local WeaponSkills = {}

local CLIP = { solarWave = 'GS_3', stormCharge = 'HB_1', phaseStep = 'TK_2' }

local function approach(value, target, rate, dt)
	return value + (target - value) * (1 - math.exp(-rate * dt))
end

local function send(self, action, origin, dir, amount)
	if self.skillRemote then
		self.skillRemote:FireServer(action, self.weaponId, origin, dir, amount)
	end
end

local function sk_cooldown(self)
	return self.weaponCfg.slamCooldown
end

local function enter(self, state, phase)
	state.phase = phase
	state.t = 0
end

function WeaponSkills.start(self, dir)
	local sk = self.weaponCfg.skill
	local name = AnimData.resolve(self.weaponId, CLIP[sk.kind])
	local clip = AnimData.CLIPS[name]
	if not clip then return false end

	self.attacking = true
	self.bufferedCombo = false
	self.attackKind = 'wskill'
	self.attackSpec = sk
	self.animClipName = name
	self.animTime = 0
	self.animDur = clip.dur
	self.lungeSpeed = 0
	self.wskill = { sk = sk, clip = clip, phase = 'windup', t = 0, dir = dir }
	PoseDriver.beginBlendIn(self, 0.12, true)
	OffhandManager.setTrails(self, true)
	self.character:SetAttribute('WeaponSlamGraceUntil', os.clock() + 3.5)
	self.character:SetAttribute('WeaponAttacking', true)
	self.character:SetAttribute('LastAttackType', sk.name)
	Audio.playWindup(self.hrp.Position, self.weaponCfg.mass)

	if sk.kind == 'solarWave' then
		self.wskill.phase = 'charge'
		self.wskill.setAura, self.wskill.stopAura = VFX.chargeAura(self.hrp, self.weaponCfg)
		self.wskill.setHum, self.wskill.stopHum = Audio.chargeLoop(self.hrp)
		send(self, 'begin', self.hrp.Position, dir, 0)
	end
	return true
end

-- Only the charged skill cares about the key being let go.
function WeaponSkills.release(self)
	if self.attackKind == 'wskill' and self.wskill and self.wskill.phase == 'charge' then
		self.wskill.released = true
	end
end

function WeaponSkills.cleanup(self)
	local s = self.wskill
	if not s then return end
	if s.stopAura then s.stopAura() end
	if s.stopHum then s.stopHum() end
	if s.phase == 'dash' then
		self.hrp.AssemblyLinearVelocity = Vector3.zero
	end
	self.wskill = nil
	self.character:SetAttribute('WeaponSlamGraceUntil', os.clock() + 0.5)
end

local function stepSolar(self, s, dt)
	local sk, clip = s.sk, s.clip
	local coil = math.max(0, clip.activeStart - 0.05) * clip.dur
	if s.phase == 'charge' then
		self.animTime = approach(self.animTime, coil, 7, dt)
		local charge = math.clamp(s.t / sk.chargeTime, 0, 1)
		s.setAura(charge)
		s.setHum(charge)
		s.dir = self:faceCamera()
		if (s.released and s.t >= sk.minCharge) or s.t >= sk.chargeTime + 0.8 then
			s.charge = charge
			s.stopAura()
			s.stopAura = nil
			s.stopHum()
			s.stopHum = nil
			send(self, 'cast', self.hrp.Position, s.dir, charge)
			-- Cooldown counts from the release, matching the server.
			self.slamCooldownEnd = os.clock() + sk_cooldown(self)
			self.skillReady[self.weaponId] = self.slamCooldownEnd
			self.character:SetAttribute('WeaponSlamReadyAt', self.slamCooldownEnd)
			Audio.playSwing(self.hrp.Position, 'energy', self.weaponCfg.mass)
			enter(self, s, 'release')
		end
	else
		self.animTime += dt * 1.25
		if not s.fired and self.animTime >= clip.waveAt * clip.dur then
			s.fired = true
			local w = SkillMath.solarWave(sk, s.charge)
			local origin = self.hrp.Position
			local range = SkillMath.clearRange(origin, s.dir, w.range)
			VFX.solarWave(origin, s.dir, range, w.width, range / sk.speed, self.weaponCfg, s.charge)
			Feel.impact(s.dir, 0.5 + 0.6 * s.charge)
			Audio.playSlam(origin, 0.6 + 0.6 * s.charge)
		end
		if self.animTime >= clip.dur then return true end
	end
	return false
end

local function stepStorm(self, s, dt)
	local sk, clip = s.sk, s.clip
	if s.phase == 'windup' then
		self.animTime = approach(self.animTime, clip.activeStart * clip.dur, 14, dt)
		if s.t >= sk.windup then
			s.origin = self.hrp.Position
			s.distance = SkillMath.clearRange(s.origin, s.dir, sk.range)
			send(self, 'cast', s.origin, s.dir, s.distance)
			VFX.stormCharge(s.origin, s.origin + s.dir * s.distance, sk.dashTime, self.weaponCfg)
			Audio.playSwing(s.origin, 'energy', self.weaponCfg.mass)
			Feel.impact(s.dir, 0.6)
			enter(self, s, 'dash')
		end
	elseif s.phase == 'dash' then
		self.animTime = approach(self.animTime, clip.waveAt * clip.dur, 25, dt)
		local speed = s.distance / sk.dashTime
		if self.lungeLV then
			self.lungeLV.PlaneVelocity = Vector2.new(s.dir.X * speed, s.dir.Z * speed)
			self.lungeLV.Enabled = true
		end
		if s.t >= sk.dashTime then
			if self.lungeLV then self.lungeLV.Enabled = false end
			self.hrp.AssemblyLinearVelocity = Vector3.new(0, self.hrp.AssemblyLinearVelocity.Y, 0)
			enter(self, s, 'recover')
		end
	else
		self.animTime += dt * 0.85
		if s.t >= sk.recover then return true end
	end
	return false
end

local function stepPhase(self, s, dt)
	local sk, clip = s.sk, s.clip
	if s.phase == 'windup' then
		self.animTime = approach(self.animTime, clip.activeStart * clip.dur, 22, dt)
		if s.t >= sk.windup then
			s.origin = self.hrp.Position
			s.rotation = self.hrp.CFrame.Rotation
			s.distance = SkillMath.clearRange(s.origin, s.dir, sk.range)
			send(self, 'cast', s.origin, s.dir, s.distance)
			VFX.phaseStep(self.character, s.origin, s.origin + s.dir * s.distance, sk.dashTime, sk.detonate, self.weaponCfg)
			Audio.playSwing(s.origin, 'light', self.weaponCfg.mass)
			Feel.impact(s.dir, 0.3)
			task.delay(sk.dashTime + sk.detonate, function()
				if not self.destroyed then
					Audio.playSlam(s.origin + s.dir * s.distance * 0.5, 0.6)
					VFX.addShake(0.8)
				end
			end)
			enter(self, s, 'dash')
		end
	elseif s.phase == 'dash' then
		self.animTime = approach(self.animTime, clip.activeEnd * clip.dur, 25, dt)
		local u = math.clamp(s.t / sk.dashTime, 0, 1)
		-- Moved by CFrame so the step passes through enemies; walls were already ruled out by clearRange.
		self.hrp.CFrame = CFrame.new(s.origin + s.dir * s.distance * u) * s.rotation
		self.hrp.AssemblyLinearVelocity = Vector3.zero
		if u >= 1 then enter(self, s, 'recover') end
	else
		self.animTime += dt
		if s.t >= sk.recover then return true end
	end
	return false
end

local STEPS = { solarWave = stepSolar, stormCharge = stepStorm, phaseStep = stepPhase }

-- Returns true when the skill is over.
function WeaponSkills.step(self, dt)
	local s = self.wskill
	if not s then return true end
	s.t += dt
	local done = STEPS[s.sk.kind](self, s, dt)
	self.animTime = math.min(self.animTime, self.animDur)
	return done
end

return WeaponSkills
```

### `src/server/PistolService/init.luau` (1011 lines)

```luau
--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local LimbHealthService = require(script.Parent:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(script.Parent:WaitForChild("RagdollRigSetup"))
local SurvivalServer = script.Parent:WaitForChild("survival")
local CloudModelLoader = require(SurvivalServer:WaitForChild("CloudModelLoader"))
local MasteryService = require(SurvivalServer:WaitForChild("MasteryService"))
local MonsterComponentService = require(SurvivalServer:WaitForChild("MonsterComponentService"))

type LimbName = LimbTypes.LimbName
type RemoteBundle = CharacterRemotes.RemoteBundle
type BulletImpactPayload = WeaponConfig.BulletImpactPayload
type WeaponStats = WeaponConfig.WeaponStats
type CombatHooks = SurvivalTypes.CombatHooks
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

local ATTR = SurvivalTypes.Attributes

type CharacterHitAggregate = {
	Limb: LimbName,
	Dir: Vector3,
	HitPoint: Vector3,
	Impact: BulletImpactPayload,
	IsHeadshot: boolean,
	IsTorso: boolean,
	Severed: boolean,
	ShotDistance: number,
	GrazedGuard: boolean,
}

type PendingVisualEntry = {
	HitPoint: Vector3,
	HitNormal: Vector3,
	HitCharacter: Model?,
	HitMatName: string,
	IsHeadHit: boolean,
	IsFirstPellet: boolean,
	HitLimb: LimbName?,
	ShotDistance: number,
	AudioPrio: number,
}

local PistolService = {}

local DEFAULT_LOADOUT: { string } = table.freeze({ "BlockPistol" })
local PRELOAD_FIREARMS: { string } = table.freeze({ "BlockPistol", "BlockShotgun", "BlockSMG", "HeavySniper" })
local RIGHT_ARM_NAMES: { string } = table.freeze({ "RightUpperArm", "RightLowerArm", "RightHand" })
local LEFT_ARM_NAMES: { string } = table.freeze({ "LeftUpperArm", "LeftLowerArm", "LeftHand" })
local LEFT_ARM_TRAUMA_RELOAD_SLOW = 1.45
local WALK_SETTLED_SPEED_MAX = 9.6

local lastFireTime: { [Player]: number } = {}
local lastFastMoveAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local painStumbleSeqByChar: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local combatHooks: CombatHooks = {}
local survivalRemotesRef: SurvivalRemoteBundle? = nil
local survivalRemotesBound = false
-- Weak keys so destroyed tools (death/respawn) drop their pending reload tokens automatically
local reloadTokens: { [Tool]: number } = setmetatable({}, { __mode = "k" }) :: any

function PistolService.SetCombatHooks(hooks: CombatHooks)
	combatHooks = hooks
end

local function isRightArmSevered(char: Model): boolean
	for _, partName in RIGHT_ARM_NAMES do
		local part = char:FindFirstChild(partName)
		if part and part:GetAttribute("LimbSevered") == true then
			return true
		end
	end
	return false
end

local function isLeftArmSevered(char: Model): boolean
	for _, partName in LEFT_ARM_NAMES do
		local part = char:FindFirstChild(partName)
		if part and part:GetAttribute("LimbSevered") == true then
			return true
		end
	end
	return false
end

local function readArmRatio(char: Model, attrName: string, armNames: { string }): number
	local raw = char:GetAttribute(attrName)
	if typeof(raw) == "number" and raw == raw then
		return math.clamp(raw, 0.0, 1.0)
	end
	local worst = 1.0
	for _, pName in armNames do
		local part = char:FindFirstChild(pName)
		if part and part:IsA("BasePart") then
			if part:GetAttribute("LimbSevered") == true then
				return 0.0
			end
			local hp = part:GetAttribute("LimbHealth")
			local maxHp = part:GetAttribute("LimbMaxHealth")
			if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0 then
				worst = math.min(worst, math.clamp(hp / maxHp, 0.0, 1.0))
			end
		end
	end
	return worst
end

local function toastPlayer(player: Player?, category: string, message: string)
	local bundle = survivalRemotesRef
	if bundle and player and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local function notifyGunshotNoise(shooter: Player, origin: Vector3, radiusStuds: number, weaponId: string)
	local hook = combatHooks.OnGunshotNoise
	if not hook then
		return
	end
	local ok, err = pcall(hook, shooter, origin, radiusStuds, weaponId)
	if not ok then
		warn("[PistolService] OnGunshotNoise hook failed: " .. tostring(err))
	end
end

local function getReserveAmmo(player: Player, ammoType: string, fallbackMax: number): number
	local hook = combatHooks.GetReserveAmmo
	if hook then
		local ok, count = pcall(hook, player, ammoType)
		if ok and typeof(count) == "number" and count == count then
			return math.max(0, math.floor(count))
		end
	end
	if player:GetAttribute("BackpackManagedLoadout") == true then
		return 0
	end
	return fallbackMax
end

local function consumeReserveAmmo(player: Player, ammoType: string, requested: number): number
	if requested <= 0 then
		return 0
	end
	local hook = combatHooks.ConsumeReserveAmmo
	if hook then
		local ok, taken = pcall(hook, player, ammoType, requested)
		if ok and typeof(taken) == "number" and taken == taken then
			return math.max(0, math.floor(taken))
		end
	end
	if player:GetAttribute("BackpackManagedLoadout") == true then
		return 0
	end
	return requested
end

local function isShooterIncapacitated(char: Model): boolean
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return true
	end
	if char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return true
	end
	local downed = LimbHealthService.IsDowned(char)
	if downed then
		return true
	end
	local medEndsAt = char:GetAttribute(ATTR.MedicalActionEndsAt)
	if typeof(medEndsAt) == "number" and Workspace:GetServerTimeNow() < medEndsAt then
		return true
	end
	if char:GetAttribute(ATTR.CarvingMonster) == true then
		return true
	end
	return isRightArmSevered(char)
end

-- Studio-placed guns may lack runtime ammo attributes; seed them from live stats on first use
local function readAmmoInMag(tool: Tool, stats: WeaponStats): number
	local raw = tool:GetAttribute(ATTR.AmmoInMag)
	if typeof(raw) == "number" and raw == raw then
		return math.max(0, math.floor(raw))
	end
	tool:SetAttribute(ATTR.AmmoInMag, stats.MagSize)
	tool:SetAttribute(ATTR.IsReloading, false)
	return stats.MagSize
end

local function canDamageCharacter(shooterChar: Model?, victimChar: Model): boolean
	local gate = combatHooks.IsPvpAllowed
	if not gate or not shooterChar then
		return true
	end
	local ok, allowed = pcall(gate, shooterChar, victimChar)
	-- Fail open on hook errors so a broken law module never makes guns silently useless during playtests
	return not ok or allowed == true
end

local function notifyAttackLanded(shooter: Player, victimChar: Model, damage: number, isLethal: boolean)
	local hook = combatHooks.OnAttackLanded
	if not hook then
		return
	end
	local ok, err = pcall(hook, shooter, victimChar, damage, isLethal)
	if not ok then
		warn("[PistolService] OnAttackLanded hook failed: " .. tostring(err))
	end
end

local function isCharacterDying(char: Model): boolean
	if char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return true
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	return humanoid == nil or humanoid.Health <= 0
end

local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < math.huge
		and math.abs(v.Y) < math.huge
		and math.abs(v.Z) < math.huge
end


local WeaponBuilder = require(script.WeaponBuilder)

function PistolService.BuildWeaponTool(weaponId: string): Tool
	return WeaponBuilder.buildWeaponTool(weaponId)
end

function PistolService.GiveToPlayer(player: Player)
	WeaponBuilder.giveToPlayer(player)
end

local function findEquippedBallisticGun(char: Model): Tool?
	for _, child in char:GetChildren() do
		if WeaponConfig.IsBallisticGun(child) then
			return child :: Tool
		end
	end
	return nil
end

local function resolveServerGunAndMuzzle(shooter: Player): (Tool?, Vector3?, Vector3?)
	local char = shooter.Character
	if not char then
		return nil, nil, nil
	end
	local tool = findEquippedBallisticGun(char)
	if not tool then
		return nil, nil, nil
	end

	local muzzlePos: Vector3? = nil
	local muzzleAtt = tool:FindFirstChild("MuzzlePoint", true)
	if muzzleAtt and muzzleAtt:IsA("Attachment") then
		muzzlePos = muzzleAtt.WorldPosition
	else
		local barrelPart = tool:FindFirstChild("BarrelTip")
			or tool:FindFirstChild("Frame")
			or tool:FindFirstChild("Handle")
		if barrelPart and barrelPart:IsA("BasePart") then
			muzzlePos = barrelPart.Position + barrelPart.CFrame.LookVector * (barrelPart.Size.Z * 0.5)
		end
	end

	if not muzzlePos then
		return nil, nil, nil
	end

	-- Prevent shooting through thin walls when barrel clips into geometry ahead of head/torso
	local head = char:FindFirstChild("Head") or char:FindFirstChild("UpperTorso")
	local rayOrigin = muzzlePos
	if head and head:IsA("BasePart") then
		local toMuzzle = muzzlePos - head.Position
		if toMuzzle.Magnitude > 0.1 then
			local wallIgnore: { Instance } = { char }
			RigUtils.AppendPartyCharactersToIgnore(char, wallIgnore)
			local wallParams = RaycastParams.new()
			wallParams.FilterType = Enum.RaycastFilterType.Exclude
			wallParams.FilterDescendantsInstances = wallIgnore
			wallParams.IgnoreWater = true
			if Workspace:Raycast(head.Position, toMuzzle, wallParams) then
				rayOrigin = head.Position
			end
		end
	end

	return tool, muzzlePos, rayOrigin
end

local function applyConeSpread(baseDir: Vector3, spreadDeg: number): Vector3
	if spreadDeg <= 0.01 then
		return baseDir
	end
	local spreadRad = math.rad(spreadDeg)
	local theta = math.random() * math.pi * 2.0
	local radius = math.sqrt(math.random()) * math.tan(spreadRad)
	local basis = CFrame.lookAt(Vector3.zero, baseDir)
	local offset = basis.RightVector * (math.cos(theta) * radius) + basis.UpVector * (math.sin(theta) * radius)
	return (baseDir + offset).Unit
end

local function resolveReloadSpeedMult(player: Player): number
	local hook = combatHooks.GetReloadSpeedMult
	if not hook then
		return 1.0
	end
	local ok, value = pcall(hook, player)
	if ok and typeof(value) == "number" and value == value and value > 0 then
		return math.clamp(value, 0.25, 4.0)
	end
	return 1.0
end

local function startReload(player: Player)
	local char = player.Character
	if not char or isShooterIncapacitated(char) then
		return
	end
	local tool = findEquippedBallisticGun(char)
	if not tool or tool:GetAttribute(ATTR.IsReloading) == true then
		return
	end

	local stats = WeaponConfig.ReadFromTool(tool)
	if stats.TwoHandedLongGun and isLeftArmSevered(char) then
		toastPlayer(player, "Danger", "Cannot reload a two-handed firearm with a severed support arm.")
		return
	end
	local curInMag = readAmmoInMag(tool, stats)
	if curInMag >= stats.MagSize then
		return
	end
	local infAmmo = player:GetAttribute("DevInfiniteAmmo") == true
	if not infAmmo and getReserveAmmo(player, stats.AmmoType, stats.MagSize) <= 0 then
		toastPlayer(player, "Danger", string.format("No %s reserve ammo left!", stats.AmmoType))
		return
	end

	local token = (reloadTokens[tool] or 0) + 1
	reloadTokens[tool] = token
	local leftArmRatio = readArmRatio(char, ATTR.LeftArmHealthRatio, LEFT_ARM_NAMES)
	local traumaSlow = if leftArmRatio <= 0.35 or isLeftArmSevered(char) then LEFT_ARM_TRAUMA_RELOAD_SLOW else 1.0
	local upgRaw = tool:GetAttribute("WeaponUpgradeTier")
	local upgTier = if typeof(upgRaw) == "number" then math.floor(upgRaw) else 0
	local upgDef = if upgTier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTier) else nil
	local upgSpeedMult = if upgDef then upgDef.SpeedMult else 1.0
	local effectiveReloadSec = (stats.ReloadTime * traumaSlow) / (resolveReloadSpeedMult(player) * upgSpeedMult)
	tool:SetAttribute("ActiveReloadDuration", effectiveReloadSec)
	tool:SetAttribute(ATTR.IsReloading, true)

	-- Unequipping mid-reload cancels it (no refill), matching how the HUD reads the IsReloading attribute
	local cancelConn: RBXScriptConnection? = nil
	cancelConn = tool.AncestryChanged:Connect(function()
		if tool.Parent ~= char and reloadTokens[tool] == token then
			reloadTokens[tool] = token + 1
			tool:SetAttribute(ATTR.IsReloading, false)
			if cancelConn then
				cancelConn:Disconnect()
			end
		end
	end)

	task.delay(effectiveReloadSec, function()
		if cancelConn then
			cancelConn:Disconnect()
		end
		if reloadTokens[tool] ~= token or tool.Parent == nil or not player.Parent then
			return
		end
		reloadTokens[tool] = nil
		local liveStats = WeaponConfig.ReadFromTool(tool)
		local liveCur = readAmmoInMag(tool, liveStats)
		local needed = math.max(0, liveStats.MagSize - liveCur)
		local pulled = if player:GetAttribute("DevInfiniteAmmo") == true
			then needed
			else consumeReserveAmmo(player, liveStats.AmmoType, needed)
		tool:SetAttribute(ATTR.AmmoInMag, liveCur + pulled)
		tool:SetAttribute(ATTR.IsReloading, false)
	end)
end

-- Instantly moves a slice of rounds from Reserve into the equipped gun's magazine on Perfect Dodge (zero magic bullets)
function PistolService.TacticalTopUpMagazine(char: Model, fraction: number): number
	local tool = findEquippedBallisticGun(char)
	if not tool then
		return 0
	end
	local player = Players:GetPlayerFromCharacter(char)
	local stats = WeaponConfig.ReadFromTool(tool)
	local current = readAmmoInMag(tool, stats)
	if current >= stats.MagSize and tool:GetAttribute(ATTR.IsReloading) ~= true then
		return 0
	end

	local want = math.min(stats.MagSize - current, math.max(2, math.ceil(stats.MagSize * math.clamp(fraction, 0.1, 1.0))))
	local pulled = if player
		then consumeReserveAmmo(player, stats.AmmoType, want)
		else want

	if pulled <= 0 then
		return 0
	end

	-- Invalidate any pending reload timer cleanly once reserve rounds transfer in
	reloadTokens[tool] = (reloadTokens[tool] or 0) + 1
	local nextAmmo = math.min(stats.MagSize, current + pulled)
	tool:SetAttribute(ATTR.AmmoInMag, nextAmmo)
	tool:SetAttribute(ATTR.IsReloading, false)
	local prevSeq = tool:GetAttribute("LastTacticalTopUpSeq")
	local nextSeq = (if typeof(prevSeq) == "number" then prevSeq else 0) + 1
	tool:SetAttribute("LastTacticalTopUpSeq", nextSeq)
	return nextAmmo - current
end

-- CQB melee stuffing (<= 5.5 studs): cancels active reload and jolts shooter aim via CqbAimPunchSeq
function PistolService.InterruptShooterOnCloseMelee(victimChar: Model, attackerPos: Vector3)
	local root = victimChar:FindFirstChild("HumanoidRootPart") or victimChar:FindFirstChild("UpperTorso")
	if root and root:IsA("BasePart") and (root.Position - attackerPos).Magnitude > 6.2 then
		return
	end
	local tool = findEquippedBallisticGun(victimChar)
	if not tool then
		return
	end
	if tool:GetAttribute(ATTR.IsReloading) == true then
		reloadTokens[tool] = (reloadTokens[tool] or 0) + 1
		tool:SetAttribute(ATTR.IsReloading, false)
	end
	local prevSeq = victimChar:GetAttribute(ATTR.CqbAimPunchSeq)
	local nextSeq = (if typeof(prevSeq) == "number" then prevSeq else 0) + 1
	victimChar:SetAttribute(ATTR.CqbAimPunchSeq, nextSeq)
end

function PistolService.HasLoadedExecutionGun(actorChar: Model): boolean
	local tool = findEquippedBallisticGun(actorChar)
	if not tool or tool:GetAttribute(ATTR.IsReloading) == true then
		return false
	end
	local stats = WeaponConfig.ReadFromTool(tool)
	if stats.TwoHandedLongGun and isLeftArmSevered(actorChar) then
		return false
	end
	return readAmmoInMag(tool, stats) >= 1
end

function PistolService.TryConsumeRoundForExecution(actor: Player, actorChar: Model): (boolean, string, number)
	local tool, muzzlePos = resolveServerGunAndMuzzle(actor)
	if not tool or tool.Parent ~= actorChar or tool:GetAttribute(ATTR.IsReloading) == true then
		return false, "BlockPistol", 0
	end
	local stats = WeaponConfig.ReadFromTool(tool)
	if stats.TwoHandedLongGun and isLeftArmSevered(actorChar) then
		return false, stats.WeaponId, 0
	end
	local cur = readAmmoInMag(tool, stats)
	local infAmmo = actor:GetAttribute("DevInfiniteAmmo") == true
	if cur <= 0 and not infAmmo then
		return false, stats.WeaponId, 0
	end
	if not infAmmo then
		tool:SetAttribute(ATTR.AmmoInMag, cur - 1)
	end
	local noisePos = muzzlePos or (if actorChar.PrimaryPart then actorChar.PrimaryPart.Position else Vector3.zero)
	notifyGunshotNoise(actor, noisePos, stats.NoiseRadiusStuds, stats.WeaponId)
	return true, stats.WeaponId, stats.NoiseRadiusStuds
end

function PistolService.BindSurvivalRemotes(survivalRemotes: SurvivalRemoteBundle)
	survivalRemotesRef = survivalRemotes
	if survivalRemotesBound then
		return
	end
	survivalRemotesBound = true
	survivalRemotes.ReloadRequest.OnServerEvent:Connect(function(player: Player)
		startReload(player)
	end)
end

function PistolService.Start(remotes: RemoteBundle)
	CloudModelLoader.PreloadKeys(PRELOAD_FIREARMS, "Firearms_AlbedoDecal")

	local function bindPlayerTool(player: Player)
		player.CharacterAdded:Connect(function(_char: Model)
			task.delay(0.4, PistolService.GiveToPlayer, player)
		end)
		if player.Character then
			task.delay(0.4, PistolService.GiveToPlayer, player)
		end
	end

	for _, player in Players:GetPlayers() do
		bindPlayerTool(player)
	end
	Players.PlayerAdded:Connect(bindPlayerTool)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastFireTime[player] = nil
	end)

	-- Client sends exact aimed world point + viewport ray; server validates camera proximity and fires dead-on crosshair
	remotes.PistolFire.OnServerEvent:Connect(function(
		shooter: Player,
		rawTargetPoint: unknown,
		rawCamOrigin: unknown,
		rawCamDir: unknown,
		rawHintHitPart: unknown
	)
		if typeof(rawTargetPoint) ~= "Vector3" then
			return
		end
		local targetPoint = rawTargetPoint :: Vector3
		if not isFiniteVector(targetPoint) then
			return
		end

		local gunTool, muzzlePos, muzzleRayOrigin = resolveServerGunAndMuzzle(shooter)
		if not gunTool or not muzzlePos or not muzzleRayOrigin then
			return
		end

		-- Read live Tool attributes per shot so custom weapons & live Studio tweaks apply immediately
		local stats = WeaponConfig.ReadFromTool(gunTool)

		local shooterChar = shooter.Character
		if not shooterChar or isShooterIncapacitated(shooterChar) then
			return
		end
		if stats.TwoHandedLongGun and isLeftArmSevered(shooterChar) then
			return
		end
		local leftArmRatio = readArmRatio(shooterChar, ATTR.LeftArmHealthRatio, LEFT_ARM_NAMES)
		local isPumpOrBolt = stats.WeaponId == "BlockShotgun" or stats.WeaponId == "HeavySniper"
		local pumpSlow = if isPumpOrBolt and leftArmRatio <= 0.35 then LEFT_ARM_TRAUMA_RELOAD_SLOW else 1.0

		local now = os.clock()
		local last = lastFireTime[shooter] or 0
		if (now - last) < (stats.FireRate * pumpSlow * 0.85) then
			return
		end
		lastFireTime[shooter] = now
		-- Server owns the magazine; the client only mirrors these attributes for HUD and local gating
		if gunTool:GetAttribute(ATTR.IsReloading) == true then
			return
		end
		local ammoInMag = readAmmoInMag(gunTool, stats)
		local shooterInfAmmo = shooter:GetAttribute("DevInfiniteAmmo") == true
		if ammoInMag <= 0 and not shooterInfAmmo then
			return
		end

		local ignoreList: { Instance } = { shooterChar }
		RigUtils.AppendPartyCharactersToIgnore(shooterChar, ignoreList)
		local severedDebris = Workspace:FindFirstChild("SeveredLimbDebris")
		if severedDebris then
			table.insert(ignoreList, severedDebris)
		end

		local shooterHead = if shooterChar then shooterChar:FindFirstChild("Head") else nil
		local shooterPos = if shooterHead and shooterHead:IsA("BasePart") then shooterHead.Position else muzzlePos

		-- Cast along the validated crosshair ray so 3rd-person shoulder offset never causes crosshair-to-bullet parallax misses
		local rayOrigin = muzzleRayOrigin
		local baseDir: Vector3
		local hasValidCamOrigin = typeof(rawCamOrigin) == "Vector3"
			and isFiniteVector(rawCamOrigin :: Vector3)
			and ((rawCamOrigin :: Vector3) - shooterPos).Magnitude <= 26.0
		if hasValidCamOrigin and muzzleRayOrigin == muzzlePos then
			local camOrigin = rawCamOrigin :: Vector3
			local camToTarget = targetPoint - camOrigin
			if camToTarget.Magnitude > 0.25 and camToTarget.Magnitude <= stats.MaxRange + 150.0 then
				rayOrigin = camOrigin + camToTarget.Unit * 0.35
				baseDir = camToTarget.Unit
			elseif typeof(rawCamDir) == "Vector3" and isFiniteVector(rawCamDir :: Vector3) and (rawCamDir :: Vector3).Magnitude > 1e-4 then
				local unitDir = (rawCamDir :: Vector3).Unit
				rayOrigin = camOrigin + unitDir * 0.35
				baseDir = unitDir
			else
				return
			end
		else
			local toTarget = targetPoint - muzzleRayOrigin
			if toTarget.Magnitude > 0.25 and toTarget.Magnitude <= stats.MaxRange + 150.0 then
				baseDir = toTarget.Unit
			elseif typeof(rawCamDir) == "Vector3" and isFiniteVector(rawCamDir :: Vector3) and (rawCamDir :: Vector3).Magnitude > 1e-4 then
				baseDir = (rawCamDir :: Vector3).Unit
			else
				return
			end
		end

		-- Consume the round only once the shot is validated so malformed requests never eat ammo
		if shooterInfAmmo then
			if ammoInMag ~= stats.MagSize then
				gunTool:SetAttribute(ATTR.AmmoInMag, stats.MagSize)
			end
		else
			gunTool:SetAttribute(ATTR.AmmoInMag, ammoInMag - 1)
		end
		notifyGunshotNoise(shooter, muzzlePos, stats.NoiseRadiusStuds, stats.WeaponId)

		-- Focus settling, movement bloom, 15-limb arm trauma, and low-stamina (< 30) hand tremor spread
		local shooterRoot = shooterChar:FindFirstChild("HumanoidRootPart")
		local horizSpeed = if shooterRoot and shooterRoot:IsA("BasePart")
			then Vector3.new(shooterRoot.AssemblyLinearVelocity.X, 0.0, shooterRoot.AssemblyLinearVelocity.Z).Magnitude
			else 0.0
		if horizSpeed > WALK_SETTLED_SPEED_MAX then
			lastFastMoveAt[shooter] = now
		end
		local settleSec = math.max(0.08, stats.FocusSettleSec)
		local sinceFast = now - (lastFastMoveAt[shooter] or -10.0)
		local moveRamp = if horizSpeed > WALK_SETTLED_SPEED_MAX
			then math.clamp((horizSpeed - WALK_SETTLED_SPEED_MAX) / 8.5, 0.25, 1.25)
			elseif sinceFast < settleSec then (1.0 - sinceFast / settleSec) * 0.85
			else 0.0
		local rightArmRatio = readArmRatio(shooterChar, ATTR.RightArmHealthRatio, RIGHT_ARM_NAMES)
		local rightTraumaDeg = if rightArmRatio < 0.65 then ((0.65 - rightArmRatio) / 0.65) * 2.2 else 0.0
		local leftTraumaDeg = if stats.TwoHandedLongGun and leftArmRatio < 0.50 then ((0.50 - leftArmRatio) / 0.50) * 1.6 else 0.0
		local rawStam = shooterChar:GetAttribute(ATTR.DuelStamina)
		local stamTremorDeg = if typeof(rawStam) == "number" and rawStam < 30.0
			then ((30.0 - math.max(0.0, rawStam)) / 30.0) * 1.8
			else 0.0
		local dynamicPenaltySpread = stats.MoveSpreadAddDeg * moveRamp + rightTraumaDeg + leftTraumaDeg + stamTremorDeg

		local pelletCount = stats.PelletCount
		local aggregatedHits: { [Model]: CharacterHitAggregate } = {}
		local grazedByCharacter: { [Model]: { Grazed: boolean, Mult: number } } = {}
		local charPelletCounts: { [Model]: number } = {}
		local bestCharIdx: { [Model]: number } = {}
		local bestCharPrio: { [Model]: number } = {}
		local surfacePelletCount = 0
		local bestSurfIdx = 0
		local anyTargetHit = false
		local pendingVisuals: { PendingVisualEntry } = {}
		local severedThisShot: { [Model]: boolean } = {}
		local damageAllowed: { [Model]: boolean } = {}
		local dyingBeforeShot: { [Model]: boolean } = {}
		local damageByCharacter: { [Model]: number } = {}

		for pelletIdx = 1, pelletCount do
			-- Settled & healthy single-shot guns stay dead-on accurate; moving, wounded, or exhausted shots bloom naturally
			local basePelletSpread = if pelletCount == 1 and not stats.IsAutomatic then 0.0 else stats.SpreadDeg
			local spread = basePelletSpread + dynamicPenaltySpread
			local pelletDir = if spread <= 0.04 and pelletIdx == 1
				then baseDir
				else applyConeSpread(baseDir, spread)

			local result, targetKind, hitModel, hitPartInst, hitLimb = RigUtils.RaycastCombatTarget(rayOrigin, pelletDir * stats.MaxRange, ignoreList)
			local hitPoint = if result then result.Position else (rayOrigin + pelletDir * stats.MaxRange)
			local hitNormal = if result then result.Normal else Vector3.new(0, 1, 0)

			-- Lag-compensated moving-target fallback for accurate single-shot rays (anti-wallbang & drift guarded)
			if
				targetKind == nil
				and pelletIdx == 1
				and pelletCount == 1
				and spread <= 1.25
				and typeof(rawHintHitPart) == "Instance"
				and rawHintHitPart:IsA("BasePart")
				and rawHintHitPart:IsDescendantOf(Workspace)
			then
				local hintPart = rawHintHitPart :: BasePart
				local hintModel = hintPart:FindFirstAncestorWhichIsA("Model")
				if
					hintModel
					and hintModel ~= shooterChar
					and hintPart:GetAttribute("MonsterComponentBroken") ~= true
					and hintPart.Transparency < 0.95
				then
					local hintDist = (targetPoint - rayOrigin).Magnitude
					local driftDist = (hintPart.Position - targetPoint).Magnitude
					if hintDist <= (stats.MaxRange + 4.0) and driftDist <= 14.0 then
						local losExcludes = table.clone(ignoreList)
						table.insert(losExcludes, hintModel)
						local losParams = RaycastParams.new()
						losParams.FilterType = Enum.RaycastFilterType.Exclude
						losParams.FilterDescendantsInstances = losExcludes
						losParams.IgnoreWater = true
						local losBlock = Workspace:Raycast(rayOrigin, targetPoint - rayOrigin, losParams)
						local blockedBySolidWall = losBlock ~= nil
							and (losBlock.Instance == Workspace.Terrain or (losBlock.Instance.CanCollide and losBlock.Instance.Transparency < 0.8))

						if not blockedBySolidWall then
							if hintModel:GetAttribute("IsMonster") == true then
								targetKind = "Monster"
								hitModel = hintModel
								hitPartInst = hintPart
								hitPoint = targetPoint
							else
								local hintHum = hintModel:FindFirstChildOfClass("Humanoid")
								if hintHum and hintHum.Health > 0 then
									local mappedLimb: LimbTypes.LimbName? = if LimbConfig.IsValidLimbName(hintPart.Name)
										then (hintPart.Name :: LimbTypes.LimbName)
										elseif hintPart.Name == "HumanoidRootPart" then ("UpperTorso" :: LimbTypes.LimbName)
										else nil
									if mappedLimb then
										targetKind = "Humanoid"
										hitModel = hintModel
										hitPartInst = hintPart
										hitLimb = mappedLimb
										hitPoint = targetPoint
									end
								end
							end
						end
					end
				end
			end

			local shotDistance = (hitPoint - rayOrigin).Magnitude

			if targetKind == "Monster" and hitModel and hitPartInst then
				anyTargetHit = true
				local upgRaw = gunTool:GetAttribute("WeaponUpgradeTier")
				local upgTier = if typeof(upgRaw) == "number" then math.floor(upgRaw) else 0
				local upgDef = if upgTier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTier) else nil
				local dmgMult = if upgDef then upgDef.DamageMult else 1.0
				local tearMult = if upgDef then upgDef.TearMult else 1.0
				local pierceBonus = if upgDef then upgDef.ArmorPierceBonus else 0
				local evaluated = WeaponConfig.EvaluateShot(stats, "Torso", shotDistance)
				local perPelletTear = (stats.TearPower * tearMult) / math.max(1, pelletCount)
				LimbHealthService.MarkPlayerCombatTagged(shooter)
				MonsterComponentService.ApplyHit(
					shooter,
					hitModel,
					hitPartInst,
					evaluated.LimbDamage * dmgMult,
					perPelletTear,
					stats.ArmorPierce + pierceBonus,
					stats.WeakpointMult,
					hitPoint,
					hitNormal,
					stats.WeaponId
				)
				table.insert(pendingVisuals, {
					HitPoint = hitPoint,
					HitNormal = hitNormal,
					HitCharacter = nil,
					HitMatName = "Monster",
					IsHeadHit = false,
					IsFirstPellet = pelletIdx == 1,
					HitLimb = nil,
					ShotDistance = shotDistance,
					AudioPrio = 0,
				})
				continue
			end

			local hitCharacter = if targetKind == "Humanoid" then hitModel else nil

			-- Zone/party law gate evaluated once per victim per trigger pull (shotgun pellets share the verdict)
			local blocked = false
			if hitCharacter then
				local allowed = damageAllowed[hitCharacter]
				if allowed == nil then
					allowed = canDamageCharacter(shooterChar, hitCharacter)
					damageAllowed[hitCharacter] = allowed
					if allowed then
						dyingBeforeShot[hitCharacter] = isCharacterDying(hitCharacter)
						-- Record before damage so a death observer firing later still sees who caused it
						LimbHealthService.RecordAttacker(hitCharacter, shooter)
					end
				end
				blocked = not allowed
			end

			if hitCharacter and hitLimb and not blocked then
				charPelletCounts[hitCharacter] = (charPelletCounts[hitCharacter] or 0) + 1
				local grazeInfo = grazedByCharacter[hitCharacter]
				if grazeInfo == nil then
					local grazed = false
					local gMult = 1.0
					if stats.AmmoType == "Light" and combatHooks.TryGrazeBulletOnGuard then
						local okG, resG, resM = pcall(combatHooks.TryGrazeBulletOnGuard, hitCharacter, shooterPos, stats.AmmoType)
						if okG and resG == true and typeof(resM) == "number" then
							grazed = true
							gMult = math.clamp(resM, 0.10, 1.0)
						end
					end
					grazeInfo = { Grazed = grazed, Mult = gMult }
					grazedByCharacter[hitCharacter] = grazeInfo
				end

				local limbDef = LimbConfig.GetDefinition(hitLimb)
				local region = if limbDef then limbDef.Region else "Torso"
				local evaluated = WeaponConfig.EvaluateShot(stats, region, shotDistance)
				local weakMult = (if region == "Head" and not grazeInfo.Grazed then MasteryService.GetBonuses(shooter).WeakpointDamageMult else 1.0)
					* grazeInfo.Mult

				LimbHealthService.ApplyLimbDamage(hitCharacter, hitLimb, evaluated.LimbDamage * weakMult)
				damageByCharacter[hitCharacter] = (damageByCharacter[hitCharacter] or 0) + evaluated.LimbDamage * weakMult

				local limbPartInst = hitCharacter:FindFirstChild(hitLimb)
				local hitPart = if limbPartInst and limbPartInst:IsA("BasePart") then limbPartInst else nil
				local localOffset = if hitPart then hitPart.CFrame:PointToObjectSpace(hitPoint) else Vector3.zero
				local localNormal = if hitPart then hitPart.CFrame:VectorToObjectSpace(hitNormal) else Vector3.new(0, 0, -1)

				local upgRawH = gunTool:GetAttribute("WeaponUpgradeTier")
				local upgTierH = if typeof(upgRawH) == "number" then math.floor(upgRawH) else 0
				local upgDefH = if upgTierH > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTierH) else nil
				local dmgMultH = if upgDefH then upgDefH.DamageMult else 1.0

				LimbHealthService.ApplyBulletWound(
					hitCharacter,
					hitLimb,
					localOffset,
					localNormal,
					evaluated.VitalityDamage * weakMult * dmgMultH,
					evaluated.BleedRate * grazeInfo.Mult
				)

				-- Check point-blank dismemberment (cap to 1 severed limb chain per character per shotgun blast so 1 shot never blows off both legs)
				local severedNow = false
				if
					stats.CanDismember
					and not grazeInfo.Grazed
					and not severedThisShot[hitCharacter]
					and shotDistance <= stats.DismemberRangeStuds
					and hitLimb ~= "UpperTorso"
					and hitLimb ~= "LowerTorso"
				then
					local remainingHp = LimbHealthService.GetLimbHealth(hitCharacter, hitLimb)
					local pointBlankOverride = stats.WeaponId == "BlockShotgun" and shotDistance <= 10.5
					if pointBlankOverride or (not stats.DismemberRequiresZeroHp) or remainingHp <= 0 then
						severedNow = LimbHealthService.SeverLimb(hitCharacter, hitLimb, pelletDir, stats.DismemberThrowSpeed)
						if severedNow then
							severedThisShot[hitCharacter] = true
						end
					end
				end

				-- Keep strongest / highest-priority hit per character so multi-pellet blasts trigger 1 crisp physics kick
				local prev = aggregatedHits[hitCharacter]
				local isHead = hitLimb == "Head" and not grazeInfo.Grazed
				local isTorso = hitLimb == "UpperTorso" or hitLimb == "LowerTorso"
				if
					not prev
					or (isHead and not prev.IsHeadshot)
					or (severedNow and not prev.Severed and not prev.IsHeadshot)
					or (isTorso and not prev.IsTorso and not prev.IsHeadshot and not prev.Severed)
				then
					aggregatedHits[hitCharacter] = {
						Limb = hitLimb,
						Dir = pelletDir,
						HitPoint = hitPoint,
						Impact = evaluated.Impact,
						IsHeadshot = isHead,
						IsTorso = isTorso,
						Severed = severedNow,
						ShotDistance = shotDistance,
						GrazedGuard = grazeInfo.Grazed,
					}
				end
			end

			-- Blocked hits still draw a tracer; guard-grazed hits emit a crisp metal blade spark
			local hitMatName = if result then result.Material.Name else "Air"
			local validHitChar = if blocked then nil else hitCharacter
			if validHitChar and grazedByCharacter[validHitChar] and grazedByCharacter[validHitChar].Grazed then
				hitMatName = "Metal"
			end
			local validHitLimb = if validHitChar then hitLimb else nil
			local isHeadHit = (validHitChar ~= nil) and (validHitLimb == "Head")
			if validHitChar == nil and hitMatName ~= "Air" then
				surfacePelletCount += 1
			end

			local audioPrio = 0
			if validHitChar ~= nil then
				if isHeadHit then
					audioPrio = 4
				elseif validHitLimb == "UpperTorso" or validHitLimb == "LowerTorso" then
					audioPrio = 3
				else
					audioPrio = 2
				end
			elseif hitMatName ~= "Air" then
				audioPrio = 1
			end

			table.insert(pendingVisuals, {
				HitPoint = hitPoint,
				HitNormal = hitNormal,
				HitCharacter = validHitChar,
				HitMatName = hitMatName,
				IsHeadHit = isHeadHit,
				IsFirstPellet = pelletIdx == 1,
				HitLimb = validHitLimb,
				ShotDistance = shotDistance,
				AudioPrio = audioPrio,
			})
			local visIdx = #pendingVisuals
			if validHitChar ~= nil then
				anyTargetHit = true
				if audioPrio > (bestCharPrio[validHitChar] or 0) then
					bestCharPrio[validHitChar] = audioPrio
					bestCharIdx[validHitChar] = visIdx
				end
			elseif audioPrio > 0 and bestSurfIdx == 0 then
				bestSurfIdx = visIdx
			end
		end

		for idx, vis in pendingVisuals do
			local pelletHits = if vis.HitCharacter
				then (charPelletCounts[vis.HitCharacter] or 1)
				else math.max(surfacePelletCount, 1)
			local isPrimaryImpact = if vis.HitCharacter ~= nil
				then (idx == bestCharIdx[vis.HitCharacter])
				else (not anyTargetHit and vis.AudioPrio > 0 and idx == bestSurfIdx)
			remotes.PistolVisual:FireAllClients(
				muzzlePos,
				vis.HitPoint,
				vis.HitNormal,
				vis.HitCharacter,
				stats.WeaponId,
				vis.HitMatName,
				vis.IsHeadHit,
				shooter,
				vis.IsFirstPellet,
				vis.HitLimb,
				pelletHits,
				vis.ShotDistance,
				isPrimaryImpact
			)
		end

		for hitCharacter, totalDamage in damageByCharacter do
			local isLethal = not dyingBeforeShot[hitCharacter] and isCharacterDying(hitCharacter)
			notifyAttackLanded(shooter, hitCharacter, totalDamage, isLethal)
		end

		for hitCharacter, agg in aggregatedHits do
			local headZeroOrClose = agg.ShotDistance <= stats.HeadshotRagdollMaxStuds
				or LimbHealthService.GetLimbHealth(hitCharacter, "Head") <= 0
			if hitCharacter:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
				RagdollRigSetup.SetCharacterMode(hitCharacter, "FullRagdoll")
			elseif agg.IsHeadshot and agg.Impact.HeadshotInstantRagdoll and headZeroOrClose and not agg.GrazedGuard then
				RagdollRigSetup.SetCharacterMode(hitCharacter, "FullRagdoll")
			elseif agg.Severed and LimbConfig.LegNameSet[agg.Limb] then
				-- Leg severing triggers collapse -> auto-recover straight into Crawl via ActiveRagdollController
			elseif
				hitCharacter:GetAttribute("IsInjuryNPC") == true
				and hitCharacter:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll"
				and hitCharacter:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
				and not LimbHealthService.IsDowned(hitCharacter)
			then
				-- Shot NPCs pause and stumble in place (~1.15s) clutching their wound before limping away slower
				local painDur = 1.15
				hitCharacter:SetAttribute(ATTR.PainStumbleUntil, Workspace:GetServerTimeNow() + painDur)
				RagdollRigSetup.SetCharacterMode(hitCharacter, "Stumble")
				local nextSeq = (painStumbleSeqByChar[hitCharacter] or 0) + 1
				painStumbleSeqByChar[hitCharacter] = nextSeq
				task.delay(painDur, function()
					if painStumbleSeqByChar[hitCharacter] ~= nextSeq or not hitCharacter:IsDescendantOf(Workspace) then
						return
					end
					if hitCharacter:GetAttribute("ActiveRagdollMode") ~= "Stumble" then
						return
					end
					if
						hitCharacter:GetAttribute(LimbConfig.IsDeadAttribute) == true
						or hitCharacter:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
						or LimbHealthService.IsDowned(hitCharacter)
						or LimbHealthService.GetVitality(hitCharacter) <= (LimbConfig.MaxVitality * LimbConfig.LowHpStumbleThresholdRatio)
					then
						return
					end
					RagdollRigSetup.SetCharacterMode(hitCharacter, "ActiveWalk")
				end)
			end

			HitReactionController.TriggerForCharacter(hitCharacter, agg.Limb, agg.Dir, agg.HitPoint, shooterPos, agg.Impact)
			remotes.BulletHit:FireAllClients(
				hitCharacter,
				agg.Limb,
				agg.Dir,
				agg.HitPoint,
				shooterPos,
				agg.Impact,
				stats.WeaponId,
				charPelletCounts[hitCharacter] or 1
			)
		end
	end)
end

return PistolService
```

### `src/server/PistolService/WeaponBuilder.luau` (409 lines)

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local SurvivalServer = script.Parent.Parent:WaitForChild("survival")
local CloudModelLoader = require(SurvivalServer:WaitForChild("CloudModelLoader"))

type WeaponStats = WeaponConfig.WeaponStats
local ATTR = SurvivalTypes.Attributes
local DEFAULT_LOADOUT: { string } = table.freeze({ "BlockPistol" })
local PRELOAD_FIREARMS: { string } = table.freeze({ "BlockPistol", "BlockShotgun", "BlockSMG", "FrontierRifle", "HeavySniper" })

local WeaponBuilder = {}

local function readAmmoInMag(tool: Tool, stats: WeaponStats): number
	local raw = tool:GetAttribute(ATTR.AmmoInMag)
	if typeof(raw) == "number" and raw == raw then
		return math.clamp(math.floor(raw), 0, stats.MagazineSize)
	end
	return stats.MagazineSize
end

local function weld(parent: BasePart, child: BasePart): WeldConstraint
	local w = Instance.new("WeldConstraint")
	w.Part0 = parent
	w.Part1 = child
	w.Parent = child
	return w
end

local function makePart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	cf: CFrame
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CFrame = cf
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Anchored = false
	p.Massless = true
	return p
end

type CustomFirearmSpec = {
	TargetLengthStuds: number,
	MeshOffsetFromHandle: Vector3,
	MuzzleFromHandle: Vector3,
}

local CUSTOM_FIREARM_SPECS: { [string]: CustomFirearmSpec } = table.freeze({
	BlockPistol = table.freeze({
		TargetLengthStuds = 1.822,
		MeshOffsetFromHandle = Vector3.new(0.0, 0.105, -0.5288),
		MuzzleFromHandle = Vector3.new(0.0, 0.58, -1.44),
	}),
	BlockShotgun = table.freeze({
		TargetLengthStuds = 3.570,
		MeshOffsetFromHandle = Vector3.new(0.043, 0.22, -1.0275),
		MuzzleFromHandle = Vector3.new(0.0, 0.59, -3.44),
	}),
	BlockSMG = table.freeze({
		TargetLengthStuds = 2.940,
		MeshOffsetFromHandle = Vector3.new(0.0575, 0.0156, -0.56),
		MuzzleFromHandle = Vector3.new(0.0, 0.54, -2.04),
	}),
	FrontierRifle = table.freeze({
		TargetLengthStuds = 3.845,
		MeshOffsetFromHandle = Vector3.new(0.066, 0.165, -0.8375),
		MuzzleFromHandle = Vector3.new(0.0, 0.48, -2.74),
	}),
	HeavySniper = table.freeze({
		TargetLengthStuds = 4.320,
		MeshOffsetFromHandle = Vector3.new(0.1027, 0.335, -1.2225),
		MuzzleFromHandle = Vector3.new(0.0, 0.53, -3.56),
	}),
})

local function tryAttachCustomFirearmMesh(tool: Tool, handle: BasePart, weaponId: string): boolean
	local spec = CUSTOM_FIREARM_SPECS[weaponId]
	if not spec then
		return false
	end

	local template = CloudModelLoader.FindTemplate(weaponId, "WeaponModels")
	if not template then
		return false
	end

	local cloned = template:Clone()
	local rawParts: { BasePart } = {}
	if cloned:IsA("BasePart") then
		table.insert(rawParts, cloned)
	else
		for _, desc in cloned:GetDescendants() do
			if desc:IsA("BasePart") then
				table.insert(rawParts, desc)
			elseif desc:IsA("JointInstance") or desc:IsA("WeldConstraint") or desc:IsA("BaseScript") then
				desc:Destroy()
			end
		end
	end

	if #rawParts == 0 then
		cloned:Destroy()
		return false
	end

	local flipForward = CFrame.Angles(0, math.pi, 0)

	local uniformScale = 1.0
	if #rawParts == 1 then
		local meshPart = rawParts[1]
		local rawLen = math.max(meshPart.Size.Z, 0.01)
		local scale = if math.abs(rawLen - spec.TargetLengthStuds) > 0.10 then (spec.TargetLengthStuds / rawLen) else 1.0
		uniformScale = scale
		meshPart.Name = weaponId .. "Mesh"
		meshPart.Size = meshPart.Size * scale
		meshPart.CFrame = handle.CFrame * CFrame.new(spec.MeshOffsetFromHandle * scale) * flipForward
		meshPart.CanCollide = false
		meshPart.CanQuery = false
		meshPart.CanTouch = false
		meshPart.Massless = true
		meshPart.CastShadow = true
		meshPart.Anchored = false
		CloudModelLoader.ApplyPbrToPart(meshPart, weaponId, Enum.Material.Metal)
		meshPart.Parent = tool
		weld(handle, meshPart)
	else
		local pivotOrigin = rawParts[1].Position
		for idx, part in rawParts do
			local relPos = part.Position - pivotOrigin
			local rotOnly = part.CFrame.Rotation
			part.Name = string.format("%sPart_%d", weaponId, idx)
			part.CFrame = handle.CFrame * CFrame.new(spec.MeshOffsetFromHandle) * flipForward * CFrame.new(relPos) * rotOnly
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			part.CastShadow = true
			part.Anchored = false
			CloudModelLoader.ApplyPbrToPart(part, weaponId, Enum.Material.Metal)
			part.Parent = tool
			weld(handle, part)
		end
	end

	if cloned ~= rawParts[1] then
		cloned:Destroy()
	end

	handle.Transparency = 1.0
	local muzzleAttachment = Instance.new("Attachment")
	muzzleAttachment.Name = "MuzzlePoint"
	muzzleAttachment.Position = spec.MuzzleFromHandle * uniformScale
	muzzleAttachment.Parent = handle
	return true
end

local function buildPistolTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "BlockPistol"
	tool.ToolTip = "Scrap Tactical Pistol (Balanced)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.22, -0.18)

	local handle = makePart("Handle", Vector3.new(0.36, 1.05, 0.34), Color3.fromRGB(48, 52, 60), Enum.Material.Fabric, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "BlockPistol") then
		local frame = makePart("Frame", Vector3.new(0.38, 0.38, 1.48), Color3.fromRGB(72, 78, 88), Enum.Material.Metal, CFrame.new(0, 0.56, -0.44))
		frame.Parent = tool
		weld(handle, frame)

		local barrelTip = makePart("BarrelTip", Vector3.new(0.24, 0.24, 0.24), Color3.fromRGB(36, 40, 46), Enum.Material.Metal, CFrame.new(0, 0.56, -1.24))
		barrelTip.Parent = tool
		weld(frame, barrelTip)

		local rearSight = makePart("RearSight", Vector3.new(0.22, 0.10, 0.16), Color3.fromRGB(38, 42, 48), Enum.Material.Metal, CFrame.new(0, 0.78, 0.16))
		rearSight.Parent = tool
		weld(frame, rearSight)

		local guard = makePart("TriggerGuard", Vector3.new(0.12, 0.24, 0.32), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, CFrame.new(0, 0.22, -0.32))
		guard.Parent = tool
		weld(handle, guard)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.14)
		muzzleAttachment.Parent = barrelTip
	end

	WeaponConfig.ApplyAttributesToTool(tool, "BlockPistol")
	return tool
end

local function buildShotgunTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "BlockShotgun"
	tool.ToolTip = "Scrap Breacher Shotgun (High Tear & Point-Blank Dismember)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.22, -0.18)

	local handle = makePart("Handle", Vector3.new(0.38, 1.00, 0.42), Color3.fromRGB(108, 66, 42), Enum.Material.Wood, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "BlockShotgun") then
		local stock = makePart("Stock", Vector3.new(0.38, 0.52, 1.15), Color3.fromRGB(108, 66, 42), Enum.Material.Wood, CFrame.new(0, 0.26, 0.76))
		stock.Parent = tool
		weld(handle, stock)

		local frame = makePart("Frame", Vector3.new(0.42, 0.46, 1.40), Color3.fromRGB(46, 50, 56), Enum.Material.Metal, CFrame.new(0, 0.52, -0.45))
		frame.Parent = tool
		weld(handle, frame)

		local barrel = makePart("Barrel", Vector3.new(0.28, 0.32, 2.05), Color3.fromRGB(34, 38, 44), Enum.Material.Metal, CFrame.new(0, 0.58, -2.10))
		barrel.Parent = tool
		weld(frame, barrel)

		local pump = makePart("PumpForend", Vector3.new(0.42, 0.34, 0.96), Color3.fromRGB(118, 72, 46), Enum.Material.Wood, CFrame.new(0, 0.44, -1.78))
		pump.Parent = tool
		weld(barrel, pump)

		local barrelTip = makePart("BarrelTip", Vector3.new(0.30, 0.30, 0.20), Color3.fromRGB(28, 30, 36), Enum.Material.Metal, CFrame.new(0, 0.58, -3.18))
		barrelTip.Parent = tool
		weld(barrel, barrelTip)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.14)
		muzzleAttachment.Parent = barrelTip
	end

	WeaponConfig.ApplyAttributesToTool(tool, "BlockShotgun")
	return tool
end

local function buildSmgTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "BlockSMG"
	tool.ToolTip = "Scrap Compact SMG (Full-Auto Limb Shred)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.22, -0.18)

	local handle = makePart("Handle", Vector3.new(0.36, 1.00, 0.36), Color3.fromRGB(38, 42, 48), Enum.Material.Fabric, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "BlockSMG") then
		local frame = makePart("Frame", Vector3.new(0.42, 0.50, 1.75), Color3.fromRGB(54, 60, 68), Enum.Material.Metal, CFrame.new(0, 0.56, -0.58))
		frame.Parent = tool
		weld(handle, frame)

		local mag = makePart("Magazine", Vector3.new(0.24, 1.15, 0.32), Color3.fromRGB(30, 34, 40), Enum.Material.Metal, CFrame.new(0, -0.16, -0.82))
		mag.Parent = tool
		weld(frame, mag)

		local foregrip = makePart("Foregrip", Vector3.new(0.26, 0.65, 0.26), Color3.fromRGB(40, 44, 52), Enum.Material.Fabric, CFrame.new(0, 0.10, -1.26))
		foregrip.Parent = tool
		weld(frame, foregrip)

		local barrelTip = makePart("BarrelTip", Vector3.new(0.24, 0.24, 0.55), Color3.fromRGB(28, 32, 38), Enum.Material.Metal, CFrame.new(0, 0.56, -1.68))
		barrelTip.Parent = tool
		weld(frame, barrelTip)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.30)
		muzzleAttachment.Parent = barrelTip
	end

	WeaponConfig.ApplyAttributesToTool(tool, "BlockSMG")
	return tool
end

local function buildFrontierRifleTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "FrontierRifle"
	tool.ToolTip = "Frontier Marksman Rifle (.308)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.20, -0.24)

	local handle = makePart("Handle", Vector3.new(0.34, 1.02, 0.36), Color3.fromRGB(64, 48, 36), Enum.Material.Wood, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "FrontierRifle") then
		local receiver = makePart("Frame", Vector3.new(0.38, 0.44, 2.35), Color3.fromRGB(48, 54, 62), Enum.Material.Metal, CFrame.new(0, 0.56, -0.82))
		receiver.Parent = tool
		weld(handle, receiver)

		local stock = makePart("Stock", Vector3.new(0.34, 0.52, 1.05), Color3.fromRGB(78, 54, 38), Enum.Material.Wood, CFrame.new(0, 0.44, 0.72))
		stock.Parent = tool
		weld(receiver, stock)

		local barrel = makePart("BarrelTip", Vector3.new(0.18, 0.18, 1.65), Color3.fromRGB(32, 36, 42), Enum.Material.Metal, CFrame.new(0, 0.58, -2.68))
		barrel.Parent = tool
		weld(receiver, barrel)

		local scope = makePart("OpticScope", Vector3.new(0.22, 0.22, 0.96), Color3.fromRGB(26, 30, 36), Enum.Material.Metal, CFrame.new(0, 0.90, -0.58))
		scope.Parent = tool
		weld(receiver, scope)

		local mag = makePart("Magazine", Vector3.new(0.24, 0.62, 0.42), Color3.fromRGB(36, 40, 46), Enum.Material.Metal, CFrame.new(0, 0.14, -0.68))
		mag.Parent = tool
		weld(receiver, mag)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.84)
		muzzleAttachment.Parent = barrel
	end

	WeaponConfig.ApplyAttributesToTool(tool, "FrontierRifle")
	return tool
end

local function buildHeavySniperTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "HeavySniper"
	tool.ToolTip = "Apex .50 BMG Anti-Materiel Sniper (6x SHD Scope & High Tear)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.22, -0.18)

	local handle = makePart("Handle", Vector3.new(0.36, 1.02, 0.38), Color3.fromRGB(36, 40, 46), Enum.Material.Metal, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "HeavySniper") then
		local receiver = makePart("Frame", Vector3.new(0.42, 0.46, 2.55), Color3.fromRGB(40, 44, 52), Enum.Material.Metal, CFrame.new(0, 0.52, -0.92))
		receiver.Parent = tool
		weld(handle, receiver)

		local stock = makePart("Stock", Vector3.new(0.34, 0.54, 1.05), Color3.fromRGB(30, 34, 40), Enum.Material.Metal, CFrame.new(0, 0.36, 0.72))
		stock.Parent = tool
		weld(receiver, stock)

		local barrel = makePart("BarrelTip", Vector3.new(0.20, 0.20, 1.85), Color3.fromRGB(64, 70, 78), Enum.Material.Metal, CFrame.new(0, 0.53, -2.85))
		barrel.Parent = tool
		weld(receiver, barrel)

		local scope = makePart("OpticScope", Vector3.new(0.24, 0.24, 1.35), Color3.fromRGB(24, 28, 34), Enum.Material.Metal, CFrame.new(0, 0.92, -0.60))
		scope.Parent = tool
		weld(receiver, scope)

		local mag = makePart("Magazine", Vector3.new(0.26, 0.60, 0.54), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, CFrame.new(0, 0.08, -0.74))
		mag.Parent = tool
		weld(receiver, mag)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.94)
		muzzleAttachment.Parent = barrel
	end

	WeaponConfig.ApplyAttributesToTool(tool, "HeavySniper")
	return tool
end

local function buildWeaponById(weaponId: string): Tool
	if weaponId == "BlockShotgun" then
		return buildShotgunTool()
	elseif weaponId == "BlockSMG" then
		return buildSmgTool()
	elseif weaponId == "FrontierRifle" then
		return buildFrontierRifleTool()
	elseif weaponId == "HeavySniper" then
		return buildHeavySniperTool()
	end
	return buildPistolTool()
end

function WeaponBuilder.buildWeaponTool(weaponId: string): Tool
	return buildWeaponById(weaponId)
end

function WeaponBuilder.giveToPlayer(player: Player)
	if not player.Parent or player:GetAttribute("BackpackManagedLoadout") == true then
		return
	end

	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local char = player.Character

	for _, weaponId in DEFAULT_LOADOUT do
		if backpack:FindFirstChild(weaponId) or (char and char:FindFirstChild(weaponId)) then
			continue
		end
		local tool = buildWeaponById(weaponId)
		tool.Parent = backpack
	end
end


return WeaponBuilder
```

### `src/server/survival/MeleeService/init.luau` (890 lines)

```luau
--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(script.Parent.Parent:WaitForChild("RagdollRigSetup"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))

type LimbName = LimbTypes.LimbName
type CharacterRemoteBundle = CharacterRemotes.RemoteBundle
type BulletImpactPayload = WeaponConfig.BulletImpactPayload
type CombatHooks = SurvivalTypes.CombatHooks
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type MeleeAttackMode = MeleeConfig.MeleeAttackMode
type MeleeWeaponStats = MeleeConfig.MeleeWeaponStats

type MeleeHit = {
	Model: Model,
	Part: BasePart,
	Limb: LimbName?,
	IsMonster: boolean,
	HitPoint: Vector3,
	Score: number,
}

type ComboState = {
	Index: number,
	At: number,
}

local ATTR = SurvivalTypes.Attributes
local MAX_TARGETS_PER_SWING = 3
local SWING_ORIGIN_UP = 0.8
-- Server cooldown is looser than client so normal latency jitter or gap-closer dashes never drop a legit swing
local COOLDOWN_TOLERANCE = 0.72
local CUSTOM_GRIP_LEFT = "SurvivalLeftBladeGrip"
local CUSTOM_GRIP_RIGHT = "SurvivalRightBladeGrip"

local MeleeService = {}

local combatHooks: CombatHooks = {}
local nextSwingAllowedAt: { [Player]: number } = {}
local comboByPlayer: { [Player]: ComboState } = {}
local boundGripChars: { [Model]: boolean } = {}
local started = false

function MeleeService.SetCombatHooks(hooks: CombatHooks)
	combatHooks = hooks
end


local WeaponBuilder = require(script.WeaponBuilder)

function MeleeService.BuildCleaverTool(): Tool
	return WeaponBuilder.buildCleaverTool()
end

function MeleeService.BuildMeleeTool(weaponId: string): Tool
	return WeaponBuilder.buildMeleeTool(weaponId)
end

function MeleeService.GiveToPlayer(player: Player)
	WeaponBuilder.giveToPlayer(player)
end

local function findEquippedBlade(char: Model): Tool?
	for _, child in char:GetChildren() do
		if MeleeConfig.IsMeleeBlade(child) then
			return child :: Tool
		end
	end
	return nil
end

local function isAttackerIncapacitated(char: Model): boolean
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	if char:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return true
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return true
	end
	if
		char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
	then
		return true
	end
	if char:GetAttribute(ATTR.IsCarrying) == true or char:GetAttribute(ATTR.FinisherActive) == true then
		return true
	end
	local medEndsAt = char:GetAttribute(ATTR.MedicalActionEndsAt)
	if typeof(medEndsAt) == "number" and Workspace:GetServerTimeNow() < medEndsAt then
		return true
	end
	if char:GetAttribute(ATTR.CarvingMonster) == true then
		return true
	end
	local downed = LimbHealthService.IsDowned(char)
	if downed then
		return true
	end
	-- Allow fighting left-handed if right arm is broken/severed; only block when both arms are broken/severed
	if char:GetAttribute(ATTR.GuardBroken) == true then
		return true
	end
	return false
end

local function clearCustomBladeGrips(char: Model)
	for _, handName in { "LeftHand", "RightHand" } do
		local hand = char:FindFirstChild(handName)
		if hand then
			local leftW = hand:FindFirstChild(CUSTOM_GRIP_LEFT)
			if leftW then
				leftW:Destroy()
			end
			local rightW = hand:FindFirstChild(CUSTOM_GRIP_RIGHT)
			if rightW then
				rightW:Destroy()
			end
		end
	end
end

-- Rebind ScrapCleaverBlade Handle cleanly to LeftHand or RightHand via WeldConstraint
local function syncBladeHandGrip(char: Model)
	if not char.Parent then
		return
	end
	local blade = findEquippedBlade(char)
	if not blade then
		clearCustomBladeGrips(char)
		return
	end
	local handle = blade:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end

	local wantLeft = char:GetAttribute(ATTR.MeleeHand) == "Left"
	local rightHand = char:FindFirstChild("RightHand")
	local leftHand = char:FindFirstChild("LeftHand")

	if wantLeft then
		if not leftHand or not leftHand:IsA("BasePart") then
			return
		end
		if rightHand then
			local defaultGrip = rightHand:FindFirstChild("RightGrip")
			if defaultGrip then
				defaultGrip:Destroy()
			end
			local customRight = rightHand:FindFirstChild(CUSTOM_GRIP_RIGHT)
			if customRight then
				customRight:Destroy()
			end
		end
		if leftHand:FindFirstChild(CUSTOM_GRIP_LEFT) then
			return
		end

		local leftAtt = leftHand:FindFirstChild("LeftGripAttachment")
		local gripWorldCF = if leftAtt and leftAtt:IsA("Attachment")
			then leftAtt.WorldCFrame
			else (leftHand.CFrame * CFrame.new(0, -leftHand.Size.Y * 0.45, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0))
		handle.CFrame = gripWorldCF * blade.Grip:Inverse()

		local w = Instance.new("WeldConstraint")
		w.Name = CUSTOM_GRIP_LEFT
		w.Part0 = leftHand
		w.Part1 = handle
		w.Parent = leftHand
	else
		local hadLeft = leftHand ~= nil and leftHand:FindFirstChild(CUSTOM_GRIP_LEFT) ~= nil
		if leftHand then
			local customLeft = leftHand:FindFirstChild(CUSTOM_GRIP_LEFT)
			if customLeft then
				customLeft:Destroy()
			end
		end
		if not rightHand or not rightHand:IsA("BasePart") then
			return
		end
		if not hadLeft and (rightHand:FindFirstChild("RightGrip") or rightHand:FindFirstChild(CUSTOM_GRIP_RIGHT)) then
			return
		end
		local rightAtt = rightHand:FindFirstChild("RightGripAttachment")
		local gripWorldCF = if rightAtt and rightAtt:IsA("Attachment")
			then rightAtt.WorldCFrame
			else (rightHand.CFrame * CFrame.new(0, -rightHand.Size.Y * 0.45, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0))
		handle.CFrame = gripWorldCF * blade.Grip:Inverse()

		local w = Instance.new("WeldConstraint")
		w.Name = CUSTOM_GRIP_RIGHT
		w.Part0 = rightHand
		w.Part1 = handle
		w.Parent = rightHand
	end
end

-- Rotate ScrapCleaverBlade 180 deg point-downward (reverse icepick grip) for BladeImpale finisher using pure WeldConstraint
function MeleeService.SetBladeReverseGrip(char: Model, reversed: boolean)
	if not char.Parent then
		return
	end
	local blade = findEquippedBlade(char)
	if not blade then
		return
	end
	local handle = blade:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end

	local wantLeft = char:GetAttribute(ATTR.MeleeHand) == "Left"
	local rightHand = char:FindFirstChild("RightHand")
	local leftHand = char:FindFirstChild("LeftHand")
	local targetHandInst = if wantLeft then leftHand else rightHand
	if not targetHandInst or not targetHandInst:IsA("BasePart") then
		return
	end
	local targetHand = targetHandInst :: BasePart

	clearCustomBladeGrips(char)
	if rightHand then
		local defaultGrip = rightHand:FindFirstChild("RightGrip")
		if defaultGrip then
			defaultGrip:Destroy()
		end
	end

	local attName = if wantLeft then "LeftGripAttachment" else "RightGripAttachment"
	local att = targetHand:FindFirstChild(attName)
	local gripWorldCF = if att and att:IsA("Attachment")
		then att.WorldCFrame
		else (targetHand.CFrame * CFrame.new(0, -targetHand.Size.Y * 0.45, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0))
	local flipCF = if reversed then CFrame.Angles(math.pi, 0, 0) else CFrame.identity
	handle.CFrame = gripWorldCF * flipCF * blade.Grip:Inverse()

	local w = Instance.new("WeldConstraint")
	w.Name = if wantLeft then CUSTOM_GRIP_LEFT else CUSTOM_GRIP_RIGHT
	w.Part0 = targetHand
	w.Part1 = handle
	w.Parent = targetHand
end

local function bindCharacterBladeGrip(char: Model)
	if boundGripChars[char] then
		return
	end
	boundGripChars[char] = true

	char:GetAttributeChangedSignal(ATTR.MeleeHand):Connect(function()
		-- Mid-swap delay aligns physical grip handoff with the cross-chest swap animation midpoint
		task.delay(0.18, syncBladeHandGrip, char)
	end)
	char.ChildAdded:Connect(function(child: Instance)
		if MeleeConfig.IsMeleeBlade(child) then
			task.defer(syncBladeHandGrip, char)
		end
	end)
	char.ChildRemoved:Connect(function(child: Instance)
		if MeleeConfig.IsMeleeBlade(child) then
			clearCustomBladeGrips(char)
		end
	end)
	char.AncestryChanged:Connect(function(_, newParent: Instance?)
		if newParent == nil then
			boundGripChars[char] = nil
		end
	end)
	task.defer(syncBladeHandGrip, char)
end

local function isCharacterDying(char: Model): boolean
	if char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return true
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	return humanoid == nil or humanoid.Health <= 0
end

local function canDamage(attackerChar: Model, victimChar: Model): boolean
	local gate = combatHooks.IsPvpAllowed
	if not gate then
		return true
	end
	local ok, allowed = pcall(gate, attackerChar, victimChar)
	return not ok or allowed == true
end

local function notifyAttackLanded(attacker: Player, victimChar: Model, damage: number, isLethal: boolean)
	local hook = combatHooks.OnAttackLanded
	if not hook then
		return
	end
	local ok, err = pcall(hook, attacker, victimChar, damage, isLethal)
	if not ok then
		warn("[MeleeService] OnAttackLanded hook failed: " .. tostring(err))
	end
end

local function buildExcludeList(attackerChar: Model): { Instance }
	local list: { Instance } = { attackerChar }
	RigUtils.AppendPartyCharactersToIgnore(attackerChar, list)
	local debris = Workspace:FindFirstChild("SeveredLimbDebris")
	if debris then
		table.insert(list, debris)
	end
	return list
end

-- Cone or 360-degree sweep: gather nearby humanoid models, pick each one's closest limb, then confirm no wall blocks it
local function collectHits(
	attackerChar: Model,
	origin: Vector3,
	dir: Vector3,
	stats: MeleeWeaponStats,
	rangeBonus: number,
	isFull360: boolean,
	maxTargets: number
): { MeleeHit }
	local excludes = buildExcludeList(attackerChar)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = excludes

	local effectiveRange = stats.RangeStuds + rangeBonus
	local candidates: { [Model]: boolean } = {}
	local monsterCandidates: { [Model]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInRadius(origin, effectiveRange + 3.0, overlap) do
		local ancestorModel = part:FindFirstAncestorOfClass("Model")
		if ancestorModel and ancestorModel ~= attackerChar and ancestorModel:GetAttribute(ATTR.IsMonster) == true then
			if ancestorModel:GetAttribute(ATTR.MonsterAlive) == true then
				monsterCandidates[ancestorModel] = true
			end
			continue
		end
		if not LimbConfig.IsValidLimbName(part.Name) then
			continue
		end
		local model = part.Parent
		if
			model
			and model:IsA("Model")
			and model ~= attackerChar
			and model:GetAttribute(ATTR.IsMonster) ~= true
			and model:FindFirstChildOfClass("Humanoid")
			and canDamage(attackerChar, model)
		then
			candidates[model] = true
		end
	end

	-- Use horizontal XZ cone + close-quarters point-blank sweep so sloped, stumbling, and downed foes never whiff
	local flatDirVec = Vector3.new(dir.X, 0.0, dir.Z)
	local flatDir = if flatDirVec.Magnitude > 1e-3 then flatDirVec.Unit else dir
	local cosHalf = if isFull360 then -1.1 else math.cos(math.rad(math.max(stats.ConeHalfAngleDeg, 58)))
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excludes
	rayParams.IgnoreWater = true

	local hits: { MeleeHit } = {}
	for model in candidates do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end

		local bestPart: BasePart? = nil
		local bestScore = -math.huge
		for _, def in LimbConfig.LimbList do
			local inst = model:FindFirstChild(def.Name)
			if not inst or not inst:IsA("BasePart") or inst:GetAttribute("LimbSevered") == true then
				continue
			end
			local toPart = inst.Position - origin
			local dist = toPart.Magnitude
			local reach = effectiveRange + math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) * 0.5
			if dist < 1e-3 or dist > reach or math.abs(toPart.Y) > 5.5 then
				continue
			end
			local flatTo = Vector3.new(toPart.X, 0.0, toPart.Z)
			local flatDist = flatTo.Magnitude
			local cosAngle = if flatDist > 1e-3 then (flatTo / flatDist):Dot(flatDir) else 1.0
			local inPointBlank = flatDist <= 3.4 and cosAngle >= -0.15
			if not inPointBlank and cosAngle < cosHalf then
				continue
			end
			local score = (if isFull360 then -dist else (cosAngle - dist * 0.02))
			if score > bestScore then
				bestScore = score
				bestPart = inst
			end
		end

		local part = bestPart
		if not part then
			continue
		end
		local toPart = part.Position - origin
		local result = Workspace:Raycast(origin, toPart, rayParams)
		local hitPoint = part.Position
		if result then
			if result.Instance:IsDescendantOf(model) then
				hitPoint = result.Position
			elseif result.Instance.CanCollide and result.Distance < (toPart.Magnitude - 0.35) then
				local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
				local isOtherCharacter = hitModel ~= nil and hitModel:FindFirstChildOfClass("Humanoid") ~= nil
				if not isOtherCharacter then
					continue
				end
			end
		end
		table.insert(hits, {
			Model = model,
			Part = part,
			Limb = part.Name :: LimbName,
			IsMonster = false,
			HitPoint = hitPoint,
			Score = bestScore,
		})
	end

	-- Also collect monster component/body parts within the melee sweep (preferring aimed & exposed destructible parts)
	for monsterModel in monsterCandidates do
		local coreExposed = monsterModel:GetAttribute(ATTR.MonsterCoreExposed) == true
		local directHitPart: BasePart? = nil
		if not isFull360 then
			local monsterRayParams = RaycastParams.new()
			monsterRayParams.FilterType = Enum.RaycastFilterType.Include
			monsterRayParams.FilterDescendantsInstances = { monsterModel }
			monsterRayParams.IgnoreWater = true
			local directRes = Workspace:Raycast(origin, dir * (effectiveRange + 1.6), monsterRayParams)
			if directRes and directRes.Instance:IsA("BasePart") and directRes.Instance:GetAttribute(ATTR.MonsterComponentBroken) ~= true then
				directHitPart = directRes.Instance
			end
		end

		local bestPart: BasePart? = nil
		local bestScore = -math.huge
		for _, desc in monsterModel:GetDescendants() do
			if not desc:IsA("BasePart") or not desc.CanQuery or desc.Transparency >= 0.95 then
				continue
			end
			if desc:GetAttribute(ATTR.MonsterComponentBroken) == true then
				continue
			end
			local toPart = desc.Position - origin
			local dist = toPart.Magnitude
			local reach = effectiveRange + 1.2 + math.max(desc.Size.X, desc.Size.Y, desc.Size.Z) * 0.5
			if dist < 1e-3 or dist > reach or math.abs(toPart.Y) > 6.5 then
				continue
			end
			local flatTo = Vector3.new(toPart.X, 0.0, toPart.Z)
			local flatDist = flatTo.Magnitude
			local cosAngle = if flatDist > 1e-3 then (flatTo / flatDist):Dot(flatDir) else 1.0
			local inPointBlank = flatDist <= 4.2 and cosAngle >= -0.15
			if not inPointBlank and cosAngle < cosHalf then
				continue
			end
			local compId = desc:GetAttribute(ATTR.MonsterComponentId)
			local compKind = desc:GetAttribute(ATTR.MonsterComponentKind)
			local isGuardedCore = (compKind == "WeakpointCore" or compId == "SpineCore" or compId == "BellyCore") and not coreExposed
			local compBonus = if compId ~= nil and not isGuardedCore then 0.30 else 0.0
			local directBonus = if desc == directHitPart and not isGuardedCore then 0.45 else 0.0
			local aim3d = (toPart / dist):Dot(dir)
			local score = (if isFull360 then -dist else (cosAngle * 0.45 + aim3d * 0.55 - dist * 0.08)) + compBonus + directBonus
			if score > bestScore then
				bestScore = score
				bestPart = desc
			end
		end

		if bestPart then
			table.insert(hits, {
				Model = monsterModel,
				Part = bestPart,
				Limb = nil,
				IsMonster = true,
				HitPoint = bestPart.Position,
				Score = bestScore,
			})
		end
	end

	table.sort(hits, function(a: MeleeHit, b: MeleeHit): boolean
		return a.Score > b.Score
	end)
	while #hits > maxTargets do
		table.remove(hits)
	end
	return hits
end

local function applyHit(
	attacker: Player,
	attackerChar: Model,
	charRemotes: CharacterRemoteBundle,
	hit: MeleeHit,
	origin: Vector3,
	dir: Vector3,
	stats: MeleeWeaponStats,
	comboMult: number,
	knockbackMult: number,
	isHeavy: boolean,
	isWhirlwind: boolean
)
	local model = hit.Model
	local limb = hit.Limb
	if not limb then
		return
	end
	local wasDying = isCharacterDying(model)
	LimbHealthService.RecordAttacker(model, attacker)

	local hitDir = dir
	if isWhirlwind then
		local radial = hit.HitPoint - origin
		local flatRadial = Vector3.new(radial.X, 0.0, radial.Z)
		if flatRadial.Magnitude > 1e-3 then
			hitDir = flatRadial.Unit
		end
	end

	local meleeTool = attackerChar:FindFirstChildOfClass("Tool")
	local upgRaw = if meleeTool then meleeTool:GetAttribute("WeaponUpgradeTier") else nil
	local upgTier = if typeof(upgRaw) == "number" then math.floor(upgRaw) else 0
	local upgDef = if upgTier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTier) else nil
	local upgDmgMult = if upgDef then upgDef.DamageMult else 1.0

	local weakpointMult = if limb == "Head" then stats.WeakpointBonusMult else 1.0
	local limbDamage = stats.LimbDamage * comboMult * weakpointMult * upgDmgMult
	local vitalityDamage = stats.VitalityDamage * comboMult * weakpointMult * upgDmgMult
	LimbHealthService.ApplyLimbDamage(model, limb, limbDamage)

	local localOffset = hit.Part.CFrame:PointToObjectSpace(hit.HitPoint)
	local localNormal = hit.Part.CFrame:VectorToObjectSpace(-hitDir)
	LimbHealthService.ApplyBulletWound(model, limb, localOffset, localNormal, vitalityDamage, stats.BleedRate * comboMult, true)

	if model:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		RagdollRigSetup.SetCharacterMode(model, "FullRagdoll")
	end

	-- Heavy slams and 360 whirlwinds add a crisp hitPart.Mass shove
	if isHeavy and hit.Part.Parent then
		local shoveDir = (Vector3.new(hitDir.X, 0.0, hitDir.Z) + Vector3.new(0.0, 0.28, 0.0)).Unit
		hit.Part:ApplyImpulse(shoveDir * (hit.Part.Mass * 26.0))
	end

	-- Reuse the hit-reaction pipeline for blood, impact flinch, and camera punch while preserving ActiveWalk control
	local impact: BulletImpactPayload = {
		ImpactScale = 5.0 * comboMult * knockbackMult,
		RagdollImpactScale = 12.0 * comboMult * knockbackMult,
		StepSpeed = stats.KnockbackSpeed * knockbackMult,
		StepDuration = if isHeavy then 0.20 else 0.12,
		HeadshotThrowPower = 0.0,
		HeadshotInstantRagdoll = false,
		DistanceMultiplier = 1.0,
		PreserveActiveWalk = true,
	}
	HitReactionController.TriggerForCharacter(model, limb, hitDir, hit.HitPoint, origin, impact)
	charRemotes.BulletHit:FireAllClients(model, limb, hitDir, hit.HitPoint, origin, impact, "MeleeBlade", 1)

	if (hit.HitPoint - origin).Magnitude <= DuelConfig.BulletGraze.CqbStuffRangeStuds and combatHooks.OnCloseMeleeHitShooter then
		pcall(combatHooks.OnCloseMeleeHitShooter, model, origin)
	end
	notifyAttackLanded(attacker, model, limbDamage, not wasDying and isCharacterDying(model))
end

-- Alert blade-armed humans (both PvP Players and PvE Bandit Duelists) deflect unlocked Free-Flow strikes from the front/sides
local function isAlertBladeDefender(targetModel: Model, attackerRoot: BasePart): boolean
	if not findEquippedBlade(targetModel) then
		return false
	end
	local hum = targetModel:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	if targetModel:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return false
	end
	local ragMode = targetModel:GetAttribute("ActiveRagdollMode")
	if ragMode == "FullRagdoll" or ragMode == "Stumble" then
		return false
	end
	if
		targetModel:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or targetModel:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or LimbHealthService.IsDowned(targetModel)
	then
		return false
	end
	if
		targetModel:GetAttribute(ATTR.GuardBroken) == true
		or targetModel:GetAttribute(ATTR.IsCarrying) == true
		or targetModel:GetAttribute(ATTR.FinisherActive) == true
		or targetModel:GetAttribute(ATTR.BeingCarriedBy) ~= nil
		or targetModel:GetAttribute(ATTR.BeingTreatedBy) ~= nil
	then
		return false
	end
	local nowServer = Workspace:GetServerTimeNow()
	local exhUntil = targetModel:GetAttribute(ATTR.DuelExhaustUntil)
	if typeof(exhUntil) == "number" and exhUntil > nowServer then
		return false
	end
	local painUntil = targetModel:GetAttribute(ATTR.PainStumbleUntil)
	if typeof(painUntil) == "number" and painUntil > nowServer then
		return false
	end

	local targetRoot = targetModel:FindFirstChild("HumanoidRootPart")
	if not targetRoot or not targetRoot:IsA("BasePart") then
		return false
	end
	local toAttacker = attackerRoot.Position - targetRoot.Position
	local flatToAttacker = Vector3.new(toAttacker.X, 0.0, toAttacker.Z)
	local targetLook = targetRoot.CFrame.LookVector
	local flatTargetLook = Vector3.new(targetLook.X, 0.0, targetLook.Z)
	if flatToAttacker.Magnitude <= 1e-3 or flatTargetLook.Magnitude <= 1e-3 then
		return true
	end
	-- Attacks from behind or deep rear flank (<= FreeFlowDeflectFacingDot) count as clean Backstabs and bypass deflect
	return flatToAttacker.Unit:Dot(flatTargetLook.Unit) > DuelConfig.Damage.FreeFlowDeflectFacingDot
end

local function applyDeflectedHit(
	attacker: Player,
	attackerChar: Model,
	survivalRemotes: SurvivalRemoteBundle,
	hit: MeleeHit,
	dir: Vector3,
	stats: MeleeWeaponStats,
	comboMult: number
)
	local model = hit.Model
	local limb = hit.Limb
	if not limb then
		return
	end
	local wasDying = isCharacterDying(model)
	LimbHealthService.RecordAttacker(model, attacker)

	local deflectMult = DuelConfig.Damage.FreeFlowDeflectDamageMult
	local limbDamage = stats.LimbDamage * comboMult * deflectMult
	local vitalityDamage = stats.VitalityDamage * comboMult * deflectMult
	LimbHealthService.ApplyLimbDamage(model, limb, limbDamage)

	local localOffset = hit.Part.CFrame:PointToObjectSpace(hit.HitPoint)
	local localNormal = hit.Part.CFrame:VectorToObjectSpace(-dir)
	-- Zero bleed and zero heavy shove on deflected glancing hits (still bypasses bullet arm/leg floor)
	LimbHealthService.ApplyBulletWound(model, limb, localOffset, localNormal, vitalityDamage, 0.0, true)

	notifyAttackLanded(attacker, model, limbDamage, not wasDying and isCharacterDying(model))
	survivalRemotes.DuelEvent:FireAllClients("FreeFlowDeflect", model, attackerChar, hit.HitPoint)
end

local function parseAttackMode(rawMode: unknown): MeleeAttackMode
	if rawMode == "HeavySlam" or rawMode == "HeavyWhirlwind" then
		return rawMode :: MeleeAttackMode
	end
	return "Quick"
end

local function handleSwing(
	player: Player,
	charRemotes: CharacterRemoteBundle,
	survivalRemotes: SurvivalRemoteBundle,
	rawDir: unknown,
	rawAttackMode: unknown
)
	local char = player.Character
	if not char then
		return
	end
	local blade = findEquippedBlade(char)
	if not blade or isAttackerIncapacitated(char) then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local stats = MeleeConfig.ReadFromTool(blade)
	local ffCfg = MeleeConfig.FreeFlow
	local attackMode = parseAttackMode(rawAttackMode)
	local isHeavy = attackMode ~= "Quick"
	local isWhirlwind = attackMode == "HeavyWhirlwind"

	local now = os.clock()
	if now < (nextSwingAllowedAt[player] or 0.0) then
		return
	end
	local baseCooldown = MeleeConfig.GetEffectiveCooldown(stats)
	local cooldown = if isHeavy then baseCooldown * ffCfg.HeavyCooldownMult else baseCooldown
	-- Perfect Dodge counter-window grants 25% faster melee follow-up cadence
	local pdAttr = char:GetAttribute(ATTR.PerfectDodgeUntil)
	if typeof(pdAttr) == "number" and Workspace:GetServerTimeNow() < pdAttr then
		cooldown *= 0.75
	end
	nextSwingAllowedAt[player] = now + cooldown * COOLDOWN_TOLERANCE

	local comboIndex: number
	local comboMult: number
	if attackMode == "HeavyWhirlwind" then
		comboIndex = 7
		comboMult = ffCfg.HeavyWhirlwindDamageMult
		comboByPlayer[player] = nil
	elseif attackMode == "HeavySlam" then
		comboIndex = 6
		comboMult = ffCfg.HeavySlamDamageMult
		comboByPlayer[player] = nil
	else
		local combo = comboByPlayer[player]
		comboIndex = if combo and (now - combo.At) <= stats.ComboWindowSec then (combo.Index % 3) + 1 else 1
		comboByPlayer[player] = { Index = comboIndex, At = now }
		comboMult = stats.ComboMultipliers[comboIndex] or 1.0
	end
	comboMult *= MasteryService.GetBonuses(player).MeleeDamageMult

	local knockbackMult = if isHeavy then ffCfg.HeavyKnockbackMult else 1.0
	local rangeBonus = if isWhirlwind
		then ffCfg.WhirlwindRangeBonusStuds
		elseif attackMode == "HeavySlam" then 0.8
		else 0.0
	local maxTargets = if isWhirlwind then ffCfg.WhirlwindMaxTargets else MAX_TARGETS_PER_SWING

	-- Origin is always server-side; only the swing direction comes from the client
	local origin = root.Position + Vector3.new(0, SWING_ORIGIN_UP, 0)
	local dir = root.CFrame.LookVector
	if typeof(rawDir) == "Vector3" then
		local v = rawDir :: Vector3
		if v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude > 1e-3 and v.Magnitude < 1e3 then
			dir = v.Unit
		end
	end

	local firstHumanPos: Vector3? = nil
	local firstHumanLimb: LimbName? = nil
	local firstMonsterPos: Vector3? = nil
	local deflectedTargetPos: Vector3? = nil
	for _, hit in collectHits(char, origin, dir, stats, rangeBonus, isWhirlwind, maxTargets) do
		if hit.IsMonster then
			LimbHealthService.MarkPlayerCombatTagged(player)
			local meleeTool = char:FindFirstChildOfClass("Tool")
			local upgRawM = if meleeTool then meleeTool:GetAttribute("WeaponUpgradeTier") else nil
			local upgTierM = if typeof(upgRawM) == "number" then math.floor(upgRawM) else 0
			local upgDefM = if upgTierM > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTierM) else nil
			local dmgMultM = if upgDefM then upgDefM.DamageMult else 1.0
			local tearMultM = if upgDefM then upgDefM.TearMult else 1.0
			local pierceBonusM = if upgDefM then upgDefM.ArmorPierceBonus else 0
			local monsterDamage = stats.LimbDamage * comboMult * dmgMultM
			local monsterTear = stats.TearPower * (if isHeavy then 1.4 else 1.0) * tearMultM
			MonsterComponentService.ApplyHit(
				player,
				hit.Model,
				hit.Part,
				monsterDamage,
				monsterTear,
				MonsterConfig.MeleeDefaultArmorPierce + pierceBonusM,
				stats.WeakpointBonusMult,
				hit.HitPoint,
				-dir,
				stats.WeaponId
			)
			if not firstMonsterPos then
				firstMonsterPos = hit.HitPoint
			end
			continue
		end
		if not canDamage(char, hit.Model) then
			continue
		end
		if isAlertBladeDefender(hit.Model, root) then
			applyDeflectedHit(player, char, survivalRemotes, hit, dir, stats, comboMult)
			if not deflectedTargetPos then
				deflectedTargetPos = hit.HitPoint
			end
		else
			applyHit(player, char, charRemotes, hit, origin, dir, stats, comboMult, knockbackMult, isHeavy, isWhirlwind)
			if not firstHumanPos then
				firstHumanPos = hit.HitPoint
				firstHumanLimb = hit.Limb
			end
		end
	end

	-- Apply attacker recoil once per deflected swing (breaks Free-Flow spam without stacking across Whirlwind multi-hits)
	if deflectedTargetPos then
		nextSwingAllowedAt[player] = math.max(
			nextSwingAllowedAt[player] or 0.0,
			now + cooldown + DuelConfig.Timing.FreeFlowDeflectRecoilCooldownSec
		)
		comboByPlayer[player] = nil
		local torso = char:FindFirstChild("UpperTorso")
		if torso and torso:IsA("BasePart") then
			local away = root.Position - deflectedTargetPos
			local flatAway = Vector3.new(away.X, 0.0, away.Z)
			if flatAway.Magnitude > 1e-3 then
				torso:ApplyImpulse(flatAway.Unit * (torso.Mass * DuelConfig.Damage.FreeFlowDeflectRecoilMassMult))
			end
		end
	end

	local visualHitPos = firstHumanPos or firstMonsterPos
	local visualHitLimb: string? = if firstHumanPos
		then firstHumanLimb
		elseif firstMonsterPos then "Monster"
		else nil
	survivalRemotes.MeleeVisual:FireAllClients(char, origin, dir, comboIndex, visualHitPos, attackMode, visualHitLimb)
end

function MeleeService.Start(survivalRemotes: SurvivalRemoteBundle, charRemotes: CharacterRemoteBundle)
	if started then
		return
	end
	started = true

	-- Warm up Open Cloud weapon mesh cache so first grants attach custom 1K PBR blade immediately
	CloudModelLoader.PreloadKeys({ MeleeConfig.DefaultWeaponId })

	survivalRemotes.MeleeSwing.OnServerEvent:Connect(
		function(player: Player, _rawOrigin: unknown, rawDir: unknown, _rawCombo: unknown, rawAttackMode: unknown)
			handleSwing(player, charRemotes, survivalRemotes, rawDir, rawAttackMode)
		end
	)

	local function bindPlayer(player: Player)
		-- Slightly after PistolService's 0.4s grant so the blade lands in hotbar slot 4 after the three guns
		player.CharacterAdded:Connect(function(char: Model)
			bindCharacterBladeGrip(char)
			task.delay(0.5, MeleeService.GiveToPlayer, player)
		end)
		if player.Character then
			bindCharacterBladeGrip(player.Character)
			task.delay(0.5, MeleeService.GiveToPlayer, player)
		end
	end
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	-- Also watch tracked NPC duelists so Bandit Duelists swap blade to LeftHand too when their right arm breaks
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:GetAttribute(ATTR.IsDuelistNpc) == true then
			bindCharacterBladeGrip(child)
		end
	end
	Workspace.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Model") then
			task.defer(function()
				if child.Parent and child:GetAttribute(ATTR.IsDuelistNpc) == true then
					bindCharacterBladeGrip(child)
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		nextSwingAllowedAt[player] = nil
		comboByPlayer[player] = nil
	end)
end

return MeleeService
```

### `src/server/survival/MeleeService/WeaponBuilder.luau` (248 lines)

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local CloudModelLoader = require(script.Parent.Parent:WaitForChild("CloudModelLoader"))

local ATTR = SurvivalTypes.Attributes
local WeaponBuilder = {}

local function weld(parent: BasePart, child: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = parent
	w.Part1 = child
	w.Parent = child
end

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CFrame = cf
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Anchored = false
	return p
end

local CUSTOM_CLEAVER_TARGET_HEIGHT = 4.60
local CUSTOM_CLEAVER_GRIP_HEIGHT_RATIO = 0.939 / 4.599 -- Exact leather grip center relative to exported Blender mesh height

local function tryAttachCustomCleaverMesh(tool: Tool, handle: BasePart): boolean
	local template = CloudModelLoader.FindTemplate(MeleeConfig.DefaultWeaponId, "WeaponModels")
	if not template then
		return false
	end

	local cloned = template:Clone()
	local rawParts: { BasePart } = {}
	if cloned:IsA("BasePart") then
		table.insert(rawParts, cloned)
	else
		for _, desc in cloned:GetDescendants() do
			if desc:IsA("BasePart") then
				table.insert(rawParts, desc)
			elseif desc:IsA("JointInstance") or desc:IsA("WeldConstraint") or desc:IsA("BaseScript") then
				desc:Destroy()
			end
		end
	end

	if #rawParts == 0 then
		cloned:Destroy()
		return false
	end

	-- Compute combined axis-aligned bounds in world space so scale and grip alignment work for both single-MeshPart and multi-part imports
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
	local namedHandlePart: BasePart? = nil
	for _, part in rawParts do
		if #rawParts > 1 and part.Name == "Handle" then
			namedHandlePart = part
		end
		local half = part.Size * 0.5
		local cf = part.CFrame
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local corner = cf:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
					minV = Vector3.new(math.min(minV.X, corner.X), math.min(minV.Y, corner.Y), math.min(minV.Z, corner.Z))
					maxV = Vector3.new(math.max(maxV.X, corner.X), math.max(maxV.Y, corner.Y), math.max(maxV.Z, corner.Z))
				end
			end
		end
	end

	local span = maxV - minV
	local spanY = math.max(span.Y, 0.01)
	local scale = if spanY < 3.6 or spanY > 5.6 then (CUSTOM_CLEAVER_TARGET_HEIGHT / spanY) else 1.0

	-- Align the exact leather grip center onto Handle (0, 0, 0) regardless of Roblox bounding-box centering
	local gripWorld: Vector3
	if namedHandlePart then
		gripWorld = namedHandlePart.Position
	else
		local centerX = (minV.X + maxV.X) * 0.5
		local centerZ = (minV.Z + maxV.Z) * 0.5
		local gripY = minV.Y + spanY * CUSTOM_CLEAVER_GRIP_HEIGHT_RATIO
		gripWorld = Vector3.new(centerX, gripY, centerZ + 0.06 / scale)
	end

	-- Roblox Open Cloud glTF importer flips Z so rotate 180 deg around +Y to face the sharp edge forward (-Z)
	local flipEdgeForward = CFrame.Angles(0, math.pi, 0)

	for idx, part in rawParts do
		local relPos = (part.Position - gripWorld) * scale
		local rotOnly = part.CFrame.Rotation
		part.Size = part.Size * scale
		part.CFrame = handle.CFrame * flipEdgeForward * CFrame.new(relPos) * rotOnly
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = true
		part.Anchored = false
		if #rawParts == 1 then
			part.Name = "CleaverMesh"
		elseif part.Name == "Handle" or string.sub(part.Name, 1, 7) == "Handle." then
			part.Name = "CleaverMesh_" .. tostring(idx)
		end
		CloudModelLoader.ApplyPbrToPart(part, MeleeConfig.DefaultWeaponId, Enum.Material.Metal)
		part.Parent = tool
		weld(handle, part)
	end

	if cloned ~= rawParts[1] then
		cloned:Destroy()
	end
	handle.Transparency = 1.0
	return true
end

-- Upright Scrap-Modern cleaver: handle runs along Tool +Y with the wide blade rising up and sharp edge facing forward (-Z)
local function buildCleaverTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = MeleeConfig.DefaultWeaponId
	tool.ToolTip = "Scrap Cleaver (Melee)"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	-- Slight forward tilt in the closed fist so the blade angles aggressively forward in combat guard
	tool.Grip = CFrame.new(0, -0.18, 0) * CFrame.Angles(math.rad(-16), 0, 0)

	local handle = makePart("Handle", Vector3.new(0.24, 1.08, 0.28), Color3.fromRGB(78, 56, 40), Enum.Material.Wood, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if tryAttachCustomCleaverMesh(tool, handle) then
		MeleeConfig.ApplyAttributesToTool(tool, MeleeConfig.DefaultWeaponId)
		return tool
	end

	local pommel = makePart("Pommel", Vector3.new(0.32, 0.16, 0.34), Color3.fromRGB(72, 62, 54), Enum.Material.CorrodedMetal, CFrame.new(0, -0.58, 0))
	pommel.Parent = tool
	weld(handle, pommel)

	local wrap = makePart("GripWrap", Vector3.new(0.28, 0.56, 0.32), Color3.fromRGB(46, 42, 38), Enum.Material.Fabric, CFrame.new(0, -0.06, 0))
	wrap.Parent = tool
	weld(handle, wrap)

	local guard = makePart("Guard", Vector3.new(0.36, 0.16, 0.76), Color3.fromRGB(96, 70, 52), Enum.Material.CorrodedMetal, CFrame.new(0, 0.56, -0.04))
	guard.Parent = tool
	weld(handle, guard)

	local blade = makePart("Blade", Vector3.new(0.08, 2.55, 0.62), Color3.fromRGB(122, 118, 114), Enum.Material.CorrodedMetal, CFrame.new(0, 1.88, -0.04))
	blade.Parent = tool
	weld(guard, blade)

	local edge = makePart("BladeEdge", Vector3.new(0.05, 2.48, 0.14), Color3.fromRGB(204, 208, 214), Enum.Material.Metal, CFrame.new(0, 1.88, -0.39))
	edge.Parent = tool
	weld(blade, edge)

	local spine = makePart("BladeSpine", Vector3.new(0.13, 2.42, 0.14), Color3.fromRGB(92, 60, 44), Enum.Material.CorrodedMetal, CFrame.new(0, 1.84, 0.29))
	spine.Parent = tool
	weld(blade, spine)

	local cleaverTip = makePart(
		"CleaverTip",
		Vector3.new(0.08, 0.44, 0.52),
		Color3.fromRGB(134, 130, 126),
		Enum.Material.CorrodedMetal,
		CFrame.new(0, 3.22, -0.10) * CFrame.Angles(math.rad(-22), 0, 0)
	)
	cleaverTip.Parent = tool
	weld(blade, cleaverTip)

	MeleeConfig.ApplyAttributesToTool(tool, MeleeConfig.DefaultWeaponId)
	return tool
end

function WeaponBuilder.buildCleaverTool(): Tool
	return buildCleaverTool()
end

local function buildTacticalHatchetTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "TacticalHatchet"
	tool.ToolTip = "Tactical Breaching Hatchet (Fast Blade)"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.14, 0) * CFrame.Angles(math.rad(-14), 0, 0)

	local handle = makePart("Handle", Vector3.new(0.22, 1.85, 0.28), Color3.fromRGB(42, 46, 54), Enum.Material.Fabric, CFrame.new(0, 0.35, 0))
	handle.Parent = tool

	local pommel = makePart("Pommel", Vector3.new(0.28, 0.16, 0.34), Color3.fromRGB(64, 68, 76), Enum.Material.Metal, CFrame.new(0, -0.58, 0))
	pommel.Parent = tool
	weld(handle, pommel)

	local axeHead = makePart("AxeHead", Vector3.new(0.14, 0.72, 0.94), Color3.fromRGB(96, 102, 112), Enum.Material.Metal, CFrame.new(0, 1.12, -0.20))
	axeHead.Parent = tool
	weld(handle, axeHead)

	local beardEdge = makePart("AxeEdge", Vector3.new(0.06, 0.88, 0.24), Color3.fromRGB(214, 220, 228), Enum.Material.Metal, CFrame.new(0, 1.06, -0.68))
	beardEdge.Parent = tool
	weld(axeHead, beardEdge)

	local rearSpike = makePart("RearSpike", Vector3.new(0.10, 0.22, 0.42), Color3.fromRGB(78, 84, 94), Enum.Material.Metal, CFrame.new(0, 1.16, 0.38))
	rearSpike.Parent = tool
	weld(axeHead, rearSpike)

	MeleeConfig.ApplyAttributesToTool(tool, "TacticalHatchet")
	return tool
end

function WeaponBuilder.buildMeleeTool(weaponId: string): Tool
	if weaponId == "TacticalHatchet" then
		return buildTacticalHatchetTool()
	end
	return buildCleaverTool()
end

function WeaponBuilder.giveToPlayer(player: Player)
	if not player.Parent or player:GetAttribute("BackpackManagedLoadout") == true then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local char = player.Character
	local id = MeleeConfig.DefaultWeaponId
	if backpack:FindFirstChild(id) or (char and char:FindFirstChild(id)) then
		return
	end
	buildCleaverTool().Parent = backpack
end


return WeaponBuilder
```

### `src/server/WeaponService/init.server.luau` (34 lines)

```luau
--!strict
-- Thin bootstrap for the modular server-authoritative weapon combat service.
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local CombatHandlers = require(script:WaitForChild('CombatHandlers'))
local SkillHandlers = require(script:WaitForChild('SkillHandlers'))

local remotes = ReplicatedStorage:FindFirstChild('WeaponRemotes')
if not remotes then
	remotes = Instance.new('Folder')
	remotes.Name = 'WeaponRemotes'
	remotes.Parent = ReplicatedStorage
end

local function ensureRemote(name)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new('RemoteEvent')
		r.Name = name
		r.Parent = remotes
	end
	return r
end

local hitRemote = ensureRemote('WeaponHit')
local slamRemote = ensureRemote('WeaponSlam')
local vfxBroadcast = ensureRemote('WeaponVFXBroadcast')
local skillRemote = ensureRemote('WeaponSkill')

-- Skip DummyArena.boot() in Test-map city map so test dummies do not clutter the world.
CombatHandlers.bind(hitRemote, slamRemote, vfxBroadcast)
SkillHandlers.bind(skillRemote, vfxBroadcast)
```

### `src/server/WeaponService/CombatHandlers.luau` (216 lines)

```luau
--!strict
-- Authoritative WeaponHit and WeaponSlam remote handlers wired into Test-map MonsterComponentService & LimbHealthService.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

local WeaponsConfig = require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController'):WaitForChild('Config'))
local ServerRoot = ServerScriptService:WaitForChild('Server')
local LimbHealthService = require(ServerRoot:WaitForChild('LimbHealthService'))
local RagdollRigSetup = require(ServerRoot:WaitForChild('RagdollRigSetup'))
local MonsterComponentService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MonsterComponentService'))

local SkillHandlers = require(script.Parent:WaitForChild('SkillHandlers'))

local CombatHandlers = {}

local function resolveTargetModel(part, selfChar)
	local cur = part
	while cur and cur ~= workspace do
		if cur:IsA('Model') and cur ~= selfChar then
			if cur:FindFirstChildOfClass('Humanoid') ~= nil
				or cur:GetAttribute('IsMonster') == true
				or cur:GetAttribute('LimbHealthTracked') == true
			then
				return cur
			end
		end
		cur = cur.Parent
	end
	return nil
end

local function findBestMonsterHitPart(monsterModel, hitPos)
	local bestPart = nil
	local bestDist = 8.5
	for _, desc in monsterModel:GetDescendants() do
		if desc:IsA('BasePart') then
			local compId = desc:GetAttribute('MonsterComponentId')
			local compHp = desc:GetAttribute('MonsterComponentHp')
			if typeof(compId) == 'string' and compId ~= '' and (typeof(compHp) ~= 'number' or compHp > 0) then
				local d = (desc.Position - hitPos).Magnitude
				if d < bestDist then
					bestDist = d
					bestPart = desc
				end
			end
		end
	end
	if bestPart then
		return bestPart
	end
	return monsterModel:FindFirstChild('UpperTorso') or monsterModel:FindFirstChild('BodyCore') or monsterModel.PrimaryPart
end

local function applyMonsterImpact(targetModel, tHrp, impulse, staggerSec)
	local now = workspace:GetServerTimeNow()
	if staggerSec > 0 then
		local curStag = targetModel:GetAttribute('MonsterStaggeredUntil')
		local baseStag = if typeof(curStag) == 'number' then curStag else 0
		targetModel:SetAttribute('MonsterStaggeredUntil', math.max(baseStag, now + staggerSec))
	end
	if not tHrp.Anchored then
		local torso = targetModel:FindFirstChild('UpperTorso') or tHrp
		if torso:IsA('BasePart') then
			torso:ApplyImpulse(impulse * torso.Mass * 0.42)
		end
		tHrp.AssemblyLinearVelocity += impulse * 0.55
	end
end

local function applyDamageToTarget(player, targetModel, hitPos, dir, damage, weaponId)
	if targetModel:GetAttribute('IsMonster') == true then
		local hitPart = findBestMonsterHitPart(targetModel, hitPos)
		local tearPower = math.floor(damage * 1.35)
		MonsterComponentService.ApplyHit(player, targetModel, hitPart, damage, tearPower, 0.35, 1.0, hitPos, -dir, weaponId)
		return true
	end
	if targetModel:GetAttribute('LimbHealthTracked') == true then
		LimbHealthService.ApplyLimbDamage(targetModel, 'UpperTorso', damage)
		return true
	end
	local tHum = targetModel:FindFirstChildOfClass('Humanoid')
	if tHum and tHum.Health > 0 then
		tHum:TakeDamage(damage)
		return true
	end
	return false
end

function CombatHandlers.bind(hitRemote, slamRemote, vfxBroadcast)
	local lastAtk = {}

	hitRemote.OnServerEvent:Connect(function(player, weaponId, targetModel, hitPos, flatDir, damage, knockback, upLift, kind)
		if type(weaponId) ~= 'string' or not WeaponsConfig.weapons[weaponId] then return end
		if typeof(targetModel) ~= 'Instance' or not targetModel:IsA('Model') then return end
		local ch = player.Character
		local hrp = ch and ch:FindFirstChild('HumanoidRootPart')
		if not hrp then return end
		if targetModel == ch then return end
		local tHrp = targetModel:FindFirstChild('HumanoidRootPart') or targetModel.PrimaryPart
		local tHum = targetModel:FindFirstChildOfClass('Humanoid')
		local isMonster = targetModel:GetAttribute('IsMonster') == true
		local isAlive = (tHum ~= nil and tHum.Health > 0) or (isMonster and targetModel:GetAttribute('MonsterAlive') ~= false)
		if not tHrp or not isAlive then return end
		local wCfg = WeaponsConfig.weapons[weaponId]
		local maxReach = math.min(WeaponsConfig.maxHitDistance, (wCfg.reach or 7.0) + 9.0)
		if (tHrp.Position - hrp.Position).Magnitude > maxReach then return end

		local safeHitPos = if typeof(hitPos) == 'Vector3' and (hitPos - tHrp.Position).Magnitude <= 8.5 then hitPos else tHrp.Position
		local dir = if typeof(flatDir) == 'Vector3' and flatDir.Magnitude > 0.01 then flatDir.Unit else hrp.CFrame.LookVector
		local clampedDmg = math.clamp(tonumber(damage) or 20, 1, 80)
		local clampedKb = math.clamp(tonumber(knockback) or 28, 0, 85)
		local clampedUp = math.clamp(tonumber(upLift) or 8, 0, 38)
		local massScale = math.clamp(wCfg.mass / 18.0, 0.75, 1.45)

		-- Passives: Greatsword finisher after a landed wave; Halberd rewards tip-range hits.
		if weaponId == 'Greatsword' and kind == 'ragdoll' and SkillHandlers.landedWaveRecently(player) then
			clampedDmg *= 1.25
		elseif weaponId == 'Halberd' and (tHrp.Position - hrp.Position).Magnitude >= wCfg.reach * 0.65 then
			clampedDmg *= 1.2
		end

		applyDamageToTarget(player, targetModel, safeHitPos, dir, clampedDmg, weaponId)
		targetModel:SetAttribute('LastServerDmg', clampedDmg)
		targetModel:SetAttribute('LastServerDmgWeapon', weaponId)
		local impulse = dir * (clampedKb * massScale) + Vector3.new(0, clampedUp * massScale, 0)
		local heavyHit = kind == 'ragdoll' or wCfg.mass >= 22
		local staggerSec = if kind == 'ragdoll' and wCfg.mass >= 22
			then 1.35
			elseif wCfg.mass >= 22 then 0.85
			elseif kind == 'ragdoll' then 0.75
			else 0.0
		task.delay(if heavyHit then 0.11 else 0.06, function()
			if not targetModel.Parent or not tHrp.Parent then return end
			if targetModel:GetAttribute('IsMonster') == true then
				applyMonsterImpact(targetModel, tHrp, impulse, staggerSec)
			elseif not tHrp.Anchored then
				if heavyHit and targetModel:GetAttribute('LimbHealthTracked') == true then
					local targetMode = if kind == 'ragdoll' and wCfg.mass >= 25 then 'FullRagdoll' else 'Stumble'
					RagdollRigSetup.SetCharacterMode(targetModel, targetMode)
					if targetMode == 'Stumble' then
						local recoverSec = if wCfg.mass >= 22 then 0.70 else 0.50
						task.delay(recoverSec, function()
							if targetModel.Parent and targetModel:GetAttribute('ActiveRagdollMode') == 'Stumble' then
								RagdollRigSetup.SetCharacterMode(targetModel, 'ActiveWalk')
							end
						end)
					end
				end
				local torso = targetModel:FindFirstChild('UpperTorso') or tHrp
				if torso:IsA('BasePart') then
					torso:ApplyImpulse(impulse * torso.Mass * 0.42)
				end
				tHrp.AssemblyLinearVelocity = Vector3.new(impulse.X * 0.75, math.max(tHrp.AssemblyLinearVelocity.Y, impulse.Y * 0.55), impulse.Z * 0.75)
			end
		end)
		vfxBroadcast:FireAllClients(player, 'hit', weaponId, safeHitPos, dir, kind == 'ragdoll')
	end)

	slamRemote.OnServerEvent:Connect(function(player, weaponId, hitPos, groundNormal, matName, scale)
		if type(weaponId) ~= 'string' or not WeaponsConfig.weapons[weaponId] then return end
		local now = os.clock()
		if lastAtk[player] and now - lastAtk[player] < 0.35 then return end
		lastAtk[player] = now
		local ch = player.Character
		local hrp = ch and ch:FindFirstChild('HumanoidRootPart')
		if not hrp or typeof(hitPos) ~= 'Vector3' then return end
		if (hitPos - hrp.Position).Magnitude > 28 then return end

		local wCfg = WeaponsConfig.weapons[weaponId]
		local sc = math.clamp(tonumber(scale) or 1.0, 0.5, 2.2)
		local radius = (wCfg.slamRadius or 14) * sc
		local baseImpulse = (wCfg.slamImpulse or 46) * sc
		local baseDmg = (wCfg.slamDamage or 32) * sc

		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { ch }
		local seen = {}
		for _, part in workspace:GetPartBoundsInRadius(hitPos, radius, params) do
			local model = resolveTargetModel(part, ch)
			if model and not seen[model] then
				local tHrp = model:FindFirstChild('HumanoidRootPart') or model.PrimaryPart
				local tHum = model:FindFirstChildOfClass('Humanoid')
				local isAlive = (tHum ~= nil and tHum.Health > 0) or (model:GetAttribute('IsMonster') == true and model:GetAttribute('MonsterAlive') ~= false)
				if tHrp and isAlive then
					seen[model] = true
					local delta = tHrp.Position - hitPos
					local dist = delta.Magnitude
					local falloff = math.clamp(1 - dist / (radius * 1.15), 0.3, 1.0)
					local flat = Vector3.new(delta.X, 0, delta.Z)
					local outDir = if flat.Magnitude > 0.1 then flat.Unit else hrp.CFrame.LookVector
					applyDamageToTarget(player, model, tHrp.Position, outDir, baseDmg * falloff, weaponId)
					local slamImpulse = outDir * (baseImpulse * falloff * 0.55) + Vector3.new(0, (16 + 10 * sc) * falloff, 0)
					if model:GetAttribute('IsMonster') == true then
						applyMonsterImpact(model, tHrp, slamImpulse, if wCfg.mass >= 22 then 1.45 else 1.0)
					elseif not tHrp.Anchored then
						if model:GetAttribute('LimbHealthTracked') == true then
							RagdollRigSetup.SetCharacterMode(model, if wCfg.mass >= 22 then 'FullRagdoll' else 'Stumble')
						end
						tHrp.AssemblyLinearVelocity += slamImpulse
					end
				end
			end
		end
		vfxBroadcast:FireAllClients(player, 'slam', weaponId, hitPos, groundNormal or Vector3.yAxis, matName, sc)
	end)

	Players.PlayerRemoving:Connect(function(p)
		lastAtk[p] = nil
	end)
end

return CombatHandlers
```

### `src/server/WeaponService/SkillHandlers.luau` (248 lines)

```luau
--!strict
-- Server authority for the Greatsword, Halberd and Twin Katana E skills.
-- The client only says where it aims; targets, damage and cooldown are decided here.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local ServerScriptService = game:GetService('ServerScriptService')

local WeaponsFolder = ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController')
local WeaponsConfig = require(WeaponsFolder:WaitForChild('Config'))
local SkillMath = require(WeaponsFolder:WaitForChild('SkillMath'))
local ServerRoot = ServerScriptService:WaitForChild('Server')
local LimbHealthService = require(ServerRoot:WaitForChild('LimbHealthService'))
local RagdollRigSetup = require(ServerRoot:WaitForChild('RagdollRigSetup'))
local MonsterComponentService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MonsterComponentService'))

local SkillHandlers = {}

local readyAt, chargeStart, waveHitAt = {}, {}, {}

local function isRagdollBlocked(ch)
	local activeMode = ch:GetAttribute('ActiveRagdollMode')
	if activeMode ~= nil and activeMode ~= 'ActiveWalk' then
		return true
	end
	local ragState = ch:GetAttribute('RagdollState')
	if ragState ~= nil and ragState ~= 'ActiveWalk' then
		return true
	end
	local downed = ch:GetAttribute('SurvivalDownedState')
	if type(downed) == 'string' and downed ~= '' and downed ~= 'None' then
		return true
	end
	return false
end

-- Used by the Greatsword passive.
function SkillHandlers.landedWaveRecently(player)
	return waveHitAt[player] ~= nil and os.clock() - waveHitAt[player] <= 4
end

local function finite(n)
	return type(n) == 'number' and n == n and math.abs(n) < 1e6
end

local function finiteVector(v)
	return typeof(v) == 'Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z)
end

-- Every living character inside the box that runs from a to b.
local function resolveTargetModel(part, caster)
	local cur = part
	while cur and cur ~= workspace do
		if cur:IsA('Model') and cur ~= caster then
			if cur:FindFirstChildOfClass('Humanoid') ~= nil
				or cur:GetAttribute('IsMonster') == true
				or cur:GetAttribute('LimbHealthTracked') == true
			then
				return cur
			end
		end
		cur = cur.Parent
	end
	return nil
end

local function targetsAlong(caster, a, b, width, seen)
	local found = {}
	local delta = b - a
	local mid = (a + b) / 2
	local cf = if delta.Magnitude > 0.05 then CFrame.lookAt(mid, b) else CFrame.new(mid)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { caster }
	for _, part in workspace:GetPartBoundsInBox(cf, Vector3.new(width, 9, delta.Magnitude + 3), params) do
		local model = resolveTargetModel(part, caster)
		if model and not seen[model] then
			local hum = model:FindFirstChildOfClass('Humanoid')
			local root = model:FindFirstChild('HumanoidRootPart') or model.PrimaryPart
			local isAlive = (hum ~= nil and hum.Health > 0) or (model:GetAttribute('IsMonster') == true and model:GetAttribute('MonsterAlive') ~= false)
			if root and isAlive then
				seen[model] = true
				table.insert(found, { model = model, hum = hum, root = root })
			end
		end
	end
	return found
end

local function findBestMonsterHitPart(monsterModel, hitPos)
	local bestPart = nil
	local bestDist = 8.5
	for _, desc in monsterModel:GetDescendants() do
		if desc:IsA('BasePart') then
			local compId = desc:GetAttribute('MonsterComponentId')
			local compHp = desc:GetAttribute('MonsterComponentHp')
			if typeof(compId) == 'string' and compId ~= '' and (typeof(compHp) ~= 'number' or compHp > 0) then
				local d = (desc.Position - hitPos).Magnitude
				if d < bestDist then
					bestDist = d
					bestPart = desc
				end
			end
		end
	end
	if bestPart then
		return bestPart
	end
	return monsterModel:FindFirstChild('UpperTorso') or monsterModel:FindFirstChild('BodyCore') or monsterModel.PrimaryPart
end

function SkillHandlers.bind(skillRemote, vfxBroadcast)
	local function damage(player, weaponId, target, amount, impulse, ragdoll)
		if not target.model.Parent then return end
		local isMonster = target.model:GetAttribute('IsMonster') == true
		local isAlive = (target.hum ~= nil and target.hum.Health > 0) or (isMonster and target.model:GetAttribute('MonsterAlive') ~= false)
		if not isAlive then return end
		local dir = if impulse.Magnitude > 0.01 then impulse.Unit else Vector3.new(0, 0, -1)
		if target.model:GetAttribute('IsMonster') == true then
			local hitPart = findBestMonsterHitPart(target.model, target.root.Position)
			MonsterComponentService.ApplyHit(player, target.model, hitPart, amount, math.floor(amount * 1.4), 0.35, 1.0, target.root.Position, -dir, weaponId)
			local wCfg = WeaponsConfig.weapons[weaponId]
			local staggerSec = if ragdoll then 1.15 elseif wCfg and wCfg.mass >= 22 then 0.95 else 0.55
			local curStag = target.model:GetAttribute('MonsterStaggeredUntil')
			local baseStag = if typeof(curStag) == 'number' then curStag else 0
			target.model:SetAttribute('MonsterStaggeredUntil', math.max(baseStag, workspace:GetServerTimeNow() + staggerSec))
			if not target.root.Anchored then
				local torso = target.model:FindFirstChild('UpperTorso') or target.root
				if torso:IsA('BasePart') then
					torso:ApplyImpulse(impulse * torso.Mass * 0.35)
				end
			end
		elseif target.model:GetAttribute('LimbHealthTracked') == true then
			LimbHealthService.ApplyLimbDamage(target.model, 'UpperTorso', amount)
			local targetMode = if ragdoll then 'FullRagdoll' else 'Stumble'
			RagdollRigSetup.SetCharacterMode(target.model, targetMode)
			if targetMode == 'Stumble' then
				task.delay(0.55, function()
					if target.model.Parent and target.model:GetAttribute('ActiveRagdollMode') == 'Stumble' then
						RagdollRigSetup.SetCharacterMode(target.model, 'ActiveWalk')
					end
				end)
			end
		else
			target.hum:TakeDamage(amount)
		end
		target.model:SetAttribute('LastServerDmg', amount)
		target.model:SetAttribute('LastServerDmgWeapon', weaponId)
		if not target.root.Anchored then
			target.root.AssemblyLinearVelocity += impulse * 0.6
		end
		vfxBroadcast:FireAllClients(player, 'skillhit', weaponId, target.root.Position, impulse, ragdoll, target.model)
	end

	-- Moving hit front: calls onHit once per target as it sweeps from origin.
	local function sweep(caster, origin, dir, distance, duration, width, onHit)
		local seen, travelled, previous = {}, 0, origin
		local conn
		conn = RunService.Heartbeat:Connect(function(dt)
			travelled = math.min(distance, travelled + distance / math.max(0.05, duration) * dt)
			local front = origin + dir * travelled
			for _, target in targetsAlong(caster, previous, front, width, seen) do
				onHit(target)
			end
			previous = front
			if travelled >= distance or not caster.Parent then conn:Disconnect() end
		end)
	end

	skillRemote.OnServerEvent:Connect(function(player, action, weaponId, origin, dir, amount)
		if type(action) ~= 'string' or type(weaponId) ~= 'string' then return end
		local wCfg = WeaponsConfig.weapons[weaponId]
		local sk = wCfg and wCfg.skill
		if not sk or sk.kind == 'groundSlam' then return end

		local ch = player.Character
		local hrp = ch and ch:FindFirstChild('HumanoidRootPart')
		local hum = ch and ch:FindFirstChildOfClass('Humanoid')
		local tool = ch and ch:FindFirstChildOfClass('Tool')
		if not hrp or not hum or hum.Health <= 0 then return end
		if not tool or tool:GetAttribute('WeaponId') ~= weaponId then return end
		if isRagdollBlocked(ch) then return end
		if not finiteVector(origin) or not finiteVector(dir) or not finite(amount) then return end
		if (origin - hrp.Position).Magnitude > 10 then return end
		local flat = Vector3.new(dir.X, 0, dir.Z)
		if flat.Magnitude < 0.1 then return end
		dir = flat.Unit

		local now = os.clock()
		if action == 'begin' then
			if sk.kind ~= 'solarWave' or (chargeStart[player] and now - chargeStart[player] < 1) then return end
			chargeStart[player] = now
			vfxBroadcast:FireAllClients(player, 'charge', weaponId, origin, dir) -- others see and hear it too
			return
		end
		if action ~= 'cast' then return end
		local key = tostring(player.UserId) .. weaponId
		if readyAt[key] and now < readyAt[key] then return end
		readyAt[key] = now + wCfg.slamCooldown * 0.85 -- small allowance for network jitter

		if sk.kind == 'solarWave' then
			local held = if chargeStart[player] then (now - chargeStart[player]) / sk.chargeTime + 0.15 else 0
			chargeStart[player] = nil
			local charge = math.clamp(math.min(amount, held), 0, 1)
			local w = SkillMath.solarWave(sk, charge)
			local range = SkillMath.clearRange(origin, dir, w.range)
			vfxBroadcast:FireAllClients(player, 'skill', weaponId, origin, dir, range, charge)
			task.delay(0.18, sweep, ch, origin, dir, range, range / sk.speed, w.width, function(target)
				waveHitAt[player] = os.clock()
				damage(player, weaponId, target, w.damage, dir * w.knockback + Vector3.new(0, 14, 0), charge >= 0.6)
			end)
		elseif sk.kind == 'stormCharge' then
			local distance = math.min(math.clamp(amount, 0, sk.range), SkillMath.clearRange(origin, dir, sk.range))
			vfxBroadcast:FireAllClients(player, 'skill', weaponId, origin, dir, distance, 0)
			local struck = {}
			sweep(ch, origin, dir, distance, sk.dashTime, sk.width, function(target)
				table.insert(struck, target)
				damage(player, weaponId, target, sk.damage, dir * 55 + Vector3.new(0, 10, 0), false)
			end)
			task.delay(sk.dashTime + 0.25, function()
				for _, target in struck do
					damage(player, weaponId, target, sk.shockDamage, Vector3.new(0, 16, 0), false)
				end
			end)
		elseif sk.kind == 'phaseStep' then
			local distance = math.min(math.clamp(amount, 0, sk.range), SkillMath.clearRange(origin, dir, sk.range))
			vfxBroadcast:FireAllClients(player, 'skill', weaponId, origin, dir, distance, 0)
			-- Targets are picked at the moment of the step, damage lands when the cuts shatter.
			local marked = targetsAlong(ch, origin, origin + dir * distance, sk.width, {})
			task.delay(sk.dashTime + sk.detonate, function()
				for _, target in marked do
					damage(player, weaponId, target, sk.damage, dir * 24 + Vector3.new(0, 26, 0), true)
				end
			end)
		end
	end)

	Players.PlayerRemoving:Connect(function(p)
		chargeStart[p] = nil
		waveHitAt[p] = nil
		for weaponId in WeaponsConfig.weapons do
			readyAt[tostring(p.UserId) .. weaponId] = nil
		end
	end)
end

return SkillHandlers
```

### `src/client/PistolClient/BallisticFx.luau` (273 lines)

```luau
--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ClientRoot = script.Parent.Parent
local PerformanceTierClient = require(ClientRoot:WaitForChild("ui"):WaitForChild("PerformanceTierClient"))

local function spawnTracer(origin: Vector3, hitPoint: Vector3)
	local length = (hitPoint - origin).Magnitude
	if length < 0.1 then
		return
	end
	local mid = (origin + hitPoint) * 0.5
	local cf = CFrame.lookAt(mid, hitPoint) * CFrame.Angles(math.pi * 0.5, 0, 0)

	local tracer = Instance.new("Part")
	tracer.Name = "PistolTracer"
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Color3.fromRGB(255, 232, 118)
	tracer.Size = Vector3.new(0.055, length, 0.055)
	tracer.CFrame = cf
	tracer.Parent = Workspace

	TweenService:Create(tracer, TweenInfo.new(0.085, Enum.EasingStyle.Linear), {
		Transparency = 1,
	}):Play()
	Debris:AddItem(tracer, 0.1)
end

local function spawnHitSparks(hitPoint: Vector3, normal: Vector3, isCharacterHit: boolean)
	local baseCount = if isCharacterHit then 6 else 4
	local sparkScale = PerformanceTierClient.GetSpec().HitSparkScale
	local count = math.max(1, math.floor(baseCount * sparkScale + 0.5))
	local color = if isCharacterHit then Color3.fromRGB(220, 48, 48) else Color3.fromRGB(255, 200, 72)

	for i = 1, count do
		local spark = Instance.new("Part")
		spark.Name = "PistolSpark"
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.CanTouch = false
		spark.CastShadow = false
		spark.Material = Enum.Material.Neon
		spark.Color = color
		local baseSize = if isCharacterHit then 0.11 else 0.08
		spark.Size = Vector3.new(baseSize, baseSize, baseSize)

		local scatter = Vector3.new(
			math.random() * 0.45 - 0.225,
			math.random() * 0.45 - 0.225,
			math.random() * 0.45 - 0.225
		)
		local startPos = hitPoint + normal * 0.06
		spark.Position = startPos
		spark.Parent = Workspace

		TweenService:Create(spark, TweenInfo.new(0.14 + i * 0.025, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = startPos + normal * 0.35 + scatter * 1.4,
			Transparency = 1,
			Size = Vector3.new(0.01, 0.01, 0.01),
		}):Play()
		Debris:AddItem(spark, 0.32)
	end
end

-- Multi-layer muzzle flash: bright core + crossed star fins + dynamic PointLight + quick expanding gunsmoke puff
local function spawnMuzzleFlash(muzzlePos: Vector3, shotDir: Vector3, scale: number?)
	local s = math.clamp(scale or 1.0, 0.65, 2.0)
	local dir = if shotDir.Magnitude > 1e-4 then shotDir.Unit else Vector3.new(0, 0, -1)
	local roll = math.random() * math.pi * 2.0
	local baseCF = CFrame.lookAt(muzzlePos + dir * (0.14 * s), muzzlePos + dir * (1.2 + 0.14 * s)) * CFrame.Angles(0, 0, roll)

	local core = Instance.new("Part")
	core.Name = "MuzzleFlashCore"
	core.Shape = Enum.PartType.Ball
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Material = Enum.Material.Neon
	core.Color = Color3.fromRGB(255, 246, 178)
	core.Size = Vector3.new(0.42 * s, 0.42 * s, 0.52 * s)
	core.CFrame = baseCF
	core.Parent = Workspace

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 198, 96)
	light.Range = 13.0 * s
	light.Brightness = 3.8 * s
	light.Shadows = false
	light.Parent = core

	TweenService:Create(core, TweenInfo.new(0.065, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.05, 0.05, 0.05),
	}):Play()
	TweenService:Create(light, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()
	Debris:AddItem(core, 0.09)

	-- Crossed orange-yellow star fins aligned along barrel axis
	for finIdx = 0, 1 do
		local fin = Instance.new("Part")
		fin.Name = "MuzzleFlashFin"
		fin.Anchored = true
		fin.CanCollide = false
		fin.CanQuery = false
		fin.CanTouch = false
		fin.CastShadow = false
		fin.Material = Enum.Material.Neon
		fin.Color = Color3.fromRGB(255, 166, 52)
		fin.Size = Vector3.new(0.11 * s, 0.78 * s, 0.72 * s)
		fin.CFrame = baseCF * CFrame.Angles(0, 0, finIdx * math.pi * 0.5) * CFrame.new(0, 0, -0.18 * s)
		fin.Parent = Workspace

		TweenService:Create(fin, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
			Size = Vector3.new(0.02, 1.05 * s, 0.95 * s),
		}):Play()
		Debris:AddItem(fin, 0.08)
	end

	-- Fast fading muzzle smoke puff
	local smoke = Instance.new("Part")
	smoke.Name = "MuzzleSmokePuff"
	smoke.Shape = Enum.PartType.Ball
	smoke.Anchored = true
	smoke.CanCollide = false
	smoke.CanQuery = false
	smoke.CanTouch = false
	smoke.CastShadow = false
	smoke.Material = Enum.Material.SmoothPlastic
	smoke.Color = Color3.fromRGB(210, 214, 220)
	smoke.Transparency = 0.58
	smoke.Size = Vector3.new(0.24 * s, 0.24 * s, 0.24 * s)
	smoke.CFrame = CFrame.new(muzzlePos + dir * (0.24 * s))
	smoke.Parent = Workspace

	TweenService:Create(smoke, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.95 * s, 0.95 * s, 0.95 * s),
		Position = muzzlePos + dir * (1.15 * s) + Vector3.new(0, 0.35, 0),
	}):Play()
	Debris:AddItem(smoke, 0.25)
end

-- Eject a small spinning brass/red shell casing from the right side of the receiver ejection port
local function spawnShellCasing(tool: Tool, weaponId: string)
	local framePart = tool:FindFirstChild("Frame")
	local handlePart = tool:FindFirstChild("Handle")
	local receiver = framePart or handlePart
	if not receiver or not receiver:IsA("BasePart") then
		return
	end
	local isShotgun = weaponId == "BlockShotgun"
	local isHeavySniper = weaponId == "HeavySniper"
	local shell = Instance.new("Part")
	shell.Name = "EjectedShell"
	shell.Shape = Enum.PartType.Cylinder
	shell.Size = if isHeavySniper
		then Vector3.new(0.36, 0.095, 0.095)
		elseif isShotgun then Vector3.new(0.28, 0.11, 0.11)
		else Vector3.new(0.18, 0.07, 0.07)
	shell.Color = if isShotgun then Color3.fromRGB(186, 36, 36) else Color3.fromRGB(222, 184, 78)
	shell.Material = Enum.Material.Metal
	shell.Anchored = false
	shell.CanCollide = true
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	local portOffset = if framePart ~= nil
		then CFrame.new(0.24, 0.12, 0.05)
		elseif isHeavySniper then CFrame.new(0.22, 0.50, -0.46)
		elseif isShotgun then CFrame.new(0.17, 0.40, -0.38)
		elseif weaponId == "BlockSMG" then CFrame.new(0.22, 0.56, -0.62)
		else CFrame.new(0.18, 0.60, -0.36)
	shell.CFrame = receiver.CFrame * portOffset
	shell.Parent = Workspace

	local ejectDir = receiver.CFrame.RightVector * (5.5 + math.random() * 2.5)
		+ Vector3.new(0, 4.2 + math.random() * 1.8, 0)
		- receiver.CFrame.LookVector * (1.2 + math.random() * 1.0)
	shell.AssemblyLinearVelocity = ejectDir
	shell.AssemblyAngularVelocity = Vector3.new(
		(math.random() * 2 - 1) * 28,
		(math.random() * 2 - 1) * 28,
		(math.random() * 2 - 1) * 28
	)
	Debris:AddItem(shell, 2.2)
end

-- Physical falling empty magazine prop ejected from grip/magwell on MagOut
local function spawnDroppedMagazine(tool: Tool, weaponId: string)
	local handlePart = tool:FindFirstChild("Handle")
	if not handlePart or not handlePart:IsA("BasePart") then
		return
	end
	local isSmgOrRifle = weaponId == "BlockSMG" or weaponId == "FrontierRifle" or weaponId == "HeavySniper"
	local mag = Instance.new("Part")
	mag.Name = "DroppedMagazine"
	mag.Size = if weaponId == "HeavySniper"
		then Vector3.new(0.28, 0.62, 0.56)
		elseif weaponId == "FrontierRifle" then Vector3.new(0.24, 0.88, 0.42)
		elseif isSmgOrRifle then Vector3.new(0.22, 1.02, 0.28)
		else Vector3.new(0.20, 0.70, 0.25)
	mag.Color = Color3.fromRGB(36, 40, 48)
	mag.Material = Enum.Material.Metal
	mag.Anchored = false
	mag.CanCollide = true
	mag.CanQuery = false
	mag.CanTouch = false
	mag.CastShadow = false
	mag.Massless = false
	local dropOffset = if isSmgOrRifle
		then CFrame.new(0.0, -0.24, -0.82) * CFrame.Angles(math.rad(16.0), 0.0, 0.0)
		else CFrame.new(0.0, -0.34, 0.06)
	mag.CFrame = handlePart.CFrame * dropOffset
	mag.Parent = Workspace

	local floorPlate = Instance.new("Part")
	floorPlate.Name = "MagBasePlate"
	floorPlate.Size = Vector3.new(mag.Size.X + 0.03, 0.08, mag.Size.Z + 0.03)
	floorPlate.Color = Color3.fromRGB(194, 152, 62)
	floorPlate.Material = Enum.Material.Metal
	floorPlate.Anchored = false
	floorPlate.CanCollide = false
	floorPlate.CanQuery = false
	floorPlate.CanTouch = false
	floorPlate.CastShadow = false
	floorPlate.Massless = true
	floorPlate.CFrame = mag.CFrame * CFrame.new(0.0, -mag.Size.Y * 0.5, 0.0)
	floorPlate.Parent = mag
	local plateWeld = Instance.new("WeldConstraint")
	plateWeld.Part0 = mag
	plateWeld.Part1 = floorPlate
	plateWeld.Parent = floorPlate

	local hCF = handlePart.CFrame
	local baseVel = handlePart.AssemblyLinearVelocity * 0.55
	mag.AssemblyLinearVelocity = baseVel
		- hCF.UpVector * (4.2 + math.random() * 1.4)
		- hCF.RightVector * (1.4 + math.random() * 1.0)
		+ hCF.LookVector * (0.6 + math.random() * 0.8)
	mag.AssemblyAngularVelocity = Vector3.new(
		(math.random() * 2.0 - 1.0) * 9.0,
		(math.random() * 2.0 - 1.0) * 7.0,
		(math.random() * 2.0 - 1.0) * 9.0
	)
	Debris:AddItem(mag, 4.0)
end


return {
	spawnTracer = spawnTracer,
	spawnHitSparks = spawnHitSparks,
	spawnMuzzleFlash = spawnMuzzleFlash,
	spawnShellCasing = spawnShellCasing,
	spawnDroppedMagazine = spawnDroppedMagazine,
}
```

### `src/client/PistolClient/init.luau` (1551 lines)

```luau
--!strict

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UserGameSettings = UserSettings():GetService("UserGameSettings")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local SurvivalClientFolder = script.Parent:WaitForChild("survival")
local SwordAudioClient = require(SurvivalClientFolder:WaitForChild("SwordAudioClient"))
local PerformanceTierClient = require(script.Parent:WaitForChild("ui"):WaitForChild("PerformanceTierClient"))

type RemoteBundle = CharacterRemotes.RemoteBundle

local ATTR = SurvivalTypes.Attributes
-- Stamped by server LimbHealthService.DownedStateAttribute ("None" | "Crawl" | "AgonyCurl")
local DOWNED_STATE_ATTRIBUTE = "SurvivalDownedState"
local RIGHT_ARM_NAMES = { "RightUpperArm", "RightLowerArm", "RightHand" }
local LEFT_ARM_NAMES = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }
local LEFT_ARM_TRAUMA_SLOW = 1.45
local WALK_SETTLED_SPEED_MAX = 9.6
-- Server ammo acks that arrive later than this after our last shot are treated as authoritative (reload refill)
local AMMO_ACK_GRACE_SEC = 0.35

export type PistolClientOptions = {
	OnNpcHit: ((npcModel: Model) -> ())?,
	OnAimLockChanged: ((active: boolean) -> ())?,
	OnAdsChanged: ((active: boolean) -> ())?,
	OnTriggerChanged: ((active: boolean) -> ())?,
	OnRemoteWeaponFired: ((shooterChar: Model, weaponId: string, shotDir: Vector3) -> ())?,
	OnZoomWheel: ((deltaSteps: number) -> ())?,
	OnRecoilKick: ((
		pitchRad: number,
		yawRad: number,
		shakeStrength: number?,
		fovPunchDeg: number?,
		bodyRecoil: number?,
		weaponId: string?
	) -> ())?,
	OnWeaponEquipped: ((weaponId: string) -> ())?,
	OnReloadStarted: ((weaponId: string, reloadTimeSec: number) -> ())?,
	OnReloadCancelled: (() -> ())?,
	OnAimPitchUpdated: ((pitchRad: number?) -> ())?,
	CanCameraRotateCharacter: (() -> boolean)?,
}

export type PistolClient = {
	IsAimLocked: (self: PistolClient) -> boolean,
	SetTouchFireHeld: (self: PistolClient, held: boolean) -> (),
	ToggleTouchAds: (self: PistolClient) -> boolean,
	RequestReload: (self: PistolClient) -> (),
	Destroy: (self: PistolClient) -> (),
}

local PistolClient = {}

local localPlayer = Players.LocalPlayer

local function isFreeCursorModifierDown(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) or UserInputService:IsKeyDown(Enum.KeyCode.RightAlt)
end


local ReticleHud = require(script.ReticleHud)
local BallisticFx = require(script.BallisticFx)
local CURVED_ARC_SEG_COUNT = ReticleHud.CURVED_ARC_SEG_COUNT

type ShdScopeWidgets = ReticleHud.ShdScopeWidgets
type ShdCurvedHitVitals = ReticleHud.ShdCurvedHitVitals
type ShdReticleWidgets = ReticleHud.ShdReticleWidgets

local function isLocalShooterBlocked(char: Model): boolean
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return true
	end
	if
		char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
	then
		return true
	end
	local downed = char:GetAttribute(DOWNED_STATE_ATTRIBUTE)
	if typeof(downed) == "string" and downed ~= "None" then
		return true
	end
	if char:GetAttribute("LocalCarvingMonster") == true or char:GetAttribute(ATTR.CarvingMonster) == true then
		return true
	end
	local actorAction = char:GetAttribute(ATTR.DownedActorAction)
	if actorAction == "Revive" or actorAction == "Rob" or actorAction == "Reattach" then
		return true
	end
	local medEndsAt = char:GetAttribute(ATTR.MedicalActionEndsAt)
	if typeof(medEndsAt) == "number" and Workspace:GetServerTimeNow() < medEndsAt then
		local medSeq = char:GetAttribute(ATTR.MedicalActionSeq)
		local cancelledSeq = char:GetAttribute("LocalMedicalCancelledSeq")
		if typeof(medSeq) ~= "number" or medSeq ~= cancelledSeq then
			return true
		end
	end
	for _, partName in RIGHT_ARM_NAMES do
		local part = char:FindFirstChild(partName)
		if part and part:GetAttribute("LimbSevered") == true then
			return true
		end
	end
	return false
end

local function isLeftArmSevered(char: Model): boolean
	for _, partName in LEFT_ARM_NAMES do
		local part = char:FindFirstChild(partName)
		if part and part:GetAttribute("LimbSevered") == true then
			return true
		end
	end
	return false
end

local function readClientArmRatio(char: Model?, attrName: string, armNames: { string }): number
	if not char then
		return 1.0
	end
	local raw = char:GetAttribute(attrName)
	if typeof(raw) == "number" and raw == raw then
		return math.clamp(raw, 0.0, 1.0)
	end
	local worst = 1.0
	for _, pName in armNames do
		local part = char:FindFirstChild(pName)
		if part and part:IsA("BasePart") then
			if part:GetAttribute("LimbSevered") == true then
				return 0.0
			end
			local hp = part:GetAttribute("LimbHealth")
			local maxHp = part:GetAttribute("LimbMaxHealth")
			if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0 then
				worst = math.min(worst, math.clamp(hp / maxHp, 0.0, 1.0))
			end
		end
	end
	return worst
end

local function readReserveAmmoForStats(stats: WeaponConfig.WeaponStats): number
	if localPlayer:GetAttribute("BackpackManagedLoadout") ~= true then
		return stats.MagSize
	end
	local raw = localPlayer:GetAttribute(BackpackConfig.GetReserveAttrName(stats.AmmoType))
	return if typeof(raw) == "number" and raw == raw then math.max(0, math.floor(raw)) else 0
end

-- Lazy lookup keeps PistolClient free of extra wiring; returns nil until the survival server has created its remotes
local function findReloadRemote(): RemoteEvent?
	local folder = ReplicatedStorage:FindFirstChild(SurvivalRemotes.FolderName)
	if not folder then
		return nil
	end
	local remote = folder:FindFirstChild(SurvivalRemotes.Names.ReloadRequest)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

local function resolveClientMuzzlePos(tool: Tool, fallback: Vector3): Vector3
	local att = tool:FindFirstChild("MuzzlePoint", true)
	if att and att:IsA("Attachment") then
		return att.WorldPosition
	end
	local barrelPart = tool:FindFirstChild("BarrelTip")
		or tool:FindFirstChild("Frame")
		or tool:FindFirstChild("Handle")
	if barrelPart and barrelPart:IsA("BasePart") then
		return barrelPart.Position
	end
	return fallback
end

function PistolClient.new(remotes: RemoteBundle, optionsOrCallback: (PistolClientOptions | ((npcModel: Model) -> ()))?): PistolClient
	local options: PistolClientOptions = if typeof(optionsOrCallback) == "function"
		then { OnNpcHit = optionsOrCallback }
		elseif typeof(optionsOrCallback) == "table" then optionsOrCallback :: PistolClientOptions
		else {}

	local reticle = ReticleHud.buildCenterAimDot()
	local aimGui = reticle.Gui
	local aimDot = reticle.CenterPip
	local reticleBloomExtra = 0.0
	local currentTickGap = 13.0
	aimGui.Parent = localPlayer:WaitForChild("PlayerGui")
	SwordAudioClient.Preload()

	local connections: { RBXScriptConnection } = {}
	local charConnections: { RBXScriptConnection } = {}
	local equippedTool: Tool? = nil
	local isMouseLockApplied = false
	local isAdsHeld = false
	local isTriggerHeld = false
	local autoFireGen = 0
	local canFire = true
	local hitConfirmSeq = 0
	local lastLocalFireAt = 0.0
	local lastFastMoveAt = -10.0
	local lastRemoteFlashAt = 0.0
	local lockBindingName = "AJU_PistolCameraLock_" .. tostring(math.floor(os.clock() * 1000)) .. "_" .. tostring(math.random(1000, 9999))
	local isLockBound = false
	local predictedAmmo: number? = nil
	local lastReloadRequestAt = 0.0
	local reloadToken = 0
	local wasToolReloading = false
	local reloadStartedAt = 0.0
	local reloadExpectedDur = 0.0
	local shotPumpToken = 0
	local boltCycleStartedAt = 0.0
	local boltCycleDuration = 0.0
	local lastDryFireAt = 0.0
	local scopeZoomActive = false
	local scopePartsHidden = false
	local hiddenScopeParts: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local prevVitalHpRatio = -1.0
	local prevLimbHpSum = -1.0
	local adsHitVitalsUntil = 0.0
	local lastRangePollAt = 0.0
	local cachedScopeRangeText = "RNG // ---m"
	local cachedScopeTargetTag = ""
	local cachedScopeWeakHover = false
	local impactGateByShooter: { [Instance]: { At: number, Prio: number } } = setmetatable({}, { __mode = "k" }) :: any
	local toolAttrConnections: { RBXScriptConnection } = {}

	-- Track every hidden BasePart in a weak set so unequipping a Tool to Backpack while scoped still restores its mesh visibility
	local function setScopeCharacterHidden(hidden: boolean)
		if not hidden then
			if scopePartsHidden or next(hiddenScopeParts) ~= nil then
				scopePartsHidden = false
				for part in hiddenScopeParts do
					if part and part.Parent and part:FindFirstAncestorWhichIsA("Tool") == nil then
						part.LocalTransparencyModifier = 0.0
					end
				end
				table.clear(hiddenScopeParts)
			end
			-- Also clear any residual LocalTransparencyModifier left by Roblox TransparencyController after fast quickscope
			local char = localPlayer.Character
			if char then
				for _, desc in char:GetDescendants() do
					if desc:IsA("BasePart") and desc.LocalTransparencyModifier > 0.01 and desc:FindFirstAncestorWhichIsA("Tool") == nil then
						desc.LocalTransparencyModifier = 0.0
					end
				end
			end
			return
		end
		scopePartsHidden = true
		local char = localPlayer.Character
		if not char then
			return
		end
		for _, desc in char:GetDescendants() do
			if desc:IsA("BasePart") then
				desc.LocalTransparencyModifier = 1.0
				hiddenScopeParts[desc] = true
			end
		end
	end

	local function setDirectScopeActive(active: boolean, defaultFov: number?)
		local rawBlend = localPlayer:GetAttribute("ShdScopeBlend")
		local scopeBlend = if typeof(rawBlend) == "number" then rawBlend else 0.0
		local hideMesh = active or scopeBlend > 0.35

		if scopeZoomActive == active then
			setScopeCharacterHidden(hideMesh)
			return
		end
		scopeZoomActive = active
		localPlayer:SetAttribute("ShdScopeZoomActive", active)
		if active and defaultFov ~= nil then
			localPlayer:SetAttribute("ShdScopeTargetFov", defaultFov)
		end
		if not active then
			localPlayer:SetAttribute("ShdHoldingBreath", false)
		end
		reticle.Scope.Root.Visible = active
		reticle.Ticks.Top.Visible = not active
		reticle.Ticks.Bottom.Visible = not active
		reticle.Ticks.Left.Visible = not active
		reticle.Ticks.Right.Visible = not active
		setScopeCharacterHidden(hideMesh)
		SwordAudioClient.PlayScopeZoom(active)
	end

	local function resolveGunAudioPos(tool: Tool): Vector3?
		local h = tool:FindFirstChild("Handle")
		if h and h:IsA("BasePart") then
			return h.Position
		end
		return nil
	end

	local function readToolAmmo(tool: Tool): number?
		local raw = tool:GetAttribute(ATTR.AmmoInMag)
		if typeof(raw) == "number" and raw == raw then
			return math.max(0, math.floor(raw))
		end
		return nil
	end

	local function cancelActiveReloadEffects(notifyCancelled: boolean)
		reloadToken += 1
		local hadReload = wasToolReloading
		wasToolReloading = false
		if notifyCancelled and hadReload and options.OnReloadCancelled then
			options.OnReloadCancelled()
		end
	end

	local function startReloadEffects(tool: Tool)
		reloadToken += 1
		local myTok = reloadToken
		wasToolReloading = true
		local stats = WeaponConfig.ReadFromTool(tool)
		local wId = stats.WeaponId
		local rawEffDur = tool:GetAttribute("ActiveReloadDuration")
		local relDur = if typeof(rawEffDur) == "number" and rawEffDur == rawEffDur and rawEffDur > 0.3
			then rawEffDur
			else math.max(stats.ReloadTime, 0.45)
		reloadStartedAt = os.clock()
		reloadExpectedDur = relDur

		if options.OnReloadStarted then
			options.OnReloadStarted(wId, relDur)
		end

		local function scheduleBeat(delaySec: number, fn: () -> ())
			task.delay(delaySec, function()
				if reloadToken ~= myTok or equippedTool ~= tool or tool:GetAttribute(ATTR.IsReloading) ~= true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				fn()
			end)
		end

		if wId == "BlockShotgun" then
			local scale = relDur / 2.40
			scheduleBeat(0.52 * scale, function()
				SwordAudioClient.PlayGunShellInsert(resolveGunAudioPos(tool))
			end)
			scheduleBeat(1.04 * scale, function()
				SwordAudioClient.PlayGunShellInsert(resolveGunAudioPos(tool))
			end)
			scheduleBeat(1.56 * scale, function()
				SwordAudioClient.PlayGunShellInsert(resolveGunAudioPos(tool))
			end)
			scheduleBeat(1.96 * scale, function()
				SwordAudioClient.PlayShotgunPumpBack(resolveGunAudioPos(tool))
			end)
			scheduleBeat(2.14 * scale, function()
				SwordAudioClient.PlayShotgunPumpForward(resolveGunAudioPos(tool))
			end)
		elseif wId == "HeavySniper" then
			local scale = relDur / 2.65
			scheduleBeat(0.32 * scale, function()
				SwordAudioClient.PlayGunMagOut(resolveGunAudioPos(tool))
				BallisticFx.spawnDroppedMagazine(tool, "HeavySniper")
			end)
			scheduleBeat(1.34 * scale, function()
				SwordAudioClient.PlayGunMagIn(resolveGunAudioPos(tool), "BlockSMG")
			end)
			scheduleBeat(1.88 * scale, function()
				SwordAudioClient.PlaySniperBoltOpen(resolveGunAudioPos(tool))
			end)
			scheduleBeat(2.22 * scale, function()
				SwordAudioClient.PlaySniperBoltClose(resolveGunAudioPos(tool))
			end)
		elseif wId == "BlockSMG" or wId == "FrontierRifle" then
			local baseDur = if wId == "FrontierRifle" then 2.15 else 1.95
			local scale = relDur / baseDur
			scheduleBeat(0.28 * scale, function()
				SwordAudioClient.PlayGunMagOut(resolveGunAudioPos(tool))
				BallisticFx.spawnDroppedMagazine(tool, wId)
			end)
			scheduleBeat(1.08 * scale, function()
				SwordAudioClient.PlayGunMagIn(resolveGunAudioPos(tool), "BlockSMG")
			end)
			scheduleBeat(1.52 * scale, function()
				SwordAudioClient.PlayGunSlideRack(resolveGunAudioPos(tool), true)
			end)
		else
			local scale = relDur / 1.55
			scheduleBeat(0.24 * scale, function()
				SwordAudioClient.PlayGunMagOut(resolveGunAudioPos(tool))
				BallisticFx.spawnDroppedMagazine(tool, "BlockPistol")
			end)
			scheduleBeat(0.88 * scale, function()
				SwordAudioClient.PlayGunMagIn(resolveGunAudioPos(tool), "BlockPistol")
			end)
			scheduleBeat(1.22 * scale, function()
				SwordAudioClient.PlayGunSlideRack(resolveGunAudioPos(tool), false)
			end)
		end
	end

	local function clearToolAttrConnections()
		for _, conn in toolAttrConnections do
			conn:Disconnect()
		end
		table.clear(toolAttrConnections)
	end

	-- Predict magazine locally so full-auto never shows phantom muzzle flashes while server decrements are in flight
	local function bindToolAmmo(tool: Tool?)
		clearToolAttrConnections()
		cancelActiveReloadEffects(true)
		shotPumpToken += 1
		predictedAmmo = if tool then readToolAmmo(tool) else nil
		if not tool then
			return
		end
		table.insert(
			toolAttrConnections,
			tool:GetAttributeChangedSignal(ATTR.AmmoInMag):Connect(function()
				local serverAmmo = readToolAmmo(tool)
				local current = predictedAmmo
				if
					serverAmmo == nil
					or current == nil
					or serverAmmo <= current
					or (os.clock() - lastLocalFireAt) > AMMO_ACK_GRACE_SEC
				then
					predictedAmmo = serverAmmo
				end
			end)
		)
		table.insert(
			toolAttrConnections,
			tool:GetAttributeChangedSignal(ATTR.IsReloading):Connect(function()
				if tool:GetAttribute(ATTR.IsReloading) == true then
					if not wasToolReloading then
						startReloadEffects(tool)
					end
				else
					predictedAmmo = readToolAmmo(tool)
					local endedEarly = wasToolReloading and (os.clock() - reloadStartedAt) < (reloadExpectedDur * 0.80)
					cancelActiveReloadEffects(endedEarly)
				end
			end)
		)
		table.insert(
			toolAttrConnections,
			tool:GetAttributeChangedSignal("LastTacticalTopUpSeq"):Connect(function()
				predictedAmmo = readToolAmmo(tool)
				SwordAudioClient.PlayTacticalTopUp(resolveGunAudioPos(tool))
			end)
		)
		if tool:GetAttribute(ATTR.IsReloading) == true then
			startReloadEffects(tool)
		end
	end

	-- Returns (canFireNow, shouldRequestReload)
	local function checkFireAllowed(tool: Tool): (boolean, boolean)
		local char = localPlayer.Character
		if not char or isLocalShooterBlocked(char) then
			return false, false
		end
		if tool:GetAttribute(ATTR.IsReloading) == true then
			return false, false
		end
		local stats = WeaponConfig.ReadFromTool(tool)
		if stats.TwoHandedLongGun and isLeftArmSevered(char) then
			return false, false
		end
		local ammo = predictedAmmo
		if ammo == nil then
			ammo = readToolAmmo(tool)
		end
		if localPlayer:GetAttribute("DevInfiniteAmmo") == true then
			return true, false
		end
		if ammo ~= nil and ammo <= 0 then
			return false, true
		end
		return true, false
	end

	local function clearTriggerHeld()
		if isTriggerHeld then
			isTriggerHeld = false
			localPlayer:SetAttribute("ShdTriggerHeld", false)
			if options.OnTriggerChanged then
				options.OnTriggerChanged(false)
			end
		elseif localPlayer:GetAttribute("ShdTriggerHeld") == true then
			localPlayer:SetAttribute("ShdTriggerHeld", false)
		end
		autoFireGen += 1
	end

	local function clearAdsHeld()
		setDirectScopeActive(false, nil)
		if isAdsHeld then
			isAdsHeld = false
			localPlayer:SetAttribute("ShdIsAiming", false)
			if options.OnAdsChanged then
				options.OnAdsChanged(false)
			end
		elseif localPlayer:GetAttribute("ShdIsAiming") == true then
			localPlayer:SetAttribute("ShdIsAiming", false)
		end
	end

	local function requestReload(tool: Tool)
		local char = localPlayer.Character
		if not char or tool.Parent ~= char or isLocalShooterBlocked(char) then
			return
		end
		if tool:GetAttribute(ATTR.IsReloading) == true then
			return
		end
		local stats = WeaponConfig.ReadFromTool(tool)
		if stats.TwoHandedLongGun and isLeftArmSevered(char) then
			return
		end
		local ammo = predictedAmmo or readToolAmmo(tool) or stats.MagSize
		if ammo >= stats.MagSize then
			return
		end
		local now = os.clock()
		local infAmmoNow = localPlayer:GetAttribute("DevInfiniteAmmo") == true
		local minCooldown = if not infAmmoNow and readReserveAmmoForStats(stats) <= 0 then 1.1 else 0.3
		if now - lastReloadRequestAt < minCooldown then
			return
		end
		local remote = findReloadRemote()
		if not remote then
			return
		end
		lastReloadRequestAt = now
		localPlayer:SetAttribute("ShdReloadPendingUntil", now + 0.45)
		clearTriggerHeld()
		if stats.DirectScope or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled) then
			clearAdsHeld()
		end
		remote:FireServer()
	end

	local function pulseReticleBloom(shakeStrength: number)
		reticleBloomExtra = math.clamp(reticleBloomExtra + 5.0 + shakeStrength * 11.0, 4.0, 22.0)
	end

	local function flashHitConfirm(isHeadshot: boolean?)
		hitConfirmSeq += 1
		local seq = hitConfirmSeq
		local hitCol = if isHeadshot then Color3.fromRGB(244, 63, 78) else Color3.fromRGB(255, 106, 0)
		aimDot.BackgroundColor3 = hitCol
		for _, ht in reticle.HitTicks do
			ht.BackgroundColor3 = hitCol
			ht.BackgroundTransparency = 0.0
		end
		task.delay(0.15, function()
			if hitConfirmSeq == seq and aimGui.Parent then
				aimDot.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
				for _, ht in reticle.HitTicks do
					TweenService:Create(ht, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						BackgroundTransparency = 1.0,
					}):Play()
				end
			end
		end)
	end

	local savedShiftLockBeforeGun = false

	local function releaseMouseLock(forceFreeCursor: boolean?)
		clearTriggerHeld()
		clearAdsHeld()
		prevVitalHpRatio = -1.0
		prevLimbHpSum = -1.0
		if not isMouseLockApplied then
			localPlayer:SetAttribute("ShdIsAiming", false)
			aimGui.Enabled = false
			return
		end
		isMouseLockApplied = false
		localPlayer:SetAttribute("ShdIsAiming", false)
		aimGui.Enabled = false
		if savedShiftLockBeforeGun and forceFreeCursor ~= true then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
			UserGameSettings.RotationType = Enum.RotationType.CameraRelative
		else
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			UserGameSettings.RotationType = Enum.RotationType.MovementRelative
		end
		if options.OnAimPitchUpdated then
			options.OnAimPitchUpdated(nil)
		end
		if options.OnAimLockChanged then
			options.OnAimLockChanged(false)
		end
	end

	-- Enforce LockCenter and hide system cursor while GTA V shoulder camera is active
	local function stepMouseLock(dt: number)
		if not equippedTool then
			releaseMouseLock(false)
			return
		end

		local temporarilyUnlocked = GuiService.MenuIsOpen
			or UserInputService:GetFocusedTextBox() ~= nil
			or isFreeCursorModifierDown()
			or localPlayer:GetAttribute("ShdTerminalOpen") == true
			or localPlayer:GetAttribute("ShdModalOpen") == true

		if temporarilyUnlocked then
			releaseMouseLock(true)
			return
		end

		local allowCamRotate = if options.CanCameraRotateCharacter then options.CanCameraRotateCharacter() else true
		local isPureTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

		if not isPureTouch then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
		end
		aimGui.Enabled = true
		localPlayer:SetAttribute("ShdIsAiming", isAdsHeld)

		-- Animate SHD 4-tick reticle spread + RMB Aim / Reload micro vertical gauge
		local toolNow = equippedTool :: Tool
		local statsNow = WeaponConfig.ReadFromTool(toolNow)
		local charNow = localPlayer.Character
		local hrpNow = if charNow then charNow:FindFirstChild("HumanoidRootPart") else nil
		local moveSpd = if hrpNow and hrpNow:IsA("BasePart")
			then Vector3.new(hrpNow.AssemblyLinearVelocity.X, 0, hrpNow.AssemblyLinearVelocity.Z).Magnitude
			else 0.0
		local baseGap = if statsNow.WeaponId == "BlockShotgun"
			then (if isAdsHeld then 13.0 else 20.0)
			elseif statsNow.WeaponId == "BlockSMG" then (if isAdsHeld then 7.5 else 13.5)
			elseif statsNow.WeaponId == "FrontierRifle" then (if isAdsHeld then 4.2 else 9.8)
			else (if isAdsHeld then 6.0 else 11.5)
		local safeDt = math.clamp(if typeof(dt) == "number" then dt else 0.016, 0.001, 0.1)
		local stepClock = os.clock()
		if moveSpd > WALK_SETTLED_SPEED_MAX then
			lastFastMoveAt = stepClock
		end
		local settleSec = math.max(0.08, statsNow.FocusSettleSec)
		local sinceFast = stepClock - lastFastMoveAt
		local focusUnsettled = if moveSpd > WALK_SETTLED_SPEED_MAX
			then math.clamp((moveSpd - WALK_SETTLED_SPEED_MAX) / 8.5, 0.25, 1.25)
			elseif sinceFast < settleSec then (1.0 - sinceFast / settleSec) * 0.85
			else 0.0
		local rightArmR = readClientArmRatio(charNow, ATTR.RightArmHealthRatio, RIGHT_ARM_NAMES)
		local leftArmR = readClientArmRatio(charNow, ATTR.LeftArmHealthRatio, LEFT_ARM_NAMES)
		local rawStamCur = if charNow then charNow:GetAttribute(ATTR.DuelStamina) else nil
		local lowStamGap = if typeof(rawStamCur) == "number" and rawStamCur < 30.0
			then ((30.0 - math.max(0.0, rawStamCur)) / 30.0) * 5.0
			else 0.0
		local armTraumaGap = (if rightArmR < 0.65 then ((0.65 - rightArmR) / 0.65) * 6.0 else 0.0)
			+ (if statsNow.TwoHandedLongGun and leftArmR < 0.50 then ((0.50 - leftArmR) / 0.50) * 4.5 else 0.0)
		local focusSpreadPx = focusUnsettled * math.clamp(statsNow.MoveSpreadAddDeg * 2.4, 2.5, 11.0)
		local targetGap = baseGap + focusSpreadPx + armTraumaGap + lowStamGap + reticleBloomExtra
		currentTickGap += (targetGap - currentTickGap) * (1.0 - math.exp(-20.0 * safeDt))
		reticleBloomExtra = math.max(0.0, reticleBloomExtra - 62.0 * safeDt)

		local g = math.floor(currentTickGap + 0.5)
		reticle.Ticks.Top.Position = UDim2.new(0.5, 0, 0.5, -g)
		reticle.Ticks.Bottom.Position = UDim2.new(0.5, 0, 0.5, g)
		reticle.Ticks.Left.Position = UDim2.new(0.5, -g, 0.5, 0)
		reticle.Ticks.Right.Position = UDim2.new(0.5, g, 0.5, 0)

		local isReloadNow = toolNow:GetAttribute(ATTR.IsReloading) == true
		local shooterBlockedNow = charNow == nil or isLocalShooterBlocked(charNow)
		local isSprintingNow = charNow ~= nil and charNow:GetAttribute(ATTR.IsSprinting) == true
		if isAdsHeld and (shooterBlockedNow or isSprintingNow or (isReloadNow and statsNow.DirectScope)) then
			clearAdsHeld()
		end
		local wantsDirectScope = isAdsHeld
			and statsNow.DirectScope
			and not isReloadNow
			and not shooterBlockedNow
			and not isSprintingNow
		setDirectScopeActive(wantsDirectScope, statsNow.ScopeFov)

		local now = os.clock()
		local camera = Workspace.CurrentCamera

		-- Suppress waist hologram clutter during ADS while revealing the left-side curved arc only on active damage or bleeding
		local curHpRatio = 1.0
		local isBleedingNow = false
		local curLimbSum = 0.0
		if charNow then
			local vitAttr = charNow:GetAttribute(LimbConfig.VitalityRatioAttribute)
			local humNow = charNow:FindFirstChildOfClass("Humanoid")
			curHpRatio = if typeof(vitAttr) == "number"
				then math.clamp(vitAttr, 0.0, 1.0)
				elseif humNow and humNow.MaxHealth > 0 then math.clamp(humNow.Health / humNow.MaxHealth, 0.0, 1.0)
				else 1.0
			isBleedingNow = charNow:GetAttribute(LimbConfig.IsBleedingAttribute) == true
			for _, childPart in charNow:GetChildren() do
				if childPart:IsA("BasePart") then
					local lh = childPart:GetAttribute("LimbHealth")
					if typeof(lh) == "number" and lh == lh then
						curLimbSum += math.max(0.0, lh)
					end
				end
			end
			if prevVitalHpRatio >= 0.0 and (curHpRatio < prevVitalHpRatio - 0.003 or curLimbSum < prevLimbHpSum - 0.25) then
				adsHitVitalsUntil = now + 2.8
			end
			prevVitalHpRatio = curHpRatio
			prevLimbHpSum = curLimbSum
		end

		local showCurvedHit = isAdsHeld and ((now < adsHitVitalsUntil) or isBleedingNow or (curHpRatio <= 0.30))
		reticle.CurvedHit.Root.Visible = showCurvedHit
		if showCurvedHit then
			local critBlink = (0.5 + 0.5 * math.sin(now * 10.0)) > 0.35
			local isCrit = isBleedingNow or curHpRatio < 0.35
			local activeArcCol = if isCrit then Color3.fromRGB(248, 68, 82) else Color3.fromRGB(255, 112, 12)
			local dimArcCol = Color3.fromRGB(16, 22, 32)
			local litCount = math.clamp(math.ceil(curHpRatio * CURVED_ARC_SEG_COUNT - 0.02), if curHpRatio > 0.01 then 1 else 0, CURVED_ARC_SEG_COUNT)
			for idx, seg in reticle.CurvedHit.Segments do
				if idx <= litCount then
					seg.BackgroundColor3 = activeArcCol
					seg.BackgroundTransparency = if isCrit and not critBlink then 0.35 else 0.02
				else
					seg.BackgroundColor3 = dimArcCol
					seg.BackgroundTransparency = 0.45
				end
			end
			reticle.CurvedHit.HpLbl.Text = string.format("%d%%", math.clamp(math.floor(curHpRatio * 100 + 0.5), 0, 100))
			reticle.CurvedHit.HpLbl.TextColor3 = if isCrit then Color3.fromRGB(248, 68, 82) else Color3.fromRGB(255, 255, 255)
			reticle.CurvedHit.TagLbl.Text = if isBleedingNow then "BLEED" else "HIT"
			reticle.CurvedHit.TagLbl.TextColor3 = activeArcCol
		end

		-- Keep scope lens aperture, breath-hold prompt, and ballistic rangefinder synced with live viewport and target state
		if wantsDirectScope and camera then
			local viewportSize = camera.ViewportSize
			local overlaySize = reticle.Scope.Root.AbsoluteSize
			local overlayWidth = math.max(1, overlaySize.X)
			local overlayHeight = math.max(1, overlaySize.Y)
			local lensDia = math.floor(math.clamp(math.min(viewportSize.Y * 0.84, viewportSize.X * 0.68), 240, 760))
			if lensDia % 2 == 1 then
				lensDia += 1
			end
			local halfDia = lensDia * 0.5
			local cx = math.floor(overlayWidth * 0.5)
			local cy = math.floor(overlayHeight * 0.5)
			local topH = math.max(0, cy - halfDia)
			local botY = cy + halfDia
			local leftW = math.max(0, cx - halfDia)
			local rightX = cx + halfDia

			reticle.Scope.Lens.Size = UDim2.fromOffset(lensDia, lensDia)
			reticle.Scope.TopMask.Position = UDim2.fromOffset(0, 0)
			reticle.Scope.TopMask.Size = UDim2.new(1, 0, 0, topH)
			reticle.Scope.BotMask.Position = UDim2.fromOffset(0, botY)
			reticle.Scope.BotMask.Size = UDim2.new(1, 0, 0, math.max(0, overlayHeight - botY + 4))
			reticle.Scope.LeftMask.Position = UDim2.fromOffset(0, topH)
			reticle.Scope.LeftMask.Size = UDim2.fromOffset(leftW, lensDia)
			reticle.Scope.RightMask.Position = UDim2.fromOffset(rightX, topH)
			reticle.Scope.RightMask.Size = UDim2.fromOffset(math.max(0, overlayWidth - rightX + 4), lensDia)

			local stamRaw = if charNow then charNow:GetAttribute(ATTR.DuelStamina) else nil
			local hasBreathStam = typeof(stamRaw) ~= "number" or stamRaw > 6.0
			local shiftHeld = (not isPureTouch) and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
			local mobileSteady = localPlayer:GetAttribute("MobileHoldBreath") == true
			local holdingBreathNow = hasBreathStam and (shiftHeld or mobileSteady)
			if (localPlayer:GetAttribute("ShdHoldingBreath") == true) ~= holdingBreathNow then
				localPlayer:SetAttribute("ShdHoldingBreath", holdingBreathNow)
			end

			local magFactor = math.clamp(96.0 / math.max(10.0, statsNow.ScopeFov), 4.0, 9.0)
			reticle.Scope.ZoomLbl.Text = string.format("%.1fX // OPTIC", magFactor)
			reticle.Scope.BreathLbl.Text = if holdingBreathNow
				then "STEADY // LOCKED"
				elseif UserInputService.TouchEnabled then "[STEADY] HOLD BREATH"
				else "[SHIFT] HOLD BREATH"
			reticle.Scope.BreathLbl.TextColor3 = if holdingBreathNow
				then Color3.fromRGB(255, 112, 12)
				else Color3.fromRGB(186, 202, 222)

			if (now - lastRangePollAt) >= 0.07 then
				lastRangePollAt = now
				local vpRay = camera:ViewportPointToRay(viewportSize.X * 0.5, viewportSize.Y * 0.5)
				local rDir = if vpRay.Direction.Magnitude > 1e-4 then vpRay.Direction.Unit else camera.CFrame.LookVector
				local ignore: { Instance } = {}
				if charNow then
					table.insert(ignore, charNow)
					RigUtils.AppendPartyCharactersToIgnore(charNow, ignore)
				end
				local holoStage = Workspace:FindFirstChild("ShdClientHoloStage")
				if holoStage then
					table.insert(ignore, holoStage)
				end
				local rRes, tKind, hitMonsterModel, hitInst, hitLimbName =
					RigUtils.RaycastCombatTarget(vpRay.Origin + rDir * 0.4, rDir * statsNow.MaxRange, ignore)
				if rRes then
					local meters = math.max(1, math.floor((rRes.Position - vpRay.Origin).Magnitude * 0.28 + 0.5))
					cachedScopeRangeText = string.format("RNG // %03dm", meters)
					if tKind == "Humanoid" then
						local isHead = hitLimbName == "Head"
						cachedScopeWeakHover = isHead
						cachedScopeTargetTag = if isHead then "[HEAD // CRIT]" else "[TARGET LOCKED]"
					elseif tKind == "Monster" and hitInst then
						local pName = hitInst.Name
						local isAcid = string.find(pName, "Acid", 1, true) ~= nil
						local isCore = string.find(pName, "Core", 1, true) ~= nil
						local isPlate = string.find(pName, "Plate", 1, true) ~= nil
						local coreExposed = hitMonsterModel == nil or hitMonsterModel:GetAttribute(ATTR.MonsterCoreExposed) ~= false
						cachedScopeWeakHover = (isCore and coreExposed) or isAcid
						cachedScopeTargetTag = if isCore and coreExposed
							then string.format("[WEAKPOINT // %.1fX]", statsNow.WeakpointMult)
							elseif isCore then "[CORE SHIELDED]"
							elseif isAcid then "[ACID SAC // VOLATILE]"
							elseif isPlate then string.format("[ARMOR // TEAR %d]", math.floor(statsNow.TearPower + 0.5))
							else "[HOSTILE BIOMASS]"
					else
						cachedScopeWeakHover = false
						cachedScopeTargetTag = ""
					end
				else
					cachedScopeRangeText = string.format("RNG // >%dm", math.floor(statsNow.MaxRange * 0.28))
					cachedScopeWeakHover = false
					cachedScopeTargetTag = ""
				end
			end
			reticle.Scope.RangeLbl.Text = cachedScopeRangeText
			reticle.Scope.TargetTagLbl.Text = cachedScopeTargetTag
			reticle.Scope.TargetTagLbl.TextColor3 = if cachedScopeWeakHover
				then Color3.fromRGB(248, 68, 82)
				else Color3.fromRGB(255, 112, 12)
			if hitConfirmSeq == 0 or (now - lastLocalFireAt) > 0.18 then
				aimDot.BackgroundColor3 = if cachedScopeWeakHover
					then Color3.fromRGB(248, 68, 82)
					else Color3.fromRGB(255, 106, 0)
			end
		elseif localPlayer:GetAttribute("ShdHoldingBreath") == true then
			localPlayer:SetAttribute("ShdHoldingBreath", false)
		end

		local boltRem = (boltCycleStartedAt + boltCycleDuration) - now
		local isChamberingBolt = statsNow.WeaponId == "HeavySniper" and boltRem > 0.02 and not isReloadNow
		local showGauge = isAdsHeld or isReloadNow or isChamberingBolt
		reticle.ArcGroup.Visible = showGauge
		if showGauge then
			local curAmmo = predictedAmmo or readToolAmmo(toolNow) or statsNow.MagSize
			if isReloadNow then
				local frac = if reloadExpectedDur > 0.05
					then math.clamp((now - reloadStartedAt) / reloadExpectedDur, 0, 1)
					else 0.5
				reticle.ArcFill.Size = UDim2.new(1, 0, frac, 0)
				reticle.ArcFill.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
				reticle.ArcAmmoLbl.Text = "RLD"
				reticle.ArcAmmoLbl.TextColor3 = Color3.fromRGB(255, 106, 0)
				reticle.ArcStateLbl.Text = string.format("%02d%%", math.floor(frac * 100 + 0.5))
			elseif isChamberingBolt and curAmmo > 0 then
				local boltFrac = math.clamp((now - boltCycleStartedAt) / math.max(0.1, boltCycleDuration), 0.0, 1.0)
				reticle.ArcFill.Size = UDim2.new(1, 0, boltFrac, 0)
				reticle.ArcFill.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
				reticle.ArcAmmoLbl.Text = string.format("%02d", curAmmo)
				reticle.ArcAmmoLbl.TextColor3 = Color3.fromRGB(255, 186, 104)
				reticle.ArcStateLbl.Text = "BOLT"
			else
				local ratio = math.clamp(curAmmo / math.max(1, statsNow.MagSize), 0, 1)
				reticle.ArcFill.Size = UDim2.new(1, 0, ratio, 0)
				local low = curAmmo <= math.max(1, math.floor(statsNow.MagSize * 0.25))
				local col = if curAmmo <= 0
					then Color3.fromRGB(244, 63, 78)
					elseif low then Color3.fromRGB(255, 106, 0)
					else Color3.fromRGB(246, 249, 252)
				local infAmmoRet = localPlayer:GetAttribute("DevInfiniteAmmo") == true
				local reserveCur = readReserveAmmoForStats(statsNow)
				reticle.ArcFill.BackgroundColor3 = if low and not infAmmoRet then Color3.fromRGB(255, 106, 0) else Color3.fromRGB(246, 249, 252)
				reticle.ArcAmmoLbl.Text = if infAmmoRet then "INF" else string.format("%02d", curAmmo)
				reticle.ArcAmmoLbl.TextColor3 = if infAmmoRet then Color3.fromRGB(56, 228, 164) else col
				reticle.ArcStateLbl.Text = if infAmmoRet
					then "∞"
					elseif curAmmo <= 0 and reserveCur <= 0 then "EMPTY"
					elseif curAmmo <= 0 then "[R]"
					else string.format("/%02d", reserveCur)
			end
		end

		local alsManualYaw = charNow ~= nil
			and (
				(charNow:GetAttribute(ATTR.IsSprinting) == true and not isTriggerHeld and not isAdsHeld and not isReloadNow)
				or charNow:GetAttribute("AlsManualRootYaw") == true
			)
		UserGameSettings.RotationType = if allowCamRotate and not alsManualYaw
			then Enum.RotationType.CameraRelative
			else Enum.RotationType.MovementRelative

		if camera and options.OnAimPitchUpdated then
			if allowCamRotate then
				local lookY = math.clamp(camera.CFrame.LookVector.Y, -0.95, 0.95)
				options.OnAimPitchUpdated(math.asin(lookY))
			else
				options.OnAimPitchUpdated(nil)
			end
		end

		if not isMouseLockApplied then
			isMouseLockApplied = true
			if options.OnAimLockChanged then
				options.OnAimLockChanged(true)
			end
		end
	end

	RunService:BindToRenderStep(lockBindingName, Enum.RenderPriority.Camera.Value + 1, stepMouseLock)
	isLockBound = true

	local function clearCharConnections()
		for _, conn in charConnections do
			conn:Disconnect()
		end
		table.clear(charConnections)
	end

	local function watchCharacter(character: Model?)
		clearCharConnections()
		equippedTool = nil
		character:SetAttribute("ShdFirearmEquipped", false)
		prevVitalHpRatio = -1.0
		prevLimbHpSum = -1.0
		adsHitVitalsUntil = 0.0
		releaseMouseLock()
		savedShiftLockBeforeGun = false

		if not character then
			return
		end

		local function onChildAdded(child: Instance)
			if WeaponConfig.IsBallisticGun(child) then
				local gun = child :: Tool
				if equippedTool == nil then
					savedShiftLockBeforeGun = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
						and UserGameSettings.RotationType == Enum.RotationType.CameraRelative
				end
				equippedTool = gun
				character:SetAttribute("ShdFirearmEquipped", true)
				prevVitalHpRatio = -1.0
				prevLimbHpSum = -1.0
				bindToolAmmo(gun)
				local stats = WeaponConfig.ReadFromTool(gun)
				SwordAudioClient.PreloadWeaponBank(stats.WeaponId)
				SwordAudioClient.PlayGunEquip(resolveGunAudioPos(gun))
				if options.OnWeaponEquipped then
					options.OnWeaponEquipped(stats.WeaponId)
				end
			end
		end

		local function onChildRemoved(child: Instance)
			if child == equippedTool then
				equippedTool = nil
				character:SetAttribute("ShdFirearmEquipped", false)
				bindToolAmmo(nil)
				releaseMouseLock()
			end
		end

		for _, child in character:GetChildren() do
			onChildAdded(child)
		end

		table.insert(charConnections, character.ChildAdded:Connect(onChildAdded))
		table.insert(charConnections, character.ChildRemoved:Connect(onChildRemoved))
		table.insert(
			charConnections,
			character:GetAttributeChangedSignal(ATTR.MedicalActionSeq):Connect(function()
				if isLocalShooterBlocked(character) then
					clearTriggerHeld()
					cancelActiveReloadEffects(true)
				end
			end)
		)
		table.insert(
			charConnections,
			character:GetAttributeChangedSignal("LocalCarvingMonster"):Connect(function()
				if character:GetAttribute("LocalCarvingMonster") == true then
					clearTriggerHeld()
					cancelActiveReloadEffects(true)
				end
			end)
		)
		table.insert(
			charConnections,
			character:GetAttributeChangedSignal(ATTR.CqbAimPunchSeq):Connect(function()
				if equippedTool == nil then
					return
				end
				clearTriggerHeld()
				cancelActiveReloadEffects(true)
				shotPumpToken += 1
				if scopeZoomActive then
					clearAdsHeld()
				end
				pulseReticleBloom(1.35)
				if options.OnRecoilKick then
					local yawJolt = (math.random() * 2.0 - 1.0) * math.rad(2.6)
					options.OnRecoilKick(math.rad(3.1), yawJolt, 0.72, 2.0, 1.15, nil)
				end
			end)
		)
	end

	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(watchCharacter))
	table.insert(
		connections,
		localPlayer.CharacterRemoving:Connect(function()
			clearCharConnections()
			equippedTool = nil
			bindToolAmmo(nil)
			releaseMouseLock()
		end)
	)

	local function fireOnce(gunTool: Tool): WeaponConfig.WeaponStats?
		local char = localPlayer.Character
		local camera = Workspace.CurrentCamera
		if not char or not camera or not gunTool.Parent then
			return nil
		end
		if not checkFireAllowed(gunTool) then
			return nil
		end

		local stats = WeaponConfig.ReadFromTool(gunTool)
		local currentAmmo = predictedAmmo
		if currentAmmo ~= nil then
			predictedAmmo = math.max(0, currentAmmo - 1)
		end

		local leftArmR = readClientArmRatio(char, ATTR.LeftArmHealthRatio, LEFT_ARM_NAMES)
		local isPumpOrBolt = stats.WeaponId == "BlockShotgun" or stats.WeaponId == "HeavySniper"
		local pumpSlow = if isPumpOrBolt and leftArmR <= 0.35 then LEFT_ARM_TRAUMA_SLOW else 1.0

		canFire = false
		task.delay(stats.FireRate * pumpSlow, function()
			canFire = true
		end)

		local camCF = camera.CFrame
		local vp = camera.ViewportSize
		-- Use exact center-viewport ray matching IgnoreGuiInset=true + (0.5, 0.5) reticle dot
		local vpRay = camera:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
		local aimDir = if vpRay.Direction.Magnitude > 1e-4 then vpRay.Direction.Unit else camCF.LookVector
		local muzzlePos = resolveClientMuzzlePos(gunTool, camCF.Position)

		local ignoreList: { Instance } = { char }
		RigUtils.AppendPartyCharactersToIgnore(char, ignoreList)
		local bloodFx = Workspace:FindFirstChild("ClientBloodCubes")
		if bloodFx then
			table.insert(ignoreList, bloodFx)
		end
		local severedDebris = Workspace:FindFirstChild("SeveredLimbDebris")
		if severedDebris then
			table.insert(ignoreList, severedDebris)
		end
		local holoStage = Workspace:FindFirstChild("ShdClientHoloStage")
		if holoStage then
			table.insert(ignoreList, holoStage)
		end

		local camRayStart = vpRay.Origin + aimDir * 0.35
		local aimResult, _, _, clientHitPart = RigUtils.RaycastCombatTarget(camRayStart, aimDir * stats.MaxRange, ignoreList)

		local aimPoint = if aimResult
			then aimResult.Position
			else (vpRay.Origin + aimDir * stats.MaxRange)

		if options.OnRecoilKick then
			local rawRecMult = char:GetAttribute(ATTR.GunRecoilMult)
			local recMult = if typeof(rawRecMult) == "number" then math.clamp(rawRecMult, 0.35, 2.0) else 1.0
			-- Fractured support arm doubles long-gun recoil; damaged trigger arm or < 30 Stamina adds recoil instability
			if stats.TwoHandedLongGun and leftArmR <= 0.35 then
				recMult *= 2.0
			elseif stats.TwoHandedLongGun and leftArmR < 0.65 then
				recMult *= (1.0 + ((0.65 - leftArmR) / 0.65) * 0.55)
			end
			local rightArmR = readClientArmRatio(char, ATTR.RightArmHealthRatio, RIGHT_ARM_NAMES)
			if rightArmR < 0.65 then
				recMult *= (1.0 + ((0.65 - rightArmR) / 0.65) * 0.45)
			end
			local rawStam = char:GetAttribute(ATTR.DuelStamina)
			if typeof(rawStam) == "number" and rawStam < 30.0 then
				recMult *= (1.0 + ((30.0 - math.max(0.0, rawStam)) / 30.0) * 0.35)
			end
			local yawKick = (math.random() * 2.0 - 1.0) * math.rad(stats.RecoilYawDeg) * recMult
			options.OnRecoilKick(
				math.rad(stats.RecoilPitchDeg) * recMult,
				yawKick,
				stats.CameraShake * math.min(recMult, 2.2),
				stats.FovPunchDeg,
				stats.BodyRecoil * math.min(recMult, 1.8),
				stats.WeaponId
			)
		end

		-- Immediate local frame-0 feedback: gunshot audio + muzzle flash + light + smoke + reticle bloom
		lastLocalFireAt = os.clock()
		SwordAudioClient.PlayGunFire(stats.WeaponId, muzzlePos)
		local shotDir = (aimPoint - muzzlePos)
		local flashScale = if stats.WeaponId == "HeavySniper"
			then 1.85
			elseif stats.WeaponId == "BlockShotgun" then 1.65
			elseif stats.WeaponId == "FrontierRifle" then 1.30
			elseif stats.WeaponId == "BlockSMG" then 0.85
			else 1.05
		BallisticFx.spawnMuzzleFlash(muzzlePos, shotDir, flashScale)
		if stats.WeaponId == "HeavySniper" then
			shotPumpToken += 1
			local myBoltTok = shotPumpToken
			boltCycleStartedAt = os.clock()
			boltCycleDuration = stats.FireRate * pumpSlow
			task.delay(0.36 * pumpSlow, function()
				if shotPumpToken ~= myBoltTok or equippedTool ~= gunTool or gunTool:GetAttribute(ATTR.IsReloading) == true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				local boltPos = resolveGunAudioPos(gunTool)
				SwordAudioClient.PlaySniperBoltOpen(boltPos)
				BallisticFx.spawnShellCasing(gunTool, "HeavySniper")
				task.delay(0.44, function()
					SwordAudioClient.PlayShellCasingDrop(boltPos, false)
				end)
			end)
			task.delay(0.80 * pumpSlow, function()
				if shotPumpToken ~= myBoltTok or equippedTool ~= gunTool or gunTool:GetAttribute(ATTR.IsReloading) == true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				SwordAudioClient.PlaySniperBoltClose(resolveGunAudioPos(gunTool))
			end)
		elseif stats.WeaponId == "BlockShotgun" then
			shotPumpToken += 1
			local myPumpTok = shotPumpToken
			task.delay(0.34 * pumpSlow, function()
				if shotPumpToken ~= myPumpTok or equippedTool ~= gunTool or gunTool:GetAttribute(ATTR.IsReloading) == true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				local pumpPos = resolveGunAudioPos(gunTool)
				SwordAudioClient.PlayShotgunPumpBack(pumpPos)
				BallisticFx.spawnShellCasing(gunTool, "BlockShotgun")
				task.delay(0.42, function()
					SwordAudioClient.PlayShellCasingDrop(pumpPos, true)
				end)
			end)
			task.delay(0.56 * pumpSlow, function()
				if shotPumpToken ~= myPumpTok or equippedTool ~= gunTool or gunTool:GetAttribute(ATTR.IsReloading) == true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				SwordAudioClient.PlayShotgunPumpForward(resolveGunAudioPos(gunTool))
			end)
		else
			BallisticFx.spawnShellCasing(gunTool, stats.WeaponId)
			local casingPos = muzzlePos
			task.delay(0.40, function()
				SwordAudioClient.PlayShellCasingDrop(casingPos, false)
			end)
		end
		if isMouseLockApplied then
			pulseReticleBloom(stats.CameraShake)
		end

		remotes.PistolFire:FireServer(aimPoint, vpRay.Origin, aimDir, clientHitPart)
		return stats
	end

	local function triggerDryFireThenAutoReload(gunTool: Tool)
		local now = os.clock()
		if (now - lastDryFireAt) >= 0.35 then
			lastDryFireAt = now
			SwordAudioClient.PlayGunDryFire(resolveGunAudioPos(gunTool))
		end
		local stats = WeaponConfig.ReadFromTool(gunTool)
		if localPlayer:GetAttribute("DevInfiniteAmmo") ~= true and readReserveAmmoForStats(stats) <= 0 then
			return
		end
		task.delay(0.12, function()
			if equippedTool == gunTool then
				requestReload(gunTool)
			end
		end)
	end

	local function setTriggerHeld(held: boolean)
		if not held then
			clearTriggerHeld()
			return
		end
		if not equippedTool or GuiService.MenuIsOpen then
			return
		end
		if not isTriggerHeld then
			isTriggerHeld = true
			localPlayer:SetAttribute("ShdTriggerHeld", true)
			if options.OnTriggerChanged then
				options.OnTriggerChanged(true)
			end
		end
		local gunTool = equippedTool :: Tool
		local allowed, wantsReload = checkFireAllowed(gunTool)
		if not allowed then
			-- Play one crisp DryFire click first so empty mags register immediately before auto-reload begins
			if wantsReload then
				triggerDryFireThenAutoReload(gunTool)
			end
			return
		end
		if not canFire then
			return
		end

		local stats = fireOnce(gunTool)
		if stats and stats.IsAutomatic then
			autoFireGen += 1
			local myGen = autoFireGen
			task.spawn(function()
				while isTriggerHeld and autoFireGen == myGen and equippedTool == gunTool do
					local liveStats = WeaponConfig.ReadFromTool(gunTool)
					task.wait(liveStats.FireRate)
					if
						not isTriggerHeld
						or autoFireGen ~= myGen
						or equippedTool ~= gunTool
						or GuiService.MenuIsOpen
						or isFreeCursorModifierDown()
					then
						break
					end
					if not liveStats.IsAutomatic then
						break
					end
					if not fireOnce(gunTool) then
						local _, emptyAfterBurst = checkFireAllowed(gunTool)
						if emptyAfterBurst then
							triggerDryFireThenAutoReload(gunTool)
						end
						break
					end
				end
			end)
		end
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or not equippedTool then
				return
			end
			if
				GuiService.MenuIsOpen
				or isFreeCursorModifierDown()
				or localPlayer:GetAttribute("ShdTerminalOpen") == true
				or localPlayer:GetAttribute("ShdModalOpen") == true
			then
				return
			end

			if input.KeyCode == Enum.KeyCode.R then
				requestReload(equippedTool :: Tool)
				return
			end

			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				if not isAdsHeld then
					isAdsHeld = true
					localPlayer:SetAttribute("ShdIsAiming", true)
					if options.OnAdsChanged then
						options.OnAdsChanged(true)
					end
				end
				return
			end

			if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end

			setTriggerHeld(true)
		end)
	)

	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				setTriggerHeld(false)
			elseif input.UserInputType == Enum.UserInputType.MouseButton2 and isAdsHeld then
				clearAdsHeld()
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or not isMouseLockApplied then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseWheel and options.OnZoomWheel then
				options.OnZoomWheel(input.Position.Z)
			end
		end)
	)

	table.insert(
		connections,
		remotes.BulletHit.OnClientEvent:Connect(
			function(
				hitCharacter: unknown,
				limbName: unknown,
				bulletDir: unknown,
				hitPos: unknown,
				shooterPos: unknown,
				rawImpact: unknown
			)
				if
					typeof(hitCharacter) ~= "Instance"
					or not hitCharacter:IsA("Model")
					or typeof(limbName) ~= "string"
					or typeof(bulletDir) ~= "Vector3"
					or typeof(hitPos) ~= "Vector3"
				then
					return
				end
				local resolvedShooterPos = if typeof(shooterPos) == "Vector3" then shooterPos else nil
				local impactPayload = if typeof(rawImpact) == "table"
					then (rawImpact :: WeaponConfig.BulletImpactPayload)
					else nil
				if hitCharacter == localPlayer.Character then
					adsHitVitalsUntil = os.clock() + 2.8
				end
				HitReactionController.TriggerForCharacter(
					hitCharacter :: Model,
					limbName,
					bulletDir,
					hitPos,
					resolvedShooterPos,
					impactPayload
				)
			end
		)
	)

	table.insert(
		connections,
		remotes.PistolVisual.OnClientEvent:Connect(
			function(
				muzzlePos: unknown,
				hitPos: unknown,
				hitNormal: unknown,
				hitCharacter: unknown,
				rawWeaponId: unknown,
				rawHitMaterial: unknown,
				rawIsHeadshot: unknown,
				rawShooter: unknown,
				rawIsFirstPellet: unknown,
				rawHitLimb: unknown,
				rawPelletHits: unknown,
				rawShotDistance: unknown,
				rawIsPrimaryImpact: unknown
			)
				if typeof(muzzlePos) ~= "Vector3" or typeof(hitPos) ~= "Vector3" or typeof(hitNormal) ~= "Vector3" then
					return
				end

				local hitModel = if typeof(hitCharacter) == "Instance" and hitCharacter:IsA("Model")
					then hitCharacter :: Model
					else nil
				local weaponId = if typeof(rawWeaponId) == "string" then rawWeaponId :: string else "BlockPistol"
				local hitMatName = if typeof(rawHitMaterial) == "string" then rawHitMaterial :: string else nil
				local isHeadshot = rawIsHeadshot == true
				local shooterPlr = if typeof(rawShooter) == "Instance" and rawShooter:IsA("Player")
					then rawShooter :: Player
					else nil
				local isFirstPellet = rawIsFirstPellet ~= false
				local hitLimb = if typeof(rawHitLimb) == "string" then rawHitLimb :: string else nil
				local pelletHits = if typeof(rawPelletHits) == "number" then rawPelletHits :: number else 1
				local shotDistance = if typeof(rawShotDistance) == "number"
					then rawShotDistance :: number
					else ((hitPos :: Vector3) - (muzzlePos :: Vector3)).Magnitude

				local now = os.clock()
				local tracerOrigin = muzzlePos :: Vector3
				local isLocalEcho = if shooterPlr ~= nil
					then (shooterPlr == localPlayer)
					else ((now - lastLocalFireAt) <= 0.10 and equippedTool ~= nil and equippedTool.Parent ~= nil)
				if isLocalEcho then
					if equippedTool and equippedTool.Parent then
						tracerOrigin = resolveClientMuzzlePos(equippedTool, tracerOrigin)
					end
				else
					if isFirstPellet then
						SwordAudioClient.PlayGunFire(weaponId, tracerOrigin)
						if shooterPlr and shooterPlr.Character and options.OnRemoteWeaponFired then
							options.OnRemoteWeaponFired(shooterPlr.Character, weaponId, (hitPos :: Vector3) - tracerOrigin)
						end
					end
					if (now - lastRemoteFlashAt) > 0.04 then
						lastRemoteFlashAt = now
						BallisticFx.spawnMuzzleFlash(tracerOrigin, (hitPos :: Vector3) - tracerOrigin, 1.0)
					end
				end
				BallisticFx.spawnTracer(tracerOrigin, hitPos :: Vector3)
				BallisticFx.spawnHitSparks(hitPos :: Vector3, hitNormal :: Vector3, hitModel ~= nil)

				-- Server pre-selects the single highest-priority pellet per shot; fallback gate covers legacy 4-arg callers
				if hitMatName ~= "Air" and hitMatName ~= "Monster" then
					local shouldPlay = false
					if typeof(rawIsPrimaryImpact) == "boolean" then
						shouldPlay = rawIsPrimaryImpact
					else
						local gateOwner: Instance = shooterPlr or hitModel or Workspace
						local prevGate = impactGateByShooter[gateOwner]
						if not prevGate or (now - prevGate.At) > 0.030 then
							impactGateByShooter[gateOwner] = { At = now, Prio = 1 }
							shouldPlay = true
						end
					end
					if shouldPlay then
						SwordAudioClient.PlayBulletImpact(
							hitPos :: Vector3,
							hitModel ~= nil,
							isHeadshot,
							hitMatName,
							weaponId,
							hitLimb,
							pelletHits,
							shotDistance
						)
					end
				end

				if hitModel then
					if isMouseLockApplied and (shooterPlr == nil or shooterPlr == localPlayer) then
						flashHitConfirm(isHeadshot)
					end
					if options.OnNpcHit and hitModel:GetAttribute("IsInjuryNPC") == true then
						options.OnNpcHit(hitModel)
					end
				end
			end
		)
	)

	local self = {} :: PistolClient

	function self:IsAimLocked(): boolean
		return isMouseLockApplied
	end

	function self:SetTouchFireHeld(held: boolean)
		setTriggerHeld(held)
	end

	function self:ToggleTouchAds(): boolean
		if not equippedTool then
			clearAdsHeld()
			return false
		end
		if isAdsHeld then
			clearAdsHeld()
			return false
		end
		isAdsHeld = true
		localPlayer:SetAttribute("ShdIsAiming", true)
		if options.OnAdsChanged then
			options.OnAdsChanged(true)
		end
		return true
	end

	function self:RequestReload()
		if equippedTool then
			requestReload(equippedTool)
		end
	end

	function self:Destroy()
		if isLockBound then
			isLockBound = false
			RunService:UnbindFromRenderStep(lockBindingName)
		end
		clearCharConnections()
		clearToolAttrConnections()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		equippedTool = nil
		releaseMouseLock()
		aimGui:Destroy()
	end

	return self
end

return PistolClient
```

### `src/client/PistolClient/ReticleHud.luau` (437 lines)

```luau
--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ClientRoot = script.Parent.Parent
local ShdUiTheme = require(ClientRoot:WaitForChild("ui"):WaitForChild("ShdUiTheme"))

local localPlayer = Players.LocalPlayer

export type ShdScopeWidgets = {
	Root: Frame,
	Lens: Frame,
	TopMask: Frame,
	BotMask: Frame,
	LeftMask: Frame,
	RightMask: Frame,
	ZoomLbl: TextLabel,
	RangeLbl: TextLabel,
	TargetTagLbl: TextLabel,
	BreathLbl: TextLabel,
}

export type ShdCurvedHitVitals = {
	Root: Frame,
	Segments: { Frame },
	HpLbl: TextLabel,
	TagLbl: TextLabel,
}

export type ShdReticleWidgets = {
	Gui: ScreenGui,
	CenterRoot: Frame,
	CenterPip: Frame,
	Ticks: { Top: Frame, Bottom: Frame, Left: Frame, Right: Frame },
	HitTicks: { Frame },
	ArcGroup: Frame,
	ArcFill: Frame,
	ArcAmmoLbl: TextLabel,
	ArcStateLbl: TextLabel,
	CurvedHit: ShdCurvedHitVitals,
	Scope: ShdScopeWidgets,
}

local CURVED_ARC_SEG_COUNT = 10

local function buildCenterAimDot(): ShdReticleWidgets
	local gui = Instance.new("ScreenGui")
	gui.Name = "GtaShoulderAimDot"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 16
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	-- Place scope mask at ZIndex 2 so center hit-confirm ticks and crosshair-side gauges remain readable above the lens
	local scopeRoot = Instance.new("Frame")
	scopeRoot.Name = "ShdSniperScopeOverlay"
	scopeRoot.Size = UDim2.fromScale(1, 1)
	scopeRoot.BackgroundTransparency = 1
	scopeRoot.Visible = false
	scopeRoot.ZIndex = 2
	scopeRoot.Parent = gui

	local function makeMask(name: string): Frame
		local m = Instance.new("Frame")
		m.Name = name
		m.BackgroundColor3 = Color3.fromRGB(5, 7, 11)
		m.BackgroundTransparency = 0.0
		m.BorderSizePixel = 0
		m.ZIndex = 2
		m.Parent = scopeRoot
		return m
	end

	local topMask = makeMask("TopMask")
	local botMask = makeMask("BotMask")
	local leftMask = makeMask("LeftMask")
	local rightMask = makeMask("RightMask")

	local scopeLens = Instance.new("Frame")
	scopeLens.Name = "ScopeLensAperture"
	scopeLens.AnchorPoint = Vector2.new(0.5, 0.5)
	scopeLens.Position = UDim2.fromScale(0.5, 0.5)
	scopeLens.Size = UDim2.fromOffset(520, 520)
	scopeLens.BackgroundTransparency = 1
	scopeLens.ZIndex = 3
	scopeLens.Parent = scopeRoot

	local lensCorner = Instance.new("UICorner")
	lensCorner.CornerRadius = UDim.new(1, 0)
	lensCorner.Parent = scopeLens

	-- Fully opaque circular border seals the 4 square corners cleanly without double-alpha overlap seams
	local lensOuterMaskStroke = Instance.new("UIStroke")
	lensOuterMaskStroke.Color = Color3.fromRGB(5, 7, 11)
	lensOuterMaskStroke.Thickness = 210
	lensOuterMaskStroke.Transparency = 0.0
	lensOuterMaskStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	lensOuterMaskStroke.Parent = scopeLens

	local lensInnerRing = Instance.new("Frame")
	lensInnerRing.Name = "ShdOpticRing"
	lensInnerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	lensInnerRing.Position = UDim2.fromScale(0.5, 0.5)
	lensInnerRing.Size = UDim2.new(1, -6, 1, -6)
	lensInnerRing.BackgroundTransparency = 1
	lensInnerRing.ZIndex = 4
	lensInnerRing.Parent = scopeLens

	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(1, 0)
	innerCorner.Parent = lensInnerRing

	local innerStroke = Instance.new("UIStroke")
	innerStroke.Color = Color3.fromRGB(255, 112, 12)
	innerStroke.Thickness = 1.6
	innerStroke.Transparency = 0.35
	innerStroke.Parent = lensInnerRing

	local function makeStadia(name: string, pos: UDim2, size: UDim2, anchor: Vector2)
		local s = Instance.new("Frame")
		s.Name = name
		s.AnchorPoint = anchor
		s.Position = pos
		s.Size = size
		s.BackgroundColor3 = Color3.fromRGB(226, 236, 248)
		s.BackgroundTransparency = 0.38
		s.BorderSizePixel = 0
		s.ZIndex = 4
		s.Parent = scopeLens
	end
	makeStadia("StadiaLeft", UDim2.new(0.5, -24, 0.5, 0), UDim2.new(0.42, 0, 0, 1), Vector2.new(1, 0.5))
	makeStadia("StadiaRight", UDim2.new(0.5, 24, 0.5, 0), UDim2.new(0.42, 0, 0, 1), Vector2.new(0, 0.5))
	makeStadia("StadiaTop", UDim2.new(0.5, 0, 0.5, -24), UDim2.new(0, 1, 0.36, 0), Vector2.new(0.5, 1))
	makeStadia("StadiaBottom", UDim2.new(0.5, 0, 0.5, 24), UDim2.new(0, 1, 0.40, 0), Vector2.new(0.5, 0))

	for i = 1, 4 do
		local off = 24 + i * 28
		makeStadia("MilL_" .. tostring(i), UDim2.new(0.5, -off, 0.5, 0), UDim2.fromOffset(1, if i % 2 == 0 then 8 else 5), Vector2.new(0.5, 0.5))
		makeStadia("MilR_" .. tostring(i), UDim2.new(0.5, off, 0.5, 0), UDim2.fromOffset(1, if i % 2 == 0 then 8 else 5), Vector2.new(0.5, 0.5))
		makeStadia("DropB_" .. tostring(i), UDim2.new(0.5, 0, 0.5, off), UDim2.fromOffset(if i % 2 == 0 then 10 else 6, 1), Vector2.new(0.5, 0.5))
	end

	local function makeScopeLabel(name: string, pos: UDim2, size: UDim2, anchor: Vector2, align: Enum.TextXAlignment, col: Color3, textSize: number): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.AnchorPoint = anchor
		lbl.Position = pos
		lbl.Size = size
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.RobotoMono
		lbl.TextSize = textSize
		lbl.TextXAlignment = align
		lbl.TextColor3 = col
		lbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
		lbl.TextStrokeTransparency = 0.16
		lbl.ZIndex = 5
		lbl.Parent = scopeLens
		return lbl
	end

	local scopeZoomLbl = makeScopeLabel(
		"ScopeZoomLbl",
		UDim2.new(0.80, 0, 0.22, 0),
		UDim2.fromOffset(164, 20),
		Vector2.new(1, 0.5),
		Enum.TextXAlignment.Right,
		Color3.fromRGB(255, 112, 12),
		14
	)
	scopeZoomLbl.Text = "6.0X // OPTIC"

	local scopeTargetTagLbl = makeScopeLabel(
		"ScopeTargetTagLbl",
		UDim2.new(0.20, 0, 0.72, 0),
		UDim2.fromOffset(216, 20),
		Vector2.new(0, 0.5),
		Enum.TextXAlignment.Left,
		Color3.fromRGB(248, 68, 82),
		14
	)
	scopeTargetTagLbl.Text = ""

	local scopeRangeLbl = makeScopeLabel(
		"ScopeRangeLbl",
		UDim2.new(0.20, 0, 0.78, 0),
		UDim2.fromOffset(184, 20),
		Vector2.new(0, 0.5),
		Enum.TextXAlignment.Left,
		Color3.fromRGB(236, 244, 252),
		14
	)
	scopeRangeLbl.Text = "RNG // ---m"

	local scopeBreathLbl = makeScopeLabel(
		"ScopeBreathLbl",
		UDim2.new(0.5, 0, 0.88, 0),
		UDim2.fromOffset(240, 20),
		Vector2.new(0.5, 0.5),
		Enum.TextXAlignment.Center,
		Color3.fromRGB(186, 202, 222),
		14
	)
	scopeBreathLbl.Text = "[SHIFT] HOLD BREATH"

	local center = Instance.new("Frame")
	center.Name = "ReticleRoot"
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.5)
	center.Size = UDim2.fromOffset(2, 2)
	center.BackgroundTransparency = 1
	center.ZIndex = 8
	center.Parent = gui

	local pip = Instance.new("Frame")
	pip.Name = "Dot"
	pip.Size = UDim2.fromOffset(3, 3)
	pip.AnchorPoint = Vector2.new(0.5, 0.5)
	pip.Position = UDim2.fromScale(0.5, 0.5)
	pip.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
	pip.BorderSizePixel = 0
	pip.Parent = center

	local function makeTick(name: string, w: number, h: number, anchor: Vector2): Frame
		local t = Instance.new("Frame")
		t.Name = name
		t.AnchorPoint = anchor
		t.Size = UDim2.fromOffset(w, h)
		t.BackgroundColor3 = Color3.fromRGB(246, 249, 252)
		t.BackgroundTransparency = 0.14
		t.BorderSizePixel = 0
		t.Parent = center
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(8, 11, 15)
		st.Thickness = 1
		st.Transparency = 0.45
		st.Parent = t
		return t
	end

	local tickTop = makeTick("TickTop", 2, 8, Vector2.new(0.5, 1))
	local tickBot = makeTick("TickBottom", 2, 8, Vector2.new(0.5, 0))
	local tickLeft = makeTick("TickLeft", 8, 2, Vector2.new(1, 0.5))
	local tickRight = makeTick("TickRight", 8, 2, Vector2.new(0, 0.5))

	-- 4 diagonal X hit-confirm ticks
	local hitTicks: { Frame } = {}
	local diagAngles = { 45, 135, 225, 315 }
	for idx, ang in diagAngles do
		local rad = math.rad(ang)
		local ht = Instance.new("Frame")
		ht.Name = "HitTick_" .. tostring(idx)
		ht.AnchorPoint = Vector2.new(0.5, 0.5)
		ht.Position = UDim2.new(0.5, math.floor(math.cos(rad) * 10 + 0.5), 0.5, math.floor(math.sin(rad) * 10 + 0.5))
		ht.Size = UDim2.fromOffset(7, 2)
		ht.Rotation = ang
		ht.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
		ht.BackgroundTransparency = 1
		ht.BorderSizePixel = 0
		ht.Parent = center
		table.insert(hitTicks, ht)
	end

	-- Reticle-attached vertical magazine & reload gauge (visible on RMB Aim or active reload)
	local arcGroup = Instance.new("Frame")
	arcGroup.Name = "ShdAimAmmoGauge"
	arcGroup.AnchorPoint = Vector2.new(0, 0.5)
	arcGroup.Position = UDim2.new(0.5, 28, 0.5, 0)
	arcGroup.Size = UDim2.fromOffset(66, 36)
	arcGroup.BackgroundTransparency = 1
	arcGroup.Visible = false
	arcGroup.ZIndex = 9
	arcGroup.Parent = gui

	local barTrack = Instance.new("Frame")
	barTrack.Size = UDim2.fromOffset(4, 34)
	barTrack.Position = UDim2.fromOffset(0, 1)
	barTrack.BackgroundColor3 = Color3.fromRGB(10, 14, 20)
	barTrack.BackgroundTransparency = 0.35
	barTrack.BorderSizePixel = 0
	barTrack.Parent = arcGroup

	local barStroke = Instance.new("UIStroke")
	barStroke.Color = Color3.fromRGB(124, 142, 168)
	barStroke.Thickness = 1
	barStroke.Transparency = 0.55
	barStroke.Parent = barTrack

	local barFill = Instance.new("Frame")
	barFill.AnchorPoint = Vector2.new(0, 1)
	barFill.Position = UDim2.new(0, 0, 1, 0)
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
	barFill.BorderSizePixel = 0
	barFill.Parent = barTrack

	local ammoLbl = Instance.new("TextLabel")
	ammoLbl.Position = UDim2.fromOffset(8, 1)
	ammoLbl.Size = UDim2.fromOffset(56, 18)
	ammoLbl.BackgroundTransparency = 1
	ammoLbl.Font = Enum.Font.GothamBlack
	ammoLbl.TextSize = 15
	ammoLbl.TextXAlignment = Enum.TextXAlignment.Left
	ammoLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	ammoLbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
	ammoLbl.TextStrokeTransparency = 0.14
	ammoLbl.Text = "00"
	ammoLbl.Parent = arcGroup

	local stateLbl = Instance.new("TextLabel")
	stateLbl.Position = UDim2.fromOffset(8, 19)
	stateLbl.Size = UDim2.fromOffset(56, 15)
	stateLbl.BackgroundTransparency = 1
	stateLbl.Font = Enum.Font.GothamBold
	stateLbl.TextSize = 12
	stateLbl.TextXAlignment = Enum.TextXAlignment.Left
	stateLbl.TextColor3 = Color3.fromRGB(255, 112, 12)
	stateLbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
	stateLbl.TextStrokeTransparency = 0.14
	stateLbl.Text = "RDY"
	stateLbl.Parent = arcGroup

	-- Mirror the right-side ammo gauge on the left of the crosshair so damage feedback stays in peripheral fovea during Clean ADS
	local curvedRoot = Instance.new("Frame")
	curvedRoot.Name = "ShdCurvedHitVitalsArc"
	curvedRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	curvedRoot.Position = UDim2.fromScale(0.5, 0.5)
	curvedRoot.Size = UDim2.fromOffset(2, 2)
	curvedRoot.BackgroundTransparency = 1
	curvedRoot.Visible = false
	curvedRoot.ZIndex = 10
	curvedRoot.Parent = gui

	local curvedSegments: { Frame } = {}
	local arcRadiusPx = 28.0
	local startPhiDeg = 46.0
	local endPhiDeg = -46.0
	for i = 1, CURVED_ARC_SEG_COUNT do
		local t = (i - 0.5) / CURVED_ARC_SEG_COUNT
		local phiDeg = startPhiDeg + (endPhiDeg - startPhiDeg) * t
		local phiRad = math.rad(phiDeg)
		local sx = -arcRadiusPx * math.cos(phiRad)
		local sy = arcRadiusPx * math.sin(phiRad)

		local seg = Instance.new("Frame")
		seg.Name = string.format("ArcSeg_%02d", i)
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.new(0.5, math.floor(sx + 0.5), 0.5, math.floor(sy + 0.5))
		seg.Size = UDim2.fromOffset(3, 5)
		seg.Rotation = -phiDeg
		seg.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
		seg.BorderSizePixel = 0
		seg.ZIndex = 10
		seg.Parent = curvedRoot

		local segStroke = Instance.new("UIStroke")
		segStroke.Color = Color3.fromRGB(6, 9, 14)
		segStroke.Thickness = 1
		segStroke.Transparency = 0.35
		segStroke.Parent = seg

		table.insert(curvedSegments, seg)
	end

	local curvedHpLbl = Instance.new("TextLabel")
	curvedHpLbl.Name = "CurvedHpPct"
	curvedHpLbl.AnchorPoint = Vector2.new(1, 1)
	curvedHpLbl.Position = UDim2.new(0.5, -36, 0.5, 1)
	curvedHpLbl.Size = UDim2.fromOffset(64, 18)
	curvedHpLbl.BackgroundTransparency = 1
	curvedHpLbl.Font = Enum.Font.GothamBlack
	curvedHpLbl.TextSize = 14
	curvedHpLbl.TextXAlignment = Enum.TextXAlignment.Right
	curvedHpLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	curvedHpLbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
	curvedHpLbl.TextStrokeTransparency = 0.14
	curvedHpLbl.Text = "100%"
	curvedHpLbl.ZIndex = 10
	curvedHpLbl.Parent = curvedRoot

	local curvedTagLbl = Instance.new("TextLabel")
	curvedTagLbl.Name = "CurvedHitTag"
	curvedTagLbl.AnchorPoint = Vector2.new(1, 0)
	curvedTagLbl.Position = UDim2.new(0.5, -36, 0.5, 1)
	curvedTagLbl.Size = UDim2.fromOffset(64, 18)
	curvedTagLbl.BackgroundTransparency = 1
	curvedTagLbl.Font = Enum.Font.GothamBold
	curvedTagLbl.TextSize = 14
	curvedTagLbl.TextXAlignment = Enum.TextXAlignment.Right
	curvedTagLbl.TextColor3 = Color3.fromRGB(255, 112, 12)
	curvedTagLbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
	curvedTagLbl.TextStrokeTransparency = 0.14
	curvedTagLbl.Text = "HIT"
	curvedTagLbl.ZIndex = 10
	curvedTagLbl.Parent = curvedRoot

	return {
		Gui = gui,
		CenterRoot = center,
		CenterPip = pip,
		Ticks = { Top = tickTop, Bottom = tickBot, Left = tickLeft, Right = tickRight },
		HitTicks = hitTicks,
		ArcGroup = arcGroup,
		ArcFill = barFill,
		ArcAmmoLbl = ammoLbl,
		ArcStateLbl = stateLbl,
		CurvedHit = {
			Root = curvedRoot,
			Segments = curvedSegments,
			HpLbl = curvedHpLbl,
			TagLbl = curvedTagLbl,
		},
		Scope = {
			Root = scopeRoot,
			Lens = scopeLens,
			TopMask = topMask,
			BotMask = botMask,
			LeftMask = leftMask,
			RightMask = rightMask,
			ZoomLbl = scopeZoomLbl,
			RangeLbl = scopeRangeLbl,
			TargetTagLbl = scopeTargetTagLbl,
			BreathLbl = scopeBreathLbl,
		},
	}
end


return {
	CURVED_ARC_SEG_COUNT = CURVED_ARC_SEG_COUNT,
	buildCenterAimDot = buildCenterAimDot,
}
```

### `src/client/survival/MeleeClient/init.luau` (471 lines)

```luau
--!strict

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local ProceduralMeleeAnim = require(SurvivalShared:WaitForChild("ProceduralMeleeAnim"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local FreeFlowTargetClient = require(script.Parent:WaitForChild("FreeFlowTargetClient"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local Vfx = require(script.Vfx)

type FreeFlowTargetHandle = FreeFlowTargetClient.FreeFlowTargetClient
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type MeleeAttackKind = ProceduralMeleeAnim.MeleeAttackKind
type MeleeAttackMode = MeleeConfig.MeleeAttackMode

export type MeleeClientOptions = {
	FreeFlowTarget: FreeFlowTargetHandle?,
	IsDuelLockedOn: (() -> boolean)?,
	OnLocalSwing: ((
		comboStep: number,
		durationSec: number,
		attackKind: MeleeAttackKind,
		swingDirWorld: Vector3,
		freeFlowTarget: Model?
	) -> number?)?,
	OnLocalHitConfirm: ((hitPos: Vector3, comboStep: number, swingDirWorld: Vector3) -> ())?,
	OnRemoteSwing: ((attackerChar: Model, comboStep: number, attackKind: MeleeAttackKind?) -> ())?,
	OnSwingCameraKick: ((swingDirWorld: Vector3, intensity: number) -> ())?,
	CanSwing: (() -> boolean)?,
}

export type MeleeClient = {
	TriggerQuickAttack: (self: MeleeClient) -> (),
	TriggerHeavyAttack: (self: MeleeClient) -> (),
	ApplyDeflectRecoil: (self: MeleeClient, extraSec: number) -> (),
	Destroy: (self: MeleeClient) -> (),
}

local MeleeClient = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

local function isCharacterBlockedFromMelee(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	if
		character:GetAttribute(LimbConfig.IsDeadAttribute) == true
		or character:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
	then
		return true
	end
	local downedState = character:GetAttribute(ATTR.DownedState)
	if typeof(downedState) == "string" and downedState ~= "None" then
		return true
	end
	if character:GetAttribute(ATTR.IsCarrying) == true or character:GetAttribute(ATTR.FinisherActive) == true then
		return true
	end
	local mode = character:GetAttribute("ActiveRagdollMode")
	if mode == "FullRagdoll" then
		return true
	end
	-- Allow fighting left-handed if right arm is broken/severed; only block once both fighting arms are broken
	return character:GetAttribute(ATTR.GuardBroken) == true
end

local function computeAttackOriginAndDir(char: Model, lockedTarget: Model?): (Vector3, Vector3)
	local rootInst = char:FindFirstChild("HumanoidRootPart")
	local rootPart = if rootInst and rootInst:IsA("BasePart") then rootInst :: BasePart else nil
	local camera = Workspace.CurrentCamera
	local origin = if rootPart
		then rootPart.Position + Vector3.new(0, 0.8, 0)
		elseif camera then camera.CFrame.Position
		else Vector3.zero

	if lockedTarget and lockedTarget:IsDescendantOf(Workspace) and rootPart then
		local tRoot = lockedTarget:FindFirstChild("HumanoidRootPart") or lockedTarget:FindFirstChild("UpperTorso")
		if tRoot and tRoot:IsA("BasePart") then
			local toTarget = tRoot.Position - rootPart.Position
			local flat = Vector3.new(toTarget.X, toTarget.Y * 0.25, toTarget.Z)
			if flat.Magnitude > 1e-3 then
				return origin, flat.Unit
			end
		end
	end

	local dir = if camera
		then Vector3.new(camera.CFrame.LookVector.X, camera.CFrame.LookVector.Y * 0.45, camera.CFrame.LookVector.Z)
		elseif rootPart then rootPart.CFrame.LookVector
		else Vector3.new(0, 0, -1)
	if dir.Magnitude > 1e-4 then
		return origin, dir.Unit
	end
	return origin, Vector3.new(0, 0, -1)
end

function MeleeClient.new(remotes: SurvivalRemoteBundle, options: MeleeClientOptions?): MeleeClient
	local opts: MeleeClientOptions = options or {}
	local freeFlow = opts.FreeFlowTarget
	local connections: { RBXScriptConnection } = {}
	local charConnections: { RBXScriptConnection } = {}
	local equippedBlade: Tool? = nil
	local nextAttackAllowedAt = 0.0
	local lastQuickSwingAt = 0.0
	local comboStep = 0
	local heavyToggle = false
	local swingSeq = 0
	local rmbDownAt: number? = nil
	local rmbDownPos: Vector2? = nil

	local function clearCharConnections()
		for _, conn in charConnections do
			conn:Disconnect()
		end
		table.clear(charConnections)
	end

	local preloadedBladeTools: { [Tool]: boolean } = {}

	local function preloadBladeSurfaceTextures(tool: Tool)
		if preloadedBladeTools[tool] then
			return
		end
		preloadedBladeTools[tool] = true
		task.spawn(function()
			local meshes: { Instance } = {}
			for _, desc in tool:GetDescendants() do
				if desc:IsA("MeshPart") then
					table.insert(meshes, desc)
				end
			end
			if #meshes > 0 then
				pcall(function()
					ContentProvider:PreloadAsync(meshes)
				end)
			end
		end)
	end

	local function watchCharacter(character: Model?)
		clearCharConnections()
		equippedBlade = nil
		if freeFlow then
			freeFlow:SetCanChangeTarget(true)
		end
		if not character then
			return
		end

		local function onChildAdded(child: Instance)
			if MeleeConfig.IsMeleeBlade(child) then
				local bladeTool = child :: Tool
				equippedBlade = bladeTool
				preloadBladeSurfaceTextures(bladeTool)
			end
		end

		local function onChildRemoved(child: Instance)
			if child == equippedBlade then
				equippedBlade = nil
				if freeFlow then
					freeFlow:SetCanChangeTarget(true)
				end
			end
		end

		for _, child in character:GetChildren() do
			onChildAdded(child)
		end

		table.insert(charConnections, character.ChildAdded:Connect(onChildAdded))
		table.insert(charConnections, character.ChildRemoved:Connect(onChildRemoved))
	end

	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(watchCharacter))
	table.insert(
		connections,
		localPlayer.CharacterRemoving:Connect(function()
			clearCharConnections()
			equippedBlade = nil
		end)
	)

	local function executeAttack(isHeavy: boolean)
		if opts.IsDuelLockedOn and opts.IsDuelLockedOn() then
			return
		end
		if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		local blade = equippedBlade
		local char = localPlayer.Character
		if not blade or not char or blade.Parent ~= char then
			return
		end
		if isCharacterBlockedFromMelee(char) then
			return
		end
		if opts.CanSwing and not opts.CanSwing() then
			return
		end

		local stats = MeleeConfig.ReadFromTool(blade)
		local ffCfg = MeleeConfig.FreeFlow
		local now = os.clock()
		if now < nextAttackAllowedAt then
			return
		end

		local rootInst = char:FindFirstChild("HumanoidRootPart")
		local rootPart = if rootInst and rootInst:IsA("BasePart") then rootInst :: BasePart else nil
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local isAirborne = humanoid ~= nil and humanoid.FloorMaterial == Enum.Material.Air
		local planarSpeed = 0.0
		if rootPart then
			local v = rootPart.AssemblyLinearVelocity
			planarSpeed = math.sqrt(v.X * v.X + v.Z * v.Z)
		end

		local lockedTarget = if freeFlow then freeFlow:GetCurrentTarget() else nil
		local attackKind: MeleeAttackKind
		local attackMode: MeleeAttackMode
		local stepForAnim: number
		local swingDur: number
		local cooldownSec: number

		local lengthMult = MeleeConfig.GetLengthDurationMult(stats.BladeLengthStuds)
		local baseCooldown = stats.CooldownSec * lengthMult

		if isHeavy and not isAirborne then
			heavyToggle = not heavyToggle
			if heavyToggle then
				attackKind = "HeavySlam"
				attackMode = "HeavySlam"
				stepForAnim = 6
				swingDur = 0.60 * lengthMult
			else
				attackKind = "HeavyWhirlwind"
				attackMode = "HeavyWhirlwind"
				stepForAnim = 7
				swingDur = 0.66 * lengthMult
			end
			comboStep = 0
			cooldownSec = baseCooldown * ffCfg.HeavyCooldownMult
		else
			if (now - lastQuickSwingAt) <= stats.ComboWindowSec then
				comboStep = (comboStep % 3) + 1
			else
				comboStep = 1
			end
			lastQuickSwingAt = now
			stepForAnim = comboStep
			attackMode = "Quick"
			if isAirborne then
				attackKind = "Jump"
				swingDur = math.min(baseCooldown * 0.96, 0.54 * lengthMult)
			elseif comboStep == 1 and planarSpeed >= ProceduralMeleeAnim.RunningSlashSpeedThreshold and lockedTarget == nil then
				attackKind = "Running"
				swingDur = math.min(baseCooldown * 0.86, 0.46 * lengthMult)
			else
				attackKind = "Normal"
				swingDur = if comboStep == 3
					then math.min(baseCooldown * 0.96, 0.54 * lengthMult)
					else math.min(baseCooldown * 0.86, 0.46 * lengthMult)
			end
			cooldownSec = baseCooldown
		end

		local startOrigin, startDir = computeAttackOriginAndDir(char, lockedTarget)

		-- Trigger Free-Flow gap-closer dash + animation; returns dashDur (0 if already close or no target)
		local dashDur = 0.0
		if opts.OnLocalSwing then
			local ret = opts.OnLocalSwing(stepForAnim, swingDur, attackKind, startDir, lockedTarget)
			if typeof(ret) == "number" and ret > 0.0 then
				dashDur = ret
			end
		end

		-- Lock cooldown & target switching cleanly across the dash + active slash window so follow-up server hits never drop
		nextAttackAllowedAt = now + dashDur + cooldownSec
		swingSeq += 1
		local mySeq = swingSeq
		if freeFlow then
			freeFlow:SetCanChangeTarget(false)
			task.delay(dashDur + swingDur * 0.62, function()
				if swingSeq == mySeq and freeFlow then
					freeFlow:SetCanChangeTarget(true)
				end
			end)
		end

		if dashDur > 0.02 then
			Vfx.SpawnDashBurst(startOrigin, startDir)
		end

		-- Sync server hitbox check & slash VFX to arrival + blade crossing (like PerformAttack Animation Event)
		local impactDelay = if dashDur > 0.02
			then (dashDur + (if attackKind == "HeavySlam" then 0.10 else 0.06))
			elseif attackKind == "HeavySlam" then 0.18
			elseif attackKind == "HeavyWhirlwind" then 0.14
			else 0.07

		task.delay(impactDelay, function()
			if swingSeq ~= mySeq then
				return
			end
			local liveChar = localPlayer.Character
			if not liveChar or liveChar ~= char or not equippedBlade or equippedBlade.Parent ~= liveChar then
				return
			end
			if isCharacterBlockedFromMelee(liveChar) then
				return
			end

			local hitOrigin, hitDir = computeAttackOriginAndDir(liveChar, lockedTarget)
			Vfx.SpawnSlashVisual(hitOrigin, hitDir, stepForAnim, nil, attackKind)
			SwordAudioClient.PlaySwing(hitOrigin, isHeavy, stepForAnim)
			if opts.OnSwingCameraKick then
				local rightVec = Vector3.new(-hitDir.Z, 0, hitDir.X)
				local kickDir = if attackKind == "HeavySlam" or attackKind == "Jump" or stepForAnim == 3
					then hitDir
					elseif stepForAnim == 2 then -rightVec
					else rightVec
				local kickStrength = if attackKind == "HeavySlam"
					then 0.40
					elseif attackKind == "HeavyWhirlwind" then 0.36
					elseif attackKind == "Jump" then 0.34
					elseif stepForAnim == 3 then 0.28
					elseif attackKind == "Running" then 0.24
					else 0.17
				opts.OnSwingCameraKick(kickDir, kickStrength)
			end
			remotes.MeleeSwing:FireServer(hitOrigin, hitDir, stepForAnim, attackMode)
		end)
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				executeAttack(false)
			elseif input.KeyCode == Enum.KeyCode.Q then
				executeAttack(true)
			elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
				if equippedBlade and localPlayer.Character and equippedBlade.Parent == localPlayer.Character then
					if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
						executeAttack(true)
					else
						rmbDownAt = os.clock()
						rmbDownPos = UserInputService:GetMouseLocation()
					end
				end
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.MouseButton2 then
				return
			end
			local downAt = rmbDownAt
			local downPos = rmbDownPos
			rmbDownAt = nil
			rmbDownPos = nil
			if not downAt or not downPos then
				return
			end
			-- Quick tap RMB (< 0.22s, < 10px drag) triggers Heavy Attack; holding/dragging RMB still orbits camera cleanly
			local elapsed = os.clock() - downAt
			local movedPx = (UserInputService:GetMouseLocation() - downPos).Magnitude
			if elapsed <= 0.22 and movedPx <= 10.0 then
				executeAttack(true)
			end
		end)
	)

	table.insert(
		connections,
		remotes.MeleeVisual.OnClientEvent:Connect(
			function(
				attackerChar: unknown,
				origin: unknown,
				dir: unknown,
				comboIdx: unknown,
				hitPos: unknown,
				rawAttackMode: unknown,
				rawHitLimb: unknown
			)
				if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
					return
				end
				local resolvedHit = if typeof(hitPos) == "Vector3" then hitPos :: Vector3 else nil
				local hitLimb = if typeof(rawHitLimb) == "string" then rawHitLimb :: string else nil
				local idx = if typeof(comboIdx) == "number" then math.clamp(math.floor(comboIdx), 1, 7) else 1
				local remoteKind: MeleeAttackKind? = if rawAttackMode == "HeavyWhirlwind" or idx == 7
					then "HeavyWhirlwind"
					elseif rawAttackMode == "HeavySlam" or idx == 6 then "HeavySlam"
					else nil

				if attackerChar == localPlayer.Character then
					if resolvedHit then
						Vfx.SpawnHitSparks(resolvedHit)
						if hitLimb ~= "Monster" then
							SwordAudioClient.PlayFleshHit(resolvedHit, idx >= 6, idx == 3 or idx >= 6, hitLimb)
						end
						if opts.OnLocalHitConfirm then
							opts.OnLocalHitConfirm(resolvedHit, idx, dir :: Vector3)
						end
					end
					return
				end
				if typeof(attackerChar) == "Instance" and attackerChar:IsA("Model") and opts.OnRemoteSwing then
					opts.OnRemoteSwing(attackerChar :: Model, idx, remoteKind)
				end
				Vfx.SpawnSlashVisual(origin :: Vector3, dir :: Vector3, idx, resolvedHit, remoteKind)
				SwordAudioClient.PlaySwing(origin :: Vector3, idx >= 6, idx)
				if resolvedHit and hitLimb ~= "Monster" then
					SwordAudioClient.PlayFleshHit(resolvedHit, idx >= 6, idx == 3 or idx >= 6, hitLimb)
				end
			end
		)
	)

	SwordAudioClient.Preload()

	local self = {} :: MeleeClient
	function self:TriggerQuickAttack()
		executeAttack(false)
	end
	function self:TriggerHeavyAttack()
		executeAttack(true)
	end
	function self:ApplyDeflectRecoil(extraSec: number)
		-- Sync client swing lock with server FreeFlowDeflect recoil so follow-up clicks never get silently dropped
		nextAttackAllowedAt = math.max(nextAttackAllowedAt, os.clock() + math.max(extraSec, 0.0))
	end
	function self:Destroy()
		clearCharConnections()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		equippedBlade = nil
	end
	return self
end

return MeleeClient
```

### `src/client/survival/MeleeClient/Vfx.luau` (224 lines)

```luau
--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProceduralMeleeAnim = require(Shared:WaitForChild("survival"):WaitForChild("ProceduralMeleeAnim"))

type MeleeAttackKind = ProceduralMeleeAnim.MeleeAttackKind

local function spawnHitSparks(hitPos: Vector3)
	-- Visceral crimson cut flash + dark blood droplets on clean Free-Flow flesh hits (distinct from metallic deflect sparks)
	local slash = Instance.new("Part")
	slash.Name = "MeleeFleshCutFlash"
	slash.Anchored = true
	slash.CanCollide = false
	slash.CanQuery = false
	slash.CanTouch = false
	slash.CastShadow = false
	slash.Material = Enum.Material.Neon
	slash.Color = Color3.fromRGB(196, 28, 32)
	slash.Transparency = 0.24
	slash.Size = Vector3.new(1.75, 0.14, 0.16)
	slash.CFrame = CFrame.new(hitPos) * CFrame.Angles(math.random() * 0.5 - 0.25, math.random() * math.pi, math.rad(26))
	slash.Parent = Workspace
	TweenService:Create(slash, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(2.45, 0.04, 0.06),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(slash, 0.16)

	for i = 1, 6 do
		local drop = Instance.new("Part")
		drop.Name = "MeleeFleshDroplet"
		drop.Anchored = true
		drop.CanCollide = false
		drop.CanQuery = false
		drop.CanTouch = false
		drop.CastShadow = false
		drop.Material = Enum.Material.SmoothPlastic
		drop.Color = if (i % 2) == 0 then Color3.fromRGB(152, 12, 16) else Color3.fromRGB(118, 8, 12)
		drop.Size = Vector3.new(0.15, 0.15, 0.15)
		drop.Position = hitPos
		drop.Parent = Workspace

		local scatter = Vector3.new(
			(math.random() * 2 - 1) * 1.80,
			0.20 + math.random() * 1.05 - 0.30,
			(math.random() * 2 - 1) * 1.80
		)
		TweenService:Create(drop, TweenInfo.new(0.15 + i * 0.018, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = hitPos + scatter,
			Transparency = 1.0,
			Size = Vector3.new(0.03, 0.03, 0.03),
		}):Play()
		Debris:AddItem(drop, 0.30)
	end
end

local function spawnDashBurst(origin: Vector3, dir: Vector3)
	local flat = Vector3.new(dir.X, 0.0, dir.Z)
	local forward = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local streak = Instance.new("Part")
	streak.Name = "FreeFlowDashStreak"
	streak.Anchored = true
	streak.CanCollide = false
	streak.CanQuery = false
	streak.CanTouch = false
	streak.CastShadow = false
	streak.Material = Enum.Material.Neon
	streak.Color = Color3.fromRGB(245, 186, 84)
	streak.Transparency = 0.45
	streak.Size = Vector3.new(0.45, 0.16, 2.8)
	streak.CFrame = CFrame.lookAt(origin + Vector3.new(0, -0.4, 0), origin + forward * 5.0 + Vector3.new(0, -0.4, 0))
	streak.Parent = Workspace
	TweenService:Create(streak, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.10, 0.05, 5.2),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(streak, 0.20)
end

local function spawnWhirlwindVfx(origin: Vector3, hitPos: Vector3?)
	-- Twin spinning 360-degree amber blade arcs + expanding ground shockwave ring
	local ring = Instance.new("Part")
	ring.Name = "ScrapBladeWhirlwindRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(252, 176, 56)
	ring.Transparency = 0.34
	ring.Size = Vector3.new(0.16, 4.2, 4.2)
	ring.CFrame = CFrame.new(origin + Vector3.new(0, -0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, 13.8, 13.8),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(ring, 0.28)

	for _, yawStart in { 0, 180 } do
		local bladeArc = Instance.new("Part")
		bladeArc.Name = "ScrapBladeWhirlwindArc"
		bladeArc.Anchored = true
		bladeArc.CanCollide = false
		bladeArc.CanQuery = false
		bladeArc.CanTouch = false
		bladeArc.CastShadow = false
		bladeArc.Material = Enum.Material.Neon
		bladeArc.Color = Color3.fromRGB(255, 224, 132)
		bladeArc.Transparency = 0.22
		bladeArc.Size = Vector3.new(6.8, 0.16, 1.4)
		bladeArc.CFrame = CFrame.new(origin) * CFrame.Angles(0, math.rad(yawStart), 0) * CFrame.new(0, 0, -3.2)
		bladeArc.Parent = Workspace
		TweenService:Create(bladeArc, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(origin) * CFrame.Angles(0, math.rad(yawStart + 175), 0) * CFrame.new(0, 0, -4.0),
			Transparency = 1.0,
			Size = Vector3.new(8.2, 0.05, 0.45),
		}):Play()
		Debris:AddItem(bladeArc, 0.26)
	end

	if hitPos then
		spawnHitSparks(hitPos)
	end
end

local function spawnSlashVisual(origin: Vector3, dir: Vector3, comboIndex: number, hitPos: Vector3?, attackKind: MeleeAttackKind?)
	local visualCombo = if attackKind == "HeavyWhirlwind" or comboIndex == 7
		then 7
		elseif attackKind == "HeavySlam" or comboIndex == 6 then 6
		elseif attackKind == "Jump" then 5
		elseif attackKind == "Running" and comboIndex == 1 then 4
		else comboIndex

	if visualCombo == 7 then
		spawnWhirlwindVfx(origin, hitPos)
		return
	end

	local forward = if dir.Magnitude > 1e-4 then dir.Unit else Vector3.new(0, 0, -1)
	local startAngle: CFrame
	local endAngle: CFrame
	local arcSize: Vector3
	local arcColor: Color3

	if visualCombo == 6 then
		-- Heavy Overhead Slam: massive heavy golden-amber vertical cleave
		startAngle = CFrame.Angles(math.rad(62), 0, math.rad(90))
		endAngle = CFrame.Angles(math.rad(-64), 0, math.rad(90))
		arcSize = Vector3.new(6.6, 0.28, 2.1)
		arcColor = Color3.fromRGB(255, 174, 48)
	elseif visualCombo == 5 then
		-- Jump Plunging Cleave: dramatic vertical amber crashing arc
		startAngle = CFrame.Angles(math.rad(56), 0, math.rad(90))
		endAngle = CFrame.Angles(math.rad(-58), 0, math.rad(90))
		arcSize = Vector3.new(5.8, 0.22, 1.8)
		arcColor = Color3.fromRGB(245, 168, 52)
	elseif visualCombo == 4 then
		-- Running Dash-Slash: wide low horizontal sweep
		startAngle = CFrame.Angles(0, math.rad(-42), math.rad(14))
		endAngle = CFrame.Angles(0, math.rad(46), math.rad(-10))
		arcSize = Vector3.new(5.2, 0.16, 1.5)
		arcColor = Color3.fromRGB(238, 178, 72)
	elseif visualCombo == 2 then
		-- Hit 2 Backhand: sweeps left-to-right upward
		startAngle = CFrame.Angles(0, math.rad(38), math.rad(-30))
		endAngle = CFrame.Angles(0, math.rad(-40), math.rad(-22))
		arcSize = Vector3.new(4.5, 0.14, 1.35)
		arcColor = Color3.fromRGB(224, 232, 240)
	elseif visualCombo == 3 then
		-- Hit 3 Overhead Finisher: steep vertical crashing arc
		startAngle = CFrame.Angles(math.rad(42), 0, math.rad(88))
		endAngle = CFrame.Angles(math.rad(-46), 0, math.rad(88))
		arcSize = Vector3.new(5.0, 0.18, 1.55)
		arcColor = Color3.fromRGB(230, 155, 46)
	else
		-- Hit 1 Diagonal Cleave: sweeps right-high to left-low
		startAngle = CFrame.Angles(0, math.rad(-36), math.rad(28))
		endAngle = CFrame.Angles(0, math.rad(40), math.rad(22))
		arcSize = Vector3.new(4.4, 0.14, 1.35)
		arcColor = Color3.fromRGB(218, 226, 236)
	end

	local baseCF = CFrame.lookAt(origin + forward * 3.2, origin + forward * 8.0)

	local arc = Instance.new("Part")
	arc.Name = "ScrapBladeSlashVfx"
	arc.Anchored = true
	arc.CanCollide = false
	arc.CanQuery = false
	arc.CanTouch = false
	arc.CastShadow = false
	arc.Material = Enum.Material.Neon
	arc.Color = arcColor
	arc.Transparency = 0.20
	arc.Size = arcSize
	arc.CFrame = baseCF * startAngle
	arc.Parent = Workspace

	TweenService:Create(arc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = baseCF * endAngle,
		Transparency = 1.0,
		Size = Vector3.new(arcSize.X * 1.18, 0.05, arcSize.Z * 0.45),
	}):Play()
	Debris:AddItem(arc, 0.22)

	if hitPos then
		spawnHitSparks(hitPos)
	end
end

return {
	SpawnDashBurst = spawnDashBurst,
	SpawnHitSparks = spawnHitSparks,
	SpawnSlashVisual = spawnSlashVisual,
}
```

### `src/client/WeaponClient.client.luau` (112 lines)

```luau
--!strict
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local WeaponsFolder = ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController')
local WeaponConfig = require(WeaponsFolder:WaitForChild('Config'))
local WeaponController = require(WeaponsFolder)
local WeaponVFX = require(WeaponsFolder:WaitForChild('Vfx'))
local WeaponAudio = require(WeaponsFolder:WaitForChild('Audio'))
local Feel = require(WeaponsFolder:WaitForChild('Feel'))
local WeaponHUD = require(script.Parent:WaitForChild('ui'):WaitForChild('WeaponHud'))

local player = Players.LocalPlayer
local curCtrl = nil
local curHud = nil

local function onCharacter(character)
	if curCtrl then curCtrl:destroy(); curCtrl = nil end
	if curHud then curHud:destroy(); curHud = nil end
	curCtrl = WeaponController.new(character)
	curHud = WeaponHUD.new(character)
end

if player.Character then
	task.spawn(onCharacter, player.Character)
end
player.CharacterAdded:Connect(onCharacter)

-- Replicate slam & hit VFX/SFX from other players cleanly.
task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild('WeaponRemotes', 15)
	if not remotes then return end
	local ev = remotes:WaitForChild('WeaponVFXBroadcast', 10)
	if not ev then return end
	local charging = {}
	ev.OnClientEvent:Connect(function(srcPlayer, kind, weaponId, pos, vec, arg1, arg2)
		local cfg = WeaponConfig.weapons[weaponId]
		if not cfg then return end
		-- Server-decided skill hits are shown to everyone, including the caster.
		if kind == 'skillhit' then
			WeaponVFX.spawnHitFX(pos, -vec.Unit, cfg, arg1 == true)
			WeaponAudio.playHit(pos, cfg.element, arg1 == true)
			Feel.flashTarget(arg2, cfg.primaryColor, 0.25)
			if srcPlayer == player then Feel.impact(vec, 0.6) end
			return
		end
		if srcPlayer == player then return end
		if kind == 'charge' or kind == 'skill' then -- end a remote player's charge effects
			local stop = charging[srcPlayer]
			if stop then stop() end
		end
		if kind == 'charge' then
			local root = srcPlayer.Character and srcPlayer.Character:FindFirstChild('HumanoidRootPart')
			if not root then return end
			local setAura, stopAura = WeaponVFX.chargeAura(root, cfg)
			local setHum, stopHum = WeaponAudio.chargeLoop(root)
			local started = os.clock()
			local conn
			local function stop()
				charging[srcPlayer] = nil
				conn:Disconnect()
				stopAura()
				stopHum()
			end
			conn = game:GetService('RunService').Heartbeat:Connect(function()
				local t = (os.clock() - started) / cfg.skill.chargeTime
				setAura(t)
				setHum(t)
				if t > 2 then stop() end -- the caster was interrupted
			end)
			charging[srcPlayer] = stop
			return
		end
		if kind == 'skill' then
			local sk = cfg.skill
			if sk.kind == 'solarWave' then
				local width = sk.minWidth + (sk.width - sk.minWidth) * arg2
				WeaponVFX.solarWave(pos, vec, arg1, width, arg1 / sk.speed, cfg, arg2)
			elseif sk.kind == 'stormCharge' then
				WeaponVFX.stormCharge(pos, pos + vec * arg1, sk.dashTime, cfg)
			elseif sk.kind == 'phaseStep' then
				WeaponVFX.phaseStep(srcPlayer.Character, pos, pos + vec * arg1, sk.dashTime, sk.detonate, cfg)
			end
			return
		end
		if kind == 'slam' then
			local mat = Enum.Material[arg1] or Enum.Material.Concrete
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			local excl = {}
			local vf = workspace:FindFirstChild('WeaponVFX')
			if vf then table.insert(excl, vf) end
			local ar = workspace:FindFirstChild('CombatTestArena')
			if ar then table.insert(excl, ar) end
			rp.FilterDescendantsInstances = excl
			local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -6, 0), rp)
			local gInst = hit and hit.Instance or nil
			local gCol = if gInst and gInst:IsA('BasePart') then gInst.Color else Color3.fromRGB(130, 130, 128)
			WeaponVFX.spawnGroundSlam(pos, vec, mat, gCol, cfg, arg2 or 1.0, gInst)
			WeaponAudio.playSlam(pos, arg2 or 1.0)
			if weaponId == 'Warhammer' then
				WeaponVFX.lavaCracks(pos, vec, cfg.slamRadius * (arg2 or 1.0) * 0.8, cfg)
			end
		elseif kind == 'hit' then
			WeaponVFX.spawnHitFX(pos, vec, cfg, arg1 == true)
			WeaponAudio.playHit(pos, cfg.element, arg1 == true)
		end
	end)
end)
```

### `src/client/ui/WeaponHud.luau` (178 lines)

```luau
--!strict
-- Compact SHD-styled melee status strip pinned above the weapon strip.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local UserInputService = game:GetService('UserInputService')

local WeaponsConfig = require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController'):WaitForChild('Config'))
local ShdUiTheme = require(script.Parent:WaitForChild('ShdUiTheme'))

local C = ShdUiTheme.Colors
local WeaponHUD = {}
WeaponHUD.__index = WeaponHUD

local function promptLabels(cfg)
	local pref = UserInputService.PreferredInput
	local skill = if cfg and cfg.skill then cfg.skill.name else 'Skill'
	if cfg and cfg.skill and cfg.skill.kind == 'solarWave' then
		skill = 'Hold: ' .. skill
	end
	if pref == Enum.PreferredInput.Gamepad then
		return 'RT COMBO  |  Y ' .. string.upper(skill)
	elseif pref == Enum.PreferredInput.Touch then
		return 'TAP COMBO  |  ' .. string.upper(skill)
	end
	return 'LMB COMBO  |  E ' .. string.upper(skill)
end

function WeaponHUD.new(character)
	local self = setmetatable({}, WeaponHUD)
	self.character = character
	self.player = Players.LocalPlayer
	self.conns = {}
	self.destroyed = false

	local gui = Instance.new('ScreenGui')
	gui.Name = 'WeaponStatusHUD'
	gui.ResetOnSpawn = true
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 12
	gui.Parent = self.player:WaitForChild('PlayerGui')
	self.gui = gui

	local card = Instance.new('Frame')
	card.Name = 'StatusStrip'
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -74)
	card.Size = UDim2.fromOffset(396, 78)
	card.BackgroundColor3 = C.Obsidian
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	self.card = card

	local stroke = ShdUiTheme.AddStroke(card, C.SignalOrange, 1.2, 1)
	self.stroke = stroke
	ShdUiTheme.AddCornerBrackets(card, C.SignalOrange, 7)

	local accentBar = ShdUiTheme.AddLeftAccent(card, C.SignalOrange, 3)
	self.accentBar = accentBar

	local nameLbl = Instance.new('TextLabel')
	nameLbl.Name = 'WeaponName'
	nameLbl.Size = UDim2.fromOffset(230, 22)
	nameLbl.Position = UDim2.fromOffset(18, 9)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = ShdUiTheme.Fonts.Heavy
	nameLbl.TextSize = 16
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextColor3 = C.TextPrimary
	nameLbl.Text = 'SOLARIS BLADE'
	nameLbl.Parent = card
	self.nameLbl = nameLbl

	local subLbl = Instance.new('TextLabel')
	subLbl.Name = 'WeaponSub'
	subLbl.Size = UDim2.fromOffset(240, 16)
	subLbl.Position = UDim2.fromOffset(18, 30)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = ShdUiTheme.Fonts.Mono
	subLbl.TextSize = 12
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = C.TextMuted
	subLbl.Text = 'GREATSWORD // SOLAR'
	subLbl.Parent = card
	self.subLbl = subLbl

	-- 3 tactical diamond combo pips.
	self.pips = {}
	for i = 1, 3 do
		local pip = Instance.new('Frame')
		pip.Name = 'ComboPip' .. i
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.Size = UDim2.fromOffset(12, 12)
		pip.Position = UDim2.new(1, -82 + (i - 1) * 24, 0, 26)
		pip.Rotation = 45
		pip.BackgroundColor3 = C.TrackDark
		pip.BorderSizePixel = 0
		pip.Parent = card
		local ps = ShdUiTheme.AddStroke(pip, C.HairlineBright, 1.2, 0.25)
		table.insert(self.pips, { frame = pip, stroke = ps })
	end

	local cdBg = Instance.new('Frame')
	cdBg.Name = 'SlamCooldownBg'
	cdBg.Size = UDim2.new(1, -30, 0, 4)
	cdBg.Position = UDim2.new(0, 18, 1, -26)
	cdBg.BackgroundColor3 = C.TrackDark
	cdBg.BorderSizePixel = 0
	cdBg.Parent = card

	local cdFill = Instance.new('Frame')
	cdFill.Name = 'SlamCooldownFill'
	cdFill.Size = UDim2.fromScale(1, 1)
	cdFill.BackgroundColor3 = C.SignalOrange
	cdFill.BorderSizePixel = 0
	cdFill.Parent = cdBg
	self.cdFill = cdFill

	local hintLbl = Instance.new('TextLabel')
	hintLbl.Name = 'Hints'
	hintLbl.Size = UDim2.new(1, -30, 0, 16)
	hintLbl.Position = UDim2.new(0, 18, 1, -19)
	hintLbl.BackgroundTransparency = 1
	hintLbl.Font = ShdUiTheme.Fonts.Mono
	hintLbl.TextSize = 12
	hintLbl.TextXAlignment = Enum.TextXAlignment.Left
	hintLbl.TextColor3 = C.TextSecondary
	hintLbl.Text = promptLabels()
	hintLbl.Parent = card
	self.hintLbl = hintLbl

	self:bind()
	return self
end

function WeaponHUD:refresh()
	-- Merged into bottom-center Split Focus Dock (ShdWeaponStripPcLayout / ShdWeaponStripClient)
	if self.gui then
		self.gui.Enabled = false
	end
	self.card.Visible = false
	return
end

function WeaponHUD:bind()
	for _, attr in { 'DuelLockedOn', 'EquippedWeapon', 'WeaponComboStep', 'ShdFirearmEquipped' } do
		table.insert(self.conns, self.character:GetAttributeChangedSignal(attr):Connect(function()
			self:refresh()
		end))
	end
	table.insert(self.conns, UserInputService:GetPropertyChangedSignal('PreferredInput'):Connect(function()
		self.hintLbl.Text = promptLabels(WeaponsConfig.weapons[self.character:GetAttribute('EquippedWeapon')])
	end))
	table.insert(self.conns, RunService.RenderStepped:Connect(function()
		if not self.card.Visible then return end
		local wId = self.character:GetAttribute('EquippedWeapon')
		local cfg = wId and WeaponsConfig.weapons[wId]
		if not cfg then return end
		local readyAt = self.character:GetAttribute('WeaponSlamReadyAt') or 0
		local rem = readyAt - os.clock()
		local pct = if rem <= 0 then 1 else math.clamp(1 - rem / cfg.slamCooldown, 0, 1)
		self.cdFill.Size = UDim2.new(pct, 0, 1, 0)
	end))
	self:refresh()
end

function WeaponHUD:destroy()
	self.destroyed = true
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	if self.gui then self.gui:Destroy(); self.gui = nil end
end

return WeaponHUD
```

### `src/client/ui/ShdWeaponStripClient.luau` (1050 lines)

```luau
--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))
local UiPlatform = require(script.Parent:WaitForChild("UiPlatform"))
local WeaponsFolder = script.Parent:WaitForChild("weapons")
local ShdWeaponStripPcLayout = require(WeaponsFolder:WaitForChild("ShdWeaponStripPcLayout"))
local WeaponsConfig = require(Shared:WaitForChild("WeaponsController"):WaitForChild("Config"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type WeaponStripOptions = {
	CanSwitchWeapon: (() -> boolean)?,
	Remotes: SurvivalRemoteBundle?,
}

export type WeaponSlotSnapshot = {
	Slot: number,
	Tool: Tool,
	WeaponId: string,
	ShortName: string,
	ShortCode: string,
	IsEquipped: boolean,
	IsMelee: boolean,
	AmmoInMag: number,
	MagSize: number,
	AmmoReserve: number,
	AmmoType: string,
	IsReloading: boolean,
}

export type ShdWeaponStripClient = {
	GetOrderedSlots: (self: ShdWeaponStripClient) -> { WeaponSlotSnapshot },
	EquipSlot: (self: ShdWeaponStripClient, slotNumber: number) -> (),
	EquipLastWeapon: (self: ShdWeaponStripClient) -> (),
	CycleNextWeapon: (self: ShdWeaponStripClient) -> (),
	MoveSlot: (self: ShdWeaponStripClient, slotNumber: number, delta: number) -> (),
	RevealTemporary: (self: ShdWeaponStripClient) -> (),
	Destroy: (self: ShdWeaponStripClient) -> (),
}

type ActiveStripLayout = {
	Refresh: (self: ActiveStripLayout, snaps: { any }, activeSnap: any) -> (),
	SetVisible: (self: ActiveStripLayout, visible: boolean) -> (),
	Destroy: (self: ActiveStripLayout) -> (),
}

type MobileSlotTile = {
	Button: TextButton,
	TopAccent: Frame,
	Stroke: UIStroke,
	GlyphHolder: Frame,
	Glyph: Frame?,
	CodeLbl: TextLabel,
	SubLbl: TextLabel,
	LastWeaponId: string,
}

local ShdWeaponStripClient = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

local CANONICAL_PRIORITY: { [string]: number } = table.freeze({
	ScrapCleaverBlade = 1,
	BlockSMG = 2,
	BlockShotgun = 3,
	BlockPistol = 4,
	HeavySniper = 5,
	FrontierRifle = 6,
	TacticalHatchet = 7,
	Greatsword = 8,
	Warhammer = 9,
	Halberd = 10,
	TwinKatanas = 11,
})

local KEYCODE_TO_SLOT: { [Enum.KeyCode]: number } = table.freeze({
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
})

local MAX_SLOTS = math.max(BackpackConfig.MaxHotbarSlots, 6)

local REF_MOBILE_HEIGHT = 402.0
local MOBILE_HERO_W = 166
local MOBILE_HERO_H = 46
local MOBILE_SLOT_W = 40
local MOBILE_SLOT_H = 40
local MOBILE_SLOT_GAP = 3
local MOBILE_SEGMENTS = 8

local function computeMobileStripScale(): number
	local cam = Workspace.CurrentCamera
	local vpY = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize.Y else REF_MOBILE_HEIGHT
	return math.clamp(vpY / REF_MOBILE_HEIGHT, 0.82, 1.05)
end

-- Compact Option 2 Split Focus Dock for Mobile bottom-center:
-- Merges special WeaponHud (3 combo diamonds + skill cooldown), fixed slots 1..N, and weapon silhouette icons
local function createBuiltInMobileWeaponLayout(
	playerGui: Instance,
	maxSlots: number,
	callbacks: { OnQuickCycle: () -> (), OnEquipSlot: (slotNumber: number) -> () }
): (ActiveStripLayout, { RBXScriptConnection })
	local conns: { RBXScriptConnection } = {}
	local slotCount = math.max(1, maxSlots)

	local gui = Instance.new("ScreenGui")
	gui.Name = "ShdWeaponStripMobileHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 13
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local stripRoot = Instance.new("Frame")
	stripRoot.Name = "BottomCenterWeaponStrip"
	stripRoot.AnchorPoint = Vector2.new(0.5, 1)
	stripRoot.Position = UDim2.new(0.5, 0, 1, -10)
	stripRoot.AutomaticSize = Enum.AutomaticSize.X
	stripRoot.Size = UDim2.fromOffset(MOBILE_HERO_W, MOBILE_HERO_H)
	stripRoot.BackgroundTransparency = 1
	stripRoot.Parent = gui

	local stripScale = Instance.new("UIScale")
	stripScale.Scale = computeMobileStripScale()
	stripScale.Parent = stripRoot

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Horizontal
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	listLayout.Padding = UDim.new(0, 4)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = stripRoot

	local heroCard = Instance.new("Frame")
	heroCard.Name = "ActiveWeaponHero"
	heroCard.LayoutOrder = 1
	heroCard.Size = UDim2.fromOffset(MOBILE_HERO_W, MOBILE_HERO_H)
	heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	heroCard.BackgroundTransparency = 0.14
	heroCard.BorderSizePixel = 0
	heroCard.Parent = stripRoot
	ShdUiTheme.AddCorner(heroCard, 4)
	local heroStroke = ShdUiTheme.AddStroke(heroCard, ShdUiTheme.Colors.HairlineBright, 1, 0.45)
	local heroAccent = ShdUiTheme.AddLeftAccent(heroCard, ShdUiTheme.Colors.SignalOrange, 3)

	local heroGlyphHolder = Instance.new("Frame")
	heroGlyphHolder.Position = UDim2.fromOffset(7, 5)
	heroGlyphHolder.Size = UDim2.fromOffset(24, 11)
	heroGlyphHolder.BackgroundTransparency = 1
	heroGlyphHolder.Parent = heroCard
	local heroGlyph: Frame? = nil
	local lastHeroWeaponId = ""

	local heroName = Instance.new("TextLabel")
	heroName.Position = UDim2.fromOffset(33, 3)
	heroName.Size = UDim2.new(1, -86, 0, 14)
	heroName.BackgroundTransparency = 1
	heroName.Font = ShdUiTheme.Fonts.Heavy
	heroName.TextSize = 10
	heroName.TextXAlignment = Enum.TextXAlignment.Left
	heroName.TextTruncate = Enum.TextTruncate.AtEnd
	heroName.TextColor3 = ShdUiTheme.Colors.TextPrimary
	heroName.Text = "UNARMED"
	heroName.Parent = heroCard

	local heroReadout = Instance.new("TextLabel")
	heroReadout.AnchorPoint = Vector2.new(1, 0)
	heroReadout.Position = UDim2.new(1, -6, 0, 3)
	heroReadout.Size = UDim2.fromOffset(50, 14)
	heroReadout.BackgroundTransparency = 1
	heroReadout.Font = ShdUiTheme.Fonts.Mono
	heroReadout.TextSize = 10
	heroReadout.TextXAlignment = Enum.TextXAlignment.Right
	heroReadout.TextColor3 = ShdUiTheme.Colors.TextPrimary
	heroReadout.Text = "--"
	heroReadout.Parent = heroCard

	local comboRow = Instance.new("Frame")
	comboRow.Name = "ComboPips"
	comboRow.AnchorPoint = Vector2.new(1, 0)
	comboRow.Position = UDim2.new(1, -6, 0, 5)
	comboRow.Size = UDim2.fromOffset(36, 10)
	comboRow.BackgroundTransparency = 1
	comboRow.Visible = false
	comboRow.Parent = heroCard
	local comboPips: { Frame } = {}
	for i = 1, 3 do
		local p = Instance.new("Frame")
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = UDim2.fromOffset((i - 1) * 12 + 5, 5)
		p.Size = UDim2.fromOffset(7, 7)
		p.Rotation = 45
		p.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		p.BorderSizePixel = 0
		p.Parent = comboRow
		ShdUiTheme.AddStroke(p, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		comboPips[i] = p
	end

	local segRow = Instance.new("Frame")
	segRow.Position = UDim2.fromOffset(7, 22)
	segRow.Size = UDim2.new(1, -13, 0, 4)
	segRow.BackgroundTransparency = 1
	segRow.Parent = heroCard
	local segLayout = Instance.new("UIListLayout")
	segLayout.FillDirection = Enum.FillDirection.Horizontal
	segLayout.Padding = UDim.new(0, 2)
	segLayout.SortOrder = Enum.SortOrder.LayoutOrder
	segLayout.Parent = segRow
	local segs: { Frame } = {}
	for i = 1, MOBILE_SEGMENTS do
		local s = Instance.new("Frame")
		s.LayoutOrder = i
		s.Size = UDim2.new(1 / MOBILE_SEGMENTS, -2, 1, 0)
		s.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		s.BorderSizePixel = 0
		s.Parent = segRow
		segs[i] = s
	end

	local cdTrack = Instance.new("Frame")
	cdTrack.Name = "SkillCooldownTrack"
	cdTrack.Position = UDim2.fromOffset(7, 22)
	cdTrack.Size = UDim2.new(1, -13, 0, 4)
	cdTrack.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
	cdTrack.BorderSizePixel = 0
	cdTrack.Visible = false
	cdTrack.Parent = heroCard
	local cdFill = Instance.new("Frame")
	cdFill.Size = UDim2.fromScale(1, 1)
	cdFill.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	cdFill.BorderSizePixel = 0
	cdFill.Parent = cdTrack

	local heroSub = Instance.new("TextLabel")
	heroSub.Position = UDim2.fromOffset(7, 30)
	heroSub.Size = UDim2.new(1, -13, 0, 11)
	heroSub.BackgroundTransparency = 1
	heroSub.Font = ShdUiTheme.Fonts.Mono
	heroSub.TextSize = 8
	heroSub.TextXAlignment = Enum.TextXAlignment.Left
	heroSub.TextTruncate = Enum.TextTruncate.AtEnd
	heroSub.TextColor3 = ShdUiTheme.Colors.TextMuted
	heroSub.Text = ""
	heroSub.Parent = heroCard

	local fixedStrip = Instance.new("Frame")
	fixedStrip.Name = "FixedWeaponStrip"
	fixedStrip.LayoutOrder = 2
	fixedStrip.AutomaticSize = Enum.AutomaticSize.X
	fixedStrip.Size = UDim2.fromOffset(0, MOBILE_SLOT_H + 6)
	fixedStrip.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	fixedStrip.BackgroundTransparency = 0.22
	fixedStrip.BorderSizePixel = 0
	fixedStrip.Parent = stripRoot
	ShdUiTheme.AddCorner(fixedStrip, 4)
	ShdUiTheme.AddStroke(fixedStrip, ShdUiTheme.Colors.Hairline, 1, 0.5)
	local rPad = Instance.new("UIPadding")
	rPad.PaddingLeft = UDim.new(0, 3)
	rPad.PaddingRight = UDim.new(0, 3)
	rPad.PaddingTop = UDim.new(0, 3)
	rPad.PaddingBottom = UDim.new(0, 3)
	rPad.Parent = fixedStrip
	local rLayout = Instance.new("UIListLayout")
	rLayout.FillDirection = Enum.FillDirection.Horizontal
	rLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rLayout.Padding = UDim.new(0, MOBILE_SLOT_GAP)
	rLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rLayout.Parent = fixedStrip

	local tiles: { MobileSlotTile } = {}
	for slotIdx = 1, slotCount do
		local btn = Instance.new("TextButton")
		btn.Name = "WeaponSlot_" .. tostring(slotIdx)
		btn.Size = UDim2.fromOffset(MOBILE_SLOT_W, MOBILE_SLOT_H)
		btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		btn.BackgroundTransparency = 0.22
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = slotIdx
		btn.Visible = false
		btn.ClipsDescendants = true
		btn.Parent = fixedStrip
		ShdUiTheme.AddCorner(btn, 3)

		local stroke = ShdUiTheme.AddStroke(btn, ShdUiTheme.Colors.Hairline, 1, 0.42)

		local topAccent = Instance.new("Frame")
		topAccent.Size = UDim2.new(1, 0, 0, 2)
		topAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		topAccent.BorderSizePixel = 0
		topAccent.Visible = false
		topAccent.Parent = btn

		local gHolder = Instance.new("Frame")
		gHolder.AnchorPoint = Vector2.new(0.5, 0)
		gHolder.Position = UDim2.new(0.5, 0, 0, 6)
		gHolder.Size = UDim2.fromOffset(24, 11)
		gHolder.BackgroundTransparency = 1
		gHolder.Parent = btn

		local codeLbl = Instance.new("TextLabel")
		codeLbl.Position = UDim2.fromOffset(2, 19)
		codeLbl.Size = UDim2.new(1, -4, 0, 10)
		codeLbl.BackgroundTransparency = 1
		codeLbl.Font = ShdUiTheme.Fonts.Bold
		codeLbl.TextSize = 7
		codeLbl.TextXAlignment = Enum.TextXAlignment.Center
		codeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		codeLbl.Text = "--"
		codeLbl.Parent = btn

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(2, 28)
		subLbl.Size = UDim2.new(1, -4, 0, 10)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = ShdUiTheme.Fonts.Mono
		subLbl.TextSize = 7
		subLbl.TextXAlignment = Enum.TextXAlignment.Center
		subLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
		subLbl.Text = "EMPTY"
		subLbl.Visible = false
		subLbl.Parent = btn

		local capturedSlot = slotIdx
		table.insert(conns, btn.Activated:Connect(function()
			callbacks.OnEquipSlot(capturedSlot)
		end))

		tiles[slotIdx] = {
			Button = btn,
			TopAccent = topAccent,
			Stroke = stroke,
			GlyphHolder = gHolder,
			Glyph = nil,
			CodeLbl = codeLbl,
			SubLbl = subLbl,
			LastWeaponId = "",
		}
	end

	local activeSpecialWeaponId: string? = nil
	table.insert(conns, RunService.RenderStepped:Connect(function()
		if not activeSpecialWeaponId then
			return
		end
		local char = localPlayer.Character
		if not char then
			return
		end
		local wCfg = WeaponsConfig.weapons[activeSpecialWeaponId]
		if not wCfg then
			return
		end
		local step = char:GetAttribute("WeaponComboStep") or 0
		for i = 1, 3 do
			comboPips[i].BackgroundColor3 = if i <= (if typeof(step) == "number" then step else 0)
				then wCfg.primaryColor
				else ShdUiTheme.Colors.TrackDark
		end
		local readyAt = char:GetAttribute("WeaponSlamReadyAt")
		local cd = math.max(0.1, wCfg.slamCooldown or 5.0)
		if typeof(readyAt) == "number" and readyAt > os.clock() then
			local rem = readyAt - os.clock()
			cdFill.Size = UDim2.new(math.clamp(1 - rem / cd, 0, 1), 0, 1, 0)
			cdFill.BackgroundColor3 = ShdUiTheme.Colors.HairlineBright
		else
			cdFill.Size = UDim2.fromScale(1, 1)
			cdFill.BackgroundColor3 = wCfg.primaryColor or ShdUiTheme.Colors.SignalOrange
		end
	end))

	local camConn: RBXScriptConnection? = nil
	local function bindViewportScale(cam: Camera?)
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		stripScale.Scale = computeMobileStripScale()
		if cam then
			local c = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				stripScale.Scale = computeMobileStripScale()
			end)
			camConn = c
			table.insert(conns, c)
		end
	end
	bindViewportScale(Workspace.CurrentCamera)
	table.insert(conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindViewportScale(Workspace.CurrentCamera)
	end))

	local function updateHeroGlyph(wId: string, color: Color3)
		if lastHeroWeaponId ~= wId then
			lastHeroWeaponId = wId
			if heroGlyph then
				heroGlyph:Destroy()
				heroGlyph = nil
			end
			if wId ~= "" then
				heroGlyph = ShdUiTheme.CreateWeaponGlyph(heroGlyphHolder, wId, color)
			end
		elseif heroGlyph then
			ShdUiTheme.SetWeaponGlyphColor(heroGlyph, color)
		end
	end

	local handle: ActiveStripLayout = {
		Refresh = function(_self: ActiveStripLayout, snaps: { any }, activeSnap: any)
			local infAmmo = localPlayer:GetAttribute("DevInfiniteAmmo") == true
			activeSpecialWeaponId = nil

			if activeSnap then
				local isMelee = activeSnap.IsMelee == true
				local reloading = activeSnap.IsReloading == true
				local inMag = math.max(0, math.floor(activeSnap.AmmoInMag or 0))
				local magSz = math.max(1, math.floor(activeSnap.MagSize or 1))
				local reserve = math.max(0, math.floor(activeSnap.AmmoReserve or 0))
				local isEmpty = (not isMelee) and (not infAmmo) and (not reloading) and inMag <= 0 and reserve <= 0
				local isMagDry = (not isMelee) and (not infAmmo) and (not reloading) and inMag <= 0 and reserve > 0
				local spCfg = WeaponsConfig.weapons[activeSnap.WeaponId]

				heroName.Text = ShdUiTheme.FormatWeaponName(activeSnap.WeaponId)

				if spCfg then
					activeSpecialWeaponId = activeSnap.WeaponId
					heroReadout.Visible = false
					comboRow.Visible = true
					segRow.Visible = false
					cdTrack.Visible = true
					heroAccent.BackgroundColor3 = spCfg.primaryColor
					heroStroke.Color = ShdUiTheme.Colors.HairlineBright
					heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
					local skillName = if spCfg.skill then string.upper(spCfg.skill.name) else "SKILL"
					heroSub.Text = "TAP | " .. skillName
					updateHeroGlyph(activeSnap.WeaponId, spCfg.primaryColor)
				else
					heroReadout.Visible = true
					comboRow.Visible = false
					segRow.Visible = true
					cdTrack.Visible = false
					heroSub.Text = ShdUiTheme.FormatWeaponSubTag(activeSnap.WeaponId)

					local filled = MOBILE_SEGMENTS
					local segColor = ShdUiTheme.Colors.SignalOrange
					local glyphCol = ShdUiTheme.Colors.TextPrimary
					if isMelee then
						heroReadout.Text = "MELEE"
						heroReadout.TextColor3 = ShdUiTheme.Colors.TextSecondary
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.HairlineBright
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
					elseif infAmmo then
						heroReadout.Text = "INF"
						heroReadout.TextColor3 = ShdUiTheme.Colors.SafeEmerald
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
						heroStroke.Color = ShdUiTheme.Colors.SafeEmerald
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SafeBg
						segColor = ShdUiTheme.Colors.SafeEmerald
						glyphCol = ShdUiTheme.Colors.SafeEmerald
					elseif reloading then
						heroReadout.Text = "RLD"
						heroReadout.TextColor3 = ShdUiTheme.Colors.SignalOrange
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.SignalOrange
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						filled = 4
					elseif isEmpty then
						heroReadout.Text = "EMPTY"
						heroReadout.TextColor3 = ShdUiTheme.Colors.CriticalRed
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
						heroStroke.Color = ShdUiTheme.Colors.CriticalRed
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						segColor = ShdUiTheme.Colors.CriticalRed
						glyphCol = ShdUiTheme.Colors.CriticalRed
						filled = 0
					elseif isMagDry then
						heroReadout.Text = string.format("00/%02d", reserve)
						heroReadout.TextColor3 = ShdUiTheme.Colors.CriticalRed
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
						heroStroke.Color = ShdUiTheme.Colors.CriticalRed
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						glyphCol = ShdUiTheme.Colors.CriticalRed
						filled = 0
					else
						heroReadout.Text = string.format("%02d/%02d", inMag, reserve)
						heroReadout.TextColor3 = ShdUiTheme.Colors.TextPrimary
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.HairlineBright
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						filled = math.clamp(math.ceil((inMag / magSz) * MOBILE_SEGMENTS), 1, MOBILE_SEGMENTS)
					end
					updateHeroGlyph(activeSnap.WeaponId, glyphCol)
					for i = 1, MOBILE_SEGMENTS do
						segs[i].BackgroundColor3 = if i <= filled then segColor else ShdUiTheme.Colors.TrackDark
					end
				end
			else
				heroName.Text = "UNARMED"
				heroReadout.Visible = true
				heroReadout.Text = "--"
				heroReadout.TextColor3 = ShdUiTheme.Colors.TextMuted
				comboRow.Visible = false
				segRow.Visible = true
				cdTrack.Visible = false
				heroSub.Text = ""
				heroAccent.BackgroundColor3 = ShdUiTheme.Colors.Hairline
				heroStroke.Color = ShdUiTheme.Colors.Hairline
				heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
				updateHeroGlyph("", ShdUiTheme.Colors.TextMuted)
				for i = 1, MOBILE_SEGMENTS do
					segs[i].BackgroundColor3 = ShdUiTheme.Colors.TrackDark
				end
			end

			-- Keep slots 1..N permanently fixed in order
			local visibleCount = 0
			for i = 1, slotCount do
				local tile = tiles[i]
				local snap = snaps[i]
				if snap then
					visibleCount += 1
					local isEq = snap.IsEquipped == true
					local isEmpty = (not snap.IsMelee) and (not infAmmo) and (not snap.IsReloading) and (snap.AmmoInMag or 0) <= 0 and (snap.AmmoReserve or 0) <= 0
					local spCfg = WeaponsConfig.weapons[snap.WeaponId]
					local accentCol = if isEmpty
						then ShdUiTheme.Colors.CriticalRed
						elseif spCfg then spCfg.primaryColor
						else ShdUiTheme.Colors.SignalOrange

					tile.Button.Visible = true
					tile.CodeLbl.Text = tostring(snap.ShortCode or "---")
					tile.TopAccent.Visible = isEq or isEmpty
					tile.TopAccent.BackgroundColor3 = accentCol
					tile.SubLbl.Visible = isEmpty

					local iconColor = if isEmpty
						then ShdUiTheme.Colors.CriticalRed
						elseif isEq then accentCol
						else ShdUiTheme.Colors.TextSecondary

					if tile.LastWeaponId ~= snap.WeaponId then
						tile.LastWeaponId = snap.WeaponId
						if tile.Glyph then
							tile.Glyph:Destroy()
						end
						tile.Glyph = ShdUiTheme.CreateWeaponGlyph(tile.GlyphHolder, snap.WeaponId, iconColor)
					elseif tile.Glyph then
						ShdUiTheme.SetWeaponGlyphColor(tile.Glyph, iconColor)
					end

					if isEmpty then
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						tile.Button.BackgroundTransparency = 0.06
						tile.Stroke.Color = ShdUiTheme.Colors.CriticalRed
						tile.Stroke.Transparency = 0.08
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
					elseif isEq then
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
						tile.Button.BackgroundTransparency = 0.04
						tile.Stroke.Color = accentCol
						tile.Stroke.Transparency = 0.05
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
					else
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
						tile.Button.BackgroundTransparency = 0.24
						tile.Stroke.Color = ShdUiTheme.Colors.Hairline
						tile.Stroke.Transparency = 0.42
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
					end
				else
					tile.Button.Visible = false
				end
			end
			fixedStrip.Visible = visibleCount > 0
		end,
		SetVisible = function(_self: ActiveStripLayout, visible: boolean)
			if gui.Enabled ~= visible then
				gui.Enabled = visible
			end
		end,
		Destroy = function(_self: ActiveStripLayout)
			gui:Destroy()
		end,
	}

	return handle, conns
end

local function disableLegacyCoreGuis()
	task.spawn(function()
		for _ = 1, 40 do
			local okA = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
			local okB = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			end)
			local okC = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			end)
			if okA and okB and okC then
				break
			end
			task.wait(0.25)
		end
	end)
end

function ShdWeaponStripClient.new(options: WeaponStripOptions?): ShdWeaponStripClient
	local opts: WeaponStripOptions = options or {}
	local connections: { RBXScriptConnection } = {}
	local invConnections: { RBXScriptConnection } = {}
	local toolAttrConnections: { RBXScriptConnection } = {}
	local destroyed = false

	disableLegacyCoreGuis()

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local equipSlotInternal: (slotNumber: number) -> ()
	local cycleNextInternal: () -> ()

	local stripCallbacks = {
		OnQuickCycle = function()
			cycleNextInternal()
		end,
		OnEquipSlot = function(slotNumber: number)
			equipSlotInternal(slotNumber)
		end,
	}

	local isMobilePlatform = UiPlatform.Select(false, true)
	local activeLayout: ActiveStripLayout
	local layoutConnections: { RBXScriptConnection }

	if isMobilePlatform or typeof((ShdWeaponStripPcLayout :: any).Create) ~= "function" then
		activeLayout, layoutConnections = createBuiltInMobileWeaponLayout(playerGui, MAX_SLOTS, stripCallbacks)
	else
		activeLayout, layoutConnections = (ShdWeaponStripPcLayout :: any).Create(playerGui, MAX_SLOTS, stripCallbacks)
	end

	for _, conn in layoutConnections do
		table.insert(connections, conn)
	end

	local orderedTools: { Tool } = {}
	local customRankByName: { [string]: number } = {}
	local lastEquippedSlot = 1
	local currentEquippedSlot = 0

	local function resolveToolOrder(tool: Tool): number
		local serverSlot = tool:GetAttribute("HotbarSlotIndex")
		if typeof(serverSlot) == "number" and serverSlot >= 1 and serverSlot <= 8 then
			return serverSlot
		end
		local attrId = tool:GetAttribute("WeaponId")
		local key = if typeof(attrId) == "string" and attrId ~= "" then attrId else tool.Name
		local custom = customRankByName[key] or customRankByName[tool.Name]
		if custom then
			return custom
		end
		return CANONICAL_PRIORITY[key] or CANONICAL_PRIORITY[tool.Name] or 99
	end

	local function collectTools(): { Tool }
		local found: { Tool } = {}
		local seen: { [Tool]: boolean } = {}
		local char = localPlayer.Character
		local backpack = localPlayer:FindFirstChildOfClass("Backpack")

		local function scanContainer(container: Instance?)
			if not container then
				return
			end
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and not seen[child] then
					seen[child] = true
					table.insert(found, child)
				end
			end
		end

		scanContainer(char)
		scanContainer(backpack)

		table.sort(found, function(a: Tool, b: Tool)
			local oa = resolveToolOrder(a)
			local ob = resolveToolOrder(b)
			if oa ~= ob then
				return oa < ob
			end
			return a.Name < b.Name
		end)

		return found
	end

	local function buildSnapshotList(): { WeaponSlotSnapshot }
		local list = collectTools()
		orderedTools = list
		local char = localPlayer.Character
		local out: { WeaponSlotSnapshot } = {}
		for i = 1, math.min(#list, MAX_SLOTS) do
			local t = list[i]
			local attrId = t:GetAttribute("WeaponId")
			local wId = if typeof(attrId) == "string" and attrId ~= "" then attrId else t.Name
			local isEq = char ~= nil and t.Parent == char
			local isSpecialMelee = (typeof(attrId) == "string" and attrId ~= "" and t:GetAttribute("IsBallisticGun") ~= true)
			local isMelee = MeleeConfig.IsMeleeBlade(t) or isSpecialMelee
			local magSize = 0
			local ammoInMag = 0
			local ammoReserve = 0
			local ammoType = ""
			local reloading = false
			if not isMelee and WeaponConfig.IsBallisticGun(t) then
				local st = WeaponConfig.ReadFromTool(t)
				magSize = st.MagSize
				ammoType = st.AmmoType
				local rawAmmo = t:GetAttribute(ATTR.AmmoInMag)
				ammoInMag = if typeof(rawAmmo) == "number" then math.max(0, math.floor(rawAmmo)) else magSize
				local rawRes = localPlayer:GetAttribute(BackpackConfig.GetReserveAttrName(ammoType))
				ammoReserve = if typeof(rawRes) == "number" and rawRes == rawRes then math.max(0, math.floor(rawRes)) else 0
				reloading = t:GetAttribute(ATTR.IsReloading) == true
			end
			table.insert(out, {
				Slot = i,
				Tool = t,
				WeaponId = wId,
				ShortName = ShdUiTheme.FormatWeaponName(wId),
				ShortCode = ShdUiTheme.FormatWeaponCode(wId),
				IsEquipped = isEq,
				IsMelee = isMelee,
				AmmoInMag = ammoInMag,
				MagSize = magSize,
				AmmoReserve = ammoReserve,
				AmmoType = ammoType,
				IsReloading = reloading,
			})
		end
		return out
	end

	local function refreshLayout()
		local snaps = buildSnapshotList()
		local activeSnap: WeaponSlotSnapshot? = nil
		local newEquippedSlot = 0
		for _, s in snaps do
			if s.IsEquipped then
				activeSnap = s
				newEquippedSlot = s.Slot
				break
			end
		end
		if newEquippedSlot > 0 and newEquippedSlot ~= currentEquippedSlot then
			if currentEquippedSlot > 0 then
				lastEquippedSlot = currentEquippedSlot
			end
			currentEquippedSlot = newEquippedSlot
		elseif newEquippedSlot == 0 then
			currentEquippedSlot = 0
		end

		activeLayout:Refresh(snaps :: any, activeSnap :: any)
	end

	equipSlotInternal = function(slotNumber: number)
		if opts.CanSwitchWeapon and not opts.CanSwitchWeapon() then
			return
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not char or not hum or hum.Health <= 0 then
			return
		end

		orderedTools = collectTools()
		local tool = orderedTools[slotNumber]
		if not tool or not tool.Parent then
			return
		end

		if tool.Parent == char then
			hum:UnequipTools()
		else
			if currentEquippedSlot > 0 and currentEquippedSlot ~= slotNumber then
				lastEquippedSlot = currentEquippedSlot
			end
			hum:EquipTool(tool)
		end
		localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
		refreshLayout()
	end

	cycleNextInternal = function()
		orderedTools = collectTools()
		local count = math.min(#orderedTools, MAX_SLOTS)
		if count <= 0 then
			return
		end
		local nextSlot = if currentEquippedSlot >= 1 and currentEquippedSlot < count
			then currentEquippedSlot + 1
			else 1
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local tool = orderedTools[nextSlot]
		if char and hum and hum.Health > 0 and tool and tool.Parent then
			if currentEquippedSlot > 0 and currentEquippedSlot ~= nextSlot then
				lastEquippedSlot = currentEquippedSlot
			end
			hum:EquipTool(tool)
			localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
			refreshLayout()
		end
	end

	local function equipLastInternal()
		if localPlayer:GetAttribute("ShdTerminalOpen") == true then
			return
		end
		orderedTools = collectTools()
		local count = math.min(#orderedTools, MAX_SLOTS)
		if count <= 0 then
			return
		end
		local target = math.clamp(lastEquippedSlot, 1, count)
		if target == currentEquippedSlot and count >= 2 then
			target = if currentEquippedSlot == 1 then 2 else 1
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local tool = orderedTools[target]
		if char and hum and hum.Health > 0 and tool and tool.Parent then
			if currentEquippedSlot > 0 then
				lastEquippedSlot = currentEquippedSlot
			end
			hum:EquipTool(tool)
			localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
			refreshLayout()
		end
	end

	local function clearToolAttrConnections()
		for _, c in toolAttrConnections do
			c:Disconnect()
		end
		table.clear(toolAttrConnections)
	end

	local function rebindToolAttributes()
		clearToolAttrConnections()
		for _, t in collectTools() do
			table.insert(toolAttrConnections, t:GetAttributeChangedSignal(ATTR.AmmoInMag):Connect(refreshLayout))
			table.insert(toolAttrConnections, t:GetAttributeChangedSignal(ATTR.IsReloading):Connect(refreshLayout))
			table.insert(toolAttrConnections, t:GetAttributeChangedSignal("HotbarSlotIndex"):Connect(refreshLayout))
		end
	end

	local function clearInvConnections()
		clearToolAttrConnections()
		for _, conn in invConnections do
			conn:Disconnect()
		end
		table.clear(invConnections)
	end

	local function bindInventoryWatchers()
		clearInvConnections()
		local char = localPlayer.Character
		local backpack = localPlayer:FindFirstChildOfClass("Backpack")

		local function onContainerChanged(c: Instance)
			if c:IsA("Tool") then
				rebindToolAttributes()
				refreshLayout()
			end
		end

		if char then
			table.insert(invConnections, char.ChildAdded:Connect(onContainerChanged))
			table.insert(invConnections, char.ChildRemoved:Connect(onContainerChanged))
		end
		if backpack then
			table.insert(invConnections, backpack.ChildAdded:Connect(onContainerChanged))
			table.insert(invConnections, backpack.ChildRemoved:Connect(onContainerChanged))
		end

		rebindToolAttributes()
		refreshLayout()
	end

	table.insert(
		connections,
		localPlayer.CharacterAdded:Connect(function()
			task.defer(bindInventoryWatchers)
		end)
	)
	table.insert(
		connections,
		localPlayer.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Backpack") then
				task.defer(bindInventoryWatchers)
			end
		end)
	)
	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		table.insert(
			connections,
			localPlayer:GetAttributeChangedSignal(BackpackConfig.GetReserveAttrName(ammoType)):Connect(function()
				localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
				refreshLayout()
			end)
		)
	end
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("DevInfiniteAmmo"):Connect(refreshLayout)
	)
	bindInventoryWatchers()

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if localPlayer:GetAttribute("ShdTerminalOpen") == true then
				return
			end
			local slot = KEYCODE_TO_SLOT[input.KeyCode]
			if slot then
				equipSlotInternal(slot)
			elseif input.KeyCode == Enum.KeyCode.Q then
				equipLastInternal()
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or input.UserInputType ~= Enum.UserInputType.MouseWheel then
				return
			end
			if localPlayer:GetAttribute("ShdTerminalOpen") == true then
				return
			end
			local altHeld = UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightAlt)
			if not altHeld then
				return
			end
			orderedTools = collectTools()
			local count = math.min(#orderedTools, MAX_SLOTS)
			if count == 0 then
				return
			end
			local step = if input.Position.Z > 0 then -1 else 1
			local nextIdx = currentEquippedSlot + step
			if nextIdx < 1 then
				nextIdx = count
			elseif nextIdx > count then
				nextIdx = 1
			end
			equipSlotInternal(nextIdx)
		end)
	)

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			if destroyed then
				return
			end
			activeLayout:SetVisible(
				localPlayer:GetAttribute("ShdTerminalOpen") ~= true
					and localPlayer:GetAttribute("ShdScopeZoomActive") ~= true
			)
		end)
	)

	local self: ShdWeaponStripClient = {
		GetOrderedSlots = function(_self: ShdWeaponStripClient): { WeaponSlotSnapshot }
			return buildSnapshotList()
		end,
		EquipSlot = function(_self: ShdWeaponStripClient, slotNumber: number)
			equipSlotInternal(slotNumber)
		end,
		EquipLastWeapon = function(_self: ShdWeaponStripClient)
			equipLastInternal()
		end,
		CycleNextWeapon = function(_self: ShdWeaponStripClient)
			cycleNextInternal()
		end,
		MoveSlot = function(_self: ShdWeaponStripClient, slotNumber: number, delta: number)
			local snaps = buildSnapshotList()
			local targetSlot = slotNumber + (if delta > 0 then 1 else -1)
			if slotNumber < 1 or slotNumber > #snaps or targetSlot < 1 or targetSlot > #snaps then
				return
			end
			customRankByName[snaps[slotNumber].WeaponId] = targetSlot
			customRankByName[snaps[targetSlot].WeaponId] = slotNumber
			if opts.Remotes then
				opts.Remotes.BackpackAction:FireServer("MoveHotbarSlot", slotNumber, delta)
			end
			localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
			refreshLayout()
		end,
		RevealTemporary = function(_self: ShdWeaponStripClient)
			localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
		end,
		Destroy = function(_self: ShdWeaponStripClient)
			if destroyed then
				return
			end
			destroyed = true
			clearInvConnections()
			for _, c in connections do
				c:Disconnect()
			end
			table.clear(connections)
			activeLayout:Destroy()
		end,
	}

	return self
end

return ShdWeaponStripClient
```

### `src/client/ui/weapons/ShdWeaponStripPcLayout.luau` (598 lines)

```luau
--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local WeaponsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponsController"):WaitForChild("Config"))

export type WeaponLayoutSlot = {
	Slot: number,
	WeaponId: string,
	ShortCode: string,
	IsEquipped: boolean,
	IsMelee: boolean,
	AmmoInMag: number,
	MagSize: number,
	AmmoReserve: number,
	IsReloading: boolean,
}

export type WeaponStripLayout = {
	Gui: ScreenGui,
	Refresh: (self: WeaponStripLayout, snaps: { WeaponLayoutSlot }, activeSnap: WeaponLayoutSlot?) -> (),
	SetVisible: (self: WeaponStripLayout, visible: boolean) -> (),
	Destroy: (self: WeaponStripLayout) -> (),
}

export type WeaponStripLayoutCallbacks = {
	OnQuickCycle: () -> (),
	OnEquipSlot: (slotNumber: number) -> (),
}

type FixedSlotTile = {
	Button: TextButton,
	TopBar: Frame,
	Stroke: UIStroke,
	KeyLbl: TextLabel,
	GlyphHolder: Frame,
	Glyph: Frame?,
	CodeLbl: TextLabel,
	EmptyTag: TextLabel,
	LastWeaponId: string,
}

local ShdWeaponStripPcLayout = {}

local SEGMENT_COUNT = 8
local HERO_W = 224
local HERO_H = 56
local SLOT_W = 48
local SLOT_H = 48
local SLOT_GAP = 4

local function computePcScale(): number
	local cam = Workspace.CurrentCamera
	local vpY = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize.Y else 720
	return math.clamp(vpY / 720, 0.86, 1.12)
end

-- Compact Option 2 Split Focus Dock (fixed bottom-center):
-- Active Hero merges Special WeaponHud (3 combo diamonds, skill [E] cooldown bar, skill hint)
-- Fixed Slot Strip keeps slots 1..6 permanently in order with procedural weapon silhouette icons
function ShdWeaponStripPcLayout.Create(
	playerGui: Instance,
	maxSlots: number,
	callbacks: WeaponStripLayoutCallbacks
): (WeaponStripLayout, { RBXScriptConnection })
	local localPlayer = Players.LocalPlayer
	local conns: { RBXScriptConnection } = {}
	local slotCount = math.max(1, maxSlots)

	local gui = Instance.new("ScreenGui")
	gui.Name = "ShdWeaponSelectorGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 14
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true
	gui.Parent = playerGui

	local dock = Instance.new("Frame")
	dock.Name = "SplitFocusWeaponDock"
	dock.AnchorPoint = Vector2.new(0.5, 1)
	dock.Position = UDim2.new(0.5, 0, 1, -14)
	dock.AutomaticSize = Enum.AutomaticSize.X
	dock.Size = UDim2.fromOffset(HERO_W, HERO_H)
	dock.BackgroundTransparency = 1
	dock.Parent = gui

	local dockScale = Instance.new("UIScale")
	dockScale.Scale = computePcScale()
	dockScale.Parent = dock

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dockLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	dockLayout.Padding = UDim.new(0, 6)
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.Parent = dock

	-- Left compact Active Weapon Hero (merges WeaponHud combo pips + skill cooldown)
	local heroCard = Instance.new("Frame")
	heroCard.Name = "ActiveWeaponHero"
	heroCard.LayoutOrder = 1
	heroCard.Size = UDim2.fromOffset(HERO_W, HERO_H)
	heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	heroCard.BackgroundTransparency = 0.14
	heroCard.BorderSizePixel = 0
	heroCard.Parent = dock
	ShdUiTheme.AddCorner(heroCard, 4)

	local heroStroke = ShdUiTheme.AddStroke(heroCard, ShdUiTheme.Colors.HairlineBright, 1, 0.42)
	local heroAccent = ShdUiTheme.AddLeftAccent(heroCard, ShdUiTheme.Colors.SignalOrange, 3)

	local heroGlyphHolder = Instance.new("Frame")
	heroGlyphHolder.Position = UDim2.fromOffset(10, 7)
	heroGlyphHolder.Size = UDim2.fromOffset(24, 11)
	heroGlyphHolder.BackgroundTransparency = 1
	heroGlyphHolder.Parent = heroCard
	local heroGlyph: Frame? = nil
	local lastHeroWeaponId = ""

	local heroName = Instance.new("TextLabel")
	heroName.Name = "WeaponName"
	heroName.Position = UDim2.fromOffset(38, 4)
	heroName.Size = UDim2.new(1, -110, 0, 17)
	heroName.BackgroundTransparency = 1
	heroName.Font = ShdUiTheme.Fonts.Heavy
	heroName.TextSize = 13
	heroName.TextXAlignment = Enum.TextXAlignment.Left
	heroName.TextTruncate = Enum.TextTruncate.AtEnd
	heroName.TextColor3 = ShdUiTheme.Colors.TextPrimary
	heroName.Text = "UNARMED"
	heroName.Parent = heroCard

	local heroReadout = Instance.new("TextLabel")
	heroReadout.Name = "WeaponReadout"
	heroReadout.AnchorPoint = Vector2.new(1, 0)
	heroReadout.Position = UDim2.new(1, -8, 0, 4)
	heroReadout.Size = UDim2.fromOffset(68, 17)
	heroReadout.BackgroundTransparency = 1
	heroReadout.Font = ShdUiTheme.Fonts.Mono
	heroReadout.TextSize = 13
	heroReadout.TextXAlignment = Enum.TextXAlignment.Right
	heroReadout.TextColor3 = ShdUiTheme.Colors.TextPrimary
	heroReadout.Text = "--"
	heroReadout.Parent = heroCard

	-- 3 Combo Diamonds (visible when special melee weapon is active)
	local comboRow = Instance.new("Frame")
	comboRow.Name = "ComboPips"
	comboRow.AnchorPoint = Vector2.new(1, 0)
	comboRow.Position = UDim2.new(1, -9, 0, 6)
	comboRow.Size = UDim2.fromOffset(44, 12)
	comboRow.BackgroundTransparency = 1
	comboRow.Visible = false
	comboRow.Parent = heroCard
	local comboPips: { Frame } = {}
	for i = 1, 3 do
		local p = Instance.new("Frame")
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = UDim2.fromOffset((i - 1) * 15 + 6, 6)
		p.Size = UDim2.fromOffset(8, 8)
		p.Rotation = 45
		p.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		p.BorderSizePixel = 0
		p.Parent = comboRow
		ShdUiTheme.AddStroke(p, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		comboPips[i] = p
	end

	-- Ammo segments (for firearms)
	local segRow = Instance.new("Frame")
	segRow.Name = "AmmoSegments"
	segRow.Position = UDim2.fromOffset(10, 26)
	segRow.Size = UDim2.new(1, -18, 0, 5)
	segRow.BackgroundTransparency = 1
	segRow.Parent = heroCard

	local segLayout = Instance.new("UIListLayout")
	segLayout.FillDirection = Enum.FillDirection.Horizontal
	segLayout.Padding = UDim.new(0, 2)
	segLayout.SortOrder = Enum.SortOrder.LayoutOrder
	segLayout.Parent = segRow

	local segments: { Frame } = {}
	for i = 1, SEGMENT_COUNT do
		local seg = Instance.new("Frame")
		seg.LayoutOrder = i
		seg.Size = UDim2.new(1 / SEGMENT_COUNT, -2, 1, 0)
		seg.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		seg.BorderSizePixel = 0
		seg.Parent = segRow
		segments[i] = seg
	end

	-- Skill cooldown bar (for special melee weapons)
	local cdTrack = Instance.new("Frame")
	cdTrack.Name = "SkillCooldownTrack"
	cdTrack.Position = UDim2.fromOffset(10, 26)
	cdTrack.Size = UDim2.new(1, -18, 0, 5)
	cdTrack.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
	cdTrack.BorderSizePixel = 0
	cdTrack.Visible = false
	cdTrack.Parent = heroCard
	local cdFill = Instance.new("Frame")
	cdFill.Size = UDim2.fromScale(1, 1)
	cdFill.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	cdFill.BorderSizePixel = 0
	cdFill.Parent = cdTrack

	local heroSub = Instance.new("TextLabel")
	heroSub.Name = "WeaponSubTag"
	heroSub.Position = UDim2.fromOffset(10, 35)
	heroSub.Size = UDim2.new(1, -18, 0, 15)
	heroSub.BackgroundTransparency = 1
	heroSub.Font = ShdUiTheme.Fonts.Mono
	heroSub.TextSize = 10
	heroSub.TextXAlignment = Enum.TextXAlignment.Left
	heroSub.TextTruncate = Enum.TextTruncate.AtEnd
	heroSub.TextColor3 = ShdUiTheme.Colors.TextMuted
	heroSub.Text = "[1-6] EQUIP"
	heroSub.Parent = heroCard

	-- Right Fixed Slot Strip (slots stay permanently in positions 1..6)
	local fixedStrip = Instance.new("Frame")
	fixedStrip.Name = "FixedWeaponStrip"
	fixedStrip.LayoutOrder = 2
	fixedStrip.AutomaticSize = Enum.AutomaticSize.X
	fixedStrip.Size = UDim2.fromOffset(0, SLOT_H + 8)
	fixedStrip.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	fixedStrip.BackgroundTransparency = 0.22
	fixedStrip.BorderSizePixel = 0
	fixedStrip.Parent = dock
	ShdUiTheme.AddCorner(fixedStrip, 4)
	ShdUiTheme.AddStroke(fixedStrip, ShdUiTheme.Colors.Hairline, 1, 0.5)

	local stripPad = Instance.new("UIPadding")
	stripPad.PaddingLeft = UDim.new(0, 4)
	stripPad.PaddingRight = UDim.new(0, 4)
	stripPad.PaddingTop = UDim.new(0, 4)
	stripPad.PaddingBottom = UDim.new(0, 4)
	stripPad.Parent = fixedStrip

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stripLayout.Padding = UDim.new(0, SLOT_GAP)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Parent = fixedStrip

	local tiles: { FixedSlotTile } = {}
	for i = 1, slotCount do
		local btn = Instance.new("TextButton")
		btn.Name = "FixedSlot_" .. tostring(i)
		btn.LayoutOrder = i
		btn.Size = UDim2.fromOffset(SLOT_W, SLOT_H)
		btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		btn.BackgroundTransparency = 0.22
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Visible = false
		btn.ClipsDescendants = true
		btn.Parent = fixedStrip
		ShdUiTheme.AddCorner(btn, 3)

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(1, 0, 0, 2)
		topBar.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		topBar.BorderSizePixel = 0
		topBar.Visible = false
		topBar.Parent = btn

		local stroke = ShdUiTheme.AddStroke(btn, ShdUiTheme.Colors.Hairline, 1, 0.45)

		local keyLbl = Instance.new("TextLabel")
		keyLbl.Position = UDim2.fromOffset(4, 2)
		keyLbl.Size = UDim2.fromOffset(14, 11)
		keyLbl.BackgroundTransparency = 1
		keyLbl.Font = ShdUiTheme.Fonts.Mono
		keyLbl.TextSize = 9
		keyLbl.TextXAlignment = Enum.TextXAlignment.Left
		keyLbl.TextColor3 = ShdUiTheme.Colors.TextMuted
		keyLbl.Text = tostring(i)
		keyLbl.Parent = btn

		local gHolder = Instance.new("Frame")
		gHolder.AnchorPoint = Vector2.new(0.5, 0)
		gHolder.Position = UDim2.new(0.5, 0, 0, 14)
		gHolder.Size = UDim2.fromOffset(24, 11)
		gHolder.BackgroundTransparency = 1
		gHolder.Parent = btn

		local codeLbl = Instance.new("TextLabel")
		codeLbl.Position = UDim2.fromOffset(2, 27)
		codeLbl.Size = UDim2.new(1, -4, 0, 11)
		codeLbl.BackgroundTransparency = 1
		codeLbl.Font = ShdUiTheme.Fonts.Bold
		codeLbl.TextSize = 8
		codeLbl.TextXAlignment = Enum.TextXAlignment.Center
		codeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		codeLbl.Text = "---"
		codeLbl.Parent = btn

		local emptyTag = Instance.new("TextLabel")
		emptyTag.Position = UDim2.fromOffset(2, 36)
		emptyTag.Size = UDim2.new(1, -4, 0, 10)
		emptyTag.BackgroundTransparency = 1
		emptyTag.Font = ShdUiTheme.Fonts.Mono
		emptyTag.TextSize = 8
		emptyTag.TextXAlignment = Enum.TextXAlignment.Center
		emptyTag.TextColor3 = ShdUiTheme.Colors.CriticalRed
		emptyTag.Text = "EMPTY"
		emptyTag.Visible = false
		emptyTag.Parent = btn

		local capturedSlot = i
		table.insert(conns, btn.Activated:Connect(function()
			callbacks.OnEquipSlot(capturedSlot)
		end))

		tiles[i] = {
			Button = btn,
			TopBar = topBar,
			Stroke = stroke,
			KeyLbl = keyLbl,
			GlyphHolder = gHolder,
			Glyph = nil,
			CodeLbl = codeLbl,
			EmptyTag = emptyTag,
			LastWeaponId = "",
		}
	end

	-- Live special-weapon combo pips & skill cooldown updater
	local activeSpecialWeaponId: string? = nil
	table.insert(conns, RunService.RenderStepped:Connect(function()
		if not activeSpecialWeaponId then
			return
		end
		local char = localPlayer.Character
		if not char then
			return
		end
		local wCfg = WeaponsConfig.weapons[activeSpecialWeaponId]
		if not wCfg then
			return
		end
		local step = char:GetAttribute("WeaponComboStep") or 0
		for i = 1, 3 do
			local pip = comboPips[i]
			pip.BackgroundColor3 = if i <= (if typeof(step) == "number" then step else 0)
				then wCfg.primaryColor
				else ShdUiTheme.Colors.TrackDark
		end
		local readyAt = char:GetAttribute("WeaponSlamReadyAt")
		local cd = math.max(0.1, wCfg.slamCooldown or 5.0)
		if typeof(readyAt) == "number" and readyAt > os.clock() then
			local rem = readyAt - os.clock()
			cdFill.Size = UDim2.new(math.clamp(1 - rem / cd, 0, 1), 0, 1, 0)
			cdFill.BackgroundColor3 = ShdUiTheme.Colors.HairlineBright
		else
			cdFill.Size = UDim2.fromScale(1, 1)
			cdFill.BackgroundColor3 = wCfg.primaryColor or ShdUiTheme.Colors.SignalOrange
		end
	end))

	local camConn: RBXScriptConnection? = nil
	local function bindViewportScale(cam: Camera?)
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		dockScale.Scale = computePcScale()
		if cam then
			local c = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				dockScale.Scale = computePcScale()
			end)
			camConn = c
			table.insert(conns, c)
		end
	end
	bindViewportScale(Workspace.CurrentCamera)
	table.insert(conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindViewportScale(Workspace.CurrentCamera)
	end))

	local function updateHeroGlyph(wId: string, color: Color3)
		if lastHeroWeaponId ~= wId then
			lastHeroWeaponId = wId
			if heroGlyph then
				heroGlyph:Destroy()
				heroGlyph = nil
			end
			if wId ~= "" then
				heroGlyph = ShdUiTheme.CreateWeaponGlyph(heroGlyphHolder, wId, color)
			end
		elseif heroGlyph then
			ShdUiTheme.SetWeaponGlyphColor(heroGlyph, color)
		end
	end

	local layout: WeaponStripLayout = {
		Gui = gui,
		Refresh = function(_self: WeaponStripLayout, snaps: { WeaponLayoutSlot }, activeSnap: WeaponLayoutSlot?)
			local infAmmo = localPlayer:GetAttribute("DevInfiniteAmmo") == true
			activeSpecialWeaponId = nil

			if activeSnap then
				local isMelee = activeSnap.IsMelee == true
				local isReloading = activeSnap.IsReloading == true
				local inMag = math.max(0, math.floor(activeSnap.AmmoInMag or 0))
				local magSz = math.max(1, math.floor(activeSnap.MagSize or 1))
				local reserve = math.max(0, math.floor(activeSnap.AmmoReserve or 0))
				local isEmpty = (not isMelee) and (not infAmmo) and (not isReloading) and inMag <= 0 and reserve <= 0
				local isMagDry = (not isMelee) and (not infAmmo) and (not isReloading) and inMag <= 0 and reserve > 0
				local specialCfg = WeaponsConfig.weapons[activeSnap.WeaponId]

				heroName.Text = ShdUiTheme.FormatWeaponName(activeSnap.WeaponId)

				if specialCfg then
					activeSpecialWeaponId = activeSnap.WeaponId
					heroReadout.Visible = false
					comboRow.Visible = true
					segRow.Visible = false
					cdTrack.Visible = true
					heroAccent.BackgroundColor3 = specialCfg.primaryColor
					heroStroke.Color = ShdUiTheme.Colors.HairlineBright
					heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
					local skillName = if specialCfg.skill then string.upper(specialCfg.skill.name) else "SKILL"
					heroSub.Text = "LMB COMBO | E " .. skillName
					updateHeroGlyph(activeSnap.WeaponId, specialCfg.primaryColor)
				else
					heroReadout.Visible = true
					comboRow.Visible = false
					segRow.Visible = true
					cdTrack.Visible = false
					heroSub.Text = ShdUiTheme.FormatWeaponSubTag(activeSnap.WeaponId)

					local filled = SEGMENT_COUNT
					local segColor = ShdUiTheme.Colors.SignalOrange
					local glyphCol = ShdUiTheme.Colors.TextPrimary
					if isMelee then
						heroReadout.Text = "MELEE"
						heroReadout.TextColor3 = ShdUiTheme.Colors.TextSecondary
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.HairlineBright
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
					elseif infAmmo then
						heroReadout.Text = "INF"
						heroReadout.TextColor3 = ShdUiTheme.Colors.SafeEmerald
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
						heroStroke.Color = ShdUiTheme.Colors.SafeEmerald
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SafeBg
						segColor = ShdUiTheme.Colors.SafeEmerald
						glyphCol = ShdUiTheme.Colors.SafeEmerald
					elseif isReloading then
						heroReadout.Text = "RLD..."
						heroReadout.TextColor3 = ShdUiTheme.Colors.SignalOrange
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.SignalOrange
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						filled = 4
					elseif isEmpty then
						heroReadout.Text = "EMPTY"
						heroReadout.TextColor3 = ShdUiTheme.Colors.CriticalRed
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
						heroStroke.Color = ShdUiTheme.Colors.CriticalRed
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						segColor = ShdUiTheme.Colors.CriticalRed
						glyphCol = ShdUiTheme.Colors.CriticalRed
						filled = 0
					elseif isMagDry then
						heroReadout.Text = string.format("00/%02d", reserve)
						heroReadout.TextColor3 = ShdUiTheme.Colors.CriticalRed
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
						heroStroke.Color = ShdUiTheme.Colors.CriticalRed
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						heroSub.Text = "[R] RELOAD"
						glyphCol = ShdUiTheme.Colors.CriticalRed
						filled = 0
					else
						heroReadout.Text = string.format("%02d/%02d", inMag, reserve)
						heroReadout.TextColor3 = ShdUiTheme.Colors.TextPrimary
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.HairlineBright
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						filled = math.clamp(math.ceil((inMag / magSz) * SEGMENT_COUNT), 1, SEGMENT_COUNT)
					end
					updateHeroGlyph(activeSnap.WeaponId, glyphCol)
					for i = 1, SEGMENT_COUNT do
						segments[i].BackgroundColor3 = if i <= filled then segColor else ShdUiTheme.Colors.TrackDark
					end
				end
			else
				heroName.Text = "UNARMED"
				heroReadout.Visible = true
				heroReadout.Text = "--"
				heroReadout.TextColor3 = ShdUiTheme.Colors.TextMuted
				comboRow.Visible = false
				segRow.Visible = true
				cdTrack.Visible = false
				heroSub.Text = "[1-6] EQUIP WEAPON"
				heroAccent.BackgroundColor3 = ShdUiTheme.Colors.Hairline
				heroStroke.Color = ShdUiTheme.Colors.Hairline
				heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
				updateHeroGlyph("", ShdUiTheme.Colors.TextMuted)
				for i = 1, SEGMENT_COUNT do
					segments[i].BackgroundColor3 = ShdUiTheme.Colors.TrackDark
				end
			end

			-- Fixed slots 1..N never jump or reorder when switching active weapon
			local visibleCount = 0
			for i = 1, slotCount do
				local tile = tiles[i]
				local snap = snaps[i]
				if snap then
					visibleCount += 1
					local isEq = snap.IsEquipped == true
					local isEmpty = (not snap.IsMelee) and (not infAmmo) and (not snap.IsReloading) and (snap.AmmoInMag or 0) <= 0 and (snap.AmmoReserve or 0) <= 0
					local spCfg = WeaponsConfig.weapons[snap.WeaponId]
					local accentCol = if isEmpty
						then ShdUiTheme.Colors.CriticalRed
						elseif spCfg then spCfg.primaryColor
						else ShdUiTheme.Colors.SignalOrange

					tile.Button.Visible = true
					tile.KeyLbl.Text = tostring(snap.Slot)
					tile.CodeLbl.Text = snap.ShortCode
					tile.TopBar.Visible = isEq or isEmpty
					tile.TopBar.BackgroundColor3 = accentCol
					tile.EmptyTag.Visible = isEmpty

					local iconColor = if isEmpty
						then ShdUiTheme.Colors.CriticalRed
						elseif isEq then accentCol
						else ShdUiTheme.Colors.TextSecondary

					if tile.LastWeaponId ~= snap.WeaponId then
						tile.LastWeaponId = snap.WeaponId
						if tile.Glyph then
							tile.Glyph:Destroy()
						end
						tile.Glyph = ShdUiTheme.CreateWeaponGlyph(tile.GlyphHolder, snap.WeaponId, iconColor)
					elseif tile.Glyph then
						ShdUiTheme.SetWeaponGlyphColor(tile.Glyph, iconColor)
					end

					if isEmpty then
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						tile.Button.BackgroundTransparency = 0.06
						tile.Stroke.Color = ShdUiTheme.Colors.CriticalRed
						tile.Stroke.Transparency = 0.08
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
						tile.KeyLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
					elseif isEq then
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
						tile.Button.BackgroundTransparency = 0.04
						tile.Stroke.Color = accentCol
						tile.Stroke.Transparency = 0.05
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
						tile.KeyLbl.TextColor3 = accentCol
					else
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
						tile.Button.BackgroundTransparency = 0.24
						tile.Stroke.Color = ShdUiTheme.Colors.Hairline
						tile.Stroke.Transparency = 0.45
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
						tile.KeyLbl.TextColor3 = ShdUiTheme.Colors.TextMuted
					end
				else
					tile.Button.Visible = false
				end
			end
			fixedStrip.Visible = visibleCount > 0
		end,
		SetVisible = function(_self: WeaponStripLayout, visible: boolean)
			if gui.Enabled ~= visible then
				gui.Enabled = visible
			end
		end,
		Destroy = function(_self: WeaponStripLayout)
			if gui.Parent then
				gui:Destroy()
			end
		end,
	}

	return layout, conns
end

return ShdWeaponStripPcLayout
```

