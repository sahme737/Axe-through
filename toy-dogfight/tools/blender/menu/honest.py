"""Option B as Roblox could show it: python3 honest.py parts|mesh [samples] [scale%] -> raw_<mode>.png
No bounced light, no real reflections, no smoke. parts: the jet and bomber from Roblox shapes only (nothing uploaded). mesh: the meshes cut to their Roblox size."""
import sys; from common import *
import common, budget
from jet import jet, wheel; from nightmanta import manta
MODE = sys.argv[1]; N = [0]

def kit(parent):
    sm = dict(g=plain("pg", (98, 106, 114), .42, .1), d=plain("pd", (40, 45, 52), .42, .1), p=plain("pp", (142, 147, 148), .42, .1), o=plain("po", (226, 92, 20), .45), k=plain("pk", (14, 15, 17), .5), w=plain("pw", (196, 196, 188), .5), n=glow("pn", (255, 140, 50), 9), c=glass("pc", (150, 130, 100), 0, .6))
    def ball(c, s, m="g"): N[0] += 1; bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=18, radius=.5, location=c); o = bpy.context.object; o.scale = s; o.data.materials.append(sm[m]); o.data.shade_smooth(); o.parent = parent
    def rod(c, r, L, m="g", rot=(0, 90, 0)): N[0] += 1; cyl("r", r, L, c, rot, .001, 32, sm[m], parent)
    def blk(c, s, m="g", rot=(0, 0, 0)): N[0] += 1; box("b", s, c, rot, 0, sm[m], parent)
    def tri(q, t, m, f):
        """a flat triangle: two wedges in Roblox"""
        N[0] += 2; v = [f(a, b, h) for h in (-t / 2, t / 2) for a, b in q]; mesh("t", v, [(2, 1, 0), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], False, sm[m], parent)
    return ball, rod, blk, tri

def jet_parts():
    r = empty("talonp"); ball, rod, blk, tri = kit(r)
    ball((1.3, 0, -.08), (2.9, .72, .70)); ball((.45, 0, -.10), (1.0, .46, .46), "d"); ball((3.3, 0, 0), (4.4, .98, 1.10)); ball((5.4, 0, 0), (6.4, 1.30, 1.10)); ball((3.1, 0, .40), (2.3, .66, .98), "c"); ball((3.1, 0, .72), (.26, .24, .26), "w"); blk((3.32, 0, .5), (.12, .34, .56), "k", (0, 12, 0)); rod((-.2, 0, -.1), .012, .5, "k"); rod((.76, 0, -.09), .245, .10, "o")
    for s in (1, -1):
        f = lambda a, b, h, s=s: (a, b * s, .29 + h); blk((4.8, .80 * s, -.06), (3.4, .66, .92)); blk((3.09, .80 * s, -.06), (.04, .56, .80), "k"); blk((3.14, .80 * s, -.06), (.06, .70, .96), "o"); ball((6.9, .68 * s, 0), (4.4, .94, .92)); rod((8.4, .57 * s, 0), .42, 1.0); rod((9.2, .57 * s, 0), .37, .7, "k"); rod((9.56, .57 * s, 0), .29, .02, "n")
        tri([(4.1, 1.0), (7.35, 1.0), (7.45, 3.1)], .11, "g", f); tri([(4.1, 1.0), (7.45, 3.1), (6.0, 3.1)], .11, "g", f); tri([(6.0, 3.1), (7.45, 3.1), (7.4, 3.36)], .11, "o", f); blk((8.4, 1.1 * s, .12), (2.6, .22, .24))
        f = lambda a, b, h, s=s: (a, b * s, .1 + h); tri([(8.3, 1.15), (9.86, 1.15), (10.05, 2.5)], .07, "d", f); tri([(8.3, 1.15), (10.05, 2.5), (9.5, 2.5)], .07, "d", f)
        f = lambda a, b, h, s=s: (a, s * (1.10 + .156 * b) + h, .988 * b + .08); tri([(7.3, .1), (9.4, .1), (9.65, 1.85)], .09, "g", f); tri([(7.3, .1), (9.65, 1.85), (8.7, 1.85)], .09, "g", f); tri([(8.7, 1.85), (9.65, 1.85), (9.68, 2.3)], .09, "o", f)
        rod((5.9, 1.95 * s, -.02), .07, 1.8, "w"); rod((6.4, .98 * s, -.6), .07, 1.9, "w"); rod((6.1, 1.0 * s, -.75), .05, .75, "w", (0, 0, 0)); rod((6.15, 1.12 * s, -.97), .31, .22, "k", (90, 0, 0))
    rod((1.94, 0, -.75), .04, .7, "w", (0, 0, 0)); rod((1.95, 0, -1.04), .24, .16, "k", (90, 0, 0)); print("jet parts", N[0], flush=True); return r
def manta_parts():
    N[0] = 0; r = empty("mantap"); ball, rod, blk, tri = kit(r); 
    for s in (1, -1):
        f = lambda a, b, h, s=s: (a, b * s, .03 * b + h)
        for q in ([(.0, 0), (.1, .4), (5.4, 0)], [(.1, .4), (4.15, 1.55), (5.4, 0)], [(.1, .4), (1.9, 2.9), (4.15, 1.55)], [(1.9, 2.9), (5.15, 2.85), (4.15, 1.55)], [(1.9, 2.9), (4.4, 6.1), (5.15, 2.85)], [(4.4, 6.1), (5.3, 6.1), (4.25, 4.35)]): tri(q, .16, "d", f)
        ball((2.8, 1.28 * s, .16), (2.6, .9, .66), "d"); rod((3.2, 1.5 * s, -.6), .05, .7, "w", (0, 0, 0)); rod((3.2, 1.5 * s, -.8), .25, .4, "k", (90, 0, 0))
    ball((2.2, 0, .18), (3.6, 1.3, 1.1), "d"); blk((1.35, 0, .42), (.3, .8, .12), "k", (0, -30, 0)); rod((1.35, 0, -.6), .05, .7, "w", (0, 0, 0)); rod((1.35, 0, -.8), .25, .4, "k", (90, 0, 0)); print("bomber parts", N[0], flush=True); return r
def cutjet():
    r = jet(gear=True, burn=1.0); bpy.context.view_layer.update()
    for g, t in budget.JET: budget.cut(g, t, False)
    return r
def cutmanta():
    r = manta(gear=True); bpy.context.view_layer.update()
    for g, t in budget.MANTA: budget.cut(g, t, False)
    return r

import scene_b
_stock, _haze, _render, _M, _world = scene_b.stock, common.haze, common.render, common.M, common.world
scene_b.stock = lambda n, b: (jet_parts() if n == "jet_b" else manta_parts()) if MODE == "parts" else _stock("cut_" + n, cutjet if n == "jet_b" else cutmanta)
scene_b.haze = lambda *a, **k: None
scene_b.world = lambda c, s: _world((84, 92, 116), .42)
def render_(path, **k):
    m = bpy.data.materials["concrete"].node_tree; b = [n for n in m.nodes if n.type == "BSDF_PRINCIPLED"][0]
    for i in ("Roughness",): [m.links.remove(l) for l in list(b.inputs[i].links)]
    b.inputs["Roughness"].default_value = .55; c = bpy.context.scene.cycles; s = bpy.context.scene
    def go(*a): c.diffuse_bounces = 0; c.glossy_bounces = 1
    bpy.app.handlers.render_init.append(go); k.update(bounces=3); _render(path, **k)
scene_b.render = render_
if __name__ == "__main__": scene_b.main(int(sys.argv[2]), int(sys.argv[3]), f"raw_{MODE}.png")
