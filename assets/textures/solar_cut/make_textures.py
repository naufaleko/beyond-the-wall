"""Greyscale-alpha textures for the beams of SolarCutVfx. Both tile along the blade's path (image y after the turn); the left edge is the blade tip side."""
import os

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 512, 256
rng = np.random.default_rng(7)


def noise(sx: float, sy: float) -> np.ndarray:
    """Smooth noise, wrapped along x so neighbouring beams join without a seam."""
    n = np.tile(rng.standard_normal((H, W)), (1, 3))
    n = cv2.GaussianBlur(n, (0, 0), sigmaX=sx, sigmaY=sy)[:, W : 2 * W]
    return (n - n.min()) / (n.max() - n.min())


def save(name: str, alpha: np.ndarray, heat: np.ndarray):
    a = np.clip(alpha, 0, 1)
    v = (255 * np.clip(heat, 0, 1)).astype(np.uint8)
    # A Beam runs along the image's y axis, so the picture is turned on its side
    cv2.imwrite(os.path.join(HERE, name), np.dstack([v, v, v, (255 * a).astype(np.uint8)]).transpose(1, 0, 2))


y = np.linspace(0, 1, H)[:, None]
# Flame: hot at the tip side, torn into streaks toward the hand
streaks = 0.55 * noise(70, 2.2) + 0.45 * noise(38, 5)
streaks = np.clip((streaks - 0.34) / 0.34, 0, 1)
body = np.exp(-((y - 0.10) / 0.055) ** 2) + np.exp(-np.maximum(y - 0.08, 0) / 0.34) * (0.35 + 0.85 * streaks)
edge = np.clip(y / 0.07, 0, 1) * np.clip((1 - y) / 0.25, 0, 1)
save("solar_flame.png", body * edge, 0.72 + 0.28 * np.exp(-y / 0.2) * np.ones((1, W)))
# Glow: soft on both sides
save("solar_glow.png", (0.35 * np.exp(-((y - 0.5) / 0.20) ** 2) + 0.65 * np.exp(-((y - 0.5) / 0.07) ** 2)) * np.clip(np.minimum(y, 1 - y) / 0.06, 0, 1) * np.ones((1, W)), np.ones((H, W)))

# Spark: a needle with a hot head, along the image's x axis, which VelocityParallel turns into the flight direction
n = 256
v, u = np.mgrid[0:n, 0:n] / (n - 1.0)
along = np.clip((v - 0.04) / 0.10, 0, 1) * np.clip((0.98 - v) / 0.80, 0, 1) ** 1.3
half = 0.012 + 0.030 * np.clip((1 - v), 0, 1)
needle = np.exp(-(((u - 0.5) / half) ** 2)) + 0.30 * np.exp(-(((u - 0.5) / (half * 3.2)) ** 2))
a = (255 * np.clip(needle * along, 0, 1)).astype(np.uint8)
white = np.full_like(a, 255)
cv2.imwrite(os.path.join(HERE, "solar_spark.png"), np.dstack([white, white, white, a]).transpose(1, 0, 2)[:, ::-1])
