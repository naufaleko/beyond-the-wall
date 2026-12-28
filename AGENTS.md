# Beyond the Wall (`Test-map`) - Project Agent Instructions

This file is automatically loaded by Antigravity for every session inside this workspace. Read `docs/HANDOFF.md`, `ASSET_PRODUCTION_LIST.md`, `plan.md`, and `log.md` when resuming active work.

## 1. Project Overview & Architecture
- **Game**: *Beyond the Wall* (Roblox R15 Active Ragdoll + Avatar Joint Upgrade `AnimationConstraint` + For Honor Core Duel + Free-Flow Melee + Survival/Medical/Dismemberment + Horizon Zero Dawn Destructible Monster Hunting).
- **Live Sync**: Rojo 7.7.1 (`aftman.toml`, `default.project.json`) serving `src/shared` -> `ReplicatedStorage.Shared`, `src/server` -> `ServerScriptService.Server`, `src/client` -> `StarterPlayer.StarterPlayerScripts.Client`.
- **Key Reference Docs**:
  - `docs/HANDOFF.md`: Latest session snapshot, Batch 1-3 Animation Master Plan, Open Cloud asset registry, and immediate next tasks.
  - `ASSET_PRODUCTION_LIST.md`: Master production backlog for all 3D models (weapons, HZD monsters + destructible parts, medical items, environment) and remaining animations.
  - `plan.md` & `log.md`: Active multi-agent plans, file claims, change history, and verification logs.

## 2. Non-Negotiable Engineering Guardrails (Luau / Roblox AJU)
1. **Strict Luau**: Every `.luau` file MUST start with `--!strict` on line 1.
2. **Avatar Joint Upgrade (AJU) Only**:
   - **ZERO `Motor6D`** usage anywhere in code. Characters use native `AnimationConstraint` + `BallSocketConstraint` + `IKControl`.
   - **ZERO `.C0` / `.C1`** property edits. Procedural offsets write to `AnimationConstraint.Transform` inside `RunService.PreSimulation`.
   - **ZERO `MaxTorque = 0`** on `Root` (and avoid `0` on active joints; use non-zero damped values).
   - **ZERO `HumanoidRootPart.Anchored = true`** for living characters/wakeup/treatment (keep unanchored with velocity damping or `AlignPosition`/`AlignOrientation`).
   - Use `part.Mass` (not `AssemblyMass`) for local limb/component impulses and monster drops.
3. **Improved `AnimationConstraint` Beta Physics Rules**:
   - When `BetaSupport` (`AngularStrength`, `AngularDamping`, `LinearStrength`, `LinearDamping`) is true in Studio, those properties use Roblox's **normalized soft-constraint scale**:
     - `AngularStrength` / `LinearStrength` = `f / 60` (`1.0` = 60 Hz stiff tracking).
     - `AngularDamping` / `LinearDamping` = dimensionless damping ratio (`1.0` = critical damping, `> 1.0` = overdamped/sluggish). Never set `50..500` on active Beta combat joints!
   - Keep healthy `ActiveWalk` combat uniformly `IsKinematic = true` across `Root -> Core -> UpperLimbs -> LowerLimbs` (`RagdollConfig.CombatActivePhysics.Enabled = false`) to prevent mixed-chain AJU interpolation stalls; `Stumble`, `FullRagdoll`, wounded-arm limp, and bullet knockback run full physics simulation.
   - Whenever Blender `Animator` tracks own the rig, `_stepActiveWalkMotion` must return early without touching `Root`/`Waist`/`Neck` `Transform`, and non-`IsLocalOwner` controllers (`Observer`) must never stop or double-play replicated Layer 1 tracks.
   - Always exclude `Enum.AnimationPriority.Core` (`Value = 1000`) when checking `Priority.Value >= Enum.AnimationPriority.Action.Value`.
4. **Copy & Code Hygiene**:
   - **ZERO em dashes** in UI text, prose, or docs.
   - Comments explain *WHY* (1-2 lines max, clean English).
   - Never print, echo, log, commit, or transmit `ROBLOX_API_KEY` or any credentials.

## 3. Blender 5.2 -> Open Cloud -> Rojo Asset Pipeline
- **R15 Combat Rig**: `assets/blender/R15CombatRig/build_r15_pilot_anims.py` & `build_r15_batch1_melee.py` use a 15-bone R15 armature oriented along `+Z` with `roll = 0`, giving exact 1:1 local axis identity with Roblox `Pose.CFrame` (`KeyframeSequence` `.rbxmx`). Always render and visually inspect EEVEE contact sheets before uploading!
- **Open Cloud Batch Uploader**: `tools/roblox-asset-uploader/batch_upload_anims.py` & `upload_asset.py` read `ROBLOX_API_KEY` and `ROBLOX_USER_ID` from OS environment variables, persist approved IDs in `assets/blender/R15CombatRig/manifest_animations.json` (resumable, skips existing IDs), and auto-generate `src/shared/WeaponAnimations.luau`.
- **3D Weapons (`.glb` + Standalone Albedo Decal)**:
  - Open Cloud `.glb` `SurfaceAppearance` `TexturePack` can stall/502 in Studio. Proven reliable pattern: upload a `512x512` RGB `.glb` (`CleaverMesh`) + standalone Albedo `Decal` via Open Cloud, strip flaky `SurfaceAppearance` at runtime, and assign `decal.Texture` to `MeshPart.TextureID` (never read Plugin-restricted `SurfaceAppearance.ColorMap` at runtime).
  - Compensate Open Cloud glTF Z-mirror with `CFrame.Angles(0, math.pi, 0)` around grip center when attaching weapons (`MeleeService.luau`).

## 4. Verification & Multi-Agent Workflow
1. Before editing code: re-read `plan.md` & `log.md`, add `[IN PROGRESS]` plan entry, claim files in `log.md`, and re-read target files from disk.
2. After edits: run `rojo sourcemap default.project.json -o sourcemap.json`, `rojo build default.project.json -o Test-map.rbxl`, and static guardrail checks (`--!strict`, `0 Motor6D`, `0 .C0/.C1`, `0 MaxTorque = 0`, `0 HumanoidRootPart.Anchored = true`, `0` em dash, balanced `()`/`{}`).
3. Release claims in `log.md`, mark `plan.md` `[DONE]`, and report honestly what was verified on host vs what requires live Roblox Studio `F5` playtest.
