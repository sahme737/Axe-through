"""Whole groups of a map baked as they stand. The game's builders draw them from parts; tools/harness/dump_cast.luau writes those parts
down (build/cast/<set>.json, entries of src/shared/Config/Casts.luau), and here each part becomes a piece with round edges, wear and
shade, as few triangles as its size needs. What nobody sees is left out. bake.py <set> comes here for a set that has no module of its own;
MORE says what is special about one. All of them:  for s in $(python3 cast.py); do python3 bake.py $s; done"""
import json, math, os, re, sys, types
import numpy as np
from geo import Prim, lathe, ghost, sweep, F
from bespoke import SHAPES
from paint import Paint, cells, fbm, noise, step, mix, col, wood, leather, cloth, china, metal, enamel, painted, paper, stone, leaves
ROOT = os.path.abspath(os.path.dirname(os.path.abspath(__file__)) + "/../../..")

def plush(rgb, s=1):
    """soft toy: short pile, brushed every way, a seam down the middle"""
    a = np.asarray(rgb, float)
    def f(c):
        l = c.l / s; nap = fbm(l * .9, 3, 4); hair = noise(l * (9, 5, 9) + nap[:, None] * 2, 7); C = mix(a * .8, a * 1.14, nap * .45 + .5 + .2 * hair); seam = step(np.abs(l[:, 2] + .05 * noise(l * 2, 3)), .09, .02)
        C = C * (1 - .38 * seam)[:, None]; C = mix(C, a * 1.25 + 12, step(c.n[:, 1], .3, 1) * .16); C = C * (1 - .4 * step(c.ao, .7, .25))[:, None]; return C, .96, 0, (.03 * hair - .07 * seam) * s
    return Paint(f)

def foam():
    """soap: light goes through it, so it is never dark"""
    def f(c): k = cells(c.l * 1.3, 4); t = fbm(c.l * .5, 3, 2); C = mix((182, 188, 186), (212, 211, 204), t * .5 + .6 + .2 * c.n[:, 1]); return mix(C, (190, 204, 206), step(k, .12, 0) * .3), .6, 0, .02 * step(k, 0, .2)
    q = Paint(f); q.ao = .3; return q
def leaf(rgb):
    a = np.asarray(rgb, float)
    def f(c): t = fbm(c.l * (.25, 1.2, 1.2), 3, 4); v = step(np.abs(c.l[:, 2]), .1, .03); C = mix(a * .82, a * 1.2, t * .6 + .5 + .15 * c.n[:, 1]); C = mix(C, a * 1.35 + 14, v * .3); return C * (1 - .35 * step(c.ao, .6, .2))[:, None], .5, 0, .02 * t
    return Paint(f)

def tin(rgb, s=1, rough=.32, chip=1, under=(150, 146, 138), metal_=0):
    """the paint of a toy: smooth and even, rubbed off on edges only, dirt in corners"""
    a = np.asarray(rgb, float)
    def f(c):
        l = c.l / s; t = fbm(l * .22, 3, 3); C = col(a, len(l)) * (1 + .07 * t)[:, None]; C = mix(C, a * 1.22 + 14, c.e * .4); k = step(c.e * (.75 + .9 * fbm(l * 1.3, 3, 11)), .74, .86) * chip; C = mix(C, under, k * .8)
        d = step(c.ao, .7, .25); C = mix(C, a * .42, d * .5); sc = step(noise(l * (.6, 9, 9), 5), .72, .85); C = mix(C, a * 1.2 + 10, sc * .25); return C, rough + .05 * t + .15 * k + .2 * d + .1 * sc, metal_ * k, -.012 * k * s
    return Paint(f)

def tile(rgb, s=1): return china(rgb, s, .22)
def brick(rgb, s=1):
    a = np.asarray(rgb, float)
    def f(c):
        l = c.l / s; row = np.floor(l[:, 1] / 1.1); u = l[:, 0] + l[:, 2] + (row % 2) * 1.4; k = np.floor(u / 2.8); m = np.minimum(np.abs(u / 2.8 - np.round(u / 2.8)) * 2.8, np.abs(l[:, 1] / 1.1 - np.round(l[:, 1] / 1.1)) * 1.1); j = step(m, .11, .05)
        C = col(a, len(l)) * (1 + .16 * np.sin(row * 12.9 + k * 78.2) + .12 * fbm(l, 4, 3))[:, None]; C = mix(C, (150, 142, 128), j * .8); return C, .9, 0, (.05 * fbm(l * 2, 3, 2) - .09 * j) * s
    return Paint(f)

SOFT = {"Plush", "Penguin", "Octopus", "Sheep", "Mouse", "Elephant", "Giraffe", "Dinosaur", "Snail", "TeddyWall", "CoatRack", "Quilt", "MountTowel", "TowelDam", "Shirts", "Dodo"}
GREEN = {"Plant", "Palm", "Ivy", "Flowers", "Sill", "Terrace", "WindowLedge"}
WOODEN = {"LetterBlocks", "Skittle", "RockingHorse", "BlockCastle", "Rings", "NestingDoll", "Xylophone"}
def by_material(p):
    m, k, r, s = p["m"], p["k"], p["r"], p["s"]; k = [v * min(1, 208 / max(max(k), 1)) for v in k]; big = max(p["z"]); own = set(p["g"].split("."))
    if m == "SmoothPlastic" and r < .06 and own & SOFT:
        if big < 1.4 and max(k) < 70: return china(k)                       # eyes and noses shine
        if s in ("Egg", "Ball", "Cylinder"): return plush(k)
        return cloth(k, .4)
    if m == "SmoothPlastic" and own & GREEN and k[1] > max(k[0], k[2]) + 8: return leaf(k)
    if s in ("Ball", "Egg") and m == "SmoothPlastic" and min(k) > 175 and own & {"Tub", "Harbour", "Airing", "Dressing", "ShowerCorner", "NorthWall"}: return foam()
    if m == "SmoothPlastic" and own & WOODEN: return painted(k, .6, .42, .8)
    if m in ("Wood", "WoodPlanks"): return wood(k, .5 if big < 12 else 1, .5, wear=.7)
    if m in ("Metal", "DiamondPlate", "Foil", "CorrodedMetal"):
        lo, hi = min(k), max(k); bare = r >= .13 or hi - lo < 18
        return metal(k, .42, .6, .5) if bare else tin(k, .8, .3, 1, (168, 164, 156), 1)
    if m in ("Fabric", "Carpet"): return cloth(k, .5)
    if m == "Leather": return leather(k, .6)
    if m == "Marble": return stone(k, .7, .28, veins=np.asarray(k) * .62)
    if m == "Brick": return brick(k)
    if m in ("Concrete", "Slate", "Plaster", "Sand", "Sandstone", "Limestone", "Rock", "Granite", "Cobblestone", "Pebble", "Ground", "Basalt"): return stone(k, .8, .88)
    if m in ("Grass", "LeafyGrass"): return leaves(k, .6)
    if m in ("Ice", "Glacier", "Snow"): return stone(k, 1, .5)
    if r <= .001: return paper(k, .6)
    if r >= .12: return china(k)
    return tin(k, .8, .36, .7, np.asarray(k) * .4 + 110)

class Worn:
    """the paint of a plain shape: how near an edge a place is comes from the place itself, so a box needs no extra triangles for it"""
    def __init__(s, paint, kind, half, axes, met=()): s.paint, s.kind, s.half, s.axes, s.met = paint, kind, half, axes, met
    def __call__(s, c):
        back = np.empty_like(c.l); back[:, s.axes] = c.l; d = s.half - np.abs(back); w = min(.34, s.half.max() * .16)
        for a, side in s.met: d[:, a] = np.where(back[:, a] * side > 0, 9, d[:, a])               # there it runs on in the next piece
        if s.kind == "cyl": rim = s.half[1] - np.hypot(back[:, 1], back[:, 2]); near = np.maximum(d[:, 0], rim)
        else: near = np.sort(d, 1)[:, 1]
        c.e = np.maximum(c.e * .6, 1 - step(near, 0, w)).astype(np.float32); return s.paint(c)

def cbox(z, b):
    """box with cut edges: 44 triangles, or 12 when b is 0"""
    h = np.asarray(z, F) / 2
    if b <= 0: 
        V = np.array([[x, y, w] for x in (-1, 1) for y in (-1, 1) for w in (-1, 1)], F) * h; Q = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]; return V, np.array([t for q in Q for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))])
    V, I = [], {}
    for x in (-1, 1):
        for y in (-1, 1):
            for w in (-1, 1):
                for a in range(3): s = np.array([x, y, w], F); p = s * (h - b); p[a] = s[a] * h[a]; I[x, y, w, a] = len(V); V.append(p)
    V = np.array(V); T = []
    def add(*q):
        a, b_, c = V[q[0]], V[q[1]], V[q[2]]; q = q if np.cross(b_ - a, c - a) @ sum(V[i] for i in q) > 0 else q[::-1]; T.append(q[:3])
        if len(q) == 4: T.append((q[0], q[2], q[3]))
    def at(a, s, b1, s1, b2, s2, f): k = [0, 0, 0]; k[a], k[b1], k[b2] = s, s1, s2; return I[(*k, f)]
    for a in range(3):
        b1, b2 = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1): add(*(at(a, s, b1, u, b2, v, a) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))))
        for u in (-1, 1):
            for v in (-1, 1): add(at(a, -1, b1, u, b2, v, b1), at(a, 1, b1, u, b2, v, b1), at(a, 1, b1, u, b2, v, b2), at(a, -1, b1, u, b2, v, b2))
    for x in (-1, 1):
        for y in (-1, 1):
            for w in (-1, 1): add(*(I[x, y, w, a] for a in range(3)))
    return V, np.array(T)

def pick(x, table):
    for lim, v in table:
        if x < lim: return v
    return table[-1][1]

def tube(z, fine=1, met=False):
    """cylinder along x"""
    L, r = z[0], min(z[1], z[2]) / 2; n = pick(r * fine, ((.22, 5), (.5, 7), (1, 9), (1.8, 12), (3.2, 15), (6, 18), (12, 24), (1e9, 32))); b = min(.12 * r + .05, L * .25, .4) if r > .85 and L > .7 and not met else 0
    a = (np.arange(n) + .5) * 2 * math.pi / n; ring = np.column_stack([np.zeros(n), np.cos(a), np.sin(a)]); R = [(-L / 2, r - b), (-L / 2 + b, r), (L / 2 - b, r), (L / 2, r - b)] if b else [(-L / 2, r), (L / 2, r)]
    V = np.concatenate([ring * q + [x, 0, 0] for x, q in R]); T = []
    for i in range(len(R) - 1):
        for j in range(n): p, q = i * n + j, i * n + (j + 1) % n; T += [(p, q, q + n), (p, q + n, p + n)]
    k = (len(R) - 1) * n; T += [(0, j + 1, j) for j in range(1, n - 1)] + [(k, k + j, k + j + 1) for j in range(1, n - 1)]; T = np.array(T); x = V[T]; m = x.mean(1)
    flip = np.einsum("ij,ij->i", np.cross(x[:, 1] - x[:, 0], x[:, 2] - x[:, 0]), m) < 0; T[flip] = T[flip][:, ::-1]; return V, T

def round_(z, fine=1):
    r = max(z) / 2 * fine; n, m = pick(r, ((.45, (6, 4)), (1, (9, 6)), (2, (12, 7)), (2.5, (13, 8)), (3.4, (14, 8)), (6, (18, 11)), (12, (24, 14)), (1e9, (32, 18)))); a = np.linspace(-math.pi / 2, math.pi / 2, m); p = lathe(np.column_stack([np.cos(a).clip(0), np.sin(a)]), None, n); return p.v * (np.asarray(z, F) / 2), p.f

def wedge(z, corner=False):
    x, y, w = np.asarray(z, F) / 2; V = np.array([(-x, -y, -w), (x, -y, -w), (x, -y, w), (-x, -y, w), (x, y, w), (-x, y, w)], F); T = [(0, 1, 2), (0, 2, 3), (3, 2, 4), (3, 4, 5), (0, 5, 4), (0, 4, 1), (1, 4, 2), (0, 3, 5)]
    if corner: V = np.array([(-x, -y, -w), (x, -y, -w), (x, -y, w), (-x, -y, w), (x, y, -w)], F); T = [(0, 1, 2), (0, 2, 3), (0, 4, 1), (1, 4, 2), (2, 4, 3), (3, 4, 0)]
    T = np.array(T); q = V[T]; out = np.einsum("ij,ij->i", np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), q.mean(1) - V.mean(0)) < 0; T[out] = T[out][:, ::-1]; return V, T

def bar(z, b, a):
    """box whose long edges are cut, not its ends along axis a: a piece of a curve"""
    h = np.asarray(z, F) / 2; u, v = (a + 1) % 3, (a + 2) % 3; O = [(h[u], h[v] - b), (h[u] - b, h[v]), (b - h[u], h[v]), (-h[u], h[v] - b), (-h[u], b - h[v]), (b - h[u], -h[v]), (h[u] - b, -h[v]), (h[u], b - h[v])]; V = np.zeros((16, 3)); V[:, u] = [o[0] for o in O] * 2; V[:, v] = [o[1] for o in O] * 2; V[:8, a], V[8:, a] = -h[a], h[a]
    T = [t for i in range(8) for t in ((i, (i + 1) % 8, (i + 1) % 8 + 8), (i, (i + 1) % 8 + 8, i + 8))] + [(0, i + 1, i) for i in range(1, 7)] + [(8, 8 + i, 9 + i) for i in range(1, 7)]; T = np.array(T); q = V[T]; w = np.einsum("ij,ij->i", np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), q.mean(1)) < 0; T[w] = T[w][:, ::-1]; return V, T

def meets(parts):
    """for every part the sides, (axis, which end), where another part of the same colour takes over: a rim, an arch, a hose, a frame"""
    out = [[] for _ in parts]; C = np.array([p["c"][:3] for p in parts], F); R = np.array([p["c"][3:] for p in parts], F).reshape(-1, 3, 3); H = np.array([p["z"] for p in parts], F) / 2; K = np.array([p["k"] for p in parts]); kind = np.array([p["s"] for p in parts]); own = (kind == "Block") | (kind == "Cylinder")
    for i, p in enumerate(parts):
        if not own[i]: continue
        near = np.nonzero(own & (K == K[i]).all(1) & (np.linalg.norm(C - C[i], axis=1) < np.linalg.norm(H, axis=1) + np.linalg.norm(H[i]) + .2))[0]; near = near[near != i]
        if not len(near): continue
        for a in range(3 if p["s"] == "Block" else 1):
            for side in (-1, 1):
                e = np.zeros(3); e[a] = side * (H[i][a] + .12); q = np.einsum("nji,nj->ni", R[near], C[i] + R[i] @ e - C[near])
                if (np.abs(q) <= H[near] * 1.0 + .1).all(1).any(): out[i].append((a, side))
    return out

def solid(p, paint, fine=1, met=()):
    s, z = p["s"], p["z"]; kind = "box"; crease = 50
    if s == "Block": t = min(z); b = 0 if t < 1.1 else min(.1 * t + .06, .4); axes = {a for a, _ in met}; V, T = cbox(z, b) if not axes or not b else bar(z, b, *axes) if len(axes) == 1 else cbox(z, 0)
    elif s == "Cylinder": V, T = tube(z, fine, bool(met)); kind = "cyl"
    elif s == "Ball": V, T = round_([min(z)] * 3, fine); kind = "egg"; crease = 180
    elif s == "Egg": V, T = round_(z, fine); kind = "egg"; crease = 180
    else: V, T = wedge(z, s == "CornerWedge")
    ax = [0, 1, 2] if s != "Block" else [int(np.argmax(z)), (int(np.argmax(z)) + 1) % 3, (int(np.argmax(z)) + 2) % 3]; q = Prim(V, T, paint if kind == "egg" or paint is None else Worn(paint, kind, np.asarray(z, F) / 2, ax, met), l=V[:, ax]); q.crease = crease; q.ao = .75; return q

def place(q, c, R0=None):
    R = np.array(c[3:], F).reshape(3, 3); q.v = q.v @ R.T + np.array(c[:3], F); return q

def bent(P, loop, step=10, most=14):
    """a path with its corners made round, as wide as the halves of its sides allow; a point about every `step` degrees"""
    Q = [np.array(x, F) for x in P]; m = len(Q); out = [] if loop else [Q[0]]
    for i in range(m) if loop else range(1, m - 1):
        a, b, c = Q[i - 1], Q[i], Q[(i + 1) % m]; la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b); cut = min(la, lc) * .499; A, D = b + (a - b) / la * cut, b + (c - b) / lc * cut
        w = math.degrees(math.acos(np.clip((b - a) @ (c - b) / la / lc, -1, 1))); n = int(np.clip(math.ceil(w / step), 1, most))
        for f in np.linspace(0, 1, n + 1):
            x = (1 - f) ** 2 * A + 2 * f * (1 - f) * b + f * f * D
            if not out or np.linalg.norm(x - out[-1]) > .02: out.append(x)
    if not loop: out.append(Q[-1])
    elif np.linalg.norm(out[0] - out[-1]) < .02: out.pop()
    return np.array(out)

def curved(g, paint, fine=1):
    """what Shared/Round found: a tube, a turned thing, a rim of boards"""
    P = np.array(g["path"], F); loop = g["loop"]; long = np.ptp(P, axis=0).max()
    if g["s"] == "tube":
        r = g["rad"]; n = pick(r * fine, ((.12, 4), (.3, 5), (.7, 6), (1.5, 8), (3, 11), (6, 14), (1e9, 18))); C = bent(P, loop, (4 if long > 70 else 6 if long > 30 else 11 if long > 10 else 18) / min(1, fine) ** .7); up = (0, 1, 0)
        if abs((C[1] - C[0])[1]) > .8 * np.linalg.norm(C[1] - C[0]): up = (1, 0, 0)
        q = sweep(C, r, paint, n, up=up, closed=loop, caps="flat"); q.crease = 60
    elif g["s"] == "band":
        a, b = np.array(g["shape"][0], F) / 2; b_ = min(.12 * min(a, b) + .04, .4) if min(a, b) > .3 else 0; S = [(a, -b), (a, b), (-a, b), (-a, -b)] if not b_ else [(a, b_ - b), (a, b - b_), (a - b_, b), (b_ - a, b), (-a, b - b_), (-a, b_ - b), (b_ - a, -b), (a - b_, -b)]
        q = sweep(bent(P, loop, 6 if long > 60 else 9), 1, paint, up=g["up"], closed=loop, section=S); q.crease = 40
    else:
        prof, y = [], 0; S = g["shape"]; tall = sum(h for _, h in S)
        for r, h in S: prof.append((r, y + h / 2)); y += h
        a = np.clip(S[0][0] + (S[0][0] - S[1][0]) * .5, .6 * S[0][0], 1.3 * S[0][0]); b = np.clip(S[-1][0] + (S[-1][0] - S[-2][0]) * .5, .3 * S[-1][0], 1.3 * S[-1][0]); wide = max(r for r, _ in S); n = pick(wide * fine, ((.5, 6), (1, 8), (1.8, 10), (3.2, 14), (6, 18), (1e9, 24)))
        from scipy.interpolate import PchipInterpolator
        Y = np.array([0] + [y for _, y in prof] + [tall]); R = np.array([a] + [r for r, _ in prof] + [b]); keep = np.r_[True, np.diff(Y) > 1e-3]; f = PchipInterpolator(Y[keep], R[keep]); ys = Y[keep] if wide < 1.6 else np.unique(np.r_[Y[keep], (Y[keep][1:] + Y[keep][:-1]) / 2]); e = min(.1 * wide, .2, tall * .05)
        q = lathe([(0, 0), (max(a - e, .02), 0), (a, e), *[(float(f(v)), v) for v in ys if e * 1.5 < v < tall - e * 1.5], (b, tall - e), (max(b - e, .02), tall), (0, tall)], paint, n); q.crease = 50; d = (P[1] - P[0]) / np.linalg.norm(P[1] - P[0]); x = np.cross((1, 0, 0) if abs(d[0]) < .9 else (0, 0, 1), d); x /= np.linalg.norm(x); q.at(R=np.column_stack([x, d, np.cross(x, d)])); q.v = q.v + P[0]
    q.ao = .75; q.big = max(long, 2 * g["rad"]); return q

def zones(parts):
    """slices that pretend to be a ball: the cloud belts of a planet. {index: (radius, from, to)} in the slice's own axis"""
    out = {}; balls = [p for p in parts if p["s"] == "Ball" and p["z"][0] > 5]
    for i, p in enumerate(parts):
        if p["s"] != "Cylinder": continue
        axis = np.array(p["c"][3:], F).reshape(3, 3)[:, 0]
        for b in balls:
            d = np.array(p["c"][:3], F) - np.array(b["c"][:3], F); y = d @ axis; R = b["z"][0] / 2
            if p["g"] == b["g"] and np.linalg.norm(d - axis * y) < .05 and abs(y) < R and .85 * R < math.hypot(p["z"][1] / 2, abs(y) - p["z"][0] / 2) < 1.1 * R:
                out[i] = (R, y - p["z"][0] / 2, y + p["z"][0] / 2); out[parts.index(b)] = (R * .998, -R * .9975, R * .9975); b["c"] = b["c"][:3] + p["c"][3:]; break  # the ball itself as fine, and turned like its belts
    return out
def zone(R, y0, y1, paint, fine=1):
    ys = np.linspace(y0, y1, max(2, int((y1 - y0) / R / .12) + 1)); r = R * 1.006; n = pick(R * fine, ((3, 18), (6, 26), (9, 32), (1e9, 40))); q = lathe([(math.sqrt(max(r * r - y * y, 1e-4)), y - (y0 + y1) / 2) for y in ys], paint, n); q.v = np.column_stack([q.v[:, 1], -q.v[:, 0], q.v[:, 2]]); q.l = q.v.copy(); q.crease = 180; q.solid = False; q.ao = .75; return q

_M = {}
def mesh(key):
    """a finished piece of furniture, as something that hides and shades"""
    name = key.split("_")[0]
    if name not in _M: path = f"{ROOT}/build/furniture/{name}.json"; _M[name] = json.load(open(path)) if os.path.exists(path) else {}
    m = _M[name].get(key); return None if m is None else np.array(m["p"], F).reshape(-1, 3)

def ghosts(part, lo, hi, room):
    s, z, c = part["s"], np.array(part["z"], F), part["c"]; R = np.array(c[3:], F).reshape(3, 3); at = np.array(c[:3], F)
    if s == "Block" and np.allclose(np.abs(R).max(0), 1, atol=1e-3):
        h = np.abs(R) @ z / 2; a, b = np.maximum(at - h, lo - room), np.minimum(at + h, hi + room)
        if (b - a < .02).any(): return None
        V, T = cbox(b - a, 0); return ghost(Prim(V + (a + b) / 2, T, None))
    if s not in ("Block", "Cylinder", "Ball", "Egg", "Wedge", "CornerWedge"):
        V = mesh(s)
        if V is None: return None
        V = (V * z) @ R.T + at; near = ((V > lo - room) & (V < hi + room)).all(1).reshape(-1, 3).all(1); V = V.reshape(-1, 3, 3)[near].reshape(-1, 3)
        if not len(V): return None
        q = ghost(Prim(V, np.arange(len(V)).reshape(-1, 3), None)); q.solid = False; return q
    if z.max() > 40: return None
    return ghost(place(solid(part, None), c))

def behind(turn, lim=-.5):
    """HIDE for things in a case: faces turned to its back wall. turn(piece) -> the way out"""
    def f(piece, p): a, b, c = (p.v[p.f[:, i]] for i in range(3)); n = np.cross(b - a, c - a); return n @ np.asarray(turn(piece), F) < lim * (np.linalg.norm(n, axis=1) + 1e-12)
    return f

def things(name, dress=None, fine=1, room=5, small=2.4, extra=()):
    path = f"{ROOT}/build/cast/{name}.json"; D = json.load(open(path)) if os.path.exists(path) else {}; first = {}
    def make(piece):
        own = SHAPES.get((name, piece)); L = own(D[piece]) if own else []; parts = D[piece]["parts"]; joined = meets(parts); round_ = zones(parts)
        for i, p in enumerate(parts):
            if min(p["z"]) <= 0: continue
            paint, den = (dress and dress(p)) or (by_material(p), 1); q = solid(p, paint, fine, joined[i]); big = max(p["z"]); q.den = den * (1.25 if big < 4 else 1 if big < 12 else .8 if big < 25 else .6); key = (p["s"], tuple(np.round(p["z"], 1)), tuple(p["k"]), p["m"], p["r"], tuple(joined[i]))
            if getattr(paint, "ao", None): q.ao = paint.ao
            if big < small:                                                 # the tenth button is the first one again
                if key in first and len(first[key].f0) == len(q.f): q.src = first[key]
                else: first[key] = q; q.f0 = q.f
            if i in round_: q = zone(*round_[i], paint, fine); q.den = 1.0; q.f0 = q.f
            q.seed = 1 + (i * 37 + len(piece) * 11) % 97; L.append(place(q, p["c"]))
        for i, g in enumerate(D[piece].get("curves", ())): paint, den = (dress and dress(g)) or (by_material(g), 1); q = curved(g, paint, fine); q.den = den * (1.1 if q.big < 6 else .8 if q.big < 25 else .6); q.seed = 5 + i * 31 % 89; q.ao = getattr(paint, "ao", .75); L.append(q)
        if not L: return L
        lo, hi = np.min([q.v.min(0) for q in L], 0), np.max([q.v.max(0) for q in L], 0); G = [ghosts(g, lo, hi, room) for g in D[piece]["ghosts"]]; return L + [g for g in G if g is not None and len(g.f)] + [g for e in extra for g in e(lo, hi)]
    return {n: (lambda n=n: make(n)) for n in sorted(D)}

# HIDE: see behind(). fine: how round its round things are; small: up to this size, equal parts share a picture
MORE = {**{f"shelf{n}": dict(HIDE=behind(lambda piece: (-1 if piece[:4] == "west" else 1, 0, 0)), fine=.56) for n in "ABC"},
        "storeedge": dict(fine=.44), "storeback": dict(fine=.55), "tubs": dict(fine=.64), "harbour": dict(fine=.7), "northwall": dict(fine=.85), "planets": dict(fine=.8), "bones": dict(fine=.8), "storeplaza": dict(fine=.5), "halls2": dict(fine=.85), "airing": dict(fine=.72), "dressing": dict(fine=.85)}
def stairs(p):
    """the white of the stairs in the hall: old ivory, not paper, for the sun comes straight at it"""
    if not p["g"].endswith("Stairs") or p["m"] != "SmoothPlastic" or min(p["k"]) < 165: return None
    return tin([v * k for v, k in zip(p["k"], (.76, .68, .57))], .8, .58, .5, (118, 92, 62)), 1
MORE["hallway"] = dict(dress=stairs)
def names(): return dict(re.findall(r'^\t(\w+) = "([CNRM]+)",$', open(ROOT + "/src/shared/Config/Casts.luau").read(), re.M))
def module(name):
    maps = names()[name]; more = dict(MORE.get(name, {})); opts = {k: more.pop(k) for k in ("dress", "fine", "room", "small", "extra") if k in more}
    return types.SimpleNamespace(**{**dict(THINGS=things(name, **opts), SIZE=1024, REACH=4, OUT=40, RAYS=160, METAL="M" in maps, NORMAL="N" in maps), **more})
if __name__ == "__main__": print(*names())
