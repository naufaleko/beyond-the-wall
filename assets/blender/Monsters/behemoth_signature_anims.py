"""Armored Behemoth clips: a siege bull that carries its weight on the shoulders and fights with horns and hooves.

Check only:  python behemoth_signature_anims.py
Bake:        blender -b --factory-startup -P behemoth_signature_anims.py -- [--film dir view] [--sheet dir names]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hound_signature_anims as h
from crawler_signature_anims import act, both, crawl
from hound_signature_anims import LEGS, rest_contact, s, smooth, solve

h.SPECIES = "ArmoredBehemoth"
h.SPEC = h.base.PROFILES["ArmoredBehemoth"]["spec"]
h.HIP = h.SPEC["HipHeight"]
h.RBXMX = os.path.join(h.HERE, "rbxmx", "behemoth_pilot")
h.PREVIEW = os.path.join(h.HERE, "preview", "behemoth_pilot")
h.STAND = dict(y=-0.28, lp=-1, hp=-6, tp=-4)

# Must match MonsterConfig
WALK_SPEED, RUN_SPEED, RAM_SPEED = 4.8, 13.5, 34.0
TURN_RATE = 2.2

WALK_PHASE = {"RL": 0.0, "FL": 0.78, "RR": 0.5, "FR": 0.28}
GALLOP_PHASE = {"RL": 0.0, "RR": 0.88, "FR": 0.52, "FL": 0.40}


def walk_body(t):
    # The whole front drops onto each fore hoof and the heavy skull nods after it
    return dict(y=-0.42 + 0.09 * s(t, 2, 0.02), x=0.20 * s(t, 1, 0.30),
                lp=-1.5 + 1.4 * s(t, 2, 0.30), ly=3 * s(t), lr=4.5 * s(t, 1, 0.28),
                up=-2 - 2.4 * s(t, 2, 0.20), uy=-5 * s(t), ur=-7.5 * s(t, 1, 0.20),
                hp=-12 + 5.5 * s(t, 2, 0.42), hy=3.5 * s(t, 1, 0.55), hr=4 * s(t, 1, 0.1),
                tp=-6 + 3 * s(t, 2, 0.6), ty=15 * s(t, 1, 0.70))


def run_body(t):
    # A rocking gallop: the hump heaves up while the hind legs gather, then the front crashes down
    fold = math.cos(h.TAU * (t - 0.88))
    return dict(y=-0.40 + 0.17 * math.cos(h.TAU * (t - 0.32)), z=0.10 * fold,
                lp=8.5 * math.cos(h.TAU * (t - 0.04)) + 2.5 * fold, lr=2.5 * s(t, 1, 0.1), ly=2 * s(t),
                up=-7.5 * fold - 2, ur=-2.5 * s(t, 1, 0.1),
                hp=-14 + 9 * math.cos(h.TAU * (t - 0.20)), hr=3 * s(t, 1, 0.2),
                tp=8 - 16 * math.cos(h.TAU * (t - 0.18)), ty=6 * s(t))


def ram_body(t):
    # Horns stay level on the target while everything behind them pumps
    fold = math.cos(h.TAU * (t - 0.88))
    return dict(y=-0.44 + 0.12 * math.cos(h.TAU * (t - 0.32)), z=-0.15 + 0.12 * fold,
                lp=-1 + 6 * math.cos(h.TAU * (t - 0.04)) + 2.5 * fold, lr=1.5 * s(t, 1, 0.1),
                up=-5 - 5.5 * fold, hp=-27 + 3 * math.cos(h.TAU * (t - 0.22)), hr=2 * s(t, 1, 0.2),
                tp=26 - 9 * math.cos(h.TAU * (t - 0.18)), ty=5 * s(t))


def turn_body(side):
    def body(t):
        return dict(y=-0.34 + 0.05 * s(t, 2), x=side * -0.08, lr=side * 2.5, ly=side * 2, uy=side * 6, ur=side * 3, up=-3,
                    hp=-14 + 2 * s(t, 2, 0.3), hy=side * 30, hr=side * 8, ty=-side * 22, tp=-4)
    return body


def bump(t, c, w):
    return math.exp(-0.5 * (((t - c + 0.5) % 1.0 - 0.5) / w) ** 2)


def idle():
    """Bellows for lungs. Rolls its weight from shoulder to shoulder, looks along one horn, then tosses its head and stamps once."""
    def fn(t):
        look, toss, stamp = bump(t, 0.28, 0.07), bump(t, 0.66, 0.022), bump(t, 0.80, 0.012)
        breath = s(t, 3)
        sway = s(t, 1, 0.1)
        paws = {leg: (rest_contact(leg), 0) for leg in LEGS}
        c = rest_contact("FR")
        c[1] += 0.55 * stamp
        paws["FR"] = (c, -14 * stamp)
        return solve(dict(y=-0.32 + 0.05 * breath, x=0.17 * sway - 0.10 * stamp, lp=-1 - 0.7 * breath, lr=2.2 * sway,
                          up=1.8 * breath - 1.5 + 3 * toss, uy=5 * look, ur=-2.5 * sway + 2 * stamp,
                          hp=-15 - 2.5 * breath + 32 * toss + 4 * look, hy=27 * look - 10 * toss, hr=12 * look + 18 * toss,
                          tp=-5 + 2 * breath, ty=20 * s(t, 2, 0.4) * (0.4 + 0.6 * bump(t, 0.5, 0.15))), paws)
    return dict(frames=270, loop=True, fn=fn, duty=1.0, phase={leg: 0 for leg in LEGS}, speed=0)


def gore():
    """Sits back and lays one horn to the ground, drives in from the hind legs, then the whole neck and both fore hooves go up.
    Leaves at 0.52 s, the horns are under the prey at 0.66 s and throw it until 0.78 s."""
    dip = dict(y=-0.44, z=0.26, lp=-2, ly=-5, lr=-2, up=-6, uy=-7, ur=-3, hp=-36, hy=-12, hr=-20, tp=-12, ty=18)
    coil = dict(dip, y=-0.50, z=0.36, lp=-1, ly=-6, uy=-8, hp=-40, hr=-24, tp=-16)
    drive = dict(y=-0.34, z=-0.55, lp=-3, ly=2, lr=1, up=-8, uy=2, ur=0, hp=-42, hy=-2, hr=-12, tp=16, ty=4)
    heave = dict(y=0.16, z=-0.62, lp=13, ly=6, lr=4, up=13, uy=9, ur=6, hp=24, hy=12, hr=20, tp=-14, ty=-18)
    crown = dict(heave, y=0.34, z=-0.44, lp=17, up=17, uy=11, hp=42, hy=14, hr=24, tp=-24, ty=-22)
    fall = dict(y=-0.38, z=-0.50, lp=-3, ly=3, lr=-2, up=-7, uy=3, ur=-2, hp=-22, hy=4, hr=-6, tp=14, ty=10)
    sag = dict(fall, y=-0.46, lp=-2, up=-4, hp=-10, hy=0, hr=0, tp=2)
    keys = [(0, {}), (0.26, dip), (0.50, coil), (0.64, drive), (0.75, heave), (0.84, crown), (1.02, fall), (1.16, sag), (1.55, {})]
    front = [(0, 0, 0, 0, 0, 0), (0.50, 0, 0, 0, 0, 0), (0.58, 0, 0.35, -0.55, -16, 0), (0.65, 0, 0, -0.75, 0, 0), (0.67, 0, 0, -0.75, 0, 0),
             (0.74, 0, 1.75, -0.50, -24, 0), (0.80, 0, 2.5, -0.45, -30, 0), (0.87, 0, 2.9, -0.55, -30, 0), (1.01, 0, 0, -0.70, 0, 0), (1.22, 0, 0, -0.70, 0, 0),
             (1.33, 0, 0.30, -0.35, -10, 0), (1.44, 0, 0, 0, 0, 0)]
    hind = [(0, 0, 0, 0, 0, 0), (0.54, 0, 0, 0, 0, 0), (0.60, 0, 0.18, 0.15, -30, 0), (0.67, 0, 0, -0.55, 0, 0), (1.24, 0, 0, -0.55, 0, 0),
            (1.34, 0, 0.26, -0.28, -8, 0), (1.43, 0, 0, 0, 0, 0)]

    def strain(t):
        load = smooth((t - 0.24) / 0.1) * (1 - smooth((t - 0.50) / 0.04))
        ring = smooth((t - 1.01) / 0.02) * math.exp(-max(0.0, t - 1.03) / 0.10)
        return dict(hr=1.6 * load * math.sin(t * 62), up=0.7 * load * math.sin(t * 70), y=0.06 * ring * math.sin((t - 1.01) * 46))
    legs = both("FL", "FR", front)
    legs["RL"], legs["RR"] = hind, [(k[0] + (0.03 if 0.5 < k[0] < 1.3 else 0),) + tuple(k[1:]) for k in hind]
    return act(1.60, keys, legs, None, strain)


def stomps():
    """Two stomps. A short hop onto the fore hooves, then it stands right up and drops everything it weighs.
    Hooves hit the ground at 0.74 and 1.62 s."""
    sit = dict(y=-0.62, z=0.50, lp=2, up=-4, hp=-18, tp=-16)
    up1 = dict(y=0.62, z=0.30, lp=19, up=10, ur=3, hp=10, hr=-6, tp=-24, ty=8)
    hit1 = dict(y=-0.28, z=-0.30, lp=-3, up=-7, hp=-26, tp=22)
    load = dict(y=-0.50, z=0.34, lp=0, up=-7, hp=-30, tp=-4)
    up2 = dict(y=1.24, z=0.46, lp=33, up=17, hp=22, tp=-32)
    top = dict(up2, y=1.34, z=0.52, lp=36, up=20, hp=27, hr=0, tp=-36)
    hit2 = dict(y=-0.28, z=-0.46, lp=-3, up=-10, hp=-36, tp=34)
    dent = dict(hit2, y=-0.36, up=-10.5, hp=-40, tp=18)
    heavy = dict(y=-0.42, z=-0.32, lp=-2, up=-7, hp=-28, tp=-2)
    keys = [(0, {}), (0.26, sit), (0.50, up1), (0.58, dict(up1, y=0.66, hp=12)), (0.75, hit1), (0.94, load), (1.26, up2), (1.43, top),
            (1.63, hit2), (1.70, dent), (1.90, heavy), (2.06, dict(heavy, y=-0.50)), (2.45, {})]
    front = [(0, 0, 0, 0, 0, 0), (0.28, 0, 0, 0, 0, 0), (0.48, 0, 2.2, -0.50, -30, 0), (0.58, 0, 2.2, -0.50, -30, 0), (0.74, 0, 0, -0.45, 0, 0), (0.98, 0, 0, -0.45, 0, 0),
             (1.24, 0, 3.6, -0.60, -30, 0), (1.45, 0, 3.6, -0.60, -30, 0), (1.62, 0.10, 0, -0.75, 0, 0), (2.10, 0.10, 0, -0.75, 0, 0),
             (2.21, 0.05, 0.30, -0.35, -8, 0), (2.32, 0, 0, 0, 0, 0)]
    # Knees pulled up hard, then both legs are thrown down straight
    fold = [(0.30, 0, 0, 0, 0, 0), (0.44, 1, 34, 6, -60, -20), (0.60, 1, 44, 6, -66, -24), (0.68, 0.6, 30, 3, -14, 0), (0.73, 0, 20, 0, 0, 0),
            (1.02, 0, 0, 0, 0, 0), (1.20, 1, 38, 9, -66, -26), (1.43, 1, 52, 10, -74, -30), (1.52, 0.8, 40, 5, -18, 0), (1.60, 0, 20, 0, 0, 0)]
    trail = [(k[0] + 0.03 if 0.35 < k[0] < 1.45 else k[0],) + tuple(k[1:]) for k in fold]

    def quake(t):
        out = dict(y=0.0, hr=0.0, up=0.0)
        for at, size in ((0.74, 0.6), (1.62, 1.0)):
            ring = smooth((t - at) / 0.015) * math.exp(-max(0.0, t - at) / 0.11) * size
            out["y"] += 0.09 * ring * math.sin((t - at) * 48)
            out["hr"] += 4 * ring * math.sin((t - at) * 40)
        hang = smooth((t - 1.24) / 0.08) * (1 - smooth((t - 1.44) / 0.04))
        out["up"] += 1.0 * hang * math.sin(t * 66)
        return out
    return act(2.50, keys, both("FL", "FR", front), {"FL": fold, "FR": trail}, quake)


def paw_ground():
    """Lowers the horns and rakes the dirt twice with the right fore hoof, then sinks back onto the hind legs.
    The hoof rakes at 0.26 and 0.62 s, the charge starts at 1.10 s."""
    aim = dict(y=-0.44, z=0.10, x=-0.16, lp=-2, lr=-3, up=-7, ur=-4, hp=-30, hr=6, tp=12, ty=12)
    rake = dict(aim, y=-0.40, z=0.04, up=-9, uy=5, ur=2, hp=-36, hr=-8, ty=-14)
    coil = dict(y=-0.66, z=0.62, lp=4, up=-8, hp=-32, tp=30)
    keys = [(0, {}), (0.18, aim), (0.32, rake), (0.50, dict(aim, hp=-26)), (0.68, rake), (0.84, dict(aim, x=0, z=0.34, lr=0, ur=0, hr=0)), (1.04, coil), (1.15, dict(coil, z=0.52, y=-0.62))]
    hoof = [(0, 0, 0, 0, 0, 0), (0.06, 0, 0, 0, 0, 0), (0.18, 0, 0.75, -0.95, 10, 0), (0.24, 0, 0.0, -0.80, 0, 0), (0.38, 0, 0.02, 0.70, -26, 0),
            (0.52, 0, 0.75, -0.95, 10, 0), (0.59, 0, 0.0, -0.80, 0, 0), (0.74, 0, 0.02, 0.70, -26, 0), (0.84, 0, 0.35, 0.30, -8, 0), (0.93, 0, 0, 0, 0, 0)]

    def snort(t):
        load = smooth((t - 0.90) / 0.1)
        blow = sum(math.exp(-0.5 * ((t - at) / 0.035) ** 2) for at in (0.42, 0.79))
        return dict(hp=5 * blow, up=0.9 * load * math.sin(t * 72), hr=1.4 * load * math.sin(t * 58))
    return act(1.15, keys, {"FR": hoof}, None, snort)


def skid():
    """Sits down on its hind legs with the fore hooves dug in, swings its rear out and stands up. Slides until 0.60 s."""
    brake = dict(y=-0.80, z=0.62, lp=7, ly=5, lr=3, up=-3, uy=-4, hp=2, hy=-6, hr=-8, tp=-22, ty=-20)
    low = dict(brake, y=-0.98, z=0.72, ly=11, lr=5, uy=-9, hp=-12, hy=-12, ty=-34)
    rock = dict(y=-0.56, z=-0.24, lp=-4, ly=6, up=-6, uy=-4, hp=-24, hy=2, hr=6, tp=14, ty=18)
    keys = [(0, dict(y=-0.42, z=-0.1, lp=-2, up=-7, hp=-27, tp=24)), (0.12, brake), (0.34, low), (0.54, dict(low, y=-0.94)), (0.74, rock), (1.15, {})]
    front = [(0, 0, 0.2, 0.1, -10, 0), (0.09, 0, 0.0, -0.85, 14, 0), (0.60, 0, 0, -0.80, 10, 0), (0.78, 0, 0, -0.80, 0, 0), (0.88, 0, 0.3, -0.35, -8, 0), (0.98, 0, 0, 0, 0, 0)]
    hind = [(0, 0, 0.2, 0, -20, 0), (0.11, 0, 0, -0.75, 8, 0), (0.62, 0, 0, -0.75, 4, 0), (0.84, 0, 0, -0.75, 0, 0), (0.94, 0, 0.26, -0.35, -8, 0), (1.04, 0, 0, 0, 0, 0)]

    def judder(t):
        e = smooth(t / 0.08) * (1 - smooth((t - 0.50) / 0.1))
        return dict(y=0.05 * e * math.sin(t * 84), up=1.1 * e * math.sin(t * 70))
    return act(1.20, keys, {**both("FL", "FR", front), **both("RL", "RR", hind)}, None, judder)


def crash():
    """The skull stops dead and the rest of the bull keeps coming: rear off the ground, then it bounces back, sinks
    between its splayed legs with a swinging head and has to shake itself awake. Hits at 0 s, back on its feet at 2.5 s."""
    ram = dict(y=-0.42, z=-0.1, lp=-2, up=-7, hp=-27, tp=24)
    jam = dict(y=-0.05, z=-0.95, lp=-9, ly=5, lr=3, up=-8, uy=-8, ur=-3, hp=-10, hy=-10, hr=-16, tp=38, ty=14)
    bounce = dict(y=-0.50, z=0.42, lp=1, ly=3, lr=-3, up=2, uy=5, ur=4, hp=24, hy=14, hr=22, tp=-20, ty=-26)
    knees = dict(y=-0.46, z=0.12, lp=-4, ly=2, lr=-2, up=-7, uy=-4, ur=-2, hp=-34, hy=-14, hr=-16, tp=-10, ty=10)
    reel = dict(knees, y=-0.48, x=0.18, lr=2, ur=2, uy=4, hp=-28, hy=20, hr=20, ty=-14)
    reel2 = dict(knees, x=-0.14, lr=-2, ur=-2, hp=-36, hy=-16, hr=-14, ty=12)
    push = dict(y=-0.52, z=0.10, lp=-2, up=-5, hp=-24, tp=4)
    keys = [(0, ram), (0.07, jam), (0.13, dict(jam, z=-1.02, lp=-10)), (0.30, bounce), (0.52, knees), (0.66, dict(knees, y=-0.40)), (1.00, reel), (1.42, reel2),
            (1.78, dict(knees, hp=-32, hy=6)), (2.02, push), (2.40, dict(push, y=-0.44, hp=-14)), (2.60, {})]
    front = [(0, 0, 0, -0.55, 0, 0), (0.13, 0, 0, -0.55, 0, 0), (0.24, 0.20, 0.35, -0.15, -14, 0), (0.34, 0.48, 0, 0.10, 0, 0), (1.90, 0.48, 0, 0.10, 0, 0),
             (2.02, 0.2, 0.34, 0.05, -8, 0), (2.14, 0, 0, 0, 0, 0)]
    late = [(k[0] + (0.14 if k[0] > 1.5 else 0.03 if k[0] > 0.1 else 0),) + tuple(k[1:]) for k in front]
    hind = [(0, 0, 0.3, 0.2, -24, 0), (0.08, 0, 0.75, 0.15, -40, 0), (0.15, 0, 0.75, 0.10, -36, 0), (0.28, 0.05, 0, 0.35, 0, 0), (2.10, 0.05, 0, 0.35, 0, 0),
            (2.20, 0, 0.28, 0.2, -8, 0), (2.30, 0, 0, 0, 0, 0)]

    def daze(t):
        out = math.exp(-0.5 * ((t - 2.16) / 0.13) ** 2)
        ring = math.exp(-t / 0.12)
        return dict(hr=24 * out * math.sin(t * 34), hy=7 * out * math.sin(t * 34 + 1), ur=5 * out * math.sin(t * 34 - 0.5),
                    ty=14 * out * math.sin(t * 34 - 1.2), y=0.06 * ring * math.sin(t * 50))
    legs = {**both("FL", "FR", front), **both("RL", "RR", hind)}
    legs["FL"] = [(k[0], -k[1]) + tuple(k[2:]) for k in late]
    legs["FR"] = front
    return act(2.65, keys, legs, None, daze)


def stagger():
    hit = dict(y=-0.50, z=0.22, x=0.14, lp=0, lr=-3, ly=3, up=-2, uy=5, ur=-5, hp=14, hy=18, hr=-20, tp=-16, ty=-24)
    sag = dict(y=-0.55, z=0.30, x=0.28, lp=-2, lr=-3, up=-5, uy=-3, hp=-30, hy=-10, hr=10, tp=8, ty=16)
    keys = [(0, {}), (0.09, hit), (0.17, dict(hit, z=0.32)), (0.40, sag), (0.54, dict(sag, y=-0.48)), (0.90, {})]
    step = [(0, 0, 0, 0, 0, 0), (0.05, 0, 0, 0, 0, 0), (0.15, 0.30, 0.45, 0.2, -10, 0), (0.28, 0.55, 0, 0.35, 0, 0), (0.60, 0.55, 0, 0.35, 0, 0),
            (0.70, 0.3, 0.28, 0.15, 0, 0), (0.80, 0, 0, 0, 0, 0)]
    late = [(0, 0, 0, 0, 0, 0), (0.20, 0, 0, 0, 0, 0), (0.30, 0.2, 0.35, 0.15, -8, 0), (0.39, 0.40, 0, 0.25, 0, 0), (0.66, 0.40, 0, 0.25, 0, 0),
            (0.75, 0.2, 0.2, 0.1, 0, 0), (0.84, 0, 0, 0, 0, 0)]
    return act(0.92, keys, {"FR": step, "RR": late})


def build():
    return {
        "Idle": idle(),
        "Walk": crawl(50, WALK_SPEED, 0.66, WALK_PHASE, (0.55, 0.46), 22, walk_body, (-0.05, 0.0), 0.06),
        "Run": crawl(30, RUN_SPEED, 0.28, GALLOP_PHASE, (0.75, 0.80), 28, run_body, (0.05, -0.15), 0.08, follow=0.4),
        "TurnL": h.turn(1, turn_body(1), frames=26, rate=TURN_RATE),
        "TurnR": h.turn(-1, turn_body(-1), frames=26, rate=TURN_RATE),
        "Attack1": gore(),
        "Attack2": stomps(),
        "Attack3": paw_ground(),
        "Stagger": stagger(),
        "Ram": crawl(20, RAM_SPEED, 0.19, GALLOP_PHASE, (0.80, 0.90), 30, ram_body, (0.05, -0.15), 0.10, follow=0.35),
        "Skid": skid(),
        "Crash": crash(),
    }


h.LUNGE = {"Attack1": (0.52, 0.68, 26.0), "Skid": tuple((i * 0.1, i * 0.1 + 0.1, v) for i, v in enumerate((30, 24, 17, 11, 6, 2)))}
h.FILM = (("Idle", 1), ("Walk", 4), ("Run", 6), ("Attack1", 2), ("Attack2", 1), ("Attack3", 1), ("Ram", 5), ("Skid", 1), ("Attack3", 1), ("Ram", 4), ("Crash", 1),
          ("TurnL", 4), ("Stagger", 1))

near_stage = h.stage


def stage(arm):
    # The bull is half again as big as the others
    scene, stripes, cams = near_stage(arm)
    for cam in cams.values():
        cam.location = cam.location * 1.75
        # Room above for the horn toss and the rear-up
        cam.location.z += 1.1
    return scene, stripes, cams


h.stage = stage

if __name__ == "__main__":
    if h.base.bpy:
        import render_blocking_previews
        # The game hangs the shoulder plates on the chest
        render_blocking_previews.COMPONENT_BONES.update(Comp_FrontLeftPlate="UpperTorso", Comp_FrontRightPlate="UpperTorso")
    if "--only" in sys.argv:
        h.FILM = tuple((name, 2) for name in sys.argv[sys.argv.index("--only") + 1].split(","))
    h.main(build(), "behemoth_pilot.blend")
