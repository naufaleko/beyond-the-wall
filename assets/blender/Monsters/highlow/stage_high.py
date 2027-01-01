"""Push the sheet relief into the high version's vertices. Args: work folder, folder for the new stage1.npz."""
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

work, dest = map(Path, sys.argv[1:3])
dest.mkdir(parents=True, exist_ok=True)
geo = dict(np.load(work / "stage1.npz")); tab = np.load(work / "stage2.npz"); rel = np.load(work / "stage3.npz")["rel"] * .75
piece, pos = tab["piece"], tab["pos"]
for i in np.unique(piece):
    a = piece == i
    d, j = cKDTree(pos[a]).query(geo[f"{i}_co"], k=4, distance_upper_bound=.05, workers=4)
    r = np.append(rel[a], 0)[np.minimum(j, a.sum())].mean(1)
    geo[f"{i}_co"] = geo[f"{i}_co"] + geo[f"{i}_no"] * r[:, None].astype("f4")
np.savez(dest / "stage1.npz", **geo)
print("S displaced", len(np.unique(piece)), "max", float(np.abs(rel).max().round(3)))
