"""
Blender 5.0+ Complete Whip-Snap & Forearm Pronation Generator for all 18 Remaining Attack/Finisher Clips (36 R/L Tracks).

Covers:
  - Free-Flow Specials & RMB Heavies (4): RunningSlash, JumpPlunge, HeavySlam, HeavyWhirlwind (360 flat tornado!)
  - Remaining Duel Light Chains (8): Right_2, Right_3, Left_1, Left_2, Left_3, Top_1, Top_2, Top_3
  - Duel Dedicated Heavies (3): Top_Heavy, Right_Heavy, Left_Heavy
  - Duel Ripostes (2): DuelRiposte_Light, DuelRiposte_Heavy
  - Pilot Finisher (1): Finisher_BladeDecap

Reuses exact anatomical forearm twist + ulnar whip solver from build_r15_pilot4_whip.py.
"""

import json
import os
import sys
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_pilot_anims as pilot
import build_r15_pilot4_whip as p4

EXPORT_RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")
EXPORT_FBX_DIR = os.path.join(SCRIPT_DIR, "fbx")

FPS = p4.FPS
PRIO_ACTION3 = 4
PRIO_ACTION4 = 5

p = p4.p
FREEFLOW_IDLE = p4.FREEFLOW_IDLE
GUARD_RIGHT = p4.GUARD_RIGHT

GUARD_LEFT = {
    "RootY": -0.06, "RootZ": 0.02, "RootPitch": -4, "RootYaw": 16, "RootRoll": 2,
    "WaistPitch": -4, "WaistYaw": 14, "WaistRoll": 2,
    "NeckPitch": -4, "NeckYaw": -24,
    "RShPitch": 68, "RShYaw": 34, "RShRoll": 16, "RElbow": 54, "RWristYaw": 24, "RWristPitch": 4, "RWristRoll": 18,
    "LShPitch": 28, "LShYaw": -18, "LShRoll": -24, "LElbow": 52, "LWristYaw": 0, "LWristPitch": 0, "LWristRoll": -8,
    "LHipPitch": -8, "LHipYaw": -10, "LHipRoll": -10, "LKnee": -18, "LAnklePitch": 12,
    "RHipPitch": 16, "RHipYaw": 8, "RHipRoll": 10, "RKnee": -22, "RAnklePitch": 10,
}

GUARD_TOP = {
    "RootY": -0.05, "RootZ": 0.04, "RootPitch": -2, "RootYaw": -8, "RootRoll": 0,
    "WaistPitch": -2, "WaistYaw": -8, "WaistRoll": 0,
    "NeckPitch": -2, "NeckYaw": 14,
    "RShPitch": 102, "RShYaw": -14, "RShRoll": 24, "RElbow": 26, "RWristYaw": -8, "RWristPitch": -24, "RWristRoll": 10,
    "LShPitch": 44, "LShYaw": 20, "LShRoll": -18, "LElbow": 62, "LWristYaw": 0, "LWristPitch": 0, "LWristRoll": 6,
    "LHipPitch": 14, "LHipYaw": -6, "LHipRoll": -10, "LKnee": -20, "LAnklePitch": 10,
    "RHipPitch": -8, "RHipYaw": 10, "RHipRoll": 10, "RKnee": -16, "RAnklePitch": 10,
}


def sample_whirlwind_360(duration: float = 0.84) -> list[tuple[int, dict]]:
    """
    True 360-degree Counter-Clockwise (Forehand!) spinning tornado cleave:
      - 0.00 -> 0.16s: Coil right-back (RootYaw = -38 deg)
      - 0.16 -> 0.62s: Explosive +398 deg CCW spin (RootYaw -38 -> +348 deg == -12 deg mod 360!)
        with cleaver extended razor-flat horizontally (RWristYaw = -80, RWristPitch = -68)
      - 0.62 -> 0.84s: Settles cleanly into FREEFLOW_IDLE at +348 deg (exact world orientation of -12 deg!)
    """
    total_frames = int(round(duration * FPS))
    coil = p(
        FREEFLOW_IDLE,
        RootY=-0.18, RootZ=0.14, RootPitch=-6, RootYaw=-38, RootRoll=-6,
        WaistPitch=-6, WaistYaw=-32, WaistRoll=-6, NeckYaw=48,
        RShPitch=86, RShYaw=-54, RShRoll=44, RElbow=30, RWristYaw=-64, RWristPitch=-20, RWristRoll=10,
        LShPitch=48, LShYaw=28, LShRoll=-22, LElbow=52,
        LHipPitch=28, LHipRoll=-14, LKnee=-40, LAnklePitch=16,
        RHipPitch=-10, RHipRoll=14, RKnee=-30, RAnklePitch=18,
    )
    spin_mid = p(
        FREEFLOW_IDLE,
        RootY=-0.22, RootZ=-0.10, RootPitch=-8, RootRoll=6,
        WaistPitch=-8, WaistYaw=18, WaistRoll=6, NeckYaw=-18,
        RShPitch=84, RShYaw=0, RShRoll=-6, RElbow=8, RWristYaw=-80, RWristPitch=-66, RWristRoll=-6,
        LShPitch=38, LShYaw=-34, LShRoll=-40, LElbow=42,
        LHipPitch=34, LHipRoll=-16, LKnee=-48, LAnklePitch=18,
        RHipPitch=12, RHipRoll=16, RKnee=-42, RAnklePitch=22,
    )
    end_idle_360 = p(FREEFLOW_IDLE, RootYaw=348.0)  # 348 deg == -12 deg mod 360!

    all_keys = set(FREEFLOW_IDLE) | set(coil) | set(spin_mid)
    baked: list[tuple[int, dict]] = []
    t_coil = 0.16
    t_spin_end = 0.60

    for f_idx in range(total_frames + 1):
        t = f_idx / float(FPS)
        pose: dict[str, float] = {}
        if t <= t_coil:
            u = p4.ease_coil(t / t_coil)
            for k in all_keys:
                pose[k] = p4.lerp_scalar(FREEFLOW_IDLE.get(k, 0.0), coil.get(k, 0.0), u)
        elif t <= t_spin_end:
            raw = p4.clamp01((t - t_coil) / (t_spin_end - t_coil))
            u_spin = p4.quintic(raw) * 0.35 + (1.0 - (1.0 - raw) ** 1.55) * 0.65
            # Ramp arm out into horizontal tornado blade in first 25% of spin, hold taut through 88%, then begin settle
            if raw < 0.22:
                arm_u = p4.ease_coil(raw / 0.22)
                for k in all_keys:
                    pose[k] = p4.lerp_scalar(coil.get(k, 0.0), spin_mid.get(k, 0.0), arm_u)
            else:
                for k in all_keys:
                    pose[k] = spin_mid.get(k, 0.0)
            pose["RootYaw"] = p4.lerp_scalar(-38.0, 356.0, u_spin)
        else:
            u = p4.quintic((t - t_spin_end) / (duration - t_spin_end))
            start_end = p(spin_mid, RootYaw=356.0)
            for k in all_keys:
                pose[k] = p4.lerp_scalar(start_end.get(k, 0.0), end_idle_360.get(k, 0.0), u)
        baked.append((f_idx, pose))
    return baked


def build_remaining_18_specs() -> list[dict]:
    specs: list[dict] = []

    def add_whip(
        key: str,
        duration: float,
        prio_tok: int,
        prio_name: str,
        upper_only: bool,
        fade_in: float,
        fade_out: float,
        has_tail: bool,
        markers: list,
        start_pose: dict,
        coil_pose: dict,
        mid_pose: dict,
        impact_pose: dict,
        hold_pose: dict,
        end_pose: dict,
        t_coil: float,
        t_impact: float,
        t_hold: float,
    ):
        baked = p4.sample_kinetic_whip_clip(
            duration=duration,
            start_pose=start_pose,
            coil_pose=coil_pose,
            mid_pose=mid_pose,
            impact_pose=impact_pose,
            hold_pose=hold_pose,
            end_pose=end_pose,
            t_coil=t_coil,
            t_impact=t_impact,
            t_hold=t_hold,
        )
        specs.append(
            {
                "key": key,
                "duration": duration,
                "looped": False,
                "priority_token": prio_tok,
                "priority_name": prio_name,
                "mirror_lr": True,
                "upper_only": upper_only,
                "fade_in": fade_in,
                "fade_out": fade_out,
                "has_recovery_tail": has_tail,
                "markers": markers,
                "baked_frames": baked,
            }
        )

    # =========================================================================
    # GROUP A: FREE-FLOW RMB HEAVIES & SPECIALS (4 CLIPS)
    # =========================================================================

    # 1. FreeFlow_RunningSlash (0.56s, Upper-Only): Trailing sprint blade -> wide horizontal-diagonal slash
    run_start = p(FREEFLOW_IDLE, RootPitch=-12, WaistPitch=-12, RShPitch=-10, RShYaw=-28, RShRoll=26, RWristYaw=-28, RWristPitch=-20)
    add_whip(
        "FreeFlow_RunningSlash", 0.56, PRIO_ACTION3, "Action3", True, 0.05, 0.12, False,
        [(0.15, "WhipStart", "FF_Run"), (0.32, "Impact", "FF_Run")],
        start_pose=run_start,
        coil_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.18, RootZ=0.12, RootPitch=-10, RootYaw=-36, RootRoll=-6,
            WaistPitch=-8, WaistYaw=-34, WaistRoll=-6, NeckYaw=54,
            RShPitch=86, RShYaw=-64, RShRoll=50, RElbow=28, RWristYaw=-62, RWristPitch=-12, RWristRoll=12,
            LShPitch=52, LShYaw=30, LShRoll=-22, LElbow=56,
        ),
        mid_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.22, RootZ=-0.26, RootPitch=-14, RootYaw=4, RootRoll=4,
            WaistPitch=-14, WaistYaw=8, WaistRoll=5, NeckYaw=-10,
            RShPitch=80, RShYaw=-4, RShRoll=-6, RElbow=8, RWristYaw=-70, RWristPitch=-50, RWristRoll=-8,
            LShPitch=12, LShYaw=-18, LShRoll=-32, LElbow=44,
        ),
        impact_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.24, RootZ=-0.36, RootPitch=-14, RootYaw=32, RootRoll=8,
            WaistPitch=-14, WaistYaw=30, WaistRoll=8, NeckYaw=-48,
            RShPitch=66, RShYaw=54, RShRoll=-24, RElbow=14, RWristYaw=-74, RWristPitch=-48, RWristRoll=-16,
            LShPitch=-26, LShYaw=-32, LShRoll=-36, LElbow=36,
        ),
        hold_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.22, RootZ=-0.28, RootPitch=-12, RootYaw=26, RootRoll=6,
            WaistPitch=-12, WaistYaw=24, WaistRoll=6, NeckYaw=-38,
            RShPitch=62, RShYaw=44, RShRoll=-18, RElbow=18, RWristYaw=-64, RWristPitch=-44, RWristRoll=-10,
            LShPitch=-18, LShYaw=-26, LShRoll=-30, LElbow=40,
        ),
        end_pose=FREEFLOW_IDLE,
        t_coil=0.15, t_impact=0.32, t_hold=0.41,
    )

    # 2. FreeFlow_JumpPlunge (0.68s, Full Body!): Airborne high tuck -> deep -42 deg downward cleave
    jump_start = p(FREEFLOW_IDLE, RootY=0.16, LHipPitch=36, LKnee=-58, RHipPitch=12, RKnee=-38)
    add_whip(
        "FreeFlow_JumpPlunge", 0.68, PRIO_ACTION3, "Action3", False, 0.05, 0.14, False,
        [(0.24, "WhipStart", "FF_Jump"), (0.42, "Impact", "FF_Jump")],
        start_pose=jump_start,
        coil_pose=p(
            FREEFLOW_IDLE,
            RootY=0.26, RootZ=0.16, RootPitch=12, RootYaw=-16, RootRoll=-4,
            WaistPitch=14, WaistYaw=-14, WaistRoll=-4, NeckPitch=-14, NeckYaw=24,
            RShPitch=140, RShYaw=-18, RShRoll=24, RElbow=24, RWristYaw=-10, RWristPitch=-18, RWristRoll=8,
            LShPitch=72, LShYaw=26, LShRoll=-18, LElbow=56,
            LHipPitch=50, LKnee=-78, LAnklePitch=-16, RHipPitch=20, RKnee=-56, RAnklePitch=-12,
        ),
        mid_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.04, RootZ=-0.20, RootPitch=-12, RootYaw=4, RootRoll=2,
            WaistPitch=-14, WaistYaw=6, WaistRoll=2, NeckPitch=6, NeckYaw=-8,
            RShPitch=88, RShYaw=2, RShRoll=-4, RElbow=8, RWristYaw=-12, RWristPitch=-54, RWristRoll=0,
            LShPitch=12, LShYaw=-16, LShRoll=-30, LElbow=44,
            LHipPitch=38, LKnee=-52, RHipPitch=-6, RKnee=-36,
        ),
        impact_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.06, RootZ=-0.26, RootPitch=-14, RootYaw=16, RootRoll=5,
            WaistPitch=-14, WaistYaw=16, WaistRoll=5, NeckPitch=10, NeckYaw=-24,
            RShPitch=60, RShYaw=16, RShRoll=-8, RElbow=16, RWristYaw=-14, RWristPitch=-104, RWristRoll=-4,
            LShPitch=-28, LShYaw=-28, LShRoll=-36, LElbow=34,
            LHipPitch=44, LHipRoll=-14, LKnee=-58, LAnklePitch=20, RHipPitch=4, RHipRoll=14, RKnee=-46, RAnklePitch=26,
        ),
        hold_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.06, RootZ=-0.22, RootPitch=-12, RootYaw=14, RootRoll=4,
            WaistPitch=-12, WaistYaw=14, WaistRoll=4, NeckPitch=8, NeckYaw=-20,
            RShPitch=58, RShYaw=14, RShRoll=-6, RElbow=20, RWristYaw=-12, RWristPitch=-92, RWristRoll=-4,
            LShPitch=-22, LShYaw=-24, LShRoll=-32, LElbow=38,
            LHipPitch=38, LHipRoll=-12, LKnee=-50, LAnklePitch=18, RHipPitch=2, RHipRoll=12, RKnee=-40, RAnklePitch=22,
        ),
        end_pose=FREEFLOW_IDLE,
        t_coil=0.24, t_impact=0.42, t_hold=0.53,
    )

    # 3. FreeFlow_HeavySlam (0.82s, Full Body! RMB #1): Towering rear arch -> crushing -41 deg overhead smash
    add_whip(
        "FreeFlow_HeavySlam", 0.82, PRIO_ACTION3, "Action3", False, 0.06, 0.16, False,
        [(0.34, "WhipStart", "FF_HeavySlam"), (0.52, "Impact", "FF_HeavySlam")],
        start_pose=FREEFLOW_IDLE,
        coil_pose=p(
            FREEFLOW_IDLE,
            RootY=0.08, RootZ=0.24, RootPitch=14, RootYaw=-20, RootRoll=-4,
            WaistPitch=16, WaistYaw=-18, WaistRoll=-4, NeckPitch=-14, NeckYaw=28,
            RShPitch=142, RShYaw=-20, RShRoll=26, RElbow=24, RWristYaw=-10, RWristPitch=-16, RWristRoll=8,
            LShPitch=72, LShYaw=28, LShRoll=-18, LElbow=58,
            LHipPitch=12, LKnee=-18, RHipPitch=-18, RKnee=-24,
        ),
        mid_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.06, RootZ=-0.22, RootPitch=-14, RootYaw=4, RootRoll=2,
            WaistPitch=-16, WaistYaw=8, WaistRoll=2, NeckPitch=8, NeckYaw=-8,
            RShPitch=88, RShYaw=2, RShRoll=-4, RElbow=8, RWristYaw=-12, RWristPitch=-56, RWristRoll=0,
            LShPitch=10, LShYaw=-18, LShRoll=-32, LElbow=42,
            LHipPitch=38, LKnee=-50, RHipPitch=-4, RKnee=-38,
        ),
        impact_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.06, RootZ=-0.28, RootPitch=-15, RootYaw=18, RootRoll=5,
            WaistPitch=-15, WaistYaw=18, WaistRoll=5, NeckPitch=10, NeckYaw=-26,
            RShPitch=60, RShYaw=18, RShRoll=-8, RElbow=16, RWristYaw=-14, RWristPitch=-104, RWristRoll=-4,
            LShPitch=-30, LShYaw=-32, LShRoll=-38, LElbow=34,
            LHipPitch=44, LHipRoll=-16, LKnee=-58, LAnklePitch=22, RHipPitch=4, RHipRoll=16, RKnee=-46, RAnklePitch=26,
        ),
        hold_pose=p(
            FREEFLOW_IDLE,
            RootY=-0.06, RootZ=-0.24, RootPitch=-13, RootYaw=16, RootRoll=4,
            WaistPitch=-13, WaistYaw=16, WaistRoll=4, NeckPitch=8, NeckYaw=-22,
            RShPitch=58, RShYaw=16, RShRoll=-6, RElbow=20, RWristYaw=-12, RWristPitch=-92, RWristRoll=-4,
            LShPitch=-24, LShYaw=-26, LShRoll=-32, LElbow=38,
            LHipPitch=38, LHipRoll=-14, LKnee=-50, LAnklePitch=18, RHipPitch=2, RHipRoll=14, RKnee=-40, RAnklePitch=22,
        ),
        end_pose=FREEFLOW_IDLE,
        t_coil=0.33, t_impact=0.52, t_hold=0.65,
    )

    # 4. FreeFlow_HeavyWhirlwind (0.84s, Full Body! RMB #2): Razor-flat 360-degree horizontal tornado cleave!
    specs.append(
        {
            "key": "FreeFlow_HeavyWhirlwind",
            "duration": 0.84,
            "looped": False,
            "priority_token": PRIO_ACTION3,
            "priority_name": "Action3",
            "mirror_lr": True,
            "upper_only": False,
            "fade_in": 0.06,
            "fade_out": 0.16,
            "has_recovery_tail": False,
            "markers": [(0.16, "WhipStart", "FF_Whirlwind"), (0.48, "Impact", "FF_Whirlwind")],
            "baked_frames": sample_whirlwind_360(0.84),
        }
    )

    # =========================================================================
    # GROUP B: REMAINING DUEL LIGHT / CHAIN ATTACKS (8 CLIPS, 0.90s)
    # =========================================================================
    light_markers = lambda tag: [(0.37, "WhipStart", tag), (0.50, "VisualImpact", tag), (0.58, "Impact", tag)]

    # 5. DuelAttack_Right_2 (0.90s): Low-Right -> High-Left rising diagonal uppercut cleave
    add_whip(
        "DuelAttack_Right_2", 0.90, PRIO_ACTION3, "Action3", True, 0.06, 0.14, True, light_markers("Right_2"),
        start_pose=GUARD_RIGHT,
        coil_pose=p(
            GUARD_RIGHT,
            RootY=-0.18, RootZ=0.16, RootPitch=-8, RootYaw=-32, RootRoll=-6,
            WaistPitch=-6, WaistYaw=-30, WaistRoll=-6, NeckYaw=50,
            RShPitch=56, RShYaw=-60, RShRoll=44, RElbow=32, RWristYaw=-98, RWristPitch=-32, RWristRoll=6,
            LShPitch=50, LShYaw=32, LShRoll=-22, LElbow=62,
        ),
        mid_pose=p(
            GUARD_RIGHT,
            RootY=-0.12, RootZ=-0.20, RootPitch=-6, RootYaw=4, RootRoll=3,
            WaistPitch=-4, WaistYaw=8, WaistRoll=4, NeckYaw=-8,
            RShPitch=82, RShYaw=-4, RShRoll=-4, RElbow=8, RWristYaw=-104, RWristPitch=-50, RWristRoll=-6,
            LShPitch=16, LShYaw=-16, LShRoll=-28, LElbow=48,
        ),
        impact_pose=p(
            GUARD_RIGHT,
            RootY=-0.06, RootZ=-0.26, RootPitch=2, RootYaw=28, RootRoll=6,
            WaistPitch=4, WaistYaw=26, WaistRoll=6, NeckYaw=-42,
            RShPitch=102, RShYaw=48, RShRoll=-18, RElbow=14, RWristYaw=-108, RWristPitch=-46, RWristRoll=-12,
            LShPitch=-18, LShYaw=-28, LShRoll=-34, LElbow=42,
        ),
        hold_pose=p(
            GUARD_RIGHT,
            RootY=-0.08, RootZ=-0.20, RootPitch=0, RootYaw=24, RootRoll=5,
            WaistPitch=2, WaistYaw=22, WaistRoll=5, NeckYaw=-36,
            RShPitch=94, RShYaw=40, RShRoll=-14, RElbow=20, RWristYaw=-96, RWristPitch=-40, RWristRoll=-8,
            LShPitch=-12, LShYaw=-22, LShRoll=-28, LElbow=46,
        ),
        end_pose=GUARD_RIGHT,
        t_coil=0.37, t_impact=0.56, t_hold=0.64,
    )

    # 6. DuelAttack_Right_3 (0.90s): Full-torque horizontal-diagonal forehand finisher
    add_whip(
        "DuelAttack_Right_3", 0.90, PRIO_ACTION3, "Action3", True, 0.06, 0.14, True, light_markers("Right_3"),
        start_pose=GUARD_RIGHT,
        coil_pose=p(
            GUARD_RIGHT,
            RootY=-0.16, RootZ=0.20, RootPitch=6, RootYaw=-36, RootRoll=-6,
            WaistPitch=6, WaistYaw=-34, WaistRoll=-6, NeckYaw=56,
            RShPitch=92, RShYaw=-64, RShRoll=54, RElbow=30, RWristYaw=-64, RWristPitch=-8, RWristRoll=12,
            LShPitch=54, LShYaw=34, LShRoll=-22, LElbow=64,
        ),
        mid_pose=p(
            GUARD_RIGHT,
            RootY=-0.20, RootZ=-0.24, RootPitch=-10, RootYaw=6, RootRoll=4,
            WaistPitch=-12, WaistYaw=10, WaistRoll=5, NeckYaw=-10,
            RShPitch=82, RShYaw=-2, RShRoll=-6, RElbow=8, RWristYaw=-70, RWristPitch=-50, RWristRoll=-8,
            LShPitch=16, LShYaw=-16, LShRoll=-30, LElbow=48,
        ),
        impact_pose=p(
            GUARD_RIGHT,
            RootY=-0.20, RootZ=-0.32, RootPitch=-12, RootYaw=32, RootRoll=8,
            WaistPitch=-12, WaistYaw=30, WaistRoll=8, NeckYaw=-48,
            RShPitch=68, RShYaw=56, RShRoll=-24, RElbow=14, RWristYaw=-74, RWristPitch=-48, RWristRoll=-14,
            LShPitch=-22, LShYaw=-30, LShRoll=-36, LElbow=42,
        ),
        hold_pose=p(
            GUARD_RIGHT,
            RootY=-0.18, RootZ=-0.26, RootPitch=-10, RootYaw=28, RootRoll=6,
            WaistPitch=-10, WaistYaw=26, WaistRoll=6, NeckYaw=-40,
            RShPitch=64, RShYaw=48, RShRoll=-20, RElbow=18, RWristYaw=-66, RWristPitch=-44, RWristRoll=-10,
            LShPitch=-16, LShYaw=-24, LShRoll=-30, LElbow=46,
        ),
        end_pose=GUARD_RIGHT,
        t_coil=0.37, t_impact=0.56, t_hold=0.64,
    )

    # 7. DuelAttack_Left_1 (0.90s): Controlled For Honor Backhand Diagonal (Left-High -> Right-Low/Outward)
    add_whip(
        "DuelAttack_Left_1", 0.90, PRIO_ACTION3, "Action3", True, 0.06, 0.14, True, light_markers("Left_1"),
        start_pose=GUARD_LEFT,
        coil_pose=p(
            GUARD_LEFT,
            RootY=-0.14, RootZ=0.16, RootPitch=-6, RootYaw=30, RootRoll=6,
            WaistPitch=-6, WaistYaw=28, WaistRoll=6, NeckYaw=-46,
            RShPitch=74, RShYaw=48, RShRoll=-20, RElbow=36, RWristYaw=70, RWristPitch=-36, RWristRoll=-10,
            LShPitch=14, LShYaw=-30, LShRoll=-34, LElbow=44,
        ),
        mid_pose=p(
            GUARD_LEFT,
            RootY=-0.16, RootZ=-0.22, RootPitch=-8, RootYaw=-2, RootRoll=-3,
            WaistPitch=-8, WaistYaw=-6, WaistRoll=-4, NeckYaw=8,
            RShPitch=80, RShYaw=2, RShRoll=12, RElbow=8, RWristYaw=76, RWristPitch=-52, RWristRoll=8,
            LShPitch=38, LShYaw=18, LShRoll=-18, LElbow=48,
        ),
        impact_pose=p(
            GUARD_LEFT,
            RootY=-0.16, RootZ=-0.28, RootPitch=-8, RootYaw=-28, RootRoll=-6,
            WaistPitch=-6, WaistYaw=-26, WaistRoll=-6, NeckYaw=44,
            RShPitch=82, RShYaw=-48, RShRoll=34, RElbow=12, RWristYaw=80, RWristPitch=-54, RWristRoll=14,
            LShPitch=50, LShYaw=28, LShRoll=-16, LElbow=50,
        ),
        hold_pose=p(
            GUARD_LEFT,
            RootY=-0.14, RootZ=-0.22, RootPitch=-6, RootYaw=-24, RootRoll=-5,
            WaistPitch=-4, WaistYaw=-22, WaistRoll=-5, NeckYaw=36,
            RShPitch=78, RShYaw=-40, RShRoll=28, RElbow=18, RWristYaw=68, RWristPitch=-46, RWristRoll=10,
            LShPitch=44, LShYaw=22, LShRoll=-16, LElbow=48,
        ),
        end_pose=GUARD_LEFT,
        t_coil=0.37, t_impact=0.56, t_hold=0.64,
    )

    # 8. DuelAttack_Left_2 (0.90s): Rising Backhand Diagonal (Left-Low -> Right-High)
    add_whip(
        "DuelAttack_Left_2", 0.90, PRIO_ACTION3, "Action3", True, 0.06, 0.14, True, light_markers("Left_2"),
        start_pose=GUARD_LEFT,
        coil_pose=p(
            GUARD_LEFT,
            RootY=-0.20, RootZ=0.16, RootPitch=-10, RootYaw=32, RootRoll=6,
            WaistPitch=-8, WaistYaw=30, WaistRoll=6, NeckYaw=-48,
            RShPitch=58, RShYaw=48, RShRoll=-22, RElbow=36, RWristYaw=90, RWristPitch=-40, RWristRoll=-8,
            LShPitch=10, LShYaw=-30, LShRoll=-34, LElbow=42,
        ),
        mid_pose=p(
            GUARD_LEFT,
            RootY=-0.16, RootZ=-0.22, RootPitch=-8, RootYaw=-2, RootRoll=-3,
            WaistPitch=-6, WaistYaw=-6, WaistRoll=-4, NeckYaw=8,
            RShPitch=80, RShYaw=2, RShRoll=12, RElbow=8, RWristYaw=96, RWristPitch=-52, RWristRoll=8,
            LShPitch=38, LShYaw=18, LShRoll=-18, LElbow=48,
        ),
        impact_pose=p(
            GUARD_LEFT,
            RootY=-0.10, RootZ=-0.28, RootPitch=-4, RootYaw=-28, RootRoll=-6,
            WaistPitch=-2, WaistYaw=-26, WaistRoll=-6, NeckYaw=44,
            RShPitch=96, RShYaw=-48, RShRoll=34, RElbow=12, RWristYaw=100, RWristPitch=-56, RWristRoll=14,
            LShPitch=52, LShYaw=30, LShRoll=-16, LElbow=50,
        ),
        hold_pose=p(
            GUARD_LEFT,
            RootY=-0.10, RootZ=-0.22, RootPitch=-4, RootYaw=-24, RootRoll=-5,
            WaistPitch=-2, WaistYaw=-22, WaistRoll=-5, NeckYaw=36,
            RShPitch=88, RShYaw=-40, RShRoll=28, RElbow=18, RWristYaw=84, RWristPitch=-48, RWristRoll=10,
            LShPitch=46, LShYaw=24, LShRoll=-16, LElbow=48,
        ),
        end_pose=GUARD_LEFT,
        t_coil=0.37, t_impact=0.56, t_hold=0.64,
    )

    # 9. DuelAttack_Left_3 (0.90s): Full-torque Backhand Finisher Rip
    add_whip(
        "DuelAttack_Left_3", 0.90, PRIO_ACTION3, "Action3", True, 0.06, 0.14, True, light_markers("Left_3"),
        start_pose=GUARD_LEFT,
        coil_pose=p(
            GUARD_LEFT,
            RootY=-0.16, RootZ=0.20, RootPitch=-6, RootYaw=36, RootRoll=7,
            WaistPitch=-6, WaistYaw=34, WaistRoll=7, NeckYaw=-54,
            RShPitch=76, RShYaw=52, RShRoll=-22, RElbow=34, RWristYaw=76, RWristPitch=-36, RWristRoll=-10,
            LShPitch=8, LShYaw=-34, LShRoll=-36, LElbow=40,
        ),
        mid_pose=p(
            GUARD_LEFT,
            RootY=-0.18, RootZ=-0.24, RootPitch=-10, RootYaw=-4, RootRoll=-4,
            WaistPitch=-8, WaistYaw=-8, WaistRoll=-5, NeckYaw=10,
            RShPitch=80, RShYaw=0, RShRoll=14, RElbow=8, RWristYaw=82, RWristPitch=-54, RWristRoll=10,
            LShPitch=40, LShYaw=20, LShRoll=-18, LElbow=48,
        ),
        impact_pose=p(
            GUARD_LEFT,
            RootY=-0.16, RootZ=-0.32, RootPitch=-8, RootYaw=-34, RootRoll=-8,
            WaistPitch=-6, WaistYaw=-32, WaistRoll=-8, NeckYaw=50,
            RShPitch=80, RShYaw=-54, RShRoll=36, RElbow=12, RWristYaw=86, RWristPitch=-56, RWristRoll=16,
            LShPitch=54, LShYaw=32, LShRoll=-16, LElbow=52,
        ),
        hold_pose=p(
            GUARD_LEFT,
            RootY=-0.14, RootZ=-0.26, RootPitch=-6, RootYaw=-28, RootRoll=-6,
            WaistPitch=-4, WaistYaw=-26, WaistRoll=-6, NeckYaw=42,
            RShPitch=76, RShYaw=-44, RShRoll=30, RElbow=18, RWristYaw=74, RWristPitch=-48, RWristRoll=12,
            LShPitch=48, LShYaw=26, LShRoll=-16, LElbow=50,
        ),
        end_pose=GUARD_LEFT,
        t_coil=0.37, t_impact=0.56, t_hold=0.64,
    )

    # 10. DuelAttack_Top_1 (0.90s): Controlled For Honor Overhead Chopper (-39 deg below-waist chop)
    add_whip(
        "DuelAttack_Top_1", 0.90, PRIO_ACTION3, "Action3", True, 0.06, 0.14, True, light_markers("Top_1"),
        start_pose=GUARD_TOP,
        coil_pose=p(
            GUARD_TOP,
            RootY=0.04, RootZ=0.18, RootPitch=10, RootYaw=-14, RootRoll=-3,
            WaistPitch=12, WaistYaw=-12, WaistRoll=-3, NeckPitch=-10, NeckYaw=22,
            RShPitch=136, RShYaw=-16, RShRoll=22, RElbow=24, RWristYaw=-10, RWristPitch=-18, RWristRoll=8,
            LShPitch=60, LShYaw=26, LShRoll=-18, LElbow=62,
        ),
        mid_pose=p(
            GUARD_TOP,
            RootY=-0.10, RootZ=-0.20, RootPitch=-12, RootYaw=4, RootRoll=2,
            WaistPitch=-12, WaistYaw=6, WaistRoll=2, NeckPitch=6, NeckYaw=-8,
            RShPitch=88, RShYaw=2, RShRoll=-4, RElbow=8, RWristYaw=-12, RWristPitch=-54, RWristRoll=0,
            LShPitch=14, LShYaw=-14, LShRoll=-28, LElbow=48,
        ),
        impact_pose=p(
            GUARD_TOP,
            RootY=0.04, RootZ=-0.24, RootPitch=-14, RootYaw=14, RootRoll=4,
            WaistPitch=-14, WaistYaw=14, WaistRoll=4, NeckPitch=8, NeckYaw=-20,
            RShPitch=57, RShYaw=14, RShRoll=-8, RElbow=16, RWristYaw=-14, RWristPitch=-102, RWristRoll=-4,
            LShPitch=-22, LShYaw=-26, LShRoll=-32, LElbow=42,
        ),
        hold_pose=p(
            GUARD_TOP,
            RootY=0.02, RootZ=-0.20, RootPitch=-12, RootYaw=12, RootRoll=3,
            WaistPitch=-12, WaistYaw=12, WaistRoll=3, NeckPitch=6, NeckYaw=-18,
            RShPitch=56, RShYaw=12, RShRoll=-6, RElbow=20, RWristYaw=-12, RWristPitch=-90, RWristRoll=-4,
            LShPitch=-18, LShYaw=-22, LShRoll=-28, LElbow=46,
        ),
        end_pose=GUARD_TOP,
        t_coil=0.37, t_impact=0.56, t_hold=0.64,
    )

    # 11. DuelAttack_Top_2 (0.90s): Steep Angled Executioner Overhead Chop (High-Right -> -39 deg Low-Left)
    add_whip(
        "DuelAttack_Top_2", 0.90, PRIO_ACTION3, "Action3", True, 0.06, 0.14, True, light_markers("Top_2"),
        start_pose=GUARD_TOP,
        coil_pose=p(
            GUARD_TOP,
            RootY=0.04, RootZ=0.18, RootPitch=10, RootYaw=-24, RootRoll=-4,
            WaistPitch=12, WaistYaw=-22, WaistRoll=-4, NeckPitch=-10, NeckYaw=36,
            RShPitch=132, RShYaw=-32, RShRoll=32, RElbow=24, RWristYaw=-26, RWristPitch=-16, RWristRoll=10,
            LShPitch=62, LShYaw=28, LShRoll=-18, LElbow=62,
        ),
        mid_pose=p(
            GUARD_TOP,
            RootY=-0.10, RootZ=-0.20, RootPitch=-12, RootYaw=4, RootRoll=3,
            WaistPitch=-12, WaistYaw=8, WaistRoll=3, NeckPitch=6, NeckYaw=-10,
            RShPitch=86, RShYaw=0, RShRoll=-4, RElbow=8, RWristYaw=-30, RWristPitch=-54, RWristRoll=-4,
            LShPitch=14, LShYaw=-16, LShRoll=-28, LElbow=48,
        ),
        impact_pose=p(
            GUARD_TOP,
            RootY=0.06, RootZ=-0.24, RootPitch=-15, RootYaw=22, RootRoll=5,
            WaistPitch=-15, WaistYaw=20, WaistRoll=5, NeckPitch=8, NeckYaw=-32,
            RShPitch=52, RShYaw=26, RShRoll=-12, RElbow=15, RWristYaw=-32, RWristPitch=-105, RWristRoll=-8,
            LShPitch=-24, LShYaw=-28, LShRoll=-34, LElbow=42,
        ),
        hold_pose=p(
            GUARD_TOP,
            RootY=0.04, RootZ=-0.20, RootPitch=-13, RootYaw=18, RootRoll=4,
            WaistPitch=-13, WaistYaw=16, WaistRoll=4, NeckPitch=6, NeckYaw=-26,
            RShPitch=52, RShYaw=22, RShRoll=-10, RElbow=19, RWristYaw=-28, RWristPitch=-94, RWristRoll=-6,
            LShPitch=-18, LShYaw=-24, LShRoll=-30, LElbow=46,
        ),
        end_pose=GUARD_TOP,
        t_coil=0.37, t_impact=0.56, t_hold=0.64,
    )

    # 12. DuelAttack_Top_3 (0.90s): Full-Leverage Skull-Splitter Finisher (-41 deg deep chop)
    add_whip(
        "DuelAttack_Top_3", 0.90, PRIO_ACTION3, "Action3", True, 0.06, 0.14, True, light_markers("Top_3"),
        start_pose=GUARD_TOP,
        coil_pose=p(
            GUARD_TOP,
            RootY=0.08, RootZ=0.22, RootPitch=12, RootYaw=-18, RootRoll=-4,
            WaistPitch=14, WaistYaw=-16, WaistRoll=-4, NeckPitch=-12, NeckYaw=28,
            RShPitch=142, RShYaw=-20, RShRoll=26, RElbow=24, RWristYaw=-10, RWristPitch=-16, RWristRoll=8,
            LShPitch=68, LShYaw=28, LShRoll=-18, LElbow=64,
        ),
        mid_pose=p(
            GUARD_TOP,
            RootY=-0.10, RootZ=-0.22, RootPitch=-14, RootYaw=4, RootRoll=2,
            WaistPitch=-14, WaistYaw=8, WaistRoll=2, NeckPitch=8, NeckYaw=-8,
            RShPitch=88, RShYaw=2, RShRoll=-4, RElbow=8, RWristYaw=-12, RWristPitch=-56, RWristRoll=0,
            LShPitch=12, LShYaw=-16, LShRoll=-30, LElbow=46,
        ),
        impact_pose=p(
            GUARD_TOP,
            RootY=0.12, RootZ=-0.26, RootPitch=-15, RootYaw=16, RootRoll=5,
            WaistPitch=-15, WaistYaw=16, WaistRoll=5, NeckPitch=10, NeckYaw=-24,
            RShPitch=58, RShYaw=16, RShRoll=-8, RElbow=16, RWristYaw=-14, RWristPitch=-104, RWristRoll=-4,
            LShPitch=-28, LShYaw=-30, LShRoll=-34, LElbow=40,
        ),
        hold_pose=p(
            GUARD_TOP,
            RootY=0.08, RootZ=-0.22, RootPitch=-13, RootYaw=14, RootRoll=4,
            WaistPitch=-13, WaistYaw=14, WaistRoll=4, NeckPitch=8, NeckYaw=-20,
            RShPitch=57, RShYaw=14, RShRoll=-6, RElbow=20, RWristYaw=-12, RWristPitch=-92, RWristRoll=-4,
            LShPitch=-22, LShYaw=-26, LShRoll=-30, LElbow=44,
        ),
        end_pose=GUARD_TOP,
        t_coil=0.37, t_impact=0.56, t_hold=0.64,
    )

    # =========================================================================
    # GROUP C: DUEL DEDICATED HEAVY ATTACKS (3 CLIPS, 1.26s)
    # =========================================================================
    heavy_markers = lambda tag: [(0.56, "WhipStart", tag), (0.75, "VisualImpact", tag), (0.86, "Impact", tag)]

    # 13. DuelAttack_Top_Heavy (1.26s): Towering Raider Overhead Crusher (-42 deg deep chop)
    add_whip(
        "DuelAttack_Top_Heavy", 1.26, PRIO_ACTION3, "Action3", True, 0.08, 0.16, True, heavy_markers("Top_Heavy"),
        start_pose=GUARD_TOP,
        coil_pose=p(
            GUARD_TOP,
            RootY=0.10, RootZ=0.26, RootPitch=14, RootYaw=-22, RootRoll=-4,
            WaistPitch=16, WaistYaw=-20, WaistRoll=-4, NeckPitch=-14, NeckYaw=32,
            RShPitch=144, RShYaw=-22, RShRoll=28, RElbow=22, RWristYaw=-12, RWristPitch=-14, RWristRoll=8,
            LShPitch=72, LShYaw=32, LShRoll=-18, LElbow=64,
        ),
        mid_pose=p(
            GUARD_TOP,
            RootY=-0.10, RootZ=-0.24, RootPitch=-14, RootYaw=6, RootRoll=2,
            WaistPitch=-16, WaistYaw=8, WaistRoll=2, NeckPitch=10, NeckYaw=-10,
            RShPitch=88, RShYaw=2, RShRoll=-4, RElbow=8, RWristYaw=-12, RWristPitch=-58, RWristRoll=0,
            LShPitch=10, LShYaw=-18, LShRoll=-32, LElbow=44,
        ),
        impact_pose=p(
            GUARD_TOP,
            RootY=0.10, RootZ=-0.28, RootPitch=-15, RootYaw=20, RootRoll=5,
            WaistPitch=-15, WaistYaw=20, WaistRoll=5, NeckPitch=10, NeckYaw=-28,
            RShPitch=56, RShYaw=18, RShRoll=-8, RElbow=16, RWristYaw=-14, RWristPitch=-106, RWristRoll=-4,
            LShPitch=-30, LShYaw=-32, LShRoll=-38, LElbow=38,
        ),
        hold_pose=p(
            GUARD_TOP,
            RootY=0.08, RootZ=-0.24, RootPitch=-14, RootYaw=18, RootRoll=4,
            WaistPitch=-14, WaistYaw=18, WaistRoll=4, NeckPitch=8, NeckYaw=-24,
            RShPitch=56, RShYaw=16, RShRoll=-6, RElbow=18, RWristYaw=-12, RWristPitch=-100, RWristRoll=-4,
            LShPitch=-24, LShYaw=-28, LShRoll=-34, LElbow=42,
        ),
        end_pose=GUARD_TOP,
        t_coil=0.56, t_impact=0.84, t_hold=0.96,
    )

    # 14. DuelAttack_Right_Heavy (1.26s): Huge wide right-back haul -> massive diagonal cleave
    add_whip(
        "DuelAttack_Right_Heavy", 1.26, PRIO_ACTION3, "Action3", True, 0.08, 0.16, True, heavy_markers("Right_Heavy"),
        start_pose=GUARD_RIGHT,
        coil_pose=p(
            GUARD_RIGHT,
            RootY=-0.18, RootZ=0.26, RootPitch=8, RootYaw=-42, RootRoll=-8,
            WaistPitch=10, WaistYaw=-40, WaistRoll=-8, NeckYaw=64,
            RShPitch=92, RShYaw=-68, RShRoll=56, RElbow=28, RWristYaw=-64, RWristPitch=-6, RWristRoll=14,
            LShPitch=60, LShYaw=38, LShRoll=-24, LElbow=64,
        ),
        mid_pose=p(
            GUARD_RIGHT,
            RootY=-0.22, RootZ=-0.26, RootPitch=-12, RootYaw=6, RootRoll=6,
            WaistPitch=-14, WaistYaw=10, WaistRoll=7, NeckYaw=-12,
            RShPitch=82, RShYaw=-2, RShRoll=-6, RElbow=8, RWristYaw=-72, RWristPitch=-50, RWristRoll=-8,
            LShPitch=14, LShYaw=-18, LShRoll=-34, LElbow=46,
        ),
        impact_pose=p(
            GUARD_RIGHT,
            RootY=-0.22, RootZ=-0.34, RootPitch=-14, RootYaw=36, RootRoll=10,
            WaistPitch=-14, WaistYaw=34, WaistRoll=10, NeckYaw=-54,
            RShPitch=68, RShYaw=58, RShRoll=-26, RElbow=14, RWristYaw=-76, RWristPitch=-48, RWristRoll=-16,
            LShPitch=-28, LShYaw=-34, LShRoll=-38, LElbow=40,
        ),
        hold_pose=p(
            GUARD_RIGHT,
            RootY=-0.20, RootZ=-0.28, RootPitch=-12, RootYaw=32, RootRoll=8,
            WaistPitch=-12, WaistYaw=30, WaistRoll=8, NeckYaw=-46,
            RShPitch=64, RShYaw=50, RShRoll=-22, RElbow=18, RWristYaw=-68, RWristPitch=-44, RWristRoll=-12,
            LShPitch=-22, LShYaw=-28, LShRoll=-34, LElbow=44,
        ),
        end_pose=GUARD_RIGHT,
        t_coil=0.56, t_impact=0.82, t_hold=0.94,
    )

    # 15. DuelAttack_Left_Heavy (1.26s): Massive coiled left load -> explosive supinated backhand rip
    add_whip(
        "DuelAttack_Left_Heavy", 1.26, PRIO_ACTION3, "Action3", True, 0.08, 0.16, True, heavy_markers("Left_Heavy"),
        start_pose=GUARD_LEFT,
        coil_pose=p(
            GUARD_LEFT,
            RootY=-0.18, RootZ=0.26, RootPitch=-8, RootYaw=42, RootRoll=8,
            WaistPitch=-8, WaistYaw=40, WaistRoll=8, NeckYaw=-62,
            RShPitch=66, RShYaw=56, RShRoll=-26, RElbow=34, RWristYaw=72, RWristPitch=-38, RWristRoll=-12,
            LShPitch=4, LShYaw=-38, LShRoll=-40, LElbow=38,
        ),
        mid_pose=p(
            GUARD_LEFT,
            RootY=-0.20, RootZ=-0.26, RootPitch=-10, RootYaw=-4, RootRoll=-5,
            WaistPitch=-10, WaistYaw=-8, WaistRoll=-6, NeckYaw=12,
            RShPitch=82, RShYaw=0, RShRoll=14, RElbow=8, RWristYaw=78, RWristPitch=-54, RWristRoll=10,
            LShPitch=42, LShYaw=22, LShRoll=-18, LElbow=48,
        ),
        impact_pose=p(
            GUARD_LEFT,
            RootY=-0.18, RootZ=-0.34, RootPitch=-10, RootYaw=-38, RootRoll=-10,
            WaistPitch=-8, WaistYaw=-36, WaistRoll=-10, NeckYaw=56,
            RShPitch=90, RShYaw=-58, RShRoll=40, RElbow=12, RWristYaw=82, RWristPitch=-58, RWristRoll=16,
            LShPitch=58, LShYaw=36, LShRoll=-16, LElbow=52,
        ),
        hold_pose=p(
            GUARD_LEFT,
            RootY=-0.16, RootZ=-0.28, RootPitch=-8, RootYaw=-32, RootRoll=-8,
            WaistPitch=-6, WaistYaw=-30, WaistRoll=-8, NeckYaw=48,
            RShPitch=84, RShYaw=-48, RShRoll=32, RElbow=18, RWristYaw=70, RWristPitch=-50, RWristRoll=12,
            LShPitch=52, LShYaw=30, LShRoll=-16, LElbow=50,
        ),
        end_pose=GUARD_LEFT,
        t_coil=0.56, t_impact=0.82, t_hold=0.94,
    )

    # =========================================================================
    # GROUP D: DUEL RIPOSTE COUNTERS (2 CLIPS)
    # =========================================================================

    # 16. DuelRiposte_Light (0.56s): Snappy lightning post-parry diagonal slash
    add_whip(
        "DuelRiposte_Light", 0.56, PRIO_ACTION3, "Action3", True, 0.04, 0.12, False,
        [(0.14, "WhipStart", "Riposte_Light"), (0.34, "Impact", "Riposte_Light")],
        start_pose=GUARD_RIGHT,
        coil_pose=p(
            GUARD_RIGHT,
            RootY=-0.14, RootZ=0.14, RootPitch=4, RootYaw=-28, RootRoll=-5,
            WaistPitch=4, WaistYaw=-26, WaistRoll=-5, NeckYaw=44,
            RShPitch=88, RShYaw=-54, RShRoll=48, RElbow=34, RWristYaw=-60, RWristPitch=-10, RWristRoll=10,
            LShPitch=48, LShYaw=28, LShRoll=-22, LElbow=60,
        ),
        mid_pose=p(
            GUARD_RIGHT,
            RootY=-0.18, RootZ=-0.24, RootPitch=-10, RootYaw=6, RootRoll=4,
            WaistPitch=-10, WaistYaw=10, WaistRoll=5, NeckYaw=-10,
            RShPitch=82, RShYaw=-2, RShRoll=-6, RElbow=8, RWristYaw=-68, RWristPitch=-50, RWristRoll=-8,
            LShPitch=14, LShYaw=-16, LShRoll=-28, LElbow=48,
        ),
        impact_pose=p(
            GUARD_RIGHT,
            RootY=-0.18, RootZ=-0.30, RootPitch=-12, RootYaw=28, RootRoll=6,
            WaistPitch=-12, WaistYaw=26, WaistRoll=6, NeckYaw=-42,
            RShPitch=66, RShYaw=50, RShRoll=-22, RElbow=14, RWristYaw=-72, RWristPitch=-48, RWristRoll=-14,
            LShPitch=-18, LShYaw=-26, LShRoll=-32, LElbow=44,
        ),
        hold_pose=p(
            GUARD_RIGHT,
            RootY=-0.16, RootZ=-0.24, RootPitch=-10, RootYaw=24, RootRoll=5,
            WaistPitch=-10, WaistYaw=22, WaistRoll=5, NeckYaw=-36,
            RShPitch=62, RShYaw=42, RShRoll=-18, RElbow=18, RWristYaw=-64, RWristPitch=-44, RWristRoll=-10,
            LShPitch=-14, LShYaw=-22, LShRoll=-28, LElbow=46,
        ),
        end_pose=GUARD_RIGHT,
        t_coil=0.14, t_impact=0.33, t_hold=0.41,
    )

    # 17. DuelRiposte_Heavy (0.84s): Brutal post-parry executioner overhead-diagonal chop (-40 deg)
    add_whip(
        "DuelRiposte_Heavy", 0.84, PRIO_ACTION3, "Action3", True, 0.05, 0.14, False,
        [(0.30, "WhipStart", "Riposte_Heavy"), (0.56, "Impact", "Riposte_Heavy")],
        start_pose=GUARD_TOP,
        coil_pose=p(
            GUARD_TOP,
            RootY=0.06, RootZ=0.22, RootPitch=12, RootYaw=-26, RootRoll=-4,
            WaistPitch=14, WaistYaw=-24, WaistRoll=-4, NeckPitch=-10, NeckYaw=40,
            RShPitch=138, RShYaw=-32, RShRoll=34, RElbow=24, RWristYaw=-24, RWristPitch=-16, RWristRoll=10,
            LShPitch=64, LShYaw=30, LShRoll=-18, LElbow=62,
        ),
        mid_pose=p(
            GUARD_TOP,
            RootY=-0.10, RootZ=-0.22, RootPitch=-14, RootYaw=6, RootRoll=3,
            WaistPitch=-14, WaistYaw=8, WaistRoll=3, NeckPitch=8, NeckYaw=-10,
            RShPitch=88, RShYaw=0, RShRoll=-4, RElbow=8, RWristYaw=-26, RWristPitch=-56, RWristRoll=-4,
            LShPitch=12, LShYaw=-18, LShRoll=-32, LElbow=44,
        ),
        impact_pose=p(
            GUARD_TOP,
            RootY=0.08, RootZ=-0.26, RootPitch=-15, RootYaw=24, RootRoll=5,
            WaistPitch=-15, WaistYaw=22, WaistRoll=5, NeckPitch=10, NeckYaw=-34,
            RShPitch=52, RShYaw=26, RShRoll=-12, RElbow=15, RWristYaw=-28, RWristPitch=-106, RWristRoll=-8,
            LShPitch=-26, LShYaw=-30, LShRoll=-36, LElbow=40,
        ),
        hold_pose=p(
            GUARD_TOP,
            RootY=0.06, RootZ=-0.22, RootPitch=-14, RootYaw=20, RootRoll=4,
            WaistPitch=-14, WaistYaw=18, WaistRoll=4, NeckPitch=8, NeckYaw=-28,
            RShPitch=52, RShYaw=22, RShRoll=-10, RElbow=18, RWristYaw=-24, RWristPitch=-98, RWristRoll=-6,
            LShPitch=-20, LShYaw=-26, LShRoll=-32, LElbow=44,
        ),
        end_pose=GUARD_RIGHT,
        t_coil=0.30, t_impact=0.55, t_hold=0.65,
    )

    # =========================================================================
    # GROUP E: PILOT FINISHER (1 CLIP, 1.24s, FULL BODY, ACTION4)
    # =========================================================================
    decap_start = {
        "RootY": -0.14, "RootZ": 0.04, "RootPitch": -10, "RootYaw": -16, "RootRoll": -4,
        "WaistPitch": -10, "WaistYaw": -14, "WaistRoll": -4, "NeckPitch": -24, "NeckYaw": 22,
        "RShPitch": 36, "RShYaw": -24, "RShRoll": 22, "RElbow": 42, "RWristYaw": -24, "RWristPitch": -14, "RWristRoll": -8,
        "LShPitch": 28, "LShYaw": 14, "LShRoll": -18, "LElbow": 42, "LWristYaw": 0, "LWristPitch": 0, "LWristRoll": 0,
        "LHipPitch": 22, "LHipYaw": -8, "LHipRoll": -10, "LKnee": -30, "LAnklePitch": 12,
        "RHipPitch": -8, "RHipYaw": 12, "RHipRoll": 10, "RKnee": -22, "RAnklePitch": 14,
    }
    add_whip(
        "Finisher_BladeDecap", 1.24, PRIO_ACTION4, "Action4", False, 0.08, 0.16, False,
        [(0.50, "WhipStart", "BladeDecap"), (0.64, "DecapImpact", "Decap")],
        start_pose=decap_start,
        coil_pose=p(
            decap_start,
            RootY=-0.26, RootZ=0.18, RootPitch=-10, RootYaw=-36, RootRoll=-8,
            WaistPitch=-10, WaistYaw=-34, WaistRoll=-8, NeckPitch=-28, NeckYaw=52,
            RShPitch=88, RShYaw=-62, RShRoll=52, RElbow=30, RWristYaw=-66, RWristPitch=-12, RWristRoll=12,
            LShPitch=52, LShYaw=28, LShRoll=-28, LElbow=54,
            LHipPitch=36, LHipYaw=-12, LHipRoll=-16, LKnee=-50, LAnklePitch=20,
            RHipPitch=-16, RHipYaw=18, RHipRoll=16, RKnee=-34, RAnklePitch=22,
        ),
        mid_pose=p(
            decap_start,
            RootY=-0.34, RootZ=-0.16, RootPitch=-14, RootYaw=4, RootRoll=6,
            WaistPitch=-14, WaistYaw=8, WaistRoll=6, NeckPitch=-20, NeckYaw=-8,
            RShPitch=78, RShYaw=-4, RShRoll=-6, RElbow=8, RWristYaw=-74, RWristPitch=-46, RWristRoll=-8,
            LShPitch=16, LShYaw=-14, LShRoll=-32, LElbow=46,
            LHipPitch=48, LHipYaw=-10, LHipRoll=-16, LKnee=-60, LAnklePitch=22,
            RHipPitch=6, RHipYaw=14, RHipRoll=16, RKnee=-48, RAnklePitch=28,
        ),
        impact_pose=p(
            decap_start,
            RootY=-0.36, RootZ=-0.24, RootPitch=-14, RootYaw=32, RootRoll=8,
            WaistPitch=-14, WaistYaw=30, WaistRoll=8, NeckPitch=-18, NeckYaw=-42,
            RShPitch=74, RShYaw=52, RShRoll=-22, RElbow=14, RWristYaw=-78, RWristPitch=-42, RWristRoll=-14,
            LShPitch=-24, LShYaw=-28, LShRoll=-36, LElbow=40,
            LHipPitch=50, LHipYaw=-12, LHipRoll=-18, LKnee=-62, LAnklePitch=24,
            RHipPitch=8, RHipYaw=16, RHipRoll=18, RKnee=-50, RAnklePitch=30,
        ),
        hold_pose=p(
            decap_start,
            RootY=-0.34, RootZ=-0.20, RootPitch=-12, RootYaw=28, RootRoll=6,
            WaistPitch=-12, WaistYaw=26, WaistRoll=6, NeckPitch=-20, NeckYaw=-36,
            RShPitch=70, RShYaw=44, RShRoll=-18, RElbow=18, RWristYaw=-70, RWristPitch=-38, RWristRoll=-10,
            LShPitch=-18, LShYaw=-24, LShRoll=-30, LElbow=44,
            LHipPitch=48, LHipYaw=-10, LHipRoll=-18, LKnee=-60, LAnklePitch=22,
            RHipPitch=6, RHipYaw=14, RHipRoll=18, RKnee=-48, RAnklePitch=28,
        ),
        end_pose=FREEFLOW_IDLE,
        t_coil=0.49, t_impact=0.64, t_hold=0.86,
    )

    return specs


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = FPS

    rig_obj, _, _, _ = pilot.build_r15_rig()
    specs = build_remaining_18_specs()

    actions_by_name = {}
    exported_entries = []

    for spec in specs:
        key = spec["key"]
        for clip_name, mirrored, hand_tag in [(f"{key}_R", False, "R"), (f"{key}_L", True, "L")]:
            act = p4.build_baked_action(rig_obj, clip_name, spec["baked_frames"], mirrored=mirrored)
            actions_by_name[clip_name] = act
            rbxmx_path = os.path.join(EXPORT_RBXMX_DIR, f"{clip_name}.rbxmx")
            fbx_path = os.path.join(EXPORT_FBX_DIR, f"{clip_name}.fbx")
            p4.export_rbxmx_dense(rig_obj, act, spec, clip_name, rbxmx_path)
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

    specs_json = os.path.join(SCRIPT_DIR, "batch1_whip_remaining_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)
    print(f"REMAINING_18_EXPORTED | unique={len(specs)} tracks={len(exported_entries)}")

    # Sheet 1: Free-Flow RMB Heavies & Specials (Third-Person Studio Camera)
    p4.render_grid_sheet(
        rig_obj,
        [
            (actions_by_name["FreeFlow_HeavySlam_R"], 0.33),
            (actions_by_name["FreeFlow_HeavySlam_R"], 0.43),
            (actions_by_name["FreeFlow_HeavySlam_R"], 0.52),
            (actions_by_name["FreeFlow_HeavyWhirlwind_R"], 0.24),
            (actions_by_name["FreeFlow_HeavyWhirlwind_R"], 0.36),
            (actions_by_name["FreeFlow_HeavyWhirlwind_R"], 0.48),
            (actions_by_name["FreeFlow_RunningSlash_R"], 0.15),
            (actions_by_name["FreeFlow_RunningSlash_R"], 0.24),
            (actions_by_name["FreeFlow_RunningSlash_R"], 0.32),
            (actions_by_name["FreeFlow_JumpPlunge_R"], 0.24),
            (actions_by_name["FreeFlow_JumpPlunge_R"], 0.33),
            (actions_by_name["FreeFlow_JumpPlunge_R"], 0.42),
        ],
        cols=3,
        rows=4,
        out_path=os.path.join(SCRIPT_DIR, "preview_whip_freeflow_specials_tps.png"),
        cam_loc=(0.35, -6.8, 5.9),
        cam_target=(0.0, 1.35, 2.35),
    )

    # Sheet 2: Duel Heavy + Riposte + Decap Showcase (3/4 Front Combat Camera)
    p4.render_grid_sheet(
        rig_obj,
        [
            (actions_by_name["DuelAttack_Top_Heavy_R"], 0.56),
            (actions_by_name["DuelAttack_Top_Heavy_R"], 0.70),
            (actions_by_name["DuelAttack_Top_Heavy_R"], 0.82),
            (actions_by_name["DuelAttack_Left_Heavy_R"], 0.56),
            (actions_by_name["DuelAttack_Left_Heavy_R"], 0.70),
            (actions_by_name["DuelAttack_Left_Heavy_R"], 0.82),
            (actions_by_name["DuelAttack_Right_Heavy_R"], 0.56),
            (actions_by_name["DuelAttack_Right_Heavy_R"], 0.70),
            (actions_by_name["DuelAttack_Right_Heavy_R"], 0.82),
            (actions_by_name["Finisher_BladeDecap_R"], 0.49),
            (actions_by_name["Finisher_BladeDecap_R"], 0.57),
            (actions_by_name["Finisher_BladeDecap_R"], 0.64),
        ],
        cols=3,
        rows=4,
        out_path=os.path.join(SCRIPT_DIR, "preview_whip_duel_heavy_front.png"),
        cam_loc=(5.4, 6.2, 3.8),
        cam_target=(0.0, 0.65, 2.35),
    )

    blend_path = os.path.join(SCRIPT_DIR, "R15WhipAllRemaining.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("REMAINING_18_BUILD_DONE:", blend_path)


if __name__ == "__main__":
    main()
