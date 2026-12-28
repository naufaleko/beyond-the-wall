# Spesifikasi Produksi Model: `FrontierRifle`

- Tipe aset: Weapon
- Kategori sumber: 1.1 Senjata (Weapons)
- Status produksi: Pending
- GLB lokal saat ini: `tidak terdaftar`
- Target output Blender: `assets\blender\Firearms\FrontierRifle.glb`
- Status penggunaan: Masih pending. Ikuti brief sumber; keputusan yang belum tercatat harus disetujui sebelum final mesh.

## 1. Fungsi dan batas desain

- Brief sumber: Senjata dan statistik sudah ada di `WeaponConfig`, `BackpackConfig`, dan `PistolService`; mesh GLB khusus belum terdaftar, saat ini bentuknya dibuat dari `Part`. Kapasitas magasin gameplay: 8.
- Rifle gameplay untuk pool Heavy .308 dengan magasin delapan butir; tampilan saat ini masih dibuat dari Part.
- Bentuk siluet rifle dua tangan dengan stock, receiver, barrel, sight, fore-end, dan magwell magasin lepas.

## 2. Dimensi dan bukti model

- Unit produksi: Blender unit = Roblox stud. Urutan bounds: X (lebar), Y (tinggi), Z (panjang/kedalaman).
- Bounds target: belum ditetapkan di sumber. Tentukan dari skala R15 atau prop pembanding yang sudah ada, lalu isi `sizeStuds` sebelum export final.
- Budget mesh numerik: belum ditetapkan sumber. Setujui setelah blockout dan catat jumlah vertex/triangle di metrics JSON.
- Pivot belum terukur. Pilih origin yang sesuai fungsi, lalu catat offset-nya di metrics JSON.
- Gate sebelum upload: lengkapi bounds, jumlah vertex/triangle, pivot/center offset, dan preview render; jangan mengganti nilai yang belum ada dengan angka tebakan.

## 3. Geometri dan batas komponen

- Buat satu mesh utama firearm/melee. Aksesori yang memiliki AssetKey sendiri tetap diekspor sebagai file terpisah dan harus cocok secara fisik.
- Bersihkan topology, normal, UV, dan transform sebelum export. Hindari detail yang tidak terbaca pada skala kamera game.
- Bila komponen bergerak atau dilepas, pastikan kontrak mekaniknya ada di source; bila belum, kirim blockout dan tandai keputusan yang menunggu approval.

## 4. Titik grip, pivot, dan orientasi

- Unit: 1 Blender unit = 1 stud. Titik `Handle` utama berada di `(0, 0, 0)`.
- Blender `+Y` menuju muzzle dan `+Z` ke atas. Catat rotasi grip agar hasil equip sejajar dengan pose R15.
- Offset mesh dari `Handle` yang terukur: `belum tersedia; ukur dan simpan di metrics JSON`.
- Titik muzzle dari `Handle` pada Roblox local X/Y/Z: `belum tersedia; ukur di ujung barrel dan simpan di metrics JSON`.
- `SecondHandle`: wajib di titik grip support pada handguard/fore-end/gagang; ukur posisi dan orientasinya setelah dicocokkan dengan tangan kiri R15.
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
- Output GLB: `assets\blender\Firearms\FrontierRifle.glb`.
- Metrics JSON wajib mencatat `sizeStuds`, jumlah vertex/triangle, pivot offset, serta titik muzzle/grip untuk senjata bila berlaku.
- Preview wajib: depan, samping, atas, 3/4, dan perbandingan skala. Gunakan dummy R15 untuk gear/senjata dan konteks gameplay untuk prop dunia.
- Review silhouette, orientasi, collision footprint, UV seams, dan Albedo sebelum upload. Jangan upload sebelum preview lolos inspeksi.
