"""Stage 3 (system Python): take colour and surface detail from the Nano Banana sheets.

Args: work folder, output folder. Every texel is looked up in each sheet view that really sees it.
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.dont_write_bytecode = True
from species import NAME, cfg, model as hound  # noqa: E402

work, outdir = map(Path, sys.argv[1:3])
MON = HERE.parent
S = 2048
cams = json.loads((work / "cameras.json").read_text())
geo = np.load(work / "stage1.npz")
tab = {k: v for k, v in np.load(work / "stage2.npz").items()}
piece = tab["piece"].astype(int)
pos, ln = tab["pos"].astype(float), tab["ln"].astype(float)
N = len(pos)
LIMB = ("FL_", "RL_", "Comp_Left")
MATS = ["mouth" if p["part"] == "Head" and p["mat"] == "muscle" else p["mat"] for p in hound.PIECES]
MATS = ["trim" if (p["part"], p["name"]) in {("RL_LowerLeg", "strip"), ("RL_UpperLeg", "strip"), ("FL_UpperLeg", "strip"), ("Comp_LeftArmorPlate", "latch")} else m for p, m in zip(hound.PIECES, MATS)]
MATS = ["frame" if p["name"] == "frame" and p["part"] in ("FL_LowerLeg", "RL_LowerLeg") else m for p, m in zip(hound.PIECES, MATS)]
# Hue check: a texel of muscle may not take a grey or yellow pixel that leaked from a neighbour.
KIND = {"trim": "trim", "frame": "frame", "muscle": "red", "mouth": "mouth", "flesh": "red", "sac": "warm", "tendon": "yellow", "cyan": "cyan", "lampY": "warm", "dark": "steel", "grey": "grey", "plate2": "steel",
        "black": "grey", "cable": "grey", "chrome": "grey", "bonegrey": "grey", "bone": "pale", "servoC": "joint", "servoY": "jointY"}
# Painted-on details that may ignore the check: small lamps, sinew and slots inside a plate.
KIND.update(cfg("KIND", {}))
FREE = {("Head", "ear"), ("Head", "nose"), ("Comp_LeftArmorPlate", "main"), ("Comp_SpineCore", "exhaust"), ("LowerTorso", "pelvis_cap")}
FREE = cfg("FREE", FREE)


def sheet_of(part):
    for key, L in cams.items():
        if key != "00_full" and part in L["parts"]:
            return key


def affinity(rgb, kind):
    """0..1: how well a pixel fits the material."""
    r, g, b = rgb[:, 0], rgb[:, 1], rgb[:, 2]
    ramp = lambda v, a, c: np.clip((v - a) / (c - a), 0, 1)
    if kind == "red":  # outside the mouth pale sinew belongs to the muscle
        return ramp((r - g) / np.maximum(r, .05), .09, .17) * (1 - ramp(g - b, .12, .22))
    if kind == "mouth":
        return ramp((r - g) / np.maximum(r, .05), .2, .3) * (1 - ramp(g - b, .12, .22))
    if kind == "warm":
        return ramp(np.minimum(r, g + .12) - b, .08, .22)
    if kind == "yellow":
        return ramp(np.minimum(r, g + .12) - b, .26, .40)
    if kind == "steel":
        s = np.maximum(r, np.maximum(g, b)) - np.minimum(r, np.minimum(g, b))
        return (1 - ramp(s, .14, .20)) * (1 - ramp(np.minimum(r, g) - b, .03, .07))
    if kind == "frame":
        return np.maximum(affinity(rgb, "steel"), affinity(rgb, "red"))
    if kind == "joint":  # anything but flesh, bone and warning yellow
        return 1 - ramp(r - np.maximum(g, b * .9), .10, .18)
    if kind == "jointY":
        return 1 - ramp(r - g, .16, .24)
    if kind == "trim":
        return np.maximum(affinity(rgb, "grey"), affinity(rgb, "cyan"))
    if kind == "cyan":
        return ramp(np.minimum(g, b) - r, .03, .10) * ramp(g, .35, .6)
    if kind == "grey":
        s = np.maximum(r, np.maximum(g, b)) - np.minimum(r, np.minimum(g, b))
        return (1 - ramp(s, .18, .27)) * (1 - ramp(r, .55, .65) * ramp(r - b, .08, .14))
    top, low = np.maximum(r, np.maximum(g, b)), np.minimum(r, np.minimum(g, b))
    if kind == "skin":
        return (1 - ramp((r - g) / np.maximum(r, .05), .24, .36)) * (1 - ramp(g - b, .07, .14)) * ramp(r, .16, .26) * (1 - ramp(np.minimum(g, b) - r, .02, .08))
    if kind == "meat":
        return ramp((r - g) / np.maximum(r, .05), .2, .36)
    if kind == "cord":
        return np.maximum(affinity(rgb, "meat"), ramp(top - low, .07, .15))
    if kind == "ivory":
        return ramp(r - b, .05, .12) * ramp(r, .36, .5) * (1 - ramp((r - g) / np.maximum(r, .05), .24, .34))
    if kind == "pale2":
        return ramp(r, .28, .42) * (1 - ramp((r - g) / np.maximum(r, .05), .28, .4))
    if kind == "metal":
        return (1 - ramp(top - low, .16, .24)) * (1 - ramp(r, .58, .7))
    if kind == "pale":
        return ramp(r, .35, .5) * ramp(g, .28, .42)
    return np.ones(len(rgb))


def triangles(L):
    """All light triangles of the sheet's parts, mirrored pieces included, in world space."""
    co, own = [], []
    for i, p in enumerate(hound.PIECES):
        t = geo[f"{i}_ltri_co"].astype(float)
        other = p["part"].replace("FL_", "FR_").replace("RL_", "RR_").replace("Comp_Left", "Comp_Right") if p["part"].startswith(LIMB) else p["part"]
        if p["part"] in L["parts"]:
            co.append(t); own.append(np.full(len(t), i))
        if p["mirror"] and other in L["parts"]:
            co.append(t * (-1, 1, 1)); own.append(np.full(len(t), i + 1000))
    return np.concatenate(co), np.concatenate(own)


def depth_map(px, z, ids, h, w):
    """Nearest depth and owner per pixel; px are triangle corners in picture pixels."""
    D, I = np.full((h, w), 1e9), np.full((h, w), -1)
    for t, d, k in zip(px, z, ids):
        x0, y0 = np.maximum(np.floor(t.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(t.max(0)).astype(int) + 1, (w, h))
        if x0 >= x1 or y0 >= y1:
            continue
        e1, e2 = t[1] - t[0], t[2] - t[0]
        det = e1[0] * e2[1] - e1[1] * e2[0]
        if abs(det) < 1e-6:
            continue
        xx, yy = np.arange(x0, x1) + .5 - t[0, 0], (np.arange(y0, y1) + .5 - t[0, 1])[:, None]
        b, c = (xx * e2[1] - yy * e2[0]) / det, (e1[0] * yy - e1[1] * xx) / det
        q = d[0] + b * (d[1] - d[0]) + c * (d[2] - d[0])
        m = (b > -.02) & (c > -.02) & (b + c < 1.02) & (q < D[y0:y1, x0:x1])
        D[y0:y1, x0:x1][m] = q[m]; I[y0:y1, x0:x1][m] = k
    return D, I


acc, wsum, best = np.zeros((N, 3)), np.zeros(N), np.zeros(N)
hacc = np.zeros(N)
selfs = [i for i, p in enumerate(hound.PIECES) if (p["part"], p["name"]) in cfg("SELF", ())]
part_key = [sheet_of(p["part"]) for p in hound.PIECES]
cov = {}
for key, L in cams.items():
    pic = cv2.imread(str(next((MON / f"nano_banana_results/{NAME}").glob(f"*{key}*"))))[..., ::-1].astype("f4") / 255
    h, w = pic.shape[:2]
    lum = pic @ np.float32([.3, .59, .11])
    # Surface relief: what is brighter than its surroundings stands out a little.
    relief = np.clip(.55 * (cv2.GaussianBlur(lum, (0, 0), 1.2) - cv2.GaussianBlur(lum, (0, 0), 7)) + .45 * (cv2.GaussianBlur(lum, (0, 0), 2.5) - cv2.GaussianBlur(lum, (0, 0), 16)), -.12, .12)
    main = key != "00_full"
    sel = np.flatnonzero(np.array([k == key for k in part_key])[piece]) if main else np.arange(N)
    if not len(sel):
        continue
    tri, own = triangles(L)
    for v in L["views"]:
        R, t, A = np.array(v["R"]), np.array(v["t"]), np.array(v["pix"])
        k, (ox, oy) = L["k"], L["off"]

        def project(p):
            q = p @ R.T + t
            r = np.stack([k * q[..., 0] + ox, -k * q[..., 2] + oy], -1)
            return r @ A[:, :2].T + A[:, 2], q[..., 1]
        px, z = project(tri)
        D, I = depth_map(px, z, own, h, w)
        x0, y0, x1, y1 = v["box"]
        bg = np.median(np.concatenate([pic[y0:y1, x0 + 2], pic[y0:y1, x1 - 3]]), 0)
        fg = ndimage.binary_opening(np.abs(pic - bg).max(-1) > .055, iterations=1)
        fg = ndimage.binary_closing(fg, iterations=3)
        # Bare steel has nearly the colour of the backdrop, so the shape itself also counts as foreground.
        fg = ndimage.binary_fill_holes(fg) | (ndimage.distance_transform_edt(I >= 0) > 6)
        inside = ndimage.distance_transform_edt(fg)
        sil = ndimage.distance_transform_edt(I >= 0)
        scale = np.sqrt(abs(np.linalg.det(A[:, :2]))) * k
        # The backdrop is the same grey as skin but has no detail at all.
        dev = np.sqrt(np.maximum(cv2.GaussianBlur(lum * lum, (0, 0), 3) - cv2.GaussianBlur(lum, (0, 0), 3)**2, 0))
        bare = ((np.abs(pic - bg).max(-1) < .045) & (dev < .016)) if cfg("SELF", None) else np.zeros((h, w), bool)
        bare = ndimage.binary_dilation(ndimage.binary_opening(bare, iterations=2), iterations=9)
        # Distance to the border of the visible piece, so colours do not bleed over an outline.
        edge = (ndimage.maximum_filter(I, 3) != ndimage.minimum_filter(I, 3))
        rim = ndimage.distance_transform_edt(~edge)
        snap = {}

        def inner(k):
            """Nearest pixel well inside the visible shape: its border carries ink and backdrop, not paint."""
            if k not in snap:
                own_px = I == k
                ys, xs = np.nonzero(own_px)
                if not len(ys):
                    snap[k] = None
                    return None
                a, b = max(ys.min() - 6, 0), max(xs.min() - 6, 0)
                box = np.s_[a:ys.max() + 7, b:xs.max() + 7]
                core = own_px[box] & (rim[box] > 2.5) & (inside[box] > 3)
                if core.sum() < .25 * own_px.sum():
                    core = own_px[box] & (rim[box] > 1.2)
                if not core.any():
                    core = own_px[box]
                snap[k] = (a, b, *ndimage.distance_transform_edt(~core, return_indices=True))
            return snap[k]

        for side in (1, -1):
            on = sel[np.array([(p["mirror"] and (not p["part"].startswith(LIMB) or key == "06_armor")) or side == 1 for p in hound.PIECES])[piece[sel]]]
            p, n = pos[on] * (side, 1, 1), ln[on] * (side, 1, 1)
            face = -(n @ R.T)[:, 1]
            good = face > .12
            on, p, n, face = on[good], p[good], n[good], face[good]
            q, d = project(p)
            xi, yi = np.clip(q[:, 0].astype(int), 0, w - 1), np.clip(q[:, 1].astype(int), 0, h - 1)
            want = piece[on] + (1000 if side == -1 else 0)
            sx, sy, far = q[:, 0].copy(), q[:, 1].copy(), np.full(len(q), 99.)
            for m in np.unique(want):
                s = inner(m)
                if s is None:
                    continue
                a = np.flatnonzero(want == m)
                u, v_ = yi[a] - s[0], xi[a] - s[1]
                m_ = (u >= 0) & (v_ >= 0) & (u < s[2].shape[0]) & (v_ < s[2].shape[1])
                a, u, v_ = a[m_], u[m_], v_[m_]
                far[a] = s[2][u, v_]
                mv = far[a] > 0
                sy[a[mv]] = s[3][0][u[mv], v_[mv]] + s[0] + .5; sx[a[mv]] = s[3][1][u[mv], v_[mv]] + s[1] + .5
            q = np.stack([sx, sy], 1); xi, yi = sx.astype(int), sy.astype(int)
            ok = (far < 6) & (I[yi, xi] == want) & (d < D[yi, xi] + .02 + .02 / face + far * 1.5 / scale)
            on, q, face, xi, yi = on[ok], q[ok], face[ok], xi[ok], yi[ok]
            if not len(on):
                continue
            mx, my = q[:, 0].astype("f4") - .5, q[:, 1].astype("f4") - .5
            pick = lambda im: np.concatenate([cv2.remap(im, mx[i:i + 30000, None], my[i:i + 30000, None], cv2.INTER_LINEAR)[:, 0] for i in range(0, len(mx), 30000)])
            c = pick(pic)
            g = np.clip(inside[yi, xi] / 4 - .3, 0, 1) * np.maximum(np.clip(rim[yi, xi] / 3, .12, 1), face > .85)
            # Where the shape is a little larger than the drawing, the lookup lands on the empty backdrop
            g *= np.where((np.abs(c - bg).max(1) < .03) & (sil[yi, xi] < 14), .03, 1)
            g *= np.where(bare[yi, xi], .01, 1)
            for m in np.unique(piece[on]):
                if (hound.PIECES[m]["part"], hound.PIECES[m]["name"]) not in FREE:
                    a = piece[on] == m
                    g[a] *= .02 + .98 * affinity(c[a], KIND[MATS[m]])
            wt = g * face**3 * (1 if main else .004) + 1e-7
            wt4 = (wt * (1 if side == 1 else .7) * 2)**6  # almost only the best view: mixing two paintings blurs both
            acc[on] += c * wt4[:, None]; wsum[on] += wt4; hacc[on] += pick(relief) * wt4 / scale * 60
            far_side = np.isin(piece[on], selfs)
            best[on] = np.maximum(best[on], g * np.where(far_side, np.clip((face - .3) / .3, 0, 1), np.minimum(face / .3, 1)) * (1 if main else .35))
            cov[key] = cov.get(key, 0) + len(on)
col = acc / np.maximum(wsum, 1e-300)[:, None]
rel = hacc / np.maximum(wsum, 1e-300)
for m, p in enumerate(hound.PIECES):
    if (p["part"], p["name"]) not in FREE:
        a = np.flatnonzero(piece == m)
        best[a[affinity(col[a], KIND[MATS[m]]) < (.75 if p["mat"] == "tendon" else .35)]] = 0
for i, p in enumerate(hound.PIECES):
    if (p["part"], p["name"]) in cfg("BLIND", ()):
        best[piece == i] = 0
solid = best > .18
print("S seen in the sheets", round(solid.mean(), 3))
worst = sorted((solid[piece == i].mean(), p["part"], p["name"]) for i, p in enumerate(hound.PIECES) if (piece == i).any())
print("S least covered", [(round(float(a), 2), b[:12], c) for a, b, c in worst[:16]])

# Unseen spots: continue the nearest seen pixels of the same shape, else of the same material in that part.
fill, frel = col.copy(), rel.copy()
rng = np.random.default_rng(3)
DEF = dict(muscle=(.45, .11, .10), dark=(.20, .21, .26), grey=(.40, .38, .36), plate2=(.24, .25, .30), black=(.14, .14, .16), bone=(.80, .68, .55), cable=(.18, .18, .20),
           chrome=(.66, .67, .70), cyan=(.62, .90, .93), lampY=(.93, .78, .2), servoC=(.42, .58, .61), servoY=(.68, .55, .15), sac=(.80, .62, .15), tendon=(.86, .65, .12), bonegrey=(.48, .42, .38))
DEF.update(cfg("DEF", {}))
for i, p in enumerate(hound.PIECES):
    a = np.flatnonzero(piece == i)
    if not len(a):
        continue
    have, need = a[solid[a]], a[~solid[a]]
    if not len(need):
        continue
    if len(have) < 30:
        same = [j for j, o in enumerate(hound.PIECES) if o["mat"] == p["mat"] and o["part"] == p["part"] and j != i]
        pool = np.flatnonzero(np.isin(piece, same) & solid)
        fill[need] = np.median(col[pool], 0) if len(pool) > 50 else DEF[p["mat"]]
        frel[need] = 0
        continue
    # Look across the shape as in a mirror: unseen undersides repeat the texture next to them instead of smearing one pixel.
    d1, j1 = cKDTree(pos[have]).query(pos[need], workers=4)
    near = pos[have][j1]
    refl = 2 * near - pos[need]
    _, j2 = cKDTree(pos[have]).query(refl, k=3, workers=4)
    fill[need] = col[have][j2].mean(1); frel[need] = rel[have][j2].mean(1)
    dark = np.clip(1 - .25 * np.minimum(d1 / .25, 1), 0, 1)
    fill[need] *= dark[:, None]
    if (p["part"], p["name"]) in cfg("SELF", ()):
        mid = 0 if not p["mirror"] else pos[a][:, 0].mean()
        d1, j1 = cKDTree(pos[have]).query(pos[need] * (-1, 1, 1) + (2 * mid, 0, 0), k=3, workers=4)
        ok = d1[:, 0] < .12
        if p["name"] == "thigh":
            # Inner thigh: outer skin only, folded back where the open muscle starts.
            src = have[(ln[have, 0] < -.25) & ((col[have, 0] - col[have, 1]) / np.maximum(col[have, 0], .05) < .3)]
            z0, z1 = pos[a][:, 2].min(), pos[a][:, 2].max() + 1e-6
            row = lambda q: ((pos[q][:, 2] - z0) / (z1 - z0) * 40).astype(int)
            rs, full = row(src), np.array([pos[a[row(a) == k]][:, 1].min() if (row(a) == k).any() else np.nan for k in range(40)])
            cut = np.array([np.percentile(pos[src[rs == k]][:, 1], 6) if (rs == k).sum() > 20 else full[k] for k in range(40)])
            good_row = np.isfinite(cut)
            cut = ndimage.gaussian_filter1d(np.interp(np.arange(40), np.flatnonzero(good_row), cut[good_row]), 2, mode="nearest") + .04
            q = pos[need] * (-1, 1, 1) + (2 * mid, 0, 0)
            yb = cut[row(need)]
            q[:, 1] = np.where(q[:, 1] < yb, 2 * yb - q[:, 1], q[:, 1])
            j1 = cKDTree(pos[src][:, 1:]).query(q[:, 1:], k=3, workers=4)[1]
            fill[need], frel[need] = .9 * col[src][j1[:, 0]], rel[src][j1[:, 0]]
            ok[:] = False
        fill[need[ok]] = col[have][j1[ok, 0]]; frel[need[ok]] = rel[have][j1[ok, 0]]
t = np.clip((best - .05) / .15, 0, 1)[:, None]
col = np.where(solid[:, None], fill * (1 - t) + col * t, fill)
rel = np.where(solid, rel, frel)
for i, p in enumerate(hound.PIECES):
    if p["mat"] in ("servoC", "servoY"):
        # Outward is -x here. The rim keeps the colour of its face, or the edge looks like a saw; the hidden back repeats the face.
        a, nx = piece == i, ln[:, 0]
        face, wall, back = np.flatnonzero(a & (nx < -.3)), np.flatnonzero(a & (np.abs(nx) <= .3)), np.flatnonzero(a & (nx > .3))
        if not len(face):
            continue
        if len(wall):
            d1, j1 = cKDTree(pos[face]).query(pos[wall], k=3, workers=4)
            m = np.clip(1.6 - d1[:, 0] / .03, 0, 1)[:, None]
            col[wall] = col[wall] * (1 - m) + .92 * col[face][j1].mean(1) * m
        if len(back):
            col[back] = col[face][cKDTree(pos[face][:, 1:]).query(pos[back][:, 1:], workers=4)[1]]
    elif p["name"].startswith("knuckle") or p["name"] == "knee_lamp" or (p["part"], p["name"]) == ("FL_LowerLeg", "strip"):
        # Plain lit shapes: ink lines and glare picked up from the sheet only read as dirt
        a = np.flatnonzero(piece == i)
        if len(a):
            mid = np.percentile(col[a], 80 if p["name"] in ("strip", "knee_lamp") else 50, axis=0)
            m = np.clip(np.abs(col[a] - mid).max(1) / .10 - .8, 0, 1)[:, None]
            col[a] = col[a] * (1 - m) + mid * m
for i, p in enumerate(hound.PIECES):
    if p["mat"] == "chrome":  # thin rods catch stray pixels
        a = piece == i
        col[a] = .3 * col[a] + .7 * np.percentile(col[a], 65, axis=0)
        rel[a] = 0  # sheet noise as bumps sparkles on polished metal
    elif p["name"].startswith(cfg("PLAIN", ("\0",))):
        a = np.flatnonzero(piece == i)
        mid = np.percentile(col[a], 55, axis=0)
        col[a] = mid + np.clip(col[a] - mid, -.16, .12) * .4
        rel[a] *= .4
    elif p["mat"] == "lampG":
        col[piece == i] = DEF["lampG"]

if cfg("DELIGHT", 0):
    # These sheets still hold painted light: pull the slow brightness change of each shape to its middle value.
    lum = col @ np.array([.3, .59, .11])
    red = (col[:, 0] - col[:, 1]) / np.maximum(col[:, 0], .05) > .33
    for i in range(len(hound.PIECES)):
        for side in (True, False):
            a = np.flatnonzero((piece == i) & (red == side))
            if len(a) < 1500:
                continue
            cell, inv = np.unique(np.floor(pos[a] / .07).astype(int), axis=0, return_inverse=True)
            inv = inv.ravel(); n = np.bincount(inv)
            mean = np.bincount(inv, lum[a]) / n
            mid = np.stack([np.bincount(inv, pos[a][:, k]) / n for k in range(3)], 1)
            k = min(24, len(cell))
            d1, j1 = cKDTree(mid).query(pos[a], k=k, workers=4)
            w1 = np.exp(-(d1.reshape(len(a), k) / .11)**2) * n[j1.reshape(len(a), k)] + 1e-9
            slow = (w1 * mean[j1.reshape(len(a), k)]).sum(1) / w1.sum(1)
            col[a] *= np.clip((np.percentile(slow, 65) / np.maximum(slow, .03))**cfg("DELIGHT", 0), .75, 1.5)[:, None]

index = {(p["part"], p["name"]): i for i, p in enumerate(hound.PIECES)}
for (part, name), i in index.items():
    o = index.get((part, cfg("TWIN", {}).get(name)))
    if o is None:
        continue
    # The sheets never show the inner side well, so it repeats its outer twin.
    a, b = np.flatnonzero(piece == i), np.flatnonzero(piece == o)
    flat = lambda s, sign: np.column_stack([pos[s][:, 1:], sign * (pos[s][:, 0] - pos[s][:, 0].mean())])
    j1 = cKDTree(flat(b, 1)).query(flat(a, -1), workers=4)[1]
    col[a], rel[a] = col[b][j1], rel[b][j1]
for (part, name), src in cfg("BLIND", {}).items():
    a, b = np.flatnonzero(piece == index[part, name]), np.flatnonzero((piece == index[part, src]) & (np.abs(ln[:, 0]) < .3))
    pa, pb = pos[a], pos[b]
    mid, lo_x, w = pb.mean(0), pb[:, 0].min(), np.ptp(pb[:, 0]) * .9
    norm = lambda q: q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-6)
    u = np.abs((pa[:, 0] - lo_x) % (2 * w) - w)
    j1 = cKDTree(np.column_stack([pb[:, 0] - lo_x, norm(pb[:, 1:] - mid[1:]) * .25])).query(np.column_stack([u, norm(pa[:, 1:] - mid[1:]) * .25]), workers=4)[1]
    col[a], rel[a] = col[b][j1], rel[b][j1]
if cfg("BLIND", None):
    rel[np.isin(piece, [i for i, p in enumerate(hound.PIECES) if p["mat"] == "bone"])] *= .5
np.savez(work / "stage3.npz", col=col.astype("f4"), rel=rel.astype("f4"), solid=solid)
