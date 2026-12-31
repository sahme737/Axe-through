"""The kitchen: units, worktop, tiles, wall cabinets, sink, range, hood, table, chair, dresser, lamp, and what stands about on them.
Frames: server/House/Kitchen.luau. Wall pieces: x along the wall from 0, the wall at z = 0, z into the room. Units come once and are laid side by side:
drawers 24 wide, doors 30, top 48, tiles 52, wallsolid 17, wallglass 52 (three doors, filled), opendoor 28 (hinge at x = 0)."""
from geo import *
from paint import *
SIZE, REACH, OUT = 1024, 7, 60
BASE, BASE2 = painted((78, 108, 98), 2.4, .46, .55, (156, 124, 88)), painted((58, 80, 72), 2.4, .55, .3)
SAGE, SAGE2, SAGEIN = painted((130, 156, 144), 2.4, .46, .55, (190, 176, 146)), painted((92, 114, 105), 2.4, .5, .4), painted((94, 118, 110), 2.4, .6, .2)
HOOD = painted((106, 130, 120), 2.6, .44, .6, (176, 160, 130))
OAK, OAKD = wood((172, 120, 72), 3, .42, .8), wood((120, 80, 52), 2.4, .42, .8)
BR, CU, CUD, ST, IR = metal((214, 168, 82), .28, 1.6, .7), metal((206, 118, 82), .24, 2, .6, (70, 34, 26)), metal((158, 78, 50), .36, 2, .7, (50, 26, 20)), metal((186, 190, 194), .3, 2, .5), metal((70, 68, 66), .55, 1.6, .6, (40, 32, 28))
MARB = stone((214, 210, 202), 4, .2, .03, (138, 130, 122), .05)
WHITE, BLACK = china((228, 224, 212), 2), enamel((40, 40, 43), 1.5, .3)
def back(): return wall(-80, 0, -4, 120, 130, 0)

def knob(): return lathe([(0, 0), (.62, 0), (.36, .35), (.34, .9), (.74, 1.3), (.8, 1.7), (.52, 2.05), (0, 2.12)], BR, 10, soft=1)
def pull(w):
    p = sweep([(-w / 2, 0, 0), (-w / 2, 0, 1.0), (-w / 2 + .7, 0, 1.75), (w / 2 - .7, 0, 1.75), (w / 2, 0, 1.0), (w / 2, 0, 0)], .4, BR, 7, caps="flat"); return p
def hands(cx, cy, w):
    """where hands go the paint is thin"""
    def f(c, C, R, M, H): d = np.hypot((c.p[:, 0] - cx) / w, (c.p[:, 1] - cy) / 1.9); k = step(d + .5 * fbm(c.p * .9, 3, 4), 1.1, .3) * .6; return mix(C, (158, 140, 108), k), R + .1 * k, M, H
    return f
def body(w, d=26.8):
    return [span(0, 0, 0, w, 4.7, d - 2.8, .1, BASE2), span(0, 4.6, 0, w, 36.3, d, .12, BASE2)]

def drawers():
    L = [floor(), back()] + [ghost(q) for q in body(24)]
    for a, b in ((5.4, 14.7), (15.1, 24.8), (25.2, 35.6)):
        y = (a + b) / 2; L.append(front(.35, a, 23.65, b, 26.8, 1.9, BASE.also(hands(12, y - 1.6, 5)), 1.3, .6, .9)); q = pull(8.6).at(12, y + .5, 27.5); L.append(q)
    return L
def doors():
    L = [floor(), back()] + [ghost(q) for q in body(30)]; L.append(front(.35, 27, 29.65, 35.6, 26.8, 1.9, BASE.also(hands(15, 29.8, 5)), 1.3, .6, .9)); L.append(pull(8).at(15, 31.6, 27.5))
    for s in (0, 1): L.append(front(.35 + s * 14.75, 5.4, 14.9 + s * 14.75, 26.6, 26.8, 2.5, BASE.also(hands(13.4 + s * 3.2, 20.4, 2.6)), 1.3, .7, 1.5))
    k = knob().at(13.3, 22, 28.1, rx=90); L += [k, twin(k, 3.4)]; return L
def opendoor():
    L = [wall(-40, -4, -40, -1, 60, 40)]; L.append(span(0, 5.6, -.2, 28, 33, .15, .05, BASE2)); f = front(0, 5.6, 28, 33, 0, 2.8, BASE.also(hands(25.6, 21, 2.6)), 1.3, .7, 1.6); L.append(f); L.append(knob().at(26.3, 22, 1.2, rx=90))
    for y in (10, 28): L.append(rod((-.1, y - 1.3, .3), (-.1, y + 1.3, .3), .42, BR, 8))
    return L
def top():
    b = rbox((48, 1.85, 29.4), .55, MARB, 2, (2, 1, 1)).at(24, 37.08, 14.7); return [wall(-60, 38, -6, 100, 62, .6), ghost(rbox((90, 36, 26.8), 0, None).at(24, 18, 13.4)), b]

ODD = [(206, 208, 198), (222, 208, 184), (200, 210, 208)]
def tiles():
    L = [ghost(rbox((120, 2, 40), 0, None).at(26, 37.0, 20)), ghost(rbox((120, 2, 16), 0, None).at(26, 61.6, 8)), span(-.0, 38, 0, 52, 60.4, .34, 0, stone((168, 162, 150), 2, .95, .04, tint=.25)).set(den=.5)]; r = np.random.default_rng(3); h = 22.4 / 4
    for row in range(4):
        x = -(row % 2) * 6.5
        while x < 52:
            a, b = max(x, 0) + .13 * (x >= 0), min(x + 13, 52) - .13 * (x + 13 <= 52); c = ODD[int(r.integers(3))] if r.random() < .16 else tuple(v * r.uniform(.955, 1) for v in (224, 220, 207)); q = rbox((b - a, h - .26, .5), .16, china(c, 1.6, .12), 1, (2, 1, 1)); q.v[:, 2] += .05 * np.sin(q.v[:, 0] * .5 + row); q.seed = 1 + int(r.integers(90))
            L.append(q.at((a + b) / 2, 38 + (row + .5) * h, .5, rx=r.uniform(-.5, .5), ry=r.uniform(-.35, .35))); x += 13
    return L

def crown(w, d, y, paint):
    o = arcs((d - .6, y - .4), (d + .3, y - .2), ("i", d + 1.5, y + 1.3), ("o", d + 2, y + 1.9), (d + 2, y + 2.6), (0, y + 2.6), (0, y - .4)); q = plate(o, .3, .02, paint, 1); q.v = np.column_stack([q.v[:, 2] + .16, q.v[:, 1], q.v[:, 0]]); q.f = q.f[:, ::-1]; q.solid = False
    return [q, twin(q, w - .32), mould(arcs((d - .6, y - .4), (d + .3, y - .2), ("i", d + 1.5, y + 1.3), ("o", d + 2, y + 1.9), (d + 2, y + 2.6), (0, y + 2.6)), 0, w, paint, 0, False)]
def rail(w, d, paint): return [mould(arcs((.5, 60.4), (d - 1.2, 60.4), ("o", d - .5, 61.0), (d - .5, 62.1)), 0, w, paint, 0, False)]
def hinge(x, y, z): return rod((x, y - 1.2, z), (x, y + 1.2, z), .42, BR, 7)
def wallsolid():
    w = 17; L = [back(), span(0, 62, 0, w, 98, 13.8, .1, SAGE2)]; L.append(front(.25, 62.4, w - .25, 97.6, 13.8, 2.8, SAGE.also(hands(w - 1.8, 67, 2.2)), 1.3, .7, 1.6)); L.append(knob().at(w - 1.7, 67, 15, rx=90)); L += [hinge(.25, 68, 15), hinge(.25, 92, 15)]
    return L + crown(w, 15, 98, SAGE) + rail(w, 15, SAGE)

def cup(s=1.0, rgb=(228, 222, 208), n=12):
    c = china(rgb, 1); return [lathe([(0, 0), (1.9, 0), (2.05, .25), (2.12, .9), (2.12, 4.2), (2.02, 4.42), (1.86, 4.3), (1.84, 1.2), (0, .9)], c, n), sweep([(2.0, 3.6, 0), (3.1, 3.7, 0), (3.6, 2.6, 0), (3.1, 1.4, 0), (2.0, 1.1, 0)], .3, c, 5, smooth=2)] if s == 1 else [p.map(lambda v: v * s) for p in cup(1.0, rgb, n)]
def rimmed(r, blue=(58, 88, 158)):
    """a plate, seen from above; blue rim and a sprig in the middle"""
    def f(c, C, R, M, H):
        q = np.hypot(c.l[:, 0], c.l[:, 2]) / r; a = np.arctan2(c.l[:, 2], c.l[:, 0]); k = step(np.abs(q - .95), .035, .015) + step(np.abs(q - .8 - .018 * np.sin(a * 16)), .028, .012) * .9 + step(np.abs(q - .2 - .13 * np.cos(a * 3)), .05, .02) * (q < .42) * .85; return mix(C, blue, np.clip(k, 0, 1) * (c.n[:, 1] > .2) * .9), R, M, H
    return china((230, 226, 214), 1.4).also(f)
def dish(r, blue=(58, 88, 158), n=20): return lathe([(0, 0), (r * .55, 0), (r * .62, .25), (r, r * .13), (r * 1.0, r * .17), (r * .72, r * .09), (r * .6, .3), (0, .3)], rimmed(r, blue), n)
def stack(r=5.0, k=5):
    L = [dish(r).at(0, (k - 1) * .75, 0)]; q = lathe([(r * .55, 0), (r * .62, .25), (r, r * .13), (r, r * .17), (r * .8, r * .12), (r * .5, .4)], china((222, 218, 206), 1.2).also(lambda c, C, R, M, H: (mix(C, (58, 88, 158), step(np.hypot(c.l[:, 0], c.l[:, 2]), r * .93, r * .97) * .85), R, M, H)), 20); L.append(q); return L + [twin(q, 0, i * .75, 0, ry=i * 40) for i in range(1, k - 1)]
def plates(): return [floor()] + stack()
def jar(r, h, paint, lidpaint, knobp=None, n=16):
    b = lathe([(0, 0), (r * .92, 0), (r, h * .05), (r, h * .84), (r * .93, h * .93), (r * .93, h * 1.0), (0, h * 1.0)], paint, n, soft=1); d = lathe([(r * 1.05, h * .985), (r * 1.08, h * 1.02), (r * 1.05, h * 1.09), (r * .6, h * 1.14), (r * .2, h * 1.16), (r * .17, h * 1.2), (r * .27, h * 1.26), (r * .2, h * 1.32), (0, h * 1.34)], lidpaint, n); return [b, d]
def bluejar(r=3.0, h=7.5):
    def f(c, C, R, M, H):
        y = c.l[:, 1] / h; a = np.arctan2(c.l[:, 2], c.l[:, 0]) - math.pi / 2; k = step(np.abs(y - .15), .045, .03) + step(np.abs(y - .82), .045, .03); q = np.hypot(a * r / (r * .72), (y - .48) / .22); k = k + step(np.abs(q - 1), .1, .05); wd = (q < .75) & (np.abs(y - .48) < .055) & (noise(np.stack([a * 9, y * 0, y * 0 + 3], 1), 1) > -.3); return mix(C, (58, 88, 158), np.clip(k + wd, 0, 1) * .92), R, M, H
    return [floor()] + jar(r, h, china((228, 224, 212), 1.4).also(f), china((228, 224, 212), 1.4).also(lambda c, C, R, M, H: (mix(C, (58, 88, 158), step(np.abs(np.hypot(c.l[:, 0], c.l[:, 2]) - r * .8), .2, .1) * .8), R, M, H)))
def cujar(r=3.0, h=7.5): return [floor()] + jar(r, h, CU, CU)
def mug(): return [floor()] + cup(1.0, n=16)

def wallglass():
    w, d = 52.0, 15.0; n = 3; u = w / n; L = [back(), span(.1, 62, 0, w - .1, 98, .8, 0, SAGEIN), span(0, 62, 0, 1, 98, d - 1.2, .1, SAGE), span(w - 1, 62, 0, w, 98, d - 1.2, .1, SAGE)]
    for i in range(4): L.append(span(.5, 62 + i * 11.7, 0, w - .5, 62.9 + i * 11.7, d - 1.6, .15, SAGE))
    for i in range(1, n): L.append(span(i * u - .5, 62.5, 0, i * u + .5, 98, d - 1.4, .1, SAGE))
    first, out = {}, []
    def put(key, make, x, y, z, ry=0):
        if key not in first: ps = make(); first[key] = (ps, x, y, z); out.extend(p.at(x, y, z, ry=ry) for p in ps)
        else: ps, X, Y, Z = first[key]; out.extend(twin(p, x - X, y - Y, z - Z) for p in ps)
    row = [["pl", "m1", "cu", "bj", "pl", "m1", "m2", "pl"], ["bj", "pl", "m2", "m2", "cu", "pl", "bj", "m1"], ["m1", "cu", "pl", "bj", "m2", "pl", "cu", "pl"]]
    for s in range(3):
        for i, k in enumerate(row[s]):
            x = u * (i // 3 if i < 6 else 2) + ((i % 3) + .5) * (u - 1.6) / 3 + .8 if i < 6 else u * 2 + .8 + (i - 6 + .5) * (u - 1.6) / 2; y = 62.9 + s * 11.7
            make = dict(pl=lambda: stack(3.5, 4), m1=lambda: cup(.95, (228, 222, 208), 10), m2=lambda: cup(.95, (122, 156, 166), 10), cu=lambda: jar(2.2, 5.8, CU, CU, n=12), bj=lambda: bluejar(2.3, 6.2)[1:])[k]; put(k, make, x, y, 6.6 + (i * 7 % 3) * .7)
    L += out
    one = None
    for i in range(n):
        a, b = i * u + .25, (i + 1) * u - .25; f = []
        if one is None:
            r = 2.2; f = [span(a, 62.2, d - 1.2, a + r, 97.8, d + .1, .25, SAGE), span(b - r, 62.2, d - 1.2, b, 97.8, d + .1, .25, SAGE), span(a + r - .1, 62.2, d - 1.2, b - r + .1, 62.2 + r, d + .02, .25, SAGE), span(a + r - .1, 97.8 - r, d - 1.2, b - r + .1, 97.8, d + .02, .25, SAGE), span((a + b) / 2 - .35, 64, d - 1.1, (a + b) / 2 + .35, 96, d - .1, .2, SAGE)] + [span(a + 2, y - .35, d - 1.1, b - 2, y + .35, d - .1, .2, SAGE) for y in (74, 86)] + [hinge(a, 68, d), hinge(a, 92, d), knob().at(b - 1.3, 67, d, rx=90)]; one = f; L += f
        else: L += [twin(p, i * u) for p in one]
    return L + crown(w, d, 98, SAGE) + rail(w, d, SAGE)

def sink():
    """x -12 .. 12 (the sink is 22.8 wide)"""
    ch = china((230, 227, 217), 3, .1); L = [floor(), back(), ghost(span(-12, 0, 0, 12, 4.7, 24, .1, BASE2)), ghost(span(-12, 4.6, 0, 12, 24.2, 26.8, .1, BASE2)), span(-12, 24, 0, 12, 38, 5.2, .3, MARB)]
    o = round_poly([(-11.4, 5), (11.4, 5), (11.4, 29.6), (-11.4, 29.6)], 1.6, 3); i_ = [round_poly([(-11.4 + d, 5 + d), (11.4 - d, 5 + d), (11.4 - d, 29.6 - d), (-11.4 + d, 29.6 - d)], rr, 3) for d, rr in ((.35, 1.5), (1.0, 1.4), (1.35, 1.3), (1.5, 1.8), (2.4, 2.2))]
    rings = [(o * 1.0, 24.0), (o, 37.9)] + [(q, y) for q, y in zip(i_, (38.35, 38.4, 38.05, 28.6, 27.2))]; n = len(o); V = np.concatenate([np.column_stack([q[:, 0], np.full(n, y), q[:, 1]]) for q, y in rings]); T = []
    for a in range(len(rings) - 1):
        for j in range(n): x, y = a * n + j, a * n + (j + 1) % n; T += [(x, x + n, y + n), (x, y + n, y)]
    V = np.vstack([V, [0, 26.8, 17.3]]); k = (len(rings) - 1) * n; T += [(k + j, len(V) - 1, k + (j + 1) % n) for j in range(n)]; p = Prim(V, T, ch); p.solid = False; p.crease = 55
    def rust(c, C, R, M, H): d = np.hypot(c.p[:, 0] - .3, c.p[:, 2] - 14); k = step(d + 1.5 * fbm(c.p * .4, 3, 2), 6, 1) * (c.p[:, 1] < 30) * .35; return mix(C, (176, 142, 98), k), R + .1 * k, M, H
    p.paint = ch.also(rust); L.append(p); L.append(lathe([(0, 0), (1.5, 0), (1.6, .15), (1.1, .3), (0, .1)], ST, 12).at(0, 26.9, 17.3))
    for s in (0, 1): L.append(front(-11.4 + s * 11.6, 5.4, -.2 + s * 11.6, 23.8, 26.8, 2.3, BASE.also(hands(-1.8 + s * 3.6, 19, 2.6)), 1.3, .7, 1.3))
    k = knob().at(-1.8, 20.2, 28.1, rx=90); L += [k, twin(k, 3.6)]
    L.append(lathe([(0, 0), (1.7, 0), (1.75, .5), (1.2, 1.0), (.95, 1.8), (.85, 8), (1.15, 8.6), (1.1, 9.4), (0, 9.4)], BR, 14, soft=1).at(0, 38, 2.9)); L.append(sweep([(0, 47, 2.9), (0, 50.4, 3.1), (0, 53, 5.4), (0, 52.9, 9.2), (0, 50.6, 11.2), (0, 48.6, 11.4)], [.8, .78, .75, .75, .78, .9], BR, 10, smooth=4))
    t = lathe([(0, 0), (1.3, 0), (1.3, .5), (.75, 1.1), (.62, 2.4), (.9, 2.8), (0, 3.4)], BR, 12, soft=1).at(-4.6, 38, 2.9); c1 = sweep([(-6.6, 41, 2.9), (-4.6, 41.2, 2.9), (-2.6, 41, 2.9)], [.42, .5, .42], WHITE, 7); c2 = sweep([(-4.6, 41, .9), (-4.6, 41.2, 2.9), (-4.6, 41, 4.9)], [.42, .5, .42], WHITE, 7); L += [t, c1, c2] + [twin(q, 9.2) for q in (t, c1, c2)]; return L

def range_():
    e, e2 = enamel((52, 58, 62), 3, .2, .35, (150, 140, 128)), enamel((68, 75, 79), 3, .18, .35, (150, 140, 128)); L = [floor(), back(), span(-22, 3, 0, 22, 37.2, 29, .5, e, seg=2), span(-21, 0, 2, 21, 3.2, 26, .1, BLACK)]; top_ = rbox((45, 1.5, 30.2), .5, ST, 2).at(0, 37.75, 15.1); L.append(top_)
    glass = enamel((44, 30, 24), 2, .08)
    def glow(c, C, R, M, H): y = c.p[:, 1]; k = step(y, 18, 10) * .45; return mix(C, (150, 78, 34), k), R, M, H
    d = [rbox((20.2, 20.4, 1.6), .55, e2, 2).at(-10.7, 15.1, 29.5), rbox((14.8, 10.4, .3), .12, glass.also(glow)).at(-10.7, 14.8, 30.3)]; f = sweep([(x - 10.7, y + 14.8, 30.35) for x, y in round_poly([(-7.5, -5.3), (7.5, -5.3), (7.5, 5.3), (-7.5, 5.3)], .9, 3)], .38, BR, 6, up=(0, 0, 1), closed=True); h = sweep([(-19.0, 23.2, 30), (-19.0, 23.2, 31.8), (-18.2, 23.2, 32.4), (-3.2, 23.2, 32.4), (-2.4, 23.2, 31.8), (-2.4, 23.2, 30)], .62, BR, 9, caps="flat"); d += [f, h]; L += d + [twin(q, 21.4) for q in d]
    L.append(rbox((43.6, 9.2, 1.8), .6, e2, 2).at(0, 31.1, 29.6))
    def ticks(c, C, R, M, H): x, y = c.l[:, 0], c.l[:, 2]; q = np.hypot(x, y); a = np.degrees(np.arctan2(y, x)); t = (np.abs(a % 30 - 15) < 3.2) & (q > 1.62) & (q < 1.92); return mix(C, (50, 34, 22), t * .9), R, M, H
    kb = [lathe([(0, 0), (2.05, 0), (2.05, .4), (0, .5)], BR.also(ticks), 18), lathe([(1.45, .4), (1.55, .8), (1.4, 2.0), (1.15, 2.4), (.6, 2.45), (0, 2.45)], BLACK, 16), rbox((.4, .5, 2.4), .15, WHITE).at(0, 2.45, 0)]; kb = [q.at(-17.4, 31, 30.4, rx=90) for q in kb]; L += kb
    for i in range(1, 7): L += [twin(q, i * 5.8, 0, 0) for q in kb]
    L.append(sweep([(-21.6, 36.4, 30), (-21.6, 36.4, 32.2), (-20.8, 36.4, 33), (20.8, 36.4, 33), (21.6, 36.4, 32.2), (21.6, 36.4, 30)], .7, BR, 9, caps="flat"))
    bn = [lathe([(0, 0), (3.1, 0), (3.2, .4), (2.6, .8), (2.1, .9), (2.1, 1.0), (0, 1.15)], IR, 14), lathe([(1.2, .9), (1.75, 1.0), (1.7, 1.35), (0, 1.5)], BR, 12)] + [rbox((11, .75, .8), .22, IR).at(0, 1.6, 0, ry=a) for a in (0, 90)]; bn += [sweep([(5.4 * math.cos(a), 1.6, 5.4 * math.sin(a)) for a in np.arange(12) * math.pi / 6], .36, IR, 5, closed=True)]; bn = [q.at(-14, 38.4, 9) for q in bn]; L += bn
    for x in (0, 14, 28):
        for z in (0, 12):
            if x or z: L += [twin(q, x, 0, z) for q in bn]
    # tiles behind it, two colours, chequered; a brass frame
    L.append(span(-22, 38, 0, 22, 72, .4, .0, stone((168, 162, 150), 2, .95, .04, tint=.25)).set(den=.6)); tl = {}
    for r in range(6):
        for c in range(8):
            k = ((r + c) % 2, (r * 5 + c * 3) % 3); x, y = -22 + (c + .5) * 5.5, 39 + (r + .5) * 5.4
            if k not in tl: q = rbox((5.26, 5.16, .5), .17, china((226, 222, 210) if k[0] else (186, 206, 198), 1.4, .12).also(sprig if k == (1, 0) else plainly)); q.seed = 5 + k[1] * 9; tl[k] = (q.at(x, y, .6), x, y); L.append(q)
            else: q, X, Y = tl[k]; L.append(twin(q, x - X, y - Y))
    L.append(sweep([(-19.6, 64, .6), (-19.6, 64, 2.2), (-19, 64, 2.7), (19, 64, 2.7), (19.6, 64, 2.2), (19.6, 64, .6)], .5, BR, 7, caps="flat"))
    for i in range(6):                                          # what hangs there
        x = -15 + i * 6; m = ST if i % 2 else BR; L.append(sweep([(x, 63.9, 3.4), (x, 64.6, 2.7), (x, 63.6, 2.2), (x, 61.5, 2.4), (x, 53, 2.5)], [.22, .26, .26, .34, .4], m, 5, smooth=2))
        if i % 3 == 0: L.append(ball((1.9, 2.4, 1.0), CU, 12, 7).at(x, 50.6, 2.6))
        elif i % 3 == 1: L.append(rbox((3.4, 5.6, .45), .2, ST, 1).at(x, 50.2, 2.5))
        else: L.append(lathe([(0, 0), (2.4, 0), (2.7, .3), (2.7, 1.2), (2.5, 1.25), (2.4, .5), (0, .4)], CU, 16).at(x, 50.6, 2.0, rx=90))
    return L
def plainly(c, C, R, M, H): return C, R, M, H
def sprig(c, C, R, M, H): x, y = c.l[:, 0], c.l[:, 1]; q, a = np.hypot(x, y), np.arctan2(y, x); k = step(np.abs(q - 1.1 * np.abs(np.cos(a * 2)) - .25), .2, .08) * (q < 1.6) + step(np.abs(q - 2.05), .1, .05); return mix(C, (84, 112, 140), np.clip(k, 0, 1) * (c.n[:, 2] > .5) * .75), R, M, H

def hood():
    L = [back(), ghost(rbox((60, 3, 40), 0, None).at(0, 121.5, 20))]
    def smoke(c, C, R, M, H): k = step(fbm(c.p * (.12, .3, .12), 4, 6) + (79 - c.p[:, 1]) * .09 - np.abs(c.p[:, 0]) * .012, .35, .95) * (c.p[:, 1] < 80) * .55; return mix(C, (48, 44, 38), k), R + .15 * k, M, H
    H_ = HOOD.also(smoke); L += [span(-26, 72, 0, 26, 79.2, 33, .5, H_, seg=2), front(-25, 72.5, 25, 78.7, 33, 1.5, H_, .9, .5, 0)]
    L.append(mould(arcs((33.6, 78.9), (34.6, 79.0), ("o", 35.2, 79.4), (35.2, 80.2), ("o", 34.6, 80.6)), -25, 25, CU, 0)); L.append(rbox((55.4, 1.2, 36), .5, H_, 2).at(0, 81.1, 18))

    lv = [(81.6, 24.2, 30.8), (83, 23.8, 30.2), (86, 23.2, 27.8), (90, 22.6, 24.4), (94, 22, 21.6), (98, 21.6, 19.6), (102, 21.2, 18.4), (106, 21, 18)]; V, T = [], []; rr = round_poly([(-1, 0), (1, 0), (1, 1), (-1, 1)], .0001, 1); prof = lambda w, d: np.array([(w, 0), (w, d - 1.4), (w - .1, d - .7), (w - .7, d - .1), (w - 1.4, d), (0, d), (-w + 1.4, d), (-w + .7, d - .1), (-w + .1, d - .7), (-w, d - 1.4), (-w, 0)])
    for y, w, d in lv: V += [(x, y, z) for x, z in prof(w, d)]
    for i in range(len(lv) - 1):
        for j in range(10): a = i * 11 + j; T += [(a, a + 12, a + 1), (a, a + 11, a + 12)]
    b = Prim(V, T, H_); b.solid = False; b.crease = 60; b.l = b.v[:, [1, 0, 2]].copy(); b.e = np.tile([0, 0, .8, .8, 0, 0, 0, .8, .8, 0, 0], len(lv)); a_, b_, c_ = (b.v[b.f[:, i]] for i in range(3)); 
    if ((np.cross(b_ - a_, c_ - a_)) * ((a_ + b_ + c_) / 3 - (0, 95, 8))).sum() < 0: b.f = b.f[:, ::-1]
    L.append(b); L.append(mould(arcs((18, 105.4), (18.6, 105.6), ("i", 19.6, 106.8), (19.8, 107.6), (16, 107.9)), -20.4, 20.4, H_, 0)); L.append(span(-20, 107, 0, 20, 120, 16, .6, H_, seg=2)); L.append(front(-18.6, 109, 18.6, 118.6, 15.9, 1.8, H_, .9, .5, 0))
    for s in (-1, 1):                                             # carved brackets
        o = [(0, 62), (0, 72.2), (23.5, 72.2), (23, 70.6), (18, 69.6), (12, 68.4), (8.4, 66.4), (6.6, 63.8), (4.6, 62)]; o = curve(o[2:] , 3); o = np.vstack([[(0, 62), (0, 72.2)], o]); q = plate(o, 3, .45, H_, 1); q.v = np.column_stack([q.v[:, 2] + s * 24.5, q.v[:, 1], q.v[:, 0]]); 
        q.f = q.f[:, ::-1]; L.append(q)
    st = lathe([(0, 0), (.6, 0), (.45, .3), (0, .45)], BR, 9)
    for x in (-21, -7, 7, 21): L.append(lathe([(0, 0), (.6, 0), (.45, .3), (0, .45)], BR, 9).at(x, 79.8, 35.1, rx=90))
    return L

def table():
    """middle of the top at x = 0, z = 0; 130 x 50, 30 high. The gingham runner lies off the middle, as the game has it."""
    def scars(c, C, R, M, H): k = step(np.abs(fbm(c.p * (.22, 1, .9), 3, 8)), .02, .004) * (c.n[:, 1] > .8) * .4; ring = step(np.abs(np.hypot(c.p[:, 0] - 47, c.p[:, 2] + 17) - 3.2), .3, .1) * .35; return mix(mix(C, (92, 58, 34), k), (226, 198, 156), ring), R + .1 * k, M, H - .02 * k
    L = [floor()]; pl = []
    for i in range(6): q = rbox((129.4, 1.9, 8.16), .4, OAK.also(scars), 2, (4, 1, 1)); q.seed = 3 + i * 11; L.append(q.at(0, 29.05, -20.6 + i * 8.24).set(den=.9))
    for s in (-1, 1): L.append(rbox((2.2, 2.0, 50.4), .6, OAK, 2).at(s * 64.6, 29.0, 0))
    ap = wood((132, 90, 56), 3, .46, .7)
    for z in (-18.4, 18.4): L.append(rbox((112, 4.6, 1.4), .35, ap).at(0, 25.7, z))
    for x in (-56.4, 56.4): L.append(rbox((1.4, 4.6, 36), .35, ap).at(x, 25.7, 0))
    leg = [rbox((5.6, 7.6, 5.6), .6, OAK, 2, grain=1).at(-57, 24.2, -19), lathe([(0, 0), (1.5, 0), (2.4, .9), (2.6, 2.4), (2.3, 3.6), (1.45, 4.4), (1.5, 4.9), (1.9, 7), (2.25, 10), (2.2, 12.6), (1.75, 14.6), (1.6, 15.2), (2.4, 15.7), (2.4, 16.5), (1.6, 17.0), (2.3, 18.0), (2.6, 19.2), (2.2, 20.5), (0, 20.6)], OAK, 16).at(-57, 0, -19)]; L += leg
    for x, z in ((114, 0), (0, 38), (114, 38)): L += [twin(q, x, 0, z) for q in leg]
    chk = lambda l: .5 * (np.sin(l[:, 0] * 2 * math.pi / 7.7) > 0) + .5 * (np.sin(l[:, 1] * 2 * math.pi / 7.33 + 1) > 0)
    lin = cloth((218, 208, 188), 1, (84, 116, 164), 4.6, .95, stripes=chk).also(lambda c, C, R, M, H: (mix(C, (84, 116, 164), step(np.abs(c.l[:, 1] - 11.8), 10.9, 11.1) * .9), R, M, H))
    def fn(u, v): x = (u - .5) * 103; z = (.5 - v) * 23.6; w = .16 * np.exp(-((x - 21 - z * .5) / 2.2) ** 2) + .13 * np.exp(-((x + 31 + z * .9) / 1.8) ** 2) + .05 * noise(np.stack([x * .15, z * .2, x * 0], 1), 3); e = np.minimum(np.minimum(u, 1 - u) * 103, np.minimum(v, 1 - v) * 23.6); return np.stack([x + 2 + .25 * np.sin(z * .4), 30.08 + .13 * step(e, 0, .5) + w, z + .3 * np.sin(x * .13)], 1)
    L.append(sheet(fn, 34, 8, lin, 0, (103, 23.6)).set(den=1.05)); return L

def chair():
    """faces +z"""
    w = wood((122, 82, 54), 2.2, .4, .9); L = [floor()]
    for s in (-1, 1):
        for z0, z1 in ((9.5, 8), (-10.5, -8.5)): a, b = np.array((s * 10.5, 0, z0)), np.array((s * 9, 20.4, z1)); t = np.array([0, .04, .1, .16, .34, .42, .46, .7, .9, 1]); r = [.8, .95, .95, 1.05, 1.35, .95, 1.25, 1.4, 1.1, 1.0]; q = sweep([tuple(a + (b - a) * k) for k in t], r, w, 9, up=(0, 0, 1), caps="flat"); L.append(q)
        L.append(sweep([(s * 10, 8, -9.4), (s * 10, 8, 0), (s * 10, 8, 8.8)], [.5, .8, .5], w, 7, smooth=2))
        L.append(sweep([(s * 10.8, 20.6, -9.4), (s * 11.1, 30, -10.2), (s * 11.4, 39, -11.2), (s * 11.4, 46.4, -12)], [1.25, 1.0, 1.1, 1.3], w, 9, up=(0, 0, 1), smooth=3))
    L.append(sweep([(-10, 8, 0), (0, 8, 0), (10, 8, 0)], [.5, .85, .5], w, 7, smooth=2))
    st = rbox((24, 2.1, 22), .8, w, 2, (6, 1, 6)); q = st.v; k = q[:, 1] > .3; q[:, 1] -= k * .5 * (1 - (q[:, 0] / 12) ** 2).clip(0) * (1 - (q[:, 2] / 11) ** 2).clip(0); q[:, 0] *= 1 - .05 * (q[:, 2] < -6); L.append(st.at(0, 21, 0))
    lin = cloth((206, 192, 158), 1, (166, 118, 82), 4, .95, stripes=lambda l: step(np.abs(np.abs(l[:, 0]) % 5 - 2.5), .6, .4) * .8); cu = rbox((21, 2.2, 19), 1.0, lin, 2, (8, 1, 8)); c = cu.v; u, v = np.abs(c[:, 0] / 10.5).clip(0, 1), np.abs(c[:, 2] / 9.5).clip(0, 1); c[:, 1] += (c[:, 1] > 0) * (1.3 * (1 - u ** 2.4) * (1 - v ** 2.4) - .7 * np.exp(-(c[:, 0] ** 2 + c[:, 2] ** 2) / 3)); c[:, 0] *= 1 - .05 * (1 - v ** 2); cu.l = cu.v.copy(); L.append(cu.at(0, 23, .4)); L.append(ball((.6, .35, .6), lin, 8, 5).at(0, 24.75, .4))
    sec = [(math.cos(a) * .72, math.sin(a) * 1.5) for a in np.arange(10) * math.pi / 5]; L.append(sweep([(-11.8, 45.6, -12), (-7, 48.2, -12.7), (0, 49.2, -13.1), (7, 48.2, -12.7), (11.8, 45.6, -12)], [.8, 1.0, 1.12, 1.0, .8], w, up=(0, 1, 0), smooth=4, section=sec)); L.append(sweep([(-11, 25.6, -10.2), (0, 26.0, -10.6), (11, 25.6, -10.2)], .75, w, 7, smooth=2)); return L

def dresser():
    """x 0 .. 35"""
    w = 35.0; L = [floor(), back(), span(0, 0, 0, w, 34.2, 20, .3, SAGE)]; tp = rbox((37, 1.7, 21.6), .6, OAK, 2, (2, 1, 1)).at(w / 2, 34.85, 10.8); L.append(tp); L.append(mould(arcs((20, 3.8), ("i", 21, 2.8), (21.1, .0)), 0, w, SAGE2, 0))
    d1, d2, k1, k2 = front(.6, 4.4, 17.3, 23.2, 20, 2.5, SAGE.also(hands(15.6, 14.4, 2.4)), 1.2, .7, 1.4), front(.6, 24, 17.3, 33.4, 20, 1.8, SAGE.also(hands(9, 27, 3)), 1.2, .6, .8), knob().at(15.8, 16, 21.2, rx=90), knob().at(9, 28.8, 20.8, rx=90); L += [d1, d2, k1, k2, twin(d1, 17.1), twin(d2, 17.1), twin(k1, 3.4), twin(k2, 17.1)]
    L.append(span(.1, 35.6, 0, w - .1, 88, .8, 0, SAGEIN))
    side = [(0, 35.6), (10.6, 35.6), (11.6, 37.5), (11, 40), (8.6, 43), (9.6, 48), (10, 52), (10, 88), (0, 88)]; so = np.vstack([side[:1], curve(side[1:7], 3), side[7:]]); q = plate(so, 1.3, .2, SAGE, 1); q.v = np.column_stack([q.v[:, 2] + .65, q.v[:, 1], q.v[:, 0]]); q.f = q.f[:, ::-1]; q.l = q.v[:, [1, 0, 2]].copy(); L += [q, twin(q, w - 1.3)]
    pl, mg = [dish(3.9, n=18), dish(3.9, (108, 148, 130), 18)], [cup(.8, (228, 222, 208), 9), cup(.8, (222, 178, 90), 9)]; F0 = {}
    for i, y in enumerate((49, 62, 75)):
        L.append(span(.6, y, 0, w - .6, y + 1, 10, .25, SAGE)); L.append(rod((1, y + 3.4, 5.6), (w - 1, y + 3.4, 5.6), .28, OAK, 6))
        for j in range(4):
            x = 5.4 + j * 8.1; c = (i + 1 + j) % 2
            if ("p", c) not in F0: F0["p", c] = (pl[c].at(x, y + 4.9, 2.0, rx=78), x, y); L.append(pl[c].set(den=1.7))
            else: a, X, Y = F0["p", c]; L.append(twin(a, x - X, y - Y))
            if i < 2:
                c = j % 2; hk = "h"
                if ("m", c) not in F0: F0["m", c] = ([q.at(x + 1.4, y - 5.4, 8, ry=0) for q in mg[c]], x, y); L += mg[c]
                else: a, X, Y = F0["m", c]; L += [twin(q, x - X, y - Y) for q in a]
                L.append(sweep([(x + 4.0, y, 8), (x + 4.4, y - 1.2, 8), (x + 3.8, y - 2.4, 8), (x + 3.3, y - 1.8, 8)], .2, BR, 4, smooth=2))
    L.append(mould(arcs((10, 86.6), (10.6, 87), ("i", 12, 88.8), (12.2, 89.6), ("o", 13.4, 90.6), (13.4, 91.4), (10, 91.4)), 0, w, SAGE, 0)); L.append(span(-.5, 90.4, 0, w + .5, 91.4, 11, .05, SAGE)); L.append(span(0, 87.6, 0, w, 90, 10.4, .1, SAGE)); return L

def pendant():
    """the lamp hangs from y = 32; the shade's rim at y = .6"""
    out = [(9.8, .3), (9.9, .7), (9.7, 1.1), (9.2, 2.6), (7.9, 5.2), (5.8, 7.4), (3.4, 8.8), (2.0, 9.4)]; inn = [(9.55, .4), (9.0, 2.4), (7.6, 4.9), (5.6, 7.0), (3.2, 8.3), (0, 8.6)]; L = [lathe(out, CU, 32), lathe(inn[::-1], enamel((236, 226, 200), 2, .3), 28)]; L[1].solid = L[0].solid = False
    q = L[1]; a, b, c = (q.v[q.f[:, i]] for i in range(3)); q.f = q.f if (np.cross(b - a, c - a)[:, 1]).sum() < 0 else q.f[:, ::-1]
    L.append(torus(9.75, .32, BR, 32, 6).at(0, .55, 0)); L.append(lathe([(2.1, 9.2), (2.2, 9.6), (1.8, 10.6), (1.0, 11.6), (.42, 12.4), (.42, 24.6), (.9, 25.2), (2.6, 25.5), (2.7, 26.1), (1.4, 26.8), (.42, 27.4), (.42, 32), (0, 32)], BR, 14)); return L

def pot():
    """r 5, h 6 and the lid"""
    L = [floor(), lathe([(0, 0), (4.6, 0), (5, .4), (5, 5.4), (5.35, 5.7), (5.3, 6.05), (4.9, 6.1)], CU, 24), lathe([(5.1, 6.0), (5.15, 6.3), (4.7, 6.55), (3.2, 7.1), (1.2, 7.4), (.5, 7.5), (.45, 8.0), (.95, 8.5), (.85, 9.2), (0, 9.5)], CU.also(lambda c, C, R, M, H: (C, R, M, H)), 24)]; L[1].solid = False
    def hammer(c, C, R, M, H): h = cells(np.stack([np.arctan2(c.l[:, 2], c.l[:, 0]) * 5, c.l[:, 1], c.l[:, 1] * 0], 1) * 1.1, 2); return C * (.94 + .12 * h)[:, None], R, M, H + .05 * h
    L[1].paint = CU.also(hammer); h = sweep([(4.9, 4.6, -1.7), (6.3, 4.8, -1.9), (6.9, 4.8, 0), (6.3, 4.8, 1.9), (4.9, 4.6, 1.7)], .42, BR, 7, smooth=3); L += [h, twin(h, ry=180)]; return L
def pan():
    """hangs by its handle from the origin; r 7, handle 9, its back to the wall"""
    y = -16.0; L = [wall(-40, -60, -3, 40, 20, -.6)]; b = lathe([(0, .1), (6.3, .0), (6.9, -.3), (7.2, -2.4), (7.35, -2.6), (7.3, -2.8), (7.0, -2.7), (6.6, -.75), (0, -.5)][::-1], CU, 26); b.at(0, y, -.1, rx=-90); 
    b.solid = False; L.append(b); sec = [(math.cos(a) * 1.0, math.sin(a) * .42) for a in np.arange(8) * math.pi / 4]; L.append(sweep([(0, y + 6.8, 1.9), (0, y + 8.6, 2.5), (0, y + 12, 1.7), (0, y + 14.4, .9), (0, -.9, .6)], [.95, .62, .55, .7, .55], BR, up=(0, 0, 1), smooth=3, section=sec))
    q = torus(1.0, .28, BR, 12, 5).at(0, 0, .5, rx=90); L.append(q)
    for x in (-.5, .5): L.append(ball((.28, .28, .22), BR, 6, 4).at(x, y + 7.2, 2.6))
    return L
def fine(fn, k):
    def f():
        L = fn()
        for p in L: p.set(den=p.den * k)
        return L
    return f
THINGS = dict(drawers=drawers, doors=doors, opendoor=opendoor, top=top, tiles=tiles, wallsolid=wallsolid, wallglass=wallglass, sink=fine(sink, 1.1), range=range_, hood=fine(hood, .8), table=fine(table, .85), chair=chair, dresser=dresser, pendant=pendant, pot=fine(pot, 1.9), pan=fine(pan, 2.6), plates=fine(plates, 2.6), mug=fine(mug, 2.6), bluejar=fine(bluejar, 2.6), cujar=fine(cujar, 2.6))
