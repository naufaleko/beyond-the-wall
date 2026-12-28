"""
Blender 5.2 Headless Generator for Beyond the Wall P1 Firearm Animations:
- Rifle_IdleAim, Rifle_FireRecoil, Rifle_Reload (FrontierRifle .308 family)
- Sniper_IdleAim, Sniper_FireBolt, Sniper_Reload (HeavySniper .50 BMG bolt-action family)
"""

import json
import os
import shutil
import sys
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_pilot_anims as pilot
import build_r15_pilot4_whip as p4
import build_r15_batch3a_firearms as b3a


def build_p1_rifle_sniper_specs() -> list[dict]:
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

    RIFLE_BASE = b3a.st_override(
        b3a.SHOTGUN_BASE,
        weapon_id="BlockShotgun",
        PocketPos=(0.46, 0.38, -0.06),
        FwdDist=0.78,
        LeftGunPos=(-0.02, -0.18, -1.44),
        LeftGunRot=(0.0, -8.0, 68.0),
    )

    # 1. Rifle_IdleAim (1.60s, Looped, Action)
    add_clip(
        "Rifle_IdleAim", "BlockShotgun", 1.60, True, b3a.PRIO_ACTION, "Action",
        0.14, 0.14, [], b3a.sample_idle_loop(RIFLE_BASE, 1.60, breath_amp=1.2),
    )

    # 2. Rifle_FireRecoil (0.28s, Action3)
    rf_aim = b3a.st_override(RIFLE_BASE, HandlePitch=0.0, HandleRoll=0.0)
    rf_kick = b3a.st_override(
        rf_aim,
        RootZ=0.03, WaistPitch=-1.5, NeckPitch=1.0,
        PocketPos=(0.46, 0.37, -0.04), FwdDist=0.72,
        HandlePitch=12.5, HandleRoll=-4.0,
    )
    add_clip(
        "Rifle_FireRecoil", "BlockShotgun", 0.28, False, b3a.PRIO_ACTION3, "Action3",
        0.02, 0.08, [(0.04, "ShotKick", "Rifle")],
        b3a.sample_state_stages(
            0.28,
            [
                (0.00, rf_aim, "snap_out"),
                (0.04, rf_kick, "snap_out"),
                (0.28, rf_aim, "settle"),
            ],
        ),
    )

    # 3. Rifle_Reload (2.15s, Action2)
    rf_tilt = b3a.st_override(
        RIFLE_BASE,
        WaistYaw=-14.0, NeckPitch=-10.0, NeckYaw=18.0,
        PocketPos=(0.45, 0.34, -0.10), FwdDist=0.74,
        HandlePitch=12.0, HandleYaw=28.0, HandleRoll=22.0,
        LeftGunPos=(-0.02, 0.14, -0.68), LeftGunRot=(0.0, -10.0, 74.0),
    )
    rf_pouch = b3a.st_override(rf_tilt, LeftTorsoBlend=1.0)
    rf_mag_in = b3a.st_override(
        rf_tilt,
        WaistPitch=1.0, HandlePitch=15.0,
        LeftGunPos=(-0.02, 0.18, -0.66), LeftTorsoBlend=0.0,
    )
    rf_charge = b3a.st_override(
        RIFLE_BASE,
        WaistYaw=-16.0, NeckPitch=-8.0, NeckYaw=20.0,
        HandlePitch=10.0, HandleRoll=18.0,
        LeftGunPos=(-0.14, -0.02, -0.46), LeftTorsoBlend=0.0,
    )
    add_clip(
        "Rifle_Reload", "BlockShotgun", 2.15, False, b3a.PRIO_ACTION2, "Action2",
        0.08, 0.14,
        [
            (0.30, "MagOut", "Rifle"),
            (0.72, "Pouch", "Rifle"),
            (1.24, "MagIn", "Rifle"),
            (1.72, "BoltSlap", "Rifle"),
        ],
        b3a.sample_state_stages(
            2.15,
            [
                (0.00, RIFLE_BASE, "snap_out"),
                (0.30, rf_tilt, "smooth"),
                (0.72, rf_pouch, "smooth"),
                (1.24, rf_mag_in, "snap_out"),
                (1.72, rf_charge, "snap_out"),
                (2.15, RIFLE_BASE, "settle"),
            ],
        ),
    )

    # 4. Sniper_IdleAim (1.60s, Looped, Action)
    SNIPER_BASE = b3a.st_override(
        b3a.SHOTGUN_BASE,
        weapon_id="BlockShotgun",
        NeckPitch=-3.0,
        PocketPos=(0.48, 0.39, -0.05),
        FwdDist=0.82,
        LeftGunPos=(-0.02, -0.17, -1.52),
        LeftGunRot=(0.0, -8.0, 72.0),
    )
    add_clip(
        "Sniper_IdleAim", "BlockShotgun", 1.60, True, b3a.PRIO_ACTION, "Action",
        0.16, 0.16, [], b3a.sample_idle_loop(SNIPER_BASE, 1.60, breath_amp=0.9),
    )

    # 5. Sniper_FireBolt (1.20s, Action3: Heavy .50 recoil + right-hand bolt cycle)
    sn_aim = b3a.st_override(SNIPER_BASE, HandlePitch=0.0, HandleRoll=0.0)
    sn_kick = b3a.st_override(
        sn_aim,
        RootZ=0.045, WaistPitch=-3.0, NeckPitch=2.0,
        PocketPos=(0.48, 0.36, -0.02), FwdDist=0.72,
        HandlePitch=22.0, HandleRoll=-6.0,
    )
    sn_bolt_ready = b3a.st_override(
        sn_aim,
        WaistYaw=-16.0, NeckPitch=-8.0, NeckYaw=24.0,
        PocketPos=(0.46, 0.34, -0.08), FwdDist=0.74,
        HandlePitch=8.0, HandleRoll=16.0,
    )
    sn_bolt_back = b3a.st_override(
        sn_bolt_ready,
        PocketPos=(0.48, 0.36, 0.04), FwdDist=0.66,
        HandlePitch=12.0, HandleYaw=22.0, HandleRoll=24.0,
    )
    sn_bolt_fwd = b3a.st_override(
        sn_bolt_ready,
        PocketPos=(0.46, 0.35, -0.10), FwdDist=0.78,
        HandlePitch=6.0, HandleRoll=10.0,
    )
    add_clip(
        "Sniper_FireBolt", "BlockShotgun", 1.20, False, b3a.PRIO_ACTION3, "Action3",
        0.02, 0.12,
        [(0.05, "ShotKick", "Sniper"), (0.58, "BoltBack", "Sniper"), (0.86, "BoltFwd", "Sniper")],
        b3a.sample_state_stages(
            1.20,
            [
                (0.00, sn_aim, "snap_out"),
                (0.05, sn_kick, "snap_out"),
                (0.32, sn_bolt_ready, "settle"),
                (0.58, sn_bolt_back, "snap_out"),
                (0.68, sn_bolt_back, "hold"),
                (0.86, sn_bolt_fwd, "snap_out"),
                (1.20, sn_aim, "settle"),
            ],
        ),
    )

    # 6. Sniper_Reload (2.60s, Action2)
    sn_cradle = b3a.st_override(
        SNIPER_BASE,
        WaistYaw=-20.0, NeckPitch=-14.0, NeckYaw=26.0,
        PocketPos=(0.46, 0.33, -0.10), FwdDist=0.74,
        HandlePitch=10.0, HandleYaw=34.0, HandleRoll=28.0,
        LeftGunPos=(-0.03, 0.14, -0.74), LeftGunRot=(0.0, -10.0, 78.0),
    )
    sn_pouch = b3a.st_override(sn_cradle, LeftTorsoBlend=1.0)
    sn_mag_in = b3a.st_override(
        sn_cradle,
        WaistPitch=1.5, HandlePitch=14.0,
        LeftGunPos=(-0.02, 0.18, -0.72), LeftTorsoBlend=0.0,
    )
    add_clip(
        "Sniper_Reload", "BlockShotgun", 2.60, False, b3a.PRIO_ACTION2, "Action2",
        0.08, 0.14,
        [
            (0.38, "MagOut", "Sniper"),
            (0.92, "Pouch", "Sniper"),
            (1.56, "MagIn", "Sniper"),
            (2.10, "BoltFwd", "Sniper"),
        ],
        b3a.sample_state_stages(
            2.60,
            [
                (0.00, SNIPER_BASE, "snap_out"),
                (0.38, sn_cradle, "smooth"),
                (0.92, sn_pouch, "smooth"),
                (1.56, sn_mag_in, "snap_out"),
                (2.10, sn_bolt_fwd, "snap_out"),
                (2.60, SNIPER_BASE, "settle"),
            ],
        ),
    )

    return specs


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.fps = b3a.FPS

    rig_obj, gun_objs = b3a.build_real_r15_rig()
    specs = build_p1_rifle_sniper_specs()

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
                "looped": spec["looped"],
                "priority": spec["priority_name"],
                "fadeIn": spec["fade_in"],
                "fadeOut": spec["fade_out"],
                "hasRecoveryTail": spec["has_recovery_tail"],
                "drivesLowerBody": False,
                "mirrorLR": False,
            }
        )

    specs_json = os.path.join(SCRIPT_DIR, "p1_rifle_sniper_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)
    print(f"P1_RIFLE_SNIPER_EXPORTED | unique={len(specs)} tracks={len(exported_entries)}")

    b3a.render_firearm_sheet(
        rig_obj,
        gun_objs,
        [
            (actions_by_name["Rifle_IdleAim"], 0.00, "BlockShotgun"),
            (actions_by_name["Rifle_FireRecoil"], 0.04, "BlockShotgun"),
            (actions_by_name["Rifle_Reload"], 0.72, "BlockShotgun"),
            (actions_by_name["Rifle_Reload"], 1.24, "BlockShotgun"),
            (actions_by_name["Sniper_IdleAim"], 0.00, "BlockShotgun"),
            (actions_by_name["Sniper_FireBolt"], 0.05, "BlockShotgun"),
            (actions_by_name["Sniper_FireBolt"], 0.58, "BlockShotgun"),
            (actions_by_name["Sniper_Reload"], 1.56, "BlockShotgun"),
        ],
        cols=4,
        rows=2,
        out_path=os.path.join(SCRIPT_DIR, "preview_p1_rifle_sniper.png"),
        cam_loc=(-4.2, 5.6, 4.2),
        cam_target=(0.0, 0.85, 3.35),
    )

    shutil.rmtree(b3a.FRAMES_TMP_DIR, ignore_errors=True)
    print("P1_RIFLE_SNIPER_BUILD_DONE")


if __name__ == "__main__":
    main()
