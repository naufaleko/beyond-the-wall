"""
Blender 5.2 Headless Generator for Beyond the Wall Animation Batch 3B:
7 Core P1 Survival, Medical, Downed & Monster Hunting R15 Clips (Real-R15 RigAttachment 6-DOF IK + Auto-Grounded Crouch).

Clips produced (60fps .rbxmx + .fbx + batch3b_specs.json):
  1. Hunt_FocusScanPulse (0.55s, Looped=False, Action2, Head + LeftArm only; RightArm & Legs untouched)
  2. Hunt_PickUpDrop     (0.35s, Looped=False, Action2, Pelvis/Torso/Head + LeftArm only; RightArm & Legs untouched)
  3. Hunt_CarveMonster   (1.80s, Looped=True,  Action2, Full-Body grounded crouch + 2-stroke ScrapCleaver carve)
  4. Med_ApplyBandage    (1.60s, Looped=False, Action2, Upper-Body + Pelvis slow-walk; 2x spiral gauze wrap + cinch)
  5. Med_ApplySplint     (2.00s, Looped=False, Action2, Full-Body grounded crouch + shin brace & 2x strap cinch)
  6. Med_UseMedkit       (2.40s, Looped=False, Action2, Upper-Body + Pelvis slow-walk; open FieldMedkit + autoinjector)
  7. Downed_ReviveKneel  (1.80s, Looped=True,  Action2, Full-Body grounded medic kneel + suture pull & compression)
"""

import json
import math
import os
import shutil
import sys
import xml.etree.ElementTree as ET
import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_pilot_anims as pilot

PROPS_DIR = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "PropsAndWorld"))
CLEAVER_GLB = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "ScrapCleaverBlade", "ScrapCleaverBlade.glb"))
SMG_GLB = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "Firearms", "BlockSMG.glb"))
EXPORT_RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")
EXPORT_FBX_DIR = os.path.join(SCRIPT_DIR, "fbx")
FRAMES_TMP_DIR = os.path.join(SCRIPT_DIR, "_tmp_frames_b3b")

os.makedirs(EXPORT_RBXMX_DIR, exist_ok=True)
os.makedirs(EXPORT_FBX_DIR, exist_ok=True)
os.makedirs(FRAMES_TMP_DIR, exist_ok=True)

FPS = 60
PRIO_ACTION2 = 3

# Exact Roblox R15 Arm RigAttachment coordinates in part-local Roblox space (+X Right, +Y Up, +Z Back)
R_SH_A0 = Vector((0.834, 0.728, 0.0))
R_SH_A1 = Vector((-0.454, 0.522, 0.0))
L_SH_A0 = Vector((-0.834, 0.728, 0.0))
L_SH_A1 = Vector((0.454, 0.522, 0.0))

EL_A0 = Vector((0.0, -0.442, 0.0))
EL_A1 = Vector((0.0, 0.342, 0.0))
WR_A0 = Vector((0.0, -0.663, 0.0))
WR_A1 = Vector((0.0, 0.146, 0.0))
GRIP_POS = Vector((0.0, -0.175, 0.0))

# Exact Roblox R15 Leg RigAttachment coordinates for full-body floor-plant solver
R_HIP_A0 = Vector((0.50, -0.13, 0.0))
L_HIP_A0 = Vector((-0.50, -0.13, 0.0))
HIP_A1 = Vector((0.0, 0.40, 0.0))
KNEE_A0 = Vector((0.0, -0.67, 0.0))
KNEE_A1 = Vector((0.0, 0.40, 0.0))
ANKLE_A0 = Vector((0.0, -0.47, 0.0))
ANKLE_A1 = Vector((0.0, 0.13, 0.0))

FULL_BODY_WEIGHTS = {
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
}
UPPER_PELVIS_WEIGHTS = {
    "LowerTorso", "UpperTorso", "Head",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
}
SCAN_LEFT_WEIGHTS = {
    "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
}
PICKUP_LEFT_WEIGHTS = {
    "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
}


def clamp(x: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, x))


def clamp01(x: float) -> float:
    return max(0.0, min(1.0, x))


def ease_out_cubic(x: float) -> float:
    t = clamp01(x)
    return 1.0 - (1.0 - t) ** 3


def ease_out_quart(x: float) -> float:
    t = clamp01(x)
    return 1.0 - (1.0 - t) ** 4


def smoothstep(x: float) -> float:
    t = clamp01(x)
    return t * t * (3.0 - 2.0 * t)


def quintic(x: float) -> float:
    t = clamp01(x)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def mat_rx(deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 3, "X")


def mat_ry(deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 3, "Y")


def mat_rz(deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 3, "Z")


def rbx_angles(rx_deg: float, ry_deg: float, rz_deg: float) -> Matrix:
    return mat_rx(rx_deg) @ mat_ry(ry_deg) @ mat_rz(rz_deg)


def mat4_rt(rot3: Matrix, pos: Vector) -> Matrix:
    m = rot3.to_4x4()
    m.translation = pos
    return m


def mat4_trans(x: float, y: float, z: float) -> Matrix:
    return mat4_rt(Matrix.Identity(3), Vector((x, y, z)))


GRIP_ATT_M4 = mat4_rt(mat_rx(-90.0), GRIP_POS)
GRIP_ATT_INV_M4 = GRIP_ATT_M4.inverted()


def basis_from_cols(c0: Vector, c1: Vector, c2: Vector) -> Matrix:
    return Matrix(
        (
            (c0.x, c1.x, c2.x),
            (c0.y, c1.y, c2.y),
            (c0.z, c1.z, c2.z),
        )
    )


def solve_arm_6dof(
    side_sign: int,
    target_grip_in_torso: Matrix,
    pole_in_sh: Vector,
) -> tuple[Matrix, Matrix, Matrix, Matrix]:
    sh_a0 = R_SH_A0 if side_sign > 0 else L_SH_A0
    sh_a1 = R_SH_A1 if side_sign > 0 else L_SH_A1

    hand_desired = target_grip_in_torso @ GRIP_ATT_INV_M4
    wrist_target_in_torso = (hand_desired @ mat4_trans(WR_A1.x, WR_A1.y, WR_A1.z)).translation
    local_wrist = wrist_target_in_torso - sh_a0

    v1 = EL_A0 - sh_a1
    v2 = WR_A0 - EL_A1
    v1_sq = v1.dot(v1)
    v2_sq = v2.dot(v2)
    l2 = math.sqrt(v2_sq)

    max_reach = Vector((v1.x + v2.x, v1.y - l2, v1.z)).length - 0.012
    min_reach = Vector((v1.x + v2.x, v1.y + l2 * 0.86, v1.z)).length
    raw_dist = max(local_wrist.length, 1e-4)
    clamped_dist = clamp(raw_dist, min_reach, max_reach)

    coeff_a = 2.0 * (v1.y * v2.y + v1.z * v2.z)
    cos_val = clamp((clamped_dist * clamped_dist - v1_sq - v2_sq) / max(coeff_a, 1e-4), -0.96, 0.996)
    theta_rad = clamp(math.acos(cos_val), 0.08, 2.48)

    el_rot = Matrix.Rotation(theta_rad, 3, "X")
    w_arm = v1 + (el_rot @ v2)
    u_arm = w_arm.normalized()
    e_arm_raw = v1 - u_arm * v1.dot(u_arm)
    e_arm = e_arm_raw.normalized() if e_arm_raw.length > 1e-4 else Vector((float(side_sign), 0.0, 0.0))
    m_arm = basis_from_cols(e_arm, u_arm, e_arm.cross(u_arm).normalized())

    u_tgt = local_wrist / raw_dist
    pole_u = pole_in_sh.normalized()
    e_tgt_raw = pole_u - u_tgt * pole_u.dot(u_tgt)
    e_tgt = e_tgt_raw.normalized() if e_tgt_raw.length > 1e-4 else Vector((float(side_sign), 0.0, 0.0))
    m_tgt = basis_from_cols(e_tgt, u_tgt, e_tgt.cross(u_tgt).normalized())

    sh_rot = m_tgt @ m_arm.inverted()

    ua_m4 = mat4_trans(sh_a0.x, sh_a0.y, sh_a0.z) @ sh_rot.to_4x4() @ mat4_trans(-sh_a1.x, -sh_a1.y, -sh_a1.z)
    la_m4 = ua_m4 @ mat4_trans(EL_A0.x, EL_A0.y, EL_A0.z) @ el_rot.to_4x4() @ mat4_trans(-EL_A1.x, -EL_A1.y, -EL_A1.z)
    wr_socket_m4 = la_m4 @ mat4_trans(WR_A0.x, WR_A0.y, WR_A0.z)
    wr_rot = wr_socket_m4.to_3x3().inverted() @ hand_desired.to_3x3()

    hand_actual = wr_socket_m4 @ wr_rot.to_4x4() @ mat4_trans(-WR_A1.x, -WR_A1.y, -WR_A1.z)
    actual_grip = hand_actual @ GRIP_ATT_M4
    return sh_rot, el_rot, wr_rot, actual_grip


def compute_lowest_leg_world_y(
    root_rot: Matrix,
    root_x: float,
    root_y: float,
    root_z: float,
    l_hip: Matrix,
    l_knee: Matrix,
    l_ank: Matrix,
    r_hip: Matrix,
    r_knee: Matrix,
    r_ank: Matrix,
) -> float:
    hrp_m4 = mat4_trans(0.0, 3.00, 0.0)
    lt_m4 = hrp_m4 @ mat4_trans(0.0, -0.65, 0.0) @ mat4_rt(root_rot, Vector((root_x, root_y, root_z)))

    def leg_min_y(hip_a0: Vector, hip_r: Matrix, knee_r: Matrix, ank_r: Matrix) -> float:
        ul = lt_m4 @ mat4_trans(hip_a0.x, hip_a0.y, hip_a0.z) @ hip_r.to_4x4() @ mat4_trans(-HIP_A1.x, -HIP_A1.y, -HIP_A1.z)
        ll = ul @ mat4_trans(KNEE_A0.x, KNEE_A0.y, KNEE_A0.z) @ knee_r.to_4x4() @ mat4_trans(-KNEE_A1.x, -KNEE_A1.y, -KNEE_A1.z)
        ft = ll @ mat4_trans(ANKLE_A0.x, ANKLE_A0.y, ANKLE_A0.z) @ ank_r.to_4x4() @ mat4_trans(-ANKLE_A1.x, -ANKLE_A1.y, -ANKLE_A1.z)

        pts = [
            ll @ Vector((0.0, 0.40, -0.38)),   # Front of knee cap
            ll @ Vector((0.0, -0.45, -0.36)),  # Lower shin front
            ft @ Vector((0.0, -0.15, 0.42)),   # Heel sole
            ft @ Vector((0.0, -0.15, -0.62)),  # Toe sole
            ft @ Vector((0.0, 0.14, -0.62)),   # Top of toe (when tucked behind in kneel)
        ]
        return min(p.y for p in pts)

    return min(
        leg_min_y(L_HIP_A0, l_hip, l_knee, l_ank),
        leg_min_y(R_HIP_A0, r_hip, r_knee, r_ank),
    )


def eval_survival_state(st: dict) -> dict[str, tuple[Vector, Quaternion]]:
    out: dict[str, tuple[Vector, Quaternion]] = {}

    def put(name: str, rot3: Matrix, loc=(0.0, 0.0, 0.0)):
        out[name] = (Vector(loc), rot3.to_quaternion().normalized())

    put("HumanoidRootPart", Matrix.Identity(3))

    root_rot = rbx_angles(st.get("RootPitch", 0.0), st.get("RootYaw", 0.0), st.get("RootRoll", 0.0))
    rx_v = float(st.get("RootX", 0.0))
    ry_v = float(st.get("RootY", 0.0))
    rz_v = float(st.get("RootZ", 0.0))

    l_hip = rbx_angles(*st.get("LHip", (10.0, -5.0, -6.0)))
    l_knee = rbx_angles(st.get("LKnee", -16.0), 0.0, 0.0)
    l_ank = rbx_angles(*st.get("LAnkle", (8.0, 0.0, 4.0)))

    r_hip = rbx_angles(*st.get("RHip", (-8.0, 6.0, 6.0)))
    r_knee = rbx_angles(st.get("RKnee", -14.0), 0.0, 0.0)
    r_ank = rbx_angles(*st.get("RAnkle", (8.0, 0.0, -4.0)))

    if st.get("AutoGround", False):
        target_floor = float(st.get("TargetFloorY", 0.03))
        cur_min_y = compute_lowest_leg_world_y(root_rot, rx_v, ry_v, rz_v, l_hip, l_knee, l_ank, r_hip, r_knee, r_ank)
        ry_v += (target_floor - cur_min_y)

    put("LowerTorso", root_rot, (rx_v, ry_v, rz_v))
    put("UpperTorso", rbx_angles(st.get("WaistPitch", 0.0), st.get("WaistYaw", 0.0), st.get("WaistRoll", 0.0)))
    put("Head", rbx_angles(st.get("NeckPitch", 0.0), st.get("NeckYaw", 0.0), st.get("NeckRoll", 0.0)))

    r_tgt = mat4_rt(rbx_angles(*st["RightGripRot"]), Vector(st["RightGripPos"]))
    r_pole = Vector(st.get("RightPole", (0.58, -0.76, -0.14)))
    r_sh, r_el, r_wr, _ = solve_arm_6dof(1, r_tgt, r_pole)
    put("RightUpperArm", r_sh)
    put("RightLowerArm", r_el)
    put("RightHand", r_wr)

    l_tgt = mat4_rt(rbx_angles(*st["LeftGripRot"]), Vector(st["LeftGripPos"]))
    l_pole = Vector(st.get("LeftPole", (-0.58, -0.76, -0.14)))
    l_sh, l_el, l_wr, _ = solve_arm_6dof(-1, l_tgt, l_pole)
    put("LeftUpperArm", l_sh)
    put("LeftLowerArm", l_el)
    put("LeftHand", l_wr)

    put("LeftUpperLeg", l_hip)
    put("LeftLowerLeg", l_knee)
    put("LeftFoot", l_ank)
    put("RightUpperLeg", r_hip)
    put("RightLowerLeg", r_knee)
    put("RightFoot", r_ank)
    return out


BASE_READY = {
    "AutoGround": False,
    "TargetFloorY": 0.03,
    "RootX": 0.0, "RootY": -0.02, "RootZ": 0.0,
    "RootPitch": -2.0, "RootYaw": -6.0, "RootRoll": 0.0,
    "WaistPitch": -3.0, "WaistYaw": -8.0, "WaistRoll": 0.0,
    "NeckPitch": -2.0, "NeckYaw": 12.0, "NeckRoll": 0.0,
    "RightGripPos": (0.72, -0.46, -0.68),
    "RightGripRot": (-12.0, 12.0, -8.0),
    "RightPole": (0.62, -0.76, 0.14),
    "LeftGripPos": (-0.72, -0.48, -0.64),
    "LeftGripRot": (-12.0, -12.0, 8.0),
    "LeftPole": (-0.62, -0.76, 0.12),
    "LHip": (10.0, -5.0, -6.0), "LKnee": -16.0, "LAnkle": (8.0, 0.0, 4.0),
    "RHip": (-8.0, 6.0, 6.0), "RKnee": -14.0, "RAnkle": (8.0, 0.0, -4.0),
}


def st_over(base: dict, **kw) -> dict:
    d = dict(base)
    d.update(kw)
    return d


def interp_t3(a: tuple[float, float, float], b: tuple[float, float, float], u: float) -> tuple[float, float, float]:
    return (lerp(a[0], b[0], u), lerp(a[1], b[1], u), lerp(a[2], b[2], u))


def interp_survival_states(s0: dict, s1: dict, u: float) -> dict:
    out = {
        "AutoGround": s1.get("AutoGround", False),
        "TargetFloorY": lerp(float(s0.get("TargetFloorY", 0.03)), float(s1.get("TargetFloorY", 0.03)), u),
    }
    scalar_keys = [
        "RootX", "RootY", "RootZ", "RootPitch", "RootYaw", "RootRoll",
        "WaistPitch", "WaistYaw", "WaistRoll", "NeckPitch", "NeckYaw", "NeckRoll",
        "LKnee", "RKnee",
    ]
    for k in scalar_keys:
        out[k] = lerp(float(s0.get(k, 0.0)), float(s1.get(k, 0.0)), u)
    vec_keys = [
        "RightGripPos", "RightGripRot", "RightPole",
        "LeftGripPos", "LeftGripRot", "LeftPole",
        "LHip", "LAnkle", "RHip", "RAnkle",
    ]
    for vk in vec_keys:
        out[vk] = interp_t3(s0[vk], s1[vk], u)
    return out


def sample_stages(duration: float, stages: list[tuple[float, dict, str]], looped: bool = False):
    total_frames = int(round(duration * FPS))
    baked = []
    for f_idx in range(total_frames + 1):
        t = f_idx / float(FPS)
        if t <= stages[0][0]:
            st = stages[0][1]
        elif t >= stages[-1][0]:
            st = stages[-1][1]
        else:
            seg = 0
            for i in range(len(stages) - 1):
                if stages[i][0] <= t <= stages[i + 1][0]:
                    seg = i
                    break
            t0, s0, _ = stages[seg]
            t1, s1, mode = stages[seg + 1]
            raw = clamp01((t - t0) / max(t1 - t0, 1e-4))
            if mode == "snap_out":
                u = ease_out_quart(raw)
            elif mode == "settle":
                u = ease_out_cubic(raw)
            elif mode == "hold":
                u = smoothstep(raw)
            else:
                u = quintic(raw)
            st = interp_survival_states(s0, s1, u)
        baked.append((f_idx, eval_survival_state(st)))
    if looped:
        baked[-1] = (total_frames, baked[0][1])
    return baked


def build_batch3b_specs() -> list[dict]:
    specs: list[dict] = []

    def add_clip(
        key: str,
        duration: float,
        looped: bool,
        drives_lower: bool,
        weighted_bones: set[str],
        fade_in: float,
        fade_out: float,
        markers: list[tuple[float, str, str]],
        baked_bones: list[tuple[int, dict]],
    ):
        specs.append(
            {
                "key": key,
                "duration": duration,
                "looped": looped,
                "priority_token": PRIO_ACTION2,
                "priority_name": "Action2",
                "drives_lower": drives_lower,
                "weighted_bones": weighted_bones,
                "fade_in": fade_in,
                "fade_out": fade_out,
                "has_recovery_tail": False,
                "markers": markers,
                "baked_bones": baked_bones,
            }
        )

    # 1. Hunt_FocusScanPulse (0.55s, Head + LeftArm only; RightArm holds SMG/Sword untouched!)
    smg_preview_r = st_over(
        BASE_READY,
        RightGripPos=(0.36, 0.14, -0.92),
        RightGripRot=(-4.0, 26.0, -2.0),
        RightPole=(0.58, -0.76, 0.22),
    )
    scan_start = st_over(
        smg_preview_r,
        NeckPitch=-2.0, NeckYaw=4.0, NeckRoll=0.0,
        LeftGripPos=(-0.62, -0.18, -0.96),
        LeftGripRot=(0.0, -10.0, 8.0),
        LeftPole=(-0.44, -0.86, -0.18),
    )
    scan_tap = st_over(
        scan_start,
        NeckPitch=-5.0, NeckYaw=8.0, NeckRoll=-4.0,
        LeftGripPos=(-0.58, 1.16, -0.44),
        LeftGripRot=(38.0, 26.0, -52.0),
        LeftPole=(-0.86, -0.34, -0.36),
    )
    scan_press = st_over(
        scan_tap,
        NeckPitch=-3.0, NeckYaw=10.0, NeckRoll=-2.0,
        LeftGripPos=(-0.55, 1.18, -0.42),
        LeftGripRot=(42.0, 30.0, -56.0),
    )
    add_clip(
        "Hunt_FocusScanPulse", 0.55, False, False, SCAN_LEFT_WEIGHTS,
        0.04, 0.10, [(0.15, "ScanPulse", "Focus")],
        sample_stages(
            0.55,
            [
                (0.00, scan_start, "snap_out"),
                (0.15, scan_tap, "snap_out"),
                (0.30, scan_press, "hold"),
                (0.55, scan_start, "settle"),
            ],
        ),
    )

    # 2. Hunt_PickUpDrop (0.35s, Pelvis/Torso/Head + LeftArm scoop; RightArm & Legs untouched!)
    pick_start = st_over(
        smg_preview_r,
        RootY=-0.02, RootPitch=-2.0, WaistPitch=-3.0, WaistYaw=-8.0, NeckPitch=-2.0,
        LeftGripPos=(-0.64, -0.32, -0.82), LeftGripRot=(-10.0, -10.0, 8.0),
    )
    pick_scoop = st_over(
        pick_start,
        RootY=-0.04, RootPitch=-10.0,
        WaistPitch=-34.0, WaistYaw=18.0, WaistRoll=-6.0,
        NeckPitch=14.0, NeckYaw=-12.0,
        LeftGripPos=(-0.28, -1.24, -1.04),
        LeftGripRot=(-68.0, 14.0, 22.0),
        LeftPole=(-0.68, -0.68, 0.16),
    )
    pick_tuck = st_over(
        pick_start,
        RootY=-0.03, RootPitch=-5.0,
        WaistPitch=-14.0, WaistYaw=6.0,
        NeckPitch=4.0, NeckYaw=-4.0,
        LeftGripPos=(-0.74, -0.48, -0.44),
        LeftGripRot=(-22.0, 18.0, 14.0),
    )
    add_clip(
        "Hunt_PickUpDrop", 0.35, False, False, PICKUP_LEFT_WEIGHTS,
        0.03, 0.09, [(0.14, "GrabDrop", "Loot")],
        sample_stages(
            0.35,
            [
                (0.00, pick_start, "snap_out"),
                (0.14, pick_scoop, "snap_out"),
                (0.23, pick_tuck, "snap_out"),
                (0.35, pick_start, "settle"),
            ],
        ),
    )

    # 3. Hunt_CarveMonster (1.80s Looped, Full-Body grounded crouch + 2-stroke ScrapCleaver harvest)
    carve_crouch = st_over(
        BASE_READY,
        AutoGround=True, TargetFloorY=0.03,
        RootZ=-0.08, RootPitch=-16.0, RootYaw=-6.0,
        WaistPitch=-30.0, WaistYaw=-8.0, WaistRoll=-2.0,
        NeckPitch=-16.0, NeckYaw=8.0,
        LHip=(72.0, -8.0, -10.0), LKnee=-98.0, LAnkle=(26.0, 0.0, 4.0),
        RHip=(-8.0, 8.0, 10.0), RKnee=-98.0, RAnkle=(36.0, 0.0, -4.0),
        LeftGripPos=(-0.34, -0.58, -1.12),
        LeftGripRot=(-52.0, -14.0, 24.0),
        LeftPole=(-0.68, -0.68, -0.18),
        RightGripPos=(0.06, -0.52, -1.14),
        RightGripRot=(-96.0, 24.0, -14.0),
        RightPole=(0.74, -0.58, 0.12),
    )
    carve_pull_1 = st_over(
        carve_crouch,
        WaistPitch=-24.0, WaistYaw=-22.0, WaistRoll=4.0,
        NeckPitch=-14.0, NeckYaw=18.0,
        RightGripPos=(0.56, -0.30, -0.78),
        RightGripRot=(-82.0, -14.0, -24.0),
        RightPole=(0.82, -0.44, 0.34),
    )
    carve_replant = st_over(
        carve_crouch,
        WaistPitch=-32.0, WaistYaw=6.0,
        NeckPitch=-18.0, NeckYaw=-4.0,
        LeftGripPos=(-0.38, -0.60, -1.14),
        RightGripPos=(-0.06, -0.48, -1.20),
        RightGripRot=(-102.0, 32.0, -10.0),
    )
    carve_pull_2 = st_over(
        carve_crouch,
        WaistPitch=-20.0, WaistYaw=-24.0, WaistRoll=6.0,
        NeckPitch=-12.0, NeckYaw=20.0,
        LeftGripPos=(-0.30, -0.52, -1.08),
        RightGripPos=(0.62, -0.20, -0.74),
        RightGripRot=(-76.0, -20.0, -28.0),
        RightPole=(0.84, -0.40, 0.36),
    )
    add_clip(
        "Hunt_CarveMonster", 1.80, True, True, FULL_BODY_WEIGHTS,
        0.10, 0.14,
        [(0.38, "CarveCut1", "Monster"), (1.18, "CarveCut2", "Monster")],
        sample_stages(
            1.80,
            [
                (0.00, carve_crouch, "snap_out"),
                (0.38, carve_pull_1, "snap_out"),
                (0.76, carve_replant, "smooth"),
                (1.18, carve_pull_2, "snap_out"),
                (1.80, carve_crouch, "settle"),
            ],
            looped=True,
        ),
    )

    # 4. Med_ApplyBandage (1.60s, Upper-Body + Pelvis slow-walk: 2x spiral gauze wrap around raised LeftLowerArm)
    band_base = st_over(
        BASE_READY,
        RootY=-0.02, RootPitch=-2.0, RootYaw=-4.0,
        WaistPitch=-10.0, WaistYaw=-4.0,
        NeckPitch=-18.0, NeckYaw=4.0,
        LeftGripPos=(0.20, 0.14, -0.88),
        LeftGripRot=(8.0, -68.0, 78.0),
        LeftPole=(-0.74, -0.62, -0.18),
        RightGripPos=(0.36, -0.18, -0.78),
        RightGripRot=(-18.0, 22.0, -18.0),
        RightPole=(0.72, -0.64, -0.12),
    )
    band_over_1 = st_over(
        band_base,
        WaistPitch=-12.0, NeckPitch=-20.0,
        RightGripPos=(-0.10, 0.42, -0.92),
        RightGripRot=(-42.0, 34.0, -64.0),
        RightPole=(0.68, -0.54, -0.26),
    )
    band_front_1 = st_over(
        band_base,
        RightGripPos=(-0.16, 0.14, -1.14),
        RightGripRot=(-10.0, 42.0, -78.0),
    )
    band_under_1 = st_over(
        band_base,
        WaistPitch=-14.0,
        RightGripPos=(-0.08, -0.14, -0.84),
        RightGripRot=(32.0, 28.0, -48.0),
    )
    band_over_2 = st_over(
        band_base,
        WaistPitch=-11.0,
        RightGripPos=(-0.02, 0.40, -0.94),
        RightGripRot=(-38.0, 30.0, -62.0),
    )
    band_cinch = st_over(
        band_base,
        WaistPitch=-6.0, WaistYaw=-10.0, NeckPitch=-14.0,
        LeftGripPos=(0.04, 0.18, -0.86),
        RightGripPos=(0.48, 0.24, -0.84),
        RightGripRot=(-12.0, -14.0, -34.0),
        RightPole=(0.78, -0.56, 0.12),
    )
    add_clip(
        "Med_ApplyBandage", 1.60, False, False, UPPER_PELVIS_WEIGHTS,
        0.08, 0.14,
        [(0.48, "Wrap1", "Bandage"), (1.02, "Wrap2", "Bandage"), (1.32, "CinchTie", "Bandage")],
        sample_stages(
            1.60,
            [
                (0.00, BASE_READY, "snap_out"),
                (0.18, band_over_1, "snap_out"),
                (0.36, band_front_1, "smooth"),
                (0.54, band_under_1, "smooth"),
                (0.80, band_over_2, "smooth"),
                (1.04, band_front_1, "smooth"),
                (1.32, band_cinch, "snap_out"),
                (1.60, BASE_READY, "settle"),
            ],
        ),
    )

    # 5. Med_ApplySplint (2.00s, Full-Body grounded crouch strapping orthopedic splint onto right shin)
    splint_stand = st_over(BASE_READY, AutoGround=True, TargetFloorY=0.03)
    splint_crouch = st_over(
        splint_stand,
        RootZ=-0.06, RootPitch=-16.0, RootYaw=6.0,
        WaistPitch=-34.0, WaistYaw=10.0, WaistRoll=4.0,
        NeckPitch=-22.0, NeckYaw=-8.0,
        LHip=(68.0, -10.0, -10.0), LKnee=-102.0, LAnkle=(28.0, 0.0, 4.0),
        RHip=(52.0, 8.0, 8.0), RKnee=-64.0, RAnkle=(14.0, 0.0, -4.0),
        LeftGripPos=(0.14, -0.52, -1.02),
        LeftGripRot=(-48.0, -24.0, 18.0),
        LeftPole=(-0.64, -0.70, -0.22),
        RightGripPos=(0.40, -0.74, -0.96),
        RightGripRot=(-54.0, 18.0, -16.0),
        RightPole=(0.72, -0.64, 0.14),
    )
    splint_strap_top = st_over(
        splint_crouch,
        WaistPitch=-30.0, WaistYaw=-4.0,
        LeftGripPos=(0.16, -0.50, -1.00),
        RightGripPos=(0.56, -0.52, -0.84),
        RightGripRot=(-32.0, -12.0, -28.0),
    )
    splint_place_low = st_over(
        splint_crouch,
        WaistPitch=-38.0,
        LeftGripPos=(0.16, -0.72, -1.00),
        RightGripPos=(0.38, -0.84, -0.98),
    )
    splint_strap_low = st_over(
        splint_place_low,
        WaistPitch=-32.0, WaistYaw=-6.0,
        RightGripPos=(0.54, -0.76, -0.86),
        RightGripRot=(-36.0, -14.0, -26.0),
    )
    add_clip(
        "Med_ApplySplint", 2.00, False, True, FULL_BODY_WEIGHTS,
        0.08, 0.16,
        [(0.58, "PlaceSplint", "Splint"), (1.02, "StrapTop", "Splint"), (1.48, "StrapLow", "Splint")],
        sample_stages(
            2.00,
            [
                (0.00, splint_stand, "snap_out"),
                (0.32, splint_crouch, "snap_out"),
                (0.58, splint_crouch, "hold"),
                (1.02, splint_strap_top, "snap_out"),
                (1.24, splint_place_low, "smooth"),
                (1.48, splint_strap_low, "snap_out"),
                (1.66, splint_crouch, "smooth"),
                (2.00, splint_stand, "settle"),
            ],
        ),
    )

    # 6. Med_UseMedkit (2.40s, Upper-Body + Pelvis slow-walk: LeftHand holds FieldMedkit case, RightHand injects)
    mk_case = st_over(
        BASE_READY,
        RootY=-0.02, RootPitch=-2.0,
        WaistPitch=-8.0, WaistYaw=-6.0,
        NeckPitch=-16.0, NeckYaw=8.0,
        LeftGripPos=(-0.22, 0.06, -0.96),
        LeftGripRot=(-82.0, 0.0, 8.0),
        LeftPole=(-0.58, -0.78, -0.18),
        RightGripPos=(-0.12, 0.24, -1.04),
        RightGripRot=(-36.0, 28.0, -24.0),
        RightPole=(0.68, -0.68, -0.14),
    )
    mk_draw = st_over(
        mk_case,
        WaistPitch=-5.0, NeckPitch=-12.0, NeckYaw=-6.0,
        RightGripPos=(0.24, 0.62, -0.86),
        RightGripRot=(14.0, 22.0, -48.0),
        RightPole=(0.76, -0.52, -0.10),
    )
    mk_inject = st_over(
        mk_case,
        WaistPitch=3.5, WaistRoll=-2.0,
        NeckPitch=-8.0, NeckYaw=4.0,
        LeftGripPos=(-0.26, 0.02, -0.92),
        RightGripPos=(-0.02, 0.56, -0.68),
        RightGripRot=(24.0, 48.0, -68.0),
        RightPole=(0.74, -0.48, -0.16),
    )
    mk_hold = st_over(
        mk_inject,
        WaistPitch=1.5,
        RightGripPos=(-0.02, 0.55, -0.66),
    )
    mk_close = st_over(
        mk_case,
        WaistPitch=-8.0, NeckPitch=-14.0,
        RightGripPos=(-0.16, 0.20, -0.98),
        RightGripRot=(-42.0, 24.0, -18.0),
    )
    add_clip(
        "Med_UseMedkit", 2.40, False, False, UPPER_PELVIS_WEIGHTS,
        0.08, 0.14,
        [(0.34, "OpenLatch", "Medkit"), (0.82, "DrawInjector", "Medkit"), (1.28, "Inject", "Medkit"), (2.04, "CloseCase", "Medkit")],
        sample_stages(
            2.40,
            [
                (0.00, BASE_READY, "snap_out"),
                (0.34, mk_case, "snap_out"),
                (0.82, mk_draw, "smooth"),
                (1.28, mk_inject, "snap_out"),
                (1.68, mk_hold, "hold"),
                (2.04, mk_close, "snap_out"),
                (2.40, BASE_READY, "settle"),
            ],
        ),
    )

    # 7. Downed_ReviveKneel (1.80s Looped, Full-Body deep triage kneel + suture pull & chest stabilization)
    rev_base = st_over(
        BASE_READY,
        AutoGround=True, TargetFloorY=0.03,
        RootZ=-0.10, RootPitch=-18.0, RootYaw=4.0,
        WaistPitch=-32.0, WaistYaw=-4.0,
        NeckPitch=-22.0, NeckYaw=4.0,
        LHip=(78.0, -8.0, -12.0), LKnee=-108.0, LAnkle=(24.0, 0.0, 4.0),
        RHip=(-14.0, 8.0, 10.0), RKnee=-104.0, RAnkle=(38.0, 0.0, -4.0),
        LeftGripPos=(-0.18, -0.58, -1.14),
        LeftGripRot=(-58.0, -14.0, 18.0),
        LeftPole=(-0.64, -0.68, -0.18),
        RightGripPos=(0.18, -0.56, -1.14),
        RightGripRot=(-54.0, 16.0, -18.0),
        RightPole=(0.66, -0.68, -0.14),
    )
    rev_stitch_1 = st_over(
        rev_base,
        WaistPitch=-26.0, WaistYaw=-14.0,
        NeckPitch=-18.0, NeckYaw=10.0,
        RightGripPos=(0.46, -0.24, -0.90),
        RightGripRot=(-22.0, -8.0, -42.0),
        RightPole=(0.78, -0.50, 0.20),
    )
    rev_compress = st_over(
        rev_base,
        WaistPitch=-38.0, WaistYaw=0.0,
        NeckPitch=-24.0,
        LeftGripPos=(-0.12, -0.64, -1.18),
        RightGripPos=(0.14, -0.64, -1.18),
        RightGripRot=(-62.0, 12.0, -14.0),
    )
    rev_stitch_2 = st_over(
        rev_base,
        WaistPitch=-28.0, WaistYaw=-10.0,
        LeftGripPos=(-0.22, -0.54, -1.10),
        RightGripPos=(0.38, -0.36, -0.96),
        RightGripRot=(-30.0, -4.0, -36.0),
    )
    add_clip(
        "Downed_ReviveKneel", 1.80, True, True, FULL_BODY_WEIGHTS,
        0.10, 0.14,
        [(0.45, "StitchPull", "Revive"), (0.90, "Compress", "Revive")],
        sample_stages(
            1.80,
            [
                (0.00, rev_base, "snap_out"),
                (0.45, rev_stitch_1, "snap_out"),
                (0.90, rev_compress, "snap_out"),
                (1.35, rev_stitch_2, "smooth"),
                (1.80, rev_base, "settle"),
            ],
            looped=True,
        ),
    )

    return specs


REAL_R15_BONES = [
    ("HumanoidRootPart", None, (0.0, 0.0, 3.00)),
    ("LowerTorso", "HumanoidRootPart", (0.0, 0.0, 2.35)),
    ("UpperTorso", "LowerTorso", (0.0, 0.0, 2.61)),
    ("Head", "UpperTorso", (0.0, 0.0, 4.678)),
    ("RightUpperArm", "UpperTorso", (0.834, 0.0, 4.372)),
    ("RightLowerArm", "RightUpperArm", (1.288, 0.0, 3.408)),
    ("RightHand", "RightLowerArm", (1.288, 0.0, 2.403)),
    ("LeftUpperArm", "UpperTorso", (-0.834, 0.0, 4.372)),
    ("LeftLowerArm", "LeftUpperArm", (-1.288, 0.0, 3.408)),
    ("LeftHand", "LeftLowerArm", (-1.288, 0.0, 2.403)),
    ("RightUpperLeg", "LowerTorso", (0.50, 0.0, 2.22)),
    ("RightLowerLeg", "RightUpperLeg", (0.50, 0.0, 1.15)),
    ("RightFoot", "RightLowerLeg", (0.50, 0.0, 0.28)),
    ("LeftUpperLeg", "LowerTorso", (-0.50, 0.0, 2.22)),
    ("LeftLowerLeg", "LeftUpperLeg", (-0.50, 0.0, 1.15)),
    ("LeftFoot", "LeftLowerLeg", (-0.50, 0.0, 0.28)),
]

BONE_CHILDREN: dict[str, list[str]] = {n: [] for n, _, _ in REAL_R15_BONES}
for _n, _p, _ in REAL_R15_BONES:
    if _p is not None:
        BONE_CHILDREN[_p].append(_n)


def import_prop_glb(glb_path: str, prop_name: str, rig_col, scale_f: float) -> bpy.types.Object | None:
    if not os.path.isfile(glb_path):
        return None
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    imported = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in imported if o.type == "MESH"]
    if not meshes:
        return None
    obj = meshes[0]
    obj.name = prop_name
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    rig_col.objects.link(obj)
    obj.parent = None
    for o in imported:
        if o != obj:
            bpy.data.objects.remove(o, do_unlink=True)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for v in bm.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(obj.data)
    bm.free()

    obj.scale = Vector((scale_f, scale_f, scale_f))
    return obj


def build_real_r15_survival_rig():
    rig_col = bpy.data.collections.new("R15Batch3BRig")
    bpy.context.scene.collection.children.link(rig_col)

    arm_data = bpy.data.armatures.new("R15Rig")
    rig_obj = bpy.data.objects.new("R15Rig", arm_data)
    rig_col.objects.link(rig_obj)
    bpy.context.view_layer.objects.active = rig_obj
    rig_obj.select_set(True)

    bpy.ops.object.mode_set(mode="EDIT")
    edit_map = {}
    for name, parent_name, pivot in REAL_R15_BONES:
        eb = arm_data.edit_bones.new(name)
        eb.head = Vector(pivot)
        eb.tail = Vector((pivot[0], pivot[1], pivot[2] + 0.30))
        eb.roll = 0.0
        eb.use_connect = False
        if parent_name is not None:
            eb.parent = edit_map[parent_name]
        edit_map[name] = eb

    bpy.ops.object.mode_set(mode="POSE")
    for pb in rig_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
    bpy.ops.object.mode_set(mode="OBJECT")

    mat_armor = pilot.make_mat("M_Armor", (0.20, 0.24, 0.30, 1.0), 0.45, 0.20)
    mat_accent = pilot.make_mat("M_Accent", (0.68, 0.38, 0.16, 1.0), 0.42, 0.15)
    mat_limb = pilot.make_mat("M_Limb", (0.34, 0.37, 0.42, 1.0), 0.55, 0.10)
    mat_head = pilot.make_mat("M_Head", (0.76, 0.72, 0.66, 1.0), 0.48, 0.05)
    mat_visor = pilot.make_mat("M_Visor", (0.22, 0.78, 0.96, 1.0), 0.22, 0.35)
    mat_boot = pilot.make_mat("M_Boot", (0.12, 0.12, 0.14, 1.0), 0.62, 0.12)

    limb_specs = [
        ("LowerTorso", (1.66, 0.94, 0.52), (0.0, 0.0, 2.35), mat_boot),
        ("UpperTorso", (1.67, 0.99, 2.06), (0.0, 0.0, 3.644), mat_armor),
        ("Head", (1.10, 1.10, 1.14), (0.0, 0.0, 5.05), mat_head),
        ("RightUpperArm", (0.86, 0.88, 1.48), (1.288, 0.0, 3.850), mat_accent),
        ("RightLowerArm", (0.82, 0.84, 1.32), (1.288, 0.0, 3.066), mat_limb),
        ("RightHand", (0.85, 0.96, 0.35), (1.288, 0.0, 2.257), mat_boot),
        ("LeftUpperArm", (0.86, 0.88, 1.48), (-1.288, 0.0, 3.850), mat_limb),
        ("LeftLowerArm", (0.82, 0.84, 1.32), (-1.288, 0.0, 3.066), mat_limb),
        ("LeftHand", (0.85, 0.96, 0.35), (-1.288, 0.0, 2.257), mat_boot),
        ("RightUpperLeg", (0.84, 0.88, 1.08), (0.50, 0.0, 1.68), mat_armor),
        ("RightLowerLeg", (0.74, 0.78, 0.92), (0.50, 0.0, 0.72), mat_limb),
        ("RightFoot", (0.80, 1.14, 0.30), (0.50, 0.10, 0.15), mat_boot),
        ("LeftUpperLeg", (0.84, 0.88, 1.08), (-0.50, 0.0, 1.68), mat_armor),
        ("LeftLowerLeg", (0.74, 0.78, 0.92), (-0.50, 0.0, 0.72), mat_limb),
        ("LeftFoot", (0.80, 1.14, 0.30), (-0.50, 0.10, 0.15), mat_boot),
    ]
    for bone_name, dims, center, mat in limb_specs:
        m = pilot.add_box_mesh(f"Mesh_{bone_name}", dims, center, mat, rig_col)
        pilot.attach_to_bone_world_exact(m, rig_obj, bone_name)

    visor = pilot.add_box_mesh("Mesh_HeadVisor", (0.90, 0.24, 0.28), (0.0, 0.52, 5.12), mat_visor, rig_col)
    pilot.attach_to_bone_world_exact(visor, rig_obj, "Head")

    props: dict[str, bpy.types.Object] = {}

    # Mount SMG on RightHand for FocusScan & PickUpDrop previews
    smg_obj = import_prop_glb(SMG_GLB, "Prop_SMG", rig_col, 1.0)
    if smg_obj:
        smg_obj.location = Vector((1.288, 0.22, 2.262))
        smg_obj.rotation_euler = Euler((math.radians(-90.0), 0.0, 0.0), "XYZ")
        pilot.attach_to_bone_world_exact(smg_obj, rig_obj, "RightHand")
        props["SMG"] = smg_obj

    # Mount ScrapCleaverBlade on RightHand for CarveMonster preview
    cleaver_obj = import_prop_glb(CLEAVER_GLB, "Prop_Cleaver", rig_col, 1.0)
    if cleaver_obj:
        cleaver_obj.location = Vector((1.288, 0.0, 2.082))
        cleaver_obj.rotation_euler = Euler((math.radians(-90.0), 0.0, 0.0), "XYZ")
        pilot.attach_to_bone_world_exact(cleaver_obj, rig_obj, "RightHand")
        props["Cleaver"] = cleaver_obj

    # Mount Bandage & Splint on RightHand
    band_obj = import_prop_glb(os.path.join(PROPS_DIR, "Bandage.glb"), "Prop_Bandage", rig_col, 0.70)
    if band_obj:
        band_obj.location = Vector((1.288, 0.14, 2.02))
        band_obj.rotation_euler = Euler((math.radians(-90.0), 0.0, 0.0), "XYZ")
        pilot.attach_to_bone_world_exact(band_obj, rig_obj, "RightHand")
        props["Bandage"] = band_obj

    splint_obj = import_prop_glb(os.path.join(PROPS_DIR, "Splint.glb"), "Prop_Splint", rig_col, 0.75)
    if splint_obj:
        splint_obj.location = Vector((1.288, 0.18, 2.02))
        splint_obj.rotation_euler = Euler((math.radians(-90.0), 0.0, 0.0), "XYZ")
        pilot.attach_to_bone_world_exact(splint_obj, rig_obj, "RightHand")
        props["Splint"] = splint_obj

    # Mount FieldMedkit flat on LeftHand palm
    medkit_obj = import_prop_glb(os.path.join(PROPS_DIR, "FieldMedkit.glb"), "Prop_Medkit", rig_col, 0.72)
    if medkit_obj:
        medkit_obj.location = Vector((-1.12, 0.10, 2.06))
        medkit_obj.rotation_euler = Euler((0.0, math.radians(-90.0), 0.0), "XYZ")
        pilot.attach_to_bone_world_exact(medkit_obj, rig_obj, "LeftHand")
        props["Medkit"] = medkit_obj

    return rig_obj, props


def build_baked_action(rig_obj, action_name: str, baked_bones: list[tuple[int, dict]]):
    act = bpy.data.actions.new(action_name)
    act.use_fake_user = True
    if not rig_obj.animation_data:
        rig_obj.animation_data_create()
    rig_obj.animation_data.action = act

    bpy.context.view_layer.objects.active = rig_obj
    bpy.ops.object.mode_set(mode="POSE")

    for pb in rig_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)

    prev_quats: dict[str, Quaternion] = {}
    for frame, bone_xforms in baked_bones:
        for bone_name, (loc_vec, quat) in bone_xforms.items():
            pb = rig_obj.pose.bones[bone_name]
            if bone_name in prev_quats and prev_quats[bone_name].dot(quat) < 0.0:
                quat = -quat
            prev_quats[bone_name] = quat.copy()
            pb.location = loc_vec
            pb.rotation_quaternion = quat
            pb.keyframe_insert(data_path="location", frame=frame)
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)

    if len(act.layers) > 0 and len(act.slots) > 0:
        strip = act.layers[0].strips[0]
        bag = strip.channelbag(act.slots[0])
        for fc in bag.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "LINEAR"
            fc.update()

    bpy.ops.object.mode_set(mode="OBJECT")
    return act


def has_weighted_descendant(bone_name: str, weighted_set: set[str]) -> bool:
    if bone_name in weighted_set:
        return True
    return any(has_weighted_descendant(c, weighted_set) for c in BONE_CHILDREN[bone_name])


def build_selective_pose_xml(parent_elem: ET.Element, bone_name: str, rig_obj, weighted_set: set[str], ref_counter: list[int]):
    if not has_weighted_descendant(bone_name, weighted_set) and bone_name != "HumanoidRootPart":
        return

    ref_counter[0] += 1
    pose_item = ET.SubElement(parent_elem, "Item", {"class": "Pose", "referent": f"RBX{ref_counter[0]}"})
    props = ET.SubElement(pose_item, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = bone_name

    include_weight = bone_name in weighted_set
    pb = rig_obj.pose.bones[bone_name]
    mat = pb.matrix_basis if include_weight else Matrix.Identity(4)

    cf = ET.SubElement(props, "CoordinateFrame", {"name": "CFrame"})
    ET.SubElement(cf, "X").text = f"{mat[0][3]:.6f}"
    ET.SubElement(cf, "Y").text = f"{mat[1][3]:.6f}"
    ET.SubElement(cf, "Z").text = f"{mat[2][3]:.6f}"
    ET.SubElement(cf, "R00").text = f"{mat[0][0]:.6f}"
    ET.SubElement(cf, "R01").text = f"{mat[0][1]:.6f}"
    ET.SubElement(cf, "R02").text = f"{mat[0][2]:.6f}"
    ET.SubElement(cf, "R10").text = f"{mat[1][0]:.6f}"
    ET.SubElement(cf, "R11").text = f"{mat[1][1]:.6f}"
    ET.SubElement(cf, "R12").text = f"{mat[1][2]:.6f}"
    ET.SubElement(cf, "R20").text = f"{mat[2][0]:.6f}"
    ET.SubElement(cf, "R21").text = f"{mat[2][1]:.6f}"
    ET.SubElement(cf, "R22").text = f"{mat[2][2]:.6f}"

    ET.SubElement(props, "token", {"name": "EasingDirection"}).text = "0"
    ET.SubElement(props, "token", {"name": "EasingStyle"}).text = "0"
    ET.SubElement(props, "float", {"name": "Weight"}).text = "1" if include_weight else "0"
    ET.SubElement(props, "BinaryString", {"name": "Tags"}).text = ""

    for child_name in BONE_CHILDREN[bone_name]:
        build_selective_pose_xml(pose_item, child_name, rig_obj, weighted_set, ref_counter)


def export_rbxmx_selective(rig_obj, action, spec: dict, clip_name: str, out_path: str):
    scene = bpy.context.scene
    rig_obj.animation_data.action = action
    if len(action.slots) > 0:
        rig_obj.animation_data.action_slot = action.slots[0]

    duration_sec = spec["duration"]
    total_frames = int(round(duration_sec * FPS))
    marker_by_frame: dict[int, list[tuple[str, str]]] = {}
    for m_time, m_name, m_val in spec["markers"]:
        mf = max(0, min(total_frames, int(round(m_time * FPS))))
        marker_by_frame.setdefault(mf, []).append((m_name, m_val))

    root = ET.Element(
        "roblox",
        {
            "xmlns:xmime": "http://www.w3.org/2005/05/xmlmime",
            "xmlns:xsi": "http://www.w3.org/2001/XMLSchema-instance",
            "xsi:noNamespaceSchemaLocation": "http://www.roblox.com/roblox.xsd",
            "version": "4",
        },
    )
    ET.SubElement(root, "External").text = "null"
    ET.SubElement(root, "External").text = "nil"

    ref_counter = [0]
    ks = ET.SubElement(root, "Item", {"class": "KeyframeSequence", "referent": "RBX0"})
    ks_props = ET.SubElement(ks, "Properties")
    ET.SubElement(ks_props, "bool", {"name": "Loop"}).text = "true" if spec["looped"] else "false"
    ET.SubElement(ks_props, "string", {"name": "Name"}).text = clip_name
    ET.SubElement(ks_props, "token", {"name": "Priority"}).text = str(spec["priority_token"])
    ET.SubElement(ks_props, "BinaryString", {"name": "Tags"}).text = ""

    weighted_set = spec["weighted_bones"]
    for f_idx in range(0, total_frames + 1):
        scene.frame_set(f_idx)
        bpy.context.view_layer.update()
        t_sec = f_idx / float(FPS)

        ref_counter[0] += 1
        kf = ET.SubElement(ks, "Item", {"class": "Keyframe", "referent": f"RBX{ref_counter[0]}"})
        kf_props = ET.SubElement(kf, "Properties")
        ET.SubElement(kf_props, "string", {"name": "Name"}).text = f"KF_{f_idx}"
        ET.SubElement(kf_props, "float", {"name": "Time"}).text = f"{t_sec:.6f}"
        ET.SubElement(kf_props, "BinaryString", {"name": "Tags"}).text = ""

        for m_name, m_val in marker_by_frame.get(f_idx, []):
            ref_counter[0] += 1
            km = ET.SubElement(kf, "Item", {"class": "KeyframeMarker", "referent": f"RBX{ref_counter[0]}"})
            km_props = ET.SubElement(km, "Properties")
            ET.SubElement(km_props, "string", {"name": "Name"}).text = m_name
            ET.SubElement(km_props, "string", {"name": "Value"}).text = m_val
            ET.SubElement(km_props, "BinaryString", {"name": "Tags"}).text = ""

        build_selective_pose_xml(kf, "HumanoidRootPart", rig_obj, weighted_set, ref_counter)

    ET.indent(root, space="\t")
    ET.ElementTree(root).write(out_path, encoding="utf-8", xml_declaration=False)
    print(f"RBXMX_60FPS | {os.path.basename(out_path)} frames={total_frames + 1} dur={duration_sec:.2f}s")


def render_b3b_sheet(
    rig_obj,
    props: dict[str, bpy.types.Object],
    tiles_spec: list[tuple],
    cols: int,
    rows: int,
    out_path: str,
    cam_loc,
    cam_target,
):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 8
    tile_w, tile_h = 300, 300
    scene.render.resolution_x = tile_w
    scene.render.resolution_y = tile_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.get("PreviewWorldB3B") or bpy.data.worlds.new("PreviewWorldB3B")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.07, 0.08, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 1.0

    studio_col = bpy.data.collections.new("TempStudioB3B")
    scene.collection.children.link(studio_col)

    ground_mat = pilot.make_mat("GroundMatB3B", (0.15, 0.16, 0.19, 1.0), 0.85, 0.0)
    pilot.add_box_mesh("GroundPlaneB3B", (20.0, 20.0, 0.08), (0.0, 0.0, -0.04), ground_mat, studio_col)

    def add_area(name, loc, target, energy, size, color):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        studio_col.objects.link(lobj)
        lobj.location = Vector(loc)
        lobj.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    add_area("FrontKey", (4.8, 6.2, 6.8), cam_target, 920.0, 4.2, (1.0, 0.96, 0.92))
    add_area("SideFill", (-5.2, 4.8, 5.2), cam_target, 640.0, 3.8, (0.86, 0.92, 1.0))
    add_area("BackRim", (1.5, -5.5, 6.5), cam_target, 520.0, 3.8, (0.95, 0.88, 0.80))

    cam_data = bpy.data.cameras.new("StripCamB3B")
    cam_data.lens = 36.0
    cam_obj = bpy.data.objects.new("StripCamB3B", cam_data)
    studio_col.objects.link(cam_obj)
    cam_obj.location = Vector(cam_loc)
    cam_obj.rotation_euler = (Vector(cam_target) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    tiles = []
    for idx, (act, t_sec, active_prop) in enumerate(tiles_spec[: cols * rows]):
        for pkey, pobj in props.items():
            vis = pkey == active_prop
            pobj.hide_render = not vis
            pobj.hide_viewport = not vis

        rig_obj.animation_data.action = act
        if len(act.slots) > 0:
            rig_obj.animation_data.action_slot = act.slots[0]
        scene.frame_set(int(round(t_sec * FPS)))
        bpy.context.view_layer.update()

        tmp_path = os.path.join(FRAMES_TMP_DIR, f"{os.path.basename(out_path)}_{idx}.png")
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)

        img = bpy.data.images.load(tmp_path)
        px = np.empty(tile_w * tile_h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        tiles.append(px.reshape((tile_h, tile_w, 4)))
        bpy.data.images.remove(img)

    pad = 6
    out_w = cols * tile_w + (cols + 1) * pad
    out_h = rows * tile_h + (rows + 1) * pad
    sheet = np.zeros((out_h, out_w, 4), dtype=np.float32)
    sheet[:, :, :3] = (0.04, 0.05, 0.06)
    sheet[:, :, 3] = 1.0

    for idx, tile in enumerate(tiles):
        c = idx % cols
        r_bl = (rows - 1) - (idx // cols)
        y0 = pad + r_bl * (tile_h + pad)
        x0 = pad + c * (tile_w + pad)
        sheet[y0 : y0 + tile_h, x0 : x0 + tile_w, :] = tile

    out_img = bpy.data.images.new(os.path.basename(out_path), width=out_w, height=out_h, alpha=False)
    out_img.pixels.foreach_set(sheet.ravel())
    out_img.filepath_raw = out_path
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(out_img)

    for obj in list(studio_col.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(studio_col)
    print(f"SURVIVAL_SHEET_SAVED | {os.path.basename(out_path)} ({out_w}x{out_h})")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = FPS

    rig_obj, props = build_real_r15_survival_rig()
    specs = build_batch3b_specs()

    actions_by_name = {}
    exported_entries = []

    for spec in specs:
        clip_name = spec["key"]
        act = build_baked_action(rig_obj, clip_name, spec["baked_bones"])
        actions_by_name[clip_name] = act

        rbxmx_path = os.path.join(EXPORT_RBXMX_DIR, f"{clip_name}.rbxmx")
        fbx_path = os.path.join(EXPORT_FBX_DIR, f"{clip_name}.fbx")
        export_rbxmx_selective(rig_obj, act, spec, clip_name, rbxmx_path)
        pilot.export_fbx_clip(rig_obj, act, spec["duration"], fbx_path)

        exported_entries.append(
            {
                "key": clip_name,
                "clipName": clip_name,
                "hand": "N",
                "rbxmx": os.path.relpath(rbxmx_path, SCRIPT_DIR).replace("\\", "/"),
                "duration": spec["duration"],
                "looped": spec["looped"],
                "priority": spec["priority_name"],
                "fadeIn": spec["fade_in"],
                "fadeOut": spec["fade_out"],
                "hasRecoveryTail": spec["has_recovery_tail"],
                "drivesLowerBody": spec["drives_lower"],
                "mirrorLR": False,
            }
        )

    specs_json = os.path.join(SCRIPT_DIR, "batch3b_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)
    print(f"BATCH3B_EXPORTED | unique={len(specs)} tracks={len(exported_entries)}")

    render_b3b_sheet(
        rig_obj,
        props,
        [
            (actions_by_name["Hunt_FocusScanPulse"], 0.00, "SMG"),
            (actions_by_name["Hunt_FocusScanPulse"], 0.16, "SMG"),
            (actions_by_name["Hunt_FocusScanPulse"], 0.30, "SMG"),
            (actions_by_name["Hunt_PickUpDrop"], 0.04, "SMG"),
            (actions_by_name["Hunt_PickUpDrop"], 0.14, "SMG"),
            (actions_by_name["Hunt_PickUpDrop"], 0.24, "SMG"),
            (actions_by_name["Hunt_CarveMonster"], 0.00, "Cleaver"),
            (actions_by_name["Hunt_CarveMonster"], 0.38, "Cleaver"),
            (actions_by_name["Hunt_CarveMonster"], 0.76, "Cleaver"),
            (actions_by_name["Hunt_CarveMonster"], 1.18, "Cleaver"),
            (actions_by_name["Downed_ReviveKneel"], 0.45, "Bandage"),
            (actions_by_name["Downed_ReviveKneel"], 0.90, "Bandage"),
        ],
        cols=4,
        rows=3,
        out_path=os.path.join(SCRIPT_DIR, "preview_b3b_hunt.png"),
        cam_loc=(-4.6, 5.8, 3.8),
        cam_target=(0.0, 0.70, 2.55),
    )

    render_b3b_sheet(
        rig_obj,
        props,
        [
            (actions_by_name["Med_ApplyBandage"], 0.20, "Bandage"),
            (actions_by_name["Med_ApplyBandage"], 0.40, "Bandage"),
            (actions_by_name["Med_ApplyBandage"], 0.82, "Bandage"),
            (actions_by_name["Med_ApplyBandage"], 1.32, "Bandage"),
            (actions_by_name["Med_ApplySplint"], 0.34, "Splint"),
            (actions_by_name["Med_ApplySplint"], 0.62, "Splint"),
            (actions_by_name["Med_ApplySplint"], 1.02, "Splint"),
            (actions_by_name["Med_ApplySplint"], 1.48, "Splint"),
            (actions_by_name["Med_UseMedkit"], 0.34, "Medkit"),
            (actions_by_name["Med_UseMedkit"], 0.82, "Medkit"),
            (actions_by_name["Med_UseMedkit"], 1.28, "Medkit"),
            (actions_by_name["Med_UseMedkit"], 2.04, "Medkit"),
        ],
        cols=4,
        rows=3,
        out_path=os.path.join(SCRIPT_DIR, "preview_b3b_med_revive.png"),
        cam_loc=(4.4, 5.8, 3.8),
        cam_target=(0.0, 0.70, 2.65),
    )

    shutil.rmtree(FRAMES_TMP_DIR, ignore_errors=True)

    blend_path = os.path.join(SCRIPT_DIR, "R15Batch3BSurvival.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("BATCH3B_BUILD_DONE:", blend_path)


if __name__ == "__main__":
    main()
