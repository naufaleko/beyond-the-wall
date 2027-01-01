"""Stalker Hound clips with planted feet: every stance foot travels at the speed the AI moves the body.

Check only:  python hound_signature_anims.py
Bake:        blender -b --factory-startup -P hound_signature_anims.py -- [--film] [--sheet]
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "docs", "monster-animations"))
import build_monster_als_anims as base

FPS = 60
base.FPS = FPS
SPECIES = "StalkerHound"
SPEC = base.PROFILES[SPECIES]["spec"]
HIP = SPEC["HipHeight"]
LEGS = base.LEGS
# Ground contact of the paw, measured from the ankle
TOE = (0.0, None, -0.45)
LIMITS = {"UpperLeg": (68, 24), "LowerLeg": (78, 14), "Foot": (60, 18)}
TAU = 2 * math.pi

# Root offsets do not scale with the rig, so a bigger species exports them enlarged
SCALE = 1.0
# Must match MonsterConfig.Species.StalkerHound
WALK_SPEED, PROWL_SPEED, RUN_SPEED, DRAG_SPEED = 4.6, 8.0, 17.5, 4.5
# Radians per second, must match TurnClipRate in MonsterConfig
TURN_RATE = 4.6


# ---- small matrix kit, Roblox axes: +X right, +Y up, -Z forward ----
def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def app(m, v):
    return [sum(m[i][k] * v[k] for k in range(3)) for i in range(3)]


def tr(m):
    return [[m[j][i] for j in range(3)] for i in range(3)]


def rx(a):
    c, s = math.cos(a), math.sin(a)
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


def ry(a):
    c, s = math.cos(a), math.sin(a)
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def rz(a):
    c, s = math.cos(a), math.sin(a)
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


def rot(deg):
    x, y, z = (math.radians(d) for d in deg)
    return mul(mul(rx(x), ry(y)), rz(z))


def euler(m):
    y = math.asin(max(-1.0, min(1.0, m[0][2])))
    return tuple(math.degrees(v) for v in (math.atan2(-m[1][2], m[2][2]), y, math.atan2(-m[0][1], m[0][0])))


def add(a, b):
    return [x + y for x, y in zip(a, b)]


def sub(a, b):
    return [x - y for x, y in zip(a, b)]


def length(v):
    return math.sqrt(sum(x * x for x in v))


# ---- pose = body channels + one contact target per paw ----
BODY0 = dict(y=0.0, z=0.0, x=0.0, lp=0.0, ly=0.0, lr=0.0, up=0.0, uy=0.0, ur=0.0,
             hp=0.0, hy=0.0, hr=0.0, tp=0.0, ty=0.0)


def rest_contact(leg):
    a = SPEC[leg]["Ankle"]
    return [a[0], -HIP, a[2] + TOE[2]]


def solve(body, paws):
    """paws[leg] = (contact xyz in root space, paw pitch in degrees, toe down negative, optional paw yaw)."""
    b = dict(BODY0, **body)
    pose, misses = {}, {}
    lt_r = rot((b["lp"], b["ly"], b["lr"]))
    lt_p = [b["x"], b["y"], b["z"]]
    pose["LowerTorso"] = ((b["lp"], b["ly"], b["lr"]), tuple(lt_p))
    waist = list(SPEC["Waist"])
    ut_r = mul(lt_r, rot((b["up"], b["uy"], b["ur"])))
    waist_w = add(lt_p, app(lt_r, waist))
    pose["UpperTorso"] = ((b["up"], b["uy"], b["ur"]), (0, 0, 0))
    # Head channels are aimed in root space, so the skull stays level while the shoulders work
    pose["Head"] = (euler(mul(tr(ut_r), rot((b["hp"], b["hy"], b["hr"])))), (0, 0, 0))
    pose["Tail"] = ((b["tp"], b["ty"], 0), (0, 0, 0))
    for leg in LEGS:
        j = SPEC[leg]
        contact, pitch = paws[leg][:2]
        yaw = paws[leg][2] if len(paws[leg]) > 2 else 0.0
        if leg[0] == "F":
            par_r, hip_w = ut_r, add(waist_w, app(ut_r, sub(j["Hip"], waist)))
        else:
            par_r, hip_w = lt_r, add(lt_p, app(lt_r, list(j["Hip"])))
        sole = HIP + j["Ankle"][1]
        foot_r = mul(ry(math.radians(yaw)), rot((pitch, 0, 0)))
        ankle = add(contact, app(foot_r, [0, sole, -TOE[2]]))
        d = app(tr(par_r), sub(ankle, hip_w))
        a, c = sub(j["Knee"], j["Hip"]), sub(j["Ankle"], j["Knee"])
        la, lc = math.hypot(a[1], a[2]), math.hypot(c[1], c[2])
        side = a[0] + c[0]
        want = math.sqrt(max(1e-6, length(d) ** 2 - side ** 2))
        most, least = (la + lc) * 0.998, abs(la - lc) + 0.25
        reach = max(least, min(most, want))
        misses[leg] = abs(want - reach)
        inner = math.acos(max(-1, min(1, (la * la + lc * lc - reach * reach) / (2 * la * lc))))
        straight = math.atan2(c[2], c[1]) - math.atan2(a[2], a[1])
        bend = (math.pi - inner) * (1 if leg[0] == "F" else -1)
        knee = bend - straight
        knee = (knee + math.pi) % TAU - math.pi
        airborne = contact[1] > -HIP + 0.03
        if airborne and abs(knee) > math.radians(77):
            knee = math.copysign(math.radians(77), knee)
            folded = add(a, app(rx(knee), c))
            reach = math.hypot(folded[1], folded[2])
        v = add(a, app(rx(knee), c))
        scale = reach / want if want > 1e-6 else 1.0
        d = [x * scale for x in d]
        rad = math.hypot(v[1], v[2])
        dz = max(-rad, min(rad, d[2]))
        # Rx turns the leg forward, Rz then leans it sideways
        ang = math.atan2(v[2], v[1])
        target = math.atan2(dz, -math.sqrt(max(0.0, rad * rad - dz * dz)))
        p = (target - ang + math.pi) % TAU - math.pi
        v2 = app(rx(p), v)
        s = math.atan2(d[1], d[0]) - math.atan2(v2[1], v2[0])
        up_r = mul(rz(s), rx(p))
        pose[f"{leg}_UpperLeg"] = (euler(up_r), (0, 0, 0))
        pose[f"{leg}_LowerLeg"] = ((math.degrees(knee), 0, 0), (0, 0, 0))
        low_w = mul(mul(par_r, up_r), rx(knee))
        fx, fy, fz = euler(mul(tr(low_w), foot_r))
        tilt = math.hypot(fy, fz)
        if tilt > 17.5:
            fy, fz = fy * 17.5 / tilt, fz * 17.5 / tilt
        if airborne:
            # A paw in the air hangs as far as the joint lets it
            fx = max(-58.0, min(58.0, fx))
        pose[f"{leg}_Foot"] = ((fx, fy, fz), (0, 0, 0))
    return pose, misses


def contact_of(pose, leg, offset=(0.0, 0.0, 0.0)):
    """Forward kinematics, used to check the finished numbers and not the targets."""
    lt_r, lt_p = rot(pose["LowerTorso"][0]), list(pose["LowerTorso"][1])
    r, p, prev = lt_r, lt_p, [0, 0, 0]
    chain = []
    if leg[0] == "F":
        chain.append((list(SPEC["Waist"]), "UpperTorso"))
    j = SPEC[leg]
    chain += [(j["Hip"], f"{leg}_UpperLeg"), (j["Knee"], f"{leg}_LowerLeg"), (j["Ankle"], f"{leg}_Foot")]
    for pivot, bone in chain:
        p = add(p, app(r, sub(pivot, prev)))
        r = mul(r, rot(pose[bone][0]))
        prev = pivot
    return add(p, app(r, add([0, -(HIP + j["Ankle"][1]), TOE[2]], offset)))


# ---- gaits ----
def smooth(u):
    u = max(0.0, min(1.0, u))
    return u * u * (3 - 2 * u)


def paw_cycle(p, duty, travel, lift, roll_off, land, follow):
    """Returns distance behind centre, height and paw pitch for one cycle phase."""
    if p < duty:
        u = p / duty
        off = smooth((u - 0.62) / 0.38)
        return travel * (u - 0.5), 0.0, land * (1 - smooth(u / 0.18)) - roll_off * off
    u = (p - duty) / (1 - duty)
    m = travel * (1 - duty) / duty * follow
    h = [2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u, -2 * u**3 + 3 * u**2, u**3 - u**2]
    back = h[0] * travel / 2 + h[1] * m - h[2] * travel / 2 + h[3] * m
    up = lift * math.sin(math.pi * u ** 0.85) ** 1.15
    pitch = -roll_off * (1 - smooth(u / 0.55)) - 14 * math.sin(math.pi * u) + land * smooth((u - 0.6) / 0.4)
    return back, up, pitch


def gait(frames, speed, duty, phase, lift, roll_off, body, centre=(0.0, 0.0), narrow=0.0, land=8, follow=0.55, lean=0.0):
    travel = speed * frames / FPS * duty

    def fn(t):
        paws = {}
        for leg in LEGS:
            back, up, pitch = paw_cycle((t + phase[leg]) % 1.0, duty, travel, lift[leg[0] == "R"],
                                        roll_off, land, follow)
            c = rest_contact(leg)
            c[0] *= 1 - narrow
            if leg[0] == "F":
                c = app(ry(math.radians(lean)), c)
            c[1] += up
            c[2] += back + centre[leg[0] == "R"]
            paws[leg] = (c, pitch)
        return solve(body(t), paws)
    return dict(frames=frames, loop=True, fn=fn, speed=speed, duty=duty, phase=phase)


def s(t, n=1, off=0.0):
    return math.sin(TAU * (n * t + off))


# Phase 0 is touchdown. Lateral walk: RL, FL, RR, FR
WALK_PHASE = {"RL": 0.0, "FL": 0.75, "RR": 0.5, "FR": 0.25}
TROT_PHASE = {"RL": 0.0, "FR": 0.03, "RR": 0.5, "FL": 0.53}
GALLOP_PHASE = {"RL": 0.0, "RR": 0.90, "FR": 0.53, "FL": 0.42}


def walk_body(t):
    # Shoulders roll over the planted front leg, hips answer a quarter cycle earlier
    return dict(y=-0.34 + 0.05 * s(t, 2, 0.05), x=0.07 * s(t, 1, 0.30),
                lp=-2.0 + 1.2 * s(t, 2, 0.30), ly=4.0 * s(t, 1, 0.02), lr=3.5 * s(t, 1, 0.28),
                up=-2.0 - 1.6 * s(t, 2, 0.20), uy=-7.0 * s(t, 1, 0.0), ur=-6.5 * s(t, 1, 0.20),
                hp=-7 + 1.6 * s(t, 2, 0.45), hy=2.5 * s(t, 1, 0.55), hr=1.5 * s(t, 1, 0.1),
                tp=-4 + 2 * s(t, 2, 0.6), ty=9 * s(t, 1, 0.70))


def prowl_body(side):
    def body(t):
        return dict(y=-0.42 + 0.07 * s(t, 2, 0.05), lp=-1, ly=3 * s(t) + side * 3, lr=2.5 * s(t, 1, 0.25) + side * 3,
                    up=-4 - 1.5 * s(t, 2, 0.2), uy=-5 * s(t) + side * 12, ur=-4 * s(t, 1, 0.2),
                    hp=-5 + 1.2 * s(t, 2, 0.4), hy=side * 44, hr=side * 6,
                    tp=-8, ty=-side * 14 + 6 * s(t, 1, 0.7))
    return body


def run_body(t):
    # fold = 1 when the hind paws swing under the belly, -1 at full stretch
    fold = math.cos(TAU * (t - 0.88))
    return dict(y=-0.38 + 0.11 * math.cos(TAU * (t - 0.36)), z=0.10 * fold,
                lp=9.5 * math.cos(TAU * (t - 0.02)) + 4.0 * fold, lr=1.8 * s(t, 1, 0.1), ly=1.5 * s(t),
                up=-15.0 * fold - 4.0, ur=-1.5 * s(t, 1, 0.1),
                hp=-5 + 4.5 * math.cos(TAU * (t - 0.10)),
                tp=6 - 15 * math.cos(TAU * (t - 0.18)), ty=4 * s(t))


def drag_body(t):
    # Two hard head whips for each pair of backward steps
    tug = s(t, 2, 0.1)
    return dict(y=-0.44 + 0.05 * s(t, 2), z=0.14 + 0.12 * tug, lp=2 + 1.5 * tug, lr=3 * s(t, 1, 0.2),
                up=-5 + 3 * tug, uy=6 * s(t, 2, 0.20), ur=4 * s(t, 1, 0.1),
                hp=-18 + 7 * tug, hy=22 * s(t, 2, 0.28), hr=16 * s(t, 2, 0.34), tp=14, ty=14 * s(t, 1, 0.5))


def planted(body, paws):
    return planted_with(solve, body, paws)


def planted_with(solver, body, paws):
    """The ankle stops before the paw is flat in a tight turn, so aim again by what the joints missed."""
    aim = {leg: list(paw[0]) for leg, paw in paws.items()}
    for _ in range(6):
        pose, misses = solver(body, {leg: (aim[leg],) + paws[leg][1:] for leg in LEGS})
        for leg in LEGS:
            off = sub(paws[leg][0], contact_of(pose, leg))
            # Swinging paws may fall short, chasing them would fold the leg
            if paws[leg][0][1] < -HIP + 0.001:
                aim[leg] = add(aim[leg], off)
    return pose, misses


def turn_body(side):
    def body(t):
        return dict(y=-0.36 + 0.04 * s(t, 2), lr=side * 2, ly=side * 3, uy=side * 6, ur=side * 2, up=-3,
                    hp=-5, hy=side * 38, hr=side * 5, ty=-side * 18, tp=-3)
    return body


def turn(side, body, frames=16, rate=TURN_RATE, duty=0.5):
    """Quick small steps on the spot, played faster or slower to match the real turn."""
    arc = rate * frames / FPS * duty

    def fn(t):
        paws = {}
        for leg in LEGS:
            back, up, pitch = paw_cycle((t + TROT_PHASE[leg]) % 1.0, duty, arc, 0.34, 8, 4, 0.3)
            c = rest_contact(leg)
            # The body turns by +arc, so a planted paw turns the other way in root space
            lead = math.radians(side * 7) if leg[0] == "F" else 0.0
            c = app(ry(lead - side * back), c)
            c[1] += up
            # The planted paw keeps its heading on the ground while the body turns over it
            paws[leg] = (c, pitch, math.degrees(-side * back))
        return planted(body(t), paws)
    return dict(frames=frames, loop=True, fn=fn, duty=duty, phase=TROT_PHASE, rate=side * rate)


def idle():
    def bump(t, c, w):
        return math.exp(-0.5 * (((t - c + 0.5) % 1.0 - 0.5) / w) ** 2)

    def fn(t):
        look, sniff = bump(t, 0.72, 0.07), bump(t, 0.28, 0.08)
        breath = s(t, 2)
        paws = {leg: (rest_contact(leg), 0) for leg in LEGS}
        return solve(dict(y=-0.17 + 0.035 * breath, x=0.08 * s(t), lp=-1.5 - 0.6 * breath, lr=1.6 * s(t),
                          up=1.5 * breath - 7 * sniff, uy=7 * look, ur=-1.5 * s(t),
                          hp=-4 - 15 * sniff + 2.5 * sniff * s(t, 18) + 4 * look, hy=34 * look - 5 * sniff,
                          hr=7 * look, tp=-3 + 2 * s(t, 2, 0.3), ty=10 * s(t, 1, 0.4)), paws)
    return dict(frames=192, loop=True, fn=fn, duty=1.0, phase={leg: 0 for leg in LEGS}, speed=0)


# ---- keyed moves ----
def track(keys, t):
    """Cubic through the keys that never overshoots one, so a planted paw stays planted."""
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    n = len(keys)
    d = [(keys[i + 1][1] - keys[i][1]) / (keys[i + 1][0] - keys[i][0]) for i in range(n - 1)]

    def slope(i):
        if i in (0, n - 1) or d[i - 1] * d[i] <= 0:
            return 0.0
        return 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
    for i in range(n - 1):
        if t <= keys[i + 1][0]:
            h = keys[i + 1][0] - keys[i][0]
            u = (t - keys[i][0]) / h
            return ((2 * u**3 - 3 * u**2 + 1) * keys[i][1] + (u**3 - 2 * u**2 + u) * h * slope(i)
                    + (-2 * u**3 + 3 * u**2) * keys[i + 1][1] + (u**3 - u**2) * h * slope(i + 1))


# Seconds each part trails the hips
LAG = dict(u=0.015, h=0.035, t=0.06)
STAND = dict(y=-0.17, lp=-1.5, hp=-4, tp=-3)


def move(seconds, body_keys, paw_keys, shake=None):
    """paw_keys[leg] = [(time, dx, height, dz, pitch)], offsets from the rest contact."""
    chans = {k: [(tm, {**BODY0, **STAND, **b}[k]) for tm, b in body_keys] for k in BODY0}

    def fn(t01):
        t = t01 * seconds
        fade = smooth((seconds - t) / 0.08)
        body = {k: track(ks, t - LAG.get(k[0], 0) * fade) for k, ks in chans.items()}
        if shake:
            for k, v in shake(t).items():
                body[k] += v
        paws = {}
        for leg in LEGS:
            ks = paw_keys.get(leg, [(0, 0, 0, 0, 0)])
            vals = [track([(k[0], k[i]) for k in ks], t) for i in range(1, 5)]
            c = rest_contact(leg)
            paws[leg] = ([c[0] + vals[0], c[1] + max(0.0, vals[1]), c[2] + vals[2]], vals[3])
        return solve(body, paws)
    return dict(frames=round(seconds * FPS), loop=False, fn=fn)


def pair(a, b, keys, mirror=True):
    out = {a: keys, b: [(k[0], -k[1] if mirror else k[1]) + tuple(k[2:]) for k in keys]}
    return out


def swing_limb(pose, leg, share, swing, spread, elbow, wrist):
    """Turns a limb straight from its joints by share (0 to 1), kept inside the joint limits and above the ground."""
    side = -1 if leg[1] == "L" else 1
    for part, goal in (("UpperLeg", (swing, 0, side * spread)), ("LowerLeg", (elbow, 0, 0)), ("Foot", (wrist, 0, 0))):
        turn, at = pose[f"{leg}_{part}"]
        bend, tilt_max = LIMITS[part]
        x, y, z = (a + (b - a) * share for a, b in zip(turn, goal))
        k = min(1.0, (tilt_max - 0.5) / max(1e-6, math.hypot(y, z)))
        pose[f"{leg}_{part}"] = ((max(-bend, min(bend, x)), y * k, z * k), at)
    # Claws drag along the ground instead of cutting through it
    for _ in range(60):
        if -HIP - contact_of(pose, leg)[1] < 0.01:
            break
        for part, turn in (("UpperLeg", 1.0), ("LowerLeg", 0.6)):
            (x, y, z), at = pose[f"{leg}_{part}"]
            pose[f"{leg}_{part}"] = ((min(LIMITS[part][0], x + turn), y, z), at)


def leg_bite():
    """Sinks beside the prey, holds, then snaps low with the jaw turned on its side. Leaves at 0.72 s, jaws shut at 0.86 s."""
    crouch = dict(y=-0.36, z=0.34, lp=-8, ly=-5, up=-4, uy=-9, ur=-4, hp=10, hy=12, hr=-10, tp=-12, ty=10)
    coil = dict(crouch, y=-0.44, z=0.50, lp=-8, up=-5, hp=16, hr=-14, tp=-16)
    snap = dict(y=-0.38, z=-0.62, lp=-5, ly=4, up=-8, uy=9, ur=5, hp=-30, hy=-6, hr=30, tp=14, ty=-8)
    reach = dict(y=-0.12, z=-0.45, lp=4, up=4, hp=10, hr=-6, tp=6)
    rip = dict(snap, y=-0.48, z=-0.48, uy=-9, hy=-30, hr=10, hp=-20, ty=12)
    keys = [(0, {}), (0.24, crouch), (0.56, dict(crouch, y=-0.39, z=0.39)), (0.69, coil), (0.78, reach),
            (0.86, snap), (0.95, dict(snap, z=-0.60)), (1.08, rip), (1.20, dict(rip, z=-0.42)), (1.60, {})]
    front = [(0, 0, 0, 0, 0), (0.70, 0, 0, 0, 0), (0.79, 0, 0.42, -0.75, -14), (0.90, 0, 0, -0.85, 0),
             (1.28, 0, 0, -0.85, 0), (1.38, 0, 0.26, -0.4, -10), (1.48, 0, 0, 0, 0)]
    hind = [(0, 0, 0, 0, 0), (0.72, 0, 0, 0, 0), (0.77, 0, 0.06, 0.45, -40), (0.84, 0, 0.30, 0.20, -25),
            (0.92, 0, 0, -0.15, 0), (1.32, 0, 0, -0.15, 0), (1.40, 0, 0.14, -0.08, -5), (1.47, 0, 0, 0, 0)]
    return move(1.65, keys, {**pair("FL", "FR", front), **pair("RL", "RR", hind)},
                lambda t: dict(ur=0.7 * math.sin(t * 70) * smooth((t - 0.35) / 0.2) * (1 - smooth((t - 0.66) / 0.05))))


def grab():
    """Rocks back, leaves the ground and lands jaws first. Takeoff at 0.80 s, jaws close at 1.02 s."""
    rock = dict(y=-0.42, z=0.34, lp=13, up=3, hp=18, tp=-18)
    coil = dict(rock, y=-0.62, z=0.44, lp=11, up=-2, hp=10, tp=-24)
    fly = dict(y=0.34, z=-0.45, lp=13, up=7, hp=10, tp=16)
    jaws = dict(y=-0.26, z=-0.75, lp=-9, up=-12, hp=-26, hr=8, tp=20)
    land = dict(y=-0.56, z=-0.45, lp=-4, up=-6, hp=-22, hr=-6, tp=6)
    keys = [(0, {}), (0.28, rock), (0.60, dict(rock, y=-0.46)), (0.76, coil), (0.90, fly), (1.02, jaws),
            (1.14, land), (1.30, dict(land, y=-0.48)), (1.75, {})]
    front = [(0, 0, 0, 0, 0), (0.77, 0, 0, 0, 0), (0.86, 0, 0.95, -0.35, -42), (0.95, 0, 0.85, -0.95, -10),
             (1.06, 0, 0, -0.95, 0), (1.42, 0, 0, -0.95, 0), (1.52, 0, 0.26, -0.5, -10), (1.62, 0, 0, 0, 0)]
    hind = [(0, 0, 0, 0, 0), (0.78, 0, 0, 0, 0), (0.85, 0, 0.05, 0.25, -45), (0.95, 0, 0.55, 0.55, -50),
            (1.03, 0, 0.35, -0.1, -15), (1.10, 0, 0, -0.35, 0), (1.52, 0, 0, -0.35, 0), (1.60, 0, 0.18, -0.2, -6),
            (1.68, 0, 0, 0, 0)]
    return move(1.80, keys, {**pair("FL", "FR", front), **pair("RL", "RR", hind)})


def acid_prime():
    """Hips up, tail over the back, a wet dog shake that bursts the sac. Starts running at 0.90 s."""
    bow = dict(y=-0.26, z=0.16, lp=-9, up=-1, hp=-2, tp=-34)
    drop = dict(y=-0.58, z=0.30, lp=2, up=-5, hp=-4, tp=-20)
    go = dict(y=-0.36, z=-0.40, lp=5, up=5, hp=-8, tp=6)
    keys = [(0, {}), (0.22, bow), (0.68, dict(bow, y=-0.34, tp=-38)), (0.84, drop), (0.97, go), (1.10, {})]
    wide = [(0, 0, 0, 0, 0), (0.10, -0.14, 0.14, -0.1, 0), (0.20, -0.28, 0, -0.2, 0), (0.86, -0.28, 0, -0.2, 0),
            (0.97, -0.1, 0.30, -0.5, -10), (1.08, 0, 0, 0, 0)]
    hind = [(0, 0, 0, 0, 0), (0.08, 0, 0, 0, 0), (0.15, -0.1, 0.12, 0, 0), (0.24, -0.22, 0, 0, 0),
            (0.88, -0.22, 0, 0, 0), (0.98, -0.1, 0, 0, -30), (1.08, 0, 0, 0, 0)]

    def shake(t):
        e = smooth((t - 0.24) / 0.1) * (1 - smooth((t - 0.66) / 0.14))
        w = TAU * 6.0
        return dict(lr=9 * e * math.sin(w * (t - 0.05)), ur=-15 * e * math.sin(w * (t - 0.02)),
                    hr=20 * e * math.sin(w * t), hy=7 * e * math.sin(w * t + 1), ty=24 * e * math.sin(w * (t - 0.09)))
    return move(1.10, keys, {**pair("FL", "FR", wide), **pair("RL", "RR", hind)}, shake)


def stagger():
    hit = dict(y=-0.44, z=0.20, x=0.10, lp=2, lr=-4, ly=3, up=2, uy=9, ur=-8, hp=18, hy=24, hr=-16, tp=-14, ty=-20)
    sag = dict(y=-0.52, z=0.26, x=0.18, lp=-2, lr=-3, up=-5, uy=-3, hp=-16, hy=-10, hr=9, tp=8, ty=14)
    keys = [(0, {}), (0.07, hit), (0.13, dict(hit, z=0.22)), (0.30, sag), (0.40, dict(sag, y=-0.48)), (0.62, {})]
    step = [(0, 0, 0, 0, 0), (0.05, 0, 0, 0, 0), (0.12, 0.2, 0.30, 0.2, -8), (0.20, 0.42, 0, 0.35, 0),
            (0.44, 0.42, 0, 0.35, 0), (0.51, 0.2, 0.18, 0.15, 0), (0.58, 0, 0, 0, 0)]
    late = [(0, 0, 0, 0, 0), (0.15, 0, 0, 0, 0), (0.22, 0.15, 0.22, 0.15, -6), (0.29, 0.30, 0, 0.25, 0),
            (0.48, 0.30, 0, 0.25, 0), (0.55, 0.15, 0.14, 0.1, 0), (0.61, 0, 0, 0, 0)]
    return move(0.64, keys, {"FR": step, "RR": late})


def build():
    return {
        "Idle": idle(),
        "Walk": gait(46, WALK_SPEED, 0.64, WALK_PHASE, (0.42, 0.36), 30, walk_body, (-0.02, 0.0), 0.22),
        "Run": gait(28, RUN_SPEED, 0.25, GALLOP_PHASE, (0.42, 0.50), 30, run_body, (0.06, -0.18), 0.12, follow=0.4),
        "TurnL": turn(1, turn_body(1)),
        "TurnR": turn(-1, turn_body(-1)),
        "Attack1": leg_bite(),
        "Attack2": grab(),
        "Attack3": acid_prime(),
        "Stagger": stagger(),
        "ProwlL": gait(32, PROWL_SPEED, 0.50, TROT_PHASE, (0.50, 0.46), 30, prowl_body(1), (0.0, 0.0), 0.15, lean=11),
        "ProwlR": gait(32, PROWL_SPEED, 0.50, TROT_PHASE, (0.50, 0.46), 30, prowl_body(-1), (0.0, 0.0), 0.15, lean=-11),
        "Drag": gait(32, -DRAG_SPEED, 0.60, TROT_PHASE, (0.26, 0.26), 10, drag_body, (-0.05, 0.15), -0.06),
    }


def sample(clip):
    n = clip["frames"]
    return [clip["fn"](i / n) for i in range(n + 1)]


def check(clips):
    """Measured on the solved joints: reach, skate, floor, joint limits, jumps, loop seam."""
    bad = 0
    for name, clip in clips.items():
        frames = [p for p, _ in sample(clip)]
        miss = max(max(m.values()) for _, m in sample(clip))
        n, notes = clip["frames"], []
        floor, skate = 0.0, 0.0
        for leg in LEGS:
            pts = [contact_of(p, leg) for p in frames]
            floor = min(floor, min(p[1] for p in pts) + HIP)
            if clip["loop"] and clip["duty"] < 1:
                for i in range(n):
                    ph = (i / n + clip["phase"][leg]) % 1.0
                    if ph + 1 / n < clip["duty"]:
                        if "rate" in clip:
                            want = app(ry(-clip["rate"] / FPS), pts[i])
                        else:
                            want = add(pts[i], [0, 0, clip["speed"] / FPS])
                        skate = max(skate, length(sub(pts[i + 1], want)) * FPS)
        over, jump = {}, (0, "")
        for bone in frames[0]:
            part = bone.split("_")[-1]
            lim = LIMITS.get(part) or {"Head": (42, 42), "UpperTorso": (28, 22), "Tail": (45, 42)}.get(bone)
            for i, p in enumerate(frames):
                x, y, z = p[bone][0]
                if lim and (abs(x) > lim[0] or math.hypot(y, z) > lim[1]):
                    w = max(abs(x) - lim[0], math.hypot(y, z) - lim[1])
                    over[bone] = max(over.get(bone, (0, 0)), (w, i))
                if i:
                    step = max(abs(a - b) for a, b in zip(p[bone][0], frames[i - 1][bone][0]))
                    jump = max(jump, (step, f"{bone}@{i}"))
        where = max(((m[l], l, i) for i, (_, m) in enumerate(sample(clip)) for l in LEGS))
        seam = max(max(abs((a - b + 180) % 360 - 180) for a, b in zip(frames[0][k][0], frames[-1][k][0])) for k in frames[0])
        if miss > 0.03:
            notes.append(f"REACH {where[1]}@{where[2]}")
        if skate > 0.6:
            notes.append("SKATE")
        if floor < -0.05:
            notes.append("FLOOR")
        if over and max(over.values())[0] > 2:
            notes.append("LIMIT " + ", ".join(f"{k}+{v[0]:.0f}@{v[1]}" for k, v in sorted(over.items(), key=lambda q: -q[1][0])[:4]))
        if jump[0] > 26:
            notes.append("JUMP")
        if clip["loop"] and seam > 0.01:
            notes.append("SEAM")
        bad += bool(notes)
        print(f"{name:8s} {n/FPS:4.2f}s reach {miss:.3f} skate {skate:.2f}/s floor {floor:+.3f} "
              f"step {jump[0]:.0f}deg {jump[1]} {' | '.join(notes) or 'ok'}")
    return bad


# Seconds and speed of the lunge the AI adds while a move plays, so the film matches the game
LUNGE = {"Attack1": (0.72, 0.90, 30.0), "Attack2": (0.80, 1.06, 32.0)}
FILM = (("Walk", 4), ("Run", 6), ("ProwlR", 5), ("Attack1", 1), ("Attack2", 1), ("Drag", 5), ("Attack3", 1),
        ("Run", 3), ("TurnL", 3), ("Stagger", 1), ("Idle", 1))
RBXMX = os.path.join(HERE, "rbxmx", "hound_pilot")
PREVIEW = os.path.join(HERE, "preview", "hound_pilot")


def bake(clips):
    import bpy
    import render_blocking_previews as blocking_view
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    arm = base.build_armature(base.PROFILES[SPECIES])
    meshes = blocking_view.import_and_bind_model(arm, SPECIES)
    os.makedirs(RBXMX, exist_ok=True)
    os.makedirs(PREVIEW, exist_ok=True)
    meta = {}
    for name, clip in clips.items():
        frames = [p for p, _ in sample(clip)]
        bones = {b: [(i, p[b]) for i, p in enumerate(frames)] for b in frames[0]}
        keyed = dict(bones=bones, frames=clip["frames"], loop=clip["loop"])
        if SCALE != 1.0:
            big = {b: [(i, (r, tuple(v * SCALE for v in p))) for i, (r, p) in ks] for b, ks in bones.items()}
            base.key_clip(arm, SPECIES, name, dict(keyed, bones=big))
        else:
            base.key_clip(arm, SPECIES, name, keyed)
        base.export_rbxmx(arm, SPECIES, name, keyed, os.path.join(RBXMX, f"{SPECIES}_{name}.rbxmx"))
        if SCALE != 1.0:
            base.key_clip(arm, SPECIES, name, keyed)
        meta[f"{SPECIES}_{name}"] = dict(frames=clip["frames"], seconds=round(clip["frames"] / FPS, 4),
                                         loop=clip["loop"])
    with open(os.path.join(RBXMX, f"{SPECIES}_clips.json"), "w", encoding="utf-8") as f:
        json.dump(dict(monster=SPECIES, fps=FPS, clips=meta), f, indent=2)
    return arm, meshes


def stage(arm):
    import bpy
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    sh = scene.display.shading
    sh.light, sh.color_type, sh.show_cavity, sh.show_shadows = "STUDIO", "TEXTURE", True, True
    sh.background_type = "VIEWPORT"
    sh.background_color = (0.30, 0.32, 0.35)
    scene.render.resolution_x, scene.render.resolution_y = 640, 360
    stripes = []
    for i in range(-12, 13):
        bpy.ops.mesh.primitive_plane_add(size=1, location=(0, i * 2.0, -HIP - 0.01))
        o = bpy.context.object
        o.scale = (9, 0.10, 1)
        stripes.append((o, i * 2.0))
    cams = {}
    for key, loc, aim, lens in (("side", (15, -0.2, 0.6), (0, -0.2, -0.7), 36),
                                ("front", (9.5, -11.5, 3.4), (0, -0.6, -0.8), 38),
                                ("right", (-9.5, -11.5, 3.4), (0, -0.6, -0.8), 38)):
        bpy.ops.object.camera_add(location=loc)
        cam = bpy.context.object
        cam.rotation_euler = (base.Vector(aim) - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        cams[key] = cam
    return scene, stripes, cams


def pose_at(scene, arm, stripes, name, frame, travelled):
    import bpy
    arm.animation_data.action = bpy.data.actions[f"{SPECIES}_{name}"]
    scene.frame_set(frame + 1)
    for o, y in stripes:
        o.location.y = (y + travelled + 24) % 50 - 24


def sheet(arm, clips, names, cells, out):
    import bpy
    scene, stripes, cams = stage(arm)
    scene.camera = cams["side"]
    for name in names:
        for i in range(cells):
            n = clips[name]["frames"]
            pose_at(scene, arm, stripes, name, round(i * n / (cells if clips[name]["loop"] else cells - 1)), 0)
            scene.render.filepath = os.path.join(out, f"{name}_{i:02d}.png")
            bpy.ops.render.render(write_still=True)


def film(arm, clips, out, view):
    import bpy
    scene, stripes, cams = stage(arm)
    scene.camera = cams[view]
    shot, travelled, index = 0, 0.0, []
    for name, rounds in FILM:
        clip = clips[name]
        index.append((name, shot / 30))
        for f in range(0, clip["frames"] * rounds, 2):
            t = f / FPS
            v = clip.get("speed", 0) or 0
            if name in LUNGE:
                windows = LUNGE[name]
                windows = windows if isinstance(windows[0], tuple) else (windows,)
                v = sum(speed for a, b, speed in windows if a <= t < b)
            travelled += v * 2 / FPS
            # Without the real turn a planted paw looks like it slides
            arm.rotation_mode = "XYZ"
            arm.rotation_euler.z = clip.get("rate", 0) * t
            pose_at(scene, arm, stripes, name, f % clip["frames"], travelled)
            scene.render.filepath = os.path.join(out, f"f{shot:04d}.png")
            bpy.ops.render.render(write_still=True)
            shot += 1
    print("FILM", index, shot)


def main(made, blend_name):
    failed = check(made)
    if base.bpy is None:
        sys.exit(1 if failed else 0)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    rig, _ = bake(made)
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet(rig, made, args[i + 2].split(","), 8, args[i + 1])
    if "--film" in args:
        i = args.index("--film")
        film(rig, made, args[i + 1], args[i + 2])
    base.bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PREVIEW, blend_name), compress=True)


if __name__ == "__main__":
    main(build(), "hound_pilot.blend")
