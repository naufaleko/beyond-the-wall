"""
Blender 5.2 Headless Generator for 6 R15 Stance Transitions (Stand / Crouch / Prone):
- Stance_StandToCrouch (0.28s, Action)
- Stance_CrouchToStand (0.28s, Action)
- Stance_StandToProne  (0.44s, Action)
- Stance_ProneToStand  (0.48s, Action)
- Stance_CrouchToProne (0.36s, Action)
- Stance_ProneToCrouch (0.38s, Action)
"""

import json
import math
import os
import sys
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_crouch_prone as cp

STAND_POSES = {
    "LowerTorso":    (( -2.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "UpperTorso":    (( -3.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "Head":          ((  4.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightUpperLeg": ((  4.0,  0.0,   2.0), (0.0,  0.00, 0.0)),
    "RightLowerLeg": (( -6.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightFoot":     ((  2.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftUpperLeg":  ((  4.0,  0.0,  -2.0), (0.0,  0.00, 0.0)),
    "LeftLowerLeg":  (( -6.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftFoot":      ((  2.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightUpperArm": ((  6.0,  0.0,   8.0), (0.0,  0.00, 0.0)),
    "RightLowerArm": (( 14.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightHand":     ((  0.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftUpperArm":  ((  6.0,  0.0,  -8.0), (0.0,  0.00, 0.0)),
    "LeftLowerArm":  (( 14.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftHand":      ((  0.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
}

KNEEL_BRACE_POSES = {
    "LowerTorso":    ((-42.0,  0.0,   0.0), (0.0, -1.62, 0.0)),
    "UpperTorso":    ((-10.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "Head":          (( 38.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightUpperLeg": (( 38.0, -4.0,   5.0), (0.0,  0.00, 0.0)),
    "RightLowerLeg": ((-76.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightFoot":     (( 10.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftUpperLeg":  (( 38.0,  4.0,  -5.0), (0.0,  0.00, 0.0)),
    "LeftLowerLeg":  ((-76.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftFoot":      (( 10.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightUpperArm": (( 62.0,  8.0,  10.0), (0.0,  0.00, 0.0)),
    "RightLowerArm": (( 18.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightHand":     ((-24.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftUpperArm":  (( 62.0, -8.0, -10.0), (0.0,  0.00, 0.0)),
    "LeftLowerArm":  (( 18.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftHand":      ((-24.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
}


def smoothstep(u: float) -> float:
    x = max(0.0, min(1.0, u))
    return x * x * (3.0 - 2.0 * x)


def lerp_pose_maps(a: dict, b: dict, u: float) -> dict:
    s = smoothstep(u)
    out = {}
    for bone in cp.ANIMATED_BONES:
        ar, al = a.get(bone, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
        br, bl = b.get(bone, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
        rot = (
            ar[0] + (br[0] - ar[0]) * s,
            ar[1] + (br[1] - ar[1]) * s,
            ar[2] + (br[2] - ar[2]) * s,
        )
        loc = (
            al[0] + (bl[0] - al[0]) * s,
            al[1] + (bl[1] - al[1]) * s,
            al[2] + (bl[2] - al[2]) * s,
        )
        out[bone] = (rot, loc)
    return out


def eval_stages(stages: list[tuple[float, dict]], t: float) -> dict:
    u = max(0.0, min(1.0, t))
    for i in range(len(stages) - 1):
        t0, p0 = stages[i]
        t1, p1 = stages[i + 1]
        if u <= t1 or i == len(stages) - 2:
            span = max(1e-4, t1 - t0)
            return lerp_pose_maps(p0, p1, (u - t0) / span)
    return stages[-1][1]


TRANSITION_SPECS = [
    ("Stance_StandToCrouch", 0.28, [(0.0, STAND_POSES), (1.0, cp.CROUCH_IDLE_POSES)]),
    ("Stance_CrouchToStand", 0.28, [(0.0, cp.CROUCH_IDLE_POSES), (1.0, STAND_POSES)]),
    ("Stance_StandToProne",  0.44, [(0.0, STAND_POSES), (0.34, cp.CROUCH_IDLE_POSES), (0.64, KNEEL_BRACE_POSES), (1.0, cp.PRONE_IDLE_POSES)]),
    ("Stance_ProneToStand",  0.48, [(0.0, cp.PRONE_IDLE_POSES), (0.38, KNEEL_BRACE_POSES), (0.68, cp.CROUCH_IDLE_POSES), (1.0, STAND_POSES)]),
    ("Stance_CrouchToProne", 0.36, [(0.0, cp.CROUCH_IDLE_POSES), (0.45, KNEEL_BRACE_POSES), (1.0, cp.PRONE_IDLE_POSES)]),
    ("Stance_ProneToCrouch", 0.38, [(0.0, cp.PRONE_IDLE_POSES), (0.55, KNEEL_BRACE_POSES), (1.0, cp.CROUCH_IDLE_POSES)]),
]


def main():
    arm_obj = cp.ensure_r15_combat_rig()
    out_dir = os.path.join(SCRIPT_DIR, "rbxmx")
    preview_dir = os.path.join(SCRIPT_DIR, "preview")
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(preview_dir, exist_ok=True)

    exported_entries = []
    preview_tiles = []

    for clip_name, duration, stages in TRANSITION_SPECS:
        action, total_frames, kf_data = cp.bake_clip_action(
            arm_obj,
            clip_name,
            duration,
            lambda t, st=stages: eval_stages(st, t),
            step=2,
        )
        rbxmx_path = os.path.join(out_dir, f"{clip_name}.rbxmx")
        cp.export_keyframe_sequence_rbxmx(rbxmx_path, clip_name, False, "Action", kf_data)

        exported_entries.append(
            {
                "key": clip_name,
                "clipName": clip_name,
                "hand": "N",
                "rbxmx": os.path.relpath(rbxmx_path, SCRIPT_DIR).replace("\\", "/"),
                "duration": duration,
                "looped": False,
                "priority": "Action",
                "fadeIn": 0.06,
                "fadeOut": 0.10,
                "hasRecoveryTail": False,
                "drivesLowerBody": True,
                "mirrorLR": False,
            }
        )
        mid_frame = max(1, 1 + total_frames // 2)
        preview_tiles.append((clip_name, action, mid_frame, f"{clip_name} mid"))
        print(f"  [OK] {clip_name:22s} | {duration:.2f}s ({total_frames:2d}f)")

    specs_json = os.path.join(SCRIPT_DIR, "stance_transitions_specs.json")
    with open(specs_json, "w", encoding="utf-8") as fh:
        json.dump(exported_entries, fh, indent=2)

    # Render 3x2 midpoint contact sheet
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 420
    scene.render.resolution_y = 420
    scene.render.image_settings.file_format = "PNG"

    cam_obj = bpy.data.objects.get("PreviewCam")
    if cam_obj is None:
        cam_data = bpy.data.cameras.new("PreviewCam")
        cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
        scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    cam_obj.location = (-5.5, 5.2, 3.8)
    direction = cp.Vector((0.0, 0.0, 1.3)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    imgs = []
    for cname, action, frame, _ in preview_tiles:
        cp.bind_action_safe(arm_obj, action)
        scene.frame_set(frame)
        bpy.context.view_layer.update()
        p = os.path.join(preview_dir, f"{cname}_mid.png")
        scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        imgs.append(p)

    # Stitch 3x2 sheet
    loaded = [bpy.data.images.load(p) for p in imgs]
    tw, th = loaded[0].size[0], loaded[0].size[1]
    sheet_w, sheet_h = tw * 3, th * 2
    import numpy as np
    canvas = np.zeros((sheet_h, sheet_w, 4), dtype=np.float32)
    for idx, img in enumerate(loaded):
        col = idx % 3
        row = 1 - (idx // 3)
        arr = np.array(img.pixels[:], dtype=np.float32).reshape((th, tw, 4))
        canvas[row * th : (row + 1) * th, col * tw : (col + 1) * tw, :] = arr
        bpy.data.images.remove(img)
    out_sheet = bpy.data.images.new("StanceSheet", width=sheet_w, height=sheet_h, alpha=True)
    out_sheet.pixels.foreach_set(canvas.ravel())
    out_path = os.path.join(preview_dir, "STANCE_TRANSITIONS_SHEET.png")
    out_sheet.filepath_raw = out_path
    out_sheet.file_format = "PNG"
    out_sheet.save()
    print(f"STANCE_TRANSITIONS_DONE | sheet={out_path}")


if __name__ == "__main__":
    main()
