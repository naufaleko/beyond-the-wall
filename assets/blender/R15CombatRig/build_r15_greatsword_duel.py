"""
Blender 5.2 headless builder: two-handed duel guards and attacks for the Solaris Blade (Greatsword).

Full body: the legs stand on fixed spots and step with the lunge, the hips start each cut and the blade ends it.
Both arms are solved onto the handle on every frame, so the hands cannot leave the grip. The first poses came
from assets/pose_sheets/greatsword/duel.jpg.

    blender -b --factory-startup -P build_r15_greatsword_duel.py [-- --no-render --heavy --only=Right --out=DIR]
"""

import json
import math
import os
import sys
import xml.etree.ElementTree as ET

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_r15_batch1_melee as batch1
import build_r15_pilot_anims as pilot

REPO = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
SWORD_GLB = os.path.join(REPO, "assets", "blender", "horizon_arsenal_v2", "SolarisBlade.glb")
FPS = pilot.FPS

# All math below runs in Roblox axes (X right, Y up, -Z forward), which every bone's local frame shares.
PIVOT = {name: Vector((p[0], p[2], -p[1])) for name, _, p in pilot.R15_BONES}
UPPER_LEN = (PIVOT["RightUpperArm"] - PIVOT["RightLowerArm"]).length
LOWER_LEN = (PIVOT["RightLowerArm"] - PIVOT["RightHand"]).length
MAX_REACH = 0.98 * (UPPER_LEN + LOWER_LEN)
FIST = Vector((0.0, -0.34, 0.0))
LEFT_GRIP_Y = -0.55
LEFT_SLANT = float(os.environ.get("GS_SLANT", "75"))

# Must equal PoseLibrary.TOOL_GRIP.Greatsword, otherwise the blade points elsewhere in the game.
TOOL_GRIP = Matrix(((0.0, -0.788011, -0.615661), (-0.104528, 0.612289, -0.783694), (0.994522, 0.064354, -0.08237)))
HAND_TO_TOOL = Matrix.Rotation(math.radians(-90), 3, "X") @ TOOL_GRIP.inverted()

LOWER = {"LowerTorso", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"}
ALL_JOINTS = {name for name, _, _ in pilot.R15_BONES} - {"HumanoidRootPart"}
BOXES = {
    "UpperTorso": (Vector((0.0, 3.44, 0.0)), Vector((0.98, 0.74, 0.50))),
    "LowerTorso": (Vector((0.0, 2.44, 0.0)), Vector((0.92, 0.24, 0.47))),
    "Head": (Vector((0.0, 4.78, 0.0)), Vector((0.55, 0.57, 0.55))),
}
SWIVELS = [math.radians(a) for a in range(-180, 180, 15)]


def to_rbx(v) -> Vector:
    return Vector((v[0], v[2], -v[1]))


def tool_rotation(blade: Vector, edge: Vector) -> Matrix:
    y = blade.normalized()
    x = (edge - edge.dot(y) * y).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


def torso_frames(torso: dict) -> dict:
    basis = pilot.pose_to_bone_transforms(torso)
    out = {}
    for name, parent in (("LowerTorso", None), ("UpperTorso", "LowerTorso"), ("Head", "UpperTorso")):
        loc, quat = basis[name]
        rest = PIVOT[name] - (PIVOT[parent] if parent else Vector())
        p_pos, p_rot = out[parent] if parent else (Vector(), Matrix.Identity(3))
        out[name] = (p_pos + p_rot @ (rest + loc), p_rot @ quat.to_matrix())
    return out


def shoulder_of(frames: dict, side: str) -> Vector:
    pos, rot = frames["UpperTorso"]
    return pos + rot @ (PIVOT[side + "UpperArm"] - PIVOT["UpperTorso"])


def solve_arm(frames: dict, side: str, wrist: Vector, hand_rot: Matrix, swivel: float):
    """Returns basis rotations of upper arm, lower arm and hand plus the elbow position."""
    torso_rot = frames["UpperTorso"][1]
    s = shoulder_of(frames, side)
    d = wrist - s
    dist = min(max(d.length, 0.35), 0.999 * (UPPER_LEN + LOWER_LEN))
    n = d.normalized()
    out = 1.0 if side == "Right" else -1.0
    pole = torso_rot @ Vector((0.55 * out, -1.0, 0.25))
    u = (pole - pole.dot(n) * n).normalized()
    u = Matrix.Rotation(swivel * out, 3, n) @ u
    cos_a = (UPPER_LEN**2 + dist**2 - LOWER_LEN**2) / (2 * UPPER_LEN * dist)
    a = math.acos(max(-1.0, min(1.0, cos_a)))
    elbow = s + UPPER_LEN * (math.cos(a) * n + math.sin(a) * u)
    up_dir = (elbow - s).normalized()
    low_dir = (s + n * dist - elbow).normalized()
    fwd = low_dir - low_dir.dot(up_dir) * up_dir
    y, z = -up_dir, -fwd.normalized()
    upper = Matrix((y.cross(z), y, z)).transposed()
    bend = math.acos(max(-1.0, min(1.0, up_dir.dot(low_dir))))
    hinge = Matrix.Rotation(bend, 3, "X")
    lower = upper @ hinge
    return torso_rot.inverted() @ upper, hinge, lower.inverted() @ hand_rot, elbow, bend


def swing_twist(m: Matrix) -> tuple[float, float]:
    """Wrist bend away from the forearm and turn along it, in degrees."""
    swing = math.degrees(math.acos(max(-1.0, min(1.0, m.col[1].y))))
    q = m.to_quaternion()
    twist = math.degrees(2 * math.atan2(q.y, q.w))
    return swing, abs((twist + 180) % 360 - 180)


def depth_in_box(frames: dict, name: str, p: Vector, pad: float = 0.0) -> float:
    center, half = BOXES[name]
    pos, rot = frames[name]
    q = rot.inverted() @ (p - pos) - (center - PIVOT[name])
    return min(half[i] + pad - abs(q[i]) for i in range(3))


def wrist_excess(m: Matrix, side: str) -> float:
    """Degrees past what a wrist can do. It gives 70 towards palm or back, but only 25 to the thumb and 40 to the little finger."""
    lean = math.degrees(math.acos(max(-1.0, min(1.0, m[1][1]))))
    thumb, palm = -m[1][2], -m[1][0] if side == "Right" else m[1][0]
    size = math.hypot(thumb, palm)
    if size < 1e-6:
        return 0.0
    a, b = palm / size * lean, thumb / size * lean
    r = math.hypot(a / (75 if a > 0 else 70), b / (25 if b > 0 else 40))
    return lean * max(0.0, 1 - 1 / max(r, 1e-6))


def arm_cost(frames: dict, side: str, wrist: Vector, hand_rot: Matrix, swivel: float) -> float:
    _, _, hand, elbow, _ = solve_arm(frames, side, wrist, hand_rot, swivel)
    bend, twist = swing_twist(hand)
    cost = (bend / 45) ** 2 + 8 * max(0, bend - 50) / 25 + (twist / 90) ** 2 + 12 * max(0, twist - 85) / 45
    cost += 9 * wrist_excess(hand, side) / 20
    for t in (0.0, 0.35, 0.7):
        p = elbow.lerp(wrist, t)
        for box in ("UpperTorso", "Head"):
            cost += 12 * max(0.0, depth_in_box(frames, box, p, 0.28))
    lift = elbow.y - max(shoulder_of(frames, side).y, wrist.y)
    return cost + 3 * max(0.0, lift)


def wrists(grip: Vector, tool: Matrix, left_rel: Matrix, twist: float):
    r_rot = tool @ HAND_TO_TOOL.inverted()
    l_rot = tool @ Matrix.Rotation(twist, 3, "Y") @ left_rel
    l_fist = grip + tool @ Vector((0.0, LEFT_GRIP_Y, 0.0))
    return (grip - r_rot @ FIST, r_rot), (l_fist - l_rot @ FIST, l_rot)


def reachable_grip(frames: dict, grip: Vector, tool: Matrix, left_rel: Matrix, twist: float) -> Vector:
    g = grip.copy()
    for _ in range(40):
        moved = 0.0
        for side, (w, _) in zip(("Right", "Left"), wrists(g, tool, left_rel, twist)):
            d = w - shoulder_of(frames, side)
            if d.length > MAX_REACH:
                g -= d.normalized() * (d.length - MAX_REACH)
                moved += d.length - MAX_REACH
        if moved < 1e-4:
            break
    return g


def left_hand_relation(slant: float) -> Matrix:
    """Left hand seen from the sword: thumb towards the blade, handle lying across the palm at this angle."""
    c, d = math.cos(math.radians(slant)), math.sin(math.radians(slant))
    y, x = Vector((0, -c, -d)), Vector((0, -d, c))
    return Matrix((x, y, x.cross(y)))


def viterbi(costs: list, states: list, weight: float) -> list[int]:
    """Cheapest path through the keys, so an elbow does not jump to the other side between two of them."""
    arr = np.array(states)
    diff = np.abs((arr[:, None, :] - arr[None, :, :] + math.pi) % (2 * math.pi) - math.pi)
    move = weight * (diff**2).sum(axis=2)
    best, back = np.array(costs[0]), []
    for c in costs[1:]:
        total = best[:, None] + move
        back.append(total.argmin(axis=0))
        best = total.min(axis=0) + np.array(c)
    path = [int(best.argmin())]
    for b in reversed(back):
        path.append(int(b[path[-1]]))
    return path[::-1]


def pchip(times: list, values: np.ndarray, t: float) -> np.ndarray:
    """Monotone cubic: smooth, and it never swings past a key the way a plain spline does."""
    x = np.array(times)
    h = np.diff(x)
    d = np.diff(values, axis=0) / h[:, None]
    m = np.zeros_like(values)
    for i in range(1, len(x) - 1):
        a, b = d[i - 1], d[i]
        w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
        same = a * b > 0
        m[i][same] = (w1 + w2) / (w1 / a[same] + w2 / b[same])
    i = int(np.clip(np.searchsorted(x, t, side="right") - 1, 0, len(h) - 1))
    s = (t - x[i]) / h[i]
    return (
        (2 * s**3 - 3 * s**2 + 1) * values[i] + (s**3 - 2 * s**2 + s) * h[i] * m[i]
        + (-2 * s**3 + 3 * s**2) * values[i + 1] + (s**3 - s**2) * h[i] * m[i + 1]
    )


# ---------------------------------------------------------------------------
# Choreography. Studs and degrees; x right, y forward, z up. Yaw + turns left, pitch - leans forward.
#   hips: x, y, drop, pitch, yaw, roll    waist: pitch, yaw, roll
#   grip: from the middle of the shoulders, in the chest's own axes, so the chest carries the sword
#   blade: azimuth (+ right of forward), elevation (over 90 points back over the head)
#   Lengths match the game: 1.344 x DuelConfig light and heavy duration plus the recovery tail.
# ---------------------------------------------------------------------------
STAGES = ("guard", "wind", "hold", "pass", "hit", "follow", "settle", "end")
POSES = {
    "Right": {
        "hips": [(0.04, -0.03, -0.32, -5, -16, 0), (0.10, -0.26, -0.42, -3, -34, -3), (0.12, -0.32, -0.50, -4, -39, -4), (0.02, 0.12, -0.58, -8, 2, 2), (-0.04, 0.26, -0.68, -10, 24, 4), (-0.08, 0.31, -0.64, -9, 38, 4), (-0.08, 0.28, -0.58, -8, 40, 3)],
        "waist": [(-5, -14, 0), (-2, -30, -4), (-2, -35, -5), (-8, -14, 2), (-10, 10, 4), (-8, 30, 5), (-7, 32, 4)],
        "grip": [(0.18, 1.10, -0.60), (0.26, 0.95, -0.25), (0.28, 0.92, -0.20), (0.16, 1.22, -0.45), (0.08, 1.42, -0.62), (-0.20, 1.18, -0.80), (-0.22, 1.10, -0.78)],
        "blade": [(62, 58), (94, 40), (100, 34), (50, 4), (2, -7), (-74, -15), (-82, -12)],
    },
    "Left": {
        "hips": [(-0.02, -0.03, -0.32, -5, 12, 0), (-0.10, -0.26, -0.42, -3, 32, 3), (-0.12, -0.32, -0.50, -4, 37, 4), (0.00, 0.12, -0.58, -8, 2, -2), (0.06, 0.26, -0.68, -10, -20, -4), (0.10, 0.31, -0.64, -9, -31, -4), (0.10, 0.28, -0.58, -8, -32, -3)],
        "waist": [(-5, 12, 0), (-2, 30, 4), (-2, 35, 5), (-8, 14, -2), (-10, -10, -4), (-8, -30, -5), (-7, -32, -4)],
        "grip": [(-0.20, 1.10, -0.58), (-0.36, 0.94, -0.26), (-0.38, 0.90, -0.20), (-0.12, 1.24, -0.46), (0.10, 1.42, -0.60), (0.36, 1.14, -0.78), (0.38, 1.06, -0.76)],
        "blade": [(-62, 58), (-94, 40), (-100, 34), (-50, 4), (-2, -7), (74, -15), (82, -12)],
    },
    "Top": {
        "hips": [(0.02, -0.03, -0.30, -3, -9, 0), (0.02, -0.26, -0.40, 4, -10, 0), (0.02, -0.32, -0.46, 5, -11, 0), (0.00, 0.14, -0.38, -8, -5, 0), (0.00, 0.30, -0.74, -18, 0, 0), (0.00, 0.34, -0.76, -20, 3, 0), (0.00, 0.32, -0.70, -19, 3, 0)],
        "waist": [(-2, -6, 0), (9, -6, 0), (12, -7, 0), (0, -3, 0), (-20, 0, 0), (-27, 2, 0), (-25, 2, 0)],
        "grip": [(0.12, 1.02, 0.55), (0.08, 0.72, 1.22), (0.07, 0.66, 1.28), (0.06, 1.12, 1.00), (0.04, 1.46, -0.20), (0.02, 1.30, -0.72), (0.02, 1.24, -0.74)],
        "blade": [(6, 104), (4, 122), (4, 129), (2, 78), (0, 12), (0, -13), (0, -12)],
    },
}
# Hips start before the hands, and the blade still falls back while the hips already drive.
TIMES = {
    "light": {"n": 67, "hips": (0, 15, 23, 31, 36, 44, 48, 67), "waist": (0, 17, 26, 33, 38, 46, 49, 67), "grip": (0, 19, 28, 34.5, 40, 47, 50, 67), "blade": (0, 20, 28.5, 35, 40, 47, 51, 67)},
    "heavy": {"n": 95, "hips": (0, 24, 41, 50, 57, 67, 73, 95), "waist": (0, 26, 44, 52.5, 59, 69, 74, 95), "grip": (0, 28, 46, 54.5, 61, 70, 75, 95), "blade": (0, 30, 47, 55, 61, 70, 76, 95)},
}
# Feet in the world: x, y, yaw, heel lift. The body travels TRAVEL while they stand.
FEET = {"Left": (-0.56, 0.74, 10.0), "Right": (0.66, -0.66, -46.0)}
STEP = {
    "light": {"lead": (25, 38), "trail": (32, 48), "travel": 1.3, "drive": (28, 43), "back": None, "heel": (24, 38)},
    "heavy": {"lead": (42, 58), "trail": (49, 69), "travel": 2.1, "drive": (44, 65), "back": (6, 23), "heel": (41, 58)},
}
LEG = {s: (PIVOT[s + "UpperLeg"], (PIVOT[s + "UpperLeg"] - PIVOT[s + "LowerLeg"]).length, (PIVOT[s + "LowerLeg"] - PIVOT[s + "Foot"]).length) for s in ("Left", "Right")}
SHOULDERS = Vector((0.0, 3.92, 0.0))
TOE = 0.67
ANKLE = 0.28


def smooth(x: float) -> float:
    x = max(0.0, min(1.0, x))
    return x * x * x * (x * (6 * x - 15) + 10)


def soften(a: np.ndarray, sigma: float) -> np.ndarray:
    r = int(math.ceil(3 * sigma))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    # Odd reflection keeps the first and last pose exactly where the guard is.
    pad = np.concatenate([2 * a[0] - a[r:0:-1], a, 2 * a[-1] - a[-2 : -r - 2 : -1]])
    return np.stack([np.convolve(pad[:, c], k, "valid") for c in range(a.shape[1])], axis=1)


def track(times, rows, n: int, sigma: float) -> np.ndarray:
    v = np.array(rows, float)
    return soften(np.array([pchip(list(times), v, float(f)) for f in range(n + 1)]), sigma)


def travel(step: dict, f: float) -> float:
    """Same bow as ProceduralMeleeAnim.EvaluateDuelMomentumSpeed, so the planted foot keeps its place."""
    a, b = step["drive"]
    xs = np.linspace(0, 1, 101)
    prof = np.cumsum(np.sin(xs * np.pi).clip(0) ** 0.68)
    out = step["travel"] * float(np.interp((f - a) / (b - a), xs, prof / prof[-1]))
    if step["back"]:
        a, b = step["back"]
        out -= 0.12 * smooth((f - a) / (b - a)) * (1 - smooth((f - 44) / 21))
    return out


def foot_at(side: str, kind: str | None, name: str, f: float):
    """World x, y, height, yaw and heel lift of a sole. A foot that stands has the same numbers on every frame."""
    x, y, yaw = FEET[side]
    if kind is None:
        return x, y, 0.0, yaw, 0.0
    st = STEP[kind]
    a, b = st["lead" if side == "Left" else "trail"]
    u = (f - a) / (b - a)
    s = smooth(u)
    lift = (0.30 if side == "Left" else 0.07) * math.sin(math.pi * max(0.0, min(1.0, u))) ** 1.3
    heel = 0.0
    over = 0.0
    if side == "Left":
        # The lead foot lands long, then the body settles over it
        over = 0.30 * s
        end = STEP[kind]["trail"][1] + 4
        c, d = end, TIMES[kind]["n"]
        back = smooth((f - (c - 4)) / (d - c + 4))
        over *= 1 - back
        lift += 0.07 * math.sin(math.pi * back)
        yaw += {"Right": 10, "Left": -14, "Top": 0}[name] * s * (1 - back)
    else:
        h0, h1 = st["heel"]
        push = smooth((f - h0) / (h1 - h0)) * (1 - smooth((f - b - 4) / 12))
        heel = {"Right": 34, "Left": 24, "Top": 36}[name] * push
        yaw += {"Right": 34, "Left": 12, "Top": 24}[name] * push
    return x, y + st["travel"] * s + over, lift, yaw, heel


def solve_leg(frames: dict, side: str, foot, moved: float):
    x, y, lift, yaw, heel = foot
    pos, rot = frames["LowerTorso"]
    hip_rest, up_len, low_len = LEG[side]
    hip = pos + rot @ (hip_rest - PIVOT["LowerTorso"])
    turn = Matrix.Rotation(math.radians(yaw), 3, "Y")
    foot_rot = turn @ Matrix.Rotation(math.radians(-heel), 3, "X")
    toe = Vector((x, lift, -(y - moved))) + turn @ Vector((0, 0, -TOE))
    ankle = toe + foot_rot @ Vector((0, ANKLE, TOE))
    d = ankle - hip
    # Eases into the straight leg; a hard stop there makes the knee snap
    full = up_len + low_len
    soft, room = 0.95 * full, 0.045 * full
    dist = d.length if d.length <= soft else soft + room * (1 - math.exp(-(d.length - soft) / room))
    short = d.length - dist
    n = d.normalized()
    fwd = turn @ Vector((0, 0, -1))
    ahead = rot @ Vector((0, 0, -1))
    pole = (fwd * 0.7 + ahead * 0.3).normalized() + Vector((0, 0.15, 0))
    u = (pole - pole.dot(n) * n).normalized()
    cos_a = (up_len**2 + dist**2 - low_len**2) / (2 * up_len * dist)
    a = math.acos(max(-1.0, min(1.0, cos_a)))
    knee = hip + up_len * (math.cos(a) * n + math.sin(a) * u)
    up_dir, low_dir = (knee - hip).normalized(), (hip + n * dist - knee).normalized()
    yb, zb = -up_dir, -(u - u.dot(up_dir) * up_dir).normalized()
    upper = Matrix((yb.cross(zb), yb, zb)).transposed()
    bend = math.acos(max(-1.0, min(1.0, up_dir.dot(low_dir))))
    hinge = Matrix.Rotation(-bend, 3, "X")
    return rot.inverted() @ upper, hinge, (upper @ hinge).inverted() @ foot_rot, short


def blade_dir(az: float, el: float) -> Vector:
    a, e = math.radians(az), math.radians(el)
    return Vector((math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e)))


def torso_dict(h, w) -> dict:
    yaw, pitch = h[4] + w[1], h[3] + w[0]
    return {
        "RootX": h[0], "RootZ": -h[1], "RootY": h[2], "RootPitch": h[3], "RootYaw": h[4], "RootRoll": h[5],
        "WaistPitch": w[0], "WaistYaw": w[1], "WaistRoll": w[2],
        "NeckYaw": max(-64.0, min(64.0, -0.92 * yaw)), "NeckPitch": max(-20.0, min(30.0, -0.7 * pitch)), "NeckRoll": 0.0,
    }


def place(torso: dict, grip) -> tuple[dict, Vector]:
    fr = torso_frames(torso)
    pos, rot = fr["UpperTorso"]
    return fr, pos + rot @ (SHOULDERS - PIVOT["UpperTorso"] + Vector((grip[0], grip[2], -grip[1])))


def carry(edge: Vector, old: Vector, new: Vector) -> Vector:
    """Moves the edge along with the blade without any turn of the handle in the fist."""
    return (old.rotation_difference(new) @ edge).normalized()


def sword_cost(fr: dict, g: Vector, tool: Matrix) -> float:
    pts = [Vector((x, y, 0)) for y in (-0.8, 0.0, 0.8, 1.6, 2.6, 3.8) for x in ((-0.5, 0.5) if y > 1 else (0,))] + [Vector((x, 1.0, 0)) for x in (-1.1, -0.55, 0.55, 1.1)]
    return sum((40 if box == "Head" else 14) * max(0.0, max(depth_in_box(fr, box, g + tool @ q, 0.06) for q in pts)) for box in BOXES)


def cheapest(fr, grip, tool, left_rel) -> float:
    g = reachable_grip(fr, grip, tool, left_rel, 0.0)
    (rw, rr), _ = wrists(g, tool, left_rel, 0.0)
    best_r = min(arm_cost(fr, "Right", rw, rr, s) for s in SWIVELS[::2])
    best_l = min(arm_cost(fr, "Left", *wrists(g, tool, left_rel, tw)[1], s) for tw in SWIVELS[::2] for s in SWIVELS[::2])
    return best_r + best_l + sword_cost(fr, g, tool) + 14 * (g - grip).length


def turned(blade: Vector, edge: Vector, deg: float) -> Vector:
    return Matrix.Rotation(math.radians(deg), 3, blade) @ edge


def roll_between(blade: Vector, a: Vector, b: Vector) -> float:
    return math.degrees(math.atan2(a.cross(b).dot(blade), a.dot(b)))


TUNED: dict[str, dict] = {}
ROLL_COST = 6.0


def tune(name: str, left_rel: Matrix) -> dict:
    """Finds, for each drawn pose, the fist position and handle turn that a block body holds most easily.

    At the pass and the hit the edge has to lead, so only the fists may move there. The +X edge always leads:
    with that one the fist runs ahead of the blade and the wrist stays straight.
    """
    if name in TUNED:
        return TUNED[name]
    p, t = POSES[name], TIMES["light"]
    az = track(t["blade"], [*p["blade"], p["blade"][0]], t["n"], 0.9)
    dirs = [blade_dir(*b) for b in az]
    hit = int(round(t["blade"][4]))
    base = [None] * len(dirs)
    v = dirs[hit + 1] - dirs[hit - 1]
    base[hit] = (v - v.dot(dirs[hit]) * dirs[hit]).normalized()
    for f in range(hit - 1, -1, -1):
        base[f] = carry(base[f + 1], dirs[f + 1], dirs[f])
    for f in range(hit + 1, len(dirs)):
        base[f] = carry(base[f - 1], dirs[f - 1], dirs[f])
    grips, rolls = [None] * 7, [0.0] * 7
    order = (4, 3, 2, 1, 0, 5, 6)
    for i in order:
        f = int(round(t["blade"][i]))
        blade = blade_dir(*p["blade"][i])
        edge = carry(base[f], dirs[f], blade)
        near = {4: 0.0, 3: 0.0, 2: rolls[3], 1: rolls[2], 0: rolls[1], 5: rolls[4], 6: rolls[5]}[i]
        reach = {4: 0, 3: 45, 2: 110, 1: 40, 0: 150, 5: 70, 6: 50}[i]
        roll = 0.0
        if i == 3:
            v = dirs[f + 1] - dirs[f - 1]
            roll = roll_between(blade, edge, (v - v.dot(blade) * blade).normalized())
        torso = torso_dict(p["hips"][i], p["waist"][i])
        first = Vector(p["grip"][i])

        def cost(gr, r):
            fr, w = place(torso, gr)
            return cheapest(fr, w, tool_rotation(blade, turned(blade, edge, r)), left_rel) + 5 * (gr - first).length ** 2 + 0.00015 * (r - near) ** 2

        best_g, best_r = first.copy(), roll if i in (3, 4) else near
        near = roll if i == 3 else near
        best = cost(best_g, best_r)
        for step, dr in ((0.24, 30), (0.12, 15), (0.06, 7)):
            for _ in range(4):
                old = best
                if i != 4:
                    for r in (range(int(near) - reach, int(near) + reach + 1, 20) if step == 0.24 else (best_r - dr, best_r + dr)):
                        if abs(r - near) <= reach and (c := cost(best_g, r)) < best:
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
        fr, w = place(torso, best_g)
        print(f"TUNE | {name} {STAGES[i]:7s} cost {best:6.2f} grip {[round(x, 2) for x in best_g]} roll {best_r:.0f}", flush=True)
    guard = blade_dir(*p["blade"][0])
    TUNED[name] = {"grip": [tuple(g) for g in grips], "roll": rolls, "guard_edge": turned(guard, carry(base[0], dirs[0], guard), rolls[0])}
    return TUNED[name]


def edges(name: str, kind: str, blades: list[Vector], tips: list[Vector], placed: list, left_rel) -> list[Vector]:
    """The edge follows the tip's way while the sword cuts, and turns there slowly during the wind-up."""
    tuned = tune(name, left_rel)
    t, n = TIMES[kind]["blade"], len(blades)
    hit = int(round(t[4]))

    def way(f):
        v = tips[f + 1] - tips[f - 1]
        return (v - v.dot(blades[f]) * blades[f]).normalized()

    out = [None] * n
    out[hit] = way(hit)
    for f in range(hit - 1, -1, -1):
        out[f] = carry(out[f + 1], blades[f + 1], blades[f])
    for f in range(hit + 1, n):
        out[f] = carry(out[f - 1], blades[f - 1], blades[f])
    r = tuned["roll"]
    cut = {f: roll_between(blades[f], out[f], way(f)) for f in range(hit - 2, hit + 2)}
    first = roll_between(blades[0], out[0], tuned["guard_edge"])
    last = roll_between(blades[-1], out[-1], tuned["guard_edge"])
    # Between guard and contact the handle may turn in the fists; the cheapest way through keeps both wrists usable
    turns = [math.radians(d) for d in range(-180, 180, 15)]
    marks = sorted({*range(0, hit - 2, 2), *cut, *range(hit + 2, n, 2), n - 1})
    costs = []
    for f in marks:
        fixed = cut.get(f, first if f == 0 else last if f == n - 1 else None)
        if fixed is not None:
            costs.append([0.0 if abs((math.degrees(a) - fixed + 180) % 360 - 180) <= 7.5 else 1e4 for a in turns])
        else:
            fr, w = placed[f]
            costs.append([cheapest(fr, w, tool_rotation(blades[f], turned(blades[f], out[f], math.degrees(a))), left_rel) for a in turns])
    way_ = np.degrees(np.unwrap([turns[k] for k in viterbi(costs, [(a,) for a in turns], ROLL_COST)]))
    exact = {0: first, n - 1: last, **cut}
    way_ = [v + (exact[f] - v + 180) % 360 - 180 if f in exact else v for f, v in zip(marks, way_)]
    raw = np.array([pchip(marks, np.array([[v] for v in way_]), float(f)) for f in range(n)])
    calm = soften(raw, 2.0)[:, 0]
    # The smoothing may not take the edge out of line at the contact
    roll = [k + (raw[f, 0] - k) * max(0.0, 1 - max(0, abs(f - hit) - 1) / 4) for f, k in enumerate(calm)]
    return [turned(b, e, k) for b, e, k in zip(blades, out, roll)]


def solve_arms(path: list, left_rel: Matrix, still: bool):
    left_states = [(s, tw) for s in SWIVELS for tw in SWIVELS]
    r_costs, l_costs = [], []
    for torso, fr, tool, g in path:
        (rw, rr), _ = wrists(g, tool, left_rel, 0.0)
        r_costs.append([arm_cost(fr, "Right", rw, rr, s) for s in SWIVELS])
        per = [wrists(g, tool, left_rel, tw)[1] for tw in SWIVELS]
        l_costs.append([arm_cost(fr, "Left", *per[j], s) for s in SWIVELS for j in range(len(SWIVELS))])
    r_way = viterbi(r_costs, [(s,) for s in SWIVELS], 14.0)
    l_way = viterbi(l_costs, left_states, 14.0)
    ang = np.unwrap(np.array([[SWIVELS[r], *left_states[l]] for r, l in zip(r_way, l_way)]), axis=0)
    if still:
        ang[:] = ang[0]
        return ang
    # The search works in 15 degree steps; without this the elbows would tick.
    return soften(ang, 3.0)


def solve_clip(name: str, kind: str | None, left_rel: Matrix) -> dict:
    p = {**POSES[name], "grip": tune(name, left_rel)["grip"]}
    if kind is None:
        n = 96
        w = [0.5 - 0.5 * math.cos(2 * math.pi * f / n) for f in range(n + 1)]
        late = [0.5 - 0.5 * math.cos(2 * math.pi * (f - 7) / n) for f in range(n + 1)]
        hips = np.array([np.array(p["hips"][0]) + k * np.array((0.02, 0.0, -0.035, 0, 0.6, 0.5)) for k in w])
        waist = np.array([np.array(p["waist"][0]) + k * np.array((1.6, -0.6, 0)) for k in w])
        grip = np.array([np.array(p["grip"][0]) + k * np.array((0, 0, -0.03)) for k in late])
        blade = np.array([np.array(p["blade"][0]) + k * np.array((1.2, -1.6)) for k in late])
    else:
        t = TIMES[kind]
        n = t["n"]
        big = 1.12 if kind == "heavy" else 1.0

        def rows(ch):
            r = [np.array(v, float) for v in p[ch]]
            if ch in ("hips", "waist"):
                r = [r[0]] + [r[0] + (v - r[0]) * big if ch == "waist" else v for v in r[1:]]
            return r + [r[0]]

        hips = track(t["hips"], rows("hips"), n, 1.6)
        waist = track(t["waist"], rows("waist"), n, 1.4)
        grip = track(t["grip"], rows("grip"), n, 1.2)
        blade = track(t["blade"], rows("blade"), n, 0.9)
    torsos = [torso_dict(h, w_) for h, w_ in zip(hips, waist)]
    placed = [place(t_, g) for t_, g in zip(torsos, grip)]
    blades = [blade_dir(*b) for b in blade]
    if kind is None:
        edge = [tune(name, left_rel)["guard_edge"]]
        for a, b in zip(blades, blades[1:]):
            edge.append(carry(edge[-1], a, b))
    else:
        tips = [g + b * 5.96 for (_, g), b in zip(placed, blades)]
        edge = edges(name, kind, blades, tips, placed, left_rel)

    path, shift = [], 0.0
    for torso, (fr, wanted), b, e in zip(torsos, placed, blades, edge):
        tool = tool_rotation(b, e)
        g = reachable_grip(fr, wanted, tool, left_rel, 0.0)
        shift = max(shift, (g - wanted).length)
        path.append((torso, fr, tool, g))
    if kind is not None:
        gs = soften(np.array([list(q[3]) for q in path]), 1.0)
        path = [(a, b, c, Vector(g)) for (a, b, c, _), g in zip(path, gs)]
    ang = solve_arms(path, left_rel, kind is None)

    solved, stretch, moved_by = [], 0.0, []
    for f, ((torso, fr, tool, g), (sr, sl, tw)) in enumerate(zip(path, ang)):
        g = reachable_grip(fr, g, tool, left_rel, tw)
        basis = pilot.pose_to_bone_transforms(torso)
        for side, (w_, rot), sw in zip(("Right", "Left"), wrists(g, tool, left_rel, tw), (sr, sl)):
            up, low, hand, _, _ = solve_arm(fr, side, w_, rot, sw)
            for part, m in (("UpperArm", up), ("LowerArm", low), ("Hand", hand)):
                basis[side + part] = (Vector(), m.to_quaternion())
        moved = travel(STEP[kind], f) if kind else 0.0
        moved_by.append(moved)
        for side in ("Left", "Right"):
            spot = foot_at(side, kind, name, f)
            up, low, foot, short = solve_leg(fr, side, spot, moved)
            # A shin leaning this far forward lifts the heel; a flat foot would break the ankle
            for _ in range(8):
                toes = foot @ Vector((0, 0, -1))
                over = math.degrees(math.atan2(toes.y, -toes.z)) - 33
                if over <= 0.2:
                    break
                spot = (*spot[:4], spot[4] + over * 0.8)
                up, low, foot, short = solve_leg(fr, side, spot, moved)
            stretch = max(stretch, short)
            for part, m in (("UpperLeg", up), ("LowerLeg", low), ("Foot", foot)):
                basis[side + part] = (Vector(), m.to_quaternion())
        solved.append(basis)
    key = f"GS_DuelGuard_{name}" if kind is None else f"GS_DuelAttack_{name}" + ("_Heavy" if kind == "heavy" else "")
    clip = {"key": key, "duration": n / FPS, "shift": shift, "stretch": round(stretch, 3), "moved": moved_by, "solved": solved, "markers": []}
    if kind:
        b = TIMES[kind]["blade"]
        tag = f"GS_{name}" + ("_Heavy" if kind == "heavy" else "")
        clip["timing"] = {"pass": b[3] / FPS, "hit": b[4] / FPS}
        clip["markers"] = [(round(b[2]) / FPS, "WhipStart", tag), (b[4] / FPS, "VisualImpact", tag), ((b[4] + 5) / FPS, "Impact", tag)]
    return clip


def measure(clip: dict, solved: list[dict]) -> dict:
    """Forward kinematics from the exported rotations only, so a solver mistake cannot hide itself."""
    qa = {"key": clip["key"], "gripShift": round(clip["shift"], 3), "legShort": clip["stretch"], "fistGap": 0.0, "wristBend": {}, "wristTwist": {}, "elbow": {}, "maxStep": [0, "", 0], "inside": {}}
    blade_pts = [Vector((x, y, 0)) for y in np.arange(-0.8, 6.0, 0.2) for x in ((-0.55, 0, 0.55) if y > 1.3 else (0,))]
    blade_pts += [Vector((x, 1.0, 0)) for x in (-1.15, -0.7, 0.7, 1.15)]
    prev, tips = None, []
    for f, basis in enumerate(solved):
        fr = {}
        for name, parent, _ in pilot.R15_BONES[1:10]:
            loc, q = basis[name]
            p_pos, p_rot = fr.get(parent, (PIVOT["HumanoidRootPart"], Matrix.Identity(3)))
            fr[name] = (p_pos + p_rot @ (PIVOT[name] - PIVOT[parent] + loc), p_rot @ q.to_matrix())
        r_pos, r_rot = fr["RightHand"]
        l_pos, l_rot = fr["LeftHand"]
        tool, g = r_rot @ HAND_TO_TOOL, r_pos + r_rot @ FIST
        gap = (l_pos + l_rot @ FIST - (g + tool @ Vector((0, LEFT_GRIP_Y, 0)))).length
        qa["fistGap"] = round(max(qa["fistGap"], gap), 3)
        for side in ("Right", "Left"):
            bend, twist = swing_twist(basis[side + "Hand"][1].to_matrix())
            for field, value in (("wristBend", bend), ("wristTwist", twist)):
                if value > qa[field].get(side, [0])[0]:
                    qa[field][side] = [round(value), f]
            e = math.degrees(basis[side + "LowerArm"][1].angle)
            lo, hi = qa["elbow"].get(side, (999, 0))
            qa["elbow"][side] = (round(min(lo, e)), round(max(hi, e)))
        for box in BOXES:
            deep = max(depth_in_box(fr, box, g + tool @ p) for p in blade_pts)
            deep_arm = max(
                depth_in_box(fr, box, fr[s + "LowerArm"][0].lerp(fr[s + "Hand"][0], t)) for s in ("Right", "Left") for t in (0, 0.5, 1)
            )
            for label, value in (("sword", deep), ("arm", deep_arm)):
                if value > 0.02:
                    old = qa["inside"].get(f"{label}>{box}", [0, f, f])
                    qa["inside"][f"{label}>{box}"] = [round(max(old[0], value), 2), old[1], f]
        if prev:
            for name in basis:
                step = math.degrees(basis[name][1].rotation_difference(prev[name][1]).angle)
                step = min(step, 360 - step)
                if step > qa["maxStep"][0]:
                    qa["maxStep"] = [round(step), name, f]
        prev = basis
        tips.append((g + tool @ Vector((0, 5.96, 0)), tool.col[0].copy()))
    if "timing" in clip:
        a, b = (int(round(clip["timing"][k] * FPS)) for k in ("pass", "hit"))
        worst = 0.0
        for f in range(a, b + 1):
            v = (tips[f][0] - tips[f - 1][0]).normalized()
            worst = max(worst, math.degrees(math.acos(min(1.0, abs(v.dot(tips[f][1]))))))
        qa["edgeOff"] = round(worst)
        speeds = [(tips[f][0] - tips[f - 1][0]).length * FPS for f in range(1, len(tips))]
        qa["topTipSpeed"] = [round(max(speeds)), int(np.argmax(speeds)) + 1]
    return qa


def make_action(rig, clip: dict, solved: list[dict]):
    act = bpy.data.actions.new(clip["key"])
    act.use_fake_user = True
    if not rig.animation_data:
        rig.animation_data_create()
    rig.animation_data.action = act
    prev = {}
    for f, basis in enumerate(solved):
        for name, (loc, q) in basis.items():
            q = q.copy()
            if name in prev and prev[name].dot(q) < 0:
                q.negate()
            prev[name] = q
            pb = rig.pose.bones[name]
            pb.rotation_mode = "QUATERNION"
            pb.location, pb.rotation_quaternion = loc, q
            pb.keyframe_insert("location", frame=f)
            pb.keyframe_insert("rotation_quaternion", frame=f)
    return act


def mount_sword(rig, cleaver):
    if cleaver:
        cleaver.hide_render = True
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SWORD_GLB)
    new = [o for o in bpy.data.objects if o not in before]
    hand = rig.data.bones["RightHand"].matrix_local
    tool = hand @ Matrix.Translation(FIST) @ HAND_TO_TOOL.to_4x4()
    seat = tool @ Matrix.Rotation(math.radians(-90), 4, "X")
    for o in [o for o in new if o.type == "MESH"]:
        world = seat @ o.matrix_world
        o.parent = None
        o.matrix_world = world
        pilot.attach_to_bone_world_exact(o, rig, "RightHand")


def render_sheet(rig, cells: list, path: str, cam_loc, target, ortho: float):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 8
    w, h = 480, 400
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.image_settings.file_format = "PNG"
    if not scene.camera:
        world = bpy.data.worlds.new("GsWorld")
        scene.world = world
        world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.57, 0.6, 1)
        sun = bpy.data.objects.new("GsSun", bpy.data.lights.new("GsSun", "SUN"))
        sun.data.energy = 3.0
        sun.rotation_euler = (0.7, 0.4, 0.6)
        cam = bpy.data.objects.new("GsCam", bpy.data.cameras.new("GsCam"))
        cam.data.type = "ORTHO"
        for o in (sun, cam):
            scene.collection.objects.link(o)
        scene.camera = cam
    cam = scene.camera
    cam.data.ortho_scale = ortho
    cam.location = Vector(cam_loc)
    cam.rotation_euler = (Vector(target) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    cols = 4
    rows = math.ceil(len(cells) / cols)
    sheet = np.ones((rows * h, cols * w, 4), dtype=np.float32)
    tmp = os.path.join(batch1.FRAMES_TMP_DIR, "gs_cell.png")
    for i, (act, frame) in enumerate(cells):
        rig.animation_data.action = act
        rig.animation_data.action_slot = act.slots[0]
        scene.frame_set(frame)
        scene.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tmp)
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        bpy.data.images.remove(img)
        y, x = (rows - 1 - i // cols) * h, (i % cols) * w
        sheet[y : y + h, x : x + w] = px.reshape(h, w, 4)
        sheet[y : y + 2, x : x + w, :3] = 0
        sheet[y : y + h, x : x + 2, :3] = 0
    img = bpy.data.images.new("GsSheet", width=cols * w, height=rows * h, alpha=False)
    img.pixels.foreach_set(sheet.ravel())
    img.filepath_raw, img.file_format = path, "PNG"
    img.save()
    bpy.data.images.remove(img)


def export_masked(rig, act, spec: dict, key: str, path: str, keep: set[str]):
    """Writes the whole body, then gives every joint outside `keep` no weight, so another clip can drive it."""
    batch1.export_rbxmx_clip(rig, act, {**spec, "upper_only": False}, key, path)
    tree = ET.parse(path)
    for item in tree.iter("Item"):
        if item.get("class") == "Pose":
            props = item.find("Properties")
            if next(e.text for e in props if e.get("name") == "Name") not in keep:
                next(e for e in props if e.get("name") == "Weight").text = "0"
    tree.write(path, encoding="utf-8", xml_declaration=False)


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    out_dir = next((a.split("=", 1)[1] for a in args if a.startswith("--out=")), SCRIPT_DIR)
    os.makedirs(os.path.join(out_dir, "rbxmx"), exist_ok=True)
    only = next((a.split("=", 1)[1].split(",") for a in args if a.startswith("--only=")), ["Left", "Right", "Top"])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    rig, _, _, cleaver = pilot.build_r15_rig()
    mount_sword(rig, cleaver)
    left_rel = left_hand_relation(LEFT_SLANT)

    actions, entries, report = {}, [], []
    for name in only:
        for kind in (None, "light", "heavy"):
            clip = solve_clip(name, kind, left_rel)
            qa = measure(clip, clip["solved"])
            report.append(qa)
            print("GSQA |", json.dumps(qa), flush=True)
            act = make_action(rig, clip, clip["solved"])
            actions[clip["key"]] = act
            guard = kind is None
            spec = {"duration": clip["duration"], "looped": guard, "markers": clip["markers"], "priority_token": batch1.PRIO_ACTION if guard else batch1.PRIO_ACTION3}
            parts = [(clip["key"], ALL_JOINTS)]
            if guard:
                parts = [(clip["key"], ALL_JOINTS - LOWER), (clip["key"].replace("Guard", "Stance"), LOWER)]
            for key, keep in parts:
                rel = f"rbxmx/{key}.rbxmx"
                export_masked(rig, act, spec, key, os.path.join(out_dir, rel), keep)
                entries.append({
                    "key": key, "clipName": key, "hand": "N", "rbxmx": rel, "duration": round(clip["duration"], 4), "looped": guard,
                    "priority": "Action" if guard else "Action3", "fadeIn": 0.12 if guard else 0.06, "fadeOut": 0.18,
                    "hasRecoveryTail": not guard, "drivesLowerBody": not guard, "mirrorLR": False,
                })
    for fname, data in (("greatsword_duel_specs.json", entries), ("greatsword_duel_qa.json", report)):
        with open(os.path.join(out_dir, fname), "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=2)

    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, TIMES["heavy"]["n"]
    if "--no-render" not in args:
        bpy.ops.mesh.primitive_plane_add(size=60)
        for n in only:
            for kind, suffix in (("light", ""), ("heavy", "_Heavy")):
                if kind == "heavy" and "--heavy" not in args:
                    continue
                b, h = TIMES[kind]["blade"], TIMES[kind]["hips"]
                frames = [0, round(b[1]), round(b[2]), round(b[3]) - 1, round(b[4]), round(b[5]), round(b[6]), round((b[6] + b[7]) / 2)]
                cells = [(actions[f"GS_DuelAttack_{n}{suffix}"], f) for f in frames]
                low = f"{n.lower()}{suffix.lower()}"
                render_sheet(rig, cells, os.path.join(out_dir, f"preview_gs_duel_{low}_side.png"), (30, 6, 5), (0, 0, 3.4), 13.5)
                render_sheet(rig, cells, os.path.join(out_dir, f"preview_gs_duel_{low}_front.png"), (-9, 26, 9), (0, 0, 3.4), 13.5)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, "R15GreatswordDuel.blend"))
    print("GS_DUEL_DONE")


if __name__ == "__main__":
    main()
