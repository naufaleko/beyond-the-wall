"""
Blender 5.2 Species-Specific Monster ALS Keyframe Rig & Clip Generator
(6 Quadruped Species x 9 Clips + WendigoWalker Bipedal Spec-Complete Set = 11 Clips).

Outputs:
  - assets/blender/Monsters/rbxmx/<SpeciesId>_<Action>.rbxmx
  - assets/blender/Monsters/preview/MONSTER_<SPECIES>_SHEET.png
  - assets/blender/Monsters/preview/MONSTER_WENDIGOWALKER_WALK_REVIEW.png (Front + Side Contact/Passing/Drag/Recovery)

Run via:
  "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b -P assets/blender/Monsters/build_monster_als_anims.py

Optional env vars:
  MONSTER_ONLY_SPECIES=WendigoWalker
  WENDIGO_REAL_MESH_PATH=assets/blender/Monsters/wendigowalker_bipedal_v6.glb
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
# 1. Rig Bone Definitions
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

# Exact WendigoWalker V6.0 RIG_SPEC (HipHeight = 4.62).
# Mapped via proper +90deg X rotation from Roblox (+X Right, +Y Up, -Z Forward)
# to Blender (+X Right, +Y Forward, +Z Up): (rbx_x, -rbx_z, rbx_y + 4.62).
# With +Z roll=0 edit bones, bone-local axes are:
#   local +X = World +X = Roblox +X (Right)
#   local +Y = World +Z = Roblox +Y (Up)
#   local +Z = World -Y = Roblox +Z (Back)
# Therefore pb.matrix_basis is 100% 1:1 with Roblox Pose.CFrame & AnimationConstraint.Transform!
# Rotation sign convention (exact match with BipedAnimLoop.luau):
#   rx < 0 : hunches torso forward (+Y -> -Z), tucks digitigrade shin back (+Z)
#   rx > 0 : arches torso back (+Y -> +Z), swings hanging thigh/arm forward (-Y -> -Z)
#   ry > 0 : turns Left (CCW from above)
#   rz > 0 : rolls Left-ear down / counter-clockwise from behind
# Translation convention:
#   (tx, ty, tz) -> tx Right (+X), ty UP (+Y), tz Back (+Z)
WENDIGO_HIP_HEIGHT = 4.62

def _rbx_to_blender_biped(x: float, y: float, z: float):
    return (x, -z, y + WENDIGO_HIP_HEIGHT)

BIPED_BONES = [
    ("HumanoidRootPart", None, _rbx_to_blender_biped(0.0, 0.0, 0.0)),
    ("LowerTorso", "HumanoidRootPart", _rbx_to_blender_biped(0.0, 0.0, 0.0)),
    ("UpperTorso", "LowerTorso", _rbx_to_blender_biped(0.0, 1.35, -0.18)),
    ("Head", "UpperTorso", _rbx_to_blender_biped(0.0, 3.32, -1.12)),
    ("Tail", "LowerTorso", _rbx_to_blender_biped(0.0, -0.18, 0.52)),
    # FL / FR = Long 7-Stud Scythe Arms mounted to UpperTorso
    ("FL_UpperLeg", "UpperTorso", _rbx_to_blender_biped(-1.42, 2.88, -0.68)),
    ("FL_LowerLeg", "FL_UpperLeg", _rbx_to_blender_biped(-1.78, 0.36, -0.28)),
    ("FL_Foot", "FL_LowerLeg", _rbx_to_blender_biped(-1.66, -2.32, -1.22)),
    ("FR_UpperLeg", "UpperTorso", _rbx_to_blender_biped(1.42, 2.88, -0.68)),
    ("FR_LowerLeg", "FR_UpperLeg", _rbx_to_blender_biped(1.78, 0.36, -0.28)),
    ("FR_Foot", "FR_LowerLeg", _rbx_to_blender_biped(1.66, -2.32, -1.22)),
    # RL / RR = Digitigrade Legs mounted to LowerTorso
    ("RL_UpperLeg", "LowerTorso", _rbx_to_blender_biped(-0.86, -0.05, 0.10)),
    ("RL_LowerLeg", "RL_UpperLeg", _rbx_to_blender_biped(-0.96, -2.18, -0.92)),
    ("RL_Foot", "RL_LowerLeg", _rbx_to_blender_biped(-0.98, -3.92, 0.38)),
    ("RR_UpperLeg", "LowerTorso", _rbx_to_blender_biped(0.86, -0.05, 0.10)),
    ("RR_LowerLeg", "RR_UpperLeg", _rbx_to_blender_biped(0.96, -2.18, -0.92)),
    ("RR_Foot", "RR_LowerLeg", _rbx_to_blender_biped(0.98, -3.92, 0.38)),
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


def try_attach_real_wendigo_mesh(arm_obj, bones_def) -> bool:
    """Optionally binds the real textured WendigoWalker V6.0 .glb/.blend mesh for final visual review."""
    mesh_path = os.environ.get("WENDIGO_REAL_MESH_PATH", "").strip()
    if not mesh_path or not os.path.exists(mesh_path):
        return False
    valid_bones = {bname for bname, _, _ in bones_def}
    before = set(bpy.data.objects)
    ext = os.path.splitext(mesh_path)[1].lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=mesh_path)
    elif ext == ".blend":
        with bpy.data.libraries.load(mesh_path, link=False) as (data_from, data_to):
            data_to.objects = list(data_from.objects)
        for obj in data_to.objects:
            if obj is not None:
                bpy.context.scene.collection.objects.link(obj)
    else:
        return False

    imported = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    if not imported:
        return False

    comp_host_map = {
        "OpticVisor": "Head",
        "Comp_SpineCore": "UpperTorso",
        "Comp_LeftArmorPlate": "UpperTorso",
        "Comp_RightArmorPlate": "UpperTorso",
        "Comp_AcidSac": "LowerTorso",
        "Comp_LeftLegTendon": "RL_LowerLeg",
        "Comp_RightLegTendon": "RR_LowerLeg",
    }

    for obj in imported:
        base_name = obj.name.split(".")[0]
        target_bone = base_name if base_name in valid_bones else comp_host_map.get(base_name, "UpperTorso")
        obj.location.z += WENDIGO_HIP_HEIGHT
        vg = obj.vertex_groups.new(name=target_bone)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        mod = obj.modifiers.new(name="Armature", type="ARMATURE")
        mod.object = arm_obj
        obj.parent = arm_obj
    return True


def attach_preview_meshes(arm_obj, bones_def, is_biped: bool, accent_rgb=(0.95, 0.42, 0.12)):
    if is_biped and try_attach_real_wendigo_mesh(arm_obj, bones_def):
        return

    mat_body = bpy.data.materials.new("MonsterBodyMat")
    mat_body.use_nodes = True
    bsdf = mat_body.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.14, 0.16, 0.19, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.48

    mat_accent = bpy.data.materials.new("MonsterAccentMat")
    mat_accent.use_nodes = True
    bsdf2 = mat_accent.node_tree.nodes.get("Principled BSDF")
    if bsdf2:
        bsdf2.inputs["Base Color"].default_value = (*accent_rgb, 1.0)
        bsdf2.inputs["Emission Color"].default_value = (*accent_rgb, 1.0)
        bsdf2.inputs["Emission Strength"].default_value = 1.6

    mat_claw = bpy.data.materials.new("MonsterClawMat")
    mat_claw.use_nodes = True
    bsdf3 = mat_claw.node_tree.nodes.get("Principled BSDF")
    if bsdf3:
        bsdf3.inputs["Base Color"].default_value = (0.76, 0.72, 0.64, 1.0)
        bsdf3.inputs["Roughness"].default_value = 0.35

    sizes = {
        "LowerTorso": (1.5, 1.4, 0.9) if not is_biped else (1.45, 1.10, 1.65),
        "UpperTorso": (1.7, 1.8, 1.1) if not is_biped else (2.35, 1.55, 2.25),
        "Head": (0.95, 1.15, 0.85) if not is_biped else (1.15, 1.85, 1.15),
        "Tail": (0.38, 1.5, 0.38) if not is_biped else (0.36, 2.10, 0.36),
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
            thick = 0.30 if (is_biped and (bname.startswith("FL_") or bname.startswith("FR_"))) else 0.38
            obj.scale = (thick, thick, seg_len)
            obj.rotation_euler = seg_vec.normalized().to_track_quat("Z", "Y").to_euler()
        elif is_biped and bname in ("FL_Foot", "FR_Foot"):
            # Long curved scythe-claw hand hanging ~1.85 studs below wrist
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=p0 + Vector((0.0, 0.25, -0.92)))
            obj = bpy.context.active_object
            obj.scale = (0.36, 0.72, 1.82)
        elif is_biped and bname in ("RL_Foot", "RR_Foot"):
            # Digitigrade foot pad extending forward (+Y) down to Z=0.0
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=p0 + Vector((0.0, 0.42, -0.35)))
            obj = bpy.context.active_object
            obj.scale = (0.56, 1.38, 0.70)
        elif is_biped and bname == "Tail":
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=p0 + Vector((0.0, -1.05, -0.75)))
            obj = bpy.context.active_object
            obj.scale = (0.32, 2.20, 0.32)
            obj.rotation_euler = (math.radians(-35.0), 0.0, 0.0)
        elif is_biped and bname == "UpperTorso":
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=p0 + Vector((0.0, 0.32, 1.15)))
            obj = bpy.context.active_object
            obj.scale = sizes[bname]
        elif is_biped and bname == "Head":
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=p0 + Vector((0.0, 0.75, 0.55)))
            obj = bpy.context.active_object
            obj.scale = sizes[bname]
        else:
            sx, sy, sz = sizes.get(bname, (0.42, 0.65, 0.30))
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=p0)
            obj = bpy.context.active_object
            obj.scale = (sx, sy, sz)

        obj.name = f"{arm_obj.name}_{bname}_Vis"
        if bname == "Head":
            obj.data.materials.append(mat_accent)
        elif is_biped and bname in ("FL_Foot", "FR_Foot"):
            obj.data.materials.append(mat_claw)
        else:
            obj.data.materials.append(mat_body)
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
# 2. Species-Specific Biomechanical Profiles (Quadrupeds - Preserved)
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
# 3. Spec-Complete Bipedal WendigoWalker V6.0 Evaluators (1:1 Roblox Space)
#    Fulfills wendigo-walker.md + Combat Kit (All 16 BIPED_BONES posed!)
# ---------------------------------------------------------------------------
def _clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def _smoothstep(t: float) -> float:
    t = _clamp(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _ease_out_cubic(t: float) -> float:
    t = _clamp(t, 0.0, 1.0)
    return 1.0 - (1.0 - t) ** 3


def _ease_in_out_cubic(t: float) -> float:
    t = _clamp(t, 0.0, 1.0)
    return 4.0 * t * t * t if t < 0.5 else 1.0 - ((-2.0 * t + 2.0) ** 3) * 0.5


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _gauss_periodic(u: float, center: float, width: float) -> float:
    """Periodic smooth bell bump on [0, 1) for seamless isolated twitches or weight beats."""
    d = ((u - center + 0.5) % 1.0) - 0.5
    return math.exp(-0.5 * (d / max(1e-4, width)) ** 2)


def _interp_keys_loop(u: float, keys: list) -> float:
    """
    Smooth Catmull-Rom / cubic-Hermite periodic interpolation over sorted (t, val) keys on [0, 1].
    Guarantees exact C1 continuity and exact equality at u=0.0 and u=1.0 (zero loop pop).
    """
    u = u % 1.0
    n = len(keys)
    # Find segment i where keys[i][0] <= u < keys[i+1][0]
    for i in range(n):
        t0, v0 = keys[i]
        t1, v1 = keys[(i + 1) % n]
        seg_len = (t1 - t0) if i < n - 1 else (1.0 - t0 + t1)
        rel = (u - t0) % 1.0
        if rel <= seg_len + 1e-9:
            s = _smoothstep(rel / max(1e-6, seg_len))
            return _lerp(v0, v1, s)
    return keys[0][1]


def _eval_digitigrade_leg_walk(u_leg: float, is_heavy_side: bool):
    """
    Explicit phase-inspectable digitigrade walk cycle on u_leg in [0, 1):
      0.00 - 0.14 : PLANT (toe-first contact, ankle cushions, heel stays raised)
      0.14 - 0.44 : WEIGHT TRANSFER (stable planted stance, thigh sweeps steadily backward, zero skating)
      0.44 - 0.58 : TOE-OFF (strong digitigrade plantar push, hock extends)
      0.58 - 0.78 : DRAG / TUCK (heavy side drags claw tip slightly longer before crisp knee tuck)
      0.78 - 1.00 : SWING -> REACH (thigh swings forward, shin unfolds for next toe-first contact)
    """
    # Slightly heavier drag & later toe-off on the right side for intentional predatory limp
    hip_scale = 0.88 if is_heavy_side else 1.0
    drag_extra = -4.0 if is_heavy_side else 0.0

    # Hip pitch (deg): >0 swings thigh forward (-Z), <0 sweeps thigh backward (+Z)
    hip_x = _interp_keys_loop(u_leg, [
        (0.00,  22.0 * hip_scale),  # Contact (forward reach)
        (0.14,  13.0 * hip_scale),  # Loaded plant
        (0.30,  -4.0 * hip_scale),  # Passing stance
        (0.46, -21.0 * hip_scale),  # Late stance
        (0.58, -26.0 * hip_scale),  # Toe-off push
        (0.74,  -6.0 * hip_scale + drag_extra),  # Drag / tuck
        (0.88,  17.0 * hip_scale),  # High swing forward
    ])

    # Knee / Hock pitch (deg): <0 tucks shin up-back (+Z), >0 straightens forward
    knee_x = _interp_keys_loop(u_leg, [
        (0.00,  -6.0),              # Ready extended for toe-first plant
        (0.14, -18.0),              # Weight compression cushion
        (0.30, -10.0),              # Passing stance support
        (0.48,  -4.0),              # Drive extension
        (0.60, -14.0),              # Toe-off release
        (0.74, -46.0 if not is_heavy_side else -34.0),  # Mid-swing tuck (lower drag on heavy side)
        (0.88, -26.0),              # Unfolding forward
    ])

    # Foot / Ankle pitch (deg): >0 points toes down (plantarflex / toe-first), <0 dorsiflexes during stance
    ankle_x = _interp_keys_loop(u_leg, [
        (0.00,  16.0),              # Toe-first landing, heel raised!
        (0.14,  -6.0),              # Absorbing weight while keeping digitigrade heel off ground
        (0.32,  -4.0),              # Stable mid-stance
        (0.48,  18.0),              # Toe-off push-off
        (0.62,  26.0 if is_heavy_side else 20.0),  # Trailing toe drag
        (0.78,   6.0),              # Clearing ground during swing
        (0.90,  14.0),              # Preparing toe-first touchdown
    ])

    return hip_x, knee_x, ankle_x


def make_biped_evaluators():
    """
    All 16 BIPED_BONES evaluated in exact 1:1 Roblox Pose.CFrame space:
      +X = Right, +Y = Up, +Z = Back (-Z = Forward)
    """

    def eval_idle(u: float):
        # Slow predatory breathing, uneven left-favored weight, target-locked cocked head,
        # rare isolated micro-twitch (NOT continuous whole-body shaking), asymmetric claw hang.
        a = u * math.pi * 2.0
        breath = math.sin(a)
        breath_lag = math.sin(a - 0.55)
        shift = math.sin(a - 0.25)

        # Rare isolated head twitch near u=0.68 with dead-still silence elsewhere
        twitch_env = _gauss_periodic(u, 0.68, 0.032)
        head_twitch_roll = twitch_env * math.sin((u - 0.68) * math.pi * 28.0) * 11.5
        head_twitch_yaw = twitch_env * math.cos((u - 0.68) * math.pi * 20.0) * 5.0

        # Subtle isolated left-claw finger twitch near u=0.28
        claw_twitch = _gauss_periodic(u, 0.28, 0.025) * 9.0

        pelvis_x = -0.14 + 0.05 * shift
        pelvis_y = -0.06 + 0.035 * breath

        return {
            "LowerTorso": ((-7.0 - 1.4 * breath, 4.5 + 1.5 * shift, -4.5 + 1.4 * shift), (pelvis_x, pelvis_y, 0.04)),
            "UpperTorso": ((-16.0 - 2.6 * breath_lag, -5.5 - 1.8 * shift, 5.0 - 1.2 * shift), (0.0, 0.0, 0.0)),
            # Head stays locked onto forward target while torso shifts, with subtle eerie cocked tilt
            "Head": ((21.0 + 2.8 * breath_lag, 1.5 + 0.8 * shift + head_twitch_yaw, 14.0 + 1.8 * shift + head_twitch_roll), (0.0, 0.0, 0.0)),
            "Tail": ((-14.0 - 3.5 * math.sin(a - 1.15), 9.0 * math.sin(a - 1.25), 2.5 * math.sin(a - 0.9)), (0.0, 0.0, 0.0)),
            # Left arm hangs lower, closer to ground; right arm slightly cocked higher
            "FL_UpperLeg": ((11.0 + 2.0 * breath_lag, 4.0, -9.0 - 1.5 * shift), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((18.0 + 2.5 * math.sin(a - 0.85), 0.0, -3.0), (0.0, 0.0, 0.0)),
            "FL_Foot": ((-10.0 + claw_twitch, 2.0, 6.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((17.0 + 2.2 * breath_lag, -6.0, 13.0 + 1.5 * shift), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((28.0 + 3.0 * math.sin(a - 0.95), 0.0, 4.0), (0.0, 0.0, 0.0)),
            "FR_Foot": ((-14.0 - 3.0 * math.sin(a - 1.2), -3.0, -8.0), (0.0, 0.0, 0.0)),
            # Uneven weight stance: left leg loaded slightly further forward, right leg braced slightly back
            "RL_UpperLeg": ((7.0 - 1.0 * breath, -3.0, -3.5), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((-13.0 + 1.5 * breath, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((6.0 - 0.8 * breath, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-5.0 + 1.0 * breath, 5.0, 4.5), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((-11.0 + 1.2 * breath, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((12.0 - 0.8 * breath, 0.0, -2.5), (0.0, 0.0, 0.0)),
        }

    def eval_walk(u: float):
        # Asymmetric predatory stalk (1.45s):
        # Left foot contacts at u=0.00; Right foot contacts at u=0.54 (deliberate 4% delay / limp).
        u_l = u % 1.0
        u_r = (u - 0.54) % 1.0

        rl_h, rl_k, rl_a = _eval_digitigrade_leg_walk(u_l, is_heavy_side=False)
        rr_h, rr_k, rr_a = _eval_digitigrade_leg_walk(u_r, is_heavy_side=True)

        # Pelvis shifts weight OVER the planted stance leg BEFORE the opposite foot lifts off
        pelvis_sway_x = _interp_keys_loop(u, [
            (0.00, -0.10),  # Left contact -> shifting left
            (0.16, -0.22),  # Full weight over Left before Right lifts
            (0.46, -0.06),  # Transferring toward Right
            (0.54,  0.08),  # Right contact (heavy side)
            (0.72,  0.25),  # Deeper lean over Right before Left lifts
            (0.92,  0.02),  # Shifting back toward Left
        ])

        # Small vertical weight-transfer dips (NOT symmetric bouncy sine bob)
        pelvis_y = _interp_keys_loop(u, [
            (0.00, -0.10),  # Left contact
            (0.14, -0.22),  # Left weight absorption
            (0.32, -0.05),  # Left passing rise
            (0.54, -0.14),  # Right contact (heavier drop)
            (0.68, -0.29),  # Right limp dip
            (0.86, -0.07),  # Right passing rise
        ])

        # Slight forward-back root surge matching push-off (root gait track!)
        pelvis_z = _interp_keys_loop(u, [
            (0.00,  0.05),
            (0.22, -0.04),
            (0.50, -0.08),
            (0.68,  0.06),
            (0.90, -0.05),
        ])

        pelvis_yaw = _interp_keys_loop(u, [
            (0.00,  9.0),
            (0.28,  2.0),
            (0.54, -10.0),
            (0.80, -1.0),
        ])
        pelvis_roll = -pelvis_sway_x * 26.0 - 2.0
        pelvis_pitch = -11.0 + 3.5 * math.sin(u * math.pi * 4.0 + 0.4)

        # Ribcage & shoulders follow pelvis with deliberate lag (0.12 cycle delay), staying hunched forward
        u_torso = (u - 0.12) % 1.0
        torso_yaw = -_interp_keys_loop(u_torso, [
            (0.00, 12.0),
            (0.28,  3.0),
            (0.54, -13.0),
            (0.80, -2.0),
        ])
        torso_pitch = -20.0 + 4.0 * math.sin(u_torso * math.pi * 4.0)
        torso_roll = -pelvis_roll * 0.65 + 4.0

        # Head maintains target lock (counter-rotating pelvis+torso yaw/pitch) + rare eerie twitch
        twitch_env = _gauss_periodic(u, 0.78, 0.026)
        head_twitch = twitch_env * math.sin((u - 0.78) * math.pi * 30.0) * 9.5
        head_pitch = -(pelvis_pitch + torso_pitch) * 0.88 - 2.0
        head_yaw = -(pelvis_yaw + torso_yaw) * 0.85 + head_twitch * 0.35
        head_roll = 16.0 - (pelvis_roll + torso_roll) * 0.45 + head_twitch

        # Non-pendulum scythe arms with staggered shoulder -> elbow -> wrist delay:
        # Left claw hangs LOW, scraping/dragging past the ground; Right claw hangs HIGHER, sweeping space.
        u_arm_l = (u - 0.08) % 1.0
        u_elb_l = (u - 0.18) % 1.0
        u_wrs_l = (u - 0.28) % 1.0

        fl_sh_x = _interp_keys_loop(u_arm_l, [
            (0.00,  6.0),
            (0.26, 20.0),   # Reaches low forward
            (0.56,  2.0),   # Scrapes / drags back
            (0.80, -8.0),   # Trailing behind hip
        ])
        fl_el_x = _interp_keys_loop(u_elb_l, [
            (0.00, 10.0),
            (0.28,  8.0),   # Extended long to graze ground
            (0.58, 16.0),   # Slight scrape bend
            (0.82, 24.0),   # Lifts off slightly on drag return
        ])
        fl_wr_x = _interp_keys_loop(u_wrs_l, [
            (0.00, -14.0),
            (0.32, -22.0),  # Claws angled down scraping floor
            (0.64,  -6.0),
            (0.86, -12.0),
        ])

        u_arm_r = (u - 0.14) % 1.0
        u_elb_r = (u - 0.24) % 1.0
        u_wrs_r = (u - 0.34) % 1.0

        fr_sh_x = _interp_keys_loop(u_arm_r, [
            (0.00, 26.0),   # Suspended higher, sweeping forward-outward
            (0.32, 10.0),
            (0.60, 32.0),
            (0.84, 18.0),
        ])
        fr_sh_z = _interp_keys_loop(u_arm_r, [
            (0.00, 18.0),
            (0.35, 11.0),
            (0.65, 24.0),   # Wide spatial sweep
            (0.88, 15.0),
        ])
        fr_el_x = _interp_keys_loop(u_elb_r, [
            (0.00, 34.0),
            (0.32, 26.0),
            (0.62, 42.0),
            (0.86, 30.0),
        ])
        fr_wr_x = _interp_keys_loop(u_wrs_r, [
            (0.00, -18.0),
            (0.36, -8.0),
            (0.68, -26.0),
            (0.90, -14.0),
        ])

        # Cable tail follows weight shift with heavy lag (0.24 cycle delay)
        u_tail = (u - 0.24) % 1.0
        tail_yaw = math.sin(u_tail * math.pi * 2.0) * 18.0 + 4.0 * math.sin(u_tail * math.pi * 4.0)
        tail_pitch = -18.0 - 6.0 * math.cos(u_tail * math.pi * 4.0)
        tail_roll = -math.cos(u_tail * math.pi * 2.0) * 8.0

        return {
            "LowerTorso": ((pelvis_pitch, pelvis_yaw, pelvis_roll), (pelvis_sway_x, pelvis_y, pelvis_z)),
            "UpperTorso": ((torso_pitch, torso_yaw, torso_roll), (0.0, 0.0, 0.0)),
            "Head": ((head_pitch, head_yaw, head_roll), (0.0, 0.0, 0.0)),
            "Tail": ((tail_pitch, tail_yaw, tail_roll), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((fl_sh_x, 5.0 - 6.0 * math.sin(u_arm_l * math.pi * 2.0), -11.0 - 4.0 * math.cos(u_arm_l * math.pi * 2.0)), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((fl_el_x, 0.0, -4.0), (0.0, 0.0, 0.0)),
            "FL_Foot": ((fl_wr_x, 3.0, 8.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((fr_sh_x, -8.0 + 7.0 * math.sin(u_arm_r * math.pi * 2.0), fr_sh_z), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((fr_el_x, 0.0, 5.0), (0.0, 0.0, 0.0)),
            "FR_Foot": ((fr_wr_x, -4.0, -10.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((rl_h, -3.0, -4.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((rl_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((rl_a, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((rr_h, 4.0, 5.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((rr_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((rr_a, 0.0, -2.5), (0.0, 0.0, 0.0)),
        }

    def eval_run(u: float):
        # True bipedal lurch-sprint (NOT sped-up Walk!):
        # Deep predatory forward lean, explosive long digitigrade strides, forward-reaching claws.
        u_l = u % 1.0
        u_r = (u - 0.52) % 1.0  # slight predatory asymmetry retained at sprint

        def sprint_leg(ul: float):
            hx = _interp_keys_loop(ul, [
                (0.00,  36.0),  # Aggressive forward contact reach
                (0.18,   4.0),  # Mid-stance drive
                (0.38, -36.0),  # Explosive rear push-off
                (0.55, -24.0),  # Airborne drive trail
                (0.75,  20.0),  # High knee drive forward
                (0.90,  38.0),  # Pre-landing reach
            ])
            kx = _interp_keys_loop(ul, [
                (0.00, -12.0),
                (0.16, -28.0),  # Impact absorption
                (0.38,  -6.0),  # Full rear thrust extension
                (0.62, -62.0),  # Tight high-speed hock tuck
                (0.84, -22.0),  # Unfolding to strike
            ])
            ax = _interp_keys_loop(ul, [
                (0.00,  20.0),  # Toe-first strike
                (0.18, -10.0),  # Spring load
                (0.38,  28.0),  # Explosive toe-off
                (0.65,  14.0),  # Tucked toe
                (0.88,  18.0),
            ])
            return hx, kx, ax

        rl_h, rl_k, rl_a = sprint_leg(u_l)
        rr_h, rr_k, rr_a = sprint_leg(u_r)

        p = u * math.pi * 2.0
        p2 = p * 2.0
        pelvis_y = -0.34 + 0.24 * math.sin(p2 - 0.65)
        pelvis_x = 0.14 * math.cos(p)
        pelvis_z = -0.14 * math.sin(p2)
        pelvis_pitch = -18.0 - 4.0 * math.sin(p2)
        pelvis_yaw = 13.0 * math.sin(p)
        pelvis_roll = -7.0 * math.cos(p)

        # Lagged hunched ribcage counter-twists violently for stride power
        p_t = p - 0.55
        torso_pitch = -26.0 - 4.5 * math.sin(p2 - 0.4)
        torso_yaw = -19.0 * math.sin(p_t)
        torso_roll = 6.0 * math.cos(p_t)

        # Predator head stays level and locked on prey
        head_pitch = -(pelvis_pitch + torso_pitch) * 0.92 + 2.0
        head_yaw = -(pelvis_yaw + torso_yaw) * 0.88
        head_roll = 8.0 - (pelvis_roll + torso_roll) * 0.5

        # Both 7-stud claw arms pump & reach far forward like scythes hunting prey
        p_al = p + math.pi - 0.35
        p_ar = p - 0.35
        fl_sh_x = 42.0 + 26.0 * math.sin(p_al)
        fl_el_x = 24.0 + 18.0 * max(0.0, math.sin(p_al - 0.45))
        fl_wr_x = -16.0 - 14.0 * math.sin(p_al - 0.85)

        fr_sh_x = 42.0 + 26.0 * math.sin(p_ar)
        fr_el_x = 24.0 + 18.0 * max(0.0, math.sin(p_ar - 0.45))
        fr_wr_x = -16.0 - 14.0 * math.sin(p_ar - 0.85)

        tail_yaw = 24.0 * math.sin(p - 1.2)
        tail_pitch = -28.0 + 8.0 * math.sin(p2 - 0.9)

        return {
            "LowerTorso": ((pelvis_pitch, pelvis_yaw, pelvis_roll), (pelvis_x, pelvis_y, pelvis_z)),
            "UpperTorso": ((torso_pitch, torso_yaw, torso_roll), (0.0, 0.0, 0.0)),
            "Head": ((head_pitch, head_yaw, head_roll), (0.0, 0.0, 0.0)),
            "Tail": ((tail_pitch, tail_yaw, -6.0 * math.cos(p - 1.1)), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((fl_sh_x, -10.0, -22.0 - 6.0 * math.cos(p_al)), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((fl_el_x, 0.0, -6.0), (0.0, 0.0, 0.0)),
            "FL_Foot": ((fl_wr_x, 5.0, 10.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((fr_sh_x, 10.0, 22.0 + 6.0 * math.cos(p_ar)), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((fr_el_x, 0.0, 6.0), (0.0, 0.0, 0.0)),
            "FR_Foot": ((fr_wr_x, -5.0, -10.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((rl_h, -3.0, -4.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((rl_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((rl_a, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((rr_h, 3.0, 4.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((rr_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((rr_a, 0.0, -2.0), (0.0, 0.0, 0.0)),
        }

    def eval_turn(u: float, sign: float):
        # Head inspects target first -> torso/pelvis follow -> digitigrade legs take corrective pivot step.
        # sign = +1.0 (TurnL / CCW), -1.0 (TurnR / CW).
        head_lead = _interp_keys_loop(u, [
            (0.00, 0.45),
            (0.24, 1.00),  # Head snaps toward turn target FIRST
            (0.65, 0.85),
            (0.88, 0.50),
        ])
        torso_follow = _interp_keys_loop(u, [
            (0.00, 0.25),
            (0.18, 0.35),
            (0.52, 1.00),  # Torso follows head
            (0.85, 0.40),
        ])
        pelvis_follow = _interp_keys_loop(u, [
            (0.00, 0.15),
            (0.28, 0.20),
            (0.64, 0.95),  # Pelvis catches up after torso
            (0.92, 0.25),
        ])

        # Corrective pivot steps: outside leg lifts first, then inside leg plants
        step_a = _gauss_periodic(u, 0.56, 0.13)
        step_b = _gauss_periodic(u, 0.82, 0.12)
        if sign > 0:
            lift_l, lift_r = step_b, step_a
        else:
            lift_l, lift_r = step_a, step_b

        pelvis_y = -0.14 - 0.08 * (step_a + step_b)
        pelvis_x = -0.14 * sign * (step_a - step_b)

        return {
            "LowerTorso": ((-9.0, 14.0 * sign * pelvis_follow, -5.0 * sign * torso_follow), (pelvis_x, pelvis_y, 0.0)),
            "UpperTorso": ((-17.0, 18.0 * sign * torso_follow, -3.5 * sign * torso_follow), (0.0, 0.0, 0.0)),
            "Head": ((22.0, 24.0 * sign * head_lead, 12.0 * sign * head_lead), (0.0, 0.0, 0.0)),
            "Tail": ((-16.0, -24.0 * sign * pelvis_follow, 6.0 * sign), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((16.0 - 10.0 * sign * torso_follow, 6.0 * sign, -14.0 - 6.0 * step_a), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((24.0 + 10.0 * step_a, 0.0, -4.0), (0.0, 0.0, 0.0)),
            "FL_Foot": ((-14.0, 0.0, 6.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((16.0 + 10.0 * sign * torso_follow, 6.0 * sign, 14.0 + 6.0 * step_b), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((24.0 + 10.0 * step_b, 0.0, 4.0), (0.0, 0.0, 0.0)),
            "FR_Foot": ((-14.0, 0.0, -6.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((6.0 + 22.0 * lift_l, 12.0 * sign * lift_l, -4.0 - 6.0 * lift_l), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((-14.0 - 34.0 * lift_l, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((8.0 + 16.0 * lift_l, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((6.0 + 22.0 * lift_r, 12.0 * sign * lift_r, 4.0 + 6.0 * lift_r), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((-14.0 - 34.0 * lift_r, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((8.0 + 16.0 * lift_r, 0.0, -2.0), (0.0, 0.0, 0.0)),
        }

    def eval_attack1(u: float):
        """
        Attack1 (0.96s): Snappy 2-Hit Alternating Scythe-Rake Combo (Zero dead pause!).
          0.00 - 0.18 : Compact Coil (RakeWindup) — torso twists left, Left scythe cocks wide
          0.18 - 0.46 : HIT 1 Left Scythe Cross-Sweep (RakeSlashLeft) — violent torso whip right, Right claw simultaneously cocks!
          0.46 - 0.56 : Instant Tight Chain
          0.56 - 0.84 : HIT 2 Right Scythe Cleave (RakeSlashRight) — crushing cross-body slash left + forward lunge step
          0.84 - 1.00 : Predatory Recovery
        """
        if u < 0.18:
            e = _ease_out_cubic(u / 0.18)
            pelvis_y, pelvis_z = -0.18 * e, 0.28 * e
            pelvis_pitch, pelvis_yaw, pelvis_roll = -8.0, 14.0 * e, -4.0 * e
            torso_pitch, torso_yaw, torso_roll = -10.0 + 14.0 * e, 28.0 * e, -6.0 * e
            head_pitch, head_yaw, head_roll = 18.0 - 8.0 * e, -26.0 * e, 10.0 * e
            fl_sh = (14.0 + 54.0 * e, 24.0 * e, -12.0 - 36.0 * e)
            fl_el = (22.0 + 16.0 * e, 0.0, -8.0 * e)
            fl_wr = (-12.0 - 16.0 * e, 0.0, 10.0 * e)
            fr_sh = (16.0 - 34.0 * e, -14.0 * e, 14.0 + 18.0 * e)
            fr_el = (26.0 + 22.0 * e, 0.0, 8.0 * e)
            fr_wr = (-14.0, 0.0, -8.0)
            rl_h, rl_k, rl_a = 14.0 * e, -24.0 * e, 10.0 * e
            rr_h, rr_k, rr_a = -16.0 * e, -10.0, 14.0 * e
        elif u < 0.46:
            s = _ease_in_out_cubic((u - 0.18) / 0.28)
            pelvis_y = _lerp(-0.18, -0.34, s)
            pelvis_z = _lerp(0.28, -0.45, s)
            pelvis_pitch = _lerp(-8.0, -18.0, s)
            pelvis_yaw = _lerp(14.0, -24.0, s)
            pelvis_roll = _lerp(-4.0, 8.0, s)
            torso_pitch = _lerp(4.0, -28.0, s)
            torso_yaw = _lerp(28.0, -44.0, s)
            torso_roll = _lerp(-6.0, 12.0, s)
            head_pitch = _lerp(10.0, 32.0, s)
            head_yaw = _lerp(-26.0, 38.0, s)
            head_roll = _lerp(10.0, -8.0, s)
            # Left arm scythes violently across chest (+X/inward sweep, forearm whips straight)
            fl_sh = (_lerp(68.0, 42.0, s), _lerp(24.0, -44.0, s), _lerp(-48.0, 36.0, s))
            fl_el = (_lerp(38.0, 12.0, s), 0.0, _lerp(-8.0, 10.0, s))
            fl_wr = (_lerp(-28.0, 18.0, s), 0.0, _lerp(10.0, 18.0, s))
            # Right arm simultaneously coils high & wide for Hit 2 (zero dead pause!)
            fr_sh = (_lerp(-18.0, 74.0, s), _lerp(-14.0, -28.0, s), _lerp(32.0, 52.0, s))
            fr_el = (_lerp(48.0, 34.0, s), 0.0, _lerp(8.0, 12.0, s))
            fr_wr = (_lerp(-14.0, -26.0, s), 0.0, -12.0)
            rl_h, rl_k, rl_a = _lerp(14.0, 32.0, s), _lerp(-24.0, -30.0, s), _lerp(10.0, 8.0, s)
            rr_h, rr_k, rr_a = _lerp(-16.0, -26.0, s), _lerp(-10.0, -8.0, s), _lerp(14.0, 22.0, s)
        elif u < 0.56:
            # Tight spring-loaded chain beat
            c = _smoothstep((u - 0.46) / 0.10)
            pelvis_y, pelvis_z = -0.34, -0.45
            pelvis_pitch, pelvis_yaw, pelvis_roll = -18.0, _lerp(-24.0, -28.0, c), 8.0
            torso_pitch, torso_yaw, torso_roll = -24.0, _lerp(-44.0, -48.0, c), 10.0
            head_pitch, head_yaw, head_roll = 30.0, 40.0, -8.0
            fl_sh = (_lerp(42.0, 10.0, c), _lerp(-44.0, -24.0, c), _lerp(36.0, -22.0, c))
            fl_el = (_lerp(12.0, 24.0, c), 0.0, 0.0)
            fl_wr = (8.0, 0.0, 10.0)
            fr_sh = (78.0, -30.0, 56.0)
            fr_el = (36.0, 0.0, 12.0)
            fr_wr = (-28.0, 0.0, -14.0)
            rl_h, rl_k, rl_a = 30.0, -28.0, 8.0
            rr_h, rr_k, rr_a = _lerp(-26.0, -4.0, c), _lerp(-8.0, -34.0, c), 18.0
        elif u < 0.84:
            s = _ease_in_out_cubic((u - 0.56) / 0.28)
            pelvis_y = _lerp(-0.34, -0.38, s)
            pelvis_z = _lerp(-0.45, -0.78, s)
            pelvis_pitch = _lerp(-18.0, -22.0, s)
            pelvis_yaw = _lerp(-28.0, 26.0, s)
            pelvis_roll = _lerp(8.0, -10.0, s)
            torso_pitch = _lerp(-24.0, -32.0, s)
            torso_yaw = _lerp(-48.0, 46.0, s)
            torso_roll = _lerp(10.0, -14.0, s)
            head_pitch = _lerp(30.0, 36.0, s)
            head_yaw = _lerp(40.0, -42.0, s)
            head_roll = _lerp(-8.0, 12.0, s)
            # Left arm whips back wide for counterbalance
            fl_sh = (_lerp(10.0, -28.0, s), _lerp(-24.0, 18.0, s), _lerp(-22.0, -38.0, s))
            fl_el = (_lerp(24.0, 32.0, s), 0.0, -6.0)
            fl_wr = (-12.0, 0.0, 8.0)
            # Right arm cleaves brutally across center-left
            fr_sh = (_lerp(78.0, 46.0, s), _lerp(-30.0, 46.0, s), _lerp(56.0, -38.0, s))
            fr_el = (_lerp(36.0, 10.0, s), 0.0, _lerp(12.0, -10.0, s))
            fr_wr = (_lerp(-28.0, 22.0, s), 0.0, _lerp(-14.0, -20.0, s))
            rl_h, rl_k, rl_a = _lerp(30.0, -22.0, s), _lerp(-28.0, -10.0, s), _lerp(8.0, 20.0, s)
            rr_h, rr_k, rr_a = _lerp(-4.0, 34.0, s), _lerp(-34.0, -28.0, s), _lerp(18.0, 8.0, s)
        else:
            r = _smoothstep((u - 0.84) / 0.16)
            pelvis_y, pelvis_z = _lerp(-0.38, -0.06, r), _lerp(-0.78, 0.04, r)
            pelvis_pitch, pelvis_yaw, pelvis_roll = _lerp(-22.0, -7.0, r), _lerp(26.0, 4.5, r), _lerp(-10.0, -4.5, r)
            torso_pitch, torso_yaw, torso_roll = _lerp(-32.0, -16.0, r), _lerp(46.0, -5.5, r), _lerp(-14.0, 5.0, r)
            head_pitch, head_yaw, head_roll = _lerp(36.0, 21.0, r), _lerp(-42.0, 1.5, r), _lerp(12.0, 14.0, r)
            fl_sh = (_lerp(-28.0, 11.0, r), _lerp(18.0, 4.0, r), _lerp(-38.0, -9.0, r))
            fl_el = (_lerp(32.0, 18.0, r), 0.0, -3.0)
            fl_wr = (_lerp(-12.0, -10.0, r), 0.0, 6.0)
            fr_sh = (_lerp(46.0, 17.0, r), _lerp(46.0, -6.0, r), _lerp(-38.0, 13.0, r))
            fr_el = (_lerp(10.0, 28.0, r), 0.0, 4.0)
            fr_wr = (_lerp(22.0, -14.0, r), 0.0, -8.0)
            rl_h, rl_k, rl_a = _lerp(-22.0, 7.0, r), _lerp(-10.0, -13.0, r), _lerp(20.0, 6.0, r)
            rr_h, rr_k, rr_a = _lerp(34.0, -5.0, r), _lerp(-28.0, -11.0, r), _lerp(8.0, 12.0, r)

        tail_yaw = -torso_yaw * 0.72
        return {
            "LowerTorso": ((pelvis_pitch, pelvis_yaw, pelvis_roll), (0.0, pelvis_y, pelvis_z)),
            "UpperTorso": ((torso_pitch, torso_yaw, torso_roll), (0.0, 0.0, 0.0)),
            "Head": ((head_pitch, head_yaw, head_roll), (0.0, 0.0, 0.0)),
            "Tail": ((-18.0, tail_yaw, -pelvis_roll * 0.6), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": (fl_sh, (0.0, 0.0, 0.0)),
            "FL_LowerLeg": (fl_el, (0.0, 0.0, 0.0)),
            "FL_Foot": (fl_wr, (0.0, 0.0, 0.0)),
            "FR_UpperLeg": (fr_sh, (0.0, 0.0, 0.0)),
            "FR_LowerLeg": (fr_el, (0.0, 0.0, 0.0)),
            "FR_Foot": (fr_wr, (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((rl_h, -3.0, -4.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((rl_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((rl_a, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((rr_h, 4.0, 4.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((rr_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((rr_a, 0.0, -2.0), (0.0, 0.0, 0.0)),
        }

    def eval_attack2(u: float):
        """
        Attack2 (0.92s): High-Momentum Aggro Shriek Roar (ShriekRoar).
          0.00 - 0.24 : Violent Low Coil & Stomp Brace (compresses down -0.68 studs, draws claws inward)
          0.24 - 0.42 : Explosive Thoracic Whip Upward (+0.34 studs peak, chest arches back, skull skyward, arms flung wide)
          0.42 - 0.74 : Sustained Sonic Shriek Tremor (high-freq vocal vibration across skull, shoulders, claws)
          0.74 - 1.00 : Snappy Predatory Settle back into hunch
        """
        if u < 0.24:
            e = _ease_in_out_cubic(u / 0.24)
            pelvis_y, pelvis_z = _lerp(-0.06, -0.68, e), _lerp(0.04, 0.22, e)
            pelvis_pitch = _lerp(-7.0, -22.0, e)
            torso_pitch = _lerp(-16.0, -34.0, e)
            head_pitch = _lerp(21.0, -14.0, e)
            head_roll = _lerp(14.0, 0.0, e)
            arm_x, arm_z, elb_x, wr_x = _lerp(14.0, 34.0, e), _lerp(12.0, -16.0, e), _lerp(22.0, 56.0, e), _lerp(-12.0, 14.0, e)
            leg_h, leg_k, leg_a = _lerp(4.0, 32.0, e), _lerp(-12.0, -48.0, e), _lerp(8.0, 22.0, e)
            vib = 0.0
        elif u < 0.42:
            w = _ease_out_cubic((u - 0.24) / 0.18)
            pelvis_y, pelvis_z = _lerp(-0.68, 0.34, w), _lerp(0.22, -0.24, w)
            pelvis_pitch = _lerp(-22.0, 14.0, w)
            torso_pitch = _lerp(-34.0, 34.0, w)
            head_pitch = _lerp(-14.0, 46.0, w)
            head_roll = 0.0
            arm_x = _lerp(34.0, -24.0, w)
            arm_z = _lerp(-16.0, 64.0, w)
            elb_x = _lerp(56.0, 18.0, w)
            wr_x = _lerp(14.0, -30.0, w)
            leg_h, leg_k, leg_a = _lerp(32.0, -8.0, w), _lerp(-48.0, -6.0, w), _lerp(22.0, 12.0, w)
            vib = math.sin(u * math.pi * 38.0) * 3.0 * w
        elif u < 0.74:
            t = (u - 0.42) / 0.32
            vib = math.sin(t * math.pi * 16.0) * (5.2 * (1.0 - 0.35 * t))
            pelvis_y, pelvis_z = 0.34 - 0.12 * t, -0.24 + 0.08 * t
            pelvis_pitch = 14.0 - 4.0 * t
            torso_pitch = 34.0 - 6.0 * t + vib * 0.55
            head_pitch = 46.0 - 4.0 * t + vib * 1.15
            head_roll = vib * 1.4
            arm_x = -24.0 + 4.0 * t
            arm_z = 64.0 + vib * 0.9
            elb_x = 18.0 + vib * 0.8
            wr_x = -30.0 - vib * 1.2
            leg_h, leg_k, leg_a = -8.0, -8.0, 12.0
        else:
            r = _smoothstep((u - 0.74) / 0.26)
            pelvis_y, pelvis_z = _lerp(0.22, -0.06, r), _lerp(-0.16, 0.04, r)
            pelvis_pitch = _lerp(10.0, -7.0, r)
            torso_pitch = _lerp(28.0, -16.0, r)
            head_pitch = _lerp(42.0, 21.0, r)
            head_roll = _lerp(0.0, 14.0, r)
            arm_x = _lerp(-20.0, 14.0, r)
            arm_z = _lerp(64.0, 11.0, r)
            elb_x = _lerp(18.0, 23.0, r)
            wr_x = _lerp(-30.0, -12.0, r)
            leg_h, leg_k, leg_a = _lerp(-8.0, 2.0, r), _lerp(-8.0, -12.0, r), _lerp(12.0, 8.0, r)
            vib = 0.0

        return {
            "LowerTorso": ((pelvis_pitch, vib * 0.4, 0.0), (0.0, pelvis_y, pelvis_z)),
            "UpperTorso": ((torso_pitch, vib * 0.7, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((head_pitch, vib * 1.1, head_roll), (0.0, 0.0, 0.0)),
            "Tail": ((-28.0 - pelvis_pitch * 0.7, vib * 2.2, 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((arm_x, 14.0, -arm_z), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((elb_x, 0.0, -10.0), (0.0, 0.0, 0.0)),
            "FL_Foot": ((wr_x, 0.0, 14.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((arm_x, -14.0, arm_z), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((elb_x, 0.0, 10.0), (0.0, 0.0, 0.0)),
            "FR_Foot": ((wr_x, 0.0, -14.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((leg_h, -6.0, -8.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((leg_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((leg_a, 0.0, 4.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((leg_h, 6.0, 8.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((leg_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((leg_a, 0.0, -4.0), (0.0, 0.0, 0.0)),
        }

    def eval_attack3(u: float):
        """
        Attack3 (0.95s): Bipedal Compression Pounce (PounceCrawlWindup -> PounceAirborne -> PounceSlam).
          0.00 - 0.28 : Deep bipedal crouch compression, rear digitigrade springs loaded
          0.28 - 0.64 : Explosive rear leg push -> Airborne predatory reach with both 7-stud claws overhead
          0.64 - 0.80 : Heavy Double-Claw Ground Slam impact & compression
          0.80 - 1.00 : Readable recovery rising back onto digitigrade legs
        """
        if u < 0.28:
            e = _ease_in_out_cubic(u / 0.28)
            pelvis_y, pelvis_z = _lerp(-0.06, -1.18, e), _lerp(0.04, 0.45, e)
            pelvis_pitch = _lerp(-7.0, -24.0, e)
            torso_pitch = _lerp(-16.0, -34.0, e)
            head_pitch = _lerp(21.0, 44.0, e)
            arm_x, arm_z, elb_x, wr_x = _lerp(14.0, 48.0, e), _lerp(12.0, 18.0, e), _lerp(22.0, 26.0, e), _lerp(-12.0, -18.0, e)
            leg_h, leg_k, leg_a = _lerp(2.0, 46.0, e), _lerp(-12.0, -64.0, e), _lerp(8.0, 32.0, e)
        elif u < 0.64:
            a = (u - 0.28) / 0.36
            arc = math.sin(a * math.pi)
            pelvis_y = _lerp(-1.18, -0.20, a) + 0.95 * arc
            pelvis_z = _lerp(0.45, -0.65, a)
            pelvis_pitch = _lerp(-24.0, -14.0, a) + 18.0 * arc
            torso_pitch = _lerp(-34.0, -18.0, a) + 28.0 * arc
            head_pitch = _lerp(44.0, 10.0, a)
            # Both long claw arms whip overhead then reach forward for the slam!
            arm_x = _lerp(48.0, 96.0, _ease_out_cubic(min(1.0, a * 1.4)))
            arm_z = 26.0 + 14.0 * arc
            elb_x = 18.0 + 12.0 * (1.0 - a)
            wr_x = 16.0 * a
            # Rear digitigrade legs thrust violently behind body
            leg_h = _lerp(46.0, -38.0, _ease_out_cubic(a))
            leg_k = _lerp(-64.0, -16.0, _ease_out_cubic(a))
            leg_a = _lerp(32.0, 34.0, a)
        elif u < 0.80:
            s = _ease_out_cubic((u - 0.64) / 0.16)
            pelvis_y = _lerp(-0.20, -0.92, s)
            pelvis_z = _lerp(-0.65, -0.42, s)
            pelvis_pitch = _lerp(-14.0, -24.0, s)
            torso_pitch = _lerp(-18.0, -36.0, s)
            head_pitch = _lerp(10.0, 30.0, s)
            arm_x = _lerp(96.0, 42.0, s)
            arm_z = _lerp(26.0, 14.0, s)
            elb_x = _lerp(18.0, 14.0, s)
            wr_x = _lerp(16.0, -22.0, s)
            leg_h = _lerp(-38.0, 36.0, s)
            leg_k = _lerp(-16.0, -52.0, s)
            leg_a = _lerp(34.0, 22.0, s)
        else:
            r = _smoothstep((u - 0.80) / 0.20)
            pelvis_y = _lerp(-0.92, -0.06, r)
            pelvis_z = _lerp(-0.42, 0.04, r)
            pelvis_pitch = _lerp(-24.0, -7.0, r)
            torso_pitch = _lerp(-36.0, -16.0, r)
            head_pitch = _lerp(30.0, 21.0, r)
            arm_x = _lerp(42.0, 14.0, r)
            arm_z = _lerp(14.0, 11.0, r)
            elb_x = _lerp(14.0, 23.0, r)
            wr_x = _lerp(-22.0, -12.0, r)
            leg_h = _lerp(36.0, 2.0, r)
            leg_k = _lerp(-52.0, -12.0, r)
            leg_a = _lerp(22.0, 8.0, r)

        return {
            "LowerTorso": ((pelvis_pitch, 0.0, 0.0), (0.0, pelvis_y, pelvis_z)),
            "UpperTorso": ((torso_pitch, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((head_pitch, 0.0, 10.0), (0.0, 0.0, 0.0)),
            "Tail": ((-34.0 - pelvis_pitch * 0.5, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((arm_x, 8.0, -arm_z), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((elb_x, 0.0, -4.0), (0.0, 0.0, 0.0)),
            "FL_Foot": ((wr_x, 0.0, 8.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((arm_x, -8.0, arm_z), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((elb_x, 0.0, 4.0), (0.0, 0.0, 0.0)),
            "FR_Foot": ((wr_x, 0.0, -8.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((leg_h, -4.0, -6.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((leg_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((leg_a, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((leg_h, 4.0, 6.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((leg_k, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((leg_a, 0.0, -2.0), (0.0, 0.0, 0.0)),
        }

    def eval_stagger(u: float):
        """
        Stagger (0.68s): Tall bipedal frame loses balance backward/sideways,
        long arms flail outward seeking balance, digitigrade legs take a wide recovery step.
        """
        impact = math.sin(min(1.0, u / 0.55) * math.pi) if u < 0.55 else 0.0
        wobble = math.sin(u * math.pi * 3.0) * (1.0 - u)
        step_rec = math.sin(_clamp((u - 0.28) / 0.52, 0.0, 1.0) * math.pi)

        pelvis_y = -0.32 * impact - 0.14 * step_rec
        pelvis_x = 0.28 * impact + 0.14 * wobble
        pelvis_z = 0.52 * impact
        pelvis_pitch = -7.0 + 24.0 * impact
        pelvis_yaw = -16.0 * impact + 10.0 * wobble
        pelvis_roll = 14.0 * impact + 9.0 * wobble

        torso_pitch = -16.0 + 26.0 * impact - 8.0 * step_rec
        torso_yaw = 18.0 * impact - 12.0 * wobble
        torso_roll = 12.0 * impact

        head_pitch = 20.0 + 26.0 * impact
        head_yaw = -24.0 * impact + 14.0 * wobble
        head_roll = 14.0 - 28.0 * impact

        return {
            "LowerTorso": ((pelvis_pitch, pelvis_yaw, pelvis_roll), (pelvis_x, pelvis_y, pelvis_z)),
            "UpperTorso": ((torso_pitch, torso_yaw, torso_roll), (0.0, 0.0, 0.0)),
            "Head": ((head_pitch, head_yaw, head_roll), (0.0, 0.0, 0.0)),
            "Tail": ((-10.0 + 28.0 * impact, -32.0 * impact, 14.0 * wobble), (0.0, 0.0, 0.0)),
            # Long arms fling wide trying to catch balance
            "FL_UpperLeg": ((24.0 * impact + 12.0, 12.0 * impact, -12.0 - 52.0 * impact), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((22.0 + 28.0 * impact, 0.0, -14.0 * impact), (0.0, 0.0, 0.0)),
            "FL_Foot": ((-14.0 - 20.0 * impact, 0.0, 16.0 * impact), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((16.0 - 14.0 * impact, -16.0 * impact, 14.0 + 46.0 * impact), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((26.0 + 18.0 * impact, 0.0, 12.0 * impact), (0.0, 0.0, 0.0)),
            "FR_Foot": ((-14.0 + 18.0 * impact, 0.0, -14.0 * impact), (0.0, 0.0, 0.0)),
            # Right digitigrade leg steps wide back-outward to catch weight
            "RL_UpperLeg": ((12.0 + 16.0 * impact, -4.0, -6.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((-16.0 - 22.0 * impact, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((10.0 + 10.0 * impact, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-6.0 - 24.0 * step_rec, 14.0 * step_rec, 6.0 + 14.0 * step_rec), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((-12.0 - 38.0 * step_rec, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((10.0 + 22.0 * step_rec, 0.0, -6.0 * step_rec), (0.0, 0.0, 0.0)),
        }

    def eval_spit(u: float):
        """
        Spit (0.88s, optional dedicated clip for BileMortarWindup):
          0.00 - 0.34 : Brace & Sac Compression (draws back, chest swells, claws grip air)
          0.34 - 0.52 : Peristaltic Abdominal Heave (double-wave convulsion)
          0.52 - 0.72 : Violent Forward Whip & 3-Glob Mortar Volley Snap!
          0.72 - 1.00 : Recoil & Predatory Recovery
        """
        if u < 0.34:
            e = _ease_in_out_cubic(u / 0.34)
            pelvis_y, pelvis_z = _lerp(-0.06, -0.44, e), _lerp(0.04, 0.42, e)
            pelvis_pitch = _lerp(-7.0, 12.0, e)
            torso_pitch = _lerp(-16.0, 24.0, e)
            head_pitch = _lerp(21.0, 32.0, e)
            arm_x, arm_z, elb_x = _lerp(14.0, -14.0, e), _lerp(12.0, 38.0, e), _lerp(22.0, 44.0, e)
        elif u < 0.52:
            h = (u - 0.34) / 0.18
            conv = math.sin(h * math.pi * 2.5)
            pelvis_y, pelvis_z = -0.44 - 0.10 * conv, 0.42 + 0.12 * h
            pelvis_pitch = 12.0 + 6.0 * conv
            torso_pitch = 24.0 + 10.0 * conv
            head_pitch = 32.0 - 8.0 * conv
            arm_x, arm_z, elb_x = -14.0 - 6.0 * conv, 38.0 + 8.0 * h, 44.0 + 10.0 * conv
        elif u < 0.72:
            v = _ease_out_cubic((u - 0.52) / 0.20)
            # Violent forward catapult snap!
            pelvis_y, pelvis_z = _lerp(-0.44, -0.18, v), _lerp(0.54, -0.58, v)
            pelvis_pitch = _lerp(18.0, -22.0, v)
            torso_pitch = _lerp(34.0, -40.0, v)
            head_pitch = _lerp(24.0, -24.0, v)
            arm_x, arm_z, elb_x = _lerp(-20.0, 44.0, v), _lerp(46.0, 26.0, v), _lerp(54.0, 14.0, v)
        else:
            r = _smoothstep((u - 0.72) / 0.28)
            pelvis_y, pelvis_z = _lerp(-0.18, -0.06, r), _lerp(-0.58, 0.04, r)
            pelvis_pitch = _lerp(-22.0, -7.0, r)
            torso_pitch = _lerp(-40.0, -16.0, r)
            head_pitch = _lerp(-24.0, 21.0, r)
            arm_x, arm_z, elb_x = _lerp(44.0, 14.0, r), _lerp(26.0, 11.0, r), _lerp(14.0, 23.0, r)

        return {
            "LowerTorso": ((pelvis_pitch, 0.0, 0.0), (0.0, pelvis_y, pelvis_z)),
            "UpperTorso": ((torso_pitch, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "Head": ((head_pitch, 0.0, 8.0), (0.0, 0.0, 0.0)),
            "Tail": ((-24.0 - torso_pitch * 0.4, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((arm_x, 10.0, -arm_z), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((elb_x, 0.0, -6.0), (0.0, 0.0, 0.0)),
            "FL_Foot": ((-18.0, 0.0, 8.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((arm_x, -10.0, arm_z), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((elb_x, 0.0, 6.0), (0.0, 0.0, 0.0)),
            "FR_Foot": ((-18.0, 0.0, -8.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((18.0, -4.0, -6.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((-28.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((12.0, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-10.0, 6.0, 6.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((-16.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((16.0, 0.0, -2.0), (0.0, 0.0, 0.0)),
        }

    def eval_tail_lash(u: float):
        """
        TailLash (0.64s, optional dedicated clip for WireLashWindup / WireLashSpin):
          0.00 - 0.36 : Coils torso & cable-tail right
          0.36 - 0.70 : Explosive 180-deg anti-flank whip across rear arc
          0.70 - 1.00 : Recovery
        """
        if u < 0.36:
            e = _ease_in_out_cubic(u / 0.36)
            py, ty, tail_y, tail_p = -18.0 * e, -28.0 * e, -58.0 * e, 24.0 * e
        elif u < 0.70:
            s = _ease_out_cubic((u - 0.36) / 0.34)
            py = _lerp(-18.0, 32.0, s)
            ty = _lerp(-28.0, 48.0, s)
            tail_y = _lerp(-58.0, 82.0, s)
            tail_p = _lerp(24.0, 12.0, s)
        else:
            r = _smoothstep((u - 0.70) / 0.30)
            py = _lerp(32.0, 4.5, r)
            ty = _lerp(48.0, -5.5, r)
            tail_y = _lerp(82.0, 0.0, r)
            tail_p = _lerp(12.0, -14.0, r)

        return {
            "LowerTorso": ((-12.0, py, -4.0), (0.0, -0.18, 0.0)),
            "UpperTorso": ((-18.0, ty, 5.0), (0.0, 0.0, 0.0)),
            "Head": ((20.0, -ty * 0.55, 10.0), (0.0, 0.0, 0.0)),
            "Tail": ((tail_p, tail_y, 14.0), (0.0, 0.0, 0.0)),
            "FL_UpperLeg": ((22.0, 8.0, -34.0), (0.0, 0.0, 0.0)),
            "FL_LowerLeg": ((20.0, 0.0, -6.0), (0.0, 0.0, 0.0)),
            "FL_Foot": ((-12.0, 0.0, 8.0), (0.0, 0.0, 0.0)),
            "FR_UpperLeg": ((-14.0, -8.0, 34.0), (0.0, 0.0, 0.0)),
            "FR_LowerLeg": ((26.0, 0.0, 6.0), (0.0, 0.0, 0.0)),
            "FR_Foot": ((-12.0, 0.0, -8.0), (0.0, 0.0, 0.0)),
            "RL_UpperLeg": ((10.0, -4.0, -5.0), (0.0, 0.0, 0.0)),
            "RL_LowerLeg": ((-18.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RL_Foot": ((10.0, 0.0, 2.0), (0.0, 0.0, 0.0)),
            "RR_UpperLeg": ((-6.0, 4.0, 5.0), (0.0, 0.0, 0.0)),
            "RR_LowerLeg": ((-16.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
            "RR_Foot": ((12.0, 0.0, -2.0), (0.0, 0.0, 0.0)),
        }

    return [
        ("Idle", 2.40, True, 1, eval_idle),
        ("Walk", 1.45, True, 1, eval_walk),
        ("Run", 0.72, True, 1, eval_run),
        ("TurnL", 0.68, True, 1, lambda u: eval_turn(u, 1.0)),
        ("TurnR", 0.68, True, 1, lambda u: eval_turn(u, -1.0)),
        ("Attack1", 0.96, False, 4, eval_attack1),
        ("Attack2", 0.92, False, 4, eval_attack2),
        ("Attack3", 0.95, False, 4, eval_attack3),
        ("Stagger", 0.68, False, 4, eval_stagger),
        ("Spit", 0.88, False, 4, eval_spit),
        ("TailLash", 0.64, False, 4, eval_tail_lash),
    ]


# ---------------------------------------------------------------------------
# 4. .rbxmx Exporter & Contact/Review Sheet Renderers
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


def _setup_preview_scene(cam_loc: Vector, cam_target: Vector):
    scene = bpy.context.scene
    scene.render.engine = (
        "BLENDER_EEVEE_NEXT"
        if "BLENDER_EEVEE_NEXT" in [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items]
        else "BLENDER_EEVEE"
    )
    scene.render.resolution_x = 360
    scene.render.resolution_y = 280
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.07, 0.08, 0.10, 1.0)

    bpy.ops.object.light_add(type="SUN", location=(5, 6, 12))
    sun = bpy.context.active_object
    sun.data.energy = 3.2

    bpy.ops.object.camera_add(location=cam_loc)
    cam = bpy.context.active_object
    cam.rotation_euler = (cam_target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def render_contact_sheet(rig_obj, clips_data, out_png: str, cam_dist: float, is_biped: bool):
    scene = bpy.context.scene
    # Biped faces +Y; quadrupeds face -Y
    cam_loc = Vector((cam_dist * 0.85, cam_dist * 0.95, cam_dist * 0.56)) if is_biped else Vector((cam_dist * 0.85, -cam_dist * 0.95, cam_dist * 0.48))
    cam_target = Vector((0.0, 0.0, 4.4)) if is_biped else Vector((0.0, 0.0, 2.2))
    _setup_preview_scene(cam_loc, cam_target)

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


def render_wendigo_walk_review_sheet(rig_obj, walk_action, walk_dur: float, out_png: str):
    """
    Renders Front (top row) & Side (bottom row) views of WendigoWalker_Walk at:
      Contact (0.00), Passing (0.25), Drag (0.58), Recovery (0.82)
    per wendigo-walker.md review criteria.
    """
    scene = bpy.context.scene
    cam = scene.camera
    target = Vector((0.0, 0.0, 4.4))
    rig_obj.animation_data.action = walk_action

    # Ground reference plane at Z = 0.0 to inspect toe contact / ground clearance
    bpy.ops.mesh.primitive_plane_add(size=18.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    mat_g = bpy.data.materials.new("ReviewGroundMat")
    mat_g.use_nodes = True
    bsdf = mat_g.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.11, 0.12, 0.14, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.85
    ground.data.materials.append(mat_g)

    checkpoints = [("contact", 0.00), ("passing", 0.25), ("drag", 0.58), ("recovery", 0.82)]
    views = [
        ("front", Vector((0.0, 14.5, 4.8))),
        ("side", Vector((14.5, 0.0, 4.8))),
    ]

    imgs = []
    for vname, vloc in views:
        cam.location = vloc
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        for cname, frac in checkpoints:
            f = int(round(walk_dur * FPS * frac))
            scene.frame_set(f)
            bpy.context.view_layer.update()
            tmp_path = os.path.join(PREVIEW_DIR, f"_tmp_rev_{vname}_{cname}.png")
            scene.render.filepath = tmp_path
            bpy.ops.render.render(write_still=True)
            imgs.append(bpy.data.images.load(tmp_path))

    cols, rows = 4, 2
    w, h = 360, 280
    sheet = bpy.data.images.new("WalkReview", width=cols * w, height=rows * h, alpha=False)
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
    walk_meta = None
    for action_key, dur, looped, prio, fn in specs:
        clip_name = f"{species_id}_{action_key}"
        act = bake_action(rig, clip_name, dur, fn)
        out_rbxmx = os.path.join(RBXMX_DIR, f"{clip_name}.rbxmx")
        export_rbxmx(rig, act, children_map, clip_name, dur, looped, prio, out_rbxmx)
        clips_meta.append((clip_name, act, dur))
        if action_key == "Walk":
            walk_meta = (act, dur)
        print(f"EXPORTED | {clip_name}", flush=True)

    sheet_path = os.path.join(PREVIEW_DIR, f"MONSTER_{species_id.upper()}_SHEET.png")
    render_contact_sheet(rig, clips_meta, sheet_path, cam_dist, is_biped)
    print(f"RENDERED | {sheet_path}", flush=True)

    if is_biped and walk_meta is not None:
        rev_path = os.path.join(PREVIEW_DIR, f"MONSTER_{species_id.upper()}_WALK_REVIEW.png")
        render_wendigo_walk_review_sheet(rig, walk_meta[0], walk_meta[1], rev_path)
        print(f"RENDERED | {rev_path}", flush=True)


def main():
    only = os.environ.get("MONSTER_ONLY_SPECIES", "").strip()
    for species_id, prof in QUAD_PROFILES.items():
        if only and species_id != only:
            continue
        specs = make_quad_evaluators(prof)
        run_species(species_id, QUAD_BONES, specs, False, prof["accent"], 9.5)

    if not only or only == "WendigoWalker":
        run_species("WendigoWalker", BIPED_BONES, make_biped_evaluators(), True, (0.95, 0.25, 0.22), 14.5)
    print("SPECIES_MONSTER_ALS_BLENDER_DONE", flush=True)


if __name__ == "__main__":
    main()
