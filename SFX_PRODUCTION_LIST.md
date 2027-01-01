# SFX Production List - Beyond the Wall (`Test-map`)

Daftar menyeluruh kebutuhan **Sound Effects (SFX), Foley, UI Audio, dan World Ambience** untuk proyek *Beyond the Wall* berdasarkan registri terpusat [SoundAssets.luau](src/shared/SoundAssets.luau) dan engine audio [SwordAudioClient.luau](src/client/survival/SwordAudioClient.luau).

**Catatan 2027-01-01**: semua suara di registri kini buatan ElevenLabs, umumnya 4 variasi per suara. ID aset lama di dokumen ini sudah tidak dipakai. Sumber ID: `assets/audio/elevenlabs/manifest_sounds.json`.

Status Progres Saat Ini:
- **Selesai & Aktif (`[x]`, `87` Slot Aktif - Seluruh `P0` & `P1` Tuntas `100%`)**:
  - **Melee, Core Duel 3-Arah & Dodge** (`15` slot)
  - **Multi-Hit Finishers (`Blade`, `Unarmed`, `GunExec`, & `FinisherHeal`)** (`9` slot - **100% Done**)
  - **Stamina Duel & Vitals (`Heartbeat/Breath`)** (`3` slot - **100% Done**)
  - **Batch 1 (`P0` Combat) - Firearms & Multi-Zone Ballistic Impacts** (`19` slot + `19` variasi aset: `BlockPistol`, `BlockShotgun`, `BlockSMG` `240`-stud outdoor rolloff, `DryFire` -> auto-reload, 8 foley reload/pump, `TacticalTopUp`, `ShellCasingDrop`, matriks 3 senjata x 3 zona tubuh `Head`/`Torso`/`Limb` dengan gaya kering realistis pada `SMG`/`Pistol` & Explosive Buckshot Multi-Pellet pada `Shotgun`, serta 1st-person Victim Hit)
  - **Batch 1 & 2 (`P0 + P1`) - Bio-Scrap Monster HZD & Loot Drops** (`29` slot: `StalkerHound` & `ArmoredBehemoth` per-spesies, `AcidSac`/`Spit`/`Splash`, `PartTear`, `WeakpointCrit`, `LegCripple`, loop 2-cut `Hunt_CarveMonster`, `Monster_ArmorDrop_Land` + `Hunt_PickUpDrop`, serta sonar `FocusScan`/`DodgeFlash`/`PerfectDodge`)
  - **Batch 2 (`P1` Survival) - Medical, 15-Limb Trauma, Downed, Rob & Limb Reattach** (`12` slot: multi-beat `Med_ApplyBandage`, `Med_ApplySplint`, `Med_UseMedkit` + `HealComplete` dengan pemutusan Frame-0 saat Dodge, `Trauma_LimbFracture` & `LiveDismember`, `Downed_Collapse`, loop `Downed_ReviveKneel` + `Revive_SuccessGasps`, loop `Rob` + coin snatch, serta `Limb_PickUp` & `Limb_Reattach_StapleSnap`)
- **Backlog Berikutnya (`[ ] Kosong`, Batch 3 `P2/P3`, `70` Slot)**: Active Ragdoll Foley, Langkah Kaki Karakter per Material, Crime/Watchtower/Bounty/Mastery, UI HUD, dan Ambience Zona.

---

## Ringkasan Kebutuhan SFX Keseluruhan

| Kategori Sistem | Total Slot | `[x]` Aktif | `[ ]` Kosong | Prioritas Sisa |
| --- | ---: | ---: | ---: | :---: |
| **1. Melee, Core Duel & Dodge (Pedang)** | 18 | **15** | 3 | P2 |
| **2. Multi-Hit Finishers (`8` Gaya + Heal)** | 9 | **9** | 0 | **Done** |
| **3. Stamina Duel & Vitals (`Heartbeat/Breath`)** | 3 | **3** | 0 | **Done** |
| **4. Firearms & Ballistics (`Pistol/Shotgun/SMG`)** | 25 | **19** | 6 | **P0 Done** (Sisa P2) |
| **5. Monster Hunting (`StalkerHound` & `Behemoth`)** | 33 | **29** | 4 | **P0 + P1 Done** (Sisa P2) |
| **6. Medical, Trauma, Downed & Limb Reattach** | 16 | **12** | 4 | **P1 Done** (Sisa P2) |
| **7. Active Ragdoll, Euphoria & Locomotion Foley** | 16 | 0 | **16** | **P2 (Batch 3)** |
| **8. Crime, Watchtower, Bounty & Mastery** | 11 | 0 | **11** | **P2 (Batch 3)** |
| **9. Tactical HUD, Radial Menu & Zona** | 9 | 0 | **9** | **P2 (Batch 3)** |
| **10. World Ambience & Konten Fase 3** | 17 | 0 | **17** | **P2 - P3** |
| **TOTAL KESELURUHAN** | **157** | **87** | **70** | - |

---

## 1. Melee, Core Duel 3-Arah & Dodge (`SG_MeleeDuel`)

| Status | Prio | Key `SoundAssets.Ids` | Tipe | Bus / RollOff | Catatan & Asset ID |
| :---: | :---: | --- | :---: | --- | --- |
| `[x]` | Done | `SteelDraw` (`PlayEquip`) | 3D One-Shot | `SG_MeleeDuel` (`78`) | Tarikan bilah `ScrapCleaverBlade` (`9119742466`). |
| `[x]` | Done | `SteelShift` (`PlayGuardSwitch`) | 3D One-Shot | `SG_MeleeDuel` (`78`) | Pindah arah Guard `Top / Left / Right` (`9119747260`). |
| `[x]` | Done | `Swish` & `HeavyWhoosh` (`PlaySwing`) | 3D One-Shot | `SG_MeleeDuel` (`78`) | Tebasan ringan, kombo 3, & heavy (`9119749145`, `9119736978`). |
| `[x]` | Done | `MetalHitA/B` & `MetalImpact` | 3D One-Shot | `SG_MeleeDuel` (`78`) | Adu besi Block & Free-Flow Deflect (`9119746598`, `9119746751`, `9119747120`). |
| `[x]` | Done | `MetalDuel` (`PlayParryClang`) | 3D One-Shot | `SG_MeleeDuel` (`78`) | Denting resonansi **Perfect Parry** (`9119746597`). |
| `[x]` | Done | `ShieldBreakMetal` (`PlayShieldBreak`) | 3D One-Shot | `SG_MeleeDuel` (`78`) | Hantaman logam pecah saat Stamina `0%` (`9119727131`). |
| `[x]` | Done | `FleshSlashA`..`D` (`PlayFleshHit`) | 3D One-Shot | `SG_MeleeDuel` (`78`) | 4 variasi sayatan daging basah (`9114485305` dkk). |
| `[x]` | Done | `BodyImpact`, `BodyThudHeavy/Crack` | 3D One-Shot | `SG_MeleeDuel` (`78`) | Layer hentakan tubuh & tulang (`9113524242`, `9117970193`, `9117971499`). |
| `[x]` | Done | `PlayDodgeWhoosh` (Stage 1 & 2) | 3D One-Shot | `SG_MeleeDuel` (`78`) | Embusan angin menghindar Stage 1 Sidestep & Stage 2 Roll. |
| `[ ]` | P2 | `Melee_SheathePutAway` | 3D One-Shot | `SG_MeleeDuel` (`48`) | Simpan `ScrapCleaverBlade` / oper tangan `Melee_HandSwap`. |
| `[ ]` | P2 | `Melee_Whirlwind360_Spin` | 3D One-Shot | `SG_MeleeDuel` (`78`) | Pusaran angin khusus `FreeFlow_HeavyWhirlwind` & `JumpPlunge`. |
| `[ ]` | P2 | `Dodge_Stage2_DiveRollFoley` | 3D One-Shot | `SG_MeleeDuel` (`48`) | Gesekan pakaian/tanah saat guling `DodgeRoll_*`. |

---

## 2. Multi-Hit Finishers (`SG_MeleeDuel` & `SG_Weapons`)

| Status | Prio | Key `SoundAssets.Ids` / Fungsi | Tipe | Catatan & Asset ID |
| :---: | :---: | --- | :---: | --- |
| `[x]` | Done | `FleshStabA/B` (`PlayFleshStab`) | 3D One-Shot | Tusukan dada `Finisher_BladeImpale` Hit 1 (`9114486900`, `9114487171`). |
| `[x]` | Done | `BootKickA/B` (`PlayBootPullout`) | 3D One-Shot | Tendang + cabut bilah `Finisher_BladeImpale` Hit 2 (`9113531458`, `9113531280`). |
| `[x]` | Done | `SquishyBoneA/B` (`PlayArmSever`) | 3D One-Shot | Tebas putus lengan `Finisher_BladeTripleSlash` Hit 2 (`9119559518`, `9119560180`). |
| `[x]` | Done | `BoneCrack` (`PlayDecapSever`) | 3D One-Shot | Penggal leher `BladeDecap / TripleSlash / Guillotine / PommelCleave` (`9113542363`). |
| `[x]` | Done | `PlayPommelBash` | 3D One-Shot | Hantaman gagang besi `Finisher_BladePommelCleave` Hit 1. |
| `[x]` | Done | `PlayStompImpact` (First & Lethal) | 3D One-Shot | Hentakan sepatu bot `Finisher_UnarmedDoubleStomp` Hit 1 & 2. |
| `[x]` | Done | `PlayPuntKick` | 3D One-Shot | Tendangan pelontar ragdoll `Finisher_UnarmedPuntKick`. |
| `[x]` | Done | `FinisherGunExec` (`PlayGunExecFinisher`) | 3D One-Shot | **Batch 1 Aktif**: Letusan eksekusi jarak tempel sesuai senjata eksekutor + outdoor tail (`9112912106` + `9112910397`). |
| `[x]` | Done | `Finisher_HealBurst_Sigh` (`PlayFinisherHealBurst`) | 2D/3D Shot | **Batch 2 Aktif**: Desis adrenalin + tarikan napas saat `+35 Vitality` (`9114556203` + `9113418284`). |

---

## 3. Stamina Duel & Vitals (`SG_Vitals` - DONE)

| Status | Prio | Key `SoundAssets.Ids` | Tipe | Catatan & Asset ID |
| :---: | :---: | --- | :---: | --- |
| `[x]` | Done | `HeartbeatLoop` | 2D Loop | Detak jantung `96 BPM` sinkron vignette layar (`9043365993`). |
| `[x]` | Done | `BreathExhale` | 2D One-Shot | Napas berat berkala saat Stamina/HP rendah (`9113585960`). |
| `[x]` | Done | `BreathGasp` | 2D One-Shot | Tarikan napas tersengal saat Shield Break `0%` (`9114556203`). |

---

## 4. Senjata Api & Balistik (`SG_Weapons` - Batch 1 P0 AKTIF)

### 4.1 Tembakan Utama (`240` Stud RollOff) & Mekanik Senjata

| Status | Prio | Key `SoundAssets.Ids` | Tipe | Catatan & Asset ID |
| :---: | :---: | --- | :---: | --- |
| `[x]` | Done | `PistolFireA` & `PistolFireB` | 3D One-Shot | **Batch 1 Aktif**: `.45 Win Mag` stereo gain-matched + `GunMechSnap` (`9117396996`, `9117402631`, `9119135796`). |
| `[x]` | Done | `ShotgunFireCore` & `ShotgunFireHeavyA/B` | 3D One-Shot | **Batch 1 Aktif**: 12ga dry punch + 12ga/heavy blast + `GunOutdoorTail` (`136216209294970`, `9112912106`, `9118174539`). |
| `[x]` | Done | `SMGFireA` & `SMGFireB` | 3D One-Shot | **Batch 1 Aktif**: Kembar 9mm Beretta gain-matched + bolt snap untuk `0.085s` full-auto (`9114692006`, `9114694481`). |
| `[x]` | Done | `GunOutdoorTail` | 3D One-Shot | **Batch 1 Aktif**: Ekor pantulan gema outdoor (`9112910397`). |
| `[x]` | Done | `GunDryFire` (`PlayGunDryFire`) | 3D One-Shot | **Batch 1 Aktif**: Klik pelatuk kosong sekali -> jeda `0.12s` -> auto-reload (`103900362811995`). |
| `[x]` | Done | `GunEquip` & `GunLatchClick` | 3D One-Shot | **Batch 1 Aktif**: Gesekan holster + klik kunci saat `Gun_EquipDraw` (`9113215550`, `9116320625`). |
| `[x]` | Done | `GunMagOut` | 3D One-Shot | **Batch 1 Aktif**: Pelepas magasin Pistol & SMG (`70864271923977`, seek `0.12s`). |
| `[x]` | Done | `GunMagIn` & `GunMagSlap` | 3D One-Shot | **Batch 1 Aktif**: Masuk magasin Pistol (`9117396156`) & mag-slap SMG (`119741603094824`). |
| `[x]` | Done | `GunShellInsert` | 3D One-Shot | **Batch 1 Aktif**: Masuk selongsong 12ga `x3` pada `Shotgun_Reload` (`128059899217728`). |
| `[x]` | Done | `GunSlideRack` & `GunBoltSlap` | 3D One-Shot | **Batch 1 Aktif**: Tarik slide Pistol (`123026044968461`) & bolt-slap SMG (`128692614156118`). |
| `[x]` | Done | `ShotgunPumpBack` & `ShotgunPumpForward` | 3D One-Shot | **Batch 1 Aktif**: Kokangan 2-tahap `BlockShotgun` @ `0.34s` & `0.56s` (`110716393748016`, `120806763706176`). |
| `[x]` | Done | `GunTacticalTopUp` | 2D/3D Shot | **Batch 1 Aktif**: Klik isi cepat + mag-slap saat **Perfect Dodge `+40%` Mag Top-Up** (`9117396464` seek `0.52s` + `119741603094824`). |
| `[x]` | Done | `ShellCasingDrop` | 3D One-Shot | **Batch 1 Aktif**: Denting selongsong kuningan / hull plastik jatuh di lantai (`9113631437`). |
| `[ ]` | P2 | `Gun_ADS_Raise` & `ADS_Lower` | 2D One-Shot | Gesekan kain halus saat masuk/keluar bidikan bahu ADS (klik kanan). |
| `[ ]` | P2 | `Gun_LowAmmo_MechTick` | 2D One-Shot | Klik logam tipis penanda sisa peluru `<= 3` di magasin. |
| `[ ]` | P2 | `Gun_MagDrop_Clatter` | 3D One-Shot | Bunyi `DroppedMagazine` memantul fisik di tanah saat reload. |

### 4.2 Impact Peluru & Flyby (`PlayBulletImpact`)

| Status | Prio | Key `SoundAssets.Ids` | Tipe | Catatan & Asset ID |
| :---: | :---: | --- | :---: | --- |
| `[x]` | Done | `BulletClothTapA/B/C` + `BulletVestCoat` + `BulletHitFleshA/B/C` | 3D One-Shot | **Overhaul Aktif**: Transient peluru menembus kain/rompi kering ringan `25-50ms` (`9113534712`, `9113534372`, `9113534325`, `9119313397`) khusus `BlockSMG` & `BlockPistol` (bebas dentuman tinju/gore berat), sementara `BulletHitFleshA/B/C` + `HitTorso*`/`HitLimb*` dikhususkan untuk `BlockShotgun` & Melee. |
| `[x]` | Done | `BulletHitHeadshotLatch` + `ShotgunConcussSubA/B` | 3D/2D Shot | **Overhaul Aktif**: Headshot ikonik (`9116728377` + `SquishyBoneA`, ringan-tajam pada `SMG`/`Pistol`) + Concussive Buckshot Blast berskala jarak/pellet (`9116973350`, `9116973593`, `9120572959`) & 1st-Person Victim Hit tipis-kering. |
| `[x]` | Done | `BulletMetalPingA/B` & `BulletHitMetal` / `MetalScatter` | 3D One-Shot | **Overhaul Aktif**: Ping tunggal ringan untuk `SMG`/`Pistol` (`7842407284`, `7842407959`) + ricochet berat & cipratan multi-pellet `BlockShotgun` (`9113634061`, `9116684884`). |
| `[x]` | Done | `BulletDirtCrispA/B`, `Plaster`, `BulletHitDirtStoneA/B` | 3D One-Shot | **Overhaul Aktif**: Pop debu/plester ringan tunggal pada `SMG`/`Pistol` (`74179101862675`, `72423161893546`, `9120483953`) + ledakan puing `BlockShotgun` (`9118598279`, `9118598469`, `9114086657`). |
| `[x]` | Done | `BulletWoodSnap` & `BulletHitWood` | 3D One-Shot | **Overhaul Aktif**: Patahan kayu peluru tunggal tajam `0.37s` (`9120962232`) untuk `SMG`/`Pistol` + splinter ganda `BlockShotgun` (`9125992732`). |
| `[ ]` | P2 | `Bullet_WhizBy_Crack` | 3D One-Shot | Desingan supersonik peluru lewat `< 4` stud dari kepala LocalPlayer. |

---

## 5. Monster Hunting HZD (`SG_Monsters` & `SG_UI` - Batch 1 P0 AKTIF)

### 5.1 Cue Taktis HZD & Penghancuran Komponen

| Status | Prio | Key `SoundAssets.Ids` | Tipe | Catatan & Asset ID |
| :---: | :---: | --- | :---: | --- |
| `[x]` | Done | `MonsterFocusScan` & `FocusWhoosh` | 2D (`SG_UI`) | **Batch 1 Aktif**: Gelombang sonar tipis saat tekan `[C]` (`Hunt_FocusScanPulse`, `9125981390` + `9119736978`). |
| `[x]` | Done | `MonsterDodgeFlash` | 3D (`95`) | **Batch 1 Aktif**: Ping peringatan tajam instan di jendela `0.25s` Dodge Flash (`9119436411` seek `0.96s` + `9119747260`). |
| `[x]` | Done | `MonsterPerfectDodge` & `WeaponArmClunk` | 2D (`SG_UI`) | **Batch 1 Aktif**: Desiran + kuncian taktis instan saat **Perfect Dodge** (`9119749145` + `9116545827` seek `2.16s`). |
| `[x]` | Done | `MonsterDeflect` | 3D (`95`) | **Overhaul Aktif**: Denting berat untuk Melee/Shotgun (`9116713490`) & ping peluru ringan untuk `SMG`/`Pistol` (`7842407284`, `7842407959`). |
| `[x]` | Done | `MonsterBodyHit` | 3D (`78`) | **Overhaul Aktif**: Hentakan berat untuk Melee/Shotgun (`9117970193`) & tembusan kulit ringan kering untuk `SMG`/`Pistol` (`9113534372`, `9119313397`). |
| `[x]` | Done | `MonsterPartTear` & `PartTearHeavy` | 3D (`135`) | **Batch 1 Aktif**: Pelat scrap armor rontok terlempar (`9116547480`, `9116546594`). |
| `[x]` | Done | `MonsterWeakpointCrit` | 3D (`95`) | **Batch 1 Aktif**: Sengatan pecah `SpineCore`/`ReactorCore` `2.5x` Crit (`9119991930` seek `0.28s` + `9113636490`). |
| `[x]` | Done | `MonsterAcidDetonate` | 3D (`135`) | **Batch 1 Aktif**: Ledakan basah `AcidSac` + cipratan korosif AOE (`9119991629` + `9119559518` + `9118612665`). |
| `[x]` | Done | `MonsterAcidSpit` & `MonsterAcidSplash` | 3D (`95`) | **Batch 1 Aktif**: Semburan proyektil asam (`9119991930` seek `0.28s`) & cipratan tanah (`9119991629`). |
| `[x]` | Done | `MonsterLegCripple` | 3D (`95`) | **Batch 1 Aktif**: Putus urat `LegTendon` + tubuh ambruk (`9113542363` + `9118612665`). |
| `[x]` | Done | `MonsterCarve` | 3D (`48`) | **Batch 1 Aktif**: Sayatan pisau & tarikan urat bangkai `Hunt_CarveMonster` (`9114485293` + `9125467298`). |

### 5.2 Spesies Bio-Scrap (`StalkerHound` & `ArmoredBehemoth`)

| Status | Prio | Key `SoundAssets.Ids` | Tipe | Catatan & Asset ID |
| :---: | :---: | --- | :---: | --- |
| `[x]` | Done | `HoundAggro` | 3D (`95`) | **Batch 1 Aktif**: Geraman agresif serigala mutan saat mengunci target (`9120788137` seek `0.12s`). |
| `[x]` | Done | `HoundTelegraphMelee` & `TelegraphSpit` | 3D (`95`) | **Batch 1 Aktif**: Geraman terkam (`9120788992` seek `0.55s`) & semburan asam (`9120788992` + `9119991930`). |
| `[x]` | Done | `HoundBiteSnap` & `HoundTeethSnap` | 3D (`95`) | **Batch 1 Aktif**: Katupan rahang bertaring saat menerkam `Lunging` (`9125467298`, `9119055432`). |
| `[x]` | Done | `HoundFootstepFront` & `Rear` | 3D (`46`) | **Batch 1 Aktif**: Tapak cakar `StalkerHound` di `MonsterAnimClient` (`9125467584`, `9125467704`). |
| `[x]` | Done | `HoundDeath` | 3D (`95`) | **Batch 1 Aktif**: Lenguhan mati + jatuhnya rusuk besi (`9120788137` + `9116547480`). |
| `[x]` | Done | `BehemothAggro` & `BehemothBellow` | 3D (`135`) | **Batch 1 Aktif**: Raungan beruang/banteng raksasa jarak jauh (`9117733732`, `9113627540`). |
| `[x]` | Done | `BehemothTelegraphMelee/Charge/Spit` | 3D (`135`) | **Batch 1 Aktif**: Raungan berdiri 2 kaki (`9117733910`), garukan tanah (`9113630137` + `9118617342`), & geraman asam (`9113636490`). |
| `[x]` | Done | `BehemothGroundSlam` | 3D (`135`) | **Batch 1 Aktif**: Dentuman bumi retak AOE `11.2` stud (`9118612665` + `9116546594`). |
| `[x]` | Done | `BehemothHornImpact` | 3D (`135`) | **Batch 1 Aktif**: Tabrakan tanduk ram besi saat `Charge` mengenai pemain (`9116546594` + `9113636491`). |
| `[x]` | Done | `BehemothFootstepHeavy` & `ArmorClank` | 3D (`72`) | **Batch 1 Aktif**: Hentakan berat + derit pelat siege di `MonsterAnimClient` (`9125965053`, `9125682925`). |
| `[x]` | Done | `BehemothDeath` | 3D (`135`) | **Batch 1 Aktif**: Raungan tumbang kolosus + guncangan tanah (`9113980319` + `9118612665`). |
| `[ ]` | P2 | `Hound_Idle_Sniff` & `Behemoth_Idle_Breath` | 3D One-Shot | Suara jeda patroli santai (`Sniff` / `HeavyScan`). |
| `[x]` | Done | `LootScrapGrab` & `LootScrapDropA/B` | 3D (`44`/`68`) | **Batch 2 Aktif**: Pelat armor jatuh ke tanah & dipungut `Hunt_PickUpDrop` (`9116760774`, `9116755129`, `9113759193`). |
| `[ ]` | P2 | `Monster_Core_ExposedHum` | 3D Loop | Dengung panas jantung reaktor terbuka setelah pelat pelindung hancur. |

---

## 6. Medis, Trauma 15-Limb, Downed & Limb Reattach (`SG_Vitals` - Batch 2 P1 AKTIF)

| Status | Prio | Key `SoundAssets.Ids` / Fungsi | Tipe | Durasi | Catatan & Asset ID |
| :---: | :---: | --- | :---: | ---: | --- |
| `[x]` | Done | `MedGauzeTearA/B` & `MedClothCinch` | 3D (`44`) | `1.60s` | **Batch 2 Aktif**: 4-beat lilitan kasa `Med_ApplyBandage` `[H]` + Frame-0 Dodge cut (`9113827551`, `9113827415`, `9113836933`). |
| `[x]` | Done | `MedSplintWood` & `MedVelcroStrapA/B` | 3D (`44`) | `2.00s` | **Batch 2 Aktif**: 4-beat pasang kayu bidai & sabuk `Med_ApplySplint` `[G]` (`9125407240`, `9113826891`, `9113826866`). |
| `[x]` | Done | `MedCaseLatch`, `MedZipperFast`, `MedAutoinjectStim` | 3D (`44`) | `2.40s` | **Batch 2 Aktif**: 4-beat buka kotak + autoinjector `Med_UseMedkit` `[J]` (`9125700984`, `9121004042`, `76630444692350`). |
| `[x]` | Done | `MedAirBurstShort` (`PlayMedicalComplete`) | 2D/3D (`44`) | `0.55s` | **Batch 2 Aktif**: Embusan lega halus saat perawatan medis tuntas tanpa cancel (`9113418284` + `9113585960`). |
| `[ ]` | P2 | `Med_ShelterStation_Refill` | 3D One-Shot | `0.65s` | Bunyi stok perban/splint/medkit terisi penuh di meja `SafeShelter`. |
| `[x]` | Done | `TraumaBoneFracture` (`PlayLimbFracture`) | 3D (`78`) | `0.95s` | **Overhaul Aktif**: Patah tulang tajam saat limb masuk `Broken` akibat Melee/Shotgun/jatuh (`9113542694` + `9113542363`; ditekan pada tembakan ringan `BlockSMG`/`BlockPistol`). |
| `[x]` | Done | `TraumaCartilageRip` (`PlayLiveDismemberRip`) | 3D (`78`) | `1.15s` | **Batch 2 Aktif**: Robekan kartilago & tulang saat anggota badan putus live (`9113734636` + `9119559518`). |
| `[ ]` | P2 | `Trauma_ArterialBleed_Pulse` | 2D One-Shot | `0.40s` | Denyut basah lirih saat karakter mengalami pendarahan arteri berat. |
| `[ ]` | P2 | `Trauma_Tinnitus_EarRing` | 2D One-Shot | `1.80s` | Denging telinga tipis pasca terkena ledakan `AcidSac` atau `GroundSlam` dekat. |
| `[x]` | Done | `DownedEkgFlatline` (`PlayDownedCollapse`) | 2D/3D (`44`) | `1.50s` | **Overhaul Aktif**: Nada monitor medis **EKG Flatline** bersih (`172905796`) saat jatuh `Crawl` / `AgonyCurl` dengan pemutusan total seluruh suara napas/detak jantung selama Downed. |
| `[x]` | Done | `MedSurgicalStapler` (`SetCharacterLoopAction` `"Revive"`) | 3D (`44`) | `1.80s` | **Batch 2 Aktif**: Loop stapler & kompresi dada `Downed_ReviveKneel` (`9113075730` + `9113836933`). |
| `[x]` | Done | `PlayReviveSuccessGasp` | 3D (`44`) | `0.55s` | **Overhaul Aktif**: Foley gear bangkit + pelepas tekanan medis saat sadar dari Downed tanpa napas berlebihan (`9113418284` + `9113241615`). |
| `[x]` | Done | `FoleySatchelRummageA/B` & `FoleyCoinsPouch` | 3D (`44`) | `1.80s` | **Batch 2 Aktif**: Loop geledah tas selama `Rob` + tarikan kantong koin saat tuntas (`9113241615`, `9113242193`, `9113849162`). |
| `[x]` | Done | `PlaySeveredLimbPickup` | 3D (`44`) | `0.50s` | **Batch 2 Aktif**: Memungut potongan tangan/kaki di lantai (`9113468621` + `9119560180`). |
| `[x]` | Done | `MedPneumaticSnap` (`PlayLimbReattachSnap`) | 3D (`78`) | `0.65s` | **Batch 2 Aktif**: Loop stapler selama tahan `[E]` + kuncian tulang saat `Reattached` (`9117052450` + `9113075730` + `9113542694`). |
| `[ ]` | P2 | `Limb_UI_SlotSnap` | 2D One-Shot | `0.18s` | Klik halus pada antarmuka `LimbReattachClient` saat memilih sambungan sendi. |

---

## 7. Active Ragdoll, Euphoria Physics & Locomotion Foley (`Batch 3 - P2`)

| Status | Prio | Key SFX | Tipe | Durasi | Karakter Suara yang Dibutuhkan |
| :---: | :---: | --- | :---: | ---: | --- |
| `[ ]` | P2 | `Ragdoll_BodySlam_Light` & `Heavy` | 3D One-Shot | `0.55s` | Jatuh ringan (`Stumble`) vs hantaman keras badan ragdoll (`FullRagdoll`). |
| `[ ]` | P2 | `Ragdoll_WallBrace_HandSlap` | 3D One-Shot | `0.25s` | Telapak tangan menepuk tembok saat **Euphoria Wall Brace** menahan badan. |
| `[ ]` | P2 | `Ragdoll_Wakeup_ClothRustle` | 3D One-Shot | `0.60s` | Gesekan pakaian & gear saat karakter bangkit berdiri dari lantai (`FloorWakeup`). |
| `[ ]` | P2 | `Carry_HoistShoulder` & `Carry_DropBody` | 3D One-Shot | `0.60s` | Mengangkat tubuh korban ke bahu (`0.7s`) & menurunkannya ke tanah. |
| `[ ]` | P2 | `Foley_Crawl_Drag` & `Foley_Limp_Scuff` | 3D One-Shot | `0.45s` | Seretan badan merangkak (`Crawl`) & seretan sepatu pincang (`Limp`). |
| `[ ]` | P2 | `Footstep_DirtGravel / Metal / Stone / Grass` | 3D One-Shot | `0.22s` | Langkah sepatu bot karakter berdasarkan material lantai. |

---

## 8. Crime, Bounty, Mastery, UI & World Ambience (`Batch 3 - P2/P3`)

| Status | Prio | Key SFX | Tipe | Durasi | Lokasi / Fitur Terkait |
| :---: | :---: | --- | :---: | ---: | --- |
| `[ ]` | P2 | `Crime_WitnessSpotted` & `ReportSubmitted` | 2D One-Shot | `0.65s` | Nada saksi melihat kejahatan (`WitnessAlert`) & pelaporan ke penjaga. |
| `[ ]` | P2 | `Crime_Watchtower_AlarmHorn` | 3D One-Shot | `2.20s` | Klakson/sirine mekanik pos jaga `WatchtowerPost`. |
| `[ ]` | P2 | `Crime_WantedLevel_Up` & `Cleared` | 2D One-Shot | `1.10s` | Dentuman drum Wanted naik (`1-3`) & nada reda saat Wanted hilang. |
| `[ ]` | P2 | `Economy_GoldGain_Coins` & `GoldLost_Pouch` | 2D One-Shot | `0.50s` | Gemerincing koin Gold masuk vs kantong koin ditarik saat dirampok. |
| `[ ]` | P2 | `Mastery_XpTick`, `LevelUp_Sting`, `PerkEquip` | 2D One-Shot | `1.20s` | Progres XP, level-up chord frontier, & klik pasang perk di `SafeShelter`. |
| `[ ]` | P2 | `UI_RadialWheel_Open`, `HoverTick`, `HoldLoop` | 2D (`SG_UI`) | `0.20s` | Roda interaksi korban Downed & nada progres `Hold E`. |
| `[ ]` | P2 | `UI_DuelLockOn`, `ActionBlocked`, `Toast` | 2D (`SG_UI`) | `0.25s` | Lock-On Duel, item habis/cooldown, & notifikasi `SurvivalToast`. |
| `[ ]` | P2 | `Zone_Enter_SafeShelter` & `LawlessWarning` | 2D (`SG_UI`) | `1.60s` | Sting transisi masuk `SafeShelter` vs zona bahaya `Ring 2 / 3`. |
| `[ ]` | P2 | `Amb_SafeShelter / Ring1 / Ring2 / Ring3` | 2D (`SG_Ambience`) | `30.0s` | Loop atmosfer angin & suasana spesifik tiap zona. |
| `[ ]` | P2 | `Prop_IronWallGate / Watchtower / Campfire` | 3D (`SG_Ambience`) | `10.0s` | Derit gerbang baja, dengung trafo lampu sorot, & api unggun `SmugglerCamp`. |
| `[ ]` | P3 | `Fase 3 Weapons, ArtisanForge & Ring3ApexBoss` | 3D One-Shot | `1.50s` | Cadangan audio untuk konten masa depan Fase 3. |
