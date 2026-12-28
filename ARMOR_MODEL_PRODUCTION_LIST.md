# Armor 3D Model Production List & Technical Rules

Daftar model 3D armor dan utility gear untuk *Beyond the Wall* berdasarkan katalog di [BackpackConfig.luau](src/shared/survival/BackpackConfig.luau), ditambah lengan lampu robot bahu yang direncanakan, beserta aturan teknis pembuatan di Blender (`bpy`), Open Cloud upload, dan pemasangan di rig R15 Avatar Joint Upgrade (AJU).

---

## 1. Daftar Model Armor (`11` Set / `15` Mesh Export)

Untuk slot **Arms** dan **Legs**, setiap item dipasang berpasangan di sisi kiri dan kanan (`Left` + `Right`) agar ikut terpisah secara fisik jika anggota tubuh putus (`LimbSevered`) atau mengalami ragdoll. Lengan lampu bahu adalah satu model utility di `UpperTorso`.

### A. Slot `Head` (Attach ke `Head`)

| No | Key / Item ID | Tier | Display Name | Bahan Craft | Konsep Desain Visual | Triangle Budget |
|---:|---|:---:|---|---|---|---|
| 1 | `ReconHood_T1` | T1 | Recon Patrol Hood | Starter Owned | Hood/balaclava kain taktis + kacamata pelindung debu + pelipis earpiece SHD tipis. | <= 1,800 tris |
| 2 | `HoundChitinHelm_T2` | T2 | Hound Chitin Helm | 2x `HoundChitinPlate_T1` | Helm tempur dari pelat kitin Stalker Hound yang dipaku ke rangka besi + pelindung rahang terbuka. | <= 2,400 tris |
| 3 | `SlagBreakerHelm_T3` | T3 | Volcanic Slag Helm | 2x `VolcanicSlagBarrel_T3` | Helm berat pelat basalt-slag Cinder Goliath dengan celah visor termal oranye menyala & baut industri. | <= 2,800 tris |

### B. Slot `Chest` (Attach ke `UpperTorso`)

| No | Key / Item ID | Tier | Display Name | Bahan Craft | Konsep Desain Visual | Triangle Budget |
|---:|---|:---:|---|---|---|---|
| 4 | `ShdPatrolVest_T1` | T1 | SHD Tactical Vest | Starter Owned | Plate carrier taktis ringan + 3 pouch mag depan + tali bahu + node SHD kecil di bahu kanan. | <= 2,200 tris |
| 5 | `BehemothBastionRig_T2` | T2 | Behemoth Bastion Rig | 1x `BehemothCoreShard_T2` | Chest rig berat dari pelat baja Armored Behemoth + pauldron bahu asimetris + rebar penguat dada. | <= 2,800 tris |
| 6 | `GoliathFurnaceRig_T3` | T3 | Goliath Furnace Rig | 1x `ApexFurnaceCore_T3` | Armor dada kelas berat dengan inti tungku vulkanik Cinder Goliath di tengah dada + pelindung kerah tinggi. | <= 3,200 tris |

### C. Utility Bahu (Attach ke `UpperTorso`)

| No | Key / Item ID | Tier | Display Name | Bahan Craft | Konsep Desain Visual | Triangle Budget |
|---:|---|:---:|---|---|---|---|
| 7 | `SHDShoulderLampArm_T1` | T1 | SHD Robotic Shoulder Lamp | N/A (utility gear) | Lengan robot asimetris terpasang di bahu/punggung kanan, dengan base mount, pivot, dua segmen mekanis, kepala lampu, pelindung lensa, dan sakelar. Tangan tetap bebas; gunakan sumber cahaya dan toggle senter yang sudah ada. Satu mesh utility untuk `UpperTorso`. | <= 3,500 tris |

### D. Slot `Arms` (Attach ke `LeftLowerArm` & `RightLowerArm`, atau `LeftUpperArm` & `RightUpperArm`)

> Catatan export: Buat **1 model simetris** (`*_ArmL` dan `*_ArmR`) atau **1 mesh universal** jika simetris penuh sehingga bisa di-mirror/rotasi rapi di kedua lengan. Disarankan ekspor terpisah `*_L` dan `*_R` jika ada desain asimetris (seperti pelindung siku atau paku).

| No | Key / Item ID | Tier | Display Name | Bahan Craft | Konsep Desain Visual | Triangle Budget |
|---:|---|:---:|---|---|---|---|
| 8 | `FrontierBracers_T1` | T1 | Frontier Field Bracers | Starter Owned | Pelindung lengan bawah (forearm bracer) bahan kulit/kanvas tebal + gesper logam + pelindung punggung tangan tipis. | <= 1,200 tris / sisi |
| 9 | `StalkerSinewGauntlets_T2` | T2 | Stalker Sinew Gauntlets | 2x `StalkerSinew_T1` | Gauntlet berlapis pelat scrap tipis diikat dengan serat urat/tendon biru-abu Stalker Hound + pelindung buku jari. | <= 1,600 tris / sisi |

### E. Slot `Legs` (Attach ke `LeftLowerLeg` & `RightLowerLeg`)

| No | Key / Item ID | Tier | Display Name | Bahan Craft | Konsep Desain Visual | Triangle Budget |
|---:|---|:---:|---|---|---|---|
| 10 | `PatrolGreaves_T1` | T1 | Reinforced Greaves | Starter Owned | Pelindung tulang kering (shin guard) polimer & kain taktis + strap pengikat betis + knee pad ringan. | <= 1,200 tris / sisi |
| 11 | `ChitinShinGuards_T2` | T2 | Chitin Shin Guards | 2x `HoundChitinPlate_T1` | Pelindung lutut & tulang kering bertingkat dari pelat kitin Stalker Hound yang dipaku ke pelat baja lengkung. | <= 1,600 tris / sisi |

**Mockup sementara di game**: [DayNightService.luau](src/server/survival/DayNightService.luau) membuat base mount, pivot, dua segmen, lamp head, pelindung lensa, dan sakelar dari block Parts sebagai child langsung `UpperTorso`. Bentuknya statis untuk preview; lensa ditempatkan pada sumber cahaya yang sudah ada, tanpa menambah `SpotLight` atau toggle kedua. Part mockup ditandai dengan atribut `AssetKey` dan `TemporaryMockup` agar bisa diganti GLB final. Detail GLB final ada di [SHD_SHOULDER_LAMP_ARM_SPEC.md](assets/blender/PropsAndWorld/SHD_SHOULDER_LAMP_ARM_SPEC.md).

---

## 2. Rules Teknis Blender (`bpy`) & Export `.glb`

1. **Skala & Dimensi Standar R15 Roblox (1 Blender unit = 1 stud)**:
   Rancang seluruh armor mengelilingi bounding box standar R15 berikut dengan celah clearance `0.04 .. 0.08` stud agar tidak menembus kulit/pakaian dasar player:
   - `Head`: `~ 1.20 x 1.20 x 1.20` stud (pusat helm di `(0, 0, 0)`).
   - `UpperTorso` (`Chest`): `~ 2.00 (X) x 1.60 (Y/Z height) x 1.05 (depth)` stud.
   - `LowerArm` (`Arms`): `~ 0.90 x 1.15 x 0.90` stud (bentuk selongsong terbuka atas-bawah).
   - `LowerLeg` (`Legs`): `~ 1.00 x 1.25 x 1.00` stud (pelindung depan-samping tulang kering & knee cap).
2. **Orientasi & Origin Pivot**:
   - Origin/pivot setiap `.glb` wajib berada tepat di **`(0, 0, 0)`** pada pusat body part target. Untuk lengan lampu bahu, targetnya `UpperTorso`; posisi mount relatif mengikuti model spec.
   - Di Blender: sumbu **`+Z` adalah Atas**, **`-Y` adalah Depan** (menghadap kamera depan), **`+X` adalah Kanan**.
   - Ingat kompensasi cermin glTF Open Cloud di Roblox Studio: di Lua (`DayNightService` untuk shoulder lamp, service armor untuk gear lain), pemasangan mengikuti pivot body part target dan menerapkan rotasi koreksi yang sesuai agar sisi depan model menghadap depan karakter (`-Z` Roblox).
3. **Geometri Bersih & Single-Mesh per Export**:
   - Gabungkan semua sub-bagian menjadi **1 objek Mesh** per `.glb` (misal `ReconHood_T1.glb`, `StalkerSinewGauntlets_T2_L.glb`, `StalkerSinewGauntlets_T2_R.glb`, dan `SHDShoulderLampArm_T1.glb`).
   - Pastikan **100% manifold / normal menghadap keluar** (`recalculate_normals` sebelum export) dan tidak ada `N-gon` rusak.
   - Apply all transforms (`Location = 0, Rotation = 0, Scale = 1`) sebelum export `.glb`.
4. **Tekstur & Material PBR (`1024 x 1024`)**:
   - Gunakan **1 shared UV Texture Atlas** bernama `PlayerArmorPack` (`1024 x 1024` 4-map PBR: `ColorMap`, `NormalMap`, `MetalnessMap`, `RoughnessMap`) agar seluruh 11 set armor dan utility gear hanya butuh 1 set tekstur yang konsisten dan cepat dimuat di Roblox.
   - **Larangan**: Jangan mengandalkan material prosedural Blender tanpa bake ke UV image, karena Roblox hanya membaca tekstur image UV.
   - Siapkan juga Albedo PNG standalone (`512x512` atau `1024x1024`) untuk fallback `MeshPart.TextureID` apabila `SurfaceAppearance` gagal dimuat di Studio.
5. **Preview Wajib Sebelum Upload**:
   - Render preview EEVEE sudut depan, samping, dan belakang (`preview_armor_pack.png`) bersama referensi dummy blok R15 transparan untuk memastikan ukuran & posisi pas sebelum di-upload via `tools/roblox-asset-uploader/`.

---

## 3. Rules Integrasi Roblox Studio & AJU (`Zero Motor6D`)

1. **Strict AJU Attachment**:
   - **DILARANG** menggunakan `Motor6D` atau `Accessory` klasik yang mengganggu `AnimationConstraint` R15.
   - Pasang setiap `MeshPart` armor sebagai child dari limb R15 target (`Head`, `UpperTorso`, `LeftLowerArm`, `RightLowerArm`, `LeftLowerLeg`, `RightLowerLeg`) menggunakan **`WeldConstraint`**.
2. **Properti Fisik Wajib**:
   - `Anchored = false`
   - `CanCollide = false`
   - `CanQuery = false` (agar peluru / raycast melee tetap mengenai hitbox limb asli, bukan menggeser hitbox armor)
   - `CanTouch = false`
   - `Massless = true` (wajib agar bobot ragdoll & kecepatan lari player tidak berubah berat sebelah)
3. **Sinkronisasi Limb Severed / Visibility**:
   - Sambungkan `limb:GetAttributeChangedSignal("LimbSevered")` (sama seperti pola di `NpcDuelistService.luau`) agar jika lengan/kaki putus, armor pada limb tersebut ikut tersembunyi atau terbawa oleh `SeveredLimbDebris`.
4. **Strict Code Guardrails**:
   - Daftarkan Asset ID hasil Open Cloud ke `src/shared/WeaponAssets.luau` dan mapping PBR `PlayerArmorPack` ke `src/server/survival/CloudModelLoader.luau`.
   - Semua file `.luau` wajib diawali `--!strict` dan bebas karakter em dash.
