"""The living room: television and its cabinet, coffee table, hearth, fire basket, piano, the console with the railway.
Frames: server/House/Living.luau (the groups of the same names)."""
from geo import *
from paint import *
SIZE, REACH, OUT = 1024, 8, 70
W1, W1d, BR = wood((122, 80, 54), 3, .36, .7), wood((92, 58, 40), 3, .42, .6), metal((206, 160, 78), .3, 2, .7)
MAH, OAK = wood((132, 72, 46), 3, .26, .6), wood((164, 112, 66), 3, .4, .8)
IRON, MARB = metal((72, 68, 66), .5, 2, .6, (44, 34, 30)), stone((212, 206, 194), 3, .24, .04, (122, 112, 104), .05)
BLK = enamel((38, 36, 38), 2, .34)

def tv():
    case, dk = wood((116, 72, 44), 3, .3, .8), wood((74, 46, 32), 3, .36, .5); L = [wall(-60, 20, -125, 60, 20.1, -124)]
    o = round_poly([(-42.15, 22.85), (42.15, 22.85), (42.15, 71.15), (-42.15, 71.15)], 7.4, 6); b = plate(o, 6.8, 1.1, case, 3); b.v[:, 2] -= 92.05; b.l = np.column_stack([np.where(np.abs(b.v[:, 0]) > 36, b.v[:, 1], b.v[:, 0]), np.where(np.abs(b.v[:, 0]) > 36, b.v[:, 0], b.v[:, 1]), b.v[:, 2]]); L.append(b)
    o2 = round_poly([(-34, 28), (34, 28), (34, 66), (-34, 66)], 6, 3); bk = plate(o2, 9, 2, BLK, 2); bk.v[:, 2] -= 98; L.append(bk.set(den=.4))           # the works, behind
    f = round_poly([(-41.3, 23.7), (41.3, 23.7), (41.3, 70.3), (-41.3, 70.3)], 6.6, 6); r = sweep([(x, y, -88.7) for x, y in f], .55, dk, 6, up=(0, 0, 1), closed=True); r.e[:] = .5; L.append(r)
    # the mask round the screen: a deep dark step with fat corners
    def ringy(x0, y0, x1, y1, prof, paint):                          # (inset, z, corner radius)
        V, T = [], []; n = None
        for d, z, rr in prof: P = round_poly([(x0 + d, y0 + d), (x1 - d, y0 + d), (x1 - d, y1 - d), (x0 + d, y1 - d)], rr, 5); n = len(P); V += [(x, y, z) for x, y in P]
        for i in range(len(prof) - 1):
            for j in range(n): a, b_ = i * n + j, i * n + (j + 1) % n; T += [(a, b_, b_ + n), (a, b_ + n, a + n)]
        p = Prim(V, T, paint); p.solid = False; p.crease = 45; p.e = np.repeat([.6 if 0 < i < len(prof) - 1 else 0 for i in range(len(prof))], n) * .5; return p
    L.append(ringy(-39.6, 26.6, 20.6, 70.2, [(0, -88.7, 5), (0, -88.1, 5), (.5, -87.5, 4.8), (1.6, -87.4, 4.4), (2.4, -87.7, 4), (4.3, -88.35, 3), (4.4, -88.5, 3)], BLK)); 
    L.append(ringy(21.4, 26.6, 40.2, 68.0, [(0, -88.7, 3), (0, -88.3, 3), (.4, -88.0, 2.8), (1.2, -88.0, 2.4), (1.5, -88.35, 2.2)], BR)); pn = rbox((16.4, 39, .4), .1, dk); L.append(pn.at(30.8, 47.3, -88.6))
    for y, rr in ((60, 4.2), (50.4, 3.2)):
        def marks(c, C, R, M, H, y=y, rr=rr): x, yy = c.p[:, 0] - 30.5, c.p[:, 1] - y; q = np.hypot(x, yy); a = np.degrees(np.arctan2(yy, x)); t = (np.abs(a % 27.7 - 13.8) * q * .0175 < .1) & (q > rr + .1) & (q < rr + .75); return mix(C, (52, 36, 24), t * 1.), R, M, H
        L.append(lathe([(0, 0), (rr + 1, 0), (rr + 1, .25), (rr + .85, .4), (0, .4)], BR.also(marks), 32).at(30.5, y, -88.4, rx=90)); k = lathe([(rr * .95, 0), (rr, .15), (rr * .97, .8), (rr * .8, 1.2), (rr * .74, 1.3), (0, 1.3)], enamel((52, 46, 44), 1, .3), 32).at(30.5, y, -88.1, rx=90); L.append(k); L.append(rbox((1.0, rr * 1.85, 1.5), .35, enamel((224, 212, 184), 1, .35), 2).at(30.5, y, -86.3, rz=40 if rr > 4 else -23))
    for i in range(7): L.append(sweep([(23.6, 29.9 + i * 2, -88.0), (37.4, 29.9 + i * 2, -88.0)], .46, case, 6)); L[-1].e[:] = .4
    def badge(c, C, R, M, H): x = c.l[:, 0]; t = (np.abs(c.l[:, 1]) < .2) & (np.abs(x) < 2.3) & (np.sin(x * 9) > -.3); return mix(C, (70, 44, 26), (t & (c.n[:, 2] > .5)) * .9), R, M, H
    L.append(rbox((6, .95, .35), .15, BR.also(badge)).at(30.5, 44.6, -88.0, rz=5))
    for s in (-1, 1): L.append(lathe([(0, 0), (1.0, 0), (1.1, .5), (.9, 1.0), (1.4, 3.6), (0, 3.6)], BR, 14).at(s * 28.5, 19.9, -92))
    L.append(lathe([(0, 0), (3.2, 0), (3.2, .5), (2.2, 1.0), (1.6, 1.7), (0, 1.9)], BLK, 20, soft=1).at(29, 71, -92)); foil = metal((190, 194, 198), .24, .6, .3); st = metal((186, 190, 194), .25, 1, .4)
    for a in ((33, 79, 40, 84), (30.4, 80, 33, 91)):
        L.append(sweep([(29, 72.4, -92), (a[0], a[1], -92.4), (a[2], a[3], -91.6)], [.3, .26, .2], st, 6)); q = ball((1.5, 1.95, 1.0), foil, 12, 9); q.v *= (1 + .3 * noise(q.v * 1.4, 5))[:, None]; q.crease = 20; L.append(q.at(a[2], a[3], -91.6, 17, 34, 28))
    # taped to the side, by a fan
    def art(c, C, R, M, H):
        x, y = c.l[:, 0], c.l[:, 1]; w = .16 * noise(c.l * 2.2, 3); hull = (np.abs(y + .7 + w - .12 * x) < .7 * (1 - (x / 2.4) ** 2).clip(0)) & (np.abs(x) < 2.4); wing = (np.abs(y + .5 - x * .1 + w) < .16) & (np.abs(x - .3) < 1.7); tail = (np.abs(x + 1.9) < .3) & (y > -.8) & (y < .5); sun = np.hypot(x - 1.8, y - 2.5) + w < .75; streak = np.sin((x + y) * 14) > -.5
        C = mix(C, (190, 58, 48), (hull | tail) & streak); C = mix(C, (52, 84, 150), wing * 1.); C = mix(C, (230, 176, 60), sun & streak); return C, R, M, H
    s = sheet(lambda u, v: np.stack([(u - .5) * 6, (v - .5) * 8.6, .1 + .35 * np.clip(v - .7, 0, 1) * u], 1), 4, 5, paper((230, 220, 196), 1).also(art), 0, (6, 8.6)); s.l = s.l - (3, 4.3, 0); s.v = s.v @ rot(0, -90, math.degrees(.05)).T + (-42.2, 47.7, -92); L.append(s.set(den=1.4)); L.append(rbox((2.4, 1.0, .08), .03, paper((226, 208, 160), 1)).at(-42.4, 51.8, -92.2, 0, -90, 9))
    for i, (cc) in enumerate(((40, 38, 40), (140, 44, 38), (40, 38, 40), (52, 74, 120))): L.append(sweep([(-12 + i * 5, 34, -100), (-13 + i * 6, 24, -108 - i), (-15 + i * 8, 10, -112 + i), (-16 + i * 9, 1.2, -114)], .42, enamel(cc, 1, .6), 5, smooth=3))
    L.append(rbox((36, 3, 2.6), .6, enamel((214, 206, 186), 1, .5)).at(-2, 2.5, -118.3)); return L

def tvstand():
    L = [floor(), wall(-60, 0, -122, 60, 60, -119)]; b = rbox((92, 14.6, 22), .9, W1, 2, (4, 1, 1)); L.append(b.at(0, 11.3, -89)); t = rbox((94, 1.5, 24), .6, W1, 2, (4, 1, 1)); L.append(t.at(0, 19.25, -89))
    lg = lathe([(0, 0), (.75, 0), (.85, .3), (1.5, 4.2), (0, 4.2)], BR, 14).at(-42, 0, -97); L.append(lg); L += [twin(lg, x, 0, z) for x, z in ((84, 0), (0, 16), (84, 16))]
    hole = enamel((44, 32, 28), 2, .7)
    slats = []
    for i in range(4):
        a = -45 + i * 22.6
        if i in (1, 2):
            L.append(rbox((22, 12.2, .3), .05, hole).at(a + 11, 11.5, -77.9)); fr = sweep([(x, y, -77.7) for x, y in round_poly([(a + .2, 5.5), (a + 21.8, 5.5), (a + 21.8, 17.5), (a + .2, 17.5)], .7, 2)], .4, W1, 6, up=(0, 0, 1), closed=True); fr.e[:] = .5; L.append(fr); L.append(rbox((21.6, .8, 6), .2, W1).at(a + 11, 11.6, -79.4)); L.append(rbox((15, 3, 6), .5, enamel((70, 70, 72), 2, .4), 2).at(a + 11, 13.6, -79.2)); L.append(rbox((9, 1.0, .3), .1, enamel((36, 40, 44), 1, .15)).at(a + 12.5, 13.8, -76.2)); L.append(ball((.4, .4, .25), enamel((226, 96, 48), 1, .3), 8, 5).at(a + 5.6, 13.8, -76.15))
            for j in range(6): c = [(176, 52, 44), (56, 92, 156), (222, 172, 62), (74, 136, 80)][(i + j) % 4]; q = rbox((2.45, 5.1, 2.4), .4, enamel(c, 1, .4), 1).at(a + 3.3 + j * 3, 8.2, -78.5, rz=(4 if j == 3 else 0)); L.append(q)
        else:
            for j in range(10):
                x = a + 1.3 + j * 2.1
                if len(slats) < 4: q = sweep([(x, 5.5, -77.8), (x, 17.5, -77.8)], .72, W1, 6, caps="flat"); q.e[:] = .3; q.seed = 3 + j; slats.append((q, x)); L.append(q)
                else: L.append(twin(slats[j % 4][0], x - slats[j % 4][1]))
    return L

def coffee():
    L = [floor()]; top = rbox((62, 2.4, 24), 1.0, OAK, 2, (6, 1, 3)).at(0, 15.8, 0); L.append(top)
    def ring_(c, C, R, M, H): d = np.hypot(c.p[:, 0] - 14, c.p[:, 2] + 4); e = np.hypot(c.p[:, 0] - 17.6, c.p[:, 2] - 1.4); k = step(np.abs(d - 2.7), .2, .06) * .4 + step(np.abs(e - 2.7), .18, .05) * .25; return mix(C, (228, 200, 160), k * (c.n[:, 1] > .8)), R + .1 * k, M, H
    top.paint = OAK.also(ring_)
    for z in (-10.6, 10.6): L.append(rbox((53, 2.3, 1.0), .3, W1d).at(0, 13.5, z))
    for x in (-27.6, 27.6): L.append(rbox((1.0, 2.3, 18), .3, W1d).at(x, 13.5, 0))
    q = lathe([(0, 0), (1.0, 0), (1.35, .4), (1.4, 1.1), (1.0, 1.6), (1.2, 2.2), (1.9, 3.0), (1.95, 3.4), (1.95, 4.7), (1.7, 5.1), (1.15, 5.6), (1.05, 6.4), (1.4, 8.4), (1.75, 10), (1.6, 10.8), (1.2, 11.2), (1.75, 11.7), (1.85, 12.2), (1.85, 14.6), (0, 14.6)], OAK, 16).at(-27, 0, -8.6); L.append(q); L += [twin(q, x, 0, z) for x, z in ((54, 0), (0, 17.2), (54, 17.2))]
    for i in range(5): p = rbox((56, 1.1, 3.6), .35, wood((148, 100, 60), 3, .5, .7)).at(0, 4.0, -7.6 + i * 3.8); L.append(p)
    ck = stone((206, 150, 84), 1, .85, .14, tint=.2); 
    def chips(c, C, R, M, H): k = cells(c.p * .8, 4); d = step(fbm(c.p * 1.1, 2, 6), .3, .36); return mix(C, (72, 42, 28), d), np.where(d > .5, .4, R), M, H + .05 * d
    for i in range(4): c = lathe([(0, 0), (1.7, 0), (2.0, .3), (1.9, .65), (1.2, .9), (0, .95)], ck.also(chips), 16, soft=1); c.v[:, [0, 2]] *= (1 + .05 * noise(c.v * 1.1, i))[:, None]; L.append(c.at(-4 + (i % 2) * 4.6, 17 + i // 3 * .9, -7 - (i % 3) * 1.4).set(den=1.3))
    return L

def hearth():
    F_ = 46; L = [floor(), wall(-60, 40, 41, 60, 120, F_), wall(24, 0, 41, 60, 41, F_), wall(-60, 0, 41, -24, 41, F_)]; m = MARB; S = []
    S.append(rbox((9, 41, 3.6), .5, m).at(28.5, 21.5, F_ + 1.6)); pan = front(24.9, 6.5, 32.1, 35.5, F_ + 3.3, 1.5, m, .8, .4); S.append(pan); S.append(rbox((11.2, 5.2, 5.2), .5, m, 2).at(28.5, 2.6, F_ + 2.3)); S.append(rbox((10.6, .9, 4.8), .4, m).at(28.5, 5.4, F_ + 2))
    # a corbel: a scroll with a rosette
    sc = [(F_, 36), (F_ + 3.6, 36.4), (F_ + 4.1, 37.6), (F_ + 3.7, 39), (F_ + 4.4, 40.2), (F_ + 6.0, 41), (F_ + 6.6, 42.6), (F_ + 6.4, 44), (F_, 44)]; q = plate(curve(sc, 2, closed=True) * (1, 1), 7.6, .5, m, 2); q.v = q.v[:, [2, 1, 0]]; q.f = q.f[:, ::-1]; S.append(q.at(28.5, 0, 0)); S.append(rbox((8.6, .8, 4.2), .3, m).at(28.5, 36.0, F_ + 2))
    def rose(c, C, R, M, H): x, y = c.l[:, 0], c.l[:, 2]; a, r = np.arctan2(y, x), np.hypot(x, y); g = np.abs(np.cos(a * 4)); return C * (1 - .3 * step(g, .25, 0) * step(r, .5, .8))[:, None], R, M, H + .25 * g * step(r, .4, 1) * step(r, 2.2, 1.6)
    S.append(lathe([(2.3, 0), (2.3, .5), (2.0, .8), (1.5, .7), (.9, .9), (.5, 1.2), (0, 1.3)], m.also(rose), 20).at(28.5, 41, F_ + 6.0, rx=90))
    for q in S: L += [q, twin(q, flip=0)]
    L.append(rbox((48.4, 4.6, 3.8), .5, m, 1, (2, 1, 1)).at(0, 42, F_ + 1.7)); L.append(front(-9, 40.3, 9, 43.7, F_ + 3.5, .55, m, 1.1, .4))
    for s in (-1, 1): L.append(front(min(s * 10.4, s * 23), 40.5, max(s * 10.4, s * 23), 43.5, F_ + 3.5, .5, m, .8, .3))
    L.append(mould(arcs((F_ + 3, 44), (F_ + 5.4, 44), ("i", F_ + 7.4, 45.3), (F_ + 7.7, 45.5), ("o", F_ + 9.6, 46.0), (F_ + 9.6, 46.6), (F_ + 9.3, 46.95), (F_ - 6, 47)), -23, 23, m, 40)); L[-1].e = np.clip((L[-1].v[:, 1] - 45.8) * 2, 0, .8)
    slate = stone((92, 90, 92), 3, .7, .06, tint=.2); L.append(rbox((67.6, 2, 20), .6, slate, 2, (3, 1, 1)).at(0, 1, F_ + 10)); L.append(rbox((70, 1.1, 21), .4, m).at(0, .45, F_ + 10.4))
    # an egg-and-dart strip round the opening, in brass
    L.append(sweep([(-24.4, 2, F_ + 1.2), (-24.4, 40, F_ + 1.2), (24.4, 40, F_ + 1.2), (24.4, 2, F_ + 1.2)], .55, BR, 8, up=(0, 0, 1), caps="flat"))
    # the fender: a rail on turned posts, a pierced gallery
    L.append(sweep([(-30.6, 5, F_ + 1.5), (-30.6, 5, F_ + 16.5), (-30, 5, F_ + 18.4), (-28, 5, F_ + 19), (28, 5, F_ + 19), (30, 5, F_ + 18.4), (30.6, 5, F_ + 16.5), (30.6, 5, F_ + 1.5)], .62, BR, 8)); L.append(rbox((58, .6, .8), .2, BR).at(0, 2.5, F_ + 19))
    po = lathe([(0, 2), (.8, 2), (.5, 2.5), (.35, 3.2), (.6, 3.7), (.35, 4.2), (.45, 5), (0, 5)], BR, 10).at(-28.6, 0, F_ + 18.9); L.append(po); L += [twin(po, i * 57.2 / 11) for i in range(1, 12)]; kb = ball(1.1, BR, 14, 9).at(-30.1, 6.4, F_ + 18.6); L += [kb, twin(kb, 60.2)]
    return L

def grate():
    L = [floor(-1.4)]; an = lathe([(0, 0), (1.3, 0), (1.4, .5), (.6, 1.0), (.5, 4), (.8, 4.6), (.5, 5.2), (.5, 8.2), (.9, 8.6), (0, 8.6)], IRON, 12).at(-13, 0, 5); bb = lathe([(0, 8.4), (1.0, 8.6), (.7, 9), (1.5, 10.1), (1.45, 10.7), (.6, 11.4), (.3, 12), (0, 12.1)], BR, 14).at(-13, 0, 5); L += [an, bb, twin(an, 26), twin(bb, 26)]
    L += [sweep([(-13, .2, -6), (-13, 1.8, -5.6), (-13, 2, 0), (-13, 2, 5)], .38, IRON, 6)]; L.append(twin(L[-1], 26))
    for i in range(4): L.append(sweep([(-13, 2 + i * 1.55, 5), (-6, 2 + i * 1.55, 6.1), (6, 2 + i * 1.55, 6.1), (13, 2 + i * 1.55, 5)], .27, IRON, 6, smooth=2))
    for i in range(6): L.append(sweep([(-11 + i * 4.4, 1.9, 5.3), (-11 + i * 4.4, 1.7, -5.6)], .28, IRON, 5))
    def char(c, C, R, M, H): k = step(fbm(c.p * .35, 3, 4) + (c.p[:, 1] - 6) * -.09, -.1, .35); g = cells(c.l * (.5, .9, .9), 5); C = mix(C, np.array((34, 28, 28), F), k); C = mix(C, (196, 182, 170), k * step(fbm(c.p * .9, 3, 9), .25, .5) * .6); glow = k * step(g, .1, 0) * (c.p[:, 1] < 6.4); return mix(C, (255, 128, 44), glow * .9), np.where(k > .5, .95, R), M, H - .16 * step(g, .16, 0) * k
    bark = stone((108, 80, 60), 1.2, .92, .22, tint=.25).also(char); cut = wood((186, 142, 92), 1.5, .8, .3)
    for a, b, r in (((-11, 5, -2), (10, 5.4, 1), 2.1), ((-9, 5, 2.6), (11, 6, -2), 1.9), ((-6, 8.2, -1), (8, 8, 2), 1.7), ((2, 8.4, -2.6), (-7, 11, 1), 1.2)):
        q = sweep(np.linspace(a, b, 6), r, bark, 11, caps="flat"); q.v += .16 * r * np.stack([noise(q.v * .55, i) for i in range(3)], 1); L.append(q)
    return L

def piano():
    w = wood((122, 66, 42), 3, .2, .6); L = [floor(), wall(-60, 0, -4, 60, 90, 0)]; iv = enamel((232, 224, 204), 1, .22); eb = enamel((40, 34, 34), 1, .2)
    L.append(rbox((58, 46, 13), .6, w, 1, (2, 1, 1)).at(0, 26, 7.6)); L.append(rbox((60, 2, 15.6), .8, w, 2, (3, 1, 1)).at(0, 49, 8.4)); L.append(rbox((59, .8, 14.6), .3, w).at(0, 47.6, 8.0)); L.append(rbox((58.6, 3, 13.6), .5, w).at(0, 1.6, 8.6)); L.append(rbox((56, 3, 11.6), .5, w).at(0, 24.5, 19.4))
    A = plate(round_poly([(2, 0), (13, 0), (13.6, 3), (13.6, 22), (25.8, 23.4), (26, 29), (22.6, 30.4), (17, 31.6), (15.0, 35.5), (14.8, 47.2), (2, 47.2)], 1.6, 3), 2.6, .5, w, 2); A.v = A.v[:, [2, 1, 0]] * (1, 1, 1); A.f = A.f[:, ::-1]; A.l = A.v[:, [1, 2, 0]].copy(); A.at(28.1, 0, 0); L += [A, twin(A, flip=0)]
    g = lathe([(0, 0), (1.2, 0), (1.5, .5), (1.3, 1.6), (.9, 2.2), (1.0, 3), (1.5, 8), (1.9, 11), (1.75, 12), (1.0, 12.6), (1.7, 13.4), (1.8, 14), (1.2, 14.8), (1.5, 18), (2.1, 20.6), (2.1, 23), (0, 23)], w, 14).at(-26.6, 0, 23.4); L += [g, twin(g, 53.2)]
    L.append(front(-26, 31, -9.6, 46, 13.9, 1.6, w, 1.0, .6, .8)); L.append(twin(L[-1], flip=0)); L.append(front(-8.8, 31, 8.8, 46, 13.9, 1.6, w, 1.0, .6, .8)); L.append(front(-26, 5, 26, 21, 13.9, 2.2, w, 1.0, .6, 1.2))
    def gaps(c, C, R, M, H): f = np.abs(((c.p[:, 0] + 26.6) / 1.52) % 1 - .5) > .455; f &= (c.p[:, 0] > -26.6); return C * (1 - .75 * f)[:, None], np.where(f, .8, R), M, H - .16 * f
    L.append(rbox((53.2, 1.3, 9), .25, iv.also(gaps), 1).at(0, 26.4, 19.9).set(den=1.5)); L.append(rbox((54, 4.4, 1.6), .3, w).at(0, 28.4, 14.9)); L.append(rbox((53.4, .3, .9), .1, velvet((130, 34, 38), .6)).at(0, 27.2, 15.7)); one = None
    for i in range(34):
        if i % 7 in (2, 6): continue
        x = -25.15 + i * 1.52
        if one is None: q = rbox((.86, 1.1, 5.2), .2, eb, 1); up = q.v[:, 1] > 0; q.v[:, 2] = np.where(up & (q.v[:, 2] > 0), q.v[:, 2] - .4, q.v[:, 2]); one = (q.at(x, 27.3, 18), x); L.append(one[0])
        else: L.append(twin(one[0], x - one[1]))
    L.append(rbox((17, .8, 1.8), .3, w).at(0, 33, 15.6)); 
    def score(c, C, R, M, H):
        x, y = c.l[:, 0], c.l[:, 1]; row = np.floor(y / 1.9); f = y % 1.9; ln = (np.abs(f * 5.5 - np.round(f * 5.5)) < .16) & (f > .3) & (f < 1.25) & (x > .5) & (x < 7.1) & (y > .6) & (y < 9.6); col_ = np.floor(x * 1.9); n = noise(np.stack([col_ * 3.3, row * 5.1, row * 0 + (c.p[:, 0] > 0) * 9], 1), 2); dot = (np.hypot((x * 1.9) % 1 - .5, (f - .75 - n * .4) * 1.6) < .24) & (x > .6) & (x < 7) & (y > .6) & (y < 9.6) & (np.abs(n) > .08); return mix(C, (46, 40, 40), np.clip(ln * .55 + dot * .95, 0, 1)), R, M, H
    for s in (-1, 1): 
        fn = lambda u, v, s=s: np.stack([s * (.1 + 7.6 * u), 33.6 + 10.2 * v, 16.4 - 1.9 * v + .55 * np.sin(u * math.pi) * (1 + .4 * v) + .25 * u * v], 1); q = sheet(fn, 6, 4, paper((228, 216, 186), 1).also(score), 0, (7.6, 10.2)); q.f = q.f if s > 0 else q.f[:, ::-1]; L.append(q.set(den=1.6))
        L.append(sweep([(s * 2.5, 1.6, 14), (s * 2.5, 2.0, 16.4), (s * 2.5, 1.3, 18.4)], [.4, .6, .85], BR, 8, smooth=3)); L[-1].v[:, 1] = 1.6 + (L[-1].v[:, 1] - 1.6) * .6
    return L

def console():
    L = [floor()]; L.append(rbox((144, 2, 14), .7, W1, 2, (6, 1, 1)).at(220, 29, 59)); L.append(rbox((140, 3.2, 12), .4, W1, 1, (4, 1, 1)).at(220, 26.6, 59)); f = front(151, 25.2, 172.6, 27.8, 65, .6, W1, .7, .3); f.seed = 9; kn = ball(.68, BR, 12, 8).at(161.8, 26.5, 66.6); L += [f, kn]; 
    for i in range(1, 6): L += [twin(f, i * 23.2), twin(kn, i * 23.2)]
    lg = lathe([(0, 0), (.9, 0), (1.05, .6), (.9, 1.6), (1.0, 5), (1.55, 5.5), (1.0, 6), (1.05, 7), (1.35, 13), (1.3, 17), (1.0, 18), (1.75, 18.7), (1.75, 19.3), (1.1, 20), (1.3, 21), (1.6, 23), (1.6, 25.2), (0, 25.2)], W1, 14).at(152, 0, 54.4); L.append(lg); L += [twin(lg, x, 0, z) for x, z in ((136, 0), (0, 9.2), (136, 9.2))]; return L

THINGS = dict(tv=tv, tvstand=tvstand, coffee=coffee, hearth=hearth, grate=grate, piano=piano, console=console)
