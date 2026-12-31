"""What the windows look out on: foliage as soft volumes with leaves on them, trunks, the neighbours' houses, greenhouse, shed, tree house, sunflowers.
crown: 140 x 72 x 56, middle at the origin (whole trees, and small and flat: shrubs, ivy); trunk: foot at the origin, 124 high, a long branch towards +x;
hedge: 120 long from x = -60, foot at y = 0, its back at z = 14; the others: the frames of the groups in server/House/Garden.luau. The rooms are towards -z."""
from geo import *
from paint import *
SIZE, REACH, METAL, OUT = 1024, 12, False, 160
def foliage(rgb, s=1.0):
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); k = cells(l * (.42, .42, .42) + fbm(l * .3, 2, 4)[:, None] * .5, 3); k2 = cells(l * 1.05, 8); t = fbm(l * .07, 3, 5); up = np.clip(c.n[:, 1] * .8 + .2 - c.n[:, 2] * .15, -1, 1); C = mix(a * (.42, .5, .5), a * 1.12, np.clip(step(k, .0, .42) * .55 + step(k2, 0, .4) * .4 + t * .25, 0, 1)); C = C * (.86 + .24 * up)[:, None]; C = mix(C, a * (1.35, 1.12, .7), step(t + .5 * up, .35, .8) * .35); return C * (.72 + .28 * c.ao)[:, None], .88, 0, (.5 * step(k, 0, .4) + .2 * step(k2, 0, .4)) * s
    return Paint(f)
def leafy(rgb):
    def f(c): x, y = c.l[:, 0], c.l[:, 1]; a = np.asarray(rgb, F); v = step(np.abs(y), .12, .03) + .5 * step(np.abs(np.sin((np.abs(y) * 1.1 - x) * 3.2)), .25, .05); return mix(mix(a * .72, a * 1.12, np.clip(x * .22 + .4, 0, 1)), a * (1.35, 1.25, 1.1), np.clip(v, 0, 1) * .4) * (.75 + .25 * c.ao)[:, None], .7, 0, .03 * v
    return Paint(f)
G1, G2, G3 = (126, 182, 78), (102, 160, 76), (168, 204, 92)
def puff_(rgb, seed, r=10.0, n=11, m=8):
    q = ball(1.0, foliage(rgb), n, m); d = q.v / (np.linalg.norm(q.v, axis=1, keepdims=True) + 1e-9); q.v = d * (r * (1 + .15 * noise(d * 2.3, seed) + .10 * noise(d * 5.2, seed + 3)))[:, None]; q.l = q.v.copy(); q.crease = 80; q.solid = True; return q.set(den=.55)
def leaf(rgb): 
    pts = [(0, 0, 0), (1.7, -1.0, .1), (4.4, 0, -.35), (1.7, 1.0, .1), (1.9, 0, .42)]; q = Prim(pts, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], leafy(rgb)); q.solid = False; q.crease = 80; return q.set(whole=True, den=1.6, ao=.5)
def basis(n, r):
    t = r.normal(size=3); t -= n * (t @ n); t /= np.linalg.norm(t); d = t * .8 + n * .6 + np.array([0, -.25, 0]); d /= np.linalg.norm(d); s = np.cross(n, d); s /= np.linalg.norm(s) + 1e-9; return np.stack([d, s, np.cross(d, s)], 1)
def bunch(spots, seed, leaves=230, size=1.0, colours=(G1, G2, G3), keep=lambda p, n: True):
    """spots: x, y, z, r: balls of leaves that run into each other, and single leaves all over them"""
    r = np.random.default_rng(seed); L, base, S = [], [], np.array(spots, F)
    for i, (x, y, z, R) in enumerate(spots):
        k = i % 3
        if len(base) < 3: q = puff_(colours[k], seed + i); base.append((q, q.copy())); w = q
        else: w = twin(base[k][0]); w.v = base[k][1].v.copy()
        w.v = w.v @ rot(r.uniform(-25, 25), r.uniform(0, 360), r.uniform(-25, 25)).T * (R / 10, R / 10 * .9, R / 10) + (x, y, z); L.append(w)
    first = {}; n = 0; tries = 0
    while n < leaves and tries < leaves * 30:
        tries += 1; i = int(r.choice(len(S), p=S[:, 3] ** 2 / (S[:, 3] ** 2).sum())); d = r.normal(size=3); d[2] -= .5; d /= np.linalg.norm(d); p = S[i, :3] + d * S[i, 3] * (1, .9, 1) * r.uniform(.95, 1.1)
        if (np.linalg.norm((p - S[:, :3]) / (1, .9, 1), axis=1) < S[:, 3] * .97).any() or not keep(p, d): continue
        k = n % 3; R_ = basis(d, r) * (size * r.uniform(.8, 1.45))
        if k not in first: q = leaf(colours[(k + 2) % 3]); first[k] = (q, q.v.copy()); w = q
        else: w = twin(first[k][0])
        w.v = first[k][1] @ R_.T + p; w.puff = d; L.append(w); n += 1
    return L
def crown():
    spots = [(-48, -8, 0, 17), (-30, 10, 2, 20), (-8, 18, 4, 21), (16, 14, 0, 21), (38, 4, 2, 19), (54, -10, 0, 15), (-58, -20, -3, 10), (-20, -8, -8, 19), (8, -10, -9, 18), (30, -14, -6, 16), (-38, -22, -4, 11), (62, -22, 4, 8), (-16, 26, 6, 13), (24, 27, 8, 11), (0, 2, 12, 20), (-34, -2, 12, 17), (34, -4, 12, 17)]
    return bunch(spots, 5, 380, 1.95)
def hedge():
    r = np.random.default_rng(4); spots = []; x = -56
    while x < 58: R = r.uniform(9, 17); spots.append((x, R * .55, 14 - R * .9 - r.uniform(0, 5), R)); x += R * r.uniform(.8, 1.3)
    L = bunch(spots, 9, 230, 1.6, keep=lambda p, n: p[1] > .5 and n[2] < .3); fl = [(236, 128, 132), (250, 226, 190), (150, 132, 206)]; f0 = {}
    for i in range(26):
        sx, sy, sz, R = spots[int(r.integers(len(spots)))]; a = r.uniform(-1.1, 1.1); b = r.uniform(.1, 1.1); d = np.array([math.sin(a) * math.cos(b), math.sin(b), -math.cos(a) * math.cos(b)]); p = np.array([sx, sy, sz]) + d * R * (1, .9, 1) * 1.03; k = i % 3
        if k not in f0: q = ball((1.5, 1.5, 1.0), enamel(fl[k], .8, .7), 7, 5); q.v *= (1 + .16 * np.sin(np.arctan2(q.v[:, 1], q.v[:, 0]) * 5))[:, None]; f0[k] = (q.set(whole=True), q.v.copy()); w = q
        else: w = twin(f0[k][0]); w.v = f0[k][1].copy()
        w.v = w.v * r.uniform(.8, 1.4) + p; L.append(w)
    return [ghost(rbox((200, 100, 4), 0, None).at(0, 30, 16)), floor()] + L

def bark():
    def f(c):
        l = c.l; a = np.array((158, 128, 100), F); u = np.stack([l[:, 0] * .10, l[:, 1] * .55, l[:, 2] * .55], 1); r = np.abs(fbm(u, 4, 3)) ; k = step(r, .0, .13); t = fbm(c.p * .08, 3, 7); C = mix(a * .45, a * 1.08, k * .8 + t * .3); C = mix(C, (96, 118, 66), step(t - c.n[:, 2] * .2 + c.n[:, 1] * .3, .15, .6) * .5); return C * (.6 + .4 * c.ao)[:, None], .92, 0, .6 * k
    return Paint(f)
def trunk():
    b = bark(); L = [floor(-1)]
    def limb(pts, r, n=11): p = sweep(pts, r, b, n, smooth=4, caps=True); p.crease = 80; q = p.v; p.v = q + .55 * np.stack([noise(q * .16, 3), noise(q * .16, 4) * .3, noise(q * .16, 5)], 1); return p.set(den=.8)
    L.append(limb([(0, -9, 0), (.6, 6, 0), (-1.5, 30, .6), (-1, 58, 0), (-3, 88, 2), (-1, 124, 3)], [15.5, 11.2, 9.6, 8.8, 6.4, 3.6], 14))
    for a in (20, 95, 160, 215, 300): r = math.radians(a); c, s = math.cos(r), math.sin(r); L.append(limb([(c * 5, 8, s * 5), (c * 12, 0, s * 12), (c * 21, -4.5, s * 21), (c * 30, -9, s * 31)], [5.6, 4.6, 3.2, 1.6], 7))
    L.append(limb([(-1, 60, 0), (14, 76, -2), (36, 87, -5), (62, 92, -9), (74, 101, -10)], [6.4, 5.4, 4.2, 3.3, 1.6], 9)); L.append(limb([(-2, 52, 0), (-14, 74, 2), (-30, 94, 4), (-44, 116, 2)], [6.8, 5.6, 4.2, 2.2], 9)); L.append(limb([(-2, 84, 1), (12, 102, -5), (26, 122, -6)], [4.8, 3.6, 1.8], 7)); L.append(limb([(-16, 76, 2), (-34, 82, -8), (-52, 96, -10)], [4, 3, 1.4], 7)); L.append(limb([(36, 87, -5), (44, 100, 2), (46, 118, 4)], [3.4, 2.6, 1.3], 6))
    k = lathe([(0, 0), (3.0, 0), (3.4, .6), (2.6, 1.2), (1.6, .7), (0, .3)], b, 12).at(-1.6, 40, -8.6, rx=-90); L.append(k.set(den=1.2)); return L

def plaster(rgb): return stone(rgb, 7, .9, .05, tint=.16)
def shingles(rgb, w=5.0, h=4.2):
    """a roof seen along its slope: l.x along the ridge, l.y down"""
    def f(c):
        row = np.floor(c.l[:, 1] / h); x = c.l[:, 0] / w + (row % 2) * .5; i = np.floor(x); u, v = x - i, c.l[:, 1] / h - row; t = noise(np.stack([i * 1.7, row * 2.3, i * 0], 1), 5); a = np.asarray(rgb, F); C = col(a, len(u)) * (.92 + .22 * t + .12 * fbm(c.p * .3, 3, 2))[:, None]; g = step(np.abs(u - .5), .5, .42) * step(v, 0, .14); C = C * (.48 + .52 * g)[:, None]; C = mix(C, (112, 126, 78), step(fbm(c.p * .07, 4, 9), .2, .55) * .4); return C * (.6 + .4 * c.ao)[:, None], .85, 0, .3 * g + .25 * (1 - v)
    return Paint(f)
def bricks(rgb, w=6.0, h=2.6):
    def f(c):
        n = np.abs(c.n); x = np.where(n[:, 0] > n[:, 2], c.p[:, 2], c.p[:, 0]); y = np.where(n[:, 1] > .7, c.p[:, 2], c.p[:, 1]); row = np.floor(y / h); q = x / w + (row % 2) * .5; i = np.floor(q); u, v = q - i, y / h - row; t = noise(np.stack([i * 1.7, row * 2.3, i * 0 + 2], 1), 5); a = np.asarray(rgb, F); g = step(np.minimum(u, 1 - u) * w, .12, .32) * step(np.minimum(v, 1 - v) * h, .12, .32); C = mix((176, 164, 146), a * (.95 + .25 * t + .1 * fbm(c.p * .5, 3, 2))[:, None], g); return C * (.6 + .4 * c.ao)[:, None], .9, 0, .16 * g
    return Paint(f)
def boards(rgb, w=5.0, axis=0):
    """planks standing up; axis: which way they follow each other"""
    q = painted(rgb, 3, .7, .8, (150, 126, 98))
    def f(c, C, R, M, H): x = c.p[:, axis] / w if axis is not None else c.l[:, 1] / w; i = np.floor(x); u = x - i; g = step(np.minimum(u, 1 - u) * w, .05, .25); return C * ((.86 + .3 * (_h(i))) * (.4 + .6 * g))[:, None], R, M, H + .15 * g
    return q.also(f)
def _h(i): return noise(np.stack([i * 3.7, i * 0 + .5, i * 0], 1), 9)
def roof(w, run, y0, y1, paint, over=0, t=2.4, x=0, flip=1):
    """two slopes over depth +-run, eaves at y0, ridge at y1; the eaves sweep out a little"""
    L = []; ln = math.hypot(run, y1 - y0)
    for s in (-1, 1):
        def fn(u, v, s=s): z = run * u; y = y1 + (y0 - y1) * (u + .10 * u * (1 - u) * 2.2); xx = (v - .5) * w; xx = xx * s; return np.stack([x + xx, y + .5 * np.sin(xx * .05) * (1 - u), s * z], 1)
        p = sheet(fn, 5, 4, paint, t, (ln, w)); p.l = np.stack([p.l[:, 1], p.l[:, 0], p.l[:, 2]], 1)
        L.append(p)
    return L
def pane(w, h, frame, lit=None):
    """a window in a wall that looks to -z, its middle at the origin"""
    def g(c, C, R, M, H): x, y = c.l[:, 0], c.l[:, 1]; return mix(C, (238, 226, 204), step(np.abs(np.abs(x) - w * .5), w * .22, w * .16) * .8 * (y > -h * .4)), R, M, H
    gl = enamel(lit or (70, 88, 102), 4, .12).also(g); q = rbox((w, h, .8), .1, gl); q.l = q.v.copy(); L = [q]; L += [rbox((w + 3, 2, 2), .4, frame).at(0, y, -.6) for y in (-h / 2, h / 2)] + [rbox((2, h, 2), .4, frame).at(x, 0, -.6) for x in (-w / 2, w / 2)] + [rbox((1, h, 1.4), .3, frame).at(0, 0, -.6), rbox((w, 1, 1.4), .3, frame).at(0, h * .12, -.6), rbox((w + 5, 1.6, 4), .5, frame).at(0, -h / 2 - 1.4, -1.6)]; return L

def house():
    """168 wide, ridge at 178, wall face at z = -40"""
    pl, wt, rf, br = plaster((214, 192, 164)), painted((226, 220, 204), 5, .5, .4), shingles((156, 94, 74)), bricks((166, 104, 82), 5, 2.4); L = [floor(-10), rbox((168, 108, 76), 1.2, pl).at(0, 44, 0).set(den=.7)]; L.append(rbox((170, 16, 78), .8, br).at(0, -2, 0).set(den=.7)); L += [p.set(den=.75) for p in roof(182, 48, 97, 178, rf)]
    L.append(sweep([(-92, 179, 0), (-30, 178, 0), (30, 178.4, 0), (92, 179, 0)], 2.4, br, 7)); L.append(sweep([(-90, 96, -49), (90, 96, -49)], 1.9, wt, 7)); L.append(rod((82, 96, -46), (82, -8, -42), 1.4, wt, 7))
    gable = plate([(-38, 97), (38, 97), (0, 172)], 1.6, .2, pl, 1); gable.v = np.column_stack([gable.v[:, 2], gable.v[:, 1], gable.v[:, 0]]); gable.f = gable.f[:, ::-1]; L += [gable.at(-83, 0, 0).set(den=.6), twin(gable, 166)]
    L.append(rbox((17, 58, 15), .8, br).at(50, 172, 4)); L.append(rbox((20, 4, 18), .9, br).at(50, 200, 4)); pt = lathe([(0, 0), (2.4, 0), (2.8, 1), (2.2, 4), (2.6, 9), (3.1, 9.6), (2.4, 10), (2, 9)], stone((186, 110, 80), 2), 12).at(46, 202, 4); L += [pt, twin(pt, 8)]
    warm = (244, 196, 112); w1 = [p.at(-40, 68, -38.4) for p in pane(24, 30, wt, warm)]; L += w1; w2 = [p.at(8, 68, -38.4) for p in pane(24, 30, wt)]; L += w2 + [twin(p, 44) for p in w2]; w3 = [p.at(-46, 22, -38.4) for p in pane(34, 34, wt)]; L += w3; L += [twin(p, 90) for p in w3]
    L.append(rbox((20, 46, 2), .5, boards((92, 126, 132), 4)).at(0, 15, -39)); L.append(rbox((26, 3, 7), .8, wt).at(0, 41, -42)); d = [rbox((34, 26, 3), .6, wt).at(-52, 122, -36)]
    dg = plate([(-19, 0), (19, 0), (0, 16)], 3, .5, wt, 1).at(-52, 134, -36); L += [d[0], dg]; L += [p.at(-52, 121, -37.2) for p in pane(20, 20, wt, warm)]
    for s in (-1, 1): q = rbox((24, 1.8, 30), .5, rf).at(0, 0, 0, rz=s * -40).at(-52 + s * 10.6, 143, -25); q.l = q.v[:, [2, 0, 1]].copy(); L.append(q)
    side = rbox((1.6, 26, 26), .2, pl).at(-68, 122, -23); L += [side, twin(side, 32)]; return L

def shed():
    b, trim, rf = boards((124, 150, 142), 5.4), painted((206, 202, 184), 4, .6, .8), shingles((122, 92, 80), 6, 5); L = [floor(0), rbox((64, 66, 44), .6, b).at(0, 33, 0)]; L += roof(76, 27, 62, 86, rf, t=2)
    g = plate([(-22, 62), (22, 62), (0, 84)], 1.4, .2, boards((124, 150, 142), 5.4, 2), 1); g.v = np.column_stack([g.v[:, 2], g.v[:, 1], g.v[:, 0]]); g.f = g.f[:, ::-1]; L += [g.at(-31, 0, 0), twin(g, 62)]
    L.append(rbox((26, 60, .8), .1, enamel((40, 38, 38), 4, .9)).at(-11, 30, -22)); L += [span(x - 1.6, 0, -23.4, x + 1.6, 62, -21.8, .4, trim) for x in (-25, 3, -31, 31)]; L.append(span(-27, 60, -23.4, 5, 63.4, -21.8, .4, trim))
    D = rot(0, 70); d = [rbox((26, 59, 1.6), .4, boards((140, 166, 154), 5.2, None)).at(13, 0, 0)]; d[0].l = d[0].l[:, [0, 1, 2]]; d += [rbox((24, 3.4, 1.2), .3, trim).at(13, y, -1.2) for y in (-20, 18)] + [rbox((38, 3.4, 1.2), .3, trim).at(13, -1, -1.2, rz=0).at(0, 0, 0)] ; d = d[:3]; br = rbox((40, 3.2, 1.0), .3, trim).at(0, 0, 0, rz=56).at(13, -1, -1.1); d.append(br); d.append(ball(1.1, enamel((60, 56, 52), 1, .5), 8, 6).at(23, -2, -1.8)); L += [p.at(-24, 30, -22, R=D) for p in d]
    L += [p.at(18, 42, -21.8) for p in pane(16, 16, trim)]; L.append(rbox((15, 3.6, 5), .8, stone((176, 100, 70), 2)).at(18, 31.4, -25)); return L

def greenhouse():
    """the frame, the brick foot and what grows in it; the panes stay glass"""
    w = painted((222, 222, 210), 4, .5, .6, (150, 140, 124)); br = bricks((160, 110, 88), 5, 2.4); L = [floor(0), rbox((78, 14, 50), .6, br).at(0, 7, 0), rbox((80, 1.6, 52), .5, stone((196, 188, 170), 3)).at(0, 14.4, 0)]
    up = None
    for i in range(6):
        x = -37.4 + i * 14.96
        for s in (-1, 1):
            c = [(x, 15, s * 24), (x, 58, s * 24), (x, 63.4, s * 22.8), (x, 81, 0)]
            if up is None: a = sweep(c[:3], .85, w, 6, caps="flat"); b = sweep([(x, 62.4, s * 23.6), (x, 81, 0)], .8, w, 6, caps="flat"); up = (a, b); L += [a, b]
            else: L += [twin(q, x + 37.4) if s < 0 else twin(q, x + 37.4, flip=None).map(lambda v: v * (1, 1, -1)) for q in up]
            if s > 0:
                for q in L[-2:]: q.f = q.f[:, ::-1]; q.flipped = True
    for z in (-24, 24): L.append(rbox((78, 1.8, 2), .5, w).at(0, 62.4, z)); L.append(rbox((76, 1.2, 1.4), .4, w).at(0, 38, z))
    L.append(sweep([(-39.4, 81.6, 0), (39.4, 81.6, 0)], 1.5, w, 7))
    for x in (-37.4, 37.4): L.append(rbox((1.4, 1.6, 47), .4, w).at(x, 62.4, 0)); L.append(rbox((1.2, 1.2, 47), .4, w).at(x, 38, 0)); L.append(rbox((1.4, 64, 1.4), .4, w).at(x, 46, 0))
    for i, x in enumerate((-26, -9, 10, 27)): L += [q for q in bunch([(x, 24 + i % 2 * 4, -9, 8), (x + 3, 34 + i % 2 * 6, -7, 6.5), (x - 2, 42 + i % 3 * 5, -8, 4.5)], 20 + i, 14, 1.3)]
    tm = ball(1.7, enamel((214, 66, 46), 1, .3), 9, 6).at(-24, 28, -17.6).set(whole=True); L.append(tm); L += [twin(tm, a, b, c) for a, b, c in ((5, 7, 1.5), (18, 1, .4), (36, 8, .4), (41, 13, 2), (52, 2, .4), (-3, 12, 2.6))]; return L

def treehouse():
    b, t = boards((168, 194, 196), 6.4), wood((134, 100, 72), 4, .7, .8); L = [rbox((58, 3, 40), .7, t).at(0, 0, 0), rbox((44, 32, 28), .5, b).at(0, 17, 2)]
    for i, x in enumerate((-17, -6, 16)): L.append(rbox((7.4, 32 + i, 1.2), .3, painted((150 + i * 9, 176 + i * 6, 178), 4, .7, .9)).at(x, 17, -12.6, rz=(i % 2) * 3 - 1.5))
    for x0, y0, x1, y1 in ((-4.6, 13.2, 10.6, 13.6), (-4.6, 26.6, 10.6, 27.0)): L.append(rbox((15.4, 1.8, 2), .5, t).at(3, y0, -13.6, rz=3))
    for x in (-4.2, 10.4): L.append(rbox((1.8, 14, 2), .5, t).at(x, 20, -13.6, rz=3))
    L.append(rbox((1, 12, 1), .3, t).at(3, 20, -14.1, rz=3)); L.append(rbox((13, 1, 1), .3, t).at(3, 20, -14.1, rz=3)); rf = shingles((118, 98, 96), 6, 5)
    for s in (-1, 1): q = rbox((31, 2, 39), .7, rf); q.l = q.v[:, [2, 0, 1]].copy(); L.append(q.at(s * 12.4, 39, 0, rz=-s * 27))
    L.append(rbox((10, .8, 11), .3, enamel((104, 138, 142), 2, .4)).at(14.6, 39.2, -12, rz=-27)); L.append(sweep([(0, 46.5, -20), (0, 46.5, 20)], 1.3, t, 6)); pg = plate([(-22, 32), (22, 32), (0, 44)], 1.6, .2, b, 1).at(0, 0, -11.6); L.append(pg)
    L.append(rod((-24, 30, -10), (-27, 66, -10), .8, t, 7)); 
    def fl(u, v): x = (v - .5) * 16; y = (.5 - u) * 11; leg = 0; return np.stack([x - 18.4, 60 + y + .07 * x, -10 + 1.1 * np.sin(x * .5) + .4 * np.sin(y * .6)], 1)
    L.append(sheet(fl, 4, 8, cloth((236, 226, 206), 2, (196, 92, 76), 4, .9, stripes=lambda l: (l[:, 0] < 2.4) * 1.), .4, (11, 16)).set(whole=True)); rp = cloth((206, 188, 150), .8)
    for x in (-29, -23): L.append(sweep([(x, 1, -19), (x + .4, -30, -20.6), (x + 1, -66, -21)], .5, rp, 5, caps="flat"))
    r = sweep([(-30, -9.6, -19.9), (-21, -9.3, -19.9)], .75, t, 6); L.append(r); L += [twin(r, .15 * i, -9.6 * i, -.2 * i) for i in range(1, 6)]; return L

def sunflower():
    """90 high; the head at (4, 90, -2) looks to -z"""
    g = enamel((96, 132, 62), 1.5, .8); L = [sweep([(0, 0, 0), (1.6, 50, 0), (2.4, 78, .4), (4, 90, -1)], [1.6, 1.35, 1.15, 1.0], g, 7, smooth=4)]
    for s, y in ((1, 27), (-1, 46)):
        def fn(u, v, s=s, y=y): w = 4.6 * np.sin(u * math.pi) ** .8 * (1 - .25 * u); return np.stack([s * u * 13 + .8, y + 5 * np.sin(u * 2.4) - 1 * np.abs(v - .5) * 2 * 0, (v - .5) * 2 * w * s * -1], 1)
        L.append(sheet(fn, 6, 2, leafy((98, 138, 62)), .15, (6, 3)).set(whole=True))
    pt = [(0, -1.0, 0), (3, -1.7, -.2), (6.2, -1.3, .1), (8.4, 0, .9), (6.2, 1.3, .1), (3, 1.7, -.2), (0, 1.0, 0), (4, 0, -.55)]; p = Prim(pt, [(a, 7, b) for a, b in ((0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 0))], Paint(lambda c: (mix((214, 128, 34), (250, 198, 70), np.clip(c.l[:, 0] / 7 + .3 * np.sin(c.l[:, 1] * 7), 0, 1)), .7, 0, .03 * np.sin(c.l[:, 1] * 9)))); p.solid = False; p.crease = 80; p.set(whole=True, den=1.4); v0 = p.v.copy(); C0 = np.array((4, 90, -2.6)); n = 15
    for i in range(n * 2):
        q = p if i == 0 else twin(p); k = i >= n; q.v = (v0 * (.92 if k else 1, 1, 1) + (3.4, 0, .5 if k else 0)) @ rot(0, 0, i * 360 / n + (12 if k else 0)).T + C0; L.append(q)
    seed = Paint(lambda c: (mix((66, 40, 26), (138, 88, 44), step(cells(c.l * 1.9, 3), 0, .4) * (.5 + .5 * step(np.hypot(c.l[:, 0], c.l[:, 2]), 1.5, 4.6))), .9, 0, .12 * step(cells(c.l * 1.9, 3), 0, .4))); L.append(lathe([(0, 1.9), (2.4, 1.6), (4.2, 1.0), (5.0, 0), (4.6, -1), (0, -1.4)][::-1], seed, 18).at(*C0, rx=-90)); return L
THINGS = dict(crown=crown, trunk=trunk, hedge=hedge, house=house, greenhouse=greenhouse, shed=shed, treehouse=treehouse, sunflower=sunflower)
