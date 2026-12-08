"""Small low-poly geometry kit for Axe Through's meshes.

Everything is built as triangle soups and written as flat-shaded OBJ (one
normal per face), which gives the faceted, painted look of the trailer.
Units are Roblox studs; +Y is up.
"""
from __future__ import annotations

import math
import random
from dataclasses import dataclass, field

import numpy as np
from scipy.spatial import ConvexHull


@dataclass
class Mesh:
    v: list = field(default_factory=list)  # [x, y, z]
    f: list = field(default_factory=list)  # (a, b, c) indices, counter-clockwise from outside

    def add(self, other: "Mesh") -> "Mesh":
        base = len(self.v)
        self.v.extend([list(p) for p in other.v])
        self.f.extend([(a + base, b + base, c + base) for a, b, c in other.f])
        return self

    def copy(self) -> "Mesh":
        return Mesh([list(p) for p in self.v], list(self.f))

    # transforms (return self for chaining)
    def apply(self, m: np.ndarray) -> "Mesh":
        pts = np.array(self.v, dtype=float)
        if len(pts):
            pts = pts @ m[:3, :3].T + m[:3, 3]
            self.v = pts.tolist()
        return self

    def translate(self, x=0.0, y=0.0, z=0.0) -> "Mesh":
        return self.apply(T(x, y, z))

    def scale(self, sx, sy=None, sz=None) -> "Mesh":
        sy = sx if sy is None else sy
        sz = sx if sz is None else sz
        return self.apply(S(sx, sy, sz))

    def rotate(self, rx=0.0, ry=0.0, rz=0.0) -> "Mesh":
        return self.apply(Rz(rz) @ Ry(ry) @ Rx(rx))

    def jitter(self, amount: float, rng: random.Random) -> "Mesh":
        # move shared vertices consistently so the surface stays closed
        seen = {}
        for i, p in enumerate(self.v):
            key = tuple(round(c, 4) for c in p)
            if key not in seen:
                seen[key] = [rng.uniform(-amount, amount) for _ in range(3)]
            d = seen[key]
            self.v[i] = [p[0] + d[0], p[1] + d[1], p[2] + d[2]]
        return self

    def bounds(self):
        pts = np.array(self.v)
        return pts.min(axis=0), pts.max(axis=0)

    def tri_count(self) -> int:
        return len(self.f)


# --- matrices -------------------------------------------------------------
def T(x, y, z):
    m = np.eye(4)
    m[:3, 3] = [x, y, z]
    return m


def S(x, y, z):
    return np.diag([x, y, z, 1.0])


def Rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0, 0], [0, c, -s, 0], [0, s, c, 0], [0, 0, 0, 1]], dtype=float)


def Ry(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1]], dtype=float)


def Rz(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0, 0], [s, c, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]], dtype=float)


# --- primitives -----------------------------------------------------------
def hull(points) -> Mesh:
    """Convex hull of points, faces oriented outward."""
    pts = np.array(points, dtype=float)
    h = ConvexHull(pts)
    centre = pts[h.vertices].mean(axis=0)
    m = Mesh()
    index = {}
    for vi in h.vertices:
        index[vi] = len(m.v)
        m.v.append(pts[vi].tolist())
    for simplex in h.simplices:
        a, b, c = simplex
        pa, pb, pc = pts[a], pts[b], pts[c]
        n = np.cross(pb - pa, pc - pa)
        if np.dot(n, pa - centre) < 0:
            b, c = c, b
        m.f.append((index[a], index[b], index[c]))
    return m


def blob(rx: float, ry: float, rz: float, n: int, rng: random.Random, rough: float = 0.12) -> Mesh:
    """Faceted rounded lump: hull of n points on a jittered ellipsoid."""
    pts = []
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(n):
        y = 1 - (i + 0.5) / n * 2
        r = math.sqrt(max(0.0, 1 - y * y))
        a = i * golden + rng.uniform(-0.2, 0.2)
        k = 1 + rng.uniform(-rough, rough)
        pts.append([math.cos(a) * r * rx * k, y * ry * k, math.sin(a) * r * rz * k])
    return hull(pts)


def dome(r: float, h: float, sides: int, rings: int, rng: random.Random, rough: float = 0.08) -> Mesh:
    """Faceted half-dome (flat bottom), like a hedge top or a canopy tier."""
    pts = [[0, h * (1 + rng.uniform(-rough, rough)), 0]]
    for j in range(rings + 1):
        t = j / (rings + 1)
        phi = t * math.pi / 2
        y = h * math.cos(phi)
        rr = r * math.sin(phi)
        if j == 0:
            continue
        for i in range(sides):
            a = (i + 0.5 * (j % 2)) / sides * math.tau
            k = 1 + rng.uniform(-rough, rough)
            pts.append([math.cos(a) * rr * k, y, math.sin(a) * rr * k])
    for i in range(sides):
        a = i / sides * math.tau
        pts.append([math.cos(a) * r, 0, math.sin(a) * r])
    return hull(pts)


def cylinder(sides: int, r0: float, r1: float, h: float, y0: float = 0.0) -> Mesh:
    pts = []
    for i in range(sides):
        a = i / sides * math.tau
        pts.append([math.cos(a) * r0, y0, math.sin(a) * r0])
        pts.append([math.cos(a) * r1, y0 + h, math.sin(a) * r1])
    return hull(pts)


def cone(sides: int, r: float, h: float, y0: float = 0.0) -> Mesh:
    pts = [[0, y0 + h, 0]]
    for i in range(sides):
        a = i / sides * math.tau
        pts.append([math.cos(a) * r, y0, math.sin(a) * r])
    return hull(pts)


def bevel_box(sx: float, sy: float, sz: float, b: float) -> Mesh:
    """Box with chamfered edges and corners (hull of inset corner points)."""
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    pts = []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                pts.append([x * (hx - b), y * hy, z * (hz - b)])
                pts.append([x * hx, y * (hy - b), z * (hz - b)])
                pts.append([x * (hx - b), y * (hy - b), z * hz])
    return hull(pts)


def leaf(length: float, width: float, thick: float, bend: float, segs: int = 4) -> Mesh:
    """Tapered faceted blade along +Y, bending toward +Z (diamond cross-section)."""
    m = Mesh()
    rings = []
    for i in range(segs + 1):
        t = i / segs
        y = t * length
        z = bend * t * t
        w = width * math.sin(math.pi * min(1.0, 0.15 + t * 0.95)) * (1 - t * 0.85)
        th = thick * (1 - t)
        ring = [[-w / 2, y, z], [0, y, z + th / 2], [w / 2, y, z], [0, y, z - th / 2]]
        rings.append(ring)
    for ring in rings:
        m.v.extend(ring)
    tip = len(m.v)
    m.v.append([0, length * 1.04, bend * 1.08])
    for i in range(segs):
        a0, b0 = i * 4, (i + 1) * 4
        for k in range(4):
            k2 = (k + 1) % 4
            m.f.append((a0 + k, b0 + k, b0 + k2))
            m.f.append((a0 + k, b0 + k2, a0 + k2))
    last = segs * 4
    for k in range(4):
        m.f.append((last + k, tip, last + (k + 1) % 4))
    # bottom cap
    m.f.append((0, 2, 1))
    m.f.append((0, 3, 2))
    return fix_winding(m)


def loft(rings: list, cap_start: bool = True, cap_end: bool = True) -> Mesh:
    """Connect rings (each a list of N points, same order) into a closed tube."""
    m = Mesh()
    n = len(rings[0])
    for ring in rings:
        m.v.extend([list(p) for p in ring])
    for i in range(len(rings) - 1):
        a0, b0 = i * n, (i + 1) * n
        for k in range(n):
            k2 = (k + 1) % n
            m.f.append((a0 + k, b0 + k, b0 + k2))
            m.f.append((a0 + k, b0 + k2, a0 + k2))
    if cap_start:
        c = len(m.v)
        m.v.append(np.mean(rings[0], axis=0).tolist())
        for k in range(n):
            m.f.append((c, (k + 1) % n, k))
    if cap_end:
        c = len(m.v)
        m.v.append(np.mean(rings[-1], axis=0).tolist())
        base = (len(rings) - 1) * n
        for k in range(n):
            m.f.append((c, base + k, base + (k + 1) % n))
    return fix_winding(m)


def fix_winding(m: Mesh) -> Mesh:
    """Make faces point away from the mesh centroid when the volume is negative."""
    pts = np.array(m.v)
    vol = 0.0
    for a, b, c in m.f:
        vol += np.dot(pts[a], np.cross(pts[b], pts[c]))
    if vol < 0:
        m.f = [(a, c, b) for a, b, c in m.f]
    return m


def slab(fn, nu: int, nt: int, thick) -> Mesh:
    """Closed slab from a 2D parametric sheet fn(u, t) -> (x, y), with
    thickness thick(u) (half-thickness on each side of z = 0)."""
    m = Mesh()
    grid = [[fn(i / nu, j / nt) for j in range(nt + 1)] for i in range(nu + 1)]
    idx = {}
    for side in (1, -1):
        for i in range(nu + 1):
            h = thick(i / nu) * side
            for j in range(nt + 1):
                x, y = grid[i][j]
                idx[(side, i, j)] = len(m.v)
                m.v.append([x, y, h])
    def quad(a, b, c, d):
        m.f.append((a, b, c))
        m.f.append((a, c, d))
    for i in range(nu):
        for j in range(nt):
            f = [idx[(1, i, j)], idx[(1, i + 1, j)], idx[(1, i + 1, j + 1)], idx[(1, i, j + 1)]]
            quad(*f)
            b = [idx[(-1, i, j)], idx[(-1, i, j + 1)], idx[(-1, i + 1, j + 1)], idx[(-1, i + 1, j)]]
            quad(*b)
    # border walls
    border = [(i, 0) for i in range(nu + 1)] + [(nu, j) for j in range(1, nt + 1)] + \
             [(i, nt) for i in range(nu - 1, -1, -1)] + [(0, j) for j in range(nt - 1, 0, -1)]
    for k in range(len(border)):
        a, b = border[k], border[(k + 1) % len(border)]
        quad(idx[(1, *a)], idx[(-1, *a)], idx[(-1, *b)], idx[(1, *b)])
    return fix_winding_faces(m)


def fix_winding_faces(m: Mesh) -> Mesh:
    """Per-face fix for thin slabs: flip faces whose normal points toward the slab's mid-plane."""
    pts = np.array(m.v)
    centre = pts.mean(axis=0)
    out = []
    for a, b, c in m.f:
        n = np.cross(pts[b] - pts[a], pts[c] - pts[a])
        fc = (pts[a] + pts[b] + pts[c]) / 3
        # front/back faces: compare with z; walls: compare with centre in xy
        if abs(n[2]) > 0.5 * np.linalg.norm(n):
            ok = n[2] * fc[2] >= 0
        else:
            d = fc - centre
            ok = n[0] * d[0] + n[1] * d[1] >= 0
        out.append((a, b, c) if ok else (a, c, b))
    m.f = out
    return m


# --- output ---------------------------------------------------------------
def write_obj(m: Mesh, path: str, name: str) -> None:
    """Flat-shaded OBJ: every face gets its own normal."""
    pts = np.array(m.v, dtype=float)
    lines = [f"# Axe Through mesh: {name}", f"o {name}"]
    for p in pts:
        lines.append(f"v {p[0]:.4f} {p[1]:.4f} {p[2]:.4f}")
    normals = []
    for a, b, c in m.f:
        n = np.cross(pts[b] - pts[a], pts[c] - pts[a])
        ln = np.linalg.norm(n)
        n = n / ln if ln > 1e-9 else np.array([0, 1, 0])
        normals.append(n)
        lines.append(f"vn {n[0]:.4f} {n[1]:.4f} {n[2]:.4f}")
    lines.append("s off")
    for i, (a, b, c) in enumerate(m.f):
        lines.append(f"f {a + 1}//{i + 1} {b + 1}//{i + 1} {c + 1}//{i + 1}")
    with open(path, "w") as fh:
        fh.write("\n".join(lines) + "\n")
