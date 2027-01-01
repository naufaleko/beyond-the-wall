# World & Props 3D Assets: Nano Banana 3 Prompts & Blender 5.2 (`bpy`) Specs

Katalog lengkap prompt **Nano Banana 3** (referensi visual/turnaround) dan spesifikasi produksi **Blender 5.2 (`bpy`)** untuk seluruh aset 3D **non-senjata** di proyek *Beyond the Wall* (`Test-map`).

> [!NOTE]
> **Cakupan Dokumen**: Mencakup **81 aset/komponen** non-senjata (bangunan, tembok/benteng, prop Safe Shelter, gedung tinggi TB Simatupang, ruko, rumah kampung, portal gang, jembatan, gantry, kendaraan/cover, modul jalan tol JORR Batch 9, modul koridor 6-site Batch 10, SmugglerCamp, vegetasi tropis, batuan/tebing, kendaraan aktif, item medis, kit dummy, outfit NPC, dan reruntuhan Ring 3). **Seluruh senjata (melee, firearm, special HZD, magasin, peluru, ammo pack) dan monster dikecualikan** sesuai permintaan.

---

## 0. Aturan Global Nano Banana 3 & Blender 5.2 (`bpy`)

### 0.1 Template Gaya Global untuk Nano Banana 3
Tambahkan atau pertahankan arahan visual berikut pada tiap prompt agar hasil gambar mudah dibaca ulang untuk blockout & detail `bpy`:
- **Background**: solid neutral light-grey studio backdrop (`#D8DCE0`), no sky, no fog, no ground clutter, soft flat overcast studio lighting (even ambient occlusion, no harsh cast shadows).
- **View Layout**: `orthographic front view, right side view, back view, and elevated 3/4 isometric perspective arranged cleanly on one horizontal reference sheet` (untuk prop/kendaraan/bangunan tunggal) atau `clean 3/4 elevated view + front orthographic elevation` (untuk struktur bentang panjang/modular).
- **Art Direction**: grounded post-apocalyptic South Jakarta realism (rain-streaked concrete, humid tropical moss, flaking paint, oxidized galvanized steel, weathered meranti timber, dusty asphalt). Clean readable silhouettes scaled for Roblox third-person gameplay, no gibberish text, no glowing sci-fi neon (kecuali bagian lampu jalan / tungku / visor yang ditentukan).
- **Scale Cue**: gunakan siluet manusia standar `5.2 stud` tinggi (`~1.6 m`) hanya jika diminta di prompt; jangan gabungkan skala acak antar view.

### 0.2 Aturan Teknis Blender 5.2 (`bpy`) & Export `.glb`
- **Unit & Skala**: `1.0` Blender unit = `1.0` Roblox stud. Seluruh ukuran di bawah ditulis dalam format **`X (lebar) x Y (tinggi/Roblox) x Z (kedalaman/panjang)`** untuk metrik `sizeStuds` Roblox, atau explicit `(X, Y, Z)` Blender Z-up bila diberi label Blender.
- **Konversi Sumbu**:
  - Blender `+Z` (atas) -> Roblox `+Y` (atas).
  - Blender `+Y` (depan/muka) -> Roblox `-Z` (`Front` setelah kompensasi glTF Z-mirror `CFrame.Angles(0, math.pi, 0)` di `CloudModelLoader.luau`). Khusus Batch 10 (`HighwayBuilderService.luau`), wajah utama menghadap `-Y` Blender (lihat catatan tiap modul).
  - Blender `+X` (kanan) -> Roblox `+X`.
- **Origin / Pivot**:
  - Bangunan, tembok, pohon, prop lantai: `min Z = 0.000` (ground-center `(0, 0, 0)` di Blender), kecuali aset jembatan/pier/plinth yang menancap ke tanah/sungai (nilai `minBlender Z` negatif dicatat eksplisit).
  - Gear kepala/torso (`Dummy*`, `Bandit*`, `FocusVisor`, `ExpeditionSatchel`): origin di pusat part R15 terkait (`Head`, `UpperTorso`).
- **Blender 5.2 API Guardrails**:
  - `mathutils.Matrix` tidak punya `Matrix.Euler(...)`. Gunakan `Euler(rot_euler, 'XYZ').to_matrix().to_4x4()`.
  - Selalu panggil `bmesh.ops.recalc_face_normals(bm, faces=bm.faces)` sebelum `bm.to_mesh(mesh)`.
  - Filter kwargs `bpy.ops.export_scene.gltf` terhadap `set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())`. Export dengan `export_format="GLB"`, `use_selection=True`, `export_apply=True`, `export_yup=True`, `export_texcoords=True`, `export_normals=True`, `export_materials="EXPORT"`.
  - Keep `.glb` lightweight (`512x512` RGB Albedo fallback di dalam `.glb`), karena runtime `CloudModelLoader.luau` memasang **1K (`1024x1024`) 4-Map `SurfaceAppearance` PBR** dari `src/shared/PbrSurfaceAppearances.model.json`.

### 0.3 Ringkasan Keluarga Material PBR `1024x1024` (Non-Senjata)

| Keluarga PBR | Atlas Region / Tile Utama | Dipakai Oleh |
| :--- | :--- | :--- |
| `FrontierFort` | `Corrugated_Iron`, `Dark_Girder`, `Rust_BlastDoor`, `Concrete_Base`, `Deck_Timber`, `Hazard_Stripe`, `Searchlight` (+ Emissive) | Benteng, gerbang, menara pantau, meja medis/perk/workbench, papan konvoi, salvage crate, bandit outfit |
| `JakartaHighrise` | `Curtain_Glass`, `Mossy_Concrete`, `Sun_Louvre`, `Lobby_Granite`, `Rooftop_Mech`, `Exposed_Rebar`, `Accent_Band` | Gedung kaca & kantor menengah TB Simatupang (base + V2/V3) |
| `JakartaKampungRuko` | `Damp_Plaster`, `Exposed_Brick`, `Rolling_Door`, `Clay_RoofTile`, `Corrugated_Zinc`, `Weathered_Wood`, `Portal_Hazard` | Ruko, rumah kampung jebol/klaster (base + V2/V3/V4), portal gang RT/RW |
| `JakartaInfrastructure` | `Bridge_Asphalt`, `Bridge_Concrete`, `TollSign_Green`, `Vehicle_AngkotBlue`, `Bridge_Timber`, `Rust_Girder`, `Dead_RubberGlass` | Jembatan Ciliwung & gantung Condet, gantry jalan, bangkai pikap/angkot, jersey barrier |
| `JakartaTollway` | 4x4 Grid 16 tile (`0..15`): `Asphalt`, `MarkWhite`, `MarkYellow`, `ConcreteClean`, `ConcreteGrime`, `GalvanizedSteel`, `RustedSteel`, `AcousticPanel`, `JorrBlue`, `CrashYellow`, `BoothGlass`, `NightLampLED`, `NightVmsLED`, `DarkRubber`, `MossConcrete`, `HazardRed` | Seluruh 10 modul Batch 9 Tol JORR & 7 modul Batch 10 Struktur Koridor 6-Site (UV inset `18%`) |
| `JakartaFoliageAndCamp` | `Banyan_Bark`, `Tropical_Foliage`, `Smuggler_Tarp`, `Contraband_Wood`, `Scorched_Concrete`, `Charred_OilDrum`, `Bounty_NoticeZinc` (+ Emissive) | Set SmugglerCamp, pohon/semak tropis (base + V2/V3/V4), reruntuhan terbakar Ring 3 |
| `JakartaRock` | `Ciliwung_Stone`, `Tropical_Moss`, `Crater_Basalt`, `Magma_Fissure`, `Dummy_Burlap`, `Dummy_Timber`, `Scrap_TargetRed` | Tebing Ciliwung, batu tropis, pilar basalt kawah, kit dummy goni |
| `MedicalGear` | `Gauze_White`, `Olive_Case`, `Medic_Crimson`, `Splint_Wood`, `Alloy_Latch`, `Dark_Strap` | `Bandage`, `Splint`, `FieldMedkit` |
| `Pickup4x4_Hilux` | Dedicated 1K 4-map PBR (cat bodi taktis aus, baja bullbar, karet ban) | `Pickup4x4_Body`, `Pickup4x4_Wheel` |
| `LootTrailer` | Dedicated 1K 4-map PBR (pelat baja trailer, terpal/kisi kargo, karet ban) | `LootTrailer_Body`, `LootTrailer_Wheel` |

### 0.4 Indeks Cepat Kategori

1. [Benteng, Tembok & Prop Safe Shelter (`FrontierFort`)](#1-benteng-tembok--prop-safe-shelter-frontierfort) (9 aset)
2. [Gedung Tinggi TB Simatupang (`JakartaHighrise`)](#2-gedung-tinggi-tb-simatupang-jakartahighrise) (6 aset)
3. [Ruko, Rumah Kampung & Portal Gang (`JakartaKampungRuko`)](#3-ruko-rumah-kampung--portal-gang-jakartakampungruko) (9 aset)
4. [Jembatan, Gantry & Cover Jalan Raya (`JakartaInfrastructure`)](#4-jembatan-gantry--cover-jalan-raya-jakartainfrastructure) (6 aset)
5. [Modul Jalan Tol TB Simatupang JORR (`JakartaTollway` - Batch 9)](#5-modul-jalan-tol-tb-simatupang-jorr-jakartatollway---batch-9) (10 aset)
6. [Modul Struktur Koridor Jakarta Selatan 6-Site (`JakartaTollway` - Batch 10)](#6-modul-struktur-koridor-jakarta-selatan-6-site-jakartatollway---batch-10) (7 aset)
7. [SmugglerCamp, Vegetasi Tropis & Ring 3 Ruins (`JakartaFoliageAndCamp`)](#7-smugglercamp-vegetasi-tropis--ring-3-ruins-jakartafoliageandcamp) (14 aset)
8. [Batuan, Tebing & Kit Dummy (`JakartaRock`)](#8-batuan-tebing--kit-dummy-jakartarock) (5 aset)
9. [Kendaraan Aktif & Trailer (`Pickup4x4_Hilux` & `LootTrailer`)](#9-kendaraan-aktif--trailer-pickup4x4_hilux--loottrailer) (4 aset)
10. [Item Medis, Gear Karakter & Outfit NPC](#10-item-medis-gear-karakter--outfit-npc) (11 aset)

---

## 1. Benteng, Tembok & Prop Safe Shelter (`FrontierFort`)

### 1.1 `IronWallGate` (Done | `AssetId: 103633704192120`)
- **Nano Banana 3 Prompt**:
  > Modular post-apocalyptic fortified iron compound main gate designed for a humid tropical Jakarta survivor base, 3D game asset turnaround reference sheet showing straight front orthographic view, rear view, right side elevation, and elevated 3/4 view on a solid neutral light-grey studio backdrop (#D8DCE0), flat even overcast lighting, no ground clutter. Heavy dark-steel I-beam frame flanking a wide 18-unit open roadway gap with two thick rusted corrugated-iron blast doors slid wide open on overhead steel tracks, low poured-concrete barrier plinths with chipped black-and-yellow hazard stripe base markings, overhead steel lattice truss arch with subtle spotlights, flanking guard barricade plates with narrow firing slits, tropical rust streaks, mossy concrete bottom edge, realistic weathered metal and concrete PBR materials, clean hard-surface silhouette suitable for Roblox modular wall snapping. No text, no characters, no watermarks.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `66.4 x 19.2 x 11.08` stud | **Current Mesh**: `1,080` verts / `1,980` tris (Budget max `2,800` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.0, 9.6, -1.564)`
  - **Sub-Komponen**: Buka jalan bersih tengah `18.0` stud; 2 daun blast door geser terbuka di kiri-kanan; pondasi beton bertingkat; truss arch atas melengkung/trapesium; barikade samping dengan firing slit.
  - **PBR / Regions**: `FrontierFort` (`Corrugated_Iron`, `Dark_Girder`, `Rust_BlastDoor`, `Concrete_Base`, `Hazard_Stripe`, `Searchlight`).
  - **Export**: `assets/blender/PropsAndWorld/IronWallGate.glb`

### 1.2 `IronWall_Segment` (Done | `AssetId: 92371916775105`)
- **Nano Banana 3 Prompt**:
  > Modular post-apocalyptic steel perimeter curtain wall segment, 3D game asset reference sheet with front, back, side profile, and 3/4 view on solid neutral light-grey backdrop (#D8DCE0), soft overcast studio lighting. Straight 32-unit wide by 18.8-unit tall defensive barrier built to snap seamlessly flush beside a fortified iron gate: stepped weathered concrete base with faint yellow-black hazard trim, vertical dark-steel H-beam buttresses dividing corrugated iron armor panels, rusted bolted repair patches, top steel walkway lip with safety rail, diagonal rear structural braces, subtle tropical rain rust and base moss. Clean hard-surface modular architecture, no text, no people, no ground plane clutter.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `32.2 x 18.8 x 6.0` stud | **Current Mesh**: `360` verts / `660` tris (Budget max `1,000` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.0, 9.4, 0.0)`
  - **Sub-Komponen**: Profil penampang persis sama dengan sayap `IronWallGate` agar snap 100% rapat; pondasi beton; panel seng/baja bergelombang; buttress H-beam; catwalk tipis di belakang atas + rel pengaman.
  - **PBR / Regions**: `FrontierFort` (`Corrugated_Iron`, `Dark_Girder`, `Rust_BlastDoor`, `Concrete_Base`, `Hazard_Stripe`).
  - **Export**: `assets/blender/JakartaWorld/IronWall_Segment.glb`

### 1.3 `IronWall_CornerBastion` (Done | `AssetId: 128346755122572`)
- **Nano Banana 3 Prompt**:
  > Fortified post-apocalyptic octagonal corner bastion turret for a modular iron perimeter wall, 3D game asset turnaround sheet (front, side, top-down plan, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), even overcast lighting. Thick reinforced concrete lower plinth transitioning to beveled rusted steel armor walls rising slightly higher than the connecting curtain wall, recessed upper guard firing deck with riveted steel parapet shields, one compact mounted rooftop searchlight lamp pointing outward, weathered rain streaks and dark moss at the concrete base, sturdy blocky military silhouette readable at medium distance. No text, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `10.4 x 21.47 x 10.4` stud | **Current Mesh**: `216` verts / `388` tris (Budget max `900` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.0, 10.735, 0.0)`
  - **Sub-Komponen**: Base oktagonal beton bertulang; menara baja miring (battered wall); dek parapet jaga atas; 1 housing searchlight arah luar.
  - **PBR / Regions**: `FrontierFort` (`Concrete_Base`, `Dark_Girder`, `Corrugated_Iron`, `Rust_BlastDoor`, `Searchlight`).
  - **Export**: `assets/blender/JakartaWorld/IronWall_CornerBastion.glb`

### 1.4 `WatchtowerPost_Gate` (Done | `AssetId: 107662259127131`)
- **Nano Banana 3 Prompt**:
  > Tall post-apocalyptic steel lattice sentry watchtower for a tropical survivor fortress gate, 3D game asset turnaround sheet (front, side, rear, and elevated 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), even studio lighting. Four slender dark-steel corner legs anchored on square concrete footings with X-cross bracing up to an elevated timber-and-steel guard platform, waist-high riveted corrugated steel parapet walls, simple side access ladder frame, four corner roof posts supporting a sloped corrugated iron rain roof, one angled frontier searchlight mounted on the front railing. Rusty oxidized steel edges, weathered meranti plank floor, sharp silhouette for third-person shooter visibility. No characters, no text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `8.4 x 23.1 x 9.10` stud | **Current Mesh**: `1,376` verts / `2,520` tris (Budget max `3,000` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.0, 11.55, -0.261)`
  - **Sub-Komponen**: 4 kaki baja di atas sepatu beton; rangka X-brace 2-3 tingkat; tangga vertikal sisi samping; dek kayu; parapet baja pelindung dada; atap seng miring; lampu sorot depan (`Searchlight`). Tag runtime: `WatchtowerPost`.
  - **PBR / Regions**: `FrontierFort` (`Dark_Girder`, `Corrugated_Iron`, `Deck_Timber`, `Concrete_Base`, `Rust_BlastDoor`, `Searchlight`).
  - **Export**: `assets/blender/PropsAndWorld/WatchtowerPost_Gate.glb`

### 1.5 `ShelterMedicalStation` (Done | `AssetId: 128261255822867`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic field-triage medical restock station table for a survivor safe shelter, 3D game asset turnaround sheet (front, back, side, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Sturdy welded dark-steel table frame holding a worn meranti timber workbench top at waist height, corrugated metal lower storage shelf, tall backboard panel displaying a weathered muted crimson cross emblem, overhead steel light gantry bar holding two rectangular work lamps illuminating the tabletop. Practical rugged utilitarian proportions, clean empty center tabletop space for interactive medical props to sit on top, chipped paint and mild rust. No gibberish text, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `8.12 x 7.56 x 3.52` stud | **Current Mesh**: `528` verts / `968` tris (Budget max `1,500` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.0, 3.78, 0.0)`
  - **Sub-Komponen**: Permukaan meja bersih di `Z = 2.8` stud (untuk display 3D `Bandage`, `Splint`, `FieldMedkit`); rak bawah; backboard panel belakang; gantry lampu sorot atas. Hook runtime: `ProximityPrompt` restock medis gratis `6/4/2`.
  - **PBR / Regions**: `FrontierFort` (`Dark_Girder`, `Deck_Timber`, `Corrugated_Iron`, `Concrete_Base`, `Searchlight`).
  - **Export**: `assets/blender/JakartaWorld/ShelterMedicalStation.glb`

### 1.6 `PerkBench` (Done | `AssetId: 95997060551902`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic tactical weaponsmith and skill mastery bench for a survivor base, 3D game asset turnaround sheet (front, side, rear, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), even overcast studio lighting. Heavy bolted steel frame table with thick scratched timber top, side steel storage locker drawers underneath, heavy cast-iron machinist vise clamped to one corner, rear vertical pegboard wall with simple hung silhouette wrenches and clamps, small steel light hood overhanging the top edge, rust patina and oil-stained wood surface. Crisp hard-surface forms, no readable text, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `7.72 x 7.14 x 3.97` stud | **Current Mesh**: `728` verts / `1,332` tris (Budget max `1,800` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.0, 3.57, -0.323)`
  - **Sub-Komponen**: Meja kerja kayu-baja; laci/loker samping bawah; ragum (machinist vise); pegboard belakang + perkakas siluet sederhana; kanopi lampu atas. Hook runtime: `ProximityPrompt` pembuka panel Mastery & Perks.
  - **PBR / Regions**: `FrontierFort` (`Dark_Girder`, `Deck_Timber`, `Corrugated_Iron`, `Rust_BlastDoor`, `Searchlight`).
  - **Export**: `assets/blender/JakartaWorld/PerkBench.glb`

### 1.7 `ConvoyDropOffBoard` (Done | `AssetId: 100940582989302`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic tactical convoy dispatch A-frame map board for a survivor fast-deploy station, 3D game asset turnaround sheet (front, back, side, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Sturdy steel A-frame stand bolted to concrete foot blocks, angled corrugated-iron rain canopy overhanging a flat riveted dark-metal bulletin face with subtle hazard-stripe bottom trim, slim vertical steel radio antenna mast extending upward on one side with a small beacon box. Clean flat center board area reserved for an in-game map overlay. No text, no stickers, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `6.9 x 9.86 x 2.60` stud | **Current Mesh**: `344` verts / `628` tris (Budget max `1,000` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.0, 4.93, -0.179)`
  - **Sub-Komponen**: Kaki rangka A-frame baja + blok sepatu beton; bidang papan datar depan (area `SurfaceGui` peta konvoi); kanopi seng miring anti-hujan; tiang antena radio di satu sisi. Dipasang di 5 titik POI fast-deploy.
  - **PBR / Regions**: `FrontierFort` (`Dark_Girder`, `Corrugated_Iron`, `Concrete_Base`, `Hazard_Stripe`, `Rust_BlastDoor`, `Searchlight`).
  - **Export**: `assets/blender/JakartaWorld/ConvoyDropOffBoard.glb`

### 1.8 `ArtisanWorkbench` (Done | `AssetId: 81241047408698`)
- **Nano Banana 3 Prompt**:
  > Heavy post-apocalyptic gunsmith and bio-specimen crafting forge workbench, 3D game asset turnaround sheet (front, side, rear, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Wide industrial welded-steel frame supporting a thick 5-plank meranti butcher-block tabletop edged with riveted angle iron and a worn yellow-black hazard stripe along the front lip. Left side holds a heavy cast-iron gunsmith vise clamping an unfinished metal receiver barrel; center-right holds a rusted dual-wheel bench grinder; far right holds a corrugated surgical tray with two cylindrical specimen canisters; a tall rusted oxy-gas welding cylinder is strapped to the right side leg. Lower corrugated steel shelf holds an ammo tin and timber crate. No text, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `8.98 x 6.70 x 3.37` stud | **Current Mesh**: `1,764` verts / `3,232` tris (Budget max `3,800` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.34, 3.35, -0.053)`
  - **Sub-Komponen**: 4 kaki baja + sepatu beton + diagonal brace; rak bawah + ammo tin + peti kayu; meja kayu 5-papan di `Z = 2.98` + lis angle-iron + `Hazard_Stripe`; vise kiri (`-2.85, 1.18`); bench grinder dua roda; tray stainless bio-specimen + 2 tabung; tabung las oksigen di sisi kanan (`+4.42`).
  - **PBR / Regions**: `FrontierFort` (semua 7 region).
  - **Export**: `assets/blender/PropsAndWorld/ArtisanWorkbench.glb`

### 1.9 `SalvageCrate` (Done | `AssetId: 79749705776695`)
- **Nano Banana 3 Prompt**:
  > Rugged post-apocalyptic padlocked tactical salvage loot crate, 3D game asset turnaround sheet (front, side, top, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), even overcast studio lighting. Rectangular steel-reinforced olive-rust supply footlocker with ribbed corrugated body panels, heavy dark-steel corner bumpers, top hinged lid with twin steel padlock hasps, side carrying handles, and a subtle faded yellow-black hazard stripe along the lid front edge. Weathered chipped paint, light dust and rust along edges. Clean compact silhouette for scouting loot highlights. No text, no logos, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `3.46 x 1.92 x 2.38` stud | **Current Mesh**: `592` verts / `1,084` tris (Budget max `1,400` tris)
  - **Origin/Offset**: ground-center `(0, 0, 0)`, Roblox center offset `(0.0, 0.96, -0.04)`
  - **Sub-Komponen**: Bodi kotak baja berusuk; bumper sudut tebal; tutup berengsel atas + 2 hasp gembok depan; handle lipat kiri-kanan; strip `Hazard_Stripe` tipis.
  - **PBR / Regions**: `FrontierFort` (`Rust_BlastDoor`, `Dark_Girder`, `Corrugated_Iron`, `Hazard_Stripe`).
  - **Export**: `assets/blender/PropsAndWorld/SalvageCrate.glb`

---

## 2. Gedung Tinggi TB Simatupang (`JakartaHighrise`)

### 2.1 `SimatupangGlassTower` (Done | `AssetId: 71349412867628`)
- **Nano Banana 3 Prompt**:
  > Abandoned post-apocalyptic modern Jakarta high-rise office glass tower (TB Simatupang style), 3D game asset architectural reference sheet showing front orthographic elevation, side elevation, top roof plan, and dramatic elevated 3/4 view on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Tall sleek rectangular curtain-wall skyscraper with weathered blue-grey glass bays framed by mossy precast concrete horizontal spandrel bands and vertical fins. Ground floor features an open 360-degree walk-under pillared lobby colonnade with dark granite columns and recessed elevator core so characters can run underneath. Flat rooftop holds compact mechanical HVAC chiller boxes and elevator overrun. Subtle tropical moss streaking down concrete ledges and sparse shattered window variations, crisp silhouette. No logos, no billboards, no people.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `54.4 x 126.5 x 43.6` stud | **Blender Z**: `-8.2 .. +118.3` (plinth menancap `-8.2` stud ke lereng tanah!) | **Current Mesh**: `1,448` verts / `2,652` tris (Budget max `3,500` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 55.05, 0.0)`
  - **Sub-Komponen**: Plinth fondasi bawah tanah `-8.2..0.0`; lobby terbuka 360 derajat (`>= 14.2` stud headroom, kolom granit sudut + core lift tengah); shaft kaca-beton bertingkat `16.4 .. 114.0`; parapet atap + kotak HVAC/rooftop mech.
  - **PBR / Regions**: `JakartaHighrise` (`Curtain_Glass`, `Mossy_Concrete`, `Lobby_Granite`, `Rooftop_Mech`, `Accent_Band`).
  - **Export**: `assets/blender/JakartaWorld/SimatupangGlassTower.glb`

### 2.2 `SimatupangTower_V2` (Done | `AssetId: 105166652462363`)
- **Nano Banana 3 Prompt**:
  > Abandoned modern Jakarta corporate office tower variant with chamfered setbacks and vertical sun-louvre fins, 3D game asset architectural turnaround sheet (front, side, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Slightly slimmer mid-tall skyscraper featuring mossy concrete perimeter columns framing dark blue-green curtain glass, prominent vertical bronze-grey sun louvre blades across the upper shaft, recessed open pillared granite lobby at ground level, and compact rooftop cooling towers. Tropical weathering, damp concrete seams, clean modular massing. No text, no signs.
- **`bpy` Specs**:
  - **Bounds (collider ref `JakartaCityPopulator`)**: Plinth `48.0 x 8.5 x 38.0` (`Y = -3.75`), LobbyCore `18.0 x 15.0 x 12.0` (`Y = 8.0`), UpperShaft `46.0 x 90.0 x 36.0` (`Y = 60.0`) -> total tinggi ~`105` stud | **Budget max**: `3,200` tris
  - **Origin/Offset**: ground-origin, Roblox center offset `(0.0, 50.425, 0.0)`
  - **Sub-Komponen**: Plinth bawah `-8.0`; lobby terbuka + inti core; shaft utama dengan setback/sirip louvre vertikal; rooftop mech.
  - **PBR / Regions**: `JakartaHighrise` (`Curtain_Glass`, `Mossy_Concrete`, `Sun_Louvre`, `Lobby_Granite`, `Rooftop_Mech`).
  - **Export**: `assets/blender/JakartaWorld/SimatupangTower_V2.glb`

### 2.3 `SimatupangTower_V3` (Done | `AssetId: 78037929163942`)
- **Nano Banana 3 Prompt**:
  > Abandoned Jakarta twin-wing office skyscraper (two vertical glass towers joined over a shared podium lobby), 3D game asset architectural sheet (front, side, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Wide reinforced granite-and-concrete base with open pillared walk-under lobby core, rising into two parallel rectangular glass-and-concrete office wings separated by a crisp vertical central gap/canyon. Horizontal concrete spandrel bands, subtle rusted rooftop comms masts and HVAC boxes, tropical moss stains and darkened weathered glass panels. Clean blocky architectural proportions, no text, no logos.
- **`bpy` Specs**:
  - **Bounds (collider ref)**: Plinth `54.0 x 8.5 x 36.0` (`Y = -3.75`), LobbyCore `22.0 x 15.0 x 14.0` (`Y = 8.0`), 2 wing `19.0 x 76.0 x 32.0` di `X = ±16.0, Y = 54.0` -> total tinggi ~`92` stud | **Budget max**: `3,500` tris
  - **Origin/Offset**: ground-origin, Roblox center offset `(0.0, 43.625, 0.0)`
  - **Sub-Komponen**: Plinth bersama; lobby podium terbuka; dua wing vertikal kembar terpisah celah tengah `13.0` stud; atap mech terpisah di kedua wing.
  - **PBR / Regions**: `JakartaHighrise` (`Curtain_Glass`, `Mossy_Concrete`, `Lobby_Granite`, `Rooftop_Mech`, `Exposed_Rebar`).
  - **Export**: `assets/blender/JakartaWorld/SimatupangTower_V3.glb`

### 2.4 `SimatupangMidOffice` (Done | `AssetId: 129753706119644`)
- **Nano Banana 3 Prompt**:
  > Abandoned post-apocalyptic brutalist mid-rise Jakarta office building (6 stories), 3D game asset reference sheet (front, back, side, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), even overcast studio lighting. Sturdy rectangular mossy concrete structure featuring deep horizontal exterior sun-louvre brise-soleil blades shading recessed dark glass strip windows. Ground level forms an open dual-frontage pillared arcade walkway (13+ units clear headroom) allowing players to move straight through front-to-back. Rooftop features simple water tanks, parapet edge, and AC chiller boxes. Exposed chipped rebar corner detail, tropical rain grime streaks. No text, no signage.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `38.8 x 64.9 x 28.8` stud | **Blender Z**: `-6.9 .. +58.0` | **Current Mesh**: `936` verts / `1,716` tris (Budget max `2,400` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 25.55, 0.0)`
  - **Sub-Komponen**: Plinth `-6.9..0.0`; arkade terbuka tembus depan-belakang (`13.4` stud headroom); blok kantor brutalis ber-louvre horizontal; parapet atap + chiller.
  - **PBR / Regions**: `JakartaHighrise` (`Mossy_Concrete`, `Sun_Louvre`, `Curtain_Glass`, `Lobby_Granite`, `Rooftop_Mech`, `Exposed_Rebar`).
  - **Export**: `assets/blender/JakartaWorld/SimatupangMidOffice.glb`

### 2.5 `SimatupangMidOffice_V2` (Done | `AssetId: 72381165267908`)
- **Nano Banana 3 Prompt**:
  > Abandoned Jakarta brutalist mid-rise concrete office block variant, 3D game asset turnaround sheet (front, side, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Compact rectangular 5-story reinforced concrete facade with deeply recessed vertical window piers, thick horizontal concrete floor slabs stained with dark humid moss, central ground-level granite arcade core providing covered walk-around overhang, rooftop parapet and simple rusted water cisterns. Utilitarian South Jakarta corporate vibe, crisp straight lines, no text.
- **`bpy` Specs**:
  - **Bounds (collider ref)**: Plinth `36.0 x 7.0 x 28.0` (`Y = -3.0`), ArcadeCore `24.0 x 12.5 x 14.0` (`Y = 6.75`), UpperBlock `35.6 x 36.0 x 27.6` (`Y = 31.0`) -> total tinggi ~`49` stud | **Budget max**: `2,200` tris
  - **Origin/Offset**: ground-origin, Roblox center offset `(0.0, 23.4, 0.2)`
  - **PBR / Regions**: `JakartaHighrise` (`Mossy_Concrete`, `Lobby_Granite`, `Curtain_Glass`, `Rooftop_Mech`).
  - **Export**: `assets/blender/JakartaWorld/SimatupangMidOffice_V2.glb`

### 2.6 `SimatupangMidOffice_V3` (Done | `AssetId: 103141284475312`)
- **Nano Banana 3 Prompt**:
  > Abandoned L-shaped stepped Jakarta mid-rise office complex (4-5 stories), 3D game asset turnaround sheet (front, side, top-down plan, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), even overcast lighting. Asymmetrical L-footprint concrete-and-glass office building with one longer main wing and one shorter perpendicular side wing creating a recessed front corner courtyard, exposed horizontal sun shades, weathered grey concrete spandrels with dark tropical rain streaks, compact rooftop mechanical units. Clean architectural geometry, no text, no vehicles, no trees.
- **`bpy` Specs**:
  - **Bounds (collider ref)**: Wing A `40.0 x 7.0 x 20.0` plinth + `39.6 x 30.0 x 19.6` upper (`Z = +8.0`), Wing B `20.0 x 7.0 x 16.0` plinth + `19.6 x 30.0 x 15.6` upper (`X = -10.0, Z = -10.0`) -> total tinggi ~`43` stud | **Budget max**: `2,400` tris
  - **Origin/Offset**: ground-origin, Roblox center offset `(0.0, 20.675, 0.0)`
  - **PBR / Regions**: `JakartaHighrise` (`Mossy_Concrete`, `Curtain_Glass`, `Sun_Louvre`, `Rooftop_Mech`).
  - **Export**: `assets/blender/JakartaWorld/SimatupangMidOffice_V3.glb`

---

## 3. Ruko, Rumah Kampung & Portal Gang (`JakartaKampungRuko`)

### 3.1 `RukoRollingDoor_Enterable` (Done | `AssetId: 116043711431226`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic Indonesian 2-story commercial shophouse ("ruko" Pasar Minggu Jakarta style) with an enterable open ground floor, 3D game asset turnaround sheet (front showing open rolling shutter, rear showing back escape door, side view, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Narrow rectangular damp-plaster concrete building with faded paint and exposed brick patches. Front street facade has a corrugated metal rolling door rolled mostly upward revealing an empty dark pass-through ground shop interior (`13.9` stud tall ceiling headroom) with a simple rear exit doorway. Second floor features recessed shuttered windows, concrete rain overhang canopy, small balcony railing, and a rusted zinc rooftop overhang with AC outdoor box brackets. No shop signs with gibberish letters, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `20.4 x 36.7 x 25.19` stud | **Blender Z**: `-6.5 .. +30.2` | **Current Mesh**: `654` verts / `1,196` tris (Budget max `1,800` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 11.85, 0.0)`; wajah pintu rolling door menghadap **`-Z` Roblox** (sisi jalan!).
  - **Sub-Komponen**: Plinth `-6.5..0.0`; interior lantai 1 CQB **kosong/enterable** (`13.9` stud headroom, pintu belakang escape); rolling door terangkat setengah/penuh; lantai 2 solid + kanopi dak beton + balkon; atap seng/dak atas.
  - **PBR / Regions**: `JakartaKampungRuko` (`Damp_Plaster`, `Exposed_Brick`, `Rolling_Door`, `Corrugated_Zinc`, `Weathered_Wood`).
  - **Export**: `assets/blender/JakartaWorld/RukoRollingDoor_Enterable.glb`

### 3.2 `RukoRowBlock_Closed` (Done | `AssetId: 108749544253324`)
- **Nano Banana 3 Prompt**:
  > Row of three attached abandoned Indonesian 2-story commercial shophouses ("deret ruko" South Jakarta), 3D game asset turnaround sheet (front, rear, side, and elevated 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Single merged street-front commercial block featuring three subtly different facade heights, varied closed rusted corrugated rolling shutter doors, protruding horizontal concrete awnings, flaking cream-grey damp plaster walls with exposed red clay brick repairs, upper floor recessed wooden windows, rooftop corrugated zinc sheds and water tank pedestals. Grounded Southeast Asian urban decay aesthetic. No readable signs, no powerlines clutter.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `46.05 x 38.6 x 25.19` stud | **Blender Z**: `-7.0 .. +31.6` | **Current Mesh**: `852` verts / `1,556` tris (Budget max `2,200` tris)
  - **Origin/Offset**: Roblox center offset `(0.025, 12.3, 0.0)` (closed background mass, 1 draw-call).
  - **PBR / Regions**: `JakartaKampungRuko` (`Damp_Plaster`, `Exposed_Brick`, `Rolling_Door`, `Corrugated_Zinc`, `Clay_RoofTile`).
  - **Export**: `assets/blender/JakartaWorld/RukoRowBlock_Closed.glb`

### 3.3 `Ruko_V2` (Done | `AssetId: 90824441620965`)
- **Nano Banana 3 Prompt**:
  > Alternate abandoned South Jakarta 2.5-story corner shophouse ("ruko") variant, 3D game asset turnaround sheet (front, side, rear, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Compact rectangular plaster-and-brick commercial building with closed weathered metal rolling shutters, angled corrugated zinc storefront canopy, concrete parapet roof ridge, exposed brick corner patching, upper louvered wooden vent windows, and heavy tropical rain grime streaks. Clean readable massing matching standard Indonesian street blocks. No text, no neon signs.
- **`bpy` Specs**:
  - **Bounds (collider ref)**: Mass `20.0 x 28.0 x 24.0` (`Y = 12.0`) | **Budget max**: `1,600` tris
  - **Origin/Offset**: ground-origin, Roblox center offset `(0.0, 11.9, 0.7)`
  - **PBR / Regions**: `JakartaKampungRuko` (`Damp_Plaster`, `Rolling_Door`, `Exposed_Brick`, `Corrugated_Zinc`, `Weathered_Wood`).
  - **Export**: `assets/blender/JakartaWorld/Ruko_V2.glb`

### 3.4 `KampungHouse_Breached` (Done | `AssetId: 102815002260223`)
- **Nano Banana 3 Prompt**:
  > Battle-damaged enterable 2-story Indonesian kampung house ("rumah kampung loteng jebol" Pejaten/Condet Jakarta), 3D game asset turnaround sheet (front, back, side, elevated 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Humped red clay terracotta tile gable roof partially sagging with corrugated zinc patches, damp plaster and exposed red brick exterior walls featuring large jagged walk-through combat breaches on all four sides (front, back, left, right) exposing a clear `13.3` stud tall ground interior and half-loft timber mezzanine floor ("loteng"). Weathered wooden doorframe trim, concrete foundation plinth, tropical moss near base. Clean navigable CQB silhouette, no debris clutter blocking doorways. No text, no people.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `22.8 x 32.9 x 22.39` stud | **Blender Z**: `-6.5 .. +26.4` | **Current Mesh**: `684` verts / `1,248` tris (Budget max `1,800` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 9.95, 0.0)`
  - **Sub-Komponen**: Plinth `-6.5..0.0`; dinding 4 arah jebol (pintu masuk dari 4 sisi, tinggi interior `13.3` stud); setengah loteng kayu di atas; atap pelana genteng tanah liat (`Clay_RoofTile`) + tambalan seng.
  - **PBR / Regions**: `JakartaKampungRuko` (`Damp_Plaster`, `Exposed_Brick`, `Clay_RoofTile`, `Corrugated_Zinc`, `Weathered_Wood`).
  - **Export**: `assets/blender/JakartaWorld/KampungHouse_Breached.glb`

### 3.5 `KampungClusterBlock` (Done | `AssetId: 137176915368797`)
- **Nano Banana 3 Prompt**:
  > Dense cluster of three attached South Jakarta kampung residential houses merged into one compound block, 3D game asset reference sheet (front, rear, side, top-down roof view, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Tightly packed modest 1-to-2 story homes at slightly staggered rooflines combining weathered orange-brown clay tile gable roofs and rusty corrugated zinc lean-to awnings, flaking damp plaster walls showing raw red brick patches, shuttered dark wooden windows, narrow stepped concrete base plinth. Authentic dense Indonesian residential silhouette, closed solid exterior for background optimization. No text, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `38.4 x 29.6 x 28.00` stud | **Blender Z**: `-7.0 .. +22.6` | **Current Mesh**: `570` verts / `1,036` tris (Budget max `1,600` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 7.8, 0.0)`
  - **PBR / Regions**: `JakartaKampungRuko` (`Damp_Plaster`, `Exposed_Brick`, `Clay_RoofTile`, `Corrugated_Zinc`, `Weathered_Wood`).
  - **Export**: `assets/blender/JakartaWorld/KampungClusterBlock.glb`

### 3.6 `KampungHouse_V2` (Done | `AssetId: 131186302245924`)
- **Nano Banana 3 Prompt**:
  > Single modest 1.5-story Indonesian kampung brick house variant with wide front porch overhang, 3D game asset turnaround sheet (front, side, rear, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Rectangular damp plaster facade with exposed terracotta brick lower wall, pitched red clay roof tiles extending forward over two thin wooden porch posts, rusted corrugated zinc side shed addition, simple shuttered window frames. Tropical humid weathering, clean modular massing. No text.
- **`bpy` Specs**:
  - **Bounds (collider ref)**: `22.0 x 17.0 x 20.0` (`Y = 6.5`) | **Origin/Offset**: `(0.0, 6.5, -0.25)` | **Budget max**: `1,200` tris
  - **PBR / Regions**: `JakartaKampungRuko` (`Exposed_Brick`, `Damp_Plaster`, `Clay_RoofTile`, `Weathered_Wood`).
  - **Export**: `assets/blender/JakartaWorld/KampungHouse_V2.glb`

### 3.7 `KampungHouse_V3` (Done | `AssetId: 80156714004018`)
- **Nano Banana 3 Prompt**:
  > Tall narrow 2-story Indonesian kampung townhouse ("rumah sempit 2 lantai" Jakarta alley style), 3D game asset turnaround sheet (front, side, rear, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Tall compact vertical footprint with weathered cream plaster upper story and raw brick lower wall, narrow second-floor cantilevered balcony with rusty steel railing, steep pitched clay tile roof capped with zinc ridge flashing, wooden front door recessed under small concrete awning. Clean geometry, no text.
- **`bpy` Specs**:
  - **Bounds (collider ref)**: `18.0 x 24.0 x 22.0` (`Y = 10.0`) | **Origin/Offset**: `(0.0, 11.0, 0.0)` | **Budget max**: `1,300` tris
  - **PBR / Regions**: `JakartaKampungRuko` (`Exposed_Brick`, `Damp_Plaster`, `Clay_RoofTile`, `Corrugated_Zinc`, `Weathered_Wood`).
  - **Export**: `assets/blender/JakartaWorld/KampungHouse_V3.glb`

### 3.8 `KampungHouse_V4` (Done | `AssetId: 115272734952326`)
- **Nano Banana 3 Prompt**:
  > Small single-story weathered South Jakarta kampung dwelling with shed-style zinc roof, 3D game asset turnaround sheet (front, side, rear, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Compact low boxy brick-and-plaster home topped with a gently sloped rusted corrugated zinc sheet roof weighed down with weathered masonry edge strips, simple timber doorway, recessed barred window, moss stains along damp lower plinth. Authentic modest Jakarta alley house. No text.
- **`bpy` Specs**:
  - **Bounds (collider ref)**: `18.0 x 15.0 x 16.0` (`Y = 5.5`) | **Origin/Offset**: `(0.0, 6.05, 0.163)` | **Budget max**: `1,000` tris
  - **PBR / Regions**: `JakartaKampungRuko` (`Exposed_Brick`, `Damp_Plaster`, `Corrugated_Zinc`, `Weathered_Wood`).
  - **Export**: `assets/blender/JakartaWorld/KampungHouse_V4.glb`

### 3.9 `JakartaKampungPortal` (Done | `AssetId: 86197696123278`)
- **Nano Banana 3 Prompt**:
  > Iconic weathered Indonesian neighborhood alleyway entrance archway ("Gapura Gang RT/RW" Jakarta), 3D game asset turnaround sheet (front, side, rear, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Wide drive-through steel pipe archway flanked by two sturdy square concrete pillar bases painted with faded black-and-yellow diagonal hazard stripes (`21.6` wide by `15.2` tall clear interior passage). Tall overhead curved steel truss sign frame with bare weathered metal nameplate band, flanked by two slender utility concrete poles with small horizontal crossarms. Oxidized metal, chipped yellow-black paint. No gibberish Indonesian text, leave header plate blank.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `25.82 x 27.8 x 3.4` stud | **Blender Z**: `-3.5 .. +24.3` | **Current Mesh**: `496` verts / `888` tris (Budget max `1,200` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 10.4, 0.0)`
  - **Sub-Komponen**: Buka bersih `21.6` lebar x `15.2` tinggi stud; 2 pilar bawah belang hitam-kuning (`Portal_Hazard`); truss arch atas + papan blank; 2 tiang utilitas samping.
  - **PBR / Regions**: `JakartaKampungRuko` (`Portal_Hazard`, `Corrugated_Zinc`, `Damp_Plaster`).
  - **Export**: `assets/blender/JakartaWorld/JakartaKampungPortal.glb`

---

## 4. Jembatan, Gantry & Cover Jalan Raya (`JakartaInfrastructure`)

### 4.1 `CiliwungHighwayBridge` (Done | `AssetId: 130259533459908` Sculta v2)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic dual-carriageway reinforced concrete highway bridge spanning a deep tropical river gorge (Jakarta Ciliwung crossing), 3D game asset architectural reference sheet (long side elevation showing deep twin piers, front road-deck cross-section, top deck plan, and sweeping 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Long weathered dark-asphalt 27.6-wide straight deck supported by two deep parallel concrete box girders resting on two massive twin H-frame concrete river piers extending deeply downward with cross struts and wide concrete footings. Raised concrete Jersey parapets along both edges featuring two realistic battle-damaged broken gap sections revealing bent steel rebar, dark waterline moss stains near pier bases, faded lane edge lines. Clean modular structural geometry, no cars, no water, no text.
- **`bpy` Specs**:
  - **Bounds (Sculta v2 collider ref `HIGHWAY_BRIDGE_BOXES`)**: Deck `27.6 x 1.45 x 252.0` (top at `Y = +0.35`), 2 girder `5.4 x 3.4 x 260.0`, 2 twin H-piers at `Z = ±58.0` down to footing `Y = -75.0`, abutments at `Z = ±124.0` (Blender legacy GLB: `32.0 x 82.75 x 288.0`, `2,896` tris).
  - **Multi-MeshParts (v2)**: 3 terpisah (`Asphalt`, `Concrete`, `Steel`), masing-masing memakai 1K PBR sendiri di `WeaponAssets.luau` / `PbrSurfaceAppearances.model.json`.
  - **Origin/Offset**: `deck top Y = +0.35`, Roblox center offset `(0.0, -36.625, 0.0)`.
  - **Export**: `assets/blender/JakartaWorld/CiliwungHighwayBridge.glb`

### 4.2 `CondetSuspensionFootbridge` (Done | `AssetId: 99754656289019`)
- **Nano Banana 3 Prompt**:
  > Weathered post-apocalyptic steel-and-timber pedestrian suspension footbridge over a tropical river valley (Condet Jakarta style), 3D game asset turnaround sheet (long side elevation, front tower portal view, top plan, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Narrow long planked timber walkway deck flanked by rusted steel wire-guard side railings, suspended between four stout rusted steel A-frame pylons rising high above the deck with thick sagging main catenary cables and vertical suspender rods. Concrete anchor blocks tucked under each bank end. Grounded tropical patina, slight rust streaks, crisp modular bridge silhouette. No people, no text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `11.6 x 32.94 x 116.0` stud | **Blender Z**: `-16.5 .. +16.44` | **Current Mesh**: `2,624` verts / `4,692` tris (Budget max `5,000` tris)
  - **Origin/Offset**: dek kayu `Z = +0.30`, Roblox center offset `(0.0, -0.032, 0.0)`
  - **PBR / Regions**: `JakartaInfrastructure` (`Bridge_Timber`, `Rust_Girder`, `Bridge_Concrete`, `Dead_RubberGlass`).
  - **Export**: `assets/blender/JakartaWorld/CondetSuspensionFootbridge.glb`

### 4.3 `JakartaHighwaySignGantry` (Done | `AssetId: 99001475531636`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic Indonesian highway overhead steel truss sign gantry (Jasa Marga / JORR green toll sign style), 3D game asset turnaround sheet (front elevation, side profile, rear view, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Wide galvanized-and-rusted tubular steel lattice bridge spanning across a multi-lane road (`37.2` clear width by `17.8` clear drive-through height) mounted on concrete plinth bases. Three large faded dark-green rectangular highway sign panels bolted to the front truss face with blank clean white inner border trim and faded downward lane arrow shapes only (no words or gibberish text). Weathered tropical rust streaks on bolts and joints.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `43.6 x 27.82 x 5.42` stud | **Blender Z**: `-3.5 .. +24.32` | **Current Mesh**: `2,136` verts / `3,856` tris (Budget max `4,200` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 10.41, 0.0)`
  - **PBR / Regions**: `JakartaInfrastructure` (`Rust_Girder`, `Bridge_Concrete`, `TollSign_Green`).
  - **Export**: `assets/blender/JakartaWorld/JakartaHighwaySignGantry.glb`

### 4.4 `WreckedTacticalPickup` (Done | `AssetId: 131931789775869`)
- **Nano Banana 3 Prompt**:
  > Abandoned burned-out post-apocalyptic double-cab tactical pickup truck shell used as street cover, 3D game asset turnaround sheet (front, rear, left/right sides, top, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Heavily weathered scorched steel double-cab body with empty shattered window openings, rusted open rear cargo bed fitted with a welded steel rollbar frame, deflated flat rubber tires resting firmly on ground, dented front steel bullbar bumper, oxidized soot and dark rust patina. Solid clean low-to-mid poly vehicle wreck silhouette suitable for third-person shooter cover. No flames, no smoke, no text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `9.02 x 7.27 x 19.19` stud | **Blender Z**: `-0.31 .. +6.96` | **Current Mesh**: `704` verts / `1,280` tris (Budget max `1,800` tris)
  - **Origin/Offset**: ground-origin, Roblox center offset `(0.0, 3.326, 0.0)`
  - **PBR / Regions**: `JakartaInfrastructure` (`Rust_Girder`, `Dead_RubberGlass`, `Bridge_Asphalt`).
  - **Export**: `assets/blender/JakartaWorld/WreckedTacticalPickup.glb`

### 4.5 `WreckedJakartaMinibus` (Done | `AssetId: 110397508869869`)
- **Nano Banana 3 Prompt**:
  > Iconic abandoned Indonesian sky-blue city microbus ("Angkot Jaksel" wrecked van) used as street combat cover, 3D game asset turnaround sheet (front, rear, side, top, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Compact boxy short-nose microbus body painted in faded weathered sky-blue with chipped rust patches along lower rockers and wheel arches, empty darkened shattered window cavities, thin rusted steel luggage roof rack on top, slightly deflated dark rubber wheels, open rear tailgate frame. Recognizable South Jakarta urban vehicle silhouette, no license plate text, no route numbers, no characters.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `8.02 x 7.62 x 16.4` stud | **Blender Z**: `-0.31 .. +7.31` | **Current Mesh**: `1,032` verts / `1,884` tris (Budget max `2,200` tris)
  - **Origin/Offset**: ground-origin, Roblox center offset `(0.0, 3.499, 0.0)`
  - **PBR / Regions**: `JakartaInfrastructure` (`Vehicle_AngkotBlue`, `Rust_Girder`, `Dead_RubberGlass`).
  - **Export**: `assets/blender/JakartaWorld/WreckedJakartaMinibus.glb`

### 4.6 `JakartaJerseyBarrier` (Done | `AssetId: 90786929393289`)
- **Nano Banana 3 Prompt**:
  > Weathered chipped concrete highway New Jersey median barrier prop (Indonesian roadblock), 3D game asset turnaround sheet (front, side cross-section, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Classic flared trapezoidal precast concrete traffic barrier with one chipped battle-damaged upper corner exposing short bent rusted rebar rods, forklift slots at the bottom base, dark tropical rain grime and green moss along the lower flared foot. Clean low-poly hard-surface combat cover silhouette. No text, no stickers.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `2.84 x 4.90 x 11.66` stud | **Blender Z**: `-0.45 .. +4.45` | **Current Mesh**: `172` verts / `308` tris (Budget max `500` tris)
  - **Origin/Offset**: ground-origin, Roblox center offset `(0.0, 1.997, 0.0)`
  - **PBR / Regions**: `JakartaInfrastructure` (`Bridge_Concrete`, `Rust_Girder`).
  - **Export**: `assets/blender/JakartaWorld/JakartaJerseyBarrier.glb`

---

## 5. Modul Jalan Tol TB Simatupang JORR (`JakartaTollway` - Batch 9)

Seluruh modul memakai atlas **`JakartaTollway`** (4x4, 16 tile `0..15`, UV inset `18%`). Skala runtime `ASSET_SCALES` tercatat di `HighwayBuilderService.luau`.

### 5.1 `TollwayDeck_Straight32` (Done | `AssetId: 74118574926625`)
- **Nano Banana 3 Prompt**:
  > Modular elevated tollway straight road deck segment (Indonesian JORR highway), 3D game asset reference sheet (cross-section end view, top-down road surface plan, underside girder view, and 3/4 isometric view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Flat dark weathered asphalt 3-lane roadway slab bordered by narrow raised concrete curbs, continuous faded yellow shoulder stripes near both edges, crisp dashed white lane divider markings, supported underneath by three parallel rectangular precast concrete box girders. Built to snap end-to-end seamlessly. No vehicles, no barriers, no text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `28.0 x 32.0 x 1.6` (`Z: -1.60 .. 0.00`, permukaan aspal tepat `Z = 0.00`) | **Runtime `ASSET_SCALES`**: `(1.85, 1.0, 1.0)` | **Budget max**: `800` tris
  - **Sub-Komponen**: Dek aspal `26.8 x 32.0 x 1.10` (`tile 0`); 3 box girder di `X = -9.2, 0.0, +9.2` (`tile 3`); kanstin tepi `0.60` (`tile 3`); garis bahu kuning (`tile 2`) & 2 baris marka putih putus-putus (`tile 1`).
  - **Export**: `assets/blender/PropsAndWorld/TollwayDeck_Straight32.glb`

### 5.2 `TollwayElevated_PierT` (Done | `AssetId: 99316619201219`)
- **Nano Banana 3 Prompt**:
  > Modular elevated concrete highway T-pier hammerhead support column (Jakarta JORR tollway), 3D game asset turnaround sheet (front wide view, side profile, top cap plan, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Wide horizontal tapered hammerhead concrete pier cap beam supported by a sturdy octagonal chamfered vertical concrete column featuring dark rainwater runoff staining below the cap, anchored into a heavy rectangular grime-stained pile cap footing at bottom. Solid utilitarian Indonesian flyover engineering. No text, no graffiti.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `26.0 x 5.0 x 24.0` (`Z: -24.0 .. 0.0`, pivot tumpu atas tepat `Z = 0.0`) | **Runtime `ASSET_SCALES`**: `(1.85, 1.0, 1.0)` | **Budget max**: `900` tris
  - **Sub-Komponen**: Pier head `26.0 x 4.6 x 2.20` + 2 sayap miring; kolom oktagonal `r = 2.90..3.10` (`Z = -22.5 .. -2.1`) + sabuk grime (`tile 4`); pile cap pondasi `8.5 x 5.0 x 1.50`.
  - **Export**: `assets/blender/PropsAndWorld/TollwayElevated_PierT.glb`

### 5.3 `TollwayRetainingWall_32` (Done | `AssetId: 125264369255588`)
- **Nano Banana 3 Prompt**:
  > Modular tall precast concrete highway retaining wall segment with tropical underpass moss, 3D game asset turnaround sheet (front elevation, side profile, rear view, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Straight 32-unit wide by 18-unit tall vertical concrete slab featuring 8 rhythmic vertical concrete buttress ribs, dark green-grey damp moss creeping up the lower 4 units, thick flat coping cap beam on top, and small round rusted steel drainage weep-hole pipes protruding every second rib. Built for seamless end-to-end tiling. No text, no posters.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `2.4 x 32.0 x 18.0` (`Z: 0.0 .. +18.0`) | **Budget max**: `900` tris
  - **Sub-Komponen**: Badan beton `1.80 x 32.0 x 18.0` (`tile 3`); pita lumut bawah `Z = 0.0..4.2` (`tile 14`); koping atas `2.40 x 32.0 x 0.8`; 8 rib vertikal tiap `4.0` stud; pipa drainase baja karat (`tile 6`) tiap rib genap.
  - **Export**: `assets/blender/PropsAndWorld/TollwayRetainingWall_32.glb`

### 5.4 `TollwaySoundBarrier_16` (Done | `AssetId: 136445377718074`)
- **Nano Banana 3 Prompt**:
  > Battle-damaged modular highway acoustic sound barrier fence (Jakarta tollway), 3D game asset turnaround sheet (front, back, side profile, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Low concrete base curb supporting 5 vertical galvanized steel H-beam posts dividing 4 bays of muted sage-green louvered acoustic panels. Slightly weathered post-apocalyptic variation: one upper panel is missing creating a firing sightline gap and one middle panel is dented, rusted, and tilted askew. Subtle top angled noise-deflector panel tilt. No text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `0.6 x 16.0 x 9.0` (`Z: 0.0 .. +9.0`) | **Runtime `ASSET_SCALES`**: `(1.20, 1.20, 1.20)` | **Budget max**: `900` tris
  - **Sub-Komponen**: Curb beton `0.60 x 16.0 x 1.2`; 5 tiang H-beam (`tile 5` + web `tile 6`) tiap `4.0` stud; 4 bay panel akustik (`tile 7`), bay 1 bolong atas, bay 2 miring karat.
  - **Export**: `assets/blender/PropsAndWorld/TollwaySoundBarrier_16.glb`

### 5.5 `TollwayTwinLamp_PJU` (Done | `AssetId: 103435409589323`)
- **Nano Banana 3 Prompt**:
  > Tall Indonesian highway double-arm streetlamp pole ("Lampu PJU Tol" twin arm), 3D game asset turnaround sheet (front wide view, side profile, close-up luminaire detail, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Square concrete mounting pedestal with rusted steel base flange supporting a tall tapered octagonal galvanized steel pole branching near the top into two symmetrical upward-swept arched steel arms with thin diagonal rust brace struts, each capped with a rectangular streetlamp housing and warm-white rectangular LED lens underneath. Clean readable slender silhouette, no glowing glare halos.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `10.0 x 1.6 x 18.0` (`Z: 0.0 .. +18.0`) | **Runtime `ASSET_SCALES`**: `(1.55, 1.55, 1.55)` | **Budget max**: `1,000` tris
  - **Child Hook Wajib**: `LampHead` (`tile 11` `NightLampLED`, 2 lensa di `(±4.45, 0, 17.60)`). Runtime otomatis mengaktifkan `Neon` + `SpotLight` malam hari.
  - **Export**: `assets/blender/PropsAndWorld/TollwayTwinLamp_PJU.glb`

### 5.6 `TollwayGuardrail_WBeam16` (Done | `AssetId: 94071338172119`)
- **Nano Banana 3 Prompt**:
  > Modular galvanized steel W-beam highway crash guardrail section, 3D game asset turnaround sheet (front, rear, end cross-section, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Straight 16-unit steel corrugated W-profile highway guardrail supported on 5 vertical galvanized steel I-posts with short rusted spacer blocks and tiny bright red rectangular cat's-eye reflector tabs bolted to the post tops. Light road dust and subtle rust edges. Seamless modular road edge asset. No text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `0.8 x 16.0 x 2.6` (`Z: 0.0 .. +2.6`) | **Runtime `ASSET_SCALES`**: `(1.20, 1.20, 1.20)` | **Budget max**: `600` tris
  - **Sub-Komponen**: 5 tiang di `Y = -7.6, -3.8, 0, 3.8, 7.6`; spacer karat; mata kucing `tile 15` (`HazardRed`); 5 strip horizontal profil gelombang W (`tile 5`).
  - **Export**: `assets/blender/PropsAndWorld/TollwayGuardrail_WBeam16.glb`

### 5.7 `TollwayTollGate_GTO` (Done | `AssetId: 76197229499459`)
- **Nano Banana 3 Prompt**:
  > Abandoned post-apocalyptic Indonesian electronic toll gate canopy ("Gerbang Tol Otomatis GTO" Jakarta JORR style), 3D game asset architectural sheet (front elevation, side profile, rear view, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Three concrete lane divider islands tipped with bright yellow crash barrels, narrow concrete-and-cracked-glass toll attendant booths with blue tap-card reader pedestals, broken red-and-white automatic boom gate arms bent askew across two lanes, and tall steel canopy columns holding a wide trapezoidal blue-and-yellow overhead roof canopy with blank white sign stripes (`14.5` stud minimum clear drive-through height). No gibberish text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `42.0 x 18.0 x 20.0` (clearance kolong `14.5 >= 13.5` stud untuk `WendigoWalker`) | **Runtime `ASSET_SCALES`**: `(1.45, 1.35, 1.35)` | **Budget max**: `2,600` tris
  - **Sub-Komponen**: 3 island di `X = -13, 0, +13`; crash barrel kuning (`tile 9`); 3 bilik kaca pecah (`tile 10`) + mesin tap biru (`tile 8`); 2 palang otomatis patah (`tile 15` + `tile 1`); kanopi trapesium beton-biru-kuning.
  - **Export**: `assets/blender/PropsAndWorld/TollwayTollGate_GTO.glb`

### 5.8 `TollwayPedestrianJPO_Bridge` (Done | `AssetId: 120933143500570`)
- **Nano Banana 3 Prompt**:
  > Abandoned Indonesian overhead highway pedestrian overpass bridge ("JPO Tol" Jakarta style) with switchback side stairs, 3D game asset turnaround sheet (front full span view, side stair elevation, top plan, and elevated 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Elevated concrete walkway deck (`14.5` clear headroom) enclosed in weathered blue-painted steel safety cage fencing with rusted crossbars and a thin corrugated galvanized roof canopy featuring a blank blue overhead fascia banner. Symmetrical two-flight switchback steel ramp staircases at both ends resting on mid-landing concrete piers. Clean walkable stair proportions, no people, no text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `66.0 x 5.5 x 22.0` (span bersih `39.0` stud, kolong `13.9 >= 13.5` stud) | **Runtime `ASSET_SCALES`**: `(6.25, 1.65, 1.45)` | **Budget max**: `3,400` tris
  - **Sub-Komponen**: Dek beton `Z = 14.5`; sangkar kawat baja biru-karat; atap galvalum + banner biru kosong; tangga switchback 2-flight walkable (`35.4 deg`) kiri & kanan dengan mid-landing `Z = 7.25`.
  - **Export**: `assets/blender/PropsAndWorld/TollwayPedestrianJPO_Bridge.glb`

### 5.9 `TollwayVMS_Gantry` (Done | `AssetId: 123567028203559`)
- **Nano Banana 3 Prompt**:
  > Cantilever Indonesian highway Variable Message Sign (VMS) overhead gantry mast, 3D game asset turnaround sheet (front, rear, side profile, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Single stout tapered galvanized steel cylindrical pole anchored on a square concrete footing, extending out sideways with a horizontal twin-tube steel truss arm with rusted diagonal braces (`14.2` stud minimum ground clearance). Mounted onto the cantilever arm is a wide matte-black rectangular electronic LED sign housing cabinet with a small silver rain hood lip and a blank dark-amber flat display screen face. No text, no glowing bloom halo.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: lebar `22.0`, tinggi `17.8` (clearance bawah kabinet `14.2 >= 13.5` stud) | **Runtime `ASSET_SCALES`**: `(1.85, 1.45, 1.45)` | **Budget max**: `1,200` tris
  - **Child Hook Wajib**: `VmsScreen` (`tile 12` `NightVmsLED`, `12.8 x 0.08 x 2.8` di depan kabinet). Runtime otomatis menempelkan `SurfaceGui` teks evakuasi yang berubah warna saat malam.
  - **Export**: `assets/blender/PropsAndWorld/TollwayVMS_Gantry.glb`

### 5.10 `TollwayKM_Post` (Done | `AssetId: 70401051785416`)
- **Nano Banana 3 Prompt**:
  > Small Indonesian highway blue kilometer marker post paired with a yellow plastic ramp crash barrel, 3D game asset turnaround sheet (front, side, rear, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Compact rectangular concrete plinth supporting a Jasa Marga-style royal-blue vertical kilometer bollard with blank white upper label plate and white cap rim. Right beside it sits a sturdy cylindrical bright-yellow highway impact attenuator barrel with a single horizontal white reflective band and black top lid. Light dust and mild scuffs. No numbers, no text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: Patok KM `1.0 x 0.4 x 2.8` + Crash Barrel offset `X = +1.35`, radius `0.78`, tinggi `2.35` | **Runtime `ASSET_SCALES`**: `(1.35, 1.35, 1.35)` | **Budget max**: `600` tris
  - **PBR / Regions**: `JakartaTollway` (`ConcreteClean`, `JorrBlue`, `MarkWhite`, `CrashYellow`, `DarkRubber`).
  - **Export**: `assets/blender/PropsAndWorld/TollwayKM_Post.glb`

---

## 6. Modul Struktur Koridor Jakarta Selatan 6-Site (`JakartaTollway` - Batch 10)

Seluruh modul dibuat **skala 1:1 Roblox Stud** (`ASSET_SCALES = (1, 1, 1)`), `min Z = 0.000`, wajah utama menghadap **`-Y` Blender** (`TrenchWall` & `CiliwungBridge_Parapet` wajah aspal ke **`+X`**), dan memakai atlas **`JakartaTollway`** (chevron/belang kuning-hitam **wajib geometri 3D**, bukan tekstur lukisan!). Rincian matematis lengkap juga tersedia di [JAKARTA_CORRIDOR_BPY_SPEC.md](JAKARTA_CORRIDOR_BPY_SPEC.md).

### 6.1 `UnderpassPortal_TwinChevron` (Done | `AssetId: 104531086582981`)
- **Nano Banana 3 Prompt**:
  > Wide Indonesian twin-bore urban road underpass concrete portal entrance (Tanjung Barat / Pasar Minggu Jakarta style), 3D game asset architectural reference sheet (straight front elevation, rear view, side profile, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Massive horizontal poured-concrete headwall portal framing two wide symmetrical rectangular tunnel openings divided by one stout central concrete pier (`16.2` stud clearance height). Crisp 3D alternating bright-yellow and matte-black raised chevron hazard blocks line the center pier face, outer pilasters, and the entire lower brow edge above both tunnel mouths. Two small blue overhead lane arrow plaques and one clean blank white wide banner panel across the upper concrete brow beam. Heavy top flange coping for seamless embankment seating. No text, no vehicles.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `110.0 x 8.0 x 21.0` (`X: -55..+55`, balok dahi melebar `X: -58..+58` untuk menutup gerigi voxel!) | **Budget max**: `5,500` tris
  - **Child Hook Wajib**: `PortalBanner` (`tile 1` `MarkWhite`, `X: -24..+24, Y: -4.12, Z: 16.9..19.8`) untuk `SurfaceGui` nama underpass.
  - **Export**: `assets/blender/PropsAndWorld/UnderpassPortal_TwinChevron.glb`

### 6.2 `TrenchWall_CurvedPrecast32` (Done | `AssetId: 105812263329341`)
- **Nano Banana 3 Prompt**:
  > Modular tall precast concrete underpass approach trench retaining wall (Jakarta urban road cut), 3D game asset turnaround sheet (front road-facing view, end cross-section showing deep rear soil-sealing top coping flange, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Four crisp vertical precast concrete panel bays divided by narrow grime expansion joints, each panel featuring four subtle recessed tie-rod dimples and one thin faded blue horizontal accent stripe near upper third. Along the bottom foot sits a low sloped curb built from 16 alternating raised 3D yellow and black concrete blocks. Deep top concrete coping slab extends backward with one slim galvanized steel guardrail pipe along the top rim. No text, no graffiti.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `6.9 x 32.0 x 20.0` (`X: -5.5..+1.4`, wajah aspal di **`+X`**, punggung tanah di `-X`) | **Budget max**: `2,500` tris
  - **Sub-Komponen**: Kanstin bawah 16 blok belang 3D kuning-hitam (`Z = 0..1.2`); 4 panel pracetak + 4 ceruk tie-rod + pita biru (`Z = 13.5`); topi beton lebar penutup voxel `X = -5.5..+0.55` + 1 pipa galvanis atas.
  - **Export**: `assets/blender/PropsAndWorld/TrenchWall_CurvedPrecast32.glb`

### 6.3 `TunnelBox_Interior32` (Done | `AssetId: 94353359781740`)
- **Nano Banana 3 Prompt**:
  > Modular cut-away interior twin-bore concrete road tunnel box segment (Jakarta urban underpass), 3D game asset reference sheet (front cross-section showing both wide bores, angled interior cutaway 3/4 view, and top deck view) on solid neutral light-grey backdrop (#D8DCE0), even flat studio lighting. Two wide parallel rectangular concrete tunnel chambers matching the twin chevron portal dimensions, separated by a central dividing wall pierced by one compact emergency cross-passage doorway opening. Ribbed vertical wall pilasters every 4 units, 45-degree corner ceiling haunches, yellow-black striped low floor curbs, slim metallic floor drainage grate strip running across the mouth, and two recessed warm-white linear ceiling strip lamps mounted along each upper corner haunch. No cars, no text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `110.0 x 32.0 x 19.5` (`Z: 0.0..19.5`, plafon dalam `Z = 16.2`) | **Budget max**: `2,500` tris
  - **Child Hooks Wajib**: `TunnelLight_L` & `TunnelLight_R` (`tile 11` `NightLampLED`, `0.6 x 12.0 x 0.45` di `Z = 15.6`). Runtime menyalakan `PointLight` **24 jam**.
  - **Export**: `assets/blender/PropsAndWorld/TunnelBox_Interior32.glb`

### 6.4 `CiliwungBridge_Parapet32` (Done | `AssetId: 139733268272704`)
- **Nano Banana 3 Prompt**:
  > Modular concrete bridge edge parapet with black-yellow hazard stripes, galvanized double-pipe railing, and curved single streetlamp (Ciliwung TB Simatupang bridge style), 3D game asset turnaround sheet (road-facing front view, exterior side view, cross-section profile, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Low alternating yellow-and-black painted curb base supporting a sloped concrete Jersey parapet striped in alternating 3D yellow and black blocks, mossy weathered outer lip, black vertical stanchions holding two horizontal silver galvanized steel rail pipes, and one tall central slender curved streetlamp pole arching inward over the roadway with a rectangular LED luminaire head. No text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `4.2 x 32.0 x 16.5` (`X: -2.4..+1.8`, wajah aspal di **`+X`**) | **Budget max**: `2,500` tris
  - **Child Hook Wajib**: `LampHead` (`tile 11` `NightLampLED`).
  - **Export**: `assets/blender/PropsAndWorld/CiliwungBridge_Parapet32.glb`

### 6.5 `Overpass_CrossGirder_TPier` (Done | `AssetId: 78155967773539`)
- **Nano Banana 3 Prompt**:
  > Modular concrete perpendicular cross-road overpass bridge with central T-pier and tall anti-throw wire guard fences (Jakarta JORR tollway crossing), 3D game asset architectural reference sheet (wide front elevation showing central T-pier and side sloped abutments, side end profile, top deck plan, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Long 2-lane dark-asphalt local road deck supported by four longitudinal precast I-girders resting on one stout central hammerhead concrete T-pier (`16.8` clear underpass height) and two sloped concrete side abutments. Low concrete edge parapets topped with tall galvanized steel anti-throw mesh cage fence frames running along both edges. Clean Indonesian flyover engineering, no cars, no text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `128.0 x 28.0 x 24.5` (clearance tol di bawah gelagar `16.8` stud) | **Budget max**: `5,500` tris
  - **Sub-Komponen**: Pilar tengah T-pier (`X = 0`); 2 abutment miring (`X = ±56..±64`); 4 I-girder + dek aspal 2-lajur (`Z = 16.8..19.2`); parapet + pagar tinggi `anti-throw` (`Z = 19.2..24.5`, `tile 5`).
  - **Export**: `assets/blender/PropsAndWorld/Overpass_CrossGirder_TPier.glb`

### 6.6 `TapalKuda_CurvedRamp_Seg` (Done | `AssetId: 88707236291061`)
- **Nano Banana 3 Prompt**:
  > Modular elevated U-turn flyover ramp box-girder road segment (Jakarta "Flyover Tapal Kuda" Lenteng Agung style), 3D game asset reference sheet (end cross-section showing trapezoidal box girder, top 2-lane asphalt plan, outer railing side elevation, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Tapered trapezoidal precast concrete box-girder spine supporting a flat 2-lane dark-asphalt roadway marked with a dashed white center line and continuous yellow inner shoulder line. Inner edge features a tall solid concrete parapet with red delineator reflectors; outer edge features a low concrete curb topped with a sleek double-pipe matte-black steel railing mounted on rusted exterior brackets, plus one slender curved steel streetlamp pole arching inward over the deck. No text.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `22.0 x 32.0 x 15.5` (permukaan aspal tepat `Z = 1.80`) | **Budget max**: `2,500` tris
  - **Child Hook Wajib**: `LampHead` (`tile 11` `NightLampLED`).
  - **Export**: `assets/blender/PropsAndWorld/TapalKuda_CurvedRamp_Seg.glb`

### 6.7 `TollwayMedian_DualJersey32` (Done | `AssetId: 119613438008293`)
- **Nano Banana 3 Prompt**:
  > Modular dual parallel concrete highway New Jersey median barrier with central streetlamp slot (Indonesian JORR tollway), 3D game asset turnaround sheet (front side view, end cross-section showing central gap, top plan, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Twin parallel flared precast concrete barriers separated by a narrow central utility gap containing a flat square mounting pad for a light pole base. Low rectangular rainwater scupper drainage notches along the foot, tiny bright yellow cat's-eye reflectors mounted periodically along the side slope, and subtle small blue-and-white section plaque tabs on top. Grime streaks near base. No text, no readable codes.
- **`bpy` Specs**:
  - **Bounds (Blender Z-up)**: `4.4 x 32.0 x 3.8` (`X: -2.2..+2.2`, celah tengah `1.3` stud `X: -0.65..+0.65`) | **Budget max**: `2,500` tris
  - **Sub-Komponen**: Barrier kiri & kanan; dudukan kaki PJU di `Y = 0.0`; scupper air hujan tiap `8.0` stud; reflektor kuning (`tile 9`); pelat kecil biru-putih (`tile 8` & `1`).
  - **Export**: `assets/blender/PropsAndWorld/TollwayMedian_DualJersey32.glb`

---

## 7. SmugglerCamp, Vegetasi Tropis & Ring 3 Ruins (`JakartaFoliageAndCamp`)

### 7.1 `SmugglerTarpCanopy` (Done | `AssetId: 89417245359070`)
- **Nano Banana 3 Prompt**:
  > Makeshift post-apocalyptic outlaw smuggler tarp canopy shelter (open 4-sided tropical camp tent), 3D game asset turnaround sheet (front, side, top-down tarp view, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Four slightly uneven weathered timber corner posts and rusted steel scaffold tie-bars supporting a gently sagging heavy olive-brown canvas waterproof tarp roof tied down with simple taut corner ropes to wooden ground stakes. Completely open 4-sided walk-through interior headroom for players to gather underneath. Rain creases, patched corner seams, subtle dirt weathering. No crates inside, no text, no people.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `19.6 x 16.07 x 16.12` stud | **Blender Z**: `-2.2 .. +13.87` | **Current Mesh**: `600` verts / `1,088` tris (Budget max `1,500` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 5.835, 0.0)`
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Smuggler_Tarp`, `Contraband_Wood`, `Charred_OilDrum`).
  - **Export**: `assets/blender/JakartaWorld/SmugglerTarpCanopy.glb`

### 7.2 `ContrabandCrateStack` (Done | `AssetId: 115196139430128`)
- **Nano Banana 3 Prompt**:
  > Stacked cluster of weathered wooden smuggling contraband cargo crates, 3D game asset turnaround sheet (front, side, top, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Asymmetric stacked pile of three sturdy slatted timber shipping crates of slightly varied sizes reinforced with corner battens and dark rusted metal banding straps, slightly offset angles resting firmly on a flat ground plane. Aged tropical hardwood grain, mild dirt stains near the base. Clean low-poly cover prop silhouette, no stenciled text, no logos.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `8.6 x 5.50 x 6.4` stud | **Blender Z**: `-0.8 .. +4.70` | **Current Mesh**: `144` verts / `264` tris (Budget max `500` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 1.948, 0.0)`
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Contraband_Wood`, `Charred_OilDrum`).
  - **Export**: `assets/blender/JakartaWorld/ContrabandCrateStack.glb`

### 7.3 `BurningOilDrum` (Done | `AssetId: 97815382350296`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic rusted metal camp burn barrel (55-gallon oil drum brazier), 3D game asset turnaround sheet (front, side, top-down showing glowing charred coals inside, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Classic ribbed cylindrical 55-gallon steel drum weathered in soot, peeling rust, and heat scorch marks, open ragged top rim with small rectangular punched air-intake vents around the lower base, filled partway inside with darkened charred wood embers glowing subtly orange. No tall external fire flames (fire VFX added in engine). No labels, no text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `3.3 x 5.64 x 3.3` stud | **Blender Z**: `-0.9 .. +4.74` | **Current Mesh**: `202` verts / `368` tris (Budget max `600` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 1.921, 0.0)` | Runtime menambah `PointLight` oranye hangat.
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Charred_OilDrum`, emissive map untuk bara dalam).
  - **Export**: `assets/blender/JakartaWorld/BurningOilDrum.glb`

### 7.4 `OutlawBountyBoard` (Done | `AssetId: 140359348929290`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic outlaw camp wooden wanted bounty notice board, 3D game asset turnaround sheet (front, back, side, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Two stout weathered hardwood upright posts set into base braces supporting a wide planked wooden bulletin board framed in dark oxidized metal brackets, sheltered under a tiny sloped corrugated rusted zinc rain awning overhead. Several blank faded pinned paper notice cards arranged asymmetrically across the board face without readable text or faces. Rustic frontier outlaw landmark feel.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `11.4 x 12.55 x 3.81` stud | **Blender Z**: `-2.0 .. +10.55` | **Current Mesh**: `424` verts / `776` tris (Budget max `1,200` tris)
  - **Origin/Offset**: Roblox center offset `(0.0, 4.275, 0.0)` | Terpasang di SmugglerCamp `(2192, -12, 576)`.
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Contraband_Wood`, `Bounty_NoticeZinc`, `Charred_OilDrum`).
  - **Export**: `assets/blender/JakartaWorld/OutlawBountyBoard.glb`

### 7.5 `TropicalBanyanTree` (Done | `AssetId: 134326269089309`)
- **Nano Banana 3 Prompt**:
  > Stylized-realistic Indonesian tropical banyan tree ("pohon beringin" South Jakarta riverbank), 3D game asset reference sheet (front, side, top-down canopy silhouette, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Thick fluted gnarled grey-brown buttress trunk with hanging aerial root strands branching cleanly into a wide sprawling umbrella canopy composed of layered chunky deep-tropical-green foliage clusters designed for efficient low-poly game meshes (no fragile individual leaves). Lower trunk kept clean and vertical for character collision clearance. No grass patch base, no background.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `27.78 x 34.10 x 28.51` stud | **Blender Z**: `-3.5 .. +30.60` | **Current Mesh**: `526` verts / `972` tris (Budget max `1,400` tris)
  - **Origin/Offset**: Roblox center offset `(0.073, 13.551, 0.091)` | Collision runtime hanya silinder/box batang bawah (`3.8 x 12.8 x 3.8`) agar kamera & monster tidak nyangkut tajuk.
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Banyan_Bark`, `Tropical_Foliage`).
  - **Export**: `assets/blender/JakartaWorld/TropicalBanyanTree.glb`

### 7.6 `TropicalBanyanTree_V2` (Done | `AssetId: 134808427395984`)
- **Nano Banana 3 Prompt**:
  > Alternate slightly shorter leaning tropical Indonesian banyan tree variant, 3D game asset turnaround sheet (front, side, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Asymmetric leaning fluted bark trunk with modest splayed surface roots supporting a broad multi-tiered rounded olive-and-emerald chunky leaf canopy cluster. Clean solid game-ready silhouette matching humid overgrown Jakarta ruins. No loose twigs, no ground plane.
- **`bpy` Specs**:
  - **Origin/Offset**: `(0.0, 11.125, -0.15)` | Collider batang bawah `3.8 x 12.8 x 3.8` | **Budget max**: `1,400` tris
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Banyan_Bark`, `Tropical_Foliage`).
  - **Export**: `assets/blender/JakartaWorld/TropicalBanyanTree_V2.glb`

### 7.7 `TropicalTrembesi_V3` (Done | `AssetId: 125836964921517`)
- **Nano Banana 3 Prompt**:
  > Iconic Indonesian tropical rain tree ("pohon trembesi" / samanea saman wide umbrella boulevard tree), 3D game asset reference sheet (front, side, top canopy plan, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Tall sturdy dark-barked trunk dividing high up into long sweeping V-shaped wide limbs carrying a remarkably broad, flat, wide-spreading layered green canopy dome providing heavy street shade. Chunky readable low-poly foliage volumes, clean trunk collision zone beneath. No ground grass, no text.
- **`bpy` Specs**:
  - **Origin/Offset**: `(0.0, 14.12, -1.4)` | Collider batang bawah `3.8 x 12.8 x 3.8` | **Budget max**: `1,600` tris
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Banyan_Bark`, `Tropical_Foliage`).
  - **Export**: `assets/blender/JakartaWorld/TropicalTrembesi_V3.glb`

### 7.8 `TropicalKapokPalm_V4` (Done | `AssetId: 106377208793199`)
- **Nano Banana 3 Prompt**:
  > Tall slender Southeast Asian tropical palm/kapok silhouette tree variant, 3D game asset turnaround sheet (front, side, top view, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Tall gently curving ringed grey-brown trunk rising high above surrounding low foliage, crowned with arched radiating chunky palm-frond / layered tropical crown clusters in muted humid green. Distinct vertical silhouette contrasting wider banyan and trembesi canopies. Game-ready low-poly geometry, no ground plane.
- **`bpy` Specs**:
  - **Origin/Offset**: `(0.0, 15.525, 0.0)` | Collider batang bawah `3.8 x 12.8 x 3.8` | **Budget max**: `1,200` tris
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Banyan_Bark`, `Tropical_Foliage`).
  - **Export**: `assets/blender/JakartaWorld/TropicalKapokPalm_V4.glb`

### 7.9 `TropicalUnderbrushCluster` (Done | `AssetId: 95775244765429`)
- **Nano Banana 3 Prompt**:
  > Low overgrown tropical jungle shrub and fern cluster prop (Southeast Asian roadside weeds), 3D game asset turnaround sheet (front, side, top-down, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Dense waist-high mound of layered chunky broad-leaf tropical fern fronds and dark-green bush volumes arranged organically around a compact footprint with subtle darker undergrowth shading at the roots. Stylized-realistic game-ready low-poly shapes, non-colliding foliage dressing. No flowers, no rocks, no soil slab.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `11.16 x 6.11 x 10.15` stud | **Blender Z**: `-1.3 .. +4.81` | **Current Mesh**: `490` verts / `892` tris (Budget max `1,000` tris)
  - **Origin/Offset**: `(0.0, 1.755, 0.0)` | **Collision**: `CanCollide = false` (non-blocking).
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Tropical_Foliage`).
  - **Export**: `assets/blender/JakartaWorld/TropicalUnderbrushCluster.glb`

### 7.10 `TropicalUnderbrush_V2` (Done | `AssetId: 89531969425925`)
- **Nano Banana 3 Prompt**:
  > Taller narrow tropical elephant-ear / broad-leaf bush cluster variant, 3D game asset turnaround sheet (front, side, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Clump of upright thick dark-green broad curved tropical leaves with smaller bushy base leaves wrapping tightly around the stems. Clean readable low-poly forms for humid Indonesian jungle edges. No soil base, no text.
- **`bpy` Specs**:
  - **Origin/Offset**: `(0.0, 2.187, 0.0)` | **Collision**: `CanCollide = false` | **Budget max**: `900` tris
  - **Export**: `assets/blender/JakartaWorld/TropicalUnderbrush_V2.glb`

### 7.11 `TropicalUnderbrush_V3` (Done | `AssetId: 131986328396010`)
- **Nano Banana 3 Prompt**:
  > Tall wild tropical grass and reed tuft bush cluster (Jakarta riverbank sedge), 3D game asset turnaround sheet (front, side, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Multi-layered radiating fan of thick arched wild elephant-grass blades and muted olive-green shrub mounds rising higher in the center. Low-poly solid wedge blades suitable for game engines without alpha cards. No water, no soil block.
- **`bpy` Specs**:
  - **Origin/Offset**: `(0.0, 2.82, -0.206)` | **Collision**: `CanCollide = false` | **Budget max**: `900` tris
  - **Export**: `assets/blender/JakartaWorld/TropicalUnderbrush_V3.glb`

### 7.12 `TropicalUnderbrush_V4` (Done | `AssetId: 115919148803055`)
- **Nano Banana 3 Prompt**:
  > Low sprawling creeping tropical ground-cover fern mat cluster, 3D game asset turnaround sheet (front, side, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Very low wide hugging patch of overlapping broad deep-green jungle leaves and small fern sprigs designed to break up concrete cracks and asphalt edges seamlessly. Clean low-poly faceted silhouettes, no flowers, no ground dirt box.
- **`bpy` Specs**:
  - **Origin/Offset**: `(-0.05, 1.087, -0.229)` | **Collision**: `CanCollide = false` | **Budget max**: `700` tris
  - **Export**: `assets/blender/JakartaWorld/TropicalUnderbrush_V4.glb`

### 7.13 `Ring3ScorchedShell` (Done | `AssetId: 122913512236565`)
- **Nano Banana 3 Prompt**:
  > Scorched volcanic-blasted 2-story ruined concrete building skeleton (post-apocalyptic Ring 3 volcano blast zone), 3D game asset turnaround sheet (front, back, side, elevated 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Hollow charred charcoal-grey reinforced concrete frame featuring four thick scarred corner pillars, broken waist-high jagged spandrel cover walls framing wide open 4-way pass-through doorways (`13.35` stud interior headroom), cracked partially collapsed upper floor slab edge with twisted exposed rebar stubs, ash soot gradients, and deep heavy plinth foundation for steep mountain slopes. No flames, no text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `24.0 x 32.91 x 20.0` stud | **Blender Z**: `-7.5 .. +25.41` | **Current Mesh**: `648` verts / `1,164` tris (Budget max `1,800` tris)
  - **Origin/Offset**: `(0.0, 8.957, 0.0)` | Diletakkan mengapit tanjakan South Breach `Z = -1000..-1840`.
  - **PBR / Regions**: `JakartaFoliageAndCamp` (`Scorched_Concrete`, `Charred_OilDrum`).
  - **Export**: `assets/blender/JakartaWorld/Ring3ScorchedShell.glb`

### 7.14 `GroundZero_Ruins` (**PENDING - P3** | Arena Boss Apex `CinderGoliath`)
- **Nano Banana 3 Prompt**:
  > Modular volcanic caldera ruined concrete boss arena prop set (post-apocalyptic Ground Zero Ring 3), 3D game asset kit sheet showing 4 separate clean pieces arranged with generous spacing on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting: (1) tall fractured tilted reinforced-concrete viaduct pillar with bent rusted rebar crown, (2) heavy shattered half-buried concrete slab ramp cover wall, (3) jagged blackened columnar basalt volcanic rock wall cluster, and (4) twisted scorched steel highway girder rib leaning diagonally. Charcoal soot, cooled dark basalt, faint ember-orange ash cracks near lower base only. No glowing lava pools, no characters, no text.
- **`bpy` Specs**:
  - **Status**: **Pending P3** (belum ada GLB; jangan gabungkan seluruh arena menjadi 1 giant box - bangun sebagai **modular kit 4 sub-prop terpisah** untuk diletakkan melingkari kawah bos `CinderGoliath`).
  - **Target Bounds (rekomendasi awal untuk blockout R15)**:
    - Pilar retak: ~`6.0 x 26.0 x 6.0` stud
    - Dinding cover slab miring: ~`16.0 x 6.5 x 4.5` stud
    - Gugusan basalt tepi arena: ~`18.0 x 14.0 x 10.0` stud
    - Girder bengkok scorched: ~`22.0 x 8.0 x 3.0` stud
  - **Budget Target**: `600 .. 1,600` tris per modul (total kit `< 5,000` tris).
  - **Origin/Offset**: ground-center `(0, 0, 0)` dengan plinth `-2.0` stud agar menancap aman di lereng kawah.
  - **PBR Rekomendasi**: `JakartaRock` (`Crater_Basalt`, `Magma_Fissure`) atau `JakartaFoliageAndCamp` (`Scorched_Concrete`).
  - **Target Export**: `assets/blender/PropsAndWorld/GroundZero_Ruins.glb` (atau pisah per modul setelah disetujui).

---

## 8. Batuan, Tebing & Kit Dummy (`JakartaRock`)

### 8.1 `CiliwungCliffWall` (Done | `AssetId: 108712069915199`)
- **Nano Banana 3 Prompt**:
  > Stratified tropical river-gorge cliff rock wall slab (Ciliwung Valley Jakarta), 3D game asset turnaround sheet (front rocky face, back flat cut face, side profile, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Wide layered sedimentary limestone-and-volcanic rock cliff face featuring horizontal erosion strata, recessed muddy damp undercut at the bottom foot, lush dark-green tropical moss carpeting the upper rounded crown ledges, angular crisp rocky facets readable in third-person games. No floating trees, no water plane.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `34.12 x 25.99 x 13.63` stud | **Current Mesh**: `252` verts / `480` tris (Budget max `800` tris)
  - **Origin/Offset**: Roblox center offset `(-0.166, 13.726, -0.167)`
  - **PBR / Regions**: `JakartaRock` (`Ciliwung_Stone`, `Tropical_Moss`).
  - **Export**: `assets/blender/JakartaWorld/CiliwungCliffWall.glb`

### 8.2 `TropicalRockOutcrop` (Done | `AssetId: 118715919295252`)
- **Nano Banana 3 Prompt**:
  > Clustered mossy tropical jungle boulder outcrop prop (Indonesian river valley rocks), 3D game asset turnaround sheet (front, side, top-down, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast lighting. Compact asymmetric cluster of 3-4 interlocked angular grey-brown volcanic and limestone boulders with dark humid moss resting strictly across the upper flat-angled facets and damp crevices. Clean low-to-mid poly faceted rock silhouettes suitable for natural terrain blending and light combat cover. No grass blades, no soil base.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `12.08 x 7.50 x 8.19` stud | **Current Mesh**: `168` verts / `320` tris (Budget max `600` tris)
  - **Origin/Offset**: Roblox center offset `(-0.145, 4.052, -0.609)`
  - **PBR / Regions**: `JakartaRock` (`Ciliwung_Stone`, `Tropical_Moss`).
  - **Export**: `assets/blender/JakartaWorld/TropicalRockOutcrop.glb`

### 8.3 `CraterBasaltSpire` (Done | `AssetId: 115528740980118`)
- **Nano Banana 3 Prompt**:
  > Towering tilted hexagonal columnar basalt volcanic rock spire (Ring 3 crater rim formation), 3D game asset turnaround sheet (front, side, top, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Dramatic leaning cluster of dark charcoal-black angular basalt columns fused at the base with narrow glowing dull-ember orange scorched mineral fissures tucked strictly between the lowest base cracks. Sharp jagged silhouette for high-contrast volcanic rim landmarks. No smoke, no lava puddle.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `8.94 x 20.46 x 7.30` stud | **Current Mesh**: `102` verts / `180` tris (Budget max `400` tris)
  - **Origin/Offset**: Roblox center offset `(0.177, 10.009, -0.194)`
  - **PBR / Regions**: `JakartaRock` (`Crater_Basalt`, `Magma_Fissure`).
  - **Export**: `assets/blender/JakartaWorld/CraterBasaltSpire.glb`

### 8.4 `DummyHeadSack` (Done | `AssetId: 86258260030137`)
- **Nano Banana 3 Prompt**:
  > Stitched coarse burlap training dummy sack hood accessory (fits over a blocky Roblox R15 head), 3D game asset turnaround sheet (front, side, back, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Slightly crinkled woven tan-brown burlap sack loosely tied at the bottom neck by a thin dark rusted iron collar ring, simple hand-stitched vertical side seams, muted faded crimson painted X crosshair mark across the front face center. Compact readable training target silhouette. No real human head inside, no text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `1.30 x 1.71 x 1.36` stud | **Current Mesh**: `96` verts / `176` tris (Budget max `400` tris)
  - **Origin/Offset**: **origin tepat di pusat `Head` R15**, Roblox center offset `(0.0, 0.174, -0.02)`. Dipasang via `WeldConstraint` (`0 Motor6D`).
  - **PBR / Regions**: `JakartaRock` (`Dummy_Burlap`, `Scrap_TargetRed`, `Crater_Basalt`).
  - **Export**: `assets/blender/JakartaWorld/DummyHeadSack.glb`

### 8.5 `DummyTorsoPad` (Done | `AssetId: 97937615008656`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic burlap-and-timber-slat melee training dummy chest vest pad (fits around a blocky Roblox R15 torso), 3D game asset turnaround sheet (front, back, side, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Rugged padded woven tan burlap wrap strapped across vertical weathered wood armor slats, displaying a bolted circular scrap metal bullseye chest plate painted with a worn muted crimson ring target in the center. Side strap ties wrapping neatly toward the rear. No torso mannequin body inside, no text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `2.22 x 1.72 x 1.34` stud | **Current Mesh**: `168` verts / `308` tris (Budget max `600` tris)
  - **Origin/Offset**: **origin tepat di pusat `UpperTorso` R15**, Roblox center offset `(0.0, 0.0, -0.01)`. Dipasang via `WeldConstraint`.
  - **PBR / Regions**: `JakartaRock` (`Dummy_Burlap`, `Dummy_Timber`, `Scrap_TargetRed`).
  - **Export**: `assets/blender/JakartaWorld/DummyTorsoPad.glb`

---

## 9. Kendaraan Aktif & Trailer (`Pickup4x4_Hilux` & `LootTrailer`)

### 9.1 `Pickup4x4_Body` (Done | `AssetId: 80192770743006`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic armored 4-door double-cab off-road pickup truck body shell WITHOUT wheels (rugged 4x4 Hilux survivor rig), 3D game asset turnaround sheet (front, rear, side profile, top-down, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Heavy matte olive-grey weathered double-cab body with raised wheel-arch flares empty for separate wheels, welded heavy steel front bullbar bumper with tow shackles, roof rack cage with mounted spare bar, armored window slit frames with clear cab seat visibility, open rear cargo pickup bed with steel rollbar and rear hitch receiver mount. Chipped tactical paint, light mud splatters around lower fenders, subtle rust edges. No wheels attached, no text, no logos.
- **`bpy` Specs**:
  - **Chassis Ref (`VehicleConfig.luau`)**: `ChassisSize = 6.8 x 1.5 x 17.6` stud, `ChassisRideHeight = 3.65` stud, 4-seater cabin (`DRV`, `FR`, `RL`, `RR`), hitch belakang terpasang ke `LootTrailer`.
  - **Wheel Mount Offsets**: `FL (-3.65, -0.45, -5.65)`, `FR (+3.65, -0.45, -5.65)`, `RL (-3.65, -0.45, +5.55)`, `RR (+3.65, -0.45, +5.55)`.
  - **PBR**: Dedicated 1K 4-map `Pickup4x4_Hilux` (`ColorImage`, `NormalImage`, `MetalnessImage`, `RoughnessImage`).
  - **Export**: Pisah dari roda! `Pickup4x4_Body.glb`.

### 9.2 `Pickup4x4_Wheel` (Done | `AssetId: 121883842749360`)
- **Nano Banana 3 Prompt**:
  > Heavy off-road mud-terrain 4x4 pickup wheel and armored beadlock steel rim, 3D game asset turnaround sheet (outer face orthographic view, inner face, tread side profile, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Thick rugged matte-black rubber tire with deep chunky angled mud-terrain tread lugs, dusty tread grooves, matte dark-gunmetal 6-lug heavy steel beadlock rim with bolted outer ring rivets. Symmetrical perfectly centered cylindrical silhouette ready for real-time wheel spin animation. No text branding on sidewall.
- **`bpy` Specs**:
  - **Wheel Ref (`VehicleConfig.luau`)**: `WheelRadius = 1.85` stud (diameter `3.70`), `WheelWidth = 1.25` stud | Origin tepat di **pusat poros roda** `(0, 0, 0)` agar putaran simetris.
  - **PBR**: `Pickup4x4_Hilux`.
  - **Export**: `Pickup4x4_Wheel.glb`.

### 9.3 `LootTrailer_Body` (Done | `AssetId: 122395558665106`)
- **Nano Banana 3 Prompt**:
  > Articulated post-apocalyptic heavy tactical 2-wheel utility loot trailer body shell WITHOUT wheels, 3D game asset turnaround sheet (front hitch tongue view, rear tailgate view, side profile, top-down bed view, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Rugged steel rectangular box cargo bed with corrugated reinforced side walls, empty flared axle fender arches ready for separate wheels, drop-down rear latching tailgate panel, sturdy triangular A-frame front tow tongue ending in a ball-hitch coupler, slim front fold-up jockey stand bar, dark tiedown D-rings along upper rails. Weathered dark olive-steel patina, light mud dust, chipped paint. No wheels attached, no crates inside, no text.
- **`bpy` Specs**:
  - **Chassis Ref (`VehicleConfig.luau`)**: `ChassisSize = 6.2 x 1.1 x 11.2` stud, `ChassisRideHeight = 3.65` stud (sejajar hitch pickup), couple via `BallSocketConstraint`.
  - **Wheel Mount Offsets**: `TL (-3.45, -0.35, +1.25)`, `TR (+3.45, -0.35, +1.25)`.
  - **PBR**: Dedicated 1K 4-map `LootTrailer` (`AlbedoImage`, `NormalImage`, `MetalnessImage`, `RoughnessImage`).
  - **Export**: `LootTrailer_Body.glb`.

### 9.4 `LootTrailer_Wheel` (Done | `AssetId: 82071339920239`)
- **Nano Banana 3 Prompt**:
  > Heavy-duty tactical utility trailer wheel and steel rim, 3D game asset turnaround sheet (outer face, inner face, tread profile, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Slightly smaller thick off-road black rubber utility trailer tire with blocky tread lugs and dusty channels, simple rugged 5-bolt dark weathered steel wheel dish rim with matte center hub cap. Centered axle silhouette for clean spinning. No sidewall text.
- **`bpy` Specs**:
  - **Wheel Ref (`VehicleConfig.luau`)**: `WheelRadius = 1.65` stud (diameter `3.30`), `WheelWidth = 1.10` stud | Origin tepat di pusat poros roda `(0, 0, 0)`.
  - **PBR**: `LootTrailer`.
  - **Export**: `LootTrailer_Wheel.glb`.

---

## 10. Item Medis, Gear Karakter & Outfit NPC

### 10.1 `Bandage` (Done | `AssetId: 95335218109194`)
- **Nano Banana 3 Prompt**:
  > Compact sterile tactical woven gauze bandage roll medical prop, 3D game asset turnaround sheet (front, side, top, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Thick rolled off-white textured cotton gauze cylinder with a slightly unrolled loose end tab neatly secured by a bright muted crimson medical tape wrap band and one tiny flat brushed-aluminum double-prong bandage clip. Crisp readable handheld scale silhouette. No text, no bloodstains.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `0.78 x 0.58 x 0.70` stud | **Current Mesh**: `136` verts / `252` tris (Budget max `400` tris)
  - **Origin/Offset**: `(0.039, 0.0, 0.0)` | Dipegang di `RightHand` saat `[H]` & tampil di `ShelterMedicalStation`.
  - **PBR / Regions**: `MedicalGear` (`Gauze_White`, `Medic_Crimson`, `Alloy_Latch`).
  - **Export**: `assets/blender/PropsAndWorld/Bandage.glb`

### 10.2 `Splint` (Done | `AssetId: 88011880158375`)
- **Nano Banana 3 Prompt**:
  > Field-tactical orthopedic aluminum-and-wood limb splint medical prop, 3D game asset turnaround sheet (front, back, side profile, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Compact flat wooden support board sandwiched with a curved perforated brushed-aluminum brace strip, held neatly together by three dark-olive buckled Velcro webbing straps wrapping across the width. Clean utilitarian field-medic silhouette, no text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `0.50 x 0.30 x 1.48` stud | **Current Mesh**: `240` verts / `440` tris (Budget max `600` tris)
  - **Origin/Offset**: `(0.0, 0.05, 0.0)` | Dipegang di `RightHand` saat tombol splint aktif (`[T]`) & tampil di `ShelterMedicalStation`.
  - **PBR / Regions**: `MedicalGear` (`Splint_Wood`, `Alloy_Latch`, `Dark_Strap`, `Olive_Case`).
  - **Export**: `assets/blender/PropsAndWorld/Splint.glb`

### 10.3 `FieldMedkit` (Done | `AssetId: 85821825489912`)
- **Nano Banana 3 Prompt**:
  > Rugged military olive-drab tactical hardcase field medkit box, 3D game asset turnaround sheet (front, rear hinge side, side handle view, top lid, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Compact beveled rectangular polymer/metal olive hardcase featuring twin dark steel snap-latches on the front rim, folding carry handle, molded structural corner ribs, and one raised white-bordered crimson cross emblem centered on the lid. Light edge wear only, clean handheld silhouette. No text.
- **`bpy` Specs**:
  - **Bounds (`sizeStuds`)**: `1.34 x 0.55 x 1.11` stud | **Current Mesh**: `336` verts / `616` tris (Budget max `800` tris)
  - **Origin/Offset**: `(0.0, 0.028, -0.045)` | Dipegang di `LeftHand` saat `[J]` & tampil di `ShelterMedicalStation`.
  - **PBR / Regions**: `MedicalGear` (`Olive_Case`, `Medic_Crimson`, `Gauze_White`, `Alloy_Latch`, `Dark_Strap`).
  - **Export**: `assets/blender/PropsAndWorld/FieldMedkit.glb`

### 10.4 `BanditHeadMask` (Done | `AssetId: 94700667530004`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic scavenger bandit scrap face mask and ragged hood accessory (fits blocky Roblox R15 head), 3D game asset turnaround sheet (front, side, back, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat lighting. Weathered dark canvas hood wrapping smoothly behind a riveted hammered rusted-steel half-face respirator jaw plate featuring dual compact side air-filter vents and subtle chipped hazard-yellow scratch mark on one cheek. Open eye slit space to keep eyes readable. No human head inside, no text.
- **`bpy` Specs**:
  - **Origin/Offset**: pusat `Head` R15, tempel via `WeldConstraint` (`0 Motor6D`). **Budget max**: `700` tris.
  - **PBR**: `FrontierFort` (`Dark_Girder`, `Rust_BlastDoor`, `Corrugated_Iron`, `Hazard_Stripe`).
  - **Export**: `assets/blender/PropsAndWorld/BanditHeadMask.glb`

### 10.5 `BanditChestRig` (Done | `AssetId: 131345744736434`)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic scavenger bandit makeshift chest rig vest (fits blocky Roblox R15 upper torso), 3D game asset turnaround sheet (front, back, side, 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Compact rugged dark-fabric plate carrier harness strapped over the shoulders with buckled webbing, bolted asymmetric hammered-steel scrap shoulder/chest guard plates, two boxy rectangular pouch blocks on the waist front, and a coiled utility rope loop at the back. No mannequin body inside, no text.
- **`bpy` Specs**:
  - **Origin/Offset**: pusat `UpperTorso` R15, tempel via `WeldConstraint` (`0 Motor6D`). **Budget max**: `1,000` tris.
  - **PBR**: `FrontierFort` (`Deck_Timber`/`Corrugated_Iron`, `Dark_Girder`, `Rust_BlastDoor`).
  - **Export**: `assets/blender/PropsAndWorld/BanditChestRig.glb`

### 10.6 `ExpeditionSatchel` (**PENDING - P3**)
- **Nano Banana 3 Prompt**:
  > Rugged post-apocalyptic hunter expedition loot backpack satchel (fits blocky Roblox R15 upper torso back), 3D game asset turnaround sheet (front strap harness view, rear pack view, side profile, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Medium rectangular waxed-canvas olive-brown survival backpack built to carry harvested monster specimens: rolled blanket strap along top flap, buckled leather-and-steel main flap closure, twin vertical side utility pockets, one exterior aluminum carbine hook loop, weathered shoulder straps shaped to hug a blocky torso neatly without floating. No mannequin body inside, no text.
- **`bpy` Specs**:
  - **Target Bounds (rekomendasi skala R15)**: `1.95 x 2.15 x 1.05` stud | **Budget max**: `1,100` tris
  - **Origin/Offset**: pusat permukaan belakang `UpperTorso` R15 (catat offset persis di metrics JSON).
  - **PBR Rekomendasi**: `MedicalGear` (`Olive_Case`, `Dark_Strap`, `Alloy_Latch`) atau `FrontierFort` (`Deck_Timber`, `Rust_BlastDoor`).
  - **Target Export**: `assets/blender/PropsAndWorld/ExpeditionSatchel.glb`

### 10.7 `FocusVisor` (**PENDING - P3**)
- **Nano Banana 3 Prompt**:
  > Sleek grounded post-apocalyptic tactical Focus Scan earpiece and monocle visor (fits Roblox R15 head side & right eye, inspired by rugged field-recon gear), 3D game asset turnaround sheet (front, right side detail, left side, and 3/4 view) on solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Compact brushed dark-gunmetal curved temple earpiece clipped cleanly over the right ear holding a small translucent thin triangular amber-tinted HUD lens aligned gently in front of the right eye, micro antenna stub behind ear, slim rubberized head-wrap arc hugging the side without blocking the face or helmet. No sci-fi bulk, no text.
- **`bpy` Specs**:
  - **Target Bounds (rekomendasi skala R15)**: `1.32 x 0.45 x 0.95` stud | **Budget max**: `500` tris
  - **Origin/Offset**: pusat `Head` R15; jaga agar **tidak menutupi wajah/mata kiri**.
  - **PBR Rekomendasi**: `FrontierFort` (`Dark_Girder`, `Searchlight` tipis untuk lensa aksen) + part lensa semi-transparan terpisah.
  - **Target Export**: `assets/blender/PropsAndWorld/FocusVisor.glb`

### 10.8 `WatchtowerGuard_Outfit` (**PENDING - P2** | Kit Modular R15)
- **Nano Banana 3 Prompt**:
  > Modular post-apocalyptic Safe Shelter watchtower sentry guard armor kit (3 separate pieces laid flat on sheet for blocky Roblox R15: tactical steel helmet, armored vest chest plate, and shoulder pauldron pair), solid neutral light-grey backdrop (#D8DCE0), flat overcast studio lighting. Clean disciplined survivor militia look contrasting messy bandits: matte dark slate-grey ballistic-style steel helmet with subtle orange-amber unit band stripe, front plate carrier vest with flat radio pouch box and flashlight clip, symmetric riveted steel shoulder guards. No mannequin body, no text.
- **`bpy` Specs**:
  - **Output Terpisah**: `GuardHelmet.glb` (`Head`), `GuardVest.glb` (`UpperTorso`), `GuardPauldron_L/R.glb` (`LeftUpperArm`/`RightUpperArm`). Semua via `WeldConstraint` (`0 Motor6D`).
  - **Budget Target**: `< 1,800` tris total kit.
  - **PBR Rekomendasi**: `FrontierFort` (`Dark_Girder`, `Corrugated_Iron`, `Hazard_Stripe`).

### 10.9 `BanditDuelist_Outfit` (**PENDING - P2** | Upgrade dari Bandit Scavenger)
- **Nano Banana 3 Prompt**:
  > Heavy post-apocalyptic bandit duelist melee armor kit (separate pieces laid cleanly on sheet for blocky Roblox R15: spiked welded steel hood mask, heavy layered scrap breastplate with leather belt straps, asymmetric forearm steel bracer guard), solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Distinct silhouette from basic scavengers: heavier dark-iron plate layers over ragged crimson-brown cloth wraps, bolted rebar collar ridge guarding the neck, thick notched left-forearm parry bracer. Oxidized metal, subtle edge wear, no body inside, no text.
- **`bpy` Specs**:
  - **Output Terpisah**: `DuelistMask.glb`, `DuelistChestplate.glb`, `DuelistBracer_L.glb`. Semua via `WeldConstraint` (`0 Motor6D`).
  - **Budget Target**: `< 2,000` tris total kit.
  - **PBR Rekomendasi**: `FrontierFort` (`Rust_BlastDoor`, `Dark_Girder`, `Hazard_Stripe`).

### 10.10 `OutlawSmuggler_NPC` (**PENDING - P3** | Kit Outfit Smuggler)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic tropical river outlaw smuggler outfit kit (separate wearable gear laid cleanly for blocky Roblox R15: wide weathered olive boonie/straw sun hat with scarf band, asymmetric poncho-style canvas shoulder cape with cross-body leather ammo bandolier, compact hip ledger pouch), solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Grounded shady black-market trader silhouette suited to a humid Jakarta river camp. Weathered muted brown, olive, and dark faded teal fabric textures, no body inside, no text.
- **`bpy` Specs**:
  - **Output Terpisah**: `SmugglerHat.glb`, `SmugglerCapeVest.glb`, `SmugglerHipPouch.glb`.
  - **Budget Target**: `< 1,800` tris total kit.
  - **PBR Rekomendasi**: `JakartaFoliageAndCamp` (`Smuggler_Tarp`, `Contraband_Wood`) atau `FrontierFort`.

### 10.11 `ShelterArtisan_NPC` (**PENDING - P3** | Kit Outfit Crafter)
- **Nano Banana 3 Prompt**:
  > Post-apocalyptic weaponsmith and shelter artisan workshop outfit kit (separate wearable gear laid cleanly for blocky Roblox R15: flipped-up brass-rimmed welding goggles headband, heavy dark oil-stained leather blacksmith apron with riveted tool chest pocket, thick reinforced heat-glove cuff accents), solid neutral light-grey backdrop (#D8DCE0), flat studio lighting. Warm pragmatic craftsman silhouette matching a metalworking forge station. No body inside, no text.
- **`bpy` Specs**:
  - **Output Terpisah**: `ArtisanGoggles.glb`, `ArtisanApron.glb`.
  - **Budget Target**: `< 1,400` tris total kit.
  - **PBR Rekomendasi**: `FrontierFort` (`Rust_BlastDoor`, `Deck_Timber`, `Dark_Girder`, `Alloy_Latch`).

---

## 11. Checklist QA Sebelum Upload Open Cloud

1. **Geometri**: Manifold bersih, `recalc_face_normals` sudah jalan, tidak ada N-gon ekstrem atau internal overlapping face.
2. **Skala & Pivot**: `1.0` Blender unit = `1.0` stud, transform diterapkan (`Ctrl+A` / `export_apply=True`), `min Z = 0.0` (kecuali plinth/pier bawah tanah).
3. **Child Hooks**: Verifikasi nama persis `LampHead`, `TunnelLight_L`, `TunnelLight_R`, `PortalBanner`, dan `VmsScreen` untuk Batch 9 & 10.
4. **UV & Material**: Semua face masuk ke kotak UV region masing-masing dengan padding anti-bleed (`3%` JakartaWorld / `18%` JakartaTollway); `.glb` export membawa fallback `512x512` RGB Albedo.
5. **Visual Preview**: Render contact sheet EEVEE (Depan, Samping, Atas, 3/4, dan pembanding tinggi karakter R15 `5.2` stud) dan cek siluet sebelum upload.
6. **Registrasi**: Catat AssetId hasil Open Cloud ke `src/shared/WeaponAssets.luau`, mapping keluarga PBR di `src/server/survival/CloudModelLoader.luau` + `src/shared/PbrSurfaceAppearances.model.json`, lalu perbarui [ASSET_PRODUCTION_LIST.md](../ASSET_PRODUCTION_LIST.md).
