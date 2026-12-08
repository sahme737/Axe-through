"""Signed-distance sculpting for the plant monsters (smooth, organic shapes).

Shapes are built from SDF primitives (spheres, ellipsoids, round cones, round
boxes) combined with smooth unions / subtractions, polygonised with marching
cubes, smoothed a little, and decimated to a triangle budget. The result is a
closed, outward-facing geom.Mesh. write_obj_smooth writes per-vertex normals
with a crease angle, so rounded surfaces shade smoothly in Roblox while sharp
features (crystal facets, claw edges) stay crisp.

Needs: numpy, scipy, scikit-image, fast-simplification, trimesh.
"""
from __future__ import annotations

import math

import numpy as np

from geom import Mesh

BIG = 1e3


def _len(v):
    return np.sqrt(np.einsum("...i,...i->...", v, v))


class SDF:
    """A signed distance function (negative inside) with a bounding box."""

    def __init__(self, f, lo, hi):
        self.f = f
        self.lo = np.array(lo, dtype=float)
        self.hi = np.array(hi, dtype=float)

    def __call__(self, P):
        return self.f(P)

    # combinators -----------------------------------------------------------
    def union(self, *others, k: float = 0.0) -> "SDF":
        return union(self, *others, k=k)

    def minus(self, other: "SDF", k: float = 0.0) -> "SDF":
        a, b = self, other

        def f(P):
            d1 = a(P)
            d2 = b(P)
            if k <= 0:
                return np.maximum(d1, -d2)
            h = np.clip(0.5 - 0.5 * (d1 + d2) / k, 0, 1)
            return d1 * (1 - h) + (-d2) * h + k * h * (1 - h)

        return SDF(f, a.lo, a.hi)

    def inter(self, other: "SDF", k: float = 0.0) -> "SDF":
        a, b = self, other

        def f(P):
            d1, d2 = a(P), b(P)
            if k <= 0:
                return np.maximum(d1, d2)
            h = np.clip(0.5 - 0.5 * (d2 - d1) / k, 0, 1)
            return d2 * (1 - h) + d1 * h + k * h * (1 - h)

        return SDF(f, np.maximum(a.lo, b.lo), np.minimum(a.hi, b.hi))

    def offset(self, d: float) -> "SDF":
        a = self
        return SDF(lambda P: a(P) - d, a.lo - max(d, 0), a.hi + max(d, 0))

    def displace(self, g, amp: float) -> "SDF":
        """Surface detail: g(P) in [-1, 1] pushes the surface out by amp * g."""
        a = self
        return SDF(lambda P: a(P) - amp * g(P), a.lo - abs(amp), a.hi + abs(amp))

    def translate(self, x=0.0, y=0.0, z=0.0) -> "SDF":
        a, t = self, np.array([x, y, z], dtype=float)
        return SDF(lambda P: a(P - t), a.lo + t, a.hi + t)


def union(*items, k: float = 0.0) -> SDF:
    items = [i for i in items if i is not None]
    if len(items) == 1:
        return items[0]
    lo = np.min([i.lo for i in items], axis=0) - k
    hi = np.max([i.hi for i in items], axis=0) + k

    def f(P):
        d = items[0](P)
        for it in items[1:]:
            e = it(P)
            if k <= 0:
                d = np.minimum(d, e)
            else:
                h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
                d = e * (1 - h) + d * h - k * h * (1 - h)
        return d

    return SDF(f, lo, hi)


def _boxed(exact, lo, hi, margin: float = 0.6) -> SDF:
    """Evaluate exact only near the primitive; elsewhere return the distance to
    its box (a lower bound), which keeps big unions fast and signs right. The
    margin must exceed the largest smooth-union radius, or blends get seams."""
    lo, hi = np.array(lo, float), np.array(hi, float)
    elo, ehi = lo - margin, hi + margin

    def f(P):
        q = np.maximum(np.maximum(lo - P, P - hi), 0)
        out = _len(q)
        inside = np.all((P >= elo) & (P <= ehi), axis=-1)
        if inside.any():
            out = out.copy()
            out[inside] = exact(P[inside])
        return out

    return SDF(f, lo, hi)


# primitives ----------------------------------------------------------------------
def sphere(c, r: float) -> SDF:
    c = np.array(c, float)
    return _boxed(lambda P: _len(P - c) - r, c - r, c + r)


def ellipsoid(c, radii, R=None) -> SDF:
    """Ellipsoid with semi-axes radii along R's columns (local x, y, z)."""
    c, r = np.array(c, float), np.array(radii, float)
    Rm = np.eye(3) if R is None else np.array(R, float)

    def ex(P):
        Q = (P - c) @ Rm
        k0 = _len(Q / r)
        k1 = _len(Q / (r * r))
        return k0 * (k0 - 1) / np.maximum(k1, 1e-9)

    ext = np.abs(Rm) @ r
    return _boxed(ex, c - ext, c + ext)


def round_cone(a, b, ra: float, rb: float) -> SDF:
    a, b = np.array(a, float), np.array(b, float)
    ba = b - a
    l2 = float(np.dot(ba, ba))
    rr = ra - rb
    a2 = l2 - rr * rr
    il2 = 1.0 / l2

    def ex(P):
        pa = P - a
        y = pa @ ba
        z = y - l2
        x2v = pa * l2 - np.outer(y, ba)
        x2 = np.einsum("ij,ij->i", x2v, x2v)
        y2 = y * y * l2
        z2 = z * z * l2
        kk = np.sign(rr) * rr * rr * x2
        d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - ra
        d1 = np.sqrt(x2 + z2) * il2 - rb
        d2 = np.sqrt(x2 + y2) * il2 - ra
        out = np.where(np.sign(y) * a2 * y2 < kk, d2, d3)
        return np.where(np.sign(z) * a2 * z2 > kk, d1, out)

    m = max(ra, rb)
    return _boxed(ex, np.minimum(a, b) - m, np.maximum(a, b) + m)


def chain(points, radii, k: float = 0.0) -> SDF:
    """Tapered limb through points with a radius at each point."""
    pts = [np.array(p, float) for p in points]
    if not hasattr(radii, "__len__"):
        radii = [radii] * len(pts)
    segs = [round_cone(pts[i], pts[i + 1], radii[i], radii[i + 1]) for i in range(len(pts) - 1)]
    return union(*segs, k=k)


def round_box(c, half, rad: float, R=None) -> SDF:
    c, h = np.array(c, float), np.array(half, float) - rad
    Rm = np.eye(3) if R is None else np.array(R, float)

    def ex(P):
        Q = np.abs((P - c) @ Rm) - h
        return _len(np.maximum(Q, 0)) + np.minimum(np.max(Q, axis=-1), 0) - rad

    ext = np.abs(Rm) @ (h + rad)
    return _boxed(ex, c - ext, c + ext)


def halfspace(p0, n) -> SDF:
    """Region on the -n side of the plane through p0 (n points outward)."""
    p0, n = np.array(p0, float), np.array(n, float) / np.linalg.norm(n)
    return SDF(lambda P: (P - p0) @ n, [-BIG] * 3, [BIG] * 3)


def ground_cut(s: SDF, y: float = 0.0) -> SDF:
    """Flatten everything below y (a flat sole)."""
    return SDF(lambda P: np.maximum(s(P), y - P[:, 1]), np.maximum(s.lo, [-BIG, y, -BIG]), s.hi)


def sym_x(s: SDF) -> SDF:
    """Mirror-symmetric copy: s plus its mirror across x = 0."""
    m = SDF(lambda P: s(P * np.array([-1.0, 1, 1])), s.lo * [-1, 1, 1], s.hi * [-1, 1, 1])
    m.lo, m.hi = np.minimum(m.lo, m.hi), np.maximum(m.lo, m.hi)
    return union(s, m)


# queries ---------------------------------------------------------------------------
def grad(s: SDF, P, e: float = 1e-3):
    P = np.atleast_2d(np.array(P, float))
    g = np.zeros_like(P)
    for i in range(3):
        d = np.zeros(3)
        d[i] = e
        g[:, i] = (s(P + d) - s(P - d)) / (2 * e)
    n = g / np.maximum(_len(g)[:, None], 1e-9)
    return n


def march(s: SDF, origin, d, tmax: float = 8.0):
    """Exit point of a ray from inside s, and the surface normal there."""
    o = np.array(origin, float)
    d = np.array(d, float) / np.linalg.norm(d)
    ts = np.linspace(0, tmax, 1600)
    v = s(o + np.outer(ts, d))
    idx = np.nonzero((v[:-1] <= 0) & (v[1:] > 0))[0]
    if len(idx) == 0:
        raise ValueError("ray did not exit the surface")
    i = idx[-1] if v[0] > 0 else idx[0]
    a, b = ts[i], ts[i + 1]
    for _ in range(30):
        m = (a + b) / 2
        if s((o + d * m)[None])[0] > 0:
            b = m
        else:
            a = m
    p = o + d * (a + b) / 2
    return p, grad(s, p)[0]


# meshing ---------------------------------------------------------------------------
def mesh(s: SDF, voxel: float, target: int, smooth: int = 6, lo=None, hi=None) -> Mesh:
    """Marching cubes at voxel size, light Taubin smoothing, decimate to ~target tris."""
    from skimage.measure import marching_cubes
    import trimesh

    lo = np.array(s.lo if lo is None else lo, float) - 3.37 * voxel  # odd offset: no grid plane on y = 0
    hi = np.array(s.hi if hi is None else hi, float) + 3 * voxel
    n = np.ceil((hi - lo) / voxel).astype(int) + 1
    xs = [lo[i] + np.arange(n[i]) * voxel for i in range(3)]
    vol = np.empty(n, dtype=np.float32)
    X, Y = np.meshgrid(xs[0], xs[1], indexing="ij")
    base = np.stack([X.ravel(), Y.ravel()], axis=1)
    for k, z in enumerate(xs[2]):
        P = np.column_stack([base, np.full(len(base), z)])
        vol[:, :, k] = s(P).reshape(n[0], n[1])
    vol[0, :, :] = vol[-1, :, :] = vol[:, 0, :] = vol[:, -1, :] = vol[:, :, 0] = vol[:, :, -1] = 1.0
    verts, faces, _, _ = marching_cubes(vol, 0.0, spacing=(voxel, voxel, voxel))
    verts += lo
    tm = trimesh.Trimesh(verts, faces, process=True)
    # marching cubes on an SDF that is negative inside gives faces wound inward
    if tm.volume < 0:
        tm.invert()
    # drop interior voids and specks (components with negative or tiny volume)
    comps = tm.split(only_watertight=False)
    vmax = max(c.volume for c in comps)
    keep = [c for c in comps if c.volume > max(1e-4, 0.004 * vmax) and len(c.faces) >= 24]
    if keep and len(keep) != len(comps):
        tm = trimesh.util.concatenate(keep)
    if smooth:
        trimesh.smoothing.filter_taubin(tm, iterations=smooth)
    v, f = np.asarray(tm.vertices), np.asarray(tm.faces)
    if len(f) > target:
        v, f = _decimate(v, f, target)
    tm = trimesh.Trimesh(v, f, process=True)
    tm.update_faces(tm.nondegenerate_faces(height=1e-7))
    tm.remove_unreferenced_vertices()
    trimesh.repair.fix_normals(tm, multibody=True)
    out = Mesh([list(p) for p in tm.vertices], [tuple(int(i) for i in t) for t in tm.faces])
    return out


def _decimate(v, f, target):
    """Quadric edge-collapse to ~target triangles keeping the surface closed
    and manifold: pymeshlab with topology preservation (needs libOpenGL on
    Linux), else fast_simplification retried until the result is watertight."""
    import trimesh

    try:
        import pymeshlab
        ms = pymeshlab.MeshSet()
        ms.add_mesh(pymeshlab.Mesh(vertex_matrix=np.asarray(v, float), face_matrix=np.asarray(f, np.int32)))
        ms.meshing_decimation_quadric_edge_collapse(targetfacenum=int(target), preservetopology=True,
                                                    preservenormal=True, qualitythr=0.5, optimalplacement=True,
                                                    planarquadric=True)
        m = ms.current_mesh()
        tm = trimesh.Trimesh(m.vertex_matrix(), m.face_matrix(), process=True)
        if tm.is_watertight and tm.is_winding_consistent:
            return np.asarray(tm.vertices), np.asarray(tm.faces)
    except (ImportError, AttributeError):
        pass
    import fast_simplification

    best = None
    for scale in (1.0, 1.03, 0.97, 1.06, 0.94, 1.1, 0.9, 1.15):
        for agg in (5, 3, 7):
            v2, f2 = fast_simplification.simplify(v, f, target_reduction=max(0.0, 1 - target * scale / len(f)),
                                                  agg=agg)
            tm = trimesh.Trimesh(v2, f2, process=True)
            if tm.is_watertight and tm.is_winding_consistent:
                return np.asarray(tm.vertices), np.asarray(tm.faces)
            if best is None:
                best = (np.asarray(tm.vertices), np.asarray(tm.faces))
    return best


def frame_rot(n, up=(0, 1.0, 0)) -> np.ndarray:
    """3x3 rotation, columns: right, n, up (projected)."""
    n = np.array(n, float)
    n /= np.linalg.norm(n)
    u = np.array(up, float) - np.dot(up, n) * n
    if np.linalg.norm(u) < 1e-6:
        u = np.array([0, 0, 1.0]) - n[2] * n
    u /= np.linalg.norm(u)
    r = np.cross(n, u)
    return np.column_stack([r, n, u])


# smooth OBJ ------------------------------------------------------------------------
def vertex_normals(m: Mesh, crease_deg: float = 50.0):
    """Per-corner normals: average of incident face normals within the crease angle."""
    pts = np.array(m.v, float)
    F = np.array(m.f, int)
    fn = np.cross(pts[F[:, 1]] - pts[F[:, 0]], pts[F[:, 2]] - pts[F[:, 0]])
    area = np.linalg.norm(fn, axis=1)
    fu = fn / np.maximum(area[:, None], 1e-12)
    inc = [[] for _ in range(len(pts))]
    for fi, tri in enumerate(F):
        for vi in tri:
            inc[vi].append(fi)
    cosc = math.cos(math.radians(crease_deg))
    corner = np.zeros((len(F), 3, 3))
    for fi, tri in enumerate(F):
        for k, vi in enumerate(tri):
            acc = np.zeros(3)
            for fj in inc[vi]:
                if np.dot(fu[fj], fu[fi]) >= cosc:
                    acc += fn[fj]
            ln = np.linalg.norm(acc)
            corner[fi, k] = acc / ln if ln > 1e-12 else fu[fi]
    return corner


def write_obj_smooth(m: Mesh, path: str, name: str, crease_deg: float = 50.0) -> None:
    pts = np.array(m.v, float)
    corner = vertex_normals(m, crease_deg)
    lines = [f"# Axe Through mesh: {name} (smooth normals, crease {crease_deg:g} deg)", f"o {name}"]
    for p in pts:
        lines.append(f"v {p[0]:.4f} {p[1]:.4f} {p[2]:.4f}")
    nidx = {}
    nlines = []
    fl = []
    for fi, tri in enumerate(m.f):
        ids = []
        for k in range(3):
            key = tuple(np.round(corner[fi, k], 3))
            if key not in nidx:
                nidx[key] = len(nidx) + 1
                nlines.append(f"vn {key[0]:.3f} {key[1]:.3f} {key[2]:.3f}")
            ids.append(nidx[key])
        fl.append(f"f {tri[0] + 1}//{ids[0]} {tri[1] + 1}//{ids[1]} {tri[2] + 1}//{ids[2]}")
    lines += nlines
    lines.append("s 1")
    lines += fl
    with open(path, "w") as fh:
        fh.write("\n".join(lines) + "\n")


def torus(c, R: float, r: float, Rm=None) -> SDF:
    """Ring around the local Y axis (Rm columns = local x, y, z)."""
    c = np.array(c, float)
    M = np.eye(3) if Rm is None else np.array(Rm, float)

    def ex(P):
        Q = (P - c) @ M
        q = np.column_stack([np.sqrt(Q[:, 0] ** 2 + Q[:, 2] ** 2) - R, Q[:, 1]])
        return _len(q) - r

    ext = np.abs(M) @ np.array([R + r, r, R + r])
    return _boxed(ex, c - ext, c + ext)


def scaled(s: SDF, sc, about=(0, 0, 0)) -> SDF:
    """Non-uniform scale about a point (distance is approximate, fine for meshing)."""
    sc, a = np.array(sc, float), np.array(about, float)
    k = float(np.min(sc))
    lo, hi = (s.lo - a) * sc + a, (s.hi - a) * sc + a
    return SDF(lambda P: s((P - a) / sc + a) * k, np.minimum(lo, hi), np.maximum(lo, hi))


def rotated(s: SDF, R, about=(0, 0, 0)) -> SDF:
    """Rotate s by the 3x3 matrix R about a point."""
    R, a = np.array(R, float), np.array(about, float)
    corners = np.array([[x, y, z] for x in (s.lo[0], s.hi[0]) for y in (s.lo[1], s.hi[1])
                        for z in (s.lo[2], s.hi[2])])
    cw = (corners - a) @ R.T + a
    return SDF(lambda P: s((P - a) @ R + a), cw.min(axis=0), cw.max(axis=0))


def noise3(P, freq: float, seed: int = 1, octaves: int = 2):
    """Cheap smooth 3D noise in about [-1, 1]: sums of plane waves."""
    rng = np.random.default_rng(seed)
    out = np.zeros(len(P))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        for _ in range(6):
            d = rng.normal(size=3)
            d /= np.linalg.norm(d)
            out += amp * np.sin(P @ d * freq * (2 ** o) + rng.uniform(0, math.tau))
            tot += amp
        amp *= 0.5
    return out / tot * 2.2
