"""Rounded shapes for furniture and still props (numpy). Axes as in Roblox: x right, y up, front -z; units are studs.
A Prim is a mesh with one paint and its own frame: the paint sees positions in that frame (`l`), so the grain of a plank runs along it.
rbox / lathe / sweep / plate / sheet make prims; Prim.at(...) places them; twin(prim, move) is a copy that shares its picture."""
import math
import bpy  # brings mathutils
import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon
F = np.float64

def rot(rx=0, ry=0, rz=0):
    """like CFrame.Angles in degrees"""
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    X = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    Y = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    Z = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return X @ Y @ Z

class Prim:
    def __init__(s, v, f, paint, edge=None, l=None, flat=False):
        s.v, s.f, s.paint = np.asarray(v, F).reshape(-1, 3), np.asarray(f, int).reshape(-1, 3), paint
        s.e = np.zeros(len(s.v)) if edge is None else np.asarray(edge, F)
        s.l = s.v.copy() if l is None else np.asarray(l, F)
        s.den, s.crease, s.twins, s.seed, s.solid, s.ao = 1.0, 50, [], 0, True, 1.0
        s.src = None                                           # (prim) whose picture this one uses
    def copy(s):
        q = Prim(s.v.copy(), s.f.copy(), s.paint, s.e.copy(), s.l.copy()); q.den, q.crease, q.seed, q.solid, q.ao = s.den, s.crease, s.seed, s.solid, s.ao; return q
    def at(s, x=0, y=0, z=0, rx=0, ry=0, rz=0, R=None):
        s.v = s.v @ (rot(rx, ry, rz) if R is None else R).T + np.array([x, y, z], F); return s
    def map(s, fn): s.v = np.asarray(fn(s.v.copy()), F); return s
    def set(s, **k):
        for a, b in k.items(): setattr(s, a, b)
        return s
    def drop(s, fn):
        """leave out triangles whose middle says so (backs nobody sees)"""
        s.f = s.f[~np.asarray(fn(s.v[s.f].mean(1)), bool)]; return s

def twin(p, x=0, y=0, z=0, rx=0, ry=0, rz=0, flip=None):
    """the same thing once more, elsewhere: shares the picture. flip = axis to mirror (0, 1, 2) in the world"""
    q = p.copy(); q.src = p
    if flip is not None: q.v[:, flip] *= -1; q.f = q.f[:, ::-1]; q.flipped = True
    return q.at(x, y, z, rx, ry, rz)

def weld(v, f, extra=(), eps=1e-6):
    k = np.round(v / eps).astype(np.int64); _, i, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); f = inv[f]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    return (v[i], f) + tuple(e[i] for e in extra)

def outward(v, f):
    a, b, c = (v[f[:, i]] for i in range(3)); return f if np.einsum("ij,ij->", a - v.mean(0), np.cross(b - a, c - a)) > 0 else f[:, ::-1]

def rbox(size, r, paint, seg=1, cells=(1, 1, 1), grain=None):
    """box with round edges, middle at the origin. cells: how often its flat sides are cut (for bending); grain: axis along the wood"""
    h = np.asarray(size, F) / 2; r = min(r, h.min() * .999); V, T, E = [], [], []
    ts = [math.tan(math.pi / 4 * i / seg) for i in range(seg, 0, -1)] if r > 0 else []
    def line(a): 
        i = h[a] - r; flat = np.linspace(-i, i, cells[a] + 1)
        return [(-i, -t) for t in ts] + [(x, 0) for x in flat] + [(i, t) for t in ts[::-1]]
    n = 0
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3; B, C = line(b), line(c)
        for s in (-1, 1):
            G = np.zeros((len(B), len(C), 3)); ed = np.zeros((len(B), len(C)))
            for i, (x, u) in enumerate(B):
                for j, (y, w) in enumerate(C):
                    d = np.zeros(3); d[a], d[b], d[c] = s, u, w; d /= np.linalg.norm(d); p = np.zeros(3); p[a], p[b], p[c] = s * (h[a] - r), x, y
                    G[i, j] = p + d * r; ed[i, j] = min(1, 1.0 * max(abs(u), abs(w)))
            I = np.arange(G.shape[0] * G.shape[1]).reshape(G.shape[:2]) + n; n += I.size; V.append(G.reshape(-1, 3)); E.append(ed.ravel())
            q = np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 4); q = q if s > 0 else q[:, ::-1]
            T += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    v, f, e = weld(np.concatenate(V), np.concatenate(T), (np.concatenate(E),)); p = Prim(v, f, paint, e)
    if grain is None: grain = int(np.argmax(size))
    p.l = v[:, [grain, (grain + 1) % 3, (grain + 2) % 3]]; return p

def span(x0, y0, z0, x1, y1, z1, r, paint, **k):
    a, b = np.minimum([x0, y0, z0], [x1, y1, z1]), np.maximum([x0, y0, z0], [x1, y1, z1]); return rbox(b - a, r, paint, **k).at(*((a + b) / 2))

def curve(pts, n=8, closed=False):
    """a smooth line (Catmull-Rom) through points of any number of columns"""
    P = np.asarray(pts, F); m = len(P); out = []
    for v in np.linspace(0, m if closed else m - 1, n * (m if closed else m - 1) + 1)[:-1 if closed else None]:
        i = min(int(v), (m if closed else m - 1) - 1); f = v - i
        g = (lambda j: P[j % m]) if closed else (lambda j: P[j] if 0 <= j < m else (2 * P[0] - P[1] if j < 0 else 2 * P[-1] - P[-2]))
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        out.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)

def lathe(prof, paint, n=24, a0=0, a1=360, soft=0, edge=None):
    """turned about y. prof: (radius, y) from the bottom up on the outside (an inside goes on down again); soft: rounds its corners with so many steps"""
    P = np.asarray(prof, F)
    if soft: P = fillet(P, soft)
    full = abs(a1 - a0) >= 360; m = n if full else n + 1; A = np.radians(np.linspace(a0, a1, n + 1)[:m]); k = len(P)
    V = np.stack([np.outer(P[:, 0], np.cos(A)), np.repeat(P[:, 1:2], m, 1), np.outer(P[:, 0], np.sin(A))], -1).reshape(-1, 3); T = []
    for i in range(k - 1):
        for j in range(n):
            a, b = i * m + j, i * m + (j + 1) % m; c, d = a + m, b + m; T += [(a, c, d), (a, d, b)]
    v, f = weld(V, np.array(T)); p = Prim(v, f, paint); s = np.stack([np.arctan2(v[:, 2], v[:, 0]), v[:, 1], np.hypot(v[:, 0], v[:, 2])], 1); return p

def fillet(P, n=2, k=.32, closed=False):
    """round the corners of a line"""
    out = [] if closed else [P[0]]; m = len(P)
    for i in range(0 if closed else 1, m if closed else m - 1):
        a, b, c = P[i - 1], P[i], P[(i + 1) % m]; la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b); r = min(la, lc) * k
        if r < 1e-6: out.append(b); continue
        p, q = b + (a - b) / la * r, b + (c - b) / lc * r
        for t in np.linspace(0, 1, n + 1): out.append((1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q)
    if not closed: out.append(P[-1])
    return np.array(out)

def round_poly(pts, r, n=3):
    """a closed outline with corners of radius r"""
    P = np.asarray(pts, F); out = []; m = len(P)
    for i in range(m):
        a, b, c = P[i - 1], P[i], P[(i + 1) % m]; u, w = (a - b), (c - b); lu, lw = np.linalg.norm(u), np.linalg.norm(w); u, w = u / lu, w / lw
        t = math.acos(np.clip(u @ w, -1, 1))
        if t > math.radians(172): out.append(b); continue
        d = min(r / math.tan(t / 2), lu * .49, lw * .49); p, q = b + u * d, b + w * d
        for s in np.linspace(0, 1, n + 1): x = (1 - s) ** 2 * p + 2 * s * (1 - s) * b * 1 + s * s * q; out.append(x)
    return np.array(out)

def frames(C, up=(0, 1, 0), closed=False):
    t = np.gradient(C, axis=0) if not closed else np.roll(C, -1, 0) - np.roll(C, 1, 0); t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-12
    u = np.array(up, F); u = u - t[0] * (u @ t[0])
    if np.linalg.norm(u) < 1e-3: u = np.array([1., 0, 0]) - t[0] * t[0][0]
    U = []
    for d in t: u = u - d * (u @ d); u = u / np.linalg.norm(u); U.append(u.copy())
    U = np.array(U); return t, U, np.cross(t, U)

def sweep(pts, r, paint, n=8, up=(0, 1, 0), closed=False, caps=True, smooth=0, section=None):
    """a cord along points. r: number, or one per point; section: outline (side, up) instead of a circle, scaled by r"""
    C = np.asarray(pts, F); R = np.full(len(C), r, F) if np.isscalar(r) else np.asarray(r, F)
    if smooth: Q = curve(np.column_stack([C, R]), smooth, closed); C, R = Q[:, :3], Q[:, 3]
    if caps and not closed and section is None and caps != "flat":                                    # rounded ends
        d0, d1 = C[0] - C[1], C[-1] - C[-2]; d0, d1 = d0 / np.linalg.norm(d0), d1 / np.linalg.norm(d1)
        C = np.vstack([C[0] + d0 * R[0] * .8, C[0] + d0 * R[0] * .5, C, C[-1] + d1 * R[-1] * .5, C[-1] + d1 * R[-1] * .8]); R = np.r_[R[0] * .45, R[0] * .85, R, R[-1] * .85, R[-1] * .45]
    t, U, W = frames(C, up, closed); a = np.arange(n) * 2 * math.pi / n; S = np.stack([np.cos(a), np.sin(a)], 1) if section is None else np.asarray(section, F); n = len(S)
    V = (C[:, None] + W[:, None] * (S[None, :, :1] * R[:, None, None]) + U[:, None] * (S[None, :, 1:] * R[:, None, None])).reshape(-1, 3); T = []; m = len(C)
    for i in range(m if closed else m - 1):
        for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; c, d = (i + 1) % m * n + j, (i + 1) % m * n + (j + 1) % n; T += [(a, b, d), (a, d, c)]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]; l = np.column_stack([np.repeat(L, n), np.tile(S[:, 0], m) * np.repeat(R, n), np.tile(S[:, 1], m) * np.repeat(R, n)])
    if not closed and caps:
        for i in (0, m - 1): V = np.vstack([V, C[i]]); l = np.vstack([l, [L[i], 0, 0]]); q = len(V) - 1; T += [((i * n + (j + 1) % n), i * n + j, q) if i == 0 else (i * n + j, i * n + (j + 1) % n, q) for j in range(n)]
    f = np.array(T); a, b, c = (V[f[:, i]] for i in range(3)); mid = C[np.argmin(((((a + b + c) / 3)[:, None] - C[None]) ** 2).sum(2), 1)] if len(f) * len(C) < 4e6 else a.mean(0)
    if np.einsum("ij,ij->", (a + b + c) / 3 - mid, np.cross(b - a, c - a)) < 0: f = f[:, ::-1]
    return Prim(V, f, paint, l=l)

def rod(a, b, r, paint, n=10, caps="flat"): return sweep([a, b], r, paint, n, caps=caps)

def inset(P, d):
    """an outline moved inwards by d (counter-clockwise)"""
    A, C = np.roll(P, 1, 0), np.roll(P, -1, 0); u, w = P - A, C - P; u /= np.linalg.norm(u, axis=1, keepdims=True); w /= np.linalg.norm(w, axis=1, keepdims=True)
    n1, n2 = np.stack([-u[:, 1], u[:, 0]], 1), np.stack([-w[:, 1], w[:, 0]], 1); b = n1 + n2; b /= (1 + (n1 * n2).sum(1, keepdims=True)).clip(.4); return P + b * d

def plate(outline, depth, r, paint, seg=2, back=True):
    """an outline in the xy plane, `depth` thick along z (middle at 0), edges rounded by r"""
    P = np.asarray(outline, F); area = np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]); P = P if area > 0 else P[::-1]; n = len(P); R, E = [], []
    a = np.linspace(0, math.pi / 2, seg + 1)
    for t in a: R.append((inset(P, r * (1 - math.sin(t))) if t < math.pi / 2 else P, -depth / 2 + r * (1 - math.cos(t)))); E.append(math.sin(2 * t) if seg > 1 else .5)
    for t in a[::-1]: R.append((inset(P, r * (1 - math.sin(t))) if t < math.pi / 2 else P, depth / 2 - r * (1 - math.cos(t)))); E.append(math.sin(2 * t) if seg > 1 else .5)
    V = np.concatenate([np.column_stack([p, np.full(n, z)]) for p, z in R]); T = []; e = np.repeat(E, n)
    for i in range(len(R) - 1):
        for j in range(n): a_, b = i * n + j, i * n + (j + 1) % n; T += [(a_, b, b + n), (a_, b + n, a_ + n)]
    cap = tessellate_polygon([[Vector((x, y, 0)) for x, y in R[0][0]]]); k = (len(R) - 1) * n
    for t in cap:
        a_, b, c = (R[0][0][i] for i in t); t = t if (b - a_)[0] * (c - a_)[1] - (b - a_)[1] * (c - a_)[0] > 0 else t[::-1]
        T.append((t[0] + k, t[1] + k, t[2] + k))
        if back: T.append((t[2], t[1], t[0]))
    v, f, e2 = weld(V, np.array(T), (e,)); return Prim(v, f, paint, e2)

def sheet(fn, nu, nv, paint, thick=.0, size=(1, 1)):
    """cloth or paper: fn(u, v) -> points, u and v from 0 to 1. thick > 0: a second side, that far under it"""
    u, v = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1), indexing="ij"); P = np.asarray(fn(u.ravel(), v.ravel()), F).reshape(-1, 3); m = nv + 1; T = []
    for i in range(nu):
        for j in range(nv): a, b, c, d = i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1; T += [(a, b, c), (a, c, d)]
    T = np.array(T); l = np.column_stack([u.ravel() * size[0], v.ravel() * size[1], np.zeros(len(P))]); p = Prim(P, T, paint, l=l); p.solid = False
    if thick:
        G = P.reshape(nu + 1, nv + 1, 3); N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)).reshape(-1, 3); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
        k = len(P); I = np.arange(k).reshape(nu + 1, m); rim = np.r_[I[:, 0], I[-1, 1:], I[::-1, -1][1:], I[0, ::-1][1:-1]]; T2 = [T, T[:, ::-1] + k]
        s = np.array([[a, a + k, b + k, b] for a, b in zip(rim, np.roll(rim, -1))]); T2 += [s[:, [0, 1, 2]], s[:, [0, 2, 3]]]
        p = Prim(np.vstack([P, P - N * thick]), np.vstack(T2), paint, l=np.vstack([l, l + [0, 0, -thick]])); p.solid = False; p.crease = 80
    return p

def ball(r, paint, n=14, m=9):
    r = np.full(3, r, F) if np.isscalar(r) else np.asarray(r, F); a = np.linspace(-math.pi / 2, math.pi / 2, m); p = lathe(np.column_stack([np.cos(a).clip(0), np.sin(a)]), paint, n); p.v = p.v * r; p.l = p.v.copy(); return p

def torus(R, r, paint, n=28, m=8, squash=1): 
    a = np.arange(n) * 2 * math.pi / n; return sweep(np.column_stack([np.cos(a) * R, np.zeros(n), np.sin(a) * R]), r, paint, m, closed=True)

def puff(p, amount, half, axis=1, power=2.2):
    """a cushion: its middle swells along the axis, and its sides a little too"""
    h = np.asarray(half, F); q = p.v; b, c = [i for i in range(3) if i != axis]
    k = (1 - np.abs(q[:, b] / h[b]).clip(0, 1) ** power) * (1 - np.abs(q[:, c] / h[c]).clip(0, 1) ** power); q = q.copy(); q[:, axis] += np.sign(q[:, axis]) * k * amount * np.abs(q[:, axis] / h[axis]).clip(0, 1); p.v = q; return p

def ghost(p):
    """not in the mesh: a wall or floor that hides what is behind and throws shade"""
    p.ghost = True; return p
def wall(x0, y0, z0, x1, y1, z1): return ghost(rbox((x1 - x0, y1 - y0, z1 - z0), 0, None).at((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
def floor(y=0, r=200): return wall(-r, y - 2, -r, r, y, r)

def front(x0, y0, x1, y1, z, rail, paint, thick=1.2, deep=.7, field=0, r=.18):
    """a door or drawer front in the xy plane, its back at z: a frame, a sloped step, a sunk panel (field > 0: raised again in the middle)"""
    w, h = x1 - x0, y1 - y0; rail = min(rail, w * .3, h * .3); loops = [(0, 0), (0, thick - r), (r * .3, thick - r * .3), (r, thick), (rail - .15, thick), (rail, thick - .12), (rail + .35, thick - deep + .1), (rail + .55, thick - deep)]
    if field: loops += [(rail + field, thick - deep), (rail + field + .7, thick - deep + .45)]
    V, T, E = [], [], []
    for i, (d, q) in enumerate(loops): V += [(x0 + d, y0 + d, z + q), (x1 - d, y0 + d, z + q), (x1 - d, y1 - d, z + q), (x0 + d, y1 - d, z + q)]; E += [1 if i in (2, 5) else .3 if i in (1, 3) else 0] * 4
    for i in range(len(loops) - 1):
        for j in range(4): a, b = i * 4 + j, i * 4 + (j + 1) % 4; T += [(a, b, b + 4), (a, b + 4, a + 4)]
    k = (len(loops) - 1) * 4; T += [(k, k + 1, k + 2), (k, k + 2, k + 3)]; p = Prim(V, T, paint, E); p.l = p.v if w > h else p.v[:, [1, 0, 2]]; p.solid = False; p.crease = 35; return p

def mould(profile, x0, x1, paint, z0=0, ends=True):
    """a moulding along x: profile = (z, y) from the wall at the bottom round to the wall at the top; ends: it turns the corner back to the wall z0"""
    P = np.asarray(profile, F); m = len(P); V, T = [], []
    ring = lambda x, s: [(x + s * (z - z0) * 0, y, z) for z, y in P]
    if ends:                                                       # a mitre: the end pieces run back along z
        c = P[:, 0].min(); st = [[(x0 - (z - c), y, z0) for z, y in P], [(x0 - (z - c), y, z) for z, y in P], [(x1 + (z - c), y, z) for z, y in P], [(x1 + (z - c), y, z0) for z, y in P]]
    else: st = [[(x0, y, z) for z, y in P], [(x1, y, z) for z, y in P]]
    V = np.array(st).reshape(-1, 3)
    for i in range(len(st) - 1):
        for j in range(m - 1): a = i * m + j; T += [(a, a + m, a + m + 1), (a, a + m + 1, a + 1)]
    p = Prim(V, T, paint); p.solid = False; p.crease = 40; a, b, c_ = (p.v[p.f[:, i]] for i in range(3))
    p.e = np.full(len(p.v), .35); return p

def arcs(*pts, n=4):
    """a profile from points; ('o', z, y) curves out, ('i', z, y) in: quarter rounds to the next point"""
    out = []; last = None
    for q in pts:
        if len(q) == 2: out.append(q); last = q; continue
        k, z, y = q; a = np.linspace(0, math.pi / 2, n + 1)[1:]; dz, dy = z - last[0], y - last[1]
        for t in a: out.append((last[0] + dz * math.sin(t), last[1] + dy * (1 - math.cos(t))) if k == "o" else (last[0] + dz * (1 - math.cos(t)), last[1] + dy * math.sin(t)))
        last = (z, y)
    return out
