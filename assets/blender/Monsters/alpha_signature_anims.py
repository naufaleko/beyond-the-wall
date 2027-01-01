"""Nocturnal Alpha Hound clips: the Hound rig at the same size, moved like the heavier and calmer animal.

Check only:  python alpha_signature_anims.py
Bake:        blender -b --factory-startup -P alpha_signature_anims.py -- [--film] [--sheet]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hound_signature_anims as h
from hound_signature_anims import LEGS, app, gait, move, pair, rest_contact, ry, s, smooth, solve

h.SPECIES = "NocturnalAlphaHound"
h.RBXMX = os.path.join(h.HERE, "rbxmx", "alpha_pilot")
h.PREVIEW = os.path.join(h.HERE, "preview", "alpha_pilot")

# Must match MonsterConfig. Species.Scale is 1.14, but the rig the game builds is not enlarged
WALK_SPEED, PROWL_SPEED, RUN_SPEED = 5.2, 6.5, 20.0
STALK_PHASE = {"RL": 0.0, "FL": 0.78, "RR": 0.5, "FR": 0.28}


def walk_body(t):
    # Head carried high and still while the shoulders roll under it
    return dict(y=-0.49 + 0.045 * s(t, 2, 0.05), x=0.07 * s(t, 1, 0.30),
                lp=0.0 + 1.0 * s(t, 2, 0.30), ly=3.5 * s(t, 1, 0.02), lr=4.5 * s(t, 1, 0.28),
                up=1 - 1.2 * s(t, 2, 0.20), uy=-5 * s(t), ur=-6 * s(t, 1, 0.20),
                hp=5 + 0.8 * s(t, 2, 0.45), hy=1.2 * s(t, 1, 0.55), tp=10 + 1.5 * s(t, 2, 0.6), ty=5 * s(t, 1, 0.70))


def prowl_body(side):
    def body(t):
        # Chest hangs between the shoulder blades, skull locked on the prey
        return dict(y=-0.50 + 0.04 * s(t, 2, 0.05), lp=-1.5, ly=3 * s(t) + side * 3, lr=3 * s(t, 1, 0.25),
                    up=-7 - 1.2 * s(t, 2, 0.2), uy=-4 * s(t) + side * 8, ur=-6 * s(t, 1, 0.2),
                    hp=-3, hy=side * 46, hr=side * 4, tp=-4, ty=-side * 10 + 4 * s(t, 1, 0.7))
    return body


def run_body(t):
    fold = math.cos(h.TAU * (t - 0.88))
    return dict(y=-0.36 + 0.13 * math.cos(h.TAU * (t - 0.36)), z=0.12 * fold,
                lp=8.5 * math.cos(h.TAU * (t - 0.02)) + 3.5 * fold, lr=2.4 * s(t, 1, 0.1), ly=1.5 * s(t),
                up=-13.0 * fold - 2.0, ur=-3 * s(t, 1, 0.1),
                hp=-2 + 3.0 * math.cos(h.TAU * (t - 0.10)),
                tp=9 - 11 * math.cos(h.TAU * (t - 0.18)), ty=3 * s(t))


def turn_body(side):
    def body(t):
        return dict(y=-0.36 + 0.03 * s(t, 2), lr=side * 2, ly=side * 3, uy=side * 6, ur=side * 2, up=-2,
                    hp=-2, hy=side * 36, hr=side * 4, ty=-side * 16, tp=4)
    return body


def idle():
    def bump(t, c, w):
        return math.exp(-0.5 * (((t - c + 0.5) % 1.0 - 0.5) / w) ** 2)

    def fn(t):
        stare = smooth((t - 0.12) / 0.05) * (1 - smooth((t - 0.38) / 0.07))
        scrape = [smooth((t - a) / 0.035) * (1 - smooth((t - a - 0.035) / 0.05)) for a in (0.58, 0.69)]
        lift = [math.sin(math.pi * max(0.0, min(1.0, (t - a + 0.01) / 0.045))) for a in (0.58, 0.69)]
        breath = s(t, 2)
        paws = {leg: (rest_contact(leg), 0) for leg in LEGS}
        c = rest_contact("FR")
        c[1] += 0.26 * max(lift)
        c[2] += -0.34 * sum(scrape)
        paws["FR"] = (c, -6 * max(lift))
        dig = bump(t, 0.68, 0.07)
        return solve(dict(y=-0.24 + 0.03 * breath - 0.06 * dig, x=0.05 * s(t) - 0.10 * dig, lp=1 - 0.5 * breath,
                          lr=1.2 * s(t), up=3.5 + 1.2 * breath - 6 * dig, uy=-8 * stare, ur=3 * dig,
                          hp=7 - 15 * dig + 3 * stare, hy=-36 * stare, hr=-3 * stare,
                          tp=8 + 1.5 * s(t, 2, 0.3), ty=4 * s(t, 1, 0.4)), paws)
    return dict(frames=216, loop=True, fn=fn, duty=1.0, phase={leg: 0 for leg in LEGS}, speed=0)


def claws():
    """Right paw, left paw, then both from above. Claws land at 0.51, 1.08 and 1.78 s."""
    cock_r = dict(y=-0.46, z=0.22, lp=5, ly=-6, lr=-2, up=5, uy=-13, ur=6, hp=6, hy=-4, hr=-6, tp=-8, ty=12)
    rake_r = dict(y=-0.40, z=-0.34, lp=1, ly=6, lr=3, up=-4, uy=10.5, ur=-5, hp=-9, hy=8, hr=8, tp=8, ty=-16)
    cock_l = dict(cock_r, z=0.02, ly=6, lr=2, uy=13, ur=-6, hy=4, hr=6, ty=-14)
    rake_l = dict(rake_r, z=-0.42, ly=-6, lr=-3, uy=-10.5, ur=5, hy=-8, hr=-8, ty=16)
    gather = dict(y=-0.46, z=0.30, lp=5, up=2, hp=4, tp=-14)
    rear = dict(y=-0.02, z=0.34, lp=25, up=15, hp=20, tp=-20)
    slam = dict(y=-0.48, z=-0.44, lp=-5, up=-9, hp=-18, tp=20)
    keys = [(0, {}), (0.26, cock_r), (0.52, dict(cock_r, z=0.27, uy=-15)), (0.63, rake_r), (0.70, dict(rake_r, uy=11)),
            (0.88, cock_l), (0.98, dict(cock_l, uy=15)), (1.09, rake_l), (1.17, dict(rake_l, uy=-11)),
            (1.36, gather), (1.42, dict(gather, y=-0.44)), (1.60, rear), (1.68, dict(rear, y=0.02, lp=26)), (1.79, slam),
            (1.96, dict(slam, y=-0.44)), (2.45, {})]
    fr = [(0, 0, 0, 0, 0), (0.10, 0, 0, 0, 0), (0.30, 0.66, 0.95, 0, -28), (0.52, 0.70, 1.03, -0.02, -32),
          (0.58, 0.15, 0.85, -0.85, 8), (0.64, -0.38, 0.18, -0.75, 4), (0.69, -0.02, 0, -0.50, 0),
          (1.20, -0.02, 0, -0.50, 0), (1.30, 0, 0.25, -0.2, -8), (1.37, 0, 0, 0, 0), (1.41, 0, 0, 0, 0),
          (1.55, 0.05, 1.75, -0.35, -34), (1.68, 0.05, 1.85, -0.40, -30), (1.74, 0, 1.10, -0.95, 6), (1.79, 0, 0, -0.64, 0),
          (2.10, 0, 0, -0.64, 0), (2.20, 0, 0.26, -0.45, -8), (2.30, 0, 0, 0, 0)]
    fl = [(0, 0, 0, 0, 0), (0.70, 0, 0, 0, 0), (0.88, -0.66, 0.95, 0, -28), (0.98, -0.70, 1.03, -0.02, -32),
          (1.04, -0.15, 0.85, -0.85, 8), (1.10, 0.38, 0.18, -0.75, 4), (1.15, 0.02, 0, -0.50, 0),
          (1.24, 0.02, 0, -0.50, 0), (1.34, 0, 0.25, -0.2, -8), (1.40, 0, 0, 0, 0), (1.42, 0, 0, 0, 0),
          (1.56, -0.05, 1.75, -0.35, -34), (1.68, -0.05, 1.85, -0.40, -30), (1.74, 0, 1.10, -0.95, 6), (1.79, 0, 0, -0.64, 0),
          (2.18, 0, 0, -0.64, 0), (2.28, 0, 0.26, -0.45, -8), (2.38, 0, 0, 0, 0)]
    return move(2.50, keys, {"FR": fr, "FL": fl})


def leap():
    """Cat crouch with a hip wiggle, then a long flight. Leaves at 0.85 s, comes down at 1.40 s."""
    sink = dict(y=-0.51, z=0.28, lp=-3, up=-7, hp=4, tp=-6)
    coil = dict(y=-0.72, z=0.46, lp=3, up=-3, hp=8, tp=-16)
    rise = dict(y=0.10, z=-0.35, lp=19, up=9, hp=14, tp=10)
    glide = dict(y=0.16, z=-0.25, lp=4, up=2, hp=-4, tp=16)
    dive = dict(y=-0.02, z=-0.20, lp=-13, up=-6, hp=-20, tp=24)
    land = dict(y=-0.52, z=-0.40, lp=-4, up=-9, hp=-24, tp=12)
    keys = [(0, {}), (0.30, sink), (0.66, dict(sink, y=-0.66)), (0.80, coil), (0.94, rise), (1.12, glide),
            (1.30, dive), (1.42, land), (1.58, dict(land, y=-0.48)), (1.95, {})]
    front = [(0, 0, 0, 0, 0), (0.79, 0, 0, 0, 0), (0.92, 0, 0.90, -0.40, -40), (1.14, 0.06, 0.95, -0.95, -24),
             (1.32, 0.06, 0.45, -1.05, 4), (1.40, 0.06, 0, -0.75, 0), (1.66, 0.06, 0, -0.75, 0), (1.76, 0, 0.26, -0.5, -8),
             (1.86, 0, 0, 0, 0)]
    hind = [(0, 0, 0, 0, 0), (0.84, 0, 0, 0, 0), (0.94, 0, 0.18, 0.51, -50), (1.12, 0, 0.51, 0.72, -56),
            (1.32, 0, 0.60, 0.05, -20), (1.45, 0, 0, -0.35, 0), (1.72, 0, 0, -0.35, 0), (1.80, 0, 0.18, -0.2, -6),
            (1.89, 0, 0, 0, 0)]

    def wiggle(t):
        e = smooth((t - 0.30) / 0.08) * (1 - smooth((t - 0.70) / 0.08))
        w = math.sin(h.TAU * 4.2 * (t - 0.30))
        return dict(x=0.07 * e * w, ly=6 * e * w, lr=2.5 * e * w, uy=-6 * e * w, ty=14 * e * math.sin(h.TAU * 4.2 * (t - 0.36)))
    return move(2.00, keys, {**pair("FR", "FL", front), **pair("RL", "RR", hind)}, wiggle)


def pin():
    """Both front paws on the prey, one rip to each side. Jaws close at 0.30 and 0.90 s."""
    def fn(t):
        paws = {}
        for leg in LEGS:
            c = rest_contact(leg)
            if leg[0] == "F":
                c[0] *= 0.94
                c[2] -= 0.42
            else:
                c[0] *= 1.12
                c[2] -= 0.10
            paws[leg] = (c, 0)
        beat = 0.5 - 0.5 * math.cos(h.TAU * 2 * t)
        bite, side = beat ** 2.2, s(t, 1, 0.0)
        return solve(dict(y=-0.30 - 0.16 * bite, z=-0.22 - 0.10 * bite, lp=-2 - 3 * bite, lr=3 * side,
                          up=-2 - 8 * bite, uy=6 * s(t, 1, -0.05), ur=-3 * side,
                          hp=-10 - 24 * bite, hy=22 * s(t, 1, -0.08), hr=18 * s(t, 1, -0.11),
                          tp=8 - 6 * bite, ty=-16 * s(t, 1, -0.15)), paws)
    return dict(frames=72, loop=True, fn=fn, duty=1.0, phase={leg: 0 for leg in LEGS}, speed=0)


def howl():
    """Breath in with the nose at the ground, then the whole spine lifts the muzzle. Voice from 0.95 to 2.05 s."""
    breathe = dict(y=-0.42, z=0.12, lp=-5, up=-11, hp=-26, tp=-10)
    fill = dict(y=-0.44, z=0.26, lp=5, up=2, hp=8, tp=-4)
    sing = dict(y=-0.69, z=0.34, lp=10, up=10, hp=60, tp=-22)
    keys = [(0, {}), (0.34, breathe), (0.52, dict(breathe, y=-0.45)), (0.76, fill), (0.98, sing),
            (1.50, dict(sing, y=-0.67, hp=62)), (2.00, dict(sing, hp=57)), (2.50, {})]
    front = [(0, 0, 0, 0, 0), (0.56, 0, 0, 0, 0), (0.64, 0.10, 0.22, -0.16, -8), (0.72, 0.18, 0, -0.30, 0),
             (2.14, 0.18, 0, -0.30, 0), (2.24, 0.10, 0.20, -0.14, -6), (2.34, 0, 0, 0, 0)]

    def tremble(t):
        e = smooth((t - 0.98) / 0.12) * (1 - smooth((t - 1.92) / 0.14))
        return dict(hp=1.3 * e * math.sin(t * 58), up=0.7 * e * math.sin(t * 58 + 1), hy=5 * e * math.sin(t * 4.2 - 4),
                    ty=6 * e * math.sin(t * 7))
    return move(2.50, keys, pair("FR", "FL", front), tremble)


def stagger():
    # Gives ground with the front only and snarls back at the shooter
    hit = dict(y=-0.46, z=0.18, x=-0.08, lp=2, lr=3, up=2, uy=-8, ur=7, hp=14, hy=-20, hr=12, tp=-10, ty=14)
    brace = dict(y=-0.44, z=0.10, lp=-2, up=-7, uy=3, hp=-8, hy=4, hr=-4, tp=6, ty=-8)
    keys = [(0, {}), (0.07, hit), (0.13, dict(hit, z=0.22)), (0.32, brace), (0.44, dict(brace, y=-0.40)), (0.66, {})]
    step = [(0, 0, 0, 0, 0), (0.06, 0, 0, 0, 0), (0.13, -0.18, 0.26, 0.18, -8), (0.20, -0.32, 0, 0.28, 0),
            (0.46, -0.32, 0, 0.28, 0), (0.54, -0.15, 0.18, 0.12, 0), (0.51, 0, 0, 0, 0)]
    return move(0.68, keys, {"FL": step})


def build():
    return {
        "Idle": idle(),
        "Walk": gait(46, WALK_SPEED, 0.64, h.WALK_PHASE, (0.36, 0.30), 26, walk_body, (-0.02, 0.0), 0.10),
        "Run": gait(26, RUN_SPEED, 0.22, h.GALLOP_PHASE, (0.46, 0.52), 30, run_body, (0.06, -0.18), 0.08, follow=0.4),
        "TurnL": h.turn(1, turn_body(1)),
        "TurnR": h.turn(-1, turn_body(-1)),
        "Attack1": claws(),
        "Attack2": leap(),
        "Attack3": howl(),
        "Stagger": stagger(),
        "ProwlL": gait(36, PROWL_SPEED, 0.60, STALK_PHASE, (0.34, 0.32), 24, prowl_body(1), (0.0, 0.0), 0.20, lean=7),
        "ProwlR": gait(36, PROWL_SPEED, 0.60, STALK_PHASE, (0.34, 0.32), 24, prowl_body(-1), (0.0, 0.0), 0.20, lean=-7),
        "Pin": pin(),
    }


h.LUNGE = {"Attack2": (0.85, 1.40, 24.0)}
h.FILM = (("Idle", 1), ("Walk", 4), ("ProwlR", 4), ("Run", 6), ("Attack1", 1), ("Attack2", 1), ("Pin", 2),
          ("Attack3", 1), ("TurnL", 6), ("TurnR", 6), ("Stagger", 1))

if __name__ == "__main__":
    h.main(build(), "alpha_pilot.blend")
