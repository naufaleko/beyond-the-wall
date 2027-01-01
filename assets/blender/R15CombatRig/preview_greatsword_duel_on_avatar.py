"""
Shows the Solaris Blade duel clips on Mr_MirAcle72's own body instead of the block rig.

The clips are baked on the block rig, whose legs are shorter and shoulders wider. The game refits them with
TwoHandGripSolver.luau (arms) and RetargetSolver.luau (legs). The arms here are the same sums; the legs are a close
stand-in, so judge planted feet in Studio.

    blender -b --factory-startup ../MyAvatar/person_studs.blend -P preview_greatsword_duel_on_avatar.py -- --out=DIR
        [--clips=GS_DuelAttack_Right,...] [--film] [--sheet]
"""

import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
import build_r15_greatsword_duel as gs

AVATAR = json.load(open(os.path.join(SCRIPT_DIR, "..", "MyAvatar", "avatar_meshes.json"), encoding="utf-8"))
REF = gs.PIVOT
SHOE = 0.141
REACH = 0.98
UP = Vector((0, 1, 0))


def att(part: str, name: str) -> Vector:
    return Vector(AVATAR["parts"][part]["attachments"][name])


def ref_world(basis: dict) -> dict:
    fr = {}
    for name, parent, _ in gs.pilot.R15_BONES[1:]:
        loc, q = basis[name]
        pos, rot = fr.get(parent, (REF["HumanoidRootPart"], Matrix.Identity(3)))
        fr[name] = (pos + rot @ (REF[name] - REF[parent] + loc), rot @ q.to_matrix())
    return fr


def two_bone(root: Vector, target: Vector, up: Vector, low: Vector, pole: Vector, flex: float):
    """Hinge on X. `up` and `low` are the bones' own offsets, `flex` is +1 for an elbow and -1 for a knee."""
    d = target - root
    dist = min(max(d.length, 0.35), (up.length + low.length) * 0.995)
    a, b = up.y * low.y + up.z * low.z, up.z * low.y - up.y * low.z
    c = (dist * dist - up.dot(up) - low.dot(low)) * 0.5 - up.x * low.x
    bend = math.atan2(b, a) + flex * math.acos(max(-1.0, min(1.0, c / math.hypot(a, b))))
    hinge = Matrix.Rotation(bend, 3, "X")
    n = d.normalized()
    pole = (pole - n * pole.dot(n)).normalized()
    ld = (up + hinge @ low).normalized()
    lp = (Vector((0, 0, 1)) - ld * ld.z).normalized()
    m = lambda x, y: Matrix((x, y, x.cross(y))).transposed()
    return m(n, pole) @ m(ld, lp).inverted(), hinge


def fit_legs(basis: dict, fr: dict, out: dict) -> Vector:
    chain = (att("RightUpperLeg", "RightHipRigAttachment") - att("RightUpperLeg", "RightKneeRigAttachment")).length + (
        att("RightLowerLeg", "RightKneeRigAttachment") - att("RightLowerLeg", "RightAnkleRigAttachment")
    ).length
    k = chain / (gs.LEG["Right"][1] + gs.LEG["Right"][2])
    loc, q = basis["LowerTorso"]
    lt_pos, lt_rot = att("LowerTorso", "RootRigAttachment") + UP * SHOE + loc * k, q.to_matrix()
    out["LowerTorso"] = (loc * k, q)
    for side in ("Left", "Right"):
        ankle, foot = fr[side + "Foot"]
        sole = ankle - foot @ (UP * gs.ANKLE)
        height = att(side + "Foot", side + "AnkleRigAttachment").y + SHOE
        low_ref = min((sole + foot @ Vector((0, 0, z))).y for z in (-0.67, 0.47))
        target = sole * k + foot @ (UP * height)
        low = min((target + foot @ Vector((0, -height, z))).y for z in (-0.95, 0.5))
        target.y += low_ref * k - low
        hip = lt_pos + lt_rot @ (att("LowerTorso", side + "HipRigAttachment") - att("LowerTorso", "RootRigAttachment"))
        up = att(side + "UpperLeg", side + "KneeRigAttachment") - att(side + "UpperLeg", side + "HipRigAttachment")
        lo = att(side + "LowerLeg", side + "AnkleRigAttachment") - att(side + "LowerLeg", side + "KneeRigAttachment")
        d = target - hip
        full = up.length + lo.length
        soft, room = 0.95 * full, 0.045 * full
        if d.length > soft:
            target = hip + d.normalized() * (soft + room * (1 - math.exp(-(d.length - soft) / room)))
        upper, hinge = two_bone(hip, target, up, lo, fr[side + "UpperLeg"][1].col[2], -1.0)
        out[side + "UpperLeg"] = (Vector(), (lt_rot.inverted() @ upper).to_quaternion())
        out[side + "LowerLeg"] = (Vector(), hinge.to_quaternion())
        out[side + "Foot"] = (Vector(), ((upper @ hinge).inverted() @ foot).to_quaternion())


def fit_arms(basis: dict, out: dict):
    arms = {}
    for side, s in (("Right", 1.0), ("Left", -1.0)):
        sh = Vector((1.32 * s, 0, 0))
        up = basis[side + "UpperArm"][1].to_matrix()
        lo = up @ basis[side + "LowerArm"][1].to_matrix()
        hand = lo @ basis[side + "Hand"][1].to_matrix()
        wrist = sh + up @ Vector((0, -0.97, 0)) + lo @ Vector((0, -0.77, 0))
        g = lambda part, name: att(side + part, side + name)
        arms[side] = {
            "upper": up, "hand": hand, "fist": wrist + hand @ Vector((0, -0.34, 0)), "reach": wrist - sh,
            "S": att("UpperTorso", side + "ShoulderRigAttachment"),
            "U": g("UpperArm", "ElbowRigAttachment") - g("UpperArm", "ShoulderRigAttachment"),
            "L": g("LowerArm", "WristRigAttachment") - g("LowerArm", "ElbowRigAttachment"),
            "W": g("Hand", "WristRigAttachment") - g("Hand", "GripAttachment"),
        }
    r, l = arms["Right"], arms["Left"]
    tool = r["hand"] @ gs.HAND_TO_TOOL
    mid = (r["S"] + l["S"]) / 2
    half = abs(r["S"].x - l["S"].x) / 2
    scale = (r["U"].length + r["L"].length) / 1.74
    grip = mid + Vector((r["fist"].x * half / 1.32, r["fist"].y * scale, r["fist"].z * scale))
    size, depth = Vector(AVATAR["parts"]["UpperTorso"]["size"]), AVATAR["parts"]["RightHand"]["size"][2]
    to_left = tool @ Vector((0, -max(0.5, min(0.78, depth * 0.75)), 0))
    front, push = Vector(AVATAR["parts"]["UpperTorso"]["center"]).z - size.z / 2 - depth * 0.35, 0.0
    clamp = lambda v: max(0.0, min(1.0, v))
    for p in (grip, grip + to_left):
        push = max(push, clamp((mid.y + 0.6 - p.y) / 0.4) * clamp((size.x / 2 + 0.35 - abs(p.x)) / 0.35) * max(0.0, p.z - front))
    grip.z -= push
    offs = (r["hand"] @ r["W"], to_left + l["hand"] @ l["W"])
    for _ in range(10):
        moved = 0.0
        for arm, off in zip((r, l), offs):
            d = grip + off - arm["S"]
            over = d.length - (arm["U"].length + arm["L"].length) * REACH
            if over > 0:
                grip -= d.normalized() * over
                moved += over
        if moved < 1e-3:
            break
    for side, arm, off in (("Right", r, offs[0]), ("Left", l, offs[1])):
        target = grip + off
        swing = arm["reach"].normalized().rotation_difference((target - arm["S"]).normalized()).to_matrix()
        upper, hinge = two_bone(arm["S"], target, arm["U"], arm["L"], swing @ arm["upper"].col[2], 1.0)
        out[side + "UpperArm"] = (Vector(), upper.to_quaternion())
        out[side + "LowerArm"] = (Vector(), hinge.to_quaternion())
        out[side + "Hand"] = (Vector(), ((upper @ hinge).inverted() @ arm["hand"]).to_quaternion())


def refit(basis: dict) -> dict:
    out = {n: basis[n] for n in ("UpperTorso", "Head")}
    fit_legs(basis, ref_world(basis), out)
    fit_arms(basis, out)
    return out


def mount_sword(rig):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=gs.SWORD_GLB)
    grip = att("RightHand", "RightGripAttachment") - att("RightHand", "RightWristRigAttachment")
    tool = rig.matrix_world @ rig.data.bones["RightHand"].matrix_local @ Matrix.Translation(grip) @ gs.HAND_TO_TOOL.to_4x4()
    seat = tool @ Matrix.Rotation(math.radians(-90), 4, "X")
    for o in [o for o in bpy.data.objects if o not in before and o.type == "MESH"]:
        world = seat @ o.matrix_world
        # The "bone relative" way of parenting changes the bone itself and throws the avatar's own hand off
        o.parent, o.parent_type, o.parent_bone = rig, "BONE", "RightHand"
        bpy.context.view_layer.update()
        o.matrix_world = world


def stage():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 12
    world = bpy.data.worlds.new("Stage")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.62, 0.65, 0.7, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.3
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 4.0, (0.7, 0.3, 0.5)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    for o in (sun, cam):
        scene.collection.objects.link(o)
    scene.camera = cam
    bpy.ops.mesh.primitive_plane_add(size=80)
    mat = bpy.data.materials.new("Floor")
    mat.use_nodes = True
    nt = mat.node_tree
    checker = nt.nodes.new("ShaderNodeTexChecker")
    checker.inputs["Scale"].default_value = 40
    checker.inputs["Color1"].default_value, checker.inputs["Color2"].default_value = (0.36, 0.38, 0.4, 1), (0.42, 0.44, 0.46, 1)
    coord = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(coord.outputs["UV"], checker.inputs["Vector"])
    nt.links.new(checker.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    bpy.context.object.data.materials.append(mat)


# The avatar faces -Y. Game: behind the right shoulder, as in the duel camera.
VIEWS = {"side": ((-22, -2, 5.2), (0, -1.0, 3.7), 30), "front": ((6.5, -19, 6.5), (0, -1, 3.7), 32), "game": ((-3.4, 12.5, 8.0), (0, -3, 4.2), 50)}


def shoot(view: str, path: str, w: int, h: int):
    scene, cam = bpy.context.scene, bpy.context.scene.camera
    loc, look, fov = VIEWS[view]
    cam.location = Vector(loc)
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam.data.angle = math.radians(fov)
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1 :]
    opt = dict(a[2:].split("=", 1) for a in args if "=" in a)
    out = opt["out"]
    rig = bpy.data.objects["Person"]
    mount_sword(rig)
    stage()
    bpy.context.scene.render.fps = gs.FPS
    left_rel = gs.left_hand_relation(gs.LEFT_SLANT)
    acts = {}
    for n in ("Right", "Left", "Top"):
        for kind in (None, "light", "heavy"):
            key = f"GS_DuelGuard_{n}" if kind is None else f"GS_DuelAttack_{n}" + ("_Heavy" if kind == "heavy" else "")
            if "clips" in opt and key not in opt["clips"].split(","):
                continue
            clip = gs.solve_clip(n, kind, left_rel)
            acts[key] = (gs.make_action(rig, {"key": key}, [refit(b) for b in clip["solved"]]), clip, kind)
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = 0, 95
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "greatsword_duel_avatar.blend"), copy=True)
    root0 = rig.location.copy()
    for key, (act, clip, kind) in acts.items():
        rig.animation_data.action = act
        rig.animation_data.action_slot = act.slots[0]

        def pose(f):
            bpy.context.scene.frame_set(f)
            # The game moves the body with the lunge; without it the standing foot would look as if it slides.
            rig.location = root0 + Vector((0, -clip["moved"][f] * 1.245, 0))

        if "--sheet" in args and kind:
            b = gs.TIMES[kind]["blade"]
            frames = [0, round(b[2]), round(b[3]), round(b[4]), round(b[5]), round((b[6] + b[7]) / 2)]
            tiles = []
            for view in ("side", "front", "game"):
                for f in frames:
                    pose(f)
                    p = os.path.join(out, "cell.png")
                    shoot(view, p, 300, 300)
                    img = bpy.data.images.load(p)
                    px = np.empty(300 * 300 * 4, dtype=np.float32)
                    img.pixels.foreach_get(px)
                    bpy.data.images.remove(img)
                    tiles.append(px.reshape(300, 300, 4))
            rows = [np.concatenate(tiles[i : i + 6], axis=1) for i in (12, 6, 0)]
            sheet = np.concatenate(rows, axis=0)
            img = bpy.data.images.new("Sheet", width=1800, height=900)
            img.pixels.foreach_set(sheet.ravel())
            img.filepath_raw, img.file_format = os.path.join(out, f"sheet_{key}.png"), "PNG"
            img.save()
        if "--film" in args and kind:
            for view in ("side", "game"):
                d = os.path.join(out, "film", key, view)
                os.makedirs(d, exist_ok=True)
                for i, f in enumerate(range(0, gs.TIMES[kind]["n"] + 1, 2)):
                    pose(f)
                    shoot(view, os.path.join(d, f"{i:03d}.png"), 480, 480)
    print("AVATAR_DONE")


if __name__ == "__main__":
    main()
