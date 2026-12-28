# CiliwungCrawler Animation Requirements

Brief kebutuhan animasi khusus CiliwungCrawler. Ini bukan bukti clip sudah dibuat, diuji, atau di-upload.

## Identitas gerak

CiliwungCrawler adalah predator amfibi-reptil yang rendah, lebar, dan bergerak dengan empat kaki serta ekor. Pusat tubuh dekat tanah; ekor membantu mendorong dan menyeimbangkan gerak.

## Rig spec untuk blockout

Hierarchy memakai `QUAD_BONES`, dengan kaki depan terpasang ke `UpperTorso`, kaki belakang ke `LowerTorso`, dan ekor ke `LowerTorso`. Pivot dibuat lebih rendah dan lebih melebar dari Hound agar blocking tidak berubah menjadi gait anjing.

```lua
local RIG_SPEC = {
    IsBipedal = false,
    HipHeight = 1.90,
    UpperTorsoBlenderCenter = Vector3.new(0, 0.04, 0.94),
    Waist = Vector3.new(0, -0.02, 0.24),
    Neck = Vector3.new(0, 0.04, -2.10),
    TailJoint = Vector3.new(0, -0.04, 2.60),
    FL = { Hip = Vector3.new(-1.24, -0.14, -1.34), Knee = Vector3.new(-1.90, -0.86, -1.10), Ankle = Vector3.new(-1.76, -1.58, -1.38) },
    FR = { Hip = Vector3.new(1.24, -0.14, -1.34), Knee = Vector3.new(1.90, -0.86, -1.10), Ankle = Vector3.new(1.76, -1.58, -1.38) },
    RL = { Hip = Vector3.new(-1.14, -0.16, 1.68), Knee = Vector3.new(-1.82, -0.86, 1.32), Ankle = Vector3.new(-1.70, -1.58, 1.84) },
    RR = { Hip = Vector3.new(1.14, -0.16, 1.68), Knee = Vector3.new(1.82, -0.86, 1.32), Ankle = Vector3.new(1.70, -1.58, 1.84) },
}
```

Pose block awal saat tubuh siap melakukan mud-slide. Translasi root/tubuh tetap kecil; dorongan utama datang dari kaki dan ekor.

```python
BLOCK_SLIDE_PRELOAD = {
    "LowerTorso": ((4.0, 0.0, 0.0), (0.0, 0.0, -0.42)),
    "UpperTorso": ((-2.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "Head": ((-7.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "FL_UpperLeg": ((22.0, 0.0, -20.0), (0.0, 0.0, 0.0)),
    "FR_UpperLeg": ((22.0, 0.0, 20.0), (0.0, 0.0, 0.0)),
    "RL_UpperLeg": ((-18.0, 0.0, -16.0), (0.0, 0.0, 0.0)),
    "RR_UpperLeg": ((-18.0, 0.0, 16.0), (0.0, 0.0, 0.0)),
    "Tail": ((-12.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
}
```

## Kebutuhan clip

- **Idle:** napas berat rendah, sedikit gerak insang, dan ekor menjaga keseimbangan. Jangan memberi bob besar.
- **Walk:** langkah merayap dengan kaki menyebar ke samping. Bahu, perut, dan pinggul bergerak bergelombang.
- **Run:** mud-slide lunge, bukan gallop tinggi. Dada turun, kaki dan ekor mendorong, cakar depan membantu rem.
- **TurnL / TurnR:** kepala menyapu arah baru lebih dulu; badan lebar dan ekor menyusul dengan lag.
- **Attack1:** snap bite ke depan dengan jarak pendek.
- **Attack2:** bile spit dengan sac mengembang, recoil, lalu recovery.
- **Attack3:** tail-lash yang menyapu belakang atau samping, dengan rotasi berasal dari pinggul.
- **Stagger:** badan melebar dan menahan lantai; recovery mendorong tubuh naik dari kaki, bukan berdiri seperti humanoid.
- **Limp:** loop satu sisi saat tendon belakang putus. Sisi cedera menjatuhkan tubuh dan mengurangi mud-slide lunge, sementara ekor tetap membantu keseimbangan.
- **Fall:** non-loop, jatuh rendah dari pose aktif atau pounce. Pertahankan tubuh dekat tanah dan gunakan ekor untuk mengurangi rotasi sebelum kontak.
- **Recover:** non-loop, dorong tubuh kembali dari tanah dengan kaki dan ekor. Hindari gerakan berdiri seperti humanoid.
- **Death:** non-loop, pose mati yang stabil dan siap di-carve. Tubuh tetap rendah dan melebar, dengan ekor berhenti tanpa snap.

`Stagger` tetap dipakai sebagai reaksi `Hurt`. Buat clip `Hurt` terpisah hanya jika gameplay butuh reaksi yang berbeda dari stagger.

## Kondisi cedera

Tendon kaki belakang yang putus menjatuhkan sisi terkait dan mengurangi kemampuan mud-slide lunge. Jangan menonaktifkan gerak ekor yang masih sehat.

## Kriteria review

- Perut tetap dekat tanah selama gait utama.
- Tidak ada airtime seperti pounce Hound.
- Arah tail-lash terbaca dan ekor tidak menembus badan.
- Uji pada model sebenarnya di permukaan datar dan miring, termasuk pose spit serta lunge.

## Referensi

- Generator: [build_monster_als_anims.py](../../assets/blender/Monsters/build_monster_als_anims.py)
- Desain anatomi dan serangan: [CILIWUNGCRAWLER_DESIGN_SPEC.md](../../assets/blender/Monsters/CILIWUNGCRAWLER_DESIGN_SPEC.md)
- Daftar clip gameplay: [ANIMS_ASSET_LIST.md](../../ANIMS_ASSET_LIST.md)
