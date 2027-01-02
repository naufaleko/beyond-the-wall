"""Draw a stud ruler over one sheet view. Args: work, sheet key, view (0 front, 1 side, 2 back), png, width [a0 a1 z0 z1]."""
import json
import sys
from pathlib import Path

import cv2
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent)); sys.dont_write_bytecode = True
from species import NAME, cfg  # noqa: E402

work, key, view, png, width, *area = sys.argv[1:]
MON = Path(__file__).resolve().parent.parent
L = json.loads((Path(work) / "cameras.json").read_text())[key]
v = L["views"][int(view)]
pic = cv2.imread(str(next((MON / f"nano_banana_results/{NAME}").glob(f"*{key}*"))))
R, t, A = np.array(v["R"]), np.array(v["t"]), np.array(v["pix"])


def px(p):
    q = R @ p + t
    return A @ [L["k"] * q[0] + L["off"][0], -L["k"] * q[2] + L["off"][1], 1]


axis = 1 if view == "1" else 0
world = lambda a, z: px(np.array([a, 0, z]) if axis == 0 else np.array([0, a, z]))
inv = np.linalg.inv(np.column_stack([world(1, 0) - world(0, 0), world(0, 1) - world(0, 0)]))
if area:
    a0, a1, z0, z1 = map(float, area)
else:
    c = np.array([inv @ (np.array(q) - world(0, 0)) for q in ((v["box"][0], v["box"][1]), (v["box"][2], v["box"][3]))])
    (a0, a1), (z0, z1) = np.sort(c[:, 0]), np.sort(c[:, 1])
p, q = world(a0, z0), world(a1, z1)
lo, hi = np.minimum(p, q), np.maximum(p, q)
s = float(width) / (hi - lo)[0]
M = np.float32([[s, 0, -lo[0] * s], [0, s, -lo[1] * s]])
im = cv2.warpAffine(pic, M, (int(width), int((hi - lo)[1] * s)), flags=cv2.INTER_CUBIC)
over = im.copy()
at = lambda a, z: tuple(int(k) for k in M @ [*world(a, z), 1])
step = .1 if a1 - a0 < 3.2 else .2
for n in range(int(np.ceil(a0 / step)), int(a1 / step) + 1):
    cv2.line(over, at(n * step, z0), at(n * step, z1), (255, 255, 0) if n % 5 == 0 else (230, 230, 230), 1)
for n in range(int(np.ceil(z0 / step)), int(z1 / step) + 1):
    cv2.line(over, at(a0, n * step), at(a1, n * step), (255, 255, 0) if n % 5 == 0 else (230, 230, 230), 1)
im = cv2.addWeighted(over, .55, im, .45, 0)
for n in range(int(np.ceil(a0 / step)), int(a1 / step) + 1):
    x = at(n * step, z1)[0]; cv2.putText(im, f"{n * step:.1f}", (x - 14, 13), 0, .42, (0, 255, 255), 1, cv2.LINE_AA)
for n in range(int(np.ceil(z0 / step)), int(z1 / step) + 1):
    y = at(a0, n * step)[1]; cv2.putText(im, f"{n * step:.1f}", (2, y + 4), 0, .42, (0, 255, 255), 1, cv2.LINE_AA)
cv2.imwrite(png, im)
