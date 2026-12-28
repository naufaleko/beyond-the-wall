# RukoLurker Animation Requirements

Brief kebutuhan animasi khusus RukoLurker. Ini bukan bukti clip sudah dibuat, diuji, atau di-upload.

## Identitas gerak

RukoLurker adalah penyergap indoor yang buta dan mengandalkan pendengaran. Tubuhnya rendah, pinggang tertarik, lengan depan panjang, dan crest akustik membaca arah suara. Hindari tatapan visual seolah memiliki mata normal.

## Rig spec untuk blockout

Hierarchy memakai `QUAD_BONES`: kepala berada di `UpperTorso`, `Tail` di `LowerTorso`, kaki depan menempel ke `UpperTorso`, dan kaki belakang ke `LowerTorso`. Pivot Ruko spesifik diambil dari [JointSpecs.luau](../../src/server/survival/MonsterRigBuilder/JointSpecs.luau).

```lua
local RIG_SPEC = {
    IsBipedal = false,
    HipHeight = 2.60,
    UpperTorsoBlenderCenter = Vector3.new(0, 0.21, 0.96),
    Waist = Vector3.new(0, 0.04, 0.26),
    Neck = Vector3.new(0, 0.14, -2.14),
    TailJoint = Vector3.new(0, 0.06, 2.30),
    FL = { Hip = Vector3.new(-1.26, 0.02, -1.44), Knee = Vector3.new(-1.38, -1.24, -1.08), Ankle = Vector3.new(-1.30, -2.22, -1.48) },
    FR = { Hip = Vector3.new(1.26, 0.02, -1.44), Knee = Vector3.new(1.38, -1.24, -1.08), Ankle = Vector3.new(1.30, -2.22, -1.48) },
    RL = { Hip = Vector3.new(-1.02, -0.10, 1.56), Knee = Vector3.new(-1.12, -1.18, 0.96), Ankle = Vector3.new(-1.12, -2.06, 1.76) },
    RR = { Hip = Vector3.new(1.02, -0.10, 1.56), Knee = Vector3.new(1.12, -1.18, 0.96), Ankle = Vector3.new(1.12, -2.06, 1.76) },
}
```

Pose block awal untuk listening stance. Angka ini hanya starting pose; tambahkan pose crest mengarah ke suara dan pose rendah sebelum pounce.

```python
BLOCK_LISTEN = {
    "LowerTorso": ((8.0, 0.0, 0.0), (0.0, 0.0, -0.34)),
    "UpperTorso": ((6.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "Head": ((-4.0, 8.0, 12.0), (0.0, 0.0, 0.0)),
    "FL_UpperLeg": ((16.0, 0.0, -14.0), (0.0, 0.0, 0.0)),
    "FR_UpperLeg": ((14.0, 0.0, 14.0), (0.0, 0.0, 0.0)),
    "Tail": ((-4.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
}
```

## Kebutuhan clip

- **Idle:** tahan diam, dengarkan, lalu gerakkan kepala atau crest sedikit ke sumber suara. Twitch harus jarang dan terarah.
- **Walk:** creep rendah dengan anggota tubuh menyebar. Sisipkan jeda mendengar, lalu gerak pendek yang cepat.
- **Run:** burst menuju sumber suara atau pounce; pertahankan pusat tubuh dekat lantai.
- **TurnL / TurnR:** crest dan kepala mengarah lebih dulu ke sumber, lalu bahu dan pinggul memutar.
- **Attack1:** serangan jarak dekat dengan lengan atau gigitan sesuai telegraph.
- **Attack2:** pounce yang dimulai dari pose rendah dan berakhir dengan kontak kuat.
- **Attack3:** charge-lunge pendek dengan arah sasaran yang jelas.
- **Stagger:** benturan memutus orientasi sesaat; recovery dimulai dengan kembali mencari arah suara.
- **Limp:** loop satu sisi saat tendon belakang rusak. Sisi cedera terseret dan kemampuan menerkam berkurang tanpa menghentikan gerak crest.
- **Fall:** non-loop, jatuh rendah ke samping atau ke depan setelah kehilangan keseimbangan. Pertahankan gerak crest dan tubuh dekat tanah sebelum kontak.
- **Recover:** non-loop, bangkit dari posisi rendah dan kembali mendengar arah suara. Crest dan kepala mengarah lebih dulu, lalu tubuh mendorong dari kaki.
- **Death:** non-loop, pose mati yang stabil dan siap di-carve. Tubuh boleh melebar atau menempel tanah, tetapi crest tidak boleh terlihat hidup.

`Stagger` tetap dipakai sebagai reaksi `Hurt`. Buat clip `Hurt` terpisah hanya jika gameplay butuh reaksi yang berbeda dari stagger.

## Vocal sac dan serangan suara

Vocal sac harus mengembang sebelum shriek. Antisipasi dan release perlu terbaca dari siluet depan dan samping. Gerakan kepala/crest menanggapi suara, bukan mengikuti arah pandang mata.

## Kondisi cedera

Tendon belakang yang rusak mengurangi kemampuan menerkam dan membuat sisi itu terseret. Jangan hanya menurunkan kecepatan seluruh badan.

## Kriteria review

- Animasi tetap terasa buta: tidak ada lock tatapan yang bergantung pada mata.
- Jeda mendengar terbaca sebagai keputusan, bukan animasi yang macet.
- Creep, burst, pounce, dan shriek memiliki pose antisipasi yang berbeda.
- Uji pada model RukoLurker sebenarnya di ruang sempit dan pada permukaan miring.

## Referensi

- Generator: [build_monster_als_anims.py](../../assets/blender/Monsters/build_monster_als_anims.py)
- Desain anatomi: [RUKOLURKER_DESIGN_SPEC.md](../../assets/blender/Monsters/RUKOLURKER_DESIGN_SPEC.md)
- Daftar clip gameplay: [ANIMS_ASSET_LIST.md](../../ANIMS_ASSET_LIST.md)
