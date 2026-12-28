"""
Blender 5.2.1 LTS headless generator for 14 custom Horizon Zero Dawn R15 combat animations.
Reuses the exact verified R15 axis-identity pose dictionary & sign conventions from
Test-map/assets/blender/R15CombatRig/build_r15_pilot_anims.py:
  - +X Right, +Y Up, -Z Forward
  - Positive elbow bends forearm forward; negative knee bends shin backward
  - Exports 60fps compact JSON (hzd_combat_anims.json) for zero-latency Roblox AnimData playback
    (Quaternion SLERP directly on AnimationConstraint.Transform in PreSimulation, exact hitstop!)
  - Renders EEVEE contact sheet preview_hzd_anims.png to verify every strike & slam silhouette.
"""
import json
import math
import os
import sys
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

OUT_DIR = r"C:\Users\ASUS\Documents\Code\Roblox Development\Test-map\assets\blender\horizon_arsenal"
RIG_DIR = r"C:\Users\ASUS\Documents\Code\Roblox Development\Test-map\assets\blender\R15CombatRig"
if RIG_DIR not in sys.path:
    sys.path.insert(0, RIG_DIR)
import build_r15_pilot_anims as pilot

os.makedirs(OUT_DIR, exist_ok=True)
FPS = 60

BONES = [
    "LowerTorso", "UpperTorso", "Head",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
]

# R15 RigAttachment proportions for FK silhouette preview in Blender
PART_SIZES = {
    "LowerTorso": (1.85, 0.42, 0.95),
    "UpperTorso": (1.92, 1.55, 1.00),
    "Head": (1.15, 1.15, 1.15),
    "RightUpperArm": (0.88, 1.15, 0.88),
    "RightLowerArm": (0.82, 1.05, 0.82),
    "RightHand": (0.78, 0.36, 0.78),
    "LeftUpperArm": (0.88, 1.15, 0.88),
    "LeftLowerArm": (0.82, 1.05, 0.82),
    "LeftHand": (0.78, 0.36, 0.78),
    "RightUpperLeg": (0.88, 1.22, 0.88),
    "RightLowerLeg": (0.82, 1.22, 0.82),
    "RightFoot": (0.86, 0.32, 1.10),
    "LeftUpperLeg": (0.88, 1.22, 0.88),
    "LeftLowerLeg": (0.82, 1.22, 0.82),
    "LeftFoot": (0.86, 0.32, 1.10),
}


def ease_val(a, b, t, mode="smooth"):
    t = max(0.0, min(1.0, t))
    if mode == "snap":
        e = 1.0 - (1.0 - t) ** 3.2
    elif mode == "antic":
        e = t * t * (2.6 * t - 1.6)
    elif mode == "in":
        e = t * t * t
    elif mode == "out":
        e = 1.0 - (1.0 - t) ** 2.6
    elif mode == "linear":
        e = t
    else:
        e = t * t * (3.0 - 2.0 * t)
    return a + (b - a) * e


def slerp_pose_dict(d0, d1, t, mode="smooth"):
    keys = set(d0.keys()) | set(d1.keys())
    out = {}
    for k in keys:
        v0 = d0.get(k, 0.0)
        v1 = d1.get(k, 0.0)
        out[k] = ease_val(v0, v1, t, mode)
    return out


def p(base, **kw):
    d = dict(base)
    d.update(kw)
    return d


# Shared dynamic combat stance anchors
READY_2H = {
    "RootY": -0.14, "RootZ": 0.04, "RootPitch": -6, "RootYaw": -18, "RootRoll": -2,
    "WaistPitch": -6, "WaistYaw": -12, "WaistRoll": -2,
    "NeckPitch": 4, "NeckYaw": 26,
    "RShPitch": 38, "RShYaw": -18, "RShRoll": 18, "RElbow": 46, "RWristPitch": 8, "RWristRoll": -10,
    "LShPitch": 42, "LShYaw": 34, "LShRoll": -24, "LElbow": 64, "LWristPitch": 4, "LWristRoll": 12,
    "LHipPitch": 22, "LHipYaw": -10, "LHipRoll": -10, "LKnee": -34, "LAnklePitch": 14,
    "RHipPitch": -14, "RHipYaw": 12, "RHipRoll": 10, "RKnee": -22, "RAnklePitch": 16,
}

READY_TWIN = {
    "RootY": -0.16, "RootZ": 0.02, "RootPitch": -10, "RootYaw": -12, "RootRoll": 0,
    "WaistPitch": -8, "WaistYaw": -8, "WaistRoll": 0,
    "NeckPitch": 10, "NeckYaw": 18,
    "RShPitch": 30, "RShYaw": -18, "RShRoll": 24, "RElbow": 54, "RWristPitch": 12, "RWristRoll": -14,
    "LShPitch": 34, "LShYaw": 22, "LShRoll": -26, "LElbow": 58, "LWristPitch": 12, "LWristRoll": 14,
    "LHipPitch": 24, "LHipYaw": -10, "LHipRoll": -12, "LKnee": -36, "LAnklePitch": 16,
    "RHipPitch": -16, "RHipYaw": 14, "RHipRoll": 12, "RKnee": -26, "RAnklePitch": 18,
}

READY_POLE = {
    "RootY": -0.12, "RootZ": 0.02, "RootPitch": -6, "RootYaw": -24, "RootRoll": -2,
    "WaistPitch": -4, "WaistYaw": -14, "WaistRoll": 0,
    "NeckPitch": 4, "NeckYaw": 34,
    "RShPitch": 28, "RShYaw": -32, "RShRoll": 16, "RElbow": 56, "RWristPitch": 22, "RWristRoll": 0,
    "LShPitch": 52, "LShYaw": 24, "LShRoll": -12, "LElbow": 42, "LWristPitch": 16, "LWristRoll": 8,
    "LHipPitch": 24, "LHipYaw": -12, "LHipRoll": -10, "LKnee": -34, "LAnklePitch": 14,
    "RHipPitch": -16, "RHipYaw": 14, "RHipRoll": 10, "RKnee": -24, "RAnklePitch": 16,
}


def build_clips():
    """Each clip: name, duration, keyframes=[(t, pose_dict, easing_to_next)], markers={name: t}."""
    clips = {}

    # ------------------------------------------------------------------
    # GREATSWORD (Solaris Blade) - Heavy sweeping heroic arcs
    # ------------------------------------------------------------------
    clips["GS_1"] = {
        "duration": 0.62,
        "keyframes": [
            (0.00, READY_2H, "antic"),
            (0.16, p(READY_2H, RootY=-0.18, RootZ=0.12, RootPitch=8, RootYaw=-58, WaistPitch=8, WaistYaw=-38, NeckYaw=78,
                     RShPitch=118, RShYaw=-58, RShRoll=38, RElbow=42, RWristPitch=-18,
                     LShPitch=98, LShYaw=52, LShRoll=-30, LElbow=56,
                     LHipPitch=20, LKnee=-36, RHipPitch=-24, RKnee=-30), "snap"),
            (0.28, p(READY_2H, RootY=-0.26, RootZ=-0.30, RootPitch=-18, RootYaw=48, WaistPitch=-16, WaistYaw=34, NeckYaw=-62, NeckPitch=12,
                     RShPitch=46, RShYaw=44, RShRoll=22, RElbow=16, RWristPitch=36,
                     LShPitch=42, LShYaw=52, LShRoll=-14, LElbow=28,
                     LHipPitch=44, LKnee=-56, RHipPitch=-32, RKnee=-20), "out"),
            (0.42, p(READY_2H, RootY=-0.22, RootZ=-0.24, RootPitch=-14, RootYaw=56, WaistPitch=-12, WaistYaw=40, NeckYaw=-72, NeckPitch=10,
                     RShPitch=30, RShYaw=62, RShRoll=18, RElbow=22, RWristPitch=26,
                     LShPitch=26, LShYaw=66, LShRoll=-18, LElbow=36,
                     LHipPitch=38, LKnee=-48, RHipPitch=-26, RKnee=-18), "smooth"),
            (0.62, READY_2H, "smooth"),
        ],
    }

    clips["GS_2"] = {
        "duration": 0.64,
        "keyframes": [
            (0.00, p(READY_2H, RootYaw=44, WaistYaw=30, NeckYaw=-58, RShPitch=36, RShYaw=56, RElbow=26, LShPitch=34, LShYaw=60, LElbow=34), "antic"),
            (0.16, p(READY_2H, RootY=-0.24, RootZ=0.06, RootPitch=-6, RootYaw=66, WaistPitch=-8, WaistYaw=42, NeckYaw=-84,
                     RShPitch=18, RShYaw=72, RShRoll=12, RElbow=36, RWristPitch=28,
                     LShPitch=22, LShYaw=70, LShRoll=-16, LElbow=42,
                     LHipPitch=34, LKnee=-48, RHipPitch=-24, RKnee=-24), "snap"),
            (0.29, p(READY_2H, RootY=-0.16, RootZ=-0.28, RootPitch=10, RootYaw=-54, WaistPitch=8, WaistYaw=-38, NeckYaw=70, NeckPitch=-4,
                     RShPitch=112, RShYaw=-42, RShRoll=44, RElbow=16, RWristPitch=-20,
                     LShPitch=102, LShYaw=36, LShRoll=-28, LElbow=28,
                     LHipPitch=26, LKnee=-34, RHipPitch=28, RKnee=-38), "out"),
            (0.44, p(READY_2H, RootY=-0.14, RootZ=-0.20, RootPitch=6, RootYaw=-62, WaistPitch=6, WaistYaw=-44, NeckYaw=80,
                     RShPitch=122, RShYaw=-54, RShRoll=48, RElbow=24, RWristPitch=-28,
                     LShPitch=112, LShYaw=44, LShRoll=-30, LElbow=34,
                     LHipPitch=20, LKnee=-28, RHipPitch=22, RKnee=-32), "smooth"),
            (0.64, READY_2H, "smooth"),
        ],
    }

    clips["GS_3"] = {
        "duration": 0.78,
        "keyframes": [
            (0.00, READY_2H, "antic"),
            (0.22, p(READY_2H, RootY=0.14, RootZ=0.12, RootPitch=18, RootYaw=-8, WaistPitch=22, WaistYaw=-6, NeckPitch=-16, NeckYaw=10,
                     RShPitch=162, RShYaw=-16, RShRoll=14, RElbow=28, RWristPitch=-30,
                     LShPitch=158, LShYaw=16, LShRoll=-14, LElbow=28, LWristPitch=-28,
                     LHipPitch=24, LKnee=-42, RHipPitch=-22, RKnee=-40), "in"),
            (0.38, p(READY_2H, RootY=-0.62, RootZ=-0.38, RootPitch=-32, RootYaw=14, WaistPitch=-28, WaistYaw=10, NeckPitch=28, NeckYaw=-18,
                     RShPitch=28, RShYaw=10, RShRoll=12, RElbow=16, RWristPitch=48,
                     LShPitch=32, LShYaw=-10, LShRoll=-12, LElbow=20, LWristPitch=44,
                     LHipPitch=62, LKnee=-86, RHipPitch=-34, RKnee=-64, LAnklePitch=28, RAnklePitch=30), "out"),
            (0.56, p(READY_2H, RootY=-0.56, RootZ=-0.32, RootPitch=-26, RootYaw=12, WaistPitch=-22, WaistYaw=8, NeckPitch=22, NeckYaw=-14,
                     RShPitch=26, RShYaw=8, RShRoll=12, RElbow=20, RWristPitch=42,
                     LShPitch=30, LShYaw=-8, LShRoll=-12, LElbow=24, LWristPitch=38,
                     LHipPitch=56, LKnee=-78, RHipPitch=-28, RKnee=-56), "smooth"),
            (0.78, READY_2H, "smooth"),
        ],
    }

    # ------------------------------------------------------------------
    # WARHAMMER (Forgebreaker) - Massive weighty torso wind-ups & crater slams
    # ------------------------------------------------------------------
    clips["WH_1"] = {
        "duration": 0.72,
        "keyframes": [
            (0.00, READY_2H, "antic"),
            (0.22, p(READY_2H, RootY=-0.22, RootZ=0.18, RootPitch=10, RootYaw=-72, WaistPitch=8, WaistYaw=-44, NeckYaw=90,
                     RShPitch=76, RShYaw=-68, RShRoll=56, RElbow=36, RWristPitch=-16,
                     LShPitch=72, LShYaw=52, LShRoll=-32, LElbow=46,
                     LHipPitch=26, LKnee=-44, RHipPitch=-28, RKnee=-36), "snap"),
            (0.36, p(READY_2H, RootY=-0.34, RootZ=-0.36, RootPitch=-20, RootYaw=58, WaistPitch=-18, WaistYaw=42, NeckYaw=-74, NeckPitch=16,
                     RShPitch=62, RShYaw=52, RShRoll=28, RElbow=14, RWristPitch=38,
                     LShPitch=58, LShYaw=56, LShRoll=-16, LElbow=22,
                     LHipPitch=50, LKnee=-68, RHipPitch=-36, RKnee=-24), "out"),
            (0.52, p(READY_2H, RootY=-0.28, RootZ=-0.30, RootPitch=-16, RootYaw=66, WaistPitch=-14, WaistYaw=48, NeckYaw=-82,
                     RShPitch=48, RShYaw=68, RShRoll=20, RElbow=18, RWristPitch=30,
                     LShPitch=44, LShYaw=70, LShRoll=-18, LElbow=28,
                     LHipPitch=44, LKnee=-58, RHipPitch=-30, RKnee=-22), "smooth"),
            (0.72, READY_2H, "smooth"),
        ],
    }

    clips["WH_2"] = {
        "duration": 0.74,
        "keyframes": [
            (0.00, p(READY_2H, RootYaw=52, WaistYaw=34, NeckYaw=-66, RShPitch=48, RShYaw=64, LShPitch=44, LShYaw=66), "antic"),
            (0.20, p(READY_2H, RootY=-0.30, RootZ=0.14, RootPitch=-14, RootYaw=74, WaistPitch=-16, WaistYaw=48, NeckYaw=-90,
                     RShPitch=26, RShYaw=76, RShRoll=20, RElbow=28, RWristPitch=22,
                     LShPitch=30, LShYaw=74, LShRoll=-18, LElbow=36,
                     LHipPitch=40, LKnee=-56, RHipPitch=-30, RKnee=-28), "snap"),
            (0.35, p(READY_2H, RootY=-0.22, RootZ=-0.34, RootPitch=12, RootYaw=-64, WaistPitch=10, WaistYaw=-46, NeckYaw=80,
                     RShPitch=126, RShYaw=-48, RShRoll=48, RElbow=12, RWristPitch=-26,
                     LShPitch=116, LShYaw=38, LShRoll=-28, LElbow=22,
                     LHipPitch=30, LKnee=-40, RHipPitch=38, RKnee=-50), "out"),
            (0.52, p(READY_2H, RootY=-0.18, RootZ=-0.24, RootPitch=6, RootYaw=-72, WaistPitch=4, WaistYaw=-50, NeckYaw=86,
                     RShPitch=132, RShYaw=-58, RShRoll=52, RElbow=22, RWristPitch=-32,
                     LShPitch=122, LShYaw=46, LShRoll=-30, LElbow=30,
                     LHipPitch=26, LKnee=-36, RHipPitch=28, RKnee=-38), "smooth"),
            (0.74, READY_2H, "smooth"),
        ],
    }

    clips["WH_3"] = {
        "duration": 0.90,
        "keyframes": [
            (0.00, READY_2H, "antic"),
            (0.28, p(READY_2H, RootY=0.22, RootZ=0.18, RootPitch=26, RootYaw=-10, WaistPitch=30, WaistYaw=-6, NeckPitch=-22, NeckYaw=12,
                     RShPitch=172, RShYaw=-14, RShRoll=10, RElbow=24, RWristPitch=-36,
                     LShPitch=168, LShYaw=14, LShRoll=-10, LElbow=24, LWristPitch=-34,
                     LHipPitch=28, LKnee=-48, RHipPitch=-26, RKnee=-46), "in"),
            (0.46, p(READY_2H, RootY=-0.78, RootZ=-0.46, RootPitch=-38, RootYaw=10, WaistPitch=-34, WaistYaw=8, NeckPitch=34, NeckYaw=-12,
                     RShPitch=18, RShYaw=8, RShRoll=10, RElbow=14, RWristPitch=54,
                     LShPitch=22, LShYaw=-8, LShRoll=-10, LElbow=18, LWristPitch=50,
                     LHipPitch=74, LKnee=-102, RHipPitch=-42, RKnee=-78, LAnklePitch=32, RAnklePitch=34), "out"),
            (0.68, p(READY_2H, RootY=-0.70, RootZ=-0.38, RootPitch=-32, RootYaw=8, WaistPitch=-28, WaistYaw=6, NeckPitch=28, NeckYaw=-10,
                     RShPitch=18, RShYaw=6, RShRoll=10, RElbow=18, RWristPitch=48,
                     LShPitch=22, LShYaw=-6, LShRoll=-10, LElbow=22, LWristPitch=44,
                     LHipPitch=68, LKnee=-94, RHipPitch=-36, RKnee=-70), "smooth"),
            (0.90, READY_2H, "smooth"),
        ],
    }

    # ------------------------------------------------------------------
    # HALBERD (Tempest Lance) - Long piercing thrust + cyclone sweeps
    # ------------------------------------------------------------------
    clips["HB_1"] = {
        "duration": 0.56,
        "keyframes": [
            (0.00, READY_POLE, "antic"),
            (0.14, p(READY_POLE, RootY=-0.16, RootZ=0.20, RootPitch=-4, RootYaw=-46, WaistPitch=-6, WaistYaw=-28, NeckYaw=68,
                     RShPitch=22, RShYaw=-58, RShRoll=26, RElbow=84, RWristPitch=36,
                     LShPitch=44, LShYaw=38, LShRoll=-18, LElbow=52,
                     LHipPitch=20, LKnee=-34, RHipPitch=-24, RKnee=-34), "snap"),
            (0.26, p(READY_POLE, RootY=-0.28, RootZ=-0.42, RootPitch=-24, RootYaw=28, WaistPitch=-22, WaistYaw=22, NeckYaw=-44, NeckPitch=16,
                     RShPitch=92, RShYaw=-8, RShRoll=8, RElbow=10, RWristPitch=48,
                     LShPitch=76, LShYaw=28, LShRoll=-16, LElbow=36, LWristPitch=28,
                     LHipPitch=52, LKnee=-68, RHipPitch=-42, RKnee=-18), "out"),
            (0.39, p(READY_POLE, RootY=-0.24, RootZ=-0.34, RootPitch=-18, RootYaw=24, WaistPitch=-16, WaistYaw=18, NeckYaw=-38,
                     RShPitch=86, RShYaw=-10, RShRoll=10, RElbow=16, RWristPitch=42,
                     LShPitch=70, LShYaw=24, LShRoll=-14, LElbow=40,
                     LHipPitch=44, LKnee=-58, RHipPitch=-34, RKnee=-18), "smooth"),
            (0.56, READY_POLE, "smooth"),
        ],
    }

    clips["HB_2"] = {
        "duration": 0.62,
        "keyframes": [
            (0.00, READY_POLE, "antic"),
            (0.16, p(READY_POLE, RootY=-0.20, RootZ=0.10, RootPitch=-8, RootYaw=56, WaistPitch=-8, WaistYaw=38, NeckYaw=-78,
                     RShPitch=54, RShYaw=52, RShRoll=18, RElbow=28, RWristPitch=22,
                     LShPitch=48, LShYaw=56, LShRoll=-22, LElbow=34,
                     LHipPitch=32, LKnee=-46, RHipPitch=-20, RKnee=-28), "snap"),
            (0.30, p(READY_POLE, RootY=-0.22, RootZ=-0.26, RootPitch=-14, RootYaw=-62, WaistPitch=-12, WaistYaw=-44, NeckYaw=82,
                     RShPitch=68, RShYaw=-64, RShRoll=48, RElbow=14, RWristPitch=18,
                     LShPitch=56, LShYaw=22, LShRoll=-30, LElbow=28,
                     LHipPitch=36, LKnee=-50, RHipPitch=26, RKnee=-36), "out"),
            (0.45, p(READY_POLE, RootY=-0.18, RootZ=-0.18, RootPitch=-10, RootYaw=-68, WaistPitch=-10, WaistYaw=-48, NeckYaw=86,
                     RShPitch=62, RShYaw=-70, RShRoll=52, RElbow=22, RWristPitch=12,
                     LShPitch=50, LShYaw=28, LShRoll=-32, LElbow=34,
                     LHipPitch=28, LKnee=-40, RHipPitch=20, RKnee=-30), "smooth"),
            (0.62, READY_POLE, "smooth"),
        ],
    }

    clips["HB_3"] = {
        "duration": 0.76,
        "keyframes": [
            (0.00, READY_POLE, "antic"),
            (0.20, p(READY_POLE, RootY=0.16, RootZ=0.10, RootPitch=16, RootYaw=-42, WaistPitch=18, WaistYaw=-32, NeckYaw=60,
                     RShPitch=156, RShYaw=-28, RShRoll=26, RElbow=24, RWristPitch=-26,
                     LShPitch=148, LShYaw=28, LShRoll=-22, LElbow=28,
                     LHipPitch=26, LKnee=-44, RHipPitch=-22, RKnee=-42), "in"),
            (0.36, p(READY_POLE, RootY=-0.52, RootZ=-0.42, RootPitch=-30, RootYaw=32, WaistPitch=-26, WaistYaw=26, NeckYaw=-46, NeckPitch=22,
                     RShPitch=38, RShYaw=36, RShRoll=18, RElbow=16, RWristPitch=44,
                     LShPitch=34, LShYaw=32, LShRoll=-14, LElbow=22,
                     LHipPitch=58, LKnee=-82, RHipPitch=-36, RKnee=-56), "out"),
            (0.54, p(READY_POLE, RootY=-0.46, RootZ=-0.34, RootPitch=-24, RootYaw=28, WaistPitch=-20, WaistYaw=22, NeckYaw=-40,
                     RShPitch=34, RShYaw=34, RShRoll=18, RElbow=20, RWristPitch=38,
                     LShPitch=30, LShYaw=28, LShRoll=-14, LElbow=26,
                     LHipPitch=50, LKnee=-74, RHipPitch=-30, RKnee=-48), "smooth"),
            (0.76, READY_POLE, "smooth"),
        ],
    }

    # ------------------------------------------------------------------
    # TWIN KATANAS (Override Twins) - Lightning fast X-slashes & whirlwind
    # ------------------------------------------------------------------
    clips["TK_1"] = {
        "duration": 0.44,
        "keyframes": [
            (0.00, READY_TWIN, "antic"),
            (0.11, p(READY_TWIN, RootY=-0.22, RootZ=0.06, RootPitch=4, RootYaw=-8, WaistPitch=4, WaistYaw=-6, NeckPitch=6,
                     RShPitch=76, RShYaw=-68, RShRoll=58, RElbow=48, RWristPitch=-14,
                     LShPitch=76, LShYaw=68, LShRoll=-58, LElbow=48, LWristPitch=-14,
                     LHipPitch=30, LKnee=-44, RHipPitch=-18, RKnee=-30), "snap"),
            (0.22, p(READY_TWIN, RootY=-0.28, RootZ=-0.32, RootPitch=-22, RootYaw=12, WaistPitch=-20, WaistYaw=8, NeckPitch=16, NeckYaw=-16,
                     RShPitch=62, RShYaw=52, RShRoll=22, RElbow=24, RWristPitch=32,
                     LShPitch=58, LShYaw=-54, LShRoll=-22, LElbow=24, LWristPitch=32,
                     LHipPitch=48, LKnee=-66, RHipPitch=-32, RKnee=-20), "out"),
            (0.32, p(READY_TWIN, RootY=-0.24, RootZ=-0.24, RootPitch=-16, RootYaw=10, WaistPitch=-14, WaistYaw=6, NeckPitch=14,
                     RShPitch=54, RShYaw=62, RShRoll=20, RElbow=30,
                     LShPitch=50, LShYaw=-62, LShRoll=-20, LElbow=30,
                     LHipPitch=42, LKnee=-56, RHipPitch=-26, RKnee=-20), "smooth"),
            (0.44, READY_TWIN, "smooth"),
        ],
    }

    clips["TK_2"] = {
        "duration": 0.46,
        "keyframes": [
            (0.00, READY_TWIN, "antic"),
            (0.11, p(READY_TWIN, RootY=-0.28, RootZ=0.04, RootPitch=-16, RootYaw=10, WaistPitch=-16, WaistYaw=8, NeckPitch=14,
                     RShPitch=58, RShYaw=56, RShRoll=18, RElbow=32,
                     LShPitch=58, LShYaw=-56, LShRoll=-18, LElbow=32,
                     LHipPitch=36, LKnee=-52, RHipPitch=-22, RKnee=-30), "snap"),
            (0.22, p(READY_TWIN, RootY=-0.16, RootZ=-0.30, RootPitch=8, RootYaw=-12, WaistPitch=8, WaistYaw=-8, NeckPitch=-4, NeckYaw=14,
                     RShPitch=92, RShYaw=-74, RShRoll=66, RElbow=16, RWristPitch=-18,
                     LShPitch=92, LShYaw=74, LShRoll=-66, LElbow=16, LWristPitch=-18,
                     LHipPitch=28, LKnee=-36, RHipPitch=26, RKnee=-40), "out"),
            (0.34, p(READY_TWIN, RootY=-0.16, RootZ=-0.20, RootPitch=4, RootYaw=-8, WaistPitch=4, WaistYaw=-6,
                     RShPitch=98, RShYaw=-82, RShRoll=70, RElbow=22,
                     LShPitch=98, LShYaw=82, LShRoll=-70, LElbow=22), "smooth"),
            (0.46, READY_TWIN, "smooth"),
        ],
    }

    clips["TK_3"] = {
        "duration": 0.62,
        "keyframes": [
            (0.00, READY_TWIN, "antic"),
            (0.14, p(READY_TWIN, RootY=-0.32, RootZ=-0.06, RootPitch=-12, RootYaw=-82, WaistPitch=-10, WaistYaw=-46, NeckYaw=88,
                     RShPitch=86, RShYaw=-72, RShRoll=62, RElbow=26,
                     LShPitch=82, LShYaw=72, LShRoll=-62, LElbow=26,
                     LHipPitch=36, LKnee=-56, RHipPitch=-26, RKnee=-38), "linear"),
            (0.28, p(READY_TWIN, RootY=-0.36, RootZ=-0.32, RootPitch=-20, RootYaw=78, WaistPitch=-16, WaistYaw=44, NeckYaw=-84,
                     RShPitch=92, RShYaw=-82, RShRoll=68, RElbow=14,
                     LShPitch=92, LShYaw=82, LShRoll=-68, LElbow=14,
                     LHipPitch=44, LKnee=-64, RHipPitch=-28, RKnee=-34), "out"),
            (0.42, p(READY_TWIN, RootY=-0.50, RootZ=-0.38, RootPitch=-28, RootYaw=24, WaistPitch=-24, WaistYaw=18, NeckPitch=22, NeckYaw=-32,
                     RShPitch=32, RShYaw=44, RShRoll=26, RElbow=20, RWristPitch=36,
                     LShPitch=32, LShYaw=-44, LShRoll=-26, LElbow=20, LWristPitch=36,
                     LHipPitch=58, LKnee=-82, RHipPitch=-32, RKnee=-58), "smooth"),
            (0.62, READY_TWIN, "smooth"),
        ],
    }

    # ------------------------------------------------------------------
    # SHARED HEROIC GROUND SLAM & AIR DIVE SLAM (Superhero crouch impact!)
    # ------------------------------------------------------------------
    clips["GROUND_SLAM"] = {
        "duration": 0.96,
        "keyframes": [
            (0.00, READY_2H, "antic"),
            # Coiled spring crouch before leap
            (0.14, p(READY_2H, RootY=-0.58, RootZ=0.06, RootPitch=-26, WaistPitch=-22, NeckPitch=18,
                     RShPitch=28, RShYaw=-28, RShRoll=28, RElbow=58,
                     LShPitch=32, LShYaw=28, LShRoll=-28, LElbow=58,
                     LHipPitch=64, LKnee=-94, RHipPitch=48, RKnee=-86, LAnklePitch=30, RAnklePitch=30), "snap"),
            # Explosive airborne apex overhead arch!
            (0.36, p(READY_2H, RootY=0.38, RootZ=0.04, RootPitch=24, RootYaw=-6, WaistPitch=28, WaistYaw=-4, NeckPitch=-24,
                     RShPitch=170, RShYaw=-14, RShRoll=14, RElbow=22, RWristPitch=-32,
                     LShPitch=166, LShYaw=14, LShRoll=-14, LElbow=22, LWristPitch=-30,
                     LHipPitch=26, LKnee=-56, RHipPitch=-18, RKnee=-48, LAnklePitch=-14, RAnklePitch=-14), "in"),
            # Meteor vertical slam impact: superhero deep knee-drop crouch!
            (0.56, p(READY_2H, RootY=-0.88, RootZ=-0.38, RootPitch=-40, RootYaw=6, WaistPitch=-36, WaistYaw=6, NeckPitch=34, NeckYaw=-8,
                     RShPitch=18, RShYaw=10, RShRoll=12, RElbow=16, RWristPitch=54,
                     LShPitch=22, LShYaw=-10, LShRoll=-12, LElbow=18, LWristPitch=50,
                     LHipPitch=82, LKnee=-114, RHipPitch=-38, RKnee=-88, LAnklePitch=34, RAnklePitch=34), "out"),
            # Heavy shock recoil hold
            (0.76, p(READY_2H, RootY=-0.78, RootZ=-0.32, RootPitch=-34, RootYaw=4, WaistPitch=-30, WaistYaw=4, NeckPitch=28,
                     RShPitch=18, RShYaw=8, RShRoll=12, RElbow=20, RWristPitch=48,
                     LShPitch=22, LShYaw=-8, LShRoll=-12, LElbow=22, LWristPitch=44,
                     LHipPitch=74, LKnee=-104, RHipPitch=-32, RKnee=-78, LAnklePitch=30, RAnklePitch=30), "smooth"),
            (0.96, READY_2H, "smooth"),
        ],
    }

    clips["AIR_DIVE"] = {
        "duration": 0.65,
        "keyframes": [
            # Mid-air meteor plunge tuck (loops visually during descent via time hold)
            (0.00, p(READY_2H, RootY=0.20, RootZ=0.06, RootPitch=16, WaistPitch=22, NeckPitch=-18,
                     RShPitch=164, RShYaw=-16, RShRoll=16, RElbow=26, RWristPitch=-30,
                     LShPitch=160, LShYaw=16, LShRoll=-16, LElbow=26, LWristPitch=-28,
                     LHipPitch=36, LKnee=-76, RHipPitch=-14, RKnee=-62), "in"),
            (0.30, p(READY_2H, RootY=-0.10, RootZ=-0.18, RootPitch=-22, WaistPitch=-22, NeckPitch=18,
                     RShPitch=148, RShYaw=-10, RShRoll=12, RElbow=18, RWristPitch=10,
                     LShPitch=144, LShYaw=10, LShRoll=-12, LElbow=18, LWristPitch=8,
                     LHipPitch=48, LKnee=-84, RHipPitch=-22, RKnee=-70), "snap"),
            # Hard landing compression crater punch
            (0.42, p(READY_2H, RootY=-0.92, RootZ=-0.38, RootPitch=-42, WaistPitch=-38, NeckPitch=36,
                     RShPitch=16, RShYaw=8, RShRoll=10, RElbow=14, RWristPitch=56,
                     LShPitch=20, LShYaw=-8, LShRoll=-10, LElbow=16, LWristPitch=52,
                     LHipPitch=84, LKnee=-118, RHipPitch=-40, RKnee=-92, LAnklePitch=36, RAnklePitch=36), "out"),
            (0.65, READY_2H, "smooth"),
        ],
    }
    return clips


def sample_clip(spec):
    dur = spec["duration"]
    kfs = spec["keyframes"]
    n_frames = max(2, int(round(dur * FPS)) + 1)
    frames = []
    for fi in range(n_frames):
        t = min(dur, fi / FPS)
        # Locate bracket
        seg_i = 0
        for i in range(len(kfs) - 1):
            if t >= kfs[i][0] and t <= kfs[i + 1][0] + 1e-6:
                seg_i = i
                break
        t0, d0, mode = kfs[seg_i]
        t1, d1, _ = kfs[min(seg_i + 1, len(kfs) - 1)]
        u = 0.0 if t1 <= t0 else (t - t0) / (t1 - t0)
        pd = slerp_pose_dict(d0, d1, u, mode)
        bt = pilot.pose_to_bone_transforms(pd)
        rec = {}
        for bname in BONES:
            loc, q = bt[bname]
            # Round to 4 decimals to keep Luau module compact & fast
            if bname == "LowerTorso":
                rec[bname] = [round(loc.x, 4), round(loc.y, 4), round(loc.z, 4),
                              round(q.x, 4), round(q.y, 4), round(q.z, 4), round(q.w, 4)]
            else:
                rec[bname] = [round(q.x, 4), round(q.y, 4), round(q.z, 4), round(q.w, 4)]
        frames.append(rec)
    return {"duration": dur, "fps": FPS, "frames": frames}


def build_fk_r15_preview(sampled_clips):
    """Build a crisp Workbench/EEVEE contact sheet showing anticipation + impact frames for 6 hero clips."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 640
    world = bpy.data.worlds.new("AnimW")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.11, 0.13, 0.18, 1.0)
    scene.world = world

    def mat(n, rgb):
        m = bpy.data.materials.new(n); m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rgb, 1.0)
        b.inputs["Roughness"].default_value = 0.45
        return m

    m_body = mat("Body", (0.76, 0.79, 0.85))
    m_dark = mat("Dark", (0.20, 0.23, 0.29))
    m_acc  = mat("Acc",  (1.00, 0.62, 0.16))

    # Roblox (+X R, +Y U, +Z B) -> Blender (+X R, -Y Fwd => Y = -Z_r, +Z U => Z = Y_r)
    def rbx_to_bl_vec(v):
        return Vector((v[0], v[2], v[1]))

    def rbx_q_to_bl_mat(q_xyzw):
        q = Quaternion((q_xyzw[3], q_xyzw[0], q_xyzw[1], q_xyzw[2])).normalized()
        m3 = q.to_matrix()
        # Basis change C: v_bl = C @ v_rbx, C = [[1,0,0],[0,0,1],[0,1,0]]
        C = Matrix(((1, 0, 0), (0, 0, 1), (0, 1, 0)))
        return (C @ m3 @ C.transposed()).to_4x4()

    # Exact rest offsets in Roblox coords (matching Studio dump!)
    CHAIN = [
        ("LowerTorso",    None,            (0, -1.00, 0),    (0, -0.20, 0)),
        ("UpperTorso",    "LowerTorso",    (0,  0.20, 0),    (0, -0.85, 0)),
        ("Head",          "UpperTorso",    (0,  0.85, 0),    (0, -0.58, 0)),
        ("RightUpperArm", "UpperTorso",    (0.97, 0.60, 0),  (-0.50, 0.42, 0)),
        ("RightLowerArm", "RightUpperArm", (0, -0.36, 0),    (0,  0.27, 0)),
        ("RightHand",     "RightLowerArm", (0, -0.53, 0),    (0,  0.13, 0)),
        ("LeftUpperArm",  "UpperTorso",    (-0.97, 0.60, 0), (0.50, 0.42, 0)),
        ("LeftLowerArm",  "LeftUpperArm",  (0, -0.35, 0),    (0,  0.27, 0)),
        ("LeftHand",      "LeftLowerArm",  (0, -0.53, 0),    (0,  0.13, 0)),
        ("RightUpperLeg", "LowerTorso",    (0.50, -0.20, 0), (0,  0.47, 0)),
        ("RightLowerLeg", "RightUpperLeg", (0, -0.45, 0),    (0,  0.41, 0)),
        ("RightFoot",     "RightLowerLeg", (0, -0.60, 0),    (0,  0.11, 0)),
        ("LeftUpperLeg",  "LowerTorso",    (-0.50, -0.20, 0),(0,  0.47, 0)),
        ("LeftLowerLeg",  "LeftUpperLeg",  (0, -0.45, 0),    (0,  0.41, 0)),
        ("LeftFoot",      "LeftLowerLeg",  (0, -0.60, 0),    (0,  0.11, 0)),
    ]

    def spawn_pose(frame_data, x_off, sword_len=3.6):
        world_t = {"HRP": Matrix.Translation((x_off, 0.0, 3.0))}
        for bname, parent, a0, a1 in CHAIN:
            pname = parent or "HRP"
            d = frame_data[bname]
            if bname == "LowerTorso":
                loc = rbx_to_bl_vec(d[:3])
                rot = rbx_q_to_bl_mat(d[3:])
            else:
                loc = Vector((0, 0, 0))
                rot = rbx_q_to_bl_mat(d)
            m0 = Matrix.Translation(rbx_to_bl_vec(a0))
            m1_inv = Matrix.Translation(-rbx_to_bl_vec(a1))
            wt = world_t[pname] @ m0 @ Matrix.Translation(loc) @ rot @ m1_inv
            world_t[bname] = wt
            sx, sy, sz = PART_SIZES[bname]
            bpy.ops.mesh.primitive_cube_add(size=1.0)
            o = bpy.context.active_object
            o.scale = (sx * 0.92, sz * 0.92, sy * 0.92)
            o.matrix_world = wt @ Matrix.Diagonal((sx * 0.92, sz * 0.92, sy * 0.92, 1.0))
            o.data.materials.append(m_dark if "Torso" in bname or "Leg" in bname else m_body)
        # Weapon blade proxy on RightHand pointing forward/up!
        rh = world_t["RightHand"]
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        sw = bpy.context.active_object
        sw.matrix_world = rh @ Matrix.Translation((0.0, -sword_len * 0.5, -0.15)) @ Matrix.Diagonal((0.18, sword_len, 0.32, 1.0))
        sw.data.materials.append(m_acc)

    show = [
        ("GS_1", 0.45), ("GS_3", 0.49), ("WH_1", 0.50),
        ("HB_1", 0.46), ("TK_1", 0.50), ("GROUND_SLAM", 0.58),
    ]
    for i, (cn, frac) in enumerate(show):
        fr_list = sampled_clips[cn]["frames"]
        fr = fr_list[min(len(fr_list) - 1, int(frac * (len(fr_list) - 1)))]
        spawn_pose(fr, -11.5 + i * 4.6, 4.4 if cn == "HB_1" else 3.2)

    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    fl = bpy.context.active_object; fl.data.materials.append(mat("Floor", (0.18, 0.20, 0.25)))
    bpy.ops.object.light_add(type="SUN", location=(6, -12, 14))
    bpy.context.active_object.data.energy = 3.5
    bpy.context.active_object.rotation_euler = (math.radians(52), 0, math.radians(24))
    cd = bpy.data.cameras.new("ACam"); cd.lens = 30
    cam = bpy.data.objects.new("ACam", cd); scene.collection.objects.link(cam)
    cam.location = Vector((2.5, -24.0, 6.2))
    cam.rotation_euler = (Vector((0.0, 0.0, 2.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    out = os.path.join(OUT_DIR, "preview_hzd_anims.png")
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED {out}")


def main():
    clips = build_clips()
    sampled = {name: sample_clip(spec) for name, spec in clips.items()}
    jpath = os.path.join(OUT_DIR, "hzd_combat_anims.json")
    with open(jpath, "w", encoding="utf-8") as f:
        json.dump(sampled, f, separators=(",", ":"))
    size_kb = os.path.getsize(jpath) / 1024.0
    print(f"EXPORTED hzd_combat_anims.json: clips={len(sampled)} size={size_kb:.1f} KB")
    build_fk_r15_preview(sampled)


if __name__ == "__main__":
    main()
