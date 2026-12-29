"""Talon-7: twin-tail jet, our own shape. Nose at s = 0 pointing to -x, y sideways, z up, 10.2 long, 6.7 wide."""
from common import *
import textures as T

def skin(name, base="jet", ym=T.YM, side=True, rough=.40, metal=.35, chips=.5):
    """Projected panel lines and livery from textures.py over worn metallic paint."""
    m = M(name); tc = m.n("ShaderNodeTexCoord"); xyz = m.n("ShaderNodeSeparateXYZ"); m.link(tc.outputs["Object"], xyz.inputs[0])
    nrm = m.n("ShaderNodeSeparateXYZ"); m.link(tc.outputs["Normal"], nrm.inputs[0])
    def uv(b, lo, hi):
        c = m.n("ShaderNodeCombineXYZ"); m.link(m.rng(xyz.outputs[0], T.S0, T.S1), c.inputs[0]); m.link(m.rng(xyz.outputs[b], lo, hi), c.inputs[1]); return c.outputs[0]
    top = uv(1, -ym, ym); col = m.image(work(base + "_top_col.png"), top, "EXTEND").outputs[0]; line = m.image(work(base + "_top_line.png"), top, "EXTEND", True).outputs[0]
    if side:
        sd = uv(2, T.Z0, T.Z1); left = m.math("GREATER_THAN", nrm.outputs[1], 0); isside = m.math("LESS_THAN", m.math("ABSOLUTE", nrm.outputs[2]), .74)
        L, R = [m.image(work(f"{base}_side{q}_col.png"), sd, "EXTEND").outputs[0] for q in "LR"]
        col = m.mix(isside, col, m.mix(left, L, R)); line = m.mix(isside, line, m.image(work(base + "_sideL_line.png"), sd, "EXTEND", True).outputs[0])
    if side and False: pass
    v = m.coord(); fine = m.noise(v, 22, 8, .7); big = m.noise(v, 1.6, 6); streak = m.noise(m.coord(scale=(.6, 7, 7)), 2.2, 6, .6)
    wear = m.n("ShaderNodeAttribute"); wear.attribute_name = "wear"
    e = m.math("ADD", m.math("MULTIPLY", m.edge(.035), 5), wear.outputs["Fac"])
    chip = m.rng(m.math("ADD", e, m.math("MULTIPLY", m.math("SUBTRACT", fine, .5), 2.4)), 1.32 - chips, 1.40 - chips)
    seam = m.rng(line, .1, .42, 1, 0)
    # dirt runs aft of seams, sheets differ a little in tone
    c = m.mix(m.rng(streak, .42, .72, 0, .38), col, tuple(x for x in srgb(26, 24, 22)))
    c = m.mix(m.rng(big, .35, .7, 0, .22), c, srgb(196, 198, 196), "OVERLAY")
    c = m.mix(m.math("MULTIPLY", seam, .8), c, srgb(12, 12, 13)); c = m.mix(chip, c, srgb(176, 176, 176))
    m.set(col=c, metal=m.rng(chip, 0, 1, metal, 1), rough=m.math("ADD", m.rng(streak, .3, .7, -.06, .14), m.rng(fine, .3, .7, rough - .03, rough + .05)), coat=.12, coatr=.25)
    m.set(normal=m.bump(line, .9, .010, m.bump(m.math("MULTIPLY", chip, -1), .3, .006))); return m.m

def surface(name, v, le, te, thick, place, mat, parent, nc=26, nv=40, tipround=.05, wear=1.0):
    """Tapered wing with a real airfoil. le(v), te(v), thick(v) along the span, place(s, v, h) -> xyz."""
    vs = np.unique(np.concatenate([v, np.linspace(v[0], v[-1], nv)])); end = v[-1]
    c = .5 * (1 - np.cos(np.linspace(0, math.pi, nc))); prof = 5 * (.2969 * np.sqrt(c) - .126 * c - .3516 * c ** 2 + .2843 * c ** 3 - .1015 * c ** 4)
    ring = [(a, p) for a, p in zip(c, prof)] + [(a, -p * .8) for a, p in zip(c[-1:0:-1], prof[-1:0:-1])]
    rs, w = [], []
    for q in vs:
        k = math.sqrt(max(.02, 1 - max(0, (q - (end - tipround)) / tipround) ** 2)); L, Tt = le(q), te(q); d = (1 - k) * .4 * tipround
        for a, h in ring: rs.append(place(L + d + (Tt - L - 2 * d) * a, q, h * thick(q) * k)); w.append(wear * (max(0, .52 - a * 16) + max(0, (a - .985) * 20) + max(0, .5 - (end - q) * 12)))
    vv, f = rings(np.array(rs).reshape(len(vs), len(ring), 3)); w += [0, wear * .5]
    return mesh(name, vv, f, True, mat, parent, w, 50)

def lerp(pts):
    a = np.array(pts, float); return lambda v: float(np.interp(v, a[:, 0], a[:, 1]))

def jet(parent=None, gear=True, burn=0.0, missiles=True, pilot=True, livery="jet"):
    root = empty("talon", parent=parent); hull = skin("jetskin", livery)
    dark = plain("jetdark", (16, 17, 19), .55); black = plain("jetblack", (9, 9, 10), .35)
    bare = steel("jetbare", (120, 118, 116), .30, (1, 40, 40)); hot = M("nozzle"); v = hot.coord(); n = hot.noise(hot.coord(scale=(1, 9, 9)), 3)
    g = hot.n("ShaderNodeSeparateXYZ"); hot.link(v, g.inputs[0]); t = hot.rng(g.outputs[0], 8.75, 10.0)
    cr = hot.n("ShaderNodeValToRGB"); hot.link(hot.math("ADD", t, hot.rng(n, .3, .7, -.1, .1)), cr.inputs[0]); el = cr.color_ramp.elements
    el[0].color = srgb(120, 116, 112); el[1].color = srgb(52, 48, 50); el[1].position = 1
    for p, c in ((.25, (142, 118, 88)), (.45, (112, 78, 74)), (.62, (72, 74, 104)), (.8, (60, 58, 62))): x = el.new(p); x.color = srgb(*c)
    hot.set(col=cr.outputs[0], metal=1, rough=.36); hot = hot.m
    S = (1, -1)
    # -- blended body
    def solid(rs, name): vv, f = rings(rs); return mesh(name, vv, f)
    body = [solid(loft([(0, 0, -.115, .004, .004, .004, 2), (.06, 0, -.112, .055, .055, .055, 2), (.35, 0, -.10, .155, .155, .155, 2), (.62, 0, -.09, .215, .215, .22, 2), (1.0, 0, -.07, .275, .27, .29, 2.1), (1.55, 0, -.05, .345, .35, .37, 2.3), (2.02, 0, -.05, .395, .41, .42, 2.5),
        (2.8, 0, -.05, .43, .44, .45, 2.6), (3.6, 0, -.04, .46, .56, .45, 2.5), (4.2, 0, -.03, .50, .63, .44, 2.4), (5.2, 0, -.03, .56, .58, .42, 2.4), (6.6, 0, -.03, .56, .46, .40, 2.6), (8.0, 0, -.02, .40, .34, .30, 2.4), (9.0, 0, 0, .2, .2, .16, 2.2), (9.55, 0, .02, .07, .09, .07, 2)]), "f")]
    for s in S:
        nac = solid(loft([(2.9, .80 * s, -.07, .335, .47, .48, 7), (4.0, .80 * s, -.07, .345, .47, .48, 7), (5.2, .77 * s, -.06, .40, .45, .47, 4.5), (6.4, .70 * s, -.03, .45, .43, .45, 3.0), (7.6, .62 * s, 0, .455, .425, .425, 2.3), (8.4, .585 * s, 0, .43, .41, .41, 2), (8.85, .57 * s, 0, .405, .395, .395, 2)], per=8, k=96), "n")
        # raked lip, then the duct
        cut = box("c", (3, 2, 3), (0, 0, 0), bevel=0); cut.matrix_world = Matrix.Translation((3.38, .8 * s, -.05)) @ Euler((0, math.radians(-24), 0)).to_matrix().to_4x4() @ Matrix.Translation((-1.5, 0, 0)); bpy.context.view_layer.update(); boolean(nac, cut)
        duct = solid(loft([(2.5, .80 * s, -.07, .295, .43, .44, 8), (4.0, .80 * s, -.07, .295, .42, .43, 7), (5.0, .76 * s, -.06, .33, .36, .36, 3), (5.6, .74 * s, -.05, .33, .34, .34, 2)], k=96), "d"); boolean(nac, duct)
        body.append(nac)
        # glove from the canopy sill over the intakes to the wing, and the tail boom
        gl = solid(np.array([[(a, y * s, z) for a, y, z in ring] for ring in glove()]), "g"); body.append(gl)
        body.append(solid(loft([(6.6, 1.06 * s, .16, .10, .10, .10, 4), (7.4, 1.10 * s, .14, .13, .15, .14, 4), (9.0, 1.10 * s, .12, .11, .13, .12, 4), (9.75, 1.10 * s, .12, .05, .07, .07, 3)]), "b"))
    b = blend(body, .0125, 10); b.name = "body"; b.data.materials.clear(); b.data.materials.append(hull); b.data.shade_smooth(); b.parent = root
    # -- wings, stabilators, fins
    for s in S:
        le = lerp([(.95, 4.03), (2.55, 5.50), (2.551, 5.42), (3.1, 5.93), (3.36, 6.35)]); te = lerp([(.95, 7.35), (2.12, 7.42), (3.1, 7.48), (3.36, 7.36)])
        surface("wing", [.95, 2.55, 2.551, 3.1, 3.36], le, te, lerp([(.95, .22), (3.36, .055)]), lambda a, q, h, s=s: (a, q * s, .285 - (q - .95) * .02 + h), hull, root, tipround=.03)
        le = lerp([(1.17, 8.32), (1.75, 8.86), (1.751, 8.72), (2.55, 9.52)]); te = lerp([(1.17, 9.86), (2.55, 10.08)])
        surface("stab", [1.17, 1.75, 1.751, 2.55], le, te, lerp([(1.17, .10), (2.55, .035)]), lambda a, q, h, s=s: (a, q * s, .10 + h), hull, root, tipround=.03)
        le = lerp([(.12, 7.28), (.34, 7.62), (2.2, 8.98), (2.36, 9.25)]); te = lerp([(.12, 9.35), (1.6, 9.62), (2.2, 9.70), (2.36, 9.68)]); ca = math.radians(9)
        surface("fin", [.12, .34, 2.2, 2.36], le, te, lerp([(.12, .13), (2.36, .04)]), lambda a, q, h, s=s: (a, s * (1.10 + math.sin(ca) * q) + h, math.cos(ca) * q + .08), hull, root, tipround=.03)
        lathe("pod", [(.002, 0), (.018, .08), (.026, .2), (.026, .7), (.018, .85), (.002, .9)], (9.0, s * (1.10 + math.sin(ca) * 2.37), math.cos(ca) * 2.37 + .08), (0, 90, 0), 24, painted("podp", (46, 52, 59)), root)
        # nozzles: petals over a dark throat
        nz = empty("nz", (0, .57 * s, 0), parent=root); K = 15
        ringprof = [(.392, 8.80), (.40, 8.86), (.385, 8.95)]
        o = lathe("nring", ringprof + [(.33, 8.95), (.33, 8.80)], mat=bare, parent=nz, k=96); o.rotation_euler = (0, math.radians(90), 0)
        for i in range(K):
            a = 2 * math.pi * i / K; h = math.pi / K * .9; rs = []
            for x, r in ((8.92, .372), (9.15, .378), (9.45, .345), (9.78, .285), (9.80, .272), (9.45, .32), (9.12, .345), (8.92, .345)):
                rs.append([(x, (r - .012 * abs(q) ** 2) * math.cos(a + q * h), (r - .012 * abs(q) ** 2) * math.sin(a + q * h)) for q in np.linspace(-1, 1, 7)])
            v0, f0 = rings(np.array(rs), closed=False, caps=(False, False)); k7 = 7; n8 = len(rs)
            f0 += [((n8 - 1) * k7 + j, (n8 - 1) * k7 + j + 1, j + 1, j) for j in range(k7 - 1)]
            for j in (0, k7 - 1): f0.append([r * k7 + j for r in range(n8)])
            o = mesh("petal", v0, f0, True, hot, nz, sharp=40); o.matrix_parent_inverse.identity()
        lathe("throat", [(.34, 8.95), (.33, 9.4), (.27, 9.78)], mat=black, parent=nz, k=48, closed=True).rotation_euler = (0, math.radians(90), 0)
        core = M("burn"); tc = core.n("ShaderNodeTexCoord"); xx = core.n("ShaderNodeSeparateXYZ"); core.link(tc.outputs["Object"], xx.inputs[0])
        rad = core.math("SQRT", core.math("ADD", core.math("POWER", xx.outputs[0], 2), core.math("POWER", xx.outputs[1], 2)))
        core.set(col=(.01, .01, .01, 1), em=core.mix(core.rng(rad, .05, .3), srgb(255, 214, 160), srgb(255, 96, 22)), ems=core.rng(rad, .02, .31, 26 * burn + .02, 4 * burn)); 
        lathe("core", [(.0, 0), (.1, .0), (.2, .0), (.33, .0)], (9.02, .57 * s, 0), (0, 90, 0), 48, core.m, root)
        for r in (.12, .22): 
            tr = lathe("flame", [(r + .012, 0), (r, .05), (r - .012, 0)], (9.1, .57 * s, 0), (0, 90, 0), 48, bare, root)
        lathe("fan", [(.0, 0), (.09, .09), (.34, .1)], (4.75, .76 * s, -.06), (0, 90, 0), 32, dark, root)
        for i in range(18):
            a = i * math.pi / 9; box("blade", (.012, .07, .24), (4.70, .76 * s + .21 * math.sin(a), -.06 + .21 * math.cos(a)), (-math.degrees(a), 0, 25), 0, bare, root)
    # -- cockpit: tub, seat, pilot, glass
    zc = .33
    prof = [(1.86, .02, .03), (2.0, .20, .12), (2.25, .285, .30), (2.55, .325, .46), (2.95, .345, .535), (3.35, .335, .52), (3.75, .285, .42), (4.05, .19, .33), (4.25, .05, .27)]
    ps = np.array(prof); ss = np.linspace(1.86, 4.25, 60); W, H = [PchipInterpolator(ps[:, 0], ps[:, i])(ss) for i in (1, 2)]; sill = np.interp(ss, [1.86, 2.4, 3.3, 4.25], [.30, .33, .40, .53])
    ang = np.linspace(0, math.pi, 33)
    def shell(grow, i0=0, i1=60): return np.array([[(ss[i], (W[i] + grow) * math.copysign(abs(math.cos(a)) ** .85, math.cos(a)), sill[i] - .03 + (max(.02, H[i] * 1.0 - (sill[i] - .30)) + grow + .03) * abs(math.sin(a)) ** .9) for a in ang] for i in range(i0, i1)])
    gl = glass("canopy", (236, 214, 176), 0, .78)
    vv, f = rings(shell(0), closed=False, caps=(False, False)); mesh("canopy", vv, f, True, gl, root)
    frame = painted("frame", (38, 42, 47), chips=.45)
    for a, bb in ((11, 13), (33, 35), (55, 58)):
        vv, f = rings(shell(.012, a, bb + 1), closed=False, caps=(False, False)); o = mesh("bow", vv, f, True, frame, root); m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = .03; m.offset = -.6
    for s in S:                                                                                   # sill rail
        tube("sill", [(ss[i], s * (W[i] + .004), sill[i] + .0) for i in range(2, 60, 3)], .020, frame, root)
    tub = [[(x, w * q, .28 if abs(q) == 1 else -.02) for q in (-1, -.98, .98, 1)] for x, w in ((2.0, .2), (2.5, .3), (3.9, .24))]
    mesh("tub", *rings(np.array([[(ss[i], W[i] * .96 * math.cos(a), sill[i] - .02 - .10 * math.sin(a)) for a in ang] for i in range(1, 59)]), closed=False, caps=(False, False)), True, dark, root)
    box("dash", (.22, .46, .2), (2.42, 0, .40), (0, 12, 0), .04, dark, root); hud = box("hud", (.012, .15, .17), (2.42, 0, .56), (0, 28, 0), .004, glass("hudg", (150, 210, 160), 0, .7), root)
    if pilot:
        seat = plain("seat", (24, 25, 27), .6); box("seat", (.13, .34, .56), (3.32, 0, .50), (0, 12, 0), .05, seat, root); box("head", (.10, .24, .14), (3.36, 0, .77), (0, 12, 0), .03, painted("hr", (196, 84, 24)), root)
        suit = plain("suit", (74, 78, 64), .8); hel = painted("hel", (214, 210, 198), chips=.35, rough=.25, coat=.5)
        mesh("torso", *rings(loft([(0, 0, 0, .13, .10, .10, 3), (.18, 0, 0, .17, .11, .11, 3), (.34, 0, 0, .15, .10, .10, 3), (.40, 0, 0, .06, .06, .06, 2)], k=32)), True, suit, root).matrix_local = Matrix.Translation((3.17, 0, .28)) @ Euler((0, math.radians(-80), 0)).to_matrix().to_4x4()
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=.125, location=(3.10, 0, .74)); o = bpy.context.object; o.scale = (1.08, .92, 1.0); o.data.materials.append(hel); o.data.shade_smooth(); o.parent = root
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=.125, location=(3.085, 0, .735)); o = bpy.context.object; o.scale = (1.04, .94, .72); o.data.materials.append(plain("visor", (14, 12, 10), .06, coat=1)); o.data.shade_smooth(); o.parent = root
        box("mask", (.09, .10, .09), (2.985, 0, .665), (0, 20, 0), .03, plain("mask", (30, 32, 34), .5), root)
    light("POINT", (2.75, 0, .52), (0, 0, 0), 1.6, (255, 190, 120), .05, name="cockpit").parent = root
    # -- small things: pitot, probes, antennas, gun port, lights
    lathe("pitot", [(.018, 0), (.012, .1), (.006, .5), (.001, .52)], (.03, 0, -.112), (0, -90, 0), 16, bare, root)
    for x, z in ((1.1, -.30), (4.7, -.47)): box("ant", (.13, .012, .10), (x, 0, z - .04), (0, 20, 0), .004, dark, root)
    box("ant", (.18, .014, .13), (4.75, 0, .63), (0, 25, 0), .005, dark, root)
    for s in S:
        lathe("nav", [(.0, 0), (.02, .01), (.03, .04), (.0, .1)], (6.0, 3.18 * s, .25), (0, 90, 0), 16, glow("nav", (255, 120, 30) if s > 0 else (120, 255, 190), 6), root)
    cyl("gun", .035, .3, (4.02, -1.02, .30), (0, 90, 0), .008, 20, black, root)
    if missiles: 
        for s in S:
            box("pylon", (1.1, .055, .20), (5.95, 1.95 * s, .17), (0, 0, 0), .02, hull, root)
            for d in (-.16, .16): missile(root, (4.95, (1.95 + d) * s, .02))
            box("rail", (1.0, .34, .05), (5.95, 1.95 * s, .075), (0, 0, 0), .015, painted("rail", (60, 64, 68)), root)
            missile(root, (4.7, .98 * s, -.52), 1.15)
    if gear: landing(root, hull, bare, dark)
    return root

def glove():
    rs = []
    for x, y0, y1, zt in ((2.55, .30, .40, .30), (2.9, .30, .52, .34), (3.3, .3, .72, .37), (3.7, .3, .98, .385), (4.1, .3, 1.12, .395), (5.5, .3, 1.16, .40), (7.0, .3, 1.16, .36), (8.0, .2, 1.12, .26)):
        th = .055 if x < 4 else .10; r = []
        for a in np.linspace(0, 2 * math.pi, 40, endpoint=False):
            c, s = math.cos(a), math.sin(a); cy, hw = (y0 + y1) / 2 - .1, (y1 - y0) / 2 + .1; r.append((x, cy + hw * math.copysign(abs(c) ** .6, c), zt - .08 + th * s * (1.0 if s > 0 else 1.6)))
        rs.append(r)
    return rs

def missile(parent, at, k=1.0):
    r = empty("aam", at, scale=k, parent=parent); w = painted("mw", (196, 196, 188), chips=.35, dirt=.5); o = painted("mo", (214, 88, 22), chips=.4); d = plain("mg", (24, 25, 28), .15, coat=1)
    lathe("tip", [(.002, 0), (.03, .03), (.05, .09), (.058, .16)], (0, 0, 0), (0, 90, 0), 32, d, r)
    lathe("bod", [(.058, .16), (.06, .18), (.06, 1.9), (.05, 1.95)], (0, 0, 0), (0, 90, 0), 32, w, r)
    lathe("band", [(.0605, .52), (.0615, .53), (.0615, .62), (.0605, .63)], (0, 0, 0), (0, 90, 0), 32, o, r, closed=True); lathe("band", [(.0605, 1.3), (.0615, 1.31), (.0615, 1.35), (.0605, 1.36)], (0, 0, 0), (0, 90, 0), 32, d, r, closed=True)
    for x, L, sp in ((.30, .20, .15), (1.62, .30, .19)):
        for a in (45, 135, 225, 315):
            q = math.radians(a); pts = [(x, .05), (x + L * .75, sp), (x + L, sp), (x + L, .05)]
            v = [(px, py * math.cos(q) - t * math.sin(q), py * math.sin(q) + t * math.cos(q)) for t in (-.007, .007) for px, py in pts]
            mesh("mf", v, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3)], False, w if x < 1 else d, r)

def wheel(parent, at, r, w):
    rub = M("tyre"); n = rub.noise(rub.coord(), 9); rub.set(col=rub.mix(n, srgb(20, 20, 21), srgb(48, 46, 44)), rough=.72); hub = painted("hub", (176, 178, 176), chips=.5)
    lathe("tyre", [(r * .62, -w * .42), (r * .86, -w * .5), (r * .96, -w * .36), (r, -w * .12), (r * .985, -w * .10), (r * .985, w * -.06), (r, -w * .04), (r, w * .04), (r * .985, w * .06), (r * .985, w * .10), (r, w * .12), (r * .96, w * .36), (r * .86, w * .5), (r * .62, w * .42), (r * .62, -w * .42)], at, (90, 0, 0), 64, rub.m, parent, closed=True, sharp=28)
    lathe("hub", [(0, -w * .28), (r * .2, -w * .28), (r * .25, -w * .2), (r * .5, -w * .24), (r * .58, -w * .40), (r * .64, -w * .40), (r * .64, w * .40), (r * .58, w * .40), (r * .5, w * .24), (r * .25, w * .2), (r * .2, w * .28), (0, w * .28)], at, (90, 0, 0), 48, hub, parent, sharp=28)

def landing(root, hull, bare, dark):
    G = -1.28; chrome = plain("oleo", (210, 212, 214), .12, 1); leg = painted("leg", (186, 188, 186), chips=.45)
    wheel(root, (1.95, .0, G + .24), .24, .16)
    cyl("nl", .042, .5, (1.92, 0, -.62), (0, 4, 0), .01, 24, leg, root); cyl("no", .026, .3, (1.94, 0, -.86), (0, 4, 0), .005, 20, chrome, root)
    box("fork", (.05, .24, .04), (1.95, 0, -.90), (0, 0, 0), .012, leg, root)
    for s in (1, -1): box("tine", (.05, .022, .18), (1.95, .11 * s, -.98), (0, 0, 0), .008, leg, root)
    tube("brace", [(1.93, 0, -.62), (2.45, 0, -.42)], .02, leg, root); lamp = glow("taxi", (255, 226, 180), 30)
    cyl("lampb", .06, .05, (1.86, 0, -.66), (0, 90, 0), .01, 24, dark, root); cyl("lamp", .048, .012, (1.832, 0, -.66), (0, 90, 0), .003, 24, lamp, root)
    box("nd", (.62, .014, .22), (2.08, .22, -.55), (14, 0, 0), .006, hull, root); box("nd", (.62, .014, .22), (2.08, -.22, -.55), (-14, 0, 0), .006, hull, root)
    for s in (1, -1):
        wheel(root, (6.15, 1.12 * s, G + .31), .31, .22)
        cyl("ml", .055, .62, (6.1, .98 * s, -.62), (-6 * s, 3, 0), .01, 24, leg, root); cyl("mo", .036, .3, (6.12, 1.0 * s, -.88), (-6 * s, 3, 0), .005, 20, chrome, root)
        box("axle", (.10, .22, .10), (6.13, 1.02 * s, G + .31), (0, 0, 0), .02, leg, root)
        tube("mb", [(6.1, .98 * s, -.6), (5.55, .85 * s, -.38)], .026, leg, root); tube("hose", [(6.05, 1.03 * s, -.4), (6.0, 1.08 * s, -.7), (6.08, 1.05 * s, -.92)], .009, dark, root)
        box("md", (.85, .016, .34), (6.1, .70 * s, -.62), (10 * s, 0, 0), .006, hull, root)

if __name__ == "__main__":
    import sys
    sc = reset(); r = jet(burn=1); a = sys.argv[1:] or ["front"]
    f = M("floor"); f.set(col=srgb(70, 72, 76), rough=.35); box("floor", (200, 200, .1), (5, 0, -1.33), bevel=0, mat=f.m)
    world((120, 140, 170), .35); light("AREA", (-4, 6, 7), (5, 0, 0), 900, (255, 214, 170), 4); light("AREA", (12, -8, 6), (5, 0, 0), 900, (150, 190, 255), 5)
    V = dict(front=((-5.2, 5.0, 1.6), (4.6, 0, .1), 50), rear=((15, 6, 3.0), (6, 0, .3), 45), top=((5, .01, 16), (5, 0, 0), 45), side=((4.8, 14, .5), (4.8, 0, .4), 42))
    for n in a: camera(*V[n]); render(work(f"jet_{n}.png"), 1280, 720, 40)
