# RukoLurker - Visual Design & Blender `bpy` Rig Contract

Dokumen ini berisi acuan desain anatomi, referensi hewan, palet warna, dan kontrak objek mesh wajib agar model 3D `RukoLurker` kompatibel langsung dengan sistem rig prosedural Roblox (`MonsterRigBuilder.luau` & `ProceduralMonsterAnim.luau`).

---

## 1. Konsep Utama
`RukoLurker` adalah predator penyergap *indoor* yang mendiami reruntuhan ruko lembap dan gelap di Ring 2. Berbeda dari `StalkerHound` (hyena/serigala) dan `ArmoredBehemoth` (badak/beruang), `RukoLurker` bertubuh pucat tanpa mata yang berburu sepenuhnya mengandalkan **pendengaran akustik**. Jika mendengar tembakan keras, ia akan menggembungkan kantung tenggorokannya dan memekik untuk memanggil `StalkerHound` / `NocturnalAlphaHound` di radius 110 stud.

---

## 2. Referensi Hewan (4 Hewan Digabung)
1. **Kelelawar Vampir (*Desmodus rotundus*) + Aye-Aye**:
   - Acuan untuk kepala pesek tanpa mata, daun telinga tulang lebar seperti parabola radar, serta lengan depan panjang dengan cakar panjang untuk merangkak dan mencengkeram lantai beton.
2. **Katak Tebu / Monyet Siamang**:
   - Acuan untuk kantung suara tenggorokan (`Comp_VocalSac`) yang kenyal, berurat, dan menggembung di bawah rahang hingga dada atas.
3. **Tikus Tanah Tanpa Bulu (*Naked Mole Rat*)**:
   - Acuan untuk kulit pucat abu-abu keriput agak basah, tulang rusuk dan tulang belakang menonjol, serta taring depan yang terlihat tanpa bulu.
4. **Kucing Liar / Belalang Sembah**:
   - Acuan untuk punggung membungkuk (*hunched*), pinggang ramping (*tucked waist*), dan kaki belakang tipe *digitigrade* dengan tendon Achilles terekspos untuk menerkam mendadak.

---

## 3. Konvensi Koordinat & Skala Blender
- **Skala**: `1 Blender unit = 1 Roblox stud`
- **Orientasi Sumbu**:
  - `+Y` = **Depan** (arah kepala menghadap)
  - `+Z` = **Atas**
  - `-X` = **Kiri**, `+X` = **Kanan**
- **Origin & Lantai**:
  - Pusat root/pelvis berada di `(0, 0, 0)` dengan `HipHeight = 2.60`.
  - Telapak kaki menyentuh lantai di `ground_z = -2.55`.
- **Dimensi Ideal**:
  - Total panjang (moncong ke pangkal ekor): `5.2 - 5.8` stud.
  - Tinggi punggung/bahu dari lantai (`ground_z`): `3.2 - 3.6` stud (membungkuk rendah agar muat masuk pintu ruko).
  - Lebar rentang pelat telinga `Comp_AcousticCrest`: `2.2 - 2.6` stud.

---

## 4. Daftar Nama Objek Mesh Wajib (Exact Name, Tanpa `.001`)

### A. 17 Body Parts
- **Torso, Kepala & Ekor**:
  - `UpperTorso`: Dada dan bahu lebih lebar serta lebih tinggi dari pinggul, miring menunduk ke depan. Tulang belikat, tulang rusuk, dan punuk ruas tulang belakang menonjol tajam.
  - `LowerTorso`: Pinggang cekung/ramping yang melebar sedikit ke arah panggul.
  - `Head`: Tengkorak pendek lebar, moncong pesek/tumpul, tanpa rongga mata (tertutup kulit pucat/jaringan parut), memiliki lubang hidung besar ke depan dan 2 taring tipis.
  - `OpticVisor`: Celah sensorik tipis horizontal (atau bentuk V/Y terbalik) di dahi/pelipis tanpa bola mata. Di Roblox otomatis dirender sebagai `Neon`.
  - `Tail`: Ekor ramping beruas-ruas keras dengan ujung runcing seperti tulang ekor untuk penyeimbang.
- **Lengan Depan (Lebih Panjang, Merangkak & Mencabik)**:
  - `FL_UpperLeg`, `FR_UpperLeg`: Lengan atas berotot kering, bahu menonjol agak keluar (`+-X`).
  - `FL_LowerLeg`, `FR_LowerLeg`: Lengan bawah ramping panjang dengan sirip tulang tipis di siku.
  - `FL_Foot`, `FR_Foot`: Cakar depan panjang (gaya Aye-aye, 3 jari bengkok mencengkeram lantai).
- **Kaki Belakang (Pegas Lompatan *Digitigrade*)**:
  - `RL_UpperLeg`, `RR_UpperLeg`: Paha belakang ramping menghadap miring ke depan-atas.
  - `RL_LowerLeg`, `RR_LowerLeg`: Betis *digitigrade* menyiku tajam ke belakang.
  - `RL_Foot`, `RR_Foot`: Telapak sempit memanjang ke depan dengan 2-3 cakar penahan di `z = -2.55`.

### B. 4 Destructible Components (`Comp_*`)
- `Comp_AcousticCrest`: Sepasang pelat tulang daun telinga kelelawar di mahkota & sisi `Head`, melebar ke `+-X` dan melengkung sedikit ke belakang (`-Y`).
- `Comp_VocalSac`: Kantung suara kenyal berurat di bawah rahang / depan `UpperTorso` (`+Y`, `-Z` dari kepala). Menjatuhkan `VocalSac_T1` saat dihancurkan dengan *Clean Tear* melee.
- `Comp_LeftLegTendon`: Kabel tendon Achilles tebal yang menempel di belakang (`-Y`) dari `RL_LowerLeg`.
- `Comp_RightLegTendon`: Kabel tendon Achilles tebal yang menempel di belakang (`-Y`) dari `RR_LowerLeg`.

---

## 5. Material, UV & Palet Warna
- **UV**: Disarankan 1 atlas material PBR bersih (atau memakai 3x2 UV atlas `MutantBeast` seperti di `build_monsters_hzd.py`).
- **Palet Warna**:
  - **Kulit Utama**: Abu-abu pucat keputihan campur debu beton lembap (`RGB ~ 98, 92, 86` hingga `132, 122, 114`), *roughness* `0.38 - 0.55` (sedikit lembap/licin).
  - **Tulang / `Comp_AcousticCrest` / Cakar / Spine**: Gading tulang tua / kapur kusam (`RGB ~ 178, 168, 152`), *roughness* `~ 0.75`.
  - **`Comp_VocalSac` & `OpticVisor`**: Hijau lumut pendar pucat (`RGB ~ 165, 240, 145`) agar kontras dan terbaca jelas dalam gelap.
  - **Tendon (`Comp_LeftLegTendon` / `Comp_RightLegTendon`)**: Urat kebiruan/teal pucat (`RGB ~ 115, 212, 198`).
