"""B. Miniature hangar: python3 scene_b.py [samples] [scale%] -> raw_b.png"""
from props import *
from jet import jet; from nightmanta import manta

def floor_paint(path):
    """Worn paint, joints, oil and puddles: R paint mask amber, G paint mask white, B wet"""
    N = 3000; s = N / 60; a = Image.new("L", (N, N), 0); w = Image.new("L", (N, N), 0); da, dw = ImageDraw.Draw(a), ImageDraw.Draw(w); P = lambda x, y: ((x + 30) * s, (30 - y) * s)
    for x in (-7.2, 7.2):
        for y in np.arange(-26, 24, 1.6): da.polygon([P(x - .55, y), P(x + .55, y + .8), P(x + .55, y + 1.6), P(x - .55, y + .8)], fill=255)
        for e in (-.68, .68): da.line([P(x + e, -26), P(x + e, 24)], fill=255, width=9)
    dw.line([P(-3.0, -30), P(0, 0), P(4.4, 24)], fill=255, width=12)
    for y in (-9.0,): 
        for x in np.arange(-6.2, 6.2, 1.55): dw.rectangle([*P(x, y + .16), *P(x + .95, y - .16)], fill=255)
    f = ImageFont.truetype(os.path.join(FONTS, "SairaStencil.ttf"), int(4.2 * s)); dw.text(P(-14.2, -1.6), "07", font=f, fill=255); f2 = ImageFont.truetype(os.path.join(FONTS, "SairaStencil.ttf"), int(1.1 * s)); dw.text(P(8.6, -4.2), "KEEP CLEAR", font=f2, fill=255)
    rr = np.random.default_rng(5)
    def nz(k, o=4):
        t = np.zeros((N, N))
        for i in range(o): t += np.asarray(Image.fromarray((rr.random((k * 2 ** i, k * 2 ** i)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)) / 255 / 2 ** i
        return (t - t.min()) / (t.max() - t.min())
    wear = np.clip((nz(60, 5) - .40) * 5, 0, 1) * np.clip((nz(9, 3) - .25) * 4, 0.05, 1); wet = np.clip((nz(7, 4) - .47) * 9, 0, 1)
    Image.fromarray(np.stack([np.asarray(a) * wear, np.asarray(w) * wear, wet * 255], -1).astype(np.uint8)).save(path)

def beam(a, b, r, m): return tube("beam", [a, b], r, m, k=8)
def flood(at, to, power, m, col=(255, 230, 200), spot=52, size=1.0):
    at, to = Vector(at), Vector(to); d = (to - at).normalized(); p = empty("flood", at); p.rotation_euler = d.to_track_quat("-Z", "Y").to_euler(); box("case", (1.7 * size, 1.2 * size, .5), (0, 0, .32), bevel=.08, mat=m, parent=p); box("lens", (1.5 * size, 1.0 * size, .06), (0, 0, .05), bevel=.02, mat=glow("fl", col, 38), parent=p)
    for i in range(5): box("fin", (1.5 * size, .05, .35), (0, (-.4 + i * .2) * size, .7), bevel=0, mat=m, parent=p)
    light("SPOT", at + d * .15, to, power, col, .4, spot, .5, vol=1.6)

def main(samples=24, scale=50, out="raw_b.png"):
    reset(); world((40, 54, 84), .10); st = steel("gird", (86, 90, 96), .48, (3, 3, 1), rust=.55); pt = painted("ptd", (44, 52, 58), (130, 92, 62), .45, chips=.55, scale=1.2, radius=.05)
    # -- floor
    floor_paint(work("floor.png")); f = M("concrete"); uv = f.coord("Object", (1 / 60, 1 / 60, 1)); mp = [n for n in f.nt.nodes if n.type == "MAPPING"][0]; mp.inputs["Location"].default_value = (.5, .5, 0); im = f.image(work("floor.png"), uv, "EXTEND", True); sp = f.n("ShaderNodeSeparateColor"); f.link(im.outputs[0], sp.inputs[0])
    n = f.noise(f.coord(), .35, 10, .68); fi = f.noise(f.coord(), 5, 9, .7); br = f.n("ShaderNodeTexBrick"); br.offset = 0; br.inputs["Scale"].default_value = 1; br.inputs["Mortar Size"].default_value = .0035; br.inputs["Mortar Smooth"].default_value = .2; br.inputs["Brick Width"].default_value = 1.2; br.inputs["Row Height"].default_value = 1.2; f.link(f.coord("Object", (.15, .15, 1)), br.inputs[0])
    c = f.mix(f.rng(n, .3, .7), srgb(38, 41, 45), srgb(82, 84, 86)); c = f.mix(sp.outputs[0], c, srgb(196, 104, 26)); c = f.mix(sp.outputs[1], c, srgb(176, 176, 168)); c = f.mix(sp.outputs[2], c, (0, 0, 0, 1)) if False else f.mix(f.math("MULTIPLY", sp.outputs[2], .62), c, (.004, .005, .006, 1)); c = f.mix(br.outputs["Fac"], c, (.004, .004, .004, 1))
    dry = f.rng(fi, .3, .7, .24, .44); r = f.math("MAXIMUM", f.math("MULTIPLY", dry, f.math("SUBTRACT", 1, sp.outputs[2])), .035)
    f.set(col=c, rough=r, normal=f.bump(f.math("MULTIPLY", f.math("ADD", fi, f.math("MULTIPLY", br.outputs["Fac"], -1)), f.math("SUBTRACT", 1.04, sp.outputs[2])), .22, .03)); box("floor", (60, 60, .4), (0, 0, -.2), bevel=0, mat=f.m)
    # -- shell: corrugated walls, arched trusses, purlins
    W_, H_ = 17, 10.0; Y0, Y1 = -20, 22; co = painted("corr", (52, 60, 66), (120, 82, 54), .5, .3, chips=.35, scale=.8, radius=.05)
    arch = lambda a, g=0: ((W_ + g) * math.cos(a), H_ * .62 + (H_ * .72 + g) * math.sin(a))
    ys = np.linspace(Y0, Y1, 2)
    pts = []
    for z in np.linspace(0, H_ * .62, 5)[:-1]: pts.append((W_ + .9, z))
    for a in np.linspace(0, math.pi, 160): x, z = arch(a, .9 + .10 * math.sin(a * 150)); pts.append((x, z))
    for z in np.linspace(H_ * .62, 0, 5)[1:]: pts.append((-W_ - .9, z))
    v = [(x, y, z) for y in ys for x, z in pts]; k = len(pts); mesh("skin", v, [(i, i + 1, k + i + 1, k + i) for i in range(k - 1)], False, co)
    for s in (-1, 1):
        for i in range(70): cyl("rib", .10, H_ * .62, (s * (W_ + .85), Y0 + i * .6, H_ * .31), bevel=.02, k=10, mat=co)
    for y in np.linspace(-14, Y1, 7):
        A = np.linspace(0, math.pi, 23); o_ = [arch(a, .5) for a in A]; i_ = [arch(a, -.75) for a in A]
        for q, r_ in ((o_, .13), (i_, .13)):
            for d in (-.16, .16): tube("chord", [(q[0][0], y + d, 0)] + [(x, y + d, z) for x, z in q] + [(q[-1][0], y + d, 0)], r_ * .8, st)
        for j in range(22): beam((o_[j][0], y, o_[j][1]), (i_[j + 1 if j % 2 == 0 else j][0], y, i_[j + 1 if j % 2 == 0 else j][1]), .07, st); beam((o_[j + 1][0], y, o_[j + 1][1]), (i_[j + 1 if j % 2 == 0 else j][0], y, i_[j + 1 if j % 2 == 0 else j][1]), .07, st)
        for s in (0, -1): box("shoe", (1.9, .9, .35), ((o_[s][0] + i_[s][0]) / 2, y, .17), bevel=.05, mat=pt)
    for a in np.linspace(.12, math.pi - .12, 11): x, z = arch(a, .72); beam((x, Y0, z), (x, Y1, z), .09, st)
    for s in (-1, 1): box("duct", (.9, 40, .9), (s * 12.5, 0, 13.2), bevel=.12, mat=pt)
    # -- end wall with sliding doors half open
    DW, DH = 12.5, 10.6
    box("top", (44, .5, 10), (0, Y1 + .6, DH + 5), bevel=0, mat=co); box("track", (40, .8, .7), (0, Y1 + .1, DH + .2), bevel=.06, mat=st)
    for s in (-1, 1):
        box("door", (7, .45, DH), (s * (DW + 3.2), Y1 + .1, DH / 2), bevel=.05, mat=pt)
        for x in np.linspace(-3, 3, 7): box("dr", (.16, .3, DH - .4), (s * (DW + 3.2) + x, Y1 - .2, DH / 2), bevel=.04, mat=pt)
        for i in range(7): box("hz", (.5, .06, 1.1), (s * DW + s * .1, Y1 - .42, .7 + i * 1.5), (0, 42, 0), 0, plain("hz", (196, 104, 26), .6))
    # -- the child's room beyond: floorboards, giant lamp, bookcase, bed, trainer
    fb = timber("fb", (66, 42, 28), (128, 86, 54), .12); box("room", (400, 260, 1), (0, Y1 + 131, -.55), bevel=0, mat=fb); wl = plain("rw", (60, 74, 92), .9); box("rwall", (400, 1, 200), (0, 190, 100), bevel=0, mat=wl)
    dk = M("dusk"); z = dk.n("ShaderNodeSeparateXYZ"); dk.link(dk.coord(), z.inputs[0]); dk.set(col=(0, 0, 0, 1), em=dk.mix(dk.rng(z.outputs[2], -40, 4), srgb(255, 132, 60), srgb(44, 78, 140)), ems=.9); box("sky", (64, .4, 70), (-30, 189, 58), bevel=0, mat=dk.m); wf = plain("wf", (190, 186, 176), .6)
    for x in (-62, -30, 2): box("m", (3, 2, 74), (x, 188, 58), bevel=.3, mat=wf)
    for z_ in (22, 58, 94): box("m", (66, 2, 3), (-30, 188, z_), bevel=.3, mat=wf)
    bc = timber("bc", (56, 36, 24), (110, 72, 46), .1)
    for z_ in (0, 22, 44, 66): box("bs", (70, 14, 1.8), (48, 176, z_ + 1), bevel=.2, mat=bc)
    for x in (13, 48, 83): box("bs", (1.8, 14, 90), (x, 176, 45), bevel=.2, mat=bc)
    for z_ in (2, 24, 46):
        for x0 in (15, 50):
            p = empty("bg", (x0, 175, z_), scale=2.75)
            books((0, 0, 0), 9, 0, (5, 6.7)); q = [o for o in bpy.data.objects if o.name.startswith("books")][-1]; q.parent = p
    p = empty("lampR", (26, 142, -.05)); sh = M("shade"); sh.set(col=srgb(226, 190, 140), em=srgb(255, 176, 96), ems=3.0, rough=.8); lathe("sd", [(9.5, 27), (6.0, 41), (5.8, 41), (9.2, 27)], mat=sh.m, parent=p, k=64); lathe("bs", [(6, 0), (6.2, .6), (5.2, 1.8), (1.6, 3.2), (1.0, 8), (2.6, 13), (1.4, 18), (.8, 27)], mat=mat("brass"), parent=p, k=64); light("POINT", (26, 142, 33), (0, 0, 0), 110000, (255, 170, 90), 4); light("AREA", (-30, 180, 60), (10, 60, 0), 42000, (255, 176, 120), 60); light("AREA", (40, 100, 70), (40, 170, 30), 60000, (255, 190, 130), 30)
    sn = plain("shoe", (58, 84, 94), .8); wh = plain("sole", (206, 200, 186), .6); p = empty("shoe", (-7.5, 45, 0), (0, 0, 24), 1.15); light("AREA", (4, 34, 16), (-7, 45, 3), 9000, (255, 200, 150), 8)
    mesh("up", *rings(loft([(-4.6, 0, 1.4, 1.0, 2.2, 1.0, 2.6), (-3.6, 0, 1.4, 1.75, 4.2, 1.0, 2.4), (-1.4, 0, 1.4, 1.75, 4.0, 1.0, 2.2), (.6, 0, 1.4, 1.75, 2.6, 1.0, 2.2), (3.2, .1, 1.4, 2.0, 1.4, 1.0, 2.2), (4.8, .2, 1.4, 1.3, .8, 1.0, 2.2), (5.2, .2, 1.4, .5, .3, .6, 2)], k=48)), True, sn, p); mesh("so", *rings(loft([(-4.9, 0, .6, .9, .7, .6, 6), (-3.6, 0, .6, 1.9, .7, .6, 6), (0, 0, .6, 1.85, .6, .6, 6), (3.2, .1, .6, 2.2, .6, .6, 6), (5.3, .2, .6, 1.1, .8, .5, 5), (5.7, .2, .7, .4, .4, .3, 3)], k=48)), True, wh, p)
    for i in range(5): tube("lace", [(-.6 + i * .75, -1.2, 5.0 - i * .52), (-.4 + i * .75, 0, 5.75 - i * .55), (-.2 + i * .75, 1.2, 5.0 - i * .52)], .17, wh, p)
    box("bed", (80, 60, 16), (-70, 120, 14), bevel=3, mat=plain("bl", (44, 62, 82), .95)); box("bedf", (4, 62, 34), (-30, 120, 17), bevel=1, mat=bc)
    # -- aircraft
    j = stock("jet_b", lambda: jet(gear=True, burn=1.0)); place(j, (.2, .6, 1.27), (-.50, -.866, 0), scale=1.0)
    b = stock("manta_b", lambda: manta(gear=True)); place(b, (7.9, 11.2, 1.07), (-.50, -.866, 0), scale=1.0)
    dr = Vector((-.50, -.866, 0)); tail = Vector((.2, .6, 1.3)) - dr * 5.6
    light("SPOT", tail, tail - dr * 10 + Vector((0, 0, -.6)), 2600, (255, 128, 48), .3, 60, .8, vol=1.4); light("POINT", tail - dr * .8, (0, 0, 0), 380, (255, 120, 40), .4, vol=1.4)
    # -- things that turn out to be household things: battery as ground power, matchbox crates, reels, bottle caps
    bt = empty("aa", (-6.6, 8.2, 1.35), (0, 90, 28)); cu = steel("cop", (188, 108, 62), .26, (4, 4, 1)); blk = painted("cell", (22, 23, 26), (150, 146, 140), .3, .3, chips=.35, scale=1.4, radius=.05, coat=.5)
    lathe("cell", [(.78, -2.5), (.82, -2.42), (.82, 1.2), (.82, 1.21)], mat=blk, parent=bt, k=64); lathe("cell2", [(.822, 1.2), (.822, 2.3), (.78, 2.4), (.30, 2.42), (.30, 2.62), (0, 2.64)], mat=cu, parent=bt, k=64, sharp=40)
    for x in (-1.6, 1.4):
        for s in (-1, 1): p = Vector((-6.6, 8.2, .3)) + Matrix.Rotation(math.radians(28), 3, "Z") @ Vector((x, s * .75, 0)); e = empty("wq", p, (0, 0, 28)); wheel_(e)
    q = empty("cart", (-6.6, 8.2, .5), (0, 0, 28)); box("ct", (4.6, 1.3, .16), bevel=.04, mat=pt, parent=q); 
    tube("cable", [(-4.4, 9.4, 1.3), (-3.8, 9.3, .3), (-3.4, 7.2, .07), (-3.9, 4.4, .07), (-2.6, 2.6, .07), (-1.4, 1.8, .3), (-1.0, 1.5, .95)], .07, mat("black"))
    mb = Image.new("RGB", (900, 600), (150, 118, 74)); d = ImageDraw.Draw(mb); d.rectangle([30, 30, 870, 570], outline=(50, 34, 24), width=14); d.text((90, 90), "SAFETY", font=ImageFont.truetype(os.path.join(FONTS, "Oswald.ttf"), 170), fill=(44, 30, 24)); d.text((90, 300), "MATCHES", font=ImageFont.truetype(os.path.join(FONTS, "Oswald.ttf"), 170), fill=(150, 62, 26)); mb.save(work("match.png"))
    cd = painted("card", (120, 92, 58), (170, 140, 100), .8, chips=.3)
    for x, y, z_, r in ((-13.2, 7.4, .65, 8), (-13.0, 7.3, 1.95, -6), (-12.0, 10.4, .65, 24), (12.6, 1.8, .65, -12)):
        box("mbx", (3.4, 2.2, 1.28), (x, y, z_), (0, 0, r), .05, cd); a = math.radians(r); picture("ml", work("match.png"), (3.2, 1.2), (x + 1.115 * math.sin(a), y - 1.115 * math.cos(a), z_), (90, 0, r))
    for x, y in ((-11.0, 2.0), (-12.3, 3.1), (12.4, 5.2), (13.8, 4.0)):
        p = empty("reel", (x, y, 0)); lathe("r", [(0, 0), (.95, 0), (1.0, .1), (1.0, .3), (.62, .5), (.62, 1.7), (1.0, 1.9), (1.0, 2.1), (.95, 2.2), (0, 2.2)], mat=mat("handle"), parent=p, k=48); th = M("thread"); w = th.n("ShaderNodeTexWave"); w.bands_direction = "Z"; w.inputs["Scale"].default_value = 9; th.link(th.coord(), w.inputs["Vector"]); th.set(col=srgb(*R.choice([(36, 62, 84), (168, 72, 26), (70, 74, 76)])), rough=.8, normal=th.bump(w.outputs["Fac"], .8, .04)); lathe("t", [(.62, .45), (.86, .55), (.86, 1.65), (.62, 1.75)], mat=th.m, parent=p, k=48)
    screwdriver((-15.0, -2.6, 1.0), (0, -4, 74), 4); tube("ldr", [(15.4, 7, 0), (16.4, 7, 9)], .12, st); tube("ldr", [(15.4, 9, 0), (16.4, 9, 9)], .12, st)
    for i in range(9): beam((15.5 + i * .11, 7, .8 + i), (15.5 + i * .11, 9, .8 + i), .08, st)
    for i in range(5): nut((R.uniform(-6.5, 6.5), R.uniform(-7, -2), 0), R.uniform(.09, .15), "steel", (0, 0, R.uniform(0, 60)))
    # -- light
    for x, y, to, pw in ((-6.5, -5, (-1, 0, 1), 11000), (8.0, -6, (1.0, 0, 1), 7000), (-9.4, 9, (-3, 3, 0), 9000), (12.0, 6, (6, 9, 0), 2200), (-9.6, 17, (-3, 10, 0), 6000), (13.0, 17, (6, 11, 0), 2600)): flood((x, y, 12.4 if y < 0 else 8.7), to, pw, pt); beam((x, y, 9.3 if y > 0 else 13), (x, y, 13), .05, st)
    light("AREA", (-3, Y1 + 5, 9), (0, 0, 2), 3600, (150, 176, 235), (22, 10)); light("AREA", (-8, -12, 4.5), (0, -2, 1.4), 1500, (180, 206, 255), (6, 3)); light("AREA", (6, -13, 7), (0, -1, 1.4), 1100, (255, 206, 160), 5)
    haze((34, 44, 18), (0, 1, 9.05), .0055, (226, 232, 242), .55); haze((160, 150, 80), (0, 100, 40.5), .0005, (255, 214, 176), .3)
    camera((-1.6, -13.2, 1.7), (-.15, 0, 2.35), 32, (-1.8, -2.9, 1.6), 2.4); render(work(out), samples=samples, scale=scale, exposure=.15, bounces=5)

def wheel_(p):
    from jet import wheel; wheel(p, (0, 0, 0), .3, .2)
if __name__ == "__main__": main(*[int(x) if x.isdigit() else x for x in sys.argv[1:]])
