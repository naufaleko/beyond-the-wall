# Survival Shared Contracts (`src/shared/survival`)

Single source of truth for **Beyond The Wall** (Phase 1+). Every Scripter, Map Builder, 3D Modeler, UI Designer, and Balancer can work independently by respecting these contracts.

## Folder Map
- `src/shared/survival/` (Read-only contract during parallel work)
  - `SurvivalTypes.luau`: Strict Luau types + canonical `Attributes` key registry.
  - `ZoneConfig.luau`: `SafeShelter`, `Ring1Perimeter`, `Ring2Villages`, `Ring3GroundZero`, `SmugglerCamp` rules & fallback layout.
  - `MasteryConfig.luau`: 5 Mastery tracks (`Breaker`, `Medic`, `Scout`, `Warden`, `Artisan`), level curve, and perks (max 2 active in Shelter).
  - `MedicalConfig.luau`: `Bandage`, `Splint`, `FieldMedkit`, and Downed interaction timings (`Revive`, `Carry`, `Rob`, `Execute`).
  - `MeleeConfig.luau`: `ScrapCleaverBlade` preset, Free-Flow dash/Heavy/Whirlwind tuning, and `IsMeleeBlade` Tool attribute schema.
  - `DuelConfig.luau`: For Honor Core 3-direction Guard (`Left`/`Top`/`Right`), Light/Heavy timings, +110ms lag-comp Parry, Feint, Dodge I-frames, Stamina/OOS, and Guard-to-Limb mapping.
  - `ProceduralMeleeAnim.luau`: Full-body procedural melee stances (Free-Flow, Jump/Landing, 360 Whirlwind, and 3-Direction Duel Guard + Block/Parry/Dodge reactions).
  - `CrimeConfig.luau`: 30s Self-Defense window, RDR2 LOS witness radii, Wanted levels (0-3), and Bounty Gold payouts.
  - `SurvivalRemotes.luau`: `ReplicatedStorage.SurvivalSystemRemotes` factory/waiter.
- `src/server/survival/`: One ModuleScript per server domain (`SandboxWorldBuilder`, `ZoneService`, `MasteryService`, `BountyCrimeService`, `MedicalService`, `MeleeService`, `DuelCombatService`, `NpcDuelistService`, `DownedInteractionService`, `SurvivalBootstrap`).
- `src/client/survival/`: One ModuleScript per client view/controller (`FreeFlowTargetClient`, `MeleeClient`, `DuelGuardWidgetClient`, `DuelClient`, `MobileControlsClient`, `VictimFeedbackClient`, `SurvivalHudClient`, `SurvivalClientBootstrap`).

## Studio Hooks for Map Builders & 3D Modelers
- **Custom Map Zones**: Add `CollectionService` tag `"ZoneVolume"` to any transparent `BasePart` and set attribute `ZoneId` to `"SafeShelter"`, `"Ring1Perimeter"`, `"Ring2Villages"`, `"Ring3GroundZero"`, or `"SmugglerCamp"`. When at least one `"ZoneVolume"` exists in Workspace, `SandboxWorldBuilder` skips creating fallback test blocks.
- **Watchtower Posts**: Tag any Guard/Tower `BasePart` or `Model` with `"WatchtowerPost"` so `BountyCrimeService` runs instant Ring 1 witness checks around it.
- **Custom Firearms / Blades**: Stamp `IsBallisticGun = true` (see `WeaponConfig.luau`) or `IsMeleeBlade = true` (see `MeleeConfig.luau`) onto any Studio `Tool` (`Part` + `WeldConstraint` only, zero `Motor6D`).

## Standardized Controls (PC + Mobile Touch)
- **Melee Unlocked (Free-Flow)**:
  - PC: `LMB` Quick Free-Flow Combo (dash-slash to target), `Q` / tap `RMB` Heavy Slam & 360 Whirlwind, `Space + LMB` Jump Plunging Cleave, `Tab` / `Middle-Click` Toggle Duel Lock-On.
  - Mobile: Right-thumb `LIGHT`, `HEAVY`, `LOCK`, plus native `Jump` + `LIGHT` for Plunging Cleave.
- **Melee Locked-On (For Honor Duel Core - Variasi B)**:
  - PC: Move Mouse (`Left / Top / Right`) to switch Guard, `LMB` Light, `Q` / `RMB` Heavy & Timed Parry, `E` Feint (during Heavy windup), `Space + WASD` Sidestep Dodge, `Tab` / `Middle-Click` Unlock.
  - Mobile: Slide or tap **Variasi B Mini Guard Wheel**, `LIGHT`, `PARRY / HVY` (flashes bright on Parry Window), contextual `FEINT`, `DODGE`, `FREE` (Unlock).
- **Ballistic Firearms**:
  - PC: `LMB` Fire, `RMB` ADS, `R` Reload, `Alt` Free cursor.
  - Mobile: Right-screen drag to look, `FIRE` (supports aim-while-firing drag), `ADS` toggle, `RLD` button with live mag counter.
- **Survival & Downed**:
  - `H` / `G` / `J` (Mobile: bottom-center quick bar above hotbar): Use `Bandage` / `Splint` / `FieldMedkit`
  - `K` (Mobile: top-center tap button): Report witnessed Bandit when `WitnessAlert` is active
  - `M` (Mobile: top-left tap button): Toggle Mastery & Active Perks drawer (swap up to 2 perks inside Safe Shelter)
  - `E` / `F` / `T` / `Y` (Mobile: native touch `ProximityPrompt`): Revive / Carry (`B` or `Drop Carried` button) / Rob / Execute downed player or NPC

## Non-Negotiable Code Guardrails
- `--!strict` at top of every `.luau` file.
- Zero `Motor6D`, zero `.C0`/`.C1`, zero `AssemblyMass` impulses, zero `MaxTorque = 0`, zero `HumanoidRootPart.Anchored = true`.
- Zero optional tuple return syntax in Luau annotations.
- Zero em dashes or marketing buzzwords in player-facing UI strings.
