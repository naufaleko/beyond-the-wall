"""Faceted shape helpers. A mesh is (vertices, faces, cut) where cut marks the vertices of a lengthwise UV seam."""
import numpy as np


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def strip(rows, closed=True, cap0=True, cap1=True):
    """Join rows of points. A row with one point is a tip. Open rows make half bodies that get mirrored."""
    v, f, cut, idx = [], [], [], []
    for r in rows:
        r = [tuple(map(float, p)) for p in r]
        idx.append(list(range(len(v), len(v) + len(r))))
        v += r
        cut += [True] + [False] * (len(r) - 1)
    for a, b in zip(idx, idx[1:]):
        n = max(len(a), len(b))
        for j in range(n if closed else n - 1):
            k = (j + 1) % n
            if len(a) == 1:
                f.append([a[0], b[j], b[k]])
            elif len(b) == 1:
                f.append([a[j], a[k], b[0]])
            else:
                f.append([a[j], a[k], b[k], b[j]])
    if cap0 and len(idx[0]) > 2:
        f.append(idx[0][::-1])
    if cap1 and len(idx[-1]) > 2:
        f.append(idx[-1])
    return np.array(v), f, np.array(cut) & closed


def at_y(y, pts):
    return [(x, y, z) for x, z in pts]


def octagon(c, hx, hy, z_front=0.0, z_rear=0.0):
    """Eight points around an upright axis; z_front and z_rear tilt the ring."""
    out = []
    for a, b in ((-.24, 1), (.24, 1), (1, .24), (1, -.24), (.24, -1), (-.24, -1), (-1, -.24), (-1, .24)):
        t = (b + 1) / 2
        out.append((c[0] + a * hx, c[1] + b * hy, c[2] + z_front * t + z_rear * (1 - t)))
    return out


def rope(path, radii, sides=6, up=(0, 0, 1), caps=(True, True), spin=0.0):
    """Tube through points. A radius is a number or (side, up); radius 0 makes a tip."""
    p = [np.asarray(q, float) for q in path]
    rows = []
    for i, c in enumerate(p):
        r = radii[i] if hasattr(radii, "__len__") else radii
        if np.max(r) == 0:
            rows.append([c]); continue
        t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        s = unit(np.cross(t, up)); u = np.cross(s, t)
        rs, ru = (r, r) if np.isscalar(r) else r
        th = (np.arange(sides) + .5) / sides * 2 * np.pi + spin
        rows.append([c + s * rs * np.cos(a) + u * ru * np.sin(a) for a in th])
    return strip(rows, True, *caps)


def turned(center, axis, profile, sides=8, spin=0.0, ref=(0, 1, 0), caps=(True, True)):
    """Stacked polygons along an axis. profile: (radius, height). spin 0 puts a corner on ref."""
    c, z = np.asarray(center, float), unit(axis)
    a = unit(np.asarray(ref, float) - z * np.dot(ref, z)); b = np.cross(z, a)
    rows = []
    for r, h in profile:
        if r == 0:
            rows.append([c + z * h]); continue
        th = np.arange(sides) / sides * 2 * np.pi + spin
        rows.append([c + z * h + r * (a * np.cos(t) + b * np.sin(t)) for t in th])
    return strip(rows, True, *caps)


def solid(c):
    """Box from 8 corners: four around one face, then the opposite four."""
    return strip([c[:4], c[4:]])


def box(x, y, z):
    return solid([(x[0], y[0], z[0]), (x[1], y[0], z[0]), (x[1], y[1], z[0]), (x[0], y[1], z[0]),
                  (x[0], y[0], z[1]), (x[1], y[0], z[1]), (x[1], y[1], z[1]), (x[0], y[1], z[1])])


def side_box(x, yz):
    """Box seen from the side: four (y, z) corners, extruded between two x values."""
    return solid([(x[0], a, b) for a, b in yz] + [(x[1], a, b) for a, b in yz])


def bar(a, b, w, h, up=(1, 0, 0)):
    a, b = np.asarray(a, float), np.asarray(b, float)
    z = unit(b - a); y = unit(np.cross(z, up)); x = np.cross(y, z)
    ring = lambda p: [p + x * i * w / 2 + y * j * h / 2 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    return solid(ring(a) + ring(b))


def plate(rows, offset, rim=True):
    """Sheet with thickness. rows: outer points; offset: vector from the outer to the inner side."""
    n = len(rows[0]); out = [tuple(map(float, p)) for r in rows for p in r]
    off = np.asarray(offset, float)
    inn = [tuple(np.asarray(p) + (off if off.ndim == 1 else off[i // n])) for i, p in enumerate(out)]
    k, f = len(out), []
    for i in range(len(rows) - 1):
        for j in range(n - 1):
            q = [i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1]
            f += [q, [a + k for a in q[::-1]]]
    m = len(rows)
    edge = [i * n for i in range(m)] + [(m - 1) * n + j for j in range(1, n)] + [i * n + n - 1 for i in range(m - 2, -1, -1)] + list(range(n - 2, 0, -1))
    if rim:
        f += [[b, a, a + k, b + k] for a, b in zip(edge, edge[1:] + edge[:1])]
    return np.array(out + inn), f, np.zeros(2 * k, bool)
