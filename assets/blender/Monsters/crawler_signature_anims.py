"""Ciliwung Crawler clips: a river crocodile that lies like a log, then spins, snaps and rolls with its whole weight.

Check only:  python crawler_signature_anims.py
Bake:        blender -b --factory-startup -P crawler_signature_anims.py -- [--film] [--sheet]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hound_signature_anims as h
from hound_signature_anims import LEGS, app, contact_of, gait, rest_contact, ry, s, smooth, solve, track

h.SPECIES = "CiliwungCrawler"
h.SPEC = h.base.PROFILES["CiliwungCrawler"]["spec"]
h.HIP = h.SPEC["HipHeight"]
h.RBXMX = os.path.join(h.HERE, "rbxmx", "crawler_pilot")
h.PREVIEW = os.path.join(h.HERE, "preview", "crawler_pilot")
h.STAND = dict(y=-0.24, lp=-1, up=-1, hp=1, tp=-3)

# Must match MonsterConfig
WALK_SPEED, PROWL_SPEED, RUN_SPEED = 5.4, 5.0, 16.5
# Lateral walk: RL, FL, RR, FR
CREEP_PHASE = {"RL": 0.0, "FL": 0.76, "RR": 0.5, "FR": 0.26}


# A heavy reptile pivots slowly, must match TurnClipRate in MonsterConfig
TURN_RATE = 3.2


def crawl(*args, **kw):
    """gait, aimed again until every planted paw really stays where it stands."""
    first = h.solve
    clip = gait(*args, **kw)
    inner = clip["fn"]

    def fn(t):
        h.solve = lambda body, paws: h.planted_with(first, body, paws)
        try:
            return inner(t)
        finally:
            h.solve = first
    return dict(clip, fn=fn)


def walk_body(t):
    # The spine bends like a river: hips, chest and tail each answer the part before
    return dict(y=-0.38 + 0.03 * s(t, 2, 0.05), x=0.10 * s(t, 1, 0.30), lp=-1 + 0.6 * s(t, 2, 0.3),
                ly=8 * s(t, 1, 0.02), lr=3 * s(t, 1, 0.28), up=-1 - 0.8 * s(t, 2, 0.2), uy=-15 * s(t), ur=-5 * s(t, 1, 0.2),
                hp=1 + 1.2 * s(t, 2, 0.45), hy=7 * s(t, 1, 0.42), hr=3 * s(t, 1, 0.1), tp=-3 + 2 * s(t, 2, 0.6), ty=-30 * s(t, 1, -0.14))


def prowl_body(side):
    def body(t):
        return dict(y=-0.42 + 0.02 * s(t, 2, 0.05), ly=5 * s(t), lr=2 * s(t, 1, 0.25),
                    up=-2, uy=-10 * s(t) + side * 5, ur=-3 * s(t, 1, 0.2), hp=-3, hy=side * 42, hr=side * 5,
                    tp=-4, ty=-side * 12 - 20 * s(t, 1, -0.14))
    return body


def run_body(t):
    # Belly run: legs windmill in diagonal pairs while the trunk snakes
    return dict(y=-0.30 + 0.06 * s(t, 2, 0.10), lp=1 + 2 * s(t, 2, 0.3), ly=9 * s(t, 1, 0.05), lr=5 * s(t, 1, 0.25),
                up=-2 - 2 * s(t, 2, 0.2), uy=-16 * s(t, 1, 0.05), ur=-7 * s(t, 1, 0.22),
                hp=4 + 2 * s(t, 2, 0.5), hy=4 * s(t, 1, 0.05), hr=5 * s(t, 1, 0.3), tp=2 + 4 * s(t, 2), ty=-36 * s(t, 1, -0.10))


def turn_body(side):
    def body(t):
        return dict(y=-0.24 + 0.03 * s(t, 2), lr=side, ly=side, uy=side * 4, ur=side, up=-2,
                    hy=side * 34, hr=side * 4, ty=side * 30, tp=-3)
    return body


def idle():
    """A log in the reeds. Long stillness, a slow breath in the flanks, one sideways look and a lazy tail."""
    def fn(t):
        look = math.exp(-0.5 * ((t - 0.62) / 0.06) ** 2)
        gulp = math.exp(-0.5 * ((t - 0.30) / 0.03) ** 2)
        breath = s(t, 2)
        paws = {leg: (rest_contact(leg), 0) for leg in LEGS}
        return solve(dict(y=-0.40 + 0.035 * breath, x=0.05 * s(t), lp=-0.6 * breath, lr=1.5 * s(t), up=1.2 * breath - 2 * gulp,
                          uy=8 * look, hp=-2 + 9 * gulp, hy=30 * look, hr=6 * look, tp=-5, ty=16 * s(t, 1, 0.4) + 6 * s(t, 2, 0.1)), paws)
    return dict(frames=240, loop=True, fn=fn, duty=1.0, phase={leg: 0 for leg in LEGS}, speed=0)


def act(seconds, body_keys, paw_keys, limb_keys=None, shake=None, flight=None):
    """Keyed move for a body that can turn all the way round.
    paw_keys[leg] = [(time, dx, height, dz, pitch, yaw the paw has turned to)], the offset turns with the yaw.
    Between the two flight times the legs turn with the body, no paw has to know where it is.
    limb_keys[leg] = [(time, share, swing, spread, elbow, wrist)] goes to swing_limb."""
    chans = {k: [(tm, {**h.BODY0, **h.STAND, **b}[k]) for tm, b in body_keys] for k in h.BODY0}

    def fn(t01):
        t = t01 * seconds
        fade = smooth((seconds - t) / 0.08)
        body = {k: track(ks, t - h.LAG.get(k[0], 0) * fade) for k, ks in chans.items()}
        for k, v in (shake(t) if shake else {}).items():
            body[k] += v
        paws = {}
        for leg in LEGS:
            ks = paw_keys.get(leg, [(0, 0, 0, 0, 0, 0)])
            x, up, z, pitch, yaw = (track([(k[0], k[i]) for k in ks], t) for i in range(1, 6))
            if flight:
                free = smooth((t - flight[0]) / 0.05) * (1 - smooth((t - flight[1] + 0.05) / 0.05))
                yaw += (body["ly"] + (body["uy"] if leg[0] == "F" else 0) - yaw) * free
            c = rest_contact(leg)
            c = app(ry(math.radians(yaw)), [c[0] + x, c[1], c[2] + z])
            c[1] += max(0.0, up)
            paws[leg] = (c, pitch, yaw)
        pose, misses = solve(body, paws)
        for leg, ks in (limb_keys or {}).items():
            share, *turns = (track([(k[0], k[i]) for k in ks], t) for i in range(1, 6))
            if share > 0:
                h.swing_limb(pose, leg, share, *turns)
                misses[leg] = 0.0
        return pose, misses
    return dict(frames=round(seconds * h.FPS), loop=False, fn=fn)


def both(a, b, keys):
    return {a: keys, b: [(k[0], -k[1]) + tuple(k[2:]) for k in keys]}


def tail_sweep():
    """Bends into a C away from the spin and trembles there, then throws itself round once, low, with the tail trailing and
    cracking past the head. Leaves the ground at 0.55 s, the tail is dangerous from 0.58 to 0.96 s."""
    coil = dict(y=-0.38, z=0.06, lr=3, ly=-20, uy=-13, ur=2, up=-2, hp=-4, hy=-62, hr=-10, tp=-4, ty=-36)
    wound = dict(coil, y=-0.44, ly=-25, uy=-15, lr=3, hy=-70, ty=-41)
    whip = dict(y=-0.10, lr=-7, lp=-3, ly=108, uy=18, ur=-2, up=2, hp=4, hy=160, hr=-8, tp=-7, ty=-41)
    crack = dict(y=-0.08, lr=-8, lp=-3, ly=274, uy=18, ur=-2, up=2, hp=4, hy=316, hr=-8, tp=-7, ty=-24)
    slam = dict(y=-0.44, lr=4, ly=374, uy=-5, ur=2, up=-3, hp=-7, hy=356, hr=8, tp=-4, ty=41)
    dig = dict(y=-0.40, lr=2, ly=368, uy=-5, up=-2, hp=-3, hy=350, tp=-4, ty=30)
    end = dict(ly=360, hy=360)
    keys = [(0, {}), (0.24, coil), (0.50, wound), (0.57, dict(wound, y=-0.30, ly=-12, uy=-7, hy=-16)), (0.68, whip), (0.83, crack), (0.98, slam), (1.12, dig), (1.30, dict(dig, ly=363, hy=356, ty=-14)),
            (1.60, end)]

    def paw(push, turned, landed, tuck):
        return [(0, 0, 0, 0, 0, 0), (0.06, 0, 0, 0, 0, 0), (0.14, 0, 0.20, 0, -6, turned / 2), (0.24, 0, 0, 0, 0, turned), (push, 0, 0, 0, 0, turned),
                (0.67, 0, 0.45, tuck, -24, 105), (0.83, 0, 0.45, tuck, -24, 270), (0.96, 0, 0, 0, 0, landed), (1.22, 0, 0, 0, 0, landed),
                (1.31, 0, 0.18, 0, -6, (landed + 360) / 2), (1.40, 0, 0, 0, 0, 360)]
    front, hind = paw(0.55, -33, 366, 0.20), paw(0.57, -20, 370, -0.20)
    paws = {"FL": front, "FR": front, "RL": hind, "RR": hind}

    def strain(t):
        load = smooth((t - 0.22) / 0.1) * (1 - smooth((t - 0.50) / 0.04))
        ring = smooth((t - 0.97) / 0.02) * math.exp(-max(0.0, t - 0.99) / 0.09)
        return dict(uy=1.0 * load * math.sin(t * 72), ty=3 * load * math.sin(t * 60), y=0.04 * ring * math.sin((t - 0.97) * 48))
    return act(1.65, keys, paws, None, strain, (0.55, 0.96))


def snap():
    """Sinks flat and pulls its neck in, then the hind legs fire the whole body like a bolt. The head turns on its side to bite.
    Leaves at 0.62 s, the jaws shut at 0.82 s."""
    flat = dict(y=-0.42, z=0.30, lp=-1, up=-3, uy=7, hp=-4, hy=-4, tp=-8, ty=-16)
    coil = dict(flat, y=-0.43, z=0.46, lp=-3, up=4, uy=9, hp=8, hy=-8, hr=12, tp=-14, ty=-26)
    bolt = dict(y=0.02, z=-0.45, lp=10, up=5, hp=18, hr=-18, tp=14, ty=8)
    jaws = dict(y=-0.16, z=-0.80, lp=-4, up=-7, uy=-8, ur=-5, hp=-15, hy=-9, hr=34, tp=18, ty=14)
    wrench = dict(y=-0.36, z=-0.66, lp=-2, lr=4, up=-3, uy=9, ur=4, hp=-8, hy=26, hr=-30, tp=-4, ty=-30)
    settle = dict(y=-0.38, z=-0.50, lr=-2, up=-2, uy=-6, hy=-14, hr=12, ty=18)
    keys = [(0, {}), (0.24, flat), (0.46, dict(flat, y=-0.43, z=0.38)), (0.60, coil), (0.70, bolt), (0.82, jaws), (0.96, wrench),
            (1.12, settle), (1.55, {})]
    front = [(0, 0, 0, 0, 0, 0), (0.59, 0, 0, 0, 0, 0), (0.68, -0.10, 0.50, -0.25, -24, 0), (0.78, -0.10, 0.38, -0.80, -6, 0), (0.86, 0, 0, -0.70, 0, 0),
             (1.18, 0, 0, -0.70, 0, 0), (1.28, 0, 0.22, -0.35, -8, 0), (1.38, 0, 0, 0, 0, 0)]
    hind = [(0, 0, 0, 0, 0, 0), (0.63, 0, 0, 0, 0, 0), (0.71, 0, 0.12, 0.45, -46, 0), (0.79, 0, 0.30, 0.20, -30, 0), (0.89, 0, 0, -0.45, 0, 0),
            (1.26, 0, 0, -0.45, 0, 0), (1.35, 0, 0.18, -0.2, -6, 0), (1.45, 0, 0, 0, 0, 0)]
    return act(1.60, keys, {**both("FL", "FR", front), **both("RL", "RR", hind)}, None,
               lambda t: dict(up=0.8 * math.sin(t * 74) * smooth((t - 0.30) / 0.2) * (1 - smooth((t - 0.58) / 0.04))))


# Outline of the trunk from behind (x, y) with the legs folded in, from the model: belly, flanks, folded legs, shell and its ridge
HULL = ((0.9, -0.62), (1.35, -0.3), (1.62, 0.05), (1.74, 0.35), (1.1, 1.1), (0.3, 1.40))


def lying_height(roll):
    a = math.radians(roll)
    return max(-(x * math.sin(a) + y * math.cos(a)) for px, y in HULL for x in (px, -px)) - h.HIP


def death_roll():
    """One full turn around its own length with the prey in its jaws. The chest leads, the hips and tail are dragged after it."""
    def fn(t):
        # Heaves onto its back, hangs there for a blink, then crashes over
        def angle(u):
            return 360 * u - 20 * math.sin(h.TAU * u) + 7 * math.sin(2 * h.TAU * u)
        chest, hips = angle(t), angle(t) - 16
        height = sum(lying_height(hips + 8 + d) for d in (-24, -12, 0, 12, 24)) / 5
        pose, misses = solve(dict(y=height, x=0.18 * s(t, 1, 0.1), lr=hips, ly=7 * s(t, 1, 0.2), lp=3 * s(t, 1, 0.45)),
                             {leg: (rest_contact(leg), 0) for leg in LEGS})
        flail = s(t, 2)
        pose["UpperTorso"] = ((5 * s(t, 1, 0.3), 8 * s(t, 1, 0.05), chest - hips), (0, 0, 0))
        pose["Head"] = ((10 * s(t, 2, 0.1), 12 * s(t, 1, 0.4), 20), (0, 0, 0))
        pose["Tail"] = ((14 * s(t, 1, 0.5), 30 * s(t, 1, 0.15), 0), (0, 0, 0))
        for leg in LEGS:
            sign = 1 if leg[1] == "R" else -1
            kick = flail * sign * (1 if leg[0] == "F" else -1)
            # Crocodiles press their legs back along the flanks, standing legs would prop the body up
            pose[f"{leg}_UpperLeg"] = ((-60 + 7 * kick, 0, sign * 8), (0, 0, 0))
            pose[f"{leg}_LowerLeg"] = ((-24 + 14 * kick, 0, 0), (0, 0, 0))
            pose[f"{leg}_Foot"] = ((-34 + 10 * kick, 0, 0), (0, 0, 0))
            misses[leg] = 0.0
        low = min(contact_of(pose, leg)[1] for leg in LEGS) + h.HIP
        if low < 0:
            turn, at = pose["LowerTorso"]
            pose["LowerTorso"] = (turn, (at[0], at[1] - low, at[2]))
        return pose, misses
    return dict(frames=42, loop=True, fn=fn, duty=1.0, phase={leg: 0 for leg in LEGS}, speed=0)


def bile():
    """Rears on straight arms while the sac pumps full, then heaves three times from left to right. Bile leaves at 0.80, 1.02 and 1.24 s."""
    gag = dict(y=-0.40, z=0.16, lp=-1, up=-3, uy=6, hp=-14, hy=10, tp=-6, ty=-10)
    full = dict(y=-0.56, z=0.20, lp=8, up=8, uy=6, hp=24, hy=26, tp=-12, ty=-24)
    first = dict(y=-0.40, z=-0.24, lp=-1, up=-4, uy=9, hp=2, hy=26, tp=10, ty=-14)
    reload1 = dict(y=-0.46, z=0.02, lp=4, up=5, uy=4, hp=16, hy=8, tp=0, ty=-4)
    second = dict(first, z=-0.27, uy=0, hy=0, ty=0)
    reload2 = dict(reload1, uy=-6, hy=-10, ty=8)
    third = dict(first, z=-0.30, uy=-9, hy=-28, hp=0, ty=18)
    spent = dict(y=-0.40, z=-0.18, up=-3, uy=-6, hp=-16, hy=-12, tp=-4, ty=10)
    keys = [(0, {}), (0.20, gag), (0.34, dict(gag, hp=-8)), (0.62, full), (0.72, dict(full, z=0.38, hp=27)), (0.81, first), (0.92, reload1), (1.03, second),
            (1.14, reload2), (1.25, third), (1.48, spent), (1.90, {})]
    front = [(0, 0, 0, 0, 0, 0), (0.30, 0, 0, 0, 0, 0), (0.40, -0.10, 0.20, -0.05, -8, 0), (0.50, -0.18, 0, -0.10, 0, 0), (1.55, -0.18, 0, -0.10, 0, 0),
             (1.65, -0.1, 0.18, -0.05, -6, 0), (1.75, 0, 0, 0, 0, 0)]

    def pump(t):
        e = smooth((t - 0.22) / 0.1) * (1 - smooth((t - 0.70) / 0.05))
        return dict(hp=3.5 * e * math.sin(t * 30), up=2.2 * e * math.sin(t * 30 + 1.2), y=0.03 * e * math.sin(t * 30))
    return act(1.95, keys, both("FL", "FR", front), None, pump)


def stagger():
    hit = dict(y=-0.36, z=0.20, x=0.10, lr=-5, ly=5, up=-2, uy=8, ur=-4, hp=14, hy=24, hr=-22, tp=10, ty=-34)
    sag = dict(y=-0.44, z=0.22, x=0.12, lr=3, up=-3, uy=-8, hp=-14, hy=-14, hr=12, tp=-8, ty=28)
    keys = [(0, {}), (0.07, hit), (0.14, dict(hit, z=0.30)), (0.34, sag), (0.46, dict(sag, y=-0.46)), (0.74, {})]
    step = [(0, 0, 0, 0, 0, 0), (0.05, 0, 0, 0, 0, 0), (0.12, 0.0, 0.24, 0.15, -8, 0), (0.20, 0.05, 0, 0.22, 0, 0), (0.50, 0.05, 0, 0.22, 0, 0),
            (0.58, 0.1, 0.16, 0.1, 0, 0), (0.66, 0, 0, 0, 0, 0)]
    return act(0.76, keys, {"FR": step})


def build():
    return {
        "Idle": idle(),
        "Walk": crawl(32, WALK_SPEED, 0.60, CREEP_PHASE, (0.30, 0.26), 20, walk_body, (-0.02, 0.02), 0.0),
        "Run": crawl(18, RUN_SPEED, 0.30, h.TROT_PHASE, (0.40, 0.38), 26, run_body, (-0.04, 0.0), 0.0, follow=0.35),
        "TurnL": h.turn(1, turn_body(1), frames=14, rate=TURN_RATE),
        "TurnR": h.turn(-1, turn_body(-1), frames=14, rate=TURN_RATE),
        "Attack1": tail_sweep(),
        "Attack2": snap(),
        "Attack3": bile(),
        "Stagger": stagger(),
        "ProwlL": crawl(28, PROWL_SPEED, 0.62, CREEP_PHASE, (0.26, 0.22), 18, prowl_body(1), (0.0, 0.0), 0.0, lean=5),
        "ProwlR": crawl(28, PROWL_SPEED, 0.62, CREEP_PHASE, (0.26, 0.22), 18, prowl_body(-1), (0.0, 0.0), 0.0, lean=-5),
        "Pin": death_roll(),
    }


h.LUNGE = {"Attack2": (0.62, 0.82, 36.0)}
h.FILM = (("Idle", 1), ("Walk", 5), ("ProwlR", 4), ("Run", 9), ("Attack1", 2), ("Attack3", 1), ("Attack2", 1), ("Pin", 3), ("TurnL", 5),
          ("Stagger", 1))

if __name__ == "__main__":
    if "--only" in sys.argv:
        h.FILM = tuple((name, 2) for name in sys.argv[sys.argv.index("--only") + 1].split(","))
    h.main(build(), "crawler_pilot.blend")
