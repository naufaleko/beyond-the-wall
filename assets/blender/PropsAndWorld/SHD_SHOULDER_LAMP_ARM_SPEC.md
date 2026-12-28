# SHD Shoulder Lamp Arm - 3D Model & Rig Spec

Dokumen ini berisi spesifikasi model original **Lengan Lampu Robot Bahu SHD (`SHDShoulderLampArm_T1`)** untuk *Beyond the Wall*. Siluetnya memakai base mount, dua segmen mekanis, dan kepala lampu kompak; jangan menyalin model dari game atau franchise lain.

---

## 1. Konsep & Integrasi Gameplay
- Pasang lengan mekanik asimetris pada **punggung kanan atas (`UpperTorso`)** agar kedua tangan tetap bebas memegang senjata api, pedang melee, atau item medis.
- **Mockup sementara**: pose lengan tetap terangkat di sekitar bahu dan dibuat dari block Parts sederhana. Kotak lens depan menyala Neon oranye saat `[F]` ON dan menjadi gelap saat OFF; ini hanya visual dan tidak menambah sumber cahaya gameplay.
- **State `[F]` OFF** untuk model final: lengan dapat terlipat rapat ke punggung, lensa redup, dan aturan **Night Stealth (`42%` aggro radius)** tetap milik sistem gameplay yang ada.
- **State `[F]` ON** untuk model final: lengan terangkat melewati bahu dan `LampHead` mengikuti arah `camera.CFrame.LookVector` + *walk/sprint sway* melalui atribut `SurvivalFlashlightDir`.
- Gunakan `SHDShoulderLightAttachment` dan `SpotLight` yang sudah ada di `DayNightService.luau`; jangan membuat sumber cahaya kedua.

---

## 2. Konvensi & Rules `bpy`
- **Skala & Orientasi**: `1 Blender unit = 1 Roblox stud`, `+Y = depan`, `+Z = atas`, `-X = kiri`, `+X = kanan`.
- **Asset Key**: `SHDShoulderLampArm_T1`.
- **File Output**: Export 1 file `.glb` bernama `SHDShoulderLampArm_T1.glb` di `assets/blender/PropsAndWorld/`.
- **Transform**: Apply Scale & Rotation (`Ctrl+A`), nama objek exact tanpa akhiran `.001`.
- **Budget Polycount**: Total seluruh part `<= 3,500` tris agar sangat ringan saat dipakai banyak pemain sekaligus.
- **Material & UV**:
  - Gunakan 1 atlas 4-Map PBR `1024x1024` (bisa memakai `FrontierFort` / `MedicalGear` atau membuat atlas `SHD_Gear` baru) dengan `UVMap`.
  - Pisahkan objek lensa depan dengan nama **`LampLens`**. Pada mockup runtime, gunakan `Neon` oranye saat `[F]` ON dan warna/material gelap saat OFF. Model final juga meredup saat OFF dan menyala hangat saat ON tanpa menambah sumber cahaya gameplay.

---

## 3. Daftar 4+1 Objek Mesh Wajib (Exact Name)

| No | Nama Objek | Dimensi (Stud `X x Y x Z`) | Posisi Origin / Pivot | Deskripsi & Detail |
| --- | --- | --- | --- | --- |
| 1 | `BaseMount` | `0.55 x 0.45 x 0.70` | Pusat sisi belakang yang menempel ke `UpperTorso` punggung kanan atas | Dudukan pelat besi taktis SHD dengan 4 baut pojok, kabel pendek, dan rumah engsel silinder di sisi atas. |
| 2 | `ArmLower` | `0.18 x 0.22 x 1.15` | Tepat di lubang engsel pangkal bawah (`z = 0`) | Batang lengan bawah rangka berlubang (*truss/skeleton arm*) dengan selang kabel tipis di sisi samping. |
| 3 | `ArmUpper` | `0.16 x 0.18 x 0.95` | Tepat di sendi siku (`z = 0`) yang menyambung ke ujung atas `ArmLower` | Batang hidrolik ramping dengan cincin gimbal putar di ujung atasnya untuk menopang kepala lampu. |
| 4 | `LampHead` | `0.42 x 0.62 x 0.42` (memanjang ke `+Y`) | Di pangkal gimbal belakang/bawah tempat menempel ke `ArmUpper` | Rumah lampu taktis segi delapan (*beveled tactical hood*) berwarna abu gelap dengan aksen oranye SHD dan kisi pendingin. |
| 5 | `LampLens` | Diameter `~ 0.30` (di moncong `+Y` `LampHead`) | Mengikuti `LampHead` (atau di pusat lensa depan) | Permukaan lensa visual. Arah beam berasal dari `SHDShoulderLightAttachment` dan `SpotLight` existing, bukan sumber kedua di mesh. |

---

## 4. Kontrak Rig Roblox (AJU `0 Motor6D` & `0 .C0/.C1`)
- `BaseMount` dipasang ke `UpperTorso` via `WeldConstraint`.
- Sendi `BaseMount -> ArmLower`, `ArmLower -> ArmUpper`, dan `ArmUpper -> LampHead` dihubungkan dengan **`AnimationConstraint`** + `RigAttachment`, lalu dianimasikan di `RunService.PreSimulation` lewat `AnimationConstraint.Transform`:
  - Driver procedural berjalan per-client pada semua karakter dan membaca atribut player `SurvivalFlashlightOn`, supaya pemilik karakter dan observer melihat pose yang sama.
  - **Lipat (`OFF`)**: segmen dan kepala lampu berotasi melipat merapat ke bahu secara halus.
  - **Buka (`ON`)**: driver menerapkan pose target IK yang disetujui ke semua karakter. Bobot IK mengikuti blend pembukaan; saat OFF IK dilepas agar driver dapat melipat lengan.
  - Pengarahan beam tetap memakai `SHDShoulderLightAttachment` dan `SpotLight` yang sudah ada.
- `LampLens` disambung kaku ke `LampHead` via `WeldConstraint`; arahkan permukaan depannya agar sejajar dengan `SHDShoulderLightAttachment` existing.

## 5. Pose Open Runtime yang Disetujui
- Pose target: `SHD_LAMP_ARM_OPEN_TARGET = Vector3.new(0.994, 1.698, -0.297)`.
- Pole: `SHD_LAMP_ARM_IK_POLE = Vector3.new(0.994, 1.698, 0.453)`, tepat `0.75` stud di belakang target pada sumbu lokal `+Z`.
- Saat flashlight ON, driver membuat `IKControl` tipe `Transform` untuk chain `BaseMount -> LampHead` pada setiap karakter. Target memakai rotasi netral agar kepala lampu tetap lurus seperti gimbal.
- Saat flashlight OFF, driver menghapus IK dan mengembalikan arm ke pose folded.
