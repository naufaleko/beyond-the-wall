# Blender 5.2 (`bpy`) Production Spec: 7 Modul Struktur Koridor Jakarta Selatan

Dokumen ini adalah panduan spesifikasi lengkap untuk men-generate script Python Blender 5.2 (misal `JAKARTA_CORRIDOR_STRUCTURES_PROD.py`) bagi **7 modul struktur jalan besar** hasil audit Street View + DEMNAS `8m`. Begitu script `bpy` selesai kamu buat, seluruh `.glb` akan di-upload ke Open Cloud dan langsung dipasang ke **6 titik struktur utama** sekaligus.

---

## 1. Aturan Wajib Blender 5.2 API & Export `.glb`

- **PENTING (Blender 5.2 `mathutils`)**: Di Blender 5.2 `mathutils.Matrix` **tidak memiliki** method `Matrix.Euler(...)` (akan crash `AttributeError`). Untuk rotasi di `bmesh`, wajib gunakan `Euler(rot_euler, 'XYZ').to_matrix().to_4x4()` dari `from mathutils import Vector, Euler`.
- **Nama File Export (`.glb`)**: Setiap modul di-export terpisah sebagai `<AssetName>.glb` ke folder `assets/blender/PropsAndWorld/`.
- **Safe glTF Exporter (Blender 5.2)**:
  - Selalu filter kwargs terhadap `set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())` sebelum memanggil `bpy.ops.export_scene.gltf(**safe_kwargs)` dengan `export_format="GLB"`, `use_selection=True`, `export_apply=True`, `export_yup=True`, `export_texcoords=True`, `export_normals=True`, `export_materials="EXPORT"`.
  - Sebelum export tiap aset, simpan `saved_loc = obj.location.copy()`, set `obj.location = (0.0, 0.0, 0.0)`, pilih `obj` beserta seluruh `obj.children`, export `.glb`, lalu kembalikan `obj.location = saved_loc`.
- **Manifold & Normals**:
  - Wajib panggil `bmesh.ops.recalc_face_normals(bm, faces=bm.faces)` sebelum `bm.to_mesh(mesh)`.
  - Jangan gunakan boolean modifier non-manifold yang rawan bolong; susun dari balok/prisma/silinder/ramp `bmesh` bersih seperti di `TOLLWAY_PROD.py`.
- **Budget Poligon**:
  - Modul berulang `32` stud (`TrenchWall`, `TunnelBox`, `CiliwungBridge_Parapet`, `TapalKuda_CurvedRamp`, `TollwayMedian_DualJersey`): maksimal **`2,500` triangles** per modul.
  - Modul landmark besar (`UnderpassPortal_TwinChevron`, `Overpass_CrossGirder_TPier`): maksimal **`5,500` triangles** per modul.

---

## 2. Skala `1:1`, Orientasi Sumbu, & Aturan Pivot

Seluruh 7 aset wajib dibuat **langsung pada ukuran final Roblox Stud (`1.0` meter/unit Blender = `1.0` stud Roblox)** sehingga `ASSET_SCALES` di Luau bernilai `(1, 1, 1)` tanpa distorsi proporsi.

| Sumbu di Blender (`Z-Up`) | Konversi ke Roblox (`HighwayBuilderService`) | Aturan Orientasi Wajib |
| :--- | :--- | :--- |
| **`X` (Kiri / Kanan)** | Melintang lebar jalan (`Left / Right`) | Aset simetris (`Portal`, `TunnelBox`, `Overpass`, `TapalKuda`, `Median`) wajib center di `X = 0.0`. Untuk dinding tepi 1-sisi (`TrenchWall`, `CiliwungBridge_Parapet`), **wajah depan yang menghadap aspal jalan wajib menghadap ke `+X`**, sedangkan punggung penahan tanah/jurang di sisi `-X`. |
| **`Y` (Depan / Belakang)** | Searah panjang lajur jalan (`Forward / Back`) | Modul `32` stud membentang dari `Y = -16.0` s/d `Y = +16.0` (center `Y = 0.0`). **Wajah depan utama (rambu/spanduk/mulut depan portal)** wajib menghadap ke arah **`-Y`** (setelah kompensasi rotasi `math.pi` di `HighwayBuilderService`, wajah `-Y` menjadi `-Z` / `Enum.NormalId.Front` di Roblox). |
| **`Z` (Bawah / Atas)** | Tinggi vertikal (`+Y` di Roblox) | **WAJIB `min Z = 0.000`** pada titik alas paling bawah setiap aset (`anchorMode = "Bottom"`). Jangan ada vertex yang tembus ke `Z < 0.0` agar dasar aset menapak presisi di tanah/dek tanpa tenggelam atau melayang. |

---

## 3. Aturan Material & UV Atlas `4x4` (`JakartaTollway`)

Gunakan nama material tunggal **`JakartaTollway`** dengan layout grid **4x4 (16 tile, indeks `0..15`) yang sama persis dengan `TOLLWAY_PROD.py`**. Dengan begitu, ke-7 aset langsung memakai `JakartaTollway_AlbedoDecal` (`rbxassetid://94202554123741`) yang sudah aktif di `CloudModelLoader.luau` tanpa risiko error Open Cloud `SurfaceAppearance` `HTTP 502`.

### Tabel Indeks 16-Tile `ATLAS_TILES` (`col = idx % 4`, `row = idx // 4`)
- `0`: `Asphalt` `(0.10, 0.105, 0.115)` - Aspal hitam jalan/ramp/overpass
- `1`: `MarkWhite` `(0.86, 0.86, 0.83)` - Marka garis putih, latar spanduk/plang putih
- `2`: `MarkYellow` `(0.93, 0.69, 0.07)` - Marka bahu jalan kuning
- `3`: `ConcreteClean` `(0.45, 0.45, 0.43)` - Beton pracetak utama (portal, girder, pier, New Jersey barrier, panel dinding)
- `4`: `ConcreteGrime` `(0.22, 0.24, 0.19)` - Beton kotor/lembap kaki dinding, nat sambungan panel, talang drainase
- `5`: `GalvanizedSteel` `(0.56, 0.59, 0.62)` - Pipa besi guardrail silver, pagar kawat `anti-throw`, tiang lampu, grill besi drainase
- `6`: `RustedSteel` `(0.31, 0.17, 0.11)` - Tangga inspeksi baja, rangka karat sekunder
- `7`: `AcousticPanel` `(0.25, 0.33, 0.28)` - Panel hijau tua aksen pagar/rambu
- `8`: `JorrBlue` `(0.05, 0.24, 0.58)` - Rambu biru tol, pelat penanda KM (`CL 02 A` / `LA 20`), aksen pita biru dinding
- `9`: `CrashYellow` `(0.95, 0.72, 0.05)` - Kuning cerah **chevron kuning-hitam** & **kanstin/parapet belang kuning-hitam**
- `10`: `BoothGlass` `(0.36, 0.53, 0.56)` - Kaca rumah lampu/reflektor
- `11`: `NightLampLED` `(1.00, 0.90, 0.68)` - Emissive lampu jalan (`LampHead`) & lampu terowongan (`TunnelLight_*`)
- `12`: `NightVmsLED` `(1.00, 0.32, 0.06)` - Emissive LED oranye peringatan
- `13`: `DarkRubber` `(0.07, 0.07, 0.07)` - Hitam pekat pasangan **chevron kuning-hitam**, blok hitam kanstin, tiang stanchion hitam
- `14`: `MossConcrete` `(0.18, 0.25, 0.16)` - Beton berlumut kaki tebing sungai/parit bawah
- `15`: `HazardRed` `(0.76, 0.12, 0.10)` - Reflektor merah mata kucing (`delineator`) di sisi barrier

### Aturan UV Mapping Anti-Bleed
- Untuk setiap face dengan `tile_idx`, petakan UV ke dalam kotak aman sel `(col, row)` menggunakan **margin inset `18%`** dari tepi tile (`step = 0.25`, `pad = 0.25 * 0.18 = 0.045`):
  - `u0 = col * 0.25 + 0.045`, `u1 = (col + 1) * 0.25 - 0.045`
  - `v0 = row * 0.25 + 0.045`, `v1 = (row + 1) * 0.25 - 0.045`
- **Chevron & Belang Kuning-Hitam Wajib Geometri 3D**: Jangan melukis pola belang di dalam tekstur atlas; buat balok/bilah 3D bergantian (`tile 9` `CrashYellow` selang-seling dengan `tile 13` `DarkRubber`) dengan sedikit tonjolan `0.06..0.10` stud dari permukaan beton agar tajam di segala jarak pandang.

---

## 4. Child Object Hooks (Runtime Lighting & `SurfaceGui`)

Jika sebuah aset memiliki lampu atau papan spanduk, buat sebagai **objek Mesh terpisah** yang di-parent langsung ke objek utama (`child_obj.parent = main_obj`) dengan penamaan berikut:

| Nama Child Object | Material Tile | Fungsi Otomatis di `HighwayBuilderService.luau` |
| :--- | :---: | :--- |
| `LampHead` (atau `LampHead_1`, `LampHead_2`) | `11` (`NightLampLED`) | Otomatis diubah ke `Enum.Material.Neon` + dipasang `SpotLight` kuning hangat yang menyala otomatis saat malam (`DayNightConfig`). |
| `TunnelLight_L` dan `TunnelLight_R` | `11` (`NightLampLED`) | Khusus di `TunnelBox_Interior32`: otomatis diubah ke `Enum.Material.Neon` + `PointLight` hangat yang **menyala terus 24 jam** menerangi bagian dalam terowongan. |
| `PortalBanner` | `1` (`MarkWhite`) | Khusus di dahi depan (`-Y`) `UnderpassPortal_TwinChevron`: panel tipis tempat `SurfaceGui` rambu/spanduk underpass dipasang. |

---

## 5. Spesifikasi Detail 7 Modul Props Baru

### Modul 1: `UnderpassPortal_TwinChevron`
- **Dipakai di**: Site 1 (`Underpass Rancho / Tanjung Barat` mulut Barat & Timur) dan Site 6 (`Underpass Pasar Minggu Raya`).
- **Ukuran Total Bounding Box (`X x Y x Z`)**: **`110.0 x 8.0 x 21.0` stud** (`X: -55.0..+55.0`, `Y: -4.0..+4.0`, `Z: 0.0..21.0`).
- **Sub-Komponen Geometri**:
  1. **Dua Lubang Lorong Kembar**:
     - Lorong Kiri: bukaan bersih `X = -51.4 .. -2.2` (lebar `49.2` stud), tinggi bersih `Z = 0.0 .. 16.2` stud.
     - Lorong Kanan: bukaan bersih `X = +2.2 .. +51.4` (lebar `49.2` stud), tinggi bersih `Z = 0.0 .. 16.2` stud.
  2. **Pilar Tengah & Pilaster Samping**:
     - Pilar pembagi tengah (`X = -2.2 .. +2.2`, `Y = -4.0 .. +4.0`, `Z = 0.0 .. 16.2`, `tile 3`) + kanstin kaki kuning-hitam (`Z = 0.0 .. 0.9`, `tile 9` & `13`).
     - Dinding pilaster luar kiri (`X = -55.0 .. -51.4`) & kanan (`X = +51.4 .. +55.0`), tinggi `Z = 0.0 .. 20.2` (`tile 3` + kaki `tile 4`).
  3. **Balok Dahi Portal (`Brow Beam`), Parapet, & Sayap Penutup Voxel (`Voxel Flange`)**:
     - Balok beton atas membentang penuh `X = -58.0 .. +58.0` (melebar `3.0` stud ekstra ke dalam tebing kiri-kanan agar menutup rapat gerigi voxel `4` stud), `Y = -4.0 .. +4.0`, `Z = 16.2 .. 20.2` (`tile 3`).
     - Lis parapet penahan tanah atas `Z = 20.2 .. 21.0` (`tile 4`) + sayap topi belakang `Y = +4.0 .. +7.5, Z = 19.2 .. 20.4` supaya menyatu tanpa celah dengan voxel tanah & jalan U-turn di atas terowongan.
  4. **Chevron Kuning-Hitam 3D (Ciri Khas Foto 360)**:
     - Pada wajah depan (`Y = -4.05`) dan belakang (`Y = +4.05`): deretan bilah miring/blok 3D kuning-hitam (`tile 9` & `tile 13`) membingkai **muka pilar tengah (`Z = 1.0 .. 16.2`)**, **muka pilaster luar**, serta **lis bawah balok dahi (`Z = 15.3 .. 16.6` sepanjang `X = -52.0 .. +52.0`)**.
     - Kotak rambu biru panah lajur kecil (`tile 8` + panah `tile 1`, ukuran `2.6 x 0.15 x 2.2`) di atas masing-masing lorong.
  5. **Child Hook `PortalBanner`**:
     - Panel spanduk di dahi depan (`X = -24.0 .. +24.0`, `Y = -4.12`, `Z = 16.9 .. 19.8`, tebal `0.12`, `tile 1`).

### Modul 2: `TrenchWall_CurvedPrecast32`
- **Dipakai di**: Ramp pendekatan parit galian Site 1 (`Underpass Rancho / Tanjung Barat`) dan Site 6 (`Underpass Pasar Minggu Raya`).
- **Ukuran Total Bounding Box (`X x Y x Z`)**: **`6.9 x 32.0 x 20.0` stud** (`X: -5.5..+1.4`, `Y: -16.0..+16.0`, `Z: 0.0..20.0`).
- **Orientasi**: Wajah menghadap aspal jalan berada di **`+X`**, punggung & sayap penutup gerigi voxel `4` stud menancap ke tebing tanah di **`-X`**.
- **Sub-Komponen Geometri**:
  1. **Kanstin & Sepatu Beton Bawah (`Z = 0.0 .. 1.2`)**: Menonjol ke `+X` (`X = +0.2 .. +1.4`) sebagai kanstin miring dari **16 blok selang-seling kuning-hitam** (`tile 9` & `tile 13`, tiap blok `2.0` stud sepanjang `Y = -16..+16`).
  2. **Dinding Panel Pracetak (`Z = 1.2 .. 19.2`)**: Badan dinding `X = -1.8 .. +0.35` (`tile 3`, sabuk grime `tile 4` di `Z = 1.2 .. 3.0`), dibagi 4 segmen panel vertikal tiap `8.0` stud (celah nat `0.12` stud `tile 4`), masing-masing punya 4 ceruk titik `tie-rod` (`0.35 x 0.10 x 0.35`, `tile 4`) + pita dekoratif biru pudar tipis (`tile 8`, tinggi `0.45` stud di `Z = 13.5`).
  3. **Topi Beton Lebar Penutup Voxel (`Voxel-Sealing Coping Flange`, `Z = 18.6 .. 20.0`)**:
     - Balok topi beton diperlebar menancap ke belakang tebing `X = -5.5 .. +0.55`, `Z = 18.6 .. 19.7` (`tile 3`) agar gerigi diagonal voxel terrain `4` stud Roblox tertutup 100% tanpa celah bolong, dilengkapi 1 pipa besi pengaman tipis di `X = +0.2, Z = 20.0` (`tile 5`).

### Modul 3: `TunnelBox_Interior32`
- **Dipakai di**: Bagian dalam terowongan tertutup tanah Site 1 (`X = 323..678`) dan Site 6.
- **Ukuran Total Bounding Box (`X x Y x Z`)**: **`110.0 x 32.0 x 19.5` stud** (`X: -55.0..+55.0`, `Y: -16.0..+16.0`, `Z: 0.0..19.5`).
- **Sub-Komponen Geometri**:
  1. **Geometri Twin-Bore Presisi dengan Modul 1**: Dinding luar kiri (`X = -55.0 .. -51.4`), dinding pembagi tengah (`X = -2.2 .. +2.2` dengan 1 bukaan pintu darurat `Y = -2.5 .. +2.5, Z = 0.8 .. 8.5`), dinding luar kanan (`X = +51.4 .. +55.0`).
  2. **Dinding Rusuk Vertikal & Sudut `Haunch` Atas**: Rusuk vertikal tipis tiap `4.0` stud (`tile 3` + nat `tile 4`), serta balok miring `45 derajat` (`corner haunch`) di keempat sudut atas lorong (`Z = 14.3 .. 16.2`).
  3. **Plafon Box Beton & Grill Drainase**: Pelat atap beton `X = -55.0 .. +55.0, Z = 16.2 .. 19.5` (`tile 4` atas, `tile 3` plafon dalam), kanstin bawah kuning-hitam (`Z = 0.0 .. 0.8`), serta strip grill besi drainase melintang (`Y = -15.6 .. -14.4, Z = 0.0 .. 0.12`, `tile 5`).
  4. **Child Hooks `TunnelLight_L` & `TunnelLight_R`**: Lampu strip terowongan (`0.6 x 12.0 x 0.45` stud, `tile 11`) di sudut `haunch` atas masing-masing lorong (`Z = 15.6`).

### Modul 4: `CiliwungBridge_Parapet32`
- **Dipakai di**: Tepi luar kiri & kanan Jembatan Sungai Ciliwung TB Simatupang (`Site 2`).
- **Ukuran Total Bounding Box (`X x Y x Z`)**: **`4.2 x 32.0 x 16.5` stud** (`X: -2.4..+1.8`, `Y: -16.0..+16.0`, `Z: 0.0..16.5`), wajah aspal di **`+X`**.
- **Sub-Komponen Geometri**:
  1. **Trotoar / Kanstin Bawah Belang Kuning-Hitam (`Z = 0.0 .. 0.85`)**: `X = -2.0 .. +1.8`, blok kuning-hitam tiap `2.0` stud (`tile 9` & `13`).
  2. **Parapet Beton Jersey Miring Belang Kuning-Hitam (`Z = 0.85 .. 3.35`)**: `X = -1.6 .. -0.2`, blok vertikal kuning-hitam bergantian + lis beton luar `X = -2.4 .. -1.6` (`tile 14`).
  3. **Pagar 2-Pipa Besi Galvanis (`Z = 3.35 .. 5.15`)**: Stanchion hitam (`tile 13`) tiap `4.0` stud + 2 pipa bulat horizontal silver (`tile 5`) di `Z = 4.25` & `5.05`.
  4. **Tiang Lampu Lengkung Tunggal + Child Hook `LampHead`**: Di `Y = 0.0, X = -1.1`, tiang `tile 5` naik sampai `Z = 14.0` lalu melengkung ke `X = +1.6, Z = 16.5`, ujungnya dipasang child mesh **`LampHead`** (`tile 11`).

### Modul 5: `Overpass_CrossGirder_TPier`
- **Dipakai di**: Jembatan jalan lokal yang melintang tegak lurus di atas Tol JORR (`Site 3: Flyover Timur Jl. Kesehatan`).
- **Ukuran Total Bounding Box (`X x Y x Z`)**: **`128.0 x 28.0 x 24.5` stud** (`X: -64.0..+64.0`, `Y: -14.0..+14.0`, `Z: 0.0..24.5`).
- **Sub-Komponen Geometri**:
  1. **Pilar Tengah Tunggal `T-Pier` (`X = 0.0`)**: Kolom persegi `4.0 x 11.0` (`Z = 0.0 .. 13.8`, `tile 3`) + `Hammerhead Pier Cap` melebar ke `X = -7.5 .. +7.5` (`Z = 13.8 .. 16.8`).
  2. **Abutment Miring Samping (`X = ±56.0 .. ±64.0`)**: Kepala tumpuan + lereng beton (`Z = 4.0 .. 18.8`, `tile 3` & `14`).
  3. **Gelagar & Dek Aspal Jalan Lokal (`Z = 16.8 .. 19.2`)**: 4 `I-girder` sepanjang `X = -64..+64` (clearance tol `16.8` stud) + aspal `2` lajur (`Y = -11.5 .. +11.5`, `tile 0`, marka putih `tile 1`) + trotoar samping.
  4. **Parapet & Pagar Kawat Tinggi `Anti-Throw` (`Z = 19.2 .. 24.5`)**: Di `Y = ±13.8`, parapet beton (`Z = 19.2 .. 21.0`) + rangka kisi pagar tinggi `anti-throw` (`Z = 21.0 .. 24.5`, `tile 5`).

### Modul 6: `TapalKuda_CurvedRamp_Seg`
- **Dipakai di**: Ramp layang putar-balik melengkung (`Site 4: Flyover Tapal Kuda Lenteng Agung - Tanjung Barat`).
- **Ukuran Total Bounding Box (`X x Y x Z`)**: **`22.0 x 32.0 x 15.5` stud** (`X: -11.0..+11.0`, `Y: -16.0..+16.0`, `Z: 0.0..15.5`).
- **Sub-Komponen Geometri**:
  1. **Box-Girder Trapesium & Dek Aspal `2` Lajur (`Z = 0.0 .. 1.80`)**: Dasar girder di `Z = 0.0` (`X = -7.5..+7.5`), sayap atas `X = -11.0..+11.0` (`Z = 1.45`, `tile 3`), permukaan aspal di **`Z = 1.80`** (`tile 0`, garis tengah putih `tile 1`, garis kuning dalam `tile 2`).
  2. **Parapet Dalam Tinggi vs Luar Pipa Hitam**: Sisi `-X` parapet beton penuh (`Z = 1.80 .. 5.00`, `tile 3` + reflektor `tile 15`); sisi `+X` kanstin beton rendah (`Z = 1.80 .. 3.10`) + pagar 2-pipa hitam (`Z = 3.10 .. 4.70`, `tile 13`) + braket baja luar (`tile 6`).
  3. **Tiang Lampu Ramp Tunggal + Child Hook `LampHead`**: Di `X = +10.4, Y = 0.0`, melengkung ke `X = +7.6, Z = 15.5` dengan child **`LampHead`** (`tile 11`).

### Modul 7: `TollwayMedian_DualJersey32`
- **Dipakai di**: Median pembatas tengah di seluruh jalur utama Tol JORR (`Site 1, 3, 4, 5`).
- **Ukuran Total Bounding Box (`X x Y x Z`)**: **`4.4 x 32.0 x 3.8` stud** (`X: -2.2..+2.2`, `Y: -16.0..+16.0`, `Z: 0.0..3.8`).
- **Sub-Komponen Geometri**:
  1. **Sepasang `New Jersey Barrier` Kembar + Slot PJU Tengah**: Barrier Kiri `X = -2.2 .. -0.65`, Barrier Kanan `X = +0.65 .. +2.2`, celah tengah `1.3` stud (`X = -0.65 .. +0.65`) dengan bantalan dudukan kaki PJU di `Y = 0.0` (`tile 3`, kaki `tile 4`, lubang scupper air hujan tiap `8.0` stud).
  2. **Pelat Kode Seksi (`CL 02 A` / `LA 20`) & Mata Kucing**: Pelat biru-putih kecil (`tile 8` & `1`) di `Z = 3.60 .. 3.80` (`Y = ±8.0`) + reflektor kuning (`tile 9`) tiap `8.0` stud.
