"""
Blender 5.0+ Headless Generator for Beyond the Wall Animation Batch 2 (11 Unique Clips = 16 Open Cloud Tracks):
  - Group A (4 Clips = 4 Tracks, Action2, 0.44s, Full Body):
      DodgeRoll_Forward, DodgeRoll_Back, DodgeRoll_Left, DodgeRoll_Right
  - Group B (7 Clips = 12 Tracks, Action4, Full Body, synced 1:1 with MedicalConfig.FinisherSpecs):
      Finisher_BladeImpale (1.78s, R+L), Finisher_BladeTripleSlash (2.05s, R+L),
      Finisher_BladeGuillotine (1.92s, R+L), Finisher_BladePommelCleave (1.68s, R+L),
      Finisher_UnarmedDoubleStomp (1.74s, R), Finisher_UnarmedPuntKick (1.52s, R),
      Finisher_GunExec (1.10s, R+L)
"""

import json
import math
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
os.makedirs(EXPORT_RBXMX_DIR, exist_ok=True)
os.makedirs(EXPORT_FBX_DIR, exist_ok=True)

FPS = p4.FPS
PRIO_ACTION2 = 3
PRIO_ACTION4 = 5

p = p4.p
FREEFLOW_IDLE = p4.FREEFLOW_IDLE

UNARMED_READY = {
    "RootY": -0.06, "RootZ": 0.0, "RootPitch": -4, "RootYaw": -10, "RootRoll": 0,
    "WaistPitch": -4, "WaistYaw": -8, "WaistRoll": 0,
    "NeckPitch": -12, "NeckYaw": 14,
    "RShPitch": 38, "RShYaw": -14, "RShRoll": 16, "RElbow": 68, "RWristYaw": 0, "RWristPitch": 0, "RWristRoll": 0,
    "LShPitch": 42, "LShYaw": 14, "LShRoll": -16, "LElbow": 72, "LWristYaw": 0, "LWristPitch": 0, "LWristRoll": 0,
    "LHipPitch": 14, "LHipYaw": -6, "LHipRoll": -8, "LKnee": -20, "LAnklePitch": 8,
    "RHipPitch": -8, "RHipYaw": 8, "RHipRoll": 8, "RKnee": -16, "RAnklePitch": 10,
}

FIN_APPROACH_START = {
    "RootY": -0.14, "RootZ": 0.04, "RootPitch": -10, "RootYaw": -16, "RootRoll": -4,
    "WaistPitch": -10, "WaistYaw": -14, "WaistRoll": -4, "NeckPitch": -24, "NeckYaw": 22,
    "RShPitch": 36, "RShYaw": -24, "RShRoll": 22, "RElbow": 42, "RWristYaw": -24, "RWristPitch": -14, "RWristRoll": -8,
    "LShPitch": 28, "LShYaw": 14, "LShRoll": -18, "LElbow": 42, "LWristYaw": 0, "LWristPitch": 0, "LWristRoll": 0,
    "LHipPitch": 22, "LHipYaw": -8, "LHipRoll": -10, "LKnee": -30, "LAnklePitch": 12,
    "RHipPitch": -8, "RHipYaw": 12, "RHipRoll": 10, "RKnee": -22, "RAnklePitch": 14,
}


def sample_multi_stage_clip(duration: float, stages: list[tuple[float, dict, str]]) -> list[tuple[int, dict]]:
    """
    Samples a multi-milestone full-body clip at 60fps.
    stages: ordered list of (time_sec, pose_dict, mode) where mode in {"coil", "whip", "hold", "settle"}.
    """
    total_frames = int(round(duration * FPS))
    all_keys: set[str] = set()
    for _, pd, _ in stages:
        all_keys.update(pd.keys())

    baked: list[tuple[int, dict]] = []
    for f_idx in range(total_frames + 1):
        t = f_idx / float(FPS)
        if t <= stages[0][0]:
            baked.append((f_idx, {k: stages[0][1].get(k, 0.0) for k in all_keys}))
            continue
        if t >= stages[-1][0]:
            baked.append((f_idx, {k: stages[-1][1].get(k, 0.0) for k in all_keys}))
            continue

        seg_idx = 0
        for i in range(len(stages) - 1):
            if stages[i][0] <= t <= stages[i + 1][0]:
                seg_idx = i
                break

        t0, p0, _ = stages[seg_idx]
        t1, p1, mode = stages[seg_idx + 1]
        raw = p4.clamp01((t - t0) / max(t1 - t0, 1e-4))

        pose: dict[str, float] = {}
        for k in all_keys:
            v0 = p0.get(k, 0.0)
            v1 = p1.get(k, 0.0)
            if mode == "whip":
                if k in p4.TORSO_KEYS:
                    u = 1.0 - (1.0 - raw) ** 2.3
                elif k in p4.SHOULDER_KEYS:
                    u = p4.quintic(raw) * 0.40 + (1.0 - (1.0 - raw) ** 1.8) * 0.60
                elif k in p4.DISTAL_KEYS:
                    u = (raw ** 1.45) * 0.45 + p4.quintic(raw) * 0.55
                else:
                    u = p4.quintic(raw)
            elif mode == "coil":
                u = p4.ease_coil(raw)
            elif mode == "hold":
                u = raw * raw * (3.0 - 2.0 * raw)
            else:
                u = p4.quintic(raw)
            pose[k] = p4.lerp_scalar(v0, v1, u)
        baked.append((f_idx, pose))
    return baked


def sample_dodge_roll(direction: str, duration: float = 0.44) -> list[tuple[int, dict]]:
    """
    Athletic 0.44s combat dive-roll (tucked knees, guarded head/arms, floor-safe RootY apex -1.18):
      - Forward:  RootPitch  0 -> -360 deg
      - Back:     RootPitch  0 -> +360 deg
      - Left:     RootRoll   0 -> +360 deg
      - Right:    RootRoll   0 -> -360 deg
    """
    total_frames = int(round(duration * FPS))
    t_launch = 0.07
    t_land = 0.36

    tuck_common = p(
        FREEFLOW_IDLE,
        WaistPitch=-32 if direction != "Back" else 28,
        WaistYaw=0,
        WaistRoll=0,
        NeckPitch=28 if direction != "Back" else -24,
        NeckYaw=0,
        RShPitch=76, RShYaw=24, RShRoll=-14, RElbow=96, RWristYaw=-24, RWristPitch=-18, RWristRoll=0,
        LShPitch=78, LShYaw=-26, LShRoll=14, LElbow=98, LWristYaw=0, LWristPitch=0, LWristRoll=0,
        LHipPitch=98, LHipYaw=-4, LHipRoll=-6, LKnee=-114, LAnklePitch=22,
        RHipPitch=94, RHipYaw=4, RHipRoll=6, RKnee=-112, RAnklePitch=22,
    )

    if direction == "Forward":
        rot_key, full_deg = "RootPitch", -360.0
        end_pose = p(FREEFLOW_IDLE, RootPitch=-360.0)
    elif direction == "Back":
        rot_key, full_deg = "RootPitch", 360.0
        end_pose = p(FREEFLOW_IDLE, RootPitch=360.0)
    elif direction == "Left":
        rot_key, full_deg = "RootRoll", 360.0
        end_pose = p(FREEFLOW_IDLE, RootRoll=360.0)
    else:
        rot_key, full_deg = "RootRoll", -360.0
        end_pose = p(FREEFLOW_IDLE, RootRoll=-360.0)

    all_keys = set(FREEFLOW_IDLE) | set(tuck_common) | {rot_key, "RootY", "RootZ", "RootX"}
    baked: list[tuple[int, dict]] = []

    for f_idx in range(total_frames + 1):
        t = f_idx / float(FPS)
        pose: dict[str, float] = {}
        if t <= t_launch:
            u = p4.ease_coil(t / t_launch)
            for k in all_keys:
                pose[k] = p4.lerp_scalar(FREEFLOW_IDLE.get(k, 0.0), tuck_common.get(k, 0.0), u * 0.75)
            pose[rot_key] = full_deg * 0.14 * u
            pose["RootY"] = p4.lerp_scalar(-0.06, -0.24, u)
        elif t <= t_land:
            raw = p4.clamp01((t - t_launch) / (t_land - t_launch))
            u_rot = raw * 0.35 + p4.quintic(raw) * 0.65
            tuck_env = math.sin(raw * math.pi)
            for k in all_keys:
                base_v = p4.lerp_scalar(tuck_common.get(k, 0.0), end_pose.get(k, 0.0), raw * raw)
                pose[k] = p4.lerp_scalar(base_v, tuck_common.get(k, 0.0), tuck_env * 0.85)
            pose[rot_key] = p4.lerp_scalar(full_deg * 0.14, full_deg * 0.94, u_rot)
            # Keep inverted torso/head cleanly above floor (at 180 deg, UpperTorso+Head extend 1.85 studs downward from LowerTorso)
            pose["RootY"] = -0.24 - 0.16 * math.sin(raw * math.pi)
        else:
            u = p4.quintic((t - t_land) / (duration - t_land))
            land_start = p(end_pose, RootY=-0.22)
            land_start[rot_key] = full_deg * 0.94
            for k in all_keys:
                pose[k] = p4.lerp_scalar(land_start.get(k, 0.0), end_pose.get(k, 0.0), u)
        baked.append((f_idx, pose))
    return baked


def build_batch2_specs() -> list[dict]:
    specs: list[dict] = []

    def add_clip(
        key: str,
        duration: float,
        prio_tok: int,
        prio_name: str,
        fade_in: float,
        fade_out: float,
        mirror_lr: bool,
        markers: list,
        baked_frames: list[tuple[int, dict]],
    ):
        specs.append(
            {
                "key": key,
                "duration": duration,
                "looped": False,
                "priority_token": prio_tok,
                "priority_name": prio_name,
                "upper_only": False,
                "fade_in": fade_in,
                "fade_out": fade_out,
                "has_recovery_tail": False,
                "mirror_lr": mirror_lr,
                "markers": markers,
                "baked_frames": baked_frames,
            }
        )

    # =========================================================================
    # GROUP A: 4 STAGE-2 EVASIVE COMBAT ROLLS (0.44s, Action2, Non-Mirrored)
    # =========================================================================
    for d_dir in ("Forward", "Back", "Left", "Right"):
        add_clip(
            f"DodgeRoll_{d_dir}",
            0.44,
            PRIO_ACTION2,
            "Action2",
            0.04,
            0.10,
            False,
            [(0.06, "RollStart", d_dir), (0.36, "RollLand", d_dir)],
            sample_dodge_roll(d_dir, 0.44),
        )

    # =========================================================================
    # GROUP B: 7 REMAINING FINISHERS (Action4, Synced to MedicalConfig.FinisherSpecs)
    # =========================================================================

    # 1. Finisher_BladeImpale (1.78s, R+L): 0.70s Reverse-Grip Plunge Stab -> 1.34s Centurion Boot Kick Pullout
    impale_coil = p(
        FIN_APPROACH_START,
        RootY=0.06, RootZ=0.14, RootPitch=10, RootYaw=-18, RootRoll=-4,
        WaistPitch=12, WaistYaw=-16, WaistRoll=-4, NeckPitch=-28, NeckYaw=22,
        RShPitch=144, RShYaw=-16, RShRoll=18, RElbow=48, RWristYaw=-18, RWristPitch=18, RWristRoll=6,
        LShPitch=122, LShYaw=22, LShRoll=-16, LElbow=56,
        LHipPitch=20, LHipRoll=-10, LKnee=-28, LAnklePitch=12,
        RHipPitch=-14, RHipRoll=10, RKnee=-20, RAnklePitch=14,
    )
    impale_mid = p(
        FIN_APPROACH_START,
        RootY=-0.38, RootZ=-0.22, RootPitch=-18, RootYaw=6, RootRoll=4,
        WaistPitch=-20, WaistYaw=8, WaistRoll=4, NeckPitch=-26, NeckYaw=-8,
        RShPitch=98, RShYaw=8, RShRoll=4, RElbow=22, RWristYaw=-12, RWristPitch=26, RWristRoll=4,
        LShPitch=92, LShYaw=-12, LShRoll=-6, LElbow=32,
        LHipPitch=44, LHipRoll=-12, LKnee=-62, LAnklePitch=18,
        RHipPitch=-20, RHipRoll=12, RKnee=-48, RAnklePitch=24,
    )
    impale_plunge = p(
        FIN_APPROACH_START,
        RootY=-0.72, RootZ=-0.46, RootPitch=-26, RootYaw=14, RootRoll=6,
        WaistPitch=-26, WaistYaw=14, WaistRoll=4, NeckPitch=-22, NeckYaw=-16,
        RShPitch=58, RShYaw=10, RShRoll=-4, RElbow=18, RWristYaw=-8, RWristPitch=34, RWristRoll=4,
        LShPitch=56, LShYaw=-12, LShRoll=4, LElbow=28,
        LHipPitch=60, LHipRoll=-12, LKnee=-84, LAnklePitch=24,
        RHipPitch=-26, RHipRoll=12, RKnee=-72, RAnklePitch=32,
    )
    impale_boot_plant = p(
        FIN_APPROACH_START,
        RootY=-0.30, RootZ=-0.16, RootPitch=-12, RootYaw=8, RootRoll=-8,
        WaistPitch=-16, WaistYaw=10, WaistRoll=-6, NeckPitch=-30, NeckYaw=-10,
        RShPitch=66, RShYaw=-20, RShRoll=-4, RElbow=34, RWristYaw=-14, RWristPitch=32, RWristRoll=6,
        LShPitch=62, LShYaw=24, LShRoll=6, LElbow=42,
        LHipPitch=24, LHipRoll=-10, LKnee=-36, LAnklePitch=14,
        RHipPitch=78, RHipYaw=8, RHipRoll=10, RKnee=-68, RAnklePitch=8,
    )
    impale_boot_rip = p(
        FIN_APPROACH_START,
        RootY=-0.08, RootZ=0.28, RootPitch=12, RootYaw=-18, RootRoll=-6,
        WaistPitch=14, WaistYaw=-16, WaistRoll=-6, NeckPitch=-22, NeckYaw=18,
        RShPitch=112, RShYaw=-18, RShRoll=28, RElbow=54, RWristYaw=-24, RWristPitch=-20, RWristRoll=12,
        LShPitch=76, LShYaw=18, LShRoll=-20, LElbow=56,
        LHipPitch=14, LHipRoll=-8, LKnee=-24, LAnklePitch=10,
        RHipPitch=62, RHipYaw=6, RHipRoll=6, RKnee=-12, RAnklePitch=-22,
    )
    add_clip(
        "Finisher_BladeImpale",
        1.78,
        PRIO_ACTION4,
        "Action4",
        0.08,
        0.16,
        True,
        [(0.56, "WhipStart", "FleshStab"), (0.70, "StabImpact", "FleshStab"), (1.34, "BootRipImpact", "BootPullout")],
        sample_multi_stage_clip(
            1.78,
            [
                (0.00, FIN_APPROACH_START, "coil"),
                (0.54, impale_coil, "coil"),
                (0.63, impale_mid, "whip"),
                (0.70, impale_plunge, "whip"),
                (0.84, impale_plunge, "hold"),
                (1.16, impale_boot_plant, "coil"),
                (1.34, impale_boot_rip, "whip"),
                (1.48, impale_boot_rip, "hold"),
                (1.78, FREEFLOW_IDLE, "settle"),
            ],
        ),
    )

    # 2. Finisher_BladeTripleSlash (2.05s, R+L): 0.48s Forehand -> 0.96s Backhand Arm-Sever -> 1.54s Decap Cleave
    t1_coil = p(
        FIN_APPROACH_START,
        RootY=-0.24, RootZ=0.14, RootPitch=-8, RootYaw=-34, RootRoll=-6,
        WaistPitch=-8, WaistYaw=-30, WaistRoll=-6, NeckPitch=-26, NeckYaw=44,
        RShPitch=92, RShYaw=-60, RShRoll=50, RElbow=32, RWristYaw=-64, RWristPitch=-10, RWristRoll=12,
        LShPitch=48, LShYaw=26, LShRoll=-24, LElbow=54,
        LHipPitch=32, LHipRoll=-14, LKnee=-46, LAnklePitch=18,
        RHipPitch=-12, RHipRoll=14, RKnee=-30, RAnklePitch=20,
    )
    t1_mid = p(
        FIN_APPROACH_START,
        RootY=-0.34, RootZ=-0.14, RootPitch=-14, RootYaw=4, RootRoll=5,
        WaistPitch=-14, WaistYaw=8, WaistRoll=5, NeckPitch=-22, NeckYaw=-6,
        RShPitch=78, RShYaw=-2, RShRoll=-6, RElbow=8, RWristYaw=-72, RWristPitch=-46, RWristRoll=-8,
        LShPitch=14, LShYaw=-14, LShRoll=-30, LElbow=46,
        LHipPitch=46, LHipRoll=-16, LKnee=-58, LAnklePitch=22,
        RHipPitch=6, RHipRoll=16, RKnee=-46, RAnklePitch=26,
    )
    t1_hit = p(
        FIN_APPROACH_START,
        RootY=-0.38, RootZ=-0.22, RootPitch=-16, RootYaw=32, RootRoll=8,
        WaistPitch=-16, WaistYaw=30, WaistRoll=8, NeckPitch=-20, NeckYaw=-40,
        RShPitch=70, RShYaw=52, RShRoll=-22, RElbow=14, RWristYaw=-76, RWristPitch=-46, RWristRoll=-14,
        LShPitch=-22, LShYaw=-26, LShRoll=-34, LElbow=40,
        LHipPitch=50, LHipRoll=-16, LKnee=-64, LAnklePitch=24,
        RHipPitch=8, RHipRoll=16, RKnee=-50, RAnklePitch=28,
    )
    t2_coil = p(
        t1_hit,
        RootY=-0.34, RootZ=-0.08, RootPitch=-12, RootYaw=36, RootRoll=8,
        WaistPitch=-12, WaistYaw=34, WaistRoll=8, NeckPitch=-22, NeckYaw=-48,
        RShPitch=66, RShYaw=56, RShRoll=-26, RElbow=34, RWristYaw=70, RWristPitch=-36, RWristRoll=-12,
        LShPitch=-12, LShYaw=-32, LShRoll=-36, LElbow=38,
    )
    t2_mid = p(
        FIN_APPROACH_START,
        RootY=-0.36, RootZ=-0.18, RootPitch=-14, RootYaw=-4, RootRoll=-5,
        WaistPitch=-14, WaistYaw=-8, WaistRoll=-5, NeckPitch=-20, NeckYaw=10,
        RShPitch=78, RShYaw=0, RShRoll=14, RElbow=8, RWristYaw=78, RWristPitch=-52, RWristRoll=10,
        LShPitch=38, LShYaw=20, LShRoll=-18, LElbow=48,
        LHipPitch=34, LHipRoll=-14, LKnee=-52, LAnklePitch=20,
        RHipPitch=26, RHipRoll=14, RKnee=-52, RAnklePitch=22,
    )
    t2_hit = p(
        FIN_APPROACH_START,
        RootY=-0.38, RootZ=-0.26, RootPitch=-16, RootYaw=-36, RootRoll=-8,
        WaistPitch=-16, WaistYaw=-34, WaistRoll=-8, NeckPitch=-20, NeckYaw=48,
        RShPitch=86, RShYaw=-58, RShRoll=42, RElbow=12, RWristYaw=82, RWristPitch=-56, RWristRoll=16,
        LShPitch=56, LShYaw=34, LShRoll=-18, LElbow=52,
        LHipPitch=18, LHipRoll=-14, LKnee=-42, LAnklePitch=22,
        RHipPitch=44, RHipRoll=16, RKnee=-62, RAnklePitch=24,
    )
    t3_coil = p(
        t1_coil,
        RootY=-0.28, RootZ=0.18, RootYaw=-40, WaistYaw=-36, NeckYaw=56,
        RShPitch=90, RShYaw=-64, RShRoll=54, RElbow=30, RWristYaw=-68, RWristPitch=-12, RWristRoll=12,
    )
    t3_mid = p(t1_mid, RootY=-0.36, RWristYaw=-76, RWristPitch=-48)
    t3_hit = p(t1_hit, RootY=-0.38, RootYaw=36, WaistYaw=34, RShYaw=56, RWristYaw=-80, RWristPitch=-48)
    add_clip(
        "Finisher_BladeTripleSlash",
        2.05,
        PRIO_ACTION4,
        "Action4",
        0.08,
        0.16,
        True,
        [(0.48, "Slash1", "FleshLight"), (0.96, "Slash2", "SeverArm"), (1.54, "Slash3Decap", "Decap")],
        sample_multi_stage_clip(
            2.05,
            [
                (0.00, FIN_APPROACH_START, "coil"),
                (0.34, t1_coil, "coil"),
                (0.41, t1_mid, "whip"),
                (0.48, t1_hit, "whip"),
                (0.78, t2_coil, "coil"),
                (0.88, t2_mid, "whip"),
                (0.96, t2_hit, "whip"),
                (1.36, t3_coil, "coil"),
                (1.45, t3_mid, "whip"),
                (1.54, t3_hit, "whip"),
                (1.68, t3_hit, "hold"),
                (2.05, FREEFLOW_IDLE, "settle"),
            ],
        ),
    )

    # 3. Finisher_BladeGuillotine (1.92s, R+L): 1.04s Towering Overhead Guillotine (-45 deg) -> 1.52s Side Rip
    guil_coil = p(
        FIN_APPROACH_START,
        RootY=0.10, RootZ=0.22, RootPitch=14, RootYaw=-18, RootRoll=-3,
        WaistPitch=18, WaistYaw=-16, WaistRoll=-3, NeckPitch=-16, NeckYaw=26,
        RShPitch=156, RShYaw=-18, RShRoll=26, RElbow=22, RWristYaw=-10, RWristPitch=-18, RWristRoll=8,
        LShPitch=108, LShYaw=28, LShRoll=-22, LElbow=56,
        LHipPitch=16, LHipRoll=-10, LKnee=-20, LAnklePitch=8,
        RHipPitch=-14, RHipRoll=10, RKnee=-18, RAnklePitch=14,
    )
    guil_mid = p(
        FIN_APPROACH_START,
        RootY=-0.10, RootZ=-0.18, RootPitch=-14, RootYaw=4, RootRoll=2,
        WaistPitch=-16, WaistYaw=6, WaistRoll=2, NeckPitch=-12, NeckYaw=-6,
        RShPitch=92, RShYaw=0, RShRoll=0, RElbow=8, RWristYaw=-8, RWristPitch=-56, RWristRoll=-2,
        LShPitch=18, LShYaw=-16, LShRoll=-30, LElbow=44,
        LHipPitch=38, LHipRoll=-12, LKnee=-50, LAnklePitch=18,
        RHipPitch=-8, RHipRoll=12, RKnee=-34, RAnklePitch=22,
    )
    guil_slam = p(
        FIN_APPROACH_START,
        RootY=0.22, RootZ=-0.22, RootPitch=-14, RootYaw=14, RootRoll=4,
        WaistPitch=-14, WaistYaw=14, WaistRoll=4, NeckPitch=-10, NeckYaw=-18,
        RShPitch=54, RShYaw=12, RShRoll=-6, RElbow=15, RWristYaw=-8, RWristPitch=-101, RWristRoll=-4,
        LShPitch=-26, LShYaw=-28, LShRoll=-36, LElbow=38,
        LHipPitch=38, LHipRoll=-14, LKnee=-48, LAnklePitch=18,
        RHipPitch=-10, RHipRoll=14, RKnee=-32, RAnklePitch=20,
    )
    guil_rip_coil = p(
        guil_slam,
        RootY=0.14, RootYaw=18, WaistYaw=18,
        RShPitch=66, RShYaw=28, RShRoll=-14, RElbow=26, RWristYaw=68, RWristPitch=-48, RWristRoll=-8,
    )
    guil_rip_hit = p(
        FIN_APPROACH_START,
        RootY=-0.16, RootZ=0.08, RootPitch=-8, RootYaw=-34, RootRoll=-8,
        WaistPitch=-8, WaistYaw=-32, WaistRoll=-8, NeckPitch=-18, NeckYaw=44,
        RShPitch=84, RShYaw=-58, RShRoll=42, RElbow=14, RWristYaw=80, RWristPitch=-54, RWristRoll=14,
        LShPitch=52, LShYaw=32, LShRoll=-18, LElbow=50,
        LHipPitch=20, LHipRoll=-12, LKnee=-34, LAnklePitch=16,
        RHipPitch=18, RHipRoll=14, RKnee=-38, RAnklePitch=18,
    )
    add_clip(
        "Finisher_BladeGuillotine",
        1.92,
        PRIO_ACTION4,
        "Action4",
        0.08,
        0.16,
        True,
        [(0.86, "WhipStart", "Decap"), (1.04, "GuillotineImpact", "Decap"), (1.52, "SideRipImpact", "FleshRip")],
        sample_multi_stage_clip(
            1.92,
            [
                (0.00, FIN_APPROACH_START, "coil"),
                (0.84, guil_coil, "coil"),
                (0.95, guil_mid, "whip"),
                (1.04, guil_slam, "whip"),
                (1.22, guil_slam, "hold"),
                (1.36, guil_rip_coil, "coil"),
                (1.52, guil_rip_hit, "whip"),
                (1.64, guil_rip_hit, "hold"),
                (1.92, FREEFLOW_IDLE, "settle"),
            ],
        ),
    )

    # 4. Finisher_BladePommelCleave (1.68s, R+L): 0.54s Skull Pommel Bash -> 1.16s Cross-Body Decap Cleave
    pom_coil = p(
        FIN_APPROACH_START,
        RootY=-0.04, RootZ=0.10, RootPitch=4, RootYaw=-22, RootRoll=-4,
        WaistPitch=6, WaistYaw=-20, WaistRoll=-4, NeckPitch=-24, NeckYaw=28,
        RShPitch=126, RShYaw=-28, RShRoll=26, RElbow=84, RWristYaw=0, RWristPitch=26, RWristRoll=10,
        LShPitch=58, LShYaw=22, LShRoll=-18, LElbow=58,
    )
    pom_bash = p(
        FIN_APPROACH_START,
        RootY=-0.46, RootZ=-0.26, RootPitch=-20, RootYaw=18, RootRoll=6,
        WaistPitch=-22, WaistYaw=18, WaistRoll=6, NeckPitch=-24, NeckYaw=-20,
        RShPitch=54, RShYaw=20, RShRoll=-12, RElbow=62, RWristYaw=-18, RWristPitch=36, RWristRoll=-8,
        LShPitch=-14, LShYaw=-20, LShRoll=-28, LElbow=42,
        LHipPitch=48, LHipRoll=-14, LKnee=-66, LAnklePitch=22,
        RHipPitch=-14, RHipRoll=14, RKnee=-42, RAnklePitch=24,
    )
    pom_cleave_coil = p(
        t1_coil,
        RootY=-0.28, RootZ=0.16, RootYaw=-38, WaistYaw=-34, NeckYaw=52,
        RShPitch=90, RShYaw=-62, RShRoll=52, RElbow=30, RWristYaw=-66, RWristPitch=-12, RWristRoll=12,
    )
    pom_cleave_mid = p(t1_mid, RootY=-0.36, RWristYaw=-74, RWristPitch=-48)
    pom_cleave_hit = p(t1_hit, RootY=-0.38, RootYaw=34, WaistYaw=32, RShYaw=54, RWristYaw=-78, RWristPitch=-46)
    add_clip(
        "Finisher_BladePommelCleave",
        1.68,
        PRIO_ACTION4,
        "Action4",
        0.08,
        0.16,
        True,
        [(0.54, "PommelImpact", "PommelBash"), (0.98, "WhipStart", "Decap"), (1.16, "CleaveImpact", "Decap")],
        sample_multi_stage_clip(
            1.68,
            [
                (0.00, FIN_APPROACH_START, "coil"),
                (0.38, pom_coil, "coil"),
                (0.54, pom_bash, "whip"),
                (0.64, pom_bash, "hold"),
                (0.98, pom_cleave_coil, "coil"),
                (1.07, pom_cleave_mid, "whip"),
                (1.16, pom_cleave_hit, "whip"),
                (1.32, pom_cleave_hit, "hold"),
                (1.68, FREEFLOW_IDLE, "settle"),
            ],
        ),
    )

    # 5. Finisher_UnarmedDoubleStomp (1.74s, Non-Mirrored): 0.56s Stomp 1 -> 1.22s High-Jump Crushing Heel Stomp 2
    stomp1_chamber = p(
        UNARMED_READY,
        RootY=0.04, RootZ=0.06, RootPitch=6, RootYaw=-8, RootRoll=-6,
        WaistPitch=6, WaistYaw=-8, WaistRoll=-6, NeckPitch=-28, NeckYaw=10,
        RShPitch=24, RShYaw=-26, RShRoll=28, RElbow=54,
        LShPitch=58, LShYaw=18, LShRoll=-24, LElbow=64,
        LHipPitch=12, LHipRoll=-8, LKnee=-22, LAnklePitch=10,
        RHipPitch=94, RHipYaw=6, RHipRoll=8, RKnee=-98, RAnklePitch=16,
    )
    stomp1_hit = p(
        UNARMED_READY,
        RootY=-0.28, RootZ=-0.16, RootPitch=-16, RootYaw=6, RootRoll=4,
        WaistPitch=-18, WaistYaw=6, WaistRoll=4, NeckPitch=-26, NeckYaw=-6,
        RShPitch=-18, RShYaw=-18, RShRoll=24, RElbow=42,
        LShPitch=36, LShYaw=-12, LShRoll=-26, LElbow=54,
        LHipPitch=26, LHipRoll=-10, LKnee=-40, LAnklePitch=16,
        RHipPitch=30, RHipYaw=4, RHipRoll=6, RKnee=-14, RAnklePitch=-8,
    )
    stomp2_jump = p(
        UNARMED_READY,
        RootY=0.42, RootZ=-0.04, RootPitch=10, RootYaw=-12, RootRoll=-8,
        WaistPitch=12, WaistYaw=-10, WaistRoll=-8, NeckPitch=-32, NeckYaw=14,
        RShPitch=116, RShYaw=-28, RShRoll=34, RElbow=48,
        LShPitch=118, LShYaw=28, LShRoll=-34, LElbow=48,
        LHipPitch=36, LHipRoll=-10, LKnee=-54, LAnklePitch=-18,
        RHipPitch=108, RHipYaw=8, RHipRoll=10, RKnee=-106, RAnklePitch=20,
    )
    stomp2_crush = p(
        UNARMED_READY,
        RootY=-0.34, RootZ=-0.22, RootPitch=-18, RootYaw=8, RootRoll=6,
        WaistPitch=-20, WaistYaw=8, WaistRoll=6, NeckPitch=-24, NeckYaw=-8,
        RShPitch=-26, RShYaw=-24, RShRoll=32, RElbow=36,
        LShPitch=-24, LShYaw=24, LShRoll=-32, LElbow=36,
        LHipPitch=34, LHipRoll=-12, LKnee=-48, LAnklePitch=18,
        RHipPitch=48, RHipYaw=4, RHipRoll=6, RKnee=-34, RAnklePitch=14,
    )
    add_clip(
        "Finisher_UnarmedDoubleStomp",
        1.74,
        PRIO_ACTION4,
        "Action4",
        0.08,
        0.16,
        False,
        [(0.56, "Stomp1", "StompFirst"), (1.22, "Stomp2Lethal", "StompLethal")],
        sample_multi_stage_clip(
            1.74,
            [
                (0.00, UNARMED_READY, "coil"),
                (0.40, stomp1_chamber, "coil"),
                (0.56, stomp1_hit, "whip"),
                (0.68, stomp1_hit, "hold"),
                (1.02, stomp2_jump, "coil"),
                (1.22, stomp2_crush, "whip"),
                (1.38, stomp2_crush, "hold"),
                (1.74, UNARMED_READY, "settle"),
            ],
        ),
    )

    # 6. Finisher_UnarmedPuntKick (1.52s, Non-Mirrored): 0.78s Full-Swing Field-Goal Punt Kick
    punt_windup = p(
        UNARMED_READY,
        RootY=-0.16, RootZ=0.14, RootPitch=-8, RootYaw=-34, RootRoll=-10,
        WaistPitch=-6, WaistYaw=-30, WaistRoll=-8, NeckPitch=-26, NeckYaw=36,
        RShPitch=-34, RShYaw=-28, RShRoll=32, RElbow=38,
        LShPitch=86, LShYaw=28, LShRoll=-24, LElbow=34,
        LHipPitch=36, LHipYaw=-10, LHipRoll=-12, LKnee=-44, LAnklePitch=18,
        RHipPitch=-58, RHipYaw=14, RHipRoll=14, RKnee=-92, RAnklePitch=-24,
    )
    punt_impact = p(
        UNARMED_READY,
        RootY=-0.04, RootZ=-0.22, RootPitch=16, RootYaw=28, RootRoll=-12,
        WaistPitch=18, WaistYaw=26, WaistRoll=-10, NeckPitch=-28, NeckYaw=-26,
        RShPitch=64, RShYaw=24, RShRoll=20, RElbow=48,
        LShPitch=-38, LShYaw=-28, LShRoll=-36, LElbow=36,
        LHipPitch=-8, LHipYaw=-8, LHipRoll=-10, LKnee=-18, LAnklePitch=12,
        RHipPitch=86, RHipYaw=-6, RHipRoll=8, RKnee=-8, RAnklePitch=26,
    )
    add_clip(
        "Finisher_UnarmedPuntKick",
        1.52,
        PRIO_ACTION4,
        "Action4",
        0.08,
        0.16,
        False,
        [(0.62, "WhipStart", "PuntKick"), (0.78, "PuntImpact", "PuntKick")],
        sample_multi_stage_clip(
            1.52,
            [
                (0.00, UNARMED_READY, "coil"),
                (0.58, punt_windup, "coil"),
                (0.78, punt_impact, "whip"),
                (0.94, punt_impact, "hold"),
                (1.52, UNARMED_READY, "settle"),
            ],
        ),
    )

    # 7. Finisher_GunExec (1.10s, R+L): 0.56s Cold Point-Blank Headshot Execution + Sharp Recoil Snap
    gun_exec_start = p(
        UNARMED_READY,
        RootY=-0.06, RootZ=0.0, RootPitch=-4, RootYaw=-18, RootRoll=0,
        WaistPitch=-4, WaistYaw=-16, WaistRoll=0, NeckPitch=-24, NeckYaw=20,
        RShPitch=54, RShYaw=16, RShRoll=8, RElbow=34, RWristYaw=0, RWristPitch=-8, RWristRoll=0,
        LShPitch=44, LShYaw=26, LShRoll=-16, LElbow=78,
    )
    gun_exec_aim = p(
        gun_exec_start,
        RootY=-0.10, RootZ=-0.10, RootPitch=-6, RootYaw=-22,
        WaistPitch=-8, WaistYaw=-20, NeckPitch=-28, NeckYaw=26,
        RShPitch=58, RShYaw=20, RShRoll=6, RElbow=12, RWristPitch=-14,
        LShPitch=48, LShYaw=32, LShRoll=-18, LElbow=86,
        LHipPitch=20, LHipRoll=-10, LKnee=-26, LAnklePitch=10,
        RHipPitch=-10, RHipRoll=10, RKnee=-18, RAnklePitch=12,
    )
    gun_exec_kick = p(
        gun_exec_aim,
        RootY=-0.08, RootZ=0.04, RootPitch=4,
        WaistPitch=8, WaistYaw=-14, NeckPitch=-22, NeckYaw=20,
        RShPitch=86, RShYaw=16, RShRoll=10, RElbow=42, RWristPitch=-28,
    )
    add_clip(
        "Finisher_GunExec",
        1.10,
        PRIO_ACTION4,
        "Action4",
        0.06,
        0.14,
        True,
        [(0.56, "GunShotImpact", "GunExec")],
        sample_multi_stage_clip(
            1.10,
            [
                (0.00, gun_exec_start, "coil"),
                (0.48, gun_exec_aim, "coil"),
                (0.56, gun_exec_aim, "hold"),
                (0.66, gun_exec_kick, "whip"),
                (0.76, gun_exec_kick, "hold"),
                (1.10, gun_exec_start, "settle"),
            ],
        ),
    )

    return specs


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = FPS

    rig_obj, _, _, _ = pilot.build_r15_rig()
    specs = build_batch2_specs()

    actions_by_name = {}
    exported_entries = []

    for spec in specs:
        key = spec["key"]
        variants = [(f"{key}_R", False, "R"), (f"{key}_L", True, "L")] if spec["mirror_lr"] else [(key, False, "U")]
        for clip_name, mirrored, hand_tag in variants:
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

    specs_json = os.path.join(SCRIPT_DIR, "batch2_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)
    print(f"BATCH2_EXPORTED | unique={len(specs)} tracks={len(exported_entries)}")

    # Sheet 1: 4 Stage-2 Evasive Rolls (3 phases each: Launch, Mid-Tuck Apex, Land)
    p4.render_grid_sheet(
        rig_obj,
        [
            (actions_by_name["DodgeRoll_Forward"], 0.08),
            (actions_by_name["DodgeRoll_Forward"], 0.21),
            (actions_by_name["DodgeRoll_Forward"], 0.36),
            (actions_by_name["DodgeRoll_Back"], 0.08),
            (actions_by_name["DodgeRoll_Back"], 0.21),
            (actions_by_name["DodgeRoll_Back"], 0.36),
            (actions_by_name["DodgeRoll_Left"], 0.08),
            (actions_by_name["DodgeRoll_Left"], 0.21),
            (actions_by_name["DodgeRoll_Left"], 0.36),
            (actions_by_name["DodgeRoll_Right"], 0.08),
            (actions_by_name["DodgeRoll_Right"], 0.21),
            (actions_by_name["DodgeRoll_Right"], 0.36),
        ],
        cols=3,
        rows=4,
        out_path=os.path.join(SCRIPT_DIR, "preview_batch2_rolls_tps.png"),
        cam_loc=(5.2, -5.8, 4.8),
        cam_target=(0.0, 0.25, 2.0),
    )

    # Sheet 2: 7 Finishers Key Impact Milestones (3/4 Front Combat Showcase)
    p4.render_grid_sheet(
        rig_obj,
        [
            (actions_by_name["Finisher_BladeImpale_R"], 0.70),
            (actions_by_name["Finisher_BladeImpale_R"], 1.34),
            (actions_by_name["Finisher_BladeTripleSlash_R"], 0.48),
            (actions_by_name["Finisher_BladeTripleSlash_R"], 0.96),
            (actions_by_name["Finisher_BladeTripleSlash_R"], 1.54),
            (actions_by_name["Finisher_BladeGuillotine_R"], 0.84),
            (actions_by_name["Finisher_BladeGuillotine_R"], 1.04),
            (actions_by_name["Finisher_BladeGuillotine_R"], 1.52),
            (actions_by_name["Finisher_BladePommelCleave_R"], 0.54),
            (actions_by_name["Finisher_BladePommelCleave_R"], 1.16),
            (actions_by_name["Finisher_UnarmedDoubleStomp"], 1.22),
            (actions_by_name["Finisher_UnarmedPuntKick"], 0.78),
        ],
        cols=4,
        rows=3,
        out_path=os.path.join(SCRIPT_DIR, "preview_batch2_finishers_front.png"),
        cam_loc=(5.4, 6.2, 3.8),
        cam_target=(0.0, 0.45, 2.15),
    )

    blend_path = os.path.join(SCRIPT_DIR, "R15Batch2FinishersRolls.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("BATCH2_BUILD_DONE:", blend_path)


if __name__ == "__main__":
    main()
