# ArmoredBehemoth Animation Requirements

Brief kebutuhan animasi khusus ArmoredBehemoth. Ini bukan bukti clip sudah dibuat, diuji, atau di-upload.

## Identitas gerak

ArmoredBehemoth adalah quadruped besar berlapis armor. Gait harus menunjukkan inersia, tumpuan lebar, dan langkah berat. Jangan meniru kecepatan atau bounce StalkerHound.

## Rig spec untuk blockout

Hierarchy memakai `QUAD_BONES`. Pivot Behemoth lebih lebar dan lebih jauh dari torso daripada Hound; gunakan nilai ini sebagai anchor saat blocking.

```lua
local RIG_SPEC = {
    IsBipedal = false,
    HipHeight = 4.30,
    UpperTorsoBlenderCenter = Vector3.new(0, 0.5445, 1.9305),
    Waist = Vector3.new(0, 0.099, 0.528),
    Neck = Vector3.new(0, 0.462, -4.2075),
    TailJoint = Vector3.new(0, 0.132, 4.257),
    FL = { Hip = Vector3.new(-2.838, -0.264, -2.772), Knee = Vector3.new(-2.937, -2.112, -2.343), Ankle = Vector3.new(-2.937, -3.498, -2.739) },
    FR = { Hip = Vector3.new(2.838, -0.264, -2.772), Knee = Vector3.new(2.937, -2.112, -2.343), Ankle = Vector3.new(2.937, -3.498, -2.739) },
    RL = { Hip = Vector3.new(-2.673, -0.231, 2.772), Knee = Vector3.new(-2.772, -2.046, 2.046), Ankle = Vector3.new(-2.772, -3.399, 2.871) },
    RR = { Hip = Vector3.new(2.673, -0.231, 2.772), Knee = Vector3.new(2.772, -2.046, 2.046), Ankle = Vector3.new(2.772, -3.399, 2.871) },
}
```

Contoh pose block sebelum ground slam. Ini hanya blocking awal; pose impact dan recovery harus dibuat sebagai key terpisah.

```python
BLOCK_SLAM_PRELOAD = {
    "LowerTorso": ((-5.0, 0.0, 0.0), (0.0, 0.0, 0.04)),
    "UpperTorso": ((-10.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "Head": ((-4.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "FL_UpperLeg": ((-10.0, 0.0, -4.0), (0.0, 0.0, 0.0)),
    "FR_UpperLeg": ((-10.0, 0.0, 4.0), (0.0, 0.0, 0.0)),
    "RL_UpperLeg": ((8.0, 0.0, -2.0), (0.0, 0.0, 0.0)),
    "RR_UpperLeg": ((8.0, 0.0, 2.0), (0.0, 0.0, 0.0)),
}
```

## Kebutuhan clip

- **Idle:** napas berat, kepala stabil, dan armor bereaksi kecil setelah perubahan berat.
- **Walk:** planted steps dengan transfer beban yang jelas dari bahu ke pinggul. Jaga pusat massa stabil.
- **Run:** gallop berat ala bear/bison dengan fase persiapan dorong dan landing yang terbaca.
- **TurnL / TurnR:** pivot bertahap dengan kaki luar menahan beban. Hindari putaran badan cepat tanpa langkah.
- **Attack1:** serangan dasar berjangkauan dekat sesuai telegraph controller.
- **Attack2:** ground slam. Kedua lengan mengangkat atau menyiapkan beban, lalu menghantam lantai dengan impact yang jelas.
- **Attack3:** charge atau tail-whip sesuai mapping controller. Antisipasi harus memberi tahu pemain arah ancaman.
- **Stagger:** armor dan torso tertinggal sesaat setelah impact, lalu kaki mengambil langkah pemulihan.
- **Limp:** loop satu sisi saat tendon belakang putus. Sisi cedera lebih pendek langkahnya dan kehilangan charge, sementara sisi sehat menahan beban lebih besar.
- **Fall:** non-loop, jatuh berat setelah momentum atau tumpuan hilang. Armor dan torso mengikuti urutan yang berbeda, lalu tubuh berhenti dengan impact tanah yang jelas.
- **Recover:** non-loop, bangkit dari posisi jatuh dengan transfer beban bertahap. Kaki luar menahan beban, lalu torso dan armor naik tanpa memantul.
- **Death:** non-loop, pose mati yang stabil dan siap di-carve. Pertahankan tumpuan berat dan siluet armor tanpa membuat tubuh terlihat masih bernapas.

`Stagger` tetap dipakai sebagai reaksi `Hurt`. Buat clip `Hurt` terpisah hanya jika gameplay butuh reaksi yang berbeda dari stagger.

## Kondisi armor dan tendon

- Armor yang hancur perlu mengubah siluet tanpa mengubah pusat massa secara tidak masuk akal.
- Tendon belakang yang putus menjatuhkan sisi tersebut, memperpendek langkah, dan menghilangkan charge bila memang dinonaktifkan gameplay.
- Bedakan stagger singkat dari collapse akibat tendon.

## Kriteria review

- Tiap pijakan terasa berat, tetapi model tetap responsif untuk belok dan menyerang.
- Landing tidak membuat tubuh melayang atau memantul berlebihan.
- Ground slam dan charge punya wind-up, impact, dan recovery terpisah.
- Uji pada model Behemoth sebenarnya serta blend locomotion dengan stagger dan collapse.

## Referensi

- Generator: [build_monster_als_anims.py](../../assets/blender/Monsters/build_monster_als_anims.py)
- Sistem gait dan tendon: [MonsterRigBuilder](../../src/server/survival/MonsterRigBuilder)
- Daftar clip gameplay: [ANIMS_ASSET_LIST.md](../../ANIMS_ASSET_LIST.md)
