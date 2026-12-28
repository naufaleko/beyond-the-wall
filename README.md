# Beyond the Wall (`Test-map`)

R15 Active Ragdoll + Avatar Joint Upgrade (`AnimationConstraint`) tactical survival & monster-hunting game built on Roblox with [Rojo](https://github.com/rojo-rbx/rojo) `7.7.1`, Strict Luau (`--!strict`), and a Blender `5.2` to Roblox Open Cloud asset pipeline.

---

## Visual Showcase (Live In-Game Screenshots)

| Main Combat HUD (PC) | 3D Diegetic Waist Holo & Workbench |
|---|---|
| ![Main Combat HUD](docs/screenshots/01_main_hud_pc.jpg) | ![Waist Holo Equipped](docs/screenshots/11_waist_holo_equipped.jpg) |

| Terminal: Armor Loadout (`[M]`) | Terminal: Backpack & Loot |
|---|---|
| ![Terminal Armor Loadout](docs/screenshots/02_terminal_body.jpg) | ![Terminal Backpack and Loot](docs/screenshots/03_terminal_arsenal.jpg) |

| Terminal: Agent Stats | Terminal: Mastery Tree |
|---|---|
| ![Terminal Agent Stats](docs/screenshots/04_terminal_stats.jpg) | ![Terminal Mastery Tree](docs/screenshots/05_terminal_mastery.jpg) |

| Shelter Field Forge: Crafting | Shelter Field Forge: Weapon Upgrades |
|---|---|
| ![Workbench Crafting](docs/screenshots/08_workbench_crafting.jpg) | ![Workbench Weapon Upgrades](docs/screenshots/09_workbench_upgrades.jpg) |

| Terminal: Squad & Settings | Floating Dev Console (`[F8]`) |
|---|---|
| ![Terminal Squad](docs/screenshots/06_terminal_squad.jpg) | ![Floating Dev Console](docs/screenshots/10_dev_console.jpg) |

---

## Core Mechanics

### 1. Active Locomotion System (ALS) & Avatar Joint Upgrade (AJU)
Built in `src/shared/AlsController/` and `src/shared/ActiveRagdollController/` using native `AnimationConstraint` + `BallSocketConstraint` + `IKControl` (zero `Motor6D`, zero `.C0/.C1` edits, zero `HumanoidRootPart.Anchored = true` on living characters).

- **Movement Speeds & Stances** (`AlsController/Config.luau`):
  - **Prone (`X`)**: `4.5` studs/s (`camera.proneOffsetY = -2.15`, `LowerTorso` drop `-2.18` studs)
  - **Crouch (`Z`)**: `7.2` studs/s (`camera.crouchOffsetY = -1.15`, `LowerTorso` drop `-1.08` studs)
  - **Walk (Default)**: `9.5` studs/s
  - **Jog**: `15.5` studs/s
  - **Sprint (`LeftShift`)**: `22.0` studs/s
- **Braking, Pivots & Turn-in-Place**:
  - **StopBrake**: Decelerates smoothly from sprint (`>= 12.0` studs/s at `5.6` rate) with `StopPlant`, while walk taps settle crisply (`18.0` rate) to prevent sideways skating.
  - **Pivot Reversal**: Sharp reversals (`dotThreshold = -0.35`, `minSpeed = 6.0`) apply a `0.34` speed dip for planted weight.
  - **Turn-in-Place**: Waist and neck lead first (`maxAimYawDeg = 82`, `maxAimPitchDeg = 42`) before triggering a `90 deg` step turn at `65 deg` threshold (`0.50s` step duration).
- **Terrain & Leaning**:
  - Slope scaling up to `50 deg` (`uphillMinScale = 0.56`, `downhillMaxScale = 1.14`) and dynamic torso pitch/bank leaning.
- **Active Ragdoll Layering & Stumble Physics** (`RagdollConfig.luau`, `ActiveRagdollController/`):
  - **3 Core Modes**: `ActiveWalk` (kinematic tracking), `Stumble` (physics-simulated lurch with lateral drift, pelvis dip/roll, head lag, arm flail, and knee crouch), and `FullRagdoll` (full collapse + `Recovering` blend).
  - **Stumble Triggers**: Low Vitality (`<= 32%` triggers Low-HP Limp/Stumble), Shield Break Stumble (`2.02s` exhaustion), heavy weapon/bullet impact (`StaggerStepSpeed`, `StaggerStepDuration`), and wounded leg limping (`LimpSide`: `Left`, `Right`, `Both`).
  - Healthy `ActiveWalk` runs uniformly kinematic across `Root -> Core -> UpperLimbs -> LowerLimbs` (`RagdollConfig.CombatActivePhysics.Enabled = false`), while `Stumble`, `FullRagdoll`, wounded-arm limp, and knockback run full physics simulation.
  - Improved `AnimationConstraint` Beta uses normalized soft-constraint scale (`AngularStrength / LinearStrength = f / 60`, `AngularDamping / LinearDamping = 1.0` critical damping).

---

### 2. Combat System (For Honor Core Duel, Combo Duel, Free-Flow & Monster Hunting)
Implemented across `src/shared/survival/DuelConfig.luau`, `src/server/survival/DuelCombatService/`, `src/client/survival/DuelClient/`, `src/server/survival/MonsterAiService/`, and `src/server/survival/MonsterComponentService/`.

- **5-Pillar Casual Duel (`Guard`, `Attack`, `Parry`, `Dodge`, `Shield Break`)**:
  - **3-Direction Guard & Mirroring**: `Left`, `Top`, `Right` (`GuardSwitchCooldownSec = 0.025s`). Head-on strikes mirror (`Left <-> Right`, `Top -> Top`) and map directly to the 15-limb anatomy (`Top` -> `Head`/`UpperTorso`, `Left`/`Right` -> `UpperArm`/`LowerArm`).
  - **Attacks & Combo Duel Chains**:
    - `Light` (`0.64s`, `14` Stamina, `18` Limb / `8` Vitality DMG) and `Heavy` (`0.94s`, `22` Stamina, `28` Limb / `13` Vitality DMG).
    - **3-Hit Combo Chain**: Chaining attacks within `ComboWindowSec = 2.4s` speeds up follow-ups (`ComboChainSpeedMult = 0.92`, `PostAttackChainDelaySec = 0.08s`). Hit 2 deals `1.00x`, Hit 3+ deals `1.10x` (`Combo3PlusBonusMult`), followed by `ComboFinisherResetDelaySec = 0.22s` breather.
    - **Anti-Spam Rule**: Repeating the exact same direction within `2.4s` costs `1.35x` stamina (`SameDirSpamStaminaMult`) and deals `0.80x` damage (`SameDirSpamDamageMult`).
    - **Directional & Limb Multipliers**: `TopHeadWeakpointMult = 1.15x`, `DuelArmTraumaMult = 1.15x`, `ParryCounterBonusMult = 1.15x`.
  - **Block, Recoil & Stamina Economy**:
    - Blocking drains chip stamina (`8` Light / `15` Heavy) and burns attacker stamina on solid blocks (`6` Light / `10` Heavy) with `BlockRecoilDurationSec = 0.22s` and recovery windows (`0.30s` Light / `0.24s` Heavy).
    - **2-State Stamina**: `100` max (`24/s` regen after `1.25s` delay). Exhausting stamina triggers Shield Break Stumble (`2.02s` total, `55/s` recharge `0% -> 100%` back to neutral). Sprint drains `11/s` down to a `2.0` floor without self-stunning.
  - **Parry & 2-Stage Dodge**:
    - **Parry**: Server lag compensation (`0.14s`), early input buffer (`0.28s`), and `0.38s` auto-parry grace. Successful parry drains `26` attacker stamina, refunds `20` defender stamina, staggers (`0.65s - 0.92s` scaled by fatigue), and opens a `1.15s` counter window.
    - **2-Stage Dodge**: Quick sidestep (`0.34s`, `0.28s` i-frames, `14` Stamina, `38` studs/s). Press Dodge again within `0.20s - 0.78s` to chain into a Long Evasive Roll (`0.44s`, `0.38s` i-frames, `22` Stamina, `50` studs/s).
  - **Bullet Graze (CQB Blade Defense)**:
    - Alert blade-armed defenders facing a shooter (`FacingDotThreshold >= 0.25`) graze incoming bullets at `0.32x` damage (`15` Stamina cost); CQB stuff range is `5.5` studs.
- **Lock-On & Free-Flow Melee**:
  - Lock-on acquires targets within `26` studs and maintains up to `34` studs (`EngageReachStuds = 8.4`, automatic `StepIn` from `6.6 -> 5.6` studs).
  - Unlocked Free-Flow swings against an alert blade-armed human front/side deflect into `30%` glancing damage (`FreeFlowDeflectFacingDot = 0.15`, `0.38s` recoil cooldown).
- **HZD-Style Destructible Monster Hunting & Ecology** (`MonsterConfig.luau`, `MonsterAiService/`, `MonsterComponentService/`):
  - **Destructible Anatomy**: Every monster has targetable sub-components (`ArmorPlate`, `ThermalCore`, `AcidSac` / `VocalSac`, `LegTendon`). Breaking `CoreGuardingPlates` (`MinPlatesBrokenToExpose`) exposes the Thermal Core for `CoreCritMult` + `CoreStaggerSec` stagger; breaking leg tendons triggers `LegCollapseSec` + `CrippledSpeedMult`; rupturing an `AcidSac` / `BileSac` deals `AcidDetonateSelfDamage`.
  - **Visor Focus, Telegraphs & Carving**: Focus Scan (`[C]`, `MonsterFocusClient`) highlights weakpoints and tracks; `MonsterTelegraphClient` renders edge danger pulses + floor attack corridors; defeated corpses can be carved (`CarveHoldSec`, `MaxCarves`) before `CorpseLifetimeSec` expires for `CarveArtisanXp`, `CarveGold`, and Clean-Tear materials.
  - **7 Monster Species across 3 Danger Rings** (`ZoneConfig.luau`):
    - **Ring 1 (`Wall Perimeter`)**: `StalkerHound` (pack hunter, 6 components, drops `HoundChitinPlate_T1` / `AcidGland_T1` / `StalkerTendon_T1`, carves `StalkerSinew_T1`), `RukoLurker` (`BlindAcousticOnly` + `AlertHoundsOnLoudShot`, 4 components, drops `VocalSac_T1`), `NocturnalAlphaHound` (`IsNightOnly` alpha variant).
    - **Ring 2 (`Villages` & `Outlaw Smuggler Camp`)**: `ArmoredBehemoth` (heavy charger, 8 components, drops `BehemothHornPlate_T2` / `BehemothCarapace_T2` / `AcidGland_T2`, carves `BehemothCoreShard_T2`), `CiliwungCrawler` (amphibious river/gorge hunter, 5 components, carves/drops `CrawlerBileGland_T2`), `WendigoWalker` (6 components, drops `BehemothCarapace_T2` / `AcidGland_T2`, carves `BehemothCoreShard_T2`).
    - **Ring 3 (`Ground Zero`)**: `CinderGoliath` (Apex Boss, 6 high-HP components including `520` HP Volcanic Slag Pauldrons & `680` HP Apex Furnace Spine Core, drops `VolcanicSlagBarrel_T3`, carves `ApexFurnaceCore_T3`).
  - **Smart Navigation & Combat AI State Machine** (`MonsterAiService/`):
    - **14 AI Phases (`AiPhase`)**: `Patrol`, `Chase`, `TelegraphMelee`, `Lunging`, `SlashCombo2`, `TelegraphPounce`, `Pouncing`, `TelegraphShriek`, `TelegraphTailLash`, `TelegraphCharge`, `Charging`, `TelegraphSpit`, `Return`, and `Dead`.
    - **Pathfinding & Scent Trails**: `AStarPathfinder`, `SmartNav`, `SlotStep`, and `TrailPoints` (recorded movement history tracked by the Scout `Track Scanner` perk).
    - **Projectiles & Special Moves**: Ranged acid/bile spit (`VfxAndProjectiles.luau`, `LockedSpitPos`, `SpitSplashRadius`), gap-closing Pounce (`PounceStartPos -> PounceGoalPos`), Behemoth/Goliath Charge, Wendigo Tail Lash, and RukoLurker Acoustic Shriek.
  - **Monster 3D Models, Textures & Animations** (`assets/blender/Monsters/`, `MonsterAnimations.luau`, `MonsterRigBuilder/`):
    - **3D Models & PBR Maps**: Custom `.glb` meshes for `StalkerHound`, `RukoLurker`, `ArmoredBehemoth`, `CiliwungCrawler`, `WendigoWalker`, `CinderGoliath`, plus 6 carve-drop `.glb` props (`StalkerSinew_T1`, `VocalSac_T1`, `BehemothCoreShard_T2`, `CrawlerBileGland_T2`, `VolcanicSlagBarrel_T3`, `ApexFurnaceCore_T3`), backed by `textures_v4_1/` (`Albedo`, `Normal`, `Roughness`, `Metalness`, `Emissive`) and `textures_v4_1_2k/`.
    - **7 Species x 9 Clips (63 Uploaded Animations)**: Built in Blender (`build_monster_als_anims.py` -> `.rbxmx`) and registered in `MonsterAnimations.luau` (`Idle`, `Walk`, `Run`, `TurnL`, `TurnR`, `Attack1`, `Attack2`, `Attack3`, `Stagger` / `Spit` / `TailLash`).
    - **Hybrid Runtime Animation**: `MonsterRigBuilder` (`JointSpecs.luau`, `MonsterAlsAnimator.luau`), `MonsterAnimClient.luau`, and `ProceduralMonsterAnim/` (`AnatomyAndCurves.luau`).

---

### 3. Limb Services, Trauma, Dismemberment & Medical
Configured in `src/shared/LimbConfig.luau` and `src/shared/survival/MedicalConfig.luau`; managed by `src/server/LimbHealthService/`, `src/server/survival/LimbReattachService.luau`, and `src/server/survival/MedicalService.luau`.

- **15-Limb Anatomy & Vitality Thresholds**:
  - `60%` Injured, `32%` Low-HP Limp/Stumble, `25%` Agony Curl, `0%` Mortal Collapse (`2.6s` duration).
- **Regional Bleeding & Dismemberment (`SeverVisuals.luau`)**:
  - Intact arm/leg bullet hits clot at regional floors (`75%` Arms, `45%` Legs), while Head and Torso bleed fatally (`0%`).
  - Point-blank dismemberment (`CanDismember`) detaches physical limbs + downstream chain into flying debris; severed arms stop bleeding at `65%`, while severed head, torso, and legs remain fatal (`0%`).
- **Limb Reattachment (`LimbReattachService.luau`, `LimbReattachClient.luau`)**:
  - Severed limbs spawn spatial pulse pins (`LimbReattachHud`) with freshness decay and hold-to-reattach recovery.
- **Medical Triage & Downed Finishers (`MedicalConfig.luau`, `DownedActionWheelClient.luau`)**:
  - **Bandage (`H` / `B`)**: Start `2`, Max `10`, `2.0s` cooldown, `+10` Vitality, `+8` Limb heal, stops bleeding (`+18` Medic XP).
  - **Splint (`G` / `S`)**: Start `1`, Max `6`, `2.6s` cooldown, treats broken legs.
  - **Field Medkit (`J` / `M`)**: Cap `4`, craftable at Workbench (`Craft_FieldMedkit`), full Vitality & intact limb restore.
  - **Downed Interaction Service & Finishers** (`DownedInteractionService/init.luau`, `CarryAndTriage.luau`, `FinisherExecutor.luau`, `DownedActionWheelClient.luau`):
    - **4 Downed Actions**: Revive (`Downed_ReviveKneel`), Carry (`Carry_PickUp`, `Carry_WalkLoop`), Satchel Robbery (`Downed_RobSearch`, steals `25%` gold min `20G` + unsecured loot), and Lethal Finishers (`FinisherExecutor.luau`).
    - **10 Finisher Styles & 8 R15 Animation Clips (`WeaponAnimations.luau`)**: `Blade`, `BladeDecap` (`Finisher_BladeDecap`), `BladeImpale` (`Finisher_BladeImpale`), `BladeTripleSlash` (`Finisher_BladeTripleSlash`), `BladeGuillotine` (`Finisher_BladeGuillotine`), `BladePommelCleave` (`Finisher_BladePommelCleave`), `GunExec` (`Finisher_GunExec`), `Unarmed`, `UnarmedDoubleStomp` (`Finisher_UnarmedDoubleStomp`), and `UnarmedPuntKick` (`Finisher_UnarmedPuntKick`), complete with multi-hit `HitStopSec`, `CameraIntensity`, `FovPunchDeg`, and `SG_MeleeDuel` / `SG_Weapons` SFX milestones.

---

### 4. Persenjataan (Weapons, Ammo, Gadgets & Upgrades)
Defined in `src/shared/WeaponConfig.luau`, `src/shared/survival/BackpackConfig.luau`, and `src/shared/survival/WorkbenchConfig.luau`.

- **Starter Loadout**: `ScrapCleaverBlade` (`15 DMG | 20 Tear | 7.5m`) + `BlockPistol` (`25 DMG | 12 Tear | 12 mag`).
- **Unlockable & Arsenal Weapons**:
  - **Melee**: `TacticalHatchet` (`14 DMG | 24 Tear | 6.6m`), `OverrideTwins` (`23 DMG | 26 Tear`), `TempestLance` (`27 DMG | 31 Tear`), `SolarisBlade`, `Forgebreaker`.
  - **Firearms**: `BlockSMG` (9mm, 24 mag), `BlockShotgun` (12G, 6 shell), `FrontierRifle` (.308, 8 mag), `HeavySniper` (.50 BMG, 5 mag, 6x scope, `110 DMG | 98 Tear`).
- **Ballistics & Armor Tear**:
  - Every firearm uses a 3-point distance curve (`CloseRange` -> `OptimalRange` -> `MaxDropoffRange`), `TearPower`, `ArmorPierce`, `WeakpointMult`, `MoveSpreadAddDeg`, and `NoiseRadiusStuds`.
- **Reserve Ammo Caps**:
  - `Light`: `48`, `Shell`: `16`, `Heavy`: `15`, `AntiMateriel`: `10` (Safe Shelter grants `6` emergency Light rounds only if total mag + reserve == `0`).
- **Tactical Gadgets (`ShdExtractionGadgetHud`, `[4]` Throw / `[5]` Swap)**:
  - **Improvised Suppressor**: `12` shots, dampens Pistol/SMG noise to `28` studs.
  - **Acid Vial** (Cap `2`): `11.5` studs splash, `58` Armor Tear + `24` Body DMG, softens armor `1.45x` for `10s`.
  - **Decoy Can** (Cap `3`): `78` studs sound lure radius.
- **Weapon Upgrades (`WorkbenchConfig.WeaponUpgradeTiers`)**:
  - **Tier 1 (`Field Tuned`)**: `1.12x` DMG, `1.15x` Tear, `+10` Pierce, `1.08x` Handling Speed (`+25` Artisan XP).
  - **Tier 2 (`Bio-Etched`)**: `1.24x` DMG, `1.32x` Tear, `+22` Pierce, `1.16x` Handling Speed (`+45` Artisan XP).
  - **Tier 3 (`Gore-Forged`)**: `1.38x` DMG, `1.55x` Tear, `+36` Pierce, `1.25x` Handling Speed (`+80` Artisan XP).

---

### 5. Inventory, Crafting (`Shelter Field Forge`) & Dual-Pool Loot
- **Hotbar & Reserve** (`BackpackService.luau`): `MaxHotbarSlots = 3` (`[1-3]`, `Q` last weapon, `Alt+Wheel` cycle). Swap reserve weapons and manage Regional Armor (`Head`, `Chest`, `Arms`, `Legs`) in the Character Terminal (`[M]`).
- **Regional Armor Crafting (`BackpackAction` -> `CraftArmor` / `EquipArmor`)**:
  - **Headgear**: `Recon Patrol Hood` (Starter) -> `Hound Chitin Helm` (`HoundChitinPlate_T1`) -> `Volcanic Slag Helm` (`VolcanicSlagBarrel_T3`).
  - **Chest Rig**: `SHD Tactical Vest` (Starter) -> `Behemoth Bastion Rig` (`BehemothCoreShard_T2`) -> `Goliath Furnace Rig` (`ApexFurnaceCore_T3`).
  - **Gauntlets & Greaves**: `Frontier Field Bracers` -> `Stalker Sinew Gauntlets` (`StalkerSinew_T1`); `Reinforced Greaves` -> `Chitin Shin Guards` (`HoundChitinPlate_T1`).
- **Dual-Pool Salvage**:
  - **Unsecured Loot**: Carried in field satchel (`MaxUnsecuredItems = 8`). Carrying `>= 4` items emits `GearClank` noise (`42` studs every `1.35s`). Dropped on death as `DroppedSalvageSatchels` (`150s` lifetime).
  - **Secured Loot**: Banked at Safe Shelter (`BankSalvage`) for crafting, weapon upgrades, or selling for Gold Credits (`SellLoot`).
- **Dual-Source Economy (`WorkbenchClient.luau`, `ShdArtisanWorkbenchGui`)**:
  - Combines **City Mechanical Salvage** (`ScrapReceiver_T1`, `TemperedSpring_T1`, `SalvagedPowder_T1`, `HeavyAlloyBarrel_T2`) from Focus-scanned caches with **Monster Clean-Tear Organs** (`StalkerSinew_T1`, `AcidGland_T1`, `VocalSac_T1`, `BehemothHornPlate_T2`, `BehemothCoreShard_T2`).
  - Permanent weapon unlocks require a `0.90s` Hold-to-Forge interaction.

---

### 6. Mastery Tree & Agent Stats
Configured in `src/shared/survival/MasteryConfig.luau` and `src/server/survival/MasteryService.luau`.

- **Agent Level & Stat Points**: `MaxAgentLevel = 30`. Players earn `5` starter SP + `2` SP per Agent Level + `2` SP per Mastery Track Level.
- **5 Agent Stats** (`MaxPointsPerStat = 15`):
  - `VIT` (Vitality): `+4 Max Vitality & -3% Bleed Rate` per point
  - `END` (Endurance): `+5 Max Stamina & -2.5% Limb Fracture DMG` per point
  - `STR` (Strength): `+4% Melee Damage & +4% Armor TearPower` per point
  - `PRC` (Precision): `+4% Weakpoint Crit & +2% Reload Speed` per point
  - `AGI` (Agility): Movement, dodge, and sprint scaling
- **5 Mastery Tracks** (`MaxLevel = 20` each, `MaxActivePerks = 2` equipped in Safe Shelter):
  - **Breaker**: `BRK-I` Armor Shatter, `BRK-SHK` Shockwave Smash, `BRK-II` Concussive Impact, `BRK-III` Titan Breaker
  - **Medic**: `MED-I` Combat Triage, `MED-AUR` Adrenaline Triage, `MED-II` Bone Setter, `MED-III` Field Surgeon
  - **Scout**: `SCT-I` Trail Sense, `SCT-TRK` Track Scanner, `SCT-II` Ballistic Focus, `SCT-III` Weakpoint Hunter
  - **Warden**: `WRD-I` Bounty License, `WRD-SEN` Warden Momentum, `WRD-II` Peacekeeper, `WRD-III` High Marshal
  - **Artisan**: `ART-I` Precision Carve, `ART-SLV` Salvage Recycler, `ART-II` Field Pouches, `ART-III` Master Armorsmith

---

### 7. World, Survival, Crime & Multiplayer Systems

- **Day/Night Cycle & Night Stealth** (`DayNightConfig.luau`, `DayNightService.luau`, `ShoulderLightClient.luau`):
  - **20-Minute Cycle**: `660s` Day (11m) -> `120s` Dusk Siren (2m) -> `420s` Pitch-Dark Night (7m), anchored at Jakarta latitude (`-6.3`).
  - **Shoulder Flashlight (`[F]`)**: `66` studs range, `54 deg` cone. Turning the flashlight off at night reduces enemy detection (`FlashlightOffNightStealthMult = 0.42x`), while leaving it on increases aggro (`1.15x`).
  - **Night High-Risk / High-Reward**: `+55%` bonus drop chance (`NightBonusDropChance = 0.55`) and `1.35x` Gold multiplier (`NightBonusGoldMult = 1.35`), plus `NocturnalAlphaHound` spawns.
- **Dynamic Proximity Encounter Spawner** (`EncounterSpawnerService.luau`):
  - Streams encounters across the `8,192 x 8,192` map (`SpawnMinDistStuds = 96`, `SpawnMaxDistStuds = 240`, `DespawnDistStuds = 420`), capped at `18` dynamic encounters (`8` Lurkers, `5` Alpha Hounds) alongside `NpcDuelistService` human duelists and `SalvageScoutService` loot caches.
- **Jakarta Post-Apocalyptic World Generation**:
  - `JakartaTerrainGrid.luau` + `JakartaTerrainData.luau`, `JakartaCityLayout.luau`, `JakartaCityPopulator.luau`, `JakartaRoadSurfaceBuilder.luau`, `HighwayBuilderService.luau` + `HighwaySplineData.luau`, and `SandboxWorldBuilder.luau`.
- **Crime, Bounty & Witness System** (`CrimeConfig.luau`, `BountyCrimeService.luau`):
  - `StartingGold = 150`, `SelfDefenseWindowSec = 30s`, `MaxWantedLevel = 3` (`WantedDecayIntervalSec = 420s`).
  - **Line-of-Sight Witnesses**: Watchtower (`45` studs, `2.5x` gunshot expansion), Players (`75` studs), NPCs (`65` studs, `12s` flee-to-report).
  - **Penalties & Warden Bounties**: Assault (`+1 Wanted`, `+40G`), Satchel Robbery (`+1 Wanted`, `+85G`, steals `25%` gold min `20G`), Murder (`+2 Wanted`, `+200G`). Reporting (`TipsterGoldReward = 25G`, `+30` Warden XP) and Bounty Kills (`+75` Warden XP) feed the `Warden` mastery track.
- **Squad / Party, Downed Actions & Convoy Extraction**:
  - **Party System** (`PartyConfig.luau`, `PartyService.luau`, `PartyHudClient.luau`): Up to `4` members, `30s` invite expiry, world `ShdSquadChevron` chevrons.
  - **Downed Interaction** (`DownedInteractionService/`, `DownedActionWheelClient.luau`): Spatial radial/dock actions for Revive, Carry, Satchel Robbery, and Lethal Finishers.
  - **Convoy Drop-Off Dispatch** (`SurvivalHudClient.luau`): Extraction and loot dispatch modal (`SurvivalStatusHUD`).

---

### 8. UI/UX Architecture (PC + Mobile) & Persistence
- **Design System & Diegetic 3D HUD**:
  - `ShdUiTheme.luau` (SHD obsidian/smoke glass palette with `SignalOrange` primary accent, `GetSafeTopInsetY()` Unibar clearance) + `UiPlatform.luau` (`IsTouch`, `IsMobileLayout`).
  - `ShdHoloPlane3D.luau` renders 3D `SurfaceGui` waist holograms (`Workspace.ShdClientHoloStage`), paired with `SpatialProjector.luau` (`Spring2D` critically damped world-to-screen projection with mobile thumb-zone exclusion).
- **Paired PC & Mobile Layouts**:
  - `ShdWaistHudClient.luau` + `ShdWaistHudPcLayout.luau` / `ShdWaistHudMobileLayout.luau` (includes the mobile in-place button harmonizer for `ATK`/`DODGE`/`ADS`/`RLD`/`STANCE`/`FL`/`DEV`/`SWP`/`SCAN`).
  - `LimbHUD.luau` (`ShdCharacterTerminalHUD`, `[M]`) + `LimbHudPcLayout.luau` / `LimbHudMobileLayout.luau` + `ShdStageAtmosphere.luau` (3D Armory stage at `Y = 320.0`).
  - `MobileControlsClient.luau` (`BeyondTheWall_MobileControls`, `MiniGuardWheel_VariasiB`, PUBG drag-up sprint guide) & `MobileLandscapeLock.client.luau`.
  - `PerformanceTierClient.luau` (`Balanced` / `High` presets, audio bus sliders, sensitivity), `DevToolsConsoleClient.luau` (`[F8]`), and `LoadingScreen.client.luau`.
- **Persistence** (`PlayerProfileService.luau`):
  - Saves player Gold, Mastery Tracks, Active Perks, Agent Level/Stats, Owned Weapons/Armor, Hotbar, Weapon Upgrades, and Settings.

---

### 9. Asset, Terrain & Web Tooling (`tools/` & `web-apps/`)
- `tools/roblox-asset-uploader/`: Open Cloud uploader (`upload_asset.py`, `batch_upload_anims.py`, `batch_upload_monster_anims.py`) syncing `manifest_animations.json` -> `src/shared/WeaponAnimations.luau`.
- `tools/pbr-pipeline/`: 1K PBR texture map generator (`Albedo`, `Normal`, `Roughness`, `Metalness`, `Emissive`) and Open Cloud uploader (`upload_pbr_maps.py`).
- `tools/terrain-pipeline/`: Jakarta DEM/OSM terrain, road network, tollway splines, and voxel chunk packer (`pack_voxel_chunks.py`, `studio_write_voxels.luau`).
- `tools/slash-synth/`: Web-based procedural combat slash/SFX synthesizer.
- `web-apps/asset-workbench/`: Local 3D asset & export workbench web app (`app.py`, `app.js`, Three.js).

---

### 10. Pending Asset Backlog (Production Lists)

Summary of remaining assets tracked across the project production lists:

| Category | Completed | Pending / Backlog | Key Remaining Items | Source |
|---|---:|---:|---|---|
| **Weapons (3D)** | 5 (`ScrapCleaverBlade`, `BlockPistol`, `BlockShotgun`, `BlockSMG`, `HeavySniper`) | 1 gameplay mesh (P1) + 2 optional (P3) | `FrontierRifle` `.glb` mesh (currently uses `Part` placeholder), optional `ScrapCombatKnife` & `ScrapGreatHammer`, detachable mag meshes | [ASSET_PRODUCTION_LIST.md](ASSET_PRODUCTION_LIST.md) |
| **Armor & Utility Gear (3D)** | Config & crafting active | 11 sets / 15 mesh exports | `Head` (`ReconHood_T1`, `HoundChitinHelm_T2`, `SlagBreakerHelm_T3`), `Chest` (`ShdPatrolVest_T1`, `BehemothBastionRig_T2`, `GoliathFurnaceRig_T3`), `Arms` (2 pairs), `Legs` (2 pairs), `SHDShoulderLampArm_T1` | [ARMOR_MODEL_PRODUCTION_LIST.md](ARMOR_MODEL_PRODUCTION_LIST.md) |
| **NPC & World** | 35+ props & 2.3 km terrain | 2+ (Milestone 3) | Milestone 3 NPC Outfits | [ASSET_PRODUCTION_LIST.md](ASSET_PRODUCTION_LIST.md) |
| **R15 Player Animations** | 91 keys (83 manifest + 8 crouch/prone) | 3 clips (P2) | Left-leg limp walk, right-leg limp walk, injured crawl (plus syncing `crouch_prone_ids.json` into `manifest_animations.json`) | [ANIMS_ASSET_LIST.md](ANIMS_ASSET_LIST.md) |
| **Monster Animations** | 63 Open Cloud clips + procedural rig | 24 clips (optional) | Optional custom skinned rig upgrades | [ANIMS_ASSET_LIST.md](ANIMS_ASSET_LIST.md) |
| **SFX & Audio** | 87 / 157 slots (100% P0 & P1 done) | 70 slots (Batch 3 P2/P3) | Ragdoll/Locomotion Foley (`16`), Crime/Bounty/Mastery (`11`), Tactical HUD/UI (`9`), World Ambience/Phase 3 (`17`), P2 polish (`17` across Melee/Firearms/Monsters/Medical) | [SFX_PRODUCTION_LIST.md](SFX_PRODUCTION_LIST.md) |

---

## Project Structure & Getting Started

- `src/shared/` -> `ReplicatedStorage.Shared` (Configs, Types, ALS, Active Ragdoll, Procedural Anims)
- `src/server/` -> `ServerScriptService.Server` (Combat, AI, LimbHealth, Backpack, Workbench, Mastery)
- `src/client/` -> `StarterPlayerScripts.Client` (HUDs, Terminal, Mobile Controls, Camera, Weapon Client)
- `assets/blender/` -> Blender `5.2` models, R15 rigs, textures, and Open Cloud upload manifests
- `tools/` -> Asset uploaders, PBR pipeline, Jakarta terrain pipeline, `slash-synth`
- `docs/` -> Architecture handoffs, HTML UI mockups, and [UI_UX_CONTEXT_BUNDLE.md](docs/UI_UX_CONTEXT_BUNDLE.md)

### Build & Live Sync (Rojo 7.7.1)
```bash
# Generate sourcemap & build place file
rojo sourcemap default.project.json -o sourcemap.json
rojo build default.project.json -o "Test-map.rbxl"

# Start live sync server for Roblox Studio
rojo serve
```

### Reference Docs
- [docs/UI_UX_CONTEXT_BUNDLE.md](docs/UI_UX_CONTEXT_BUNDLE.md) - Full PC + Mobile UI/UX architecture, Z-order map, screenshots, and progression systems
- [AGENTS.md](AGENTS.md) - Non-negotiable Luau/AJU engineering guardrails and asset pipeline rules
- [ASSET_PRODUCTION_LIST.md](ASSET_PRODUCTION_LIST.md) - 3D model and animation production backlog
