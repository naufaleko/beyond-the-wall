# CinderGoliath Animation Requirements

Brief kebutuhan animasi khusus CinderGoliath. Ini bukan bukti clip sudah dibuat, diuji, atau di-upload.

## Identitas gerak

CinderGoliath adalah boss Ring 3 yang masif, berbahu lebar, berlapis kerak basalt, dan memiliki inti tungku. Rig locomotion saat ini memakai struktur quadruped; pertahankan tumpuan empat anggota tubuh meskipun desainnya terinspirasi gorila.

## Rig spec untuk blockout

Hierarchy memakai `QUAD_BONES`, tetapi anchor Cinder lebih tinggi dan lebih lebar. Pertahankan kaki depan sebagai tumpuan berat; jangan ubah menjadi rig bipedal saat membuat pose gorila.

```lua
local RIG_SPEC = {
    IsBipedal = false,
    HipHeight = 5.70,
    UpperTorsoBlenderCenter = Vector3.new(0, 2.45, 1.38),
    Waist = Vector3.new(0, 0.45, 0.45),
    Neck = Vector3.new(0, 3.25, -2.95),
    TailJoint = Vector3.new(0, -0.35, 3.10),
    FL = { Hip = Vector3.new(-2.62, 2.75, -2.15), Knee = Vector3.new(-3.06, -0.95, -1.85), Ankle = Vector3.new(-2.88, -4.55, -2.55) },
    FR = { Hip = Vector3.new(2.62, 2.75, -2.15), Knee = Vector3.new(3.06, -0.95, -1.85), Ankle = Vector3.new(2.88, -4.55, -2.55) },
    RL = { Hip = Vector3.new(-1.92, -0.65, 2.15), Knee = Vector3.new(-2.12, -2.95, 1.65), Ankle = Vector3.new(-2.08, -4.85, 2.45) },
    RR = { Hip = Vector3.new(1.92, -0.65, 2.15), Knee = Vector3.new(2.12, -2.95, 1.65), Ankle = Vector3.new(2.08, -4.85, 2.45) },
}
```

Pose block awal charge: bahu turun, kaki belakang memuat tenaga, dan badan belum meluncur maju.

```python
BLOCK_CHARGE_PRELOAD = {
    "LowerTorso": ((-4.0, 0.0, 0.0), (0.0, 0.0, 0.06)),
    "UpperTorso": ((-12.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "Head": ((-6.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "FL_UpperLeg": ((-8.0, 0.0, -6.0), (0.0, 0.0, 0.0)),
    "FR_UpperLeg": ((-8.0, 0.0, 6.0), (0.0, 0.0, 0.0)),
    "RL_UpperLeg": ((16.0, 0.0, -3.0), (0.0, 0.0, 0.0)),
    "RR_UpperLeg": ((16.0, 0.0, 3.0), (0.0, 0.0, 0.0)),
    "Tail": ((8.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
}
```

## Kebutuhan clip

- **Idle:** berat dan tenang, dengan napas panas atau gerak kecil di sekitar inti. Jangan gunakan twitch cepat seperti RukoLurker.
- **Walk:** langkah lambat yang menekan lantai. Transfer massa terasa pada bahu dan pinggul; hentakan kecil muncul setelah kaki mendarat.
- **Run:** charge pendek dan kuat. Bahu menunduk lebih dulu, lalu kaki belakang mendorong badan.
- **TurnL / TurnR:** putar badan bertahap; kaki dan ekor membantu menjaga keseimbangan massa.
- **Attack1:** serangan jarak dekat sesuai telegraph controller.
- **Attack2:** ground slam dengan persiapan lengan yang lebar dan impact berat.
- **Attack3:** charge atau tail-club sweep mengikuti mapping controller, dengan arah serangan terbaca sebelum release.
- **Stagger:** hilang keseimbangan secara lambat, kerak dan torso menyusul setelah impact, lalu pulih ke tumpuan rendah.
- **Limp:** loop satu sisi saat tendon rusak. Sisi cedera ambruk dan charge dihentikan, sementara bahu dan inti tetap mempertahankan berat boss.
- **Fall:** non-loop, jatuh berat setelah kehilangan tumpuan. Bahu, kerak basalt, dan kaki harus menyentuh tanah dalam urutan yang terbaca tanpa pantulan berlebihan.
- **Recover:** non-loop, bangkit dari posisi jatuh dengan gerakan berat dan bertahap. Bahu dan kaki menahan beban lebih dulu, lalu torso dan inti kembali stabil.
- **Death:** non-loop, pose mati yang stabil dan siap di-carve. Vent dan inti harus berhenti, dengan kerak tetap membentuk siluet boss yang berat.

`Stagger` tetap dipakai sebagai reaksi `Hurt`. Buat clip `Hurt` terpisah hanya jika gameplay butuh reaksi yang berbeda dari stagger.

## Vent, core, dan part-break

- Magma vent membuka atau mengembang sebelum pelepasan thermal.
- Kerusakan core mengubah intensitas pose dan dapat menghentikan serangan yang bergantung pada vent.
- Tendon yang rusak menyebabkan satu sisi ambruk dan charge tidak lagi dipakai jika gameplay menonaktifkannya.
- Armor yang lepas mengubah kontur bahu/punggung, bukan sekadar berkedip saat animasi berjalan.

## Kriteria review

- CinderGoliath terbaca lebih masif dari ArmoredBehemoth pada ukuran thumbnail.
- Gerak lambat tetap punya aksen berat, bukan hanya animasi diperlambat.
- Slam, charge, vent, dan tail sweep punya siluet yang berbeda.
- Uji pada model sebenarnya dan periksa tinggi impact di medan kawah.

## Referensi

- Generator: [build_monster_als_anims.py](../../assets/blender/Monsters/build_monster_als_anims.py)
- Desain anatomi dan kit boss: [CINDERGOLIATH_DESIGN_SPEC.md](../../assets/blender/Monsters/CINDERGOLIATH_DESIGN_SPEC.md)
- Daftar clip gameplay: [ANIMS_ASSET_LIST.md](../../ANIMS_ASSET_LIST.md)
