"""
Blender 5.2.1 LTS headless R15 Combat Rig & Phase 1 Pilot Animation Generator.

Produces:
  1. Master Blender 5.2 R15 rig (15 Roblox R15 bones with exact axis identity to Roblox CFrame)
     mounted with the real ScrapCleaverBlade.glb at exact RightGripAttachment * Tool.Grip:Inverse().
  2. Two Scrap-Brawler 1-Hand pilot animations @ 60fps with smooth Blender Bezier F-Curves,
     automatically mirrored for Right (_R) and Left (_L) handedness (4 clips total):
       - Finisher_BladeDecap_R / Finisher_BladeDecap_L (1.24s, full-body crouch cleave, markers WhipStart @ 0.50s, DecapImpact @ 0.64s)
       - DuelAttack_Right_1_R  / DuelAttack_Right_1_L  (0.90s = 0.64s strike + 0.26s calm tail, upper-body + pelvis so Roblox Motion Blending drives legs naturally, markers WhipStart @ 0.37s, VisualImpact @ 0.50s, Impact @ 0.58s)
  3. Exports for every clip:
       - <Name>.rbxmx  (Roblox KeyframeSequence XML with Pose tree & KeyframeMarkers for Open Cloud Animation upload)
       - <Name>.fbx    (Backup FBX ready for 1-click Roblox Animation Editor import)
  4. R15CombatRig.blend (editable Blender 5.2 project containing all 4 Actions)
  5. Contact-sheet EEVEE studio renders:
       - preview_decap_strip.png       (6 key frames of Finisher_BladeDecap_R with downed victim reference)
       - preview_duel_right_strip.png  (6 key frames of DuelAttack_Right_1_R)
"""

import math
import os
import xml.etree.ElementTree as ET
import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
CLEAVER_GLB = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "ScrapCleaverBlade", "ScrapCleaverBlade.glb"))
CLEAVER_ALBEDO = os.path.normpath(
    os.path.join(SCRIPT_DIR, "..", "ScrapCleaverBlade", "textures", "ScrapCleaverBlade_Albedo.png")
)
EXPORT_RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")
EXPORT_FBX_DIR = os.path.join(SCRIPT_DIR, "fbx")
FRAMES_TMP_DIR = os.path.join(SCRIPT_DIR, "_tmp_frames")

os.makedirs(EXPORT_RBXMX_DIR, exist_ok=True)
os.makedirs(EXPORT_FBX_DIR, exist_ok=True)
os.makedirs(FRAMES_TMP_DIR, exist_ok=True)

FPS = 60


# ---------------------------------------------------------------------------
# 1. Exact Roblox R15 Skeleton Hierarchy & Proportions (1 Blender unit = 1 stud)
#    Every bone points along World +Z with roll = 0 so Bone Local Frame is:
#      +X = Right, +Y = Up (+Z world), +Z = Backward (-Y world)
#    which is 100% identical to Roblox Character / Pose.CFrame local space!
# ---------------------------------------------------------------------------
R15_BONES = [
    # (name, parent_name, joint_pivot_world_xyz_blender)
    ("HumanoidRootPart", None, (0.0, 0.0, 3.00)),
    ("LowerTorso", "HumanoidRootPart", (0.0, 0.0, 2.35)),
    ("UpperTorso", "LowerTorso", (0.0, 0.0, 2.65)),
    ("Head", "UpperTorso", (0.0, 0.0, 4.20)),
    ("RightUpperArm", "UpperTorso", (1.32, 0.0, 3.92)),
    ("RightLowerArm", "RightUpperArm", (1.32, 0.0, 2.95)),
    ("RightHand", "RightLowerArm", (1.32, 0.0, 2.18)),
    ("LeftUpperArm", "UpperTorso", (-1.32, 0.0, 3.92)),
    ("LeftLowerArm", "LeftUpperArm", (-1.32, 0.0, 2.95)),
    ("LeftHand", "LeftLowerArm", (-1.32, 0.0, 2.18)),
    ("RightUpperLeg", "LowerTorso", (0.50, 0.0, 2.22)),
    ("RightLowerLeg", "RightUpperLeg", (0.50, 0.0, 1.15)),
    ("RightFoot", "RightLowerLeg", (0.50, 0.0, 0.28)),
    ("LeftUpperLeg", "LowerTorso", (-0.50, 0.0, 2.22)),
    ("LeftLowerLeg", "LeftUpperLeg", (-0.50, 0.0, 1.15)),
    ("LeftFoot", "LeftLowerLeg", (-0.50, 0.0, 0.28)),
]

R15_CHILDREN: dict[str, list[str]] = {name: [] for name, _, _ in R15_BONES}
for _name, _parent, _ in R15_BONES:
    if _parent is not None:
        R15_CHILDREN[_parent].append(_name)

UPPER_BODY_ONLY_SET = {
    "HumanoidRootPart",
    "LowerTorso",
    "UpperTorso",
    "Head",
    "RightUpperArm",
    "RightLowerArm",
    "RightHand",
    "LeftUpperArm",
    "LeftLowerArm",
    "LeftHand",
}


# ---------------------------------------------------------------------------
# 2. Rotation Helpers (Matching Roblox CFrame.Angles & Verified R15 Signs)
# ---------------------------------------------------------------------------
def rbx_angles(rx_deg: float, ry_deg: float, rz_deg: float) -> Matrix:
    """Matches Roblox CFrame.Angles(rx, ry, rz) = Rx(rx) @ Ry(ry) @ Rz(rz)."""
    return (
        Matrix.Rotation(math.radians(rx_deg), 3, "X")
        @ Matrix.Rotation(math.radians(ry_deg), 3, "Y")
        @ Matrix.Rotation(math.radians(rz_deg), 3, "Z")
    )


def rbx_shoulder(pitch_deg: float, yaw_deg: float, roll_deg: float) -> Matrix:
    """Matches verified ProceduralActionAnim: CFrame.Angles(0, yaw, roll) * CFrame.Angles(pitch, 0, 0)."""
    return (
        Matrix.Rotation(math.radians(yaw_deg), 3, "Y")
        @ Matrix.Rotation(math.radians(roll_deg), 3, "Z")
        @ Matrix.Rotation(math.radians(pitch_deg), 3, "X")
    )


def pose_to_bone_transforms(k: dict) -> dict[str, tuple[Vector, Quaternion]]:
    """
    Convert compact anatomical pose dictionary (degrees + studs in Roblox local space)
    into per-bone (location_vec, rotation_quat) in Bone Local Frame (identical to Roblox space).
    """
    out: dict[str, tuple[Vector, Quaternion]] = {}

    def put(name: str, rot3: Matrix, loc=(0.0, 0.0, 0.0)):
        out[name] = (Vector(loc), rot3.to_quaternion().normalized())

    put("HumanoidRootPart", Matrix.Identity(3))
    put(
        "LowerTorso",
        rbx_angles(k.get("RootPitch", 0.0), k.get("RootYaw", 0.0), k.get("RootRoll", 0.0)),
        (k.get("RootX", 0.0), k.get("RootY", 0.0), k.get("RootZ", 0.0)),
    )
    put(
        "UpperTorso",
        rbx_angles(k.get("WaistPitch", 0.0), k.get("WaistYaw", 0.0), k.get("WaistRoll", 0.0)),
    )
    put(
        "Head",
        rbx_angles(k.get("NeckPitch", 0.0), k.get("NeckYaw", 0.0), k.get("NeckRoll", 0.0)),
    )
    put(
        "RightUpperArm",
        rbx_shoulder(k.get("RShPitch", 0.0), k.get("RShYaw", 0.0), k.get("RShRoll", 0.0)),
    )
    put("RightLowerArm", rbx_angles(max(3.0, k.get("RElbow", 18.0)), 0.0, 0.0))
    put(
        "RightHand",
        rbx_angles(k.get("RWristPitch", 0.0), k.get("RWristYaw", 0.0), k.get("RWristRoll", 0.0)),
    )
    put(
        "LeftUpperArm",
        rbx_shoulder(k.get("LShPitch", 0.0), k.get("LShYaw", 0.0), k.get("LShRoll", 0.0)),
    )
    put("LeftLowerArm", rbx_angles(max(3.0, k.get("LElbow", 18.0)), 0.0, 0.0))
    put(
        "LeftHand",
        rbx_angles(k.get("LWristPitch", 0.0), k.get("LWristYaw", 0.0), k.get("LWristRoll", 0.0)),
    )

    l_hip_roll = k.get("LHipRoll", 0.0)
    r_hip_roll = k.get("RHipRoll", 0.0)
    put("LeftUpperLeg", rbx_angles(k.get("LHipPitch", 0.0), k.get("LHipYaw", 0.0), l_hip_roll))
    put("LeftLowerLeg", rbx_angles(min(-2.0, k.get("LKnee", -8.0)), 0.0, 0.0))
    put("LeftFoot", rbx_angles(k.get("LAnklePitch", 0.0), 0.0, -l_hip_roll * 0.5))

    put("RightUpperLeg", rbx_angles(k.get("RHipPitch", 0.0), k.get("RHipYaw", 0.0), r_hip_roll))
    put("RightLowerLeg", rbx_angles(min(-2.0, k.get("RKnee", -8.0)), 0.0, 0.0))
    put("RightFoot", rbx_angles(k.get("RAnklePitch", 0.0), 0.0, -r_hip_roll * 0.5))

    return out


def mirror_pose_dict_lr(k: dict) -> dict:
    """Exact anatomical Left <-> Right mirror preserving pitch & Y/Z while inverting X, Yaw, Roll."""
    return {
        "RootX": -k.get("RootX", 0.0),
        "RootY": k.get("RootY", 0.0),
        "RootZ": k.get("RootZ", 0.0),
        "RootPitch": k.get("RootPitch", 0.0),
        "RootYaw": -k.get("RootYaw", 0.0),
        "RootRoll": -k.get("RootRoll", 0.0),
        "WaistPitch": k.get("WaistPitch", 0.0),
        "WaistYaw": -k.get("WaistYaw", 0.0),
        "WaistRoll": -k.get("WaistRoll", 0.0),
        "NeckPitch": k.get("NeckPitch", 0.0),
        "NeckYaw": -k.get("NeckYaw", 0.0),
        "NeckRoll": -k.get("NeckRoll", 0.0),
        "RShPitch": k.get("LShPitch", 0.0),
        "RShYaw": -k.get("LShYaw", 0.0),
        "RShRoll": -k.get("LShRoll", 0.0),
        "RElbow": k.get("LElbow", 18.0),
        "RWristPitch": k.get("LWristPitch", 0.0),
        "RWristYaw": -k.get("LWristYaw", 0.0),
        "RWristRoll": -k.get("LWristRoll", 0.0),
        "LShPitch": k.get("RShPitch", 0.0),
        "LShYaw": -k.get("RShYaw", 0.0),
        "LShRoll": -k.get("RShRoll", 0.0),
        "LElbow": k.get("RElbow", 18.0),
        "LWristPitch": k.get("RWristPitch", 0.0),
        "LWristYaw": -k.get("RWristYaw", 0.0),
        "LWristRoll": -k.get("RWristRoll", 0.0),
        "LHipPitch": k.get("RHipPitch", 0.0),
        "LHipYaw": -k.get("RHipYaw", 0.0),
        "LHipRoll": -k.get("RHipRoll", 0.0),
        "LKnee": k.get("RKnee", -8.0),
        "LAnklePitch": k.get("RAnklePitch", 0.0),
        "RHipPitch": k.get("LHipPitch", 0.0),
        "RHipYaw": -k.get("LHipYaw", 0.0),
        "RHipRoll": -k.get("LHipRoll", 0.0),
        "RKnee": k.get("LKnee", -8.0),
        "RAnklePitch": k.get("LAnklePitch", 0.0),
    }


# ---------------------------------------------------------------------------
# 3. Pilot Choreography Keyframes (Scrap-Brawler 1-Hand: Dying Light / Centurion)
# ---------------------------------------------------------------------------
# Clip 1: Finisher_BladeDecap (1.24s = 74 frames @ 60fps, Decap @ 0.64s, WhipStart @ 0.50s)
DECAP_KEYFRAMES = [
    # 0.00s (f0): Seamless predator stance arrival next to downed victim's neck
    (
        0.00,
        "AUTO_CLAMPED",
        {
            "RootY": -0.14, "RootZ": 0.04, "RootPitch": -10, "RootYaw": -16, "RootRoll": -4,
            "WaistPitch": -10, "WaistYaw": -14, "WaistRoll": -4,
            "NeckPitch": -28, "NeckYaw": 22,
            "RShPitch": 36, "RShYaw": -24, "RShRoll": 22, "RElbow": 42, "RWristPitch": 14, "RWristRoll": -10,
            "LShPitch": 28, "LShYaw": 14, "LShRoll": -18, "LElbow": 42, "LWristPitch": 0, "LWristRoll": 0,
            "LHipPitch": 22, "LHipYaw": -8, "LHipRoll": -10, "LKnee": -30, "LAnklePitch": 12,
            "RHipPitch": -8, "RHipYaw": 12, "RHipRoll": 10, "RKnee": -22, "RAnklePitch": 14,
        },
    ),
    # 0.24s (f14): Wide menacing Scrap-Brawler right-back swing (blade flares UP & OUT right-back, 100% clear of head!)
    (
        0.24,
        "AUTO_CLAMPED",
        {
            "RootY": -0.26, "RootZ": 0.14, "RootPitch": -10, "RootYaw": -32, "RootRoll": -6,
            "WaistPitch": -10, "WaistYaw": -28, "WaistRoll": -6,
            "NeckPitch": -32, "NeckYaw": 46,
            "RShPitch": 64, "RShYaw": -56, "RShRoll": 56, "RElbow": 30, "RWristPitch": 14, "RWristRoll": 12,
            "LShPitch": 44, "LShYaw": 24, "LShRoll": -26, "LElbow": 50, "LWristPitch": -6, "LWristRoll": 10,
            "LHipPitch": 30, "LHipYaw": -12, "LHipRoll": -14, "LKnee": -42, "LAnklePitch": 16,
            "RHipPitch": -14, "RHipYaw": 16, "RHipRoll": 14, "RKnee": -30, "RAnklePitch": 20,
        },
    ),
    # 0.48s (f29): Peak coiled execution poise right before WhipStart (0.50s) - blade poised high-right outside body!
    (
        0.48,
        "AUTO_CLAMPED",
        {
            "RootY": -0.34, "RootZ": 0.18, "RootPitch": -12, "RootYaw": -38, "RootRoll": -8,
            "WaistPitch": -10, "WaistYaw": -34, "WaistRoll": -8,
            "NeckPitch": -34, "NeckYaw": 54,
            "RShPitch": 74, "RShYaw": -64, "RShRoll": 64, "RElbow": 34, "RWristPitch": 18, "RWristRoll": 14,
            "LShPitch": 52, "LShYaw": 28, "LShRoll": -30, "LElbow": 54, "LWristPitch": -8, "LWristRoll": 12,
            "LHipPitch": 36, "LHipYaw": -14, "LHipRoll": -16, "LKnee": -50, "LAnklePitch": 20,
            "RHipPitch": -18, "RHipYaw": 20, "RHipRoll": 16, "RKnee": -36, "RAnklePitch": 24,
        },
    ),
    # 0.57s (f34): Explosive low Mid-Apex ground-cutting whip slicing cleanly across neck plane (feet planted!)
    (
        0.57,
        "FREE",
        {
            "RootY": -0.54, "RootZ": -0.14, "RootPitch": -20, "RootYaw": 4, "RootRoll": 6,
            "WaistPitch": -18, "WaistYaw": 8, "WaistRoll": 6,
            "NeckPitch": -24, "NeckYaw": -6,
            "RShPitch": 64, "RShYaw": -4, "RShRoll": 24, "RElbow": 16, "RWristPitch": -22, "RWristRoll": 26,
            "LShPitch": 16, "LShYaw": -14, "LShRoll": -34, "LElbow": 46, "LWristPitch": 0, "LWristRoll": 0,
            "LHipPitch": 52, "LHipYaw": -10, "LHipRoll": -16, "LKnee": -66, "LAnklePitch": 22,
            "RHipPitch": 6, "RHipYaw": 14, "RHipRoll": 16, "RKnee": -54, "RAnklePitch": 32,
        },
    ),
    # 0.64s (f38): DecapImpact follow-through crunch (arm clear outside chest, full cleaver visible left-low!)
    (
        0.64,
        "AUTO_CLAMPED",
        {
            "RootY": -0.58, "RootZ": -0.20, "RootPitch": -22, "RootYaw": 34, "RootRoll": 8,
            "WaistPitch": -18, "WaistYaw": 30, "WaistRoll": 8,
            "NeckPitch": -22, "NeckYaw": -40,
            "RShPitch": 48, "RShYaw": 32, "RShRoll": 12, "RElbow": 20, "RWristPitch": -32, "RWristRoll": 34,
            "LShPitch": -24, "LShYaw": -28, "LShRoll": -36, "LElbow": 42, "LWristPitch": 10, "LWristRoll": -14,
            "LHipPitch": 56, "LHipYaw": -12, "LHipRoll": -18, "LKnee": -70, "LAnklePitch": 24,
            "RHipPitch": 8, "RHipYaw": 16, "RHipRoll": 18, "RKnee": -58, "RAnklePitch": 34,
        },
    ),
    # 0.86s (f52): Brutal weighted crunch hold (slight settling sink, zero premature rebound)
    (
        0.86,
        "AUTO_CLAMPED",
        {
            "RootY": -0.56, "RootZ": -0.18, "RootPitch": -20, "RootYaw": 30, "RootRoll": 6,
            "WaistPitch": -16, "WaistYaw": 26, "WaistRoll": 6,
            "NeckPitch": -24, "NeckYaw": -36,
            "RShPitch": 44, "RShYaw": 28, "RShRoll": 12, "RElbow": 26, "RWristPitch": -28, "RWristRoll": 28,
            "LShPitch": -16, "LShYaw": -24, "LShRoll": -30, "LElbow": 46, "LWristPitch": 6, "LWristRoll": -8,
            "LHipPitch": 54, "LHipYaw": -10, "LHipRoll": -18, "LKnee": -68, "LAnklePitch": 22,
            "RHipPitch": 6, "RHipYaw": 14, "RHipRoll": 18, "RKnee": -56, "RAnklePitch": 32,
        },
    ),
    # 1.06s (f64): Heavy rising pull-out lifting the cleaver cleanly up
    (
        1.06,
        "AUTO_CLAMPED",
        {
            "RootY": -0.26, "RootZ": -0.06, "RootPitch": -10, "RootYaw": 8, "RootRoll": 2,
            "WaistPitch": -8, "WaistYaw": 6, "WaistRoll": 2,
            "NeckPitch": -16, "NeckYaw": -10,
            "RShPitch": 36, "RShYaw": 6, "RShRoll": 18, "RElbow": 44, "RWristPitch": -8, "RWristRoll": 6,
            "LShPitch": 14, "LShYaw": 6, "LShRoll": -16, "LElbow": 42, "LWristPitch": 0, "LWristRoll": 0,
            "LHipPitch": 28, "LHipYaw": -8, "LHipRoll": -12, "LKnee": -38, "LAnklePitch": 14,
            "RHipPitch": 0, "RHipYaw": 10, "RHipRoll": 12, "RKnee": -28, "RAnklePitch": 16,
        },
    ),
    # 1.24s (f74): Composed Scrap-Brawler standing guard ready for smooth Motion Blending fade-out
    (
        1.24,
        "AUTO_CLAMPED",
        {
            "RootY": -0.06, "RootZ": 0.0, "RootPitch": -4, "RootYaw": -10, "RootRoll": 0,
            "WaistPitch": -4, "WaistYaw": -8, "WaistRoll": 0,
            "NeckPitch": -8, "NeckYaw": 12,
            "RShPitch": 28, "RShYaw": -14, "RShRoll": 14, "RElbow": 40, "RWristPitch": 4, "RWristRoll": -6,
            "LShPitch": 22, "LShYaw": 10, "LShRoll": -14, "LElbow": 38, "LWristPitch": 0, "LWristRoll": 0,
            "LHipPitch": 14, "LHipYaw": -6, "LHipRoll": -8, "LKnee": -18, "LAnklePitch": 8,
            "RHipPitch": -6, "RHipYaw": 8, "RHipRoll": 8, "RKnee": -14, "RAnklePitch": 10,
        },
    ),
]

DECAP_MARKERS = [
    (0.50, "WhipStart", "BladeDecap"),
    (0.64, "DecapImpact", "Decap"),
]

# Clip 2: DuelAttack_Right_1 (0.90s = 0.64s Light strike + 0.26s calm tail = 54 frames @ 60fps)
# WhipStart @ 0.37s, VisualImpact @ 0.50s (0.78*0.64), Impact @ 0.58s (0.90*0.64)
DUEL_RIGHT_1_KEYFRAMES = [
    # 0.00s (f0): Right Guard ready stance
    (
        0.00,
        "AUTO_CLAMPED",
        {
            "RootY": -0.06, "RootZ": 0.02, "RootPitch": -4, "RootYaw": -14, "RootRoll": -2,
            "WaistPitch": -4, "WaistYaw": -12, "WaistRoll": -2,
            "NeckPitch": -4, "NeckYaw": 22,
            "RShPitch": 56, "RShYaw": -24, "RShRoll": 18, "RElbow": 50, "RWristPitch": 10, "RWristRoll": -14,
            "LShPitch": 36, "LShYaw": 18, "LShRoll": -16, "LElbow": 56, "LWristPitch": 0, "LWristRoll": 8,
            "LHipPitch": 16, "LHipYaw": -8, "LHipRoll": -10, "LKnee": -22, "LAnklePitch": 10,
            "RHipPitch": -10, "RHipYaw": 12, "RHipRoll": 10, "RKnee": -16, "RAnklePitch": 12,
        },
    ),
    # 0.18s (f11): Wide readable outside-right Scrap-Brawler chamber telegraph (blade flares UP & OUT right!)
    (
        0.18,
        "AUTO_CLAMPED",
        {
            "RootY": -0.10, "RootZ": 0.14, "RootPitch": 4, "RootYaw": -26, "RootRoll": -5,
            "WaistPitch": 4, "WaistYaw": -24, "WaistRoll": -5,
            "NeckPitch": -4, "NeckYaw": 42,
            "RShPitch": 62, "RShYaw": -54, "RShRoll": 52, "RElbow": 32, "RWristPitch": 14, "RWristRoll": 10,
            "LShPitch": 46, "LShYaw": 26, "LShRoll": -20, "LElbow": 62, "LWristPitch": -4, "LWristRoll": 12,
            "LHipPitch": 22, "LHipYaw": -10, "LHipRoll": -12, "LKnee": -28, "LAnklePitch": 12,
            "RHipPitch": -14, "RHipYaw": 16, "RHipRoll": 12, "RKnee": -24, "RAnklePitch": 16,
        },
    ),
    # 0.37s (f22): Peak coiled load + WhipStart marker (bold right-side silhouette, 100% clear of head!)
    (
        0.37,
        "AUTO_CLAMPED",
        {
            "RootY": -0.14, "RootZ": 0.18, "RootPitch": 6, "RootYaw": -32, "RootRoll": -6,
            "WaistPitch": 6, "WaistYaw": -30, "WaistRoll": -6,
            "NeckPitch": -4, "NeckYaw": 50,
            "RShPitch": 72, "RShYaw": -62, "RShRoll": 60, "RElbow": 36, "RWristPitch": 18, "RWristRoll": 12,
            "LShPitch": 52, "LShYaw": 32, "LShRoll": -24, "LElbow": 68, "LWristPitch": -6, "LWristRoll": 14,
            "LHipPitch": 26, "LHipYaw": -12, "LHipRoll": -14, "LKnee": -34, "LAnklePitch": 14,
            "RHipPitch": -16, "RHipYaw": 18, "RHipRoll": 14, "RKnee": -28, "RAnklePitch": 18,
        },
    ),
    # 0.44s (f26): Mid-Apex explosive outside diagonal whip (wide reach, zero chest clip!)
    (
        0.44,
        "FREE",
        {
            "RootY": -0.18, "RootZ": -0.18, "RootPitch": -10, "RootYaw": 4, "RootRoll": 4,
            "WaistPitch": -10, "WaistYaw": 8, "WaistRoll": 6,
            "NeckPitch": 4, "NeckYaw": -8,
            "RShPitch": 80, "RShYaw": -6, "RShRoll": 26, "RElbow": 16, "RWristPitch": -14, "RWristRoll": 16,
            "LShPitch": 22, "LShYaw": -12, "LShRoll": -28, "LElbow": 52, "LWristPitch": 0, "LWristRoll": 0,
            "LHipPitch": 34, "LHipYaw": -8, "LHipRoll": -14, "LKnee": -42, "LAnklePitch": 16,
            "RHipPitch": -6, "RHipYaw": 10, "RHipRoll": 14, "RKnee": -30, "RAnklePitch": 20,
        },
    ),
    # 0.50s (f30): VisualImpact (cleaver cuts cleanly across opponent center-left guard, clear of torso!)
    (
        0.50,
        "AUTO_CLAMPED",
        {
            "RootY": -0.18, "RootZ": -0.22, "RootPitch": -12, "RootYaw": 24, "RootRoll": 6,
            "WaistPitch": -12, "WaistYaw": 24, "WaistRoll": 6,
            "NeckPitch": 4, "NeckYaw": -38,
            "RShPitch": 56, "RShYaw": 28, "RShRoll": 14, "RElbow": 22, "RWristPitch": -30, "RWristRoll": 26,
            "LShPitch": -14, "LShYaw": -24, "LShRoll": -32, "LElbow": 48, "LWristPitch": 8, "LWristRoll": -12,
            "LHipPitch": 36, "LHipYaw": -10, "LHipRoll": -14, "LKnee": -44, "LAnklePitch": 18,
            "RHipPitch": -4, "RHipYaw": 12, "RHipRoll": 14, "RKnee": -32, "RAnklePitch": 22,
        },
    ),
    # 0.58s (f35): Impact hold (server ImpactRatio = 0.90 -> HitStop freezes killer outside follow-through!)
    (
        0.58,
        "AUTO_CLAMPED",
        {
            "RootY": -0.16, "RootZ": -0.20, "RootPitch": -10, "RootYaw": 28, "RootRoll": 6,
            "WaistPitch": -10, "WaistYaw": 26, "WaistRoll": 6,
            "NeckPitch": 2, "NeckYaw": -42,
            "RShPitch": 48, "RShYaw": 32, "RShRoll": 14, "RElbow": 26, "RWristPitch": -34, "RWristRoll": 30,
            "LShPitch": -20, "LShYaw": -28, "LShRoll": -34, "LElbow": 46, "LWristPitch": 10, "LWristRoll": -14,
            "LHipPitch": 34, "LHipYaw": -10, "LHipRoll": -14, "LKnee": -42, "LAnklePitch": 16,
            "RHipPitch": -6, "RHipYaw": 12, "RHipRoll": 14, "RKnee": -30, "RAnklePitch": 20,
        },
    ),
    # 0.74s (f44): Calm weighted draw-back out of follow-through
    (
        0.74,
        "AUTO_CLAMPED",
        {
            "RootY": -0.10, "RootZ": -0.06, "RootPitch": -6, "RootYaw": 6, "RootRoll": 2,
            "WaistPitch": -6, "WaistYaw": 4, "WaistRoll": 2,
            "NeckPitch": -2, "NeckYaw": -8,
            "RShPitch": 48, "RShYaw": 2, "RShRoll": 16, "RElbow": 44, "RWristPitch": -8, "RWristRoll": 6,
            "LShPitch": 18, "LShYaw": 4, "LShRoll": -18, "LElbow": 50, "LWristPitch": 0, "LWristRoll": 0,
            "LHipPitch": 22, "LHipYaw": -8, "LHipRoll": -10, "LKnee": -28, "LAnklePitch": 12,
            "RHipPitch": -8, "RHipYaw": 10, "RHipRoll": 10, "RKnee": -20, "RAnklePitch": 14,
        },
    ),
    # 0.90s (f54): Calm settle back into Right Guard (seamless Motion Blending to Idle/Guard/Combo)
    (
        0.90,
        "AUTO_CLAMPED",
        {
            "RootY": -0.06, "RootZ": 0.02, "RootPitch": -4, "RootYaw": -14, "RootRoll": -2,
            "WaistPitch": -4, "WaistYaw": -12, "WaistRoll": -2,
            "NeckPitch": -4, "NeckYaw": 22,
            "RShPitch": 56, "RShYaw": -24, "RShRoll": 18, "RElbow": 50, "RWristPitch": 10, "RWristRoll": -14,
            "LShPitch": 36, "LShYaw": 18, "LShRoll": -16, "LElbow": 56, "LWristPitch": 0, "LWristRoll": 8,
            "LHipPitch": 16, "LHipYaw": -8, "LHipRoll": -10, "LKnee": -22, "LAnklePitch": 10,
            "RHipPitch": -10, "RHipYaw": 12, "RHipRoll": 10, "RKnee": -16, "RAnklePitch": 12,
        },
    ),
]

DUEL_RIGHT_1_MARKERS = [
    (0.37, "WhipStart", "Right_1"),
    (0.50, "VisualImpact", "Right_1"),
    (0.58, "Impact", "Right_1"),
]


# ---------------------------------------------------------------------------
# 4. Build Stylized R15 Armature + Mannequin Meshes + Real ScrapCleaverBlade
# ---------------------------------------------------------------------------
def make_mat(name: str, rgba, roughness: float = 0.55, metallic: float = 0.05):
    mat = bpy.data.materials.new(name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def add_box_mesh(name: str, size_xyz, center_world, mat, col):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size_xyz
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(size_xyz) * 0.11, segments=2, affect="EDGES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(center_world)
    obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj


def attach_to_bone_world_exact(obj, rig_obj, bone_name: str):
    """Parent obj to rig_obj's bone preserving obj's exact world transform (zero head/tail offset)."""
    bpy.context.view_layer.update()
    world_mat = obj.matrix_world.copy()
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    rig_obj.select_set(True)
    bpy.context.view_layer.objects.active = rig_obj
    rig_obj.data.bones.active = rig_obj.data.bones[bone_name]
    bpy.ops.object.parent_set(type="BONE_RELATIVE")
    obj.matrix_world = world_mat
    bpy.context.view_layer.update()


def build_r15_rig():
    rig_col = bpy.data.collections.new("R15CombatRig")
    bpy.context.scene.collection.children.link(rig_col)

    arm_data = bpy.data.armatures.new("R15Rig")
    rig_obj = bpy.data.objects.new("R15Rig", arm_data)
    rig_col.objects.link(rig_obj)
    bpy.context.view_layer.objects.active = rig_obj
    rig_obj.select_set(True)

    bpy.ops.object.mode_set(mode="EDIT")
    edit_map = {}
    for name, parent_name, pivot in R15_BONES:
        eb = arm_data.edit_bones.new(name)
        eb.head = Vector(pivot)
        # All bones point strictly +Z with roll=0 -> Bone Local Frame == Roblox CFrame Space!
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

    # Stylized readable mannequin blocks so silhouette, facing & limb joints read clearly in renders
    mat_armor = make_mat("Mannequin_Armor", (0.20, 0.24, 0.30, 1.0), 0.45, 0.20)
    mat_accent = make_mat("Mannequin_Accent", (0.68, 0.38, 0.16, 1.0), 0.42, 0.15)
    mat_limb = make_mat("Mannequin_Limb", (0.34, 0.37, 0.42, 1.0), 0.55, 0.10)
    mat_head = make_mat("Mannequin_Head", (0.76, 0.72, 0.66, 1.0), 0.48, 0.05)
    mat_visor = make_mat("Mannequin_Visor", (0.95, 0.62, 0.18, 1.0), 0.25, 0.35)
    mat_boot = make_mat("Mannequin_Boot", (0.12, 0.12, 0.14, 1.0), 0.62, 0.12)

    limb_specs = [
        ("LowerTorso", (1.84, 0.94, 0.48), (0.0, 0.0, 2.44), mat_boot),
        ("UpperTorso", (1.96, 1.00, 1.48), (0.0, 0.0, 3.44), mat_armor),
        ("Head", (1.10, 1.10, 1.14), (0.0, 0.0, 4.78), mat_head),
        ("RightUpperArm", (0.72, 0.72, 1.06), (1.32, 0.0, 3.44), mat_accent),
        ("RightLowerArm", (0.64, 0.64, 0.88), (1.32, 0.0, 2.55), mat_limb),
        ("RightHand", (0.56, 0.58, 0.42), (1.32, 0.0, 2.00), mat_boot),
        ("LeftUpperArm", (0.72, 0.72, 1.06), (-1.32, 0.0, 3.44), mat_limb),
        ("LeftLowerArm", (0.64, 0.64, 0.88), (-1.32, 0.0, 2.55), mat_limb),
        ("LeftHand", (0.56, 0.58, 0.42), (-1.32, 0.0, 2.00), mat_boot),
        ("RightUpperLeg", (0.84, 0.88, 1.08), (0.50, 0.0, 1.68), mat_armor),
        ("RightLowerLeg", (0.74, 0.78, 0.92), (0.50, 0.0, 0.72), mat_limb),
        ("RightFoot", (0.80, 1.14, 0.30), (0.50, 0.10, 0.15), mat_boot),
        ("LeftUpperLeg", (0.84, 0.88, 1.08), (-0.50, 0.0, 1.68), mat_armor),
        ("LeftLowerLeg", (0.74, 0.78, 0.92), (-0.50, 0.0, 0.72), mat_limb),
        ("LeftFoot", (0.80, 1.14, 0.30), (-0.50, 0.10, 0.15), mat_boot),
    ]

    mannequin_objs = []
    for bone_name, dims, center, mat in limb_specs:
        m = add_box_mesh(f"Mesh_{bone_name}", dims, center, mat, rig_col)
        attach_to_bone_world_exact(m, rig_obj, bone_name)
        mannequin_objs.append(m)

    # Forward visor on Head (+Y world) so facing is unmistakable
    visor = add_box_mesh("Mesh_HeadVisor", (0.86, 0.24, 0.28), (0.0, 0.52, 4.86), mat_visor, rig_col)
    attach_to_bone_world_exact(visor, rig_obj, "Head")
    mannequin_objs.append(visor)

    # Import real ScrapCleaverBlade.glb & mount to RightHand at exact Roblox RightGripAttachment * Tool.Grip:Inverse()
    cleaver_obj = None
    if os.path.isfile(CLEAVER_GLB):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=CLEAVER_GLB)
        imported = [o for o in bpy.data.objects if o not in before]
        meshes = [o for o in imported if o.type == "MESH"]
        if meshes:
            cleaver_obj = meshes[0]
            cleaver_obj.name = "ScrapCleaverBlade_Prop"
            # Reparent cleanly into rig collection and remove any extra empty parent
            for c in list(cleaver_obj.users_collection):
                c.objects.unlink(cleaver_obj)
            rig_col.objects.link(cleaver_obj)
            cleaver_obj.parent = None
            for o in imported:
                if o != cleaver_obj:
                    bpy.data.objects.remove(o, do_unlink=True)
            # Position at exact Roblox RightGripAttachment (0, 0, -0.15 below hand center -> Z=1.84) + Rx(-74 deg)
            cleaver_obj.location = Vector((1.32, 0.16, 1.84))
            cleaver_obj.rotation_mode = "XYZ"
            cleaver_obj.rotation_euler = Euler((math.radians(-74.0), 0.0, 0.0), "XYZ")
            cleaver_obj.scale = Vector((1.0, 1.0, 1.0))
            attach_to_bone_world_exact(cleaver_obj, rig_obj, "RightHand")

    return rig_obj, rig_col, mannequin_objs, cleaver_obj


# ---------------------------------------------------------------------------
# 5. Author Blender 5.2 Slotted Actions with Smooth Bezier F-Curves
# ---------------------------------------------------------------------------
def build_action(rig_obj, action_name: str, keyframes: list, mirrored: bool = False):
    act = bpy.data.actions.new(action_name)
    act.use_fake_user = True
    if not rig_obj.animation_data:
        rig_obj.animation_data_create()
    rig_obj.animation_data.action = act

    bpy.context.view_layer.objects.active = rig_obj
    bpy.ops.object.mode_set(mode="POSE")

    # Reset all pose bones before keying
    for pb in rig_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)

    prev_quats: dict[str, Quaternion] = {}
    frame_handles: dict[int, str] = {}

    for t_sec, handle_type, raw_pose in keyframes:
        frame = int(round(t_sec * FPS))
        frame_handles[frame] = handle_type
        pose_dict = mirror_pose_dict_lr(raw_pose) if mirrored else raw_pose
        bone_xforms = pose_to_bone_transforms(pose_dict)

        for bone_name, (loc_vec, quat) in bone_xforms.items():
            pb = rig_obj.pose.bones[bone_name]
            # Guarantee shortest-arc quaternion hemisphere continuity (zero 360-deg spin!)
            if bone_name in prev_quats and prev_quats[bone_name].dot(quat) < 0.0:
                quat = -quat
            prev_quats[bone_name] = quat.copy()

            pb.location = loc_vec
            pb.rotation_quaternion = quat
            pb.keyframe_insert(data_path="location", frame=frame)
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)

    # Set smooth Bezier handles via Blender 5.2 Slotted Action channelbag API
    if len(act.layers) > 0 and len(act.slots) > 0:
        strip = act.layers[0].strips[0]
        bag = strip.channelbag(act.slots[0])
        for fc in bag.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
                f_idx = int(round(kp.co.x))
                ht = frame_handles.get(f_idx, "AUTO_CLAMPED")
                if ht == "FREE":
                    kp.handle_left_type = "AUTO"
                    kp.handle_right_type = "AUTO"
                else:
                    kp.handle_left_type = "AUTO_CLAMPED"
                    kp.handle_right_type = "AUTO_CLAMPED"
            fc.update()

    bpy.ops.object.mode_set(mode="OBJECT")
    return act


# ---------------------------------------------------------------------------
# 6. Export Roblox KeyframeSequence .rbxmx XML (with Pose tree & KeyframeMarkers)
# ---------------------------------------------------------------------------
def build_pose_xml(parent_elem: ET.Element, bone_name: str, rig_obj, allowed_bones: set[str] | None, ref_counter: list[int]):
    ref_counter[0] += 1
    pose_item = ET.SubElement(parent_elem, "Item", {"class": "Pose", "referent": f"RBX{ref_counter[0]}"})
    props = ET.SubElement(pose_item, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = bone_name

    pb = rig_obj.pose.bones[bone_name]
    mat = pb.matrix_basis
    include_weight = (allowed_bones is None) or (bone_name in allowed_bones)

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

    for child_name in R15_CHILDREN[bone_name]:
        if allowed_bones is None or child_name in allowed_bones:
            build_pose_xml(pose_item, child_name, rig_obj, allowed_bones, ref_counter)


def export_rbxmx(
    rig_obj,
    action,
    clip_name: str,
    duration_sec: float,
    priority_token: int,
    markers: list[tuple[float, str, str]],
    allowed_bones: set[str] | None,
    out_path: str,
):
    scene = bpy.context.scene
    rig_obj.animation_data.action = action
    if len(action.slots) > 0:
        rig_obj.animation_data.action_slot = action.slots[0]

    total_frames = int(round(duration_sec * FPS))
    # Dense 30fps sampling (step=2) + exact frame of every marker & end frame -> exact Blender Bezier fidelity
    sample_frames = set(range(0, total_frames + 1, 2))
    sample_frames.add(total_frames)
    marker_by_frame: dict[int, list[tuple[str, str]]] = {}
    for m_time, m_name, m_val in markers:
        mf = max(0, min(total_frames, int(round(m_time * FPS))))
        sample_frames.add(mf)
        marker_by_frame.setdefault(mf, []).append((m_name, m_val))
    sorted_frames = sorted(sample_frames)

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
    ET.SubElement(ks_props, "bool", {"name": "Loop"}).text = "false"
    ET.SubElement(ks_props, "string", {"name": "Name"}).text = clip_name
    ET.SubElement(ks_props, "token", {"name": "Priority"}).text = str(priority_token)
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
        ET.SubElement(kf_props, "BinaryString", {"name": "Tags"}).text = ""

        for m_name, m_val in marker_by_frame.get(f_idx, []):
            ref_counter[0] += 1
            km = ET.SubElement(kf, "Item", {"class": "KeyframeMarker", "referent": f"RBX{ref_counter[0]}"})
            km_props = ET.SubElement(km, "Properties")
            ET.SubElement(km_props, "string", {"name": "Name"}).text = m_name
            ET.SubElement(km_props, "string", {"name": "Value"}).text = m_val
            ET.SubElement(km_props, "BinaryString", {"name": "Tags"}).text = ""

        build_pose_xml(kf, "HumanoidRootPart", rig_obj, allowed_bones, ref_counter)

    ET.indent(root, space="\t")
    tree = ET.ElementTree(root)
    tree.write(out_path, encoding="utf-8", xml_declaration=False)
    print(f"RBXMX_EXPORTED | {os.path.basename(out_path)} keyframes={len(sorted_frames)} duration={duration_sec:.2f}s")


def export_fbx_clip(rig_obj, action, duration_sec: float, out_path: str):
    scene = bpy.context.scene
    scene.frame_start = 0
    scene.frame_end = int(round(duration_sec * FPS))
    rig_obj.animation_data.action = action
    if len(action.slots) > 0:
        rig_obj.animation_data.action_slot = action.slots[0]

    bpy.ops.object.select_all(action="DESELECT")
    rig_obj.select_set(True)
    bpy.context.view_layer.objects.active = rig_obj
    bpy.ops.export_scene.fbx(
        filepath=out_path,
        use_selection=True,
        object_types={"ARMATURE"},
        bake_anim=True,
        bake_anim_use_all_actions=False,
        bake_anim_use_nla_strips=False,
        bake_anim_step=1.0,
        bake_anim_simplify_factor=0.0,
        add_leaf_bones=False,
        axis_forward="Z",
        axis_up="Y",
    )
    print(f"FBX_EXPORTED | {os.path.basename(out_path)}")


# ---------------------------------------------------------------------------
# 7. EEVEE Contact Sheet Strip Renderer (6 Key Phases Side-by-Side)
# ---------------------------------------------------------------------------
def build_victim_reference(studio_col):
    """Translucent downed victim silhouette lying on floor at Y=+1.05 (neck plane Z~0.55) for Decap visual check."""
    mat_v = make_mat("Victim_Ref", (0.72, 0.18, 0.16, 1.0), 0.65, 0.0)
    parts = [
        add_box_mesh("Victim_Torso", (1.65, 1.15, 0.72), (-0.55, 1.15, 0.36), mat_v, studio_col),
        add_box_mesh("Victim_Head", (0.96, 0.96, 0.96), (0.52, 1.15, 0.48), mat_v, studio_col),
        add_box_mesh("Victim_NeckMarker", (0.30, 0.30, 0.42), (0.02, 1.15, 0.48), make_mat("Neck_Target", (1.0, 0.88, 0.18, 1.0), 0.3, 0.0), studio_col),
    ]
    return parts


def render_contact_sheet(
    rig_obj,
    action,
    sample_times: list[float],
    out_strip_path: str,
    cam_loc,
    cam_target,
    show_victim: bool = False,
):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 16
    tile_w, tile_h = 420, 420
    scene.render.resolution_x = tile_w
    scene.render.resolution_y = tile_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.get("PreviewWorld") or bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    bg = [n for n in world.node_tree.nodes if n.type == "BACKGROUND"][0]
    bg.inputs["Color"].default_value = (0.06, 0.07, 0.09, 1.0)
    bg.inputs["Strength"].default_value = 0.95

    studio_col = bpy.data.collections.new("TempStudio")
    scene.collection.children.link(studio_col)

    # Matte ground plane at Z = 0.0 so crouch depth & foot contact are immediately visible
    ground_mat = make_mat("GroundMat", (0.14, 0.15, 0.18, 1.0), 0.85, 0.0)
    add_box_mesh("GroundPlane", (24.0, 24.0, 0.08), (0.0, 0.0, -0.04), ground_mat, studio_col)

    if show_victim:
        build_victim_reference(studio_col)

    def add_area(name, loc, target, energy, size, color):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        studio_col.objects.link(lobj)
        lobj.location = Vector(loc)
        lobj.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    add_area("Key", (6.5, 6.0, 8.0), cam_target, 900.0, 4.5, (1.0, 0.96, 0.90))
    add_area("Rim", (-6.0, -4.0, 7.0), cam_target, 700.0, 3.8, (0.72, 0.86, 1.0))
    add_area("Fill", (-4.5, 6.0, 3.5), cam_target, 320.0, 4.0, (0.95, 0.85, 0.78))

    cam_data = bpy.data.cameras.new("StripCam")
    cam_data.lens = 36.0
    cam_obj = bpy.data.objects.new("StripCam", cam_data)
    studio_col.objects.link(cam_obj)
    cam_obj.location = Vector(cam_loc)
    cam_obj.rotation_euler = (Vector(cam_target) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    rig_obj.animation_data.action = action
    if len(action.slots) > 0:
        rig_obj.animation_data.action_slot = action.slots[0]

    # Render each tile to disk, load into numpy, stitch into 3x2 grid contact sheet
    tiles = []
    for idx, t_sec in enumerate(sample_times):
        f_idx = int(round(t_sec * FPS))
        scene.frame_set(f_idx)
        bpy.context.view_layer.update()
        tmp_path = os.path.join(FRAMES_TMP_DIR, f"{action.name}_tile_{idx}.png")
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)

        img = bpy.data.images.load(tmp_path)
        px = np.empty(tile_w * tile_h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        tiles.append(px.reshape((tile_h, tile_w, 4)))
        bpy.data.images.remove(img)

    # Compose 3 columns x 2 rows (top row = tiles 0..2, bottom row = tiles 3..5; note Blender row 0 is bottom!)
    cols, rows = 3, 2
    pad = 8
    out_w = cols * tile_w + (cols + 1) * pad
    out_h = rows * tile_h + (rows + 1) * pad
    sheet = np.zeros((out_h, out_w, 4), dtype=np.float32)
    sheet[:, :, 0] = 0.04
    sheet[:, :, 1] = 0.05
    sheet[:, :, 2] = 0.06
    sheet[:, :, 3] = 1.0

    for idx, tile in enumerate(tiles[:6]):
        c = idx % cols
        r_top = idx // cols  # 0 = top row, 1 = bottom row
        r_bl = (rows - 1) - r_top
        y0 = pad + r_bl * (tile_h + pad)
        x0 = pad + c * (tile_w + pad)
        sheet[y0 : y0 + tile_h, x0 : x0 + tile_w, :] = tile

    out_img = bpy.data.images.new(os.path.basename(out_strip_path), width=out_w, height=out_h, alpha=False)
    out_img.pixels.foreach_set(sheet.ravel())
    out_img.filepath_raw = out_strip_path
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(out_img)

    # Clean up temporary studio lights/victim/ground so master .blend stays spotless
    for obj in list(studio_col.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(studio_col)
    print(f"CONTACT_SHEET_RENDERED | {os.path.basename(out_strip_path)} ({out_w}x{out_h})")


# ---------------------------------------------------------------------------
# 8. Main Pipeline
# ---------------------------------------------------------------------------
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = FPS

    rig_obj, _, _, _ = build_r15_rig()

    # Build all 4 pilot Blender Actions (2 clips x Auto-Mirror R/L)
    act_decap_r = build_action(rig_obj, "Finisher_BladeDecap_R", DECAP_KEYFRAMES, mirrored=False)
    act_decap_l = build_action(rig_obj, "Finisher_BladeDecap_L", DECAP_KEYFRAMES, mirrored=True)
    act_duel_r = build_action(rig_obj, "DuelAttack_Right_1_R", DUEL_RIGHT_1_KEYFRAMES, mirrored=False)
    act_duel_l = build_action(rig_obj, "DuelAttack_Right_1_L", DUEL_RIGHT_1_KEYFRAMES, mirrored=True)

    # Export .rbxmx (KeyframeSequence XML) & .fbx backup for all 4 clips
    # Enum.AnimationPriority tokens: Action4 = 5 (Finisher), Action3 = 4 (Duel Attack)
    specs = [
        ("Finisher_BladeDecap_R", act_decap_r, 1.24, 5, DECAP_MARKERS, None),
        ("Finisher_BladeDecap_L", act_decap_l, 1.24, 5, DECAP_MARKERS, None),
        ("DuelAttack_Right_1_R", act_duel_r, 0.90, 4, DUEL_RIGHT_1_MARKERS, UPPER_BODY_ONLY_SET),
        ("DuelAttack_Right_1_L", act_duel_l, 0.90, 4, DUEL_RIGHT_1_MARKERS, UPPER_BODY_ONLY_SET),
    ]

    for name, act, dur, prio_tok, markers, allowed in specs:
        export_rbxmx(
            rig_obj,
            act,
            name,
            dur,
            prio_tok,
            markers,
            allowed,
            os.path.join(EXPORT_RBXMX_DIR, f"{name}.rbxmx"),
        )
        export_fbx_clip(
            rig_obj,
            act,
            dur,
            os.path.join(EXPORT_FBX_DIR, f"{name}.fbx"),
        )

    # Render 3x2 visual contact sheets for both Right-hand hero animations
    render_contact_sheet(
        rig_obj,
        act_decap_r,
        [0.00, 0.28, 0.48, 0.57, 0.64, 1.06],
        os.path.join(SCRIPT_DIR, "preview_decap_strip.png"),
        cam_loc=(5.6, 5.4, 3.8),
        cam_target=(0.15, 0.55, 1.95),
        show_victim=True,
    )
    render_contact_sheet(
        rig_obj,
        act_duel_r,
        [0.00, 0.22, 0.37, 0.44, 0.54, 0.86],
        os.path.join(SCRIPT_DIR, "preview_duel_right_strip.png"),
        cam_loc=(5.2, 6.2, 4.0),
        cam_target=(0.10, 0.25, 2.55),
        show_victim=False,
    )

    # Leave Finisher_BladeDecap_R active & save editable master Blender 5.2 project
    rig_obj.animation_data.action = act_decap_r
    if len(act_decap_r.slots) > 0:
        rig_obj.animation_data.action_slot = act_decap_r.slots[0]
    scene.frame_start = 0
    scene.frame_end = int(round(1.24 * FPS))
    scene.frame_set(38)

    blend_path = os.path.join(SCRIPT_DIR, "R15CombatRig.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("PILOT_BUILD_DONE:", blend_path)


if __name__ == "__main__":
    main()
