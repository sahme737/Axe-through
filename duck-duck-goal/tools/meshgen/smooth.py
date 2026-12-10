"""Smooth geometry kit for Duck Duck Goal's meshes.

Unlike Axe Through's faceted kit, everything here is smooth-shaded: each
mesh carries one normal per vertex (from an SDF gradient, an analytic
surface, or area-weighted face normals). Pieces that need a hard edge
duplicate the vertex; the OBJ writer welds positions so the surface stays
closed. Units are Roblox studs, +Y up, models face -Z.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

import numpy as np


# --- mesh -----------------------------------------------------------------
@dataclass
class Mesh:
    v: np.ndarray  # (n, 3) positions
    f: np.ndarray  # (m, 3) int, counter-clockwise seen from outside
    n: np.ndarray | None = None  # (n, 3) unit vertex normals

    @staticmethod
    def empty() -> "Mesh":
        return Mesh(np.zeros((0, 3)), np.zeros((0, 3), dtype=int), np.zeros((0, 3)))

    def copy(self) -> "Mesh":
        return Mesh(self.v.copy(), self.f.copy(), None if self.n is None else self.n.copy())

    def add(self, other: "Mesh") -> "Mesh":
        a = self.with_normals()
        b = other.with_normals()
        return Mesh(np.vstack([a.v, b.v]), np.vstack([a.f, b.f + len(a.v)]).astype(int), np.vstack([a.n, b.n]))

    def with_normals(self) -> "Mesh":
        if self.n is None or len(self.n) != len(self.v):
            self.n = vertex_normals(self.v, self.f)
        return self

    def transform(self, m: np.ndarray) -> "Mesh":
        """Apply a 4x4 affine matrix (normals use the inverse transpose)."""
        self.with_normals()
        v = self.v @ m[:3, :3].T + m[:3, 3]
        nm = np.linalg.inv(m[:3, :3]).T
        n = self.n @ nm.T
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        f = self.f
        if np.linalg.det(m[:3, :3]) < 0:
            f = f[:, ::-1]
        return Mesh(v, f.copy(), n)

    def translate(self, x=0.0, y=0.0, z=0.0) -> "Mesh":
        return self.transform(T(x, y, z))

    def rotate(self, rx=0.0, ry=0.0, rz=0.0) -> "Mesh":
        return self.transform(Rz(rz) @ Ry(ry) @ Rx(rx))

    def scale(self, sx, sy=None, sz=None) -> "Mesh":
        return self.transform(S(sx, sx if sy is None else sy, sx if sz is None else sz))

    def flip(self) -> "Mesh":
        return Mesh(self.v.copy(), self.f[:, ::-1].copy(), None if self.n is None else -self.n)

    def volume(self) -> float:
        a, b, c = self.v[self.f[:, 0]], self.v[self.f[:, 1]], self.v[self.f[:, 2]]
        return float(np.einsum("ij,ij->i", a, np.cross(b, c)).sum() / 6)

    def outward(self) -> "Mesh":
        """Flip the whole mesh if its signed volume is negative."""
        return self.flip() if self.volume() < 0 else self

    def bounds(self):
        return self.v.min(axis=0), self.v.max(axis=0)

    def tri_count(self) -> int:
        return len(self.f)


def merge(*meshes: Mesh) -> Mesh:
    out = Mesh.empty()
    for m in meshes:
        out = out.add(m)
    return out


def vertex_normals(v: np.ndarray, f: np.ndarray) -> np.ndarray:
    """Area-weighted vertex normals over faces sharing a vertex index."""
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    ln = np.linalg.norm(n, axis=1, keepdims=True)
    ln[ln < 1e-12] = 1
    return n / ln


def weld(m: Mesh, eps: float = 1e-6) -> Mesh:
    """Merge coincident vertices (normals are recomputed)."""
    key = np.round(m.v / eps).astype(np.int64)
    _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    f = inv[m.f]
    keep = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])
    return Mesh(m.v[idx], f[keep], None).with_normals()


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


def frame(fwd, up_hint=(0, 1, 0)):
    """3x3 rotation whose columns are (right, up, fwd) with fwd given."""
    f = np.asarray(fwd, float)
    f = f / np.linalg.norm(f)
    u = np.asarray(up_hint, float)
    r = np.cross(u, f)
    if np.linalg.norm(r) < 1e-6:
        r = np.cross((1, 0, 0), f)
    r /= np.linalg.norm(r)
    u = np.cross(f, r)
    return np.stack([r, u, f], axis=1)


def norm(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


# --- spheres ----------------------------------------------------------------
def geodesic(freq: int) -> Mesh:
    """Unit geodesic sphere (class I, 20 * freq^2 triangles): even triangles
    everywhere, so smooth shading has no pole pinching."""
    t = (1 + 5 ** 0.5) / 2
    ico = np.array([[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t],
                    [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]], float)
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4),
             (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8),
             (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    verts, index, tris = [], {}, []

    def vid(p):
        p = p / np.linalg.norm(p)
        k = tuple(np.round(p, 6))
        if k not in index:
            index[k] = len(verts)
            verts.append(p)
        return index[k]

    for a, b, c in faces:
        A, B, C = ico[a], ico[b], ico[c]
        grid = {}
        for i in range(freq + 1):
            for j in range(freq + 1 - i):
                grid[i, j] = vid(A + (B - A) * i / freq + (C - A) * j / freq)
        for i in range(freq):
            for j in range(freq - i):
                tris.append((grid[i, j], grid[i + 1, j], grid[i, j + 1]))
                if i + j < freq - 1:
                    tris.append((grid[i + 1, j], grid[i + 1, j + 1], grid[i, j + 1]))
    v = np.array(verts)
    f = np.array(tris, dtype=int)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    flip = np.einsum("ij,ij->i", fn, v[f].mean(axis=1)) < 0
    f[flip] = f[flip][:, ::-1]
    return Mesh(v, f, v.copy())


def uv_sphere(lon: int, lat: int) -> Mesh:
    """Unit UV sphere with poles on Y (for tiny low-poly pieces)."""
    verts = [[0, 1, 0]]
    for i in range(1, lat):
        th = math.pi * i / lat
        for j in range(lon):
            ph = 2 * math.pi * j / lon
            verts.append([math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph)])
    verts.append([0, -1, 0])
    s = len(verts) - 1
    f = []
    for j in range(lon):
        f.append((0, 1 + (j + 1) % lon, 1 + j))
    for i in range(lat - 2):
        for j in range(lon):
            a = 1 + i * lon + j
            b = 1 + i * lon + (j + 1) % lon
            c = a + lon
            d = b + lon
            f += [(a, b, d), (a, d, c)]
    base = 1 + (lat - 2) * lon
    for j in range(lon):
        f.append((s, base + j, base + (j + 1) % lon))
    v = np.array(verts, float)
    return Mesh(v, np.array(f, int), v.copy()).outward()


# --- signed distance functions (vectorised over (N, 3) points) -------------
def sd_sphere(c, r):
    c = np.asarray(c, float)
    return lambda p: np.linalg.norm(p - c, axis=1) - r


def sd_ellipsoid(c, r, rot=None):
    """Ellipsoid with radii r along the columns of rot (default world axes)."""
    c = np.asarray(c, float)
    r = np.asarray(r, float)
    R = np.eye(3) if rot is None else np.asarray(rot, float)

    def f(p):
        q = (p - c) @ R
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / (r * r), axis=1)
        k1 = np.maximum(k1, 1e-9)
        return k0 * (k0 - 1) / k1
    return f


def sd_capsule(a, b, r):
    a = np.asarray(a, float)
    b = np.asarray(b, float)

    def f(p):
        pa, ba = p - a, b - a
        h = np.clip((pa @ ba) / (ba @ ba), 0, 1)
        return np.linalg.norm(pa - h[:, None] * ba, axis=1) - r
    return f


def sd_round_cone(a, b, r1, r2):
    """Cone with spherical ends: radius r1 at a, r2 at b (Inigo Quilez)."""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    ba = b - a
    l2 = ba @ ba
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2

    def f(p):
        pa = p - a
        y = pa @ ba
        z = y - l2
        xv = pa * l2 - y[:, None] * ba
        x2 = np.einsum("ij,ij->i", xv, xv)
        y2 = y * y * l2
        z2 = z * z * l2
        k = np.sign(rr) * rr * rr * x2
        out = (np.sqrt(x2 * a2 * il2) + y * rr) * il2 - r1
        m1 = np.sign(z) * a2 * z2 > k
        m2 = np.sign(y) * a2 * y2 < k
        out = np.where(m1, np.sqrt(x2 + z2) * il2 - r2, out)
        out = np.where(m2 & ~m1, np.sqrt(x2 + y2) * il2 - r1, out)
        return out
    return f


def sd_round_box(c, half, r, rot=None):
    c = np.asarray(c, float)
    h = np.asarray(half, float) - r
    R = np.eye(3) if rot is None else np.asarray(rot, float)

    def f(p):
        q = np.abs((p - c) @ R) - h
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f


def scaled(sdf, c, s):
    """Evaluate sdf in a space squashed about c by factors s (zero set is exact)."""
    c = np.asarray(c, float)
    s = np.asarray(s, float)
    return lambda p: sdf(c + (p - c) / s) * s.min()


def smin(k, *fs):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            e = g(p)
            h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
            d = e * (1 - h) + d * h - k * h * (1 - h)
        return d
    return f


def smax(k, a, b):
    """Smooth subtraction: a minus b."""
    return lambda p: -smin(k, lambda q: -a(q), b)(p)


def grad(sdf, p, h=1e-4):
    g = np.zeros_like(p)
    for i in range(3):
        e = np.zeros(3)
        e[i] = h
        g[:, i] = (sdf(p + e) - sdf(p - e)) / (2 * h)
    return g


def project(sdf, p, steps=6):
    for _ in range(steps):
        d = sdf(p)
        g = grad(sdf, p)
        gl2 = np.maximum(np.einsum("ij,ij->i", g, g), 1e-12)
        p = p - (d / gl2)[:, None] * g
    return p


def neighbours(f: np.ndarray, nv: int):
    nb = [set() for _ in range(nv)]
    for a, b, c in f:
        nb[a].update((b, c))
        nb[b].update((a, c))
        nb[c].update((a, b))
    return [np.array(sorted(s)) for s in nb]


def shrinkwrap(sdf, centre, base: Mesh, reach=6.0, relax=20) -> Mesh:
    """Cast a ray from centre through every vertex of a unit sphere mesh, put
    the vertex on the outermost crossing of the SDF surface, then relax the
    vertices along the surface so triangles stay even. Normals come from the
    SDF gradient, so shading is perfectly smooth."""
    centre = np.asarray(centre, float)
    dirs = base.v / np.linalg.norm(base.v, axis=1, keepdims=True)
    ts = np.linspace(0, reach, 400)
    pts = centre + dirs[:, None, :] * ts[None, :, None]
    d = sdf(pts.reshape(-1, 3)).reshape(len(dirs), len(ts))
    inside = d < 0
    # last inside sample along each ray
    last = len(ts) - 1 - np.argmax(inside[:, ::-1], axis=1)
    if not inside.any(axis=1).all():
        raise ValueError("shrinkwrap: centre not inside the shape")
    lo = ts[last]
    hi = ts[np.minimum(last + 1, len(ts) - 1)]
    for _ in range(40):
        mid = (lo + hi) / 2
        m = sdf(centre + dirs * mid[:, None]) < 0
        lo = np.where(m, mid, lo)
        hi = np.where(m, hi, mid)
    p = centre + dirs * lo[:, None]
    f = base.f.copy()
    if relax:
        nb = neighbours(f, len(p))
        for _ in range(relax):
            avg = np.array([p[ix].mean(axis=0) for ix in nb])
            n = grad(sdf, p)
            n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
            dlt = avg - p
            dlt -= np.einsum("ij,ij->i", dlt, n)[:, None] * n
            p = project(sdf, p + 0.6 * dlt, 3)
    p = project(sdf, p, 10)
    n = grad(sdf, p)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    # at sharp tips the SDF gradient can lean past a face: use the mesh normal there
    mn = vertex_normals(p, f)
    fn = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    worst = np.ones(len(p))
    for k in range(3):
        np.minimum.at(worst, f[:, k], np.einsum("ij,ij->i", fn, n[f[:, k]]))
    bad = worst < 0.3
    n[bad] = mn[bad]
    return Mesh(p, f, n)


def refine(m: Mesh, sdf, tol=0.012, rounds=3) -> Mesh:
    """Adaptive red-green subdivision: split every edge whose midpoint is
    more than tol off the SDF surface (faces with two or more split edges are
    split 1-to-4, faces with one 1-to-2), then pull the new vertices onto
    the surface. Fixes thin tips that radial wrapping under-samples."""
    v, f = m.v.copy(), m.f.copy()
    for _ in range(rounds):
        e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), axis=1)
        ue, inv = np.unique(e, axis=0, return_inverse=True)
        inv = inv.reshape(3, -1).T  # face -> its 3 edge ids (01, 12, 20)
        mid = (v[ue[:, 0]] + v[ue[:, 1]]) / 2
        mark = np.abs(sdf(mid)) > tol
        if not mark.any():
            break
        while True:
            cnt = mark[inv].sum(axis=1)
            promote = cnt == 2
            if not promote.any():
                break
            mark[inv[promote].ravel()] = True
        newid = -np.ones(len(ue), int)
        idx = np.where(mark)[0]
        newid[idx] = len(v) + np.arange(len(idx))
        v = np.vstack([v, project(sdf, mid[idx], 8)])
        nf = []
        for fi, (a, b, c) in enumerate(f):
            m01, m12, m20 = newid[inv[fi]]
            k = int(m01 >= 0) + int(m12 >= 0) + int(m20 >= 0)
            if k == 0:
                nf.append((a, b, c))
            elif k == 3:
                nf += [(a, m01, m20), (m01, b, m12), (m20, m12, c), (m01, m12, m20)]
            elif m01 >= 0:
                nf += [(a, m01, c), (m01, b, c)]
            elif m12 >= 0:
                nf += [(a, b, m12), (a, m12, c)]
            else:
                nf += [(a, b, m20), (m20, b, c)]
        f = np.array(nf, int)
    n = grad(sdf, v)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    return Mesh(v, f, n)


def flipped_faces(m: Mesh) -> int:
    """Faces whose winding disagrees with all of their vertex normals."""
    v, f = m.v, m.f
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    s = np.einsum("ij,ij->i", fn, m.n[f].mean(axis=1))
    return int((s <= 0).sum())


# --- surfaces of revolution and sweeps -------------------------------------
def chaikin(pts, iters=2, closed=False):
    pts = np.asarray(pts, float)
    for _ in range(iters):
        if closed:
            q = np.roll(pts, -1, axis=0)
            new = np.empty((2 * len(pts), pts.shape[1]))
            new[0::2] = 0.75 * pts + 0.25 * q
            new[1::2] = 0.25 * pts + 0.75 * q
        else:
            a, b = pts[:-1], pts[1:]
            mid = np.empty((2 * len(a), pts.shape[1]))
            mid[0::2] = 0.75 * a + 0.25 * b
            mid[1::2] = 0.25 * a + 0.75 * b
            new = np.vstack([pts[:1], mid, pts[-1:]])
        pts = new
    return pts


def lathe(profile_fn, seg: int) -> Mesh:
    """Revolve about +Y. profile_fn(theta) -> (k, 2) array of (rho, y) running
    from the bottom pole (rho = 0) to the top pole (rho = 0); every theta must
    give the same k. x = rho cos(theta), z = rho sin(theta)."""
    rings = []
    for j in range(seg):
        th = 2 * math.pi * j / seg
        pr = np.asarray(profile_fn(th), float)
        rings.append([[r * math.cos(th), y, r * math.sin(th)] for r, y in pr])
    rings = np.array(rings)  # (seg, k, 3)
    k = rings.shape[1]
    bottom = rings[:, 0].mean(axis=0)
    top = rings[:, -1].mean(axis=0)
    bottom[[0, 2]] = 0
    top[[0, 2]] = 0
    inner = rings[:, 1:-1]  # (seg, k-2, 3)
    v = [bottom] + list(inner.transpose(1, 0, 2).reshape(-1, 3)) + [top]
    idx = lambda i, j: 1 + i * seg + (j % seg)  # noqa: E731
    f = []
    for j in range(seg):
        f.append((0, idx(0, j), idx(0, j + 1)))
    for i in range(k - 3):
        for j in range(seg):
            a, b, c, d = idx(i, j), idx(i, j + 1), idx(i + 1, j), idx(i + 1, j + 1)
            f += [(a, c, d), (a, d, b)]
    t = len(v) - 1  # top pole
    for j in range(seg):
        f.append((t, idx(k - 3, j + 1), idx(k - 3, j)))
    m = Mesh(np.array(v, float), np.array(f, int), None)
    return m.outward().with_normals()


def sweep(path, us, vs, profile, closed_path=True) -> Mesh:
    """Sweep a closed 2D profile (k, 2) along a closed path (m, 3) with frame
    vectors us, vs (m, 3): point = path + px * u + py * v. Torus topology."""
    path, us, vs = (np.asarray(a, float) for a in (path, us, vs))
    profile = np.asarray(profile, float)
    m, k = len(path), len(profile)
    v = (path[:, None, :] + profile[None, :, 0:1] * us[:, None, :] + profile[None, :, 1:2] * vs[:, None, :]).reshape(-1, 3)
    f = []
    for i in range(m):
        i2 = (i + 1) % m
        for j in range(k):
            j2 = (j + 1) % k
            a, b, c, d = i * k + j, i * k + j2, i2 * k + j, i2 * k + j2
            f += [(a, c, d), (a, d, b)]
    return Mesh(v, np.array(f, int), None).outward().with_normals()


def ring_path(radius, seg, centre=(0, 0, 0), axis_rot=None, rx=None):
    """Circle in the XZ plane (radius scalar or (rx, rz)), returned with
    frames: u = outward radial, v = +Y (then rotated by axis_rot 3x3)."""
    R = np.eye(3) if axis_rot is None else np.asarray(axis_rot, float)
    if np.isscalar(radius):
        radius = (radius, radius)
    th = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    p = np.stack([radius[0] * np.cos(th), np.zeros(seg), radius[1] * np.sin(th)], axis=1)
    # outward normal of an ellipse
    u = np.stack([np.cos(th) / radius[0], np.zeros(seg), np.sin(th) / radius[1]], axis=1)
    u /= np.linalg.norm(u, axis=1, keepdims=True)
    vv = np.tile([0.0, 1.0, 0.0], (seg, 1))
    c = np.asarray(centre, float)
    return p @ R.T + c, u @ R.T, vv @ R.T


def circle_profile(rx, ry=None, k=12, phase=0.0):
    ry = rx if ry is None else ry
    t = np.linspace(0, 2 * math.pi, k, endpoint=False) + phase
    return np.stack([rx * np.cos(t), ry * np.sin(t)], axis=1)


def round_rect_profile(w, h, r, k_corner=3):
    """Closed rounded rectangle (w x h) with corner radius r, CCW."""
    pts = []
    cx, cy = w / 2 - r, h / 2 - r
    for (sx, sy, a0) in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(k_corner + 1):
            a = math.radians(a0 + 90 * i / k_corner)
            pts.append([sx * cx + r * math.cos(a), sy * cy + r * math.sin(a)])
    return np.array(pts)


# --- rounded box -------------------------------------------------------------
def rounded_box(half, r, m=2, splits=(1, 1, 1)) -> Mesh:
    """Box with half-extents half and rounded edges of radius r: a cube grid
    pushed out from its inner box ("clamp + normalise"), m segments per 45
    degrees of rounding, splits = flat segments per axis."""
    half = np.asarray(half, float)
    inner = half - r
    coords = []
    for ax in range(3):
        ks = [inner[ax] + r * math.tan(math.radians(45 * kk / m)) for kk in range(1, m + 1)]
        flat = list(np.linspace(-inner[ax], inner[ax], splits[ax] + 1))
        coords.append(np.array([-c for c in ks[::-1]] + flat + ks))
    verts, index, tris = [], {}, []

    def vid(p):
        key = tuple(np.round(p, 6))
        if key not in index:
            index[key] = len(verts)
            verts.append(p)
        return index[key]

    for ax in range(3):
        a1, a2 = (ax + 1) % 3, (ax + 2) % 3
        for side in (-1, 1):
            g = {}
            ca, cb = coords[a1], coords[a2]
            for i, x in enumerate(ca):
                for j, y in enumerate(cb):
                    p = np.zeros(3)
                    p[ax] = side * (inner[ax] + r)
                    p[a1] = x
                    p[a2] = y
                    g[i, j] = vid(p)
            for i in range(len(ca) - 1):
                for j in range(len(cb) - 1):
                    a, b, c, d = g[i, j], g[i + 1, j], g[i, j + 1], g[i + 1, j + 1]
                    tris += [(a, b, d), (a, d, c)]
    p = np.array(verts)
    q = np.clip(p, -inner, inner)
    dv = p - q
    dl = np.linalg.norm(dv, axis=1, keepdims=True)
    n = dv / dl
    out = q + n * r
    f = np.array(tris, int)
    fn = np.cross(out[f[:, 1]] - out[f[:, 0]], out[f[:, 2]] - out[f[:, 0]])
    flip = np.einsum("ij,ij->i", fn, out[f].mean(axis=1)) < 0
    f[flip] = f[flip][:, ::-1]
    return Mesh(out, f, n)


# --- OBJ ---------------------------------------------------------------------
def fix_corner_normals(m: Mesh, min_dot=0.15) -> Mesh:
    """Where a smooth vertex normal leans too far from one of its faces (tiny
    faces at sharp tips), give that face corner its own copy of the vertex
    with a normal bent toward the face. Positions are unchanged."""
    m.with_normals()
    v, f, n = m.v.copy(), m.f.copy(), m.n.copy()
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    extra_v, extra_n = [], []
    for k in range(3):
        d = np.einsum("ij,ij->i", fn, n[f[:, k]])
        for i in np.where(d < min_dot)[0]:
            old = n[f[i, k]]
            new = fn[i] if d[i] < -0.2 else fn[i] + old
            new = new / np.linalg.norm(new)
            extra_v.append(v[f[i, k]])
            extra_n.append(new)
            f[i, k] = len(v) + len(extra_v) - 1
    if extra_v:
        v = np.vstack([v, extra_v])
        n = np.vstack([n, extra_n])
    return Mesh(v, f, n)


def obj_lines(m: Mesh, name: str, voff=0, noff=0):
    """Return (lines, n_v, n_vn). Positions are welded so the surface is
    closed by index; normals are welded separately (smooth shading)."""
    m = fix_corner_normals(m)
    pk = np.round(m.v, 5)
    _, pidx, pinv = np.unique(pk, axis=0, return_index=True, return_inverse=True)
    nk = np.round(m.n, 4)
    _, nidx, ninv = np.unique(nk, axis=0, return_index=True, return_inverse=True)
    pinv, ninv = pinv.reshape(-1), ninv.reshape(-1)
    lines = [f"o {name}", f"g {name}"]
    for p in m.v[pidx]:
        lines.append(f"v {p[0]:.5f} {p[1]:.5f} {p[2]:.5f}")
    for n in m.n[nidx]:
        n = n / np.linalg.norm(n)
        lines.append(f"vn {n[0]:.4f} {n[1]:.4f} {n[2]:.4f}")
    lines.append("s 1")
    for a, b, c in m.f:
        lines.append("f " + " ".join(f"{pinv[x] + 1 + voff}//{ninv[x] + 1 + noff}" for x in (a, b, c)))
    return lines, len(pidx), len(nidx)


def write_obj(m: Mesh, path: str, name: str, header: str) -> None:
    lines, _, _ = obj_lines(m, name)
    with open(path, "w") as fh:
        fh.write(f"# {header}: {name}\n" + "\n".join(lines) + "\n")
