"""
Build a packed, render-ready Wendigo V7 orbit/walk LookDev .blend.

The script generates the supplied V7 model, applies its 2K PBR bake, creates
an in-place 60fps ALS walk action, orbits a 1080x1920 camera, and saves the
scene without rendering final frames.
"""

import importlib.util
import math
import os

import bpy
from mathutils import Matrix, Vector


SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_MONSTERS_DIR = SCRIPT_DIR
OUTPUT_DIR = os.path.join(PROJECT_MONSTERS_DIR, "preview", "lookdev_1080x1920")
BLEND_PATH = os.path.join(OUTPUT_DIR, "WENDIGO_V7_ORBIT_WALK_LOOKDEV.blend")
WALK_DURATION_SEC = 1.45
FPS = 60
FRAME_END = 180


def load_module(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load module: {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def configure_v7(v7):
    v7.TARGET_RIG = "StalkerHound"
    v7.ASSET_NAME = "StalkerHound"
    v7.TARGET_COLLECTION = "StalkerHound_WendigoBipedal"
    v7.ROBLOX_PRESET = "LOOKDEV_ULTRA"
    v7.CFG = {
        "torso_sides": 20,
        "musc_segs": 8,
        "musc_sides": 8,
        "cable_sub": 3,
        "cable_sides": 7,
        "servo_sides": 12,
        "gear_teeth": 10,
        "ribs": 11,
        "mane_rows": 26,
        "splines": 15,
        "armor_u": 14,
        "armor_v": 10,
        "antler_sides": 10,
        "sac_sides": 18,
        "bolts": True,
        "tendrils": 10,
        "finger_sides": 7,
        "skull_sides": 20,
    }
    v7.TEXTURE_SIZE = 2048
    v7.BAKE_2K_PBR_TEXTURES = True
    v7.BAKE_SAMPLES_ALBEDO = 24
    v7.BAKE_SAMPLES_DATA = 8
    v7.APPLY_BAKED_2K_TO_VIEWPORT = True
    v7.SETUP_PRESENTATION = False
    v7.AUTO_EXPORT_CLEAN_GLB = False
    v7.CLEAR_EXISTING_SCENE = True
    v7.CUSTOM_OUT_DIR = os.path.join(PROJECT_MONSTERS_DIR, "WendigoV7_2K_Export")
    v7.UV_LAYOUT_MODE = "ATLAS_2K_UNIQUE"


def create_world_and_lights(target: Vector):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("WendigoV7_Lookdev_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.006, 0.008, 0.012, 1.0)
        bg.inputs["Strength"].default_value = 0.32

    floor_mat = bpy.data.materials.new("WendigoV7_Lookdev_Floor")
    floor_mat.use_nodes = True
    floor_bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    if floor_bsdf:
        floor_bsdf.inputs["Base Color"].default_value = (0.012, 0.016, 0.022, 1.0)
        floor_bsdf.inputs["Roughness"].default_value = 0.35
        floor_bsdf.inputs["Metallic"].default_value = 0.18
    bpy.ops.mesh.primitive_plane_add(size=34.0, location=(0.0, 0.0, -0.02))
    floor = bpy.context.active_object
    floor.name = "WendigoV7_Lookdev_Floor"
    floor.data.materials.append(floor_mat)

    light_specs = [
        ("Key", (8.0, -10.0, 11.0), (1.0, 0.78, 0.62), 1500.0, 6.0),
        ("Rim", (-9.0, 7.0, 9.0), (0.24, 0.58, 1.0), 1350.0, 5.5),
        ("Fill", (5.0, 9.0, 4.0), (0.60, 0.76, 1.0), 850.0, 5.0),
    ]
    for name, location, color, energy, size in light_specs:
        bpy.ops.object.light_add(type="AREA", location=location)
        light = bpy.context.active_object
        light.name = f"WendigoV7_{name}Light"
        light.data.energy = energy
        light.data.color = color
        light.data.shape = "DISK"
        light.data.size = size
        light.rotation_euler = (target - light.location).to_track_quat("-Z", "Y").to_euler()


def create_camera(target: Vector):
    camera_data = bpy.data.cameras.new("WendigoV7_OrbitCamera")
    camera = bpy.data.objects.new("WendigoV7_OrbitCamera", camera_data)
    bpy.context.scene.collection.objects.link(camera)
    camera_data.lens = 50.0
    camera_data.sensor_fit = "VERTICAL"
    camera_data.sensor_width = 36.0
    camera_data.sensor_height = 36.0
    camera_data.dof.use_dof = False
    bpy.context.scene.camera = camera

    for frame in range(1, FRAME_END + 1):
        u = (frame - 1) / float(FRAME_END)
        angle = math.radians(360.0 * u)
        radius = 18.0
        camera.location = Vector(
            (
                math.sin(angle) * radius,
                math.cos(angle) * radius,
                2.8 + 0.24 * math.sin(u * math.pi * 2.0),
            )
        )
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.keyframe_insert(data_path="location", frame=frame)
        camera.keyframe_insert(data_path="rotation_euler", frame=frame)

    if camera.animation_data:
        for curve in camera.animation_data.action.fcurves:
            for point in curve.keyframe_points:
                point.interpolation = "LINEAR"
    return camera


def create_material(name: str, color, metallic=0.0, roughness=0.5):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def create_calibration_rig(camera):
    rig = bpy.data.objects.new("WendigoV7_CalibrationRig", None)
    bpy.context.scene.collection.objects.link(rig)
    rig.parent = camera
    rig.location = Vector((-0.34, 0.60, -2.40))
    rig.scale = Vector((0.55, 0.55, 0.55))

    chrome = create_material("Lookdev_Chrome", (0.82, 0.84, 0.88), 1.0, 0.05)
    grey = create_material("Lookdev_Grey18", (0.18, 0.18, 0.18), 0.0, 0.58)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=0.08)
    chrome_ball = bpy.context.active_object
    chrome_ball.name = "Lookdev_ChromeBall"
    chrome_ball.parent = rig
    chrome_ball.location = Vector((-0.11, 0.15, 0.0))
    chrome_ball.data.materials.append(chrome)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=0.08)
    grey_ball = bpy.context.active_object
    grey_ball.name = "Lookdev_Grey18Ball"
    grey_ball.parent = rig
    grey_ball.location = Vector((-0.11, 0.02, 0.0))
    grey_ball.data.materials.append(grey)

    board_mat = create_material("Lookdev_ColorCheckerFrame", (0.012, 0.012, 0.012), 0.0, 0.82)
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    board = bpy.context.active_object
    board.name = "Lookdev_ColorChecker"
    board.parent = rig
    board.location = Vector((-0.11, -0.12, 0.0))
    board.dimensions = Vector((0.24, 0.16, 0.008))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    board.data.materials.append(board_mat)

    swatches = [
        (0.45, 0.32, 0.27), (0.76, 0.59, 0.51), (0.38, 0.48, 0.62),
        (0.34, 0.42, 0.26), (0.52, 0.50, 0.69), (0.40, 0.74, 0.67),
        (0.84, 0.49, 0.17), (0.31, 0.36, 0.65), (0.76, 0.35, 0.39),
        (0.37, 0.24, 0.42), (0.62, 0.74, 0.25), (0.88, 0.64, 0.18),
        (0.22, 0.24, 0.59), (0.27, 0.58, 0.29), (0.69, 0.21, 0.24),
        (0.91, 0.78, 0.12), (0.73, 0.34, 0.58), (0.03, 0.52, 0.63),
        (0.95, 0.95, 0.95), (0.78, 0.78, 0.78), (0.63, 0.63, 0.63),
        (0.48, 0.48, 0.48), (0.33, 0.33, 0.33), (0.20, 0.20, 0.20),
    ]
    for index, color in enumerate(swatches):
        row = index // 6
        col = index % 6
        mat = create_material(f"Lookdev_Swatch_{index:02d}", color, 0.0, 0.78)
        bpy.ops.mesh.primitive_plane_add(size=1.0)
        swatch = bpy.context.active_object
        swatch.name = f"Lookdev_Swatch_{index:02d}"
        swatch.parent = rig
        swatch.location = Vector(
            (
                -0.11 + (col - 2.5) * 0.034,
                -0.12 + (1.5 - row) * 0.028,
                0.006,
            )
        )
        swatch.dimensions = Vector((0.030, 0.024, 0.001))
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        swatch.data.materials.append(mat)


def parent_v7_parts_to_rig(arm_obj, objects):
    host_map = {
        "Comp_AcidSac": "LowerTorso",
        "Comp_SpineCore": "UpperTorso",
        "Comp_LeftArmorPlate": "UpperTorso",
        "Comp_RightArmorPlate": "UpperTorso",
        "Comp_LeftLegTendon": "RL_LowerLeg",
        "Comp_RightLegTendon": "RR_LowerLeg",
        "Comp_BackPlate": "UpperTorso",
        "Comp_HeadPlate": "Head",
        "OpticVisor": "Head",
    }
    valid_bones = {bone.name for bone in arm_obj.data.bones}

    for obj in objects:
        base_name = obj.name.split(".")[0]
        bone_name = base_name if base_name in valid_bones else host_map.get(base_name)
        if bone_name is None:
            continue
        world_matrix = obj.matrix_world.copy()
        obj.parent = arm_obj
        obj.parent_type = "BONE"
        obj.parent_bone = bone_name
        obj.matrix_parent_inverse = arm_obj.data.bones[bone_name].matrix_local.inverted()
        obj.matrix_world = world_matrix


def bake_walk_action(rig_obj, walk_fn, duration_sec):
    action = bpy.data.actions.new(name="WendigoWalker_Walk_ALS_Loop")
    rig_obj.animation_data_create()
    rig_obj.animation_data.action = action
    bpy.context.view_layer.objects.active = rig_obj
    bpy.ops.object.mode_set(mode="POSE")

    walk_frames = max(2, int(round(duration_sec * FPS)))
    for frame in range(1, FRAME_END + 1):
        u = ((frame - 1) % walk_frames) / float(walk_frames)
        pose = walk_fn(u)
        for pb in rig_obj.pose.bones:
            pb.rotation_mode = "QUATERNION"
            rot, loc = pose.get(pb.name, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
            pb.rotation_quaternion = anim.rbx_angles(*rot).to_quaternion().normalized()
            pb.location = Vector(loc)
            pb.keyframe_insert(data_path="location", frame=frame)
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)

    bpy.ops.object.mode_set(mode="OBJECT")
    for curve in action.fcurves:
        for point in curve.keyframe_points:
            point.interpolation = "LINEAR"
    return action


def configure_scene(camera):
    scene = bpy.context.scene
    scene.frame_start = 1
    scene.frame_end = FRAME_END
    scene.render.fps = FPS
    scene.render.fps_base = 1.0
    scene.render.resolution_x = 1080
    scene.render.resolution_y = 1920
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = os.path.join(OUTPUT_DIR, "WENDIGO_V7_ORBIT_WALK_####.png")
    scene.render.film_transparent = False
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Punchy"
    except Exception:
        scene.view_settings.look = "None"
    scene.camera = camera
    scene.frame_set(1)


def main():
    global anim

    os.makedirs(OUTPUT_DIR, exist_ok=True)
    v7_path = os.path.join(PROJECT_MONSTERS_DIR, "wendigowalker_bipedal_v7_2k.py")
    anim_path = os.path.join(PROJECT_MONSTERS_DIR, "build_monster_als_anims.py")
    v7 = load_module("wendigo_v7_generator", v7_path)
    anim = load_module("wendigo_anim_evaluator", anim_path)

    configure_v7(v7)
    created = v7.build_wendigo_walker_bipedal_v7()

    rig_obj = anim.create_armature("WendigoWalker_V7_ALS_Rig", anim.BIPED_BONES)
    parent_v7_parts_to_rig(rig_obj, created)

    walk_spec = next(spec for spec in anim.make_biped_evaluators() if spec[0] == "Walk")
    bake_walk_action(rig_obj, walk_spec[4], walk_spec[1])

    target = Vector((0.0, 0.0, 2.3))
    create_world_and_lights(target)
    camera = create_camera(target)
    create_calibration_rig(camera)
    configure_scene(camera)

    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"[DONE] Packed render-ready blend -> {BLEND_PATH}", flush=True)
    print("[INFO] No final render was started.", flush=True)


if __name__ == "__main__":
    main()
