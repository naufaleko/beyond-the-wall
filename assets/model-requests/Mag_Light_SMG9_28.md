# Spesifikasi Produksi Model: `Mag_Light_SMG9_28`

- Tipe aset: Prop
- Kategori sumber: Daftar Aset Magazine dan Amunisi
- Status produksi: Pending
- GLB lokal saat ini: `tidak terdaftar`
- Target output Blender: `assets\blender\PropsAndWorld\Mag_Light_SMG9_28.glb`
- Status penggunaan: Masih pending. Ikuti brief sumber; keputusan yang belum tercatat harus disetujui sebelum final mesh.

## 1. Fungsi dan batas desain

- Brief sumber: Magasin lengkung 28 butir; cocokkan siluet dengan magasin yang menempel pada model SMG.
- Magasin lengkung 28 butir untuk `BlockSMG` di pool Light bersama.
- Cocokkan siluet dan magwell magasin SMG; arah lengkung dan pemasangan harus jelas.

## 2. Dimensi dan bukti model

- Unit produksi: Blender unit = Roblox stud. Urutan bounds: X (lebar), Y (tinggi), Z (panjang/kedalaman).
- Bounds target: belum ditetapkan di sumber. Tentukan dari skala R15 atau prop pembanding yang sudah ada, lalu isi `sizeStuds` sebelum export final.
- Budget mesh numerik: belum ditetapkan sumber. Setujui setelah blockout dan catat jumlah vertex/triangle di metrics JSON.
- Pivot belum terukur. Pilih origin yang sesuai fungsi, lalu catat offset-nya di metrics JSON.
- Gate sebelum upload: lengkapi bounds, jumlah vertex/triangle, pivot/center offset, dan preview render; jangan mengganti nilai yang belum ada dengan angka tebakan.

## 3. Geometri dan batas komponen

- Pisahkan hanya komponen yang perlu bergerak, berinteraksi, memakai material berbeda, atau memiliki collider berbeda. Jangan mengubah prop statis menjadi rig animasi tanpa hook dari sumber.
- Bersihkan topology, normal, UV, dan transform sebelum export. Hindari detail yang tidak terbaca pada skala kamera game.
- Bila komponen bergerak atau dilepas, pastikan kontrak mekaniknya ada di source; bila belum, kirim blockout dan tandai keputusan yang menunggu approval.

## 4. Pivot, pemasangan, dan orientasi

- Titik grip senjata tidak berlaku untuk prop ini.
- Offset pusat/origin yang terukur: `belum tersedia; pilih titik tumpu sesuai fungsi lalu catat di metrics JSON`.
- Catat arah depan, sisi interaksi, titik tumpu, dan origin. Untuk prop dunia, gunakan ground-origin stabil; untuk gear karakter, sejajarkan dengan referensi limb/tangan yang sesuai.
- Jangan menambah titik grip atau attachment gameplay baru pada prop kecuali hook-nya tercatat dan disetujui.

## 5. Material dan tekstur

- Keluarga material dari sumber: `Firearms`.
- Bake tekstur ke UV image, jangan mengandalkan shader prosedural yang hanya tampil di Blender.
- Jika keluarga sumber menyebut 4-map PBR, sertakan `ColorMap`, `NormalMap`, `MetalnessMap`, dan `RoughnessMap` sesuai resolusi keluarga tersebut.
- Untuk senjata, siapkan Albedo RGB standalone 512 x 512 sebagai Decal fallback Open Cloud; jangan mengandalkan TexturePack GLB sebagai satu-satunya sumber warna.

## 6. Integrasi Roblox dan collision

- Tentukan collision sesuai fungsi aset: collider sederhana hanya pada permukaan yang harus menahan/menghalangi pemain; detail visual kecil jangan sampai menyangkut karakter. Untuk gear karakter/prop yang dipegang, ikuti attachment dan collision state runtime yang ada.
- Pertahankan key aset dan nama file persis seperti di atas. Jangan menambahkan ID cloud, status Done, atau hook gameplay yang tidak tercantum di source.
- Untuk model yang sudah selesai, gunakan metrik dan file lokal sebagai acuan; setiap perubahan bentuk atau pivot harus diperlakukan sebagai revisi.

## 7. Blender, export, dan QA

- Produksi dengan Blender 5.2 dan `bpy`; apply transform sebelum export, periksa normal/UV, dan triangulasi hasil agar mesh konsisten di Roblox.
- Output GLB: `assets\blender\PropsAndWorld\Mag_Light_SMG9_28.glb`.
- Metrics JSON wajib mencatat `sizeStuds`, jumlah vertex/triangle, pivot offset, serta titik muzzle/grip untuk senjata bila berlaku.
- Preview wajib: depan, samping, atas, 3/4, dan perbandingan skala. Gunakan dummy R15 untuk gear/senjata dan konteks gameplay untuk prop dunia.
- Review silhouette, orientasi, collision footprint, UV seams, dan Albedo sebelum upload. Jangan upload sebelum preview lolos inspeksi.
