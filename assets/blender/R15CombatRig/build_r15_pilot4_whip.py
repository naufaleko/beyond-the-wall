"""
Blender 5.0+ Headless Whip-Snap & Forearm Pronation Overhaul (4 Pilot Clips = 8 Tracks).

Fixes the vertical-candle blade bug and weak swing momentum by introducing:
  1. Anatomical radioulnar pronation/supination (split 45%/55% across LowerArm Y & Hand Y)
     BEFORE wrist ulnar flexion (Hand X), placing the 3-stud ScrapCleaverBlade flat in the
     true 25-35 deg diagonal or vertical cutting plane with sharp edge aligned to velocity.
  2. True Kinetic Chain Lag (Pelvis & Torso fire first -> Shoulder drives -> Elbow & Wrist
     snap through with radial-cock to ulnar-whip extension, zero early Bezier braking).
  3. Hybrid Character Feel (/grill-me locked):
     - FreeFlow_Slash_1/2/3: Heavy Dying Light Scrap-Brawler weight & wide follow-through
     - DuelAttack_Right_1: Crisp, controlled For Honor 28-deg diagonal cut & disciplined guard return
  4. Dual EEVEE Contact Sheets:
     - preview_whip_pilot4_tps.png   (Exact Roblox Studio behind-and-above 3rd-person camera!)
     - preview_whip_pilot4_front.png (3/4 front combat silhouette camera)
"""

import json
import math
import os
import sys
import xml.etree.ElementTree as ET
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_pilot_anims as pilot

EXPORT_RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")
EXPORT_FBX_DIR = os.path.join(SCRIPT_DIR, "fbx")
FRAMES_TMP_DIR = os.path.join(SCRIPT_DIR, "_tmp_frames_pilot4")
os.makedirs(EXPORT_RBXMX_DIR, exist_ok=True)
os.makedirs(EXPORT_FBX_DIR, exist_ok=True)
os.makedirs(FRAMES_TMP_DIR, exist_ok=True)

FPS = 60
PRIO_ACTION3 = 4
UPPER_ONLY = pilot.UPPER_BODY_ONLY_SET


# ---------------------------------------------------------------------------
# 1. Anatomical R15 Transform with Radioulnar Pronation/Supination + Wrist Whip
# ---------------------------------------------------------------------------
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


def rbx_forearm(elbow_flex_deg: float, pronation_yaw_deg: float) -> Matrix:
    """Flexes elbow around X, then twists radius/ulna shaft around Y."""
    return (
        Matrix.Rotation(math.radians(max(3.0, elbow_flex_deg)), 3, "X")
        @ Matrix.Rotation(math.radians(pronation_yaw_deg), 3, "Y")
    )


def rbx_wrist_whip(pronation_yaw_deg: float, ulnar_pitch_deg: float, roll_deg: float) -> Matrix:
    """Applies remaining forearm shaft twist around Y BEFORE ulnar/radial snap around X."""
    return (
        Matrix.Rotation(math.radians(pronation_yaw_deg), 3, "Y")
        @ Matrix.Rotation(math.radians(ulnar_pitch_deg), 3, "X")
        @ Matrix.Rotation(math.radians(roll_deg), 3, "Z")
    )


def pose_to_bone_transforms_whip(k: dict) -> dict[str, tuple[Vector, Quaternion]]:
    out: dict[str, tuple[Vector, Quaternion]] = {}

    def put(name: str, rot3: Matrix, loc=(0.0, 0.0, 0.0)):
        out[name] = (Vector(loc), rot3.to_quaternion().normalized())

    r_twist = k.get("RWristYaw", 0.0)
    l_twist = k.get("LWristYaw", 0.0)

    put("HumanoidRootPart", Matrix.Identity(3))
    put(
        "LowerTorso",
        rbx_angles(k.get("RootPitch", 0.0), k.get("RootYaw", 0.0), k.get("RootRoll", 0.0)),
        (k.get("RootX", 0.0), k.get("RootY", 0.0), k.get("RootZ", 0.0)),
    )
    put("UpperTorso", rbx_angles(k.get("WaistPitch", 0.0), k.get("WaistYaw", 0.0), k.get("WaistRoll", 0.0)))
    put("Head", rbx_angles(k.get("NeckPitch", 0.0), k.get("NeckYaw", 0.0), k.get("NeckRoll", 0.0)))

    put("RightUpperArm", rbx_shoulder(k.get("RShPitch", 0.0), k.get("RShYaw", 0.0), k.get("RShRoll", 0.0)))
    put("RightLowerArm", rbx_forearm(k.get("RElbow", 18.0), r_twist * 0.45))
    put("RightHand", rbx_wrist_whip(r_twist * 0.55, k.get("RWristPitch", 0.0), k.get("RWristRoll", 0.0)))

    put("LeftUpperArm", rbx_shoulder(k.get("LShPitch", 0.0), k.get("LShYaw", 0.0), k.get("LShRoll", 0.0)))
    put("LeftLowerArm", rbx_forearm(k.get("LElbow", 18.0), l_twist * 0.45))
    put("LeftHand", rbx_wrist_whip(l_twist * 0.55, k.get("LWristPitch", 0.0), k.get("LWristRoll", 0.0)))

    l_hip_roll = k.get("LHipRoll", 0.0)
    r_hip_roll = k.get("RHipRoll", 0.0)
    put("LeftUpperLeg", rbx_angles(k.get("LHipPitch", 0.0), k.get("LHipYaw", 0.0), l_hip_roll))
    put("LeftLowerLeg", rbx_angles(min(-2.0, k.get("LKnee", -8.0)), 0.0, 0.0))
    put("LeftFoot", rbx_angles(k.get("LAnklePitch", 0.0), 0.0, -l_hip_roll * 0.5))

    put("RightUpperLeg", rbx_angles(k.get("RHipPitch", 0.0), k.get("RHipYaw", 0.0), r_hip_roll))
    put("RightLowerLeg", rbx_angles(min(-2.0, k.get("RKnee", -8.0)), 0.0, 0.0))
    put("RightFoot", rbx_angles(k.get("RAnklePitch", 0.0), 0.0, -r_hip_roll * 0.5))

    return out


# ---------------------------------------------------------------------------
# 2. Kinetic-Chain Whip Curve Baker (60fps Dense Sampling -> Zero Bezier Braking)
# ---------------------------------------------------------------------------
TORSO_KEYS = {"RootX", "RootY", "RootZ", "RootPitch", "RootYaw", "RootRoll", "WaistPitch", "WaistYaw", "WaistRoll", "NeckPitch", "NeckYaw", "NeckRoll"}
SHOULDER_KEYS = {"RShPitch", "RShYaw", "RShRoll", "LShPitch", "LShYaw", "LShRoll"}
DISTAL_KEYS = {"RElbow", "RWristPitch", "RWristYaw", "RWristRoll", "LElbow", "LWristPitch", "LWristYaw", "LWristRoll"}


def clamp01(x: float) -> float:
    return max(0.0, min(1.0, x))


def quintic(x: float) -> float:
    t = clamp01(x)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


def ease_coil(x: float) -> float:
    """Smooth load into coiled chamber with taut tension at the peak."""
    t = clamp01(x)
    return t * t * (3.0 - 2.0 * t)


def ease_whip(x: float, power: float) -> float:
    """Readable, high-momentum whip curve: crosses center at ~50% time with peak snap speed."""
    t = clamp01(x) ** power
    # Blends aggressive power-launch with smooth impact punch (no early stall, no 2-frame teleport)
    smooth = t * t * (3.0 - 2.0 * t)
    fast = 1.0 - (1.0 - t) ** 1.65
    return 0.45 * smooth + 0.55 * fast


def lerp_scalar(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def eval_3point(v0: float, v_mid: float, v1: float, u: float) -> float:
    """Quadratic rational-free C1 curve passing cleanly through v_mid at u = 0.50."""
    # Quadratic Bezier control point P_c chosen so B(0.5) == v_mid: 0.25*v0 + 0.5*Pc + 0.25*v1 = v_mid
    pc = 2.0 * v_mid - 0.5 * (v0 + v1)
    om = 1.0 - u
    return om * om * v0 + 2.0 * om * u * pc + u * u * v1


def p(base: dict, **overrides) -> dict:
    d = dict(base)
    d.update(overrides)
    return d


def sample_kinetic_whip_clip(
    duration: float,
    start_pose: dict,
    coil_pose: dict,
    mid_pose: dict,
    impact_pose: dict,
    hold_pose: dict,
    end_pose: dict,
    t_coil: float,
    t_impact: float,
    t_hold: float,
) -> list[tuple[int, dict]]:
    """
    Evaluates every single 60fps frame with true proximal-to-distal kinetic chain lag:
      - Pelvis/Torso fires first (power = 0.72)
      - Shoulder drives right behind (power = 0.92)
      - Elbow + Forearm Pronation + Wrist Whip snaps explosively through mid_pose (power = 1.18)
    """
    all_keys = set(start_pose) | set(coil_pose) | set(mid_pose) | set(impact_pose) | set(hold_pose) | set(end_pose)
    total_frames = int(round(duration * FPS))
    baked: list[tuple[int, dict]] = []

    for f_idx in range(total_frames + 1):
        t = f_idx / float(FPS)
        pose: dict[str, float] = {}

        if t <= t_coil:
            u = ease_coil(t / max(1e-4, t_coil))
            for k in all_keys:
                pose[k] = lerp_scalar(start_pose.get(k, 0.0), coil_pose.get(k, 0.0), u)
        elif t <= t_impact:
            raw = clamp01((t - t_coil) / max(1e-4, (t_impact - t_coil)))
            u_torso = ease_whip(raw, 0.70)
            u_sh = ease_whip(raw, 0.92)
            u_dist = ease_whip(raw, 1.16)
            u_other = quintic(raw)
            for k in all_keys:
                v0 = coil_pose.get(k, 0.0)
                vm = mid_pose.get(k, 0.5 * (v0 + impact_pose.get(k, 0.0)))
                v1 = impact_pose.get(k, 0.0)
                if k in TORSO_KEYS:
                    u = u_torso
                elif k in SHOULDER_KEYS:
                    u = u_sh
                elif k in DISTAL_KEYS:
                    u = u_dist
                else:
                    u = u_other
                pose[k] = eval_3point(v0, vm, v1, u)
        elif t <= t_hold:
            u = quintic((t - t_impact) / max(1e-4, (t_hold - t_impact)))
            for k in all_keys:
                pose[k] = lerp_scalar(impact_pose.get(k, 0.0), hold_pose.get(k, 0.0), u)
        else:
            u = quintic((t - t_hold) / max(1e-4, (duration - t_hold)))
            for k in all_keys:
                pose[k] = lerp_scalar(hold_pose.get(k, 0.0), end_pose.get(k, 0.0), u)

        baked.append((f_idx, pose))
    return baked


def build_baked_action(rig_obj, action_name: str, baked_frames: list[tuple[int, dict]], mirrored: bool = False):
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
    for frame, raw_pose in baked_frames:
        pose_dict = pilot.mirror_pose_dict_lr(raw_pose) if mirrored else raw_pose
        bone_xforms = pose_to_bone_transforms_whip(pose_dict)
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


# ---------------------------------------------------------------------------
# 3. Anchor Stances & 4 Pilot Whip-Snap Clip Definitions
# ---------------------------------------------------------------------------
FREEFLOW_IDLE = {
    "RootY": -0.06, "RootZ": 0.0, "RootPitch": -4, "RootYaw": -12, "RootRoll": 0,
    "WaistPitch": -4, "WaistYaw": -10, "WaistRoll": 0,
    "NeckPitch": -4, "NeckYaw": 18,
    "RShPitch": 32, "RShYaw": -16, "RShRoll": 16, "RElbow": 38, "RWristYaw": -18, "RWristPitch": -14, "RWristRoll": -6,
    "LShPitch": 24, "LShYaw": 10, "LShRoll": -14, "LElbow": 42, "LWristYaw": 0, "LWristPitch": 0, "LWristRoll": 4,
    "LHipPitch": 14, "LHipYaw": -6, "LHipRoll": -8, "LKnee": -18, "LAnklePitch": 8,
    "RHipPitch": -8, "RHipYaw": 8, "RHipRoll": 8, "RKnee": -14, "RAnklePitch": 10,
}

GUARD_RIGHT = {
    "RootY": -0.06, "RootZ": 0.02, "RootPitch": -4, "RootYaw": -14, "RootRoll": -2,
    "WaistPitch": -4, "WaistYaw": -12, "WaistRoll": -2,
    "NeckPitch": -4, "NeckYaw": 22,
    "RShPitch": 56, "RShYaw": -24, "RShRoll": 18, "RElbow": 50, "RWristYaw": -14, "RWristPitch": 4, "RWristRoll": -10,
    "LShPitch": 36, "LShYaw": 18, "LShRoll": -16, "LElbow": 56, "LWristYaw": 0, "LWristPitch": 0, "LWristRoll": 8,
    "LHipPitch": 16, "LHipYaw": -8, "LHipRoll": -10, "LKnee": -22, "LAnklePitch": 10,
    "RHipPitch": -10, "RHipYaw": 12, "RHipRoll": 10, "RKnee": -16, "RAnklePitch": 12,
}


def build_pilot4_specs() -> list[dict]:
    specs = []

    # 1. FreeFlow_Slash_1 (0.54s): Heavy Dying Light 28-deg Forehand Diagonal (Wide Right-High -> Chest Cut -> Wide Left-Low)
    ff1_frames = sample_kinetic_whip_clip(
        duration=0.54,
        start_pose=FREEFLOW_IDLE,
        coil_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.16, RootZ=0.18, RootPitch=6, RootYaw=-32, RootRoll=-6,
            WaistPitch=8, WaistYaw=-30, WaistRoll=-6, NeckPitch=-6, NeckYaw=50,
            RShPitch=94, RShYaw=-62, RShRoll=54, RElbow=32, RWristYaw=-62, RWristPitch=-8, RWristRoll=14,
            LShPitch=48, LShYaw=28, LShRoll=-22, LElbow=54,
        ),
        mid_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.20, RootZ=-0.22, RootPitch=-10, RootYaw=2, RootRoll=4,
            WaistPitch=-12, WaistYaw=6, WaistRoll=5, NeckPitch=4, NeckYaw=-8,
            RShPitch=82, RShYaw=-4, RShRoll=-6, RElbow=8, RWristYaw=-66, RWristPitch=-48, RWristRoll=-8,
            LShPitch=14, LShYaw=-16, LShRoll=-30, LElbow=44,
        ),
        impact_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.24, RootZ=-0.34, RootPitch=-14, RootYaw=30, RootRoll=8,
            WaistPitch=-14, WaistYaw=28, WaistRoll=8, NeckPitch=6, NeckYaw=-46,
            RShPitch=66, RShYaw=54, RShRoll=-24, RElbow=14, RWristYaw=-72, RWristPitch=-46, RWristRoll=-16,
            LShPitch=-24, LShYaw=-30, LShRoll=-36, LElbow=36,
        ),
        hold_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.22, RootZ=-0.28, RootPitch=-12, RootYaw=24, RootRoll=6,
            WaistPitch=-12, WaistYaw=22, WaistRoll=6, NeckPitch=4, NeckYaw=-36,
            RShPitch=60, RShYaw=38, RShRoll=-18, RElbow=18, RWristYaw=-62, RWristPitch=-46, RWristRoll=-10,
            LShPitch=-18, LShYaw=-24, LShRoll=-30, LElbow=40,
        ),
        end_pose=FREEFLOW_IDLE,
        t_coil=0.14,
        t_impact=0.31,
        t_hold=0.40,
    )
    specs.append(
        {
            "key": "FreeFlow_Slash_1",
            "duration": 0.54,
            "looped": False,
            "priority_token": PRIO_ACTION3,
            "priority_name": "Action3",
            "mirror_lr": True,
            "upper_only": True,
            "fade_in": 0.05,
            "fade_out": 0.12,
            "has_recovery_tail": False,
            "markers": [(0.14, "WhipStart", "FF_1"), (0.31, "Impact", "FF_1")],
            "baked_frames": ff1_frames,
        }
    )

    # 2. FreeFlow_Slash_2 (0.54s): Heavy Dying Light 26-deg Backhand Rip (Wide Left-Low -> Chest Cut -> Wide Right-High)
    ff2_start = p(
        FREEFLOW_IDLE,
        RootY=-0.22, RootZ=-0.16, RootPitch=-10, RootYaw=22, RootRoll=5,
        WaistPitch=-10, WaistYaw=20, WaistRoll=5, NeckYaw=-32,
        RShPitch=60, RShYaw=38, RShRoll=-18, RElbow=22, RWristYaw=-40, RWristPitch=-44, RWristRoll=-8,
    )
    ff2_frames = sample_kinetic_whip_clip(
        duration=0.54,
        start_pose=ff2_start,
        coil_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.24, RootZ=0.14, RootPitch=-10, RootYaw=30, RootRoll=6,
            WaistPitch=-10, WaistYaw=28, WaistRoll=6, NeckPitch=-4, NeckYaw=-46,
            RShPitch=58, RShYaw=48, RShRoll=-22, RElbow=34, RWristYaw=68, RWristPitch=-44, RWristRoll=-10,
            LShPitch=-14, LShYaw=-28, LShRoll=-32, LElbow=38,
        ),
        mid_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.18, RootZ=-0.24, RootPitch=-8, RootYaw=-2, RootRoll=-3,
            WaistPitch=-8, WaistYaw=-6, WaistRoll=-4, NeckPitch=4, NeckYaw=8,
            RShPitch=80, RShYaw=2, RShRoll=12, RElbow=8, RWristYaw=74, RWristPitch=-52, RWristRoll=8,
            LShPitch=36, LShYaw=18, LShRoll=-18, LElbow=46,
        ),
        impact_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.14, RootZ=-0.32, RootPitch=-6, RootYaw=-28, RootRoll=-8,
            WaistPitch=-4, WaistYaw=-26, WaistRoll=-8, NeckPitch=4, NeckYaw=44,
            RShPitch=94, RShYaw=-48, RShRoll=34, RElbow=12, RWristYaw=78, RWristPitch=-56, RWristRoll=14,
            LShPitch=52, LShYaw=30, LShRoll=-14, LElbow=50,
        ),
        hold_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.14, RootZ=-0.24, RootPitch=-6, RootYaw=-24, RootRoll=-6,
            WaistPitch=-4, WaistYaw=-22, WaistRoll=-6, NeckYaw=36,
            RShPitch=86, RShYaw=-40, RShRoll=28, RElbow=18, RWristYaw=66, RWristPitch=-48, RWristRoll=10,
            LShPitch=46, LShYaw=24, LShRoll=-14, LElbow=48,
        ),
        end_pose=FREEFLOW_IDLE,
        t_coil=0.14,
        t_impact=0.31,
        t_hold=0.40,
    )
    specs.append(
        {
            "key": "FreeFlow_Slash_2",
            "duration": 0.54,
            "looped": False,
            "priority_token": PRIO_ACTION3,
            "priority_name": "Action3",
            "mirror_lr": True,
            "upper_only": True,
            "fade_in": 0.05,
            "fade_out": 0.12,
            "has_recovery_tail": False,
            "markers": [(0.14, "WhipStart", "FF_2"), (0.31, "Impact", "FF_2")],
            "baked_frames": ff2_frames,
        }
    )

    # 3. FreeFlow_Slash_3 (0.64s): Heavy Dying Light Overhead Skull-Splitter (-45 deg Deep Below-Waist Chop, 100% Floor-Safe!)
    ff3_frames = sample_kinetic_whip_clip(
        duration=0.64,
        start_pose=FREEFLOW_IDLE,
        coil_pose=p(
            FREEFLOW_IDLE,
            RootY=0.06, RootZ=0.22, RootPitch=12, RootYaw=-16, RootRoll=-4,
            WaistPitch=14, WaistYaw=-14, WaistRoll=-4, NeckPitch=-12, NeckYaw=24,
            RShPitch=138, RShYaw=-18, RShRoll=24, RElbow=24, RWristYaw=-10, RWristPitch=-20, RWristRoll=8,
            LShPitch=66, LShYaw=26, LShRoll=-18, LElbow=58,
        ),
        mid_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.14, RootZ=-0.22, RootPitch=-12, RootYaw=4, RootRoll=2,
            WaistPitch=-14, WaistYaw=6, WaistRoll=2, NeckPitch=8, NeckYaw=-8,
            RShPitch=88, RShYaw=2, RShRoll=-4, RElbow=8, RWristYaw=-12, RWristPitch=-52, RWristRoll=0,
            LShPitch=12, LShYaw=-16, LShRoll=-30, LElbow=44,
        ),
        impact_pose=p(
            FREEFLOW_IDLE,
            RootY=0.06, RootZ=-0.24, RootPitch=-14, RootYaw=16, RootRoll=5,
            WaistPitch=-14, WaistYaw=16, WaistRoll=5, NeckPitch=10, NeckYaw=-24,
            RShPitch=57, RShYaw=16, RShRoll=-8, RElbow=16, RWristYaw=-14, RWristPitch=-102, RWristRoll=-4,
            LShPitch=-28, LShYaw=-28, LShRoll=-36, LElbow=34,
        ),
        hold_pose=p(
            FREEFLOW_IDLE,
            RootY=0.00, RootZ=-0.22, RootPitch=-12, RootYaw=14, RootRoll=4,
            WaistPitch=-12, WaistYaw=14, WaistRoll=4, NeckPitch=8, NeckYaw=-20,
            RShPitch=55, RShYaw=14, RShRoll=-6, RElbow=20, RWristYaw=-12, RWristPitch=-86, RWristRoll=-4,
            LShPitch=-22, LShYaw=-24, LShRoll=-32, LElbow=38,
        ),
        end_pose=FREEFLOW_IDLE,
        t_coil=0.20,
        t_impact=0.38,
        t_hold=0.49,
    )
    specs.append(
        {
            "key": "FreeFlow_Slash_3",
            "duration": 0.64,
            "looped": False,
            "priority_token": PRIO_ACTION3,
            "priority_name": "Action3",
            "mirror_lr": True,
            "upper_only": True,
            "fade_in": 0.05,
            "fade_out": 0.14,
            "has_recovery_tail": False,
            "markers": [(0.20, "WhipStart", "FF_3"), (0.38, "Impact", "FF_3")],
            "baked_frames": ff3_frames,
        }
    )

    # 4. DuelAttack_Right_1 (0.90s = 0.64s Light Strike + 0.26s Calm Recovery Tail):
    #    Controlled For Honor Warden/Raider 28-deg Forehand Diagonal Cleave!
    duel_r1_frames = sample_kinetic_whip_clip(
        duration=0.90,
        start_pose=GUARD_RIGHT,
        coil_pose=p(
            GUARD_RIGHT,
            RootY=-0.12, RootZ=0.16, RootPitch=6, RootYaw=-28, RootRoll=-5,
            WaistPitch=6, WaistYaw=-26, WaistRoll=-5, NeckPitch=-4, NeckYaw=46,
            RShPitch=92, RShYaw=-58, RShRoll=52, RElbow=32, RWristYaw=-60, RWristPitch=-8, RWristRoll=12,
            LShPitch=50, LShYaw=30, LShRoll=-22, LElbow=64,
        ),
        mid_pose=p(
            GUARD_RIGHT,
            RootY=-0.16, RootZ=-0.20, RootPitch=-8, RootYaw=4, RootRoll=4,
            WaistPitch=-10, WaistYaw=8, WaistRoll=5, NeckPitch=4, NeckYaw=-8,
            RShPitch=82, RShYaw=-4, RShRoll=-6, RElbow=8, RWristYaw=-64, RWristPitch=-48, RWristRoll=-8,
            LShPitch=18, LShYaw=-14, LShRoll=-28, LElbow=50,
        ),
        impact_pose=p(
            GUARD_RIGHT,
            RootY=-0.18, RootZ=-0.28, RootPitch=-12, RootYaw=28, RootRoll=6,
            WaistPitch=-12, WaistYaw=26, WaistRoll=6, NeckPitch=6, NeckYaw=-42,
            RShPitch=68, RShYaw=52, RShRoll=-22, RElbow=14, RWristYaw=-70, RWristPitch=-46, RWristRoll=-14,
            LShPitch=-18, LShYaw=-26, LShRoll=-32, LElbow=44,
        ),
        hold_pose=p(
            GUARD_RIGHT,
            RootY=-0.16, RootZ=-0.24, RootPitch=-10, RootYaw=24, RootRoll=5,
            WaistPitch=-10, WaistYaw=22, WaistRoll=5, NeckPitch=4, NeckYaw=-36,
            RShPitch=62, RShYaw=42, RShRoll=-18, RElbow=18, RWristYaw=-60, RWristPitch=-46, RWristRoll=-10,
            LShPitch=-14, LShYaw=-22, LShRoll=-28, LElbow=46,
        ),
        end_pose=GUARD_RIGHT,
        t_coil=0.37,
        t_impact=0.56,
        t_hold=0.64,
    )
    specs.append(
        {
            "key": "DuelAttack_Right_1",
            "duration": 0.90,
            "looped": False,
            "priority_token": PRIO_ACTION3,
            "priority_name": "Action3",
            "mirror_lr": True,
            "upper_only": True,
            "fade_in": 0.06,
            "fade_out": 0.14,
            "has_recovery_tail": True,
            "markers": [
                (0.37, "WhipStart", "Right_1"),
                (0.50, "VisualImpact", "Right_1"),
                (0.58, "Impact", "Right_1"),
            ],
            "baked_frames": duel_r1_frames,
        }
    )

    return specs


def export_rbxmx_dense(rig_obj, action, spec: dict, clip_name: str, out_path: str):
    scene = bpy.context.scene
    rig_obj.animation_data.action = action
    if len(action.slots) > 0:
        rig_obj.animation_data.action_slot = action.slots[0]

    duration_sec = spec["duration"]
    total_frames = int(round(duration_sec * FPS))
    # Full 60fps export on attack clips so fast whip acceleration & wrist snap never lose apex sharpness!
    sorted_frames = list(range(0, total_frames + 1))

    marker_by_frame: dict[int, list[tuple[str, str]]] = {}
    for m_time, m_name, m_val in spec["markers"]:
        mf = max(0, min(total_frames, int(round(m_time * FPS))))
        marker_by_frame.setdefault(mf, []).append((m_name, m_val))

    allowed = UPPER_ONLY if spec["upper_only"] else None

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

    for f_idx in sorted_frames:
        scene.frame_set(f_idx)
        bpy.context.view_layer.update()
        t_sec = f_idx / float(FPS)

        ref_counter[0] += 1
        kf = ET.SubElement(ks, "Item", {"class": "Keyframe", "referent": f"RBX{ref_counter[0]}"})
        kf_props = ET.SubElement(kf, "Properties")
        ET.SubElement(kf_props, "string", {"name": "Name"}).text = f"KF_{f_idx}"
        ET.SubElement(kf_props, "float", {"name": "Time"}).text = f"{t_sec:.6f}"
        kf_props_tags = ET.SubElement(kf_props, "BinaryString", {"name": "Tags"})
        kf_props_tags.text = ""

        for m_name, m_val in marker_by_frame.get(f_idx, []):
            ref_counter[0] += 1
            km = ET.SubElement(kf, "Item", {"class": "KeyframeMarker", "referent": f"RBX{ref_counter[0]}"})
            km_props = ET.SubElement(km, "Properties")
            ET.SubElement(km_props, "string", {"name": "Name"}).text = m_name
            ET.SubElement(km_props, "string", {"name": "Value"}).text = m_val
            ET.SubElement(km_props, "BinaryString", {"name": "Tags"}).text = ""

        pilot.build_pose_xml(kf, "HumanoidRootPart", rig_obj, allowed, ref_counter)

    ET.indent(root, space="\t")
    ET.ElementTree(root).write(out_path, encoding="utf-8", xml_declaration=False)
    print(f"RBXMX_60FPS | {os.path.basename(out_path)} frames={len(sorted_frames)} dur={duration_sec:.2f}s")


def render_grid_sheet(rig_obj, tiles_spec: list[tuple], cols: int, rows: int, out_path: str, cam_loc, cam_target):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 16
    tile_w, tile_h = 380, 380
    scene.render.resolution_x = tile_w
    scene.render.resolution_y = tile_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.get("PreviewWorld") or bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.07, 0.08, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 1.0

    studio_col = bpy.data.collections.new("TempStudioPilot4")
    scene.collection.children.link(studio_col)

    ground_mat = pilot.make_mat("GroundMatP4", (0.16, 0.17, 0.20, 1.0), 0.85, 0.0)
    pilot.add_box_mesh("GroundPlaneP4", (24.0, 24.0, 0.08), (0.0, 0.0, -0.04), ground_mat, studio_col)
    # Reference enemy target bar at Y = +3.2 studs ahead (just like the grey bar in Studio video!)
    bar_mat = pilot.make_mat("TargetBarP4", (0.68, 0.70, 0.74, 1.0), 0.60, 0.0)
    pilot.add_box_mesh("TargetBarRef", (7.0, 1.2, 0.35), (0.0, 3.2, 1.60), bar_mat, studio_col)

    def add_area(name, loc, target, energy, size, color):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        studio_col.objects.link(lobj)
        lobj.location = Vector(loc)
        lobj.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    add_area("Key", (5.5, -6.5, 8.5), cam_target, 950.0, 4.5, (1.0, 0.96, 0.90))
    add_area("FrontKey", (5.5, 6.5, 7.5), cam_target, 800.0, 4.5, (0.95, 0.96, 1.0))
    add_area("Rim", (-6.0, 0.0, 6.5), cam_target, 650.0, 4.0, (0.76, 0.88, 1.0))

    cam_data = bpy.data.cameras.new("StripCamP4")
    cam_data.lens = 34.0
    cam_obj = bpy.data.objects.new("StripCamP4", cam_data)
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

    pad = 8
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
    print(f"SHEET_SAVED | {os.path.basename(out_path)} ({out_w}x{out_h})")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = FPS

    rig_obj, _, _, _ = pilot.build_r15_rig()
    specs = build_pilot4_specs()

    actions_by_name = {}
    exported_entries = []

    for spec in specs:
        key = spec["key"]
        for clip_name, mirrored, hand_tag in [(f"{key}_R", False, "R"), (f"{key}_L", True, "L")]:
            act = build_baked_action(rig_obj, clip_name, spec["baked_frames"], mirrored=mirrored)
            actions_by_name[clip_name] = act
            rbxmx_path = os.path.join(EXPORT_RBXMX_DIR, f"{clip_name}.rbxmx")
            fbx_path = os.path.join(EXPORT_FBX_DIR, f"{clip_name}.fbx")
            export_rbxmx_dense(rig_obj, act, spec, clip_name, rbxmx_path)
            pilot.export_fbx_clip(rig_obj, act, spec["duration"], fbx_path)
            exported_entries.append(
                {
                    "key": key,
                    "clipName": clip_name,
                    "hand": hand_tag,
                    "rbxmx": os.path.relpath(rbxmx_path, SCRIPT_DIR).replace("\\", "/"),
                    "duration": spec["duration"],
                    "looped": spec["looped"],
                    "priority": spec["priority_name"],
                    "fadeIn": spec["fade_in"],
                    "fadeOut": spec["fade_out"],
                    "hasRecoveryTail": spec["has_recovery_tail"],
                    "drivesLowerBody": not spec["upper_only"],
                    "mirrorLR": spec["mirror_lr"],
                }
            )

    specs_json = os.path.join(SCRIPT_DIR, "pilot4_whip_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)

    # 4 rows (Slash_1, Slash_2, Slash_3, DuelAttack_Right_1) x 3 columns (Coil, Mid-Whip, Impact)
    grid_samples = [
        (actions_by_name["FreeFlow_Slash_1_R"], 0.14),
        (actions_by_name["FreeFlow_Slash_1_R"], 0.22),
        (actions_by_name["FreeFlow_Slash_1_R"], 0.30),
        (actions_by_name["FreeFlow_Slash_2_R"], 0.14),
        (actions_by_name["FreeFlow_Slash_2_R"], 0.22),
        (actions_by_name["FreeFlow_Slash_2_R"], 0.30),
        (actions_by_name["FreeFlow_Slash_3_R"], 0.20),
        (actions_by_name["FreeFlow_Slash_3_R"], 0.29),
        (actions_by_name["FreeFlow_Slash_3_R"], 0.38),
        (actions_by_name["DuelAttack_Right_1_R"], 0.37),
        (actions_by_name["DuelAttack_Right_1_R"], 0.45),
        (actions_by_name["DuelAttack_Right_1_R"], 0.54),
    ]

    # Sheet 1: Exact Roblox Studio Third-Person Behind-and-Above Camera (matching user's video!)
    render_grid_sheet(
        rig_obj,
        grid_samples,
        cols=3,
        rows=4,
        out_path=os.path.join(SCRIPT_DIR, "preview_whip_pilot4_tps.png"),
        cam_loc=(0.35, -6.8, 5.9),
        cam_target=(0.0, 1.35, 2.35),
    )

    # Sheet 2: 3/4 Front-Right Combat Camera to verify forward reach & face clearance
    render_grid_sheet(
        rig_obj,
        grid_samples,
        cols=3,
        rows=4,
        out_path=os.path.join(SCRIPT_DIR, "preview_whip_pilot4_front.png"),
        cam_loc=(5.4, 6.2, 3.8),
        cam_target=(0.0, 0.65, 2.35),
    )

    blend_path = os.path.join(SCRIPT_DIR, "R15Pilot4Whip.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("PILOT4_WHIP_BUILD_DONE:", blend_path)


if __name__ == "__main__":
    main()
