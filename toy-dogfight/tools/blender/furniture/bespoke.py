"""Things in a cast that deserve more than their parts with round edges: one drawn surface instead of a hundred loose blocks.
SHAPES[set, piece](d) takes the parts it replaces out of d (parts and curves of build/cast/<set>.json) and gives pieces for them."""
import math
import numpy as np
from geo import Prim, F
from paint import Paint, fbm, noise, step, mix, col, cloth

def skin(P, closed_i, closed_j, paint, out, l=None):
    """grid of points (i, j, 3) -> one smooth surface; out(points) points away from its body"""
    P = np.asarray(P, F); n, m = P.shape[:2]; T = []
    for i in range(n if closed_i else n - 1):
        for j in range(m if closed_j else m - 1): a, b = i * m + j, i * m + (j + 1) % m; c, d = (i + 1) % n * m + j, (i + 1) % n * m + (j + 1) % m; T += [(a, b, d), (a, d, c)] if (i + j) % 2 else [(a, b, c), (b, d, c)]
    V = P.reshape(-1, 3); T = np.array(T); q = V[T]; g = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); T = T[np.linalg.norm(g, axis=1) > 1e-7]; q = V[T]; g = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); m_ = q.mean(1); w = np.einsum("ij,ij->i", g, out(m_)) < 0; T[w] = T[w][:, ::-1]
    p = Prim(V, T, paint, l=None if l is None else np.asarray(l, F).reshape(-1, 3)); p.crease = 180; p.solid = False; p.ao = .75; return p

def take(d, want):
    """the parts and curves for which want() says yes, out of d"""
    got = [p for p in d["parts"] + list(d.get("curves", ())) if want(p)]; ids = {id(p) for p in got}
    d["parts"] = [p for p in d["parts"] if id(p) not in ids]; d["curves"] = [p for p in d.get("curves", ()) if id(p) not in ids]; return got

def gloss(rgb, rough=.34, warm=(150, 128, 96)):
    """enamel or lacquer: even, a little cloudy, dirt only where nobody wipes"""
    a = np.asarray(rgb, float)
    def f(c): t = fbm(c.p * .16, 3, 5); C = col(a, len(c.l)) * (1 + .045 * t)[:, None]; C = mix(C, np.asarray(warm) * a / 255, step(c.ao, .7, .2) * .5); return C, rough + .05 * t + .12 * step(c.ao, .7, .3), 0, 0
    return Paint(f)

# Swim ring: one tyre, its stripes are paint; two turns of rope at every handhold --------------------------------------------------
def ring(d):
    got = take(d, lambda p: "z" in p and p["m"] == "SmoothPlastic" or p["m"] == "Carpet"); white = max((p for p in got if p.get("loop") and p["m"] != "Carpet"), key=lambda p: p["rad"]); C = np.array(white["path"], F).mean(0); R = np.linalg.norm(np.array(white["path"], F) - C, axis=1).mean(); r = 2.72; red, pale, rope = (150, 38, 32), (206, 200, 186), (190, 168, 124)
    def f(c):
        a = np.degrees(np.arctan2(c.l[:, 1], c.l[:, 2])) % 90; e = np.abs(a - 45); k = step(e, 25.4, 24.9); seam = step(np.abs(e - 25.1), .5, .1); t = fbm(c.p * .22, 3, 4)
        dash = (np.degrees(np.arctan2(c.l[:, 0], np.hypot(c.l[:, 1], c.l[:, 2]) - R)) % 24) < 14; stitch = step(np.abs(e - 23.4), .5, .25) * dash
        q = mix(np.asarray(pale, float), np.asarray(red, float), k) * (1 + .05 * t)[:, None]; q = mix(q, (206, 178, 150), stitch * .75); q = q * (1 - .38 * seam)[:, None]
        return q * (1 - .35 * step(c.ao, .7, .25))[:, None], .42 + .06 * t + .2 * seam, 0, 0
    n, m = 64, 16; P = [[(r * math.sin(b), (R + r * math.cos(b)) * math.sin(a), (R + r * math.cos(b)) * math.cos(a)) for b in (math.tau * j / m for j in range(m))] for a in (math.tau * i / n for i in range(n))]; P = np.array(P); base = P.copy()
    def away(q): z = q - C; h = np.hypot(z[:, 1], z[:, 2])[:, None]; return z - np.column_stack([z[:, 0] * 0, z[:, 1] / h[:, 0] * R, z[:, 2] / h[:, 0] * R])
    tyre = skin(P + C, True, True, Paint(f), away, base); tyre.den = 1.7; tyre.whole = True; L = [tyre]
    twist = lambda c: (lambda s, t: (mix(np.asarray(rope, float) * .8, np.asarray(rope, float) * 1.08, s) * (1 + .1 * t)[:, None] * (1 - .4 * step(c.ao, .7, .25))[:, None], .92, 0, 0))(.5 + .5 * np.sin((c.l[:, 0] * 22 + c.l[:, 1]) * 1.0), noise(c.p * 5, 3))
    for i in range(4):
        for o in (-1.5, 1.5):
            a = math.radians(45 + 90 * i + o); ax = np.array([0, math.sin(a), math.cos(a)]); W = []; l = []
            for u in range(18):
                b = math.tau * u / 18; e = np.array([math.sin(b), 0, 0]) + ax * math.cos(b); c0 = ax * R + e * (r + .26); side = np.cross(ax, [1, 0, 0]); W.append([c0 + (e * math.cos(w) + side * math.sin(w)) * .42 for w in (math.tau * j / 6 for j in range(6))]); l.append([(b, w, 0) for w in (math.tau * j / 6 for j in range(6))])
            mid = ax * R + C; g = skin(np.array(W) + C, True, True, Paint(twist), lambda q, m0=mid, s=side: (lambda z: z - (lambda f_: f_ / np.linalg.norm(f_, axis=1)[:, None] * (r + .26))(z - (z @ s)[:, None] * s))(q - m0), l); g.den = 1.3; L.append(g)
    return L

# Laundry basket: willow rods, over one stake and under the next, one surface outside and one inside -------------------------------
def basket(d):
    got = take(d, lambda p: p["m"] == "Wood" and p["s"] in ("Block", "band")); at = np.array([p["c"][:3] for p in got if p["s"] == "Block"], F); C = (at.min(0) + at.max(0)) / 2; rows, stakes, R, half = 17, 28, 29.6, 31.2; dark, light = np.array((74, 48, 27.)), np.array((168, 122, 72.))
    def paint(side):
        def f(c):
            u, v = c.l[:, 0], c.l[:, 1]; row = np.floor(v); w = v - row - .5; phase = np.cos(math.pi * (u + row + side)); own = np.sin(row * 12.9 + side * 4) * .5; rod = np.floor((w + .5) * 3); q = (w + .5) * 3 - rod - .5     # three rods lie side by side in a strand
            t = fbm(np.stack([u * 1.2, v * 14, row], 1), 3, 5); tone = .66 + .3 * phase + .1 * own + .08 * np.sin(rod * 5.1 + row * 2.3) + .14 * t; C = mix(dark, light * 1.06, np.clip(tone, 0, 1)); C = C * (1 - .3 * step(np.abs(q), .3, .5) - .5 * step(np.abs(w), .4, .5))[:, None]
            s = u - np.round(u); stake = step(np.abs(s), .36, .3) * step(phase, -.2, -.45); near = step(np.abs(w), .30, .42); C = mix(C, light * .86 * (1 + .12 * noise(np.stack([s * 30, v * 1.5, row * 0], 1), 2))[:, None] * (1 - .5 * step(np.abs(s), .16, .36))[:, None], stake * near); C = C * (1 - .35 * step(np.abs(np.abs(s) - .38), .07, 0) * step(phase, -.1, -.4))[:, None]
            return C * (1 - .4 * step(c.ao, .7, .2))[:, None], .72 - .1 * np.clip(phase, 0, 1), 0, 0
        return Paint(f)
    L = []
    for side, base in ((0, R + 1.1), (1, R - 1.1)):
        n = stakes * 2; P, l = [], []; o = 1 if side == 0 else -1
        ks = [(row, k) for row in range(rows) for k in ((-.5, -.17, .17) if row else (-.5, -.17, .17))] + [(rows - 1, .5)]
        for row, k in ks:
            z = -half + (row + .5 + k) / rows * 2 * half; edge = abs(k) == .5; ring_, li = [], []
            for i in range(n):
                u = i / 2; a = math.tau * i / n; ph = math.cos(math.pi * (u + row + side)); h = -.4 if edge else .42 * ph + .2; ring_.append((math.sin(a) * (base + o * h), math.cos(a) * (base + o * h), z)); li.append((u, row + .5 + k * .999, side))
            ring_.append(ring_[0]); li.append((n / 2, li[0][1], side)); P.append(ring_); l.append(li)
        g = skin(np.array(P) + C, False, False, paint(side), (lambda q, o=o: np.column_stack([(q - C)[:, 0] * o, (q - C)[:, 1] * o, q[:, 2] * 0])), l); g.den = 1.0; g.crease = 180; g.whole = True; g.ao = .6; L.append(g)
    return L

# The basin on the north wall: one piece of china from its foot over the rim to the floor inside -----------------------------------
def basin(d):
    pale = lambda p: tuple(p["k"]) in ((222, 216, 202), (180, 176, 164), (34, 44, 58)) and (p["s"] in ("Block", "band") or p["s"] == "tube" and p["rad"] > 1.2)
    got = take(d, pale); rim = max((p for p in got if p["s"] == "tube"), key=lambda p: len(p["path"])); Q = np.array(rim["path"], F); C = (Q.min(0) + Q.max(0)) / 2; y0 = C[1] - 8.6; long = np.ptp(Q[:, 0]) / 2; r0 = np.ptp(Q[:, 2]) / 2; a = long - r0; print("   basin", C, a, r0)
    prof = [(11.2, 0), (12.6, .15), (13.2, .7), (13.9, 2.4), (14.9, 4.4), (15.6, 5.6), (15.9, 6.8), (16.0, 7.6), (16.5, 7.9), (16.75, 8.6), (16.4, 9.5), (15.5, 9.95), (14.4, 9.6), (13.6, 8.6), (13.1, 7.2), (12.7, 5), (12.2, 2.6), (10.4, 1.25), (7.5, .95), (0.02, .9)]; prof = [(r + r0 - 15.4, y) for r, y in prof]; m = 22; P, l = [], []; s = 0; last = prof[0]
    for r, y in prof:
        s += math.hypot(r - last[0], y - last[1]); last = (r, y); r = max(r, .02); w = [(a + r * math.cos(t), r * math.sin(t)) for t in np.linspace(math.pi / 2, -math.pi / 2, m)] + [(-a - r * math.cos(t), r * math.sin(t)) for t in np.linspace(-math.pi / 2, math.pi / 2, m)]; P.append([(x, y, z) for x, z in w]); l.append([(y, s, 0)] * len(w))
    P = np.array(P); china = gloss((204, 198, 184), .3)
    def f(c):
        C_, R, M, H = china(c); y, s_ = c.l[:, 0], c.l[:, 1]; outside = s_ < 11; band = step(np.abs(y - 5.1), 1.0, .85) * outside; C_ = mix(C_, (32, 42, 58), band); return C_, R, M, H
    import functools
    n = P.shape[0]; mid = np.array([(r, y) for r, y in prof]); ptsC = P + (C[0], y0, C[2])
    def out(q):
        z = q - (C[0], y0, C[2]); cx = np.clip(z[:, 0], -a, a); rad = np.column_stack([z[:, 0] - cx, z[:, 2]]); rr = np.linalg.norm(rad, axis=1); e = rad / np.maximum(rr, 1e-6)[:, None]; seg = mid[1:] - mid[:-1]; ds = []
        for i, (p, g) in enumerate(zip(mid, seg)): t = np.clip(((rr - p[0]) * g[0] + (z[:, 1] - p[1]) * g[1]) / (g @ g), 0, 1); ds.append(np.hypot(rr - p[0] - t * g[0], z[:, 1] - p[1] - t * g[1]))
        g = seg[np.argmin(ds, 0)]; return np.column_stack([e[:, 0] * g[:, 1], -g[:, 0], e[:, 1] * g[:, 1]])
    q = skin(ptsC, False, True, Paint(f), out, l); q.crease = 180; q.den = 1.25; q.whole = True; return [q]

SHAPES = {("northwall", "ring"): ring, ("northwall", "sink"): basin, ("dressing", "basket"): basket}
