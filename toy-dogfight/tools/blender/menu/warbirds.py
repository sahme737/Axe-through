"""Dark Arrow and Grizzly for Roblox, built on the sizes of Shared/Jets.luau. Written in the game's studs: s = z (nose is minus), y = x, z = y.
export.py takes them from here. The skins are painted by the same tools as the Talon's (textures.py)."""
from common import *
import random, textures as T
from jet import skin, surface, lerp, wheel
K = .75; OFF = {"arrow": 8.8, "grizzly": 6.2}
class Sheet(T.Sheet):
    """draws in studs"""
    def __init__(s, kind, top): s.kind = kind; super().__init__(T.S1 - T.S0, 2 * T.YM if top else T.Z1 - T.Z0, top)
    def p(s, a, b): return super().p((a + OFF[s.kind]) * K, b * K)
    def grid(s, xs, lo, hi, w=5): [s.seam([(x, lo), (x, hi)], w) for x in xs]
MID, SHADE, LITE, BLACK, CREAM = (140, 140, 140), (104, 104, 106), (166, 166, 164), (30, 31, 33), (222, 218, 206)

def paint_arrow():
    T.GREY = MID; t = Sheet("arrow", True)
    t.poly([(-9, 2), (-6.3, 2), (-6.3, -2), (-9, -2)], SHADE); t.poly([(-6.3, .2), (-4.9, .34), (-4.9, -.34), (-6.3, -.2)], BLACK)
    t.grid((-6.3, -5.2, -4.4, -2.4, -1.2, 0, 1.2, 2.4, 3.5), -.6, .6)
    for s in (1, -1):
        m = lambda q: [(a, b * s) for a, b in q]
        for q in ([(-6.4, .22), (-3.4, .62), (0, .62), (4.4, .62)], [(.8, 1.0), (4.4, 1.0)], [(1.4, 1.5), (4.4, 1.5)], [(2.0, 3.0), (4.4, 3.0)], [(2.9, 3.6), (4.4, 3.6)], [(3.55, .7), (3.55, 4.4)], [(.4, .7), (3.2, 3.9)]): t.seam(m(q), 5)
        t.seam(m([(3.62, .75), (3.62, 1.36), (4.4, 1.36)]), 10, False, 0); t.seam(m([(3.66, 2.8), (3.66, 4.3)]), 10, False, 0)
        for x in (-.2, 1.0, 1.9, 2.8, 3.1): t.seam(m([(x, 1.42), (x, 2.7)]), 5)
        t.poly(m([(3.05, 3.05), (4.5, 3.05), (4.5, 3.19), (3.2, 3.19)]), CREAM); t.hatch(-2.2, .28 * s + .1, .4, .16); t.hatch(-.6, .3 * s + .1, .5, .16); t.hatch(1.5, .28 * s + .1, .4, .16)
        t.text("NO STEP", (2.9, 1.2 * s), .10, CREAM, "Rajdhani-Bold.ttf", 90)
    t.text("04", (3.55, 3.85), .42, CREAM, rot=270); t.save("arrowgame_top")
    for side in "LR":
        fl = side == "R"; t = Sheet("arrow", False); t.poly([(-9, 2), (-6.3, 2), (-6.3, -2), (-9, -2)], SHADE); t.poly([(-6.3, -1), (5, -1), (5, -.18), (-6.3, -.02)], SHADE)
        t.grid((-6.3, -5.2, -4.4, -2.4, -1.2, 0, 1.2), -.6, .6); t.grid((.9, 1.75, 2.6), -.7, .7); t.seam([(1.9, .75), (4.3, .75)]); t.seam([(3.35, 1.05), (3.62, 2.3)], 8, False, 0); t.seam([(2.7, 1.3), (4.4, 1.3)]); t.seam([(3.1, 1.8), (4.4, 1.8)])
        t.poly([(3.0, 1.88), (4.5, 1.88), (4.5, 2.03), (3.1, 2.03)], CREAM); t.text("04", (3.72, 1.34 + .22), .40, CREAM, flip=fl);  t.text("RESCUE", (-5.0, .16), .09, CREAM, "Rajdhani-Bold.ttf", flip=fl)
        t.save("arrowgame_side" + side)

def paint_grizzly():
    T.GREY = MID; t = Sheet("grizzly", True)
    for q in ([(-3, 1), (-1.2, -.2), (.3, -.7), (-.2, -2.4), (-1.2, -2.2), (-1.4, -.7), (-3, -.4)], [(.2, .8), (1.4, .7), (1.4, 3.4), (.2, 2.6)], [(2, -1), (3.4, -.2), (5.5, .4), (5.5, 1.4), (3.8, 1.4), (2.6, .4), (1.6, -.2)], [(-1.2, 3.4), (-.2, 3.2), (.1, 4.8), (-1.2, 4.8)]): t.poly(q, SHADE)
    t.poly([(-4.3, .26), (-2.95, .40), (-2.95, -.40), (-4.3, -.26)], BLACK); t.grid((-3.6, -2.9, -.4, .5, 1.4, 2.3, 3.2), -.75, .75)
    for s in (1, -1):
        m = lambda q: [(a, b * s) for a, b in q]
        for y in (.9, 1.5, 2.0, 2.7, 3.4, 4.1): t.seam(m([(-1.1, y), (1.2, y)]), 5)
        for x in (-.75, .1): t.seam(m([(x, .6), (x, 4.6)]), 5)
        t.seam(m([(.66, .7), (.66, 1.98), (1.2, 1.98)]), 10, False, 0); t.seam(m([(.62, 2.75), (.62, 4.5)]), 10, False, 0)
        t.poly(m([(-1.2, 3.42), (1.3, 3.42), (1.3, 3.60), (-1.2, 3.60)]), CREAM); t.poly(m([(-1.2, 3.72), (1.3, 3.72), (1.3, 3.78), (-1.2, 3.78)]), CREAM)
        t.hatch(-.5, 1.3 * s + .15, .36, .24); t.hatch(-.55, 2.4 * s + .12, .5, .2); t.text("NO STEP", (.9, 1.2 * s), .13, CREAM, "Rajdhani-Bold.ttf", 90)
        for x in (1.0, 1.7, 2.2): t.seam(m([(x, .62), (x, 1.75)]), 5)
        t.seam(m([(4.42, .2), (4.42, 1.95)]), 10, False, 0)
    t.text("08", (.1, 2.70), .62, CREAM, rot=270); t.save("grizzlygame_top"); rnd = random.Random(3)
    for side in "LR":
        fl = side == "R"; t = Sheet("grizzly", False); t.poly([(-5, -2), (6, -2), (6, -.34), (3, -.22), (.4, -.42), (-1.4, -.30), (-5, -.36)], SHADE); t.grid((-2.0, -.4, .5, 1.4, 2.3, 3.2), -.8, .8); t.seam([(-2, .34), (4, .34)]); t.hatch(-.9, .22, .42, .3); t.hatch(1.7, .16, .5, .22)
        up = [(-4.05, .02), (-3.4, .04), (-2.7, -.04), (-2.05, -.20), (-1.75, -.16)]; lo = [(-1.85, -.38), (-2.4, -.56), (-3.1, -.56), (-3.75, -.42), (-4.05, -.34)]; t.poly(up + lo, (74, 16, 16))          # the grin
        U, L = np.array(up), np.array(lo[::-1]); f = lambda q, x: float(np.interp(x, q[:, 0], q[:, 1]))
        for i in range(8): x = -4.0 + i * .275; h = .27 - i * .016 + rnd.uniform(-.02, .02); t.poly([(x, f(U, x) + .01), (x + .25, f(U, x + .25) + .01), (x + .12 + rnd.uniform(-.03, .03), f(U, x + .12) - h)], CREAM)
        for i in range(7): x = -3.8 + i * .28; t.poly([(x, f(L, x) - .01), (x + .22, f(L, x + .22) - .01), (x + .11, f(L, x + .11) + .17)], CREAM)
        t.dl.line(t.pts(up), fill=30, width=9); t.dl.line(t.pts(lo), fill=30, width=7)
        t.poly([(-3.42, .38), (-2.85, .20), (-3.05, .13), (-3.38, .17)], CREAM); t.poly([(-3.26, .30), (-3.05, .245), (-3.09, .17), (-3.24, .19)], (20, 18, 16)); t.poly([(-3.52, .50), (-2.78, .26), (-2.80, .20), (-3.50, .40)], BLACK)
        t.text("08", (1.15, .0), .52, CREAM, flip=fl); t.text("GRIZZLY", (-.62, -.02), .20, CREAM, "SairaStencil.ttf", flip=fl); t.text("08", (4.22, .98), .56, CREAM, flip=fl); t.poly([(3, 1.44), (5.2, 1.44), (5.2, 1.60), (3, 1.60)], CREAM); t.seam([(4.5, .3), (4.5, 1.7)], 8, False, 0); t.seam([(3.6, .9), (5, .9)], 5)
        t.save("grizzlygame_side" + side)

def nozzle(root, x, y, z0, r, long, bare, hot, dark, petals=12):
    """steel ring, petals and a dark throat; opens to the back"""
    q = lambda n, prof, m, **k: lathe(n, prof, (z0, x, y), (0, 90, 0), 48, m, root, **k)
    q("nring", [(r * .9, -.10), (r * 1.04, -.08), (r * 1.05, .06), (r * .98, .10), (r * .86, .10), (r * .86, -.1)], bare, closed=True)
    for i in range(petals):
        a = 2 * math.pi * i / petals; h = math.pi / petals * .9; rs = []
        for d, w in ((.06, .97), (long * .5, .93), (long, .76), (long + .02, .70), (long * .5, .85), (.06, .89)): rs.append([(z0 + d, x + r * w * math.cos(a + u * h), y + r * w * math.sin(a + u * h)) for u in np.linspace(-1, 1, 5)])
        v, f = rings(np.array(rs), closed=False, caps=(False, False)); f += [(25 + j, 26 + j, j + 1, j) for j in range(4)]; f += [[k * 5 + j for k in range(6)] for j in (0, 4)]; mesh("petal", v, f, True, hot, root, sharp=40)
    q("throat", [(r * .84, .06), (r * .8, long * .5), (r * .69, long * .96)], dark, closed=True); q("core", [(0, .02), (r * .84, .03)], dark)

def smooth_steel(kind, lathes):
    """what the steel parts are cut down to in the game: plain turned shapes, the petals come from the picture"""
    obs = [lathe("low", prof if prof[0][0] < .05 or prof[-1][0] < .05 else prof + prof[:1], at, (0, 90, 0), 26, None, None, closed=True) for prof, at in lathes]; r = top(kind)
    for o in obs:
        o.parent = r; o.data.calc_loop_triangles(); v = [x.co for x in o.data.vertices]
        if sum(v[a].cross(v[b]).dot(v[c]) for a, b, c in (q.vertices for q in o.data.loop_triangles)) < 0: o.data.flip_normals()
    return obs
def low_nozzle(r, long): return [(.01, -.08), (r * .86, -.08), (r * 1.04, -.08), (r * 1.04, .07), (r * .975, .09), (r * .93, long * .5), (r * .765, long + .02), (r * .70, long + .02), (r * .80, long * .5), (r * .83, .05), (.01, .03)]

def cockpit(root, at, size, lift, dark, frame):
    """glass, bows, tub, seat and a peg pilot in the size of the game's canopy"""
    x, y = at; L, W, H = size[2] / 2, size[0] / 2, size[1] / 2; ss = np.linspace(-.985, .985, 41); ang = np.linspace(0, math.pi, 25)
    sh = lambda g, a, b: np.array([[(x + ss[i] * L, (W * math.sqrt(1 - ss[i] ** 2) + g) * math.cos(t), y + lift + (H * math.sqrt(1 - ss[i] ** 2) + g) * math.sin(t)) for t in ang] for i in range(a, b)])
    mesh("canopy", *rings(sh(0, 0, 41), closed=False, caps=(False, False)), True, dark, root)
    for a, b in ((8, 10), (22, 24), (37, 40)):
        o = mesh("bow", *rings(sh(.014, a, b), closed=False, caps=(False, False)), True, frame, root); m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = .04; m.offset = -.5
    for s in (1, -1): tube("sill", [(x + q * L, s * (W * math.sqrt(1 - q * q) + .01), y + lift + .01) for q in ss[::3]], .026, frame, root)
    mesh("tub", *rings(np.array([[(x + ss[i] * L * .97, W * .95 * math.sqrt(1 - ss[i] ** 2) * math.cos(a), y + lift - .02 - .12 * math.sin(a)) for a in ang] for i in range(1, 40)]), closed=False, caps=(False, False)), True, dark, root)
    k = H * 1.35; box("seat", (.14, W * 1.1, k * .9), (x + .42, 0, y + lift + k * .32), (0, 12, 0), .05, plain("seat", (26, 27, 29), .6), root); box("dash", (.2, W * 1.2, .2), (x - .75, 0, y + lift + .06), (0, 12, 0), .04, dark, root)
    cyl("torso", W * .42, k * .6, (x + .18, 0, y + lift + .06), (0, 8, 0), .05, 32, plain("suit", (76, 80, 66), .8), root); r = k * .27
    for n, d, c, m in (("Sphere", 0, (1.06, .94, 1), painted("hel", (214, 210, 198), chips=.35, rough=.25, coat=.5)), ("Sphere", -.03, (1.0, .97, .68), plain("visor", (14, 12, 10), .06, coat=1))):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=r, location=(x + .12 + d, 0, y + lift + k * .55)); o = bpy.context.object; o.name = n; o.scale = c; o.data.materials.append(m); o.data.shade_smooth(); o.parent = root

def legs(root, spots, ground, hull):
    leg = painted("leg", (186, 188, 186), chips=.45)
    for x, y, top, r in spots:
        wheel(root, (x, y, ground + r), r, r * .72); cyl("ml", .07, top - ground - r, (x, y + (r * .62 if y >= 0 else -r * .62) * (y != 0), (top + ground + r) / 2), (0, 0, 0), .012, 20, leg, root); box("axle", (.12, r * 1.5, .1), (x, y, ground + r), (0, 0, 0), .02, leg, root); box("md", (.95, .03, .40), (x + .05, y + (.30 if y >= 0 else -.30), top - .14), (6 if y >= 0 else -6, 0, 0), .008, hull, root)

def mats():
    hot = M("nozzle"); n = hot.noise(hot.coord(scale=(1, 9, 9)), 3); hot.set(col=hot.mix(hot.rng(n, .3, .7), srgb(126, 96, 78), srgb(66, 66, 86)), metal=1, rough=.36); return hot.m, steel("bare", (128, 126, 124), .30, (1, 40, 40)), plain("dark", (14, 15, 17), .55), painted("frame", (38, 42, 47), chips=.45)
def top(kind): return empty(kind, (OFF[kind] * K, 0, 0), scale=K)
def groups(names):
    import export as X
    bpy.context.view_layer.update(); A = [o for o in bpy.data.objects if o.type in ("MESH", "CURVE")]; return {k: X.join([X.solid(o) for o in A if X.base(o) in n], "H_" + k) for k, n in names.items()}
GEAR = ("tyre", "hub", "ml", "axle", "md"); COCK = ("bow", "sill", "tub", "dash", "seat", "torso", "Sphere")
def spec(kind, high, low, small):
    s = type("Spec", (), {})(); s.proxy = {"steel": high.pop("low")}; s.cage = .05; s.high, s.low, s.small = high, low, small; s.to = lambda p: (p[1] / K, p[2] / K, p[0] / K - OFF[kind]); return s

def arrow():
    paint_arrow(); r = top("arrow"); hull = skin("arrowskin", "arrowgame", metal=.10, rough=.36); hot, bare, dark, frame = mats(); q = lambda x, y=0: ((x + OFF["arrow"]) * K, y * K, 0)
    solid = lambda rs, n: mesh(n, *rings(rs))
    body = solid(loft([(-7.72, 0, .05, .012, .012, .012, 2), (-7.3, 0, .05, .09, .09, .09, 2), (-6.2, 0, .055, .27, .26, .26, 2), (-5.0, 0, .06, .39, .38, .37, 2), (-3.6, 0, .06, .47, .46, .44, 2.1), (-1.6, 0, .06, .50, .49, .46, 2.1), (1, 0, .06, .47, .46, .42, 2.1), (3, 0, .06, .36, .34, .32, 2.1), (4.3, 0, .07, .16, .18, .16, 2), (4.8, 0, .07, .03, .04, .04, 2)]), "body")
    chine = solid(loft([(-7.6, 0, .03, .03, .02, .02, 1.3), (-6.6, 0, .03, .30, .07, .05, 1.3), (-5, 0, .02, .58, .11, .07, 1.2), (-2.5, 0, .02, .86, .14, .09, 1.15), (0, 0, .02, 1.25, .15, .10, 1.15), (.9, 0, .02, 1.62, .14, .10, 1.15), (2.2, 0, .02, 1.7, .12, .09, 1.2), (4.2, 0, .02, 1.7, .06, .05, 1.3)]), "ch")
    b = blend([body, chine], .02, 8); b.name = "body"; b.data.materials.clear(); b.data.materials.append(hull); b.data.shade_smooth(); b.parent = r
    solid(loft([(-1.9, 0, .5, .02, .02, .1, 2), (-.6, 0, .5, .10, .09, .2, 2), (1.6, 0, .42, .13, .19, .25, 2), (3.6, 0, .3, .11, .22, .2, 2), (5.0, 0, .16, .03, .06, .05, 2)]), "spine").parent = r; bpy.data.objects["spine"].data.materials.append(hull)
    lathe("pitot", [(.035, 0), (.022, .15), (.014, .78), (.002, .82)], (-7.66, 0, .05), (0, -90, 0), 16, bare, r)
    for s in (1, -1):
        le = lerp([(.9, .72), (3.4, 2.28), (4.45, 3.35), (4.8, 4.0)]); te = lerp([(.9, 4.42), (4.3, 4.46), (4.8, 4.4)])
        surface("wing", [.9, 3.4, 4.45, 4.8], le, te, lerp([(.9, .15), (4.8, .06)]), lambda a, y, h, s=s: (a, y * s, .03 + h), hull, r, tipround=.12)
        x = 2.05 * s; A = lambda n, prof, m, **k: lathe(n, prof, (0, x, .06), (0, 90, 0), 72, m, r, **k)
        A("nac", [(.52, -.60), (.585, -.55), (.605, -.3), (.615, .6), (.615, 2.6), (.605, 3.6), (.58, 4.25), (.5, 4.27)], hull); A("lip", [(.50, -.45), (.545, -.82), (.575, -.86), (.60, -.80), (.612, -.52), (.56, -.5)], bare, closed=True); A("duct", [(.53, -.78), (.50, .1), (.0, .12)], dark)
        A("spike", [(0, -2.42), (.07, -2.2), (.17, -1.7), (.27, -1.2), (.315, -.85), (.30, -.4), (.2, 0), (0, .08)], bare); nozzle(r, x, .06, 4.33, .56, .55, bare, hot, dark)
        ca = math.radians(14); surface("fin", [0, .1, 1.62, 1.78], lerp([(0, 1.95), (.1, 2.1), (1.62, 3.4), (1.78, 3.7)]), lerp([(0, 4.25), (1.62, 4.36), (1.78, 4.3)]), lerp([(0, .16), (1.78, .06)]), lambda a, v, h, s=s: (a, s * (2.05 - math.sin(ca) * v) + h, .52 + math.cos(ca) * v), hull, r, tipround=.06)
    lathe("pod", [(0, 0), (.09, .06), (.17, .3), (.21, .8), (.215, 1.5), (.16, 2.2), (.05, 2.55), (0, 2.6)], (-1.7, 0, -.50), (0, 90, 0), 40, painted("pod", (70, 74, 80)), r); lathe("eye", [(0, 0), (.08, .03), (.14, .14), (.17, .3)], (-1.72, 0, -.505), (0, 90, 0), 32, plain("eye", (20, 26, 34), .05, coat=1), r); box("pyl", (1.1, .09, .3), (-.3, 0, -.36), (0, 0, 0), .02, hull, r)
    cockpit(r, (-3.6, .46), (.72, .84, 3.0), -.10, dark, frame); legs(r, ((1.75, 1.2, -.05, .27), (1.75, -1.2, -.05, .27), (-4.25, 0, -.3, .23)), -1.42, hull)
    low = smooth_steel("arrow", [q for s in (1, -1) for q in ((low_nozzle(.56, .55), (4.33, 2.05 * s, .06)), ([(.50, -.45), (.545, -.82), (.575, -.86), (.612, -.52), (.56, -.5)], (0, 2.05 * s, .06)), ([(.01, -2.42), (.17, -1.7), (.27, -1.2), (.315, -.85), (.30, -.4), (.30, .05), (.01, .06)], (0, 2.05 * s, .06)))] + [([(.001, .82), (.014, .78), (.035, 0)], (-7.66, 0, .05))][:0])
    H = groups(dict(low=("low",), body=("body",), spine=("spine",), wing=("wing",), fin=("fin",), nac=("nac",), steel=("lip", "spike", "duct", "nring", "petal", "throat", "core", ), pod=("pod", "eye", "pyl", "pitot"), cockpit=COCK, canopy=("canopy",), gear=GEAR)); X = lambda z: ((z + OFF["arrow"]) * K, 0, 0); Y = 3.4 * K; P, N = (1, 0, 0), (-1, 0, 0)
    band = [[(X(-.2), P), (X(.32), N)], [(X(3.2), P)]]; free = [[(X(-.2), N)], [(X(.32), P), (X(3.2), N)]]; L = {"fuselage_Stealth": ("body", 3400, 1300, None), "fuselage_Team": ("spine", 420, 130, None)}
    for s, n in ((-1, "wingL"), (1, "wingR")): L[n + "_Stealth"] = ("wing", 2000, 190, [[((0, s * Y, 0), (0, -s, 0)), ((0, 0, 0), (0, s, 0))]]); L[n + "_Team"] = ("wing", 2000, 170, [[((0, s * Y, 0), (0, s, 0))]])
    L.update({"engine_Stealth": ("nac", 2300, 420, free), "engine_Team": ("nac", 2300, 380, band), "engine_Steel": ("steel", 2600, 900, None), "tail_Team": ("fin", 900, 280, None), "wheels_Trim": ("pod", 700, 220, None), "cockpit_Dark": ("cockpit", 2200, 0, None), "cockpit_Canopy": ("canopy", 420, 0, None), "wheels_Rubber": ("gear", 2200, 0, None)})
    return spec("arrow", H, L, {"wheels_Rubber": .5, "cockpit_Dark": .7, "cockpit_Canopy": .02})

def grizzly():
    paint_grizzly(); r = top("grizzly"); hull = skin("grizzskin", "grizzlygame", metal=.08, rough=.46, chips=.56); hot, bare, dark, frame = mats(); gunm = steel("gunm", (92, 94, 98), .34, (1, 30, 30)); solid = lambda rs, n: mesh(n, *rings(rs))
    parts = [solid(loft([(-4.22, 0, -.06, .20, .20, .20, 2), (-4.05, 0, -.05, .33, .33, .33, 2), (-3.4, 0, -.02, .50, .52, .52, 2.1), (-2.4, 0, 0, .62, .66, .66, 2.3), (-1.0, 0, 0, .67, .74, .70, 2.6), (1.0, 0, .02, .64, .72, .64, 2.8), (2.4, 0, .08, .54, .60, .52, 2.6), (3.8, 0, .16, .38, .40, .34, 2.3), (4.9, 0, .24, .16, .18, .16, 2), (5.15, 0, .26, .05, .06, .06, 2)]), "b")]
    for s in (1, -1):
        parts.append(solid(loft([(-1.35, 1.55 * s, -.52, .05, .05, .05, 2), (-1.0, 1.55 * s, -.52, .20, .17, .20, 2.2), (.2, 1.55 * s, -.52, .25, .20, .24, 2.4), (1.2, 1.55 * s, -.48, .16, .13, .14, 2.2), (1.65, 1.55 * s, -.44, .04, .04, .04, 2)]), "p"))
    b = blend(parts, .02, 6); b.name = "body"; b.data.materials.clear(); b.data.materials.append(hull); b.data.shade_smooth(); b.parent = r
    for s in (1, -1):
        surface("wing", [.45, 2.0, 4.55, 4.72], lerp([(.45, -1.02), (2, -1.02), (4.55, -.6), (4.72, -.45)]), lerp([(.45, 1.17), (2, 1.17), (4.55, .97), (4.72, .9)]), lerp([(.45, .30), (2, .28), (4.72, .16)]), lambda a, y, h, s=s: (a, y * s, -.43 + max(0, y - 2) * .092 + h), hull, r, tipround=.10)
        solid(np.array([[(a + (.0 if t < 1 else .1), s * (4.66 + .16 * t) + w, -.17 - .52 * t) for a, w in ((-.55, 0), (-.3, .05), (.6, .05), (.95, 0), (.6, -.05), (-.3, -.05))] for t in (0, .5, 1)]), "wing").parent = r; o = bpy.context.scene.collection.objects[-1]; o.data.materials.append(hull)
        x = 1.18 * s; A = lambda n, prof, m, **k: lathe(n, prof, (0, x, 1.16), (0, 90, 0), 72, m, r, **k)
        A("nac", [(.48, .70), (.60, .72), (.625, 1.0), (.63, 1.6), (.60, 2.2), (.54, 2.66), (.46, 2.68)], hull); A("lip", [(.47, .90), (.485, .55), (.52, .47), (.57, .47), (.612, .58), (.618, .82), (.55, .84)], bare, closed=True); A("duct", [(.48, .62), (.47, .95), (0, .97)], dark)
        nozzle(r, x, 1.16, 2.74, .50, .42, bare, hot, dark, 14); box("nac", (1.5, .62, .15), (1.75, .80 * s, .68), (s * 42, 0, 0), .05, hull, r)
        surface("fin", [.12, .3, 1.62, 1.75], lerp([(.12, 3.5), (.3, 3.42), (1.62, 3.72), (1.75, 3.9)]), lerp([(.12, 4.9), (1.62, 4.96), (1.75, 4.86)]), lerp([(.12, .15), (1.75, .10)]), lambda a, v, h, s=s: (a, s * 2.05 + h, v), hull, r, tipround=.08)
        lathe("bomb", [(0, 0), (.07, .04), (.15, .18), (.205, .45), (.21, .9), (.17, 1.3), (.09, 1.62), (.06, 1.7)], (-.85, 2.5 * s, -.92), (0, 90, 0), 32, painted("bomb", (72, 76, 70), chips=.4), r); lathe("bband", [(.206, .46), (.216, .47), (.216, .58), (.21, .59)], (-.85, 2.5 * s, -.92), (0, 90, 0), 32, painted("bb", (206, 160, 60)), r, closed=True); box("rack", (.95, .08, .34), (.05, 2.5 * s, -.60), (0, 0, 0), .02, hull, r)
        for a in (45, 135): box("bfin", (.36, .56, .03), (.68, 2.5 * s, -.92), (a, 0, 0), .006, dark, r)
        cyl("cannon", .07, 1.3, (-1.4, 1.02 * s, -.44), (0, 90, 0), .01, 20, gunm, r)
    surface("stab", [-2.05, -1.0, 0, 1.0, 2.05], lambda v: 3.72, lambda v: 4.9, lambda v: .13, lambda a, y, h: (a, y, .32 + h), hull, r, tipround=.01)
    g = lambda n, prof, at, m, **k: lathe(n, prof, at, (0, 90, 0), 40, m, r, **k)
    g("gun", [(.20, -4.6), (.29, -4.58), (.30, -4.3), (.34, -4.26), (.35, -3.95), (.3, -3.9)], (0, 0, -.12), gunm); g("gun", [(.12, -5.42), (.285, -5.42), (.285, -5.30), (.12, -5.30)], (0, 0, -.12), gunm)
    for i in range(7): a = i / 7 * 2 * math.pi; g("gun", [(.045, -5.72), (.045, -5.5), (.05, -5.72), (.068, -5.72), (.07, -5.5), (.066, -4.5)], (0, math.sin(a) * .19, -.12 + math.cos(a) * .19), gunm)
    cockpit(r, (-1.6, .66), (.98, 1.3, 2.5), -.02, dark, frame); legs(r, ((.3, 1.55, -.5, .33), (.3, -1.55, -.5, .33), (-2.05, .18, -.55, .25)), -1.72, hull)
    low = smooth_steel("grizzly", [q for s in (1, -1) for q in ((low_nozzle(.50, .42), (2.74, 1.18 * s, 1.16)), ([(.47, .90), (.485, .55), (.52, .47), (.57, .47), (.618, .82), (.55, .84)], (0, 1.18 * s, 1.16)), ([(.01, .97), (.48, .95), (.485, .62)], (0, 1.18 * s, 1.16)), ([(.01, -2.05), (.07, -2.05), (.07, -.75)], (0, 1.02 * s, -.44)))])
    H = groups(dict(low=("low",), body=("body",), wing=("wing",), nac=("nac",), steel=("lip", "duct", "nring", "petal", "throat", "core", "cannon"), gun=("gun",), tail=("fin", "stab"), bombs=("bomb", "bband", "rack", "bfin"), cockpit=COCK, canopy=("canopy",), gear=GEAR)); X = lambda z: ((z + OFF["grizzly"]) * K, 0, 0); Y = 2.0 * K; P, N = (1, 0, 0), (-1, 0, 0)
    L = {"fuselage_Paint": ("body", 3600, 1500, None)}
    for s, n in ((-1, "wingL"), (1, "wingR")): L[n + "_Paint"] = ("wing", 2000, 160, [[((0, s * Y, 0), (0, -s, 0)), ((0, 0, 0), (0, s, 0))]]); L[n + "_Team"] = ("wing", 2000, 260, [[((0, s * Y, 0), (0, s, 0))]])
    L.update({"engine_Paint": ("nac", 1700, 420, [[(X(.94), N)], [(X(1.36), P)]]), "engine_Team": ("nac", 1700, 160, [[(X(.94), P), (X(1.36), N)]]), "engine_Steel": ("steel", 2600, 860, None), "engine_Gun": ("gun", 1300, 520, None), "tail_Team": ("tail", 900, 260, None), "wheels_Trim": ("bombs", 1000, 380, None), "cockpit_Dark": ("cockpit", 2200, 0, None), "cockpit_Canopy": ("canopy", 420, 0, None), "wheels_Rubber": ("gear", 2200, 0, None)})
    return spec("grizzly", H, L, {"wheels_Rubber": .5, "cockpit_Dark": .7, "cockpit_Canopy": .02})
