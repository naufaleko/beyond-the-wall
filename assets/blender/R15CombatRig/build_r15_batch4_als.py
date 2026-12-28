"""
Blender 5.2 Headless Generator for Beyond the Wall Animation Batch 4: Full Hybrid ALS v4 Locomotion Pack.
13 Unique R15 60fps Ground + Airborne Clips on Verified Real-R15 RigAttachment Proportions.

Clips produced (60fps .rbxmx + .fbx + batch4_als_specs.json):
  1.  ALS_Idle             (1.80s, Looped=True,  Idle=0,     Full-Body grounded tactical ready stance)
  2.  ALS_Walk_Fwd         (1.04s, Looped=True,  Movement=1, Full-Body tactical walk @ 8.5 stud/s)
  3.  ALS_Run_Fwd          (0.72s, Looped=True,  Movement=1, Full-Body tactical jog @ 16.0 stud/s)
  4.  ALS_Run_Bwd          (0.76s, Looped=True,  Movement=1, Full-Body toe-first retro-run backpedal)
  5.  ALS_Strafe_L         (0.74s, Looped=True,  Movement=1, Full-Body lateral cross-step strafe left)
  6.  ALS_Strafe_R         (0.74s, Looped=True,  Movement=1, Full-Body lateral cross-step strafe right)
  7.  ALS_Sprint_Fwd       (0.58s, Looped=True,  Movement=1, Full-Body high-drive sprint @ 22.0 stud/s)
  8.  ALS_TurnInPlace_L90  (0.52s, Looped=False, Movement=1, Full-Body 2-step 90-deg left pivot)
  9.  ALS_TurnInPlace_R90  (0.52s, Looped=False, Movement=1, Full-Body 2-step 90-deg right pivot)
  10. ALS_StopPlant        (0.42s, Looped=False, Movement=1, Full-Body split-stance braking plant)
  11. ALS_JumpStart        (0.36s, Looped=False, Movement=1, Full-Body explosive takeoff push-off)
  12. ALS_FallLoop         (0.80s, Looped=True,  Movement=1, Full-Body balanced mid-air fall loop)
  13. ALS_Land             (0.36s, Looped=False, Movement=1, Full-Body grounded landing compression)
"""

import json
import math
import os
import shutil
import sys
import xml.etree.ElementTree as ET
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_pilot_anims as pilot

EXPORT_RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")
EXPORT_FBX_DIR = os.path.join(SCRIPT_DIR, "fbx")
FRAMES_TMP_DIR = os.path.join(SCRIPT_DIR, "_tmp_frames_b4_als")

os.makedirs(EXPORT_RBXMX_DIR, exist_ok=True)
os.makedirs(EXPORT_FBX_DIR, exist_ok=True)
os.makedirs(FRAMES_TMP_DIR, exist_ok=True)

FPS = 60
PRIO_IDLE = 0
PRIO_MOVEMENT = 1

# Exact Roblox R15 Leg RigAttachment coordinates in part-local space (+X Right, +Y Up, +Z Back)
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


def clamp(x: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, x))


def clamp01(x: float) -> float:
    return max(0.0, min(1.0, x))


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def ease_out_cubic(x: float) -> float:
    t = clamp01(x)
    return 1.0 - (1.0 - t) ** 3


def smoothstep(x: float) -> float:
    t = clamp01(x)
    return t * t * (3.0 - 2.0 * t)


def quintic(x: float) -> float:
    t = clamp01(x)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


def rbx_angles(rx_deg: float, ry_deg: float, rz_deg: float) -> Matrix:
    return (
        Matrix.Rotation(math.radians(rx_deg), 3, "X")
        @ Matrix.Rotation(math.radians(ry_deg), 3, "Y")
        @ Matrix.Rotation(math.radians(rz_deg), 3, "Z")
    )


def rbx_shoulder(pitch_deg: float, yaw_deg: float, roll_deg: float) -> Matrix:
    return (
        Matrix.Rotation(math.radians(yaw_deg), 3, "Y")
        @ Matrix.Rotation(math.radians(roll_deg), 3, "Z")
        @ Matrix.Rotation(math.radians(pitch_deg), 3, "X")
    )


def mat4_rt(rot3: Matrix, pos: Vector) -> Matrix:
    m = rot3.to_4x4()
    m.translation = pos
    return m


def mat4_trans(x: float, y: float, z: float) -> Matrix:
    return mat4_rt(Matrix.Identity(3), Vector((x, y, z)))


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
            ll @ Vector((0.0, -0.45, -0.36)),
            ft @ Vector((0.0, -0.15, 0.42)),
            ft @ Vector((0.0, -0.15, -0.62)),
            ft @ Vector((0.0, 0.14, -0.62)),
        ]
        return min(p.y for p in pts)

    return min(
        leg_min_y(L_HIP_A0, l_hip, l_knee, l_ank),
        leg_min_y(R_HIP_A0, r_hip, r_knee, r_ank),
    )


def eval_als_state(st: dict) -> dict[str, tuple[Vector, Quaternion]]:
    out: dict[str, tuple[Vector, Quaternion]] = {}

    def put(name: str, rot3: Matrix, loc=(0.0, 0.0, 0.0)):
        out[name] = (Vector(loc), rot3.to_quaternion().normalized())

    put("HumanoidRootPart", Matrix.Identity(3))

    root_rot = rbx_angles(st.get("RootPitch", 0.0), st.get("RootYaw", 0.0), st.get("RootRoll", 0.0))
    rx_v = float(st.get("RootX", 0.0))
    ry_v = float(st.get("RootY", 0.0))
    rz_v = float(st.get("RootZ", 0.0))

    l_hip_roll = float(st.get("LHipRoll", -4.5))
    r_hip_roll = float(st.get("RHipRoll", 4.5))
    l_hip = rbx_angles(st.get("LHipPitch", 6.0), st.get("LHipYaw", -3.0), l_hip_roll)
    l_knee = rbx_angles(min(-3.0, float(st.get("LKnee", -13.0))), 0.0, 0.0)
    l_ank = rbx_angles(
        st.get("LAnklePitch", 7.0),
        st.get("LAnkleYaw", 0.0),
        st.get("LAnkleRoll", -l_hip_roll * 0.65),
    )

    r_hip = rbx_angles(st.get("RHipPitch", -5.0), st.get("RHipYaw", 4.0), r_hip_roll)
    r_knee = rbx_angles(min(-3.0, float(st.get("RKnee", -11.0))), 0.0, 0.0)
    r_ank = rbx_angles(
        st.get("RAnklePitch", 12.0),
        st.get("RAnkleYaw", 0.0),
        st.get("RAnkleRoll", -r_hip_roll * 0.65),
    )

    if st.get("AutoGround", True):
        target_floor = float(st.get("TargetFloorY", 0.030))
        cur_min_y = compute_lowest_leg_world_y(root_rot, rx_v, ry_v, rz_v, l_hip, l_knee, l_ank, r_hip, r_knee, r_ank)
        ry_v += (target_floor - cur_min_y)

    put("LowerTorso", root_rot, (rx_v, ry_v, rz_v))
    put("UpperTorso", rbx_angles(st.get("WaistPitch", -2.5), st.get("WaistYaw", 0.0), st.get("WaistRoll", 0.0)))
    put("Head", rbx_angles(st.get("NeckPitch", 2.0), st.get("NeckYaw", 0.0), st.get("NeckRoll", 0.0)))

    put("RightUpperArm", rbx_shoulder(st.get("RShPitch", -3.0), st.get("RShYaw", -6.0), st.get("RShRoll", 9.0)))
    put("RightLowerArm", rbx_angles(max(4.0, float(st.get("RElbow", 20.0))), 0.0, 0.0))
    put("RightHand", rbx_angles(st.get("RWristPitch", 0.0), st.get("RWristYaw", 0.0), st.get("RWristRoll", -4.0)))

    put("LeftUpperArm", rbx_shoulder(st.get("LShPitch", 2.0), st.get("LShYaw", 6.0), st.get("LShRoll", -9.0)))
    put("LeftLowerArm", rbx_angles(max(4.0, float(st.get("LElbow", 18.0))), 0.0, 0.0))
    put("LeftHand", rbx_angles(st.get("LWristPitch", 0.0), st.get("LWristYaw", 0.0), st.get("LWristRoll", 4.0)))

    put("LeftUpperLeg", l_hip)
    put("LeftLowerLeg", l_knee)
    put("LeftFoot", l_ank)
    put("RightUpperLeg", r_hip)
    put("RightLowerLeg", r_knee)
    put("RightFoot", r_ank)
    return out


def mirror_als_state_lr(st: dict) -> dict:
    return {
        "AutoGround": st.get("AutoGround", True),
        "TargetFloorY": float(st.get("TargetFloorY", 0.030)),
        "RootX": -float(st.get("RootX", 0.0)),
        "RootY": float(st.get("RootY", 0.0)),
        "RootZ": float(st.get("RootZ", 0.0)),
        "RootPitch": float(st.get("RootPitch", 0.0)),
        "RootYaw": -float(st.get("RootYaw", 0.0)),
        "RootRoll": -float(st.get("RootRoll", 0.0)),
        "WaistPitch": float(st.get("WaistPitch", -2.5)),
        "WaistYaw": -float(st.get("WaistYaw", 0.0)),
        "WaistRoll": -float(st.get("WaistRoll", 0.0)),
        "NeckPitch": float(st.get("NeckPitch", 2.0)),
        "NeckYaw": -float(st.get("NeckYaw", 0.0)),
        "NeckRoll": -float(st.get("NeckRoll", 0.0)),
        "RShPitch": float(st.get("LShPitch", 2.0)),
        "RShYaw": -float(st.get("LShYaw", 6.0)),
        "RShRoll": -float(st.get("LShRoll", -9.0)),
        "RElbow": float(st.get("LElbow", 18.0)),
        "RWristPitch": float(st.get("LWristPitch", 0.0)),
        "RWristYaw": -float(st.get("LWristYaw", 0.0)),
        "RWristRoll": -float(st.get("LWristRoll", 4.0)),
        "LShPitch": float(st.get("RShPitch", -3.0)),
        "LShYaw": -float(st.get("RShYaw", -6.0)),
        "LShRoll": -float(st.get("RShRoll", 9.0)),
        "LElbow": float(st.get("RElbow", 20.0)),
        "LWristPitch": float(st.get("RWristPitch", 0.0)),
        "LWristYaw": -float(st.get("RWristYaw", 0.0)),
        "LWristRoll": -float(st.get("RWristRoll", -4.0)),
        "RHipPitch": float(st.get("LHipPitch", 6.0)),
        "RHipYaw": -float(st.get("LHipYaw", -3.0)),
        "RHipRoll": -float(st.get("LHipRoll", -4.5)),
        "RKnee": float(st.get("LKnee", -13.0)),
        "RAnklePitch": float(st.get("LAnklePitch", 7.0)),
        "RAnkleYaw": -float(st.get("LAnkleYaw", 0.0)),
        "RAnkleRoll": -float(st.get("LAnkleRoll", 3.0)),
        "LHipPitch": float(st.get("RHipPitch", -5.0)),
        "LHipYaw": -float(st.get("RHipYaw", 4.0)),
        "LHipRoll": -float(st.get("RHipRoll", 4.5)),
        "LKnee": float(st.get("RKnee", -11.0)),
        "LAnklePitch": float(st.get("RAnklePitch", 12.0)),
        "LAnkleYaw": -float(st.get("RAnkleYaw", 0.0)),
        "LAnkleRoll": -float(st.get("RAnkleRoll", -3.0)),
    }


def idle_pose(u: float) -> dict:
    ph = u * math.pi * 2.0
    breath = math.sin(ph)
    shift = math.sin(ph - 0.6)
    return {
        "AutoGround": True,
        "TargetFloorY": 0.030,
        "RootX": 0.015 * shift,
        "RootPitch": -1.8 + 0.5 * breath,
        "RootYaw": -4.0 + 0.8 * shift,
        "RootRoll": 0.8 * shift,
        "WaistPitch": -2.6 + 1.1 * breath,
        "WaistYaw": 4.0 - 0.8 * shift,
        "WaistRoll": -0.6 * shift,
        "NeckPitch": 3.2 - 0.8 * breath,
        "NeckYaw": 0.5 * shift,
        "RShPitch": -3.5 + 1.2 * breath,
        "RShYaw": -6.0,
        "RShRoll": 9.0 + 0.8 * breath,
        "RElbow": 21.0 + 1.5 * breath,
        "LShPitch": 2.0 + 1.0 * breath,
        "LShYaw": 6.0,
        "LShRoll": -9.0 - 0.8 * breath,
        "LElbow": 19.0 + 1.5 * breath,
        "LHipPitch": 7.0,
        "LHipYaw": -3.5,
        "LHipRoll": -4.5,
        "LKnee": -13.5,
        "LAnklePitch": 6.5,
        "RHipPitch": -5.0,
        "RHipYaw": 4.5,
        "RHipRoll": 4.5,
        "RKnee": -11.5,
        "RAnklePitch": 14.5,
    }


def eval_forward_leg(phase_rad: float, fwd_deg: float, back_deg: float, stance_knee: float, swing_knee: float, ankle_push: float):
    # phase_rad = 0: peak forward heel-strike; pi: peak rear push-off; (pi..2pi): forward swing fold
    c1 = math.cos(phase_rad)
    s1 = math.sin(phase_rad)
    c2 = math.cos(2.0 * phase_rad)
    mid_hip = 0.5 * (fwd_deg - back_deg)
    amp_hip = 0.5 * (fwd_deg + back_deg)
    hip_pitch = mid_hip + amp_hip * c1 - 3.5 * math.sin(2.0 * phase_rad)

    # Swing occurs when s1 < 0 (phase pi -> 2*pi, leg moving from back to front)
    swing_Gate = max(0.0, -s1) ** 1.25
    stance_absorb = max(0.0, s1) ** 1.4
    knee = -8.0 - stance_knee * stance_absorb - swing_knee * swing_Gate - 4.0 * (0.5 - 0.5 * c2)

    # Ankle: dorsiflexed (+deg) at heel strike (phase=0), plantarflexed (-deg) at push-off (phase=pi)
    heel_strike = max(0.0, c1) ** 1.6
    toe_push = max(0.0, -c1) ** 1.4
    ankle = 9.0 * heel_strike - ankle_push * toe_push + 5.0 * swing_Gate
    return hip_pitch, knee, ankle


def walk_fwd_pose(u: float) -> dict:
    ph_l = u * math.pi * 2.0
    ph_r = ph_l + math.pi
    lh_p, lk, la = eval_forward_leg(ph_l, 25.0, 21.0, 11.0, 38.0, 15.0)
    rh_p, rk, ra = eval_forward_leg(ph_r, 25.0, 21.0, 11.0, 38.0, 15.0)
    c1 = math.cos(ph_l)
    s1 = math.sin(ph_l)
    return {
        "AutoGround": True,
        "TargetFloorY": 0.030,
        "RootX": -0.045 * s1,
        "RootPitch": -2.8 + 1.0 * math.cos(2.0 * ph_l),
        "RootYaw": -6.2 * c1,
        "RootRoll": 2.4 * s1,
        "WaistPitch": -3.5 - 1.0 * math.cos(2.0 * ph_l),
        "WaistYaw": 8.8 * c1,
        "WaistRoll": -2.0 * s1,
        "NeckPitch": 4.8,
        "NeckYaw": -2.2 * c1,
        "RShPitch": 21.0 * c1 - 2.0,
        "RShYaw": -5.0,
        "RShRoll": 8.0,
        "RElbow": 22.0 + 10.0 * max(0.0, c1),
        "LShPitch": -21.0 * c1 - 2.0,
        "LShYaw": 5.0,
        "LShRoll": -8.0,
        "LElbow": 22.0 + 10.0 * max(0.0, -c1),
        "LHipPitch": lh_p,
        "LHipYaw": -2.0,
        "LHipRoll": -3.8 + 1.2 * s1,
        "LKnee": lk,
        "LAnklePitch": la,
        "RHipPitch": rh_p,
        "RHipYaw": 2.0,
        "RHipRoll": 3.8 + 1.2 * s1,
        "RKnee": rk,
        "RAnklePitch": ra,
    }


def run_fwd_pose(u: float) -> dict:
    ph_l = u * math.pi * 2.0
    ph_r = ph_l + math.pi
    lh_p, lk, la = eval_forward_leg(ph_l, 42.0, 34.0, 16.0, 68.0, 22.0)
    rh_p, rk, ra = eval_forward_leg(ph_r, 42.0, 34.0, 16.0, 68.0, 22.0)
    c1 = math.cos(ph_l)
    s1 = math.sin(ph_l)
    # Brief aerial lift near peak stride split (cos^2 peaks at 0 and pi)
    aerial = 0.055 * (c1 * c1) ** 2
    return {
        "AutoGround": True,
        "TargetFloorY": 0.030 + aerial,
        "RootX": -0.05 * s1,
        "RootPitch": -5.8 + 1.6 * math.cos(2.0 * ph_l),
        "RootYaw": -8.8 * c1,
        "RootRoll": 3.2 * s1,
        "WaistPitch": -7.4 - 1.4 * math.cos(2.0 * ph_l),
        "WaistYaw": 12.5 * c1,
        "WaistRoll": -2.6 * s1,
        "NeckPitch": 10.5,
        "NeckYaw": -3.2 * c1,
        "RShPitch": 32.0 * c1 - 4.0,
        "RShYaw": -10.0 - 4.0 * max(0.0, c1),
        "RShRoll": 9.5,
        "RElbow": 64.0 + 16.0 * max(0.0, c1),
        "LShPitch": -32.0 * c1 - 4.0,
        "LShYaw": 10.0 + 4.0 * max(0.0, -c1),
        "LShRoll": -9.5,
        "LElbow": 64.0 + 16.0 * max(0.0, -c1),
        "LHipPitch": lh_p,
        "LHipYaw": -2.0,
        "LHipRoll": -3.6 + 1.4 * s1,
        "LKnee": lk,
        "LAnklePitch": la,
        "RHipPitch": rh_p,
        "RHipYaw": 2.0,
        "RHipRoll": 3.6 + 1.4 * s1,
        "RKnee": rk,
        "RAnklePitch": ra,
    }


def sprint_fwd_pose(u: float) -> dict:
    ph_l = u * math.pi * 2.0
    ph_r = ph_l + math.pi
    lh_p, lk, la = eval_forward_leg(ph_l, 56.0, 44.0, 18.0, 86.0, 26.0)
    rh_p, rk, ra = eval_forward_leg(ph_r, 56.0, 44.0, 18.0, 86.0, 26.0)
    c1 = math.cos(ph_l)
    s1 = math.sin(ph_l)
    aerial = 0.095 * (c1 * c1) ** 2
    return {
        "AutoGround": True,
        "TargetFloorY": 0.030 + aerial,
        "RootX": -0.055 * s1,
        "RootPitch": -10.2 + 2.0 * math.cos(2.0 * ph_l),
        "RootYaw": -11.5 * c1,
        "RootRoll": 4.0 * s1,
        "WaistPitch": -12.4 - 1.8 * math.cos(2.0 * ph_l),
        "WaistYaw": 16.0 * c1,
        "WaistRoll": -3.2 * s1,
        "NeckPitch": 17.5,
        "NeckYaw": -4.0 * c1,
        "RShPitch": 45.0 * c1 - 6.0,
        "RShYaw": -12.0 - 6.0 * max(0.0, c1),
        "RShRoll": 10.5,
        "RElbow": 74.0 + 18.0 * max(0.0, c1),
        "LShPitch": -45.0 * c1 - 6.0,
        "LShYaw": 12.0 + 6.0 * max(0.0, -c1),
        "LShRoll": -10.5,
        "LElbow": 74.0 + 18.0 * max(0.0, -c1),
        "LHipPitch": lh_p,
        "LHipYaw": -1.5,
        "LHipRoll": -3.4 + 1.6 * s1,
        "LKnee": lk,
        "LAnklePitch": la,
        "RHipPitch": rh_p,
        "RHipYaw": 1.5,
        "RHipRoll": 3.4 + 1.6 * s1,
        "RKnee": rk,
        "RAnklePitch": ra,
    }


def run_bwd_pose(u: float) -> dict:
    # True toe-first retro-run: swing occurs while leg reaches BACKWARD (s1 > 0)
    ph_l = u * math.pi * 2.0
    ph_r = ph_l + math.pi

    def retro_leg(ph: float):
        c1 = math.cos(ph)
        s1 = math.sin(ph)
        # c1 = +1: front push-back contact (+24 deg); c1 = -1: rear toe touch (-36 deg)
        hip_p = -6.0 + 30.0 * c1
        back_swing = max(0.0, s1) ** 1.25
        stance_flex = max(0.0, -s1) ** 1.3
        knee = -12.0 - 54.0 * back_swing - 16.0 * stance_flex
        ankle = -12.0 * max(0.0, -c1) + 8.0 * max(0.0, c1)
        return hip_p, knee, ankle

    lh_p, lk, la = retro_leg(ph_l)
    rh_p, rk, ra = retro_leg(ph_r)
    c1 = math.cos(ph_l)
    s1 = math.sin(ph_l)
    aerial = 0.040 * (c1 * c1) ** 2
    return {
        "AutoGround": True,
        "TargetFloorY": 0.030 + aerial,
        "RootX": 0.045 * s1,
        "RootPitch": -3.8 + 1.2 * math.cos(2.0 * ph_l),
        "RootYaw": -7.5 * c1,
        "RootRoll": -2.6 * s1,
        "WaistPitch": -5.6 - 1.0 * math.cos(2.0 * ph_l),
        "WaistYaw": 10.5 * c1,
        "WaistRoll": 2.2 * s1,
        "NeckPitch": 7.2,
        "NeckYaw": -2.5 * c1,
        "RShPitch": 24.0 * c1 + 4.0,
        "RShYaw": -10.0,
        "RShRoll": 9.5,
        "RElbow": 54.0 + 12.0 * max(0.0, c1),
        "LShPitch": -24.0 * c1 + 4.0,
        "LShYaw": 10.0,
        "LShRoll": -9.5,
        "LElbow": 54.0 + 12.0 * max(0.0, -c1),
        "LHipPitch": lh_p,
        "LHipYaw": -2.5,
        "LHipRoll": -4.2,
        "LKnee": lk,
        "LAnklePitch": la,
        "RHipPitch": rh_p,
        "RHipYaw": 2.5,
        "RHipRoll": 4.2,
        "RKnee": rk,
        "RAnklePitch": ra,
    }


def strafe_left_pose(u: float) -> dict:
    # Authentic ALS lateral cross-step left (-X): Left leg leads outward (-Roll), Right leg drives & crosses in front
    ph = u * math.pi * 2.0
    c1 = math.cos(ph)
    s1 = math.sin(ph)

    # Left leg (lead -X): swings out at ph=0 (-23 deg roll), pulls body left through ph=pi (-5 deg roll)
    l_swing = max(0.0, -s1) ** 1.3
    l_roll = -14.0 - 9.5 * c1
    l_pitch = 8.0 + 7.0 * l_swing - 4.0 * max(0.0, s1)
    l_knee = -16.0 - 38.0 * l_swing - 10.0 * max(0.0, s1)
    l_ank_p = 8.0 + 6.0 * l_swing

    # Right leg (cross-drive): pushes wide right at ph=0 (+17 deg roll), swings across front midline at ph=pi (-12 deg roll, +24 deg pitch)
    r_cross_swing = max(0.0, s1) ** 1.25
    r_roll = 2.5 + 15.0 * c1
    r_pitch = 4.0 + 21.0 * r_cross_swing - 6.0 * c1
    r_knee = -15.0 - 48.0 * r_cross_swing - 8.0 * max(0.0, -s1)
    r_ank_p = 9.0 + 5.0 * r_cross_swing

    aerial = 0.035 * (c1 * c1) ** 2
    return {
        "AutoGround": True,
        "TargetFloorY": 0.030 + aerial,
        "RootX": -0.05 * c1,
        "RootPitch": -4.2 + 1.0 * math.cos(2.0 * ph),
        "RootYaw": 7.5 * c1,
        "RootRoll": 3.5 + 2.0 * s1,
        "WaistPitch": -5.5,
        "WaistYaw": -8.5 * c1,
        "WaistRoll": 2.5 - 1.8 * s1,
        "NeckPitch": 7.5,
        "NeckYaw": 2.0 * c1,
        "RShPitch": 14.0 * r_cross_swing - 4.0,
        "RShYaw": -11.0,
        "RShRoll": 11.0 + 4.0 * max(0.0, c1),
        "RElbow": 50.0 + 12.0 * r_cross_swing,
        "LShPitch": 12.0 * l_swing - 2.0,
        "LShYaw": 9.0,
        "LShRoll": -12.0 - 4.0 * l_swing,
        "LElbow": 48.0 + 10.0 * l_swing,
        "LHipPitch": l_pitch,
        "LHipYaw": 4.0,
        "LHipRoll": l_roll,
        "LKnee": l_knee,
        "LAnklePitch": l_ank_p,
        "RHipPitch": r_pitch,
        "RHipYaw": 6.0 * r_cross_swing,
        "RHipRoll": r_roll,
        "RKnee": r_knee,
        "RAnklePitch": r_ank_p,
    }


def fall_loop_pose(u: float) -> dict:
    ph = u * math.pi * 2.0
    s1 = math.sin(ph)
    c1 = math.cos(ph)
    return {
        "AutoGround": False,
        "RootY": 0.14 + 0.03 * s1,
        "RootPitch": -6.0 + 1.8 * s1,
        "RootYaw": -5.0 + 2.0 * c1,
        "RootRoll": 1.8 * c1,
        "WaistPitch": -8.0 - 1.5 * s1,
        "WaistYaw": 5.0 - 2.0 * c1,
        "WaistRoll": -1.5 * c1,
        "NeckPitch": 11.0,
        "RShPitch": 14.0 + 5.0 * s1,
        "RShYaw": -8.0,
        "RShRoll": 24.0 + 3.0 * c1,
        "RElbow": 42.0 + 5.0 * s1,
        "LShPitch": 18.0 - 5.0 * s1,
        "LShYaw": 8.0,
        "LShRoll": -24.0 - 3.0 * c1,
        "LElbow": 38.0 - 5.0 * s1,
        "LHipPitch": 12.0 - 4.0 * s1,
        "LHipYaw": -4.0,
        "LHipRoll": -7.0,
        "LKnee": -30.0 - 5.0 * s1,
        "LAnklePitch": -6.0,
        "RHipPitch": 28.0 + 4.0 * s1,
        "RHipYaw": 5.0,
        "RHipRoll": 8.0,
        "RKnee": -54.0 + 5.0 * s1,
        "RAnklePitch": -4.0,
    }


def sample_periodic(duration_sec: float, fn) -> list[tuple[int, dict]]:
    total_frames = int(round(duration_sec * FPS))
    baked = []
    frame0_bones = eval_als_state(fn(0.0))
    for f in range(0, total_frames + 1):
        if f == 0 or f == total_frames:
            baked.append((f, frame0_bones))
        else:
            u = f / float(total_frames)
            baked.append((f, eval_als_state(fn(u))))
    return baked


def interp_dict(a: dict, b: dict, alpha: float) -> dict:
    keys = set(a.keys()) | set(b.keys())
    out = {}
    for k in keys:
        va = a.get(k, b.get(k))
        vb = b.get(k, a.get(k))
        if isinstance(va, bool) or isinstance(vb, bool):
            out[k] = vb if alpha >= 0.5 else va
        else:
            out[k] = lerp(float(va), float(vb), alpha)
    return out


def sample_stages(duration_sec: float, stages: list[tuple[float, dict, str]]) -> list[tuple[int, dict]]:
    total_frames = max(1, int(round(duration_sec * FPS)))
    end_t = stages[-1][0]
    baked = []
    for f in range(0, total_frames + 1):
        t = (f / float(total_frames)) * end_t
        if f == 0 or t <= stages[0][0]:
            st = stages[0][1]
        elif f == total_frames or t >= end_t:
            st = stages[-1][1]
        else:
            st = stages[-1][1]
            for i in range(len(stages) - 1):
                t0, s0, _ = stages[i]
                t1, s1, mode = stages[i + 1]
                if t0 <= t <= t1:
                    raw_u = (t - t0) / max(t1 - t0, 1e-5)
                    if mode == "snap_out":
                        alpha = ease_out_cubic(raw_u)
                    elif mode == "settle":
                        alpha = quintic(raw_u)
                    else:
                        alpha = smoothstep(raw_u)
                    st = interp_dict(s0, s1, alpha)
                    break
        baked.append((f, eval_als_state(st)))
    return baked


def build_batch4_als_specs() -> list[dict]:
    tracks: list[dict] = []

    def add_clip(key: str, dur: float, looped: bool, prio_tok: int, prio_name: str, fade_in: float, fade_out: float, markers, baked):
        tracks.append(
            {
                "key": key,
                "clip_name": key,
                "hand": "N",
                "duration": dur,
                "looped": looped,
                "priority_token": prio_tok,
                "priority_name": prio_name,
                "drives_lower": True,
                "weighted_bones": FULL_BODY_WEIGHTS,
                "fade_in": fade_in,
                "fade_out": fade_out,
                "has_recovery_tail": False,
                "markers": markers,
                "baked_bones": baked,
            }
        )

    idle0 = idle_pose(0.0)
    fall0 = fall_loop_pose(0.0)

    # 1-7: Cyclic ALS Ground Loops
    add_clip("ALS_Idle", 1.80, True, PRIO_IDLE, "Idle", 0.14, 0.16, [], sample_periodic(1.80, idle_pose))
    add_clip(
        "ALS_Walk_Fwd", 1.04, True, PRIO_MOVEMENT, "Movement", 0.12, 0.14,
        [(0.00, "FootStep", "L"), (0.52, "FootStep", "R")],
        sample_periodic(1.04, walk_fwd_pose),
    )
    add_clip(
        "ALS_Run_Fwd", 0.72, True, PRIO_MOVEMENT, "Movement", 0.10, 0.12,
        [(0.00, "FootStep", "L"), (0.36, "FootStep", "R")],
        sample_periodic(0.72, run_fwd_pose),
    )
    add_clip(
        "ALS_Run_Bwd", 0.76, True, PRIO_MOVEMENT, "Movement", 0.10, 0.12,
        [(0.00, "FootStep", "L"), (0.38, "FootStep", "R")],
        sample_periodic(0.76, run_bwd_pose),
    )
    add_clip(
        "ALS_Strafe_L", 0.74, True, PRIO_MOVEMENT, "Movement", 0.10, 0.12,
        [(0.00, "FootStep", "L"), (0.37, "FootStep", "R")],
        sample_periodic(0.74, strafe_left_pose),
    )
    add_clip(
        "ALS_Strafe_R", 0.74, True, PRIO_MOVEMENT, "Movement", 0.10, 0.12,
        [(0.00, "FootStep", "R"), (0.37, "FootStep", "L")],
        sample_periodic(0.74, lambda u: mirror_als_state_lr(strafe_left_pose(u))),
    )
    add_clip(
        "ALS_Sprint_Fwd", 0.58, True, PRIO_MOVEMENT, "Movement", 0.10, 0.12,
        [(0.00, "FootStep", "L"), (0.29, "FootStep", "R")],
        sample_periodic(0.58, sprint_fwd_pose),
    )

    # 8-9: ALS Turn-in-Place L90 & R90
    tip_l_step1 = dict(idle0, **{
        "RootX": 0.04, "RootPitch": -3.2, "RootYaw": 12.0, "RootRoll": -3.0,
        "WaistPitch": -4.0, "WaistYaw": 8.0, "NeckYaw": 6.0,
        "LHipPitch": 24.0, "LHipYaw": 14.0, "LHipRoll": -11.0, "LKnee": -44.0, "LAnklePitch": 8.0,
        "RHipPitch": -4.0, "RHipYaw": 2.0, "RHipRoll": 5.5, "RKnee": -16.0, "RAnklePitch": 14.0,
        "LShPitch": -10.0, "LShRoll": -13.0, "LElbow": 28.0,
        "RShPitch": 12.0, "RShRoll": 12.0, "RElbow": 26.0,
    })
    tip_l_step2 = dict(idle0, **{
        "RootX": -0.04, "RootPitch": -3.0, "RootYaw": -6.0, "RootRoll": 2.5,
        "WaistPitch": -3.5, "WaistYaw": 4.0, "NeckYaw": 2.0,
        "LHipPitch": 8.0, "LHipYaw": -2.0, "LHipRoll": -5.5, "LKnee": -17.0, "LAnklePitch": 9.0,
        "RHipPitch": 22.0, "RHipYaw": 10.0, "RHipRoll": 8.0, "RKnee": -40.0, "RAnklePitch": 7.0,
        "LShPitch": 8.0, "LShRoll": -11.0, "LElbow": 22.0,
        "RShPitch": -8.0, "RShRoll": 11.0, "RElbow": 24.0,
    })
    tip_l_stages = [
        (0.00, idle0, "snap_out"),
        (0.18, tip_l_step1, "snap_out"),
        (0.35, tip_l_step2, "smooth"),
        (0.52, idle0, "settle"),
    ]
    tip_r_stages = [
        (0.00, idle0, "snap_out"),
        (0.18, mirror_als_state_lr(tip_l_step1), "snap_out"),
        (0.35, mirror_als_state_lr(tip_l_step2), "smooth"),
        (0.52, idle0, "settle"),
    ]
    add_clip(
        "ALS_TurnInPlace_L90", 0.52, False, PRIO_MOVEMENT, "Movement", 0.06, 0.10,
        [(0.18, "FootStep", "L"), (0.36, "FootStep", "R")],
        sample_stages(0.52, tip_l_stages),
    )
    add_clip(
        "ALS_TurnInPlace_R90", 0.52, False, PRIO_MOVEMENT, "Movement", 0.06, 0.10,
        [(0.18, "FootStep", "R"), (0.36, "FootStep", "L")],
        sample_stages(0.52, tip_r_stages),
    )

    # 10: ALS_StopPlant (athletic split-stance braking absorption -> ALS_Idle)
    stop_entry = run_fwd_pose(0.0)
    stop_absorb = dict(idle0, **{
        "RootPitch": -7.5, "RootYaw": -9.0, "RootRoll": 2.5,
        "WaistPitch": -10.5, "WaistYaw": 11.0, "NeckPitch": 13.0,
        "LHipPitch": 34.0, "LHipYaw": -4.0, "LHipRoll": -6.0, "LKnee": -42.0, "LAnklePitch": 11.0,
        "RHipPitch": -22.0, "RHipYaw": 6.0, "RHipRoll": 6.0, "RKnee": -28.0, "RAnklePitch": 18.0,
        "RShPitch": 22.0, "RShRoll": 16.0, "RElbow": 46.0,
        "LShPitch": -16.0, "LShRoll": -16.0, "LElbow": 42.0,
    })
    stop_rebound = dict(idle0, **{
        "RootPitch": -2.5, "WaistPitch": -3.2, "NeckPitch": 4.0,
        "LHipPitch": 14.0, "LKnee": -20.0, "RHipPitch": -8.0, "RKnee": -15.0,
        "RShPitch": 4.0, "RShRoll": 11.0, "RElbow": 26.0,
        "LShPitch": -4.0, "LShRoll": -11.0, "LElbow": 24.0,
    })
    add_clip(
        "ALS_StopPlant", 0.42, False, PRIO_MOVEMENT, "Movement", 0.05, 0.12,
        [(0.11, "BrakePlant", "L")],
        sample_stages(0.42, [
            (0.00, stop_entry, "snap_out"),
            (0.12, stop_absorb, "snap_out"),
            (0.27, stop_rebound, "smooth"),
            (0.42, idle0, "settle"),
        ]),
    )

    # 11: ALS_JumpStart (crouch coil -> triple-extension launch -> ALS_FallLoop)
    jump_coil = dict(idle0, **{
        "AutoGround": True, "TargetFloorY": 0.030,
        "RootPitch": -10.0, "WaistPitch": -12.0, "NeckPitch": 14.0,
        "LHipPitch": 28.0, "LKnee": -48.0, "LAnklePitch": 18.0,
        "RHipPitch": 18.0, "RKnee": -44.0, "RAnklePitch": 22.0,
        "RShPitch": -22.0, "RShRoll": 14.0, "RElbow": 36.0,
        "LShPitch": -20.0, "LShRoll": -14.0, "LElbow": 36.0,
    })
    jump_launch = dict(fall0, **{
        "AutoGround": False, "RootY": 0.22,
        "RootPitch": -4.0, "WaistPitch": -6.0, "NeckPitch": 10.0,
        "LHipPitch": -12.0, "LKnee": -12.0, "LAnklePitch": -22.0,
        "RHipPitch": 36.0, "RKnee": -66.0, "RAnklePitch": 4.0,
        "RShPitch": 28.0, "RShRoll": 20.0, "RElbow": 48.0,
        "LShPitch": 24.0, "LShRoll": -20.0, "LElbow": 44.0,
    })
    add_clip(
        "ALS_JumpStart", 0.36, False, PRIO_MOVEMENT, "Movement", 0.04, 0.10,
        [(0.10, "JumpLaunch", "Up")],
        sample_stages(0.36, [
            (0.00, jump_coil, "snap_out"),
            (0.13, jump_launch, "snap_out"),
            (0.36, fall0, "smooth"),
        ]),
    )

    # 12: ALS_FallLoop
    add_clip("ALS_FallLoop", 0.80, True, PRIO_MOVEMENT, "Movement", 0.10, 0.10, [], sample_periodic(0.80, fall_loop_pose))

    # 13: ALS_Land (touchdown -> grounded shock compression -> ALS_Idle)
    land_touch = dict(fall0, **{"AutoGround": True, "TargetFloorY": 0.030})
    land_compress = dict(idle0, **{
        "AutoGround": True, "TargetFloorY": 0.030,
        "RootPitch": -12.0, "RootYaw": -6.0,
        "WaistPitch": -15.0, "WaistYaw": 7.0, "NeckPitch": 18.0,
        "LHipPitch": 36.0, "LHipRoll": -6.5, "LKnee": -58.0, "LAnklePitch": 20.0,
        "RHipPitch": 22.0, "RHipRoll": 6.5, "RKnee": -52.0, "RAnklePitch": 26.0,
        "RShPitch": 16.0, "RShRoll": 22.0, "RElbow": 44.0,
        "LShPitch": 14.0, "LShRoll": -22.0, "LElbow": 42.0,
    })
    add_clip(
        "ALS_Land", 0.36, False, PRIO_MOVEMENT, "Movement", 0.03, 0.12,
        [(0.06, "LandImpact", "Ground")],
        sample_stages(0.36, [
            (0.00, land_touch, "snap_out"),
            (0.11, land_compress, "snap_out"),
            (0.36, idle0, "settle"),
        ]),
    )

    return tracks


def build_real_r15_als_rig():
    rig_col = bpy.data.collections.new("R15Batch4AlsRig")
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
    mat_accent = pilot.make_mat("M_Accent", (0.82, 0.40, 0.12, 1.0), 0.42, 0.15)
    mat_limb = pilot.make_mat("M_Limb", (0.34, 0.37, 0.42, 1.0), 0.55, 0.10)
    mat_head = pilot.make_mat("M_Head", (0.76, 0.72, 0.66, 1.0), 0.48, 0.05)
    mat_visor = pilot.make_mat("M_Visor", (0.98, 0.45, 0.08, 1.0), 0.22, 0.35)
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
        ("RightUpperLeg", (0.84, 0.88, 1.08), (0.50, 0.0, 1.68), mat_accent),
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
    return rig_obj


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


def render_als_sheet(rig_obj, tiles_spec: list[tuple], cols: int, rows: int, out_path: str, cam_loc, cam_target):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 4
    tile_w, tile_h = 220, 220
    scene.render.resolution_x = tile_w
    scene.render.resolution_y = tile_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.get("PreviewWorldB4ALS") or bpy.data.worlds.new("PreviewWorldB4ALS")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.07, 0.08, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 1.0

    studio_col = bpy.data.collections.new("TempStudioB4ALS")
    scene.collection.children.link(studio_col)

    ground_mat = pilot.make_mat("GroundMatB4ALS", (0.15, 0.16, 0.19, 1.0), 0.85, 0.0)
    pilot.add_box_mesh("GroundPlaneB4ALS", (20.0, 20.0, 0.08), (0.0, 0.0, -0.04), ground_mat, studio_col)

    def add_area(name, loc, target, energy, size, color):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        studio_col.objects.link(lobj)
        lobj.location = Vector(loc)
        lobj.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    add_area("FrontKey", (5.2, 6.4, 6.8), cam_target, 940.0, 4.2, (1.0, 0.96, 0.92))
    add_area("SideFill", (-5.2, 4.8, 5.2), cam_target, 640.0, 3.8, (0.86, 0.92, 1.0))
    add_area("BackRim", (1.5, -5.5, 6.5), cam_target, 520.0, 3.8, (0.95, 0.88, 0.80))

    cam_data = bpy.data.cameras.new("StripCamB4ALS")
    cam_data.lens = 35.0
    cam_obj = bpy.data.objects.new("StripCamB4ALS", cam_data)
    studio_col.objects.link(cam_obj)
    cam_obj.location = Vector(cam_loc)
    cam_obj.rotation_euler = (Vector(cam_target) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    tiles = []
    for idx, (act, t_sec) in enumerate(tiles_spec[: cols * rows]):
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
    print(f"ALS_SHEET_SAVED | {os.path.basename(out_path)} ({out_w}x{out_h})")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = FPS

    rig_obj = build_real_r15_als_rig()
    tracks = build_batch4_als_specs()

    actions_by_name = {}
    exported_entries = []

    for tr in tracks:
        clip_name = tr["clip_name"]
        act = build_baked_action(rig_obj, clip_name, tr["baked_bones"])
        actions_by_name[clip_name] = act

        rbxmx_path = os.path.join(EXPORT_RBXMX_DIR, f"{clip_name}.rbxmx")
        fbx_path = os.path.join(EXPORT_FBX_DIR, f"{clip_name}.fbx")
        export_rbxmx_selective(rig_obj, act, tr, clip_name, rbxmx_path)
        pilot.export_fbx_clip(rig_obj, act, tr["duration"], fbx_path)

        exported_entries.append(
            {
                "key": tr["key"],
                "clipName": clip_name,
                "hand": tr["hand"],
                "rbxmx": os.path.relpath(rbxmx_path, SCRIPT_DIR).replace("\\", "/"),
                "duration": tr["duration"],
                "looped": tr["looped"],
                "priority": tr["priority_name"],
                "fadeIn": tr["fade_in"],
                "fadeOut": tr["fade_out"],
                "hasRecoveryTail": tr["has_recovery_tail"],
                "drivesLowerBody": tr["drives_lower"],
                "mirrorLR": False,
            }
        )

    specs_json = os.path.join(SCRIPT_DIR, "batch4_als_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)
    print(f"BATCH4_ALS_EXPORTED | unique={len(exported_entries)} tracks={len(exported_entries)}")

    render_als_sheet(
        rig_obj,
        [
            (actions_by_name["ALS_Idle"], 0.00),
            (actions_by_name["ALS_Walk_Fwd"], 0.00),
            (actions_by_name["ALS_Walk_Fwd"], 0.26),
            (actions_by_name["ALS_Run_Fwd"], 0.00),
            (actions_by_name["ALS_Run_Fwd"], 0.18),
            (actions_by_name["ALS_Sprint_Fwd"], 0.00),
            (actions_by_name["ALS_Sprint_Fwd"], 0.14),
            (actions_by_name["ALS_Run_Bwd"], 0.00),
            (actions_by_name["ALS_Strafe_L"], 0.00),
            (actions_by_name["ALS_Strafe_L"], 0.18),
            (actions_by_name["ALS_Strafe_R"], 0.00),
            (actions_by_name["ALS_Strafe_R"], 0.18),
        ],
        cols=4,
        rows=3,
        out_path=os.path.join(SCRIPT_DIR, "preview_b4_als_locomotion.png"),
        cam_loc=(5.0, 6.2, 3.8),
        cam_target=(0.0, 0.20, 2.55),
    )

    render_als_sheet(
        rig_obj,
        [
            (actions_by_name["ALS_TurnInPlace_L90"], 0.18),
            (actions_by_name["ALS_TurnInPlace_L90"], 0.35),
            (actions_by_name["ALS_TurnInPlace_R90"], 0.18),
            (actions_by_name["ALS_StopPlant"], 0.12),
            (actions_by_name["ALS_StopPlant"], 0.27),
            (actions_by_name["ALS_JumpStart"], 0.00),
            (actions_by_name["ALS_JumpStart"], 0.13),
            (actions_by_name["ALS_FallLoop"], 0.20),
            (actions_by_name["ALS_Land"], 0.11),
            (actions_by_name["ALS_Land"], 0.36),
            (actions_by_name["ALS_Idle"], 0.90),
            (actions_by_name["ALS_Sprint_Fwd"], 0.29),
        ],
        cols=4,
        rows=3,
        out_path=os.path.join(SCRIPT_DIR, "preview_b4_als_transitions.png"),
        cam_loc=(-4.8, 6.0, 3.8),
        cam_target=(0.0, 0.20, 2.55),
    )

    shutil.rmtree(FRAMES_TMP_DIR, ignore_errors=True)
    print("BATCH4_ALS_BUILD_DONE")


if __name__ == "__main__":
    main()
