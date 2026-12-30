"""Round shapes as distance functions (numpy): everything melts into everything, no part has a hard edge unless it is asked for.
A point set is an array (n, 3) in Roblox axes (x right, y up, front -z), float32. A shape is a function points -> distance."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
F = np.float32

def rot(rx=0, ry=0, rz=0):
    """like CFrame.Angles: x, then y, then z"""
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    X = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    Y = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    Z = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return (X @ Y @ Z).astype(F)

def local(p, c, R=None):
    q = p - np.asarray(c, F)
    return q if R is None else q @ R  # R transposed from the left

def mirror(p):
    q = p.copy(); q[:, 0] = np.abs(q[:, 0]); return q

def smin(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.clip(k - np.abs(a - b), 0, None) / k
    return np.minimum(a, b) - h * h * k * .25
def smax(a, b, k): return -smin(-a, -b, k)
def cut(a, b, k=0): return smax(a, -b, k)  # a without b
def melt(ds, k):
    d = ds[0]
    for e in ds[1:]: d = smin(d, e, k)
    return d

def ell(p, c, r, R=None):
    q = local(p, c, R); r = np.asarray(r if hasattr(r, "__len__") else (r,) * 3, F)
    if r[0] == r[1] == r[2]: return np.sqrt((q * q).sum(1)) - r[0]
    a = q / r; k0 = np.sqrt((a * a).sum(1)) + 1e-9; a = a / r; k1 = np.sqrt((a * a).sum(1)) + 1e-9
    return k0 * (k0 - 1) / k1

def cone(p, a, b, r1, r2=None):
    """a rounded limb from a to b"""
    a, b = np.asarray(a, F), np.asarray(b, F); r2 = r1 if r2 is None else r2
    q, u = p - a, b - a; h = np.clip(q @ u / max(float(u @ u), 1e-12), 0, 1); q = q - h[:, None] * u
    return np.sqrt((q * q).sum(1)) - (r1 + (r2 - r1) * h)

def curve(pts, n=16, closed=False):
    """a smooth line through points (any number of columns: radii may ride along)"""
    P = np.asarray(pts, float); m = len(P); t = np.linspace(0, m if closed else m - 1, n * (m if closed else m - 1) + 1); out = []
    for v in t:
        i = min(int(v), (m if closed else m - 1) - 1); f = v - i
        g = (lambda j: P[j % m]) if closed else (lambda j: P[j] if 0 <= j < m else (2 * P[0] - P[1] if j < 0 else 2 * P[-1] - P[-2]))
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        out.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)

def tube(p, pts, r=None, n=8, closed=False):
    """a cord along a smooth line; pts may carry the radius as a 4th number"""
    C = curve(pts, n, closed); d = None
    for a, b in zip(C, C[1:]):
        e = cone(p, a[:3], b[:3], r if r is not None else a[3], r if r is not None else b[3]); d = e if d is None else np.minimum(d, e)
    return d

def box(p, c, half, r=.02, R=None):
    q = np.abs(local(p, c, R)) - (np.asarray(half, F) - r); o = np.clip(q, 0, None)
    return np.sqrt((o * o).sum(1)) + np.minimum(q.max(1), 0) - r

def drum(p, c, radius, half, r=.02, R=None, axis=1):
    q = local(p, c, R); u = [i for i in range(3) if i != axis]
    a = np.sqrt(q[:, u[0]] ** 2 + q[:, u[1]] ** 2) - radius + r; b = np.abs(q[:, axis]) - half + r
    return np.sqrt(np.clip(a, 0, None) ** 2 + np.clip(b, 0, None) ** 2) + np.minimum(np.maximum(a, b), 0) - r

def ring(p, c, radius, r, R=None, axis=1, sq=(1, 1)):
    q = local(p, c, R); u = [i for i in range(3) if i != axis]
    a = np.sqrt((q[:, u[0]] / sq[0]) ** 2 + (q[:, u[1]] / sq[1]) ** 2) - radius
    return np.sqrt(a * a + q[:, axis] ** 2) - r

def loft(p, rows, k=.03, n=2.0):
    """a body along y. rows: y, half width, half depth, middle x, middle z; ends rounded by k"""
    A = np.array(sorted([list(r) + [0] * (5 - len(r)) for r in rows]), float); y = np.clip(p[:, 1], A[0, 0], A[-1, 0])
    w, d, cx, cz = (PchipInterpolator(A[:, 0], A[:, i])(y).astype(F) for i in range(1, 5))
    a, b = np.abs(p[:, 0] - cx), np.abs(p[:, 2] - cz)
    if n == 2:
        k0 = np.sqrt((a / w) ** 2 + (b / d) ** 2) + 1e-9; k1 = np.sqrt((a / w ** 2) ** 2 + (b / d ** 2) ** 2) + 1e-9; s = k0 * (k0 - 1) / k1
        s = np.where(k0 < .3, -np.minimum(w, d) * (1 - k0), s)
    else: s = (((a / w) ** n + (b / d) ** n) ** (1 / n) - 1) * np.minimum(w, d)
    return smax(s, np.maximum(A[0, 0] - p[:, 1], p[:, 1] - A[-1, 0]), k)

def poly2(u, v, pts):
    """signed distance to a flat polygon"""
    P = np.asarray(pts, float); d = np.full(u.shape, 1e9, F); s = np.ones(u.shape, F); n = len(P)
    for i in range(n):
        a, b = P[i], P[i - 1]; ex, ey = b - a; wx, wy = u - a[0], v - a[1]
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1); d = np.minimum(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
        c1, c2, c3 = v >= a[1], v < b[1], ex * wy > ey * wx
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return (s * np.sqrt(d)).astype(F)

def slab(d2, w, half, r):
    """a flat outline d2 as a plate, `w` = height over its middle, all edges rounded by r"""
    a, b = d2 + r, np.abs(w) - half + r
    return np.sqrt(np.clip(a, 0, None) ** 2 + np.clip(b, 0, None) ** 2) + np.minimum(np.maximum(a, b), 0) - r

def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

_rng = np.random.default_rng(7); _G = _rng.random((64, 64, 64)).astype(F)
def noise(p, scale, seed=0):
    """soft noise -1..1"""
    q = p * scale + seed * 17.31 + 1000; i = np.floor(q).astype(np.int32); f = (q - i).astype(F); f = f * f * (3 - 2 * f); i &= 63; j = (i + 1) & 63
    def g(a, b, c): return _G[a, b, c]
    x0 = g(i[:, 0], i[:, 1], i[:, 2]) * (1 - f[:, 0]) + g(j[:, 0], i[:, 1], i[:, 2]) * f[:, 0]; x1 = g(i[:, 0], j[:, 1], i[:, 2]) * (1 - f[:, 0]) + g(j[:, 0], j[:, 1], i[:, 2]) * f[:, 0]
    x2 = g(i[:, 0], i[:, 1], j[:, 2]) * (1 - f[:, 0]) + g(j[:, 0], i[:, 1], j[:, 2]) * f[:, 0]; x3 = g(i[:, 0], j[:, 1], j[:, 2]) * (1 - f[:, 0]) + g(j[:, 0], j[:, 1], j[:, 2]) * f[:, 0]
    return ((x0 * (1 - f[:, 1]) + x1 * f[:, 1]) * (1 - f[:, 2]) + (x2 * (1 - f[:, 1]) + x3 * f[:, 1]) * f[:, 2]) * 2 - 1
def fbm(p, scale, n=4, seed=0): return sum(noise(p, scale * 2 ** i, seed + i) * .5 ** i for i in range(n)) / (2 - .5 ** (n - 1))

# ---- pieces: { material: shape } -> one surface -----------------------------------------------------------
def evaluate(piece, p, chunk=400000):
    """distance and number of the nearest material"""
    names = list(piece); D = np.empty(len(p), F); K = np.zeros(len(p), np.int16)
    for s in range(0, len(p), chunk):
        q = p[s:s + chunk].astype(F); d = None
        for i, n in enumerate(names):
            e = piece[n](q)
            if d is None: d = e.copy(); k = np.zeros(len(q), np.int16)
            else: m = e < d; d[m] = e[m]; k[m] = i
        D[s:s + chunk] = d; K[s:s + chunk] = k
    return D, K

def normal(piece, p, e=.002):
    """slope of the distance: four samples"""
    n = np.zeros_like(p)
    for k in ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)): k = np.array(k, F); n += k * evaluate(piece, p + k * e)[0][:, None]
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)

def surface(piece, lo, hi, h, close=None):
    """marching cubes; only looks closely where the surface is"""
    from skimage.measure import marching_cubes
    lo, hi = np.array(lo, float), np.array(hi, float); B = 6; N = np.ceil((hi - lo) / h / B).astype(int)
    ax = [np.arange(n + 1) * h * B + lo[i] for i, n in enumerate(N)]
    C = np.stack(np.meshgrid(*[a[:-1] + h * B / 2 for a in ax], indexing="ij"), -1).reshape(-1, 3); d = evaluate(piece, C)[0].reshape(N)
    V = np.repeat(np.repeat(np.repeat(d, B, 0), B, 1), B, 2); near = np.argwhere(np.abs(d) < h * B * 1.6)
    o = (np.stack(np.meshgrid(*[np.arange(B)] * 3, indexing="ij"), -1).reshape(-1, 3))
    for s in range(0, len(near), 3000):
        I = (near[s:s + 3000, None] * B + o[None]).reshape(-1, 3); V[I[:, 0], I[:, 1], I[:, 2]] = evaluate(piece, I * h + lo)[0]
    V[[0, -1]] = V[:, [0, -1]] = V[:, :, [0, -1]] = h
    v, f, _, _ = marching_cubes(V.astype(F), 0, spacing=(h,) * 3); a, b, c = (v[f[:, i]] for i in range(3))
    return v + lo, f if np.einsum("ij,ij->", a, np.cross(b, c)) > 0 else f[:, ::-1]  # outwards
