# Spesifikasi Produksi Model: `BlockPistol`

- Tipe aset: Weapon
- Kategori sumber: 1.1 Senjata (Weapons)
- Status produksi: Done
- GLB lokal saat ini: `assets\blender\Firearms\BlockPistol.glb`
- Target output Blender: `assets\blender\Firearms\BlockPistol.glb`
- Status penggunaan: Selesai dan memiliki GLB lokal. Gunakan bagian ini sebagai spesifikasi referensi; jangan mengganti aset kecuali ada revisi yang disetujui.

## 1. Fungsi dan batas desain

- Brief sumber: **Sudah jadi** (`AssetId: 102111606933806`, 1K 4-Map PBR `Firearms`, `MuzzlePoint` di `(0, 0.58, -1.44)`).
- Pistol kompak yang sudah ada dengan magasin 12 butir dari pool Light.
- Pertahankan titik muzzle terukur dan pastikan magasin 12 butir terpisah cocok dengan magwell yang ada.

## 2. Dimensi dan bukti model

- Unit produksi: Blender unit = Roblox stud. Urutan bounds: X (lebar), Y (tinggi), Z (panjang/kedalaman).
- Bounds terukur X x Y x Z: `(0.38, 1.42, 1.822)` studs.
- Kompleksitas GLB terukur: 852 vertices, 1,560 triangles.
- Offset mesh terhadap `Handle`: `(0, 0.105, -0.5288)` Roblox local studs.

## 3. Geometri dan batas komponen

- Buat satu mesh utama firearm/melee. Aksesori yang memiliki AssetKey sendiri tetap diekspor sebagai file terpisah dan harus cocok secara fisik.
- Bersihkan topology, normal, UV, dan transform sebelum export. Hindari detail yang tidak terbaca pada skala kamera game.
- Bila komponen bergerak atau dilepas, pastikan kontrak mekaniknya ada di source; bila belum, kirim blockout dan tandai keputusan yang menunggu approval.

## 4. Titik grip, pivot, dan orientasi

- Unit: 1 Blender unit = 1 stud. Titik `Handle` utama berada di `(0, 0, 0)`.
- Blender `+Y` menuju muzzle dan `+Z` ke atas. Catat rotasi grip agar hasil equip sejajar dengan pose R15.
- Offset mesh dari `Handle` yang terukur: `(0, 0.105, -0.5288)`.
- Titik muzzle dari `Handle` pada Roblox local X/Y/Z: `(0, 0.58, -1.44)`.
- Satu titik grip utama; tidak perlu titik grip support kedua.
- Tandai magwell, arah magazine insertion, dan sisi ejection di metrics bila mekanismenya relevan.

## 5. Material dan tekstur

- Keluarga material dari sumber: `Firearms`.
- Bake tekstur ke UV image, jangan mengandalkan shader prosedural yang hanya tampil di Blender.
- Jika keluarga sumber menyebut 4-map PBR, sertakan `ColorMap`, `NormalMap`, `MetalnessMap`, dan `RoughnessMap` sesuai resolusi keluarga tersebut.
- Untuk senjata, siapkan Albedo RGB standalone 512 x 512 sebagai Decal fallback Open Cloud; jangan mengandalkan TexturePack GLB sebagai satu-satunya sumber warna.

## 6. Integrasi Roblox dan collision

- Mesh senjata adalah visual tool. Pertahankan hitbox, raycast, muzzle, dan respons fisik pada implementasi Roblox yang ada; jangan menambah hitbox gameplay dari mesh visual.
- Pertahankan key aset dan nama file persis seperti di atas. Jangan menambahkan ID cloud, status Done, atau hook gameplay yang tidak tercantum di source.
- Untuk model yang sudah selesai, gunakan metrik dan file lokal sebagai acuan; setiap perubahan bentuk atau pivot harus diperlakukan sebagai revisi.

## 7. Blender, export, dan QA

- Produksi dengan Blender 5.2 dan `bpy`; apply transform sebelum export, periksa normal/UV, dan triangulasi hasil agar mesh konsisten di Roblox.
- Output GLB: `assets\blender\Firearms\BlockPistol.glb`.
- Metrics JSON wajib mencatat `sizeStuds`, jumlah vertex/triangle, pivot offset, serta titik muzzle/grip untuk senjata bila berlaku.
- Preview wajib: depan, samping, atas, 3/4, dan perbandingan skala. Gunakan dummy R15 untuk gear/senjata dan konteks gameplay untuk prop dunia.
- Review silhouette, orientasi, collision footprint, UV seams, dan Albedo sebelum upload. Jangan upload sebelum preview lolos inspeksi.
