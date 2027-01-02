"""Put sheet views and matching model renders next to each other. Args: work folder, mode, sheet keys..."""
import json
import sys
from pathlib import Path

import cv2
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent)); sys.dont_write_bytecode = True
from species import NAME, cfg  # noqa: E402

work, mode, *keys = sys.argv[1:]
MON = Path(__file__).resolve().parent.parent
cams = json.loads((Path(work) / "cameras.json").read_text())
for key, L in cams.items():
    if keys and key[:2] not in keys:
        continue
    pic = cv2.imread(str(next((MON / f"nano_banana_results/{NAME}").glob(f"*{key}*"))))
    ren = cv2.imread(f"{work}/s_{mode}_{key}.png")
    top, bot, mixd = [], [], []
    for v in L["views"]:
        x0, y0, x1, y1 = v["box"]
        x0, x1 = max(x0 - 25, 0), min(x1 + 45, pic.shape[1]); y0, y1 = max(y0 - 110, 0), min(y1 + 60, pic.shape[0])
        r = cv2.warpAffine(ren, np.float32(v["pix"]), (pic.shape[1], pic.shape[0]), flags=cv2.INTER_AREA, borderValue=(128, 128, 128))[y0:y1, x0:x1]
        p = pic[y0:y1, x0:x1]
        e = cv2.dilate(cv2.Canny(cv2.GaussianBlur(r, (0, 0), 1.5), 25, 60), np.ones((2, 2)))
        m = p.copy(); m[e > 0] = (255, 255, 0)
        top.append(p); bot.append(r); mixd.append(m)
    h = max(i.shape[0] for i in top)
    row = lambda a: np.hstack([cv2.copyMakeBorder(i, 0, h - i.shape[0], 0, 0, cv2.BORDER_CONSTANT, value=(128, 128, 128)) for i in a])
    im = np.vstack([row(top), row(bot)] + ([row(mixd)] if mode == "clay" else []))
    s = min(1, 2000 / im.shape[1]); cv2.imwrite(f"{work}/cmp_{mode}_{key}.jpg", cv2.resize(im, None, fx=s, fy=s, interpolation=cv2.INTER_AREA))
