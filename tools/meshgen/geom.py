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
    """Convex hull of points, faces oriented outward. Points that lie on a hull
    edge (which would give zero-area slivers) are dropped and the hull redone."""
    pts = np.array(points, dtype=float)
    for _ in range(50):
        h = ConvexHull(pts)
        drop = set()
        for a, b, c in h.simplices:
            pa, pb, pc = pts[a], pts[b], pts[c]
            if np.linalg.norm(np.cross(pb - pa, pc - pa)) / 2 < 1e-6:
                # the middle point of the three is redundant
                for i, j, k in ((a, b, c), (b, c, a), (c, a, b)):
                    if np.dot(pts[j] - pts[i], pts[k] - pts[i]) < 0:
                        drop.add(i)
                        break
                else:
                    drop.add(a)
        if not drop:
            break
        pts = np.delete(pts, sorted(drop), axis=0)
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


def blob(rx: float, ry: float, rz: float, n: int, rng: random.Random, rough: float = 0.12,
         flat_bottom: float | None = None) -> Mesh:
    """Faceted rounded lump: hull of n points on a jittered ellipsoid.
    flat_bottom clamps points below -flat_bottom * ry (a flat underside)."""
    pts = []
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(n):
        y = 1 - (i + 0.5) / n * 2
        r = math.sqrt(max(0.0, 1 - y * y))
        a = i * golden + rng.uniform(-0.2, 0.2)
        k = 1 + rng.uniform(-rough, rough)
        py = y * ry * k
        if flat_bottom is not None:
            py = max(py, -flat_bottom * ry)
        pts.append([math.cos(a) * r * rx * k, py, math.sin(a) * r * rz * k])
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


def leaf(length: float, width: float, thick: float, bend: float, segs: int = 4, curl: float = 0.0) -> Mesh:
    """Tapered faceted blade along +Y, bending toward +Z (diamond cross-section,
    so the midrib catches the light). curl lifts the blade edges (a V-fold)."""
    rings = []
    for i in range(segs + 1):
        t = i / segs
        y = t * length
        z = bend * t * t
        w = width * math.sin(math.pi * min(1.0, 0.15 + t * 0.95)) * (1 - t * 0.85)
        w = max(w, width * 0.06)
        th = max(thick * (1 - t * 0.9), 0.012)
        ez = z + curl * w * 0.5
        rings.append([[-w / 2, y, ez], [0, y, z + th / 2], [w / 2, y, ez], [0, y, z - th / 2]])
    m = loft(rings, cap_start=True, cap_end=True)
    m.v[-1] = [0, length * 1.04, bend * 1.08]  # end-cap centre becomes the tip
    return fix_winding(m)


def loft(rings: list, cap_start: bool = True, cap_end: bool = True, fix: bool = True) -> Mesh:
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
            m.f.append((c, k, (k + 1) % n))
    if cap_end:
        c = len(m.v)
        m.v.append(np.mean(rings[-1], axis=0).tolist())
        base = (len(rings) - 1) * n
        for k in range(n):
            m.f.append((c, base + (k + 1) % n, base + k))
    return fix_winding(m) if fix else m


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
    thickness thick(u) or thick(u, t) (half-thickness on each side of z = 0)."""
    m = Mesh()
    grid = [[fn(i / nu, j / nt) for j in range(nt + 1)] for i in range(nu + 1)]
    idx = {}
    two = thick.__code__.co_argcount >= 2
    for side in (1, -1):
        for i in range(nu + 1):
            for j in range(nt + 1):
                h = (thick(i / nu, j / nt) if two else thick(i / nu)) * side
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
    # topology is consistent by construction; orient the whole slab by volume
    return fix_winding(m)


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


# --- v2 helpers -------------------------------------------------------------
def rot_to(d) -> np.ndarray:
    """4x4 rotation taking +Y onto direction d."""
    d = np.array(d, dtype=float)
    d /= np.linalg.norm(d)
    y = np.array([0, 1.0, 0])
    axis = np.cross(y, d)
    c = float(np.dot(y, d))
    M = np.eye(4)
    if np.linalg.norm(axis) < 1e-8:
        if c < 0:
            M[:3, :3] = np.diag([1, -1, -1])
        return M
    axis /= np.linalg.norm(axis)
    ang = math.acos(max(-1.0, min(1.0, c)))
    K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    M[:3, :3] = np.eye(3) + math.sin(ang) * K + (1 - math.cos(ang)) * K @ K
    return M


def orient(m: Mesh, d, at=(0, 0, 0)) -> Mesh:
    """Rotate a +Y-up mesh so +Y points along d, then move its origin to at."""
    m.apply(rot_to(d))
    return m.translate(*at)


def icosphere(subdiv: int = 1):
    """Unit icosphere points (12, 42, 162 ... vertices)."""
    t = (1 + math.sqrt(5)) / 2
    v = [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t],
         [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6),
         (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10),
         (8, 6, 7), (9, 8, 1)]
    v = [list(np.array(p) / np.linalg.norm(p)) for p in v]
    for _ in range(subdiv):
        cache = {}
        nf = []
        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in cache:
                p = (np.array(v[a]) + np.array(v[b])) / 2
                v.append(list(p / np.linalg.norm(p)))
                cache[k] = len(v) - 1
            return cache[k]
        for a, b, c in f:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            nf += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        f = nf
    return np.array(v)


def lump(rx: float, ry: float, rz: float, rng: random.Random, subdiv: int = 1, rough: float = 0.1,
         flat_bottom: float | None = None) -> Mesh:
    """Rounder faceted lump: hull of a jittered icosphere (subdiv 1 = 80 tris,
    2 = 320). flat_bottom clips points below that fraction of ry."""
    pts = icosphere(subdiv)
    out = []
    for p in pts:
        k = 1 + rng.uniform(-rough, rough)
        q = [p[0] * rx * k, p[1] * ry * k, p[2] * rz * k]
        if flat_bottom is not None:
            q[1] = max(q[1], -flat_bottom * ry)
        out.append(q)
    return hull(out)


def lathe(profile, sides: int, rng: random.Random | None = None, rough: float = 0.0, twist: float = 0.0,
          stagger: bool = False, ribs: float = 0.0, lobes=None) -> Mesh:
    """Surface of revolution from [(radius, y), ...] bottom to top. Radius 0 at
    either end closes to a point; otherwise the ends are capped."""
    rings = []
    cap0 = profile[0][0] > 1e-6
    cap1 = profile[-1][0] > 1e-6
    body = list(profile)
    tip0 = tip1 = None
    if not cap0:
        tip0 = [0, body[0][1], 0]
        body = body[1:]
    if not cap1:
        tip1 = [0, body[-1][1], 0]
        body = body[:-1]
    for j, (r, y) in enumerate(body):
        ring = []
        for i in range(sides):
            a = (i + (0.5 * (j % 2) if stagger else 0) + twist * j) / sides * math.tau
            k = 1 + (rng.uniform(-rough, rough) if rng else 0)
            k *= 1 - ribs * (i % 2)
            if lobes:
                k *= 1 + sum(amp * math.sin(f * a + ph) for f, amp, ph in lobes)
            ring.append([math.cos(a) * r * k, y, math.sin(a) * r * k])
        rings.append(ring)
    m = loft(rings, cap_start=cap0, cap_end=cap1, fix=False) if len(rings) > 1 else None
    if m is None:
        m = Mesh()
        m.v.extend(rings[0])
    n = sides
    if tip0 is not None:
        c = len(m.v)
        m.v.append(tip0)
        for k in range(n):
            m.f.append((c, k, (k + 1) % n))
    if tip1 is not None:
        c = len(m.v)
        m.v.append(tip1)
        base = (len(rings) - 1) * n
        for k in range(n):
            m.f.append((c, base + (k + 1) % n, base + k))
    return orient_outward(m)


def orient_outward(m: Mesh) -> Mesh:
    """Global winding fix by signed volume (for closed, roughly star-shaped meshes)."""
    pts = np.array(m.v)
    c = pts.mean(axis=0)
    vol = 0.0
    for a, b, cc in m.f:
        vol += np.dot(pts[a] - c, np.cross(pts[b] - c, pts[cc] - c))
    if vol < 0:
        m.f = [(a, cc, b) for a, b, cc in m.f]
    return m


def tube(path, radii, sides: int = 6, cap: bool = True, flat: float = 1.0, roll: float = 0.0,
         ribs: float = 0.0) -> Mesh:
    """Tube along a 3D polyline with parallel-transported frames. radii is one
    radius per path point (or a float). flat < 1 squashes the cross-section."""
    path = np.array(path, dtype=float)
    n = len(path)
    if not hasattr(radii, "__len__"):
        radii = [radii] * n
    tang = []
    for i in range(n):
        d = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
        tang.append(d / np.linalg.norm(d))
    ref = np.array([0, 0, 1.0]) if abs(tang[0][2]) < 0.9 else np.array([1.0, 0, 0])
    u = np.cross(tang[0], ref)
    u /= np.linalg.norm(u)
    rings = []
    for i in range(n):
        if i > 0:
            u = u - np.dot(u, tang[i]) * tang[i]
            u /= np.linalg.norm(u)
        w = np.cross(tang[i], u)
        ring = []
        for k in range(sides):
            a = k / sides * math.tau + roll
            rr = radii[i] * (1 - ribs * (k % 2))
            ring.append((path[i] + rr * (math.cos(a) * u + flat * math.sin(a) * w)).tolist())
        rings.append(ring)
    m = Mesh()
    for ring in rings:
        m.v.extend(ring)
    for i in range(n - 1):
        a0, b0 = i * sides, (i + 1) * sides
        for k in range(sides):
            k2 = (k + 1) % sides
            m.f.append((a0 + k, a0 + k2, b0 + k2))
            m.f.append((a0 + k, b0 + k2, b0 + k))
    if cap:
        c0 = len(m.v)
        m.v.append(path[0].tolist())
        for k in range(sides):
            m.f.append((c0, (k + 1) % sides, k))
        c1 = len(m.v)
        m.v.append(path[-1].tolist())
        base = (n - 1) * sides
        for k in range(sides):
            m.f.append((c1, base + k, base + (k + 1) % sides))
    # winding: check first segment face normal against outward direction
    pts = np.array(m.v)
    a, b, c = m.f[0]
    nrm = np.cross(pts[b] - pts[a], pts[c] - pts[a])
    if np.dot(nrm, (pts[a] + pts[b] + pts[c]) / 3 - (path[0] + path[1]) / 2) < 0:
        m.f = [(x, z, y) for x, y, z in m.f]
    return m


def gem(r: float, h: float, sides: int, rng: random.Random, rough: float = 0.15) -> Mesh:
    """Small faceted chunk (shard/rock speck): hull of a few jittered points."""
    pts = [[0, h, 0], [0, -h * 0.4, 0]]
    for i in range(sides):
        a = i / sides * math.tau + rng.uniform(-0.3, 0.3)
        y = rng.uniform(-0.2, 0.5) * h
        k = 1 + rng.uniform(-rough, rough)
        pts.append([math.cos(a) * r * k, y, math.sin(a) * r * k])
    return hull(pts)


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
