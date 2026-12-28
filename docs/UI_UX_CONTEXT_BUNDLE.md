# Beyond the Wall - UI/UX Context Bundle (PC + Mobile)

Self-contained handoff document for tweaking, auditing, or redesigning the UI/UX system of *Beyond the Wall* (`Test-map`). Covers design tokens, platform detection, paired PC vs Mobile layouts, 3D diegetic holograms, ScreenGui Z-order stacking, touch controls, modals/HUDs, loading screen, reference HTML mockups, verified codebase gotchas, and a quick tweak cheat-sheet.

Snapshot verified against repo source files under `src/client/**`, `src/replicatedFirst/**`, and `docs/**` (58 `.luau` files total across `src/client` and `src/replicatedFirst`). Note: this document is a read-only snapshot; live Roblox Studio `F5` playtest (both Desktop and Mobile Device Emulator) is still required after any edit.

---

## 1. Guardrails & Critical Codebase Gotchas

### 1.1 Non-Negotiable Rules (`AGENTS.md` + Global UI Standards)
1. **Strict Luau**: Every `.luau` file MUST start with `--!strict` on line 1.
2. **Avatar Joint Upgrade (AJU)**: Zero `Motor6D`, zero `.C0/.C1`, zero `MaxTorque = 0`, zero `HumanoidRootPart.Anchored = true` on living characters (important for diegetic/holo/beacon/camera scripts).
3. **Zero Em Dashes**: Do NOT put em dashes anywhere in UI text, prose, comments, or docs. Use `-`, `:`, `//`, or commas instead.
4. **Anti-Slop & Usability**:
   - Minimum body text `14-16px` where comfortable; dense mobile tactical HUD micro-badges exist in legacy compact slots (`8-12px`) and should be respected or scaled safely without clipping.
   - Tap targets `>= 44px` for standard/modal buttons and forms (WCAG AA contrast `>= 4.5:1` for normal text, `>= 3:1` for large text).
   - Visible `focus-visible` states on web mockups; real working handlers or remove dead buttons.
   - Always account for Roblox's modern Unibar `GuiService.TopbarInset` via `ShdUiTheme.GetSafeTopInsetY()` (never hardcode `Y = 0..48` for top bars).
   - Anti-orange-tint guardrail: `ShdUiTheme.ApplyDivisionAmberBar` puts `UIGradient` inside a child `AmberTopEdge`, never directly on the parent card.
   - Keep `ShdUiTheme` palette (`SignalOrange` as the single primary accent; calm obsidian/smoke glass surfaces). Do not rely on color alone for status (pair with text/glyph).
5. **Multi-Agent Claim Check (`log.md`)**: Several UI files currently appear in the `## File yang sedang di-claim` table of `log.md`:
   - `src/replicatedFirst/LoadingScreen.client.luau` (`copilot`)
   - `src/client/survival/VictimFeedbackClient.luau` (`lead`)
   - `src/client/survival/DuelGuardWidgetClient.luau` (`lead`)
   - `src/client/PistolClient.luau` (note: folder is `src/client/PistolClient/init.luau`, listed as `PistolClient.luau` under `lead`)
   - `src/client/ui/waist/ShdWaistHudMobileLayout.luau` (`lead`)
   - `src/client/survival/WorkbenchClient.luau` (`lead`)
   - `src/client/ui/ShdStageAtmosphere.luau` (`lead`)
   - `src/client/ui/TerminalScanObserverClient.luau` (`lead`)
   - `src/client/SmoothCameraController.luau` (`lead`)
   - `src/client/init.client.luau` (`lead`)
   Re-read `log.md` and release/coordinate claims before editing any of those files.

### 1.2 Critical Gotchas Discovered in Source
1. **`src/client/ui/weapons/ShdWeaponStripMobileLayout.luau` is DEAD / STALE CODE**:
   - Contains `1089` lines (an old duplicate of `ShdWaistHudMobileLayout.luau` with old top-left Suppressor/Swap/Decoy layout).
   - Verified via repo-wide search: **ZERO** files require or reference `ShdWeaponStripMobileLayout`.
   - The real mobile bottom-center weapon strip is built **inline** by `createBuiltInMobileWeaponLayout` inside `src/client/ui/ShdWeaponStripClient.luau` (`ShdWeaponStripMobileHUD`).
2. **`src/client/ui/ShdWorldArClient.luau` HAS A STALE/MISMATCHED MODULE BODY**:
   - `src/client/survival/SurvivalClientBootstrap.luau` (line 369) calls `ShdWorldArClient.new({ IsFocusScanActive = ..., IsTerminalOpen = ... })`.
   - However, `src/client/ui/ShdWorldArClient.luau` currently exports and returns the legacy `ShdStageAtmosphere` module (`SetActive`, `SetBlend`, `Step`, `GetStagePivot`, `GetStageMannequin`, `Destroy`, `ShdStageDepthOfField`, `rearBackdropPart`, `echoModel`).
   - Meanwhile, `src/client/ui/ShdStageAtmosphere.luau` (625 lines, used by `LimbHUD.luau`) is the newer Armory version (`ShdArmoryDepthOfField`, `STAGE_ELEVATION_Y = 320.0`, `TerminalScanObserverClient`). Do not assume `ShdWorldArClient.luau` contains live world-AR markers without checking/fixing it first!
3. **Mobile In-Place Harmonizer Overrides `MobileControlsClient.MOBILE_LAYOUT`**:
   - `src/client/ui/waist/ShdWaistHudMobileLayout.luau` scans `PlayerGui` descendants and **dynamically repositions, resizes, restyles, and even renames** external combat HUD buttons (`Text` / `Name` matching):
     - `"LIGHT"` -> renamed to `"ATK"` (`Primary`, `64x64` at `right:62, bottom:30`)
     - `"DODGE"` (`46x46` at `right:138, bottom:22`)
     - `"ADS"` / `"HEAVY"` (`46x46` at `right:122, bottom:78`)
     - `"LOCK"` / `"RLD*"` (`42x42` at `right:66, bottom:108`)
     - `MobileStanceBtn` (`42x42` at `right:16, bottom:214`)
     - `"LIGHT:*"` -> renamed to `"FL"` (`38x26` at top-right `right:202, top:safeTopY`)
     - `MobileDevToolsBtn` (`44x44` at top-right `right:202 + 44, top:safeTopY`)
     - `"SWAP"` -> renamed to `"SWP"` (`28x28` at bottom-center `-64, bottom:18`)
     - Label `"SUPPRESSOR:*"` card -> scaled `0.72 * sc` at bottom-center `0, bottom:56`
     - Label containing `"THROW "` / `"DECOY"` / `"SOUND LURE"` card -> scaled `0.74 * sc` at bottom-center `+18, bottom:18`
     - `FocusScanGui` or button text containing `"FOCUS SCAN"` -> hidden (`Visible = false`), replaced by `SCAN` pill inside `MobileTopRightUtilityLaneB`.
   - **Consequence**: Editing `MOBILE_LAYOUT` in `MobileControlsClient.luau` alone will NOT move harmonized buttons on mobile unless `applyAllHarmonizedPositions` in `ShdWaistHudMobileLayout.luau` is updated in sync.
   - **Auto-hide behavior**: The harmonizer automatically hides any `ScreenGui` containing harmonized buttons whenever `localPlayer:GetAttribute("ShdTerminalOpen") == true`.
4. **Hotbar Slot Count is `3`, NOT `4`**:
   - Comments in `ShdWeaponStripPcLayout.luau` (line 28) still mention "all 4 weapon slots", and `ShdWaistHudPcLayout` handles slot array cleanly, **but** `BackpackConfig.MaxHotbarSlots = 3` (`src/shared/survival/BackpackConfig.luau` line 44) and `KEYCODE_TO_SLOT` binds keys `One`..`Three` (`[1-3]`).
5. **Two Different `GetSafeTopInsetY()` Helpers Exist**:
   - `ShdUiTheme.GetSafeTopInsetY(extraPadPx?)` checks both `GuiService:GetGuiInset().Y` and `GuiService.TopbarInset.Max.Y` (min `58`).
   - `UiPlatform.GetSafeTopInsetY()` checks only `GuiService:GetGuiInset().Y + 12` (min `58`). Prefer `ShdUiTheme.GetSafeTopInsetY()` for new top banners so Unibar is always cleared.
6. **`ShdTerminalOpen` Global Visibility Gate**:
   - Almost every HUD checks `localPlayer:GetAttribute("ShdTerminalOpen") == true` and hides/suppresses input when the Character Terminal (`LimbHUD`) is open.
   - `ShdWeaponStripClient` also hides when `ShdScopeZoomActive == true`.
   - `SurvivalHudClient` (Convoy) and `WorkbenchClient` set/check `ShdModalOpen` and `ShdPromptLockCount` to coordinate `ProximityPromptService` and `PlayerModule` controls.
7. **Name Drift in `WorkbenchClient.isOtherModalOpen`**:
   - `WorkbenchClient.luau` lines 191-203 checks `playerGui:FindFirstChild("LimbHealthHUD")` and `playerGui:FindFirstChild("ConvoyDispatchGui")`, whereas the actual ScreenGui names are `"ShdCharacterTerminalHUD"` and `"SurvivalStatusHUD"`.

---

## 2. Complete UI/UX File Map

### 2.1 Core UI Engine (`src/client/ui/`)
| File | Size | Lines | Role |
|---|---:|---:|---|
| `src/client/ui/ShdUiTheme.luau` | 14,793 B | 486 | Design tokens (`Colors`, `Fonts`, `Tweens`), `GetSafeTopInsetY`, weapon labels/codes/calibers, procedural weapon glyphs (`CreateWeaponGlyph`), segmented bars, smoke scrim, corner brackets, hazard stripes, `ApplyDivisionAmberBar`. |
| `src/client/ui/UiPlatform.luau` | 1,052 B | 42 | Platform helper (`IsTouch`, `IsMobileLayout`, `GetSafeTopInsetY`, `GetViewportSize`, `Select`). |
| `src/client/ui/PerformanceTierClient.luau` | 11,522 B | 364 | Presets (`Balanced` default on touch or low `SavedQualityLevel <= 5`, `High` default on desktop), audio bus sliders (`CombatSfxPct`, `AmbienceSfxPct`), look sensitivity, `ProfileSettingsSync` (`0.45s` debounce). |
| `src/client/ui/ShdHoloPlane3D.luau` | 12,970 B | 442 | 3D diegetic `SurfaceGui` plane engine in `Workspace.ShdClientHoloStage` with optional parallax back-plane (`0.11` studs) + world `Beam` tether + diamond pin. |
| `src/client/ui/SpatialProjector.luau` | 6,689 B | 222 | Critically damped `Spring2D` (`omega=22.0`), `ProjectWorldPoint` with mobile thumb exclusion, 2-segment `NewLeaderLine`. |
| `src/client/ui/ShdWaistHudClient.luau` | 57,576 B | 1,495 | Main spatial combat HUD (`ShdSpatialCombatHUD`, `DisplayOrder=12`), top-right telemetry (Clock/Zone, Wanted, Combat Tag, Witness), PC `KeybindsHudPanel`, toast queue, delegates PC/Mobile specifics to `waist/*`. |
| `src/client/ui/ShdWeaponStripClient.luau` | 22,851 B | 747 | Hotbar logic (`MAX_SLOTS=3`), keys `1-3`, `Q` last weapon, `Alt+Wheel` cycle; inline mobile bottom-center 1-row strip (`ShdWeaponStripMobileHUD`). |
| `src/client/ui/ShdStageAtmosphere.luau` | 18,769 B | 625 | Newer local Armory scene at `Y = 320.0` (`ShdArmoryDepthOfField`, avatar clone, `TerminalScanObserverClient` scan HUD) used by `LimbHUD`. |
| `src/client/ui/ShdWorldArClient.luau` | 26,155 B | 836 | **Mismatch**: currently contains legacy `ShdStageAtmosphere` code; called by `SurvivalClientBootstrap` as `ShdWorldArClient.new({...})`. |
| `src/client/ui/IsacShoulderBeaconClient.luau` | 7,470 B | 260 | Cosmetic zero-mass welded ISAC ring on `UpperTorso` (`ShdIsacShoulderBeacon`) reflecting broken limbs / scan state. |
| `src/client/ui/TerminalScanObserverClient.luau` | 8,329 B | 279 | 3D `BillboardGui` (`TerminalScanHud`, `168x220`) rendered on nearby players when `InMenuTerminal` attribute is active. |
| `src/client/ui/DevToolsConsoleClient.luau` | 21,976 B | 580 | Allowlisted draggable console (`ShdFloatingDevConsole`, `DisplayOrder=85`, `[F8]`), 5 tabs (`Weapons`, `Items`, `Monsters`, `Time`, `Player`). |

### 2.2 Paired PC vs Mobile Layout Modules
| PC Layout | Mobile Layout | Consumer | Status |
|---|---|---|---|
| `src/client/ui/waist/ShdWaistHudPcLayout.luau` (14,222 B, 454 L) | `src/client/ui/waist/ShdWaistHudMobileLayout.luau` (39,604 B, 1,183 L) | `ShdWaistHudClient.luau` | Active |
| `src/client/ui/weapons/ShdWeaponStripPcLayout.luau` (1,518 B, 59 L) | `src/client/ui/weapons/ShdWeaponStripMobileLayout.luau` (35,488 B, 1,089 L) | `ShdWeaponStripClient.luau` | PC active (empty shell; slots live in 3D Waist Holo). **Mobile file unused/stale** (inline builder used instead). |
| `src/client/ui/limb/LimbHudPcLayout.luau` (12,639 B, 390 L) | `src/client/ui/limb/LimbHudMobileLayout.luau` (5,900 B, 188 L) | `LimbHUD.luau` | Active |
| `src/client/survival/ui/DuelGuardPcLayout.luau` (398 B, 19 L) | `src/client/survival/ui/DuelGuardMobileLayout.luau` (417 B, 16 L) | `DuelGuardWidgetClient.luau` | Active |
| `src/client/survival/ui/WorkbenchPcLayout.luau` (1,310 B, 47 L) | `src/client/survival/ui/WorkbenchMobileLayout.luau` (978 B, 31 L) | `WorkbenchClient.luau` | Active |

### 2.3 Root, Survival HUDs, Touch Controls, Modals & Loading
| File | Size | Lines | Role |
|---|---:|---:|---|
| `src/client/LimbHUD.luau` | 140,607 B | 3,965 | Main Character Terminal (`ShdCharacterTerminalHUD`, `DisplayOrder=22`), 6 tabs: `Body`, `Arsenal`, `Stats`, `Mastery`, `Squad`, `Settings`. |
| `src/client/MobileLandscapeLock.client.luau` | 988 B | 31 | Forces mobile/tablet into `Enum.ScreenOrientation.LandscapeSensor` (`MobileLandscapeLocked=true`). |
| `src/client/PistolClient/ReticleHud.luau` | 13,949 B | 436 | Crosshair, curved hit vitals (10 segments), sniper scope mask (`GtaShoulderAimDot`, `DisplayOrder=16`, `ScreenInsets=None`). |
| `src/client/PistolClient/init.luau` | 53,949 B | 1,541 | Firearm ADS/scope/steady breath (`[STEADY] HOLD BREATH` on touch) and `ShdIsAiming` / `ShdScopeZoomActive`. |
| `src/client/SmoothCameraController.luau` | 38,295 B | 1,018 | Shoulder camera framing (`goalNormX = 0.20` touch vs `0.19` desktop) and Armory avatar framing. |
| `src/client/survival/MobileControlsClient.luau` | 36,436 B | 1,037 | `BeyondTheWall_MobileControls` (`DisplayOrder=22`, `DeviceSafeInsets`): FreeFlow/Duel/Gun clusters, `MiniGuardWheel_VariasiB`, `MobileStanceBtn`, PUBG drag-up sprint guide, right-half look pad. |
| `src/client/survival/DownedActionWheelClient.luau` | 45,628 B | 1,357 | `DownedActionWheelHud` (`DisplayOrder=18`): PC 2.5D spatial leader-line callout vs Mobile bottom-center 2x2 dock (`280px`, `44px` rows, `6px` gap). |
| `src/client/survival/DuelGuardWidgetClient.luau` | 47,864 B | 1,279 | 3D `DuelGuardWidget_VariasiB` billboard (`216x216`), `DuelStatusHud` (`DisplayOrder=18`), `DuelLowEnergyVignette` (`DisplayOrder=3`). |
| `src/client/survival/WorkbenchClient.luau` | 61,060 B | 1,723 | `ShdExtractionGadgetHud` (`DisplayOrder=14`) quick strip + `ShdArtisanWorkbenchGui` (`DisplayOrder=28`) crafting modal. |
| `src/client/survival/LimbReattachClient.luau` | 33,302 B | 987 | `LimbReattachHud` (`DisplayOrder=19`): spatial pulse pins (`168x46`) on severed limbs with freshness bar + hold progress. |
| `src/client/survival/MonsterHudClient.luau` | 26,875 B | 751 | `ShdMonsterCombatHUD` (`DisplayOrder=8`): up to 3 regular spatial threat cards (`208x60`) + boss header bar (`<= 56` studs). |
| `src/client/survival/MonsterFocusClient/init.luau` | 56,442 B | 1,716 | `MonsterHitmarkerGui` (`DisplayOrder=16`): diagonal X hitmarker + visor sweep line + highlight scan grading. |
| `src/client/survival/MonsterTelegraphClient.luau` | 28,440 B | 821 | `MonsterDangerEdgePulse` (`DisplayOrder=14`): 3px edge warning hairlines + world `ShdTelegraphConvergenceGui` + floor neon corridors/rings. |
| `src/client/survival/PartyHudClient.luau` | 14,580 B | 479 | `ShdPartyInviteGui` (`DisplayOrder=22`): incoming invite banner (`44px` buttons) + world `ShdSquadChevron` billboards (`162x42`). |
| `src/client/survival/SurvivalHudClient.luau` | 14,630 B | 420 | `SurvivalStatusHUD` (`DisplayOrder=20`): Convoy Drop-Off Dispatch modal (`MaxSize 504x412`, `MinSize 310x260`). |
| `src/client/survival/ShoulderLightClient.luau` | 19,374 B | 604 | `ShoulderLightAlertsGui` (`DisplayOrder=18`): phase alert banner (`480x44` at `Y=74`) + mobile `MobileFlashlightBtn` & allowlisted `MobileDevToolsBtn`. |
| `src/client/survival/VictimFeedbackClient.luau` | 9,764 B | 271 | `SurvivalVictimVignette` (`DisplayOrder=2`, `ScreenInsets=None`): 4-edge crimson vignette + `DeathStatusBanner` (`312x72`) + Lighting CC/Blur. |
| `src/client/survival/FreeFlowTargetClient.luau` | 14,965 B | 513 | World `FreeFlowTargetReticle` billboard on current free-flow melee target. |
| `src/client/survival/SurvivalClientBootstrap.luau` | 18,292 B | 528 | Orchestrates HUD instantiation, allowlist check for `DevToolsConsoleClient`, `ShdFloatingDevConsoleToggle` attribute hook. |
| `src/client/WorkbenchBootstrap.client.luau` | 140 B | 5 | Entry shim calling `WorkbenchClient.Start()`. |
| `src/replicatedFirst/LoadingScreen.client.luau` | 35,990 B | 1,120 | `BeyondTheWallLoadingGui` (`DisplayOrder=10000`, `IgnoreGuiInset=true`, `ScreenInsets=None`), CRT overlay, boot log, `SG_LoadingMute`. |
| `src/replicatedFirst/LoadingScreenSlides.luau` | 3,009 B | 89 | 6 sector slides (`4.2s` duration, `0.95s` crossfade) with uploaded map image IDs and zone accent colors. |

### 2.4 Existing HTML/PDF Design References (`docs/`)
| File | Size | Purpose |
|---|---:|---|
| `docs/ui-system-pc.html` | 58,646 B | Full PC UI system catalog (tokens, buttons, HUD, terminal, duel, convoy, workbench, states, modals). |
| `docs/ui-system-mobile.html` | 55,642 B | Full Mobile UI system catalog (touch sizing, control canvas, mode matrix, thumb-arc, wheel, states). |
| `docs/duel-guard-mockups.html` | 51,555 B | Radial guard widget design variations (Variasi B selected). |
| `docs/team-pitch-deck.html` / `.pdf` | 102,697 B / 594,608 B | Game overview pitch deck. |

---

## 3. Exact `ScreenGui` Layering & `DisplayOrder` Stack

Sorted lowest to highest. All values verified directly from `Instance.new("ScreenGui")` calls:

| DisplayOrder | `ScreenGui.Name` | File | `IgnoreGuiInset` | `ScreenInsets` | Notes |
|---:|---|---|---|---|---|
| `2` | `SurvivalVictimVignette` | `VictimFeedbackClient.luau` | `true` | `None` | Full-screen 4-edge blood vignette + KIA banner. |
| `3` | `DuelLowEnergyVignette` | `DuelGuardWidgetClient.luau` | `true` | `None` | Full-screen low-stamina vignette (sits above blood vignette). |
| `8` | `ShdMonsterCombatHUD` | `MonsterHudClient.luau` | `true` | default | Boss header + up to 3 regular spatial threat cards. |
| `12` | `ShdSpatialCombatHUD` | `ShdWaistHudClient.luau` | `true` | default | Top-right telemetry, PC `KeybindsHudPanel`, mobile Lane B utility + conditional med/carry + custom jump. |
| `ShdWeaponSelectorGui` (`14`) | `ShdWeaponStripPcLayout.luau` | `true` | Compact Option 2 Split Focus Dock fixed bottom-center (Active Hero + Fixed Slots `1..6` + weapon silhouette icons + `EMPTY`/`INF` states + merged special melee combo/skill cooldown). |
| `ShdWeaponStripMobileHUD` (`13`) | `ShdWeaponStripClient.luau` | `true` | Compact Mobile Split Focus Dock fixed bottom-center (`166x46` hero + `40x40` fixed slots + silhouette icons + `EMPTY`/`INF` states). |
| `14` | `ShdExtractionGadgetHud` | `WorkbenchClient.luau` | `true` | default | Tactical gadget quick strip (Suppressor, Swap, Acid/Decoy). |
| `14` | `MonsterDangerEdgePulse` | `MonsterTelegraphClient.luau` | `true` | default | 3px orange edge warning hairlines (final `0.25s` evade window). |
| `16` | `GtaShoulderAimDot` | `ReticleHud.luau` | `true` | `None` | Center crosshair, curved vitals, circular sniper scope mask. |
| `16` | `MonsterHitmarkerGui` | `MonsterFocusClient/init.luau` | `true` | default | Diagonal X hitmarker + pulse visor sweep bar. |
| `18` | `DownedActionWheelHud` | `DownedActionWheelClient.luau` | `true` | default | PC spatial leader-line callout / Mobile bottom-center 2x2 dock. |
| `18` | `DuelStatusHud` | `DuelGuardWidgetClient.luau` | `false` | default | Duel guard status, stamina card, callout, PC keyboard hint pill. |
| `18` | `ShoulderLightAlertsGui` | `ShoulderLightClient.luau` | default (`false`) | default | Phase alert banner + mobile `FL` & `DEV` source buttons (harmonized on mobile). |
| `19` | `LimbReattachHud` | `LimbReattachClient.luau` | `true` | default | Severed limb pulse pins + hold-to-reattach bar. |
| `20` | `SurvivalStatusHUD` | `SurvivalHudClient.luau` | `true` | default | Convoy Drop-Off Dispatch modal (`Modal=true` cursor gate). |
| `22` | `ShdCharacterTerminalHUD` | `LimbHUD.luau` | `true` | default | 6-tab Character Terminal overlay (`ShdTerminalOpen=true`). |
| `22` | `BeyondTheWall_MobileControls` | `MobileControlsClient.luau` | default (`false`) | `DeviceSafeInsets` | Touch clusters, MiniGuardWheel, Stance, Sprint Guide, Right Look Pad. |
| `22` | `ShdPartyInviteGui` | `PartyHudClient.luau` | `true` | default | Incoming squad invite banner (top safe inset). |
| `28` | `ShdArtisanWorkbenchGui` | `WorkbenchClient.luau` | `true` | default | Full-screen crafting workbench modal. |
| `85` | `ShdFloatingDevConsole` | `DevToolsConsoleClient.luau` | `false` | default | Allowlisted draggable console (`[F8]`). |
| `10000` | `BeyondTheWallLoadingGui` | `LoadingScreen.client.luau` | `true` | `None` | Full-display boot loading overlay. |

> **Z-Order Watchout**: `ShdCharacterTerminalHUD`, `BeyondTheWall_MobileControls`, and `ShdPartyInviteGui` all share `DisplayOrder = 22`. `BeyondTheWall_MobileControls` stays out of the way when the Terminal opens because `ShdWaistHudMobileLayout`'s harmonizer disables harmonized external `ScreenGui`s while `ShdTerminalOpen == true`, and `PartyHudClient` hides its banner while `ShdTerminalOpen == true`.

### World / 3D Surface & Billboard GUIs
- `Workspace.ShdClientHoloStage` (`ShdHoloPlane3D.luau`): Anchored `SurfaceGui` panels (`AlwaysOnTop=false`, `LightInfluence=0`, `Brightness=1.45/1.55`), optional back-plane `0.11` studs behind Front + `Beam` tether + diamond pin.
- `DuelGuardWidget_VariasiB` (`DuelGuardWidgetClient.luau`): `BillboardGui` `216x216`, `AlwaysOnTop=true`, `LightInfluence=0`, `StudsOffsetWorldSpace=(0, 0.25, 0)`.
- `ShdTelegraphConvergenceGui` (`MonsterTelegraphClient.luau`): world diamond convergence reticle on telegraphing monster head/visor.
- `ShdSquadChevron` (`PartyHudClient.luau`): `BillboardGui` `162x42`, `MaxDistance=320`, `AlwaysOnTop=true`.
- `TerminalScanHud` (`TerminalScanObserverClient.luau`): `BillboardGui` `168x220`, `MaxDistance=120`, `AlwaysOnTop=false`.
- `FreeFlowTargetReticle` (`FreeFlowTargetClient.luau`): world reticle on active free-flow target.

---

## 4. Design System & Platform Architecture

### 4.1 `ShdUiTheme.luau` Tokens
- **Fonts**: `Display=Oswald`, `Heavy=GothamBlack`, `Bold=GothamBold`, `Body=GothamMedium`, `Mono=RobotoMono`.
- **Tweens**: `SnapOut` (`0.14s QuintOut`), `FastOut` (`0.18s QuartOut`), `FadeOut` (`0.24s QuadOut`), `StageIn` (`0.26s CubicOut`).
- **Weapon Maps** (`FormatWeaponName` / `FormatWeaponCode` / `FormatWeaponSubTag`):
  - `ScrapCleaverBlade`: `"CLEAVER"` / `"CLV"` / `"HEAVY BLADE // CQC"`
  - `TacticalHatchet`: `"HATCHET"` / `"HTC"` / `"FAST BLADE // TEAR"`
  - `BlockSMG`: `"SMG-9"` / `"SMG"` / `"9x19MM // AUTO"`
  - `BlockShotgun`: `"SHOTGUN"` / `"SHT"` / `"12G BUCK // BREACH"`
  - `BlockPistol`: `"PISTOL .45"` / `"PST"` / `".45 ACP // SIDEARM"`
  - `FrontierRifle`: `"RIFLE .308"` / `"RFL"` / `".308 // MARKSMAN"`
  - `HeavySniper`: `"APEX .50 BMG"` / `"SNP"` / `".50 BMG // ANTI-MATERIEL"`
- **Key Helpers**:
  - `GetSafeTopInsetY(extraPadPx?)`: respects both `GuiService:GetGuiInset().Y` and `GuiService.TopbarInset.Max.Y` (min `58`).
  - `ApplyDivisionAmberBar`: applies gradient strictly inside child `AmberTopEdge` (prevents orange-tinting entire card).
  - `CreateWeaponGlyph`: procedural geometric silhouettes (0 external asset latency).
  - `CreateSegmentedBar`, `CreateSmokeScrim`, `AddCorner`, `AddStroke`, `AddCornerBrackets`, `AddLeftAccent`, `AddTopBottomHairlines`, `AddHazardStripes`, `StyleHoloText`, `StyleWorldText`.

### 4.2 Platform Detection & Landscape Lock
- `UiPlatform.IsTouch()` -> `UserInputService.TouchEnabled`.
- `UiPlatform.IsMobileLayout(lastInputWasTouch?)` -> `TouchEnabled and (not KeyboardEnabled or lastInputWasTouch == true or ViewportSize.X <= 920)`.
- `UiPlatform.Select(pcValue, mobileValue)` -> branches strictly on `UserInputService.TouchEnabled`.
  - Used by `ShdWaistHudClient`, `ShdWeaponStripClient`, `LimbHUD`, `DuelGuardWidgetClient`, `WorkbenchClient`, `DevToolsConsoleClient`.
  - Hybrid dynamic switching (`IsMobileLayout`) is used by `DownedActionWheelClient` and `LimbReattachClient`.
- `MobileLandscapeLock.client.luau` forces `Enum.ScreenOrientation.LandscapeSensor` (allows 180-degree flip, sets `PlayerGui` attribute `MobileLandscapeLocked = true`).
- `PerformanceTierClient.luau`: `Balanced` default on touch or low `SavedQualityLevel <= 5`, `High` default on desktop (manual-only switches, no auto-downgrade). Controls `EnableHoloBackPlane`, `EnableHoloTether`, `StageEffects`, `LookSensitivityPct`, `CombatSfxPct`, `AmbienceSfxPct`, mutes buses while `SurvivalLoadingActive == true`, syncs via `SurvivalSystemRemotes.ProfileSettingsSync` (`0.45s` debounce).

---

## 5. PC vs Mobile Layout Matrix & Exact Coordinates

Mobile calibration target: **iPhone 17 Pro Landscape (`874 x 402 pt`)**, vertical scale helper `sc = math.clamp(vpY / 402.0, 0.85, 1.08)`.

### 5.1 Waist Hologram & Main Combat HUD (`ShdSpatialCombatHUD`, `DisplayOrder=12`)
| Feature | PC (`ShdWaistHudPcLayout`) | Mobile (`ShdWaistHudMobileLayout`) |
|---|---|---|
| 3D Waist Holo Canvas | `258 x 166 px` (`0.71 x 0.45` studs), `Interactive = true` | `244 x 62 px` (`1.48 x 0.37` studs), `Interactive = false` |
| Holo Projection | `AngularHeightFrac = 0.30`, `TargetYOffsetFactor = -0.02`, `BaseTiltYaw = 17.0`, `ScanTrackY = 110` | `AngularHeightFrac = 0.145`, `TargetYOffsetFactor = 0.08`, `BaseTiltYaw = 9.5`, `ScanTrackY = 59` |
| Empty Ammo Sub | `"[1-3]"` | `"UNARMED"` |
| Top-Right Telemetry (`Lane A`) | `TopRightSize = 264 x 190`, inset `right: 12`, clock row `28px`, alert `28px`, font `12px` | `TopRightSize = 168 x 210`, inset `right: 24`, clock row `24px`, alert `22px`, font `10px` |
| Top-Right Utility (`Lane B`) | Persistent `[M]` bottom-right; no separate scan pill | `MobileTopRightUtilityLaneB` at `right: -(202 + flOffset + devOffset), top: safeTopY`: `BAG` (`42x26`) + `SCAN` (`46x26` w/ cooldown bar) |
| Keybinds Panel | Bottom-left `204 x 246` (`16, -16`), desktop keyboard only | Hidden |
| Stealth Eye Position | `UDim2.new(0.5, 0, 1, -76)` | `UDim2.new(0.5, 0, 1, -52)` |
| Meds & Carry | Inside 3D Holo (`[B/S/M]`, `[B] DROP CARRIED`) | 2D bottom-center `MobileConditionalMedBar` (`BND`/`SPL`/`MED`) & `MobileCarryDropPill` (`-52`, `-80` w/ stealth) |
| Jump Button | Native Roblox `[Space]` | Custom `ShdCustomJumpArcBtn` (`42x42` at `right:16, bottom:86`), permanently hides Roblox `TouchGui.JumpButton` (`Position=2.5, 2.5`) without touching `DynamicThumbstick`. |

### 5.2 Mobile Thumb-Arc Map (Harmonizer Truth at `874 x 402`, `sc = 1.0`)
Defined in `ShdWaistHudMobileLayout.luau` (`applyAllHarmonizedPositions`) and overriding source positions:

| Control | Source Module | Harmonized Match | Size (`* sc`) | Anchor / Position |
|---|---|---|---:|---|
| Primary (`FIRE` / `LIGHT` -> `ATK`) | `MobileControlsClient` | `Text` = `FIRE`/`LIGHT` | `64 x 64` circle | Bottom-right: `right: 62, bottom: 30` |
| `DODGE` | `MobileControlsClient` | `Text == "DODGE"` | `46 x 46` circle | Bottom-right: `right: 138, bottom: 22` |
| `ADS` / `HEAVY` | `MobileControlsClient` | `Text == "ADS" \| "HEAVY"` | `46 x 46` circle | Bottom-right: `right: 122, bottom: 78` |
| `LOCK` / `RLD` | `MobileControlsClient` | `Text == "LOCK"` or prefix `"RLD"` | `42 x 42` circle | Bottom-right: `right: 66, bottom: 108` |
| `JUMP` (Custom) | `ShdWaistHudMobileLayout` | built-in | `42 x 42` circle | Bottom-right: `right: 16, bottom: 86` |
| `STANCE` (`TAP:CROUCH`, `HOLD 0.28s:PRONE`) | `MobileControlsClient` | `Name == "MobileStanceBtn"` | `42 x 42` circle | Bottom-right: `right: 16, bottom: 214` (matches `MOBILE_LAYOUT.Stance`) |
| `FL` (Flashlight) | `ShoulderLightClient` | prefix `"LIGHT:"` -> `"FL"` | `38 x 26` r5 | Top-right: `right: 202, top: safeTopY` |
| `DEV` (Allowlisted) | `ShoulderLightClient` | `Name == "MobileDevToolsBtn"` | `44 x 44` r6 | Top-right: `right: 246, top: safeTopY` |
| `Suppressor` Card | `WorkbenchClient` | label prefix `"SUPPRESSOR:"` | scale `0.72 * sc` | Bottom-center: `cx: 0, bottom: 56` |
| `SWP` (Swap Throwable) | `WorkbenchClient` | `Text == "SWAP"` -> `"SWP"` | `28 x 28` r5 | Bottom-center: `cx: -64, bottom: 18` |
| `Decoy` / `Acid` Card | `WorkbenchClient` | label has `"THROW "`/`"DECOY"`/`"SOUND LURE"` | scale `0.74 * sc` | Bottom-center: `cx: +18, bottom: 18` |

> **Important**: `MobileControlsClient` also builds the **Duel Mode** cluster (`MiniGuardWheel_VariasiB` `124x124` at `right:162, bottom:148`, `PARRY/HVY` `60` at `right:250, bottom:48`, `LIGHT/COMBO!` `54` at `right:58, bottom:132`, `DODGE` `48` at `right:162, bottom:48`, `UNLOCK` `46` at `right:58, bottom:192`), `GunScopeSteady` (`50` at `right:192, bottom:114`, visible only when `ShdScopeZoomActive`), `UnarmedDodgeBtn` (`52` at `right:58, bottom:64`), `RightTouchLookPad`, and PUBG-style left-thumbstick drag-up `PubgSprintDragGuide`. Any button whose text matches `LIGHT`, `DODGE`, `ADS`, `HEAVY`, `LOCK`, or `RLD` gets pulled by the harmonizer!

### 5.3 Weapon Dock (`ShdWeaponStripClient.luau` + `ShdWeaponStripPcLayout.luau`)
- **Unified Bottom-Center Split Focus Dock (PC + Mobile)**:
  - **PC (`ShdWeaponSelectorGui`, `DisplayOrder=14`)**: `ActiveWeaponHero` (`224x56`) + `FixedWeaponStrip` (`48x48` per slot, `MAX_SLOTS = 6`, keys `1-6`, `Q` last weapon, `Alt+MouseWheel` cycle). `Unified3dLoadoutRow` in `ShdWaistHudPcLayout` is now hidden (`Visible = false`).
  - **Mobile (`ShdWeaponStripMobileHUD`, `DisplayOrder=13`)**: `ActiveWeaponHero` (`166x46`) + `FixedWeaponStrip` (`40x40` per slot).
  - **Merged Special Melee HUD**: `WeaponHud.luau` standalone panel is disabled; its 3 combo diamonds, skill `[E]` cooldown bar, and skill hint now render inside `ActiveWeaponHero` when a special melee weapon (`Greatsword`, `Warhammer`, `Halberd`, `TwinKatanas`) is equipped.
  - **Fixed Slot Order & Icons**: Slots `1..N` stay permanently in place (no reordering on equip) and display `ShdUiTheme.CreateWeaponGlyph` silhouette icons.
  - **States**: Empty firearms (`mag == 0 and reserve == 0`) turn red (`CriticalBg` + `CriticalRed` + `"EMPTY"`); `DevInfiniteAmmo == true` turns green (`SafeBg` + `SafeEmerald` + `"INF"`).
  - **Dev Console (`DevToolsConsoleClient.luau`)**: `WEAP` tab now includes an `Infinite Ammo` toggle (`INF: ON` / `INF: OFF`) backed by `DevInfiniteAmmo` player attribute.

### 5.4 Downed Action Wheel (`DownedActionWheelClient.luau`, `DisplayOrder=18`)
- **PC**: Floating 2.5D spatial leader-line callout (`224px` wide) attached to helpless target (`< 30%` HP; `Execute`/`Rob` `< 25%` HP). Keys: `[Y]` Finisher, `[E]` Revive, `[F]` Carry, `[T]` Rob.
- **Mobile**: Bottom-center 2x2 dock (`MOBILE_PANEL_W = 280`, `MOBILE_ROW_H = 44`, `MOBILE_GAP = 6`, `MOBILE_MARGIN = 8`, `Position = UDim2.new(0.5, 0, 1, -64)`), clearing the max-scaled weapon strip below. Dynamic reflow for `1`, `2`, `3`, or `4` available actions (`Execute`, `Revive`, `Carry`, `Rob`).

### 5.5 Character Terminal / LimbHUD (`ShdCharacterTerminalHUD`, `DisplayOrder=22`)
6 tabs: `Body`, `Arsenal`, `Stats`, `Mastery`, `Squad`, `Settings`.

| Property | PC (`LimbHudPcLayout`) | Mobile (`LimbHudMobileLayout`) |
|---|---|---|
| Navigation Shell | `LeftShdNavRail` (`252 x 520` at `left:22, centerY:+8`), `CloseTerminalButton` (`132 x 44` at `right:-20, top:max(14,safeTopY)`), `Q`/`E` pager + pips | `MobileStageTopBar` (`left:146, top:6`, size `1,-156, 0,52`), `MobileCloseTerminalBtn` (`58 x 44`), short tab tags (`ARM`/`BAG`/`STAT`/`TREE`/`SQUAD`/`SET`) |
| `WorkspaceTransparency` | `0.08` | `0.04` |
| Bounds: `Body`/`Stats`/`Squad`/`Settings` | Right-anchored `464px` wide, `topY = max(66, safeTopY + 52)` (`Front` stage) | Right-anchored `0.61` width (`-10`), `top: 64` (`MobileLeft` stage leaving left 39% for avatar) |
| Bounds: `Arsenal` | Right-anchored `0.66` width (`-24`) (`Backpack` stage) | Full width `1,-20` at `top: 64` (`Backpack` stage) |
| Bounds: `Mastery` | Right-anchored `0.70` width (`-24`) (`Front` stage) | Full width `1,-20` at `top: 64` (`Front` stage) |
| Med Buttons | `"B BANDAGE [H] (%d)"`, `"S SPLINT [G] (%d)"`, `"M MEDKIT [J] (%d)"` | `"B BANDAGE (%d)"`, `"S SPLINT (%d)"`, `"M MEDKIT (%d)"` |
| Backpack Move Tag | `ShowBackpackMoveTag = true` (`"RESERVE WEAPONS"`, `"MEDS & ITEMS"`) | `ShowBackpackMoveTag = false` (`"WEAPONS"`, `"ITEMS"`) |
| Row Sizes | Armor slot `54px`, Backpack slot `64px`, Equip row `58px` | Armor slot `48px`, Backpack slot `54px`, Equip row `54px` |

### 5.6 Duel Guard Widget (`DuelGuardWidgetClient.luau`)
- Radial 3D billboard `DuelGuardWidget_VariasiB` (`216x216`): Inner player arc `r=52`, outer enemy stance/threat arc `r=68`, bottom energy arc `r=74` (8 segs), threat arrows `r=82`, 7 segments/arc (`Top: -142..-38`, `Left: 128..202`, `Right: -22..52`).
- PC (`DuelGuardPcLayout`): `BlockBrokenText = "CANNOT BLOCK [SPACE]"`, `ParrySize = 146x24`, `ParryText = "PARRY [RMB/Q]"`, `ShowKeyboardHintPill = true`.
- Mobile (`DuelGuardMobileLayout`): `BlockBrokenText = "CANNOT BLOCK: DODGE"`, `ParrySize = 112x24`, `ParryText = "PARRY!"`, `ShowKeyboardHintPill = false`.
- `DuelLowEnergyVignette` (`DisplayOrder=3`, `ScreenInsets=None`) renders full-display 4-edge stamina warning behind `DuelStatusHud` (`DisplayOrder=18`).

### 5.7 Workbench Strip & Modal (`WorkbenchClient.luau`)
- Strip (`ShdExtractionGadgetHud`, `DisplayOrder=14`):
  - **PC (`WorkbenchPcLayout`)**: Bottom-right (`1,-96, 1,-16`), `310x118`, `ThrowRow 264x46`, `Swap 74x46` (`"[5] Swap"`), `Throw 184x46` (`"[4] Acid Vial"` / `"[4] Decoy Can"`).
  - **Mobile (`WorkbenchMobileLayout`)**: Top-left (`0,12, 0,safeTopY`), `230x118`, `ThrowRow 228x44`, `Swap 60x44` (`"Swap"`), `Throw 162x44` (`"Throw Acid Vial"` / `"Throw Decoy Can"`). Note: on mobile, `ShdWaistHudMobileLayout` harmonizer intercepts the Suppressor/Swap/Decoy cards and moves them to bottom-center (`-56` / `-18`)!
- Crafting modal: `ShdArtisanWorkbenchGui` (`DisplayOrder=28`).

### 5.8 Other Key HUDs & Overlays
- **Aim & Scope (`ReticleHud.luau`, `GtaShoulderAimDot`, `DisplayOrder=16`, `ScreenInsets=None`)**: Scope aperture `520x520` circle sealed by opaque `UIStroke Thickness=210`, inner orange ring, mil/drop stadia lines, 10-segment curved hit vitals above lens (`ZIndex > 2`).
- **Monster HUD (`MonsterHudClient.luau`, `ShdMonsterCombatHUD`, `DisplayOrder=8`)**: Up to 3 frameless smoke cards (`208x60`) using `SpatialProjector` (mobile thumb exclusion: `maxX = vp.X - cardW - 236`, `maxY = vp.Y - cardH - 82`, `minX = 184` when low) for engaged regular monsters (`<= 38` studs, `10s` memory), plus boss header (`<= 56` studs).
- **Monster Telegraph (`MonsterTelegraphClient.luau`, `DisplayOrder=14`)**: Ground raycasted neon rails/corridors/rings (`RING_SEGMENT_COUNT=28`, `CORRIDOR_SEGMENTS=8`) + head diamond glint (`64px -> 18px`) + 3px edge warning bars during final `0.25s`.
- **Party HUD (`PartyHudClient.luau`, `ShdPartyInviteGui`, `DisplayOrder=22`)**: Incoming invite banner anchored below `ShdUiTheme.GetSafeTopInsetY()` with `44px` buttons + world `ShdSquadChevron` (`162x42`, cyan `#38BDF8`).
- **Survival/Convoy (`SurvivalHudClient.luau`, `SurvivalStatusHUD`, `DisplayOrder=20`)**: Convoy Dispatch modal (`0.92 x 0.84`, capped `504x412`, min `310x260`), uses invisible `Modal=true` button to unlock mouse cursor even while holding a gun.
- **Victim Feedback (`VictimFeedbackClient.luau`, `DisplayOrder=2`, `ScreenInsets=None`)**: 4-edge crimson vignette + `DeathStatusBanner` (`312x72` at `centerX, 0.16Y`: `"AGENT DOWN // KIA"`), plus `Lighting` `ColorCorrectionEffect` + `BlurEffect`.
- **Limb Reattach (`LimbReattachClient.luau`, `DisplayOrder=19`)**: Severed limb pulse pins (`168x46`) with emerald highlight, freshness progress bar, hold-to-reattach fill, `SpatialProjector` leader line.
- **Dev Tools Console (`DevToolsConsoleClient.luau`, `DisplayOrder=85`)**: Allowlisted only (`DevAccessConfig.IsAuthorizedUserId`). Panel size `440x540` PC / `340x460` Mobile, draggable header (`44px`), search box (`44px`), 5 category tabs (`Weapons`, `Items`, `Monsters`, `Time`, `Player`).
- **Loading Screen (`LoadingScreen.client.luau`, `DisplayOrder=10000`, `ScreenInsets=None`)**: Full-display CRT/boot log screen + 6 zone slides (`LoadingScreenSlides.luau`, `4.2s` per slide, `0.95s` crossfade) + `SG_LoadingMute` sound group.

---

## 6. Key Verbatim Code Snippets

### 6.1 `src/client/ui/UiPlatform.luau`
```lua
function UiPlatform.IsTouch(): boolean
	return UserInputService.TouchEnabled
end

function UiPlatform.IsMobileLayout(lastInputWasTouch: boolean?): boolean
	if not UserInputService.TouchEnabled then
		return false
	end
	local vpWidth = UiPlatform.GetViewportSize().X
	return not UserInputService.KeyboardEnabled or lastInputWasTouch == true or vpWidth <= 920
end

function UiPlatform.GetSafeTopInsetY(): number
	local insetTopLeft = GuiService:GetGuiInset()
	local topInset = math.max(58, insetTopLeft.Y + 12)
	return topInset
end

function UiPlatform.Select<T>(pcValue: T, mobileValue: T): T
	if UserInputService.TouchEnabled then
		return mobileValue
	end
	return pcValue
end
```

### 6.2 `src/client/ui/ShdUiTheme.luau` (Colors, Fonts, Tweens)
```lua
ShdUiTheme.Colors = table.freeze({
	Obsidian = Color3.fromRGB(6, 9, 14),
	SmokeGlass = Color3.fromRGB(11, 16, 24),
	Surface = Color3.fromRGB(16, 22, 32),
	SurfaceAlt = Color3.fromRGB(24, 33, 46),
	TrackDark = Color3.fromRGB(26, 35, 48),
	Hairline = Color3.fromRGB(86, 104, 128),
	HairlineBright = Color3.fromRGB(168, 188, 214),
	SignalOrange = Color3.fromRGB(255, 112, 12),
	OrangeHover = Color3.fromRGB(255, 148, 52),
	OrangeGlow = Color3.fromRGB(255, 186, 104),
	DivisionAmber = Color3.fromRGB(242, 134, 24),
	DivisionAmberDark = Color3.fromRGB(178, 84, 12),
	OrangeDim = Color3.fromRGB(92, 42, 10),
	OrangeInk = Color3.fromRGB(7, 10, 14),
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(228, 236, 248),
	TextMuted = Color3.fromRGB(178, 194, 214),
	SafeEmerald = Color3.fromRGB(56, 228, 164),
	SafeBg = Color3.fromRGB(12, 42, 32),
	CriticalRed = Color3.fromRGB(248, 68, 82),
	CriticalBg = Color3.fromRGB(68, 14, 20),
	PostureCyan = Color3.fromRGB(86, 212, 255),
	CyanBg = Color3.fromRGB(14, 38, 54),
	AcidLime = Color3.fromRGB(172, 238, 62),
	AmberWarning = Color3.fromRGB(255, 188, 32),
})

ShdUiTheme.Fonts = table.freeze({
	Display = Enum.Font.Oswald,
	Heavy = Enum.Font.GothamBlack,
	Bold = Enum.Font.GothamBold,
	Body = Enum.Font.GothamMedium,
	Mono = Enum.Font.RobotoMono,
})

ShdUiTheme.Tweens = table.freeze({
	SnapOut = TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	FastOut = TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
	FadeOut = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	StageIn = TweenInfo.new(0.26, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out),
})
```

### 6.3 Waist Holo `Spec`: PC vs Mobile
```lua
-- src/client/ui/waist/ShdWaistHudPcLayout.luau
ShdWaistHudPcLayout.Spec = {
	TopRightSize = Vector2.new(264, 190),
	StealthEyePos = UDim2.new(0.5, 0, 1, -76),
	CanvasW = 258,
	CanvasH = 166,
	BaseSizeStuds = Vector2.new(0.71, 0.45),
	Interactive = true,
	ScanTrackY = 110,
	AmmoSubEmpty = "[1-3]",
	AngularHeightFrac = 0.30,
	TargetYOffsetFactor = -0.02,
	BaseTiltYaw = 17.0,
}

-- src/client/ui/waist/ShdWaistHudMobileLayout.luau
ShdWaistHudMobileLayout.Spec = {
	TopRightSize = Vector2.new(168, 210),
	StealthEyePos = UDim2.new(0.5, 0, 1, -52),
	CanvasW = 244,
	CanvasH = 62,
	BaseSizeStuds = Vector2.new(1.48, 0.37),
	Interactive = false,
	ScanTrackY = 59,
	AmmoSubEmpty = "UNARMED",
	AngularHeightFrac = 0.145,
	TargetYOffsetFactor = 0.08,
	BaseTiltYaw = 9.5,
}
```

### 6.4 Mobile Controls `MOBILE_LAYOUT` (note harmonizer overrides!)
```lua
-- src/client/survival/MobileControlsClient.luau
local MOBILE_LAYOUT = table.freeze({
	GuardWheel = { Pos = UDim2.new(1, -162, 1, -148), Size = 124 },
	FreeFlow = {
		Light = { Size = 62, Pos = UDim2.new(1, -58, 1, -64) },   -- overridden by harmonizer -> 64 @ -62,-30
		Heavy = { Size = 52, Pos = UDim2.new(1, -128, 1, -56) },  -- overridden -> 46 @ -122,-78
		Lock = { Size = 48, Pos = UDim2.new(1, -58, 1, -134) },   -- overridden -> 42 @ -66,-108
		Dodge = { Size = 50, Pos = UDim2.new(1, -192, 1, -56) },  -- overridden -> 46 @ -138,-22
	},
	Duel = {
		ParryHeavy = { Size = 60, Pos = UDim2.new(1, -250, 1, -48) },
		Light = { Size = 54, Pos = UDim2.new(1, -58, 1, -132) },  -- overridden if text == "LIGHT"
		Dodge = { Size = 48, Pos = UDim2.new(1, -162, 1, -48) },  -- overridden if text == "DODGE"
		Unlock = { Size = 46, Pos = UDim2.new(1, -58, 1, -192) },
	},
	Gun = {
		Fire = { Size = 64, Pos = UDim2.new(1, -58, 1, -68) },    -- overridden -> 64 @ -62,-30
		Ads = { Size = 50, Pos = UDim2.new(1, -130, 1, -114) },   -- overridden -> 46 @ -122,-78
		Reload = { Size = 50, Pos = UDim2.new(1, -58, 1, -142) }, -- overridden -> 42 @ -66,-108
		Dodge = { Size = 50, Pos = UDim2.new(1, -130, 1, -52) },  -- overridden -> 46 @ -138,-22
		Steady = { Size = 50, Pos = UDim2.new(1, -192, 1, -114) },
	},
	Scan = {
		Size = 48,
		PosDefault = UDim2.new(1, -192, 1, -172),
		PosInDuel = UDim2.new(1, -248, 1, -148),
	},
	UnarmedDodge = { Size = 52, Pos = UDim2.new(1, -58, 1, -64) }, -- overridden if text == "DODGE"
	Stance = { Size = 42, Pos = UDim2.new(1, -16, 1, -214), HoldSec = 0.28 },
})
```

### 6.5 Paired `DuelGuard` & `Workbench` Specs
```lua
-- DuelGuardPcLayout.luau
DuelGuardPcLayout.Spec = {
	BlockBrokenText = "CANNOT BLOCK [SPACE]",
	ParrySize = UDim2.fromOffset(146, 24),
	ParryText = "PARRY [RMB/Q]",
	ShowKeyboardHintPill = true,
}

-- DuelGuardMobileLayout.luau
DuelGuardMobileLayout.Spec = {
	BlockBrokenText = "CANNOT BLOCK: DODGE",
	ParrySize = UDim2.fromOffset(112, 24),
	ParryText = "PARRY!",
	ShowKeyboardHintPill = false,
}

-- WorkbenchPcLayout.luau (bottom-right)
Position = UDim2.new(1, -96, 1, -16), Size = UDim2.fromOffset(310, 118),
Swap = "[5] Swap" (74x46), Throw = "[4] Acid Vial" / "[4] Decoy Can" (184x46)

-- WorkbenchMobileLayout.luau (top-left source; cards re-homed by harmonizer)
Position = UDim2.new(0, 12, 0, safeTopY), Size = UDim2.fromOffset(230, 118),
Swap = "Swap" (60x44), Throw = "Throw Acid Vial" / "Throw Decoy Can" (162x44)
```

---

## 7. Quick Tweak Cheat-Sheet

| Mau ubah apa? | File & Parameter yang diedit |
|---|---|
| Warna tema, font, tween global | `src/client/ui/ShdUiTheme.luau` (`Colors`, `Fonts`, `Tweens`) |
| Tinggi aman Unibar / notch atas | `ShdUiTheme.GetSafeTopInsetY(extraPadPx?)` (juga cek `UiPlatform.GetSafeTopInsetY`) |
| Posisi / ukuran tombol jempol kanan di HP (`ATK`/`DODGE`/`ADS`/`RLD`/`JUMP`/`STANCE`) | `src/client/ui/waist/ShdWaistHudMobileLayout.luau` (`applyAllHarmonizedPositions`) + sinkronkan `MOBILE_LAYOUT` di `MobileControlsClient.luau` |
| Posisi `FL` / `DEV` / `BAG` / `SCAN` top-right HP | `src/client/ui/waist/ShdWaistHudMobileLayout.luau` (`laneBRight = 202`, `Flashlight`, `DevTools`) |
| Posisi & ukuran weapon strip bawah HP | `src/client/ui/ShdWeaponStripClient.luau` (`MOBILE_SLOT_W = 58`, `MOBILE_SLOT_H = 32`, `MOBILE_SLOT_GAP = 4`, `Position = (0.5,0,1,-14)`). **Jangan edit `ShdWeaponStripMobileLayout.luau` (dead code).** |
| Jumlah slot hotbar senjata | `src/shared/survival/BackpackConfig.luau` (`MaxHotbarSlots = 3`) + `KEYCODE_TO_SLOT` di `ShdWeaponStripClient.luau` |
| Posisi 3D Holo pinggang (PC vs HP) | `ShdWaistHudPcLayout.Spec` / `ShdWaistHudMobileLayout.Spec` (`CanvasW/H`, `BaseSizeStuds`, `AngularHeightFrac`, `BaseTiltYaw`, `ComputeClampBounds`) |
| Jarak & layout dock Downed Actions di HP | `src/client/survival/DownedActionWheelClient.luau` (`MOBILE_PANEL_W = 280`, `MOBILE_ROW_H = 44`, `MOBILE_GAP = 6`, `UDim2.new(0.5, 0, 1, -64)`) |
| Lebar panel & tinggi baris Character Terminal | `src/client/ui/limb/LimbHudPcLayout.luau` / `LimbHudMobileLayout.luau` (`Spec`, `ApplyWorkspaceBounds`, `LeftShdNavRail`, `MobileStageTopBar`) |
| Teks / hint duel guard (PC vs HP) | `src/client/survival/ui/DuelGuardPcLayout.luau` & `DuelGuardMobileLayout.luau` |
| Ukuran & posisi `Suppressor` / `Swap` / `Decoy` | PC: `WorkbenchPcLayout.luau`. HP: `applyAllHarmonizedPositions` di `ShdWaistHudMobileLayout.luau` (`Suppressor`, `Swap`, `Decoy`) |
| Ukuran panel / jarak aman monster card dari jempol HP | `src/client/survival/MonsterHudClient.luau` (`208x60`) & `src/client/ui/SpatialProjector.luau` (`maxX = vp.X - cardW - 236`, `maxY = vp.Y - cardH - 82`) |
| Slide / durasi Loading Screen | `src/replicatedFirst/LoadingScreenSlides.luau` (`SlideDurationSec`, `CrossfadeSec`, `Slides`) |
| Default tier performa / audio bus | `src/client/ui/PerformanceTierClient.luau` |
| Kunci orientasi landscape mobile | `src/client/MobileLandscapeLock.client.luau` |
| Referensi HTML sebelum redesign (wajib 3 opsi) | `docs/ui-system-pc.html`, `docs/ui-system-mobile.html`, `docs/duel-guard-mockups.html` |

---

## 8. In-Game Visual Reference Gallery (Live Studio Screenshots)

All screenshots below were captured directly from the running Roblox Studio Client (`BEYOND WALL [Pre - Alpha]`) and stored in `docs/screenshots/` so any AI or designer can inspect the exact live UI layout, typography, colors, and spatial hierarchy.

### 8.1 Main Combat HUD & 3D Diegetic Waist Holo
- **Main HUD (Unarmed, Safe Shelter)**: `ShdSpatialCombatHUD` (top-right clock/zone + `KeybindsHudPanel` bottom-left), `ShdWeaponStripClient` (bottom-center), `ShdExtractionGadgetHud` (`[5] Swap`, `[4] Decoy Can`), and 3D world station signs (`SHELTER MEDICAL STATION`, `MASTERY & PERK BENCH`).

![Main Combat HUD PC](screenshots/01_main_hud_pc.jpg)

- **3D Diegetic Waist Holo + Equipped Weapon**: `ShdHoloPlane3D` (`Workspace.ShdClientHoloStage`) tethered to the player waist, `Artisan Workbench` world sign, and `Tempest Lance` melee combo/duel hint bar.

![Waist Holo Equipped](screenshots/11_waist_holo_equipped.jpg)

### 8.2 Character Terminal (`ShdCharacterTerminalHUD`, `[M]`)
Opened via `[M]` (PC) or `BAG` button (Mobile). Uses `ShdStageAtmosphere` at `Y = 320.0` with a 6-tab left navigation rail (`LeftShdNavRail`) and right workspace (`RightStageWorkspace`).

- **Tab 1: Armor Loadout (`1. ARMOR LOADOUT`)** - Regional armor slots (`Head`, `Chest`, `Arms`, `Legs`), limb triage glow status, and inline `CRAFT & EQUIP` actions.

![Terminal Tab 1 Armor Loadout](screenshots/02_terminal_body.jpg)

- **Tab 2: Backpack & Loot (`2. BACKPACK & LOOT`)** - Active HUD Slots `[1-3]` reorder/draw, Reserve Ammo Pouch, and sub-tabs (`RESERVE WEAPONS`, `MONSTER LOOT`, `MEDS & ITEMS`).

![Terminal Tab 2 Backpack and Loot](screenshots/03_terminal_arsenal.jpg)

- **Tab 3: Agent Stats (`3. AGENT STATS`)** - Stat allocation (`VIT`, `END`, `STR`, `PRC`, `AGI`) with `-` / `+` controls and derived combat/survival bonuses.

![Terminal Tab 3 Agent Stats](screenshots/04_terminal_stats.jpg)

- **Tab 4: Mastery Tree (`4. MASTERY TREE`)** - 5 discipline tracks (`BREAKER`, `MEDIC`, `SCOUT`, `WARDEN`, `ARTISAN`), 4-tier perk grid, `ACTIVE PERKS 2/2` slots, and right-side perk inspector.

![Terminal Tab 4 Mastery Tree](screenshots/05_terminal_mastery.jpg)

- **Tab 5: Squad (`5. SQUAD`)** - Party/squad status and invite management.

![Terminal Tab 5 Squad](screenshots/06_terminal_squad.jpg)

- **Tab 6: Settings (`6. SETTINGS`)** - Performance tier presets (`Balanced` / `High`), audio bus sliders (`CombatSfxPct`, `AmbienceSfxPct`), and look sensitivity.

![Terminal Tab 6 Settings](screenshots/07_terminal_settings.jpg)

### 8.3 Shelter Field Forge (`ShdArtisanWorkbenchGui`) & Dev Console
- **Workbench Crafting (`[1] Firearms & Blades` / `[2] Ammunition` / `[3] Tactical Tools`)** - Dual-source ingredient cards (City Mechanical Salvage on left, Monster Clean-Tear Organs on right) and recipe list below.

![Workbench Crafting](screenshots/08_workbench_crafting.jpg)

- **Workbench Weapon Upgrades (`[4] UPGRADES`)** - Tier `0/3` to `3/3` weapon upgrade rows with stat deltas (`Damage`, `Tear`, `Pierce`, `Handling Speed`) and material costs.

![Workbench Weapon Upgrades](screenshots/09_workbench_upgrades.jpg)

- **Floating Dev Console (`ShdFloatingDevConsole`, `[F8]`)** - Allowlisted draggable debug console with 5 tabs (`Weapons`, `Items`, `Monsters`, `Time`, `Player`).

![Floating Dev Console](screenshots/10_dev_console.jpg)

---

## 9. Crafting, Mastery, Inventory & Weapon Upgrade Systems

Context for the interconnected progression, inventory, crafting, and upgrade loops across `src/shared/survival/**`, `src/server/survival/**`, and `src/client/**`.

### 9.1 Inventory & Backpack System
- **Source Files**: `src/shared/survival/BackpackConfig.luau`, `src/server/survival/BackpackService.luau`, `src/client/LimbHUD.luau` (Tab 1 & Tab 2).
- **Active Hotbar (`MaxHotbarSlots = 3`)**:
  - Starter loadout: `ScrapCleaverBlade` (Slot 1) and `BlockPistol` (Slot 2, 12 rounds in mag, 0 reserve).
  - Reserve weapons are stored in `ReserveWeapons` and assigned to slots `[1-3]` via `BackpackAction` remote (`SwapReserveToSlot`, `MoveHotbarSlot`).
- **Reserve Ammo Pouch (`AmmoCaps`)**:
  - `Light` (48), `Shell` (16), `Heavy` (15), `AntiMateriel` (10).
  - Anti-softlock rule: Safe Shelter grants `ShelterEmergencyLightAmmo = 6` only when total mag + reserve rounds across all weapons equals `0`.
- **Dual-Pool Salvage & Monster Loot**:
  - **Unsecured Loot (`UnsecuredLoot`)**: Carried in field satchel (max `MaxUnsecuredItems = 8`). Carrying `>= 4` items triggers `GearClank` noise (`42.0` studs every `1.35s`). On death, drops as a world `DroppedSalvageSatchels` pickup (`150s` lifetime).
  - **Secured Loot (`MonsterLoot`)**: Banked automatically at Safe Shelter or via `WorkbenchAction` (`BankSalvage`). Can be sold for Gold Credits (`SellLoot` via `BackpackAction`) or spent on crafting/upgrades.
- **Regional Armor Loadout (`Head`, `Chest`, `Arms`, `Legs`)**:
  - Managed in Terminal Tab 1 (`1. ARMOR LOADOUT`). Supports `EquipArmor` and `CraftArmor` actions via `BackpackAction` remote.

### 9.2 Crafting & Shelter Field Forge (`Artisan Workbench`)
- **Source Files**: `src/shared/survival/WorkbenchConfig.luau`, `src/server/survival/WorkbenchService.luau`, `src/client/survival/WorkbenchClient.luau`, `src/client/survival/ui/WorkbenchPcLayout.luau`, `src/client/survival/ui/WorkbenchMobileLayout.luau`.
- **Interaction & Modal**:
  - `ShdArtisanWorkbenchGui` (`DisplayOrder = 28`), opens within `WorkbenchInteractRangeStuds = 13.5` of any `SurvivalArtisanWorkbench` tagged bench.
  - Permanent weapon unlocks use a `HoldToForgeDurationSec = 0.90s` hold interaction.
  - Remote: `WorkbenchAction` (`Craft`, `UpgradeWeapon`, `BankSalvage`) and `WorkbenchSync`.
- **Recipe Categories (`CategoriesOrder`)**:
  1. **`weapons` (`[1] Firearms & Blades`)**: 5 permanent unlocks (`Craft_TacticalHatchet`, `Craft_BlockSMG`, `Craft_BlockShotgun`, `Craft_FrontierRifle`, `Craft_HeavySniper`).
  2. **`ammo` (`[2] Ammunition`)**: 4 stackable ammo recipes (`Craft_AmmoLight12`, `Craft_AmmoShell6`, `Craft_AmmoHeavy5`, `Craft_AmmoBmg3`).
  3. **`gadgets` (`[3] Tactical Tools`)**:
     - `Craft_Suppressor` (Improvised Suppressor: `12` shots, dampens Pistol/SMG gunshot noise to `28.0` studs).
     - `Craft_AcidVial` (Cap `2`, `11.5` studs splash, `58` Armor Tear + `24` Body DMG, softens armor `1.45x` for `10s`).
     - `Craft_DecoyCan` (Cap `3`, `78.0` studs sound lure radius).
     - `Craft_FieldMedkit` (Cap `4`, full trauma kit `[J]`).
- **Dual-Source Economy**:
  - **City Mechanical Salvage**: `ScrapReceiver_T1`, `TemperedSpring_T1`, `SalvagedPowder_T1`, `HeavyAlloyBarrel_T2` (looted from Ring 1-3 caches via Focus Scan `[C]` + Hold `[E]` `2.0s` pry).
  - **Monster Clean-Tear Organs**: `StalkerSinew_T1`, `AcidGland_T1`, `VocalSac_T1`, `BehemothHornPlate_T2`, `BehemothCoreShard_T2`, etc. (carved from severed/defeated monsters).
- **Quick Gadget Strip (`ShdExtractionGadgetHud`, `DisplayOrder = 14`)**:
  - PC (`WorkbenchPcLayout`): bottom-right `[5] Swap` (`74x46`) and `[4] Acid Vial / Decoy Can` (`184x46`).
  - Mobile (`WorkbenchMobileLayout` + harmonizer): re-homed to bottom-center (`SWP`, `SUPPRESSOR`, `THROW`).

### 9.3 Weapon Upgrade System
- **Source Files**: `WorkbenchConfig.WeaponUpgradeTiers`, `WorkbenchService.luau` (`UpgradeWeapon` action), `BackpackService.luau` (`WeaponUpgrades` map), `WorkbenchClient.luau` (Tab `[4] UPGRADES`).
- **Tier Progression (`MaxWeaponUpgradeTier = 3`)**:
  - **Tier 1 (`Tier I: Field Tuned`)**: `1.12x` Damage, `1.15x` Tear, `+10` Armor Pierce, `1.08x` Handling Speed, `+25` Artisan XP. Cost: `2x ScrapReceiver_T1`, `1x StalkerSinew_T1`.
  - **Tier 2 (`Tier II: Bio-Etched`)**: `1.24x` Damage, `1.32x` Tear, `+22` Armor Pierce, `1.16x` Handling Speed, `+45` Artisan XP. Cost: `2x TemperedSpring_T1`, `2x AcidGland_T1`, `1x StalkerTendon_T1`.
  - **Tier 3 (`Tier III: Gore-Forged`)**: `1.38x` Damage, `1.55x` Tear, `+36` Armor Pierce, `1.25x` Handling Speed, `+80` Artisan XP. Cost: `1x HeavyAlloyBarrel_T2`, `1x BehemothHornPlate_T2`, `1x BehemothCoreShard_T2`.

### 9.4 Mastery Tree & Agent Stats System
- **Source Files**: `src/shared/survival/MasteryConfig.luau`, `src/server/survival/MasteryService.luau`, `src/client/LimbHUD.luau` (Tab 3 & Tab 4).
- **Agent Level & Stat Allocation (`3. AGENT STATS`)**:
  - `MaxAgentLevel = 30`. Stat Point (SP) economy: `5` starter SP + `2` SP per Agent Level + `2` SP per Mastery Track Level.
  - 5 Stats (`MaxPointsPerStat = 15`):
    - `VIT` (Vitality): `+4 Max Vitality & -3% Bleed Rate` per point.
    - `END` (Endurance): `+5 Max Stamina & -2.5% Limb Fracture DMG` per point.
    - `STR` (Strength): `+4% Melee Damage & +4% Armor TearPower` per point.
    - `PRC` (Precision): `+4% Weakpoint Crit & +2% Reload Speed` per point.
    - `AGI` (Agility): Move/dodge/sprint scaling.
  - Remote: `StatAdjustRequest` (`RequestSync`, `Add`, `Sub`, `Reset`).
- **Mastery Tracks & Perks (`4. MASTERY TREE`)**:
  - 5 Tracks (`MaxLevel = 20` each): `Breaker`, `Medic`, `Scout`, `Warden`, `Artisan`.
  - 20 Perks total (4 nodes per track at `LV 1`, `LV 2`, `LV 3`, `LV 5`):
    - **Breaker**: `BRK-I` Armor Shatter, `BRK-SHK` Shockwave Smash, `BRK-II` Concussive Impact, `BRK-III` Titan Breaker.
    - **Medic**: `MED-I` Combat Triage, `MED-AUR` Adrenaline Triage, `MED-II` Bone Setter, `MED-III` Field Surgeon.
    - **Scout**: `SCT-I` Trail Sense, `SCT-TRK` Track Scanner, `SCT-II` Ballistic Focus, `SCT-III` Weakpoint Hunter.
    - **Warden**: `WRD-I` Bounty License, `WRD-SEN` Warden Momentum, `WRD-II` Peacekeeper, `WRD-III` High Marshal.
    - **Artisan**: `ART-I` Precision Carve, `ART-SLV` Salvage Recycler, `ART-II` Field Pouches, `ART-III` Master Armorsmith.
  - Max `MaxActivePerks = 2` active perks equipped simultaneously via `EquipPerksRequest` (configured in Safe Shelter / Mastery & Perk Bench).

