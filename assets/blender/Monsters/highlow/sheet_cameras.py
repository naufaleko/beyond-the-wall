"""Camera of every sheet view. Run in Blender to write the layout, then in system Python to fit the real pictures.

Blender: -P sheet_cameras.py -- <work>     Python: sheet_cameras.py <work>
"""
import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
MON = HERE.parent
SHEETS = ["00_full", "01_head", "02_torso", "03_front_limb", "04_hind_leg", "05_tail", "06_armor", "07_weakpoints"]


def layout(work):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(MON / "StalkerHound.glb"))
    pts = {o.name: np.array([o.matrix_world @ v.co for v in o.data.vertices]) for o in bpy.data.objects if o.type == "MESH"}
    order, names = [o.name for o in bpy.context.scene.objects if o.type == "MESH"], sorted(pts)
    group = {"00_full": order, "01_head": ["Head", "OpticVisor"], "02_torso": ["UpperTorso", "LowerTorso"],
             "03_front_limb": [n for n in names if n.startswith("FL_")], "04_hind_leg": [n for n in names if n.startswith("RL_")] + ["Comp_LeftLegTendon"],
             "05_tail": ["Tail"], "06_armor": ["Comp_LeftArmorPlate", "Comp_RightArmorPlate"], "07_weakpoints": ["Comp_SpineCore", "Comp_AcidSac"]}
    out = {}
    for key, parts in group.items():
        base = np.vstack([pts[n] for n in parts])
        ctr, size, x, views = base.mean(0), np.ptp(base, axis=0).max(), 0.0, []
        for i, yaw in enumerate((0, -90, 180, -38)):
            a = math.radians(yaw + 180)
            R = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
            if i == 3:
                t = math.radians(16)
                R = np.array([[1, 0, 0], [0, math.cos(t), -math.sin(t)], [0, math.sin(t), math.cos(t)]]) @ R
            p = (base - ctr) @ R.T
            shift = np.array([x - p[:, 0].min(), 0, -p[:, 2].min()])
            views.append([R, shift - R @ ctr, p.min(0) + shift, p.max(0) + shift])
            x += np.ptp(p[:, 0]) + .12 * size
        width, height = x - .12 * size, max(v[3][2] for v in views)
        fw, fh = width + .16 * size, height + .16 * size
        rx, ry = 2400, max(700, min(1600, int(2400 * fh / fw)))
        k = rx / max(fw, fh * rx / ry)
        # World point p: q = R p + t, then pixel = (k q.x + cx, -k q.z + cy); larger q.y is further away.
        out[key] = dict(parts=parts, res=[rx, ry], k=k, off=[rx / 2 - k * width / 2, ry / 2 + k * height / 2],
                        views=[dict(R=v[0].tolist(), t=v[1].tolist(), lo=v[2].tolist(), hi=v[3].tolist()) for v in views])
    (work / "layout.json").write_text(json.dumps(out))


def fit(work):
    import cv2
    lay = json.loads((work / "layout.json").read_text())
    for key in SHEETS:
        L = lay[key]
        ref = cv2.imread(str(MON / f"preview/nano_banana_refs/StalkerHound/StalkerHound_{key}.png"))
        pic = cv2.imread(str(next((MON / "nano_banana_results/StalkerHound").glob(f"*{key}*"))))
        s0 = pic.shape[1] / L["res"][0]
        ty = (pic.shape[0] - L["res"][1] * s0) / 2

        def feat(im, sigma):
            g = cv2.GaussianBlur(cv2.cvtColor(im, cv2.COLOR_BGR2LAB).astype("f4"), (0, 0), sigma)
            m = sum(cv2.Sobel(g[..., c], cv2.CV_32F, 1, 0)**2 + cv2.Sobel(g[..., c], cv2.CV_32F, 0, 1)**2 for c in range(3))
            return cv2.GaussianBlur(np.minimum(np.sqrt(m), 60), (0, 0), sigma)
        big = cv2.warpAffine(ref, np.float32([[s0, 0, 0], [0, s0, ty]]), (pic.shape[1], pic.shape[0]), borderValue=tuple(int(v) for v in ref[2, 2]))
        for n, v in enumerate(L["views"]):
            x0, x1 = (int((L["k"] * v[e][0] + L["off"][0]) * s0) for e in ("lo", "hi"))
            y1, y0 = (int((-L["k"] * v[e][2] + L["off"][1]) * s0 + ty) for e in ("lo", "hi"))
            m = 30
            x0, y0, x1, y1 = max(x0 - m, 0), max(y0 - m, 0), min(x1 + m, pic.shape[1]), min(y1 + m, pic.shape[0])
            A, score = np.float32([[1, 0, 0], [0, 1, 0]]), -1
            for sig in (8, 4, 2):
                try:
                    score, A = cv2.findTransformECC(feat(big[y0:y1, x0:x1], sig), feat(pic[y0:y1, x0:x1], sig), A, cv2.MOTION_AFFINE, (3, 300, 1e-6), None, 5)
                except cv2.error as e:
                    print("S ECC failed", key, n, sig)
            F = np.vstack([A, [0, 0, 1]])
            O = np.array([[1, 0, -x0], [0, 1, -y0], [0, 0, 1.0]])
            full = np.linalg.inv(O) @ F @ O @ np.array([[s0, 0, 0], [0, s0, ty], [0, 0, 1]])
            v["pix"] = full[:2].tolist()
            v["box"] = [x0, y0, x1, y1]
            print("S", key, n, "score", round(float(score), 3), "scale", np.round(np.diag(A), 3), "move", np.round(F[:2] @ [(x1 - x0) / 2, (y1 - y0) / 2, 1] - [(x1 - x0) / 2, (y1 - y0) / 2], 1))
    (work / "cameras.json").write_text(json.dumps(lay))


if __name__ == "__main__":
    if "--" in sys.argv:
        layout(Path(sys.argv[sys.argv.index("--") + 1]))
    else:
        fit(Path(sys.argv[1]))
