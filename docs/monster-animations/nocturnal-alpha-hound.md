# NocturnalAlphaHound Animation Requirements

Brief kebutuhan animasi khusus NocturnalAlphaHound. Ini bukan bukti clip sudah dibuat, diuji, atau di-upload.

## Identitas gerak

Alpha tetap quadruped seperti StalkerHound, tetapi lebih dominan dan menekan mangsa. Perbedaannya datang dari sikap, distribusi berat, dan keputusan bergerak, bukan hanya menambah kecepatan atau twitch.

## Rig spec untuk blockout

Hierarchy sama dengan `QUAD_BONES`: `HumanoidRootPart > LowerTorso > UpperTorso > Head`; `Tail` di `LowerTorso`; kaki depan `FL/FR` di `UpperTorso`; kaki belakang `RL/RR` di `LowerTorso`. `JointSpecs.luau` belum punya entry khusus `NocturnalAlphaHound`, jadi runtime memakai fallback `StalkerHound`. Alpha dibedakan lewat pose dan timing, bukan rig palsu yang berbeda.

```lua
local RIG_SPEC = {
    IsBipedal = false,
    BaseSpec = "StalkerHound",
    HipHeight = 2.60,
    UpperTorsoBlenderCenter = Vector3.new(0, 0.3429, 1.06),
    Waist = Vector3.new(0, 0.05, 0.25),
    Neck = Vector3.new(0, 0.32, -2.28),
    TailJoint = Vector3.new(0, 0.08, 2.28),
    FrontLegs = { "FL_UpperLeg", "FL_LowerLeg", "FL_Foot", "FR_UpperLeg", "FR_LowerLeg", "FR_Foot" },
    HindLegs = { "RL_UpperLeg", "RL_LowerLeg", "RL_Foot", "RR_UpperLeg", "RR_LowerLeg", "RR_Foot" },
}
```

Contoh satu pose block dominan. Tambahkan pasangan plant kaki belakang dan depan pada fase lain, jangan mengubah hierarchy untuk membuat Alpha terasa lebih berat.

```python
BLOCK_STALK = {
    "LowerTorso": ((7.0, 2.0, 0.0), (0.0, 0.0, -0.08)),
    "UpperTorso": ((5.0, -2.0, 0.0), (0.0, 0.0, 0.0)),
    "Head": ((-6.0, 0.0, 7.0), (0.0, 0.0, 0.0)),
    "FL_UpperLeg": ((18.0, 0.0, -6.0), (0.0, 0.0, 0.0)),
    "RL_UpperLeg": ((-18.0, 0.0, 4.0), (0.0, 0.0, 0.0)),
    "Tail": ((8.0, 4.0, 0.0), (0.0, 0.0, 0.0)),
}
```

## Kebutuhan clip

- **Idle:** diam lebih terkendali, kepala mengunci target dan sesekali mengecek sekeliling sebelum mengambil inisiatif.
- **Walk:** stalking rendah dengan bahu maju dan langkah yang lebih berat daripada StalkerHound.
- **Run:** burst mengejar yang agresif, dengan tolakan dan landing yang kuat. Jangan beri hang-time panjang yang membuatnya tampak ringan.
- **TurnL / TurnR:** kepala dan bahu memimpin, lalu tubuh berputar; pertahankan arah ancaman selama pivot.
- **Attack1:** lunge atau gigitan utama sesuai telegraph gameplay.
- **Attack2:** pounce agresif dengan kompresi dan dorongan badan yang lebih kuat dari Hound biasa.
- **Attack3:** charge-lunge lurus dengan recovery yang menunjukkan berat dan momentum.
- **Stagger:** menahan dampak lebih baik dari Hound biasa, lalu kembali mengancam tanpa langsung snap ke pose awal.
- **Limp:** loop satu sisi saat tendon belakang putus. Alpha tetap dominan, tetapi sisi cedera tidak lagi menghasilkan tolakan penuh.
- **Fall:** non-loop, jatuh berat setelah momentum hilang. Pertahankan kontrol arah sampai tubuh menyentuh tanah, lalu berhenti tanpa bounce berlebihan.
- **Recover:** non-loop, bangkit dari tanah dan kembali mengancam. Bahu dan kepala harus mengambil arah target lebih dulu, lalu kaki menahan beban.
- **Death:** non-loop, pose mati yang stabil dan siap di-carve. Pose akhir harus tetap terlihat seperti Alpha, bukan menjadi pose StalkerHound biasa.

`Stagger` tetap dipakai sebagai reaksi `Hurt`. Buat clip `Hurt` terpisah hanya jika gameplay butuh reaksi yang berbeda dari stagger.

## Panggilan pack

Shriek atau alert pack harus memiliki antisipasi khusus: dada dan leher mengembang, kepala terangkat, lalu release yang tegas. Jangan jadikan shriek sebagai twitch idle. Jika shriek memakai action terpisah di controller, pertahankan sebagai clip tambahan dan jangan menyamarkannya sebagai salah satu serangan dasar.

## Kondisi cedera

Tendon belakang yang putus mengurangi tolakan pada sisi tersebut. Alpha masih terlihat dominan, tetapi langkah dan pounce harus menunjukkan sisi yang gagal.

## Kriteria review

- Siluetnya langsung terbaca lebih dominan dari StalkerHound tanpa menjadi Behemoth.
- Shriek bisa dibedakan dari roar, stagger, dan idle.
- Run dan pounce terasa punya beban, bukan sekadar lebih cepat.
- Uji pada model Alpha sebenarnya dengan blend dan state gameplay yang memakai alert pack.

## Referensi

- Generator: [build_monster_als_anims.py](../../assets/blender/Monsters/build_monster_als_anims.py)
- Konfigurasi spesies: [MonsterConfig.luau](../../src/shared/survival/MonsterConfig.luau)
- Daftar clip gameplay: [ANIMS_ASSET_LIST.md](../../ANIMS_ASSET_LIST.md)
