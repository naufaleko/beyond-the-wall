# CinderGoliath - Visual Design, Spawn, Combat Kit & Blender `bpy` Rig Contract

Dokumen ini berisi spesifikasi lengkap untuk **Monster 3D #4: `CinderGoliath`** (Ring 3 Volcanic Apex Boss), mencakup lokasi spawn, referensi anatomi, kontrak objek mesh Blender `bpy`, palet warna PBR, kit serangan boss, mekanik armor anti-peluru, dan dampak HZD part-break.

---

## 1. Konsep Utama & Lokasi Spawn
- **Peran**: Apex Boss Tier 3 penguasa zona paling berbahaya di map.
- **Lokasi Spawn**:
  - **Arena Utama**: Kawah **`Ring3GroundZero`** (pusat ledakan/kawah vulkanik Ring 3) dan lereng reruntuhan **`Ring3ScorchedShell`** di sekitarnya (`ZoneId = "Ring3GroundZero"`, Danger Ring 3).
  - **Aturan Patroli**: Berpatroli berat mengelilingi bibir kawah dan reruntuhan beton hangus, dengan *aggro range* luas dan *leash* area kawah Ring 3.

---

## 2. Referensi Hewan & Monster (4 Referensi Digabung)
1. **Gorila Silverback Raksasa**:
   - Acuan untuk bahu super lebar, punggung membungkuk masif, lengan depan raksasa bertumpu pada buku jari (*knuckle-walking*), dan dada bidang tempat inti tungku berada.
2. **Badak / Gajah Purba Berkulit Batu**:
   - Acuan untuk kaki belakang pendek kekar seperti pilar batu serta lapisan kulit tebal berkerak keras.
3. **Golem Basalt & Slag Besi Leleh**:
   - Acuan untuk lempengan batu basalt heksagonal hitam arang yang retak-retak memperlihatkan aliran magma/slag besi cair berpendar di sela-sela otot.
4. **Fireclaw / Thunderjaw (Horizon Zero Dawn)**:
   - Acuan untuk tungku reaktor terbuka di dada (`FurnaceReactorCore`) yang terlindungi oleh pelat kerak kaki & bahu, serta serangan *ground slam* seismik.

---

## 3. Konvensi Koordinat & Proporsi Blender (`1 unit = 1 stud`)
- **Orientasi Sumbu**:
  - `+Y` = **Depan** (arah wajah menghadap)
  - `+Z` = **Atas**
  - `-X` = **Kiri**, `+X` = **Kanan**
- **Proporsi Boss Skala Raksasa (`Scale ~ 2.0x`)**:
  - `HipHeight`: sekitar `5.40 - 6.00` stud.
  - Tinggi total (telapak kaki ke puncak bahu/tanduk slag): sekitar `11.5 - 13.5` stud.
  - Lebar rentang bahu (`FL` ke `FR`): sekitar `7.5 - 8.8` stud.

---

## 4. Daftar Nama Objek Mesh Wajib (Exact Name, Tanpa `.001`)

### A. 17 Body Parts
- **Kepala, Torso & Ekor**:
  - `Head`: Tengkorak batu basalt berat berahang kotak dengan taring besi leleh yang menonjol.
  - `OpticVisor`: Celah mata bara api sempit menyala merah-oranye terang di balik visor batu dahi (otomatis `Neon` di Roblox).
  - `UpperTorso`: Dada dan bahu raksasa berlapis kerak basalt retak dengan celah magma berpendar di tulang rusuk.
  - `LowerTorso`: Pinggang dan panggul kokoh berlapis lempeng batu vulkanik.
  - `Tail`: Ekor pendek tebal seperti gada/palu batu slag besi untuk penyeimbang dan hantaman belakang.
- **Lengan Depan Raksasa (*Knuckle-Walker*)**:
  - `FL_UpperLeg`, `FR_UpperLeg`: Lengan atas masif berotot batu-magma.
  - `FL_LowerLeg`, `FR_LowerLeg`: Lengan bawah tebal berbalut kerak slag kasar.
  - `FL_Foot`, `FR_Foot`: Kepalan/cakar batu raksasa bertumpu ke tanah.
- **Kaki Belakang Pilar**:
  - `RL_UpperLeg`, `RR_UpperLeg`: Paha kekar pendek.
  - `RL_LowerLeg`, `RR_LowerLeg`: Betis pilar batu.
  - `RL_Foot`, `RR_Foot`: Telapak kaki lebar berat seperti gajah/badak.

### B. Destructible Components (`Comp_*`)
Untuk kompatibilitas langsung dengan sistem komponen `MonsterComponentService.luau`:
- `Comp_LeftArmorPlate` (`SlagShoulderPlate L`): Pelat kerak slag besi raksasa di bahu kiri.
- `Comp_RightArmorPlate` (`SlagShoulderPlate R`): Pelat kerak slag besi raksasa di bahu kanan.
- `Comp_SpineCore` (`FurnaceReactorCore`): Inti tungku reaktor magma di dada/punggung atas (Weakpoint utama).
- `Comp_AcidSac` (`MagmaVentSac`): Kantung/katup tekanan magma cair di bawah leher/dada samping.
- `Comp_LeftLegTendon` (`BasaltGreavePlate L`): Pelindung kerak basalt & tendon kaki belakang kiri.
- `Comp_RightLegTendon` (`BasaltGreavePlate R`): Pelindung kerak basalt & tendon kaki belakang kanan.

---

## 5. Palet Warna & Tekstur PBR
- **UV**: Disarankan memakai 3x2 UV atlas `MutantBeast` atau 1 atlas 4-Map PBR `CinderGoliath`.
- **Palet Warna**:
  - **Kerak Basalt Utama**: Hitam arang vulkanik (`RGB ~ 28, 26, 28` hingga `48, 44, 46`), *roughness* tinggi (`0.82 - 0.92`).
  - **Slag Besi Berkarat**: Abu-abu metalik gelap bernoda karat (`RGB ~ 76, 56, 48`), *metalness* sedang (`0.55 - 0.75`).
  - **Retakan Magma, `OpticVisor` & `FurnaceReactorCore`**: Oranye-merah pijar panas (`RGB ~ 255, 92, 24` hingga `255, 196, 64`).

---

## 6. Kit Serangan Apex Boss, Armor & Titik Lemah (HZD Part-Break)

### A. Mekanik Armor Anti-Peluru (Wajib Taktik Tim/Alat)
- Seluruh pelat `BasaltGreavePlate` dan `SlagShoulderPlate` **memantulkan/meredam peluru biasa** hampir sepenuhnya saat masih keras.
- Pemain didorong memakai **Acid Vial Bomb** untuk melunakkan pelat kerak, lalu menghancurkannya dengan **Melee Heavy Tear** agar `FurnaceReactorCore` terbuka untuk ditembak senjata berat (`BlockShotgun` / `FrontierRifle`).

### B. Kit Serangan Boss
1. **Volcanic Ground Slam (Seismic Shockwave)**:
   - Mengangkat kedua lengan raksasa lalu menghantam tanah, memicu gelombang kejut radial + semburan bara api di radius `16 - 20` stud (memicu *Stumble* / *FullRagdoll* jika tidak di-dodge).
2. **Molten Slag Charge**:
   - Menundukkan bahu slag dan menyeruduk lurus dengan kecepatan tinggi melintasi kawah `Ring3GroundZero`.
3. **Furnace Vent Eruption (AOE Thermal)**:
   - Membuka katup `MagmaVentSac` dan menyemburkan hujan proyektil slag panas melengkung yang membakar area sekitar.
4. **Tail-Club Sweep**:
   - Ayunan ekor gada batu untuk menghalau pemain yang mencoba menembak punggung dari belakang.

### C. Dampak HZD Part-Break & Material Drop Tier 3
- **`Comp_LeftLegTendon` / `Comp_RightLegTendon` (`BasaltGreavePlate`) hancur**: Boss berlutut (*Leg Collapse* `4.5` detik) dan **mematikan Molten Slag Charge**.
- **`Comp_LeftArmorPlate` / `Comp_RightArmorPlate` (`SlagShoulderPlate`) hancur**: Membuka sudut tembak langsung ke `FurnaceReactorCore` dan mengurangi damage *Ground Slam*.
- **`Comp_AcidSac` (`MagmaVentSac`) hancur**: Meledak memicu *thermal backlash* dan **mematikan Furnace Vent Eruption secara permanen**.
- **Kill & Core/Carve Drop Tier 3**: Menjatuhkan **`ApexFurnaceCore_T3`** dan **`VolcanicSlagBarrel_T3`** untuk crafting senjata puncak Tier 3 di `ArtisanWorkbench`.
