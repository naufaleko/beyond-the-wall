import datetime
import glob
import json
import math
import os
import sys
from xml.sax.saxutils import escape as xml_escape

import bpy
import bmesh
from mathutils import Matrix, Vector

# ==============================================================================
# KONFIGURASI R15 CROUCH (Z) & PRONE / TIARAP (X) - 60 FPS
# ==============================================================================
FPS = 60
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else os.getcwd()

R15_HIERARCHY = {
    "HumanoidRootPart": [
        (
            "LowerTorso",
            [
                (
                    "UpperTorso",
                    [
                        ("Head", []),
                        ("LeftUpperArm", [("LeftLowerArm", [("LeftHand", [])])]),
                        ("RightUpperArm", [("RightLowerArm", [("RightHand", [])])]),
                    ],
                ),
                ("LeftUpperLeg", [("LeftLowerLeg", [("LeftFoot", [])])]),
                ("RightUpperLeg", [("RightLowerLeg", [("RightFoot", [])])]),
            ],
        )
    ]
}

ANIMATED_BONES = [
    "LowerTorso",
    "UpperTorso",
    "Head",
    "LeftUpperArm",
    "LeftLowerArm",
    "LeftHand",
    "RightUpperArm",
    "RightLowerArm",
    "RightHand",
    "LeftUpperLeg",
    "LeftLowerLeg",
    "LeftFoot",
    "RightUpperLeg",
    "RightLowerLeg",
    "RightFoot",
]

CLIP_SPECS = [
    ("ALS_Crouch_Idle",   1.60, True, "Movement"),  # 96 frames
    ("ALS_Crouch_Walk_F", 0.80, True, "Movement"),  # 48 frames
    ("ALS_Crouch_Walk_B", 0.80, True, "Movement"),  # 48 frames
    ("ALS_Crouch_Walk_L", 0.76, True, "Movement"),  # 46 frames
    ("ALS_Crouch_Walk_R", 0.76, True, "Movement"),  # 46 frames
    ("ALS_Prone_Idle",    1.80, True, "Movement"),  # 108 frames
    ("ALS_Prone_Crawl_F", 1.00, True, "Movement"),  # 60 frames
    ("ALS_Prone_Crawl_B", 1.00, True, "Movement"),  # 60 frames
]

# Pose dasar sesuai CROUCH_PRONE_ANIM_SPEC.md
CROUCH_IDLE_POSES = {
    "LowerTorso":    ((-14.0,  6.0,   0.0), (0.0, -1.08, 0.0)),
    "UpperTorso":    ((-18.0, -4.0,   0.0), (0.0,  0.00, 0.0)),
    "Head":          (( 22.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightUpperLeg": (( 68.0, -6.0,   4.0), (0.0,  0.00, 0.0)),
    "RightLowerLeg": ((-92.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightFoot":     (( 24.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftUpperLeg":  (( 52.0,  8.0,  -4.0), (0.0,  0.00, 0.0)),
    "LeftLowerLeg":  ((-78.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftFoot":      (( 26.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightUpperArm": (( 18.0,  0.0,  12.0), (0.0,  0.00, 0.0)),
    "RightLowerArm": (( 32.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightHand":     ((  0.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftUpperArm":  (( 14.0,  0.0, -12.0), (0.0,  0.00, 0.0)),
    "LeftLowerArm":  (( 28.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftHand":      ((  0.0,  0.0,   0.0), (0.0,  0.00, 0.0)),
}

PRONE_IDLE_POSES = {
    "LowerTorso":    ((-82.0,   0.0,   0.0), (0.0, -2.18, 0.0)),
    "UpperTorso":    (( 16.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "Head":          (( 58.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightUpperLeg": ((  4.0,  -4.0,   5.0), (0.0,  0.00, 0.0)),
    "RightLowerLeg": (( -2.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightFoot":     (( 15.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftUpperLeg":  ((  4.0,   4.0,  -5.0), (0.0,  0.00, 0.0)),
    "LeftLowerLeg":  (( -2.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftFoot":      (( 15.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightUpperArm": (( 52.0,   0.0,   4.0), (0.0,  0.00, 0.0)),
    "RightLowerArm": (( 14.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "RightHand":     ((  0.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftUpperArm":  (( 68.0, -14.0, -10.0), (0.0,  0.00, 0.0)),
    "LeftLowerArm":  (( 48.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
    "LeftHand":      ((-10.0,   0.0,   0.0), (0.0,  0.00, 0.0)),
}


# ==============================================================================
# KONVENSI AXIS R15COMBATRIG (+X Right, +Y Up, +Z Backward)
# ==============================================================================
def rbx_angles(rx_deg: float, ry_deg: float, rz_deg: float) -> Matrix:
    return (
        Matrix.Rotation(math.radians(rx_deg), 3, "X")
        @ Matrix.Rotation(math.radians(ry_deg), 3, "Y")
        @ Matrix.Rotation(math.radians(rz_deg), 3, "Z")
    )


def parse_cli_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    out_dir = ""
    preview_dir = ""
    rbxmx_step = 2
    render_preview = True

    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--out-dir" and i + 1 < len(argv):
            out_dir = argv[i + 1]
            i += 2
        elif a == "--preview-dir" and i + 1 < len(argv):
            preview_dir = argv[i + 1]
            i += 2
        elif a == "--rbxmx-step" and i + 1 < len(argv):
            rbxmx_step = max(1, int(argv[i + 1]))
            i += 2
        elif a == "--no-preview":
            render_preview = False
            i += 1
        else:
            i += 1

    # Auto-detect folder .rbxmx eksisting dari build_r15_pilot_anims.py agar batch_upload_anims.py langsung klop
    if not out_dir:
        for cand in ("rbxmx", "export", "exports", "anims", "out", "."):
            p = os.path.join(SCRIPT_DIR, cand)
            if os.path.isdir(p) and glob.glob(os.path.join(p, "*.rbxmx")):
                out_dir = os.path.abspath(p)
                break
        if not out_dir:
            out_dir = os.path.join(SCRIPT_DIR, "export")

    if not preview_dir:
        for cand in ("preview", "previews", "renders"):
            p = os.path.join(SCRIPT_DIR, cand)
            if os.path.isdir(p):
                preview_dir = os.path.abspath(p)
                break
        if not preview_dir:
            preview_dir = os.path.join(SCRIPT_DIR, "preview")

    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(preview_dir, exist_ok=True)
    return {
        "out_dir": out_dir,
        "preview_dir": preview_dir,
        "rbxmx_step": rbxmx_step,
        "render_preview": render_preview,
    }


# ==============================================================================
# AUTO-LOADER R15COMBATRIG ATAU PROCEDURAL FALLBACK RIG
# ==============================================================================
def find_r15_armature():
    for obj in bpy.data.objects:
        if obj.type == "ARMATURE" and obj.pose:
            bones = obj.pose.bones
            if "LowerTorso" in bones and "UpperTorso" in bones and "RightUpperLeg" in bones:
                return obj
    return None


def ensure_r15_combat_rig():
    arm = find_r15_armature()
    if arm is not None:
        return arm

    # Cek file .blend rig di folder assets/blender/R15CombatRig/
    blend_candidates = sorted(glob.glob(os.path.join(SCRIPT_DIR, "*.blend")))
    for bf in blend_candidates:
        if "CrouchProne" in os.path.basename(bf):
            continue
        try:
            bpy.ops.wm.open_mainfile(filepath=bf)
            arm = find_r15_armature()
            if arm is not None:
                print(f"[R15Rig] Loaded existing rig from: {bf}")
                return arm
        except Exception:
            pass

    print("[R15Rig] Building standalone R15CombatRig (+X Right, +Y Up, +Z Back)...")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    arm_data = bpy.data.armatures.new("R15CombatRig_Armature")
    arm_obj = bpy.data.objects.new("R15CombatRig", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)

    # Joint head world coords: Blender +X = Right, +Y = Forward (-Z rbx), +Z = Up (+Y rbx)
    bone_defs = [
        ("HumanoidRootPart", None,            ( 0.00, 0.0, 2.35), 0.35),
        ("LowerTorso",       "HumanoidRootPart", (0.00, 0.0, 2.35), 0.42),
        ("UpperTorso",       "LowerTorso",    ( 0.00, 0.0, 2.77), 1.25),
        ("Head",             "UpperTorso",    ( 0.00, 0.0, 4.05), 0.95),
        ("RightUpperArm",    "UpperTorso",    ( 1.28, 0.0, 3.85), 0.45),
        ("RightLowerArm",    "RightUpperArm", ( 1.28, 0.0, 3.10), 0.45),
        ("RightHand",        "RightLowerArm", ( 1.28, 0.0, 2.38), 0.30),
        ("LeftUpperArm",     "UpperTorso",    (-1.28, 0.0, 3.85), 0.45),
        ("LeftLowerArm",     "LeftUpperArm",  (-1.28, 0.0, 3.10), 0.45),
        ("LeftHand",         "LeftLowerArm",  (-1.28, 0.0, 2.38), 0.30),
        ("RightUpperLeg",    "LowerTorso",    ( 0.52, 0.0, 2.15), 0.50),
        ("RightLowerLeg",    "RightUpperLeg", ( 0.52, 0.0, 1.15), 0.45),
        ("RightFoot",        "RightLowerLeg", ( 0.52, 0.0, 0.25), 0.25),
        ("LeftUpperLeg",     "LowerTorso",    (-0.52, 0.0, 2.15), 0.50),
        ("LeftLowerLeg",     "LeftUpperLeg",  (-0.52, 0.0, 1.15), 0.45),
        ("LeftFoot",         "LeftLowerLeg",  (-0.52, 0.0, 0.25), 0.25),
    ]

    bpy.ops.object.mode_set(mode="EDIT")
    ebones = arm_data.edit_bones
    for bname, parent_name, head_xyz, length in bone_defs:
        eb = ebones.new(bname)
        eb.head = Vector(head_xyz)
        eb.tail = Vector(head_xyz) + Vector((0.0, 0.0, length))
        # Kunci local +Z ke -Y World (Backward), sehingga +X = Right dan +Y = Up (1:1 CFrame Roblox!)
        eb.align_roll(Vector((0.0, -1.0, 0.0)))
        eb.use_connect = False
        if parent_name:
            eb.parent = ebones[parent_name]
    bpy.ops.object.mode_set(mode="OBJECT")

    # Tambahkan mesh proxy R15 agar preview EEVEE contact sheet terbaca jelas
    mat_body = bpy.data.materials.new("R15_Slate")
    mat_body.diffuse_color = (0.24, 0.28, 0.34, 1.0)
    mat_accent = bpy.data.materials.new("R15_VisorCyan")
    mat_accent.diffuse_color = (0.05, 0.78, 0.95, 1.0)

    part_boxes = {
        "LowerTorso":    ((0.0,  0.00,  0.18), (1.85, 0.92, 0.46), mat_body),
        "UpperTorso":    ((0.0,  0.00,  0.64), (1.96, 0.98, 1.24), mat_body),
        "Head":          ((0.0,  0.04,  0.52), (1.05, 1.05, 1.05), mat_body),
        "RightUpperArm": ((0.0,  0.00, -0.36), (0.58, 0.58, 0.78), mat_body),
        "RightLowerArm": ((0.0,  0.00, -0.36), (0.52, 0.52, 0.74), mat_body),
        "RightHand":     ((0.0,  0.02, -0.14), (0.48, 0.54, 0.30), mat_accent),
        "LeftUpperArm":  ((0.0,  0.00, -0.36), (0.58, 0.58, 0.78), mat_body),
        "LeftLowerArm":  ((0.0,  0.00, -0.36), (0.52, 0.52, 0.74), mat_body),
        "LeftHand":      ((0.0,  0.02, -0.14), (0.48, 0.54, 0.30), mat_accent),
        "RightUpperLeg": ((0.0,  0.00, -0.48), (0.72, 0.72, 1.02), mat_body),
        "RightLowerLeg": ((0.0,  0.00, -0.44), (0.64, 0.64, 0.92), mat_body),
        "RightFoot":     ((0.0,  0.16, -0.12), (0.68, 0.98, 0.26), mat_accent),
        "LeftUpperLeg":  ((0.0,  0.00, -0.48), (0.72, 0.72, 1.02), mat_body),
        "LeftLowerLeg":  ((0.0,  0.00, -0.44), (0.64, 0.64, 0.92), mat_body),
        "LeftFoot":      ((0.0,  0.16, -0.12), (0.68, 0.98, 0.26), mat_accent),
    }

    for bname, (offset, sz, mat) in part_boxes.items():
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co.x = v.co.x * sz[0] + offset[0]
            v.co.y = v.co.y * sz[1] + offset[1]
            v.co.z = v.co.z * sz[2] + offset[2]
        if bname == "Head":
            # Tambahkan strip visor depan (+Y world = Forward) supaya arah hadap kepala langsung terlihat
            bm_v = bmesh.new()
            bmesh.ops.create_cube(bm_v, size=1.0)
            for v in bm_v.verts:
                v.co.x = v.co.x * 0.86
                v.co.y = v.co.y * 0.16 + 0.54
                v.co.z = v.co.z * 0.24 + 0.56
            for f in bm_v.faces:
                f.material_index = 1
            verts_map = [bm.verts.new(v.co) for v in bm_v.verts]
            for f in bm_v.faces:
                nf = bm.faces.new([verts_map[v.index] for v in f.verts])
                nf.material_index = 1
            bm_v.free()

        me = bpy.data.meshes.new(f"Proxy_{bname}")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat)
        if bname == "Head":
            me.materials.append(mat_accent)

        p_obj = bpy.data.objects.new(f"Proxy_{bname}", me)
        bpy.context.scene.collection.objects.link(p_obj)
        pb = arm_obj.pose.bones[bname]
        p_obj.parent = arm_obj
        p_obj.parent_type = "BONE"
        p_obj.parent_bone = bname
        # Offset dari tail bone kembali ke head bone di ruang parent bone
        bone_len = (arm_data.bones[bname].tail_local - arm_data.bones[bname].head_local).length
        p_obj.matrix_parent_inverse = Matrix.Translation((0.0, -bone_len, 0.0))

    return arm_obj


# ==============================================================================
# GENERATOR POSE CONTINUOUS (t in [0.0 .. 1.0], POSE(0.0) == POSE(1.0))
# ==============================================================================
def blank_pose():
    return {b: ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)) for b in ANIMATED_BONES}


def eval_crouch_idle(t: float) -> dict:
    p = blank_pose()
    breath = 0.5 * (1.0 - math.cos(2.0 * math.pi * t))
    sway = math.sin(2.0 * math.pi * t)
    for b, (rot, loc) in CROUCH_IDLE_POSES.items():
        rx, ry, rz = rot
        lx, ly, lz = loc
        if b == "LowerTorso":
            ly -= 0.016 * breath
            lx += 0.012 * sway
        elif b == "UpperTorso":
            rx += 2.2 * breath
            ry += 0.8 * sway
        elif b == "Head":
            rx -= 1.4 * breath
            ry -= 0.8 * sway
        elif b in ("RightUpperArm", "LeftUpperArm"):
            rx += 1.5 * breath
        p[b] = ((rx, ry, rz), (lx, ly, lz))
    return p


def _eval_crouch_walk_fb(t: float, backward: bool = False) -> dict:
    p = blank_pose()
    phi = (-2.0 if backward else 2.0) * math.pi * t
    phi_r = phi
    phi_l = phi + math.pi

    s_r, c_r = math.sin(phi_r), math.cos(phi_r)
    s_l, c_l = math.sin(phi_l), math.cos(phi_l)
    # Saat backward, kaki diangkat ketika mengayun ke belakang (turunan sin < 0)
    lift_r = max(0.0, -c_r if backward else c_r)
    lift_l = max(0.0, -c_l if backward else c_l)

    bob = 0.052 * math.cos(2.0 * phi)
    lat = 0.045 * math.sin(phi)
    torso_lean = -14.0 if backward else -17.5
    chest_lean = -16.5 if backward else -19.5
    head_comp = 29.0 if backward else 34.0

    p["LowerTorso"] = ((torso_lean, -6.5 * s_r, -2.2 * s_r), (lat, -1.10 + bob, 0.0))
    p["UpperTorso"] = ((chest_lean + 1.6 * math.cos(2.0 * phi), 8.0 * s_r, 1.8 * s_r), (0.0, 0.0, 0.0))
    p["Head"]       = ((head_comp - 1.2 * math.cos(2.0 * phi), -1.5 * s_r, 0.0), (0.0, 0.0, 0.0))

    # Kaki kanan & kiri tetap dalam postur rendah (lutut tertekuk penuh sepanjang siklus)
    r_thigh = 58.0 + 23.0 * s_r + 11.0 * lift_r
    r_knee  = -85.0 - 18.0 * lift_r + 7.0 * s_r
    r_foot  = -(torso_lean + r_thigh + r_knee) - 8.0 * lift_r
    p["RightUpperLeg"] = ((r_thigh, -4.0,  3.5), (0.0, 0.0, 0.0))
    p["RightLowerLeg"] = ((r_knee,   0.0,  0.0), (0.0, 0.0, 0.0))
    p["RightFoot"]     = ((r_foot,   0.0,  0.0), (0.0, 0.0, 0.0))

    l_thigh = 58.0 + 23.0 * s_l + 11.0 * lift_l
    l_knee  = -85.0 - 18.0 * lift_l + 7.0 * s_l
    l_foot  = -(torso_lean + l_thigh + l_knee) - 8.0 * lift_l
    p["LeftUpperLeg"]  = ((l_thigh,  4.0, -3.5), (0.0, 0.0, 0.0))
    p["LeftLowerLeg"]  = ((l_knee,   0.0,  0.0), (0.0, 0.0, 0.0))
    p["LeftFoot"]      = ((l_foot,   0.0,  0.0), (0.0, 0.0, 0.0))

    # Ayunan tangan taktis siaga berlawanan fase kaki
    p["RightUpperArm"] = ((20.0 - 11.0 * s_r,  0.0,  13.0), (0.0, 0.0, 0.0))
    p["RightLowerArm"] = ((36.0 +  6.0 * max(0.0, -s_r), 0.0, 0.0), (0.0, 0.0, 0.0))
    p["LeftUpperArm"]  = ((18.0 - 11.0 * s_l,  0.0, -13.0), (0.0, 0.0, 0.0))
    p["LeftLowerArm"]  = ((34.0 +  6.0 * max(0.0, -s_l), 0.0, 0.0), (0.0, 0.0, 0.0))
    return p


def _eval_crouch_strafe_lr(t: float, dir_sign: float) -> dict:
    """dir_sign = -1.0 untuk Strafe Left (-X), +1.0 untuk Strafe Right (+X)."""
    p = blank_pose()
    phi = 2.0 * math.pi * t
    # Kaki penuntun (lead) melangkah keluar saat cos(phi) > 0, kaki pengikut (trail) menyusul setengah siklus kemudian
    lead_phase = phi
    trail_phase = phi + math.pi

    if dir_sign < 0.0:  # Left Strafe: Left leg leads (-rz), Right leg trails (+rz)
        s_l, lift_l = math.sin(lead_phase), max(0.0, math.cos(lead_phase))
        s_r, lift_r = math.sin(trail_phase), max(0.0, math.cos(trail_phase))
        l_abd = -11.0 - 11.5 * s_l   # rentang [-22.5 .. +0.5] -> tidak menabrak tulang kering kanan
        r_abd =  10.0 + 10.5 * s_r   # rentang [-0.5 .. +20.5]
    else:               # Right Strafe: Right leg leads (+rz), Left leg trails (-rz)
        s_r, lift_r = math.sin(lead_phase), max(0.0, math.cos(lead_phase))
        s_l, lift_l = math.sin(trail_phase), max(0.0, math.cos(trail_phase))
        r_abd =  11.0 + 11.5 * s_r
        l_abd = -10.0 - 10.5 * s_l

    bob = 0.046 * math.cos(2.0 * phi)
    sway_x = dir_sign * 0.065 * math.sin(phi)

    p["LowerTorso"] = ((-15.5, -dir_sign * 7.0, -dir_sign * 3.5 + 1.8 * math.sin(phi)), (sway_x, -1.10 + bob, 0.0))
    p["UpperTorso"] = ((-18.5 + 1.4 * math.cos(2.0 * phi), dir_sign * 4.5, dir_sign * 2.5), (0.0, 0.0, 0.0))
    p["Head"]       = (( 31.0, dir_sign * 2.5, 0.0), (0.0, 0.0, 0.0))

    r_thigh = 60.0 + 10.0 * lift_r + 6.0 * s_r
    r_knee  = -86.0 - 16.0 * lift_r
    p["RightUpperLeg"] = ((r_thigh, -5.0, r_abd), (0.0, 0.0, 0.0))
    p["RightLowerLeg"] = ((r_knee,   0.0,   0.0), (0.0, 0.0, 0.0))
    p["RightFoot"]     = ((26.0 + 6.0 * lift_r, 0.0, -0.45 * r_abd), (0.0, 0.0, 0.0))

    l_thigh = 60.0 + 10.0 * lift_l + 6.0 * s_l
    l_knee  = -86.0 - 16.0 * lift_l
    p["LeftUpperLeg"]  = ((l_thigh,  5.0, l_abd), (0.0, 0.0, 0.0))
    p["LeftLowerLeg"]  = ((l_knee,   0.0,   0.0), (0.0, 0.0, 0.0))
    p["LeftFoot"]      = ((26.0 + 6.0 * lift_l, 0.0, -0.45 * l_abd), (0.0, 0.0, 0.0))

    p["RightUpperArm"] = ((19.0 + 5.0 * lift_l, -dir_sign * 4.0,  14.0), (0.0, 0.0, 0.0))
    p["RightLowerArm"] = ((35.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    p["LeftUpperArm"]  = ((17.0 + 5.0 * lift_r, -dir_sign * 4.0, -14.0), (0.0, 0.0, 0.0))
    p["LeftLowerArm"]  = ((33.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    return p


def eval_prone_idle(t: float) -> dict:
    p = blank_pose()
    breath = 0.5 * (1.0 - math.cos(2.0 * math.pi * t))
    for b, (rot, loc) in PRONE_IDLE_POSES.items():
        rx, ry, rz = rot
        lx, ly, lz = loc
        if b == "LowerTorso":
            ly += 0.016 * breath
        elif b == "UpperTorso":
            rx += 1.9 * breath
        elif b == "Head":
            rx -= 1.3 * breath
        p[b] = ((rx, ry, rz), (lx, ly, lz))
    return p


def _eval_prone_crawl_fb(t: float, backward: bool = False) -> dict:
    """
    Contralateral low-crawl (Siku Kiri + Lutut Kanan menarik bergantian dengan Siku Kanan + Lutut Kiri).
    Kompensasi penuh LowerTorso rx = -82 deg: abduksi paha via rz + rotasi eksternal ry menjaga tulang kering
    tetap rata sejajar tanah tanpa menembus lantai maupun mencuat vertikal.
    """
    p = blank_pose()
    phi = (-2.0 if backward else 2.0) * math.pi * t
    s = math.sin(phi)
    c = math.cos(phi)

    # Diagonal Pair A: Left Arm + Right Leg | Diagonal Pair B: Right Arm + Left Leg
    hike_r = 0.5 * (1.0 + s)   # [0..1] Lutut kanan ditarik maju ke samping saat s -> +1
    hike_l = 0.5 * (1.0 - s)   # [0..1] Lutut kiri ditarik maju ke samping saat s -> -1

    # Pada LowerTorso rx=-82, rz = goyangan pinggul lateral di bidang tanah, ry = angkat pinggul tipis
    p["LowerTorso"] = (
        (-82.0, -5.5 * s, 7.5 * s),
        (0.07 * s, -2.20 + 0.025 * abs(c), 0.04 * math.sin(2.0 * phi)),
    )
    p["UpperTorso"] = ((17.0 + 2.0 * abs(c), 4.5 * s, -9.0 * s), (0.0, 0.0, 0.0))
    p["Head"]       = ((56.0 - 1.5 * abs(c), 0.0, 3.5 * s), (0.0, 0.0, 0.0))

    # Kaki Kanan (low crawl rata tanah: abduksi paha via rz & tekuk lutut di bidang tanah via -rz tanpa ry agar kaki tidak terangkat)
    p["RightUpperLeg"] = ((4.0, 0.0,  5.0 + 24.0 * hike_r), (0.0, 0.0, 0.0))
    p["RightLowerLeg"] = ((-2.0, 0.0, -14.0 * hike_r), (0.0, 0.0, 0.0))
    p["RightFoot"]     = ((15.0, 0.0, 0.0), (0.0, 0.0, 0.0))

    # Kaki Kiri (cermin simetris)
    p["LeftUpperLeg"]  = ((4.0, 0.0, -5.0 - 24.0 * hike_l), (0.0, 0.0, 0.0))
    p["LeftLowerLeg"]  = ((-2.0, 0.0,  14.0 * hike_l), (0.0, 0.0, 0.0))
    p["LeftFoot"]      = ((15.0, 0.0, 0.0), (0.0, 0.0, 0.0))

    # Siku Kiri menarik saat Lutut Kanan maju (reach -> pull), Siku Kanan sebaliknya
    # reach_l = 1 saat menjangkau ke depan kepala, 0 saat siku menarik ke rusuk
    reach_l = 0.5 * (1.0 - c) if not backward else 0.5 * (1.0 + c)
    reach_r = 0.5 * (1.0 + c) if not backward else 0.5 * (1.0 - c)

    p["LeftUpperArm"]  = ((50.0 + 50.0 * reach_l, -14.0 - 8.0 * (1.0 - reach_l), -22.0 + 11.0 * reach_l), (0.0, 0.0, 0.0))
    p["LeftLowerArm"]  = ((76.0 - 42.0 * reach_l,   0.0, 0.0), (0.0, 0.0, 0.0))
    p["LeftHand"]      = ((-14.0, 0.0, 0.0), (0.0, 0.0, 0.0))

    p["RightUpperArm"] = ((50.0 + 50.0 * reach_r,  14.0 + 8.0 * (1.0 - reach_r),  22.0 - 11.0 * reach_r), (0.0, 0.0, 0.0))
    p["RightLowerArm"] = ((76.0 - 42.0 * reach_r,   0.0, 0.0), (0.0, 0.0, 0.0))
    p["RightHand"]     = ((-14.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    return p


CLIP_EVALUATORS = {
    "ALS_Crouch_Idle":   eval_crouch_idle,
    "ALS_Crouch_Walk_F": lambda t: _eval_crouch_walk_fb(t, backward=False),
    "ALS_Crouch_Walk_B": lambda t: _eval_crouch_walk_fb(t, backward=True),
    "ALS_Crouch_Walk_L": lambda t: _eval_crouch_strafe_lr(t, dir_sign=-1.0),
    "ALS_Crouch_Walk_R": lambda t: _eval_crouch_strafe_lr(t, dir_sign=1.0),
    "ALS_Prone_Idle":    eval_prone_idle,
    "ALS_Prone_Crawl_F": lambda t: _eval_prone_crawl_fb(t, backward=False),
    "ALS_Prone_Crawl_B": lambda t: _eval_prone_crawl_fb(t, backward=True),
}


# ==============================================================================
# BLENDER ACTION BAKER (KOMPATIBEL BLENDER 4.x & 5.2 SLOTTED ACTIONS)
# ==============================================================================
def bind_action_safe(arm_obj, action):
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = action
    if hasattr(action, "slots") and hasattr(arm_obj.animation_data, "action_slot"):
        try:
            slot = action.slots[0] if len(action.slots) > 0 else action.slots.new(id_type="OBJECT", name=arm_obj.name)
            arm_obj.animation_data.action_slot = slot
        except Exception:
            pass


def set_bone_pose(arm_obj, bone_name: str, frame: int, rx: float, ry: float, rz: float, loc=(0.0, 0.0, 0.0), insert_kf=True):
    pb = arm_obj.pose.bones.get(bone_name)
    if pb is None:
        return
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = rbx_angles(rx, ry, rz).to_quaternion()
    pb.location = Vector(loc)
    if insert_kf:
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        pb.keyframe_insert(data_path="location", frame=frame)


def reset_rig_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.location = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def bake_clip_action(arm_obj, clip_name: str, duration: float, eval_fn, step: int = 2):
    if clip_name in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[clip_name], do_unlink=True)

    action = bpy.data.actions.new(name=clip_name)
    action.use_fake_user = True
    bind_action_safe(arm_obj, action)
    reset_rig_pose(arm_obj)

    total_frames = int(round(duration * FPS))
    sample_indices = list(range(0, total_frames, step))
    if sample_indices[-1] != total_frames:
        sample_indices.append(total_frames)

    keyframes_data = []
    for idx in sample_indices:
        t = idx / float(total_frames)
        frame_num = 1 + idx
        pose_map = eval_fn(t)
        for bname in ANIMATED_BONES:
            rot, loc = pose_map.get(bname, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
            set_bone_pose(arm_obj, bname, frame_num, rot[0], rot[1], rot[2], loc, insert_kf=True)
        keyframes_data.append((idx / float(FPS), pose_map))

    return action, total_frames, keyframes_data


# ==============================================================================
# ROBLOX KEYFRAMESEQUENCE (.RBXMX) SERIALIZER
# ==============================================================================
PRIORITY_TOKENS = {
    "Idle": 0,
    "Movement": 1,
    "Action": 2,
    "Action2": 3,
    "Action3": 4,
    "Action4": 5,
    "Core": 1000,
}


def _write_pose_xml(lines: list, bone_name: str, children: list, pose_map: dict, ref_counter: list):
    ref_counter[0] += 1
    ref_id = f"RBX{ref_counter[0]}"

    if bone_name == "HumanoidRootPart":
        rot_m = Matrix.Identity(3)
        lx, ly, lz = 0.0, 0.0, 0.0
        weight = 0.0
    else:
        rot, loc = pose_map.get(bone_name, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
        rot_m = rbx_angles(rot[0], rot[1], rot[2])
        lx, ly, lz = loc
        weight = 1.0

    lines.append(f'      <Item class="Pose" referent="{ref_id}">')
    lines.append("        <Properties>")
    lines.append('          <CoordinateFrame name="CFrame">')
    lines.append(f"            <X>{lx:.6f}</X>")
    lines.append(f"            <Y>{ly:.6f}</Y>")
    lines.append(f"            <Z>{lz:.6f}</Z>")
    lines.append(f"            <R00>{rot_m[0][0]:.6f}</R00>")
    lines.append(f"            <R01>{rot_m[0][1]:.6f}</R01>")
    lines.append(f"            <R02>{rot_m[0][2]:.6f}</R02>")
    lines.append(f"            <R10>{rot_m[1][0]:.6f}</R10>")
    lines.append(f"            <R11>{rot_m[1][1]:.6f}</R11>")
    lines.append(f"            <R12>{rot_m[1][2]:.6f}</R12>")
    lines.append(f"            <R20>{rot_m[2][0]:.6f}</R20>")
    lines.append(f"            <R21>{rot_m[2][1]:.6f}</R21>")
    lines.append(f"            <R22>{rot_m[2][2]:.6f}</R22>")
    lines.append("          </CoordinateFrame>")
    lines.append('          <token name="EasingDirection">1</token>')
    lines.append('          <token name="EasingStyle">0</token>')
    lines.append(f'          <string name="Name">{xml_escape(bone_name)}</string>')
    lines.append(f'          <float name="Weight">{weight:.4f}</float>')
    lines.append("        </Properties>")

    for child_name, child_sub in children:
        _write_pose_xml(lines, child_name, child_sub, pose_map, ref_counter)

    lines.append("      </Item>")


def export_keyframe_sequence_rbxmx(filepath: str, clip_name: str, looped: bool, priority_name: str, keyframes_data: list):
    prio_tok = PRIORITY_TOKENS.get(priority_name, 1)
    loop_str = "true" if looped else "false"
    ref_counter = [1]

    lines = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
        '  <Meta name="ExplicitAutoJoints">true</Meta>',
        '  <External>null</External>',
        '  <External>nil</External>',
        '  <Item class="KeyframeSequence" referent="RBX1">',
        "    <Properties>",
        f'      <bool name="Loop">{loop_str}</bool>',
        f'      <string name="Name">{xml_escape(clip_name)}</string>',
        f'      <token name="Priority">{prio_tok}</token>',
        "    </Properties>",
    ]

    root_children = R15_HIERARCHY["HumanoidRootPart"]
    for time_sec, pose_map in keyframes_data:
        ref_counter[0] += 1
        kf_ref = f"RBX{ref_counter[0]}"
        lines.append(f'    <Item class="Keyframe" referent="{kf_ref}">')
        lines.append("      <Properties>")
        lines.append('        <string name="Name">Keyframe</string>')
        lines.append(f'        <float name="Time">{time_sec:.6f}</float>')
        lines.append("      </Properties>")
        _write_pose_xml(lines, "HumanoidRootPart", root_children, pose_map, ref_counter)
        lines.append("    </Item>")

    lines.append("  </Item>")
    lines.append("</roblox>")

    with open(filepath, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


# ==============================================================================
# EEVEE PREVIEW & 4x4 CONTACT SHEET RENDERER
# ==============================================================================
def render_eevee_preview_sheet(arm_obj, baked_actions: dict, preview_dir: str):
    scn = bpy.context.scene
    valid_engines = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    if "BLENDER_EEVEE" in valid_engines:
        scn.render.engine = "BLENDER_EEVEE"
    elif "BLENDER_EEVEE_NEXT" in valid_engines:
        scn.render.engine = "BLENDER_EEVEE_NEXT"

    # Ground plane Z = 0.0 untuk audit kontak kaki/lutut/siku terhadap lantai
    created_helpers = []
    bm_g = bmesh.new()
    bmesh.ops.create_grid(bm_g, x_segments=8, y_segments=8, size=6.0)
    me_g = bpy.data.meshes.new("_PreviewGroundMesh")
    bm_g.to_mesh(me_g)
    bm_g.free()
    mat_g = bpy.data.materials.new("_PreviewGroundMat")
    mat_g.diffuse_color = (0.11, 0.12, 0.14, 1.0)
    me_g.materials.append(mat_g)
    ground_obj = bpy.data.objects.new("_PreviewGround", me_g)
    scn.collection.objects.link(ground_obj)
    created_helpers.append(ground_obj)

    # 3/4 Side-Front Camera menghadap origin (memperlihatkan jelas tekukan lutut & tinggi tiarap)
    cam_data = bpy.data.cameras.new("_PreviewCam")
    cam_data.lens = 42.0
    cam_obj = bpy.data.objects.new("_PreviewCam", cam_data)
    scn.collection.objects.link(cam_obj)
    cam_obj.location = Vector((5.6, 5.8, 2.55))
    direction = Vector((0.0, 0.15, 1.35)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scn.camera = cam_obj
    created_helpers.append(cam_obj)

    sun_data = bpy.data.lights.new("_PreviewSun", type="SUN")
    sun_data.energy = 3.6
    sun_obj = bpy.data.objects.new("_PreviewSun", sun_data)
    scn.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(48.0), math.radians(-18.0), math.radians(135.0))
    created_helpers.append(sun_obj)

    fill_data = bpy.data.lights.new("_PreviewFill", type="SUN")
    fill_data.energy = 1.4
    fill_obj = bpy.data.objects.new("_PreviewFill", fill_data)
    scn.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = (math.radians(65.0), 0.0, math.radians(-45.0))
    created_helpers.append(fill_obj)

    tile_res = 480
    scn.render.resolution_x = tile_res
    scn.render.resolution_y = tile_res
    scn.render.resolution_percentage = 100
    scn.render.image_settings.file_format = "PNG"

    tile_paths = []
    for clip_name, dur, _, _ in CLIP_SPECS:
        action, total_f = baked_actions[clip_name]
        bind_action_safe(arm_obj, action)
        # Render 2 fase kunci per clip: t=0.25 (quarter/stride A) dan t=0.75 (three-quarter/stride B)
        for tag, frac in (("A", 0.25), ("B", 0.75)):
            f_idx = max(1, int(round(1 + total_f * frac)))
            scn.frame_set(f_idx)
            out_png = os.path.join(preview_dir, f"{clip_name}_{tag}_f{f_idx:03d}.png")
            scn.render.filepath = out_png
            bpy.ops.render.render(write_still=True)
            tile_paths.append(out_png)

    sheet_path = os.path.join(preview_dir, "CROUCH_PRONE_CONTACT_SHEET.png")
    try:
        import numpy as np

        cols, rows = 4, 4  # 8 clips x 2 key poses = 16 tiles
        canvas = np.zeros((rows * tile_res, cols * tile_res, 4), dtype=np.float32)
        for idx, tp in enumerate(tile_paths[:16]):
            r = (rows - 1) - (idx // cols)  # Blender image origin di kiri-bawah
            c = idx % cols
            im = bpy.data.images.load(tp)
            arr = np.empty(tile_res * tile_res * 4, dtype=np.float32)
            im.pixels.foreach_get(arr)
            bpy.data.images.remove(im)
            canvas[r * tile_res : (r + 1) * tile_res, c * tile_res : (c + 1) * tile_res, :] = arr.reshape(
                (tile_res, tile_res, 4)
            )

        sheet_img = bpy.data.images.new(
            "CROUCH_PRONE_CONTACT_SHEET", width=cols * tile_res, height=rows * tile_res, alpha=True
        )
        sheet_img.pixels.foreach_set(canvas.ravel())
        sheet_img.filepath_raw = sheet_path
        sheet_img.file_format = "PNG"
        sheet_img.save()
        bpy.data.images.remove(sheet_img)
    except Exception as exc:
        print(f"[Preview] Info: Gagal menyusun gabungan contact sheet ({exc}), 16 PNG individual tetap tersimpan.")
        sheet_path = ""

    for h in created_helpers:
        bpy.data.objects.remove(h, do_unlink=True)
    return sheet_path, tile_paths


# ==============================================================================
# MAIN PIPELINE RUNNER
# ==============================================================================
def main():
    cfg = parse_cli_args()
    out_dir = cfg["out_dir"]
    preview_dir = cfg["preview_dir"]

    scn = bpy.context.scene
    scn.render.fps = FPS
    arm_obj = ensure_r15_combat_rig()

    print("\n" + "=" * 74)
    print(" R15 CROUCH (Z) & PRONE (X) ANIMATION BUILDER - 60 FPS")
    print("=" * 74)

    baked_actions = {}
    exported_files = []

    for clip_name, duration, looped, priority in CLIP_SPECS:
        eval_fn = CLIP_EVALUATORS[clip_name]
        action, total_frames, kf_data = bake_clip_action(
            arm_obj, clip_name, duration, eval_fn, step=cfg["rbxmx_step"]
        )
        baked_actions[clip_name] = (action, total_frames)

        rbxmx_path = os.path.join(out_dir, f"{clip_name}.rbxmx")
        export_keyframe_sequence_rbxmx(rbxmx_path, clip_name, looped, priority, kf_data)
        exported_files.append(
            {
                "clip": clip_name,
                "duration_sec": duration,
                "frames_60fps": total_frames,
                "keyframes_exported": len(kf_data),
                "loop": looped,
                "priority": priority,
                "rbxmx": rbxmx_path,
            }
        )
        print(f"  [OK] {clip_name:<20} | {duration:>4.2f}s ({total_frames:>3}f) | {len(kf_data):>2} KFs -> {rbxmx_path}")

    scn = bpy.context.scene
    scn.frame_start = 1
    scn.frame_end = 96
    bind_action_safe(arm_obj, baked_actions["ALS_Crouch_Idle"][0])

    blend_out = os.path.join(SCRIPT_DIR, "R15_CrouchProne_Anims.blend")
    try:
        bpy.ops.wm.save_as_mainfile(filepath=blend_out)
        print(f"  [Blend] Saved all 8 actions -> {blend_out}")
    except Exception as exc:
        print(f"  [Blend] Skip save .blend ({exc})")

    sheet_path = ""
    if cfg["render_preview"]:
        try:
            sheet_path, _ = render_eevee_preview_sheet(arm_obj, baked_actions, preview_dir)
            if sheet_path:
                print(f"  [EEVEE] Contact sheet ready -> {sheet_path}")
        except Exception as exc:
            print(f"  [EEVEE] Preview skipped ({exc}) — file .rbxmx tetap aman 100%.")

    manifest_path = os.path.join(out_dir, "crouch_prone_manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(
            {
                "generated_at": datetime.datetime.now().isoformat(),
                "fps": FPS,
                "contact_sheet": sheet_path,
                "clips": exported_files,
            },
            f,
            indent=2,
        )

    print("-" * 74)
    print(f"  SELESAI! 8 file .rbxmx tersimpan di: {out_dir}")
    print("=" * 74 + "\n")


if __name__ == "__main__":
    main()