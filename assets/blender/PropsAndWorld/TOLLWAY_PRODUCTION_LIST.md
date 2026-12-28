# TB Simatupang (JORR) Tollway - 3D Asset Production List & `bpy` Rules

Dokumen ini menjadi acuan produksi paket aset 3D modular untuk **Koridor Tol TB Simatupang (JORR) 1:1** agar seluruh model langsung kompatibel dengan spline generator server, Voxel Terrain carving (`layer = -1` underpass), siklus malam `DayNightService`, dan pipeline 1K 4-Map PBR Open Cloud.

---

## 1. Aset yang Sudah Ada (Batch 2A - Tidak Perlu Dibuat Ulang)
- `CiliwungHighwayBridge` (`AssetId: 122141442001605`) - Jembatan layang sungai
- `JakartaHighwaySignGantry` (`AssetId: 99001475531636`) - Rambu hijau Jasa Marga / JORR
- `WreckedTacticalPickup` (`AssetId: 131931789775869`) - Cover kendaraan taktis
- `WreckedJakartaMinibus` (`AssetId: 110397508869869`) - Cover angkot / minibus macet
- `JakartaJerseyBarrier` (`AssetId: 90786929393289`) - Pembatas beton median

---

## 2. Rules Teknis Wajib (`bpy` & Roblox Pipeline)

1. **Skala & Orientasi Sumbu**:
   - `1 Blender unit = 1 Roblox stud`.
   - `+Y` = **Depan** (arah lajur tol memanjang), `+Z` = **Atas**, `-X` = **Kiri**, `+X` = **Kanan**.
2. **Origin / Pivot**:
   - Letakkan origin tepat di **titik tengah bawah (`z = 0.0`)** di permukaan aspal/tanah agar modul bisa langsung di-snap ke koordinat spline tanpa offset acak.
   - Khusus `TollwayElevated_PierT`, taruh origin (`z = 0.0`) di **permukaan atas pier head** (titik tumpu bawah dek aspal layang), dan julurkan tiangnya ke bawah (`Z: -24.0 -> 0.0`) supaya tetap tertanam rapi ke lembah/tanah miring.
3. **Transform & Penamaan**:
   - Apply Scale & Rotation (`Ctrl+A` / `matrix_world` baked ke mesh) sebelum export `.glb`.
   - Nama objek bersih tanpa akhiran `.001`, `.002`, dst. Export tiap aset sebagai `<AssetName>.glb` ke `assets/blender/PropsAndWorld/`.
4. **Budget Polycount & Performa Mobile**:
   - Modul berulang (`Deck`, `Pier`, `RetainingWall`, `SoundBarrier`, `PJU`, `Guardrail`, `KM_Post`): target **`<= 4,000` tris** per aset.
   - Landmark besar (`TollwayTollGate_GTO`, `TollwayPedestrianJPO_Bridge`): target **`<= 8,500` tris** per aset.
   - Jangan buat part terpisah berlebihan jika bisa digabung menjadi 1 mesh per material/fungsi.
5. **Material, UV & Tekstur (1K 4-Map PBR)**:
   - Gunakan **1 atlas 4-Map PBR `1024x1024`** (`Albedo`, `Normal`, `Metalness`, `Roughness`) bernama `JakartaTollway` (atau petakan ke atlas `JakartaInfrastructure` yang sudah ada).
   - Wajib memiliki UV layer tunggal bernama `UVMap` tanpa overlap kotor untuk area yang dipanggang (*baked*).
   - **PJU & VMS Night Hook**: Pisahkan objek/material rumah lampu LED pada `TollwayTwinLamp_PJU` dan layar LED pada `TollwayVMS_Gantry` (atau beri nama part khusus `LampHead` / `VmsScreen`) agar server bisa memasang `SpotLight` / `SurfaceGui` otomatis saat fase **Malam 7 Menit**.
6. **Clearance & Collision (Gameplay Rules)**:
   - Kolong `TollwayTollGate_GTO` dan `TollwayPedestrianJPO_Bridge` wajib memiliki tinggi bebas minimal **`13.5` stud** agar `WendigoWalker` (`10.29` stud) dan pemain bisa lewat tanpa nyangkut.
   - Anak tangga pada `TollwayPedestrianJPO_Bridge` wajib memiliki kemiringan atau undakan walkable (`step <= 1.2` stud atau ramp halus tak terlihat) agar pemain bisa naik tanpa terjebak untuk melakukan *Scouting* `[C]`.

---

## 3. Production List - 9 Modul Baru Tol TB Simatupang (JORR)

### A. Struktur Jalan & Elevasi Modular (`Spline Snap`)

| No | Nama Aset (`.glb`) | Dimensi (Stud `X x Y x Z`) | Deskripsi & Detail Wajib |
| --- | --- | --- | --- |
| 1 | `TollwayDeck_Straight32` | `28.0 x 32.0 x 1.6` (`Z: -1.6 -> 0.0`) | Segmen dek tol 3 lajur + bahu jalan. Permukaan aspal kasar, marka garis putih putus-putus, garis bahu kuning menerus di tepi luar, dan kanstin beton tipis. |
| 2 | `TollwayElevated_PierT` | `26.0 x 5.0 x 24.0` (`Z: -24.0 -> 0.0`) | Pilar beton T-Pier + *pier head* melebar menopang dek layang di segmen `layer = 1` & jembatan Ciliwung. Kolom segi delapan/chamfer dengan noda rembesan air hujan. |
| 3 | `TollwayRetainingWall_32` | `2.4 x 32.0 x 18.0` (`Z: 0.0 -> +18.0`) | Dinding beton penahan tanah untuk segmen underpass (`layer = -1` Pasar Minggu - Ampera). Berrib vertikal, lubang pipa drainase, dan bercak lumut lembap di bawah. |
| 4 | `TollwaySoundBarrier_16` | `0.6 x 16.0 x 9.0` (`Z: 0.0 -> +9.0`) | Panel peredam suara sisi arteri (`layer = 0`). Tiang H-beam tiap `4.0` stud dengan panel akustik hijau-abu kusam/karat; beberapa panel boleh miring/bolong untuk celah tembak. |

### B. Props Khas Jalan Tol Indonesia (Jasa Marga / JORR Style)

| No | Nama Aset (`.glb`) | Dimensi (Stud `X x Y x Z`) | Deskripsi & Detail Wajib |
| --- | --- | --- | --- |
| 5 | `TollwayTwinLamp_PJU` | `10.0 x 1.6 x 18.0` (`Z: 0.0 -> +18.0`) | Tiang lampu tol kembar di median tengah. Tiang baja galvanis tirus, pondasi baut beton, dua lengan lengkung ke `+-X`, dan rumah lampu LED kotak (`LampHead`). |
| 6 | `TollwayGuardrail_WBeam16` | `0.8 x 16.0 x 2.6` (`Z: 0.0 -> +2.6`) | Pagar besi pengaman W-Beam bergelombang di atas tiang H pendek tiap `4.0` stud dengan reflektor mata kucing di tiap tiang. |
| 7 | `TollwayTollGate_GTO` | `42.0 x 18.0 x 20.0` (kolong `>= 13.5`) | Gerbang Tol Otomatis terbengkalai di `Ring1Checkpoint`. Atap kanopi trapesium JORR, papan jalur (*e-Toll Only / Truk*), 3 pulau gardu bilik kaca pecah + mesin tap, dan palang patah. |
| 8 | `TollwayPedestrianJPO_Bridge` | `66.0 x 5.5 x 22.0` (dek `Z = 14.5`) | JPO rangka baja kawat biru-karat melintang di atas Tol + Arteri. Dilengkapi **tangga akses naik-turun** di kedua ujung (`+-X`) yang walkable untuk *scouting* `[C]` dan pagar sangkar kawat atas. |
| 9 | `TollwayVMS_SignAndKM` | `VMS_Gantry`: lebar `22.0`, kolong `>= 13.5` / `KM_Post`: `1.0 x 0.4 x 2.8` | Paket 2 objek (atau dipisah): `TollwayVMS_Gantry` (tiang kantilever dengan kotak layar LED `VmsScreen` untuk teks darurat evakuasi) dan `TollwayKM_Post` (patok KM tol biru + *Yellow Crash Barrel* percabangan ramp). |
