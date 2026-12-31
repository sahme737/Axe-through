"""Counts what the menu models would weigh as Roblox meshes: python3 budget.py. Decimates copies, measures how far the shape moves."""
from common import *
from jet import jet; from nightmanta import manta
JET = [("body", 5000), (("wing", "stab", "fin", "pod"), 2600), (("petal", "nring", "throat"), 1800), (("canopy", "bow", "sill"), 1200), (("tyre", "hub", "ml", "mo", "nl", "no", "axle", "fork", "tine", "md", "nd", "brace", "mb"), 3000), (("tip", "bod", "band", "mf"), 2400), (("seat", "head", "torso", "Sphere", "mask", "dash", "tub"), 2000)]
MANTA = [("manta", 5000), (("pane", "intake", "lip", "exh"), 800), (("tyre", "hub", "ml", "md"), 2400)]
def tris(o):
    m = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); m.calc_loop_triangles(); return len(m.loop_triangles)
def cut(name, target, measure=True):
    os_ = [o for o in bpy.data.objects if o.type != "EMPTY" and o.name.split(".")[0] in ((name,) if isinstance(name, str) else name)]; n = sum(map(tris, os_)); out = 0; worst = 0
    for o in os_:
        if o.type == "CURVE": c = bpy.data.objects.new("c", bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))); bpy.context.scene.collection.objects.link(c); c.parent = o.parent; c.matrix_world = o.matrix_world.copy(); bpy.data.objects.remove(o) if not measure else None; o = c
        bpyapply(o); bpy.context.view_layer.update(); w = Vector(o.dimensions).length; full = o.copy() if measure else None
        if measure: full.data = o.data.copy(); bpy.context.scene.collection.objects.link(full)
        m = o.modifiers.new("d", "DECIMATE"); m.ratio = min(1, target / n); bpyapply(o); out += tris(o)
        if not measure: continue
        o.data.calc_loop_triangles(); vs = full.data.vertices
        for i in range(0, len(vs), max(1, len(vs) // 3000)): ok, p, _, _ = o.closest_point_on_mesh(vs[i].co); worst = max(worst, (p - vs[i].co).length)
    return n, out, worst
if __name__ == "__main__":
    for title, build, groups in (("Talon-7", lambda: jet(gear=True, missiles=True), JET), ("Night Manta", lambda: manta(gear=True), MANTA)):
        reset(); build(); bpy.context.view_layer.update(); tot = 0
        for g, t in groups: a, b, w = cut(g, t); tot += b; print(title, g if isinstance(g, str) else g[0] + "...", a, "->", b, "triangles, shape moves at most", round(w / 10 * 100, 2), "% of its length", flush=True)
        print(title, "total", tot, flush=True)
