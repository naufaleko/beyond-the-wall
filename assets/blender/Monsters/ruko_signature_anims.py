"""Ruko Lurker clips: a blind crawler that freezes to listen, then moves too fast.

Check only:  python ruko_signature_anims.py
Bake:        blender -b --factory-startup -P ruko_signature_anims.py -- [--film] [--sheet]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hound_signature_anims as h
from hound_signature_anims import LEGS, app, gait, move, pair, rest_contact, ry, s, smooth, solve

h.SPECIES = "RukoLurker"
h.SPEC = h.base.PROFILES["RukoLurker"]["spec"]
h.HIP = h.SPEC["HipHeight"]
h.RBXMX = os.path.join(h.HERE, "rbxmx", "ruko_pilot")
h.PREVIEW = os.path.join(h.HERE, "preview", "ruko_pilot")
h.STAND = dict(y=-0.42, lp=-3, up=-3, hp=2, tp=4)

# Must match MonsterConfig
WALK_SPEED, PROWL_SPEED, RUN_SPEED = 4.8, 5.0, 16.5
CREEP_PHASE = {"RL": 0.0, "FL": 0.78, "RR": 0.5, "FR": 0.28}


def pulse(t, at, rise, fall):
    """Snaps up at a moment and eases out, the way a listening animal turns its head."""
    return smooth((t - at) / rise) * (1 - smooth((t - at - rise) / fall))


def walk_body(t):
    # The skull sweeps left and right like a dish while the back stays low and level
    return dict(y=-0.55 + 0.035 * s(t, 2, 0.05), x=0.09 * s(t, 1, 0.30),
                lp=-3 + 1.0 * s(t, 2, 0.30), ly=5 * s(t, 1, 0.02), lr=4 * s(t, 1, 0.28),
                up=-5 - 1.4 * s(t, 2, 0.20), uy=-9 * s(t), ur=-8 * s(t, 1, 0.20),
                hp=-3 + 2 * s(t, 2, 0.45), hy=20 * s(t, 1, 0.62), hr=11 * s(t, 1, 0.50),
                tp=8 + 2 * s(t, 2, 0.6), ty=14 * s(t, 1, 0.70))


def prowl_body(side):
    def body(t):
        # An ear, not the face, points at the prey
        return dict(y=-0.56 + 0.03 * s(t, 2, 0.05), lp=-2, ly=3 * s(t) + side * 2, lr=3 * s(t, 1, 0.25),
                    up=-7 - 1.2 * s(t, 2, 0.2), uy=-5 * s(t) + side * 7, ur=-4 * s(t, 1, 0.2),
                    hp=2, hy=side * 30 + 4 * s(t, 2, 0.1), hr=side * 24, tp=10, ty=-side * 14 + 5 * s(t, 1, 0.7))
    return body


def run_body(t):
    # Scuttles on diagonal pairs with a snaking spine, no gallop
    return dict(y=-0.50 + 0.06 * s(t, 2, 0.10), lp=-4 + 1.5 * s(t, 2, 0.3), ly=8 * s(t, 1, 0.05), lr=5 * s(t, 1, 0.25),
                up=-5 - 2 * s(t, 2, 0.2), uy=-14 * s(t, 1, 0.05), ur=-7 * s(t, 1, 0.22),
                hp=4 + 2 * s(t, 2, 0.5), hy=5 * s(t, 1, 0.05), hr=4 * s(t, 1, 0.3),
                tp=12 + 3 * s(t, 2), ty=24 * s(t, 1, 0.70))


def turn_body(side):
    def body(t):
        return dict(y=-0.36 + 0.03 * s(t, 2), lr=side * 2, ly=side * 3, uy=side * 6, ur=side * 2, up=-3,
                    hp=0, hy=side * 32, hr=side * 14, ty=-side * 22, tp=8)
    return body


def idle():
    """Stock still, then the head snaps to a sound. The throat rattles between the snaps."""
    def fn(t):
        left, right, low = pulse(t, 0.14, 0.018, 0.16), pulse(t, 0.46, 0.018, 0.13), pulse(t, 0.72, 0.05, 0.14)
        rattle = math.exp(-0.5 * ((t - 0.36) / 0.03) ** 2) + math.exp(-0.5 * ((t - 0.64) / 0.03) ** 2)
        breath = s(t, 2)
        paws = {leg: (rest_contact(leg), 0) for leg in LEGS}
        tap = max(0.0, math.sin(math.pi * max(0.0, min(1.0, (t - 0.80) / 0.03)))) + max(0.0, math.sin(math.pi * max(0.0, min(1.0, (t - 0.84) / 0.03))))
        c = rest_contact("FL")
        c[1] += 0.16 * tap
        paws["FL"] = (c, 12 * tap)
        return solve(dict(y=-0.44 + 0.025 * breath - 0.08 * low, x=0.04 * s(t), lp=-3 - 0.5 * breath, lr=1.0 * s(t),
                          up=-3 + 1.4 * breath - 5 * low, uy=7 * left - 7 * right,
                          hp=3 - 8 * low + 2.5 * rattle * s(t, 32), hy=30 * left - 34 * right, hr=26 * left - 28 * right + 8 * low,
                          tp=5 + 1.5 * breath, ty=7 * s(t, 1, 0.4) - 10 * left + 8 * right), paws)
    return dict(frames=216, loop=True, fn=fn, duty=1.0, phase={leg: 0 for leg in LEGS}, speed=0)


def under(leg, yaw):
    """Where a paw has to stand when the chest has turned by yaw, as an offset from its rest spot."""
    c = rest_contact(leg)
    turned = app(ry(math.radians(yaw)), c)
    return turned[0] - c[0], turned[2] - c[2]


def brawl(seconds, body_keys, paw_keys, arm_keys, shake):
    """Like move(), for a chest that turns far.
    paw_keys[leg] = [(time, dx, height, dz, pitch, chest yaw the paw stands under)].
    arm_keys[leg] = [(time, share, shoulder swing, shoulder spread, elbow, wrist)]: share 1 turns the arm straight from its
    joints, because a paw pulled to a point only folds under the body when the joints run out."""
    chans = {k: [(tm, {**h.BODY0, **h.STAND, **b}[k]) for tm, b in body_keys] for k in h.BODY0}
    paths = {}
    for leg, keys in paw_keys.items():
        rows = []
        for tm, dx, up, dz, pitch, yaw in keys:
            ox, oz = under(leg, yaw)
            rows.append((tm, dx + ox, up, dz + oz, pitch, yaw))
        paths[leg] = rows

    def fn(t01):
        t = t01 * seconds
        fade = smooth((seconds - t) / 0.08)
        body = {k: h.track(ks, t - h.LAG.get(k[0], 0) * fade) for k, ks in chans.items()}
        for k, v in shake(t).items():
            body[k] += v
        paws = {}
        for leg in LEGS:
            x, up, z, pitch, yaw = (h.track([(k[0], k[i]) for k in paths[leg]], t) for i in range(1, 6))
            c = rest_contact(leg)
            paws[leg] = ([c[0] + x, c[1] + max(0.0, up), c[2] + z], pitch, 0.85 * yaw)
        pose, misses = solve(body, paws)
        for leg, keys in arm_keys.items():
            share, swing, spread, elbow, wrist = (h.track([(k[0], k[i]) for k in keys], t) for i in range(1, 6))
            if share <= 0:
                continue
            h.swing_limb(pose, leg, share, swing, spread, elbow, wrist)
            misses[leg] = 0.0
        return pose, misses
    return dict(frames=round(seconds * h.FPS), loop=False, fn=fn)


def rakes():
    """Sits back on its haunches with one arm cocked, then throws the whole body behind a hook. The spin of that hook
    carries it up onto the hind legs for an overhead slam with the other arm.
    The hind legs kick off at 0.41 and 0.88 s, claws cross the prey at 0.51 and 0.98 s."""
    coil = dict(y=-0.34, z=0.56, x=0.14, lp=19, ly=-15, lr=-8, up=7, uy=-16, ur=9, hp=6, hy=-4, hr=-14, tp=-16, ty=30)
    wound = dict(coil, y=-0.38, z=0.64, lp=21, ly=-16, uy=-19, hp=3)
    burst = dict(y=0.02, z=-0.10, lp=14, ly=0, lr=0, up=6, uy=-4, ur=2, hp=8, hy=2, hr=0, tp=10, ty=30)
    hook = dict(y=-0.44, z=-0.66, x=-0.10, lp=-5, ly=15, lr=7, up=-8, uy=17, ur=-9, hp=-6, hy=6, hr=16, tp=20, ty=-14)
    spun = dict(hook, y=-0.50, z=-0.70, x=-0.16, ly=18, uy=18, hy=10, hr=10, ty=-36)
    rear = dict(y=0.02, z=0.20, x=-0.10, lp=29, ly=12, lr=5, up=15, uy=15, ur=-8, hp=16, hy=4, hr=10, tp=-20, ty=-26)
    top = dict(rear, y=0.12, z=0.26, lp=33, up=18, uy=18, hp=20)
    slam = dict(y=-0.36, z=-0.62, x=0.08, lp=-5, ly=-12, lr=-5, up=-10, uy=-14, ur=7, hp=-12, hy=-6, hr=-16, tp=28, ty=14)
    sunk = dict(slam, y=-0.46, z=-0.66, ly=-13, uy=-15, hp=-18, tp=14, ty=34)
    keys = [(0, {}), (0.24, coil), (0.41, wound), (0.47, burst), (0.53, hook), (0.61, spun), (0.66, dict(spun, y=-0.46)),
            (0.83, rear), (0.90, top), (1.00, slam), (1.06, sunk), (1.16, dict(sunk, y=-0.38)), (1.34, dict(sunk, y=-0.42, hp=-10)),
            (1.72, {})]
    fr = [(0, 0, 0, 0, 0, 0), (0.06, 0, 0, 0, 0, 0), (0.24, 0.3, 1.0, 0.3, 0, -24), (0.41, 0.3, 1.0, 0.3, 0, -24),
          (0.53, 0, 0.5, -0.8, 0, 26), (0.60, 0, 0, -0.85, 0, 30), (0.68, 0, 0, -0.85, 0, 30), (0.80, 0, 0.8, -0.5, 0, 24),
          (0.90, 0, 0.8, -0.5, 0, 20), (1.02, 0, 0, -0.80, 0, -26), (1.44, 0, 0, -0.80, 0, -26),
          (1.53, 0, 0.24, -0.35, -6, -10), (1.63, 0, 0, 0, 0, 0)]
    fl = [(0, 0, 0, 0, 0, 0), (0.10, 0, 0, 0, 0, 0), (0.26, 0, 0.8, -0.2, 0, -20), (0.41, 0, 0.8, -0.2, 0, -20),
          (0.53, 0, 0, -0.85, 0, 26), (0.66, 0, 0, -0.85, 0, 28), (0.80, 0, 1.2, -0.5, 0, 24), (0.90, 0, 1.2, -0.5, 0, 24),
          (0.98, 0, 0.5, -0.95, 0, -12), (1.04, 0, 0, -0.80, 0, -27), (1.34, 0, 0, -0.80, 0, -27),
          (1.44, 0, 0.26, -0.35, -8, -10), (1.55, 0, 0, 0, 0, 0)]
    hook_arm = [(0.06, 0, 0, 0, 0, 0), (0.22, 1, -30, 21, 66, -24), (0.41, 1, -42, 23, 74, -34), (0.455, 1, 22, 23, 66, -30),
                (0.49, 1, 62, 14, 30, 10), (0.53, 1, 44, -18, 8, 24), (0.60, 0, 30, -18, 0, 20), (0.69, 0, 10, 0, 40, 0),
                (0.80, 1, 8, 12, 66, -20), (0.90, 1, 14, 14, 62, -20), (1.02, 0, 30, 0, 20, 0)]
    slam_arm = [(0.10, 0, 0, 0, 0, 0), (0.26, 1, 50, 8, 18, 10), (0.41, 1, 58, 10, 12, 14), (0.53, 0, 30, 0, 10, 0), (0.67, 0, 10, 0, 40, 0),
                (0.82, 1, 56, 16, 64, 30), (0.90, 1, 66, 18, 74, 40), (0.94, 1, 66, 8, 38, 10), (0.99, 1, 46, -14, 6, 10), (1.04, 0, 30, -14, 0, 0)]

    def hop(far):
        # The pair pushes off together and comes down turned with the hips
        return [(0, 0, 0, 0, 0, 0), (0.41, 0, 0, 0, 0, 0), (0.46, 0, 0.10, 0.30, -46, 0), (0.50, 0, 0.30, 0.10, -34, 6), (0.57, 0, 0, -0.35 - far, 0, 12),
                (0.88, 0, 0, -0.35 - far, 0, 12), (0.95, 0, 0.12, 0.20, -44, 4), (0.99, 0, 0.30, 0.0, -30, -4), (1.05, 0, 0, -0.45 + far, 0, -9),
                (1.48, 0, 0, -0.45 + far, 0, -9), (1.57, 0, 0.18, -0.2, -6, -4), (1.66, 0, 0, 0, 0, 0)]

    def strain(t):
        # Muscles shake under the load, then the landing rattles the head
        load = smooth((t - 0.20) / 0.1) * (1 - smooth((t - 0.40) / 0.03))
        ring = smooth((t - 1.00) / 0.02) * math.exp(-max(0.0, t - 1.02) / 0.10)
        return dict(up=0.8 * load * math.sin(t * 75), hr=7 * ring * math.sin((t - 1.0) * 58), y=0.03 * ring * math.sin((t - 1.0) * 50))
    return brawl(1.78, keys, {"FR": fr, "FL": fl, "RL": hop(0.08), "RR": hop(-0.08)}, {"FR": hook_arm, "FL": slam_arm}, strain)


def grab():
    """Flattens to the floor and goes silent, then shoots out with both arms open. Leaves at 0.70 s, arms close at 1.10 s."""
    flat = dict(y=-0.78, z=0.22, lp=-3, up=-4, hp=4, hr=10, tp=14)
    coil = dict(y=-0.88, z=0.46, lp=1, up=-3, hp=6, hr=0, tp=6)
    shoot = dict(y=-0.10, z=-0.45, lp=8, up=4, hp=4, tp=16)
    opened = dict(y=0.06, z=-0.35, lp=10, up=10, hp=10, tp=20)
    close = dict(y=-0.16, z=-0.45, lp=10, up=2, hp=-12, tp=4)
    settle = dict(y=-0.50, z=-0.36, lp=0, up=-4, hp=-8, tp=6)
    keys = [(0, {}), (0.20, flat), (0.52, dict(flat, y=-0.82, hr=-6)), (0.66, coil), (0.78, shoot), (0.94, opened),
            (1.10, close), (1.24, settle), (1.60, {})]
    front = [(0, 0, 0, 0, 0), (0.64, 0, 0, 0, 0), (0.76, 0.45, 0.70, -0.45, -24), (0.94, 0.62, 1.45, -0.80, -20),
             (1.06, 0.10, 1.30, -0.98, -4), (1.12, -0.06, 1.05, -0.85, 4), (1.24, 0, 0, -0.45, 0), (1.34, 0, 0, -0.45, 0),
             (1.44, 0, 0.22, -0.2, -6), (1.54, 0, 0, 0, 0)]
    hind = [(0, 0, 0, 0, 0), (0.69, 0, 0, 0, 0), (0.79, 0, 0.16, 0.50, -48), (0.95, 0, 0.42, 0.60, -50),
            (1.06, 0, 0.26, -0.10, -14), (1.12, 0, 0, -0.30, 0), (1.38, 0, 0, -0.30, 0), (1.47, 0, 0.16, -0.15, -6),
            (1.56, 0, 0, 0, 0)]
    return move(1.65, keys, {**pair("FR", "FL", front), **pair("RL", "RR", hind)})


def clutch():
    """Holds the prey up against the chest with both arms. Bites at 0.25 and 0.75 s."""
    def fn(t):
        beat = (0.5 - 0.5 * math.cos(h.TAU * 2 * t)) ** 2.0
        sway = s(t)
        paws = {}
        for leg in LEGS:
            c = rest_contact(leg)
            side = -1 if leg[1] == "L" else 1
            if leg[0] == "F":
                c = [side * (1.06 - 0.06 * beat) + 0.06 * sway, c[1] + 1.45 + 0.10 * s(t, 2, 0.2), c[2] - 0.62 + 0.12 * beat]
                paws[leg] = (c, -8)
            else:
                c[0] *= 1.18
                c[2] -= 0.20
                paws[leg] = (c, 0)
        return solve(dict(y=-0.30 - 0.05 * beat, z=0.10 - 0.10 * beat, x=0.05 * sway, lp=17 - 2 * beat, lr=3 * sway,
                          up=10 - 5 * beat, uy=7 * s(t, 1, -0.05), ur=-3 * sway,
                          hp=4 - 24 * beat, hy=14 * s(t, 1, -0.08), hr=20 * s(t, 1, -0.11),
                          tp=-10 - 4 * beat, ty=-16 * s(t, 1, -0.15)), paws)
    return dict(frames=60, loop=True, fn=fn, duty=1.0, phase={leg: 0 for leg in LEGS}, speed=0)


def scream():
    """Chest pumps up twice over planted arms, then everything goes out of the throat. Voice from 0.85 to 1.75 s."""
    swell = dict(y=-0.46, z=0.10, lp=3, up=3, hp=-16, tp=-6)
    gulp = dict(swell, y=-0.54, up=1, hp=-20)
    full = dict(y=-0.50, z=0.14, lp=5, up=6, hp=-12, tp=-14)
    blast = dict(y=-0.60, z=-0.24, lp=-4, up=-6, hp=20, tp=18)
    keys = [(0, {}), (0.24, swell), (0.38, gulp), (0.62, full), (0.76, dict(full, z=0.17, up=7)), (0.87, blast),
            (1.30, dict(blast, z=-0.20, hp=23)), (1.72, dict(blast, hp=17)), (2.10, {})]
    front = [(0, 0, 0, 0, 0), (0.08, 0, 0, 0, 0), (0.18, 0.18, 0.20, -0.14, -8), (0.27, 0.34, 0, -0.26, 0),
             (1.80, 0.34, 0, -0.26, 0), (1.90, 0.18, 0.20, -0.12, -6), (2.00, 0, 0, 0, 0)]

    def tremble(t):
        e = smooth((t - 0.85) / 0.05) * (1 - smooth((t - 1.62) / 0.14))
        fill = smooth((t - 0.30) / 0.3) * (1 - smooth((t - 0.76) / 0.06))
        return dict(hp=2.2 * e * math.sin(t * 72), up=(1.0 * e + 0.7 * fill) * math.sin(t * 64 + 1),
                    hy=13 * e * math.sin((t - 0.85) * 7.0), hr=5 * e * math.sin(t * 31), ty=9 * e * math.sin(t * 11))
    return move(2.15, keys, pair("FR", "FL", front), tremble)


def sonar():
    """Sits back, clicks faster and faster with small nods, then one sharp bow sends the pulse out at 0.90 s."""
    sit = dict(y=-0.50, z=0.24, lp=7, up=5, hp=8, tp=-8)
    ready = dict(sit, y=-0.46, z=0.32, up=8, hp=14)
    bow = dict(y=-0.62, z=-0.10, lp=-4, up=-8, hp=-4, tp=16)
    hear = dict(y=-0.56, z=0.02, lp=-2, up=-4, hp=4, hr=26, hy=14, tp=8)
    keys = [(0, {}), (0.26, sit), (0.80, ready), (0.91, bow), (1.02, dict(bow, y=-0.60)), (1.16, hear), (1.44, dict(hear, hr=-24, hy=-14)),
            (1.60, dict(hear, hr=-22, hy=-14)), (1.90, {})]

    def clicks(t):
        e = smooth((t - 0.14) / 0.1) * (1 - smooth((t - 0.82) / 0.05))
        # 6 to 18 nods a second, the same rise as the clicks in the sound
        phase = 6 * (t - 0.14) + 8 * max(0.0, t - 0.14) ** 2
        return dict(hp=-4.5 * e * abs(math.sin(math.pi * phase)) ** 3, hy=20 * e * math.sin((t - 0.14) * 9.0), hr=7 * e * math.sin((t - 0.14) * 9.0 - 0.6))
    return move(1.95, keys, {}, clicks)


def stagger():
    # Recoils from the noise of the hit with the head tucked and shaken
    hit = dict(y=-0.50, z=0.18, x=-0.06, lp=0, lr=3, up=-3, uy=-6, ur=4, hp=-16, hy=-22, hr=-22, tp=16, ty=20)
    daze = dict(y=-0.50, z=0.14, lp=-2, up=-4, uy=5, hp=-12, hy=16, hr=16, tp=6, ty=-14)
    keys = [(0, {}), (0.07, hit), (0.14, dict(hit, z=0.27)), (0.30, daze), (0.42, dict(daze, hy=-10, hr=-10)), (0.66, {})]
    step = [(0, 0, 0, 0, 0), (0.05, 0, 0, 0, 0), (0.12, -0.2, 0.28, 0.18, -8), (0.20, -0.24, 0, 0.26, 0),
            (0.46, -0.24, 0, 0.26, 0), (0.54, -0.2, 0.18, 0.12, 0), (0.61, 0, 0, 0, 0)]
    return move(0.68, keys, {"FL": step})


def build():
    return {
        "Idle": idle(),
        "Walk": gait(44, WALK_SPEED, 0.66, h.WALK_PHASE, (0.46, 0.34), 24, walk_body, (-0.02, 0.0), -0.08),
        "Run": gait(22, RUN_SPEED, 0.33, h.TROT_PHASE, (0.50, 0.46), 28, run_body, (-0.04, -0.06), -0.10, follow=0.35),
        "TurnL": h.turn(1, turn_body(1)),
        "TurnR": h.turn(-1, turn_body(-1)),
        "Attack1": rakes(),
        "Attack2": grab(),
        "Attack3": scream(),
        "Stagger": stagger(),
        "ProwlL": gait(40, PROWL_SPEED, 0.64, CREEP_PHASE, (0.42, 0.30), 22, prowl_body(1), (0.0, 0.0), -0.06, lean=6),
        "ProwlR": gait(40, PROWL_SPEED, 0.64, CREEP_PHASE, (0.42, 0.30), 22, prowl_body(-1), (0.0, 0.0), -0.06, lean=-6),
        "Pin": clutch(),
        "Sonar": sonar(),
    }


h.LUNGE = {"Attack1": ((0.41, 0.51, 28.0), (0.88, 0.98, 28.0)), "Attack2": (0.70, 1.10, 26.0)}
h.FILM = (("Idle", 1), ("Walk", 4), ("Sonar", 1), ("ProwlR", 4), ("Run", 7), ("Attack1", 1), ("Attack3", 1), ("Attack2", 1),
          ("Pin", 2), ("TurnL", 5), ("Stagger", 1))

if __name__ == "__main__":
    if "--only" in sys.argv:
        h.FILM = tuple((name, 2) for name in sys.argv[sys.argv.index("--only") + 1].split(","))
    h.main(build(), "ruko_pilot.blend")
