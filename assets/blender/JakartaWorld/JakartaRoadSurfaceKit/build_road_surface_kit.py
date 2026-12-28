"""Build the Sculta road kit with procedural PBR maps and EEVEE previews.

Run with Blender 5.2:
  blender -b --factory-startup -P build_road_surface_kit.py -- [--res 1024]
"""

import argparse
import json
import math
import os

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix, Vector


HERE = os.path.dirname(os.path.abspath(__file__))
ASSET_KEY = "JakartaRoadSurfaceKit"
RAW_GLB = os.path.join(HERE, "road_surface_kit_sculta_raw.glb")
OUT_GLB = os.path.join(HERE, "road_surface_kit.glb")
UPLOAD_GLB = os.path.join(HERE, "road_surface_kit_upload.glb")
OUT_BLEND = os.path.join(HERE, "road_surface_kit.blend")
TEXTURE_DIR = os.path.join(HERE, "textures")
RENDER_DIR = os.path.join(HERE, "renders")
METRICS = os.path.join(HERE, "road_surface_kit_metrics.json")
FAMILIES = ("Asphalt", "Paint")
MAP_KINDS = ("Albedo", "Normal", "Metalness", "Roughness")


def parse_args():
    argv = __import__("sys").argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--res", type=int, default=1024)
    parser.add_argument("--samples", type=int, default=48)
    return parser.parse_args(argv)


def periodic_noise(res, cells, seed):
    rng = np.random.default_rng(seed)
    grid = rng.random((cells, cells)).astype(np.float32)
    coord = np.arange(res, dtype=np.float32) * (cells / res)
    base = np.floor(coord).astype(np.int32)
    frac = coord - base
    frac = frac * frac * (3.0 - 2.0 * frac)
    x0 = base % cells
    x1 = (x0 + 1) % cells
    y0 = base % cells
    y1 = (y0 + 1) % cells
    tx = frac[None, :]
    ty = frac[:, None]
    a = grid[y0[:, None], x0[None, :]]
    b = grid[y0[:, None], x1[None, :]]
    c = grid[y1[:, None], x0[None, :]]
    d = grid[y1[:, None], x1[None, :]]
    return ((a * (1.0 - tx) + b * tx) * (1.0 - ty) +
            (c * (1.0 - tx) + d * tx) * ty)


def normal_from_height(height, strength):
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack((nx / length, ny / length, nz / length), axis=-1) * 0.5 + 0.5


def build_maps(family, res):
    if family == "Asphalt":
        broad = periodic_noise(res, 6, 841)
        medium = periodic_noise(res, 42, 842)
        fine = periodic_noise(res, 224, 843)
        grain = periodic_noise(res, 512, 844)
        height = broad * 0.45 + medium * 0.32 + fine * 0.18 + grain * 0.05
        value = 0.068 + broad * 0.024 + medium * 0.026 + fine * 0.018 + grain * 0.007
        albedo = np.stack((value * 1.04, value, value * 0.94), axis=-1)
        rough = 0.84 + broad * 0.08 + fine * 0.06
        normal = normal_from_height(height, 8.0)
    else:
        broad = periodic_noise(res, 5, 951)
        medium = periodic_noise(res, 36, 952)
        fine = periodic_noise(res, 256, 953)
        wear = np.clip((0.3 - broad) * 1.2 + (0.23 - fine) * 0.35, 0.0, 0.28)
        value = 0.78 + medium * 0.045 + fine * 0.025 - wear
        albedo = np.stack((value, value * 0.99, value * 0.91), axis=-1)
        rough = 0.78 + medium * 0.12 + fine * 0.06
        height = broad * 0.55 + medium * 0.3 + fine * 0.15
        normal = normal_from_height(height, 2.0)

    albedo = np.clip(albedo, 0.0, 1.0)
    normal = np.clip(normal, 0.0, 1.0)
    rough = np.clip(rough, 0.0, 1.0)
    metalness = np.zeros((res, res), dtype=np.float32)
    return {
        "Albedo": albedo,
        "Normal": normal,
        "Metalness": metalness,
        "Roughness": rough,
    }


def linear_to_srgb(linear):
    linear = np.clip(linear, 0.0, 1.0)
    return np.where(linear <= 0.0031308, linear * 12.92, 1.055 * np.power(linear, 1.0 / 2.4) - 0.055)


def save_image(name, pixels, res, non_color):
    image = bpy.data.images.new(name, width=res, height=res, alpha=False, float_buffer=False)
    image.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    if pixels.ndim == 2:
        rgb = np.repeat(pixels[:, :, None], 3, axis=2)
    else:
        rgb = pixels
    # Byte images store pixel values as-is, so linear albedo must be encoded or 0.07 asphalt reads as near-black.
    if not non_color:
        rgb = linear_to_srgb(rgb)
    rgba = np.concatenate((rgb, np.ones((res, res, 1), dtype=np.float32)), axis=2)
    image.pixels.foreach_set(rgba.astype(np.float32).reshape(-1))
    image.filepath_raw = os.path.join(TEXTURE_DIR, f"{name}.png")
    image.file_format = "PNG"
    image.save()
    return image


def make_material(family, images):
    material = bpy.data.materials.new(f"{family}_RoadPBR")
    material.use_nodes = True
    material.node_tree.nodes.clear()
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    output = nodes.new("ShaderNodeOutputMaterial")
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    uv = nodes.new("ShaderNodeTexCoord")
    links.new(shader.outputs["BSDF"], output.inputs["Surface"])

    def texture(kind):
        image_node = nodes.new("ShaderNodeTexImage")
        image_node.image = images[kind]
        image_node.interpolation = "Linear"
        image_node.extension = "REPEAT"
        links.new(uv.outputs["UV"], image_node.inputs["Vector"])
        return image_node

    links.new(texture("Albedo").outputs["Color"], shader.inputs["Base Color"])
    links.new(texture("Metalness").outputs["Color"], shader.inputs["Metallic"])
    links.new(texture("Roughness").outputs["Color"], shader.inputs["Roughness"])
    normal = nodes.new("ShaderNodeNormalMap")
    links.new(texture("Normal").outputs["Color"], normal.inputs["Color"])
    links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    material.diffuse_color = (0.12, 0.13, 0.14, 1.0) if family == "Asphalt" else (0.72, 0.70, 0.64, 1.0)
    return material


def box_project_uv(obj, tile_studs):
    mesh = obj.data
    uv_layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for polygon in mesh.polygons:
        normal = polygon.normal
        axis = max(range(3), key=lambda i: abs(normal[i]))
        for loop_index in polygon.loop_indices:
            vertex = mesh.vertices[mesh.loops[loop_index].vertex_index].co
            if axis == 2:
                uv = (vertex.x / tile_studs, vertex.y / tile_studs)
            elif axis == 1:
                uv = (vertex.x / tile_studs, vertex.z / tile_studs)
            else:
                uv = (vertex.y / tile_studs, vertex.z / tile_studs)
            uv_layer.data[loop_index].uv = uv


def import_meshes():
    if not os.path.isfile(RAW_GLB):
        raise FileNotFoundError(f"Sculta output not found: {RAW_GLB}")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=RAW_GLB)
    objects = []
    for obj in list(bpy.data.objects):
        if obj.type != "MESH":
            continue
        matrix = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = matrix
        obj.data = obj.data.copy()
        obj.data.transform(obj.matrix_world)
        obj.matrix_world = Matrix.Identity(4)
        base_name = obj.name.split(".")[0]
        family = base_name.rsplit("_", 1)[-1]
        if family not in FAMILIES:
            raise RuntimeError(f"Unexpected Sculta mesh: {obj.name}")
        obj.name = base_name
        obj.data.name = base_name
        for polygon in obj.data.polygons:
            polygon.use_smooth = False
        obj.data.materials.clear()
        while obj.data.uv_layers:
            obj.data.uv_layers.remove(obj.data.uv_layers[0])
        box_project_uv(obj, 32.0 if family == "Asphalt" else 16.0)
        objects.append((obj, family))
    if len(objects) != 36:
        raise RuntimeError(f"Expected 36 Sculta meshes, imported {len(objects)}")
    return objects


def make_world_and_lights(scene, samples):
    engine_ids = {item.identifier for item in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engine_ids else "BLENDER_EEVEE_NEXT"
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = samples
    if hasattr(scene.eevee, "use_shadows"):
        scene.eevee.use_shadows = True
    if hasattr(scene.eevee, "use_raytracing"):
        scene.eevee.use_raytracing = True
    scene.view_settings.view_transform = "AgX"
    # Medium High Contrast plus the dim softbox crushed 0.11-albedo asphalt to near-black; lift exposure for review.
    scene.view_settings.look = "AgX - Base Contrast"
    scene.view_settings.exposure = 1.3
    scene.world = bpy.data.worlds.new("JakartaRoadWorld")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    if background is None:
        background = scene.world.node_tree.nodes.new("ShaderNodeBackground")
        output = scene.world.node_tree.nodes.new("ShaderNodeOutputWorld")
        scene.world.node_tree.links.new(background.outputs["Background"], output.inputs["Surface"])
    background.inputs["Color"].default_value = (0.28, 0.31, 0.36, 1.0)
    background.inputs["Strength"].default_value = 0.75

    light_data = bpy.data.lights.new("Softbox", type="AREA")
    light_data.energy = 18000
    light_data.shape = "DISK"
    light_data.size = 95
    light = bpy.data.objects.new("Softbox", light_data)
    scene.collection.objects.link(light)
    light.location = (-90, -110, 150)
    light.rotation_euler = (math.radians(26), 0.0, math.radians(-38))

    ground_material = bpy.data.materials.new("PreviewGround")
    ground_material.diffuse_color = (0.28, 0.29, 0.28, 1.0)
    # New materials are node-based in Blender 5, so the render ignores diffuse_color unless the BSDF is set too.
    ground_material.use_nodes = True
    ground_bsdf = ground_material.node_tree.nodes.get("Principled BSDF")
    if ground_bsdf is not None:
        ground_bsdf.inputs["Base Color"].default_value = (0.28, 0.29, 0.28, 1.0)
        ground_bsdf.inputs["Roughness"].default_value = 0.95
    bpy.ops.mesh.primitive_plane_add(size=360, location=(0, 0, -0.08))
    ground = bpy.context.active_object
    ground.name = "_PreviewGround"
    ground.data.materials.append(ground_material)
    ground.hide_select = True


def model_points(objects):
    points = []
    for obj, _ in objects:
        points.extend(obj.matrix_world @ vertex.co for vertex in obj.data.vertices)
    if not points:
        raise RuntimeError("No road-kit vertices to frame")
    return points


def render_camera(scene, points, rotation, filename, margin=0.08):
    camera_data = bpy.data.cameras.new("RoadKitPreviewCamera")
    camera_data.type = "ORTHO"
    camera = bpy.data.objects.new("RoadKitPreviewCamera", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 1000
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    centre = sum(points, Vector()) / len(points)
    rotation_matrix = rotation.to_matrix()
    inverse_rotation = rotation_matrix.transposed()
    local_points = [inverse_rotation @ (point - centre) for point in points]
    xs = [point.x for point in local_points]
    ys = [point.y for point in local_points]
    zs = [point.z for point in local_points]
    aspect = scene.render.resolution_x / scene.render.resolution_y
    usable = 1.0 - margin * 2.0
    width = max(xs) - min(xs)
    height = max(ys) - min(ys)
    camera_data.sensor_fit = "HORIZONTAL"
    camera_data.ortho_scale = max(width, height * aspect) / usable
    depth = max(zs) - min(zs)
    camera_data.clip_start = 0.1
    camera_data.clip_end = depth + 300.0
    distance = depth + 100.0
    camera.rotation_mode = "QUATERNION"
    camera.rotation_quaternion = rotation
    camera.location = centre + rotation_matrix @ Vector((0.0, 0.0, distance))
    scene.render.filepath = os.path.join(RENDER_DIR, filename)
    bpy.context.view_layer.update()

    projected = [world_to_camera_view(scene, camera, point) for point in points]
    bounds = {
        "ndcX": [round(min(p.x for p in projected), 4), round(max(p.x for p in projected), 4)],
        "ndcY": [round(min(p.y for p in projected), 4), round(max(p.y for p in projected), 4)],
    }
    bounds["allInsideFrame"] = (
        bounds["ndcX"][0] >= margin - 0.01 and bounds["ndcX"][1] <= 1.0 - margin + 0.01
        and bounds["ndcY"][0] >= margin - 0.01 and bounds["ndcY"][1] <= 1.0 - margin + 0.01
        and min(p.z for p in projected) > camera_data.clip_start
    )
    if not bounds["allInsideFrame"]:
        camera_data.ortho_scale *= 1.12
        bpy.context.view_layer.update()
        projected = [world_to_camera_view(scene, camera, point) for point in points]
        bounds = {
            "ndcX": [round(min(p.x for p in projected), 4), round(max(p.x for p in projected), 4)],
            "ndcY": [round(min(p.y for p in projected), 4), round(max(p.y for p in projected), 4)],
            "allInsideFrame": all(0.0 <= p.x <= 1.0 and 0.0 <= p.y <= 1.0 and p.z > camera_data.clip_start for p in projected),
        }
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera, do_unlink=True)
    bpy.data.cameras.remove(camera_data)
    if not bounds["allInsideFrame"]:
        raise RuntimeError(f"Camera crop check failed for {filename}: {bounds}")
    return bounds


def export_glb(objects, path, with_materials):
    bpy.ops.object.select_all(action="DESELECT")
    for obj, _ in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0][0]
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_image_format="AUTO",
        export_materials="EXPORT" if with_materials else "NONE",
    )
    bpy.ops.object.select_all(action="DESELECT")


def collect_metrics(objects, res, camera_reports, image_paths):
    points = model_points(objects)
    lo = Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points)))
    hi = Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points)))
    vertices = triangles = 0
    for obj, _ in objects:
        vertices += len(obj.data.vertices)
        obj.data.calc_loop_triangles()
        triangles += len(obj.data.loop_triangles)
    size = hi - lo
    centre = (hi + lo) * 0.5
    return {
        "asset": ASSET_KEY,
        "moduleMeshes": len(objects),
        "families": list(FAMILIES),
        "verts": vertices,
        "tris": triangles,
        "boundsBlenderStuds": {"min": list(lo), "max": list(hi)},
        "sizeStuds": [round(size.x, 4), round(size.z, 4), round(size.y, 4)],
        "pivotOffsetStuds": [round(centre.x, 4), round(centre.z, 4), round(-centre.y, 4)],
        "textureResolution": res,
        "maps": image_paths,
        "renders": camera_reports,
        "fileBytes": os.path.getsize(OUT_GLB),
        "uploadFile": os.path.basename(UPLOAD_GLB),
    }


def main():
    args = parse_args()
    if args.res < 256 or args.res > 4096:
        raise ValueError("--res must be between 256 and 4096")
    os.makedirs(TEXTURE_DIR, exist_ok=True)
    os.makedirs(RENDER_DIR, exist_ok=True)

    objects = import_meshes()
    images_by_family = {}
    image_paths = {}
    for family in FAMILIES:
        maps = build_maps(family, args.res)
        images = {}
        image_paths[family] = {}
        for kind in MAP_KINDS:
            name = f"{ASSET_KEY}_{family}_{kind}"
            image = save_image(name, maps[kind], args.res, non_color=(kind != "Albedo"))
            images[kind] = image
            image_paths[family][kind] = os.path.relpath(image.filepath_raw, HERE)
        images_by_family[family] = images

    materials = {family: make_material(family, images_by_family[family]) for family in FAMILIES}
    for obj, family in objects:
        obj.data.materials.append(materials[family])

    scene = bpy.context.scene
    scene.eevee.taa_render_samples = args.samples
    make_world_and_lights(scene, args.samples)
    points = model_points(objects)
    os.makedirs(RENDER_DIR, exist_ok=True)
    iso_rotation = Vector((-0.65, -0.75, -0.55)).to_track_quat("-Z", "Y")
    top_rotation = Matrix.Identity(4).to_quaternion()
    camera_reports = {
        "full_kit_iso": render_camera(scene, points, iso_rotation, "preview_road_surface_kit_iso.png"),
        "full_kit_top": render_camera(scene, points, top_rotation, "preview_road_surface_kit_top.png"),
    }

    export_glb(objects, OUT_GLB, with_materials=True)
    export_glb(objects, UPLOAD_GLB, with_materials=False)
    metrics = collect_metrics(objects, args.res, camera_reports, image_paths)
    if not all(report["allInsideFrame"] for report in camera_reports.values()):
        raise RuntimeError("One or more EEVEE cameras cropped the road kit")
    with open(METRICS, "w", encoding="utf-8") as file:
        json.dump(metrics, file, indent=2)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND, compress=True)
    print("[road-kit-done]", json.dumps({
        "sizeStuds": metrics["sizeStuds"],
        "verts": metrics["verts"],
        "tris": metrics["tris"],
        "fileBytes": metrics["fileBytes"],
        "allInsideFrame": all(report["allInsideFrame"] for report in camera_reports.values()),
    }))


if __name__ == "__main__":
    main()
