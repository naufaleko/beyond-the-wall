# Integrasi StumbleBalance

Taruh `StumbleBalance.luau` di `src/shared/ActiveRagdollController/`.
Belum dites di Studio. Potongan di bawah disusun dari dokumen konteks, bukan dari repo asli.

## 1. State baru (`init.luau`, deklarasi tipe dan constructor)
`PainLevel`, `FatigueLevel`, `BuckleTimer`, `BreathPhase`: semuanya `number`, awal `0.0`.
Reset juga di `_applyImmediatePreset` cabang `Stumble`.

## 2. Profil (`_stepDrunkStumbleMotion`, sebelum `rawTargetRoll`)
Cek dulu jam yang dipakai penulis atribut (`os.clock`, `tick`, atau `GetServerTimeNow`) dan samakan.
Sesuaikan juga nama tabel `ATTR` dengan yang diimpor file ini.

```luau
local now = workspace:GetServerTimeNow()
local painUntil = self.Character:GetAttribute(ATTR.PainStumbleUntil)
local tiredUntil = self.Character:GetAttribute(ATTR.DuelExhaustUntil)
-- Ease in and out so the reaction never snaps between profiles
local wantPain = if type(painUntil) == "number" and painUntil > now then 1.0 else hurtSev
local wantTired = if type(tiredUntil) == "number" and tiredUntil > now then 1.0 else 0.0
self.PainLevel += (wantPain - self.PainLevel) * (1.0 - math.exp(-6.0 * dt))
self.FatigueLevel += (wantTired - self.FatigueLevel) * (1.0 - math.exp(-2.5 * dt))
local profile = StumbleBalance.GetProfile(self.PainLevel, self.FatigueLevel)
```

## 3. Target dan spring torso (ganti blok `rollAcc` dan `pitchAcc`)
Di rumus `rawTargetRoll` dan `rawTargetPitch`, kalikan suku `sway...` dengan `profile.SwayGain`.
Lalu:

```luau
self.BreathPhase += dt * profile.BreathHz * math.pi * 2.0
-- Negative pitch is a forward hunch
rawTargetPitch += -profile.HunchRad + math.sin(self.BreathPhase) * profile.BreathRad

self.SpringRollPos, self.SpringRollVel = StumbleBalance.Spring(
	self.SpringRollPos, self.SpringRollVel, rawTargetRoll, profile.Stiffness, profile.RollDamping, stepDt)
self.SpringPitchPos, self.SpringPitchVel = StumbleBalance.Spring(
	self.SpringPitchPos, self.SpringPitchVel, rawTargetPitch, profile.Stiffness, profile.PitchDamping, stepDt)

-- Irregular knee give-way sells both injury and exhaustion
self.BuckleTimer -= dt
if self.BuckleTimer <= 0.0 then
	self.BuckleTimer = profile.BuckleInterval * (0.6 + math.random() * 0.8)
	if self.PainLevel > 0.2 or self.FatigueLevel > 0.2 then
		self.PelvisBounceVel += profile.BuckleKick
	end
end
```

## 4. Kepala, tangan, kecepatan
- Pitch `Neck`: kurangi `profile.HeadDroopRad`.
- Setelah pose tangan dihitung, sebelum blok guard kaki luka:

```luau
-- Tired arms hang, hurt arms react harder
leftShoulderPitch *= profile.ArmGain
rightShoulderPitch *= profile.ArmGain
leftShoulderRoll *= profile.ArmGain
rightShoulderRoll *= profile.ArmGain
```
- Setelah semua pengali `WalkSpeed`: `humanoid.WalkSpeed *= profile.SpeedScale` (di dalam `if self.IsLocalOwner`).

## 5. Reaksi arah hit (method baru di controller)

```luau
function ActiveRagdollController:AddStumbleImpulse(worldPush: Vector3, strength: number)
	local root = self.RootPart
	if not root then
		return
	end
	local rollKick, pitchKick = StumbleBalance.HitKick(root.CFrame:VectorToObjectSpace(worldPush), strength)
	self.SpringRollVel += rollKick
	self.SpringPitchVel += pitchKick
end
```

Panggil dari alur `PistolService` dan `ImpactResolver`, mulai dari `strength = 3.0`.
Harus dipanggil di pemilik simulasi (client untuk player, server untuk NPC), jadi untuk player
arah hit perlu dikirim lewat remote yang sudah ada. Panggil setelah `SetMode("Stumble")`,
karena masuk mode me-reset spring.

## Catatan
- `GetStumbleModifiers` sudah mengecilkan sway dan speed saat bleeding, jadi efeknya menumpuk.
- Kalau jadi terlalu gampang jatuh, turunkan `strength` dulu sebelum mengubah `OverLean`.
