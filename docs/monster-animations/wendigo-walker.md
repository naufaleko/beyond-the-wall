# WendigoWalker Animation Requirements

Brief kebutuhan animasi khusus WendigoWalker. Ini bukan bukti clip sudah dibuat, diuji, atau di-upload.

## Identitas gerak

WendigoWalker adalah stalker bipedal tinggi dengan kaki digitigrade, punggung membungkuk, tanduk lebar, dan lengan sabit sangat panjang. Jangan memakai gait quadruped atau jalan humanoid standar.

## Rig spec untuk blockout

Pakai hierarchy `BIPED_BONES`: `HumanoidRootPart > LowerTorso > UpperTorso > Head`; `Tail` di `LowerTorso`; lengan `FL/FR` di `UpperTorso`; kaki digitigrade `RL/RR` di `LowerTorso`. Nama `FL/FR` tetap dipakai oleh asset dan controller untuk lengan depan.

```lua
local RIG_SPEC = {
    IsBipedal = true,
    HipHeight = 4.62,
    UpperTorsoBlenderCenter = Vector3.new(0, 2.5, 0.5),
    Waist = Vector3.new(0, 1.35, -0.18),
    Neck = Vector3.new(0, 3.32, -1.12),
    TailJoint = Vector3.new(0, -0.18, 0.52),
    FL = { Hip = Vector3.new(-1.42, 2.88, -0.68), Knee = Vector3.new(-1.78, 0.36, -0.28), Ankle = Vector3.new(-1.66, -2.32, -1.22) },
    FR = { Hip = Vector3.new(1.42, 2.88, -0.68), Knee = Vector3.new(1.78, 0.36, -0.28), Ankle = Vector3.new(1.66, -2.32, -1.22) },
    RL = { Hip = Vector3.new(-0.86, -0.05, 0.10), Knee = Vector3.new(-0.96, -2.18, -0.92), Ankle = Vector3.new(-0.98, -3.92, 0.38) },
    RR = { Hip = Vector3.new(0.86, -0.05, 0.10), Knee = Vector3.new(0.96, -2.18, -0.92), Ankle = Vector3.new(0.98, -3.92, 0.38) },
}
```

Pose block contoh untuk contact kiri. Tuple mengikuti format `bake_action`: rotasi XYZ derajat dan translasi lokal. Ini blocking awal, bukan pose akhir atau kurva loop.

```python
BLOCK_CONTACT_LEFT = {
    "LowerTorso": ((22.0, 3.0, -8.0), (0.0, 0.0, -0.08)),
    "UpperTorso": ((36.0, -5.0, 12.0), (0.0, 0.0, 0.0)),
    "Head": ((-34.0, 8.0, 22.0), (0.0, 0.0, 0.0)),
    "RL_UpperLeg": ((-10.0, 0.0, -4.0), (0.0, 0.0, 0.0)),
    "RL_LowerLeg": ((32.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "RR_UpperLeg": ((-38.0, 0.0, 5.0), (0.0, 0.0, 0.0)),
    "RR_LowerLeg": ((62.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "FL_UpperLeg": ((30.0, -12.0, -16.0), (0.0, 0.0, 0.0)),
    "FR_UpperLeg": ((54.0, 12.0, 18.0), (0.0, 0.0, 0.0)),
}
```

## Kebutuhan clip

- **Idle:** napas pelan, distribusi berat tidak rata, kepala miring dan mengunci target. Twitch jarang, bukan getaran seluruh badan terus-menerus.
- **Walk:** cycle lambat dan tidak rata. Tiap kaki punya plant, transfer beban, toe-off, lalu drag atau swing. Satu sisi sedikit terlambat agar limp terasa disengaja, bukan salah timing.
- **Run:** lurch-sprint bipedal dengan langkah lebih panjang dan reach kedua cakar. Jangan hanya mempercepat `Walk`.
- **TurnL / TurnR:** kepala memeriksa target lebih dulu, torso dan pelvis berputar sesudahnya, lalu kaki mengambil langkah koreksi.
- **Attack1 / Attack2:** serangan swipe atau pounce mengikuti pose telegraph yang aktif. Jangan gunakan satu ayunan generik untuk semua aksi.
- **Attack3:** pounce dengan kompresi bipedal, dorongan kaki belakang, reach lengan, lalu landing dan recovery yang terbaca.
- **Stagger:** tubuh tinggi kehilangan keseimbangan, lengan mencari tumpuan, lalu kaki digitigrade mengambil langkah pemulihan.
- **Limp:** loop satu sisi saat kaki digitigrade cedera. Kaki cedera tertinggal dan kehilangan tolakan, sementara kaki sehat menyerap beban lebih besar.
- **Fall:** non-loop, jatuh tinggi ke depan atau ke samping setelah kehilangan keseimbangan. Satu lengan boleh menyentuh tanah lebih dulu, lalu badan dan kaki mengikuti dengan urutan yang terbaca.
- **Recover:** non-loop, bangkit dari posisi jatuh kembali ke stance bipedal. Cakar dan kaki digitigrade mengambil tumpuan, lalu torso dan kepala kembali condong.
- **Death:** non-loop, pose mati yang stabil dan siap di-carve. Pertahankan postur membungkuk dan tanduk, tetapi hentikan gerak secondary motion.

`Stagger` tetap dipakai sebagai reaksi `Hurt`. Buat clip `Hurt` terpisah hanya jika gameplay butuh reaksi yang berbeda dari stagger.

## Detail gait

### Kaki

- Lutut dan hock bergerak seperti kaki digitigrade.
- Telapak mendarat toe-first dan tumit tetap terangkat.
- Kaki tumpu stabil; tidak skating atau melayang.
- Hindari langkah simetris sempurna. Satu kaki boleh tertinggal atau lebih berat, tetapi fase plant dan drag tetap konsisten.

### Pelvis dan torso

- Pelvis memindahkan beban sebelum kaki lepas dari tanah.
- Rusuk dan bahu menyusul dengan lag, sementara punggung tetap condong.
- Gerak vertikal kecil dan berasal dari transfer berat, bukan bob naik-turun periodik.

### Lengan, kepala, dan secondary motion

- Lengan tidak mengayun sebagai pendulum yang berlawanan sempurna dengan kaki.
- Satu cakar dapat menyeret atau menggores tanah, sementara yang lain menggantung lebih tinggi dan menyapu ruang.
- Siku, pergelangan, dan cakar menyusul dengan delay yang berbeda.
- Kepala mempertahankan lock ke arah target saat torso bergeser. Cocked tilt dan twitch terjadi sesekali dengan jeda hening.
- Ekor/kabel dan bagian punggung mengikuti perubahan berat dengan terlambat; jangan samakan fase semua bagian.

## Gap pada generator saat ini

`eval_walk` saat ini memakai variasi sinus dan skew fase, tetapi belum mendeskripsikan pijakan sebagai fase yang dapat diperiksa. Evaluator `Walk` belum memberi pose khusus untuk `FL_Foot`, `FR_Foot`, `RL_Foot`, `RR_Foot`, atau `Tail`; root juga belum memiliki track gait tersendiri. Ini adalah gap yang perlu diperiksa saat revisi, bukan klaim bahwa hasil runtime pasti skating.

Sheet [MONSTER_WENDIGOWALKER_SHEET.png](../../assets/blender/Monsters/preview/MONSTER_WENDIGOWALKER_SHEET.png) memakai rig preview proxy. Gunakan untuk timing dasar saja; review visual final perlu memakai model Wendigo sebenarnya agar kontak kaki, cakar, dan siluet punggung dapat dinilai.

## Kriteria review

- Tampilkan model Wendigo bertekstur pada pose contact, passing, drag, dan recovery dari depan serta samping.
- Loop kembali tanpa pop pada batas akhir.
- Kaki tumpu tidak skating; asimetri dan lengan panjang terbaca dari jarak gameplay.
- Uji blend `Idle` ke `Walk`, `Walk` ke `Run`, pivot, stagger, dan limp di Roblox Studio.

## Referensi

- Generator: [build_monster_als_anims.py](../../assets/blender/Monsters/build_monster_als_anims.py)
- Rig pose: [BIPED_BONES](../../assets/blender/Monsters/build_monster_als_anims.py)
- Blend locomotion: [BipedAnimLoop.luau](../../src/server/survival/MonsterRigBuilder/BipedAnimLoop.luau)
- Daftar clip gameplay: [ANIMS_ASSET_LIST.md](../../ANIMS_ASSET_LIST.md)
