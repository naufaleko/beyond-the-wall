# Daftar Aset Animasi

Inventaris animasi pemain dan monster *Beyond the Wall*. Status merujuk ke source animasi, file registry, dan backlog produksi di workspace.

## Ringkasan status

| Cakupan | Status saat ini |
| --- | --- |
| R15 pemain | 91 key clip terdaftar di `WeaponAnimations.luau`. Manifest utama berisi 83 clip, sedangkan 8 ID crouch/prone disimpan terpisah. |
| Backlog R15 pemain | Tersisa 3 clip P2: jalan pincang kaki kiri, jalan pincang kaki kanan, dan merangkak saat cedera. |
| Monster skinned | Ada 24 clip opsional untuk upgrade custom rig. Monster saat ini memakai animasi prosedural. |

Delapan clip crouch/prone sudah memiliki ID di `crouch_prone_ids.json` dan key di source, tetapi belum ada di `manifest_animations.json`. Samakan registry sebelum batch upload berikutnya. Catatan lama menyebut total `122` track upload, tetapi angka itu tidak cocok dengan data manifest saat ini, jadi belum dianggap terverifikasi.

## Clip R15 yang sudah terdaftar

83 clip berikut tercatat di `manifest_animations.json`:

| Kelompok | Key clip |
| --- | --- |
| Melee stance | `Melee_IdleGuard`, `Melee_RunSprint` (varian kanan dan kiri) |
| Free-flow melee | `FreeFlow_Slash_1`, `FreeFlow_Slash_2`, `FreeFlow_Slash_3`, `FreeFlow_RunningSlash`, `FreeFlow_JumpPlunge`, `FreeFlow_HeavySlam`, `FreeFlow_HeavyWhirlwind` (varian kanan dan kiri) |
| Duel guard | `DuelGuard_Top`, `DuelGuard_Left`, `DuelGuard_Right` (varian kanan dan kiri) |
| Serangan duel | `DuelAttack_{Top,Left,Right}_{1,2,3,Heavy}` (varian kanan dan kiri) |
| Reaksi duel | `DuelRiposte_Light`, `DuelRiposte_Heavy`, `DuelReact_BlockRecoil`, `DuelReact_ParryDeflect`, `DuelReact_ParriedStagger` (varian kanan dan kiri) |
| Dodge duel tahap 1 | `DuelDodge_Left`, `DuelDodge_Right`, `DuelDodge_Back`, `DuelDodge_Forward` |
| Combat roll tahap 2 | `DodgeRoll_Left`, `DodgeRoll_Right`, `DodgeRoll_Forward`, `DodgeRoll_Back` |
| Finisher | `Finisher_BladeDecap`, `Finisher_BladeImpale`, `Finisher_BladeTripleSlash`, `Finisher_BladeGuillotine`, `Finisher_BladePommelCleave`, `Finisher_UnarmedDoubleStomp`, `Finisher_UnarmedPuntKick`, `Finisher_GunExec` (kanan/kiri jika tersedia) |
| Senjata api | `Pistol_IdleAim`, `Pistol_FireRecoil`, `Pistol_Reload`, `Shotgun_IdleAim`, `Shotgun_FirePump`, `Shotgun_Reload`, `SMG_IdleAim`, `SMG_FireRecoil`, `SMG_Reload`, `Gun_EquipDraw` |
| Hunt dan survival | `Hunt_FocusScanPulse`, `Hunt_PickUpDrop`, `Hunt_CarveMonster` |
| Medis dan downed | `Med_ApplyBandage`, `Med_ApplySplint`, `Med_UseMedkit`, `Downed_ReviveKneel`, `Downed_RobSearch` |
| Carry dan pemulihan | `Carry_PickUp`, `Carry_WalkLoop`, `Limb_ReattachSelf`, `Limb_ReattachAlly` (varian kanan/kiri jika tersedia) |
| Polesan combat | `Melee_HandSwap_RtoL`, `Melee_HandSwap_LtoR`, `Duel_ShieldBreakStumble` (varian kanan dan kiri) |
| ALS locomotion | `ALS_Idle`, `ALS_Walk_Fwd`, `ALS_Run_Fwd`, `ALS_Run_Bwd`, `ALS_Strafe_L`, `ALS_Strafe_R`, `ALS_Sprint_Fwd`, `ALS_TurnInPlace_L90`, `ALS_TurnInPlace_R90`, `ALS_StopPlant`, `ALS_JumpStart`, `ALS_FallLoop`, `ALS_Land` |

### Crouch dan prone

Delapan clip ini memiliki ID terpisah di `assets/blender/R15CombatRig/crouch_prone_ids.json` dan key di `WeaponAnimations.luau`.

| Key clip | ID | Fungsi |
| --- | ---: | --- |
| `ALS_Crouch_Idle` | `107468320454045` | Pose jongkok diam |
| `ALS_Crouch_Walk_F` | `131674678074047` | Jalan jongkok ke depan |
| `ALS_Crouch_Walk_B` | `107805094614416` | Jalan jongkok mundur |
| `ALS_Crouch_Walk_L` | `135667939068916` | Strafe jongkok ke kiri |
| `ALS_Crouch_Walk_R` | `96489557701139` | Strafe jongkok ke kanan |
| `ALS_Prone_Idle` | `131161381609281` | Pose tiarap diam |
| `ALS_Prone_Crawl_F` | `134119323663942` | Merayap tiarap ke depan |
| `ALS_Prone_Crawl_B` | `135784347764535` | Merayap tiarap mundur |

Durasi dan detail pose ada di [CROUCH_PRONE_ANIM_SPEC.md](CROUCH_PRONE_ANIM_SPEC.md). Source sudah memilih clip ini untuk gerak crouch/prone.

## Produksi R15 yang masih tersisa

Clip P2 ini menjadi polesan untuk gerak yang saat ini ditangani prosedural. Inilah satu-satunya animasi pemain R15 yang ditandai belum dibuat pada backlog produksi.

| Key clip | Durasi | Loop | Priority | Gerakan |
| --- | ---: | :---: | --- | --- |
| `Injury_LimpWalk_L` | `1.00s` | Ya | `Movement` | Jalan pincang dengan kaki kiri cedera |
| `Injury_LimpWalk_R` | `1.00s` | Ya | `Movement` | Jalan pincang dengan kaki kanan cedera |
| `Injury_CrawlLoop` | `1.20s` | Ya | `Movement` | Merangkak saat kedua kaki patah atau hilang |

## Clip monster custom rig opsional

Clip berikut belum dibutuhkan untuk gameplay saat ini. Rig monster memakai pose dan gait prosedural. Produksi clip ini hanya diperlukan jika monster beralih ke skinned mesh atau custom bone rig.

### StalkerHound (11 clip)

`Hound_Idle`, `Hound_PatrolWalk`, `Hound_ChaseRun`, `Hound_CrippledLimp`, `Hound_TelegraphLunge`, `Hound_BiteLunge`, `Hound_TelegraphSpit`, `Hound_SpitRelease`, `Hound_Stagger`, `Hound_TendonCollapse`, `Hound_Death`.

### ArmoredBehemoth (13 clip)

`Behemoth_Idle`, `Behemoth_PatrolWalk`, `Behemoth_ChaseRun`, `Behemoth_CrippledLimp`, `Behemoth_TelegraphSlam`, `Behemoth_GroundSlam`, `Behemoth_TelegraphCharge`, `Behemoth_ChargeRun`, `Behemoth_TelegraphSpit`, `Behemoth_SpitRelease`, `Behemoth_Stagger`, `Behemoth_TendonCollapse`, `Behemoth_Death`.

## Checklist produksi dan integrasi

- Buat clip pemain di rig R15 15-bone proyek pada 60 FPS.
- Render dan periksa contact sheet EEVEE sebelum upload.
- Tambahkan ID yang disetujui ke `WeaponAnimations.luau` dan `manifest_animations.json`.
- Pertahankan varian kanan/kiri saat combat memilih track berdasarkan tangan.
- Uji clip di Roblox Studio dengan rig AJU `AnimationConstraint` sebelum menandainya terverifikasi.
