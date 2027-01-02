"""Stage 4 (system Python): write the final maps from the projected sheets. Args: work folder, output folder, texels per stud at 1024."""
import sys
from pathlib import Path

import cv2
import numpy as np
from scipy import ndimage

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.dont_write_bytecode = True
from species import NAME, cfg, model as hound  # noqa: E402

work, outdir = map(Path, sys.argv[1:3])
outdir.mkdir(parents=True, exist_ok=True)
S, OUT = 2048, (2048, 1024)
d = {k: v for k, v in np.load(work / "stage2.npz").items()}
e = np.load(work / "stage3.npz")
col, height = e["col"].astype(float), e["rel"].astype(float) * .75
piece, nor, ln = d["piece"].astype(int), d["nor"].astype(float), d["ln"].astype(float)
mat = np.array([p["mat"] for p in hound.PIECES])[piece]
ramp = lambda v, a, b: np.clip((v - a) / (b - a), 0, 1)
r, g, b = col.T
lum = col @ [.3, .59, .11]
sat = col.max(1) - col.min(1)

METAL = dict(dark=.25, grey=.25, plate2=.25, bonegrey=.1, servoC=.3, servoY=.25, chrome=.8, cable=.05, black=.1)
ROUGH = dict(muscle=.58, sac=.36, tendon=.55, dark=.6, grey=.66, plate2=.6, bone=.5, bonegrey=.6, cable=.6, black=.42, chrome=.34, cyan=.25, lampY=.25, servoC=.42, servoY=.45)
METAL.update(cfg("METAL", {})); ROUGH.update(cfg("ROUGH", {}))
metal = np.vectorize(lambda m: METAL.get(m, 0.0), otypes=[float])(mat)
rough = np.vectorize(lambda m: ROUGH.get(m, .55), otypes=[float])(mat)
hard = metal > .05
red = ramp(r - g, .05, .14)
metal *= 1 - red * .85  # rust and sinew are not metal
rough = np.clip(rough + hard * (red * .25 - ramp(lum, .5, .75) * .15) + (~hard) * (.5 - lum) * .12, .15, .95)

# Lights are found by colour, so the painted rings and lamps glow as well.
cy = ramp(np.minimum(g, b), .68, .86) * ramp(np.minimum(g, b) - r, .035, .10)
ye = ramp(r, .78, .92) * ramp(np.minimum(r, g) - b, .35, .55)
cy *= np.isin(mat, ("cyan", "servoC", "dark", "grey", "plate2"))
ye *= np.isin(mat, ("lampY", "dark", "grey", "plate2"))
names = np.array([p["part"] == "Tail" for p in hound.PIECES])[piece]
cy[names] = ye[names] = 0
cy[mat == "cyan"] = np.maximum(cy, ramp(g, .55, .8))[mat == "cyan"]
ring = (mat == "lampY") & np.array([p["name"] == "back_ring" for p in hound.PIECES])[piece]
ye[ring] = 0
glow = cy[:, None] * [.28, .88, .94] + ye[:, None] * [1.0, .68, .08]
if NAME == "RukoLurker":
    glow += (mat == "lampG")[:, None] * [.35, 1.0, .45]
    glow += ((mat == "sac") * ramp(lum, .35, .75) * .18)[:, None] * [.45, 1.0, .40]
    glow += ((mat == "tendon") * ramp(np.minimum(g, b) - r, .15, .35) * ramp(lum, .3, .6) * .30)[:, None] * [.10, .95, 1.0]
else:
    glow += ((mat == "sac") * ramp(lum, .45, .8) * .16)[:, None] * [1.0, .72, .08]


def img(v, fill=0.0):
    m = np.full((S * S,) + np.shape(v)[1:], fill, float)
    m[d["px"]] = v
    return m.reshape((S, S) + np.shape(v)[1:])


ID = img(piece.astype(float), -1)
mask = ID >= 0
H = img(height)
H = np.where(mask, ndimage.gaussian_filter(H, .9) / np.maximum(ndimage.gaussian_filter(mask * 1.0, .9), 1e-3), 0)
px = float(sys.argv[3]) * S / 1024
gx, gy = np.zeros((S, S)), np.zeros((S, S))
ok = (ID[:, 2:] == ID[:, :-2]) & (ID[:, 1:-1] == ID[:, 2:]); gx[:, 1:-1] = np.where(ok, (H[:, 2:] - H[:, :-2]) / 2, 0)
ok = (ID[2:] == ID[:-2]) & (ID[1:-1] == ID[2:]); gy[1:-1] = np.where(ok, (H[2:] - H[:-2]) / 2, 0)
T = d["lt"].astype(float); T -= ln * (T * ln).sum(1, keepdims=True); T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-6)
B = np.cross(ln, T) * d["sg"][:, None]
ts = np.stack([(nor * T).sum(1), (nor * B).sum(1), np.maximum((nor * ln).sum(1), .12)], 1)
ts /= np.linalg.norm(ts, axis=1, keepdims=True)
slope = lambda q: np.clip(q.ravel()[d["px"]] * px, -.7, .7)
ts[:, 0] -= slope(gx) * ts[:, 2]; ts[:, 1] -= slope(gy) * ts[:, 2]
ts /= np.linalg.norm(ts, axis=1, keepdims=True)
idx = ndimage.distance_transform_edt(~mask, return_distances=False, return_indices=True)


def save(name, v, gray=False, normal=False):
    full = img(v)[idx[0], idx[1]]
    for o in OUT:
        m = full.reshape(o, S // o, o, S // o, -1).mean((1, 3))
        if normal:
            m /= np.linalg.norm(m, axis=-1, keepdims=True); m = m * .5 + .5
        m = (np.clip(m, 0, 1) * 255 + .5).astype("u1")[::-1]
        cv2.imwrite(str(outdir / f"{NAME}_{name}{'_2K' if o == 2048 else ''}.png"), m[..., 0] if gray else m[..., ::-1], [cv2.IMWRITE_PNG_COMPRESSION, 9])


save("Albedo", np.clip(col, 0, 1)); save("Normal", ts, normal=True); save("Emissive", np.clip(glow, 0, 1))
# Roblox tints the glow itself and only reads a grey mask
save("EmissiveMask", np.repeat(np.clip(glow, 0, 1).max(1, keepdims=True), 3, 1))
save("Roughness", rough, True); save("Metalness", metal, True)
print("S painted", len(col), "nan", int(np.isnan(col).any() or np.isnan(ts).any()))
