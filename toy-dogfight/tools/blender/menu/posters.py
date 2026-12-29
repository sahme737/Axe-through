"""Three film posters, painted from Blender scenes: python3 posters.py storm|duck|bones|battle [samples] ; then paint.py for brush and lettering."""
from common import *
import random
from jet import jet
from battle import battle
W, H = 960, 1440
flyer = lambda b=1.0: stock("jet_fly", lambda: jet(gear=False, burn=1.0))

def wood(name, col, ring=1.0, chips=.5, scale=(1, 7, 7)):
    m = M(name); v = m.coord(scale=scale); n = m.noise(v, 2.2, 8, .62, 1.2); f = m.noise(m.coord(), 9, 8, .7); e = m.edge(.05)
    c = m.mix(m.rng(n, .3, .7), srgb(*[x * .55 for x in col]), srgb(*col)); chip = m.rng(m.math("ADD", m.math("MULTIPLY", e, 5), m.math("MULTIPLY", m.math("SUBTRACT", f, .5), 2.4)), 1.2 - chips, 1.4 - chips)
    m.set(col=m.mix(chip, c, srgb(176, 140, 98)), rough=m.rng(f, .3, .7, .38, .62), coat=.1); m.set(normal=m.bump(n, .25, .01)); return m.m

def storm(samples):
    """Fortress of toy blocks on the shop floor at night, searchlights, and the tin general behind it."""
    random.seed(11); s = bpy.context.scene; world((20, 34, 62), .10)
    cols = [(126, 58, 44), (54, 74, 92), (150, 128, 88), (72, 82, 66), (92, 66, 48), (140, 92, 46)]
    ms = [wood(f"bl{i}", c) for i, c in enumerate(cols)]; dk = painted("iron", (40, 42, 46), chips=.5); brass = steel("brass", (176, 128, 66), .28, (1, 1, 20))
    fl = M("boards"); v = fl.coord(scale=(.05, .55, 1)); n = fl.noise(fl.coord(scale=(.08, 1.4, 1)), 3, 8, .6, 1); br = fl.n("ShaderNodeTexBrick"); br.inputs["Scale"].default_value = 1; br.inputs["Mortar Size"].default_value = .012
    fl.link(fl.coord(scale=(.05, .3, 1), rot=(0, 0, 90)), br.inputs[0]); fl.set(col=fl.mix(n, srgb(34, 24, 18), srgb(82, 58, 40)), rough=fl.rng(n, .3, .7, .22, .42), normal=fl.bump(br.outputs["Fac"], .5, .05))
    box("floor", (300, 300, 1), (0, 0, -.5), bevel=0, mat=fl.m)
    def block(x, y, z, a=1.6, b=1.6, h=1.6, m=None, t=2.0): return box("bl", (a, b, h), (x + random.uniform(-.05, .05), y + random.uniform(-.08, .08), z + h / 2), (0, 0, random.uniform(-t, t)), .07, m or random.choice(ms))
    def tower(x, y, n, w=2):
        for i in range(n):
            for a in range(w):
                for b in range(w): block(x + (a - (w - 1) / 2) * 1.64, y + (b - (w - 1) / 2) * 1.64, i * 1.62)
        box("slab", (w * 1.64 + .7, w * 1.64 + .7, .3), (x, y, n * 1.62 + .15), (0, 0, random.uniform(-2, 2)), .06, ms[4])
        for a in np.linspace(-1, 1, w + 1):
            for b in np.linspace(-1, 1, w + 1):
                if max(abs(a), abs(b)) == 1: block(x + a * (w * .82 - .1), y + b * (w * .82 - .1), n * 1.62 + .3, .8, .8, .9)
        return n * 1.62 + .3
    tw = [(-7.6, 0, 6, 2), (7.2, .4, 7, 2), (-5.4, 4.5, 9, 2), (5.0, 5, 6, 2), (-1.2, 7.5, 7, 3)]; tops = [(x, y, tower(x, y, n, w)) for x, y, n, w in tw]
    for i in range(-3, 4):                                                                                       # front wall and gate
        for z in range(4 if abs(i) > 0 else 0):
            block(i * 1.9, -.6, z * 1.62, 1.86, 1.5, 1.6)
        if i % 2: block(i * 1.9, -.6, 4 * 1.62, 1.0, 1.0, 1.1)
    box("lintel", (5.4, 1.7, .9), (0, -.6, 3.9), (0, 0, 1), .08, ms[2]); box("gate", (1.9, .3, 3.9), (0, -.5, 1.95), (0, 0, 0), .05, dk)
    for x, y, zt in tops[:4]:                                                                                     # cotton-reel guns
        cyl("reel", .5, 1.0, (x, y - .4, zt + .6), (0, 90, 0), .05, 32, brass); lathe("barrel", [(.2, 0), (.28, .1), (.2, .3), (.16, 1.9), (.21, 1.95), (.21, 2.2), (.12, 2.2)], (x, y - .5, zt + .8), (66, 0, 30 if x < 0 else -30), 32, dk)
    x, y, zt = tops[2]; cone = lathe("spire", [(2.3, 0), (2.15, .15), (.1, 4.2), (.0, 4.3)], (x, y, zt), (0, 0, 0), 48, painted("spire", (108, 44, 34), chips=.5)); tube("pole", [(x, y, zt + 4.2), (x, y, zt + 6.6)], .06, brass)
    fv = [(x + a * 2.6, y + .35 * math.sin(a * 5), zt + 6.4 - .2 * a - b * (1.2 - .3 * a)) for a in np.linspace(0, 1, 16) for b in (0, .5, 1)]; mesh("flag", *rings(np.array(fv).reshape(16, 3, 3), closed=False, caps=(False, False)), True, plain("flag", (170, 70, 26), .8))
    warm = glow("win", (255, 158, 62), 14)
    for x, z in ((-7.0, 4.2), (7.8, 6), (-5.0, 11), (-1.6, 8.8), (4.4, 7.4), (.6, 7.0)):                          # lit slits
        yy = {-7.0: -1.72, 7.8: -1.32, -5.0: 2.76, -1.6: 4.95, 4.4: 3.26, .6: 4.95}[x]; box("slit", (.28, .1, .8), (x, yy, z), (0, 0, 0), 0, warm)
    # the shop: shelves in the dark, boxes, a hanging lamp
    for sx in (-1, 1):
        for i in range(7): box("shelf", (1.2 if sx else 1, 70, .8), (sx * 27, 30, i * 9), (0, 0, 0), .1, dk)
        for i in range(34):
            h = random.uniform(3, 7); z = random.randint(0, 5) * 9 + .4; box("toybox", (5, random.uniform(3, 7), h), (sx * 29, random.uniform(0, 60), z + h / 2), (0, 0, random.uniform(-9, 9)), .08, random.choice(ms))
    # -- the tin general, waist up, behind the walls
    from general import general; general((1.0, 26, 25.8), 7.0, 16); light("AREA", (3.5, 9, 20), (1.0, 22, 33), 4200, (255, 150, 84), 4)
    for sx in (-1, 1): light("SPOT", (1.0 + sx * 1.6, 21.4, 32.9), (sx * 10, -34, 2), 26000, (255, 130, 40), .3, 9, .6, vol=1.4)
    light("AREA", (1.0, 13.5, 19), (1.0, 22, 32), 1500, (255, 150, 70), 6); light("AREA", (-12, 10, 40), (1, 24, 34), 2600, (150, 184, 255), 5)
    # searchlights
    for (x, y, zt), to in zip(tops[:4], ((-24, 8, 50), (25, 10, 50), (-16, 20, 70), (17, 4, 60))):
        d = (Vector(to) - Vector((x, y, zt + 2))).normalized(); light("SPOT", Vector((x + .9, y - .6, zt + 1.5)) + d * 1.1, to, 120000, (255, 226, 178), .25, 7.5, .25, vol=5)
        o = lathe("lampb", [(.3, -.6), (.75, -.2), (.8, .6), (.85, .7), (.72, .7), (.7, .5)], (x + .9, y - .6, zt + 1.5), (0, 0, 0), 32, dk, closed=True); o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); o = cyl("lens", .7, .05, Vector((x + .9, y - .6, zt + 1.5)) + d * .62, (0, 0, 0), .01, 32, glow("lens", (255, 230, 190), 40)); o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    light("AREA", (-14, 52, 40), (0, 20, 18), 15000, (110, 160, 255), (26, 30)); light("AREA", (24, 44, 30), (0, 20, 18), 9000, (255, 120, 50), (14, 26)); light("AREA", (-26, -22, 24), (0, 4, 6), 2600, (120, 160, 230), 16); light("POINT", (0, 3.0, 9), (0, 0, 0), 1600, (255, 140, 60), 1.5)
    light("AREA", (22, -22, 9), (0, 2, 7), 4200, (255, 168, 96), 9)
    j = flyer(); place(j, (2.7, -18.0, 6.9), (-.60, .68, .36), scale=.62, bank=-38); light("AREA", (-3, -27, 12), (2.7, -18, 6.9), 2600, (200, 216, 255), 3); light("AREA", (9, -22, 3), (2.7, -18, 6.9), 500, (255, 170, 100), 3)
    haze((90, 110, 80), (0, 25, 39.9), .0045, aniso=.55)
    camera((1.5, -34, 2.2), (.3, 6, 15.2), 33, (0, 0, 8), 5.6); render(work("p_storm.png"), W, H, samples, exposure=.2, bounces=4)

def duck(samples):
    """A pirate galleon in a storm in the bath."""
    random.seed(5); world((36, 58, 78), .10)
    bpy.ops.mesh.primitive_plane_add(size=2); sea = bpy.context.object; o = sea.modifiers.new("o", "OCEAN"); o.geometry_mode = "GENERATE"; o.spatial_size = 60; o.repeat_x = 3; o.repeat_y = 3; o.resolution = 17; o.viewport_resolution = 17; o.wave_scale = 4.8; o.choppiness = 1.25; o.wind_velocity = 17; o.wave_alignment = .35; o.random_seed = 6; o.time = 3; o.wave_scale_min = .1
    o.use_normals = False; o.use_foam = True; o.foam_layer_name = "foam"; o.foam_coverage = .16; sea.location = (-90, -45, 0); sea.data.shade_smooth()
    w = M("water"); a = w.n("ShaderNodeAttribute"); a.attribute_name = "foam"; n = w.noise(w.coord(), 1.6, 10, .7); g = w.n("ShaderNodeNewGeometry"); z = w.n("ShaderNodeSeparateXYZ"); w.link(g.outputs["Position"], z.inputs[0])
    fo = w.rng(w.math("ADD", w.math("ADD", w.math("MULTIPLY", a.outputs["Fac"], .9), w.rng(z.outputs[2], 1.6, 5.0, 0, .55)), w.math("MULTIPLY", w.math("SUBTRACT", n, .5), 1.7)), .5, .85)
    w.set(col=w.mix(fo, w.mix(w.rng(z.outputs[2], -2, 4), srgb(5, 26, 34), srgb(18, 92, 98)), srgb(214, 228, 226)), rough=w.rng(fo, 0, 1, .07, .7), normal=w.bump(n, .35, .12), sss=0); sea.data.materials.append(w.m)
    # -- ship, bow to +x
    hullm = wood("hull", (112, 72, 42), chips=.2, scale=(.35, 1, 5)); br = None; dkw = wood("dkw", (70, 46, 30), chips=.25, scale=(.5, 3, 3)); mast = wood("mast", (120, 84, 52), chips=.2, scale=(3, 3, .5)); gold = steel("sgold", (190, 140, 66), .3, (1, 1, 5))
    s = empty("ship", (3.8, 14, 2.6), (9, -13, -146), 1.5)
    st = [(-8.2, 0, 0, 2.0, 5.2, .9, 6, 3), (-6, 0, 0, 2.5, 4.4, 1.9, 6, 2.4), (-3, 0, 0, 2.9, 3.0, 2.4, 6, 2.2), (1, 0, 0, 2.9, 2.5, 2.5, 6, 2.1), (4.5, 0, 0, 2.3, 2.9, 2.2, 5, 1.9), (7, 0, 0, 1.2, 3.5, 1.4, 4, 1.7), (8.4, 0, .6, .16, 3.3, .8, 3, 1.6)]
    h = mesh("hull", *rings(loft(st, k=96)), True, hullm, s, sharp=40)
    for fz, m in ((1.55, gold), (.7, dkw), (2.35, dkw)):
        for sy in (-1, 1):
            pp = [r for r in loft(st, 6)]; q = []
            for r in pp:
                i = np.argmin(np.abs(r[:, 2] - fz) + (r[:, 1] * sy < 0) * 9); q.append((r[i][0], r[i][1] * 1.012, fz))
            tube("wale", q, .10, m, s)
    for x, wd, zt in ((-7.0, 4.6, 5.5), (5.9, 3.3, 3.8)): box("deck", (3.0, wd, .22), (x, 0, zt), (0, 0, 0), .05, dkw, s)
    win = glow("cabin", (255, 166, 70), 26); box("sternp", (.3, 4.0, 4.4), (-8.25, 0, 2.9), (0, -6, 0), .08, dkw, s)
    for z in (1.7, 3.7):
        for y in (-1.3, -.45, .45, 1.3): box("w", (.1, .6, 1.1), (-8.5 - (z - 2.9) * .10, y, z), (0, -6, 0), .03, win, s)
    for x in np.linspace(-6.3, 5, 8):
        for sy in (-1, 1): box("port", (.62, .3, .56), (x, sy * (2.72 if -4 < x < 3 else 2.35), .1), (0, 0, 0), .05, plain("port", (8, 7, 6), .8), s); cyl("can", .16, 1.1, (x, sy * 3.1, .1), (90, 0, 0), .03, 20, plain("canm", (22, 22, 24), .4, .8), s)
    for sy in (-1, 1): tube("rail", [(-8.2, sy * 2.2, 6.1), (-5.6, sy * 2.4, 5.7)], .08, gold, s)
    sail = M("sail"); n = sail.noise(sail.coord(), .7, 8, .65); t = sail.n("ShaderNodeBsdfTranslucent"); t.inputs[0].default_value = srgb(210, 190, 150); mx = sail.n("ShaderNodeMixShader"); mx.inputs[0].default_value = .45
    sail.set(col=sail.mix(sail.rng(n, .35, .7), srgb(204, 190, 160), srgb(112, 92, 68)), rough=.85, normal=sail.bump(sail.noise(sail.coord(scale=(1, 1, .3)), 3, 4), .4, .05)); sail.link(sail.b.outputs[0], mx.inputs[1]); sail.link(t.outputs[0], mx.inputs[2]); sail.link(mx.outputs[0], sail.out.inputs[0])
    def sailp(x, z0, z1, w0, w1, belly, sq=8):
        v = []
        for i in range(25):
            a = i / 24; ww = w1 + (w0 - w1) * a; zz = z1 + (z0 - z1) * a
            for j in range(33): b = j / 16 - 1; v.append((x + belly * math.sin(math.pi * min(1, a * .92 + .06)) ** .7 * (1 - abs(b) ** 2.4) + .3, b * ww * (1 - .06 * math.sin(math.pi * a)), zz + (.55 * (1 - b * b) if i == 24 else .55 * (1 - b * b) * a ** 3)))
        o = mesh("sail", *rings(np.array(v).reshape(25, 33, 3), closed=False, caps=(False, False)), True, sail.m, s); return o
    for x, top, k in ((-5.2, 15, .8), (0, 20, 1.0), (4.6, 17, .9)):
        tube("mast", [(x, 0, 1), (x, 0, top)], .2, mast, s); y = 3.6 + (2 if x < -4 else 0)
        for i, (w0, w1, hh, bl) in enumerate(((5.0, 4.5, 5.4, 1.9), (4.4, 3.6, 4.6, 1.6), (3.4, 2.6, 3.2, 1.1))):
            z1 = y + hh * k
            if z1 > top: break
            sailp(x, y + .35, z1, w0 * k, w1 * k, bl * k); cyl("yard", .13, w1 * k * 2.2, (x + .25, 0, z1), (90, 0, 0), .04, 20, mast, s); y = z1 + .15
        lathe("nest", [(.5, 0), (.75, .15), (.8, .8), (.7, .8), (.6, .2)], (x, 0, top - 2.3), (0, 0, 0), 32, dkw, s)
        for sy in (-1, 1):
            for d in (-1.3, -.6, .1): tube("shroud", [(x + d, sy * 2.5, 2.8), (x, 0, top - 2.4)], .035, plain("rope", (52, 40, 28), .9), s)
    tube("bowsprit", [(7.6, 0, 3.4), (12.4, 0, 6.0)], .17, mast, s); tube("stay", [(12.3, 0, 6), (4.6, 0, 16.5)], .04, plain("rope", (52, 40, 28), .9), s); tube("stay", [(9.5, 0, 4.5), (4.6, 0, 11.5)], .04, plain("rope", (52, 40, 28), .9), s)
    fv = [(-a * 3.2, .35 * math.sin(a * 6), 21.6 - b * 1.7 + .2 * math.sin(a * 5)) for a in np.linspace(0, 1, 20) for b in (0, .5, 1)]; mesh("flag", *rings(np.array(fv).reshape(20, 3, 3), closed=False, caps=(False, False)), True, plain("black", (12, 12, 14), .8), s); tube("fp", [(0, 0, 20), (0, 0, 21.8)], .07, mast, s)
    # figurehead: a gilded duck, small, the only joke on the ship
    fh = empty("fh", (8.7, 0, 3.6), (0, -12, 0), .8, s)
    mesh("dk", *rings(loft([(-1.2, 0, .3, .05, .05, .05, 2), (-.6, 0, 0, .5, .4, .4, 2), (.3, 0, 0, .62, .5, .55, 2), (.9, 0, .2, .3, .5, .4, 2), (1.05, 0, .3, .05, .1, .1, 2)], k=48)), True, gold, fh); mesh("dh", *rings(loft([(.25, 0, 1.0, .04, .04, .04, 2), (.5, 0, 1.0, .36, .36, .5, 2), (.95, 0, 1.0, .36, .38, .4, 2), (1.2, 0, .95, .22, .1, .1, 2), (1.75, 0, .92, .24, .05, .05, 2.4), (1.85, 0, .92, .1, .03, .03, 2)], k=48)), True, gold, fh)
    for y, z in ((-1.9, 7.0), (0, 7.4), (1.9, 7.0)): o = lathe("lan", [(.05, .9), (.3, .7), (.3, .1), (.2, 0)], (-8.4, y, z), (0, 0, 0), 20, win, s)
    p = s.matrix_basis @ Vector((-8.8, 0, 7)); light("POINT", p, (0, 0, 0), 5000, (255, 150, 60), .6)
    for x in (-3, 2.5): p = Matrix.LocRotScale(s.location, s.rotation_euler, s.scale) @ Vector((x, 0, 4.0)); light("POINT", p, (0, 0, 0), 2600, (255, 140, 54), .5)
    # -- the bath: enamel end wall, chrome tap, tiles, a round window with the moon
    en = plain("enamel", (196, 202, 200), .12, coat=1); chrome = plain("chrome", (200, 204, 208), .08, 1); R = 46; rim = []
    prof = [(R - 5, -8), (R - 1.5, 4), (R, 13), (R + .8, 17), (R + 2.4, 18.6), (R + 4.4, 18), (R + 5, 16)]
    v = [[(r * 1.35 * math.cos(a), 24 + r * math.sin(a), z) for a in np.linspace(-.15 * math.pi, 1.15 * math.pi, 90)] for r, z in prof]; mesh("tub", *rings(np.array(v), closed=False, caps=(False, False)), True, en).modifiers.new("s", "SUBSURF").levels = 2
    tx = -23
    tube("tap", [(tx - 7, 60, 10), (tx - 7, 60, 36), (tx - 6, 60, 44), (tx, 58, 46), (tx + 5.5, 57, 44), (tx + 7, 57, 34)], 2.6, chrome); cyl("tapb", 4.2, 3, (tx - 7, 60, 19), (0, 0, 0), .5, 48, chrome); lathe("spout", [(2.6, 0), (3.6, .3), (3.7, 2.2), (3.0, 2.6)], (tx + 7, 57, 31.6), (0, 0, 0), 48, chrome)
    wt = M("pour"); wt.set(col=srgb(170, 205, 210), rough=.15, trans=.4, alpha=.8, normal=wt.bump(wt.noise(wt.coord(scale=(1, 1, .12)), .8, 5), .8, .5)); lathe("pour", [(2.7, 32), (2.5, 20), (2.9, 8), (4.4, 0)], (tx + 7, 57, -1), (0, 0, 0), 48, wt.m)
    ti = M("tiles"); b = ti.n("ShaderNodeTexBrick"); b.offset = 0; b.inputs["Color1"].default_value = srgb(36, 60, 72); b.inputs["Color2"].default_value = srgb(46, 74, 86); b.inputs["Mortar"].default_value = srgb(14, 22, 28); b.inputs["Scale"].default_value = 1; b.inputs["Mortar Size"].default_value = .02; b.inputs["Brick Width"].default_value = .5; b.inputs["Row Height"].default_value = .5
    ti.link(ti.coord(scale=(.05, .05, .05), rot=(90, 0, 0)), b.inputs[0]); ti.set(col=b.outputs[0], rough=.2, normal=ti.bump(b.outputs["Fac"], -.5, .2)); box("wall", (260, 2, 200), (0, 96, 80), (0, 0, 0), 0, ti.m)
    wx, wz = 15, 57; mo = M("night"); c = mo.coord(); q = mo.noise(c, .06, 8, .6, .6); mo.set(col=(0, 0, 0, 1), em=mo.mix(mo.rng(q, .35, .68), srgb(42, 72, 104), srgb(176, 206, 222)), ems=.75); cyl("night", 21, .4, (wx, 94.6, wz), (90, 0, 0), 0, 96, mo.m); cyl("moon", 7.5, .3, (wx + 4, 94.0, wz + 4), (90, 0, 0), 0, 64, glow("moon", (236, 240, 226), 3.2))
    fr = painted("wf", (90, 100, 104)); lathe("wfr", [(20.5, -1.5), (22.8, -1.5), (23.5, 1), (20.5, 1.2)], (wx, 94, wz), (90, 0, 0), 96, fr, closed=True); box("bar", (1.6, 1.6, 43), (wx, 93, wz), (0, 0, 0), .2, fr); box("bar", (43, 1.6, 1.6), (wx, 93, wz), (0, 0, 0), .2, fr)
    sp = glow("spray", (190, 220, 226), .5); sp = plain("spray", (225, 236, 238), .2)
    for i in range(420):                                                                               # spray round the bow
        a = random.random(); p0 = Matrix.LocRotScale(s.location, s.rotation_euler, s.scale) @ Vector((8.6 - a * 5, random.choice((-1, 1)) * (.6 + a * 2.6), .2)); d = Vector((random.gauss(0, 1.4), random.gauss(-1, 1.4), abs(random.gauss(0, 2.4)))); bpy.ops.object.select_all(action="DESELECT")
        if i == 0: bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=1); base = bpy.context.object; base.data.materials.append(sp); base.data.shade_smooth()
        o = bpy.data.objects.new("sp", base.data); bpy.context.scene.collection.objects.link(o); o.location = p0 + d; r = random.uniform(.03, .12) * (1.6 if i % 9 == 0 else 1); o.scale = (r, r, r)
    base.location = (0, 0, -50)
    light("AREA", (wx + 2, 88, wz + 4), (3, 12, 6), 62000, (176, 214, 235), (34, 34)); light("AREA", (-46, -8, 26), (3, 14, 6), 9000, (110, 170, 200), 20); light("SPOT", (42, -20, 34), (2, 14, 10), 46000, (255, 180, 110), 3, 40)
    j = flyer(); place(j, (-4.9, -11.0, 9.0), (.62, .66, .20), scale=.66, bank=44); light("AREA", (-12, -20, 14), (-4.9, -11, 9), 1500, (190, 220, 240), 4); light("AREA", (-9, -4, 15), (-4.9, -11, 9), 900, (200, 230, 255), 3); light("AREA", (2, -19, 6), (-4.9, -11, 9), 350, (255, 170, 100), 3)
    haze((170, 150, 120), (0, 30, 57), .0015, (190, 214, 222), .45)
    camera((-2, -34, 4.6), (1.6, 20, 15.6), 34, (3, 12, 8), 5.6, roll=-3); render(work("p_duck.png"), W, H, samples, exposure=.45, bounces=4)

def bones(samples):
    """T-Rex skull in the museum at night, the jet between its teeth."""
    random.seed(3); world((26, 38, 66), .12)
    from skimage.measure import marching_cubes
    h = .035; X, Y, Z = np.meshgrid(np.arange(-.6, 10.8, h), np.arange(-.1, 2.6, h), np.arange(-3.2, 3.6, h), indexing="ij"); Y = np.abs(Y)
    P_ = lambda q: PchipInterpolator(*np.array(q, float).T)(np.clip(X[:, 0, 0], q[0][0], q[-1][0]))[:, None, None]
    def smin(a, b, k): t = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - t) + a * t - k * t * (1 - t)
    smax = lambda a, b, k: -smin(-a, -b, k)
    # x: 0 snout tip, 10 back of the head
    top = P_([(-.1, .25), (.25, .95), (.9, 1.45), (2.2, 1.72), (3.8, 1.85), (5.2, 2.15), (6.2, 2.62), (7.2, 2.75), (8.4, 2.7), (9.6, 2.45), (10.2, 1.7)]); bot = P_([(-.1, .05), (.25, -.35), (1.2, -.62), (2.6, -.85), (4.2, -.78), (5.6, -.55), (7.0, -.75), (8.2, -1.0), (9.4, -.8), (10.2, .4)])
    wid = P_([(-.1, .12), (.25, .55), (1.0, .78), (2.4, .92), (4.2, 1.02), (5.6, 1.35), (6.8, 1.85), (8.0, 2.05), (9.2, 1.9), (10.2, 1.0)])
    cz, hh = (top + bot) / 2, (top - bot) / 2
    def shell(g):
        q = (np.abs(Y / (wid - g)) ** 2.6 + np.abs((Z - cz) / (hh - g)) ** 2.6) ** (1 / 2.6) - 1; return q * np.minimum(wid, hh)
    f = shell(0); f = smax(f, -shell(.20), .06)                                                          # hollow
    def ell(x, z, a, b, rot=0, p=2.0):
        c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot)); u, v = (X - x) * c + (Z - z) * s, -(X - x) * s + (Z - z) * c; return ((np.abs(u / a) ** p + np.abs(v / b) ** p) ** (1 / p) - 1) * min(a, b)
    side = lambda d, y0: np.maximum(d, y0 - Y)
    for d in (side(ell(.95, .72, .42, .26, 25), .28), side(ell(3.75, .62, 1.05, .72, 12, 2.6), .35), side(ell(2.25, .55, .26, .20), .35), side(ell(6.35, 1.35, .55, .72, 8), .5), side(ell(6.6, .35, .28, .55, -14), .5), side(ell(8.15, .75, .55, 1.15, 14, 2.4), .6)): f = smax(f, -d, .12)
    f = smax(f, -(np.sqrt(((X - 8.6) / .8) ** 2 + ((Y - .85) / .5) ** 2) - 1) * .5 - np.where(Z > 1.6, 0, 9), .1)
    def cap(x0, y0, z0, x1, y1, z1, r0, r1):
        d = np.array([x1 - x0, y1 - y0, z1 - z0]); t = np.clip(((X - x0) * d[0] + (Y - y0) * d[1] + (Z - z0) * d[2]) / (d @ d), 0, 1); return np.sqrt((X - x0 - t * d[0]) ** 2 + (Y - y0 - t * d[1]) ** 2 + (Z - z0 - t * d[2]) ** 2) - (r0 + (r1 - r0) * t)
    for q in ((5.1, .85, 1.95, 5.95, 1.25, 2.35, .20, .30), (6.0, 1.35, 2.4, 7.1, 1.75, 2.25, .34, .24), (7.1, 1.75, 2.2, 7.35, 1.85, .4, .24, .22), (5.55, 1.2, 1.9, 5.65, 1.35, -.2, .24, .22), (4.6, 1.05, -.55, 7.6, 1.95, -.65, .2, .28), (7.2, 1.8, 1.6, 9.2, 1.9, 1.7, .22, .24), (1.4, .55, 1.62, 4.8, .55, 1.95, .13, .16), (9.0, 1.85, 1.6, 9.3, 1.75, -1.0, .24, .30), (.5, .66, -.35, 4.6, .98, -.72, .17, .19)): f = smin(f, cap(*q), .22)
    rng = np.random.default_rng(2); from scipy.ndimage import gaussian_filter, zoom
    def nz(sig, amp): n = gaussian_filter(rng.standard_normal(X.shape).astype(np.float32), sig); return amp * n / n.std()
    f = smax(smax(f, -.02 - X, .15), X - 10.25, .1); f = f + nz(7, .022) + nz(2.0, .008)
    bone = M("bone"); v = bone.coord(); n = bone.noise(v, 1.5, 10, .68); fi = bone.noise(bone.coord(scale=(.5, 2, 2)), 5, 8, .7); ao = bone.n("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = .9; ao.samples = 6
    bone.set(col=bone.mix(bone.rng(ao.outputs["AO"], .25, .9), srgb(38, 26, 18), bone.mix(bone.rng(n, .35, .68), srgb(196, 172, 132), srgb(104, 80, 56))), rough=bone.rng(fi, .3, .7, .38, .62), coat=.1, normal=bone.bump(fi, .5, .035, bone.bump(n, .35, .06)))
    def iso(f, name, par):
        v, t, _, _ = marching_cubes(np.concatenate([f], 1), 0, spacing=(h, h, h)); v += (-.6, -.1, -3.2)
        keep = v; m2 = v * (1, -1, 1); n = len(v); fa = np.concatenate([t[:, ::-1], t + n]); o = mesh(name, np.concatenate([v, m2]), fa, True, bone.m, par); md = o.modifiers.new("s", "SMOOTH"); md.iterations = 2; return o
    sk = empty("skull", (0, 0, 0)); iso(f, "cran", sk)
    # lower jaw in its own frame, hinge at x 9.2
    jt = P_([(.1, .1), (.6, .42), (2.0, .40), (4.0, .52), (6.0, .95), (7.4, 1.35), (8.6, 1.1), (9.4, .75), (9.8, .4)]); jb = P_([(.1, -.1), (.6, -.55), (2.0, -.68), (4.0, -.72), (6.0, -.85), (7.6, -.65), (8.8, -.2), (9.4, .05), (9.8, .2)]); jy = P_([(.1, .10), (.6, .38), (2, .62), (4, .85), (6, 1.3), (8, 1.72), (9.8, 1.8)]); jw = P_([(.1, .2), (.6, .30), (2, .26), (6, .20), (8, .16), (9.8, .22)])
    c, hz = (jt + jb) / 2, (jt - jb) / 2; g = ((np.abs((Y - jy) / jw) ** 2.4 + np.abs((Z - c) / hz) ** 2.4) ** (1 / 2.4) - 1) * jw; g = smax(g, -np.maximum(ell(6.9, .25, .5, .24, 8), 0 * Y), .1); g = smin(g, cap(8.9, 1.3, .55, 9.0, 2.0, .55, .25, .25), .2); g = smax(smax(g, .12 - X, .15), X - 9.85, .1); g = g + nz(7, .02) + nz(2, .007)
    jaw = empty("jaw", (9.25, 0, -.55), (0, -31, 0), parent=sk); j2 = empty("j2", (-9.25, 0, -.45), parent=jaw); iso(g, "mand", j2)
    tm = M("tooth"); tv = tm.noise(tm.coord(scale=(3, 3, .5)), 4, 6); tz = tm.n("ShaderNodeSeparateXYZ"); tm.link(tm.coord(), tz.inputs[0]); tm.set(col=tm.mix(tm.rng(tz.outputs[2], .15, .9), srgb(92, 62, 36), tm.mix(tv, srgb(222, 204, 164), srgb(170, 142, 98))), rough=.24, coat=.5)
    def tooth(at, L, r, down, par, lean):
        rs = []
        for t in np.linspace(0, 1, 14):
            rr = r * (1 - t ** 1.7) ** .75 + .006; bend = .30 * L * t * t; rs.append([(bend + rr * 1.15 * math.cos(a), rr * .8 * math.sin(a), t * L) for a in np.linspace(0, 2 * math.pi, 20, endpoint=False)])
        o = mesh("tooth", *rings(np.array(rs)), True, tm.m, par); o.location = at; o.rotation_euler = (math.radians((180 if down else 0) + lean), 0, 0); return o
    fx = lambda q, x: float(PchipInterpolator(*np.array(q, float).T)(x))
    for sy in (-1, 1):
        for i, (x, L) in enumerate(((.35, .55), (.75, .7), (1.15, .75), (1.62, 1.15), (2.15, 1.55), (2.72, 1.7), (3.3, 1.45), (3.85, 1.6), (4.4, 1.2), (4.9, .95), (5.35, .7), (5.75, .5))):
            w_ = fx([(-.1, .12), (.25, .45), (1.0, .68), (2.4, .84), (4.2, .96), (5.6, 1.18), (6.8, 1.6)], x); b_ = fx([(-.1, .05), (.25, -.35), (1.2, -.62), (2.6, -.85), (4.2, -.78), (5.6, -.55), (7.0, -.75)], x); tooth((x, sy * w_, b_ + .12), L * random.uniform(.88, 1.08), .11 + L * .115, True, sk, sy * 5)
        for x, L in ((.45, .6), (.85, .85), (1.35, 1.1), (1.9, 1.25), (2.45, 1.15), (3.0, 1.0), (3.55, 1.05), (4.1, .85), (4.65, .75), (5.2, .55), (5.7, .42)):
            tooth((x, sy * fx([(.1, .10), (.6, .38), (2, .62), (4, .85), (6, 1.3), (8, 1.72)], x), fx([(.1, .1), (.6, .42), (2.0, .40), (4.0, .52), (6.0, .95)], x) - .12), L * random.uniform(.85, 1.08), .10 + L * .11, False, j2, sy * -4)
    for i in range(7):                                                                              # neck
        a = i * .16; x, z = 10.6 + i * 1.35, .6 - .25 * i - .10 * i * i; r = empty("v", (x, 0, z), (0, 14 + i * 7, 0), 1 + i * .05, sk)
        lathe("cent", [(.75, -.55), (.9, -.45), (.62, 0), (.9, .45), (.75, .55)], (0, 0, 0), (0, 90, 0), 32, bone.m, r); box("spine", (.55, .28, 1.9), (.1, 0, 1.35), (0, 14, 0), .12, bone.m, r)
        for sy in (-1, 1): box("proc", (.45, 1.5, .3), (0, sy * 1.0, .35), (sy * 24, 0, 0), .11, bone.m, r); tube("rib", [(0, sy * .7, -.2), (.4, sy * 1.3, -1.0), (1.5, sy * 1.1, -2.0)], .10, bone.m, r)
    iron = painted("iron", (30, 32, 36), chips=.4); tube("post", [(11.5, 0, -.8), (11.5, 0, -14)], .22, iron)
    # museum: columns, balcony, arched window, moon
    st = M("stone"); n = st.noise(st.coord(), .5, 9, .6); st.set(col=st.mix(n, srgb(34, 38, 48), srgb(80, 84, 94)), rough=.6)
    cam, aim = Vector((-9.6, -12.4, -3.6)), Vector((4.7, 0, -.55)); d = (aim - cam).normalized(); bk = empty("back"); bk.matrix_world = Matrix.Translation(cam + d * 95) @ d.to_track_quat("Y", "Z").to_matrix().to_4x4()
    sky = M("sky"); sn = sky.noise(sky.coord(), .030, 9, .62, .8); sky.set(col=(0, 0, 0, 1), em=sky.mix(sky.rng(sn, .4, .72), srgb(10, 20, 40), srgb(58, 84, 118)), ems=.5); box("sky", (300, .5, 300), (0, 8, 0), bevel=0, mat=sky.m, parent=bk)
    mm = M("moon"); mn = mm.noise(mm.coord(), .07, 9, .62); mm.set(col=(0, 0, 0, 1), em=mm.mix(mm.rng(mn, .40, .62), srgb(248, 226, 176), srgb(150, 138, 124)), ems=1.35); cyl("moon", 23, .4, (-2, 6, 16), (90, 0, 0), 0, 128, mm.m, bk)
    for i in range(-5, 6): box("mull", (.8, .8, 160), (i * 9.5 - 3, 0, 20), (0, 0, 0), .1, iron, bk)
    for z in (-40, -24, -8, 8, 24, 40, 56): box("mull", (160, .8, .8), (0, 0, z), (0, 0, 0), .1, iron, bk)
    for x in (-36, 36): lathe("col", [(5, -60), (5, 34), (6, 36), (8, 40), (8, 60)], (x, -18, 0), (0, 0, 0), 48, st.m, bk)
    box("cornice", (120, 6, 10), (0, -14, 52), (0, 0, 0), .5, st.m, bk)
    light("AREA", (24, 26, 18), (4, 0, .5), 20000, (176, 206, 255), 10, vol=.15); light("AREA", (-9, 7, 11), (3, 0, 1), 5200, (150, 188, 255), 4); light("AREA", (-3, -15, -9), (3, 0, -1), 420, (255, 176, 110), 4); light("SPOT", (6, -16, 10), (5, 0, 1), 2600, (160, 190, 255), 1.2, 40)
    ins = plain("inside", (30, 16, 10), .9); box("septum", (4.8, .08, 1.7), (3.9, .15, .4), bevel=0, mat=ins); box("septum", (3.6, .08, 2.9), (7.9, .15, .95), bevel=0, mat=ins); light("POINT", (6.2, -.5, .9), (0, 0, 0), 70, (255, 120, 40), .4)
    j = flyer(); place(j, (.1, -1.5, -1.95), (-.80, -.58, .10), scale=.40, bank=-34); light("AREA", (-5, -8, -4.5), (.1, -1.5, -1.95), 260, (255, 190, 130), 2); light("POINT", (2.5, .6, -2.2), (0, 0, 0), 150, (255, 140, 60), .25); light("AREA", (-5, -6, 1), (.1, -1.5, -1.95), 1300, (200, 215, 255), 2)
    haze((260, 260, 200), (40, 40, 20), .0016, (180, 200, 235), .5)
    camera(cam, aim, 41, (1.4, -.7, -.6), 8, roll=3); render(work("p_bones.png"), W, H, samples, exposure=.3, bounces=5)

if __name__ == "__main__":
    n = sys.argv[1]; k = int(sys.argv[2]) if len(sys.argv) > 2 else 24
    if len(sys.argv) > 3: W, H = int(W * float(sys.argv[3])), int(H * float(sys.argv[3]))
    reset(); dict(storm=storm, duck=duck, bones=bones, battle=battle)[n](k)
