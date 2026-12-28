"""Render the blocking clips on the existing monster GLBs and stage RBXMX exports."""

import argparse
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
MONSTER_DIR = os.path.join(REPO_ROOT, "assets", "blender", "Monsters")
OUTPUT_DIR = os.path.join(MONSTER_DIR, "preview", "blocking")
STAGING_DIR = os.path.join(MONSTER_DIR, "staging", "gait_bob_20261220")

sys.path.insert(0, SCRIPT_DIR)
import build_monster_als_anims as blocking

MODEL_BY_SPECIES = {
    "StalkerHound": "StalkerHound.glb",
    "NocturnalAlphaHound": "StalkerHound.glb",
    "RukoLurker": "RukoLurker.glb",
    "CiliwungCrawler": "CiliwungCrawler.glb",
    "ArmoredBehemoth": "ArmoredBehemoth.glb",
    "CinderGoliath": "CinderGoliath.glb",
}

COMPONENT_BONES = {
    "OpticVisor": "Head",
    "Comp_AcousticCrest": "Head",
    "Comp_HeadPlate": "Head",
    "Comp_SpineCore": "UpperTorso",
    "Comp_LeftArmorPlate": "UpperTorso",
    "Comp_RightArmorPlate": "UpperTorso",
    "Comp_FrontLeftPlate": "FL_UpperLeg",
    "Comp_FrontRightPlate": "FR_UpperLeg",
    "Comp_AcidSac": "LowerTorso",
    "Comp_BileSac": "LowerTorso",
    "Comp_VocalSac": "UpperTorso",
    "Comp_GillThermalCore": "UpperTorso",
    "Comp_RiverShellPlate": "UpperTorso",
    "Comp_BackPlate": "UpperTorso",
    "Comp_ReactorCore": "UpperTorso",
    "Comp_LeftLegTendon": "RL_LowerLeg",
    "Comp_RightLegTendon": "RR_LowerLeg",
    "Comp_LeftWebbedTendon": "RL_LowerLeg",
    "Comp_RightWebbedTendon": "RR_LowerLeg",
}

ACTION_ORDER = ("Idle", "Walk", "Run", "TurnL", "TurnR", "Attack1", "Attack2", "Attack3", "Stagger")
ACTION_SAMPLES = {
    "Idle": (("idle", 0.35),),
    "Walk": (("compression", 0.25), ("lift", 0.50)),
    "Run": (("compression", 0.00), ("airborne", 0.50)),
    "TurnL": (("turn", 0.50),),
    "TurnR": (("turn", 0.50),),
    "Attack1": (("impact", 0.55),),
    "Attack2": (("impact", 0.55),),
    "Attack3": (("impact", 0.55),),
    "Stagger": (("reaction", 0.55),),
}


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_and_bind_model(arm, species):
    model_path = os.path.join(MONSTER_DIR, MODEL_BY_SPECIES[species])
    bpy.ops.import_scene.gltf(filepath=model_path)
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"No mesh objects imported from {model_path}")

    rotation = Matrix.Rotation(math.pi, 4, "Z")
    valid_bones = set(arm.data.bones.keys())
    for obj in meshes:
        part_name = obj.name.rsplit(".", 1)[0]
        bone_name = part_name if part_name in valid_bones else COMPONENT_BONES.get(part_name)
        if bone_name not in valid_bones:
            raise RuntimeError(f"No rig bone mapping for model part {obj.name} ({species})")

        obj.matrix_world = rotation @ obj.matrix_world
        world_matrix = obj.matrix_world.copy()
        obj.parent = arm
        obj.matrix_parent_inverse = arm.matrix_world.inverted()
        obj.matrix_world = world_matrix

        group = obj.vertex_groups.new(name=bone_name)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        modifier = obj.modifiers.new(name="BlockingPreviewRig", type="ARMATURE")
        modifier.object = arm

    return meshes


def make_preview_scene(species, profile, meshes, resolution, samples):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = resolution
    scene.render.resolution_y = resolution
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.film_transparent = False

    scene.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new(f"{species}_PreviewWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.025, 0.032, 0.045, 1.0)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.35
    scene.world = world

    ground_z = -profile["spec"]["HipHeight"] * blocking.SCALE
    max_dim = max(max(obj.dimensions) for obj in meshes)
    bpy.ops.mesh.primitive_plane_add(size=max(30.0, max_dim * 5.0), location=(0.0, 0.0, ground_z))
    ground = bpy.context.object
    ground.name = f"{species}_PreviewGround"
    material = bpy.data.materials.new(f"{species}_PreviewGroundMat")
    material.diffuse_color = (0.055, 0.065, 0.078, 1.0)
    material.use_nodes = True
    material.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.055, 0.065, 0.078, 1.0)
    material.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.82
    ground.data.materials.append(material)

    for name, location, energy, size, color in (
        ("Key", (7.0, -8.0, 11.0), 1450.0, 7.0, (1.0, 0.78, 0.60)),
        ("Fill", (-8.0, -4.0, 6.0), 900.0, 8.0, (0.52, 0.68, 1.0)),
        ("Rim", (2.0, 7.0, 9.0), 1650.0, 6.0, (1.0, 0.34, 0.16)),
    ):
        bpy.ops.object.light_add(type="AREA", location=location)
        light = bpy.context.object
        light.name = f"{species}_{name}Light"
        light.data.energy = energy
        light.data.shape = "DISK"
        light.data.size = size
        light.data.color = color

    bpy.ops.object.camera_add()
    camera = bpy.context.object
    camera.name = f"{species}_FullBodyCamera"
    camera.data.type = "ORTHO"
    scene.camera = camera
    return camera


def evaluated_bounds(meshes):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    points = []
    for obj in meshes:
        evaluated = obj.evaluated_get(depsgraph)
        points.extend(evaluated.matrix_world @ Vector(corner) for corner in evaluated.bound_box)
    if not points:
        raise RuntimeError("Could not calculate model bounds")
    return points


def fit_camera(camera, points, margin=1.22):
    minimum = Vector(tuple(min(point[i] for point in points) for i in range(3)))
    maximum = Vector(tuple(max(point[i] for point in points) for i in range(3)))
    target = (minimum + maximum) * 0.5
    direction = Vector((0.95, -1.65, 0.68)).normalized()
    camera.location = target + direction * 24.0
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_rotation = camera.rotation_euler.to_matrix().transposed()
    half_width = 0.0
    half_height = 0.0
    for point in points:
        local = camera_rotation @ (point - target)
        half_width = max(half_width, abs(local.x))
        half_height = max(half_height, abs(local.y))
    camera.data.ortho_scale = max(half_width, half_height) * 2.0 * margin


def combine_sheet(species, action_names, image_paths, resolution):
    cols = min(3, len(action_names))
    rows = (len(image_paths) + cols - 1) // cols
    width = cols * resolution
    height = rows * resolution
    sheet = bpy.data.images.new(f"{species}_BlockingSheet", width=width, height=height, alpha=True)
    pixels = [0.025, 0.032, 0.045, 1.0] * (width * height)
    for index, path in enumerate(image_paths):
        image = bpy.data.images.load(path, check_existing=False)
        row = rows - 1 - index // cols
        col = index % cols
        source = list(image.pixels[:])
        for y in range(resolution):
            source_offset = y * resolution * 4
            destination_offset = ((row * resolution + y) * width + col * resolution) * 4
            pixels[destination_offset:destination_offset + resolution * 4] = source[
                source_offset:source_offset + resolution * 4
            ]
        bpy.data.images.remove(image)
    sheet.pixels[:] = pixels
    suffix = "BLOCKING_FULLBODY" if len(action_names) == len(ACTION_ORDER) else (
        "GAIT_BOB_" + "_".join(action.upper() for action in action_names)
    )
    output_path = os.path.join(OUTPUT_DIR, f"MONSTER_{species.upper()}_{suffix}.png")
    sheet.filepath_raw = output_path
    sheet.file_format = "PNG"
    sheet.save()
    bpy.data.images.remove(sheet)
    return output_path


def process_species(species, resolution, samples, action_names):
    clear_scene()
    profile = blocking.PROFILES[species]
    clips = blocking.build_all_clips(profile)
    arm = blocking.build_armature(profile)
    meshes = import_and_bind_model(arm, species)

    actions = {}
    for action_name in ACTION_ORDER:
        clip = clips[action_name]
        actions[action_name] = blocking.key_clip(arm, species, action_name, clip)

    camera = make_preview_scene(species, profile, meshes, resolution, samples)
    samples_by_action = []
    for action_name in action_names:
        clip = clips[action_name]
        arm.animation_data.action = actions[action_name]
        for sample_name, fraction in ACTION_SAMPLES[action_name]:
            frame = 1 + round(clip["frames"] * fraction)
            bpy.context.scene.frame_set(frame)
            bpy.context.view_layer.update()
            samples_by_action.append((action_name, sample_name, frame, evaluated_bounds(meshes)))

    all_points = [point for _, _, _, points in samples_by_action for point in points]
    fit_camera(camera, all_points)

    os.makedirs(OUTPUT_DIR, exist_ok=True)
    os.makedirs(STAGING_DIR, exist_ok=True)
    scene = bpy.context.scene
    render_paths = []
    preview_clips = {}
    preview_tag = "BLOCKING" if len(action_names) == len(ACTION_ORDER) else "GAIT_BOB"
    for action_name, sample_name, frame, _ in samples_by_action:
        clip = clips[action_name]
        arm.animation_data.action = actions[action_name]
        scene.frame_set(frame)
        bpy.context.view_layer.update()
        render_path = os.path.join(
            OUTPUT_DIR,
            f"MONSTER_{species.upper()}_{action_name.upper()}_{sample_name.upper()}_{preview_tag}.png")
        scene.render.filepath = render_path
        bpy.ops.render.render(write_still=True)
        render_paths.append(render_path)
        preview_clips[f"{species}_{action_name}_{sample_name}"] = {
            "frames": clip["frames"],
            "seconds": round(clip["frames"] / blocking.FPS, 3),
            "loop": clip["loop"],
            "preview_frame": frame,
            "preview": os.path.relpath(render_path, REPO_ROOT).replace("\\", "/"),
        }

    sheet_path = combine_sheet(species, action_names, render_paths, resolution)
    preview_clips["sheet"] = os.path.relpath(sheet_path, REPO_ROOT).replace("\\", "/")

    for action_name in action_names:
        clip_name = f"{species}_{action_name}"
        out_path = os.path.join(STAGING_DIR, f"{clip_name}.rbxmx")
        blocking.export_rbxmx(arm, species, action_name, clips[action_name], out_path)
    clip_manifest = {
        "monster": species,
        "fps": blocking.FPS,
        "clips": {
            f"{species}_{action_name}": {
                "frames": clips[action_name]["frames"],
                "seconds": round(clips[action_name]["frames"] / blocking.FPS, 3),
                "loop": clips[action_name]["loop"],
            }
            for action_name in ACTION_ORDER
        },
        "previews": preview_clips,
    }
    manifest_path = os.path.join(STAGING_DIR, f"{species}_clips.json")
    with open(manifest_path, "w", encoding="utf-8") as manifest_file:
        json.dump(clip_manifest, manifest_file, indent=2)

    print(f"PREVIEW_READY | {species} | {sheet_path}", flush=True)
    print(f"BAKE_STAGED | {species} | {STAGING_DIR}", flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--species", default="all")
    parser.add_argument("--actions", default=",".join(ACTION_ORDER))
    parser.add_argument("--resolution", type=int, default=512)
    parser.add_argument("--samples", type=int, default=16)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])

    species_names = list(blocking.PROFILES) if args.species.lower() == "all" else [args.species]
    action_names = tuple(action.strip() for action in args.actions.split(",") if action.strip())
    if not action_names or any(action not in ACTION_ORDER for action in action_names):
        raise SystemExit(f"Unknown action selection: {args.actions}")
    for species in species_names:
        if species not in MODEL_BY_SPECIES:
            raise SystemExit(f"Unknown monster species: {species}")
        process_species(species, args.resolution, args.samples, action_names)


if __name__ == "__main__":
    main()
