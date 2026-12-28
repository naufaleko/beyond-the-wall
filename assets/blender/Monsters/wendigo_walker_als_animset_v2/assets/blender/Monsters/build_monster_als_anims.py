"""
Blender 5.2 Species-Specific Monster ALS Keyframe Rig & Clip Generator (7 Species x 8 Clips = 56 Clips).
Outputs:
  - assets/blender/Monsters/rbxmx/<SpeciesId>_<Action>.rbxmx
  - assets/blender/Monsters/preview/MONSTER_<SPECIES>_SHEET.png

Run via:
  "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b -P assets/blender/Monsters/build_monster_als_anims.py
"""

import math
import os
import xml.etree.ElementTree as ET

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 60

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")
PREVIEW_DIR = os.path.join(SCRIPT_DIR, "preview")
os.makedirs(RBXMX_DIR, exist_ok=True)
os.makedirs(PREVIEW_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# 1. Rig Bone Definitions (+Z roll=0 in Blender -> 1:1 with Roblox Pose.CFrame)
# ---------------------------------------------------------------------------
QUAD_BONES = [
    ("HumanoidRootPart", None, (0.0, 0.0, 2.55)),
    ("LowerTorso", "HumanoidRootPart", (0.0, 0.0, 2.55)),
    ("UpperTorso", "LowerTorso", (0.0, 0.0, 2.75)),
    ("Head", "UpperTorso", (0.0, -2.10, 3.05)),
    ("Tail", "LowerTorso", (0.0, 1.55, 2.65)),
    ("FL_UpperLeg", "UpperTorso", (-1.15, -1.25, 2.50)),
    ("FL_LowerLeg", "FL_UpperLeg", (-1.15, -1.05, 1.45)),
    ("FL_Foot", "FL_LowerLeg", (-1.15, -1.20, 0.30)),
    ("FR_UpperLeg", "UpperTorso", (1.15, -1.25, 2.50)),
    ("FR_LowerLeg", "FR_UpperLeg", (1.15, -1.05, 1.45)),
    ("FR_Foot", "FR_LowerLeg", (1.15, -1.20, 0.30)),
    ("RL_UpperLeg", "LowerTorso", (-1.10, 1.15, 2.45)),
    ("RL_LowerLeg", "RL_UpperLeg", (-1.10, 1.45, 1.40)),
    ("RL_Foot", "RL_LowerLeg", (-1.10, 1.25, 0.30)),
    ("RR_UpperLeg", "LowerTorso", (1.10, 1.15, 2.45)),
    ("RR_LowerLeg", "RR_UpperLeg", (1.10, 1.45, 1.40)),
    ("RR_Foot", "RR_LowerLeg", (1.10, 1.25, 0.30)),
]

BIPED_BONES = [
    ("HumanoidRootPart", None, (0.0, 0.0, 3.30)),
    ("LowerTorso", "HumanoidRootPart", (0.0, 0.0, 3.30)),
    ("UpperTorso", "LowerTorso", (0.0, -0.25, 4.45)),
    ("Head", "UpperTorso", (0.0, -0.55, 5.75)),
    ("Tail", "LowerTorso", (0.0, 0.85, 3.20)),
    ("FL_UpperLeg", "UpperTorso", (-1.35, -0.30, 5.10)),
    ("FL_LowerLeg", "FL_UpperLeg", (-1.45, -0.50, 3.35)),
    ("FL_Foot", "FL_LowerLeg", (-1.45, -0.75, 1.85)),
    ("FR_UpperLeg", "UpperTorso", (1.35, -0.30, 5.10)),
    ("FR_LowerLeg", "FR_UpperLeg", (1.45, -0.50, 3.35)),
    ("FR_Foot", "FR_LowerLeg", (1.45, -0.75, 1.85)),
    ("RL_UpperLeg", "LowerTorso", (-0.85, 0.15, 3.10)),
    ("RL_LowerLeg", "RL_UpperLeg", (-0.90, 0.45, 1.70)),
    ("RL_Foot", "RL_LowerLeg", (-0.90, 0.15, 0.32)),
    ("RR_UpperLeg", "LowerTorso", (0.85, 0.15, 3.10)),
    ("RR_LowerLeg", "RR_UpperLeg", (0.90, 0.45, 1.70)),
    ("RR_Foot", "RR_LowerLeg", (0.90, 0.15, 0.32)),
]


def build_children_map(bones_def):
    children = {name: [] for name, _, _ in bones_def}
    for name, parent, _ in bones_def:
        if parent is not None:
            children[parent].append(name)
    return children


def rbx_angles(rx_deg: float, ry_deg: float, rz_deg: float) -> Matrix:
    return (
        Matrix.Rotation(math.radians(rx_deg), 3, "X")
        @ Matrix.Rotation(math.radians(ry_deg), 3, "Y")
        @ Matrix.Rotation(math.radians(rz_deg), 3, "Z")
    )


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def create_armature(name: str, bones_def, bone_len: float = 0.55):
    arm_data = bpy.data.armatures.new(name + "_Data")
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    eb_map = {}
    for bname, parent, head_pos in bones_def:
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head_pos)
        eb.tail = Vector(head_pos) + Vector((0.0, 0.0, bone_len))
        eb.roll = 0.0
        eb_map[bname] = eb

    for bname, parent, _ in bones_def:
        if parent is not None:
            eb_map[bname].parent = eb_map[parent]
            eb_map[bname].use_connect = False

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def attach_preview_meshes(arm_obj, bones_def, is_biped: bool, accent_rgb=(0.95, 0.42, 0.12)):
    mat_body = bpy.data.materials.new("MonsterBodyMat")
    mat_body.use_nodes = True
    bsdf = mat_body.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.16, 0.19, 0.23, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.50

    mat_accent = bpy.data.materials.new("MonsterAccentMat")
    mat_accent.use_nodes = True
    bsdf2 = mat_accent.node_tree.nodes.get("Principled BSDF")
    if bsdf2:
        bsdf2.inputs["Base Color"].default_value = (*accent_rgb, 1.0)
        bsdf2.inputs["Emission Color"].default_value = (*accent_rgb, 1.0)
        bsdf2.inputs["Emission Strength"].default_value = 1.6

    sizes = {
        "LowerTorso": (1.5, 1.4, 0.9) if not is_biped else (1.2, 0.9, 1.1),
        "UpperTorso": (1.7, 1.8, 1.1) if not is_biped else (1.7, 1.1, 1.3),
        "Head": (0.95, 1.15, 0.85) if not is_biped else (0.95, 1.05, 0.9),
        "Tail": (0.38, 1.5, 0.38),
    }

    pos_map = {bname: Vector(pos) for bname, _, pos in bones_def}
    children_map = build_children_map(bones_def)

    for bname, _, head_pos in bones_def:
        if bname == "HumanoidRootPart":
            continue
        p0 = Vector(head_pos)
        child_limbs = [c for c in children_map[bname] if "UpperLeg" in c or "LowerLeg" in c or "Foot" in c]
        if ("UpperLeg" in bname or "LowerLeg" in bname) and len(child_limbs) == 1:
            p1 = pos_map[child_limbs[0]]
            mid = (p0 + p1) * 0.5
            seg_vec = p1 - p0
            seg_len = max(0.35, seg_vec.length)
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=mid)
            obj = bpy.context.active_object
            obj.scale = (0.34, 0.34, seg_len)
            obj.rotation_euler = seg_vec.normalized().to_track_quat("Z", "Y").to_euler()
        else:
            sx, sy, sz = sizes.get(bname, (0.42, 0.65, 0.30))
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=p0)
            obj = bpy.context.active_object
            obj.scale = (sx, sy, sz)

        obj.name = f"{arm_obj.name}_{bname}_Vis"
        obj.data.materials.append(mat_accent if bname == "Head" else mat_body)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

        vg = obj.vertex_groups.new(name=bname)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        mod = obj.modifiers.new(name="Armature", type="ARMATURE")
        mod.object = arm_obj
        obj.parent = arm_obj


def bake_action(rig_obj, clip_name: str, duration_sec: float, eval_fn):
    action = bpy.data.actions.new(name=clip_name)
    if not rig_obj.animation_data:
        rig_obj.animation_data_create()
    rig_obj.animation_data.action = action

    total_frames = max(2, int(round(duration_sec * FPS)))
    bpy.context.view_layer.objects.active = rig_obj
    bpy.ops.object.mode_set(mode="POSE")

    sample_frames = list(range(0, total_frames + 1, 2))
    if sample_frames[-1] != total_frames:
        sample_frames.append(total_frames)

    for f in sample_frames:
        u = f / total_frames
        pose_dict = eval_fn(u)
        for pb in rig_obj.pose.bones:
            pb.rotation_mode = "QUATERNION"
            if pb.name in pose_dict:
                rot_tuple, loc_tuple = pose_dict[pb.name]
                pb.rotation_quaternion = rbx_angles(*rot_tuple).to_quaternion().normalized()
                pb.location = Vector(loc_tuple)
            else:
                pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
                pb.location = Vector((0, 0, 0))
            pb.keyframe_insert(data_path="location", frame=f)
            pb.keyframe_insert(data_path="rotation_quaternion", frame=f)

    bpy.ops.object.mode_set(mode="OBJECT")
    return action


# ---------------------------------------------------------------------------
# 2. Species-Specific Biomechanical Profiles
# ---------------------------------------------------------------------------
QUAD_PROFILES = {
    "StalkerHound": {
        "accent": (0.96, 0.56, 0.16),
        "walk_dur": 0.92,
        "run_dur": 0.58,
        "crouch_z": 0.0,
        "torso_pitch": 2.0,
        "head_tilt": 0.0,
        "head_twitch": 0.0,
        "splay": 4.0,
        "spine_yaw": 4.0,
        "tail_base": 10.0,
        "tail_wag": 16.0,
        "hip_walk": 28.0,
        "knee_walk": 34.0,
        "hip_run": 46.0,
        "knee_run": 50.0,
        "bob": 0.15,
        "gallop_offset": 0.55,
        "attack2_kind": "Pounce",
    },
    "NocturnalAlphaHound": {
        "accent": (0.95, 0.22, 0.22),
        "walk_dur": 0.86,
        "run_dur": 0.54,
        "crouch_z": -0.18,
        "torso_pitch": 6.0,
        "head_tilt": 8.0,
        "head_twitch": 6.0,
        "splay": 8.0,
        "spine_yaw": 6.0,
        "tail_base": 14.0,
        "tail_wag": 22.0,
        "hip_walk": 32.0,
        "knee_walk": 38.0,
        "hip_run": 52.0,
        "knee_run": 54.0,
        "bob": 0.18,
        "gallop_offset": 0.45,
        "attack2_kind": "Pounce",
    },
    "RukoLurker": {
        "accent": (0.85, 0.28, 0.90),
        "walk_dur": 1.05,
        "run_dur": 0.62,
        "crouch_z": -0.34,
        "torso_pitch": 8.0,
        "head_tilt": 22.0,
        "head_twitch": 12.0,
        "splay": 14.0,
        "spine_yaw": 8.0,
        "tail_base": -4.0,
        "tail_wag": 10.0,
        "hip_walk": 26.0,
        "knee_walk": 42.0,
        "hip_run": 44.0,
        "knee_run": 52.0,
        "bob": 0.11,
        "gallop_offset": 0.65,
        "attack2_kind": "Pounce",
    },
    "CiliwungCrawler": {
        "accent": (0.45, 0.92, 0.25),
        "walk_dur": 1.12,
        "run_dur": 0.68,
        "crouch_z": -0.45,
        "torso_pitch": 4.0,
        "head_tilt": 4.0,
        "head_twitch": 0.0,
        "splay": 26.0,
        "spine_yaw": 18.0,
        "tail_base": -6.0,
        "tail_wag": 28.0,
        "hip_walk": 24.0,
        "knee_walk": 28.0,
        "hip_run": 38.0,
        "knee_run": 40.0,
        "bob": 0.08,
        "gallop_offset": 0.90,
        "attack2_kind": "Spit",
    },
    "ArmoredBehemoth": {
        "accent": (0.95, 0.68, 0.20),
        "walk_dur": 1.38,
        "run_dur": 0.88,
        "crouch_z": 0.0,
        "torso_pitch": -3.0,
        "head_tilt": 0.0,
        "head_twitch": 0.0,
        "splay": 6.0,
        "spine_yaw": 3.0,
        "tail_base": 4.0,
        "tail_wag": 8.0,
        "hip_walk": 20.0,
        "knee_walk": 22.0,
        "hip_run": 32.0,
        "knee_run": 34.0,
        "bob": 0.22,
        "gallop_offset": 0.35,
        "attack2_kind": "Slam",
    },
    "CinderGoliath": {
        "accent": (1.00, 0.32, 0.08),
        "walk_dur": 1.56,
        "run_dur": 0.98,
        "crouch_z": 0.08,
        "torso_pitch": -8.0,
        "head_tilt": 0.0,
        "head_twitch": 0.0,
        "splay": 10.0,
        "spine_yaw": 4.5,
        "tail_base": 8.0,
        "tail_wag": 12.0,
        "hip_walk": 18.0,
        "knee_walk": 20.0,
        "hip_run": 30.0,
        "knee_run": 32.0,
        "bob": 0.28,
        "gallop_offset": 0.30,
        "attack2_kind": "Slam",
    },
}


def quad_leg(phase: float, amp_hip: float, amp_knee: float):
    s = math.sin(phase)
    lift = max(0.0, math.cos(phase))
    return (amp_hip * s, 0.0, 0.0), (-amp_knee * lift - 6.0, 0.0, 0.0), (0.55 * amp_knee * lift, 0.0, 0.0)


def make_quad_evaluators(prof: dict):
    cz = prof["crouch_z"]
    tp = prof["torso_pitch"]
    ht = prof["head_tilt"]
    htw = prof["head_twitch"]
    sp = prof["splay"]
    sy = prof["spine_yaw"]
    tb = prof["tail_base"]
    tw = prof["tail_wag"]

    def eval_idle(u: float):
        a = u * math.pi * 2.0
        b = math.sin(a)
        sway = math.sin(a * 0.5)
        twitch = math.sin(a * 3.0) * htw
        return {
            "LowerTorso": ((tp + 1.5 * b, 1.8 * sway, 0.0), (0.0, 0.0, cz + 0.06 * b)),
            "UpperTorso": ((-2.5 * b, 2.2 * sway, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((3.5 * b, 7.0 * sway + twitch, ht + 2.5 * sway), (0.0, 0.0, 0.0)),
            "Tail": ((tb + 4.0 * b, tw * math.sin(a * 2.0), 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((4.0, 0.0, -sp), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((-8.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((4.0, 0.0, sp), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((-8.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((-6.0, 0.0, -sp * 0.7), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((10.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-6.0, 0.0, sp * 0.7), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((10.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
        }

    def eval_walk(u: float):
        p = u * math.pi * 2.0
        fl_h, fl_k, fl_a = quad_leg(p, prof["hip_walk"], prof["knee_walk"])
        rr_h, rr_k, rr_a = quad_leg(p + 0.2, prof["hip_walk"] * 0.92, prof["knee_walk"] * 0.92)
        fr_h, fr_k, fr_a = quad_leg(p + math.pi, prof["hip_walk"], prof["knee_walk"])
        rl_h, rl_k, rl_a = quad_leg(p + math.pi + 0.2, prof["hip_walk"] * 0.92, prof["knee_walk"] * 0.92)
        bob = abs(math.sin(p)) * prof["bob"]
        return {
            "LowerTorso": ((tp + 2.0 * math.cos(p), sy * math.sin(p), 3.0 * math.sin(p)), (0.0, 0.0, cz + bob)),
            "UpperTorso": ((-2.0 * math.cos(p), -sy * 1.15 * math.sin(p), 0.0), (0.0, 0.0, 0.0)),
            "Head": ((-3.0, sy * 0.8 * math.sin(p), ht), (0.0, 0.0, 0.0)),
            "Tail": ((tb, tw * math.sin(p), 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((fl_h[0], 0, -sp), (0, 0, 0)),
            "FL_LowerLeg": (fl_k, (0, 0, 0)),
            "FL_Foot": (fl_a, (0, 0, 0)),
            "FR_UpperLeg": ((fr_h[0], 0, sp), (0, 0, 0)),
            "FR_LowerLeg": (fr_k, (0, 0, 0)),
            "FR_Foot": (fr_a, (0, 0, 0)),
            "RL_UpperLeg": ((rl_h[0], 0, -sp * 0.7), (0, 0, 0)),
            "RL_LowerLeg": ((-rl_k[0] * 0.8, 0, 0), (0, 0, 0)),
            "RL_Foot": (rl_a, (0, 0, 0)),
            "RR_UpperLeg": ((rr_h[0], 0, sp * 0.7), (0, 0, 0)),
            "RR_LowerLeg": ((-rr_k[0] * 0.8, 0, 0), (0, 0, 0)),
            "RR_Foot": (rr_a, (0, 0, 0)),
        }

    def eval_run(u: float):
        p = u * math.pi * 2.0
        off = prof["gallop_offset"]
        fl_h, fl_k, fl_a = quad_leg(p, prof["hip_run"], prof["knee_run"])
        fr_h, fr_k, fr_a = quad_leg(p + off, prof["hip_run"], prof["knee_run"])
        rl_h, rl_k, rl_a = quad_leg(p + math.pi, prof["hip_run"] * 0.95, prof["knee_run"] * 0.95)
        rr_h, rr_k, rr_a = quad_leg(p + math.pi + off, prof["hip_run"] * 0.95, prof["knee_run"] * 0.95)
        flex = math.sin(p) * (10.0 if sy < 10.0 else 4.0)
        return {
            "LowerTorso": ((tp + flex, sy * 1.2 * math.sin(p), 0.0), (0.0, 0.0, cz + prof["bob"] * 1.45 * math.sin(p))),
            "UpperTorso": ((-flex * 1.1 - 4.0, -sy * 1.3 * math.sin(p), 0.0), (0.0, 0.0, 0.0)),
            "Head": ((-8.0 + 4.0 * math.cos(p), 0.0, ht * 0.6), (0.0, 0.0, 0.0)),
            "Tail": ((tb - 8.0 + 8.0 * math.sin(p), tw * 1.2 * math.cos(p), 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((fl_h[0], 0, -sp), (0, 0, 0)),
            "FL_LowerLeg": (fl_k, (0, 0, 0)),
            "FL_Foot": (fl_a, (0, 0, 0)),
            "FR_UpperLeg": ((fr_h[0], 0, sp), (0, 0, 0)),
            "FR_LowerLeg": (fr_k, (0, 0, 0)),
            "FR_Foot": (fr_a, (0, 0, 0)),
            "RL_UpperLeg": ((rl_h[0], 0, -sp * 0.7), (0, 0, 0)),
            "RL_LowerLeg": ((-rl_k[0] * 0.75, 0, 0), (0, 0, 0)),
            "RL_Foot": (rl_a, (0, 0, 0)),
            "RR_UpperLeg": ((rr_h[0], 0, sp * 0.7), (0, 0, 0)),
            "RR_LowerLeg": ((-rr_k[0] * 0.75, 0, 0), (0, 0, 0)),
            "RR_Foot": (rr_a, (0, 0, 0)),
        }

    def eval_turn(u: float, sign: float):
        p = u * math.pi * 2.0
        step = math.sin(p)
        return {
            "LowerTorso": ((tp, 8.0 * sign, -6.0 * sign), (0.0, 0.0, cz + 0.08 * abs(step))),
            "UpperTorso": ((0.0, 14.0 * sign, -4.0 * sign), (0.0, 0.0, 0.0)),
            "Head": ((0.0, 18.0 * sign, ht), (0.0, 0.0, 0.0)),
            "Tail": ((tb, -16.0 * sign, 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((16.0 * step, 0.0, -sp + 6.0 * sign), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((-16.0 * step, 0.0, sp + 6.0 * sign), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((-14.0 * step, 0.0, -sp * 0.7 - 5.0 * sign), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((14.0 * step, 0.0, sp * 0.7 - 5.0 * sign), (0.0, 0.0, 0.0)),
        }

    def eval_attack1(u: float):
        # Windup -> Snap Strike
        if u < 0.45:
            e = u / 0.45
            return {
                "LowerTorso": ((-14.0 * e, 0.0, 0.0), (0.0, 0.40 * e, cz - 0.12 * e)),
                "UpperTorso": ((-18.0 * e, -8.0 * e, 0.0), (0.0, 0.0, 0.0)),
                "Head": ((14.0 * e, 0.0, ht), (0.0, 0.0, 0.0)),
                "FL_UpperLeg": ((44.0 * e, 0.0, -sp - 10.0 * e), (0.0, 0.0, 0.0)),
                "FR_UpperLeg": ((36.0 * e, 0.0, sp + 10.0 * e), (0.0, 0.0, 0.0)),
            }
        s = math.sin(((u - 0.45) / 0.55) * math.pi)
        return {
            "LowerTorso": ((16.0 * s, 0.0, 0.0), (0.0, -0.60 * s, cz)),
            "UpperTorso": ((24.0 * s, 12.0 * math.sin(u * math.pi * 2.0), 0.0), (0.0, 0.0, 0.0)),
            "Head": ((14.0 * s, 0.0, ht), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((-54.0 * s, 0.0, -sp + 8.0 * s), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((-48.0 * s, 0.0, sp - 8.0 * s), (0.0, 0.0, 0.0)),
        }

    def eval_attack2(u: float):
        kind = prof["attack2_kind"]
        if kind == "Spit":
            if u < 0.52:
                k = u / 0.52
                return {"UpperTorso": ((-24.0 * k, 0, 0), (0, 0.25 * k, 0)), "Head": ((-20.0 * k, 0, ht), (0, 0, 0))}
            k = math.sin(((u - 0.52) / 0.48) * math.pi)
            return {"UpperTorso": ((26.0 * k, 0, 0), (0, -0.35 * k, 0)), "Head": ((22.0 * k, 0, ht), (0, 0, 0))}
        if kind == "Slam":
            if u < 0.50:
                k = u / 0.50
                return {
                    "LowerTorso": ((-24.0 * k, 0, 0), (0, 0.2 * k, cz + 0.35 * k)),
                    "UpperTorso": ((-22.0 * k, 0, 0), (0, 0, 0)),
                    "FL_UpperLeg": ((56.0 * k, 0, -sp - 16.0 * k), (0, 0, 0)),
                    "FR_UpperLeg": ((56.0 * k, 0, sp + 16.0 * k), (0, 0, 0)),
                }
            k = math.sin(((u - 0.50) / 0.50) * math.pi)
            return {
                "LowerTorso": ((22.0 * k, 0, 0), (0, -0.35 * k, cz - 0.22 * k)),
                "UpperTorso": ((28.0 * k, 0, 0), (0, 0, 0)),
                "FL_UpperLeg": ((-48.0 * k, 0, -sp), (0, 0, 0)),
                "FR_UpperLeg": ((-48.0 * k, 0, sp), (0, 0, 0)),
            }
        # Pounce
        arc = math.sin(u * math.pi)
        pitch = -22.0 * (1.0 - u) + 28.0 * u
        return {
            "LowerTorso": ((pitch, 0.0, 0.0), (0.0, 0.0, cz + 0.55 * arc)),
            "UpperTorso": ((-10.0 * arc, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((-12.0 * arc, 0.0, ht), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((-45.0 * arc, 0.0, -sp - 12.0 * arc), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((-45.0 * arc, 0.0, sp + 12.0 * arc), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((40.0 * arc, 0.0, -sp * 0.7), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((40.0 * arc, 0.0, sp * 0.7), (0.0, 0.0, 0.0)),
        }

    def eval_attack3(u: float):
        kind = prof["attack2_kind"]
        if kind == "Slam" or kind == "Spit":
            s = math.sin(u * math.pi)
            spin = math.sin(u * math.pi * 2.0)
            return {
                "LowerTorso": ((tp, 42.0 * spin, -8.0 * s), (0.0, 0.0, cz)),
                "UpperTorso": ((-6.0 * s, -28.0 * spin, 0.0), (0.0, 0.0, 0.0)),
                "Head": ((0.0, -34.0 * spin, ht), (0.0, 0.0, 0.0)),
                "Tail": ((tb + 14.0 * s, 68.0 * spin, 16.0 * s), (0.0, 0.0, 0.0)),
            }
        s = math.sin(u * math.pi)
        return {
            "LowerTorso": ((18.0 * s, 0.0, 0.0), (0.0, -0.55 * s, cz)),
            "UpperTorso": ((22.0 * s, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((26.0 * s, 0.0, ht), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((-38.0 * s, 0.0, -sp), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((-38.0 * s, 0.0, sp), (0.0, 0.0, 0.0)),
        }

    def eval_stagger(u: float):
        s = math.sin(u * math.pi)
        w = math.sin(u * math.pi * 3.0)
        return {
            "LowerTorso": ((-16.0 * s, 10.0 * w, 8.0 * w), (0.0, 0.35 * s, cz - 0.15 * s)),
            "UpperTorso": ((-12.0 * s, -14.0 * w, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((-18.0 * s, 16.0 * w, ht), (0.0, 0.0, 0.0)),
        }

    return [
        ("Idle", 2.00, True, 1, eval_idle),
        ("Walk", prof["walk_dur"], True, 1, eval_walk),
        ("Run", prof["run_dur"], True, 1, eval_run),
        ("TurnL", 0.65, True, 1, lambda u: eval_turn(u, 1.0)),
        ("TurnR", 0.65, True, 1, lambda u: eval_turn(u, -1.0)),
        ("Attack1", 0.75, False, 3, eval_attack1),
        ("Attack2", 0.75, False, 4, eval_attack2),
        ("Attack3", 0.70, False, 4, eval_attack3),
        ("Stagger", 0.55, False, 4, eval_stagger),
    ]


# ---------------------------------------------------------------------------
# 3. Bipedal WendigoWalker Evaluators
# ---------------------------------------------------------------------------
def make_biped_evaluators():
    def eval_idle(u: float):
        a = u * math.pi * 2.0
        b = math.sin(a)
        return {
            "LowerTorso": ((6.0 + 2.0 * b, 2.0 * math.sin(a * 0.5), 0.0), (0.0, 0.0, 0.06 * b)),
            "UpperTorso": ((14.0 + 3.0 * b, 3.0 * math.sin(a * 0.5), 0.0), (0.0, 0.0, 0.0)),
            "Head": ((-8.0, 10.0 * math.sin(a * 0.5), 5.0 * b), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((16.0 + 4.0 * b, 0.0, -10.0), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((-28.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((16.0 + 4.0 * b, 0.0, 10.0), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((-28.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((-12.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((22.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-12.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((22.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
        }

    def eval_walk(u: float):
        # Asymmetric off-beat horror stalk: deep predatory hunch, crooked ribcage, cocked twitching head, dragging scythe arms
        p = u * math.pi * 2.0
        p_skew = p + 0.30 * math.sin(p)
        s = math.sin(p_skew)
        c = math.cos(p_skew)
        lurch = math.sin(p * 2.0 + 0.45)
        twitch = (math.sin(p * 3.0) ** 3) * 11.0
        arm_twitch_l = (math.sin(p * 4.0 + 0.8) ** 3) * 8.0
        arm_twitch_r = (math.sin(p * 4.0 + 2.4) ** 3) * 9.0
        hip_drop = -0.18 + 0.14 * abs(s) - 0.08 * max(0.0, s)
        return {
            "LowerTorso": ((22.0 + 5.0 * lurch, 9.0 * s - 4.0, -10.0 + 7.0 * c), (0.0, 0.0, hip_drop)),
            "UpperTorso": ((34.0 + 6.0 * lurch, -15.0 * s + 6.0, 13.0 - 5.0 * c), (0.0, 0.0, 0.0)),
            "Head": ((-36.0 - 4.0 * lurch, 12.0 * s + twitch * 0.7, 25.0 + twitch), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((34.0 - 24.0 * s + arm_twitch_l * 0.5, -10.0 - 8.0 * c, -18.0 + 6.0 * s), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((-58.0 - 12.0 * max(0.0, -s) + arm_twitch_l, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((42.0 + 19.0 * s + arm_twitch_r * 0.4, 14.0 + 6.0 * c, 14.0 + 5.0 * s), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((-64.0 - 14.0 * max(0.0, s) + arm_twitch_r, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((-18.0 + 36.0 * s, 0.0, -5.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((34.0 + 34.0 * max(0.0, -c), 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-22.0 - 30.0 * s, 0.0, 6.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((38.0 + 26.0 * max(0.0, c), 0.0, 0.0), (0.0, 0.0, 0.0)),
        }

    def eval_run(u: float):
        # Feral hunched predator lurch-sprint with wide reaching claws and locked cocked stare
        p = u * math.pi * 2.0
        p_skew = p + 0.18 * math.sin(p)
        s = math.sin(p_skew)
        c = math.cos(p_skew)
        twitch = (math.sin(p * 3.0) ** 3) * 8.0
        return {
            "LowerTorso": ((24.0 + 4.0 * math.sin(p * 2.0), 11.0 * s, -6.0 + 7.0 * c), (0.0, 0.0, -0.10 + 0.24 * abs(s))),
            "UpperTorso": ((38.0 + 5.0 * math.sin(p * 2.0), -16.0 * s, 8.0 - 4.0 * c), (0.0, 0.0, 0.0)),
            "Head": ((-38.0, 10.0 * s + twitch * 0.5, 18.0 + twitch), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((28.0 - 44.0 * s, -14.0, -22.0), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((-56.0 - 14.0 * max(0.0, s), 0.0, 0.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((28.0 + 44.0 * s, 14.0, 22.0), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((-56.0 - 14.0 * max(0.0, -s), 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((-18.0 + 48.0 * s, 0.0, -4.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((34.0 + 40.0 * max(0.0, -c), 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-18.0 - 48.0 * s, 0.0, 4.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((34.0 + 40.0 * max(0.0, c), 0.0, 0.0), (0.0, 0.0, 0.0)),
        }

    def eval_turn(u: float, sign: float):
        p = u * math.pi * 2.0
        s = math.sin(p)
        return {
            "LowerTorso": ((8.0, 10.0 * sign, -4.0 * sign), (0.0, 0.0, 0.08 * abs(s))),
            "UpperTorso": ((14.0, 16.0 * sign, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((-8.0, 20.0 * sign, 0.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((-10.0 + 18.0 * s, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-10.0 - 18.0 * s, 0.0, 0.0), (0.0, 0.0, 0.0)),
        }

    def eval_attack1(u: float):
        s = math.sin(u * math.pi)
        twist = math.cos(u * math.pi) * 28.0
        return {
            "UpperTorso": ((18.0 * s, twist, 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((-58.0 * s, -24.0 * s, -28.0 * s), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((-18.0 * s, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((-44.0 * s, 24.0 * s, 24.0 * s), (0.0, 0.0, 0.0)),
        }

    def eval_attack2(u: float):
        s = math.sin(u * math.pi)
        vib = math.sin(u * math.pi * 10.0) * 3.0
        return {
            "UpperTorso": ((-28.0 * s, vib, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((-32.0 * s, vib * 1.4, 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((-22.0 * s, 0.0, -48.0 * s), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((-22.0 * s, 0.0, 48.0 * s), (0.0, 0.0, 0.0)),
        }

    def eval_attack3(u: float):
        arc = math.sin(u * math.pi)
        return {
            "LowerTorso": ((18.0 * arc, 0.0, 0.0), (0.0, 0.0, 0.65 * arc)),
            "UpperTorso": ((22.0 * arc, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((-64.0 * arc, 0.0, -18.0 * arc), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((-64.0 * arc, 0.0, 18.0 * arc), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((34.0 * arc, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((34.0 * arc, 0.0, 0.0), (0.0, 0.0, 0.0)),
        }

    def eval_stagger(u: float):
        s = math.sin(u * math.pi)
        w = math.sin(u * math.pi * 3.0)
        return {
            "LowerTorso": ((-20.0 * s, 12.0 * w, 10.0 * w), (0.0, 0.4 * s, -0.18 * s)),
            "UpperTorso": ((-14.0 * s, -16.0 * w, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((-20.0 * s, 18.0 * w, 0.0), (0.0, 0.0, 0.0)),
        }

    return [
        ("Idle", 2.20, True, 1, eval_idle),
        ("Walk", 1.45, True, 1, eval_walk),
        ("Run", 0.72, True, 1, eval_run),
        ("TurnL", 0.65, True, 1, lambda u: eval_turn(u, 1.0)),
        ("TurnR", 0.65, True, 1, lambda u: eval_turn(u, -1.0)),
        ("Attack1", 0.55, False, 4, eval_attack1),
        ("Attack2", 0.85, False, 3, eval_attack2),
        ("Attack3", 0.75, False, 4, eval_attack3),
        ("Stagger", 0.55, False, 4, eval_stagger),
    ]


# ---------------------------------------------------------------------------
# 4. .rbxmx Exporter & Contact Sheet Renderer
# ---------------------------------------------------------------------------
def build_pose_xml(parent_elem: ET.Element, bone_name: str, rig_obj, children_map, ref_counter: list[int]):
    ref_counter[0] += 1
    pose_item = ET.SubElement(parent_elem, "Item", {"class": "Pose", "referent": f"RBX{ref_counter[0]}"})
    props = ET.SubElement(pose_item, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = bone_name

    pb = rig_obj.pose.bones[bone_name]
    mat = pb.matrix_basis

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
    ET.SubElement(props, "float", {"name": "Weight"}).text = "1"
    ET.SubElement(props, "BinaryString", {"name": "Tags"}).text = ""

    for child_name in children_map[bone_name]:
        build_pose_xml(pose_item, child_name, rig_obj, children_map, ref_counter)


def export_rbxmx(rig_obj, action, children_map, clip_name: str, duration_sec: float, looped: bool, priority_token: int, out_path: str):
    scene = bpy.context.scene
    rig_obj.animation_data.action = action
    total_frames = max(2, int(round(duration_sec * FPS)))

    root = ET.Element("roblox", {"version": "4"})
    ref_counter = [0]
    ks = ET.SubElement(root, "Item", {"class": "KeyframeSequence", "referent": f"RBX{ref_counter[0]}"})
    ks_props = ET.SubElement(ks, "Properties")
    ET.SubElement(ks_props, "string", {"name": "Name"}).text = clip_name
    ET.SubElement(ks_props, "bool", {"name": "Loop"}).text = "true" if looped else "false"
    ET.SubElement(ks_props, "token", {"name": "Priority"}).text = str(priority_token)

    sample_frames = list(range(0, total_frames + 1, 2))
    if sample_frames[-1] != total_frames:
        sample_frames.append(total_frames)

    for f in sample_frames:
        scene.frame_set(f)
        bpy.context.view_layer.update()
        ref_counter[0] += 1
        kf = ET.SubElement(ks, "Item", {"class": "Keyframe", "referent": f"RBX{ref_counter[0]}"})
        kf_props = ET.SubElement(kf, "Properties")
        ET.SubElement(kf_props, "string", {"name": "Name"}).text = f"KF_{f}"
        ET.SubElement(kf_props, "float", {"name": "Time"}).text = f"{(f / FPS):.6f}"
        build_pose_xml(kf, "HumanoidRootPart", rig_obj, children_map, ref_counter)

    ET.ElementTree(root).write(out_path, encoding="utf-8", xml_declaration=True)


def render_contact_sheet(rig_obj, clips_data, out_png: str, cam_dist: float):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
    scene.render.resolution_x = 360
    scene.render.resolution_y = 280
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.07, 0.08, 0.10, 1.0)

    bpy.ops.object.light_add(type="SUN", location=(5, -6, 10))
    sun = bpy.context.active_object
    sun.data.energy = 3.2

    bpy.ops.object.camera_add(location=(cam_dist * 0.85, -cam_dist * 0.95, cam_dist * 0.48))
    cam = bpy.context.active_object
    direction = Vector((0.0, 0.0, 2.2)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    imgs = []
    for clip_name, action, dur in clips_data[:6]:
        rig_obj.animation_data.action = action
        mid_f = max(0, int(round(dur * FPS * 0.35)))
        scene.frame_set(mid_f)
        bpy.context.view_layer.update()
        tmp_path = os.path.join(PREVIEW_DIR, f"_tmp_{clip_name}.png")
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        imgs.append(bpy.data.images.load(tmp_path))

    cols, rows = 3, 2
    w, h = 360, 280
    sheet = bpy.data.images.new("Sheet", width=cols * w, height=rows * h, alpha=False)
    buf = [0.08] * (cols * w * rows * h * 4)
    for idx, img in enumerate(imgs):
        r = rows - 1 - (idx // cols)
        c = idx % cols
        px = list(img.pixels[:])
        for y in range(h):
            src_off = y * w * 4
            dst_off = ((r * h + y) * (cols * w) + c * w) * 4
            buf[dst_off : dst_off + w * 4] = px[src_off : src_off + w * 4]
        bpy.data.images.remove(img)
    sheet.pixels[:] = buf
    sheet.filepath_raw = out_png
    sheet.file_format = "PNG"
    sheet.save()
    bpy.data.images.remove(sheet)

    for fn in os.listdir(PREVIEW_DIR):
        if fn.startswith("_tmp_"):
            os.remove(os.path.join(PREVIEW_DIR, fn))


def run_species(species_id: str, bones_def, specs, is_biped: bool, accent_rgb, cam_dist: float):
    clear_scene()
    rig = create_armature(f"{species_id}_Rig", bones_def)
    attach_preview_meshes(rig, bones_def, is_biped, accent_rgb)
    children_map = build_children_map(bones_def)

    clips_meta = []
    for action_key, dur, looped, prio, fn in specs:
        clip_name = f"{species_id}_{action_key}"
        act = bake_action(rig, clip_name, dur, fn)
        out_rbxmx = os.path.join(RBXMX_DIR, f"{clip_name}.rbxmx")
        export_rbxmx(rig, act, children_map, clip_name, dur, looped, prio, out_rbxmx)
        clips_meta.append((clip_name, act, dur))
        print(f"EXPORTED | {clip_name}", flush=True)

    sheet_path = os.path.join(PREVIEW_DIR, f"MONSTER_{species_id.upper()}_SHEET.png")
    render_contact_sheet(rig, clips_meta, sheet_path, cam_dist)
    print(f"RENDERED | {sheet_path}", flush=True)


def main():
    only = os.environ.get("MONSTER_ONLY_SPECIES", "").strip()
    for species_id, prof in QUAD_PROFILES.items():
        if only and species_id != only:
            continue
        specs = make_quad_evaluators(prof)
        run_species(species_id, QUAD_BONES, specs, False, prof["accent"], 9.5)

    if not only or only == "WendigoWalker":
        run_species("WendigoWalker", BIPED_BONES, make_biped_evaluators(), True, (0.95, 0.25, 0.22), 11.5)
    print("SPECIES_MONSTER_ALS_BLENDER_DONE", flush=True)


if __name__ == "__main__":
    main()
