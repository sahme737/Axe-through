"""Workshop things, all in jet units (1 unit is about 3 cm on the bench)."""
from common import *
import random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = random.Random(7)
_m = {}
def mat(n):
    if n not in _m or n not in bpy.data.materials: _m[n] = {
        "walnut": lambda: timber(n, (52, 33, 22), (108, 70, 44)), "handle": lambda: timber(n, (92, 54, 28), (168, 110, 62), .9), "ebony": lambda: painted(n, (24, 24, 26), (110, 86, 60), chips=.35, coat=.4),
        "steel": lambda: steel(n, (160, 160, 162), .30, (2, 40, 2)), "old": lambda: steel(n, (112, 110, 108), .42, (3, 12, 3), rust=.45), "dark": lambda: steel(n, (58, 58, 62), .45, (2, 10, 2), rust=.25),
        "brass": lambda: steel(n, (190, 138, 68), .26, (2, 20, 2), tint=(70, 60, 34), rust=.12), "amber": lambda: M(n).set(col=srgb(210, 92, 20), rough=.12, trans=.6, coat=1).m, "grip": lambda: plain(n, (150, 58, 22), .45, coat=.2),
        "black": lambda: plain(n, (18, 18, 20), .5), "paper": lambda: plain(n, (206, 198, 178), .8), "vice": lambda: painted(n, (44, 58, 68), (150, 148, 144), .4, chips=.7, scale=2.5, radius=.08, coat=.2), "lamp": lambda: painted(n, (34, 40, 42), (170, 150, 120), .28, .1, chips=.42, scale=3, radius=.06, coat=.6),
        "grey": lambda: plain(n, (126, 130, 134), .42), "bristle": lambda: plain(n, (70, 44, 24), .8), "glass": lambda: glass(n), "tin": lambda: steel(n, (168, 166, 160), .3, (1, 1, 14), rust=.3)}[n]()
    return _m[n]

def timber(name, a, b, k=1.0):
    m = M(name); v = m.coord(scale=(.12 * k, 1.3 * k, 1.3 * k)); g = m.noise(v, 2.4, 10, .65, 1.6); r = m.noise(m.coord(scale=(.4, 14, 14)), 1.6, 5, .7); sc = m.noise(m.coord(scale=(.5, 3, 3), rot=(0, 0, 24)), 2.6, 9, .72); st = m.noise(m.coord(), .22, 6, .6)
    c = m.mix(m.rng(g, .32, .66), srgb(*a), srgb(*b)); c = m.mix(m.rng(r, .5, .72, 0, .55), c, tuple(x * .3 for x in srgb(*a)[:3]) + (1,)); c = m.mix(m.rng(st, .5, .7, 0, .6), c, tuple(x * .35 for x in srgb(*a)[:3]) + (1,))
    e = m.rng(m.math("MULTIPLY", m.edge(.06), 5), .3, .8); c = m.mix(m.math("MULTIPLY", e, .6), c, srgb(170, 128, 88))
    m.set(col=c, rough=m.math("ADD", m.rng(sc, .35, .7, .22, .46), m.rng(st, .5, .7, 0, .2)), coat=.15, coatr=.3, normal=m.bump(m.math("ADD", m.math("MULTIPLY", r, .5), m.math("MULTIPLY", g, .5)), .35, .02)); return m.m

def plate(name, pts, t, at=(0, 0, 0), rot=(0, 0, 0), bevel=.02, m=None, parent=None):
    n = len(pts); v = [(x, y, -t / 2) for x, y in pts] + [(x, y, t / 2) for x, y in pts]
    a = sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(pts, pts[1:] + pts[:1]))
    f = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    if a < 0: f = [q[::-1] for q in f]
    o = mesh(name, v, f, False, m, parent); o.location = at; o.rotation_euler = [math.radians(r) for r in rot]; return bev(o, bevel) if bevel else o

def picture(name, path, size, at, rot=(0, 0, 0), curl=0, rough=.75, t=.02, parent=None, coat=0):
    """A sheet with an image on it, one edge curling up."""
    m = M(name); m.set(col=m.image(path, m.coord("UV")).outputs[0], rough=rough, coat=coat); w, h = size; n = 24
    v = [((i / n - .5) * w, (j / n - .5) * h, curl * max(0, (i / n - .75) / .25) ** 2 + curl * .6 * max(0, (.2 - i / n) / .2 * (j / n)) ** 2 + .01) for i in range(n + 1) for j in range(n + 1)]
    o = mesh(name, v, [(i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1) for i in range(n) for j in range(n)], True, m.m, parent)
    uv = o.data.uv_layers.new(); 
    for l in o.data.loops: q = o.data.vertices[l.vertex_index].co; uv.data[l.index].uv = (q.x / w + .5, q.y / h + .5)
    o.location = at; o.rotation_euler = [math.radians(r) for r in rot]; s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = t; return o

def screwdriver(at, rot, L=5, m="amber"):
    r = empty("sd", at, rot); lathe("h", [(0, 0), (.22, .02), (.34, .15), (.36, .5), (.30, .8), (.35, 1.1), (.36, 1.9), (.26, 2.2), (.16, 2.3), (.16, 2.45)], (0, 0, 0), (0, 90, 0), 10, mat(m), r, sharp=60); cyl("f", .15, .3, (2.55, 0, 0), (0, 90, 0), .03, 24, mat("brass"), r); cyl("s", .075, L, (2.6 + L / 2, 0, 0), (0, 90, 0), .01, 20, mat("steel"), r); box("t", (.4, .2, .04), (2.6 + L, 0, 0), bevel=.01, mat=mat("steel"), parent=r); return r
def file_(at, rot, L=6):
    r = empty("fi", at, rot); lathe("h", [(0, 0), (.2, .02), (.3, .3), (.22, .9), (.27, 1.7), (.18, 2.1)], (0, 0, 0), (0, 90, 0), 24, mat("handle"), r); cyl("f", .185, .25, (2.05, 0, 0), (0, 90, 0), .02, 24, mat("brass"), r)
    plate("b", [(2.1, -.08), (2.6, -.26), (2 + L, -.2), (2.2 + L, 0), (2 + L, .2), (2.6, .26), (2.1, .08)], .11, m=mat("dark"), parent=r); return r
def spanner(at, rot, L=5, k=1, m="old"):
    def head(x, d, a0, w=.62):
        q = []; 
        for a in np.linspace(35, 325, 16): q.append((x + d * w * math.cos(math.radians(a + a0)), d * w * math.sin(math.radians(a + a0)) * 1.0))
        return q
    a = [( -.62 * math.cos(t) * 1.0, .62 * math.sin(t)) for t in np.linspace(-.9, .9, 0)]
    out = []
    for t in np.linspace(math.radians(28), math.radians(150), 9): out.append((-.62 * math.sin(t) * 0 + .72 * math.cos(math.pi - t) * -1 * -1, .72 * math.sin(t)))
    top_ = [(-.62, .58), (-.2, .72), (.3, .66), (.7, .30), (L - .7, .24), (L - .3, .55), (L + .15, .6), (L + .6, .42)]
    jawR = [(L + .1, .26), (L + .1, -.26)]; bot_ = [(x, -y) for x, y in top_[::-1]]; jawL = [(-.02, -.30), (-.02, .30)]
    return plate("sp", [(x * k, y * k) for x, y in top_ + jawR + bot_ + jawL], .16 * k, at, rot, .035, mat(m))
def jar(at, col, r=.75, h=1.5, fill=.8, lid=True):
    p = empty("jar", at, (0, 0, R.uniform(0, 90))); lathe("g", [(r * .9, .02), (r, .1), (r, h * .82), (r * .82, h * .95), (r * .82, h)], mat=mat("glass"), parent=p, k=40, closed=True); lathe("p", [(0, .06), (r * .9, .06), (r * .94, .14), (r * .94, h * fill * .82), (0, h * fill * .82)], mat=plain("pt", col, .25, coat=.5), parent=p, k=40)
    if lid: cyl("l", r * .92, .36, (0, 0, h + .12), (0, 0, 0), .05, 40, mat(R.choice(["tin", "ebony", "brass"])), p)
    return p
def brushes(at, n=6):
    p = empty("can", at); lathe("can", [(.95, 0), (1.0, .05), (1.0, .5), (.97, .55), (1, .6), (1.0, 1.2), (.97, 1.25), (1, 1.3), (1.0, 2.2), (1.04, 2.25), (.96, 2.25), (.94, .2)], mat=mat("tin"), parent=p, k=48, closed=True)
    for i in range(n):
        a = i * 2.4; q = empty("br", (.55 * math.cos(a), .55 * math.sin(a), .3), (R.uniform(-13, 13), R.uniform(-13, 13), 0), parent=p); L = R.uniform(3.6, 5.2); lathe("h", [(.04, 0), (.09, 1), (.13, L * .75), (.10, L)], mat=mat(R.choice(["handle", "ebony", "grip"])), parent=q, k=16); cyl("f", .12, .6, (0, 0, L + .3), bevel=.02, k=20, mat=mat("steel"), parent=q); lathe("b", [(.12, L + .6), (.17, L + .95), (.10, L + 1.3), (0, L + 1.55)], mat=mat("bristle"), parent=q, k=20)
def coin(at, rot=(0, 0, 0), r=.62):
    p = work("coin.png")
    if not os.path.exists(p):
        im = Image.new("L", (512, 512), 90); d = ImageDraw.Draw(im); d.ellipse([8, 8, 504, 504], fill=200); d.ellipse([44, 44, 468, 468], fill=90); d.ellipse([60, 60, 452, 452], outline=150, width=5)
        q = [(256, 110), (276, 170), (282, 220), (390, 300), (390, 326), (284, 306), (278, 350), (320, 384), (320, 402), (256, 390)]; d.polygon(q + [(512 - x, y) for x, y in q[::-1]], fill=210); im.filter(ImageFilter.GaussianBlur(4)).save(p)
    if "coinf" not in _m or "coinf" not in bpy.data.materials:
        m = M("coinf"); im = m.image(p, m.coord("Object", (.5 / r, .5 / r, 1)), "EXTEND", True); im.id_data
        mp = [n for n in m.nt.nodes if n.type == "MAPPING"][-1]; mp.inputs["Location"].default_value = (.5, .5, 0); n = m.noise(m.coord(), 4, 8, .7)
        m.set(col=m.mix(m.rng(im.outputs[0], .3, .75), srgb(92, 62, 26), srgb(226, 170, 82)), metal=1, rough=m.rng(n, .3, .7, .16, .42), normal=m.bump(im.outputs[0], .8, .04)); _m["coinf"] = m.m
    return cyl("coin", r, .13, at, rot, .03, 64, _m["coinf"])
def nut(at, r=.28, m="steel", rot=(0, 0, 0)):
    o = [(r * math.cos(a), r * math.sin(a)) for a in np.arange(6) * math.pi / 3]; p = empty("nut", at, rot); x = plate("n", o, r * .8, (0, 0, r * .4), bevel=r * .08, m=mat(m), parent=p); cyl("h", r * .5, r * .84, (0, 0, r * .4), bevel=.002, k=20, mat=mat("black"), parent=p); return p
def bolt(at, rot, r=.2, L=1.6, m="steel"):
    p = empty("bolt", at, rot); o = [(r * 1.6 * math.cos(a), r * 1.6 * math.sin(a)) for a in np.arange(6) * math.pi / 3]; plate("h", o, r * 1.1, (0, 0, 0), bevel=r * .1, m=mat(m), parent=p)
    pr = []; z = r * .5
    while z < L: pr += [(r, z), (r * .84, z + r * .16)]; z += r * .32
    lathe("t", pr, mat=mat(m), parent=p, k=20, sharp=25)
def key(at, rot, k=1.0):
    """Brass clockwork key."""
    p = empty("key", at, rot, k); 
    for s in (-1, 1): tube("bow", [(s * .12, 0, 0), (s * .5, 0, .28), (s * 1.0, 0, .5), (s * 1.35, 0, 0), (s * 1.0, 0, -.5), (s * .5, 0, -.28)], .13, mat("brass"), p, cyclic=True)
    o = cyl("s", .17, 1.9, (0, 0, -.95), bevel=.03, k=32, mat=mat("brass"), parent=p); cyl("c", .26, .3, (0, 0, -.5), bevel=.05, k=32, mat=mat("brass"), parent=p); return p
def books(at, n, rot=0, hgt=(4.5, 6.5), cols=((38, 46, 54), (74, 40, 28), (60, 58, 46), (110, 74, 34), (28, 32, 38), (84, 82, 74))):
    x = 0; p = empty("books", at, (0, 0, rot))
    for i in range(n):
        w, h = R.uniform(.6, 1.4), R.uniform(*hgt); lean = 0 if i < n - 1 else -9; c = R.choice(cols); q = empty("bk", (x + w / 2, 0, 0), (0, lean, 0), parent=p); cv = painted("cv", c, (150, 130, 100), .55, chips=.35)
        box("s", (w, 3.4, h), (0, 0, h / 2), bevel=.10, mat=cv, parent=q); box("pg", (w * .8, 3.3, h - .2), (0, .14, h / 2 + .06), bevel=0, mat=mat("paper"), parent=q)
        for z in (.15, .8): box("b", (w * 1.02, .06, .07), (0, -1.70, h * z), bevel=.01, mat=mat("brass"), parent=q)
        x += w + .05
def pliers(at, rot, k=1.0):
    p = empty("pl", at, rot, k)
    for s in (-1, 1):
        tube("h", [(s * .15, 0, 0), (s * .75, 0, -.9), (s * .85, 0, -2.2), (s * .55, 0, -3.8)], .2, mat("grip"), p); plate("j", [(s * -.05, -.3), (s * .55, .1), (s * .42, .9), (s * .12, 1.9), (s * .01, 1.9)], .34, (0, 0, 0), (90, 0, 0), .05, mat("old"), p)
    cyl("r", .28, .46, (0, 0, .05), (90, 0, 0), .05, 32, mat("steel"), p)
def hammer(at, rot, k=1.0):
    p = empty("ha", at, rot, k); mesh("h", *rings(np.array([[(a, b, z) for a, b in superring(0, 0, w, .3, .3, 2.4, 24)] for z, w in ((0, .3), (.5, .34), (2.5, .26), (5, .22), (6.4, .24))])), True, mat("handle"), p)
    lathe("hd", [(.4, -1.1), (.52, -1.0), (.52, -.6), (.38, -.45), (.42, .3), (.30, .7), (.14, 1.5)], (0, 0, 6.2), (0, 90, 0), 32, mat("old"), p)
def vice(at, rot, k=1.0):
    p = empty("vice", at, rot, k); v = mat("vice"); s = mat("steel")
    plate("base", [(-1.8, -1.6), (1.8, -1.6), (2.1, -1.1), (2.1, 1.1), (1.8, 1.6), (-1.8, 1.6), (-2.1, 1.1), (-2.1, -1.1)], .5, (0, 0, .25), bevel=.1, m=v, parent=p); cyl("sw", 1.35, .5, (0, 0, .72), bevel=.1, mat=v, parent=p)
    mesh("body", *rings(loft([(-1.6, 0, 1.7, .9, .7, .8, 4), (0, 0, 1.8, 1.0, .9, .9, 4), (1.0, 0, 1.8, 1.0, 1.0, .9, 4), (1.4, 0, 1.8, .95, 1.0, .8, 4)], k=48)), True, v, p); box("jawb", (.8, 2.9, 1.2), (1.2, 0, 3.1), bevel=.14, mat=v, parent=p); box("jb", (.16, 2.9, .7), (1.66, 0, 3.4), bevel=.02, mat=s, parent=p)
    box("slide", (3.4, .9, .8), (2.4, 0, 1.75), bevel=.08, mat=mat("old"), parent=p); box("jawf", (.9, 2.9, 1.9), (3.0, 0, 2.75), bevel=.2, mat=v, parent=p); box("jf", (.16, 2.9, .7), (2.5, 0, 3.4), bevel=.02, mat=s, parent=p)
    cyl("scr", .3, 1.6, (4.2, 0, 1.75), (0, 90, 0), .04, 32, s, p); cyl("hs", .42, .5, (4.8, 0, 1.75), (0, 90, 0), .08, 32, s, p); cyl("bar", .13, 4.2, (4.85, .3, 1.75), (62, 0, 0), .03, 20, s, p)
    for z in (-1, 1): a = math.radians(62); bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=.24, location=(4.85, .3 - z * 2.1 * math.sin(a), 1.75 + z * 2.1 * math.cos(a))); o = bpy.context.object; o.data.materials.append(s); o.data.shade_smooth(); o.parent = p
def sprue(at, rot, k=1.0):
    """Unbuilt kit parts still on their frame."""
    p = empty("spr", at, rot, k); g = mat("grey"); W_, H_ = 7, 4.6; tube("f", [(0, 0, .1), (W_, 0, .1)], .09, g, p)
    for a, b in (((0, 0), (0, H_)), ((0, H_), (W_, H_)), ((W_, H_), (W_, 0)), ((0, 2.3), (W_, 2.3)), ((3.6, 0), (3.6, H_))): tube("f", [(*a, .1), (*b, .1)], .085, g, p)
    plate("w", [(.5, .4), (2.9, .4), (2.9, .9), (1.2, 2.0), (.8, 2.0)], .12, (0, 0, .1), bevel=.03, m=g, parent=p); plate("w", [(.5, 4.2), (2.9, 4.2), (2.9, 3.7), (1.2, 2.6), (.8, 2.6)], .12, (0, 0, .1), bevel=.03, m=g, parent=p); plate("fin", [(4.1, .4), (5.0, .4), (6.4, 1.9), (5.8, 2.0)], .12, (0, 0, .1), bevel=.03, m=g, parent=p)
    for y in (2.8, 3.3, 3.8): lathe("m", [(0, 0), (.1, .15), (.12, .4), (.12, 2.0), (.09, 2.1)], (4.0, y, .12), (0, 90, 0), 20, g, p)
    cyl("wh", .35, .2, (6.4, .7, .1), bevel=.05, k=32, mat=g, parent=p)
def caliper(at, rot, k=1.0):
    p = empty("cal", at, rot, k); s = mat("steel"); m = M("ruler"); w = m.n("ShaderNodeTexWave"); w.wave_type = "BANDS"; w.bands_direction = "X"; w.inputs["Scale"].default_value = 2.4; m.link(m.coord(), w.inputs["Vector"]); y = m.n("ShaderNodeSeparateXYZ"); m.link(m.coord(), y.inputs[0]); m.set(col=m.mix(m.math("MULTIPLY", m.rng(w.outputs["Fac"], .85, .95), m.math("GREATER_THAN", y.outputs[1], .08)), srgb(176, 176, 176), srgb(20, 20, 20)), metal=.9, rough=.32)
    box("bar", (8, .55, .12), (4, 0, .1), bevel=.02, mat=m.m, parent=p); plate("j1", [(0, .28), (0, -1.9), (.12, -1.9), (.75, -.3), (.75, .28)], .16, (0, 0, .1), bevel=.02, m=s, parent=p); plate("j2", [(2.0, -.28), (2.0, -1.9), (1.88, -1.9), (1.3, -.3), (1.3, .4), (3.2, .4), (3.2, -.4)], .24, (.9, 0, .1), bevel=.03, m=s, parent=p); cyl("d", .55, .2, (3.4, 0, .28), bevel=.04, mat=mat("black"), parent=p); cyl("d", .47, .22, (3.4, 0, .29), bevel=.02, mat=mat("paper"), parent=p); cyl("t", .13, .3, (3.0, .5, .1), (90, 0, 0), .03, 20, mat("brass"), p)

def blueprint(path, title, plan, side, dark=(18, 38, 66), ink=(168, 196, 214)):
    im = Image.new("RGB", (2000, 1400), dark); d = ImageDraw.Draw(im); rr = random.Random(3)
    for i in range(0, 2000, 40): d.line([(i, 0), (i, 1400)], fill=tuple(int(c * 1.25) for c in dark), width=2 if i % 200 else 4)
    for i in range(0, 1400, 40): d.line([(0, i), (2000, i)], fill=tuple(int(c * 1.25) for c in dark), width=2 if i % 200 else 4)
    d.rectangle([40, 40, 1960, 1360], outline=ink, width=5); d.rectangle([1420, 1160, 1960, 1360], outline=ink, width=4); f = lambda n, s: ImageFont.truetype(os.path.join(FONTS, n), s); d.text((1450, 1180), title, font=f("Michroma.ttf", 48), fill=ink); d.text((1450, 1270), "SCALE 1:48    SHEET 2", font=f("Rajdhani-Bold.ttf", 40), fill=ink)
    X = lambda q: [(1000 + y * 150, 130 + x * 100) for x, y in q]
    for s in (1, -1):
        for q in plan: d.line(X([(a, b * s) for a, b in q]), fill=ink, width=6, joint="curve")
    d.line([(1000, 90), (1000, 1320)], fill=ink, width=2)
    for q in side: d.line([(120 + a * 95, 1180 - b * 95) for a, b in q], fill=ink, width=4)
    for i in range(12): x, y = rr.randint(200, 1800), rr.randint(150, 1000); d.line([(x, y), (x + 120, y - 60), (x + 220, y - 60)], fill=ink, width=2); d.ellipse([x - 6, y - 6, x + 6, y + 6], outline=ink, width=3); d.text((x + 125, y - 100), f"{rr.randint(1, 40)}", font=f("Rajdhani-Bold.ttf", 34), fill=ink)
    a = np.asarray(im).astype(float); n = np.asarray(Image.effect_noise((250, 175), 40).resize((2000, 1400), Image.BICUBIC)).astype(float) / 128; fold = np.ones((1400, 2000)); fold[:, 660:668] = 1.5; fold[:, 1330:1338] = .75; fold[696:704] = 1.4; Image.fromarray(np.clip(a * (.75 + .25 * n[..., None]) * fold[..., None], 0, 255).astype(np.uint8)).save(path)
JET_PLAN = [[(0, 0), (.6, .22), (2, .4), (3, .46), (3.2, 1.12), (4.1, 1.15), (5.5, 2.55), (5.42, 2.55), (6.35, 3.36), (7.4, 3.36), (7.35, 1.2), (8.3, 1.17), (8.85, 1.75), (9.52, 2.55), (10.08, 2.55), (9.86, 1.1), (9.8, .3), (9.4, .06)], [(2.0, .1), (2.6, .33), (3.6, .28), (4.2, .05)], [(7.3, 1.1), (9.35, 1.3)]]
JET_SIDE = [[(0, -.1), (1, .2), (2, .35), (2.5, .8), (3.2, .9), (4.2, .6), (7, .45), (7.4, .5), (8.9, 2.3), (9.7, 2.3), (9.3, .3), (9.8, .1), (9.8, -.3), (8.8, -.4), (6, -.5), (3.6, -.55), (3.2, .3), (2.6, -.45), (1, -.35), (0, -.1)]]
