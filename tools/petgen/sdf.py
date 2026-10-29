"""Kleine SDF-Bibliothek (Signed Distance Fields) fuer weiche, runde Modelle.

Jede Form hat
  f(P)  -> Abstand (negativ = innen) fuer ein Punkt-Array P der Form (N, 3)
  bb    -> (min, max) Begrenzungsbox als numpy-Arrays
Formen lassen sich glatt verbinden (union mit k), abziehen und drehen.
Koordinaten: Y nach oben, -Z = vorne (wie in Roblox).
"""
import numpy as np


def _rot(deg):
    """Rotationsmatrix aus Euler-Winkeln (Grad, Reihenfolge X, Y, Z)."""
    if deg is None:
        return None
    x, y, z = np.radians(deg)
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return rz @ ry @ rx


class Shape:
    def __init__(self, f, lo, hi):
        self.f = f
        self.bb = (np.array(lo, float), np.array(hi, float))

    # glatte Vereinigung
    def __or__(self, other):
        return union(self, other)

    def __sub__(self, other):
        return subtract(self, other)


def _local(P, c, R):
    Q = P - np.asarray(c, float)
    if R is not None:
        Q = Q @ R  # inverse Drehung (R orthogonal: R^T, als Zeilenvektoren Q @ R)
    return Q


def _bbox(c, extent, R):
    """Box fuer eine lokale Ausdehnung extent (halbe Kanten), gedreht."""
    e = np.asarray(extent, float)
    if R is not None:
        e = np.abs(R) @ e
    c = np.asarray(c, float)
    return c - e, c + e


def sphere(c, r):
    c = np.asarray(c, float)
    return Shape(lambda P: np.linalg.norm(P - c, axis=1) - r, c - r, c + r)


def ellipsoid(c, rx, ry, rz, rot=None):
    R = _rot(rot)
    r = np.array([rx, ry, rz], float)

    def f(P):
        Q = _local(P, c, R)
        k0 = np.linalg.norm(Q / r, axis=1)
        k1 = np.linalg.norm(Q / (r * r), axis=1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)
    lo, hi = _bbox(c, r, R)
    return Shape(f, lo, hi)


def capsule(a, b, r):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    L = max(ab @ ab, 1e-9)

    def f(P):
        t = np.clip(((P - a) @ ab) / L, 0, 1)
        return np.linalg.norm(P - (a + t[:, None] * ab), axis=1) - r
    return Shape(f, np.minimum(a, b) - r, np.maximum(a, b) + r)


def cone(a, b, ra, rb):
    """Abgerundeter Kegelstumpf von a (Radius ra) nach b (Radius rb)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    L = np.linalg.norm(ab)
    axis = ab / max(L, 1e-9)

    def f(P):
        AP = P - a
        h = AP @ axis
        q = np.linalg.norm(AP - h[:, None] * axis, axis=1)
        # Naeherung: Radius entlang der Achse interpoliert, an den Enden Kugeln
        t = np.clip(h / max(L, 1e-9), 0, 1)
        rad = ra + (rb - ra) * t
        side = q - rad
        below = np.where(h < 0, np.sqrt(q * q + h * h) - ra, -1e9)
        above = np.where(h > L, np.sqrt(q * q + (h - L) ** 2) - rb, -1e9)
        inside_len = np.where((h >= 0) & (h <= L), side, -1e9)
        d = np.maximum(np.maximum(below, above), inside_len)
        return d * 0.9
    m = max(ra, rb)
    return Shape(f, np.minimum(a, b) - m, np.maximum(a, b) + m)


def rbox(c, hx, hy, hz, r=0.05, rot=None):
    R = _rot(rot)
    h = np.array([hx, hy, hz], float) - r

    def f(P):
        Q = np.abs(_local(P, c, R)) - h
        return np.linalg.norm(np.maximum(Q, 0), axis=1) + np.minimum(Q.max(axis=1), 0) - r
    lo, hi = _bbox(c, h + r, R)
    return Shape(f, lo, hi)


def cylinder(c, radius, half_height, r=0.04, rot=None):
    """Zylinder entlang der lokalen Y-Achse mit abgerundeten Kanten."""
    R = _rot(rot)

    def f(P):
        Q = _local(P, c, R)
        d = np.stack([np.sqrt(Q[:, 0] ** 2 + Q[:, 2] ** 2) - (radius - r), np.abs(Q[:, 1]) - (half_height - r)], axis=1)
        return np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(axis=1), 0) - r
    lo, hi = _bbox(c, [radius, half_height, radius], R)
    return Shape(f, lo, hi)


def torus(c, big, small, rot=None):
    """Ring in der lokalen XZ-Ebene."""
    R = _rot(rot)

    def f(P):
        Q = _local(P, c, R)
        q = np.sqrt(Q[:, 0] ** 2 + Q[:, 2] ** 2) - big
        return np.sqrt(q * q + Q[:, 1] ** 2) - small
    lo, hi = _bbox(c, [big + small, small, big + small], R)
    return Shape(f, lo, hi)


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def union(*shapes, k=0.0):
    shapes = [s for s in shapes if s is not None]

    def f(P):
        d = shapes[0].f(P)
        for s in shapes[1:]:
            d = smin(d, s.f(P), k)
        return d
    lo = np.min([s.bb[0] for s in shapes], axis=0)
    hi = np.max([s.bb[1] for s in shapes], axis=0)
    return Shape(f, lo, hi)


def subtract(a, b, k=0.0):
    def f(P):
        da, db = a.f(P), b.f(P)
        if k <= 0:
            return np.maximum(da, -db)
        h = np.clip(0.5 - 0.5 * (da + db) / k, 0, 1)
        return da * (1 - h) - db * h + k * h * (1 - h)
    return Shape(f, a.bb[0], a.bb[1])


def intersect(a, b):
    return Shape(lambda P: np.maximum(a.f(P), b.f(P)), np.maximum(a.bb[0], b.bb[0]), np.minimum(a.bb[1], b.bb[1]))


def mirror_x(shape_fn):
    """Erzeugt eine Form fuer links (-x) und rechts (+x): shape_fn(side) mit side = -1/1."""
    return union(shape_fn(-1), shape_fn(1))
