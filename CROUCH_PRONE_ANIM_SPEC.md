# R15 Crouch & Prone (Tiarap) Animation Specification

Spesifikasi resmi pembuatan animasi **Crouch (`Z`)** dan **Prone / Tiarap (`X`)** untuk `assets/blender/R15CombatRig/` agar 100% kompatibel dengan rig R15 Avatar Joint Upgrade (`AnimationConstraint`), sistem **ALS Locomotion**, dan pipeline Open Cloud (`WeaponAnimations.luau`).

---

## 1. Daftar Clip & Parameter Animasi (`60 FPS`)

| Clip Name | Durasi | Loop | Priority | Keterangan |
|---|---:|:---:|---|---|
| `ALS_Crouch_Idle` | `1.60s` | `true` | `Movement` | Jongkok rendah siaga (lutut kanan di depan, kiri menapak, napas halus). |
| `ALS_Crouch_Walk_F` | `0.80s` | `true` | `Movement` | Jalan jongkok ke depan (kaki bergantian, pinggul turun `-1.10` stud). |
| `ALS_Crouch_Walk_B` | `0.80s` | `true` | `Movement` | Jalan jongkok mundur. |
| `ALS_Crouch_Walk_L` | `0.76s` | `true` | `Movement` | Strafe jongkok ke kiri. |
| `ALS_Crouch_Walk_R` | `0.76s` | `true` | `Movement` | Strafe jongkok ke kanan. |
| `ALS_Prone_Idle` | `1.80s` | `true` | `Movement` | Tiarap datar di tanah (`LowerTorso` turun `-2.20` stud, badan miring ke depan `82°`). |
| `ALS_Prone_Crawl_F` | `1.00s` | `true` | `Movement` | Merayap tiarap ke depan (siku kiri + lutut kanan menarik bergantian). |
| `ALS_Prone_Crawl_B` | `1.00s` | `true` | `Movement` | Merayap tiarap mundur. |

---

## 2. Konvensi Axis R15CombatRig (`+X` Right, `+Y` Up, `+Z` Back)

Mengacu pada `assets/blender/R15CombatRig/build_r15_pilot_anims.py`:
- **Rotasi X (`rx`)**: Positif (`+`) = tekuk ke belakang / angkat paha ke belakang; Negatif (`-`) = bungkuk ke depan / angkat paha ke depan; **Lutut (`LowerLeg`)** tekuk ke belakang dengan nilai **Negatif (`-`)** atau Positif tergantung konvensi `rbx_angles` (cek visual di EEVEE contact sheet sebelum upload!).
- **Offset Posisi (`LowerTorso`)**:
  - `Crouch`: `LowerTorso` translation Y = **`-1.08`** stud.
  - `Prone (Tiarap)`: `LowerTorso` translation Y = **`-2.18`** stud, `rx = -82°` (rebah telungkup menghadap tanah).

---

## 3. Snippet Code Blender (`bpy`) Siap Pakai untuk `R15CombatRig`

Simpan sebagai `assets/blender/R15CombatRig/build_r15_crouch_prone.py` dan jalankan headless dengan Blender 5.2 (`blender --background --python build_r15_crouch_prone.py`), lalu inspeksi EEVEE preview sebelum upload dengan `tools/roblox-asset-uploader/batch_upload_anims.py`:

```python
import math
import os
import bpy
from mathutils import Matrix, Vector

FPS = 60

# Matches R15_BONES axis convention from build_r15_pilot_anims.py:
# +X = Right, +Y = Up (+Z world), +Z = Backward (-Y world)
def rbx_angles(rx_deg: float, ry_deg: float, rz_deg: float) -> Matrix:
    return (
        Matrix.Rotation(math.radians(rx_deg), 3, "X")
        @ Matrix.Rotation(math.radians(ry_deg), 3, "Y")
        @ Matrix.Rotation(math.radians(rz_deg), 3, "Z")
    )

def set_bone_pose(arm_obj, bone_name: str, frame: int, rx: float, ry: float, rz: float, loc=(0.0, 0.0, 0.0)):
    pb = arm_obj.pose.bones.get(bone_name)
    if pb is None:
        return
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = rbx_angles(rx, ry, rz).to_quaternion()
    pb.location = Vector(loc)
    pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
    if loc != (0.0, 0.0, 0.0):
        pb.keyframe_insert(data_path="location", frame=frame)

# ---------------------------------------------------------------------------
# Pose Presets: ALS_Crouch_Idle & ALS_Prone_Idle (Blender Keyframe Snippets)
# ---------------------------------------------------------------------------
CROUCH_IDLE_POSES = {
    "LowerTorso":     ((-14.0,  6.0, 0.0), (0.0, -1.08, 0.0)),
    "UpperTorso":     ((-18.0, -4.0, 0.0), (0.0,  0.00, 0.0)),
    "Head":           (( 22.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "RightUpperLeg":  (( 68.0, -6.0, 4.0), (0.0,  0.00, 0.0)),
    "RightLowerLeg":  ((-92.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "RightFoot":      (( 24.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "LeftUpperLeg":   (( 52.0,  8.0,-4.0), (0.0,  0.00, 0.0)),
    "LeftLowerLeg":   ((-78.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "LeftFoot":       (( 26.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "RightUpperArm":  (( 18.0,  0.0, 12.0), (0.0, 0.00, 0.0)),
    "RightLowerArm":  (( 32.0,  0.0,  0.0), (0.0, 0.00, 0.0)),
    "LeftUpperArm":   (( 14.0,  0.0,-12.0), (0.0, 0.00, 0.0)),
    "LeftLowerArm":   (( 28.0,  0.0,  0.0), (0.0, 0.00, 0.0)),
}

PRONE_IDLE_POSES = {
    "LowerTorso":     ((-82.0,  0.0, 0.0), (0.0, -2.18, 0.0)),
    "UpperTorso":     (( 16.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "Head":           (( 58.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "RightUpperLeg":  ((-10.0, -6.0, 6.0), (0.0,  0.00, 0.0)),
    "RightLowerLeg":  (( -8.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "RightFoot":      ((-45.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "LeftUpperLeg":   ((-10.0,  6.0,-6.0), (0.0,  0.00, 0.0)),
    "LeftLowerLeg":   (( -8.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "LeftFoot":       ((-45.0,  0.0, 0.0), (0.0,  0.00, 0.0)),
    "RightUpperArm":  (( 75.0, 18.0, 14.0), (0.0, 0.00, 0.0)),
    "RightLowerArm":  (( 55.0,  0.0,  0.0), (0.0, 0.00, 0.0)),
    "LeftUpperArm":   (( 75.0,-18.0,-14.0), (0.0, 0.00, 0.0)),
    "LeftLowerArm":   (( 55.0,  0.0,  0.0), (0.0, 0.00, 0.0)),
}

def bake_loop_clip(arm_obj, action_name: str, pose_dict: dict, total_frames: int, breath_deg: float = 2.2):
    action = bpy.data.actions.new(name=action_name)
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = action
    mid = total_frames // 2
    for frame, mult in ((1, 0.0), (mid, 1.0), (total_frames, 0.0)):
        for bone, (rot, loc) in pose_dict.items():
            rx, ry, rz = rot
            if bone == "UpperTorso":
                rx += breath_deg * mult
            set_bone_pose(arm_obj, bone, frame, rx, ry, rz, loc)
    return action
```

---

## 4. Hook Integrasi di Roblox (`WeaponAnimations.luau` & `ActiveRagdollController.luau`)

1. Setelah render preview & export `.rbxmx`, upload lewat:
   ```powershell
   python tools/roblox-asset-uploader/batch_upload_anims.py
   ```
2. Daftarkan ID hasil upload ke `src/shared/WeaponAnimations.luau` dengan key `ALS_Crouch_Idle`, `ALS_Crouch_Walk_F/B/L/R`, `ALS_Prone_Idle`, `ALS_Prone_Crawl_F/B`.
3. Di `ActiveRagdollController:_stepAlsLocomotionLayer`: cek `self.Character:GetAttribute("SurvivalProneToggled") == true` -> mainkan `ALS_Prone_*`, dan `isWalkToggled == true` -> mainkan `ALS_Crouch_*` (dengan `Enum.AnimationPriority.Movement`).
