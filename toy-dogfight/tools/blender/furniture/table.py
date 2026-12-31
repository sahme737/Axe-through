"""On the little table of the films, seen from a hand's breadth: teacup (whole and chipped), spoon, radio, pile of books, sugar, newspaper, pencil.
Frames: client/Story/Living.luau."""
from geo import *
from paint import *
SIZE, REACH = 1024, 3.0
CHINA, BLUE, GOLD = (238, 230, 212), (40, 66, 132), (196, 146, 62)

def willow(chip):
    base = china(CHINA, 1.6)
    def f(c, C, R, M, H):
        p = c.p; r = np.hypot(p[:, 0], p[:, 2]); a = np.arctan2(p[:, 0], p[:, 2]); y = p[:, 1]; cup = y > np.where(r < 4, .75, 1.3); out = c.n[:, 0] * p[:, 0] + c.n[:, 2] * p[:, 2] > 0
        ink = np.zeros(len(p)); wob = .06 * noise(p * 1.7, 4)
        band = step(np.abs(y + wob * .6 - 5.72), .36, .31); fine = step(np.abs(y + wob * .4 - 5.18), .06, .03) + step(np.abs(y + wob * .4 - 6.24), .06, .03)
        # a frieze of leaves round the belly, by hand
        k = 14; u = (a / (2 * np.pi) * k + 100) % 1 - .5; v = (y - 3.7) / 1.15; leaf = (np.abs(u - .22 * v) * 3.1 + np.abs(v) ** 1.5) < .82 + .1 * noise(p * 3, 6); vein = np.abs(u - .22 * v) < .025; dots = np.hypot((np.abs(u) - .5) * 1.9, v * .9 - .5) < .13
        hand = p[:, 0] < -4.9 - .0 * y; hand &= np.abs(p[:, 2]) < .6; hand &= cup & (r > np.interp(y, [1.3, 2.2, 3.5, 5, 6.6], [3.2, 4.1, 4.8, 5.02, 5.1])); ink = np.where(cup & out & ~hand, np.clip(band + fine + (leaf & ~vein) * .82 + dots * .9, 0, 1), 0); ink = np.where(cup & ~out, step(np.abs(y - 6.1), .12, .06) * .9, ink); ink = np.where(hand, step(np.abs(p[:, 2]), .16, .1) * .85, ink)
        s = ~cup; ang = (a / (2 * np.pi) * 24 + 100) % 1 - .5; ring = step(np.abs(r - 5.0 + wob), .2, .15) + step(np.abs(r - 3.6 + wob), .05, .02); pet = (np.hypot(ang * 1.6, (r - 5.75) / .62) < .5)
        ink = np.where(s & (c.n[:, 1] > .2), np.clip(ring + pet * .75, 0, 1), ink); C = mix(C, np.asarray(BLUE, F) * (.86 + .28 * fbm(p * 1.2, 3, 3))[:, None], ink * (.86 + .1 * noise(p * 5, 1)))
        g = np.where(cup, step(y, 6.58, 6.66) * step(fbm(p * 1.1, 3, 8), -.55, -.4), step(r, 6.3, 6.38)); 
        if chip:
            low = rimline(np.degrees(np.arctan2(p[:, 0], p[:, 2]))); raw = cup & (low < 6.6) & (y > low - .17); g = np.where(low < 6.6, 0, g); C = mix(C, np.array((172, 146, 118), F) * (1 + .2 * noise(p * 6, 2))[:, None], raw * 1.); R = np.where(raw, .9, R); H = H + raw * .03 * noise(p * 5, 3)
            d = np.full(len(p), 9.); Q = [(18, 5), (20.4, 4.3), (17.6, 3.7), (21, 3.0), (19, 2.4), (20, 2.0)]; t = np.degrees(a) * .0823; 
            for (a0, y0), (a1, y1) in zip(Q, Q[1:]): A0, D = np.array([a0 * .0823, y0]), np.array([(a1 - a0) * .0823, y1 - y0]); h = np.clip(((t - A0[0]) * D[0] + (y - A0[1]) * D[1]) / (D @ D), 0, 1); d = np.minimum(d, np.hypot(t - A0[0] - D[0] * h, y - A0[1] - D[1] * h))
            C = mix(C, (70, 52, 40), step(d, .05, .02) * cup * .9)
        C = mix(C, GOLD, g); return C, np.where(g > .5, .28, R), np.where(g > .5, .85, M), H
    return base.also(f)

def rimline(deg):
    """how high the wall of the chipped cup still is"""
    x = np.asarray(deg, float); k = np.interp(x, [-14, -9, 2, 9, 15, 21, 30, 38, 47, 58, 62], [0, .45, .95, 1.2, 1.7, 1.78, 1.5, .9, .55, .3, 0]); return 6.76 - k - np.where((k > 0), .1 * np.sin(x * 1.1) + .06 * np.sin(x * 2.7), 0)

_saucer = []
def cup(chip=False):
    m = willow(chip); s = curve([(0, .5), (2.6, .5), (3.2, .42), (4.6, .5), (5.8, .78), (6.5, 1.02)], 2); u = curve([(6.5, .92), (5.7, .62), (4.4, .3), (3.4, .12), (3.1, 0)], 2)
    if not _saucer: _saucer.append(lathe(np.vstack([[(0, .02), (2.9, .02)], u[::-1], [(6.56, .97)], s[::-1]]), m, 36).set(den=1.5))
    L = [twin(_saucer[0]) if chip else _saucer[0]]
    out = curve([(2.75, .62), (2.7, .95), (2.95, 1.35), (3.9, 2.25), (4.6, 3.5), (4.85, 5.0), (4.98, 6.6)], 3); inn = curve([(4.76, 6.6), (4.66, 5.2), (4.4, 3.6), (3.6, 2.2), (2.0, 1.4)], 2)
    n = 48 if chip else 36; c = lathe(np.vstack([[(0, .62)], out, [(4.95, 6.72), (4.87, 6.76), (4.79, 6.72)], inn, [(0, 1.3)]]), m, n)
    if chip:
        y = c.v[:, 1]; low = rimline(np.degrees(np.arctan2(c.v[:, 0], c.v[:, 2]))); k = np.where(np.hypot(c.v[:, 0], c.v[:, 2]) > 3.5, np.clip((y - 4) / 2.76, 0, 1), 0); c.v[:, 1] = y - k * (6.76 - low)
    L.append(c.set(crease=60))
    h = curve([(-4.98, 5.95), (-5.5, 6.22), (-6.6, 5.9), (-7.1, 4.7), (-6.5, 3.3), (-5.3, 2.75), (-4.3, 3.0)], 3); L.append(sweep([(x, y, 0) for x, y in h], [.36, .33, .3] + [.3] * (len(h) - 6) + [.3, .33, .4], m, 8, up=(0, 0, 1), section=[(math.cos(a) * 1.25, math.sin(a) * .85) for a in np.arange(8) * math.pi / 4]))
    return [L[0]] + [p.set(den=1.5) for p in L[1:]]

def spoon():
    m = metal((196, 198, 196), .22, .7, .7); y = np.array([0.6, 1.2, 3, 6, 9, 11, 12.2, 12.9, 13.3]); w = np.array([.42, .26, .2, .2, .26, .4, .52, .46, .12]); t = np.array([.16, .2, .16, .14, .13, .12, .11, .1, .06])
    h = sweep([(0, v, 0) for v in y], 1, m, 8, up=(0, 0, 1), caps=True, section=[(math.cos(a), math.sin(a)) for a in np.arange(8) * math.pi / 4]); k = np.interp(h.v[:, 1], y, w), np.interp(h.v[:, 1], y, t); h.v[:, 0] *= k[0]; h.v[:, 2] *= k[1]
    b = ball((1.0, 1.65, .16), m, 18, 11); q = b.v; d = (q[:, 0] / 1.0) ** 2 + (q[:, 1] / 1.65) ** 2; q[:, 2] -= (1 - d.clip(0, 1)) * .34; q[:, 0] *= 1 - .14 * np.clip(q[:, 1] / 1.65, 0, 1); return [h.set(den=1.2), b.at(0, -.62, 0).set(den=1.2)]

def book(w, h, d, rgb, gilt, seed, warp=.0):
    """lying on its side: spine towards +z, w = how tall it would stand; bottom at y = 0"""
    base = cloth(rgb, .8, tuple(v * .8 for v in rgb), 5, .8) if seed % 2 else leather(rgb, .3, .9, .55)
    def deco(c, C, R, M, H):                                       # gilt lines and a label on the back, half rubbed off
        x, y, z = c.p[:, 0] / w, (c.p[:, 1] - 0) / h, c.p[:, 2]; back = step(z, d / 2 - .25, d / 2 - .1); lines = sum(step(np.abs(np.abs(x) - k), .006, .003) for k in (.25, .285, .42)); lab = (np.abs(x) < .2) & (np.abs(y - .5) < .3); word = lab & (np.abs(y - .5) < .13) & (noise(np.stack([x * w * 3.1, y * 0 + seed, y * 0], 1)) > -.25) & (np.abs(x) < .16); rule = lab & (np.abs(np.abs(y - .5) - .24) < .025)
        C = mix(C, np.asarray(rgb, F) * .42, back * lab * (0 if seed % 2 else .9)); g = back * np.clip(lines + word + rule, 0, 1) * step(fbm(c.p * 1.4, 3, seed), -.42, -.2)
        top = (np.abs(c.n[:, 1]) > .8) & (z < d / 2 - .3); q = np.maximum(np.abs(x) * w - (w / 2 - .7), np.abs(z) - (d / 2 - .7)); g = np.clip(g + top * step(np.abs(q), .07, .04) * .5 * step(fbm(c.p * .8, 3, 5), -.2, .1), 0, 1); C = mix(C, gilt, g * .9); return C, np.where(g > .4, .34, R), np.where(g > .4, .8, M), H - .02 * (g > .4)
    m = base.also(deco); L = []
    for y in (.17, h - .17): L.append(rbox((w, .34, d - .5), .13, m, cells=(4, 1, 1)).at(0, y, -.25))
    a = np.linspace(-math.pi / 2, math.pi / 2, 9); out = np.column_stack([d / 2 - .55 + .78 * np.cos(a), h / 2 + (h / 2 - .005) * np.sin(a)]); s = plate(np.vstack([out, [(d / 2 - .95, h), (d / 2 - .95, 0)]]), w, .1, m, 1); s.v = s.v[:, [2, 1, 0]]; s.f = s.f[:, ::-1]; s.l = s.v.copy(); L.append(s)
    for x in (-.31, -.1, .1, .31) if seed % 2 == 0 else (): L.append(sweep([(x * w * 1.05, h / 2 + (h / 2 - .06) * math.sin(t), d / 2 - .55 + .8 * math.cos(t)) for t in np.linspace(-1.35, 1.35, 7)], .13, m, 5, up=(1, 0, 0), caps="flat").set(e=None or np.zeros(1)))
    for q in L[3:]: q.e = np.full(len(q.v), .7)
    n = 5; fore = [(-d / 2 + .5 + .32 * math.cos(t) * 1.0, h / 2 + (h / 2 - .33) * math.sin(t)) for t in np.linspace(-math.pi / 2, math.pi / 2, n)]; pg = plate([(d / 2 - .6, h - .33), (d / 2 - .6, .33)] + fore, w - .7, .05, paper(pages=6.5), 1); pg.v = pg.v[:, [2, 1, 0]]; pg.f = pg.f[:, ::-1]; pg.l = pg.v.copy(); L.append(pg)
    if warp: 
        for q in L: k = np.clip(q.v[:, 1] / h, 0, 1); q.v[:, 1] += warp * k * ((q.v[:, 0] / w) * 2) ** 2
    return L

def books():
    L, y = [], 0
    for i, (w, h, d, c, r) in enumerate([(13, 3.2, 10, (112, 38, 34), 4), (12, 2.6, 9.4, (44, 74, 66), -7), (11, 3.2, 9, (158, 116, 56), 8), (10, 2.4, 8.4, (40, 52, 92), -3)]):
        for q in book(w, h, d, c, (206, 162, 84), i, .05 if i == 3 else 0): L.append(q.at(0, y, 0, ry=r))
        y += h
    return L

def radio():
    wd, dk = wood((128, 62, 38), 1.1, .26, .5), wood((74, 38, 26), 1.0, .3, .5); L = []; W = 6.5
    def arch(w, y0, top, n=22): return [(-w, y0), (w, y0)] + [(w * math.cos(a), 8.8 + (top - 8.8) * math.sin(a)) for a in np.linspace(0, math.pi, n)]
    body = plate(arch(6.35, .75, 15.2), 4.7, .3, wd, 3); body.l = np.column_stack([np.where(body.v[:, 1] > 8.8, np.arctan2(body.v[:, 0], body.v[:, 1] - 8.8) * 6, body.v[:, 0]), body.v[:, 1], body.v[:, 2]]); L.append(body)
    def trim(z, r, off): q = sweep([(x, y, z) for x, y in [(-6.35 - off, 1.0)] + [((6.35 + off) * math.cos(a), 8.8 + (6.4 + off) * math.sin(a)) for a in np.linspace(math.pi, 0, 25)] + [(6.35 + off, 1.0)]], r, dk, 7, up=(0, 0, 1), caps="flat"); q.e = np.clip(q.e + .4, 0, 1); return q
    L += [trim(2.1, .42, 0), trim(-2.1, .34, 0), trim(2.42, .16, -.62)]
    L += [rbox((13.4, .9, 5.2), .3, dk, 2).at(0, .85, 0), rbox((13.0, .35, 5.0), .16, wd).at(0, 1.45, 0)]
    # the speaker: old gold cloth behind bent bars, in a pointed frame
    gx, gr = -2.2, 3.3; go = [(gx - gr, 4.3), (gx + gr, 4.3)] + [(gx + gr * math.cos(a), 8.6 + 3.3 * math.sin(a)) for a in np.linspace(0, math.pi, 13)]
    L.append(plate(go, .24, .05, cloth((176, 134, 76), .35, (120, 82, 44), 7), 1, back=False).at(0, 0, 2.36).set(den=1.3)); L.append(sweep([(x, y, 2.5) for x, y in go], .27, dk, 7, up=(0, 0, 1), closed=True)); L[-1].e[:] = .5
    for i in range(3): x = gx - gr + (i + 1) * gr / 2; top = 8.6 + 3.3 * math.sqrt(max(0, 1 - ((x - gx) / gr) ** 2)); L.append(sweep([(x + (x - gx) * .0, 4.3, 2.5), (x + (x - gx) * .1, 6.4, 2.72), (x, 8.8, 2.72), (x, top, 2.5)], .2, dk, 6, up=(0, 0, 1), smooth=4, caps="flat")); L[-1].e[:] = .5
    L.append(sweep([(gx - gr, 7.7, 2.5), (gx, 7.3, 2.74), (gx + gr, 7.7, 2.5)], .18, dk, 6, up=(0, 0, 1), smooth=4, caps="flat"))
    br = metal((206, 158, 78), .28, .8, .8); fr = round_poly([(-2.1, -2.1), (2.1, -2.1), (2.1, 2.1), (-2.1, 2.1)], .75, 4); L.append(sweep([(3.9 + x, 7.2 + y, 2.55) for x, y in fr], .3, br, 7, up=(0, 0, 1), closed=True)); L[-1].e[:] = .3
    dial = enamel((64, 42, 26), .5, .4); L.append(rbox((4.2, 4.2, .2), .05, dial).at(3.9, 7.2, 2.36))
    L.append(rbox((12.2, .3, .3), .12, br).at(0, 3.55, 2.42))
    bk = enamel((112, 62, 40), .5, .2)
    for x, r in ((-3.4, .92), (-.2, .92), (3.9, .66)):
        k = lathe([(0, 1.0), (r * .62, 1.0), (r * .8, .92), (r * .84, .75), (r * .88, .3), (r, .18), (r, 0), (0, 0)], bk, 20, soft=1); a = np.arctan2(k.v[:, 0], k.v[:, 2]); q = (k.v[:, 1] > .25) & (np.hypot(k.v[:, 0], k.v[:, 2]) > r * .7); k.v[q] *= np.where(np.arange(len(k.v)) % 2, 1, .93)[q][:, None] ** np.array([1, 0, 1]); k.e = np.where(k.v[:, 1] > .85, .6, 0); L.append(lathe([(0, .1), (r * 1.2, .1), (r * 1.24, 0), (0, 0)], br, 20).at(x, 2.3, 2.44, rx=90)); L.append(k.at(x, 2.3, 2.5, rx=90))
    for s in (-1, 1): L.append(lathe([(0, 0), (.6, 0), (.8, .25), (.7, .6), (0, .6)], dk, 12, soft=1).at(s * 5, 0, 1.4)); L.append(twin(L[-1], z=-2.8))
    # the back: a pressed board nobody looks at
    return [q.set(den=q.den * 1.1) for q in L]

def sugar():
    p = rbox((2.2, 2.2, 2.2), .3, stone((242, 235, 220), .5, .9, .12, tint=.05), 2, (3, 3, 3)); p.v += .05 * np.stack([noise(p.v * 1.1, i) for i in range(3)], 1); return [p.set(den=.9)]

def news():
    ink = np.array((58, 52, 48), F); rng = np.random.default_rng(3)
    def print_(c, C, R, M, H):
        x, z = c.l[:, 0], c.l[:, 1]; w = (x / 7) % 1; k = np.zeros(len(x))                       # two pages of 7 x 10
        def bars(x0, x1, y0, y1, lead, gap=.32, seed=0): 
            y = (z - y0) / lead; row = np.floor(y); inside = (x > x0) & (x < x1) & (z > y0) & (z < y1); word = noise(np.stack([x * 5.5, row * 7.7 + seed, row * 0], 1), 3) > -.42; return inside & (y % 1 < 1 - gap) & word & (np.abs(noise(np.stack([x * 21, y * 3, row], 1), 9)) > .1)
        for p0 in (0, 7):
            for i in range(3): a = p0 + .55 + i * 2.05; k = np.maximum(k, bars(a, a + 1.8, 3.4 if p0 == 0 or i else 5.6, 9.4, .24, .45, i) * .75)
        head = bars(.6, 6.4, .55, 1.75, 1.2, .1) | bars(.6, 5.2, 2.0, 2.6, .6, .15) | bars(7.6, 13.3, .6, 1.3, .7, .12) | bars(7.6, 12.4, 1.6, 2.1, .5, .15); k = np.maximum(k, head * .95); k = np.maximum(k, ((np.abs(z - 2.95) < .03) & (w > .07) & (w < .93)) * .8)
        pic = (x > 7.55) & (x < 9.4) & (z > 3.4) & (z < 5.3); sky = .25 + .5 * step(z + .5 * noise(np.stack([x * 1.4, z * 0, z * 0], 1), 2), 4.3, 4.9); fly = (np.abs(z - 4.05 - .12 * (x - 8.5)) < .07) & (np.abs(x - 8.5) < .55) | (np.hypot(x - 8.5, (z - 4.05) * 2.4) < .22); k = np.where(pic, np.where(fly, .95, sky), k)
        return mix(C, ink, k * .8), R, M, H
    m = paper((224, 211, 182), .8).also(print_); L = []
    def page(lift, dx, dz, r):
        def fn(u, v): 
            x, z = (u - .5) * 14, (v - .5) * 10; fold = np.exp(-((u - .5) / .06) ** 2) * .28; curl = (np.clip(u - .72, 0, 1) / .28) ** 2 * np.clip(v - .45, 0, 1) * 2.4 + (np.clip(.14 - u, 0, 1) / .14) ** 2 * .35; return np.stack([x - curl * .55, .05 + lift + fold + curl + .05 * np.sin(z * 1.1 + x * .6) + .05, z], 1)
        q = sheet(fn, 22, 10, m, .06, (14, 10)); return q.at(dx, 0, dz, ry=r)
    a = page(.12, 0, 0, 0); b = page(0, .25, .2, 3.5); b.den = .35; return [a.set(den=1.0), b]

def pencil():
    y = enamel((206, 158, 44), .4, .3, .5, (176, 134, 84)); w, k = wood((196, 150, 96), .4), enamel((50, 48, 52), .3, .5); hexa = [(math.cos(a), math.sin(a)) for a in np.arange(6) * math.pi / 3]
    L = [sweep([(-9, 0, 0), (7.6, 0, 0)], .56, y, caps="flat", section=hexa).set(crease=70)]; L[0].e = np.full(len(L[0].v), .4)
    tip = lathe([(0, 0), (.55, 0), (.5, .15), (.2, 2.0), (.0, 2.0)], w, 12); L.append(tip.at(7.5, 0, 0, rz=-90)); L.append(lathe([(0, 0), (.21, 0), (.05, .62), (0, .66)], k, 10).at(9.4, 0, 0, rz=-90))
    fr = metal((188, 150, 78), .3, .5); L.append(lathe([(0, 0), (.58, 0), (.58, .2), (.54, .28), (.6, .36), (.6, .84), (.54, .92), (.58, 1.0), (.58, 1.25), (0, 1.25)], fr, 14).at(-10.2, 0, 0, rz=-90)); L.append(lathe([(0, 0), (.4, .02), (.52, .2), (.54, 1.2), (0, 1.2)], enamel((190, 98, 92), .5, .8), 14, soft=1).at(-11.4, 0, 0, rz=-90)); return L

THINGS = dict(cup=cup, chipped=lambda: cup(True), spoon=spoon, radio=radio, books=books, sugar=sugar, news=news, pencil=pencil)
