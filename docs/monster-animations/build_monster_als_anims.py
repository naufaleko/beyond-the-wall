"""
build_monster_als_anims.py
==========================
Blender (3.6 - 5.x) script: bikin armature QUAD_BONES + semua clip animasi untuk
  StalkerHound, NocturnalAlphaHound, RukoLurker, CiliwungCrawler,
  ArmoredBehemoth, CinderGoliath
sesuai brief animasi masing-masing monster.

PAKAI (headless):
  blender -b --python build_monster_als_anims.py -- --monster all --out ./monster_anims --export fbx --save-blend
  blender -b --python build_monster_als_anims.py -- --monster CinderGoliath --out ./out

Opsi:  --monster <nama|all>   --out <folder>   --fps 30   --scale 1.0
       --export none|fbx      --save-blend
Di Blender GUI (Text Editor > Run Script) tanpa argumen: semua monster dibangun
berjajar di scene aktif (tanpa export).

KONVENSI (penting)
- Rig & pose dalam koordinat Roblox: Y-up, depan = -Z, kanan = +X. Di Blender
  dikonversi (x,y,z)->(-x, z, y): monster menghadap -Y, 1 stud = 1 BU (--scale utk ubah).
- Pose block = rotasi XYZ derajat (urutan CFrame.Angles = Rx*Ry*Rz) + translasi lokal
  (studs), dihitung sebagai delta pose joint Roblox, bukan sumbu bone Blender.
- +X = bagian depan naik / kaki ayun maju, +Y = belok kiri, +Z = guling ke kanan naik
  (Z negatif pada kaki kiri = abduksi keluar).
- Nama bone = nama part Roblox: LowerTorso, UpperTorso, Head, Tail,
  {FL,FR,RL,RR}_{UpperLeg,LowerLeg,Foot}.
- Loop clip: key di frame 1..N+1, frame terakhir == frame pertama (buang saat export).
- Tidak ada bone vent/core/armor/crest/sac di QUAD_BONES; efeknya diekspresikan lewat
  Head/UpperTorso/Tail (+ lag pada torso utk kesan armor/kerak tertinggal).
"""
import sys
import os
import math
import json
import argparse
import xml.etree.ElementTree as ET

try:
    import bpy
    from mathutils import Vector, Matrix
except ImportError:  # biar logika pose bisa dites di luar Blender
    bpy = None

SCALE = 1.0
FPS = 30

# ----------------------------------------------------------------------------
# RIG SPEC (dari brief)
# ----------------------------------------------------------------------------
def _mirror(j):
    return {k: (-v[0], v[1], v[2]) for k, v in j.items()}


def _spec(hh, ubc, waist, neck, tail, fl, rl):
    return {
        "HipHeight": hh, "UpperTorsoBlenderCenter": ubc, "Waist": waist,
        "Neck": neck, "TailJoint": tail,
        "FL": fl, "FR": _mirror(fl), "RL": rl, "RR": _mirror(rl),
    }


def _j(hip, knee, ankle):
    return {"Hip": hip, "Knee": knee, "Ankle": ankle}


STALKER = _spec(
    2.60, (0, 0.3429, 1.06), (0, 0.05, 0.25), (0, 0.32, -2.28), (0, 0.08, 2.28),
    _j((-1.18, -0.14, -1.48), (-1.22, -1.26, -1.24), (-1.22, -2.14, -1.56)),
    _j((-1.12, -0.12, 1.52), (-1.16, -1.22, 1.08), (-1.16, -2.08, 1.68)))
ALPHA = STALKER  # BaseSpec = StalkerHound (JointSpecs.luau belum punya entry Alpha)
RUKO = _spec(
    2.60, (0, 0.21, 0.96), (0, 0.04, 0.26), (0, 0.14, -2.14), (0, 0.06, 2.30),
    _j((-1.26, 0.02, -1.44), (-1.38, -1.24, -1.08), (-1.30, -2.22, -1.48)),
    _j((-1.02, -0.10, 1.56), (-1.12, -1.18, 0.96), (-1.12, -2.06, 1.76)))
CILIWUNG = _spec(
    1.90, (0, 0.04, 0.94), (0, -0.02, 0.24), (0, 0.04, -2.10), (0, -0.04, 2.60),
    _j((-1.24, -0.14, -1.34), (-1.90, -0.86, -1.10), (-1.76, -1.58, -1.38)),
    _j((-1.14, -0.16, 1.68), (-1.82, -0.86, 1.32), (-1.70, -1.58, 1.84)))
BEHEMOTH = _spec(
    4.30, (0, 0.5445, 1.9305), (0, 0.099, 0.528), (0, 0.462, -4.2075), (0, 0.132, 4.257),
    _j((-2.838, -0.264, -2.772), (-2.937, -2.112, -2.343), (-2.937, -3.498, -2.739)),
    _j((-2.673, -0.231, 2.772), (-2.772, -2.046, 2.046), (-2.772, -3.399, 2.871)))
CINDER = _spec(
    5.70, (0, 2.45, 1.38), (0, 0.45, 0.45), (0, 3.25, -2.95), (0, -0.35, 3.10),
    _j((-2.62, 2.75, -2.15), (-3.06, -0.95, -1.85), (-2.88, -4.55, -2.55)),
    _j((-1.92, -0.65, 2.15), (-2.12, -2.95, 1.65), (-2.08, -4.85, 2.45)))

LEGS = ("FL", "FR", "RL", "RR")
PARTS = ("UpperLeg", "LowerLeg", "Foot")
ALL_BONES = (["LowerTorso", "UpperTorso", "Head", "Tail"]
             + [f"{l}_{p}" for l in LEGS for p in PARTS])

# ----------------------------------------------------------------------------
# POSE HELPERS   pose = {bone: ((rx,ry,rz),(tx,ty,tz))}
# ----------------------------------------------------------------------------
def R(x=0.0, y=0.0, z=0.0, tx=0.0, ty=0.0, tz=0.0):
    return ((x, y, z), (tx, ty, tz))


ZERO = R()


def padd(*poses):
    out = {}
    for p in poses:
        for b, (r, t) in p.items():
            if b in out:
                r0, t0 = out[b]
                out[b] = (tuple(a + c for a, c in zip(r0, r)), tuple(a + c for a, c in zip(t0, t)))
            else:
                out[b] = (tuple(r), tuple(t))
    return out


def pscale(p, k):
    return {b: (tuple(a * k for a in r), tuple(a * k for a in t)) for b, (r, t) in p.items()}


def pblend(base, target, weight):
    weight = max(0.0, min(1.0, weight))
    out = {}
    for bone in set(base) | set(target):
        r0, t0 = base.get(bone, ZERO)
        r1, t1 = target.get(bone, (r0, t0))
        out[bone] = (
            tuple(a + (b - a) * weight for a, b in zip(r0, r1)),
            tuple(a + (b - a) * weight for a, b in zip(t0, t1)))
    return out


def _smooth01(value):
    value = max(0.0, min(1.0, value))
    return value * value * (3.0 - 2.0 * value)


def only(p, names):
    return {b: v for b, v in p.items() if b in names}


# ----------------------------------------------------------------------------
# POSE BLOCK DARI BRIEF
# ----------------------------------------------------------------------------
BLOCK_CONTACT_FL_RR = {  # StalkerHound - kontak diagonal FL/RR
    "LowerTorso": R(2, 0, -2, 0, 0, 0.02), "Head": R(-3),
    "FL_UpperLeg": R(24, 0, -4), "FL_LowerLeg": R(-12),
    "RR_UpperLeg": R(-20, 0, 3), "RR_LowerLeg": R(16)}
BLOCK_STALK = {  # NocturnalAlphaHound
    "LowerTorso": R(7, 2, 0, 0, 0, -0.08), "UpperTorso": R(5, -2), "Head": R(-6, 0, 7),
    "FL_UpperLeg": R(18, 0, -6), "RL_UpperLeg": R(-18, 0, 4), "Tail": R(8, 4)}
BLOCK_LISTEN = {  # RukoLurker
    "LowerTorso": R(8, 0, 0, 0, 0, -0.34), "UpperTorso": R(6), "Head": R(-4, 8, 12),
    "FL_UpperLeg": R(16, 0, -14), "FR_UpperLeg": R(14, 0, 14), "Tail": R(-4)}
BLOCK_SLIDE_PRELOAD = {  # CiliwungCrawler
    "LowerTorso": R(4, 0, 0, 0, 0, -0.42), "UpperTorso": R(-2), "Head": R(-7),
    "FL_UpperLeg": R(22, 0, -20), "FR_UpperLeg": R(22, 0, 20),
    "RL_UpperLeg": R(-18, 0, -16), "RR_UpperLeg": R(-18, 0, 16), "Tail": R(-12)}
BLOCK_SLAM_PRELOAD = {  # ArmoredBehemoth
    "LowerTorso": R(-5, 0, 0, 0, 0, 0.04), "UpperTorso": R(-10), "Head": R(-4),
    "FL_UpperLeg": R(-10, 0, -4), "FR_UpperLeg": R(-10, 0, 4),
    "RL_UpperLeg": R(8, 0, -2), "RR_UpperLeg": R(8, 0, 2)}
BLOCK_CHARGE_PRELOAD = {  # CinderGoliath
    "LowerTorso": R(-4, 0, 0, 0, 0, 0.06), "UpperTorso": R(-12), "Head": R(-6),
    "FL_UpperLeg": R(-8, 0, -6), "FR_UpperLeg": R(-8, 0, 6),
    "RL_UpperLeg": R(16, 0, -3), "RR_UpperLeg": R(16, 0, 3), "Tail": R(8)}

# ----------------------------------------------------------------------------
# GAIT
# ----------------------------------------------------------------------------
LATERAL = {"RL": 0.0, "FL": 0.25, "RR": 0.5, "FR": 0.75}    # empat-beat lateral
ROTARY = {"RL": 0.0, "RR": 0.08, "FR": 0.50, "FL": 0.58}    # rotary gallop
DIAGONAL = {"FL": 0.0, "RR": 0.0, "FR": 0.5, "RL": 0.5}     # merayap diagonal
PAIRED = {"FL": 0.0, "FR": 0.04, "RL": 0.18, "RR": 0.22}    # mud-slide dorong


def G(**kw):
    base = dict(pattern=LATERAL, duty=0.6, stride_f=22, stride_r=18, center_f=0.0, center_r=0.0,
                flex_f=14, flex_r=16, spread=3.0, circ=0.0, bob=0.03, pitch=1.5, pitch_freq=2,
                pitch_phase=0.0, roll=2.0, roll_phase=0.0, yaw=0.0, hip_off=0.0, shoulder_off=0.0,
                head_off=0.0, head_nod=2.0, head_counter=1.0, tail_sway=8.0, tail_pitch=0.0,
                bob_freq=2.0, bob_phase=0.0, body_drop=0.0)
    base.update(kw)
    return base


def gait_pose(t, g, S, leg_scale=None, leg_off=None):
    leg_scale = leg_scale or {}
    leg_off = leg_off or {}
    w = 2 * math.pi
    pose = {}
    for leg in LEGS:
        front = leg[0] == "F"
        side = -1 if leg[1] == "L" else 1
        sc = leg_scale.get(leg, 1.0)
        stride = (g["stride_f"] if front else g["stride_r"]) * sc
        center = (g["center_f"] if front else g["center_r"]) + leg_off.get(leg, 0.0)
        flex = (g["flex_f"] if front else g["flex_r"]) * sc
        p = (t + g["pattern"][leg]) % 1.0
        duty = g["duty"]
        if p < duty:                                   # stance: kontak depan -> dorong belakang
            u = p / duty
            pitch = center + stride * (1 - 2 * u)
            k = flex * 0.12 * math.sin(math.pi * u)
            lift = 0.0
        else:                                          # swing
            u = (p - duty) / (1 - duty)
            e = 0.5 - 0.5 * math.cos(math.pi * u)
            pitch = center - stride + 2 * stride * e
            lift = math.sin(math.pi * u)
            k = flex * lift
        lower = -k if front else k                     # lutut depan tekuk ke belakang, hock belakang ke depan
        pose[f"{leg}_UpperLeg"] = R(pitch, 0, side * (g["spread"] + g["circ"] * lift))
        pose[f"{leg}_LowerLeg"] = R(lower)
        pose[f"{leg}_Foot"] = R(-(pitch + lower) * 0.6)
    roll = g["roll"] * math.sin(w * t + g["roll_phase"])
    pit = g["pitch"] * math.sin(w * g["pitch_freq"] * t + g["pitch_phase"])
    yaw = g["yaw"] * math.sin(w * t)
    bob = g["bob"] * S * math.cos(w * g["bob_freq"] * t + g["bob_phase"])
    pose["LowerTorso"] = R(pit + g["hip_off"], yaw, roll, 0, bob - g["body_drop"] * S, 0)
    pose["UpperTorso"] = R(-0.5 * pit + g["shoulder_off"], -1.4 * yaw, -0.6 * roll, 0, 0.5 * bob, 0)
    pose["Head"] = R(-0.4 * pit + g["head_off"] + g["head_nod"] * math.sin(w * 2 * t + 0.6),
                     0.4 * yaw * g["head_counter"], 0.3 * roll)
    pose["Tail"] = R(g["tail_pitch"] * math.sin(w * 2 * t), g["tail_sway"] * math.sin(w * t - 0.9), 0)
    return pose


def idle_pose(t, I, S):
    w = 2 * math.pi
    b = math.sin(w * I["breath_cycles"] * t)
    pose = padd(I.get("base", {}), {
        "UpperTorso": R(I["breath"] * b, 0, 0, 0, 0.04 * S * b, 0),
        "LowerTorso": R(-0.4 * I["breath"] * b, 0, 0, 0, 0.02 * S * b, 0),
        "Head": R(-0.6 * I["breath"] * b + I["head_pitch"] * math.sin(w * t + 1.1),
                  I["head_yaw"] * math.sin(w * t), 0),
        "Tail": R(0, I["tail"] * math.sin(w * t - 0.7), 0)})
    for pu in I.get("pulses", []):
        d = abs(((t - pu["c"] + 0.5) % 1.0) - 0.5)
        gk = math.exp(-0.5 * (d / pu["w"]) ** 2)
        if "osc" in pu:
            gk *= math.sin(w * pu["osc"] * t)
        pose = padd(pose, pscale(pu["pose"], gk))
    return pose


def warp_tables(N, env_fn, cycles):
    """Phase gait tak seragam (jalan - berhenti dengar - burst) tapi tetap loop mulus."""
    M = N * 6
    raw = [env_fn(k / M) for k in range(M)]
    win = max(3, M // 10)
    sm = [sum(raw[(k + j) % M] for j in range(-win, win + 1)) / (2 * win + 1) for k in range(M)]
    cum = [0.0]
    for k in range(M):
        cum.append(cum[-1] + sm[k])
    tot = cum[-1]
    mx = max(sm)
    return (lambda i: cycles * cum[i * 6] / tot), (lambda i: sm[(i * 6) % M] / mx)


def ruko_env(t):
    for a, b, v in ((0.0, 0.30, 1.0), (0.30, 0.62, 0.0), (0.62, 0.82, 1.7), (0.82, 1.0, 0.0)):
        if a <= t < b:
            return v
    return 0.0


# ----------------------------------------------------------------------------
# TIMELINE (clip non-loop)
# ----------------------------------------------------------------------------
class TL:
    def __init__(self, P):
        self.P = P
        self.f = 0
        self.keys = [(0, {})]

    def add(self, dur, pose, raw=False):
        n = max(1, int(dur)) if raw else max(1, round(dur * self.P["tempo"]))
        self.f += n
        self.keys.append((self.f, pose))
        return self


def mklag(lower=0, upper=0, head=0, tail=0, front=0, hind=0, **per_bone):
    m = {"LowerTorso": lower, "UpperTorso": upper, "Head": head, "Tail": tail}
    for l in LEGS:
        for part in PARTS:
            m[f"{l}_{part}"] = front if l[0] == "F" else hind
    m.update(per_bone)
    return m


def keyed_clip(tl, lag=None):
    lag = lag or {}
    poses = tl.keys
    bones = set()
    for _, p in poses:
        bones |= set(p)
    end = poses[-1][0] + max([lag.get(b, 0) for b in bones] or [0])
    out = {}
    for b in bones:
        L = lag.get(b, 0)
        ks = [(0, poses[0][1].get(b, ZERO))]
        for f, p in poses[1:]:
            ks.append((f + L, p.get(b, ZERO)))
        if ks[-1][0] < end:
            ks.append((end, ks[-1][1]))
        out[b] = ks
    return {"bones": out, "frames": end, "loop": False}


def loop_clip(N, fn):
    bones = {}
    for i in range(N + 1):
        for b, v in fn(i % N, N).items():
            bones.setdefault(b, []).append((i, v))
    return {"bones": bones, "frames": N, "loop": True}


# ----------------------------------------------------------------------------
# SERANGAN & REAKSI
# ----------------------------------------------------------------------------
def a_bite(P):
    S, w = P["sz"], P["w"]
    ant = {"Head": R(20), "UpperTorso": R(7), "LowerTorso": R(-3, 0, 0, 0, -0.12 * S, 0.3 * S),
           "FL_UpperLeg": R(-8, 0, -3), "FR_UpperLeg": R(-8, 0, 3),
           "RL_UpperLeg": R(10), "RR_UpperLeg": R(10), "Tail": R(8)}
    hit = {"Head": R(-26), "UpperTorso": R(-12), "LowerTorso": R(4, 0, 0, 0, -0.06 * S, -0.75 * S * w),
           "FL_UpperLeg": R(32, 0, -4), "FR_UpperLeg": R(32, 0, 4),
           "FL_LowerLeg": R(-16), "FR_LowerLeg": R(-16),
           "RL_UpperLeg": R(-14), "RR_UpperLeg": R(-14), "Tail": R(-6)}
    return (TL(P).add(8, ant).add(4, hit).add(3, pscale(hit, 0.85))
            .add(9, pscale(hit, 0.3)).add(10, {}))


def a_swipe(P):
    S, w, a = P["sz"], P["w"], P["swipe"]
    ant = {"UpperTorso": R(4, 14, -4), "Head": R(2, 8), "FR_UpperLeg": R(55 * a, 0, 22),
           "FR_LowerLeg": R(-30), "FL_UpperLeg": R(-6, 0, -4),
           "LowerTorso": R(-2, -6, 0, 0, -0.08 * S, 0.2 * S), "Tail": R(0, -14)}
    hit = {"UpperTorso": R(-6, -20, 3), "Head": R(-6, -14), "FR_UpperLeg": R(38 * a, 0, -34),
           "FR_LowerLeg": R(-8), "FL_UpperLeg": R(12, 0, -4),
           "LowerTorso": R(2, 8, 0, 0, -0.1 * S, -0.4 * S * w), "Tail": R(0, 16)}
    return (TL(P).add(12, ant).add(5, hit).add(4, pscale(hit, 0.9))
            .add(14, pscale(hit, 0.25)).add(14, {}))


def a_pounce(P):
    S, w, air = P["sz"], P["w"], P["air"]
    ant = {"LowerTorso": R(-6, 0, 0, 0, -0.38 * S, 0.1 * S), "UpperTorso": R(-8), "Head": R(8),
           "FL_UpperLeg": R(14, 0, -6), "FR_UpperLeg": R(14, 0, 6),
           "FL_LowerLeg": R(-30), "FR_LowerLeg": R(-30),
           "RL_UpperLeg": R(30 * w ** 0.3), "RR_UpperLeg": R(30 * w ** 0.3),
           "RL_LowerLeg": R(38), "RR_LowerLeg": R(38), "Tail": R(10)}
    launch = {"LowerTorso": R(10, 0, 0, 0, 0.05 * S, -0.7 * S), "UpperTorso": R(6), "Head": R(-8),
              "FL_UpperLeg": R(52), "FR_UpperLeg": R(52), "FL_LowerLeg": R(-10), "FR_LowerLeg": R(-10),
              "RL_UpperLeg": R(-40), "RR_UpperLeg": R(-40), "RL_LowerLeg": R(-6), "RR_LowerLeg": R(-6),
              "Tail": R(-8)}
    flight = padd(launch, {"LowerTorso": R(-4, 0, 0, 0, 0.45 * S * air, -1.2 * S)})
    impact = {"LowerTorso": R(-8, 0, 0, 0, -0.3 * S, -2.0 * S * w ** 0.3), "UpperTorso": R(-12),
              "Head": R(-12), "FL_UpperLeg": R(26), "FR_UpperLeg": R(26),
              "FL_LowerLeg": R(-34), "FR_LowerLeg": R(-34),
              "RL_UpperLeg": R(-10), "RR_UpperLeg": R(-10), "Tail": R(12)}
    return (TL(P).add(9, ant).add(5, launch).add(4 + 2 * air, flight).add(4, impact)
            .add(7, pscale(impact, 0.45)).add(10, {}))


def a_charge_lunge(P):
    S, w = P["sz"], P["w"]
    ant = {"LowerTorso": R(-4, 0, 0, 0, -0.3 * S, 0.3 * S), "UpperTorso": R(-8), "Head": R(4),
           "FL_UpperLeg": R(-10, 0, -4), "FR_UpperLeg": R(-10, 0, 4),
           "RL_UpperLeg": R(22), "RR_UpperLeg": R(22), "RL_LowerLeg": R(28), "RR_LowerLeg": R(28)}
    drive = {"LowerTorso": R(4, 0, 0, 0, -0.25 * S, -1.3 * S), "UpperTorso": R(-4), "Head": R(-8),
             "FL_UpperLeg": R(46), "FR_UpperLeg": R(46), "FL_LowerLeg": R(-12), "FR_LowerLeg": R(-12),
             "RL_UpperLeg": R(-38), "RR_UpperLeg": R(-38), "Tail": R(-6)}
    hit = padd(drive, {"Head": R(-14), "UpperTorso": R(-8), "LowerTorso": R(0, 0, 0, 0, 0, -0.5 * S)})
    skid = {"LowerTorso": R(-4, 0, 0, 0, -0.1 * S, -1.7 * S), "UpperTorso": R(-10),
            "FL_UpperLeg": R(32), "FR_UpperLeg": R(32), "FL_LowerLeg": R(-24), "FR_LowerLeg": R(-24),
            "RL_UpperLeg": R(-14), "RR_UpperLeg": R(-14), "Tail": R(10)}
    return (TL(P).add(8, ant).add(6, drive).add(4, hit).add(6 + 3 * w, skid)
            .add(8 + 4 * w, pscale(skid, 0.3)).add(10, {}))


def a_slam(P):
    S, w = P["sz"], P["w"]
    pre = pscale(BLOCK_SLAM_PRELOAD if P["name"] == "ArmoredBehemoth" else BLOCK_CHARGE_PRELOAD, 1.0)
    raise_ = {"UpperTorso": R(26), "LowerTorso": R(6, 0, 0, 0, -0.08 * S, 0.15 * S), "Head": R(14),
              "FL_UpperLeg": R(85, 0, -28), "FR_UpperLeg": R(85, 0, 28),
              "FL_LowerLeg": R(-35), "FR_LowerLeg": R(-35),
              "RL_UpperLeg": R(-10, 0, -3), "RR_UpperLeg": R(-10, 0, 3), "Tail": R(-10)}
    slam = {"UpperTorso": R(-22), "LowerTorso": R(-4, 0, 0, 0, -0.4 * S, -0.3 * S), "Head": R(-14),
            "FL_UpperLeg": R(20, 0, -10), "FR_UpperLeg": R(20, 0, 10),
            "FL_LowerLeg": R(-10), "FR_LowerLeg": R(-10),
            "RL_UpperLeg": R(6, 0, -3), "RR_UpperLeg": R(6, 0, 3), "Tail": R(16)}
    tl = TL(P).add(14, pre).add(16, raise_).add(4, pscale(raise_, 1.03)).add(4, slam)
    tl.add(3, pscale(slam, 0.7)).add(3, pscale(slam, 1.05)).add(8, pscale(slam, 0.6))
    return tl.add(24, {})


def a_charge_heavy(P):
    S = P["sz"]
    tl = TL(P).add(16, pscale(BLOCK_CHARGE_PRELOAD, P.get("charge_pre", 0.8)))
    n = 24
    for i in range(1, n + 1):
        u = i / n
        pose = padd(pscale(gait_pose(u * 2.0, P["run"], S), min(1.0, u * 3)),
                    {"UpperTorso": R(-8), "Head": R(-6), "LowerTorso": R(0, 0, 0, 0, 0, -(0.5 + 2.4 * u) * S)})
        tl.add(1, pose, raw=True)
    hit = {"UpperTorso": R(-14), "Head": R(-12), "LowerTorso": R(-4, 0, 0, 0, -0.2 * S, -3.2 * S),
           "FL_UpperLeg": R(40), "FR_UpperLeg": R(40), "FL_LowerLeg": R(-20), "FR_LowerLeg": R(-20),
           "RL_UpperLeg": R(-20), "RR_UpperLeg": R(-20)}
    tl.add(4, hit).add(8, pscale(hit, 0.8)).add(20, pscale(hit, 0.3)).add(14, {})
    return tl


def a_lash(P, d=1):
    S, w = P["sz"], P["w"]
    ant = {"LowerTorso": R(-2, d * 28, 0, 0, -0.1 * S * w, 0), "UpperTorso": R(-3, -d * 12),
           "Head": R(0, d * 20), "Tail": R(6, -d * 55, 0),
           "FL_UpperLeg": R(8, 0, -8), "FR_UpperLeg": R(8, 0, 8),
           "RL_UpperLeg": R(-6, 0, -8), "RR_UpperLeg": R(-6, 0, 8)}
    hit = {"LowerTorso": R(0, -d * 32, 0, 0, -0.1 * S * w, 0), "UpperTorso": R(0, d * 10),
           "Head": R(0, -d * 12), "Tail": R(-4 * w, d * 85, 0)}
    over = padd(hit, {"Tail": R(0, d * 12, 0)})
    return (TL(P).add(12, ant).add(4, hit).add(3, over).add(8, pscale(hit, 0.4)).add(14, {}))


def a_spit(P):
    S = P["sz"]
    ant = {"Head": R(16), "UpperTorso": R(8, 0, 0, 0, 0.12 * S, 0.12 * S),
           "LowerTorso": R(-2, 0, 0, 0, -0.1 * S, 0.1 * S), "Tail": R(6),
           "FL_UpperLeg": R(-6, 0, -8), "FR_UpperLeg": R(-6, 0, 8)}
    hold = padd(ant, {"UpperTorso": R(3, 0, 0, 0, 0.08 * S, 0.06 * S), "Head": R(4)})
    rel = {"Head": R(-22), "UpperTorso": R(-10, 0, 0, 0, -0.05 * S, -0.1 * S),
           "LowerTorso": R(2, 0, 0, 0, -0.1 * S, 0.5 * S), "Tail": R(-8),
           "FL_UpperLeg": R(20, 0, -6), "FR_UpperLeg": R(20, 0, 6)}
    return (TL(P).add(10, ant).add(8, hold).add(4, rel).add(6, pscale(rel, 0.6))
            .add(16, pscale(rel, 0.2)).add(10, {}))


def a_shriek(P):
    S = P["sz"]
    sh = P["shriek"]
    low = {"LowerTorso": R(0, 0, 0, 0, -sh["low"] * S, 0)}
    ant = padd(low, {"UpperTorso": R(sh["chest"], 0, 0, 0, 0.1 * S, 0.12 * S), "Head": R(sh["head"]),
                     "FL_UpperLeg": R(6, 0, -10), "FR_UpperLeg": R(6, 0, 10),
                     "RL_UpperLeg": R(-4), "RR_UpperLeg": R(-4), "Tail": R(10)})
    rel = padd(ant, {"Head": R(-sh["head"] * 0.55), "UpperTorso": R(-sh["chest"] * 0.6, 0, 0, 0, -0.04 * S, -0.1 * S)})
    tl = TL(P).add(14, ant).add(3, rel)
    for i in range(10):
        s = 1 if i % 2 == 0 else -1
        tl.add(2, padd(rel, {"Head": R(1.5 * s, 2 * s), "UpperTorso": R(0.8 * s)}))
    return tl.add(10, pscale(rel, 0.3)).add(10, {})


def a_stagger(P):
    S, a = P["sz"], P["stag_amp"]
    hit = {"UpperTorso": R(16 * a, 0, 3 * a), "Head": R(18 * a, 6 * a),
           "LowerTorso": R(5 * a, 0, -2 * a, 0, -0.05 * S, 0.55 * S * a),
           "FL_UpperLeg": R(-14 * a), "FR_UpperLeg": R(-10 * a), "RL_UpperLeg": R(10 * a), "Tail": R(10 * a)}
    step = {"UpperTorso": R(6 * a), "Head": R(6 * a), "LowerTorso": R(2 * a, 0, 0, 0, 0, 0.25 * S * a),
            "RL_UpperLeg": R(26 * a), "RL_LowerLeg": R(22 * a), "FR_UpperLeg": R(-6 * a)}
    return (TL(P).add(3, hit).add(5, pscale(hit, 0.8)).add(9, step)
            .add(9, pscale(step, 0.35)).add(10, {}))


# ----------------------------------------------------------------------------
# FALL / RECOVER / DEATH
# ----------------------------------------------------------------------------
def grounded(P, mode, side=1):
    S = P["sz"]
    HH = P["spec"]["HipHeight"]
    d = P["lie_drop"]
    p = {}
    if mode == "side":      # side=+1: jatuh ke sisi kiri
        p["LowerTorso"] = R(0, 0, side * 72, 0, -HH * d, 0)
        p["UpperTorso"] = R(-4, side * 6, side * 8)
        p["Head"] = R(-8, side * 14, side * 4)
        p["Tail"] = R(6, side * 22)
        for l in LEGS:
            front = l[0] == "F"
            p[f"{l}_UpperLeg"] = R(18 if front else -12, 0, -side * 20)
            p[f"{l}_LowerLeg"] = R(-40 if front else 40)
    else:                   # prone / sprawl: perut turun, kaki melebar
        spread = 28 if mode == "prone" else 52
        p["LowerTorso"] = R(0, 0, 0, 0, -HH * d, 0)
        p["UpperTorso"] = R(-6)
        p["Head"] = R(-16, side * 10)
        p["Tail"] = R(4, side * 15)
        for l in LEGS:
            front = l[0] == "F"
            sd = -1 if l[1] == "L" else 1
            p[f"{l}_UpperLeg"] = R(38 if front else -34, 0, sd * spread)
            p[f"{l}_LowerLeg"] = R(-50 if front else 55)
    return p


def c_fall(P):
    F = P["fall"]
    g = grounded(P, F["mode"], F["side"])
    wu = padd(pscale(g, 0.18), F["wu"])
    tl = (TL(P).add(6, wu).add(F["dur"], pscale(g, 1.07)).add(5, g).add(6, g))
    return keyed_clip(tl, F["lag"])


def c_recover(P):
    F = P["fall"]
    g = grounded(P, F["mode"], F["side"])
    push = pscale(F["push_pose"], F["push"])
    mid1 = padd(pscale(g, 0.65), push)
    mid2 = padd(pscale(g, 0.25), pscale(push, 0.5))
    tl = (TL(P)
          .add(0.001, g, raw=True).add(10, mid1).add(12, mid2).add(12, pscale(mid2, -0.08)).add(10, {}))
    tl.keys.pop(1)  # buang key dummy supaya frame 0 == grounded
    tl.keys[0] = (0, g)
    return keyed_clip(tl, F["rec_lag"])


def c_death(P):
    F = P["fall"]
    D = P["death"]
    g = padd(grounded(P, D["mode"], F["side"]), D["extra"])
    tl = (TL(P).add(4, {"Head": R(14), "UpperTorso": R(8)}).add(14, pscale(g, 0.55))
          .add(14, pscale(g, 1.05)).add(10, g).add(8, g))
    return keyed_clip(tl, D["lag"])


# ----------------------------------------------------------------------------
# PROFIL MONSTER
# ----------------------------------------------------------------------------
STALK_BODY = pscale(only(BLOCK_STALK, ("LowerTorso", "UpperTorso", "Head", "Tail")), 0.6)

PROFILES = {
    "StalkerHound": dict(
        spec=STALKER, w=1.0, tempo=1.0, air=1.0, swipe=0.8, stag_amp=1.0,
        idle=dict(frames=96, breath=1.2, breath_cycles=2, head_yaw=5, head_pitch=2, tail=8,
                  pulses=[dict(c=0.30, w=0.03, osc=8, pose={"Head": R(-5)}),
                          dict(c=0.70, w=0.05, pose={"Head": R(0, 22), "UpperTorso": R(0, 6)})]),
        walk=G(pattern=LATERAL, duty=0.62, stride_f=24, stride_r=20, flex_f=12, flex_r=16, bob=0.12,
               roll=2, yaw=3, head_off=-6, tail_sway=10), walk_frames=32,
        run=G(pattern=ROTARY, duty=0.35, stride_f=40, stride_r=36, flex_f=30, flex_r=34, bob=0.28,
              bob_freq=1, bob_phase=math.pi,
              pitch=9, pitch_freq=1, roll=1, head_off=-4, tail_sway=5, tail_pitch=6), run_frames=20,
        turn=(22, 12, 6, 10), attacks=("bite", "pounce", "charge_lunge"),
        limp=dict(leg="RL", drop=7, frames=44, hurt=0.3, ok=1.15),
        lie_drop=0.55, fall=dict(mode="side", side=1, dur=8, wu={"Head": R(10), "UpperTorso": R(0, 0, -6)},
                                 lag=mklag(), push=1.0, push_pose={"Head": R(14), "UpperTorso": R(10), "FL_UpperLeg": R(24), "FR_UpperLeg": R(24)},
                                 rec_lag=mklag(hind=4, RL_UpperLeg=8, RL_LowerLeg=8, RL_Foot=8)),
        death=dict(mode="side", extra={}, lag=mklag(head=2, tail=4))),

    "NocturnalAlphaHound": dict(
        spec=ALPHA, w=1.35, tempo=1.15, air=0.45, swipe=0.9, stag_amp=0.7,
        idle=dict(frames=120, breath=1.4, breath_cycles=1, head_yaw=2, head_pitch=1, tail=5,
                  base=pscale(STALK_BODY, 0.5),
                  pulses=[dict(c=0.55, w=0.06, pose={"Head": R(0, -35), "UpperTorso": R(0, -8)})]),
        walk=G(pattern=LATERAL, duty=0.66, stride_f=20, stride_r=18, flex_f=12, flex_r=14, bob=0.14,
               roll=3.5, yaw=2, head_off=-4, tail_sway=7), walk_frames=40, walk_bias=STALK_BODY,
        run=G(pattern=ROTARY, duty=0.42, stride_f=36, stride_r=34, flex_f=26, flex_r=30, bob=0.30,
              bob_freq=1, bob_phase=math.pi,
              pitch=7, pitch_freq=1, roll=3, head_off=-6, tail_sway=4, tail_pitch=5), run_frames=24,
        turn=(26, 14, 7, 10), attacks=("bite", "pounce", "charge_lunge"),
        shriek=dict(head=30, chest=12, low=0.05),
        limp=dict(leg="RL", drop=6, frames=50, hurt=0.35, ok=1.1),
        lie_drop=0.55, fall=dict(mode="side", side=1, dur=11, wu={"Head": R(6, 0, 0), "UpperTorso": R(0, 0, -4)},
                                 lag=mklag(head=-0, tail=3, lower=2), push=1.0,
                                 push_pose={"Head": R(10), "UpperTorso": R(8), "FL_UpperLeg": R(22), "FR_UpperLeg": R(22)},
                                 rec_lag=mklag(head=0, upper=3, front=5, hind=8, lower=6, tail=8)),
        death=dict(mode="side", lag=mklag(head=3, tail=5),
                   extra={"FL_UpperLeg": R(24, 0, -6), "FL_LowerLeg": R(-10), "Head": R(16), "UpperTorso": R(8)})),

    "RukoLurker": dict(
        spec=RUKO, w=1.0, tempo=1.0, air=0.8, swipe=1.2, stag_amp=1.0,
        idle=dict(frames=120, breath=1.0, breath_cycles=1, head_yaw=2, head_pitch=1, tail=4,
                  base=pscale(BLOCK_LISTEN, 0.8),
                  pulses=[dict(c=0.35, w=0.04, pose={"Head": R(-3, 25, 10), "UpperTorso": R(0, 6)}),
                          dict(c=0.78, w=0.015, pose={"Head": R(0, -14, -6), "FL_UpperLeg": R(6)})]),
        walk=G(pattern=LATERAL, duty=0.70, stride_f=14, stride_r=12, flex_f=20, flex_r=20, spread=12,
               circ=4, bob=0.13, roll=3, body_drop=0.12, head_off=2, tail_sway=5), walk_frames=60, walk_warp=True,
        run=G(pattern=ROTARY, duty=0.38, stride_f=34, stride_r=30, flex_f=28, flex_r=30, spread=10,
              body_drop=0.25, bob=0.26, bob_freq=1, bob_phase=math.pi,
              pitch=6, pitch_freq=1, roll=1.5, head_off=-3, tail_sway=4), run_frames=18,
        turn=(28, 14, 8, 8), attacks=("swipe", "pounce_low", "charge_lunge"),
        shriek=dict(head=22, chest=10, low=0.25),
        limp=dict(leg="RL", drop=8, frames=48, hurt=0.3, ok=1.1),
        lie_drop=0.4, fall=dict(mode="sprawl", side=1, dur=8, wu={"Head": R(0, 14), "UpperTorso": R(0, 0, 6)},
                                lag=mklag(head=0, tail=2, lower=1), push=1.0,
                                push_pose={"Head": R(8, 14), "UpperTorso": R(6), "FL_UpperLeg": R(20), "FR_UpperLeg": R(20)},
                                rec_lag=mklag(head=0, upper=2, front=3, hind=6, lower=4)),
        death=dict(mode="sprawl", extra={"Head": R(-6), "Tail": R(0, 10)}, lag=mklag(head=2, tail=5))),

    "CiliwungCrawler": dict(
        spec=CILIWUNG, w=1.0, tempo=1.1, air=0.0, swipe=0.8, stag_amp=0.9,
        idle=dict(frames=120, breath=1.0, breath_cycles=2, head_yaw=3, head_pitch=1, tail=7,
                  pulses=[dict(c=0.6, w=0.05, pose={"Head": R(0, -12), "Tail": R(0, 10)})]),
        walk=G(pattern=DIAGONAL, duty=0.65, stride_f=16, stride_r=14, flex_f=10, flex_r=10, spread=18,
               circ=14, bob=0.16, roll=3, yaw=10, head_off=-3, tail_sway=16), walk_frames=40,
        run=G(pattern=PAIRED, duty=0.55, stride_f=30, stride_r=28, center_f=10, center_r=-8, flex_f=8,
              flex_r=8, spread=22, circ=6, bob=0.24, bob_freq=2, bob_phase=math.pi,
              pitch=4, pitch_freq=1, yaw=8, head_off=-7,
              tail_sway=22, body_drop=0.1), run_frames=24, run_bias=pscale(BLOCK_SLIDE_PRELOAD, 0.25),
        turn=(26, 12, 6, 14), attacks=("bite", "spit", "lash"),
        limp=dict(leg="RL", drop=7, frames=52, hurt=0.25, ok=1.1),
        lie_drop=0.25, fall=dict(mode="sprawl", side=1, dur=8, wu={"Tail": R(0, 20), "Head": R(-6)},
                                 lag=mklag(tail=2), push=1.0,
                                 push_pose={"Head": R(10), "UpperTorso": R(6), "FL_UpperLeg": R(20, 0, -10), "FR_UpperLeg": R(20, 0, 10),
                                            "Tail": R(-8)},
                                 rec_lag=mklag(front=0, hind=3, tail=5, upper=2, lower=3)),
        death=dict(mode="sprawl", extra={"Tail": R(0, 8)}, lag=mklag(head=2, tail=8))),

    "ArmoredBehemoth": dict(
        spec=BEHEMOTH, w=1.9, tempo=1.45, air=0.0, swipe=1.0, stag_amp=0.55,
        idle=dict(frames=132, breath=2.0, breath_cycles=1, head_yaw=1.5, head_pitch=1, tail=3,
                  pulses=[dict(c=0.5, w=0.08, pose={"LowerTorso": R(0, 0, 3), "FL_UpperLeg": R(8)}),
                          dict(c=0.58, w=0.03, pose={"UpperTorso": R(2.5, 0, -1.5)})]),
        walk=G(pattern=LATERAL, duty=0.72, stride_f=16, stride_r=14, flex_f=9, flex_r=10, spread=4,
               bob=0.16, roll=3.5, pitch=2, yaw=1, head_off=-2, tail_sway=4), walk_frames=48,
        run=G(pattern=ROTARY, duty=0.50, stride_f=26, stride_r=24, flex_f=18, flex_r=20, bob=0.32,
              bob_freq=1, bob_phase=math.pi,
              pitch=5, pitch_freq=1, roll=2.5, shoulder_off=-6, head_off=-4, tail_sway=3), run_frames=30,
        turn=(14, 9, 5, 10), attacks=("swipe", "slam", "charge_heavy"), charge_pre=0.7,
        limp=dict(leg="RL", drop=9, frames=60, hurt=0.3, ok=1.1),
        lie_drop=0.42, fall=dict(mode="prone", side=1, dur=14, wu={"UpperTorso": R(-6), "Head": R(-4)},
                                 lag=mklag(front=0, upper=0, lower=3, hind=5, tail=7), push=1.0,
                                 push_pose={"Head": R(8), "UpperTorso": R(6), "FL_UpperLeg": R(30, 0, -12), "FR_UpperLeg": R(30, 0, 12)},
                                 rec_lag=mklag(front=0, hind=0, upper=8, lower=10, head=10, tail=12)),
        death=dict(mode="prone", extra={}, lag=mklag(head=4, tail=8, lower=3))),

    "CinderGoliath": dict(
        spec=CINDER, w=2.3, tempo=1.6, air=0.0, swipe=1.1, stag_amp=0.45,
        idle=dict(frames=150, breath=2.6, breath_cycles=1, head_yaw=1.0, head_pitch=1.5, tail=2.5,
                  pulses=[dict(c=0.45, w=0.10, pose={"LowerTorso": R(0, 0, 2.5), "UpperTorso": R(0, 0, -1.5)}),
                          dict(c=0.80, w=0.02, osc=9, pose={"UpperTorso": R(0.8)})]),
        walk=G(pattern=LATERAL, duty=0.78, stride_f=13, stride_r=12, flex_f=8, flex_r=9, spread=4,
               bob=0.18, roll=4, pitch=2.5, yaw=1, head_off=-2, tail_sway=3), walk_frames=60,
        run=G(pattern=ROTARY, duty=0.55, stride_f=20, stride_r=18, flex_f=14, flex_r=16, bob=0.34,
              bob_freq=1, bob_phase=math.pi,
              pitch=4, pitch_freq=1, roll=2, shoulder_off=-4, head_off=-4, tail_sway=2), run_frames=36,
        run_bias=pscale(BLOCK_CHARGE_PRELOAD, 0.5),
        turn=(12, 8, 5, 9), attacks=("swipe", "slam", "lash"),
        limp=dict(leg="RL", drop=12, frames=72, hurt=0.25, ok=1.1, keep_shoulder=True),
        lie_drop=0.40, fall=dict(mode="prone", side=1, dur=16, wu={"UpperTorso": R(-8), "Head": R(-6)},
                                 lag=mklag(front=0, upper=0, lower=4, hind=6, tail=8), push=1.0,
                                 push_pose={"Head": R(6), "UpperTorso": R(6), "FL_UpperLeg": R(30, 0, -12), "FR_UpperLeg": R(30, 0, 12)},
                                 rec_lag=mklag(front=0, hind=0, upper=10, lower=12, head=12, tail=14)),
        death=dict(mode="prone", extra={"UpperTorso": R(-4)}, lag=mklag(head=5, tail=9, lower=4))),
}
for _n, _p in PROFILES.items():
    _p["name"] = _n
    _p["sz"] = _p["spec"]["HipHeight"] / 2.6
    _p.setdefault("turn_frames", _p["walk_frames"])

ATTACK_FN = {
    "bite": a_bite, "swipe": a_swipe, "pounce": a_pounce, "pounce_low": None,
    "charge_lunge": a_charge_lunge, "slam": a_slam, "charge_heavy": a_charge_heavy,
    "lash": a_lash, "spit": a_spit,
}


def pounce_low(P):
    tl = a_pounce(P)
    S = P["sz"]
    low = {"LowerTorso": R(0, 0, 0, 0, -0.25 * S, 0)}   # mulai dari pose rendah/listen
    tl.keys = [(f, padd(p, pscale(low, 1.0)) if 0 < i < 3 else p) for i, (f, p) in enumerate(tl.keys)]
    return tl


ATTACK_FN["pounce_low"] = pounce_low


# ----------------------------------------------------------------------------
# BANGUN SEMUA CLIP UNTUK SATU MONSTER
# ----------------------------------------------------------------------------
def build_all_clips(P):
    S = P["sz"]
    c = {}
    c["Idle"] = loop_clip(P["idle"]["frames"], lambda i, N: idle_pose(i / N, P["idle"], S))

    if P.get("walk_warp"):
        Nw = P["walk_frames"]
        phase, speed = warp_tables(Nw, ruko_env, 1)

        def walk_fn(i, N):
            s = speed(i)
            gp = gait_pose(phase(i) % 1.0 if False else phase(i), P["walk"], S)
            return padd(pscale(gp, 0.35 + 0.65 * s), pscale(BLOCK_LISTEN, (1 - s) * 0.9))
        c["Walk"] = loop_clip(Nw, walk_fn)
    elif P["name"] == "StalkerHound":
        def walk_fn(i, N):
            t = i / N
            pose = padd(gait_pose(t, P["walk"], S), P.get("walk_bias", {}))
            edge_distance = min(t, 1.0 - t)
            contact_weight = 1.0 - _smooth01(edge_distance / 0.08)
            return pblend(pose, BLOCK_CONTACT_FL_RR, contact_weight)
        c["Walk"] = loop_clip(P["walk_frames"], walk_fn)
    else:
        c["Walk"] = loop_clip(P["walk_frames"], lambda i, N: padd(
            gait_pose(i / N, P["walk"], S), P.get("walk_bias", {})))

    c["Run"] = loop_clip(P["run_frames"], lambda i, N: padd(
        gait_pose(i / N, P["run"], S), P.get("run_bias", {})))

    def turn_fn(d):
        def fn(i, N):
            t = i / N
            g = dict(P["walk"])
            g.update(stride_f=g["stride_f"] * 0.7, stride_r=g["stride_r"] * 0.7, yaw=0.0,
                     roll=g["roll"] * 0.5, spread=g["spread"] + 2)
            outer = "R" if d > 0 else "L"
            sc = {f"{f}{outer}": 0.7 for f in "FR"} if P["w"] > 1.3 else {}
            h, u, l, tl_ = P["turn"]
            hold = {"Head": R(0, d * h), "UpperTorso": R(0, d * u, -d * 2),
                    "LowerTorso": R(0, d * l), "Tail": R(0, -d * tl_),
                    f"F{outer}_UpperLeg": R(0, 0, (1 if outer == "R" else -1) * 6)}
            return padd(gait_pose(t, g, S, leg_scale=sc), hold)
        return fn
    c["TurnL"] = loop_clip(P["turn_frames"], turn_fn(1))
    c["TurnR"] = loop_clip(P["turn_frames"], turn_fn(-1))

    atk = P["attacks"]
    for idx, key in enumerate(atk, start=1):
        fn = ATTACK_FN[key]
        tl = fn(P)
        c[f"Attack{idx}"] = keyed_clip(tl, mklag(upper=1, head=1, tail=2) if P["w"] > 1.3 else None)

    stag_lag = mklag(upper=2, head=3, tail=4) if P["w"] > 1.3 else mklag(upper=1, head=2, tail=3)
    c["Stagger"] = keyed_clip(a_stagger(P), stag_lag)

    L = P["limp"]
    sign = 1 if L["leg"][1] == "L" else -1
    scales = {l: L["ok"] for l in LEGS}
    scales[L["leg"]] = L["hurt"]

    def limp_fn(i, N):
        t = i / N
        g = dict(P["walk"])
        g.update(duty=min(0.8, g["duty"] + 0.06))
        gp = gait_pose(t, g, S, leg_scale=scales, leg_off={L["leg"]: -12})
        body = {"LowerTorso": R(0, 0, sign * L["drop"], 0, -0.1 * S, 0),
                "Head": R(3 * math.sin(2 * math.pi * t))}
        if L.get("keep_shoulder"):
            body["UpperTorso"] = R(0, 0, -sign * L["drop"] * 0.6)
        return padd(gp, body)
    c["Limp"] = loop_clip(L["frames"], limp_fn)

    c["Fall"] = c_fall(P)
    c["Recover"] = c_recover(P)
    c["Death"] = c_death(P)
    if "shriek" in P:
        c["Shriek"] = keyed_clip(a_shriek(P), mklag(upper=1, head=0, tail=3))

    # lengkapi: semua bone punya key (hindari sisa pose dari clip sebelumnya)
    for clip in c.values():
        for b in ALL_BONES:
            if b not in clip["bones"]:
                clip["bones"][b] = [(0, ZERO), (clip["frames"], ZERO)]
    return c


# ----------------------------------------------------------------------------
# BLENDER: RIG + KEYFRAME
# ----------------------------------------------------------------------------
def _B():
    return Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))   # Roblox -> Blender, proper rotation (det=+1)


def rb(v):
    return Vector((-v[0], v[2], v[1])) * SCALE


def build_armature(P, offset_x=0.0):
    spec, S, name = P["spec"], P["sz"], P["name"]
    HH = spec["HipHeight"]
    bpy.ops.object.armature_add(enter_editmode=True, location=(offset_x, 0, 0))
    arm = bpy.context.object
    arm.name = f"{name}_Rig"
    arm.data.name = f"{name}_RigData"
    eds = arm.data.edit_bones
    for b in list(eds):
        eds.remove(b)

    def mk(nm, head, tail, parent=None):
        eb = eds.new(nm)
        eb.head, eb.tail = rb(head), rb(tail)
        if (eb.tail - eb.head).length < 1e-3:
            eb.tail = eb.head + Vector((0, 0, 0.1 * SCALE))
        eb.roll = 0.0
        if parent:
            eb.parent = eds[parent]
        return eb

    v = lambda a, b: tuple(x + y for x, y in zip(a, b))
    mk("HumanoidRootPart", (0, 0, 0), (0, 0.5 * S, 0))
    mk("LowerTorso", (0, 0, 0), spec["Waist"], "HumanoidRootPart")
    mk("UpperTorso", spec["Waist"], spec["Neck"], "LowerTorso")
    mk("Head", spec["Neck"], v(spec["Neck"], (0, 0.1 * S, -1.4 * S)), "UpperTorso")
    mk("Tail", spec["TailJoint"], v(spec["TailJoint"], (0, -0.1 * S, 2.4 * S)), "LowerTorso")
    for leg in LEGS:
        j = spec[leg]
        par = "UpperTorso" if leg[0] == "F" else "LowerTorso"
        mk(f"{leg}_UpperLeg", j["Hip"], j["Knee"], par)
        mk(f"{leg}_LowerLeg", j["Knee"], j["Ankle"], f"{leg}_UpperLeg")
        a = j["Ankle"]
        mk(f"{leg}_Foot", a, (a[0], -HH + 0.05, a[2] - 0.7 * S), f"{leg}_LowerLeg")
    bpy.ops.object.mode_set(mode="OBJECT")

    ground = bpy.data.objects.new(f"{name}_GroundRef", None)   # bidang tanah referensi (y = -HipHeight)
    ground.empty_display_type = "PLAIN_AXES"
    ground.empty_display_size = 2 * S * SCALE
    ground.location = (offset_x, 0, -HH * SCALE)
    bpy.context.collection.objects.link(ground)
    return arm


def to_blender(rest3, rot, tr):
    B = _B()
    rx, ry, rz = (math.radians(a) for a in rot)
    Rm = Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rz, 3, "Z")
    D = B @ Rm @ B.transposed()
    inv = rest3.inverted()
    return (inv @ D @ rest3).to_quaternion(), inv @ ((B @ Vector(tr)) * SCALE)


def key_clip(arm, monster, cname, clip):
    act = bpy.data.actions.new(f"{monster}_{cname}")
    act.use_fake_user = True
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    for bone, keys in clip["bones"].items():
        pb = arm.pose.bones.get(bone)
        if pb is None:
            continue
        rest3 = arm.data.bones[bone].matrix_local.to_3x3()
        prev = None
        for f, (rot, tr) in sorted(keys, key=lambda k: k[0]):
            q, loc = to_blender(rest3, rot, tr)
            if prev is not None and q.dot(prev) < 0:
                q.negate()
            prev = q
            pb.rotation_quaternion = q
            pb.location = loc
            fr = 1 + f
            pb.keyframe_insert("rotation_quaternion", frame=fr)
            pb.keyframe_insert("location", frame=fr)
    for attr, val in (("use_frame_range", True), ("frame_start", 1), ("frame_end", 1 + clip["frames"]),
                      ("use_cyclic", clip["loop"])):
        try:
            setattr(act, attr, val)
        except Exception:
            pass
    return act


ROBLOX_CLIP_ACTIONS = {
    "Idle", "Walk", "Run", "TurnL", "TurnR", "Attack1", "Attack2", "Attack3", "Stagger"}

QUAD_POSE_CHILDREN = {
    "HumanoidRootPart": ["LowerTorso"],
    "LowerTorso": ["UpperTorso", "Tail", "RL_UpperLeg", "RR_UpperLeg"],
    "UpperTorso": ["Head", "FL_UpperLeg", "FR_UpperLeg"],
    "Head": [],
    "Tail": [],
    "FL_UpperLeg": ["FL_LowerLeg"],
    "FL_LowerLeg": ["FL_Foot"],
    "FL_Foot": [],
    "FR_UpperLeg": ["FR_LowerLeg"],
    "FR_LowerLeg": ["FR_Foot"],
    "FR_Foot": [],
    "RL_UpperLeg": ["RL_LowerLeg"],
    "RL_LowerLeg": ["RL_Foot"],
    "RL_Foot": [],
    "RR_UpperLeg": ["RR_LowerLeg"],
    "RR_LowerLeg": ["RR_Foot"],
    "RR_Foot": [],
}


def _roblox_pose_transform(arm, bone_name):
    rest = arm.data.bones[bone_name].matrix_local.to_3x3()
    basis = arm.pose.bones[bone_name].matrix_basis
    axis_map = _B()
    rotation = axis_map.transposed() @ rest @ basis.to_3x3() @ rest.inverted() @ axis_map
    translation = axis_map.transposed() @ (rest @ basis.translation) / SCALE
    return rotation, translation


def _append_pose(parent, bone_name, arm, ref_counter):
    ref_counter[0] += 1
    item = ET.SubElement(parent, "Item", {"class": "Pose", "referent": f"RBX{ref_counter[0]}"})
    props = ET.SubElement(item, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = bone_name

    if bone_name == "HumanoidRootPart":
        rotation = Matrix.Identity(3)
        translation = Vector((0.0, 0.0, 0.0))
    else:
        rotation, translation = _roblox_pose_transform(arm, bone_name)

    cf = ET.SubElement(props, "CoordinateFrame", {"name": "CFrame"})
    for axis, value in zip(("X", "Y", "Z"), translation):
        ET.SubElement(cf, axis).text = f"{value:.6f}"
    for row in range(3):
        for column in range(3):
            ET.SubElement(cf, f"R{row}{column}").text = f"{rotation[row][column]:.6f}"

    ET.SubElement(props, "token", {"name": "EasingDirection"}).text = "0"
    ET.SubElement(props, "token", {"name": "EasingStyle"}).text = "0"
    ET.SubElement(props, "float", {"name": "Weight"}).text = "1"
    ET.SubElement(props, "BinaryString", {"name": "Tags"}).text = ""
    for child in QUAD_POSE_CHILDREN[bone_name]:
        _append_pose(item, child, arm, ref_counter)


def export_rbxmx(arm, monster, action, clip, out_path):
    priority = 1 if action in {"Idle", "Walk", "Run", "TurnL", "TurnR"} else (
        4 if action == "Stagger" else 3)
    arm.animation_data.action = bpy.data.actions[f"{monster}_{action}"]
    root = ET.Element("roblox", {"version": "4"})
    ref_counter = [0]
    sequence = ET.SubElement(root, "Item", {"class": "KeyframeSequence", "referent": "RBX0"})
    props = ET.SubElement(sequence, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = f"{monster}_{action}"
    ET.SubElement(props, "bool", {"name": "Loop"}).text = "true" if clip["loop"] else "false"
    ET.SubElement(props, "token", {"name": "Priority"}).text = str(priority)

    scene = bpy.context.scene
    for frame in range(clip["frames"] + 1):
        scene.frame_set(frame + 1)
        bpy.context.view_layer.update()
        ref_counter[0] += 1
        keyframe = ET.SubElement(
            sequence, "Item", {"class": "Keyframe", "referent": f"RBX{ref_counter[0]}"})
        key_props = ET.SubElement(keyframe, "Properties")
        ET.SubElement(key_props, "string", {"name": "Name"}).text = f"KF_{frame}"
        ET.SubElement(key_props, "float", {"name": "Time"}).text = f"{frame / FPS:.6f}"
        _append_pose(keyframe, "HumanoidRootPart", arm, ref_counter)

    ET.ElementTree(root).write(out_path, encoding="utf-8", xml_declaration=True)


def build_monster(name, out_dir, export, save_blend, offset_x=0.0):
    P = PROFILES[name]
    clips = build_all_clips(P)
    arm = build_armature(P, offset_x)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 1
    manifest = {"monster": name, "fps": FPS, "scale": SCALE, "clips": {}}
    last = 1
    for cname, clip in clips.items():
        key_clip(arm, name, cname, clip)
        if export == "rbxmx" and cname in ROBLOX_CLIP_ACTIONS:
            export_rbxmx(arm, name, cname, clip, os.path.join(out_dir, f"{name}_{cname}.rbxmx"))
        manifest["clips"][f"{name}_{cname}"] = {"loop": clip["loop"], "frames": clip["frames"],
                                                  "seconds": round(clip["frames"] / FPS, 3)}
        last = max(last, 1 + clip["frames"])
    scene.frame_end = last
    arm.animation_data.action = bpy.data.actions.get(f"{name}_Idle")
    scene.frame_set(1)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
        with open(os.path.join(out_dir, f"{name}_clips.json"), "w", encoding="utf-8") as fh:
            json.dump(manifest, fh, indent=2)
        if export == "fbx":
            bpy.ops.object.select_all(action="DESELECT")
            arm.select_set(True)
            bpy.context.view_layer.objects.active = arm
            bpy.ops.export_scene.fbx(
                filepath=os.path.join(out_dir, f"{name}.fbx"), use_selection=True,
                object_types={"ARMATURE"}, add_leaf_bones=False, bake_anim=True,
                bake_anim_use_all_actions=True, bake_anim_use_nla_strips=False,
                bake_anim_simplify_factor=0.0, axis_forward="-Z", axis_up="Y")
        if save_blend:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, f"{name}.blend"))
    print(f"[{name}] {len(clips)} clip: {', '.join(clips)}")
    return manifest


def main():
    global SCALE, FPS
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--monster", default="all")
    ap.add_argument("--out", default="")
    ap.add_argument("--fps", type=int, default=30)
    ap.add_argument("--scale", type=float, default=1.0)
    ap.add_argument("--export", choices=["none", "fbx", "rbxmx"], default="none")
    ap.add_argument("--save-blend", action="store_true")
    a = ap.parse_args(argv)
    SCALE, FPS = a.scale, a.fps
    names = list(PROFILES) if a.monster.lower() == "all" else [
        n for n in PROFILES if n.lower() == a.monster.lower()]
    if not names:
        raise SystemExit(f"Monster tidak dikenal. Pilihan: {', '.join(PROFILES)}")
    out = os.path.abspath(a.out) if a.out else ""
    for i, n in enumerate(names):
        if bpy.app.background:
            bpy.ops.wm.read_factory_settings(use_empty=True)   # satu file bersih per monster
            build_monster(n, out, a.export, a.save_blend)
        else:
            build_monster(n, out, "none", False, offset_x=i * 30 * SCALE)


if __name__ == "__main__" and bpy is not None:
    main()
