"""A. Night workshop: python3 scene_a.py [samples] [scale%] -> raw_a.png"""
from props import *
from jet import jet; from nightmanta import manta
random.seed(2)
def stand(at, top, parent=None):
    s = mat("steel"); br = M("brushed"); g = br.n("ShaderNodeTexGradient"); g.gradient_type = "RADIAL"; br.link(br.coord(), g.inputs[0]); n = br.noise(br.coord(scale=(1, 1, 1)), 9, 6); 
    x, y, z = at; b = lathe("sb", [(2.1, 0), (2.18, .06), (2.18, .24), (2.06, .34), (0.0, .36)], at, k=128, mat=s, sharp=40); cyl("ring", 1.55, .03, (x, y, .37), bevel=.01, k=96, mat=mat("brass")); cyl("ring2", 1.48, .034, (x, y, .371), bevel=.01, k=96, mat=s)
    tube("arm", [(x, y, .3), (x, y, 1.4), (top[0] * .55 + x * .45, top[1] * .55 + y * .45, top[2] * .72), top], .15, s); cyl("collar", .3, .4, (x, y, .5), bevel=.06, mat=mat("dark"))

def main(samples=24, scale=50, out="raw_a.png"):
    reset(); world((30, 46, 78), .10)
    # -- bench and wall
    for i in range(9): box("plank", (90, 3.3, 1.2), (R.uniform(-3, 3), -13.5 + i * 3.34, -.6 + R.uniform(-.02, .02)), bevel=.07, mat=mat("walnut"))
    box("back", (90, .5, 2.2), (0, 15.4, 1.1), bevel=.08, mat=mat("walnut")); pb = M("peg"); n = pb.noise(pb.coord(), .5, 8, .65); pb.set(col=pb.mix(n, srgb(34, 36, 38), srgb(74, 70, 62)), rough=.6)
    ck = pb.n("ShaderNodeTexVoronoi"); ck.inputs["Randomness"].default_value = 0; pb.link(pb.coord(scale=(1, .001, 1)), ck.inputs[0]); hole = pb.rng(ck.outputs["Distance"], .10, .13); pb.set(col=pb.mix(hole, (.002, .002, .002, 1), pb.mix(n, srgb(40, 42, 44), srgb(86, 80, 70)))); box("wall", (90, .4, 40), (0, 16, 20), bevel=0, mat=pb.m)
    # -- window on the left, night and rain, cool light through its bars
    wx = -13.0; pic = M("city"); c = pic.coord("Object", (.5, 1, .5)); v = pic.n("ShaderNodeTexVoronoi"); v.inputs["Scale"].default_value = 1.3; pic.link(c, v.inputs[0]); q = pic.noise(c, .35, 4); z = pic.n("ShaderNodeSeparateXYZ"); pic.link(pic.coord(), z.inputs[0])
    dots = pic.math("MULTIPLY", pic.rng(v.outputs["Distance"], .24, .12), pic.rng(z.outputs[2], 0, -5)); base = pic.mix(pic.rng(z.outputs[2], -8, 7), srgb(66, 110, 156), srgb(20, 40, 74)); lights = pic.mix(q, srgb(255, 150, 60), srgb(150, 200, 255)); pic.set(col=(0, 0, 0, 1), em=pic.mix(dots, base, lights), ems=pic.math("ADD", pic.math("MULTIPLY", dots, 3.0), .55)); box("city", (19, .1, 18), (wx, 15.72, 14.5), bevel=0, mat=pic.m)
    fr = painted("wfr", (70, 74, 76), (150, 130, 104), chips=.5, scale=1.5)
    for x in (-9.4, -3.1, 3.1, 9.4): box("wv", (.7, .9, 18), (wx + x, 15.35, 14.5), bevel=.08, mat=fr)
    for z in (5.7, 14, 23.3): box("wh", (19.5, .95, .7), (wx, 15.35, z), bevel=.08, mat=fr)
    box("sill", (21, 2.4, .5), (wx, 15.0, 5.1), bevel=.1, mat=fr); pane = M("wet"); n = pane.n("ShaderNodeTexVoronoi"); n.inputs["Scale"].default_value = 2.4; pane.link(pane.coord(), n.inputs[0]); t = pane.n("ShaderNodeBsdfRefraction") if False else None
    # -- shelf with jars and books on the right, tools on the wall
    box("shelf", (30, 3.2, .5), (13, 14.3, 15.4), bevel=.06, mat=mat("walnut")); books((3.0, 14.3, 15.65), 7); books((20, 14.3, 15.65), 5)
    for i, c in enumerate(((44, 58, 70), (176, 74, 24), (120, 118, 108), (28, 30, 34), (150, 104, 44))): jar((12.2 + i * 1.75, 13.6 + R.uniform(-.3, .3), 15.65), c, .72, 1.6)
    for i, L in enumerate((3.4, 4.0, 4.7, 5.4, 6.0)): spanner((-1.6 + i * 1.35, 15.5, 13.2 - L * .0), (90, 90, 0), L, .95 + i * .05); 
    pliers((6.3, 15.4, 11.6), (0, 0, 0), 1.15); hammer((9.4, 15.3, 5.8), (0, 0, 90), 1.15); hammer((12.6, 15.3, 6.6), (0, 0, 90), .95); pliers((15.8, 15.4, 11), (0, 6, 0), 1.1)
    tube("hack", [(18, 15.4, 12), (18, 15.4, 13.4), (24, 15.4, 13.4), (24, 15.4, 12)], .16, mat("old")); box("bl", (6, .05, .35), (21, 15.4, 11.9), bevel=0, mat=mat("steel"))
    # -- things on the bench
    blueprint(work("bp1.png"), "TALON-7", JET_PLAN, JET_SIDE); picture("bp", work("bp1.png"), (14, 9.8), (-3.6, -1.6, .02), (0, 0, -17), .9)
    blueprint(work("bp2.png"), "NIGHT MANTA", [[(0, .16), (0, .34), (.22, .55), (4.4, 3.9), (5.35, 3.9), (4.25, 2.9), (5.15, 1.9), (4.15, 1.0), (5.5, 0)]], []); picture("bp", work("bp2.png"), (12, 8.4), (11.5, 4.4, .04), (0, 0, 14), 1.2)
    vice((-11.8, 8.2, 0), (0, 0, -38), 1.25); brushes((-6.8, 9.6, 0), 7); 
    for i, (x, y, c) in enumerate(((-4.0, 10.6, (176, 74, 24)), (-2.2, 11.4, (52, 62, 72)), (-3.0, 8.8, (150, 150, 144)), (3.0, 11.6, (30, 32, 36)))): jar((x, y, 0), c, .8, 1.5, .8, i != 2)
    screwdriver((-9.6, -3.4, .36), (0, 0, 24), 4.4); file_((3.9, -6.6, .14), (0, 0, 160), 5); sprue((4.6, -4.4, .02), (0, 0, 12), .92); caliper((-10.4, 1.0, .02), (0, 0, 22), .8); spanner((-6.9, -6.0, .09), (0, 0, -14), 4.2, .8, "steel")
    key((-5.0, -4.9, .75), (90, 24, 20), .82)
    for i in range(7): coin((-1.6 + R.uniform(-.05, .05), -5.9 + R.uniform(-.05, .05), .075 + i * .132), (0, 0, R.uniform(0, 360)))
    for x, y in ((-.35, -6.3), (-3.0, -6.6), (.2, -5.2)): coin((x, y, .09), (0, 3, R.uniform(0, 360)))
    coin((-.72, -5.75, .52), (0, -66, 0))
    for i in range(9): nut((R.uniform(-8.6, 2.8), R.uniform(-6.6, -2.8), .02), R.uniform(.14, .26), R.choice(["steel", "brass", "old"]), (0, 0, R.uniform(0, 60)))
    for i in range(6): bolt((R.uniform(-9, 3), R.uniform(-6.4, 2), .26), (90, 0, R.uniform(0, 360)), .13, R.uniform(.9, 1.5), R.choice(["steel", "brass"]))
    # -- aircraft
    j = stock("jet_a", lambda: jet(gear=False, burn=0)); place(j, (-1.9, -.4, 4.7), (.70, -.70, -.10), scale=1.0, bank=-24); stand((-1.6, .9, 0), (-1.9, -.15, 4.25))
    b = stock("manta_a", lambda: manta(gear=False)); place(b, (4.6, 9.6, 5.9), (-.42, -.80, -.40), scale=.86, bank=8); stand((5.6, 9.4, 0), (4.9, 10.0, 5.6))
    # -- lamp: worn enamel shade on a jointed arm, reaching in from the back
    lm = mat("lamp"); hx, hy, hz = -6.9, 3.4, 9.9; d = Vector((.52, -.38, -1)).normalized(); q = d.to_track_quat("-Z", "Y").to_euler()
    lp = empty("lamp", (hx, hy, hz)); lp.rotation_euler = q; lathe("shade", [(2.35, -.1), (2.28, 0), (1.9, .75), (1.25, 1.35), (.72, 1.7), (.62, 2.5), (.45, 2.75), (0, 2.8)], mat=lm, parent=lp, k=96, closed=True); inn = M("inner"); inn.set(col=srgb(236, 216, 176), rough=.4, em=srgb(255, 180, 92), ems=.45); lathe("inner", [(2.3, -.08), (2.2, 0), (1.84, .72), (1.2, 1.3), (.5, 1.6)], mat=inn.m, parent=lp, k=96, closed=True)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=.62, location=(0, 0, .55)); o = bpy.context.object; o.data.materials.append(glow("bulb", (255, 196, 124), 16)); o.parent = lp; o.visible_shadow = False
    lamp = light("SPOT", (0, 0, 0), (0, 0, -1), 3700, (255, 186, 110), .55, 118, .55, vol=1.3); lamp.parent = lp; lamp.location = (0, 0, .2); lamp.rotation_euler = (0, 0, 0)
    a0 = Vector((hx, hy, hz)) - d * 2.2; el = Vector((-12.0, 9.5, 14.2)); ba = Vector((-9.6, 12.9, .6))
    for o_ in (-.16, .16): tube("a1", [a0 + Vector((0, o_, 0)), el + Vector((0, o_, 0))], .09, mat("old")); tube("a2", [el + Vector((0, o_, 0)), ba + Vector((0, o_, 0))], .09, mat("old"))
    cyl("jn", .42, .7, el, (90, 0, 0), .06, 32, mat("brass")); cyl("jn", .4, .6, a0, (90, 0, 0), .06, 32, mat("brass")); cyl("lb", 1.7, .7, (ba.x, ba.y, .35), bevel=.15, k=64, mat=lm)
    # -- light and air
    light("AREA", (wx, 14.6, 15), (0, 0, 2), 5000, (110, 160, 255), (17, 16), vol=1.0); light("SPOT", (-17, 24, 24), (0, 0, 2), 34000, (128, 176, 255), .5, 46, .3, vol=1.2)
    light("AREA", (15, 13, 13), (8, 6, 5), 2400, (120, 160, 230), (6, 3)); light("AREA", (6, -16, 14), (0, 0, 4), 1150, (240, 236, 236), 7); light("AREA", (15, -4, 3), (2, 0, 4), 900, (255, 140, 70), 5)
    haze((90, 60, 44), (0, 4, 21), .0026, (224, 230, 240), .5)
    camera((1.7, -20.5, 8.6), (1.7, 0, 4.5), 38, (.2, -2.6, 4.9), 2.6, shift=(.0, .0))
    render(work(out), samples=samples, scale=scale, exposure=.6, bounces=5)
if __name__ == "__main__": main(*[int(x) if x.isdigit() else x for x in sys.argv[1:]])
