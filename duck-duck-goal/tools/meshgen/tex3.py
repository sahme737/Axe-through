"""Bake the v3 PBR maps (Roblox SurfaceAppearance) into assets/textures/pbr.

    python3 tools/meshgen/tex3.py

Duck3Body_{Color,Normal,Roughness,Metalness}.png  1024^2, worn by Duck3Body AND Duck3Wings (one atlas)
Ball3_{Color,Normal,Roughness,Metalness}.png      1024^2, worn by all five Ball3 pieces
GoalFoam_Color.png                                512^2 tileable white foam streaks on transparent

Colour maps are for AlphaMode = Overlay: alpha 0 shows the part colour (team / shop / panel colour),
partial alpha lays a warm darker airbrush tone over it. Paint and relief are functions of the 3D
surface point (each texel is rasterised back to its 3D position), so chart seams don't show.
Normal maps are tangent space, OpenGL / +Y (green = +V), as Roblox and three.js expect.
"""
from __future__ import annotations

import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import models3 as M  # noqa: E402
from smooth import chaikin  # noqa: E402
from uvmesh import tangents  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures", "pbr")
SIZE = 1024

STROKE = np.array([204, 84, 4]) / 255.0  # warm orange: orange on yellow, deeper red-orange on red
DARK = np.array([66, 30, 10]) / 255.0  # crease / contact shade


# --------------------------------------------------------------------------
# rasteriser: texel -> 3D point, normal, tangent frame
# --------------------------------------------------------------------------
def rasterise(meshes, size=SIZE):
    P = np.zeros((size, size, 3))
    N = np.zeros((size, size, 3))
    Tg = np.zeros((size, size, 3))
    Bt = np.zeros((size, size, 3))
    ID = np.full((size, size), -1, int)
    for mid, m in enumerate(meshes):
        m.with_normals()
        T, B = tangents(m)
        px = m.uv[:, 0] * size - 0.5
        py = (1 - m.uv[:, 1]) * size - 0.5
        for a, b, c in m.f:
            xs, ys = px[[a, b, c]], py[[a, b, c]]
            x0, x1 = max(int(math.floor(xs.min())), 0), min(int(math.ceil(xs.max())), size - 1)
            y0, y1 = max(int(math.floor(ys.min())), 0), min(int(math.ceil(ys.max())), size - 1)
            if x1 < x0 or y1 < y0:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
            d = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
            if abs(d) < 1e-12:
                continue
            l0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / d
            l1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / d
            l2 = 1 - l0 - l1
            ins = (l0 >= -1e-4) & (l1 >= -1e-4) & (l2 >= -1e-4)
            if not ins.any():
                continue
            gx, gy = gx[ins], gy[ins]
            w = np.stack([l0[ins], l1[ins], l2[ins]], axis=1)
            idx = [a, b, c]
            P[gy, gx] = w @ m.v[idx]
            N[gy, gx] = w @ m.n[idx]
            Tg[gy, gx] = w @ T[idx]
            Bt[gy, gx] = w @ B[idx]
            ID[gy, gx] = mid
    for A in (N, Tg, Bt):
        ln = np.linalg.norm(A, axis=-1, keepdims=True)
        A /= np.where(ln < 1e-9, 1, ln)
    return P, N, Tg, Bt, ID


def dilate(img, mask, iters=None):
    """Fill texels outside the islands with their nearest island texel (mip / filter padding)."""
    _, (iy, ix) = ndimage.distance_transform_edt(~mask, return_indices=True)
    return img[iy, ix]


# --------------------------------------------------------------------------
# noise
# --------------------------------------------------------------------------
def _hash(ix, iy, iz, seed):
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF) / float(0xFFFFFF)


def vnoise(p, freq, seed=0):
    q = p * freq
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out


def fbm(p, freq, octaves=4, seed=0):
    s, a, tot = 0, 1.0, 0
    for o in range(octaves):
        s = s + a * vnoise(p, freq * 2 ** o, seed + o)
        tot += a
        a *= 0.5
    return s / tot


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def over(col, alpha, c, a):
    """Composite paint (c, a) over the accumulated (col, alpha), premultiplied-free 'over'."""
    a = np.clip(a, 0, 1)[..., None]
    out_a = a + alpha[..., None] * (1 - a)
    c = np.broadcast_to(np.asarray(c, float), col.shape)
    out_c = (c * a + col * alpha[..., None] * (1 - a)) / np.maximum(out_a, 1e-6)
    return out_c, out_a[..., 0]


def seg_dist(p, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - (a + t[..., None] * ab), axis=-1), t


def stroke(p, n, a, b, ra, rb, soft=0.5, facing=None):
    """Tapered airbrush stroke from a to b (3D, on the surface): 1 inside, soft falloff,
    edges roughened by noise so it reads hand-sprayed."""
    d, t = seg_dist(p, a, b)
    d = d + (ra + rb) * 0.12 * (fbm(p, 6.0, 2, 77) - 0.5)
    r = ra + (rb - ra) * t
    v = 1 - smoothstep(r * (1 - soft), r, d)
    if facing is not None:
        v = v * smoothstep(0.1, 0.4, n @ np.asarray(facing, float))
    return v


def encode_normal(nts):
    nts = nts / np.linalg.norm(nts, axis=-1, keepdims=True)
    return np.clip((nts * 0.5 + 0.5) * 255 + 0.5, 0, 255).astype(np.uint8)


def to_tangent(npert, N, T, B):
    return np.stack([(npert * T).sum(-1), (npert * B).sum(-1), (npert * N).sum(-1)], axis=-1)


def perturb(N, grad3, k=1.0):
    g = grad3 - (grad3 * N).sum(-1, keepdims=True) * N
    n2 = N - k * g
    return n2 / np.linalg.norm(n2, axis=-1, keepdims=True)


def grad_of(fn, p, h=0.004):
    g = np.zeros_like(p)
    for i in range(3):
        e = np.zeros(3)
        e[i] = h
        g[..., i] = (fn(p + e) - fn(p - e)) / (2 * h)
    return g


def save(name, arr, mode):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(arr, mode).save(os.path.join(OUT, name), optimize=True)
    print("wrote", os.path.join(OUT, name))


# --------------------------------------------------------------------------
# duck: wing feather relief (2D, in the wing's (z, y) plane)
# --------------------------------------------------------------------------
WING_TIP = math.atan2(0.4, 1.0)  # feathers point back and a little up
ROWS = [  # (boundary position along the tip direction, feather width, bump depth)
    (0.02, 0.2, 0.07),   # shoulder -> small coverts
    (0.34, 0.24, 0.09),  # coverts -> secondaries
    (0.66, 0.28, 0.11),  # secondaries -> primaries
]
PRIMARY_GROOVES = [  # (start z, y) -> (end z, y) between the long primaries (match the outline notches)
    ((0.72, 0.86), (1.24, 0.92)), ((0.72, 0.62), (1.18, 0.64)), ((0.7, 0.42), (1.04, 0.38)),
]


def _wab(z, y):
    c, s = math.cos(WING_TIP), math.sin(WING_TIP)
    return z * c + y * s, -z * s + y * c


def wing_relief(z, y):
    """Height (studs) of the moulded feathers on a wing, plus an 'edge' field for the paint
    (1 just behind each overlapping feather edge). Rows of rounded feathers overlap like
    scales, front rows on top; long primaries at the back are split by grooves."""
    a, b = _wab(z, y)
    h = np.zeros_like(z)
    edge = np.zeros_like(z)
    rowidx = np.zeros_like(z)
    for k, (a0, w, amp) in enumerate(ROWS):
        fr = (b / w + 0.37 * k) % 1.0
        bump = amp * np.sqrt(np.clip(1 - (2 * fr - 1) ** 2, 0, 1))
        bound = a0 + bump
        dist = bound - a  # > 0 in front of (on top of) the feather edge
        h += 0.016 * smoothstep(-0.006, 0.03, dist)
        # each feather is softly domed toward its rounded tip
        h += 0.004 * np.exp(-((dist - 0.06) / 0.05) ** 2) * (dist > 0)
        edge = np.maximum(edge, np.exp(-(np.maximum(-dist, 0) / 0.045)) * (dist < 0.004))
        rowidx += (a > bound)
    for (p0, p1) in PRIMARY_GROOVES:
        P = np.stack([z, y], -1)
        d, t = seg_dist(P, p0, p1)
        g = np.exp(-(d / 0.018) ** 2) * smoothstep(0.0, 0.15, t)
        h -= 0.01 * g
        edge = np.maximum(edge, 0.8 * np.exp(-(d / 0.03) ** 2) * smoothstep(0.0, 0.15, t))
    # primary shafts
    for yy0 in (0.75, 0.52, 0.3):
        d, t = seg_dist(np.stack([z, y], -1), (0.75, yy0), (1.2, yy0 + 0.12))
        h -= 0.0035 * np.exp(-(d / 0.01) ** 2)
    return h, edge, rowidx


def wing_local(p):
    """3D point on a wing -> right-wing (z, y) plane coordinates."""
    return p[..., 2], p[..., 1]


# --------------------------------------------------------------------------
# duck body relief + paint
# --------------------------------------------------------------------------
TAIL_A, TAIL_B = np.array([0, 0.9, 1.3]), np.array([0, 1.6, 2.05])


def body_height(p):
    """Subtle molded relief on the body: tail feather grooves and faint chest scallops."""
    h = np.zeros(p.shape[:-1])
    # tail: three grooves fanning to the tip on each side
    for sx in (-1, 1):
        for k, off in enumerate((-0.18, 0.0, 0.18)):
            a = np.array([sx * 0.22, 1.0 + off, 1.3])
            b = np.array([sx * 0.12, 1.45 + off * 0.6, 1.95])
            d, t = seg_dist(p, a, b)
            h -= 0.012 * np.exp(-(d / 0.035) ** 2) * smoothstep(0.0, 0.3, t) * (p[..., 0] * sx > 0)
    # chest: soft scallop rows (feather tips pointing down)
    c = p - np.array([0, 0.1, -1.5])
    rows = np.sin((c[..., 1] * 7.5) + 2.2 * np.cos(c[..., 0] * 6.0))
    chest = smoothstep(-0.95, -0.4, -(c[..., 2] + 0.0) * 0) if False else 1.0
    wgt = np.exp(-((p[..., 1] - 0.0) / 0.55) ** 2) * smoothstep(-0.8, -1.4, p[..., 2])
    h += 0.0 * rows * wgt * chest  # (chest scallops read as stripes on the gloss: off)
    # faint moulding undulation
    h += 0.003 * (fbm(p, 1.8, 3, 11) - 0.5)
    return h


_SDF = None


def onbody(*pts):
    """Project stroke end points onto the body surface."""
    global _SDF
    if _SDF is None:
        _SDF = M.body_sdf()
    from smooth import project
    return project(_SDF, np.array(pts, float), 10)


def flame(p, n, pts, w, facing, soft=0.7):
    """Airbrushed feather flame along a curve of surface points: swells to w a third of the
    way along, tapers to a point at the end."""
    P = onbody(*pts)
    P = chaikin(P, 2)
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    L /= L[-1]
    best = np.full(p.shape[:-1], 9.0)
    tt = np.zeros(p.shape[:-1])
    for i in range(len(P) - 1):
        d, t = seg_dist(p, P[i], P[i + 1])
        better = d < best
        best = np.where(better, d, best)
        tt = np.where(better, L[i] + (L[i + 1] - L[i]) * t, tt)
    prof = np.where(tt < 0.3, 0.45 + 0.55 * np.sin(tt / 0.3 * math.pi / 2), np.cos((tt - 0.3) / 0.7 * math.pi / 2) ** 0.8)
    r = w * prof + 1e-3
    best = best + w * 0.12 * (fbm(p, 5.0, 2, 78) - 0.5)
    v = 1 - smoothstep(r * (1 - soft), r, best)
    return v * smoothstep(0.05, 0.35, n @ np.asarray(facing, float))


def body_paint(p, n):
    H, W = p.shape[:2]
    col = np.zeros((H, W, 3))
    al = np.zeros((H, W))
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax = np.abs(x)
    grain = 0.88 + 0.24 * fbm(p, 9.0, 3, 3)
    blot = fbm(p, 1.6, 3, 5)
    # 1. airbrushed underside / waterline and lower rear
    under = smoothstep(0.05, -0.85, y) * (0.7 + 0.5 * (blot - 0.5))
    rear = smoothstep(0.6, 1.6, z) * smoothstep(1.0, -0.2, y) * 0.5
    col, al = over(col, al, STROKE, np.clip(0.42 * under + 0.3 * rear, 0, 0.55) * grain)
    for sx in (-1, 1):
        S = lambda *q: [(sx * a, b, c) for a, b, c in q]  # noqa: E731
        side = (sx, 0, 0)
        front = (sx * 0.45, 0, -0.9)
        # 2. chest: three sweeping flames down each side of the chest, a short one near the middle
        for k, dz in enumerate((0.15,)):
            v = flame(p, n, S((0.7 + 0.3 * k, 0.55 - 0.1 * k, -1.45 + dz), (0.95 + 0.2 * k, 0.0, -1.35 + dz),
                              (1.0 + 0.1 * k, -0.55, -1.0 + dz)),
                      0.75, (sx * 0.7, 0, -0.7), soft=0.97)
            col, al = over(col, al, STROKE, 0.5 * v * grain)
        v = flame(p, n, S((0.3, 0.2, -1.8), (0.3, -0.25, -1.82), (0.2, -0.7, -1.65)), 0.45, front, soft=0.97)
        col, al = over(col, al, STROKE, 0.45 * v * grain)
        # 3. flank: long flames under the wing sweeping back and up the tail
        v = flame(p, n, S((1.38, -0.45, -0.4), (1.42, -0.4, 0.35), (1.2, -0.15, 1.05), (0.75, 0.45, 1.7)), 0.65, side, soft=0.97)
        col, al = over(col, al, STROKE, 0.55 * v * grain)
        # 4. tail: streaks along the upturned tail to the tip
        for k, off in enumerate((-0.12, 0.12)):
            v = flame(p, n, S((0.62, 0.62 + off, 0.85), (0.45, 0.95 + off, 1.35), (0.2, 1.35 + off * 0.5, 1.9)), 0.24, (sx, 0.3, 0.3), soft=0.97)
            col, al = over(col, al, STROKE, 0.45 * v * grain)
        # 5. nape: soft strokes down the back of the head
        v = flame(p, n, S((0.45, 2.2, -0.7), (0.7, 1.75, -0.35), (0.72, 1.25, -0.15)), 0.34, (sx, 0.4, 0.5), soft=0.97)
        col, al = over(col, al, STROKE, 0.35 * v * grain)
    tip = smoothstep(1.6, 2.1, z) * smoothstep(0.9, 1.5, y)
    col, al = over(col, al, STROKE, 0.35 * tip * grain)
    # 6. speckles: little dots on the lower flanks, rear and lower chest
    rng = np.random.default_rng(42)
    dots = []
    for sx in (-1, 1):
        for _ in range(26):  # lower flank toward the rear
            dots.append((sx * rng.uniform(0.9, 1.45), rng.uniform(-0.75, 0.05), rng.uniform(0.0, 1.5), rng.uniform(0.022, 0.045)))
        for _ in range(12):  # lower chest
            dots.append((sx * rng.uniform(0.3, 1.0), rng.uniform(-0.7, -0.2), rng.uniform(-1.75, -1.2), rng.uniform(0.02, 0.04)))
        for _ in range(10):  # tail sides
            dots.append((sx * rng.uniform(0.25, 0.6), rng.uniform(0.6, 1.3), rng.uniform(1.1, 1.8), rng.uniform(0.02, 0.035)))
    sdf = M.body_sdf()
    D = np.array([d[:3] for d in dots])
    from smooth import project
    D = project(sdf, D, 8)
    dot = np.zeros((H, W))
    for c, r in zip(D, [d[3] for d in dots]):
        dd = np.linalg.norm(p - c, axis=-1)
        dot = np.maximum(dot, 1 - smoothstep(r * 0.55, r, dd))
    col, al = over(col, al, STROKE * 0.85, 0.62 * dot)
    # 7. contact shade where the wing meets the body and in the neck / chin crease (baked AO)
    ao = np.zeros((H, W))
    for k in range(1, 5):
        dist = 0.06 * k
        q = p + n * dist
        ao += (dist - np.minimum(sdf(q.reshape(-1, 3)).reshape(H, W), dist)) / dist / 2 ** k
    ao = np.clip(ao * 1.6, 0, 1)
    poly = M.wing_outline()
    zz, yy = p[..., 2].ravel(), p[..., 1].ravel()
    sel = (np.abs(x).ravel() > 0.6)
    wd = np.full(zz.shape, 9.0)
    pts2 = np.stack([zz[sel], yy[sel]], axis=1)
    wd[sel] = np.concatenate([M.poly_dist(pts2[i:i + 20000], poly) for i in range(0, len(pts2), 20000)] or [np.zeros(0)])
    wd = wd.reshape(H, W)
    under_wing = np.exp(-(wd / 0.07) ** 2) * (ax > 0.6)
    col, al = over(col, al, DARK, np.clip(0.34 * ao + 0.28 * under_wing, 0, 0.5))
    return col, al, ao


def wing_paint(p, n):
    H, W = p.shape[:2]
    col = np.zeros((H, W, 3))
    al = np.zeros((H, W))
    z, y = wing_local(p)
    hgt, edge, row = wing_relief(z, y)
    grain = 0.7 + 0.6 * fbm(p, 7.0, 3, 21)
    # each row further back is airbrushed a little darker; the lower edge too
    low = smoothstep(0.35, -0.15, y)
    col, al = over(col, al, STROKE, np.clip(0.13 * row + 0.2 * low, 0, 0.55) * grain)
    # soft darker band just behind every overlapping feather edge
    col, al = over(col, al, STROKE, 0.45 * edge * grain)
    # specks near the tip
    rng = np.random.default_rng(9)
    dot = np.zeros((H, W))
    for _ in range(34):
        cz, cy = rng.uniform(0.45, 1.25), rng.uniform(0.05, 0.95)
        r = rng.uniform(0.018, 0.034)
        dd = np.hypot(z - cz, y - cy)
        dot = np.maximum(dot, 1 - smoothstep(r * 0.55, r, dd))
    col, al = over(col, al, STROKE * 0.8, 0.62 * dot)
    return col, al, hgt, edge


def bake_duck():
    if os.path.exists(M.DUCK_A_NPZ):
        # duck A's maps are baked in Blender from the same low-poly body: tools/blender/duck/export_game.py
        print("Duck3Body_* maps: baked by tools/blender/duck/export_game.py (duck A); skipped here")
        return
    body, _ = M.body_grid()
    wl, wr = M.wing(-1), M.wing(1)
    P, N, T, B, ID = rasterise([body, wl, wr])
    filled = ID >= 0
    col = np.zeros((SIZE, SIZE, 3))
    al = np.zeros((SIZE, SIZE))
    nts = np.zeros((SIZE, SIZE, 3))
    nts[..., 2] = 1
    rough = np.full((SIZE, SIZE), 0.26)
    # body texels
    bm = ID == 0
    pb, nb = P[bm][:, None, :], N[bm][:, None, :]
    c, a, ao = body_paint(pb, nb)
    col[bm], al[bm] = c[:, 0], a[:, 0]
    g = grad_of(body_height, pb)
    npert = perturb(nb, g, 1.0)
    nts[bm] = to_tangent(npert, nb, T[bm][:, None, :], B[bm][:, None, :])[:, 0]
    rough[bm] = (0.24 + 0.06 * (fbm(pb, 3.0, 3, 7) - 0.5) + 0.08 * a + 0.06 * ao)[:, 0]
    # wing texels (outer faces; undersides are hidden and get the same treatment harmlessly)
    wm = ID >= 1
    pw, nw = P[wm][:, None, :], N[wm][:, None, :]
    c, a, hgt, edge = wing_paint(pw, nw)
    col[wm], al[wm] = c[:, 0], a[:, 0]

    def wh(q):
        return wing_relief(q[..., 2], q[..., 1])[0]
    g = grad_of(wh, pw, 0.003)
    npert = perturb(nw, g, 1.0)
    nts[wm] = to_tangent(npert, nw, T[wm][:, None, :], B[wm][:, None, :])[:, 0]
    rough[wm] = (0.24 + 0.05 * (fbm(pw, 3.0, 3, 8) - 0.5) + 0.08 * a + 0.05 * edge)[:, 0]
    # hidden faces (wing undersides / rims) stay plain
    hid = (ID >= 1) & (np.flipud(np.zeros_like(ID, bool)) | False)
    _ = hid
    # padding
    colp = dilate(col, filled)
    alp = dilate(al, filled)
    ntsp = dilate(nts, filled)
    rp = dilate(rough, filled)
    rgba = np.concatenate([np.clip(colp * 255 + 0.5, 0, 255), np.clip(alp[..., None] * 255 + 0.5, 0, 255)], axis=-1)
    save("Duck3Body_Color.png", rgba.astype(np.uint8), "RGBA")
    save("Duck3Body_Normal.png", encode_normal(ntsp), "RGB")
    save("Duck3Body_Roughness.png", np.clip(rp * 255 + 0.5, 0, 255).astype(np.uint8), "L")
    save("Duck3Body_Metalness.png", np.zeros((SIZE, SIZE), np.uint8), "L")


# --------------------------------------------------------------------------
# ball
# --------------------------------------------------------------------------
def logo_image(px=512):
    """A small printed emblem: blue badge, yellow duck, 'DUCKBALL' arc. RGBA, transparent around."""
    S = px
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    blue, yellow, orange, white, red = (30, 80, 200, 255), (255, 210, 40, 255), (255, 140, 30, 255), (255, 255, 255, 255), (230, 50, 50, 255)
    d.ellipse([S * 0.06, S * 0.06, S * 0.94, S * 0.94], fill=blue)
    d.ellipse([S * 0.12, S * 0.12, S * 0.88, S * 0.88], fill=white)
    d.ellipse([S * 0.15, S * 0.15, S * 0.85, S * 0.85], fill=(120, 200, 245, 255))
    # waves
    for k, yy in enumerate((0.66, 0.72)):
        pts = [(S * (0.15 + 0.7 * t), S * (yy + 0.02 * math.sin(t * 14 + k))) for t in np.linspace(0, 1, 40)]
        d.line(pts, fill=white, width=int(S * 0.025))
    # duck: body, head, beak, eye, wing
    d.ellipse([S * 0.28, S * 0.42, S * 0.7, S * 0.66], fill=yellow)
    d.polygon([(S * 0.66, S * 0.5), (S * 0.78, S * 0.38), (S * 0.7, S * 0.58)], fill=yellow)
    d.ellipse([S * 0.27, S * 0.24, S * 0.49, S * 0.46], fill=yellow)
    d.polygon([(S * 0.29, S * 0.36), (S * 0.17, S * 0.36), (S * 0.29, S * 0.41)], fill=orange)
    d.ellipse([S * 0.33, S * 0.3, S * 0.37, S * 0.34], fill=(20, 20, 30, 255))
    d.chord([S * 0.42, S * 0.46, S * 0.62, S * 0.6], 0, 180, fill=(245, 180, 30, 255))
    # ball dot
    d.ellipse([S * 0.62, S * 0.22, S * 0.74, S * 0.34], fill=red)
    d.pieslice([S * 0.62, S * 0.22, S * 0.74, S * 0.34], 300, 360, fill=white)
    # text
    font = None
    for fp in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf"):
        if os.path.exists(fp):
            font = ImageFont.truetype(fp, int(S * 0.1))
            break
    if font is None:
        font = ImageFont.load_default()
    txt = "DUCKBALL"
    tw = d.textlength(txt, font=font)
    d.rounded_rectangle([S * 0.5 - tw / 2 - S * 0.03, S * 0.76, S * 0.5 + tw / 2 + S * 0.03, S * 0.89], radius=S * 0.04, fill=red)
    d.text((S * 0.5 - tw / 2, S * 0.765), txt, font=font, fill=white)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(0.6))).astype(float) / 255


def bake_ball():
    R = M.BALL_R
    col = np.zeros((SIZE, SIZE, 3))
    al = np.zeros((SIZE, SIZE))
    nts = np.zeros((SIZE, SIZE, 3))
    nts[..., 2] = 1
    rough = np.full((SIZE, SIZE), 0.2)
    jj, ii = np.meshgrid(np.arange(SIZE), np.arange(SIZE))
    u = (jj + 0.5) / SIZE
    v = 1 - (ii + 0.5) / SIZE
    gw = 2 * math.pi / M.GORES
    logo = logo_image()
    for (ua, ub), is_logo in ((M.LUNE_A, False), (M.LUNE_B, True)):
        pad = 6 / SIZE
        m = (u >= ua - pad) & (u <= ub + pad)
        fu = np.clip((u[m] - ua) / (ub - ua), 0, 1)
        th = (1 - v[m]) * math.pi
        th = np.clip(th, 1e-3, math.pi - 1e-3)
        phl = fu * gw  # local longitude in the gore
        st = np.sin(th)
        # arc-length coordinates: x east (from gore centre), y north (from equator)
        xe = R * st * (phl - gw / 2)
        yn = R * (math.pi / 2 - th)
        # distance to the nearest seam, measured on the sphere (east-west)
        dseam = R * st * np.minimum(phl, gw - phl)
        # relief: a thin raised welded seam strip with a little pucker beside it
        strip = np.exp(-(dseam / 0.06) ** 4)
        pucker = np.exp(-dseam / 0.35) * np.sin(yn * 9.0 + 1.3 * np.sin(yn * 2.1)) * (1 - strip)
        h_east = None
        # tangent-space normal from analytic gradient: d/dx east (dseam changes with x), d/dy north
        eps = 0.004

        def height(xe_, yn_):
            th_ = np.clip(math.pi / 2 - yn_ / R, 1e-3, math.pi - 1e-3)
            st_ = np.sin(th_)
            phl_ = xe_ / (R * st_) + gw / 2
            ds = R * st_ * np.minimum(np.abs(phl_), np.abs(gw - phl_))
            s_ = np.exp(-(ds / 0.06) ** 4)
            pk = np.exp(-ds / 0.35) * np.sin(yn_ * 9.0 + 1.3 * np.sin(yn_ * 2.1)) * (1 - s_)
            ring = np.exp(-((R * th_ - R * (M.CAP_TH + 0.012)) / 0.05) ** 2) + np.exp(-((R * (math.pi - th_) - R * (M.CAP_TH + 0.012)) / 0.05) ** 2)
            return 0.012 * s_ + 0.0035 * pk + 0.008 * ring
        dhx = (height(xe + eps, yn) - height(xe - eps, yn)) / (2 * eps)
        dhy = (height(xe, yn + eps) - height(xe, yn - eps)) / (2 * eps)
        n_ = np.stack([-dhx, -dhy, np.ones_like(dhx)], axis=-1)
        nts[m] = n_ / np.linalg.norm(n_, axis=-1, keepdims=True)
        _ = h_east
        # colour: seams a touch lighter (welded vinyl edge), very thin darker join line,
        # soft shine streak is left to the renderer; subtle tone darkening toward the poles
        c = np.zeros((m.sum(), 3))
        a = np.zeros(m.sum())
        c, a = over(c, a, np.array([1.0, 1.0, 0.98]), 0.22 * strip)
        c, a = over(c, a, np.array([0.25, 0.22, 0.2]), 0.35 * np.exp(-(dseam / 0.012) ** 2))
        polar = smoothstep(0.55, 0.95, np.abs(yn) / (R * math.pi / 2))
        c, a = over(c, a, np.array([0.1, 0.08, 0.06]), 0.08 * polar)
        grime = fbm(np.stack([xe, yn, np.zeros_like(xe)], -1), 0.9, 3, 31)
        c, a = over(c, a, np.array([0.12, 0.1, 0.08]), 0.05 * smoothstep(0.55, 0.8, grime))
        if is_logo:
            L = 2.9  # logo size in studs
            lx = (-xe / L + 0.5) * logo.shape[1]  # longitude runs right-to-left seen from outside
            ly = (0.5 - (yn - 0.15) / L) * logo.shape[0]
            ok = (lx >= 0) & (lx < logo.shape[1] - 1) & (ly >= 0) & (ly < logo.shape[0] - 1)
            sample = np.zeros((m.sum(), 4))
            x0, y0 = np.floor(lx[ok]).astype(int), np.floor(ly[ok]).astype(int)
            fx, fy = (lx[ok] - x0)[:, None], (ly[ok] - y0)[:, None]
            sample[ok] = (logo[y0, x0] * (1 - fx) * (1 - fy) + logo[y0, x0 + 1] * fx * (1 - fy)
                          + logo[y0 + 1, x0] * (1 - fx) * fy + logo[y0 + 1, x0 + 1] * fx * fy)
            c, a = over(c, a, sample[:, :3], sample[:, 3] * 0.96)
            rough_l = 0.26 * sample[:, 3]
        else:
            rough_l = 0
        col[m], al[m] = c, a
        rough[m] = 0.17 + 0.1 * strip + 0.03 * (grime - 0.5) + rough_l
    # caps: white vinyl with a moulded ring and a little valve
    cu0, cv0, cu1, cv1 = M.CAP_RECT
    m = (u >= cu0 - 0.01) & (u <= cu1 + 0.01) & (v >= cv0 - 0.01) & (v <= cv1 + 0.01)
    rmax = R * math.sin(M.CAP_TH) * 1.02
    cx = ((u[m] - cu0) / (cu1 - cu0) * 2 - 1) * rmax
    cz = ((v[m] - cv0) / (cv1 - cv0) * 2 - 1) * rmax
    rr = np.hypot(cx, cz)
    dh = -0.03 * 2 * (rr - 0.8) / 0.05 ** 2 * np.exp(-((rr - 0.8) / 0.05) ** 2) - 0.02 * 2 * rr / 0.3 ** 2 * np.exp(-(rr / 0.3) ** 2)
    nn = np.stack([-dh * cx / np.maximum(rr, 1e-6), -dh * cz / np.maximum(rr, 1e-6), np.ones_like(rr)], -1)
    nts[m] = nn / np.linalg.norm(nn, axis=-1, keepdims=True)
    al[m] = 0.12 * np.exp(-((rr - 0.8) / 0.04) ** 2)
    col[m] = 0.85
    rough[m] = 0.2
    rgba = np.concatenate([np.clip(col * 255 + 0.5, 0, 255), np.clip(al[..., None] * 255 + 0.5, 0, 255)], axis=-1)
    save("Ball3_Color.png", rgba.astype(np.uint8), "RGBA")
    save("Ball3_Normal.png", encode_normal(nts), "RGB")
    save("Ball3_Roughness.png", np.clip(rough * 255 + 0.5, 0, 255).astype(np.uint8), "L")
    save("Ball3_Metalness.png", np.zeros((SIZE, SIZE), np.uint8), "L")


# --------------------------------------------------------------------------
# goal foam streaks (tileable)
# --------------------------------------------------------------------------
def bake_foam(S=512):
    rng = np.random.default_rng(5)
    fy = np.fft.fftfreq(S)[:, None]
    fx = np.fft.fftfreq(S)[None, :]

    def field(ax, ay, seed_scale, power=1.6):
        spec = (rng.normal(size=(S, S)) + 1j * rng.normal(size=(S, S)))
        k = np.sqrt((fx * ax) ** 2 + (fy * ay) ** 2) + 1e-4
        spec *= np.exp(-k * seed_scale) / k ** power * (k > 1.5 / S)
        f = np.real(np.fft.ifft2(spec))
        return (f - f.mean()) / f.std()
    # streaks run along V (down the funnel): stretched along y, fine across x
    streak = field(0.12, 1.0, 6.0)
    detail = field(1.0, 1.0, 2.0, 1.2)
    a = smoothstep(0.7, 1.9, streak + 0.35 * detail)
    # bubbles
    yy, xx = np.mgrid[0:S, 0:S]
    bub = np.zeros((S, S))
    for _ in range(260):
        cx, cy, r = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(1.2, 4.5)
        dx = (xx - cx + S / 2) % S - S / 2
        dy = (yy - cy + S / 2) % S - S / 2
        d = np.hypot(dx, dy)
        bub = np.maximum(bub, np.exp(-((d - r) / 0.9) ** 2) * 0.8)
    a = np.clip(np.maximum(a * 0.85, bub * smoothstep(-0.5, 0.8, streak)), 0, 1)
    rgba = np.zeros((S, S, 4), np.uint8)
    rgba[..., :3] = (255, 250, 240)
    rgba[..., 3] = np.clip(a * 255, 0, 255).astype(np.uint8)
    save("GoalFoam_Color.png", rgba, "RGBA")


def main():
    which = sys.argv[1:] or ["duck", "ball", "foam"]
    if "duck" in which:
        bake_duck()
    if "ball" in which:
        bake_ball()
    if "foam" in which:
        bake_foam()


if __name__ == "__main__":
    main()
