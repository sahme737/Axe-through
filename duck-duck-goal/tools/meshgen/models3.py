"""v3 pieces: glossy molded rubber duck, its hats, and the vinyl beach ball, all UV-mapped
for SurfaceAppearance PBR maps (textures from tex3.py). Same spaces as models.py:
duck space origin = collision sphere centre, duck faces -Z; ball space origin = ball centre.

UV atlas of Duck3Body_* (1024 x 1024, OBJ convention: v = 0 at the image bottom):
    body          u 0..1,     v 0.00..0.64  (lat-long around the X axis, seam under the belly,
                                             poles on the flanks under the wings)
    right wing    u 0..0.49,  v 0.66..0.96
    left wing     u 0.51..1,  v 0.66..0.96
    hidden faces  u 0..1,     v 0.97..1.00  (wing undersides, tiny)
Ball3_* (1024 x 1024): every gore but the logo gore shares one lune island (u 0..0.45), the logo
gore has its own (u 0.47..0.92), caps share a disc (u 0.93..1, v 0.5..0.57), hidden walls a strip.
"""
from __future__ import annotations

import math
import os

import numpy as np

from smooth import (Mesh, Rx, T, chaikin, frame, geodesic, grad, lathe, merge, norm, project, refine,
                    scaled, sd_capsule, sd_ellipsoid, sd_round_cone, sd_sphere, shrinkwrap, smax, smin,
                    flipped_faces)
from uvmesh import UVMesh, planar_uv, uv_merge

R3 = lambda m: m[:3, :3]  # noqa: E731

HEAD_C = np.array([0.0, 1.55, -0.9])
BODY_C = np.array([0.0, 0.45, 0.05])  # ray centre of the body grid
BODY_V = (0.0, 0.64)
WING_V = (0.66, 0.96)
HIDDEN_V = (0.97, 1.0)


# --------------------------------------------------------------------------
# body shape
# --------------------------------------------------------------------------
def body_sdf():
    main = sd_ellipsoid((0, -0.12, 0.12), (1.46, 0.98, 1.78))
    # raised, forward chest
    chest = sd_ellipsoid((0, 0.16, -0.74), (1.26, 1.06, 1.12))
    belly = sd_ellipsoid((0, -0.42, -0.2), (1.3, 0.62, 1.35))
    # upturned tail: a pinched round cone rising to a soft point
    tail = scaled(sd_round_cone((0, 0.18, 0.85), (0, 1.42, 1.93), 0.86, 0.17), (0, 0.6, 1.5), (0.82, 1, 1))
    neck = sd_capsule((0, 0.55, -0.66), (0, 1.3, -0.86), 0.74)
    head = sd_ellipsoid(HEAD_C, (1.02, 0.98, 1.0))
    cheeks = sd_ellipsoid(HEAD_C + np.array([0, -0.18, -0.25]), (1.04, 0.72, 0.78))
    b = smin(0.6, main, chest)
    b = smin(0.5, b, belly)
    b = smin(0.55, b, tail)
    b = smin(0.5, b, neck)
    hd = smin(0.25, head, cheeks)
    return smin(0.35, b, hd)


def _ray_surface(sdf, c, dirs, reach=3.6, steps=260):
    ts = np.linspace(0, reach, steps)
    pts = c + dirs[:, None, :] * ts[None, :, None]
    d = sdf(pts.reshape(-1, 3)).reshape(len(dirs), steps)
    inside = d < 0
    last = steps - 1 - np.argmax(inside[:, ::-1], axis=1)
    lo, hi = ts[last], ts[np.minimum(last + 1, steps - 1)]
    for _ in range(40):
        mid = (lo + hi) / 2
        m = sdf(c + dirs * mid[:, None]) < 0
        lo, hi = np.where(m, mid, lo), np.where(m, hi, mid)
    crossings = (np.diff(inside.astype(int), axis=1) != 0).sum(axis=1)
    return c + dirs * lo[:, None], crossings


def _dirs(th, ph):
    """Lat-long around the X axis: th from +X (0) to -X (pi); ph = 0 points down (-Y),
    increasing toward the front (-Z) first."""
    th, ph = np.meshgrid(th, ph, indexing="ij")
    x = np.cos(th)
    s = np.sin(th)
    y = -s * np.cos(ph)
    z = -s * np.sin(ph)
    return np.stack([x, y, z], axis=-1)


def _equalise(P, axis, n_out):
    """Parameter values (0..1) that space the grid evenly by mean arc length along axis."""
    seg = np.linalg.norm(np.diff(P, axis=axis), axis=-1)
    mean = seg.mean(axis=1 - axis)
    cum = np.concatenate([[0], np.cumsum(mean)])
    cum /= cum[-1]
    src = np.linspace(0, 1, len(cum))
    return np.interp(np.linspace(0, 1, n_out), cum, src)


def body_grid(lat=44, lon=112):
    sdf = body_sdf()
    c = BODY_C
    # fine survey to equalise spacing
    ft, fp = np.linspace(0, math.pi, 91), np.linspace(0, 2 * math.pi, 181)
    D = _dirs(ft, fp).reshape(-1, 3)
    P, _ = _ray_surface(sdf, c, D)
    P = P.reshape(len(ft), len(fp), 3)
    # equalise: but keep the poles tight (they hide under the wings), so blend toward uniform angle
    tq = _equalise(P, 0, lat + 1)
    pq = _equalise(P, 1, lon + 1)
    th = np.interp(tq, np.linspace(0, 1, len(ft)), ft)
    ph = np.interp(pq, np.linspace(0, 1, len(fp)), fp)
    G = _dirs(th, ph)
    pts, cross = _ray_surface(sdf, c, G.reshape(-1, 3))
    multi = int((cross > 1).sum())
    pts = project(sdf, pts, 6).reshape(lat + 1, lon + 1, 3)
    pts[:, -1] = pts[:, 0]
    v, uv, f = [], [], []
    idx = -np.ones((lat + 1, lon + 1), int)
    vlo, vhi = BODY_V
    # interior rows (seam column duplicated with u = 1)
    for i in range(1, lat):
        for j in range(lon + 1):
            idx[i, j] = len(v)
            v.append(pts[i, j])
            uv.append((j / lon, vlo + (vhi - vlo) * (1 - i / lat)))
    for j in range(lon):
        # pole fans: one pole copy per wedge, u in the middle of the wedge
        a = len(v)
        v.append(pts[0, 0])
        uv.append(((j + 0.5) / lon, vhi))
        f.append((a, idx[1, j], idx[1, j + 1]))
        b = len(v)
        v.append(pts[lat, 0])
        uv.append(((j + 0.5) / lon, vlo))
        f.append((b, idx[lat - 1, j + 1], idx[lat - 1, j]))
    for i in range(1, lat - 1):
        for j in range(lon):
            a, b2, cc, d = idx[i, j], idx[i, j + 1], idx[i + 1, j], idx[i + 1, j + 1]
            f += [(a, cc, d), (a, d, b2)]
    v = np.array(v)
    f = np.array(f, int)
    # orient outward
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if np.einsum("ij,ij->i", fn, v[f].mean(axis=1) - c).sum() < 0:
        f = f[:, ::-1]
    n = grad(sdf, v)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return UVMesh(v, f, n, np.array(uv)), multi


# --------------------------------------------------------------------------
# wings: molded plates conforming to the body side, separate piece (cutscene flaps it)
# --------------------------------------------------------------------------
WING_OUTLINE = [(-0.62, 0.34), (-0.48, 0.66), (-0.12, 0.83), (0.45, 0.86), (0.95, 0.95), (1.24, 1.1),
                (1.34, 1.04), (1.22, 0.9), (1.38, 0.8), (1.3, 0.68), (1.16, 0.62), (1.28, 0.5), (1.18, 0.4),
                (1.02, 0.36), (1.06, 0.24), (0.92, 0.15), (0.5, -0.06), (0.05, -0.2),
                (-0.36, -0.15), (-0.58, 0.06)]
WING_C2 = np.array([0.32, 0.38])  # (z, y) star centre of the outline
WING_RECT = (-0.7, -0.3, 1.5, 1.2)  # (z0, y0, z1, y1) -> UV island


def wing_outline():
    return chaikin(np.array(WING_OUTLINE), 2, closed=True)


def poly_dist(pts, poly):
    """Unsigned distance from 2D points to a closed polyline."""
    a = poly
    b = np.roll(poly, -1, axis=0)
    ab = b - a
    pa = pts[:, None, :] - a[None]
    t = np.clip(np.einsum("nkj,kj->nk", pa, ab) / np.einsum("kj,kj->k", ab, ab), 0, 1)
    d = pa - t[..., None] * ab[None]
    return np.sqrt((d ** 2).sum(-1)).min(axis=1)


def _outline_radius(poly, c2, angles):
    """Distance from c2 to the outline along each angle (outline is star-shaped about c2)."""
    out = []
    a = poly - c2
    b = np.roll(a, -1, axis=0)
    for t in angles:
        d = np.array([math.cos(t), math.sin(t)])
        best = None
        for p, q in zip(a, b):
            e = q - p
            den = d[0] * (-e[1]) - d[1] * (-e[0])
            if abs(den) < 1e-12:
                continue
            s = (p[0] * (-e[1]) - p[1] * (-e[0])) / den
            w = (d[0] * p[1] - d[1] * p[0]) / den
            if s > 0 and -1e-9 <= w <= 1 + 1e-9:
                best = s if best is None else min(best, s)
        out.append(best)
    return np.array(out)


def body_side_point(sdf, z, y, side):
    """Outermost body surface point on the line (*, y, z) toward side*X, and its normal."""
    starts = np.stack([np.zeros_like(z), y, z], axis=1)
    dirs = np.tile([side * 1.0, 0, 0], (len(z), 1))
    ts = np.linspace(0, 2.2, 300)
    pts = starts[:, None, :] + dirs[:, None, :] * ts[None, :, None]
    d = sdf(pts.reshape(-1, 3)).reshape(len(z), len(ts))
    inside = d < 0
    last = len(ts) - 1 - np.argmax(inside[:, ::-1], axis=1)
    lo, hi = ts[last], ts[np.minimum(last + 1, len(ts) - 1)]
    for _ in range(30):
        mid = (lo + hi) / 2
        m = sdf(starts + dirs * mid[:, None]) < 0
        lo, hi = np.where(m, mid, lo), np.where(m, hi, mid)
    p = starts + dirs * lo[:, None]
    n = grad(sdf, p)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return p, n


def wing_offset(z, y, d):
    """Height of the wing's outer surface above the body: rounded bevel at the outline, a soft
    dome, and the feather tip lifting off the body toward the tail."""
    re = 0.075
    dd = np.minimum(d, re)
    bevel = np.sqrt(np.maximum(re * re - (re - dd) ** 2, 0))
    dome = 0.085 * np.clip(d / 0.5, 0, 1) ** 0.7
    tip = np.clip((z - 0.55) / 0.8, 0, 1)
    lift = 0.12 * tip * tip * (3 - 2 * tip)
    return 0.012 + bevel + dome + lift


def wing_frame(z, y):
    """Map the right-wing outline to its UV island rect (u from z, v from y)."""
    z0, y0, z1, y1 = WING_RECT
    s = max(z1 - z0, y1 - y0)
    return (z - z0) / s, (y - y0) / s


def wing(side: int, rings_out=None, nang=56) -> UVMesh:
    sdf = body_sdf()
    poly = wing_outline()
    angles = np.linspace(0, 2 * math.pi, nang, endpoint=False)
    R = _outline_radius(poly, WING_C2, angles)
    if rings_out is None:
        rings_out = [0.0, 0.18, 0.36, 0.52, 0.65, 0.76, 0.85, 0.91, 0.95, 0.975, 0.992, 1.0]
    dirs = np.stack([np.cos(angles), np.sin(angles)], axis=1)

    def ring_pts(s):
        return WING_C2 + dirs * (R * s)[:, None]

    # island placement
    u0, u1 = (0.0, 0.49) if side > 0 else (0.51, 1.0)
    v0, v1 = WING_V

    def to_island(zy):
        a, b = wing_frame(zy[:, 0], zy[:, 1])
        if side < 0:
            a = 1 - a  # keep the left wing's texture handed like the right one (mirror image)
        return np.stack([u0 + a * (u1 - u0), v0 + b * (v1 - v0)], axis=1)

    # outer surface
    zy_rings = [WING_C2[None]] + [ring_pts(s) for s in rings_out[1:]]
    zy_all = np.vstack(zy_rings)
    pb, nb = body_side_point(sdf, zy_all[:, 0], zy_all[:, 1], side)
    d = poly_dist(zy_all, poly)
    off = wing_offset(zy_all[:, 0], zy_all[:, 1], d)
    outer = pb + nb * off[:, None]
    f = []
    for j in range(nang):
        f.append((0, 1 + j, 1 + (j + 1) % nang))
    for r in range(len(rings_out) - 2):
        b0, b1 = 1 + r * nang, 1 + (r + 1) * nang
        for j in range(nang):
            a, b, c, dd = b0 + j, b0 + (j + 1) % nang, b1 + j, b1 + (j + 1) % nang
            f += [(a, c, dd), (a, dd, b)]
    f = np.array(f, int)
    m_out = UVMesh(outer, f, None, to_island(zy_all))
    # orient outward (normal toward side*X roughly)
    fn = np.cross(outer[f[:, 1]] - outer[f[:, 0]], outer[f[:, 2]] - outer[f[:, 0]])
    if (fn[:, 0] * side).sum() < 0:
        m_out.f = m_out.f[:, ::-1]
    m_out.with_normals()
    # inner (embedded) surface: coarse
    rings_in = [0.0, 0.5, 1.0]
    zy_in = np.vstack([WING_C2[None]] + [ring_pts(s) for s in rings_in[1:]])
    pbi, nbi = body_side_point(sdf, zy_in[:, 0], zy_in[:, 1], side)
    inner = pbi - nbi * 0.09
    fi = []
    for j in range(nang):
        fi.append((0, 1 + (j + 1) % nang, 1 + j))
    b0, b1 = 1, 1 + nang
    for j in range(nang):
        a, b, c, dd = b0 + j, b0 + (j + 1) % nang, b1 + j, b1 + (j + 1) % nang
        fi += [(a, dd, c), (a, b, dd)]
    fi = np.array(fi, int)
    if not (m_out.f[0] == (0, 1, 2)).all():
        pass
    hu0 = 0.0 if side > 0 else 0.5
    q = np.stack(wing_frame(zy_in[:, 0], zy_in[:, 1]), axis=1)
    uv_in = np.stack([hu0 + 0.02 + q[:, 0] * 0.1, HIDDEN_V[0] + 0.004 + q[:, 1] * 0.02], axis=1)
    m_in = UVMesh(inner, fi if (fn[:, 0] * side).sum() >= 0 else fi[:, ::-1], None, uv_in)
    m_in.with_normals()
    # rim strip between the outer boundary and the inner boundary
    ob = outer[-nang:]
    ib = inner[-nang:]
    sv = np.vstack([ob, ib])
    sf = []
    for j in range(nang):
        a, b, c, dd = j, (j + 1) % nang, nang + j, nang + (j + 1) % nang
        sf += [(a, c, dd), (a, dd, b)]
    sf = np.array(sf, int)
    if (fn[:, 0] * side).sum() < 0:
        sf = sf[:, ::-1]
    us = np.concatenate([np.arange(nang) / nang, np.arange(nang) / nang])
    uv_s = np.stack([hu0 + 0.15 + us * 0.33, np.r_[np.full(nang, HIDDEN_V[1] - 0.004), np.full(nang, HIDDEN_V[1] - 0.012)]], axis=1)
    m_s = UVMesh(sv, sf, None, uv_s)
    # strip normals: average of outer edge normal and outward horizontal
    m_s.with_normals()
    m = uv_merge(m_out, m_in, m_s)
    return m


def wings() -> UVMesh:
    return uv_merge(wing(1), wing(-1))


# --------------------------------------------------------------------------
# beak (open), mouth, eyes
# --------------------------------------------------------------------------
def wrap(sdf, centre, freq, reach=3.0, relax=12, stretch=None, rot=None, refine_tol=0.0) -> Mesh:
    base = geodesic(freq)
    if stretch is not None:
        Rm = np.eye(3) if rot is None else np.asarray(rot, float)
        base = Mesh(base.v * np.asarray(stretch, float) @ Rm.T, base.f, None)
    for r in sorted({relax, relax // 2, relax // 4, 0}, reverse=True):
        m = shrinkwrap(sdf, centre, base, reach=reach, relax=r)
        if refine_tol:
            m = refine(m, sdf, refine_tol)
        if not flipped_faces(m):
            return m
    raise ValueError("shrinkwrap produced flipped faces")


def beak_upper_sdf():
    tilt = R3(Rx(math.radians(-9)))  # tip up
    bill = sd_ellipsoid((0, 1.37, -1.95), (0.6, 0.165, 0.56), tilt)
    ridge = sd_ellipsoid((0, 1.45, -1.86), (0.26, 0.15, 0.5), tilt)
    root = sd_ellipsoid((0, 1.4, -1.66), (0.5, 0.22, 0.3))
    b = smin(0.12, bill, ridge)
    b = smin(0.15, b, root)
    # flatten the underside a little so the open mouth reads
    cut = sd_ellipsoid((0, 1.12, -1.95), (0.7, 0.16, 0.75), tilt)
    return smax(0.08, b, cut)


def beak_lower_sdf():
    tilt = R3(Rx(math.radians(24)))  # tip down: open
    bill = sd_ellipsoid((0, 1.0, -1.88), (0.47, 0.11, 0.5), tilt)
    root = sd_ellipsoid((0, 1.08, -1.62), (0.42, 0.16, 0.26))
    return smin(0.12, bill, root)


def mouth_sdf():
    return sd_ellipsoid((0, 1.17, -1.78), (0.42, 0.2, 0.42))


EYE_DIR = (0.37, 0.36, -0.8)  # direction from HEAD_C (x mirrored)
EYE_R = 0.3  # eyeball radius
EYE_PROTRUDE = 0.15


def eye_geom(s: int):
    n = norm((s * EYE_DIR[0], EYE_DIR[1], EYE_DIR[2]))
    sdf = body_sdf()
    ts = np.linspace(0.2, 1.6, 400)
    d = sdf(HEAD_C + n[None] * ts[:, None])
    t_s = ts[np.argmax(d > 0)]
    ps = HEAD_C + n * t_s
    c = ps - n * (EYE_R - EYE_PROTRUDE)
    gaze = norm((s * 0.22, 0.04, -1.0))
    return c, gaze


def _axis_xf(c, axis):
    F = frame(axis)
    r = F[:, 0]
    y = norm(axis)
    z = np.cross(r, y)
    M = np.eye(4)
    M[:3, 0], M[:3, 1], M[:3, 2], M[:3, 3] = r, y, z, c
    return M


def eye_cap(c, axis, R, alpha, back, seg=40, k=10):
    """Spherical cap (radius R about c, half-angle alpha about axis), closed by a flat back
    disc at depth `back` below the rim: an iris or pupil decal with real thickness."""
    def prof(_th):
        yr = R * math.cos(alpha)
        pts = [(0.0, yr - back), (R * math.sin(alpha) * 0.97, yr - back)]
        for a in np.linspace(alpha, 0, k):
            pts.append((R * math.sin(a), R * math.cos(a)))
        pts[-1] = (0.0, R)
        return np.array(pts)
    return lathe(prof, seg).transform(_axis_xf(c, axis))


def face() -> dict:
    out = {}
    up = wrap(beak_upper_sdf(), (0, 1.38, -1.9), 10, reach=1.5, stretch=(1.1, 0.35, 1), refine_tol=0.006)
    lo = wrap(beak_lower_sdf(), (0, 1.02, -1.85), 9, reach=1.5, stretch=(1.0, 0.3, 1), refine_tol=0.006)
    mo = wrap(mouth_sdf(), (0, 1.17, -1.78), 7, reach=1.2, stretch=(1.0, 0.4, 1))
    out["Duck3BeakUpper"] = planar_uv(up, (0, 2))
    out["Duck3BeakLower"] = planar_uv(lo, (0, 2))
    out["Duck3Mouth"] = planar_uv(mo, (0, 2))
    whites, irises, pupils, shines = [], [], [], []
    for s in (-1, 1):
        c, g = eye_geom(s)
        whites.append(wrap(sd_sphere(c, EYE_R), c, 8, reach=0.6, relax=0))
        irises.append(eye_cap(c, g, EYE_R + 0.008, math.radians(37), 0.035))
        pupils.append(eye_cap(c, g, EYE_R + 0.016, math.radians(17), 0.03, seg=32, k=6))
        # sharp highlight up and out from the pupil
        hd = norm(g + np.array([s * 0.05, 0.42, 0]) + np.array([0, 0, 0]))
        hc = c + hd * (EYE_R + 0.02)
        shines.append(wrap(sd_ellipsoid(hc, (0.045, 0.045, 0.02), frame(hd)), hc, 3, reach=0.2, relax=0))
    out["Duck3EyeWhites"] = planar_uv(merge(*whites), (0, 1))
    out["Duck3Iris"] = planar_uv(merge(*irises), (0, 1))
    out["Duck3Pupils"] = planar_uv(merge(*pupils), (0, 1))
    out["Duck3EyeShine"] = planar_uv(merge(*shines), (0, 1))
    return out


DUCK_A_NPZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "duck_a.npz")
DUCK_A_DUCK = ["Duck3Body", "Duck3Wings", "Duck3BeakUpper", "Duck3BeakLower", "Duck3Mouth", "Duck3EyeWhites",
               "Duck3Iris", "Duck3Pupils", "Duck3EyeShine"]
DUCK_A_HATS = ["Hat3Mohawk", "Hat3GogglesStrap", "Hat3GogglesLenses"]


def _duck_a(names) -> dict | None:
    """Pieces of duck A ("Trailer match" v2), exported by tools/blender/duck/export_game.py into
    duck_a.npz (duck space, already low-poly; Duck3Body carries the atlas UVs of Duck3Body_*.png).
    The other pieces are plain-colour SpecialMeshes: their UVs only need to exist."""
    if not os.path.exists(DUCK_A_NPZ):
        return None
    z = np.load(DUCK_A_NPZ)
    out = {}
    for name in names:
        v, f, n = z[name + "_v"], z[name + "_f"], z[name + "_n"]
        if name + "_uv" in z:
            out[name] = UVMesh(v, f, n, z[name + "_uv"])
        else:
            m = planar_uv(Mesh(v, f, n), (0, 1), rect=(0.97, 0.97, 1.0, 1.0))
            out[name] = m
    return out


def duck3_procedural() -> dict:
    """The first v3 duck (rejected 2026-12-10), kept for reference."""
    body, multi = body_grid()
    assert multi == 0, f"body grid: {multi} rays cross the surface more than once"
    out = {"Duck3Body": body, "Duck3Wings": wings()}
    out.update(face())
    return out


def duck3() -> dict:
    return _duck_a(DUCK_A_DUCK) or duck3_procedural()


# --------------------------------------------------------------------------
# hats
# --------------------------------------------------------------------------
def hat_mohawk3() -> UVMesh:
    spikes = []
    angles = [52, 26, 0, -26, -52]
    lengths = [0.55, 0.72, 0.8, 0.72, 0.56]
    for a, L in zip(angles, lengths):
        ar = math.radians(a)
        dvec = np.array([0, math.cos(ar), -math.sin(ar)])
        sb = math.radians(a - 14)
        ax = np.array([0, math.cos(sb), -math.sin(sb)])
        b = HEAD_C + dvec * 0.8
        tip = b + ax * (L + 0.1)
        cone = sd_round_cone(b, tip, 0.4, 0.19)
        sdf = scaled(cone, b, (0.7, 1, 1))
        F = frame(np.cross(ax, (1, 0, 0)), ax)
        spikes.append(wrap(sdf, b + ax * L * 0.45, 6, reach=2.2, stretch=(0.2, L * 0.6, 0.35), rot=F, refine_tol=0.008))
    return planar_uv(merge(*spikes), (2, 1))


def sweep_open(path, ups, profile):
    """Sweep a closed 2D profile (k, 2) along an open 3D path; flat-capped ends.
    Profile x runs along `side` = cross(tangent, up), y along up."""
    path = np.asarray(path, float)
    n = len(path)
    k = len(profile)
    tang = np.gradient(path, axis=0)
    tang /= np.linalg.norm(tang, axis=1, keepdims=True)
    v = []
    for i in range(n):
        up = ups[i] - np.dot(ups[i], tang[i]) * tang[i]
        up /= np.linalg.norm(up)
        side = np.cross(tang[i], up)
        for px, py in profile:
            v.append(path[i] + side * px + up * py)
    f = []
    for i in range(n - 1):
        for j in range(k):
            a, b = i * k + j, i * k + (j + 1) % k
            c, d = a + k, b + k
            f += [(a, b, d), (a, d, c)]
    v = list(v)
    c0 = len(v)
    v.append(path[0])
    c1 = len(v)
    v.append(path[-1])
    for j in range(k):
        f.append((c0, (j + 1) % k, j))
        f.append((c1, (n - 1) * k + j, (n - 1) * k + (j + 1) % k))
    m = Mesh(np.array(v), np.array(f, int), None)
    return m.outward()


GOG_FWD = norm((0, 0.36, -0.8))


def _gog_dir(ax, ay):
    F = frame(GOG_FWD)
    r, u = F[:, 0], F[:, 1]
    return norm(GOG_FWD + math.tan(ax) * r + math.tan(ay) * u)


def gog_contour(n=72):
    """Mask outline in angular coords (ax, ay) around GOG_FWD: rounded, wide, notched over the beak."""
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    A, B = math.radians(47), math.radians(25)
    p = 3.2
    c, s = np.cos(t), np.sin(t)
    ax = A * np.sign(c) * np.abs(c) ** (2 / p)
    ay = B * np.sign(s) * np.abs(s) ** (2 / p)
    # nose notch at the bottom middle, slight dip at the top middle
    w = np.exp(-(ax / math.radians(15)) ** 2)
    ay = np.where(s < 0, ay + math.radians(11) * w * (-s), ay - math.radians(3) * w * s)
    return np.stack([ax, ay], axis=1)


def hat_goggles3() -> dict:
    cont = gog_contour()
    R_RIM = 1.1
    path = np.array([HEAD_C + _gog_dir(a, b) * R_RIM for a, b in cont])
    # rim: chunky rounded tube, its 'up' is radial from the head centre
    k = 14
    tk = np.linspace(0, 2 * math.pi, k, endpoint=False)
    # chunky rounded-square rubber rim (superellipse)
    prof = np.stack([0.115 * np.sign(np.cos(tk)) * np.abs(np.cos(tk)) ** 0.6,
                     0.15 * np.sign(np.sin(tk)) * np.abs(np.sin(tk)) ** 0.6], axis=1)
    # closed sweep
    nP = len(path)
    tang = np.roll(path, -1, axis=0) - np.roll(path, 1, axis=0)
    tang /= np.linalg.norm(tang, axis=1, keepdims=True)
    v = []
    for i in range(nP):
        up = path[i] - HEAD_C
        up -= np.dot(up, tang[i]) * tang[i]
        up /= np.linalg.norm(up)
        side = np.cross(tang[i], up)
        for px, py in prof:
            v.append(path[i] + side * px + up * py)
    f = []
    for i in range(nP):
        for j in range(k):
            a, b = i * k + j, i * k + (j + 1) % k
            c, d = ((i + 1) % nP) * k + j, ((i + 1) % nP) * k + (j + 1) % k
            f += [(a, b, d), (a, d, c)]
    rim = Mesh(np.array(v), np.array(f, int), None)
    if rim.volume() < 0:
        rim = rim.flip()
    rim.n = None
    rim.with_normals()
    # strap: arc around the back of the head at the mask's side height
    left, right = cont[np.argmin(cont[:, 0])], cont[np.argmax(cont[:, 0])]
    pl = HEAD_C + _gog_dir(*left) * 1.0
    yb = pl[1]
    rr = math.sqrt(max(1.0 - (yb - HEAD_C[1]) ** 2, 0.5)) + 0.05
    a0 = math.atan2(pl[0] - HEAD_C[0], -(pl[2] - HEAD_C[2]))  # azimuth from front
    a0 = abs(a0) - 0.12
    az = np.linspace(a0, 2 * math.pi - a0, 60)
    spath = np.stack([HEAD_C[0] + rr * np.sin(az), np.full_like(az, yb), HEAD_C[2] - rr * np.cos(az)], axis=1)
    ups = np.tile([0, 1.0, 0], (len(az), 1))
    sp = np.array([(0.05 * math.cos(t), 0.13 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 12, endpoint=False)])
    # sweep_open's side axis = cross(tangent, up); ensure profile x is the thin, radial direction
    strap = sweep_open(spath, ups, sp)
    strap.n = None
    strap.with_normals()
    # lens: thin curved visor spanning the rim
    nang = len(cont)
    rings = [0.0, 0.25, 0.5, 0.7, 0.85, 0.95, 1.0]
    R_OUT, R_IN = 1.215, 1.19
    lv, lf = [], []
    for R_ in (R_OUT, R_IN):
        base = len(lv)
        lv.append(HEAD_C + GOG_FWD * R_)
        for s in rings[1:]:
            for a, b in cont:
                lv.append(HEAD_C + _gog_dir(a * s * 0.93, b * s * 0.93) * R_)
        inv = R_ == R_IN
        for j in range(nang):
            tri = (base, base + 1 + j, base + 1 + (j + 1) % nang)
            lf.append(tri[::-1] if inv else tri)
        for r in range(len(rings) - 2):
            b0, b1 = base + 1 + r * nang, base + 1 + (r + 1) * nang
            for j in range(nang):
                a, b, c, d = b0 + j, b0 + (j + 1) % nang, b1 + j, b1 + (j + 1) % nang
                q = [(a, c, d), (a, d, b)]
                lf += [t[::-1] for t in q] if inv else q
    half = len(lv) // 2
    ob0, ib0 = 1 + (len(rings) - 2) * nang, half + 1 + (len(rings) - 2) * nang
    for j in range(nang):
        a, b = ob0 + j, ob0 + (j + 1) % nang
        c, d = ib0 + j, ib0 + (j + 1) % nang
        lf += [(a, d, b), (a, c, d)]
    lens = Mesh(np.array(lv), np.array(lf, int), None).outward()
    lens.with_normals()
    return {"Hat3GogglesStrap": planar_uv(merge(rim, strap), (0, 1)), "Hat3GogglesLenses": planar_uv(lens, (0, 1))}


def hats3() -> dict:
    a = _duck_a(DUCK_A_HATS)
    if a:
        return a
    out = {"Hat3Mohawk": hat_mohawk3()}
    out.update(hat_goggles3())
    return out


# --------------------------------------------------------------------------
# beach ball: same five pieces as v2, sharing one UV layout
# --------------------------------------------------------------------------
BALL_R = 5.5
GORES = 6
LOGO_GORE = 1  # a white gore (v2: white = 1, 3, 5)
LUNE_A = (0.0, 0.45)
LUNE_B = (0.47, 0.92)
CAP_RECT = (0.93, 0.50, 1.0, 0.57)
WALL_RECT = (0.93, 0.02, 1.0, 0.45)
CAP_TH = math.radians(13)


def _sph(th, ph):
    return np.array([math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph)])


def ball_gore3(k: int, lon=10, lat=40, R=BALL_R) -> UVMesh:
    p0 = 2 * math.pi * k / GORES
    p1 = 2 * math.pi * (k + 1) / GORES
    pm = (p0 + p1) / 2
    ua, ub = LUNE_B if k == LOGO_GORE else LUNE_A
    v, n, uv, f = [], [], [], []
    ring = {}
    for i in range(1, lat):
        th = math.pi * i / lat
        for j in range(lon + 1):
            ph = p0 + (p1 - p0) * j / lon
            ring[i, j] = len(v)
            d = _sph(th, ph)
            v.append(d * R)
            n.append(d)
            uv.append((ua + (ub - ua) * j / lon, 1 - i / lat))
    for j in range(lon):
        a = len(v)
        v.append(_sph(0, 0) * R)
        n.append(_sph(0, 0))
        uv.append((ua + (ub - ua) * (j + 0.5) / lon, 1.0))
        f.append((a, ring[1, j], ring[1, j + 1]))
        b = len(v)
        v.append(_sph(math.pi, 0) * R)
        n.append(_sph(math.pi, 0))
        uv.append((ua + (ub - ua) * (j + 0.5) / lon, 0.0))
        f.append((b, ring[lat - 1, j], ring[lat - 1, j + 1]))
    for i in range(1, lat - 1):
        for j in range(lon):
            a, b, c, d = ring[i, j], ring[i, j + 1], ring[i + 1, j], ring[i + 1, j + 1]
            f += [(a, c, d), (a, d, b)]
    wu0, wv0, wu1, wv1 = WALL_RECT
    for ph, sgn in ((p0, -1), (p1, 1)):
        wn = np.array([-math.sin(ph), 0, math.cos(ph)]) * sgn
        o = len(v)
        v.append(_sph(math.pi / 2, pm) * R * 0.01)
        n.append(wn)
        uv.append((wu0 + 0.002, (wv0 + wv1) / 2))
        for i in range(lat + 1):
            th = math.pi * i / lat
            v.append(_sph(th, ph) * R)
            n.append(wn)
            uv.append((wu0 + (wu1 - wu0) * (0.3 + 0.7 * math.sin(th)), wv0 + (wv1 - wv0) * (1 - i / lat)))
        for i in range(lat):
            f.append((o, o + 1 + i, o + 2 + i))
    v = np.array(v)
    f = np.array(f, int)
    inside = _sph(math.pi / 2, pm) * R * 0.5
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    flip = np.einsum("ij,ij->i", fn, v[f].mean(axis=1) - inside) < 0
    f[flip] = f[flip][:, ::-1]
    return UVMesh(v, f, np.array(n), np.array(uv))


def ball_cap3(sign: int, R=BALL_R) -> UVMesh:
    thc = CAP_TH
    ro, ri = R * 1.010, R * 0.985

    def profile(_th):
        pts = [(0, ri)]
        for t in (0.5, 1.0):
            a = thc * t
            pts.append((ri * math.sin(a), ri * math.cos(a)))
        e = thc + math.radians(0.6)
        rm = (ro + ri) / 2
        pts.append((rm * math.sin(e), rm * math.cos(e)))
        for t in (1.0, 0.85, 0.7, 0.55, 0.4, 0.25, 0.1):
            a = thc * t
            pts.append((ro * math.sin(a), ro * math.cos(a)))
        pts.append((0, ro))
        return pts

    m = lathe(profile, 48)
    m.with_normals()
    cu0, cv0, cu1, cv1 = CAP_RECT
    rmax = R * math.sin(thc) * 1.02
    uv = np.stack([cu0 + (cu1 - cu0) * (0.5 + 0.5 * m.v[:, 0] / rmax),
                   cv0 + (cv1 - cv0) * (0.5 + 0.5 * m.v[:, 2] / rmax)], axis=1)
    um = UVMesh(m.v, m.f, m.n, uv)
    if sign < 0:
        um = um.transform(Rx(math.pi))
    return um


def ball3() -> dict:
    g = [ball_gore3(k) for k in range(GORES)]
    return {
        "Ball3PanelA": g[0],
        "Ball3PanelB": g[2],
        "Ball3PanelC": g[4],
        "Ball3PanelWhite": uv_merge(g[1], g[3], g[5]),
        "Ball3Cap": uv_merge(ball_cap3(1), ball_cap3(-1)),
    }


# --------------------------------------------------------------------------
# goal wave ring: unit ring in the XY plane facing -Z, centred on the origin
# --------------------------------------------------------------------------
def goal_wave_ring(seg=160, k=6) -> UVMesh:
    """Major radius exactly 1.0 (tube centre line). Flattened tube 0.03 wide (radial) and 0.012
    deep (Z), with a foamy wobble on its outer edge. Luau scales copies to the funnel radius."""
    th = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    rng = np.random.default_rng(7)
    wob = np.zeros(seg)
    for h in (5, 9, 14, 23, 37):
        wob += rng.uniform(0.3, 1.0) / math.sqrt(h) * np.cos(h * th + rng.uniform(0, 2 * math.pi))
    wob = wob / np.abs(wob).max()
    t = np.linspace(0, 2 * math.pi, k, endpoint=False) + math.pi / k
    v, uv, f = [], [], []
    for i in range(seg):
        c, s = math.cos(th[i]), math.sin(th[i])
        for j in range(k):
            pr = 0.015 * math.cos(t[j])
            if pr > 0:
                pr *= 1 + 0.55 * wob[i]  # outer (leading) edge frays
            pz = 0.006 * math.sin(t[j])
            rad = 1.0 + pr
            v.append((rad * c, rad * s, pz))
            uv.append((i / seg, j / k))
    for i in range(seg):
        for j in range(k):
            a, b = i * k + j, i * k + (j + 1) % k
            c2, d = ((i + 1) % seg) * k + j, ((i + 1) % seg) * k + (j + 1) % k
            f += [(a, b, d), (a, d, c2)]
    m = Mesh(np.array(v), np.array(f, int), None)
    if m.volume() < 0:
        m = m.flip()
    m.n = None
    m.with_normals()
    return UVMesh(m.v, m.f, m.n, np.array(uv))


def all_models3() -> dict:
    from goalwater import goal_water  # the whirlpool shells (Config.Goal.Whirlpool)

    return {"Duck3": duck3(), "Hats3": hats3(), "Ball3": ball3(), "GoalFx": {"GoalWaveRing": goal_wave_ring()},
            "GoalWater": goal_water()}
