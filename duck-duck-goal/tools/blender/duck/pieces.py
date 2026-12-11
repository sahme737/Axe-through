"""Triangle estimates for the Roblox piece split (body / wings / bill / eyes), by actually decimating.
Run: python3 pieces.py A"""
import sys, os
import numpy as np, bpy, bmesh
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import duckgeo as G, options as O
from skimage import measure

def tri_after(V, F, target):
    me = bpy.data.meshes.new('m'); me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(map(int, f)) for f in F]); me.update()
    ob = bpy.data.objects.new('m', me); bpy.context.scene.collection.objects.link(ob)
    md = ob.modifiers.new('d', 'DECIMATE'); md.ratio = min(1.0, target / max(1, len(F)))
    dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg).to_mesh()
    return sum(len(p.vertices) - 2 for p in ev.polygons)

def main(opt):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    P = O.params(opt); B = O.bill(opt); res = 0.03
    d_all, lo, _ = G.build_field(P, res)
    P2 = dict(P); P2['wing'] = False
    d_body, _, _ = G.build_field(P2, res)
    v, f = G.mesh_field(d_body, lo, res)
    print(opt, 'Body (head+body, no wings) raw', len(f), '-> decimated', tri_after(v, f, 9600))
    # wing shells: the relief volume, thickened 0.05 into the body so it can lift off as its own piece
    wing = np.maximum(d_all, -(d_body + 0.05))
    wing = np.where((d_body - d_all) > 1e-3, wing, np.maximum(wing, 0.02))
    v, f = measure.marching_cubes(wing, 0.0, spacing=(res,) * 3)[:2]
    print(opt, 'Wings (both, relief shells) raw', len(f), '-> decimated', tri_after(v, f, 2900), ' bounds', np.ptp(v, 0).round(2))
    for which in ('upper', 'lower'):
        V, Q, _ = G.bill_part(B, which, N=24)
        print(opt, 'Bill', which, 'at N=24 grid:', 2 * len(Q), 'tris')
    print(opt, 'Eye whites 2 x (24x12 sphere) =', 2 * (24 * 2 + 24 * 10 * 2), '; iris 2 x 32-seg cap x 6 rings ~', 2 * (32 + 32 * 5 * 2), '; pupils ~', 2 * (24 + 24 * 3 * 2), '; shine ~', 2 * (16 + 16 * 2 * 2))

if __name__ == '__main__':
    for o in sys.argv[1:] or ['A', 'B', 'C']: main(o)
