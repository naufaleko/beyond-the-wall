# Stumble Ragdoll Context Bundle (Beyond the Wall / `Test-map`)

Dokumen konteks mandiri (self-contained) untuk agent lain yang akan me-tweak rasa fisika, gerakan oleng, kestabilan, dan transisi jatuh/bangun dari mode `Stumble` pada sistem Active Ragdoll (Roblox R15 Avatar Joint Upgrade / `AnimationConstraint`).

---

## 1. Guardrails Wajib (`AGENTS.md`)

Saat mengubah kode apa pun di repo ini, WAJIB patuhi aturan berikut:

1. **Strict Luau**: baris 1 setiap file `.luau` wajib `--!strict`.
2. **AJU Only**:
   - **ZERO `Motor6D`** di seluruh kode. Karakter memakai `AnimationConstraint` + `BallSocketConstraint` + `IKControl`.
   - **ZERO `.C0` / `.C1`**. Offset prosedural menulis ke `AnimationConstraint.Transform` di `RunService.PreSimulation`.
   - **ZERO `MaxTorque = 0`** pada `Root` (guardrail di `_writeConstraintTuning` memaksa `Root >= 1000` torque dan `>= 50000` force).
   - **ZERO `HumanoidRootPart.Anchored = true`** untuk karakter hidup.
   - Pakai `part.Mass` (bukan `AssemblyMass`) untuk impuls limb lokal.
3. **Improved `AnimationConstraint` Beta Gotcha (PENTING UNTUK TWEAK `Stumble`!)**:
   - Ketika properti Beta (`AngularStrength`, `AngularDamping`, `LinearStrength`, `LinearDamping`) aktif di Studio, Roblox memakai **normalized soft-constraint scale**:
     - `AngularStrength` / `LinearStrength` = `f / 60` (`1.0` = 60 Hz stiff tracking).
     - `AngularDamping` / `LinearDamping` = dimensionless damping ratio `zeta` (`1.0` = critical damping, `> 1.0` = overdamped/sluggish).
   - **Temuan saat ini**: Nilai di `RagdollConfig.Presets.Stumble` masih memakai angka **legacy PD** (`Core: 1080/135`, `UpperLimbs: 140/20`, `LowerLimbs: 1850/210`). Cek dulu apakah Beta properties aktif di Studio target (`self.BetaSupport`), karena jika aktif, nilai `> 1.0` membuat joint sangat overdamped/kaku atau lambat merespons.
4. **Copy Hygiene**: zero em dash di teks UI/komentar/dokumen. Komentar singkat (1-2 baris), menjelaskan *why*, bukan *what*.
5. **Verifikasi Wajib Setelah Edit**:
   - `rojo sourcemap default.project.json -o sourcemap.json`
   - `rojo build default.project.json -o Test-map.rbxl`
   - Static guardrail check (`--!strict`, 0 `Motor6D`, 0 `.C0/.C1`, 0 `MaxTorque = 0`, 0 `HumanoidRootPart.Anchored = true`, 0 em dash, balanced `()`/`{}`).
   - Catat secara jujur bahwa live Roblox Studio `F5` playtest perlu dicek manual.

---

## 2. Peta File Terkait `Stumble`

| File | Fungsi |
|---|---|
| `src/shared/RagdollConfig.luau` | Tuning utama: `Presets.Stumble`, `StumbleMotion`, `SlopePhysics`, `OverLean`, `ActiveBalance`, `SoftLimit`, `SoftRootSway*`, `PhysicalWeights` |
| `src/shared/ActiveRagdollController/InjuryAndStumble.luau` | `_stepDrunkStumbleMotion(dt)` (L1012-L1367): sway oleng, spring-damper torso, FootIK coupling, head lag, balance arms, bypass `Duel_ShieldBreakStumble` |
| `src/shared/ActiveRagdollController/RigAndJoints.luau` | `_resolveJointParams` (L310-L378) & `_writeConstraintTuning` (L391-L450): skala strength kaki berdasarkan HP, lock lengan senjata + `Neck`, proteksi `Root`, soft limit ramp |
| `src/shared/ActiveRagdollController/LocomotionAndBalance.luau` | `_applySlopeGravityAndLean` (L544-L571) & `_stepEuphoriaCatchAndDrift` (L573-L717): dorongan miring (lateral drift), braking overshoot, idle stagger stepping |
| `src/shared/ActiveRagdollController/RecoveryAndSim.luau` | `_applyImmediatePreset` (L79-L189), `_stepRecovery` jalur `Stumble -> ActiveWalk` (L234-L280), `_triggerBalanceCollapse` (L937-L959), `_evaluateOverLean` (L961-L1199), `_stepAutoFallRecovery` (L1203-L1250), `_stepPreSimulation` (L1252-L1430) |
| `src/shared/ActiveRagdollController/init.luau` | `SetMode` transisi masuk/keluar `Stumble` (L435-L565), `RenderStep`/`Heartbeat` untuk `hum:Move(self.CatchStepDir, false)` (L985-L1024), hard-landing collapse (L1028-L1089) |
| `src/shared/ActiveRagdollController/Helpers.luau` | `sampleOrganicWave` (L299-L304): 2-octave Perlin noise untuk goyangan organik |
| `src/shared/HitReactionController/init.luau` | `ShouldShieldStandingStability` (L311-L327), `GetStumbleModifiers` (L329-L349), `CanAutoRecover` (L365-L370) |
| `src/shared/ProceduralFootIK/init.luau` | Konstanta stance/step IK kaki (`BASE_STANCE_HALF_WIDTH = 0.60`, `DANGER_STANCE_EXTRA_WIDTH = 0.24`, `STEP_TRIGGER_IDLE = 0.78`, `STEP_TRIGGER_MOVING = 0.80`, `STEP_LEAD_TIME = 0.19`, `MAX_STEP_LEAD = 1.15`, `OVERSTRETCH_EMERGENCY_DIST = 2.05`) |
| `src/shared/survival/DuelConfig.luau` | `ExhaustStumbleSec = 2.02`, `ExhaustKnockbackMassMult = 11.5`, `StumbleComboChainDelaySec = 0.06` |
| `src/shared/LimbConfig.luau` | `LowHpStumbleThresholdRatio = 0.32`, `CriticalCurlThresholdRatio = 0.25`, `InjuredThresholdRatio = 0.60` |

---

## 3. Alur Eksekusi Per Frame

```text
RunService.PreSimulation -> ActiveRagdollController:_stepPreSimulation(dt)
  1. _updateLocomotionTelemetry(dt) -> SmoothedLocalVel, SmoothedLocalAccel, SmoothedYawRate
  2. Jika InternalState == "Stumble":
     a. Owner menjalankan _evaluateOverLean(dt) -> jika gagal (angle / support failure), panggil _triggerBalanceCollapse() -> FullRagdoll
     b. Jika tidak collapse (dan bukan IsCrawling):
        _stepDrunkStumbleMotion(dt)
          - Sample tilt dari HumanoidRootPart (bukan UpperTorso, cegah self-feedback jitter)
          - Random directional weight shift tiap 0.72..1.15s (min geser 105 deg) + micro Perlin noise
          - _applySlopeGravityAndLean()
          - HitReaction:GetStumbleModifiers(hasLimp) (melembutkan sway/drift saat bleeding)
          - Overdamped 2nd-order spring-damper -> SpringRollPos, SpringPitchPos, PelvisBouncePos
          - _stepEuphoriaCatchAndDrift() -> ApplyImpulse drift lateral + set IsCatchStepping/CatchStepDir
          - Set WalkSpeed (dibatasi WalkScale, hurtSev limp, dan stumbleMods.SpeedScale)
          - Hitung Root transform -> ProceduralFootIK:Step() -> apply Left/Right Hip/Knee/Ankle
          - Foot plant event -> kick balik ke PelvisBounceVel, SpringRollVel, SpringPitchVel
          - Hitung Neck (horizon leveling + lag), Left/Right arm balance (flail / counterweight / guard)
          - Jika Duel_ShieldBreakStumble aktif: Core & UpperLimbs di-override ke ActiveWalk preset (firm) agar animasi Blender tampil bersih, sementara Root & kaki tetap physics Stumble
          - Jika memegang Tool: lengan senjata aktif & Neck dipaksa kinematic (ActiveWalk), Waist tetap bebas Stumble
  3. _updateSoftLimitTuning(dt) -> ramp torque/strength/damping mendekati batas BallSocketConstraint
  4. _stepCatchFallAndAirborne(dt), _stepWallBrace(dt), HitReaction:Step(dt)

Terpisah (agar tidak kalah oleh PlayerModule):
- LocalPlayer: RunService:BindToRenderStep(Character + 1) -> jika IsCatchStepping dan tidak steering, hum:Move(CatchStepDir, false)
- ServerNPC:   RunService.Heartbeat -> jika IsCatchStepping, hum:Move(CatchStepDir, false)
```

---

## 4. Trigger Masuk & Keluar `Stumble`

- **Masuk `Stumble`**:
  - `PistolService/init.luau` (L952-L980): NPC bertag `IsInjuryNPC` yang tertembak masuk `Stumble` selama `painDur = 1.15s` (`ATTR.PainStumbleUntil`), lalu kembali ke `ActiveWalk` jika tidak mati/downed/low HP (`<= 32%` vitality).
  - `DuelCombatService/ImpactResolver.luau` (L148-L190) & `DuelConfig.luau` (L55-L58): habis stamina memicu `ExhaustStumble` (`ExhaustStumbleSec = 2.02s`, `ATTR.DuelExhaustUntil`). Selama `ActiveRagdollMode == "Stumble"`, karakter tidak bisa block (`defenderStumbling`).
  - `LimbHealthService/init.luau` & `LimbConfig.luau` (L18): `LowHpStumbleThresholdRatio = 0.32` (HP/vitality <= 32% mempertahankan/memicu `Stumble`).
  - `MeleeService/init.luau` (L607, L631): mengecek `ActiveRagdollMode == "Stumble"`, `DuelExhaustUntil`, dan `PainStumbleUntil` untuk blokir aksi tertentu.
- **Collapse dari `Stumble` ke `FullRagdoll`**:
  - `_evaluateOverLean(dt)`:
    - Angle limit `Stumble`: `RagdollAngleDeg = 54.0` (tahan `GraceTime = 0.55s`) atau instant `InstantRagdollAngleDeg = 72.0`.
    - Support failure (CoM/Root vs garis antar kaki): aktif jika tilt `>= 18.0 deg`, `StumbleSupportRadius = 1.35`, `StumbleInstantSupportRadius = 1.85`, diskalakan kapasitas HP kaki (`MinLegSupportScale = 0.45`).
    - Dikecualikan saat `Duel_ShieldBreakStumble`, finisher, carry, revive/rob/reattach, dive-roll Stage 2, prone, dan `PostRecoveryGraceTimer > 0`.
  - High fall / hard landing (`ActiveRagdollController/init.luau` L1051-L1068): saat `Stumble` atau limp, pakai ambang lebih sensitif (`HardLandDropStumble = 10.0`, `HardLandSpeedStumble = 58.0`).
- **Keluar `Stumble` ke `ActiveWalk`**:
  - Di `SetMode("ActiveWalk")`: masuk state `"Recovering"` cepat (`IsRecoveringFromRagdoll = false`, durasi `0.30s`), menginterpolasi tuning joint ke `ActiveWalk` lalu `_applyImmediatePreset("ActiveWalk")` dengan `PostRecoveryGraceTimer = 0.65s`.
  - Saat `AutoFall` selesai di `_stepAutoFallRecovery`: jika `AutoFallReturnMode == "Stumble"` tapi karakter sudah sehat (bukan low HP, pain, exhaust, atau limp/broken/severed leg), otomatis dipromosikan ke `"ActiveWalk"`.

---

## 5. Kode Lengkap Terkait (Verbatim)

### 5.1 `src/shared/RagdollConfig.luau`

#### `Presets.Stumble` (L415-L457)
```luau
	Stumble = table.freeze({
		-- Root remains protected during locomotion so HRP and LowerTorso never decouple
		Root = table.freeze({
			IsKinematic = true,
			MaxTorque = 100000,
			MaxForce = 100000,
			AngularStrength = 6000,
			AngularDamping = 320,
			LinearStrength = 100000,
			LinearDamping = 2000,
		}),
		Core = table.freeze({
			IsKinematic = false,
			MaxTorque = 1550,
			MaxForce = 10000,
			AngularStrength = 1080,
			AngularDamping = 135,
			LinearStrength = 10000,
			LinearDamping = 400,
		}),
		UpperLimbs = table.freeze({
			IsKinematic = false,
			MaxTorque = 185,
			MaxForce = 6000,
			AngularStrength = 140,
			AngularDamping = 20,
			LinearStrength = 6000,
			LinearDamping = 240,
		}),
		LowerLimbs = table.freeze({
			IsKinematic = false,
			MaxTorque = 2800,
			MaxForce = 14000,
			AngularStrength = 1850,
			AngularDamping = 210,
			LinearStrength = 14000,
			LinearDamping = 500,
		}),
		HumanoidPhysicsState = false,
		-- Keep native limb collision flags during active Humanoid locomotion to avoid HipHeight floor fights
		EnableLimbCollisions = false,
		DisableRootPartCollision = false,
	}),
```

#### `PHYSICAL_PART_SPECS` (mempengaruhi Center of Mass & inersia stumble, L502-L520)
```luau
local PHYSICAL_PART_SPECS: { [string]: PartPhysicalSpec } = table.freeze({
	-- Keep HRP non-dominant so total AssemblyCenterOfMass sits in the anatomical upper chest and torso
	HumanoidRootPart = table.freeze({ Density = 0.40, Friction = 0.30, Elasticity = 0.10, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	LowerTorso = table.freeze({ Density = 1.35, Friction = 0.45, Elasticity = 0.10, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	UpperTorso = table.freeze({ Density = 1.45, Friction = 0.50, Elasticity = 0.08, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	Head = table.freeze({ Density = 1.15, Friction = 0.40, Elasticity = 0.10, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	LeftUpperArm = table.freeze({ Density = 0.75, Friction = 0.40, Elasticity = 0.10, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	LeftLowerArm = table.freeze({ Density = 0.60, Friction = 0.40, Elasticity = 0.10, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	LeftHand = table.freeze({ Density = 0.50, Friction = 0.55, Elasticity = 0.05, FrictionWeight = 1.2, ElasticityWeight = 1.0 }),
	RightUpperArm = table.freeze({ Density = 0.75, Friction = 0.40, Elasticity = 0.10, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	RightLowerArm = table.freeze({ Density = 0.60, Friction = 0.40, Elasticity = 0.10, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	RightHand = table.freeze({ Density = 0.50, Friction = 0.55, Elasticity = 0.05, FrictionWeight = 1.2, ElasticityWeight = 1.0 }),
	LeftUpperLeg = table.freeze({ Density = 1.05, Friction = 0.45, Elasticity = 0.08, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	LeftLowerLeg = table.freeze({ Density = 0.85, Friction = 0.50, Elasticity = 0.08, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	LeftFoot = table.freeze({ Density = 0.95, Friction = 0.85, Elasticity = 0.05, FrictionWeight = 2.0, ElasticityWeight = 1.5 }),
	RightUpperLeg = table.freeze({ Density = 1.05, Friction = 0.45, Elasticity = 0.08, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	RightLowerLeg = table.freeze({ Density = 0.85, Friction = 0.50, Elasticity = 0.08, FrictionWeight = 1.0, ElasticityWeight = 1.0 }),
	RightFoot = table.freeze({ Density = 0.95, Friction = 0.85, Elasticity = 0.05, FrictionWeight = 2.0, ElasticityWeight = 1.5 }),
})
```

#### `SoftRootSway*` & `SoftLimit` (L524-L542)
```luau
	SoftRootSwayEnabled = false,
	SoftRootSwayTuning = table.freeze({
		IsKinematic = false,
		MaxTorque = 2400,
		MaxForce = 100000,
		AngularStrength = 1600,
		AngularDamping = 160,
		LinearStrength = 100000,
		LinearDamping = 2000,
	}),
	SoftLimit = table.freeze({
		Enabled = true,
		StartZoneFraction = 0.14,
		StrengthMultiplier = 1.8,
		DampingMultiplier = 1.35,
		TorqueMultiplier = 1.25,
		SmoothingRate = 12.0,
	}),
```

#### `StumbleMotion`, `SlopePhysics`, `OverLean`, `ActiveBalance` (L581-L665)
```luau
	StumbleMotion = table.freeze({
		BaseWalkSpeed = 11.5,
		SpeedLurchAmplitude = 2.4,
		LateralDriftStrength = 8.5,
		-- Continuous ~1s random directional weight shifting avoids multi-second dead pauses while staying weighty
		SwaySpeedMultiplier = 0.85,
		WeightShiftSmoothRate = 6.0,
		WeightShiftIntervalMin = 0.72,
		WeightShiftIntervalMax = 1.15,
		IdleSwayIntensity = 0.90,
		PelvisRollRad = 0.14,
		PelvisDipStuds = 0.15,
		TorsoRollRad = 0.21,
		TorsoPitchRad = 0.15,
		HeadLagRollRad = 0.18,
		HeadLagPitchRad = 0.14,
		ArmFlailRad = 0.40,
		KneeCrouchRad = 0.20,
		InertialLagGain = 0.022,
	}),
	-- Downward raycast slope gravity & downhill lean so ramps physically pull and unbalance the character
	SlopePhysics = table.freeze({
		Enabled = true,
		MinSlopeAngleDeg = 10.0,
		SlopeStepThresholdDeg = 14.0,
		DownhillPullStrength = 38.0,
		SlopeLeanGain = 0.95,
	}),
	-- Healthy 100% legs keep ActiveWalk completely stable; standing falls require real foot-vs-root support failure or extreme topple
	OverLean = table.freeze({
		Enabled = true,
		RagdollAngleDeg = 54.0,
		InstantRagdollAngleDeg = 72.0,
		ActiveWalkRagdollAngleDeg = 58.0,
		ActiveWalkInstantAngleDeg = 76.0,
		GraceTime = 0.55,
		LimpRagdollAngleDeg = 52.0,
		LimpInstantRagdollAngleDeg = 70.0,
		LimpGraceTime = 0.52,
		SupportFailureEnabled = true,
		SupportMinTiltDeg = 18.0,
		StumbleSupportRadius = 1.35,
		StumbleInstantSupportRadius = 1.85,
		LimpSupportMinTiltDeg = 32.0,
		LimpSupportRadius = 1.35,
		LimpInstantSupportRadius = 1.85,
		CriticalSupportStrengthThreshold = 0.35,
		CriticalActiveWalkMinTiltDeg = 30.0,
		CriticalActiveWalkSupportRadius = 1.05,
		SupportGraceTime = 0.30,
		SupportVelocityLookahead = 0.11,
		MinLegSupportScale = 0.45,
		LandingGraceTime = 0.25,
		AutoRecoverEnabled = true,
		AutoRecoverDelay = 2.6,
	}),
	-- Critically damped biomechanical balance reactions (no torso self-feedback oscillation)
	ActiveBalance = table.freeze({
		Enabled = true,
		SmoothingRate = 6.5,
		HorizonLevelGain = 0.65,
		HipCounterShiftStuds = 0.16,
		BalanceCrouchDipStuds = 0.22,
		BalanceCrouchKneeRad = 0.26,
		StanceWidenRad = 0.12,
		BaseElbowBendRad = 0.40,
		DangerElbowBendRad = 0.72,
		WindmillSpeed = 2.4,
		WindmillAmplitudeRad = 0.32,
		BackwardSlipArmReachRad = 0.65,
		CaptureVelocityWeight = 0.16,
		CatchStepStartStuds = 1.45,
		CatchStepStopStuds = 0.65,
		CatchStepMinHold = 0.35,
		-- Euphoria-style XZ physical stepping parameters (idle stagger, braking overshoot, knockback)
		IdleStepLeanThresholdRad = 0.065,
		BalanceStepSpeed = 6.8,
		BalanceStepDurationMin = 0.34,
		BalanceStepDurationMax = 0.56,
		BalanceStepCooldownMin = 0.08,
		BalanceStepCooldownMax = 0.25,
		BrakingOvershootMinSpeed = 4.5,
		BrakingOvershootDuration = 0.45,
	}),
```

*(Catatan: `PelvisRollRad`, `WeightShiftSmoothRate`, `ArmFlailRad`, `WindmillSpeed`, `WindmillAmplitudeRad` masih ada di config tapi cek dulu apakah benar-benar dipakai di `_stepDrunkStumbleMotion` sebelum mengubahnya.)*

---

### 5.2 `src/shared/ActiveRagdollController/InjuryAndStumble.luau` (`_stepDrunkStumbleMotion`, L1012-L1367)

```luau
function ActiveRagdollController:_stepDrunkStumbleMotion(dt: number)
	local cfg = RagdollConfig.StumbleMotion
	local bal = RagdollConfig.ActiveBalance
	local slopeCfg = RagdollConfig.SlopePhysics
	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	local stepDt = math.min(dt, 0.033)
	self.MotionClock += dt * cfg.SwaySpeedMultiplier
	local t = self.MotionClock
	local seed = self.NoiseSeed

	-- Sample external tilt strictly from HumanoidRootPart (never UpperTorso) to avoid Waist self-feedback jitter
	local rootLocalUp = rootPart.CFrame:VectorToObjectSpace(Vector3.yAxis)
	local rawRootLeanFwd = math.atan2(rootLocalUp.Z, math.max(rootLocalUp.Y, 0.1))
	local rawRootLeanRight = math.atan2(-rootLocalUp.X, math.max(rootLocalUp.Y, 0.1))

	local smoothAlpha = 1.0 - math.exp(-bal.SmoothingRate * dt)
	self.SmoothedLeanForward += (rawRootLeanFwd - self.SmoothedLeanForward) * smoothAlpha
	self.SmoothedLeanRight += (rawRootLeanRight - self.SmoothedLeanRight) * smoothAlpha

	-- Continuous ~1s random directional weight shift guarantees constant drunken swaying without dead pauses
	self.WeightShiftTimer -= dt
	if self.WeightShiftTimer <= 0.0 then
		self.WeightShiftTimer = cfg.WeightShiftIntervalMin
			+ math.random() * (cfg.WeightShiftIntervalMax - cfg.WeightShiftIntervalMin)
		local turnSign = if math.random() < 0.5 then -1.0 else 1.0
		-- Shift at least 105 deg from previous lean so weight actively transfers across center each cycle
		local deltaAngle = math.rad(105.0 + math.random() * 70.0) * turnSign
		self.WeightShiftAngle = (self.WeightShiftAngle + deltaAngle) % (math.pi * 2.0)
		local shiftAmp = 0.72 + math.random() * 0.28
		self.WeightShiftTargetRoll = math.cos(self.WeightShiftAngle) * shiftAmp
		self.WeightShiftTargetPitch = math.sin(self.WeightShiftAngle) * shiftAmp
	end

	-- Layer subtle Perlin micro-sway onto the continuous directional target for organic unsteadiness
	local microRoll = sampleOrganicWave(t, seed + 3.1, 0.95, 2.05) * 0.24
	local microPitch = sampleOrganicWave(t, seed + 19.7, 0.85, 1.85) * 0.22
	local swayRoll = math.clamp(self.WeightShiftTargetRoll + microRoll, -1.15, 1.15)
	local swayPitch = math.clamp(self.WeightShiftTargetPitch + microPitch, -1.15, 1.15)
	local lurchWave = sampleOrganicWave(t, seed + 37.4, 0.72, 1.55)

	local localForward = -self.SmoothedLocalVel.Z
	local localRight = self.SmoothedLocalVel.X
	local planarSpeed = math.sqrt(localForward * localForward + localRight * localRight)
	local isMoving = planarSpeed > 1.2
	local isGrounded = self:_isCharacterGrounded()
	local playerSteering = self:_isIntentionalSteering(planarSpeed)
	local standupRamp = if self.PostRecoveryGraceTimer > 0.0
		then math.clamp(1.0 - (self.PostRecoveryGraceTimer / math.max(RagdollConfig.PostRecoveryGraceTime, 0.1)) * 0.80, 0.20, 1.0)
		else 1.0
	local intensity = (if isMoving then 1.0 else cfg.IdleSwayIntensity) * standupRamp

	local slopeAngleDeg, downhillDir, slopeLeanPitch, slopeLeanRoll =
		self:_applySlopeGravityAndLean(dt, isGrounded, 1.0)

	local hasLimp = self.EffectiveLimpSide ~= "None"
	local leftInj = self.EffectiveLeftInjury
	local rightInj = self.EffectiveRightInjury
	local bothInj = leftInj > 0.0 and rightInj > 0.0
	local hurtSide = if not hasLimp or bothInj then 0 else (if leftInj > rightInj then -1 else 1)
	local hurtSev = math.max(leftInj, rightInj)

	-- Inertial pitch/roll lag reacts smoothly to starts, stops, and turns
	local forwardAccel = -self.SmoothedLocalAccel.Z
	local strafeAccel = self.SmoothedLocalAccel.X
	local inertiaPitch = math.clamp(forwardAccel * cfg.InertialLagGain, -0.28, 0.28)
	local inertiaRoll = math.clamp(-strafeAccel * cfg.InertialLagGain - self.SmoothedYawRate * 0.12, -0.30, 0.30)

	-- Overdamped 2nd-order spring-damper integrates upper-body lean cleanly; calm thrashing when bleeding
	local stumbleMods = if self.HitReaction
		then self.HitReaction:GetStumbleModifiers(hasLimp)
		else { SwayScale = 1.0, DriftScale = 1.0, SpeedScale = 1.0, ExhaustDip = 0.0, AllowIdleStagger = true }
	local rawTargetRoll = (swayRoll * cfg.TorsoRollRad * intensity * stumbleMods.SwayScale) + inertiaRoll + slopeLeanRoll
	local rawTargetPitch = (swayPitch * cfg.TorsoPitchRad * intensity * stumbleMods.SwayScale) + inertiaPitch + slopeLeanPitch - 0.04
	if hurtSide ~= 0 then
		rawTargetRoll += -hurtSide * (0.14 * hurtSev)
	end
	if hasLimp then
		rawTargetPitch -= 0.12 * hurtSev
	end

	local rollAcc = (rawTargetRoll - self.SpringRollPos) * 20.0 - self.SpringRollVel * 9.8
	self.SpringRollVel = math.clamp(self.SpringRollVel + rollAcc * stepDt, -4.5, 4.5)
	self.SpringRollPos = math.clamp(self.SpringRollPos + self.SpringRollVel * stepDt, -0.78, 0.78)

	local pitchAcc = (rawTargetPitch - self.SpringPitchPos) * 20.0 - self.SpringPitchVel * 9.8
	self.SpringPitchVel = math.clamp(self.SpringPitchVel + pitchAcc * stepDt, -4.5, 4.5)
	self.SpringPitchPos = math.clamp(self.SpringPitchPos + self.SpringPitchVel * stepDt, -0.72, 0.72)

	local bounceAcc = (0.0 - self.PelvisBouncePos) * 52.0 - self.PelvisBounceVel * 16.0
	self.PelvisBounceVel = math.clamp(self.PelvisBounceVel + bounceAcc * stepDt, -3.0, 3.0)
	self.PelvisBouncePos = math.clamp(self.PelvisBouncePos + self.PelvisBounceVel * stepDt, 0.0, 0.24)

	local targetTorsoRoll = self.SpringRollPos
	local targetTorsoPitch = self.SpringPitchPos

	local totalLeanMag = math.sqrt(
		(targetTorsoRoll - self.SmoothedLeanRight) ^ 2
			+ (targetTorsoPitch + self.SmoothedLeanForward) ^ 2
	)
	local rawDanger = if bal.Enabled then math.clamp((totalLeanMag - 0.14) / 0.38, 0.0, 1.0) else 0.0
	self.SmoothedDanger += (rawDanger - self.SmoothedDanger) * smoothAlpha
	local danger = self.SmoothedDanger

	local driftRoll = swayRoll + (if hurtSide ~= 0 then -hurtSide * 0.25 * hurtSev else 0.0)
	local catchSpeed = self:_stepEuphoriaCatchAndDrift(
		dt,
		isGrounded,
		isMoving,
		playerSteering,
		slopeAngleDeg,
		downhillDir,
		targetTorsoRoll,
		targetTorsoPitch,
		driftRoll,
		cfg.LateralDriftStrength * stumbleMods.DriftScale,
		bal.BrakingOvershootMinSpeed,
		stumbleMods.AllowIdleStagger
	)
	if self.IsLocalOwner then
		if catchSpeed then
			humanoid.WalkSpeed = catchSpeed
		else
			local walkScale = math.clamp(self.OriginalWalkSpeed / 16.0, 0.55, 1.0)
			humanoid.WalkSpeed = math.max(3.5, (cfg.BaseWalkSpeed + lurchWave * cfg.SpeedLurchAmplitude) * walkScale)
		end

		-- Injured legs compound into a heavy slow stagger in Mode X
		if hasLimp then
			humanoid.WalkSpeed = math.max(2.6, humanoid.WalkSpeed * (1.0 - hurtSev * 0.48))
		end
		if stumbleMods.SpeedScale < 0.999 then
			humanoid.WalkSpeed = math.max(2.0, humanoid.WalkSpeed * stumbleMods.SpeedScale)
		end
	end

	-- Pelvis hinge & balance crouch: compute Root transform first so 2-Bone FootIK solves from exact hip sockets
	local pelvisRoll = math.clamp(targetTorsoRoll * 0.52, -0.22, 0.22)
	local pelvisShiftX = if bal.Enabled
		then math.clamp(targetTorsoRoll * bal.HipCounterShiftStuds * 1.15, -0.20, 0.20)
		else 0.0
	local pelvisDip = (0.28 + 0.38 * math.abs(targetTorsoRoll)) * cfg.PelvisDipStuds * intensity
		+ (danger * bal.BalanceCrouchDipStuds)
		+ (if hasLimp then 0.06 * hurtSev else 0.0)
		+ stumbleMods.ExhaustDip
		+ self.PelvisBouncePos
	local hipTwist = self.SmoothedHipTwist

	local rootTransform = CFrame.new(pelvisShiftX, -pelvisDip, 0.0)
		* CFrame.Angles(targetTorsoPitch * 0.16, hipTwist + targetTorsoRoll * 0.18, pelvisRoll)

	local joints = self.JointsByName
	local footIK = self.FootIK
	local stepCounterTwist = 0.0

	if footIK then
		local stumbleLimpProfile: ProceduralFootIK.LimpStepProfile? = if hasLimp
			then {
				LeftInjury = leftInj,
				RightInjury = rightInj,
				JitterScale = 1.0,
			}
			else nil
		local legIK = footIK:Step(dt, rootTransform, isGrounded, danger, downhillDir, slopeAngleDeg, stumbleLimpProfile)
		self:_setAbsoluteTransform(joints.LeftHip, legIK.LeftHip)
		self:_setAbsoluteTransform(joints.LeftKnee, legIK.LeftKnee)
		self:_setAbsoluteTransform(joints.LeftAnkle, legIK.LeftAnkle)
		self:_setAbsoluteTransform(joints.RightHip, legIK.RightHip)
		self:_setAbsoluteTransform(joints.RightKnee, legIK.RightKnee)
		self:_setAbsoluteTransform(joints.RightAnkle, legIK.RightAnkle)

		local twistAlpha = 1.0 - math.exp(-10.0 * dt)
		self.SmoothedHipTwist += (legIK.HipTwistBias - self.SmoothedHipTwist) * twistAlpha
		stepCounterTwist = self.SmoothedHipTwist

		-- Couple actual foot-plant events back into pelvis knee cushion and hurt-leg impact buckles
		if legIK.JustPlantedSide ~= 0 then
			local speedScale = math.clamp(planarSpeed / 10.0, 0.25, 1.15)
			local hurtPlantHit = hurtSide ~= 0 and legIK.JustPlantedSide == hurtSide
			local extraDip = if hurtPlantHit then 0.55 * hurtSev elseif hasLimp then 0.25 * hurtSev else 0.0
			self.PelvisBounceVel += 0.60 + speedScale * 0.42 + extraDip
			self.SpringRollVel += -legIK.JustPlantedSide * (0.38 + speedScale * 0.30 + extraDip * 0.8)
			self.SpringPitchVel -= math.clamp(localForward * 0.040, -0.28, 0.28) + extraDip * 0.45
		end
	else
		-- Safe fallback crouch stance for custom rigs missing standard R15 leg RigAttachments
		local fallbackKnee = cfg.KneeCrouchRad + (if bal.Enabled then danger * bal.BalanceCrouchKneeRad else 0.0)
		local fallbackHip = fallbackKnee * 0.55
		local fallbackWiden = 0.09 + (if bal.Enabled then danger * bal.StanceWidenRad else 0.0)
		self:_setAbsoluteTransform(joints.LeftHip, CFrame.Angles(fallbackHip, 0.05, -fallbackWiden - pelvisRoll * 0.4))
		self:_setAbsoluteTransform(joints.RightHip, CFrame.Angles(fallbackHip, -0.05, fallbackWiden - pelvisRoll * 0.4))
		self:_setAbsoluteTransform(joints.LeftKnee, CFrame.Angles(-fallbackKnee, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.RightKnee, CFrame.Angles(-fallbackKnee, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.LeftAnkle, CFrame.Angles(-(fallbackHip - fallbackKnee) * 0.72, 0.0, fallbackWiden * 0.58))
		self:_setAbsoluteTransform(joints.RightAnkle, CFrame.Angles(-(fallbackHip - fallbackKnee) * 0.72, 0.0, -fallbackWiden * 0.58))
	end

	-- Vestibular horizon leveling + delayed Perlin drift gives head heavy organic follow-through
	local headLevelPitch = if bal.Enabled then -(targetTorsoPitch + pelvisRoll * 0.1) * bal.HorizonLevelGain else 0.0
	local headLevelRoll = if bal.Enabled then -(targetTorsoRoll + pelvisRoll) * bal.HorizonLevelGain else 0.0
	local headLagRoll = sampleOrganicWave(t - 0.32, seed + 3.1, 0.55, 1.25) * cfg.HeadLagRollRad * intensity * 0.45
	local headLagPitch = sampleOrganicWave(t - 0.28, seed + 19.7, 0.48, 1.12) * cfg.HeadLagPitchRad * intensity * 0.45

	-- Independent Left & Right Perlin balance arms: asymmetric high counter-reach vs lower protective brace
	local leftLeanUrgency = math.clamp(targetTorsoRoll * 2.35, 0.0, 1.0)
	local rightLeanUrgency = math.clamp(-targetTorsoRoll * 2.35, 0.0, 1.0)
	local fwdDir = if planarSpeed > 0.35 then math.clamp(localForward / planarSpeed, -1.0, 1.0) else 0.0
	local backStepUrgency = math.max(0.0, -fwdDir) * math.clamp(planarSpeed / 6.0, 0.0, 1.0)

	local backTipReach = if bal.Enabled
		then (math.max(0.0, targetTorsoPitch - 0.04) + backStepUrgency * 0.48) * bal.BackwardSlipArmReachRad
		else 0.0
	local fwdTipBrace = if bal.Enabled then math.max(0.0, -targetTorsoPitch - 0.10) * 0.38 else 0.0

	local leftArmNoiseA = sampleOrganicWave(t, seed + 41.2, 0.85, 1.75)
	local leftArmNoiseB = sampleOrganicWave(t, seed + 53.7, 0.68, 1.48)
	local rightArmNoiseA = sampleOrganicWave(t, seed + 79.4, 0.78, 1.62)
	local rightArmNoiseB = sampleOrganicWave(t, seed + 91.8, 0.64, 1.41)

	local yawArmTrail = math.clamp(self.SmoothedYawRate * 0.13, -0.28, 0.28)
	local speedArmScale = 0.55 + 0.45 * math.clamp(planarSpeed / 8.0, 0.0, 1.0)

	-- Opposite arm flares high as counterweight; same-side arm drops lower and braces forward
	local leftShoulderRoll = -math.clamp(
		0.18 + rightLeanUrgency * 0.62 + leftLeanUrgency * 0.14 + danger * 0.22 + leftArmNoiseB * 0.14,
		0.08,
		1.25
	)
	local rightShoulderRoll = math.clamp(
		0.18 + leftLeanUrgency * 0.62 + rightLeanUrgency * 0.14 + danger * 0.22 + rightArmNoiseB * 0.14,
		0.08,
		1.25
	)

	local leftShoulderPitch = math.clamp(
		(leftArmNoiseA * (0.24 + rightLeanUrgency * 0.32) * speedArmScale)
			- (stepCounterTwist * 1.15)
			+ yawArmTrail
			+ backTipReach * (0.92 + leftArmNoiseB * 0.18)
			+ fwdTipBrace * 0.85
			+ leftLeanUrgency * 0.24,
		-0.75,
		1.25
	)
	local rightShoulderPitch = math.clamp(
		(rightArmNoiseA * (0.24 + leftLeanUrgency * 0.32) * speedArmScale)
			+ (stepCounterTwist * 1.15)
			- yawArmTrail
			+ backTipReach * (0.92 + rightArmNoiseB * 0.18)
			+ fwdTipBrace * 0.85
			+ rightLeanUrgency * 0.24,
		-0.75,
		1.25
	)

	local leftShoulderYaw = -0.10 + leftArmNoiseB * 0.14 - yawArmTrail * 0.45
	local rightShoulderYaw = 0.10 + rightArmNoiseB * 0.14 - yawArmTrail * 0.45

	-- High reaching counterweight arm extends slightly straighter; lower bracing arm bends protectively
	local baseElbow = bal.BaseElbowBendRad + (bal.DangerElbowBendRad - bal.BaseElbowBendRad) * danger
	local leftElbowPitch = math.clamp(
		baseElbow + leftLeanUrgency * 0.28 - rightLeanUrgency * 0.12 + backStepUrgency * 0.18 + leftArmNoiseB * 0.16,
		0.14,
		1.55
	)
	local rightElbowPitch = math.clamp(
		baseElbow + rightLeanUrgency * 0.28 - leftLeanUrgency * 0.12 + backStepUrgency * 0.18 + rightArmNoiseB * 0.16,
		0.14,
		1.55
	)

	-- Softly relaxed moving wrists complement low forearm torque for natural trailing hands
	local leftWristPitch = -0.14 + leftArmNoiseA * 0.16
	local leftWristRoll = 0.08 + leftArmNoiseB * 0.14
	local rightWristPitch = -0.14 + rightArmNoiseA * 0.16
	local rightWristRoll = -0.08 + rightArmNoiseB * 0.14

	-- When single-leg hurt inside Mode X, hurt-side arm periodically guards hip/ribs unless flailing in extreme danger
	if hurtSide ~= 0 then
		local guardBlend = math.clamp(hurtSev * 0.72 * (1.0 - danger * 0.65), 0.0, 0.72)
		local gPitch, gRoll, gYaw, gElbow, gWrist =
			computeLimpArmPose(hurtSide, true, false, hurtSev, danger, 0.0, 0.0, stepCounterTwist)
		if hurtSide == -1 then
			leftShoulderPitch += (gPitch - leftShoulderPitch) * guardBlend
			leftShoulderRoll += (gRoll - leftShoulderRoll) * guardBlend
			leftShoulderYaw += (gYaw - leftShoulderYaw) * guardBlend
			leftElbowPitch += (gElbow - leftElbowPitch) * guardBlend
			leftWristPitch += (gWrist - leftWristPitch) * guardBlend
		else
			rightShoulderPitch += (gPitch - rightShoulderPitch) * guardBlend
			rightShoulderRoll += (gRoll - rightShoulderRoll) * guardBlend
			rightShoulderYaw += (gYaw - rightShoulderYaw) * guardBlend
			rightElbowPitch += (gElbow - rightElbowPitch) * guardBlend
			rightWristPitch += (gWrist - rightWristPitch) * guardBlend
		end
	end

	self:_setAbsoluteTransform(joints.Root, rootTransform)
	local shieldBreakPlaying = self:_isBlenderCombatAnimActive("Duel_ShieldBreakStumble")
	if shieldBreakPlaying ~= self.WasShieldBreakUpperTuned then
		self.WasShieldBreakUpperTuned = shieldBreakPlaying
		for _, joint in self.Joints do
			if joint.Group == "Core" or joint.Group == "UpperLimbs" then
				local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
					self:_resolveJointParams(self.CurrentMode, joint)
				self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
			end
		end
	end
	if shieldBreakPlaying then
		if self.HitReaction and self.HitReaction:IsArmWounded(-1) then
			self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.identity)
			self:_setAbsoluteTransform(joints.LeftElbow, CFrame.identity)
			self:_setAbsoluteTransform(joints.LeftWrist, CFrame.identity)
		end
		if self.HitReaction and self.HitReaction:IsArmWounded(1) then
			self:_setAbsoluteTransform(joints.RightShoulder, CFrame.identity)
			self:_setAbsoluteTransform(joints.RightElbow, CFrame.identity)
			self:_setAbsoluteTransform(joints.RightWrist, CFrame.identity)
		end
		return
	end

	self:_setAbsoluteTransform(
		joints.Waist,
		CFrame.Angles(targetTorsoPitch, -stepCounterTwist * 0.85 - targetTorsoRoll * 0.22, targetTorsoRoll)
	)
	self:_setAbsoluteTransform(
		joints.Neck,
		CFrame.Angles(headLevelPitch + headLagPitch, -targetTorsoRoll * 0.28, headLevelRoll + headLagRoll)
	)
	if self.HitReaction and self.HitReaction:IsArmWounded(-1) then
		self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.identity)
		self:_setAbsoluteTransform(joints.LeftElbow, CFrame.identity)
		self:_setAbsoluteTransform(joints.LeftWrist, CFrame.identity)
	else
		self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.Angles(leftShoulderPitch, leftShoulderYaw, leftShoulderRoll))
		self:_setAbsoluteTransform(joints.LeftElbow, CFrame.Angles(leftElbowPitch, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.LeftWrist, CFrame.Angles(leftWristPitch, 0.0, leftWristRoll))
	end
	if self.HitReaction and self.HitReaction:IsArmWounded(1) then
		self:_setAbsoluteTransform(joints.RightShoulder, CFrame.identity)
		self:_setAbsoluteTransform(joints.RightElbow, CFrame.identity)
		self:_setAbsoluteTransform(joints.RightWrist, CFrame.identity)
	elseif self.Character:FindFirstChildOfClass("Tool") == nil then
		self:_setAbsoluteTransform(joints.RightShoulder, CFrame.Angles(rightShoulderPitch, rightShoulderYaw, rightShoulderRoll))
		self:_setAbsoluteTransform(joints.RightElbow, CFrame.Angles(rightElbowPitch, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.RightWrist, CFrame.Angles(rightWristPitch, 0.0, rightWristRoll))
	end
end
```

---

### 5.3 `src/shared/ActiveRagdollController/RigAndJoints.luau` (`_resolveJointParams` & `_writeConstraintTuning`, L310-L450)

```luau
function ActiveRagdollController:_resolveJointParams(
	mode: RagdollMode,
	joint: TrackedJoint
): (boolean, number, number, number, number, number, number)
	if mode ~= "FullRagdoll" and joint.Group == "UpperLimbs" and self.HitReaction then
		local isKin, mT, mF, aS, aD, lS, lD = self.HitReaction:GetArmJointOverride(joint.Constraint.Name)
		if isKin ~= nil and mT ~= nil and mF ~= nil and aS ~= nil and aD ~= nil and lS ~= nil and lD ~= nil then
			return isKin, mT, mF, aS, aD, lS, lD
		end
	end

	-- Keep upper body firm during Blender Duel_ShieldBreakStumble while Root & Legs run physical Euphoria Stumble
	if mode == "Stumble" and (joint.Group == "Core" or joint.Group == "UpperLimbs") and self:_isBlenderCombatAnimActive("Duel_ShieldBreakStumble") then
		local sbTuning = if joint.Group == "Core"
			then RagdollConfig.Presets.ActiveWalk.Core
			else RagdollConfig.Presets.ActiveWalk.UpperLimbs
		return sbTuning.IsKinematic,
			sbTuning.MaxTorque,
			sbTuning.MaxForce,
			sbTuning.AngularStrength,
			sbTuning.AngularDamping,
			sbTuning.LinearStrength,
			sbTuning.LinearDamping
	end

	-- Keep ONLY active weapon arm and Neck firm/kinematic while stumbling with a Tool equipped so Waist stays free to stumble naturally
	if mode == "Stumble" and self.Character:FindFirstChildOfClass("Tool") ~= nil then
		local activeArmSide = if self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left" then -1 else 1
		if joint.Group == "UpperLimbs" and isArmJointOnSide(joint.Constraint.Name, activeArmSide) then
			local aimTuning = RagdollConfig.Presets.ActiveWalk.UpperLimbs
			return aimTuning.IsKinematic,
				aimTuning.MaxTorque,
				aimTuning.MaxForce,
				aimTuning.AngularStrength,
				aimTuning.AngularDamping,
				aimTuning.LinearStrength,
				aimTuning.LinearDamping
		elseif joint.Constraint.Name == "Neck" then
			local headTuning = RagdollConfig.Presets.ActiveWalk.Core
			return headTuning.IsKinematic,
				headTuning.MaxTorque,
				headTuning.MaxForce,
				headTuning.AngularStrength,
				headTuning.AngularDamping,
				headTuning.LinearStrength,
				headTuning.LinearDamping
		end
	end

	local tuning = if mode == "ActiveWalk" and self.IsActiveWalkLimpTuned and joint.Group ~= "Root"
		then RagdollConfig.Limp[joint.Group]
		else self:_getEffectiveTuning(mode, joint.Group)

	local maxTorque = tuning.MaxTorque
	local angStrength = tuning.AngularStrength
	local angDamping = tuning.AngularDamping

	-- In physics-driven Stumble, scale each leg's joint strength directly by that leg's remaining HP capacity
	if mode == "Stumble" and joint.LegSide ~= 0 then
		local legStrength = if joint.LegSide == -1 then self.LeftLegStrength else self.RightLegStrength
		local scale = 0.22 + 0.78 * legStrength
		maxTorque *= scale
		angStrength *= scale
		angDamping *= (0.45 + 0.55 * scale)
	end

	return tuning.IsKinematic, maxTorque, tuning.MaxForce, angStrength, angDamping, tuning.LinearStrength, tuning.LinearDamping
end
```

```luau
function ActiveRagdollController:_writeConstraintTuning(
	joint: TrackedJoint,
	isKinematic: boolean,
	maxTorque: number,
	maxForce: number,
	angStrength: number,
	angDamping: number,
	linStrength: number,
	linDamping: number
)
	local constraint = joint.Constraint
	if not constraint.Parent then
		return
	end

	-- Guardrail: Root never drops to 0 torque or 0 force in any mode
	local safeTorque = if joint.Group == "Root" then math.max(maxTorque, 1000) else math.max(maxTorque, 0)
	local safeForce = if joint.Group == "Root" then math.max(maxForce, 50000) else math.max(maxForce, 1000)
	local beta = self.BetaSupport
	-- Anti-explosion guardrail: Beta soft-constraint damping is dimensionless zeta (~1.0 = critical), legacy PD uses larger gains
	local minAngDamp = if beta.AngularDamping then 0.05 else 1.0
	local minLinDamp = if beta.LinearDamping then 0.05 else 10.0
	local safeAngDamping = if safeTorque > 0 then math.max(angDamping, minAngDamp) else angDamping
	local safeLinDamping = if safeForce > 0 then math.max(linDamping, minLinDamp) else linDamping

	joint.BaseTorque = maxTorque
	joint.BaseForce = maxForce
	joint.BaseAngularStrength = angStrength
	joint.BaseAngularDamping = angDamping
	joint.BaseLinearStrength = linStrength
	joint.BaseLinearDamping = linDamping

	local softLimit = RagdollConfig.SoftLimit
	local ramp = if softLimit.Enabled and not isKinematic then joint.SoftLimitRamp else 0.0
	local torqueWithRamp = safeTorque * (1.0 + ramp * (softLimit.TorqueMultiplier - 1.0))
	local angStrengthWithRamp = angStrength * (1.0 + ramp * (softLimit.StrengthMultiplier - 1.0))
	local angDampingWithRamp = safeAngDamping * (1.0 + ramp * (softLimit.DampingMultiplier - 1.0))

	constraint.IsKinematic = isKinematic
	constraint.MaxTorque = torqueWithRamp
	constraint.MaxForce = safeForce

	local dynamicConstraint = constraint :: any
	if beta.AngularStrength then
		dynamicConstraint.AngularStrength = angStrengthWithRamp
	end
	if beta.AngularDamping then
		dynamicConstraint.AngularDamping = angDampingWithRamp
	end
	if beta.LinearStrength then
		dynamicConstraint.LinearStrength = linStrength
	end
	if beta.LinearDamping then
		dynamicConstraint.LinearDamping = safeLinDamping
	end

	joint.CurrentIsKinematic = isKinematic
	joint.CurrentTorque = torqueWithRamp
	joint.CurrentForce = safeForce
	joint.CurrentAngularStrength = angStrengthWithRamp
	joint.CurrentAngularDamping = angDampingWithRamp
	joint.CurrentLinearStrength = linStrength
	joint.CurrentLinearDamping = safeLinDamping
end
```

---

### 5.4 `src/shared/ActiveRagdollController/LocomotionAndBalance.luau` (`_stepEuphoriaCatchAndDrift`, L573-L717)

```luau
function ActiveRagdollController:_stepEuphoriaCatchAndDrift(
	dt: number,
	isGrounded: boolean,
	isMoving: boolean,
	playerSteering: boolean,
	slopeAngleDeg: number,
	downhillDir: Vector3,
	targetTorsoRoll: number,
	targetTorsoPitch: number,
	swayRollForDrift: number,
	driftStrength: number,
	brakingMinSpeed: number,
	enableIdleStagger: boolean
): number?
	if not self.IsLocalOwner then
		return nil
	end

	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return nil
	end

	-- Apply lateral weave/miring impulse while actively steering on solid ground
	if playerSteering and isMoving and isGrounded and driftStrength > 0.0 then
		local driftImpulse = rootPart.CFrame.RightVector * (-swayRollForDrift * driftStrength * rootPart.AssemblyMass * dt)
		rootPart:ApplyImpulse(driftImpulse)
	end

	local bal = RagdollConfig.ActiveBalance
	local slopeCfg = RagdollConfig.SlopePhysics
	if not bal.Enabled or not isGrounded then
		if self.IsCatchStepping then
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			humanoid.AutoRotate = self.OriginalAutoRotate
			humanoid:Move(Vector3.zero, false)
		end
		return nil
	end

	if playerSteering then
		self.WasPlayerSteering = true
		if self.IsCatchStepping then
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			humanoid.AutoRotate = self.OriginalAutoRotate
		end
		return nil
	end

	local vel = rootPart.AssemblyLinearVelocity
	local velXZ = Vector3.new(vel.X, 0.0, vel.Z)
	local velSpeed = velXZ.Magnitude
	local leftFoot = self.LeftFoot
	local rightFoot = self.RightFoot
	local footMid = if leftFoot and leftFoot.Parent and rightFoot and rightFoot.Parent
		then (leftFoot.Position + rightFoot.Position) * 0.5
		else rootPart.Position - Vector3.new(0.0, 2.5, 0.0)

	local com = rootPart.AssemblyCenterOfMass
	local captureOffset = Vector3.new(
		(com.X - footMid.X) + vel.X * bal.CaptureVelocityWeight,
		0.0,
		(com.Z - footMid.Z) + vel.Z * bal.CaptureVelocityWeight
	)
	local captureDist = captureOffset.Magnitude
	local onSteepSlope = slopeCfg.Enabled
		and slopeAngleDeg >= slopeCfg.SlopeStepThresholdDeg
		and downhillDir.Magnitude > 0.01

	if onSteepSlope then
		self.CatchStepDir = downhillDir
		self.CatchStepDuration = 0.45
		self.CatchStepHoldTimer = 0.25
		self.CatchStepSpeed = math.clamp(slopeAngleDeg * 0.34, 4.5, 11.5)
		self.IsCatchStepping = true
		humanoid.AutoRotate = false
	elseif self.WasPlayerSteering and velSpeed >= brakingMinSpeed then
		-- Braking overshoot steps right after stopping momentum while unstable
		local scatter = (math.random() * 2.0 - 1.0) * 0.32
		local c = math.cos(scatter)
		local s = math.sin(scatter)
		local dir = velXZ.Unit
		self.CatchStepDir = Vector3.new(dir.X * c - dir.Z * s, 0.0, dir.X * s + dir.Z * c).Unit
		self.CatchStepDuration = bal.BrakingOvershootDuration
		self.CatchStepHoldTimer = bal.BrakingOvershootDuration
		self.CatchStepSpeed = math.clamp(velSpeed * 0.72, 3.8, 9.5)
		self.CatchStepCooldown = bal.BalanceStepCooldownMin
		self.IsCatchStepping = true
		humanoid.AutoRotate = false
	end
	self.WasPlayerSteering = false

	if self.IsCatchStepping then
		self.CatchStepHoldTimer -= dt
		local prog = math.clamp(1.0 - self.CatchStepHoldTimer / math.max(self.CatchStepDuration, 0.05), 0.0, 1.0)
		local envelope = if onSteepSlope then 1.0 else (0.42 + 0.58 * math.sin(prog * math.pi))
		local catchSpeed = math.max(2.6, self.CatchStepSpeed * envelope)
		humanoid.AutoRotate = false

		if not onSteepSlope and self.CatchStepHoldTimer <= 0.0 and captureDist <= bal.CatchStepStopStuds then
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			humanoid.AutoRotate = self.OriginalAutoRotate
			humanoid:Move(Vector3.zero, false)
		end
		return catchSpeed
	end

	self.CatchStepCooldown = math.max(0.0, self.CatchStepCooldown - dt)
	if captureDist >= bal.CatchStepStartStuds then
		self.CatchStepDir = captureOffset.Unit
		self.CatchStepDuration = bal.CatchStepMinHold + 0.15
		self.CatchStepHoldTimer = self.CatchStepDuration
		self.CatchStepSpeed = bal.BalanceStepSpeed * 1.25
		self.CatchStepCooldown = bal.BalanceStepCooldownMin
		self.IsCatchStepping = true
		humanoid.AutoRotate = false
	elseif enableIdleStagger and self.CatchStepCooldown <= 0.0 and self.PostRecoveryGraceTimer <= 0.8 then
		local rightFlat = Vector3.new(rootPart.CFrame.RightVector.X, 0.0, rootPart.CFrame.RightVector.Z)
		local lookFlat = Vector3.new(rootPart.CFrame.LookVector.X, 0.0, rootPart.CFrame.LookVector.Z)
		if rightFlat.Magnitude > 0.01 and lookFlat.Magnitude > 0.01 then
			rightFlat = rightFlat.Unit
			lookFlat = lookFlat.Unit
			local leanDirXZ = (-rightFlat * targetTorsoRoll) + (-lookFlat * targetTorsoPitch)
			if leanDirXZ.Magnitude >= bal.IdleStepLeanThresholdRad then
				self.CatchStepDir = leanDirXZ.Unit
				local dur = bal.BalanceStepDurationMin
					+ math.random() * (bal.BalanceStepDurationMax - bal.BalanceStepDurationMin)
				self.CatchStepDuration = dur
				self.CatchStepHoldTimer = dur
				self.CatchStepSpeed = bal.BalanceStepSpeed * (0.85 + 0.35 * math.random())
				self.CatchStepCooldown = bal.BalanceStepCooldownMin
					+ math.random() * (bal.BalanceStepCooldownMax - bal.BalanceStepCooldownMin)
				self.IsCatchStepping = true
				humanoid.AutoRotate = false
			end
		end
	end

	return nil
end
```

---

### 5.5 `src/shared/ActiveRagdollController/RecoveryAndSim.luau` (Ringkasan + Potongan Inti)

#### Masuk `Stumble` (`_applyImmediatePreset`, L105-L135)
```luau
	elseif mode == "Stumble" then
		if not self.FootIK and rootPart and self.LowerTorso then
			self.FootIK = ProceduralFootIK.new(self.Character, rootPart, self.LowerTorso)
		end
		if not self.UpperTorso then
			local ut = self.Character:FindFirstChild("UpperTorso")
			self.UpperTorso = if ut and ut:IsA("BasePart") then ut else nil
		end
		if not self.LeftFoot then
			local lf = self.Character:FindFirstChild("LeftFoot")
			self.LeftFoot = if lf and lf:IsA("BasePart") then lf else nil
		end
		if not self.RightFoot then
			local rf = self.Character:FindFirstChild("RightFoot")
			self.RightFoot = if rf and rf:IsA("BasePart") then rf else nil
		end
		if self.FootIK then
			self.FootIK:Reset()
		end
		self.SpringRollPos = 0.0
		self.SpringRollVel = 0.0
		self.SpringPitchPos = 0.0
		self.SpringPitchVel = 0.0
		self.PelvisBouncePos = 0.0
		self.PelvisBounceVel = 0.0
		self.SmoothedHipTwist = 0.0
		-- Trigger an immediate initial drunk shift on entering Stumble
		self.WeightShiftTimer = 0.0
		self.WeightShiftAngle = math.random() * math.pi * 2.0
		self.CatchStepCooldown = 0.12
	end
```

#### Collapse ke `FullRagdoll` (`_triggerBalanceCollapse`, L937-L959)
```luau
function ActiveRagdollController:_triggerBalanceCollapse(reason: string, fallDir: Vector3, addLinearImpulse: boolean)
	local returnMode = self.CurrentMode
	self.OverLeanElapsed = 0.0
	self.SupportFailureElapsed = 0.0
	self:SetMode("FullRagdoll")
	self.IsAutoFallRagdoll = true
	self.AutoFallElapsed = 0.0
	self.AutoFallReturnMode = if returnMode == "FullRagdoll" then "ActiveWalk" else returnMode

	local rootPart = self.RootPart
	if rootPart and rootPart.Parent and fallDir.Magnitude > 0.05 then
		local torqueAxis = Vector3.yAxis:Cross(fallDir.Unit)
		rootPart:ApplyAngularImpulse(torqueAxis * (rootPart.AssemblyMass * 3.6))
		if addLinearImpulse then
			rootPart:ApplyImpulse(fallDir.Unit * (rootPart.AssemblyMass * 2.4))
		end
	end

	local callback = self.OnAutoModeChanged
	if callback then
		callback("FullRagdoll", reason)
	end
end
```

*(Lihat juga `_evaluateOverLean` di L961-L1199 dan `_stepAutoFallRecovery` di L1203-L1250 untuk logika lengkap sudut/support failure dan auto-promote ke `ActiveWalk`.)*

---

### 5.6 `src/shared/HitReactionController/init.luau` (Modifier Saat Bleeding, L311-L349)

```luau
function HitReactionController:ShouldShieldStandingStability(
	internalState: InternalState,
	leftLegStrength: number,
	rightLegStrength: number
): boolean
	if self.IsAgonyCurling or self.IsMortallyDying then
		return false
	end
	if self.TorsoShieldTimer > 0.0 then
		return true
	end
	local healthyLegs = math.min(leftLegStrength, rightLegStrength) > RagdollConfig.OverLean.CriticalSupportStrengthThreshold
	return internalState == "Stumble"
		and self.IsBleeding
		and self.VitalityRatio > LimbConfig.CriticalCurlThresholdRatio
		and healthyLegs
end

function HitReactionController:GetStumbleModifiers(hasLimp: boolean): StumbleModifiers
	if not self.IsBleeding then
		return {
			SwayScale = 1.0,
			DriftScale = 1.0,
			SpeedScale = 1.0,
			ExhaustDip = 0.0,
			AllowIdleStagger = true,
		}
	end
	local weakness = 1.0 - math.clamp(self.VitalityRatio, 0.0, 1.0)
	local dip = if self.WoundClutchBlend > 0.01 then (0.04 + 0.14 * weakness) * self.WoundClutchBlend else 0.0
	return {
		SwayScale = 0.52,
		DriftScale = if hasLimp then 0.72 else 0.35,
		SpeedScale = math.clamp(1.0 - weakness * 0.62, 0.35, 1.0),
		ExhaustDip = dip,
		AllowIdleStagger = hasLimp,
	}
end
```

---

### 5.7 `src/shared/ActiveRagdollController/Helpers.luau` (`sampleOrganicWave`, L299-L304)

```luau
local function sampleOrganicWave(t: number, seed: number, primaryFreq: number, detailFreq: number): number
	-- 2-octave Perlin noise produces non-repeating drunken drift with organic pauses and surges
	local primary = math.noise(t * primaryFreq, seed, 0.37) * 1.55
	local detail = math.noise(t * detailFreq, seed + 17.3, 1.91) * 0.65
	return math.clamp(primary + detail, -1.0, 1.0)
end
```

---

## 6. Cheat-Sheet Tweak Cepat

| Keluhan / Tujuan | Parameter & Lokasi |
|---|---|
| Stumble terlalu **kaku / robotik** atau malah **terlalu lemes** | `Presets.Stumble.Core / UpperLimbs / LowerLimbs` di `RagdollConfig.luau` (hati-hati skala Beta `Strength = f/60`, `Damping ~ 1.0` vs legacy PD). |
| Torso **terlalu / kurang oleng** | `StumbleMotion.TorsoRollRad` (`0.21`), `TorsoPitchRad` (`0.15`), `SwaySpeedMultiplier` (`0.85`), `IdleSwayIntensity` (`0.90`), dan spring-damper `* 20.0` / `* 9.8` di `InjuryAndStumble.luau` L1096-L1102. |
| Pergantian arah oleng **terlalu cepat / lambat** | `StumbleMotion.WeightShiftIntervalMin/Max` (`0.72..1.15`), `deltaAngle = math.rad(105 + random*70)` di `InjuryAndStumble.luau` L1043. |
| Jalan stumble **terlalu cepat / lambat** | `StumbleMotion.BaseWalkSpeed` (`11.5`), `SpeedLurchAmplitude` (`2.4`), `HitReactionController:GetStumbleModifiers`. |
| Karakter **terlalu gampang / susah jatuh** ke `FullRagdoll` | `OverLean.RagdollAngleDeg` (`54`), `InstantRagdollAngleDeg` (`72`), `GraceTime` (`0.55`), `StumbleSupportRadius` (`1.35`), `StumbleInstantSupportRadius` (`1.85`), `SupportGraceTime` (`0.30`). |
| Dorongan samping / **langkah sempoyongan saat diam** terlalu kuat/lemah | `StumbleMotion.LateralDriftStrength` (`8.5`), `ActiveBalance.IdleStepLeanThresholdRad` (`0.065`), `BalanceStepSpeed` (`6.8`), `BalanceStepDurationMin/Max` (`0.34..0.56`), `BrakingOvershootDuration` (`0.45`). |
| **Goyangan tangan & kepala** kurang/lebih dramatis | `StumbleMotion.HeadLagRollRad/PitchRad` (`0.18/0.14`), `ActiveBalance.HorizonLevelGain` (`0.65`), `BaseElbowBendRad` (`0.40`), `DangerElbowBendRad` (`0.72`), `leftShoulderRoll/rightShoulderRoll` di `InjuryAndStumble.luau` L1220-L1250. |
| **Pinggul terlalu turun / mantul** saat langkah | `StumbleMotion.PelvisDipStuds` (`0.15`), `ActiveBalance.BalanceCrouchDipStuds` (`0.22`), spring `PelvisBounce` (`* 52.0` / `* 16.0`), `legIK.JustPlantedSide` impulse (`0.60`, `0.42`, `0.38`, `0.30`). |
| **Stumble karena stamina habis / HP rendah** | `DuelConfig.ExhaustStumbleSec` (`2.02`), `DuelConfig.ExhaustKnockbackMassMult` (`11.5`), `LimbConfig.LowHpStumbleThresholdRatio` (`0.32`), `PistolService` `painDur` (`1.15`). |
