"""Museum: the grand stair, a column, a stretch of balustrade, the pyramid, the mammoth. Bathroom: the vanity and the mirror cabinet.
Frames: server/Maps/Museum (Hall, Bits, Egypt), server/Maps/Bathroom/NorthWall. column: r 3.6, 55 high, foot at the origin;
rail: 30 long from x = 0 with one post at x = 0; the mirrors of the cabinet stay parts, they shine by themselves."""
from geo import *
from paint import *
SIZE, REACH, METAL, OUT = 1024, 9, True, 110
BR, GOLD = metal((190, 146, 76), .32, 2, .7), metal((206, 160, 78), .28, 2, .6)
ST, SL, SD = stone((156, 149, 139), 4, .85, .05, tint=.2), stone((184, 177, 164), 4, .82, .05, tint=.18), stone((112, 107, 102), 4, .85, .05, tint=.2)
MAH = wood((104, 58, 42), 3, .3, .6)

def stair():
    L = [floor(), wall(-200, 0, -140, 200, 160, -125)]; red = cloth((66, 126, 102), 1.5, (50, 100, 82), 4); edge = (178, 140, 78)
    def worn(c, C, R, M, H): k = step(np.abs(c.p[:, 0]), 15, 3) * step(fbm(c.p * (.15, 1, .2), 3, 6), -.3, .3) * (c.n[:, 1] > .7) * .3; return mix(C, (206, 199, 186), k), R - .1 * k, M, H
    def runner(c, C, R, M, H): a = np.abs(c.p[:, 0]); k = step(np.abs(a - 15.2), .55, .35) + step(np.abs(a - 13.9), .3, .15); foot = step(a, 11, 3) * step(fbm(c.p * .4, 3, 5), -.4, .4) * .28; C = mix(C, edge, np.clip(k, 0, 1) * .85); return mix(C, (128, 156, 132), foot), R, M, H
    proto = []
    for i in range(16):
        z = -46 - i * 2.5; q = [rbox((56.6, 2.06, 4.2), .42, SL.also(worn) if i % 2 else ST.also(worn), 2, (4, 1, 1)).at(0, i * 2 + .98, z - 1.75)]
        sec = [(z - 2.9, i * 2 + 2.12), (z - .15, i * 2 + 2.14), (z + .42, i * 2 + 2.05), (z + .5, i * 2 + 1.6), (z + .28, i * 2 + .9), (z + .22, i * 2 + .1)]
        if i < 2: V = [(x, y, zz) for x in np.linspace(-17, 17, 7) for zz, y in sec]; m = len(sec); T = [t for a in range(6) for b in range(m - 1) for t in ((a * m + b, a * m + b + 1, (a + 1) * m + b + 1), (a * m + b, (a + 1) * m + b + 1, (a + 1) * m + b))]; r = Prim(V, T, red.also(runner)); r.solid = False; r.crease = 70; r.set(whole=True, den=1.2); a_, b_, c_ = (r.v[r.f[:, k]] for k in range(3)); r.f = r.f if (np.cross(b_ - a_, c_ - a_)[:, 1] + np.cross(b_ - a_, c_ - a_)[:, 2]).sum() > 0 else r.f[:, ::-1]; rd = rod((-18, i * 2 + .3, z + .42), (18, i * 2 + .3, z + .42), .24, BR, 6); proto.append((r, rd)); q += [r, rd]
        else: q += [twin(p, 0, (i - i % 2) * 2, -(i - i % 2) * 2.5) for p in proto[i % 2]]
        L += q
    L.append(rbox((80, 32, 39), .3, ST, 1, (4, 1, 1)).at(0, 16, -105.5).set(den=.8)); L.append(rbox((82, 1.8, 40.6), .6, SL.also(worn), 2, (4, 1, 1)).at(0, 31.45, -105.7)); L.append(rbox((34, .4, 39.4), .15, red.also(runner), grain=2).at(0, 32.45, -105.3))
    for s in (-1, 1):
        def cheek():
            o = [(-41.4, 0), (-41.4, 4.6), (-44.5, 5.4), (-87, 38.2), (-87, 0)]; q = plate([(-z, y) for z, y in o], 5.4, .5, SL, 2); q.v = np.column_stack([q.v[:, 2], q.v[:, 1], -q.v[:, 0]]); q.l = q.v[:, [2, 1, 0]].copy(); a, b, c = (q.v[q.f[:, i]] for i in range(3)); q.f = q.f if np.einsum("ij,ij->", a - q.v.mean(0), np.cross(b - a, c - a)) > 0 else q.f[:, ::-1]; return q
        L.append(cheek().at(s * 30.7, 0, 0)); L.append(sweep([(s * 30.7, 5.6, -43.6), (s * 30.7, 38.6, -87.4)], 1, MAH, section=[(-2.2, 0), (2.2, 0), (2.4, .7), (1.6, 1.5), (0, 1.8), (-1.6, 1.5), (-2.4, .7)]))
        n = [rbox((7, 12.6, 7), .5, SL, 2).at(s * 33, 8.4, -42), rbox((8.2, 2.4, 8.2), .6, SD, 2).at(s * 33, 1.2, -42), rbox((8.6, 1.6, 8.6), .6, SD, 2).at(s * 33, 15.7, -42)]; L += n
        L.append(rbox((5, 9.6, .5), .24, SL, 2).at(s * 33, 8.6, -38.4))
        for i in range(14):
            x = 40 + i * 2; x0, x1 = sorted((s * (x - .2), s * (x + 2.3))); L.append(rbox((x1 - x0, 2.04, 28), .38, SL if i % 2 else ST, 1).at((x0 + x1) / 2, 33 + i * 2, -111)); L.append(rbox((x1 - x0 + .1, .3, 20), .12, red, grain=2).at((x0 + x1) / 2, 34.1 + i * 2, -111)); L[-1].seed = 9
        # the string under the side flight, its rail, balusters
        o = [(40, 25), (40, 34), (68, 62), (68.6, 62), (68.6, 53)]; q = plate([(s * x, y) for x, y in o], 2.2, .3, SL, 1).at(0, 0, -96.9); L.append(q); L.append(sweep([(s * 39.6, 42.6, -96.6), (s * 68.6, 71.4, -96.6)], 1, MAH, section=[(-1.2, 0), (1.2, 0), (1.35, .6), (.8, 1.3), (-.8, 1.3), (-1.35, .6)])); 
        q = sweep([(s * 40, 27, -111), (s * 68, 55, -111)], 1, ST, up=(0, 1, 0), section=[(-13.6, -2), (13.6, -2), (13.6, 2), (-13.6, 2)]); L.append(q)
    bl = lathe([(0, 0), (.9, 0), (.9, .7), (.5, 1.1), (.55, 1.6), (1.05, 3.0), (.85, 4.6), (.45, 6.2), (.4, 7.4), (.75, 7.8), (.75, 8.6), (0, 8.6)], SL, 9); k = None
    for s in (-1, 1):
        for i in range(1, 6):
            q = bl if k is None else twin(bl); k = k if k is not None else bl.v.copy(); q.v = k + (s * (40 + i * 28 / 6), 34 + i * 28 / 6 - .4, -96.6); L.append(q)
        for x, y in ((40, 33), (68, 61)): L.append(rbox((2.8, 10.4, 2.8), .4, SL, 1, grain=1).at(s * x, y + 4.8, -96.6)); L.append(ball(1.7, BR, 12, 8).at(s * x, y + 11.6, -96.6))
    d = [rbox((4.8, 7, .6), .2, MAH, grain=1).at(34, 3.5, -85.8), rbox((6.2, .9, 1.1), .25, SL).at(34, 7.4, -85.6), ball(.35, BR, 8, 5).at(35.5, 3.4, -85.3), rbox((3.2, 2, .3), .1, MAH).at(34, 5, -85.5), rbox((3.2, 2.6, .3), .1, MAH).at(34, 1.9, -85.5)]; return L + d

def column():
    r, h = 3.6, 55.0; mb = stone((196, 194, 187), 3, .22, .03, (126, 124, 120), .06); gr = stone((66, 96, 84), 3, .18, .02, (128, 150, 138), .08); L = [floor()]
    L.append(rbox((r * 3, 2.4, r * 3), .5, SD, 1).at(0, 1.2, 0)); L.append(lathe([(0, 2.4), (r * 1.34, 2.4), (r * 1.42, 2.9), (r * 1.36, 3.5), (r * 1.16, 3.8), (r * 1.14, 4.1), (r * 1.24, 4.5), (r * 1.2, 4.9), (r * 1.04, 5.1), (0, 5.1)], SL, 20))
    n = 32; V, T = [], []; ys = [5.0, 6.2, 20, 34, 47.6, 48.4]
    for y in ys:
        e = 1.02 - .10 * max(0, (y - 14) / 34) ** 1.6; d = 0 if y in (5.0, 48.4) else .075
        for i in range(n): a = i * 2 * math.pi / n; q = r * e * (1 - d * abs(math.sin(a * 8))); V.append((math.cos(a) * q, y, math.sin(a) * q))
    for i in range(len(ys) - 1):
        for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; T += [(a, a + n, b + n), (a, b + n, b)]
    s = Prim(V, T, mb); s.crease = 40; s.solid = False; s.l = s.v[:, [1, 0, 2]].copy(); L.append(s); L.append(lathe([(r * 1.0, 6.6), (r * 1.08, 6.8), (r * 1.1, 8.2), (r * 1.08, 9.6), (r * 1.0, 9.8)], gr, 20)); L += [lathe([(r * 1.0, y), (r * 1.13, y + .2), (r * 1.0, y + .5)], GOLD, 20) for y in (6.3, 9.7)]
    L.append(lathe([(r * .9, 48.0), (r * 1.08, 48.2), (r * 1.14, 48.7), (r * 1.06, 49.2), (r * .92, 49.3)], GOLD, 20)); L.append(lathe([(r * .92, 49.2), (r * .98, 50), (r * 1.15, 51.2), (r * 1.42, 52.4), (r * 1.46, 53), (0, 53)], SL, 20)); L.append(rbox((r * 3.1, 2.1, r * 3.1), .5, SD, 1).at(0, 54, 0))
    # acanthus, simply: eight leaves that curl
    def lf(u, v): w = 1.25 * np.sin(np.clip(u * .85 + .12, 0, 1) * math.pi) ** .6; x = (v - .5) * 2 * w; rr = r * .96 + 2.0 * u ** 2.4 + .25 * np.cos((v - .5) * math.pi); return np.stack([x, 49.2 + 3.2 * u - .9 * np.clip(u - .85, 0, 1) * 6 * u, rr], 1)
    q = sheet(lf, 4, 2, SL, .3, (3, 2.5)); q.set(whole=True); v0 = q.v.copy()
    for i in range(8): w = q if i == 0 else twin(q); w.v = v0 @ rot(0, i * 45 + 22.5).T; L.append(w)
    return L

def rail():
    """one post at x = 0 (half of it before 0), five balusters 5 apart, the rail to x = 30"""
    L = [floor(0)]; h = sweep([(0, 8.7, 0), (30, 8.7, 0)], 1, MAH, section=[(-1.2, 0), (1.2, 0), (1.4, .7), (.9, 1.4), (0, 1.6), (-.9, 1.4), (-1.4, .7)], caps=False); L.append(h); L.append(rbox((30, 1.6, 2.4), .4, SL, 1).at(15, .8, 0)); L.append(rbox((30, .7, 1.8), .25, SL).at(15, 8.4, 0))
    b = lathe([(.95, 1.4), (.95, 2.0), (.55, 2.4), (1.1, 3.9), (.5, 6.6), (.8, 7.6), (.8, 8.2)], SL, 8).at(5, 0, 0); L.append(b); L += [twin(b, i * 5) for i in range(1, 5)]
    L.append(rbox((2.9, 10.4, 2.9), .4, SL, 1, grain=1).at(0, 5.2, 0)); L.append(rbox((3.7, 1, 3.7), .4, ST, 1).at(0, 10.8, 0)); return L

def pyramid():
    sand, sd, lap = stone((222, 186, 138), 4, .92, .16, tint=.22), stone((176, 144, 106), 4, .92, .14, tint=.22), enamel((52, 84, 126), 2.4, .5, .6, (170, 142, 104)); L = [floor()]; r = np.random.default_rng(8)
    def strata(c, C, R, M, H): y = c.p[:, 1] % 8 / 8; k = fbm(c.p * (.12, .9, .12), 3, 6); C = C * (.92 + .16 * k)[:, None]; dust = (c.n[:, 1] > .7) * .4; return mix(C, (214, 186, 142), dust), R, M, H + .1 * k
    S_ = sand.also(strata); proto = {}
    def block(w, dep, x, y, face, at, off=0, tilt=0, drop=0):
        """w wide, 8 high, dep deep; stands on face (0..3) at distance `at`"""
        k = int(np.clip(round(w / 2), 2, 7)); ky = (k, int(r.integers(2)))
        if ky not in proto:
            q = rbox((k * 2.0, 7.9, 6.0), .55, S_, 1, (1, 1, 1)); v = q.v; v += .22 * np.stack([noise(v * .7, 3 + ky[1]), noise(v * .7, 4 + ky[1]), noise(v * .7, 5 + ky[1])], 1)
            c = np.array((k * 1.0 * (1 if ky[1] else -1), 3.95, 3.0)); d = np.linalg.norm(v - c, axis=1); v += np.where(d[:, None] < 2.2, -.5, 0) * np.sign(c); q.l = q.v.copy(); q.drop(lambda c: (c[:, 2] < -2.4) | (c[:, 1] < -3.6)); q.ao = .3; q.seed = 3 + k * 5 + ky[1]; proto[ky] = (q, q.v.copy()); p = q
        else: p = twin(proto[ky][0])
        v = proto[ky][1].copy() * (w / (k * 2.0) * .985, 1, 1); p.v = (v @ rot(r.uniform(-.8, .8), r.uniform(-1.2, 1.2), tilt).T + (x, y + 3.98 - drop, at - 3.0 + off)) @ rot(0, face * 90).T; p.set(whole=True); L.append(p)
    for i in range(9):
        h = 42 - i * 4.4; y = i * 8.0
        core = [span(-h + 1.5, y, -h + 1.5, h - 1.5, y + 7.7, -14, 0, sd), span(-h + 1.5, y, 14, h - 1.5, y + 7.7, h - 1.5, 0, sd)] if y < 32 else [span(-h + 1.5, y, -h + 1.5, h - 1.5, y + 7.7, h - 1.5, 0, sd)]; L += [q.set(den=.35) for q in core]
        for f in range(4):
            gap = 14.0 if f % 2 and y < 32 else 0; e = h - 5.0 * (f % 2); runs = [(-e, e)] if not gap else [(-e, -gap), (gap, e)]
            for a, b in runs:
                x = a; 
                while x < b - .5:
                    w = r.uniform(9, 14.5); w = b - x if b - x - w < 4 else w; w = min(w, 14.5); block(w, 6, x + w / 2, y, f, h, r.uniform(-.7, .35), r.uniform(-.7, .7) * (r.random() < .3), r.uniform(0, .5) * (r.random() < .25)); x += w
        # a floor to each step, sand blown on it
    L.append(rbox((13, 6.0, 13), .8, S_, 1).at(0, 74.0, 0)) if False else None
    for s in (-1, 1):
        R = rot(0, s * 90); at = np.array((s * 42, 0, 0)); d = []
        for x in (-16, 16): d += [rbox((4.4, 31, 4), .5, lap, 1, (1, 2, 1), grain=1).at(x, 16.4, 0), rbox((5.4, 2, 5), .5, sd, 1).at(x, 1, 0), lathe([(1.9, 0), (2.5, .5), (3.2, 2.4), (3.4, 3.2), (0, 3.2)], GOLD, 4, 45, 405).at(x, 32, 0).set(crease=30)]
        d.append(rbox((41, 6.4, 5), .7, S_, 1, (3, 1, 1)).at(0, 38.2, .3)); d.append(sweep([(-20.6, 35.4, 2.6), (20.6, 35.4, 2.6)], .55, GOLD, 6))
        d.append(ball((2.6, 2.6, 1.0), GOLD, 18, 9).at(0, 38.4, 3.0)); 
        for k in (-1, 1):
            for i in range(7): d.append(rbox((1.8, 4.3 - i * .36, .6), .28, lap if i % 2 == 0 else GOLD, 1, grain=1).at(k * (3.6 + i * 1.8), 38.6 - i * .14, 3.0, rz=-k * (10 + i * 4)))
        L += [q.at(*at, R=R) for q in d]
    for p in L: p.set(den=p.den * .8)
    return L

def fur(rgb, s=1.0):
    def f(c):
        a = np.asarray(rgb, F); l = c.l / s; g = fbm(l * (.12, 2.2, 2.2), 3, 3); st = noise(l * (.25, 7, 7), 5); t = np.clip(c.l[:, 0], 0, 1); C = mix(a * .55, a * 1.25, np.clip(.5 + .7 * g + .25 * st, 0, 1)); C = mix(C, a * 1.7 + 10, step(st, .35, .8) * .3); return C * (.45 + .55 * c.ao)[:, None], .92, 0, (.10 * g + .05 * st) * s
    return Paint(f)
def mammoth():
    F1, F2, F3, F4 = fur((138, 98, 70)), fur((118, 82, 59)), fur((166, 122, 86)), fur((102, 72, 53)); gm = stone((62, 92, 80), 3, .2, .02, (120, 144, 132), .06); L = [floor(0)]; L.append(rbox((30, 1.6, 56), .5, gm, 2).at(0, .8, 4)); L.append(rbox((30.8, .55, 56.8), .2, BR).at(0, 1.3, 4)); L.append(rbox((28, .5, 54), .2, stone((132, 122, 102), 1.5, .95, .2, tint=.3)).at(0, 1.75, 4))
    # the body: one skin over hump, back and rump
    prof = [(-21.6, 24, .4, .4), (-20.4, 24.6, 4.6, 6.2), (-16, 25.6, 8.2, 9.8), (-9, 26.8, 9.6, 11.2), (-2, 28.2, 10.0, 12), (5, 30.6, 9.6, 13), (11, 32.6, 8.2, 12), (16, 33.6, 6.2, 9.6), (20, 34.6, 5, 7.4)]; C = curve(prof, 3); n = 22; V = [(q[2] * math.cos(a), q[1] + q[3] * math.sin(a), q[0]) for q in C for a in np.arange(n) * 2 * math.pi / n]; T = [t for i in range(len(C) - 1) for j in range(n) for t in ((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n), (i * n + j, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))]; b = Prim(V, T, F2); b.l = b.v[:, [1, 0, 2]].copy(); b.crease = 80; b.f = outward(b.v, b.f); L.append(b.set(den=.6))
    for s in (-1, 1):
        for z in (-13, 9): q = lathe([(0, 1.9), (3.6, 1.9), (3.9, 2.8), (3.3, 5), (3.0, 10), (3.9, 16), (5.2, 21), (0, 22)], F2, 14).at(s * 6.4, 0, z); q.l = q.v[:, [1, 0, 2]].copy(); L.append(q.set(den=.7)); nl = ball((.85, .9, .5), stone((150, 136, 114), 1), 7, 5).at(s * 6.4 - 1.9, 2.8, z + 3.4); L += [nl.set(whole=True)] + [twin(nl, a, 0, c) for a, c in ((1.9, .5), (3.8, 0))]
    H_ = rot(math.degrees(.1)); hd = np.array((0, 36, 20)); head = []
    hp = [(-8, .2, .3, .3), (-6.5, .4, 5.4, 6.2), (-3, 1.4, 6.9, 9), (1.4, 1.2, 6.8, 9.4), (4.6, -.6, 5.2, 8), (7.2, -3.4, 3.8, 5.4), (8.6, -6, 2.8, 3.4)]; C = curve(hp, 3); V = [(q[2] * math.cos(a) * (1 - .12 * (math.sin(a) > .3)), q[1] + q[3] * math.sin(a) + 2.4 * max(0, math.sin(a)) ** 3, q[0]) for q in C for a in np.arange(20) * math.pi / 10]; T = [t for i in range(len(C) - 1) for j in range(20) for t in ((i * 20 + j, i * 20 + (j + 1) % 20, (i + 1) * 20 + (j + 1) % 20), (i * 20 + j, (i + 1) * 20 + (j + 1) % 20, (i + 1) * 20 + j))]; h = Prim(V, T, F2); h.l = h.v[:, [1, 0, 2]].copy(); h.crease = 80; h.f = outward(h.v, h.f); head.append(h.set(den=.8))
    tk = [(.8 * math.sin(t * 4) , -5 - 23 * t, 7.6 + 3.6 * math.sin(t * 3) + 5 * t ** 5) for t in np.linspace(0, 1, 9)]
    def wrinkle(c, C, R, M, H): w = np.sin(c.l[:, 0] * 5 + .6 * noise(c.l * 1.2, 3)); return C * (.88 + .14 * w)[:, None], R, M, H + .08 * w
    head.append(sweep(tk, [3.3, 3.0, 2.6, 2.3, 2.0, 1.75, 1.55, 1.4, 1.35], F2.also(wrinkle), 11, up=(0, 0, 1), smooth=3))
    iv = Paint(lambda c: (mix((216, 200, 164), (158, 128, 88), np.clip(.35 + .7 * fbm(c.l * (.08, 1.4, 1.4), 3, 4) - c.l[:, 0] * .012, 0, 1)) * (.6 + .4 * c.ao)[:, None], .34, 0, .04 * fbm(c.l * (.15, 2, 2), 3, 5)))
    for s in (-1, 1):
        tu = [(s * (3.4 + 7.2 * math.sin(math.pi * t * .94) - 2 * t ** 3), -8 - 10 * math.sin(math.pi * t * .8) + 9 * t ** 2.4, 6.4 + 24 * math.sin(math.pi * .56 * t)) for t in np.linspace(0, 1, 12)]; head.append(sweep([(s * 3.0, -5.6, 5)] + tu, [1.7] + [1.62 * (1 - t * .74) for t in np.linspace(0, 1, 12)], iv, 12, up=(0, 0, 1), smooth=2))
        ear = sheet(lambda u, v, s=s: np.stack([s * (6.2 + 1.8 * np.sin(u * 3) * (.5 + .5 * v)), 4 - 7.4 * u, -5.2 + s * 0 + (6 * (v - .5)) * np.sin(np.clip(u * .8 + .2, 0, 1) * math.pi) ** .5], 1), 5, 5, F4, .5, (7, 6)).set(whole=True); head.append(ear)
        head.append(ball((.75, .75, .6), enamel((30, 22, 18), 1, .08), 10, 7).at(s * 5.5, .8, 4.9).set(whole=True)); head.append(sweep([(s * 6.4, 2.0, 3.4), (s * 6.2, 2.6, 4.8), (s * 5.0, 2.2, 6)], [.5, .7, .4], F4, 6, smooth=2))
    # locks: tapered, bent, sharing six pictures
    pro = []
    def shape(k):
        r = np.random.default_rng(60 + k)
        def fn(u, v): w = (1 - u ** 1.7) * (.72 + .28 * np.sin(u * 2.4)) + .03; x = (v - .5) * 2; return np.stack([x * w + .18 * np.sin(u * 4 + k) * u, -u * 4.0, .5 * (1 - x ** 2) * w + .55 * np.sin(u * 2.6) * (1 - .4 * u) + .1 * np.sin(x * 7 + k) * (1 - u)], 1)
        q = sheet(fn, 5, 3, (F1, F2, F3, F4, F1, F3)[k], 0, (6, 3)); q.l = q.l * (1.6, 1.2, 1); q.seed = 4 + k * 9; q.crease = 80; a, b_, c = (q.v[q.f[:, i]] for i in range(3)); q.f = q.f if np.cross(b_ - a, c - a)[:, 2].sum() > 0 else q.f[:, ::-1]; return q.set(whole=True, den=1.3)
    r = np.random.default_rng(2)
    def lock(p, d, n, ln, w, out=None):
        k = int(r.integers(6)); p, d, n = (np.asarray(a, F) for a in (p, d, n)); d = d / np.linalg.norm(d); n = n - d * (n @ d); n /= np.linalg.norm(n); x = np.cross(-d, n); R = np.stack([x, -d, n], 1); L_ = L if out is None else out
        while len(pro) <= k: pro.append(None)
        if pro[k] is None: q = shape(k); pro[k] = (q, q.v.copy()); 
        else: q = twin(pro[k][0])
        q.v = (pro[k][1] * (w, ln / 4.0, w)) @ R.T + p; L_.append(q); return q
    for s in (-1, 1):
        for row, deg in enumerate((12, 34, 58, 82, 104, 124)):
            for i in range(11):
                t = (i + (row % 2) * .5) / 10.6; z = -19 + t * 36; q = [np.interp(z, [p[0] for p in prof], [p[k] for p in prof]) for k in (1, 2, 3)]; a = math.radians(deg + r.uniform(-5, 5)); nx, ny = math.sin(a), math.cos(a); p = (s * q[1] * nx * 1.01, q[0] + q[2] * ny * 1.01, z); nrm = (s * nx, ny * .8, .0); d = (s * math.cos(a) * .9, -math.sin(a) - .25, -.22) if row < 3 else (s * .10, -1, -.08); lock(p, d, nrm if row < 4 else (s, .1, 0), (8.5, 9.5, 11, 12, 13.5, 12.5)[row] * r.uniform(.85, 1.15), r.uniform(2.5, 3.3))
        for z in (-13, 9):
            for t in range(6): a = t * math.pi / 3 + .3; lock((s * 6.4 + math.cos(a) * 3.6, 15.5, z + math.sin(a) * 3.6), (math.cos(a) * .06, -1, math.sin(a) * .06), (math.cos(a), 0, math.sin(a)), r.uniform(9.5, 12), 2.4)
    for i in range(7): a = (i / 6 - .5) * 2.2; lock((math.sin(a) * 6, 30, -20.4 + abs(a) * 1.6), (math.sin(a) * .1, -1, -.12), (math.sin(a), 0, -1), 11, 2.8)
    for i in range(5): lock((math.sin(i * 1.26) * .5, 24, -21.6 + math.cos(i * 1.26) * .5), (math.sin(i * 1.26) * .12, -1, -.1), (math.sin(i * 1.26), 0, math.cos(i * 1.26)), 9, 1.4)
    for i in range(7): x = (i - 3) * 1.45; lock((x, 11.8 - abs(x) * .5, 2.4), (x * .05, -.86, .55), (0, .55, .86), 8 - abs(x) * .3, 1.7, head)
    for i in range(9): x = (i % 3 - 1) * 3.4; z = 2 - (i // 3) * 3.0; lock((x, 12.6 - abs(x) * .55 - (i // 3) * .9, z), (x * .12, -.35, -1), (x * .1, 1, -.2), 7.5, 2.4, head)
    for s in (-1, 1):
        for i in range(12): yy, z = 6.5 - (i % 4) * 3.6, (-4.6, -.6, 3.2)[i // 4]; lock((s * (6.5 - .14 * abs(yy) - .22 * max(z, 0)), yy, z), (s * .05, -1, -.12), (s, .1, .2 * z / 4), r.uniform(6.5, 8.5), 1.9, head)
    for i in range(6): a = (i / 5 - .5) * 2.4; lock((math.sin(a) * 3, -7.6, 4.5 + math.cos(a) * 2.2), (0, -1, .05), (math.sin(a), 0, math.cos(a)), 7, 1.5, head)
    L += [q.at(*hd, R=H_) for q in head]; return L

BL, IN = painted((62, 84, 84), 3, .42, .5, (150, 122, 88)), painted((44, 62, 62), 3, .5, .3)
WH, WI = painted((206, 198, 178), 3, .44, .5, (156, 130, 98)), painted((106, 126, 118), 3, .55, .3)
MARB = stone((214, 210, 202), 4, .2, .03, (138, 130, 122), .05)
def knob(): return lathe([(0, 0), (.7, 0), (.42, .4), (.4, 1), (.85, 1.5), (.9, 2.0), (.58, 2.4), (0, 2.5)], BR, 11, soft=1)
def pull(w): return sweep([(-w / 2, 0, 0), (-w / 2, 0, 1.1), (-w / 2 + .8, 0, 1.9), (w / 2 - .8, 0, 1.9), (w / 2, 0, 1.1), (w / 2, 0, 0)], .46, BR, 8, caps="flat")
def vanity():
    x0, x1 = -72.0, 84.0; L = [floor(), wall(-140, 0, -4, 160, 90, .4)]; L.append(rbox((156, 44, 37), .4, IN, 1, (4, 1, 1)).at(6, 31, 19.5).set(den=.6)); ft = lathe([(0, 0), (1.7, 0), (1.9, .5), (1.3, 1.4), (1.5, 2.2), (2.9, 4.2), (3.2, 5.8), (2.6, 7.4), (2.9, 8), (2.9, 9), (0, 9)], BL, 16).at(x0 + 4, 0, 34); L.append(ft); L += [twin(ft, x - x0 - 4) for x in (-18, 30, 80)]
    L.append(rbox((158, 4, 38.8), .7, BL, 2, (4, 1, 1)).at(6, 11, 20.3)); L.append(mould(arcs((38.4, 49.4), (39.2, 49.6), ("i", 40.4, 51.6), (41, 52.2), (41, 53)), x0, x1, BL, 2)); 
    for x in (-31, 43): L.append(rbox((2.2, 36, 1.4), .4, BL, 1, (1, 2, 1), grain=1).at(x, 31.4, 38.4))
    fr = [front(x0 + 2, y, -32.4, y + h, 38, 2.4, BL, 1.5, .8, 1.2) for y, h in ((14, 10.8), (25.6, 10.8), (38, 11))]; pl = pull(9).at(-51, 19.4, 39); L += fr + [pl, twin(pl, 0, 11.6), twin(pl, 0, 24.2), twin(fr[0], 114), twin(fr[1], 114), twin(pl, 114), twin(pl, 114, 11.6)]; L.append(rbox((37, 11, .6), .1, enamel((22, 26, 28), 3, .9)).at(63, 43.6, 37.9))
    dr = None
    for a, b in ((-30, -11.6), (-10.4, 7.4), (8.2, 23.4), (24.6, 41.8)):
        q = front(a, 14, b, 49, 38, 2.8, BL, 1.5, .8, 1.6); L.append(q)
    kn = knob().at(-13.6, 33, 39.4, rx=90); L += [kn, twin(kn, 5.4), twin(kn, 34.8), twin(kn, 40.4)]
    d = [span(-18, 0, 0, 18, 1.2, 17.4, .1, wood((156, 114, 74), 2.4, .5, .8)), span(-18.4, 0, 0, -17.2, 8, 17.2, .3, wood((156, 114, 74), 2.4, .5, .8)), span(17.2, 0, 0, 18.4, 8, 17.2, .3, wood((156, 114, 74), 2.4, .5, .8)), front(-19, -.4, 19, 10.8, 17.1, 2.4, BL, 1.5, .8, 1.2), pull(9).at(0, 5.4, 18.2), rbox((37.6, 10.8, .4), .1, IN).at(0, 5.3, 17)]; L += [q.at(63, 38, 38) for q in d]
    t = rbox((162, 3.4, 43.4), 1.1, MARB, 3, (6, 1, 2)).at(6, 54.7, 21.7); L.append(t); L.append(rbox((160, 10, 1.8), .6, MARB, 2, (5, 1, 1)).at(6, 61, 1.3)); return L

def mirrorcab():
    x0, x1, y0, y1 = -66.0, 74.0, 82.0, 132.0; W, m = x1 - x0, (x0 + x1) / 2; L = [wall(-190, 0, -4, 190, 190, 0)]
    L += [rbox((W, 3.6, 35), .7, WH, 2, (4, 1, 1)).at(m, y0 + .8, 17.5), rbox((W, 3, 35), .4, WH, 1, (4, 1, 1)).at(m, y1 - 1.5, 17.5), rbox((W, 48, 1), .05, WI).at(m, 107, .5).set(den=.6)]; L.append(mould(arcs((35, 131.4), (35.4, 131.6), ("i", 37, 133.2), ("o", 38.4, 134.2), (38.4, 135)), x0 - .4, x1 + .4, WH, 0)); L.append(rbox((W + 5.6, 1.0, 38), .3, WH).at(m, 134.6, 19)); L.append(mould(arcs((33, 80.4), ("o", 35.4, 81.2), (35.4, 82.2)), x0 - .4, x1 + .4, WH, 0))
    for x in (x0 + 1.5, x1 - 1.5): L.append(rbox((2.2, 50, 3.2), .5, WH, 1, (1, 2, 1), grain=1).at(x, 107, 32.9)); L.append(rbox((2, 48, 2.6), .3, WH, grain=1).at(x, 107, 1.4))
    for y in (y0 + 3.2, y1 - 3.8): L.append(rbox((W, .9, 1.6), .3, BR).at(m, y, 32.2))
    L.append(rbox((W - 2, 1.7, .9), .4, BR).at(m, 110.1, 32))
    for a, b in ((x0, -19), (27, x1)):                             # frames; the glass between is a part
        o = [(a + 1.3, y0 + 3.9), (b - 1.3, y0 + 3.9), (b - 1.3, y1 - 4.3), (a + 1.3, y1 - 4.3)]; f = sweep([(x, y, 34.2) for x, y in np.array([p for i in range(4) for p in (np.array(o[i]) * .999 + np.array(o[(i + 1) % 4]) * .001, np.array(o[i]) * .5 + np.array(o[(i + 1) % 4]) * .5, np.array(o[i]) * .001 + np.array(o[(i + 1) % 4]) * .999)])], 1, WH, up=(0, 0, 1), closed=True, section=[(-1.3, -.7), (1.3, -.7), (1.3, .7), (.9, 1.2), (-.5, 1.2), (-1.3, .5)]); L.append(f)
        for x in (a + 1.3, b - 1.3):
            for y in (y0 + 3.9, y1 - 4.3): L.append(ball((.75, .75, .5), BR, 9, 6).at(x, y, 35.4))
    kn = lathe([(0, 0), (.7, 0), (.5, .5), (.42, 1.6), (.7, 2.2), (.9, 2.8), (.6, 3.4), (0, 3.6)], BR, 10).at(-64, y1 + 3, 36); L.append(kn); L += [twin(kn, x + 64) for x in (-40, -12, 14, 34, 54, 72)]; L.append(sweep([(x0, y1 + 6, 36), (-39.5, y1 + 6, 36)], .5, BR, 7)); L.append(sweep([(-12.4, y1 + 6, 36), (x1, y1 + 6, 36)], .5, BR, 7))
    for s in (-1, 1): at = x0 - 33 if s < 0 else x1; L.append(rbox((33, 45, 1.6), .3, WH).at(at + 16.5, 106.5, 1.4)); L.append(front(at + .2, y0 + 2.2, at + 32.8, y1 - 3.2, 2.1, 3.4, WI, .9, .5, 1.4)); L += [rod((x0 - .4 if s < 0 else x1 + .4, y, 2.6), (x0 - .4 if s < 0 else x1 + .4, y + 4, 2.6), .9, BR, 9) for y in (y0 + 9, y1 - 10)]
    return L
def dense(fn, k):
    def f():
        L = fn()
        for p in L: p.set(den=p.den * k)
        return L
    return f
THINGS = dict(stair=stair, column=dense(column, 1.5), rail=dense(rail, 1.8), pyramid=pyramid, mammoth=mammoth, vanity=vanity, mirrorcab=mirrorcab)
