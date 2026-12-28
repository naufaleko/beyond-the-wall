# Spesifikasi Produksi Model: `RukoRollingDoor_Enterable`

- Tipe aset: Prop
- Kategori sumber: 1.5 Environment & Landmark Map (`SandboxWorldBuilder.luau` & `ZoneConfig.luau`)
- Status produksi: Done
- GLB lokal saat ini: `assets\blender\JakartaWorld\RukoRollingDoor_Enterable.glb`
- Target output Blender: `assets\blender\JakartaWorld\RukoRollingDoor_Enterable.glb`
- Status penggunaan: Selesai dan memiliki GLB lokal. Gunakan bagian ini sebagai spesifikasi referensi; jangan mengganti aset kecuali ada revisi yang disetujui.

## 1. Fungsi dan batas desain

- Brief sumber: **Sudah jadi** (`RukoRollingDoor_Enterable = 116043711431226` x66 lantai dasar CQB `13.9` stud menghadap jalan `-Z` + pintu belakang, `RukoRowBlock_Closed = 108749544253324` x94 3-fasad ruko berbeda, `KampungHouse_Breached = 102815002260223` x76 rumah 2 lantai loteng jebol 4-arah `13.3` stud, `KampungClusterBlock = 137176915368797` x212, `JakartaKampungPortal = 86197696123278` x54; 1K 4-Map PBR `JakartaKampungRuko`).
- Ruko Pasar Minggu selesai dan bisa dimasuki, dengan ruang CQB lantai dasar 13.9 stud dan pintu belakang.
- Jaga bukaan rolling door depan, pintu keluar belakang, dan jalur interior tetap terbuka; sisi jalan utama menghadap `-Z`.
- Key lain pada baris sumber yang sama: `RukoRowBlock_Closed`, `KampungHouse_Breached`, `KampungClusterBlock`, `JakartaKampungPortal`. Jangan gabungkan model-model itu ke GLB ini.

## 2. Dimensi dan bukti model

- Unit produksi: Blender unit = Roblox stud. Urutan bounds: X (lebar), Y (tinggi), Z (panjang/kedalaman).
- Bounds terukur X x Y x Z: `(20.4, 36.7, 25.185)` studs.
- Kompleksitas GLB terukur: 654 vertices, 1,196 triangles.
- Offset pusat prop yang tersimpan: `(0, 11.85, 0)` Roblox studs.

## 3. Geometri dan batas komponen

- Pisahkan hanya komponen yang perlu bergerak, berinteraksi, memakai material berbeda, atau memiliki collider berbeda. Jangan mengubah prop statis menjadi rig animasi tanpa hook dari sumber.
- Bersihkan topology, normal, UV, dan transform sebelum export. Hindari detail yang tidak terbaca pada skala kamera game.
- Bila komponen bergerak atau dilepas, pastikan kontrak mekaniknya ada di source; bila belum, kirim blockout dan tandai keputusan yang menunggu approval.

## 4. Pivot, pemasangan, dan orientasi

- Titik grip senjata tidak berlaku untuk prop ini.
- Offset pusat/origin yang terukur: `(0, 11.85, 0)`.
- Catat arah depan, sisi interaksi, titik tumpu, dan origin. Untuk prop dunia, gunakan ground-origin stabil; untuk gear karakter, sejajarkan dengan referensi limb/tangan yang sesuai.
- Jangan menambah titik grip atau attachment gameplay baru pada prop kecuali hook-nya tercatat dan disetujui.

## 5. Material dan tekstur

- Keluarga material dari sumber: `JakartaKampungRuko`.
- Bake tekstur ke UV image, jangan mengandalkan shader prosedural yang hanya tampil di Blender.
- Jika keluarga sumber menyebut 4-map PBR, sertakan `ColorMap`, `NormalMap`, `MetalnessMap`, dan `RoughnessMap` sesuai resolusi keluarga tersebut.
- Untuk senjata, siapkan Albedo RGB standalone 512 x 512 sebagai Decal fallback Open Cloud; jangan mengandalkan TexturePack GLB sebagai satu-satunya sumber warna.

## 6. Integrasi Roblox dan collision

- Tentukan collision sesuai fungsi aset: collider sederhana hanya pada permukaan yang harus menahan/menghalangi pemain; detail visual kecil jangan sampai menyangkut karakter. Untuk gear karakter/prop yang dipegang, ikuti attachment dan collision state runtime yang ada.
- Pertahankan key aset dan nama file persis seperti di atas. Jangan menambahkan ID cloud, status Done, atau hook gameplay yang tidak tercantum di source.
- Untuk model yang sudah selesai, gunakan metrik dan file lokal sebagai acuan; setiap perubahan bentuk atau pivot harus diperlakukan sebagai revisi.

## 7. Blender, export, dan QA

- Produksi dengan Blender 5.2 dan `bpy`; apply transform sebelum export, periksa normal/UV, dan triangulasi hasil agar mesh konsisten di Roblox.
- Output GLB: `assets\blender\JakartaWorld\RukoRollingDoor_Enterable.glb`.
- Metrics JSON wajib mencatat `sizeStuds`, jumlah vertex/triangle, pivot offset, serta titik muzzle/grip untuk senjata bila berlaku.
- Preview wajib: depan, samping, atas, 3/4, dan perbandingan skala. Gunakan dummy R15 untuk gear/senjata dan konteks gameplay untuk prop dunia.
- Review silhouette, orientasi, collision footprint, UV seams, dan Albedo sebelum upload. Jangan upload sebelum preview lolos inspeksi.
