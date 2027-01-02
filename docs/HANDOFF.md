# Session Handoff - Beyond the Wall (`Test-map`)

Last Updated: 2026-12-08 (Milestone 2 COMPLETE: Batch 2A + 2B + 2C South Jakarta City, Bridges, High-Rises, Ruko, Kampung, SmugglerCamp, Foliage & Ring 3 Ruins = `1,072` 1K PBR Structures)

Use this document alongside `AGENTS.md`, `ASSET_PRODUCTION_LIST.md`, `plan.md`, and `log.md` to resume work with 100% continuity across PC and Laptop.

---

## 0. Resume Here (2027-01-02, PC to Laptop)

The sections below are from 2026-12-08. For the current state read the top entry in `log.md` and the two top entries in `plan.md`.

1. Run `git pull`, then `aftman install` (Rojo 7.8.1) and `rojo serve`, and connect the Rojo plugin in Studio.
2. `.mcp.json` is not in git. Each machine needs its own copy with its own paths.
3. Two tasks are paused midway, both with a list of open steps in `plan.md`:
   - **Focus scan and pathfinding**: start with a compile check and a Play test of `src/client/survival/MonsterFocusClient/`. That code never ran.
   - **UI/UX overhaul**: start with the phone overlap test. The last layout edit never ran.
4. Do not continue the same two tasks on the PC at the same time.

---

## 1. Current State Snapshot (What Is Already Built & Verified)

1. **Core Gameplay & Survival Systems (Live & Verified via Rojo Build + Studio MCP)**:
   - R15 AJU `AnimationConstraint` Active Ragdoll (`ActiveWalk`, `Stumble`, `Limp`, `Crawl`, `FullRagdoll`, floor wakeup recovery, Euphoria wall brace, catch-fall, gaze look-at, 15-limb trauma, bleeding, dismemberment, revive/rob/reattach, 8 multi-hit Finishers).
   - For Honor 3-Direction Core Duel + Free-Flow Melee + Bandit Duelists + ProSoundEffects layered audio.
   - **Phase 2 + 2B + 2C Monster HZD System**: `StalkerHound` (Ring 1) & `ArmoredBehemoth` (Ring 2) destructible components (`ArmorPlate`, `WeakpointCore`, `AcidSac`, `LegTendon`), Focus Scan `[C]`, Full Hybrid 3D Telegraphs with strict Frame-0 aim lock, and **2-Stage Quick Dodge Combo** (`LeftShift` / `LeftControl` / `Double-Tap WASD`, Stage 1 Sidestep -> Stage 2 Long Evasive Roll + Perfect Dodge Tactical Magazine Top-Up & `-25%` melee counter cooldown).
2. **P0 & P1 3D Model Suite COMPLETE (Weapons, Medical Gear, Frontier Landmarks, Mutated Gore-Beast Monsters)**:
   - **Weapons (`src/shared/WeaponAssets.luau` + `CloudModelLoader.luau`)**: `ScrapCleaverBlade` (`96378223391388`, Albedo `108430737952415`), `BlockPistol` (`102111606933806`), `BlockShotgun` (`131789510234403`), `BlockSMG` (`110322293730882`) + `Firearms_Albedo` (`120359531447735`).
   - **Medical & Frontier Landmarks**: `Bandage` (`95335218109194`), `Splint` (`88011880158375`), `FieldMedkit` (`85821825489912`) + `MedicalGear_Albedo` (`136248696820563`), `IronWallGate` (`103633704192120`), `WatchtowerPost_Gate` (`107662259127131`) + `FrontierFort_Albedo` (`79381155418985`), and Carve drops `StalkerSinew_T1` (`107418664842706`) & `BehemothCoreShard_T2` (`134511696423323`).
   - **Mutated Gore-Beast + Scrap Armor 17-Part `Humanoid` AJU Monsters (`MonsterRigBuilder.luau`, `ProceduralMonsterAnim.luau`, `MonsterAnimClient.luau`)**:
     - `StalkerHound` (`105886955507379`, 23-part `.glb`) & `ArmoredBehemoth` (`92752394775627`, 25-part `.glb`) + `MutantBeast_Albedo` (`117833811005632`).
     - Real `Humanoid` (`FallingDown` disabled, `PlatformStand = true`) + unanchored `HumanoidRootPart` (`AlignPosition.RigidityEnabled = true` + `MonsterMoveSpeed` attribute sync) + 16 `AnimationConstraint`/`BallSocketConstraint` joints (`0 Motor6D`), physical `Stumble`, crippled severed-tendon rear-leg drag, `FullRagdoll` collapse & corpse carve, plus **True Keyframed Quadruped Gaits** (4-Beat Lateral Walk, Hound 8-Keyframe Rotary Gallop, Behemoth 12-Keyframe Bear/Bison Heavy Gallop) verified live via Studio MCP.
3. **Blender 5.2 R15 Animation Suite - Batch 1, Batch 2, Batch 3A, Batch 3B P1/P2 & Batch 4 ALS v4 Locomotion COMPLETE (83 clips in the main manifest, plus 8 separately registered crouch/prone clips)**:
   - Pilot + Batch 1 (`34` clips / `64` tracks, all 22 attack/finisher clips overhauled with true radioulnar pronation/supination & 60fps whip-snap) + Batch 2 (`11` clips / `16` tracks: 4 Stage 2 `DodgeRoll_*` + 7 remaining `Finisher_*`).
   - **Batch 3A: Firearms R15 (`10` clips / `10` tracks, Real-R15 Dual-Arm 6-DOF IK Verified Live in Studio)**: `Pistol_IdleAim` (`85009920834736`), `Pistol_FireRecoil` (`75390852757921`), `Pistol_Reload` (`124044316931734`), `Shotgun_IdleAim` (`73822841151016`), `Shotgun_FirePump` (`129238667459849`), `Shotgun_Reload` (`94468999239165`), `SMG_IdleAim` (`74706665799609`), `SMG_FireRecoil` (`89074011887855`), `SMG_Reload` (`121307428806652`), and `Gun_EquipDraw` (`129658452401003`) verified `10/10 PASS` (`0.000` stud Dual-Arm 6-DOF IK error across `BlockPistol`, `BlockSMG`, and `BlockShotgun` in live Studio playtest) + Hybrid 360-Deg Aim + 2-Beat Shotgun Pump IK + Full 3D Reloads + Phase-Synced SFX hooks + Physical Falling `DroppedMagazine` Debris + delayed `PumpBack` shotgun hull ejection.
   - **Batch 3B P1: Survival, Medical, Downed & Monster Hunting R15 (`7` clips / `7` tracks, Verified Live in Studio)**: `Hunt_FocusScanPulse` (`115166249367047`, selective `Head`+`LeftArm` visor tap while right-hand weapon stays steady), `Hunt_PickUpDrop` (`132270859285745`, selective torso/head+`LeftArm` scoop), `Hunt_CarveMonster` (`73090279745973`, grounded crouch + temporary `ScrapCleaverBlade` prop when holding a gun), `Med_ApplyBandage` (`84252858023523`), `Med_ApplySplint` (`70736368865966`), `Med_UseMedkit` (`107130582158503`) with tactical slow-walk/crouch (`0.58x`/`0.22x`), hidden weapon + exact-hand 3D medical prop, and instant Frame-0 Quick Dodge cancel, plus `Downed_ReviveKneel` (`101468171826921`).
   - **Batch 3B P2 Polish: Robbery, Drag-by-Collar Carry, Limb Reattach, HandSwap & Shield Break (`8` clips / `12` tracks, Verified Live in Studio `Animator`)**: `Downed_RobSearch` (`113467021468622`, low crouch pat-down + lookout + Dodge-cancel), `Carry_PickUp` (`R: 80528098601414`, `L: 117182650153780`) & `Carry_WalkLoop` (`R: 101543869322061`, `L: 126661165190944`, Drag-by-Collar Hybrid + speed-scaled stride + `DragCarryTuner` soft-physics arm), `Limb_ReattachSelf` (`R: 77828794390421`, `L: 111486700080130`) & `Limb_ReattachAlly` (`112147781648063`, contextual Self/Ally + Crawl safety), `Melee_HandSwap_RtoL` (`98631694937325`) & `Melee_HandSwap_LtoR` (`140323831953107`, selective upper-body `0.18s` weld handoff), and `Duel_ShieldBreakStumble` (`R: 81563482708476`, `L: 95660634720127`, `2.02s` guard shatter + exhausted double-breath heave over Euphoria `Stumble` catch-step legs).
   - **Batch 4: Full Hybrid ALS v4 Locomotion (`13` clips / `13` tracks, Player + Humanoid NPCs)**: `ALS_Idle` (`109188277848034`), `ALS_Walk_Fwd` (`80322231097347`), `ALS_Run_Fwd` (`132551330645700`), `ALS_Run_Bwd` (`129683510353145`), `ALS_Strafe_L` (`139927769500497`), `ALS_Strafe_R` (`79231142874548`), `ALS_Sprint_Fwd` (`91144517589584`), `ALS_TurnInPlace_L90` (`95720911232344`), `ALS_TurnInPlace_R90` (`119324248017188`), `ALS_StopPlant` (`94064742530939`), `ALS_JumpStart` (`102606681720279`), `ALS_FallLoop` (`103603217898076`), and `ALS_Land` (`123714485152372`). Driven via Treatment A (`Animate` permanently disabled), 3-Gait (`Walk 8.5` / `Jog 16.0` / `Sprint 22.0` + authoritative `11/s` server Stamina drain to `2.0` floor), Dual-Mode Rotation (`Velocity-Direction` vs `Looking-Direction` 4-Way Blendspace + `+-36 deg` Hip Orientation Warping + `+-68 deg` Idle Aim-Offset -> `TurnInPlace`), PC Smart `LeftShift` (`< 0.18s` Dodge / `>= 0.18s` Sprint) + `[Z]` Walk toggle, Mobile PUBG 3-Zone Drag-Up Thumbstick Sprint + Unarmed `DODGE` button, and Healthy Terrain Foot Locking & Slope Pelvis IK (`StepHealthyTerrainIK`).
   - **Crouch/Prone (`8` clips, registered separately)**: `ALS_Crouch_Idle`, `ALS_Crouch_Walk_F/B/L/R`, `ALS_Prone_Idle`, `ALS_Prone_Crawl_F/B` have IDs in `assets/blender/R15CombatRig/crouch_prone_ids.json` and keys in `WeaponAnimations.luau`. These IDs are not yet present in `manifest_animations.json`; reconcile the registry before the next upload batch.
   - The previous `122` Open Cloud track count does not match the current manifest. See [ANIMS_ASSET_LIST.md](../ANIMS_ASSET_LIST.md) for the reconciled clip inventory and remaining three P2 clips.
4. **Main Map Milestone 1 (`Paket 1A + 1B`) + Terrain Geology V2 Overhaul: `1:1` South Jakarta, Deep Sunken Ciliwung Gorge (`0%` Water Blob) & Towering `+337`-Stud `Ring 3` Breached Stratovolcano COMPLETE**:
   - **Real-World DEM/OSM + Gaea Build Swarm `2.3.1.0` Geology V2 Pipeline (`tools/terrain-pipeline/`)**: Extracted real-world elevation (AWS Terrarium z15) & OpenStreetMap road/river vectors (`TB Simatupang - Jembatan Ciliwung Tanjung Barat - Lekukan Sungai Condet`, `Lat -6.3084..-6.2876, Lon 106.8391..106.8599`, `8,192 x 8,192` studs = `2048 x 2048` voxels, `-80 .. +380` stud 11-bit height encoding), processed hydraulic `Erosion2` + `Slope` headlessly via `Gaea.Swarm.exe`, diverted the northern Ciliwung river naturally around the **Eastern Foothill Gorge** (`X ~ +1440..+1944`), incised the continuous South-to-North **Deep Tropical Ciliwung Gorge** (`WaterLevelStuds = -24.0` / `WATER_VY = -7`, riverbed `-45.3..-38.0` studs, canyon walls `+16..+72` studs, `62,691` water voxels, `0` highway dams, `0` dropped voxel columns, `0` exposed water-blob edges), sculpted the **Towering Breached Stratovolcano** at `(-220.0, -2620.0)` (`+337.1` stud jagged basalt summit, dry molten `CrackedLava` caldera floor `-17.8` studs with `0` water cells, and `P99 = 8.41 deg < 16 deg` drivable South Breach trail up to `Ring3CraterRim` `(-220.0, +154.0, -1920.0)`), relaxed arterial roads to `P99 = 11.98 deg` (`< 16 deg` Tactical Truck spec), baked `18,563,284` Watertight 3D-SDF Thin-Shell Smooth Voxel cells (`0` vertical cliff holes, `StreamingMinRadius = 896`, `StreamingTargetRadius = 2560`, saved to `Vir's Lab pt2` v265), and generated `src/shared/survival/JakartaTerrainData.luau`.
   - **11 New Blender 5.2 3D Assets & Open Cloud IDs (`assets/blender/JakartaWorld/build_jakarta_m1_assets.py`, `src/shared/WeaponAssets.luau`)**: `JakartaRock_AlbedoDecal` (`115407646829500`), `CiliwungCliffWall` (`108712069915199`), `TropicalRockOutcrop` (`118715919295252`), `CraterBasaltSpire` (`115528740980118`), `IronWall_Segment` (`92371916775105`), `IronWall_CornerBastion` (`128346755122572`), `ShelterMedicalStation` (`128261255822867`, interactive `[E]` full medical restock), `PerkBench` (`95997060551902`, interactive `[E]` Mastery & Perks station), `ConvoyDropOffBoard` (`100940582989302`, 5 fast-deploy POI stations with `RequestStreamAroundAsync`), plus `DummyHeadSack` (`86258260030137`) & `DummyTorsoPad` (`97937615008656`) + 13 `*_DummyBand` limb pieces on `Duel Test Dummy` (`0 Motor6D`).
5. **Full-Project `1024x1024` 4-Map PBR Overhaul COMPLETE (`tools/pbr-pipeline/`, `src/shared/PbrSurfaceAppearances.model.json`, `CloudModelLoader.luau`)**:
   - Upgraded all **43** 3D assets across all **11** texture families (`ScrapCleaverBlade`, `Firearms`, `MutantBeast`, `MonsterCarveDrops`, `MedicalGear`, `FrontierFort`, `JakartaRock`, `JakartaHighrise`, `JakartaInfrastructure`, `JakartaKampungRuko`, `JakartaFoliageAndCamp` = **44** `1024x1024` maps uploaded via Open Cloud) to native Rojo-synced **4-Map `SurfaceAppearance` PBR (`ColorMap` + `NormalMap` + `MetalnessMap` + `RoughnessMap`)** with `Reflectance = 0`, cached-template glTF texture pre-sanitization, authentic physical collision materials, and calibrated `Lighting` IBL.
6. **Main Map Milestone 2 (`Batch 2A + Batch 2B + Batch 2C` - `1,072` Real OSM & Environmental Structures Across `8,192 x 8,192` Studs) COMPLETE**:
   - **Batch 2A (Bridges, High-Rises & Arterial Cover)**: `CiliwungHighwayBridge` (`122141442001605` x4 twin dual-carriageway spans + graded asphalt approach embankments), `CondetSuspensionFootbridge` (`99754656289019` x1 connecting to `SmugglerCamp`), `SimatupangGlassTower` (`71349412867628` x30 with `>= 14.2`-stud 360-deg walk-under pillared lobbies), `SimatupangMidOffice` (`129753706119644` x48), `JakartaHighwaySignGantry` (`99001475531636` x12), `WreckedTacticalPickup` (`131931789775869` x38), `WreckedJakartaMinibus` (`110397508869869` x34), and `JakartaJerseyBarrier` (`90786929393289` x72).
   - **Batch 2B (Pasar Minggu Ruko, Pejaten/Condet Kampung & Gang Portals)**: `RukoRollingDoor_Enterable` (`116043711431226` x66 street-facing `-Z` enterable 2-story CQB shophouses with `13.9`-stud ceiling headroom + rear escape doorway), `RukoRowBlock_Closed` (`108749544253324` x94 merged 3-facade varied-height ruko blocks), `KampungHouse_Breached` (`102815002260223` x76 enterable 2-story half-loft `loteng` 4-way breached CQB houses inside `Ring 2` with `13.3`-stud ceiling headroom), `KampungClusterBlock` (`137176915368797` x212 merged 3-house residential blocks), and `JakartaKampungPortal` (`86197696123278` x54 black-yellow RT/RW gang portals at major-to-minor entrances & 3+/4-way junctions), backed by `JakartaKampungRuko` 1K PBR (`116725133509966` / `85654620154760` / `115248535980990` / `127834334724229`).
   - **Batch 2C (`SmugglerCamp` Outlaw Set, Overgrown Tropical Foliage & `Ring 3` Scorched Volcanic Ruins)**: `SmugglerTarpCanopy` (`89417245359070` x3 open 4-sided shelters), `OutlawBountyBoard` (`140359348929290` x1 Wanted Bounty landmark), `ContrabandCrateStack` (`115196139430128` x7 across `SmugglerCamp` & bridgeheads), `BurningOilDrum` (`97815382350296` x5 + warm orange `PointLight`), `TropicalBanyanTree` (`134326269089309` x132 lower-trunk-only collision), `TropicalUnderbrushCluster` (`95775244765429` x164 `CanCollide = false`), and `Ring3ScorchedShell` (`122913512236565` x19 volcanic charred building skeletons flanking the South Breach climb `Z = -1000 .. -1840`), backed by `JakartaFoliageAndCamp` 1K PBR (`103508854604422` / `97278247929050` / `76636559617729` / `140652574989248`).

7. **Private Armory Terminal `[M]` (implemented, host build pending)**: The real avatar remains in-world. The local camera switches to an opaque client-only Armory room and a pose-synced avatar clone; nearby observers see the server-played `Hunt_FocusScanPulse` held at its final pose with a client-created SHD scan HUD. World transparency and suppression mechanics have been removed. Static checks pass; Rojo is blocked by sandbox access to Aftman auth, and Studio `F5` playtest remains unverified.

---

## 2. Immediate Next Steps (In Exact Order)

1. **Main Map Milestone 3 (`Paket 1E` - R15 NPC Armor/Outfit Kits & Optional `Ring 3` Apex Arena Ruins)**:
   - `BanditDuelist_Outfit` & `WatchtowerGuard_Outfit` (`WeldConstraint` per-limb AJU kits, `0 Motor6D`), plus optional `GroundZero_Ruins` props.
3. **Optional Remaining P2 Locomotion (`ASSET_PRODUCTION_LIST.md` Section 2.2.D)**:
   - `Injury_LimpWalk_L/R` & `Injury_CrawlLoop` (only if upgrading beyond dynamic terrain FootIK limp/crawl).

---

## 3. Animation Master Plan Summary (Locked via `/grill-me`)

| Batch | Scope | Unique Clips | Open Cloud Uploads | Status |
|---|---|---:|---:|---|
| Pilot | `Finisher_BladeDecap` (R/L), `DuelAttack_Right_1` (R/L) | 2 | 4 | **DONE (Whip-Snap v2 Approved)** |
| Batch 1 | 3 Duel Guards, 8 Duel Light/Chain, 3 Duel Heavy, 2 Ripostes, 3 Reactions, 4 Universal Dodges, 2 Free-Flow Locomotion, 7 Free-Flow Attacks | 32 | 60 | **DONE (Whip-Snap v2 Approved & Playtested)** |
| Batch 2 | 4 `DodgeRoll_{Forward,Back,Left,Right}` + 7 Finishers (`BladeImpale/TripleSlash/Guillotine/PommelCleave` R/L, `UnarmedDoubleStomp`, `UnarmedPuntKick`, `GunExec` R/L) | 11 | 16 | **DONE (Uploaded & Wired)** |
| Batch 3A | 10 Firearms (`Pistol/Shotgun/SMG` `IdleAim`, `FireRecoil`/`FirePump`, `Reload` + `Gun_EquipDraw`) | 10 | 10 | **DONE (Uploaded, Wired & Verified)** |
| Batch 3B P1 | 7 Core Survival/Medical/Downed/Hunt Clips (`FocusScan`, `PickUpDrop`, `CarveMonster`, `Bandage`, `Splint`, `Medkit`, `ReviveKneel`) | 7 | 7 | **DONE (Uploaded, Wired & Verified)** |
| Batch 3B P2 | 8 Optional Polish Clips (`Downed_RobSearch`, `Carry_PickUp` R/L, `Carry_WalkLoop` R/L, `Limb_ReattachSelf` R/L, `Limb_ReattachAlly`, `Melee_HandSwap_RtoL/LtoR`, `Duel_ShieldBreakStumble` R/L) | 8 | 12 | **DONE (Uploaded, Wired & Verified)** |
| Batch 4 ALS | 13 ALS v4 Locomotion Clips (`ALS_Idle`, `ALS_Walk_Fwd`, `ALS_Run_Fwd`, `ALS_Run_Bwd`, `ALS_Strafe_L/R`, `ALS_Sprint_Fwd`, `ALS_TurnInPlace_L90/R90`, `ALS_StopPlant`, `ALS_JumpStart`, `ALS_FallLoop`, `ALS_Land`) | 13 | 13 | **DONE (Uploaded, Wired & Verified)** |

---

## 4. Machine Setup Checklist (PC / Laptop)

1. **Tools Required**:
   - **Roblox Studio** (creator account `114232135`).
   - **Aftman + Rojo 7.8.1**: Run `aftman install` inside this project folder (reads `aftman.toml`).
   - **Blender 5.0+ / 5.2 LTS**: Needed for generating Batch 3 animations and P2/P3 3D models.
   - **Python 3.12+**: Needed for `tools/roblox-asset-uploader/batch_upload_anims.py` and `upload_asset.py`.
2. **Environment Variables (Set Manually in Windows User Environment - NEVER commit to Git)**:
   - `ROBLOX_API_KEY` = your Roblox Open Cloud API key (Assets write/read scope)
   - `ROBLOX_USER_ID` = `114232135`
3. **Resume Command in Antigravity**:
   - `Baca AGENTS.md, docs/HANDOFF.md, ASSET_PRODUCTION_LIST.md, plan.md, dan log.md, kita lanjutin progres terakhir.`
