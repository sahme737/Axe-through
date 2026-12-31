"""More of the table: jam jar's lid, deck chair with its cork, music box (case, lid, crank, doll), cage, candle.
Frames: client/Story/Props.luau (Jar), Living.luau, Epilogue.luau."""
from geo import *
from paint import *
SIZE, REACH = 1024, 2.4
BR, BRD = metal((206, 158, 78), .28, .7, .7), metal((142, 102, 50), .4, .7, .9)

def jar():
    high, L = 11.5, []
    prof = [(0, high), (5.2, high)]; rib = []
    for i in range(3): y = high + .2 + i * .36; rib += [(5.36, y), (5.3, y + .18)]
    L.append(lathe(prof + rib + [(5.34, high + 1.2), (5.2, high + 1.42), (0, high + 1.46)], BR, 40, soft=1)); L[0].v[:, 1] -= .02
    def check(c, C, R, M, H):                                       # red gingham, woven, washed
        x, z = c.p[:, 0], c.p[:, 2]; r = np.hypot(x, z); a = np.arctan2(z, x); under = c.p[:, 1] < high + 1.3; k = np.where(under, 5.6 / np.maximum(r, .1), 1); g = 1.02
        u, v = np.where(under, a * 5.4, x), np.where(under, c.p[:, 1] * 1.1, z); f = lambda t: (np.sin(t * math.pi / g) > 0) * 1.; w = (f(u) + f(v)) / 2; return mix(C, np.array((156, 34, 34), F) * (.94 + .12 * noise(c.p * 6, 3))[:, None], w * .96), R, M, H
    m = cloth((232, 222, 204), .35, None, 5).also(check)
    def fn(u, v):
        a = u * 2 * math.pi; r = v * 7.35; top = 5.3; wave = np.sin(a * 11) * .5 + np.sin(a * 7 + 1) * .3; out = np.clip(r - top, 0, 3); R = np.minimum(r, top) + out * (.36 + .16 * wave); y = high + 1.62 - out * .86 - .06 * np.clip(r / top, 0, 1) ** 6 + .05 * wave * np.clip(r / top, 0, 1) ** 3 + out ** 2 * .03 * wave; return np.stack([R * np.cos(a), y, R * np.sin(a)], 1)
    s = sheet(fn, 56, 12, m, .07); 
    s.v[:, :], f = s.v, s.f; s = Prim(s.v, s.f, m); s.solid = False; s.f = weld_keep(s); L.append(s.set(den=1.1, crease=70))
    tw = cloth((196, 158, 104), .2, (150, 112, 70), 6); a = np.linspace(0, 2 * math.pi, 40, endpoint=False); L.append(sweep([(5.52 * math.cos(t), high + 1.02 + .05 * math.sin(3 * t), 5.52 * math.sin(t)) for t in a], .13, tw, 6, closed=True))
    for s_ in (-1, 1): L.append(sweep([(0, high + 1.0, 5.6), (s_ * .6, high + 1.35, 5.95), (s_ * 1.25, high + 1.0, 6.1), (s_ * .7, high + .7, 6.0), (0, high + .98, 5.75)], .1, tw, 5, smooth=3)); L.append(sweep([(0, high + .98, 5.7), (s_ * .5, high + .3, 6.05), (s_ * .75, high - .7, 6.15)], .09, tw, 5, smooth=3))
    L.append(ball(.2, tw, 8, 6).at(0, high + 1, 5.75)); return L

def weld_keep(s):
    k = np.round(s.v / 1e-5).astype(np.int64); _, i, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); f = i[inv.ravel()][s.f]; return f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]

def deckchair():
    p, red = wood((204, 160, 104), .28, .55, .3), enamel((128, 26, 30), .3, .5, .8, (150, 90, 60)); L = []
    a = sweep([(1.5, .1, -2.4), (1.5, 4.4, 2.6)], .17, p, 8); b = sweep([(1.72, .1, 2), (1.72, 2.6, -1.2)], .16, p, 8); h = ball((.27, .27, .34), red, 12, 8).at(1.5, 4.5, 2.7)
    for q in (a, b, h): L += [q, twin(q, x=-3.0 if q is not b else -3.44)]
    for y, z, w in ((.42, -2.02, 1.5), (4.12, 2.28, 1.5), (.5, 1.5, 1.72)): L.append(sweep([(-w, y, z), (w, y, z)], .13, p, 7))
    L += [lathe([(0, 0), (.1, 0), (.1, .06), (0, .08)], BR, 8).at(s * 1.86, 1.42, .32, rz=-90 * s) for s in (-1, 1)]
    red_, cream = (176, 50, 42), (228, 214, 184); st = cloth(cream, .16, red_, 5, .95, stripes=lambda l: step(np.sin(l[:, 0] * 2 * math.pi * 1.72 + math.pi / 2), -.12, .12))
    def fn(u, v):
        x = (u - .5) * 2.75; k = v; y = 4.18 - 3.72 * k - np.sin(k * math.pi) ** 1.1 * (.95 + .16 * (1 - (2 * u - 1) ** 2)); z = 2.32 - 4.34 * k; curl = np.where(k < .03, .16, 0) + np.where(k > .97, .16, 0); return np.stack([x * (1 - .05 * np.sin(k * math.pi)), y + curl + .03 * np.sin(x * 2 + k * 9), z], 1)
    L.append(sheet(fn, 10, 22, st, .07, (2.75, 6)).set(den=1.5))
    ck = stone((188, 138, 90), .16, .9, .08, tint=.2); L.append(lathe([(0, 0), (.86, 0), (.92, .5), (.95, 1.7), (.9, 1.8), (0, 1.8)], ck, 18, soft=1).at(-3.4, 0, -1.2))
    stl = metal((190, 192, 194), .28, .4, .6); 
    def dimple(c, C, R, M, H): u, v = np.arctan2(c.p[:, 0] + 3.4, c.p[:, 2] + 1.2) * 4.4, c.p[:, 1] * 7.2; d = np.hypot((u + (np.floor(v) % 2) * .5) % 1 - .5, v % 1 - .5); on = (c.p[:, 1] > 2.25) & (c.p[:, 1] < 2.72); return C * (1 - .4 * on * step(d, .3, .18))[:, None], R, M, H - .05 * on * step(d, .36, .12)
    L.append(lathe([(0, 1.8), (.6, 1.8), (.64, 1.86), (.6, 1.95), (.55, 2.76), (.6, 2.84), (.52, 2.88), (.48, 2.6), (0, 2.6)], stl.also(dimple), 20).at(-3.4, 0, -1.2).set(den=1.4))
    return L

def lacquer():
    base = wood((88, 34, 44), .5, .2, .7)
    def inlay(c, C, R, M, H):
        x, y, z = c.p.T; top = c.n[:, 1] > .8; f, s = np.abs(c.n[:, 2]) > .8, np.abs(c.n[:, 0]) > .8; u, v, w, h = np.where(top, x, np.where(f, x, z)), np.where(top, z - 2, y - (1.4 if y.max() > 1.2 else .3)), np.where(s, 2.0, 2.7), np.where(top, 2.0, 1.2); q = np.maximum(np.abs(u) - (w - .34), np.abs(v) - (h - .3)); g = step(np.abs(q), .05, .03) + step(np.abs(q + .14), .025, .012)
        r = np.hypot(u, v); a = np.arctan2(v, u); star = (r < .34 + .3 * np.abs(np.cos(a * 4)) ** 2.4) & (r > .16) & top; vine = f & (np.abs(v - .32 * np.sin(u * 3.2)) < .035) & (np.abs(u) < 2.1) | f & (np.hypot((u * 1.02 + .49) % .98 - .49, v + .32 * np.sign(np.sin(u * 3.2)) * .25) < .1) & (np.abs(u) < 2.1)
        g = np.clip(g + star + vine, 0, 1) * step(fbm(c.p * 2, 3, 4), -.5, -.3); return mix(C, (206, 162, 84), g), np.where(g > .4, .3, R), np.where(g > .4, .85, M), H
    return base.also(inlay)

def musicbox():
    m = lacquer(); L = [rbox((5.4, 2.34, 4), .2, m, 2).at(0, 1.4, 0).set(den=1.2)]; L.append(rbox((5.7, .3, 4.3), .13, wood((60, 24, 32), .5, .24)).at(0, .4, 0))
    o = round_poly([(-2.8, -2.1), (2.8, -2.1), (2.8, 2.1), (-2.8, 2.1)], .4, 3); L.append(sweep([(x, 2.6, z) for x, z in o], .13, BR, 7, closed=True))
    vel = velvet((62, 30, 74), .3); L.append(sheet(lambda u, v: np.stack([(u - .5) * 5.2, 2.66 + .12 * np.sin(u * math.pi) ** .4 * np.sin(v * math.pi) ** .4 - .1, (v - .5) * 3.8], 1), 8, 8, vel, 0, (5, 4))); L[-1].f = L[-1].f if (np.cross(*(L[-1].v[L[-1].f[0]][[1, 2]] - L[-1].v[L[-1].f[0]][0]))[1] > 0) else L[-1].f[:, ::-1]
    L.append(lathe([(0, 2.7), (.6, 2.7), (.62, 2.78), (.5, 2.82), (0, 2.82)], BR, 20))
    f = lathe([(0, -.05), (.24, 0), (.36, .16), (.3, .34), (.16, .42), (.2, .5), (0, .5)], BR, 12); first = f.copy().at(2.4, 0, 1.7); L.append(first); L += [twin(first, *d) for d in ((-4.8, 0, 0), (0, 0, -3.4), (-4.8, 0, -3.4))]
    k = lathe([(0, 0), (.2, 0), (.22, .05), (.1, .1), (0, .1)], BR, 12); 
    L.append(lathe([(0, 0), (.42, 0), (.46, .06), (.34, .12), (0, .12)], BR, 16).at(2.68, 1.4, 0, rz=-90)); esc = plate(round_poly([(-.35, -.45), (.35, -.45), (.45, .1), (0, .5), (-.45, .1)], .12, 2), .1, .04, BR, 1); L.append(esc.at(0, 2.2, 2.03)); L.append(ball((.07, .11, .05), enamel((20, 14, 14), .4), 8, 6).at(0, 2.16, 2.08)); return L

def lid():
    L = [rbox((5.4, .5, 4), .2, lacquer(), 2).at(0, .27, 2)]; gl = enamel((34, 44, 66), .5, .06); L.append(rbox((4.3, .08, 2.9), .03, gl).at(0, 0, 2)); o = round_poly([(-2.2, -1.5), (2.2, -1.5), (2.2, 1.5), (-2.2, 1.5)], .3, 3); L.append(sweep([(x, 0, z + 2) for x, z in o], .09, BR, 6, closed=True))
    for s in (-1, 1): L.append(sweep([(s * 1.7 - .35, .03, .02), (s * 1.7 + .35, .03, .02)], .1, BRD, 8))
    return L

def crank():
    eb = enamel((52, 34, 30), .4, .22); g = lathe([(0, 0), (.12, 0), (.16, .1), (.24, .34), (.26, .56), (.18, .78), (.0, .84)], eb, 20).at(.9, 1.1, 0, rz=-90); return [sweep([(0, 0, 0), (.6, 0, 0), (.86, .06, 0), (.92, .3, 0), (.9, .8, 0), (.9, 1.12, 0)], [.13, .12, .12, .11, .1, .13], BR, 10, smooth=4), g, lathe([(0, 0), (.24, 0), (.26, .08), (.16, .14), (0, .14)], BR, 16).at(.05, 0, 0, rz=-90)]

def doll():
    tin, wine = enamel((198, 184, 196), .22, .3, .9, (96, 86, 84)), velvet((126, 38, 74), .2); L = []
    def rouge(c, C, R, M, H): x, y, z = c.p.T; f = z < 0; k = sum(step(np.hypot(x - s * .13, y - 2.02), .08, .02) for s in (-1, 1)) * f; mouth = f & (np.hypot(x * .7, y - 1.93) < .03); br = f & (np.abs(y - 2.225 - .02 * np.cos(x * 20)) < .012) & (np.abs(np.abs(x) - .09) < .05); C = mix(C, (206, 104, 104), k * .5); return mix(C, (120, 26, 34), (mouth | br) * 1.), R, M, H
    L.append(ball((.225, .275, .225), tin.also(rouge), 18, 12).at(0, 2.1, 0).set(den=2)); hair = enamel((44, 30, 36), .3, .3); h = ball((.25, .27, .25), hair, 16, 10); h.v[:, 1] += .0; h.drop(lambda q: (q[:, 2] < -.02) & (q[:, 1] < .12)); h.solid = False; L.append(h.at(0, 2.17, .02)); L.append(ball((.13, .11, .13), hair, 12, 8).at(0, 2.48, .08)); L.append(sweep([(.13 * math.cos(t), 2.42, .08 + .13 * math.sin(t)) for t in np.arange(12) * math.pi / 6], .025, metal((214, 170, 80), .3, .2), 5, closed=True))
    L.append(lathe([(0, 1.12), (.17, 1.14), (.13, 1.3), (.19, 1.55), (.2, 1.68), (.1, 1.76), (.07, 1.95), (0, 1.95)], wine, 16)); L[-1].map(lambda v: v * (1, 1, .82))
    def tutu(u, v): a = u * 2 * math.pi; r = .12 + v * .86; y = 1.2 - .07 * v + .09 * v * np.sin(a * 10) - .16 * v * v; return np.stack([r * np.cos(a), y, r * np.sin(a)], 1)
    for k, sc in ((0, 1), (.06, .8)): s = sheet(tutu, 60, 3, cloth((152, 52, 88), .12, (204, 120, 146), 6), .0); q = s.copy(); q.f = q.f[:, ::-1]; q.v[:, 1] -= .008; q.src = s; q.solid = False; L += [x.map(lambda v: v * (sc, 1, sc) + (0, k, 0)).set(solid=False) for x in (s, q)]
    leg = [sweep([(0, 0, 0), (0, .3, 0), (0, .62, .01), (0, 1.15, 0)], [.035, .075, .06, .1], tin, 8, smooth=3), sweep([(0, 1.05, 0), (.32, .92, .16), (.5, .7, .28), (.2, .52, .1), (.06, .5, .02)], [.1, .08, .065, .055, .03], tin, 8, smooth=3)]; arm = sweep([(.17, 1.68, 0), (.44, 1.92, -.06), (.56, 2.2, -.1), (.38, 2.56, -.08), (.12, 2.76, -.05)], [.055, .05, .045, .04, .03], tin, 7, smooth=3); return [*L, *leg, arm, twin(arm, flip=0)]

def cage():
    iron = metal((74, 68, 66), .42, .8, .7, (72, 46, 34)); fl = stone((70, 62, 58), .6, .8, .05); L = []; n = 20
    L.append(lathe([(0, 0), (6.35, 0), (6.5, .12), (6.5, .95), (6.62, 1.05), (6.62, 1.3), (6.45, 1.36), (6.25, 1.42), (0, 1.5)], iron, 40, soft=1).set(den=.8)); L.append(lathe([(6.3, 1.4), (6.28, 1.46), (0, 1.5)], fl, 40).at(y=.02).set(solid=False))
    bar = sweep([(6.1, 1.2, 0), (6.1, 9.2, 0), (5.95, 9.95, 0), (5.55, 10.9, 0), (4.8, 11.75, 0), (3.8, 12.4, 0), (1.6, 13.25, 0), (.3, 13.6, 0)], .13, iron, 5, up=(0, 0, 1), caps="flat").set(den=1.2); L.append(bar); L += [twin(bar, ry=i * 360 / n) for i in range(1, n)]
    tip = lathe([(0, 0), (.22, 0), (.26, .1), (.15, .2), (.13, .3), (0, .3)], iron, 8).at(6.1, 1.4, 0); L.append(tip); L += [twin(tip, ry=i * 360 / n) for i in range(1, n)]
    for y, r in ((3, 6.1), (9.4, 6.08), (12.4, 3.8)): 
        a = np.arange(40) * math.pi / 20; L.append(sweep([(r * math.cos(t), y, r * math.sin(t)) for t in a], 1, iron, 4, closed=True, section=[(.17, .11), (-.17, .11), (-.17, -.11), (.17, -.11)]))
    L.append(lathe([(0, 13.3), (.75, 13.4), (.6, 13.75), (.3, 13.9), (.45, 14.2), (.3, 14.6), (0, 14.65)], iron, 16, soft=1)); L.append(torus(.62, .12, iron, 18, 6).at(0, 15.1, 0, rx=90)); L.append(rbox((1.5, 1.9, .55), .2, BR, 2).at(6.3, 6.1, 0, ry=90)); L.append(sweep([(6.3, 6.9, -.42), (6.3, 7.6, -.4), (6.3, 7.95, 0), (6.3, 7.6, .4), (6.3, 6.9, .42)], .13, iron, 7, smooth=3)); return L

def candle():
    w = wax(); L = [lathe([(0, 0), (3.3, 0), (3.5, .12), (3.45, .34), (3.0, .3), (2.2, .42), (1.9, .62), (1.95, 1.0), (1.72, 1.15), (1.78, 2.0), (1.95, 2.08), (1.9, 2.2), (0, 2.2)], BR, 36, soft=1)]; L.append(sweep([(3.2, .35, 0), (4.1, .7, 0), (4.6, 1.5, 0), (4.0, 2.1, 0), (3.1, 1.7, 0), (2.9, .9, 0)], .2, BR, 8, up=(0, 0, 1), smooth=4))
    b = lathe([(1.5, 1.6), (1.52, 2.4), (1.46, 4), (1.5, 5.6), (1.46, 6.1), (1.3, 6.32), (1.05, 6.2), (.5, 5.95), (0, 5.9)], w, 28, soft=2); a = np.arctan2(b.v[:, 2], b.v[:, 0]); up = np.clip((b.v[:, 1] - 5.4) / .8, 0, 1); b.v[:, 1] += up * (.16 * np.sin(a * 2 + 1) + .1 * np.sin(a * 3)); b.v[:, [0, 2]] *= (1 + .025 * noise(b.v * .8, 3))[:, None]; L.append(b)
    for t, d, r in ((.2, 3, .3), (1.0, 1.4, .24), (1.7, 5, .3), (2.9, 2.2, .26), (4.4, 4, .3), (5.4, 1.7, .22)):
        lo = 6.15 - d * .8; q = [(1.3, 6.24, r * .8), (1.52, 6.0, r), (1.56, (6 + lo) / 2, r * .72), (1.58, lo + .3, r * .85), (1.58, lo, r * 1.15)]; L.append(sweep([(math.cos(t) * x, y, math.sin(t) * x) for x, y, _ in q], [z for *_, z in q], w, 7, smooth=3))
    L.append(lathe([(0, 2.1), (2.3, 2.12), (2.4, 2.2), (1.9, 2.5), (1.5, 2.8)], w, 24)); L[-1].v[:, [0, 2]] *= (1 + .12 * noise(L[-1].v * 1.2, 9))[:, None]; L.append(sweep([(0, 5.7, 0), (.02, 6.4, 0), (.14, 7.0, .03)], [.1, .09, .06], enamel((40, 32, 28), .3, .9), 6, smooth=2)); return L

THINGS = dict(jar=jar, deckchair=deckchair, musicbox=musicbox, lid=lid, crank=crank, doll=doll, cage=cage, candle=candle)
