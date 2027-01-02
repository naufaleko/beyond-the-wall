"""Stage 2: for every texel of the light model find the matching point on the detailed shape."""
import sys
from pathlib import Path

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.dont_write_bytecode = True
from species import NAME, cfg, model as hound  # noqa: E402

work, SIZE = Path(sys.argv[sys.argv.index("--") + 1]), 2048
d = np.load(work / "stage1.npz")
keep = {k: [] for k in ("px", "piece", "pos", "nor", "ln", "lt", "sg", "gap")}
REACH = .12
missed = 0
for i, p in enumerate(hound.PIECES):
    uv, co = d[f"{i}_ltri_uv"] * SIZE, d[f"{i}_ltri_co"]
    no, tan, sgn = d[f"{i}_ltri_no"], d[f"{i}_ltri_tan"], d[f"{i}_ltri_sgn"]
    px, P, N, T, G = [], [], [], [], []
    for a, c, n, t, g in zip(uv, co, no, tan, sgn):
        x0, y0 = np.maximum(np.floor(a.min(0) - 1).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(a.max(0) + 1).astype(int), SIZE - 1)
        xx, yy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        q = np.stack([xx.ravel() + .5, yy.ravel() + .5], 1) - a[0]
        e1, e2 = a[1] - a[0], a[2] - a[0]
        det = e1[0] * e2[1] - e1[1] * e2[0]
        if abs(det) < 1e-9:
            continue
        b = (q[:, 0] * e2[1] - q[:, 1] * e2[0]) / det
        c2 = (e1[0] * q[:, 1] - e1[1] * q[:, 0]) / det
        w = np.stack([1 - b - c2, b, c2], 1)
        m = (w > -1e-6).all(1)
        w = w[m]
        px.append(yy.ravel()[m] * SIZE + xx.ravel()[m])
        P.append(w @ c); N.append(w @ n); T.append(w @ t); G.append(np.full(m.sum(), g[0]))
    if not px:
        continue
    px, first = np.unique(np.concatenate(px), return_index=True)
    P, N, T, G = (np.concatenate(k)[first] for k in (P, N, T, G))
    ok = np.linalg.norm(N, axis=1) > 1e-4
    ok &= np.isfinite(N).all(1) & np.isfinite(T).all(1)
    px, P, N, T, G = px[ok], P[ok], N[ok], T[ok], G[ok]
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    hv, ht, hn = d[f"{i}_co"], d[f"{i}_tri"], d[f"{i}_no"]
    tree = BVHTree.FromPolygons(hv.tolist(), ht.tolist(), all_triangles=True)
    H, I = np.empty((len(px), 3)), np.empty(len(px), int)
    for k, (o, n) in enumerate(zip((P + N * REACH).tolist(), (-N).tolist())):
        loc, _, idx, _ = tree.ray_cast(Vector(o), Vector(n), REACH * 2.4)
        if loc is None:
            loc, _, idx, _ = tree.find_nearest(Vector(o) + Vector(n) * REACH)
            missed += 1
        H[k], I[k] = loc, idx
    tri = ht[I]
    A, B, C = hv[tri[:, 0]].astype(float), hv[tri[:, 1]].astype(float), hv[tri[:, 2]].astype(float)
    v0, v1, v2 = B - A, C - A, H - A
    d00, d01, d11 = (v0 * v0).sum(1), (v0 * v1).sum(1), (v1 * v1).sum(1)
    d20, d21 = (v2 * v0).sum(1), (v2 * v1).sum(1)
    den = np.maximum(d00 * d11 - d01 * d01, 1e-20)
    b, c = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    w = np.clip(np.stack([1 - b - c, b, c], 1), 0, 1)[..., None]
    nor = (hn[tri] * w).sum(1)
    for key, val in dict(px=px.astype("i4"), piece=np.full(len(px), i, "i2"), pos=H.astype("f4"), nor=nor.astype("f4"),
                         ln=N.astype("f4"), lt=T.astype("f4"), sg=G.astype("f4"),
                         gap=((H - P) * N).sum(1).astype("f4")).items():
        keep[key].append(val)
np.savez(work / "stage2.npz", **{k: np.concatenate(v) for k, v in keep.items()})
n = sum(map(len, keep["px"]))
print("S texels", n, "fill", round(n / SIZE**2, 3), "missed", missed)
