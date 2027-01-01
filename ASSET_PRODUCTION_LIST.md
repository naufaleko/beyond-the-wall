# Asset Production List (3D Models & Animations)

Daftar lengkap aset **3D Model** dan **Animasi** untuk proyek *Beyond the Wall* berdasarkan kode aktual di repo (`WeaponAssets.luau`, `PbrSurfaceAppearances.model.json`, `CloudModelLoader.luau`, `WeaponAnimations.luau`, `WeaponConfig.luau`, `MeleeConfig.luau`, `MonsterConfig.luau`, `MedicalConfig.luau`, `DuelConfig.luau`, `HighwayBuilderService.luau`, `JakartaCityPopulator.luau`, `VehicleConfig.luau`, dan `SandboxWorldBuilder.luau`).

> Prompt **Nano Banana 3** dan spesifikasi **Blender 5.2 (`bpy`)** untuk seluruh aset 3D non-senjata (bangunan, tembok, tol, koridor, jembatan, props, kendaraan, vegetasi, batuan, gear medis, dummy, outfit NPC, dan reruntuhan Ring 3) tersedia di [docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md](docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md) dan [docs/JAKARTA_CORRIDOR_BPY_SPEC.md](docs/JAKARTA_CORRIDOR_BPY_SPEC.md).

Legenda Prioritas:
- **P0**: Paling berdampak langsung ke visual & rasa main saat ini (masih pakai balok / prosedural).
- **P1**: Melengkapi sistem combat & survival yang sudah aktif di game.
- **P2**: Poles kualitas animasi dunia, NPC, dan environment.
- **P3**: Persiapan Fase 3+ (crafting, satchel, Ring 3 Apex).

---

## Ringkasan Progres Aset

| Kategori | Sudah Jadi | Belum Dibuat | Catatan |
| --- | ---: | ---: | --- |
| **3D Model Senjata** | 9 mesh unik di `WeaponAssets.luau` (`HeavySniper` terpisah) | 7 kandidat firearm + aksesori mag/ammo | `ScrapCleaverBlade`, `TacticalHatchet`, `TacticalCombatKnife`, `ScrapGreatHammer`, `ServicePistol9mm`/`BlockPistol`, `BlockShotgun`, `BlockSMG`, `FrontierRifle` terdaftar di `WeaponAssets.luau` |
| **3D Model Monster + Komponen** | 6 spesies (incl. `NocturnalAlphaHound` alias) + 6 carve drop | 0 P0/P1 | `StalkerHound`, `ArmoredBehemoth`, `RukoLurker`, `CiliwungCrawler`, `WendigoWalker`, `CinderGoliath` + 1K 5-map PBR (incl. Emissive) |
| **3D Model Item Medis & Gear** | 3 | 0 P1 (+2 Fase 3) | `Bandage`, `Splint`, `FieldMedkit` aktif di tangan & meja Safe Shelter |
| **3D Model NPC & Props Karakter** | 3 (`DuelTestDummy`, `BanditHeadMask`, `BanditChestRig`) | 4 (P2/P3 outfits) | Batch 8 Bandit Scavenger (`BanditHeadMask` & `BanditChestRig`) sudah di `WeaponAssets.luau` |
| **3D Model Environment, Tol, Koridor & Kendaraan** | 69+ mesh (incl. Sculta V2/V3/V4, Batch 9 Tol JORR, Batch 10 Koridor 6-Site, Batch 12-13 Kendaraan) + 7 Terrain PBR MaterialVariants | 1+ (`GroundZero_Ruins` P3) | Terrain 1:1 Jaksel + Ciliwung (`8,192 x 8,192` stud), Batch 9 (`10` modul), Batch 10 (`7` modul), Batch 11 (`21` map Terrain PBR), `Pickup4x4_Hilux` & `LootTrailer`; detail prompt & spec di [docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md](docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md) |
| **Animasi R15 (Blender)** | 91 key di source (83 di manifest + 8 crouch/prone terpisah) + 9 `GS_Duel*` | 3 clip (P2 opsional) + sisa pose sheet senjata spesial | Lihat [ANIMS_ASSET_LIST.md](ANIMS_ASSET_LIST.md) |
| **Animasi Monster (Skinned Rig)** | 0 | 24 clip (opsional) | Saat ini digerakkan prosedural via `MonsterRigBuilder.ApplyPose` |

---

## BAGIAN 1: DAFTAR 3D MODEL

### 1.1 Senjata (Weapons)

Auto-loader template sudah aktif di `WeaponAssets.luau`, `PbrSurfaceAppearances.model.json`, `CloudModelLoader.luau`, `MeleeService.luau`, & `PistolService.luau` (skala Blender `.glb` + **1024x1024 4-Map `SurfaceAppearance` PBR (`ColorMap` + `NormalMap` + `MetalnessMap` + `RoughnessMap`)** tanpa `SmoothPlastic`, tanpa `Motor6D`, tempel ke `Handle` via `WeldConstraint`).

| Status | Prio | Nama Aset / Key | Tipe | Spesifikasi Teknis & Hook Kode |
| :---: | :---: | --- | --- | --- |
| `[x]` | Done | `ScrapCleaverBlade` | Melee Blade | **Sudah jadi** (`AssetId: 96378223391388`, 1K 4-Map PBR `ScrapCleaverBlade`, `BladeLengthStuds = 3.0`). |
| `[x]` | Done | `TacticalHatchet` | Melee Axe | **Sudah jadi** (`AssetId: 126202388559848`, 1K 4-Map PBR `TacticalHatchet`). |
| `[x]` | Done | `TacticalCombatKnife` (`ScrapCombatKnife`) | Melee Knife | **Sudah jadi** (`AssetId: 123426510803531`, 1K 4-Map PBR `TacticalCombatKnife`). |
| `[x]` | Done | `ScrapGreatHammer` | Melee Heavy | **Sudah jadi** (`AssetId: 74135745250975`, 1K 4-Map PBR `ScrapGreatHammer`). |
| `[x]` | Done | `ServicePistol9mm` / `BlockPistol` | Firearm (Pistol) | **Sudah jadi** (`AssetId: 90104122073451`, 1K 4-Map PBR `ServicePistol9mm`, `BlockPistol` kini mengarah ke ID ini di `WeaponAssets.luau`). |
| `[x]` | Done | `BlockShotgun` | Firearm (Shotgun) | **Sudah jadi** (`AssetId: 131789510234403`, 1K 4-Map PBR `Firearms`, `MuzzlePoint` di `(0, 0.59, -3.44)`). |
| `[x]` | Done | `BlockSMG` | Firearm (SMG) | **Sudah jadi** (`AssetId: 110322293730882`, 1K 4-Map PBR `Firearms`, `MuzzlePoint` di `(0, 0.54, -2.04)`). |
| `[x]` | Done | `FrontierRifle` | Firearm (.308 / Heavy) | **Sudah jadi** (`AssetId: 77688601597528`, 1K 4-Map PBR `Firearms`, kapasitas magasin gameplay: 8). |
| `[x]` | Done | `HeavySniper` (`APEX .50 BMG`) | Firearm (Anti-Materiel Sniper) | **Tercatat selesai** (`AssetId: 102367050872810`, 1K 4-Map PBR `Firearms`, `TearPower = 98`, `MuzzlePoint` di `(0, 0.53, -3.56)`; cek sinkronisasi key `HeavySniper` di `WeaponAssets.luau` bila dibutuhkan loader). |

#### Ekspansi Firearm: Pool Ammo, Kandidat Model, dan Aksesori

Empat pool ammo di bawah ini berasal dari `BackpackConfig.AmmoTypesOrder`. Nilai reserve cap bukan jumlah amunisi awal. Keempat reserve awal saat ini `0`.

| Pool kode | Kaliber yang ditampilkan | Reserve cap | Weapon gameplay saat ini | Status model |
| --- | --- | ---: | --- | --- |
| `Light` | `.45 ACP / 9mm` | 48 | `BlockPistol` (12 butir), `BlockSMG` (28 butir) | Dua model firearm Done; model magasin lepas belum dibuat sebagai mesh khusus. |
| `Shell` | `12ga` | 16 | `BlockShotgun` (6 shell, isi satu per satu) | Shotgun Done; reload memakai shell, bukan magasin lepas. |
| `Heavy` | `.308` | 15 | `FrontierRifle` (8 butir) | Gameplay aktif; model firearm khusus masih pending. |
| `AntiMateriel` | `.50 BMG` | 10 | `HeavySniper` (5 butir) | Model firearm Done; model magasin lepas belum dibuat sebagai mesh khusus. |

Nama pada tabel kandidat adalah nama kerja untuk produksi aset. Semuanya berstatus proposal sampai weapon ID, statistik, crafting, dan integrasi gameplay disetujui. Jangan menambahkannya sebagai senjata aktif atau mengarang AssetId.

| Status | Pool ammo | Nama kerja model | Arah bentuk dan komponen utama |
| --- | --- | --- | --- |
| `[ ]` Proposal | `Light` | `ServicePistol9mm` | Pistol 9mm kompak dengan magasin detachable; jadi pasangan visual 9mm untuk `BlockPistol` .45. |
| `[ ]` Proposal | `Light` | `LightCarbine9mm` | Karabin 9mm dengan stock pendek, handguard, dan magasin detachable. |
| `[ ]` Proposal | `Light` | `LeverCarbine45` | Karabin .45 dengan lever, receiver terbuka, dan magasin internal atau tabung. |
| `[ ]` Proposal | `Shell` | `AutoShotgun12` | Shotgun semi-otomatis 12ga dengan magasin box detachable. Perlu reload magasin yang berbeda dari reload shell `BlockShotgun`. |
| `[ ]` Proposal | `Shell` | `DoubleBarrel12` | Shotgun dua laras dengan mekanisme break-action dan dua shell yang terlihat saat dibuka. |
| `[ ]` Proposal | `Heavy` | `BattleRifle308` | Rifle .308 dengan receiver berat dan magasin box detachable. Fire mode dan statistik menunggu desain gameplay. |
| `[ ]` Proposal | `Heavy` | `ScrapMarksmanRifle` | Kandidat P3 yang sudah tercatat di daftar utama; konfigurasi dan bentuk akhir belum dipilih. |
| `[ ]` Proposal | `AntiMateriel` | `Bullpup50BMG` | Kandidat .50 BMG dengan layout bullpup, bipod ringkas, dan magasin box. Tetap memakai pool `AntiMateriel`. |

##### Daftar Aset Magazine dan Amunisi

Model senjata yang selesai memiliki magasin terpasang sebagai bagian dari mesh. Reload saat ini masih menjatuhkan magasin dan casing berbasis `Part` di `PistolClient`; aset di bawah ini adalah mesh visual khusus yang belum terhubung ke runtime.

| Status | Aset yang direncanakan | Pool / pemakaian | Catatan produksi |
| --- | --- | --- | --- |
| `[ ]` | `Mag_Light_Pistol45_12` | `Light`, `BlockPistol` | Magasin lepas 12 butir untuk animasi reload dan drop. |
| `[ ]` | `Mag_Light_SMG9_28` | `Light`, `BlockSMG` | Magasin lengkung 28 butir; cocokkan siluet dengan magasin yang menempel pada model SMG. |
| `[ ]` | `Mag_Heavy308_8` | `Heavy`, `FrontierRifle` | Magasin lepas 8 butir; samakan ukuran dengan magwell dan titik drop di tool. |
| `[ ]` | `Mag_AntiMateriel50BMG_5` | `AntiMateriel`, `HeavySniper` | Magasin box lepas 5 butir; samakan bentuk dengan model HeavySniper yang sudah ada. |
| `[ ]` | `Shell_12GA_Live` dan `Shell_12GA_Spent` | `Shell` | Shell hidup untuk visual reload, hull kosong untuk ejection. Shotgun pump tetap memuat shell satu per satu. |
| `[ ]` | `Cartridge_45ACP` dan `Casing_45ACP` | `Light` | Peluru utuh dan casing kosong, pisahkan agar warna ujung peluru dan material kuningan tidak tertukar. |
| `[ ]` | `Cartridge_9mm` dan `Casing_9mm` | `Light` | Variasi fisik 9mm tetap memakai reserve pool `Light` yang sama. |
| `[ ]` | `Cartridge_308` dan `Casing_308` | `Heavy` | Peluru rifle .308 dan casing ejection. |
| `[ ]` | `Cartridge_50BMG` dan `Casing_50BMG` | `AntiMateriel` | Peluru .50 BMG skala besar dan casing untuk ejection bolt. |
| `[ ]` | `AmmoPack_Light`, `AmmoPack_Shell`, `AmmoPack_Heavy`, `AmmoPack_AntiMateriel` | Keempat pool | Paket pickup opsional. Buat hanya setelah bentuk pickup dan hook gameplay diputuskan. |

##### Panduan Membuat Model dengan Blender Python

Gunakan `assets/blender/Firearms/build_firearms_p0.py` sebagai contoh generator procedural yang sudah dipakai. Untuk batch baru, buat script terpisah, misalnya `assets/blender/Firearms/build_firearms_expansion.py`, supaya output Batch 1 tidak tertimpa.

1. Jalankan Blender 5.2 dan Python bawaan Blender. Script model memakai `bpy`, `bmesh`, `mathutils`, `numpy`, serta output yang lokasinya dihitung dari `__file__`.
2. Ikuti skala dan orientasi script lama: 1 Blender unit = 1 stud; origin senjata di pusat grip `Handle`; Blender `+Y` mengarah ke muzzle dan menjadi Roblox `-Z`; Blender `+Z` menjadi Roblox `+Y`. Jangan ubah sumbu tanpa memperbarui transform dan metadata muzzle.
3. Bangun receiver, barrel, stock, sights/optic, foregrip, magazine, ejection port, dan muzzle brake sebagai geometri yang terbaca pada ukuran Roblox. Buat accessory sebagai object terpisah agar magasin dan amunisi bisa diekspor tanpa seluruh senjata.
4. Catat ukuran dalam stud, `MeshOffsetFromHandle`, posisi `MuzzlePoint`, posisi magwell, dan sisi ejection ke file metrics JSON. Pastikan muzzle attachment berada di ujung barrel, bukan di bounding-box center.
5. Pakai keluarga material `Firearms` yang ada. Untuk upload weapon `.glb`, gunakan alur yang sudah teruji: atlas Albedo RGB 512x512 dan Albedo Decal terpisah. Jangan membuat runtime bergantung pada `SurfaceAppearance.ColorMap` atau TexturePack yang tertanam di GLB. Jika membuat peta PBR tambahan, daftarkan sebagai image asset terpisah dan cek loader sebelum dipakai.
6. Ekspor setiap firearm dan accessory sebagai `.glb` terpisah. Simpan `.blend`, metrics JSON, texture source, dan render preview di folder batch yang sama. Gunakan nama stabil yang cocok dengan kandidat asset key.
7. Render contact sheet EEVEE tampak kiri, kanan, atas, 3/4, detail grip, magwell, muzzle, dan perbandingan ukuran. Periksa sendiri hasil render sebelum upload. Jangan upload hasil procedural yang belum dilihat.
8. Setelah mesh lolos pemeriksaan, upload lewat pipeline Open Cloud yang disetujui, catat ID hasil sebenarnya di `WeaponAssets.luau`, lalu uji posisi grip dan muzzle di Roblox Studio. Jangan mengisi ID contoh atau placeholder.

Perintah awal untuk generator referensi:

```powershell
blender --background --python "assets\blender\Firearms\build_firearms_p0.py"
```

Script referensi membuat `BlockPistol.glb`, `BlockShotgun.glb`, `BlockSMG.glb`, `firearms_metrics.json`, render showcase, dan `FirearmsP0.blend`. Generator ekspansi harus menulis output ke folder batch sendiri.

### 1.2 Monster & Destructible Components (Mutated Gore-Beast + Scrap Armor + `Humanoid` Ragdoll)

Rig `Humanoid` 17-part penuh aktif di `MonsterRigBuilder.luau` (`HumanoidRootPart` unanchored via `AlignPosition`/`AlignOrientation` + `LowerTorso` + `UpperTorso` + `Head` + `Tail` + 4 kaki @ 3 segmen `UpperLeg/LowerLeg/Foot` dengan `AnimationConstraint` + `BallSocketConstraint` untuk Stumble, drag kaki pincang, dan FullRagdoll tanpa `Motor6D`).

#### A. `StalkerHound` (Ring 1 Mutated Hellhound + Scrap Rib-Armor, `Scale = 1.0`, `AssetId: 105886955507379`, 1K 4-Map PBR `MutantBeast`)

| Status | Prio | Nama Part / Material ID | Fungsi di Game |
| :---: | :---: | --- | --- |
| `[x]` | Done | `StalkerHound` 17-Part `Humanoid` Base Rig (`UpperTorso`, `LowerTorso`, `Head` + `OpticVisor`, `Tail`, 4x `UpperLeg/LowerLeg/Foot`) | **Sudah jadi** (23-part `.glb`, Mutated Gore-Beast + AJU Stumble & FullRagdoll). |
| `[x]` | Done | `LeftArmorPlate` & `RightArmorPlate` (`HoundChitinPlate_T1`) | **Sudah jadi** (`Comp_LeftArmorPlate` & `Comp_RightArmorPlate` pelat scrap berpaku, copot fisik jadi pickup). |
| `[x]` | Done | `SpineCore` (`WeakpointCore`) | **Sudah jadi** (`Comp_SpineCore`, jantung termal mutasi merah dijepit rebar + `PointLight`). |
| `[x]` | Done | `AcidSac` (`AcidGland_T1`) | **Sudah jadi** (`Comp_AcidSac`, kelenjar bisul asam organik hijau berurat di `LowerTorso`). |
| `[x]` | Done | `LeftLegTendon` & `RightLegTendon` (`StalkerTendon_T1`) | **Sudah jadi** (`Comp_LeftLegTendon` & `Comp_RightLegTendon`, urat Achilles biru; putus = kaki belakang lemas terseret). |
| `[x]` | Done | `StalkerSinew_T1` (Carve Drop Prop) | **Sudah jadi** (`AssetId: 107418664842706`, muncul saat Hold-E Carve bangkai ragdoll Hound). |

#### B. `ArmoredBehemoth` (Ring 2 Mutated Gore-Bull/Rhino + Scrap Siege Armor, `Scale = 1.65`, `AssetId: 92752394775627`, 1K 4-Map PBR `MutantBeast`)

| Status | Prio | Nama Part / Material ID | Fungsi di Game |
| :---: | :---: | --- | --- |
| `[x]` | Done | `ArmoredBehemoth` 17-Part `Humanoid` Base Rig (`UpperTorso`, `LowerTorso`, `Head` + `OpticVisor`, `Tail`, 4x `UpperLeg/LowerLeg/Foot`) | **Sudah jadi** (25-part `.glb`, Mutated Gore-Beast + AJU Stumble & FullRagdoll). |
| `[x]` | Done | `HeadPlate` (`BehemothHornPlate_T2`) | **Sudah jadi** (`Comp_HeadPlate` topeng besi karat menyatu dengan sepasang tanduk tulang mutan & klem rebar). |
| `[x]` | Done | `FrontLeftPlate` & `FrontRightPlate` (`BehemothCarapace_T2`) | **Sudah jadi** (`Comp_FrontLeftPlate` & `Comp_FrontRightPlate` perisai bahu scrap berpaku pelindung `ReactorCore`). |
| `[x]` | Done | `BackPlate` (`BehemothCarapace_T2`) | **Sudah jadi** (`Comp_BackPlate` pelat bunker scrap & duri rebar punggung). |
| `[x]` | Done | `ReactorCore` (`WeakpointCore`) | **Sudah jadi** (`Comp_ReactorCore`, inti jantung-tungku merah di rongga rusuk terbuka). |
| `[x]` | Done | `AcidSac` (`AcidGland_T2`) | **Sudah jadi** (`Comp_AcidSac`, kantung tumor asam hijau raksasa di `LowerTorso`). |
| `[x]` | Done | `LeftLegTendon` & `RightLegTendon` (`BehemothTendon_T2`) | **Sudah jadi** (`Comp_LeftLegTendon` & `Comp_RightLegTendon`, urat hamstring biru; putus = ambruk ragdoll & matikan Charge). |
| `[x]` | Done | `BehemothCoreShard_T2` (Carve Drop Prop) | **Sudah jadi** (`AssetId: 134511696423323`, muncul saat Carve bangkai ragdoll Behemoth). |

#### C. Monster Tambahan & Ring 3 (Sudah di `WeaponAssets.luau`)

> Catatan ID aktual: `StalkerHound` kini di `97788370748354` (juga dipakai `NocturnalAlphaHound`), `ArmoredBehemoth` di `105020996822356`, `StalkerSinew_T1` di `98590049117700`, `BehemothCoreShard_T2` di `137089339572500`.

| Status | Prio | Nama Aset | AssetId | Catatan |
| :---: | :---: | --- | ---: | --- |
| `[x]` | Done | `RukoLurker` | `79811236468443` | 1K 5-Map PBR `RukoLurker` (incl. Emissive). |
| `[x]` | Done | `CiliwungCrawler` | `93963233873830` | 1K 5-Map PBR `CiliwungCrawler` (incl. Emissive). |
| `[x]` | Done | `WendigoWalker` | `133653860321144` | 1K 5-Map PBR `WendigoWalker` (incl. Emissive, tinggi clearance tol `>= 13.5` stud). |
| `[x]` | Done | `CinderGoliath` (`Ring3ApexBoss`) | `136827188118387` | Boss Ring 3 Ground Zero, 1K 5-Map PBR `CinderGoliath` (incl. Emissive). |
| `[x]` | Done | `VocalSac_T1` | `90303018250675` | Carve drop T1 (`MonsterCarveDrops` PBR). |
| `[x]` | Done | `CrawlerBileGland_T2` | `136778105472049` | Carve drop T2 (`MonsterCarveDrops` PBR). |
| `[x]` | Done | `ApexFurnaceCore_T3` | `89473663788344` | Carve drop T3 (`MonsterCarveDrops` PBR). |
| `[x]` | Done | `VolcanicSlagBarrel_T3` | `126605518342029` | Carve drop T3 (`MonsterCarveDrops` PBR). |

### 1.3 Item Medis & Gear Karakter

| Status | Prio | Nama Aset / Key | Catatan & Hook Kode |
| :---: | :---: | --- | --- |
| `[x]` | Done | `Bandage` | **Sudah jadi** (`AssetId: 95335218109194`, 1K 4-Map PBR `MedicalGear`, tampil di tangan saat `[H]` & meja Shelter). |
| `[x]` | Done | `Splint` | **Sudah jadi** (`AssetId: 88011880158375`, 1K 4-Map PBR `MedicalGear`, tampil di tangan saat `[T]` & meja Shelter). |
| `[x]` | Done | `FieldMedkit` | **Sudah jadi** (`AssetId: 85821825489912`, 1K 4-Map PBR `MedicalGear`, tampil di tangan saat `[J]` & meja Shelter). |
| `[ ]` | P3 | `ExpeditionSatchel` | Tas punggung loot untuk Fase 3 (menampung material monster). |
| `[ ]` | P3 | `FocusVisor` | Aksesori kacamata/earpiece taktis untuk Focus Scan `[C]`. |

### 1.4 NPC & Props Karakter

| Status | Prio | Nama Aset | Catatan |
| :---: | :---: | --- | --- |
| `[x]` | Done | `BanditHeadMask` & `BanditChestRig` (Batch 8 Bandit Scavenger) | **Sudah jadi** (`BanditHeadMask = 94700667530004`, `BanditChestRig = 131345744736434`, 1K PBR `FrontierFort`, tempel via `WeldConstraint`). |
| `[ ]` | P2 | `BanditDuelist_Outfit` | Armor scrap/hood/mask berat untuk `Bandit Duelist A` & `B` (`NpcDuelistService.luau`, spec & prompt di `docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md`). |
| `[x]` | Done | `DuelTestDummy` | **Sudah jadi** (`DummyHeadSack = 86258260030137`, `DummyTorsoPad = 97937615008656`, Albedo `131958358030318` + 13 `*_DummyBand` di seluruh 15 limb R15 via `WeldConstraint`, `0 Motor6D`). |
| `[ ]` | P2 | `WatchtowerGuard_Outfit` | Seragam penjaga Ring 1 Watchtower (target Milestone 3 / Paket 1E). |
| `[ ]` | P3 | `OutlawSmuggler_NPC` & `ShelterArtisan_NPC` | Model NPC pedagang/crafter untuk Fase 3 di Smuggler Camp & Safe Shelter. |

### 1.5 Environment & Landmark Map (`SandboxWorldBuilder.luau` & `ZoneConfig.luau`)

| Status | Prio | Nama Aset | Zona | Catatan |
| :---: | :---: | --- | --- | --- |
| `[x]` | Done | Terrain Utama 1:1 Jakarta Selatan & Lembah Ciliwung (`2.3 km x 2.3 km`) + Rock/Cliff Kit | Semua Zona (`8,192 x 8,192` stud) | **Sudah jadi** (DEM Satelit + OSM Overpass + Gaea Swarm `2.3.1.0` hydraulic erosion, `14,205,594` Thin-Shell Smooth Voxel cells + Sungai Ciliwung `Water` + jalan raya `< 11 deg`; `CiliwungCliffWall = 108712069915199`, `TropicalRockOutcrop = 118715919295252`, `CraterBasaltSpire = 115528740980118`, Albedo `131958358030318`). |
| `[x]` | Done | `JakartaRoadSurfaceKit` (Aspal & Marka Jalan Raya Non-Tol) | Semua Zona | **Selesai / Dibuang dari backlog P1 oleh user** (jalan non-tol sudah dirapikan langsung di map). |
| `[x]` | Done | `JakartaRoadCurveKit_R18_VariableRadius` | Semua Zona | **Dibuang dari backlog P1 oleh user** (jalan sudah dirapikan). |
| `[x]` | Done | `JakartaRoadJunctionKit_T_MixedWidth` | Semua Zona | **Dibuang dari backlog P1 oleh user** (jalan sudah dirapikan). |
| `[x]` | Done | `JakartaRoadBridgeDeck_NonToll` | Semua Zona | **Dibuang dari backlog P1 oleh user** (jalan sudah dirapikan). |
| `[x]` | Done | `JakartaRoadSurfaceKit_NarrowLocalRoad` | Semua Zona | **Dibuang dari backlog P1 oleh user** (jalan sudah dirapikan). |
| `[x]` | Done | `IronWallGate`, `IronWall_Segment` & `IronWall_CornerBastion` | Safe Shelter / Ring 1 | **Sudah jadi** (`IronWallGate = 103633704192120`, `IronWall_Segment = 92371916775105`, `IronWall_CornerBastion = 128346755122572`, Albedo `79381155418985`, benteng perimeter baja modular tertutup penuh). |
| `[x]` | Done | `WatchtowerPost_Gate` | Ring 1 | **Sudah jadi** (`AssetId: 107662259127131`, Albedo `79381155418985`, rangka baja + lampu sorot + tag `WatchtowerPost`). |
| `[x]` | Done | `ShelterMedicalStation` & `PerkBench` | Safe Shelter | **Sudah jadi** (`ShelterMedicalStation = 128261255822867` + `ProximityPrompt` restock gratis `6/4/2` & display 3D medis; `PerkBench = 95997060551902` + `ProximityPrompt` pembuka panel Mastery & Perks, Albedo `79381155418985`). |
| `[x]` | Done | `ConvoyDropOffBoard` (5 Stasiun Fast-Deploy POI) | Semua Zona | **Sudah jadi** (`AssetId: 100940582989302`, Albedo `79381155418985`, aktif di 5 titik POI dengan `RequestStreamAroundAsync` sebelum kendaraan Tactical Truck dibangun). |
| `[x]` | Done | Jembatan 3D Sungai Ciliwung (`CiliwungHighwayBridge` v2 & `CondetSuspensionFootbridge`) | Ring 1, Ring 2 & Smuggler Camp | **Sudah jadi** (`CiliwungHighwayBridge = 130259533459908` Sculta v2 3-MeshPart Asphalt/Concrete/Steel + PBR sendiri; `CondetSuspensionFootbridge = 99754656289019`). |
| `[x]` | Done | Koridor Gedung TB Simatupang (`SimatupangGlassTower`, `SimatupangMidOffice` + Varian V2/V3) | Ring 1 & Ring 2 | **Sudah jadi** (`SimatupangGlassTower = 71349412867628`, `V2 = 105166652462363`, `V3 = 78037929163942`; `SimatupangMidOffice = 129753706119644`, `V2 = 72381165267908`, `V3 = 103141284475312`; 1K 4-Map PBR `JakartaHighrise`). |
| `[x]` | Done | Gantry Jalan Tol & Cover Kendaraan Jakarta (`JakartaHighwaySignGantry`, `WreckedTacticalPickup`, `WreckedJakartaMinibus`, `JakartaJerseyBarrier` - Batch 2A) | Ring 1 & Ring 2 | **Sudah jadi** (`JakartaHighwaySignGantry = 99001475531636` x12 rambu hijau Jasa Marga/JORR, `WreckedTacticalPickup = 131931789775869` x38, `WreckedJakartaMinibus = 110397508869869` x34 Angkot Jaksel biru muda, `JakartaJerseyBarrier = 90786929393289` x72; 1K 4-Map PBR `JakartaInfrastructure`). |
| `[x]` | Done | Ruko Raya Pasar Minggu, Rumah Kampung Jebol & Portal Gang (Base + Varian V2/V3/V4 - Batch 2B) | Ring 1 & Ring 2 Villages | **Sudah jadi** (`RukoRollingDoor_Enterable = 116043711431226`, `RukoRowBlock_Closed = 108749544253324`, `Ruko_V2 = 90824441620965`, `KampungHouse_Breached = 102815002260223`, `KampungClusterBlock = 137176915368797`, `KampungHouse_V2 = 131186302245924`, `KampungHouse_V3 = 80156714004018`, `KampungHouse_V4 = 115272734952326`, `JakartaKampungPortal = 86197696123278`; 1K 4-Map PBR `JakartaKampungRuko`). |
| `[x]` | Done | `SmugglerCamp` Ciliwung Set, Vegetasi Pohon/Semak Tropis (Base + V2/V3/V4) & `Ring3ScorchedShell` (Batch 2C) | Smuggler Camp, Semua Zona & Ring 3 | **Sudah jadi** (`SmugglerTarpCanopy = 89417245359070`, `ContrabandCrateStack = 115196139430128`, `BurningOilDrum = 97815382350296`, `OutlawBountyBoard = 140359348929290`, `TropicalBanyanTree = 134326269089309`, `TropicalBanyanTree_V2 = 134808427395984`, `TropicalTrembesi_V3 = 125836964921517`, `TropicalKapokPalm_V4 = 106377208793199`, `TropicalUnderbrushCluster = 95775244765429`, `V2 = 89531969425925`, `V3 = 131986328396010`, `V4 = 115919148803055`, & `Ring3ScorchedShell = 122913512236565`; 1K 4-Map PBR `JakartaFoliageAndCamp`). |
| `[x]` | Done | **Batch 9**: Modul Jalan Tol TB Simatupang JORR (`JakartaTollway` 1K 4-Map PBR) | Koridor JORR | **Sudah jadi** (`TollwayDeck_Straight32 = 74118574926625`, `TollwayElevated_PierT = 99316619201219`, `TollwayRetainingWall_32 = 125264369255588`, `TollwaySoundBarrier_16 = 136445377718074`, `TollwayTwinLamp_PJU = 103435409589323`, `TollwayGuardrail_WBeam16 = 94071338172119`, `TollwayTollGate_GTO = 76197229499459`, `TollwayPedestrianJPO_Bridge = 120933143500570`, `TollwayVMS_Gantry = 123567028203559`, `TollwayKM_Post = 70401051785416`). |
| `[x]` | Done | **Batch 10**: Modul Struktur Koridor Jakarta Selatan 6-Site (`JakartaTollway` 1:1 Stud Scale) | Underpass, Jembatan & Flyover | **Sudah jadi** (`UnderpassPortal_TwinChevron = 104531086582981`, `TrenchWall_CurvedPrecast32 = 105812263329341`, `TunnelBox_Interior32 = 94353359781740`, `CiliwungBridge_Parapet32 = 139733268272704`, `Overpass_CrossGirder_TPier = 78155967773539`, `TapalKuda_CurvedRamp_Seg = 88707236291061`, `TollwayMedian_DualJersey32 = 119613438008293`). |
| `[x]` | Done | **Batch 11**: 1K Seamless Terrain PBR Overrides (`MaterialVariants`) | Semua Zona | **Sudah jadi** (7 material x 3 map = 21 map: `Grass`, `LeafyGrass`, `Ground`, `Rock`, `Basalt`, `Mud`, `CrackedLava`). |
| `[x]` | Done | **Batch 12**: `Pickup4x4_Hilux` (Kendaraan Aktif 4-Seater) | Semua Zona (Dev/Authorized) | **Sudah jadi** (`Pickup4x4_Body = 80192770743006`, `Pickup4x4_Wheel = 121883842749360`, 1K 4-Map PBR `Pickup4x4_Hilux`). |
| `[x]` | Done | **Batch 13**: `LootTrailer` (Trailer Kargo 2-Roda) | Semua Zona (Dev/Authorized) | **Sudah jadi** (`LootTrailer_Body = 122395558665106`, `LootTrailer_Wheel = 82071339920239`, 1K 4-Map PBR `LootTrailer`). |
| `[ ]` | P3 | `GroundZero_Ruins` (Kawah, Pilar Beton Retak, Hazard) | Ring 3 Ground Zero | Arena boss Apex (`CinderGoliath`). Prompt & spec kit 4-modul di `docs/WORLD_ASSETS_NANO_BANANA_BPY_SPECS.md`. |
| `[x]` | Done | `ArtisanWorkbench` & `SalvageCrate` (Survival Horror Batch 2) | Safe Shelter, Smuggler Camp & Semua Zona | **Sudah jadi** (`ArtisanWorkbench = 81241047408698`, `SalvageCrate = 79749705776695`; 1K 4-Map PBR `FrontierFort`, meja las senjata & peti scouting `[C]`). |

---

## BAGIAN 2: DAFTAR ANIMASI

### 2.1 Animasi R15 yang SUDAH ADA (Referensi di `WeaponAnimations.luau`)

83 clip Batch 1-4 tercatat di `manifest_animations.json`. Ada 8 clip crouch/prone tambahan dengan ID di `crouch_prone_ids.json` dan key di `WeaponAnimations.luau`, sehingga total source berisi 91 key. Delapan ID tersebut belum disalin ke manifest utama. Daftar lengkap dan backlog ada di [ANIMS_ASSET_LIST.md](ANIMS_ASSET_LIST.md).

- `[x]` **Melee Stance (2)**: `Melee_IdleGuard` (R+L), `Melee_RunSprint` (R+L)
- `[x]` **Free-Flow Melee (7)**: `FreeFlow_Slash_1`, `FreeFlow_Slash_2`, `FreeFlow_Slash_3`, `FreeFlow_RunningSlash`, `FreeFlow_JumpPlunge`, `FreeFlow_HeavySlam`, `FreeFlow_HeavyWhirlwind` (semua R+L)
- `[x]` **Duel Guards (3)**: `DuelGuard_Top`, `DuelGuard_Left`, `DuelGuard_Right` (semua R+L)
- `[x]` **Duel Attacks (12)**: `DuelAttack_{Top,Left,Right}_{1,2,3,Heavy}` (semua R+L)
- `[x]` **Duel Riposte (2)**: `DuelRiposte_Light`, `DuelRiposte_Heavy` (R+L)
- `[x]` **Duel Reactions (3)**: `DuelReact_BlockRecoil`, `DuelReact_ParryDeflect`, `DuelReact_ParriedStagger` (R+L)
- `[x]` **Dodge Stage 1 (4)**: `DuelDodge_Left`, `DuelDodge_Right`, `DuelDodge_Back`, `DuelDodge_Forward`
- `[x]` **Dodge Stage 2 Roll/Dive (4)**: `DodgeRoll_Left`, `DodgeRoll_Right`, `DodgeRoll_Forward`, `DodgeRoll_Back`
- `[x]` **Finishers (8)**: `Finisher_BladeDecap` (R+L), `Finisher_BladeImpale` (R+L), `Finisher_BladeTripleSlash` (R+L), `Finisher_BladeGuillotine` (R+L), `Finisher_BladePommelCleave` (R+L), `Finisher_UnarmedDoubleStomp`, `Finisher_UnarmedPuntKick`, `Finisher_GunExec` (R+L)
- `[x]` **Firearms R15 Batch 3A (10)**: `Pistol_{IdleAim,FireRecoil,Reload}`, `Shotgun_{IdleAim,FirePump,Reload}`, `SMG_{IdleAim,FireRecoil,Reload}`, `Gun_EquipDraw`
- `[x]` **Survival, Medical, Downed & Hunt Batch 3B P1 (7)**: `Hunt_FocusScanPulse`, `Hunt_PickUpDrop`, `Hunt_CarveMonster`, `Med_ApplyBandage`, `Med_ApplySplint`, `Med_UseMedkit`, `Downed_ReviveKneel`
- `[x]` **Survival, Carry, Reattach & Combat Polish Batch 3B P2 (8)**: `Downed_RobSearch`, `Carry_PickUp` (R+L), `Carry_WalkLoop` (R+L), `Limb_ReattachSelf` (R+L), `Limb_ReattachAlly`, `Melee_HandSwap_RtoL`, `Melee_HandSwap_LtoR`, `Duel_ShieldBreakStumble` (R+L)
- `[x]` **Full Hybrid ALS v4 Locomotion Batch 4 (13)**: `ALS_Idle` (`109188277848034`), `ALS_Walk_Fwd` (`80322231097347`), `ALS_Run_Fwd` (`132551330645700`), `ALS_Run_Bwd` (`129683510353145`), `ALS_Strafe_L` (`139927769500497`), `ALS_Strafe_R` (`79231142874548`), `ALS_Sprint_Fwd` (`91144517589584`), `ALS_TurnInPlace_L90` (`95720911232344`), `ALS_TurnInPlace_R90` (`119324248017188`), `ALS_StopPlant` (`94064742530939`), `ALS_JumpStart` (`102606681720279`), `ALS_FallLoop` (`103603217898076`), `ALS_Land` (`123714485152372`)

---

### 2.2 Animasi R15 Batch 2 (SELESAI) & Sisa Backlog Batch 3 (Blender `R15CombatRig` -> Open Cloud)

#### A. 2-Stage Dodge Combo: Stage 2 Long Evasive Roll/Dive (**DONE - Batch 2**)

Terpasang penuh di `TriggerDuelDodge(..., stage == 2)` (`DuelConfig.Timing.RollDodgeDurationSec = 0.44s`):

| Status | Prio | Key Animasi | Varian | Durasi | Priority | Catatan Gerakan |
| :---: | :---: | --- | :---: | ---: | --- | --- |
| `[x]` | Done | `DodgeRoll_Left` | 1 | `0.44s` | `Action2` | **Sudah jadi** (`AssetId: 102300322943371`, low dive / combat roll samping kiri). |
| `[x]` | Done | `DodgeRoll_Right` | 1 | `0.44s` | `Action2` | **Sudah jadi** (`AssetId: 89140060119395`, low dive / combat roll samping kanan). |
| `[x]` | Done | `DodgeRoll_Forward` | 1 | `0.44s` | `Action2` | **Sudah jadi** (`AssetId: 139847893960207`, shoulder combat roll ke depan). |
| `[x]` | Done | `DodgeRoll_Back` | 1 | `0.44s` | `Action2` | **Sudah jadi** (`AssetId: 99662031073357`, evasive back-dive / tuck roll mundur). |

#### B. Finisher Pack: Seluruh 8 Finisher (`MedicalConfig.FinisherSpecs`, **DONE - Batch 2**)

Seluruh 8 gaya finisher sekarang memiliki klip Blender 60fps native `Action4` yang selaras 1:1 dengan `MedicalConfig.FinisherSpecs`:

| Status | Prio | Key Animasi | Varian | Durasi | Priority | Milestone Hit & Open Cloud Asset ID |
| :---: | :---: | --- | :---: | ---: | --- | --- |
| `[x]` | Done | `Finisher_BladeImpale` | R + L | `1.78s` | `Action4` | **Sudah jadi** (`R: 106712891631999`, `L: 100266439045294`, `0.70s` Stab + `1.34s` Boot Rip). |
| `[x]` | Done | `Finisher_BladeTripleSlash` | R + L | `2.05s` | `Action4` | **Sudah jadi** (`R: 126516335939735`, `L: 119335639730433`, `0.48s` / `0.96s` / `1.54s` Decap). |
| `[x]` | Done | `Finisher_BladeGuillotine` | R + L | `1.92s` | `Action4` | **Sudah jadi** (`R: 74431114355665`, `L: 101405257385857`, `1.04s` Guillotine + `1.52s` Side Rip). |
| `[x]` | Done | `Finisher_BladePommelCleave` | R + L | `1.68s` | `Action4` | **Sudah jadi** (`R: 79550282207428`, `L: 76578022611632`, `0.54s` Pommel + `1.16s` Decap). |
| `[x]` | Done | `Finisher_UnarmedDoubleStomp` | 1 | `1.74s` | `Action4` | **Sudah jadi** (`AssetId: 124700462801586`, `0.56s` Stomp 1 + `1.22s` Lethal Stomp 2). |
| `[x]` | Done | `Finisher_UnarmedPuntKick` | 1 | `1.52s` | `Action4` | **Sudah jadi** (`AssetId: 126190594824205`, `0.78s` Full-swing soccer punt kick). |
| `[x]` | Done | `Finisher_GunExec` | R + L | `1.10s` | `Action4` | **Sudah jadi** (`R: 81409772271786`, `L: 119534939862454`, `0.56s` Point-blank execution shot). |

#### C. Animasi Senjata Api / Firearms (`WeaponConfig.luau`, **Prioritas P1 - SELESAI**)

Seluruh 10 klip R15 Firearm telah diproduksi di Blender 5.2 (`build_r15_batch3a_firearms.py`), diverifikasi `10/10 PASS` (`verify_firearm_clips.py`), di-upload ke Open Cloud, dan diintegrasikan dengan Hybrid Aim/Reload/Pump IK + mechanical SFX + mag-drop fisik:

| Status | Prio | Key Animasi | Durasi | Looped | Priority | Catatan & Open Cloud Asset ID |
| :---: | :---: | --- | ---: | :---: | --- | --- |
| `[x]` | Done | `Pistol_IdleAim` | `1.60s` | Yes | `Action` | **Sudah jadi** (`AssetId: 85009920834736`, 2-hand Weaver low-ready carry, Real-R15 6-DOF IK). |
| `[x]` | Done | `Pistol_FireRecoil` | `0.22s` | No | `Action3` | **Sudah jadi** (`AssetId: 75390852757921`, snappy `ease-out` kick @ `0.04s`). |
| `[x]` | Done | `Pistol_Reload` | `1.55s` | No | `Action2` | **Sudah jadi** (`AssetId: 124044316931734`, `MagOut 0.24s` + mag-drop, `MagIn 0.88s`, `SlideRack 1.22s`). |
| `[x]` | Done | `Shotgun_IdleAim` | `1.60s` | Yes | `Action` | **Sudah jadi** (`AssetId: 73822841151016`, 2-hand walnut pump ready, `0.74x` Length-of-Pull calibrated). |
| `[x]` | Done | `Shotgun_FirePump` | `0.85s` | No | `Action3` | **Sudah jadi** (`AssetId: 129238667459849`, `ShotKick 0.05s`, `PumpBack 0.36s` + hull eject, `PumpFwd 0.58s`). |
| `[x]` | Done | `Shotgun_Reload` | `2.40s` | No | `Action2` | **Sudah jadi** (`AssetId: 94468999239165`, 3x 12ga shell feed + `PumpRack 1.98s`). |
| `[x]` | Done | `SMG_IdleAim` | `1.60s` | Yes | `Action` | **Sudah jadi** (`AssetId: 74706665799609`, 2-hand vertical foregrip CQB ready). |
| `[x]` | Done | `SMG_FireRecoil` | `0.18s` | No | `Action3` | **Sudah jadi** (`AssetId: 89074011887855`, compact full-auto impulse @ `0.03s`). |
| `[x]` | Done | `SMG_Reload` | `1.95s` | No | `Action2` | **Sudah jadi** (`AssetId: 121307428806652`, `MagOut 0.28s` + curved mag-drop, `MagIn 1.08s`, `BoltSlap 1.52s`). |
| `[x]` | Done | `Gun_EquipDraw` | `0.35s` | No | `Action2` | **Sudah jadi** (`AssetId: 129658452401003`, hip draw -> `Ready 0.24s`). |

##### Backlog Animasi untuk Firearm Baru

Sepuluh klip pada tabel di atas berstatus Done. Weapon baru boleh memakai klip yang sudah ada bila grip, pose, dan mekanismenya cocok. Saat ini `FrontierRifle` memakai `Shotgun_IdleAim`, `SMG_FireRecoil`, dan `SMG_Reload`; `HeavySniper` memakai `Shotgun_IdleAim`, `Shotgun_FirePump`, dan `SMG_Reload`. Klip khusus di bawah ini diperlukan untuk membedakan gerakan rifle/sniper dan mekanisme reload yang tidak kompatibel.

| Status | Key klip usulan | Weapon target | Gerakan yang harus terlihat |
| :---: | --- | --- | --- |
| `[ ]` | `Rifle_IdleAim` | `FrontierRifle`, `BattleRifle308`, `ScrapMarksmanRifle` | Pegangan dua tangan untuk rifle .308, stock menempel ke bahu, optic sejajar mata. |
| `[ ]` | `Rifle_FireRecoil` | Weapon dalam keluarga rifle .308 | Recoil pendek yang sesuai rifle, tangan support tetap di handguard. |
| `[ ]` | `Rifle_Reload` | Weapon dengan magasin .308 | `MagOut`, pouch reach, `MagIn`, lalu bolt/charging handle hanya bila mekanisme weapon menggunakannya. |
| `[ ]` | `Sniper_IdleAim` | `HeavySniper`, `Bullpup50BMG` | Aim dua tangan dengan stock/bipod posture rifle berat, bukan pose pump shotgun. |
| `[ ]` | `Sniper_FireBolt` | Weapon .50 BMG bolt-action | Shot recoil, tangan kanan membuka dan menutup bolt, tangan support menjaga muzzle. |
| `[ ]` | `Sniper_Reload` | Weapon .50 BMG | Lepas magasin 5 butir, ambil magasin baru, pasang, lalu kembali ke aim. |
| `[ ]` | `AutoShotgun_IdleAim` | `AutoShotgun12` | Ready pose untuk shotgun mag-fed. |
| `[ ]` | `AutoShotgun_Fire` | `AutoShotgun12` | Recoil semi-auto tanpa gerak pompa. |
| `[ ]` | `AutoShotgun_MagReload` | `AutoShotgun12` | MagOut dan MagIn; jangan gunakan shell-by-shell `Shotgun_Reload`. |
| `[ ]` | `DoubleBarrel_IdleAim` | `DoubleBarrel12` | Ready pose dua laras dengan kontrol fore-end. |
| `[ ]` | `DoubleBarrel_Fire` | `DoubleBarrel12` | Recoil break-action yang jelas, satu atau dua tembakan sesuai gameplay final. |
| `[ ]` | `DoubleBarrel_Reload` | `DoubleBarrel12` | Buka receiver, masukkan dua shell, tutup, lalu kembali aim. |
| `[ ]` | `LeverCarbine_IdleAim` | `LeverCarbine45` | Ready pose untuk lever-action carbine. |
| `[ ]` | `LeverCarbine_FireCycle` | `LeverCarbine45` | Fire recoil dan tarik/kembalikan lever dengan tangan support. |
| `[ ]` | `LeverCarbine_Reload` | `LeverCarbine45` | Reload sesuai mekanisme yang dipilih setelah desain weapon disetujui. |

`ServicePistol9mm` dan `LightCarbine9mm` dapat memakai klip pistol/SMG yang ada bila panjang grip dan mekanisme sama. Jangan membuat salinan klip per skin. Tambah key baru ke `WeaponAnimations.luau` dan wiring `PistolClient` hanya setelah clip ID diunggah dan perilaku weapon diputuskan.

###### Panduan Blender Python untuk Animasi Senjata

- Mulai dari `assets/blender/R15CombatRig/build_r15_batch3a_firearms.py` dan rig R15 yang sama. Pertahankan attachment bahu, siku, pergelangan, `GripAttachment`, skala 1 unit = 1 stud, dan orientasi sumbu yang sudah dipakai.
- Animasi dua tangan harus menjaga hand-to-grip alignment selama idle, fire, reload, dan akhir recoil. Ikuti solver 6-DOF yang ada, jangan menggeser `.C0`/`.C1` atau membuat rig `Motor6D`.
- Nama clip, durasi, loop, priority, fade, keyframe marker, serta mapping weapon harus cocok dengan kontrak `WeaponAnimations.luau` dan reload timing di `PistolClient.luau`.
- Ekspor `.rbxmx` `KeyframeSequence`, backup `.fbx`, spec JSON, dan contact sheet EEVEE. Periksa tangan kiri/kanan, muzzle direction, kontak magasin, bolt/pump, serta frame masuk-keluar magasin sebelum upload.
- Upload dengan `tools/roblox-asset-uploader/batch_upload_anims.py`. Simpan ID yang benar ke manifest lalu perbarui source mapping. Jangan memasukkan ID sebelum Open Cloud mengembalikan upload yang berhasil.

#### D. Survival, Medis, Downed & Monster Hunting Actions (**Prioritas P1 - P2**)

| Status | Prio | Key Animasi | Durasi | Looped | Priority | Sistem Terkait |
| :---: | :---: | --- | ---: | :---: | --- | --- |
| `[x]` | Done | `Hunt_FocusScanPulse` | `0.55s` | No | `Action2` | **Sudah jadi** (`AssetId: 115166249367047`, selective `Head` + `LeftArm` visor tap saat `[C]`, senjata kanan tetap stabil). |
| `[x]` | Done | `Hunt_CarveMonster` | `1.80s` | Yes | `Action2` | **Sudah jadi** (`AssetId: 73090279745973`, full-body grounded crouch + prop `ScrapCleaverBlade` otomatis saat `[Hold E]`). |
| `[x]` | Done | `Hunt_PickUpDrop` | `0.35s` | No | `Action2` | **Sudah jadi** (`AssetId: 132270859285745`, selective torso/head + `LeftArm` scoop memungut material monster). |
| `[x]` | Done | `Med_ApplyBandage` | `1.60s` | No | `Action2` | **Sudah jadi** (`AssetId: 84252858023523`, slow-walk `0.58x` + prop `Bandage` di `RightHand` + Dodge-cancel). |
| `[x]` | Done | `Med_ApplySplint` | `2.00s` | No | `Action2` | **Sudah jadi** (`AssetId: 70736368865966`, full-body grounded crouch `0.22x` + prop `Splint` di `RightHand` + Dodge-cancel). |
| `[x]` | Done | `Med_UseMedkit` | `2.40s` | No | `Action2` | **Sudah jadi** (`AssetId: 107130582158503`, slow-walk `0.58x` + prop `FieldMedkit` di `LeftHand` & autoinjector `RightHand` + Dodge-cancel). |
| `[x]` | Done | `Downed_ReviveKneel` | `1.80s` | Yes | `Action2` | **Sudah jadi** (`AssetId: 101468171826921`, full-body grounded triage kneel menolong rekan downed). |
| `[x]` | Done | `Downed_RobSearch` | `1.50s` | Yes | `Action2` | **Sudah jadi** (`AssetId: 113467021468622`, low crouch pat-down + vigilant lookout + Dodge-cancel). |
| `[x]` | Done | `Carry_PickUp` & `Carry_WalkLoop` | `0.70s` / `1.10s` | No / Yes | `Action2` | **Sudah jadi** (`PickUp R: 80528098601414, L: 117182650153780`; `WalkLoop R: 101543869322061, L: 126661165190944`, Drag-by-Collar Hybrid + soft-physics arm). |
| `[x]` | Done | `Limb_ReattachSelf` & `Limb_ReattachAlly` | `1.65s` / `1.35s` | No | `Action2` | **Sudah jadi** (`Self R: 77828794390421, L: 111486700080130`; `Ally: 112147781648063`, contextual Self/Ally + Crawl guard). |
| `[x]` | Done | `Melee_HandSwap_RtoL` & `LtoR` | `0.42s` | No | `Action2` | **Sudah jadi** (`RtoL: 98631694937325`, `LtoR: 140323831953107`, upper-only cross-chest handoff @ `0.18s`). |
| `[x]` | Done | `Duel_ShieldBreakStumble` | `2.02s` | No | `Action3` | **Sudah jadi** (`R: 81563482708476`, `L: 95660634720127`, guard shatter + 2x exhausted gasp over Euphoria `Stumble` legs). |
| `[ ]` | P2 | `Injury_LimpWalk_L` & `Injury_LimpWalk_R` | `1.00s` | Yes | `Movement` | Jalan pincang khas kiri/kanan (upgrade dari prosedural). |
| `[ ]` | P2 | `Injury_CrawlLoop` | `1.20s` | Yes | `Movement` | Merangkak saat kedua kaki patah/putus. |

---

### 2.3 Animasi Monster (Opsional: Hanya Jika Upgrade ke Skinned Mesh / Custom Rig)

Saat ini `MonsterRigBuilder.ApplyPose` sudah menggerakkan kaki, kepala, ekor, coil-back, pawing, stagger, dan collapse secara prosedural. Daftar ini diperlukan jika nanti tim membuat model monster berbasis **Skinned Mesh / Bone Rig** di Blender:

#### A. `StalkerHound` (11 Clip)
- `[ ]` `Hound_Idle` (loop, napas predator)
- `[ ]` `Hound_PatrolWalk` (loop, langkah mengendap)
- `[ ]` `Hound_ChaseRun` (loop, lari gallop cepat)
- `[ ]` `Hound_CrippledLimp` (loop, menyeret kaki belakang setelah Tendon pecah)
- `[ ]` `Hound_TelegraphLunge` (`0.72s`, merunduk mundur + menggeram)
- `[ ]` `Hound_BiteLunge` (`0.34s`, lompatan menerkam ke depan)
- `[ ]` `Hound_TelegraphSpit` (`0.88s`, mendongak + mengembangkan kantung asam)
- `[ ]` `Hound_SpitRelease` (`0.30s`, menyemburkan asam)
- `[ ]` `Hound_Stagger` (`1.60s`, terhuyung saat Core ditembak / Armor copot)
- `[ ]` `Hound_TendonCollapse` (`1.25s`, ambruk ke samping saat Tendon putus)
- `[ ]` `Hound_Death` (rebah mati siap di-carve)

#### B. `ArmoredBehemoth` (13 Clip)
- `[ ]` `Behemoth_Idle` (loop, berat & mengintimidasi)
- `[ ]` `Behemoth_PatrolWalk` (loop, langkah berat)
- `[ ]` `Behemoth_ChaseRun` (loop, langkah menghantam tanah)
- `[ ]` `Behemoth_CrippledLimp` (loop, pincang berat + bahu miring)
- `[ ]` `Behemoth_TelegraphSlam` (`0.95s`, berdiri mengangkat kedua kaki depan)
- `[ ]` `Behemoth_GroundSlam` (`0.40s`, menghantam tanah AOE `11.2` stud)
- `[ ]` `Behemoth_TelegraphCharge` (`1.15s`, menundukkan tanduk + menggaruk tanah)
- `[ ]` `Behemoth_ChargeRun` (`1.05s`, menyeruduk cepat kecepatan penuh)
- `[ ]` `Behemoth_TelegraphSpit` (`0.92s`, punggung melengkung + kantung asam menyala)
- `[ ]` `Behemoth_SpitRelease` (`0.35s`, melontarkan glob asam besar)
- `[ ]` `Behemoth_Stagger` (`2.20s`, terhuyung berat)
- `[ ]` `Behemoth_TendonCollapse` (`1.65s`, roboh lutut belakang)
- `[ ]` `Behemoth_Death` (tumbang berat siap di-carve)

---

## Rekomendasi Urutan Eksekusi (Batch Produksi)

1. **Batch 1 (Tercepat terasa di gameplay)**: 3 Model Firearm (`BlockPistol`, `BlockShotgun`, `BlockSMG`) + 4 Animasi `DodgeRoll_{Left,Right,Forward,Back}`.
2. **Batch 2 (Lengkapi Blender Combat R15)**: 7 sisa `Finisher_*` + 9 Animasi Firearm (`IdleAim`, `Fire`, `Reload`).
3. **Batch 3 (Hero Visual Phase 2)**: Model 3D `StalkerHound` + 6 komponen & `ArmoredBehemoth` + 8 komponen di `MonsterTemplates`.
4. **Batch 4 (Imersi Dunia & Survival)**: Model item medis + `IronWallGate` / `WatchtowerPost_Gate` + Animasi Survival (`FocusScan`, `Carve`, `Bandage/Splint/Medkit`, `Revive`).
