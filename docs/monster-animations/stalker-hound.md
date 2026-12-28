# StalkerHound Animation Requirements

Brief kebutuhan animasi khusus StalkerHound. Ini bukan bukti clip sudah dibuat, diuji, atau di-upload.

## Identitas gerak

StalkerHound adalah pemburu quadruped cepat. Geraknya rendah dan ringan, dengan kepala yang mencari jejak dan ekor yang membantu menjaga keseimbangan saat berbelok. Jangan gunakan gait bipedal atau gerakan berat seperti Behemoth.

## Rig spec untuk blockout

Gunakan hierarchy quadruped bersama dari `QUAD_BONES`: `HumanoidRootPart > LowerTorso > UpperTorso > Head`; `Tail` di `LowerTorso`; kaki depan `FL/FR` di `UpperTorso`; kaki belakang `RL/RR` di `LowerTorso`. Pivot berikut adalah fallback StalkerHound di [JointSpecs.luau](../../src/server/survival/MonsterRigBuilder/JointSpecs.luau), bukan dimensi mesh universal.

```lua
local RIG_SPEC = {
    IsBipedal = false,
    HipHeight = 2.60,
    UpperTorsoBlenderCenter = Vector3.new(0, 0.3429, 1.06),
    Waist = Vector3.new(0, 0.05, 0.25),
    Neck = Vector3.new(0, 0.32, -2.28),
    TailJoint = Vector3.new(0, 0.08, 2.28),
    FL = { Hip = Vector3.new(-1.18, -0.14, -1.48), Knee = Vector3.new(-1.22, -1.26, -1.24), Ankle = Vector3.new(-1.22, -2.14, -1.56) },
    FR = { Hip = Vector3.new(1.18, -0.14, -1.48), Knee = Vector3.new(1.22, -1.26, -1.24), Ankle = Vector3.new(1.22, -2.14, -1.56) },
    RL = { Hip = Vector3.new(-1.12, -0.12, 1.52), Knee = Vector3.new(-1.16, -1.22, 1.08), Ankle = Vector3.new(-1.16, -2.08, 1.68) },
    RR = { Hip = Vector3.new(1.12, -0.12, 1.52), Knee = Vector3.new(1.16, -1.22, 1.08), Ankle = Vector3.new(1.16, -2.08, 1.68) },
}
```

Contoh satu pose block untuk `eval_walk_block`. Tuple berisi rotasi XYZ dalam derajat lalu translasi lokal. Tambahkan pose kontak sisi seberang sebelum membangun kurva gait.

```python
BLOCK_CONTACT_FL_RR = {
    "LowerTorso": ((2.0, 0.0, -2.0), (0.0, 0.0, 0.02)),
    "Head": ((-3.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "FL_UpperLeg": ((24.0, 0.0, -4.0), (0.0, 0.0, 0.0)),
    "FL_LowerLeg": ((-12.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    "RR_UpperLeg": ((-20.0, 0.0, 3.0), (0.0, 0.0, 0.0)),
    "RR_LowerLeg": ((16.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
}
```

## Kebutuhan clip

- **Idle:** sniff pendek, telinga/kepala merespons sekitar, napas ringan. Sisakan jeda tenang sebelum perubahan fokus.
- **Walk:** patroli lateral empat-beat. Kaki menapak teratur, kepala rendah, bahu bergerak mendahului pinggul.
- **Run:** rotary gallop dengan tolakan kuat dari kaki belakang dan landing yang jelas. Bedakan bentuk siluetnya dari `Walk`, bukan hanya mempercepat clip.
- **TurnL / TurnR:** kepala dan bahu memulai arah baru, pinggul menyusul. Jangan biarkan kaki tumpu skating.
- **Attack1:** lunge atau gigitan jarak dekat sesuai telegraph gameplay.
- **Attack2:** pounce dengan kompresi badan, tolakan kaki belakang, dan impact saat mendarat.
- **Attack3:** charge-lunge pendek dengan garis serang yang terbaca.
- **Stagger:** reaksi ke arah hantaman; butuh satu langkah koreksi sebelum kembali ke stance.
- **Limp:** loop satu sisi saat tendon kaki belakang putus. Kaki cedera kehilangan tolakan dan tertinggal, sementara kaki sehat mengambil beban lebih besar.
- **Fall:** non-loop, jatuh ke samping atau ke depan setelah kehilangan keseimbangan. Pisahkan wind-up, kontak tubuh dengan tanah, dan recovery.
- **Recover:** non-loop, bangkit dari posisi jatuh kembali ke stance. Kaki sehat mengambil beban lebih dulu, lalu kaki cedera menyusul tanpa snap.
- **Death:** non-loop, pose mati yang stabil dan siap di-carve. Jangan memakai `Death` sebagai pengganti full ragdoll saat jatuh curam.

`Stagger` tetap dipakai sebagai reaksi `Hurt`. Buat clip `Hurt` terpisah hanya jika gameplay butuh reaksi yang berbeda dari stagger.

## Kondisi cedera

Jika tendon kaki belakang putus, limp harus satu sisi. Kaki yang cedera kehilangan tolakan dan tertinggal, sementara kaki sehat mengambil beban lebih besar. Bedakan limp ini dari `Stagger`.

## Kriteria review

- Empat kaki punya fase kontak yang terbaca dan tidak bergerak serempak seperti satu blok.
- Kaki tumpu tidak skating atau melayang pada lantai datar.
- `Walk`, `Run`, pounce, dan limp punya siluet yang berbeda saat dilihat kecil.
- Uji pada model StalkerHound sebenarnya, lalu cek blend `Idle`, `Walk`, `Run`, belok, dan tendon rusak.

## Referensi

- Generator: [build_monster_als_anims.py](../../assets/blender/Monsters/build_monster_als_anims.py)
- Daftar clip gameplay: [ANIMS_ASSET_LIST.md](../../ANIMS_ASSET_LIST.md)
