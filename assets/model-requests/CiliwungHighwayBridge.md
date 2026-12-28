# Spesifikasi Produksi Model: `CiliwungHighwayBridge`

- Tipe aset: Prop
- Kategori sumber: 1.5 Environment & Landmark Map (`SandboxWorldBuilder.luau` & `ZoneConfig.luau`)
- Status produksi: Done
- GLB lokal saat ini: `assets\blender\JakartaWorld\CiliwungHighwayBridge.glb`
- Target output Blender: `assets\blender\JakartaWorld\CiliwungHighwayBridge.glb`
- Status penggunaan: Selesai dan memiliki GLB lokal. Gunakan bagian ini sebagai spesifikasi referensi; jangan mengganti aset kecuali ada revisi yang disetujui.
- Revisi disetujui 2026-12-11 (Sculta v2): `WeaponAssets.CiliwungHighwayBridge` sekarang `130259533459908` (dulu `122141442001605`). Model 3 MeshPart (`_Asphalt`, `_Concrete`, `_Steel`), satu set tekstur 1K per material, beton tile 24 stud. Source: `assets/blender/JakartaWorld/sculta_test/` (`ciliwung_bridge.sculta`, `build_bridge_pbr.py`, `manifest_upload.json`). Bounds dan offset pusat tidak berubah. Collision memakai 25 box di `JakartaCityPopulator` (`HIGHWAY_BRIDGE_BOXES`); mesh visual `CanCollide`/`CanQuery` false.

## 1. Fungsi dan batas desain

- Brief sumber: **Sudah jadi** (`CiliwungHighwayBridge = 122141442001605` twin dual-carriageway di Tanjung Barat & Lenteng Agung + ramp aspal terintegrasi; `CondetSuspensionFootbridge = 99754656289019` jembatan gantung baja-kayu ke `SmugglerCamp`; 1K 4-Map PBR `JakartaInfrastructure`).
- Set jembatan dua carriageway selesai untuk Tanjung Barat dan Lenteng Agung, termasuk ramp jalan terintegrasi.
- Pertahankan sambungan deck-ke-ramp dan bentang longitudinal 288 stud yang terukur; buat collision deck sederhana untuk dilalui.
- Key lain pada baris sumber yang sama: `CondetSuspensionFootbridge`. Jangan gabungkan model-model itu ke GLB ini.

## 2. Dimensi dan bukti model

- Unit produksi: Blender unit = Roblox stud. Urutan bounds: X (lebar), Y (tinggi), Z (panjang/kedalaman).
- Bounds terukur X x Y x Z: `(32, 82.75, 288)` studs.
- Kompleksitas GLB terukur: 1,600 vertices, 2,896 triangles.
- Offset pusat prop yang tersimpan: `(0, -36.625, 0)` Roblox studs.

## 3. Geometri dan batas komponen

- Pisahkan hanya komponen yang perlu bergerak, berinteraksi, memakai material berbeda, atau memiliki collider berbeda. Jangan mengubah prop statis menjadi rig animasi tanpa hook dari sumber.
- Bersihkan topology, normal, UV, dan transform sebelum export. Hindari detail yang tidak terbaca pada skala kamera game.
- Bila komponen bergerak atau dilepas, pastikan kontrak mekaniknya ada di source; bila belum, kirim blockout dan tandai keputusan yang menunggu approval.

## 4. Pivot, pemasangan, dan orientasi

- Titik grip senjata tidak berlaku untuk prop ini.
- Offset pusat/origin yang terukur: `(0, -36.625, 0)`.
- Catat arah depan, sisi interaksi, titik tumpu, dan origin. Untuk prop dunia, gunakan ground-origin stabil; untuk gear karakter, sejajarkan dengan referensi limb/tangan yang sesuai.
- Jangan menambah titik grip atau attachment gameplay baru pada prop kecuali hook-nya tercatat dan disetujui.

## 5. Material dan tekstur

- Keluarga material dari sumber: `JakartaInfrastructure`.
- Bake tekstur ke UV image, jangan mengandalkan shader prosedural yang hanya tampil di Blender.
- Jika keluarga sumber menyebut 4-map PBR, sertakan `ColorMap`, `NormalMap`, `MetalnessMap`, dan `RoughnessMap` sesuai resolusi keluarga tersebut.
- Untuk senjata, siapkan Albedo RGB standalone 512 x 512 sebagai Decal fallback Open Cloud; jangan mengandalkan TexturePack GLB sebagai satu-satunya sumber warna.

## 6. Integrasi Roblox dan collision

- Tentukan collision sesuai fungsi aset: collider sederhana hanya pada permukaan yang harus menahan/menghalangi pemain; detail visual kecil jangan sampai menyangkut karakter. Untuk gear karakter/prop yang dipegang, ikuti attachment dan collision state runtime yang ada.
- Pertahankan key aset dan nama file persis seperti di atas. Jangan menambahkan ID cloud, status Done, atau hook gameplay yang tidak tercantum di source.
- Untuk model yang sudah selesai, gunakan metrik dan file lokal sebagai acuan; setiap perubahan bentuk atau pivot harus diperlakukan sebagai revisi.

## 7. Blender, export, dan QA

- Produksi dengan Blender 5.2 dan `bpy`; apply transform sebelum export, periksa normal/UV, dan triangulasi hasil agar mesh konsisten di Roblox.
- Output GLB: `assets\blender\JakartaWorld\CiliwungHighwayBridge.glb`.
- Metrics JSON wajib mencatat `sizeStuds`, jumlah vertex/triangle, pivot offset, serta titik muzzle/grip untuk senjata bila berlaku.
- Preview wajib: depan, samping, atas, 3/4, dan perbandingan skala. Gunakan dummy R15 untuk gear/senjata dan konteks gameplay untuk prop dunia.
- Review silhouette, orientasi, collision footprint, UV seams, dan Albedo sebelum upload. Jangan upload sebelum preview lolos inspeksi.
