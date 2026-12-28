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
- **Active Ragdoll Layering**:
  - Healthy `ActiveWalk` runs uniformly kinematic across `Root -> Core -> UpperLimbs -> LowerLimbs` (`RagdollConfig.CombatActivePhysics.Enabled = false`), while `Stumble`, `FullRagdoll`, wounded-arm limp, and knockback run full physics simulation.
  - Improved `AnimationConstraint` Beta uses normalized soft-constraint scale (`AngularStrength / LinearStrength = f / 60`, `AngularDamping / LinearDamping = 1.0` critical damping).

---

### 2. Combat System (For Honor Core Duel, Free-Flow & Monster Hunting)
Implemented across `src/shared/survival/DuelConfig.luau`, `src/server/survival/DuelCombatService/`, `src/client/survival/DuelClient/`, `src/server/survival/MonsterAiService/`, and `src/server/survival/MonsterComponentService/`.

- **5-Pillar Casual Duel (`Guard`, `Attack`, `Parry`, `Dodge`, `Shield Break`)**:
  - **3-Direction Guard**: `Left`, `Top`, `Right` (`GuardSwitchCooldownSec = 0.025s`).
  - **Attacks**: `Light` (`0.64s`, visual impact `0.78`, server impact `0.90`) and `Heavy` (`0.94s`, visual impact `0.80`, server impact `0.92`). Supports 3-hit combo chains (`ComboWindowSec = 2.4s`).
  - **Parry**: Casual-friendly server lag compensation (`0.14s`), early input buffer (`0.28s`), and `0.38s` auto-parry grace. Successful parry triggers stagger (`0.65s - 0.92s`) and opens a `1.15s` counter window.
  - **2-Stage Dodge**: Press Dodge for a quick sidestep (`0.34s`, `0.28s` i-frames, `38` studs/s). Press again within `0.20s - 0.78s` to chain into a Long Evasive Roll (`0.44s`, `0.38s` i-frames, `50` studs/s).
  - **2-State Stamina**: `100` max stamina (`24/s` regen). Depleting stamina triggers Shield Break Stumble (`2.02s` total, smoothly refilling `0% -> 100%` back to neutral).
- **Lock-On & Free-Flow Melee**:
  - Lock-on acquires targets within `26` studs and maintains up to `34` studs (`EngageReachStuds = 8.4`, automatic `StepIn` from `6.6 -> 5.6` studs).
- **HZD-Style Destructible Monster Hunting**:
  - Monsters feature detachable armor plates and clean-tear organs (`MonsterComponentService`, `MonsterFocusClient` visor scan `[C]`, `MonsterTelegraphClient` danger pulse & floor telegraphs).

---

### 3. Limb Health, Trauma, Dismemberment & Medical
Configured in `src/shared/LimbConfig.luau` and managed by `src/server/LimbHealthService/` and `src/server/survival/LimbReattachService.luau`.

- **Vitality Thresholds**:
  - `60%` Injured, `32%` Low-HP Limp/Stumble, `25%` Agony Curl, `0%` Mortal Collapse (`2.6s` duration).
- **Regional Bleeding & Floors**:
  - Intact arm/leg bullet hits clot at regional floors (`75%` Arms, `45%` Legs), while Head and Torso bleed fatally (`0%`).
  - Point-blank dismemberment (`CanDismember`) detaches physical limbs into debris; severed arms stop bleeding at `65%`, while severed head, torso, and legs remain fatal (`0%`).
  - Severed limbs can be physically recovered and reattached (`LimbReattachClient`, `LimbReattachHud`).
- **Triage Controls**:
  - `[B]` Bandage (stops bleeding), `[S]` Splint (treats limb fracture), `[J]` / `[M]` Field Medkit (full trauma restore, cap `4`).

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
