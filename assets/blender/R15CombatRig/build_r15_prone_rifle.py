"""
Blender 5.2 Headless Generator for Soldier-Prone Long-Gun Animations:
- Prone_Rifle_IdleAim (1.60s, Looped, Movement): Elbows braced on ground, chest propped +32 deg,
  two-handed 6-DOF IK rifle aim straight ahead, legs dragging flat on the ground.
- Prone_Rifle_Crawl (1.00s, Looped, Movement): Low tactical belly crawl cradling rifle in both hands
  with alternating elbow/knee ground-drag motion.
"""

import json
import math
import os
import shutil
import sys
import bpy
from mathutils import Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_pilot_anims as pilot
import build_r15_pilot4_whip as p4
import build_r15_batch3a_firearms as b3a


def eval_prone_rifle_state(st: dict, hike_r: float = 0.0, hike_l: float = 0.0) -> dict[str, tuple[Vector, Quaternion]]:
    out = b3a.eval_state_to_bones(st)

    def put_deg(name: str, rx: float, ry: float, rz: float):
        out[name] = (Vector((0.0, 0.0, 0.0)), b3a.rbx_angles(rx, ry, rz).to_quaternion().normalized())

    put_deg("RightUpperLeg", 4.0, 0.0, 5.0 + 20.0 * hike_r)
    put_deg("RightLowerLeg", -2.0, 0.0, -12.0 * hike_r)
    put_deg("RightFoot", 15.0, 0.0, 0.0)

    put_deg("LeftUpperLeg", 4.0, 0.0, -5.0 - 20.0 * hike_l)
    put_deg("LeftLowerLeg", -2.0, 0.0, 12.0 * hike_l)
    put_deg("LeftFoot", 15.0, 0.0, 0.0)
    return out


def sample_prone_rifle_idle(base: dict, duration: float = 1.60) -> list[tuple[int, dict[str, tuple[Vector, Quaternion]]]]:
    total_frames = int(round(duration * b3a.FPS)) + 1
    out = []
    for f in range(total_frames):
        t = (f / max(1, total_frames - 1)) * 2.0 * math.pi
        b = math.sin(t)
        st = b3a.st_override(
            base,
            WaistPitch=base["WaistPitch"] + 1.2 * b,
            NeckPitch=base["NeckPitch"] - 1.0 * b,
            HandlePitch=base["HandlePitch"] - 0.8 * b,
        )
        out.append((f, eval_prone_rifle_state(st, 0.0, 0.0)))
    return out


def sample_prone_rifle_crawl(base: dict, duration: float = 1.00) -> list[tuple[int, dict[str, tuple[Vector, Quaternion]]]]:
    total_frames = int(round(duration * b3a.FPS)) + 1
    out = []
    for f in range(total_frames):
        u = f / max(1, total_frames - 1)
        phi = 2.0 * math.pi * u
        s = math.sin(phi)
        c = math.cos(phi)
        hike_r = 0.5 * (1.0 + s)
        hike_l = 0.5 * (1.0 - s)

        st = b3a.st_override(
            base,
            RootX=0.06 * s,
            RootY=-2.20 + 0.02 * abs(c),
            RootZ=0.03 * math.sin(2.0 * phi),
            RootYaw=-5.0 * s,
            RootRoll=6.5 * s,
            WaistPitch=base["WaistPitch"] - 4.0 + 1.8 * abs(c),
            WaistYaw=base["WaistYaw"] + 4.5 * s,
            WaistRoll=-7.5 * s,
            NeckPitch=base["NeckPitch"] + 3.0,
            NeckYaw=base["NeckYaw"] - 3.5 * s,
            PocketPos=(0.24 + 0.05 * c, 0.34, -0.54 + 0.06 * s),
            FwdDist=0.58 + 0.04 * abs(c),
            HandlePitch=base["HandlePitch"] + 4.0 - 3.0 * abs(c),
            HandleYaw=base["HandleYaw"] + 6.0 * s,
            HandleRoll=8.0 * s,
        )
        out.append((f, eval_prone_rifle_state(st, hike_r, hike_l)))
    return out


def build_prone_rifle_specs() -> list[dict]:
    # LowerTorso rx=-82, UpperTorso rx=+24 => torso pitch = -58 deg; HandlePitch=+56 deg keeps rifle horizontal!
    PRONE_RIFLE_BASE = {
        "weapon_id": "BlockShotgun",
        "RootX": 0.0, "RootY": -2.18, "RootZ": 0.0,
        "RootPitch": -82.0, "RootYaw": 0.0, "RootRoll": 0.0,
        "WaistPitch": 24.0, "WaistYaw": -12.0, "WaistRoll": 0.0,
        "NeckPitch": 52.0, "NeckYaw": 12.0, "NeckRoll": 0.0,
        "PocketPos": (0.28, 0.36, -0.58),
        "FwdDist": 0.62,
        "HandlePitch": 56.0, "HandleYaw": 14.0, "HandleRoll": -2.0,
        "RightPole": (0.72, -0.45, -0.88),
        "LeftGunPos": (-0.02, -0.16, -1.46),
        "LeftGunRot": (0.0, -8.0, 68.0),
        "LeftTorsoBlend": 0.0,
        "LeftPole": (-0.68, -0.45, -0.88),
    }

    specs = []
    for key, dur, eval_fn in [
        ("Prone_Rifle_IdleAim", 1.60, sample_prone_rifle_idle),
        ("Prone_Rifle_Crawl", 1.00, sample_prone_rifle_crawl),
    ]:
        specs.append(
            {
                "key": key,
                "weapon_id": "BlockShotgun",
                "duration": dur,
                "looped": True,
                "priority_token": 1,
                "priority_name": "Movement",
                "upper_only": False,
                "fade_in": 0.18,
                "fade_out": 0.18,
                "has_recovery_tail": False,
                "mirror_lr": False,
                "markers": [],
                "baked_bones": eval_fn(PRONE_RIFLE_BASE, dur),
            }
        )
    return specs


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = b3a.FPS

    rig_obj, gun_objs = b3a.build_real_r15_rig()
    specs = build_prone_rifle_specs()

    actions_by_name = {}
    exported_entries = []

    for spec in specs:
        clip_name = spec["key"]
        act = b3a.build_baked_bone_action(rig_obj, clip_name, spec["baked_bones"])
        actions_by_name[clip_name] = act

        rbxmx_path = os.path.join(b3a.EXPORT_RBXMX_DIR, f"{clip_name}.rbxmx")
        fbx_path = os.path.join(b3a.EXPORT_FBX_DIR, f"{clip_name}.fbx")
        p4.export_rbxmx_dense(rig_obj, act, spec, clip_name, rbxmx_path)
        pilot.export_fbx_clip(rig_obj, act, spec["duration"], fbx_path)

        exported_entries.append(
            {
                "key": clip_name,
                "clipName": clip_name,
                "hand": "N",
                "rbxmx": os.path.relpath(rbxmx_path, SCRIPT_DIR).replace("\\", "/"),
                "duration": spec["duration"],
                "looped": True,
                "priority": "Movement",
                "fadeIn": spec["fade_in"],
                "fadeOut": spec["fade_out"],
                "hasRecoveryTail": False,
                "drivesLowerBody": True,
                "mirrorLR": False,
            }
        )

    specs_json = os.path.join(SCRIPT_DIR, "prone_rifle_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)

    b3a.render_firearm_sheet(
        rig_obj,
        gun_objs,
        [
            (actions_by_name["Prone_Rifle_IdleAim"], 0.00, "BlockShotgun"),
            (actions_by_name["Prone_Rifle_IdleAim"], 0.80, "BlockShotgun"),
            (actions_by_name["Prone_Rifle_Crawl"], 0.25, "BlockShotgun"),
            (actions_by_name["Prone_Rifle_Crawl"], 0.75, "BlockShotgun"),
        ],
        cols=2,
        rows=2,
        out_path=os.path.join(SCRIPT_DIR, "preview_prone_rifle.png"),
        cam_loc=(-4.8, 4.6, 2.2),
        cam_target=(0.0, 0.85, 0.9),
    )

    shutil.rmtree(b3a.FRAMES_TMP_DIR, ignore_errors=True)
    print("PRONE_RIFLE_BUILD_DONE")


if __name__ == "__main__":
    main()
