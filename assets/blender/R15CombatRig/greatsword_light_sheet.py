"""
Left and right light attack of the Solaris Blade from the 12 poses of assets/pose_sheets/greatsword/light_*_4x3.jpg.

The left sheet gives the frames, legs, hand heights and blade slant. It draws the chest to the wrong side in cells 2, 3, 4,
6 and 7, so the turn of the body comes from the exact poses in refs/light_refs_poses.json instead.

    blender -b --factory-startup ../MyAvatar/person_studs.blend -P greatsword_light_sheet.py -- --out=DIR [--side=Right] [--end=Left,Right] [--sheet] [--film] [--path=FILE.luau]
    blender -b --factory-startup -P greatsword_light_sheet.py -- --out=DIR [--side=Right] --export
"""

import json
import math
import os
import re
import sys

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
import build_r15_greatsword_duel as gs
import preview_greatsword_duel_on_avatar as pv

# The joint limits come from the same file that judges the result, so solver and check cannot disagree
sys.path.insert(0, os.environ.get("HUMAN_LIMITS_DIR") or os.path.expanduser("~/.claude/skills/video-model-to-editable-animation/scripts"))
import human_limits as hl

N = 67
HIT = 7
PASS = 6
# Same units as POSES in build_r15_greatsword_duel.py. The first and last row are the guard clip itself.
# Rows: three poses back, the loaded pose, the heave that lets go, two on the way, the hit, the follow-through, the weight at rest.
FRAMES = (0, 10, 17, 25, 32.5, 35.5, 38, 40, 42.5, 47)
# Evenly spaced poses made a swing without force. The hips go first, then chest and fists, and the blade whips through last.
TIMES = {
    "hips": (0, 8, 14, 22, 26.5, 30.5, 34, 37.5, 41.5, 48),
    "waist": (0, 9, 15, 23, 28.5, 32.5, 36, 39, 42.5, 48),
    "grip": (0, 10, 16, 24, 31, 34.5, 37.5, 40, 42.5, 47),
    "blade": FRAMES,
}
ROWS = {
    "hips": [(-0.07, -0.18, -0.34, -2, 24, 1), (-0.10, -0.30, -0.40, 0, 36, 3), (-0.13, -0.40, -0.46, 2, 45, 4), (-0.11, -0.34, -0.40, 0, 44, 4), (-0.03, 0.02, -0.50, -8, 24, 0), (0.04, 0.22, -0.68, -13, -4, -4), (0.06, 0.26, -0.76, -13, -18, -4), (0.07, 0.30, -0.86, -14, -27, -4), (0.08, 0.30, -0.86, -13, -33, -3)],
    "waist": [(0, 22, 1), (3, 32, 3), (4, 38, 5), (3, 42, 6), (-4, 36, 3), (-9, 12, -2), (-12, -8, -5), (-12, -22, -6), (-8, -36, -4)],
    "grip": [(-0.22, 1.04, -0.20), (-0.30, 0.98, 0.05), (-0.34, 0.94, 0.20), (-0.34, 0.92, 0.24), (-0.28, 1.02, 0.12), (-0.10, 1.30, -0.10), (0.05, 1.50, -0.25), (0.30, 1.30, -0.62), (0.42, 1.08, -0.90)],
    "blade": [(-84, 76), (-125, 60), (-142, 48), (-140, 46), (-98, 34), (-48, 15), (0, -3), (62, -15), (104, -17)],
}
ENDS = {
    "Left": {
        "frames": (52, 57, 62, 67),
        "hips": [(0.08, 0.26, -0.78, -11, -24, -2), (0.04, 0.12, -0.56, -9, -6, -1), (0.00, 0.02, -0.40, -6, 6, 0)],
        "waist": [(-8, -29, -2), (-7, -10, -1), (-6, 4, 0)],
        "grip": [(0.36, 1.13, -0.80), (0.16, 1.24, -0.62), (-0.04, 1.18, -0.56)],
        "blade": [(92, -6), (36, 22), (-22, 49)],
    },
    "Right": {
        "frames": (55, 60, 67),
        "hips": [(0.09, 0.26, -0.76, -10, -31, -2), (0.07, 0.10, -0.50, -7, -22, -1)],
        "waist": [(-7, -33, -3), (-5, -22, -1)],
        "grip": [(0.36, 1.06, -0.84), (0.26, 1.08, -0.72)],
        "blade": [(106, -2), (90, 32)],
    },
}
# Cells 5, 7 and 9 of the right sheet are corrected: the hands stay at the shoulder while loaded, and the blade passes both sides of the body
RIGHT_ROWS = {
    "hips": [(0.07, -0.18, -0.34, -2, -26, -1), (0.10, -0.30, -0.40, 0, -37, -3), (0.13, -0.40, -0.46, 2, -46, -4), (0.11, -0.34, -0.40, 0, -45, -4), (0.03, 0.02, -0.50, -8, -26, 0), (-0.04, 0.22, -0.68, -13, 2, 4), (-0.08, 0.34, -0.84, -16, 20, 5), (-0.10, 0.40, -0.96, -17, 32, 5), (-0.10, 0.36, -0.90, -14, 38, 3)],
    "waist": [(0, -24, -1), (3, -34, -3), (4, -40, -5), (3, -44, -6), (-4, -40, -3), (-9, -18, 2), (-12, 2, 5), (-13, 19, 6), (-9, 35, 4)],
    "grip": [(0.24, 1.15, -0.05), (0.28, 1.20, 0.10), (0.30, 1.26, 0.16), (0.30, 1.26, 0.20), (0.30, 1.32, 0.10), (0.38, 1.54, -0.08), (0.26, 1.56, -0.30), (-0.20, 1.36, -0.40), (-0.28, 1.26, -0.40)],
    "blade": [(90, 74), (110, 62), (126, 52), (122, 48), (82, 33), (42, 14), (2, -3), (-66, -15), (-112, -20)],
}
RIGHT_ENDS = {
    "Right": {
        "frames": (52, 57, 62, 67),
        "hips": [(-0.08, 0.26, -0.78, -11, 24, 2), (-0.04, 0.12, -0.56, -9, 4, 1), (0.00, 0.02, -0.40, -6, -8, 0)],
        "waist": [(-8, 28, 2), (-7, 10, 1), (-6, -6, 0)],
        "grip": [(-0.32, 1.17, -0.66), (-0.16, 1.24, -0.62), (0.04, 1.18, -0.56)],
        "blade": [(-96, -7), (-38, 22), (22, 48)],
    },
}
# Dear on purpose: a handle that spins in the fists takes the weight out of the sword
ROLL_COST = 90.0
ARM_CALM = 40.0
# Frames around the hit in which the edge has to lead
BEFORE, AFTER = 2, 2
# The lower hand opens and lies differently along the handle in the wind-up and the follow-through; one fixed angle breaks its wrist
SLANT = ((0, 12, 20, 34, 46, 55, N), (gs.LEFT_SLANT, 105, 130, 130, 50, 55, gs.LEFT_SLANT))
RIGHT_SLANT = ((0, 12, 20, 40, 46, 57, N), (gs.LEFT_SLANT, 52, 42, 44, 125, 125, gs.LEFT_SLANT))
# --side=Right builds the other attack with the same timing
SIDE = "Right" if "--side=Right" in sys.argv else "Left"
if SIDE == "Right":
    ROWS, ENDS, SLANT = RIGHT_ROWS, RIGHT_ENDS, RIGHT_SLANT
SOFT = {"hips": 1.4, "waist": 1.2, "grip": 1.0, "blade": 0.8}


def table(end: str) -> tuple[dict, dict]:
    start, stop, tail = gs.POSES[SIDE], gs.POSES[end], ENDS[end]
    rows = {c: [start[c][0], *ROWS[c], *tail[c], stop[c][0]] for c in ROWS}
    times = {c: [*TIMES[c], *tail["frames"]] for c in ROWS}
    return rows, times


def lower_hand(f: float):
    return gs.left_hand_relation(float(gs.pchip(list(SLANT[0]), np.array(SLANT[1], float)[:, None], f)[0]))


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def arm_costs(fr: dict, side: str, wrist, hand_rot, swivel) -> np.ndarray:
    """gs.solve_arm for many candidates at once, priced by how far each joint is past what a person can do."""
    out = 1.0 if side == "Right" else -1.0
    chest = np.array(fr["UpperTorso"][1])
    s = np.array(gs.shoulder_of(fr, side))
    d = wrist - s
    dist = np.clip(np.linalg.norm(d, axis=-1), 0.35, 0.999 * (gs.UPPER_LEN + gs.LOWER_LEN))[:, None]
    n = unit(d)
    pole = chest @ np.array((0.55 * out, -1.0, 0.25))
    u = unit(pole - (n @ pole)[:, None] * n)
    a = (swivel * out)[:, None]
    u = u * np.cos(a) + np.cross(n, u) * np.sin(a)
    c = np.clip((gs.UPPER_LEN**2 + dist**2 - gs.LOWER_LEN**2) / (2 * gs.UPPER_LEN * dist), -1, 1)
    elbow = s + gs.UPPER_LEN * (c * n + np.sqrt(1 - c * c) * u)
    hand_at = s + n * dist
    up, low = unit(elbow - s), unit(hand_at - elbow)
    fold = unit(low - np.sum(low * up, -1, keepdims=True) * up)
    mirror = np.array((out, 1.0, 1.0))

    def see(v):
        q = v @ chest
        return np.stack([q[:, 0], -q[:, 2], q[:, 1]], -1) * mirror

    U, F, way = see(up), see(low), see(fold)
    bend = np.arccos(np.clip(np.sum(U * F, -1), -1, 1))[:, None]
    fore = hl.orth(way * np.cos(bend) - U * np.sin(bend), F)
    roll, v = hl.swing_twist(hl.T(hl.frame(F, fore)) @ hl.frame(see(-hand_rot[:, :, 1]), see(-hand_rot[:, :, 2])))
    w = np.maximum(np.hypot(v[:, 1], v[:, 2]), 1e-9)
    lean = np.degrees(np.arctan2(w, v[:, 0]))
    past = (
        hl.ARM.past(U), np.abs(hl.turned_too_far(U, way)), np.abs(hl.past(-roll, hl.FOREARM["palm_down"], hl.FOREARM["palm_up"])),
        hl.oval(-v[:, 2] / w * lean, v[:, 1] / w * lean, hl.WRIST["palm"], hl.WRIST["back"], hl.WRIST["thumb"], hl.WRIST["little"]),
    )
    cost = sum(0.25 * p + (p / 9.0) ** 2 for p in past) + (lean / 60) ** 2 + (roll / 110) ** 2
    for k in (0.0, 0.35, 0.7):
        p = elbow * (1 - k) + hand_at * k
        for box in ("UpperTorso", "Head"):
            center, half = gs.BOXES[box]
            pos, rot = fr[box]
            q = (p - np.array(pos)) @ np.array(rot) - np.array(center - gs.PIVOT[box])
            cost += 14 * np.maximum(0.0, np.min(np.array(half) + 0.28 - np.abs(q), -1))
    return cost


def hand_choices(g: Vector, tool, left_rel, swivels: list):
    (rw, rr), _ = gs.wrists(g, tool, left_rel, 0.0)
    left = [gs.wrists(g, tool, left_rel, tw)[1] for tw in swivels]
    k = len(swivels)
    sw = np.array(swivels)
    right = (np.repeat(np.array(rw)[None], k, 0), np.repeat(np.array(rr)[None], k, 0), sw)
    return right, (np.tile(np.array([list(w) for w, _ in left]), (k, 1)), np.tile(np.array([np.array(r) for _, r in left]), (k, 1, 1)), np.repeat(sw, k))


def cheapest(fr, grip, tool, left_rel) -> float:
    g = gs.reachable_grip(fr, grip, tool, left_rel, 0.0)
    right, left = hand_choices(g, tool, left_rel, gs.SWIVELS[::2])
    return float(arm_costs(fr, "Right", *right).min() + arm_costs(fr, "Left", *left).min()) + gs.sword_cost(fr, g, tool) + 14 * (g - grip).length


def solve_arms(path: list, first, last) -> np.ndarray:
    """As gs.solve_arms with the prices above. Both ends are the arms of the guard clips, so nothing jumps when one follows the other."""
    states = [(s, tw) for s in gs.SWIVELS for tw in gs.SWIVELS]
    r_costs, l_costs = [], []
    for f, (_, fr, tool, g) in enumerate(path):
        right, left = hand_choices(g, tool, lower_hand(f), gs.SWIVELS)
        r_costs.append(arm_costs(fr, "Right", *right))
        l_costs.append(arm_costs(fr, "Left", *left))
    for f, ang in ((0, first), (-1, last)):
        near = lambda a, b: abs((a - b + math.pi) % (2 * math.pi) - math.pi) < math.radians(8)
        r_costs[f] = np.array([0.0 if near(s, ang[0]) else 1e4 for s in gs.SWIVELS])
        l_costs[f] = np.array([0.0 if near(s, ang[1]) and near(tw, ang[2]) else 1e4 for s, tw in states])
    r_way = gs.viterbi(r_costs, [(s,) for s in gs.SWIVELS], ARM_CALM)
    l_way = gs.viterbi(l_costs, states, ARM_CALM)
    ang = np.unwrap(np.array([[gs.SWIVELS[r], *states[l]] for r, l in zip(r_way, l_way)]), axis=0)
    return gs.soften(ang, 2.0)


def guard_arms(end: str, left_rel) -> np.ndarray:
    p, tuned = gs.POSES[end], gs.tune(end, left_rel)
    torso = gs.torso_dict(p["hips"][0], p["waist"][0])
    fr, w = gs.place(torso, tuned["grip"][0])
    tool = gs.tool_rotation(gs.blade_dir(*p["blade"][0]), tuned["guard_edge"])
    return gs.solve_arms([(torso, fr, tool, gs.reachable_grip(fr, w, tool, left_rel, 0.0))], left_rel, True)[0]


def travel_of(dirs: list, f: int) -> Vector:
    v = dirs[f + 1] - dirs[f - 1]
    return (v - v.dot(dirs[f]) * dirs[f]).normalized()


def seat_grips(rows: dict, times: dict) -> list:
    """Moves the fists of every pose to the nearest place a block body can hold; the two guards stay as they are."""
    dirs = [gs.blade_dir(*b) for b in gs.track(times["blade"], rows["blade"], N, SOFT["blade"])]
    hit = int(times["blade"][HIT])
    base = [None] * len(dirs)
    base[hit] = travel_of(dirs, hit)
    for f in range(hit - 1, -1, -1):
        base[f] = gs.carry(base[f + 1], dirs[f + 1], dirs[f])
    for f in range(hit + 1, len(dirs)):
        base[f] = gs.carry(base[f - 1], dirs[f - 1], dirs[f])
    last = len(rows["grip"]) - 1
    grips, rolls = [Vector(g) for g in rows["grip"]], [0.0] * (last + 1)
    for i in [*range(HIT, 0, -1), *range(HIT + 1, last)]:
        f = int(times["blade"][i])
        blade = gs.blade_dir(*rows["blade"][i])
        edge = gs.carry(base[f], dirs[f], blade)
        near = 0.0 if i == HIT else rolls[i + 1] if i < HIT else rolls[i - 1]
        locked = i == HIT
        if i == PASS:
            v = travel_of(dirs, f)
            near = gs.roll_between(blade, edge, (v - v.dot(blade) * blade).normalized())
        torso = gs.torso_dict(rows["hips"][i], rows["waist"][i])
        first = grips[i].copy()

        def cost(gr, r):
            fr, w = gs.place(torso, gr)
            tool = gs.tool_rotation(blade, gs.turned(blade, edge, r))
            return cheapest(fr, w, tool, lower_hand(f)) + 7 * (gr - first).length ** 2 + 0.00015 * (r - near) ** 2

        best_g, best_r = first.copy(), near
        best = cost(best_g, best_r)
        for step, dr in ((0.24, 20), (0.12, 12), (0.06, 6)):
            for _ in range(3):
                old = best
                if not locked:
                    for r in range(int(near) - 80, int(near) + 81, 20) if step == 0.24 else (best_r - dr, best_r + dr):
                        if (c := cost(best_g, r)) < best:
                            best, best_r = c, float(r)
                for ax in range(3):
                    for sign in (-1, 1):
                        q = best_g.copy()
                        q[ax] += sign * step
                        if (c := cost(q, best_r)) < best:
                            best, best_g = c, q
                if best > old - 0.01:
                    break
        grips[i], rolls[i] = best_g, best_r
        print(f"SEAT | {f:2d} cost {best:6.2f} grip {[round(x, 2) for x in best_g]} moved {(best_g - first).length:.2f} roll {best_r:.0f}", flush=True)
    return [tuple(g) for g in grips]


def edges(end: str, blades: list, tips: list, placed: list, left_rel) -> list:
    """As gs.edges, but the clip may end in another guard than it starts from."""
    n, hit = len(blades), int(FRAMES[HIT])

    def way(f):
        v = tips[f + 1] - tips[f - 1]
        return (v - v.dot(blades[f]) * blades[f]).normalized()

    out = [None] * n
    out[hit] = way(hit)
    for f in range(hit - 1, -1, -1):
        out[f] = gs.carry(out[f + 1], blades[f + 1], blades[f])
    for f in range(hit + 1, n):
        out[f] = gs.carry(out[f - 1], blades[f - 1], blades[f])
    exact = {f: gs.roll_between(blades[f], out[f], way(f)) for f in range(hit - BEFORE, hit + AFTER)}
    exact[0] = gs.roll_between(blades[0], out[0], gs.tune(SIDE, left_rel)["guard_edge"])
    exact[n - 1] = gs.roll_between(blades[-1], out[-1], gs.tune(end, left_rel)["guard_edge"])
    turns = [math.radians(d) for d in range(-180, 180, 15)]
    marks = sorted({*range(0, hit - BEFORE, 2), *exact, *range(hit + AFTER, n, 2)})
    costs = []
    for f in marks:
        if f in exact:
            costs.append([0.0 if abs((math.degrees(a) - exact[f] + 180) % 360 - 180) <= 7.5 else 1e4 for a in turns])
        else:
            fr, w = placed[f]
            costs.append([cheapest(fr, w, gs.tool_rotation(blades[f], gs.turned(blades[f], out[f], math.degrees(a))), lower_hand(f)) for a in turns])
    path = np.degrees(np.unwrap([turns[k] for k in gs.viterbi(costs, [(a,) for a in turns], ROLL_COST)]))
    path = [v + (exact[f] - v + 180) % 360 - 180 if f in exact else v for f, v in zip(marks, path)]
    raw = np.array([gs.pchip(marks, np.array([[v] for v in path]), float(f)) for f in range(n)])
    calm = gs.soften(raw, 4.0)[:, 0]
    roll = [k + (raw[f, 0] - k) * max(0.0, 1 - max(0, hit - BEFORE + 1 - f, f - hit - AFTER + 3) / 9) for f, k in enumerate(calm)]
    return [gs.turned(b, e, k) for b, e, k in zip(blades, out, roll)]


def solve(end: str, left_rel) -> dict:
    rows, times = table(end)
    rows["grip"][0], rows["grip"][-1] = gs.tune(SIDE, left_rel)["grip"][0], gs.tune(end, left_rel)["grip"][0]
    rows["grip"] = seat_grips(rows, times)
    ch = {c: gs.track(times[c], rows[c], N, SOFT[c]) for c in rows}
    torsos = [gs.torso_dict(h, w) for h, w in zip(ch["hips"], ch["waist"])]
    placed = [gs.place(t, g) for t, g in zip(torsos, ch["grip"])]
    blades = [gs.blade_dir(*b) for b in ch["blade"]]
    edge = edges(end, blades, [g + b * 5.96 for (_, g), b in zip(placed, blades)], placed, left_rel)
    path, shift = [], 0.0
    for f, (torso, (fr, wanted), b, e) in enumerate(zip(torsos, placed, blades, edge)):
        tool = gs.tool_rotation(b, e)
        g = gs.reachable_grip(fr, wanted, tool, lower_hand(f), 0.0)
        shift = max(shift, (g - wanted).length)
        path.append((torso, fr, tool, g))
    calm = gs.soften(np.array([list(q[3]) for q in path]), 1.0)
    path = [(a, b, c, Vector(g)) for (a, b, c, _), g in zip(path, calm)]
    arms = solve_arms(path, guard_arms(SIDE, left_rel), guard_arms(end, left_rel))
    solved, stretch, moved_by = [], 0.0, []
    for f, ((torso, fr, tool, g), (sr, sl, tw)) in enumerate(zip(path, arms)):
        g = gs.reachable_grip(fr, g, tool, lower_hand(f), tw)
        basis = gs.pilot.pose_to_bone_transforms(torso)
        for side, (w, rot), sw in zip(("Right", "Left"), gs.wrists(g, tool, lower_hand(f), tw), (sr, sl)):
            for part, m in zip(("UpperArm", "LowerArm", "Hand"), gs.solve_arm(fr, side, w, rot, sw)[:3]):
                basis[side + part] = (Vector(), m.to_quaternion())
        moved = gs.travel(gs.STEP["light"], f)
        moved_by.append(moved)
        for side in ("Left", "Right"):
            spot = gs.foot_at(side, "light", SIDE, f)
            up, low, foot, short = gs.solve_leg(fr, side, spot, moved)
            for _ in range(8):
                toes = foot @ Vector((0, 0, -1))
                over = math.degrees(math.atan2(toes.y, -toes.z)) - 33
                if over <= 0.2:
                    break
                spot = (*spot[:4], spot[4] + over * 0.8)
                up, low, foot, short = gs.solve_leg(fr, side, spot, moved)
            stretch = max(stretch, short)
            for part, m in (("UpperLeg", up), ("LowerLeg", low), ("Foot", foot)):
                basis[side + part] = (Vector(), m.to_quaternion())
        solved.append(basis)
    return {
        "key": f"GS_DuelAttack_{SIDE}" + (f"_To{end}" if end != SIDE else ""), "duration": N / gs.FPS, "shift": shift, "stretch": round(stretch, 3),
        "moved": moved_by, "solved": solved, "timing": {"pass": FRAMES[PASS] / gs.FPS, "hit": FRAMES[HIT] / gs.FPS},
        "markers": [(32 / gs.FPS, "WhipStart", f"GS_{SIDE}"), (40 / gs.FPS, "VisualImpact", f"GS_{SIDE}"), (45 / gs.FPS, "Impact", f"GS_{SIDE}")],
    }


def export(out: str):
    """Block rig clip for the uploader. The game refits it to each avatar, as it does with the other duel clips."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = gs.FPS
    rig = gs.pilot.build_r15_rig()[0]
    clip = solve(SIDE, gs.left_hand_relation(gs.LEFT_SLANT))
    act = gs.make_action(rig, clip, clip["solved"])
    spec = {"duration": clip["duration"], "looped": False, "markers": clip["markers"], "priority_token": gs.batch1.PRIO_ACTION3}
    gs.export_masked(rig, act, spec, clip["key"], os.path.join(out, clip["key"] + ".rbxmx"), gs.ALL_JOINTS)
    print("EXPORT_DONE", flush=True)


def blade_path(rig, key: str) -> list[str]:
    """Inner and outer end of the cutting part, seen from HumanoidRootPart in Roblox axes, for the cut effect in the game."""
    root = rig.data.bones["HumanoidRootPart"].head_local.copy()
    grip = pv.att("RightHand", "RightGripAttachment") - pv.att("RightHand", "RightWristRigAttachment")
    lines = [f"\t{key} = {{", "\t\tFirst = 24,", "\t\tPoints = {"]
    for f in range(24, 57):
        bpy.context.scene.frame_set(f)
        hand = rig.pose.bones["RightHand"].matrix
        row = []
        for y in (1.6, 5.95):
            p = hand @ (grip + gs.HAND_TO_TOOL @ Vector((0, y, 0))) - root
            # The avatar faces -Y in Blender and -Z in Roblox
            row.append("Vector3.new(%.2f, %.2f, %.2f)" % (-p.x, p.z, p.y))
        lines.append("\t\t\t{ " + ", ".join(row) + " },")
    return [*lines, "\t\t},", "\t},"]


def main():
    args = sys.argv[sys.argv.index("--") + 1 :]
    opt = dict(a[2:].split("=", 1) for a in args if "=" in a)
    out = opt["out"]
    os.makedirs(out, exist_ok=True)
    if "--export" in args:
        export(out)
        return
    # Wider than the duel preview, the blade tip has to stay in the picture
    pv.VIEWS.update({"side": ((-22, -3, 5.2), (0, -2.2, 3.7), 40), "front": ((6.5, -21, 6.5), (0, -1, 3.7), 42)})
    rig = bpy.data.objects["Person"]
    pv.mount_sword(rig)
    pv.stage()
    scene = bpy.context.scene
    scene.render.fps, scene.frame_start, scene.frame_end = gs.FPS, 0, N
    left_rel = gs.left_hand_relation(gs.LEFT_SLANT)
    acts = []
    for end in opt.get("end", SIDE).split(","):
        clip = solve(end, left_rel)
        print("QA |", json.dumps(gs.measure(clip, clip["solved"])), flush=True)
        acts.append((clip, gs.make_action(rig, clip, [pv.refit(b) for b in clip["solved"]])))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, f"light_{SIDE.lower()}_avatar.blend"), copy=True)
    root = rig.location.copy()
    if "path" in opt:
        rig.animation_data.action, rig.animation_data.action_slot = acts[0][1], acts[0][1].slots[0]
        head = ["--!strict", "-- Generated by greatsword_light_sheet.py. Each row: inner and outer end of the blade at one 60 fps frame, from HumanoidRootPart.", "export type BladePath = { First: number, Points: { { Vector3 } } }", "", "local PATHS: { [string]: BladePath } = {"]
        key, rows = acts[0][0]["key"], []
        # The paths of the other attacks in the file stay
        if os.path.exists(opt["path"]):
            with open(opt["path"], encoding="utf-8") as fh:
                rows = re.sub(rf"\t{key} = \{{\n.*?\n\t\}},\n", "", fh.read().split("= {\n", 1)[1].split("\n}\n")[0] + "\n", flags=re.S).splitlines()
        with open(opt["path"], "w", encoding="utf-8", newline="\n") as fh:
            fh.write("\n".join([*head, *rows, *blade_path(rig, key), "}", "", "return PATHS", ""]))
    for clip, act in acts:
        rig.animation_data.action, rig.animation_data.action_slot = act, act.slots[0]

        def shot(f, view, path, w, h):
            scene.frame_set(f)
            # The game moves the body with the lunge; without it the standing foot would look as if it slides
            rig.location = root + Vector((0, -clip["moved"][f] * 1.245, 0))
            pv.shoot(view, path, w, h)

        for flag, views, frames, size in (("--sheet", ("side", "front"), (0, 15, 25, 32, 35, 37, 40, 42, 45, 48, 55, 60), (420, 340)), ("--film", ("side", "front", "game"), range(N + 1), (540, 540))):
            if flag in args:
                for view in views:
                    d = os.path.join(out, flag[2:], clip["key"], view)
                    os.makedirs(d, exist_ok=True)
                    for f in frames:
                        shot(f, view, os.path.join(d, f"{f:03d}.png"), *size)
    print("SHEET_LIGHT_DONE", flush=True)


if __name__ == "__main__":
    main()
