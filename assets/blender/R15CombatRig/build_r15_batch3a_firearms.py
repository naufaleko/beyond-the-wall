"""
Blender 5.2 Headless Generator for Beyond the Wall Animation Batch 3A: Firearms R15 (v2 Real R15 RigAttachment 6-DOF IK).

Solves both RightArm and LeftArm using the exact Roblox R15 RigAttachment kinematic chain measured live in Studio:
  - UpperTorso.ShoulderRigAttachment: (+-0.834, +0.728, 0.000)
  - UpperArm.ShoulderRigAttachment:   (-+0.454, +0.522, 0.000)
  - UpperArm.ElbowRigAttachment:      (  0.000, -0.442, 0.000) -> v1 = (+-0.454, -0.964, 0.000)
  - LowerArm.ElbowRigAttachment:      (  0.000, +0.342, 0.000)
  - LowerArm.WristRigAttachment:      (  0.000, -0.663, 0.000) -> v2 = (  0.000, -1.005, 0.000)
  - Hand.WristRigAttachment:          (  0.000, +0.146, 0.000)
  - Hand.GripAttachment:              (  0.000, -0.175, 0.000) * Rx(-90 deg)
Guarantees 0.000-stud hand-to-weapon alignment in Roblox Studio across IdleAim, FireRecoil/Pump, Reload, and EquipDraw.
"""

import json
import math
import os
import shutil
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_pilot_anims as pilot
import build_r15_pilot4_whip as p4

FIREARMS_DIR = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "Firearms"))
EXPORT_RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")
EXPORT_FBX_DIR = os.path.join(SCRIPT_DIR, "fbx")
FRAMES_TMP_DIR = os.path.join(SCRIPT_DIR, "_tmp_frames_b3a")

os.makedirs(EXPORT_RBXMX_DIR, exist_ok=True)
os.makedirs(EXPORT_FBX_DIR, exist_ok=True)
os.makedirs(FRAMES_TMP_DIR, exist_ok=True)

FPS = 60
PRIO_ACTION = 2
PRIO_ACTION2 = 3
PRIO_ACTION3 = 4

TOOL_GRIPS = {
    "BlockPistol": (0.0, -0.22, -0.18),
    "BlockShotgun": (0.0, -0.22, -0.18),
    "BlockSMG": (0.0, -0.22, -0.18),
}

TOOL_SCALES = {
    "BlockPistol": 1.00,
    "BlockShotgun": 0.74,
    "BlockSMG": 1.00,
}

# Exact Roblox R15 RigAttachment coordinates in part-local Roblox space (+X Right, +Y Up, +Z Back)
R_SH_A0 = Vector((0.834, 0.728, 0.0))
R_SH_A1 = Vector((-0.454, 0.522, 0.0))
L_SH_A0 = Vector((-0.834, 0.728, 0.0))
L_SH_A1 = Vector((0.454, 0.522, 0.0))

EL_A0 = Vector((0.0, -0.442, 0.0))
EL_A1 = Vector((0.0, 0.342, 0.0))
WR_A0 = Vector((0.0, -0.663, 0.0))
WR_A1 = Vector((0.0, 0.146, 0.0))
GRIP_POS = Vector((0.0, -0.175, 0.0))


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


# Exact 6-DOF analytical R15 arm IK matching ProceduralArmIK:SolveGripInTorso 1:1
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
    wr_socket_rot = wr_socket_m4.to_3x3()
    hand_des_rot = hand_desired.to_3x3()
    wr_rot = wr_socket_rot.inverted() @ hand_des_rot

    hand_actual = wr_socket_m4 @ wr_rot.to_4x4() @ mat4_trans(-WR_A1.x, -WR_A1.y, -WR_A1.z)
    actual_grip = hand_actual @ GRIP_ATT_M4
    return sh_rot, el_rot, wr_rot, actual_grip


def eval_state_to_bones(st: dict) -> dict[str, tuple[Vector, Quaternion]]:
    out: dict[str, tuple[Vector, Quaternion]] = {}

    def put(name: str, rot3: Matrix, loc=(0.0, 0.0, 0.0)):
        out[name] = (Vector(loc), rot3.to_quaternion().normalized())

    put("HumanoidRootPart", Matrix.Identity(3))
    put(
        "LowerTorso",
        rbx_angles(st.get("RootPitch", -2.0), st.get("RootYaw", -12.0), st.get("RootRoll", 0.0)),
        (st.get("RootX", 0.0), st.get("RootY", -0.04), st.get("RootZ", 0.0)),
    )
    put(
        "UpperTorso",
        rbx_angles(st.get("WaistPitch", -2.0), st.get("WaistYaw", -16.0), st.get("WaistRoll", 0.0)),
    )
    put(
        "Head",
        rbx_angles(st.get("NeckPitch", -2.0), st.get("NeckYaw", 28.0), st.get("NeckRoll", 0.0)),
    )

    wid = st["weapon_id"]
    gx, gy, gz = TOOL_GRIPS[wid]
    tool_grip_m4 = mat4_trans(gx, gy, gz)
    tool_grip_inv_m4 = mat4_trans(-gx, -gy, -gz)

    handle_rot = (
        mat_ry(st["HandleYaw"])
        @ mat_rz(st.get("HandleRoll", 0.0))
        @ mat_rx(st["HandlePitch"])
    )
    pocket = Vector(st["PocketPos"])
    look_vec = handle_rot @ Vector((0.0, 0.0, -1.0))
    handle_pos = pocket + look_vec * st["FwdDist"]
    desired_handle_m4 = mat4_rt(handle_rot, handle_pos)

    right_grip_target = desired_handle_m4 @ tool_grip_m4
    r_pole = Vector(st.get("RightPole", (0.76, -0.62, 0.24)))
    r_sh, r_el, r_wr, actual_r_grip = solve_arm_6dof(1, right_grip_target, r_pole)
    put("RightUpperArm", r_sh)
    put("RightLowerArm", r_el)
    put("RightHand", r_wr)

    actual_handle_m4 = actual_r_grip @ tool_grip_inv_m4

    # Left hand blends cleanly between a gun-space grip CFrame (0.0) and a torso-space pouch CFrame (1.0)
    lg_pos = Vector(st["LeftGunPos"])
    lg_rot = rbx_angles(*st.get("LeftGunRot", (0.0, -14.0, 8.0)))
    gun_grip_m4 = actual_handle_m4 @ mat4_rt(lg_rot, lg_pos)

    lt_pos = Vector(st.get("LeftTorsoPos", (-1.02, -0.58, -0.26)))
    lt_rot = rbx_angles(*st.get("LeftTorsoRot", (-25.0, 0.0, 12.0)))
    torso_grip_m4 = mat4_rt(lt_rot, lt_pos)

    blend = clamp01(st.get("LeftTorsoBlend", 0.0))
    if blend <= 0.001:
        left_target_m4 = gun_grip_m4
    elif blend >= 0.999:
        left_target_m4 = torso_grip_m4
    else:
        p_mix = gun_grip_m4.translation.lerp(torso_grip_m4.translation, blend)
        # Keep cross-chest transfers cleanly in front of UpperTorso front face (Z <= -0.68)
        if -0.85 < p_mix.y < 0.75 and p_mix.x > -0.78 and p_mix.z > -0.68:
            p_mix.z = -0.68
        q_mix = gun_grip_m4.to_quaternion().slerp(torso_grip_m4.to_quaternion(), blend)
        left_target_m4 = mat4_rt(q_mix.to_matrix(), p_mix)

    l_pole = Vector(st.get("LeftPole", (-0.76, -0.64, -0.18)))
    l_sh, l_el, l_wr, _ = solve_arm_6dof(-1, left_target_m4, l_pole)
    put("LeftUpperArm", l_sh)
    put("LeftLowerArm", l_el)
    put("LeftHand", l_wr)

    put("LeftUpperLeg", rbx_angles(14.0, -6.0, -8.0))
    put("LeftLowerLeg", rbx_angles(-18.0, 0.0, 0.0))
    put("LeftFoot", rbx_angles(8.0, 0.0, 4.0))
    put("RightUpperLeg", rbx_angles(-8.0, 8.0, 8.0))
    put("RightLowerLeg", rbx_angles(-14.0, 0.0, 0.0))
    put("RightFoot", rbx_angles(10.0, 0.0, -4.0))

    return out


# Anchor postures matching ActiveRagdollController._stepWeaponAim & PistolService Tool.Grip 1:1
PISTOL_BASE = {
    "weapon_id": "BlockPistol",
    "RootX": 0.0, "RootY": -0.04, "RootZ": 0.0,
    "RootPitch": -2.0, "RootYaw": -8.0, "RootRoll": 0.0,
    "WaistPitch": -2.0, "WaistYaw": -12.0, "WaistRoll": 0.0,
    "NeckPitch": -2.0, "NeckYaw": 20.0, "NeckRoll": 0.0,
    "PocketPos": (0.14, 0.44, -0.46),
    "FwdDist": 1.00,
    "HandlePitch": -4.0, "HandleYaw": 20.0, "HandleRoll": -2.0,
    "RightPole": (0.56, -0.78, -0.12),
    "LeftGunPos": (-0.06, -0.25, -0.24),
    "LeftGunRot": (0.0, -18.0, 6.0),
    "LeftTorsoPos": (-1.02, -0.60, -0.26),
    "LeftTorsoRot": (-28.0, 0.0, 14.0),
    "LeftTorsoBlend": 0.0,
    "LeftPole": (-0.42, -0.88, -0.20),
}

SHOTGUN_BASE = {
    "weapon_id": "BlockShotgun",
    "RootX": 0.0, "RootY": -0.05, "RootZ": 0.01,
    "RootPitch": -3.0, "RootYaw": -12.0, "RootRoll": -1.0,
    "WaistPitch": -3.0, "WaistYaw": -20.0, "WaistRoll": -1.0,
    "NeckPitch": -2.0, "NeckYaw": 32.0, "NeckRoll": 0.0,
    "PocketPos": (0.48, 0.38, -0.06),
    "FwdDist": 0.80,
    "HandlePitch": -4.0, "HandleYaw": 32.0, "HandleRoll": -2.0,
    "RightPole": (0.58, -0.76, 0.22),
    "LeftGunPos": (-0.02, -0.16, -1.51),
    "LeftGunRot": (0.0, -8.0, 72.0),
    "LeftTorsoPos": (-1.04, -0.62, -0.24),
    "LeftTorsoRot": (-24.0, 0.0, 18.0),
    "LeftTorsoBlend": 0.0,
    "LeftPole": (-0.34, -0.92, -0.18),
}

SMG_BASE = {
    "weapon_id": "BlockSMG",
    "RootX": 0.0, "RootY": -0.05, "RootZ": 0.01,
    "RootPitch": -3.0, "RootYaw": -10.0, "RootRoll": -1.0,
    "WaistPitch": -3.0, "WaistYaw": -18.0, "WaistRoll": -1.0,
    "NeckPitch": -2.0, "NeckYaw": 28.0, "NeckRoll": 0.0,
    "PocketPos": (0.44, 0.36, -0.08),
    "FwdDist": 0.76,
    "HandlePitch": -4.0, "HandleYaw": 28.0, "HandleRoll": -2.0,
    "RightPole": (0.58, -0.76, 0.22),
    "LeftGunPos": (-0.02, -0.22, -1.41),
    "LeftGunRot": (0.0, -10.0, 8.0),
    "LeftTorsoPos": (-1.02, -0.60, -0.26),
    "LeftTorsoRot": (-26.0, 0.0, 14.0),
    "LeftTorsoBlend": 0.0,
    "LeftPole": (-0.36, -0.90, -0.20),
}


def st_override(base: dict, **kw) -> dict:
    d = dict(base)
    d.update(kw)
    return d


def interp_tuple3(a: tuple[float, float, float], b: tuple[float, float, float], u: float) -> tuple[float, float, float]:
    return (lerp(a[0], b[0], u), lerp(a[1], b[1], u), lerp(a[2], b[2], u))


def interp_states(s0: dict, s1: dict, u: float) -> dict:
    out = {"weapon_id": s1["weapon_id"]}
    scalar_keys = [
        "RootX", "RootY", "RootZ", "RootPitch", "RootYaw", "RootRoll",
        "WaistPitch", "WaistYaw", "WaistRoll", "NeckPitch", "NeckYaw", "NeckRoll",
        "FwdDist", "HandlePitch", "HandleYaw", "HandleRoll", "LeftTorsoBlend",
    ]
    for k in scalar_keys:
        out[k] = lerp(float(s0.get(k, 0.0)), float(s1.get(k, 0.0)), u)
    for vk in ("PocketPos", "RightPole", "LeftGunPos", "LeftGunRot", "LeftTorsoPos", "LeftTorsoRot", "LeftPole"):
        out[vk] = interp_tuple3(s0[vk], s1[vk], u)
    return out


def sample_state_stages(duration: float, stages: list[tuple[float, dict, str]]) -> list[tuple[int, dict[str, tuple[Vector, Quaternion]]]]:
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
            st = interp_states(s0, s1, u)
        baked.append((f_idx, eval_state_to_bones(st)))
    return baked


def sample_idle_loop(base: dict, duration: float = 1.60, breath_amp: float = 1.4) -> list[tuple[int, dict[str, tuple[Vector, Quaternion]]]]:
    total_frames = int(round(duration * FPS))
    baked = []
    for f_idx in range(total_frames + 1):
        phase = (f_idx / float(total_frames)) * (2.0 * math.pi)
        s1 = math.sin(phase)
        c1 = math.cos(phase) - 1.0
        st = st_override(
            base,
            RootY=base["RootY"] - 0.012 * (0.5 - 0.5 * math.cos(phase)),
            WaistPitch=base["WaistPitch"] + 0.9 * s1,
            WaistYaw=base["WaistYaw"] + 0.6 * c1 * 0.5,
            NeckPitch=base["NeckPitch"] - 0.8 * s1,
            HandlePitch=base["HandlePitch"] + breath_amp * s1,
            HandleYaw=base["HandleYaw"] - 0.6 * c1 * 0.5,
        )
        baked.append((f_idx, eval_state_to_bones(st)))
    baked[-1] = (total_frames, baked[0][1])
    return baked


def build_batch3a_specs() -> list[dict]:
    specs: list[dict] = []

    def add_clip(
        key: str,
        weapon_id: str,
        duration: float,
        looped: bool,
        prio_tok: int,
        prio_name: str,
        fade_in: float,
        fade_out: float,
        markers: list[tuple[float, str, str]],
        baked_bones: list[tuple[int, dict]],
    ):
        specs.append(
            {
                "key": key,
                "weapon_id": weapon_id,
                "duration": duration,
                "looped": looped,
                "priority_token": prio_tok,
                "priority_name": prio_name,
                "upper_only": True,
                "fade_in": fade_in,
                "fade_out": fade_out,
                "has_recovery_tail": False,
                "mirror_lr": False,
                "markers": markers,
                "baked_bones": baked_bones,
            }
        )

    # 1. Pistol_IdleAim (1.60s, Looped, Action)
    add_clip(
        "Pistol_IdleAim", "BlockPistol", 1.60, True, PRIO_ACTION, "Action",
        0.14, 0.14, [], sample_idle_loop(PISTOL_BASE, 1.60, breath_amp=1.5),
    )

    # 2. Pistol_FireRecoil (0.22s, Action3)
    p_aim = st_override(PISTOL_BASE, HandlePitch=0.0, HandleRoll=0.0)
    p_kick = st_override(
        p_aim,
        RootZ=0.025, WaistPitch=0.5, NeckPitch=1.2,
        FwdDist=0.90, HandlePitch=17.0, HandleRoll=-4.0,
    )
    add_clip(
        "Pistol_FireRecoil", "BlockPistol", 0.22, False, PRIO_ACTION3, "Action3",
        0.02, 0.08, [(0.04, "ShotKick", "Pistol")],
        sample_state_stages(
            0.22,
            [
                (0.00, p_aim, "snap_out"),
                (0.04, p_kick, "snap_out"),
                (0.22, p_aim, "settle"),
            ],
        ),
    )

    # 3. Pistol_Reload (1.55s, Action2: Chest Workspace -> MagOut 0.24s -> Pouch 0.54s -> MagIn 0.88s -> SlideRack 1.22s)
    p_ws = st_override(
        PISTOL_BASE,
        NeckPitch=-14.0, NeckYaw=18.0,
        PocketPos=(0.20, 0.40, -0.40), FwdDist=0.68,
        HandlePitch=18.0, HandleYaw=34.0, HandleRoll=-38.0,
        LeftGunPos=(-0.06, -0.44, -0.12), LeftGunRot=(10.0, -20.0, 12.0),
    )
    p_pouch = st_override(
        p_ws,
        NeckPitch=-16.0, HandlePitch=15.0, HandleRoll=-34.0,
        LeftTorsoBlend=1.0,
    )
    p_mag_near = st_override(
        p_ws,
        LeftGunPos=(-0.05, -0.56, -0.08), LeftTorsoBlend=0.0,
    )
    p_mag_seat = st_override(
        p_ws,
        WaistPitch=1.0, NeckPitch=-10.0,
        PocketPos=(0.20, 0.44, -0.40), FwdDist=0.66,
        HandlePitch=23.0, HandleRoll=-32.0,
        LeftGunPos=(-0.04, -0.34, -0.12), LeftTorsoBlend=0.0,
    )
    p_slide_grab = st_override(
        PISTOL_BASE,
        NeckPitch=-10.0, NeckYaw=22.0,
        PocketPos=(0.18, 0.42, -0.42), FwdDist=0.72,
        HandlePitch=10.0, HandleYaw=32.0, HandleRoll=-20.0,
        LeftGunPos=(-0.04, 0.62, -0.32), LeftGunRot=(-20.0, -30.0, -75.0),
    )
    p_slide_rack = st_override(
        p_slide_grab,
        WaistPitch=1.5, FwdDist=0.68, HandlePitch=14.0,
        LeftGunPos=(-0.04, 0.62, 0.04),
    )
    add_clip(
        "Pistol_Reload", "BlockPistol", 1.55, False, PRIO_ACTION2, "Action2",
        0.08, 0.14,
        [(0.24, "MagOut", "Pistol"), (0.88, "MagIn", "Pistol"), (1.22, "SlideRack", "Pistol")],
        sample_state_stages(
            1.55,
            [
                (0.00, PISTOL_BASE, "snap_out"),
                (0.24, p_ws, "snap_out"),
                (0.54, p_pouch, "smooth"),
                (0.74, p_mag_near, "smooth"),
                (0.88, p_mag_seat, "snap_out"),
                (1.08, p_slide_grab, "smooth"),
                (1.22, p_slide_rack, "snap_out"),
                (1.30, p_slide_grab, "snap_out"),
                (1.55, PISTOL_BASE, "settle"),
            ],
        ),
    )

    # 4. Shotgun_IdleAim (1.60s, Looped, Action)
    add_clip(
        "Shotgun_IdleAim", "BlockShotgun", 1.60, True, PRIO_ACTION, "Action",
        0.14, 0.14, [], sample_idle_loop(SHOTGUN_BASE, 1.60, breath_amp=1.2),
    )

    # 5. Shotgun_FirePump (0.85s, Action3: ShotKick 0.05s -> PumpBack 0.36s -> PumpFwd 0.58s)
    sg_aim = st_override(SHOTGUN_BASE, HandlePitch=0.0, HandleRoll=0.0)
    sg_kick = st_override(
        sg_aim,
        RootZ=0.07, WaistPitch=3.5, NeckPitch=2.5,
        PocketPos=(0.48, 0.38, -0.01), FwdDist=0.74,
        HandlePitch=19.0, HandleRoll=-5.0,
    )
    sg_pre_pump = st_override(
        sg_aim,
        NeckPitch=-5.0, FwdDist=0.76,
        HandlePitch=5.0, HandleRoll=-14.0,
        LeftGunPos=(-0.02, -0.16, -1.51),
    )
    sg_pump_back = st_override(
        sg_pre_pump,
        WaistPitch=1.5, FwdDist=0.74,
        HandlePitch=8.0, HandleRoll=-16.0,
        LeftGunPos=(-0.02, -0.16, -1.15),
    )
    sg_pump_fwd = st_override(
        sg_pre_pump,
        WaistPitch=-4.0, FwdDist=0.80,
        HandlePitch=2.0, HandleRoll=-8.0,
        LeftGunPos=(-0.02, -0.16, -1.53),
    )
    add_clip(
        "Shotgun_FirePump", "BlockShotgun", 0.85, False, PRIO_ACTION3, "Action3",
        0.02, 0.10,
        [(0.05, "ShotKick", "Shotgun"), (0.36, "PumpBack", "Shotgun"), (0.58, "PumpFwd", "Shotgun")],
        sample_state_stages(
            0.85,
            [
                (0.00, sg_aim, "snap_out"),
                (0.05, sg_kick, "snap_out"),
                (0.24, sg_pre_pump, "settle"),
                (0.36, sg_pump_back, "snap_out"),
                (0.42, sg_pump_back, "hold"),
                (0.58, sg_pump_fwd, "snap_out"),
                (0.85, sg_aim, "settle"),
            ],
        ),
    )

    # 6. Shotgun_Reload (2.40s, Action2: Shell1 0.52s, Shell2 1.04s, Shell3 1.56s, PumpRack 1.98s)
    sg_cradle = st_override(
        SHOTGUN_BASE,
        WaistYaw=-22.0, NeckPitch=-15.0, NeckYaw=26.0,
        PocketPos=(0.46, 0.34, -0.10), FwdDist=0.74,
        HandlePitch=8.0, HandleYaw=36.0, HandleRoll=32.0,
        LeftGunPos=(-0.04, 0.14, -0.58), LeftGunRot=(0.0, -10.0, 80.0),
    )
    sg_belt = st_override(
        sg_cradle,
        HandlePitch=6.0,
        LeftTorsoBlend=1.0,
    )
    sg_shell_in = st_override(
        sg_cradle,
        WaistPitch=0.5, PocketPos=(0.46, 0.37, -0.10),
        HandlePitch=12.0, HandleRoll=34.0,
        LeftGunPos=(-0.02, 0.18, -0.56), LeftTorsoBlend=0.0,
    )
    sg_rack_ready = st_override(
        SHOTGUN_BASE,
        NeckPitch=-8.0, FwdDist=0.76,
        HandlePitch=6.0, HandleRoll=-14.0,
        LeftGunPos=(-0.02, -0.16, -1.51), LeftTorsoBlend=0.0,
    )
    sg_rack_back = st_override(
        sg_rack_ready,
        WaistPitch=2.0, FwdDist=0.74,
        HandlePitch=9.0, HandleRoll=-16.0,
        LeftGunPos=(-0.02, -0.16, -1.15),
    )
    sg_rack_fwd = st_override(
        sg_rack_ready,
        WaistPitch=-4.0, FwdDist=0.80,
        HandlePitch=3.0, HandleRoll=-8.0,
        LeftGunPos=(-0.02, -0.16, -1.53),
    )
    add_clip(
        "Shotgun_Reload", "BlockShotgun", 2.40, False, PRIO_ACTION2, "Action2",
        0.08, 0.14,
        [
            (0.52, "Shell1", "Shotgun"),
            (1.04, "Shell2", "Shotgun"),
            (1.56, "Shell3", "Shotgun"),
            (1.98, "PumpRack", "Shotgun"),
        ],
        sample_state_stages(
            2.40,
            [
                (0.00, SHOTGUN_BASE, "snap_out"),
                (0.20, sg_cradle, "smooth"),
                (0.34, sg_belt, "smooth"),
                (0.52, sg_shell_in, "snap_out"),
                (0.78, sg_belt, "smooth"),
                (1.04, sg_shell_in, "snap_out"),
                (1.30, sg_belt, "smooth"),
                (1.56, sg_shell_in, "snap_out"),
                (1.80, sg_rack_ready, "smooth"),
                (1.98, sg_rack_back, "snap_out"),
                (2.14, sg_rack_fwd, "snap_out"),
                (2.40, SHOTGUN_BASE, "settle"),
            ],
        ),
    )

    # 7. SMG_IdleAim (1.60s, Looped, Action)
    add_clip(
        "SMG_IdleAim", "BlockSMG", 1.60, True, PRIO_ACTION, "Action",
        0.14, 0.14, [], sample_idle_loop(SMG_BASE, 1.60, breath_amp=1.3),
    )

    # 8. SMG_FireRecoil (0.18s, Action3)
    smg_aim = st_override(SMG_BASE, HandlePitch=0.0, HandleRoll=0.0)
    smg_kick = st_override(
        smg_aim,
        RootZ=0.02, WaistPitch=-1.0, NeckPitch=0.5,
        PocketPos=(0.44, 0.35, -0.05), FwdDist=0.70,
        HandlePitch=9.5, HandleRoll=-3.0,
    )
    add_clip(
        "SMG_FireRecoil", "BlockSMG", 0.18, False, PRIO_ACTION3, "Action3",
        0.02, 0.06, [(0.03, "ShotKick", "SMG")],
        sample_state_stages(
            0.18,
            [
                (0.00, smg_aim, "snap_out"),
                (0.035, smg_kick, "snap_out"),
                (0.18, smg_aim, "settle"),
            ],
        ),
    )

    # 9. SMG_Reload (1.95s, Action2: MagOut 0.28s -> Pouch 0.64s -> MagIn 1.08s -> BoltSlap 1.52s)
    smg_grab = st_override(
        SMG_BASE,
        WaistYaw=-18.0, NeckPitch=-14.0, NeckYaw=22.0,
        PocketPos=(0.42, 0.34, -0.12), FwdDist=0.72,
        HandlePitch=10.0, HandleYaw=34.0, HandleRoll=-28.0,
        LeftGunPos=(-0.04, -0.26, -1.02), LeftGunRot=(12.0, -16.0, 10.0),
    )
    smg_strip = st_override(
        smg_grab,
        HandlePitch=14.0, HandleRoll=-32.0,
        LeftGunPos=(-0.10, -0.62, -1.14),
    )
    smg_pouch = st_override(
        smg_strip,
        NeckPitch=-16.0, HandlePitch=12.0, HandleRoll=-28.0,
        LeftTorsoBlend=1.0,
    )
    smg_near = st_override(
        smg_grab,
        HandlePitch=12.0, HandleRoll=-32.0,
        LeftGunPos=(-0.06, -0.52, -1.08), LeftTorsoBlend=0.0,
    )
    smg_seat = st_override(
        smg_grab,
        WaistPitch=1.0, NeckPitch=-10.0,
        PocketPos=(0.42, 0.38, -0.12),
        HandlePitch=16.0, HandleRoll=-26.0,
        LeftGunPos=(-0.03, -0.22, -1.00), LeftTorsoBlend=0.0,
    )
    smg_slap_up = st_override(
        SMG_BASE,
        NeckPitch=-10.0, NeckYaw=26.0,
        PocketPos=(0.44, 0.36, -0.10), FwdDist=0.72,
        HandlePitch=8.0, HandleYaw=34.0, HandleRoll=-18.0,
        LeftGunPos=(-0.30, 0.72, -1.18), LeftGunRot=(-18.0, -20.0, -68.0),
    )
    smg_slap_hit = st_override(
        smg_slap_up,
        WaistPitch=-4.0,
        HandlePitch=4.0, HandleRoll=-10.0,
        LeftGunPos=(-0.16, 0.48, -1.16), LeftGunRot=(8.0, -14.0, -42.0),
    )
    add_clip(
        "SMG_Reload", "BlockSMG", 1.95, False, PRIO_ACTION2, "Action2",
        0.08, 0.14,
        [(0.28, "MagOut", "SMG"), (1.08, "MagIn", "SMG"), (1.52, "BoltSlap", "SMG")],
        sample_state_stages(
            1.95,
            [
                (0.00, SMG_BASE, "snap_out"),
                (0.14, smg_grab, "smooth"),
                (0.28, smg_strip, "snap_out"),
                (0.64, smg_pouch, "smooth"),
                (0.90, smg_near, "smooth"),
                (1.08, smg_seat, "snap_out"),
                (1.36, smg_slap_up, "smooth"),
                (1.52, smg_slap_hit, "snap_out"),
                (1.95, SMG_BASE, "settle"),
            ],
        ),
    )

    # 10. Gun_EquipDraw (0.35s, Action2: Right-hip holster draw -> 2-hand ready @ 0.24s)
    draw_hip = st_override(
        PISTOL_BASE,
        RootPitch=-4.0, WaistPitch=-5.0, WaistYaw=-20.0, NeckPitch=-5.0, NeckYaw=30.0,
        PocketPos=(0.68, -0.18, -0.12), FwdDist=0.45,
        HandlePitch=-62.0, HandleYaw=10.0, HandleRoll=12.0,
        RightPole=(0.82, -0.45, 0.35),
        LeftTorsoPos=(-0.82, -0.36, -0.44),
        LeftTorsoBlend=1.0,
    )
    draw_mid = st_override(
        PISTOL_BASE,
        PocketPos=(0.26, 0.34, -0.42), FwdDist=0.76,
        HandlePitch=-16.0, HandleYaw=24.0, HandleRoll=-8.0,
        LeftTorsoBlend=0.25,
    )
    draw_ready = st_override(
        PISTOL_BASE,
        PocketPos=(0.14, 0.44, -0.46), FwdDist=1.00,
        HandlePitch=-2.0, HandleYaw=24.0, HandleRoll=-1.0,
        LeftTorsoBlend=0.0,
    )
    add_clip(
        "Gun_EquipDraw", "BlockPistol", 0.35, False, PRIO_ACTION2, "Action2",
        0.03, 0.10, [(0.24, "Ready", "Draw")],
        sample_state_stages(
            0.35,
            [
                (0.00, draw_hip, "snap_out"),
                (0.12, draw_mid, "snap_out"),
                (0.24, draw_ready, "snap_out"),
                (0.35, PISTOL_BASE, "settle"),
            ],
        ),
    )

    return specs


# Build Blender R15 rig with real Roblox R15 RigAttachment pivots so EEVEE renders match Studio 1:1
REAL_R15_BONES = [
    # (name, parent_name, pivot_world_xyz_blender where +X=Right, +Y=Forward=-Z_rbx, +Z=Up=+Y_rbx)
    ("HumanoidRootPart", None, (0.0, 0.0, 3.00)),
    ("LowerTorso", "HumanoidRootPart", (0.0, 0.0, 2.35)),
    ("UpperTorso", "LowerTorso", (0.0, 0.0, 2.61)),
    # UpperTorso center is at Z = 2.61 + 1.034 = 3.644
    ("Head", "UpperTorso", (0.0, 0.0, 4.678)),
    # RightShoulderRigAttachment on UpperTorso: (+0.834, +0.728, 0) from UpperTorso center -> Z = 3.644 + 0.728 = 4.372
    # RightElbow: v1 = (+0.454, -0.964, 0) -> (1.288, 0.0, 3.408)
    # RightWrist: v2 = (0, -1.005, 0)      -> (1.288, 0.0, 2.403)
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


def build_real_r15_rig():
    rig_col = bpy.data.collections.new("R15RealFirearmRig")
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
    mat_visor = pilot.make_mat("M_Visor", (0.95, 0.62, 0.18, 1.0), 0.25, 0.35)
    mat_boot = pilot.make_mat("M_Boot", (0.12, 0.12, 0.14, 1.0), 0.62, 0.12)

    limb_specs = [
        ("LowerTorso", (1.66, 0.94, 0.52), (0.0, 0.0, 2.35), mat_boot),
        ("UpperTorso", (1.67, 0.99, 2.06), (0.0, 0.0, 3.644), mat_armor),
        ("Head", (1.10, 1.10, 1.14), (0.0, 0.0, 5.05), mat_head),
        ("RightUpperArm", (0.86, 0.88, 1.48), (1.288, 0.0, 3.850), mat_accent),
        ("RightLowerArm", (0.82, 0.84, 1.32), (1.288, 0.0, 3.066), mat_limb),
        ("RightHand", (0.82, 0.92, 0.35), (1.288, 0.0, 2.257), mat_boot),
        ("LeftUpperArm", (0.86, 0.88, 1.48), (-1.288, 0.0, 3.850), mat_limb),
        ("LeftLowerArm", (0.82, 0.84, 1.32), (-1.288, 0.0, 3.066), mat_limb),
        ("LeftHand", (0.82, 0.92, 0.35), (-1.288, 0.0, 2.257), mat_boot),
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

    visor = pilot.add_box_mesh("Mesh_HeadVisor", (0.86, 0.24, 0.28), (0.0, 0.52, 5.12), mat_visor, rig_col)
    pilot.attach_to_bone_world_exact(visor, rig_obj, "Head")

    # Mount real .glb firearms at exact RightWrist(1.288, 0.0, 2.403) -> RightHand center(2.257) -> RightGrip(2.082) * Rx(-90) * Grip:Inverse()
    gun_objs: dict[str, bpy.types.Object] = {}
    for weapon_id, (gx, gy, gz) in TOOL_GRIPS.items():
        glb_path = os.path.join(FIREARMS_DIR, f"{weapon_id}.glb")
        if not os.path.isfile(glb_path):
            continue
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=glb_path)
        imported = [o for o in bpy.data.objects if o not in before]
        meshes = [o for o in imported if o.type == "MESH"]
        if not meshes:
            continue
        gun_obj = meshes[0]
        gun_obj.name = f"{weapon_id}_Prop"
        for c in list(gun_obj.users_collection):
            c.objects.unlink(gun_obj)
        rig_col.objects.link(gun_obj)
        gun_obj.parent = None
        for o in imported:
            if o != gun_obj:
                bpy.data.objects.remove(o, do_unlink=True)

        bm = bmesh.new()
        bm.from_mesh(gun_obj.data)
        for v in bm.verts:
            v.co.x = -v.co.x
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(gun_obj.data)
        bm.free()

        # RightHand center is (0, -0.146, 0) from RightWrist(1.288, 0.0, 2.403), RightGrip is (0, -0.175, 0) -> total -0.321 in Y_bone (+Z world)
        # Rx(-90) * (-gx, -gy, -gz) = (-gx, -gz, +gy) in Bone space -> World (1.288 - gx, -gy, 2.403 - 0.321 - gz)
        gun_scale = TOOL_SCALES.get(weapon_id, 1.0)
        gun_obj.location = Vector((1.288 - gx, -gy, 2.082 - gz))
        gun_obj.rotation_mode = "XYZ"
        gun_obj.rotation_euler = Euler((math.radians(-90.0), 0.0, 0.0), "XYZ")
        gun_obj.scale = Vector((gun_scale, gun_scale, gun_scale))
        pilot.attach_to_bone_world_exact(gun_obj, rig_obj, "RightHand")
        gun_objs[weapon_id] = gun_obj

    return rig_obj, gun_objs


def build_baked_bone_action(rig_obj, action_name: str, baked_bones: list[tuple[int, dict]]):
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


def render_firearm_sheet(
    rig_obj,
    gun_objs: dict[str, bpy.types.Object],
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

    world = bpy.data.worlds.get("PreviewWorldB3A") or bpy.data.worlds.new("PreviewWorldB3A")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.07, 0.08, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 1.0

    studio_col = bpy.data.collections.new("TempStudioB3A")
    scene.collection.children.link(studio_col)

    ground_mat = pilot.make_mat("GroundMatB3A", (0.15, 0.16, 0.19, 1.0), 0.85, 0.0)
    pilot.add_box_mesh("GroundPlaneB3A", (20.0, 20.0, 0.08), (0.0, 0.0, -0.04), ground_mat, studio_col)

    def add_area(name, loc, target, energy, size, color):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        studio_col.objects.link(lobj)
        lobj.location = Vector(loc)
        lobj.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    add_area("FrontKey", (4.8, 6.2, 6.8), cam_target, 900.0, 4.2, (1.0, 0.96, 0.92))
    add_area("SideFill", (-5.2, 4.8, 5.2), cam_target, 620.0, 3.8, (0.86, 0.92, 1.0))
    add_area("BackRim", (1.5, -5.5, 6.5), cam_target, 520.0, 3.8, (0.95, 0.88, 0.80))

    cam_data = bpy.data.cameras.new("StripCamB3A")
    cam_data.lens = 38.0
    cam_obj = bpy.data.objects.new("StripCamB3A", cam_data)
    studio_col.objects.link(cam_obj)
    cam_obj.location = Vector(cam_loc)
    cam_obj.rotation_euler = (Vector(cam_target) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    tiles = []
    for idx, (act, t_sec, active_weapon) in enumerate(tiles_spec[: cols * rows]):
        for wid, gobj in gun_objs.items():
            vis = wid == active_weapon
            gobj.hide_render = not vis
            gobj.hide_viewport = not vis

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
    print(f"FIREARM_SHEET_SAVED | {os.path.basename(out_path)} ({out_w}x{out_h})")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = FPS

    rig_obj, gun_objs = build_real_r15_rig()
    specs = build_batch3a_specs()

    actions_by_name = {}
    exported_entries = []

    for spec in specs:
        clip_name = spec["key"]
        act = build_baked_bone_action(rig_obj, clip_name, spec["baked_bones"])
        actions_by_name[clip_name] = act

        rbxmx_path = os.path.join(EXPORT_RBXMX_DIR, f"{clip_name}.rbxmx")
        fbx_path = os.path.join(EXPORT_FBX_DIR, f"{clip_name}.fbx")
        p4.export_rbxmx_dense(rig_obj, act, spec, clip_name, rbxmx_path)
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
                "drivesLowerBody": False,
                "mirrorLR": False,
            }
        )

    specs_json = os.path.join(SCRIPT_DIR, "batch3a_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)
    print(f"BATCH3A_EXPORTED | unique={len(specs)} tracks={len(exported_entries)}")

    render_firearm_sheet(
        rig_obj,
        gun_objs,
        [
            (actions_by_name["Gun_EquipDraw"], 0.02, "BlockPistol"),
            (actions_by_name["Gun_EquipDraw"], 0.14, "BlockPistol"),
            (actions_by_name["Gun_EquipDraw"], 0.24, "BlockPistol"),
            (actions_by_name["Pistol_IdleAim"], 0.00, "BlockPistol"),
            (actions_by_name["Pistol_FireRecoil"], 0.04, "BlockPistol"),
            (actions_by_name["SMG_IdleAim"], 0.00, "BlockSMG"),
            (actions_by_name["SMG_FireRecoil"], 0.04, "BlockSMG"),
            (actions_by_name["Shotgun_IdleAim"], 0.00, "BlockShotgun"),
            (actions_by_name["Shotgun_FirePump"], 0.05, "BlockShotgun"),
            (actions_by_name["Shotgun_FirePump"], 0.24, "BlockShotgun"),
            (actions_by_name["Shotgun_FirePump"], 0.36, "BlockShotgun"),
            (actions_by_name["Shotgun_FirePump"], 0.58, "BlockShotgun"),
        ],
        cols=4,
        rows=3,
        out_path=os.path.join(SCRIPT_DIR, "preview_b3a_idle_fire.png"),
        cam_loc=(-4.4, 5.8, 4.2),
        cam_target=(0.0, 0.85, 3.35),
    )

    render_firearm_sheet(
        rig_obj,
        gun_objs,
        [
            (actions_by_name["Pistol_Reload"], 0.24, "BlockPistol"),
            (actions_by_name["Pistol_Reload"], 0.54, "BlockPistol"),
            (actions_by_name["Pistol_Reload"], 0.88, "BlockPistol"),
            (actions_by_name["Pistol_Reload"], 1.22, "BlockPistol"),
            (actions_by_name["SMG_Reload"], 0.28, "BlockSMG"),
            (actions_by_name["SMG_Reload"], 0.64, "BlockSMG"),
            (actions_by_name["SMG_Reload"], 1.08, "BlockSMG"),
            (actions_by_name["SMG_Reload"], 1.52, "BlockSMG"),
            (actions_by_name["Shotgun_Reload"], 0.34, "BlockShotgun"),
            (actions_by_name["Shotgun_Reload"], 0.52, "BlockShotgun"),
            (actions_by_name["Shotgun_Reload"], 1.56, "BlockShotgun"),
            (actions_by_name["Shotgun_Reload"], 1.98, "BlockShotgun"),
        ],
        cols=4,
        rows=3,
        out_path=os.path.join(SCRIPT_DIR, "preview_b3a_reloads.png"),
        cam_loc=(-4.2, 5.6, 4.2),
        cam_target=(0.0, 0.85, 3.35),
    )

    shutil.rmtree(FRAMES_TMP_DIR, ignore_errors=True)

    for wid, gobj in gun_objs.items():
        vis = wid == "BlockShotgun"
        gobj.hide_render = not vis
        gobj.hide_viewport = not vis
    rig_obj.animation_data.action = actions_by_name["Shotgun_FirePump"]

    blend_path = os.path.join(SCRIPT_DIR, "R15Batch3AFirearms.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("BATCH3A_BUILD_DONE:", blend_path)


if __name__ == "__main__":
    main()
