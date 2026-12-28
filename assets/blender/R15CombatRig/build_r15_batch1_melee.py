"""
Blender 5.2.1 LTS headless Batch 1 Animation Suite: Core Duel + Free-Flow Melee Combat.

Generates 31 new unique Scrap-Brawler 1-Hand animations (58 .rbxmx clips with R/L Auto-Mirror
for blade-wielding clips + 1 version for symmetric 4-dir dodges), plus .fbx backups,
R15Batch1Melee.blend, batch1_specs.json metadata, and 3 EEVEE contact sheets for visual QA.

Reuses the exact 1:1 Roblox axis-identity R15 rig and exporter from build_r15_pilot_anims.py.
"""

import json
import os
import sys
import xml.etree.ElementTree as ET
import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_pilot_anims as pilot

EXPORT_RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")
EXPORT_FBX_DIR = os.path.join(SCRIPT_DIR, "fbx")
FRAMES_TMP_DIR = os.path.join(SCRIPT_DIR, "_tmp_frames_b1")
os.makedirs(EXPORT_RBXMX_DIR, exist_ok=True)
os.makedirs(EXPORT_FBX_DIR, exist_ok=True)
os.makedirs(FRAMES_TMP_DIR, exist_ok=True)

FPS = pilot.FPS
UPPER_ONLY = pilot.UPPER_BODY_ONLY_SET

# Enum.AnimationPriority tokens: Action = 2, Action2 = 3, Action3 = 4, Action4 = 5
PRIO_ACTION = 2
PRIO_ACTION2 = 3
PRIO_ACTION3 = 4


# ---------------------------------------------------------------------------
# 1. Pose Helpers & Shared Guard Anchors (Clean, Head/Chest-Safe Silhouettes)
# ---------------------------------------------------------------------------
def p(base: dict, **overrides) -> dict:
    d = dict(base)
    d.update(overrides)
    return d


GUARD_RIGHT = {
    "RootY": -0.06, "RootZ": 0.02, "RootPitch": -4, "RootYaw": -14, "RootRoll": -2,
    "WaistPitch": -4, "WaistYaw": -12, "WaistRoll": -2,
    "NeckPitch": -4, "NeckYaw": 22,
    "RShPitch": 56, "RShYaw": -24, "RShRoll": 18, "RElbow": 50, "RWristPitch": 10, "RWristRoll": -14,
    "LShPitch": 36, "LShYaw": 18, "LShRoll": -16, "LElbow": 56, "LWristPitch": 0, "LWristRoll": 8,
    "LHipPitch": 16, "LHipYaw": -8, "LHipRoll": -10, "LKnee": -22, "LAnklePitch": 10,
    "RHipPitch": -10, "RHipYaw": 12, "RHipRoll": 10, "RKnee": -16, "RAnklePitch": 12,
}

GUARD_LEFT = {
    "RootY": -0.06, "RootZ": 0.02, "RootPitch": -4, "RootYaw": 16, "RootRoll": 2,
    "WaistPitch": -4, "WaistYaw": 14, "WaistRoll": 2,
    "NeckPitch": -4, "NeckYaw": -24,
    "RShPitch": 68, "RShYaw": 34, "RShRoll": 16, "RElbow": 54, "RWristPitch": 12, "RWristRoll": 24,
    "LShPitch": 28, "LShYaw": -18, "LShRoll": -24, "LElbow": 52, "LWristPitch": 0, "LWristRoll": -8,
    "LHipPitch": -8, "LHipYaw": -10, "LHipRoll": -10, "LKnee": -18, "LAnklePitch": 12,
    "RHipPitch": 16, "RHipYaw": 8, "RHipRoll": 10, "RKnee": -22, "RAnklePitch": 10,
}

GUARD_TOP = {
    "RootY": -0.05, "RootZ": 0.04, "RootPitch": -2, "RootYaw": -8, "RootRoll": 0,
    "WaistPitch": -2, "WaistYaw": -8, "WaistRoll": 0,
    "NeckPitch": -2, "NeckYaw": 14,
    "RShPitch": 102, "RShYaw": -14, "RShRoll": 24, "RElbow": 26, "RWristPitch": -26, "RWristRoll": 12,
    "LShPitch": 44, "LShYaw": 20, "LShRoll": -18, "LElbow": 62, "LWristPitch": 0, "LWristRoll": 6,
    "LHipPitch": 14, "LHipYaw": -6, "LHipRoll": -10, "LKnee": -20, "LAnklePitch": 10,
    "RHipPitch": -8, "RHipYaw": 10, "RHipRoll": 10, "RKnee": -16, "RAnklePitch": 10,
}

FREEFLOW_IDLE = {
    "RootY": -0.06, "RootZ": 0.0, "RootPitch": -4, "RootYaw": -12, "RootRoll": 0,
    "WaistPitch": -4, "WaistYaw": -10, "WaistRoll": 0,
    "NeckPitch": -4, "NeckYaw": 18,
    "RShPitch": 32, "RShYaw": -16, "RShRoll": 16, "RElbow": 38, "RWristPitch": 4, "RWristRoll": -8,
    "LShPitch": 24, "LShYaw": 10, "LShRoll": -14, "LElbow": 42, "LWristPitch": 0, "LWristRoll": 4,
    "LHipPitch": 14, "LHipYaw": -6, "LHipRoll": -8, "LKnee": -18, "LAnklePitch": 8,
    "RHipPitch": -8, "RHipYaw": 8, "RHipRoll": 8, "RKnee": -14, "RAnklePitch": 10,
}


# ---------------------------------------------------------------------------
# 2. All 31 New Unique Batch 1 Clip Specifications
#    Each entry:
#      key, duration, looped, priority_token, priority_name, mirror_lr,
#      upper_only, fade_in, fade_out, has_recovery_tail, markers, keyframes
# ---------------------------------------------------------------------------
def build_batch1_clip_specs() -> list[dict]:
    clips: list[dict] = []

    def add(
        key: str,
        duration: float,
        looped: bool,
        prio_tok: int,
        prio_name: str,
        mirror_lr: bool,
        upper_only: bool,
        fade_in: float,
        fade_out: float,
        has_tail: bool,
        markers: list,
        keyframes: list,
    ):
        clips.append(
            {
                "key": key,
                "duration": duration,
                "looped": looped,
                "priority_token": prio_tok,
                "priority_name": prio_name,
                "mirror_lr": mirror_lr,
                "upper_only": upper_only,
                "fade_in": fade_in,
                "fade_out": fade_out,
                "has_recovery_tail": has_tail,
                "markers": markers,
                "keyframes": keyframes,
            }
        )

    # ===== GROUP 1: DUEL GUARD STANCES (LOOPED, LAYER 1) =====
    add(
        "DuelGuard_Top", 1.40, True, PRIO_ACTION, "Action", True, True, 0.12, 0.14, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_TOP),
            (0.70, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.09, WaistPitch=-5, RShPitch=106, RElbow=30, RWristPitch=-28, LShPitch=48, LElbow=66)),
            (1.40, "AUTO_CLAMPED", GUARD_TOP),
        ],
    )
    add(
        "DuelGuard_Left", 1.40, True, PRIO_ACTION, "Action", True, True, 0.12, 0.14, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_LEFT),
            (0.70, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.09, WaistPitch=-7, RShPitch=72, RShYaw=36, RElbow=58, LShPitch=32)),
            (1.40, "AUTO_CLAMPED", GUARD_LEFT),
        ],
    )
    add(
        "DuelGuard_Right", 1.40, True, PRIO_ACTION, "Action", True, True, 0.12, 0.14, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.70, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.09, WaistPitch=-7, RShPitch=60, RShYaw=-26, RElbow=54, LShPitch=40)),
            (1.40, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )

    # ===== GROUP 2: DUEL LIGHT / CHAIN ATTACKS (8 NEW + PILOT Right_1) =====
    # Standard Light = 0.64s strike + 0.26s calm recovery tail = 0.90s
    light_markers = lambda tag: [(0.37, "WhipStart", tag), (0.50, "VisualImpact", tag), (0.58, "Impact", tag)]

    # Right 2: Low-Right rising diagonal uppercut cleave
    add(
        "DuelAttack_Right_2", 0.90, False, PRIO_ACTION3, "Action3", True, True, 0.06, 0.14, True, light_markers("Right_2"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.18, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.16, RootZ=0.14, RootPitch=-8, RootYaw=-30, WaistYaw=-28, NeckYaw=46, RShPitch=26, RShYaw=-50, RShRoll=48, RElbow=34, RWristPitch=-14, RWristRoll=-26, LShPitch=44, LShYaw=28)),
            (0.37, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.20, RootZ=0.18, RootPitch=-10, RootYaw=-36, WaistYaw=-34, NeckYaw=54, RShPitch=20, RShYaw=-58, RShRoll=54, RElbow=38, RWristPitch=-20, RWristRoll=-32, LShPitch=50, LShYaw=32)),
            (0.44, "FREE", p(GUARD_RIGHT, RootY=-0.12, RootZ=-0.18, RootPitch=-4, RootYaw=6, WaistPitch=4, WaistYaw=10, NeckYaw=-12, RShPitch=74, RShYaw=-4, RShRoll=26, RElbow=16, RWristPitch=10, RWristRoll=20, LShPitch=14, LShYaw=-16, LShRoll=-30)),
            (0.50, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.04, RootZ=-0.22, RootPitch=4, RootYaw=28, WaistPitch=8, WaistYaw=26, NeckYaw=-42, RShPitch=116, RShYaw=24, RShRoll=18, RElbow=22, RWristPitch=24, RWristRoll=28, LShPitch=-18, LShYaw=-26, LShRoll=-34)),
            (0.58, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.05, RootZ=-0.20, RootPitch=2, RootYaw=32, WaistPitch=6, WaistYaw=28, NeckYaw=-46, RShPitch=120, RShYaw=28, RShRoll=18, RElbow=26, RWristPitch=22, RWristRoll=26, LShPitch=-22, LShYaw=-28, LShRoll=-34)),
            (0.74, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.08, RootZ=-0.04, RootYaw=6, WaistYaw=4, NeckYaw=-6, RShPitch=78, RShYaw=-2, RShRoll=20, RElbow=44, RWristPitch=12, RWristRoll=4)),
            (0.90, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )

    # Right 3: Full-torque horizontal finisher rip
    add(
        "DuelAttack_Right_3", 0.90, False, PRIO_ACTION3, "Action3", True, True, 0.06, 0.14, True, light_markers("Right_3"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.18, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.12, RootZ=0.16, RootYaw=-34, WaistYaw=-32, NeckYaw=52, RShPitch=72, RShYaw=-58, RShRoll=58, RElbow=30, RWristPitch=16, RWristRoll=16, LShPitch=50, LShYaw=30)),
            (0.37, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.16, RootZ=0.22, RootYaw=-42, WaistYaw=-38, NeckYaw=62, RShPitch=78, RShYaw=-66, RShRoll=64, RElbow=34, RWristPitch=20, RWristRoll=18, LShPitch=56, LShYaw=36)),
            (0.44, "FREE", p(GUARD_RIGHT, RootY=-0.20, RootZ=-0.22, RootPitch=-12, RootYaw=8, WaistPitch=-12, WaistYaw=12, NeckYaw=-14, RShPitch=84, RShYaw=-4, RShRoll=24, RElbow=14, RWristPitch=-16, RWristRoll=28, LShPitch=18, LShYaw=-16, LShRoll=-32)),
            (0.50, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.20, RootZ=-0.26, RootPitch=-14, RootYaw=32, WaistPitch=-14, WaistYaw=30, NeckYaw=-46, RShPitch=62, RShYaw=32, RShRoll=14, RElbow=18, RWristPitch=-32, RWristRoll=36, LShPitch=-22, LShYaw=-30, LShRoll=-36)),
            (0.58, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.18, RootZ=-0.24, RootPitch=-12, RootYaw=38, WaistPitch=-12, WaistYaw=34, NeckYaw=-52, RShPitch=54, RShYaw=36, RShRoll=14, RElbow=24, RWristPitch=-36, RWristRoll=38, LShPitch=-26, LShYaw=-32, LShRoll=-36)),
            (0.74, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.10, RootZ=-0.06, RootYaw=8, WaistYaw=6, NeckYaw=-8, RShPitch=50, RShYaw=4, RShRoll=18, RElbow=44)),
            (0.90, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )

    # Left 1: Clean outside-left backhand sweep (left-to-right, zero chest clip!)
    add(
        "DuelAttack_Left_1", 0.90, False, PRIO_ACTION3, "Action3", True, True, 0.06, 0.14, True, light_markers("Left_1"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_LEFT),
            (0.18, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.10, RootZ=0.14, RootYaw=28, WaistYaw=26, NeckYaw=-42, RShPitch=80, RShYaw=38, RShRoll=20, RElbow=48, RWristPitch=20, RWristRoll=34, LShPitch=20, LShYaw=-28, LShRoll=-32)),
            (0.37, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.14, RootZ=0.18, RootYaw=34, WaistYaw=32, NeckYaw=-50, RShPitch=86, RShYaw=42, RShRoll=22, RElbow=52, RWristPitch=26, RWristRoll=38, LShPitch=14, LShYaw=-34, LShRoll=-36)),
            (0.44, "FREE", p(GUARD_LEFT, RootY=-0.16, RootZ=-0.18, RootPitch=-10, RootYaw=-4, WaistPitch=-10, WaistYaw=-6, NeckYaw=8, RShPitch=82, RShYaw=4, RShRoll=24, RElbow=16, RWristPitch=-16, RWristRoll=-18, LShPitch=38, LShYaw=16, LShRoll=-20)),
            (0.50, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.16, RootZ=-0.22, RootPitch=-12, RootYaw=-28, WaistPitch=-12, WaistYaw=-26, NeckYaw=42, RShPitch=56, RShYaw=-42, RShRoll=44, RElbow=18, RWristPitch=-30, RWristRoll=-32, LShPitch=48, LShYaw=28, LShRoll=-22)),
            (0.58, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.14, RootZ=-0.20, RootPitch=-10, RootYaw=-34, WaistPitch=-10, WaistYaw=-30, NeckYaw=48, RShPitch=48, RShYaw=-48, RShRoll=48, RElbow=24, RWristPitch=-34, RWristRoll=-34, LShPitch=52, LShYaw=32, LShRoll=-24)),
            (0.74, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.08, RootZ=-0.04, RootYaw=-6, WaistYaw=-4, NeckYaw=8, RShPitch=60, RShYaw=-4, RShRoll=20, RElbow=44)),
            (0.90, "AUTO_CLAMPED", GUARD_LEFT),
        ],
    )

    # Left 2: Low-left rising diagonal backhand
    add(
        "DuelAttack_Left_2", 0.90, False, PRIO_ACTION3, "Action3", True, True, 0.06, 0.14, True, light_markers("Left_2"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_LEFT),
            (0.18, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.16, RootZ=0.14, RootPitch=-8, RootYaw=30, WaistYaw=28, NeckYaw=-44, RShPitch=48, RShYaw=38, RShRoll=18, RElbow=44, RWristPitch=-12, RWristRoll=32, LShPitch=14, LShYaw=-28, LShRoll=-32)),
            (0.37, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.20, RootZ=0.18, RootPitch=-10, RootYaw=36, WaistYaw=34, NeckYaw=-52, RShPitch=42, RShYaw=42, RShRoll=20, RElbow=48, RWristPitch=-18, RWristRoll=36, LShPitch=10, LShYaw=-32, LShRoll=-36)),
            (0.44, "FREE", p(GUARD_LEFT, RootY=-0.12, RootZ=-0.16, RootPitch=-2, RootYaw=-4, WaistPitch=4, WaistYaw=-8, NeckYaw=10, RShPitch=84, RShYaw=2, RShRoll=24, RElbow=16, RWristPitch=10, RWristRoll=-18, LShPitch=38, LShYaw=18)),
            (0.50, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.04, RootZ=-0.20, RootPitch=4, RootYaw=-28, WaistPitch=8, WaistYaw=-26, NeckYaw=42, RShPitch=114, RShYaw=-44, RShRoll=48, RElbow=20, RWristPitch=22, RWristRoll=-26, LShPitch=50, LShYaw=28)),
            (0.58, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.05, RootZ=-0.18, RootPitch=2, RootYaw=-32, WaistPitch=6, WaistYaw=-28, NeckYaw=46, RShPitch=118, RShYaw=-48, RShRoll=50, RElbow=24, RWristPitch=20, RWristRoll=-24, LShPitch=52, LShYaw=30)),
            (0.74, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.08, RootZ=-0.04, RootYaw=-4, WaistYaw=-4, NeckYaw=6, RShPitch=82, RShYaw=4, RShRoll=20, RElbow=44)),
            (0.90, "AUTO_CLAMPED", GUARD_LEFT),
        ],
    )

    # Left 3: Full-torque horizontal backhand finisher
    add(
        "DuelAttack_Left_3", 0.90, False, PRIO_ACTION3, "Action3", True, True, 0.06, 0.14, True, light_markers("Left_3"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_LEFT),
            (0.18, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.12, RootZ=0.16, RootYaw=34, WaistYaw=32, NeckYaw=-50, RShPitch=82, RShYaw=40, RShRoll=22, RElbow=50, RWristPitch=24, RWristRoll=38, LShPitch=12, LShYaw=-32, LShRoll=-36)),
            (0.37, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.16, RootZ=0.22, RootYaw=40, WaistYaw=36, NeckYaw=-58, RShPitch=88, RShYaw=44, RShRoll=24, RElbow=54, RWristPitch=28, RWristRoll=42, LShPitch=6, LShYaw=-36, LShRoll=-38)),
            (0.44, "FREE", p(GUARD_LEFT, RootY=-0.20, RootZ=-0.22, RootPitch=-12, RootYaw=-8, WaistPitch=-12, WaistYaw=-12, NeckYaw=14, RShPitch=80, RShYaw=0, RShRoll=28, RElbow=14, RWristPitch=-18, RWristRoll=-24, LShPitch=42, LShYaw=20)),
            (0.50, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.20, RootZ=-0.26, RootPitch=-14, RootYaw=-34, WaistPitch=-14, WaistYaw=-32, NeckYaw=50, RShPitch=54, RShYaw=-50, RShRoll=52, RElbow=16, RWristPitch=-34, RWristRoll=-36, LShPitch=54, LShYaw=32)),
            (0.58, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.18, RootZ=-0.24, RootPitch=-12, RootYaw=-40, WaistPitch=-12, WaistYaw=-36, NeckYaw=56, RShPitch=46, RShYaw=-56, RShRoll=56, RElbow=22, RWristPitch=-36, RWristRoll=-38, LShPitch=56, LShYaw=36)),
            (0.74, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.10, RootZ=-0.06, RootYaw=-8, WaistYaw=-6, NeckYaw=10, RShPitch=58, RShYaw=-4, RShRoll=22, RElbow=44)),
            (0.90, "AUTO_CLAMPED", GUARD_LEFT),
        ],
    )

    # Top 1: Clean overhead vertical chopper
    add(
        "DuelAttack_Top_1", 0.90, False, PRIO_ACTION3, "Action3", True, True, 0.06, 0.14, True, light_markers("Top_1"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_TOP),
            (0.18, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.02, RootZ=0.14, RootPitch=6, RootYaw=-12, WaistPitch=8, WaistYaw=-12, NeckPitch=-8, NeckYaw=20, RShPitch=118, RShYaw=-16, RShRoll=28, RElbow=24, RWristPitch=-16, RWristRoll=14, LShPitch=52, LShYaw=22)),
            (0.37, "AUTO_CLAMPED", p(GUARD_TOP, RootY=0.00, RootZ=0.18, RootPitch=10, RootYaw=-16, WaistPitch=12, WaistYaw=-14, NeckPitch=-10, NeckYaw=24, RShPitch=126, RShYaw=-20, RShRoll=32, RElbow=26, RWristPitch=-12, RWristRoll=16, LShPitch=58, LShYaw=26)),
            (0.44, "FREE", p(GUARD_TOP, RootY=-0.16, RootZ=-0.18, RootPitch=-10, RootYaw=4, WaistPitch=-12, WaistYaw=6, NeckPitch=6, NeckYaw=-6, RShPitch=92, RShYaw=0, RShRoll=14, RElbow=16, RWristPitch=-14, RWristRoll=4, LShPitch=18, LShYaw=-12, LShRoll=-26)),
            (0.50, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.20, RootZ=-0.24, RootPitch=-14, RootYaw=12, WaistPitch=-14, WaistYaw=12, NeckPitch=8, NeckYaw=-18, RShPitch=52, RShYaw=14, RShRoll=12, RElbow=20, RWristPitch=-26, RWristRoll=10, LShPitch=-18, LShYaw=-24, LShRoll=-30)),
            (0.58, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.18, RootZ=-0.22, RootPitch=-12, RootYaw=14, WaistPitch=-12, WaistYaw=14, NeckPitch=6, NeckYaw=-20, RShPitch=48, RShYaw=16, RShRoll=12, RElbow=24, RWristPitch=-28, RWristRoll=12, LShPitch=-22, LShYaw=-26, LShRoll=-32)),
            (0.74, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.10, RootZ=-0.04, RootPitch=-6, RootYaw=2, WaistPitch=-6, WaistYaw=2, RShPitch=76, RShYaw=-6, RShRoll=20, RElbow=34, RWristPitch=-16)),
            (0.90, "AUTO_CLAMPED", GUARD_TOP),
        ],
    )

    # Top 2: Steep angled executioner chop (high-right to low-left)
    add(
        "DuelAttack_Top_2", 0.90, False, PRIO_ACTION3, "Action3", True, True, 0.06, 0.14, True, light_markers("Top_2"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_TOP),
            (0.18, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.04, RootZ=0.14, RootPitch=8, RootYaw=-22, WaistPitch=8, WaistYaw=-20, NeckYaw=34, RShPitch=112, RShYaw=-34, RShRoll=42, RElbow=24, RWristPitch=-14, RWristRoll=16, LShPitch=54, LShYaw=26)),
            (0.37, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.02, RootZ=0.20, RootPitch=10, RootYaw=-28, WaistPitch=10, WaistYaw=-24, NeckYaw=42, RShPitch=120, RShYaw=-40, RShRoll=46, RElbow=26, RWristPitch=-10, RWristRoll=18, LShPitch=60, LShYaw=30)),
            (0.44, "FREE", p(GUARD_TOP, RootY=-0.16, RootZ=-0.18, RootPitch=-10, RootYaw=4, WaistPitch=-12, WaistYaw=8, NeckYaw=-10, RShPitch=86, RShYaw=-2, RShRoll=18, RElbow=16, RWristPitch=-16, RWristRoll=14, LShPitch=16, LShYaw=-16, LShRoll=-28)),
            (0.50, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.20, RootZ=-0.24, RootPitch=-14, RootYaw=24, WaistPitch=-14, WaistYaw=22, NeckYaw=-34, RShPitch=50, RShYaw=28, RShRoll=14, RElbow=20, RWristPitch=-28, RWristRoll=24, LShPitch=-20, LShYaw=-26, LShRoll=-32)),
            (0.58, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.18, RootZ=-0.22, RootPitch=-12, RootYaw=28, WaistPitch=-12, WaistYaw=24, NeckYaw=-38, RShPitch=46, RShYaw=32, RShRoll=14, RElbow=24, RWristPitch=-30, RWristRoll=26, LShPitch=-24, LShYaw=-28, LShRoll=-34)),
            (0.74, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.10, RootZ=-0.04, RootPitch=-6, RootYaw=6, WaistPitch=-6, WaistYaw=4, RShPitch=74, RShYaw=-4, RShRoll=20, RElbow=34, RWristPitch=-14)),
            (0.90, "AUTO_CLAMPED", GUARD_TOP),
        ],
    )

    # Top 3: Full-leverage skull-splitter finisher
    add(
        "DuelAttack_Top_3", 0.90, False, PRIO_ACTION3, "Action3", True, True, 0.06, 0.14, True, light_markers("Top_3"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_TOP),
            (0.18, "AUTO_CLAMPED", p(GUARD_TOP, RootY=0.02, RootZ=0.16, RootPitch=10, RootYaw=-16, WaistPitch=12, WaistYaw=-14, NeckPitch=-10, NeckYaw=24, RShPitch=122, RShYaw=-22, RShRoll=32, RElbow=24, RWristPitch=-14, RWristRoll=14, LShPitch=62, LShYaw=24)),
            (0.37, "AUTO_CLAMPED", p(GUARD_TOP, RootY=0.06, RootZ=0.22, RootPitch=12, RootYaw=-20, WaistPitch=14, WaistYaw=-18, NeckPitch=-12, NeckYaw=30, RShPitch=130, RShYaw=-26, RShRoll=36, RElbow=26, RWristPitch=-10, RWristRoll=16, LShPitch=68, LShYaw=28)),
            (0.44, "FREE", p(GUARD_TOP, RootY=-0.20, RootZ=-0.22, RootPitch=-14, RootYaw=4, WaistPitch=-14, WaistYaw=8, NeckPitch=8, NeckYaw=-8, RShPitch=90, RShYaw=0, RShRoll=14, RElbow=14, RWristPitch=-18, RWristRoll=6, LShPitch=12, LShYaw=-16, LShRoll=-30)),
            (0.50, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.24, RootZ=-0.26, RootPitch=-16, RootYaw=16, WaistPitch=-16, WaistYaw=16, NeckPitch=10, NeckYaw=-22, RShPitch=48, RShYaw=18, RShRoll=12, RElbow=18, RWristPitch=-28, RWristRoll=14, LShPitch=-26, LShYaw=-28, LShRoll=-34)),
            (0.58, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.22, RootZ=-0.24, RootPitch=-14, RootYaw=18, WaistPitch=-14, WaistYaw=18, NeckPitch=8, NeckYaw=-24, RShPitch=44, RShYaw=20, RShRoll=12, RElbow=22, RWristPitch=-30, RWristRoll=16, LShPitch=-28, LShYaw=-30, LShRoll=-34)),
            (0.74, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.12, RootZ=-0.06, RootPitch=-8, RootYaw=4, WaistPitch=-8, WaistYaw=4, RShPitch=74, RShYaw=-6, RShRoll=20, RElbow=34, RWristPitch=-16)),
            (0.90, "AUTO_CLAMPED", GUARD_TOP),
        ],
    )

    # ===== GROUP 3: DUEL DEDICATED HEAVY ATTACKS (3 BRUTAL CLIPS) =====
    # Heavy = 0.94s strike + 0.32s heavy recovery tail = 1.26s
    heavy_markers = lambda tag: [(0.56, "WhipStart", tag), (0.75, "VisualImpact", tag), (0.86, "Impact", tag)]

    # Top Heavy: Towering arched-back overhead crusher crashing cleanly down above ground
    add(
        "DuelAttack_Top_Heavy", 1.26, False, PRIO_ACTION3, "Action3", True, True, 0.08, 0.16, True, heavy_markers("Top_Heavy"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_TOP),
            (0.28, "AUTO_CLAMPED", p(GUARD_TOP, RootY=0.04, RootZ=0.20, RootPitch=10, RootYaw=-18, WaistPitch=12, WaistYaw=-16, NeckPitch=-12, NeckYaw=26, RShPitch=122, RShYaw=-24, RShRoll=34, RElbow=22, RWristPitch=-16, RWristRoll=14, LShPitch=64, LShYaw=26)),
            (0.56, "AUTO_CLAMPED", p(GUARD_TOP, RootY=0.08, RootZ=0.26, RootPitch=14, RootYaw=-24, WaistPitch=16, WaistYaw=-22, NeckPitch=-16, NeckYaw=34, RShPitch=132, RShYaw=-28, RShRoll=38, RElbow=24, RWristPitch=-12, RWristRoll=16, LShPitch=72, LShYaw=32)),
            (0.66, "FREE", p(GUARD_TOP, RootY=-0.20, RootZ=-0.22, RootPitch=-14, RootYaw=6, WaistPitch=-16, WaistYaw=8, NeckPitch=10, NeckYaw=-10, RShPitch=92, RShYaw=0, RShRoll=14, RElbow=14, RWristPitch=-18, RWristRoll=8, LShPitch=10, LShYaw=-18, LShRoll=-32)),
            (0.75, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.26, RootZ=-0.28, RootPitch=-18, RootYaw=20, WaistPitch=-16, WaistYaw=20, NeckPitch=12, NeckYaw=-28, RShPitch=48, RShYaw=22, RShRoll=14, RElbow=18, RWristPitch=-26, RWristRoll=18, LShPitch=-30, LShYaw=-32, LShRoll=-38)),
            (0.86, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.24, RootZ=-0.26, RootPitch=-16, RootYaw=24, WaistPitch=-14, WaistYaw=22, NeckPitch=10, NeckYaw=-32, RShPitch=44, RShYaw=24, RShRoll=14, RElbow=22, RWristPitch=-26, RWristRoll=18, LShPitch=-32, LShYaw=-34, LShRoll=-38)),
            (1.06, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.12, RootZ=-0.08, RootPitch=-8, RootYaw=6, WaistPitch=-8, WaistYaw=6, RShPitch=74, RShYaw=-6, RShRoll=22, RElbow=34, RWristPitch=-18)),
            (1.26, "AUTO_CLAMPED", GUARD_TOP),
        ],
    )

    # Right Heavy: Huge wide baseball-bat right-back haul -> massive horizontal cleave
    add(
        "DuelAttack_Right_Heavy", 1.26, False, PRIO_ACTION3, "Action3", True, True, 0.08, 0.16, True, heavy_markers("Right_Heavy"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.28, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.14, RootZ=0.20, RootPitch=6, RootYaw=-38, RootRoll=-8, WaistPitch=8, WaistYaw=-36, WaistRoll=-8, NeckYaw=58, RShPitch=66, RShYaw=-62, RShRoll=62, RElbow=28, RWristPitch=16, RWristRoll=16, LShPitch=54, LShYaw=34)),
            (0.56, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.20, RootZ=0.28, RootPitch=8, RootYaw=-48, RootRoll=-10, WaistPitch=10, WaistYaw=-44, WaistRoll=-10, NeckYaw=68, RShPitch=72, RShYaw=-70, RShRoll=68, RElbow=32, RWristPitch=22, RWristRoll=18, LShPitch=62, LShYaw=40)),
            (0.66, "FREE", p(GUARD_RIGHT, RootY=-0.24, RootZ=-0.24, RootPitch=-14, RootYaw=6, RootRoll=6, WaistPitch=-14, WaistYaw=10, WaistRoll=8, NeckYaw=-14, RShPitch=84, RShYaw=-6, RShRoll=26, RElbow=14, RWristPitch=-18, RWristRoll=24, LShPitch=16, LShYaw=-18, LShRoll=-34)),
            (0.75, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.26, RootZ=-0.30, RootPitch=-18, RootYaw=38, RootRoll=10, WaistPitch=-16, WaistYaw=36, WaistRoll=10, NeckYaw=-54, RShPitch=54, RShYaw=36, RShRoll=14, RElbow=18, RWristPitch=-38, RWristRoll=38, LShPitch=-28, LShYaw=-34, LShRoll=-38)),
            (0.86, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.24, RootZ=-0.28, RootPitch=-16, RootYaw=44, RootRoll=10, WaistPitch=-14, WaistYaw=40, WaistRoll=10, NeckYaw=-60, RShPitch=46, RShYaw=40, RShRoll=14, RElbow=24, RWristPitch=-40, RWristRoll=40, LShPitch=-30, LShYaw=-36, LShRoll=-38)),
            (1.06, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.12, RootZ=-0.08, RootPitch=-6, RootYaw=10, WaistPitch=-6, WaistYaw=8, RShPitch=48, RShYaw=6, RShRoll=18, RElbow=44)),
            (1.26, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )

    # Left Heavy: Massive coiled backhand load -> explosive left-to-right cleaver rip
    add(
        "DuelAttack_Left_Heavy", 1.26, False, PRIO_ACTION3, "Action3", True, True, 0.08, 0.16, True, heavy_markers("Left_Heavy"),
        [
            (0.00, "AUTO_CLAMPED", GUARD_LEFT),
            (0.28, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.14, RootZ=0.20, RootPitch=6, RootYaw=36, RootRoll=8, WaistPitch=8, WaistYaw=34, WaistRoll=8, NeckYaw=-56, RShPitch=84, RShYaw=40, RShRoll=22, RElbow=50, RWristPitch=24, RWristRoll=40, LShPitch=12, LShYaw=-34, LShRoll=-36)),
            (0.56, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.20, RootZ=0.28, RootPitch=8, RootYaw=46, RootRoll=10, WaistPitch=10, WaistYaw=42, WaistRoll=10, NeckYaw=-66, RShPitch=90, RShYaw=44, RShRoll=24, RElbow=54, RWristPitch=30, RWristRoll=44, LShPitch=4, LShYaw=-40, LShRoll=-40)),
            (0.66, "FREE", p(GUARD_LEFT, RootY=-0.24, RootZ=-0.24, RootPitch=-14, RootYaw=-6, RootRoll=-6, WaistPitch=-14, WaistYaw=-10, WaistRoll=-8, NeckYaw=14, RShPitch=82, RShYaw=2, RShRoll=28, RElbow=14, RWristPitch=-20, RWristRoll=-26, LShPitch=44, LShYaw=22)),
            (0.75, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.26, RootZ=-0.30, RootPitch=-18, RootYaw=-38, RootRoll=-10, WaistPitch=-16, WaistYaw=-36, WaistRoll=-10, NeckYaw=54, RShPitch=50, RShYaw=-56, RShRoll=58, RElbow=16, RWristPitch=-36, RWristRoll=-38, LShPitch=58, LShYaw=36)),
            (0.86, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.24, RootZ=-0.28, RootPitch=-16, RootYaw=-44, RootRoll=-10, WaistPitch=-14, WaistYaw=-40, WaistRoll=-10, NeckYaw=60, RShPitch=44, RShYaw=-62, RShRoll=62, RElbow=22, RWristPitch=-38, RWristRoll=-40, LShPitch=62, LShYaw=40)),
            (1.06, "AUTO_CLAMPED", p(GUARD_LEFT, RootY=-0.12, RootZ=-0.08, RootPitch=-6, RootYaw=-10, WaistPitch=-6, WaistYaw=-8, RShPitch=60, RShYaw=-6, RShRoll=22, RElbow=46)),
            (1.26, "AUTO_CLAMPED", GUARD_LEFT),
        ],
    )

    # ===== GROUP 4: DUEL RIPOSTE COUNTERS (2 CLIPS) =====
    add(
        "DuelRiposte_Light", 0.56, False, PRIO_ACTION3, "Action3", True, True, 0.04, 0.12, False,
        [(0.16, "WhipStart", "Riposte_Light"), (0.34, "Impact", "Riposte_Light")],
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.14, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.14, RootZ=0.14, RootYaw=-28, WaistYaw=-26, NeckYaw=42, RShPitch=46, RShYaw=-36, RShRoll=24, RElbow=76, RWristPitch=-18, RWristRoll=6, LShPitch=48, LShYaw=26)),
            (0.28, "FREE", p(GUARD_RIGHT, RootY=-0.18, RootZ=-0.28, RootPitch=-14, RootYaw=18, WaistPitch=-14, WaistYaw=20, NeckYaw=-28, RShPitch=86, RShYaw=12, RShRoll=10, RElbow=12, RWristPitch=-38, RWristRoll=10, LShPitch=-12, LShYaw=-22, LShRoll=-30)),
            (0.38, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.16, RootZ=-0.26, RootPitch=-12, RootYaw=24, WaistPitch=-12, WaistYaw=24, NeckYaw=-34, RShPitch=82, RShYaw=18, RShRoll=12, RElbow=16, RWristPitch=-42, RWristRoll=14, LShPitch=-18, LShYaw=-26, LShRoll=-32)),
            (0.56, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )
    add(
        "DuelRiposte_Heavy", 0.84, False, PRIO_ACTION3, "Action3", True, True, 0.05, 0.14, False,
        [(0.30, "WhipStart", "Riposte_Heavy"), (0.56, "Impact", "Riposte_Heavy")],
        [
            (0.00, "AUTO_CLAMPED", GUARD_TOP),
            (0.28, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.04, RootZ=0.22, RootPitch=10, RootYaw=-32, WaistPitch=10, WaistYaw=-30, NeckYaw=48, RShPitch=120, RShYaw=-42, RShRoll=48, RElbow=24, RWristPitch=-12, RWristRoll=16, LShPitch=62, LShYaw=32)),
            (0.42, "FREE", p(GUARD_TOP, RootY=-0.20, RootZ=-0.24, RootPitch=-14, RootYaw=8, WaistPitch=-14, WaistYaw=10, NeckYaw=-12, RShPitch=84, RShYaw=-2, RShRoll=20, RElbow=14, RWristPitch=-18, RWristRoll=20, LShPitch=12, LShYaw=-18, LShRoll=-32)),
            (0.56, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.22, RootZ=-0.28, RootPitch=-16, RootYaw=34, WaistPitch=-16, WaistYaw=32, NeckYaw=-46, RShPitch=48, RShYaw=34, RShRoll=14, RElbow=20, RWristPitch=-28, RWristRoll=30, LShPitch=-26, LShYaw=-30, LShRoll=-36)),
            (0.84, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )

    # ===== GROUP 5: DUEL REACTIONS (3 CLIPS, LAYER 2) =====
    add(
        "DuelReact_BlockRecoil", 0.36, False, PRIO_ACTION2, "Action2", True, True, 0.04, 0.10, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.10, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.10, RootZ=0.20, RootPitch=10, RootYaw=-24, WaistPitch=12, WaistYaw=-22, NeckPitch=6, NeckYaw=34, RShPitch=74, RShYaw=-42, RShRoll=38, RElbow=66, RWristPitch=26, RWristRoll=-24, LShPitch=54, LShYaw=28)),
            (0.22, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.08, RootZ=0.12, RootPitch=6, RootYaw=-18, WaistPitch=6, WaistYaw=-16, RShPitch=66, RShYaw=-32, RShRoll=28, RElbow=58, RWristPitch=18, RWristRoll=-18)),
            (0.36, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )
    add(
        "DuelReact_ParryDeflect", 0.40, False, PRIO_ACTION2, "Action2", True, True, 0.03, 0.12, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_TOP),
            (0.10, "FREE", p(GUARD_TOP, RootY=-0.12, RootZ=-0.12, RootPitch=-6, RootYaw=18, WaistPitch=-6, WaistYaw=20, NeckYaw=-26, RShPitch=104, RShYaw=22, RShRoll=18, RElbow=36, RWristPitch=18, RWristRoll=30, LShPitch=52, LShYaw=26)),
            (0.24, "AUTO_CLAMPED", p(GUARD_TOP, RootY=-0.10, RootZ=-0.08, RootPitch=-4, RootYaw=14, WaistPitch=-4, WaistYaw=16, NeckYaw=-20, RShPitch=112, RShYaw=16, RShRoll=24, RElbow=42, RWristPitch=20, RWristRoll=22, LShPitch=48, LShYaw=22)),
            (0.40, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )
    add(
        "DuelReact_ParriedStagger", 0.78, False, PRIO_ACTION2, "Action2", True, True, 0.04, 0.16, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.16, "FREE", p(GUARD_RIGHT, RootY=-0.18, RootZ=0.30, RootPitch=18, RootYaw=-36, RootRoll=-10, WaistPitch=20, WaistYaw=-32, WaistRoll=-10, NeckPitch=16, NeckYaw=46, RShPitch=64, RShYaw=-66, RShRoll=64, RElbow=22, RWristPitch=28, RWristRoll=-20, LShPitch=56, LShYaw=-28, LShRoll=-44, LElbow=36)),
            (0.46, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.16, RootZ=0.24, RootPitch=14, RootYaw=-30, RootRoll=-8, WaistPitch=16, WaistYaw=-26, WaistRoll=-8, NeckPitch=12, NeckYaw=38, RShPitch=52, RShYaw=-58, RShRoll=54, RElbow=28, RWristPitch=20, RWristRoll=-16, LShPitch=44, LShYaw=-22, LShRoll=-36, LElbow=42)),
            (0.78, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )

    # ===== GROUP 6: UNIVERSAL 4-DIR DODGES (4 FULL-BODY CLIPS, LAYER 2, NO MIRROR) =====
    add(
        "DuelDodge_Left", 0.42, False, PRIO_ACTION2, "Action2", False, False, 0.04, 0.12, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.16, "FREE", p(GUARD_RIGHT, RootX=-0.32, RootY=-0.26, RootZ=-0.04, RootPitch=-14, RootYaw=14, RootRoll=-16, WaistPitch=-12, WaistYaw=10, WaistRoll=-12, NeckYaw=-16, RShPitch=48, RShYaw=16, RShRoll=16, RElbow=64, LShPitch=44, LShYaw=-18, LShRoll=-32, LHipPitch=36, LHipRoll=-26, LKnee=-54, LAnklePitch=22, RHipPitch=12, RHipRoll=20, RKnee=-34, RAnklePitch=18)),
            (0.28, "AUTO_CLAMPED", p(GUARD_RIGHT, RootX=-0.22, RootY=-0.20, RootPitch=-10, RootYaw=10, RootRoll=-10, WaistPitch=-8, WaistRoll=-8, LHipPitch=28, LHipRoll=-18, LKnee=-42, RHipPitch=4, RKnee=-26)),
            (0.42, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )
    add(
        "DuelDodge_Right", 0.42, False, PRIO_ACTION2, "Action2", False, False, 0.04, 0.12, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.16, "FREE", p(GUARD_RIGHT, RootX=0.32, RootY=-0.26, RootZ=-0.04, RootPitch=-14, RootYaw=-18, RootRoll=16, WaistPitch=-12, WaistYaw=-14, WaistRoll=12, NeckYaw=22, RShPitch=42, RShYaw=-32, RShRoll=32, RElbow=58, LShPitch=54, LShYaw=24, LShRoll=-14, LHipPitch=12, LHipRoll=-20, LKnee=-34, LAnklePitch=18, RHipPitch=36, RHipRoll=26, RKnee=-54, RAnklePitch=22)),
            (0.28, "AUTO_CLAMPED", p(GUARD_RIGHT, RootX=0.22, RootY=-0.20, RootPitch=-10, RootYaw=-12, RootRoll=10, WaistPitch=-8, WaistRoll=8, LHipPitch=4, LKnee=-26, RHipPitch=28, RHipRoll=18, RKnee=-42)),
            (0.42, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )
    add(
        "DuelDodge_Back", 0.42, False, PRIO_ACTION2, "Action2", False, False, 0.04, 0.12, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.16, "FREE", p(GUARD_RIGHT, RootY=-0.22, RootZ=0.34, RootPitch=10, RootYaw=-10, WaistPitch=12, WaistYaw=-8, NeckPitch=-10, RShPitch=62, RShYaw=16, RShRoll=14, RElbow=72, RWristPitch=12, LShPitch=56, LShYaw=22, LShRoll=-14, LElbow=70, LHipPitch=44, LKnee=-62, LAnklePitch=24, RHipPitch=-18, RKnee=-38, RAnklePitch=22)),
            (0.28, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.18, RootZ=0.20, RootPitch=4, WaistPitch=4, LHipPitch=30, LKnee=-42, RHipPitch=-12, RKnee=-26)),
            (0.42, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )
    add(
        "DuelDodge_Forward", 0.42, False, PRIO_ACTION2, "Action2", False, False, 0.04, 0.12, False, [],
        [
            (0.00, "AUTO_CLAMPED", GUARD_RIGHT),
            (0.16, "FREE", p(GUARD_RIGHT, RootY=-0.34, RootZ=-0.30, RootPitch=-24, RootYaw=-16, RootRoll=-6, WaistPitch=-22, WaistYaw=-14, NeckPitch=16, NeckYaw=22, RShPitch=24, RShYaw=-32, RShRoll=28, RElbow=52, LShPitch=64, LShYaw=24, LShRoll=-18, LElbow=66, LHipPitch=56, LKnee=-76, LAnklePitch=28, RHipPitch=-14, RKnee=-52, RAnklePitch=32)),
            (0.28, "AUTO_CLAMPED", p(GUARD_RIGHT, RootY=-0.22, RootZ=-0.16, RootPitch=-14, WaistPitch=-12, NeckPitch=8, LHipPitch=36, LKnee=-50, RHipPitch=-8, RKnee=-32)),
            (0.42, "AUTO_CLAMPED", GUARD_RIGHT),
        ],
    )

    # ===== GROUP 7: FREE-FLOW LOCOMOTION (2 LOOPED CLIPS, LAYER 1) =====
    add(
        "Melee_IdleGuard", 1.60, True, PRIO_ACTION, "Action", True, True, 0.14, 0.16, False, [],
        [
            (0.00, "AUTO_CLAMPED", FREEFLOW_IDLE),
            (0.80, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.10, WaistPitch=-6, RShPitch=36, RElbow=44, LShPitch=28, LElbow=46)),
            (1.60, "AUTO_CLAMPED", FREEFLOW_IDLE),
        ],
    )
    add(
        "Melee_RunSprint", 0.72, True, PRIO_ACTION, "Action", True, True, 0.12, 0.14, False, [],
        [
            (0.00, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.10, RootZ=-0.06, RootPitch=-12, RootYaw=-10, WaistPitch=-12, WaistYaw=-12, NeckPitch=10, NeckYaw=14, RShPitch=-12, RShYaw=-20, RShRoll=24, RElbow=34, RWristPitch=-14, RWristRoll=-12, LShPitch=48, LShYaw=14, LShRoll=-14, LElbow=72)),
            (0.36, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.14, RootZ=-0.08, RootPitch=-14, RootYaw=-4, WaistPitch=-14, WaistYaw=-2, NeckPitch=12, NeckYaw=6, RShPitch=-20, RShYaw=-24, RShRoll=28, RElbow=28, RWristPitch=-18, RWristRoll=-14, LShPitch=-16, LShYaw=-8, LShRoll=-18, LElbow=56)),
            (0.72, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.10, RootZ=-0.06, RootPitch=-12, RootYaw=-10, WaistPitch=-12, WaistYaw=-12, NeckPitch=10, NeckYaw=14, RShPitch=-12, RShYaw=-20, RShRoll=24, RElbow=34, RWristPitch=-14, RWristRoll=-12, LShPitch=48, LShYaw=14, LShRoll=-14, LElbow=72)),
        ],
    )

    # ===== GROUP 8: FREE-FLOW ATTACKS (7 CLIPS, LAYER 3) =====
    # Free-Flow Slash 1: Fast snappy diagonal right-high -> left-low
    add(
        "FreeFlow_Slash_1", 0.54, False, PRIO_ACTION3, "Action3", True, True, 0.05, 0.12, False,
        [(0.16, "WhipStart", "FF_1"), (0.30, "Impact", "FF_1")],
        [
            (0.00, "AUTO_CLAMPED", FREEFLOW_IDLE),
            (0.16, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.12, RootZ=0.14, RootYaw=-32, WaistYaw=-30, NeckYaw=48, RShPitch=74, RShYaw=-58, RShRoll=56, RElbow=34, RWristPitch=18, RWristRoll=12, LShPitch=48, LShYaw=28)),
            (0.24, "FREE", p(FREEFLOW_IDLE, RootY=-0.18, RootZ=-0.18, RootPitch=-10, RootYaw=4, WaistPitch=-12, WaistYaw=8, NeckYaw=-10, RShPitch=80, RShYaw=-6, RShRoll=24, RElbow=16, RWristPitch=-16, RWristRoll=18, LShPitch=18, LShYaw=-14, LShRoll=-28)),
            (0.32, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.18, RootZ=-0.22, RootPitch=-12, RootYaw=30, WaistPitch=-12, WaistYaw=28, NeckYaw=-42, RShPitch=46, RShYaw=32, RShRoll=14, RElbow=22, RWristPitch=-36, RWristRoll=30, LShPitch=-20, LShYaw=-28, LShRoll=-34)),
            (0.42, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.14, RootZ=-0.14, RootPitch=-8, RootYaw=24, WaistPitch=-8, WaistYaw=22, RShPitch=44, RShYaw=26, RShRoll=14, RElbow=28, RWristPitch=-26, RWristRoll=22)),
            (0.54, "AUTO_CLAMPED", FREEFLOW_IDLE),
        ],
    )

    # Free-Flow Slash 2: Fast rising backhand left-low -> right-high
    add(
        "FreeFlow_Slash_2", 0.54, False, PRIO_ACTION3, "Action3", True, True, 0.05, 0.12, False,
        [(0.16, "WhipStart", "FF_2"), (0.30, "Impact", "FF_2")],
        [
            (0.00, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootYaw=24, WaistYaw=22, RShPitch=46, RShYaw=30, RShRoll=14, RElbow=28)),
            (0.16, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.16, RootZ=0.14, RootPitch=-6, RootYaw=34, WaistYaw=32, NeckYaw=-50, RShPitch=54, RShYaw=40, RShRoll=20, RElbow=46, RWristPitch=-10, RWristRoll=34, LShPitch=10, LShYaw=-30, LShRoll=-34)),
            (0.24, "FREE", p(FREEFLOW_IDLE, RootY=-0.12, RootZ=-0.18, RootPitch=-4, RootYaw=-4, WaistPitch=2, WaistYaw=-8, NeckYaw=10, RShPitch=84, RShYaw=0, RShRoll=26, RElbow=16, RWristPitch=8, RWristRoll=-20, LShPitch=42, LShYaw=18)),
            (0.32, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.06, RootZ=-0.22, RootPitch=2, RootYaw=-32, WaistPitch=6, WaistYaw=-30, NeckYaw=46, RShPitch=108, RShYaw=-50, RShRoll=52, RElbow=20, RWristPitch=20, RWristRoll=-28, LShPitch=54, LShYaw=30)),
            (0.42, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.08, RootZ=-0.14, RootYaw=-24, WaistYaw=-22, RShPitch=92, RShYaw=-40, RShRoll=42, RElbow=28)),
            (0.54, "AUTO_CLAMPED", FREEFLOW_IDLE),
        ],
    )

    # Free-Flow Slash 3: Heavy overhead finisher chop
    add(
        "FreeFlow_Slash_3", 0.64, False, PRIO_ACTION3, "Action3", True, True, 0.05, 0.14, False,
        [(0.22, "WhipStart", "FF_3"), (0.38, "Impact", "FF_3")],
        [
            (0.00, "AUTO_CLAMPED", FREEFLOW_IDLE),
            (0.22, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=0.04, RootZ=0.20, RootPitch=10, RootYaw=-20, WaistPitch=12, WaistYaw=-18, NeckPitch=-10, NeckYaw=28, RShPitch=126, RShYaw=-24, RShRoll=34, RElbow=24, RWristPitch=-12, RWristRoll=14, LShPitch=64, LShYaw=26)),
            (0.30, "FREE", p(FREEFLOW_IDLE, RootY=-0.18, RootZ=-0.20, RootPitch=-12, RootYaw=4, WaistPitch=-14, WaistYaw=8, NeckPitch=6, RShPitch=90, RShYaw=0, RShRoll=14, RElbow=14, RWristPitch=-18, RWristRoll=6, LShPitch=14, LShYaw=-16, LShRoll=-30)),
            (0.38, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.22, RootZ=-0.26, RootPitch=-16, RootYaw=20, WaistPitch=-16, WaistYaw=18, NeckPitch=10, NeckYaw=-26, RShPitch=48, RShYaw=20, RShRoll=14, RElbow=18, RWristPitch=-26, RWristRoll=16, LShPitch=-26, LShYaw=-28, LShRoll=-34)),
            (0.50, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.18, RootZ=-0.18, RootPitch=-12, RootYaw=16, WaistPitch=-12, WaistYaw=14, RShPitch=46, RShYaw=18, RShRoll=14, RElbow=26, RWristPitch=-22)),
            (0.64, "AUTO_CLAMPED", FREEFLOW_IDLE),
        ],
    )

    # Free-Flow Running Slash: Wide low sprinting horizontal sweep
    add(
        "FreeFlow_RunningSlash", 0.56, False, PRIO_ACTION3, "Action3", True, True, 0.05, 0.12, False,
        [(0.16, "WhipStart", "FF_Run"), (0.32, "Impact", "FF_Run")],
        [
            (0.00, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootPitch=-12, WaistPitch=-12, RShPitch=10, RShYaw=-32, RShRoll=32)),
            (0.16, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.18, RootZ=0.10, RootPitch=-14, RootYaw=-38, WaistPitch=-12, WaistYaw=-36, NeckYaw=56, RShPitch=48, RShYaw=-62, RShRoll=60, RElbow=24, RWristPitch=10, RWristRoll=20, LShPitch=52, LShYaw=30)),
            (0.24, "FREE", p(FREEFLOW_IDLE, RootY=-0.22, RootZ=-0.24, RootPitch=-16, RootYaw=6, WaistPitch=-16, WaistYaw=10, NeckYaw=-12, RShPitch=76, RShYaw=-4, RShRoll=26, RElbow=14, RWristPitch=-18, RWristRoll=28, LShPitch=12, LShYaw=-18, LShRoll=-32)),
            (0.34, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.20, RootZ=-0.26, RootPitch=-14, RootYaw=36, WaistPitch=-14, WaistYaw=34, NeckYaw=-50, RShPitch=56, RShYaw=34, RShRoll=14, RElbow=20, RWristPitch=-34, RWristRoll=36, LShPitch=-26, LShYaw=-32, LShRoll=-36)),
            (0.56, "AUTO_CLAMPED", FREEFLOW_IDLE),
        ],
    )

    # Free-Flow Jump Plunge: Airborne overhead coil -> crashing slam (Full Body!)
    add(
        "FreeFlow_JumpPlunge", 0.68, False, PRIO_ACTION3, "Action3", True, False, 0.05, 0.14, False,
        [(0.24, "WhipStart", "FF_Jump"), (0.42, "Impact", "FF_Jump")],
        [
            (0.00, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=0.14, LHipPitch=34, LKnee=-56, RHipPitch=12, RKnee=-38)),
            (0.24, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=0.22, RootZ=0.16, RootPitch=12, RootYaw=-16, WaistPitch=14, WaistYaw=-16, NeckPitch=-16, NeckYaw=24, RShPitch=130, RShYaw=-22, RShRoll=34, RElbow=24, RWristPitch=-14, RWristRoll=12, LShPitch=74, LShYaw=24, LHipPitch=48, LKnee=-78, LAnklePitch=-16, RHipPitch=20, RKnee=-58, RAnklePitch=-12)),
            (0.34, "FREE", p(FREEFLOW_IDLE, RootY=-0.16, RootZ=-0.18, RootPitch=-12, RootYaw=4, WaistPitch=-14, WaistYaw=6, NeckPitch=-10, RShPitch=92, RShYaw=0, RShRoll=14, RElbow=14, RWristPitch=-18, RWristRoll=8, LShPitch=14, LShYaw=-16, LHipPitch=44, LKnee=-58, RHipPitch=-8, RKnee=-42)),
            (0.42, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.34, RootZ=-0.24, RootPitch=-18, RootYaw=18, WaistPitch=-16, WaistYaw=16, NeckPitch=-10, NeckYaw=-24, RShPitch=50, RShYaw=20, RShRoll=14, RElbow=18, RWristPitch=-26, RWristRoll=16, LShPitch=-26, LShYaw=-28, LShRoll=-36, LHipPitch=54, LHipRoll=-16, LKnee=-70, LAnklePitch=22, RHipPitch=4, RHipRoll=16, RKnee=-54, RAnklePitch=30)),
            (0.54, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.28, RootZ=-0.18, RootPitch=-14, RootYaw=14, WaistPitch=-12, WaistYaw=12, RShPitch=48, RShYaw=16, RShRoll=14, RElbow=24, LHipPitch=42, LKnee=-56, RHipPitch=0, RKnee=-42)),
            (0.68, "AUTO_CLAMPED", FREEFLOW_IDLE),
        ],
    )

    # Free-Flow Heavy Slam: Ground-shattering towering overhead smash (Full Body!)
    add(
        "FreeFlow_HeavySlam", 0.82, False, PRIO_ACTION3, "Action3", True, False, 0.06, 0.16, False,
        [(0.34, "WhipStart", "FF_HeavySlam"), (0.52, "Impact", "FF_HeavySlam")],
        [
            (0.00, "AUTO_CLAMPED", FREEFLOW_IDLE),
            (0.32, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=0.06, RootZ=0.24, RootPitch=14, RootYaw=-22, WaistPitch=16, WaistYaw=-20, NeckPitch=-14, NeckYaw=30, RShPitch=132, RShYaw=-26, RShRoll=36, RElbow=24, RWristPitch=-12, RWristRoll=14, LShPitch=70, LShYaw=28, LHipPitch=12, LKnee=-18, RHipPitch=-18, RKnee=-24)),
            (0.42, "FREE", p(FREEFLOW_IDLE, RootY=-0.20, RootZ=-0.22, RootPitch=-14, RootYaw=4, WaistPitch=-16, WaistYaw=8, NeckPitch=6, RShPitch=90, RShYaw=0, RShRoll=14, RElbow=14, RWristPitch=-18, RWristRoll=8, LShPitch=10, LShYaw=-18, LShRoll=-32, LHipPitch=44, LKnee=-56, RHipPitch=-4, RKnee=-44)),
            (0.52, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.34, RootZ=-0.26, RootPitch=-18, RootYaw=22, WaistPitch=-16, WaistYaw=20, NeckPitch=-8, NeckYaw=-28, RShPitch=50, RShYaw=22, RShRoll=14, RElbow=18, RWristPitch=-26, RWristRoll=18, LShPitch=-30, LShYaw=-32, LShRoll=-38, LHipPitch=54, LHipRoll=-18, LKnee=-70, LAnklePitch=24, RHipPitch=4, RHipRoll=18, RKnee=-56, RAnklePitch=30)),
            (0.66, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.28, RootZ=-0.20, RootPitch=-14, RootYaw=18, WaistPitch=-12, WaistYaw=16, RShPitch=48, RShYaw=18, RShRoll=14, RElbow=24, LHipPitch=44, LKnee=-58, RHipPitch=2, RKnee=-44)),
            (0.82, "AUTO_CLAMPED", FREEFLOW_IDLE),
        ],
    )

    # Free-Flow Heavy Whirlwind: True 360-degree spinning crowd cleave (Full Body!)
    # Explicitly steps RootYaw across 0 -> -110 -> -225 -> -330 -> -360 so quaternion continuity spins a full 360 deg!
    whirl_arm = dict(
        RootY=-0.22, RootPitch=-10, WaistPitch=-10, WaistYaw=-26, NeckYaw=26,
        RShPitch=82, RShYaw=-16, RShRoll=34, RElbow=14, RWristPitch=-16, RWristRoll=24,
        LShPitch=40, LShYaw=-32, LShRoll=-44, LElbow=44,
        LHipPitch=34, LHipRoll=-16, LKnee=-48, LAnklePitch=18,
        RHipPitch=12, RHipRoll=16, RKnee=-42, RAnklePitch=22,
    )
    add(
        "FreeFlow_HeavyWhirlwind", 0.84, False, PRIO_ACTION3, "Action3", True, False, 0.06, 0.16, False,
        [(0.18, "WhipStart", "FF_Whirlwind"), (0.42, "Impact", "FF_Whirlwind")],
        [
            (0.00, "AUTO_CLAMPED", FREEFLOW_IDLE),
            (0.16, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.18, RootZ=0.14, RootYaw=34, WaistYaw=32, NeckYaw=-48, RShPitch=76, RShYaw=38, RShRoll=20, RElbow=46, RWristPitch=20, RWristRoll=34, LShPitch=18, LShYaw=-28, LShRoll=-32, LHipPitch=26, LKnee=-36, RHipPitch=-8, RKnee=-28)),
            (0.28, "FREE", p(FREEFLOW_IDLE, **whirl_arm, RootYaw=-80)),
            (0.42, "FREE", p(FREEFLOW_IDLE, **whirl_arm, RootYaw=-195)),
            (0.56, "FREE", p(FREEFLOW_IDLE, **whirl_arm, RootYaw=-305)),
            (0.68, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootY=-0.20, RootZ=-0.10, RootPitch=-10, RootYaw=-368, WaistPitch=-10, WaistYaw=-22, NeckYaw=28, RShPitch=54, RShYaw=-48, RShRoll=48, RElbow=22, RWristPitch=-26, RWristRoll=-24, LShPitch=48, LShYaw=26, LHipPitch=32, LKnee=-44, RHipPitch=-4, RKnee=-30)),
            (0.84, "AUTO_CLAMPED", p(FREEFLOW_IDLE, RootYaw=-372)),
        ],
    )

    return clips


# ---------------------------------------------------------------------------
# 3. Export Helper Supporting Loop Flag + 3x2 Showcase Contact Sheets
# ---------------------------------------------------------------------------
def export_rbxmx_clip(rig_obj, action, spec: dict, clip_name: str, out_path: str):
    scene = bpy.context.scene
    rig_obj.animation_data.action = action
    if len(action.slots) > 0:
        rig_obj.animation_data.action_slot = action.slots[0]

    duration_sec = spec["duration"]
    total_frames = int(round(duration_sec * FPS))
    sample_frames = set(range(0, total_frames + 1, 2))
    sample_frames.add(total_frames)
    marker_by_frame: dict[int, list[tuple[str, str]]] = {}
    for m_time, m_name, m_val in spec["markers"]:
        mf = max(0, min(total_frames, int(round(m_time * FPS))))
        sample_frames.add(mf)
        marker_by_frame.setdefault(mf, []).append((m_name, m_val))
    sorted_frames = sorted(sample_frames)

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
        ET.SubElement(kf_props, "BinaryString", {"name": "Tags"}).text = ""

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


def render_multi_clip_sheet(rig_obj, action_time_pairs: list[tuple], out_strip_path: str, cam_loc, cam_target):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 14
    tile_w, tile_h = 400, 400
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

    studio_col = bpy.data.collections.new("TempStudioB1")
    scene.collection.children.link(studio_col)

    ground_mat = pilot.make_mat("GroundMatB1", (0.14, 0.15, 0.18, 1.0), 0.85, 0.0)
    pilot.add_box_mesh("GroundPlaneB1", (24.0, 24.0, 0.08), (0.0, 0.0, -0.04), ground_mat, studio_col)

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

    cam_data = bpy.data.cameras.new("StripCamB1")
    cam_data.lens = 35.0
    cam_obj = bpy.data.objects.new("StripCamB1", cam_data)
    studio_col.objects.link(cam_obj)
    cam_obj.location = Vector(cam_loc)
    cam_obj.rotation_euler = (Vector(cam_target) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    tiles = []
    for idx, (act, t_sec) in enumerate(action_time_pairs[:6]):
        rig_obj.animation_data.action = act
        if len(act.slots) > 0:
            rig_obj.animation_data.action_slot = act.slots[0]
        scene.frame_set(int(round(t_sec * FPS)))
        bpy.context.view_layer.update()
        tmp_path = os.path.join(FRAMES_TMP_DIR, f"{os.path.basename(out_strip_path)}_{idx}.png")
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)

        img = bpy.data.images.load(tmp_path)
        px = np.empty(tile_w * tile_h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        tiles.append(px.reshape((tile_h, tile_w, 4)))
        bpy.data.images.remove(img)

    cols, rows = 3, 2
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

    out_img = bpy.data.images.new(os.path.basename(out_strip_path), width=out_w, height=out_h, alpha=False)
    out_img.pixels.foreach_set(sheet.ravel())
    out_img.filepath_raw = out_strip_path
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(out_img)

    for obj in list(studio_col.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(studio_col)
    print(f"CONTACT_SHEET_RENDERED | {os.path.basename(out_strip_path)} ({out_w}x{out_h})")


# ---------------------------------------------------------------------------
# 4. Main Batch 1 Execution
# ---------------------------------------------------------------------------
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = FPS

    rig_obj, _, _, _ = pilot.build_r15_rig()
    specs = build_batch1_clip_specs()

    actions_by_name = {}
    exported_entries = []

    for spec in specs:
        key = spec["key"]
        if spec["mirror_lr"]:
            variants = [(f"{key}_R", False, "R"), (f"{key}_L", True, "L")]
        else:
            variants = [(key, False, "N")]

        for clip_name, mirrored, hand_tag in variants:
            act = pilot.build_action(rig_obj, clip_name, spec["keyframes"], mirrored=mirrored)
            actions_by_name[clip_name] = act
            rbxmx_path = os.path.join(EXPORT_RBXMX_DIR, f"{clip_name}.rbxmx")
            fbx_path = os.path.join(EXPORT_FBX_DIR, f"{clip_name}.fbx")
            export_rbxmx_clip(rig_obj, act, spec, clip_name, rbxmx_path)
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

    specs_json_path = os.path.join(SCRIPT_DIR, "batch1_specs.json")
    with open(specs_json_path, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)
    print(f"BATCH1_EXPORT_SUMMARY | unique={len(specs)} total_clips={len(exported_entries)} json={specs_json_path}")

    # Render 3 visual QA contact sheets covering all major Batch 1 families
    render_multi_clip_sheet(
        rig_obj,
        [
            (actions_by_name["DuelGuard_Top_R"], 0.00),
            (actions_by_name["DuelGuard_Left_R"], 0.00),
            (actions_by_name["DuelGuard_Right_R"], 0.00),
            (actions_by_name["DuelReact_ParryDeflect_R"], 0.14),
            (actions_by_name["DuelReact_ParriedStagger_R"], 0.18),
            (actions_by_name["DuelDodge_Forward"], 0.16),
        ],
        os.path.join(SCRIPT_DIR, "preview_b1_guards_reactions.png"),
        cam_loc=(5.4, 6.2, 3.8),
        cam_target=(0.05, 0.20, 2.50),
    )
    render_multi_clip_sheet(
        rig_obj,
        [
            (actions_by_name["DuelAttack_Top_Heavy_R"], 0.56),
            (actions_by_name["DuelAttack_Top_Heavy_R"], 0.75),
            (actions_by_name["DuelAttack_Left_Heavy_R"], 0.56),
            (actions_by_name["DuelAttack_Left_Heavy_R"], 0.75),
            (actions_by_name["DuelAttack_Right_Heavy_R"], 0.56),
            (actions_by_name["DuelAttack_Right_Heavy_R"], 0.75),
        ],
        os.path.join(SCRIPT_DIR, "preview_b1_duel_heavy.png"),
        cam_loc=(5.6, 6.4, 4.0),
        cam_target=(0.05, 0.25, 2.55),
    )
    render_multi_clip_sheet(
        rig_obj,
        [
            (actions_by_name["Melee_RunSprint_R"], 0.00),
            (actions_by_name["FreeFlow_Slash_1_R"], 0.26),
            (actions_by_name["FreeFlow_Slash_2_R"], 0.26),
            (actions_by_name["FreeFlow_JumpPlunge_R"], 0.24),
            (actions_by_name["FreeFlow_HeavySlam_R"], 0.52),
            (actions_by_name["FreeFlow_HeavyWhirlwind_R"], 0.36),
        ],
        os.path.join(SCRIPT_DIR, "preview_b1_freeflow.png"),
        cam_loc=(5.6, 6.4, 3.9),
        cam_target=(0.05, 0.20, 2.40),
    )

    # Save master Batch 1 .blend
    blend_path = os.path.join(SCRIPT_DIR, "R15Batch1Melee.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("BATCH1_BUILD_DONE:", blend_path)


if __name__ == "__main__":
    main()
