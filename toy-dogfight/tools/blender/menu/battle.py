"""Poster of the 6 v 6 battle. The room is the game's own house (lune run tools/harness/dump_house.luau $MENU_WORK/house.json) with
worn materials and evening light; the kitchen table is moved to the front so that both forts stand in one picture. The forts are
built from the same things as in the game: a big book, a biscuit tin, cotton reels and blocks. No faces, letters or emblems."""
from common import *
import json, random, shutil
import textures as T
from jet import jet
S = .25; O = np.array((226, 0, 30.0))
def P(x, y, z): return Vector(((x - O[0]) * S, -(z - O[2]) * S, y * S))
BB = lambda p: np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)
CREAM, RUST, COLD = (206, 196, 176), (204, 98, 34), (48, 124, 190)

def shapes():
    c = [(x, y, z) for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]; cf = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    t = np.arange(28) * 2 * np.pi / 28; r = np.stack([0 * t, np.cos(t) / 2, np.sin(t) / 2], -1); cy, f = rings([r - (.5, 0, 0), r + (.5, 0, 0)])
    q = np.linspace(0, np.pi, 13); b, g = rings([np.stack([np.sin(a) * np.cos(t) / 2, 0 * t + np.cos(a) / 2, np.sin(a) * np.sin(t) / 2], -1) for a in q])
    w = [(-.5, -.5, -.5), (.5, -.5, -.5), (-.5, -.5, .5), (.5, -.5, .5), (-.5, .5, .5), (.5, .5, .5)]; wf = [(0, 1, 3, 2), (2, 3, 5, 4), (0, 4, 5, 1), (0, 2, 4), (1, 5, 3)]
    return dict(Block=(c, cf), Cylinder=(cy, f), Ball=(b, g), Egg=(b, g), Wedge=(w, wf))

def surface(kind):
    """The house materials, realistic: vertex colour, darker and greyer than in the game, with grain, wear and sheen."""
    m = M("h" + kind); a = m.n("ShaderNodeAttribute"); a.attribute_name = "pcol"; u = m.n("ShaderNodeAttribute"); u.attribute_name = "puv"; v = u.outputs["Vector"]
    def st(s): x = m.n("ShaderNodeMapping"); x.inputs["Scale"].default_value = s; m.link(v, x.inputs[0]); return x.outputs[0]
    c = a.outputs["Color"]; g = m.noise(st((1, 1, 1)), .35, 8, .65); r, b, me = m.rng(g, .3, .7, .32, .6), m.bump(g, .15, .05), 0; dark = lambda f, k: m.mix(f, c, m.mix(1.0, c, (k, k * .97, k * .93, 1), "MULTIPLY"))
    if kind in ("Wood", "WoodPlanks"): g = m.noise(st((.06, 1.3, 1.3)), 1.1, 9, .62, 1.0); c = dark(m.rng(g, .3, .7), .42); r = m.rng(g, .3, .7, .26, .5); b = m.bump(g, .22, .03)
    elif kind in ("Carpet", "Fabric"): g = m.noise(st((1, 1, 1)), 3.5, 4); c = dark(g, .6); r = .95; b = m.bump(g, .6, .05)
    elif kind == "Leather": g = m.noise(st((1, 1, 1)), 1.6, 9, .7); h = m.noise(st((1, 1, 1)), .12, 5); c = dark(m.rng(m.math("ADD", g, h), .8, 1.2), .45); r = m.rng(g, .3, .7, .3, .5); b = m.bump(g, .35, .03)
    elif kind in ("Metal", "Foil", "DiamondPlate"): c = dark(m.rng(g, .4, .7), .5); me = 1; r = m.rng(g, .3, .7, .2, .45)
    else: c = dark(m.rng(g, .42, .72), .68)
    if kind == "Marble": r = .14
    if kind == "Neon": m.set(col=(0, 0, 0, 1), em=c, ems=5); return m.m
    m.set(col=c, rough=r, metal=me, normal=b); return m.m

def house(parts, move, tone=lambda p, c: c, bevel=.03):
    """One mesh per material. move: numpy points in studs -> studs."""
    SH, rng, G = shapes(), np.random.default_rng(3), {}
    for p in parts: G.setdefault((p["m"], p["s"] in ("Block", "Wedge")), []).append(p)
    for (mat, flat), ps in G.items():
        V, F, C, U, off = [], [], [], [], 0
        for p in ps:
            v, f = SH.get(p["s"], SH["Block"]); z = np.array(p["z"]); q = np.array(v) * z; c = p["c"]; w = move(q @ np.array(c[3:]).reshape(3, 3).T + c[:3]); n = len(v)
            V.append((BB(w) - (O[0], -O[2], 0)) * S); U.append(q[:, np.argsort(-z, kind="stable")] + rng.uniform(-500, 500, 3)); C.append(np.tile(srgb(*tone(p, [x * 255 for x in p["k"]])), (n, 1))); F += [[i + off for i in x] for x in f]; off += n
        o = mesh("h" + mat, np.concatenate(V), F, not flat, bpy.data.materials.get("h" + mat) or surface(mat), sharp=None if flat else 50); d = o.data
        if len(d.vertices) != off: print("vertices lost", mat)
        d.attributes.new("pcol", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.concatenate(C).ravel()); d.attributes.new("puv", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", np.concatenate(U).ravel())
        if flat and mat != "Neon": bev(o, bevel, 2)

def fort(at, yaw, team, k, seed):
    """Big book, biscuit tin, two cotton reels, blocks. Built in studs, k makes it bigger."""
    random.seed(seed); e = empty("fort", P(*at), (0, 0, yaw), S * k); nm = "f%d" % seed
    paint = painted(nm + "team", team, under=(120, 118, 112), rough=.38, chips=.55, scale=.5, radius=.12, coat=.2); iron = painted(nm + "iron", (52, 57, 64), under=(150, 148, 142), rough=.36, metal=.5, chips=.55, scale=.4, radius=.12)
    wd = M(nm + "wd"); n = wd.noise(wd.coord(scale=(.5, .5, .08)), 3, 8, .6, 1); wd.set(col=wd.mix(wd.rng(n, .3, .7), srgb(96, 66, 42), srgb(168, 124, 82)), rough=.5, normal=wd.bump(n, .2, .05)); wd = wd.m
    brass = steel(nm + "brass", (182, 136, 70), .28, (1, 1, 8)); warm = glow(nm + "win", (255, 164, 74), 16); grey = [painted(nm + "b%d" % i, c, under=(176, 146, 108), rough=.5, chips=.45, scale=.5, radius=.1) for i, c in enumerate([(92, 92, 90), (66, 70, 76), (124, 112, 94), [x * .55 + 12 for x in team]])]
    # the book
    box("cover", (30, 23, .7), (0, 0, .35), (0, 0, 0), .18, grey[3], e); box("cover", (30, 23, .7), (0, 0, 3.6), (0, 0, 0), .18, grey[3], e); cyl("spine", 1.95, 30, (0, 11.3, 1.97), (0, 90, 0), .2, 40, grey[3], e).scale = (1, .55, 1)
    pg = M(nm + "pages"); w = pg.n("ShaderNodeTexWave"); w.bands_direction = "Z"; w.inputs["Scale"].default_value = 2.6; w.inputs["Distortion"].default_value = .6; pg.link(pg.coord(), w.inputs[0]); pg.set(col=pg.mix(w.outputs[1], srgb(112, 98, 76), srgb(196, 180, 148)), rough=.85, normal=pg.bump(w.outputs[1], .5, .05)); box("pages", (29, 21.6, 2.6), (0, .3, 1.97), (0, 0, 0), .05, pg.m, e)
    z = 3.95
    # the tin: pressed ribs, a painted band, a lid with teeth of small blocks
    ti = [(7.6, 0), (7.9, .15), (7.9, .7), (7.6, .9)] + [(7.6, 2.2), (7.75, 2.4), (7.6, 2.6)] + [(7.6, 8.4), (7.75, 8.6), (7.6, 8.8)] + [(7.6, 10.0), (0, 10.0)]
    lathe("tin", ti, (0, 1.5, z), (0, 0, 0), 96, iron, e); lathe("band", [(7.62, 2.75), (7.72, 2.8), (7.72, 8.2), (7.62, 8.25)], (0, 1.5, z), (0, 0, 0), 96, paint, e, closed=True); lathe("lid", [(8.0, 9.7), (8.25, 9.8), (8.25, 11.0), (8.0, 11.3), (6.9, 11.4), (6.7, 11.1), (0, 11.1)], (0, 1.5, z), (0, 0, 0), 96, iron, e)
    for i in range(12):
        a = i * math.tau / 12 + .13; box("tooth", (2.3, 1.7, 2.2), (7.0 * math.cos(a), 1.5 + 7.0 * math.sin(a), z + 12.3), (0, 0, math.degrees(a) + 90 + random.uniform(-4, 4)), .15, grey[i % 2] if i % 3 else paint, e)
    def reel(x, y, z0, r, h, col=paint):
        """a cotton reel: turned wooden ends, thread wound between them"""
        lathe("reel", [(r * .5, 0), (r - .1, 0), (r, .12), (r, .7), (r * .78, 1.25), (r * .74, h - 1.25), (r, h - .7), (r, h - .12), (r - .1, h), (r * .3, h), (r * .3, h - .5), (0, h - .5)], (x, y, z0), (0, 0, 0), 64, wd, e)
        pr = []; k = int((h - 2.2) / .26)
        for i in range(k): q = 1.1 + (h - 2.2) * i / k; bulge = r * .82 + .10 * r * math.sin(math.pi * i / k); pr += [(bulge, q), (bulge + .11, q + .08), (bulge + .11, q + .17)]
        lathe("thread", pr, (x, y, z0), (0, 0, 0), 64, col, e, sharp=80); return z0 + h
    th = M(nm + "thread"); n = th.noise(th.coord(scale=(1, 1, 3)), 5, 4); th.set(col=th.mix(n, srgb(*[c * .5 for c in team]), srgb(*team)), rough=.75, sheen=.4); th = th.m
    a = reel(-10.6, -5.2, z, 3.6, 8.0, th); a = reel(-10.6, -5.2, a, 3.0, 6.4, th); b = reel(10.4, -5.6, z, 4.0, 9.0, th); c = reel(4.6, 5.0, z + 11.1, 2.8, 8.6, th)
    dome = [(2.75, 0), (2.9, .1), (2.9, .5), (2.6, .7), (2.45, 3.2), (2.1, 4.4), (1.3, 5.2), (0, 5.5)]; lathe("thimble", dome, (10.4, -5.6, b), (0, 0, 0), 48, steel(nm + "st", (168, 170, 172), .26, (1, 1, 8)), e)
    lathe("cone", [(3.5, 0), (3.5, .25), (.12, 6.2), (0, 6.3)], (-10.6, -5.2, a), (0, 0, 0), 48, paint, e); tube("pole", [(4.6, 5, c), (4.6, 5, c + 7.4)], .16, brass, e)
    s = np.linspace(0, 1, 18); d = 1; fl = np.array([[(4.6 + d * 6.4 * q, 5 + .7 * math.sin(q * 6), c + 7.2 - .7 * q - w * (3.2 - 1.5 * q)) for w in (0, .5, 1)] for q in s]); mesh("flag", *rings(fl, closed=False, caps=(False, False)), True, th, e)
    # wall of blocks with a gate between the reels, pencils as guns, lit windows
    for x in (-6.0, -3.6, 3.6, 6.0):
        for i in range(3 if abs(x) < 5 else 2): box("bl", (2.35, 2.35, 2.35), (x + random.uniform(-.06, .06), -8.4 + random.uniform(-.1, .1), z + 1.18 + 2.36 * i), (0, 0, random.uniform(-3, 3)), .16, random.choice(grey), e)
    box("ruler", (10.4, 2.6, .5), (0, -8.4, z + 7.35), (0, 0, 1.5), .06, wd, e); box("gate", (4.6, .5, 6.8), (0, -7.9, z + 3.4), (0, 0, 0), .05, iron, e); box("slit", (.35, .1, 6.2), (0, -8.2, z + 3.4), (0, 0, 0), 0, warm, e)
    for x, y, h in ((-10.6, -5.2, a - 1.0), (10.4, -5.6, b + .9)):
        for g in (-1, 1): o = lathe("gun", [(.42, 0), (.42, 3.4), (.5, 3.5), (.5, 4.2), (.3, 4.2), (.3, 3.6), (0, 3.6)], (x + g * .9, y - 2.2, h), (78, 0, 14 * g), 24, iron, e)
    for q in (-52, -18, 20, 50):
        t = math.radians(q - 90); box("win", (1.15, .3, 2.1), (7.72 * math.cos(t), 1.5 + 7.72 * math.sin(t), z + 5.4 + (q % 3) * .3), (0, 0, q), .02, warm, e); box("sill", (1.7, .5, .3), (7.8 * math.cos(t), 1.5 + 7.8 * math.sin(t), z + 4.2 + (q % 3) * .3), (0, 0, q), .05, brass, e)
    for (x, y, h) in ((-10.6, -8.0, z + 3.6), (10.4, -8.8, z + 4.6), (4.6, 2.35, z + 15.4)): box("win", (.8, .5, 1.6), (x, y, h), (0, 0, 0), .02, warm, e)
    q = [(-10.6, -8.2, a - .2), (-6, -9.6, a - 4.6), (-1, -9.4, z + 10.4), (5, -9.8, z + 9.0), (10.4, -9.4, b - .3)]; tube("string", q, .06, iron, e)
    for i in range(1, 12):                                                                       # fairy lights along the string
        t = i / 12; k0 = min(int(t * 4), 3); f = t * 4 - k0; p = Vector(q[k0]).lerp(Vector(q[k0 + 1]), f); bpy.ops.mesh.primitive_uv_sphere_add(radius=.2, segments=12, ring_count=8); o = bpy.context.object; o.parent = e; o.location = p - Vector((0, 0, .1)); o.data.materials.append(warm)
    light("POINT", e.matrix_world @ Vector((0, 0, 0)), (0, 0, 0), 0, team); l = light("POINT", (0, -14, 9), (0, 0, 0), 150 * (S * k / .25) ** 2, (255, 150, 74), .8); l.parent = e; return e

# ---- aircraft ----------------------------------------------------------------------------------------------
def livery(tag, col):
    """The Talon's skin without number and stencils, wing and fin bands in the squad's colour."""
    keep = T.ORANGE, T.Sheet.text, T.Sheet.save, T.GREY, T.DARK, T.PALE; T.ORANGE = col; T.GREY, T.DARK, T.PALE = (58, 63, 70), (30, 34, 40), (84, 90, 96); T.Sheet.text = lambda *a, **k: None
    def save(s, n):
        for q in ([[(3.0, 2.35 * k), (12, 2.35 * k), (12, 2.95 * k), (3.0, 2.95 * k)] for k in (1, -1)] + [[(8.4, 1.55 * k), (12, 1.55 * k), (12, 3 * k), (8.4, 3 * k)] for k in (1, -1)] if s.top else [[(7.6, 1.15), (11, 1.15), (11, 1.75), (7.6, 1.75)]]): s.poly(q, col)
        keep[2](s, n.replace("jet_", tag + "_"))
    T.Sheet.save = save
    T.jet(); T.ORANGE, T.Sheet.text, T.Sheet.save, T.GREY, T.DARK, T.PALE = keep
def stripped(tag, burn):
    def build():
        jet(gear=False, burn=1.0)
        for im in bpy.data.images:
            n = os.path.basename(im.filepath)
            if n.startswith("jet_"): im.filepath = work(n.replace("jet_", tag + "_")); im.reload()
        m = bpy.data.materials.get("burn")
        if m and burn:
            for n in m.node_tree.nodes:
                if n.type == "MIX": n.inputs[6].default_value, n.inputs[7].default_value = srgb(*burn[0]), srgb(*burn[1])
    return build
def talon(team, at, nose, scale, bank):
    tag = ("fworm", "fcold")[team]
    if not os.path.exists(work(tag + "_top_col.png")): livery(tag, (RUST, COLD)[team])
    return place(stock("jet_" + tag, stripped(tag, None if team == 0 else ((226, 238, 255), (70, 140, 255)))), at, nose, scale=scale, bank=bank)

def prop(kind, team, at, nose, scale, bank):
    """A propeller plane of the game from its mesh: graphite metal, squad colour on nose, tail and bands. The open cockpit is empty."""
    key = f"prop_{kind}_{team}"
    def build():
        top = empty(key); V, F, o0 = [], {}, None
        for l in open(os.path.join(HERE, "../../../assets/meshes", kind + ".obj")):
            q = l.split()
            if not q: continue
            if q[0] == "o": o0 = q[1]
            elif q[0] == "v": x, y, z = map(float, q[1:4]); V.append((z + 5, x, y))                      # nose to -x, like the jets
            elif q[0] == "f": F.setdefault(o0, []).append([int(i.split("/")[0]) - 1 for i in q[1:]])
        G = painted(key + "g", (62, 67, 74), under=(168, 166, 160), rough=.32, metal=.55, chips=.6, scale=1.4, radius=.05); C = painted(key + "c", (RUST, COLD)[team], under=(150, 146, 140), rough=.34, metal=.2, chips=.6, scale=1.4, radius=.05, coat=.2)
        st, br, dk, ru = steel(key + "s", (156, 158, 162), .28, (1, 8, 1)), steel(key + "b", (178, 132, 70), .28, (1, 8, 1)), plain(key + "d", (16, 17, 19), .5), plain(key + "r", (24, 24, 25), .8)
        for n, f in F.items():
            slot = n.split("_")[2]; piece = n.split("_")[1]
            if slot in ("Skin", "Goggles", "Scarf", "Leather"): continue
            used = sorted({i for q in f for i in q}); ix = {v: i for i, v in enumerate(used)}
            mt = dict(Paint=G, Team=C if piece in ("tail", "engine") else G, Stripe=C, StripeMid=G, Trim=st, Steel=st, Hub=st, Brass=br, Dark=dk, Rubber=ru).get(slot, G); mesh(n, [V[i] for i in used], [[ix[i] for i in q] for q in f], True, mt, top, sharp=35)
        noses = [(0, .0)] if kind != "mallard" else [(-1.9, 1.15), (1.9, 1.15)]; front = {"comet": -4.4, "dart": -3.9, "mallard": -2.02}[kind] + 5
        blur = M(key + "blur"); tr = blur.n("ShaderNodeBsdfTransparent"); tc = blur.n("ShaderNodeTexCoord"); sx = blur.n("ShaderNodeSeparateXYZ"); blur.link(tc.outputs["Object"], sx.inputs[0]); an = blur.math("ARCTAN2", sx.outputs[1], sx.outputs[2]); w = blur.math("ABSOLUTE", blur.math("SINE", blur.math("ADD", an, .6))); mx = blur.n("ShaderNodeMixShader"); blur.set(col=srgb(150, 146, 138), rough=.4, metal=.5)
        blur.link(blur.rng(w, .55, 1, .04, .5), mx.inputs[0]); blur.link(tr.outputs[0], mx.inputs[1]); blur.link(blur.b.outputs[0], mx.inputs[2]); blur.link(mx.outputs[0], blur.out.inputs[0])
        for y, z in noses:
            cyl("disc", 1.75 if kind != "mallard" else 1.35, .02, (front - .12, y, z), (0, 90, 0), .004, 64, blur.m, top); lathe("spin", [(.34, 0), (.33, .15), (.2, .5), (0, .66)], (front - .02, y, z), (0, -90, 0), 32, br, top)
    return place(stock(key, build), at, nose, scale=scale, bank=bank)

def trail(pts, r0, r1, col=(196, 196, 200), seed=0, dens=.8, fade=1.0):
    """Smoke of a missile: a rough tube that swells and thins out behind it. pts from the missile backwards."""
    pts = [Vector(p) for p in pts]; n = 150; out = []; rng = np.random.default_rng(seed); ph = rng.uniform(0, 6, 6); u = []
    def at(t):                                                                                       # quadratic curve through three points
        a, b, c = pts; return a * ((1 - t) * (1 - t)) + b * (2 * t * (1 - t)) + c * (t * t)
    for i in range(n):
        t = i / (n - 1); p = at(t); d = (at(min(t + .01, 1)) - at(max(t - .01, 0))).normalized(); x = d.cross(Vector((0, 0, 1))).normalized(); y = x.cross(d); r = r0 + (r1 - r0) * t ** .7; an = np.arange(20) * math.tau / 20
        q = 1 + .22 * np.sin(3 * an + t * 60 + ph[0]) + .18 * np.sin(5 * an - t * 95 + ph[1]) + .16 * math.sin(t * 130 + ph[2]) + .12 * np.sin(2 * an + t * 210 + ph[3]); q = 1 + (q - 1) * min(1, t * 6); p = p + (x * math.sin(t * 19 + ph[4]) + y * math.cos(t * 15 + ph[5])) * r * .5 * t
        out.append([list(p + (x * math.cos(a) + y * math.sin(a)) * r * k) for a, k in zip(an, q)]); u += [t] * 20
    m = M("smoke%d" % seed); a = m.n("ShaderNodeAttribute"); a.attribute_name = "wear"; lw = m.n("ShaderNodeLayerWeight"); lw.inputs[0].default_value = .5; tr = m.n("ShaderNodeBsdfTransparent"); mx = m.n("ShaderNodeMixShader"); nz = m.noise(m.coord(), 2.0, 6, .6)
    k = m.math("MULTIPLY", m.math("POWER", m.math("SUBTRACT", 1, lw.outputs[1]), 1.5), m.math("MULTIPLY", m.rng(a.outputs["Fac"], 0, 1, dens, dens * (1 - fade)), m.rng(nz, .3, .65, .35, 1.1), True), True)
    m.set(col=srgb(*col), rough=1, sss=0); m.link(k, mx.inputs[0]); m.link(tr.outputs[0], mx.inputs[1]); m.link(m.b.outputs[0], mx.inputs[2]); m.link(mx.outputs[0], m.out.inputs[0])
    v, f = rings(np.array(out), caps=(False, False)); o = mesh("smoke", v, f, True, m.m, wear=u); o.visible_shadow = False; return o
def missile(at, to, bend, L, seed, hot=(255, 170, 84), s=.16, r=(.05, .30), dens=.8):
    """at: where it is, to: where it flies, L: how long the trail is, bend: how the trail curves"""
    at = Vector(at); d = (Vector(to) - at).normalized(); st, tip = plain("mst%d" % seed, (150, 150, 148), .35, .7), plain("mti%d" % seed, (60, 62, 66), .4, .6)
    o = lathe("msl", [(0, -3.2), (.42, -3.2), (.46, -3), (.46, 2.4), (.3, 3.3), (0, 3.9)], at, (0, 0, 0), 24, st); o.scale = (s,) * 3; o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    for i in range(4): a = i * 90; f = box("fin", (.95, .07, 1.1), (math.cos(math.radians(a)) * .75, math.sin(math.radians(a)) * .75, -2.6), (0, 0, a), .01, tip, o)
    fl = lathe("flame", [(.36, 0), (.42, -.8), (.24, -2.6), (0, -4.2)], (0, 0, -3.2), (0, 0, 0), 24, glow("fl%d" % seed, hot, 46), o); fl.visible_shadow = False
    b = at - d * s * 5; light("POINT", b - d * .1, (0, 0, 0), 40 * (s / .16) ** 2, hot, .06); trail([b, b - d * L * .5, b - d * L + Vector(bend)], *r, seed=seed, dens=dens)

# ---- the picture ---------------------------------------------------------------------------------------------
def scene():
    random.seed(8); world((40, 58, 104), .07); D = json.load(open(work("house.json")))["parts"]
    def grey(p, c, k=.62, s=.62): l = sum(c) / 3; k *= .30 if p['c'][1] > 112 else .6 if p['c'][1] > 60 and p['m'] == 'Plaster' else 1; return [min(255, (l + (x - l) * s) * k) for x in c]
    def room(p):
        x, y, z = p["c"][:3]
        if p["t"] > .3 or not (66 < x < 392 and -8 < z < 128): return False
        if y < 26 and 170 < x < 290 and z < 14: return False                                                    # under the table in front
        if y > 84 and abs(x - 224) < 40 and abs(z) < 40 and y < 116: return False                                 # the fan
        return not p["n"].startswith("Fort")
    house([p for p in D if room(p)], lambda q: q, grey)
    house([p for p in D if p["t"] < .3 and abs(p["c"][0] + 205) < 66 and abs(p["c"][2] - 14) < 25.5 and p["c"][1] < 30.4 and p["m"] != "Metal" and p["n"] != "Bridge"], lambda q: np.stack([246 + (q[..., 2] - 14), q[..., 1], -62 - (q[..., 0] + 205)], -1), lambda p, c: grey(p, c, .40 if p['m'] == 'Wood' else .34))
    # evening behind the panes: red low, blue high, the garden's trees dark in front of it
    sk = M("sky"); g = sk.n("ShaderNodeNewGeometry"); x = sk.n("ShaderNodeSeparateXYZ"); sk.link(g.outputs["Position"], x.inputs[0]); r = sk.n("ShaderNodeValToRGB"); cr = r.color_ramp; H = 90.0
    for i, (p, c) in enumerate(((0, (255, 104, 30)), (.20, (255, 128, 52)), (.34, (226, 108, 84)), (.50, (96, 96, 138)), (.70, (40, 62, 118)), (1, (16, 30, 72)))):
        q = cr.elements[i] if i < 2 else cr.elements.new(p); q.position = p; q.color = srgb(*c)
    n = sk.noise(sk.coord(scale=(.012, 1, .055)), 1.2, 8, .6, .6); sk.link(sk.math("ADD", sk.math("DIVIDE", x.outputs[2], H), sk.math("MULTIPLY", sk.math("SUBTRACT", n, .5), .30)), r.inputs[0]); sk.set(col=(0, 0, 0, 1), em=r.outputs[0], ems=2.2)
    box("sky", (900, 1, 400), P(226, 200, 900), (0, 0, 0), 0, sk.m); lf = M("leaf"); n = lf.noise(lf.coord(), 1.5, 8, .7); lf.set(col=lf.mix(n, srgb(10, 14, 14), srgb(26, 36, 30)), rough=.9, normal=lf.bump(n, .8, .3))
    for l in json.load(open(work("house.json.terrain.json"))):
        x, y, z = l["at"]
        if 125 < z < 500 and l["m"] in ("LeafyGrass", "Ground", "Grass") and not l.get("size"):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=l["r"] * S, location=P(x, y, z)); o = bpy.context.object; tx = bpy.data.textures.get("cl") or bpy.data.textures.new("cl", "CLOUDS"); tx.noise_scale = 1.0; d = o.modifiers.new("d", "DISPLACE"); d.texture = tx; d.strength = 1.3; d.texture_coords = "GLOBAL"; o.data.shade_smooth(); o.data.materials.append(lf.m)
    fort((242.5, 30.3, -4), 168, RUST, .92, 21); fort((206, 31.0, 26), 196, COLD, 1.12, 22)

def lights():
    # from the panes: cold; from the fire on the left: warm; a thin haze carries both
    light("AREA", P(290, 74, 116), P(240, 30, -20), 4200, (122, 162, 236), (28, 18)); light("AREA", P(158, 74, 116), P(215, 30, 0), 5200, (110, 150, 255), (26, 18))
    light("AREA", P(330, 44, -30), P(236, 40, 0), 9000, (255, 126, 50), 10); light("AREA", P(130, 60, -50), P(210, 40, 20), 2600, (96, 150, 255), 14)
    light("AREA", P(222, 100, -60), P(226, 30, 0), 260, (150, 170, 220), 20); light("POINT", P(224, 98, 0), (0, 0, 0), 260, (255, 178, 96), 1.2)

EYE, AIM = (230, 37, -78), (227.5, 50, 30)
def spot(u, v, d):
    """a point by its place in the picture (0..1 from the top left) and its distance in units"""
    e = P(*EYE); f = (P(*AIM) - e).normalized(); r = f.cross(Vector((0, 0, 1))).normalized(); w = r.cross(f); k = 36 / 33
    return e + (f + r * ((u - .5) * k * 2 / 3) + w * ((.5 - v) * k)) * d
def way(right, up, away): e = P(*EYE); f = P(*AIM) - e; f.z = 0; f.normalize(); return f.cross(Vector((0, 0, 1))) * right + Vector((0, 0, up)) + f * away

def battle(samples, W=960, H=1440, scale=100):
    scene(); lights()
    # orange flies to the right, blue to the left: u, v, distance, (right, up, away), size, bank
    talon(0, spot(.34, .26, 12), way(.74, .22, .66), .43, -50); talon(1, spot(.70, .362, 13), way(-.76, -.10, -.62), .40, 34)
    for kind, team, u, v, d, n, size, bank in (("comet", 0, .15, .062, 18, (.85, -.12, -.3), .36, 14), ("dart", 0, .545, .478, 32, (.8, .35, .4), .46, -50), ("mallard", 0, .66, .10, 25, (.7, -.3, -.55), .40, -30), ("comet", 0, .56, .30, 36, (.7, .5, .4), .44, -60), (None, 0, .09, .36, 30, (.8, .35, .4), .38, -52),
                                               ("comet", 1, .88, .225, 18, (-.8, .3, .45), .36, 46), ("dart", 1, .43, .05, 26, (-.8, -.35, .35), .46, 38), ("mallard", 1, .89, .075, 27, (-.8, .15, .4), .40, 36), ("comet", 1, .30, .385, 34, (-.75, .3, -.5), .42, 52), (None, 1, .52, .165, 32, (-.75, .35, .5), .40, 50)):
        (talon if kind is None else (lambda *a: prop(kind, *a)))(team, spot(u, v, d), way(*n), size, bank)
    k = spot(.34, .26, 12); light("AREA", k + way(-2.5, 3.5, -4), k, 380, (255, 214, 178), 3); light("AREA", k + way(1.5, -3, -2), k, 90, (255, 130, 60), 2)
    k = spot(.70, .362, 13); light("AREA", k + way(2.5, 4, -4), k, 700, (160, 204, 255), 3); light("AREA", k + way(-2, -2.5, -2), k, 60, (120, 170, 255), 2)
    def shot(u, v, d, u1, v1, d1, *a): p, q = spot(u, v, d), spot(u1, v1, d1); missile(p, q, *a)
    shot(.665, .235, 14.5, .95, .19, 14.5, way(-.3, -.5, 1.0), 4.8, 1, (255, 170, 84), .15); shot(.40, .435, 14.5, .05, .52, 16, way(.5, -.35, .6), 4.8, 2, (150, 198, 255), .15); shot(.78, .165, 26, .55, .13, 27, way(.5, -1.2, 0), 7, 3, (150, 198, 255), .17, (.06, .34))
    haze((90, 46, 34), (0, 0, 17), 0.0036, (220, 226, 255), .5)
    camera(P(*EYE), P(*AIM), 33, 12.5, 4.0); render(work("p_battle.png"), W, H, samples, scale, exposure=.2, bounces=4)
