"""The fort of a team (ToyModel "base"): a biscuit tin on a book, between cotton reels, one mesh for every piece that leans or falls by
itself. Same places and sizes as its parts. What wears the team's colour is left bare in the picture (tint): shade only, the colour comes
from the game. Badges, plasters, soot, bites, bunting and crumbs stay parts: they differ by team or come with the damage."""
from geo import *
from paint import *
from cast import tin as lacquer, cbox
SIZE, REACH, OUT, METAL, RAYS = 1024, 5, 60, True, 96
TOP, N = 3.8, (150, 150, 150)
SLOT = dict(book="TeamDark", tin="Team", lid="Team", flag="Team", reelL="Team", thimble="Team", gate="Team")
GOLD, STEEL = metal((206, 158, 70), .28, .5, .6), metal((186, 190, 196), .26, .4, .45)
CREAM, YELLOW, TEAL, ORANGE, PURPLE, PINK, GREEN, SKY, CHERRY = (222, 206, 170), (214, 164, 58), (44, 122, 122), (206, 112, 48), (112, 78, 134), (196, 104, 122), (84, 134, 74), (92, 146, 176), (170, 52, 58)
OAK = wood((178, 128, 78), .4, .5, .8)
def tint(p): p.tint = N[0]; return p
def toy(c): return painted(c, .4, .38, .9, (186, 146, 98))

def crumbly(rgb, s=1):
    a = np.asarray(rgb, float)
    def f(c):
        l = c.l / s; t = fbm(l * .9, 4, 5); k = cells(l * 1.6); C = mix(a * .74, a * 1.16, t * .7 + .5); C = mix(C, a * .55, step(k, .1, 0) * .35); C = mix(C, a * 1.2 + 12, c.e * .3) * (1 - .4 * step(c.ao, .7, .25))[:, None]; return C, .88, 0, (.05 * t - .05 * step(k, .12, 0)) * s
    return Paint(f)
def thread(rgb):
    a = np.asarray(rgb, float)
    def f(c):
        w = c.l[:, 1] * 3.1 + .06 * c.l[:, 0]; r = np.sin(w * 6.283); fib = noise(np.stack([c.l[:, 0] * 14, c.l[:, 1] * 6, c.l[:, 2]], 1), 3); C = col(a, len(w)) * (.9 + .13 * r + .07 * fib + .07 * fbm(c.l * .6, 3, 2))[:, None]; C = C * (1 - .4 * step(c.ao, .7, .25))[:, None]; return C, .8, 0, .05 * r
    return Paint(f)
BISCUIT, CHOC, SUGAR = crumbly((196, 142, 80)), crumbly((92, 58, 38), .8), crumbly((228, 218, 196), .5)
INK = china((40, 37, 42))

def pencil(c, a, b, d, rubber=False):
    a, b = np.array(a, float), np.array(b, float); u = (b - a) / np.linalg.norm(b - a); out = [sweep([a, b], d / 2, lacquer(c, .5, .3, 1, (196, 156, 104)), 6, caps="flat").set(crease=30)]
    if rubber: return out + [sweep([b - u * d * .2, b + u * d * .7], d * .56, GOLD, 10, caps="flat"), sweep([b + u * d * .7, b + u * d * 1.35], [d * .5, d * .44], wax((206, 116, 112)), 10)]
    return out + [sweep([b - u * .02, b + u * d * 1.05], [d * .5, d * .2], OAK, 8, caps="flat").set(crease=70), sweep([b + u * d * 1.05, b + u * d * 1.6], [d * .2, d * .03], INK, 6, caps="flat").set(crease=80)]
def reel(c, x, y, z, d, h, bare=False):
    r, k = d / 2, h * .13; rim = [(r * .3, 0), (r * .96, 0), (r, k * .3), (r, k * .7), (r * .9, k), (r * .3, k)]; w = wood((186, 138, 86), .4, .45, .7)
    lo = lathe(rim, w, 26).at(x, y, z); hi = lathe([(a, k - b) for a, b in rim[::-1]], w, 26).at(x, y + h - k, z); a = r * .76
    core = lathe([(a * .99, k * .8), (a * 1.05, h * .3), (a * 1.08, h * .5), (a * 1.05, h * .7), (a * .99, h - k * .8)], thread(N if bare else c), 26).at(x, y, z); hole = lathe([(0, 0), (r * .16, 0)], INK, 12).at(x, y + h + .02, z).set(solid=False)
    hole.f = hole.f[:, ::-1] if np.cross(hole.v[hole.f[0, 1]] - hole.v[hole.f[0, 0]], hole.v[hole.f[0, 2]] - hole.v[hole.f[0, 0]])[1] < 0 else hole.f; return [lo, hi, tint(core) if bare else core, hole]
def star(r, k=.45, n=5): return [(math.sin(i * math.pi / n) * r * (1 if i % 2 == 0 else k), math.cos(i * math.pi / n) * r * (1 if i % 2 == 0 else k)) for i in range(2 * n)]
def ring(r, n=14): return [(math.cos(i * 2 * math.pi / n) * r, math.sin(i * 2 * math.pi / n) * r) for i in range(n)]
def cube(c, s, x, y, z, ry, shape):
    """a wooden block: painted sides, a cream field front and back with a shape on it"""
    P = [rbox((s, s, s), s * .09, toy(c), seg=2)]
    for f in (0, 180):
        P.append(plate(round_poly([(-s * .36, -s * .36), (s * .36, -s * .36), (s * .36, s * .36), (-s * .36, s * .36)], s * .08, 1), .16, .05, toy(CREAM), 1, back=False).at(0, 0, s / 2 + .05).at(ry=f))
        P.append(plate(star(s * .27) if shape == "star" else ring(s * .2) if shape == "dot" else [(0, s * .26), (s * .24, -s * .18), (-s * .24, -s * .18)][::-1], .16, .04, toy(c), 1, back=False).at(0, 0, s / 2 + .17).at(ry=f))
    for a in (90, 270): P.append(plate(ring(s * .28), .16, .05, toy(tuple(min(255, v * 1.25 + 20) for v in c)), 1, back=False).at(0, 0, s / 2 + .05).at(ry=a))
    return [p.at(ry=ry).at(x, y, z) for p in P]
def peg(x, y, z, s, coat, hat):
    skin = painted((222, 172, 122), .4, .4, .3)
    return [p.at(x, y, z) for p in (lathe([(s * .3, 0), (s * .42, .02), (s * .43, s * .4), (s * .37, s * .8), (s * .2, s * 1.12)], toy(coat), 14), ball(s * .43, skin, 14, 9).at(0, s * 1.5, 0), lathe([(s * .47, 0), (s * .5, s * .06), (s * .42, s * .12), (s * .4, s * .3), (0, s * .38)], toy(hat), 14).at(0, s * 1.68, 0),
        torus(s * .11, s * .035, GOLD, 10, 4).at(rx=90).at(-s * .16, s * 1.55, -s * .43), torus(s * .11, s * .035, GOLD, 10, 4).at(rx=90).at(s * .16, s * 1.55, -s * .43), lathe([(0, .02), (s * .1, 0)], INK, 8).set(solid=False, whole=True).at(rx=-90).at(-s * .16, s * 1.55, -s * .425), lathe([(0, .02), (s * .1, 0)], INK, 8).set(solid=False, whole=True).at(rx=-90).at(s * .16, s * 1.55, -s * .425), torus(s * .4, s * .05, leather((70, 50, 40)), 14, 4).at(0, s * 1.55, 0))]
def biscuit(r, t, n=18):
    o = []
    for i in range(n * 2): a = i * math.pi / n; q = r * (1 if i % 2 == 0 else .955); o.append((math.cos(a) * q, math.sin(a) * q))
    return plate(o, t, t * .28, BISCUIT, 1)

def book():
    L = leather(N, .5, .9, .5); y1 = TOP - .4; g = [tint(rbox((48.4, .9, 34), .22, L).at(.3, .45, 0)), tint(rbox((48.4, .8, 34), .22, L).at(.3, y1, 0)), rbox((46.6, 2.6, 32.2), .1, paper((224, 208, 172), .5, pages=5)).at(.3, 2, 0)]
    g.append(tint(sweep([(-24.1, 1.9, -17), (-24.1, 1.9, 17)], 1, leather(N, .5, .9, .5), up=(0, 1, 0), caps="flat", section=[(math.cos(t) * 1.9, math.sin(t) * 1.9) for t in np.radians(np.arange(0, 360, 22.5))])))
    for z in (-11, -4, 4, 11): g.append(torus(1.95, .22, GOLD if abs(z) > 5 else leather((90, 70, 56)), 14, 5).at(rx=90).at(-24.1, 1.9, z))
    for x0, z0, x1, z1 in ((-21, -15.2, 23, -15), (-21, 15, 23, 15.2), (-21, -15, -20.8, 15), (22.8, -15, 23, 15)): g.append(span(x0, TOP - .1, z0, x1, TOP + .03, z1, 0, GOLD))
    for z in (-1, 1): g.append(plate([(24.6, z * 17.1), (20.4, z * 17.1), (24.6, z * 12.9)], .9, .1, GOLD, 1).at(rx=90).at(0, TOP - .4, 0))
    doily = [(math.cos(i * math.pi / 20) * (14.5 if i % 2 else 13.8), math.sin(i * math.pi / 20) * (14.5 if i % 2 else 13.8)) for i in range(40)]
    def lace(c, C, R, M, H): r = np.hypot(c.l[:, 0], c.l[:, 1]); a = np.arctan2(c.l[:, 1], c.l[:, 0]); h = step(np.hypot(((a * 20 / math.pi) % 1 - .5) * 2.1, (r - 12.4)), .55, .45) + step(np.hypot(((a * 10 / math.pi) % 1 - .5) * 3, (r - 10.6)), .5, .4); return mix(C, np.array(C) * .42, h.clip(0, 1) * .8), R, M, H
    g.append(plate(doily, .24, .06, paper((232, 224, 204), .5).also(lace), 1, back=False).at(rx=-90).at(0, TOP + .02, 1))
    g.append(sheet(lambda u, v: np.stack([9 + (v - .5) * 1.8 + np.sin(u * 4) * .25, 3.1 - 1.35 * u + .35 * np.sin(u * 5), -16.8 - 4.8 * u], 1), 7, 1, cloth(YELLOW, .3), .1)); return g
def tin():
    r = 9.5; body = tint(lathe([(r - .5, 3.8), (r, 4.3), (r, 6.4), (r + .12, 6.6), (r + .12, 6.9), (r, 7.1), (r, 17.2), (r + .12, 17.4), (r + .12, 17.7), (r, 17.9), (r, 19.8), (r - .6, 19.8), (r - .6, 17.2)], lacquer(N, .8, .28, 1.3, (176, 172, 164), 1), 34).at(0, 0, 4)); g = [body]
    for y, k in ((4.3, .42), (19.5, .36)): g.append(torus(r + .1, k, GOLD, 32, 5).at(0, y, 4))
    for s in (-1, 1):
        g.append(biscuit(3.5, .8).at(ry=90).at(s * 9.5, 12.4, 4))
        for i in range(3): a = i * 2.1 + .5; g.append(ball((.4, .7, .65), CHOC, 8, 6).at(s * 9.85, 12.4 + math.cos(a) * 1.9, 4 + math.sin(a) * 1.9))
        g.append(torus(3.75, .16, GOLD, 24, 5).at(rz=90).at(s * 9.42, 12.4, 4))
    g.append(lathe([(0, 17.3), (r - .55, 17.3)], INK, 24).set(solid=False).at(0, 0, 4)); return g
def biscuits(): return [(biscuit(7.5 - i * .3, .9) if i != 2 else plate(ring(6.9, 24), .9, .25, CHOC, 1)).at(rx=90).at(rz=-math.degrees(.12 * (i - 2))).at(1.5 - i, 17.6 + i, 4 + i * .4) for i in (1, 2, 3)]
def lid():
    r = 10.1; g = [tint(lathe([(r - .7, 19.8), (r, 19.85), (r, 21.9), (r - .35, 22.4), (r - .9, 22.5), (r - 1.2, 22.35), (7.6, 22.75), (4.5, 23.4), (0, 23.72)], lacquer(N, .8, .28, 1.3, (176, 172, 164), 1), 34).at(0, 0, 4)), torus(r + .08, .28, GOLD, 32, 5).at(0, 20, 4), torus(7.2, .14, GOLD, 32, 5).at(0, 22.95, 4)]
    for i in range(8):
        a = i * 45 + 22.5; t = math.radians(a); q = [rbox((2.9, 2.6, 2.3), .3, SUGAR, seg=2)] if i % 2 == 0 else [rbox((3, 2.2, 2.4), .16, lacquer(YELLOW, .5, .25, .6, (236, 206, 130))).at(0, -.2, 0), lathe([(.72, 0), (.72, .4), (.62, .5), (0, .5)], lacquer(YELLOW, .5, .25, .6, (236, 206, 130)), 12).at(0, .88, 0)]; g += [p.at(ry=a).at(math.sin(t) * 8.6, 23.4, 4 + math.cos(t) * 8.6) for p in q]
    return g
def flag():
    g = reel(YELLOW, 0, 23.2, 4, 7, 5.4) + pencil(ORANGE, (0, 27, 4), (0, 38, 4), 1.05)
    def fn(u, v): return np.stack([.4 + u * 10, 31.15 + v * 6.05 - .25 * u * (1 - v), 4 + .32 * u * np.sin(u * 7 + v * .8)], 1)
    g.append(tint(sheet(fn, 14, 5, cloth(N, .4), .26, (10, 6)))); g.append(sheet(lambda u, v: fn(u, v * .07) + [0, -.02, -.04], 14, 1, cloth((212, 166, 74), .3), .36, (10, .5)))
    for y in (32, 36.4): g.append(torus(.62, .1, STEEL, 12, 5).at(0, y, 4))
    return g
def reelL(): return reel(None, -17.5, TOP, -9, 10.4, 9.6, True)
def reelR(): return reel(TEAL, 17.5, TOP, -9, 10.4, 9.2)
def towerL(): return reel(YELLOW, -17.5, 13.4, -9, 9.2, 8.4) + [lathe([(0, 0), (.95, 0)], INK, 14).set(solid=False, whole=True).at(rx=-90).at(-17.5, 17.6, -12.98), torus(1.05, .24, GOLD, 16, 6).at(rx=90).at(-17.5, 17.6, -12.95)]
def thimble():
    def dents(c, C, R, M, H): a = np.arctan2(c.l[:, 2], c.l[:, 0]); row = np.floor(c.l[:, 1] / .52); d = np.hypot(((a * 30 / 6.283 + row * .5) % 1 - .5) * .75, (c.l[:, 1] / .52 % 1 - .5) * .52); k = step(d, .22, .1) * ((c.l[:, 1] > 1.6) & (c.l[:, 1] < 6)); return C * (1 - .35 * k)[:, None], R, M, H - .06 * k
    g = [lathe([(3.4, 0), (4.1, .1), (4.2, .45), (4, .8), (3.8, .95), (3.7, 2.4), (3.5, 4.6), (3.05, 6.3), (2.1, 7.2), (0, 7.55)], metal((178, 182, 188), .3, .6, .7).also(dents), 26).at(-17.5, 21.75, -9)] + pencil(TEAL, (-17.5, 28, -9), (-17.5, 34.6, -9), .8, True)
    g.append(tint(sheet(lambda u, v: np.stack([-17.2 + u * 6, 32.4 + (v - .5) * 3.6 * (1 - u * .96) + .9 * u, -9 + .25 * np.sin(u * 6)], 1), 7, 2, cloth(N, .4), .22, (6, 3.6)))); return g
def bricks(): return cube(PURPLE, 4.7, 17.4, TOP + 2.35, 10.6, 12, "star") + cube(ORANGE, 4.6, 17.6, TOP + 7, 10.4, -9, "dot")
def wallL(): return cube(GREEN, 5.2, -9.3, TOP + 2.6, -11.4, 4, "star") + cube(PINK, 3.6, -9.6, TOP + 7, -11.4, -12, "dot")
def wallR(): return cube(PINK, 5.2, 9.3, TOP + 2.6, -11.4, -5, "tri") + cube(SKY, 3.6, 9.4, TOP + 7, -11.4, 14, "star")
def ruler():
    def ticks(c, C, R, M, H):
        z, x = c.l[:, 0], c.l[:, 2] if np.ptp(c.l[:, 2]) > np.ptp(c.l[:, 1]) else c.l[:, 1]; q = (z + 17) / .98; n = np.round(q); long = np.where(n % 5 == 0, 1.9, 1.1); k = (np.abs(q - n) * .98 < .11) & (np.abs(x) > 3.2 - long) & (np.sign(x) == TICK) & (c.n[:, 1] > .8); return mix(C, (52, 40, 34), k * .85), R + .1 * k, M, H - .02 * k
    TICK = 1; b = rbox((6.4, .8, 34), .16, wood((196, 150, 92), .5, .42, .8).also(ticks)).at(17.5, 13.4, -.3); g = [b, span(14.25, 13.2, -17.2, 14.5, 13.92, 16.6, 0, GOLD)]
    for z in (-12, -3, 6): g.append(rbox((1.1, .16, 5), .04, toy(CREAM)).at(17.2, 13.84, z))
    for s, c in ((-1, CHERRY), (1, GREEN)): g += [lathe([(.75, 0), (.72, .16), (.32, .3), (.28, .75), (.5, .95), (.42, 1.1), (0, 1.16)], lacquer(c, .4, .2, .4), 14).at(17.5 + s * 2.6, 13.8, -16.4)]
    return g
def sock():
    path = [(22.6, 22.3, 12.7), (22.6, 22.1, 10.9), (22.6, 21.7, 9.1), (22.6, 21.2, 7.3), (22.6, 20.6, 6.1), (22.6, 19.4, 5.4), (22.6, 18.6, 5.3)]; s = sweep(path, [1.3, 1.24, 1.18, 1.12, 1.16, 1.02, .55], cloth(ORANGE, .28, CREAM, stripes=lambda l: ((l[:, 0] / 1.7).astype(int) % 2 == 1) & (l[:, 0] < 6.6)), 12, smooth=2)
    return pencil(PURPLE, (22.6, TOP, 13), (22.6, 23, 13), .8, True) + [s, torus(1.36, .13, STEEL, 16, 5).at(rx=90).at(22.6, 22.3, 12.6), rod((22.6, 21, 13), (22.6, 21, 12.6), .12, STEEL, 6)]
def mug():
    def bands(c, C, R, M, H): y = c.p[:, 1]; k = step(np.abs(y - 12.6) + .04 * noise(c.l * 3, 2), .78, .7) + step(np.abs(y - 6.6) + .04 * noise(c.l * 3, 2), .78, .7); return mix(C, np.array((44, 122, 122)) * (.85 + .15 * c.ao)[:, None], k.clip(0, 1) * .95), R, M, H
    x, z = -15.6, 9.4; g = [lathe([(4.4, 3.8), (5.1, 4), (5.5, 4.7), (5.5, 14.9), (5.42, 15.35), (5.2, 15.4), (5, 15.1), (4.95, 13.6)], china((226, 214, 186), .8, .16).also(bands), 32).at(x, 0, z), lathe([(5, 0), (0, .05)], china((74, 44, 28), 1, .12), 28).set(solid=False).at(x, 14.5, z)]; g[1].f = g[1].f if np.cross(g[1].v[g[1].f[0, 1]] - g[1].v[g[1].f[0, 0]], g[1].v[g[1].f[0, 2]] - g[1].v[g[1].f[0, 0]])[1] > 0 else g[1].f[:, ::-1]
    g.append(sweep([(-20.6, 12.9, z), (-22.6, 12.7, z), (-23.4, 10.9, z), (-23.1, 8.5, z), (-21.9, 6.9, z), (-20.6, 6.5, z)], [.95, .8, .72, .72, .8, .95], china((226, 214, 186), .8, .16), 10, smooth=3)); g += [sweep([(-14, 13, 11), (-12.4, 18, 12.2), (-10.8, 23, 13.4)], [.3, .26, .4], STEEL, 8, smooth=2), ball((1.3, 2, .5), STEEL, 14, 9).at(rx=14, ry=-20, rz=-18).at(-10.2, 24.6, 13.8)]
    return g + pencil(PINK, (-17, 13, 9), (-19, 22.6, 11), .95)
def gate():
    y = lacquer(YELLOW, .5, .25, .7, (236, 206, 130)); g = []
    for s in (-1, 1):
        for k in range(2): g.append(rbox((3, 3.1, 4), .18, y).at(s * 4.9, TOP + 1.6 + k * 3.2, -11.5))
        g += [lathe([(.75, 0), (.75, .4), (.65, .5), (0, .5)], y, 12).at(s * 6.1, 12.05, -11.5 + q) for q in (-1.2, 1.2)]
    g += [tint(rbox((13.6, 1.9, 4.6), .24, lacquer(N, .5, .3, 1.2, (190, 160, 112)))).at(0, 11.1, -11.5), span(-6.7, 10.2, -13.9, 6.7, 10.45, -13.6, .06, GOLD), span(-6.7, 11.75, -13.9, 6.7, 12, -13.6, .06, GOLD), rbox((7, 6.4, 1), .05, painted((44, 38, 36), .5, .6, .2)).at(0, TOP + 3.2, -10.6)]
    return g + [ball(.3, GOLD, 8, 6).at(x, 11.1, -13.8) for x in (-6, 6)]
def guards(): return peg(-5, 12, -11.5, 2.1, TEAL, (206, 158, 70)) + peg(5, 12, -11.5, 2.1, PURPLE, CHERRY)
def door():
    g = []
    for i, (h, w) in enumerate(((5.7, 0), (6.2, 1), (5.8, 2))): o = [(math.cos(a) * .93, (h - .93 if a < math.pi else .93) + math.sin(a) * .93) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False) + .001]; g.append(plate(o, .85, .14, wood((206, 160, 104), .35, .6, .6, .72), 1).at((i - 1) * 2.05, TOP + .05, -12.7))
    for y in (1.8, 4.4): g.append(rbox((6.6, .8, .5), .1, wood((128, 84, 52), .35, .5, .8)).at(0, TOP + y, -13.4)); g += [lathe([(.22, 0), (.16, .1), (0, .13)], STEEL, 8).at(rx=-90).at((i - 1) * 2.05, TOP + y, -13.64) for i in range(3)]
    return g + [torus(.42, .1, GOLD, 12, 5).at(rx=90).at(2.1, TOP + 3.1, -13.3)]
def dominoes():
    g = []; ivory = china((228, 218, 190), .5)
    for i in (0, 1):
        q = [rbox((1.4, 8.4, 4.3), .3, china((38, 35, 40), .5, .2), seg=2), rbox((1.46, .16, 3.6), 0, GOLD)]
        for s in (-1, 1): q += [lathe([(.42, 0), (.38, .05), (0, .06)], ivory, 10).at(rz=-90 * s).at(s * .7, y, z) for y, z in (((2.4, .9), (-2.4, -.9), (2.4, -.9)) if i else ((2.2, 0), (-2.9, 1), (-1.3, -1), (-2.1, 0)))]
        g += [p.at(ry=i * 7 - 3).at(-21.2, TOP + 4.2, -1.4 + i * 4.9) for p in q]
    return g
THINGS = {f.__name__: f for f in (book, tin, biscuits, lid, flag, reelL, towerL, thimble, reelR, bricks, ruler, sock, mug, gate, guards, door, wallL, wallR, dominoes)}
