# Monster Behaviour, Animation & Rig Context Bundle (Beyond the Wall / `Test-map`)

Dokumen konteks mandiri (self-contained) untuk agent lain yang akan me-tweak atau memperbaiki:
- **Rig monster** (`HumanoidRootPart`, `AnimationConstraint`, `BallSocketConstraint`, `JOINT_SPECS`, component welding, `ActiveWalk`/`Stumble`/`FullRagdoll`, soft-limit ramping)
- **Animasi monster** (ALS Blender KeyframeSequence 7x9, `MonsterAlsAnimator`, fallback prosedural Biped & Quadruped, `ProceduralMonsterAnim`, `MonsterAnimClient` foot pinning / native `IKControl`, dan pipeline Blender `build_monster_als_anims.py`)
- **Behaviour & AI monster** (FSM 14 phase, persepsi, aggro/memory/pack alert, combat kit per spesies, navigasi `AStarPathfinder` + `SmartNav` context steering, dan reaksi komponen rusak)

---

## 1. Guardrails & Temuan Gotcha Penting

### Guardrails Wajib (`AGENTS.md`)
1. **Strict Luau**: baris 1 setiap `.luau` wajib `--!strict`.
2. **AJU Only**: **ZERO `Motor6D`**, **ZERO `.C0`/`.C1`**. Semua joint memakai `AnimationConstraint` + `BallSocketConstraint` (+ native `IKControl` di client saat ALS aktif).
3. **Impuls Lokal**: pakai `part.Mass` (bukan `AssemblyMass`) untuk impuls limb/component.
4. **Improved `AnimationConstraint` Beta Scale**:
   - Monster rig (`JointSpecs.tuneAnimConstraint`) **sudah memakai normalized Beta scale**:
     - `AngularStrength`: `math.clamp(angStrength, 0.06, 1.5)` (`1.0` = stiff tracking, `0.26..0.42` = stumble, `0.12..0.14` = crippled leg).
     - `AngularDamping`: `math.clamp(angDamping, 0.35, 1.25)` (`~0.80..1.0`).
     - `LinearStrength = 1.0`, `LinearDamping = 1.0`.
5. **Copy Hygiene**: zero em dash di kode/UI/dokumen. Komentar singkat (1-2 baris, jelaskan *why*).
6. **Verifikasi Wajib Setelah Edit**:
   - `rojo sourcemap default.project.json -o sourcemap.json`
   - `rojo build default.project.json -o Test-map.rbxl`
   - Static checks (`--!strict`, 0 `Motor6D`, 0 `.C0/.C1`, 0 em dash, balanced `()`/`{}`).
   - Live Roblox Studio `F5` playtest dicatat jujur jika belum dijalankan.

### Gotcha Nyata di Codebase Saat Ini
1. **`NocturnalAlphaHound` belum punya entry khusus di `JointSpecs.luau`**, sehingga `resolveEffectiveSpec` jatuh ke `JOINT_SPECS.StalkerHound` (`HipHeight = 2.60`, padahal di `MonsterConfig` `Scale = 1.14` dan di `AnatomyAndCurves.luau` sudah di-scale ke `HipHeight = 2.964`).
2. **Dual Animation Path (`MonsterAlsActive`)**:
   - Saat semua 9 clip spesies berhasil dimuat (`MonsterAlsAnimator.IsReady == true`), server menyetel attribute `MonsterAlsActive = true` dan memutar `Animator` track. Client (`MonsterAnimClient.luau`) otomatis **tidak menimpa `Transform`**, melainkan memakai `stepNativeFootIKBlending` (Roblox `IKControl`).
   - Jika satu saja clip gagal load (`IsReady == false`), server otomatis fallback ke `stepBipedalWendigoTransforms` atau `ProceduralMonsterAnim.StepQuadrupedTransforms`, dan client fallback ke solver 2-bone analytical sagittal IK (`WorldFootPins`).
3. **glTF Orientation & Z-Mirror Fix (`MonsterRigBuilder/init.luau`)**:
   - `UpperTorsoBlenderCenter` dipakai untuk mengkalibrasi `rawOriginCF`. Jika `rawForward.Z > 0.0`, diterapkan `rotFix = CFrame.Angles(0, math.pi, 0)`.
   - Jika `FL_UpperLeg` ternyata berada di `+X` dan `FR_UpperLeg` di `-X`, builder otomatis menukar nama & mapping `FL<->FR`, `RL<->RR`, `Comp_LeftArmorPlate<->Comp_RightArmorPlate`, `Comp_FrontLeftPlate<->Comp_FrontRightPlate`, `Comp_LeftLegTendon<->Comp_RightLegTendon`.
4. **Komponen `AcidSac` CinderGoliath**: menempel di `UpperTorso` (dada magma vent), sedangkan spesies lain menempel di `LowerTorso`.
5. **Minor Code Hygiene / Dead Refs yang Sudah Ada**:
   - `SlotStep.luau` L4 masih `local PathfindingService = game:GetService("PathfindingService")` (tidak dipakai; navigasi aktif memakai `AStarPathfinder.luau` lewat `SmartNav.luau`).
   - `MonsterAiService/Types.luau` punya baris `export type` duplikat di atas; `WorldHelpers.luau` punya deklarasi konstanta duplikat (`SHELTER_BUFFER_STUDS`, `REGEN_*`, `ACID_GRAVITY`). Jangan bingung saat mengedit.
6. **Beda Monster vs Player di `FullRagdoll`**: monster mematikan `AlignPos`/`AlignOri` dan menyetel `RootAnim.IsKinematic = false, Enabled = false` (semua limb `CanCollide = true`, komponen yang masih `IsDescendantOf(rig.Model)` `CanCollide = false` agar armor terlepas tetap kolisi).

---

## 2. Peta File Lengkap

| Layer | File | Tanggung Jawab |
|---|---|---|
| Shared Config | `src/shared/survival/MonsterConfig.luau` | Data 7 spesies, semua komponen destructible, highlight palette, `SpawnPoints` (35+ titik 8192x8192), tuning HZD tear/armor/dodge |
| Shared Anim Registry | `src/shared/survival/MonsterAnimations.luau` | Registry auto-generated **63 asset ID** (7 spesies x 9 clip: `Idle`, `Walk`, `Run`, `TurnL`, `TurnR`, `Attack1`, `Attack2`, `Attack3`, `Stagger`) |
| Shared Proc Anim | `src/shared/survival/ProceduralMonsterAnim/init.luau` | Fallback quadruped locomotion, telegraph pose, CinderGoliath pose, Crawler rowing, Ruko echo sway |
| Shared Proc Anim | `src/shared/survival/ProceduralMonsterAnim/AnatomyAndCurves.luau` | `ANATOMY_SPECS` (koordinat joint + `SoleHeight`), kurva keypoint walk/trot/gallop, `getGaitTiming`, `solveSagittal2BoneIK` |
| Shared Proc Anim | `src/shared/survival/ProceduralMonsterAnim/Types.luau` | Tipe `QuadrupedAnimRig`, `WorldFootPin`, `SpeciesAnatomy`, `GaitTimingInfo` |
| Server Rig | `src/server/survival/MonsterRigBuilder/Types.luau` | Tipe `BuiltMonsterRig`, `MonsterPhysicsMode`, `MonsterLegChain`, `SpeciesJointSpec` |
| Server Rig | `src/server/survival/MonsterRigBuilder/JointSpecs.luau` | `JOINT_SPECS` (Blender -> Roblox), `tuneAnimConstraint` (Beta scale), `resolveEffectiveSpec` |
| Server Rig | `src/server/survival/MonsterRigBuilder/init.luau` | `Build`, `createAjuJoint`, `createMonsterHumanoidAndRoot`, template clone/fallback, component weld, `SetPhysicsMode`, `ApplyPose`, `PreSimulation` soft-limit loop |
| Server Anim | `src/server/survival/MonsterRigBuilder/BipedAnimLoop.luau` | `PreSimulation` stepper terpusat: pilih `MonsterAlsAnimator` vs `stepBipedalWendigoTransforms` vs `ProceduralMonsterAnim` |
| Server Anim | `src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau` | Load 9 clip per spesies, 3-way blend `Idle<->Walk<->Run` + `TurnL/TurnR`, trigger `Attack1/2/3/Stagger` |
| Server AI | `src/server/survival/MonsterAiService/Types.luau` | `AiPhase` (14 state), `MonsterSlot`, `AcidProjectile` |
| Server AI | `src/server/survival/MonsterAiService/init.luau` | `Start`, population reroll siang/malam, `Heartbeat` step loop, `NotifyGunshotNoise` (termasuk Ruko shriek -> pull Hounds), `NotifyDecoyLure`, Dev/Encounter spawn API |
| Server AI | `src/server/survival/MonsterAiService/SlotStep.luau` | FSM lengkap (Patrol, Return, Chase, Attack/Pounce/Shriek/TailLash/Charge/Spit, Fall ragdoll, Dead/Respawn), persepsi (LOS, hearing, FOV, scent, night stealth), `applySlotPose`, `steerAndMoveHeadFirst` |
| Server AI | `src/server/survival/MonsterAiService/SmartNav.luau` | Wrapper A*, fallback off-grid goal offset, string-pulling `simplifyWaypoints`, `computePackFlankGoal`, 12-dir context steering, `updateStuckMonitor` |
| Server AI | `src/server/survival/MonsterAiService/AStarPathfinder.luau` | Grid A* custom (binary min-heap, 8-dir octile, anti corner-cutting, memoized ground/shelter, `YieldEvery = 48`, partial fallback) |
| Server AI | `src/server/survival/MonsterAiService/WorldHelpers.luau` | `sampleGroundHit`, shelter exclusion (`SHELTER_BUFFER_STUDS = 7.5`), warna visor, konstanta regen/gravity |
| Server AI | `src/server/survival/MonsterAiService/VfxAndProjectiles.luau` | Telegraph cancel, Wendigo pose/overdrive VFX, claw arc, blackout cloud, ground slam, acid glob projectile & splash pool, `applyPlayerTrauma` |
| Server Damage | `src/server/survival/MonsterComponentService/init.luau` | Tracking komponen, `ArmorMitigation`, `CoreStaggerSec`, `LegCollapseSec`, `Crippled`, `SacDestroyed`, `BrokenShoulderCount` |
| Client Anim | `src/client/survival/MonsterAnimClient.luau` | 60-240Hz `PreSimulation` foot pinning, `stepBipedFootPin`, `stepNativeFootIKBlending` (Roblox `IKControl`), LOD half-rate/sleep, pooled dust rings, audio footstep, Behemoth/Goliath camera tremor |
| Blender Pipeline | `docs/monster-animations/build_monster_als_anims.py` | Generator armature `QUAD_BONES` + 54 clip 6 spesies quadruped (`FPS = 30`, koordinat `(x,y,z)->(-x,z,y)`) |
| Blender Docs | `docs/monster-animations/*.md` | Brief animasi per spesies (`stalker-hound.md`, `nocturnal-alpha-hound.md`, `ruko-lurker.md`, `ciliwung-crawler.md`, `armored-behemoth.md`, `cinder-goliath.md`, `wendigo-walker.md`) |

*(Catatan: `MonsterFocusClient`, `MonsterHudClient`, `MonsterTelegraphClient`, dan `MonsterComponentService/DropsAndCarve.luau` mengonsumsi attribute & event dari stack di atas.)*

---

## 3. Ringkasan 7 Spesies (`MonsterConfig.luau`)

| SpeciesId | Ring | Bipedal | Scale | HP | Patrol / Chase | Aggro / Leash | AttackRange | Spit Range | Special Kit / Flags |
|---|---:|:---:|---:|---:|---:|---:|---:|---:|---|
| `StalkerHound` | 1 | Tidak | 1.00 | 220 | 5.6 / 17.5 | 48 / 72 | 9.5 | 14-36 | Lunge melee (`30.0`), Acid spit, Blood Scent 2x |
| `NocturnalAlphaHound` | 2 | Tidak | 1.14 | 290 | 7.2 / 20.0 | 58 / 88 | 10.5 | 14-40 | `IsNightOnly = true`, Lunge (`34.0`), Acid spit, Blood Scent 2x |
| `RukoLurker` | 2 | Tidak | 0.96 | 195 | 4.8 / 16.5 | 22 / 64 | 9.0 | 13-32 | `BlindAcousticOnly = true`, `AlertHoundsOnLoudShot = true` (shriek menarik Hound radius 110 stud) |
| `CiliwungCrawler` | 2 | Tidak | 1.00 | 420 | 5.4 / 16.5 | 46 / 78 | 9.8 | 12-40 | Sprawled rowing gait, Lunge (`32.0`), Bile spit, `LegCollapseSec = 2.2` |
| `ArmoredBehemoth` | 2 | Tidak | 1.65 | 580 | 4.8 / 13.5 | 54 / 84 | 11.5 | 16-46 | GroundSlam (`MeleeLungeSpeed = 0`), Horn Charge (`34.0`, `1.05s`), Acid spit |
| `WendigoWalker` | 2 | **Ya** | 1.00 | 680 | 7.4 / 20.5 | 54 / 92 | 11.5 (+2.4) | 16-46 | 2-Hit Scythe Rake, Quad-Crawl Pounce, Shriek Blackout Cloud, 180 Tail Lash, 3-Glob Bile Mortar, Overdrive Enrage (<35% HP & Core utuh) |
| `CinderGoliath` | 3 (Boss) | Tidak | 2.15 | 4200 | 10.0 / 23.0 | 95 / 135 | 15.5 | 16-62 | Volcanic GroundSlam, Molten Slag Charge (`44.0`, `0.95s`), 180 TailWhip, 3-Glob Furnace Vent Eruption, `LegCollapseSec = 4.5` (collapse -> `Stumble`, bukan `FullRagdoll`) |

Global tactical constants (`MonsterConfig.luau`):
- `ArmorMitigation = 0.80`, `ArmorDeflectPierceThreshold = 0.35`, `TearFromRawDamageRatio = 0.45`, `GuardedCoreMultiplier = 0.45`, `CleanTearThresholdRatio = 0.85`
- `AcidDetonateRadiusStuds = 14.0`, `AcidDetonatePlayerDamage = 16.0`, `AcidDetonatePlayerLimbDamage = 20.0`
- `BloodScentAggroMult = 2.0`, `GunshotInvestigateHoldSec = 14.0`, `MaxAcousticLeashStuds = 260.0`
- `DodgeFlashWindowSec = 0.25`, `QuickDodgeIFrameSec = 0.34`, `PerfectDodgeBuffDurationSec = 2.5`, `PerfectDodgeBonusMult = 1.25`, `ChargeHitWidthStuds = 7.2`

---

## 4. Arsitektur Rig & Physics Mode

### Hierarki Model & Joint
```text
Model ("<DisplayName>_<SlotId>")
  |- HumanoidRootPart (PrimaryPart, RootPriority=127, Density=0.05, AlignPosition + AlignOrientation -> Workspace.Terrain.MonsterGoal_<name>)
  |- Humanoid (R15, EvaluateStateMachine=false, PlatformStand=true, BreakJointsOnDeath=false, RequiresNeck=false)
  |    |- Animator
  |    |- MonsterIKControls (dibuat di client oleh MonsterAnimClient saat ALS aktif: MonsterFootIK_FL/FR/RL/RR)
  |- LowerTorso  <--[Root: AnimationConstraint + BallSocketConstraint]-- HumanoidRootPart
  |- UpperTorso  <--[Waist]-- LowerTorso
  |- Head        <--[Neck]-- UpperTorso  (+ OpticVisor di-weld ke Head)
  |- Tail        <--[TailJoint]-- LowerTorso
  |- FL/FR chain <--[Hip]-- UpperTorso -> _UpperLeg -> [Knee] -> _LowerLeg -> [Ankle] -> _Foot
  |- RL/RR chain <--[Hip]-- LowerTorso -> _UpperLeg -> [Knee] -> _LowerLeg -> [Ankle] -> _Foot
  |- Comp_*      (di-weld via WeldConstraint: HeadPlate/AcousticCrest/VocalSac -> Head; AcidSac -> LowerTorso kecuali CinderGoliath -> UpperTorso; Tendon -> RL/RR LowerLeg; lainnya -> UpperTorso)
  |- NoCollisionConstraints (semua bodyParts saling no-collide + vs HRP/Visor)
```

### Batas `BallSocketConstraint` & Torque Scaling (`MonsterRigBuilder/init.luau`)
- `torqueScale = math.max(1.0, spec.HipHeight / 2.55) ^ 2`
- `Root`: cone `24°`, twist `±30°`, torque `100000 * torqueScale`, force `120000 * torqueScale`
- `Waist`: bipedal cone `42°` / twist `±48°`, quad cone `22°` / twist `±28°`, torque `42000 * torqueScale`
- `Neck`: bipedal cone `46°` / twist `±54°`, quad cone `36°` / twist `±42°`, torque `28000 * torqueScale`
- `TailJoint`: bipedal cone `68°`, quad cone `42°`, twist `±45°`, torque `14000 * torqueScale`
- `FL/FR` (`wideArm = isBipedalArm or isGoliathArm`):
  - `wideArm`: Hip cone `65°`/twist `±115°`, Knee cone `28°`/twist `±90°`, Ankle cone `35°`/twist `±60°`
  - normal leg: Hip cone `24°`/twist `±68°`, Knee cone `14°`/twist `±78°`, Ankle cone `18°`/twist `±60°`
  - Base torque: Hip `26000`, Knee `22000`, Ankle `16000` (x `torqueScale`).

### Ringkasan 3 Physics Mode (`MonsterRigBuilder.SetPhysicsMode`)
| Mode | AlignPos / AlignOri | RootAnim | Waist/Neck/Tail | Kaki (normal / crippled) | CanCollide |
|---|---|---|---|---|---|
| `ActiveWalk` | `Enabled=true`, `Rigidity=true`, Resp `40/44` | `Kin=true` (`1.0/1.0`) | `Kin=true` (`0.95/0.95`, Tail `0.90/0.95`) | Normal: `Kin=true`, `0.95/0.90`, `24000*tScale`; Crippled RL/RR: `Kin=false`, `0.14/0.90`, `900*tScale`, Foot collide | `UpperTorso`, `LowerTorso`, crippled Foot |
| `Stumble` | `Enabled=true`, `Rigidity=false`, Resp `16/11` | `Kin=true` (`1.0/1.0`) | `Kin=false`, `0.32/0.84` (Waist), `0.28/0.80` (Neck), `0.26/0.80` (Tail) | Normal: `Kin=false`, `0.42/0.85`, `6500*tScale`; Crippled RL/RR: `0.12/0.85`, `800*tScale` | HRP, `UpperTorso`, `LowerTorso`, `Head` |
| `FullRagdoll` | `Enabled=false` | `Kin=false, Enabled=false` | `Kin=false, Enabled=false` | Semua `Kin=false, Enabled=false` | Semua `BodyParts` (`Density=0.8, Friction=0.85`); `HRP=false`; `ComponentParts` di dalam model `false` |

### Soft-Limit Ramping (`MonsterRigBuilder/init.luau` L165-L218)
Berjalan di `RunService.PreSimulation` untuk mode selain `ActiveWalk`: memakai `RagdollConfig.SoftLimit` (`StartZoneFraction = 0.14`, `StrengthMultiplier = 1.8`, `DampingMultiplier = 1.35`, `TorqueMultiplier = 1.25`, `SmoothingRate = 12.0`). Menambah `Socket.MaxFrictionTorque`, dan jika joint non-kinematic & enabled ikut menaikkan `MaxTorque`, `AngularStrength` (clamp `0.06..1.5`), `AngularDamping` (clamp `0.35..1.25`).

### `JOINT_SPECS` Lengkap (`src/server/survival/MonsterRigBuilder/JointSpecs.luau`, verbatim)
```luau
local JOINT_SPECS: { [string]: SpeciesJointSpec } = {
	StalkerHound = LEGACY_QUADRUPED_HOUND_SPEC, -- HipHeight=2.60, UT=(0, 0.3429, 1.06), Waist=(0, 0.05, 0.25), Neck=(0, 0.32, -2.28), Tail=(0, 0.08, 2.28)
	-- FL: Hip(-1.18,-0.14,-1.48) Knee(-1.22,-1.26,-1.24) Ankle(-1.22,-2.14,-1.56) [FR mirror X+]
	-- RL: Hip(-1.12,-0.12, 1.52) Knee(-1.16,-1.22, 1.08) Ankle(-1.16,-2.08, 1.68) [RR mirror X+]

	RukoLurker = {
		IsBipedal = false,
		HipHeight = 2.60,
		UpperTorsoBlenderCenter = Vector3.new(0.0000, 0.2100, 0.9600),
		Waist = Vector3.new(0.0000, 0.0400, 0.2600),
		Neck = Vector3.new(0.0000, 0.1400, -2.1400),
		TailJoint = Vector3.new(0.0000, 0.0600, 2.3000),
		FL = { Hip = Vector3.new(-1.2600, 0.0200, -1.4400), Knee = Vector3.new(-1.3800, -1.2400, -1.0800), Ankle = Vector3.new(-1.3000, -2.2200, -1.4800) },
		FR = { Hip = Vector3.new(1.2600, 0.0200, -1.4400), Knee = Vector3.new(1.3800, -1.2400, -1.0800), Ankle = Vector3.new(1.3000, -2.2200, -1.4800) },
		RL = { Hip = Vector3.new(-1.0200, -0.1000, 1.5600), Knee = Vector3.new(-1.1200, -1.1800, 0.9600), Ankle = Vector3.new(-1.1200, -2.0600, 1.7600) },
		RR = { Hip = Vector3.new(1.0200, -0.1000, 1.5600), Knee = Vector3.new(1.1200, -1.1800, 0.9600), Ankle = Vector3.new(1.1200, -2.0600, 1.7600) },
	},
	CiliwungCrawler = {
		IsBipedal = false,
		HipHeight = 1.90,
		UpperTorsoBlenderCenter = Vector3.new(0.0000, 0.0400, 0.9400),
		Waist = Vector3.new(0.0000, -0.0200, 0.2400),
		Neck = Vector3.new(0.0000, 0.0400, -2.1000),
		TailJoint = Vector3.new(0.0000, -0.0400, 2.6000),
		FL = { Hip = Vector3.new(-1.2400, -0.1400, -1.3400), Knee = Vector3.new(-1.9000, -0.8600, -1.1000), Ankle = Vector3.new(-1.7600, -1.5800, -1.3800) },
		FR = { Hip = Vector3.new(1.2400, -0.1400, -1.3400), Knee = Vector3.new(1.9000, -0.8600, -1.1000), Ankle = Vector3.new(1.7600, -1.5800, -1.3800) },
		RL = { Hip = Vector3.new(-1.1400, -0.1600, 1.6800), Knee = Vector3.new(-1.8200, -0.8600, 1.3200), Ankle = Vector3.new(-1.7000, -1.5800, 1.8400) },
		RR = { Hip = Vector3.new(1.1400, -0.1600, 1.6800), Knee = Vector3.new(1.8200, -0.8600, 1.3200), Ankle = Vector3.new(1.7000, -1.5800, 1.8400) },
	},
	WendigoWalker = {
		IsBipedal = true,
		HipHeight = 4.62,
		UpperTorsoBlenderCenter = Vector3.new(0.0, 2.5000, 0.5000),
		Waist = Vector3.new(0.0, 1.3500, -0.1800),
		Neck = Vector3.new(0.0, 3.3200, -1.1200),
		TailJoint = Vector3.new(0.0, -0.1800, 0.5200),
		-- FL & FR = Extra-Long Hanging Claw Arms; RL & RR = Digitigrade Bipedal Legs
		FL = { Hip = Vector3.new(-1.4200, 2.8800, -0.6800), Knee = Vector3.new(-1.7800, 0.3600, -0.2800), Ankle = Vector3.new(-1.6600, -2.3200, -1.2200) },
		FR = { Hip = Vector3.new(1.4200, 2.8800, -0.6800), Knee = Vector3.new(1.7800, 0.3600, -0.2800), Ankle = Vector3.new(1.6600, -2.3200, -1.2200) },
		RL = { Hip = Vector3.new(-0.8600, -0.0500, 0.1000), Knee = Vector3.new(-0.9600, -2.1800, -0.9200), Ankle = Vector3.new(-0.9800, -3.9200, 0.3800) },
		RR = { Hip = Vector3.new(0.8600, -0.0500, 0.1000), Knee = Vector3.new(0.9600, -2.1800, -0.9200), Ankle = Vector3.new(0.9800, -3.9200, 0.3800) },
	},
	ArmoredBehemoth = {
		IsBipedal = false,
		HipHeight = 4.30,
		UpperTorsoBlenderCenter = Vector3.new(0.0, 0.5445, 1.9305),
		Waist = Vector3.new(0.0, 0.099, 0.528),
		Neck = Vector3.new(0.0, 0.462, -4.2075),
		TailJoint = Vector3.new(0.0, 0.132, 4.257),
		FL = { Hip = Vector3.new(-2.838, -0.264, -2.772), Knee = Vector3.new(-2.937, -2.112, -2.343), Ankle = Vector3.new(-2.937, -3.498, -2.739) },
		FR = { Hip = Vector3.new(2.838, -0.264, -2.772), Knee = Vector3.new(2.937, -2.112, -2.343), Ankle = Vector3.new(2.937, -3.498, -2.739) },
		RL = { Hip = Vector3.new(-2.673, -0.231, 2.772), Knee = Vector3.new(-2.772, -2.046, 2.046), Ankle = Vector3.new(-2.772, -3.399, 2.871) },
		RR = { Hip = Vector3.new(2.673, -0.231, 2.772), Knee = Vector3.new(2.772, -2.046, 2.046), Ankle = Vector3.new(2.772, -3.399, 2.871) },
	},
	CinderGoliath = {
		IsBipedal = false,
		HipHeight = 5.70,
		UpperTorsoBlenderCenter = Vector3.new(0.0000, 2.4500, 1.3800),
		Waist = Vector3.new(0.0000, 0.4500, 0.4500),
		Neck = Vector3.new(0.0000, 3.2500, -2.9500),
		TailJoint = Vector3.new(0.0000, -0.3500, 3.1000),
		FL = { Hip = Vector3.new(-2.6200, 2.7500, -2.1500), Knee = Vector3.new(-3.0600, -0.9500, -1.8500), Ankle = Vector3.new(-2.8800, -4.5500, -2.5500) },
		FR = { Hip = Vector3.new(2.6200, 2.7500, -2.1500), Knee = Vector3.new(3.0600, -0.9500, -1.8500), Ankle = Vector3.new(2.8800, -4.5500, -2.5500) },
		RL = { Hip = Vector3.new(-1.9200, -0.6500, 2.1500), Knee = Vector3.new(-2.1200, -2.9500, 1.6500), Ankle = Vector3.new(-2.0800, -4.8500, 2.4500) },
		RR = { Hip = Vector3.new(1.9200, -0.6500, 2.1500), Knee = Vector3.new(2.1200, -2.9500, 1.6500), Ankle = Vector3.new(2.0800, -4.8500, 2.4500) },
	},
}

local function tuneAnimConstraint(
	ac: AnimationConstraint,
	enabled: boolean,
	isKinematic: boolean,
	maxTorque: number,
	maxForce: number,
	angStrength: number,
	angDamping: number
)
	ac.Enabled = enabled
	ac.IsKinematic = isKinematic
	ac.MaxTorque = math.max(50.0, maxTorque)
	ac.MaxForce = math.max(200.0, maxForce)
	if BETA_DAMP_SUPPORT then
		local dyn = ac :: any
		dyn.AngularStrength = math.clamp(angStrength, 0.06, 1.5)
		dyn.AngularDamping = math.clamp(angDamping, 0.35, 1.25)
		dyn.LinearStrength = 1.0
		dyn.LinearDamping = 1.0
	end
end
```

### `SoleHeight` & `ANATOMY_SPECS` (`AnatomyAndCurves.luau`)
| SpeciesId | HipHeight | FL/FR SoleHeight | RL/RR SoleHeight | Walk/Trot/Gal Stride (stud) | Walk/Trot/Gal Duty |
|---|---:|---:|---:|---|---|
| `StalkerHound` | 2.60 | 0.431 | 0.492 | 2.85 / 4.90 / 8.60 | 0.62 / 0.48 / 0.34 |
| `NocturnalAlphaHound` | 2.964 | 0.491 | 0.561 | 2.85 / 4.90 / 8.60 | 0.62 / 0.48 / 0.34 |
| `RukoLurker` | 2.60 | 0.38 | 0.54 | 2.75 / 4.75 / 8.10 | 0.62 / 0.48 / 0.34 |
| `CiliwungCrawler` | 1.90 | 0.32 | 0.32 | 2.55 / 4.20 / 6.20 | 0.68 / 0.56 / 0.44 |
| `ArmoredBehemoth` | 4.30 | 0.742 | 0.841 | 4.30 / 7.00 / 11.40 | 0.70 / 0.52 / 0.36 |
| `CinderGoliath` | 5.70 | 1.15 | 0.85 | 5.40 / 8.80 / 13.80 | 0.72 / 0.52 / 0.36 |

*(Catatan: `MonsterConfig` `Scale = 1.0` untuk Stalker/Ruko/Crawler/Wendigo, `1.14` Alpha, `1.65` Behemoth, `2.15` Goliath. Di `AnatomyAndCurves.getStrideLengthStuds`, hanya `ArmoredBehemoth` yang dicek, `CinderGoliath` jatuh ke default hound jika dipanggil langsung tanpa `getGaitTiming`!)*

---

## 5. Sistem Animasi (Blender ALS + Fallback Prosedural + Client IK)

### 5.1 Alur Runtime
```text
Server (MonsterRigBuilder/BipedAnimLoop.luau -> RunService.PreSimulation):
  Jika IsCustomTemplate atau FullRagdoll -> MonsterAlsAnimator.StopAll()
  Else jika als.IsReady (MonsterAlsActive == true):
    MonsterAlsAnimator.Step(curSpeed, walkRef, runRef, yawRate, teleState, wendigoPose, actionPose, isStaggered, not isAlive)
  Else (fallback):
    Bipedal -> stepBipedalWendigoTransforms(...)
    Quad    -> ProceduralMonsterAnim.StepQuadrupedTransforms(...)

Client (MonsterAnimClient.luau -> RunService.PreSimulation):
  LOD: > perfSpec.MonsterSleepDist -> skip; di belakang kamera atau > MonsterFullRateDist -> half-rate (stepDt * 2)
  Hitung pinFL/FR/RL/RR (biped pakai stepBipedFootPin hanya RL/RR; quad pakai stepLegPin semua 4 kaki)
  Emit pooled dust rings, spatial footstep SFX (SG_Monsters), camera tremor (Behemoth/Goliath < 28 stud)
  Jika MonsterAlsActive == true:
    stepNativeFootIKBlending() -> Roblox IKControl Position (SmoothTime 0.03 biped / 0.045 quad)
    Suppressed saat telegraph ~= "None", legCollapsed, atau biped memiliki WendigoAnimPose aktif
  Else:
    ProceduralMonsterAnim.StepQuadrupedTransforms() dengan WorldFootPins + 2-bone analytical sagittal IK
```

### 5.2 Blender Asset Pipeline (`docs/monster-animations/build_monster_als_anims.py`)
- Rig `QUAD_BONES` (16 bone, nama = nama part Roblox): `LowerTorso`, `UpperTorso`, `Head`, `Tail`, `{FL,FR,RL,RR}_{UpperLeg,LowerLeg,Foot}`.
- Koordinat Roblox `(Y-up, depan=-Z, kanan=+X)` dikonversi ke Blender `(x,y,z)->(-x, z, y)` (depan `-Y`, `1 stud = 1 BU`), `FPS = 30`.
- Rotasi pose block: XYZ derajat (urutan `CFrame.Angles = Rx * Ry * Rz`): `+X` = depan naik/kaki ayun maju, `+Y` = belok kiri, `+Z` = guling kanan naik (`Z` negatif di kaki kiri = abduksi keluar).
- Loop clip memakai keyframe `1..N+1` (frame terakhir = frame pertama, dibuang saat export).
- Tidak ada bone vent/core/armor/crest/sac di `QUAD_BONES`.
- Backup rollback quadruped blocking/bobbing tersimpan di `assets/blender/Monsters/backups/`.

### 5.3 Registry Asset ID `MonsterAnimations.luau` (7 Spesies x 9 Clip)
Prioritas: `Idle`/`Walk`/`Run`/`TurnL`/`TurnR` = `Movement` (looped); `Attack1/2/3` = `Action3` (non-loop); `Stagger` = `Action4` (non-loop).

| Spesies | Idle (s) | Walk (s) | Run (s) | TurnL (s) | TurnR (s) | Attack1 (s) | Attack2 (s) | Attack3 (s) | Stagger (s) |
|---|---|---|---|---|---|---|---|---|---|
| `StalkerHound` | `83821775457598` (3.20) | `88128690787639` (1.07) | `73839594144501` (0.67) | `86474352744417` (1.07) | `100649065707687` (1.07) | `114454133882117` (1.13) | `78800452323904` (1.37) | `88274535941484` (1.63) | `88012880570338` (1.30) |
| `NocturnalAlphaHound` | `128403073094923` (4.00) | `78796797058347` (1.33) | `137549989886291` (0.80) | `127150597475375` (1.33) | `95684428651634` (1.33) | `92330915384036` (1.37) | `74873302750389` (1.63) | `80457443731826` (2.07) | `76896580453216` (1.50) |
| `RukoLurker` | `83083370476858` (4.00) | `83863561644134` (2.00) | `96192172429519` (0.60) | `112526047298238` (2.00) | `120382158869244` (2.00) | `138249026217614` (1.63) | `74101988798750` (1.37) | `116492210527477` (1.63) | `98148129799823` (1.30) |
| `CiliwungCrawler` | `135615906227232` (4.00) | `81704592595853` (1.33) | `94572556799933` (0.80) | `74078116781160` (1.33) | `112699858700733` (1.33) | `110081270195158` (1.23) | `90793756915313` (2.00) | `133498133903071` (1.47) | `115815921948385` (1.43) |
| `ArmoredBehemoth` | `76709450037073` (4.40) | `83150509321077` (1.60) | `126946568887997` (1.00) | `111279292686839` (1.60) | `131855259588595` (1.60) | `88135541362825` (2.40) | `123952248582037` (3.73) | `125085842779263` (3.87) | `130448984297652` (1.83) |
| `CinderGoliath` | `93607072988412` (5.00) | `85281186611020` (2.00) | `70693337284319` (1.20) | `107462313087111` (2.00) | `115836538297164` (2.00) | `101062486547554` (2.63) | `128767343995969` (4.10) | `100817075622216` (2.23) | `106395426658751` (2.03) |
| `WendigoWalker` | `119741235880096` (2.20) | `92635077069536` (1.45) | `140149041687043` (0.72) | `85407079148661` (0.65) | `101272622557580` (0.65) | `109124222416681` (0.55) | `90335465068227` (0.85) | `95461512047259` (0.72) | `119088921105055` (0.55) |

### 5.4 Mapping Attribute -> Action Clip (`MonsterAlsAnimator.luau`)
- `isStaggered` (`PhysicsMode == "Stumble"` atau `LegCollapsed == true`): **`Stagger`**
- Bipedal (`WendigoAnimPose`):
  - `"RakeWindup"` -> **`Attack1`**
  - `"ShriekRoar"` -> **`Attack2`**
  - `"PounceCrawlWindup"` -> **`Attack3`**
- Quadruped (`MonsterTelegraphState`):
  - `"Melee"` -> **`Attack1`**, `"Spit"` -> **`Attack2`**, `"Charging"` -> **`Attack3`**
- Quadruped (`ActionPose`):
  - `"MeleeStrike"` -> **`Attack1`** (speed `1.1`), `"VolcanicGroundSlam"` -> **`Attack2`**, `"TailWhip"` -> **`Attack3`** (speed `1.05`)
  - *(Perhatikan: `WindupVolcanicSlam`, `FurnaceVentEruption`, `MoltenSlagCharge`, `KneelCollapse` belum punya branch khusus di `MonsterAlsAnimator.luau`.)*

### 5.5 Blending `MonsterAlsAnimator.Step` (Verbatim L163-L202)
```luau
	local walkRef = math.max(2.0, walkSpeedRef)
	local runRef = math.max(walkRef + 2.0, runSpeedRef)
	local walkBlend = math.clamp(moveSpeed / walkRef, 0.0, 1.0)
	local runBlend = math.clamp((moveSpeed - walkRef) / (runRef - walkRef), 0.0, 1.0)

	local absYaw = math.abs(yawRateRad)
	local isPivot = moveSpeed < (walkRef * 0.38)
	local turnCap = if isPivot then 0.95 else 0.65
	local turnMag = math.clamp((absYaw - 0.18) / 1.65, 0.0, turnCap)

	local idleBase = 1.0 - walkBlend
	local idleW = math.max(0.001, idleBase * (1.0 - turnMag * 0.85))
	local walkW = math.max(0.001, walkBlend * (1.0 - runBlend))
	local runW = math.max(0.001, runBlend)

	idleTrack:AdjustWeight(idleW, 0.16)
	walkTrack:AdjustWeight(walkW, 0.16)
	runTrack:AdjustWeight(runW, 0.14)

	walkTrack:AdjustSpeed(math.clamp(moveSpeed / walkRef, 0.65, 1.45))
	runTrack:AdjustSpeed(math.clamp(moveSpeed / runRef, 0.78, 1.45))

	local turnL = ctrl.Tracks["TurnL"]
	local turnR = ctrl.Tracks["TurnR"]
	if turnL and turnR then
		if not turnL.IsPlaying then
			turnL:Play(0.12, 0.001, 1.0)
		end
		if not turnR.IsPlaying then
			turnR:Play(0.12, 0.001, 1.0)
		end
		local leftW = if yawRateRad > 0.18 then math.max(0.001, turnMag) else 0.001
		local rightW = if yawRateRad < -0.18 then math.max(0.001, turnMag) else 0.001
		local turnSpeed = math.clamp(0.75 + absYaw * 0.28, 0.8, 1.65)
		turnL:AdjustWeight(leftW, 0.12)
		turnR:AdjustWeight(rightW, 0.12)
		turnL:AdjustSpeed(turnSpeed)
		turnR:AdjustSpeed(turnSpeed)
	end
```

### 5.6 Client Native IK Blending (`MonsterAnimClient.luau` L270-L333, verbatim)
```luau
local function stepNativeFootIKBlending(
	rec: TrackedMonster,
	dt: number,
	teleState: string,
	legCollapsed: boolean,
	pinFL: WorldFootPin?,
	pinFR: WorldFootPin?,
	pinRL: WorldFootPin?,
	pinRR: WorldFootPin?
)
	local isBipedal = rec.Model:GetAttribute("MonsterIsBipedal") == true
	local rawWendigoPose = rec.Model:GetAttribute("WendigoAnimPose")
	local hasWendigoPose = typeof(rawWendigoPose) == "string" and rawWendigoPose ~= "None" and rawWendigoPose ~= ""
	local suppressIk = (teleState ~= "None") or legCollapsed or (isBipedal and hasWendigoPose)
	local blendAlpha = math.clamp(dt * 14.0, 0.0, 1.0)

	local function updateBipedLeg(leg: LegPinTracker, pin: WorldFootPin?)
		ensureLegIkControl(rec, leg)
		local ik = leg.IkControl
		local att = leg.IkTarget
		if not ik or not att then
			return
		end
		if suppressIk or not pin then
			ik.Weight = ik.Weight + (0.0 - ik.Weight) * blendAlpha
			return
		end
		-- Track XZ without lerping behind the Blender ALS stride; honor pin weight directly.
		att.WorldPosition = pin.AnkleWorldPos
		ik.SmoothTime = 0.03
		local targetWeight = math.clamp(pin.PinWeight, 0.0, 0.72)
		ik.Weight = ik.Weight + (targetWeight - ik.Weight) * blendAlpha
	end

	local function updateQuadLeg(leg: LegPinTracker, pin: WorldFootPin?, allowed: boolean)
		ensureLegIkControl(rec, leg)
		local ik = leg.IkControl
		local att = leg.IkTarget
		if not ik or not att then
			return
		end
		if not allowed or suppressIk or not pin then
			ik.Weight = ik.Weight + (0.0 - ik.Weight) * blendAlpha
			return
		end
		att.WorldPosition = att.WorldPosition:Lerp(pin.AnkleWorldPos, blendAlpha)
		ik.SmoothTime = 0.045
		local isSwinging = pin.SwingAlpha > 0.05 and pin.SwingAlpha < 0.95
		local targetWeight = if isSwinging then 0.14 else 0.78
		ik.Weight = ik.Weight + (targetWeight - ik.Weight) * blendAlpha
	end
```

---

## 6. Monster AI Behaviour & State Machine (`MonsterAiService`)

### 6.1 14 Phase (`MonsterAiService/Types.luau`)
`Patrol` | `Chase` | `TelegraphMelee` | `Lunging` | `SlashCombo2` | `TelegraphPounce` | `Pouncing` | `TelegraphShriek` | `TelegraphTailLash` | `TelegraphCharge` | `Charging` | `TelegraphSpit` | `Return` | `Dead`

### 6.2 Persepsi, Aggro & Memory (`SlotStep.luau` L315-L530)
- **Line of Sight (`hasLineOfSight`)**: raycast dari tinggi mata `max(1.6, HipHeight*0.55 + 0.55)` ke dada atas (`+1.75`), lalu fallback ke tengah badan (`+0.25`) agar tanggul/curb rendah tidak membutakan monster.
- **Hearing Radius 360° (`computeHearingRange`)**:
  - Prone: diam `3.2`, gerak `5.0`
  - Crouch (`IsWalkToggled`): diam `5.5`, gerak `9.5`
  - Berdiri: diam/lambat `8.5`, lari/jalan `>=4.5` -> `18.0`, sprint `>=13.5` -> `38.0`
- **Close Sense Range**: Prone `4.5`, Crouch `8.5`, Normal `14.0` (butuh LOS); atau jarak `<= 6.5` otomatis terdeteksi.
- **FOV Cone** (kecuali `BlindAcousticOnly` atau sedang mencium darah `scentMult > 1.0`):
  - Depan (`facingDot >= 0.20`): `1.0x`
  - Samping (`-0.35..0.20`): `0.72x`
  - Belakang: `0.0x` (`0.45x` saat `Return`)
- **Stealth Multiplier**:
  - Malam + senter mati (`not FlashlightOn`, bukan blind): `DayNightConfig.FlashlightOffNightStealthMult`
  - Crouch: `0.52x`, Prone: `0.35x`
  - Blood Scent (`StalkerHound` / `NocturnalAlphaHound` terhadap player bleeding & tidak suppressed adrenaline): `2.0x` (`BloodScentAggroMult`)
- **Memory & Pack Alert**:
  - `MEMORY_HOLD_SEC = 7.0` saat LOS hilang (kecuali player masih bergerak dekat `<= 10.0` stud dengan speed `> 3.5`).
  - `PACK_ALERT_RADIUS = 52.0`: saat monster pertama melihat player, monster lain dalam radius 52 stud ikut masuk `Chase` (kecuali `DevAiMode` `FreezeStill`/`PassivePatrol`).
- **Suara Tembakan & Decoy (`MonsterAiService/init.luau`)**:
  - `NotifyGunshotNoise`: menarik monster di radius suara (dibatasi `MaxAcousticLeashStuds = 260.0`), hold `14.0s`. Jika `RukoLurker` (`AlertHoundsOnLoudShot`), ia mengeluarkan shriek yang menarik `StalkerHound`/`NocturnalAlphaHound` dalam radius `110.0` stud!
  - `NotifyDecoyLure`: mengarahkan `PatrolGoal` ke titik umpan selama `12.0s`.
- **Bandit Target**: monster juga bisa menarget NPC berattribute `BanditScavenger == true` dalam jarak `AggroRange * 0.85`.
- **Regen Idle**: setelah `14.0s` tanpa combat (`REGEN_IDLE_DELAY_SEC`), HP regen `18.0/s` (`REGEN_PER_SEC`).
- **DevAiMode**: `"Hostile"` (default), `"PassivePatrol"`, `"FreezeStill"`.

### 6.3 Prioritas Keputusan Serangan di `Chase` (`SlotStep.luau` L1175-L1410)
1. **Anti-Flank 180 Tail Sweep** (`WendigoWalker` `9.5` stud / `CinderGoliath` `13.0` stud, target di belakang `facingDot < -0.08`, butuh LOS).
2. **Heavy Charge** (`ArmoredBehemoth` / `CinderGoliath`, `14..36/42` stud, disabled saat `rt.Crippled`, lead aim `0.28s`).
3. **Wendigo Quad-Crawl Pounce** (`12..28` stud, disabled saat `rt.Crippled`, windup `0.72s`, flight `0.52s`, arc lift `3.45`, cooldown `7.4s * cdMult`).
4. **Wendigo Shriek Blackout Cloud** (`6.5..22` stud, disabled jika `SpineCore` rusak, windup `0.76s`, radius `10.5` damage / `17.5` cloud, cooldown `16.5s * cdMult`).
5. **Melee** (Behemoth/Goliath = GroundSlam; Wendigo = 2-hit Scythe Rake `Lunging` -> `SlashCombo2`; Hound/Crawler/Ruko = Lunge bite).
6. **Spit / Bile Mortar / Furnace Eruption** (disabled jika `rt.SacDestroyed`; Wendigo & Goliath menembak 3-glob cluster salvo!).
7. **Pursue / Tactical Sidestep**: jika `dist > effAttackRange * 0.68`, pakai `resolvePathMoveDir` + `steerAndMoveHeadFirst`; jika sudah dekat & menunggu cooldown, sidestep kiri/kanan (flip tiap `2.2..3.6s`).

### 6.4 Reaksi Kerusakan Komponen (`MonsterComponentService/init.luau`)
- `ArmorPlate` pecah -> stagger `+0.95s` (Core terbuka bila `>= MinPlatesBrokenToExpose`), update `BrokenShoulderCount` (mengurangi damage slam Goliath `-5.5` per shoulder, atau speed/reach rake Wendigo `0.82x`!).
- `SpineCore` Wendigo punya `180` HP: saat habis, Shriek dan Overdrive mati tanpa drop, tapi core tetap bisa kena crit.
- `AcousticCrest` Lurker pecah -> `Deafened`, semua indera termasuk radius suara tembakan x `DeafenedSenseMult` (`0.35`).
- `WeakpointCore` hit saat terbuka -> crit `CoreCritMult`, stagger `CoreStaggerSec` (cooldown `CoreStaggerCooldownSec`).
- `ElementalSac` pecah -> `SacDestroyed = true` (mematikan Spit/Mortar selamanya!), ledakan `AcidDetonateSelfDamage`, stagger `+1.2s`.
- `LegTendon` putus -> `Crippled = true` (speed x `CrippledSpeedMult`, mematikan Charge/Pounce!), `CollapseUntil` + `StaggeredUntil` = `LegCollapseSec` (`CinderGoliath` masuk `Stumble`, spesies lain `FullRagdoll`).
- Hit tunggal `finalDamage >= 26.0` (saat tidak sedang stagger) -> micro-stagger `0.48s`.
- **Wendigo Overdrive** (`SlotStep.luau` L933): aktif saat `HP <= 35%` dan `SpineCore` belum pecah -> `speed * 1.22`, `cooldown * 0.78`.
- **Fall Damage** (`SlotStep.luau` L600): jika `fallDrop >= 16.0` stud, monster jatuh `FullRagdoll` `1.0s`, damage `min(MaxHealth*0.25, (fallDrop - 12)*2.5)`.

### 6.5 Locomotion Head-First (`SlotStep.luau` L630-L672)
- `steerAndMoveHeadFirst` selalu berbelok dulu lewat `smartNav.computeContextSteerDir`.
- Jika `alignDot < 0.50`: **pivot di tempat** (turunkan speed, tidak geser miring) supaya animasi `TurnL`/`TurnR` terbaca natural.
- `moveSlotAlong` mengecek: separasi antar monster (`3.2 * (scaleA + scaleB)`), probe obstacle horizontal (`bodyClearance = clamp(Scale*1.25, 1.0, 2.4)`), batas `SafeShelter` (`7.5` stud buffer), batas arena `CinderGoliath` (monster Ring 3 lain dilarang masuk kecuali `CinderGoliathSupport`), `maxStepUp = max(3.5, HipHeight*0.85)`, `MIN_WALKABLE_NORMAL_Y = cos(42 deg)`, dan **wall-slide** sepanjang sumbu X atau Z bila terhalang.

---

## 7. Sistem Navigasi (`SmartNav.luau` + `AStarPathfinder.luau`)

### `AStarPathfinder.luau`
- Grid `DEFAULT_CELL_SIZE = 5.0` stud (jarak `> 110.0` stud -> `LARGE_DIST_CELL_SIZE = 7.0`).
- `MAX_EXPANSIONS = 220`, `YIELD_EVERY = 48` (mencegah freeze Heartbeat server).
- Fast direct shortcut: jika jarak `<= 28.0` dan garis lurus + midpoint slope/shelter bebas, langsung return tanpa ekspansi node.
- 8 arah dengan **octile heuristic**, melarang corner-cutting diagonal jika salah satu cardinal tetangga terblokir.
- Integer cell packing: `(gx + 32768) * 65536 + (gz + 32768)`.
- Slope cost penalty: `math.abs(nextY - curGroundY) * 0.12`.
- Fallback partial path ke node `bestKey` terdekat saat tujuan tidak terjangkau.

### `SmartNav.luau`
- `MAX_CONCURRENT_PATH_COMPUTES = 4`.
- Recompute cooldown: `Chase = 0.55..0.85s`, `Patrol/Return = 1.35..1.65s` (jika `goalShifted >= 7.0` atau waypoint habis).
- Off-grid target fallback: mencoba 4 offset `±7.5` stud X/Z jika target berdiri di atap/mobil/tebing.
- `simplifyWaypoints`: string-pulling hingga lompatan `+3` waypoint selama `isSegmentWalkable`.
- `computePackFlankGoal`: menyebar monster yang mengejar player sama secara lateral (`5.5..11.0` stud) hingga jarak `<= 11.5` stud.
- `computeContextSteerDir`: probe setiap `0.12s`, fastpath jika `directDanger < 0.35`, detour sudut `28°, 56°, 85°, 115°` dengan `DetourBias` konsisten (tidak spin 180°).
- `updateStuckMonitor`: cek perpindahan setiap `1.10s`; jika `< 1.0` stud saat `wantsToMove`, balik `DetourBias`, paksa recompute path, dan di `Patrol` hapus waypoint pada `StuckCount >= 2`.
- `probeHorizontalObstacle`: dual-height cast di `lowY = groundY + 1.35` dan `chestY = groundY + max(2.2, HipHeight * 0.72)` (+ shoulder kiri/kanan bila `checkSides = true`).

---

## 8. Cheat-Sheet Tweak Cepat

| Tujuan Tweak | File & Parameter |
|---|---|
| Ubah HP, speed, aggro, leash, damage, windup, cooldown, scale spesies | `src/shared/survival/MonsterConfig.luau` (`MonsterConfig.Species.<Id>`) |
| Ubah posisi pivot kaki/torso/kepala/ekor atau `HipHeight` | `src/server/survival/MonsterRigBuilder/JointSpecs.luau` **DAN** sinkronkan ke `src/shared/survival/ProceduralMonsterAnim/AnatomyAndCurves.luau` (`ANATOMY_SPECS` + `SoleHeight`) |
| Tambah entry `NocturnalAlphaHound` terpisah dari `StalkerHound` | `src/server/survival/MonsterRigBuilder/JointSpecs.luau` (`JOINT_SPECS.NocturnalAlphaHound`) |
| Ubah kaku/lemes joint monster di `ActiveWalk`, `Stumble`, `FullRagdoll` | `src/server/survival/MonsterRigBuilder/init.luau` (`SetPhysicsMode`) dan `JointSpecs.tuneAnimConstraint` |
| Ubah batas rotasi/ayunan `BallSocketConstraint` | `src/server/survival/MonsterRigBuilder/init.luau` (`createAjuJoint` / `buildLegChain`) |
| Ubah rasio blend `Idle<->Walk<->Run` atau `TurnL/TurnR` | `src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau` (`Step`) |
| Tambah mapping `ActionPose` (`WindupVolcanicSlam`, `FurnaceVentEruption`, `MoltenSlagCharge`, `KneelCollapse`) ke clip Blender | `src/server/survival/MonsterRigBuilder/MonsterAlsAnimator.luau` (`Step`) |
| Ubah kaki nempel tanah / berat `IKControl` saat ALS aktif | `src/client/survival/MonsterAnimClient.luau` (`stepBipedFootPin`, `stepNativeFootIKBlending`) |
| Ubah bobot langkah, stride length, duty cycle, atau kurva fallback quadruped | `src/shared/survival/ProceduralMonsterAnim/AnatomyAndCurves.luau` |
| Rebake / ubah pose clip animasi Blender quadruped | `docs/monster-animations/build_monster_als_anims.py` + `tools/roblox-asset-uploader/batch_upload_monster_anims.py` |
| Ubah jarak dengar, FOV, memory lost target, radius pack alert | `src/server/survival/MonsterAiService/SlotStep.luau` (`computeHearingRange`, `findNearestTarget`, `MEMORY_HOLD_SEC`, `PACK_ALERT_RADIUS`) |
| Ubah prioritas serangan / cooldown special / enrage threshold | `src/server/survival/MonsterAiService/SlotStep.luau` (`stepSlot`) |
| Ubah ukuran grid, max expansions, atau detour steering A* | `src/server/survival/MonsterAiService/AStarPathfinder.luau` & `SmartNav.luau` |
| Ubah durasi stagger/collapse atau penalti broken shoulder/tendon | `src/shared/survival/MonsterConfig.luau` + `src/server/survival/MonsterComponentService/init.luau` |
| Ubah jarak LOD/sleep, debu kaki, volume step, atau camera tremor di client | `src/client/survival/MonsterAnimClient.luau` (`BEHEMOTH_TREMOR_RADIUS`, `FOOTSTEP_AUDIO_MAX_DIST`, `DUST_MAX_DIST`) + `PerformanceTierClient` |
