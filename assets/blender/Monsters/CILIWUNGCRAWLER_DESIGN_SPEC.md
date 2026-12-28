# CiliwungCrawler - Visual Design & Blender `bpy` Rig Contract

Dokumen ini berisi acuan desain anatomi, referensi hewan/monster, palet warna, dan kontrak objek mesh wajib agar model 3D `CiliwungCrawler` kompatibel langsung dengan sistem rig prosedural Roblox (`MonsterRigBuilder.luau` & `ProceduralMonsterAnim.luau`).

---

## 1. Konsep Utama
`CiliwungCrawler` adalah predator amfibi-reptil mutan bertubuh rendah dan lebar yang bersembunyi di bantaran berlumpur Sungai Ciliwung dan kolong jembatan (`CiliwungHighwayBridge` & `CondetSuspensionFootbridge`). Tubuhnya menyatu dengan pelat drum/besi sungai yang berkarat, menyemburkan **Adhesive/Corrosive Bile** untuk memperlambat gerakan pemain di atas jembatan sempit sebelum menerjang jarak dekat.

---

## 2. Referensi Hewan & Monster (4 Referensi Digabung)
1. **Buaya Muara + Komodo**:
   - Acuan untuk moncong panjang bergerigi penuh gigi tajam, tubuh rendah melebar (*sprawled*), kulit bersisik tebal berlumpur, dan ekor pipih berotot untuk mendorong tubuh saat menerjang.
2. **Salamander Raksasa / Axolotl Mutan**:
   - Acuan untuk insang eksternal bercabang yang menyala panas (`Comp_GillThermalCore`), kulit amfibi basah/berlendir di perut & leher, serta telapak kaki berselaput (*webbed*).
3. **Kura-Kura Aligator (*Alligator Snapping Turtle*)**:
   - Acuan untuk punggung penuh cangkang/pelat drum karat sungai (`Comp_RiverShellPlate`) yang bergerigi dan memantulkan peluru dari atas.
4. **Monster Gaya *Lagiacrus* (Monster Hunter) / *Lurker* Amfibi**:
   - Bahu dan pinggul melebar ke samping (`+-X`), langkah merayap rendah dengan kepala menyapu dekat permukaan tanah/aspal jembatan.

---

## 3. Konvensi Koordinat & Proporsi Blender (`1 unit = 1 stud`)
- **Orientasi Sumbu**:
  - `+Y` = **Depan** (arah moncong menghadap)
  - `+Z` = **Atas**
  - `-X` = **Kiri**, `+X` = **Kanan**
- **Postur Rendah & Panjang**:
  - `HipHeight`: sekitar `1.80 - 2.00` stud (jauh lebih rendah daripada `StalkerHound` `2.60`).
  - Panjang total (moncong ke pangkal ekor): sekitar `6.4 - 7.2` stud (ditambah `Tail` `3.5 - 4.0` stud).
  - Lebar rentang bahu/kaki: sekitar `3.8 - 4.4` stud (lebar menyamping khas buaya/salamander).

---

## 4. Daftar Nama Objek Mesh Wajib (Exact Name, Tanpa `.001`)

### A. 17 Body Parts
- **Kepala, Torso & Ekor**:
  - `Head`: Kepala datar memanjang seperti buaya/komodo dengan rahang bawah lebar dan deretan taring tajam; celah insang berurat di sisi pipi.
  - `OpticVisor`: Sepasang mata amfibi kecil menonjol ke samping atas yang menyala kuning-hijau asam (otomatis `Neon` di Roblox).
  - `UpperTorso`: Lebar dan pipih (*wide-chested*), bahu menjorok ke samping agar kaki depan menapak lebar.
  - `LowerTorso`: Perut memanjang dengan sisi bawah agak menggantung/berlendir.
  - `Tail`: Ekor panjang tebal dan pipih vertikal seperti buaya/salamander dengan sirip tulang/besi karat di bagian atas.
- **4 Kaki Merayap (*Sprawled Reptilian Limbs*)**:
  - `FL_UpperLeg`, `FR_UpperLeg`, `RL_UpperLeg`, `RR_UpperLeg`: Paha/lengan atas menjulur ke samping (`+-X`) lalu menekuk ke bawah.
  - `FL_LowerLeg`, `FR_LowerLeg`, `RL_LowerLeg`, `RR_LowerLeg`: Lengan/betis pendek kekar dengan sirip kulit tipis di sisi belakang.
  - `FL_Foot`, `FR_Foot`, `RL_Foot`, `RR_Foot`: Telapak kaki lebar berselaput (*webbed claws*) dengan 4 cakar pendek tebal.

### B. 4 Destructible Components (`Comp_*`)
- `Comp_RiverShellPlate` (`ArmorPlate`): Pelat drum minyak/besi sungai berkarat yang menyatu dengan punggung atas, melindungi `Comp_GillThermalCore`.
- `Comp_GillThermalCore` (`WeakpointCore`): Organ insang termal bercabang yang menyala oranye-merah panas di tengkuk/punggung atas.
- `Comp_BileSac` (`ElementalSac`): Kantung lembek besar berwarna hijau-kuning beracun di bawah leher / pangkal dada depan. Menjatuhkan `CrawlerBileGland_T2` saat dihancurkan.
- `Comp_LeftWebbedTendon` & `Comp_RightWebbedTendon` (`LegTendon`): Urat/selaput tendon tebal berwarna cyan-hijau pucat di belakang `RL_LowerLeg` & `RR_LowerLeg`.

---

## 5. Palet Warna & Tekstur
- **UV**: Disarankan memakai 3x2 UV atlas `MutantBeast` agar kompatibel langsung dengan `CloudModelLoader.luau` (atau 1 atlas 4-Map PBR).
- **Palet Warna**:
  - **Kulit & Sisik Utama**: Hijau lumut gelap campur abu-abu lumpur (`RGB ~ 46, 58, 48` hingga `72, 82, 68`), *roughness* `0.32 - 0.48`.
  - **Pelat Drum Karat (`Comp_RiverShellPlate`)**: Cokelat karat besi tua & oranye oksida (`RGB ~ 108, 62, 42`), *roughness* `~ 0.78`.
  - **Kantung Empedu & Mata (`Comp_BileSac`, `OpticVisor`)**: Hijau-kuning asam berpendar (`RGB ~ 175, 235, 55`).
  - **Insang Termal (`Comp_GillThermalCore`)**: Oranye-merah bara (`RGB ~ 255, 86, 38`).

---

## 6. Kit Serangan, Armor & Titik Lemah (HZD Part-Break)

### A. Kit Serangan (Chokepoint Jembatan & Bantaran Sungai)
1. **Corrosive Bile Spit (Adhesive Acid Pool)**:
   - Kantung `Comp_BileSac` di leher menyala terang, lalu menyemburkan gumpalan asam lengket yang membentuk genangan korosif di lantai jembatan/tanah selama beberapa detik.
   - Pemain yang menginjak genangan terkena **Slow / Adhesive Movement Penalty** + *damage* asam bertahap, memaksa pemain dodge keluar jalur.
2. **Mud-Slide Lunge (Sergapan Merayap Cepat)**:
   - Menurunkan dada hampir menyentuh lantai lalu meluncur cepat ke depan (`+Y`) dengan dorongan ekor dan kaki berselaput untuk menerkam pemain yang melambat di atas genangan asam, memicu **Bleed** dan knockback sedang.
3. **Amphibious Tail-Whip (Anti-Flank 180 Derajat)**:
   - Jika pemain memutar ke belakang atau terlalu lama menempel di sisi ekor, `Tail` pipihnya menyabet horizontal menyapu area belakang dan samping untuk mendorong pemain menjauh.
4. **Jaw Clamp Snap (Bite Melee)**:
   - Gigitan cepat jarak dekat dengan rahang buayanya jika pemain berada tepat di depan moncong.

### B. Armor yang Dipakai & Titik Lemah
- **Armor Pelindung**:
  - **`Comp_RiverShellPlate`** (`ArmorPlate` di punggung atas): Pelat drum minyak/besi sungai berkarat yang **memantulkan/mengurangi damage peluru biasa** dari arah atas dan depan-atas.
- **Titik Lemah (`Weakpoint` & `Comp_*`)**:
  - **`Comp_GillThermalCore`** (`WeakpointCore` di tengkuk/punggung atas): Tertutup di balik `Comp_RiverShellPlate`. Setelah pelat drumnya hancur, inti insang termal ini terbuka lebar untuk **Critical Damage Multiplier (`2.2x - 2.5x`)** dan memicu *Stagger* panjang.
  - **`Comp_BileSac`** (`ElementalSac` di bawah leher/dada depan): Titik lemah empuk dari depan/samping bawah.
  - **`Comp_LeftWebbedTendon` & `Comp_RightWebbedTendon`** (`LegTendon` di belakang kaki belakang): Titik lemah mobilitas.

### C. Dampak HZD Part-Break Saat Komponen Hancur
- **`Comp_RiverShellPlate` hancur**: Pelat drum terlepas jadi material drop, membuka `Comp_GillThermalCore` secara permanen.
- **`Comp_BileSac` hancur**: Meledak melukai diri sendiri (*Acid Detonate*) dan **mematikan skill Corrosive Bile Spit secara permanen** + menjatuhkan **`CrawlerBileGland_T2`** (bahan *Acid Vial* & upgrade anti-karat `Shotgun`/`SMG`).
- **`Comp_LeftWebbedTendon` / `Comp_RightWebbedTendon` hancur**: Memicu *Leg Collapse* (jatuh tersungkur) dan **mematikan Mud-Slide Lunge** serta memperlambat kecepatan merayapnya secara permanen.
